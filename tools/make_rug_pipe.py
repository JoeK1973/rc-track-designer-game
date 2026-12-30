"""The Rug Racers' barriers: worn white timber with orange tape along the top and
the club's name stencilled on the sides. Makes assets/textures/downpipe/pipe_rug.jpg
from pipe_diff.jpg (u goes round the pipe, v along 4 m of it).

  python tools/make_rug_pipe.py [the website's public/textures/downpipe]
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = "assets/textures/downpipe/"
rng = np.random.default_rng(11)
base = np.asarray(Image.open(HERE + "pipe_diff.jpg").convert("RGB")).astype(float) / 255
H, W = base.shape[:2]


def noise(cells_v, cells_u):
    """Smooth noise that tiles, 0 to 1."""
    grid = rng.random((cells_v, cells_u))
    v, u = np.arange(H) / H * cells_v, np.arange(W) / W * cells_u
    i, j = v.astype(int), u.astype(int)
    fv, fu = v - i, u - j
    fv, fu = (fv * fv * (3 - 2 * fv))[:, None], (fu * fu * (3 - 2 * fu))[None]
    g = lambda a, b: grid[np.ix_(a % cells_v, b % cells_u)]
    return (g(i, j) * (1 - fu) + g(i, j + 1) * fu) * (1 - fv) + (g(i + 1, j) * (1 - fu) + g(i + 1, j + 1) * fu) * fv


u = np.arange(W) / W
side = np.maximum(np.exp(-(((u - 0.125) / 0.11) ** 4)), np.exp(-(((u - 0.625) / 0.11) ** 4)))[None]
paint = np.array([0.80, 0.79, 0.76]) * (0.94 + 0.1 * noise(30, 12))[..., None]
# The name, once each 4 m on both sides, reading the right way from each.
font = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", 300)
box = font.getbbox("RUG RACERS")
name = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
ImageDraw.Draw(name).text((-box[0], -box[1]), "RUG RACERS", font=font, fill=255)
long, high = int(H * 0.42 / 4.0), int(W * 0.13)
name = np.asarray(name.resize((long, high), Image.LANCZOS)).astype(float) / 255
ink = np.zeros((H, W))
for middle, turn, at in ((0.125, False, 0.3), (0.625, True, 0.62)):
    t = name[:, ::-1] if turn else name[::-1]
    r, c = int(H * at), int(W * middle - high / 2)
    ink[r:r + long, c:c + high] = t.T
paint = paint * (1 - 0.88 * ink[..., None])
streaks = 0.3 * noise(22, 40) + 0.35 * noise(60, 100) + 0.2 * noise(150, 128) + 0.15 * noise(12, 8)
worn = np.clip((streaks - 0.52) * 7, 0, 1) * side + np.clip((streaks - 0.70) * 7, 0, 1) * (1 - side) * 0.5
worn = np.clip(worn * (0.75 + 0.5 * noise(400, 100)), 0, 0.85)[..., None]
out = paint * (1 - worn) + np.array([0.10, 0.10, 0.105]) * worn
# Orange tape down the top, its edges not quite straight.
edge = 0.085 + 0.006 * (noise(9, 1)[:, :1] - 0.5)
tape = np.clip((edge - np.abs(u[None] - 0.375)) * W * 0.8, 0, 1)[..., None]
orange = np.array([0.80, 0.17, 0.03]) * (0.93 + 0.1 * noise(40, 16))[..., None] * (1 - 0.45 * np.clip((streaks - 0.63) * 6, 0, 1))[..., None]
out = out * (1 - tape) + orange * tape
image = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
image.save(HERE + "pipe_rug.jpg", quality=88)
for folder in sys.argv[1:]: # (the website counts along it the other way)
    image.transpose(Image.FLIP_TOP_BOTTOM).save(folder.rstrip("/") + "/pipe_rug.jpg", quality=88)
