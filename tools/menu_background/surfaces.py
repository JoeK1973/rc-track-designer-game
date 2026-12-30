"""The menu's background: race carpet that thins out, left to right, into tarmac,
straight from above. Everything in it is modelled (each fibre, each stone), so
nothing is anyone's photo.

    blender -b --factory-startup -P tools/menu_background/surfaces.py -- both|carpet|tarmac <out.png> [scale] [samples]

scale 1 is 3840 x 2160. Lengths are in mm.
"""

import math
import sys
import time

import bpy
import numpy as np

WHAT, OUT, *REST = sys.argv[sys.argv.index("--") + 1:]
SCALE = float(REST[0]) if REST else 1.0
SAMPLES = int(REST[1]) if len(REST) > 1 else 128
W, H = 176.0, 99.0  # what the picture shows
EDGE = 8.0  # more all round, so no edge shows
rng = np.random.default_rng(5)
T0 = time.time()


def say(*a):
    print("[%.0f s]" % (time.time() - T0), *a, flush=True)


def noise(x, y, size, seed, octaves=3):
    """Smooth noise, about -1 to 1, with lumps of this size."""
    out, amp, total = np.zeros_like(x), 1.0, 0.0
    for o in range(octaves):
        r = np.random.default_rng(seed * 100 + o)
        g = r.uniform(-1, 1, (512, 512))
        u, v = x / size * 2 ** o + 200, y / size * 2 ** o + 200
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        a, b = u - i, v - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        q = lambda p, s: g[p % 512, s % 512]
        out += amp * ((q(i, j) * (1 - a) + q(i + 1, j) * a) * (1 - b) + (q(i, j + 1) * (1 - a) + q(i + 1, j + 1) * a) * b)
        total += amp
        amp *= 0.5
    return out / total * 1.6


def scene(sun_strength, sky):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("HIP", "OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = kind
            prefs.get_devices()
            if any(d.type == kind for d in prefs.devices):
                for d in prefs.devices:
                    d.use = d.type == kind
                s.cycles.device = "GPU"
                say("drawing with", kind)
                break
        except TypeError:
            pass
    s.cycles.samples = SAMPLES
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.02
    s.cycles.use_denoising = False  # (it would smear the fibres)
    s.cycles.max_bounces = 6
    s.cycles.filter_width = 1.2
    s.render.resolution_x, s.render.resolution_y = round(3840 * SCALE), round(2160 * SCALE)
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_depth = "16"
    s.render.filepath = OUT
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = W
    cam.data.clip_end = 500
    cam.location = (0, 0, 200)
    s.collection.objects.link(cam)
    s.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = sun_strength
    sun.data.angle = math.radians(6)
    sun.data.color = (1.0, 0.95, 0.88)
    sun.rotation_euler = (math.radians(50), 0, math.radians(215))  # from the top left
    s.collection.objects.link(sun)
    world = bpy.data.worlds.new("sky")
    s.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.72, 0.84, 1.0, 1)
    bg.inputs[1].default_value = sky
    return s


