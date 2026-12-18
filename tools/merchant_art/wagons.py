"""Freight vehicles and axle pairs. Each axle's local X axis is its rotation axis."""

from math import cos, pi, sin, tau

from workshop import (
    BLACK,
    BRIGHT,
    DARK,
    FLAG,
    GLASS,
    GOLD,
    INK,
    IRON,
    LINEN,
    OAK,
    PLANK,
    RED,
    ROPE,
    TEAL,
    WHITE,
    Part,
    shade,
)


def axle(age, number, z, r, gauge):
    m = Part("Axle" + str(number), (0, r, z))
    motor = age >= 5
    w = 0.216 if motor else 0.099

    def ring(x, a, b, c, width=w, n=20):
        rings = []
        for j in range(n):
            t = tau * j / n
            rings.append(
                [
                    m.vertex((x + dx * width, cos(t) * k, sin(t) * k), shade(c, l))
                    for dx, k, l in [(-0.5, a, 0.71), (-0.5, b, 0.98), (0.5, b, 0.96), (0.5, a, 0.83)]
                ]
            )
        m.skin(rings + [rings[0]], False, False)

    for s in (-1, 1):
        x = gauge * s
        ring(x, r * (0.58 if motor else 0.853), r, BLACK if motor else DARK if age == 1 else IRON)
        if age == 1:
            m.path([(x - 0.043, 0, 0), (x + 0.043, 0, 0)], r * 0.91, PLANK, 18)
            for k in (-1, 1):
                m.box((x + s * 0.05, 0.29 * k * r, 0), (0.026, r * 0.129, r * 1.629), OAK, 0)
        elif age == 6:
            m.path([(x - 0.121, 0, 0), (x + 0.121, 0, 0)], r * 0.64, "a9adb0", 16)
            ring(x + s * 0.122, r * 0.486, r * 0.572, WHITE, 0.027)
            for i in range(8):
                m.path(
                    [
                        (x + s * 0.114, r * 0.374 * cos(i * pi / 4), r * 0.374 * sin(i * pi / 4)),
                        (x + s * 0.137, r * 0.374 * cos(i * pi / 4), r * 0.374 * sin(i * pi / 4)),
                    ],
                    0.031,
                    INK,
                    7,
                )
        else:
            tint = [OAK, OAK, RED, PLANK, "914229", "a9371e"][age]
            ring(x, r * (0.545 if motor else 0.777), r * (0.672 if motor else 0.949), tint, w * 1.15)
            spokes = [0, 0, 8, 10, 12, 10][age]
            for i in range(spokes):
                t = i * tau / spokes
                m.path(
                    [
                        (x, 0, 0),
                        (x, cos(t) * r * 0.57, sin(t) * r * 0.57),
                        (x, cos(t) * r * 0.874, sin(t) * r * 0.874),
                    ],
                    [0.042, 0.033, 0.026],
                    tint,
                    6,
                )
        m.path(
            [(x - s * w, 0, 0), (x, 0, 0), (x + s * (w * 0.64 + 0.054), 0, 0)],
            [0.083, 0.129, 0.087],
            IRON if motor else OAK,
            10,
        )
        m.path(
            [(x + s * (w * 0.64 + 0.044), 0, 0), (x + s * (w * 0.64 + 0.075), 0, 0)],
            0.071,
            GOLD if age < 6 else INK,
            10,
        )
    return m


def travois(m, cargo):
    for s in (-1, 1):
        x = 0.481 * s
        m.path(
            [
                (x, 0.077, -1.69),
                (x, 0.065, -1.18),
                (x, 0.113, 0.215),
                (0.36 * s, 0.52, 1.04),
                (0.289 * s, 0.789, 1.57),
            ],
            [0.053, 0.076, 0.064, 0.043, 0.039],
            OAK,
            9,
        )
        m.path([(x, 0.297, -1.123), (x, 0.337, 0.127), (0.357 * s, 0.536, 1.035)], 0.043, PLANK, 7)
        for z in (-1.09, -0.527, 0.044):
            m.beam((x, 0.06, z), (x, 0.412, z), 0.03, DARK, True)
            for h in (0.28, 0.32, 0.36):
                m.path([(x, h, z), (x, h + 0.021, z)], 0.053, ROPE, 7)
    for i in range(10):
        m.beam(
            (-0.563, 0.158, -1.189 + 0.134 * i),
            (0.563, 0.158, -1.189 + 0.134 * i),
            0.071,
            shade(PLANK, 0.84 + i % 3 * 0.073),
            True,
        )
    m.beam((-0.312, 0.77, 1.49), (0.312, 0.77, 1.49), 0.035, OAK, True)
    for s in (-1, 1):
        # Lash both poles to a waist strap so the carrier's hands remain free.
        m.path(
            [
                (s * 0.264, 0.779, 1.515),
                (s * 0.184, 0.914, 1.706),
                (s * 0.159, 0.963, 1.825),
                (s * 0.095, 0.958, 1.923),
                (0, 0.953, 1.945),
            ],
            [0.023, 0.02, 0.026, 0.025, 0.024],
            DARK,
            7,
        )
        m.path([(s * 0.238, 0.77, 1.49), (s * 0.282, 0.77, 1.49)], 0.049, ROPE, 7)
        cargo.bale((s * 0.214, 0.201, -0.857), 0.463, LINEN)
        cargo.bale((s * 0.214, 0.201, -0.292), 0.507, "be874b")
        cargo.path(
            [
                (s * 0.474, 0.201, -1.031),
                (s * 0.241, 0.588, -0.796),
                (-s * 0.233, 0.621, -0.317),
                (-s * 0.481, 0.221, -0.173),
            ],
            0.022,
            ROPE,
            6,
        )
    cargo.oval((0, 0.533, -0.566), (0.331, 0.151, 0.209), "90502d", 10, 5)


