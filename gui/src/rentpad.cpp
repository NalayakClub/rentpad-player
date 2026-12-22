// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <rentpad.h>
#include <kbminput.h>
#include <psnaccountid.h>

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QGuiApplication>
#include <QKeySequence>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QUrlQuery>
#include <QWindow>

#include <algorithm>

#ifdef Q_OS_WIN
#include <windows.h>
#endif

static const QString site = QStringLiteral("https://rentpad.in");
static const QString server_name = QStringLiteral("rentpad-player");
static constexpr int max_link_length = 2048;
static constexpr qint64 max_session_ms = 24LL * 60 * 60 * 1000;

namespace rentpad
{

// Link text ends up on screen, so keep it short and on one line.
static QString CleanText(const QString &value, int max_length)
{
	QString out;
	for(const QChar c : value)
	{
		if(c.isPrint())
			out.append(c);
	}
	return out.simplified().left(max_length);
}

bool ParseLink(const QString &link, Booking *out)
{
	const QString trimmed = link.trimmed();
	if(trimmed.isEmpty() || trimmed.size() > max_link_length)
		return false;
	const QUrl url(trimmed, QUrl::StrictMode);
	if(!url.isValid() || url.scheme().compare(QLatin1String("rentpad"), Qt::CaseInsensitive) != 0)
		return false;
	if(url.host().compare(QLatin1String("play"), Qt::CaseInsensitive) != 0)
		return false;

	// The website encodes spaces as %20; a "+" is a real plus sign.
	const QUrlQuery query(url);
	const auto text = [&query](const char *key) {
		return query.queryItemValue(QLatin1String(key), QUrl::FullyDecoded);
	};

	Booking b;
	b.id = text("id");
	static const QRegularExpression id_format(QStringLiteral("\\A[A-Za-z0-9_-]{4,64}\\z"));
	if(!id_format.match(b.id).hasMatch())
		return false;
	bool start_ok = false, end_ok = false;
	b.start_ms = text("start").toLongLong(&start_ok);
	b.end_ms = text("end").toLongLong(&end_ok);
	if(!start_ok || !end_ok || b.start_ms <= 0 || b.end_ms <= b.start_ms || b.end_ms - b.start_ms > max_session_ms)
		return false;
	b.server_now_ms = text("now").toLongLong();
	b.game = CleanText(text("game"), 60);
	b.host = CleanText(text("host"), 40);
	*out = b;
	return true;
}

bool SendToRunning(const QString &link)
{
	QLocalSocket socket;
	socket.connectToServer(server_name);
	if(!socket.waitForConnected(400))
		return false;
#ifdef Q_OS_WIN
	// Let the open window come to the front; Windows only allows it if we say so.
	AllowSetForegroundWindow(ASFW_ANY);
#endif
	socket.write(link.toUtf8().left(max_link_length) + '\n');
	socket.flush();
	socket.waitForBytesWritten(1000);
	socket.disconnectFromServer();
	return true;
}

} // namespace rentpad

RentPad::RentPad(QObject *parent)
	: QObject(parent)
{
	second_timer.setInterval(1000);
	connect(&second_timer, &QTimer::timeout, this, &RentPad::OnSecond);
	clipboard_timer.setInterval(500);
	connect(&clipboard_timer, &QTimer::timeout, this, &RentPad::CheckClipboard);
}

RentPad *RentPad::Instance()
{
	static RentPad *instance = new RentPad(QCoreApplication::instance());
	return instance;
}

void RentPad::ListenForLinks()
{
	if(server)
		return;
	server = new QLocalServer(this);
	server->setSocketOptions(QLocalServer::UserAccessOption);
	connect(server, &QLocalServer::newConnection, this, [this]() {
		while(QLocalSocket *socket = server->nextPendingConnection())
		{
			connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
			const auto read = [this, socket]() {
				if(!socket->canReadLine())
				{
					if(socket->bytesAvailable() > max_link_length)
						socket->abort();
					return;
				}
				const QString link = QString::fromUtf8(socket->readLine(max_link_length + 2)).trimmed();
				if(!link.isEmpty())
					openLink(link);
				emit linkReceived(); // an empty line just brings the window forward
			};
			connect(socket, &QLocalSocket::readyRead, this, read);
			read();
		}
	});
	if(!server->listen(server_name))
	{
		QLocalServer::removeServer(server_name);
		server->listen(server_name);
	}
}

qint64 RentPad::Now() const
{
	return QDateTime::currentMSecsSinceEpoch() + clock_skew_ms;
}

