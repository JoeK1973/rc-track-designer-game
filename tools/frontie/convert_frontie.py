# Fits the front-wheel drive "frontie" hatchback shell (Joe's Tripo model, a
# plain unpainted shape) to the game.
#   blender -b --factory-startup --python tools/frontie/convert_frontie.py -- <source.glb> <out folder>
#   python tools/frontie/paint_frontie.py <out folder>       (numpy, pillow, opencv)
# then the first again with "pack" on the end. "again" lays the cleaned shape
# out and bakes it without needing the source. See README.md.
#
# Source frame (Tripo units): front -Y, left +X, up +Z.
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt


args = sys.argv[sys.argv.index("--")+1:]; SRC, OUT = args[0], args[1]; PACK, AGAIN = "pack" in args, "again" in args
FRONT_Y, REAR_Y, AXLE_Z, TYRE_R = -.2587, .3253, .0833, .0818   # the moulded wheels
SCALE = .257/(REAR_Y-FRONT_Y); WIDE = .400                       # to metres: along and up; across
FRONT_X = .13 - .257*.11    # the front axle, ahead of the centre of mass (car_setup.gd FWD_FRONT_WEIGHT)
HI, LO = 200000, 30000
UNIT = 1.42                 # the paint sheet is this many Tripo units square
# where each view sits on the sheet: left edge, bottom edge (units)
VIEWS = {"left": (.01, 1.105), "right": (.01, .79), "top": (.01, .29), "front": (.01, .01), "back": (.51, .01), "wing": (1.02, .5), "end_left": (1.02, .36), "end_right": (1.02, .25)}
WING = lambda c: (c.y > .352 and c.z > .262 and not (c.y < .380 and abs(c.x) < .097)) or (abs(c.x) > .185 and c.y > .26 and c.z > .25) or (abs(c.x) > .16 and c.y > .352 and c.z > .25)
NAMES = ("left", "right", "front", "back", "top", "wing", "end_left", "end_right")
# parts of the front and back that are painted from there whichever way they
# lean, as paint_frontie.py draws them: |x|, z
F = lambda *pts: [((750-px)*.54/1500, .15+(472-py)*.54/1500) for px, py in pts]
GRILLES = [F((790, 510), (462, 497), (484, 556), (520, 624), (790, 626)), F((252, 631), (496, 646), (536, 706), (496, 749), (258, 711)), F((790, 631), (504, 632), (536, 698), (790, 698))]
LAMPS = F((214, 447), (446, 492), (496, 562), (392, 556), (252, 512)); TAILS = F((291, 218), (412, 198), (435, 260), (466, 332), (368, 315), (294, 280))


def uv_of(view, p):
    u, v = VIEWS[view]
    if view == "left": a, b = p.y+.491, p.z          # as seen from outside, never mirrored
    elif view == "right": a, b = .491-p.y, p.z
    elif view == "top": a, b = p.y+.491, .246-p.x
    elif view == "front": a, b = p.x+.246, p.z
    elif view == "back": a, b = .246-p.x, p.z
    elif view == "end_left": a, b = p.y-.25, p.z-.24     # the wing's end plates
    elif view == "end_right": a, b = .50-p.y, p.z-.24
    else: a, b = p.y-.25, .22-p.x
    return (u+a)/UNIT, (v+b)/UNIT


def inside(poly, a, b):
    hit = False
    for (x0, y0), (x1, y1) in zip(poly, poly[1:]+poly[:1]):
        if (y0 > b) != (y1 > b) and a < (x1-x0)*(b-y0)/(y1-y0)+x0: hit = not hit
    return hit