class Mat:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.t.nodes.clear()
        self.out = self.add("ShaderNodeOutputMaterial")
        self.b = self.add("ShaderNodeBsdfPrincipled")
        self.link(self.b.outputs[0], self.out.inputs[0])

    def add(self, kind, inputs=None, **props):
        n = self.t.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        for k, v in (inputs or {}).items():
            if isinstance(v, bpy.types.NodeSocket):
                self.link(v, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return n

    def link(self, a, b):
        self.t.links.new(a, b)

    def ramp(self, fac, stops):
        n = self.add("ShaderNodeValToRGB", {0: fac})
        e = n.color_ramp.elements
        while len(e) < len(stops):
            e.new(0.5)
        for el, (at, c) in zip(e, stops):
            el.position = at
            el.color = (*c, 1) if len(c) == 3 else c
        return n.outputs[0]

    def mix(self, fac, a, b, blend="MIX"):
        n = self.add("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        for sock, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.link(v, sock)
            else:
                sock.default_value = v if not isinstance(v, tuple) or len(v) == 4 else (*v, 1)
        return n.outputs[2]

    def set(self, **k):
        for name, v in k.items():
            sock = self.b.inputs[name.replace("_", " ")]
            if isinstance(v, bpy.types.NodeSocket):
                self.link(v, sock)
            else:
                sock.default_value = v


# --- Carpet ------------------------------------------------------------------

FROM, TO = 0.13, 0.80  # where the carpet starts to thin and is gone, across the picture


def left_of(x, y):
    """How much carpet there is: 1, down to 0 through the fade, in wandering tufts."""
    t = ((x / W + 0.5) + 0.05 * noise(x, y, 34, 41, 2) + 0.035 * noise(x, y, 5, 42, 3) - FROM) / (TO - FROM)
    return np.clip(1 - t, 0, 1)


def carpet(s):
    """Needle-punched race carpet: a mat of crimped fibres lying every way, in
    little tufts, most of them charcoal but no two quite the same."""
    area = (W + 2 * EDGE) * (H + 2 * EDGE)

    def fibres(count, points, step, low, high, thick, curl, seed, lift=0.0):
        r = np.random.default_rng(seed)
        x = r.uniform(-W / 2 - EDGE, W / 2 + EDGE, count)
        y = r.uniform(-H / 2 - EDGE, H / 2 + EDGE, count)
        if WHAT == "both":
            much = left_of(x, y)
            # (a mat this thick hides what's under it until most of it has gone)
            stay = r.uniform(0, 1, count) < much ** 4.6
            x, y, much = x[stay], y[stay], much[stay]
            count = len(x)
        heading = r.uniform(0, 2 * np.pi, count)
        turn = r.normal(0, curl, count)
        crimp, phase, beat = r.uniform(0.15, 0.55, count), r.uniform(0, 6.3, count), r.uniform(0.7, 1.5, count)
        level = r.uniform(low, high, count)
        pos = np.empty((count, points, 3), np.float32)
        t = np.linspace(0, 1, points)
        wave, wphase = r.uniform(0.05, 0.28, count), r.uniform(0, 6.3, count)
        for i in range(points):
            tuft = noise(x, y, 2.6, 3, 2)
            pos[:, i, 0], pos[:, i, 1] = x, y
            # Up in the middle and down into the mat at both ends.
            arch = np.sin(np.pi * t[i])
            pos[:, i, 2] = level + 0.42 * tuft + wave * np.sin(wphase + i * 0.9) - 0.7 * (1 - arch) ** 3 + lift * arch
            turn += r.normal(0, curl * 0.6, count)
            turn *= 0.86
            heading += turn
            a = heading + crimp * np.sin(phase + beat * i)
            x = x + step * np.cos(a)
            y = y + step * np.sin(a)
        if WHAT == "both":  # on top of the tarmac, settling onto it as it thins
            pos[:, :, 2] = 0.35 + (pos[:, :, 2] + 1.6) * (0.25 + 0.75 * np.clip(much * 1.6, 0, 1))[:, None]
        rad = np.repeat(r.uniform(*thick, count) / 2, points).astype(np.float32)
        # Colours: charcoal, with some lighter, some nearly black, a few blue or brown.
        base = np.array([[0.034, 0.036, 0.040], [0.070, 0.073, 0.079], [0.016, 0.017, 0.019], [0.145, 0.150, 0.158],
                         [0.035, 0.050, 0.082], [0.088, 0.066, 0.048], [0.30, 0.30, 0.30]])
        kind = r.choice(len(base), count, p=[0.40, 0.25, 0.16, 0.09, 0.055, 0.035, 0.01])
        col = base[kind] * r.lognormal(0, 0.22, (count, 1)) * r.normal(1, 0.04, (count, 3))
        return pos.reshape(-1, 3), rad, np.clip(col, 0.004, 1), np.full(count, points)

    parts = [
        fibres(int(area * 5.0), 16, 0.62, -1.5, 0.0, (0.10, 0.17), 0.10, 11),  # the mat
        fibres(int(area * 2.6), 14, 0.50, -0.2, 0.45, (0.085, 0.15), 0.16, 12),  # the top of it
        fibres(int(area * 0.35), 18, 0.36, 0.2, 0.6, (0.07, 0.12), 0.26, 13, 0.5),  # loops standing proud
        fibres(int(area * 0.05), 22, 0.42, 0.7, 1.1, (0.045, 0.08), 0.18, 14, 0.4),  # stray hairs
    ]
    sizes = np.concatenate([p[3] for p in parts]).astype(np.int32)
    say(len(sizes), "fibres")
    c = bpy.data.hair_curves.new("fibres")
    c.add_curves(sizes.tolist())
    c.attributes["position"].data.foreach_set("vector", np.concatenate([p[0] for p in parts]).ravel())
    c.attributes.new("radius", "FLOAT", "POINT").data.foreach_set("value", np.concatenate([p[1] for p in parts]))
    col = np.concatenate([p[2] for p in parts])
    rgba = np.concatenate([col, np.ones((len(col), 1))], 1).astype(np.float32)
    c.attributes.new("tint", "FLOAT_COLOR", "CURVE").data.foreach_set("color", rgba.ravel())
    m = Mat("fibre")
    m.set(Base_Color=m.add("ShaderNodeAttribute", attribute_name="tint").outputs[0], Roughness=0.42, Specular_IOR_Level=0.45,
          Sheen_Weight=0.15)
    c.materials.append(m.m)
    s.collection.objects.link(bpy.data.objects.new("fibres", c))
    s.cycles_curves.shape = "THICK"
    s.cycles_curves.subdivisions = 3
    if WHAT == "carpet":
        ground(-2.4, (0.01, 0.01, 0.011))


def ground(z, colour):
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, z))
    o = bpy.context.object
    o.scale = (W + 40, H + 40, 1)
    m = Mat("under")
    m.set(Base_Color=(*colour, 1), Roughness=0.9)
    o.data.materials.append(m.m)


