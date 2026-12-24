"""Cleans the touring car convert_touring_car_livery.py makes: run it after that.

    python tools/blender/clean_touring_car.py <assets folder to read> <assets folder to write>

The two must be different folders (it isn't for running twice on one car).
Needs numpy and pillow.

Tripo's dark paint for the grille and the front intakes has torn edges, and on
the livery sheet the bumper shares its paint with the inside of the grille, so
ragged black showed on the bodywork. This
  - cuts the openings out along clean lines, in the detailed and the game model,
    and points their insides (and the wipers) at one black spot of the sheet,
    inside the grille;
  - takes the dark off every part of the sheet the bodywork uses: the stock
    liveries, and the template's layers (.psd) and pictures;
  - fills the pinholes in the posts and bonnet corners;
  - smooths the badge off the nose.
The layout is unchanged, so designs painted on the older template still fit.
"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, DST = sys.argv[1:3]
assert os.path.realpath(SRC) != os.path.realpath(DST)
S = 2048
BLACK = np.array([365, 1800]) / S  # the black spot: inside the grille
STOCK = ("blaze", "sunburst", "scarlet", "venom", "silver")
K = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}
T = {5126: "<f4", 5125: "<u4", 5123: "<u2"}
# Outlines seen from ahead, as (z, y) in metres (x ahead, y up, z right).
px = lambda u, v: (.095 - u / 8000, .079 - v / 8000)
GRILLE = [px(419, 379), px(1103, 379), px(1052, 494), px(466, 494)]
INTAKES = [[px(158, 392), px(172, 372), px(210, 366), px(376, 379), px(412, 488), px(330, 482), px(185, 474), px(168, 440)],
           [px(1370, 372), px(1300, 366), px(1210, 374), px(1150, 396), px(1110, 488), px(1200, 482), px(1338, 470), px(1358, 440)]]
LAMPS = [px(352, 428), px(1158, 428)]
LAMP_R = .0034
HOLES = [(px(515, 190), .0033, .0018, .14), (px(1025, 190), .0033, .0018, .14),
         (px(1205, 79), .0023, .0018, .09), (px(332, 77), .0023, .0018, .09)]
BADGE = (-.0083, .0069, .0432, .0475)  # z from-to, y from-to


def read(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    raw = b[28 + n:]
    views = [raw[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in j["bufferViews"]]
    return j, views


def get(j, views, i):
    a = j["accessors"][i]
    k = K[a["type"]]
    return np.frombuffer(views[a["bufferView"]], T[a["componentType"]], k * a["count"], a.get("byteOffset", 0)).reshape(-1, k).copy()


def inside(p, poly, a=2, b=1):
    z, y = p[..., a], p[..., b]
    r = np.zeros(y.shape, bool)
    for i in range(len(poly)):
        (a0, b0), (a1, b1) = poly[i], poly[i - 1]
        q = (b0 > y) != (b1 > y)
        with np.errstate(divide="ignore", invalid="ignore"):
            r ^= q & (z < (a1 - a0) * (y - b0) / (b1 - b0) + a0)
    return r


def cut(t, poly, a, b, near):
    """Cuts the triangles t (n, 3, 8) that poly's outline runs through, along it."""
    g = np.array([(i, k) for i in range(13) for k in range(13 - i)]) / 12
    w = np.stack([1 - g.sum(1), g[:, 0], g[:, 1]], 1)
    cand = np.nonzero(near(t.mean(1)))[0]
    q = inside(np.einsum("sk,nkd->nsd", w, t[cand, :, :3]), poly, a, b)
    e = cand[q.any(1) & ~q.all(1)]
    keep = np.ones(len(t), bool)
    keep[e] = False
    x = t[e]
    for i in range(len(poly)):
        p, r = np.array(poly[i]), np.array(poly[i - 1])
        n = np.array([-(r - p)[1], (r - p)[0]])
        lo, hi = np.minimum(p, r) - 1e-6, np.maximum(p, r) + 1e-6
        uv = x[:, :, [a, b]]
        d = (uv - p) @ n / np.linalg.norm(n)
        hit = (d.max(1) > 1e-6) & (d.min(1) < -1e-6) & (uv.min(1) <= hi).all(1) & (uv.max(1) >= lo).all(1)
        out = [x[~hit]]
        for tri, dd in zip(x[hit], d[hit]):
            for side in (1, -1):
                v = []
                for k in range(3):
                    m = (k + 1) % 3
                    if dd[k] * side >= 0:
                        v.append(tri[k])
                    if (dd[k] > 0) != (dd[m] > 0) and dd[k] != dd[m]:
                        v.append(tri[k] + (tri[m] - tri[k]) * dd[k] / (dd[k] - dd[m]))
                for k in range(1, len(v) - 1):
                    out.append(np.array([[v[0], v[k], v[k + 1]]]))
        x = np.concatenate(out)
    ar = np.linalg.norm(np.cross(x[:, 1, :3] - x[:, 0, :3], x[:, 2, :3] - x[:, 0, :3]), axis=1)
    return np.concatenate([t[keep], x[ar > 1e-13]])


