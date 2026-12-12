extends SceneTree

# Most gameplay tests instantiate main.tscn directly, skipping the real loader.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var loader = load("res://bootstrap.tscn").instantiate()
	root.add_child(loader)
	current_scene = loader
	var last_progress := 0.0
	for step in 7200:
		await process_frame
		if current_scene and current_scene.scene_file_path == "res://main.tscn":
			for i in 12:await process_frame
			var menu = current_scene.game_hud.game_menu
			if not menu.at_title or not menu.new_tile.is_visible_in_tree():
				push_error("Main scene did not open the title menu")
				quit(1)
				return
			print("BOOTSTRAP_OK ",step," ",current_scene.scene_file_path)
			current_scene.queue_free()
			for i in 6:await process_frame
			quit(0)
			return
		if is_instance_valid(loader) and current_scene == loader:
			if loader.retry.visible or loader.progress_bar.value < last_progress:break
			last_progress = loader.progress_bar.value
	push_error("Startup stalled or failed before opening the main menu")
	quit(1)
