"""The Kettering club's barriers, from Joe's photos: the white boards round the track,
scuffed and marked, and the black ones on it with red and white striped tape along the top.
Makes assets/textures/downpipe/pipe_kettering.jpg from pipe_diff.jpg (u goes round it, v
along 4 m of it) and assets/textures/tape/tape_kettering.jpg (v along 0.3 m).

  python tools/make_kettering_pipe.py [the website's public/textures]
"""
import sys
import numpy as np
from PIL import Image

HERE = "assets/textures/"
rng = np.random.default_rng(31)


def noise(H, W, cells_v, cells_u):
    """Smooth noise that tiles, 0 to 1."""
    grid = rng.random((cells_v, cells_u))
    v, u = np.arange(H) / H * cells_v, np.arange(W) / W * cells_u
    i, j = v.astype(int), u.astype(int)
    fv, fu = v - i, u - j
    fv, fu = (fv * fv * (3 - 2 * fv))[:, None], (fu * fu * (3 - 2 * fu))[None]
    g = lambda a, b: grid[np.ix_(a % cells_v, b % cells_u)]
    return (g(i, j) * (1 - fu) + g(i, j + 1) * fu) * (1 - fv) + (g(i + 1, j) * (1 - fu) + g(i + 1, j + 1) * fu) * fv


def save(out, name):
    image = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
    image.save(HERE + name, quality=88)
    for folder in sys.argv[1:]:  # (the website counts along it the other way)
        image.transpose(Image.FLIP_TOP_BOTTOM).save(folder.rstrip("/") + "/" + name, quality=88)


W, H = Image.open(HERE + "downpipe/pipe_diff.jpg").size
u = np.arange(W) / W
side = np.maximum(np.exp(-(((u - 0.125) / 0.11) ** 4)), np.exp(-(((u - 0.625) / 0.11) ** 4)))[None]
paint = np.array([0.86, 0.85, 0.82]) * (0.94 + 0.1 * noise(H, W, 26, 10))[..., None]
streaks = 0.3 * noise(H, W, 18, 30) + 0.35 * noise(H, W, 50, 90) + 0.2 * noise(H, W, 150, 128) + 0.15 * noise(H, W, 10, 8)
worn = np.clip((streaks - 0.60) * 6, 0, 1) * side + np.clip((streaks - 0.70) * 7, 0, 1) * (1 - side) * 0.45
worn = np.clip(worn * (0.75 + 0.5 * noise(H, W, 400, 100)), 0, 0.8)[..., None]
save(paint * (1 - worn) + np.array([0.20, 0.17, 0.15]) * worn, "downpipe/pipe_kettering.jpg")

# The black beams: 64 mm wide and 50 mm high, so round them the sides are 50 of 228 mm.
# u starts at the foot of one side; the top is the next stretch.
W = H = 512
u, v = (np.arange(W) + 0.5) / W, (np.arange(H) + 0.5) / H
black = np.array([0.045, 0.046, 0.05]) * (0.8 + 0.5 * noise(H, W, 14, 20))[..., None]
round_ = 2 * (64 + 50) - 8 * 8 + 2 * np.pi * 8  # rounded corners
top = ((50 - 16 + 4 * np.pi / 2 * 2) + 24) / round_  # its middle
across = (u - top) * round_ / 1000.0  # metres from the middle of the top
stripe = ((v[:, None] * 0.3 + across[None] * 0.75) / 0.1) % 1.0
edge = 0.02
red = np.clip((0.5 - np.abs(stripe - 0.5) - 0.25) / edge + 0.5, 0, 1)[..., None]
tape = np.array([0.88, 0.86, 0.82]) * (1 - red) + np.array([0.74, 0.07, 0.07]) * red
scuff = np.clip((0.5 * noise(H, W, 9, 40) + 0.5 * noise(H, W, 40, 90) - 0.62) * 6, 0, 0.7)[..., None]
tape = tape * (1 - scuff) + np.array([0.3, 0.28, 0.27]) * scuff
on = np.clip((0.027 - np.abs(across)) * W / 0.45 + 0.5, 0, 1)[None, :, None]
save(black * (1 - on) + tape * on, "tape/tape_kettering.jpg")
