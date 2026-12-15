extends SceneTree
# Long simulation regression. The previous seed-4242 Iron Age save contained
# 22 completed houses in total, with five in each of the first two capitals.
const District=preload("res://scripts/district_context.gd")
const Security=preload("res://scripts/wall_security.gd")
const Research=preload("res://scripts/research_rules.gd")
const AIResearch=preload("res://scripts/ai_research.gd")
const BASELINE_TOTAL=22
const BASELINE_CAPITAL=5

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i);break
	menu.difficulty.select(1)
	menu.start_new()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	menu.close_menu()
	scene.set_process(false)
	scene.paused=false
	while float(scene.game.time)<121.:scene._process(.25)
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	if not scene.city_created:
		push_error("Player capital missing after initial migration")
		quit(1)
		return
	var started:int=scene.game.cities.size()
	var capital:Dictionary=scene.game.cities[scene.active_city_index]
	var runtime:Dictionary=scene.ensure_city_runtime(capital)
	var goals:=Research.DATA.data.techs.keys().filter(func(tech):return Research.DATA.data.techs[tech].age<=2)
	for second in 300*60:
		scene._process(1.)
		if second%4==0:
			scene.tick_ai_build(capital,runtime)
			scene.tick_ai_field(capital,capital)
		if second%12==0:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
		if second%60!=0:continue
		await process_frame
		if second%1800==0:print("CAMPAIGN_MINUTE ",second/60," cities ",scene.game.cities.size())
		if not scene.game.research.all(func(country):return goals.all(func(tech):return tech in country.known)):continue
		var total:=0
		var capitals:Dictionary={}
		var protected_capitals:Dictionary={}
		var rival_core_tax:=0.
		for city:Dictionary in scene.game.cities:
			var homes:=District.all_buildings(city).filter(func(b):return b.type=="house" and b.ready and float(b.hp)>0).size()
			total+=homes
			var team:=int(city.team)
			if not capitals.has(team):
				capitals[team]=homes
				var terrain:Dictionary={}
				var zones:=Security.protected_zones(city,{},func(x,z):return scene.ai_defense_terrain(city,x,z,terrain).kind)
				var protected:=0
				for b:Dictionary in District.physical_buildings(city,city):
					if b.type=="house" and b.ready and float(b.hp)>0 and Security.contains(zones,Vector2(b.x,b.z)):protected+=1
				protected_capitals[team]=protected
				if int(city.team)==1:rival_core_tax=float(city.get("wallProtection",{}).get("totalTax",0))
				print("PROTECTED_HOMES ",city.name," ",protected," total protection tax ",city.get("wallProtection",{}).get("totalTax",0))
			print("COMPLETED_HOMES ",city.name," ",homes," population ",city.economy.realms[int(city.team)].pop)
		var enough:bool=total>=5*BASELINE_TOTAL and capitals.get(0,0)>=5*BASELINE_CAPITAL and capitals.get(1,0)>=5*BASELINE_CAPITAL
		var expanded:bool=scene.game.cities.size()>started
		var walled:bool=capitals.get(1,0)>=50 and 3*int(protected_capitals.get(1,0))>=2*int(capitals.get(1,0)) and rival_core_tax>0.
		if not walled:push_error("Metsola needs at least 50 homes and two thirds inside finished walls")
		if not enough or not expanded:push_error("Housing density or AI founding target missed")
		print("RESIDENTIAL_CAMPAIGN homes=",total," elapsed=",scene.game.time," expanded=",expanded)
		var args:=OS.get_cmdline_user_args()
		if args.size()==1:scene.save_partial(false,args[0])
		quit(0 if enough and expanded and walled else 1)
		return
	push_error("Campaign did not finish Iron Age research")
	quit(1)
