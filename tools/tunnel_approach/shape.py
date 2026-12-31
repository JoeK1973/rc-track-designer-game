"""Tunnel Approach Rest Garden's radio-controlled car track, under the Canal Road flyover, Hong Kong: the layout of
July 2025, worked out from a film taken from one spot beside it (for measuring only: it isn't in the game). The camera's
lens, tilt and height (1.76 m) come from the flyover's columns, the railing and the cars' length, so sizes are
good to about 15%, and the near side, which the film doesn't show, is a guess. The islands are loose and the layout changes.
Metres from under the camera, x to its right and y away from it. Driven clockwise, from the same film.
"""
import numpy as np

NAME, CLUB = "Tunnel Approach", "Wan Chai, Hong Kong"
SIZE = (32.0, 29.0)
at = lambda p: np.asarray(p, float).reshape(-1, 2) * (1, -1) + (15.0, 22.5)

EDGE = [(-8.55, 7.0), (-8.6, 8.0), (-8.4, 10.2), (-7.95, 11.5), (-7.0, 13.7), (-5.25, 15.0), (-3.0, 15.85), (-.5, 16.2), (2.0, 16.0), (4.5, 14.8), (6.25, 13.2), (7.6, 11.2), (8.1, 9.5), (8.0, 7.7), (7.6, 6.0), (7.2, 4.4), (6.6, 2.6), (5.4, 1.2), (3.6, .5), (1.2, .2), (-1.2, .35), (-3.4, .9), (-5.6, 1.9), (-7.4, 3.3), (-8.3, 5.0)]
JAY = [(-.75, 5.05), (-.35, 5.35), (0, 5.2), (.05, 4.5), (.3, 4.1), (.75, 3.85), (1.3, 3.8), (1.25, 3.5), (.85, 3.0), (.5, 2.92), (-.3, 3.1), (-.75, 3.35), (-.78, 3.75), (-.55, 4.2), (-.6, 4.6)]
LEAF = [(-4.65, 4.65), (-3.75, 4.75), (-3.0, 4.35), (-2.5, 4.0), (-2.6, 3.8), (-3.4, 4.05), (-4.35, 4.4)]
WEDGE = [(-5.05, 7.3), (-4.98, 7.05), (-6.05, 4.65), (-6.3, 4.6), (-7.35, 5.4), (-7.45, 5.9), (-6.6, 6.35), (-5.6, 6.9)]
SLAB = [(2.62, 2.65), (3.3, 2.85), (4.05, 3.12), (4.2, 2.85), (4.05, 2.62), (3.0, 2.28), (2.7, 2.38)]


def bar(p, w=.12):
    from shapely.geometry import LineString
    return list(LineString(p).buffer(w / 2, cap_style="flat").exterior.coords)[:-1]


FAR = [(-6.6, 11.6), (-5.9, 11.88), (-4.5, 11.95), (-2.0, 12.0), (-.8, 11.9), (1.0, 11.5), (2.5, 11.1), (3.3, 10.4), (3.75, 9.7), (3.95, 9.0), (4.2, 8.45), (4.8, 7.9), (5.15, 7.85), (5.45, 8.1)]
VEE = [(-3.4, 9.75), (-3.2, 9.2), (-2.85, 8.85), (-2.5, 8.95), (-1.9, 9.6)]
TICK = [(-6.95, 8.4), (-6.65, 8.0), (-6.45, 7.35), (-6.5, 7.15)]
STUB = [(3.15, 5.9), (3.2, 5.65), (4.3, 5.18), (4.55, 5.1)]
BARS = [FAR, VEE, TICK, STUB]
ISLANDS = [JAY, LEAF, WEDGE, SLAB] + [bar(b) for b in BARS]
LINKS = [[(-.3, 5.3), (.1, 11.75)], [(-5.1, 7.1), (0, 6.4)], [(1.1, 3.3), (2.75, 2.6)], [(4.4, 5.15), (7.5, 5.7)], [(-3.2, 4.1), (-3.6, .8)], [(-6.7, 8.1), (-8.7, 8.3)], [(-6.8, 8.1), (-3.3, 9.3)]]
SMOOTH, KERBS = 1, []
outline = lambda p: [tuple(q) for q in (np.asarray(p) - np.mean(p, 0)) * .93 + np.mean(p, 0)] + [tuple((np.asarray(p[0]) - np.mean(p, 0)) * .93 + np.mean(p, 0))]
WALLS = [[(x * 1.02, (y - 8) * 1.02 + 8) for x, y in EDGE + EDGE[:1]]]
BOARDS = [outline(p) for p in (JAY, LEAF, WEDGE, SLAB)] + BARS
START, BOXES_FROM, BOXES = (2.0, 13.4, 9.0), (1.3, 13.7, 0.0), (6, .5, 1.1, .4)  # a guess
DECK, STAND_FACES = .3, -90.0
stand = lambda: (*at((-3.2, -.2))[0], *at((3.2, -1.6))[0])
