"""Rebake the three heraldic jewels on the fitted armorial art layer.

blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/house_enamel.py
Add -- /tmp/house.blend for a separate, editable source scene.
Coordinates are unitless relief, scaled by the illustration code to each frame.
"""
from pathlib import Path
from math import cos, sin, tau
import bpy
import sys

bpy.ops.wm.read_factory_settings(use_empty=True)
export = ["extends RefCounted", "## Blender heraldry from tools/wardrobe/house_enamel.py. Indexed relief in thousandths."]
slots = ["Patina", "Border", "Glint", "Enamel", "Facet"]
colours = [(.15,.06,.02),(.61,.29,.12),(.96,.75,.39),(.07,.38,.32),(.28,.65,.43)]
paints = []
for slot, c in zip(slots, colours):
    m = bpy.data.materials.new(name=slot)
    m.diffuse_color = (*c, 1)
    paints.append(m)


def stamp(style, index):
    verts, faces, inks = [], [], []
    def add(*points, ink):
        face = []
        for point in points:
            key = tuple(round(v,3) for v in point)
            if key not in verts:
                verts.append(key)
            face.append(verts.index(key))
        faces.append(face)
        inks.append(ink)

    def xy(i, r, h):
        angle = tau*i/n
        if style == "sun":
            radius = (1.14 if i % 2 == 0 else .70)
            x, y = radius*cos(angle),radius*sin(angle)
        elif style == "wing":
            x = 1.18*cos(angle)
            y = .63*sin(angle)+.48*abs(x)**2
            if y > .38 and i % 2 == 0:
                y += .25
        else:
            radius = .88-.26*sin(3*angle)
            x, y = radius*cos(angle),radius*sin(angle)
        return x*r, y*r, h

    n = 16 if style != "knot" else 18
    for i in range(n):
        j = i+1
        # A continuous fluted wall and bevel, then a smaller inner jewel.
        a, b = xy(i,1,-.60), xy(j,1,-.60)
        c, d = xy(i,1,.11), xy(j,1,.11)
        e, f = xy(i,.78,.28), xy(j,.78,.28)
        g, h = xy(i,.59,.22), xy(j,.59,.22)
        add(b,a,(0,0,-.92),ink=0)  # close the underside through the seat
        add(a,b,d,c,ink=0)
        add(c,d,f,e,ink=1+i%2)
        add(e,f,h,g,ink=0 if i%2 else 1)
        add(g,h,(0,0,.53),ink=3+i%2)
    mesh = bpy.data.meshes.new(style)
    mesh.from_pydata(verts,[],faces)
    for m in paints:
        mesh.materials.append(m)
    for face, ink in zip(mesh.polygons, inks):
        face.material_index = ink
    assert not mesh.validate(), style
    mesh.update()
    mesh.calc_loop_triangles()
    ob = bpy.data.objects.new(style.title(),mesh)
    ob.location.x = index*2.7
    bpy.context.collection.objects.link(ob)
    coords, ids = [], []
    for v in mesh.vertices:
        coords.extend(round(i * 1000) for i in v.co)
    for tri in mesh.loop_triangles:
        assert tri.area > 1e-6
        ids.extend([*tri.vertices,tri.material_index])
    assert len(mesh.loop_triangles)<=144
    print(style,len(mesh.vertices),len(mesh.loop_triangles))
    for label, rows, width in [("XYZ",coords,15),("TRIS",ids,24)]:
        export.append("const %s_%s := ["%(style.upper(),label))
        for i in range(0,len(rows),width):
            export.append("\t"+",".join(map(str,rows[i:i+width]))+",")
        export.append("]")


for i, style in enumerate(["sun","wing","knot"]):
    stamp(style,i)
root=Path(__file__).resolve().parents[2]
(root/"scripts/house_enamel.gd").write_text("\n".join(export)+"\n",encoding="utf-8")
if "--" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
