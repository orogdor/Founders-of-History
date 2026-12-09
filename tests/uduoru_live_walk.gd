extends SceneTree
# Drive the actual first-person controller while the normal main loop runs.
# The same engine input path is used by keyboard play; this is not Android QA.
const Grid=preload("res://scripts/campaign_grid.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const COL:=88
const ROW:=140
const UNIT:=Vector2(4.5,3.9)
var host:Node
var walker:Node
var timer:=0.
var recorded:Array[float]=[]
var out:=""
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	if ok:return
	failures+=1
	printerr("UDUORU_LIVE_FAIL ",what)

func input(key:Key,down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.physical_keycode=key
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func wait_frames(seconds:float, measure:=false)->void:
	var start:=Time.get_ticks_msec()
	var last:=Time.get_ticks_usec()
	while (Time.get_ticks_msec()-start)/1000. < seconds:
		await process_frame
		var now:=Time.get_ticks_usec()
		if measure:recorded.append((now-last)/1000.)
		last=now

func move(a:Vector2,b:Vector2,deadline:float,stop_at:float)->Dictionary:
	if walker.active:walker.exit_walking()
	if not walker.place_at(a.x,a.y):return {"placed":false}
	var dir:=(b-a).normalized()
	walker.yaw=atan2(-dir.x,-dir.y);walker.pitch=-.10
	var started:=Time.get_ticks_msec()
	var started_sim:float=host.game.time
	var current:=a
	var reached:=false
	input(KEY_W,true)
	# Compatibility's software driver can take several hundred ms per
	# frame. Test walking distance in simulation time, with a wall guard.
	while host.game.time-started_sim<deadline and (Time.get_ticks_msec()-started)/1000.<maxf(24.,deadline*7.):
		await process_frame
		current=Vector2(walker.pos.x,walker.pos.z)
		if current.dot(dir)>=b.dot(dir)-stop_at:
			reached=true
			break
	input(KEY_W,false)
	return {"placed":true,"reached":reached,"from":[a.x,a.y],"target":[b.x,b.y],
		"end":[current.x,current.y],"travel":current.distance_to(a),
		"seconds":(Time.get_ticks_msec()-started)/1000.,"gameSeconds":host.game.time-started_sim}

func screenshot(label_name:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im!=null:im.save_png(out.path_join(label_name+".png"))

func run()->void:
	var argv:=OS.get_cmdline_user_args()
	if not argv.is_empty():out=argv[0];DirAccess.make_dir_recursive_absolute(out)
	var duration:=float(argv[1]) if argv.size()>1 else 60.
	host=load("res://main.tscn").instantiate()
	root.add_child(host);current_scene=host
	host.set_process(false);host.autosave_suspended=true
	host.begin_world_generation(12345)
	while host.generation_thread!=null:await process_frame
	host.game.time=121.;host.end_migration();host.menu_open=false
	host.graphics_daylight="day";host.elapsed=121.
	if "--no-shadows" in argv:host.graphics_shadows=false
	host.update_daylight()
	host.game_hud.opening_guide.dismiss_panel()
	for r in range(ROW-2,ROW+3):
		for c in range(COL-2,COL+3):
			host.game.explored[0]["%d:%d"%[c,r]]=true
	host.game.visionRevision=int(host.game.get("visionRevision",0))+1
	host.refresh_fog()
	host.selected=Vector2i(COL,ROW);host.open_selected_tile()
	check(host.detail_mode,"Game menu did not open the ford tile")
	if not host.detail_mode:quit(1);return
	var cell:Dictionary=host.grid[ROW*Grid.COLS+COL]
	var reach:=Rivers.sample(host.grid,host.world_height_samples,cell,host.world_river_graph,12)
	if reach.size()<10:quit(1);return
	var offset:=Grid.center(COL,ROW)
	var center:=(Vector2(reach[0].x,reach[0].z)-offset)*UNIT
	var tangent:Vector2=((Vector2(reach[1].x,reach[1].z)-offset)*UNIT-center).normalized()
	var side:=tangent.orthogonal()
	var width:float=float(reach[0].width)*4.5
	var first_bank:=center+side*(width+5.)
	var last_bank:=center-side*(width+5.)
	walker=host.fpv_walker
	var nav:RefCounted=host.river_navigation_for(COL,ROW,host.detail_root.heights)
	host.paused=false;host.simulation_paused=false
	host.set_process(true)
	var started:=Time.get_ticks_msec()
	var initial_time:float=host.game.time
	var crossing:=await move(first_bank,last_bank,15.,2.8)
	check(crossing.get("reached",false),"Human keyboard walk did not reach the other bank")
	await screenshot("worker-camera-past-ford")
	var back:=await move(last_bank,first_bank,15.,2.8)
	check(back.get("reached",false),"Human keyboard return did not reach the starting bank")
	# Stay beside the real same stream, far enough from the gravel corridor.
	var sample:Dictionary=reach[7]
	var deep:=(Vector2(sample.x,sample.z)-offset)*UNIT
	var down:=(Vector2(reach[8].x,reach[8].z)-offset)*UNIT
	var deep_side:=(down-deep).normalized().orthogonal()
	var deep_start:=deep+deep_side*(float(sample.width)*4.5+5.)
	check(host.fpv_walker.blocked(deep.x,deep.y),"Deep stream was not blocked")
	var blocked_try:=await move(deep_start,deep-deep_side*(float(sample.width)*4.5+5.),6.,1.)
	check(blocked_try.get("placed",false) and not blocked_try.get("reached",true),"A player waded through unmarked deep water")
	var elapsed:=(Time.get_ticks_msec()-started)/1000.
	await wait_frames(maxf(3.,duration-elapsed),true)
	check(host.game.time>initial_time+10.,"Simulation did not continue during the live walk")
	recorded.sort()
	var result:={"elapsed":(Time.get_ticks_msec()-started)/1000.,"gameSeconds":host.game.time-initial_time,
		"walk":crossing,"reverse":back,"deep":blocked_try,"failureCount":failures,"sampleFrames":recorded.size()}
	if not recorded.is_empty():
		result["lastSegmentFrameMsP50"]=recorded[int(recorded.size()*.50)]
		result["lastSegmentFrameMsP95"]=recorded[int(recorded.size()*.95)]
	print("UDUORU_LIVE ",JSON.stringify(result))
	quit(0 if failures==0 else 1)
