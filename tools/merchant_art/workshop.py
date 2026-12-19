"""Blender merchant assets. Axes here use Godot metres with the bow on +Z."""

import sys
from math import cos, pi, sin
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "atlas_art"))
from sculpt import Sculpt, V, shade
from sculpt import lerp as lerp

OAK = "89502b"
PLANK = "b88046"
BRIGHT = "e1ac63"
DARK = "492b21"
ROPE = "dfb979"
RED = "a73d2b"
TEAL = "24646c"
INK = "20323e"
IRON = "474443"
GOLD = "e5a749"
LINEN = "f6e5bb"
WHITE = "f3efe0"
GLASS = "467989"
BLACK = "23232a"
# A reserved blue pigment lets the game apply the owner's heraldry.
FLAG = "1124f0"


class Part(Sculpt):
    def __init__(self, name, origin=(0, 0, 0)):
        super().__init__(name)
        self.origin = origin

    def box(self, p, size, color, bevel=0.075, lean=0.0, yaw=0.0):
        a, b, d = V(size) * 0.5
        outline = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        rings = []
        profile = (
            [(-1, 1, 0.8), (1, 1, 1.0)]
            if bevel == 0
            else [(-1, 0.94, 0.71), (-1 + bevel, 1, 0.86), (1 - bevel, 1, 1.0), (1, 0.94, 1.12)]
        )
        for h, k, light in profile:
            ring = []
            for dx, dz in outline:
                x, y, z = a * dx * k, h * b, d * dz * k
                z, y = z * cos(lean) - y * sin(lean), z * sin(lean) + y * cos(lean)
                ring.append(
                    self.vertex(
                        V(p) + V((x * cos(yaw) + z * sin(yaw), y, z * cos(yaw) - x * sin(yaw))),
                        shade(color, light),
                    )
                )
            rings.append(ring)
        self.skin(rings, False)

    def beam(self, a, b, r, c, round=False):
        self.path([a, b], r, c, 7 if round else 4, smooth=round)

    def line(self, a, b, slack=0.04, r=0.013, c=ROPE):
        self.path(
            [V(a).lerp(V(b), u) + V((0, -slack * sin(u * pi), 0)) for u in (0, 0.25, 0.5, 0.75, 1)], r, c, 4
        )

    def wall(self, rows, c, depth):
        # Swept closed strip. Each row is the two edges of the visible face.
        rings = []
        for j, (a, b) in enumerate(rows):
            ink = c[j] if isinstance(c, list) else c
            rings.append(
                [
                    self.vertex(v, shade(ink, k))
                    for v, k in [(V(a), 1.0), (V(b), 1.0), (V(b) + V(depth), 0.78), (V(a) + V(depth), 0.78)]
                ]
            )
        self.skin(rings, False)

    def cask(self, p, h, jar=False):
        x, y, z = p
        if jar:
            prof = [
                (0, 0.12),
                (0.15, 0.193),
                (0.59, 0.273),
                (0.74, 0.246),
                (0.862, 0.102),
                (0.973, 0.099),
                (1, 0.148),
            ]
            c = "c0683a"
            for side in (-1, 1):
                self.path(
                    [
                        V(p) + V((side * u, v, 0)) * h
                        for u, v in ((0.09, 0.92), (0.207, 0.905), (0.248, 0.83), (0.225, 0.685))
                    ],
                    0.025 * h,
                    "df874c",
                    5,
                )
        else:
            prof = [(0, 0.33), (0.08, 0.35), (0.49, 0.39), (0.96, 0.35), (1, 0.328)]
            c = PLANK
        self.loft(
            [(y + b * h, x, h * w, h * w, z) for b, w in prof],
            lambda p, t, i: shade(c, 0.91 + 0.114 * sin(t * 4.8) + 0.091 * cos(i * 2)),
            "y",
            12,
            False,
        )
        for b, w in (
            [(0.682, 0.272), (0.949, 0.113)] if jar else [(0.114, 0.363), (0.496, 0.403), (0.882, 0.371)]
        ):
            self.loft(
                [(y + h * (b + j), x, h * w, h * w, z) for j in (0, 0.047)], DARK if jar else IRON, "y", 12
            )
        self.loft(
            [
                (y + h * v, x, h * (0.107 if jar else 0.316), h * (0.107 if jar else 0.316), z)
                for v in (0.985, 1.011)
            ],
            OAK if jar else BRIGHT,
            "y",
            12,
        )

    def crate(self, p, w, c=PLANK):
        x, y, z = p
        self.box((x, y + w * 0.5, z), (w, w, w), c)
        for s in (-1, 1):
            self.box((x + s * w * 0.37, y + 0.508 * w, z), (w * 0.072, w * 1.022, w * 1.031), OAK, 0)
            self.beam(
                (x + s * 0.512 * w, y + 0.1 * w, z - 0.4 * w),
                (x + s * 0.512 * w, y + 0.9 * w, z + 0.4 * w),
                w * 0.054,
                BRIGHT,
            )

    def bale(self, p, w, c=LINEN):
        x, y, z = p
        self.oval((x, y + w * 0.336, z), (w * 0.49, w * 0.368, w * 0.477), c, 9, 6, 0.032)
        self.path(
            [(x, y + 0.61 * w, z), (x, y + 0.69 * w, z), (x + 0.034 * w, y + 0.768 * w, z)],
            [0.108 * w, 0.063 * w, 0.116 * w],
            c,
            7,
        )
        self.path([(x, y + 0.66 * w, z), (x, y + 0.696 * w, z)], w * 0.082, OAK, 7)
        self.line((x, y + 0.68 * w, z), (x + 0.16 * w, y + 0.59 * w, z + 0.15 * w), 0.015, w * 0.019, OAK)


