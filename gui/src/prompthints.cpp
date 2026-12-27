// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <prompthints.h>
#include <rentpad.h>

#include <QPointF>
#include <QSettings>
#include <QThread>
#include <QVariantMap>

#include <algorithm>
#include <cmath>

extern "C" {
#include <libavutil/frame.h>
#include <libavutil/hwcontext.h>
#include <libavutil/pixdesc.h>
}

static constexpr int read_every_ms = 150;
static constexpr int light_read_every_ms = 300; // on a PC that needs its strength for the game
static constexpr int slowest_read_every_ms = 700;

PromptHints::PromptHints(QObject *parent) : QObject(parent)
{
	worker.setMaxThreadCount(1);
	worker.setThreadPriority(QThread::LowestPriority); // the game comes first
	clock.start();
}

PromptHints::~PromptHints()
{
	worker.waitForDone();
}

bool PromptHints::Wanted() const
{
	return QSettings().value(QStringLiteral("rentpad/keys/on_prompts"), true).toBool();
}

void PromptHints::SetWanted(bool value)
{
	QSettings().setValue(QStringLiteral("rentpad/keys/on_prompts"), value);
	emit wantedChanged();
}

void PromptHints::SetActive(bool value)
{
	if(value == active)
		return;
	least_gap_ms = RentPad::Instance()->LightPc() ? light_read_every_ms : read_every_ms;
	gap_ms = least_gap_ms.load();
	same_reads = 0;
	active = value;
	failures = 0;
	if(!active)
		Clear();
	emit activeChanged();
}

void PromptHints::Clear()
{
	missed.clear();
	same_reads = 0;
	if(shown.isEmpty())
		return;
	shown.clear();
	emit promptsChanged();
}

void PromptHints::Offer(const AVFrame *drawn)
{
	// A PC that can't hand over its pictures isn't asked again
	if(!active || !drawn || failures >= 3 || clock.elapsed() - last_ms < gap_ms)
		return;
	if(busy.exchange(true))
		return;
	AVFrame *mine = av_frame_clone(drawn);
	if(!mine)
	{
		busy = false;
		return;
	}
	last_ms = clock.elapsed();
	worker.start([this, mine, least = static_cast<qint64>(least_gap_ms.load())]() mutable {
		QElapsedTimer took;
		took.start();
		std::vector<prompts::Prompt> found;
		const bool read = ReadFrame(mine, &found);
		const int width = mine->width, height = mine->height;
		av_frame_free(&mine);
		failures = read ? 0 : failures + 1;
		// Never more than about a fifteenth of one processor core, and half as often while the same keys stay up
		gap_ms = static_cast<int>(std::clamp<qint64>(took.elapsed() * 15, same_reads >= 4 ? least * 2 : least, slowest_read_every_ms));
		busy = false;
		QMetaObject::invokeMethod(this, [this, read, found, width, height]() {
			if(read && active)
				Show(found, width, height);
		}, Qt::QueuedConnection);
	});
}

void PromptHints::Finish()
{
	SetActive(false);
	worker.waitForDone();
}

bool PromptHints::ReadFrame(const AVFrame *frame, std::vector<prompts::Prompt> *found)
{
	AVFrame *copy = nullptr;
	if(frame->hw_frames_ctx)
	{
		copy = av_frame_alloc();
		// The copy holds the graphics card's queue, which the game needs too. At the lowest priority a
		// busy PC could stop this thread right there and the game would wait for it.
		QThread *here = QThread::currentThread();
		const bool lowest = here->priority() == QThread::LowestPriority;
		if(lowest)
			here->setPriority(QThread::NormalPriority);
		const bool copied = copy && av_hwframe_transfer_data(copy, frame, 0) >= 0;
		if(lowest)
			here->setPriority(QThread::LowestPriority);
		if(!copied)
		{
			av_frame_free(&copy);
			return false;
		}
	}
	const AVFrame *picture = copy ? copy : frame;
	const AVPixFmtDescriptor *format = av_pix_fmt_desc_get(static_cast<AVPixelFormat>(picture->format));
	const bool readable = format && picture->data[0] && !(format->flags & (AV_PIX_FMT_FLAG_RGB | AV_PIX_FMT_FLAG_BE | AV_PIX_FMT_FLAG_HWACCEL))
			&& (format->comp[0].depth == 8 || format->comp[0].shift == 6);
	if(readable)
	{
		// With 16 bits a pixel the upper byte is enough
		const int step = format->comp[0].step;
		const bool hdr = frame->color_trc == AVCOL_TRC_SMPTE2084;
		*found = prompts::Read(picture->data[0] + (step > 1 ? 1 : 0), picture->width, picture->height, picture->linesize[0], step, hdr ? 115 : 160);
	}
	av_frame_free(&copy);
	return readable;
}

