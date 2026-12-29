extends SceneTree
# Replay a local save without writing it. This measures poses on the game
# clock, not the hardware frame rate. A discontinuity is a diagnostic:
# a particular save may also contain deliberate teleports and respawns.
# godot --headless --fixed-fps 60 -s res://tests/detail_city_motion.gd -- /path/to/save.json [frames]
const WARMUP:=45
var previous:Dictionary={}
var totals:Dictionary={}
var frame:=0
var scene

func _initialize()->void:
	run.call_deferred()

func sample(group:String,identity:Variant,model:Node3D,motion:HumanMotion)->void:
	if not is_instance_valid(model) or not model.is_visible_in_tree() or motion==null:return
	var key:=group+"/"+str(identity)
	var pos:=Vector2(model.position.x,model.position.z)
	var now:=float(scene.elapsed)
	if previous.has(key) and previous[key].frame==frame-1 and frame>WARMUP:
		var step:=now-float(previous[key].time)
		if step>0.:
			if not totals.has(group):
				totals[group]={"pairs":0,"maxSpeed":0.,"over30mps":0,"noGaitOver1_2mps":0}
			var row:Dictionary=totals[group]
			var speed:=pos.distance_to(previous[key].at)/step
			row.pairs+=1
			row.maxSpeed=maxf(row.maxSpeed,speed)
			if speed>30.:row.over30mps+=1
			if speed>1.2 and not motion.state_moving:row.noGaitOver1_2mps+=1
	previous[key]={"frame":frame,"time":now,"at":pos}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not FileAccess.file_exists(args[0]):
		printerr("Pass a town save and optionally the number of frames.")
		quit(2)
		return
	var count:=maxi(WARMUP+2,int(args[1])) if args.size()>1 else 1440
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	scene.autosave_suspended=true
	scene.load_partial(args[0])
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.paused=true
	if scene.game.cities.is_empty():
		printerr("The save needs an existing town.")
		quit(2)
		return
	if scene.detail_mode:scene.toggle_detail()
	var index:=int(scene.active_city_index)
	if index<0 or index>=scene.game.cities.size():index=0
	var city:Dictionary=scene.game.cities[index]
	scene.active_city_index=index
	scene.player=Vector2i(city.c,city.r)
	scene.selected=scene.player
	scene.graphics_daylight="day"
	scene.update_daylight()
	scene.open_selected_tile()
	scene.zoom=30.
	scene.camera_target=Vector3.ZERO
	scene.map_change_time=0.
	scene.update_camera()
	scene.game_hud.visible=false
	for i in 600:
		await process_frame
		if not scene.detail_loading_initial:break
	var view=scene.detail_root
	if not is_instance_valid(view) or scene.detail_loading_initial:
		printerr("Town close-up did not load.")
		quit(2)
		return
	scene.paused=false
	var start:=float(scene.elapsed)
	for i in count:
		await process_frame
		frame=i
		for k in view.worker_models:
			var group:="porters" if str(k).begins_with("cargo:") else "workers"
			sample(group,k,view.worker_models[k],view.worker_motions[k])
		for j in view.builder_people.size():
			sample("builders",view.builder_keys[j],view.builder_people[j],view.builder_motions[j])
		for k in view.patrol_models:
			sample("patrol",k,view.patrol_models[k],view.patrol_motion[k])
		if is_instance_valid(view.village_life):
			for actor in view.village_life.actors:
				sample("residents",actor.resident,actor.root,actor.motion)
	print("DETAIL_CITY_MOTION ",scene.player," frames=",count," seconds=",scene.elapsed-start," ",JSON.stringify(totals))
	scene.paused=true
	scene.toggle_detail()
	await process_frame
	scene.queue_free()
	await process_frame
	quit(1 if totals.is_empty() else 0)
