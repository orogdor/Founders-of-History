"""Small parts of the heritage houses that appear when the camera comes near.

    python3 tools/heritage/build_fittings.py assets/heritage/fittings.glb

Every part is modelled once and drawn many times. Metres, Y up in the game.
Local axes in the game: X along, Y up, Z away from the wall.
UVs are metres; the game divides them by the repeat of the covering.
"""
import sys, math, random
import bpy, bmesh
from mathutils import Vector, Matrix, noise

bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(77)


def finish(name, bm, bevel=0., seg=1, smooth=38):
    """Box-projected UVs in metres, worn edges and an export-ready object."""
    if bevel > 0:
        edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(34)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=seg, affect='EDGES', profile=.6, clamp_overlap=True)
    bm.normal_update()
    uv = bm.loops.layers.uv.new('UV')
    for f in bm.faces:
        n = f.normal
        a = max(range(3), key=lambda k: abs(n[k]))
        for l in f.loops:
            c = l.vert.co
            l[uv].uv = {0: (c.y, 1 - c.z), 1: (c.x, 1 - c.z), 2: (c.x, 1 - c.y)}[a]
        f.smooth = True
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.set_sharp_from_angle(angle=math.radians(smooth))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    print(f'{name:12s} {sum(len(p.vertices) - 2 for p in me.polygons)} triangles')
    return ob


# Build in game axes, then turn: Blender is Z up, glTF turns it back.
def G(x, y, z):
    return Vector((x, -z, y))


def box(bm, c, s, turn=None):
    m = bmesh.ops.create_cube(bm, size=1.)['verts']
    for v in m:
        p = Vector((v.co.x * s[0], v.co.y * s[2], v.co.z * s[1]))
        if turn: p = turn @ p
        v.co = p + G(*c)
    return m


def rod(bm, path, radius, sides=8, closed=False, cap=True):
    """Tube along points in game axes; radius may vary along it."""
    pts = [G(*p) for p in path]
    rings = []
    n = len(pts)
    ref = None
    for i, p in enumerate(pts):
        a, b = pts[i - 1] if i or closed else p, pts[(i + 1) % n] if i < n - 1 or closed else p
        d = (b - a).normalized()
        if ref is None: ref = d.orthogonal().normalized()
        ref = (ref - d * ref.dot(d)).normalized()
        s = d.cross(ref)
        r = radius[i] if isinstance(radius, (list, tuple)) else radius
        rings.append([bm.verts.new(p + (ref * math.cos(t) + s * math.sin(t)) * r) for t in (math.tau * k / sides for k in range(sides))])
    for i in range(n if closed else n - 1):
        q, w = rings[i], rings[(i + 1) % n]
        for k in range(sides): bm.faces.new([q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k]])
    if cap and not closed:
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])


def lathe(bm, profile, sides, axis='z', at=(0, 0, 0)):
    """Profile of (radius, distance) about an axis through `at`."""
    rings = []
    for r, h in profile:
        ring = []
        for k in range(sides):
            a = math.tau * k / sides
            c, s = math.cos(a) * r, math.sin(a) * r
            p = {'z': (c, s, h), 'y': (c, h, -s), 'x': (h, c, s)}[axis]
            ring.append(bm.verts.new(G(p[0] + at[0], p[1] + at[1], p[2] + at[2])) if r > 1e-5 or not ring else ring[0])
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            f = [rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]]
            f = list(dict.fromkeys(f))
            if len(f) > 2:
                try: bm.faces.new(f)
                except ValueError: pass


def fix(bm):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


# ---------------------------------------------------------------- timber
bm = bmesh.new()  # draw-bored oak peg, cut by hand
lathe(bm, [(.0165, -.01), (.0165, .016), (.013, .024), (0, .026)], 7)
fix(bm); finish('peg', bm)

bm = bmesh.new()  # three turns of withy round a joint
for k in range(4):
    y = (k - 1.5) * .026
    n = 14
    rod(bm, [(math.cos(math.tau * i / n) * .104, y + .010 * math.sin(math.tau * i / n + k), math.sin(math.tau * i / n) * .104) for i in range(n)], .0125, 6, True)