def fittings(co):
    """the body posts and their clips: what stands up off the bonnet, or out
    from the back bumper, round each post. They're black, and not on the sheet."""
    out = np.zeros(len(co), bool); x, y, z = co.T
    for sx in (1, -1):
        a, b = x-sx*.080, y+.3707; r = np.hypot(a, b); up = z > .150; ring = up & (r > .026) & (r < .060)
        q = lambda m: np.c_[np.ones(m.sum()), a[m], b[m], a[m]**2, a[m]*b[m], b[m]**2]; m = ring
        for _ in range(6):          # (a smooth surface through the bonnet round it, leaving out what isn't on it)
            w = np.linalg.lstsq(q(m), z[m], rcond=None)[0]; d = np.zeros(len(z)); near = up & (r < .060); d[near] = z[near]-q(near)@w; m = ring & (np.abs(d) < max(.0015, np.median(np.abs(d[m]))*2.5))
        out |= up & (((r < .046) & (d > .0032)) | ((r < .0115) & (d > -.002)))
        # the bumper's own line, just below the clip
        u = x*sx; row = (y > .43) & (z > .108) & (z < .1125) & (u > .06) & (u < .20); at = [k for k in np.arange(.065, .196, .01) if (row & (np.abs(u-k) < .006)).any()]; line = [np.percentile(y[row & (np.abs(u-k) < .006)], 97) for k in at]
        d = y-np.interp(u, at, line)+.2*(z-.110); box = (u > .092) & (u < .174) & (z > .1135) & (z < .1435)
        out |= (box & (d > .0045)) | ((np.hypot(u-.1345, z-.129) < .0112) & (d > -.003) & (y > .40))
    return out


