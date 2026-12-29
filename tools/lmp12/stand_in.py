"""The LMP12's stand-in body: a simple closed prototype shape of our own, the right size,
on foam-tyred wheels, until a proper shell and chassis are made (as tools/f1/ does).

    python tools/lmp12/stand_in.py      (needs numpy and Pillow; run from the project)

Writes assets/models/lmp12_car.glb and assets/textures/livery/lmp12_<colour>.jpg.
Metres, nose along +x, y up, +z right; the origin is the ground under the centre of mass.
The WheelFR/FL/RR/RL nodes must match CarSetup.derive().lmp12.
"""
import json, struct
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
FRONT, REAR = 0.110, -0.090            # axles
WHEEL = 0.02075                         # the back ones' radius (41.5 mm)
WHEEL_F = 0.02025                       # and the front ones' (40.5 mm)
# The body, to the BRCA's (and EFRA's) 1:12 limits and the size real shells are: 325 mm long, 65 mm ahead of
# the front axle and 60 behind the back one, 172 wide (176 at most, vents and all), 55 high at the roof, 65 at the
# spoiler and 69 at the side dams, with at least 46 and 50 mm over the wheels.
NOSE, TAIL, HALF = 0.175, -0.150, 0.0860
WIDE_F, WIDE_R = 0.026, 0.039           # tyres
OUT = 0.0848                            # their outer faces, inside the shell


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(v, mid, half):
    return np.clip(1 - ((v - mid) / half) ** 2, 0, 1) ** 1.5


def top(x, z):
    """How high the body is."""
    az = np.abs(z)
    # A low nose between tall front arches, a deck that climbs gently to the tail and dips
    # between the back arches, and one spine from the cockpit all the way back.
    deck = 0.0285 - 0.0150 * smooth(0.080, NOSE, x) + 0.0165 * smooth(0.03, -0.10, x)
    front = 0.0250 * bump(x, 0.104, 0.074) * smooth(0.030, 0.056, az)
    pods = 0.0085 * smooth(0.060, 0.020, x) * smooth(-0.06, 0.0, x) * smooth(0.034, 0.056, az)
    rear = 0.0095 * bump(x, REAR, 0.066) * smooth(0.030, 0.058, az)
    lip = 0.0120 * smooth(-0.118, TAIL, x) ** 1.5
    channel = 0.0045 * bump(x, 0.045, 0.060) * bump(az, 0.037, 0.016)
    deck = deck + front + pods + rear + lip - channel
    # The cockpit: a narrow teardrop, well forward.
    wide = 0.0305 - 0.0165 * smooth(0.010, -0.085, x)
    cab = 0.0560 - 0.0060 * (az / 0.03) ** 2 - 0.0045 * smooth(0.0, -0.10, x)
    up = smooth(0.092, 0.046, x) * smooth(-0.142, -0.050, x) * smooth(wide, wide * 0.52, az)
    return deck + np.maximum(0, cab - deck) * up


def half_width(x):
    return HALF - 0.020 * smooth(0.122, NOSE, x) ** 2 - 0.0065 * bump(x, 0.008, 0.062)


def glass(V):
    """Above 0 where the cockpit's windows are: one wrapped round the front, and a pillar behind."""
    x, y, z = V.T
    az = np.abs(z)
    screen = np.minimum.reduce([x - 0.047 - 0.25 * az, 0.0815 - 0.35 * az - x, 0.0235 - az])
    sides = np.minimum.reduce([0.0415 + 0.25 * (az - 0.02) - x, x - 0.004, (y - 0.0405) * 1.2, 0.0525 - y, az - 0.012])
    return np.maximum(screen, sides)


def patch(m, mat, over, x, z, lift=0.0007, skew=0.0, side=1, n=9):
    """Something lying on the body: x and z from and to; skew leans it back as it goes out."""
    a, b = np.meshgrid(np.linspace(*x, n), np.linspace(*z, n), indexing="ij")
    a = a - skew * (b - z[0])
    v = np.stack([a, over(a, b) + lift, side * b], -1).reshape(-1, 3)
    m.add(mat, v, grid(n, n, side == -1), paint_uv(v))


