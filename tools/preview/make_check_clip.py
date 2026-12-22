"""Makes gui/res/rentpad/check-clip.bin, the short video the PC check plays: 1080p60 H.265 like a session's.

    python tools/preview/make_check_clip.py     (needs PyAV with libx265)

Each picture is a 32-bit little-endian size and then the data. The four squares in the middle never
move, so the check can look at their colours after the graphics card has drawn them.
"""
import struct
from fractions import Fraction
from pathlib import Path
import av

W, H, FPS, FRAMES = 1920, 1080, 60, 60
SQUARES = ["0xC03030", "0x30A040", "0x3050C0", "0xC0C0C0"]

graph = av.filter.Graph()
last = graph.add("testsrc2", f"size={W}x{H}:rate={FPS}:duration={FRAMES / FPS}")
first = last
for i, colour in enumerate(SQUARES):
    box = graph.add("drawbox", f"x={480 + 240 * i}:y=420:w=240:h=240:color={colour}:t=fill")
    last.link_to(box); last = box
for name, args in (("scale", "out_color_matrix=bt709:out_range=tv"), ("format", "yuv420p"), ("buffersink", None)):
    f = graph.add(name, args) if args else graph.add(name)
    last.link_to(f); last = f
graph.configure()

enc = av.CodecContext.create("libx265", "w")
enc.width, enc.height, enc.pix_fmt = W, H, "yuv420p"
enc.time_base, enc.framerate = Fraction(1, FPS), Fraction(FPS)
enc.bit_rate = 8_000_000
enc.options = {"preset": "medium", "tune": "zerolatency",
               "x265-params": "bframes=0:keyint=600:repeat-headers=1:log-level=error:colorprim=bt709:transfer=bt709:colormatrix=bt709:range=limited"}
packets = []
for i in range(FRAMES):
    frame = graph.pull(); frame.pts = i; frame.time_base = enc.time_base
    packets += [bytes(p) for p in enc.encode(frame)]
packets += [bytes(p) for p in enc.encode(None)]
assert len(packets) == FRAMES and packets[0][:4] == b"\0\0\0\1", (len(packets), packets[0][:8])
out = Path(__file__).resolve().parents[2] / "gui/res/rentpad/check-clip.bin"
out.write_bytes(b"".join(struct.pack("<I", len(p)) + p for p in packets))

dec, shown = av.CodecContext.create("hevc", "r"), 0
for p in packets:
    for frame in dec.decode(av.Packet(p)):
        shown += 1
for frame in dec.decode(None):
    shown += 1
rgb = frame.reformat(format="rgb24", src_colorspace="ITU709")
plane = rgb.planes[0]; data = bytes(plane)
print(out.stat().st_size, "bytes,", shown, "pictures, squares:",
      [tuple(data[540 * plane.line_size + 3 * (600 + 240 * i):][:3]) for i in range(4)])
