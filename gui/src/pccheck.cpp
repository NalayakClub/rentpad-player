// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <pccheck.h>
#include <settings.h>

#include <QCoreApplication>
#include <QHostAddress>
#include <QHostInfo>
#include <QLoggingCategory>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRandomGenerator>
#include <QSettings>
#include <QUdpSocket>
#include <QtEndian>

#include <algorithm>

Q_DECLARE_LOGGING_CATEGORY(chiakiGui);

// Raise this when the check learns to see something new; everyone is then asked once more.
static constexpr int check_version = 1;
static constexpr int child_limit_ms = 25000;
static constexpr double smooth_fps = 70; // the clip is 1080p60, with some room for the game stream
static constexpr double enough_fps = 35; // plays 720p, which is less than half the work
static constexpr int probe_count = 50;
static constexpr int probe_gap_ms = 40;
static constexpr int download_limit_ms = 5000;
static const char download_url[] = "https://speed.cloudflare.com/__down?bytes=25000000";

static QVariantMap Card(const char *status, const QString &text, const QString &help = {})
{
	return { { QStringLiteral("status"), QString::fromLatin1(status) }, { QStringLiteral("text"), text }, { QStringLiteral("help"), help } };
}

namespace rentpad
{

PcTestResult ParsePcTest(const QByteArray &output)
{
	PcTestResult result;
	for(const QByteArray &raw : output.split('\n'))
	{
		const QString line = QString::fromUtf8(raw).trimmed();
		const QString word = line.section(QLatin1Char(' '), 0, 0);
		const QString rest = line.section(QLatin1Char(' '), 1);
		if(word == QLatin1String("gpu"))
			result.gpu = rest.left(80);
		else if(word == QLatin1String("picture"))
			result.picture = true;
		else if(word == QLatin1String("decoder"))
			result.decoder = rest;
		else if(word == QLatin1String("video"))
			result.fps = rest.toDouble();
		else if(word == QLatin1String("problem"))
			result.problem = rest.left(200);
		else if(word == QLatin1String("end"))
			result.ended = true;
	}
	return result;
}

static const QByteArray stun_cookie = QByteArray::fromHex("2112a442");

QByteArray StunRequest(const QByteArray &id)
{
	return QByteArray::fromHex("00010000") + stun_cookie + id;
}

quint16 ParseStunReply(const QByteArray &reply, QByteArray *id)
{
	const auto u16 = [&reply](qsizetype at) { return qFromBigEndian<quint16>(reply.constData() + at); };
	if(reply.size() < 20 || u16(0) != 0x0101 || reply.mid(4, 4) != stun_cookie)
		return 0;
	*id = reply.mid(8, 12);
	const qsizetype end = std::min<qsizetype>(reply.size(), 20 + u16(2));
	quint16 plain = 0;
	for(qsizetype at = 20; at + 4 <= end;)
	{
		const quint16 type = u16(at), size = u16(at + 2);
		if(at + 4 + size > end)
			break;
		if(size >= 8 && type == 0x0020) // XOR-MAPPED-ADDRESS
			return u16(at + 6) ^ 0x2112;
		if(size >= 8 && type == 0x0001) // MAPPED-ADDRESS, from older servers
			plain = u16(at + 6);
		at += 4 + ((size + 3) & ~3);
	}
	return plain;
}

} // namespace rentpad

PcCheck::PcCheck(QObject *parent)
	: QObject(parent)
{
	child_limit.setSingleShot(true);
	child_limit.setInterval(child_limit_ms);
	connect(&child_limit, &QTimer::timeout, this, [this]() {
		if(child)
			child->kill(); // finished() follows
	});
	probe_timer.setInterval(probe_gap_ms);
	probe_timer.setTimerType(Qt::PreciseTimer);
	connect(&probe_timer, &QTimer::timeout, this, &PcCheck::SendProbe);
	download_limit.setSingleShot(true);
	download_limit.setInterval(download_limit_ms);
	connect(&download_limit, &QTimer::timeout, this, &PcCheck::DownloadDone);
	graphics = video = internet = Card("wait", {});
}

