"""Merchant vessels on a common ten-unit keel, with an explicit waterline at Y=0."""

from math import cos, pi, sin

from wagons import container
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
    V,
    shade,
)

WIDTH = (0.861, 1.421, 1.787, 1.648, 1.702, 1.299, 1.171)
DECK = (0.41, 0.671, 0.913, 1.043, 1.076, 0.742, 0.613)
TRIM = (DARK, TEAL, RED, "61291f", INK, BLACK, TEAL)


class Rig(Part):
    """UV0 encodes a motion channel and its local anchor, see merchant_paint.gdshader."""

    def __init__(self, name):
        super().__init__(name)
        self.ranges = []
        self.yards = []

    def mark(self, start, channel, anchor):
        self.ranges.append((start, len(self.v), channel, anchor))

    def build(self, mat):
        obj = super().build(mat)
        mesh = obj.data
        uv = mesh.uv_layers.new(name="Motion")
        tags = [(0.0, 1.0)] * len(self.v)
        for start, end, channel, anchor in self.ranges:
            # Blender's glTF exporter inverts V.
            tags[start:end] = [(float(channel), 1.0 - anchor)] * (end - start)
        for loop in mesh.loops:
            uv.data[loop.index].uv = tags[loop.vertex_index]
        if self.yards:
            yard = mesh.uv_layers.new(name="Yard")
            anchors = [(0.0, 1.0)] * len(self.v)
            for start, end, z in self.yards:
                anchors[start:end] = [(z, 1.0)] * (end - start)
            for loop in mesh.loops:
                yard.data[loop.index].uv = anchors[loop.vertex_index]
        return obj


class DeckLoad(Rig):
    """Keep barrels, sacks and containers whole. Clear upper tiers first."""

    def __init__(self):
        super().__init__("Load")
        self.packages = []

    def pack(self, draw, p, *args):
        start = len(self.v)
        draw(p, *args)
        self.packages.append((round(p[1], 2), p[2], p[0], start, len(self.v)))

    def cask(self, p, *args):
        self.pack(super().cask, p, *args)

    def crate(self, p, *args):
        self.pack(super().crate, p, *args)

    def bale(self, p, *args):
        self.pack(super().bale, p, *args)

    def build(self, mat):
        for i, (_, _, _, start, end) in enumerate(sorted(self.packages)):
            self.ranges.append((start, end, 7, i / len(self.packages)))
        return super().build(mat)


