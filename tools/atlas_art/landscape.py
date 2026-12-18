"""Blender dioramas. +Z points out of entrances, Y=0 is the local terrain."""

from math import cos, pi, sin, tau

from sculpt import V, lerp, radial, shade

KINDS = (
    "caldera",
    "serac",
    "oasis",
    "bog",
    "coral",
    "rim",
    "paintings",
    "barrow",
    "circle",
    "grove",
    "adit",
    "ruin",
    "wreck",
    "spring",
    "elder",
    "spire",
    "battle",
    "dig",
)
ROCK = "918575"
WOOD = "834c2e"
OAK = "5c3827"
BARK = "523122"
LEAF = "6b8d36"
MOSS = "7b833b"
BONE = "efddab"
BRONZE = "c08840"
EARTH = "875b3e"
CHARCOAL = "271f23"
JADE = "407b66"


def block(m, p, size, c, yaw=0.0, rough=0.08, lean=0.0, taper=0.9):
    """Eight-sided chamfered and chipped timber or masonry."""
    x, y, z = p
    a, b, d = size
    n = 4 if m.far else 8
    outline = [
        (-0.83, -1),
        (0.85, -1),
        (1, -0.82),
        (1, 0.81),
        (0.77, 1),
        (-0.86, 1),
        (-1, 0.83),
        (-1, -0.82),
    ]
    if m.far:
        outline = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    rings = []
    profile = (
        [(-1, 1, 0.69), (1, taper, 1.08)]
        if m.far
        else [(-1, 0.88, 0.66), (-0.78, 1, 0.86), (0.76, taper, 1.0), (1, taper * 0.865, 1.12)]
    )
    for h, k, light in profile:
        ring = []
        for i in range(n):
            u, v = outline[i]
            amp = k * (1 + m.rng.uniform(-rough, rough))
            u, v = u * amp * a, v * amp * d
            delta = m.rng.uniform(-rough, rough)
            ring.append(
                m.vertex(
                    (
                        x + cos(yaw) * u - sin(yaw) * v + h * lean,
                        y + b * (h + delta),
                        z + sin(yaw) * u + cos(yaw) * v,
                    ),
                    shade(c, light + 0.08 * sin(i * 9 + z) + delta),
                )
            )
        rings.append(ring)
    m.skin(rings, False)


def rock(m, p, a, b, d, c=ROCK, angle=0.0):
    if m.far:
        m.oval(p, (a, b, d), c, 5, 2, yaw=angle, rough=0.14, smooth=False)
    else:
        m.oval(p, (a, b, d), c, 7, 4, 0.19 * cos(p[0] * 9), angle, 0.175, False)


def beam(m, a, b, r, c, thin=1.0):
    m.path([a, b], [r, r * 0.964], c, 4, thin, False)


def blade(m, p, tip, width, c):
    a = V(p)
    v = V(tip) - a
    w = V((v.z, 0.001, -v.x)).normalized() * width
    mid = a + v * 0.533 + V((0, width * 1.35, 0))
    # Closed, folded spear leaf seen from both sides.
    points = [a, mid + w, mid + V((0, width * 0.37, 0)), mid - w, V(tip), mid - V((0, width * 0.31, 0))]
    idx = [m.vertex(pt, shade(c, k)) for pt, k in zip(points, (0.66, 0.94, 1.14, 0.86, 1.12, 0.84))]
    for i, j in [(0, 1), (1, 4), (4, 3), (3, 0)]:
        m.face([idx[i], idx[j], idx[2]])
        m.face([idx[j], idx[i], idx[5]])


def tuft(m, p, h=0.075, c=LEAF):
    for j in range(5):
        blade(
            m,
            p,
            V(p) + radial(j * 2.39, h * 0.58, h * (0.45 + m.rng.random() * 0.55)),
            h * 0.112,
            shade(c, 0.82 + 0.31 * m.rng.random()),
        )


def shelf(m, profile, n=36, aspect=0.8, ripple=0.06, at=(0, 0, 0)):
    rings = []
    for h, r, color in profile:
        ring = []
        for i in range(n):
            a = tau * i / n
            k = 1 + ripple * (sin(3 * a + 0.16) + 0.53 * cos(7 * a) + 0.24 * sin(9 * a))
            p = radial(a, r * k, h)
            p.z *= aspect
            ring.append(m.vertex(p + V(at), shade(color, 0.98 + 0.045 * sin(11 * a))))
        rings.append(ring)
    m.skin(rings, False)


