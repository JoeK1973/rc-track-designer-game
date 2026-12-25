# Builds the 1:10 F1 car's chassis: our own design of the usual kind (a narrow
# carbon plate, a pod at the back held by a long centre shock, a solid axle).
#   blender -b --factory-startup -P tools/f1/build_f1_chassis.py -- <out.glb>
# The shapes (prism, lathe, rod, ...) are the MTC chassis builder's.
# Millimetres: x forward (0 = middle of the wheelbase), y left, z up from the ground.
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); TARGET = os.path.abspath(sys.argv[sys.argv.index("--")+1]); sys.argv = sys.argv[:sys.argv.index("--")] + ["--", ".", "level=car"]
__file__ = os.path.join(HERE, "..", "mtc", "build_mtc_chassis.py")
exec(open(__file__).read().split("\ndef chassis():")[0])
import bmesh
AXLE, HUB_F, HUB_R, KING_F, KING_R, SHIFT_CAR, ARM = 130., 30.5, 32.3, 66., 62., 18.2, 28.7
mat("red", (.62, .02, .015), .35, .2); mat("purple", (.16, .05, .3), .32, .85); mat("wire", (.02, .02, .022), .5); mat("gear", (.035, .035, .038), .5)
GLOSSY = ("steel", "alloy", "can", "dark_steel", "purple")

def top_screw(x, y, z, r=2.5): cyl("steel", (x, y, z), (x, y, z+1.5), r, 12); cyl("dark_steel", (x, y, z+1.5), (x, y, z+1.52), r*.5, 6)
def post(x, y, z0, z1, m="alloy"): cyl("dark_steel" if m == "alloy" else m, (x, y, z0), (x, y, z1), 2.9, 12)

def plates():
    group("chassis")
    half = [(152, 9), (146, 14), (122, 20), (104, 17), (84, 15), (66, 20), (48, 36), (34, 54), (16, 62), (-70, 63), (-82, 57), (-86, 30), (-80, 18)]
    holes = [rounded(h, 2.5, 2) for h in ([(94, -5), (112, -5), (112, 5), (94, 5)], [(52, 22), (62, 14), (48, 14), (36, 34)], [(52, -22), (62, -14), (48, -14), (36, -34)])]
    holes += [slot(-60, -34, s*56.5, 2.2) for s in (1, -1)] + [slot(-10, 12, s*55, 2.2) for s in (1, -1)]
    prism("carbon", rounded(mirrored(half), 6, 3), holes, 4.8, 7.3)
    prism("carbon", rounded(mirrored([(214, 7), (196, 10), (150, 12), (128, 11)]), 3, 2), [slot(166, 188, 0, 3)], 7.3, 9.6)      # out to the front wing
    for x, y in ((206, 0), (196, 0), (154, 6), (154, -6)): top_screw(x, y, 9.6)
    # the upper deck, along the middle
    deck = rounded(mirrored([(108, 6), (100, 9), (88, 9), (78, 5.5), (30, 5.5), (18, 9), (2, 9)]), 3, 2)
    prism("carbon", deck, [slot(40, 68, 0, 2.2)], 35, 37)
    for x, y in ((96, 5), (96, -5), (10, 5.5), (10, -5.5)): post(x, y, 7.3, 35); top_screw(x, y, 37)
    # the bridge over the battery that carries the body posts
    br = rounded(mirrored([(-13, 10), (-15, 34), (-13, 54), (-26, 54), (-28, 34), (-22, 10)]), 4, 2)
    prism("carbon", br, [], 33.5, 35.8)
    for s in (1, -1):
        post(-17, s*51.4, 7.3, 33.5); post(-23.5, s*51.4, 7.3, 33.5); top_screw(-17, s*51.4, 35.8); top_screw(-23.5, s*51.4, 35.8)
        cyl("purple", (-20.2, s*42.4, 35.8), (-20.2, s*42.4, 42), 2.4, 14)

def front():
    group("front")
    box("plastic", 113, 147, -10.5, 10.5, 7.3, 34, 3); box("plastic", 118, 142, -14, 14, 12, 30, 2)
    prism("carbon", rounded(mirrored([(150, 6), (143, 13), (117, 13), (110, 6)]), 3, 2), [slot(126, 134, 0, 2.4)], 34, 36.2)
    for x in (120, 140):
        for y in (9, -9): top_screw(x, y, 36.2)
    for y in (0,): cyl("purple", (171, 0, 9.6), (171, 0, 40), 2.4, 14); cyl("plastic", (171, 0, 9.6), (171, 0, 16), 5, 14)
