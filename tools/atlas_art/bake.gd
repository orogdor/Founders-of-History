extends SceneTree
## Convert the Blender interchange files to compressed, single-surface Godot meshes.
## Keep material assignment in the game so the mesh data is shared across instances.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the directory of exported GLBs after --")
		quit(1)
		return
	var output := "res://assets/living_atlas/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var count := 0
	for file in DirAccess.get_files_at(args[0]):
		if file.get_extension() != "glb":
			continue
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var error := doc.append_from_file(args[0].path_join(file),state)
		if error != OK or state.get_meshes().size() != 1:
			push_error("Bad glTF file " + file)
			quit(1)
			return
		var source: ImporterMesh = state.get_meshes()[0].mesh
		if source.get_surface_count() != 1 or source.get_surface_arrays(0)[Mesh.ARRAY_COLOR] == null:
			push_error("Expected one painted surface in " + file)
			quit(1)
			return
		source.set_surface_material(0,null)
		if not file.ends_with("_far.glb"):
			source.generate_lods(60.0,25.0,[])
		var mesh := source.get_mesh()
		var path := output + file.get_basename() + ".res"
		if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Failed to write " + path)
			quit(1)
			return
		count += 1
		print(file," ",mesh.surface_get_array_index_len(0)/3," tris, ",source.get_surface_lod_count(0)," LODs ",mesh.get_aabb())
	print("Saved ",count," meshes")
	quit(0 if count==54 else 1)