# --- Tarmac ------------------------------------------------------------------

def stone_mesh(name, seed, level, flat):
    """A crushed stone: a lump cut by random planes, its edges a little worn."""
    r = np.random.default_rng(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=level, radius=1)
    o = bpy.context.object
    me = o.data
    bpy.data.objects.remove(o)
    me.name = name
    n = len(me.vertices)
    v = np.empty(n * 3, np.float32)
    me.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    d = v / np.linalg.norm(v, axis=1, keepdims=True)
    # Its sides go all the way round, so it has corners but no spikes.
    k = r.integers(5, 9)
    a = (np.arange(k) + r.uniform(-0.36, 0.36, k)) * 2 * np.pi / k
    a = np.concatenate([a, r.uniform(0, 2 * np.pi, 5)])
    tilt = np.concatenate([r.uniform(-0.1, 0.3, k), r.uniform(0.5, 1.0, 5)])
    k += 5
    planes = np.stack([np.cos(a) * np.cos(tilt), np.sin(a) * np.cos(tilt), np.sin(tilt)], 1)
    reach = np.where(tilt < 0.4, r.uniform(0.76, 1.0, k), r.uniform(0.80, 0.98, k))
    # Its top, worn nearly level by traffic, and its bottom.
    lean = r.normal(0, 0.10, 2)
    top = np.array([lean[0], lean[1], 1.0])
    planes = np.vstack([planes, top / np.linalg.norm(top), [0, 0, -1]])
    reach = np.append(reach, [flat, 0.8])
    with np.errstate(divide="ignore"):
        hit = np.where(d @ planes.T > 0.02, reach / np.maximum(d @ planes.T, 0.02), 9.0)
    sharp = 30.0
    rad = -np.log(np.exp(-sharp * hit).sum(1)) / sharp  # a soft minimum: worn edges
    v = d * rad[:, None]
    p = v * 3.1 + seed * 7.7
    lump = noise(p[:, 0] + p[:, 2], p[:, 1] - p[:, 2] * 0.7, 1.0, seed % 50, 4)
    fine = noise(p[:, 0] * 1.3 + p[:, 2], p[:, 1] + p[:, 2], 0.22, seed % 40 + 60, 3)
    chips = np.clip(noise(p[:, 0] - p[:, 2], p[:, 1] + p[:, 2] * 0.4, 0.5, seed % 40 + 120, 2) - 0.45, 0, 1)
    v += d * (lump * 0.05 + fine * 0.016 - chips * 0.11)[:, None]
    me.vertices.foreach_set("co", v.astype(np.float32).ravel())
    me.shade_smooth()
    return me


