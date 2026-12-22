"""Ground seen from eye level: turf, leaf litter, trodden earth, gravel and
the stone paving of streets. Modelled piece by piece like the house coverings
and packed as layers of two array textures.

    python3 tools/heritage/bake_ground.py assets/heritage/ground [names ...]

ground_colour.webp   colour, height in alpha       (one 2048 px layer below the other)
ground_shape.webp    normal x, normal y, roughness, shade in alpha
stone_centres.png    way from each point to the middle of its stone (paving layers)
ground.json          repeat, relief and mean colour of every layer
"""
import sys, os, json, math, tempfile
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_coverings as bc
from bake_coverings import Patch, srgb, bed, voronoi, noise, normal_of

LAYERS = ['meadow', 'litter', 'earth', 'gravel', 'basalt', 'setts']
SIZE = bc.SIZE


def vary(colours, n, spread=.12, hue=.035, weights=None):
    pal = np.array([srgb(c) for c in colours])
    c = pal[bc.rng.choice(len(pal), n, p=weights)]
    return np.clip(c * (1 + bc.rng.normal(0, spread, n))[:, None] * (1 + bc.rng.normal(0, hue, (n, 3))), 0, 1)


def pebbles(p, n, small, large, colours, sink=.45, power=2.2, spread=.14):
    """Rounded stones of many sizes, lying as they fell."""
    r = bc.rng
    q = r.random((n, 2)) * p.t
    rad = small + (large - small) * r.random(n) ** power
    k = 9
    a = np.linspace(0, math.tau, k + 1)[:-1] + r.random((n, 1)) * math.tau
    wob = 1 + r.normal(0, .10, (n, k))
    sx, turn = r.uniform(.62, 1., n), r.random(n) * math.pi
    ring = np.stack([np.cos(a) * wob, np.sin(a) * wob * sx[:, None]], -1)
    c, s = np.cos(turn)[:, None], np.sin(turn)[:, None]
    ring = np.stack([ring[..., 0] * c - ring[..., 1] * s, ring[..., 0] * s + ring[..., 1] * c], -1)
    base = np.interp(rad, [small, large], [0, .004])
    rows = []
    for f, z in ((1., -.1), (.93, .32), (.68, .72), (.34, .95)):
        z3 = base + rad * (z * (1 - sink) + .02)
        rows.append(np.concatenate([q[:, None] + ring * (rad * f)[:, None, None], np.repeat(z3[:, None], k, 1)[..., None]], -1))
    top = np.concatenate([q, (base + rad * (1 - sink))[:, None]], -1)[:, None]
    v = np.concatenate(rows + [top], 1)
    faces = [[r0 * k + i, r0 * k + (i + 1) % k, (r0 + 1) * k + (i + 1) % k, (r0 + 1) * k + i] for r0 in range(3) for i in range(k)]
    faces += [[3 * k + i, 3 * k + (i + 1) % k, 4 * k] for i in range(k)]
    p.many(v, faces, vary(colours, n, spread))


def blades(p, n, length, width, height, colours, weights=None, flat=0.):
    r = bc.rng
    q = r.random((n, 2)) * p.t
    clump = .5 + .5 * np.sin(q[:, 0] * math.tau * 3 / p.t + 1.3 * np.sin(q[:, 1] * math.tau * 2 / p.t)) * np.sin(q[:, 1] * math.tau * 4 / p.t + 1)
    a = r.random(n) * math.tau
    h = r.uniform(*height, n) * (.55 + .8 * clump)
    d = np.c_[np.cos(a), np.sin(a)] * r.uniform(*length, n)[:, None]
    s = np.c_[-d[:, 1], d[:, 0]] / np.linalg.norm(d, axis=1)[:, None] * width * r.uniform(.7, 1.3, n)[:, None]
    side = np.c_[-d[:, 1], d[:, 0]] * r.normal(0, .22, n)[:, None]
    m, e = q + d * .5 + side, q + d
    z = lambda f: h * f
    v = np.stack([np.c_[q - s * .6, z(0) + flat], np.c_[q + s * .6, z(0) + flat], np.c_[m + s, z(.75) + flat], np.c_[e, z(1.) * r.uniform(.6, 1., n) + flat], np.c_[m - s, z(.8) + flat], np.c_[m, z(.68) + flat]], 1)
    p.many(v, [[0, 1, 2, 5], [0, 5, 4], [5, 2, 3], [4, 5, 3]], vary(colours, n, .15, .04, weights))


