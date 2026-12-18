"""Anatomical studies for the Living Atlas. All distances in body lengths."""

import itertools
from math import cos, pi, sin

from sculpt import V, lerp, shade

# Back, flanks, underside, mane, centre of skull and cheek radius.
PALETTES = {
    "wolf": ("444751", "979087", "ebdebf", "3a3536", 0.338, 0.524, 0.105),
    "fox": ("9f391a", "dc6926", "fff0c8", "392728", 0.329, 0.487, 0.100),
    "bear": ("4c3025", "875439", "bf8451", "42251e", 0.358, 0.461, 0.130),
    "polar bear": ("d7c6a9", "f6edce", "e1ddd2", "5e5045", 0.378, 0.447, 0.113),
    "tiger": ("b94f14", "e88624", "ffedc8", "2b1d1c", 0.365, 0.445, 0.116),
    "horse": ("703424", "ae5d33", "e29a60", "382224", 0.355, 0.773, 0.102),
    "reindeer": ("584232", "886449", "e7d5b0", "352921", 0.345, 0.715, 0.088),
    "moose": ("422d23", "60412f", "b69065", "312324", 0.348, 0.725, 0.103),
    "antelope": ("9a4f23", "d99346", "ffeed2", "4a2d24", 0.347, 0.739, 0.077),
    "camel": ("8d4e28", "cc9052", "f6cb86", "60371f", 0.392, 0.779, 0.081),
    "bison": ("573226", "855034", "a66338", "41241c", 0.345, 0.415, 0.140),
    "boar": ("3e3029", "755641", "997252", "372726", 0.324, 0.306, 0.118),
    "elephant": ("706665", "a19991", "cdad95", "524a48", 0.303, 0.487, 0.151),
    "monkey": ("623623", "ac6835", "f3cd95", "382526", 0.318, 0.532, 0.136),
    "walrus": ("79433a", "af7058", "dba175", "613729", 0.336, 0.287, 0.151),
    "seal": ("465363", "88959e", "dddbcb", "263244", 0.371, 0.262, 0.111),
    "lizard": ("384629", "84923e", "e2cb78", "2a3521", 0.337, 0.102, 0.069),
    "snake": ("553323", "b47a3e", "f2d594", "3a211d", 0.438, 0.110, 0.049),
}
IVORY = "ffe4ab"
BLACK = "20191b"
HOOF = "342925"
DEER = ("horse", "moose", "antelope", "reindeer", "camel")
CLOVEN = ("bison", "boar", "moose", "antelope", "reindeer")
SEA = ("walrus", "seal")