rod(bm, [(.03, .05, .10), (.0, .0, .118), (-.035, -.06, .112), (-.05, -.13, .118)], [.012, .013, .011, .007], 6)
fix(bm); finish('lash', bm)

bm = bmesh.new()  # moulded bracket below a jetty: a curved solid with a scroll
n = 9
prof = [(0., 0.), (.62, 0.), (.62, -.07)] + [(.58 - .50 * math.sin(i / n * math.pi / 2), -.09 - .58 * (1 - math.cos(i / n * math.pi / 2))) for i in range(n + 1)] + [(.07, -.80), (0., -.80)]
for s in (0, 1):
    pass
a = [bm.verts.new(G(-.065, y, z)) for z, y in prof]
b = [bm.verts.new(G(.065, y, z)) for z, y in prof]
bm.faces.new(a); bm.faces.new(b[::-1])
for i in range(len(prof)): bm.faces.new([a[i], b[i], b[(i + 1) % len(prof)], a[(i + 1) % len(prof)]])
lathe(bm, [(0, -.078), (.052, -.078), (.052, .078), (0, .078)], 14, 'x', (0, -.70, .075))
lathe(bm, [(0, -.075), (.035, -.075), (.035, .075), (0, .075)], 12, 'x', (0, -.085, .57))
fix(bm); finish('bracket', bm, .008)

bm = bmesh.new()  # carved run of leaf and rope for a bressummer, one half metre
rod(bm, [(-.25 + .5 * i / 24, .045 + .0 * i, .0) for i in range(25)], [.018 + .006 * abs(math.sin(i * math.pi / 2)) for i in range(25)], 7)
for i in range(4):
    x = -.1875 + i * .125
    for sgn in (-1, 1):
        t = Matrix.Rotation(sgn * .62, 3, 'Y')
        vs = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.)['verts']
        for v in vs: v.co = t @ Vector((v.co.x * .020, v.co.y * .012, v.co.z * .052)) + G(x + sgn * .026, -.030, .0)
    lathe(bm, [(0, -.004), (.013, -.002), (.013, .010), (0, .016)], 8, 'z', (x + .0625, -.030, 0))
fix(bm); finish('carving', bm)

# ------------------------------------------------------------------ iron
bm = bmesh.new()  # rose-headed clout nail
lathe(bm, [(.0135, -.002), (.0125, .004), (.006, .0085), (0, .0095)], 6)
fix(bm); finish('nail', bm, smooth=20)

bm = bmesh.new()  # domed door stud on a square washer
box(bm, (0, 0, .002), (.044, .044, .004), Matrix.Rotation(math.pi / 4, 3, 'Y'))
lathe(bm, [(.019, .003), (.017, .011), (.010, .017), (0, .019)], 9)
fix(bm); finish('stud', bm)

bm = bmesh.new()  # strap hinge one metre long, split into two curls, with nails and pintle
strap = [(0, .031), (.10, .030), (.45, .025), (.80, .019), (.86, .017)]
a = [bm.verts.new(G(x, h, .010)) for x, h in strap] + [bm.verts.new(G(x, -h, .010)) for x, h in strap[::-1]]
b = [bm.verts.new(v.co + G(0, 0, -.010)) for v in a]
bm.faces.new(a[::-1]); bm.faces.new(b)
for i in range(len(a)): bm.faces.new([a[i], b[i], b[(i + 1) % len(a)], a[(i + 1) % len(a)]])
for sgn in (-1, 1):
    pts = []
    for i in range(15):
        t = i / 14
        ang = t * 4.4
        rr = .058 * (1 - t * .62)
        pts.append((.86 + .034 + math.sin(ang) * rr, sgn * (.012 + .058 - math.cos(ang) * rr), .006))
    rod(bm, pts, [.0085 - .004 * i / 14 for i in range(15)], 6)