bool RentPad::openLink(const QString &link)
{
	rentpad::Booking next;
	if(!rentpad::ParseLink(link, &next))
		return false;
	booking = next;
	// The link carries RentPad's clock, so a PC with a wrong clock still ends on time.
	// Small differences are just the time the browser took to open us.
	const qint64 off = next.server_now_ms > 0 ? next.server_now_ms - QDateTime::currentMSecsSinceEpoch() : 0;
	clock_skew_ms = qAbs(off) > 15000 ? off : 0;
	last_seconds_left = -1;
	second_timer.start();
	emit bookingChanged();
	OnSecond();
	return true;
}

void RentPad::clearBooking()
{
	booking = {};
	clock_skew_ms = 0;
	last_seconds_left = -1;
	second_timer.stop();
	emit bookingChanged();
	emit tick();
}

void RentPad::restartApp()
{
	QStringList args;
	if(HasBooking())
	{
		const auto text = [](const QString &value) { return QString::fromLatin1(QUrl::toPercentEncoding(value)); };
		args.append(QStringLiteral("rentpad://play?id=%1&start=%2&end=%3&now=%4&game=%5&host=%6").arg(
				text(booking.id), QString::number(booking.start_ms), QString::number(booking.end_ms),
				QString::number(Now()), text(booking.game), text(booking.host)));
	}
	// Stop answering first, or the new copy would hand its link back to this one and close
	delete server;
	server = nullptr;
	if(QProcess::startDetached(QCoreApplication::applicationFilePath(), args))
		QCoreApplication::quit();
	else
		ListenForLinks();
}

QString RentPad::TimeRange() const
{
	if(!HasBooking())
		return {};
	const QLocale locale;
	const auto at = [&locale](qint64 ms) {
		return locale.toString(QDateTime::fromMSecsSinceEpoch(ms).time(), QLocale::ShortFormat);
	};
	return at(booking.start_ms) + QStringLiteral(" \u2013 ") + at(booking.end_ms);
}

QString RentPad::Phase() const
{
	if(!HasBooking())
		return QStringLiteral("none");
	const qint64 now = Now();
	if(now < booking.start_ms)
		return QStringLiteral("before");
	if(now < booking.end_ms)
		return QStringLiteral("live");
	return QStringLiteral("over");
}

int RentPad::SecondsToStart() const
{
	return HasBooking() ? static_cast<int>(std::clamp<qint64>((booking.start_ms - Now() + 999) / 1000, 0, 400LL * 86400)) : 0;
}

int RentPad::SecondsLeft() const
{
	return HasBooking() ? static_cast<int>(std::clamp<qint64>((booking.end_ms - Now() + 999) / 1000, 0, 400LL * 86400)) : 0;
}

double RentPad::Progress() const
{
	if(!HasBooking())
		return 0.0;
	return std::clamp(static_cast<double>(Now() - booking.start_ms) / static_cast<double>(booking.end_ms - booking.start_ms), 0.0, 1.0);
}

void RentPad::OnSecond()
{
	emit tick();
	if(!HasBooking())
		return;
	const int left = SecondsLeft();
	if(last_seconds_left > 0 && Phase() != QLatin1String("before"))
	{
		for(const int minutes : { 10, 5, 1 })
		{
			if(last_seconds_left > minutes * 60 && left <= minutes * 60 && left > 0)
				emit minutesLeft(minutes);
		}
		if(left <= 0)
			emit timeUp();
	}
	last_seconds_left = left;
}

void RentPad::openSessionRoom() const
{
	QDesktopServices::openUrl(QUrl(HasBooking() ? site + QStringLiteral("/session/") + booking.id : site + QStringLiteral("/bookings")));
}

void RentPad::openSite(const QString &path) const
{
	static const QRegularExpression path_format(QStringLiteral("\\A/[a-z0-9/-]{0,60}\\z"));
	QDesktopServices::openUrl(QUrl(site + (path_format.match(path).hasMatch() ? path : QStringLiteral("/"))));
}

bool RentPad::openSignIn(const QUrl &page)
{
#ifdef RENTPAD_HAVE_WEBVIEW2
	closeSignIn();
	QPointer<QWindow> owner = QGuiApplication::focusWindow();
	auto *window = new SignInWindow(page, QString::fromStdString(PSNAuth::REDIRECT_PAGE), owner);
	sign_in_window = window;
	const auto close = [this, window, owner]() {
		if(sign_in_window == window)
			closeSignIn();
		if(owner)
			owner->requestActivate();
	};
	connect(window, &SignInWindow::finished, this, [this, close](const QString &address) { const QString copy = address; close(); emit signInAddressFound(copy); });
	connect(window, &SignInWindow::dismissed, this, [this, close]() { close(); emit signInDismissed(); });
	connect(window, &SignInWindow::failed, this, [this, close]() { close(); emit signInFailed(); });
	if(window->Open())
		return true;
	closeSignIn();
#else
	Q_UNUSED(page);
#endif
	return false;
}

