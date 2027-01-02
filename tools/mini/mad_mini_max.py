"""The Mad Mini Max, Phat Bodies' 1:12 Mini shell, used with their permission (Jon's, 1 Jan 2027).

Its shape is measured, not drawn: mad_mini_max_shell.npz is one half of it, from mad_mini_max_shape.py, which says how. The
lines below, where its windows, lamps, grille and wheel openings are, were traced from the same photos. There are
no car maker's badges on it, or the real one's stickers.

    python tools/mini/mad_mini_max.py      (needs numpy and Pillow; run from the project)

Writes assets/models/mini_car.glb, on the same wheels as our own body (stand_in.py), and its paint, assets/textures/livery/mini_<colour>.jpg.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / "lmp12"), str(HERE.parent / "gt12")]
import stand_in as base
import gtf
from gtf import round_off, round_off_open, mirrored, inside
from stand_in import Mesh, clip, grid

FRONT, REAR = 0.0945, -0.0805           # axles: 175 mm
ALONG, UP = 7.0, 22.0                   # mm: the middle of the axles, ahead of the centre of mass and off the ground
WHEEL_F, WHEEL_R, WIDE = 0.023, 0.024, 0.024   # (as stand_in.py's, which the game draws smaller: MODELLED in car_visual.gd)
TAIL, NOSE = -126.5, 145.0
# Traced round each, mm from the middle of the axles. Side views are (x, y), and from the front (z, y).
WINDOWS = [[(-91.5, 36.8), (-76.5, 64.0), (-31, 65.3), (-31, 39.2)], [(-23.3, 39.3), (-23.3, 65.3), (28, 65.0), (46.0, 38.8)]]
SCREEN = [(0, 47.8), (20, 47.0), (36, 45.1), (46, 43.2), (51.8, 42.3), (49.0, 66.3), (30, 67.3), (0, 67.8)]
STRIP = 61.5                            # the screen's black above here
REAR_SCREEN = [(0, 41.5), (30, 41.2), (47.5, 40.6), (44.5, 63.0), (25, 63.8), (0, 64.0)]
ARCH_F = [(64.2, -24), (64.7, 0), (67.2, 10.5), (72.2, 19.3), (79, 25), (87, 27), (96, 25), (103.2, 18.6), (108.6, 9), (112, -2), (114, -12), (116.5, -24)]
ARCH_R = [(-112, -24), (-110.5, -8), (-109.4, 6), (-104.5, 16), (-96, 22.5), (-86, 24.6), (-76, 23.4), (-67, 17.2), (-61.3, 8), (-60.3, -3), (-59.5, -24)]
LAMP = (47.2, 18.7, 10.4)               # (z, y and how big)
BARS = [[(0, 19.0), (26, 17.6), (29.5, 16.4), (33.2, 12.6), (20, 13.4), (0, 14.1)], [(0, 12.9), (20, 12.3), (34.2, 11.5), (35.3, 7.6), (20, 8.4), (0, 9.1)], [(0, 7.9), (20, 7.3), (34.4, 6.5), (32.8, 2.6), (20, 3.4), (0, 4.1)]]
LIGHTS = (48.3, 56.7, -4, 18)           # the back ones, in the small panels (z from and to, and y)
# The wing, from the side at its middle, and its end plates. It's swept: its back edge comes forward 10 mm towards its tips.
WING = [(-89.5, 68.7), (-96, 68.7), (-104, 69.0), (-112, 69.9), (-119, 72.0), (-125, 75.6), (-129.5, 80.2), (-133, 84.6)]
ACROSS = 230.0                          # mm the livery's picture is across, sides and all
OVER = 74.0                             # half as wide as it is
PLATE = [(-89, 68.2), (-89, 84.4), (-123.5, 84.6), (-121, 79.5), (-117, 74.6), (-111, 71.0), (-103, 68.8)]


def shape():
    d = np.load(HERE / "mad_mini_max_shell.npz"); V, F = d["points"].astype(float) / 100, d["faces"].astype(int)
    mid = np.abs(V[:, 2]) < 0.02; n = len(V); other = np.arange(n) + n; other[mid] = np.nonzero(mid)[0]
    V = np.concatenate([V, V * [1, 1, -1]]); F = np.concatenate([F, other[F][:, ::-1]])
    # (a shell gives: its back wings are pushed out over the tyres, as they are on a car as wide as its class allows)
    az = np.abs(V[:, 2]); V[:, 2] += np.sign(V[:, 2]) * 1.8 * np.clip((az - 64) / 12, 0, 1) * np.clip((-44 - V[:, 0]) / 10, 0, 1)
    used, F = np.unique(F, return_inverse=True)
    return V[used], F.reshape(-1, 3)


def corners(p, r, which=None):
    """An outline with its corners (or just these of them) rounded off, r mm back from each."""
    p = np.array(p, float); out = []
    for i, q in enumerate(p):
        if which is not None and i not in which: out.append(q); continue
        a, b = p[i - 1] - q, p[(i + 1) % len(p)] - q; a *= min(r / np.linalg.norm(a), 0.48); b *= min(r / np.linalg.norm(b), 0.48)
        out += [q + a * (1 - t) ** 2 + b * t ** 2 for t in np.linspace(0, 1, 9)]
    return np.array(out)


def put(P):
    return (np.asarray(P, float) + [ALONG, UP, 0]) / 1000


def plane(v):
    """The livery's laid on from above, and wrapped down the sides."""
    v = np.asarray(v) * 1000 - [ALONG, UP, 0]; az = np.abs(v[:, 2]); t = np.clip((az - 50) / 14, 0, 1); az = az + 0.62 * np.maximum(0, 40 - v[:, 1]) * t * t * (3 - 2 * t)
    return np.stack([(v[:, 0] - TAIL) / (NOSE - TAIL), 0.5 + np.sign(v[:, 2]) * np.minimum(az, 114) / ACROSS], 1)


