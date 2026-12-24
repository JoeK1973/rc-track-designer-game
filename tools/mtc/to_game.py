"""Puts the finished MTC shell and chassis models into the game's own form.

    python tools/mtc/to_game.py <light shell.glb> <detailed shell.glb> <light chassis.glb> assets/models

Needs numpy. The models it reads face +z with half way between the axles at 0;
the game's face +x with the centre of mass at 0 (CarSetup.CARS.mtc). It makes:

- mtc_car.glb: `Body` (one mesh: MtcLivery, Underside, Glass), one `Wheel`, and
  the wheels' places WheelFR/FL/RR/RL.
- mtc_car_hi.glb: the same, detailed, with its flat floor a node of its own.
- mtc_chassis.glb: only turned round and moved.
"""
import json, os, struct, sys
import numpy as np

LIGHT, FULL, CHASSIS, OUT = sys.argv[1:5]
LENGTH, NOSE = .225, .11
SHIFT = -LENGTH*NOSE                       # half way between the axles, from the centre of mass
AXLE_Y, KING_F, KING_R = .0273, .0556, .0540  # hub height; the hubs' own middles, each side
TYPES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
KIND = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
PAINT, UNDER, GLASS = "MtcLivery", "Underside", "Glass"
WHICH = {"Paint": PAINT, "Inside of shell": UNDER, "Grille edge": UNDER, "Tinted windows": GLASS}
WHEEL = {"Tyre rubber": "Rubber", "Wheel white": "WheelWhite", "Axle metal": "Axle", "Inside of shell": "Rubber"}


def read(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20+n]), bytearray(b[28+n:])


def array(d, binary, i):
    a = d["accessors"][i]; v = d["bufferViews"][a["bufferView"]]; w = TYPES[a["type"]]
    assert not v.get("byteStride")
    return np.frombuffer(binary, KIND[a["componentType"]], a["count"]*w, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, w)


def turn(p, shift=0.):
    return np.c_[p[:, 2]+shift, p[:, 1], -p[:, 0]].astype(np.float32)


def write(path, d, binary):
    d["buffers"] = [{"byteLength": len(binary)}]
    j = json.dumps(d, separators=(",", ":")).encode(); j += b" "*(-len(j) % 4); binary = bytes(binary)+b"\0"*(-len(binary) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28+len(j)+len(binary))+struct.pack("<I4s", len(j), b"JSON")+j+struct.pack("<I4s", len(binary), b"BIN\0")+binary)


class Glb:
    def __init__(self):
        self.d = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": []}; self.b = bytearray()

    def add(self, a, kind, target):
        self.b += b"\0"*(-len(self.b) % 4); a = np.ascontiguousarray(a)
        self.d["bufferViews"].append({"buffer": 0, "byteOffset": len(self.b), "byteLength": a.nbytes, "target": target}); self.b += a.tobytes()
        c = {"bufferView": len(self.d["bufferViews"])-1, "componentType": 5125 if a.dtype == np.uint32 else 5126, "count": len(a), "type": kind}
        if kind == "VEC3": c["min"], c["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.d["accessors"].append(c); return len(self.d["accessors"])-1

    def material(self, name, colour, rough, metal=0.):
        m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*colour[:3], colour[3] if len(colour) > 3 else 1], "metallicFactor": metal, "roughnessFactor": rough}}
        if len(colour) > 3: m["alphaMode"] = "BLEND"
        self.d["materials"].append(m); return len(self.d["materials"])-1

    def node(self, name, at=None, parts=None):
        n = {"name": name}
        if at is not None: n["translation"] = [float(v) for v in at]
        if parts:
            prims = []
            for m, bits in parts:
                base = np.cumsum([0]+[len(x[0]) for x in bits]); at_ = {"POSITION": self.add(np.concatenate([x[0] for x in bits]), "VEC3", 34962), "NORMAL": self.add(np.concatenate([x[1] for x in bits]), "VEC3", 34962)}
                if bits[0][3] is not None: at_["TEXCOORD_0"] = self.add(np.concatenate([x[3] for x in bits]), "VEC2", 34962)
                prims.append({"attributes": at_, "indices": self.add(np.concatenate([x[2]+o for x, o in zip(bits, base)]).astype(np.uint32), "SCALAR", 34963), "material": m})
            self.d["meshes"].append({"name": name, "primitives": prims}); n["mesh"] = len(self.d["meshes"])-1
        self.d["nodes"].append(n); self.d["scenes"][0]["nodes"].append(len(self.d["nodes"])-1)


