// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <pctest.h>
#include <qmlmainwindow.h>

#include <chiaki/ffmpegdecoder.h>
#include <chiaki/log.h>
#include <prompthints.h>

#include <thread>

#define PL_LIBAV_IMPLEMENTATION 0
#include <libplacebo/utils/libav.h>

extern "C" {
#include <libavutil/hwcontext.h>
#include <libavutil/frame.h>
}

#include <QElapsedTimer>
#include <QFile>
#include <QOffscreenSurface>
#include <QOpenGLContext>
#include <QOpenGLFunctions>
#include <QtEndian>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <vector>

#ifdef Q_OS_WIN
#include <windows.h>
#endif

static constexpr int test_width = 1920;
static constexpr int test_height = 1080;

// The clip has four plain squares that never move, see tools/preview/make_check_clip.py
static constexpr int square_count = 4;
static constexpr int square_first_x = 600;
static constexpr int square_step_x = 240;
static constexpr int square_y = 540;
static constexpr int square_colors[square_count][3] = { { 187, 44, 43 }, { 43, 159, 60 }, { 42, 76, 189 }, { 190, 189, 192 } };
static constexpr int color_tolerance = 28;

static void Say(const QByteArray &line)
{
	const QByteArray out = line + '\n';
#ifdef Q_OS_WIN
	// Straight to the pipe: a window program's stdout may not be set up, and nothing may be lost
	// in a buffer when the driver crashes.
	DWORD written = 0;
	WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), out.constData(), static_cast<DWORD>(out.size()), &written, nullptr);
#else
	fwrite(out.constData(), 1, out.size(), stdout);
	fflush(stdout);
#endif
}

[[noreturn]] static void Finish(int code)
{
#ifdef Q_OS_WIN
	TerminateProcess(GetCurrentProcess(), static_cast<UINT>(code));
#endif
	std::_Exit(code);
}

[[noreturn]] static void Stop(const QByteArray &why)
{
	Say("problem " + why);
	Finish(1);
}

namespace
{

struct Graphics
{
	bool vulkan = false;
	bool nvidia = false;
	pl_log log = nullptr;
	pl_vk_inst vk_inst = nullptr;
	pl_vulkan vk = nullptr;
	int decode_queue = -1;
	const struct pl_render_params *enlarge = nullptr; // only when comparing speeds
	pl_opengl gl = nullptr;
	pl_gpu gpu = nullptr;
	pl_renderer renderer = nullptr;
	pl_tex target = nullptr;
	pl_tex tex[4] = {};
};

}

static void OpenVulkan(Graphics *g)
{
	struct pl_vk_inst_params inst_params = {};
	g->vk_inst = pl_vk_inst_create(g->log, &inst_params);
	if(!g->vk_inst)
		Stop("no Vulkan");

	const char *extensions[] = {
		VK_KHR_VIDEO_QUEUE_EXTENSION_NAME,
		VK_KHR_VIDEO_DECODE_QUEUE_EXTENSION_NAME,
		VK_KHR_VIDEO_DECODE_H264_EXTENSION_NAME,
		VK_KHR_VIDEO_DECODE_H265_EXTENSION_NAME,
	};
	struct pl_vulkan_params params = {
		.instance = g->vk_inst->instance,
		.get_proc_addr = g->vk_inst->get_proc_addr,
		.allow_software = true,
		PL_VULKAN_DEFAULTS
		.extra_queues = VK_QUEUE_VIDEO_DECODE_BIT_KHR,
		.opt_extensions = extensions,
		.num_opt_extensions = 4,
	};
	g->vk = pl_vulkan_create(g->log, &params);
	if(!g->vk)
		Stop("no Vulkan graphics card");
	g->gpu = g->vk->gpu;

	const auto get_properties = reinterpret_cast<PFN_vkGetPhysicalDeviceProperties>(
			g->vk_inst->get_proc_addr(g->vk_inst->instance, "vkGetPhysicalDeviceProperties"));
	const auto get_queues = reinterpret_cast<PFN_vkGetPhysicalDeviceQueueFamilyProperties>(
			g->vk_inst->get_proc_addr(g->vk_inst->instance, "vkGetPhysicalDeviceQueueFamilyProperties"));
	if(!get_properties || !get_queues)
		Stop("incomplete Vulkan");
	VkPhysicalDeviceProperties properties = {};
	get_properties(g->vk->phys_device, &properties);
	g->nvidia = properties.vendorID == 0x10de;
	Say("gpu " + QByteArray(properties.deviceName).simplified());

	uint32_t count = 0;
	get_queues(g->vk->phys_device, &count, nullptr);
	std::vector<VkQueueFamilyProperties> queues(count);
	get_queues(g->vk->phys_device, &count, queues.data());
	for(uint32_t i = 0; i < count && g->decode_queue < 0; i++)
	{
		if(queues[i].queueFlags & VK_QUEUE_VIDEO_DECODE_BIT_KHR)
			g->decode_queue = static_cast<int>(i);
	}
}