def discs(p, n, radius, z, colours, lobes=3, notch=.0):
    """Clover and daisy leaves: small lobes about one stalk."""
    r = bc.rng
    q = r.random((n, 2)) * p.t
    size, turn, col = r.uniform(*radius, n), r.random(n) * math.tau, vary(colours, n, .10, .03)
    zz = r.uniform(*z, n)
    for l in range(lobes):
        a = turn + l * math.tau / lobes
        d, w = np.c_[np.cos(a), np.sin(a)] * size[:, None], np.c_[-np.sin(a), np.cos(a)] * size[:, None]
        pts = [(0, 0, 0), (.45, .40, .003), (.95, .42, .001), (1.08, .0, -.001), (.95, -.42, .001), (.45, -.40, .003), (.55, 0, -.002)]
        v = np.stack([np.c_[q + d * x + w * y, zz + dz] for x, y, dz in pts], 1)
        p.many(v, [[0, 6, 1], [1, 6, 3, 2], [3, 6, 5, 4], [5, 6, 0]], np.clip(col * r.uniform(.9, 1.1, (n, 1)), 0, 1))


def meadow(p):
    bed(p, '3d3020')
    pebbles(p, 700, .003, .012, ['8b8068', '6f6552', '9a8f78'], .3)
    blades(p, 60000, (.03, .085), .0019, (.004, .016), ['5c6a2f', '6f7a38', '87854a', 'a3965c', '4c5a2a'], [.3, .28, .18, .1, .14])
    discs(p, 5200, (.008, .015), (.014, .026), ['5a7434', '4b672f', '6c8240'])
    blades(p, 80000, (.035, .11), .0022, (.015, .042), ['64752f', '788a3a', '566a2b', '97974d', 'b0a566', '86954a'], [.27, .25, .2, .13, .06, .09])
    blades(p, 5000, (.07, .16), .0016, (.02, .03), ['bba873', 'a8935c', '8d7a49'], flat=.018)
    discs(p, 420, (.004, .006), (.045, .055), ['e4dfcb', 'e8d774', 'dcd6c4'], 7)


def leaf_shapes(p, n, size, z, colours, lobed):
    r = bc.rng
    q = r.random((n, 2)) * p.t
    s, a = r.uniform(*size, n), r.random(n) * math.tau
    d, w = np.c_[np.cos(a), np.sin(a)] * s[:, None], np.c_[-np.sin(a), np.cos(a)] * s[:, None]
    base, tilt, roll, curl = r.uniform(*z, n), r.normal(0, .16, n), r.normal(0, .18, n), r.uniform(-.06, .16, n)
    if lobed:   # oak
        half = [(-.62, .06), (-.46, .15), (-.34, .10), (-.16, .27), (-.04, .15), (.16, .32), (.28, .18), (.44, .24), (.56, .10)]
    else:       # birch, lime
        half = [(-.55, .08), (-.36, .30), (-.10, .36), (.14, .30), (.36, .18), (.52, .07)]
    outline = [(-.75, 0)] + half + [(.72, 0)] + [(x, -y) for x, y in half[::-1]]
    spine = [(-.35, 0), (0, 0), (.35, 0)]
    pts = outline + spine
    v = np.stack([np.c_[q + d * x + w * y, base + s * (tilt * x + roll * y + curl * abs(y) * 2.4)] for x, y in pts], 1)
    m, k = len(half), len(outline)
    faces = []
    near = lambda x: k + int(np.argmin([abs(x - c[0]) for c in spine]))
    for i in range(k):
        j = (i + 1) % k
        a_, b_ = near(outline[i][0]), near(outline[j][0])
        faces.append([i, j, b_] if a_ == b_ else [i, j, b_, a_])
    p.many(v, faces, vary(colours, n, .16, .05))


