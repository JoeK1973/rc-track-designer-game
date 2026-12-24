"""Step 2 of the MTC's second shell: the frontie's shape brought to the MTC's size, with
its windows cut out as glass, a clear wing on two round mounts, and orange clips.

    python tools/mtc/shell2_build.py <folder with hi.npz and lo.npz> assets/models

Needs numpy, scipy and shapely. Makes mtc_b_car.glb (every one in the game, and the
website's) and mtc_b_car_hi.glb (your own on a monitor). The wheels come from
mtc_car.glb and the chassis under it is the MTC's. Its paint is laid out as the
frontie's is, so the frontie's liveries fit it.
"""
import os, sys
import numpy as np, shapely
from scipy.interpolate import PchipInterpolator
from shapely.geometry import Polygon
HERE = os.path.dirname(os.path.abspath(__file__))
code = open(os.path.join(HERE, "to_game.py"), encoding="utf-8").read(); keep = sys.argv; sys.argv = ["", "", "", "", ""]
exec(code.split("def shell(")[0]); sys.argv = keep; FROM, OUT = keep[1:3]
PAINT, UNDER, POST, CLIP, WING = range(5); CLEAR, GONE = 5, 6
FRONT_Y, REAR_Y, AXLE_Z, TYRE_R = -.2587, .3253, .0833, .0818      # the source's wheels (convert_frontie.py)
LONG = LENGTH/(REAR_Y-FRONT_Y); WIDE = .0885/.2458; FRONT_X = SHIFT+LENGTH/2
UNIT = 1.42; VIEWS = {0: (.01, 1.105), 1: (.01, .79), 4: (.01, .29), 2: (.01, .01), 3: (.51, .01)}
S = lambda px, py: ((px-750)/1500, .15+(255-py)/1500)               # the paint sheet's windows, as paint_frontie.py has them
T = lambda px, py: ((px-750)/1500, (405-py)/1500)
SIDE = [[(541, 191), (541, 157), (622, 114), (702, 89), (792, 74), (868, 69), (845, 162), (700, 178)], [(912, 158), (915, 71), (1000, 77), (1055, 90), (1089, 102), (1088, 138), (1000, 146)]]
BANNER = .036                                                       # the black strip across the top of the windscreen is paint
SCREEN = [(418, 162), (650, 181), (640, 290), (634, 405)]; SCREEN = SCREEN+[(384, 405), (388, 290), (400, 215)]
BACK = [(1153, 192), (1285, 185), (1300, 215), (1325, 285), (1345, 360), (1347, 405), (1153, 405)]
def rounded(p, r=.007): return p.buffer(-r).buffer(2*r).buffer(-r)
def both(pts): h = [T(*p) for p in pts]; a = [q for q in h]; return Polygon(a+[(y, -x) for y, x in a[::-1]]).buffer(0)
SIDE = [rounded(Polygon([S(*p) for p in q])) for q in SIDE]; TOPS = [rounded(both(q), .009) for q in (SCREEN, BACK)]


BUMPER = Polygon([(-.166, .1005), (.166, .1005), (.2, .077), (.2, -.05), (-.2, -.05), (-.2, .077)])      # nothing below the back bumper's edge


ARCHES = [shapely.Point(y, AXLE_Z).buffer(.0864, 48) for y in (FRONT_Y, REAR_Y)]                             # a clean edge for the wheel arches


def lift(z):
    """heights: the wheel's own scale from the arches up, and what's below them eased so the sills clear the floor"""
    top = AXLE_Z+TYRE_R; at = AXLE_Y+TYRE_R*LONG; low = .0205; k = (at-.0068)/(top-low); w = .03
    s = lambda t: w*np.logaddexp(0, t/w)                             # (a soft bend, not a kink)
    return .0068+k*(z-low)+(LONG-k)*(s(z-top)-s(low-top))