def arch(m, z, base, height, w):
    return [(w * cos(pi * i / 12), base + height * sin(pi * i / 12), z) for i in range(13)]


def hood(m, age, low, high, w, from_z, to_z):
    n = 7 if age == 4 else 5
    for i in range(n + 1):
        z = from_z + (to_z - from_z) * i / n
        m.path(arch(m, z, low, high, w), 0.038, OAK, 6)
        if i == n:
            continue
        rows = []
        for j in range(6):
            t = j / 5
            k = 0.985 + 0.047 * sin(t * pi)
            rows.append(arch(m, z + t * (to_z - from_z) / n, low, high * k, w * k))
        for j in range(12):
            c = FLAG if i == 1 or (i == n - 2 and age == 4) else LINEN if age != 3 else "d5b67b"
            m.wall(
                [(row[j], row[j + 1]) for row in rows],
                shade(c, 1 - 0.118 * abs(j - 5.5) / 6),
                (0, -0.013, 0.003 if j == 0 else -0.003),
            )
    for s in (-1, 1):
        m.box(
            (s * w, low - 0.056, (from_z + to_z) / 2),
            (0.054, 0.124, to_z - from_z),
            TEAL if age == 3 else RED,
        )
        for i in range(n):
            z = from_z + (i + 0.5) * (to_z - from_z) / n
            m.line((s * w, low, z - 0.119), (s * (w + 0.037), low - 0.246, z), 0.009, 0.014)
            m.line((s * w, low, z + 0.119), (s * (w + 0.037), low - 0.246, z), 0.009, 0.014)


