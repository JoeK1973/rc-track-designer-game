# Step 1 of the MTC's second shell: the frontie's cleaned shape (shell.blend, see
# tools/frontie/convert_frontie.py), made lighter and sorted into its parts.
#   blender -b --factory-startup --python tools/mtc/shell2_cut.py -- <folder with shell.blend> <out folder>
import os, sys
at = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../frontie/convert_frontie.py")
FROM, TO = sys.argv[sys.argv.index("--")+1:][:2]
sys.argv = ["", "--", "", FROM]; exec(open(at, encoding="utf-8").read().split("bpy.ops.wm.read_factory_settings")[0])
PAINT, UNDER, POST, CLIP, WING_ = range(5)


def kinds(me):
    """what each face of the whole shape is"""
    n = len(me.polygons); view = np.array([d.value for d in me.attributes["view"].data]); c = np.empty(n*3); me.polygons.foreach_get("center", c); c = c.reshape(n, 3); x, y, z = c.T
    k = np.where(view >= 5, WING_, np.where(view < 0, UNDER, PAINT)); up = (z > .15) & (y < -.2); post = fittings(c)
    r = np.where(up, np.hypot(np.abs(x)-.080, y+.3707), np.hypot(np.abs(x)-.1345, z-.129)); k[post] = np.where(r[post] < .0135, POST, CLIP)
    # the ragged skirts round the posts are the body's: paint them as it is there
    for sx in (1, -1):
        a, b = x-sx*.080, y+.3707; q = lambda m: np.c_[np.ones(m.sum()), a[m], b[m], a[m]**2, a[m]*b[m], b[m]**2]; ring = up & (np.hypot(a, b) > .026) & (np.hypot(a, b) < .06) & ~post
        w = np.linalg.lstsq(q(ring), z[ring], rcond=None)[0]; near = post & up & (np.hypot(a, b) < .06); d = z[near]-q(near)@w; skirt = np.nonzero(near)[0][d < .0042]
        k[skirt] = PAINT; view[skirt] = 4
    return view, k


bpy.ops.wm.open_mainfile(filepath=FROM+"/shell.blend"); o = bpy.data.objects["Body"]
view, kind = kinds(o.data); print("KINDS", np.bincount(kind))
tree = BVHTree.FromPolygons([v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]); normals = [p.normal.copy() for p in o.data.polygons]
while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
for name, faces in (("hi", 130000), ("lo", 27000)):
    q = o.copy(); q.data = o.data.copy(); bpy.context.scene.collection.objects.link(q); decimate(q, faces); me = q.data
    v = np.array([p.co for p in me.vertices]); f, g = [], []
    for p in me.polygons:
        near = [t for t in tree.find_nearest_range(p.center, .004) if normals[t[2]].dot(p.normal) > .3] or [tree.find_nearest(p.center)]; i = min(near, key=lambda t: t[3])[2]
        for k in range(1, len(p.vertices)-1): f.append((p.vertices[0], p.vertices[k], p.vertices[k+1])); g.append((view[i], kind[i]))
    np.savez(f"{TO}/{name}.npz", v=v, f=np.array(f), view=np.array(g)[:, 0], kind=np.array(g)[:, 1]); print("CUT", name, len(f))
