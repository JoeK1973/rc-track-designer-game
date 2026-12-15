"""Makes the folding pit table (1.8 x 0.75 m, 0.74 m high) that track
designers place round the hall, for the game and the website:

  blender --background --factory-startup --python tools/blender/make_pit_table.py -- out.glb
"""
import math
import sys

import bpy

LONG, DEEP, HIGH, THICK = 1.8, 0.75, 0.74, 0.042

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, colour, roughness, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Roughness"].default_value = roughness
    b.inputs["Metallic"].default_value = metallic
    return m


TOP = material("TableTop", (0.52, 0.52, 0.505), 0.5)
UNDER = material("TableUnder", (0.36, 0.36, 0.35), 0.65)
STEEL = material("TableSteel", (0.09, 0.095, 0.105), 0.42, 0.35)
RUBBER = material("TableRubber", (0.015, 0.015, 0.015), 0.85)


def link(name, data, mat):
    o = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(o)
    data.materials.append(mat)
    return o


def slab(name, long, deep, high, thick, radius, bevel, mat):
    """A rounded-corner board lying flat, its top at `high`."""
    pts = []
    for cx, cy, a0 in [(1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)]:
        for i in range(7):
            a = math.radians(a0 + 15 * i)
            pts.append((cx * (long / 2 - bevel - radius) + math.cos(a) * radius, cy * (deep / 2 - bevel - radius) + math.sin(a) * radius))
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions = "2D"
    c.fill_mode = "BOTH"
    c.extrude = thick / 2 - bevel
    c.bevel_depth = bevel
    c.bevel_resolution = 2
    s = c.splines.new("POLY")
    s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts):
        p.co = (*q, 0, 1)
    s.use_cyclic_u = True
    o = link(name, c, mat)
    o.location.z = high - thick / 2
    return o


def tube(name, points, radius, mat, bend=0.05):
    """A steel tube through the points, its corners rounded."""
    path = [points[0]]
    for a, b, c in zip(points, points[1:], points[2:]):
        for end, t in ((a, 1), (c, 0)):
            d = [e - m for e, m in zip(end, b)]
            size = math.sqrt(sum(v * v for v in d))
            near = tuple(m + v / size * min(bend, size / 2) for m, v in zip(b, d))
            if t:
                start = near
            else:
                for i in range(6):
                    u = i / 5
                    path.append(tuple((1 - u) ** 2 * s + 2 * u * (1 - u) * m + u * u * e for s, m, e in zip(start, b, near)))
    path.append(points[-1])
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = radius
    c.bevel_resolution = 2
    c.use_fill_caps = True
    s = c.splines.new("POLY")
    s.points.add(len(path) - 1)
    for p, q in zip(s.points, path):
        p.co = (*q, 1)
    return link(name, c, mat)


slab("Top", LONG, DEEP, HIGH, THICK, 0.055, 0.008, TOP)
slab("Under", LONG - 0.05, DEEP - 0.05, HIGH - THICK + 0.004, 0.012, 0.04, 0.003, UNDER)
below = HIGH - THICK - 0.02
# The frame under the top, all round.
for y in (-1, 1):
    tube("Rail", [(-0.74, y * 0.3, below), (0.74, y * 0.3, below)], 0.011, STEEL)
for side in (-1, 1):
    tube("End", [(side * 0.74, -0.3, below), (side * 0.74, 0.3, below)], 0.011, STEEL)
    # A leg frame: down from its hinge, out towards the end, then straight down.
    hinge, foot = side * 0.5, side * 0.7
    for y in (-1, 1):
        tube("Leg", [(hinge, y * 0.265, below), (foot, y * 0.265, 0.45), (foot, y * 0.3, 0.02)], 0.0135, STEEL, 0.07)
        tube("Foot", [(foot, y * 0.298, 0.045), (foot, y * 0.3, 0.0)], 0.018, RUBBER)
    tube("Hinge", [(hinge, -0.3, below), (hinge, 0.3, below)], 0.011, STEEL)
    tube("BarUp", [(foot, -0.265, 0.43), (foot, 0.265, 0.43)], 0.0115, STEEL)
    tube("BarLow", [(foot, -0.293, 0.1), (foot, 0.293, 0.1)], 0.0115, STEEL)
    # The folding stay, from the upper bar to the middle of the top.
    tube("Stay", [(foot, 0.0, 0.43), (side * 0.2, 0.0, below)], 0.008, STEEL)
    tube("StayEnd", [(side * 0.2, -0.3, below), (side * 0.2, 0.3, below)], 0.009, STEEL)

for o in list(bpy.context.collection.objects):
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
table = bpy.context.view_layer.objects.active
table.name = table.data.name = "PitTable"
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
print("PitTable", tuple(round(v, 3) for v in table.dimensions), len(table.data.polygons), "faces", sorted({round(v.co.z, 3) for v in table.data.vertices})[0])
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--") + 1], export_format="GLB", use_selection=True, export_texcoords=False)
