"""Draws the frames, plates and controls of the interface into assets/ui/kit.

python3 tools/interface/make_kit.py            everything
python3 tools/interface/make_kit.py window map single pieces
All sizes are interface units at 1920x1080; the pictures hold more pixels than that.
"""
import json
import math
import os
import sys
import numpy as np
import cv2
sys.path.insert(0, os.path.dirname(__file__))
from gilt import *

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "kit")
PIECES = {}


def piece(f):
    PIECES[f.__name__] = f
    return f


def store(name, rgba, quality=90):
    os.makedirs(OUT, exist_ok=True)
    save(os.path.join(OUT, name + ".webp"), rgba, quality)
    print(name, rgba.shape[1], "x", rgba.shape[0])


def spline(points, step=1.2, closed=False):
    """Smooth line through points (centripetal Catmull-Rom)."""
    p = [np.array(q, float) for q in points]
    p = [p[-1]] + p + [p[0], p[1]] if closed else [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        n = max(2, int(np.hypot(*(c - b)) / step))
        for k in range(n):
            t = k / n
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-2])
    return np.array(out)


def leaf_fan(r, x, y, angle, size, w, n=3, spread=52, lift=0., bend=.12):
    """Three or five leaves out of one point, the middle one longest."""
    order = sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2))
    for i in order:
        o = i - (n - 1) / 2
        a = angle + math.radians(spread * o)
        l = size * (1 - .24 * abs(o))
        r.blade((x, y), (x + l * math.cos(a), y + l * math.sin(a)), w * (1 - .10 * abs(o)), -bend * np.sign(o), lift + .6 * (n / 2 - abs(o)))


def acanthus(r, stem, size, w, blades=9, lift=0., spread=50, stem_w=1.1, curl=.34, taper=.45, sides=(1, 1), grow=.35, mirror=False):
    """Full carved foliage: long flame-shaped leaves that roll away from a curved stem and
    lie over each other from its foot to its tip."""
    stem = np.asarray(stem, float); n = len(stem)
    r.wire(stem, stem_w, stem_w * .4, lift, 1.1)
    for i in range(blades):
        t = .02 + .90 * i / blades
        j = min(n - 2, int(t * (n - 1))); p = stem[j]; g = stem[j + 1] - stem[j]
        a0 = math.atan2(g[1], g[0]); s = 1 if i % 2 else -1
        if not sides[0 if s < 0 else 1]:
            s = -s
        if mirror:
            s = -s
        swell = (1 - grow) + grow * math.sin(math.pi * min(1, .25 + t * .75))
        l = size * swell * (1 - (1 - taper) * t ** 1.4)
        a = a0 + s * math.radians(spread * (1 - .45 * t))
        r.blade(p, (p[0] + l * math.cos(a), p[1] + l * math.sin(a)), w * swell * (1 - .40 * t), s * curl, lift + .22 * i, 1.05, 1.2)
    g = stem[-1] - stem[-5]; g /= max(1e-6, np.hypot(*g))
    r.blade(stem[-4], stem[-1] + g * size * taper * .9, w * .62, curl * .3, lift + .22 * blades + .3, 1.05, 1.2)


def compass(r, cx, cy, R, lift=0., w=3.4):
    for i in range(8):
        long_ = i % 2 == 0
        if not long_:
            r.ray(cx, cy, math.pi * i / 4, R * .62, w * .72, 1.0, lift)
    for i in range(0, 8, 2):
        r.ray(cx, cy, math.pi * i / 4, R, w, 1.15, lift + .4)
    r.disc(cx, cy, w * .95, w * .8, lift + 1.2)


def ticks(r, cx, cy, rad, n, l0, l1, w=.42, lift=0., every=4):
    """Engraved scale of an astrolabe."""
    for i in range(n):
        a = math.tau * i / n; l = l1 if i % every == 0 else l0
        c, s = math.cos(a), math.sin(a)
        r.wire(np.array([[cx + c * rad, cy + s * rad], [cx + c * (rad - l), cy + s * (rad - l)]]), w, w, lift, .9)


# ------------------------------------------------------------------ the map corner
MAP_RINGS = [(67.3, 70.3, 33.5, 7.2), (144.3, 53.8, 22.6, 5.0), (204.6, 64.6, 22.6, 5.0), (259.6, 97.6, 22.6, 5.0), (293.4, 152.5, 22.6, 5.0), (298.4, 214.5, 22.6, 5.0), (298.4, 276.5, 22.6, 5.0)]
MAP_DISC = (146., 207., 122.)


def corner_outline():
    top = spline([(1.5, 0), (9, 7), (19, 12.2), (35, 16), (49, 17.4), (77, 18), (105, 18.6), (137, 20.8), (171, 25), (196, 30.4), (217, 37.4), (237, 46.6), (253, 56), (271, 69), (287, 83.5), (299, 97.5), (307, 109.5), (315, 124), (321, 137.5), (326, 151), (330, 167), (332.6, 184), (333.4, 200), (333.6, 225)])
    low = spline([(98, 340), (85, 340.2), (71, 341), (57.5, 343.4), (48.8, 346.2), (39.3, 350.6), (28.7, 357.2), (16, 364.8), (8.8, 370), (2.4, 376)])
    left = spline([(3.6, 357), (3.2, 351.5), (5.4, 345), (6, 338)])
    up = spline([(6, 68), (5.2, 61), (7.6, 55.5), (9.0, 50), (8.4, 44), (6.2, 39.4), (2.2, 34.8), (.8, 30), (.4, 14)])
    return np.concatenate([top, [[333.6, 330]], [[324, 340]], low, left, up])


