"""Takahashi's driving data, from shape.py: track.json, height.bin, surface.bin and field.bin in tracks/takahashi/.

    python tools/takahashi/build_data.py       (numpy, opencv, shapely)
"""
import json, os
import numpy as np, cv2
from shapely.geometry import LineString, Polygon
from shape import *

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "tracks", "takahashi")
GRID = 0.05
FINE = 5  # raster squares in each grid square
KERB_WIDE, KERB_HIGH = 0.15, 0.025  # m, judged against a 1:10 car in the photos: low, with sloping sides
NX, NY = round(SIZE[0] / GRID), round(SIZE[1] / GRID)
W, H = NX * FINE, NY * FINE
STEP = GRID / FINE
# The thin line from the small island to the west kerb. Cars go round the island (from a video of
# it), so it's closed to a lap; only the back of the grid drives over it, at the start.
CLOSED = [(488, 723.5), (531, 728)]
# The start line, and the painted grid: numbered boxes, pole first (from three photos of them).
START = [(499, 481.8), (541, 485.2)]
BOXES = [(510 - i * 0.7 if i % 2 == 0 else 529 - i * 0.6, 488 + 27.7 * i) for i in range(14)]
RACED = 9  # those past the closed line
NORTH = -np.pi / 2


def cells(points, metres=False):
    """In raster squares, with 4 binary places for OpenCV. Grid point k is at k * GRID."""
    return np.round(((points if metres else at(points)) / STEP + FINE // 2) * 16).astype(np.int32)


def filled(polygons):
    m = np.zeros((H, W), np.uint8)
    for p in polygons:
        cv2.fillPoly(m, [cells(p)], 1, shift=4)
    return m


def away(m):
    """m from the edge of a mask, more than 0 inside it."""
    inside = cv2.distanceTransform(m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
    out = cv2.distanceTransform(1 - m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
    return (np.where(m > 0, inside - 0.5, 0.5 - out)) * STEP


def sample(a):
    return a[FINE // 2::FINE, FINE // 2::FINE]


def main():
    os.makedirs(OUT, exist_ok=True)
    lines = np.ones((H, W), np.uint8)
    for k in list(KERBS.values()) + PIT_BARS:
        cv2.polylines(lines, [cells(smooth(k), True)], False, 0, 1, cv2.LINE_8, 4)
    from_kerb = cv2.distanceTransform(lines, cv2.DIST_L2, cv2.DIST_MASK_PRECISE) * STEP
    # A flat top with a slope each side.
    height = KERB_HIGH * np.clip((KERB_WIDE / 2 + 0.02 - from_kerb) / 0.05, 0, 1)
    height = cv2.blur(height.astype(np.float32), (FINE, FINE))
    tarmac = filled([TARMAC]) & (1 - filled(GRASS.values()))
    surface = np.where(from_kerb <= KERB_WIDE / 2 + 0.01, 2, tarmac)
    lap = filled([OUTSIDE]) & (1 - filled([MIDDLE, SMALL]))
    cv2.line(lap, *[tuple(int(v) for v in c) for c in cells(CLOSED)], 0, round(0.3 / STEP), cv2.LINE_8, 4)
    sample(height).astype("<f4").tofile(os.path.join(OUT, "height.bin"))
    sample(surface).astype(np.uint8).tofile(os.path.join(OUT, "surface.bin"))
    sample(away(lap)).astype("<f4").tofile(os.path.join(OUT, "field.bin"))

    r = lambda v: [round(float(x), 4) for x in v]
    walls = []
    def loop(points, radius):
        for a, b in zip(points, points[1:] + points[:1]):
            walls.append(r([*a, *b, radius]))
    for b in BENCHES:
        (x, y0), (_, y1) = at(b)
        loop([(x - 0.2, y0), (x + 0.2, y0), (x + 0.2, y1), (x - 0.2, y1)], 0.05)
    lo, hi = np.array([0.4, 0.4]), np.array(SIZE) - 0.4
    area = Polygon([lo, (hi[0], lo[1]), hi, (lo[0], hi[1])])
    solid = area
    for h in HEDGES:
        solid = solid.difference(Polygon(at(h)))
    for g in [solid.exterior] + list(solid.interiors):
        loop([tuple(p) for p in np.array(g.coords)[:-1]], 0.1)
    ring = lambda P: [[round(float(x), 2), round(float(y), 2)] for x, y in at(P + [P[0]])]
    a, b = at(START)
    grid = [r([*at(p), NORTH]) for p in BOXES[:RACED]]
    stand = at([(452, 653.5)])[0]
    track = {
        "name": "Takahashi RC Circuit",
        "outdoor": {"dir": "res://tracks/takahashi", "glb": "takahashi.glb", "glb_scale": 1.0, "glb_offset": [0.0, 0.0, 0.0], "grid": GRID, "nx": NX, "ny": NY, "kerb_bumps": False},
        "trackLength": SIZE[0], "trackWidth": SIZE[1], "club": "Toyota City, Japan",
        "start_line": {"a": r(a), "b": r(b), "dir": round(NORTH, 6)},
        "start": {"pos": [round(float(at([(518, 0)])[0][0]), 3), round(float(a[1]) + 0.35, 3)], "heading": round(NORTH, 6)},
        "release_back": 0.0, "grid_ahead": False,
        "rostrum": {"pos": r(stand), "facing": 0.0, "deck": 0.62, "eye_raise": 0.0},
        "boards": {}, "grid": grid, "colliders": walls, "outline": [ring(OUTSIDE), ring(MIDDLE), ring(SMALL)],
    }
    with open(os.path.join(OUT, "track.json"), "w", newline="\n") as f:
        json.dump(track, f)
    print("lap area %.0f m2, kerbs %.0f m, %d walls" % ((sample(lap) > 0).sum() * GRID ** 2, sum(LineString(at(k)).length for k in KERBS.values()), len(walls)))


if __name__ == "__main__":
    main()