def draw(t):
    im = Image.new("1", (S, S))
    d = ImageDraw.Draw(im)
    for q in t[:, :, 6:] * S:
        d.polygon([tuple(p) for p in q], fill=1, outline=1)
    return np.asarray(im)


def grown(m, n):
    return np.asarray(Image.fromarray(m.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(n))) > 0


NOSE = {}  # the nose's own curve under the badge, fitted to the detailed model


def smooth_badge(t):
    """The badge's points put onto the nose's own curve, and its paint with them."""
    z0, z1, y0, y1 = BADGE
    v = t.reshape(-1, 8).copy()
    p = v[:, :3]
    box = lambda m: (p[:, 2] > z0 - m) & (p[:, 2] < z1 + m) & (p[:, 1] > y0 - m) & (p[:, 1] < y1 + m) & (p[:, 0] > .17)
    basis = lambda a, b: np.stack([a ** i * b ** k for i in range(4) for k in range(4 - i)], 1)
    if not NOSE:
        ring = box(.002) & ~box(0)
        n = v[ring, 3:6].mean(0)
        n /= np.linalg.norm(n)
        ring &= v[:, 3:6] @ n > .8
        c = p[ring].mean(0)
        s = np.array([0, 0, 1.]) - n * n[2]
        s /= np.linalg.norm(s)
        r = np.cross(n, s)
        f = lambda q: ((q - c) @ s * 100, (q - c) @ r * 100)
        A, y = basis(*f(p[ring])), (p[ring] - c) @ n
        res = A @ np.linalg.lstsq(A, y, rcond=None)[0] - y
        ok = abs(res) < 2.5 * res.std() + 1e-6
        h = np.linalg.lstsq(A[ok], y[ok], rcond=None)[0]
        uvr = v[ring][:, 6:]
        near = abs(uvr - np.median(uvr, 0)).max(1) < .1
        uv = np.linalg.lstsq(A[near], uvr[near], rcond=None)[0]
        NOSE.update(n=n, c=c, s=s, r=r, f=f, h=h, uv=uv)
        print("  nose curve fits to %.3f mm, its paint to %.2f px" % (
            abs(A[ok] @ h - y[ok]).max() * 1000, abs(A[near] @ uv - uvr[near]).max() * S))
    n, c, s, r, f, h, uv = (NOSE[k] for k in ("n", "c", "s", "r", "f", "h", "uv"))
    off = (p - c) @ n - basis(*f(p)) @ h
    inb = box(0) & (abs(off) < .002)
    a, b = f(p[inb])
    e = .01
    hh = basis(a, b) @ h
    ga, gb = (basis(a + e, b) @ h - hh) / e * 100, (basis(a, b + e) @ h - hh) / e * 100
    v[inb, :3] = c + np.outer(a / 100, s) + np.outer(b / 100, r) + np.outer(hh, n)
    nn = n - ga[:, None] * s - gb[:, None] * r
    v[inb, 3:6] = nn / np.linalg.norm(nn, axis=1)[:, None]
    v[inb, 6:] = basis(a, b) @ uv
    print("  badge: %d points moved, up to %.2f mm" % (inb.sum(), abs(off[inb]).max() * 1000))
    return v.reshape(-1, 3, 8)