PcCheck::~PcCheck()
{
	StopWork();
}

void PcCheck::Use(Settings *s, bool vulkan)
{
	settings = s;
	running_vulkan = vulkan;
}

bool PcCheck::Due() const
{
	return QSettings().value(QStringLiteral("rentpad/check/version"), 0).toInt() < check_version;
}

QString PcCheck::Verdict() const
{
	return Due() ? QString() : QSettings().value(QStringLiteral("rentpad/check/verdict")).toString();
}

void PcCheck::Forget()
{
	QSettings().remove(QStringLiteral("rentpad/check"));
}

bool PcCheck::SlowVideo()
{
	return QSettings().value(QStringLiteral("rentpad/check/slow"), false).toBool();
}

void PcCheck::skip()
{
	cancel();
	QSettings store;
	store.setValue(QStringLiteral("rentpad/check/version"), check_version);
	store.setValue(QStringLiteral("rentpad/check/verdict"), QStringLiteral("skipped"));
	emit changed();
}

void PcCheck::StopWork()
{
	child_limit.stop();
	probe_timer.stop();
	download_limit.stop();
	if(child)
	{
		child->disconnect(this);
		child->kill();
		child->waitForFinished(500);
		child->deleteLater();
		child = nullptr;
	}
	if(udp)
	{
		udp->deleteLater();
		udp = nullptr;
	}
	if(download)
	{
		download->disconnect(this);
		download->abort();
		download->deleteLater();
		download = nullptr;
	}
}

void PcCheck::cancel()
{
	if(!running)
		return;
	StopWork();
	running = false;
	graphics = video = internet = Card("wait", {});
	emit changed();
}

// ---- Graphics and video ----

void PcCheck::start()
{
	if(running || !settings)
		return;
	running = true;
	finished = needs_restart = false;
	gpu.clear();
	best_renderer.clear();
	best_decoder.clear();
	best_fps = 0;
	drawing_renderers.clear();
	configured_decoder = settings->GetHardwareDecoder();
	graphics = Card("run", tr("Drawing a test picture"));
	video = internet = Card("wait", {});

	const QString mine = running_vulkan ? QStringLiteral("vulkan") : QStringLiteral("opengl");
	const QString other = running_vulkan ? QStringLiteral("opengl") : QStringLiteral("vulkan");
	attempts.clear();
	for(const QString &renderer : { mine, other })
	{
		QStringList decoders = { configured_decoder, QStringLiteral("auto"), QStringLiteral("d3d11va"), QStringLiteral("none") };
		if(renderer == QLatin1String("opengl"))
			decoders.removeAll(QStringLiteral("vulkan"));
		decoders.removeDuplicates();
		for(const QString &decoder : std::as_const(decoders))
			attempts.append({ renderer, decoder });
	}
	emit changed();
	NextAttempt();
}

void PcCheck::NextAttempt()
{
	if(attempts.isEmpty())
	{
		GraphicsDone();
		return;
	}
	current = attempts.takeFirst();
	child_output.clear();
	child = new QProcess(this);
	child->setProcessChannelMode(QProcess::SeparateChannels);
	child->setStandardErrorFile(QProcess::nullDevice());
	connect(child, &QProcess::readyReadStandardOutput, this, [this]() {
		child_output += child->readAllStandardOutput();
		if(graphics.value(QStringLiteral("status")) != QLatin1String("run"))
			return;
		const rentpad::PcTestResult so_far = rentpad::ParsePcTest(child_output);
		if(!so_far.picture)
			return;
		graphics = Card("good", so_far.gpu);
		video = Card("run", tr("Playing a short clip"));
		emit changed();
	});
	connect(child, &QProcess::finished, this, [this](int, QProcess::ExitStatus status) { AttemptDone(status == QProcess::CrashExit); });
	connect(child, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
		if(error == QProcess::FailedToStart)
			AttemptDone(false);
	});
	child_limit.start();
	child->start(QCoreApplication::applicationFilePath(),
			{ QStringLiteral("--pc-test"), current.renderer, QStringLiteral("--pc-test-decoder"), current.decoder });
}

