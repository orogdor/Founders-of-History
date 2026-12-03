extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		quit(1)
		assert(ok,message)

func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	await process_frame
	var menu=scene.game_hud.game_menu
	check(scene.game.is_empty() and scene.grid.is_empty() and scene.terrain==null and scene.generation_thread==null,"Peamenüü avanes ilma maailma loomata")
	check(menu.at_title and menu.new_tile.is_visible_in_tree(),"Initial main menu")
	menu.new_tile.pressed.emit()
	check(menu.world_body.is_visible_in_tree(),"New match page")
	menu.world_type.select(1)
	menu.size_choice.select(0)
	menu.seed.text="map-preview-test"
	var preview_deadline:=Time.get_ticks_msec()+90000
	while menu.map_preview.texture==null:
		if Time.get_ticks_msec()>preview_deadline:
			check(false,"Map preview timed out")
			return
		await process_frame
	check(menu.preview_completed==["map-preview-test","continents",0],"Preview matches the chosen seed, type and size")
	check(scene.game.is_empty() and scene.grid.is_empty() and scene.terrain==null and scene.generation_thread==null,"Preview did not create a playable world")
	for setup in [[0,5,2],[1,1,1],[2,3,0]]:
		menu.open_menu(true)
		menu.size_choice.select(setup[0])
		menu.opponents.select(setup[1]-1)
		menu.refresh_banners()
		menu.world_type.select(setup[2])
		menu.seed.text="menu-20261130"
		menu.banners[0].select(6)
		menu.change_banner(6,0)
		menu.start_new()
		check(menu.world_loading and menu.background_art.visible and scene.menu_open,"Uue maailma laadimisvaade")
		while scene.generation_thread!=null:await process_frame
		check(not menu.visible and not menu.world_loading,"Valmis maailm avanes")
		var size:Vector2i=menu.Setup.SIZES[setup[0]]
		check(scene.grid.size()==size.x*size.y and scene.fog_image.get_size()==size,"Map size")
		check(scene.starts.size()==setup[1]+1 and scene.game.ages.size()==setup[1]+1,"Active nations")
		check(scene.game.teamColors[0]==menu.Setup.PALETTE[6],"Player color")
		check(scene.save_partial(false,"user://match-menu-test.json"),"Save match")
		scene.load_partial("user://match-menu-test.json")
		while scene.generation_thread!=null:await process_frame
		check(scene.game.mapSizeIndex==setup[0] and scene.game.ages.size()==setup[1]+1,"Restore setup")
		scene.game_hud.toggle_menu()
		check(scene.menu_open and not menu.at_title and not menu.new_tile.is_visible_in_tree(),"In-game menu")
		var clock:float=scene.game.time
		scene._process(2)
		check(scene.game.time==clock,"Simulation paused")
		menu.title_tile.pressed.emit()
		check(menu.at_title and menu.new_tile.is_visible_in_tree(),"Return to main menu")
		print("MATCH MENU PASS ",size," opponents ",setup[1])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://match-menu-test.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://match-menu-test.json.bak"))
	quit()