# Silhouettes sampled from tail root over pelvis, waist, ribcage and throat.
PROFILES = {
    "wolf": [
        (-0.46, 0.39, 0.065, 0.05),
        (-0.39, 0.402, 0.125, 0.098),
        (-0.265, 0.415, 0.148, 0.118),
        (-0.11, 0.425, 0.123, 0.101),
        (0.062, 0.393, 0.164, 0.125),
        (0.165, 0.404, 0.18, 0.141),
        (0.25, 0.448, 0.144, 0.123),
        (0.33, 0.51, 0.092, 0.084),
    ],
    "fox": [
        (-0.447, 0.362, 0.048, 0.045),
        (-0.36, 0.385, 0.121, 0.096),
        (-0.24, 0.39, 0.118, 0.098),
        (-0.09, 0.386, 0.106, 0.08),
        (0.092, 0.36, 0.15, 0.117),
        (0.185, 0.389, 0.166, 0.126),
        (0.26, 0.423, 0.127, 0.1),
        (0.34, 0.48, 0.082, 0.075),
    ],
    "bear": [
        (-0.491, 0.331, 0.077, 0.081),
        (-0.434, 0.345, 0.177, 0.167),
        (-0.317, 0.356, 0.226, 0.199),
        (-0.12, 0.351, 0.238, 0.222),
        (0.04, 0.376, 0.247, 0.22),
        (0.158, 0.421, 0.237, 0.206),
        (0.239, 0.419, 0.173, 0.172),
        (0.361, 0.451, 0.114, 0.117),
    ],
    "polar bear": [
        (-0.49, 0.332, 0.07, 0.07),
        (-0.422, 0.354, 0.17, 0.155),
        (-0.307, 0.347, 0.217, 0.179),
        (-0.116, 0.332, 0.212, 0.201),
        (0.043, 0.351, 0.193, 0.186),
        (0.147, 0.388, 0.18, 0.159),
        (0.231, 0.418, 0.14, 0.136),
        (0.368, 0.452, 0.086, 0.096),
    ],
    "tiger": [
        (-0.467, 0.358, 0.055, 0.044),
        (-0.404, 0.376, 0.142, 0.118),
        (-0.322, 0.38, 0.158, 0.147),
        (-0.212, 0.369, 0.147, 0.13),
        (-0.105, 0.368, 0.141, 0.129),
        (0.052, 0.358, 0.16, 0.149),
        (0.163, 0.386, 0.185, 0.16),
        (0.24, 0.408, 0.157, 0.14),
        (0.364, 0.44, 0.116, 0.107),
    ],
    "boar": [
        (-0.473, 0.282, 0.076, 0.064),
        (-0.413, 0.31, 0.14, 0.116),
        (-0.28, 0.315, 0.174, 0.149),
        (-0.112, 0.324, 0.204, 0.167),
        (0.056, 0.352, 0.223, 0.171),
        (0.179, 0.341, 0.21, 0.17),
        (0.257, 0.327, 0.16, 0.146),
        (0.393, 0.269, 0.094, 0.084),
    ],
    "bison": [
        (-0.48, 0.407, 0.066, 0.071),
        (-0.414, 0.45, 0.133, 0.122),
        (-0.312, 0.44, 0.155, 0.147),
        (-0.185, 0.444, 0.155, 0.134),
        (-0.07, 0.445, 0.208, 0.185),
        (0.072, 0.468, 0.268, 0.206),
        (0.167, 0.489, 0.283, 0.221),
        (0.241, 0.468, 0.224, 0.198),
        (0.34, 0.412, 0.139, 0.147),
    ],
    "elephant": [
        (-0.511, 0.407, 0.073, 0.082),
        (-0.45, 0.418, 0.173, 0.157),
        (-0.34, 0.427, 0.233, 0.193),
        (-0.189, 0.416, 0.25, 0.223),
        (-0.026, 0.404, 0.244, 0.216),
        (0.091, 0.412, 0.223, 0.197),
        (0.196, 0.42, 0.202, 0.171),
        (0.291, 0.459, 0.14, 0.144),
    ],
    "monkey": [
        (-0.402, 0.325, 0.075, 0.069),
        (-0.321, 0.309, 0.139, 0.128),
        (-0.176, 0.333, 0.145, 0.131),
        (-0.023, 0.351, 0.132, 0.115),
        (0.112, 0.396, 0.145, 0.126),
        (0.199, 0.423, 0.145, 0.129),
        (0.291, 0.5, 0.096, 0.088),
    ],
    "walrus": [
        (-0.515, 0.065, 0.051, 0.056),
        (-0.421, 0.101, 0.103, 0.119),
        (-0.298, 0.143, 0.143, 0.171),
        (-0.1, 0.176, 0.181, 0.206),
        (0.057, 0.194, 0.197, 0.208),
        (0.192, 0.212, 0.211, 0.204),
        (0.26, 0.225, 0.191, 0.179),
        (0.367, 0.253, 0.131, 0.142),
    ],
    "seal": [
        (-0.49, 0.055, 0.045, 0.045),
        (-0.403, 0.077, 0.077, 0.085),
        (-0.231, 0.131, 0.133, 0.134),
        (-0.065, 0.149, 0.153, 0.163),
        (0.062, 0.147, 0.151, 0.149),
        (0.184, 0.138, 0.136, 0.128),
        (0.264, 0.181, 0.103, 0.096),
        (0.365, 0.253, 0.09, 0.089),
    ],
    "lizard": [
        (-0.437, 0.072, 0.036, 0.034),
        (-0.32, 0.074, 0.066, 0.082),
        (-0.182, 0.072, 0.072, 0.119),
        (0.005, 0.072, 0.069, 0.104),
        (0.152, 0.078, 0.072, 0.098),
        (0.249, 0.082, 0.05, 0.068),
        (0.354, 0.082, 0.055, 0.084),
    ],
}