@piece
def map():
    r = Relief(346, 378, 2.4)
    shape = r.polygon(corner_outline())
    r.enamel(shape, 11, (.45, .45), (30, 64, 98), (8, 19, 33), 1.15, .8)
    cx, cy, R = MAP_DISC
    # Seat of the map: darker water in the middle of the ring.
    r.lay((6, 14, 25), r.disc_mask(cx, cy, R - 4))
    # Foliage of the corners, laid under the rings and the outer moulding.
    acanthus(r, bezier((12, 343), (34, 330), (52, 322), (86, 331)), 40, 8.2, 6, 1.)
    acanthus(r, bezier((13, 338), (17, 312), (23, 296), (25, 262)), 38, 8.0, 6, 1.)
    acanthus(r, bezier((326, 334), (296, 326), (262, 318), (204, 332)), 44, 8.8, 8, 1.)
    acanthus(r, bezier((16, 190), (17, 160), (24, 140), (20, 108)), 34, 7.0, 6, 1.)
    acanthus(r, bezier((12, 20), (24, 28), (30, 40), (18, 58)), 25, 5.6, 5, 1.)
    r.clip(shape)
    r.rim(shape, 8.6, frame, 6.5)
    leaf_fan(r, 106, 40, -math.pi / 2, 15, 3.6, 3, 58, 1.)
    leaf_fan(r, 234, 82, -.95, 14, 3.4, 3, 56, 1.)
    leaf_fan(r, 281, 126, -.52, 13, 3.2, 3, 56, 1.)
    leaf_fan(r, 303, 183.5, 0, 13, 3.2, 3, 56, 1.)
    leaf_fan(r, 304, 245.5, 0, 13, 3.2, 3, 56, 1.)
    # Rods from ring to ring.
    for a, b in zip(MAP_RINGS[:-1], MAP_RINGS[1:]):
        v = np.array([b[0] - a[0], b[1] - a[1]]); l = np.hypot(*v); v /= l; n = np.array([-v[1], v[0]])
        p = np.array(a[:2]) + v * (a[2]); q = np.array(b[:2]) - v * (b[2])
        for s in (-4.2, 4.2):
            r.wire(np.array([p + n * s, q + n * s]), 1.25, 1.25, 1.2, 1.2)
    r.ring(cx, cy, R + 7.6, 2.6, cable, 1.2)
    r.ring(cx, cy, R, 12.6, frame, 2.6, .9)
    for x, y, rad, w in MAP_RINGS:
        inner = r.disc_mask(x, y, rad)
        r.lay((9, 22, 38), inner)
        r.ring(x, y, rad, w, hoop, 4.2, 1.1)
        r.ring(x, y, rad + w * .5 + .9, 1.5, cable, 3.6)
    r.star(333.4, 335.4, 17, 9, .60, 5.5)
    r.jewel(333.4, 335.4, 3.6, 1.2, .5, 12)
    r.star(10.5, 58.5, 15, 8, .60, 5.5)
    r.star(9, 350, 15, 8, .60, 5.5)
    r.jewel(9, 350, 3.2, 1.2, .5, 11)
    store("map_corner", r.finish())
    # What lies on top of the map itself: its ring with the scale, and the compass at its foot.
    r = Relief(346, 378, 2.4)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    d = np.hypot(gx - cx, gy - cy)
    r.lay((3, 8, 15), np.clip((d - R + 17) / 14., 0, 1) ** 1.4 * .62 * (d < R))
    r.ring(cx, cy, R, 12.6, frame, 2.6, .9)
    ticks(r, cx, cy, R - 6.0, 96, 2.6, 5.0, .38, .5, 8)
    for a in (-math.pi / 2, 0, math.pi):
        r.star(cx + math.cos(a) * R, cy + math.sin(a) * R, 11, 5, .6, 7)
        r.jewel(cx + math.cos(a) * R, cy + math.sin(a) * R, 3.4, 1.2, .5, 9.5)
    x, y = 146, 330
    r.disc(x, y, 27, .4, 6.5, 8)
    r.ring(x, y, 24.6, 6.4, frame, 8.5)
    r.enamel(r.disc_mask(x, y, 24), 17, (.42, .3), (34, 74, 114), (7, 18, 32), .6, .8)
    r.m *= 1 - r.disc_mask(x, y, 21.8)
    over = Relief(346, 378, 2.4)
    compass(over, x, y, 21, 1.0, 3.6)
    for a in range(4):
        r.star(x + 25.5 * math.cos(a * math.pi / 2), y + 25.5 * math.sin(a * math.pi / 2), 8, 4, .6, 11)
    store("map_ring", merge(r.finish(), over.finish(outline=.9)))


def merge(low, top):
    a = top[..., 3:].astype(np.float32) / 255; b = low[..., 3:].astype(np.float32) / 255
    o = a + b * (1 - a)
    c = (top[..., :3] * a + low[..., :3] * b * (1 - a)) / np.maximum(o, 1e-3)
    return np.dstack([c, o * 255]).clip(0, 255).astype(np.uint8)


PAPER = [(0., (58, 32, 12)), (.18, (112, 72, 34)), (.38, (164, 118, 66)), (.58, (204, 162, 102)), (.76, (228, 194, 136)), (.90, (243, 218, 168)), (1., (252, 236, 200))]


def parchment(r, mask, value, seed=3, over=True):
    """Old paper: value 0..1 is how much light it gets; the edges are browned."""
    k = r.k
    solid = (mask > .5).astype(np.uint8)
    d = cv2.distanceTransform(solid, cv2.DIST_L2, 5).astype(np.float32) / k
    cloud = .5 * noise(r.H, r.W, 18 * k, seed) + .3 * noise(r.H, r.W, 6 * k, seed + 1) + .2 * noise(r.H, r.W, 1.6 * k, seed + 2) - .5
    fibre = blur(np.random.default_rng(seed + 4).normal(0, 1, (r.H, r.W)).astype(np.float32), 1.) * 1.6
    fibre = cv2.blur(fibre, (int(5 * k) | 1, 1))
    v = value + cloud * .20 + fibre * .05
    v = v * (1 - .50 * np.exp(-d / 1.1)) * (1 - .16 * np.exp(-d / 5.5))
    line = np.clip(1.1 - d / .55, 0, 1)
    c = ramp(np.clip(v, 0, 1), PAPER) * (1 - .72 * line[..., None])
    r.lay(c, mask, over)


def ribbon(r, x, y, w, h, sag=3., tail=20., drop=9., seed=3):
    """A parchment band with rolled ends; x, y, w, h is the flat middle."""
    n = 60
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    arch = lambda q: y - sag * 4 * (q - .5) ** 2 * -1 - sag
    top = [(x + w * i / n, y + sag * (2 * i / n - 1) ** 2) for i in range(n + 1)]
    low = [(x + w * i / n, y + h + sag * (2 * i / n - 1) ** 2) for i in range(n, -1, -1)]
    # Tails run behind the band and end in a swallow cut.
    for side in (-1, 1):
        ex = x if side < 0 else x + w
        ty = y + sag + drop
        tailp = [(ex - side * tail * .62, ty), (ex + side * tail * .55, ty - 1.5), (ex + side * tail, ty - 3.5), (ex + side * tail * .74, ty + h * .5 - 1.5), (ex + side * tail, ty + h + 1.5), (ex + side * tail * .5, ty + h), (ex - side * tail * .62, ty + h + .5)]
        m = r.polygon(tailp)
        shade = np.clip(.62 - .34 * np.clip(1 - (gx - (ex - side * tail * .62)) * side / (tail * 1.1), 0, 1), 0, 1)
        parchment(r, m, shade, seed + 7)
        # The fold between tail and band.
        m = r.polygon([(ex, y + h + sag), (ex - side * tail * .62, y + h + sag * .7), (ex - side * tail * .62, ty + h + .5)])
        parchment(r, m, np.full_like(gx, .16), seed + 9)
    m = r.polygon(top + low)
    q = (gx - x) / w
    roll = np.exp(-(np.minimum(q, 1 - q) * w) / 9.)
    lift = (gy - y) / h
    v = .86 + .05 * np.sin(q * 9.) - .30 * roll + .10 * np.exp(-((np.minimum(q, 1 - q) * w - 10) / 5.) ** 2) - .10 * np.clip(lift, 0, 1)
    parchment(r, m, v, seed)


def cloth(r, mask, x0, x1, y0, y1, seed=5, top=(40, 84, 158), low=(5, 14, 40), folds=7):
    """Blue velvet hanging in folds."""
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    q = (gx - x0) / (x1 - x0); t = np.clip((gy - y0) / (y1 - y0), 0, 1)
    pull = (q - .5) * (1 + .10 * np.sin(t * 5 + 1))
    f = np.sin(pull * folds * math.tau * .5 + .9 * np.sin(t * 2.6 + 4 * q) + .4) * .5 + .5
    f = .65 * f ** 1.5 + .35 * (np.sin(pull * folds * 2.3 * math.pi + t * 1.7) * .5 + .5) ** 2
    nap = blur(np.random.default_rng(seed).normal(0, 1, (r.H, r.W)).astype(np.float32), 1.) * 1.7
    v = np.clip(.10 + .78 * f * (1 - .45 * t) + nap * .018 + .12 * (noise(r.H, r.W, 16 * r.k, seed) - .5), 0, 1)
    v = v * np.clip(.35 + (gy - y0) / 26., 0, 1)
    c = np.array(low, np.float32) * (1 - v[..., None]) + np.array(top, np.float32) * v[..., None]
    r.lay(c, mask)


