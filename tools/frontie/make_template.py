"""The frontie's livery template pack, from what convert_frontie.py baked.

    python tools/frontie/make_template.py <out folder> assets/livery_template/frontie

Needs numpy, scipy, opencv, pillow and psd-tools. The sheet is the one the
stock liveries use (paint_frontie.py), at 4096. The layered files are packed
(.psd.gz): scripts/liveries.gd unpacks them into the player's folder.
"""
import gzip, json, os, struct, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
from psd_tools import PSDImage
from psd_tools.constants import Compression
from psd_tools.psd.image_data import ImageData
import paint_frontie as pf

OUT, DST = sys.argv[1:3]; os.makedirs(DST, exist_ok=True)
N = 4096; K = N/pf.UNIT                                # px per unit of the sheet
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/fonts/Rajdhani-Bold.ttf")
up = lambda m: np.clip(cv2.resize(np.asarray(m, np.float32), (N, N), interpolation=cv2.INTER_CUBIC), 0, 1)

def painted():
    """where the body's paint is on the sheet"""
    b = open(os.path.join(OUT, "frontie_car_hi.glb"), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; d = json.loads(b[20:20+n]); binary = b[28+n:]
    def acc(i):
        a = d["accessors"][i]; v = d["bufferViews"][a["bufferView"]]; w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(binary, {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]], a["count"]*w, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, w)
    img = np.zeros((N*2, N*2), np.uint8)
    for m in d["meshes"]:
        for pr in m["primitives"]:
            if d["materials"][pr["material"]]["name"] != "FrontieLivery": continue
            p = (acc(pr["attributes"]["TEXCOORD_0"])[acc(pr["indices"]).reshape(-1, 3).astype(np.int64)]*N*2*16).round().astype(np.int32)
            for k in range(0, len(p), 20000): cv2.fillPoly(img, list(p[k:k+20000]), 255, lineType=cv2.LINE_8, shift=4)
    m = cv2.resize(img, (N, N), interpolation=cv2.INTER_AREA)
    return cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)).astype(np.float32)/255

body = painted()
def panels(m):
    """whole panels: small holes filled (under the posts, say), ragged edges smoothed, no specks"""
    m = cv2.morphologyEx((m > .5).astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (65, 65)))
    for dark, most in ((True, 30000), (False, 9000)):
        n, lab, st, _ = cv2.connectedComponentsWithStats((m == 0).astype(np.uint8) if dark else m)
        for i in range(1, n):
            if st[i, 4] < most: m[lab == i] = 1 if dark else 0
    return np.clip((cv2.GaussianBlur(m.astype(np.float32), (0, 0), 16)-.5)*16+.5, 0, 1)
whole = np.zeros((N, N), np.float32)
for u0, v0, w, h in pf.VIEWS.values():         # (each on its own, or neighbours would join up)
    x0, x1, y0, y1 = (int(np.clip(q, 0, N)) for q in ((u0-.005)*K, (u0+w+.005)*K, N-(v0+h+.005)*K, N-(v0-.005)*K)); one = np.zeros((N, N), np.float32); one[y0:y1, x0:x1] = body[y0:y1, x0:x1]
    one = cv2.copyMakeBorder(one, 80, 80, 80, 80, cv2.BORDER_CONSTANT, value=0); whole = np.maximum(whole, panels(one)[80:-80, 80:-80])
body = whole; spread = cv2.dilate(body, np.ones((25, 25), np.uint8))     # a little past the edges, so no dark shows at a seam

def layer(colour, a):
    out = np.empty((N, N, 4), np.uint8); out[..., :3] = [round(v*255) for v in colour]; out[..., 3] = (np.clip(a, 0, 1)*255+.5).astype(np.uint8); return out
def over(base, l):
    a = l[..., 3:].astype(np.float32)/255; return base*(1-a)+l[..., :3]*a
def flat(layers, sheet):
    img = np.empty((N, N, 3), np.float32); img[:] = sheet
    for l in layers: img = over(img, l)
    return np.clip(img+.5, 0, 255).astype(np.uint8)

# windows, lights and grilles as one layer (colour under its own alpha). The
# rest is paint: the black round the stock cars' windows and along their sills too
def whole_ones(m):
    n, lab, st, _ = cv2.connectedComponentsWithStats((m > .02).astype(np.uint8)); return m*np.array([0]+[st[i, 4] > 600 for i in range(1, n)], np.float32)[lab]     # (no specks)
pf.glass, pf.grille, pf.lamp, pf.tail = used = [whole_ones(m) for m in (pf.glass, pf.grille, pf.lamp, pf.tail)]; FITTINGS = list(zip(used, [(.045, .052, .062), (.02, .02, .022), (.62, .66, .70), (.55, .02, .025)]))
c, a = np.zeros((N, N, 3), np.float32), np.zeros((N, N), np.float32)
for m, k in FITTINGS:
    m = up(m)*spread; c = c*(1-m[..., None])+np.array(k, np.float32)*m[..., None]; a = a*(1-m)+m