def pelt(m, kind):
    top, flank, bottom, dark, _x, y, r = PALETTES[kind]

    def paint(p, t, j):
        vertical = cos(t)
        pattern = 0.069 * sin(p.x * 52 + sin(t * 3)) + 0.032 * sin(73 * p.y + 5 * p.x)
        c = lerp(flank, top, max(0.0, vertical + pattern) ** 1.72)
        c = lerp(c, bottom, (-vertical - 0.27 + pattern) * 1.69)
        if kind == "tiger":
            w = p.x * 68 + 1.53 * sin(t * 4.2 + p.x * 9) + 1.4 * sin(35 * p.x)
            stripe = (sin(w) + 0.27 * cos(117 * p.x + 3 * t) - 0.36) * 3
            c = lerp(c, dark, min(stripe, (vertical + 0.56 + 0.19 * cos(18 * p.x)) * 5))
        if kind == "antelope":
            c = lerp(c, dark, 1.0 - abs(vertical + 0.29 + 0.13 * sin(p.x * 6)) * 9.0)
        if kind == "wolf":
            c = lerp(c, top, (vertical + 0.02 + pattern - 0.33 * sin(p.x * 9)) * 1.6)
        if kind == "reindeer":
            c = lerp(c, bottom, (p.x - 0.125 + pattern * 0.6) * 7)
        if kind == "bison":
            c = lerp(c, dark, (p.x + 0.12 + pattern * 0.5) * 7.0)
        if kind in ("lizard", "snake", "seal"):
            ripple = sin(73 * p.x + sin(28 * p.z) + 3 * cos(t * 4))
            spots = ripple * cos(t * 6 + sin(p.x * 19))
            c = lerp(c, dark, (spots - 0.3) * 2.1)
            if kind == "lizard":
                c = lerp(c, "f8df71", 1.0 - abs(vertical - 0.42) * 7.0)
        return c

    if kind == "snake":
        body = []
        for i in range(83):
            f = i / 82.0
            lift = max(0.0, (f - 0.81) / 0.19)
            radius = 0.004 + 0.035 * min(1.0, f * 4.0) - 0.011 * lift
            body.append(
                (
                    -0.55 + f * 0.985,
                    radius + 0.07 * lift**2,
                    radius,
                    radius,
                    sin(f * 11.7 - 0.85) * 0.122 * (1.0 - lift),
                )
            )
        m.loft(body, paint, n=16)
        return
    if kind in DEER:
        h, depth, width = {
            "horse": (0.521, 0.184, 0.146),
            "moose": (0.536, 0.191, 0.138),
            "reindeer": (0.492, 0.163, 0.136),
            "antelope": (0.517, 0.133, 0.108),
            "camel": (0.519, 0.154, 0.121),
        }[kind]
        body = [
            (-0.493, h, 0.055, 0.046),
            (-0.446, h + 0.005, depth * 0.76, width * 0.82),
            (-0.36, h + 0.005, depth * 0.95, width),
            (-0.286, h, depth * 0.91, width * 0.96),
            (-0.193, h - 0.014, depth * 0.89, width * 0.94),
            (-0.068, h - 0.02, depth, width * 1.04),
            (0.041, h - 0.012, depth * 1.03, width),
            (0.147, h + 0.012, depth * 1.05, width * 0.95),
            (0.215, h + 0.022, depth * 0.86, width * 0.78),
            (0.253, h + 0.014, depth * 0.52, width * 0.48),
        ]
        if kind == "camel":
            for j, extra in enumerate([0, 0, 0.027, 0.087, 0.164, 0.142, 0.06, 0, 0, 0]):
                a, b, c, d = body[j]
                body[j] = (a, b + extra * 0.47, c + extra * 0.53, d)
            m.loft(
                [
                    (0.442, 0.192, 0.075, 0.076),
                    (0.514, 0.227, 0.098, 0.103),
                    (0.574, 0.272, 0.076, 0.084),
                    (0.632, 0.31, 0.058, 0.068),
                    (0.709, 0.336, 0.049, 0.05),
                    (0.788, 0.36, 0.058, 0.057),
                ],
                flank,
                "y",
            )
        else:
            m.loft(
                [
                    (h - 0.065, 0.142, 0.092, width * 0.64),
                    (h + 0.045, 0.135, 0.139, width * 0.91),
                    (h + 0.136, 0.168, 0.126, width * 0.75),
                    (y - 0.018, 0.24, 0.086, r * 0.84),
                    (y + 0.034, 0.305, 0.066, r * 0.65),
                ],
                bottom if kind == "reindeer" else flank,
                "y",
            )
        if kind == "horse":
            m.path(
                [
                    (-0.07, h + depth * 0.7, 0),
                    (0.07, h + depth + 0.009, 0),
                    (0.14, y + 0.012, 0),
                    (0.22, y + 0.074, 0),
                    (0.329, y + 0.081, 0),
                ],
                [0.012, 0.048, 0.049, 0.04, 0.022],
                dark,
                9,
                0.8,
            )
            for i in range(11):
                u = i / 10
                a = V(
                    (
                        0.042 + u * 0.247,
                        h + depth + 0.017 + (y + 0.07 - h - depth) * u + 0.028 * sin(u * pi),
                        -0.002,
                    )
                )
                m.path(
                    [a, a + V((-0.016, -0.026, 0.032)), a + V((-0.043, -0.119 + 0.04 * u, 0.076))],
                    [0.017, 0.02, 0.002],
                    shade(dark, 1.0 + 0.15 * sin(i * 10)),
                    5,
                )
    else:
        body = PROFILES[kind]
    if kind in ("tiger", "lizard", "seal"):
        # Dense rings carry the coat pattern, the mesh importer reduces them at distance.
        steps = 10 if kind == "tiger" else 5
        body = [
            tuple(a + (b - a) * i / steps for a, b in zip(u, v))
            for u, v in itertools.pairwise(body)
            for i in range(steps)
        ] + body[-1:]
        m.loft(body, paint, n=22)
    else:
        m.loft(body, paint, n=18)
    if kind in ("bison", "boar", "wolf", "bear", "fox"):
        for i in range(13):
            pos = (0.087 + 0.018 * i) if kind != "boar" else -0.187 + i * 0.03
            prev, now = next((a, b) for a, b in itertools.pairwise(body) if b[0] >= pos)
            f = (pos - prev[0]) / (now[0] - prev[0])
            height = (prev[1] + prev[2]) * (1 - f) + (now[1] + now[2]) * f
            m.path(
                [
                    (pos, height - 0.041, 0),
                    (pos - 0.009, height - 0.003, 0),
                    (pos - 0.041, height + 0.003 + 0.008 * sin(i * 4), 0),
                ],
                [0.036, 0.022, 0.002],
                shade(dark if kind == "bison" else top, 1.08 + 0.085 * sin(i * 6)),
                6,
                1.5,
            )