def views_of(bm):
    """which view each face is painted from (-1: none), in whole panels with
    clean edges: how well each view sees a face is shared out between
    neighbours first, and scraps go to the panel round them"""
    bm.faces.ensure_lookup_table(); bm.faces.index_update(); bm.normal_update(); n = len(bm.faces)
    c = np.array([f.calc_center_median() for f in bm.faces]); nn = np.array([f.normal for f in bm.faces]); area = np.array([f.calc_area() for f in bm.faces])
    e = np.array([[f.index for f in g.link_faces] for g in bm.edges if len(g.link_faces) == 2]); ax = np.abs(c[:, 0]); y, z = c[:, 1], c[:, 2]
    s = np.stack([nn[:, 0], -nn[:, 0], -nn[:, 1]*np.where(y < -.3, 1, .2), nn[:, 1]*np.where(y > .3, 1, .2), nn[:, 2]*1.05], 1)
    side = np.where(c[:, 0] > 0, 0, 1); rows = np.arange(n)
    s[rows, side] += np.where((ax > .15) & (y > -.20) & (y < .27) & (z < .20), 1.5, 0)              # doors and sills, ledges and all
    s[rows, side] += np.where((ax > .105) & (y > -.21) & (y < .33) & (z > .16) & (z < .268), .45, 0)  # the side windows and their frames
    s[rows, 4] += np.where((np.hypot(ax-.080, y+.3707) < .05) & (z > .15), 1, 0)
    s[rows, 4] += np.where((y > -.46) & (y < -.21) & (z > .15) & (nn[:, 2] > .4), .9, 0)                 # the bonnet, creases and all
    s[rows, 3] += np.where((y > .42) & (z > .0985) & (z < .162) & (ax < .175), 1.2, 0)              # the back bumper, ledge and all
    pick = np.zeros(n, int)
    for i in np.nonzero((y < -.28) & (nn[:, 1] < .6))[0]:
        if inside(LAMPS, ax[i], z[i]) or any(inside(g, ax[i], z[i]) for g in GRILLES): pick[i] = 1
    for i in np.nonzero(y > .33)[0]:
        if inside(TAILS, ax[i], z[i]) or (.15 < z[i] < .245 and ax[i] < .13): pick[i] = 2
    s[pick == 1, 2] += 4; s[pick == 2, 3] += 4
    deg = np.bincount(e.ravel(), minlength=n)
    for _ in range(60):
        t = np.zeros_like(s)
        for k in range(5): t[:, k] = np.bincount(e[:, 0], s[e[:, 1], k], n)+np.bincount(e[:, 1], s[e[:, 0], k], n)
        s = .4*s+.6*t/np.maximum(deg, 1)[:, None]
    v = s.argmax(1)
    wing = np.array([WING(Vector(q)) for q in c]); v[wing] = 5; plate = wing & (ax > .17) & (np.abs(nn[:, 0]) > .55); v[plate] = np.where(c[plate, 0] > 0, 6, 7)
    # no paint: posts, clips, the bottom, and the torn scraps below the back bumper
    post = fittings(c); none = post | ((nn[:, 2] < -.55) & (v < 5) & (z < .20)) | ((nn[:, 2] < -.2) & (z < .03)) | ((y > .36) & (z < .0985) & (ax < .172))
    never = post | ((np.abs(y-FRONT_Y) < .068) & (z < .036) & (ax > .10))      # (nor the strip left under each front wheel)
    v[none | never] = -1
    def parts(v):
        label = np.arange(n); same = e[v[e[:, 0]] == v[e[:, 1]]]
        while True:
            m = np.minimum(label[same[:, 0]], label[same[:, 1]]); new = label.copy(); np.minimum.at(new, same[:, 0], m); np.minimum.at(new, same[:, 1], m); new = new[new]
            if (new == label).all(): return label
            label = new
    # what another part of the body hides isn't painted, or it would share the paint in front of it
    out = [Vector(q) for q in ((1, 0, 0), (-1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, 1))]
    bm.verts.index_update(); tree = BVHTree.FromPolygons([q.co.copy() for q in bm.verts], [[q.index for q in f.verts] for f in bm.faces if v[f.index] < 5 and not post[f.index]])
    hid = np.zeros(n, bool)
    for f in bm.faces:
        i = f.index
        if 0 <= v[i] < 5 and pick[i] == 0: hid[i] = tree.ray_cast(f.calc_center_median()+f.normal*.0015+out[v[i]]*.002, out[v[i]])[0] is not None
    w = np.where(hid, v+10, v); lab = parts(w); size = np.bincount(lab, area, n)
    v[hid & (size[lab] > .0012)] = -1
    for _ in range(12):        # scraps join the panel they share most edge with
        lab = parts(v); size = np.bincount(lab, area, n); small = (size[lab] < np.where(wing, .0012, .0045)) & ~post
        a, b = e[:, 0], e[:, 1]; cut = (lab[a] != lab[b]) & ~post[a] & ~post[b]; a, b = np.r_[a[cut], b[cut]], np.r_[b[cut], a[cut]]; m = small[a] & (size[lab[b]] > size[lab[a]]) & (wing[a] == wing[b])
        if not m.any(): break
        votes = {}
        for q, r in zip(lab[a[m]], v[b[m]]): d = votes.setdefault(q, {}); d[r] = d.get(r, 0)+(1 if r >= 0 else .5)
        new = v.copy(); order = np.argsort(lab); at = lab[order]
        for q, d in votes.items(): k = order[np.searchsorted(at, q):np.searchsorted(at, q, "right")]; new[k] = max(d, key=d.get)
        new[never] = -1; v = new
    lab = parts(v); size = np.bincount(lab, area, n); v[(size[lab] < .0008)] = -1      # (what's left is loose)
    print("VIEWS", {m: int((v == k).sum()) for k, m in enumerate(NAMES)}, "posts", int(post.sum()), "none", int((v < 0).sum())); return v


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


def layout(o, like=None):
    """lays the body out on the sheet; a lighter copy, as the full one (like) is"""
    me = o.data; me.materials.clear()
    for n in ("FrontieLivery", "Underside"): me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
    if like is None: views = views_of(bm)
    else:
        tree, normals, known = like; views = []
        for f in bm.faces:
            near = [q for q in tree.find_nearest_range(f.calc_center_median(), .004) if normals[q[2]].dot(f.normal) > .3] or [tree.find_nearest(f.calc_center_median())]
            views.append(known[min(near, key=lambda q: q[3])[2]])
    uv = bm.loops.layers.uv.verify(); keep = bm.faces.layers.int.get("view") or bm.faces.layers.int.new("view")
    for f, v in zip(bm.faces, views):
        f.material_index = 0 if v >= 0 else 1; f.smooth = True; f[keep] = int(v)
        for l in f.loops: l[uv].uv = uv_of(NAMES[v], l.vert.co)
    bm.to_mesh(me); bm.free()


