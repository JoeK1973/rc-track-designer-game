#!/usr/bin/env python3
"""Makes assets/models/people.glb: the drivers on the rostrum and the marshals.

They're all invented: built up here from simple rounded shapes melted together
(signed distance fields), not from photos or scans of anyone. Change a size, a
pose or the clothes below and run it again.

    pip install numpy scikit-image fast-simplification
    python3 tools/make_people.py assets/models/people.glb

Units are metres; y is up and a person faces +x with +z on their right, like the
cars. Each person is two nodes: <Name> (body) and, inside it, Head, with its
origin at the top of the neck so it can turn. What a surface is made of is in
UV.x (see PARTS); the shader (assets/shaders/person.gdshader) gives it its
colour. Vertex colour red is how much light gets into the folds and corners.
"""
import json
import struct
import sys

import fast_simplification
import numpy as np
from skimage import measure

# The order matters: person.gdshader has the same list.
PARTS = ["skin", "hair", "top", "trousers", "shoes", "vest", "band", "kit", "wheel", "cap", "eyes", "lips"]

V = lambda *a: np.array(a, float)


# --- Shapes: each takes points (n, 3) and gives distances (negative inside) ----

def ball(c, r):
    """An egg: r is a radius or one for each axis."""
    c, r = V(*c), np.broadcast_to(np.asarray(r, float), 3)

    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=1)
        k1 = np.linalg.norm(q / r, axis=1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -r.min())
    return f


