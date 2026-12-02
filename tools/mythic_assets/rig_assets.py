"""Clean, fit, rig and animate HF-generated GLBs with Blender; deterministic authoring."""
import bpy, bmesh, json, math, sys, hashlib
from pathlib import Path
import os
from mathutils import Vector, Quaternion
ROOT=Path(os.environ.get('FOH_MYTHIC_WORKSPACE', str(Path(__file__).resolve().parent/'workspace')))
sys.path.insert(0,str(Path(__file__).resolve().parent))
import variant_looks
HEIGHTS={'orc':2.25,'goblin':1.3,'troll':3.6,'dragon':5.5,'griffin':2.7,'wolf':1.,'forest_spirit':3.1,'bog_beast':2.5,'stone_golem':3.3,'harpy':1.9,'unicorn':2.25}
QUADS={'dragon','griffin','wolf','unicorn'}
WINGS={'dragon','griffin','harpy','stone_golem'}

def bounds(objects):
    # Read actual vertices: bound_box can still contain the pre-normalisation cache.
    pts=[o.matrix_world@v.co for o in objects for v in o.data.vertices]
    return Vector([min(p[i] for p in pts) for i in range(3)]),Vector([max(p[i] for p in pts) for i in range(3)])

def clean_mesh(obj,kind='',key=''):
    bpy.context.view_layer.objects.active=obj;obj.select_set(True)
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bm=bmesh.new();bm.from_mesh(obj.data)
    # Keep TRELLIS UV islands separate. Welding these before decimation collapses
    # overlapping surface layers and destroys feather and facial silhouettes.
    zmin=min(v.co.z for v in bm.verts);zmax=max(v.co.z for v in bm.verts);h=zmax-zmin
    # Remove reconstructed display plinths at their top plane. This is measured
    # per reviewed source, not a generic crop through arbitrary creature feet.
    plinth={'troll':.052,'stone_golem_2':.080,'stone_golem_3':.105,'stone_golem_4':.095,'stone_golem_5':.110}.get(key,.052 if kind=='troll' else 0)
    if plinth:
        bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=.00001,plane_co=(0,0,zmin+h*plinth),plane_no=(0,0,1),clear_inner=True,clear_outer=False)
    if kind=='bog_beast':
        # Inspect connectivity without welding the UV-seam vertices themselves.
        bm.verts.ensure_lookup_table();parents=list(range(len(bm.verts)));positions={}
        def find(a):
            while parents[a]!=a:parents[a]=parents[parents[a]];a=parents[a]
            return a
        def union(a,b):parents[find(a)]=find(b)
        for v in bm.verts:
            key=tuple(round(float(x),5) for x in v.co)
            if key in positions:union(v.index,positions[key])
            else:positions[key]=v.index
        for edge in bm.edges:union(edge.verts[0].index,edge.verts[1].index)
        components={}
        for v in bm.verts:components.setdefault(find(v.index),[]).append(v)
        main=max(components.values(),key=len);top=max(v.co.z for v in main)
        floating=[v for comp in components.values() if len(comp)<len(main)*.04 and min(v.co.z for v in comp)>top+h*.005 for v in comp]
        if floating:bmesh.ops.delete(bm,geom=floating,context='VERTS')
    # TRELLIS can reconstruct a flat background beneath otherwise isolated feet.
    # Remove only the bottom wafer, never a broad band through feet/legs.
    bottom=[f for f in bm.faces if max(v.co.z for v in f.verts)<zmin+h*.022]
    bmesh.ops.delete(bm,geom=bottom,context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm,geom=loose,context='VERTS')
    bm.to_mesh(obj.data);bm.free();obj.data.update()
    faces=len(obj.data.polygons)
    if faces>24000:
        mod=obj.modifiers.new('Game mesh budget','DECIMATE');mod.ratio=24000/faces
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.validate(clean_customdata=False);obj.data.update()
    for poly in obj.data.polygons:poly.use_smooth=True
    # Imported split normals are no longer valid after welding and decimation.
    obj.data.normals_split_custom_set([(0.0,0.0,0.0)]*len(obj.data.loops))
    for mat in obj.data.materials:
        if mat and mat.use_nodes:
            bsdf=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
            if bsdf:
                # The game's painted art uses muted matte surfaces.
                for socket in ['Metallic','Roughness']:
                    for link in list(bsdf.inputs[socket].links):mat.node_tree.links.remove(link)
                bsdf.inputs['Metallic'].default_value=0
                bsdf.inputs['Roughness'].default_value=.85
    obj.select_set(False)