def floor():
    """a dark tub under the shell, so there's something between the wheels"""
    half = [(150, 20), (142, 40), (81, 40), (62, 74), (-58, 74), (-80, 40), (-134, 40), (-150, 20)]
    ring = np.array([(x, -y) for x, y in half]+[(x, y) for x, y in half[::-1]], float); n = len(ring); v, nn, f = [], [], []
    def face(p, normal): i = len(v); v.extend(p); nn.extend([normal]*len(p)); f.extend([[i, i+k, i+k+1] for k in range(1, len(p)-1)])
    for k in range(len(half)-1):           # the bottom and the top, a strip at a time
        a, b = half[k], half[k+1]
        face([(a[0], 5.3, -a[1]), (b[0], 5.3, -b[1]), (b[0], 5.3, b[1]), (a[0], 5.3, a[1])], (0, -1, 0)); face([(a[0], 34, a[1]), (b[0], 34, b[1]), (b[0], 34, -b[1]), (a[0], 34, -a[1])], (0, 1, 0))
    for k in range(n):
        a, b = ring[k], ring[(k+1) % n]; q = np.array([b[1]-a[1], 0, a[0]-b[0]]); q /= np.linalg.norm(q)
        if q[0]*a[0]+q[2]*a[1] < 0: q = -q
        face([(a[0], 5.3, a[1]), (b[0], 5.3, b[1]), (b[0], 34, b[1]), (a[0], 34, a[1])], tuple(q))
    v = np.array(v, np.float32)/1000; nn = np.array(nn, np.float32); f = np.array(f, np.int64)
    c = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]]); bad = (c*nn[f[:, 0]]).sum(1) < 0; f[bad] = f[bad][:, ::-1]; v[:, 0] += SHIFT
    return v, nn, f.reshape(-1, 1), None


def shell(path, wheels_from, out, detailed):
    d, binary = read(path); g = Glb(); body = {PAINT: [], UNDER: [], GLASS: []}
    for n in d["nodes"]:
        if "mesh" not in n or n["name"].startswith("Wheel "): continue
        assert not any(k in n for k in ("translation", "rotation", "scale"))
        for p in d["meshes"][n["mesh"]]["primitives"]:
            to = WHICH[d["materials"][p["material"]]["name"]]; at = p["attributes"]
            body[to].append((turn(array(d, binary, at["POSITION"]), SHIFT), turn(array(d, binary, at["NORMAL"])), array(d, binary, p["indices"]).astype(np.int64), array(d, binary, at["TEXCOORD_0"]).astype(np.float32) if to == PAINT else None))
    mats = {PAINT: g.material(PAINT, (1, 1, 1), .3), UNDER: g.material(UNDER, (.012, .012, .0135), .7), GLASS: g.material(GLASS, (.012, .016, .02, .84), .04)}
    if not detailed: body[UNDER].append(floor())
    g.node("Body", parts=[(mats[k], v) for k, v in body.items()])
    if detailed: g.node("Floor", parts=[(mats[UNDER], [floor()])])
    # One wheel, its outside towards +z and its place where the hub turns.
    d, binary = read(wheels_from); n = next(x for x in d["nodes"] if x["name"] == "Wheel front right"); parts = {}
    off = -n["translation"][0]-KING_F
    looks = {"Rubber": ((.02, .02, .021), .82, 0.), "WheelWhite": ((.86, .86, .84), .38, 0.), "Axle": ((.45, .42, .36), .3, 1.)}
    for p in d["meshes"][n["mesh"]]["primitives"]:
        v = turn(array(d, binary, p["attributes"]["POSITION"])); v[:, 2] += off
        parts.setdefault(WHEEL[d["materials"][p["material"]]["name"]], []).append((v, turn(array(d, binary, p["attributes"]["NORMAL"])), array(d, binary, p["indices"]).astype(np.int64), None))
    g.node("Wheel", parts=[(g.material(k, *looks[k]), v) for k, v in parts.items()])
    for name, x, z in (("WheelFR", .5, KING_F), ("WheelFL", .5, -KING_F), ("WheelRR", -.5, KING_R), ("WheelRL", -.5, -KING_R)):
        g.node(name, (x*LENGTH+SHIFT, AXLE_Y, z))
    write(out, g.d, g.b); print(out, sum(g.d["accessors"][p["indices"]]["count"] for m in g.d["meshes"] for p in m["primitives"])//3, "triangles")


def chassis(path, out):
    d, binary = read(path); done = set()
    for n in d["nodes"]:
        if "mesh" not in n: continue
        assert not any(k in n for k in ("translation", "rotation", "scale"))
        for p in d["meshes"][n["mesh"]]["primitives"]:
            for k, s in (("POSITION", SHIFT), ("NORMAL", 0.)):
                i = p["attributes"][k]
                if i in done: continue
                done.add(i); a = d["accessors"][i]; q = turn(array(d, binary, i), s); o = d["bufferViews"][a["bufferView"]].get("byteOffset", 0)+a.get("byteOffset", 0)
                binary[o:o+q.nbytes] = q.tobytes()
                if "min" in a: a["min"], a["max"] = q.min(0).tolist(), q.max(0).tolist()
    write(out, d, binary); print(out)


shell(LIGHT, LIGHT, os.path.join(OUT, "mtc_car.glb"), False)
shell(FULL, LIGHT, os.path.join(OUT, "mtc_car_hi.glb"), True)
chassis(CHASSIS, os.path.join(OUT, "mtc_chassis.glb"))
