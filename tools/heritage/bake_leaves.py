"""Leafy twigs for the tree crowns, modelled leaf by leaf.

    python3 tools/heritage/bake_leaves.py assets/heritage/leaves [names ...]

Each picture is one twig growing from the bottom centre, colour with a clean
edge in alpha; <name>_shape.webp holds the normal in red and green, the
thickness that light shines through in blue and the height in alpha.
"""
import sys, os, math, ctypes
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_coverings as bc
from bake_coverings import srgb

HIGH = 1024
r = np.random.default_rng(5)


class Twig:
    def __init__(self):
        self.v, self.t, self.c, self.thin = [], [], [], []

    def add(self, pts, faces, colours, thin):
        n = len(self.v)
        self.v += [tuple(p) for p in pts]
        for f, c in zip(faces, colours):
            self.t.append([i + n for i in f]); self.c.append(c); self.thin.append(thin)

    def stick(self, a, b, ra, rb, z, colour):
        a, b = np.array(a), np.array(b)
        d = (b - a) / max(np.linalg.norm(b - a), 1e-6); s = np.array([-d[1], d[0]])
        pts = [(*(a - s * ra), z), (*a, z + ra), (*(a + s * ra), z), (*(b - s * rb), z), (*b, z + rb), (*(b + s * rb), z)]
        c = srgb(colour) * r.uniform(.8, 1.2)
        self.add(pts, [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4]], [c * .8, c * .8, c * 1.15, c * 1.15], .0)

    def leaf(self, at, way, length, half, colour, z, curl=.12, teeth=0):
        """Half outline as (along, across) from stalk to tip, mirrored."""
        way = np.array(way) / np.linalg.norm(way); s = np.array([-way[1], way[0]])
        half = [(x, y * (1 + (teeth * (-1) ** i if 0 < i < len(half) - 1 else 0))) for i, (x, y) in enumerate(half)]
        roll, tilt = r.normal(0, .35), r.normal(0, .18)
        def put(x, y, up):
            p = np.array(at) + way * x * length + s * y * length
            return (*p, z + length * (up + roll * y * .6 + tilt * x * .5 - curl * x * x))
        base = srgb(colour) * r.uniform(.78, 1.22) * (1 + r.normal(0, .05, 3))
        n = len(half)
        pts = [put(x, 0, .0) for x, _ in half]
        for sgn in (1, -1): pts += [put(x, y * sgn * .52, .055 if y else 0) for x, y in half]
        for sgn in (1, -1): pts += [put(x, y * sgn, .02 if y else 0) for x, y in half]
        faces, col = [], []
        for side in (0, 1):
            for i in range(n - 1):
                for ring, (lo, hi) in enumerate(((0, (1 + side) * n), ((1 + side) * n, (3 + side) * n))):
                    a, b, c, d = lo + i, lo + i + 1, hi + i + 1, hi + i
                    shade = (1.10 if side else .86) * (1.12 if i % 2 else .92) * (1. if ring else 1.05)
                    faces += [[a, b, c], [a, c, d]]; col += [base * shade] * 2
        self.add(pts, faces, col, 1.)
        rib = [put(half[0][0], 0, .012), put(half[-1][0] * .92, 0, .012)]
        w = s * length * .011
        q = [(rib[0][0] - w[0], rib[0][1] - w[1], rib[0][2] + .002), (rib[0][0] + w[0], rib[0][1] + w[1], rib[0][2] + .002), (*rib[1][:2], rib[1][2] + .002)]
        self.add(q, [[0, 1, 2]], [np.clip(base * 1.6 + .02, 0, 1)], .4)

    def needle(self, at, way, length, width, colour, z):
        way = np.array(way) / np.linalg.norm(way); s = np.array([-way[1], way[0]]) * width
        a = np.array(at); m = a + way * length * .5 + s * r.normal(0, 1.2); b = a + way * length
        c = srgb(colour) * r.uniform(.7, 1.3)
        up = r.uniform(0, .02)
        self.add([(*(a - s * .7), z), (*(a + s * .7), z), (*(m + s), z + up), (*b, z + up), (*(m - s), z + up), (*m, z + up + width)],
                 [[0, 1, 5], [1, 2, 5], [0, 5, 4], [5, 2, 3], [4, 5, 3]], [c, c * 1.2, c * .8, c * 1.2, c * .8], .6)


OAK = [(0, .015), (.10, .05), (.20, .13), (.28, .10), (.40, .24), (.48, .15), (.60, .30), (.70, .18), (.82, .24), (.92, .13), (1., 0)]
BIRCH = [(0, .01), (.08, .20), (.18, .33), (.30, .36), (.44, .31), (.58, .23), (.72, .15), (.86, .07), (1., 0)]
LIME = [(-.06, .10), (.0, .28), (.14, .42), (.30, .45), (.48, .38), (.64, .26), (.80, .13), (.92, .045), (1.02, 0)]