def volcano(m):
    n = 16 if m.far else 52
    rings = []
    profiles = [
        (0.7, -0.54, "4a3e36"),
        (0.581, -0.051, "746351"),
        (0.452, 0.124, "786355"),
        (0.341, 0.305, "765249"),
        (0.257, 0.523, "543e3b"),
        (0.184, 0.735, "41353a"),
        (0.15, 0.79, "443538"),
        (0.127, 0.766, "7a3726"),
        (0.116, 0.665, "cd4820"),
        (0.104, 0.651, "ff8521"),
    ]
    if m.far:
        profiles = profiles[::2] + profiles[-1:]
    for j, (r, h, c) in enumerate(profiles):
        ring = []
        for i in range(n):
            a = i * tau / n
            g = sin(9 * a + 0.45 * h) + 0.54 * cos(17 * a) + 0.78 * sin(5 * a)
            k = 0.045 if h < 0.62 else 0.015
            v = radial(
                a,
                r + k * g,
                h + (0.014 if j == len(profiles) - 1 else 0.043) * sin(a * 7.31) + 0.009 * cos(19 * a),
            )
            v.x += 0.048 * (h - 0.69)
            ring.append(m.vertex(v, shade(c, 1.0 + g * 0.101)))
        rings.append(ring)
    m.skin(rings, False)
    shelf(
        m,
        [
            (0.64, 0.124, "ca381a"),
            (0.68, 0.109, "ff6c14"),
            (0.685, 0.06, "ffb41b"),
            (0.691, 0.021, "fff598"),
        ],
        12 if m.far else 32,
        1.0,
    )
    for j in range(4 if m.far else 12):
        t = tau * j / (4 if m.far else 12) + 0.07
        pts = []
        for ring in reversed(rings[1:-2]):
            i = round(n * t / tau) % n
            x, z, y = m.v[ring[i]]
            pts.append(V((x, y + 0.004, -z)))
            t += 0.003 * sin(j * 4)
        width = 0.011 if m.far else (0.012 if j % 3 == 0 else 0.006)
        m.path(
            pts,
            [width * (1.3 - 0.9 * i / len(pts)) for i in range(len(pts))],
            [lerp("ffa01d", "622a22", (i / (len(pts) - 1)) ** 2.12) for i in range(len(pts))],
            5,
        )
    if not m.far:
        for i in range(45):
            t = i * 2.4
            r = m.rng.uniform(0.29, 0.544)
            w = m.rng.uniform(0.058, 0.107)
            rock(
                m,
                radial(t, r, 0.796 - 1.6 * r - 0.09 * sin(r * 4)),
                w,
                w * 1.3,
                w * 0.73,
                shade("5f514e", m.rng.uniform(0.7, 1.14)),
                t,
            )


def stone_mass(m):
    ice = m.name == "serac"
    groups = 6 if m.far else 12
    for i in range(groups):
        a = i * 2.399
        radius = 0.377 * (i / groups) ** 0.49
        p = radial(a, radius)
        height = 0.67 - radius * 0.84 + 0.104 * cos(i * 4.417)
        w = 0.21 - radius * 0.137
        tilt = 0.056 * sin(i * 9)
        profile = [
            (-0.48, 1.3, "396d8b"),
            (0.06, 0.983, "4c98b6"),
            (height * 0.68, 0.886, "72c4dc"),
            (height * 0.93, 0.65, "bfe5ee"),
            (height, 0.608, "e6fcff"),
        ]
        if m.far:
            profile = profile[::2]
        rings = []
        n = 5 if m.far else 7
        for j, (h, scale, c) in enumerate(profile):
            ring = []
            for b in range(n):
                t = a + b * tau / n
                delta = sin(4.6 * b + i)
                v = p + radial(t, w * scale * (1 + 0.112 * delta), h + 0.095 * delta * max(0.0, h))
                v.x += tilt * h + 0.13 * h
                v.z += 0.071 * h
                if ice and j == len(profile) - 1:
                    v.y += 0.057 * (1.0 + cos(t + i * 27))
                ink = c if ice else lerp("634338", "e9b880", h * 1.12)
                ring.append(m.vertex(v, shade(ink, 0.98 + 0.114 * delta)))
            rings.append(ring)
        m.skin(rings, False)
        if not m.far and not ice:
            for j in range(3):
                h = height * (0.35 + 0.249 * j)
                block(
                    m,
                    p + V((0.15 * h, h, 0.07 * h)),
                    (w * 0.932, 0.023, w * 0.826),
                    ["a36442", "d5a076", "c58461"][j],
                    a,
                    0.13,
                )
    if not m.far:
        for j in range(21):
            p = radial(j * 2.4, 0.405 + 0.055 * sin(j))
            rock(m, p, 0.083, 0.061 + 0.046 * sin(j * 9), 0.064, "b5e3ee" if ice else "ab7255", j)