def make_rig(meshes,kind):
    lo,hi=bounds(meshes);height=HEIGHTS[kind]
    factor=height/max(.001,hi.z-lo.z)
    center=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
    for obj in meshes:
        for v in obj.data.vertices:v.co=(v.co-center)*factor
        obj.data.update()
    bpy.context.view_layer.update()
    lo,hi=bounds(meshes);h=hi.z;span=hi.x-lo.x;depth=hi.y-lo.y
    # TRELLIS uses Blender -Y as forward after glTF import.
    bpy.ops.object.armature_add(enter_editmode=True,location=(0,0,0))
    arm=bpy.context.object;arm.name='CreatureRig';data=arm.data;data.name=kind+'_skeleton'
    data.edit_bones.remove(data.edit_bones[0]);segments={}
    def bone(name,head,tail,parent=None):
        b=data.edit_bones.new(name);b.head=head;b.tail=tail
        if (b.tail-b.head).length<.001:b.tail.z+=.02
        if parent:b.parent=data.edit_bones[parent]
        segments[name]=(Vector(head),Vector(tail));return b
    if kind in QUADS:
        body_z=h*(.40 if kind in WINGS else .57)
        front_y=lo.y+depth*.31;back_y=lo.y+depth*.68
        width=min(span*.19,h*.22)
        bone('root',(0,0,body_z*.83),(0,0,body_z),'')
        bone('spine',(0,back_y,body_z),(0,front_y,body_z*1.03),'root')
        bone('neck',(0,front_y,body_z),(0,lo.y+depth*.2,h*.75),'spine')
        bone('head',(0,lo.y+depth*.2,h*.75),(0,lo.y+depth*.1,h*.84),'neck')
        for side,sign in [('L',1),('R',-1)]:
            for label,y in [('front',front_y),('back',back_y)]:
                x=width*sign
                bone(label+'_upper_'+side,(x,y,body_z),(x,y+.03*h,.28*h),'spine')
                bone(label+'_lower_'+side,(x,y+.03*h,.28*h),(x,y-.025*h,.075*h),label+'_upper_'+side)
                bone(label+'_foot_'+side,(x,y-.025*h,.075*h),(x,y-.16*h,.04*h),label+'_lower_'+side)
        bone('tail',(0,back_y,body_z),(0,hi.y-depth*.12,body_z*.8),'spine')
        bone('tail_tip',(0,hi.y-depth*.12,body_z*.8),(0,hi.y,body_z*.65),'tail')
        if kind in WINGS:
            for side,sign in [('L',1),('R',-1)]:
                bone('wing_'+side,(sign*width*.6,front_y+.08*h,body_z*1.2),(sign*span*.27,0,h*.72),'spine')
                bone('wing_tip_'+side,(sign*span*.27,0,h*.72),(sign*span*.49,depth*.1,h*.68),'wing_'+side)
    else:
        bone('root',(0,0,h*.43),(0,0,h*.53))
        bone('spine',(0,0,h*.53),(0,0,h*.67),'root')
        bone('chest',(0,0,h*.67),(0,0,h*.78),'spine')
        bone('neck',(0,0,h*.78),(0,-h*.02,h*.85),'chest')
        bone('head',(0,-h*.02,h*.85),(0,-h*.03,h*.98),'neck')
        for side,sign in [('L',1),('R',-1)]:
            bone('leg_upper_'+side,(sign*h*.095,0,h*.46),(sign*h*.11,0,h*.25),'root')
            bone('leg_lower_'+side,(sign*h*.11,0,h*.25),(sign*h*.11,0,h*.065),'leg_upper_'+side)
            bone('foot_'+side,(sign*h*.11,0,h*.065),(sign*h*.11,-h*.13,h*.035),'leg_lower_'+side)
            if kind in {'harpy','stone_golem'}:
                bone('wing_'+side,(sign*h*.12,0,h*.7),(sign*span*.28,0,h*.67),'chest')
                bone('wing_tip_'+side,(sign*span*.28,0,h*.67),(sign*span*.49,h*.08,h*.6),'wing_'+side)
            arm_span=min(span,h*.9) if kind in WINGS else span
            bone('arm_upper_'+side,(sign*h*.16,0,h*.75),(sign*arm_span*.34,0,h*.61),'chest')
            bone('arm_lower_'+side,(sign*arm_span*.34,0,h*.61),(sign*arm_span*.46,-h*.01,h*.48),'arm_upper_'+side)
            bone('hand_'+side,(sign*arm_span*.46,-h*.01,h*.48),(sign*arm_span*.50,-h*.02,h*.41),'arm_lower_'+side)
    if kind=='goblin':
        import numpy as np
        for b in data.edit_bones:
            for p in (b.head,b.tail):p.z=float(np.interp(p.z/h,[0,.25,.46,.53,.67,.78,.85,1],[0,.15,.31,.39,.51,.64,.76,1]))*h
        segments={b.name:(b.head.copy(),b.tail.copy()) for b in data.edit_bones}
    bpy.ops.object.mode_set(mode='OBJECT')
    # Smooth bounded inverse-segment weights, limited to four influences.
    # Separate anatomical zones avoid cross-weighting a hand to the pelvis.
    def distance_point(p,a,b):
        ab=b-a;t=max(0.,min(1.,(p-a).dot(ab)/max(1e-10,ab.length_squared)))
        return (p-a-ab*t).length
    for obj in meshes:
        obj.parent=arm
        mod=obj.modifiers.new('Creature skin','ARMATURE');mod.object=arm
        groups={name:obj.vertex_groups.new(name=name) for name in segments}
        for v in obj.data.vertices:
            p=v.co;candidates=[]
            for name,(a,b) in segments.items():
                d=distance_point(p,a,b)
                if name.endswith('_L') and p.x<-.025*h:d+=h
                if name.endswith('_R') and p.x>.025*h:d+=h
                if kind not in QUADS and kind!='harpy':
                    if name.startswith(('arm','hand')) and abs(p.x)<h*.13:d+=h*.3
                    if name.startswith(('leg','foot')) and p.z>h*.51:d+=h*.4
                    if name in ['head','neck'] and p.z<h*.72:d+=h*.3
                if kind in WINGS and name.startswith('wing') and abs(p.x)<h*.15:d+=h*.3
                candidates.append((d,name))
            nearest=sorted(candidates)[:3]
            weights=[1/(max(h*.018,d)**4) for d,n in nearest];total=sum(weights)
            for (_,name),w in zip(nearest,weights):
                if w/total>.005:groups[name].add([v.index],w/total,'REPLACE')
    return arm,meshes