def place(v): return np.c_[FRONT_X-(v[:, 1]-FRONT_Y)*LONG, lift(v[:, 2]), -v[:, 0]*WIDE]


def uv_of(view, p):
    x, y, z = p.T; u, v = VIEWS[view]
    a, b = {0: (y+.491, z), 1: (.491-y, z), 4: (y+.491, .246-x), 2: (x+.246, z), 3: (.246-x, z)}[view]
    return np.c_[(u+a)/UNIT, 1-(v+b)/UNIT]


def cut_windows(tri, view, kind):
    """splits the faces the windows' edges cross, so the glass has a clean outline"""
    c = tri.mean(1); n = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None]+1e-15
    out, o_view, o_kind = [], [], []; done = np.zeros(len(tri), bool); kind = kind.copy()
    side = (np.abs(c[:, 0]) > .10) & (c[:, 2] > .16) & (n[:, 0]*np.sign(c[:, 0]) > .25); top = (c[:, 2] > .165) & (n[:, 2] > .2) & ~side
    behind = c[:, 1] > .33
    for which, axes, polys, inner in ((side, (1, 2), SIDE, CLEAR), (top, (1, 0), TOPS, CLEAR), (behind, (0, 2), [BUMPER], GONE), (np.abs(c[:, 0]) > .165, (1, 2), ARCHES, GONE)):
        i = np.nonzero(which & (kind == PAINT))[0]; flat = shapely.polygons(tri[i][:, :, axes])
        for q in polys:
            shapely.prepare(q); all_in = shapely.contains(q, flat); kind[i[all_in]] = inner
            for j, g in zip(i[~all_in & shapely.intersects(q, flat)], flat[~all_in & shapely.intersects(q, flat)]):
                if g.area < 1e-12 or done[j]: continue
                parts = [(g.intersection(q), inner), (g.difference(q), PAINT)]
                if parts[0][0].area < 1e-11: continue
                done[j] = True; t = tri[j]; f = t[:, axes]; M = np.linalg.inv(np.c_[f, np.ones(3)])
                for part, k in parts:
                    for piece in getattr(part, "geoms", [part]):
                        if piece.geom_type != "Polygon" or piece.area < 1e-13: continue
                        for w in shapely.constrained_delaunay_triangles(piece).geoms:
                            p = np.array(w.exterior.coords)[:3]; q3 = np.c_[p, np.ones(3)]@M@t
                            if np.cross(q3[1]-q3[0], q3[2]-q3[0])@n[j] < 0: q3 = q3[::-1]
                            out.append(q3); o_view.append(view[j]); o_kind.append(k)
    for q in (FRONT_Y, REAR_Y): kind[(np.abs(c[:, 0]) > .165) & (np.hypot(c[:, 1]-q, c[:, 2]-AXLE_Z) < .0858)] = GONE
    print("  windows:", int((kind == CLEAR).sum()), "whole faces,", int(done.sum()), "split")
    return np.concatenate([tri[~done], np.array(out)]), np.r_[view[~done], o_view].astype(int), np.r_[kind[~done], o_kind].astype(int)


def normals(tri, angle):
    """each corner's: smooth over its neighbours, but not round an edge sharper than this"""
    n = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]); unit = n/(np.linalg.norm(n, axis=1)[:, None]+1e-20)
    _, at = np.unique(np.round(tri.reshape(-1, 3)*2e5).astype(np.int64), axis=0, return_inverse=True); at = at.ravel(); face = np.arange(len(tri)).repeat(3)
    order = np.argsort(at, kind="stable"); start = np.searchsorted(at[order], np.arange(at.max()+2)); size = np.diff(start); out = np.zeros((len(at), 3))
    for k in np.unique(size):
        g = order[start[:-1][size == k][:, None]+np.arange(k)]; fn, fu = n[face[g]], unit[face[g]]
        ok = np.einsum("aic,ajc->aij", fu, fu) > np.cos(np.radians(angle)); ok[:, np.arange(k), np.arange(k)] = True; out[g] = np.einsum("aij,ajc->aic", ok.astype(float), fn)
    return (out/(np.linalg.norm(out, axis=1)[:, None]+1e-20)).reshape(-1, 3, 3)