def export():
    import hulls
    import wagons

    out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    glb = out / "glb"
    glb.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    mat = bpy.data.materials.new("Painted pine, sailcloth and metal")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.79
    attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Pigment"
    attr.location = (-340, 120)
    mat.node_tree.links.new(attr.outputs["Color"], shader.inputs["Base Color"])
    import navy
    for age in range(7):
        designs = [("sea", hulls.make)] if "--navy" in sys.argv else [("road", wagons.make), ("sea", hulls.make)]
        if age in (1, 2):
            designs.extend((k, lambda a, k=k: navy.make(k, a)) for k in navy.KINDS if k != "ram_galley" or age == 2)
        for row, (mode, make) in enumerate(designs):
            name = "%s_%d" % (mode, age)
            objs = []
            for part in make(age):
                obj = part.build(mat)
                assert not obj.data.validate(), name
                # Stable identifiers even when many hulls are in the same Blender file.
                obj.name = name + "_" + part.name
                obj.data.name = obj.name
                x, y, z = part.origin
                obj.location = (x, -z, y)
                obj.select_set(True)
                objs.append(obj)
            bpy.context.view_layer.objects.active = objs[0]
            res = bpy.ops.export_scene.gltf(
                filepath=str(glb / (name + ".glb")),
                export_format="GLB",
                use_selection=True,
                export_animations=False,
                export_cameras=False,
                export_lights=False,
                export_vertex_color="ACTIVE",
                export_materials="EXPORT",
                export_yup=True,
            )
            assert "FINISHED" in res
            print(name, sum(len(o.data.polygons) for o in objs), flush=True)
            for obj in objs:
                obj.select_set(False)
                obj.location += V(((age - 3) * 7.4, row * 14 - 5, 0))
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.shading.color_type = "VERTEX"
            view.shading.show_cavity = True
            view.overlay.show_overlays = False
            view.region_3d.view_distance = 40
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "Merchants.blend"), compress=True)


if __name__ == "__main__":
    export()
