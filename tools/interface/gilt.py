"""Carved gilt wood, navy enamel, parchment and velvet for the interface.

Every ornament is modelled as a height field out of a few strokes (mouldings, rings,
leaf blades, star rivets, gems) and lit by one studio light, so that all frames of the
interface look as if one carver had made them. Sizes are in interface units; `px` is
the number of picture pixels per unit.
"""
import math
import numpy as np
import cv2

SS = 2
GOLD = [(11, (30, 5, 0)), (21, (47, 16, 1)), (32, (66, 27, 1)), (48, (92, 41, 3)), (60, (110, 55, 6)), (72, (128, 67, 8)), (86, (150, 82, 9)),
        (104, (176, 102, 14)), (125, (201, 126, 24)), (150, (226, 156, 42)), (184, (246, 194, 80)), (206, (253, 214, 112)), (224, (255, 231, 146)), (244, (255, 248, 196))]
GOLD = [(l / 255., c) for l, c in GOLD]
# How light and dark share the gold of the painted map corner, from the darkest to the brightest part.
SPREAD = ([0, .01, .05, .10, .20, .30, .40, .50, .60, .70, .80, .90, .95, .98, .997, 1.],
          [8, 14, 25, 36, 54, 69, 83, 98, 116, 137, 162, 194, 214, 229, 243, 250])
SAPPHIRE = [(0.0, (4, 10, 34)), (.25, (12, 36, 96)), (.5, (28, 78, 172)), (.75, (92, 150, 226)), (1.0, (232, 246, 255))]
SILVER = [(0.0, (12, 16, 20)), (.2, (44, 56, 66)), (.45, (104, 120, 132)), (.7, (170, 184, 192)), (.9, (226, 234, 238)), (1.0, (255, 255, 255))]


def ramp(value, stops):
    v = np.clip(value, 0, 1)
    xs = [s[0] for s in stops]
    return np.stack([np.interp(v, xs, [s[1][k] for s in stops]) for k in range(3)], -1).astype(np.float32)


def blur(a, sigma):
    if sigma < .2:
        return a
    # Wide blurs at a quarter of the size look the same.
    if sigma > 10:
        s = cv2.resize(a, None, fx=.25, fy=.25, interpolation=cv2.INTER_AREA)
        s = cv2.GaussianBlur(s, (0, 0), sigma / 4, borderType=cv2.BORDER_REPLICATE)
        return cv2.resize(s, (a.shape[1], a.shape[0]), interpolation=cv2.INTER_LINEAR)
    return cv2.GaussianBlur(a, (0, 0), sigma, borderType=cv2.BORDER_REPLICATE)


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed)
    n = r.random((max(2, int(h / cell) + 2), max(2, int(w / cell) + 2))).astype(np.float32)
    return cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC)


def bezier(*p, n=40):
    p = [np.array(q, float) for q in p]
    t = np.linspace(0, 1, n)[:, None]
    if len(p) == 2:
        return p[0] * (1 - t) + p[1] * t
    if len(p) == 3:
        return p[0] * (1 - t) ** 2 + 2 * p[1] * t * (1 - t) + p[2] * t ** 2
    return p[0] * (1 - t) ** 3 + 3 * p[1] * t * (1 - t) ** 2 + 3 * p[2] * t ** 2 * (1 - t) + p[3] * t ** 3


def bump(u, c, hw, h):
    return h * np.sqrt(np.clip(1 - ((u - c) / hw) ** 2, 0, 1))


# Cross sections: u runs from -1 (outer edge) to 1 (inner edge); heights are shares of the width.
def cable(u):
    return np.maximum.reduce([bump(u, 0, 1.0, .52), .20 * np.ones_like(u) * (np.abs(u) < 1)])


def moulding(u):
    base = .16 * np.ones_like(u)
    return np.maximum.reduce([base, bump(u, -.74, .25, .34), bump(u, -.10, .44, .66), bump(u, .52, .16, .34), bump(u, .86, .13, .20)])


