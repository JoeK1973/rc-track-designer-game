"""The Rug Racers hall's banners and signs, all on one picture:
assets/textures/banner/rug_banners.png (used with the club's permission).
The logos are the artwork Joe was sent (hrcc.png, rug.jpg, schu.png, ti.jpg, sc.webp
and mb.avif, whose own proportions are 3 x 0.9 m). Where each stands on the picture is CELLS, the same
as in scripts/rug_hall.gd and the website's rugHall.ts.

  python tools/make_rug_banners.py <folder with the artwork> [the website's public/textures/banner]
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1].rstrip("/") + "/"
SIZE = 2048
CELLS = {  # x, y, width, height
    "rug_big": (0, 0, 820, 860), "rug": (820, 0, 860, 500), "schu": (820, 500, 860, 540), "hrcc": (0, 1040, 860, 430),
    "sc": (860, 1040, 600, 400), "mb": (860, 1440, 1188, 356), "ti": (0, 1470, 860, 330), "hunt": (1460, 1040, 588, 294),
    "green": (0, 1800, 1024, 248), "yellow": (1024, 1800, 1024, 248), "score": (1750, 0, 298, 260), "stripes": (1680, 0, 64, 1040),
}
FONTS = "C:/Windows/Fonts/"
rng = np.random.default_rng(4)


def red_cloth(w, h):
    """Red glow on near black, with honeycomb lines and sparks."""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    r = np.hypot((x - w / 2) / (w * 0.5), (y - h / 2) / (h * 0.55))
    glow = np.clip(1.25 - r, 0, 1) ** 0.75
    a = np.array([0.13, 0.02, 0.02]) * (1 - glow[..., None]) + np.array([0.86, 0.13, 0.09]) * glow[..., None]
    dark, lit = Image.new("L", (w, h), 0), Image.new("L", (w, h), 0)
    dark_pen, lit_pen = ImageDraw.Draw(dark), ImageDraw.Draw(lit)
    s = min(w, h) * 0.10
    corners = []
    for j in range(-1, int(h / (s * 1.5)) + 2):
        for i in range(-1, int(w / (s * 1.732)) + 2):
            cx, cy = (i + 0.5 * (j % 2)) * s * 1.732, j * s * 1.5
            pts = [(cx + s * np.sin(k * np.pi / 3), cy - s * np.cos(k * np.pi / 3)) for k in range(7)]
            dark_pen.line(pts, fill=255, width=max(2, int(s * 0.05)))
            if rng.random() < 0.3:
                lit_pen.line(pts[:3], fill=255, width=max(2, int(s * 0.05)))
            corners += pts[:2]
    a = over(a, np.asarray(dark) / 255 * 0.75, (0.16, 0.02, 0.02))
    a = over(a, np.asarray(lit) / 255 * 0.8, (0.88, 0.36, 0.16))
    for k in rng.permutation(len(corners))[:22]:
        cx, cy = corners[k]
        away = (x - cx) ** 2 + (y - cy) ** 2
        a += (0.45 * np.exp(-away / (2 * (s * 0.4) ** 2)))[..., None] * np.array([0.9, 0.4, 0.1])
        a = over(a, np.clip(s * 0.11 - np.sqrt(away) + 0.5, 0, 1), (0.98, 0.66, 0.15))
    return np.clip(a, 0, 1)


def over(a, mask, colour):
    return a * (1 - mask[..., None]) + np.array(colour) * mask[..., None]


def art(name):
    """One of the logos as sent, on white where it's see-through, 0 to 1."""
    im = Image.open(SRC + name).convert("RGBA")
    page = Image.new("RGBA", im.size, (255, 255, 255, 255))
    page.alpha_composite(im)
    return page.convert("RGB")


def big(im, w, h):
    """Another size, kept crisp when it's bigger."""
    k = w / im.width
    im = im.resize((w, h), Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(1.2 * k, 110, 0)) if k > 1.05 else im