rod(bm, [(.86, 0, .006), (.93, 0, .007), (.985, 0, .006), (1.0, 0, .004)], [.012, .010, .013, .002], 6)
lathe(bm, [(0, -.055), (.016, -.055), (.016, .055), (0, .055)], 10, 'y', (-.012, 0, .008))
lathe(bm, [(0, .055), (.020, .058), (.014, .070), (0, .076)], 10, 'y', (-.012, 0, .008))
for x in (.07, .27, .48, .70): lathe(bm, [(.013, .009), (.012, .014), (.005, .018), (0, .0185)], 7, 'z', (x, 0, 0))
fix(bm); finish('hinge', bm)

bm = bmesh.new()  # ring handle on a pierced plate
lathe(bm, [(.052, 0), (.050, .005), (.030, .007), (.022, .016), (0, .020)], 16)
for k in range(6):
    a = k * math.tau / 6
    lathe(bm, [(.0065, .004), (.005, .010), (0, .011)], 6, 'z', (math.cos(a) * .041, math.sin(a) * .041, 0))
n = 22
rod(bm, [(math.sin(math.tau * i / n) * .055, -.050 - math.cos(math.tau * i / n) * -.055 - .008, .022 + .006 * math.cos(math.tau * i / n)) for i in range(n)], [.0068 + .0022 * (i % 2) for i in range(n)], 7, True)
rod(bm, [(-.014, .006, .016), (0, .008, .030), (.014, .006, .016)], .006, 6)
fix(bm); finish('ring', bm)

bm = bmesh.new()  # key plate and drop latch
box(bm, (0, 0, .002), (.074, .135, .004))
box(bm, (0, -.02, .0045), (.010, .036, .002))
lathe(bm, [(.0095, .004), (.0095, .0056), (0, .0056)], 10, 'z', (0, .006, 0))
for x in (-.028, .028):
    for y in (-.056, .056): lathe(bm, [(.006, .004), (.004, .008), (0, .009)], 6, 'z', (x, y, 0))
rod(bm, [(-.02, .105, .012), (.05, .105, .014), (.13, .100, .012), (.155, .108, .008)], [.007, .008, .007, .004], 6)
fix(bm); finish('latch', bm, .001)

bm = bmesh.new()  # wall anchor: iron cramp shaped like an S
pts = [(.075 * math.sin(t * 5.2) * (1 - .25 * abs(t)), t * .27, .012) for t in [i / 16 for i in range(-16, 17)]]
rod(bm, pts, [.008 + .007 * (1 - abs(i / 16)) for i in range(-16, 17)], 7)
lathe(bm, [(.030, .0), (.028, .016), (.012, .026), (0, .027)], 8)
fix(bm); finish('anchor', bm)


# ----------------------------------------------------------------- stone
def boulder(name, sx, sy, sz, seed, rough=.22, sub=3):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.)
    # A few flat splits give a quarried shape, noise wears it down.
    r = random.Random(seed)
    cuts = [(Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))).normalized(), r.uniform(.62, .86)) for _ in range(9)]
    for v in bm.verts:
        p = v.co.copy()
        for n, d in cuts:
            k = p.dot(n)
            if k > d: p -= n * (k - d) * .92
        p *= 1 + noise.noise(p * 2.1 + Vector((seed, 0, 0))) * rough + noise.noise(p * 6 + Vector((0, seed, 0))) * rough * .22
        v.co = G(p.x * sx, p.z * sy, p.y * sz)
    # The wall hides the back.
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(-v.co.y < -.35 * sz for v in f.verts)], context='FACES')
    finish(name, bm, smooth=48)


boulder('stone_a', .125, .085, .060, 3)
boulder('stone_b', .165, .095, .055, 8)
boulder('stone_c', .085, .075, .060, 21)
boulder('foot', .230, .150, .170, 34, .26)


