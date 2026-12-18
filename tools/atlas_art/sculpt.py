"""Blender sculpting primitives in gameplay coordinates (+X forward, +Y up)."""

import itertools
import math
import random
from math import cos, pi, sin, tau

import bmesh
import bpy
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree


def rgb(c):
    if isinstance(c, str):
        return tuple(v / 255 for v in bytes.fromhex(c))
    return c


def lerp(a, b, t):
    t = min(1.0, max(t, 0.0))
    return tuple(i * (1 - t) + j * t for i, j in zip(rgb(a), rgb(b)))


def shade(c, k):
    return tuple(min(1.0, max(0.0, v * k)) for v in rgb(c))


def radial(t, r, h=0):
    return V((r * cos(t), h, r * sin(t)))


class Sculpt:
    def __init__(self, name, far=False):
        self.name = name
        self.far = far
        self.rng = random.Random(name)
        self.v, self.f, self.c, self.smooth = [], [], [], []

    def vertex(self, p, color):
        self.c.append(rgb(color))
        self.v.append((p[0], -p[2], p[1]))
        return len(self.v) - 1

    def face(self, verts, smooth=False):
        self.f.append(tuple(verts))
        self.smooth.append(smooth)

    def skin(self, rings, smooth=True, caps=True):
        if caps:
            self.face(reversed(rings[0]))
            self.face(rings[-1])
        for a, b in itertools.pairwise(rings):
            for i in range(len(a)):
                self.face([a[i - 1], a[i], b[i], b[i - 1]], smooth)

    def loft(self, rows, color, axis="x", n=14, smooth=True, exponent=1.0):
        """Cross sections (axis, first offset, first radius, second radius, second offset).
        Colour functions receive the actual vertex, section angle and section index."""
        rings = []
        for j, row in enumerate(rows):
            pos, p, a, b = row[:4]
            q = row[4] if len(row) > 4 else 0
            ring = []
            for i in range(n):
                t = i * tau / n

                def wave(x):
                    return math.copysign(abs(x) ** exponent, x)

                u, v = p + a * wave(cos(t)), q + b * wave(sin(t))
                pt = V({"x": (pos, u, v), "y": (u, pos, v), "z": (u, v, pos)}[axis])
                tint = color(pt, t, j) if callable(color) else color
                ring.append(self.vertex(pt, tint))
            rings.append(ring)
        self.skin(rings, smooth)

    def oval(self, p, size, color, n=10, m=6, lean=0.0, yaw=0.0, rough=0.0, smooth=True):
        cx, cy, cz = p
        a, b, d = size
        rings = []
        for j in range(m + 1):
            t = (j / m - 0.5) * 3.04
            ring = []
            for i in range(n):
                phi = tau * (i + 0.22 * (j % 2)) / n
                k = 1 + self.rng.uniform(-rough, rough) if rough else 1
                x, y, z = a * cos(phi) * cos(t) * k, b * sin(t) * k, d * sin(phi) * cos(t) * k
                x, y = x * cos(lean) - y * sin(lean), x * sin(lean) + y * cos(lean)
                pt = (cx + x * cos(yaw) - z * sin(yaw), cy + y, cz + x * sin(yaw) + z * cos(yaw))
                ring.append(self.vertex(pt, shade(color, (0.94 + 0.10 * sin(t)) * (1.0 + (k - 1) * 0.65))))
            rings.append(ring)
        self.skin(rings, smooth)

    def path(self, pts, radii, color, n=7, flat=1.0, smooth=True):
        pts = list(map(V, pts))
        if isinstance(radii, (float, int)):
            radii = [radii] * len(pts)
        rings = []
        u = V((0, 0, 1))
        for j, p in enumerate(pts):
            tangent = (pts[min(j + 1, len(pts) - 1)] - pts[max(0, j - 1)]).normalized()
            if abs(u.dot(tangent)) > 0.97:
                u = tangent.orthogonal()
            u = tangent.cross(u).cross(tangent).normalized()
            v = tangent.cross(u)
            ring = []
            for i in range(n):
                t = tau * i / n + (pi / 4 if n == 4 else 0.0)
                q = p + (u * cos(t) * flat + v * sin(t)) * radii[j]
                tint = color[j] if isinstance(color, list) else color
                ring.append(self.vertex(q, shade(tint, 1.0 + 0.045 * cos(t * 3))))
            rings.append(ring)
        self.skin(rings, smooth)

    def build(self, mat):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        me.update()
        for p, s in zip(me.polygons, self.smooth):
            p.use_smooth = s
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method="BEAUTY")
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.normal_update()
        # Bake local occlusion into paint once. No screen-space pass on phones.
        tree = BVHTree.FromBMesh(bm)
        attr = bm.verts.layers.float_color.new("Pigment")
        bm.verts.index_update()
        for vert, c in zip(bm.verts, self.c):
            normal = vert.normal
            origin = vert.co + normal * 0.00045
            u = normal.orthogonal().normalized()
            v = normal.cross(u)
            occlusion = 0.0
            for k in range(7):
                t = tau * k / 7
                d = normal * 0.66 + u * cos(t) + v * sin(t)
                dist = tree.ray_cast(origin, d, 0.092)[3]
                if dist is not None:
                    occlusion += 1.0 - dist / 0.092
            light = (0.985 + 0.05 * normal.z) * (1.0 - 0.034 * occlusion)
            vert[attr] = (*[max(0.0003, x) ** 2.2 for x in shade(c, light)], 1.0)
        bm.to_mesh(me)
        bm.free()
        me.update()
        me.color_attributes.active_color_index = 0
        me.materials.append(mat)
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(obj)
        return obj
