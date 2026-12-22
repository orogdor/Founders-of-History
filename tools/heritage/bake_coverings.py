"""Model historical roof and wall coverings and bake them to tiling maps.
The small fittings of the houses come from build_fittings.py (Blender).

    pip install numpy scipy pillow opencv-python-headless   (and gcc)
    python3 tools/heritage/bake_coverings.py <output folder> [names ...]

Every covering is real geometry on a square patch (straw, tiles, shingles,
split stones, withies). Pieces that cross an edge are repeated on the other
side, so the maps tile. Colour includes the soft shade between the pieces;
the normal map comes from the same surface. A third map packs the height,
the roughness and the shade in red, green and blue.
"""
import sys, math, os, json, tempfile
import numpy as np
from PIL import Image

SIZE = 2048
rng = np.random.default_rng(451)
rng_id = np.random.default_rng(452)


def srgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


class Patch:
    """A soup of coloured faces on a T by T metre square."""

    def __init__(self, t):
        self.t = t
        self.v, self.f, self.c, self.n = [], [], [], 0
        self.id = []

    def add(self, verts, faces, colour):
        verts = np.asarray(verts, float)
        lo, hi = verts.min(0), verts.max(0)
        key = rng_id.random()
        xs = [0] + ([self.t] if lo[0] < 0 else []) + ([-self.t] if hi[0] > self.t else [])
        ys = [0] + ([self.t] if lo[1] < 0 else []) + ([-self.t] if hi[1] > self.t else [])
        for dx in xs:
            for dy in ys:
                self.v.append(verts + (dx, dy, 0))
                for face in faces:
                    self.f.append([i + self.n for i in face])
                    self.c.append(colour)
                    self.id.append(key)
                self.n += len(verts)

    def many(self, verts, faces, colours):
        """Thousands of equal pieces at once: verts is (pieces, corners, 3)."""
        verts = np.asarray(verts, float)
        lo, hi = verts.min(1), verts.max(1)
        keys = rng_id.random(len(verts))
        for dx in (0, self.t, -self.t):
            for dy in (0, self.t, -self.t):
                keep = np.ones(len(verts), bool)
                if dx > 0: keep &= lo[:, 0] < 0
                if dx < 0: keep &= hi[:, 0] > self.t
                if dy > 0: keep &= lo[:, 1] < 0
                if dy < 0: keep &= hi[:, 1] > self.t
                if not keep.any():
                    continue
                v = (verts[keep] + (dx, dy, 0)).reshape(-1, 3)
                n, k = int(keep.sum()), verts.shape[1]
                base = self.n + np.arange(n)[:, None] * k
                self.v.append(v)
                for f in faces:
                    self.f.extend((base + np.array(f)).tolist())
                    self.c.extend(colours[keep])
                    self.id.extend(keys[keep])
                self.n += n * k

    def slab(self, corners, z0, z1, colour, bevel=.008):
        """A flat piece with a worn edge; z0/z1 are heights at its corners."""
        p = np.asarray(corners, float)
        k = len(p)
        mid = p.mean(0)
        inner = mid + (p - mid) * (1 - bevel / np.maximum(np.linalg.norm(p - mid, axis=1), 1e-6))[:, None]
        z1 = np.broadcast_to(z1, k)
        rows = [np.c_[p, np.broadcast_to(z0, k)], np.c_[p, z1 - bevel * .8], np.c_[inner, z1]]
        faces = [[2 * k + i for i in range(k)]]
        for r in (0, 1):
            for i in range(k):
                j = (i + 1) % k
                faces.append([r * k + i, r * k + j, (r + 1) * k + j, (r + 1) * k + i])
        self.add(np.vstack(rows), faces, colour)


def tint(base, spread=.1, hue=.03):
    c = srgb(base) * (1 + rng.normal(0, spread))
    return np.clip(c * (1 + rng.normal(0, hue, 3)), 0, 1)


def pick(colours, weights=None, spread=.09):
    return tint(colours[rng.choice(len(colours), p=weights)], spread)


# ---------------------------------------------------------------- coverings
def straw(p, colours, layers, count, length, width, lie=.085, z=.12):
    """Combed courses of whole stems; the butts of each course lie proud."""
    t = p.t
    bed(p, '4a3820', -.002)
    pal = np.array([srgb(c) for c in colours])
    for r in range(layers):
        for depth in (0, 1):
            n = count
            q = np.c_[rng.random(n) * t, t * r / layers + rng.normal(0, .020 + .020 * depth, n)]
            ln = length * rng.uniform(.70, 1.18, n)
            bundle = np.sin(q[:, 0] * math.tau * 7 / t + r * 2.1) * .05  # hand-laid yealms lean a little
            a = rng.normal(0, lie, n) + bundle
            d = np.c_[np.sin(a), np.cos(a)]
            s_ = np.c_[d[:, 1], -d[:, 0]] * (width * rng.uniform(.55, 1.3, n))[:, None]
            low = z - depth * .016 + rng.uniform(0, .045, n)
            up = .008 + rng.uniform(0, .028, n)
            e = q + d * ln[:, None]
            c3 = lambda xy, zz: np.c_[xy, zz]
            v = np.stack([c3(q - s_, low - .006), c3(q + s_, low - .006), c3(q, low + .004), c3(e - s_, up), c3(e + s_, up), c3(e, up + .008)], 1)
            col = pal[rng.integers(0, len(pal), n)] * (1 + rng.normal(0, .17, n))[:, None] * (1 + rng.normal(0, .03, (n, 3)))
            p.many(v, [[0, 2, 5, 3], [2, 1, 4, 5], [0, 1, 2]], np.clip(col * (1 - .22 * depth), 0, 1))
        # seed heads, broken stems and leaf sheaths across the course
        n = count // 14
        q = rng.random((n, 2)) * t
        a = rng.normal(0, .5, n)
        d = np.c_[np.sin(a), np.cos(a)] * rng.uniform(.03, .11, n)[:, None]
        s_ = np.c_[d[:, 1], -d[:, 0]] * .045
        f = (q[:, 1] * layers / t) % 1
        h = z + .05 - f * t / layers * .16
        v = np.stack([np.c_[q - s_, h], np.c_[q + s_, h], np.c_[q + d, h + .012]], 1)
        p.many(v, [[0, 1, 2]], np.clip(pal[rng.integers(0, len(pal), n)] * rng.uniform(.6, 1.35, n)[:, None], 0, 1))