def twigs(p, n, length, radius, colours):
    r = bc.rng
    q, a = r.random((n, 2)) * p.t, r.random(n) * math.tau
    d = np.c_[np.cos(a), np.sin(a)] * r.uniform(*length, n)[:, None]
    s = np.c_[-np.sin(a), np.cos(a)] * r.uniform(*radius, n)[:, None]
    bend = s * r.normal(0, 4, n)[:, None]
    rad = np.linalg.norm(s, axis=1)
    z = r.uniform(.018, .034, n)
    rows = []
    for f, th in ((0, 1.), (.5, .85), (1, .45)):
        c = q + d * f + bend * (1 - abs(f - .5) * 2)
        rows += [np.c_[c - s * th, z], np.c_[c, z + rad * th * 1.2], np.c_[c + s * th, z]]
    v = np.stack(rows, 1)
    p.many(v, [[0, 1, 4, 3], [1, 2, 5, 4], [3, 4, 7, 6], [4, 5, 8, 7]], vary(colours, n, .15))


def litter(p):
    bed(p, '33271b')
    pebbles(p, 500, .004, .014, ['746a58', '5e5545'], .3)
    leaf_shapes(p, 2600, (.030, .052), (.001, .010), ['5a4027', '6b4c2d', '4a3521', '3f3122', '745a38'], False)
    blades(p, 9000, (.03, .06), .0011, (.004, .014), ['7a5a35', '8f6d42', '5c4429'], flat=.006)
    leaf_shapes(p, 1500, (.045, .075), (.008, .018), ['7a5431', '8d6538', '64472b', '9c7747', '543c26'], True)
    twigs(p, 260, (.06, .28), (.0022, .0058), ['5d4a37', '776250', '45372a', '8a7a68'])
    leaf_shapes(p, 1100, (.028, .050), (.016, .030), ['94733f', '826036', 'a08350', '6c4b2b', '77783f'], False)
    blades(p, 7000, (.02, .05), .0014, (.012, .03), ['5b6d2c', '6f7f38', '4a5d28'])
    discs(p, 500, (.007, .013), (.02, .034), ['4f6b2c', '5f7a36', '3f5a28'])


def earth(p):
    bed(p, '7d6447')
    pebbles(p, 9000, .0012, .006, ['8f7857', '6b5540', 'a08a68', '75634c'], .45)
    pebbles(p, 1500, .004, .017, ['9a8d76', '82776a', 'aa9a7d', '6f675c', '8b7355'], .55)
    blades(p, 900, (.03, .11), .0014, (.002, .007), ['b39a68', '9a8354', '7d6a44'], flat=.003)


def gravel(p):
    bed(p, '6f5a42')
    pebbles(p, 9000, .002, .008, ['9a8b71', '7f725e', 'b0a084', '6e6455'], .4)
    pebbles(p, 5200, .008, .021, ['a59a86', '8c8375', 'b6a98f', '777066', '9d8765', 'c2b8a2', '8f7a68'], .5, 1.6)
    pebbles(p, 900, .018, .036, ['a39a8a', '8a837a', 'b3a790', '716c66'], .62, 1.8)