def limb(a, b, ra, rb):
    """A rounded cone from a to b."""
    a, b = V(*a), V(*b)
    ab = b - a
    n = max(ab @ ab, 1e-12)

    def f(p):
        t = np.clip((p - a) @ ab / n, 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return f


def box(c, half, r=0.004, turn=None):
    c, half = V(*c), V(*half)

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        q = np.abs(q) - (half - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    return f


def disc(c, axis, radius, half, r=0.004):
    c, axis = V(*c), V(*axis) / np.linalg.norm(axis)

    def f(p):
        q = p - c
        h = q @ axis
        d = np.stack([np.linalg.norm(q - h[:, None] * axis, axis=1) - radius + r, np.abs(h) - half + r], 1)
        return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1) - r
    return f


def melt(k, *fs):
    """Joined, with a smooth blend k metres wide."""
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d
    return f


def both(*fs):
    return lambda p: np.max([g(p) for g in fs], 0)


def less(f, g, k=0.006):
    def h(p):
        a, b = f(p), -g(p)
        t = np.clip(0.5 - 0.5 * (a - b) / k, 0, 1)
        return a * (1 - t) + b * t + k * t * (1 - t)
    return h


def grown(f, by):
    return lambda p: f(p) - by


def above(point, normal):
    point, normal = V(*point), V(*normal) / np.linalg.norm(normal)
    return lambda p: -((p - point) @ normal)


def folds(f, size, *spots):
    """Creases in cloth, strongest near the spots [(centre, reach, direction)]."""
    def h(p):
        out = f(p)
        for c, reach, way, n in spots:
            q = p - V(*c)
            near = np.exp(-(q ** 2).sum(1) / reach ** 2)
            a = q @ (V(*way) / np.linalg.norm(way)) * n
            wobble = 1.3 * np.sin(q[:, 2] * 31 + q[:, 0] * 23)
            out = out + size * near * np.sin(a + wobble)
        return out
    return h


def elbow(shoulder, wrist, upper, lower, towards):
    """Where the elbow (or knee) goes."""
    s, w = V(*shoulder), V(*wrist)
    d = w - s
    n = np.linalg.norm(d)
    u = d / n
    n = min(n, (upper + lower) * 0.999)
    a = (upper ** 2 - lower ** 2 + n ** 2) / (2 * n)
    h = np.sqrt(max(upper ** 2 - a ** 2, 0))
    t = V(*towards)
    t = t - (t @ u) * u
    return s + u * a + t / np.linalg.norm(t) * h


# --- A person ------------------------------------------------------------------

def hand(wrist, way, palm, curl, r=1.0):
    """A hand at the end of an arm going `way`, its palm facing `palm`; curl 0
    (open) to 1 (a fist)."""
    way = V(*way) / np.linalg.norm(way)
    palm = V(*palm) - (V(*palm) @ way) * way
    palm = palm / np.linalg.norm(palm)
    side = np.cross(way, palm)
    w = V(*wrist)
    shapes = [limb(w, w + way * 0.03, 0.025 * r, 0.027 * r),
              limb(w + way * 0.045 + side * 0.016, w + way * 0.085 + side * 0.024, 0.019 * r, 0.015 * r),
              limb(w + way * 0.045 - side * 0.016, w + way * 0.085 - side * 0.024, 0.019 * r, 0.015 * r),
              limb(w + way * 0.05, w + way * 0.088, 0.019 * r, 0.015 * r)]
    for i in range(4):
        at = w + way * (0.094 - 0.004 * abs(i - 1.2)) + side * (0.031 - 0.0205 * i)
        bend = curl * 1.35
        for length in (0.036, 0.026, 0.02):
            a = bend
            d = way * np.cos(a) + palm * np.sin(a)
            to = at + d * length
            shapes.append(limb(at, to, 0.0098 * r, 0.0088 * r))
            at = to
            bend += curl * 1.15
    t = w + way * 0.035 + side * 0.026
    t2 = t + (way * 0.75 + side * 0.55 + palm * 0.5) * 0.034
    shapes += [limb(t, t2, 0.0155 * r, 0.0115 * r), limb(t2, t2 + (way * 0.8 - side * 0.25 * curl + palm * 0.55) * 0.032, 0.0115 * r, 0.0092 * r)]
    return melt(0.010, *shapes)


def person(build=1.0, belly=0.0, shoulders=1.0, hips=1.0, bust=0.0, sleeves="short", hair="short", cap=False,
           beard=False, glasses=False, vest=False, pose="drive", hood=False):
    """Every part's shape, in the person's own frame, and where the neck is."""
    parts = {}
    b = build
    lean = {"drive": 0.02, "stand": 0.0, "hips": 0.0, "ready": 0.30}[pose]

    # The trunk leans from the hips.
    hip_y = 0.93 if pose != "ready" else 0.80
    c, s = np.cos(lean * 1.55), np.sin(lean * 1.55)
    back = -0.10 if pose == "ready" else 0.0

    def up(x, y, z):
        """A point on the trunk of someone standing straight, put where it is in this pose."""
        dy = y - 0.93
        return V(back + x * c + dy * s, hip_y - x * s + dy * c, z)

    # Legs
    stance = 0.115 if pose != "ready" else 0.17
    leg = []
    feet = []
    for side in (-1, 1):
        h = V(back, hip_y - 0.02, side * 0.088 * hips)
        foot = V(0.0 + (0.05 if side > 0 and pose in ("hips", "stand") else 0.0), 0.085, side * stance)
        knee = elbow(h, foot, 0.432, 0.415, (1, 0, side * 0.12))
        leg += [limb(h, knee, 0.093 * b, 0.067 * b), limb(knee, foot + V(-0.008, 0.02, 0), 0.067 * b, 0.060),
                limb(foot + V(-0.008, 0.06, 0), foot + V(-0.004, -0.018, 0), 0.060, 0.064)]
        out = V(0.97, 0, side * 0.2)
        feet.append(melt(0.02, ball(foot + V(-0.018, -0.045, 0), (0.048, 0.042, 0.036)),
                         limb(foot + V(-0.01, -0.02, 0), foot + out * 0.075 + V(0, -0.038, 0), 0.037, 0.034),
                         ball(foot + out * 0.118 + V(0, -0.052, 0), (0.060, 0.033, 0.044))))
        # The sole: the shoe's own outline, a little bigger.
        feet.append(both(grown(feet[-1], 0.0055), lambda p: np.abs(p[:, 1] - 0.0115) - 0.0115))
    seat = melt(0.05, ball(up(-0.012, 0.935, 0), (0.118 * b, 0.115, 0.163 * hips * (0.5 + 0.5 * b))),
                ball(up(-0.055, 0.90, -0.07), (0.085, 0.095, 0.088)), ball(up(-0.055, 0.90, 0.07), (0.085, 0.095, 0.088)))
    trousers = melt(0.035, seat, *leg)
    marks = []
    for i, side in enumerate((-1, 1)):
        marks += [((0.0, 0.16, side * stance), 0.11, (0.15, 1, 0), 150), ((0.02, 0.5, side * stance), 0.10, (0.5, 1, 0), 110),
                  (tuple(up(0.06, 0.88, side * 0.07)), 0.09, (0.5, 1, side * 0.7), 120)]
    parts["trousers"] = folds(trousers, 0.0034, *marks)
    parts["shoes"] = lambda p: np.min([f(p) for f in feet], 0)

    # Trunk
    chest = [ball(up(-0.005, 1.29, 0), (0.118 * b, 0.185, 0.165 * shoulders)),
             ball(up(0.0, 1.10, 0), ((0.104 + belly * 0.35) * b, 0.17, 0.142 * b)),
             limb(up(-0.012, 1.425, -0.125 * shoulders), up(-0.012, 1.425, 0.125 * shoulders), 0.062, 0.062),
             ball(up(-0.005, 0.97, 0), (0.118 * b, 0.11, 0.160 * hips * (0.45 + 0.55 * b)))]
    if belly:
        chest.append(ball(up(0.045 + belly * 0.5, 1.07, 0), (0.095 + belly, 0.135, 0.125 + belly * 0.6)))
    if bust:
        chest += [ball(up(0.058, 1.255, side * 0.062), (0.052 + bust, 0.085, 0.070)) for side in (-1, 1)]
    trunk = melt(0.06, *chest)

    # Arms
    tx = up(0.315, 1.135, 0.0)  # the transmitter
    want = {}
    if pose == "drive":
        want = {-1: (tx + V(-0.062, -0.028, -0.036), (0.55, 0.28, 0.62), (0.5, -0.45, 0.75), 0.80, (-0.35, -0.75, -0.55)),
                1: (tx + V(-0.075, 0.025, 0.118), (0.85, 0.12, -0.42), (-0.05, -0.15, -1), 0.45, (-0.35, -0.75, 0.6))}
    elif pose == "stand":
        for side in (-1, 1):
            want[side] = (V(0.06 + 0.02 * side, 0.865, side * 0.285), (0.16, -1, -0.04 * side), (0.1, 0, -side), 0.34, (-1, 0, side * 0.35))
    elif pose == "hips":
        for side in (-1, 1):
            want[side] = (V(0.012, 1.035, side * 0.212), (0.62, -0.42, -side * 0.42), (0.1, -0.2, -side), 0.30, (-0.35, 0, side))
    else:
        for side in (-1, 1):
            want[side] = (V(0.175, 0.60, side * 0.172), (0.35, -0.85, -0.06 * side), (-0.7, -0.4, 0), 0.5, (-0.4, 0.1, side * 0.8))
    skin, sleeve, marks = [], [], []
    for side in (-1, 1):
        wrist, way, palm, curl, out = want[side]
        sh = up(-0.012, 1.415, side * 0.183 * shoulders)
        el = elbow(sh, wrist, 0.285, 0.262, out)
        skin += [melt(0.03, limb(sh, el, 0.050 * b, 0.040 * b), limb(el, wrist, 0.041 * b, 0.0265)),
                 hand(wrist, way, palm, curl, 0.94 + 0.06 * b)]
        if sleeves == "short":
            end = sh + (el - sh) * 0.66
            sleeve.append(limb(sh, end, 0.063 * b, 0.061 * b))
            marks.append((tuple(end), 0.07, tuple(el - sh), 120))
        else:
            cuff = el + (wrist - el) * 0.93
            sleeve += [limb(sh, el, 0.065 * b, 0.054 * b), limb(el, cuff, 0.055 * b, 0.042), limb(cuff - (wrist - el) * 0.10, cuff, 0.046, 0.038)]
            marks += [(tuple(el), 0.09, tuple(wrist - sh), 130), (tuple(cuff), 0.06, tuple(wrist - el), 190)]
    neck = up(-0.012, 1.475, 0)
    skin.append(limb(neck + V(0, -0.05, 0), neck + V(0.018, 0.07, 0), 0.058 * (0.6 + 0.4 * b), 0.052 * (0.6 + 0.4 * b)))
    parts["skin"] = lambda p: np.min([f(p) for f in skin], 0)
    hem = above(up(0, 0.885, 0), up(0, 1, 0) - up(0, 0, 0))
    top = melt(0.035, grown(trunk, 0.012), *sleeve)
    marks += [(tuple(up(0.09, 1.0, 0.06)), 0.10, (0.1, 1, 0.5), 85), (tuple(up(0.09, 1.0, -0.06)), 0.10, (0.1, 1, -0.5), 85),
              (tuple(up(-0.10, 1.02, 0)), 0.12, (0, 1, 0.25), 95),
              (tuple(up(0.07, 1.36, 0.12)), 0.07, (0.2, 1, -0.9), 110), (tuple(up(0.07, 1.36, -0.12)), 0.07, (0.2, 1, 0.9), 110)]
    top = folds(top, 0.0036, *marks)
    collar = limb(neck + V(0, 0.005, 0), neck + V(0.03, 0.3, 0), 0.066, 0.075)
    top = less(both(top, hem), collar, 0.008)
    if hood:
        ring = melt(0.03, limb(up(-0.095, 1.46, -0.06), up(-0.095, 1.46, 0.06), 0.045, 0.045),
                    limb(up(-0.09, 1.44, -0.07), up(-0.10, 1.36, 0), 0.042, 0.036), limb(up(-0.09, 1.44, 0.07), up(-0.10, 1.36, 0), 0.042, 0.036))
        top = melt(0.02, top, less(ring, collar, 0.01))
    parts["top"] = top
    if vest:
        over = melt(0.04, grown(trunk, 0.024), limb(up(-0.012, 1.412, -0.125 * shoulders), up(-0.012, 1.412, 0.125 * shoulders), 0.083, 0.083))
        smooth = over
        over = folds(over, 0.0022, *marks[-5:])
        arm_holes = [limb(up(-0.012, 1.35, side * 0.222 * shoulders), up(-0.012, 1.40, side * 0.4), 0.093, 0.12) for side in (-1, 1)]
        v_neck = melt(0.02, limb(neck, neck + V(0.02, 0.2, 0), 0.080, 0.1), limb(neck + V(0.07, 0, 0), up(0.16, 1.28, 0), 0.055, 0.012))
        cut = lambda f: less(less(less(both(f, above(up(0, 0.90, 0), up(0, 1, 0) - up(0, 0, 0))), arm_holes[0]), arm_holes[1]), v_neck)
        parts["vest"] = cut(over)
        axis = up(0, 1, 0) - up(0, 0, 0)
        def stripe(y):
            o = up(0, y, 0)
            return lambda p: np.abs((p - o) @ axis) - 0.0245
        straps = lambda p: np.abs(np.abs(p[:, 2]) - 0.098 * shoulders) - 0.0245
        high = above(up(0, 1.12, 0), axis)
        marks_on = lambda p: np.minimum(np.minimum(stripe(1.005)(p), stripe(1.125)(p)), np.maximum(straps(p), high(p)))
        parts["band"] = both(grown(cut(smooth), 0.0034), marks_on)
    if pose == "drive":
        t = np.array([V(0.94, 0.34, 0), V(-0.34, 0.94, 0), V(0, 0, 1)]).T
        grip = tx + V(-0.012, -0.03, 0)
        at = lambda x, y, z: tx + t @ V(x, y, z)
        kit = melt(0.012, box(at(0.012, 0.045, 0.004), (0.058, 0.030, 0.032), 0.010, t), limb(grip + V(0.004, 0.035, 0), grip + V(-0.018, -0.070, 0), 0.0225, 0.023),
                   box(at(0.0, -0.105, 0), (0.062, 0.016, 0.046), 0.009, t), box(at(0.052, 0.075, 0), (0.030, 0.020, 0.027), 0.006, t))
        kit_2 = melt(0.004, limb(at(0.0, 0.05, 0.03), at(0.0, 0.05, 0.052), 0.012, 0.012), limb(at(0.085, 0.085, 0), at(0.092, 0.155, 0), 0.0052, 0.0045))
        parts["kit"] = lambda p: np.minimum(kit(p), kit_2(p))
        parts["wheel"] = less(disc(at(0.0, 0.05, 0.066), (0, 0, 1), 0.029, 0.016, 0.005), disc(at(0.0, 0.05, 0.083), (0, 0, 1), 0.019, 0.007, 0.003), 0.003)

    # Head, round its own origin (the top of the neck): it's turned by the game.
    o = neck + V(0.012, 0.055, 0)
    at = lambda x, y, z=0.0: V(x, y, z)
    skull = melt(0.035, ball(at(-0.010, 0.118), (0.096, 0.092, 0.076)), ball(at(0.028, 0.060), (0.062, 0.078, 0.058)),
                 ball(at(0.045, 0.012), (0.038, 0.030, 0.036)))
    face = melt(0.012, skull, ball(at(0.074, 0.103), (0.018, 0.012, 0.046)),  # brow
                limb(at(0.083, 0.092), at(0.099, 0.060), 0.0075, 0.0105), ball(at(0.092, 0.054, 0.010), 0.0085), ball(at(0.092, 0.054, -0.010), 0.0085),
                ball(at(0.068, 0.060, 0.033), (0.020, 0.020, 0.020)), ball(at(0.068, 0.060, -0.033), (0.020, 0.020, 0.020)),
                ball(at(0.077, 0.004), (0.015, 0.014, 0.017)))
    for side in (-1, 1):
        face = less(face, ball(at(0.094, 0.0855, side * 0.0315), (0.014, 0.0115, 0.0185)), 0.010)
        ear = less(ball(at(-0.008, 0.083, side * 0.0765), (0.0185, 0.031, 0.0095)), ball(at(-0.004, 0.085, side * 0.088), (0.010, 0.019, 0.0075)), 0.004)
        face = melt(0.006, face, ear)
    face = less(face, limb(at(0.102, 0.0275, -0.021), at(0.102, 0.0275, 0.021), 0.0032, 0.0032), 0.004)
    throat = limb(at(-0.016, 0.03), at(-0.026, -0.075), 0.050 * (0.6 + 0.4 * b), 0.052 * (0.6 + 0.4 * b))
    head = {"skin": melt(0.02, face, throat)}
    head["eyes"] = lambda p: np.minimum(*[ball(at(0.0725, 0.0855, side * 0.0315), (0.0118, 0.0066, 0.0140))(p) for side in (-1, 1)])
    head["lips"] = melt(0.004, ball(at(0.0885, 0.0315), (0.0085, 0.0052, 0.0195)), ball(at(0.0870, 0.0225), (0.0085, 0.0058, 0.0165)))
    brows = [limb(at(0.0910, 0.1068, side * 0.016), at(0.0775, 0.1062, side * 0.047), 0.0052, 0.0038) for side in (-1, 1)]
    hairs = [lambda p: np.min([f(p) for f in brows], 0)]
    cover = ball(at(-0.014, 0.118), (0.109, 0.103, 0.0875))
    # The hairline: over the forehead, down in front of the ears and round the neck.
    line = melt(0.02, above(at(0.052, 0.142), (-0.75, 0.75, 0)), both(above(at(0.012, 0, 0), (-1, 0.05, 0)), above(at(0, 0.062), (-0.2, 1, 0))))
    if hair in ("short", "tail"):
        mop = folds(both(cover, line), 0.0022, ((0, 0.15, 0), 0.2, (0.4, 0.1, 1), 260))
        if hair == "tail":
            mop = melt(0.012, mop, ball(at(-0.118, 0.135), 0.021), limb(at(-0.125, 0.13), at(-0.152, 0.05), 0.027, 0.028), limb(at(-0.152, 0.05), at(-0.135, -0.075), 0.028, 0.010))
        if cap: # (none of it above the cap's rim, or it comes through)
            mop = both(mop, above(at(0.0, 0.131), (0.12, -1, 0)))
        hairs.append(less(mop, melt(0.004, *[ball(at(-0.006, 0.080, side * 0.083), (0.022, 0.032, 0.014)) for side in (-1, 1)]), 0.004))
    elif hair == "thin":
        low = both(grown(cover, -0.006), above(at(0.0, 0, 0), (-1, 0, 0)), above(at(0, 0.13), (0, -1, 0)), above(at(0, 0.058), (0, 1, 0)))
        hairs.append(low)
    if beard:
        chin = both(grown(melt(0.03, ball(at(0.036, 0.040), (0.062, 0.068, 0.0605)), ball(at(0.050, 0.004), (0.038, 0.032, 0.040))), 0.004),
                    above(at(0.03, 0.046), (0.28, -1, 0)), above(at(0.0, 0, 0), (1, 0, 0)))
        hairs.append(less(chin, ball(at(0.098, 0.027), (0.018, 0.0115, 0.022)), 0.004))
    head["hair"] = lambda p: np.min([f(p) for f in hairs], 0)
    if cap:
        crown = both(melt(0.01, ball(at(-0.010, 0.122), (0.1085, 0.0995, 0.0885))), above(at(0.0, 0.123), (-0.12, 1, 0)))
        peak = both(ball(at(0.092, 0.1265), (0.090, 0.030, 0.074)), lambda p: np.abs(p[:, 1] - (0.138 - 0.22 * (p[:, 0] - 0.07) - 1.9 * p[:, 2] ** 2)) - 0.0042, above(at(0.045, 0), (1, 0, 0)))
        button = ball(at(-0.010, 0.2215), (0.009, 0.005, 0.009))
        head["cap"] = lambda p: np.min([crown(p), peak(p), button(p)], 0)
    if glasses:
        rims = []
        for side in (-1, 1):
            rims.append(less(disc(at(0.0985, 0.086, side * 0.0335), (1, 0.1, side * 0.22), 0.0225, 0.0028, 0.0015), disc(at(0.0985, 0.086, side * 0.0335), (1, 0.1, side * 0.22), 0.0185, 0.02), 0.0015))
            rims.append(limb(at(0.089, 0.092, side * 0.056), at(-0.008, 0.096, side * 0.0855), 0.0024, 0.0024))
        rims.append(limb(at(0.104, 0.090, -0.012), at(0.104, 0.090, 0.012), 0.0024, 0.0024))
        head["kit"] = lambda p: np.min([f(p) for f in rims], 0)
    return parts, head, o


# --- Shapes to triangles -----------------------------------------------------------

def solid(f, lo, hi, step):
    """The surface of a shape, found coarsely first so that only the cells near it
    are worked out finely."""
    lo, hi = V(*lo), V(*hi)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    block = 8
    m = np.ceil(n / block).astype(int)
    mid = np.stack(np.meshgrid(*[np.arange(k) for k in m], indexing="ij"), -1).reshape(-1, 3)
    centres = lo + (mid * block + block / 2) * step
    d = f(centres)
    reach = block * step * 0.95
    grid = np.full(m * block + 1, 1.0, np.float32)
    far = np.repeat(np.repeat(np.repeat(d.reshape(m), block, 0), block, 1), block, 2)
    grid[:-1, :-1, :-1] = np.where(far < 0, -0.1, 0.1)
    near = mid[np.abs(d) < reach]
    if len(near) == 0:
        return None
    r = np.arange(block + 1)
    local = np.stack(np.meshgrid(r, r, r, indexing="ij"), -1).reshape(-1, 3)
    for i in range(0, len(near), 400):
        cells = (near[i:i + 400, None] * block + local[None]).reshape(-1, 3)
        grid[cells[:, 0], cells[:, 1], cells[:, 2]] = f(lo + cells * step)
    if not (grid.min() < 0 < grid.max()):
        return None
    v, t, _, _ = measure.marching_cubes(grid, 0.0, spacing=(step,) * 3)
    return v + lo, t


def slope(f, p, e=0.0012):
    g = np.stack([f(p + V(*(e if i == j else 0 for j in range(3)))) - f(p - V(*(e if i == j else 0 for j in range(3)))) for i in range(3)], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def mesh(shapes, lo, hi, budget, steps, around=None):
    """{name: shape} to one mesh: (positions, normals, uv, light, triangles)."""
    whole = list(shapes.values()) + (around or [])
    everything = lambda p: np.min([f(p) for f in whole], 0)
    P, N, U, L, T = [], [], [], [], []
    count = 0
    for name, f in shapes.items():
        got = solid(f, lo, hi, steps.get(name, steps[""]))
        if got is None:
            raise SystemExit("nothing made of " + name)
        v, t = got
        want = budget[name]
        if len(t) > want:
            v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=want, agg=3)
        v = v.astype(float)
        # Back on to the true surface.
        for _ in range(2):
            v = v - slope(f, v) * np.clip(f(v), -0.004, 0.004)[:, None]
        # Leave out what's buried inside the other parts.
        others = [g for k, g in shapes.items() if k != name]
        if others:
            deep = np.min([g(v) for g in others], 0) < -0.005
            t = t[~deep[t].all(1)]
        used, t = np.unique(t, return_inverse=True)
        v, t = v[used], t.reshape(-1, 3)
        n = slope(f, v)
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        wrong = (np.cross(b - a, c - a) * n[t].mean(1)).sum(1) < 0
        t[wrong] = t[wrong][:, ::-1]
        light = np.ones(len(v))
        for h, k in ((0.012, 0.30), (0.035, 0.32), (0.08, 0.30), (0.16, 0.22)):
            light -= k * np.clip(1 - everything(v + n * h) / h, 0, 1)
        P.append(v); N.append(n); T.append(t + count)
        U.append(np.tile([(PARTS.index(name) + 0.5) / 16.0, 0.0], (len(v), 1)))
        L.append(np.clip(light, 0.12, 1))
        count += len(v)
    return np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(L), np.concatenate(T)


# --- The people -----------------------------------------------------------------------

PEOPLE = {
    "Driver1": dict(cap=True, sleeves="short"),
    "Driver2": dict(build=1.13, belly=0.05, beard=True, hair="short", sleeves="short", shoulders=1.04),
    "Driver3": dict(build=0.90, shoulders=0.88, hips=1.04, bust=0.008, hair="tail", sleeves="long", hood=True),
    "Driver4": dict(build=0.97, hair="thin", glasses=True, sleeves="long"),
    "Marshal1": dict(pose="hips", vest=True, cap=True, sleeves="short"),
    "Marshal2": dict(pose="stand", vest=True, hair="short", sleeves="long", build=1.06, belly=0.025, beard=True),
    "Marshal3": dict(pose="ready", vest=True, hair="short", sleeves="short", build=0.96),
}
BODY = {"trousers": 1500, "top": 2000, "skin": 1500, "shoes": 420, "vest": 1500, "band": 1500, "kit": 420, "wheel": 160}
HEAD = {"skin": 1700, "hair": 800, "eyes": 120, "lips": 100, "cap": 1100, "kit": 360}


def main(out):
    buffers, views, accessors, meshes, nodes = [], [], [], [], []

    def add(data, kind, target, lo_hi=False):
        raw = data.tobytes()
        offset = sum(len(b) for b in buffers)
        buffers.append(raw + b"\0" * (-len(raw) % 4))
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw), "target": target})
        a = {"bufferView": len(views) - 1, "componentType": {np.dtype("f4"): 5126, np.dtype("u4"): 5125, np.dtype("u1"): 5121}[data.dtype],
             "count": len(data), "type": kind}
        if data.dtype == np.dtype("u1"):
            a["normalized"] = True
        if kind == "SCALAR":
            a["count"] = data.size
        if lo_hi:
            a["min"], a["max"] = data.min(0).tolist(), data.max(0).tolist()
        accessors.append(a)
        return len(accessors) - 1

    def put(name, m):
        v, n, uv, light, t = m
        rgba = np.repeat((light[:, None] * 255).round().astype("u1"), 4, 1)
        rgba[:, 3] = 255
        prim = {"attributes": {"POSITION": add(v.astype("f4"), "VEC3", 34962, True), "NORMAL": add(n.astype("f4"), "VEC3", 34962),
                               "TEXCOORD_0": add(uv.astype("f4"), "VEC2", 34962), "COLOR_0": add(rgba, "VEC4", 34962)},
                "indices": add(t.astype("u4").reshape(-1), "SCALAR", 34963), "material": 0}
        meshes.append({"name": name, "primitives": [prim]})
        return len(meshes) - 1

    roots = []
    for name, how in PEOPLE.items():
        parts, head, o = person(**how)
        body = mesh(parts, (-0.55, -0.01, -0.5), (0.75, 1.62, 0.5), BODY, {"": 0.0062, "skin": 0.0040, "kit": 0.0034, "wheel": 0.0026, "band": 0.0040})
        top = mesh(head, (-0.22, -0.10, -0.14), (0.22, 0.26, 0.14), HEAD, {"": 0.0030, "kit": 0.0012, "eyes": 0.0014, "lips": 0.0014, "hair": 0.0026, "cap": 0.0018})
        nodes.append({"name": name + "Head", "mesh": put(name + "Head", top), "translation": o.tolist()})
        nodes.append({"name": name, "mesh": put(name, body), "children": [len(nodes) - 1]})
        roots.append(len(nodes) - 1)
        print("%-9s %5d + %5d triangles, %.2f m tall" % (name, len(body[4]), len(top[4]), o[1] + top[0][:, 1].max()), flush=True)
    data = b"".join(buffers)
    doc = {"asset": {"version": "2.0", "generator": "tools/make_people.py"}, "scene": 0, "scenes": [{"nodes": roots}], "nodes": nodes, "meshes": meshes,
           "materials": [{"name": "Person", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.8}}],
           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(data)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(data)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        f.write(struct.pack("<II", len(data), 0x004E4942) + data)


if __name__ == "__main__":
    main(sys.argv[1])
