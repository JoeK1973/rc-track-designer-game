"""The GT12's, GT12 Evo's and LMGT3's Coupe bodies: simple GT racers of our own, the right size (their
chassis are tools/lmp12/chassis.py's; gtf.py makes their other body). Their shapes are at the end and shell.py makes them; the
older body() here is the Mini's (tools/mini). The GT12 Evo is a long-bonneted coupe; the GT12 and
the LMGT3 have their engines behind the driver, the GT12's cabin the further forward.

    python tools/gt12/stand_in.py      (needs numpy and Pillow; run from the project)

Writes assets/models/<car>_coupe_car.glb and assets/textures/livery/<car>_<colour>.jpg. It shares
its wheels, paint and file writing with tools/lmp12/stand_in.py, which says how they're laid out.
"""
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lmp12"))
sys.dont_write_bytecode = True
import stand_in as base
from stand_in import FRONT, REAR, WHEEL, ROOT, Mesh, add_top, bump, grid, panel, patch, smooth

HALF = 0.0850
PLATES = 0.0830 # the wing's end plates
# Half as wide as each: the shell, its wing's end plates and its tyres' outer faces, and how wide its back tyres are.
# (The BRCA's GT12 is 165 mm over its wheels and its wing, on 26 mm tyres; the Evo 172 and 172, up to 40.)
WIDTHS = {"gt12": (0.0850, 0.0814, 0.0818, 0.026), "gt12evo": (0.0862, 0.0830, 0.0850, 0.026), "lmgt3": (0.0862, 0.0830, 0.0850, 0.039)}

def lerp(a, b, t):
    return a + (b - a) * t


def deck_height(c, x):
    """The body without its cabin, along the middle."""
    y = lerp(c["bonnet"], c["deck"], smooth(0.04, -0.06, x))
    y = y - 0.020 * smooth(0.095, c["nose"], x) ** 1.4
    return y - 0.004 * smooth(-0.125, c["tail"], x)


def half_width(c, x):
    waist = 0.0060 * bump(x, 0.012, 0.062)
    return HALF - waist - 0.017 * smooth(0.135, c["nose"], x) ** 2 - 0.006 * smooth(-0.135, c["tail"], x) ** 2


def cabin(c, x):
    """0 at the deck to 1 at the roof."""
    return smooth(c["screen"][0], c["screen"][1], x) * smooth(c["back"][1], c["back"][0], x)


def top(c, x, s, half):
    z = np.abs(s) * half
    deck = deck_height(c, x)
    arches = c["arch"] * (bump(x, FRONT, 0.054) * bump(z, 0.068, 0.032) + 0.75 * bump(x, REAR, 0.060) * bump(z, 0.068, 0.032))
    deck = deck - 0.0035 * bump(x, 0.112, 0.060) * bump(z, 0.040, 0.020)  # (a crease either side of the bonnet)
    y = deck + arches - 0.0075 * np.clip((np.abs(s) - 0.80) / 0.20, 0, 1) ** 2.2
    # The cabin's sides lean in towards the roof.
    low, high = c["cab"] + 0.010, c["cab"] - 0.012
    side = smooth(low, high, z)
    crown = 1 - 0.05 * (z / low) ** 2
    return y + (c["roof"] * crown - deck) * cabin(c, x) * side


def glass(c, V):
    """Above 0 where the windows are: screen, side and back glass, with pillars between."""
    x, y, z = V.T
    up = cabin(c, x)
    deck = deck_height(c, x)
    rise = (y - deck) / (c["roof"] - deck)
    az = np.abs(z)
    foot, head = c["screen"]; end, tail = c["back"]
    screen = np.minimum.reduce([x - lerp(foot, head, 0.86), lerp(foot, head, 0.17) - x, c["cab"] - 0.013 - az])
    back = np.minimum.reduce([lerp(end, tail, 0.12) - x, x - lerp(end, tail, 0.62), c["cab"] - 0.017 - az])
    sides = np.minimum.reduce([(rise - 0.20) * 0.03, (0.86 - rise) * 0.03, az - (c["cab"] - 0.0105), lerp(foot, head, 0.60) - x, x - lerp(end, tail, 0.30)])
    return np.maximum.reduce([screen, back, sides])


