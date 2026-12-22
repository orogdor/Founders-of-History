"""Model historical roof and wall coverings and bake them to tiling maps.

    pip install bpy numpy scipy pillow
    python3 tools/heritage/bake_coverings.py <output folder> [names ...]

Every covering is real geometry on a square patch (straw, tiles, shingles,
split stones, withies). Pieces that cross an edge are repeated on the other
side, so the maps tile. Colour includes the soft shade between the pieces;
the normal map comes from the same surface.
"""
import sys, math, os
import numpy as np
from PIL import Image

SIZE = 1024
rng = np.random.default_rng(451)


def srgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


class Patch:
    """A soup of coloured faces on a T by T metre square."""

    def __init__(self, t):
        self.t = t
        self.v, self.f, self.c, self.n = [], [], [], 0

    def add(self, verts, faces, colour):
        verts = np.asarray(verts, float)
        lo, hi = verts.min(0), verts.max(0)
        xs = [0] + ([self.t] if lo[0] < 0 else []) + ([-self.t] if hi[0] > self.t else [])
        ys = [0] + ([self.t] if lo[1] < 0 else []) + ([-self.t] if hi[1] > self.t else [])
        for dx in xs:
            for dy in ys:
                self.v.append(verts + (dx, dy, 0))
                for face in faces:
                    self.f.append([i + self.n for i in face])
                    self.c.append(colour)
                self.n += len(verts)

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
def straw(p, colours, layers, count, length, width, lie=.09, z=.12):
    t = p.t
    for r in range(layers):
        y0 = t * r / layers
        for i in range(count):
            x = rng.random() * t
            y = y0 + rng.normal(0, .035)
            ln = length * rng.uniform(.75, 1.15)
            a = rng.normal(0, lie)
            d = np.array([math.sin(a), math.cos(a)])
            s = np.array([d[1], -d[0]]) * width * rng.uniform(.6, 1.3)
            low = z + rng.uniform(0, .05)
            up = .01 + rng.uniform(0, .03)
            q = np.array([x, y])
            e = q + d * ln
            m = low - .012
            p.add([[*(q - s), m], [*(q + s), m], [*(q), low + .006], [*(e - s), up], [*(e + s), up], [*e, up + .012]],
                  [[0, 2, 5, 3], [2, 1, 4, 5], [0, 1, 2]], pick(colours, None, .16))


def thatch(p):
    straw(p, ['c9a25a', 'b98f4a', 'd8b46c', 'a57d42', '8f6b3a'], 4, 5200, .74, .0062)


def oldreed(p):
    straw(p, ['8b7656', '9c8662', '74624a', 'a8916a', '5f523f', '7d7a55'], 4, 5200, .74, .0066, .12)


def turf(p):
    p.slab([[-.01, -.01], [p.t + .01, -.01], [p.t + .01, p.t + .01], [-.01, p.t + .01]], -.02, 0, srgb('4b3a25'))
    for i in range(52000):
        x, y = rng.random(2) * p.t
        a, h = rng.random() * math.tau, rng.uniform(.02, .06)
        d = np.array([math.cos(a), math.sin(a) - .6]) * rng.uniform(.015, .055)
        s = np.array([-d[1], d[0]]) * .09
        p.add([[x - s[0], y - s[1], 0], [x + s[0], y + s[1], 0], [x + d[0], y + d[1], h]], [[0, 1, 2]],
              pick(['6d7a35', '80873d', '556429', '98924d', 'a39a5b'], [.32, .24, .22, .14, .08], .15))


def courses(p, rows, cols, exposure_gap, thick, colours, lap=1.9, shape='square', jitter=.004, weights=None, spread=.1, uneven=.0, curve=0.):
    t, h = p.t, p.t / rows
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
            z1 = np.array([z(q[1]) + tilt * ((q[0] - x0) / w - .5) * 2 for q in pts])
            p.slab(pts, z1 - thick, z1, c, .004)


def claytile(p):
    courses(p, 10, 12, .0022, .013, ['a8573a', 'b7633f', '97492f', 'c0724c', '854230', '9c5c45'], shape='square', spread=.09, curve=.006)


def shingle(p):
    courses(p, 9, 14, .003, .016, ['8f7355', '7b6148', 'a08462', '6b5644', '94826c', '86705a'], shape='square', uneven=.24, jitter=.010, spread=.13)