def palm(m, p, h, a):
    def trunk(f):
        return p + radial(a, 0.128 * f * f - 0.044 * sin(f * pi), f * h)

    n = 3 if m.far else 12
    m.path(
        [trunk(i / n) for i in range(n + 1)],
        [0.035 - 0.018 * i / n for i in range(n + 1)],
        [shade(WOOD, 1.0 + 0.16 * cos(i * 9)) for i in range(n + 1)],
        5 if m.far else 9,
    )
    if not m.far:
        for i in range(11):
            m.path(
                [trunk(i / 12), trunk((i + 0.58) / 12)],
                [0.033 - 0.0015 * i, 0.039 - 0.0015 * i],
                "9c6436",
                8,
                smooth=False,
            )
    root = trunk(1.0)
    for i in range(8 if m.far else 12):
        t = a + i * 2.4
        reach = 0.212 + 0.057 * cos(i)
        lift = 0.047 + 0.103 * sin(2.4 * i)
        color = shade("7e9f33", 1.0 + 0.174 * sin(2.4 * i))

        def leaf(u, t=t, reach=reach, lift=lift):
            return root + radial(t, reach * u, lift * u + 0.083 * sin(u * pi) - 0.092 * u**2)

        if m.far:
            blade(m, root, leaf(1.0), 0.048, color)
        else:
            m.path([leaf(j / 5) for j in range(6)], [0.009, 0.008, 0.006, 0.005, 0.003, 0.001], color, 4)
            for s in (-1, 1):
                for j in range(5):
                    u = 0.066 + 0.16 * j
                    end = leaf(min(1.0, u + 0.241)) + radial(
                        t + s * pi * 0.5, 0.052 * sin(pi * (u + 0.152)), -0.041
                    )
                    blade(m, leaf(u), end, 0.014, shade(color, 1.0 + 0.09 * cos(j * 2.0)))
    if not m.far:
        for i in range(4):
            m.oval(root + radial(i * 2.4, 0.028, -0.034), (0.019, 0.028, 0.021), "c38227", 6, 4)


def wetland(m):
    spring = m.name == "spring"
    desert = m.name == "oasis"
    ground, edge = (
        ("aa7251", "e7be84") if spring else ("a2934c", "d7b86f") if desert else ("58502d", "797631")
    )
    n = 13 if m.far else 40
    shelf(
        m,
        [
            (-0.22, 0.54, ground),
            (0.004, 0.573, ground),
            (0.053, 0.475, edge),
            (0.062, 0.404, edge),
            (0.018, 0.348, ground),
        ],
        n,
    )
    water = "49cada" if spring else "36b7bd" if desert else "4a827b"
    shelf(
        m,
        [
            (0.022, 0.395, water),
            (0.045, 0.393, water),
            (0.045, 0.293, lerp(water, "1b6672", 0.46)),
            (0.046, 0.161, "1a697a" if spring or desert else "235451"),
        ],
        n,
    )
    if desert:
        for i, t in enumerate([0.17, 3.54, 4.173]):
            p = radial(t, 0.439, 0.018)
            p.z *= 0.81
            palm(m, p, [0.493, 0.592, 0.394][i], t + 0.22)
    if spring:
        for j in range(6 if m.far else 12):
            p = radial(3.54 + j * 0.223, 0.41, 0.023)
            rock(m, p, 0.104, 0.128 + 0.095 * cos(j * 2.4), 0.117, "bb9278", j)
    if not desert and not m.far:
        for j in range(10):
            p = radial(j * 2.4, 0.273 + 0.042 * sin(j), 0.048)
            p.z *= 0.8
            if spring:
                m.oval(p, (0.029, 0.003, 0.011), "a0e7dc", 8, 3, yaw=j)
            else:
                m.oval(p, (0.038, 0.004, 0.03), shade("88aa37", 1.0 + 0.1 * sin(j)), 9, 3)
                if j % 3 == 0:
                    for k in range(7):
                        blade(m, p, p + radial(k * 2.4, 0.022, 0.015), 0.008, "fcdca4")
    for j in range(8 if m.far else 42):
        t = j * 2.399
        p = radial(t, 0.437 + 0.037 * sin(j * 13), 0.04)
        p.z *= 0.826
        r = 0.043 + 0.024 * cos(j * 7.02)
        if j % 3 == 0 or spring:
            rock(m, p, r, r * 0.79, r * 0.772, shade("bc976d" if desert else ROCK, 1.0 + 0.14 * sin(j)), t)
        if not m.far and j % 2 == 1:
            tuft(m, p, 0.086 + 0.038 * sin(j), MOSS if spring else LEAF)
        if not spring and not desert and (j % 3 == 0 or m.far):
            for i in range(1 if m.far else 3):
                q = p + radial(i * 2.4, 0.026)
                tip = q + radial(i * 2.4, 0.037, 0.157 + 0.079 * sin(j + 2 * i))
                m.path([q, tip], [0.007, 0.004], LEAF, 4)
                m.path([tip, tip + V((0.004, 0.053, 0.001))], [0.012, 0.009], "954b22", 5)


