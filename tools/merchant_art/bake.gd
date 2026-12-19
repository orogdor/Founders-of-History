extends SceneTree
# Bake plain scene resources with shared indexed meshes. Keep the axle pivot
# from Blender so changes in tyre radius need no corresponding runtime change.
func bake(file: String, key: String) -> bool:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(file, state) != OK:
		return false
	var root := Node3D.new()
	root.name = "MerchantVessel" if not key.begins_with("road") else "MerchantWagon"
	for part in state.get_nodes():
		if part.mesh < 0:
			continue
		var source: ImporterMesh = state.get_meshes()[part.mesh].mesh
		if source.get_surface_count() != 1 or source.get_surface_arrays(0)[Mesh.ARRAY_COLOR] == null:
			root.free()
			return false
		source.set_surface_material(0,null)
		source.generate_lods(65.0,25.0,[])
		var node := MeshInstance3D.new()
		node.name = part.resource_name.trim_prefix(key+"_")
		node.position = part.position
		node.mesh = source.get_mesh()
		root.add_child(node)
		node.owner = root
		print(key," ",node.name," ",node.mesh.surface_get_array_index_len(0)/3," tris, ",source.get_surface_lod_count(0)," LODs")
	var scene := PackedScene.new()
	var complete := root.has_node("Body") and (root.has_node("Load") or not (key.begins_with("sea_") or key.begins_with("road_"))) and scene.pack(root)==OK
	root.free()
	return complete and ResourceSaver.save(scene,"res://assets/merchant_fleet/"+key+".scn",ResourceSaver.FLAG_COMPRESS)==OK

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the directory of exported GLBs after --")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/merchant_fleet"))
	for era in 7:
		var modes := ["sea"] if "--navy" in args else ["road","sea"]
		if era in [1,2]:modes.append_array(["dispatch","fishing_boat","transport","warship"])
		if era==2:modes.append("ram_galley")
		for mode in modes:
			var key := "%s_%d" % [mode,era]
			if not bake(args[0].path_join(key+".glb"),key):
				push_error("Invalid model "+key)
				quit(1)
				return
	quit(0)
