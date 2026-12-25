extends SceneTree
## godot --headless --path . -s tools/mythic_assets/minis.gd
## One light mesh of every rank for the world map: the dressed figure in its stance, colours at the points.
const Folk:=preload("res://scripts/folk.gd")
const Gear:=preload("res://scripts/mythic_equipment.gd")
const RANKS:=["chief","shaman","warrior","hunter","hand"]
const FACES:=2600
func _initialize() -> void:run.call_deferred()
func colour(m: Material,c: Color) -> Color:
	if m is StandardMaterial3D:return (m as StandardMaterial3D).albedo_color
	var s:=m as ShaderMaterial
	var v:=func(name: String) -> Color:
		var q: Variant=s.get_shader_parameter(name);return Color(q.x,q.y,q.z) if q is Vector3 else Color(.5,.45,.4)
	if s.shader==Folk.EYE:return Color("#c98a2a")
	if s.shader==Folk.SKIN:
		var skin: Color=(v.call("uShade") as Color).lerp(v.call("uSkin"),smoothstep(.15,.75,c.b)).lerp(v.call("uPale"),c.a*.7).lerp(v.call("uRed"),c.g*.4);skin=Color(skin.r*1.5,skin.g*1.5,skin.b*1.5).linear_to_srgb();return skin.darkened((1.-c.r)*.45)
	var code:=int(c.b*8.+.5);var base: Color=[v.call("uC1"),v.call("uC2"),v.call("uStrap"),v.call("uMetal"),v.call("uTuft"),Color("#ded0a8"),v.call("uWood"),v.call("uCord")][clampi(code,0,7)]
	return base.darkened((1.-c.r)*.45)
func run() -> void:
	for kind: String in ["orc","goblin","troll"]:
		for i in 5:
			var model:=Folk.make(kind,RANKS[i],1 if kind=="orc" else 0,i*3+1,i);root.add_child(model);Gear.equip(model,1 if kind=="orc" else 0,false,RANKS[i],i*3+1);model.scale=Vector3.ONE
			var player: AnimationPlayer=model.get_meta("player");var clip:="w_%s_stand"%model.get_meta("arms","axe");player.play(clip if player.has_animation(clip) else "idle");player.seek(.4,true);player.advance(0.)
			var skeleton: Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0];skeleton.force_update_all_bone_transforms();await process_frame
			var P:=PackedVector3Array();var N:=PackedVector3Array();var C:=PackedColorArray();var F:=PackedInt32Array()
			for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				if node.visibility_range_end>0.:continue
				for s in node.mesh.get_surface_count():
					var a: Array=node.mesh.surface_get_arrays(s);var pts: PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nrm: PackedVector3Array=a[Mesh.ARRAY_NORMAL];var col: PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray();var mat: Material=node.material_override if node.material_override!=null else node.get_active_material(s);var first:=P.size()
					var binds: Array[Transform3D]=[]
					if node.skin!=null:
						for b in node.skin.get_bind_count():
							var bone:=skeleton.find_bone(node.skin.get_bind_name(b)) if node.skin.get_bind_name(b)!=&"" else node.skin.get_bind_bone(b)
							binds.append(skeleton.get_bone_global_pose(bone)*node.skin.get_bind_pose(b))
					var bones: PackedInt32Array=a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES]!=null else PackedInt32Array();var weights: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS]!=null else PackedFloat32Array();var to:=model.global_transform.affine_inverse()*(skeleton.global_transform if node.skin!=null else node.global_transform);var per:=bones.size()/maxi(1,pts.size())
					for k in pts.size():
						var p:=pts[k];var n:=nrm[k]
						if per>0 and not binds.is_empty():
							var q:=Vector3.ZERO;var m:=Vector3.ZERO
							for j in per:
								var w:=weights[k*per+j]
								if w>0.:var b: Transform3D=binds[bones[k*per+j]];q+=b*p*w;m+=b.basis*n*w
							p=q;n=m
						P.append(to*p);N.append((to.basis*n).normalized());C.append(colour(mat,col[k] if k<col.size() else Color(1,0,0,1)))
					for f in a[Mesh.ARRAY_INDEX]:F.append(first+f)
			var all: Array=[];all.resize(Mesh.ARRAY_MAX);all[Mesh.ARRAY_VERTEX]=P;all[Mesh.ARRAY_NORMAL]=N;all[Mesh.ARRAY_COLOR]=C;all[Mesh.ARRAY_INDEX]=F
			var work:=ImporterMesh.new();work.add_surface(Mesh.PRIMITIVE_TRIANGLES,all);work.generate_lods(80.,0.,[]);var best:=F
			for l in work.get_surface_lod_count(0):
				var f:=work.get_surface_lod_indices(0,l)
				if f.size()/3>=FACES*.45:best=f
			# only the points that are left
			var new:={};var P2:=PackedVector3Array();var N2:=PackedVector3Array();var C2:=PackedColorArray();var F2:=PackedInt32Array()
			for f in best:
				if not new.has(f):new[f]=P2.size();P2.append(P[f]);N2.append(N[f]);C2.append(C[f])
				F2.append(new[f])
			var out: Array=[];out.resize(Mesh.ARRAY_MAX);out[Mesh.ARRAY_VERTEX]=P2;out[Mesh.ARRAY_NORMAL]=N2;out[Mesh.ARRAY_COLOR]=C2;out[Mesh.ARRAY_INDEX]=F2
			var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
			var paint:=StandardMaterial3D.new();paint.vertex_color_use_as_albedo=true;paint.vertex_color_is_srgb=true;paint.roughness=.85;paint.cull_mode=BaseMaterial3D.CULL_DISABLED;mesh.surface_set_material(0,paint)
			var file:=Folk.DIR+"%s_mini_%d.res"%[kind,i+1];ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS);print("MINI ",kind,i+1," ",F.size()/3," -> ",F2.size()/3," KB ",FileAccess.get_file_as_bytes(file).size()/1024);model.free()
	quit()