# Hip and shoulder location, haunch width, ankle radius.
STANCE = {
    "wolf": (-0.315, 0.153, 0.403, 0.081, 0.027),
    "fox": (-0.317, 0.139, 0.373, 0.068, 0.024),
    "bear": (-0.312, 0.15, 0.341, 0.103, 0.057),
    "polar bear": (-0.32, 0.132, 0.344, 0.103, 0.051),
    "tiger": (-0.312, 0.169, 0.368, 0.086, 0.036),
    "boar": (-0.311, 0.141, 0.29, 0.085, 0.033),
    "elephant": (-0.333, 0.122, 0.382, 0.095, 0.066),
    "bison": (-0.314, 0.14, 0.41, 0.091, 0.04),
    "horse": (-0.336, 0.141, 0.517, 0.1, 0.029),
    "camel": (-0.34, 0.154, 0.5, 0.081, 0.026),
    "moose": (-0.331, 0.138, 0.526, 0.089, 0.031),
    "reindeer": (-0.315, 0.128, 0.487, 0.08, 0.026),
    "antelope": (-0.34, 0.139, 0.519, 0.071, 0.02),
    "monkey": (-0.298, 0.162, 0.302, 0.072, 0.028),
}


def legs(m, kind, s):
    top, c, light, dark, _, _, _ = PALETTES[kind]
    if kind == "snake":
        return
    if kind in SEA:
        for x, z, w in ((0.167, 0.177, 1.0), (-0.404, 0.06, 0.71)):
            m.loft(
                [
                    (s * z * 0.5, x, 0.098 * w, 0.065 * w, 0.11 * w),
                    (s * z, x - 0.018, 0.07 * w, 0.047 * w, 0.071 * w),
                    (s * (z + 0.064), x - 0.081, 0.087 * w, 0.022 * w, 0.029),
                    (s * (z + 0.129), x - 0.15, 0.077 * w, 0.017 * w, 0.021),
                    (s * (z + 0.177), x - 0.198, 0.024 * w, 0.01, 0.014),
                ],
                dark,
                "z",
                10,
            )
            for i in range(3):
                m.path(
                    [
                        (x - 0.066 + i * 0.024, 0.043, s * (z + 0.05)),
                        (x - 0.214 + i * 0.021, 0.022, s * (z + 0.155)),
                    ],
                    [0.006, 0.003],
                    top,
                    4,
                )
        return
    if kind == "lizard":
        for x in (-0.297, 0.157):
            m.path(
                [(x, 0.074, s * 0.058), (x - 0.081, 0.081, s * 0.151), (x - 0.021, 0.019, s * 0.212)],
                [0.052, 0.037, 0.018],
                c,
            )
            for i in range(5):
                m.path(
                    [
                        (x - 0.021, 0.019, s * 0.212),
                        (x + 0.049 - 0.014 * i, 0.008, s * (0.184 + 0.021 * i)),
                    ],
                    [0.009, 0.002],
                    light,
                    5,
                )
        return
    hip, shoulder, h, w, a = STANCE[kind]
    for front in (False, True):
        x = shoulder if front else hip
        if kind == "monkey" and front:
            h = 0.398
        z = s * w * (1.17 if kind == "elephant" else 0.94)
        shift = 0.024 * s * (1 if front else -1)
        bend = 0.43 if kind in ("bear", "polar bear", "boar", "bison") else 0.8
        knee = x + (-0.042 if front else 0.074) * bend
        hock = x + (0.004 if front else -0.046) * bend + shift
        foot = x + (0.013 if front else -0.004) + shift
        if kind == "elephant":
            knee = x
            hock = x + shift * 0.5
        if kind == "monkey":
            foot = x + shift + 0.117
            hock = foot - 0.016
        hoofed = kind in CLOVEN or kind in ("horse", "camel")
        fur = dark if kind == "bison" and front else c
        ankle = (
            dark
            if kind in ("horse", "fox", "bison", "boar", "monkey")
            else (light if kind in ("moose", "antelope", "wolf", "reindeer", "tiger") else c)
        )
        rows = [
            (h * 1.21, x, w * 0.52, w * 0.44, z * 0.59),
            (h * 0.99, x, w * 1.14, w * 0.77, z * 0.87),
            (h * 0.83, x, w * 1.12, w * 0.86, z * 0.957),
            (h * 0.63, knee, w * 0.8, w * 0.64, z),
            (h * 0.53, knee, a * 1.54, a * 1.39, z),
            (h * 0.34, hock, a * 1.25, a * 1.13, z),
            (h * 0.21, hock, a * 0.87, a * 0.86, z),
            (0.068, foot - 0.01, a * 1.06, a, z),
            (0.031, foot, a * 0.92, a * 0.96, z),
        ]

        def leg_color(p, t, j, fur=fur, ankle=ankle, z=z):
            tint = lerp(fur, ankle, (j - 3.1) / 2.5 + 0.2 * cos(t))
            if kind == "tiger" and j in (1, 3, 5):
                tint = lerp(tint, dark, 0.95 - abs(cos(t)) * 0.88)
            return shade(tint, 1.0 if p.z * s > abs(z) else 0.87)

        m.loft(rows, leg_color, "y", 10)
        if hoofed:
            for j in (-1, 1) if kind in CLOVEN else (0,):
                zz = z + j * 0.57 * a
                b = a * (0.59 if j else 1.16)
                m.loft(
                    [
                        (0.0, foot + 0.016, a * 1.44, b, zz),
                        (0.02, foot + 0.013, a * 1.5, b, zz),
                        (0.053, foot, a, b * 0.87, zz),
                    ],
                    HOOF,
                    "y",
                    8,
                )
        else:
            toes = 3 if kind != "monkey" else 4
            pad = dark if kind in ("fox", "monkey") else ankle
            m.oval((foot + 0.015, 0.029, z), (a * 1.55, 0.032, a * 1.28), pad, 9, 4)
            for i in range(toes):
                zz = z + (i - (toes - 1) * 0.5) * a * 0.69
                toe = foot + 1.33 * a + 0.024 - abs(zz - z) * 0.3
                m.oval(
                    (toe, 0.019, zz),
                    (a * 0.67, 0.019, a * 0.47),
                    light if kind == "elephant" else shade(pad, 0.85),
                    7,
                    4,
                )
                if kind in ("bear", "polar bear", "wolf"):
                    m.path([(toe, 0.02, zz), (toe + a * 0.94, 0.006, zz)], [0.01, 0.001], BLACK, 4)