def middle(page, im, mask=None, up=0.5):
    page.paste(im, ((page.width - im.width) // 2, int(page.height * up - im.height / 2)), mask)
    return page


def picture(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def rug(w, h, share):
    """The club's logo cut out along its white edge, on cloth of whatever shape the banner is."""
    im = art("rug.jpg")
    # Everything outside that edge, spreading in from the corner.
    white = (np.asarray(im).min(-1) > 105).astype(np.uint8) * 255
    flood = Image.fromarray(white).filter(ImageFilter.MaxFilter(3))
    ImageDraw.floodfill(flood, (0, 0), 128)
    mask = Image.fromarray(((np.asarray(flood) != 128) * 255).astype(np.uint8))
    mask = mask.filter(ImageFilter.MinFilter(13)).filter(ImageFilter.MaxFilter(11)) # (and off with any bits of honeycomb)
    box = mask.getbbox()
    size = (int(share * w), int(share * w * (box[3] - box[1]) / (box[2] - box[0])))
    cut = mask.crop(box).resize(size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
    return middle(picture(red_cloth(w, h)), big(im.crop(box), *size), cut)


def hrcc(w, h):
    """The club's white lettering (the only thing on it with any blue), on the same cloth."""
    im = art("hrcc.png")
    ink = np.clip((np.asarray(im)[..., 2].astype(float) / 255 - 0.35) / 0.45, 0, 1)
    mask = picture(ink).crop((165, 5, 765, 250))
    size = (int(0.74 * w), int(0.74 * w * mask.height / mask.width))
    return middle(picture(red_cloth(w, h)), Image.new("RGB", size, (246, 246, 248)), big(mask, *size))


def on(name, w, h, share, ground, box=None):
    im = art(name)
    im = im.crop(box) if box else im
    k = min(share * w / im.width, share * h / im.height)
    return middle(Image.new("RGB", (w, h), ground), big(im, int(im.width * k), int(im.height * k)))


def words(im, text, at, wide, font, colour, outline=None, slant=0.0):
    """Text with its middle here and this wide, as shares of the picture."""
    f = ImageFont.truetype(font, 200)
    b = f.getbbox(text)
    m = Image.new("L", (b[2] - b[0] + 160, b[3] - b[1] + 80), 0)
    ImageDraw.Draw(m).text((80 - b[0], 40 - b[1]), text, font=f, fill=255)
    if slant:
        m = m.transform(m.size, Image.AFFINE, (1, slant, -slant * m.height / 2, 0, 1, 0), Image.BICUBIC)
    m = m.crop(m.getbbox())
    k = wide * im.width / m.width
    m = m.resize((int(m.width * k), max(1, int(m.height * k))), Image.LANCZOS)
    im.paste(colour, (int(at[0] * im.width - m.width / 2), int(at[1] * im.height - m.height / 2)), m)
    return im


def cloth(im, amount=0.03):
    """A little unevenness, so it doesn't look like a screen."""
    n = Image.fromarray((rng.random((9, 14)) * 255).astype(np.uint8)).resize(im.size, Image.BICUBIC)
    a = np.asarray(im).astype(float) * (1 - amount + 2 * amount * np.asarray(n).astype(float)[..., None] / 255)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def hunt(w, h):
    im = Image.new("RGB", (w, h), (14, 92, 60))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0.60 * h, w, 0.79 * h], fill=(176, 24, 40))
    d.rectangle([0, 0.79 * h, w, h], fill=(236, 236, 232))
    words(im, "J", (0.21, 0.26), 0.085, FONTS + "timesbd.ttf", (240, 240, 236))
    words(im, "onathan", (0.54, 0.19), 0.56, FONTS + "timesbd.ttf", (240, 240, 236))
    words(im, "Hunt", (0.49, 0.45), 0.36, FONTS + "timesbd.ttf", (240, 240, 236))
    words(im, "Estate  Agency", (0.5, 0.695), 0.72, FONTS + "georgiab.ttf", (240, 240, 236), slant=0.2)
    return words(im, "Tel: 01920", (0.5, 0.895), 0.42, FONTS + "georgiab.ttf", (20, 70, 52))


def inspire(w, h, dark, light, line):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    t = np.clip(1.15 - x / w * 1.1 + 0.15 * y / h, 0, 1)[..., None]
    im = Image.fromarray(((np.array(dark) * (1 - t) + np.array(light) * t) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(11):
        a, b = rng.random(2) * w * 0.6 + w * 0.4
        d.line([(a, 0), (b, h)], fill=line, width=2)
    return words(im, "inspire a generation", (0.44, 0.5), 0.72, FONTS + "bahnschrift.ttf", (246, 248, 244), slant=-0.02)


def score(w, h):
    """The sports hall's own scoreboard, switched off."""
    im = Image.new("RGB", (w, h), (20, 22, 27))
    d = ImageDraw.Draw(im)
    for x, wide in ((0.12, 0.2), (0.4, 0.2), (0.68, 0.2)):
        d.rectangle([x * w, 0.2 * h, (x + wide) * w, 0.45 * h], fill=(8, 8, 10), outline=(70, 74, 84), width=3)
        d.rectangle([(x + 0.03) * w, 0.6 * h, (x + wide - 0.03) * w, 0.8 * h], fill=(8, 8, 10), outline=(70, 74, 84), width=3)
    return im


def stripes(w, h):
    im = Image.new("RGB", (w, h), (238, 238, 236))
    for i in range(0, 8, 2):
        ImageDraw.Draw(im).rectangle([0, i * h / 8, w, (i + 1) * h / 8], fill=(196, 24, 34))
    return im


page = Image.new("RGB", (SIZE, SIZE), (20, 20, 22))
make = {"rug_big": lambda w, h: rug(w, h, 0.86), "rug": lambda w, h: rug(w, h, 0.66), "hrcc": hrcc, "hunt": hunt,
    "schu": lambda w, h: on("schu.png", w, h, 0.95, (255, 255, 255)), "sc": lambda w, h: on("sc.webp", w, h, 0.97, (253, 253, 253)),
    "mb": lambda w, h: big(art("mb.avif"), w, h), "ti": lambda w, h: on("ti.jpg", w, h, 0.92, (0, 0, 0), (45, 62, 672, 520)),
    "green": lambda w, h: inspire(w, h, (0.02, 0.33, 0.20), (0.36, 0.66, 0.16), (110, 176, 90)),
    "yellow": lambda w, h: inspire(w, h, (0.90, 0.68, 0.10), (0.95, 0.80, 0.16), (246, 226, 130)), "score": score, "stripes": stripes}
for name, (x, y, w, h) in CELLS.items():
    im = make[name](w, h)
    page.paste(cloth(im) if name not in ("hunt", "score", "stripes") else im, (x, y))
for folder in ["assets/textures/banner/", *[a.rstrip("/") + "/" for a in sys.argv[2:]]]:
    page.save(folder + "rug_banners.png", optimize=True)
