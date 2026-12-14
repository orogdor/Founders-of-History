"""Rebuild from the repository root with Blender 4.3, Pillow and NumPy.

blender --background --factory-startup --python-exit-code 1 --python tools/atelier/workshop.py
Optional arguments after -- are the editable .blend and an alternate output directory.
"""
from pathlib import Path
import json
import sys

import bpy
from mathutils import Euler

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import pigments
from joinery import Work
from distance import Outline, tiny
from beds import bed
from courtyard import threshold
from fabrics import clothwork
from hearth import firework
from provisions import provision
from cabinets import cabinet
from seating import seat
from tables import table
from trades import craft, KINDS
from yard_fittings import make_yard, YARDS

ROOT=Path.cwd()
ARGS=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
OUTPUT=Path(ARGS[1]) if len(ARGS)>1 else ROOT/'assets/domestic/atelier'
DIMS=json.loads((ROOT/'data/house_editor_catalog.json').read_text())['itemSizes']
THEMES=['Stone','Bronze','Iron','Medieval','Renaissance','Industrial','Modern']


def material():
    name=OUTPUT/'furniture.png'
    if '--reuse' in ARGS:
        name=ROOT/'assets/domestic/atelier/furniture.png'
    else: pigments.paint(name)
    mat=bpy.data.materials.new('Fired clay, oak and dyed wool')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    links=mat.node_tree.links
    bs=nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.84
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(name))
    tex.image.pack()
    nodes.active=tex
    tex.location=(-720,240)
    patina=nodes.new('ShaderNodeVertexColor')
    patina.layer_name='Patina'
    patina.location=(-640,-120)
    mix=nodes.new('ShaderNodeMixRGB')
    mix.location=(-307,174)
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=1.
    links.new(tex.outputs['Color'],mix.inputs[1])
    links.new(patina.outputs['Color'],mix.inputs[2])
    links.new(mix.outputs[0],bs.inputs['Base Color'])
    return mat


def fit(m,kind):
    # Preserve the icon, placement and collision distances of old saves.
    w,d=DIMS[kind]
    floor=min(p.y for p in m.points)
    max_x=max(abs(p.x) for p in m.points)
    max_z=max(abs(p.z) for p in m.points)
    factor_x=min(1.,(w/146.-.004)/max_x)
    factor_z=min(1.,(d/146.-.004)/max_z)
    assert min(factor_x,factor_z)>.80,(kind,factor_x,factor_z)
    # Low ground cloths sit above raised floor finishes in existing houses.
    lift=.039 if kind in ['wovenCarpet','periodReedMat','hide'] else .007
    for p in m.points:
        p.x*=factor_x
        p.z*=factor_z
        p.y+=lift-floor


def shelf(section):
    group=bpy.data.collections.new(section)
    bpy.context.scene.collection.children.link(group)
    return group


def build(group,kind,fn,*args,age=None):
    key=kind if age is None else kind+'_era'+str(age)
    model=Work(key)
    fn(model,*args)
    ground=min(p.y for p in model.points)
    fit(model,kind)
    obj=model.object(MAT,group)
    def tris(ob):
        return sum(len(f.vertices)-2 for f in ob.data.polygons)
    counts=[tris(obj)]
    for suffix in ['Street','Distant']:
        outline=Outline(key,suffix=='Distant')
        if not outline.far or not tiny(outline,kind,age if age is not None else 2):
            fn(outline,*args)
        assert outline.points, key
        outline.name=key+suffix
        floor=min(p.y for p in outline.points)
        fit(outline,kind)
        # Match the detailed model's ground plane even when small feet vanish.
        for point in outline.points:
            point.y+=max(0.,floor-ground)

        proxy=outline.object(MAT,group)
        counts.append(tris(proxy))
    print('FURNITURE',obj.name,*counts,flush=True)


def save(group,stem):
    # One object, one surface, vertex colours and UVs. Godot supplies the
    # shared atlas and local dye rotation, so no embedded copies are needed.
    bpy.ops.object.select_all(action='DESELECT')
    for ob in group.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(stem+'.glb')),use_selection=True,
                              export_format='GLB',export_materials='NONE',
                              export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
                              export_animations=False,export_cameras=False,export_lights=False,
                              export_yup=True,export_skins=False,export_morph=False)