def hull(m, age):
    w, h = WIDTH[age], DECK[age]
    modern = age >= 5
    stations = 24

    def edge(t, v):
        # t from stern to stem. The stern is full on cogs and transom vessels.
        bow = t > 0
        b, r = abs(t), 1.0 - v
        tip = 0.024 if bow or age < 3 else 0.57 if age == 3 else 0.66
        taper = tip + (1.0 - tip) * max(0.0, 1.0 - b ** (2.33 if not modern else 4.1)) ** (
            0.77 if age < 3 else 0.658
        )
        lift = (0.44 if bow else 0.624) if age else 0.344
        if modern:
            lift = 0.165
        if age == 2 and not bow:
            lift = 0.964
        x = w * taper * (0.309 + 0.691 * sin(v * pi * 0.53))
        y = -0.614 + (h + 0.614) * v + lift * b**3 * (0.36 + 0.64 * v)
        z = t * (5 - r * (0.214 if modern else 0.887))
        return V((x, y, z))

    layers = [0, 0.222, 0.385, 0.503, 0.624, 0.739, 0.843, 0.94, 1.0]
    for side in (-1, 1):

        def rail(i, v):
            a = edge(i * 2 / stations - 1, v)
            a.x *= side
            return a

        for j, (lo, hi) in enumerate(zip(layers, layers[1:])):
            c = [DARK, "72331e", OAK, "ae723e", "976138", "b87b42", TRIM[age], BRIGHT][j]
            if modern:
                c = ["632d27", "ab3e2e", "bf4f36", TRIM[age], TRIM[age], TRIM[age], WHITE, IRON][j]
            if not age:
                c = shade(OAK, 0.64 + 0.067 * j)
            strip = []
            for i in range(stations + 1):
                a = rail(i, lo)
                b = rail(i, hi)
                if 2 <= j <= 6 and not modern:
                    a.x += side * (0.04 if age == 3 else 0.012)
                strip.append((a, b))
            m.wall(
                strip,
                [shade(c, 0.944 + 0.093 * sin(i * 1.7 + j * 0.124)) for i in range(stations + 1)],
                (-side * 0.054, 0.0, 0.0),
            )
        top = [rail(i, 1.0) for i in range(stations + 1)]
        m.path(top, 0.069 if age else 0.051, TRIM[age] if modern else DARK, 6)
        if age:
            m.path([q + V((side * 0.022, -0.138, 0)) for q in top], 0.036, WHITE if modern else GOLD, 5)
        if 0 < age <= 4:
            for i in range(2, 23, 2):
                a = rail(i, 0.64)
                b = top[i]
                m.beam(a + V((0.042 * side, 0, 0)), b + V((0.041 * side, 0.087, 0)), 0.053, TRIM[age])
                m.beam((0.934 * b.x, h - 0.18, b.z), b, 0.054, OAK)
        if modern:
            for i in range(1, 24):
                b = top[i]
                m.beam(b, b + V((0, 0.176, 0)), 0.016, WHITE)
            m.path([p + V((0, 0.181, 0)) for p in top], 0.018, WHITE, 4)
    # Keel, deck boards and end plates.
    for t in (-1.0, 1.0):
        rows = []
        for u in layers:
            a = edge(t, u)
            rows.append((a, V((-a.x, a.y, a.z))))
        m.wall(rows, TRIM[age], (0, 0, -0.077 * t))
    for i in range(stations):
        rows = []
        for j in (i, i + 1):
            a = edge(j * 2 / stations - 1, 1.0)
            a.x *= 0.997
            a.y -= 0.151 if age else 0.414
            rows.append((a, V((-a.x, a.y, a.z))))
        m.wall(rows, shade(PLANK if not modern else IRON, 0.872 + 0.122 * sin(2.44 * i)), (0, -0.072, 0))
    if age <= 4:
        for t in (-1, 1):
            pts = [edge(t, v) for v in layers]
            for p in pts:
                p.x = 0.0
            pts.append(pts[-1] + V((0, 0.176, t * 0.089)))
            m.path(pts, 0.083, OAK, 7)
    if age in (1, 2):
        # Protective eyes on the prow and two quarter rudders at the stern.
        for s in (-1, 1):
            x = edge(0.802, 0.794)
            x.x = s * (x.x + 0.039)
            m.oval(x, (0.052, 0.129, 0.232), LINEN, 12, 6, yaw=-s * 0.352)
            m.oval(x + V((0.048 * s, 0, 0)), (0.049, 0.091, 0.099), INK, 9, 5)
            m.beam((s * 0.78, h + 1.166, -3.217), (s * 1.71, -0.063, -4.72), 0.056, OAK, True)
            m.box((s * 1.72, -0.074, -4.76), (0.152, 0.307, 1.027), PLANK, lean=0.64)
    if age in (3, 4):
        m.box((0, 0.426, -5.187), (0.172, 1.905, 0.47), OAK, lean=0.157)
        for y in (0.16, 0.64, 1.084):
            m.box((0, y, -5.099), (0.21, 0.086, 0.516), IRON)


