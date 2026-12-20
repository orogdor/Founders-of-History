extends SceneTree
## Convert the four ordered Blender construction phases into one indexed
## ArrayMesh per curtain/LOD. No exporter, geometry generation or Blender
## dependency is needed by the shipped game.
const DEST:="res://assets/town_life/curtains/"

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Expected Blender output directory")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var count:=0
	for file in DirAccess.get_files_at(args[0]):
		if not file.ends_with(".bin"):continue
		if not pack(args[0].path_join(file),file.get_basename()):
			push_error("Failed to bake "+file)
			quit(1)
			return
		count+=1
	print("Baked ",count," period wall meshes")
	quit(0 if count==42 else 1)

func pack(path:String,id:String)->bool:
	var stream:=FileAccess.open(path,FileAccess.READ)
	if not stream:return false
	var verts:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var cuts:=PackedVector2Array()
	for phase in 4:
		var nv:=stream.get_32()
		var ni:=stream.get_32()
		if nv<3 or ni<3 or ni%3!=0:return false
		var xyz:=stream.get_buffer(12*nv).to_float32_array()
		var ns:=stream.get_buffer(12*nv).to_float32_array()
		var rgba:=stream.get_buffer(4*nv)
		var refs:=stream.get_buffer(4*ni).to_int32_array()
		if refs.size()!=ni:return false
		var base:=verts.size()
		for i in nv:
			verts.append(Vector3(xyz[3*i],xyz[3*i+1],xyz[3*i+2]))
			normals.append(Vector3(ns[3*i],ns[3*i+1],ns[3*i+2]))
			colors.append(Color.from_rgba8(rgba[i*4],rgba[i*4+1],rgba[i*4+2],rgba[i*4+3]))
		for index in refs:
			if index<0 or index>=nv:return false
			indices.append(base+index)
		cuts.append(Vector2(verts.size(),indices.size()))
	if stream.get_position()!=stream.get_length():return false
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.resource_name=id
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta("blender_town",id)
	mesh.set_meta("phases",cuts)
	return ResourceSaver.save(mesh,DEST+id+".res",ResourceSaver.FLAG_COMPRESS)==OK