void RentPad::closeSignIn()
{
#ifdef RENTPAD_HAVE_WEBVIEW2
	if(!sign_in_window)
		return;
	SignInWindow *window = sign_in_window;
	sign_in_window = nullptr;
	window->hide();
	window->deleteLater();
#endif
}

void RentPad::waitForSignIn()
{
	clipboard_timer.start();
	emit waitingForSignInChanged();
}

void RentPad::stopWaitingForSignIn()
{
	if(!clipboard_timer.isActive())
		return;
	clipboard_timer.stop();
	emit waitingForSignInChanged();
}

QString RentPad::clipboardText() const
{
	return QGuiApplication::clipboard()->text().trimmed().left(4096);
}

void RentPad::CheckClipboard()
{
	const QString text = clipboardText();
	if(!text.startsWith(QString::fromStdString(PSNAuth::REDIRECT_PAGE)) || !text.contains(QLatin1String("code=")))
		return;
	stopWaitingForSignIn();
	// The address holds a one-time sign-in code, so don't leave it lying around.
	QGuiApplication::clipboard()->clear();
	emit signInAddressFound(text);
}

// ---- Keyboard + mouse ----

struct ActionLabel
{
	const char *action;
	const char *label;
	const char *group;
};

static const ActionLabel action_labels[] = {
	{ "ls_up", "Move forward", "Move" },
	{ "ls_down", "Move back", "Move" },
	{ "ls_left", "Move left", "Move" },
	{ "ls_right", "Move right", "Move" },
	{ "l3", "Sprint (L3)", "Move" },
	{ "walk", "Walk slowly", "Move" },
	{ "rs_up", "Look up", "Look" },
	{ "rs_down", "Look down", "Look" },
	{ "rs_left", "Look left", "Look" },
	{ "rs_right", "Look right", "Look" },
	{ "r2", "R2", "Triggers" },
	{ "l2", "L2", "Triggers" },
	{ "r1", "R1", "Triggers" },
	{ "l1", "L1", "Triggers" },
	{ "r3", "R3", "Triggers" },
	{ "cross", "Cross", "Buttons" },
	{ "circle", "Circle", "Buttons" },
	{ "square", "Square", "Buttons" },
	{ "triangle", "Triangle", "Buttons" },
	{ "options", "Options", "Buttons" },
	{ "create", "Create", "Buttons" },
	{ "touchpad", "Touchpad press", "Buttons" },
	{ "ps", "PS button", "Buttons" },
	{ "dpad_up", "D-pad up", "D-pad" },
	{ "dpad_down", "D-pad down", "D-pad" },
	{ "dpad_left", "D-pad left", "D-pad" },
	{ "dpad_right", "D-pad right", "D-pad" },
};

static QString InputLabel(const QString &input)
{
	static const QHash<QString, QString> labels = {
		{ QStringLiteral("mouseleft"), QStringLiteral("Left click") },
		{ QStringLiteral("mouseright"), QStringLiteral("Right click") },
		{ QStringLiteral("mousemiddle"), QStringLiteral("Middle click") },
		{ QStringLiteral("mouseback"), QStringLiteral("Mouse back") },
		{ QStringLiteral("mouseforward"), QStringLiteral("Mouse forward") },
		{ QStringLiteral("wheelup"), QStringLiteral("Wheel up") },
		{ QStringLiteral("wheeldown"), QStringLiteral("Wheel down") },
		{ QStringLiteral("capslock"), QStringLiteral("Caps Lock") },
		{ QStringLiteral("pageup"), QStringLiteral("Page Up") },
		{ QStringLiteral("pagedown"), QStringLiteral("Page Down") },
	};
	return labels.value(input.toLower(), input);
}

QVariantList RentPad::Keys() const
{
	const kbm::Profile profile = kbm::LoadProfile(nullptr);
	QVariantList out;
	for(const auto &info : action_labels)
	{
		QStringList inputs;
		for(const auto &binding : profile.bindings)
		{
			if(qstrcmp(kbm::ActionName(binding.action), info.action) == 0)
				inputs.append(InputLabel(QString::fromStdString(binding.input)));
		}
		out.append(QVariantMap{
			{ QStringLiteral("action"), QString::fromLatin1(info.action) },
			{ QStringLiteral("label"), QString::fromLatin1(info.label) },
			{ QStringLiteral("group"), QString::fromLatin1(info.group) },
			{ QStringLiteral("inputs"), inputs },
		});
	}
	return out;
}