def sail(m, z, y, w, h, age, angle, top=False):
    # Reefed strips have a curved foot, a convex belly and reinforced leeches.
    a = V((cos(angle), 0, sin(angle)))
    b = V((-sin(angle), 0, cos(angle)))

    def pos(t, u):
        return (
            V((0, y - h * u + 0.178 * t * t * u, z))
            + a * (t * w * 0.5 * (1.0 + u * 0.127))
            + b * (0.14 + w * 0.149 * sin(u * pi) * (0.994 - 0.433 * t * t))
        )

    m.beam(pos(-1.164, 0), pos(1.164, 0), 0.052, DARK, True)
    canvas = len(m.v)
    for j in range(10):
        c = [LINEN, "eed3a5", "f5ddb5", "deb879", "f6e8c6"][age]
        if age == 1 and j in (1, 8):
            c = TEAL
        if age == 2 and j in (0, 9):
            c = RED
        if age == 3:
            c = RED if j % 4 in (0, 1) else LINEN
        if age == 4 and j in (0, 9):
            c = "ecd296"
        t = (j - 5) * 0.2
        m.wall(
            [(pos(t, i / 8), pos(t + 0.2, i / 8)) for i in range(9)],
            [shade(c, (0.869 + 0.043 * (j % 3)) + 0.125 * sin(i * 0.398)) for i in range(9)],
            -b * 0.021,
        )
        m.path([pos(t, i / 8) + b * 0.009 for i in range(9)], 0.012, shade(c, 0.69), 4)
    m.mark(canvas, 1 + angle, y)
    for t in (-1.0, 1.0):
        sheet = len(m.v)
        m.line(pos(t, 1), (t * 1.08, DECK[age], z + 0.8), 0.071)
        # The clew rises with the sail, the deck end stays tied down.
        for j in range(5):
            ring = sheet + 4 * j
            m.ranges.append((ring, ring + 4, 2, (y - pos(t, 1).y) * (1.0 - j * 0.25)))
        m.line(pos(t * 1.125, 0), (0, y + 0.524, z), 0.023)
    trim = len(m.v)
    for v in (0.0, 1.0):
        m.path([pos(i * 0.2 - 1, v) for i in range(11)], 0.022, ROPE, 5)
    if age in (2, 4) and not top:
        # Raised woven lozenge on the two faces of the canvas.
        for sign in (-1, 1):
            for j in range(8):
                u = 0.194 + j * 0.073

                def stripe(v):
                    d = 0.32 * (1.0 - abs(v - 0.486) / 0.298)
                    return (pos(-d, v) + b * (0.037 * sign), pos(d, v) + b * (0.037 * sign))

                m.wall([stripe(u), stripe(u + 0.073)], RED if age == 4 else FLAG, b * 0.009 * sign)
    m.mark(trim, 1 + angle, y)
    m.yards.append((canvas, len(m.v), z))


def mast(m, z, h, age, width=0.0, height=0.0, angle=0.39, crow=False):
    m.path([(0, DECK[age] - 0.174, z), (0, h - 0.3, z), (0, h + 0.279, z)], [0.124, 0.069, 0.042], OAK, 10)
    for s in (-1, 1):
        for j in range(3 if age >= 3 else 2):
            m.line(
                (0, h - 0.346, z),
                (s * WIDTH[age] * 0.808, DECK[age], z - 1.159 + 0.313 * j),
                0.045,
                0.021,
                DARK,
            )
    if crow:
        m.loft(
            [
                (h - 0.39, 0, 0.161, 0.161, z),
                (h - 0.207, 0, 0.399, 0.399, z),
                (h + 0.091, 0, 0.431, 0.431, z),
            ],
            lambda p, t, i: shade(OAK, 0.97 + 0.184 * sin(7.0 * t)),
            "y",
            14,
            False,
        )
        for dy in (-0.194, 0.058):
            m.path([(0, h + dy, z), (0, h + dy + 0.047, z)], 0.441, GOLD, 14)
    if width:
        sail(m, z, h - 0.567, width, height, age, angle)
    pennant = len(m.v)
    m.wall(
        [
            ((0.045, h + 0.256, z), (0, h - 0.041, z)),
            ((0.178, h + 0.303, z - 0.492), (0.166, h + 0.017, z - 0.493)),
            ((0.109, h + 0.194, z - 1.103), (0.108, h + 0.149, z - 1.108)),
        ],
        FLAG,
        (0.023, 0, 0),
    )
    m.mark(pennant, 3, z)