def pack():
    """Where the stones lie: big ones first, smaller ones in what's left. Small
    stones, close together: a track for model cars, not a road."""
    cell = 0.12
    nx, ny = int((W + 2 * EDGE) / cell), int((H + 2 * EDGE) / cell)
    room = np.full((nx, ny), 1e9)  # how far to the nearest stone's edge
    out = []
    for lo, hi, rounds in ((1.15, 1.6, 2), (0.8, 1.15, 5), (0.52, 0.8, 7), (0.34, 0.52, 7), (0.22, 0.34, 4)):
        for _ in range(rounds):
            free = np.flatnonzero(room > lo * 0.95)
            if not len(free):
                break
            pick = rng.choice(free, min(len(free), int(1.2 * nx * ny * cell * cell / (hi * hi * 4))), replace=False)
            for q in pick:
                i, j = divmod(int(q), ny)
                rad = min(rng.uniform(lo, hi), room[i, j] / 0.95)
                if rad < lo:
                    continue
                out.append(((i + 0.5) * cell - W / 2 - EDGE, (j + 0.5) * cell - H / 2 - EDGE, rad))
                n = int((rad + 1.7) / cell)
                a, b, c, d = max(i - n, 0), min(i + n + 1, nx), max(j - n, 0), min(j + n + 1, ny)
                far = np.hypot(np.arange(a, b)[:, None] - i, np.arange(c, d)[None, :] - j) * cell - rad
                np.minimum(room[a:b, c:d], far, out=room[a:b, c:d])
    return np.array(out)


def stone_material():
    m = Mat("stone")
    info = m.add("ShaderNodeObjectInfo")
    where = m.add("ShaderNodeNewGeometry").outputs["Position"]
    kind = m.ramp(info.outputs["Random"], [(0.0, (0.070, 0.072, 0.075)), (0.25, (0.125, 0.126, 0.126)), (0.45, (0.095, 0.099, 0.105)),
                                           (0.62, (0.165, 0.161, 0.153)), (0.76, (0.128, 0.114, 0.100)), (0.88, (0.205, 0.202, 0.195)),
                                           (0.96, (0.140, 0.108, 0.094)), (1.0, (0.34, 0.335, 0.32))])
    # Each stone's own offset, so no two have the same grain.
    move = m.add("ShaderNodeVectorMath", {0: where, 1: info.outputs["Location"]}, operation="ADD").outputs[0]
    grain = m.add("ShaderNodeTexVoronoi", {"Vector": move, "Scale": 6.5}).outputs["Color"]
    grain = m.add("ShaderNodeSeparateColor", {0: grain}).outputs[0]
    crystals = m.ramp(grain, [(0.0, (0.5, 0.5, 0.51)), (0.4, (0.9, 0.9, 0.9)), (0.8, (1.12, 1.12, 1.1)), (0.97, (2.3, 2.27, 2.2))])
    col = m.mix(0.75, kind, crystals, "MULTIPLY")
    patch = m.add("ShaderNodeTexNoise", {"Vector": move, "Scale": 0.55, "Detail": 6.0}).outputs[0]
    col = m.mix(0.6, col, m.ramp(patch, [(0.3, (0.6, 0.6, 0.62)), (0.7, (1.25, 1.22, 1.16))]), "MULTIPLY")
    # Bitumen: down the sides, and still on parts of the tops.
    z = m.add("ShaderNodeSeparateXYZ", {0: where}).outputs[2]
    film = m.add("ShaderNodeTexNoise", {"Vector": where, "Scale": 0.42, "Detail": 9.0, "Roughness": 0.68}).outputs[0]
    worn = m.add("ShaderNodeMath", {0: film, 1: m.add("ShaderNodeMath", {0: z, 1: 0.42}, operation="MULTIPLY").outputs[0]}, operation="ADD").outputs[0]
    bare = m.ramp(worn, [(0.60, (0, 0, 0)), (0.76, (1, 1, 1))])
    m.set(Base_Color=m.mix(bare, (0.017, 0.0165, 0.017), col), Roughness=m.mix(bare, (0.45,) * 3, (0.72,) * 3), Specular_IOR_Level=0.4)
    fine = m.add("ShaderNodeTexNoise", {"Vector": move, "Scale": 5.5, "Detail": 8.0, "Roughness": 0.7}).outputs[0]
    m.set(Normal=m.add("ShaderNodeBump", {"Strength": 0.8, "Distance": 0.16, "Height": fine}).outputs[0])
    return m.m