def thatch(p):
    straw(p, ['c9a25a', 'b98f4a', 'd8b46c', 'a57d42', '8f6b3a', 'c4a468'], 4, 9000, .74, .0040)


def oldreed(p):
    straw(p, ['8b7656', '9c8662', '74624a', 'a8916a', '5f523f', '7d7a55', '6d7048'], 4, 9000, .74, .0044, .11)


def turf(p):
    p.add([[0, 0, 0], [p.t, 0, 0], [p.t, p.t, 0], [0, p.t, 0]], [[0, 1, 2, 3]], srgb('4b3a25'))
    pal = np.array([srgb(c) for c in ['6d7a35', '80873d', '556429', '98924d', 'a39a5b', '4f5a2a']])
    n = 130000
    q = rng.random((n, 2)) * p.t
    tuft = .5 + .5 * np.sin(q[:, 0] * math.tau * 3 / p.t) * np.sin(q[:, 1] * math.tau * 4 / p.t + 1)
    a, h = rng.random(n) * math.tau, rng.uniform(.015, .05, n) * (.7 + .7 * tuft)
    d = np.c_[np.cos(a), np.sin(a) - .6] * rng.uniform(.015, .06, n)[:, None]
    s_ = np.c_[-d[:, 1], d[:, 0]] * .055
    m = q + d * .55
    v = np.stack([np.c_[q - s_, h * 0], np.c_[q + s_, h * 0], np.c_[m + s_ * .7, h * .8], np.c_[q + d, h], np.c_[m - s_ * .7, h * .8]], 1)
    c = pal[rng.choice(6, n, p=[.28, .22, .2, .13, .07, .1])] * (1 + rng.normal(0, .15, n))[:, None]
    p.many(v, [[0, 1, 2, 4], [4, 2, 3]], np.clip(c, 0, 1))
    k = 500  # clover and small flowers
    q = rng.random((k, 2)) * p.t
    for b in range(5):
        a = b * math.tau / 5
        o = np.array([math.cos(a), math.sin(a)]) * .008
        w = np.array([-o[1], o[0]]) * .6
        v = np.stack([np.c_[q, np.full(k, .052)], np.c_[q + o + w, np.full(k, .054)], np.c_[q + o - w, np.full(k, .054)]], 1)
        p.many(v, [[0, 2, 1]], np.where(rng.random(k)[:, None] < .4, srgb('d9d2a8'), srgb('5f7a35')))


def courses(p, rows, cols, exposure_gap, thick, colours, lap=1.9, shape='square', jitter=.004, weights=None, spread=.1, uneven=.0, curve=0., chips=0., nails=False):
    t, h = p.t, p.t / rows
    bed(p, '2e241d', -.004)
    for r in range(rows - 1, -1, -1):
        edges = np.linspace(0, t, cols + 1) + (t / cols * .5 if r % 2 else 0)
        if uneven:
            edges[1:-1] += rng.uniform(-uneven, uneven, cols - 1) * t / cols
        for i in range(cols):
            x0, x1 = edges[i] + exposure_gap, edges[i + 1] - exposure_gap
            y0 = r * h + rng.normal(0, jitter)
            y1 = y0 + h * lap
            w = x1 - x0
            c = pick(colours, weights, spread)
            tilt = rng.normal(0, .0025)
            z = lambda y: thick * 2.1 * (1 - (y - y0) / (h * lap)) + thick
            if shape == 'square':
                pts = [[x0, y0], [x1, y0 + rng.normal(0, jitter)], [x1, y1], [x0, y1]]
            elif shape == 'round':
                pts = [[x0 + w * (.5 - .5 * math.cos(a)), y0 + h * .30 * (1 - math.sin(a))] for a in np.linspace(0, math.pi, 9)] + [[x1, y1], [x0, y1]]
            else:
                cut = w * .22
                pts = [[x0, y0 + cut], [x0 + cut, y0], [x1 - cut, y0], [x1, y0 + cut], [x1, y1], [x0, y1]]
            if curve and shape == 'square':
                n = 6
                xs = np.linspace(x0, x1, n)
                bow = curve * np.sin(np.linspace(0, math.pi, n))
                v = [[x, y0, z(y0) + b] for x, b in zip(xs, bow)] + [[x, y1, b] for x, b in zip(xs, bow)] + [[x, y0, z(y0) + b - thick] for x, b in zip(xs, bow)]
                f = [[k, k + 1, n + k + 1, n + k] for k in range(n - 1)] + [[2 * n + k, 2 * n + k + 1, k + 1, k] for k in range(n - 1)]
                p.add(v, f, c)
                continue
            pts = np.asarray(pts, float)
            if chips and rng.random() < chips:  # a broken lower corner
                side = rng.random() < .5
                k = 0 if side else 1
                cut = w * rng.uniform(.08, .30)
                a = pts[k] + (np.array([0, cut * rng.uniform(.5, 1.2)]))
                b = pts[k] + (np.array([cut if side else -cut, 0]))
                pts = np.vstack([pts[:k], [a, b] if side else [b, a], pts[k + 1:]])
            z1 = np.array([z(q[1]) + tilt * ((q[0] - x0) / w - .5) * 2 for q in pts])
            p.slab(pts, z1 - thick, z1, c, .004)
            for u in ((.28, .72) if nails else ()):
                nx, ny = x0 + w * u + rng.normal(0, .004), y0 + h * rng.uniform(.52, .60)
                nail(p, nx, ny, z(ny) + .001, .0055)


def nail(p, x, y, z, r, colour='3b322b'):
    a = np.linspace(0, math.tau, 8)[:-1]
    ring = np.c_[x + np.cos(a) * r, y + np.sin(a) * r, np.full(7, z)]
    p.add(np.vstack([ring, [[x, y, z + r * .55]]]), [[i, (i + 1) % 7, 7] for i in range(7)], srgb(colour))