def connect_bog_reeds(meshes):
    # TRELLIS retained the reed heads but lost their thin stems. Restore stems
    # as part of the skinned mesh rather than cutting through the creature's eyes.
    import numpy as np
    lo,hi=bounds(meshes);h=hi.z-lo.z
    points=np.array([list(v.co) for obj in meshes for v in obj.data.vertices if v.co.z>lo.z+h*.92])
    if len(points)<6:return
    limits=np.quantile(points[:,0],[0,1/3,2/3,1])
    mat=bpy.data.materials.new('Dry reed stems');mat.diffuse_color=(.26,.19,.09,1);mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Base Color'].default_value=(.26,.19,.09,1);bsdf.inputs['Roughness'].default_value=.95
    for i in range(3):
        group=points[(points[:,0]>=limits[i])&(points[:,0]<=limits[i+1])]
        end=Vector(np.mean(group,axis=0));end.z-=h*.035
        start=Vector((end.x*.65,hi.y-h*.055,lo.z+h*.66));direction=end-start
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.mesh.primitive_cylinder_add(vertices=6,radius=h*.006,depth=direction.length,location=(start+end)*.5)
        obj=bpy.context.object;obj.name='Reed_stem';obj.rotation_mode='QUATERNION';obj.rotation_quaternion=Vector((0,0,1)).rotation_difference(direction.normalized());obj.data.materials.append(mat)
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True);obj.select_set(False);meshes.append(obj)