def front_arm():
    """left: a carbon arm below, a broad flat one above"""
    group("front")
    prism("carbon", rounded([(114, 12), (149, 12), (146, 24), (137, 62), (134, 71), (126, 71), (123, 62), (117, 24)], 3, 2), [rounded([(122, 22), (140, 22), (133, 54), (127, 54)], 2, 2)], 12.4, 14.8)
    prism("carbon", rounded([(84, 13), (92, 13), (125, 52), (120, 57)], 2, 2), [], 9.6, 12)            # the stay back to the plate
    top_screw(89, 15.5, 12); top_screw(130, 66, 14.8, 3); top_screw(142, 17, 14.8); top_screw(121, 17, 14.8)
    up = [(147, 11.5), (149, 20), (140, 60), (136, 71), (124, 71), (119, 60), (106, 24), (110, 11.5)]
    m = T(0, 11, 36) @ R(-2.5, 'X') @ T(0, -11, 0)
    prism("plastic", rounded(up, 3, 2), [], -1.6, 1.4, m); prism("plastic", rounded([(140, 18), (143, 26), (136, 58), (130, 60), (130, 30), (134, 18)], 2, 2), [], 1.4, 3.4, m)
    prism("plastic", rounded([(114, 18), (124, 18), (125, 56), (121, 56), (112, 28)], 2, 2), [], 1.4, 3., m)
def front_hub():
    group("HubFL"); y = KING_F
    box("plastic", 123, 137, y-5.5, y+6, 16, 33, 2); cyl("steel", (130, y, 12), (130, y, 38), 1.7, 10); cyl("dark_steel", (130, y+6, HUB_F), (130, y+13, HUB_F), 4.2, 14); cyl("steel", (130, y+13, HUB_F), (130, y+17, HUB_F), 2.4, 10)
    prism("plastic", around((126, y-1, 4.5), (AXLE-ARM, y-1, 3.6)) if ARC else [(126, y-5), (126, y+3), (AXLE-ARM-3, y+2), (AXLE-ARM-3, y-4)], [], 20, 23.4); ball("dark_steel", (AXLE-ARM, y-1, 25.6), 2.4, 10)
def steering():
    group("servo"); box("case", 66, 100, -9.5, 9.5, 9, 27, 1); box("label", 72, 90, -9.6, 9.6, 13, 22); cyl("alloy", (93, 0, 27), (93, 0, 30), 5, 16)
    box("plastic", 62, 66, -8, 8, 7.3, 24); box("plastic", 100, 104, -8, 8, 7.3, 24)
    group("SteerLink"); box("plastic", 90, 104, -4, 4, 30, 32.4, 1)
    for s in (1, -1): ball("steel", (AXLE-ARM, s*3, 30), 2.3, 10); rod((AXLE-ARM, s*4, 29.4), (AXLE-ARM, s*(KING_F-2.5), 25.8), 12, 12)
def electrics():
    group("battery"); box("battery", -62, -8, -47, 47, 7.3, 25, 2.5); box("label", -52, -40, 8, 42, 25, 25.1); box("label", -28, -16, -42, -8, 25, 25.1)
    for y in (-30, 30): box("strap", -66, -4, y-4, y+4, 25.2, 25.9); box("strap", -4.6, -4, y-4, y+4, 7.3, 25.9); box("strap", -66, -65.4, y-4, y+4, 7.3, 25.9)
    cyl("steel", (-56, 38, 25), (-56, 38, 28), 2, 10); cyl("red", (-56, 38, 28), (-56, 38, 33), 5, 16); cyl("steel", (-56, -38, 25), (-56, -38, 28), 2, 10); cyl("wire", (-56, -38, 28), (-56, -38, 33), 5, 16)
    group("esc"); box("case", 20, 52, -44, -14, 7.3, 20, 1.5)
    for i in range(7): box("dark_steel", 22+i*4.2, 24+i*4.2, -42, -16, 20, 24.5)
    group("receiver"); box("case", 22, 48, 16, 40, 7.3, 21, 1.5); box("label", 25, 45, 19, 37, 21, 21.1)
    group("wires")
    for i in range(3): o = i*4.4; sweep("wire", [(22, -34+o, 17), (12, -32+o, 27), (-6, -24+o*.7, 40.6), (-40, -16+o*.5, 41.5), (-72, -17+o*.8, 39), (-88, -14+o*1.6, 36)], 1.7, 7)
    sweep("red", [(22, -42, 15), (8, -30, 30), (-4, 6, 33), (-34, 24, 38), (-52, 34, 36), (-56, 38, 32)], 1.7, 7); sweep("wire", [(22, -44, 13), (6, -47, 28), (-30, -46, 33), (-56, -38, 32)], 1.7, 7)
    sweep("wire", [(26, 28, 19), (40, 12, 30), (70, 7, 31), (84, 6, 26)], .9, 6)