def reef(m):
    for i in range(5 if m.far else 11):
        a = i * 2.39
        p = radial(a, 0.135 + 0.214 * abs(sin(i * 9.0)), 0.002)
        rock(m, p + V((0, -0.116, 0)), 0.19, 0.151, 0.142, "567764", a)
        color = ["ce633a", "f1b66b", "db614f", "9c73a8"][i % 4]
        if i % 3 == 1:
            for j in range(2 if m.far else 6):
                q = p + radial(j * 2.4, 0.052, 0.025 + j * 0.021)
                m.oval(
                    q,
                    (0.098 - j * 0.008, 0.023, 0.079),
                    shade(color, 0.81 + j * 0.071),
                    6 if m.far else 11,
                    3,
                    0.18 * sin(j),
                    a + j,
                    0.091,
                )
        else:
            for j in range(2 if m.far else 5):
                mid = p + radial(a + 1.3 * j, 0.066, 0.123 + 0.018 * sin(j))
                end = mid + radial(a + 1.3 * j, 0.035, 0.093 + 0.05 * sin(i + j))
                m.path([p, mid, end], [0.036, 0.022, 0.011], [color, color, lerp(color, BONE, 0.56)], 5)
                if not m.far:
                    for side in (-1, 1):
                        m.path(
                            [
                                mid,
                                mid + radial(a + side, 0.042, 0.037),
                                mid + radial(a + side, 0.066, 0.079),
                            ],
                            [0.017, 0.012, 0.007],
                            [color, color, lerp(color, BONE, 0.59)],
                            5,
                        )
                        m.oval(mid + radial(a + side, 0.066, 0.079), (0.012, 0.017, 0.013), BONE, 5, 3)


def excavation(m):
    if m.name == "rim":
        for j in range(5 if m.far else 11):
            a = 2.4 * j
            p = radial(a, 0.183 + 0.183 * sin(j * 0.932))
            h = 0.21 + 0.15 * cos(j * 4.0)
            block(m, p, (0.129, h, 0.132), shade(ROCK, 0.79 + 0.31 * sin(j * 9)), a, 0.168, 0.044, 0.71)
            if j % 2 == 0:
                for i in range(1 if m.far else 3):
                    a0 = p + radial(i * 2.4, 0.059, h * 0.68)
                    m.path(
                        [a0, a0 + radial(i * 2.4, 0.041, 0.087), a0 + radial(i * 2.4, 0.063, 0.161)],
                        [0.034, 0.031, 0.003],
                        [WOOD, BRONZE, "efcc74"],
                        5,
                        smooth=False,
                    )
        return
    shelf(
        m,
        [
            (-0.126, 0.529, "614232"),
            (0.018, 0.511, EARTH),
            (0.118, 0.414, "af7952"),
            (0.116, 0.37, "ba8355"),
            (0.069, 0.344, "71452d"),
            (0.064, 0.284, "a6724c"),
            (0.024, 0.254, "63402c"),
            (0.017, 0.197, "4a3024"),
            (0.005, 0.124, "392623"),
        ],
        14 if m.far else 34,
    )
    for i in range(7 if m.far else 31):
        a = i * 2.4
        p = radial(a, 0.437 + 0.038 * sin(i), 0.068)
        p.z *= 0.8
        b = 0.059 + 0.034 * sin(41 * i)
        rock(m, p, b, b * 0.666, b * 0.877, shade(ROCK, 1.0 + 0.26 * sin(i * 3)), a)
    for side in (-1, 1):
        beam(m, (-0.213, 0.055, side * 0.071), (-0.49, 0.156, side * 0.071), 0.015, OAK)
    for i in range(5):
        x = -0.23 - i * 0.058
        beam(m, (x, 0.068 + 0.021 * i, -0.091), (x, 0.068 + 0.021 * i, 0.091), 0.012, WOOD)
    beam(m, (0.27, 0.079, -0.25), (0.362, 0.283, -0.278), 0.017, WOOD)
    m.path(
        [(0.289, 0.265, -0.279), (0.363, 0.285, -0.278), (0.447, 0.24, -0.26)],
        [0.002, 0.023, 0.002],
        "554946",
        5,
    )