fittings = np.empty((N, N, 4), np.uint8); fittings[..., :3] = np.clip(c/np.maximum(a, .02)[..., None]*255, 0, 255); fittings[..., 3] = (a*255+.5).astype(np.uint8); fittings[fittings[..., 3] == 0] = 0
white = layer((.95, .96, .97), spread)

# guides
red = layer((.92, .44, .47), up(pf.glass)*body); deep = layer((.62, .08, .12), np.maximum(up(pf.grille), np.maximum(up(pf.lamp), up(pf.tail)))*body)
def edge(m, w): m = (m > .5).astype(np.uint8); k = np.ones((w, w), np.uint8); return cv2.GaussianBlur((cv2.dilate(m, k)-cv2.erode(m, k)).astype(np.float32), (0, 0), .7)
lines = layer((.06, .08, .11), np.maximum(edge(body, 5), edge(a*body, 3)*.8))
L = Image.new("RGBA", (N, N)); D = ImageDraw.Draw(L); big, small = (ImageFont.truetype(FONT, s) for s in (72, 42)); ORANGE = (255, 140, 30, 255)
LABELS = {"left": "LEFT SIDE  -  front at the left", "right": "RIGHT SIDE  -  front at the right", "top": "TOP  -  from above, front at the left",
    "front": "FRONT  -  seen from ahead", "back": "BACK  -  seen from behind", "wing": "ROOF WING", "end_left": "WING END, LEFT", "end_right": "WING END, RIGHT"}
for v, (u0, v0, w, h) in pf.VIEWS.items():
    x0, x1, y0, y1 = (int(q) for q in (u0*K, (u0+w)*K, N-(v0+h)*K, N-v0*K)); ys, xs = np.nonzero(body[max(y0, 0):y1, x0:x1] > .5)
    # just above the panel, or in the first clear strip near its top
    if v == "top": x0, y0, xs, ys = int(1.01*K), int(.95*K), xs*0, ys*0      # (no room above it: beside it)
    D.text((x0+xs.min()+6, max(4, y0+ys.min()-66)), LABELS[v], font=small, fill=ORANGE)
for k, t in enumerate(["RC TRACK DESIGNER", "FRONTIE LIVERY", "", "Paint on the layers between", "'Body' and 'Windows, lights", "and grilles'.", "", "Each piece is a side of the", "body, as you see it on the car.", "",
        "Red = windows, lights and", "grilles.", "", "The body posts and clips are", "always black: they're not here.", "", "Hide the GUIDES group before", "you save your PNG or JPG."]):
    D.text((int(1.01*K), 60+k*56), t, font=big if k < 2 else small, fill=ORANGE if k < 2 else (220, 224, 232, 255))
labels = np.array(L)

# the painted example: a blade of colour up the sides and over, one colour to a layer
Y, Z, AX, IN = pf.Y, pf.Z, pf.AX, pf.IN; soft = pf.soft
tooth = lambda u: np.where((f := np.mod(u/.105, 1)) < .82, f/.82, (1-f)/.18)
rise = Z+np.maximum(.20-AX, 0)                         # on up the side, then in over the top
g = -.055+.75*rise-.10*tooth(rise)-Y
nose = soft(g); shadow = soft(g+.016)*(1-nose); pin = soft(g+.024)*(1-soft(g+.018)); tailc = soft(Y-.30-.10*tooth(rise+.03))*(1-soft(g+.030)); tailc = np.maximum(tailc, pf.WINGS)
INK = (.05, .06, .09); trim = up(whole_ones(np.maximum.reduce([pf.trim, pf.black, pf.vents])))*spread
paint = [("Base colour", layer((.95, .96, .97), spread)), ("Tail colour", layer((.10, .13, .22), up(tailc)*spread)), ("Shadow line", layer((.10, .13, .22), up(shadow)*spread)),
         ("Nose colour", layer((1., .42, .06), up(nose)*spread)), ("Pinstripe", layer((.10, .72, .78), up(pin)*spread)), ("Black trim", layer((.02, .02, .024), trim))]
def ink(m, s, col): return pf.over(m, col, s)
st, sa = np.zeros((pf.N, pf.N, 3), np.float32), np.zeros((pf.N, pf.N), np.float32)
def add(m, col):
    global st, sa
    st = pf.over(st, col, m); sa = sa*(1-m)+m
word = lambda s, at, h, v, tilt=0: pf.text(np.zeros((pf.N, pf.N, 3), np.float32), s, at, h, v, (1, 1, 1), tilt)[..., 0]
for v in ("left", "right"):
    w = (lambda y: y+.491) if v == "left" else (lambda y: .491-y); d = np.hypot(Y-.055, Z-.1255)*IN[v]+(~IN[v])*9
    add(soft(.044-d), INK); add(soft(.040-d), (.95, .96, .97)); add(word("42", (w(.055), .1255), .046, v), INK)
    add(word("TORQ", (w(-.095), .108), .022, v, .25), (.95, .96, .97)); add(word("GRIDLINE", (w(.21), .160), .013, v, .25), INK)
