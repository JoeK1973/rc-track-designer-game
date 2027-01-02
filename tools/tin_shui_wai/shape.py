"""Tin Shui Wai Park's radio-controlled car circuit, Hong Kong, traced off a satellite picture turned so its straight
lies across (for measuring only: it isn't in the game). 0.0315 m to a point, from the picture's scale bar. Trees'
shadow hides the fence's side and the far end past x = 1290: their shape there is from films, and a guess in part.
Driven clockwise, from the films.
"""
import numpy as np

NAME, CLUB = "Tin Shui Wai", "Tin Shui Wai, Hong Kong"
SIZE = (50.0, 30.0)
at = lambda p: (np.asarray(p, float).reshape(-1, 2) - (80, 300)) * .0315 + (4.0, 4.0)

EDGE = [(188, 440), (200, 418), (230, 408), (300, 408), (560, 414), (1000, 430), (1240, 440), (1330, 456), (1382, 492), (1402, 540), (1392, 590), (1352, 634), (1290, 672), (1210, 722), (1140, 796), (1090, 868), (1064, 912), (1036, 922), (960, 912), (884, 896), (858, 868), (842, 830), (840, 790), (852, 756), (880, 716), (914, 668), (918, 652), (904, 650), (850, 682),
        (800, 716), (782, 736), (796, 770), (802, 800), (792, 832), (766, 860), (728, 878), (640, 874), (572, 864), (546, 838), (534, 800), (532, 750), (544, 704), (536, 686), (500, 676), (450, 668), (424, 648), (388, 606), (330, 560), (262, 528), (208, 510), (190, 490)]
ISLANDS = [[(395, 506), (440, 512), (700, 510), (1000, 516), (1160, 540), (1285, 560), (1294, 570), (1240, 606), (1130, 692), (1040, 776), (976, 834), (964, 838), (944, 806), (944, 796), (984, 734), (1006, 680), (1006, 630), (986, 594), (940, 566), (860, 556), (770, 562), (710, 584), (674, 624), (662, 676), (672, 730), (694, 772),
            (686, 784), (650, 782), (628, 770), (622, 740), (624, 700), (604, 646), (560, 606), (490, 584), (436, 556)]]
LINKS = []
KERBS = [(660, 778, 1.6)]  # stones set in cement round the end of the green that sticks out into the lap
KERB_WIDE, KERB_HIGH = .22, .02

# The fence's white footing, the building's curved white walls, and the striped beams on the green.
WALLS = [[(150, 388), (300, 388), (1000, 406), (1290, 416), (1420, 440), (1500, 520), (1504, 636)], [(150, 388), (112, 500), (180, 512), (262, 548), (330, 588), (396, 644), (440, 712), (474, 790), (504, 880), (1050, 940), (1092, 880), (1150, 800), (1220, 732), (1300, 684), (1400, 650), (1504, 636)]]
BEAMS = [[(420, 526), (1240, 562)], [(618, 590), (656, 740)], [(1010, 690), (1110, 624), (1200, 588)]]
BOARDS = []
START, BOXES = (1040, 468, 0.0), (10, 1.0, 1.7, .65)  # a guess: nothing's marked on the ground
DECK, STAND_FACES = 1.2, -90.0
stand = lambda: (*at((560, 912))[0], *at((960, 962))[0])
