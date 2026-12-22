"""Draws the controller button symbols the prompt reader looks for, and writes gui/src/promptshapes.inc.

Our own drawings, 24 x 24, dark on white, filling the button's outline. Needs Pillow and numpy.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parents[1]
FONT = str(root / "gui/res/rentpad/fonts/Barlow-SemiBold.ttf")
N, W = 24, 192
C = W / 2
# name: half height, half width and line width, as part of the button's size
SHAPES = {
    "triangle": (.26, .34, .115), "circle": (.36, .36, .13), "square": (.30, .30, .115), "cross": (.28, .28, .13),
    "l1": (.30, .28, 0), "r1": (.28, .38, 0), "l2": (.24, .40, 0), "r2": (.26, .40, 0), "l3": (.22, .36, 0), "r3": (.22, .40, 0),
    "l": (.22, .16, 0), "r": (.24, .20, 0),
}
def draw(name, a, b, lw):
    im = Image.new("L", (W, W), 255); d = ImageDraw.Draw(im); A, B, L = a * W, b * W, int(lw * W)
    if name == "circle": d.ellipse((C - B, C - A, C + B, C + A), outline=0, width=L)
    elif name == "square": d.rectangle((C - B, C - A, C + B, C + A), outline=0, width=L)
    elif name == "cross":
        d.line((C - B, C - A, C + B, C + A), fill=0, width=L); d.line((C - B, C + A, C + B, C - A), fill=0, width=L)
    elif name == "triangle":
        o = -.05 * W
        d.line([(C, C - A + o), (C + B, C + A + o), (C - B, C + A + o), (C, C - A + o), (C + B, C + A + o)], fill=0, width=L, joint="curve")
    else:
        t = name.upper(); f = ImageFont.truetype(FONT, 160); q = f.getbbox(t)
        g = Image.new("L", (q[2] - q[0], q[3] - q[1]), 0); ImageDraw.Draw(g).text((-q[0], -q[1]), t, fill=255, font=f)
        g = g.resize((int(2 * B), int(2 * A))); im.paste(0, (int(C - g.width / 2), int(C - g.height / 2)), g)
    return np.asarray(im.resize((N, N), Image.BOX))
if __name__ == "__main__":
    out = "// Written by tools/make_button_shapes.py\n"
    for name, p in SHAPES.items():
        out += '{ "%s", {\n' % name + "".join("\t" + ",".join(map(str, row)) + ",\n" for row in draw(name, *p)) + "} },\n"
    (root / "gui/src/promptshapes.inc").write_text(out, encoding="ascii", newline="\n")
