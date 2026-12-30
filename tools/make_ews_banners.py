"""The Essex Winter Series hall's banners, flags and boards, all on one picture:
assets/textures/banner/ews_banners.png (used with the club's permission).
Most come from the artwork Joe sent (30 Dec 2026); Schumacher, TI22 and SRT, and the big
banner's cloth, are cut out of his photos, straightened and cleaned up.
Where each stands on the picture is CELLS, the same as in scripts/ews_hall.gd and
the website's ewsHall.ts.

  python tools/make_ews_banners.py <folder with photos/1.png to 14.png and logos/> [the website's public/textures/banner]
"""
import sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1].rstrip("/") + "/photos/"
ART = sys.argv[1].rstrip("/") + "/logos/"
SIZE = 2048
FONTS = "C:/Windows/Fonts/"
BOARDS = ["ews", "schu", "elc", "toni", "hobby", "ruddog", "iris", "rush", "cayote", "zombie", "arc", "mont",
    "lrp", "nosram", "power", "awes", "ti22", "srt"]
FLAGS = ["uk", "canada", "italy", "sweden", "portugal", "france", "germany", "uae", "norway", "brazil", "poland",
    "belgium", "slovakia", "denmark", "netherlands"]
CELLS = {name: ((i % 3) * 683, (i // 3) * 219, 680, 217) for i, name in enumerate(BOARDS)}  # x, y, width, height
CELLS |= {"big": (0, 1316, 1400, 400), "strip": (1410, 1316, 290, 728), "drop": (1710, 1316, 334, 334),
    "tent": (1710, 1654, 334, 110), "laps": (1710, 1768, 160, 276), "art": (1874, 1768, 170, 276),
    "office": (1225, 1883, 172, 50), "welcome": (1225, 1936, 172, 107)}
CELLS |= {name: ((i % 8) * 175, 1720 + (i // 8) * 163, 172, 160) for i, name in enumerate(FLAGS)}
rng = np.random.default_rng(7)

# The two strips' eyelets in photo 1, by which strip, how far across and how far down.
LEFT = [(765, 138, 0, 0), (746, 275, 0, 1), (734, 441, 0, 2), (723, 631, 0, 3), (715, 857, 0, 4), (922, 75, 1, 0), (915, 218, 1, 1), (909, 408, 1, 2), (914, 632, 1, 3)]
RIGHT = [(923, 75, 0, 0), (921, 408, 0, 2), (931, 637, 0, 3), (1138, 135, 1, 1), (1169, 355, 1, 2)]
# Each logo's place on a straightened strip (left or right one), and how much it still leans.
LOGOS = {"schu": ("l", 35, 945, 640, 1012, 0), "toni": ("l", 38, 1033, 642, 1097, 6), "elc": ("l", 62, 1106, 636, 1174, 9), "mont": ("l", 74, 1184, 638, 1264, 9),
    "hobby": ("l", 48, 1266, 660, 1334, 3), "ruddog": ("l", 80, 1354, 648, 1430, 0), "lrp": ("l", 118, 1444, 602, 1542, 0), "power": ("l", 84, 1552, 650, 1624, 0),
    "arc": ("r", 130, 312, 575, 380, 9), "awes": ("r", 110, 376, 564, 437, 12), "cayote": ("r", 85, 436, 578, 484, 7), "rush": ("r", 106, 490, 560, 549, 9),
    "srt": ("r", 173, 550, 495, 628, 4), "ti22": ("r", 206, 640, 472, 716, 0), "zombie": ("r", 168, 738, 522, 810, 4)}
ORDER = ["schu", "toni", "elc", "mont", "hobby", "ruddog", "lrp", "power", "arc", "awes", "cayote", "rush", "srt", "ti22", "zombie"]


def homography(src, dst):
    rows = []
    for (x, y), (u, v) in zip(src, dst):
        rows += [[x, y, 1, 0, 0, 0, -u * x, -u * y, -u], [0, 0, 0, x, y, 1, -v * x, -v * y, -v]]
    h = np.linalg.svd(np.array(rows, float))[2][-1]
    return (h / h[-1]).reshape(3, 3)


def pull(photo, h, w, tall, scale=4):
    """What the photo shows of a flat thing, seen square on; h: from its places to the photo's."""
    im = Image.open(f"{SRC}{photo}.png").convert("RGB")
    a = np.asarray(im.resize((im.width * scale, im.height * scale), Image.BICUBIC), float)
    y, x = np.mgrid[0:tall, 0:w] + 0.5
    p = np.einsum("ij,jyx->iyx", h, np.stack([x, y, np.ones_like(x)]))
    x, y = np.clip(p[0] / p[2] * scale, 0, a.shape[1] - 1.01), np.clip(p[1] / p[2] * scale, 0, a.shape[0] - 1.01)
    i, j = x.astype(int), y.astype(int)
    f, g = (x - i)[..., None], (y - j)[..., None]
    return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g


def flat(photo, corners, w, h):
    """The same from its corners in the photo: top left, top right, bottom right, bottom left."""
    return pull(photo, homography([(0, 0), (w, 0), (w, h), (0, h)], corners), w, h)


def picture(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def ink(im, least=200, at=0.47, soft=0.2):
    """How much of each place is white print, whatever the light on it."""
    g = im.convert("L").filter(ImageFilter.GaussianBlur(1.6))
    small = g.resize((max(1, g.width // 6), max(1, g.height // 6)), Image.BOX)
    lo = np.asarray(small.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(5)).resize(g.size, Image.BICUBIC), float)
    hi = np.asarray(small.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(8)).resize(g.size, Image.BICUBIC), float)
    t = (np.asarray(g, float) - lo) / (np.maximum(hi, least) - lo)
    return picture(np.clip((t - at) / soft, 0, 1) * 255)


def strip(points, first, rows):
    h = homography([(u * 700, (v - first) * 380) for _, _, u, v in points], [(x, y) for x, y, _, _ in points])
    return picture(pull(1, h, 700, int(rows * 380)))


STRIPS = {"l": strip(LEFT, -0.3, 4.4), "r": strip(RIGHT, 0, 4)}


def cut(name):
    side, x0, y0, x1, y1, lean = LOGOS[name]
    im = STRIPS[side].crop((x0, y0 - 4, x1, y1 + 4 + lean))
    m = ink(im.resize((im.width * 2, im.height * 4), Image.BICUBIC))
    m = m.transform(m.size, Image.AFFINE, (1, 0, 0, lean * 4 / m.width, 1, 0), Image.BICUBIC)
    a = np.array(m)
    if lean: # (its neighbours' edges)
        rows = (a > 90).sum(1) > 3
        ends = np.flatnonzero(np.diff(np.concatenate([[0], rows, [0]])))
        bands = sorted(zip(ends[::2], ends[1::2]), key=lambda e: e[0] - e[1])[:2 if name == "awes" else 1]
        first, last = min(b[0] for b in bands), max(b[1] for b in bands)
        a[:max(0, first - 2)] = 0
        a[last + 2:] = 0
    if name == "awes":
        a[:int(a.shape[0] * 0.12), int(a.shape[1] * 0.5):] = 0
    if name == "ti22":
        a[int(a.shape[0] * 0.93):] = 0
    m = Image.fromarray(a)
    return m.crop(m.point(lambda v: 255 * (v > 90)).getbbox())


MASKS = {name: cut(name) for name in LOGOS}


def mark():
    """The club's own white lettering, from the corner of photo 13."""
    im = Image.open(SRC + "13.png").convert("RGB").crop((14, 446, 244, 514))
    m = ink(im.resize((im.width * 5, im.height * 5), Image.BICUBIC), at=0.5)
    return m.crop(m.point(lambda v: 255 * (v > 128)).getbbox())


EWS = mark()


def logo(name, box=None):
    """One of the pictures Joe sent, on white where it's clear."""
    im = Image.open(ART + name + ".png").convert("RGBA")
    page = Image.new("RGBA", im.size, (255, 255, 255, 255))
    page.alpha_composite(im)
    return page.convert("RGB").crop(box or (0, 0, *im.size))


def bigger(im, k):
    return im.resize((im.width * k, im.height * k), Image.LANCZOS)


def mask(name, seen, box=None, k=1):
    """Where one of them has print: seen gives how much (0 to 1) from red, green and blue."""
    a = np.asarray(bigger(logo(name, box), k), float) / 255
    m = picture(np.clip((seen(a[..., 0], a[..., 1], a[..., 2]) - 0.5) * (1 + 0.8 * k) + 0.5, 0, 1) * 255)
    return m.crop(m.point(lambda v: 255 * (v > 100)).getbbox())


def cutout(name, k=1, dark=False):
    """One of them with the page round it taken away: (picture, mask)."""
    im = bigger(logo(name), k)
    g = im.convert("L")
    page = g.point(lambda v: 255 * (v < 70 if dark else v > 190))
    big_page = Image.new("L", (g.width + 4, g.height + 4), 255)
    big_page.paste(page, (2, 2))
    ImageDraw.floodfill(big_page, (0, 0), 128)
    m = big_page.crop((2, 2, g.width + 2, g.height + 2)).point(lambda v: 0 if v == 128 else 255).filter(ImageFilter.GaussianBlur(0.8))
    b = m.point(lambda v: 255 * (v > 128)).getbbox()
    return im.crop(b), m.crop(b)


def lum(r, g, b):
    return 0.3 * r + 0.59 * g + 0.11 * b


def dark(r, g, b):
    return 1 - lum(r, g, b)


def white(r, g, b):
    return np.minimum(np.minimum(r, g), b)


# Which of the strips' can be had from those instead.
MASKS |= {"hobby": mask("hobbywing", lambda r, g, b: white(r, g, b) * 2 - 1, (0, 10, 1624, 232)), "ruddog": mask("ruddog", lambda r, g, b: 1 - g),
    "cayote": mask("cayote", lambda r, g, b: 1.1 - r), "rush": mask("rush", dark, k=2), "awes": mask("awesomatix", lambda r, g, b: 1 - g, k=2),
    "power": mask("power", dark), "lrp": mask("lrp", lambda r, g, b: white(r, g, b) * 2 - 1, (90, 110, 800, 415)),
    "arc": mask("arc", lambda r, g, b: white(r, g, b) * 1.6 - 0.8, (70, 2, 770, 150))}


def fit(m, w, h):
    k = min(w / m.width, h / m.height)
    return m.resize((max(1, int(m.width * k)), max(1, int(m.height * k))), Image.LANCZOS)


def put(im, m, at, share, colour, tall=0.62):
    """A mask printed in a colour (or a picture), its middle at and no wider or taller than these shares."""
    m = fit(m, share * im.width, tall * im.height)
    spot = (int(at[0] * im.width - m.width / 2), int(at[1] * im.height - m.height / 2))
    im.paste(colour.resize(m.size) if isinstance(colour, Image.Image) else colour, spot if isinstance(colour, Image.Image) else (*spot, spot[0] + m.width, spot[1] + m.height), m)
    return im


def words(text, font, slant=0.0):
    f = ImageFont.truetype(FONTS + font, 160)
    b = f.getbbox(text)
    m = Image.new("L", (b[2] - b[0] + 160, b[3] - b[1] + 60), 0)
    ImageDraw.Draw(m).text((80 - b[0], 30 - b[1]), text, font=f, fill=255)
    m = m.transform(m.size, Image.AFFINE, (1, slant, -slant * m.height / 2, 0, 1, 0), Image.BICUBIC)
    return m.crop(m.getbbox())


def cloth(im, amount=0.05):
    """A little unevenness, so it doesn't look like a screen."""
    n = picture(rng.random((5, 16)) * 255).resize(im.size, Image.BICUBIC)
    return picture(np.asarray(im, float) * (1 - amount + 2 * amount * np.asarray(n, float)[..., None] / 255))


def board(ground, foot=(16, 16, 18)):
    """A plain trackside board with the club's three marks along its foot."""
    w, h = CELLS["ews"][2:]
    im = ground if isinstance(ground, Image.Image) else Image.new("RGB", (w, h), ground)
    if foot:
        ImageDraw.Draw(im).rectangle([0, int(h * 0.86), w, h], fill=foot)
    for x in (0.07, 0.5, 0.93):
        put(im, EWS, (x, 0.93), 0.09, (240, 240, 238), 0.11)
    return im


def shards(colours, ground, seed, count=26):
    w, h = CELLS["ews"][2:]
    im = Image.new("RGB", (w, h), ground)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(seed)
    for _ in range(count):
        x, y, s = r.random() * w, r.random() * h, 20 + r.random() * 90
        d.polygon([(x, y), (x + s * 1.8, y - s * 0.8), (x + s * 1.2, y - s * 0.2)], fill=colours[int(r.random() * len(colours))])
    return im


def cloth_banner(w, h):
    much = int(w * 0.905)
    a = flat(5, [(144, 208), (1128, 306), (1128, 676), (62, 526)], much, h)
    b = flat(1, [(560, 172), (765, 28), (715, 857), (560, 836)], w - much + 40, h)
    a, b = (np.clip((v - v.min((0, 1)) * 0.8 - 8) * 1.22, 0, 255) * np.array([0.72, 0.95, 1.1]) for v in (a, b))
    out = np.zeros((h, w, 3))
    out[:, :much] = a
    t = np.linspace(0, 1, 40)[None, :, None]
    out[:, much - 40:much] = a[:, -40:] * (1 - t) + b[:, :40] * t
    out[:, much:] = b[:, 40:]
    # (the speaker standing in front of it)
    x0, x1, y0 = int(w * 0.483), int(w * 0.51), int(h * 0.83)
    out[y0:, x0:x1] = out[y0:, x0 - (x1 - x0) - 6:x0 - 6]
    return picture(out).filter(ImageFilter.UnsharpMask(2, 60, 2))


def big(w, h):
    """The blue banner: photo 5, with its right-hand end, out of that picture, from photo 1;
    then the club's own artwork laid over the lettering."""
    im = cloth_banner(w, h)
    art = logo("ews")
    k = 0.775 * w / 1166
    size = (round(art.width * k), round(art.height * k))
    page = art.resize(size, Image.LANCZOS)
    m = Image.new("L", art.size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([118, 404, 1160, 690], 90, fill=255)
    d.polygon([(66, 640), (1222, 640), (1204, 748), (42, 748)], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(9)).resize(size, Image.LANCZOS)
    im.paste(page, (round(0.505 * w - 632 * k), round(0.508 * h - 578 * k)), m)
    return im


def ews(w, h):
    return logo("ews", (2, 378, 1276, 378 + round(1274 * h / w))).resize((w, h), Image.LANCZOS)


def schu(w, h):
    a = flat(9, [(665, 324), (811, 328), (807, 455), (663, 410)], w, h)
    a = (a - 18) * np.array([1.12, 1.18, 1.30])
    return picture(a).filter(ImageFilter.UnsharpMask(3, 110, 2))


def elc(w, h):
    im = Image.open(ART + "elceram.png").convert("RGB")
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(0.6)), float)
    grid = homography([(0, 0), (w, 0), (w, h), (0, h)], [(45, 52), (640, 34), (652, 440), (22, 537)])
    y, x = np.mgrid[0:h, 0:w] + 0.5
    p = np.einsum("ij,jyx->iyx", grid, np.stack([x, y, np.ones_like(x)]))
    x, y = np.clip(p[0] / p[2], 0, a.shape[1] - 1.01), np.clip(p[1] / p[2], 0, a.shape[0] - 1.01)
    i, j = x.astype(int), y.astype(int)
    f, g = (x - i)[..., None], (y - j)[..., None]
    v = (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g
    t = np.clip((v.max(-1, keepdims=True) - 80) / 60, 0, 1)
    v = np.array([22, 22, 25]) * (1 - t) + np.clip(v * 1.16, 0, 255) * t
    v[:int(h * 0.05)] = v[:, :int(w * 0.03)] = v[:, int(w * 0.975):] = (22, 22, 25)
    return board(picture(v))


def toni(w, h):
    im = Image.new("RGB", (w, h))
    im.paste(logo("tonisport", (0, 10, 960, 10 + round(960 * 0.86 * h / w))).resize((w, round(0.86 * h)), Image.LANCZOS))
    return board(im)


def ruddog(w, h):
    """As it is in the photos, black, white and red, with the proper lettering."""
    im = Image.new("RGB", (w * 2, h * 2), (18, 18, 19))
    d = ImageDraw.Draw(im)
    w, h = im.size
    d.polygon([(0, h * 0.86), (w, h * 0.42), (w, h), (0, h)], fill=(206, 34, 32))
    d.polygon([(0, h * 0.42), (w, -h * 0.06), (w, h * 0.55), (0, h * 0.95)], fill=(244, 243, 240))
    art = logo("ruddog")
    art = art.resize((round(0.8 * w), round(0.8 * w * art.height / art.width)), Image.LANCZOS)
    m = art.convert("RGB").split()[1].point(lambda v: 255 - v)
    lean = 0.13 * art.width
    move = lambda x: x.transform((x.width, round(x.height + lean)), Image.AFFINE, (1, 0, 0, lean / x.width, 1, -lean), Image.BICUBIC)
    flat_art = np.asarray(art, float)
    red = Image.fromarray((255 * (flat_art[..., 0] > 105)).astype(np.uint8))
    for c, part in (((14, 14, 15), m), ((206, 8, 8), ImageChops.multiply(m, red))):
        part = move(part)
        im.paste(c, (round(0.5 * w - part.width / 2), round(0.455 * h - part.height / 2), round(0.5 * w - part.width / 2) + part.width, round(0.455 * h - part.height / 2) + part.height), part)
    return board(im.resize((w // 2, h // 2), Image.LANCZOS))


def iris(w, h):
    im = shards([(196, 34, 24), (58, 56, 56), (90, 86, 84), (24, 23, 24)], (40, 39, 40), 9)
    page = Image.new("L", (226 * 4, 62 * 4), 0)
    art = np.asarray(bigger(logo("iris"), 4), float) / 255
    red = np.clip((art[..., 0] - art[..., 1]) * 3 - 0.6, 0, 1)
    black = np.clip((0.55 - art[..., 0]) * 4, 0, 1)
    ink_all = picture(np.maximum(red, black) * 255)
    b = ink_all.point(lambda v: 255 * (v > 100)).getbbox()
    a = np.where(red[..., None] > 0.4, np.array([226, 40, 24]), np.array([246, 245, 242]))
    halo = Image.new("L", (page.width + 40, page.height + 40), 0)
    halo.paste(ink_all, (20, 20))
    b = (b[0], b[1], b[2] + 40, b[3] + 40)
    halo = halo.crop(b)
    im = put(board(im), halo.filter(ImageFilter.MaxFilter(17)), (0.5, 0.44), 0.84, (18, 18, 19), 0.8)
    pic = Image.new("RGB", (page.width + 40, page.height + 40))
    pic.paste(picture(a), (20, 20))
    return put(im, halo, (0.5, 0.44), 0.84, pic.crop(b), 0.8)


def zombie(w, h):
    art, m = cutout("zombie", 4)
    return put(board((16, 16, 18)), m, (0.5, 0.44), 0.8, art, 0.76)


def mont(w, h):
    art = logo("montech_racing")
    a = np.clip((np.asarray(art, float) - 6) * 1.04, 0, 255)
    return put(board((8, 8, 9)), Image.new("L", art.size, 255), (0.5, 0.435), 0.96, picture(np.maximum(a, (8, 8, 9))), 0.83)


def lrp(w, h):
    return logo("lrp", (2, 2, 1630, 520)).resize((w, h), Image.LANCZOS)


def nosram(w, h):
    m = mask("nosram", lambda r, g, b: white(r, g, b), k=2)
    im = board((26, 25, 26))
    for x in (0.15, 0.85):
        put(im, m, (x, 0.44), 0.3, (242, 242, 238), 0.76)
    return put(im, words("RC COMPETITION PRODUCTS", "arialbd.ttf"), (0.5, 0.2), 0.3, (225, 225, 222), 0.08)


def power(w, h):
    art, m = cutout("power")
    return put(board((246, 245, 243)), m, (0.5, 0.44), 0.86, art, 0.7)


def sponsors(w, h):
    """The tall black strips beside the big banner."""
    im = Image.new("RGB", (int(h * 2 * 0.55 / 2.27), h * 2), (22, 20, 22))
    n = 18
    for i in range(n):
        put(im, MASKS[ORDER[(i + 3) % len(ORDER)]], (0.5, (i + 0.5) / n), 0.84, (242, 240, 236), 0.86 / n)
    return im.resize((w, h), Image.LANCZOS)


def drop(w, h):
    return logo("ews", (42, 0, 1234, 1190)).resize((w, h), Image.LANCZOS)


def tent(w, h):
    return put(Image.new("RGB", (w, h), (24, 32, 74)), EWS, (0.5, 0.5), 0.9, (98, 150, 232), 0.86)


def laps(w, h):
    """The stand by race control with everyone's heat numbers on it."""
    im = Image.new("RGB", (w, h), (30, 31, 34))
    d = ImageDraw.Draw(im)
    put(im, EWS, (0.5, 0.1), 0.8, (226, 60, 50), 0.13)
    for r in range(8):
        for c in range(3):
            d.rectangle([14 + c * 46, 58 + r * 25, 50 + c * 46, 78 + r * 25], fill=(222, 222, 218) if (r * 5 + c * 3) % 7 else (60, 62, 66))
    return im


def art(w, h):
    """A painted picture up on the balcony."""
    im = Image.new("RGB", (w, h), (18, 20, 24))
    d = ImageDraw.Draw(im)
    for i in range(60):
        x, y, s = rng.random() * w, rng.random() * h, 12 + rng.random() * 40
        c = [(208, 48, 44), (240, 178, 40), (48, 112, 200), (120, 60, 150), (232, 232, 226), (30, 150, 150)][i % 6]
        a = rng.random(4) * 6.28
        d.polygon([(x + s * np.cos(a[k] / 4 + k * 1.57), y + s * (0.4 + 0.6 * (k % 2)) * np.sin(a[k] / 4 + k * 1.57)) for k in range(4)], fill=c)
    return im


def bars(w, h, colours, up=False):
    im = Image.new("RGB", (w, h))
    n = len(colours)
    for i, c in enumerate(colours):
        ImageDraw.Draw(im).rectangle([0, i * h // n, w, (i + 1) * h // n] if up else [i * w // n, 0, (i + 1) * w // n, h], fill=c)
    return im


def cross(w, h, ground, colour, inner=None):
    im = Image.new("RGB", (w, h), ground)
    d = ImageDraw.Draw(im)
    for c, t in ((colour, 0.11), (inner, 0.05)):
        if c:
            d.rectangle([w * (0.4 - t), 0, w * (0.4 + t), h], fill=c)
            d.rectangle([0, h * (0.5 - t), w, h * (0.5 + t)], fill=c)
    return im


def flag(name, w, h):
    red, white = (206, 30, 42), (240, 240, 238)
    im = {"italy": lambda: bars(w, h, [(20, 140, 70), white, red]), "france": lambda: bars(w, h, [(30, 50, 140), white, red]),
        "belgium": lambda: bars(w, h, [(24, 24, 26), (246, 208, 50), red]), "germany": lambda: bars(w, h, [(24, 24, 26), red, (246, 200, 40)], True),
        "poland": lambda: bars(w, h, [white, red], True), "netherlands": lambda: bars(w, h, [red, white, (34, 66, 150)], True),
        "slovakia": lambda: bars(w, h, [white, (34, 74, 160), red], True), "uae": lambda: bars(w, h, [(20, 130, 70), white, (24, 24, 26)], True),
        "sweden": lambda: cross(w, h, (20, 90, 160), (250, 204, 40)), "denmark": lambda: cross(w, h, red, white),
        "norway": lambda: cross(w, h, red, white, (24, 40, 104)), "canada": lambda: bars(w, h, [red, white, white, red]),
        "portugal": lambda: bars(w, h, [(20, 110, 60), (20, 110, 60), red, red, red]), "brazil": lambda: Image.new("RGB", (w, h), (20, 146, 72)),
        "uk": lambda: Image.new("RGB", (w, h), (26, 40, 110))}[name]()
    d = ImageDraw.Draw(im)
    if name == "canada":
        leaf = [(0, -1), (.2, -.62), (.42, -.72), (.34, -.25), (.62, -.5), (.72, -.3), (1, -.34), (.88, 0), (1, .12), (.5, .46), (.56, .62), (.06, .54), (.06, 1), (-.06, 1), (-.06, .54), (-.56, .62), (-.5, .46), (-1, .12), (-.88, 0), (-1, -.34), (-.72, -.3), (-.62, -.5), (-.34, -.25), (-.42, -.72), (-.2, -.62)]
        d.polygon([(w * (0.5 + 0.21 * x), h * (0.5 + 0.3 * y)) for x, y in leaf], fill=red)
    if name == "portugal":
        d.ellipse([w * 0.24, h * 0.32, w * 0.56, h * 0.68], fill=(248, 206, 40))
        d.rectangle([w * 0.33, h * 0.4, w * 0.47, h * 0.6], fill=red)
    if name == "brazil":
        d.polygon([(w * 0.08, h / 2), (w / 2, h * 0.1), (w * 0.92, h / 2), (w / 2, h * 0.9)], fill=(250, 212, 40))
        d.ellipse([w * 0.3, h * 0.29, w * 0.7, h * 0.71], fill=(30, 50, 130))
        d.arc([w * 0.2, h * 0.42, w * 0.8, h * 1.0], 235, 305, fill=white, width=6)
    if name == "slovakia":
        d.polygon([(w * 0.14, h * 0.25), (w * 0.5, h * 0.25), (w * 0.48, h * 0.62), (w * 0.32, h * 0.78), (w * 0.16, h * 0.62)], fill=red, outline=white)
        d.rectangle([w * 0.3, h * 0.31, w * 0.34, h * 0.66], fill=white)
        d.rectangle([w * 0.24, h * 0.42, w * 0.4, h * 0.46], fill=white)
    if name == "uae":
        d.rectangle([0, 0, w * 0.25, h], fill=red)
    if name == "uk":
        for c, t in ((white, 26), (red, 10)):
            d.line([(0, 0), (w, h)], fill=c, width=t)
            d.line([(w, 0), (0, h)], fill=c, width=t)
        for c, t in ((white, 0.16), (red, 0.09)):
            d.rectangle([w * (0.5 - t), 0, w * (0.5 + t), h], fill=c)
            d.rectangle([0, h * (0.5 - t), w, h * (0.5 + t)], fill=c)
    return im


def hobby(w, h):
    """The maker's own banner (HW3x6.pdf as a picture), cut to a board's shape."""
    im = Image.new("RGB", (w, h))
    tall = 1520 * 0.86 * h / w
    im.paste(logo("hw_pdf", (39, round(358 - tall / 2), 1559, round(358 + tall / 2))).resize((w, round(0.86 * h)), Image.LANCZOS))
    return board(im)


def arc(w, h):
    im = Image.new("RGB", (w, h))
    im.paste(logo("arc", (52, 2, 766, 2 + round(714 * 0.86 * h / w))).resize((w, round(0.86 * h)), Image.LANCZOS))
    return board(im)


def office(w, h):
    return put(Image.new("RGB", (w, h), (232, 232, 228)), words("Coach's Office", "arialbd.ttf"), (0.5, 0.5), 0.9, (32, 34, 38), 0.8)


def welcome(w, h):
    return put(Image.new("RGB", (w, h), (24, 26, 32)), words("WELCOME", "arialbd.ttf"), (0.5, 0.5), 0.8, (236, 236, 232), 0.6)


MAKE = {"office": office, "welcome": welcome, "big": big, "ews": ews, "schu": schu, "elc": elc, "toni": toni, "ruddog": ruddog, "iris": iris, "zombie": zombie, "mont": mont, "lrp": lrp,
    "nosram": nosram, "power": power, "strip": sponsors, "drop": drop, "tent": tent, "laps": laps, "art": art,
    "hobby": hobby,
    "rush": lambda w, h: put(board((236, 230, 214)), MASKS["rush"], (0.5, 0.44), 0.84, (22, 22, 24)),
    "cayote": lambda w, h: put(board((29, 196, 166)), MASKS["cayote"], (0.5, 0.44), 0.74, (244, 246, 240)),
    "arc": arc,
    "awes": lambda w, h: put(board((238, 236, 230)), MASKS["awes"], (0.5, 0.43), 0.8, (214, 6, 24)),
    "ti22": lambda w, h: put(board((40, 40, 42)), MASKS["ti22"], (0.5, 0.44), 0.5, (242, 242, 240), 0.72),
    "srt": lambda w, h: put(board((38, 40, 46)), MASKS["srt"], (0.5, 0.44), 0.6, (242, 242, 240), 0.72)}

if __name__ == "__main__":
    page = Image.new("RGB", (SIZE, SIZE), (20, 20, 22))
    for name, (x, y, w, h) in CELLS.items():
        im = flag(name, w, h) if name in FLAGS else MAKE[name](w, h)
        page.paste(im if name in ("big", "schu", "laps", "strip", "drop") else cloth(im), (x, y))
    for folder in ["assets/textures/banner/", *[a.rstrip("/") + "/" for a in sys.argv[2:]]]:
        page.save(folder + "ews_banners.png", optimize=True)
