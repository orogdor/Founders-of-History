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
	for family in Ground.TERRAIN_ATLASES:
		var atlas: Texture2D = world.get_shader_parameter("painted_" + family)
		assert(atlas != null and atlas == ground.get_shader_parameter("painted_" + family))
		assert(atlas.get_size() == Vector2(1664,832))
		assert(atlas.resource_path == Ground.TERRAIN_ATLASES[family])
		print("SHARED_TERRAIN ",family," ",atlas.resource_path)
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
	await process_frame
	await process_frame
	var deadline := Time.get_ticks_msec() + 180000
	while scene.detail_loading_overlay.visible or not Ground.requests.is_empty() or not Ground.waiting.is_empty():
		await process_frame
		if Time.get_ticks_msec() > deadline:
			push_error("Detail terrain was not ready in time")
			quit(1)
			return
	for frame in 8: await process_frame
	await capture("detail")
	scene.zoom = 22.0
	scene.update_camera()
	for frame in 8: await process_frame
	await capture("detail-near")
	print("TERRAIN_PLAYTEST_OK")
	quit()

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image != null and not image.is_empty())
	assert(image.save_png(OS.get_environment("CAPTURE_DIR") + "/" + label + ".png")==OK)