def tails(m, k):
    top, c, light, dark, _x, _y, _r = PALETTES[k]
    if k in ("fox", "wolf"):
        m.path(
            [
                (-0.333, 0.422, 0),
                (-0.464, 0.394, 0.021),
                (-0.584, 0.305, 0.066),
                (-0.712, 0.205, 0.135),
                (-0.81, 0.171, 0.171),
                (-0.876, 0.181, 0.177),
                (-0.974, 0.24, 0.187),
            ],
            [0.055, 0.066, 0.081, 0.086, 0.074, 0.054, 0.003],
            [top, c, c, c, light, light, light] if k == "fox" else [top, top, c, c, top, dark, dark],
            12,
        )
    elif k == "horse":
        for i in range(7):
            z = (i - 3) * 0.011
            m.path(
                [
                    (-0.426, 0.611, z),
                    (-0.513, 0.564, z),
                    (-0.548, 0.388, z * 1.1),
                    (-0.585 + 0.011 * sin(i), 0.222, z * 1.44),
                    (-0.623 + 0.038 * cos(i * 4), 0.065 + 0.053 * cos(i), z * 1.75),
                ],
                [0.028, 0.031, 0.03, 0.021, 0.004],
                shade(dark, 1.0 + 0.26 * sin(i * 5)),
                6,
            )
    elif k in ("monkey", "tiger"):
        pts = []
        for i in range(28):
            u = i / 27
            if k == "monkey":
                pts.append(
                    (
                        -0.342 - 0.393 * sin(u * 3.21),
                        0.34 + 0.455 * u - 0.081 * sin(u * 5.0),
                        0.065 * sin(u * 3),
                    )
                )
            else:
                pts.append((-0.425 - 0.581 * u, 0.417 - 0.283 * sin(u * 2.52), 0.12 * sin(4.7 * u)))
        m.path(
            pts,
            [0.037 - 0.021 * i / 27 for i in range(28)],
            [dark if i > 24 or (k == "tiger" and i % 4 < 2) else c for i in range(28)],
            9,
        )
    elif k == "lizard":
        m.path(
            [
                (-0.31, 0.064, 0),
                (-0.48, 0.052, 0.025),
                (-0.617, 0.037, 0.111),
                (-0.8, 0.031, 0.139),
                (-0.995, 0.019, 0.092),
                (-1.117, 0.009, -0.07),
            ],
            [0.074, 0.052, 0.039, 0.028, 0.017, 0.002],
            c,
            10,
        )
    elif k in DEER or k in ("elephant", "bison", "boar"):
        short = k in ("reindeer", "moose", "antelope", "boar")
        h = 0.39 if k == "boar" else 0.539
        end = h - 0.154 if short else 0.154
        m.path(
            [
                (-0.397, h, 0),
                (-0.474, h + 0.014, 0),
                (-0.535, h - 0.069, 0),
                (-0.548, end + 0.053, 0.049),
                (-0.573, end, 0.05),
                (-0.564, end - 0.059, 0.057),
            ],
            [0.022, 0.021, 0.016, 0.013, 0.028, 0.002],
            [c, c, c, light if short else dark, dark, dark],
        )