void PromptHints::Show(const std::vector<prompts::Prompt> &found, int width, int height)
{
	const auto name = [](const QVariant &place) { return place.toMap().value(QStringLiteral("button")).toString(); };
	const auto away = [&](const QVariant &place, const prompts::Prompt &p) {
		const QVariantMap was = place.toMap();
		return QPointF(std::fabs(was.value(QStringLiteral("x")).toDouble() - p.x / width),
				std::fabs(was.value(QStringLiteral("y")).toDouble() - p.y / height));
	};
	const auto entry = [&](const prompts::Prompt &p) {
		return QVariantMap {
			{ QStringLiteral("button"), QString::fromLatin1(p.button) },
			{ QStringLiteral("x"), static_cast<double>(p.x) / width },
			{ QStringLiteral("y"), static_cast<double>(p.y) / height },
			{ QStringLiteral("size"), static_cast<double>(p.size) / height },
		};
	};
	std::vector<bool> used(found.size(), false);
	QList<bool> seen(shown.size(), false);
	bool changed = false, missing = false;

	// What's shown stays put. Compression moves the edges by a pixel or so, which doesn't count.
	for(qsizetype i = 0; i < shown.size(); i++)
	{
		for(size_t f = 0; f < found.size() && !seen[i]; f++)
		{
			const QPointF d = away(shown[i], found[f]);
			seen[i] = !used[f] && name(shown[i]) == QLatin1String(found[f].button) && d.x() < 0.002 && d.y() < 0.0035;
			if(seen[i])
				used[f] = true;
		}
	}
	for(qsizetype i = 0; i < shown.size(); i++)
	{
		if(seen[i] || name(shown[i]).isEmpty())
			continue;
		// The same button close by: it moved, as those over a car or a door do
		for(size_t f = 0; f < found.size() && !seen[i]; f++)
		{
			const QPointF d = away(shown[i], found[f]);
			if(used[f] || name(shown[i]) != QLatin1String(found[f].button) || d.x() > 0.05 || d.y() > 0.07)
				continue;
			used[f] = seen[i] = changed = true;
			shown[i] = entry(found[f]);
		}
		if(seen[i])
			continue;
		// Through one blurry picture it stays, so the keys don't blink
		missing = true;
		if(missed[i])
		{
			shown[i] = QVariantMap {
				{ QStringLiteral("button"), QString() }, { QStringLiteral("x"), 0.0 }, { QStringLiteral("y"), 0.0 }, { QStringLiteral("size"), 0.0 },
			};
			seen[i] = changed = true;
		}
	}
	for(size_t f = 0; f < found.size(); f++)
	{
		if(used[f])
			continue;
		qsizetype place = 0;
		while(place < shown.size() && !name(shown[place]).isEmpty())
			place++;
		if(place >= 24)
			break;
		if(place == shown.size())
		{
			shown.append(QVariant());
			seen.append(true);
		}
		shown[place] = entry(found[f]);
		seen[place] = changed = true;
	}
	while(!shown.isEmpty() && name(shown.last()).isEmpty())
	{
		shown.removeLast();
		seen.removeLast();
	}
	missed.clear();
	for(const bool there : std::as_const(seen))
		missed.append(!there);
	same_reads = changed || missing || shown.isEmpty() ? 0 : same_reads + 1;
	if(!changed)
		return;
	shape = static_cast<double>(width) / height;
	emit promptsChanged();
}