def body(c):
    m = Mesh()
    nose, tail = c["nose"], c["tail"]
    x = np.linspace(tail, nose, 110)
    s = np.sin(np.linspace(-1, 1, 65) * np.pi / 2) * 0.35 + np.linspace(-1, 1, 65) * 0.65
    half = half_width(c, x)[:, None]
    X = np.repeat(x[:, None], len(s), 1); Z = half * s[None]
    Y = top(c, X, np.repeat(s[None], len(x), 0), half)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = grid(len(x), len(s))
    uv = lambda v: np.stack([(v[:, 0] - tail) / (nose - tail), 0.5 + v[:, 2] / c.get("across", 0.19)], 1)
    add_top(m, V, F, glass(c, V), uv)
    under = V.copy(); under[:, 1] -= 0.001
    m.add("Underside", under, F[:, ::-1])
    # Sides (cut out over the wheels), nose and tail.
    fine = np.linspace(tail, nose, 330)
    low = np.full_like(fine, 0.005)
    for at in (FRONT, REAR):
        r = WHEEL + 0.0035
        low = np.where(np.abs(fine - at) < r, WHEEL + np.sqrt(np.maximum(0, r * r - (fine - at) ** 2)), low)
    low = np.maximum(low, 0.005 + 0.010 * smooth(-0.122, tail, fine))
    h = half_width(c, fine)
    crest = np.interp(fine, x, Y[:, 0])
    for side in (-1, 1):
        rows = []
        for t in np.linspace(0, 1, 5):  # (a little rounder in the middle)
            rows.append(np.stack([fine, lerp(crest, np.minimum(low, crest - 0.0005), t), side * (h + 0.0012 * np.sin(np.pi * t))], 1))
        W = np.stack(rows, 1).reshape(-1, 3)
        m.add("LmpLivery", W, grid(len(fine), 5, side == -1), uv(W))
    for end, foot, mid in ((0, 0.015, "Underside"), (-1, 0.0055, "Underside")):
        edge = np.stack([X[end], Y[end], Z[end]], 1)
        a = edge.copy(); a[:, 1] = lerp(edge[:, 1], foot, 0.42 if end == 0 else 0.5)
        b = edge.copy(); b[:, 1] = foot
        for mat, W in (("LmpLivery", np.stack([edge, a], 1).reshape(-1, 3)), (mid, np.stack([a, b], 1).reshape(-1, 3))):
            f = grid(len(s), 2)
            way = np.cross(W[f[:, 1]] - W[f[:, 0]], W[f[:, 2]] - W[f[:, 0]])[:, 0].sum()
            m.add(mat, W, f if (way > 0) == (end == -1) else f[:, ::-1], uv(W))  # (facing out)
    # Lights, splitter, diffuser, wing and mirrors.
    for side in (-1, 1):
        over = lambda x_, z_: top(c, x_, z_ / half_width(c, x_), half_width(c, x_))
        wide = lambda x_: half_width(c, x_)
        patch(m, "Lamp", over, (nose - 0.034, nose - 0.018), (0.042, 0.058), skew=0.6, side=side)
        patch(m, "Underside", over, (nose - 0.037, nose - 0.034), (0.041, 0.060), skew=0.6, side=side)
        for k in range(3):  # (louvres over the front wheels)
            patch(m, "Underside", over, (FRONT - 0.014 + 0.008 * k, FRONT - 0.0095 + 0.008 * k), (0.058, 0.074), lift=0.0008, side=side)
        if c["engine"] == "front":
            patch(m, "Underside", over, (0.074, 0.094), (0.012, 0.027), skew=0.5, side=side)
            panel(m, "Underside", wide, (FRONT - 0.046, FRONT - 0.034), (0.018, 0.034), side, 0.4)
        elif c["engine"] == "middle":
            panel(m, "Underside", wide, (REAR + 0.036, REAR + 0.052), (0.020, 0.043), side, -0.35)
            patch(m, "Underside", over, (0.112, 0.132), (0.004, 0.030), skew=0.3, side=side)
        panel(m, "Underside", wide, (REAR + 0.031, FRONT - 0.031), (0.0052, 0.0085), side)
        y1 = lerp(Y[0, 0], 0.015, 0.2)
        m.box("Tail", (tail - 0.0012, y1 - 0.003, side * 0.055 - 0.016), (tail + 0.002, y1 + 0.002, side * 0.055 + 0.016))
        zc = side * (c["cab"] + 0.012); xm = lerp(*c["screen"], 0.30)
        ym = float(deck_height(c, np.array(xm))) + 0.013
        m.box("LmpLivery", (xm - 0.004, ym - 0.004, zc - 0.006), (xm + 0.004, ym + 0.004, zc + 0.006))
        m.box("Underside", (xm - 0.001, ym - 0.012, zc - 0.002), (xm + 0.001, ym - 0.003, zc + 0.002))
        zp = side * 0.032
        m.box("Underside", (tail + 0.012, float(deck_height(c, np.array(tail + 0.02))) - 0.004, zp - 0.0008), (tail + 0.026, c["wing"] - 0.001, zp + 0.0008))
        m.box("LmpLivery", (tail - 0.006, c["wing"] - 0.012, side * PLATES - 0.0008), (tail + 0.026, c["wing"] + 0.006, side * PLATES + 0.0008))
        m.box("Underside", (tail - 0.003, 0.0055, side * 0.030 - 0.0006), (tail + 0.030, 0.0150, side * 0.030 + 0.0006))
    m.box("LmpLivery", (tail - 0.003, c["wing"], 0.0005 - PLATES), (tail + 0.022, c["wing"] + 0.0022, PLATES - 0.0005))
    m.box("Underside", (nose - 0.040, 0.0042, -0.068), (nose + 0.005, 0.0056, 0.068))
    # The grille, across the nose.
    y = float(np.interp(nose - 0.001, x, Y[:, len(s) // 2]))
    m.box("Dark", (nose - 0.002, lerp(y, 0.0055, 0.42), -0.036), (nose + 0.0008, lerp(y, 0.0055, 0.80), 0.036))
    return m


COLOURS = (("blaze", "#1f56d1", "#f4f6f8", "#0c1f52"), ("venom", "#2bbd3e", "#f4f6f8", "#0c3216"), ("scarlet", "#d91f26", "#f4f6f8", "#4a090c"),
           ("sunburst", "#ffc412", "#141416", "#e0520c"), ("silver", "#b4bac1", "#d91f26", "#2a2d32"))

# The three GTs' shapes (shell.py), as lines along the car (x, value). They have what 1:12 GT shells share: a screen that
# starts by the front axle, a long flat roof over the 80 mm it has to be, a high short tail, and a waist behind the front
# wheels. middle, wings: how high the body is along its middle and over its wheels; roof: the cabin's top, down past the screen's
# foot; cab: half as wide as the cabin's foot; waist: how far the sides come in;
# sill: the side windows' bottom edge; screen, back, side: where the windows end.
def shape(nose, tail, foot, roof, high, waist, engine):
    top = foot - 0.068
    return {"nose": nose, "tail": tail, "blunt": 0.066, "scoop": 0.0045, "engine": engine, "foot": foot, "wing": 0.0805,
            "middle": [(nose, 0.0200), (nose - 0.018, 0.0305), (nose - 0.042, 0.0405), (0.108, 0.0480), (0.070, 0.0530), (0.010, 0.0560), (-0.050, high - 0.0040), (-0.100, high), (tail + 0.010, high), (tail, high + 0.0015)],
            "wings": [(nose, 0.0180), (nose - 0.016, 0.0300), (nose - 0.038, 0.0430), (0.112, 0.0515), (0.088, 0.0495), (0.052, 0.0440), (0.010, 0.0465), (-0.045, 0.0560), (-0.085, high - 0.0010), (-0.115, high - 0.0020), (tail, high - 0.0060)],
            "roof": [(foot + 0.012, 0.0410), (foot, 0.0480), (foot - 0.036, 0.0670), (top, roof - 0.0035), (top - 0.032, roof), (top - 0.075, roof - 0.0020), (-0.075, roof - 0.0085), (-0.108, high + 0.0010), (tail, high - 0.0100)],
            "cab": [(foot + 0.010, 0.0500), (foot - 0.040, 0.0590), (top - 0.030, 0.0635), (-0.035, 0.0620), (-0.080, 0.0530), (tail, 0.0440)],
            "waist": [(nose, 0.0), (0.090, 0.0), (0.062, waist), (0.030, waist), (-0.030, waist * 0.45), (-0.066, 0.0), (tail, 0.0020)],
            "sill": (0.0530, 0.0560, high + 0.0005), "screen": top + 0.004, "back": (min(top - 0.085, -0.036), -0.094), "side": (top - 0.020, min(top - 0.112, -0.052))}


GTS = {
    "gt12": shape(0.1780, -0.1430, 0.1160, 0.0850, 0.0655, 0.0095, "middle"),
    "gt12evo": shape(0.1810, -0.1450, 0.0920, 0.0870, 0.0640, 0.0085, "front"),
    "lmgt3": shape(0.1800, -0.1460, 0.1080, 0.0840, 0.0670, 0.0110, "middle"),
}

if __name__ == "__main__":
    import shell
    for car, shape in GTS.items():
        half, plates, out, wide = WIDTHS[car]
        zf, zr = out - base.WIDE_F / 2, out - wide / 2
        base.WHEEL = back = 0.0215 if car == "lmgt3" else 0.02075 # (the LMGT3 is on 43 mm all round)
        front = 0.0215 if car == "lmgt3" else base.WHEEL_F
        base.save(ROOT / f"assets/models/{car}_coupe_car.glb", {"Body": shell.body(shape, half, plates, back), "Wheel": base.wheel(base.WIDE_F, front), "WheelRear": base.wheel(wide, back, 6 if wide < 0.03 else 0)},
                  {"WheelFR": (FRONT, front, zf), "WheelFL": (FRONT, front, -zf), "WheelRR": (REAR, back, zr), "WheelRL": (REAR, back, -zr)})
        for colour in COLOURS:
            base.paint(*colour, car=car)
