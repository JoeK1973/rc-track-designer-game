"""Parts for building an outdoor track's scenery (tracks/<name>/<name>.glb) from its traced shape.

In the track's frame: x east, z south, y up. The textures and parked cars come from tracks we
already have. Add a track's own MATERIALS, call these, then write(). Same seed, same scenery.
Needs numpy, shapely and mapbox_earcut.
"""
import json, os, struct
import numpy as np
import mapbox_earcut as earcut
from shapely.geometry import LineString

TRACKS = os.path.join(os.path.dirname(__file__), "..", "..", "tracks")
rng = np.random.default_rng(20261230)

# --- Materials: colour, texture, m a tile, and the rest of the glTF material.
S, C = "stalbans/stalbans_", "cotswold/cotswold_"
MATERIALS = {
    "Asphalt": dict(c=(.50, .49, .50), t=S + "asphalt.png", n=S + "asphalt_normal.png", m=1.5, r=.95),
    "Grass": dict(c=(.66, .76, .36), t=S + "grass_albedo.png", n=S + "grass_normal.png", m=2.6, r=.95),
    "Meadow": dict(c=(.60, .74, .34), t=S + "grass_albedo.png", m=8.0, r=1.0),
    "Rough grass": dict(c=(.74, .74, .36), t=S + "grass_albedo.png", m=3.4, r=1.0),
    "Road": dict(c=(.46, .455, .45), t=S + "pale_tarmac.png", m=3.0, r=.92),
    "Gravel": dict(c=(.66, .60, .50), t=S + "pale_tarmac.png", m=2.0, r=1.0),
    "White line": dict(c=(.82, .82, .79), t=S + "painted_tarmac.png", m=1.2, r=.85),
    "Old timber": dict(c=(.62, .55, .46), t=S + "planks.png", m=.6, r=.9),
    "Bark": dict(c=(.72, .66, .60), t=S + "bark.png", m=.8, r=.95),
    "Wood inside": dict(c=(.42, .50, .34), t=S + "foliage_mass.png", m=3.0, r=1.0),
    "Leaves oak": dict(c=(1.0, 1.0, .86), t=C + "leaves_broadleaf.png", leaf=True),
    "Leaves light": dict(c=(.80, .84, .66), t=S + "leaves_bright.png", leaf=True),
    "Leaves dark": dict(c=(.72, .78, .62), t=C + "leaves_broadleaf.png", leaf=True),
    "Leaves bamboo": dict(c=(.60, .74, .44), t=S + "leaves_bright.png", leaf=True),
    "Wall": dict(c=(.84, .81, .75), t=S + "wall_paint.png", m=2.0, r=.9),
    "Roof": dict(c=(.30, .31, .34), t=S + "roof_sheets.png", m=2.0, r=.8),
    "Window": dict(c=(.10, .12, .15), r=.2),
}
parts = {}  # node -> material -> [positions, normals, uvs, triangles]


def add(node, mat, p, n, uv, tri):
    g = parts.setdefault(node, {}).setdefault(mat, [[], [], [], [], 0])
    g[0].append(np.asarray(p, float)); g[1].append(np.asarray(n, float)); g[2].append(np.asarray(uv, float))
    g[3].append(np.asarray(tri, int).reshape(-1, 3) + g[4]); g[4] += len(p)


def flat(node, mat, shape, y=0.0):
    """A shapely shape lying on the ground."""
    m = MATERIALS[mat].get("m", 1.0)
    for g in getattr(shape, "geoms", [shape]):
        if g.geom_type != "Polygon" or g.area < 1e-5:
            continue
        rings = [np.array(r.coords)[:-1] for r in [g.exterior] + list(g.interiors)]
        v = np.vstack(rings)
        t = earcut.triangulate_float64(v, np.cumsum([len(r) for r in rings]).astype(np.uint32)).reshape(-1, 3).astype(int)
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        t[area > 0] = t[area > 0][:, ::-1]  # (facing up)
        add(node, mat, np.c_[v[:, 0], np.full(len(v), y), v[:, 1]], np.tile([0, 1.0, 0], (len(v), 1)), v / m, t)


