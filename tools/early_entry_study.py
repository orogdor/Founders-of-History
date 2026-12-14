"""Blender design review: assemble both entries from the actual named kit pieces."""
import bpy,sys,math,random
from mathutils import Vector as V
from pathlib import Path
out=Path(sys.argv[sys.argv.index('--')+1]).resolve();sc=bpy.context.scene
parts={ob.name:ob for ob in sc.objects}
for ob in parts.values(): ob.hide_render=True;ob.hide_set(True)
def add(n,x,y,z,w=1,h=1,d=1,angle=0):
    ob=parts[n].copy();sc.collection.objects.link(ob)
    ob.hide_render=False;ob.hide_set(False);ob.location=(x,-z,y);ob.scale=(w,d,h);ob.rotation_euler[2]=angle
    return ob
def surface(c,r=.94):
    m=bpy.data.materials.new('Studio');m.use_nodes=True
    p=m.node_tree.nodes['Principled BSDF'];p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r
    return m
def block(x,y,z,w,h,d,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y));o=bpy.context.object;o.scale=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    b=o.modifiers.new('Edges','BEVEL');b.width=.026;b.segments=2
    o.data.materials.append(m)
ground=surface((.58,.48,.35));block(0,-.08,0,180,.14,180,ground)
for age,c in enumerate([-1.87,1.87]):
    h=2.43 if age else 2.02
    plaster=surface((.66,.47,.283)if age else (.292,.173,.082))
    for j in [-1,1]:
        x=c+1.075*j
        block(x,h/2,-.20,.945,h,.37,plaster)
        add('Plinth'+str(age+1),x,0,.026,.95,1.3,1.2)
        add('BoundPost',c+.664*j,.004,.161,1.32,1.78,1.32)
        for t in [.32,1.49,1.64]:add('Binding',c+.664*j,t,.161,1.19,.74,1.19)
        add('BoundPost',c+1.48*j,0,.047,.97,h,.97)
        if age:
            add('Banner1',x,1.72,.091,.445,.855,.94)
        else:
            for a in range(7):
                add('BoundPost',x+(a-3)*.116,.345,.033,.72,1.3,.67)
            add('Bower',x,1.51,.155,.61,.925,.89)
    block(c,h-(h-1.68)/2,-.20,1.26,h-1.68,.37,plaster)
    add('Foot',c,.004,.133,1.36,.74,1.7)
    add('Lintel',c,1.79,.188,1.69,1.12,1.2)
    if age:
        for i in range(4):add('Paint0',c+(i-1.5)*.775,2.214,.073,.773,.87,.94)
        for i in range(12):
            q=add('FramePole',c+(i-5.5)*.268,2.409,-.22,1,.515,1)
            q.rotation_euler[0]=math.pi/2
        add('Canopy',c,2.046,.14,1.75,1,.765)
        for x0,j in [(-1.27,1.4),(-.96,.79),(1.095,1.01)]:
            add('Vessel',c+x0,.01,.58,j,j,j)
            if j>1:add('Herbs',c+x0,.47*j,.58,j*1.72,j*1.63,j*1.55)
    else:
        for i in range(5):add('ReedLip',c+(i-2)*.647,1.885,.24,.658,.56,1.15)
        for t in (1.979,2.041,2.248):add('ReedCord',c,t,.32,3.21,.86,1)
        add('BonePendant',c,1.753,.311,.9,.49,1.)
        for j in range(5):add('Herbs',c-1.45+j*.103,.004,.4+math.sin(j)*.136,.94,1.26,.94)
        for j in range(3):add('Foot',c+1.26-j*.105,.014+j*.088,.33,.51,.79,.8)
sc.world=bpy.data.worlds.new("Sky");sc.world.use_nodes=True;sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.85,.89,1,1)
sc.world.node_tree.nodes['Background'].inputs[1].default_value=.67
bpy.ops.object.light_add(type='SUN',location=(5,-5,7));l=bpy.context.object;l.rotation_euler=(V((0,0,0))-l.location).to_track_quat('-Z','Y').to_euler();l.data.energy=3.12;l.data.color=(1,.828,.626);l.data.angle=.13
bpy.ops.object.camera_add(location=(2.84,-13,4.7));c=bpy.context.object;c.rotation_euler=(V((0,0,1.12))-c.location).to_track_quat('-Z','Y').to_euler()
c.data.type='ORTHO';c.data.ortho_scale=8.43;sc.camera=c
sc.render.engine='CYCLES';sc.cycles.samples=26;sc.cycles.use_denoising=False;sc.cycles.max_bounces=4
sc.render.resolution_percentage=100;sc.render.resolution_x=1440;sc.render.resolution_y=664;sc.render.image_settings.file_format='JPEG';sc.render.image_settings.quality=96
sc.render.filepath=str(out/'Sissepaasud.jpg')
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':a.spaces.active.region_3d.view_perspective='CAMERA';a.spaces.active.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Kivi-Pronks-Sissepaasud.blend'),compress=True)
bpy.ops.render.render(write_still=True)
