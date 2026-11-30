extends SceneTree

const Ground = preload("res://scripts/detail_ground_material.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var menu = scene.game_hud.game_menu
	menu.new_tile.pressed.emit()
	menu.size_choice.select(0)
	menu.seed.text = "painted-northern-coast"
	menu.start_new()
	while scene.generation_thread != null: await process_frame
	var world: ShaderMaterial = scene.terrain.get_surface_override_material(0)
	var ground: ShaderMaterial = Ground.make_material(Color("779649"), 0.8)
	for family in scene.WORLD_TERRAIN_ATLASES:
		var atlas: Texture2D = world.get_shader_parameter("painted_" + family)
		assert(atlas.resource_path == scene.WORLD_TERRAIN_ATLASES[family])
	for family in Ground.FAMILIES:
		assert(ground.get_shader_parameter("painted_" + family).resource_path == Ground.PaintedMaterials.ROOT + family + "_atlas.png")
	for family in ["wild_grass","limestone","scree"]:
		assert(ground.get_shader_parameter(family).resource_path == Ground.NATURE_ART + family + ".png")
	print("WORLD_AND_DETAIL_TEXTURES_OK")
	scene.zoom = 20.0
	scene.update_camera()
	if not scene.reveal_all: scene.toggle_fog()
	for frame in 240:
		await process_frame
		if frame > 45 and scene.world_vegetation.chunks.size() >= 5: break
	await capture("world")
	scene.toggle_detail()
	assert(scene.detail_mode)
	scene.zoom = 40.0
	scene.update_camera()
	await wait_for_ground(scene)
	await capture("detail")
	scene.zoom = 22.0
	scene.update_camera()
	for frame in 8: await process_frame
	await capture("detail-near")
	scene.toggle_detail()
	var best := INF
	for index in scene.grid.size():
		if scene.visual_biome(index) != "grassland" or scene.is_forest_core(index): continue
		var cell: Dictionary = scene.grid[index]
		if float(cell.h) < 8.0 or cell.get("river",false): continue
		var at := Vector2i(int(cell.c),int(cell.r))
		var distance := Vector2(scene.player-at).length_squared()
		if distance < best and at != scene.player:
			best = distance
			scene.selected = at
	assert(best < INF)
	scene.open_selected_tile()
	scene.zoom = 28.0
	scene.update_camera()
	await wait_for_ground(scene)
	# Choose a clearing between actual tree locations on this tile.
	var tree_positions: Array[Vector2] = []
	for prop in scene.detail_root.resources:
		if prop.get("type","") == "tree" or scene.detail_root.tree_indices.has(prop.get("id",-1)):
			tree_positions.append(Vector2(prop.x, prop.z))
	for tree in scene.detail_root.fill_trees:
		tree_positions.append(Vector2(tree.x, tree.z))
	var clearance := -1.0
	for x in range(-65,66,8):
		for z in range(-55,56,8):
			if scene.detail_root.display_height(x,z) < 1.0: continue
			var nearest := 900.0
			for tree in tree_positions: nearest = minf(nearest,tree.distance_squared_to(Vector2(x,z)))
			if nearest > clearance:
				clearance = nearest
				scene.camera_target = Vector3(x,0,z)
	scene.update_camera()
	for frame in 6: await process_frame
	await capture("meadow")
	print("TERRAIN_PLAYTEST_OK")
	quit()

func wait_for_ground(scene: Node) -> void:
	await process_frame
	await process_frame
	var deadline := Time.get_ticks_msec() + 180000
	while scene.detail_loading_overlay.visible or not Ground.requests.is_empty() or not Ground.waiting.is_empty():
		await process_frame
		if Time.get_ticks_msec() > deadline:
			push_error("Terrain was not ready")
			quit(1)
			return
	for frame in 8: await process_frame

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image != null and not image.is_empty())
	assert(image.save_png(OS.get_environment("CAPTURE_DIR") + "/" + label + ".png")==OK)