def fitted(p, nx, ny, colours, gap, z, corner=.07):
    """Large polygonal blocks cut to fit their neighbours."""
    from scipy.spatial import Voronoi
    r, t = bc.rng, p.t
    gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
    q = np.c_[((gx + .5 * (gy % 2) + .5) / nx).ravel(), ((gy + .5) / ny).ravel()] * t
    q = np.mod(q + r.uniform(-1, 1, q.shape) * [t / nx * .33, t / ny * .30], t)
    around = np.vstack([q + (i * t, j * t) for i in (0, -1, 1) for j in (0, -1, 1)])
    vo = Voronoi(around)
    # Joints wander a little, the same way on both sides.
    def joint(a, b):
        key = tuple(np.round(np.mod(np.minimum(a, b) + 1e-6, t) * 500).astype(int)) + tuple(np.round(np.mod(np.maximum(a, b) + 1e-6, t) * 500).astype(int))
        e = np.random.default_rng(abs(hash(key)) % 2 ** 32)
        d = b - a
        return a + d * .5 + np.array([-d[1], d[0]]) * e.normal(0, .035) * (1 if (a[0], a[1]) < (b[0], b[1]) else -1)
    for i in range(len(q)):
        poly = vo.vertices[vo.regions[vo.point_region[i]]]
        m = poly.mean(0)
        poly = poly[np.argsort(np.arctan2(*(poly - m).T[::-1]))]
        line = []
        for k in range(len(poly)):
            a, b, c = poly[k - 1], poly[k], poly[(k + 1) % len(poly)]
            line += [b + (a - b) * corner, b + (c - b) * corner, joint(b, c)]
        line = np.array(line)
        k, rad = len(line), np.linalg.norm(line - m, axis=1).mean()
        h, tilt = z * r.uniform(.90, 1.10), r.normal(0, .018, 2)
        rings = []
        for f, zz in ((1 - gap / rad, 0), (1 - gap * 1.25 / rad, h * .80), (1 - gap * 2.6 / rad, h * .955), (.80, h * .99), (.40, h)):
            ring = m + (line - m) * f
            rings.append(np.c_[ring, zz + (ring - m) @ tilt * (zz > 0) + r.normal(0, .0016, k) * (zz > 0)])
        faces = [[4 * k + a for a in range(k)]] + [[l * k + a, l * k + (a + 1) % k, (l + 1) * k + (a + 1) % k, (l + 1) * k + a] for l in range(4) for a in range(k)]
        p.add(np.vstack(rings), faces, vary(colours, 1, .07, .015)[0])


def basalt(p):
    bed(p, '5f503e', .040)
    pebbles(p, 5200, .002, .009, ['8b7c66', '6b6050', '9d8f77'], .4)
    for i in range(len(p.v) - 1, 0, -1): p.v[i][:, 2] += .038
    fitted(p, 7, 8, ['6d6962', '77726a', '625f5c', '807a70', '686461', '8a8072'], .011, .085)


def setts(p):
    """River cobbles set on edge in rough courses."""
    bed(p, '6b5b45', .022)
    pebbles(p, 2600, .002, .007, ['8b7c66', '6b6050'], .4)
    for i in range(len(p.v) - 1, 0, -1): p.v[i][:, 2] += .020
    voronoi(p, 20, 23, ['8d867b', '9c9281', '7a746c', 'a59a86', '86786a', '6f6d6b', '94826e'], .0045, .052, relax=2, spread=.10)


# metres, grain, stretch, bump, moss share, moss colour, roughness, swells
SPEC = {
    'meadow': (2.6, meadow, (120, 1., 1., .0004, 0., '6f7238', .95), 0.),
    'litter': (2.6, litter, (120, 1., 1., .0005, .05, '55662c', .92), 0.),
    'earth': (2.6, earth, (70, 1., 1., .0030, 0., '6f7238', .95), .010),
    'gravel': (2.2, gravel, (90, 1., 1., .0012, 0., '6f7238', .93), .006),
    'basalt': (4.0, basalt, (70, 1., 1., .0013, .012, '6f7440', .58), 0.),
    'setts': (2.6, setts, (90, 1., 1., .0012, .04, '6a7040', .72), 0.),
}