def antlers(m, k, head, r, s):
    if k == "bison":
        m.path(
            [
                head + V((0.018, 0.066, 0.085 * s)),
                head + V((0.036, 0.092, 0.166 * s)),
                head + V((0.066, 0.118, 0.201 * s)),
                head + V((0.084, 0.188, 0.18 * s)),
            ],
            [0.034, 0.026, 0.017, 0.001],
            ["82613d", IVORY, IVORY, "403028"],
            9,
        )
    elif k in ("moose", "reindeer", "antelope"):
        root = head + V((-0.015, r * 0.72, r * 0.51 * s))
        if k == "moose":
            m.path(
                [root, root + V((0.01, 0.024, s * 0.106)), root + V((-0.013, 0.084, s * 0.188))],
                [0.021, 0.028, 0.058],
                "ad8058",
                8,
                0.55,
            )
            m.loft(
                [
                    (root.z + s * 0.12, root.x, 0.046, 0.017, root.y + 0.046),
                    (root.z + s * 0.204, root.x - 0.035, 0.13, 0.025, root.y + 0.097),
                    (root.z + s * 0.261, root.x - 0.056, 0.149, 0.022, root.y + 0.157),
                    (root.z + s * 0.297, root.x - 0.081, 0.121, 0.009, root.y + 0.192),
                ],
                "c49969",
                "z",
                10,
            )
            for i in range(6):
                a = root + V((-0.189 + i * 0.047, 0.154, 0.253 * s))
                m.path(
                    [
                        a,
                        a + V((-0.015, 0.051, 0.05 * s)),
                        a + V((0.021, 0.096 + 0.032 * sin(i * 4), 0.077 * s)),
                    ],
                    [0.022, 0.018, 0.001],
                    ["b08858", "d3aa74", IVORY],
                    6,
                )
        elif k == "reindeer":
            pts = [
                root,
                root + V((-0.087, 0.061, 0.071 * s)),
                root + V((-0.173, 0.137, 0.109 * s)),
                root + V((-0.173, 0.238, 0.14 * s)),
                root + V((-0.071, 0.349, 0.124 * s)),
            ]
            m.path(pts, [0.018, 0.017, 0.015, 0.011, 0.002], "c69568")
            for i, v in enumerate(pts[:-1]):
                m.path(
                    [v, v + V((0.076, 0.038, 0.03 * s)), v + V((0.119, 0.095, 0.017 * s))],
                    [0.013, 0.01, 0.001],
                    ["b58963", "e3c18d", IVORY],
                    6,
                )
        else:
            m.path(
                [
                    root,
                    root + V((-0.062, 0.099, 0.057 * s)),
                    root + V((-0.078, 0.181, 0.063 * s)),
                    root + V((-0.044, 0.259, 0.041 * s)),
                ],
                [0.021, 0.016, 0.011, 0.001],
                HOOF,
            )


