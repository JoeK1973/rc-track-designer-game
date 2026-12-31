"""Hongyu's driving data, from shape.py: track.json, height.bin, surface.bin and field.bin in tracks/hongyu/.

    python tools/hongyu/build_data.py       (numpy, opencv, shapely)
"""
import json, os
import numpy as np, cv2
from shapely.geometry import LineString, Polygon
from shape import *

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "tracks", "hongyu")
GRID, FINE = 0.05, 4
KERB_WIDE, KERB_HIGH = 0.55, 0.025  # m, judged from photos beside 1:8 cars: rubber, sloping up from the track
STEP = GRID / FINE
NX, NY = round(SIZE[0] / GRID), round(SIZE[1] / GRID)
# The boxes painted down the main straight, pole first: 3.58 m from one to the next, in two rows (from a photo).
BOXES = [(43.1 + 3.57 * i, 10.55 if i % 2 == 0 else 13.45) for i in range(10)]
LINE_X = 41.4  # the timing line (a guess: just ahead of pole)


def filled(p):
    m = np.zeros((NY * FINE, NX * FINE), np.uint8); cv2.fillPoly(m, [np.round((np.asarray(p) / STEP + FINE // 2) * 16).astype(np.int32)], 1, shift=4); return m


def stand():
    """The drivers' stand's deck, over the pit lane's far side: x0, y0, x1, y1."""
    a, b = at([(STAND[0], 984), (STAND[1], 984)]); return float(a[0]), float(a[1]), float(b[0]), float(a[1]) + 3.2


def main():
    os.makedirs(OUT, exist_ok=True); sample = lambda a: a[FINE // 2::FINE, FINE // 2::FINE]
    outside, inside = lap_edges(); lap = filled(outside) & (1 - filled(inside)); d = lambda m: cv2.distanceTransform(m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE) * STEP
    field = np.where(lap > 0, d(lap) - STEP / 2, STEP / 2 - d(1 - lap))
    # The kerbs, up from the lap's edge and down again behind.
    near = np.ones_like(lap)
    for k in KERBS: cv2.polylines(near, [np.round((smooth(at(k)) / STEP + FINE // 2) * 16).astype(np.int32)], False, 0, 1, cv2.LINE_8, 4)
    out = d(1 - lap) * (lap == 0); kerb = (d(near) < KERB_WIDE) & (lap == 0) & (out < KERB_WIDE)
    high = KERB_HIGH * np.clip(np.minimum(out / .30, (KERB_WIDE - out) / .08), 0, 1) * np.clip((KERB_WIDE - d(near)) / .08, 0, 1) * kerb
    sample(cv2.blur(high.astype(np.float32), (FINE, FINE))).astype("<f4").tofile(os.path.join(OUT, "height.bin"))
    sample(np.where(kerb, 2, 1)).astype(np.uint8).tofile(os.path.join(OUT, "surface.bin")); sample(field).astype("<f4").tofile(os.path.join(OUT, "field.bin"))
    r = lambda v: [round(float(x), 4) for x in v]; walls = []
    wall = lambda p, radius: walls.extend(r([*a, *b, radius]) for a, b in zip(p, p[1:]))
    wall(at(RAIL), .04)
    for b in BOARDS: wall(at(b), .05)
    e = np.array(SIZE) - .3; wall([(.3, .3), (e[0], .3), tuple(e), (.3, e[1]), (.3, .3)], .1)
    x0, y0, x1, y1 = stand(); loop = lambda p: [[round(float(x), 2), round(float(y), 2)] for x, y in Polygon(p).simplify(.02).exterior.coords]
    north, south = at([(1100, 216)])[0][1], at([(1100, 348)])[0][1]
    track = {"name": "Hongyu GDC", "outdoor": {"dir": "res://tracks/hongyu", "glb": "hongyu.glb", "glb_scale": 1.0, "glb_offset": [0.0, 0.0, 0.0], "grid": GRID, "nx": NX, "ny": NY, "kerb_bumps": False},
             "trackLength": SIZE[0], "trackWidth": SIZE[1], "club": "Foshan, China", "start_line": {"a": r((LINE_X, south)), "b": r((LINE_X, north)), "dir": round(np.pi, 6)}, "start": {"pos": r((LINE_X + .5, (north + south) / 2)), "heading": round(np.pi, 6)},
             "release_back": 0.0, "grid_ahead": False, "rostrum": {"pos": r(((x0 + x1) / 2, y0 + .35)), "facing": round(-np.pi / 2, 6), "deck": 3.4, "eye_raise": 0.0}, "boards": {}, "grid": [r([*b, np.pi]) for b in BOXES], "colliders": walls, "outline": [loop(outside), loop(inside)]}
    json.dump(track, open(os.path.join(OUT, "track.json"), "w", newline="\n"))
    print("lap %.0f m2, %d walls, straight %.1f m wide, kerbs up to %.3f m, stand %s" % ((sample(lap) > 0).sum() * GRID ** 2, len(walls), south - north, high.max(), np.round(stand(), 1)))


if __name__ == "__main__":
    main()