def rock_art(m):
    # The portal is open up to the recessed shadow at the back of the tunnel.
    mine = m.name == "adit"
    for i in range(7 if m.far else 19):
        t = i * 2.4
        p = radial(t, 0.347 + 0.078 * cos(8 * i), 0.151)
        p.z = p.z * 0.554 - 0.254
        rock(m, p, 0.18, 0.246 + 0.17 * abs(sin(3 * i)), 0.178, shade(ROCK, 1.0 - 0.29 * abs(sin(i))), t)
    block(m, (0, 0.285, -0.189), (0.45, 0.344, 0.263), "887566", 0.08, 0.105)
    block(m, (0, 0.146, 0.11), (0.241, 0.24, 0.059), "17151a", 0, 0.025)
    for side in (-1, 1):
        block(m, (0.168 * side, 0.167, 0.205), (0.029, 0.207, 0.097), "4b382d", 0, 0.071)
    for side in (-1, 1):
        x = 0.322 * side
        block(m, (x, 0.138, 0.167), (0.142, 0.297, 0.14), "89796a", 0, 0.142, -side * 0.026)
        rock(m, (0.472 * side, 0.091, 0.057), 0.157, 0.291, 0.212, ROCK, 1.52)
        if mine:
            p = V((side * 0.207, -0.064, 0.298))
            q = V((side * 0.182, 0.397, 0.291))
            beam(m, p, q, 0.046, WOOD)
            beam(m, q + V((0, -0.137, 0.006)), q + V((-0.113 * side, 0.01, 0.006)), 0.025, OAK)
            if not m.far:
                for h in (0.05, 0.09, 0.339, 0.365):
                    beam(m, (-side * 0.213, h, 0.331), (-side * 0.164, h, 0.331), 0.007, "cf9a5d")
    block(m, (0, 0.474, 0.144), (0.437, 0.122, 0.18), "927e65", 0, 0.117)
    if not m.far:
        for i in range(7):
            x = (i - 3) * 0.116
            rock(
                m,
                (x, 0.568 - abs(x) * 0.394, -0.032),
                0.173,
                0.132 + 0.057 * sin(7 * i),
                0.181,
                shade("928471", 1 + 0.151 * cos(i)),
                i,
            )
        if not mine:
            for j in range(5):
                block(
                    m,
                    (-0.133 + 0.066 * j, 0.371 + 0.023 * sin(j * 0.91), 0.24),
                    (0.044, 0.045, 0.086),
                    "b3a082",
                    0,
                    0.12,
                )

    if mine:
        beam(m, (-0.279, 0.412, 0.297), (0.279, 0.412, 0.297), 0.056, "9d6440")
        for s in (-1, 1):
            beam(m, (s * 0.117, 0.013, 0.169), (s * 0.117, 0.013, 0.48), 0.013, WOOD)
        if not m.far:
            for i in range(6):
                beam(m, (-0.169, 0.007, 0.203 + i * 0.051), (0.169, 0.007, 0.203 + i * 0.051), 0.015, OAK)
    else:
        # Painted slab with a red ochre hunting scene. Keep marks clear of the face.
        block(m, (0.367, 0.21, 0.304), (0.207, 0.237, 0.042), "dab895", 0, 0.012, 0.008, 1.0)
        for i in range(1 if m.far else 3):
            p = V((0.309 + i * 0.05, 0.094 + i * 0.118, 0.348))
            ink = "923b1d" if i != 1 else "783722"
            m.oval(p, (0.073, 0.024, 0.004), ink, 10, 5, 0.078)
            for s in (-1, 1):
                for f in (0, 1):
                    a = p + V((s * 0.044, 0.003, 0.001))
                    end = a + V((s * 0.026 - 0.025 * f, -0.055, 0))
                    m.path([a, end], [0.007, 0.002], ink, 4)
            head = p + V((0.085, 0.057, 0.001))
            m.path(
                [p + V((0.039, 0, 0)), head, head + V((0.033, -0.006, 0))], [0.017, 0.009, 0.006], ink, 5
            )
            if not m.far:
                for f in range(2):
                    m.path(
                        [head, head + V((-0.013, 0.012, 0)), head + V((-0.02 - 0.019 * f, 0.038, 0))],
                        [0.004, 0.003, 0.001],
                        ink,
                        4,
                    )
        if not m.far:
            for i in range(8):
                m.oval((0.236, 0.115 + i * 0.035, 0.35), (0.007, 0.009, 0.003), "9b4726", 6, 3)
    if not m.far:
        for i in range(28):
            s = (-1) ** i
            p = (s * (0.226 + 0.263 * abs(cos(i))), 0.006, 0.255 + 0.167 * sin(i * 7))
            rock(m, p, 0.053, 0.04, 0.055, shade(ROCK, 1.0 + 0.17 * sin(i)), i)
            if i % 4 == 0:
                tuft(m, V(p), 0.091)