def ancient(m, load, age):
    h = DECK[age]
    if age == 0:
        for z in (-2.718, -0.931, 0.942, 2.749):
            m.box((0, 0.344, z), (1.506 - 0.086 * abs(z), 0.08, 0.296), PLANK)
            for s in (-1, 1):
                for i in (-1, 1):
                    m.beam(
                        (s * (0.827 - 0.034 * abs(z)), 0.472, z + 0.076 * i),
                        (s * (0.827 - 0.034 * abs(z)), 0.217, z + 0.076 * i),
                        0.029,
                        ROPE,
                    )
        for s in (-1, 1):
            pivot = len(m.v)
            m.beam((s * 0.36, 0.784, -2.047), (s * 1.468, 0.067, -3.896), 0.046, PLANK, True)
            m.oval((s * 1.382, 0.105, -3.824), (0.077, 0.19, 0.52), BRIGHT, 9, 5, yaw=0.44 * s)
            m.mark(pivot, 4, -2.812)
        for i in range(3):
            load.bale((0, 0.052, -0.267 + i * 0.823), 0.883, ROPE if i % 2 else LINEN)
        for i in range(2):
            strap = len(load.v)
            load.path(
                [
                    (-0.766, 0.393, -0.45 + i * 1.25),
                    (0, 0.734, 0.292 + i * 0.993),
                    (0.766, 0.387, 0.956 + i * 0.562),
                ],
                0.047,
                DARK,
                6,
            )
            load.mark(strap, 8, 0.71)
        return
    if age == 1:
        mast(m, 0.35, 5.721, age, 4.387, 3.124)
        for i in range(5):
            z = i * 0.628 - 0.983
            for s in (-1, 1):
                pivot = len(m.v)
                m.beam((s * 0.437, h + 0.331, z - 0.43), (s * 2.345, 0.032, z + 0.628), 0.044, PLANK, True)
                m.oval((s * 2.381, 0.044, z + 0.681), (0.382, 0.073, 0.154), BRIGHT, 8, 4, yaw=0.431 * s)
                m.mark(pivot, 5, z + 0.096)
        for i in range(4):
            for s in (-1, 1):
                load.cask((s * 0.473, h - 0.117, -2.717 + 0.884 * i), 1.136, True)
        for z in (1.29, 2.316):
            load.bale((0, h - 0.075, z), 1.187)
    else:
        mast(m, -0.392, 6.382, age, 5.043, 3.611, 0.41)
        m.beam((0, h, 3.026), (0, 3.543, 5.154), 0.071, OAK, True)
        sail(m, 5.107, 3.375, 2.362, 1.532, age, 0.32, True)
        m.line((0, 6.458, -0.39), (0, 3.543, 5.154), 0.079, 0.024)
        m.path(
            [
                (0, 1.241, -4.643),
                (0, 2.056, -5.07),
                (0, 2.643, -4.942),
                (0, 2.86, -4.673),
                (0, 2.72, -4.314),
            ],
            [0.234, 0.146, 0.094, 0.118, 0.049],
            GOLD,
            9,
        )
        for s in (-1, 1):
            for z in (-3.903, -2.367):
                m.box((s * 0.83, 1.569, z), (0.107, 1.52, 0.118), OAK)
        m.box((0, 2.249, -3.101), (2.162, 0.184, 1.799), RED)
        m.box((0, 2.367, -3.101), (2.027, 0.073, 1.644), BRIGHT)
        for s in (-1, 1):
            for i in range(5):
                load.cask((s * 0.934, h - 0.154, -1.778 + 0.951 * i), 1.116, True)
            for z in (-1.099, 1.244):
                load.bale((0.312 * s, h - 0.163, z), 0.669)