# ------------------------------------------------------------------ the research pennant
QUEUE = [(25.2, 199.8), (64.8, 228.9), (114.8, 236.5), (164.8, 228.9), (204.6, 200.0)]


@piece
def research():
    r = Relief(230, 358, 2.6)
    half = [(34, 176), (34, 296), (35, 312), (43, 297), (51, 289.5), (60, 292), (67, 302), (78, 305), (88, 314), (86.5, 326), (97, 327), (104, 330), (110, 340), (115, 355)]
    main = r.polygon(half + [(230 - x, y) for x, y in half[::-1]])
    for s in (0, 1):
        side = [(17, 190), (35, 190), (35, 268), (30, 271), (21, 282), (21, 270), (17, 262)]
        m = r.polygon([(x if s == 0 else 230 - x, y) for x, y in side])
        cloth(r, m, 17 if s == 0 else 195, 35 if s == 0 else 213, 190, 282, 9 + s, folds=2)
        r.rim(m, 2.6, thin, 0)
        cx = 26 if s == 0 else 204
        leaf_fan(r, cx, 262, -math.pi / 2, 9, 2.4, 3, 50, .6)
    cloth(r, main, 34, 196, 172, 355)
    r.rim(main, 5.2, frame, .8)
    # The gilt emblem at the foot of the pennant.
    leaf_fan(r, 115, 330, -math.pi / 2, 36, 8.6, 5, 38, 2.2, .20)
    r.blade((115, 326), (115, 350), 5.2, 0, 3.0)
    r.disc(115, 328, 3.4, 2.6, 4.5)
    for x in (52, 178):
        leaf_fan(r, x, 284, -math.pi / 2, 13, 3.0, 3, 48, 1.2)
    # Arms that carry the five waiting discoveries.
    hub = (113., 178.)
    for i, (x, y) in enumerate(QUEUE):
        sx = [58, 82, 114, 146, 170][i]
        a = np.array([sx, 172.]); b = np.array([x, y]); v = b - a; l = np.hypot(*v); v /= l
        r.wire(np.array([a, b - v * 22]), 2.4, 2.0, 1.5, 1.2)
        r.disc(*(b - v * 25), 3.4, 2.8, 2.2)
        r.disc(*(a + v * 9), 3.0, 2.6, 2.2)
    for x, y in QUEUE:
        inner = r.disc_mask(x, y, 22)
        r.m *= 1 - inner; r.z *= 1 - inner
        r.enamel(inner, 31, (.42, .30), (34, 72, 112), (8, 18, 34), .7, .8)
        r.ring(x, y, 21.6, 5.4, hoop, 3.4, 1.1)
        r.ring(x, y, 25.0, 1.4, cable, 2.8)
    # The great ring with its picture.
    r.enamel(r.disc_mask(113, 96, 84), 41, (.45, .35), (32, 68, 104), (7, 17, 30), 1., .8)
    r.ring(113, 96, 83.4, 11.2, frame, 4.4, .95)
    r.ring(113, 96, 90.4, 1.8, cable, 3.6)
    ticks(r, 113, 96, 77.6, 72, 1.8, 3.4, .32, 1.2, 6)
    leaf_fan(r, 113, 12, -math.pi / 2, 14, 4.2, 3, 60, 8.5)
    r.jewel(113, 12.5, 3.6, 1.25, .5, 11)
    for a in (0, math.pi):
        r.star(113 + 83.4 * math.cos(a), 96, 9.5, 4.4, .6, 8.5)
    ribbon(r, 35, 131, 156, 43, -4.5, 13, 8)
    store("research_pennant", r.finish())


# ------------------------------------------------------------------ frames that stretch
def corner_sprays(r, w, h, size, thick, inset, blades=5, lift=1., two=True):
    """Leaves in all four corners, mirrored from one."""
    for fx in (0, 1):
        for fy in (0, 1):
            X = lambda q: q if fx == 0 else w - q
            Y = lambda q: q if fy == 0 else h - q
            flip = (fx + fy) % 2
            a = bezier((X(inset), Y(inset)), (X(inset + size * .55), Y(inset + size * .10)), (X(inset + size * .95), Y(inset + size * .34)), (X(inset + size * 1.75), Y(inset + size * .10)))
            b = bezier((X(inset), Y(inset)), (X(inset + size * .10), Y(inset + size * .55)), (X(inset + size * .34), Y(inset + size * .95)), (X(inset + size * .10), Y(inset + size * 1.75)))
            acanthus(r, a, size, thick, blades, lift, 46, .9, .34, mirror=bool(flip))
            if two:
                acanthus(r, b, size, thick, blades, lift, 46, .9, .34, mirror=not flip)


@piece
def window():
    """Great frame for windows: corner 118, edge 20."""
    w = h = 300
    r = Relief(w, h, 2.)
    outer = r.round_box(5, 5, w - 10, h - 10, 5)
    inner = r.round_box(16, 16, w - 32, h - 32, 3)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    edge = np.minimum.reduce([gx - 14, gy - 14, w - 14 - gx, h - 14 - gy])
    r.lay((5, 12, 22), outer * np.clip(.92 - edge / 20., 0, .92))
    corner_sprays(r, w, h, 32, 6.8, 17, 6, .6)
    r.clip(outer)
    r.rim(outer, 11, frame, 4.5)
    r.rim(inner, 1.5, cable, .6)
    for x in (10.5, w - 10.5):
        for y in (10.5, h - 10.5):
            r.star(x, y, 17, 8, .60, 8.5)
            r.jewel(x, y, 3.9, 1.0, .5, 15)
    store("window_frame", r.finish())


@piece
def panel():
    """Lighter frame for the dock, side panels and notices: corner 56, edge 12."""
    w = h = 180
    r = Relief(w, h, 2.4)
    outer = r.round_box(3, 3, w - 6, h - 6, 6)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    edge = np.minimum.reduce([gx - 8, gy - 8, w - 8 - gx, h - 8 - gy])
    r.lay((5, 12, 22), outer * np.clip(.85 - edge / 14., 0, .85))
    corner_sprays(r, w, h, 16, 3.6, 9.5, 5, .4)
    r.clip(outer)
    r.rim(outer, 6.4, frame, 2.4)
    for x in (6.2, w - 6.2):
        for y in (6.2, h - 6.2):
            r.star(x, y, 9.5, 4.6, .60, 4.6)
    store("panel_frame", r.finish())


def card_frame(name, tone=GOLD, width=3.4, glow=None, dim=1.):
    w = h = 96
    r = Relief(w, h, 3.)
    outer = r.round_box(2.5, 2.5, w - 5, h - 5, 5)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    if glow:
        d = np.maximum(np.maximum(2.5 - gx, gx - w + 2.5), np.maximum(2.5 - gy, gy - h + 2.5))
        edge = np.minimum.reduce([gx - 4, gy - 4, w - 4 - gx, h - 4 - gy])
        r.lay(glow, outer * np.clip(.55 - edge / 16., 0, .55))
    else:
        edge = np.minimum.reduce([gx - 4, gy - 4, w - 4 - gx, h - 4 - gy])
        r.lay((5, 12, 22), outer * np.clip(.62 - edge / 9., 0, .62))
    r.rim(outer, width, thin, .8)
    for x in (4., w - 4.):
        for y in (4., h - 4.):
            r.star(x, y, 5.4, 2.6, .62, 2.2)
    im = r.finish()
    if dim < 1.:
        c = im[..., :3].astype(np.float32); g = c.mean(-1, keepdims=True)
        im[..., :3] = ((c * .55 + g * .45) * dim).clip(0, 255)
    store(name, im)