def megaliths(m):
    n = 11
    tomb = m.name == "barrow"
    if tomb:
        shelf(
            m,
            [
                (-0.124, 0.551, "614735"),
                (0.022, 0.509, "725637"),
                (0.129, 0.463, MOSS),
                (0.27, 0.367, "879443"),
                (0.376, 0.231, "839144"),
                (0.416, 0.075, "ada65a"),
            ],
            14 if m.far else 39,
            0.94,
        )
        block(m, (0, 0.062, 0.473), (0.112, 0.13, 0.057), "211c1a")
        for s in (-1, 1):
            block(m, (s * 0.13, 0.081, 0.485), (0.046, 0.156, 0.061), "aa9e82", 0, 0.057, s * 0.009)
        block(m, (0, 0.227, 0.466), (0.189, 0.047, 0.107), "ac9977")
        for i in range(3):
            block(m, (0, 0.037 - i * 0.019, 0.523 + 0.053 * i), (0.097, 0.021, 0.036), "998165")
    else:
        block(m, (0, 0.045, 0), (0.137, 0.069, 0.089), ROCK, 0.071, 0.061)
        block(m, (0, 0.119, 0), (0.172, 0.025, 0.113), "bca98d", 0.045)
    for i in range(n):
        t = i * tau / n + 0.087
        if sin(t) > 0.84:
            continue
        p = radial(t, 0.427 if not tomb else 0.479)
        h = 0.119 + 0.057 * sin(i * 12) if tomb else 0.416 + 0.098 * cos(11 * i)
        w = 0.065 + 0.018 * cos(i * 27)
        block(
            m,
            p + V((0, h * 0.41, 0)),
            (w, h * 0.59, w * 0.796),
            shade(ROCK, 1.036 + 0.126 * cos(i)),
            t,
            0.112,
            0.021 * cos(i),
            0.741,
        )
        if not tomb and i in (0, 5, 8):
            nxt = radial(t + tau / n, 0.427)
            beam(
                m,
                p + V((0, h - 0.006, 0)),
                nxt + V((0, 0.411 + 0.098 * cos(11 * (i + 1)), 0)),
                0.071,
                "a69b83",
            )
        if not m.far:
            for j in range(4):
                base = p + radial(j * 2.47, 0.078, 0.003)
                rock(m, base, 0.049, 0.036, 0.048, "7a7b57")
                if j % 2:
                    tuft(m, base, 0.066, "839440")
    if not tomb and not m.far:
        for i in range(23):
            p = radial(tau * i / 23, 0.256, 0.005)
            block(m, p, (0.019, 0.015, 0.022), ROCK, i)


def ruins(m):
    # Broken arch in coursed stonework with a fallen shaft, no modern fixtures.
    for j in range(3 if m.far else 5):
        b = 0.19 / (3 if m.far else 5)
        for side in (-1, 1):
            block(
                m,
                (side * 0.227, b + 2 * j * b, -0.11),
                (0.086, b, 0.106),
                shade("b19676", 1.0 + 0.08 * sin(j * 7)),
                rough=0.061,
            )
            if j % 2:
                block(m, (side * 0.377, b + 2 * j * b, -0.125), (0.068, b, 0.106), ROCK)
    for i in range(8 if m.far else 15):
        u = pi / (8 if m.far else 15)
        rings = []
        for t in (i * u, (i + 1) * u):
            ring = []
            for r, z in [(0.143, -0.217), (0.313, -0.217), (0.313, -0.021), (0.143, -0.021)]:
                ring.append(
                    m.vertex(
                        (r * cos(t), 0.379 + r * sin(t), z), shade("bea380", 1.0 + 0.084 * sin(i * 4.3))
                    )
                )
            rings.append(ring)
        m.skin(rings, False)
    for side in (-1, 1):
        block(m, (side * 0.224, 0.376, -0.119), (0.111, 0.032, 0.123), "d1b18b")
        for j in range(1 if m.far else 3):
            p = V((side * 0.368, 0.035, 0.051 + j * 0.13))
            block(m, p, (0.066, 0.071, 0.08), ROCK, 0.031, 0.134)
    beam(m, (-0.29, 0.061, 0.291), (0.173, 0.061, 0.124), 0.085, "c1a481")
    if not m.far:
        for j in range(24):
            p = radial(j * 2.34, 0.27 + 0.191 * sin(6.5 * j))
            block(m, p, (0.046, 0.044, 0.063), ROCK, j, 0.139)
            if j % 3 == 1:
                tuft(m, p, 0.089)