def shock():
    group("shock"); a, b = Vector((8, 0, 41.5)), Vector((-96, 0, 42.5)); m, L = aim(a, b)
    box("plastic", 4, 14, -4, 4, 37, 40); ball("steel", a, 3.4, 10); ball("steel", b, 3.4, 10); rod(a, a.lerp(b, .3), 10, 2)
    lathe("dark_steel", [(0, L*.36), (4.2, L*.36), (4.2, L*.86), (2.6, L*.9), (0, L*.9)], m, 20); lathe("dark_steel", [(3, L*.33), (6.2, L*.33), (6.2, L*.36), (3, L*.36)], m, 20); lathe("purple", [(3, L*.72), (6.4, L*.72), (6.4, L*.78), (3, L*.78)], m, 20)
    n = 6; pts = [m @ Vector((5.4*math.cos(t), 5.4*math.sin(t), L*(.365+.35*k/(n*9)))) for k in range(n*9+1) for t in (2*math.pi*k/9,)]; sweep("red", pts, .95, 6)
    rod(b, a.lerp(b, .9), 6, 2)
def pod():
    group("pod"); x = -AXLE
    prism("carbon", rounded(mirrored([(-92, 20), (-96, 36), (-148, 36), (-151, 30)]), 4, 2), [slot(-140, -124, s*20, 4) for s in (1, -1)] + [rounded([(-118, -14), (-104, -14), (-104, 14), (-118, 14)], 2, 2)], 5.4, 7.8)
    for s in (1, -1):
        m = T(0, s*34, 0) @ XZ
        prism("dark_steel", rounded([(-150, 7.8), (-94, 7.8), (-94, 22), (-100, 40), (-112, 42), (-120, 36), (-122, 44), (-138, 44), (-150, 34)], 4, 2), [disc(x, HUB_R, 5.6, 16), rounded([(-108, 13), (-100, 13), (-103, 28), (-112, 30)], 2, 2)], -2, 2, m)
        tube("steel", (x, s*31.6, HUB_R), (x, s*36.6, HUB_R), 5.6, 3.2, 18)
        for q in (-144, -100): cyl("steel", (q, s*36, 12), (q, s*37.4, 12), 2.4, 10)
        # the links that carry the pod
        rod((-72, s*50, 10.5), (-118, s*41, 11.5), 11, 11); top_screw(-72, s*50, 7.3, 3); cyl("steel", (-118, s*36, 11.5), (-118, s*42, 11.5), 1.6, 8)
        # damper tubes
        cyl("dark_steel", (-84, s*14, 34), (-84, s*31, 32), 3.3, 14); cyl("steel", (-84, s*31, 32), (-84, s*45, 30.4), 1.7, 10); ball("plastic", (-84, s*46, 30.4), 3.2, 10); post(-84, s*46, 7.3, 28)
    box("carbon", -114, -94, -34, 34, 40, 42.2, 2); box("plastic", -100, -92, -5, 5, 38, 45, 1); box("plastic", -88, -80, -14, 14, 30, 38, 1.5)
    for y in (28, -28): top_screw(-104, y, 42.2)
    # motor, gears and axle
    mx, mz = -106., 26.
    lathe("can", [(0, -26), (15, -26), (17.4, -24), (17.4, 12), (15.5, 14), (0, 14)], T(mx, 0, mz) @ R(-90, 'X'), 32); lathe("case", [(15.6, 14), (17.4, 14), (17.4, 25), (14, 28), (0, 28)], T(mx, 0, mz) @ R(-90, 'X'), 32)
    for i in range(3): cyl("steel", (mx+10, -4+i*9-6, mz+13), (mx+12.5, -4+i*9-6, mz+16.4), 2.1, 8)
    cyl("steel", (mx, -26, mz), (mx, -42, mz), 1.6, 8); n = 72; g = [((19.4 if k % 4 < 2 else 18.)*math.cos(2*math.pi*k/n), (19.4 if k % 4 < 2 else 18.)*math.sin(2*math.pi*k/n)) for k in range(n)]
    prism("gear", g, [disc(0, 0, 4, 14)] + [disc(12*math.cos(a), 12*math.sin(a), 3.2, 8) for a in (i*math.pi/3 for i in range(6))], -2, 2, T(x, -40.5, HUB_R) @ R(90, 'X')); lathe("dark_steel", [(1.6, 38), (5.6, 38), (5.6, 43), (1.6, 43)], T(mx, 0, mz) @ R(90, 'X'), 16)
    lathe("purple", [(3, 42.6), (9, 42.6), (9, 45), (3, 46)], T(x, 0, HUB_R) @ R(90, 'X'), 20)
    cyl("steel", (x, -79, HUB_R), (x, 79, HUB_R), 3.1, 16)
    # the plate across the back, and what holds the wing
    box("plastic", -154.5, -150, -39, 39, 11, 41, 0); box("plastic", -156, -150, -36, 36, 22, 28)
    for y in (-35, 35):
        for z in (15, 37): cyl("steel", (-154.5, y, z), (-156.2, y, z), 2.6, 10)
    box("plastic", -172, -150, -8.5, 8.5, 38.5, 44.5, 1.5)
    for s in (1, -1): cyl("steel", (-164, s*8.5, 41.5), (-164, s*10, 41.5), 2.2, 10)
