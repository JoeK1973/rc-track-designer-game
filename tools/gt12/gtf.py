"""The GTF, Phat Bodies' 1:12 GT shell, used with their permission (Jon's, 1 Jan 2027).

Its shape is measured, not drawn: gtf_shell.npz is one half of the real shell, worked out from twelve
photos taken all the way round one with a ruler in them, to about half a millimetre (hundredths of a
millimetre; x along the car, as the game has it, y up from the desk and z out to its side). The lines below, where
its windows, lamps and wheel openings are, were traced from the same photos.

    python tools/gt12/gtf.py      (needs numpy and Pillow; run from the project)

Writes assets/models/<car>_car.glb for the three classes that run it.
"""
import sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.path.insert(0, str(HERE.parent / "lmp12"))
sys.dont_write_bytecode = True
import stand_in as base
from stand_in import FRONT, REAR, Mesh, clip, grid

UP = 4.5               # mm: how far off the ground it's mounted
SETTLED = 60.0         # mm: a shell springs out at the bottom off its chassis. Past here it's drawn back in to its class's width.
BACK, NOSE = -146.0, 193.5
WIDTHS = {"gt12": (85.0, 0.0818, 0.026), "gt12evo": (86.2, 0.0850, 0.026), "lmgt3": (86.2, 0.0850, 0.039)}  # (half the shell's (mm), the tyres' outer faces, how wide the back ones are)

# Traced round each, mm. Side views are (x, y), from above (x, z), and from the ends (z, y).
SIDE = [(57.6, 57.0), (58.2, 49.3), (40, 49.9), (20, 51.4), (2, 54.3), (-14, 57.5), (-29, 59.6), (-43.5, 61.4), (-33, 63.6), (-21, 67.0), (-10, 69.6), (2, 71.0), (13, 71.7), (25, 71.5), (36, 69.8), (46, 66.4), (53.5, 61.8)]
SCREEN = [(98.6, 0), (98.5, 20), (97.0, 36), (93.0, 47), (88.0, 53.0), (82, 54.4), (60, 50.0), (37.5, 42.5), (37.5, 30), (41.5, 14), (43, 0)]
REAR_SCREEN = [(-36.5, 0), (-35.5, 20), (-34, 34), (-38, 40), (-54, 45.5), (-65, 46.5), (-76, 45.0), (-86, 41), (-102, 35), (-117, 30.0), (-120, 24), (-120.3, 0)]
HEADLAMP = [(175.0, 42.0), (171.8, 41.2), (165, 42.0), (157.5, 44.6), (147, 46.6), (138, 49.0), (130.4, 52.8), (129.0, 58.2), (136, 58.8), (146.8, 58.5), (155.8, 57.3), (163.5, 55.7), (168.8, 52.5), (172.6, 48.0)]
MOUTH = [(0, 11.4), (22, 11.3), (43, 10.6), (56, 10.4), (62.5, 11.6), (62.0, 17.5), (57, 21.4), (42, 22.8), (20, 23.5), (0, 23.7)]
TAIL_LAMP = (62.5, 43.0, 6.9, 5.6)                                             # (middle z, y; half as wide and high)
ARCH_F = [(140.4, -9), (139.6, 11), (138.3, 20.4), (135.6, 28), (130.8, 34.4), (124.7, 38.3), (118, 40.1), (110.7, 40.4), (103.3, 39.0), (96.2, 35.9), (89.9, 29.9), (86.0, 23), (84.5, 14), (84.3, -9)]
ARCH_R = [(-61.8, -9), (-62.6, 12), (-66, 21.5), (-70.8, 28.6), (-77, 33.7), (-84.4, 36.6), (-91.4, 37.3), (-98.3, 35.2), (-104.9, 30.2), (-110, 23.5), (-113.5, 16), (-116.3, 8.5), (-118.7, 3), (-119, -9)]
# The wing, from the side: a sheet that's flat, then turns up at the back; and its end plates.
WING = [(-99.5, 63.6), (-106, 63.0), (-114, 63.2), (-122, 64.6), (-129, 67.6), (-135, 72.4), (-140, 78.4), (-144, 85.3)]
PLATE = [(-99.0, 63.2), (-101.0, 75), (-106.0, 84.6), (-125, 86.2), (-143.5, 91.0), (-143.8, 84), (-140, 74), (-133, 65.5), (-122, 62.9), (-110, 62.0)]
OVER = 83.5            # half the wing's width
POSTS = (-120.5, 49.5)  # where the two lumps it's bolted to are (x, z), and they're up to
POST_TOP = 62.6


def round_off(p, n=3, sharp=()):
    """A traced outline, smoothed but for these of its points."""
    p = np.array(p, float)
    for i in sorted(sharp, reverse=True):
        p = np.insert(p, [i, i + 1], [p[i] + 0.04 * (p[i - 1] - p[i]), p[i] + 0.04 * (p[(i + 1) % len(p)] - p[i])], 0)
    for _ in range(n):
        q = np.roll(p, -1, 0); p = np.stack([0.75 * p + 0.25 * q, 0.25 * p + 0.75 * q], 1).reshape(-1, 2)
    return p


