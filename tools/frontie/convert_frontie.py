# Fits the front-wheel drive "frontie" hatchback shell (Joe's Tripo model, a
# plain unpainted shape) to the game.
#   blender -b --factory-startup --python tools/frontie/convert_frontie.py -- <source.glb> <out folder>
#   python tools/frontie/paint_frontie.py <out folder>       (numpy, pillow, opencv)
# then the first again with "pack" on the end. See README.md.
#
# Source frame (Tripo units): front -Y, left +X, up +Z.
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt


args = sys.argv[sys.argv.index("--")+1:]; SRC, OUT = args[0], args[1]; PACK = "pack" in args
FRONT_Y, REAR_Y, AXLE_Z, TYRE_R = -.2587, .3253, .0833, .0818   # the moulded wheels
SCALE = .257/(REAR_Y-FRONT_Y); WIDE = .400                       # to metres: along and up; across
FRONT_X = .13 - .257*.11    # the front axle, ahead of the centre of mass (car_setup.gd FWD_FRONT_WEIGHT)
HI, LO = 200000, 30000
UNIT = 1.42                 # the paint sheet is this many Tripo units square
# where each view sits on the sheet: left edge, bottom edge (units)
VIEWS = {"left": (.01, 1.105), "right": (.01, .79), "top": (.01, .32), "front": (.01, .01), "back": (.51, .01), "wing": (1.0, .5)}
WING = lambda c: c.y > .352 and c.z > .262
BOOT = lambda c: c.y > .35 and .15 < c.z < .25 and abs(c.x) < .13   # painted all over, under its lip too


def uv_of(view, p):
    u, v = VIEWS[view]
    if view == "left": a, b = p.y+.491, p.z          # as seen from outside, never mirrored
    elif view == "right": a, b = .491-p.y, p.z
    elif view == "top": a, b = p.y+.491, .246-p.x
    elif view == "front": a, b = p.x+.246, p.z
    elif view == "back": a, b = .246-p.x, p.z
    else: a, b = p.y-.30, .22-p.x
    return (u+a)/UNIT, (v+b)/UNIT


def view_of(f):
    n, c = f.normal, f.calc_center_median()
    if WING(c): return "wing"
    if BOOT(c) and n.y > -.2 and n.z < .5: return "back"
    if n.z < -.55 or (n.z < -.2 and c.z < .03): return None
    s = {"left": n.x, "right": -n.x, "front": -n.y*(1 if c.y < -.3 else .2), "back": n.y*(1 if c.y > .3 else .2), "top": n.z*1.05}
    return max(s, key=s.get)


def load(o_name="Body"):
    bpy.ops.import_scene.gltf(filepath=SRC); o = [o for o in bpy.data.objects if o.type == "MESH"][0]
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(o.data); bm.free()
    decimate(o, 500000); o.name = o_name; return o


def decimate(o, n):
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1, n/len(o.data.polygons)); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d")