def broad(shape, greens, size, wide, pairs, twigs, seed, bark='5b4a38', teeth=0., droop=0.):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    stem = [np.array([wide * .5, .0])]
    for i in range(10): stem.append(stem[-1] + (r.normal(0, .012), .088))
    for i in range(10): t.stick(stem[i], stem[i + 1], .0055 * (1 - i * .08), .0055 * (1 - i * .08 - .08), .0, bark)
    ends = [(stem[-1], np.array([r.normal(0, .15), 1.]))]
    for k in range(twigs):
        i = 1 + int(k * 8.4 / twigs)
        side = 1 if k % 2 else -1
        a = stem[i] + (stem[i + 1] - stem[i]) * r.random()
        ang = r.uniform(.55, 1.15) * side
        reach = wide * .46 * r.uniform(.62, 1.) * (1 - .42 * (i / 10) ** 2)
        d = np.array([math.sin(ang), math.cos(ang) - droop])
        b = a + d * reach * .55; c = b + (d + (side * .15, -.12 - droop)) * reach * .42
        t.stick(a, b, .0035, .0026, .004, bark); t.stick(b, c, .0026, .0014, .004, bark)
        n = pairs
        for j in range(n):
            f = (j + .6) / n
            p = a + (b - a) * f * 2 if f < .5 else b + (c - b) * (f * 2 - 1)
            sgn = 1 if j % 2 else -1
            w = d + np.array([-d[1], d[0]]) * sgn * r.uniform(.5, 1.3)
            ends.append((p, w))
        ends.append((c, d + r.normal(0, .3, 2)))
    for i in range(3, 10):
        for sgn in (-1, 1): ends.append((stem[i], np.array([sgn * r.uniform(.5, 1.2), r.uniform(.2, 1.) - droop])))
    order = r.permutation(len(ends))
    for q, e in enumerate(order):
        p, w = ends[e]
        L = size * r.uniform(.72, 1.18)
        w = w / np.linalg.norm(w)
        base = p + w * L * .12
        t.stick(p, base, .0014, .0012, .008, '7d8a4a')
        t.leaf(base, w, L, shape, greens[r.integers(len(greens))], .012 + .055 * q / len(order), teeth=teeth)
    return t, wide


def needles(kind, wide, seed):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    spruce = kind == 'spruce'
    greens = ['3f5b3a', '4d6b42', '5d7c4a', '36503a', '6b8750'] if spruce else ['5a7440', '6b8548', '4b6539', '7c9355', '86935a']
    def shoot(a, b, ra, z, density):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a; L = np.linalg.norm(d); d = d / L; s = np.array([-d[1], d[0]])
        t.stick(a, b, ra, ra * .5, z, '7a5a3a')
        for i in range(int(L * density)):
            f = r.random()
            p = a + (b - a) * f
            sgn = r.choice([-1, 1])
            lean = r.uniform(.25, 1.15) if spruce else r.uniform(.15, .75)
            w = d * math.cos(lean) + s * sgn * math.sin(lean)
            ln = r.uniform(.030, .046) if spruce else r.uniform(.075, .125)
            t.needle(p, w, ln * (1 - .35 * f if spruce else 1), .0021 if spruce else .0017, greens[r.integers(5)], z + r.uniform(-.004, .02))
        for i in range(18):
            w = d + s * r.normal(0, .45)
            t.needle(b, w, .035 if spruce else .10, .0019, greens[r.integers(5)], z + .012)
    mid = wide * .5
    shoot((mid, 0), (mid + .01, .94 if spruce else .86), .008, .01, 900 if spruce else 520)
    n = 8 if spruce else 5
    for k in range(n):
        for sgn in (-1, 1):
            y = .06 + k * (.80 / n) + r.uniform(-.02, .02)
            reach = wide * .47 * (1 - .78 * (k / n) ** 1.1) * r.uniform(.85, 1.)
            up = r.uniform(.35, .55)
            b = np.array([mid + sgn * reach, y + reach * up])
            shoot((mid, y), b, .005, .004 + .004 * (k % 2), 900 if spruce else 560)
            if reach > .2:
                for f in ((.35, .6) if spruce else (.55,)):
                    p = np.array([mid, y]) + (b - (mid, y)) * f
                    for q in (-1, 1):
                        shoot(p, p + np.array([sgn * .11 * (.7 + .3 * q), .115 * (1 if q > 0 else -.35) + .03]), .003, .006, 900 if spruce else 560)
    return t, wide


