// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <prompthints.h>
#include <rentpad.h>

#include <QSettings>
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
	active = value;
	failures = 0;
	if(!active)
		Clear();
	emit activeChanged();
}

void PromptHints::Clear()
{
	missed.clear();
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
		// Never more than about a fifteenth of one processor core
		gap_ms = static_cast<int>(std::clamp<qint64>(took.elapsed() * 15, least, slowest_read_every_ms));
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
		if(!copy || av_hwframe_transfer_data(copy, frame, 0) < 0)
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
	const auto close_to = [](const QVariantMap &was, const QString &button, double x, double y) {
		// Compression moves the edges by a pixel or so
		return was.value(QStringLiteral("button")).toString() == button
				&& std::fabs(was.value(QStringLiteral("x")).toDouble() - x) < 0.002
				&& std::fabs(was.value(QStringLiteral("y")).toDouble() - y) < 0.0035;
	};
	std::vector<bool> used(found.size(), false);
	QVariantList next;
	QList<bool> next_missed;
	bool changed = false;

	// What's shown stays put, also through one blurry picture, so the keys don't blink
	for(qsizetype i = 0; i < shown.size(); i++)
	{
		const QVariantMap was = shown[i].toMap();
		bool seen = false;
		for(size_t f = 0; f < found.size() && !seen; f++)
		{
			seen = !used[f] && close_to(was, QString::fromLatin1(found[f].button), found[f].x / width, found[f].y / height);
			if(seen)
				used[f] = true;
		}
		if(!seen && missed[i])
		{
			changed = true;
			continue;
		}
		next.append(shown[i]);
		next_missed.append(!seen);
	}
	for(size_t f = 0; f < found.size() && next.size() < 24; f++)
	{
		if(used[f])
			continue;
		changed = true;
		next.append(QVariantMap{
			{ QStringLiteral("button"), QString::fromLatin1(found[f].button) },
			{ QStringLiteral("x"), static_cast<double>(found[f].x) / width },
			{ QStringLiteral("y"), static_cast<double>(found[f].y) / height },
			{ QStringLiteral("size"), static_cast<double>(found[f].size) / height },
		});
		next_missed.append(false);
	}
	missed = next_missed;
	if(!changed)
		return;
	shown = next;
	shape = static_cast<double>(width) / height;
	emit promptsChanged();
}