def debadge(bm):
    """the letters off the boot: their patch is cut out, side walls and all, and
    filled with a smooth surface that carries on from the boot round it"""
    box = lambda c, m=0: abs(c.x) < .053+m and .1975-m*.13 < c.z < .2425+m*.13 and c.y > .37
    ring = [v.co.copy() for v in bm.verts if box(v.co, .015) and not box(v.co)]
    cut = {f for f in bm.faces if box(f.calc_center_median())}
    edges = [e for e in {e for f in cut for e in f.edges} if len(e.link_faces) == 2 and sum(f in cut for f in e.link_faces) == 1]
    bmesh.ops.delete(bm, geom=list(cut), context="FACES")
    rim = list({v for e in edges for v in e.verts}); at = {v: i for i, v in enumerate(rim)}
    # a thin plate through the boot round the hole
    ring = np.array(ring + [v.co for v in rim]); ring = ring[::max(1, len(ring)//900)]; P = ring[:, [0, 2]]*20
    def K(a, b): r = ((a[:, None]-b[None])**2).sum(2); return .5*r*np.log(r+1e-12)
    one = lambda q: np.c_[np.ones(len(q)), q]; n = len(P)
    w = np.linalg.solve(np.block([[K(P, P)+np.eye(n)*1e-3, one(P)], [one(P).T, np.zeros((3, 3))]]), np.r_[ring[:, 1], 0, 0, 0])
    edge = np.array([(v.co.x, v.co.z) for v in rim])
    grid = np.array([(x, z) for x in np.arange(-.06, .06, .0015) for z in np.arange(.194, .246, .0015)])
    grid = grid[np.sqrt(((grid[:, None]-edge[None])**2).sum(2)).min(1) > .0008]
    pts, _, tris, who, *_ = delaunay_2d_cdt([Vector(q) for q in np.r_[edge, grid]], [tuple(at[v] for v in e.verts) for e in edges], [], 1, 1e-7)
    q = np.array([tuple(p) for p in pts])*20; y = K(q, P)@w[:n] + one(q)@w[n:]
    new = [rim[k[0]] if k and k[0] < len(rim) else bm.verts.new((p.x, h, p.y)) for p, h, k in zip(pts, y, who)]
    for t in tris:
        f = bm.faces.new([new[i] for i in t]); f.normal_update()
        if f.normal.y < 0: f.normal_flip()
    print("BADGE", len(edges), "round the hole,", len(tris), "faces in it")


def clean(o):
    """the wheels and the closed-in bottom out, the badge off the boot"""
    bm = bmesh.new(); bm.from_mesh(o.data)
    debadge(bm)
    bm.normal_update()
    def gone(f):
        c = f.calc_center_median()
        for y in (FRONT_Y, REAR_Y):
            if abs(c.x) > .10 and math.hypot(c.y-y, c.z-AXLE_Z) < TYRE_R: return True
        return f.normal.z < -.7 and c.z < .05 and abs(c.x) < .2 and -.40 < c.y < .46
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if gone(f)], context="FACES")
    # loose scraps
    seen, parts = set(), []
    for f in bm.faces:
        if f in seen: continue
        st, part = [f], []; seen.add(f)
        while st:
            g = st.pop(); part.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen: seen.add(h); st.append(h)
        parts.append(part)
    big = max(map(len, parts)); bmesh.ops.delete(bm, geom=[f for p in parts if len(p) < big*.01 for f in p], context="FACES")
    bm.to_mesh(o.data); bm.free(); print("CLEAN", len(o.data.polygons))


def layout(o):
    me = o.data; me.materials.clear()
    for n in ("FrontieLivery", "Underside"): me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update(); uv = bm.loops.layers.uv.verify(); views = {}
    for f in bm.faces: views[f] = view_of(f)
    # what another part of the body hides (the insides of the arches, the back
    # of the grille) isn't painted, or it would share the paint in front of it
    out = {"left": Vector((1, 0, 0)), "right": Vector((-1, 0, 0)), "front": Vector((0, -1, 0)), "back": Vector((0, 1, 0)), "top": Vector((0, 0, 1))}
    bm.verts.index_update(); tree = BVHTree.FromPolygons([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces if views[f] != "wing"])
    hid = {}
    for f in bm.faces:
        if views[f] in out and not BOOT(f.calc_center_median()) and tree.ray_cast(f.calc_center_median()+f.normal*.0015+out[views[f]]*.002, out[views[f]])[0]: hid[f] = views[f]
    seen = set()           # (specks of a few faces don't count)
    for f in hid:
        if f in seen: continue
        st, part = [f], []; seen.add(f)
        while st:
            g = st.pop(); part.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h in hid and h not in seen: seen.add(h); st.append(h)
        if sum(g.calc_area() for g in part) > .0012:
            for g in part: views[g] = None
    for _ in range(3):     # lone faces join the view round them
        for f in bm.faces:
            around = [views[g] for e in f.edges for g in e.link_faces if g is not f]
            if len(around) == 3 and around.count(views[f]) == 0 and views[f] != "wing": views[f] = max(set(around), key=around.count)
    for f in bm.faces:
        v = views[f]; f.material_index = 0 if v else 1; f.smooth = True
        for l in f.loops: l[uv].uv = uv_of(v or "wing", l.vert.co)
    bm.to_mesh(me); bm.free()


def place(o):
    me = o.data
    for v in me.vertices:
        x, y, z = v.co; v.co = (FRONT_X-(y-FRONT_Y)*SCALE, x*WIDE, max((z-AXLE_Z)*SCALE+.032, .006))
    me.update()


