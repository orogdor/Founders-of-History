extends SceneTree
## Turns what build.py made (/tmp/beasts) into game files: assets/beasts/<species>.scn with skeleton,
## three levels of detail and all movements (gaits.gd).
##   godot --headless --path . -s tools/beasts/bake.gd [-- species …]
const Gaits:=preload("res://tools/beasts/gaits.gd")
const OUT:="res://assets/beasts/%s.scn"
const RANGES:={"near":[0.,16.],"mid":[16.,48.],"far":[48.,0.]}

func _init() -> void:
	var folder:=OS.get_environment("BEASTS") if OS.get_environment("BEASTS")!="" else "/tmp/beasts"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/beasts"))
	var names:=OS.get_cmdline_user_args()
	if names.is_empty():
		for f in DirAccess.get_files_at(folder):
			if f.ends_with(".json"):names.append(f.get_basename())
	for name in names:
		var head: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"/"+name+".json"))
		var blob:=FileAccess.get_file_as_bytes(folder+"/"+name+".bin")
		var scene:=make(name,head,blob)
		var pack:=PackedScene.new();pack.pack(scene)
		ResourceSaver.save(pack,OUT%name,ResourceSaver.FLAG_COMPRESS)
		print("%-12s %5d KB  %s"%[name,FileAccess.get_file_as_bytes(OUT%name).size()/1024,scene.get_node("AnimationPlayer").get_animation_list()])
		scene.free()
	quit()

static func floats(blob: PackedByteArray,at: Array) -> PackedFloat32Array:return blob.slice(int(at[0]),int(at[0])+int(at[1])).to_float32_array()
static func ints(blob: PackedByteArray,at: Array) -> PackedInt32Array:return blob.slice(int(at[0]),int(at[0])+int(at[1])).to_int32_array()

static func make(name: String,head: Dictionary,blob: PackedByteArray) -> Node3D:
	var root:=Node3D.new();root.name=name.capitalize().replace(" ","")
	var skeleton:=Skeleton3D.new();skeleton.name="Skeleton3D";root.add_child(skeleton);skeleton.owner=root
	var place: Dictionary={}
	for b in head.bones:
		var i:=skeleton.add_bone(b[0]);var at:=Vector3(b[2][0],b[2][1],b[2][2]);place[b[0]]=at
		var parent:=skeleton.find_bone(b[1]) if b[1]!=null else -1
		skeleton.set_bone_parent(i,parent)
		skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,at-(place[b[1]] if b[1]!=null else Vector3.ZERO)))
		skeleton.set_bone_pose_position(i,skeleton.get_bone_rest(i).origin)
	var material:=ShaderMaterial.new();material.shader=load("res://scripts/beast_coat.gdshader")
	material.set_shader_parameter("fur",float(head.fur));material.set_shader_parameter("wool",float(head.wool))
	var skin:=skeleton.create_skin_from_rest_transforms()
	for level in head.meshes:
		var m: Dictionary=head.meshes[level];var n:=int(m.count)
		var v:=floats(blob,m.v);var nn:=floats(blob,m.n);var c:=floats(blob,m.c);var mm:=floats(blob,m.m);var fl:=floats(blob,m.flow)
		var V:=PackedVector3Array();var N:=PackedVector3Array();var C:=PackedColorArray();var U:=PackedVector2Array();var T:=PackedFloat32Array();var R:=PackedFloat32Array()
		for i in n:
			V.append(Vector3(v[i*3],v[i*3+1],v[i*3+2]));N.append(Vector3(nn[i*3],nn[i*3+1],nn[i*3+2]))
			C.append(Color(c[i*4],c[i*4+1],c[i*4+2],c[i*4+3]));U.append(Vector2(mm[i*2],mm[i*2+1]))
			T.append_array([fl[i*3],fl[i*3+1],fl[i*3+2],1.]);R.append_array([v[i*3],v[i*3+1],v[i*3+2]])
		var a: Array=[];a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=V;a[Mesh.ARRAY_NORMAL]=N;a[Mesh.ARRAY_COLOR]=C;a[Mesh.ARRAY_TEX_UV]=U;a[Mesh.ARRAY_TANGENT]=T;a[Mesh.ARRAY_CUSTOM0]=R
		if level=="near" and place.has("loin"):   # the belly rests on the ground when the animal lies
			var loin:=skeleton.find_bone("loin");var bi:=ints(blob,m.bi);var bw:=floats(blob,m.bw);var belly:=INF
			for i in n:
				for k in 4:
					if bi[i*4+k]==loin and bw[i*4+k]>0.6:belly=minf(belly,V[i].y)
			if belly<INF:skeleton.set_meta("belly",belly)
		a[Mesh.ARRAY_BONES]=ints(blob,m.bi);a[Mesh.ARRAY_WEIGHTS]=floats(blob,m.bw);a[Mesh.ARRAY_INDEX]=ints(blob,m.f)
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(0,material)
		var mi:=MeshInstance3D.new();mi.name=String(level).capitalize();mi.mesh=mesh;mi.skin=skin
		mi.visibility_range_begin=RANGES[level][0];mi.visibility_range_end=RANGES[level][1]
		skeleton.add_child(mi);mi.owner=root;mi.skeleton=NodePath("..")
		if level=="far":mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("species",name);root.set_meta("fur",float(head.fur));root.set_meta("shells",int(head.shells))
	var player:=AnimationPlayer.new();player.name="AnimationPlayer";root.add_child(player);player.owner=root
	player.add_animation_library("",Gaits.library(skeleton,name,head.move,Vector3(head.muzzle[0],head.muzzle[1],head.muzzle[2])))
	return root