void PcCheck::AttemptDone(bool crashed)
{
	if(!child)
		return;
	child_limit.stop();
	child_output += child->readAllStandardOutput();
	child->deleteLater();
	child = nullptr;

	const rentpad::PcTestResult result = rentpad::ParsePcTest(child_output);
	qCInfo(chiakiGui).noquote() << "PC check:" << current.renderer << current.decoder << "->" << result.gpu << result.decoder
			<< "picture" << result.picture << "fps" << result.fps << (crashed ? "crashed" : "") << result.problem;
	if(gpu.isEmpty() || (result.picture && !drawing_renderers.contains(current.renderer)))
		gpu = result.gpu.isEmpty() ? gpu : result.gpu;

	if(!result.picture)
	{
		// This way of drawing doesn't work, whatever decodes the video
		attempts.removeIf([this](const Attempt &a) { return a.renderer == current.renderer; });
	}
	else if(!drawing_renderers.contains(current.renderer))
		drawing_renderers.append(current.renderer);

	if(result.ended && result.fps > best_fps)
	{
		best_fps = result.fps;
		best_renderer = current.renderer;
		best_decoder = current.decoder;
	}
	// Good enough: stop. Only slow so far: other decoders may be faster, but don't change how the
	// app draws just for speed.
	if(best_fps >= smooth_fps)
		attempts.clear();
	else if(best_fps > 0)
		attempts.removeIf([this](const Attempt &a) { return a.renderer != best_renderer; });
	NextAttempt();
}

void PcCheck::GraphicsDone()
{
	const QString update = gpu.contains(QLatin1String("nvidia"), Qt::CaseInsensitive) ? tr("Update your NVIDIA driver, then check again.")
			: gpu.contains(QLatin1String("amd"), Qt::CaseInsensitive) || gpu.contains(QLatin1String("radeon"), Qt::CaseInsensitive) ? tr("Update your AMD driver, then check again.")
			: gpu.contains(QLatin1String("intel"), Qt::CaseInsensitive) ? tr("Update your Intel graphics driver, then check again.")
			: tr("Update your graphics driver, then check again.");

	if(drawing_renderers.isEmpty())
	{
		graphics = Card("bad", gpu.isEmpty() ? tr("No picture could be drawn") : tr("%1 couldn’t draw the picture").arg(gpu), update);
		video = Card("bad", tr("Needs working graphics first"));
	}
	else if(best_fps <= 0)
	{
		graphics = Card("good", gpu);
		video = Card("bad", tr("The test clip didn’t play"), update);
	}
	else
	{
		const bool vulkan = best_renderer == QLatin1String("vulkan");
		if(vulkan != running_vulkan)
		{
			settings->SetRenderBackend(vulkan ? RenderBackend::Vulkan : RenderBackend::OpenGL);
			settings->SetVulkanStartupPending(false);
			settings->SetVulkanStartupFailures(0);
			settings->SetFirstPictureRenderer(QString());
			needs_restart = true;
			graphics = Card("good", gpu, tr("One of the two ways to draw doesn’t work here, so the app switched to the other."));
		}
		else
			graphics = Card("good", gpu);
		if(best_decoder != configured_decoder)
			settings->SetHardwareDecoder(best_decoder);
		settings->Sync();

		const QString speed = tr("Up to %1 pictures a second").arg(qRound(best_fps));
		if(best_fps >= smooth_fps)
			video = Card("good", speed);
		else if(best_fps >= enough_fps)
			video = Card("warn", speed, tr("Keep Picture on Smooth or Light in Settings, and close other programs while you play."));
		else
			video = Card("bad", speed, tr("This PC is too slow for a smooth game. Close other programs and check again."));
	}
	QSettings().setValue(QStringLiteral("rentpad/check/slow"), best_fps < smooth_fps);
	emit changed();
	StartNetwork();
}