add(word("KERB & CO", (.246, .164), .017, "back"), (.95, .96, .97))
sa_up = up(sa)*(body > .5); stickers = np.empty((N, N, 4), np.uint8); stickers[..., :3] = np.clip(cv2.resize(st, (N, N), interpolation=cv2.INTER_CUBIC)/np.maximum(up(sa), .05)[..., None]*255, 0, 255); stickers[..., 3] = (sa_up*255).astype(np.uint8); stickers[stickers[..., 3] == 0] = 0

SHEET = (38, 40, 46); empty = np.zeros((N, N, 4), np.uint8)
def psd(name, paint, stickers, whole):
    f = PSDImage.new("RGB", (N, N), color=SHEET)
    def put(name, arr, group=None):
        ys, xs = np.nonzero(arr[..., 3])
        if len(ys): t, l = int(ys.min()), int(xs.min()); im = Image.fromarray(np.ascontiguousarray(arr[t:ys.max()+1, l:xs.max()+1]), "RGBA")
        else: t = l = 0; im = Image.new("RGBA", (8, 8))
        q = f.create_pixel_layer(im, name=name, top=t, left=l)
        if group is not None: group.append(q)
    bg = np.empty((N, N, 4), np.uint8); bg[..., :3] = SHEET; bg[..., 3] = 255; put("Background", bg); put("Body (white)", white)
    if len(paint) == 1: put(*paint[0])
    else:
        grp = f.create_group(name="PAINT")
        for n, arr in paint: put(n, arr, grp)
    put("Stickers", stickers); put("Windows, lights and grilles", fittings)
    grp = f.create_group(name="GUIDES - hide before saving"); put("Windows (light red)", red, grp); put("Lights and grilles (red)", deep, grp); put("Outlines", lines, grp); put("Labels", labels, grp)
    data = ImageData(compression=Compression.RLE); data.set_data([whole[..., k].tobytes() for k in range(3)], f._record.header); f._record.image_data = data
    tmp = os.path.join(OUT, name); f.save(tmp); raw = open(tmp, "rb").read()
    with gzip.GzipFile(os.path.join(DST, name+".gz"), "wb", 9, mtime=0) as z: z.write(raw)
    print(name, "%.1f MB, packed %.1f MB" % (len(raw)/1e6, os.path.getsize(os.path.join(DST, name+".gz"))/1e6))

GUIDES = [red, deep, lines, labels]
blank = flat([white, fittings]+GUIDES, SHEET); Image.fromarray(blank).save(os.path.join(DST, "Frontie template.png"), optimize=True)
psd("Frontie template.psd", [("Paint (yours)", empty)], empty, blank)
cols = [q for _, q in paint]; done = flat([white]+cols+[stickers, fittings], (255, 255, 255)); Image.fromarray(done).save(os.path.join(DST, "Painted frontie.png"), optimize=True)
psd("Painted frontie.psd", paint, stickers, flat([white]+cols+[stickers, fittings]+GUIDES, SHEET))
open(os.path.join(DST, "README.txt"), "w", encoding="utf-8", newline="\r\n").write("""RC Track Designer - livery template (frontie)

This is the front-wheel drive hatchback's body, laid out flat: left side, right
side, top, front, back, roof wing and the wing's two ends, each as you see it on the car and all at
one scale. It isn't the touring car's layout, so a design fits one or the other.

  Frontie template.psd  the blank template, in layers (Photoshop, GIMP, Krita,
                        Affinity Photo and Photopea all open it)
  Frontie template.png  the same as one flat picture, for programs without PSD
  Painted frontie.psd   a finished design, one colour to a layer, to start from
  Painted frontie.png   the same, flat: it is a livery the game can load

The layers, from the bottom
  Background            the dark sheet
  Body (white)          everything white here can be painted
  Paint                 yours. Add as many layers as you like above the body.
  Stickers              numbers and sponsors go here, over the paint. The
                        touring car's Sticker sheet.png has some to copy.
  Windows, lights and grilles   the dark windows, lights and grilles. They're
                        painted on this body, so keep this layer showing (or
                        paint your own).
  GUIDES                hide this whole group before you save

How to make a livery
  1. Open "Frontie template.psd" (or "Painted frontie.psd").
  2. Paint on layers between "Body (white)" and "Windows, lights and
     grilles".
     Paint a little past each outline, so no gap shows where sides meet.
  3. Hide the GUIDES group and save a copy as PNG or JPG, 4096 x 4096, in the
     Frontie folder (the one above this Template folder). It has to be in that
     folder: that's how the game knows which car it's for. The file name is the
     livery's name in the game.
  4. In the game: Main menu > Liveries > Frontie. Your design is in the list,
     and it updates every time you save. Pick it and press "Use this livery".
     The touring car keeps its own.

The body posts and their clips are always black, so they aren't on the sheet.
"Painted frontie" has a "Black trim" layer: the black round the windows and
along the sills. It's only paint, so copy it, change it or leave it out.

Other players online see one of the stock liveries for now.
""")
for n in ("Frontie template.png", "Painted frontie.png"): open(os.path.join(DST, n+".import"), "w", newline="\n").write('[remap]\n\nimporter="keep"\n')
