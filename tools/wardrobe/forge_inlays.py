"""Blender 4.3: folded crests, bird mask and collar fasteners for the fitted forge.

blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/forge_inlays.py
Optional: -- /tmp/forge.blend to also save a separated, editable modelling board.
All coordinates below are in millimetres, in the unposed character's frame.
The export keeps indexed triangles and paint slots, not a second animated scene.
"""
from pathlib import Path
from math import sin, cos, pi
import sys
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
ROOT = Path(__file__).resolve().parents[2]
SLOTS = {
    "fibre": (0.50, .080, .032), "shadow": (.16, .025, .02),
    "stripe": (.84, .50, .18), "rim": (.78, .44, .12),
    "inlay": (.16, .24, .33), "clasp": (.65, .34, .095),
    "under": (.043, .032, .027), "stone": (.22, .39, .37),
}
PAINT = {}
for key, colour in SLOTS.items():
    material = bpy.data.materials.new(name=key.title())
    material.diffuse_color = (*colour, 1)
    PAINT[key] = material

parts = []


class Part:
    def __init__(self, name, limit):
        self.name, self.limit = name, limit
        self.points, self.faces, self.tags = [], [], []
        self.table = {}

    def point(self, point):
        key = tuple(round(v * 100) for v in point)
        if key not in self.table:
            self.table[key] = len(self.points)
            x, y, z = [v / 100000 for v in key]
            self.points.append((x, -z, y))
        return self.table[key]

    def add(self, ink, *points):
        indices = [self.point(p) for p in points]
        if len(set(indices)) != len(indices):
            raise ValueError(f"{self.name}: duplicate point on face")
        self.faces.append(indices)
        self.tags.append(ink)

    def bake(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points, [], self.faces)
        for material in PAINT.values():
            mesh.materials.append(material)
        for face, tag in zip(mesh.polygons, self.tags):
            face.material_index = list(PAINT).index(tag)
        assert not mesh.validate(), self.name
        mesh.update()
        mesh.calc_loop_triangles()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = (.48 * (len(parts) % 3), 0, -.38 * (len(parts) // 3))
        assert len(mesh.loop_triangles) <= self.limit
        points = []
        triangles = []
        for v in mesh.vertices:
            points.extend([round(i * 100000) for i in (v.co.x, v.co.z, -v.co.y)])
        for tri in mesh.loop_triangles:
            assert tri.area > 1e-10
            a, b, c = tri.vertices
            triangles.extend([a, c, b, tri.material_index])
        parts.append((self.name, points, triangles))
        print(f"{self.name}: {len(mesh.vertices)} positions, {len(mesh.loop_triangles)} triangles")


def plume(far):
    # S-curved, split vanes on a shared quill. Different curvatures let the
    # shorter vanes frame the centre instead of all ending on a cone.
    part = Part("plume_far" if far else "plume", 50 if far else 380)
    sample = [0, .47, 1] if far else [0, .21, .38, .52, .56, .71, .76, .9, 1]
    for i in ([-4, -2, 0, 2, 4] if far else range(-4, 5)):
        s = i / 4
        reach = 188 - abs(s) * 70 + 13 * cos(i * 2.45)
        sweep = 184 - abs(s) * 68 + 40 * sin(i * 1.97)
        lean = 84 * s + 5 * sin(i * 1.7)
        prev = None
        for j, t in enumerate(sample):
            center = Vector((lean * (.08 + .92 * t ** 1.21),
                             -7 + reach * sin(2.27 * t) + 10 * t,
                             11 * sin(4.25*t) - sweep*t*t))
            width = 3 + 22 * sin(t * pi) ** .68
            bar = Vector((width, -width * (.6 * t + .12) * s, -width * sin(i * 2.04) * .63))
            fold = Vector((0, -t, -.88)) * .37 * width
            a = center - bar * (.46 if j == 4 and not far else 1.) + fold
            b = center + bar * (.34 if j == 6 and not far else .86) + fold
            if prev:
                left, mid, right = prev
                hi = "fibre" if j < len(sample) - 2 or i % 2 else "stripe"
                lo = "shadow" if j < len(sample) - 2 or i % 2 else "fibre"
                if t == 1:
                    part.add(hi, left, mid, center)
                    part.add(lo, mid, right, center)
                else:
                    part.add(hi, left, mid, center, a)
                    part.add(lo, mid, right, b, center)
                if not far and 1 < j < len(sample) - 1:
                    glint = Vector((0, .38, .56))
                    part.add("stripe", mid + glint, mid.lerp(right,.08) + glint, center.lerp(b,.08) + glint, center + glint)
            prev = (a, center, b)
    part.bake()


def brush(far):
    # Full sculpted cross-section: flared bound comb below, convex split locks
    # above. Slightly longer at the trailing edge in profile.
    part = Part("brush_far" if far else "brush", 122 if far else 460)
    count = 8 if far else 26
    for i in range(count + 1):
        u = i/count
        angle = (u - .5) * 2.02
        axis = Vector((0,cos(angle),-sin(angle)))
        tangent = Vector((0,-sin(angle),-cos(angle)))
        side = Vector((1,0,0))
        root = (axis - Vector((0,1,0))) * 124
        rise = 98 + 24 * sin(pi*u) + 11*u + (0 if far else 5*cos(i*2.35))
        top = root + axis*rise + tuft_sweep(u)*tangent
        width = 19 + 6*sin(pi*u)
        foot = root - axis*4
        ring = [foot - side*9, foot + side*9, root + side*15 + axis*16,
                top + side * (.64*width), top + axis*6, top-side*(.64*width),
                root-side*15 + axis*16]
        if i:
            fibre = "stripe" if not far and i in (3, 5, 22, 24) else ("shadow" if i % 3 == 1 else "fibre")
            for j, ink in enumerate(["inlay","rim",fibre,fibre,fibre,fibre,"rim"]):
                k = (j+1)%7
                part.add(ink, last[j], last[k], ring[k], ring[j])
            if not far:
                for j in [3,5]:
                    tip = ring[j].lerp(last[j], .38) + axis*(10 + 3*sin(i+j)) + tangent*6
                    part.add(fibre, last[j], ring[j], tip + side*(3 if j==3 else -3))
        if i == 0 or i == count:
            for j in range(1,6):
                part.add("rim" if j in (1,5) else "fibre", ring[0], ring[j], ring[j+1])
        last = ring
    part.bake()


def tuft_sweep(u):
    return 17 * sin(pi*u) + u ** 3 * 24


def raven():
    # Coordinates are unfolded distance along the eyebrow band, height above
    # the seam and the relief; Godot wraps the mask around each live crown.
    part = Part("raven", 178)
    for s in [-1,1]:
        def pt(x,y,z):
            return Vector((x*s, y, z))
        outline = [(0,40,0),(12,23,1),(18,6,2),(9,-5,7),(0,-15,21)]
        spine = [(0,40,0),(0,21,24),(0,10,27),(0,-5,27),(0,-15,21)]
        for i in range(4):
            q = [pt(*outline[i]),pt(*outline[i+1]),pt(*spine[i+1]),pt(*spine[i])]
            part.add(["rim","inlay","clasp","rim"][i], *dict.fromkeys(map(tuple,q)))
        # Swept overlapping barbs hug the band and rise towards the temples.
        for j in range(7):
            x = 5+j*13
            y = 2+12*sin((j+.2)*.57)
            length = 30-7*j/6
            peak = pt(x+length*.46,y+6,21-j*.65)
            frame = [pt(x,y-5,0),pt(x+4,y+12,7),pt(x+length,y+16,9),pt(x+length*.61,y,10)]
            for k, colour in enumerate(["under","rim","clasp","inlay"]):
                part.add(colour,frame[k],frame[(k+1)%4],peak)
        eye = pt(7,10,16)
        ring = [eye+pt(4*cos(i*pi*.25),3.7*sin(i*pi*.25),0) for i in range(8)]
        for i in range(8):
            part.add("stone",ring[i-1],ring[i],eye+pt(0,0,8))
    part.bake()


def clasp(style):
    # Local XY are tangent coordinates across the fitted front fold. Lower
    # vertices are tucked into the fabric rather than suspended above it.
    part = Part(style, 110)
    sides = 12
    def point(i, k, z):
        angle=i*2*pi/sides
        scale=1
        if style=="wheel":
            scale=1 if i%2 else 1.24
        elif style=="shell":
            scale=1 if i%2 else 1.16
        elif style=="leaf":
            scale=.78+.48*abs(sin(angle))
        else:
            scale=1.28/(abs(cos(angle))+abs(sin(angle)))
        x=33*cos(angle)*k*scale
        y=25*sin(angle)*k*scale
        if style=="leaf":
            x += y*.29
        if style=="shell":
            x *= 1 + .50*sin(angle)*k
            y *= 1.2
        return Vector((x,y,z))
    for i in range(sides):
        prev, top = point(i,1,-7), point(i,1,3)
        nxt, edge = point(i+1,1,-7), point(i+1,1,3)
        part.add("under",prev,nxt,edge,top)
        ridge,adj = point(i,.74,8),point(i+1,.74,8)
        part.add("clasp" if i%2 else "rim",top,edge,adj,ridge)
        core,after = point(i,.40,9),point(i+1,.40,9)
        part.add("inlay" if i%2 else "under",ridge,adj,after,core)
        part.add("stone" if i%2 else "clasp",core,after,Vector((0,0,16)))
    part.bake()


def quill():
    # A folded shoulder vane with a broad foot, lobed shoulders, a high
    # central rib and turned tip. Row-major vertex order is part of the rig.
    part = Part("vane", 16)
    last = []
    for h, width, relief, curl in [(0,13,6,0),(20,21,11,3),(57,26,10,9),(79,12,5,14),(100,.6,1,16)]:
        row = [(-width + curl,h,-relief),(curl,h,0),(width + curl,h,-relief)]
        # Populate in strip order; the game also reuses these positions
        # for the reduced 4-face version without another uploaded buffer.
        for point in row:
            part.point(point)
        if last:
            part.add("inlay",last[0],last[1],row[1],row[0])
            part.add("rim",last[1],last[2],row[2],row[1])
        last = row
    part.bake()


quill()
for simplified in [False,True]:
    plume(simplified)
    brush(simplified)
raven()
for style in ["wheel","shell","leaf","kite"]:
    clasp(style)

text = [
    "extends RefCounted",
    "## Generated in Blender by tools/wardrobe/forge_inlays.py. Positions in 10 µm units.",
    "## Faces: clockwise vertex IDs and an existing local paint role. Not a second draw.",
]
for name, vertices, triangles in parts:
    for label, rows, width in [("XYZ",vertices,15),("TRIS",triangles,24)]:
        if name == "vane" and label == "TRIS":
            continue  # existing dynamic strip supplies connected near and far indices
        text.append("const %s_%s := ["%(name.upper(), label))
        for i in range(0,len(rows),width):
            text.append("\t"+",".join(map(str,rows[i:i+width]))+",")
        text.append("]")
(ROOT / "scripts/forge_inlays.gd").write_text("\n".join(text)+"\n", encoding="utf-8")
if "--" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