def animate(arm,kind):
    scene=bpy.context.scene;scene.render.fps=30
    scene.frame_start=1;scene.frame_end=61
    arm.animation_data_create()
    names=['idle','walk','run','attack','sleep','death']+(['fly'] if kind in WINGS else [])
    for clip in names:
        action=bpy.data.actions.new(clip);arm.animation_data.action=action
        for frame in range(1,62,3):
            t=(frame-1)/60;phase=t*math.tau*(2 if clip=='run' else 1)
            for pb in arm.pose.bones:pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion();pb.location=(0,0,0)
            def rotate(name,axis,angle):
                if name not in arm.pose.bones:return
                pb=arm.pose.bones[name]
                local=pb.bone.matrix_local.to_3x3().inverted()@Vector(axis)
                pb.rotation_quaternion=pb.rotation_quaternion@Quaternion(local,angle)
            if kind not in QUADS and kind!='harpy':
                rotate('arm_upper_L',(0,1,0),.18)
                rotate('arm_upper_R',(0,1,0),-.18)
            if clip=='idle':
                rotate('spine',(1,0,0),math.sin(phase)*.025)
                rotate('head',(0,0,1),math.sin(phase)*.06)
                rotate('tail',(0,0,1),math.sin(phase)*.12)
            elif clip in ['walk','run']:
                strength=.38 if clip=='walk' else .65
                for side,sign in [('L',1),('R',-1)]:
                    wave=math.sin(phase)*sign
                    if kind in QUADS:
                        rotate('front_upper_'+side,(1,0,0),wave*strength)
                        rotate('back_upper_'+side,(1,0,0),-wave*strength)
                        rotate('front_lower_'+side,(1,0,0),max(0,-wave)*strength*.75)
                        rotate('back_lower_'+side,(1,0,0),max(0,wave)*strength*.75)
                    else:
                        rotate('leg_upper_'+side,(1,0,0),wave*strength)
                        rotate('leg_lower_'+side,(1,0,0),max(0,-wave)*strength*.8)
                        rotate('arm_upper_'+side,(1,0,0),-wave*strength*.65)
                rotate('spine',(0,1,0),math.sin(phase)*.035)
                rotate('tail',(0,0,1),math.sin(phase)*.15)
                arm.pose.bones['root'].location.y=abs(math.sin(phase))*HEIGHTS[kind]*.009
            elif clip=='attack':
                strike=math.sin(t*math.pi)**2
                rotate('spine',(1,0,0),strike*.16)
                rotate('head',(1,0,0),strike*.18)
                if kind in QUADS:
                    rotate('neck',(1,0,0),strike*.28)
                    for side in ['L','R']:rotate('front_upper_'+side,(1,0,0),-strike*.4)
                else:
                    rotate('arm_upper_R',(1,0,0),-strike*1.0)
                    rotate('arm_lower_R',(1,0,0),-strike*.45)
                    rotate('chest',(0,0,1),strike*.2)
            elif clip=='fly':
                for side,sign in [('L',1),('R',-1)]:
                    rotate('wing_'+side,(0,1,0),sign*math.sin(phase)*.50)
                    rotate('wing_tip_'+side,(0,1,0),sign*math.sin(phase-.45)*.15)
                rotate('head',(1,0,0),.06)
                rotate('tail',(0,0,1),math.sin(phase)*.10)
            elif clip=='sleep':
                rotate('neck',(1,0,0),.28)
                rotate('head',(1,0,0),.2+math.sin(phase)*.015)
            elif clip=='death':
                rotate('root',(1,0,0),min(1,t*2)*1.3)
            for pb in arm.pose.bones:
                pb.keyframe_insert(data_path='rotation_quaternion',frame=frame,group=pb.name)
                if pb.name=='root':pb.keyframe_insert(data_path='location',frame=frame,group=pb.name)
        track=arm.animation_data.nla_tracks.new();track.name=clip
        strip=track.strips.new(clip,1,action);strip.action_frame_start=1;strip.action_frame_end=61
        arm.animation_data.action=None
    for pb in arm.pose.bones:pb.rotation_quaternion=Quaternion();pb.location=(0,0,0)
    scene.frame_set(1)

