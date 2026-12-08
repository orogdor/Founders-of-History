"""Export a compact mudbrick grain bin inspired by Perrot II, figs. 26–27.

Run from the project root: blender -b -t 2 -P tools/make_egyptian_grain_bin.py
This is a low-poly fitting, scaled to replace one pithos in a small game store.
"""

from math import cos, pi, sin
from pathlib import Path

import bpy


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = mat.diffuse_color
    bsdf.inputs['Roughness'].default_value = .95
    return mat


bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
clay = material('Dry mudbrick', (.47, .28, .145))
plaster = material('Clay plaster', (.64, .43, .24))
wood = material('Worn wooden shutter', (.18, .092, .039))

# Tapered clay hood with an opening at the top and a capped floor.
segments = 16
profile = [(.352, 0), (.354, .05), (.33, .10), (.33, .46),
           (.302, .62), (.25, .75), (.17, .85), (.103, .91),
           (.067, .88), (.075, .77)]
vertices = [(r*cos(2*pi*i/segments), r*sin(2*pi*i/segments), height)
            for r, height in profile for i in range(segments)]
faces = [tuple(reversed(range(segments)))]
for j in range(len(profile)-1):
    faces += [(j*segments+i, j*segments+(i+1)%segments,
               (j+1)*segments+(i+1)%segments, (j+1)*segments+i)
              for i in range(segments)]
faces.append(tuple(range((len(profile)-1)*segments, len(profile)*segments)))
mesh = bpy.data.meshes.new('Clay granary profile')
mesh.from_pydata(vertices, [], faces)
mesh.update()
bin_shell = bpy.data.objects.new('Earthen granary', mesh)
bpy.context.collection.objects.link(bin_shell)
mesh.materials.append(clay)
mesh.materials.append(plaster)
for i, face in enumerate(mesh.polygons):
    face.material_index = int(1+16 <= i < len(faces)-17)
    face.use_smooth = 1+16 <= i < len(faces)-17


def block(name, location, size, surf):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    obj.data.materials.append(surf)


# Discharge shutter and surround, separated from the upper filling hole.
block('Outlet surround', (0, -.312, .28), (.218, .078, .198), clay)
block('Outlet shutter', (0, -.358, .28), (.146, .025, .134), wood)
block('Outlet handle', (.035, -.377, .28), (.055, .029, .028), wood)

bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/'assets/house_items/egyptianGrainBin.glb'),
                          export_format='GLB', export_animations=False)