def skin():
    m = Mesh(); V, F = shape()
    windows = [corners(w, 7.0) for w in WINDOWS]; screen, back = corners(mirrored(SCREEN), 6.0), corners(mirrored(REAR_SCREEN), 7.0)
    af, ar = round_off(ARCH_F), round_off(ARCH_R)
    away = lambda P: np.minimum(np.maximum(inside(P[:, 0], P[:, 1], af), inside(P[:, 0], P[:, 1], ar)), np.abs(P[:, 2]) - 52)
    glass = lambda P: np.maximum.reduce([np.minimum(np.maximum(*[inside(P[:, 0], P[:, 1], w) for w in windows]), np.abs(P[:, 2]) - 40),
                                         np.minimum(inside(P[:, 2], P[:, 1], screen), P[:, 0] - 30), np.minimum(inside(P[:, 2], P[:, 1], back), -85 - P[:, 0])])
    lamp = lambda P: np.minimum(LAMP[2] - np.hypot(np.abs(P[:, 2]) - LAMP[0], P[:, 1] - LAMP[1]), P[:, 0] - 118)
    light = lambda P: np.minimum.reduce([np.abs(P[:, 2]) - LIGHTS[0], LIGHTS[1] - np.abs(P[:, 2]), P[:, 1] - LIGHTS[2], LIGHTS[3] - P[:, 1], -110 - P[:, 0]])
    nose = V[(V[:, 0] > 112) & (V[:, 1] < 30) & (V[:, 1] > -8)]
    V, _, F = clip(V, F, away(V)); whole = F
    parts, P, rest = [], V, F
    for mat, g in (("Underside", lambda P: np.minimum(inside(P[:, 2], P[:, 1], screen), np.minimum(P[:, 0] - 30, P[:, 1] - STRIP))), ("Glass", glass), ("Lamp", lamp), ("Tail", light)):
        P, yes, rest = clip(P, rest, g(P)); parts.append((mat, yes))
    parts.append(("LmpLivery", rest)); V, P = put(V), put(P)
    n = np.zeros_like(P)   # (smoothed as one skin, or the cuts would show as creases)
    for _, f in parts:
        face = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
        for k in range(3): np.add.at(n, f[:, k], face)
    if (n[:, 1] * (P[:, 1] > 0.092)).sum() < 0: raise SystemExit("mad_mini_max_shell.npz is inside out")
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    for mat, f in parts:
        m.parts.setdefault(mat, []).append((P.astype(np.float32), n.astype(np.float32), plane(P).astype(np.float32), f))
    W = V - 0.0010 * n[:len(V)]
    for b in BARS:
        bar(m, nose, b)
    m.parts["Underside"].append((W.astype(np.float32), -n[:len(V)].astype(np.float32), plane(V).astype(np.float32), whole[:, ::-1]))
    return m


def bar(m, nose, b):
    """One of the grille's bars, lying on the nose: b is half of it, its top edge from the middle out and then its bottom edge back."""
    b = np.array(b, float); k = len(b) // 2; z = np.linspace(-1, 1, 61); rows = []
    for t, out in ((0, -0.5), (0, 0.35), (1 / 3, 0.5), (2 / 3, 0.5), (1, 0.35), (1, -0.5)):
        edges = []
        for e in (b[:k + (len(b) % 2)], b[k:][::-1]):
            far = np.linspace(0, 1, len(e)); edges.append(np.column_stack([np.sign(z) * np.interp(np.abs(z), far, e[:, 0]), np.interp(np.abs(z), far, e[:, 1])]))
        q = edges[0] * (1 - t) + edges[1] * t; x = []
        for a, y in q:    # (how far forward the nose is there: a curved patch through what's near)
            w = np.exp(-((nose[:, 2] - a) ** 2 + (nose[:, 1] - y) ** 2) / 9.0) * (nose[:, 0] > 120); near = w > 1e-3; d, e = nose[near, 2] - a, nose[near, 1] - y
            A = np.column_stack([np.ones(len(d)), d, e, d * d, d * e, e * e]) * w[near, None]; x.append(np.linalg.lstsq(A, nose[near, 0] * w[near], rcond=None)[0][0])
        rows.append(np.column_stack([np.array(x) + out, q[:, 1], q[:, 0]]))
    p = put(np.stack(rows).reshape(-1, 3)); f = grid(len(rows), len(z)); n = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    m.add("Underside", p, f if n[:, 0].sum() > 0 else f[:, ::-1], plane(p))