def mirrored(p):
    """Half an outline whose ends are on the car's middle, and its other half."""
    p = np.array(p, float); k = 1 if p[0][1] == 0 and p[-1][1] == 0 else 0
    return np.concatenate([p, (p * ([1, -1] if k else [-1, 1]))[::-1][1:-1]])


def inside(a, b, outline):
    """How far inside an outline each point is (mm; less than 0: outside)."""
    P = np.column_stack([a, b]); o = np.array(outline, float); q = np.roll(o, -1, 0); far = np.full(len(P), 1e18); odd = np.zeros(len(P), bool)
    for s, e in zip(o, q):
        d = e - s; t = np.clip(((P - s) @ d) / max(d @ d, 1e-12), 0, 1); far = np.minimum(far, ((P - s - t[:, None] * d) ** 2).sum(1))
        odd ^= ((s[1] > P[:, 1]) != (e[1] > P[:, 1])) & (P[:, 0] < (e[0] - s[0]) * (P[:, 1] - s[1]) / (e[1] - s[1] if e[1] != s[1] else 1e-12) + s[0])
    return np.sqrt(far) * np.where(odd, 1, -1)


def shape():
    """The measured half and its mirror: points (mm) and faces."""
    d = np.load(HERE / "gtf_shell.npz"); V, F = d["points"].astype(float) / 100, d["faces"].astype(int)
    mid = np.abs(V[:, 2]) < 0.02; n = len(V); other = np.arange(n) + n; other[mid] = np.nonzero(mid)[0]
    V = np.concatenate([V, V * [1, 1, -1]]); F = np.concatenate([F, other[F][:, ::-1]])
    used, F = np.unique(F, return_inverse=True)
    return V[used], F.reshape(-1, 3)


def drawn_in(V, half):
    """As it sits on its chassis: its sides no further out than half."""
    V = V.copy(); az = np.abs(V[:, 2])
    x = np.linspace(-150, 200, 71); wide = np.array([az[np.abs(V[:, 0] - a) < 6].max(initial=0) for a in x])
    wide = np.convolve(np.pad(wide, 3, mode="edge"), np.ones(7) / 7, "valid")
    k = np.clip((half - SETTLED) / np.maximum(np.interp(V[:, 0], x, np.maximum(wide, half)) - SETTLED, 1e-6), 0, 1)
    V[:, 2] = np.sign(V[:, 2]) * np.where(az > SETTLED, SETTLED + (az - SETTLED) * k, az)
    return V


def plane(v):
    """The livery's laid on from above, and wrapped down the sides, or its edges would wander where they're nearly upright."""
    v = np.asarray(v) * 1000; az = np.abs(v[:, 2]); t = np.clip((az - 46) / 18, 0, 1)
    az = az + 0.9 * np.maximum(0, 60 - v[:, 1]) * t * t * (3 - 2 * t) * np.clip((125 - v[:, 0]) / 40, 0, 1)
    return np.stack([(v[:, 0] - BACK) / (NOSE - BACK), 0.5 + np.sign(v[:, 2]) * np.minimum(az, 94) / 190], 1)


def skin(half):
    m = Mesh(); V, F = shape(); x, y, z = V.T; az = np.abs(z)
    lamp = lambda P: (1 - np.sqrt(((np.abs(P[:, 2]) - TAIL_LAMP[0]) / TAIL_LAMP[2]) ** 2 + ((P[:, 1] - TAIL_LAMP[1]) / TAIL_LAMP[3]) ** 2)) * 5
    side, screen, back, head, mouth = round_off(SIDE, 3, (1, 7)), round_off(mirrored(SCREEN)), round_off(mirrored(REAR_SCREEN)), round_off(HEADLAMP, 2, (0, 7)), round_off(mirrored(MOUTH), 2)
    af, ar = round_off(ARCH_F), round_off(ARCH_R)
    away = lambda P: np.maximum.reduce([np.minimum(np.maximum(inside(P[:, 0], P[:, 1], af), inside(P[:, 0], P[:, 1], ar)), np.abs(P[:, 2]) - 50),
                                        np.interp(np.abs(P[:, 2]), [0, 38, 62, 88], [14.6, 12.8, 10.0, 5.0]) * np.clip((-112 - P[:, 0]) / 4, 0, 1) + 0.6 - P[:, 1]])
    glass = lambda P: np.maximum.reduce([np.minimum(inside(P[:, 0], P[:, 1], side), np.abs(P[:, 2]) - 38), np.minimum(inside(P[:, 0], P[:, 2], screen), P[:, 1] - 46), np.minimum(inside(P[:, 0], P[:, 2], back), P[:, 1] - 46)])
    # The mouth's pressed in, which leaves the splitter standing out under it.
    V[:, 0] -= 3.2 * np.clip(0.5 + inside(z, y, mouth) / 3.5, 0, 1) ** 1.5 * np.clip((x - 150) / 12, 0, 1)
    V, _, F = clip(V, F, away(V)); whole = F
    parts, P, rest = [], V, F
    for mat, g in (("Glass", glass), ("Lamp", lambda P: np.minimum(inside(P[:, 0], np.abs(P[:, 2]), head), P[:, 1] - 25)), ("Tail", lambda P: np.minimum(lamp(P), -110 - P[:, 0])),
                   ("Underside", lambda P: np.minimum(inside(P[:, 2], P[:, 1], mouth), P[:, 0] - 150))):
        P, yes, rest = clip(P, rest, g(P)); parts.append((mat, yes))
    parts.append(("LmpLivery", rest))
    V = (drawn_in(V, half) + [0, UP, 0]) / 1000; P = (drawn_in(P, half) + [0, UP, 0]) / 1000
    n = np.zeros_like(P)   # (smoothed as one skin, or the cuts would show as creases)
    for _, f in parts:
        face = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
        for k in range(3): np.add.at(n, f[:, k], face)
    if (n[:, 1] * (P[:, 1] > 0.075)).sum() < 0: raise SystemExit("gtf_shell.npz is inside out")
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    for mat, f in parts:
        m.parts.setdefault(mat, []).append((P.astype(np.float32), n.astype(np.float32), plane(P).astype(np.float32), f))
    W = V - 0.0010 * n[:len(V)]
    m.parts["Underside"].append((W.astype(np.float32), -n[:len(V)].astype(np.float32), plane(V).astype(np.float32), whole[:, ::-1]))
    return m, V