def oak(m, origin, scale, age):
    def pos(r, t, h):
        return origin + radial(t + age, r * scale, h * scale)

    trunk = [
        pos(0, 0, -0.116),
        pos(0.012, 0.5, 0.122),
        pos(0.046, 1.3, 0.304),
        pos(0.069, 2.0, 0.517),
        pos(0.102, 2.4, 0.74),
    ]
    m.path(
        trunk,
        [r * scale for r in (0.158, 0.099, 0.076, 0.059, 0.023)],
        [OAK, BARK, WOOD, OAK, "9b6643"],
        6 if m.far else 11,
        smooth=False,
    )
    for i in range(3 if m.far else (5 if scale < 1.0 else 8)):
        t = i * 2.39
        base = trunk[1]
        m.path(
            [base, pos(0.151, t, 0.039), pos(0.266, t + 0.18, -0.022)],
            [0.064 * scale, 0.048 * scale, 0.004 * scale],
            OAK,
            5,
        )
        height = 0.67 + 0.16 * sin(i * 9.31)
        reach = 0.194 + 0.064 * cos(i + age)
        elbow = pos(reach * 0.89, t, 0.47 + 0.113 * sin(i * 0.67))
        end = pos(reach, t + 0.39, height)
        m.path(
            [trunk[2], elbow, end],
            [0.057 * scale, 0.037 * scale, 0.013 * scale],
            [BARK, WOOD, "95623d"],
            5 if m.far else 8,
        )
        green = lerp("486530", "799037", 0.56 + 0.42 * sin(i * 7 + age))
        m.oval(
            end,
            (0.2 * scale, 0.155 * scale, 0.169 * scale),
            green,
            6 if m.far else 9,
            3 if m.far else 5,
            0.24 * cos(i),
            t,
            0.139,
            False,
        )
        if not m.far:
            for j in range(2 if scale < 1.0 else 3):
                tip = end + radial(t + 1.91 * j, scale * 0.124, (0.057 + 0.058 * sin(i * 3 + j)) * scale)
                m.oval(
                    tip,
                    (0.134 * scale, 0.093 * scale, 0.112 * scale),
                    lerp(green, "b2b83d", 0.127 + 0.18 * j),
                    6,
                    3,
                    0.23 * cos(j * 2.4),
                    t,
                    0.169,
                    False,
                )
            m.path(
                [trunk[2], pos(0.057, t, 0.236), pos(0.099, t, 0.057), pos(0.176, t, 0.008)],
                [0.018 * scale, 0.031 * scale, 0.027 * scale, 0.013 * scale],
                shade(WOOD, 1.0 + 0.129 * cos(i)),
                5,
            )
            if i % 2 == 1:
                for j in range(2):
                    q = elbow.lerp(end, 0.39) + radial(1.7 * j, 0.011 * scale)
                    m.path(
                        [
                            q,
                            q + radial(0.87, 0.026 * scale, -0.108 * scale),
                            q + radial(0.08, 0.046 * scale, -0.18 * scale),
                        ],
                        [0.008 * scale, 0.011 * scale, 0.001 * scale],
                        shade("8e9537", 0.96 + 0.12 * sin(j)),
                        4,
                    )


def trees(m):
    if m.name == "grove":
        for j, t in enumerate((0.047, 2.92, 4.234, 5.189)):
            oak(m, radial(t, 0.282), 0.642 + 0.137 * sin(6.96 * j), j)
        block(m, (0, 0.066, 0.037), (0.128, 0.086, 0.093), "897967")
        block(m, (0, 0.171, 0.037), (0.156, 0.038, 0.108), "b8aa85")
        for s in (-1, 1):
            block(m, (0.168 * s, 0.089, 0.222), (0.049, 0.151, 0.062), ROCK, 0.137 * s, 0.132, 0.011)
    else:
        oak(m, V((0, 0, 0)), 1.0, 0.51)
    if not m.far:
        for i in range(28):
            q = radial(i * 2.4, 0.25 + 0.133 * sin(i))
            if m.name == "grove" and q.z > 0.12 and abs(q.x) < 0.139:
                continue
            tuft(m, q, 0.065)
            if i % 4 == 0:
                rock(m, q, 0.064, 0.047, 0.045, "718441")