@piece
def deed():
    """Card of a building: window for its painting above, parchment for name and price below."""
    w, h = 150, 225
    for name, lit in (("deed", 0), ("deed_lit", 1)):
        r = Relief(w, h, 3.)
        outer = r.round_box(3, 3, w - 6, h - 6, 7)
        gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
        edge = np.minimum.reduce([gx - 7, gy - 7, w - 7 - gx])
        r.lay((255, 190, 84) if lit else (5, 11, 20), outer * np.clip(.80 - edge / 9., 0, .80) * (gy < 160))
        lip = spline([(5, 156), (20, 151), (45, 150), (75, 147.5), (105, 150), (130, 151), (145, 156)])
        paper = r.polygon(np.concatenate([lip, [[145, 220]], [[5, 220]]]))
        # Shadow of the sheet on the painting.
        r.lay((4, 8, 14), np.clip(1 - np.abs(gy - 147) / 7., 0, 1) * .55 * outer * (gy < 152))
        v = np.clip(.88 - .10 * np.clip((gy - 150) / 70., 0, 1), 0, 1).astype(np.float32)
        parchment(r, paper * outer, v, 23, False)
        r.wire(lip, 1.5, 1.5, 1.2, 1.1)
        r.rim(outer, 6.0, frame, 1.6)
        for x in (6, w - 6):
            for y in (6, h - 6):
                r.star(x, y, 9, 4.4, .60, 4.4)
            r.star(x, 156, 6.5, 3.2, .60, 4.0)
        leaf_fan(r, 75, 6.5, math.pi / 2, 10, 3.0, 3, 62, 4.)
        for y in (5.6, h - 5.6):
            r.star(75, y, 10, 5, .60, 4.6); r.jewel(75, y, 3.4, 1.1, .5, 8.5)
        store(name, r.finish())


@piece
def cards():
    card_frame("card_frame", dim=.80)
    card_frame("card_frame_lit", glow=(212, 150, 52))
    card_frame("card_frame_warn", glow=(196, 62, 30))


# ------------------------------------------------------------------ plates of buttons
PLATE = {
    "button": ((44, 82, 112), (13, 30, 48), 1., 1.),
    "button_hover": ((74, 124, 160), (22, 50, 76), 1.18, 1.),
    "button_pressed": ((14, 30, 46), (34, 66, 92), .92, 1.),
    "button_off": ((32, 42, 50), (18, 26, 33), .42, .25),
    "button_gold": ((250, 208, 116), (178, 112, 30), 1.1, 1.),
    "button_gold_hover": ((255, 230, 158), (206, 138, 46), 1.25, 1.),
    "button_red": ((156, 58, 42), (74, 20, 18), 1., 1.),
    "button_red_hover": ((196, 82, 58), (100, 30, 26), 1.2, 1.),
    "tab_on": ((236, 186, 92), (146, 88, 22), 1.2, 1.),
}


def plate(name, top, low, light, colour):
    w, h = 132, 44
    r = Relief(w, h, 3.)
    body = r.round_box(2, 2, w - 4, h - 4, 7)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    t = np.clip((gy - 3) / (h - 6), 0, 1)
    gold = name.startswith("button_gold") or name == "tab_on"
    v = 1 - t ** (.8 if not gold else 1.)
    gloss = .16 * np.clip(1 - (gy - 4) / (h * .42), 0, 1) ** .7 * (gy < h * .46)
    grain = (noise(r.H, r.W, 5 * r.k, 13) - .5) * .06
    q = np.clip(v + grain, 0, 1)[..., None]
    c = np.array(low, np.float32) * (1 - q) + np.array(top, np.float32) * q
    c = c + (255 - c) * gloss[..., None] * (.9 if not gold else 1.2)
    # Light caught on the lower inner edge.
    c = c + np.array([70, 90, 110], np.float32) * (np.exp(-((h - 6.5 - gy) / 1.4) ** 2) * .35)[..., None]
    r.lay(c.clip(0, 255), body)
    r.rim(body, 3.0, thin, .6, 1.)
    im = r.finish(outline=.9, shadow=.45)
    if colour < 1. or light != 1.:
        rgb = im[..., :3].astype(np.float32); m = r_mask(r)
        g = rgb.mean(-1, keepdims=True)
        frame_ = (rgb * colour + g * (1 - colour)) * light
        im[..., :3] = (rgb * (1 - m) + frame_ * m).clip(0, 255)
    store(name, im)


def r_mask(r):
    return cv2.resize(r.m, (int(round(r.W / SS)), int(round(r.H / SS))), interpolation=cv2.INTER_AREA)[..., None]


@piece
def buttons():
    for name, spec in PLATE.items():
        plate(name, *spec)
    r = Relief(14, 14, 4.)
    r.star(7, 7, 5.4, 2.6, .60, 1.)
    store("stud", r.finish())
    # Soft shadow under windows and panels.
    n = 96
    gx, gy = np.meshgrid(np.arange(n * 2) + .5, np.arange(n * 2) + .5)
    q = np.maximum(np.abs(gx - n) - n + 52, 0); v = np.maximum(np.abs(gy - n) - n + 52, 0)
    a = np.clip(1 - np.hypot(q, v) / 50., 0, 1)
    a = a * a * (3 - 2 * a)
    store("shadow", np.dstack([np.zeros((n * 2, n * 2, 3)), a * 255]).astype(np.uint8))


# ------------------------------------------------------------------ round buttons and rings
def dome(r, x, y, rad, seed=21, top=(46, 90, 132), low=(7, 18, 34)):
    r.enamel(r.disc_mask(x, y, rad), seed, (.40, .24), top, low, .6, .82)


def medal(size=64, top=(46, 90, 132), low=(7, 18, 34), points=True):
    r = Relief(size, size, 3.)
    c = size / 2; rad = c - 5.2
    dome(r, c, c, rad, 21, top, low)
    r.ring(c, c, rad, 5.6, hoop, 1.4, 1.1)
    r.ring(c, c, rad + 3.4, 1.3, cable, 1.0)
    if points:
        for i in range(4):
            r.star(c + math.cos(i * math.pi / 2) * rad, c + math.sin(i * math.pi / 2) * rad, 6.4, 3.2, .60, 3.6)
    return r


def glyph_mask(r, shape):
    m = np.zeros((r.H, r.W), np.float32)
    for part in shape:
        kind = part[0]
        if kind == "poly":
            m = np.maximum(m, r.polygon(part[1]))
        elif kind == "hole":
            m = m * (1 - r.polygon(part[1]))
        elif kind == "disc":
            m = np.maximum(m, r.disc_mask(*part[1:]))
        elif kind == "dot":
            m = m * (1 - r.disc_mask(*part[1:]))
        elif kind == "bar":
            (ax, ay), (bx, by), w = part[1:]
            gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
            dx, dy = bx - ax, by - ay
            t = np.clip(((gx - ax) * dx + (gy - ay) * dy) / (dx * dx + dy * dy), 0, 1)
            m = np.maximum(m, np.clip((w - np.hypot(gx - ax - t * dx, gy - ay - t * dy)) * r.k + .5, 0, 1))
    return m