def sheet(m, mat, V, flip=False):
    """A grid of points [n, k, 3] (mm), seen from both sides."""
    a, b = V.shape[:2]; p = (V.reshape(-1, 3) + [0, UP, 0]) / 1000
    for f in (False, True):
        m.add(mat, p, grid(a, b, f), np.full((len(p), 2), 0.5))


def wing(m, over):
    w = round_off_open(WING); s = np.linspace(-1, 1, 41)
    arch = np.clip((w[:, 0] + 142) / 20, 0, 1)
    sheet(m, "Underside", np.stack([np.column_stack([w[:, 0], w[:, 1] + 2.6 * arch * (1 - t * t), np.full(len(w), t * over)]) for t in s]))
    o = round_off(PLATE, 2); mid = o.mean(0)
    for side in (-1, 1):
        for out in (0.0, 0.9):
            V = np.stack([mid + (np.concatenate([o, o[:1]]) - mid) * r for r in (0, 0.5, 1)])   # (leaning out at the top)
            sheet(m, "Underside", np.concatenate([V, side * (over + out + 1.5 * np.maximum(0, (V[..., 1:] - 72) / 18))], 2))


def round_off_open(p, n=3):
    p = np.array(p, float)
    for _ in range(n):
        q = np.stack([0.75 * p[:-1] + 0.25 * p[1:], 0.25 * p[:-1] + 0.75 * p[1:]], 1).reshape(-1, 2); p = np.concatenate([p[:1], q[1:-1], p[-1:]])
    return p


def posts(m, V):
    """The two lumps in the back deck that the wing's bolted to."""
    t = np.linspace(0, 2 * np.pi, 33); f = lambda v: np.sign(v) * np.abs(v) ** 0.55
    for side in (-1, 1):
        rows = []
        for k in np.linspace(0, 1, 9):
            g = 1 - (1 - k) ** 2.2 if k < 1 else 1                     # (spreading out where it meets the deck)
            a, b = 18.0 - 9.0 * g, 11.5 - 5.0 * g
            rows.append(np.column_stack([POSTS[0] + 1.5 * (1 - g) + a * f(np.cos(t)), np.full(33, 49.0 + (POST_TOP - 49.0) * k), side * POSTS[1] + b * f(np.sin(t))]))
        rows.append(np.column_stack([np.full(33, POSTS[0]), np.full(33, POST_TOP + 0.2), np.full(33, side * POSTS[1])]))
        R = np.stack(rows); p = (R.reshape(-1, 3) + [0, UP, 0]) / 1000
        m.add("LmpLivery", p, grid(len(rows), 33, True), plane(p))


def body(half):
    m, V = skin(half); wing(m, min(OVER, half - 2.2)); posts(m, V)
    return m


if __name__ == "__main__":
    for car, (half, out, wide) in WIDTHS.items():
        zf, zr = out - base.WIDE_F / 2, out - wide / 2
        back = 0.0215 if car == "lmgt3" else 0.02075; front = 0.0215 if car == "lmgt3" else base.WHEEL_F
        base.save(base.ROOT / f"assets/models/{car}_car.glb", {"Body": body(half), "Wheel": base.wheel(base.WIDE_F, front), "WheelRear": base.wheel(wide, back, 6 if wide < 0.03 else 0)},
                  {"WheelFR": (FRONT, front, zf), "WheelFL": (FRONT, front, -zf), "WheelRR": (REAR, back, zr), "WheelRL": (REAR, back, -zr)})
