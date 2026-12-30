"""The Holbeach club's barriers: white, their sides rubbed black by years of
tyres, with black tape round each joint. Makes assets/textures/downpipe/pipe_worn.jpg
from pipe_diff.jpg (u goes round the pipe, v along 4 m of it).

  python tools/make_worn_pipe.py [the website's public/textures/downpipe]
"""
import sys
import numpy as np
from PIL import Image

HERE = "assets/textures/downpipe/"
rng = np.random.default_rng(7)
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


SIDES = (0.125, 0.625)
u = np.arange(W) / W
# How near the middle of a side: the sides are the first and third quarters.
side = np.maximum(np.exp(-(((u - SIDES[0]) / 0.105) ** 4)), np.exp(-(((u - SIDES[1]) / 0.105) ** 4)))
streaks = 0.3 * noise(22, 40) + 0.35 * noise(60, 100) + 0.2 * noise(150, 128) + 0.15 * noise(12, 8)
worn = np.clip((streaks - 0.46) * 8, 0, 1) * side[None] + np.clip((streaks - 0.66) * 7, 0, 1) * (1 - side[None]) * 0.6
fine = 0.75 + 0.5 * noise(400, 100)
worn = np.clip(worn * fine, 0, 0.94)[..., None]
out = base * 1.06 * (1 - worn) + np.array([0.085, 0.085, 0.09]) * worn
# The tape, a hand's width at one end of every 2 m.
v = np.arange(H) / H * 4.0
for at in (0.0, 2.0):
    d = np.minimum(np.abs(v - at), 4.0 - np.abs(v - at))
    out[d < 0.045] = np.array([0.10, 0.10, 0.105]) * (0.9 + 0.2 * noise(300, 60)[d < 0.045][..., None])
image = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
for folder in [HERE, *[a.rstrip("/") + "/" for a in sys.argv[1:]]]:
    image.save(folder + "pipe_worn.jpg", quality=88)