def claytile(p):
    courses(p, 10, 12, .0022, .013, ['a8573a', 'b7633f', '97492f', 'c0724c', '854230', '9c5c45'], shape='square', spread=.10, curve=.006)
    # finger marks and lime spots are left to the surface shader


def shingle(p):
    courses(p, 9, 14, .003, .016, ['8f7355', '7b6148', 'a08462', '6b5644', '94826c', '86705a'], shape='square', uneven=.24, jitter=.010, spread=.13, chips=.35, nails=True)


def slate(p):
    courses(p, 11, 10, .002, .009, ['5f6670', '6d747b', '535a66', '747a7d', '625f69', '7a8184'], shape='chamfer', uneven=.10, jitter=.004, spread=.12, nails=True)


def stoneslab(p):
    courses(p, 7, 7, .006, .03, ['9b9078', '8a8170', 'aca18a', '7c7667', 'a39478'], shape='square', uneven=.3, jitter=.012, spread=.1, chips=.5)


def romantile(p):
    """Flat tegulae with raised rims; the joints lie under half-round imbrices."""
    t, rows, cols = p.t, 5, 5
    bed(p, '2e241d', .0)
    h, w = t / rows, t / cols
    cl = ['bb6a45', 'c97a51', 'a95a3b', 'd18c61', 'b06449', 'c98260']
    for r in range(rows - 1, -1, -1):
        for i in range(cols):
            x0, y0 = i * w, r * h + rng.normal(0, .004)
            c = pick(cl, None, .11)
            z0, z1 = .055, .02
            p.add([[x0, y0, z0 - .03], [x0 + w, y0, z0 - .03], [x0, y0, z0], [x0 + w, y0, z0], [x0, y0 + h * 1.2, z1], [x0 + w, y0 + h * 1.2, z1]],
                  [[0, 1, 3, 2], [2, 3, 5, 4]], c)
            c = pick(cl, None, .13)
            n, rad = 9, .082
            v = []
            for y, z, rr in ((y0 - .012, .062, rad), (y0 + h * 1.12, .026, rad * .84)):
                for a in np.linspace(0, math.pi, n):
                    v.append([x0 - math.cos(a) * rr, y, z + math.sin(a) * rr * .92])
            for a in np.linspace(0, math.pi, n):
                v.append([x0 - math.cos(a) * rad * .82, y0 - .012, .062 + math.sin(a) * rad * .74])
            f = [[k, k + 1, n + k + 1, n + k] for k in range(n - 1)] + [[2 * n + k, 2 * n + k + 1, k + 1, k] for k in range(n - 1)]
            p.add(v, f, c)


def bark(p):
    """Overlapping sheets of birch bark held down by split poles."""
    t = p.t
    bed(p, '2e241d', -.004)
    for r in range(3, -1, -1):
        for i in range(4):
            x0 = (i + (.5 if r % 2 else 0)) * t / 4
            c = pick(['a8987c', '9c8a6e', 'b3a68b', '94826a'], None, .05)
            y0 = r * t / 4 + rng.normal(0, .012)
            p.slab([[x0 - .02, y0], [x0 + t / 4 + .02, y0 + rng.normal(0, .012)], [x0 + t / 4 + .02, y0 + t * .4], [x0 - .02, y0 + t * .4]], 0, np.array([.045, .045, .005, .005]) + rng.uniform(0, .01), c, .008)
            for k in range(26):
                x, y, l = x0 + rng.random() * t / 4, y0 + rng.random() * t / 4, rng.uniform(.02, .10)
                z = .046 - (y - y0) * .05 + .012
                p.add([[x, y, z], [x + l, y, z], [x + l, y + .006, z], [x, y + .006, z]], [[0, 1, 2, 3]], srgb('4d4033'))
    for y in (.17, .67, 1.17, 1.67):
        rod(p, [0 - .02, y], [t + .02, y], .026, .075, srgb('6d5539'), 14)


def rod(p, a, b, r, z, colour, seg=1, wave=0., phase=0., freq=1.):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    s = np.array([-d[1], d[0]])
    v, f, k = [], [], 11
    for i in range(seg + 1):
        u = i / seg
        q = a + (b - a) * u
        zz = z + wave * math.sin(u * math.tau * freq + phase)
        for j in range(k):
            w = math.pi * j / (k - 1)
            o = s * math.cos(w) * r
            v.append([q[0] + o[0], q[1] + o[1], zz + math.sin(w) * r])
    for i in range(seg):
        for j in range(k - 1):
            f.append([i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j])
    p.add(v, f, colour)


def wattle(p):
    t, stakes, rows = p.t, 6, 40
    bed(p, '231b14', -.03)
    for i in range(stakes):
        x = (i + .5) * t / stakes
        rod(p, [x, -.02], [x, t + .02], .017, .0, tint('5e4a33'), 2)
    for r in range(rows):
        y = (r + .5) * t / rows
        for i in range(3):  # cut twigs and knots
            x = rng.random() * t
            rod(p, [x, y], [x + rng.uniform(.012, .03), y + rng.uniform(-.012, .012)], .0045, .022, srgb('b89a6c'), 1)
        c = pick(['8a6a43', '9c7b4f', '74573a', 'ab8b5e', '66503a'], None, .12)
        rod(p, [0, y], [t, y], .0125 * rng.uniform(.8, 1.12), .0, c, 48, .020, math.pi * (r % 2), stakes / 2)