def panel(m, mat, wide, x, y, side, lean=0.0, n=9):
    """The same on its side: x and y from and to; lean slants it."""
    a, b = np.meshgrid(np.linspace(*x, n), np.linspace(*y, n), indexing="ij")
    a = a + lean * (b - y[0])
    v = np.stack([a, b, side * (wide(a) + 0.0019)], -1).reshape(-1, 3)
    m.add(mat, v, grid(n, n, side == 1), paint_uv(v))


def clip(V, F, g):
    """Cuts triangles along g = 0: the mesh's points with the new ones, and the faces where g > 0 and where it isn't."""
    V = list(map(tuple, V)); g = list(g); cut = {}
    def between(a, b):
        k = (min(a, b), max(a, b))
        if k not in cut:
            t = g[a] / (g[a] - g[b])
            V.append(tuple(np.array(V[a]) + t * (np.array(V[b]) - np.array(V[a])))); g.append(0.0)
            cut[k] = len(V) - 1
        return cut[k]
    yes, no = [], []
    for f in F:
        up = [g[i] > 0 for i in f]
        if all(up): yes.append(f); continue
        if not any(up): no.append(f); continue
        k = up.index(True) if sum(up) == 1 else up.index(False)
        a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
        p, q = between(a, b), between(a, c)
        one, two = (yes, no) if up[k] else (no, yes)
        one.append([a, p, q]); two += [[p, b, c], [p, c, q]]
    return np.array(V), np.array(yes).reshape(-1, 3), np.array(no).reshape(-1, 3)


def add_top(m, V, F, g, uv):
    """The upper surface, painted but for its windows (smoothed as one, or the cut would show as a crease)."""
    P, windows, painted = clip(V, F, g)
    whole = np.concatenate([painted, windows]); n = np.zeros_like(P)
    face = np.cross(P[whole[:, 1]] - P[whole[:, 0]], P[whole[:, 2]] - P[whole[:, 0]])
    for k in range(3):
        np.add.at(n, whole[:, k], face)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    for mat, faces in (("LmpLivery", painted), ("Glass", windows)):
        m.parts.setdefault(mat, []).append((P.astype(np.float32), n.astype(np.float32), uv(P).astype(np.float32), faces))