def model(name):
    j, views = read(os.path.join(SRC, "models", name + ".glb"))
    pr = {j["materials"][q["material"]]["name"]: q for m in j["meshes"] for q in m["primitives"]}
    soup = {}
    for k, q in pr.items():
        w = np.concatenate([get(j, views, q["attributes"][s]) for s in ("POSITION", "NORMAL", "TEXCOORD_0")], 1).astype("f8")
        soup[k] = w[get(j, views, q["indices"]).reshape(-1, 3).astype(int)]
    t, under, glass = soup["TouringLivery"], soup["Underside"], soup["Glass"]
    print(name, "painted triangles", len(t))

    # pinholes: bits of the dark underside showing in the bodywork become bodywork
    c = under[..., :3].mean(1)
    n = np.cross(under[:, 1, :3] - under[:, 0, :3], under[:, 2, :3] - under[:, 0, :3])
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-18
    hole = np.zeros(len(c), bool)
    for (z, y), dz, dy, x in HOLES:
        hole |= (abs(c[:, 2] - z) < dz) & (abs(c[:, 1] - y) < dy) & (c[:, 0] > x)
    z0, z1, y0, y1 = BADGE
    hole &= n[:, 1] > -.3
    # (behind the badge, whichever way they face, and along the intakes' lower lips)
    m = .001
    hole |= (c[:, 2] > z0 - m) & (c[:, 2] < z1 + m) & (c[:, 1] > y0 - m) & (c[:, 1] < y1 + m) & (c[:, 0] > .19)
    hole |= (abs(c[:, 2]) > .042) & (abs(c[:, 2]) < .08) & (c[:, 1] > .015) & (c[:, 1] < .0205) & (c[:, 0] > .15) & (n[:, 1] > .2)
    fill = under[hole].copy()
    tc, tu = t[..., :3].mean(1), t[..., 6:].mean(1)
    ok = ~(inside(tc, GRILLE) | inside(tc, INTAKES[0]) | inside(tc, INTAKES[1]))
    tc, tu = tc[ok], tu[ok]
    for q in fill:
        q[:, 6:] = tu[np.argmin(((tc - q[:, :3].mean(0)) ** 2).sum(1))]
    t = np.concatenate([t, fill])
    under = under[~hole]
    print("  pinhole triangles", len(fill))
    t = smooth_badge(t)

    # the front edge of the windscreen's glass, a clean curve; wipers stand behind it
    gp = glass[..., :3].reshape(-1, 3)
    gp = gp[gp[:, 0] > .085]
    zs = np.linspace(-.056, .056, 57)
    ex = np.array([gp[abs(gp[:, 2] - q) < .0015, 0].max() if (abs(gp[:, 2] - q) < .0015).any() else np.nan for q in zs])
    ok = np.isfinite(ex)
    curve = np.poly1d(np.polyfit(zs[ok], ex[ok], 6))
    zz = np.linspace(-.056, .056, 21)
    seal = [(z, curve(z) + .0009) for z in zz] + [(z, curve(z) - .004) for z in zz[::-1]]
    nose = lambda c: c[:, 0] > .15
    cowl = lambda c: (c[:, 0] > .09) & (c[:, 0] < .14) & (c[:, 1] > .06)
    lamps = [[(z + LAMP_R * np.cos(a), y + LAMP_R * np.sin(a)) for a in np.arange(12) * np.pi / 6] for z, y in LAMPS]
    for poly in [GRILLE] + INTAKES + lamps:
        t = cut(t, poly, 2, 1, nose)
    t = cut(t, seal, 2, 0, cowl)
    c = t[..., :3].mean(1)
    lamp = nose(c) & (inside(c, lamps[0]) | inside(c, lamps[1]))
    grille = nose(c) & (c[:, 0] < .2235) & inside(c, GRILLE)
    intake = nose(c) & ~lamp & (inside(c, INTAKES[0]) | inside(c, INTAKES[1]))
    wiper = inside(c, seal, 2, 0) & (c[:, 1] > .066)
    dark = grille | intake | wiper
    sheet = draw(t)
    body = t[nose(c) & ~dark & ~lamp & (c[:, 1] < .040)]
    lamp_px = draw(t[lamp & (inside(c, INTAKES[0]) | inside(c, INTAKES[1]))])
    t[dark, :, 6:] = BLACK
    # the lip under each intake shares the headlights' part of the sheet: it takes
    # the bumper's paint beside it instead
    m = t[..., 6:].mean(1) * S
    lip = nose(c) & ~dark & ~lamp & (c[:, 1] < .022) & (m[:, 0] < 110) & (m[:, 1] > 940) & (m[:, 1] < 1580)
    bump = np.nonzero(nose(c) & ~dark & ~lamp & (c[:, 1] < .022) & (m[:, 1] > 1840) & (m[:, 0] < 720))[0]
    for i in np.nonzero(lip)[0]:
        t[i, :, 6:] = m[bump[np.argmin(((c[bump] - c[i]) ** 2).sum(1))]] / S
    print("  lip under the intakes", lip.sum())
    l = np.linalg.norm(t[..., 3:6], axis=2, keepdims=True)
    t[..., 3:6] /= np.maximum(l, 1e-9)
    # (the openings' insides shine with the ground, not patches of sky)
    t[grille | intake, :, 3:6] = (.75, -np.sqrt(1 - .75 ** 2), 0)
    print("  inside the grille %d, intakes %d, wipers %d; painted triangles now %d" % (grille.sum(), intake.sum(), wiper.sum(), len(t)))
    return j, views, pr, {"TouringLivery": t, "Underside": under}, draw(body), lamp_px, sheet