QString RentPad::Bind(const QString &action, const QString &input)
{
	if(!kbm::ParseActionName(action.toStdString()))
		return tr("Unknown button.");
	const int code = kbm::ResolveInputName(input);
	if(!code)
		return tr("That key can't be used.");

	// One key does one thing: take it away from whatever had it before.
	const kbm::Profile profile = kbm::LoadProfile(nullptr);
	QHash<QString, QStringList> inputs;
	QStringList changed;
	for(const auto &binding : profile.bindings)
	{
		const QString name = QString::fromLatin1(kbm::ActionName(binding.action));
		const QString bound = QString::fromStdString(binding.input);
		if(kbm::ResolveInputName(bound) == code)
			changed.append(name);
		else
			inputs[name].append(bound);
	}
	inputs[action] = QStringList{ input };
	changed.append(action);
	changed.removeDuplicates();

	QString error;
	for(const QString &name : changed)
	{
		if(!kbm::SaveProfileValue(QStringLiteral("bindings"), name, inputs.value(name).join(QStringLiteral(", ")), &error))
			return tr("Couldn't save: %1").arg(error);
	}
	emit keysChanged();
	return {};
}

QString RentPad::bindKey(const QString &action, int key)
{
	switch(key)
	{
		case Qt::Key_F1:
		case Qt::Key_F8:
		case Qt::Key_F9:
		case Qt::Key_F10:
		case Qt::Key_F11:
			return tr("F1 and F8 to F11 are used by RentPad Player.");
		case Qt::Key_Comma: // these mean something in the controls file
		case Qt::Key_Semicolon:
		case Qt::Key_NumberSign:
		case Qt::Key_Equal:
			return tr("That key can't be used.");
		case Qt::Key_Shift: return Bind(action, QStringLiteral("Shift"));
		case Qt::Key_Control: return Bind(action, QStringLiteral("Ctrl"));
		case Qt::Key_Alt: return Bind(action, QStringLiteral("Alt"));
		case Qt::Key_CapsLock: return Bind(action, QStringLiteral("CapsLock"));
		case Qt::Key_Return:
		case Qt::Key_Enter: return Bind(action, QStringLiteral("Enter"));
		case Qt::Key_PageUp: return Bind(action, QStringLiteral("PageUp"));
		case Qt::Key_PageDown: return Bind(action, QStringLiteral("PageDown"));
		default:
			return Bind(action, QKeySequence(key).toString(QKeySequence::PortableText));
	}
}

QString RentPad::bindMouse(const QString &action, int button)
{
	switch(button)
	{
		case Qt::LeftButton: return Bind(action, QStringLiteral("MouseLeft"));
		case Qt::RightButton: return Bind(action, QStringLiteral("MouseRight"));
		case Qt::MiddleButton: return Bind(action, QStringLiteral("MouseMiddle"));
		case Qt::BackButton: return Bind(action, QStringLiteral("MouseBack"));
		case Qt::ForwardButton: return Bind(action, QStringLiteral("MouseForward"));
		default: return tr("That mouse button can't be used.");
	}
}

void RentPad::resetKeys()
{
	kbm::ResetProfile();
	emit keysChanged();
}

double RentPad::Sensitivity() const
{
	return kbm::LoadProfile(nullptr).aim.sensitivity;
}

void RentPad::SetSensitivity(double value)
{
	kbm::SaveProfileValue(QStringLiteral("mouse"), QStringLiteral("sensitivity"),
			QString::number(std::clamp(value, 0.01, 1.0), 'g', 4), nullptr);
	emit keysChanged();
}

bool RentPad::InvertY() const
{
	return kbm::LoadProfile(nullptr).aim.invert_y;
}

void RentPad::SetInvertY(bool value)
{
	kbm::SaveProfileValue(QStringLiteral("mouse"), QStringLiteral("invert_y"),
			value ? QStringLiteral("true") : QStringLiteral("false"), nullptr);
	emit keysChanged();
}

bool RentPad::MouseLook() const
{
	return kbm::LoadProfile(nullptr).click_to_capture;
}

void RentPad::SetMouseLook(bool value)
{
	kbm::SaveProfileValue(QStringLiteral("general"), QStringLiteral("click_to_capture"),
			value ? QStringLiteral("true") : QStringLiteral("false"), nullptr);
	emit keysChanged();
}

bool RentPad::ReduceMotion() const
{
	return QSettings().value(QStringLiteral("rentpad/reduce_motion"), false).toBool();
}

void RentPad::SetReduceMotion(bool value)
{
	QSettings().setValue(QStringLiteral("rentpad/reduce_motion"), value);
	emit reduceMotionChanged();
}

QString RentPad::Version() const
{
	return QStringLiteral(RENTPAD_VERSION);
}
