"""The GT cars' shells: smooth, rounded coupes of our own (no maker's or car's design), the size
and general shape of a 1:12 lexan GT shell. Each is one skin, a curve round the car at every
point along it, cut away over the wheels; its windows, lights and vents are cut into that skin.
tools/gt12/stand_in.py makes the cars with it.
"""
import numpy as np
from stand_in import FRONT, REAR, Mesh, clip, grid, smooth

SILL = 0.0050
ROUND = 5.0                            # how square its shoulders are (2: an ellipse)


def hill(v, mid, wide):
    return np.exp(-((v - mid) / wide) ** 2)


def curve(points, x):
    """A smooth line through [(x, value)], that doesn't swing past them, and straight on beyond its ends."""
    p = np.array(sorted(points)); X, Y = p.T; x = np.asarray(x, float)
    h, d = np.diff(X), np.diff(Y) / np.diff(X)
    m = np.concatenate([[d[0]], np.zeros(len(X) - 2), [d[-1]]])
    for i in range(1, len(X) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    i = np.clip(np.searchsorted(X, x) - 1, 0, len(h) - 1); t = (x - X[i]) / h[i]; u = np.clip(t, 0, 1)
    y = (1 + 2 * u) * (1 - u) ** 2 * Y[i] + u * (1 - u) ** 2 * h[i] * m[i] + u * u * (3 - 2 * u) * Y[i + 1] + u * u * (u - 1) * h[i] * m[i + 1]
    return y + np.where(t < 0, (x - X[0]) * m[0], 0) + np.where(t > 1, (x - X[-1]) * m[-1], 0)


def over(a, b, k=0.0045):
    """The higher of two, with a fillet between."""
    return 0.5 * (a + b + np.sqrt((a - b) ** 2 + k * k))


class Shell:
    def __init__(self, c, half, wheel):
        self.c, self.half, self.arch = c, half, wheel + 0.0035
        self.wheel = wheel

    # --- Its shape ---------------------------------------------------------------------
    def width(self, x):
        """Half its width: a rounded nose and tail, a waist behind the front wheels, and a lip round each."""
        c = self.c
        w = self.half - curve(c["waist"], x)
        for at in (FRONT, REAR):
            w = w + 0.0010 * hill(np.abs(x - at), self.arch + 0.001, 0.0060)
        front = np.clip((x - (c["nose"] - c["blunt"])) / c["blunt"], 0, 1)
        back = np.clip(((c["tail"] + 0.022) - x) / 0.022, 0, 1)
        return w * (1 - front ** 3.2) ** (1 / 3.2) * (1 - back ** 3.0) ** (1 / 3.0)

    def deck(self, x, z):
        """The body under the cabin: from its middle out to its wings."""
        c = self.c; az = np.abs(z)
        out = smooth(0.036, 0.064, az)
        y = curve(c["middle"], x) * (1 - out) + curve(c["wings"], x) * out
        return y - c["scoop"] * hill(x, FRONT + 0.034, 0.026) * hill(az, 0.026, 0.016)

    def cabin(self, x, z):
        """The cabin's height, how far across it that is (1: its foot), and how far along (the screen wraps round)."""
        c = self.c
        at = x + 5.0 * z ** 2 * smooth(-0.02, 0.05, x)
        q = np.abs(z) / curve(c["cab"], x)
        low = curve(c["middle"], x) - 0.006
        up = np.maximum(1 - np.minimum(q, 1) ** 4.6, 0) ** 0.80
        return low + (curve(c["roof"], at) - 0.0022 * q ** 2 - low) * up - 0.15 * np.maximum(q - 1, 0), q, at

    def height(self, x, z, share=None):
        """The skin's height; share: how much of it's left at that point across (worked out if not given)."""
        if share is None:
            share = (1 - np.clip(np.abs(z) / np.maximum(self.width(x), 1e-6), 0, 1) ** ROUND) ** (1 / ROUND)
        y = SILL + (self.deck(x, z) - SILL) * share
        return np.where(np.abs(z) < 0.95 * self.width(x), over(y, self.cabin(x, z)[0]), y)

    def foot(self, x):
        """The bottom edge: the sill, or the wheel's opening."""
        y = np.full_like(x, SILL)
        for at in (FRONT, REAR):
            r = self.arch
            y = np.where(np.abs(x - at) < r, self.wheel + np.sqrt(np.maximum(0, r * r - (x - at) ** 2)), y)
        return np.maximum(y, SILL + 0.0110 * smooth(self.c["tail"] + 0.022, self.c["tail"], x))

    # --- What's cut into it (above 0 inside) ---------------------------------------------
    def glass(self, P):
        c = self.c; x, y, z = P.T
        cab, q, at = self.cabin(x, z)
        clear = cab - self.deck(x, z) - 0.0012          # (above the bodywork)
        top, end = c["screen"], c["back"]
        front = np.minimum.reduce([at - top, (0.745 - q) * 0.05, c["foot"] - 0.003 - at, clear + 0.0010])
        back = np.minimum.reduce([end[0] - x, x - end[1], (0.66 - q) * 0.05, clear])
        a, b = c["side"]                                # (its bottom edge climbs to a point behind)
        line = curve([(c["foot"], c["sill"][0]), (a, c["sill"][1]), (b, c["sill"][2])], x)
        side = np.minimum.reduce([(q - 0.800) * 0.05, y - line, x - b, c["foot"] - 0.020 - at])
        return np.maximum.reduce([front, back, side])

    def housing(self, P):
        """Round a headlamp: swept back up the wing. (how far inside, how far along, how far across)"""
        x, y, z = P.T; n = self.c["nose"]; az = np.abs(z)
        u = (x - (n - 0.040)) / 0.0210
        v = (az - 0.0540 - 0.66 * (n - 0.040 - x)) / (0.0068 * (1.10 - 0.40 * u))
        return np.minimum(0.004 * (1 - np.abs(u) ** 2.4 - np.abs(v) ** 2.4), y - 0.016), u, v

    def lamps(self, P):
        g, u, v = self.housing(P)
        return np.minimum.reduce([g - 0.0012, 0.0016 - 0.0060 * np.abs(v - 0.10)])

    def tails(self, P):
        x, y, z = P.T; t = self.c["tail"]; az = np.abs(z)
        at = curve(self.c["middle"], t) - 0.0150
        return np.minimum.reduce([0.0020 - np.abs(y - at), az - 0.036, 0.074 - az, t + 0.018 - x])

    def black(self, P):
        """The nose's intakes, the splitter and diffuser, the panel round the back lamps, and the vents."""
        x, y, z = P.T; c = self.c; n, t = c["nose"], c["tail"]; az = np.abs(z)
        mouth = np.minimum.reduce([0.0042 - np.abs(y - 0.0128), 0.046 - az, x - (n - 0.040)])
        duct = np.minimum.reduce([0.0050 - np.abs(y - 0.0138), 0.0085 - np.abs(az - 0.0600), x - (n - 0.055)])
        under = np.minimum(t + 0.022 - x, 0.0235 - y)
        at = curve(c["middle"], t) - 0.0150
        panel = np.minimum.reduce([0.0060 - np.abs(y - at), az - 0.030, 0.078 - az, t + 0.018 - x])
        splitter = np.minimum(0.0072 - y, x - (FRONT + self.arch + 0.004))
        sill = np.minimum.reduce([0.0085 - y, FRONT - self.arch - 0.003 - x, x - (REAR + self.arch + 0.003)])
        vents = np.full_like(x, -1.0)
        for k in range(4):              # over the front wheels
            vents = np.maximum(vents, np.minimum.reduce([0.0016 - np.abs(x - (FRONT - 0.014 + 0.0065 * k) + 0.35 * (az - 0.062)), 0.0080 - np.abs(az - 0.062), y - 0.030]))
        hole = lambda x0, y0, a, b, lean: np.minimum(0.004 * (1 - np.abs((x - x0 - lean * (y - y0)) / a) ** 2.6 - np.abs((y - y0) / b) ** 2.6), az - 0.055)
        vents = np.maximum(vents, hole(FRONT - self.arch - 0.017, 0.0270, 0.0052, 0.0095, 0.30)) # behind the front wheels
        if c["engine"] == "front":      # a pair of nostrils in the bonnet
            vents = np.maximum(vents, np.minimum.reduce([0.0060 - np.abs(x - 0.118 - 0.4 * (az - 0.022)), 0.0085 - np.abs(az - 0.022), y - 0.025]))
        else:                           # an intake ahead of each back wheel
            vents = np.maximum(vents, hole(REAR + self.arch + 0.020, 0.0390, 0.0065, 0.0095, 0.45))
        return np.maximum.reduce([self.housing(P)[0], mouth, duct, under, panel, splitter, sill, vents])

    # --- Making it -----------------------------------------------------------------------
    def skin(self):
        c = self.c; n, t = c["nose"], c["tail"]
        ends = np.concatenate([n - 0.045 * np.linspace(0, 1, 30) ** 4, t + 0.022 * np.linspace(0, 1, 30) ** 4])
        edges = np.concatenate([[at + s * self.arch * (1 + e) for e in (-1e-3, 1e-3)] for at in (FRONT, REAR) for s in (-1, 1)])
        round_ = np.concatenate([at - self.arch * np.cos(np.linspace(0.02, np.pi - 0.02, 28)) for at in (FRONT, REAR)])
        x = np.unique(np.round(np.concatenate([np.linspace(t, n, 90)[1:-1], ends, edges, round_]), 10))
        w = self.width(x); foot = self.foot(x)
        turn = 0.93                    # (across the top by distance, then round the shoulder by angle)
        a0 = np.arcsin(turn ** (ROUND / 2))
        flat = np.concatenate([np.linspace(0, 0.36, 12)[:-1], np.linspace(0.36, 0.84, 44)[:-1], np.linspace(0.84, turn, 7)[:-1]])
        lift = np.maximum(self.deck(x, w) - SILL, 1e-5)
        a1 = np.arccos(np.clip((foot - SILL) / lift, 0, 1) ** (ROUND / 2))
        rows = [(np.full_like(x, f), np.full_like(x, (1 - f ** ROUND) ** (1 / ROUND))) for f in flat]
        for k in np.linspace(0, 1, 20):
            a = a0 + (np.maximum(a1, a0 + 1e-4) - a0) * k
            rows.append((np.sin(a) ** (2 / ROUND), np.maximum(np.cos(a), 0) ** (2 / ROUND)))
        half = []
        for f, share in rows:
            z = f * w
            y = self.height(x, z, share)
            low = np.clip(1 - (y - SILL) / lift, 0, 1)
            half.append(np.stack([x, y, z * (1 - 0.030 * low ** 2)], 1))
        half = np.stack(half, 1)       # [along, across, 3]
        other = half[:, :0:-1] * [1, 1, -1]
        V = np.concatenate([other, half], 1)
        return V.reshape(-1, 3), grid(V.shape[0], V.shape[1])

    def build(self, uv):
        m = Mesh(); V, F = self.skin()
        way = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if way[:, 1].sum() < 0:
            F = F[:, ::-1]
        parts, P, rest = [], V, F
        for mat, g in (("Glass", self.glass), ("Lamp", self.lamps), ("Tail", self.tails), ("Underside", self.black)):
            count = len(P)
            P, inside, rest = clip(P, rest, g(P))
            parts.append((mat, inside))
        parts.append(("LmpLivery", rest))
        n = np.zeros_like(P)           # (smoothed as one skin, or the cuts would show as creases)
        for _, f in parts:
            face = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
            for k in range(3):
                np.add.at(n, f[:, k], face)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        for mat, f in parts:
            m.parts.setdefault(mat, []).append((P.astype(np.float32), n.astype(np.float32), uv(P).astype(np.float32), f))
        m.parts["Underside"].append(((V - 0.0010 * n[:len(V)]).astype(np.float32), -n[:len(V)].astype(np.float32), uv(V).astype(np.float32), F[:, ::-1]))
        return m


def blob(m, mat, at, size, uv, n=14):
    """A rounded lump (a mirror)."""
    a, b = np.meshgrid(np.linspace(0, np.pi, n), np.linspace(0, 2 * np.pi, 2 * n), indexing="ij")
    f = lambda v: np.sign(v) * np.abs(v) ** 0.75
    V = np.stack([f(np.sin(a) * np.cos(b)), f(np.cos(a)), f(np.sin(a) * np.sin(b))], -1).reshape(-1, 3) * size + at
    m.add(mat, V, grid(n, 2 * n, True), uv(V))


def plate(m, mat, outline, z, thick, uv):
    """A flat plate standing along the car: its outline (x, y), going round it."""
    o = np.array(outline); k = len(o); mid = o.mean(0)
    for side in (-1, 1):
        V = np.column_stack([np.vstack([o, mid]), np.full(k + 1, z + side * thick / 2)])
        F = np.array([[i, (i + 1) % k, k] for i in range(k)])
        nz = np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]])[2]
        m.add(mat, V, F if nz * side > 0 else F[:, ::-1], uv(V))
    V = np.concatenate([np.column_stack([o, np.full(k, z + s * thick / 2)]) for s in (-1, 1)])
    F = np.array([[i, (i + 1) % k, i + k] for i in range(k)] + [[(i + 1) % k, (i + 1) % k + k, i + k] for i in range(k)])
    out = V[F].mean(1)[:, :2] - mid; nn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, :2]
    m.add(mat, V, F if (out * nn).sum() > 0 else F[:, ::-1], uv(V))