def write(name, j, views, pr, soup, fix_rm):
    for k, t in soup.items():
        w, ix = np.unique(t.reshape(-1, 8).astype("<f4"), axis=0, return_inverse=True)
        q = pr[k]
        for s, d in (("POSITION", w[:, :3]), ("NORMAL", w[:, 3:6]), ("TEXCOORD_0", w[:, 6:])):
            a = j["accessors"][q["attributes"][s]]
            views[a["bufferView"]] = d.tobytes()
            a["count"] = len(d)
            if s == "POSITION":
                a["min"], a["max"] = d.min(0).tolist(), d.max(0).tolist()
        a = j["accessors"][q["indices"]]
        a["componentType"], a["count"] = 5125, ix.size
        views[a["bufferView"]] = ix.astype("<u4").tobytes()
    for im in j["images"]:
        if im["name"] == "touring_rm":
            views[im["bufferView"]] = fix_rm(views[im["bufferView"]])
    raw = b""
    for v, d in zip(j["bufferViews"], views):
        v["byteOffset"], v["byteLength"] = len(raw), len(d)
        raw += d + b"\0" * (-len(d) % 4)
    j["buffers"][0]["byteLength"] = len(raw)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(os.path.join(DST, "models", name + ".glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(raw)) + struct.pack("<I4s", len(js), b"JSON") + js
                + struct.pack("<I4s", len(raw), b"BIN\0") + raw)


# --- layered .psd files, just enough of the format to change a layer's alpha ----------
def packbits(row):
    out = bytearray()
    row = bytes(row)
    i, n = 0, len(row)
    d = np.frombuffer(row, np.uint8)
    brk = np.concatenate([[0], np.nonzero(np.diff(d))[0] + 1, [n]])
    lit = bytearray()
    def flush():
        for k in range(0, len(lit), 128):
            q = lit[k:k + 128]
            out.append(len(q) - 1)
            out.extend(q)
        lit.clear()
    for a, b in zip(brk[:-1], brk[1:]):
        if b - a < 3:
            lit.extend(row[a:b])
        else:
            flush()
            while a < b:
                m = min(128, b - a)
                if m == 1:
                    out.extend((0, row[a]))
                else:
                    out.extend((257 - m, row[a]))
                a += m
    flush()
    return bytes(out)


def unpackbits(b, w):
    out = bytearray()
    i = 0
    while i < len(b) and len(out) < w:
        c = b[i]
        if c < 128:
            out += b[i + 1:i + 2 + c]
            i += 2 + c
        else:
            if c > 128:
                out += b[i + 1:i + 2] * (257 - c)
            i += 2
    return bytes(out[:w])


def plane(b, h, w):
    if struct.unpack(">H", b[:2])[0] == 0:
        return np.frombuffer(b, np.uint8, h * w, 2).reshape(h, w).copy()
    assert struct.unpack(">H", b[:2])[0] == 1, "compression"
    n = np.frombuffer(b, ">u2", h, 2)
    o = 2 + 2 * h
    rows = []
    for k in map(int, n):
        rows.append(unpackbits(b[o:o + k], w))
        o += k
    return np.frombuffer(b"".join(rows), np.uint8).reshape(h, w).copy()


def pack(a):
    rows = [packbits(r) for r in a]
    return struct.pack(">H", 1) + np.array([len(r) for r in rows], ">u2").tobytes() + b"".join(rows)


def psd(src, dst, clear, flat):
    """clear: {start of a layer's name: mask of the sheet to clear in it}."""
    b = open(src, "rb").read()
    h, w = struct.unpack(">II", b[14:22])
    o = 26
    for _ in range(2):
        o += 4 + struct.unpack(">I", b[o:o + 4])[0]
    lm = o
    lm_len = struct.unpack(">I", b[o:o + 4])[0]
    li_len = struct.unpack(">I", b[o + 4:o + 8])[0]
    p = o + 8
    n = abs(struct.unpack(">h", b[p:p + 2])[0])
    p += 2
    rec = bytearray(b[lm + 8:lm + 8 + li_len])
    layers = []
    for _ in range(n):
        t, l, bt, r, nc = struct.unpack(">iiiiH", b[p:p + 18])
        p += 18
        ch = []
        for _ in range(nc):
            ch.append((struct.unpack(">h", b[p:p + 2])[0], struct.unpack(">I", b[p + 2:p + 6])[0], p + 2 - lm - 8))
            p += 6
        ex = struct.unpack(">I", b[p + 12:p + 16])[0]
        q = p + 16
        q += 4 + struct.unpack(">I", b[q:q + 4])[0]
        q += 4 + struct.unpack(">I", b[q:q + 4])[0]
        layers.append((b[q + 1:q + 1 + b[q]].decode("latin1"), (t, l, bt, r), ch))
        p += 16 + ex
    head = p - lm - 8
    data = []
    done = []
    for nm, (t, l, bt, r), ch in layers:
        for cid, ln, at in ch:
            d = b[p:p + ln]
            p += ln
            m = next((m for k, m in clear.items() if nm.startswith(k)), None)
            if cid == -1 and m is not None:
                a = plane(d, bt - t, r - l)
                a[m[t:bt, l:r]] = 0
                d = pack(a)
                rec[at:at + 4] = struct.pack(">I", len(d))
                done.append(nm)
            data.append(d)
    body = bytes(rec[:head]) + b"".join(data)
    body += b"\0" * (-len(body) % 4)
    rest = b[lm + 8 + li_len:lm + 4 + lm_len]
    a = np.asarray(flat.convert("RGB"))
    rows = [packbits(x) for k in range(3) for x in a[..., k]]
    img = struct.pack(">H", 1) + np.array([len(x) for x in rows], ">u2").tobytes() + b"".join(rows)
    with open(dst, "wb") as f:
        f.write(b[:lm] + struct.pack(">II", 4 + len(body) + len(rest), len(body)) + body + rest + img)
    print("  layers cleaned in", os.path.basename(dst) + ":", ", ".join(done))
    return layers


def psd_layer(path, start):
    """A layer's name and RGBA picture, on the whole sheet (for checking and the flat pictures)."""
    b = open(path, "rb").read()
    h, w = struct.unpack(">II", b[14:22])
    o = 26
    for _ in range(2):
        o += 4 + struct.unpack(">I", b[o:o + 4])[0]
    p = o + 8
    n = abs(struct.unpack(">h", b[p:p + 2])[0])
    p += 2
    L = []
    for _ in range(n):
        t, l, bt, r, nc = struct.unpack(">iiiiH", b[p:p + 18])
        p += 18
        ch = [struct.unpack(">hI", b[p + 6 * k:p + 6 * k + 6]) for k in range(nc)]
        p += 6 * nc
        op = b[p + 8]
        ex = struct.unpack(">I", b[p + 12:p + 16])[0]
        q = p + 16
        q += 4 + struct.unpack(">I", b[q:q + 4])[0]
        q += 4 + struct.unpack(">I", b[q:q + 4])[0]
        L.append((b[q + 1:q + 1 + b[q]].decode("latin1"), (t, l, bt, r), ch))
        p += 16 + ex
    for nm, (t, l, bt, r), ch in L:
        if nm.startswith(start):
            full = np.zeros((h, w, 4), np.uint8)
            for cid, ln in ch:
                if cid >= -1:
                    full[t:bt, l:r, 3 if cid == -1 else cid] = plane(b[p:p + ln], bt - t, r - l)
                p += ln
            return full
        p += sum(ln for _, ln in ch)
    return None


if __name__ == "__main__":
    for d in ("models", "textures/livery", "livery_template"):
        os.makedirs(os.path.join(DST, d), exist_ok=True)
    made = [model("touring_car_hi"), model("touring_car")]
    # where the bodywork's paint is on the sheet, near the openings
    zone = np.zeros((S, S), bool)
    for y0, y1, x0, x1 in ((1745, 1787, 190, 545), (735, 845, 1415, 1512), (295, 405, 20, 125)):
        zone[y0:y1, x0:x1] = True
    w = zone & grown(made[0][4] | made[1][4], 7) & ~grown(made[0][5] | made[1][5], 3)
    gone = np.zeros((S, S), bool)

    # the stock liveries
    for n in STOCK:
        a = np.asarray(Image.open(os.path.join(SRC, "textures/livery/touring_%s.jpg" % n)).convert("RGB")).copy()
        base = np.median(a[1700:1735, 250:480].reshape(-1, 3), 0)
        d = (abs(a.astype(int) - base).max(2) > 6) & w
        if n != "silver":
            d &= a.min(2) <= 235  # (white: off the body)
        gone |= d
        a[d] = base
        Image.fromarray(a).save(os.path.join(DST, "textures/livery/touring_%s.jpg" % n), quality=95, subsampling=0)
        print("livery", n, "pixels repainted", d.sum())

    def fix_rm(jpg):
        a = np.asarray(Image.open(io.BytesIO(jpg)).convert("RGB")).copy()
        k = a.shape[0] // S
        u0, u1, v0, v1 = 322 * k, 412 * k, 1678 * k, 1722 * k
        rim = np.concatenate([a[v0 - 6:v0, u0:u1].reshape(-1, 3), a[v1:v1 + 6, u0:u1].reshape(-1, 3)])
        plain = np.median(rim, 0)
        a[v0:v1, u0:u1] = plain
        a[np.kron(gone, np.ones((k, k), bool))] = plain
        o = io.BytesIO()
        Image.fromarray(a).save(o, "JPEG", quality=92)
        return o.getvalue()

    for nm, m in zip(("touring_car_hi", "touring_car"), made):
        write(nm, *m[:4], fix_rm)

    # the template: the same dark off its lights-and-grilles layer and guides
    big = np.kron(w, np.ones((2, 2), bool))
    big_in = np.kron(~grown(~(made[0][6] | made[1][6]), 17), np.ones((2, 2), bool))
    TD = os.path.join(SRC, "livery_template")
    for nm in ("Livery template", "Painted example"):
        p = os.path.join(TD, nm + ".psd")
        lights = psd_layer(p, "Lights and grilles")
        assert lights.shape[0] == 2 * S
        off = big & (lights[..., 3] > 0)
        near = big & grown(off, 13)
        # (the panels' own outlines stay)
        lines = near & big_in
        clear = {"Lights and grilles": big, "Windows and lights": lines | off, "Panel lines": lines}
        old = np.asarray(Image.open(os.path.join(TD, nm + ".png")).convert("RGB"))
        new = old.copy()
        drawn = psd_layer(p, "Panel lines")[..., 3] > 0
        hit = lines | (off & ~drawn) if nm == "Livery template" else off
        # (what's under the dark there is one flat colour: the bumper's)
        new[hit] = np.median(old[3400:3470, 500:960].reshape(-1, 3), 0)
        if nm == "Livery template":
            flat = Image.fromarray(new)
        else:
            g = np.asarray(Image.open(os.path.join(TD, nm + ".psd")).convert("RGB")).copy()
            g[hit | lines] = np.median(g[3400:3470, 500:960].reshape(-1, 3), 0)
            flat = Image.fromarray(g)
        Image.fromarray(new).save(os.path.join(DST, "livery_template", nm + ".png"), optimize=True)
        psd(p, os.path.join(DST, "livery_template", nm + ".psd"), clear, flat)
        print("template", nm, "pixels cleared", off.sum())