def frame(u):
    """Outer bead, a broad rounded body and a bright inner lip."""
    return np.maximum.reduce([.10 * np.ones_like(u), bump(u, -.83, .17, .50), bump(u, -.12, .52, .64), bump(u, .72, .26, .46)])


def hoop(u):
    """Rounded ring with a fine inner lip."""
    return np.maximum.reduce([.12 * np.ones_like(u), bump(u, -.20, .80, .62), bump(u, .82, .18, .30)])


def thin(u):
    return np.maximum.reduce([.14 * np.ones_like(u), bump(u, -.35, .62, .58), bump(u, .70, .28, .30)])


class Relief:
    def __init__(self, w, h, px=2.5):
        self.px = px
        self.k = px * SS
        self.W = int(round(w * self.k))
        self.H = int(round(h * self.k))
        self.z = np.zeros((self.H, self.W), np.float32)
        self.m = np.zeros((self.H, self.W), np.float32)
        self.gem = np.zeros((self.H, self.W), np.float32)
        self.under = np.zeros((self.H, self.W, 4), np.float32)   # premultiplied paint beneath the gold
        self.over = np.zeros((self.H, self.W, 4), np.float32)

    # ---- helpers
    def window(self, x0, y0, x1, y1):
        k = self.k
        a = max(0, int(math.floor(x0 * k)) - 2); b = min(self.W, int(math.ceil(x1 * k)) + 3)
        c = max(0, int(math.floor(y0 * k)) - 2); d = min(self.H, int(math.ceil(y1 * k)) + 3)
        if b <= a or d <= c:
            return None
        gx, gy = np.meshgrid((np.arange(a, b, dtype=np.float32) + .5) / k, (np.arange(c, d, dtype=np.float32) + .5) / k)
        return (slice(c, d), slice(a, b)), gx, gy

    def put(self, sl, height, cover, gem=False):
        z = self.z[sl]
        lift = np.where(cover > .02, height, -1e3)
        top = lift > z
        self.z[sl] = np.where(top, z + (lift - z) * np.clip(cover, 0, 1), z)
        self.m[sl] = np.maximum(self.m[sl], cover)
        if gem:
            self.gem[sl] = np.maximum(self.gem[sl], cover)
        else:
            self.gem[sl] = np.where(top, self.gem[sl] * (1 - cover), self.gem[sl])

    def clip(self, mask):
        """Cuts everything carved so far back to a shape."""
        self.m *= mask; self.gem *= mask
        self.z = np.where(mask > .5, self.z, 0)

    # ---- strokes
    def ring(self, cx, cy, r, w, profile=cable, lift=0., depth=1.):
        """r: middle of the ring, w: full width."""
        o = r + w
        got = self.window(cx - o, cy - o, cx + o, cy + o)
        if got is None:
            return
        sl, gx, gy = got
        d = np.hypot(gx - cx, gy - cy) - r
        u = np.clip(-d / (w * .5), -1, 1)
        self.put(sl, lift + profile(u) * w * depth, np.clip((w * .5 - np.abs(d)) * self.k + .5, 0, 1))

    def disc(self, cx, cy, r, h, lift=0., power=2.):
        got = self.window(cx - r, cy - r, cx + r, cy + r)
        if got is None:
            return
        sl, gx, gy = got
        q = np.hypot(gx - cx, gy - cy) / r
        self.put(sl, lift + h * np.sqrt(np.clip(1 - q ** power, 0, 1)), np.clip((1 - q) * r * self.k + .5, 0, 1))

    def rim(self, mask, w, profile=moulding, lift=0., depth=1.):
        """Moulding along the edge of a filled shape (mask at working size)."""
        solid = (mask > .5).astype(np.uint8)
        d = cv2.distanceTransform(solid, cv2.DIST_L2, cv2.DIST_MASK_PRECISE).astype(np.float32) / self.k
        d = blur(d, .8)
        u = np.clip(d / (w * .5) - 1, -1, 1)
        cover = np.clip((w - d) * self.k + .5, 0, 1) * np.clip(mask, 0, 1)
        self.put((slice(0, self.H), slice(0, self.W)), lift + profile(u) * w * depth, cover)

    def stroke(self, pts, width, shape, lift=0., gem=False):
        """pts: spine; width(t): half width; shape(u, t, w): height."""
        pts = np.asarray(pts, np.float32)
        n = len(pts)
        ts = np.linspace(0, 1, n)
        ws = np.array([max(0., width(t)) for t in ts], np.float32)
        o = float(ws.max()) + .6
        got = self.window(pts[:, 0].min() - o, pts[:, 1].min() - o, pts[:, 0].max() + o, pts[:, 1].max() + o)
        if got is None:
            return
        sl, gx, gy = got
        best = np.full(gx.shape, 1e9, np.float32); side = np.zeros_like(best); at = np.zeros_like(best)
        for i in range(n - 1):
            ax, ay = pts[i]; dx, dy = pts[i + 1] - pts[i]
            l2 = dx * dx + dy * dy
            if l2 < 1e-9:
                continue
            q = np.clip(((gx - ax) * dx + (gy - ay) * dy) / l2, 0, 1)
            ex = gx - ax - q * dx; ey = gy - ay - q * dy
            d2 = ex * ex + ey * ey
            near = d2 < best
            best = np.where(near, d2, best)
            side = np.where(near, np.sign(dx * ey - dy * ex), side)
            at = np.where(near, (i + q) / (n - 1), at)
        d = np.sqrt(best)
        w = np.interp(at, ts, ws).astype(np.float32)
        cover = np.clip((w - d) * self.k + .5, 0, 1) * (w > .02)
        u = np.clip(d / np.maximum(w, 1e-3), 0, 1) * side
        self.put(sl, lift + shape(u, at, w), cover, gem)

    def wire(self, pts, w0, w1=None, lift=0., h=1.):
        w1 = w0 if w1 is None else w1
        self.stroke(pts, lambda t: w0 + (w1 - w0) * t, lambda u, t, w: h * w * np.sqrt(np.clip(1 - u * u, 0, 1)) + .1 * w, lift)

    def blade(self, a, b, w, bend=0., lift=0., h=1., tip=.9):
        """One carved leaf from a to b, pointed like a flame; bend rolls its tip to the side."""
        a = np.array(a, float); b = np.array(b, float); v = b - a; l = math.hypot(*v)
        nrm = np.array([-v[1], v[0]]) / max(l, 1e-6)
        c1 = a + v * .34 - nrm * bend * l * .55; c2 = a + v * .74 - nrm * bend * l * .95
        pts = bezier(a, c1, c2, b, n=28)

        def width(t):
            if t <= 0 or t >= 1:
                return 0.
            rise = min(1., t / .36) ** .62
            fall = 1. if t < .36 else (1 - ((t - .36) / .64) ** 1.55)
            return w * (rise * fall * .90 + .10 * (1 - t))

        def shape(u, t, ww):
            q = np.abs(u)
            body = .62 + .38 * np.sqrt(np.clip(1 - q ** 2.6, 0, 1)) - .30 * q ** 1.5
            crease = .46 * np.exp(-(u / .15) ** 2) * np.clip(1.08 - t, 0, 1)
            slant = .20 * u * np.sign(bend if bend else 1.)
            edge = np.clip((1 - q) * 6, 0, 1)
            return (h * (.55 * w + .45 * ww) * (body - crease + slant) * .62 + tip * w * .55 * t * t) * edge + .25
        self.stroke(pts, width, shape, lift)

    def spray(self, stem, blades, size, w, spread=48., lift=0., taper=.55, curl=.16, first=.10, lead=True, stem_w=1.1):
        """Leaves left and right of a stem, the last one at its tip."""
        stem = np.asarray(stem, float)
        n = len(stem)
        self.wire(stem, stem_w, stem_w * .45, lift)
        for i in range(blades):
            t = first + (1 - first) * (i / max(1, blades)) * .92
            j = min(n - 2, int(t * (n - 1)))
            p = stem[j]; g = stem[j + 1] - stem[j]; ang = math.atan2(g[1], g[0])
            s = 1 if i % 2 else -1
            length = size * (1 - (1 - taper) * t)
            a = ang + s * math.radians(spread * (1 - .30 * t))
            q = p + length * np.array([math.cos(a), math.sin(a)])
            self.blade(p, q, w * (1 - .38 * t), -s * curl, lift + .12 * i + .2)
        if lead:
            g = stem[-1] - stem[-4]; g = g / max(1e-6, math.hypot(*g))
            self.blade(stem[-2], stem[-1] + g * size * taper * .95, w * .72, .03, lift + .12 * blades + .5)

    def star(self, cx, cy, r, h=None, p=.62, lift=0., turn=0., squash=1.):
        h = r * .55 if h is None else h
        got = self.window(cx - r * 1.5, cy - r * 1.5, cx + r * 1.5, cy + r * 1.5)
        if got is None:
            return
        sl, gx, gy = got
        x = gx - cx; y = (gy - cy) / squash
        if turn:
            c, s = math.cos(turn), math.sin(turn)
            x, y = x * c + y * s, y * c - x * s
        q = np.power(np.power(np.abs(x) + 1e-4, p) + np.power(np.abs(y) + 1e-4, p), 1 / p) / r
        self.put(sl, lift + h * np.clip(1 - q, 0, 1) + .35, np.clip((1 - q) * r * self.k * .7 + .5, 0, 1))

    def ray(self, cx, cy, angle, length, w, h=1.2, lift=0.):
        a = np.array([cx, cy]); b = a + length * np.array([math.cos(angle), math.sin(angle)])
        self.stroke(bezier(a, b, n=8), lambda t: w * (1 - t), lambda u, t, ww: h * ww * (1 - np.abs(u)) + .2 + .5 * (1 - t) * h, lift)

    def jewel(self, cx, cy, r, squash=1.25, setting=.42, lift=0.):
        """A cut sapphire in a gilt setting."""
        got = self.window(cx - r * 2, cy - r * 2.2, cx + r * 2, cy + r * 2.2)
        if got is None:
            return
        sl, gx, gy = got
        q = (np.abs(gx - cx) + np.abs(gy - cy) / squash) / (r * (1 + setting))
        self.put(sl, lift + r * .5 * np.clip((1 - q) * 5, 0, 1), np.clip((1 - q) * r * self.k * .7 + .5, 0, 1))
        q = (np.abs(gx - cx) + np.abs(gy - cy) / squash) / r
        self.put(sl, lift + r * .5 + r * .75 * np.minimum(np.clip(1 - q, 0, 1) * 1.6, .62) + .2, np.clip((1 - q) * r * self.k * .7 + .5, 0, 1), True)

    def beads(self, pts, r, step, lift=0.):
        pts = np.asarray(pts, float)
        seg = np.hypot(*(pts[1:] - pts[:-1]).T); run = np.concatenate([[0], np.cumsum(seg)])
        n = max(1, int(run[-1] / step))
        for i in range(n + 1):
            s = run[-1] * i / n
            self.disc(float(np.interp(s, run, pts[:, 0])), float(np.interp(s, run, pts[:, 1])), r, r * .9, lift)

    def polygon(self, pts):
        """Filled mask of a closed outline, with soft edges."""
        m = np.zeros((self.H, self.W), np.uint8)
        q = np.round(np.asarray(pts, float) * self.k * 16).astype(np.int32)
        cv2.fillPoly(m, [q], 255, cv2.LINE_AA, 4)
        return m.astype(np.float32) / 255

    def disc_mask(self, cx, cy, r):
        gx, gy = np.meshgrid((np.arange(self.W, dtype=np.float32) + .5) / self.k, (np.arange(self.H, dtype=np.float32) + .5) / self.k)
        return np.clip((r - np.hypot(gx - cx, gy - cy)) * self.k + .5, 0, 1)

    def round_box(self, x, y, w, h, r):
        gx, gy = np.meshgrid((np.arange(self.W, dtype=np.float32) + .5) / self.k, (np.arange(self.H, dtype=np.float32) + .5) / self.k)
        qx = np.abs(gx - x - w / 2) - w / 2 + r; qy = np.abs(gy - y - h / 2) - h / 2 + r
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
        return np.clip(-d * self.k + .5, 0, 1).astype(np.float32)

    # ---- paint
    def lay(self, rgb, alpha, over=False):
        """Paints a colour (array or tuple, 0-255) with a mask beneath or above the gold."""
        target = self.over if over else self.under
        a = np.clip(alpha, 0, 1)[..., None]
        c = np.broadcast_to(np.asarray(rgb, np.float32), target.shape[:2] + (3,))
        target[..., :3] = c * a + target[..., :3] * (1 - a)
        target[..., 3:] = a + target[..., 3:] * (1 - a)

    def enamel(self, mask, seed=1, light=(.5, .3), top=(27, 60, 92), low=(8, 20, 34), grain=1., reach=.75):
        """Dark blue enamel: lighter where the light falls, cloudy, darker towards its frame."""
        ys, xs = np.where(mask > .5)
        if len(ys) == 0:
            return
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        gx, gy = np.meshgrid((np.arange(self.W) - x0) / max(1, x1 - x0), (np.arange(self.H) - y0) / max(1, y1 - y0))
        d = np.hypot((gx - light[0]) * 1.0, (gy - light[1]) * 1.05).astype(np.float32)
        v = np.clip(1 - d / reach, 0, 1) ** 1.15
        cloud = .6 * noise(self.H, self.W, 34 * self.k, seed) + .3 * noise(self.H, self.W, 11 * self.k, seed + 1) + .1 * noise(self.H, self.W, 2.2 * self.k, seed + 2)
        fine = np.random.default_rng(seed + 3).normal(0, 1, (self.H, self.W)).astype(np.float32)
        fine = blur(fine, 1.1) * 2.2
        v = np.clip(v * .86 + (cloud - .5) * .34 * grain + fine * .012 * grain, 0, 1)[..., None]
        c = np.array(low, np.float32) * (1 - v) + np.array(top, np.float32) * v
        self.lay(c, mask)

    def spread(self, v, gilt):
        """Shares light and dark out as on the painted corner of the map."""
        on = (self.m > .9) & (self.gem < .1)
        if on.sum() < 400:
            return np.clip(v, 0, 1)
        some = np.sort(v[on][::max(1, int(on.sum() / 60000))])
        rank = np.interp(v, some, np.linspace(0, 1, len(some)))
        want = np.interp(rank, SPREAD[0], np.array(SPREAD[1]) / 255.)
        lo, hi = np.percentile(some, [2, 98])
        own = np.clip((v - lo) / max(hi - lo, 1e-3), 0, 1) * .84 + .06
        return np.clip(gilt * want + (1 - gilt) * own, 0, 1)

    def finish(self, light=(-.46, -.70, .55), shine=1., outline=.8, shadow=.55, crisp=.30, gilt=.72):
        """Lights the relief and returns an RGBA picture at the wanted size."""
        k = self.k
        z = self.z
        soft = blur(z, crisp * k * .55)
        zy = cv2.Sobel(soft, cv2.CV_32F, 0, 1, ksize=3, scale=.125) * k
        zx = cv2.Sobel(soft, cv2.CV_32F, 1, 0, ksize=3, scale=.125) * k
        nz = 1 / np.sqrt(1 + zx * zx + zy * zy); nx = -zx * nz; ny = -zy * nz
        l = np.array(light) / np.linalg.norm(light)
        lit = np.clip(nx * l[0] + ny * l[1] + nz * l[2], 0, 1)
        rx = 2 * nz * nx; ry = 2 * nz * ny; rz = 2 * nz * nz - 1
        key = np.exp(-(((rx - l[0] * .95) ** 2 + (ry - l[1] * .95) ** 2 + (rz - l[2]) ** 2) / .30))
        spark = np.exp(-(((rx - l[0]) ** 2 + (ry - l[1]) ** 2 + (rz - l[2] * .9) ** 2) / .05))
        warm = np.exp(-(((rx - .62) ** 2 + (ry - .66) ** 2 + (rz - .35) ** 2) / .16))
        sky = .5 - .5 * ry
        band = np.exp(-((ry - .12) / .20) ** 2) * (1 - nz)
        v = .10 + .34 * lit ** 1.2 + .20 * sky + .42 * key + .18 * warm - .16 * band
        # Crevices are dark, ridges catch the light.
        shade = np.zeros_like(z)
        for s, a in [(.9, .55), (2.4, .50), (6., .30)]:
            shade += a * np.clip((blur(z, s * k * .5) - z) / (s * .8), -.25, 1)
        v = v * (1 - np.clip(shade, -.12, .85))
        grain = noise(self.H, self.W, 7 * k, 71) - .5
        speck = blur(np.random.default_rng(72).normal(0, 1, z.shape).astype(np.float32), .9) * 1.8
        v = v * (1 + .16 * grain + .030 * speck)
        v = v + .30 * shine * spark
        v = self.spread(v, gilt)
        gold = ramp(v, GOLD)
        gem = self.gem[..., None]
        if self.gem.max() > 0:
            gold = gold * (1 - gem) + ramp(np.clip(.10 + .55 * lit + .65 * spark + .25 * warm + .2 * (sky - .5), 0, 1), SAPPHIRE) * gem
        cover = np.clip(self.m, 0, 1)
        # A dark line and a soft shadow set the gold off from what lies beneath.
        dark = np.clip(blur(cover, .55 * k) * 2.1, 0, 1) * outline
        move = np.float32([[1, 0, 1.1 * k], [0, 1, 1.7 * k]])
        cast = blur(cv2.warpAffine(cover, move, (self.W, self.H)), 1.5 * k) * shadow
        ua = self.under[..., 3]
        under = self.under[..., :3].copy()
        drop = (1 - (1 - dark) * (1 - cast))[..., None]
        under *= (1 - drop)
        under += np.array([7, 5, 6], np.float32) * drop * ua[..., None]
        out_a = np.clip(np.maximum(ua, dark * .92), 0, 1)[..., None]
        rgb = under + np.array([9, 6, 4], np.float32) * (out_a - ua[..., None])
        c = cover[..., None]
        rgb = gold * c + rgb * (1 - c); a = c + out_a * (1 - c)
        oa = self.over[..., 3:]
        rgb = self.over[..., :3] + rgb * (1 - oa); a = oa + a * (1 - oa)
        w = int(round(self.W / SS)); h = int(round(self.H / SS))
        rgb = cv2.resize(rgb.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA)
        a = cv2.resize(a.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA)
        col = np.where(a[..., None] > 1e-3, rgb / np.maximum(a[..., None], 1e-3), 0)
        # A slight unsharp mask keeps the carving crisp.
        soft = cv2.GaussianBlur(col, (0, 0), 1.0)
        col = np.clip(col + (col - soft) * .35, 0, 255)
        return np.dstack([col, a * 255]).clip(0, 255).astype(np.uint8)


def save(path, rgba, quality=92):
    from PIL import Image
    Image.fromarray(rgba, "RGBA").save(path, quality=quality, method=6, exact=False) if path.endswith("webp") else Image.fromarray(rgba, "RGBA").save(path)