def face(node, mat, q, uv=None):
    """Four corners, anticlockwise from the front."""
    q = np.asarray(q, float)
    n = np.cross(q[1] - q[0], q[3] - q[0]); n /= max(np.linalg.norm(n), 1e-9)
    if uv is None:
        m = MATERIALS[mat].get("m", 1.0)
        w, h = np.linalg.norm(q[1] - q[0]) / m, np.linalg.norm(q[3] - q[0]) / m
        uv = [(0, h), (w, h), (w, 0), (0, 0)]
    add(node, mat, q, np.tile(n, (4, 1)), uv, [(0, 1, 2), (0, 2, 3)])


def block(node, mat, x, z, y0, wide, deep, high, turn=0.0, bottom=False):
    """A box: wide along x, deep along z, turned about its middle."""
    c, s = np.cos(turn), np.sin(turn)
    P = lambda a, y, b: (x + a * c - b * s, y, z + a * s + b * c)
    w, d, y1 = wide / 2, deep / 2, y0 + high
    face(node, mat, [P(-w, y1, d), P(w, y1, d), P(w, y1, -d), P(-w, y1, -d)])
    face(node, mat, [P(-w, y0, d), P(w, y0, d), P(w, y1, d), P(-w, y1, d)])
    face(node, mat, [P(w, y0, -d), P(-w, y0, -d), P(-w, y1, -d), P(w, y1, -d)])
    face(node, mat, [P(w, y0, d), P(w, y0, -d), P(w, y1, -d), P(w, y1, d)])
    face(node, mat, [P(-w, y0, -d), P(-w, y0, d), P(-w, y1, d), P(-w, y1, -d)])
    if bottom:
        face(node, mat, [P(-w, y0, -d), P(w, y0, -d), P(w, y0, d), P(-w, y0, d)])


# --- Trees

def limb(node, a, b, ra, rb, sides=6, mat="Bark"):
    d = b - a; d /= np.linalg.norm(d)
    u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
    an = np.linspace(0, 2 * np.pi, sides + 1); ring = np.cos(an)[:, None] * u + np.sin(an)[:, None] * w
    long = np.linalg.norm(b - a)
    tri = [t for i in range(sides) for t in ((i, sides + 1 + i, i + 1), (i + 1, sides + 1 + i, sides + 2 + i))]
    v = np.vstack([a + ring * ra, b + ring * rb]); t = np.array(tri)
    if np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]]) @ ring[0] < 0:
        t = t[:, ::-1]
    add(node, mat, v, np.vstack([ring, ring]), np.vstack([np.c_[an / 6.28, np.zeros(sides + 1)], np.c_[an / 6.28, np.full(sides + 1, long / .8)]]), t)


def leaf(node, mat, at_, out, size):
    """A card of leaves, shaded as if it were part of a round crown."""
    out = out / max(np.linalg.norm(out), 1e-6)
    f = out + rng.normal(0, .55, 3); f /= np.linalg.norm(f)
    u = np.cross(f, rng.normal(0, 1, 3)); u /= np.linalg.norm(u); w = np.cross(f, u)
    q = np.array([at_ - u * size - w * size, at_ + u * size - w * size, at_ + u * size + w * size, at_ - u * size + w * size]) 
    n = out * .8 + np.array([0, .5, 0]); n /= np.linalg.norm(n)
    add(node, mat, q, np.tile(n, (4, 1)), [(0, 1), (1, 1), (1, 0), (0, 0)], [(0, 1, 2), (0, 2, 3)])