// ---- Internet ----

void PcCheck::StartNetwork()
{
	internet = Card("run", tr("Testing your connection"));
	probes.clear();
	servers = {
		{ QStringLiteral("stun.cloudflare.com"), 3478, {}, 0 },
		{ QStringLiteral("stun.l.google.com"), 19302, {}, 0 },
		{ QStringLiteral("stun1.l.google.com"), 19302, {}, 0 },
	};
	direct = true;
	answered = false;
	lost = jitter_ms = 0;
	emit changed();

	udp = new QUdpSocket(this);
	if(!udp->bind(QHostAddress(QHostAddress::AnyIPv4), 0))
	{
		ProbesDone();
		return;
	}
	connect(udp, &QUdpSocket::readyRead, this, &PcCheck::ReadProbes);
	for(int i = 0; i < servers.size(); i++)
	{
		QHostInfo::lookupHost(servers[i].name, this, [this, i, socket = udp](const QHostInfo &info) {
			if(socket != udp || i >= servers.size())
				return; // from a check that was stopped
			for(const QHostAddress &address : info.addresses())
			{
				if(address.protocol() == QAbstractSocket::IPv4Protocol)
				{
					servers[i].address = address.toString();
					break;
				}
			}
		});
	}
	probe_clock.start();
	probe_timer.start();
}

void PcCheck::SendProbe()
{
	// Give the names a moment to resolve
	if(probes.isEmpty() && servers[0].address.isEmpty() && probe_clock.elapsed() < 2500)
		return;
	if(probes.size() >= probe_count)
	{
		// All sent: wait for the last answers
		if(probe_clock.elapsed() - probes.last().sent > 900)
			ProbesDone();
		return;
	}
	// Most go to the first server, to see how steady the line is. The others show whether this
	// network gives us one address or a new one for everybody we talk to.
	const int n = probes.size();
	int server = n % 8 == 3 ? 1 : n % 8 == 6 ? 2 : 0;
	if(servers[server].address.isEmpty())
		server = 0;
	Probe probe = { QByteArray(12, 0), probe_clock.elapsed(), server, -1 };
	for(char &c : probe.id)
		c = static_cast<char>(QRandomGenerator::global()->bounded(256));
	if(!servers[server].address.isEmpty())
		udp->writeDatagram(rentpad::StunRequest(probe.id), QHostAddress(servers[server].address), servers[server].port);
	probes.append(probe);
}

void PcCheck::ReadProbes()
{
	const double now = probe_clock.nsecsElapsed() / 1e6;
	while(udp && udp->hasPendingDatagrams())
	{
		QByteArray reply(static_cast<int>(std::clamp<qint64>(udp->pendingDatagramSize(), 0, 2048)), 0);
		const qint64 size = udp->readDatagram(reply.data(), reply.size());
		reply.truncate(std::max<qint64>(0, size));
		QByteArray id;
		const quint16 port = rentpad::ParseStunReply(reply, &id);
		if(!port)
			continue;
		for(Probe &probe : probes)
		{
			if(probe.id != id || probe.ms >= 0)
				continue;
			probe.ms = std::max(0.0, now - static_cast<double>(probe.sent));
			servers[probe.server].seen_port = port;
		}
	}
}

void PcCheck::ProbesDone()
{
	probe_timer.stop();
	if(udp)
	{
		udp->deleteLater();
		udp = nullptr;
	}
	QVector<double> times;
	int sent = 0;
	for(const Probe &probe : std::as_const(probes))
	{
		if(probe.ms >= 0)
			answered = true;
		if(probe.server != 0)
			continue;
		sent++;
		if(probe.ms >= 0)
			times.append(probe.ms);
	}
	// If the first server never answers, that's about the server and not the line
	if(!times.isEmpty())
	{
		std::sort(times.begin(), times.end());
		lost = 1.0 - static_cast<double>(times.size()) / sent;
		jitter_ms = times[times.size() * 9 / 10] - times[times.size() / 2];
	}
	quint16 port = 0;
	for(const Server &server : std::as_const(servers))
	{
		if(!server.seen_port)
			continue;
		if(port && server.seen_port != port)
			direct = false;
		port = server.seen_port;
	}
	StartDownload();
}

