extends "res://tests/natural_iron_playtest.gd"
## Accelerated playthrough until realm borders cover a share of the land.
## Substitute seed:4242:inland:1 for a save to observe one or more AI rivals
## with a passive player capital. Optional final argument is seconds per step.
## Reports towns, villages, residents and how the frame time splits between the
## walking residents and everything else, so the simulation cost can be projected.
## godot --headless --path . --script res://tests/territory_coverage_run.gd -- <save> <target share> <max game minutes> <wall minutes> <checkpoint> [step]

class TimedResidents extends "res://scripts/settlement_residents.gd":
	var spent_usec:=0
	func tick(state: Dictionary, delta: float, peace: bool, runtimes: Dictionary = {}) -> void:
		var t:=Time.get_ticks_usec()
		super.tick(state,delta,peace,runtimes)
		spent_usec+=Time.get_ticks_usec()-t

var scene
const RuralSites=preload("res://scripts/ai_rural.gd")
var land_cells:=0

func coverage() -> float:
	if land_cells==0:
		for cell in scene.grid:
			if cell.get("land",false):land_cells+=1
	var owned:=0
	var territory:Dictionary=scene.territory_allocation.get("national",{})
	for key in territory:
		var parts:PackedStringArray=str(key).split(":")
		var index:=int(parts[1])*CampaignGrid.COLS+int(parts[0])
		if index>=0 and index<scene.grid.size() and scene.grid[index].get("land",false):owned+=1
	return float(owned)/maxf(1.0,float(land_cells))

func report(label:String,residents:TimedResidents,frame_usec:int,frames:int,wall_ms:int,game_minutes:float) -> void:
	var game:Dictionary=scene.game
	var per_team:={}
	for team in game.ages.size():
		per_team[team]={"towns":0,"villages":0,"residents":0,"troops":0}
	for city:Dictionary in game.cities:
		var team:=int(city.team)
		var totals:Dictionary=per_team[team]
		totals.towns+=1
		totals.residents+=int(city.economy.realms[team].pop)
		for district:Dictionary in city.get("districts",{}).values():
			if not RuralSites.village_kind(city,district).is_empty():totals.villages+=1
	for unit:Dictionary in game.units:
		if AIMilitary.combat(unit):per_team[int(unit.team)].troops+=1
	report_economy(game)
	var share_res:=float(residents.spent_usec)/float(frame_usec) if frame_usec>0 else 0.
	print("COVERAGE %s T=%.1fmin land=%.1f%% realms=%s ages=%s | wall %.1fs per game-min, frame mean %.2f ms, residents %.0f%% of frame time"%[label,float(game.time)/60.0,coverage()*100.0,str(per_team),str(game.ages),wall_ms/1000.0/maxf(0.01,game_minutes),frame_usec/1000.0/maxi(1,frames),share_res*100.0])