static void OpenOpenGL(Graphics *g)
{
	QSurfaceFormat format = QSurfaceFormat::defaultFormat();
	format.setRenderableType(QSurfaceFormat::OpenGL);
	format.setAlphaBufferSize(8);
	format.setDepthBufferSize(24);
	format.setStencilBufferSize(8);
	auto *context = new QOpenGLContext();
	context->setFormat(format);
	if(QOpenGLContext *share = QOpenGLContext::globalShareContext())
		context->setShareContext(share);
	if(!context->create())
		Stop("no OpenGL");
	auto *surface = new QOffscreenSurface();
	surface->setFormat(context->format());
	surface->create();
	if(!surface->isValid() || !context->makeCurrent(surface))
		Stop("no OpenGL surface");

	const auto text = [context](GLenum name) {
		return QByteArray(reinterpret_cast<const char *>(context->functions()->glGetString(name)));
	};
	g->nvidia = text(GL_VENDOR).toLower().contains("nvidia");
	Say("gpu " + text(GL_RENDERER).simplified());

	struct pl_opengl_params params = {
		.get_proc_addr_ex = [](void *ctx, const char *name) -> pl_voidfunc_t {
			return reinterpret_cast<pl_voidfunc_t>(static_cast<QOpenGLContext *>(ctx)->getProcAddress(name));
		},
		.proc_ctx = context,
		.allow_software = true,
	};
	g->gl = pl_opengl_create(g->log, &params);
	if(!g->gl)
		Stop("OpenGL is too old");
	g->gpu = g->gl->gpu;
}

static bool Draw(Graphics *g, AVFrame *frame)
{
	struct pl_frame image = {};
	struct pl_avframe_params map = {};
	map.frame = frame;
	map.tex = g->tex;
	if(!pl_map_avframe_ex(g->gpu, &image, &map))
		return false;

	struct pl_frame target = {};
	target.num_planes = 1;
	target.planes[0].texture = g->target;
	target.planes[0].components = 4;
	for(int i = 0; i < 4; i++)
		target.planes[0].component_mapping[i] = i;
	target.repr = pl_color_repr_rgb;
	target.color = pl_color_space_bt709; // same as the clip, so the numbers can be compared
	if(g->enlarge && frame->width == test_width)
		image.crop = { 0, 0, 1280, 720 };
	const bool ok = image.num_planes > 0 && pl_render_image(g->renderer, &image, &target, g->enlarge ? g->enlarge : &pl_render_default_params);
	pl_unmap_avframe(g->gpu, &image);
	return ok;
}