def castle(m, z, width, h, d):
    height = 1.037
    m.box((0, h + height * 0.48, z), (width, height, d), OAK)
    for s in (-1, 1):
        for j in range(4):
            m.box(
                (s * width * 0.499, h + 0.235 + j * 0.221, z),
                (0.094, 0.067, d + 0.05),
                GOLD if j in (0, 3) else PLANK,
            )
        for i in range(3):
            q = z + d * (i - 1) * 0.321
            m.box((width * s * 0.507, h + 0.569, q), (0.096, 0.273, 0.221), INK)
            m.box((width * s * 0.543, h + 0.57, q), (0.046, 0.271, 0.029), BRIGHT)
        for i in range(4):
            m.box((s * width * 0.503, h + 1.247, z + d * (i / 3 - 0.5)), (0.091, 0.437, 0.084), DARK)
        m.box((s * width * 0.501, h + 1.45, z), (0.094, 0.082, d + 0.085), GOLD)
        m.box((0, h + 1.45, z + d * 0.501 * s), (width, 0.087, 0.093), GOLD)
    m.box((0, h + height, z), (width + 0.223, 0.175, d + 0.193), PLANK)


def sailer(m, load, age):
    h = DECK[age]
    if age == 3:
        castle(m, -3.625, 2.351, h - 0.014, 1.991)
        mast(m, 0.346, 6.73, age, 4.864, 3.581, 0.387, True)
        m.line((0, 6.339, 0.346), (0, 1.449, 5.061), 0.036, 0.025, DARK)
        m.line((0, 6.339, 0.346), (0, 2.581, -4.352), 0.039, 0.023, DARK)
        for s in (-1, 1):
            for j in range(5):
                z = (j - 2) * 0.987
                m.box((s * 1.468, 1.132, z), (0.092, 0.293, 0.074), OAK)
            m.box((s * 1.464, 1.321, 0), (0.096, 0.093, 4.093), PLANK)
        for i in range(5):
            for s in (-1, 1):
                load.cask((s * 0.683, h - 0.127, -1.949 + i * 0.91), 1.057)
        load.crate((0, 1.081, 2.687), 0.854)
    else:
        castle(m, -3.74, 2.478, h, 2.048)
        castle(m, -4.151, 2.25, h + 1.036, 1.258)
        castle(m, 3.877, 1.843, h - 0.161, 1.349)
        m.beam((0, h, 3.026), (0, 2.894, 6.536), 0.083, PLANK, True)
        for z, peak, w in ((-0.336, 7.292, 4.53), (2.781, 6.341, 3.21)):
            mast(m, z, peak, age, w * 0.789, 1.414, 0.33, True)
            sail(m, z, peak - 2.214, w, 2.34, age, 0.325)
        mast(m, -3.212, 5.331, age)
        m.beam((0, 3.279, -1.347), (0, 5.807, -4.799), 0.058, DARK, True)
        lateen = len(m.v)
        m.wall(
            [
                ((0, 5.78, -4.791), (0, 5.727, -4.787)),
                ((0.027, 4.617, -3.225), (0.507, 3.629, -4.85)),
                ((0, 3.28, -1.36), (0.262, 3.076, -4.914)),
            ],
            LINEN,
            (0.041, 0, 0),
        )
        m.mark(lateen, 6, 0.0)
        m.line((0, 7.391, -0.336), (0, 6.416, 2.781), 0.089)
        m.line((0, 6.416, 2.781), (0, 2.877, 6.503), 0.073)
        for s in (-1, 1):
            for i in range(5):
                z = -2.182 + 0.937 * i
                load.crate((s * 0.732, h - 0.135, z), 0.842)
                m.path([(s * 1.621, h - 0.275, z), (s * 1.698, h - 0.275, z)], 0.09, DARK, 8)
            for z in (1.173, -1.448):
                load.cask((s * 0.567, h + 0.69, z), 0.817)