def face(m, k):
    top, c, light, dark, x, y, r = PALETTES[k]
    H = V((x, y, 0))

    def at(a, b, d=0):
        return H + V((a, b, d)) * r

    if k in ("snake", "lizard"):
        m.loft(
            [
                (x - r, y, r * 0.54, r * 0.8),
                (x, y, r * 0.94, r * 1.1),
                (x + r * 0.82, y - 0.009, r * 0.69, r * 0.91),
                (x + r * 1.62, y - 0.014, r * 0.29, r * 0.47),
            ],
            lambda p, t, j: lerp(c, light, -cos(t) * 1.6),
            "x",
            12,
        )
        for s in (-1, 1):
            m.path(
                [at(0.6, -0.26, 0.89 * s), at(1.63, -0.43, 0.34 * s), at(1.68, -0.46, 0)], 0.003, dark, 5
            )
            if k == "snake":
                m.path(
                    [at(1.5, -0.35), at(2.4, -0.23), at(2.78, -0.19, 0.25 * s)],
                    [0.004, 0.003, 0.001],
                    "ad3b38",
                    5,
                )
    elif k == "elephant":
        m.oval(H, (r, r * 1.07, r), c, 14, 9)
        m.path(
            [
                at(0.49, 0.31),
                at(0.866, -0.14),
                at(0.979, -0.721),
                at(0.95, -1.47),
                at(1.07, -2.14),
                at(1.42, -2.41),
                at(1.77, -2.26),
                at(1.83, -1.97),
            ],
            [0.104, 0.079, 0.065, 0.051, 0.041, 0.034, 0.029, 0.028],
            c,
            12,
        )
        for j in range(9):
            a = at(0.964, -0.656 - j * 0.163)
            rr = 0.066 - j * 0.003
            m.path(
                [
                    a + V((rr * 0.59, -0.001, -rr * 0.7)),
                    a + V((rr * 0.96, 0, 0)),
                    a + V((rr * 0.59, -0.001, rr * 0.7)),
                ],
                0.003,
                top,
                5,
            )
        for s in (-1, 1):
            m.loft(
                [
                    (0.29, 0.191, 0.013, 0.028, 0.202 * s),
                    (0.338, 0.176, 0.057, 0.046, 0.221 * s),
                    (0.468, 0.179, 0.116, 0.061, 0.245 * s),
                    (0.585, 0.167, 0.119, 0.078, 0.213 * s),
                    (0.644, 0.176, 0.072, 0.054, 0.181 * s),
                    (0.655, 0.19, 0.015, 0.016, 0.156 * s),
                ],
                lambda p, t, j: lerp(top, "cb9b84", 0.56 * abs(sin(t)) + 0.15 * cos(j * 2.7)),
                "y",
                14,
            )
            m.path(
                [
                    at(0.56, -0.41, 0.4 * s),
                    at(0.981, -0.77, 0.57 * s),
                    at(1.55, -1.015, 0.82 * s),
                    at(1.983, -0.91, 0.866 * s),
                    at(2.28, -0.587, 0.758 * s),
                ],
                [0.03, 0.027, 0.02, 0.012, 0.001],
                ["b39262", IVORY, "fff1c8", IVORY, IVORY],
                9,
            )
    else:
        skull = dark if k == "bison" else c
        m.oval(H, (r * 1.06, r, r), skull, 14, 8, -0.25)
        if k in DEER or k == "boar":
            d = {
                "antelope": 1.68,
                "moose": 1.84,
                "horse": 1.67,
                "reindeer": 1.72,
                "camel": 1.535,
                "boar": 1.8,
            }[k]
            drop = {
                "horse": 1.41,
                "antelope": 1.21,
                "reindeer": 1.115,
                "moose": 1.09,
                "camel": 0.42,
                "boar": 0.635,
            }[k]
            nose = at(d, -drop)
            lip = top if k == "camel" else "342523" if k != "boar" else "9b5b4b"
            m.loft(
                [
                    (x - 0.2 * r, y - 0.25 * r, 0.76 * r, 0.8 * r),
                    (x + 0.58 * r, y - 0.29 * r, 0.84 * r, 0.797 * r),
                    (x + 0.76 * r, y - drop * 0.559 * r, 0.75 * r, 0.69 * r),
                    (nose.x - 0.18 * r, nose.y + 0.087 * r, 0.548 * r, 0.615 * r),
                    (nose.x + 0.24 * r, nose.y, 0.363 * r, 0.476 * r),
                ],
                lambda p, t, j: lerp(c, lip, (j - 2.25) * 0.46),
                "x",
            )
            m.oval(nose, (r * 0.439, r * 0.432, r * 0.59), lip, 10, 6, 0.22)
            if k == "horse":
                m.path(
                    [at(0.64, 0.622), at(1.02, 0.16), at(1.283, -0.456), at(1.63, -1.0)],
                    [0.031, 0.019, 0.012, 0.022],
                    light,
                    6,
                )
            if k in ("camel", "moose"):
                m.path([at(0.22, -0.66), at(0.35, -1.433), at(0.24, -1.97)], [0.044, 0.034, 0.003], top, 7)
            for s in (-1, 1):
                m.oval(
                    nose + V((0.232, 0.101, 0.462 * s)) * r,
                    (r * 0.131, r * 0.089, r * 0.084),
                    BLACK,
                    8,
                    4,
                    0.65,
                )
                m.path(
                    [
                        nose + V((-0.39, -0.147, 0.563 * s)) * r,
                        nose + V((0.207, -0.21, 0.434 * s)) * r,
                        nose + V((0.35, -0.196, 0)) * r,
                    ],
                    r * 0.026,
                    BLACK,
                    4,
                )
                if k == "boar":
                    m.path(
                        [at(1.02, -0.87, 0.52 * s), at(1.34, -0.6, 0.713 * s), at(1.226, -0.28, 0.75 * s)],
                        [0.018, 0.012, 0.002],
                        IVORY,
                    )
        elif k in SEA:
            for s in (-1, 1):
                m.oval(at(0.854, -0.264, 0.283 * s), (r * 0.426, r * 0.371, r * 0.431), light, 10, 6)
                if k == "walrus":
                    m.path(
                        [
                            at(0.848, -0.419, 0.429 * s),
                            at(0.918, -0.89, 0.492 * s),
                            at(0.999, -1.357, 0.49 * s),
                            at(1.127, -1.635, 0.472 * s),
                        ],
                        [0.027, 0.023, 0.016, 0.006],
                        ["d19d62", IVORY, "fff2cf", IVORY],
                        9,
                    )
                for i in range(8):
                    m.path(
                        [
                            at(1.08, -0.167 - 0.049 * i, 0.422 * s),
                            at(1.27, -0.32 - 0.043 * i, (0.51 + i * 0.055) * s),
                            at(1.286, -0.62 - 0.049 * i, (0.621 + i * 0.06) * s),
                        ],
                        [0.0024, 0.0018, 0.00034],
                        IVORY,
                        4,
                    )
        else:
            long = k in ("wolf", "fox", "bear", "polar bear")
            snout = 1.38 if long else 1.03
            tint = light if k != "bison" else "664032"
            m.oval(at(0.648, -0.504), (r * 0.668, r * 0.372, r * 0.53), tint, 11, 5)
            m.oval(
                at(0.889 if long else 0.65, -0.248),
                (r * (0.711 if long else 0.513), r * 0.457, r * 0.573),
                tint if k not in ("wolf", "fox") else c,
                12,
                6,
                -0.102,
            )
            if k in ("fox", "wolf", "tiger", "bison"):
                for s in (-1, 1):
                    for j in range(4):
                        m.path(
                            [
                                at(-0.277 + 0.212 * j, -0.078, 0.563 * s),
                                at(-0.457 + 0.215 * j, -0.383, 0.817 * s),
                                at(-0.634 + 0.228 * j, -0.647 - 0.113 * j, 0.885 * s),
                            ],
                            [0.038, 0.033, 0.001],
                            [c, lerp(c, tint, 0.58), tint],
                            7,
                        )
            if k == "bison":
                for i in range(7):
                    m.path(
                        [
                            at(0.218, -0.688, (i - 3) * 0.131),
                            at(0.077, -1.138, (i - 3) * 0.159),
                            at(-0.07, -1.85 + abs(i - 3) * 0.154, (i - 3) * 0.17),
                        ],
                        [0.04, 0.031, 0.003],
                        dark,
                    )
            if k == "tiger":
                for j in range(3):
                    for s in (-1, 1):
                        m.path(
                            [
                                at(-0.471 + j * 0.311, 0.751, 0.271 * s),
                                at(-0.356 + j * 0.29, 0.594, 0.711 * s),
                                at(-0.588 + j * 0.29, -0.091, 0.985 * s),
                            ],
                            [0.012, 0.013, 0.004],
                            BLACK,
                            6,
                        )
            if k == "monkey":
                for s in (-1, 1):
                    m.oval(at(0.605, 0.142, 0.412 * s), (r * 0.39, r * 0.526, r * 0.491), light, 10, 6)
            m.oval(at(snout + 0.142, -0.155), (r * 0.198, r * 0.171, r * 0.3), BLACK, 9, 5, 0.12)
            for s in (-1, 1):
                m.path(
                    [
                        at(snout + 0.121, -0.21),
                        at(snout + 0.082, -0.392, 0.285 * s),
                        at(0.944, -0.553, 0.501 * s),
                    ],
                    r * 0.029,
                    BLACK,
                    5,
                )
        if k in SEA:
            m.oval(at(1.082, 0.04), (r * 0.172, r * 0.149, r * 0.248), BLACK, 10, 5)
        elif k != "elephant":
            for s in (-1, 1):
                if k in ("monkey", "tiger", "bear", "polar bear", "camel", "bison"):
                    base = at(
                        -0.139, 0.28 if k == "monkey" else 0.744, 0.921 * s if k == "monkey" else 0.66 * s
                    )
                    m.oval(base, (r * 0.211, r * 0.316, r * 0.32), dark if k == "tiger" else c, 9, 5)
                    m.oval(
                        base + V((0.137, 0.026, 0.097 * s)) * r,
                        (r * 0.114, r * 0.194, r * 0.204),
                        "c68b6f" if k == "monkey" else top,
                        8,
                        4,
                    )
                else:
                    tall = 1.796 if k == "fox" else 1.48 if k in ("horse", "wolf") else 1.16
                    p = at(-0.179, 0.413, 0.57 * s)
                    tip = at(-0.488, tall, (0.891 if k in ("fox", "wolf", "horse") else 1.56) * s)
                    mid = p.lerp(tip, 0.557)
                    m.path([p, mid, tip], [0.031, 0.028, 0.003], [c, top, dark], 8, 1.12)
                    m.path(
                        [
                            p + V((0.023, 0.01, 0)),
                            mid + V((0.021, 0.001, 0)),
                            tip.lerp(mid, 0.28) + V((0.011, 0, 0)),
                        ],
                        [0.015, 0.014, 0.001],
                        "7f4b43",
                        6,
                    )
                antlers(m, k, H, r, s)
    for s in (-1, 1):
        a, b, d = (0.529, 0.143, 0.795)
        if k in ("monkey", "tiger", "wolf", "fox"):
            a, b, d = (0.758, 0.166, 0.647)
        if k == "elephant":
            a, b, d = (0.671, 0.08, 0.742)
        if k == "snake" or k == "lizard":
            a, b, d = (0.412, 0.254, 0.91)
        if k == "monkey":
            a, b, d = (0.925, 0.182, 0.479)
        e = at(a, b, d * s)
        rad = r * (0.138 if k in SEA + ("monkey", "fox", "snake", "antelope") else 0.106)
        direction = V((0.59, 0, s * 0.807))
        m.oval(e, (rad * 1.32, rad * 1.12, rad), BLACK, 9, 5)
        m.oval(
            e + direction * rad * 0.61,
            (rad * 0.77, rad * 0.741, rad * 0.64),
            "bc7424" if k not in SEA else "50392a",
            8,
            5,
        )
        m.oval(e + direction * rad * 0.951, (rad * 0.46, rad * 0.603, rad * 0.49), "130e14", 8, 4)
        m.oval(e + direction * rad * 1.312 + V((0.081, 0.32, 0)) * rad, (rad * 0.248,) * 3, "fff7e2", 6, 3)
        if k == "tiger":
            for j in range(3):
                m.path(
                    [
                        at(0.267, 0.381 - 0.192 * j, 0.872 * s),
                        at(0.472, 0.245 - 0.193 * j, 0.88 * s),
                        at(0.597, 0.169 - 0.15 * j, 0.796 * s),
                    ],
                    [0.005, 0.009, 0.001],
                    BLACK,
                    6,
                )
        if k in ("antelope", "wolf", "fox", "tiger", "reindeer"):
            m.path(
                [at(0.32, 0.43, 0.796 * s), e + V((0.002, 0.021, 0)), at(0.895, 0.19, 0.416 * s)],
                [0.004, 0.01, 0.004],
                light,
                6,
            )


def sculpt(m):
    k = m.name
    pelt(m, k)
    for s in (-1, 1):
        legs(m, k, s)
    tails(m, k)
    face(m, k)