def rear_hub():
    group("HubRL"); lathe("dark_steel", [(3.1, 43.5), (9.6, 43.5), (9.6, 49), (6.2, 52), (6.2, 58), (3.1, 58)], T(-AXLE, 0, HUB_R) @ R(-90, 'X'), 24); cyl("steel", (-AXLE-9.6, 46, HUB_R), (-AXLE-10.4, 46, HUB_R), 1.6, 8)
ARC = True
plates(); front(); both(front_arm); steering(); electrics(); shock(); pod()
front_hub(); rear_hub()
for g, h in (("HubFL", "HubFR"), ("HubRL", "HubRR")):
    for (n, m), p in list(GROUPS.items()):
        if n == g: q = GROUPS.setdefault((h, m), Part()); q.add([(v.x, -v.y, v.z) for v in p.v], [list(reversed(f)) for f in p.f])

# ---------------------------------------------------------------- one mesh a node, colours on the corners
LIFT = {"carbon": (.03, .03, .032), "plastic": (.02, .02, .022), "case": (.026, .026, .029)}
mat("tc_paint", (1, 1, 1), .5); mat("tc_metal", (1, 1, 1), .35, .85); nodes = {}; total = 0
for (g, m), p in GROUPS.items(): nodes.setdefault(g if g.startswith("Hub") or g == "SteerLink" else "Chassis", []).append((m, p))
for g, ps in nodes.items():
    v, fs, cols, mi = [], [], [], []
    for m, p in ps:
        o = len(v); v += [((q.x+SHIFT_CAR)*.001, q.y*.001, q.z*.001) for q in p.v]; fs += [[o+i for i in f] for f in p.f]
        cols += [LIFT.get(m, tuple(MATS[m].diffuse_color)[:3])]*len(p.f); mi += [int(m in GLOSSY)]*len(p.f)
    me = bpy.data.meshes.new(g); me.from_pydata(v, [], fs)
    for k in ("tc_paint", "tc_metal"): me.materials.append(MATS[k])
    me.polygons.foreach_set("material_index", mi); ca = me.color_attributes.new("Color", 'FLOAT_COLOR', 'CORNER')
    for pl, col in zip(me.polygons, cols):
        for k in pl.loop_indices: ca.data[k].color = (*col, 1)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); bmesh.ops.dissolve_degenerate(b, edges=b.edges, dist=1e-6); b.to_mesh(me); b.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(50)); o = bpy.data.objects.new(g, me); scene.collection.objects.link(o); me.calc_loop_triangles(); total += len(me.loop_triangles); print("NODE", g, len(me.loop_triangles))
print("TRIANGLES", total)
bpy.ops.export_scene.gltf(filepath=TARGET, export_format='GLB', export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)