def bit(tri, n, uv=None):
    """faces as one indexed piece, for Glb.node"""
    rows = np.c_[np.round(tri.reshape(-1, 3), 6), np.round(n.reshape(-1, 3), 3)]
    if uv is not None: rows = np.c_[rows, np.round(uv.reshape(-1, 2), 6)]
    u, at = np.unique(rows, axis=0, return_inverse=True); u = u.astype(np.float32); u[:, 3:6] /= np.linalg.norm(u[:, 3:6], axis=1)[:, None]+1e-9
    f = at.ravel().reshape(-1, 3); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return u[:, :3], u[:, 3:6], f.reshape(-1, 1).astype(np.int64), u[:, 6:8] if uv is not None else None


def quads(rows):
    """faces of a grid of points, rows by columns"""
    a, b, c, d = rows[:-1, :-1], rows[:-1, 1:], rows[1:, 1:], rows[1:, :-1]
    return np.concatenate([np.stack([a, b, c], 2), np.stack([a, c, d], 2)]).reshape(-1, 3, 3)


def turned(at, profile, n, up=(0, 1, 0)):
    """a round part standing at a point: (radius, height) pairs, turned about its axis"""
    up = np.array(up, float); up /= np.linalg.norm(up); s = np.cross(up, (0, 0, 1)); s /= np.linalg.norm(s); t = np.cross(s, up); a = np.linspace(0, 2*np.pi, n+1)
    g = quads(np.array([[at+up*h+r*(s*np.cos(q)+t*np.sin(q)) for q in a] for r, h in profile])); n = np.cross(g[:, 1]-g[:, 0], g[:, 2]-g[:, 0]); mid = g.mean(1)-at; mid = mid-np.outer(mid@up, up)
    return g if (n*mid).sum() > 0 else g[:, ::-1]


def ground_at(tri, x, z):
    """the top of the shell over a point (game's x and z), and which way it faces"""
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]; d = (b[:, 2]-c[:, 2])*(a[:, 0]-c[:, 0])+(c[:, 0]-b[:, 0])*(a[:, 2]-c[:, 2]); d = np.where(np.abs(d) < 1e-14, np.nan, d)
    u = ((b[:, 2]-c[:, 2])*(x-c[:, 0])+(c[:, 0]-b[:, 0])*(z-c[:, 2]))/d; v = ((c[:, 2]-a[:, 2])*(x-c[:, 0])+(a[:, 0]-c[:, 0])*(z-c[:, 2]))/d
    hit = (u >= 0) & (v >= 0) & (u+v <= 1); return np.max((u*a[:, 1]+v*b[:, 1]+(1-u-v)*c[:, 1])[hit]) if hit.any() else np.nan


def drop(z): t = np.linspace(-.05, .4, 9001); return np.interp(z, lift(t), t)
def source(g): return np.stack([-g[..., 2]/WIDE, FRONT_Y-(g[..., 0]-FRONT_X)/LONG, drop(g[..., 1])], -1)


POSTS = [(np.array([.1309, 0, s*.0288]), (0, 1, 0)) for s in (1, -1)]+[(np.array([0, .0452, s*.0484]), (-1, 0, 0)) for s in (1, -1)]