def slate(p):
    courses(p, 11, 10, .002, .009, ['5f6670', '6d747b', '535a66', '747a7d', '625f69', '7a8184'], shape='chamfer', uneven=.10, jitter=.004, spread=.12)


def stoneslab(p):
    courses(p, 7, 7, .006, .03, ['9b9078', '8a8170', 'aca18a', '7c7667', 'a39478'], shape='square', uneven=.3, jitter=.012, spread=.1)


def romantile(p):
    """Flat tegulae with raised rims; the joints lie under half-round imbrices."""
    t, rows, cols = p.t, 5, 5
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
    v, f, k = [], [], 7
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
    for i in range(stakes):
        x = (i + .5) * t / stakes
        rod(p, [x, -.02], [x, t + .02], .017, .0, tint('5e4a33'), 2)
    for r in range(rows):
        y = (r + .5) * t / rows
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


def save(out, name, rgb_linear, normal):
    c = np.clip(rgb_linear, 0, 1)
    c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    Image.fromarray((c * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=90, method=5)
    Image.fromarray(((normal * .5 + .5) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_normal.webp', quality=92, method=5)


def mix(stops, x):
    x = np.clip(x, 0, 1)
    cs = np.array([srgb(s) for s in stops])
    f = x * (len(cs) - 1)
    i = np.minimum(f.astype(int), len(cs) - 2)
    return cs[i] + (cs[i + 1] - cs[i]) * (f - i)[..., None]


def field_plaster(out, name, stops, seed, cracks, coarse, straw_n=0):
    a, b = noise(SIZE, 3, 6, .6, seed), noise(SIZE, 24, 5, .3, seed + 1)
    trowel = noise(SIZE, 5, 4, .7, seed + 2, (1, 2.4))
    h = a * .0030 * coarse + b * .0007 * coarse + trowel * .0016
    x = .5 + .085 * a + .07 * b + .05 * trowel
    rgb = mix(stops, x)
    if cracks:
        w = np.abs(noise(SIZE, 6, 4, .5, seed + 3))
        line = np.clip(1 - w / .022, 0, 1) * (noise(SIZE, 3, 2, .6, seed + 4) > 1.05 - cracks)
        h -= line * .003
        rgb = rgb * (1 - .45 * line[..., None])
    if straw_n:
        import cv2
        m = np.zeros((SIZE, SIZE), np.uint8)
        r = np.random.default_rng(seed + 9)
        for i in range(straw_n):
            q, g, l = r.random(2) * SIZE, r.random() * math.pi, r.uniform(8, 34)
            for dx in (-SIZE, 0, SIZE):
                for dy in (-SIZE, 0, SIZE):
                    cv2.line(m, (int(q[0] + dx), int(q[1] + dy)), (int(q[0] + dx + l * math.cos(g)), int(q[1] + dy + l * math.sin(g))), int(r.integers(90, 255)), 1, cv2.LINE_AA)
        m = m / 255.
        h += m * .0012
        rgb = rgb * (1 - .5 * m[..., None]) + srgb('d3b073') * .5 * m[..., None]
    save(out, name, rgb, normal_of(h, 2.))


def field_wood(out, name, stops, seed):
    """Hewn timber, grain along u."""
    grain = noise(SIZE, 26, 5, .35, seed, (14, 1))
    broad = noise(SIZE, 4, 4, .6, seed + 1, (6, 1))
    fine = noise(SIZE, 90, 3, .2, seed + 2, (18, 1))
    adze = noise(SIZE, 7, 3, .8, seed + 3, (1, 1.6))
    check = np.clip(1 - np.abs(noise(SIZE, 7, 4, .5, seed + 4, (16, 1))) / .05, 0, 1) * (noise(SIZE, 3, 2, .6, seed + 5, (2, 1)) > .7)
    x = .5 + .13 * grain + .13 * broad + .05 * fine + .05 * adze
    rgb = mix(stops, x) * (1 - .62 * check[..., None])
    save(out, name, rgb, normal_of(grain * .0009 + adze * .0022 + fine * .0003 - check * .006, 2.))


def field_boards(out):
    """Riven boards, grain along v; the joints come from modelled planks."""
    r = np.random.default_rng(77)
    n = 9
    e = np.linspace(0, 1, n + 1)
    e[1:-1] += r.uniform(-.018, .018, n - 1)
    x = (np.arange(SIZE) + .5) / SIZE
    grain = noise(SIZE, 26, 5, .35, 31, (1, 14))
    broad = noise(SIZE, 4, 4, .6, 32, (1, 6))
    fine = noise(SIZE, 90, 3, .2, 33, (1, 18))
    idx = np.clip(np.searchsorted(e, x) - 1, 0, n - 1)
    d = np.minimum(x - e[idx], e[idx + 1] - x) * 2.
    tone = r.normal(0, .13, n)[idx][None]
    grain = np.array([np.roll(grain[:, i], int(k * 137)) for i, k in enumerate(idx)]).T
    v = .5 + .13 * grain + .10 * broad + .05 * fine + tone
    gap = np.clip(1 - d / .010, 0, 1)[None]
    rgb = mix(['5f4530', '7f6043', '997854', 'b39468'], v) * (1 - .72 * gap[..., None])
    lift = r.uniform(0, .012, n)[idx][None]
    h = np.clip(d / .010, 0, 1)[None] * .012 + lift + grain * .0008 + fine * .0003
    save(out, 'boards', rgb, normal_of(np.broadcast_to(h, (SIZE, SIZE)).copy(), 2., .8))


def field_hide(out):
    a, b, c = noise(SIZE, 3, 5, .6, 60), noise(SIZE, 14, 4, .4, 61, (1, 2)), noise(SIZE, 60, 3, .2, 62, (1, 5))
    rgb = mix(['6b4a30', '8f6843', 'a98355', 'bd9a6c'], .5 + .11 * a + .08 * b + .05 * c)
    u = np.abs((np.arange(SIZE) / SIZE * 2) % 1 - .5) * 1.
    seam = np.clip(1 - (.5 - u) / .012, 0, 1)[None]
    stitch = seam * ((np.arange(SIZE)[:, None] // 14) % 2)
    rgb = rgb * (1 - .5 * seam[..., None]) + srgb('d9c39a') * .35 * stitch[..., None]
    save(out, 'hide', rgb, normal_of(a * .006 + b * .0016 - seam * .006, 2.))


def field_cloth(out):
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    warp = np.sin(x * math.tau * 128)
    weft = np.sin(y * math.tau * 128)
    w = np.maximum(warp * (np.sin(y * math.tau * 64) > 0), weft * (np.sin(x * math.tau * 64) > 0))
    a = noise(SIZE, 4, 5, .6, 70)
    rgb = mix(['cfc6b2', 'e6decb', 'f3ecdb'], .55 + .12 * a + .10 * w)
    save(out, 'cloth', rgb, normal_of(a * .004 + w * .0004, 2.))


def field_lattice(out):
    """Quarries of blown glass in lead cames, one pane pattern per half metre."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    u, v = (x * 6 + y * 4) % 1, (x * 6 - y * 4) % 1
    d = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
    cell = np.floor(x * 6 + y * 4) * 7 % 24 + np.floor(x * 6 - y * 4) * 13 % 24
    r = np.random.default_rng(5).normal(0, .12, 512)
    tone = r[(cell % 512).astype(int)]
    lead = np.clip(1 - (d - .035) / .02, 0, 1)
    rgb = mix(['26394a', '45647a', '86a3a6', 'c9cfa8'], .42 + tone + .10 * noise(SIZE, 5, 4, .6, 81)) * (1 - lead[..., None]) + srgb('38383a') * lead[..., None]
    save(out, 'lattice', rgb, normal_of(lead * .004 + noise(SIZE, 9, 3, .5, 82) * .0010, .5))


GEOMETRY = {  # name: (builder, metres, relief strength of the normal map)
    'thatch': (thatch, 2.), 'oldreed': (oldreed, 2.), 'turf': (turf, 2.), 'bark': (bark, 2.),
    'claytile': (claytile, 2.), 'shingle': (shingle, 2.), 'slate': (slate, 2.), 'stoneslab': (stoneslab, 2.),
    'romantile': (romantile, 2.), 'wattle': (wattle, 1.), 'rubble': (rubble, 2.), 'fieldstone': (fieldstone, 2.),
    'ashlar': (ashlar, 2.), 'mudbrick': (mudbrick, 2.), 'brick': (brick, 2.), 'romanbrick': (romanbrick, 2.),
}


def bake(out, name):
    import bpy
    fn, t = GEOMETRY[name]
    p = Patch(t)
    fn(p)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    v = np.vstack(p.v)
    sizes = np.array([len(f) for f in p.f])
    flat = np.fromiter((i for f in p.f for i in f), np.int32)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v)); me.vertices.foreach_set('co', v.astype(np.float32).ravel())
    me.loops.add(len(flat)); me.loops.foreach_set('vertex_index', flat)
    me.polygons.add(len(sizes)); me.polygons.foreach_set('loop_start', np.r_[0, np.cumsum(sizes)[:-1]].astype(np.int32))
    me.update(calc_edges=True); me.validate()
    att = me.color_attributes.new('tone', 'FLOAT_COLOR', 'CORNER')
    col = np.repeat(np.c_[np.array(p.c), np.ones(len(p.c))], sizes, 0).astype(np.float32)
    if len(att.data) == len(col):
        att.data.foreach_set('color', col.ravel())
    ob = bpy.data.objects.new(name, me); s.collection.objects.link(ob)

    def material(kind):
        m = bpy.data.materials.new(kind); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        o = nt.nodes.new('ShaderNodeOutputMaterial')
        if kind == 'colour':
            a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'tone'
            nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 34; nz.inputs['Detail'].default_value = 5
            geo = nt.nodes.new('ShaderNodeNewGeometry')
            nt.links.new(geo.outputs['Position'], nz.inputs['Vector'])
            rp = nt.nodes.new('ShaderNodeMapRange'); rp.inputs['To Min'].default_value = .72; rp.inputs['To Max'].default_value = 1.28
            mul = nt.nodes.new('ShaderNodeVectorMath'); mul.operation = 'SCALE'
            b = nt.nodes.new('ShaderNodeBsdfDiffuse')
            nt.links.new(nz.outputs[0], rp.inputs[0]); nt.links.new(a.outputs[0], mul.inputs[0]); nt.links.new(rp.outputs[0], mul.inputs['Scale'])
            nt.links.new(mul.outputs[0], b.inputs[0]); nt.links.new(b.outputs[0], o.inputs[0])
        else:
            geo = nt.nodes.new('ShaderNodeNewGeometry')
            h = nt.nodes.new('ShaderNodeVectorMath'); h.operation = 'MULTIPLY_ADD'
            h.inputs[1].default_value = (.5,) * 3; h.inputs[2].default_value = (.5,) * 3
            e = nt.nodes.new('ShaderNodeEmission')
            nt.links.new(geo.outputs['Normal'], h.inputs[0]); nt.links.new(h.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0])
        return m

    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam)
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = t; cam.location = (t / 2, t / 2, 5); s.camera = cam
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 1.
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.max_bounces = 2; s.cycles.use_denoising = False
    s.render.resolution_x = s.render.resolution_y = SIZE; s.render.image_settings.file_format = 'PNG'
    s.view_settings.look = 'None'
    os.makedirs('/tmp/bake', exist_ok=True)
    for kind, spp, view in (('colour', 28, 'Standard'), ('normal', 6, 'Raw')):
        me.materials.clear(); me.materials.append(material(kind))
        s.cycles.samples = spp; s.view_settings.view_transform = view
        s.render.filepath = f'/tmp/bake/{name}_{kind}.png'
        bpy.ops.render.render(write_still=True)
    im = Image.open(f'/tmp/bake/{name}_colour.png').convert('RGB')
    im.save(f'{out}/{name}.webp', quality=90, method=5)
    n = np.asarray(Image.open(f'/tmp/bake/{name}_normal.png').convert('RGB')).astype(np.float32) / 127.5 - 1
    n[..., :2] -= n[..., :2].mean((0, 1)) * .85  # the lean of a course belongs to the roof slope
    n[..., 2] = np.maximum(n[..., 2], .25)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_normal.webp', quality=92, method=5)
    print('baked', name, len(p.f), flush=True)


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
        FIELDS[name](out) if name in FIELDS else bake(out, name)