# ---------------------------------------------------------------- covers
def tile(name, w, h, t, curve=0., chip=(0, 0), split=0., holes=0, cols=5, rows=4, seed=1):
    """A single piece lying in the XY plane, lower edge at y=0, face to +Z."""
    r = random.Random(seed)
    bm = bmesh.new()
    top, bot = [], []
    for j in range(rows + 1):
        a, b = [], []
        for i in range(cols + 1):
            u, q = i / cols, j / rows
            x = (u - .5) * w + (r.uniform(-1, 1) * w * .012 if 0 < i < cols else r.uniform(-1, 1) * w * .015)
            y = q * h + (r.uniform(-1, 1) * h * .012 if j == 0 else 0)
            if j == 0 and chip[0] and u < chip[0]: y += chip[1] * (1 - u / chip[0]) + r.uniform(0, .008)
            z = curve * math.sin(u * math.pi) + r.uniform(-1, 1) * t * .10 + split * (abs(u - .5) * 2) ** 2 * (1 - q) ** 2
            a.append(bm.verts.new(G(x, y, z + t))); b.append(bm.verts.new(G(x, y, z)))
        top.append(a); bot.append(b)
    for j in range(rows):
        for i in range(cols):
            bm.faces.new([top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i]])
            bm.faces.new([bot[j][i], bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1]])
    rim = [(0, i) for i in range(cols)] + [(j, cols) for j in range(rows)] + [(rows, cols - i) for i in range(cols)] + [(rows - j, 0) for j in range(rows)]
    for k in range(len(rim)):
        (j0, i0), (j1, i1) = rim[k], rim[(k + 1) % len(rim)]
        bm.faces.new([top[j0][i0], bot[j0][i0], bot[j1][i1], top[j1][i1]])
    fix(bm)
    ob = finish(name, bm, t * .22)


tile('clay_a', .163, .27, .014, .007, seed=2)
tile('clay_b', .163, .27, .014, .009, (.42, .035), seed=5)
tile('shake_a', .145, .30, .015, 0., (.3, .012), .010, seed=7)
tile('shake_b', .118, .30, .014, 0., (.55, .028), -.006, seed=11)
tile('slate_a', .190, .26, .008, 0., (.2, .02), seed=13)
tile('slab_a', .275, .36, .030, 0., (.35, .03), seed=17)

bm = bmesh.new()  # half-round ridge tile with a rolled collar
n, prof = 12, [(0., .118), (.30, .110), (.302, .126), (.345, .126), (.35, .118)]
grid = []
for x, r in prof:
    grid.append([bm.verts.new(G(x - .175, math.sin(math.pi * k / n) * r, math.cos(math.pi * k / n) * r)) for k in range(n + 1)])