def shipwreck(m):
    # The port bow has splintered, intact strakes wrap the opposite stern.
    def rib(i, f, s):
        x = (i - 5) / 10
        w = 0.21 * (1.0 - (x * 1.94) ** 2)
        return V(
            (
                x,
                -0.078 + 0.268 * f + 0.24 * x * x * f - 0.057 * s * f,
                w * s * (0.2 + 0.812 * sin(f * 1.42)),
            )
        )

    for s in (-1, 1):
        for i in range(11):
            rise = 0.52 if s == 1 and i in (6, 7, 8) else 1.0 + 0.085 * cos(i)
            m.path(
                [rib(i, 0, s), rib(i, 0.48 * rise, s), rib(i, rise, s)],
                [0.024, 0.019, 0.016],
                ["4d3025", WOOD, OAK],
                4,
                smooth=False,
            )
        layers = 2 if m.far else 5
        for j in range(layers):
            for i in range(10):
                if s == 1 and i in (5, 6, 7, 8) and j >= layers * 0.38:
                    continue
                rings = []
                for b in (i, i + 1):
                    ring = []
                    for f, d in ((j, 0.014), (j, 0.026), (j + 0.955, 0.026), (j + 0.955, 0.014)):
                        p = rib(b, f / layers, s) + V((0, 0, d * s))
                        ring.append(
                            m.vertex(p, shade("8f5737", 0.93 + 0.131 * sin(i * 7 + j) + 0.091 * (f - j)))
                        )
                    rings.append(ring)
                m.skin(rings, False)
    beam(m, (-0.518, 0.08, 0), (0.476, 0.043, 0), 0.026, BARK)
    mast = V((-0.299, 0.651, 0.121))
    m.path([(0.002, -0.081, 0), mast], [0.036, 0.019], WOOD, 8, smooth=False)
    beam(m, (-0.389, 0.487, 0.067), (0.149, 0.517, 0.111), 0.023, OAK)
    if not m.far:
        for i in range(9):
            x = -0.352 + i * 0.051
            h = 0.109 + 0.127 * abs(sin(i * 1.821))
            m.path(
                [
                    (x, 0.501, 0.094),
                    (x + 0.037, 0.442, 0.14),
                    (x + 0.052, 0.49 - h, 0.138 + 0.029 * sin(i)),
                ],
                [0.032, 0.031, 0.004],
                "dac58c" if i % 3 else "a35432",
                5,
                0.259,
            )
        for i in (0, 10):
            m.path([mast, rib(i, 0.94, -1)], 0.005, "dba668", 5)
        for i in range(3, 8):
            beam(m, rib(i, 0.56, -1), rib(i, 0.56, 1), 0.012, WOOD)
        for j in range(4):
            q = radial(j * 2.4, 0.29, -0.035)
            beam(m, q, q + radial(j * 0.21, 0.19, 0.037), 0.017, WOOD)


def relics(m):
    q = V((0.097, 0.018, -0.073))
    shelf(
        m,
        [
            (-0.037, 0.221, OAK),
            (0.008, 0.22, BRONZE),
            (0.021, 0.213, BRONZE),
            (0.024, 0.192, "862e27"),
            (0.04, 0.146, "b54327"),
            (0.046, 0.124, "edbd71"),
            (0.048, 0.111, "1b565a"),
            (0.05, 0.037, "1d474c"),
        ],
        12 if m.far else 36,
        1.0,
        0.0,
        q,
    )
    m.oval(q + V((0, 0.042, 0)), (0.057, 0.066, 0.057), BRONZE, 10, 6)
    if not m.far:
        for i in range(16):
            p = q + radial(i * tau / 16, 0.181, 0.031)
            m.oval(p, (0.007, 0.009, 0.007), "efbd63", 5, 3)
            if i % 2 == 0:
                blade(
                    m,
                    q + radial(i * tau / 16, 0.061, 0.05),
                    q + radial(i * tau / 16, 0.132, 0.046),
                    0.013,
                    BRONZE,
                )
    a = V((-0.452, -0.027, -0.26))
    b = V((0.211, 0.064, 0.333))
    m.path([a, b], [0.022, 0.015], WOOD, 7)
    m.path(
        [b, b + V((0.061, 0.007, 0.054)), b + V((0.172, 0.026, 0.153))],
        [0.021, 0.064, 0.001],
        ["775844", "909a99", "ccd1c7"],
        4,
        0.52,
        False,
    )
    if not m.far:
        for i in range(6):
            p = b - (b - a) * (0.017 * i)
            m.path([p, p + V((0.007, 0.002, 0.006))], 0.02, BRONZE, 7)
        for j in range(8):
            tuft(m, radial(j * 2.4, 0.29, -0.008), 0.065, "889344")


def sculpt(m):
    {
        "caldera": volcano,
        "serac": stone_mass,
        "spire": stone_mass,
        "oasis": wetland,
        "bog": wetland,
        "spring": wetland,
        "coral": reef,
        "rim": excavation,
        "dig": excavation,
        "adit": rock_art,
        "paintings": rock_art,
        "barrow": megaliths,
        "circle": megaliths,
        "elder": trees,
        "grove": trees,
        "ruin": ruins,
        "wreck": shipwreck,
        "battle": relics,
    }[m.name](m)