def fill_posts(body, over):
    """the shell under the source's own posts and clips, which come off (the back ones with the piece of bumper
    round them), and where the new ones stand"""
    from scipy.interpolate import RBFInterpolator
    c = body.mean(1); n = np.cross(body[:, 1]-body[:, 0], body[:, 2]-body[:, 0]); add, views, at, off = [], [], [], np.zeros(len(body), bool)
    for p, up in POSTS:
        front = up[1] == 1; a, b, h = (0, 2, 1) if front else (1, 2, 0); da, db = c[:, a]-p[a], (c[:, b]-p[b])*np.sign(p[2])
        if front: near = (np.hypot(da, db) < .021) & (c[:, 1] > .045) & (np.dot(n, up) > 0); r = [(-.0125, .0125), (-.0115, .0115)]; k = 1; sink = .00012; at_ = lambda q: q*100
        else:
            r = [(-.0065, .0100), (-.0165, .0135)]; hole = (c[:, 0] < -.176) & (da > r[0][0]) & (da < r[0][1]) & (db > r[1][0]) & (db < r[1][1]); off |= hole
            near = ~hole & (c[:, 0] < -.176) & (da > r[0][0]-.005) & (da < r[0][1]+.005) & (db > r[1][0]-.008) & (db < r[1][1]+.008) & (np.dot(n, up) > 0); sink = -.00005; at_ = lambda q: q*np.array([400, 100])
        q = c[near]; q = q[np.unique(np.round(q[:, [a, b]]*2500).astype(int), axis=0, return_index=True)[1]]; fit = RBFInterpolator(at_(q[:, [a, b]]), q[:, h]*100, smoothing=.02 if front else .003, kernel="thin_plate_spline")
        e = over*(not front); m = 13 if front else 30; sg = np.sign(p[2])
        g = np.stack(np.meshgrid(p[a]+np.linspace(r[0][0]-e, r[0][1]+e, m), p[b]+sg*np.linspace(r[1][0]-e, r[1][1]+e, m), indexing="ij"), -1); z = fit(at_(g.reshape(-1, 2))).reshape(m, m)/100-sink
        t = np.empty((m, m, 3)); t[..., a], t[..., b], t[..., h] = g[..., 0], g[..., 1], z; t = quads(t); w = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])@np.array(up) < 0; t[w] = t[w][:, ::-1]; add.append(t); views += [4 if front else 3]*len(t)
        foot = p.copy(); foot[h] = fit(at_(np.array([[p[a], p[b]]])))[0]/100; at.append(foot)
    # and the two small stands under the wing, whose tops have the old bolts' holes in them
    y0 = wing_height(body)
    for s in (1, -1):
        p = np.array([MOUNT[0], y0, s*MOUNT[1]]); off |= (np.hypot(c[:, 0]-p[0], c[:, 2]-p[2]) < .0066) & (c[:, 1] > y0-.0032); t = turned(p, [(.0080, -.0095), (.0072, -.0040), (.0061, -.0002), (0, -.0002)], 20); add.append(t); views += [4]*len(t)
    return np.concatenate(add), views, at, off, y0