for i in range(len(prof) - 1):
    for k in range(n): bm.faces.new([grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
ext = bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=.013)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish('ridge', bm)

bm = bmesh.new()  # antefix: palmette closing a row of Roman cover tiles
box(bm, (0, -.045, .010), (.165, .036, .024))
for k in range(-3, 4):
    a = k * .42
    d = Vector((math.sin(a), math.cos(a)))
    ln = .118 - abs(k) * .012
    rod(bm, [(d.x * ln * t, -.03 + d.y * ln * t, .012 + .010 * math.sin(t * 3)) for t in (0, .35, .7, .95, 1.05)], [.010, .013, .019, .014, .004], 6)
for sgn in (-1, 1):
    rod(bm, [(sgn * (.052 + .024 * math.cos(t)), -.022 + .024 * math.sin(t), .016) for t in [i * .62 for i in range(9)]], .0075, 6)
lathe(bm, [(.020, .006), (.017, .022), (0, .028)], 10, 'z', (0, -.012, 0))
fix(bm); finish('antefix', bm)

for name, seed, many in (('tuft_a', 5, 22), ('tuft_b', 9, 18)):  # butts of straw hanging from an eave
    r = random.Random(seed)
    bm = bmesh.new()
    for i in range(many):
        x = (i / (many - 1) - .5) * .17 + r.uniform(-.008, .008)
        z = r.uniform(-.075, .055)
        ln = r.uniform(.10, .20)
        out = r.uniform(-.02, .05)
        side = r.uniform(-.035, .035)
        rod(bm, [(x - side * .3, .10, z - .05), (x, .0, z), (x + side, -ln * .55, z + out * .3)], [.0042, .0044, .0032], 3, cap=False)
    bm.normal_update()
    finish(name, bm, smooth=80)

# ------------------------------------------------------------- ox skull
bm = bmesh.new()
# height, half width, front, back
shape = [(.20, .075, .07, .0), (.185, .115, .10, .0), (.15, .125, .125, .0), (.10, .112, .135, .0), (.06, .118, .132, .0), (.02, .128, .125, .0),
         (-.02, .118, .122, .0), (-.06, .094, .120, .0), (-.12, .074, .116, .0), (-.18, .062, .108, .0), (-.24, .056, .098, .0),
         (-.30, .058, .086, .0), (-.34, .056, .072, .0), (-.365, .040, .05, .0)]
rows, N = [], 28
fine = []
for i in range(len(shape) - 1):
    for k in range(3): fine.append([shape[i][q] + (shape[i + 1][q] - shape[i][q]) * k / 3 for q in range(4)])
fine.append(shape[-1])
for y, w, f, b in fine:
    ring = []
    for k in range(N + 1):
        a = math.pi * k / N
        x, z = math.cos(a), math.sin(a)
        px, pz = w * math.copysign(abs(x) ** .8, x), b + f * z ** .75
        # Eye sockets, nasal opening, the seam between the nasal bones.
        eye = math.exp(-((abs(px) - w * .80) / .030) ** 2 - ((y - .035) / .030) ** 2)
        nose = math.exp(-((abs(px) - .017) / .013) ** 2 - ((y + .285) / .045) ** 2)
        brow = math.exp(-((abs(px) - w * .66) / .03) ** 2 - ((y - .080) / .018) ** 2)
        seam = math.exp(-(px / .004) ** 2) * (1 if y < .1 else 0)
        pz += -.062 * eye - .055 * nose + .012 * brow - .003 * seam + .004 * noise.noise(Vector((px * 30, y * 30, 3)))
        px *= 1 - .22 * eye
        ring.append(bm.verts.new(G(px, y, max(pz, 0))))
    rows.append(ring)
for a, b in zip(rows, rows[1:]):
    for k in range(N): bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
for s in (-1, 1):
    path, rad = [], []
    for k in range(15):
        t = k / 14
        path.append((s * (.09 + .52 * math.sin(t * 1.75)), .155 + .02 * math.sin(t * 9) * (1 - t) - .05 * math.sin(t * math.pi) + .46 * t ** 2.1, .045 + .16 * math.sin(t * 2.2)))
        rad.append(.047 * (1 - t) ** .75 + .003 + .0022 * (k % 2) * (1 - t))
    rod(bm, path, rad, 12)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish('skull', bm, smooth=70)

# ------------------------------------------------------------------ green
for name, seed in (('ivy_a', 3), ('ivy_b', 12)):
    r = random.Random(seed)
    bm = bmesh.new()
    stem = [(0, -.14, .006)]
    for i in range(6): stem.append((stem[-1][0] + r.uniform(-.03, .03), stem[-1][1] + .05, .010 + r.uniform(0, .01)))
    rod(bm, stem, [.004] * 6 + [.0015], 4)
    for i in range(13):
        c = stem[r.randrange(len(stem))]
        x, y, z = c[0] + r.uniform(-.085, .085), c[1] + r.uniform(-.04, .04), r.uniform(.018, .058)
        s = r.uniform(.030, .052)
        turn, dip = r.uniform(-.9, .9) + math.pi, r.uniform(-.55, .15)
        lobes = [(0, 1.0), (.30, .42), (.92, .52), (.50, .02), (.62, -.55), (0, -.32), (-.62, -.55), (-.50, .02), (-.92, .52), (-.30, .42)]
        mid = bm.verts.new(G(x, y, z + s * .10))
        ring = []
        for lx, ly in lobes:
            px, py = lx * math.cos(turn) - ly * math.sin(turn), lx * math.sin(turn) + ly * math.cos(turn)
            ring.append(bm.verts.new(G(x + px * s, y + py * s, z + dip * py * s - abs(lx) * s * .18)))
        for k in range(len(ring)):
            bm.faces.new([mid, ring[k], ring[(k + 1) % len(ring)]])
    finish(name, bm, smooth=60)

bpy.ops.export_scene.gltf(filepath=sys.argv[1], export_format='GLB', export_materials='NONE', export_yup=True, export_normals=True, export_texcoords=True, export_animations=False)
