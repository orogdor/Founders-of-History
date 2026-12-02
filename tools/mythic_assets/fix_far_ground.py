import bpy,sys
from pathlib import Path
import os
root=Path(os.environ.get('FOH_MYTHIC_WORKSPACE', str(Path(__file__).resolve().parent/'workspace')));sys.path.insert(0,str(Path(__file__).resolve().parent))
from rig_assets import HEIGHTS,bounds
for path in sorted((root/'game-assets'/'models').glob('*_far.glb')):
 key=path.stem[:-4];kind=key.rsplit('_',1)[0]
 if kind not in HEIGHTS:continue
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path))
 meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
 bpy.ops.object.select_all(action='DESELECT')
 for obj in meshes:
  world=obj.matrix_world.copy();obj.parent=None;obj.matrix_world=world;bpy.context.view_layer.objects.active=obj;obj.select_set(True);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True);obj.select_set(False)
 lo,hi=bounds(meshes)
 for obj in meshes:
  for v in obj.data.vertices:v.co.z=(v.co.z-lo.z)*HEIGHTS[kind]/max(.001,hi.z-lo.z)
  obj.data.update()
 for obj in list(bpy.context.scene.objects):
  if obj not in meshes:bpy.data.objects.remove(obj,do_unlink=True)
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=False,export_skins=False,export_yup=True,export_materials='EXPORT')
 print('FAR_GROUNDED',key,flush=True)