def cart(m, cargo, age, axles):
    half = [0, 1.015, 1.235, 1.106, 1.466][age]
    w = [0, 0.642, 0.68, 0.67, 0.794][age]
    top = [0, 0.741, 0.783, 0.881, 0.883][age]
    tail = -half - 0.293
    fore = half - 0.293
    mid = -0.293
    rail = [DARK, "a9522d", "973b2d", TEAL, "852d24"][age]
    for i, (z, r) in enumerate(axles):
        m.beam((-0.85, r, z), (0.85, r, z), 0.082, IRON if age >= 2 else OAK, True)
        for s in (-1, 1):
            m.box((s * 0.46, (r + top) * 0.5, z), (0.187, top - r, 0.287), DARK)
    for i in range(8):
        m.box(
            ((i - 3.5) * w / 4, top - 0.071, mid),
            (w * 0.248, 0.127, 2 * half),
            shade(PLANK, 0.89 + 0.1 * (i % 3)),
        )
    for s in (-1, 1):
        m.box((s * (w - 0.142), top - 0.18, mid), (0.121, 0.173, half * 2.08), DARK)
        # Shafts flank the ox or horse. The neck yoke is transverse to travel.
        x = 0.468 if age < 3 else 0.393
        z0 = 2.61 if age < 4 else 3.065
        m.path(
            [
                (s * 0.481, top - 0.122, mid),
                (s * 0.481, top - 0.098, fore),
                (s * x, 1.021, z0),
                (s * x, 0.968, z0 + 0.195),
            ],
            [0.072, 0.066, 0.048, 0.032],
            OAK,
            8,
        )
        m.beam((s * x, 1.022, z0), (s * 0.333, 1.493 if age >= 3 else 1.313, z0 + 0.088), 0.036, DARK, True)
        for z in [tail + 0.055, mid, fore - 0.055]:
            m.box((s * w, top + 0.248, z), (0.077, 0.686, 0.089), DARK)
            m.box((s * w, top + 0.595, z), (0.087, 0.051, 0.098), GOLD)
        for j in range(3):
            m.box(
                (s * (w - 0.039), top + 0.082 + j * 0.169, mid),
                (0.072, 0.114 if age == 2 else 0.153, half * 1.99),
                [PLANK, OAK, rail][j],
            )
        m.box((s * w, top + 0.506, mid), (0.089, 0.078, half * 2.059), BRIGHT)
        for z in (tail, fore):
            m.box((s * w * 0.655, top + 0.164, z + 0.05 * (1 if z > 0 else -1)), (0.072, 0.32, 0.035), IRON)
        if age == 1:
            for j in range(15):
                z = tail + 0.108 + 0.13 * j
                m.beam((s * w, top + 0.169, z), (s * w, top + 0.391, z + 0.076), 0.021, ROPE, True)
        if age >= 3:
            # Sideboard badge and two lamps outside the awning.
            m.box((s * (w + 0.053), top + 0.331, fore - 0.25), (0.068, 0.27, 0.25), IRON)
            m.box((s * (w + 0.102), top + 0.36, fore - 0.25), (0.073, 0.16, 0.164), "ffc954")
            m.box((s * (w + 0.106), top + 0.466, fore - 0.25), (0.103, 0.057, 0.225), GOLD)
    for z in (tail, fore):
        m.box((0, top + 0.158, z), (w * 2, 0.308, 0.085), PLANK)
        m.box((0, top + 0.321, z), (w * 2, 0.056, 0.091), rail)
    m.beam(
        (-0.516, 1.309 if age < 3 else 1.5, z0 + 0.087),
        (0.516, 1.309 if age < 3 else 1.5, z0 + 0.087),
        0.065,
        PLANK if age < 3 else DARK,
        True,
    )
    if age >= 3:
        hood(m, age, top + 0.517, 0.66 if age == 3 else 0.791, w, tail + 0.046, fore - 0.329)
        for s in (-1, 1):
            cargo.cask((s * 0.307, top, tail + 0.39), 0.692)
            cargo.crate((s * 0.305, top, fore - 0.43), 0.529)
        if age == 4:
            cargo.bale((0, top, mid), 0.59, "bd653d")
            m.box((0, top + 0.412, fore - 0.106), (1.415, 0.14, 0.338), OAK)
    elif age == 2:
        for i in range(4):
            for s in (-1, 1):
                cargo.cask((s * 0.299, top, tail + 0.33 + i * 0.592), 0.892 + 0.054 * cos(i * 4), True)
        for i in range(3):
            cargo.line(
                (-0.68, top + 0.57, tail + 0.557 + i * 0.58),
                (0.68, top + 0.57, tail + 0.557 + i * 0.58),
                0.028,
                0.018,
            )
    else:
        for s in (-1, 1):
            cargo.cask((s * 0.286, top, tail + 0.431), 0.954, True)
            cargo.bale((s * 0.28, top, fore - 0.456), 0.603)
        cargo.bale((0, top + 0.362, fore - 0.525), 0.714, ROPE)
        cargo.path(
            [
                (-0.643, top + 0.303, fore - 0.493),
                (0, top + 0.958, fore - 0.507),
                (0.657, top + 0.303, fore - 0.493),
            ],
            0.022,
            DARK,
        )