def steel(m, load, age):
    h = DECK[age]
    old = age == 5
    z = 0.0 if old else -3.468
    w = 2.14 if old else 1.938
    for j in range(2 if old else 3):
        b = h - 0.161 + j * 0.454
        m.box((0, b + 0.236, z), (w, 0.479, 1.617), WHITE)
        m.box((0, b + 0.473, z), (w + 0.126, 0.062, 1.697), OAK if old else TEAL)
        for s in (-1, 1):
            for k in range(5):
                q = z + 0.315 * (k - 2)
                if old:
                    m.path([(s * w * 0.49, b + 0.231, q), (s * w * 0.51, b + 0.231, q)], 0.078, INK, 9)
                else:
                    m.box((s * w * 0.503, b + 0.236, q), (0.034, 0.144, 0.204), INK, 0)
            for i in range(6):
                m.box(((i - 2.5) * 0.298, b + 0.23, z + s * 0.819), (0.207, 0.146, 0.039), GLASS, 0)
    funnel = z - 0.379
    m.path([(0.0, 1.374, funnel), (0.0, 2.749, funnel - 0.256)], [0.31, 0.284], RED, 14)
    for dy, c in ((2.331, LINEN), (2.447, FLAG), (2.56, BLACK), (2.673, BLACK)):
        m.path(
            [(0.0, dy, funnel - 0.188 * (dy - 1.374)), (0.0, dy + 0.123, funnel - 0.188 * (dy - 1.251))],
            0.302,
            c,
            14,
        )
    m.beam((0, h, z + 0.389), (0, 3.126, z + 0.389), 0.046, IRON, True)
    m.beam((-0.423, 2.891, z + 0.389), (0.423, 2.891, z + 0.389), 0.033, WHITE)
    if old:
        for s in (-1, 1):
            z = s * 3.54
            m.beam((0, h - 0.136, z), (0, 3.562, z), 0.066, PLANK, True)
            m.line((0, 3.461, z), (0, 2.292, 0), 0.199, 0.016, INK)
            for side in (-1, 1):
                m.line((0, 3.492, z), (side * 0.837, h, z + 0.469 * s), 0.051, 0.021, DARK)
            m.beam((0, h, z), (0.047, 2.687, s * 1.182), 0.051, BRIGHT, True)
            m.line((0, 3.482, z), (0.047, 2.687, s * 1.182), 0.055, 0.019, INK)
            m.line((0.047, 2.687, s * 1.182), (0.047, 1.539, s * 1.182), 0.0, 0.016, INK)
            m.box((0, h - 0.077, s * 2.236), (1.898, 0.274, 2.507), DARK)
            for i in range(3):
                for side in (-1, 1):
                    load.crate(
                        (side * 0.487, h + 0.063, s * (1.459 + i * 0.805)), 0.766, PLANK if i % 2 else ROPE
                    )
    else:
        for i in range(3):
            for j in range(3):
                for level in range(1 if i == 2 else 2):
                    x = (j - 1) * 0.624
                    c = [RED, BRIGHT, TEAL, "75998d", "984035", WHITE, FLAG][(i + j * 2 + level * 3) % 7]
                    load.pack(
                        lambda p, *args: container(load, p, *args),
                        (x, h - 0.117 + 0.623 * level, -1.543 + i * 2.076),
                        0.586,
                        0.587,
                        1.972,
                        c,
                    )
        m.beam((0, h, 4.23), (0, 2.1, 4.23), 0.033, WHITE)
        m.box((0, 0.698, 4.261), (1.321, 0.376, 0.713), IRON)
        m.box((0, 0.896, 4.261), (1.374, 0.046, 0.733), RED)


def deckhand(m, x, y, z, size, cloth, rowing=False, bronze=False):
    """Painted figures share the hull draw call and the stroke clock."""
    skin = "bc774c" if x < 0 else "dc9b64"
    hat = GOLD if bronze else DARK
    def point(dx, dy, dz):
        return (x + dx*size, y + dy*size, z + dz*size)

    seated = .26 if rowing else .46
    for side in (-1, 1):
        m.beam(point(.1*side, seated, 0), point(.12*side, .03, -.15 if rowing else .04), .064*size, DARK)
    start = len(m.v)
    m.box(point(0, seated+.158, 0), (.354*size,.385*size,.232*size), cloth, bevel=.17)
    m.oval(point(0, seated+.456, 0), (.114*size,.143*size,.118*size), skin, 7, 4)
    m.oval(point(0, seated+.54, 0), (.129*size,.094*size,.134*size), hat, 7, 4)
    if bronze:
        m.box(point(0,seated+.68,0), (.073*size,.18*size,.243*size), RED)
    for side in (-1, 1):
        shoulder = point(.16*side, seated+.264,0)
        elbow = point(.196*side, seated+.113,-.054 if rowing else .067)
        grip = point(.12*side, seated+.125,-.312 if rowing else .22)
        m.beam(shoulder, elbow, .058*size, cloth)
        m.beam(elbow, grip, .043*size, skin)
    if rowing:
        m.mark(start, 9, y+seated*size)