def paint(name, colour, stripe, dark):
    """The colour all over, its back wings, tail and sills in another as most are painted, and two stripes from the nose to the back window."""
    W, H = 2048, 1024; im = Image.new("RGB", (W, H), colour); d = ImageDraw.Draw(im)
    edge = [(-106, 0), (-106, 53), (-100, 58.5), (-80, 60.5), (-62, 62), (-49, 69.5), (-39.5, 74), (-38, 80), (-34, 89), (-29, 98.5), (50.5, 98.5), (50.5, 120), (-130, 120), (-130, 0)]
    for s in (1, -1):
        at = lambda x, v: ((x - TAIL) / (NOSE - TAIL) * W, (0.5 + s * v / ACROSS) * H)
        for a, b in ((9.0, 20.5),):
            d.polygon([at(-93, a), at(150, a), at(150, b), at(-93, b)], fill=stripe)
        d.polygon([at(*p) for p in edge], fill=dark); d.line([at(*p) for p in edge[:11]], fill=stripe, width=13, joint="curve")
    im.resize((W // 2, H // 2), Image.LANCZOS).save(base.ROOT / f"assets/textures/livery/mini_{name}.jpg", quality=93)


def sheet(m, mat, V):
    """A grid of points [n, k, 3] (mm), seen from both sides."""
    a, b = V.shape[:2]; p = put(V.reshape(-1, 3))
    for f in (False, True):
        m.add(mat, p, grid(a, b, f), np.full((len(p), 2), 0.5))


def wing(m):
    w = round_off_open(WING); at = lambda t: np.column_stack([-89.5 + (w[:, 0] + 89.5) * (1 - 0.23 * t * t), w[:, 1], np.full(len(w), t * OVER)])
    sheet(m, "Underside", np.stack([at(t) for t in np.linspace(-1, 1, 41)]))
    o = round_off(PLATE, 2, (0, 1, 2)); mid = o.mean(0)
    for side in (-1, 1):
        for out in (0.0, 0.9):
            V = np.stack([mid + (np.concatenate([o, o[:1]]) - mid) * r for r in (0, 0.5, 1)])
            sheet(m, "Underside", np.concatenate([V, side * (OVER + out + 0.14 * np.maximum(0, V[..., 1:] - 69))], 2))   # (leaning out at the top)
        # The clear post moulded into the back window that it's bolted to, and the bolt.
        t = np.linspace(0, 2 * np.pi, 33); f = lambda v: np.sign(v) * np.abs(v) ** 0.5; rows = []
        for y in np.linspace(36, 68.4, 9):
            k = (y - 36) / 32.4; rows.append(np.column_stack([-101.3 + 2.2 * k + (8.7 - 0.7 * k) * f(np.cos(t)), np.full(33, y), side * 34.2 + (5.8 - 0.8 * k) * f(np.sin(t))]))
        p = put(np.stack(rows).reshape(-1, 3)); m.add("Glass", p, grid(9, 33, True), plane(p))
        b = [np.column_stack([-100.8 + r * np.cos(t), np.full(33, 69.0 + h), side * 34.2 + r * np.sin(t)]) for r, h in ((2.6, 0), (2.6, 0.9), (1.9, 1.9), (0.01, 2.2))]
        p = put(np.stack(b).reshape(-1, 3)); m.add("Clip", p, grid(4, 33, True))


def body():
    m = skin(); wing(m)
    return m


if __name__ == "__main__":
    zf, zr = 0.080 - WIDE / 2, 0.0805 - WIDE / 2
    base.FRONT, base.REAR, base.WHEEL = FRONT, REAR, WHEEL_R
    base.save(base.ROOT / "assets/models/mini_car.glb", {"Body": body(), "Floor": base.floor(), "Wheel": base.wheel(WIDE, WHEEL_F), "WheelRear": base.wheel(WIDE, WHEEL_R)},
              {"WheelFR": (FRONT, WHEEL_F, zf), "WheelFL": (FRONT, WHEEL_F, -zf), "WheelRR": (REAR, WHEEL_R, zr), "WheelRL": (REAR, WHEEL_R, -zr)})
    for colour in (("blaze", "#1f56d1", "#f4f6f8", "#0c1f52"), ("venom", "#2bbd3e", "#f4f6f8", "#0b2413"), ("scarlet", "#d91f26", "#f4f6f8", "#1a1a1d"),
                   ("sunburst", "#ffc412", "#f4f6f8", "#1a1a1d"), ("silver", "#b4bac1", "#d91f26", "#26292e")):
        paint(*colour)
