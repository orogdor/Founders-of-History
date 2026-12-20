extends SceneTree

func bake(path:String, era:int)->bool:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(path, state)!=OK:return false
	var count:=0
	for part in state.get_nodes():
		if part.mesh<0:continue
		var source:ImporterMesh=state.get_meshes()[part.mesh].mesh
		if source.get_surface_count()!=1 or source.get_surface_arrays(0)[Mesh.ARRAY_COLOR]==null:return false
		source.set_surface_material(0,null)
		source.generate_lods(65.,25.,[])
		var key:=part.resource_name
		if not key.ends_with("_"+str(era)):return false
		print(key," ",source.get_surface_lod_count(0)," LODs")
		if ResourceSaver.save(source.get_mesh(),"res://assets/town_life/"+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK:return false
		count+=1
	return count==(14 if era==0 else 20 if era==4 else 19 if era in [3,5] else 17)

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():push_error("Pass the Blender output directory after --");quit(1);return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/town_life"))
	for era in 7:
		if not bake(args[0].path_join("civic_%s.glb"%era),era):
			push_error("Missing or invalid asset in era "+str(era))
			quit(1)
			return
	quit(0)
