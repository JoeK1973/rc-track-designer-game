"""The driving data for TRC's two tracks, from shape.py, in tracks/trc_new/ and tracks/trc_old/.

    python tools/trc/build_data.py       (numpy, opencv, shapely)
"""
import json, os
import numpy as np, cv2
from shape import *

TRACKS = os.path.join(os.path.dirname(__file__), "..", "..", "tracks")
GRID, FINE = 0.05, 5
STEP = GRID / FINE


def make(t):
    nx, ny = round(t.SIZE[0] / GRID), round(t.SIZE[1] / GRID); out = os.path.join(TRACKS, t.folder); os.makedirs(out, exist_ok=True)
    def filled(poly):
        m = np.zeros((ny * FINE, nx * FINE), np.uint8)
        cv2.fillPoly(m, [np.round((np.array(poly.exterior.coords) / STEP + FINE // 2) * 16).astype(np.int32)], 1, shift=4); return m
    sample = lambda a: a[FINE // 2::FINE, FINE // 2::FINE]
    outside, inside = lap(t); ring = filled(outside) & (1 - filled(inside))
    d = lambda m: cv2.distanceTransform(m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
    field = np.where(ring > 0, d(ring) - .5, .5 - d(1 - ring)) * STEP
    np.zeros((ny, nx), "<f4").tofile(os.path.join(out, "height.bin")); np.ones((ny, nx), np.uint8).tofile(os.path.join(out, "surface.bin")); sample(field).astype("<f4").tofile(os.path.join(out, "field.bin"))
    r = lambda v: [round(float(x), 4) for x in v]; walls = []
    def wall(p, radius):
        walls.extend(r([*a, *b, radius]) for a, b in zip(p, p[1:]))
    for w in t.WALLS: wall(t.at(w), .04)
    for b in t.BATTENS: wall(t.at(b), .06)
    x0, y0, x1, y1 = stand(t)
    if t is New:
        wall(t.at(t.PIT_WALL), .05); wall(t.at([(22.5, 25.4), (22.5, 28.4), (40.9, 28.4), (40.9, 28.2)]), .04)
    e = np.array(t.SIZE) - .3; wall([(.3, .3), (e[0], .3), tuple(e), (.3, e[1]), (.3, .3)], .1)
    a, b, way, m = start(t); g = grid(t); loop = lambda p: [[round(float(x), 2), round(float(y), 2)] for x, y in p.simplify(.02).exterior.coords]
    track = {"name": t.name, "outdoor": {"dir": "res://tracks/" + t.folder, "glb": t.folder + ".glb", "glb_scale": 1.0, "glb_offset": [0.0, 0.0, 0.0], "grid": GRID, "nx": nx, "ny": ny, "kerb_bumps": False},
             "trackLength": t.SIZE[0], "trackWidth": t.SIZE[1], "club": "Tom Racing Circuit, Hong Kong", "start_line": {"a": r(a), "b": r(b), "dir": round(way, 6)}, "start": {"pos": r(m), "heading": round(way, 6)},
             "release_back": 0.0, "grid_ahead": False, "rostrum": {"pos": r([(x0 + x1) / 2, y1 - .3]), "facing": round(np.pi / 2, 6), "deck": t.DECK, "eye_raise": 0.0},
             "boards": {}, "grid": [r([*p, np.pi]) for p in g], "colliders": walls, "outline": [loop(outside), loop(inside)]}
    json.dump(track, open(os.path.join(out, "track.json"), "w", newline="\n"))
    at = lambda p: sample(field)[int(round(p[1] / GRID)), int(round(p[0] / GRID))]
    print(t.folder, "lap %.0f m2, %d walls, grid clear by %.2f m, start by %.2f" % ((sample(ring) > 0).sum() * GRID ** 2, len(walls), min(at(p) for p in g), at(m)))


if __name__ == "__main__":
    make(New); make(Old)
