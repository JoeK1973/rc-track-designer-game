"""Makes the program's icon, and the website's, from the logo's emblem: the
chequered flag, its orange stripe and the speed lines (assets/ui/logo.png).

    python tools/make_icon.py [the website's folder]

The shapes are the logo's own, measured from it. Its squares are too fine to
see in a small icon, so the smaller the icon, the fewer it has.

  assets/ui/icon.png   1024 px: config/icon
  assets/ui/icon.ico   16 to 256 px: Windows
  assets/ui/icon.icns  16 to 1024 px: the Mac's, smaller in its square (see icns)
  <website>/app/icon.svg, apple-icon.png and favicon.ico
  <website>/public/logo-mark.svg   at the top of its pages
"""

import io
import os
import struct
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BACK = "#17181b"
ORANGE = ("#ffad4a", "#ff6a00")
WHITE, BLACK = "#ffffff", "#0b0b0c"
# In the logo's pixels: the flag leans 54 to the left over its height.
TOP, BOTTOM, LEAN = 50.0, 266.0, 54.0
FLAG = (97.0, 200.0)  # its top edge
STRIPE = (217.0, 241.0)
LINES = [(9.0, 66.0, 122.0), (-4.0, 56.0, 162.0), (-1.0, 46.0, 203.0)]  # left, right, height
THICK = 11.0


def shapes(size):
    """[(kind, points or box, colour)] on a 100 x 100 square, for an icon this big."""
    if size >= 128:
        cols, rows, stripe, thick, lines = 10, 20, STRIPE, THICK, LINES
    elif size >= 40:
        cols, rows, stripe, thick, lines = 5, 10, (215.0, 246.0), 14.0, LINES
    else:  # no room for the speed lines
        cols, rows, stripe, thick, lines = 3, 6, (217.0, 262.0), 0.0, []
    left = min([FLAG[0] - LEAN] + [x[0] for x in lines])
    right = stripe[1]
    fit = 76.0 if size >= 40 else 84.0
    k = fit / max(right - left, BOTTOM - TOP)
    ox, oy = 50 - k * (left + right) / 2, 50 - k * (TOP + BOTTOM) / 2

    def quad(x0, x1, y0, y1):
        def at(x, y):
            return (ox + k * (x - LEAN * (y - TOP) / (BOTTOM - TOP)), oy + k * y)
        return [at(x0, y0), at(x1, y0), at(x1, y1), at(x0, y1)]

    out = [("poly", quad(*FLAG, TOP, BOTTOM), WHITE)]
    w, h = (FLAG[1] - FLAG[0]) / cols, (BOTTOM - TOP) / rows
    for r in range(rows):
        for c in range(cols):
            if (r + c) % 2 == 0:
                x, y = FLAG[0] + c * w, TOP + r * h
                out.append(("poly", quad(x, x + w, y, y + h), BLACK))
    out.append(("poly", quad(*stripe, TOP, BOTTOM), "orange"))
    for x0, x1, y in lines:
        out.append(("pill", (ox + k * x0, oy + k * (y - thick / 2), ox + k * x1, oy + k * (y + thick / 2)), "orange"))
    return out


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def picture(size, corners=True, like=0):
    """corners False: a full square (an iPhone rounds it itself). like: the size whose shapes it has."""
    big = size * 8 if size <= 256 else size * 4
    s = big / 100.0
    img = Image.new("RGBA", (big, big), rgb(BACK) + (0 if corners else 255,))
    if corners:
        ImageDraw.Draw(img).rounded_rectangle((0, 0, big - 1, big - 1), 22 * s, fill=BACK)
    glow = Image.new("RGB", (1, big))
    a, b = map(rgb, ORANGE)
    for y in range(big):
        t = min(max((y / s - 12) / 76, 0), 1)
        glow.putpixel((0, y), tuple(round(p + (q - p) * t) for p, q in zip(a, b)))
    glow = glow.resize((big, big))
    for kind, at, colour in shapes(like or size):
        mask = Image.new("L", (big, big))
        d = ImageDraw.Draw(mask)
        if kind == "poly":
            d.polygon([(x * s, y * s) for x, y in at], fill=255)
        else:
            d.rounded_rectangle([v * s for v in at], (at[3] - at[1]) * s / 2, fill=255)
        img.paste(glow if colour == "orange" else Image.new("RGB", img.size, colour), mask=mask)
    return img.resize((size, size), Image.LANCZOS)


