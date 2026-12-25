"""Leafy twigs for trees, shrubs and herbs, modelled leaf by leaf.

    python3 tools/heritage/bake_leaves.py assets/heritage/leaves [names ...]

A tree picture is an atlas of 2 x 2 different twigs, each growing from the bottom
centre of its cell, so that a crown does not repeat one card. Colour has a clean edge
in alpha; <name>_shape.webp holds the normal in red and green, the thickness that light
shines through in blue and the height in alpha.
"""
import sys, os, math, ctypes
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_coverings as bc
from bake_coverings import srgb

CELL = 1024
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
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / max(np.linalg.norm(b - a), 1e-6); s = np.array([-d[1], d[0]])
        pts = [(*(a - s * ra), z), (*a, z + ra), (*(a + s * ra), z), (*(b - s * rb), z), (*b, z + rb), (*(b + s * rb), z)]
        c = srgb(colour) * r.uniform(.8, 1.2)
        self.add(pts, [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4]], [c * .8, c * .8, c * 1.15, c * 1.15], .0)

    def leaf(self, at, way, length, half, colour, z, curl=.12, teeth=0, rib=1.6, rolls=.35, vary=.22):
        """Half outline as (along, across) from stalk to tip, mirrored."""
        way = np.array(way, float) / np.linalg.norm(way); s = np.array([-way[1], way[0]])
        half = [(x, y * (1 + (teeth * (-1) ** i if 0 < i < len(half) - 1 else 0))) for i, (x, y) in enumerate(half)]
        roll, tilt = r.normal(0, rolls), r.normal(0, .18)
        def put(x, y, up):
            p = np.array(at) + way * x * length + s * y * length
            return (*p, z + length * (up + roll * y * .6 + tilt * x * .5 - curl * x * x))
        base = srgb(colour) * r.uniform(1 - vary, 1 + vary) * (1 + r.normal(0, .05, 3))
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
        if rib > 0:
            line = [put(half[0][0], 0, .012), put(half[-1][0] * .92, 0, .012)]
            w = s * length * .011
            q = [(line[0][0] - w[0], line[0][1] - w[1], line[0][2] + .002), (line[0][0] + w[0], line[0][1] + w[1], line[0][2] + .002), (*line[1][:2], line[1][2] + .002)]
            self.add(q, [[0, 1, 2]], [np.clip(base * rib + .02, 0, 1)], .4)

    def lobed(self, at, way, length, lobes, colour, z, curl=.10):
        """A palmate leaf: lobes as (angle, reach, width) around the stalk end."""
        way = np.array(way, float) / np.linalg.norm(way); s = np.array([-way[1], way[0]])
        base = srgb(colour) * r.uniform(.80, 1.20) * (1 + r.normal(0, .05, 3))
        roll = r.normal(0, .3)
        rim = []
        for k, (ang, reach, wide) in enumerate(lobes):
            for off, far in ((-wide, .62), (-wide * .45, .80), (0, 1.), (wide * .45, .80), (wide, .62)):
                rim.append((ang + off, reach * far))
            if k + 1 < len(lobes):
                rim.append(((ang + lobes[k + 1][0]) / 2, min(reach, lobes[k + 1][1]) * .44))
        def put(a, d, up):
            x, y = math.cos(a) * d, math.sin(a) * d
            p = np.array(at) + way * x * length + s * y * length
            return (*p, z + length * (up + roll * y * .5 - curl * d * d))
        pts = [put(0, 0, .03)] + [put(a, d, 0.) for a, d in rim]
        faces = [[0, i, i + 1] for i in range(1, len(rim))]
        cols = [base * (1.12 if (i // 3) % 2 else .90) for i in range(len(faces))]
        self.add(pts, faces, cols, 1.)
        for ang, reach, _ in lobes:
            q = [put(ang + 1.57, .012, .034), put(ang - 1.57, .012, .034), put(ang, reach * .86, .012)]
            self.add(q, [[0, 1, 2]], [np.clip(base * 1.55 + .02, 0, 1)], .4)

    def needle(self, at, way, length, width, colour, z):
        way = np.array(way, float) / np.linalg.norm(way); s = np.array([-way[1], way[0]]) * width
        a = np.array(at); m = a + way * length * .5 + s * r.normal(0, 1.2); b = a + way * length
        c = srgb(colour) * r.uniform(.7, 1.3)
        up = r.uniform(0, .02)
        self.add([(*(a - s * .7), z), (*(a + s * .7), z), (*(m + s), z + up), (*b, z + up), (*(m - s), z + up), (*m, z + up + width)],
                 [[0, 1, 5], [1, 2, 5], [0, 5, 4], [5, 2, 3], [4, 5, 3]], [c, c * 1.2, c * .8, c * 1.2, c * .8], .6)

    def disc(self, at, radius, petals, colour, heart, z, tilt=1.):
        base = srgb(colour) * r.uniform(.92, 1.06); turn = r.random() * 6.28
        for k in range(petals):
            a = turn + k * 6.2832 / petals; w = 2.5 / petals
            pts = [(*at, z + .004)]
            for f, d in ((-w, .72), (-w * .5, .98), (0, 1.), (w * .5, .98), (w, .72)):
                pts.append((at[0] + math.cos(a + f) * d * radius, at[1] + math.sin(a + f) * d * radius * tilt, z + .010 * (k % 2)))
            self.add(pts, [[0, i, i + 1] for i in range(1, 5)], [base * (.88 + .08 * i) for i in range(4)], .8)
        c = srgb(heart)
        ring = [(at[0] + math.cos(i * 1.0472) * radius * .24, at[1] + math.sin(i * 1.0472) * radius * .24 * tilt, z + .016) for i in range(6)]
        self.add([(*at, z + .024)] + ring, [[0, i, i % 6 + 1] for i in range(1, 7)], [c * r.uniform(.8, 1.2) for _ in range(6)], .1)

    def berry(self, at, radius, colour, z):
        c = srgb(colour) * r.uniform(.85, 1.15)
        ring = [(at[0] + math.cos(i * .7854) * radius, at[1] + math.sin(i * .7854) * radius, z) for i in range(8)]
        inner = [(at[0] + math.cos(i * .7854) * radius * .6, at[1] + math.sin(i * .7854) * radius * .6, z + radius * .8) for i in range(8)]
        faces = [[i, (i + 1) % 8, 8 + i] for i in range(8)] + [[(i + 1) % 8, 8 + (i + 1) % 8, 8 + i] for i in range(8)] + [[16, 8 + i, 8 + (i + 1) % 8] for i in range(8)]
        self.add(ring + inner + [(*at, z + radius)], faces, [c * .7] * 8 + [c * .9] * 8 + [c * 1.25 + .02] * 8, .0)


OAK = [(0, .015), (.10, .05), (.20, .13), (.28, .10), (.40, .24), (.48, .15), (.60, .30), (.70, .18), (.82, .24), (.92, .13), (1., 0)]
BIRCH = [(0, .01), (.08, .20), (.18, .33), (.30, .36), (.44, .31), (.58, .23), (.72, .15), (.86, .07), (1., 0)]
LIME = [(-.06, .10), (.0, .28), (.14, .42), (.30, .45), (.48, .38), (.64, .26), (.80, .13), (.92, .045), (1.02, 0)]
WILLOW = [(0, .008), (.12, .048), (.30, .074), (.50, .070), (.70, .050), (.87, .024), (1., 0)]
OLIVE = [(0, .012), (.14, .075), (.34, .118), (.56, .112), (.78, .070), (.93, .026), (1., 0)]
FIG = [(0, .015), (.10, .12), (.26, .23), (.46, .27), (.66, .23), (.82, .14), (.93, .05), (1.02, 0)]
HAZEL = [(-.03, .10), (.06, .30), (.22, .42), (.42, .46), (.60, .42), (.76, .28), (.88, .13), (1.02, 0)]
THORN = [(0, .02), (.14, .09), (.28, .26), (.36, .17), (.50, .34), (.60, .20), (.76, .24), (.90, .10), (1., 0)]
ROSE = [(0, .02), (.12, .20), (.32, .33), (.54, .32), (.74, .22), (.90, .09), (1., 0)]
MAPLE = [(-1.30, .56, .19), (-.62, .88, .20), (0., 1.04, .21), (.62, .88, .20), (1.30, .56, .19)]


def spray(leaf_at, wide, pairs, twigs, seed, bark='5b4a38', droop=0., tall=.84, reach_=.46, spread=(.55, 1.15), thick=.0055):
    """One twig with side shoots; leaf_at(t, point, way, layer) draws a leaf."""
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    lean = r.normal(0, .012)
    stem = [np.array([wide * .5, .0])]
    for i in range(10): stem.append(stem[-1] + (lean + r.normal(0, .011), tall / 10))
    for i in range(10): t.stick(stem[i], stem[i + 1], thick * (1 - i * .08), thick * (1 - i * .08 - .08), .0, bark)
    ends = [(stem[-1], np.array([r.normal(0, .15), 1.]))]
    for k in range(twigs):
        i = 1 + int(k * 8.4 / twigs)
        side = 1 if k % 2 else -1
        a = stem[i] + (stem[i + 1] - stem[i]) * r.random()
        ang = r.uniform(*spread) * side
        reach = wide * reach_ * r.uniform(.62, 1.) * (1 - .42 * (i / 10) ** 2)
        d = np.array([math.sin(ang), math.cos(ang) - droop])
        b = a + d * reach * .55; c = b + (d + (side * .15, -.12 - droop)) * reach * .42
        t.stick(a, b, thick * .64, thick * .47, .004, bark); t.stick(b, c, thick * .47, thick * .25, .004, bark)
        for j in range(pairs):
            f = (j + .6) / pairs
            p = a + (b - a) * f * 2 if f < .5 else b + (c - b) * (f * 2 - 1)
            sgn = 1 if j % 2 else -1
            ends.append((p, d + np.array([-d[1], d[0]]) * sgn * r.uniform(.5, 1.3)))
        ends.append((c, d + r.normal(0, .3, 2)))
    for i in range(2, 10):
        for sgn in (-1, 1): ends.append((stem[i], np.array([sgn * r.uniform(.5, 1.2), r.uniform(.2, 1.) - droop])))
    order = r.permutation(len(ends))
    for q, e in enumerate(order):
        p, w = ends[e]
        leaf_at(t, p, w / np.linalg.norm(w), q / len(order))
    return t, wide


def plain(shape, greens, size, teeth=0., **more):
    def draw(t, p, w, layer):
        L = size * r.uniform(.72, 1.18)
        base = p + w * L * .12
        t.stick(p, base, .0014, .0012, .008, '7d8a4a')
        t.leaf(base, w, L, shape, greens[r.integers(len(greens))], .012 + .055 * layer, teeth=teeth, **more)
    return draw


def palmate(greens, size):
    def draw(t, p, w, layer):
        L = size * r.uniform(.72, 1.18)
        base = p + w * L * .34
        t.stick(p, base, .0015, .0012, .008, '9a5a3a')
        t.lobed(base, w, L, MAPLE, greens[r.integers(len(greens))], .012 + .055 * layer)
    return draw


def dressed(draw, extra, share):
    """Blossom or berries among the leaves."""
    def both(t, p, w, layer):
        draw(t, p, w, layer)
        if r.random() < share: extra(t, p + w * r.uniform(.01, .05), .075 + .03 * r.random())
    return both


def needles(kind, wide, seed, tall=1.):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    spruce = kind == 'spruce'
    greens = {'spruce': ['3f5b3a', '4d6b42', '5d7c4a', '36503a', '6b8750'], 'pine': ['5a7440', '6b8548', '4b6539', '7c9355', '86935a'],
              'juniper': ['5c7a62', '6d8a70', '4c6852', '7f9a7e', '587059']}[kind]
    long_ = {'spruce': (.026, .040), 'pine': (.060, .105), 'juniper': (.018, .030)}[kind]
    thin = {'spruce': .0020, 'pine': .0016, 'juniper': .0021}[kind]
    thick = {'spruce': 1150, 'pine': 640, 'juniper': 1250}[kind]
    def shoot(a, b, ra, z, density):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a; L = np.linalg.norm(d); d = d / L; s = np.array([-d[1], d[0]])
        t.stick(a, b, ra, ra * .5, z, '7a5a3a')
        for i in range(int(L * density)):
            f = r.random()
            p = a + (b - a) * f
            sgn = r.choice([-1, 1])
            lean = r.uniform(.15, .75) if kind == 'pine' else r.uniform(.25, 1.15)
            w = d * math.cos(lean) + s * sgn * math.sin(lean)
            ln = r.uniform(*long_)
            tone = greens[r.integers(5)] if f < .82 or not spruce else ['7f9a58', '8ba45e'][r.integers(2)]
            t.needle(p, w, ln * (1 - .35 * f if spruce else 1), thin, tone, z + r.uniform(-.004, .02))
        for i in range(18):
            t.needle(b, d + s * r.normal(0, .45), long_[1] * .95, thin, greens[r.integers(5)], z + .012)
    mid = wide * .5
    top = {'spruce': .94, 'pine': .86, 'juniper': .92}[kind] * tall
    shoot((mid, 0), (mid + r.normal(0, .02), top), .008, .01, thick)
    n = {'spruce': 9, 'pine': 5, 'juniper': 9}[kind]
    for k in range(n):
        for sgn in (-1, 1):
            y = .06 + k * (.80 * tall / n) + r.uniform(-.02, .02)
            reach = wide * .47 * (1 - .78 * (k / n) ** 1.1) * r.uniform(.80, 1.) * (.62 if kind == 'juniper' else 1.)
            up = r.uniform(.35, .55) * (2.1 if kind == 'juniper' else 1.)
            b = np.array([mid + sgn * reach, min(.97, y + reach * up)])
            shoot((mid, y), b, .005, .004 + .004 * (k % 2), thick)
            if reach > .16:
                for f in ((.55,) if kind == 'pine' else (.32, .60)):
                    p = np.array([mid, y]) + (b - (mid, y)) * f
                    for q in (-1, 1):
                        shoot(p, p + np.array([sgn * .11 * (.7 + .3 * q), .115 * (1 if q > 0 else -.35) + .03]), .003, .006, thick)
    return t, wide


def scales(wide, seed):
    """Cypress: flat fans of cord-like shoots."""
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    greens = ['49603a', '587043', '3d5234', '67804b', '52683f']
    def cord(a, d, length, depth, z):
        n = max(3, int(length / .012)); p = np.array(a, float); w = np.array(d, float) / np.linalg.norm(d)
        for i in range(n):
            q = p + w * .012; w = w + (r.normal(0, .05), .035); w /= np.linalg.norm(w)
            c = greens[r.integers(5)]
            t.stick(p, q, .0052 * (1 - .4 * i / n), .0050 * (1 - .4 * i / n), z, c)
            if depth and i % 2 == 0 and i > 0:
                s = 1 if (i // 2) % 2 else -1
                e = np.array([w[0] * .62 - s * w[1] * .78, w[1] * .62 + s * w[0] * .78])
                cord(p, e, length * (.46 - .22 * i / n) * r.uniform(.7, 1.1), depth - 1, z + .006)
            p = q
    mid = wide * .5
    for k in range(8):
        sgn = 1 if k % 2 else -1
        y = .02 + k * .105
        cord((mid, y), (sgn * r.uniform(.35, .75), 1.), .40 * (1 - .045 * k) * r.uniform(.85, 1.05), 2, .004 * k)
    cord((mid, 0), (r.normal(0, .05), 1.), .95, 1, .03)
    return t, wide


def frond(wide, seed, limp=0.):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    pts = [np.array([wide * .5 + .02 * math.sin(i * .25 + seed), i / 24 * .95]) for i in range(25)]
    for i in range(24): t.stick(pts[i], pts[i + 1], .009 * (1 - i / 27), .009 * (1 - (i + 1) / 27), .03, '8a8a4a')
    for i in range(96):
        f = .08 + .92 * i / 96
        p = pts[int(f * 24 * .999)] + (pts[1] - pts[0]) * ((f * 24) % 1)
        for sgn in (-1, 1):
            if r.random() < limp: continue
            L = wide * .50 * math.sin(math.pi * min(1, .16 + f * .80)) ** .6 * r.uniform(.86, 1.04)
            w = np.array([sgn * 1., .45 + .9 * f + r.normal(0, .06 + limp)])
            t.leaf(p, w, L, [(0, .008), (.12, .030), (.45, .034), (.75, .022), (1, 0)], (['6c7f3a', '7d8f44', '5b7035', '92994f'] if limp == 0 else ['9a8a55', '8a7646', 'a8986a', '7c7a44'])[r.integers(4)], .01 + .02 * r.random(), .25)
    return t, wide


def fern(wide, seed):
    """One frond: pinnae of pinnules, longest a third of the way up."""
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    greens = ['5d7d38', '6b8c40', '4f6e33', '7b9a4a']
    mid = wide * .5; sway = r.normal(0, .02)
    at = lambda f: np.array([mid + sway * math.sin(f * 3.), f * .97])
    for i in range(20): t.stick(at(i / 20), at((i + 1) / 20), .0065 * (1 - i / 22), .0065 * (1 - (i + 1) / 22), .02, '7a7a3c')
    n = 34
    for i in range(n):
        f = .10 + .88 * i / n
        reach = wide * .49 * math.sin(math.pi * min(1., .20 + .80 * f) ** .82) ** .85 * (1.06 - .42 * f)
        for sgn in (-1, 1):
            w = np.array([sgn * 1., .30 + .55 * f + r.normal(0, .05)]); w /= np.linalg.norm(w)
            p = at(f) + (0, .006 * sgn); tone = greens[r.integers(4)]
            t.stick(p, p + w * reach, .0022, .0008, .012, '7f8a44')
            m = max(3, int(reach / .0165))
            for j in range(m):
                g = (j + .7) / m; q = p + w * reach * g
                for s in (-1, 1):
                    e = w * .42 + np.array([-w[1], w[0]]) * s
                    t.leaf(q, e, .044 * (1.06 - .80 * g) * (reach / (wide * .49)) ** .4, [(0, .10), (.30, .21), (.65, .17), (1, 0)], tone, .012 + .008 * r.random(), .1, rib=0, rolls=.2, vary=.14)
    return t, wide


def nettle(wide, seed):
    global r
    r = np.random.default_rng(seed)
    t = Twig()
    greens = ['4c6b34', '5c7c3c', '42602f', '6a8a45']
    x = wide * .5
    t.stick((x, 0), (x + .01, .97), .008, .003, .03, '6f7a3c')
    LEAF = [(0, .10), (.10, .27), (.28, .34), (.50, .27), (.74, .14), (1., 0)]
    for i in range(11):
        f = .06 + .90 * i / 11
        for sgn in (-1, 1):
            L = wide * .46 * (1.02 - .72 * f) * r.uniform(.88, 1.05)
            w = np.array([sgn * 1., .10 + .75 * f + r.normal(0, .08)])
            t.stick((x, f * .97), np.array([x, f * .97]) + w * .02, .002, .002, .03, '6f7a3c')
            t.leaf(np.array([x, f * .97]) + w * .02, w, L, LEAF, greens[r.integers(4)], .03 + .02 * f, .22, teeth=.12)
    return t, wide


def bilberry(seed):
    def fruit(t, p, z): t.berry(p, .013, '3a4a78', z)
    return spray(dressed(plain(ROSE, ['5a7a3a', '6b8c44', '7b9a4c', '4d6b34', '8a5a3a'], .070), fruit, .05), .95, 7, 15, seed, '6a7a3a', tall=.80)


BLOSSOM = lambda t, p, z: t.disc(p, .030, 5, 'f4efe4', 'c9b45a', z)
ROSES = lambda t, p, z: t.disc(p, .044, 5, 'e8a3b4', 'd8b84a', z)
BROOM = lambda t, p, z: t.disc(p, .022, 3, 'e6be2c', 'c98a1c', z)
OLEANDER = lambda t, p, z: t.disc(p, .040, 5, 'd9668c', 'f2dcc4', z)
RED = lambda t, p, z: t.berry(p, .016, 'a8281e', z)


def four(make, seed): return [lambda k=k: make(seed + k * 101, k) for k in range(4)]


# Twig pictures: name -> four cells.
KINDS = {
    'oak': four(lambda s, k: spray(plain(OAK, ['4d6530', '5b7436', '6d8340', '45592c', '7d8c46'], [.132, .124, .140, .128][k]), .98, [6, 7, 5, 6][k], [13, 14, 11, 15][k], s), 11),
    'lime': four(lambda s, k: spray(plain(LIME, ['56733a', '66843f', '789548', '4b6634', '88a052'], [.104, .098, .112, .100][k], teeth=.03), .98, [7, 7, 6, 8][k], [13, 14, 12, 14][k], s), 12),
    'birch': four(lambda s, k: spray(plain(BIRCH, ['647f3c', '758f45', '86a04d', '567036', '9aab58'], [.070, .066, .074, .068][k], teeth=.07), .98, [9, 10, 8, 10][k], [16, 18, 14, 17][k], s, '4a3a30', droop=[.18, .28, .10, .24][k]), 13),
    'maple': four(lambda s, k: spray(palmate(['56753a', '688640', '7a964a', '4b6833', '8ba04f'], [.098, .092, .104, .096][k]), .98, [7, 7, 6, 8][k], [13, 14, 12, 14][k], s, '6a4a3a'), 21),
    'willow': four(lambda s, k: spray(plain(WILLOW, ['7f9450', '8fa45c', '6d8447', '9db06b', 'a5b07a'], [.170, .160, .180, .165][k]), .98, 9, [12, 14, 11, 13][k], s, '8a7a42', droop=.10, reach_=.40, spread=(.25, .70)), 22),
    'olive': four(lambda s, k: spray(plain(OLIVE, ['6f7f58', '82906a', '95a07e', '5f7050', 'a9b096'], [.096, .090, .102, .094][k]), .98, 9, [15, 16, 14, 16][k], s, '6d675a', spread=(.35, .95)), 23),
    'fig': four(lambda s, k: spray(plain(FIG, ['3f6230', '4c7236', '5b823d', '355428', '6d8f46'], [.200, .190, .215, .195][k]), .98, 4, [11, 12, 10, 12][k], s, '6a6152'), 24),
    'spruce': [lambda k=k: needles('spruce', .98, 14 + k * 31, [1., 1., .92, .84][k]) for k in range(4)],
    'pine': [lambda k=k: needles('pine', .98, 15 + k * 31, [1., .96, .90, 1.][k]) for k in range(4)],
    'cypress': [lambda k=k: scales(.98, 25 + k * 31) for k in range(4)],
    # Shrubs share their atlas by habitat.
    'thicket': [lambda: spray(plain(HAZEL, ['5a773a', '6b8842', '7d974c', '4f6a35'], .128, teeth=.05), .98, 5, 12, 31),
                lambda: spray(dressed(plain(THORN, ['4f6c35', '60803c', '718e47', '45602f'], .078), BLOSSOM, .42), .98, 8, 15, 32),
                lambda: spray(dressed(plain(ROSE, ['58763c', '698743', '7a964e', '4c6834'], .066, teeth=.06), ROSES, .10), .98, 9, 14, 33, '6b7a3c'),
                lambda: bilberry(34)],
    'heath': [lambda: needles('juniper', .98, 41, 1.),
              lambda: spray(dressed(plain(WILLOW, ['7c8c4a', '8c9a55', '6c7d42'], .060), BROOM, .62), .98, 9, 17, 42, '6f8040', spread=(.18, .50), reach_=.52),
              lambda: spray(dressed(plain(WILLOW, ['56743f', '688649', '49663a'], .165), OLEANDER, .13), .98, 7, 12, 43, '7a7a4c', spread=(.3, .8)),
              lambda: spray(plain(OLIVE, ['8e9a84', 'a0aa95', '7d8a76', 'b0b6a2'], .066), .98, 9, 17, 44, '8a8272', spread=(.2, .6))],
    'herbs': [lambda: fern(.62, 51), lambda: fern(.70, 57), lambda: nettle(.42, 53), lambda: frond(.60, 54)],
    'palm': [lambda: frond(.60, 16), lambda: frond(.60, 61), lambda: frond(.60, 77, .22), lambda: spray(plain(FIG, ['47702f', '568238', '3a5e29', '69934a'], .30), .98, 3, 7, 78, '6a7a3c')],
}


def cell(make):
    """Colour, alpha, normal, thickness and height of one twig on a square."""
    t, wide = make()
    lib = bc.library()
    big = CELL * 4
    v = np.array(t.v, np.float32)
    v[:, 0] += .5 - wide * .5
    v[:, 1] = np.clip(v[:, 1] * .985 + .004, 0, 1); v[:, 0] = np.clip(v[:, 0], .004, .996)
    v[:, 2] -= v[:, 2].min() - .001
    tris, col, thin = np.array(t.t, np.int32), np.clip(np.array(t.c, np.float32), 0, 1), np.array(t.thin, np.float32)
    z, n = np.zeros((big, big), np.float32), np.zeros((big, big, 3), np.float32)
    c, i = np.zeros((big, big, 3), np.float32), np.zeros((big, big), np.float32)
    p = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    lib.raster(p(v), p(tris), p(np.ascontiguousarray(col)), p(np.ascontiguousarray(thin)), len(tris), ctypes.c_float(1.), big, p(z), p(n), p(c), p(i))
    full = (z > -1e8)
    z[~full] = 0
    half = cv2.resize(z, (CELL, CELL), interpolation=cv2.INTER_AREA)
    sky = np.zeros_like(half)
    lib.sky(p(np.ascontiguousarray(half)), CELL, ctypes.c_float(1.), ctypes.c_float(.06), 10, 8, p(sky))
    cut = lambda f: cv2.resize(f, (CELL, CELL), interpolation=cv2.INTER_AREA)
    a = full.astype(np.float32)
    A = cut(a); safe = np.maximum(A, 1e-3)[..., None]
    C = cut(c * a[..., None]) / safe * (.40 + .75 * np.clip(sky, 0, 1))[..., None]
    N = cut(n * a[..., None]) / safe
    T, Z = cut(i * a) / safe[..., 0], cut(z * a) / safe[..., 0]
    return C, A, N, T, Z, len(tris)


def bake(out, name):
    side = CELL * 2
    C, A = np.zeros((side, side, 3), np.float32), np.zeros((side, side), np.float32)
    N, T, Z = np.zeros((side, side, 3), np.float32), np.zeros((side, side), np.float32), np.zeros((side, side), np.float32)
    faces = 0
    for k, make in enumerate(KINDS[name]):
        q = cell(make); s = np.s_[(k // 2) * CELL:(k // 2 + 1) * CELL, (k % 2) * CELL:(k % 2 + 1) * CELL]
        C[s], A[s], N[s], T[s], Z[s] = q[:5]; faces += q[5]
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
    Image.fromarray((img * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=88, alpha_quality=90, exact=True)
    N = N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-4)
    N[A < .05] = (0, 0, 1)
    img = np.dstack([N[..., :2] * .5 + .5, T, np.clip(Z / .10, 0, 1)])
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_shape.webp', quality=84, alpha_quality=75, exact=True)
    print('baked', name, faces, 'cover %.2f' % float((A > .4).mean()), flush=True)


if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or KINDS: bake(out, name)
