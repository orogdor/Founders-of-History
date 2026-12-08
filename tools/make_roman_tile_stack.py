"""Build a reusable small stack of Roman flanged roof tiles in metres.

Run from the project root: blender -b -t 2 -P tools/make_roman_tile_stack.py
The clay profile follows the tegula. The stack is a workshop fitting.
"""
from pathlib import Path
import bpy

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
clays=[]
for i,rgb in enumerate([(0.49,0.154,0.065),(0.56,0.198,0.08),(0.43,0.117,0.047)]):
    m=bpy.data.materials.new(f'Fired terracotta {i+1}')
    m.diffuse_color=(*rgb,1.)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Roughness'].default_value=.86
    clays.append(m)


def tegula(x,y,z,offset):
    # Solid extrusion of the bottom pan and its two raised longitudinal hems.
    section=[(-.213,0.),(.213,0.),(.213,.055),(.165,.049),(.155,.024),(-.155,.024),(-.165,.049),(-.213,.055)]
    vertices=[(sx,sy,sz) for sy in (-.287,.287) for sx,sz in section]
    faces=[tuple(range(7,-1,-1)),tuple(range(8,16))]
    faces.extend((i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8))
    mesh=bpy.data.meshes.new('Tegula profile')
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    model=bpy.data.objects.new('Tegula',mesh)
    bpy.context.collection.objects.link(model)
    model.location=(x,y,z)
    model.rotation_euler.z=offset
    mesh.materials.append(clays[int(round(z/.06))%len(clays)])

for x,y,n in [(-.30,-.02,6),(.27,.015,4)]:
    for i in range(n):
        tegula(x+(.007 if i%2 else -.009),y+.008*(i%3),i*.057,(i%3-1)*.025)

bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/'assets/house_items/romanTileStack.glb'),export_format='GLB',export_animations=False)
