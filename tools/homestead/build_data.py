"""Homestead's driving data, from shape.py: track.json, height.bin, surface.bin and field.bin in tracks/homestead/.

    python tools/homestead/build_data.py       (numpy, opencv, shapely)
"""
import json, os
import numpy as np, cv2
from shape import *

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "tracks", "homestead")
GRID = 0.05
FINE = 5
NX, NY = round(SIZE[0] / GRID), round(SIZE[1] / GRID)
STEP = GRID / FINE


def cells(points):
    return np.round((at(points) / STEP + FINE // 2) * 16).astype(np.int32)


def filled(points):
    m = np.zeros((NY * FINE, NX * FINE), np.uint8)
    cv2.fillPoly(m, [cells(points)], 1, shift=4)
    return m


def main():
    os.makedirs(OUT, exist_ok=True)
    sample = lambda a: a[FINE // 2::FINE, FINE // 2::FINE]
    outside, inside = lap_edges()
    lap = filled(outside) & (1 - filled(inside))
    d = lambda m: cv2.distanceTransform(m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
    field = np.where(lap > 0, d(lap) - 0.5, 0.5 - d(1 - lap)) * STEP
    np.zeros((NY, NX), "<f4").tofile(os.path.join(OUT, "height.bin"))
    sample(filled(PAD)).tofile(os.path.join(OUT, "surface.bin"))
    sample(field).astype("<f4").tofile(os.path.join(OUT, "field.bin"))
    r = lambda v: [round(float(x), 4) for x in v]
    walls = []
    def wall(points, radius, metres=False):
        p = np.asarray(points, float) if metres else at(points)
        walls.extend(r([*a, *b, radius]) for a, b in zip(p, p[1:]))
    for b in OUTER_BOARDS:
        wall(b, 0.04)
    for b in INNER_BOARDS:
        wall(b, 0.05)
    for b in HOSES:
        wall(b, 0.06)
    x0, y0, x1, y1 = STAND
    wall([(x0, y1), (x0, y0), (x1, y0), (x1, y1)], 0.1)
    for a, b, c, e in SHEDS:
        wall([(a, e), (a, b), (c, b), (c, e)], 0.1)
    # The chain-link fence, and the edge of what's mapped.
    e, s = at([(1031, 661)])[0]
    wall([(0.4, 0.4), (e, 0.4), (e, s), (0.4, s), (0.4, 0.4)], 0.1, True)
    ring = lambda P: [[round(float(x), 2), round(float(y), 2)] for x, y in at(P + [P[0]])]
    a, b = at(START)
    track = {
        "name": "Homestead RC Raceway",
        "outdoor": {"dir": "res://tracks/homestead", "glb": "homestead.glb", "glb_scale": 1.0, "glb_offset": [0.0, 0.0, 0.0], "grid": GRID, "nx": NX, "ny": NY, "kerb_bumps": False},
        "trackLength": SIZE[0], "trackWidth": SIZE[1], "club": "Homestead, Florida",
        "start_line": {"a": r(a), "b": r(b), "dir": 0.0},
        "start": {"pos": r(at([(792, 183)])[0]), "heading": 0.0}, "release_back": 0.0, "grid_ahead": False,
        "rostrum": {"pos": r(at([((x0 + x1) / 2, y0 + 5)])[0]), "facing": round(-np.pi / 2, 6), "deck": 2.44, "eye_raise": 0.0},
        "boards": {}, "grid": [r([*p, 0.0]) for p in at(BOXES)], "colliders": walls, "outline": [ring(OUTSIDE), ring(INSIDE)],
    }
    with open(os.path.join(OUT, "track.json"), "w", newline="\n") as f:
        json.dump(track, f)
    print("lap area %.0f m2, %d walls, straight %.1f m wide" % ((sample(lap) > 0).sum() * GRID ** 2, len(walls), (217 - 143) * PX))


if __name__ == "__main__":
    main()