func report_economy(game:Dictionary)->void:
	var totals:={"towns":game.cities.size(),"in_transit":game.get("migrants",[]).size(),"shipments":game.get("shipments",[]).size(),"wagons":game.get("supplyWagons",[]).size(),"hungry":0,"armyMeals":0.,"armyCost":0.,"sick":0,"masters":0,"mentored":0,"families":0,"shortages":0,"relief":0.,"wages":0.,"unfunded":0.,"repairs":0,"protected":0,"contacts":0,"war":0,"friendly":0,"allies":0}
	for city:Dictionary in game.cities:
		totals.families+=city.get("familyAccounts",{}).size()
		totals.armyMeals+=float(city.get("armyMealsBought",0.))
		totals.armyCost+=float(city.get("armyFoodSpent",0.))
		totals.sick+=int(city.get("sickWorkers",0))
		totals.shortages+=int(city.economy.realms[city.team].get("foodShortage",false))
		totals.relief+=float(city.get("reliefMeals",0))
		totals.wages+=float(city.get("wagesPaid",0))
		totals.unfunded+=float(city.get("unfundedWages",0))
		totals.repairs+=int(city.get("roadRepairs",0))
		totals.protected+=int(city.get("guardedCarts",0))
		for p:Dictionary in city.get("residentLife",{}).get("people",[]):
			if p.get("profession")=="Master":totals.masters+=1
			if p.has("mentorName"):totals.mentored+=1
	for army:Dictionary in game.armies:totals.hungry+=int(army.get("hungry",0))
	for pact:Dictionary in game.get("relations",{}).values():
		if pact.has("contactAt"):totals.contacts+=1
		if pact.status=="war":totals.war+=1
		if pact.status=="friendly":totals.friendly+=1
		if pact.get("allied",false):totals.allies+=1
	print("REALMS T=%.1f "%(float(game.time)/60.),JSON.stringify(totals))

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	var save_path:=a[0] if a.size()>0 else "user://perf_iron.json"
	var target:=float(a[1]) if a.size()>1 else 1./3.
	var max_minutes:=float(a[2]) if a.size()>2 else 2000.0
	var wall_limit:=float(a[3])*60000.0 if a.size()>3 else 100.0*60000.0
	var checkpoint:=a[4] if a.size()>4 else "user://coverage_run.json"
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var fresh:=save_path.begins_with("seed:")
	var step:=clampf(float(a[5]),.25,4.) if a.size()>5 else (.25 if not fresh else 1.)
	if fresh:
		var setup:=save_path.split(":")
		var menu=scene.game_hud.game_menu
		menu.open_menu()
		menu.seed.text=setup[1]
		menu.size_choice.select(0)
		menu.opponents.select(clampi(int(setup[3])-1,0,menu.opponents.item_count-1) if setup.size()>3 else 0)
		var world:=setup[2] if setup.size()>2 else "inland"
		for i in menu.world_type.item_count:
			if menu.world_type.get_item_metadata(i)==world:menu.world_type.select(i)
		menu.difficulty.select(1)
		menu.start_new()
		await process_frame
	else:scene.load_partial(save_path)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	scene.game_hud.game_menu.close_menu();scene.set_process(false);scene.paused=false
	scene.autosave_suspended=true
	if fresh:
		while scene.game.time<121.:scene._process(.5)
		if not scene.city_created:scene.found_suggested_migration_city()
		if not scene.city_created:
			push_error("No player capital after migration")
			quit(2)
			return
	var residents:=TimedResidents.new()
	residents.frame_move_budget=scene.RESIDENT_FRAME_MOVES
	scene.resident_simulation=residents
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city:Dictionary=scene.game.cities[mine] if mine>=0 else {}
	var runtime:Dictionary=scene.ensure_city_runtime(city) if mine>=0 else {}
	if mine>=0:
		scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	if not fresh:
		for f in 4:
			scene._process(0.25);await process_frame
	var wall0:=Time.get_ticks_msec()
	var wall_mark:=wall0;var frame_usec:=0;var frames:=0;var minutes_mark:=float(scene.game.time)/60.0
	var next_report:=minutes_mark;var next_save:=minutes_mark+30.0
	residents.spent_usec=0
	report("start",residents,0,0,0,1.0)
	var s:=0
	var ages:Array=scene.game.ages.duplicate()
	while float(scene.game.time)<max_minutes*60.0:
		var t:=Time.get_ticks_usec()
		scene._process(step)
		frame_usec+=Time.get_ticks_usec()-t;frames+=1
		if not fresh and mine>=0 and s%8==0 and mine<scene.game.cities.size():
			if not runtime.has("plotSurvey"):follow_era_notice(scene,city,runtime)
			scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
		if s%48==0:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
		if s%40==0:await process_frame
		s+=1
		var now:=float(scene.game.time)/60.0
		if now>=next_report or ages!=scene.game.ages:
			report("run" if ages==scene.game.ages else "era",residents,frame_usec,frames,Time.get_ticks_msec()-wall_mark,now-minutes_mark)
			ages=scene.game.ages.duplicate()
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