def tree(x, z, high, wide, mat="Leaves oak", cards=260, size=.85, trunk=.24, bare=.28):
    """A broad tree: a trunk, limbs going up and out, and leaves round their ends."""
    base = np.array([x, -.1, z]); fork = np.array([x + rng.normal(0, .15), high * bare, z + rng.normal(0, .15)])
    limb("Tree_trunks", base, fork, trunk * 1.25, trunk * .85, 8)
    ends = []
    for i in range(7):
        a = i / 7 * 2 * np.pi + rng.normal(0, .25); r = wide * rng.uniform(.38, .62)
        mid = fork + np.array([np.cos(a) * r * .5, high * rng.uniform(.20, .32), np.sin(a) * r * .5])
        end = np.array([x + np.cos(a) * r, high * rng.uniform(.62, .84), z + np.sin(a) * r])
        limb("Tree_trunks", fork, mid, trunk * .55, trunk * .32); limb("Tree_trunks", mid, end, trunk * .32, trunk * .10, 5)
        ends += [mid, end]
        for _ in range(2):
            e = mid + (end - mid) * rng.uniform(.2, .7) + rng.normal(0, 1, 3) * wide * .16; e[1] = max(e[1], high * .42)
            limb("Tree_trunks", mid + (end - mid) * .3, e, trunk * .16, trunk * .05, 4); ends.append(e)
    middle = np.array([x, high * .60, z])
    for _ in range(cards):
        d = rng.normal(0, 1, 3); d /= np.linalg.norm(d)
        r = rng.uniform(.55, 1.0) ** .5
        p = middle + d * r * np.array([wide * .5, high * .40, wide * .5]) * (1 + .16 * np.sin(5 * np.arctan2(d[2], d[0]) + x))
        if p[1] < high * .30:
            p[1] = high * .30 + rng.uniform(0, high * .1)
        leaf("Tree_foliage", mat, p, p - middle, size * rng.uniform(.75, 1.25))


def clump(x, z, high, wide, mat, cards, size):
    """A tree in the wood, or a stand of bamboo: only its leaves show."""
    for _ in range(cards):
        a, t = rng.uniform(0, 2 * np.pi), rng.uniform(0, 1) ** .8
        r = wide * .5 * np.sqrt(max(.08, 1 - t ** 3)) * rng.uniform(.75, 1.05)
        p = np.array([x + np.cos(a) * r, .3 + t * high, z + np.sin(a) * r])
        leaf("Tree_foliage", mat, p, np.array([np.cos(a), .2 + t, np.sin(a)]), size * rng.uniform(.8, 1.3))


# --- What's borrowed: St Albans' parked cars ----------------------------------------------

def read_glb(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        size = np.dtype(t).itemsize * k; step = v.get("byteStride", size); at_ = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = np.frombuffer(data, np.uint8, (a["count"] - 1) * step + size, at_)
        return np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1)).copy().view(t).reshape(a["count"], k)
    return j, acc


def cars():
    """[each car's pieces: (material, positions, normals, triangles)], standing at 0, 0 and pointing along x."""
    j, acc = read_glb(os.path.join(TRACKS, "stalbans", "stalbans.glb"))
    got = []
    for node in j["nodes"]:
        if not node["name"].startswith("Parked_cars"):
            continue
        for p in j["meshes"][node["mesh"]]["primitives"]:
            m = j["materials"][p["material"]]; got.append((m, acc(p["attributes"]["POSITION"]).astype(float), acc(p["attributes"]["NORMAL"]).astype(float), acc(p["indices"]).reshape(-1, 3).astype(int)))
    # The wheels are one car after another, 296 points each. Everything else goes to the car it's in.
    tyres = next(v for m, v, n, t in got if m["name"] == "Tyre")[:, [0, 2]].reshape(-1, 4, 74, 2).mean(2)
    frames = []
    for w in tyres:
        mid = w.mean(0); way = np.linalg.svd(w - mid)[2][0]; frames.append((mid, way, np.array([-way[1], way[0]])))
    out = [[] for _ in frames]
    for m, v, n, t in got:
        c = v[t].mean(1)[:, [0, 2]]
        far = np.array([np.maximum(np.abs((c - mid) @ way) / 2.5, np.abs((c - mid) @ side)) for mid, way, side in frames])
        for i, (mid, way, side) in enumerate(frames):
            keep = far.argmin(0) == i
            if keep.any():
                ids, tt = np.unique(t[keep], return_inverse=True)
                p, q = v[ids], n[ids]; r = p[:, [0, 2]] - mid
                out[i].append((m, np.c_[r @ way, p[:, 1], r @ side], np.c_[q[:, [0, 2]] @ way, q[:, 1], q[:, [0, 2]] @ side], tt.reshape(-1, 3)))
    level = lambda car: min(p[1][:, 1].min() for p in car if p[0]["name"] == "Tyre")
    return [[(m, v - [0, level(car), 0], n, t) for m, v, n, t in car] for car in out]