def emboss(r, mask, bevel=2.2, height=2.6, lift=2.):
    d = cv2.distanceTransform((mask > .5).astype(np.uint8), cv2.DIST_L2, cv2.DIST_MASK_PRECISE).astype(np.float32) / r.k
    d = blur(d, 1.2)
    q = np.clip(d / bevel, 0, 1)
    r.put((slice(0, r.H), slice(0, r.W)), lift + height * (1 - (1 - q) ** 2) + .06 * d, mask)


GLYPHS = {
    "close": [("bar", (23, 23), (41, 41), 2.7), ("bar", (41, 23), (23, 41), 2.7)],
    "back": [("bar", (37, 20), (25, 32), 2.8), ("bar", (25, 32), (37, 44), 2.8)],
    "next": [("bar", (27, 20), (39, 32), 2.8), ("bar", (39, 32), (27, 44), 2.8)],
    "up": [("bar", (20, 37), (32, 25), 2.8), ("bar", (32, 25), (44, 37), 2.8)],
    "down": [("bar", (20, 27), (32, 39), 2.8), ("bar", (32, 39), (44, 27), 2.8)],
    "plus": [("bar", (32, 20), (32, 44), 2.9), ("bar", (20, 32), (44, 32), 2.9)],
    "minus": [("bar", (20, 32), (44, 32), 2.9)],
    "check": [("bar", (20, 33), (28.5, 41.5), 2.9), ("bar", (28.5, 41.5), (45, 22), 2.9)],
    "book": [("poly", [(31, 22), (24, 19.5), (16, 21), (16, 41), (24, 39.5), (31, 43)]), ("poly", [(33, 22), (40, 19.5), (48, 21), (48, 41), (40, 39.5), (33, 43)]),
             ("hole", [(19, 25.5), (28, 26), (28, 27.6), (19, 27.1)]), ("hole", [(19, 30.5), (28, 31), (28, 32.6), (19, 32.1)]), ("hole", [(36, 26), (45, 25.5), (45, 27.1), (36, 27.6)]), ("hole", [(36, 31), (45, 30.5), (45, 32.1), (36, 32.6)])],
    "search": [("disc", 29, 29, 10.5), ("dot", 29, 29, 6.6), ("bar", (37, 37), (45, 45), 3.)],
    "menu": [("bar", (21, 23), (43, 23), 2.2), ("bar", (21, 32), (43, 32), 2.2), ("bar", (21, 41), (43, 41), 2.2)],
    "list": [("bar", (28, 23), (45, 23), 1.9), ("bar", (28, 32), (45, 32), 1.9), ("bar", (28, 41), (45, 41), 1.9), ("disc", 21, 23, 2.6), ("disc", 21, 32, 2.6), ("disc", 21, 41, 2.6)],
    "eye": [("poly", [(14, 32), (20, 25), (27, 21.6), (32, 21), (37, 21.6), (44, 25), (50, 32), (44, 39), (37, 42.4), (32, 43), (27, 42.4), (20, 39)]), ("hole", [(19.5, 32), (24, 27.6), (29, 25.4), (32, 25), (35, 25.4), (40, 27.6), (44.5, 32), (40, 36.4), (35, 38.6), (32, 39), (29, 38.6), (24, 36.4)]), ("disc", 32, 32, 5.2)],
    "walk": [("poly", [(24, 18), (29, 17), (31.5, 21), (31, 27), (28, 30), (23.6, 29), (22, 24)]), ("disc", 26.4, 34, 3.2), ("poly", [(35, 28), (40, 27), (42.5, 31), (42, 37), (39, 40), (34.6, 39), (33, 34)]), ("disc", 37.4, 44, 3.2)],
    "sword": [("bar", (21, 43), (42, 20), 1.9), ("bar", (20.5, 36), (28, 43.5), 1.9), ("disc", 19.5, 44.5, 2.8)],
    "home": [("poly", [(32, 17), (48, 31), (44, 31), (44, 45), (20, 45), (20, 31), (16, 31)]), ("hole", [(28.6, 45), (28.6, 35), (35.4, 35), (35.4, 45)])],
    "book_closed": [("poly", [(21, 18), (43, 18), (43, 46), (21, 46)]), ("hole", [(25, 24), (39, 24), (39, 26), (25, 26)]), ("hole", [(25, 29), (39, 29), (39, 31), (25, 31)])],
    "target": [("disc", 32, 32, 12.4), ("dot", 32, 32, 9.6), ("disc", 32, 32, 3.), ("bar", (32, 15), (32, 23), 1.6), ("bar", (32, 41), (32, 49), 1.6), ("bar", (15, 32), (23, 32), 1.6), ("bar", (41, 32), (49, 32), 1.6)],
    "layers": [("poly", [(32, 36), (47, 42), (32, 48), (17, 42)]), ("hole", [(32, 33.5), (49, 40.3), (49, 38.6), (32, 32)]), ("poly", [(32, 26.5), (47, 32.5), (32, 38.5), (17, 32.5)]), ("poly", [(32, 16), (47, 22), (32, 28), (17, 22)])],
}


@piece
def medals():
    for name, tone, low in (("medal", (46, 90, 132), (7, 18, 34)), ("medal_hover", (86, 142, 190), (18, 44, 74)), ("medal_on", (238, 186, 90), (120, 70, 16)), ("medal_off", (40, 50, 58), (16, 22, 28))):
        im = medal(64, tone, low).finish()
        if name == "medal_off":
            c = im[..., :3].astype(np.float32); g = c.mean(-1, keepdims=True); im[..., :3] = ((c * .35 + g * .65) * .62).clip(0, 255)
        store(name, im)
    for name, shape in GLYPHS.items():
        r = medal(64)
        emboss(r, glyph_mask(r, shape))
        store("round_" + name, r.finish())
    r = medal(64, (150, 58, 42), (60, 14, 14))
    emboss(r, glyph_mask(r, GLYPHS["close"]))
    store("round_close_hover", r.finish())


@piece
def rings():
    """Large rings for portraits and for the six cards of the dock."""
    for name, w, lit in (("ring", 9.6, 0), ("ring_lit", 9.6, 1)):
        size = 150; c = size / 2; rad = 62
        r = Relief(size, size, 2.6)
        if lit:
            gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
            d = np.hypot(gx - c, gy - c)
            r.lay((255, 196, 92), np.clip(1 - np.abs(d - rad) / 13., 0, 1) ** 1.6 * .75)
        gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
        d = np.hypot(gx - c, gy - c)
        r.lay((4, 9, 17), np.clip((d - rad + 13) / 11., 0, 1) * .75 * (d < rad))
        r.ring(c, c, rad, w, frame, 1.6, .95)
        r.ring(c, c, rad + 6., 1.7, cable, 1.2)
        for i in range(4):
            a = i * math.pi / 2
            r.star(c + math.cos(a) * rad, c + math.sin(a) * rad, 9.4, 4.6, .60, 5.6)
        leaf_fan(r, c, c - rad + 1, -math.pi / 2, 9.5, 3.4, 3, 64, 6.2)
        r.jewel(c, c - rad, 3.3, 1.2, .5, 9.5)
        store(name, r.finish())


# ------------------------------------------------------------------ bars, ribbons, small controls
@piece
def titles():
    """Parchment band for the names of windows: ends 64, middle stretches."""
    r = Relief(260, 62, 2.6)
    ribbon(r, 30, 9, 200, 36, -3.2, 26, 9)
    store("title_ribbon", r.finish())
    r = Relief(120, 30, 3.)
    ribbon(r, 11, 3, 98, 20, -1.2, 10, 4)
    store("small_ribbon", r.finish())