def tube(path, r, n, across):
    """a wire along a flat path; across: the way the path never goes"""
    d = np.gradient(path, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; side = np.cross(across, d); q = np.linspace(0, 2*np.pi, n+1); return quads(path[:, None]+r*(side[:, None]*np.cos(q)[None, :, None]+np.array(across, float)*np.sin(q)[None, :, None]))[:, ::-1]


def posts_and_clips(at, detailed):
    from scipy.interpolate import make_interp_spline
    wire = np.array([(-7.5, 0), (0, 0), (8, 0), (11, -.8), (14, -.2), (15.6, 2.1), (14.4, 4.7), (11.6, 5.2), (8.6, 4.0), (5.4, 2.7), (2.7, 3.2), (0, 3.7), (-2.7, 3.1), (-5, 2.3), (-7.8, 3.5)])/1000
    k = np.r_[0, np.cumsum(np.linalg.norm(np.diff(wire, axis=0), axis=1))]; wire = make_interp_spline(k, wire, 3)(np.linspace(0, k[-1], 56 if detailed else 22)); rods, clips = [], []
    for p, (_, up) in zip(at, POSTS):
        up = np.array(up, float); front = up[1] == 1; out = np.array([0, 0, np.sign(p[2])]); other = np.array([1., 0, 0]) if front else np.array([0, 1., 0]); tall = .0205 if front else .0150; e = .0004
        rods.append(turned(p, [(.0029, -.006), (.0029, tall-e), (.0029-e, tall), (0, tall)], 20 if detailed else 9, up)); clip = tube(p+up*(.0062 if front else .0045)+out*wire[:, :1]+other*(wire[:, 1:]), .00055, 8 if detailed else 4, up)
        n = np.cross(clip[:, 1]-clip[:, 0], clip[:, 2]-clip[:, 0]); mid = clip.mean(1); axis = p+up*(.0062 if front else .0045)+out*wire[:, :1]+other*wire[:, 1:]; from scipy.spatial import cKDTree
        if ((mid-axis[cKDTree(axis).query(mid)[1]])*n).sum(1).mean() < 0: clip = clip[:, ::-1]
        clips.append(clip)
    return np.concatenate(rods), np.concatenate(clips)


def arches(body, detailed):
    """the lips of the wheel arches, turned in: a smooth dark ribbon round each opening"""
    c = body.mean(1); out = []
    for x, lo, hi in ((FRONT_X, -22, 196), (FRONT_X-LENGTH, -24, 184)):
        dx, dy = c[:, 0]-x, c[:, 1]-AXLE_Y; r = np.hypot(dx, dy); a = np.degrees(np.arctan2(dy, dx)); a = np.where(a < -90, a+360, a)
        for s in (1, -1):
            z = c[:, 2]*s; ok = (z > .068) & (r < .045); q = np.arange(lo, hi+.1, 7 if detailed else 14.); rr, zz = [], []
            for d in q:
                m = ok & (np.abs(a-d) < 6); rr.append(np.percentile(r[m], 1)); zz.append(np.median(z[m & (r < rr[-1]+.0015)]))
            smooth = lambda v: np.convolve(np.pad(v, 1, mode="edge"), [.25, .5, .25], "valid"); rr, zz = smooth(rr)+.0007, smooth(zz)-.0006; t = np.radians(q)
            rows = np.array([[np.r_[x+rr_*np.cos(t_), AXLE_Y+rr_*np.sin(t_), s*z_] for rr_, t_, z_ in zip(rr+k*.0015, t, zz-k*(zz-.047))] for k in (0., .15, 1.)])
            g = quads(rows); n = np.cross(g[:, 1]-g[:, 0], g[:, 2]-g[:, 0]); mid = g.mean(1); wrong = n[:, 0]*(mid[:, 0]-x)+n[:, 1]*(mid[:, 1]-AXLE_Y) > 0; g[wrong] = g[wrong][:, ::-1]; out += [g, g[:, ::-1]]
    return np.concatenate(out)


MOUNT = (-.1612, .0462)
def wing_height(body): return np.nanmax([ground_at(body, MOUNT[0]+dx, s*(MOUNT[1]+dz)) for s in (1, -1) for dx in (-.004, 0, .004) for dz in (-.006, 0, .006)])+.0004


def rear_wing(y0, detailed):
    """the frontie's wing in clear plastic, measured from the moulded one: a level blade that curls
    up to a lip at the back, scooped out at the front between its two round mounts, with upright ends"""
    W, thick = .0766, .0009; cols, rows = (72, 20) if detailed else (28, 9)
    curl = PchipInterpolator(np.array([0, 2, 4.5, 8, 12, 16, 20, 60])*1e-3, np.array([15.0, 13.0, 9.6, 5.4, 2.3, .7, 0, 0])*1e-3)
    z = np.linspace(-W, W, cols+1); mid = np.clip(1-(z/.039)**2, 0, 1); back = -.1845+.0050*(z/W)**2; front = -.1545-.0110*mid**.6
    along = np.linspace(0, 1, rows+1)[:, None]**.8; x = front+(back-front)*along; up = curl(x-back); up = up+(.0150-up)*.33*mid**1.5*np.clip((x-back)/.004, 0, 1)
    at = lambda lift: np.stack([x, y0+up+lift, np.broadcast_to(z, x.shape)], -1); top, low = at(thick), at(0.)
    sheets = [quads(top)[:, ::-1], quads(low)]; rim = lambda a, b: sheets.append(quads(np.array([a, b])))
    rim(low[0], top[0]); rim(top[-1], low[-1])
    e = np.linspace(-.1478, back[0], rows+3)                   # the ends: from ahead of the blade to its lip, level on top
    for sg in (1, -1):
        foot = np.c_[e, y0+curl(e-back[0])+.0012*np.clip((e+.1545)/.0067, 0, 1)-.0004, np.full(len(e), sg*W)]
        head = foot.copy(); head[:, 1] = y0+.0160; head[0, 0] += .0008; inn = np.array([0, 0, -sg*thick]); parts = [np.array([foot, head]), np.array([head, head+inn]), np.array([head+inn, foot+inn])]
        for g in parts: sheets.append(quads(g if sg > 0 else g[::-1]))
        for k in (0, -1): q = np.array([[foot[k], head[k]], [foot[k]+inn, head[k]+inn]]); sheets.append(quads(q if (k == 0) == (sg > 0) else q[::-1]))
    n = 28 if detailed else 12; mounts, bolts = [], []
    for sg in (1, -1):
        p = np.array([MOUNT[0], y0, sg*MOUNT[1]]); t = thick
        mounts.append(turned(p, [(.0040, -.006), (.0040, 0), (.0058, 0), (.0058, t+.0010), (.0050, t+.0022), (.0026, t+.0024), (.0022, t+.0016), (0, t+.0016)], n))
        bolts.append(turned(p, [(.0021, t+.0014), (.0021, t+.0027), (.0017, t+.0031), (.0009, t+.0031), (.0009, t+.0020), (0, t+.0020)], n))
    return np.concatenate(sheets), np.concatenate(mounts), np.concatenate(bolts)


def make(name, detailed):
    d = np.load(f"{FROM}/{name}.npz"); v, f, view, kind = (d[k] for k in ("v", "f", "view", "kind")); tri = v[f]; c = tri.mean(1)
    # off: the moulded wing, and the torn scraps behind the back bumper and under the front wheels
    gone = (kind == WING) | (view >= 5) | ((kind == UNDER) & (c[:, 1] > .30) & (np.abs(c[:, 0]) < .185)) | ((kind == UNDER) & (np.abs(c[:, 1]-FRONT_Y) < .075) & (c[:, 2] < .036))
    gone |= (kind == POST) | (kind == CLIP); g = place(c); x = np.where(g[:, 0] > -.02, FRONT_X, FRONT_X-LENGTH)     # (nor the torn insides of the arches)
    r = np.hypot(g[:, 0]-x, g[:, 1]-AXLE_Y); view, kind = view.copy(), kind.copy(); lip = (kind == UNDER) & (r < .050) & (r > .0295) & (np.abs(g[:, 2]) > .0635) & (g[:, 0] > x)
    kind[lip] = PAINT; view[lip] = np.where(c[lip, 0] > 0, 0, 1)                      # (their outer lips are paint, though)
    gone |= (kind == UNDER) & (r < .062) & (np.abs(g[:, 2]) > .040)
    tri, view, kind = cut_windows(tri[~gone], view[~gone], kind[~gone]); ok = kind != GONE; tri, view, kind = tri[ok], view[ok], kind[ok]; game = place(tri.reshape(-1, 3)).reshape(-1, 3, 3)
    fill, v, at, off, y0 = fill_posts(game[kind == PAINT], .0022 if detailed else .0045); ok = np.ones(len(game), bool); ok[np.nonzero(kind == PAINT)[0][off]] = False
    return np.concatenate([tri[ok], source(fill)]), np.concatenate([game[ok], fill]), np.r_[view[ok], v], np.r_[kind[ok], np.full(len(fill), PAINT)], (at, y0)


def inside(game, kind):
    """the painted shell's other side, a little way in: dark, as if backed with black"""
    t = game[kind == PAINT]; c = t.mean(1); x = np.where(c[:, 0] > -.02, FRONT_X, FRONT_X-LENGTH)       # (not by the edges, where it would show past them)
    t = t[(np.hypot(c[:, 0]-x, c[:, 1]-AXLE_Y) > .041) & (c[:, 1] > .016) & ~((c[:, 0] < -.168) & (c[:, 1] < .056))]; n = normals(t, 180); return (t-n*.0009)[:, ::-1]


def write_car(name, out, detailed):
    tri, game, view, kind, at = make(name, detailed); body = game[kind == PAINT]; n = normals(game, 62); clear, mounts, bolts = rear_wing(at[1], detailed); rods, clips = posts_and_clips(at[0], detailed)
    uv = np.zeros((len(tri), 3, 2)); p = kind == PAINT
    for k in VIEWS: m = p & (view == k); uv[m] = uv_of(k, tri[m].reshape(-1, 3)).reshape(-1, 3, 2)
    lost = p & (view < 0); assert not lost.any(), lost.sum()
    whole = lambda t, a=40: bit(t, normals(t, a)); g = Glb(); black = kind == UNDER; under = [bit(game[black], n[black]), whole(mounts), whole(rods), whole(arches(body, detailed), 60)]
    if detailed: _, lg, _, lk, _ = make("lo", False); under.append(whole(inside(lg, lk), 180))
    else: under.append(floor())
    mats = [(g.material("MtcLivery", (1, 1, 1), .3), [bit(game[p], n[p], uv[p])]), (g.material("Underside", (.012, .012, .0135), .7), under),
        (g.material("Clip", (.90, .16, .012), .35), [whole(clips, 70)]), (g.material("Bolt", (.55, .55, .57), .3, .9), [whole(bolts)]),
        (g.material("Glass", (.012, .016, .02, .38 if detailed else .80), .04), [bit(game[kind == CLEAR], n[kind == CLEAR])]), (g.material("ClearWing", (.80, .88, .92, .30), .04), [whole(clear, 30)])]
    g.node("Body", parts=mats)
    if detailed: g.node("Floor", parts=[(mats[1][0], [floor()])])
    d, binary = read(os.path.join(OUT, "mtc_car.glb")); w = next(x for x in d["nodes"] if x["name"] == "Wheel"); parts = []
    for q in d["meshes"][w["mesh"]]["primitives"]:
        m = d["materials"][q["material"]]; b = m["pbrMetallicRoughness"]; a = q["attributes"]
        parts.append((g.material(m["name"], b["baseColorFactor"][:3], b["roughnessFactor"], b["metallicFactor"]), [(array(d, binary, a["POSITION"]), array(d, binary, a["NORMAL"]), array(d, binary, q["indices"]).astype(np.int64), None)]))
    g.node("Wheel", parts=parts)
    for x in d["nodes"]:
        if x["name"] in ("WheelFR", "WheelFL", "WheelRR", "WheelRL"): g.node(x["name"], x["translation"])
    write(out, g.d, g.b); print(out, "%.0f KB" % (os.path.getsize(out)/1024), sum(g.d["accessors"][q["indices"]]["count"] for m in g.d["meshes"] for q in m["primitives"])//3, "triangles", game.reshape(-1, 3).min(0).round(4), game.reshape(-1, 3).max(0).round(4))


if __name__ == "__main__":
    write_car("lo", os.path.join(OUT, "mtc_b_car.glb"), False); write_car("hi", os.path.join(OUT, "mtc_b_car_hi.glb"), True)
