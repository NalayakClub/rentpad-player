// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <prompthints.h>

#include <QSettings>
#include <QVariantMap>

#include <cmath>

extern "C" {
#include <libavutil/frame.h>
#include <libavutil/hwcontext.h>
#include <libavutil/pixdesc.h>
}

static constexpr int read_every_ms = 150;

PromptHints::PromptHints(QObject *parent) : QObject(parent)
{
	worker.setMaxThreadCount(1);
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
	active = value;
	failures = 0;
	if(!active)
		Clear();
	emit activeChanged();
}

void PromptHints::Clear()
{
	empty_reads = 0;
	if(shown.isEmpty())
		return;
	shown.clear();
	emit promptsChanged();
}

void PromptHints::Offer(const AVFrame *drawn)
{
	// A PC that can't hand over its pictures isn't asked again
	if(!active || !drawn || failures >= 3 || clock.elapsed() - last_ms < read_every_ms)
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
	worker.start([this, mine]() mutable {
		std::vector<prompts::Prompt> found;
		const bool read = ReadFrame(mine, &found);
		const int width = mine->width, height = mine->height;
		av_frame_free(&mine);
		failures = read ? 0 : failures + 1;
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
	// One blurry picture shouldn't make the hints blink
	if(found.empty() && ++empty_reads < 2)
		return;
	if(!found.empty())
		empty_reads = 0;

	QVariantList next;
	bool changed = false;
	for(const auto &p : found)
	{
		if(next.size() >= 24)
			break;
		const QString button = QString::fromLatin1(p.button);
		double x = p.x / width, y = p.y / height, size = p.size / height;
		// Compression moves the edges by a pixel or so: stay put unless the button really moved
		bool same = false;
		for(const QVariant &old : std::as_const(shown))
		{
			const QVariantMap was = old.toMap();
			if(was.value(QStringLiteral("button")).toString() == button
					&& std::fabs(was.value(QStringLiteral("x")).toDouble() - x) < 0.002
					&& std::fabs(was.value(QStringLiteral("y")).toDouble() - y) < 0.0035)
			{
				next.append(old);
				same = true;
				break;
			}
		}
		if(same)
			continue;
		changed = true;
		next.append(QVariantMap{
			{ QStringLiteral("button"), button },
			{ QStringLiteral("x"), x },
			{ QStringLiteral("y"), y },
			{ QStringLiteral("size"), size },
		});
	}
	if(!changed && next.size() == shown.size())
		return;
	shown = next;
	shape = height > 0 ? static_cast<double>(width) / height : 16.0 / 9.0;
	emit promptsChanged();
}
