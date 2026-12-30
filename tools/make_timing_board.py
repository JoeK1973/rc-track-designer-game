"""Draws the front of the timing board on a stand (scripts/timing_board.gd and the
website's components/drive/timingBoard.ts), all but its LEDs: our own drawing of
the usual club board, with a time, round, heat, laps and the first ten places.

  python tools/make_timing_board.py [the website's public/textures folder]
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
UP = 3
W, H = 500, 1000
im = Image.new("RGB", (W * UP, H * UP), (38, 32, 31))
d = ImageDraw.Draw(im)
SILVER = (176, 176, 172)
WHITE = (226, 224, 218)


def font(size):
    for name in ("ariblk.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size * UP)
        except OSError:
            pass
    raise SystemExit("no bold font")


def label(text, x, y, size, box=None):
    """A thin white box, its label standing in a gap in the top edge."""
    f = font(size)
    wide = d.textlength(text, font=f) / UP
    if box:
        x0, y0, x1, y1 = box
        for a, b in (((x0, y0), (x - wide / 2 - 5, y0)), ((x + wide / 2 + 5, y0), (x1, y0)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y1), (x1, y1))):
            d.line([a[0] * UP, a[1] * UP, b[0] * UP, b[1] * UP], fill=WHITE, width=2 * UP + 1)
    d.text((x * UP, y * UP), text, font=f, fill=WHITE, anchor="mm")


label("TIME", 253, 40, 34, (75, 40, 431, 172))
label("RND", 65, 203, 24, (22, 203, 108, 326))
label("HEAT", 402, 203, 24, (328, 203, 478, 326))
label("LAPS", 250, 347, 32, (166, 347, 334, 481))
label("POSITION", 250, 540, 38)
for i in range(10):
    x, y = 62 + 94 * (i % 5), 590 + 185 * (i // 5)
    label(str(i + 1), x, y, 26, (x - 43, y, x + 43, y + 148))
for y0, y1 in ((0, 500), (500, 1000)):
    d.rectangle([0, y0 * UP, W * UP - 1, y1 * UP - 1], outline=SILVER, width=9 * UP)
im = im.resize((512, 1024), Image.LANCZOS)
for folder in [HERE, *sys.argv[1:]]:
    im.save(os.path.join(folder, "timing_board.png"))
