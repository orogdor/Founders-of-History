extends SceneTree
## Render load of a saved town in the detail view at noon, per shadow quality.
## Needs a real renderer: xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/perf_render_budget.gd -- <save>
var scene

func _initialize() -> void:
	call_deferred("run")

func measure(label:String,frames:=10)->void:
	for i in 4:
		scene._process(1.0/60.0);await process_frame
	var dc:=0.0;var prim:=0.0;var obj:=0.0
	for i in frames:
		scene._process(1.0/60.0);await process_frame
		dc+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prim+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		obj+=Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var sun_shadow:bool=scene.sunlight.shadow_enabled if scene.sunlight!=null else false
	print("PERF_RENDER %-28s drawcalls=%5d primitives=%9d objects=%5d sun_shadow=%s"%[label,int(dc/frames),int(prim/frames),int(obj/frames),sun_shadow])

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var path:=args[0] if args.size()>0 else "user://perf_iron.json"
	if not FileAccess.file_exists(path):
		print("PERF_SKIP missing save ",path);quit();return
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.load_partial(path)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	scene.game_hud.game_menu.close_menu();scene.paused=false;scene.set_process(false)
	scene.graphics_daylight="day";scene.update_daylight()
	var mine:=0
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city:Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.camera_target=scene.cell_position(scene.player);scene.update_camera()
	for quality in [2,1,0]:
		scene.set_shadow_quality(quality);scene.graphics_shadows=quality>0
		if scene.detail_mode:scene.toggle_detail()
		for f in 10:
			scene._process(1.0/60.0);await process_frame
		scene.toggle_detail()
		var f:=0
		while f<900:
			scene._process(1.0/60.0);await process_frame;f+=1
			if f>60 and not scene.detail_root.tree_pending:break
		var hall:Dictionary=city.economy.buildings[0]
		for z in [60.0,30.0]:
			scene.camera_target=Vector3(float(hall.x),0,float(hall.z));scene.zoom=z;scene.update_camera()
			await measure("shadows=%d detail zoom %d"%[quality,int(z)])
	quit()