@piece
def dividers():
    r = Relief(300, 16, 2.6)
    r.wire(np.array([[150, 8], [3, 8]], float), 1.5, .25, .4, 1.2)
    r.wire(np.array([[150, 8], [297, 8]], float), 1.5, .25, .4, 1.2)
    for s in (-1, 1):
        r.blade((150 + s * 6, 8), (150 + s * 30, 8), 3.2, .10 * s, .8)
        r.disc(150 + s * 36, 8, 1.9, 1.6, .8)
    r.star(150, 8, 8, 4, .62, 2.)
    r.jewel(150, 8, 3.1, 1.1, .5, 4.5)
    store("divider", r.finish())


@piece
def controls():
    # Check box, radio button and switch.
    for on in (0, 1):
        r = Relief(26, 26, 4.)
        b = r.round_box(2.5, 2.5, 21, 21, 4)
        r.enamel(b, 3, (.4, .3), (40, 78, 112) if on else (24, 44, 62), (8, 18, 30), .5, .9)
        r.rim(b, 2.7, thin, .5)
        if on:
            emboss(r, glyph_mask(r, [("bar", (7.6, 13.2), (11.6, 17.4), 1.7), ("bar", (11.6, 17.4), (18.6, 8.6), 1.7)]), 1.4, 1.6, 1.)
        store("check_on" if on else "check_off", r.finish(outline=.9))
        r = Relief(26, 26, 4.)
        r.enamel(r.disc_mask(13, 13, 10), 3, (.4, .3), (30, 56, 80), (8, 18, 30), .5, .9)
        r.ring(13, 13, 9.4, 2.8, hoop, .5)
        if on:
            r.disc(13, 13, 4.4, 3., 1.)
        store("radio_on" if on else "radio_off", r.finish(outline=.9))
        r = Relief(52, 28, 4.)
        b = r.round_box(2.5, 3.5, 47, 21, 10.5)
        r.enamel(b, 3, (.5, .2), (58, 122, 92) if on else (30, 46, 60), (14, 44, 34) if on else (9, 18, 28), .5, .9)
        r.rim(b, 2.5, thin, .5)
        x = 38 if on else 14
        r.ring(x, 14, 7.2, 4.2, hoop, 1.6); r.disc(x, 14, 6., 3.4, 2.2)
        store("switch_on" if on else "switch_off", r.finish(outline=.9))
    # Slider: groove and knob; scroll bar.
    r = Relief(60, 12, 4.)
    b = r.round_box(1.5, 2.5, 57, 7, 3.5)
    r.lay((9, 18, 28), b); r.rim(b, 1.5, thin, .3)
    store("groove", r.finish(outline=.9))
    r = Relief(60, 12, 4.)
    b = r.round_box(1.5, 2.5, 57, 7, 3.5)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    t = np.clip((gy - 2.5) / 7, 0, 1)[..., None]
    r.lay(np.array([255, 224, 140], np.float32) * (1 - t) + np.array([186, 116, 26], np.float32) * t, b); r.rim(b, 1.5, thin, .3)
    store("groove_full", r.finish(outline=.9))
    for name, up in (("knob", 0), ("knob_hover", 1)):
        r = Relief(30, 30, 4.)
        r.enamel(r.disc_mask(15, 15, 9), 3, (.4, .3), (110, 170, 214) if up else (52, 98, 140), (12, 30, 52), .4, .9)
        r.ring(15, 15, 9.4, 4.4, hoop, .8)
        r.jewel(15, 15, 3.4, 1., .4, 1.4)
        store(name, r.finish(outline=.9))
    for name, tone in (("grip", 1.), ("grip_hover", 1.25)):
        r = Relief(14, 60, 4.)
        b = r.round_box(2.5, 2, 9, 56, 4.5)
        r.lay((120, 76, 20), b); r.rim(b, 4.6, hoop, .6)
        for y in (26, 30, 34):
            r.wire(np.array([[5., y], [9., y]]), .55, .55, 3.0, 1.2)
        im = r.finish(outline=.9)
        im[..., :3] = (im[..., :3].astype(np.float32) * tone).clip(0, 255)
        store(name, im)
    # Progress: framed groove and three fillings.
    r = Relief(80, 16, 4.)
    b = r.round_box(1.5, 1.5, 77, 13, 5)
    r.lay((7, 14, 23), b); r.rim(b, 2.2, thin, .5)
    store("gauge", r.finish(outline=.9))
    for name, hi, lo in (("gauge_gold", (255, 222, 132), (190, 112, 22)), ("gauge_green", (176, 224, 150), (62, 126, 70)), ("gauge_red", (240, 132, 96), (146, 40, 28)), ("gauge_blue", (140, 198, 240), (36, 88, 150))):
        r = Relief(60, 10, 4.)
        b = r.round_box(0, 0, 60, 10, 2.6)
        gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
        t = np.clip(gy / 10, 0, 1)[..., None]
        c = np.array(hi, np.float32) * (1 - t) + np.array(lo, np.float32) * t
        c = c + (255 - c) * (np.exp(-((gy - 2.6) / 1.1) ** 2) * .45)[..., None]
        r.lay(c, b)
        store(name, r.finish())


