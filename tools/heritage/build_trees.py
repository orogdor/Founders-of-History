"""Trees, shrubs and herbs grown for the game, with their distance tiers.

    python3 tools/heritage/build_trees.py <work folder> [kinds ...]
    godot --headless --path . -s tools/heritage/pack_trees.gd -- <work folder>

A broadleaf tree first places its clumps of foliage inside the outline of the species,
then grows branches from the trunk to every clump. Branch thickness follows what the
branch carries. Each clump is a tuft of twig cards from bake_leaves.py. The far tiers
use fewer and larger cards on the same clumps, so the outline does not change.

Vertex colour: red = light that reaches the place, green = a random tone, blue = how far
the wind moves it, alpha = 1 for leaves and 0 for bark. Units are metres.
"""
import sys, os, json, math
import numpy as np
from scipy.spatial import cKDTree

UP = np.array([0., 1., 0.])
LEVELS = ['close', 'near', 'mid', 'far']


def unit(a):
    a = np.asarray(a, float); return a / max(np.linalg.norm(a), 1e-9)


def turn(v, axis, a):
    axis = unit(axis); c, s = math.cos(a), math.sin(a)
    return v * c + np.cross(axis, v) * s + axis * np.dot(axis, v) * (1 - c)


def fold(x, a, b):
    t = min(1., max(0., (x - a) / (b - a))); return t * t * (3 - 2 * t)