def centres(piece, size=512):
    """Offset from every point to the middle of its stone, in repeats."""
    ids = piece[::SIZE // size, ::SIZE // size]
    u, inv = np.unique(np.round(ids * 1e7).astype(np.int64), return_inverse=True)
    inv = inv.reshape(ids.shape)
    y, x = (np.mgrid[0:size, 0:size] + .5) / size * math.tau
    n = np.bincount(inv.ravel())
    mean = lambda f: np.bincount(inv.ravel(), f.ravel()) / n
    cx, cy = np.arctan2(mean(np.sin(x)), mean(np.cos(x)))[inv], np.arctan2(mean(np.sin(y)), mean(np.cos(y)))[inv]
    wrap = lambda a: (a + math.pi) % math.tau - math.pi
    off = np.dstack([wrap(cx - x), wrap(cy - y)]) / math.tau
    off[np.abs(off).max(2) > .2] = 0   # the bed between the stones
    return off


def bake(name, tmp):
    metres, fn, micro, swell = SPEC[name]
    bc.rng = np.random.default_rng(sum(map(ord, name)))
    bc.rng_id = np.random.default_rng(sum(map(ord, name)) + 1)
    bc.GEOMETRY[name], bc.MICRO[name] = (fn, metres), micro
    keep = {}
    old = bc.finish

    def catch(out, n, images, *rest):
        keep['piece'] = images['piece'][..., 0].copy()
        if name in ('meadow', 'litter'):   # blades are their own grain
            images['piece'] = images['piece'] * 0
        if swell:
            big = noise(SIZE, 5, 6, .55, 3) * swell
            nb = normal_of(big, metres) * .5 + .5
            images['normal'] = images['normal'] + (nb - (.5, .5, 1.))
            images['field'][..., 0] = np.clip(images['field'][..., 0] * .7 + .15 + big / max(rest[1], .01) * .5, 0, 1)
        old(out, n, images, *rest)
    bc.finish = catch
    bc.bake(tmp, name)
    bc.finish = old
    return keep['piece']


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    tmp = os.environ.get('GROUND_TMP') or tempfile.mkdtemp()
    os.makedirs(tmp, exist_ok=True)
    for name in sys.argv[2:] or LAYERS:
        if name == 'pack': break
        piece = bake(name, tmp)
        if name in ('basalt', 'setts'): np.save(f'{tmp}/{name}_centres.npy', centres(piece))
    if not all(os.path.exists(f'{tmp}/{n}_surface.webp') for n in LAYERS): sys.exit()
    note, colour, shape = {}, [], []
    depth = json.load(open(f'{tmp}/surfaces.json'))
    for name in LAYERS:
        c, n, s = (np.array(Image.open(f'{tmp}/{name}{k}.webp').convert('RGB')) for k in ('', '_normal', '_surface'))
        colour.append(np.dstack([c, s[..., 0]]))
        shape.append(np.dstack([n[..., 0], n[..., 1], s[..., 1], s[..., 2]]))
        lin = (c / 255.) ** 2.2
        note[name] = {'metres': SPEC[name][0], 'relief': depth[name], 'mean': [round(float(v), 4) for v in lin.mean((0, 1))]}
    Image.fromarray(np.vstack(colour)).save(f'{out}/ground_colour.webp', quality=84, alpha_quality=70, method=4, exact=True)
    Image.fromarray(np.vstack(shape)).save(f'{out}/ground_shape.webp', quality=84, alpha_quality=70, method=4, exact=True)
    a, b = (np.load(f'{tmp}/{n}_centres.npy') for n in ('basalt', 'setts'))
    Image.fromarray((np.clip(np.dstack([a, b]) * 2.5 + .5, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/stone_centres.png')
    json.dump(note, open(f'{out}/ground.json', 'w'), indent='\t')
    print(note)