def skirt(x):
    """The bottom edge of the sides: 5 mm up, and over the wheels."""
    y = np.full_like(x, 0.005)
    for at in (FRONT, REAR):
        r = WHEEL + 0.0035
        y = np.maximum(y, np.where(np.abs(x - at) < r, WHEEL + np.sqrt(np.maximum(0, r * r - (x - at) ** 2)), 0.005))
    return y


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, mat, v, f, uv=None, crease=False):
        v = np.asarray(v, np.float32); f = np.asarray(f, np.int64)
        uv = np.zeros((len(v), 2), np.float32) if uv is None else np.asarray(uv, np.float32)
        if crease:
            v, uv, f = v[f].reshape(-1, 3), uv[f].reshape(-1, 2), np.arange(f.size).reshape(-1, 3)
        n = np.zeros_like(v)
        c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        for k in range(3):
            np.add.at(n, f[:, k], c)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.parts.setdefault(mat, []).append((v, n.astype(np.float32), uv, f))

    def box(self, mat, lo, hi):
        lo, hi = np.array(lo), np.array(hi)
        v = [[(lo, hi)[i][0], (lo, hi)[j][1], (lo, hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)]
        f = [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]
        v = np.array(v)
        self.add(mat, v, f, paint_uv(v), True)


def paint_uv(v):
    """The livery is laid on from above: u along the car from its tail, v across it."""
    v = np.asarray(v)
    return np.stack([(v[:, 0] - TAIL) / (NOSE - TAIL), 0.5 + v[:, 2] / 0.19], 1)


def grid(nx, nz, flip=False):
    i, j = np.meshgrid(np.arange(nx - 1), np.arange(nz - 1), indexing="ij")
    a = (i * nz + j).ravel(); b = a + 1; c = a + nz; d = c + 1
    f = np.concatenate([np.stack([a, b, d], 1), np.stack([a, d, c], 1)])
    return f[:, ::-1] if flip else f


def body():
    m = Mesh()
    x = np.linspace(TAIL, NOSE, 112)
    s = np.linspace(-1, 1, 69)
    X = np.repeat(x[:, None], len(s), 1); Z = half_width(x)[:, None] * s[None]
    Y = top(X, Z)
    # (rounded off towards the edges, less where the side dams stand)
    Y -= (0.0075 - 0.0045 * smooth(-0.02, -0.06, x))[:, None] * np.clip((np.abs(s)[None] - 0.84) / 0.16, 0, 1) ** 2
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = grid(len(x), len(s))
    add_top(m, V, F, glass(V), paint_uv)
    under = V.copy(); under[:, 1] -= 0.001
    m.add("Underside", under, F[:, ::-1])
    # Sides (cut out over the wheels), nose and tail.
    fine = np.linspace(TAIL, NOSE, 300)
    low = np.maximum(skirt(fine), 0.005 + 0.012 * smooth(-0.118, TAIL, fine))
    h = half_width(fine)
    for side in (0, -1):
        crest = np.interp(fine, x, Y[:, side])
        out = -h if side == 0 else h
        W = np.stack([np.stack([fine, crest, out], 1), np.stack([fine, np.minimum(low, crest - 0.0005), out], 1)], 1).reshape(-1, 3)
        m.add("LmpLivery", W, grid(len(fine), 2, side == 0), paint_uv(W))
        # The side dams, along the back 105 mm.
        b = np.linspace(TAIL, TAIL + 0.105, 40)
        foot = np.interp(b, x, Y[:, side]) - 0.001
        head = np.maximum(foot + 0.0003, 0.069 - (0.069 - np.interp(b[-1], x, Y[:, side])) * smooth(TAIL + 0.012, b[-1], b))
        for inside in (0, 1):
            z = (np.interp(b, fine, h) - 0.0009 * inside) * (-1 if side == 0 else 1)
            W = np.stack([np.stack([b, head, z], 1), np.stack([b, foot, z], 1)], 1).reshape(-1, 3)
            m.add("LmpLivery", W, grid(len(b), 2, (side == 0) != bool(inside)), paint_uv(W))
    for end in (0, -1):
        edge = np.stack([X[end], Y[end], Z[end]], 1)
        a = edge.copy(); a[:, 1] = np.maximum(0.040, 0) if end == 0 else edge[:, 1] * 0.55
        b = edge.copy(); b[:, 1] = 0.017 if end == 0 else 0.0050
        for mat, W in (("LmpLivery", np.stack([edge, a], 1).reshape(-1, 3)), ("Underside", np.stack([a, b], 1).reshape(-1, 3))):
            f = grid(len(s), 2)
            way = np.cross(W[f[:, 1]] - W[f[:, 0]], W[f[:, 2]] - W[f[:, 0]])[:, 0].sum()
            m.add(mat, W, f if (way > 0) == (end == -1) else f[:, ::-1], paint_uv(W))  # (facing out)
    m.box("Underside", (NOSE - 0.040, 0.0042, -0.064), (NOSE + 0.002, 0.0054, 0.064))
    # Lights, the vents over and behind the front wheels, and a fin down the spine.
    for side in (-1, 1):
        patch(m, "Lamp", top, (0.140, 0.157), (0.049, 0.060), skew=0.5, side=side)
        for k in range(4):
            patch(m, "Underside", top, (0.0905 + 0.0065 * k, 0.0940 + 0.0065 * k), (0.056, 0.074), side=side)
        panel(m, "Underside", half_width, (0.054, 0.066), (0.013, 0.027), side, 0.3)
        patch(m, "Underside", top, (-0.044, -0.026), (0.050, 0.066), skew=0.4, side=side)
        m.box("Tail", (TAIL - 0.0012, 0.0425, side * 0.066 - 0.012), (TAIL + 0.001, 0.0460, side * 0.066 + 0.012))
    fin = np.linspace(-0.138, -0.040, 24)
    foot = top(fin, np.zeros_like(fin)) - 0.001
    head = np.minimum(foot + 0.001 + 0.016 * smooth(-0.040, -0.110, fin), 0.0630)
    for side in (-1, 1):
        W = np.stack([np.stack([fin, head, np.full_like(fin, side * 0.0005)], 1), np.stack([fin, foot, np.full_like(fin, side * 0.0005)], 1)], 1).reshape(-1, 3)
        m.add("LmpLivery", W, grid(len(fin), 2, side == -1), paint_uv(W))
    return m


def floor():
    """Under the shell when it's lifted off: a flat carbon plate, a cell, a motor and an axle."""
    m = Mesh()
    m.box("Underside", (-0.055, 0.0036, -0.040), (0.125, 0.0061, 0.040))
    m.box("Underside", (-0.118, 0.0040, -0.036), (-0.050, 0.0064, 0.036))
    m.box("Cell", (-0.030, 0.0062, -0.024), (0.064, 0.0250, 0.024))
    m.box("Motor", (-0.076, 0.0075, -0.026), (-0.042, 0.0400, 0.022))
    m.box("Motor", (REAR - 0.003, WHEEL - 0.003, -0.054), (REAR + 0.003, WHEEL + 0.003, 0.054))
    m.box("Motor", (FRONT - 0.004, WHEEL - 0.003, -0.062), (FRONT + 0.004, WHEEL + 0.003, 0.062))
    return m


def wheel(wide, WHEEL=None):
    """A foam tyre on a dish; its outer face is at +wide/2."""
    WHEEL = WHEEL or globals()["WHEEL"]
    m = Mesh()
    n = 40
    a = np.linspace(0, 2 * np.pi, n + 1)
    def turn(mat, prof):
        prof = np.array(prof)
        V = np.stack([np.outer(prof[:, 0], np.cos(a)), np.outer(prof[:, 0], np.sin(a)), np.repeat(prof[:, 1:2], n + 1, 1)], -1).reshape(-1, 3)
        m.add(mat, V, grid(len(prof), n + 1))
    h = wide / 2
    for p in ([[0.0145, -h], [WHEEL - 0.001, -h]], [[WHEEL - 0.001, -h], [WHEEL, -h + 0.001], [WHEEL, h - 0.001], [WHEEL - 0.001, h]], [[WHEEL - 0.001, h], [0.0145, h]]):
        turn("Foam", p)
    turn("Rim", [[0.0145, h - 0.0002], [0.0135, h + 0.0004], [0.006, h - 0.003], [0.0002, h - 0.002]])
    turn("Rim", [[0.0002, -h + 0.002], [0.0145, -h + 0.0005]])
    for k in range(5):
        c, s = np.cos(k * 2 * np.pi / 5), np.sin(k * 2 * np.pi / 5)
        q = np.array([[0.0055, -0.0012], [0.0125, -0.0018], [0.0125, 0.0018], [0.0055, 0.0012]]) @ np.array([[c, s], [-s, c]])
        V = np.column_stack([q, [h - 0.0022, h + 0.0006, h + 0.0006, h - 0.0022]])
        m.add("Dark", V, [[0, 1, 2], [0, 2, 3]])
    return m


MATERIALS = {"LmpLivery": ([1, 1, 1], 0, 0.3), "Underside": ([0.014, 0.014, 0.0155], 0, 0.62), "Glass": ([0.02, 0.025, 0.03], 0.1, 0.12),
             "Foam": ([0.028, 0.028, 0.03], 0, 0.96), "Rim": ([0.75, 0.76, 0.78], 0.1, 0.45), "Dark": ([0.03, 0.03, 0.033], 0, 0.7),
             "Lamp": ([0.85, 0.88, 0.92], 0.1, 0.15), "Tail": ([0.5, 0.01, 0.01], 0, 0.3), "Cell": ([0.10, 0.11, 0.13], 0, 0.5), "Motor": ([0.35, 0.36, 0.38], 0.6, 0.4)}


def save(path, meshes, points):
    blob, views, access = b"", [], []
    names = list(MATERIALS)
    def put(a, kind, target):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob += a.tobytes()
        e = {"bufferView": len(views) - 1, "componentType": 5125 if a.dtype == np.uint32 else 5126, "count": a.shape[0], "type": kind}
        if kind == "VEC3":
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        access.append(e)
        return len(access) - 1
    out, nodes = [], []
    for name, m in meshes.items():
        prims = []
        for mat, parts in m.parts.items():
            base = np.cumsum([0] + [len(p[0]) for p in parts])
            v, n, uv = (np.concatenate([p[i] for p in parts]).astype(np.float32) for i in range(3))
            f = np.concatenate([p[3] + b for p, b in zip(parts, base)])
            used, back = np.unique(f, return_inverse=True)
            prims.append({"attributes": {"POSITION": put(v[used], "VEC3", 34962), "NORMAL": put(n[used], "VEC3", 34962), "TEXCOORD_0": put(uv[used], "VEC2", 34962)},
                          "indices": put(back.reshape(-1).astype(np.uint32), "SCALAR", 34963), "material": names.index(mat)})
        out.append({"name": name, "primitives": prims})
        nodes.append({"name": name, "mesh": len(out) - 1})
    nodes += [{"name": k, "translation": list(v)} for k, v in points.items()]
    doc = {"asset": {"version": "2.0", "generator": "tools/lmp12/stand_in.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": out,
           "materials": [{"name": k, "pbrMetallicRoughness": {"baseColorFactor": c + [1], "metallicFactor": m, "roughnessFactor": r}} for k, (c, m, r) in MATERIALS.items()],
           "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob) + (-len(blob) % 4)}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    blob += b"\0" * (-len(blob) % 4)
    Path(path).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + blob)


def paint(name, base, stripe, dark, car="lmp12"):
    w, h = 1024, 512
    im = Image.new("RGB", (w * 2, h * 2), base)
    d = ImageDraw.Draw(im)
    W, H = w * 2, h * 2
    for s in (1, -1):
        at = lambda u, v: (u * W, (0.5 + s * v) * H)
        d.polygon([at(0, 0.30), at(0.45, 0.24), at(1.0, 0.10), at(1.0, 0.16), at(0.5, 0.33), at(0, 0.42)], fill=stripe)
        d.polygon([at(0, 0.45), at(0.55, 0.36), at(1.0, 0.20), at(1.0, 0.5), at(0, 0.5)], fill=dark)
    im.resize((w, h), Image.LANCZOS).save(ROOT / f"assets/textures/livery/{car}_{name}.jpg", quality=92)


if __name__ == "__main__":
    zf, zr = OUT - WIDE_F / 2, OUT - WIDE_R / 2
    save(ROOT / "assets/models/lmp12_car.glb", {"Body": body(), "Floor": floor(), "Wheel": wheel(WIDE_F, WHEEL_F), "WheelRear": wheel(WIDE_R)},
         {"WheelFR": (FRONT, WHEEL_F, zf), "WheelFL": (FRONT, WHEEL_F, -zf), "WheelRR": (REAR, WHEEL, zr), "WheelRL": (REAR, WHEEL, -zr)})
    for name, base, stripe, dark in (("blaze", "#1f56d1", "#f4f6f8", "#0c1f52"), ("venom", "#2bbd3e", "#f4f6f8", "#0c3216"), ("scarlet", "#d91f26", "#f4f6f8", "#4a090c"),
                                     ("sunburst", "#ffc412", "#141416", "#e0520c"), ("silver", "#b4bac1", "#d91f26", "#2a2d32")):
        paint(name, base, stripe, dark)
