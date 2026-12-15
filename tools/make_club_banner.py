"""Draws the club's banner for the front of the indoor rostrum, after the real
one: yellow vinyl with a chequered edge. The big lettering is drawn here, so
it needs no font; the small print uses Segoe UI.

  python tools/make_club_banner.py assets/textures/banner/frome_banner.png [more copies...]
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 2048, 400
SS = 4  # drawn this much bigger, then shrunk
YELLOW, BLACK, WHITE, BLUE = (250, 224, 8), (24, 24, 20), (240, 240, 236), (59, 89, 152)

# The letters, in heights of a capital: strokes THICK wide, given by their middles.
THICK = 0.19
T, B, L = THICK / 2, 1 - THICK / 2, THICK / 2


def arc(cx, cy, rx, ry, a0, a1):
    n = 40
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


R_HALF = 0.5 - T


def arch(right):
    """Up the left, over a rounded top to `right`."""
    r = (right - L) / 2
    return [(L, 1.0)] + arc(L + r, T + r, r, r, 180, 360)


LETTERS = {
    "F": (0.56, [[(L, 1.0)] + arc(L + 0.2, T + 0.2, 0.2, 0.2, 180, 270) + [(0.56, T)], [(L, 0.52), (0.5, 0.52)]]),
    "R": (0.66, [[(L, 1.0)] + arc(L + 0.2, T + 0.2, 0.2, 0.2, 180, 270) + arc(0.35, T + 0.2, 0.2, 0.2, 270, 450) + [(0.31, T + 0.4)],
                 arc(0.35, 0.72, 0.21, 0.225, 270, 360) + [(0.565, 1.0)]]),
    "O": (1.0, [arc(0.5, 0.5, R_HALF, R_HALF, 0, 372)]),
    "M": (1.02, [[(L - 0.02, 1.15), (0.22, T), (0.3, T), (0.51, 0.86), (0.72, T), (0.8, T), (1.04 - L, 1.15)]]),
    "E": (0.58, [[(0.58, T)] + [(0.5, T)] + arc(0.5, 0.5, R_HALF, R_HALF, 270, 90) + [(0.58, B)], [(0.12, 0.5), (0.55, 0.5)]]),
    "A": (0.72, [arch(0.72 - L) + [(0.72 - L, 1.0)], [(L, 0.62), (0.72 - L, 0.62)]]),
    "D": (0.82, [[(L, 1.0), (L, T), (0.34, T)] + arc(0.34, 0.5, 0.82 - 0.34 - T, R_HALF, 270, 450) + [(0.29, B)]]),
    "I": (THICK, [[(L, 0.0), (L, 1.0)]]),
    "C": (0.66, [[(0.66, T), (0.5, T)] + arc(0.5, 0.5, R_HALF, R_HALF, 270, 90) + [(0.66, B)]]),
    "N": (0.8, [[(L, 1.0), (L, T), (0.16, T), (0.64, B), (0.8 - L, B), (0.8 - L, 0.0)]]),
    "T": (0.6, [[(0.0, T), (0.6, T)], [(0.3, T), (0.3, 1.0)]]),
    "L": (0.48, [[(L, 0.0)] + arc(L + 0.2, B - 0.2, 0.2, 0.2, 180, 90) + [(0.48, B)]]),
    "U": (0.74, [[(L, 0.0)] + arc(0.37, B - (0.37 - L), 0.37 - L, 0.37 - L, 180, 0) + [(0.74 - L, 0.0)]]),
    "B": (0.64, [[(L, 1.0)] + arc(L + 0.2, T + 0.2, 0.2, 0.2, 180, 270) + arc(0.32, T + 0.195, 0.19, 0.195, 270, 450) + [(0.3, T + 0.39)],
                 arc(0.33, 0.695, 0.215, 0.21, 270, 450) + [(0.28, B)]]),
}
GAP, SPACE = 0.1, 0.5


def stroke(draw, pts, width, fill):
    """A line of even width with square ends and round bends."""
    pts = [p for i, p in enumerate(pts) if i == 0 or math.dist(p, pts[i - 1]) > 0.5]
    h = width / 2
    sides = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        size = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / size * h, (bx - ax) / size * h
        sides.append((nx, ny))
        draw.polygon([(ax + nx, ay + ny), (bx + nx, by + ny), (bx - nx, by - ny), (ax - nx, ay - ny)], fill=fill)
    for (x, y), (ax, ay), (bx, by) in zip(pts[1:], sides, sides[1:]):
        if min(math.dist((x, y), pts[0]), math.dist((x, y), pts[-1])) > h:
            draw.ellipse([x - h, y - h, x + h, y + h], fill=fill)
        else:  # (a round joint here would stick out of the end)
            for k in (-1, 1):
                draw.polygon([(x, y), (x + k * ax, y + k * ay), (x + k * bx, y + k * by)], fill=fill, outline=fill, width=3)


def measure(text):
    return sum(SPACE if c == " " else LETTERS[c][0] + GAP for c in text) - GAP


def lettering(im, text, x0, x1, y0, y1):
    """Fits text in the box."""
    mask = Image.new("L", im.size, 0)
    draw = ImageDraw.Draw(mask)
    size = y1 - y0
    wide = (x1 - x0) / measure(text)
    x = x0
    for c in text:
        if c == " ":
            x += SPACE * wide
            continue
        w, strokes = LETTERS[c]
        for s in strokes:
            stroke(draw, [(x + px * wide, y0 + py * size) for px, py in s], THICK * size, 255)
        x += (w + GAP) * wide
    ImageDraw.Draw(mask).rectangle([0, y1, im.width, im.height], fill=0)
    im.paste(BLACK, (0, 0), mask)


def small(draw, text, x0, x1, base, weight):
    """Small print between x0 and x1, standing on base."""
    size = 10
    font = lambda s: ImageFont.truetype(f"C:/Windows/Fonts/{weight}.ttf", s)
    while draw.textlength(text, font=font(size + 1)) <= x1 - x0:
        size += 1
    draw.text((x0, base), text, font=font(size), fill=BLACK, anchor="ls")


def main():
    w, h = W * SS, H * SS
    im = Image.new("RGB", (w, h), YELLOW)
    d = ImageDraw.Draw(im)
    # The chequered edge: three squares deep.
    check = 12 * SS
    for j in range(math.ceil(h / check)):
        for i in range(math.ceil(w / check)):
            if min(i, j) < 3 or i >= w // check - 2 or j >= h // check - 2:
                d.rectangle([i * check, j * check, (i + 1) * check - 1, (j + 1) * check - 1], fill=BLACK if (i + j) % 2 else WHITE)
    lettering(im, "FROME RADIO CONTROL", 0.05 * w, 0.735 * w, 0.215 * h, 0.455 * h)
    lettering(im, "CAR CLUB", 0.262 * w, 0.522 * w, 0.565 * h, 0.805 * h)
    small(d, "FROME RCCC", 0.768 * w, 0.962 * w, 0.4 * h, "segoeui")
    small(d, "Find us on", 0.836 * w, 0.925 * w, 0.545 * h, "segoeui")
    small(d, "Facebook", 0.836 * w, 0.96 * w, 0.715 * h, "segoeui")
    # The blue square and its f.
    x, y, s = 0.768 * w, 0.475 * h, 0.255 * h
    d.rounded_rectangle([x, y, x + s, y + s], radius=s * 0.06, fill=BLUE)
    t = s * 0.15
    f = [(x + s * 0.64, y + s)] + [(x + px * s, y + py * s) for px, py in arc(0.82, 0.33, 0.18, 0.18, 180, 270)] + [(x + s * 0.92, y + s * 0.15)]
    stroke(d, f, t, WHITE)
    d.rectangle([x + s * 0.44, y + s * 0.42, x + s * 0.9, y + s * 0.56], fill=WHITE)
    im = im.resize((W, H), Image.LANCZOS)
    for out in sys.argv[1:]:
        os.makedirs(os.path.dirname(out), exist_ok=True)
        im.save(out, optimize=True)


main()
