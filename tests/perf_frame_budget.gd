extends SceneTree
## Frame-time benchmark on a saved game.
## Usage: godot --headless --path . --script res://tests/perf_frame_budget.gd -- <save path> <world|detail> <frames>
## Prints mean and percentile main-loop times, hitch counts and the cost of one autosave.
var scene

func _initialize() -> void:
	call_deferred("run")

func pct(sorted:Array,p:float)->float:
	return sorted[clampi(int(p*sorted.size()),0,sorted.size()-1)] if not sorted.is_empty() else 0.0

func step(frames:int)->void:
	for f in frames:
		scene._process(1.0/60.0)
		await process_frame

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var path:=args[0] if args.size()>0 else "user://perf_iron.json"
	var mode:=args[1] if args.size()>1 else "detail"
	var frames:=int(args[2]) if args.size()>2 else 1200
	if not FileAccess.file_exists(path):
		print("PERF_SKIP missing save ",path);quit();return
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var t:=Time.get_ticks_msec()
	scene.load_partial(path)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	print("PERF_LOAD_MS ",Time.get_ticks_msec()-t)
	scene.game_hud.game_menu.close_menu();scene.paused=false;scene.set_process(false)
	var mine:=0
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city:Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.camera_target=scene.cell_position(scene.player);scene.update_camera()
	await step(30)
	if mode=="detail":
		t=Time.get_ticks_msec();scene.toggle_detail();print("PERF_TOGGLE_DETAIL_MS ",Time.get_ticks_msec()-t)
		var f:=0
		while f<900:
			scene._process(1.0/60.0);await process_frame;f+=1
			if f>60 and not scene.detail_root.tree_pending:break
		await step(60)
	var times:=[]
	for f in frames:
		var u:=Time.get_ticks_usec()
		scene._process(1.0/60.0)
		times.append((Time.get_ticks_usec()-u)/1000.0)
		await process_frame
	var s:=times.duplicate();s.sort()
	var total:=0.0
	for x in times:total+=x
	print("PERF_FRAMES %s n=%d mean=%.2f p50=%.2f p90=%.2f p99=%.2f max=%.2f ms over16=%d over33=%d over100=%d"%[mode,frames,total/frames,pct(s,.5),pct(s,.9),pct(s,.99),s[-1],s.filter(func(x):return x>16.7).size(),s.filter(func(x):return x>33.3).size(),s.filter(func(x):return x>100.0).size()])
	t=Time.get_ticks_msec()
	scene.save_partial(true,"user://perf_frame_budget_probe.json",true)
	print("PERF_AUTOSAVE_BLOCK_MS ",Time.get_ticks_msec()-t)
	var waited:=0
	while scene.save_thread!=null and waited<600:
		await step(1);waited+=1
	print("PERF_AUTOSAVE_DONE frames=",waited," ok=",FileAccess.file_exists("user://perf_frame_budget_probe.json"))
	quit()