def frond(wide, seed):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    pts = [np.array([wide * .5 + .02 * math.sin(i * .25), i / 24 * .95]) for i in range(25)]
    for i in range(24): t.stick(pts[i], pts[i + 1], .009 * (1 - i / 27), .009 * (1 - (i + 1) / 27), .03, '8a8a4a')
    for i in range(88):
        f = .10 + .90 * i / 88
        p = pts[int(f * 24 * .999)] + (pts[1] - pts[0]) * ((f * 24) % 1)
        for sgn in (-1, 1):
            L = wide * .50 * math.sin(math.pi * min(1, .16 + f * .80)) ** .6 * r.uniform(.88, 1.04)
            w = np.array([sgn * 1., .45 + .9 * f + r.normal(0, .06)])
            t.leaf(p, w, L, [(0, .008), (.12, .030), (.45, .034), (.75, .022), (1, 0)], ['6c7f3a', '7d8f44', '5b7035', '92994f'][r.integers(4)], .01 + .02 * r.random(), .25)
    return t, wide


KINDS = {
    'oak': lambda: broad(OAK, ['4d6530', '5b7436', '6d8340', '45592c', '7d8c46'], .112, .64, 8, 13, 11),
    'lime': lambda: broad(LIME, ['56733a', '66843f', '789548', '4b6634', '88a052'], .086, .668, 8, 13, 12, teeth=.03),
    'birch': lambda: broad(BIRCH, ['647f3c', '758f45', '86a04d', '567036', '9aab58'], .060, .64, 11, 18, 13, '4a3a30', teeth=.07, droop=.22),
    'spruce': lambda: needles('spruce', .98, 14),
    'pine': lambda: needles('pine', .98, 15),
    'palm': lambda: frond(.6, 16),
}


def bake(out, name):
    t, wide = KINDS[name]()
    if name in ASPECT: assert abs(wide - ASPECT[name]) < .06, name
    lib = bc.library()
    big, k = HIGH * 4, 1.0
    v = np.array(t.v, np.float32)
    v[:, 1] = np.clip(v[:, 1] * .985 + .004, 0, 1); v[:, 0] = np.clip(v[:, 0], .002, wide - .002)
    v[:, 2] -= v[:, 2].min() - .001
    tris, col, thin = np.array(t.t, np.int32), np.clip(np.array(t.c, np.float32), 0, 1), np.array(t.thin, np.float32)
    z, n = np.zeros((big, big), np.float32), np.zeros((big, big, 3), np.float32)
    c, i = np.zeros((big, big, 3), np.float32), np.zeros((big, big), np.float32)
    p = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    lib.raster(p(v), p(tris), p(np.ascontiguousarray(col)), p(np.ascontiguousarray(thin)), len(tris), ctypes.c_float(1.), big, p(z), p(n), p(c), p(i))
    w = int(big * wide / 1.)
    full = (z > -1e8)
    z[~full] = 0
    half = cv2.resize(z, (big // 4, big // 4), interpolation=cv2.INTER_AREA)
    sky = np.zeros_like(half)
    lib.sky(p(np.ascontiguousarray(half)), half.shape[0], ctypes.c_float(1.), ctypes.c_float(.06), 10, 8, p(sky))
    sky = cv2.resize(sky, (big, big), interpolation=cv2.INTER_LINEAR)
    c *= (.40 + .75 * np.clip(sky, 0, 1))[..., None]
    a = full.astype(np.float32)
    size = (min(HIGH, int(round(HIGH * wide / 32) * 32)), HIGH) if wide <= 1 else (HIGH, int(round(HIGH / wide / 32) * 32))
    cut = lambda f: cv2.resize(f[:, :w] if w <= big else f, size, interpolation=cv2.INTER_AREA)
    if w > big: raise SystemExit('wider than the patch')
    A = cut(a)
    safe = np.maximum(A, 1e-3)[..., None]
    C, N = cut(c * a[..., None]) / safe, cut(n * a[..., None]) / safe
    T, Z = cut(i * a) / safe[..., 0], cut(z * a) / safe[..., 0]
    # Bleed the green under the transparent edge.
    fill, weight = C * (A > .05)[..., None], (A > .05).astype(np.float32)
    for s in (2, 5, 12, 40):
        f, g = cv2.GaussianBlur(fill, (0, 0), s), cv2.GaussianBlur(weight, (0, 0), s)
        hole = weight < .5
        fill[hole] = (f / np.maximum(g, 1e-4)[..., None])[hole]
        weight[hole] = np.where(g[hole] > 1e-3, 1, 0)
    C = np.clip(fill, 0, 1)
    C = np.where(C <= .0031308, C * 12.92, 1.055 * C ** (1 / 2.4) - .055)
    img = np.dstack([C, np.clip((A - .06) / .84, 0, 1)])
    Image.fromarray((img * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=90, alpha_quality=90, exact=True)
    N = N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-4)
    N[A < .05] = (0, 0, 1)
    img = np.dstack([N[..., :2] * .5 + .5, T, np.clip(Z / .10, 0, 1)])
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_shape.webp', quality=88, alpha_quality=80, exact=True)
    print('baked', name, len(tris), size)


ASPECT = {}
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or KINDS: bake(out, name)