def layout_of(o):
    me = o.data; return BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons]), [p.normal.copy() for p in me.polygons], [d.value for d in me.attributes["view"].data]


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
    if AGAIN: bpy.ops.wm.open_mainfile(filepath=cache); o = bpy.data.objects["Body"]     # (the shape as it was)
    else: o = load(); clean(o)
    layout(o)
    if "stop" in args: bpy.ops.wm.save_as_mainfile(filepath=OUT+"/try.blend"); sys.exit()
    bpy.ops.wm.save_as_mainfile(filepath=cache)
    # where each spot of the sheet is on the car, and how shaded it is
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.render.bake.margin = 12
    sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = .035
    m = bpy.data.materials["FrontieLivery"]; m.use_nodes = True; node = m.node_tree.nodes.new("ShaderNodeTexImage"); m.node_tree.nodes.active = node
    bpy.data.materials["Underside"].use_nodes = True
    spare = bpy.data.images.new("spare", 16, 16); u = bpy.data.materials["Underside"].node_tree.nodes.new("ShaderNodeTexImage"); u.image = spare; bpy.data.materials["Underside"].node_tree.nodes.active = u
    for kind, size in (("POSITION", 2048), ("AO", 2048)):
        im = bpy.data.images.new(kind, size, size, float_buffer=True, is_data=True); node.image = im
        sc.cycles.samples = 1 if kind == "POSITION" else 128     # (positions come out added up over the samples)
        bpy.ops.object.bake(type=kind); a = np.empty(size*size*4, np.float32); im.pixels.foreach_get(a); np.save(f"{OUT}/{kind.lower()}.npy", a.reshape(size, size, 4)[..., :3].astype(np.float16))
        print("BAKED", kind)
else:
    for name, faces in (("frontie_car_hi", HI), ("frontie_car", LO)):
        bpy.ops.wm.open_mainfile(filepath=OUT + "/shell.blend"); o = bpy.data.objects["Body"]
        # (decimated as one piece, then laid out again: the views come from the shape)
        while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
        like = layout_of(o); decimate(o, faces); layout(o, like); place(o); m = bpy.data.materials["FrontieLivery"]; m.use_nodes = True; bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = .32; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(OUT + "/frontie_blaze.jpg"); t.image.name = "frontie_body"
        m.node_tree.links.new(t.outputs[0], bsdf.inputs["Base Color"])
        d = bpy.data.materials["Underside"]; d.use_nodes = True; d.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.0025, .0025, .0027, 1); d.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .8; d.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = .12; d.use_backface_culling = False
        fl = under(name == "frontie_car"); bpy.ops.object.select_all(action="DESELECT")
        if name == "frontie_car": o.select_set(True); fl.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.join()
        o.name = "Body"; o.data.name = name
        for n, x, y in (("WheelFR", FRONT_X, -.0785), ("WheelFL", FRONT_X, .0785), ("WheelRR", FRONT_X-.257, -.081), ("WheelRL", FRONT_X-.257, .081)):
            e = bpy.data.objects.new(n, None); e.location = (x, y, .032); bpy.context.scene.collection.objects.link(e)
        for i in bpy.data.objects: i.select_set(i.type in ("MESH", "EMPTY"))
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
        c = [v.co for v in o.data.vertices]; print("MODEL", name, len(o.data.polygons), [round(min(p[i] for p in c), 3) for i in range(3)], [round(max(p[i] for p in c), 3) for i in range(3)])