// The same kind of picture the app shows while it connects
static void DrawFirstPicture(Graphics *g)
{
	AVFrame *frame = av_frame_alloc();
	frame->format = g->vulkan ? AV_PIX_FMT_YUV420P : AV_PIX_FMT_NV12;
	frame->width = test_width;
	frame->height = test_height;
	frame->colorspace = AVCOL_SPC_BT709;
	frame->color_range = AVCOL_RANGE_MPEG;
	frame->color_primaries = AVCOL_PRI_BT709;
	frame->color_trc = AVCOL_TRC_BT709;
	if(av_frame_get_buffer(frame, 32) < 0)
		Stop("out of memory");
	for(int plane = 0; plane < 3 && frame->data[plane]; plane++)
		memset(frame->data[plane], plane ? 128 : 16, static_cast<size_t>(frame->linesize[plane]) * (plane ? test_height / 2 : test_height));
	for(int i = 0; i < 3; i++)
	{
		if(!Draw(g, frame))
			Stop("the picture was not drawn");
	}
	pl_gpu_finish(g->gpu);
	av_frame_free(&frame);
}

static bool ColorsAreRight(Graphics *g, QByteArray *seen)
{
	std::vector<uint8_t> pixels(static_cast<size_t>(test_width) * test_height * 4);
	struct pl_tex_transfer_params download = {};
	download.tex = g->target;
	download.ptr = pixels.data();
	if(!pl_tex_download(g->gpu, &download))
	{
		*seen = "unreadable";
		return false;
	}
	bool ok = true;
	for(int i = 0; i < square_count; i++)
	{
		const uint8_t *pixel = &pixels[(static_cast<size_t>(square_y) * test_width + square_first_x + i * square_step_x) * 4];
		for(int c = 0; c < 3; c++)
		{
			ok = ok && std::abs(pixel[c] - square_colors[i][c]) <= color_tolerance;
			*seen += QByteArray::number(pixel[c]) + (c < 2 ? "," : " ");
		}
	}
	return ok;
}

static std::vector<QByteArray> ReadClip()
{
	QFile file(QStringLiteral(":/rentpad/check-clip.bin"));
	if(!file.open(QIODevice::ReadOnly))
		Stop("the clip is missing");
	const QByteArray data = file.readAll();
	std::vector<QByteArray> pictures;
	qsizetype at = 0;
	while(at + 4 <= data.size())
	{
		const qsizetype size = qFromLittleEndian<quint32>(data.constData() + at);
		at += 4;
		if(size <= 0 || at + size > data.size())
			Stop("the clip is damaged");
		// the decoder reads a little past the end
		pictures.push_back(data.mid(at, size) + QByteArray(AV_INPUT_BUFFER_PADDING_SIZE, 0));
		at += size;
	}
	return pictures;
}