BORROWED = {}


def park(car, x, z, turn):
    c, s = np.cos(turn), np.sin(turn)
    for m, v, n, t in car:
        name = m["name"]; BORROWED[name] = m
        R = lambda q: np.c_[q[:, 0] * c - q[:, 2] * s, q[:, 1], q[:, 0] * s + q[:, 2] * c]
        node = "Parked_cars_wheels" if name in ("Tyre", "Wheel trim") else "Parked_cars"
        add(node, name, R(v) + [x, 0, z], R(n), np.zeros((len(v), 2)), t)


# --- Writing it -----------------------------------------------------------------------

def write(path):
    blob = bytearray(); views, accs, images, textures, mats, meshes, nodes = [], [], [], [], [], [], []
    def view(data, target=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **({"target": target} if target else {})}); blob.extend(data); return len(views) - 1
    def acc(a, kind, target):
        a = np.ascontiguousarray(a); t = {"f": 5126, "u": 5125}[a.dtype.kind]
        accs.append({"bufferView": view(a.tobytes(), target), "componentType": t, "count": len(a), "type": kind, **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if kind == "VEC3" else {})}); return len(accs) - 1
    tex = {}
    def texture(f):
        if f not in tex:
            images.append({"name": os.path.basename(f)[:-4].split("_", 1)[1], "mimeType": "image/png", "bufferView": view(open(os.path.join(TRACKS, f), "rb").read())}); textures.append({"source": len(images) - 1, "sampler": 0}); tex[f] = len(textures) - 1
        return {"index": tex[f]}
    ids = {}
    def material(name):
        if name not in ids:
            if name in BORROWED:
                m = {k: v for k, v in BORROWED[name].items() if k != "extensions"}
            else:
                d = MATERIALS[name]
                m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*d["c"], 1], "metallicFactor": 0, "roughnessFactor": d.get("r", 1.0)}}
                if "t" in d: m["pbrMetallicRoughness"]["baseColorTexture"] = texture(d["t"])
                if "n" in d: m["normalTexture"] = texture(d["n"])
                if d.get("leaf"): m.update({"alphaMode": "MASK", "alphaCutoff": .5, "doubleSided": True})
            mats.append(m); ids[name] = len(mats) - 1
        return ids[name]
    total = 0
    for node in sorted(parts):
        prims = []
        for mat in parts[node]:
            p, n, uv, t, _ = parts[node][mat]; t = np.vstack(t); total += len(t)
            prims.append({"attributes": {"POSITION": acc(np.vstack(p).astype("<f4"), "VEC3", 34962), "NORMAL": acc(np.vstack(n).astype("<f4"), "VEC3", 34962), "TEXCOORD_0": acc(np.vstack(uv).astype("<f4"), "VEC2", 34962)},
                          "indices": acc(t.astype("<u4").reshape(-1), "SCALAR", 34963), "material": material(mat)})
        meshes.append({"name": node, "primitives": prims}); nodes.append({"name": node, "mesh": len(meshes) - 1})
    while len(blob) % 4: blob.append(0)
    j = {"asset": {"version": "2.0", "generator": "tools/outdoor_kit"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": mats, "textures": textures, "images": images,
         "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(j, separators=(",", ":")).encode(); text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("%d triangles, %.1f MB, %s" % (total, os.path.getsize(path) / 1e6, ", ".join(sorted(parts))))