void PcCheck::StartDownload()
{
	if(!network)
		network = new QNetworkAccessManager(this);
	download_bytes = 0;
	download_seconds = 0;
	QNetworkRequest request{ QUrl(QString::fromLatin1(download_url)) };
	request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::AlwaysNetwork);
	request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("Mozilla/5.0"));
	download = network->get(request);
	connect(download, &QNetworkReply::readyRead, this, [this]() {
		const qint64 size = download->readAll().size();
		if(!download_clock.isValid())
			download_clock.start(); // the first part only starts the clock
		else
		{
			download_bytes += size;
			download_seconds = download_clock.nsecsElapsed() / 1e9;
		}
	});
	connect(download, &QNetworkReply::finished, this, &PcCheck::DownloadDone);
	download_clock.invalidate();
	download_limit.start();
}

void PcCheck::DownloadDone()
{
	if(!download)
		return;
	download_limit.stop();
	const int status = download->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
	const QString problem = download->isFinished() && download->error() != QNetworkReply::NoError ? download->errorString() : QString();
	download->disconnect(this);
	download->abort();
	download->deleteLater();
	download = nullptr;

	const bool measured = status == 200 && download_bytes > 200000 && download_seconds > 0.05;
	const double mbps = measured ? download_bytes * 8 / download_seconds / 1e6 : 0;
	qCInfo(chiakiGui).noquote() << "PC check: internet" << mbps << "Mbps, lost" << lost << "jitter" << jitter_ms
			<< "direct" << direct << "answered" << answered << "http" << status << problem;

	const QString speed = measured ? tr("%1 Mbps").arg(mbps < 10 ? QString::number(mbps, 'f', 1) : QString::number(qRound(mbps))) : QString();
	const QString steady = tr("A cable, or sitting closer to the Wi-Fi, helps the most.");
	if(!measured && !answered && status == 0)
		internet = Card("bad", tr("No internet"), tr("Connect to the internet, then check again."));
	else if(!answered)
		internet = Card("bad", speed.isEmpty() ? tr("Game streaming is blocked") : tr("%1, but game streaming is blocked").arg(speed),
				tr("School, office and hotel networks often do this. Use home Wi-Fi or a phone hotspot."));
	else if(measured && mbps < 5)
		internet = Card("bad", tr("%1 is too slow").arg(speed), tr("A game needs at least 5 Mbps, and 15 to look good."));
	else if(lost >= 0.08 || jitter_ms >= 40)
		internet = Card("warn", speed.isEmpty() ? tr("Unsteady") : tr("%1, but unsteady").arg(speed), tr("The picture may stutter. %1").arg(steady));
	else if(measured && mbps < 15)
		internet = Card("warn", speed, tr("Enough for the Smooth picture. 15 Mbps or more looks better. %1").arg(steady));
	else if(!direct)
		internet = Card("warn", speed.isEmpty() ? tr("Connected") : speed, tr("This network can make it harder to reach a PS5. If connecting fails, try home Wi-Fi or a phone hotspot."));
	else if(!measured)
		internet = Card("good", tr("Steady"), tr("The speed test didn’t answer, but the connection is open."));
	else
		internet = Card("good", tr("%1, steady").arg(speed));
	Finish();
}

void PcCheck::Finish()
{
	QString verdict = QStringLiteral("good");
	for(const QVariantMap &card : { graphics, video, internet })
	{
		const QString status = card.value(QStringLiteral("status")).toString();
		if(status == QLatin1String("bad") || (status == QLatin1String("warn") && verdict == QLatin1String("good")))
			verdict = status;
	}
	QSettings store;
	store.setValue(QStringLiteral("rentpad/check/version"), check_version);
	store.setValue(QStringLiteral("rentpad/check/verdict"), verdict);
	running = false;
	finished = true;
	emit changed();
}