def rounded(points, n=7, r=0.25):
    """An outline with its corners rounded off."""
    p = np.array(points, float); out = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        s, e = b + (a - b) * r, b + (c - b) * r
        for t in np.linspace(0, 1, n):
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e)
    return out


def wing(m, c, plates, uv):
    """A curved wing on two thin stays, between rounded end plates."""
    t, y = c["tail"], c["wing"]; chord = 0.032; x0 = t - 0.020
    u = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, 18))
    thick = 0.0042 * (1.48 * np.sqrt(u) - 0.63 * u - 1.76 * u ** 2 + 1.42 * u ** 3 - 0.51 * u ** 4) * 2.4 * 0.5
    camber = 0.0050 * (1 - u) ** 2 - 0.0012 * np.sin(np.pi * u)
    loop = np.concatenate([np.stack([x0 + chord * u, y + camber + thick * 0.55], 1), np.stack([x0 + chord * u, y + camber - thick * 0.45 - 0.0003], 1)[::-1]])
    zs = np.linspace(-(plates - 0.0004), plates - 0.0004, 25)
    V = np.stack([np.column_stack([loop, np.full(len(loop), z)]) + [0, -0.0022 * (z / plates) ** 2, 0] for z in zs])
    V = np.concatenate([V, V[:, :1]], 1)
    F = grid(V.shape[0], V.shape[1]); V = V.reshape(-1, 3)
    mid = V.mean(0); nn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if ((V[F].mean(1) - mid)[:, :2] * nn[:, :2]).sum() < 0:
        F = F[:, ::-1]
    m.add("LmpLivery", V, F, plain(V))
    for side in (-1, 1):
        plate(m, "LmpLivery", rounded([(x0 - 0.003, y + 0.007), (x0 + chord + 0.002, y + 0.0035), (x0 + chord + 0.003, y - 0.007), (x0 + 0.004, y - 0.014)], r=0.3), side * plates, 0.0016, plain)
        low = curve(c["middle"], t) - 0.006
        plate(m, "Underside", [(x0 + 0.010, y - 0.0002), (x0 + 0.024, y - 0.0012), (x0 + 0.030, y - 0.010), (x0 + 0.046, low), (x0 + 0.030, low), (x0 + 0.016, y - 0.012)], side * 0.034, 0.0016, uv)