def process(key):
    (ROOT/'game-assets/models').mkdir(parents=True,exist_ok=True)
    (ROOT/'processed').mkdir(parents=True,exist_ok=True)
    kind,version=key.rsplit('_',1);version=int(version)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source=variant_looks.source_key(kind,version);path=ROOT/'raw'/f'{source}.glb'
    original_hash=hashlib.sha256(path.read_bytes()).hexdigest()
    repaired=ROOT/'repaired'/f'{source}.glb'
    if repaired.exists():path=repaired
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for obj in meshes:clean_mesh(obj,kind,key)
    if source=='wolf_3':
        from mathutils import Matrix
        turn=Matrix.Rotation(-math.pi/2,4,'Z')
        for obj in meshes:
            for v in obj.data.vertices:v.co=turn@v.co
            obj.data.update()
    if kind=='bog_beast':connect_bog_reeds(meshes)
    variant_looks.apply(meshes,kind,version)
    arm,meshes=make_rig(meshes,kind);animate(arm,kind)
    # The original generator's empty transform parents are no longer needed.
    for obj in list(bpy.context.scene.objects):
        if obj not in meshes and obj!=arm:bpy.data.objects.remove(obj,do_unlink=True)
    out=ROOT/'game-assets'/'models'/f'{key}.glb'
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_nla_strips=True,export_force_sampling=True,export_frame_range=False,export_skins=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT',export_image_format='JPEG',export_image_quality=92)
    lo,hi=bounds(meshes)
    report={'key':key,'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'vertices':sum(len(o.data.vertices) for o in meshes),'triangles':sum(len(p.vertices)-2 for o in meshes for p in o.data.polygons),'bones':len(arm.data.bones),'clips':[a.name for a in bpy.data.actions],'bounds':[list(lo),list(hi)],'bytes':out.stat().st_size}
    report.update(source=source,original_source_sha256=original_hash,variant_method='Reviewed HF source; texture padding; local shape and material variation; Blender rig and animation')
    (ROOT/'processed'/f'{key}.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('RIGGED',json.dumps(report),flush=True)
    if '--blend' in sys.argv:bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'processed'/f'{key}.blend'))
    # World overview needs only a small static mesh, sharing the generated texture.
    arm.animation_data_clear()
    for pb in arm.pose.bones:pb.rotation_quaternion=Quaternion();pb.location=(0,0,0)
    for obj in meshes:
        bpy.context.view_layer.objects.active=obj
        for modifier in list(obj.modifiers):
            if modifier.type=='ARMATURE':obj.modifiers.remove(modifier)
        obj.parent=None;obj.vertex_groups.clear()
        mod=obj.modifiers.new('Overview budget','DECIMATE');mod.ratio=min(1.,1800/max(1,len(obj.data.polygons)))
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(arm,do_unlink=True)
    # Decimation may push the lowest vertices below their original foot plane.
    lo,hi=bounds(meshes);height=HEIGHTS[kind]
    for obj in meshes:
        for v in obj.data.vertices:v.co.z=(v.co.z-lo.z)*height/max(.001,hi.z-lo.z)
        obj.data.update()
    for image in bpy.data.images:
        if image.size[0]>512 or image.size[1]>512:image.scale(512,512)
    bpy.ops.export_scene.gltf(filepath=str(out.with_name(key+'_far.glb')),export_format='GLB',export_animations=False,export_skins=False,export_yup=True,export_materials='EXPORT')

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['orc_1']
    for key in args:
        if not key.startswith('--'):process(key)