def under(low):
    """what's seen under the body: arches, and a flat floor"""
    bm = bmesh.new()
    if low:
        for ax in (FRONT_X, FRONT_X-.257):
            for s in (1, -1):
                n = 10; ring = [(ax+.0405*math.cos(math.pi*i/n), .032+.0405*math.sin(math.pi*i/n)) for i in range(n+1)]; ring = [(ring[0][0], .03)] + ring + [(ring[-1][0], .03)]
                a = [bm.verts.new((x, s*.092, z)) for x, z in ring]; b = [bm.verts.new((x, s*.055, z)) for x, z in ring]
                for i in range(len(ring)-1): bm.faces.new((a[i], a[i+1], b[i+1], b[i])[::s])
                bm.faces.new(b[::s])
    for x0, x1, w in ((FRONT_X-.257+.042, FRONT_X-.042, .082), (FRONT_X-.045, FRONT_X+.085, .054), (FRONT_X-.257-.036, FRONT_X-.257+.045, .054)):
        v = [bm.verts.new((x, y, z)) for z in (.006, .0085) for x, y in ((x0, -w), (x1, -w), (x1, w), (x0, w))]
        for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): bm.faces.new([v[i] for i in f])
    me = bpy.data.meshes.new("Floor"); bm.to_mesh(me); bm.free(); me.materials.append(bpy.data.materials["Underside"]); o = bpy.data.objects.new("Floor", me); bpy.context.scene.collection.objects.link(o); return o


bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(OUT, exist_ok=True)
if not PACK:
    cache = OUT + "/shell.blend"
    o = load(); clean(o); layout(o)
    bpy.ops.wm.save_as_mainfile(filepath=cache)
    # where each spot of the sheet is on the car, and how shaded it is
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.render.bake.margin = 12
    sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = .035
    m = bpy.data.materials["FrontieLivery"]; m.use_nodes = True; node = m.node_tree.nodes.new("ShaderNodeTexImage"); m.node_tree.nodes.active = node
    bpy.data.materials["Underside"].use_nodes = True
    spare = bpy.data.images.new("spare", 16, 16); u = bpy.data.materials["Underside"].node_tree.nodes.new("ShaderNodeTexImage"); u.image = spare; bpy.data.materials["Underside"].node_tree.nodes.active = u
    for kind, size in (("POSITION", 2048), ("AO", 2048)):
        im = bpy.data.images.new(kind, size, size, float_buffer=True, is_data=True); node.image = im
        sc.cycles.samples = 1 if kind == "POSITION" else 24     # (positions come out added up over the samples)
        bpy.ops.object.bake(type=kind); a = np.empty(size*size*4, np.float32); im.pixels.foreach_get(a); np.save(f"{OUT}/{kind.lower()}.npy", a.reshape(size, size, 4)[..., :3].astype(np.float16))
        print("BAKED", kind)
else:
    for name, faces in (("frontie_car_hi", HI), ("frontie_car", LO)):
        bpy.ops.wm.open_mainfile(filepath=OUT + "/shell.blend"); o = bpy.data.objects["Body"]
        # (decimated as one piece, then laid out again: the views come from the shape)
        while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
        decimate(o, faces); layout(o); place(o); m = bpy.data.materials["FrontieLivery"]; m.use_nodes = True; bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = .32; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(OUT + "/frontie_blaze.jpg"); t.image.name = "frontie_body"
        m.node_tree.links.new(t.outputs[0], bsdf.inputs["Base Color"])
        d = bpy.data.materials["Underside"]; d.use_nodes = True; d.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.012, .012, .013, 1); d.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .8; d.use_backface_culling = False
        fl = under(name == "frontie_car"); bpy.ops.object.select_all(action="DESELECT")
        if name == "frontie_car": o.select_set(True); fl.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.join()
        o.name = "Body"; o.data.name = name
        for n, x, y in (("WheelFR", FRONT_X, -.0785), ("WheelFL", FRONT_X, .0785), ("WheelRR", FRONT_X-.257, -.081), ("WheelRL", FRONT_X-.257, .081)):
            e = bpy.data.objects.new(n, None); e.location = (x, y, .032); bpy.context.scene.collection.objects.link(e)
        for i in bpy.data.objects: i.select_set(i.type in ("MESH", "EMPTY"))
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
        c = [v.co for v in o.data.vertices]; print("MODEL", name, len(o.data.polygons), [round(min(p[i] for p in c), 3) for i in range(3)], [round(max(p[i] for p in c), 3) for i in range(3)])