def voronoi(p, nx, ny, colours, gap, z, squash=1., weights=None, relax=2, round_=.7, spread=.09):
    from scipy.spatial import Voronoi
    t = p.t
    gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
    q = np.c_[((gx + .5 * (gy % 2) + .5) / nx).ravel(), ((gy + .5) / ny).ravel()] * t
    q += rng.uniform(-1, 1, q.shape) * [t / nx * .36, t / ny * .30]
    shifts = [(i * t, j * t) for i in (0, -1, 1) for j in (0, -1, 1)]
    for _ in range(relax):
        q = np.mod(q, t)
        vo = Voronoi(np.vstack([q + s for s in shifts]))
        q = np.array([q[i] * .45 + .55 * vo.vertices[vo.regions[vo.point_region[i]]].mean(0) for i in range(len(q))])
    q = np.mod(q, t)
    vo = Voronoi(np.vstack([q + s for s in shifts]))
    for i in range(len(q)):
        poly = vo.vertices[vo.regions[vo.point_region[i]]]
        m = poly.mean(0)
        poly = poly[np.argsort(np.arctan2(*(poly - m).T[::-1]))]
        # chamfer the joints of each split stone
        cut = []
        for k in range(len(poly)):
            a, b, c = poly[k - 1], poly[k], poly[(k + 1) % len(poly)]
            cut += [b + (a - b) * .22, b + (c - b) * .22]
        cut = np.array(cut)
        rad = np.linalg.norm(cut - m, axis=1).mean()
        col = pick(colours, weights, spread)
        k = len(cut)
        h = z * rng.uniform(.6, 1.25)
        rings = []
        tilt = rng.normal(0, .12, 2)
        for s, zz in ((1 - gap / rad, 0), (1 - gap / rad * 1.35, h * .62), (.80 * (1 - gap / rad), h * .94), (.42, h)):
            ring = m + (cut - m) * s
            rings.append(np.c_[ring, zz + (ring - m) @ tilt * (zz > 0) + rng.normal(0, h * .05, k) * (zz > 0)])
        f = [[3 * k + a for a in range(k)]]
        for r in range(3):
            for a in range(k):
                b = (a + 1) % k
                f.append([r * k + a, r * k + b, (r + 1) * k + b, (r + 1) * k + a])
        p.add(np.vstack(rings), f, col)


def bed(p, colour, z=.0):
    p.add([[0, 0, z], [p.t, 0, z], [p.t, p.t, z], [0, p.t, z]], [[0, 1, 2, 3]], srgb(colour))


def rubble(p):
    bed(p, 'b3a589', .012)
    voronoi(p, 9, 14, ['9c927f', 'b0a58f', '857c6d', 'a89a7e', '938b80', 'b8a98c', '7b766c'], .009, .034)


def fieldstone(p):
    bed(p, '5b4c39', .004)
    voronoi(p, 7, 10, ['8e8a82', '9d968a', '77736d', '8a7d6d', 'a49a89', '6c6a68'], .010, .07)


def blocks(p, rows, long, gap, z, colours, bedding, spread=.06, jitter=.0, stagger=True, weights=None, bevel=.012):
    bed(p, bedding, z * .55)
    t, h = p.t, p.t / rows
    for r in range(rows):
        n = max(2, round(t / long)) if stagger else round(t / long)
        cuts = (np.arange(n) + (.5 if r % 2 else 0) + (rng.uniform(-jitter, jitter, n) if jitter else 0)) * t / n
        cuts = np.r_[cuts, cuts[0] + t]
        for i in range(n):
            a, b = cuts[i] + gap, cuts[i + 1] - gap
            y0, y1 = r * h + gap, (r + 1) * h - gap
            zz = z * rng.uniform(.88, 1.1) + rng.normal(0, z * .04, 4)
            w = lambda: rng.normal(0, gap * .35)
            p.slab([[a + w(), y0 + w()], [b + w(), y0 + w()], [b + w(), y1 + w()], [a + w(), y1 + w()]], 0, zz, pick(colours, weights, spread), bevel)


def ashlar(p):
    blocks(p, 6, .62, .005, .035, ['c9bfa4', 'd4cab0', 'bdb296', 'c4b698', 'b3a98f'], 'a59a80', .05, .16)


def mudbrick(p):
    blocks(p, 14, .40, .008, .022, ['b48f63', 'a88257', 'c09c70', '9c7850', 'b99a72'], 'a5835b', .06, .05, bevel=.014)


def brick(p):
    blocks(p, 26, .25, .0055, .02, ['a4523a', 'b2603f', '934733', 'bd7050', '7f3f31'], 'c2b699', .11, .02, bevel=.004)


def romanbrick(p):
    blocks(p, 34, .42, .007, .016, ['b56a48', 'c47c55', 'a75b3d', 'cc8d66'], 'c9bda2', .09, .06, bevel=.003)


def boards(p):
    t, n = p.t, 9
    e = np.linspace(0, t, n + 1)
    e[1:-1] += rng.uniform(-.03, .03, n - 1)
    for i in range(n):
        c = pick(['8b6a47', '7a5b3c', '9a7852', '6e5237', '846a50'], None, .08)
        z = .02 + rng.uniform(0, .016)
        p.slab([[e[i] + .004, -.05], [e[i + 1] - .004, -.05], [e[i + 1] - .004, t + .05], [e[i] + .004, t + .05]], 0, z, c, .006)


# ---------------------------------------------------------------- fields
def noise(shape, freq, octaves=5, fall=.55, seed=0, stretch=(1, 1)):
    """Periodic value noise from random Fourier coefficients."""
    r = np.random.default_rng(seed)
    n = shape
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]
    fx = np.fft.fftfreq(n)[None] * n * stretch[0]
    k = np.sqrt(fx * fx + fy * fy)
    amp = np.where(k > 0, 1 / np.maximum(k / freq, 1) ** (1 + fall * 1.6), 0) * (k < freq * 2 ** octaves)
    f = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * amp).real
    return (f - f.mean()) / f.std()


def normal_of(h, metres, strength=1.):
    px = metres / SIZE
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px) * strength
    gy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) / (2 * px) * strength
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def depth_note(out, name, metres):
    """Relief in metres between the lowest and the highest point of a map."""
    path = f'{out}/surfaces.json'
    data = json.load(open(path)) if os.path.exists(path) else {}
    data[name] = round(float(metres), 4)
    json.dump(dict(sorted(data.items())), open(path, 'w'), indent='\t')