@piece
def enamel():
    """Blue ground of windows: tiles without a seam, faintly brushed."""
    n = 512
    rng = np.random.default_rng(5)
    def tile(cell, seed):
        q = np.random.default_rng(seed).random((n // cell, n // cell)).astype(np.float32)
        q = np.tile(q, (3, 3)); q = cv2.resize(q, (n * 3, n * 3), interpolation=cv2.INTER_CUBIC)
        return q[n:2 * n, n:2 * n]
    v = .5 * tile(128, 1) + .3 * tile(64, 2) + .2 * tile(16, 3)
    fine = rng.normal(0, 1, (n, n)).astype(np.float32); fine = cv2.GaussianBlur(np.tile(fine, (3, 3)), (0, 0), 1.0)[n:2 * n, n:2 * n]
    thread = rng.normal(0, 1, (n, n)).astype(np.float32); thread = cv2.blur(np.tile(thread, (3, 3)), (1, 21))[n:2 * n, n:2 * n]
    v = np.clip(.5 + (v - .5) * .9 + fine * .05 + thread * .16, 0, 1)[..., None]
    c = np.array([11, 25, 40], np.float32) * (1 - v) + np.array([25, 49, 72], np.float32) * v
    store("enamel", np.dstack([c, np.full((n, n), 255, np.float32)]).clip(0, 255).astype(np.uint8))


# ------------------------------------------------------------------ the corner of the chosen unit, and the dock
PICK_RINGS = [(278.7, 70.3, 33.5, 7.2), (86.4, 97.6, 22.6, 5.0), (52.6, 152.5, 22.6, 5.0), (47.6, 214.5, 22.6, 5.0), (47.6, 276.5, 22.6, 5.0)]
PICK_DISC = (200., 207., 122.)


def over(points):
    """The same line in the opposite corner."""
    p = np.array(points, float)
    return np.stack([346. - p[:, 0], p[:, 1]], 1)


@piece
def pick():
    """The corner of the chosen thing: the twin of the map corner. The large ring at the top
    carries the shield of the realm, the four along the edge are its commands."""
    r = Relief(346, 378, 2.4)
    shape = r.polygon(over(corner_outline())[::-1])
    r.enamel(shape, 12, (.55, .45), (30, 64, 98), (8, 19, 33), 1.15, .8)
    cx, cy, R = PICK_DISC
    r.lay((6, 14, 25), r.disc_mask(cx, cy, R - 4))
    acanthus(r, over(bezier((12, 343), (34, 330), (52, 322), (86, 331))), 40, 8.2, 6, 1., mirror=True)
    acanthus(r, over(bezier((13, 338), (17, 312), (23, 296), (25, 262))), 38, 8.0, 6, 1., mirror=True)
    acanthus(r, over(bezier((326, 334), (296, 326), (262, 318), (204, 332))), 44, 8.8, 8, 1., mirror=True)
    acanthus(r, over(bezier((16, 190), (17, 160), (24, 140), (20, 108))), 34, 7.0, 6, 1., mirror=True)
    acanthus(r, over(bezier((12, 20), (24, 28), (30, 40), (18, 58))), 25, 5.6, 5, 1., mirror=True)
    # Two sprays fill the edge between the shield and the first command.
    acanthus(r, over(bezier((112, 52), (140, 44), (170, 46), (196, 58))), 40, 7.6, 8, 1.2, taper=.6, mirror=True)
    acanthus(r, over(bezier((236, 84), (222, 72), (208, 64), (196, 60))), 27, 6.0, 5, 1.6, mirror=True)
    r.clip(shape)
    r.rim(shape, 8.6, frame, 6.5)
    for x, y, a in ((281, 126, -.52), (303, 183.5, 0), (304, 245.5, 0)):
        leaf_fan(r, 346 - x, y, math.pi - a, 13, 3.2, 3, 56, 1.)
    for a, b in zip(PICK_RINGS[1:-1], PICK_RINGS[2:]):
        v = np.array([b[0] - a[0], b[1] - a[1]]); l = np.hypot(*v); v /= l; n = np.array([-v[1], v[0]])
        p = np.array(a[:2]) + v * (a[2]); q = np.array(b[:2]) - v * (b[2])
        for s in (-4.2, 4.2):
            r.wire(np.array([p + n * s, q + n * s]), 1.25, 1.25, 1.2, 1.2)
    r.ring(cx, cy, R + 7.6, 2.6, cable, 1.2)
    r.ring(cx, cy, R, 12.6, frame, 2.6, .9)
    for x, y, rad, w in PICK_RINGS:
        r.lay((9, 22, 38), r.disc_mask(x, y, rad))
        r.ring(x, y, rad, w, hoop, 4.2, 1.1)
        r.ring(x, y, rad + w * .5 + .9, 1.5, cable, 3.6)
    r.star(12.6, 335.4, 17, 9, .60, 5.5)
    r.jewel(12.6, 335.4, 3.6, 1.2, .5, 12)
    r.star(335.5, 58.5, 15, 8, .60, 5.5)
    r.star(337, 350, 15, 8, .60, 5.5)
    r.jewel(337, 350, 3.2, 1.2, .5, 11)
    store("pick_corner", r.finish())
    # Above the picture: the ring, the lower half of the disc for the words, the band for the name.
    r = Relief(346, 378, 2.4)
    gx, gy = np.meshgrid((np.arange(r.W, dtype=np.float32) + .5) / r.k, (np.arange(r.H, dtype=np.float32) + .5) / r.k)
    d = np.hypot(gx - cx, gy - cy); inside = r.disc_mask(cx, cy, R - 3)
    r.enamel(inside * np.clip((gy - 212) / 1.2, 0, 1), 19, (.50, .62), (26, 56, 86), (8, 19, 33), .9, .9)
    r.lay((3, 8, 15), np.clip((d - R + 17) / 14., 0, 1) ** 1.4 * .62 * (d < R))
    r.lay((3, 8, 15), np.clip(1 - np.abs(gy - 226) / 16., 0, 1) ** 1.3 * .55 * inside)
    r.ring(cx, cy, R, 12.6, frame, 2.6, .9)
    ticks(r, cx, cy, R - 6.0, 96, 2.6, 5.0, .38, .5, 8)
    for a in (-math.pi / 2, 0, math.pi):
        r.star(cx + math.cos(a) * R, cy + math.sin(a) * R, 11, 5, .6, 7)
        r.jewel(cx + math.cos(a) * R, cy + math.sin(a) * R, 3.4, 1.2, .5, 9.5)
    x, y = 200, 330
    r.disc(x, y, 27, .4, 6.5, 8)
    r.ring(x, y, 24.6, 6.4, frame, 8.5)
    r.enamel(r.disc_mask(x, y, 24), 18, (.42, .3), (34, 74, 114), (7, 18, 32), .6, .8)
    r.m *= 1 - r.disc_mask(x, y, 21.8)
    top = Relief(346, 378, 2.4)
    compass(top, x, y, 21, 1.0, 3.6)
    for a in range(4):
        top.star(x + 25.5 * math.cos(a * math.pi / 2), y + 25.5 * math.sin(a * math.pi / 2), 8, 4, .6, 11)
    store("pick_ring", merge(r.finish(), top.finish(outline=.9)))


@piece
def orders():
    """The three painted orders without the ring they were painted in; they lie in a medal."""
    from PIL import Image
    for name in ("move", "stop", "focus"):
        im = np.asarray(Image.open(os.path.join(OUT, "..", "ui-art-v303_action_%s.webp" % name)).convert("RGBA"), np.float32)
        h, w = im.shape[:2]; side = int(w * .74); x = (w - side) // 2; y = (h - side) // 2
        im = im[y:y + side, x:x + side].copy()
        gx, gy = np.meshgrid(np.arange(side) + .5, np.arange(side) + .5)
        d = np.hypot(gx - side / 2, gy - side / 2) / (side / 2)
        im[..., 3] *= np.clip((1. - d) / .16, 0, 1)
        store("order_" + name, im.round().astype(np.uint8))


@piece
def dock():
    """Base of the six cards: left end 150, right end 150, the middle stretches."""
    w, h = 460, 76
    r = Relief(w, h, 2.4)
    out = [(2, 74), (10, 62), (18, 54), (24, 44), (30, 38)]
    left = spline([(1, 75), (9, 66), (18, 60), (26, 50), (32, 38), (46, 31), (66, 29)])
    shape = r.polygon(np.concatenate([left, [[w - 66, 29]], [[w - x, y] for x, y in left[::-1]]]))
    r.enamel(shape, 61, (.5, .2), (30, 62, 94), (9, 21, 36), .0, .9)
    acanthus(r, bezier((30, 66), (56, 66), (84, 58), (128, 64)), 24, 5.2, 7, 1.)
    acanthus(r, bezier((w - 30, 66), (w - 56, 66), (w - 84, 58), (w - 128, 64)), 24, 5.2, 7, 1., mirror=True)
    r.clip(shape)
    r.rim(shape, 6.6, frame, 5.)
    for x in (31, w - 31):
        r.star(x, 38, 12, 6, .6, 8.5); r.jewel(x, 38, 3.2, 1.2, .5, 13)
    store("dock", r.finish())


def letters(r, text, size, cx, base, room=0., file="cinzel-latin-600.woff2"):
    """Filled mask of a line of capitals centred on cx; size is the em in units."""
    from io import BytesIO
    from PIL import Image, ImageDraw, ImageFont
    from fontTools.ttLib import TTFont
    if file not in letters.faces:
        face = TTFont(os.path.join(OUT, "..", "fonts", file)); face.flavor = None
        raw = BytesIO(); face.save(raw); letters.faces[file] = raw.getvalue()
    font = ImageFont.truetype(BytesIO(letters.faces[file]), int(round(size * r.k)))
    wide = sum(font.getlength(c) for c in text) + room * r.k * (len(text) - 1)
    sheet = Image.new("L", (r.W, r.H)); pen = ImageDraw.Draw(sheet); x = cx * r.k - wide / 2
    for i, c in enumerate(text):
        pen.text((x, base * r.k), c, 255, font, "ls")
        x += font.getlength(text[i:i + 2]) - font.getlength(text[i + 1:i + 2]) + room * r.k
    return np.asarray(sheet, np.float32) / 255.


letters.faces = {}


@piece
def logo():
    """The name of the game in chiselled gilt letters."""
    w, h = 620, 300
    r = Relief(w, h, 2.)
    words = letters(r, "Founders", 112, 310, 146, 1.5) + letters(r, "History", 112, 310, 262, 3.5)
    small = letters(r, "of", 46, 310, 180, 2.)
    halo = np.clip(blur(np.clip(words + small, 0, 1), 9 * r.k) * 1.9, 0, .72)
    r.lay((5, 11, 22), halo)
    for mask, wide, tall in ((words, 6.2, 5.4), (small, 3.4, 3.)):
        d = blur(cv2.distanceTransform((mask > .5).astype(np.uint8), cv2.DIST_L2, cv2.DIST_MASK_PRECISE).astype(np.float32) / r.k, .9)
        q = np.clip(d / wide, 0, 1)
        r.put((slice(0, r.H), slice(0, r.W)), 1.2 + tall * q ** .86, np.clip(mask, 0, 1))
    for s in (-1, 1):
        r.wire(np.array([[310 + s * 38, 168], [310 + s * 214, 168]], float), 1.5, .25, .6, 1.2)
        r.blade((310 + s * 40, 168), (310 + s * 72, 168), 3.6, .10 * s, 1.)
        r.disc(310 + s * 80, 168, 2.2, 1.9, 1.)
        acanthus(r, bezier((310 + s * 18, 40), (310 + s * 60, 18), (310 + s * 96, 56), (310 + s * 150, 34)), 23, 5.2, 9, .6, mirror=s < 0)
        r.wire(np.array([[310 + s * 150, 34], [310 + s * 250, 38]], float), 1.4, .2, .4, 1.2)
    r.ring(310, 34, 17, 5, cable, 1.); r.star(310, 34, 25, 11, .60, 3.)
    r.jewel(310, 34, 6.4, 1.15, .45, 10.)
    store("logo", r.finish(shine=1.2), 93)


def heater(w, h, ear=1.4):
    """Outline of a shield with a slightly waved upper edge, centred on the origin."""
    a, b = w / 2, h / 2
    side = bezier((a, -b + ear * .2), (a + .4, -b + h * .34), (a - .6, b - h * .30), (0, b), n=26)
    top = np.concatenate([bezier((-a, -b + ear * .2), (-a * .62, -b + ear * 1.5), (-a * .34, -b + ear), (0, -b), n=12), bezier((0, -b), (a * .34, -b + ear), (a * .62, -b + ear * 1.5), (a, -b + ear * .2), n=12)[1:]])
    return np.concatenate([top, side[1:], (side * [-1, 1])[::-1][1:-1]])


def lion_mask(r, cx, cy, tall):
    """The lion of the painted header, redrawn smooth at any size."""
    from PIL import Image
    art = np.asarray(Image.open(os.path.join(OUT, "..", "ui-art-v291_header_brand.webp")).convert("RGB").crop((36, 15, 75, 62)), np.float32)
    m = np.clip((art[..., 0] - art[..., 2] - 20) / 110., 0, 1)
    m[:, -1] = 0; m[-1] = 0
    k = tall * r.k / m.shape[0]
    big = blur(cv2.resize(m, None, fx=k, fy=k, interpolation=cv2.INTER_CUBIC), k * .42)
    big = np.clip((big - .42) * k * .55 + .5, 0, 1)
    out = np.zeros((r.H, r.W), np.float32)
    x, y = int(cx * r.k - big.shape[1] / 2), int(cy * r.k - big.shape[0] / 2)
    out[y:y + big.shape[0], x:x + big.shape[1]] = big
    return out


@piece
def arms():
    """Shields of the six realms: rim and charge in gold; the field stays clear for the banner colour."""
    w, h = 60, 70
    for team in range(6):
        r = Relief(w, h, 4.)
        line = heater(46, 56) + [30, 33.5]
        shape = r.polygon(line)
        gx, gy = np.meshgrid(np.linspace(0, 1, r.W, dtype=np.float32), np.linspace(0, 1, r.H, dtype=np.float32))
        dark = np.clip(.02 + .52 * np.clip(gy - .25, 0, 1) + .26 * np.clip(np.abs(gx - .5) * 2 - .45, 0, 1), 0, .6)
        r.lay((4, 6, 12), shape * dark)
        r.lay((255, 255, 255), shape * np.clip(.22 - gy * .5, 0, .2) * np.clip(1.2 - gx * 1.6, 0, 1))
        def of(*parts):
            return glyph_mask(r, parts)
        if team == 0:
            emboss(r, lion_mask(r, 30, 31.5, 40), 2.6, 2.6, 1.6)
        elif team == 1:
            emboss(r, of(("poly", [(26.6, 11), (33.4, 11), (33.4, 54), (30, 57), (26.6, 54)]), ("poly", [(12, 25), (48, 25), (48, 31.8), (12, 31.8)])), 2.8, 2.4, 1.4)
        elif team == 2:
            for x, y in ((20.6, 21), (39.4, 21), (30, 42)):
                c = lambda a, b: (x + a, y + b)
                emboss(r, of(("poly", [c(-7.4, 5.4), c(-8.2, -5), c(-4, -.4), c(0, -7.2), c(4, -.4), c(8.2, -5), c(7.4, 5.4)])), 1.8, 2.2, 1.4)
                for a, b in ((-8.2, -5.6), (0, -7.8), (8.2, -5.6)):
                    r.disc(x + a, y + b, 1.3, 1.5, 2.)
                r.wire(np.array([[x - 7, y + 3.6], [x + 7, y + 3.6]], float), .9, .9, 3.6, 1.2)
        elif team == 3:
            r.wire(np.array([[19, 49], [31, 13]], float), 1.7, 1.5, 1.4, 1.2)
            emboss(r, of(("poly", [(28.6, 20.4), (31, 14), (37, 12.6), (43.4, 16), (44.4, 24), (41, 32), (35.6, 30.8), (32.4, 26.8), (27.2, 25)])), 3., 2.8, 2.)
            r.disc(19, 49, 2.4, 1.8, 1.8); r.disc(31.3, 12.4, 2., 1.8, 2.)
        elif team == 4:
            for x, y in ((21, 21), (39, 21), (30, 42)):
                emboss(r, of(("disc", x - 3.5, y - 2.2, 4.2), ("disc", x + 3.5, y - 2.2, 4.2), ("poly", [(x - 7.5, y - .6), (x + 7.5, y - .6), (x, y + 8.6)])), 3., 2.4, 1.4)
        else:
            for x, y in ((21, 21), (39, 21), (30, 43)):
                pts = [(x + (8.4 if i % 2 == 0 else 3.6) * math.sin(math.pi * i / 5), y - (8.4 if i % 2 == 0 else 3.6) * math.cos(math.pi * i / 5)) for i in range(10)]
                emboss(r, of(("poly", pts)), 2.6, 2.4, 1.4)
        r.clip(np.maximum(shape, 0))
        r.rim(shape, 5.4, frame, 2.2)
        store("arms_%d" % team, r.finish(shine=1.1), 92)


if __name__ == "__main__":
    for name in sys.argv[1:] or list(PIECES):
        PIECES[name]()
