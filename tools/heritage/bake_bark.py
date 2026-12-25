"""Bark of each tree species as a tiling metre of trunk.

    python3 tools/heritage/bake_bark.py assets/heritage/bark [names ...]

Bark is grown as a height field: long plates between wandering furrows, cracked across,
with fibres, flakes, lenticels or ring scars on top. <name>.webp is the colour,
<name>_shape.webp holds the normal in red and green, roughness in blue, height in alpha.
"""
import sys, os
import numpy as np
import cv2
from scipy.spatial import cKDTree
from PIL import Image

N = 1024
ys, xs = np.mgrid[0:N, 0:N].astype(np.float32) / N


def srgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(np.float32)


def fold(f, a, b):
    t = np.clip((f - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def cloud(seed, fx, fy, octaves=4, gain=.5):
    """Periodic value noise, -1..1; fx and fy are cells per tile."""
    out, amp, total = np.zeros((N, N), np.float32), 1., 0.
    rng = np.random.default_rng(seed)
    for _ in range(octaves):
        g = rng.random((fy, fx)).astype(np.float32) * 2 - 1
        x, y = xs * fx, ys * fy
        i, j = np.floor(x).astype(int), np.floor(y).astype(int)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        i0, i1, j0, j1 = i % fx, (i + 1) % fx, j % fy, (j + 1) % fy
        out += amp * ((g[j0, i0] * (1 - u) + g[j0, i1] * u) * (1 - v) + (g[j1, i0] * (1 - u) + g[j1, i1] * u) * v)
        total += amp; amp *= gain; fx, fy = min(fx * 2, N // 2), min(fy * 2, N // 2)
    return out / total


def plates(seed, across, along, warp=.35, jitter=.9, wx=5, wy=3, rag=.16):
    """Distance to the nearest seam between elongated cells (0 at the seam) and a value per cell."""
    rng = np.random.default_rng(seed)
    gx, gy = np.meshgrid(np.arange(across), np.arange(along))
    px = (gx + .5 + (rng.random(gx.shape) - .5) * jitter + (gy % 2) * .5) % across
    py = (gy + .5 + (rng.random(gx.shape) - .5) * jitter) % along
    centres = np.c_[px.ravel(), py.ravel()]
    tree = cKDTree(centres, boxsize=(across, along))
    a = (xs * across + cloud(seed + 1, wx, wy, 3) * warp * 1.6 + cloud(seed + 3, 34, 26, 4, .6) * rag) % across
    b = (ys * along + cloud(seed + 2, wx, wy, 3) * warp + cloud(seed + 4, 34, 26, 4, .6) * rag) % along
    d, k = tree.query(np.c_[a.ravel(), b.ravel()], k=2, workers=2)
    # True distance to the border between two cells, so a furrow keeps its width.
    gap = np.abs(centres[k[:, 0]] - centres[k[:, 1]]); gap = np.minimum(gap, np.array([across, along]) - gap)
    seam = ((d[:, 1] ** 2 - d[:, 0] ** 2) / np.maximum(2 * np.linalg.norm(gap, axis=1), 1e-3)).reshape(N, N).astype(np.float32)
    tone = rng.random(across * along).astype(np.float32)[k[:, 0]].reshape(N, N)
    return seam, tone


def blur(f, s):
    k = int(s * 4) | 1
    return cv2.GaussianBlur(np.pad(f, k, 'wrap'), (0, 0), s)[k:-k, k:-k]


def mix(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]


def finish(out, name, h, col, rough, metres, relief):
    """relief: metres between the deepest furrow and the ridge."""
    h = (h - h.min()) / (h.max() - h.min())
    px = metres / N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * relief / (2 * px)
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * relief / (2 * px)
    n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    cavity = np.clip(.5 + (h - blur(h, 14)) * 1.6, 0, 1) * .55 + np.clip(.5 + (h - blur(h, 4)) * 2.6, 0, 1) * .45
    col = np.clip(col * (.60 + .78 * cavity)[..., None], 0, 1)
    col = np.where(col <= .0031308, col * 12.92, 1.055 * np.maximum(col, 1e-6) ** (1 / 2.4) - .055)
    Image.fromarray((col * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.webp', quality=88)
    img = np.dstack([n[..., :2] * .5 + .5, np.clip(rough, 0, 1), h])
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_shape.webp', quality=88, alpha_quality=88, exact=True)
    print('bark', name, flush=True)


def lichen(col, seed, amount, tones=('9aa58a', 'b4b9a0'), size=5):
    f = cloud(seed, size, size, 5, .6); spots = fold(f, .32 - amount * .5, .52 - amount * .4) * fold(cloud(seed + 9, 40, 40, 3), -.35, .25)
    return mix(col, mix(np.broadcast_to(srgb(tones[0]), col.shape), np.broadcast_to(srgb(tones[1]), col.shape), fold(cloud(seed + 3, 30, 30, 2), -.4, .4)), spots * .72)


def furrowed(seed, across, along, warp, tones, deep, fibre=.20, crack=.35, scale=(.03, .34)):
    """Oak and its kin: ridges that split and join again."""
    seam, tone = plates(seed, across, along, warp)
    minor, tone2 = plates(seed + 40, int(across * 2.2), int(along * 3.4), warp * .8, rag=.24)
    broad = cloud(seed + 7, 4, 3, 3)
    lo, hi = scale
    ridge = fold(seam, lo + .05 * broad, hi + .10 * broad)
    small = fold(minor, .02, .22)
    line = cloud(seed + 5, 120, 12, 5, .62); grit = cloud(seed + 8, 90, 90, 4, .7)
    steps = fold(cloud(seed + 6, 14, 60, 4, .6), .10, .34)
    h = ridge * (.62 + .24 * small + .20 * tone) + line * fibre * .42 * (.35 + ridge) - steps * crack * .26 * ridge + grit * .10
    base = mix(np.broadcast_to(srgb(tones[0]), (N, N, 3)), np.broadcast_to(srgb(tones[1]), (N, N, 3)), np.clip(.15 + tone * .35 + tone2 * .30 + line * .55 + grit * .25, 0, 1))
    col = mix(np.broadcast_to(srgb(deep), (N, N, 3)), base, fold(ridge, .0, .62))
    return h, col, .94 - .10 * ridge


def oak(out):
    h, c, g = furrowed(3, 21, 4, .75, ('544a3e', '82776a'), '463c32', .34, .45)
    finish(out, 'oak', h, lichen(c, 71, .22), g, 1., .024)


def lime(out):
    h, c, g = furrowed(17, 30, 3, .60, ('5f574d', '867e71'), '50483f', .34, .14, (.02, .40))
    finish(out, 'lime', h, lichen(c, 73, .12), g, 1., .012)


def maple(out):
    h, c, g = furrowed(23, 19, 7, .55, ('6a6257', '918a7d'), '564d44', .24, .32, (.01, .24))
    finish(out, 'maple', h, lichen(c, 75, .26, ('9ea58c', 'b3ae88')), g, 1., .010)


def willow(out):
    h, c, g = furrowed(29, 16, 4, 1.1, ('5c5245', '857a6a'), '443a30', .34, .30, (.04, .42))
    finish(out, 'willow', h, lichen(c, 77, .18), g, 1., .028)


def olive(out):
    h, c, g = furrowed(37, 15, 5, 1.5, ('6a6358', '948d80'), '4c4339', .42, .32, (.02, .38))
    knots = fold(cloud(38, 5, 7, 3), .30, .62)
    finish(out, 'olive', h * (1 - .4 * knots) + .22 * knots, lichen(c, 79, .20), g, 1., .028)


def birch(out):
    """White paper bark, dark pores across, black split scars and curled edges."""
    white = mix(np.broadcast_to(srgb('d9d3c6'), (N, N, 3)), np.broadcast_to(srgb('f0ebe0'), (N, N, 3)), fold(cloud(41, 4, 26, 4), -.5, .5))
    white = mix(white, np.broadcast_to(srgb('d8b9a0'), (N, N, 3)), fold(cloud(42, 5, 9, 4), .12, .62) * .42)
    rng = np.random.default_rng(43)
    pores, scars, rims = np.zeros((N, N), np.float32), np.zeros((N, N), np.float32), np.zeros((N, N), np.float32)
    def dab(img, x, y, a, b, value, turn=0.):
        for dx in (-N, 0, N):
            for dy in (-N, 0, N):
                if -a * 2 < x + dx < N + a * 2 and -b * 3 < y + dy < N + b * 3:
                    cv2.ellipse(img, (int((x + dx) * 16), int((y + dy) * 16)), (int(a * 16), int(b * 16)), turn, 0, 360, float(value), -1, cv2.LINE_AA, 4)
    for _ in range(620): dab(pores, rng.random() * N, rng.random() * N, rng.uniform(5, 34), rng.uniform(.8, 2.3), rng.uniform(.4, 1.))
    for _ in range(70): dab(pores, rng.random() * N, rng.random() * N, rng.uniform(40, 120), rng.uniform(1.2, 2.6), rng.uniform(.5, .9))
    for _ in range(9):
        x, y, w = rng.random() * N, rng.random() * N, rng.uniform(46, 118)
        for k in range(26):
            f = k / 25. - .5
            dab(scars, x + f * w * 1.7 + rng.normal(0, 3), y - abs(f) * w * .42 + rng.normal(0, 3), w * .10, w * (.20 * (1 - (2 * f) ** 2) + .03), 1.)
        for k in range(16):
            f = k / 15. - .5
            dab(rims, x + f * w * 2.3, y - abs(f) * w * .62 - w * .10, w * .10, w * .035, 1.)
    wob = cloud(44, 30, 30, 4) * 7
    move = lambda f: cv2.remap(np.pad(f, 16, 'wrap'), (xs * N + 16 + wob).astype(np.float32), (ys * N + 16 + np.roll(wob, 77, 0) * .7).astype(np.float32), cv2.INTER_LINEAR)
    pores, scars, rims = move(pores), move(scars), move(rims)
    grain = cloud(45, 60, 110, 4, .6)
    dark = np.clip(scars * (.80 + .35 * grain), 0, 1)
    col = mix(white * (1 + .07 * grain)[..., None], np.broadcast_to(srgb('4a4038'), (N, N, 3)), np.clip(pores * .78, 0, 1))
    col = mix(col, np.broadcast_to(srgb('8d8274'), (N, N, 3)), rims * .55)
    col = mix(col, mix(np.broadcast_to(srgb('231d19'), (N, N, 3)), np.broadcast_to(srgb('4f453b'), (N, N, 3)), fold(grain, -.2, .6)), dark)
    peel = fold(cloud(46, 3, 40, 3), .34, .40)
    h = .62 + .10 * cloud(47, 3, 30, 3) + .06 * peel - pores * .10 - dark * (.34 + .5 * np.maximum(0, grain)) + rims * .12
    finish(out, 'birch', h, col, .62 + .30 * dark, 1., .011)


def pine(out):
    """Broad fire-coloured plates, themselves built of thin leaves of bark."""
    seam, tone = plates(51, 10, 4, .60, .95, 6, 5, .16)
    leaf, tone2 = plates(52, 26, 14, .70, 1., 9, 9, .34)
    leaf3, tone3 = plates(53, 52, 44, .6, 1., 9, 9, .34)
    grit = cloud(54, 90, 70, 4, .7)
    ridge = fold(seam, .02, .26)
    h = ridge * (.50 + tone2 * .34 + tone3 * .13) + fold(leaf, 0, .08) * .06 * ridge + grit * .07
    warm = mix(np.broadcast_to(srgb('7a5a47'), (N, N, 3)), np.broadcast_to(srgb('97755b'), (N, N, 3)), np.clip(tone2 * .8 + grit * .3, 0, 1))
    warm = mix(warm, np.broadcast_to(srgb('8f857a'), (N, N, 3)), fold(tone3 * .5 + tone * .35 + tone2 * .25, .42, .86) * .80)
    col = mix(np.broadcast_to(srgb('553f33'), (N, N, 3)), warm, fold(ridge, .0, .5))
    finish(out, 'pine', h, col, .92 - .08 * ridge, 1., .022)


def spruce(out):
    """Small round scales, grey over rust."""
    seam, tone = plates(61, 19, 17, .55, 1., 8, 8)
    fine, tone2 = plates(62, 46, 42, .5, 1., 9, 9)
    ridge = fold(seam, .03, .26)
    h = ridge * (.55 + .32 * tone) + tone2 * .12 * ridge + cloud(63, 70, 70, 3) * .03
    base = mix(np.broadcast_to(srgb('715d4f'), (N, N, 3)), np.broadcast_to(srgb('9a8a7b'), (N, N, 3)), np.clip(tone * .7 + tone2 * .4, 0, 1))
    col = mix(np.broadcast_to(srgb('553c2f'), (N, N, 3)), base, fold(ridge, .1, .7))
    finish(out, 'spruce', h, lichen(col, 81, .22, ('8b9682', 'a5ab98')), .93 - .06 * ridge, 1., .011)


def cypress(out):
    """Long strips of fibre that wander up the stem."""
    h, c, g = furrowed(65, 34, 2, 1.3, ('7d6856', 'a58f79'), '5b4739', .55, .05, (.02, .50))
    finish(out, 'cypress', h, c, g, 1., .010)


def fig(out):
    """Smooth grey skin of the wet forest, with faint rings, warts and patches of lichen."""
    y = ys * 11 + cloud(66, 4, 9, 4) * .9
    ring = fold(np.abs((y % 1.) - .5), .38, .50) * fold(cloud(64, 3, 11, 3), -.35, .35)
    skin = cloud(67, 7, 18, 6, .62); warts = fold(cloud(68, 70, 70, 3), .40, .75); grit = cloud(63, 110, 110, 3, .7)
    h = .6 + .18 * skin - ring * .07 + warts * .10 + grit * .05
    col = mix(np.broadcast_to(srgb('847d70'), (N, N, 3)), np.broadcast_to(srgb('aea798'), (N, N, 3)), fold(skin + grit * .3, -.6, .6))
    col = mix(col, np.broadcast_to(srgb('6d6459'), (N, N, 3)), ring * .32 + warts * .30)
    finish(out, 'fig', h, lichen(col, 83, .42, ('8e9a78', 'b9bba6'), 7), .86 + .06 * skin, 1., .010)


def palm(out):
    """Stubs of old fronds in rings, fibre between them."""
    rows, per = 9, 7
    yy = ys * rows + cloud(69, 7, 9, 3) * .10; j = np.floor(yy); x = xs * per + (j % 2) * .5
    u, v = (x - np.floor(x)) * 2 - 1, yy - j
    body = np.clip(1 - np.abs(u) ** 2.6 * (.55 + .8 * v), 0, 1); hump = fold(body, .05, .55) * fold(v, .0, .22) * (1 - fold(v, .88, 1.))
    fibre = cloud(71, 160, 14, 5, .65)
    h = .15 + .66 * hump * (.45 + .55 * v) + .13 * fibre
    cutface = fold(v, .62, .74) * hump
    col = mix(np.broadcast_to(srgb('4b3a2c'), (N, N, 3)), np.broadcast_to(srgb('87705a'), (N, N, 3)), np.clip(.35 + hump * .35 + fibre * .6, 0, 1))
    col = mix(col, np.broadcast_to(srgb('a08a70'), (N, N, 3)), cutface * .55)
    finish(out, 'palm', h, col, .93 - .05 * hump, 1., .034)


MADE = [oak, lime, maple, willow, olive, birch, pine, spruce, cypress, fig, palm]
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for f in MADE:
        if len(sys.argv) < 3 or f.__name__ in sys.argv[2:]: f(out)
