# Paints the frontie's stock liveries from the shape maps convert_frontie.py
# baked: where each spot of the paint sheet is on the car, and its shading.
#   python tools/frontie/paint_frontie.py <out folder>
import sys, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt
OUT = sys.argv[1]; N = 2048; UNIT = 1.42
P = np.load(OUT+"/position.npy").astype(np.float32)[::-1]; AO = np.load(OUT+"/ao.npy").astype(np.float32)[::-1, :, 0]   # rows from the top
VIEWS = {"left": (.01, 1.105, .982, .303), "right": (.01, .79, .982, .303), "top": (.01, .29, .982, .492), "front": (.01, .01, .492, .272), "back": (.51, .01, .492, .272), "wing": (1.02, .5, .25, .44), "end_left": (1.02, .36, .25, .075), "end_right": (1.02, .25, .25, .075)}
row, col = np.mgrid[0:N, 0:N]; U = col/N*UNIT; V = (1-row/N)*UNIT
IN = {k: (U >= u-.004) & (U <= u+w+.004) & (V >= v-.004) & (V <= v+h+.004) for k, (u, v, w, h) in VIEWS.items()}
# How deep each spot is comes from the bake: near a panel's edge, or where no
# face is (under the posts, say), it's as the nearest sure one. The other two
# ways are the sheet's own.
sure = cv2.erode(P.any(2).astype(np.uint8), np.ones((9, 9), np.uint8)) > 0; near = tuple(distance_transform_edt(~sure, return_distances=False, return_indices=True)); P = P[near]; AO = AO[near]
X, Y, Z = P[..., 0].copy(), P[..., 1].copy(), P[..., 2].copy()
for k, (u, v, w, h) in VIEWS.items():
    m = IN[k]; a, b = U-u, V-v
    if k in ("left", "right", "top"): Y[m] = (a-.491 if k != "right" else .491-a)[m]
    if k in ("left", "right", "front", "back"): Z[m] = b[m]
    if k in ("front", "back"): X[m] = (a-.246 if k == "front" else .246-a)[m]
    if k == "top": X[m] = (.246-b)[m]
    if k == "wing": Y[m] = (a+.25)[m]; X[m] = (.22-b)[m]
    if k == "end_left": Y[m] = (a+.25)[m]; Z[m] = (b+.24)[m]
    if k == "end_right": Y[m] = (.50-a)[m]; Z[m] = (b+.24)[m]
AX = np.abs(X)
# specks on the back from surfaces deep inside the car, which share its part of
# the sheet: they take the place of the bumper or boot round them
box = lambda n: np.ones((n, n), np.uint8)
outer = cv2.morphologyEx(np.where(IN["back"], Y, -1).astype(np.float32), cv2.MORPH_CLOSE, box(21)); speck = IN["back"] & (outer > .33) & (outer-Y > .03)
speck = cv2.dilate(speck.astype(np.uint8), box(3)).astype(bool) & (outer > .33)
Y = np.where(speck, outer, Y); X = np.where(speck, .246-(U-VIEWS["back"][0]), X); Z = np.where(speck, V-VIEWS["back"][1], Z); X, Z = X.astype(np.float32), Z.astype(np.float32); AX = np.abs(X)
AO = np.where(speck, cv2.inpaint((np.clip(AO, 0, 1)*255).astype(np.uint8), speck.astype(np.uint8), 5, cv2.INPAINT_TELEA)/255, AO).astype(np.float32)
WINGS = IN["wing"] | IN["end_left"] | IN["end_right"]
SIDE = IN["left"] | IN["right"]
SS = 4
def poly(a, b, pts, where):
    """where the points (a, b) of the car fall inside an outline, with soft edges"""
    pts = np.array(pts, np.float32); lo = pts.min(0)-.02; hi = pts.max(0)+.02; k = 3000/(hi-lo).max(); w, h = np.ceil((hi-lo)*k).astype(int)+1
    m = np.zeros((h, w), np.uint8); cv2.fillPoly(m, [np.round((pts-lo)*k).astype(np.int32)], 255); m = cv2.GaussianBlur(m, (0, 0), .0006*k)
    return cv2.remap(m, (a-lo[0])*k, (b-lo[1])*k, cv2.INTER_LINEAR, borderValue=0).astype(np.float32)/255*where
S = lambda px, py: ((px-750)/1500, .15+(255-py)/1500)            # the flat side view's pixels -> y, z
F = lambda px, py: ((750-px)*.54/1500, .15+(472-py)*.54/1500) # the front and back views' -> |x|, z
T = lambda px, py: ((px-750)/1500, (405-py)/1500)             # the top view's -> y, |x|
side = lambda pts: poly(Y, Z, [S(*p) for p in pts], (AX > .11) & (Z > .16))
front = lambda pts: poly(AX, Z, [F(*p) for p in pts], Y < -.30)
back = lambda pts: poly(AX, Z, [F(*p) for p in pts], (Y > .33) & ~WINGS)
top = lambda pts: poly(Y, AX, [T(*p) for p in pts], (Z > .17) & IN["top"])
soft = lambda d, w=.0007: np.clip(d/w+.5, 0, 1)