def lorry(m, cargo, age, axles):
    old = age == 5
    c = "294c43" if old else "287189"
    length = 5.96 if old else 7.735
    tail = -length * 0.5
    front = -tail
    w = 1.008 if old else 1.176
    floor = 1.028 if old else 1.134
    end = 0.671 if old else 1.61
    zc = (tail + end) * 0.5
    m.box((0, 0.724, 0), (1.662, 0.284, length), INK)
    m.box((0, floor - 0.099, zc), (2 * w, 0.198, end - tail), OAK if old else IRON)
    for z, r in axles:
        m.beam((-1.0, r, z), (1.0, r, z), 0.082, IRON, True)
    for s in (-1, 1):
        m.box((w * s, 0.627, front), (0.19, 0.132, 0.209), IRON)
        m.box((s * 0.761, 0.739, tail), (0.26, 0.177, 0.084), "d83d27")
        m.box((s * w, 0.68, -0.231), (0.206, 0.269, 1.276), IRON)
        m.box((s * w, 0.883, zc), (0.056, 0.067, end - tail), GOLD)
    if old:
        # Steam wagon with a riveted external boiler and coal bunker.
        for s in (-1, 1):
            for j in range(4):
                m.box(
                    (w * s, 1.117 + 0.176 * j, zc), (0.108, 0.151, end - tail), shade(OAK, 1.0 + 0.129 * j)
                )
            for j in range(5):
                m.box((s * (w + 0.06), 1.351, tail + 0.08 + j * 0.843), (0.08, 0.781, 0.101), c)
            for z in (0.851, 1.677):
                m.beam((s * 0.939, 0.927, z), (s * 0.939, 2.673, z), 0.072, c)
            m.box((s * 0.906, 1.396, 1.237), (0.091, 1.001, 1.0), c)
            m.box((s * 0.84, 1.1, 2.71), (0.359, 0.271, 0.259), IRON)
            m.box((s * 0.84, 1.12, 2.85), (0.207, 0.182, 0.075), "ffd875")
        for z in (2.0, 2.34, 2.68):
            m.path([(0, 1.416, z), (0, 1.416, z + 0.066)], 0.542, GOLD, 16)
        m.box((0, 2.73, 1.271), (2.213, 0.154, 1.557), c)
        m.box((0, 1.746, 0.829), (1.807, 1.556, 0.154), c)
        m.box((0, 2.177, 0.724), (1.545, 0.471, 0.061), GLASS)
        m.path([(0, 1.417, 1.648), (0, 1.417, 2.884)], 0.506, INK, 20)
        m.path([(0, 1.417, 2.882), (0, 1.417, 2.98)], 0.41, IRON, 18)
        m.path(
            [(0, 1.81, 2.524), (0, 2.191, 2.524), (0, 2.822, 2.524), (0, 2.948, 2.524)],
            [0.255, 0.165, 0.161, 0.218],
            BLACK,
            12,
        )
        m.path([(0, 2.746, 2.524), (0, 2.823, 2.524)], 0.18, GOLD, 14)
        for j in range(3):
            for s in (-1, 1):
                if j % 2:
                    cargo.crate((s * 0.469, floor, tail + 0.64 + j * 1.1), 0.864)
                else:
                    cargo.cask((s * 0.472, floor, tail + 0.64 + j * 1.1), 1.135)
        m.box((0, 1.376, tail), (1.963, 0.699, 0.109), c)
    else:
        m.box((0, 1.786, 2.781), (w * 2, 1.995, 1.962), c)
        m.box((0, 2.838, 2.674), (w * 1.989, 0.412, 1.664), WHITE)
        m.box((0, 2.292, 3.719), (2.122, 0.809, 0.116), GLASS, lean=0.115)
        m.box((0, 1.305, 3.806), (1.612, 0.913, 0.155), INK)
        for i in range(5):
            m.box((0, 0.981 + 0.142 * i, 3.894), (1.408, 0.036, 0.027), "98afaf", 0)
        m.box((0, 0.716, 3.824), (2.39, 0.273, 0.304), IRON)
        for s in (-1, 1):
            m.box((s * 1.182, 2.286, 2.985), (0.064, 0.751, 1.204), GLASS)
            m.box((s * 1.272, 2.214, 3.553), (0.147, 0.451, 0.19), INK)
            m.box((s * 1.004, 1.14, 3.792), (0.291, 0.261, 0.146), "ffecac")
            m.box((s * 1.175, 1.84, 2.81), (0.065, 0.092, 1.91), WHITE)
        container(cargo, (0, floor, zc), w * 1.91, 2.307, end - tail - 0.13, FLAG)


def container(m, p, w, h, length, c):
    x, y, z = p
    m.box((x, y + h * 0.5, z), (w, h, length), c)
    for s in (-1, 1):
        for i in range(14):
            m.box(
                (x + s * 0.5 * w, y + h * 0.5, z + length * (i / 14 - 0.463)),
                (0.046, h * 0.916, 0.063),
                shade(c, 0.72),
                0,
            )
        for t in (0.0, h):
            m.box((x + s * 0.491 * w, y + t, z), (0.08, 0.079, length), shade(c, 0.78), 0)
        m.box(
            (x + s * 0.246 * w, y + 0.488 * h, z - length * 0.5),
            (w * 0.465, h * 0.952, 0.047),
            shade(c, 0.83),
            0,
        )
        m.box((x + s * 0.261 * w, y + 0.499 * h, z - length * 0.51), (0.047, 0.921 * h, 0.051), WHITE, 0)


def make(age):
    m = Part("Body")
    goods = Part("Load")
    if not age:
        travois(m, goods)
        return [m, goods]
    axles = [
        [],
        [(-0.232, 0.509)],
        [(-1.019, 0.544), (0.506, 0.479)],
        [(-0.295, 0.654)],
        [(-1.198, 0.643), (0.663, 0.576)],
        [(-1.961, 0.565), (2.114, 0.488)],
        [(-2.992, 0.513), (-1.819, 0.513), (2.698, 0.513)],
    ][age]
    if age < 5:
        cart(m, goods, age, axles)
    else:
        lorry(m, goods, age, axles)
    gauge = [0, 0.792, 0.847, 0.816, 0.924, 1.048, 1.143][age]
    return [m, goods] + [axle(age, i, z, r, gauge) for i, (z, r) in enumerate(axles)]
