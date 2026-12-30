"""The Ulster Model Car Club's barriers, from Joe's photos: white plastic pipe, scuffed along
its sides, with black tape round it here and there. Makes assets/textures/downpipe/pipe_umcc.jpg
from pipe_diff.jpg's size (u goes round it, v along 4 m of it).

  python tools/make_umcc_pipe.py [the website's public/textures/downpipe]
"""
import sys
import numpy as np
from PIL import Image

HERE = "assets/textures/downpipe/"
rng = np.random.default_rng(47)
W, H = Image.open(HERE + "pipe_diff.jpg").size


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
paint = np.array([0.88, 0.875, 0.85]) * (0.94 + 0.1 * noise(26, 10))[..., None]
streaks = 0.3 * noise(18, 30) + 0.35 * noise(50, 90) + 0.2 * noise(150, 128) + 0.15 * noise(10, 8)
worn = np.clip((streaks - 0.60) * 6, 0, 1) * side + np.clip((streaks - 0.72) * 7, 0, 1) * (1 - side) * 0.45
worn = np.clip(worn * (0.75 + 0.5 * noise(400, 100)), 0, 0.75)[..., None]
out = paint * (1 - worn) + np.array([0.20, 0.19, 0.185]) * worn
# The tape: a few bands, one of them two together, their edges not quite straight.
v = (np.arange(H) + 0.5)[:, None] / H * 4.0
wobble = 0.006 * (noise(1, 7) - 0.5)
tape = np.zeros((H, W))
for at, wide in ((0.42, 0.05), (1.31, 0.05), (1.42, 0.045), (2.36, 0.05), (3.27, 0.075)):
    tape = np.maximum(tape, np.clip((wide / 2 - np.abs(v - at - wobble)) * H / 4.0 + 0.5, 0, 1))
tape = tape[..., None]
black = np.array([0.055, 0.055, 0.06]) * (0.8 + 0.5 * noise(300, 24))[..., None]
image = Image.fromarray((np.clip(out * (1 - tape) + black * tape, 0, 1) * 255).astype(np.uint8))
image.save(HERE + "pipe_umcc.jpg", quality=88)
for folder in sys.argv[1:]:  # (the website counts along it the other way)
    image.transpose(Image.FLIP_TOP_BOTTOM).save(folder.rstrip("/") + "/pipe_umcc.jpg", quality=88)