glass = side([(541, 191), (541, 157), (622, 114), (702, 89), (792, 74), (868, 69), (845, 162), (700, 178)])
glass = np.maximum(glass, side([(912, 158), (915, 71), (1000, 77), (1055, 90), (1089, 102), (1088, 138), (1000, 146)]))
glass = np.maximum(glass, top([(418, 162), (705, 186), (690, 280), (684, 440), (384, 440), (388, 290), (400, 215)]))
glass = np.maximum(glass, top([(1153, 192), (1285, 185), (1300, 215), (1325, 285), (1345, 360), (1347, 440), (1153, 440)]))
trim = side([(468, 191), (540, 146), (620, 104), (700, 80), (790, 66), (890, 61), (1000, 66), (1060, 79), (1095, 95), (1161, 138), (1040, 150), (870, 168), (700, 186), (540, 196)])
trim = np.maximum(trim, top([(408, 154), (712, 178), (697, 280), (691, 440), (374, 440), (380, 290), (392, 215)]))
trim = np.maximum(trim, top([(1146, 186), (1290, 178), (1308, 215), (1333, 285), (1353, 360), (1355, 440), (1146, 440)]))
grille = np.maximum.reduce([front([(790, 520), (470, 507), (490, 550), (528, 614), (790, 616)]), front([(262, 641), (490, 656), (526, 706), (490, 739), (268, 701)]), front([(790, 641), (514, 640), (540, 688), (790, 688)])])
black = np.maximum.reduce([soft(.0445-Z)*(Y < -.36), soft(.0465-Z)*(Y > -.18)*(Y < .25), soft(.0985-Z)*(Y > .40)*(AX < .172)])
lamp = front([(224, 457), (442, 500), (486, 552), (392, 546), (262, 507)]); tail = back([(301, 228), (408, 208), (425, 262), (456, 322), (372, 305), (304, 274)])
vents = back([(133, 511), (190, 511), (190, 600), (133, 600)])
# (the body posts and clips aren't painted: they're black plastic, off the sheet)

def text(img, s, centre, height, view, colour, tilt=0):
    """lettering on a view, reading properly from outside; centre in the view's own units"""
    u, v, w, h = VIEWS[view]; k = N/UNIT; px = int(height*k*SS); f = ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", px); b = f.getbbox(s); L = Image.new("L", (b[2]-b[0]+px, b[3]-b[1]+px)); ImageDraw.Draw(L).text((px//2-b[0], px//2-b[1]), s, 255, font=f)
    if tilt: L = L.transform((L.width+L.height, L.height), Image.AFFINE, (1, tilt, -tilt*L.height/2-L.height/4, 0, 1, 0), Image.BICUBIC)
    L = L.resize((L.width//SS, L.height//SS), Image.LANCZOS); m = np.zeros((N, N), np.float32); cx, cy = int((u+centre[0])*k), int(N-(v+centre[1])*k); y0, x0 = cy-L.height//2, cx-L.width//2
    m[y0:y0+L.height, x0:x0+L.width] = np.asarray(L, np.float32)/255; return over(img, colour, m)
def over(img, colour, m): return img*(1-m[..., None]) + np.array(colour, np.float32)*m[..., None]

DARK, WHITE = (.03, .032, .038), (.93, .94, .95)
# windows, lights and trim, from the bottom up
FITTINGS = ((black, DARK), (trim, (.012, .012, .014)), (glass, (.045, .052, .062)), (grille, (.02, .02, .022)), (vents, DARK), (lamp, (.62, .66, .70)), (tail, (.55, .02, .025)))
def shading():
    """panel lines and creases, from the shape's own shading: 1 where it's plain"""
    a = cv2.GaussianBlur(AO, (0, 0), .8); k = np.clip(a/np.maximum(cv2.GaussianBlur(AO, (0, 0), 24), .05), 0, 1)
    return (.35+.65*np.clip(k*1.15, 0, 1))*(.72+.28*np.clip(AO*1.2, 0, 1))
def paint(base, second):
    c = np.ones((N, N, 3), np.float32)*np.array(base, np.float32)
    # a white flash sweeping up from behind the front wheels to the roof's tail, with a dark pinstripe
    edge = Y - (.02 + (Z-.05)*1.15); c = over(c, second, soft(edge)); c = over(c, DARK, soft(.011-np.abs(edge+.014)))
    # and two stripes over the bonnet and roof
    c = over(c, second, soft(.016-np.abs(AX-.045))*soft(-edge-.025)*(IN["top"] | IN["front"])*(Z > .13))
    c = over(c, base, soft(.016-np.abs(AX-.045))*soft(edge)*IN["top"]*(Z > .245))
    for v in ("left", "right"):
        cy = .1255; along = .055; u = along+.491 if v == "left" else .491-along; d = np.hypot(Y-along, Z-cy)*IN[v]+(~IN[v])*9
        c = over(c, DARK, soft(.044-d)); c = over(c, WHITE, soft(.040-d)); c = text(c, "17", (u, cy), .052, v, DARK)
        u = -.072+.491 if v == "left" else .491+.072; c = text(c, "VOLTA", (u, .075), .022, v, WHITE, .25)
        u = .205+.491 if v == "left" else .491-.205; c = text(c, "APEX RC", (u, .160), .014, v, DARK, .25)
    c = text(c, "KERB & CO", (.246, .164), .017, "back", DARK)
    c = over(c, DARK, WINGS.astype(np.float32))
    for m, k in FITTINGS: c = over(c, k, m)
    return np.clip(c*shading()[..., None], 0, 1)

RGB = lambda h: tuple(int(h[i:i+2], 16)/255 for i in (1, 3, 5))
STOCK = (("blaze", "#1f56d1", "#eef0f2"), ("venom", "#2bbd3e", "#eef0f2"), ("silver", "#aeb4bb", "#2b2f36"), ("scarlet", "#d91f26", "#eef0f2"), ("sunburst", "#ffc412", "#eef0f2"))
for name, base, second in STOCK if __name__ == "__main__" else ():     # (make_template.py borrows the shapes)
    Image.fromarray((paint(RGB(base), RGB(second))*255+.5).astype(np.uint8)).save(f"{OUT}/frontie_{name}.jpg", quality=90)