def outfitting(m, age):
    w, h = WIDTH[age], DECK[age]
    if age < 3:
        # Lash a steering paddle against one quarter, just clear of the cargo.
        m.beam((.19,h+1.12,-3.02),(.9,-.17,-4.88),.054, OAK, True)
        m.oval((.899,-.08,-4.84),(.115,.31,.38),PLANK,8,4)
        if age == 0:
            deckhand(m,0,.26,-2.16,1.46,"967451",True)
            m.crate((0,.12,3.21),.55)
        elif age == 1:
            deckhand(m,0,h,-3.47,1.05,LINEN)
            for sign in (-1,1):
                m.oval((sign*.58,h+.18,4.01),(.09,.147,.26),LINEN,8,4)
                m.oval((sign*.65,h+.18,4.04),(.064,.094,.1),INK,7,4)
        else:
            deckhand(m,.12,h,-3.18,.92,TEAL)
            for sign in (-1,1):
                m.box((sign*.74,1.91,-3.09),(.17,.53,1.54),LINEN)
                m.box((sign*.74,1.71,-3.09),(.18,.086,1.55),RED)
    elif age in (3,4):
        # Windlass with handles and a suspended iron anchor on the bow.
        z=3.42
        for sign in (-1,1):
            m.box((sign*.41,h+.27,z),(.14,.57,.17),OAK)
        m.beam((-.62,h+.45,z),(.62,h+.45,z),.14,ROPE,True)
        m.beam((-.58,h+.75,z),(-.58,h+.15,z),.041,BRIGHT)
        m.line((.52,h+.48,z),(1.21,h+.37,z),.045,.032)
        m.beam((1.21,h+.56,z),(1.21,.36,z),.043,IRON)
        m.beam((1.21,h+.29,z-.31),(1.21,h+.29,z+.31),.058,OAK)
        m.path([(1.21,.64,z-.34),(1.21,.38,z),(1.21,.64,z+.34)], .048,IRON,6)
        deckhand(m,-.89,h,2.77,.76,RED)
    else:
        # Lifebuoys on the bridge wings and a raised signal halyard.
        z=0. if age==5 else -3.468
        for side in (-1,1):
            x=side*(1.12 if age==5 else 1.03)
            for j in range(12):
                a=j*pi/6
                b=a+pi/6
                m.beam((x,h+.69+.126*cos(a),z+.126*sin(a)),(x,h+.69+.126*cos(b),z+.126*sin(b)),.031,RED if j%3 else WHITE)
        m.beam((-.72,h+.22,z-.57),(-.72,h+2.42,z-.57),.034,WHITE)
        for i,col in enumerate((GOLD,FLAG,RED)):
            m.box((-.57,h+2.31-i*.205,z-.57),(.27,.168,.03),col)


def make(age):
    m = Rig("Body")
    goods = DeckLoad()
    hull(m, age)
    if age <= 2:
        ancient(m, goods, age)
    elif age <= 4:
        sailer(m, goods, age)
    else:
        steel(m, goods, age)
    outfitting(m, age)
    # Paired mooring bitts and coiled hawsers at the stern.
    for side in (-1, 1):
        x = side * WIDTH[age] * .53
        y = DECK[age] + (.39 if age == 2 else .26)
        m.beam((x,y-.35,-3.52),(x,y+.19,-3.52),.085, OAK if age<5 else IRON, True)
        for j in range(3):
            m.path([(x+.14*cos(i*pi/6), y-.13+j*.062, -3.52+.14*sin(i*pi/6)) for i in range(13)], .034, ROPE, 5)
    return [m, goods]
