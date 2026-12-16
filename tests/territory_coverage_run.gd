extends "res://tests/natural_iron_playtest.gd"
## Accelerated playthrough from a save until realm borders cover a share of the land.
## Reports towns, villages, residents and how the frame time splits between the
## walking residents and everything else, so the simulation cost can be projected.
## godot --headless --path . --script res://tests/territory_coverage_run.gd -- <save> <target share> <max game minutes> <wall minutes> <checkpoint>

class TimedResidents extends "res://scripts/settlement_residents.gd":
	var spent_usec:=0
	func tick(state: Dictionary, delta: float, peace: bool, runtimes: Dictionary = {}) -> void:
		var t:=Time.get_ticks_usec()
		super.tick(state,delta,peace,runtimes)
		spent_usec+=Time.get_ticks_usec()-t

var scene
var land_cells:=0

func coverage() -> float:
	if land_cells==0:
		for cell in scene.grid:
			if cell.get("land",false):land_cells+=1
	var owned:=0
	var territory:Dictionary=scene.territory_allocation.get("territory",{})
	for key in territory:
		var parts:PackedStringArray=str(key).split(":")
		var index:=int(parts[1])*220+int(parts[0])
		if index>=0 and index<scene.grid.size() and scene.grid[index].get("land",false):owned+=1
	return float(owned)/maxf(1.0,float(land_cells))

func report(label:String,residents:TimedResidents,frame_usec:int,frames:int,wall_ms:int,game_minutes:float) -> void:
	var game:Dictionary=scene.game
	var towns:=0;var town_people:=0;var districts:=0;var population:=0;var per_team:={}
	for city in game.cities:
		towns+=1;districts+=city.get("districts",{}).size()
		town_people+=city.get("residentLife",{}).get("people",[]).size()
		population+=int(city.get("population",city.get("economy",{}).get("population",0)))
		per_team[int(city.team)]=int(per_team.get(int(city.team),0))+1
	var villages:=0;var village_people:=0
	for landmark in game.get("landmarks",[]):
		if str(landmark.get("kind",""))=="village":
			villages+=1;village_people+=landmark.get("residentLife",{}).get("people",[]).size()
	var share_res:=float(residents.spent_usec)/maxf(1.0,float(frame_usec))
	print("COVERAGE %s T=%.1fmin land=%.1f%% towns=%d %s districts=%d villages=%d walkers_towns=%d walkers_villages=%d armies=%d ages=%s | wall %.1fs per game-min, frame mean %.2f ms, residents %.0f%% of frame time"%[label,float(game.time)/60.0,coverage()*100.0,towns,str(per_team),districts,villages,town_people,village_people,game.armies.size(),str(game.ages),wall_ms/1000.0/maxf(0.01,game_minutes),frame_usec/1000.0/maxi(1,frames),share_res*100.0])

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	var save_path:=a[0] if a.size()>0 else "user://perf_iron.json"
	var target:=float(a[1]) if a.size()>1 else 0.9
	var max_minutes:=float(a[2]) if a.size()>2 else 2000.0
	var wall_limit:=float(a[3])*60000.0 if a.size()>3 else 100.0*60000.0
	var checkpoint:=a[4] if a.size()>4 else "user://coverage_run.json"
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.load_partial(save_path)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	scene.game_hud.game_menu.close_menu();scene.set_process(false);scene.paused=false
	var residents:=TimedResidents.new()
	residents.frame_budget_usec=scene.RESIDENT_FRAME_BUDGET_USEC
	scene.resident_simulation=residents
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city:Dictionary=scene.game.cities[mine] if mine>=0 else {}
	var runtime:Dictionary=scene.ensure_city_runtime(city) if mine>=0 else {}
	if mine>=0:
		scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	for f in 4:
		scene._process(0.25);await process_frame
	var wall0:=Time.get_ticks_msec()
	var wall_mark:=wall0;var frame_usec:=0;var frames:=0;var minutes_mark:=float(scene.game.time)/60.0
	var next_report:=minutes_mark;var next_save:=minutes_mark+30.0
	report("start",residents,1,1,0,1.0)
	var s:=0
	while float(scene.game.time)<max_minutes*60.0:
		var t:=Time.get_ticks_usec()
		scene._process(0.25)
		frame_usec+=Time.get_ticks_usec()-t;frames+=1
		if mine>=0 and s%8==0 and mine<scene.game.cities.size():
			if not runtime.has("plotSurvey"):follow_era_notice(scene,city,runtime)
			scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
		if s%48==0:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
		if s%40==0:await process_frame
		s+=1
		var now:=float(scene.game.time)/60.0
		if now>=next_report:
			report("run",residents,frame_usec,frames,Time.get_ticks_msec()-wall_mark,now-minutes_mark)
			wall_mark=Time.get_ticks_msec();frame_usec=0;frames=0;residents.spent_usec=0;minutes_mark=now
			next_report=now+10.0
			if coverage()>=target:print("TARGET_REACHED");break
		if now>=next_save:
			print("CHECKPOINT ",scene.save_partial(false,checkpoint)," T=%.1f"%now)
			next_save=now+30.0
		if Time.get_ticks_msec()-wall0>wall_limit:
			print("WALL_LIMIT");break
	report("end",residents,maxi(1,frame_usec),maxi(1,frames),Time.get_ticks_msec()-wall_mark,maxf(0.01,float(scene.game.time)/60.0-minutes_mark))
	print("CHECKPOINT ",scene.save_partial(false,checkpoint)," T=%.1f"%(float(scene.game.time)/60.0))
	quit()