class Mesh:
    def __init__(self): self.v, self.n, self.t, self.uv, self.c, self.i, self.count = [], [], [], [], [], [], 0

    def add(self, v, n, t, uv, c, i):
        self.v.append(np.asarray(v, np.float32)); self.n.append(np.asarray(n, np.float32)); self.t.append(np.asarray(t, np.float32))
        self.uv.append(np.asarray(uv, np.float32)); self.c.append(np.asarray(c, np.float32)); self.i.append(np.asarray(i, np.int32) + self.count)
        self.count += len(v)

    def tris(self): return sum(len(i) for i in self.i) // 3

    def arrays(self):
        return [np.concatenate(a) for a in (self.v, self.n, self.t, self.uv, self.c)] + [np.concatenate(self.i)]

    # ---------------------------------------------------------------- bark
    def tube(self, pts, radii, sides, light, sway, shape=None, v0=0., cap=False, tone=.5, twist=0.):
        """A stem through pts. shape(k, angle, height) scales the radius, for roots and burrs."""
        pts = np.asarray(pts, float); m = len(pts)
        d = np.gradient(pts, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        x = unit(np.cross(d[0], [0.31, .05, .95])); frames = []
        for k in range(m):
            x = unit(x - d[k] * np.dot(x, d[k])); frames.append((x, np.cross(d[k], x)))
        a = np.linspace(0, 2 * math.pi, sides + 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]) + v0
        ring = 2 * math.pi * float(np.max(radii))
        P = np.zeros((m, sides + 1, 3))
        for k in range(m):
            r = np.full(sides + 1, radii[k])
            if shape is not None: r = r * np.array([shape(k, b % (2 * math.pi), pts[k][1]) for b in a])
            P[k] = pts[k] + np.outer(np.cos(a + twist * run[k]) * r, frames[k][0]) + np.outer(np.sin(a + twist * run[k]) * r, frames[k][1])
        P[:, -1] = P[:, 0]
        around = np.zeros_like(P); around[:, 1:-1] = P[:, 2:] - P[:, :-2]; around[:, 0] = around[:, -1] = P[:, 1] - P[:, -2]
        along = np.gradient(P, axis=0) if m > 2 else np.repeat((P[1] - P[0])[None], m, 0)
        N = np.cross(around, along); size = np.linalg.norm(N, axis=2, keepdims=True)
        out = P - pts[:, None]; out /= np.maximum(np.linalg.norm(out, axis=2, keepdims=True), 1e-9)
        N = np.where(size > 1e-12, N / np.maximum(size, 1e-12), out)
        N *= np.where((N * out).sum(2, keepdims=True) < 0, -1, 1)
        T = around / np.maximum(np.linalg.norm(around, axis=2, keepdims=True), 1e-9)
        if ring > .75: u = a / (2 * math.pi) * max(1, round(ring))
        else: u = (1 - np.abs(a / math.pi - 1)) * max(ring, .22) * .5
        uv = np.stack([np.repeat(u[None], m, 0), np.repeat(-run[:, None], sides + 1, 1)], 2)
        light, sway = np.broadcast_to(light, m), np.broadcast_to(sway, m)
        C = np.stack([np.repeat(light[:, None], sides + 1, 1), np.full((m, sides + 1), tone), np.repeat(sway[:, None], sides + 1, 1), np.zeros((m, sides + 1))], 2)
        idx = []
        w = sides + 1
        for k in range(m - 1):
            for s in range(sides):
                p, q = k * w + s, (k + 1) * w + s
                idx += [p, q, p + 1, p + 1, q, q + 1]
        T4 = np.concatenate([T, np.full((m, w, 1), 1.)], 2)
        self.add(P.reshape(-1, 3), N.reshape(-1, 3), T4.reshape(-1, 4), uv.reshape(-1, 2), C.reshape(-1, 4), idx)
        if cap:
            top = m - 1; ringv = P[top, :-1]; c = pts[top] + d[top] * radii[top] * .25
            v = np.vstack([ringv, c]); n = np.repeat(d[top][None], sides + 1, 0)
            uvc = np.vstack([np.c_[np.cos(a[:-1]), np.sin(a[:-1])] * .12 + .5, [[.5, .5]]])
            i = [];
            for s in range(sides): i += [s, sides, (s + 1) % sides]
            self.add(v, n, np.tile([1, 0, 0, 1], (sides + 1, 1)), uvc, np.tile([light[top], tone, sway[top], 0], (sides + 1, 1)), i)

    # -------------------------------------------------------------- leaves
    def card(self, root, way, side, length, wide, cell, light, tone, sway, normal, bend=0., crease=.3, rows=2, cols=2, atlas=2, crop=(.03, 1.)):
        """A twig: a bent, creased strip whose shading normals follow the clump."""
        way = unit(way); side = unit(side - way * np.dot(side, way)); face = np.cross(side, way)
        cx, cy = (cell % atlas) / atlas, (cell // atlas) / atlas
        v, uv = [], []
        lo, hi = crop
        for k in range(rows + 1):
            f = k / rows; g = lo + (hi - lo) * f
            mid = root + way * length * f - UP * bend * length * f * f
            for j in range(cols + 1):
                q = j / cols * 2 - 1
                v.append(mid + side * wide * .5 * q + face * (abs(q) - .5) * wide * crease * (1 if cols > 1 else 0))
                uv.append((cx + (.5 + q * .485) / atlas, cy + (1 - g * .985) / atlas))
        v = np.array(v); m = len(v)
        n = np.array([normal(p) for p in v]) if callable(normal) else np.tile(normal, (m, 1))
        idx = []
        w = cols + 1
        for k in range(rows):
            for j in range(cols):
                p = k * w + j; q = p + w
                idx += [p, q, p + 1, p + 1, q, q + 1]
        tan = np.tile([*side, 1.], (m, 1))
        c = np.zeros((m, 4)); c[:, 0] = light; c[:, 1] = tone; c[:, 3] = 1.
        c[:, 2] = np.repeat(sway * (.75 + .25 * np.arange(rows + 1) / rows), w)
        self.add(v, n, tan, uv, c, idx)


# ------------------------------------------------------------------ skeleton
class Wood:
    """Nodes of a branching skeleton. Every node knows its parent."""

    def __init__(self): self.p, self.parent, self.load, self.depth, self.trunk = [], [], [], [], []

    def grow(self, p, parent, trunk=False):
        self.p.append(np.asarray(p, float)); self.parent.append(parent); self.load.append(0.)
        self.depth.append(0. if parent < 0 or trunk else self.depth[parent] + np.linalg.norm(self.p[-1] - self.p[parent])); self.trunk.append(trunk)
        return len(self.p) - 1

    def settle(self, base, pipe, least=.012):
        n = len(self.p); w = np.array(self.load)
        for i in range(n - 1, 0, -1):
            if self.parent[i] >= 0: w[self.parent[i]] += w[i]
        self.weight = np.maximum(w, .35)
        self.r = np.maximum(base * (self.weight / self.weight[0]) ** (1 / pipe), least)
        self.kids = [[] for _ in range(n)]
        for i in range(1, n):
            if self.parent[i] >= 0: self.kids[self.parent[i]].append(i)
        for k in self.kids: k.sort(key=lambda j: -self.weight[j])
        for _ in range(3):
            q = self.r.copy()
            for i in range(1, n):
                if self.kids[i]: q[i] = .5 * self.r[i] + .25 * self.r[self.parent[i]] + .25 * self.r[self.kids[i][0]]
            self.r = q

    def chains(self):
        """Stems from fork to tip; the heaviest child carries the stem on."""
        out, starts = [], [(0, -1)]
        while starts:
            i, before = starts.pop(); line = [i]
            while self.kids[i]:
                for j in self.kids[i][1:]: starts.append((j, i))
                i = self.kids[i][0]; line.append(i)
            out.append((before, line))
        return out


def outline(points):
    """Smooth curve of the crown radius through (height share, radius share)."""
    xs = [p[0] for p in points]; ys = [p[1] for p in points]
    return lambda t: float(np.interp(t, xs, ys))


def scatter(sp, rng):
    """Centres of the clumps: spread through the crown, most of them near its surface."""
    H, R, base = sp['H'], sp['R'], sp['base'] * sp['H']
    env = outline(sp['env']); lobes = rng.uniform(0, 6.28, 3); weight = rng.uniform(.06, .17, 3) * sp.get('lobes', 1.)
    pool = []
    for _ in range(1600):
        t = rng.random(); a = rng.uniform(0, 6.283)
        reach = R * env(t) * (1 + sum(weight[k] * math.sin((k + 2) * a + lobes[k] + t * 2.) for k in range(3)))
        rad = sp['clump'] * rng.uniform(.78, 1.22) * (1 - .30 * fold(t, .75, 1.))
        f = (1 - rng.random() ** sp.get('shell', 2.2) * .86)
        q = max(0., reach - rad * .62) * f
        pool.append((np.array([math.cos(a) * q, base + rad * .4 + t * (H - base - rad * 1.1), math.sin(a) * q]), rad, f))
    chosen = []; gap = 1.42
    while len(chosen) < sp['clumps'] and gap > .5:
        for c, rad, f in pool:
            if len(chosen) >= sp['clumps']: break
            if all(np.linalg.norm((c - o) * (1, 1.25, 1)) > (rad + q) * .5 * gap for o, q in chosen): chosen.append((c, rad))
        gap *= .90
    return chosen


def skeleton(sp, rng):
    H = sp['H']; w = Wood()
    lean = np.array([rng.normal(0, 1), 0, rng.normal(0, 1)]) * sp.get('lean', .032)
    top = sp['lead'] * H; step = .42
    i = w.grow((0, -.42, 0), -1, True); p = np.array([0., -.42, 0.]); d = unit(UP + lean * .3)
    bends = rng.uniform(0, 6.28, 4); gn = sp.get('gnarl', .3)
    while p[1] < top:
        y = p[1]
        d = unit(d + (UP + lean - d) * .30 + np.array([math.sin(y * 1.3 + bends[0]) + math.sin(y * 3.1 + bends[1]), 0, math.sin(y * 1.1 + bends[2]) + math.sin(y * 2.7 + bends[3])]) * .055 * gn * 2)
        p = p + d * step; i = w.grow(p, i, True)
    trunk = len(w.p)
    clumps = scatter(sp, rng)
    axis = np.array([0, sp['base'] * H, 0])
    clumps.sort(key=lambda c: np.linalg.norm((c[0] - axis) * (1.15, .8, 1.15)))
    tips = []; rise = sp.get('rise', .55); children = {}
    for c, rad in clumps:
        P = np.array(w.p); out = np.array([c[0], 0, c[2]]); hd = np.linalg.norm(out); out = unit(out) if hd > .05 else unit(rng.normal(0, 1, 3) * (1, 0, 1))
        foot = c - out * rad * .42 - UP * rad * .42
        q = foot - P; far = np.linalg.norm(q, axis=1); flat = np.hypot(q[:, 0], q[:, 2])
        cost = far + 1.15 * np.maximum(0, flat * rise - q[:, 1]) + .10 * np.array(w.depth)
        cost += np.array([.55 * children.get(k, 0) for k in range(len(P))])
        cost[:trunk] += np.where(P[:trunk, 1] < sp['base'] * H * sp.get('low', .82), 60., 0.)
        # A leader keeps its top; limbs leave it below.
        cost[far < .30] += 3.
        k = int(np.argmin(cost)); children[k] = children.get(k, 0) + 1
        a = P[k]; span = far[k]
        before = unit(P[k] - P[w.parent[k]]) if w.parent[k] >= 0 else UP
        side = unit(np.array([q[k][0], 0, q[k][2]]) + 1e-6)
        s0 = unit(before * .55 + side * .75 + UP * sp.get('start', .25)); s1 = unit(q[k] / max(span, 1e-6) + UP * sp.get('sweep', .5))
        b1, b2 = a + s0 * span * .38, foot - s1 * span * .34
        m = max(2, int(math.ceil(span / step))); j = k
        wob = rng.uniform(0, 6.28, 3)
        for e in range(1, m + 1):
            t = e / m; x = a * (1 - t) ** 3 + 3 * b1 * t * (1 - t) ** 2 + 3 * b2 * t * t * (1 - t) + foot * t ** 3
            if e < m: x = x + np.array([math.sin(t * 9 + wob[0]), math.sin(t * 7 + wob[1]) * .6, math.sin(t * 8 + wob[2])]) * .10 * gn * min(1., span * .4)
            j = w.grow(x, j)
        w.load[j] += rad ** 2
        tips.append((j, c, rad, out))
    w.settle(sp['girth'], sp.get('pipe', 2.25))
    return w, tips, trunk


def root_shape(rng, count, strength, height, burr=.05):
    ph = rng.uniform(0, 6.28); at = np.sort((np.arange(count) + rng.uniform(-.25, .25, count)) * 2 * math.pi / count + ph) % (2 * math.pi)
    size = rng.uniform(.65, 1.2, count); b = rng.uniform(0, 6.28, 4)
    def shape(k, a, y):
        f = max(0., 1 - max(0., y + .12) / height) ** 2.1
        d = np.abs((at - a + math.pi) % (2 * math.pi) - math.pi)
        ridge = float(np.max(size * np.exp(-(d * count / 2.7) ** 2)))
        return 1 + f * (strength * ridge + .20 * strength) + burr * (math.sin(2 * a + b[0] + y * 1.1) + .6 * math.sin(3 * a + b[1] - y * 1.7) + .5 * math.sin(5 * a + b[2] + y * .6))
    return shape


def shade(points, outs, reach, dense):
    """Light at each card: less where many other cards lie above and outside it."""
    P = np.asarray(points); tree = cKDTree(P); light = np.zeros(len(P))
    for i, near in enumerate(tree.query_ball_point(P, reach)):
        q = P[near] - P[i]; d = np.linalg.norm(q, axis=1); ok = d > 1e-6
        look = unit(UP * .9 + outs[i] * .8)
        light[i] = np.sum(np.maximum(0, (q[ok] @ look) / d[ok]) * (1 - d[ok] / reach))
    return np.clip(1.06 - light / dense, .26, 1.)


def bark(mesh, w, sp, rng, level, trunk):
    """Stems of one distance tier."""
    least = {'close': .0, 'near': .030, 'mid': .062, 'far': .11}[level] * sp.get('limb', 1.)
    sides = {'close': (18, 9, 6, 4), 'near': (9, 5, 4, 3), 'mid': (5, 3, 3, 3), 'far': (4, 3, 3, 3)}[level]
    skip = {'close': 1, 'near': 2, 'mid': 4, 'far': 9}[level]
    roots = root_shape(np.random.default_rng(sp['seed'] + 5), sp.get('roots', 5), sp.get('flare', .9), sp.get('flare_height', 1.1), sp.get('burr', .05))
    crown = sp['base'] * sp['H']; done = 0
    for before, line in w.chains():
        first = before < 0
        if not first and w.r[line[0]] < least: continue
        if level in ('mid', 'far') and not first:
            if done >= (7 if level == 'mid' else 2): continue
            done += 1
        keep = [j for j in line if first or w.r[j] >= least * .55]
        if len(keep) < 2 and first is False and before < 0: continue
        pts = [w.p[j] for j in keep]; rad = [w.r[j] for j in keep]
        if not first:
            pts = [w.p[before]] + pts; rad = [min(w.r[before] * .86, rad[0] * 1.45)] + rad
        if len(pts) < 2: continue
        n = len(pts)
        if first:
            # Rings close together where the roots leave the stem.
            pick = [0]
            for j in range(1, n):
                gap = 1 if pts[j][1] < sp.get('flare_height', 1.1) and level in ('close', 'near') else skip
                if j - pick[-1] >= gap or j == n - 1: pick.append(j)
            if level == 'close':
                q, s = [], []
                for j in range(len(pts) - 1):
                    q.append(pts[j]); s.append(rad[j])
                    if pts[j][1] < 1.6: q.append((np.array(pts[j]) + pts[j + 1]) / 2); s.append((rad[j] + rad[j + 1]) / 2)
                q.append(pts[-1]); s.append(rad[-1]); pts, rad = q, s; pick = range(len(pts))
        else:
            pick = sorted(set(list(range(0, n, skip)) + [n - 1]))
        pts = np.array([pts[j] for j in pick]); rad = np.array([rad[j] for j in pick])
        big = rad.max()
        s = sides[0] if first else sides[1] if big > .11 else sides[2] if big > .045 else sides[3]
        y = pts[:, 1]
        light = np.array([1. - .52 * fold(q, crown * .75, crown * 1.35) * (1 - .5 * fold(q, sp['H'] * .7, sp['H'])) for q in y])
        reach = np.array([w.depth[line[0]] * 1.] * len(pts)) + np.linspace(0, np.linalg.norm(pts[-1] - pts[0]), len(pts)) * (0 if first else 1)
        sway = np.clip(reach / 5., 0, 1) * .7 if not first else np.clip((y - 2) / sp['H'], 0, 1) * .12
        mesh.tube(pts, rad, s, light, sway, roots if first else None, rng.random() if not first else 0., tone=rng.random(), twist=sp.get('twist', 0.) if first else 0.)


def foliage(w, tips, sp, rng):
    """Twig ends of every clump: root of the card, its way and its clump."""
    rows = []; fibre = []
    for j, c, rad, out in tips:
        m = sp['twigs']; foot = w.p[j]; spin = rng.uniform(0, 6.28); flat = sp.get('flat', .82)
        for k in range(m):
            z = 1 - 2 * (k + .5) / m; a = k * 2.39996 + spin; s = math.sqrt(1 - z * z)
            d = unit(np.array([math.cos(a) * s, z, math.sin(a) * s]) + out * sp.get('outward', .45) + UP * sp.get('upward', .30) + rng.normal(0, .14, 3))
            end = c + d * rad * rng.uniform(.62, .90) * (1, flat, 1)
            way = unit(unit(end - foot) * .75 + d * .6 - UP * sp.get('droop', 0.))
            rows.append((end, way, c, rad, out)); fibre.append((foot, end))
    return rows, fibre


def dress(mesh, rows, sp, rng, level, atlas_cells=4):
    H, R = sp['H'], sp['R']; heart = np.array([0, H * (sp['base'] * .55 + .45), 0]); L = sp['card']; W = sp.get('wide', .86)
    def normal(p, c, rad, sway=.0):
        return unit((p - c) / rad * .62 + (p - heart) / np.array([R, H * .4, R]) * .62 + UP * .30)
    cards = []
    if level == 'close':
        for end, way, c, rad, out in rows:
            side = turn(unit(np.cross(way, UP) + 1e-6), way, rng.normal(0, .75))
            cards.append((end - way * L * .52, way, side, L * rng.uniform(.86, 1.16), c, rad, out))
            for q in range(sp.get('extra', 2)):
                axis = unit(side * rng.normal(0, .5) + np.cross(side, way))
                w2 = unit(turn(way, axis, rng.uniform(.55, 1.15) * (1 if q % 2 else -1)) - UP * sp.get('droop', 0.) * .5)
                s2 = turn(unit(np.cross(w2, UP) + 1e-6), w2, rng.normal(0, .9))
                cards.append((end - way * L * rng.uniform(.30, .80) - w2 * L * .12, w2, s2, L * rng.uniform(.66, .96), c, rad, out))
        rowsn, cols, crease = 2, 2, .26
    elif level == 'near':
        for end, way, c, rad, out in rows:
            side = turn(unit(np.cross(way, UP) + 1e-6), way, rng.normal(0, .8)); s = L * sp.get('near', 1.52)
            cards.append((end - way * s * .60, way, side, s * rng.uniform(.9, 1.12), c, rad, out))
        rowsn, cols, crease = 1, 2, .30
    else:
        seen = {}
        for row in rows: seen.setdefault(tuple(row[2]), row)
        groups = list(seen.values()); k = 3
        if level == 'far':
            # The far crown is one closed shell in the outline of the species.
            env = outline(sp['env']); low = sp['base'] * H; many = 17; span = H - low
            size = 1.52 * math.sqrt(2 * math.pi * R * .82 * span / many) * sp.get('fill', 1.); groups = []
            for q in range(many):
                t = (q + .5) / many; a = q * 2.39996; reach = R * env(t); d = np.array([math.cos(a), 0, math.sin(a)])
                slope = (env(min(1., t + .08)) - env(max(0., t - .08))) * R / (.16 * span); face = unit(d - UP * slope * .8 + rng.normal(0, .10, 3))
                c = d * max(0., reach - size * .16) + UP * (low + span * t); side = unit(np.cross(UP, face) + 1e-6); up = np.cross(face, side); b = rng.normal(0, .35)
                way = unit(up * math.cos(b) + side * math.sin(b)); s2 = size * (.40 + .60 * min(1., env(t) * 1.15))
                cards.append((c - way * s2 * .52, way, np.cross(way, face), s2, d * reach * .3 + UP * c[1], R * .8, d))
        for end, way, c, rad, out in groups:
            size = rad * 1.95 * sp.get('fill', 1.)
            # One card lies on the surface of the crown, so that the crown is closed from
            # every side; at medium distance two more give the clump its depth.
            face = unit((c - heart) / np.array([R, H * .42, R]) + out * .25 + rng.normal(0, .16, 3))
            a = rng.normal(0, .5); side = unit(np.cross(UP, face) + 1e-6); up = np.cross(face, side)
            way = unit(up * math.cos(a) + side * math.sin(a)); at = c + face * rad * .42
            cards.append((at - way * size * .52, way, np.cross(way, face), size, c, rad, out))
            for q in range(k - 1):
                a = q * 2.1 + rng.uniform(0, 6.28)
                d = unit(np.array([math.cos(a), .70, math.sin(a)]) + out * .5 - UP * sp.get('droop', 0.))
                side = turn(unit(np.cross(d, UP)), d, rng.normal(0, .7))
                cards.append((c - d * size * .50, d, side, size, c, rad, out))
        rowsn, cols, crease = 1, 1, 0.
    mids = [root + way * size * .55 for root, way, side, size, c, rad, out in cards]
    light = shade(mids, [unit((p - heart) * (1, .6, 1)) for p in mids], *{'close': (1.5, sp.get('dense', 9.)), 'near': (1.9, sp.get('dense', 9.) * .62), 'mid': (3.2, 8.), 'far': (4.5, 4.)}[level])
    for (root, way, side, size, c, rad, out), lit in zip(cards, light):
        sway = min(1., .25 + np.hypot(*(root[[0, 2]])) / R * .6)
        mesh.card(root, way, side, size, size * W, int(rng.integers(atlas_cells)), lit, rng.random(), sway, lambda p, c=c, rad=rad: normal(p, c, rad), sp.get('bend', .16) * rng.uniform(.5, 1.5), crease, rowsn, cols)
    return len(cards)


def broadleaf(sp, seed):
    sp = dict(sp, seed=seed); rng = np.random.default_rng(seed)
    sp['R'] *= rng.uniform(.88, 1.10); sp['base'] *= rng.uniform(.85, 1.15); sp['girth'] *= rng.uniform(.88, 1.14)
    w, tips, trunk = skeleton(sp, rng); rows, fibre = foliage(w, tips, sp, rng)
    made = []
    for level in LEVELS:
        mesh = Mesh(); r = np.random.default_rng(seed + 77)
        bark(mesh, w, sp, r, level, trunk)
        if level == 'close':
            for a, b in fibre:
                m = (a + b) / 2 + r.normal(0, .06, 3) + UP * .05
                mesh.tube([a, m, b], [.016, .011, .005], 3, .62, .75, tone=r.random())
        dress(mesh, rows, sp, r, level)
        if 'dress' in sp: sp['dress'](mesh, w, sp, r, level)
        made.append(mesh)
    return made


# -------------------------------------------------------------------- willow
def willow(sp, seed):
    sp = dict(sp, seed=seed); rng = np.random.default_rng(seed); sp['R'] *= rng.uniform(.9, 1.08)
    w, tips, trunk = skeleton(sp, rng); heart = np.array([0, sp['H'] * .62, 0]); made = []; R = sp['R']
    falls = []
    for j, c, rad, out in tips:
        for k in range(12):
            a = rng.uniform(0, 6.28); d = unit(np.array([math.cos(a), 0, math.sin(a)]) + out * .9)
            start = c + np.array([math.cos(a), 0, math.sin(a)]) * rad * rng.uniform(.1, .8) + UP * rad * rng.uniform(.0, .5)
            long = min(rng.uniform(1.7, 3.6) * (.75 + .5 * start[1] / sp['H']), start[1] + .55 - rng.uniform(.6, 1.5))
            line = [start]; v = unit(d * .9 + UP * .55); m = max(3, int(long / .62))
            for e in range(m):
                v = unit(v + np.array([0, -.78, 0]) + d * .06); line.append(line[-1] + v * long / m)
            falls.append((np.array(line), c, rad, out))
    for level in LEVELS:
        mesh = Mesh(); r = np.random.default_rng(seed + 77); bark(mesh, w, sp, r, level, trunk)
        if level in ('mid', 'far'):
            # From afar the shoots hang as curtains around the crown.
            H = sp['H']
            for around, share, high, foot, cuts in (((14, 1.30, .97, .20, 3), (8, .72, .99, .34, 2)) if level == 'mid' else ((8, 1.24, .99, .20, 2),)):
                for k in range(around):
                    a = (k + .5 * (around % 2)) * 6.283 / around + r.normal(0, .12); d = np.array([math.cos(a), 0, math.sin(a)]); side = np.cross(UP, d); tone = r.random()
                    low = H * (foot + r.uniform(-.05, .10)); wide = 2.5 * R * share * math.tan(math.pi / around); fs = np.linspace(0, 1, cuts + 1)
                    line = [d * R * share * (.10 + .90 * math.sin(f * 1.75) / math.sin(1.57)) * r.uniform(.94, 1.05) + UP * (H * high - (H * high - low) * f ** 1.75) for f in fs]
                    for e in range(cuts):
                        v = line[e + 1] - line[e]
                        mesh.card(line[e] - v * .10, v, side, np.linalg.norm(v) * 1.2, wide, int(r.integers(4)), lerp(1., .62, fs[e]) * (1. if share > .8 else .6), tone, .4 + .5 * fs[e], lambda p: unit((p - heart) / np.array([R, 4., R]) + UP * .25), 0., 0., 1, 1)
            made.append(mesh); continue
        step = {'close': 1, 'near': 2}[level]; wide = {'close': .52, 'near': .82}[level]
        use = falls[::step]
        mids = [f[0][len(f[0]) // 2] for f in use]
        light = shade(mids, [unit((p - heart) * (1, .5, 1)) for p in mids], 1.9 if level == 'close' else 3., 7. if level == 'close' else 6.)
        for (line, c, rad, out), lit in zip(use, light):
            n = lambda p: unit((p - heart) / np.array([R, 4., R]) * .9 + unit(p - c) * .35 + UP * .25)
            pts = line
            if level == 'near': pts = line[::2] if len(line) % 2 else np.vstack([line[::2], line[-1:]])
            cell = int(r.integers(4)); tone = r.random(); side = turn(unit(np.cross(pts[-1] - pts[0], out) + 1e-6), UP, r.normal(0, .8))
            for e in range(len(pts) - 1):
                d = pts[e + 1] - pts[e]; size = np.linalg.norm(d)
                mesh.card(pts[e] - d * .10, d, side, size * 1.22, wide * (1 if e else .8), (cell + e) % 4, min(1., lit * (.85 + .12 * e)), tone, .55 + .45 * (e + 1) / len(pts), n, 0., .28 if level in ('close', 'near') else 0., 1, 2 if level in ('close', 'near') else 1)
        made.append(mesh)
    return made


# ------------------------------------------------------------------ conifers
def spruce(sp, seed):
    sp = dict(sp, seed=seed); rng = np.random.default_rng(seed); H, R = sp['H'], sp['R'] * rng.uniform(.88, 1.12)
    girth = sp['girth'] * rng.uniform(.9, 1.12); lean = rng.normal(0, .010, 2); made = []
    at = lambda y: np.array([lean[0] * y + .03 * math.sin(y * .8 + seed), y, lean[1] * y + .03 * math.cos(y * .7 + seed)])
    boughs = []; y = H * sp['base'] * rng.uniform(.7, 1.3) + .35; spin = rng.uniform(0, 6.28)
    while y < H * .975:
        t = y / H; reach = R * (1 - t) ** sp.get('cone', .96) * (1 + .10 * math.sin(y * 3.3 + seed)) + .10
        many = 6 if t < .6 else 5 if t < .85 else 4; spin += .61
        for k in range(many):
            a = spin + k * 6.283 / many + rng.normal(0, .13); L = reach * rng.uniform(.80, 1.10) * (rng.uniform(.45, .8) if rng.random() < .10 else 1.)
            d = np.array([math.cos(a), 0, math.sin(a)]); line = []
            up0, sag = lerp(-.10, .75, t), lerp(.34, .02, t) * sp.get('sag', 1.)
            for e in range(6):
                f = e / 5; line.append(at(y) + d * L * f + UP * L * (up0 * f * .55 - sag * math.sin(f * 2.35) * .85 + .20 * f ** 3))
            boughs.append((np.array(line), d, t, L))
        y += lerp(.58, .26, t) * H / 14. * rng.uniform(.88, 1.12) * sp.get('gap', 1.)
    heart = np.array([0, H * .34, 0]); W = sp.get('wide', .80)
    for level in LEVELS:
        mesh = Mesh(); r = np.random.default_rng(seed + 77)
        ys = {'close': np.r_[-.4, -.1, .15, .4, .8, np.linspace(1.4, H * .97, 12)], 'near': np.r_[-.4, 0, .5, 1.4, np.linspace(3, H * .97, 5)], 'mid': np.r_[-.4, 1.4, H * .5, H * .97], 'far': np.r_[-.4, H * .97]}[level]
        roots = root_shape(np.random.default_rng(seed + 5), 6, .75, .9, .03)
        mesh.tube([at(q) if q > 0 else np.array([0, q, 0]) for q in ys], [max(.012, girth * (1 - max(q, 0) / H) ** .85) for q in ys], {'close': 14, 'near': 7, 'mid': 4, 'far': 3}[level], [1 - .5 * fold(q, .5, 2.5) for q in ys], [max(0, q / H) * .12 for q in ys], roots)
        cards = []
        for b, (line, d, t, L) in enumerate(boughs):
            side = np.cross(UP, d)
            if level == 'close':
                if L > .5: mesh.tube(line[[0, 2, 5]], [girth * .14 * (1 - t) + .010, .010 + .02 * (1 - t), .005], 4 if t < .5 else 3, .5, .5, tone=r.random())
                S = min(1.02, .20 + L * .38); m = max(1, int(round(L / (S * .52))))
                for e in range(m):
                    f = .16 + .70 * e / m; x = f * 5; k = min(4, int(x)); p = line[k] + (line[k + 1] - line[k]) * (x - k); along = unit(line[k + 1] - line[k])
                    for s in ((-1, 1) if m > 2 else (1 if e % 2 else -1,)):
                        way = unit(along * .80 + side * s * r.uniform(.62, .95) - UP * r.uniform(.02, .16)); q = S * (1.05 - .38 * f) * r.uniform(.85, 1.12)
                        cards.append((p - way * q * .06, way, turn(np.cross(way, UP), way, r.normal(0, .22) + s * .22), q, d, t, .12 + .10 * r.random()))
                    if e % 2 == 0 and t < .7:
                        way = unit(along * .35 - UP * .85 + side * r.normal(0, .3)); cards.append((p, way, side, S * r.uniform(.55, .8), d, t, .0))
                along = unit(line[5] - line[4]); cards.append((line[5] - along * S * .72, along, turn(side, along, r.normal(0, .2)), S * r.uniform(.8, 1.), d, t, .05))
            elif level == 'near':
                along = unit(line[5] - line[1]); size = np.linalg.norm(line[5] - line[0]) * 1.08
                cards.append((line[0] - UP * .02, along, turn(side, along, r.normal(0, .15)), size, d, t, .10))
                if b % 2 == 0 and L > .9: cards.append((line[1], unit(along * .8 - UP * .55 + side * r.normal(0, .3)), turn(side, along, r.normal(0, .5)), size * .62, d, t, .05))
        if level in ('mid', 'far'):
            # From afar the whorls merge: skirts of wide boughs, one below the other.
            whorls, around = (9, 6) if level == 'mid' else (5, 4); y0 = boughs[0][0][0][1] - .1
            for k in range(whorls):
                f0, f1 = 1 - (1 - k / whorls) ** 1.12, 1 - (1 - (k + 1) / whorls) ** 1.12
                low, high = y0 + (H - y0) * f0, y0 + (H - y0) * min(.985, f1 + .5 / whorls); t = low / H
                rim_ = (R * (1 - t) ** sp.get('cone', .96) + .12) * 1.02
                for q in range(around):
                    a = (q + .5 * (k % 2)) * 6.283 / around + r.normal(0, .10); d = np.array([math.cos(a), 0, math.sin(a)]); top = at(high)
                    e = at(low) + d * rim_ * r.uniform(.86, 1.10); e[1] += r.uniform(-.10, .16) * (high - low); size = np.linalg.norm(e - top)
                    cards.append((top, unit(e - top), np.cross(UP, d), size, d, t, -2.35 * rim_ * math.tan(math.pi / around)))
        mids = [c[0] + c[1] * c[3] * .6 for c in cards]
        light = shade(mids, [unit(p * (1, 0, 1) + 1e-6) for p in mids], *{'close': (1.0, 7.), 'near': (1.6, 5.), 'mid': (2.6, 5.), 'far': (4., 4.)}[level])
        for (root, way, side, size, d, t, bend), lit in zip(cards, light):
            rim = np.hypot(*(root + way * size * .6)[[0, 2]]) / max(.2, R * (1 - t) ** .86)
            n = lambda p, d=d: unit(d * .62 + UP * .66 + (p - at(p[1])) * .12)
            wide = size * W if bend >= 0 else -bend
            mesh.card(root, way, side, size, wide, int(r.integers(4)), lit * (.66 + .34 * min(1., rim)), r.random(), .2 + .5 * min(1., rim), n, max(0., bend), .16 if level in ('close', 'near') else 0., 2 if level == 'close' else 1, 2 if level in ('close', 'near') else 1)
        # The leader.
        s = .8 if level == 'close' else 1.1
        for k in range(2 if level != 'far' else 1): mesh.card(at(H * .955 - s * .5), UP, np.array([math.cos(k * 1.57), 0, math.sin(k * 1.57)]), s * .62 + .2, s * .24, 3, 1., .5, .5, lambda p: unit(UP + (p - at(p[1])) * 3), 0., 0., 1, 1)
        made.append(mesh)
    return made


def lerp(a, b, t): return a + (b - a) * t


def cypress(sp, seed):
    sp = dict(sp, seed=seed); rng = np.random.default_rng(seed); H, R = sp['H'], sp['R'] * rng.uniform(.86, 1.16); made = []
    env = outline(sp['env']); lean = rng.normal(0, .012, 2); base = sp['base'] * H
    at = lambda y: np.array([lean[0] * y, y, lean[1] * y])
    for level in LEVELS:
        mesh = Mesh(); r = np.random.default_rng(seed + 77); g = sp['girth']
        ys = {'close': np.r_[-.4, 0, .3, .8, 1.6, H * .5], 'near': np.r_[-.4, .3, 1.6, H * .5], 'mid': np.r_[-.4, 1.6, H * .4], 'far': np.r_[-.4, H * .4]}[level]
        mesh.tube([at(q) if q > 0 else np.array([0, q, 0]) for q in ys], [g * (1 - .8 * max(q, 0) / H) for q in ys], {'close': 12, 'near': 7, 'mid': 4, 'far': 3}[level], .8, 0., root_shape(np.random.default_rng(seed + 5), 5, .5, .7, .04))
        count, size, rows_ = {'close': (1300, .62, 1), 'near': (400, .92, 1), 'mid': (96, 1.75, 1), 'far': (17, 3.8, 1)}[level]
        for k in range(count):
            t = (k + .5) / count; t = t ** .92; a = k * 2.39996; reach = R * env(t) * (1 + .13 * math.sin(a * 2 + t * 9 + seed) + .10 * r.normal())
            inner = r.random() < .22 and level == 'close'
            y = base + t * (H - base) - size * .55; d = np.array([math.cos(a), 0, math.sin(a)])
            root = at(y) + d * reach * (.40 if inner else {'close': .72, 'near': .66, 'mid': .42, 'far': .22}[level]); root[1] = max(root[1], base * .6)
            way = unit(UP + d * r.uniform(.12, .62) * {'close': 1., 'near': .8, 'mid': .34, 'far': .16}[level] * (1 - t * .6) + np.cross(UP, d) * r.normal(0, .16)); side = turn(np.cross(UP, d), way, r.normal(0, .7))
            s = min(size, (H - root[1]) * 1.02) * r.uniform(.85, 1.1)
            lit = (.42 if inner else .72 + .28 * r.random()) * (.80 + .20 * t)
            mesh.card(root, way, side, s, s * sp.get('wide', .60) * (.68 if level == 'far' else .86 if level == 'mid' else 1.) * (1 - .55 * fold(t, .74, 1.)), int(r.integers(4)), lit * r.uniform(.72, 1.05), r.random(), .12 + .35 * t, lambda p, d=d: unit(d + UP * .28 + (p - at(p[1])) * .4), -.03, .22 if level in ('close', 'near') else 0., rows_, 2 if level in ('close', 'near') else 1)
        made.append(mesh)
    return made


def palm(sp, seed):
    sp = dict(sp, seed=seed); rng = np.random.default_rng(seed); H = sp['H']; made = []; a0 = rng.uniform(0, 6.28); curve = rng.uniform(.3, 1.7)
    at = lambda f: np.array([math.cos(a0) * curve * f ** 1.8, H * .80 * f, math.sin(a0) * curve * f ** 1.8])
    top = at(1.); leaves = []
    for k in range(32):
        t = k / 32.; a = k * 2.39996 + a0; tilt = lerp(1.25, -.35, t ** .9) + rng.normal(0, .08); leaves.append((a, tilt, sp['R'] * rng.uniform(.92, 1.08) * (1. if t < .9 else .85), t))
    for level in LEVELS:
        mesh = Mesh(); r = np.random.default_rng(seed + 77); g = sp['girth']
        fs = np.linspace(0, 1, {'close': 16, 'near': 7, 'mid': 4, 'far': 2}[level])
        pts = [np.array([0, -.4, 0])] + [at(f) for f in fs]; rad = [g * 1.35] + [g * (1.25 - .42 * min(1., f * 6) - .10 * f + (.22 if f > .93 else 0)) for f in fs]
        mesh.tube(pts, rad, {'close': 14, 'near': 8, 'mid': 5, 'far': 4}[level], 1., [.12 * p[1] / H for p in pts], None if level != 'close' else (lambda k, a, y: 1 + .05 * math.sin(a * 5 + y * 7) + .04 * math.sin(y * 21)))
        segs, use = {'close': (7, 1), 'near': (3, 1), 'mid': (2, 2), 'far': (1, 4)}[level]
        for k in range(0, len(leaves), use):
            a, tilt, L, t = leaves[k]; d = np.array([math.cos(a), 0, math.sin(a)]); side = np.cross(UP, d); p = top + UP * .06 + d * .08; v = unit(d * math.cos(tilt) + UP * math.sin(tilt)); dead = t > .90
            for e in range(segs):
                v2 = unit(v - UP * (1.5 / segs) * (.35 + .9 * e / segs) * (.8 if tilt > .6 else 1.)); step = L / segs
                f0, f1 = e / segs, (e + 1) / segs; q = p + v * step
                # One quad row of the frond, creased along its rib.
                cell = 2 if dead else k % 2; cx, cy = (cell % 2) / 2, (cell // 2) / 2; W = sp.get('wide', .72) * (1.5 if level == 'far' else 1.)
                face = np.cross(side, v); face = face if face[1] > 0 else -face; dip = .34 if level in ('close', 'near') else 0.
                ring, uvs = [], []
                for f, base in ((f0, p), (f1, q)):
                    for j in (-1, 0, 1): ring.append(base + side * W * .5 * j - face * abs(j) * W * dip); uvs.append((cx + (.5 + j * .30) / 2, cy + (1 - f * .97) / 2))
                n = [unit(face * .8 + side * .5 * j + UP * .3) for _ in (0, 1) for j in (-1, 0, 1)]
                lit = min(1., .60 + .42 * f1) * (.75 if t > .75 else 1.)
                c = [[lit * (.8 if j == 0 else 1.), (k * .37) % 1., .15 + .85 * f, 1.] for f in (f0, f1) for j in (-1, 0, 1)]
                mesh.add(ring, n, np.tile([*side, 1.], (6, 1)), uvs, c, [0, 3, 1, 1, 3, 4, 1, 4, 2, 2, 4, 5])
                p, v = q, v2
        if level in ('close', 'near') and seed % 2 == 0:
            for b in range(3):
                a = a0 + b * 2.2; d = np.array([math.cos(a), 0, math.sin(a)]); s = top + d * .20 - UP * .10; e = s + d * .42 - UP * .55
                mesh.tube([s, (s + e) / 2 + d * .10 + UP * .10, e], [.022, .018, .012], 4, .8, .3)
        made.append(mesh)
    return made


def lianas(mesh, w, sp, rng, level):
    if level not in ('close', 'near'): return
    limbs = [i for i in range(len(w.p)) if not w.trunk[i] and w.r[i] > .05 and w.p[i][1] > sp['H'] * .45]
    for k in range(5 if level == 'close' else 3):
        if not limbs: return
        a = w.p[limbs[int(rng.integers(len(limbs)))]]; foot = a * (.86, 0, .86) + rng.normal(0, .3, 3) * (1, 0, 1); foot[1] = rng.uniform(-.1, 2.6)
        sag = rng.normal(0, .35, 3) * (1, 0, 1); pts = [a + (foot - a) * f + sag * math.sin(f * 3.14) for f in np.linspace(0, 1, 8 if level == 'close' else 4)]
        mesh.tube(pts, [.020] * len(pts), 4 if level == 'close' else 3, .6, .3)


# ------------------------------------------------------------------- shrubs
def bush(sp, seed):
    """Many stems from one root, leafy to the outline."""
    rng = np.random.default_rng(seed); H, R = sp['H'] * rng.uniform(.88, 1.12), sp['R'] * rng.uniform(.88, 1.12); mesh = Mesh(); L = sp['card']; heart = np.array([0, H * .35, 0]); cards = []
    for k in range(sp['stems']):
        a = k * 2.39996 + rng.normal(0, .3); f = math.sqrt((k + .5) / sp['stems']); d = np.array([math.cos(a), 0, math.sin(a)])
        end = d * R * f * rng.uniform(.75, 1.) + UP * H * (1 - .62 * f ** 2.2) * rng.uniform(.80, 1.); foot = d * sp.get('foot', .12) * f - UP * .06
        ctrl = foot + (end - foot) * .45 + UP * H * sp.get('arch', .18); pts = [foot * (1 - t) ** 2 + 2 * ctrl * t * (1 - t) + end * t * t for t in np.linspace(0, 1, 5)]
        if sp.get('stem', .012) > 0: mesh.tube(pts, np.linspace(1, .35, 5) * sp.get('stem', .012), 4 if sp.get('stem', .012) > .014 else 3, [.35, .45, .6, .75, .9], [0, .1, .3, .5, .7], tone=rng.random())
        for q in range(sp['leaves']):
            t = lerp(sp.get('bare', .25), 1., (q + 1) / sp['leaves']); i = min(3, int(t * 4)); p = pts[i] + (pts[i + 1] - pts[i]) * (t * 4 - i); along = unit(pts[i + 1] - pts[i])
            way = unit(along + (np.array([rng.normal(), rng.normal() * .5, rng.normal()]) * sp.get('spread', .55) if q < sp['leaves'] - 1 else 0) + d * .15 - UP * sp.get('droop', 0.))
            side = turn(unit(np.cross(way, UP) + 1e-6), way, rng.normal(0, .8)); s = L * rng.uniform(.8, 1.15); cards.append((p - way * s * .35, way, side, s, d))
    mids = [c[0] + c[1] * c[3] * .55 for c in cards]; light = shade(mids, [unit(p * (1, 0, 1) + UP * .1) for p in mids], R * .8, sp.get('dense', 6.))
    for (root, way, side, s, d), lit in zip(cards, light):
        cell = sp['cells'][int(rng.integers(len(sp['cells'])))]
        mesh.card(root, way, side, s, s * sp.get('wide', .92), cell, lit, rng.random(), min(1., .2 + (root[1] + s * .5) / H * .7), lambda p: unit((p - heart) / np.array([R, H * .7, R]) + UP * .45), sp.get('bend', .12) * rng.uniform(.4, 1.6), .26, sp.get('rows', 1), 2)
    return mesh


def fern(sp, seed):
    """A shuttlecock of arching fronds."""
    rng = np.random.default_rng(seed); mesh = Mesh()
    for k in range(sp['fronds']):
        a = k * 2.39996 + rng.normal(0, .15); d = np.array([math.cos(a), 0, math.sin(a)]); side = np.cross(UP, d); t = k / sp['fronds']
        L = sp['R'] * rng.uniform(.80, 1.12); v = unit(d * lerp(.55, 1.30, t) + UP); p = d * .03 - UP * .03; segs = 5; cell = sp['cells'][k % len(sp['cells'])]; cx, cy = (cell % 2) / 2, (cell // 2) / 2; W = L * sp.get('wide', .62)
        for e in range(segs):
            f0, f1 = e / segs, (e + 1) / segs; v2 = unit(v - UP * .40 * (.5 + f1) + d * .05); q = p + v * L / segs; face = np.cross(side, v); face = face if face[1] > 0 else -face
            ring, uvs = [], []
            for f, b in ((f0, p), (f1, q)):
                for j in (-1, 0, 1): ring.append(b + side * W * .5 * j - face * abs(j) * W * .10); uvs.append((cx + (.5 + j * sp.get('crop', .36)) / 2, cy + (1 - f * .985) / 2))
            n = [unit(face + side * .35 * j + UP * .5) for _ in (0, 1) for j in (-1, 0, 1)]
            c = [[lerp(.42, 1., f ** .6), (k * .37) % 1., f * .8, 1.] for f in (f0, f1) for j in (-1, 0, 1)]
            mesh.add(ring, n, np.tile([*side, 1.], (6, 1)), uvs, c, [0, 3, 1, 1, 3, 4, 1, 4, 2, 2, 4, 5]); p, v = q, v2
    return mesh


def nettles(sp, seed):
    rng = np.random.default_rng(seed); mesh = Mesh()
    for k in range(sp['stems']):
        a = k * 2.39996; p = np.array([math.cos(a), 0, math.sin(a)]) * sp['R'] * math.sqrt((k + .3) / sp['stems']) - UP * .03; way = unit(UP + p * .25 + rng.normal(0, .07, 3)); L = sp['H'] * rng.uniform(.66, 1.08); yaw = rng.uniform(0, 3.14)
        for q in range(2):
            side = np.array([math.cos(yaw + q * 1.57), 0, math.sin(yaw + q * 1.57)])
            mesh.card(p, way, side, L, L * .44, 2, .82, rng.random(), .5, lambda x: unit(UP * .9 + (x - np.array([0, .3, 0])) * .8), .03, 0., 2, 1, crop=(.0, 1.))
    return mesh


def trellis(sp, seed):
    """Vine leaves over the wires of one span."""
    rng = np.random.default_rng(seed); mesh = Mesh()
    for k in range(sp['cards']):
        x = lerp(-1.72, 1.72, (k + .5) / sp['cards']) + rng.normal(0, .06); s = 1 if k % 2 else -1; high = [1.72, 1.34, 1.66][k % 3] + rng.normal(0, .05); S = sp['card'] * rng.uniform(.82, 1.15)
        way = unit(np.array([rng.normal(0, .55), rng.uniform(-1.0, .35), s * rng.uniform(.35, .8)])); side = turn(unit(np.cross(way, [0, 0, s])), way, rng.normal(0, .4))
        mesh.card(np.array([x, high, s * .05]) - way * S * .12, way, side, S, S * .98, int(rng.integers(4)), rng.uniform(.62, 1.), rng.random(), .25, lambda p, s=s: unit(np.array([0, .55, s * .8]) + (p - np.array([x, 1.3, 0])) * .4), .14, .24, 1, 2)
    return mesh


DOME = [(0, .62), (.18, .90), (.40, 1.), (.62, .93), (.82, .68), (1., .26)]
TREES = {
    'oak': (broadleaf, dict(H=11.5, R=4.75, base=.24, env=DOME, clumps=33, clump=1.34, twigs=8, card=.94, lead=.44, girth=.40, gnarl=.62, roots=6, flare=1.0, flare_height=1.2, rise=.45, sweep=.45, start=.20, burr=.06, dense=8.5)),
    'lime': (broadleaf, dict(H=12.5, R=4.0, base=.17, env=[(0, .70), (.16, .96), (.34, 1.), (.58, .86), (.80, .58), (1., .18)], clumps=35, clump=1.26, twigs=8, card=.90, lead=.84, girth=.33, gnarl=.25, roots=6, flare=.9, rise=.75, sweep=.6, start=.45, dense=8.)),
    'birch': (broadleaf, dict(H=13., R=2.95, base=.27, env=[(0, .55), (.20, .92), (.42, 1.), (.66, .80), (.86, .48), (1., .14)], clumps=30, clump=1.02, fill=1.22, twigs=7, card=.98, lead=.94, girth=.175, gnarl=.22, roots=5, flare=.8, flare_height=.8, rise=1.15, sweep=.7, start=.7, droop=.62, bend=.34, upward=.05, dense=8., pipe=2.05, burr=.03)),
    'maple': (broadleaf, dict(H=11.5, R=4.2, base=.22, env=[(0, .66), (.20, .95), (.45, 1.), (.70, .86), (.88, .56), (1., .22)], clumps=33, clump=1.26, twigs=8, card=.94, lead=.62, girth=.32, gnarl=.32, roots=6, flare=.85, rise=.80, sweep=.6, start=.45, dense=8.)),
    'willow': (willow, dict(H=9.6, R=4.0, base=.30, env=[(0, .58), (.30, .95), (.60, 1.), (.84, .74), (1., .30)], clumps=24, clump=1.35, twigs=8, card=.9, lead=.36, girth=.42, gnarl=.55, roots=6, flare=.8, rise=.85, sweep=.7, start=.6)),
    'olive': (broadleaf, dict(H=6.4, R=2.75, base=.26, env=DOME, clumps=27, clump=1.06, twigs=8, card=.74, lead=.34, shell=.9, girth=.31, gnarl=1.35, roots=5, flare=1.1, flare_height=.9, rise=.40, sweep=.35, start=.15, burr=.13, twist=.9, dense=10., limb=.8)),
    'fig': (broadleaf, dict(H=16., R=5.9, base=.47, env=[(0, .60), (.22, .96), (.48, 1.), (.72, .84), (1., .34)], clumps=32, clump=1.62, twigs=8, card=1.12, lead=.60, girth=.44, gnarl=.35, roots=6, flare=2.3, flare_height=2.7, rise=.60, sweep=.5, start=.35, dense=8., dress=lianas)),
    'pine': (broadleaf, dict(H=14., R=3.15, base=.50, env=[(0, .52), (.22, .86), (.50, 1.), (.78, .84), (1., .42)], clumps=21, clump=1.10, twigs=9, card=.86, wide=.86, lead=.93, girth=.25, gnarl=.36, roots=5, flare=.6, flare_height=.8, rise=.25, sweep=.6, start=.05, flat=.52, upward=.55, bend=.02, extra=1, dense=8., low=.9, pipe=2.1)),
    'spruce': (spruce, dict(H=14., R=3.05, base=.05, girth=.23, wide=.80)),
    'cypress': (cypress, dict(H=11.5, R=1.08, base=.045, env=[(0, .55), (.12, .92), (.35, 1.), (.62, .80), (.85, .42), (1., .06)], girth=.17)),
    # Grafted low and pruned open, for gardens and orchards; apple, plum and the like.
    'orchard': (broadleaf, dict(H=3.7, R=1.95, base=.30, env=DOME, clumps=17, clump=.68, twigs=7, card=.56, lead=.40, girth=.115, gnarl=.8, roots=4, flare=.5, flare_height=.35, rise=.55, sweep=.5, start=.35, burr=.09, dense=7., limb=.35)),
    'palm': (palm, dict(H=10.5, R=3.7, girth=.185, wide=1.06)),
}
LOW = {
    'hazel': (bush, 3, dict(H=2.5, R=1.35, stems=13, leaves=4, card=.74, cells=[0], stem=.020, foot=.22, atlas='thicket')),
    'hawthorn': (bush, 3, dict(H=2.3, R=1.25, stems=14, leaves=5, card=.62, cells=[1], stem=.018, foot=.10, arch=.10, atlas='thicket')),
    'rose': (bush, 3, dict(H=1.35, R=1.15, stems=15, leaves=4, card=.56, cells=[2], stem=.010, foot=.16, arch=.42, droop=.12, atlas='thicket')),
    'bilberry': (bush, 3, dict(H=.36, R=.85, stems=30, leaves=2, card=.30, cells=[3], stem=0., foot=.78, arch=.05, bare=.1, atlas='thicket')),
    'juniper': (bush, 3, dict(H=1.9, R=.62, stems=16, leaves=6, card=.52, wide=.70, cells=[0], stem=.012, foot=.18, arch=.16, bare=.05, spread=.30, atlas='heath')),
    'broom': (bush, 3, dict(H=1.4, R=.95, stems=18, leaves=4, card=.58, wide=.62, cells=[1], stem=.009, foot=.16, arch=.12, spread=.28, atlas='heath')),
    'oleander': (bush, 3, dict(H=2.1, R=1.15, stems=14, leaves=5, card=.62, cells=[2], stem=.014, foot=.20, spread=.45, atlas='heath')),
    'sage': (bush, 3, dict(H=.72, R=.62, stems=18, leaves=3, card=.36, wide=.80, cells=[3], stem=.007, foot=.14, spread=.35, atlas='heath')),
    'saltbush': (bush, 3, dict(H=.95, R=.85, stems=16, leaves=4, card=.40, wide=.80, cells=[3], stem=.010, foot=.12, spread=.60, arch=.05, atlas='heath')),
    'broadleaf': (bush, 3, dict(H=1.5, R=1.0, stems=10, leaves=3, card=.86, cells=[3], stem=.012, foot=.12, spread=.45, bend=.30, rows=2, atlas='palm')),
    'fern': (fern, 3, dict(R=.92, fronds=13, cells=[0, 1], wide=.40, crop=.40, atlas='herbs')),
    'palmetto': (fern, 3, dict(R=1.45, fronds=9, cells=[3], wide=.46, crop=.30, atlas='herbs')),
    # Plantations: rows of clipped tea, coffee, young cocoa and vines on wires.
    'tea': (bush, 3, dict(H=.92, R=.86, stems=17, leaves=1, card=.60, cells=[0, 1, 2, 3], stem=0., foot=.62, arch=.02, spread=.5, bare=.62, atlas='fig')),
    'coffee': (bush, 3, dict(H=1.75, R=.78, stems=9, leaves=3, card=.66, cells=[0, 1, 2, 3], stem=0., foot=.10, bare=.16, spread=.5, droop=.1, atlas='fig')),
    'cocoa': (bush, 3, dict(H=3.7, R=1.65, stems=8, leaves=4, card=1.20, cells=[0, 1, 2, 3], stem=.045, foot=.05, arch=.26, bare=.42, spread=.6, droop=.12, atlas='fig')),
    'trellis': (trellis, 3, dict(cards=26, card=.78, atlas='maple')),
    'nettle': (nettles, 2, dict(H=.95, R=.55, stems=15, atlas='herbs')),
}


def level_out(meshes, H):
    """The tallest leaf of the closest tier stands exactly at the height of the species."""
    top = max(float(np.concatenate(meshes[0].v)[:, 1].max()), .01); k = H / top
    for m in meshes: m.v = [a * k for a in m.v]


def main():
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); only = sys.argv[2:]; index = {}
    path = f'{out}/plants.json'
    if os.path.exists(path): index = json.load(open(path))
    def store(name, meshes, more):
        blob = open(f'{out}/{name}.bin', 'wb'); parts = []
        for m in meshes:
            a = m.arrays(); parts.append([len(a[0]), len(a[5])])
            for x in a[:5]: blob.write(x.astype('<f4').tobytes())
            blob.write(a[5].astype('<i4').tobytes())
        index[name] = dict(parts=parts, **more); blob.close()
    for name, (make, sp) in TREES.items():
        if only and name not in only: continue
        flat = []
        for variant in range(5):
            meshes = make(sp, 1000 + 97 * variant + sum(map(ord, name))); level_out(meshes, sp['H']); flat += meshes
        store(name, flat, dict(height=sp['H'], tree=True))
        size = np.concatenate(flat[0].v); print(name, 'tris', [[m.tris() for m in flat[v * 4:v * 4 + 4]] for v in range(5)], 'box %.1f %.1f' % (np.ptp(size[:, 0]), np.ptp(size[:, 2])), flush=True)
    for name, (make, count, sp) in LOW.items():
        if only and name not in only: continue
        meshes = [make(sp, 300 + 41 * k + sum(map(ord, name))) for k in range(count)]
        store(name, meshes, dict(atlas=sp['atlas'], tree=False)); print(name, 'tris', [m.tris() for m in meshes], flush=True)
    json.dump(index, open(path, 'w'))


if __name__ == '__main__': main()