static void PlayClip(Graphics *g, QString decoder, bool read)
{
	AVBufferRef *device = nullptr;
	const bool automatic = decoder == QLatin1String("auto");
	if(g->vulkan && (automatic || decoder == QLatin1String("vulkan")) && g->decode_queue >= 0)
		device = CreateVulkanDecodeDevice(g->vk_inst, g->vk, g->decode_queue);
	if(device)
		decoder = QStringLiteral("vulkan");
	else if(automatic)
		decoder = g->nvidia ? QStringLiteral("cuda") : QStringLiteral("d3d11va");
	else if(decoder == QLatin1String("vulkan"))
		Stop("no Vulkan video");
	Say("decoder " + decoder.toLatin1());

	const std::vector<QByteArray> pictures = ReadClip();
	ChiakiLog log;
	chiaki_log_init(&log, 0, nullptr, nullptr);
	ChiakiFfmpegDecoder video = {};
	const QByteArray name = decoder.toLatin1();
	if(chiaki_ffmpeg_decoder_init(&video, &log, CHIAKI_CODEC_H265, 60,
			decoder == QLatin1String("none") ? nullptr : name.constData(), device,
			[](ChiakiFfmpegDecoder *, void *) {}, nullptr) != CHIAKI_ERR_SUCCESS)
		Stop("the decoder did not start");

	QElapsedTimer clock;
	int drawn = 0, timed = 0, reads = 0;
	double read_ms = 0.0;
	std::thread reader;
	const int rounds = 3;
	// The first round gets the driver going and isn't timed
	for(int round = 0; round < rounds; round++)
	{
		if(round == 1)
		{
			pl_gpu_finish(g->gpu);
			clock.start();
		}
		for(const QByteArray &picture : pictures)
		{
			QByteArray packet = picture;
			if(!chiaki_ffmpeg_decoder_video_sample_cb(reinterpret_cast<uint8_t *>(packet.data()),
					static_cast<size_t>(packet.size() - AV_INPUT_BUFFER_PADDING_SIZE), 0, false, &video))
				Stop("the decoder refused a picture");
			int32_t lost = 0;
			ChiakiFfmpegFrame out = chiaki_ffmpeg_decoder_pull_frame(&video, &lost);
			if(!out.frame)
				continue;
			// Same rule as QmlBackend::prepareFrameForPresentation on Windows
			if(out.frame->hw_frames_ctx && !(g->vulkan && out.frame->format == AV_PIX_FMT_VULKAN))
			{
				AVFrame *copy = av_frame_alloc();
				if(av_hwframe_transfer_data(copy, out.frame, 0) < 0)
					Stop("the decoded picture could not be copied");
				av_frame_copy_props(copy, out.frame);
				av_frame_free(&out.frame);
				out.frame = copy;
			}
			if(!Draw(g, out.frame))
				Stop("a decoded picture was not drawn");
			// Once it's drawn, while the next ones are decoded and drawn, like in a game
			if(read && drawn % 9 == 0)
			{
				if(reader.joinable())
					reader.join();
				reader = std::thread([&reads, &read_ms, copy = av_frame_clone(out.frame)]() mutable {
					QElapsedTimer took;
					took.start();
					std::vector<prompts::Prompt> found;
					if(PromptHints::ReadFrame(copy, &found))
					{
						reads++;
						read_ms = std::max(read_ms, took.nsecsElapsed() / 1e6);
					}
					av_frame_free(&copy);
				});
			}
			av_frame_free(&out.frame);
			drawn++;
			if(round > 0)
				timed++;
		}
		// A very slow PC has shown enough after one timed round
		if(round > 0 && clock.elapsed() > 4000)
			break;
	}
	pl_gpu_finish(g->gpu);
	if(reader.joinable())
		reader.join();
	const double seconds = std::max<qint64>(1, clock.elapsed()) / 1000.0;
	if(drawn < static_cast<int>(pictures.size()))
		Stop("pictures went missing");
	QByteArray seen;
	if(!g->enlarge && !ColorsAreRight(g, &seen))
		Stop("wrong colours " + seen.trimmed());
	Say("video " + QByteArray::number(timed / seconds, 'f', 1));
	if(read)
		Say("read " + QByteArray::number(reads) + " pictures, slowest " + QByteArray::number(read_ms, 'f', 1) + " ms");
}

void RunPcTest(const QString &renderer, const QString &decoder, bool read, const QString &picture)
{
#ifdef Q_OS_WIN
	// A crash here is an answer, not something to show the player or keep a memory dump of
	SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);
#endif
	Graphics g;
	g.vulkan = renderer != QLatin1String("opengl");
	if(!picture.isEmpty())
		g.enlarge = picture == QLatin1String("fast") ? &pl_render_fast_params : picture == QLatin1String("high") ? &pl_render_high_quality_params : &pl_render_default_params;
	struct pl_log_params log_params = {};
	g.log = pl_log_create(PL_API_VER, &log_params);
	if(g.vulkan)
		OpenVulkan(&g);
	else
		OpenOpenGL(&g);

	g.renderer = pl_renderer_create(g.log, g.gpu);
	struct pl_tex_params target = {};
	target.w = test_width;
	target.h = test_height;
	target.format = pl_find_named_fmt(g.gpu, "rgba8");
	target.renderable = true;
	target.host_readable = true;
	g.target = target.format ? pl_tex_create(g.gpu, &target) : nullptr;
	if(!g.renderer || !g.target)
		Stop("nothing to draw on");

	DrawFirstPicture(&g);
	Say("picture");
	PlayClip(&g, decoder, read);
	Say("end");
	Finish(0);
}