def ico(path, sizes):
    """Each size drawn for itself (Pillow would only shrink one picture). The big ones
    have the 64's squares: Windows shrinks the biggest for the taskbar."""
    parts = []
    for n in sizes:
        f = io.BytesIO()
        picture(n, like=min(n, 64)).save(f, "PNG")
        parts.append(f.getvalue())
    at = 6 + 16 * len(sizes)
    with open(path, "wb") as f:
        f.write(struct.pack("<HHH", 0, 1, len(sizes)))
        for n, data in zip(sizes, parts):
            f.write(struct.pack("<BBBBHHII", n % 256, n % 256, 0, 0, 1, 32, len(data), at))
            at += len(data)
        f.write(b"".join(parts))


def icns(path):
    """The Mac draws an icon's file just as it is, so to be the size of the others on the Dock
    it keeps Apple's margin: 824 of 1024 px, with a soft shadow below."""
    parts = b""
    # (the kinds with "retina" sizes, which Finder and the Dock choose between)
    for kind, n in [("ic04", 16), ("ic11", 32), ("ic05", 32), ("ic12", 64), ("ic07", 128), ("ic13", 256), ("ic08", 256), ("ic14", 512), ("ic09", 512), ("ic10", 1024)]:
        wide = round(n * 824 / 1024 / 2) * 2
        tile, gap = picture(wide), (n - wide) // 2
        whole = Image.new("RGBA", (n, n))
        if n >= 128:
            dark = Image.new("RGBA", (n, n))
            dark.paste((0, 0, 0, 77), (gap, gap + round(n * 10 / 1024)), tile.getchannel("A").point(lambda v: v * 77 // 255))
            whole = dark.filter(ImageFilter.GaussianBlur(n * 10 / 1024))
        whole.alpha_composite(tile, (gap, gap))
        if kind in ("ic04", "ic05"):
            data = b"ARGB" + b"".join(packed(whole.getchannel(c).tobytes()) for c in "ARGB")
        else:
            f = io.BytesIO()
            whole.save(f, "PNG", optimize=True)
            data = f.getvalue()
        parts += kind.encode() + struct.pack(">I", len(data) + 8) + data
    with open(path, "wb") as f:
        f.write(b"icns" + struct.pack(">I", len(parts) + 8) + parts)


def packed(raw):
    """One channel of an icns's smallest pictures, which aren't PNGs: runs of 1 to 128 bytes."""
    return b"".join(bytes([len(raw[i:i + 128]) - 1]) + raw[i:i + 128] for i in range(0, len(raw), 128))


def svg(path, size):
    out = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">',
           '  <defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="12" x2="0" y2="88">'
           '<stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % ORANGE,
           '  <rect width="100" height="100" rx="22" fill="%s"/>' % BACK]
    for kind, at, colour in shapes(size):
        fill = "url(#g)" if colour == "orange" else colour
        if kind == "poly":
            out.append('  <path d="M%sz" fill="%s"/>' % ("L".join("%.2f %.2f" % p for p in at), fill))
        else:
            x0, y0, x1, y1 = at
            out.append('  <rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="%.2f" fill="%s"/>'
                       % (x0, y0, x1 - x0, y1 - y0, (y1 - y0) / 2, fill))
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out + ["</svg>", ""]))


if __name__ == "__main__":
    ui = os.path.join(ROOT, "assets", "ui")
    picture(1024).save(os.path.join(ui, "icon.png"), optimize=True)
    ico(os.path.join(ui, "icon.ico"), [16, 20, 24, 32, 40, 48, 64, 128, 256])
    icns(os.path.join(ui, "icon.icns"))
    if len(sys.argv) > 1:
        app = os.path.join(sys.argv[1], "app")
        svg(os.path.join(app, "icon.svg"), 32)  # (it's mostly seen in a browser's tab)
        picture(180, corners=False).convert("RGB").save(os.path.join(app, "apple-icon.png"), optimize=True)
        ico(os.path.join(app, "favicon.ico"), [16, 32, 48])
        svg(os.path.join(sys.argv[1], "public", "logo-mark.svg"), 64)