if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUTPUT.mkdir(exist_ok=True,parents=True)
    MAT=material()
    group=shelf('Beds')
    for age in range(7):
        build(group,'bed',bed,age,age=age)
    build(group,'norseSleepingBench',bed,3,True)
    save(group,'beds')
    group=shelf('Tables')
    for age in range(7):
        build(group,'table',table,age,'table',age=age)
        build(group,'desk',table,age,'desk',age=age)
    for kind in ['trestleTable', 'periodMeal', 'periodWriting', 'breadBoard', 'workbench']:
        build(group,kind,table,2,kind)
    save(group,'tables')
    group=shelf('Seating')
    for age in range(7):
        build(group,'bench',seat,age,'bench',age=age)
    for kind in ['reedStool', 'periodSeat', 'periodYardBench', 'panelSettle', 'diningCouch', 'springSofa', 'gardenSeat']:
        build(group,kind,seat,2,kind)
    save(group,'seating')
    group=shelf('Cabinets')
    for age in range(7):
        build(group,'shelf',cabinet,age,'shelf',age=age)
        build(group,'chest',cabinet,age,'chest',age=age)
        build(group,'bookshelf',cabinet,age,'bookshelf',age=age)
    for kind in ['paintedCoffer', 'linenPress', 'writingBureau', 'scrollPress']:
        build(group,kind,cabinet,2,kind)
    save(group,'cabinets')
    group=shelf('Provisions')
    for age in range(7):
        build(group,'jar',provision,age,'jar',age=age)
    for kind in ['barrel', 'crate', 'periodPantry', 'periodWillowBasket', 'grain', 'basket', 'scrolls', 'periodWeaving', 'householdJar', 'jarCradle', 'periodWaterStand', 'periodHearthKit']:
        build(group,kind,provision,2,kind)
    save(group,'provisions')
    group=shelf('Hearth')
    for age in [4,5]:
        build(group,'hearthStove',firework,age,'hearthStove',age=age)
    for kind in ['enamelStand', 'quern', 'saddleQuern', 'fire', 'norseHearth']:
        build(group,kind,firework,2,kind)
    save(group,'hearth')
    group=shelf('Fabrics')
    for kind in ['wovenCarpet', 'hide', 'periodReedMat', 'loom', 'norseLoom', 'rack', 'periodDrying', 'clothRack', 'dryingFrame']:
        build(group,kind,clothwork,2,kind)
    save(group,'fabrics')
    group=shelf('Courtyard')
    for kind in ['herbTrough', 'arbor', 'periodGarden', 'periodPottery', 'periodCargo']:
        build(group,kind,threshold,2,kind)
    save(group,'courtyard')
    group=shelf('Workshops')
    for kind in KINDS:build(group,kind,craft,kind)
    save(group,'trades')
    group=shelf('Yard fittings')
    for kind in YARDS:build(group,kind,make_yard,kind)
    save(group,'yards')
    if ARGS and ARGS[0]:
        for ob in list(bpy.data.objects):
            if ob.name.endswith(('Street','Distant')):
                bpy.data.objects.remove(ob,do_unlink=True)
        for mesh in list(bpy.data.meshes):
            if not mesh.users:
                bpy.data.meshes.remove(mesh)
        # Eight rows of period studies, with other fittings grouped on the right.
        period_rows=['bed','table','bench','desk','chest','shelf','bookshelf','jar']
        other=0
        for coll in bpy.context.scene.collection.children:
            for ob in coll.objects:
                key,_,era=ob.name.partition('_era')
                if key in period_rows:
                    ob.location=(-12.37+int(era)*1.71,6.1-period_rows.index(key)*1.78,0)
                    ob['Period']=THEMES[int(era)]
                else:
                    ob.location=(.05+(other%9)*1.91,6.1-(other//9)*1.94,0)
                    other+=1
                ob['Plan item']=key
                ob['Collection']=coll.name
        scene=bpy.context.scene
        scene.unit_settings.system='METRIC'
        scene.view_settings.view_transform='Standard'
        scene.name='Founders of History - Household Furniture'
        scene.render.engine='BLENDER_WORKBENCH'
        scene.display.shading.color_type='TEXTURE'
        scene.display.shading.show_cavity=True
        scene.display.shading.cavity_type='WORLD'
        scene.display.shading.light='STUDIO'
        scene.display.shading.show_specular_highlight=False
        scene.display.shading.show_shadows=True
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action='DESELECT')
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.shading.color_type='TEXTURE'
                space.overlay.show_overlays=False
                space.shading.light='STUDIO'
                space.shading.show_cavity=True
                space.shading.cavity_type='WORLD'
                space.shading.show_specular_highlight=False
                space.region_3d.view_perspective='ORTHO'
                space.region_3d.view_rotation=Euler((.845,0.,.093)).to_quaternion()
                space.region_3d.view_location=(.25,-.28,.6)
                space.region_3d.view_distance=24.6
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(ARGS[0]).resolve()),compress=True)