def save(out, name, rgb_linear, height, metres=2., strength=1., rough=.9, wear=None):
    import cv2
    normal = normal_of(height, metres, strength)
    c = np.clip(rgb_linear, 0, 1)
    c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    Image.fromarray((c * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=86, method=5)
    Image.fromarray(((normal * .5 + .5) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_normal.webp', quality=88, method=5)
    lo, hi = np.percentile(height, (.5, 99.5))
    h = np.clip((height - lo) / max(hi - lo, 1e-6), 0, 1).astype(np.float32)
    pad = 96
    wide = cv2.GaussianBlur(np.pad(h, pad, mode='wrap'), (0, 0), 20)[pad:-pad, pad:-pad]
    shade = np.clip(1 - np.maximum(wide - h, 0) * 1.7, 0, 1)
    r = np.clip(rough + (0 if wear is None else wear) - (h - .5) * .10, .05, 1)
    Image.fromarray((np.dstack([h, r, shade]) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_surface.webp', quality=88, method=5)
    depth_note(out, name, hi - lo)


def mix(stops, x):
    x = np.clip(x, 0, 1)
    cs = np.array([srgb(s) for s in stops])
    f = x * (len(cs) - 1)
    i = np.minimum(f.astype(int), len(cs) - 2)
    return cs[i] + (cs[i + 1] - cs[i]) * (f - i)[..., None]


def lines(n, seed, length, wander, width=1.3):
    """Wandering cracks that tile, as an antialiased mask."""
    import cv2
    r = np.random.default_rng(seed)
    m = np.zeros((SIZE, SIZE), np.uint8)
    for i in range(n):
        q, a = r.random(2) * SIZE, r.random() * math.tau
        for k in range(int(length * r.uniform(.5, 1.4))):
            a += r.normal(0, wander)
            e = q + np.array([math.cos(a), math.sin(a)]) * 13
            w = max(1, round(width * r.uniform(.6, 1.6)))
            for dx in (-SIZE, 0, SIZE):
                for dy in (-SIZE, 0, SIZE):
                    cv2.line(m, tuple(int(v) for v in q + (dx, dy)), tuple(int(v) for v in e + (dx, dy)), 255, w, cv2.LINE_AA)
            q = np.mod(e, SIZE) if (e < 0).any() or (e >= SIZE).any() else e
    return m / 255.


def field_plaster(out, name, stops, seed, cracks, coarse, straw_n=0):
    a, b = noise(SIZE, 3, 7, .6, seed), noise(SIZE, 24, 6, .3, seed + 1)
    sand = noise(SIZE, 260, 3, .1, seed + 7)
    trowel = noise(SIZE, 5, 4, .7, seed + 2, (1, 2.4))
    sweep = noise(SIZE, 60, 4, .3, seed + 8, (.35, 3.2))  # fine arcs left by the float
    h = a * .0030 * coarse + b * .0007 * coarse + trowel * .0016 + sweep * .00022 + sand * .00020 * coarse
    x = .5 + .085 * a + .06 * b + .05 * trowel + .035 * sweep + .030 * sand
    rgb = mix(stops, x)
    grit = np.clip((noise(SIZE, 180, 3, .1, seed + 12) - 2.5) * 2, 0, 1)  # pebbles in the mix
    rgb = rgb * (1 - .35 * grit[..., None])
    h += grit * .0009
    if cracks:
        big = lines(int(9 * cracks), seed + 3, 34, .42, 1.6)
        hair = lines(int(70 * cracks), seed + 4, 12, .5, .7)
        h -= big * .0034 + hair * .0011
        rgb = rgb * (1 - .55 * big - .28 * hair)[..., None]
        # Edges beside a crack lift and catch the light.
        import cv2
        lip = cv2.GaussianBlur(big.astype(np.float32), (0, 0), 5) * (1 - big)
        h += lip * .0016
        rgb = rgb * (1 + .10 * lip[..., None])
    if straw_n:
        import cv2
        m = np.zeros((SIZE, SIZE), np.uint8)
        r = np.random.default_rng(seed + 9)
        for i in range(straw_n * 2):
            q, g, l = r.random(2) * SIZE, r.random() * math.pi, r.uniform(12, 62)
            for dx in (-SIZE, 0, SIZE):
                for dy in (-SIZE, 0, SIZE):
                    cv2.line(m, (int(q[0] + dx), int(q[1] + dy)), (int(q[0] + dx + l * math.cos(g)), int(q[1] + dy + l * math.sin(g))), int(r.integers(80, 255)), int(r.integers(1, 3)), cv2.LINE_AA)
        m = m / 255.
        h += m * .0013
        rgb = rgb * (1 - .5 * m[..., None]) + srgb('d3b073') * .5 * m[..., None]
    save(out, name, rgb, h, rough=.92)


def knots(n, seed, along):
    """Distance field of knots: strength and the push they give the grain."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    core, push = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    for i in range(n):
        cx, cy, s = r.random(), r.random(), r.uniform(.004, .009)
        dx, dy = (x - cx + .5) % 1 - .5, (y - cy + .5) % 1 - .5
        if along == 'v':
            dx, dy = dy, dx
        d = np.sqrt((dx * .55) ** 2 + dy ** 2) / s
        core = np.maximum(core, np.clip(1.4 - d, 0, 1))
        push += np.exp(-d * d / 9) * np.sign(dy) * s * 2.2
    return core, push


def wood(seed, along='u', count=9):
    """Annual rings, pores, checks and knots of a riven face."""
    core, push = knots(count, seed + 20, along)
    st = lambda k: (k, 1) if along == 'u' else (1, k)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    c = (y if along == 'u' else x) + push + noise(SIZE, 2, 3, .8, seed + 6, st(5)) * .010
    ring = noise(SIZE, 5, 2, .7, seed + 1, st(6)) * 1.3
    rings = np.sin((c * 46 + ring) * math.tau) * .5 + np.sin((c * 113 + ring * 2) * math.tau) * .25
    grain = noise(SIZE, 30, 6, .30, seed, st(16))
    fibre = noise(SIZE, 170, 4, .15, seed + 2, st(26))
    pores = np.clip((noise(SIZE, 150, 4, .15, seed + 9, st(11)) - 1.5) * 1.4, 0, 1)
    broad = noise(SIZE, 4, 4, .6, seed + 3, st(6))
    check = np.clip(1 - np.abs(noise(SIZE, 8, 5, .5, seed + 4, st(42))) / .030, 0, 1) * (noise(SIZE, 3, 2, .6, seed + 5, st(2)) > .8)
    worm = np.clip((noise(SIZE, 110, 2, .1, seed + 13) - 3.5) * 3, 0, 1)
    x_ = .5 + .125 * rings + .09 * grain + .10 * broad + .045 * fibre - .16 * pores - .30 * core ** 2
    dark = (1 - .66 * check) * (1 - .55 * worm)
    h = rings * .00055 + grain * .0008 + fibre * .00030 - pores * .0009 - check * .0058 - worm * .003 + core * .0012
    return x_, dark, h


def field_wood(out, name, stops, seed):
    """Hewn timber, grain along u, with the facets of the adze."""
    x, dark, h = wood(seed)
    adze = noise(SIZE, 7, 3, .8, seed + 30, (1, 1.6))
    facet = np.abs(noise(SIZE, 9, 2, .8, seed + 31, (1.6, 1)))
    rgb = mix(stops, x + .05 * adze) * dark[..., None]
    save(out, name, rgb, h + adze * .0021 + np.minimum(facet, 1) * .0014, rough=.86)


def field_boards(out):
    """Riven boards, grain along v, with nails, their rust and worn edges."""
    r = np.random.default_rng(77)
    n = 9
    e = np.linspace(0, 1, n + 1)
    e[1:-1] += r.uniform(-.018, .018, n - 1)
    x = (np.arange(SIZE) + .5) / SIZE
    v, dark, h = wood(31, 'v', 14)
    idx = np.clip(np.searchsorted(e, x) - 1, 0, n - 1)
    d = np.minimum(x - e[idx], e[idx + 1] - x) * 2.
    tone = r.normal(0, .13, n)[idx][None]
    roll = lambda f: np.array([np.roll(f[:, i], int(k * 274)) for i, k in enumerate(idx)]).T
    v, dark, h = roll(v) + tone, roll(dark), roll(h)
    ragged = noise(SIZE, 12, 5, .4, 90, (1, 5)) * .0022
    gap = np.clip(1 - (d[None] + ragged) / .009, 0, 1)
    rgb = mix(['5f4530', '7f6043', '997854', 'b39468'], v) * dark[..., None] * (1 - .80 * gap[..., None])
    worn = np.clip(1 - np.abs(d[None] - .022) / .014, 0, 1)
    rgb = rgb * (1 + .13 * worn[..., None])
    lift = r.uniform(0, .012, n)[idx][None]
    round_ = np.clip(d / .030, 0, 1)[None] ** .5
    h = h + round_ * .012 + lift
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE * 2.
    for i in range(n):
        for y in (.16, .84, 1.16, 1.84):
            for f in (.27, .73):
                cx, cy = (e[i] + (e[i + 1] - e[i]) * f) * 2 + r.normal(0, .006), y + r.normal(0, .008)
                dd = np.hypot(xx - cx, yy - cy)
                head = np.clip((.0065 - dd) / .0014, 0, 1)
                streak = np.clip(1 - np.abs(xx - cx) / .009, 0, 1) * np.clip(1 - (yy - cy) / .16, 0, 1) * (yy > cy)
                rgb = rgb * (1 - .42 * streak[..., None]) + srgb('2c2622') * 0
                rgb = rgb * (1 - head[..., None]) + srgb('38312c') * head[..., None]
                h = h + head * .0024
    save(out, 'boards', rgb, h, strength=.9, rough=.88)


def field_hide(out):
    a, b, c = noise(SIZE, 3, 6, .6, 60), noise(SIZE, 14, 5, .4, 61, (1, 2)), noise(SIZE, 90, 4, .2, 62, (1, 5))
    pore = np.clip((noise(SIZE, 240, 2, .1, 65) - 1.4), 0, 1)
    scar = lines(26, 66, 9, .22, 1.4)
    crease = np.clip(1 - np.abs(noise(SIZE, 9, 5, .5, 67)) / .05, 0, 1)
    rgb = mix(['6b4a30', '8f6843', 'a98355', 'bd9a6c'], .5 + .11 * a + .08 * b + .05 * c + .10 * scar) * (1 - .25 * pore - .16 * crease)[..., None]
    u = np.abs((np.arange(SIZE) / SIZE * 2) % 1 - .5)
    seam = np.clip(1 - (.5 - u) / .012, 0, 1)[None]
    row = np.clip(1 - np.abs((.5 - u) - .020) / .0035, 0, 1)[None]
    step = ((np.arange(SIZE)[:, None] % 34) < 21)
    thong = np.clip(1 - (.5 - u) / .022, 0, 1)[None] * ((np.arange(SIZE)[:, None] % 34) < 9)
    hole = row * ((np.arange(SIZE)[:, None] % 34) < 7)
    rgb = rgb * (1 - .45 * seam[..., None]) * (1 - .6 * hole[..., None])
    rgb = rgb * (1 - .8 * thong[..., None]) + srgb('d9c39a') * .8 * thong[..., None]
    save(out, 'hide', rgb, a * .006 + b * .0016 - seam * .006 + thong * .004 - pore * .0005 - crease * .0011 - hole * .002 + step * 0, rough=.78)


def field_cloth(out):
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    n = 200
    slub = noise(SIZE, 30, 4, .4, 71, (1, 14)) * .12, noise(SIZE, 30, 4, .4, 72, (14, 1)) * .12
    warp, weft = np.abs(np.sin((x * n + slub[0]) * math.pi)), np.abs(np.sin((y * n + slub[1]) * math.pi))
    over = (np.floor(x * n) + np.floor(y * n)) % 2
    w = np.where(over > 0, warp, weft)
    a = noise(SIZE, 4, 6, .6, 70)
    fold = noise(SIZE, 3, 3, .8, 74, (1, 4))
    rgb = mix(['b9ae97', 'dfd6c1', 'f3ecdb'], .35 + .10 * a + .42 * w + .6 * slub[0] * over + .6 * slub[1] * (1 - over))
    save(out, 'cloth', rgb, a * .003 + fold * .004 + w * .0007, rough=.95)


def field_lattice(out):
    """Quarries of blown glass in lead cames, soldered at the crossings."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    p, q = x * 5 + y * 3, x * 5 - y * 3
    u, v = p % 1, q % 1
    du, dv = np.minimum(u, 1 - u), np.minimum(v, 1 - v)
    d = np.minimum(du, dv)
    cell = (np.floor(p) * 7 % 24 + np.floor(q) * 13 % 24).astype(int) % 512
    r = np.random.default_rng(5)
    tone, tilt = r.normal(0, .13, 512)[cell], r.normal(0, .0035, (2, 512))
    lead = np.clip(1 - (d - .030) / .016, 0, 1)
    solder = np.clip(1 - (np.hypot(du, dv) - .055) / .02, 0, 1)
    swirl = np.sin((np.hypot(u - .5, v - .5) * 9 + noise(SIZE, 4, 3, .6, 83) * .5) * math.tau) * .5
    bubble = np.clip((noise(SIZE, 70, 2, .1, 84) - 2.7) * 3, 0, 1)
    streaks = noise(SIZE, 9, 5, .5, 81, (1, 3))
    rgb = mix(['20312f', '455c58', '84978a', 'c9cbaa'], .40 + tone + .08 * streaks + .035 * swirl + .15 * bubble)
    metal = np.clip(lead + solder, 0, 1)
    rgb = rgb * (1 - metal[..., None]) + srgb('45464a') * (metal * (1 + .25 * noise(SIZE, 60, 3, .3, 85) * .3))[..., None]
    h = metal * .0040 * (.6 + .4 * np.clip(1 - d / .046, 0, 1)) + solder * .0012 + (u * tilt[0][cell] + v * tilt[1][cell]) * (1 - metal) + swirl * .00012 + bubble * .0004
    save(out, 'lattice', rgb, h, .5, 1., .16, metal * .42)


GEOMETRY = {  # name: (builder, metres, relief strength of the normal map)
    'thatch': (thatch, 2.), 'oldreed': (oldreed, 2.), 'turf': (turf, 2.), 'bark': (bark, 2.),
    'claytile': (claytile, 2.), 'shingle': (shingle, 2.), 'slate': (slate, 2.), 'stoneslab': (stoneslab, 2.),
    'romantile': (romantile, 2.), 'wattle': (wattle, 1.), 'rubble': (rubble, 2.), 'fieldstone': (fieldstone, 2.),
    'ashlar': (ashlar, 2.), 'mudbrick': (mudbrick, 2.), 'brick': (brick, 2.), 'romanbrick': (romanbrick, 2.),
}


# Fine surface of each material: size of the grain in cycles per metre, its
# stretch along x and y, bump in metres, share of lichen or moss, its colour,
# roughness.
MICRO = {
    'thatch': (90, 6., .7, .0006, .05, '6f7238', .95), 'oldreed': (90, 6., .7, .0006, .16, '6a7040', .95),
    'turf': (120, 1., 1., .0004, 0., '6f7238', .97), 'bark': (55, .5, 2.2, .0016, .12, '8f9668', .84),
    'claytile': (120, 1., 1., .0011, .07, 'b9b595', .84), 'romantile': (120, 1., 1., .0011, .05, 'bdb898', .84),
    'shingle': (80, 5., .5, .0022, .12, '7c8453', .90), 'slate': (60, .7, 1.6, .0016, .08, 'a9ad8d', .58),
    'stoneslab': (70, 1., 1., .0030, .18, '8d9064', .90), 'wattle': (110, .5, 2.5, .0012, .0, '7c8453', .90),
    'rubble': (75, 1., 1., .0034, .06, '9a9c78', .92), 'fieldstone': (60, 1., 1., .0034, .12, '7f8a5a', .90),
    'ashlar': (95, 1., 1., .0021, .05, 'a4a17c', .90), 'mudbrick': (100, 1., 1., .0026, .0, 'a4a17c', .96),
    'brick': (130, 1., 1., .0018, .07, 'a8a383', .91), 'romanbrick': (130, 1., 1., .0018, .05, 'a8a383', .91),
}


def finish(out, name, images, t, drop, grain, sx, sy, bump, lichen, lichen_colour, rough):
    """Lay the fine surface over the rendered pieces. Every piece reads the
    noise from its own place, so no grain runs on from tile to tile."""
    seed = sum(map(ord, name))
    piece = images['piece']
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Straw and grass are pieces themselves; larger pieces get their own grain.
    shift = 0 if name in ('thatch', 'oldreed', 'turf') else 1
    ix = (xx + (piece[..., 0] * 251).astype(int) * 131 * shift) % SIZE
    iy = (yy + (piece[..., 1] * 251).astype(int) * 197 * shift) % SIZE
    pull = lambda f: f[iy, ix]
    cycles = grain * t
    fine = pull(noise(SIZE, cycles, 5, .35, seed, (sx, sy)))
    mid = pull(noise(SIZE, cycles * .2, 5, .45, seed + 1, (sx ** .5, sy ** .5)))
    dust = pull(noise(SIZE, 420, 2, .1, seed + 2))
    pits = pull(np.clip((noise(SIZE, cycles * .55, 3, .2, seed + 3) - 1.75) * 2.2, 0, 1))
    crack = pull(np.clip(1 - np.abs(noise(SIZE, max(4, cycles * .05), 6, .5, seed + 4, (sx, sy))) / .03, 0, 1) * (noise(SIZE, 5, 2, .6, seed + 5) > .7))
    height, ao = images['field'][..., 0], np.clip(images['field'][..., 1], 0, 1)
    seen = np.clip(ao * 1.6 - .3, 0, 1)  # crevices keep their shade, not the grain
    wear = 0 if name in ('thatch', 'oldreed', 'turf') else 1
    micro = (fine * .34 + mid * .60 + dust * .028 - pits * 1.5 - crack * 2.4 * wear) * bump * seen
    # Lichen settles on the high, lit faces and in the joints of old roofs.
    grown = np.zeros((SIZE, SIZE))
    if lichen > 0:
        big = noise(SIZE, 3, 5, .5, seed + 6)
        small = noise(SIZE, 34, 5, .35, seed + 7)
        cut = np.quantile(big + small * .45, 1 - lichen)
        grown = np.clip((big + small * .45 - cut) * 2.6, 0, 1) * np.clip(.45 + small * .55 + .5, 0, 1) * np.clip(ao * 1.5, 0, 1)
        micro = micro + grown * .0011 * (1 + .5 * dust)
    c = images['colour']
    tone = 1 + .10 * fine + .09 * mid + .035 * dust - .34 * pits - .42 * crack * wear
    tone = np.clip(tone, .35, 1.5) * (.66 + .40 * np.clip((ao - .2) / .7, 0, 1))
    hue = pull(noise(SIZE, 6, 4, .6, seed + 8))
    c = c * tone[..., None] * (1 + np.stack([hue * .030, hue * .004, -hue * .028], -1))
    c = c + (srgb(lichen_colour) * (1 + .22 * dust + .16 * fine)[..., None] - c) * (grown * .80)[..., None]
    c = np.clip(c, 0, 1)
    c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    Image.fromarray((c * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=86, method=5)
    n = images['normal'] * 2 - 1
    n[..., :2] -= n[..., :2].mean((0, 1)) * .85  # the lean of a course belongs to the roof slope
    n[..., 2] = np.maximum(n[..., 2], .25)
    add = normal_of(micro, t)
    n = np.dstack([n[..., 0] / n[..., 2] + add[..., 0] / add[..., 2], n[..., 1] / n[..., 2] + add[..., 1] / add[..., 2], np.ones((SIZE, SIZE))])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_normal.webp', quality=88, method=5)
    h = np.clip(height + micro / drop, 0, 1)
    r = np.clip(rough + .035 * fine - .05 * (height - .5) + .08 * grown + .04 * pits, .05, 1)
    Image.fromarray((np.dstack([h, r, ao]) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_surface.webp', quality=88, method=5)
    depth_note(out, name, drop)


def library():
    """Compile the plan-view renderer next to the temporary files."""
    import ctypes, subprocess
    if not hasattr(library, 'lib'):
        so = os.path.join(tempfile.mkdtemp(), 'raster.so')
        src = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'raster.c')
        subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', src, '-o', so, '-lm'], check=True)
        library.lib = ctypes.CDLL(so)
    return library.lib


def bake(out, name):
    import ctypes, cv2
    fn, t = GEOMETRY[name]
    p = Patch(t)
    fn(p)
    v = np.vstack(p.v).astype(np.float32)
    tris, owner = [], []
    for i, f in enumerate(p.f):
        for k in range(1, len(f) - 1):
            tris.append((f[0], f[k], f[k + 1]))
            owner.append(i)
    tris, owner = np.array(tris, np.int32), np.array(owner)
    rgb = np.array(p.c, np.float32)[owner]
    ids = np.array(p.id, np.float32)[owner]
    big = SIZE * 2
    z, nrm = np.zeros((big, big), np.float32), np.zeros((big, big, 3), np.float32)
    col, piece = np.zeros((big, big, 3), np.float32), np.zeros((big, big), np.float32)
    ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    f = ctypes.c_float
    lib = library()
    lib.raster(ptr(v), ptr(tris), ptr(rgb), ptr(ids), len(tris), f(t), big, ptr(z), ptr(nrm), ptr(col), ptr(piece))
    empty = z < -1e8
    z[empty] = z[~empty].min()
    nrm[empty] = (0, 0, 1)
    half = lambda a: cv2.resize(a, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    height = half(z)
    ao = np.zeros((SIZE, SIZE), np.float32)
    lib.sky(ptr(np.ascontiguousarray(height)), SIZE, f(t), f(.07), 10, 9, ptr(ao))
    ao = cv2.GaussianBlur(np.pad(ao, 8, mode='wrap'), (0, 0), .8)[8:-8, 8:-8]
    # Skylight from all round models the shoulders of stones and tiles.
    normal = half(nrm)
    # Straw keeps more light in its depth than stone joints do.
    lit = np.clip(ao, 0, 1) ** (.62 if name in ('thatch', 'oldreed', 'turf') else 1.15) * (.72 + .28 * np.clip(normal[..., 2], 0, 1))
    low, high = np.percentile(height, (2, 99.8))
    drop = float(max(high - low, .004))
    grain, sx, sy, bump, lichen, lichen_colour, rough = MICRO[name]
    key = piece[::2, ::2]
    images = {'colour': half(col) * lit[..., None], 'normal': normal * .5 + .5,
              'field': np.dstack([np.clip((height - low) / drop, 0, 1), ao]), 'piece': np.dstack([key, (key * 37.7) % 1])}
    finish(out, name, images, t, drop, grain, sx, sy, bump, lichen, lichen_colour, rough)
    print('baked', name, len(tris), flush=True)


FIELDS = {
    'daub': lambda o: field_plaster(o, 'daub', ['7f6142', '9c7a53', 'b39066', 'c4a57c'], 11, .55, 1.6, 900),
    'limewash': lambda o: field_plaster(o, 'limewash', ['cfc1a2', 'e2d7bd', 'eee6d2', 'f5efe0'], 21, .25, 1.),
    'mudplaster': lambda o: field_plaster(o, 'mudplaster', ['b08a5e', 'c49f72', 'd3b388', 'dfc39b'], 31, .4, 1.3, 420),
    'claydeck': lambda o: field_plaster(o, 'claydeck', ['94754f', 'ad8c62', 'bf9f75', 'cdb189'], 41, .8, 1.9, 260),
    'timber': lambda o: field_wood(o, 'timber', ['3f2c1d', '5f452e', '7c5d40', '94754f'], 51),
    'paletimber': lambda o: field_wood(o, 'paletimber', ['7a5c3c', '9b784f', 'b8946a', 'ccad82'], 56),
    'boards': field_boards, 'hide': field_hide, 'cloth': field_cloth, 'lattice': field_lattice,
}

if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or [*GEOMETRY, *FIELDS]:
        rng = np.random.default_rng(sum(map(ord, name)))
        rng_id = np.random.default_rng(sum(map(ord, name)) + 1)
        FIELDS[name](out) if name in FIELDS else bake(out, name)