def plain(v):
    """All in the livery's main colour."""
    return np.full((len(np.asarray(v)), 2), 0.5)


def body(c, half, plates, wheel):
    """The whole body, for stand_in.save()."""
    s = Shell(c, half, wheel)
    uv = lambda v: np.stack([(np.asarray(v)[:, 0] - c["tail"]) / (c["nose"] - c["tail"]), 0.5 + np.asarray(v)[:, 2] / 0.19], 1)
    m = s.build(uv)
    wing(m, c, plates, uv)
    xm = c["foot"] - 0.036
    zm = float(curve(c["cab"], xm)) + 0.011
    ym = float(s.height(np.array(xm), np.array(zm)))
    for side in (-1, 1):
        blob(m, "LmpLivery", np.array([xm, ym + 0.0085, side * zm]), np.array([0.0048, 0.0038, 0.0072]), uv)
        plate(m, "Underside", [(xm - 0.002, ym + 0.006), (xm + 0.002, ym + 0.006), (xm + 0.004, ym - 0.002), (xm - 0.003, ym - 0.002)], side * (zm - 0.003), 0.0014, uv)
        for z in (0.018, 0.040):       # the diffuser's fins
            plate(m, "Underside", [(c["tail"] + 0.002, 0.0055), (c["tail"] + 0.030, 0.0055), (c["tail"] + 0.030, 0.012), (c["tail"] + 0.004, 0.016)], side * z, 0.0010, uv)
    n = 40; a = np.linspace(-1, 1, n)  # the splitter, following the nose round
    w = 0.074
    edge = np.column_stack([c["nose"] + 0.0035 - c["blunt"] * (1 - (1 - np.abs(a) ** 3.2) ** (1 / 3.2)) * 0.86, a * w])
    back = np.column_stack([np.full(n, c["nose"] - 0.050), a * w])
    for y, up in ((0.0056, True), (0.0042, False)):
        V = np.concatenate([np.column_stack([edge[:, 0], np.full(n, y), edge[:, 1]]), np.column_stack([np.minimum(back[:, 0], edge[:, 0]), np.full(n, y), back[:, 1]])])
        F = np.array([[i, i + 1, i + n] for i in range(n - 1)] + [[i + 1, i + 1 + n, i + n] for i in range(n - 1)])
        ny = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1].sum()
        m.add("Underside", V, F if (ny > 0) == up else F[:, ::-1], uv(V))
    return m