def tarmac(s):
    st = pack()
    say(len(st), "stones")
    mat = stone_material()
    shapes = {}
    for size, level, count in (("mid", 5, 50), ("small", 3, 50)):
        shapes[size] = [stone_mesh("%s%d" % (size, i), 100 * level + i, level, 0.62) for i in range(count)]
        for me in shapes[size]:
            me.materials.append(mat)
    dip = noise(st[:, 0], st[:, 1], 40, 7, 2) * 0.15
    for n, (x, y, r) in enumerate(st):
        size = "mid" if r > 0.7 else "small"
        o = bpy.data.objects.new("s", shapes[size][rng.integers(len(shapes[size]))])
        tall = r * rng.uniform(0.8, 1.05)
        # Worn tops are nearly level with each other; a few have sunk a little.
        top = dip[n] + (rng.normal(0.24, 0.045) if r > 0.52 else rng.normal(0.17, 0.07))
        if rng.random() < 0.012:
            top -= rng.uniform(0.1, 0.35)
        o.location = (x, y, top - 0.62 * tall)
        o.scale = (r * rng.uniform(1.0, 1.24), r * rng.uniform(0.92, 1.1), tall)
        o.rotation_euler = (rng.normal(0, 0.05), rng.normal(0, 0.05), rng.uniform(0, 6.283))
        s.collection.objects.link(o)
    say("laid")
    # The bitumen between them, full of sand.
    nx = int((W + 2 * EDGE) / 0.10)
    ny = int((H + 2 * EDGE) / 0.10)
    x, y = np.meshgrid(np.linspace(-W / 2 - EDGE, W / 2 + EDGE, nx), np.linspace(-H / 2 - EDGE, H / 2 + EDGE, ny), indexing="ij")
    z = 0.03 + 0.15 * noise(x, y, 40, 7, 2) + 0.09 * noise(x, y, 2.4, 21, 3) + 0.12 * noise(x, y, 0.5, 22, 3)
    pits = noise(x, y, 3.5, 23, 3)
    z -= np.clip(pits - 0.8, 0, 1) * 0.9
    v = np.stack([x, y, z], -1).reshape(-1, 3).astype(np.float32)
    i = np.arange(nx * ny).reshape(nx, ny)
    f = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    me = bpy.data.meshes.new("bitumen")
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.ravel())
    me.loops.add(f.size)
    me.loops.foreach_set("vertex_index", f.ravel().astype(np.int32))
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, f.size, 4, dtype=np.int32))
    me.update()
    me.shade_smooth()
    m = Mat("bitumen")
    where = m.add("ShaderNodeNewGeometry").outputs["Position"]
    sand = m.add("ShaderNodeTexVoronoi", {"Vector": where, "Scale": 3.4})
    tone = m.add("ShaderNodeSeparateColor", {0: sand.outputs["Color"]}).outputs[0]
    grit = m.ramp(tone, [(0.0, (0.016, 0.016, 0.017)), (0.62, (0.028, 0.028, 0.029)), (0.80, (0.075, 0.072, 0.068)), (0.95, (0.19, 0.18, 0.165))])
    dust = m.add("ShaderNodeTexNoise", {"Vector": where, "Scale": 0.09, "Detail": 7.0}).outputs[0]
    m.set(Base_Color=m.mix(m.ramp(dust, [(0.45, (0, 0, 0)), (0.8, (0.3, 0.3, 0.3))]), grit, (0.10, 0.092, 0.080)),
          Roughness=0.55, Specular_IOR_Level=0.45)
    lump = m.add("ShaderNodeBump", {"Strength": 0.8, "Distance": 0.16, "Height": sand.outputs["Distance"], }, invert=True)
    fine = m.add("ShaderNodeTexNoise", {"Vector": where, "Scale": 7.0, "Detail": 6.0}).outputs[0]
    m.set(Normal=m.add("ShaderNodeBump", {"Strength": 0.5, "Distance": 0.08, "Height": fine, "Normal": lump.outputs[0]}).outputs[0])
    me.materials.append(m.m)
    s.collection.objects.link(bpy.data.objects.new("bitumen", me))


sc = scene(5.3, 0.72)
if WHAT != "tarmac":
    carpet(sc)
if WHAT != "carpet":
    tarmac(sc)
say("built; drawing")
bpy.ops.render.render(write_still=True)
say("done")
