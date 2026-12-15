extends SceneTree
const District=preload("res://scripts/district_context.gd")
const AIResearch=preload("res://scripts/ai_research.gd")
var ages:Array=[]
var seen:Dictionary={}
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	menu.size_choice.select(0);menu.opponents.select(0)
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i);break
	menu.difficulty.select(1)
	for i in menu.tempo.item_count:
		if menu.tempo.get_item_metadata(i)=="normal":menu.tempo.select(i);break
	menu.start_new()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	menu.close_menu()
	scene.set_process(false);scene.paused=false
	while float(scene.game.time)<121.:scene._process(.25)
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	if not scene.city_created:
		push_error("No capital after migration");quit(2);return
	var expected:={0:[13,20,0.,0.],1:[118,18,-18.,-12.]}
	if int(scene.game.seed)!=1598844 or scene.game.cities.size()!=2:
		push_error("New world diverged from the comparison fixture");quit(2);return
	for city:Dictionary in scene.game.cities:
		var hall:Dictionary=city.economy.buildings.filter(func(b):return b.type=="hall")[0]
		var at:Array=expected[int(city.team)]
		if int(city.c)!=int(at[0]) or int(city.r)!=int(at[1]) or not is_equal_approx(float(hall.x),float(at[2])) or not is_equal_approx(float(hall.z),float(at[3])):
			push_error("Starting position changed: "+str(city.name)+" "+str([city.c,city.r,hall.x,hall.z]));quit(2);return
		print("FRESH_START ",city.name," ",JSON.stringify([city.c,city.r,hall.x,hall.z,city.economy.realms[city.team].pop]))
	var capital:Dictionary=scene.game.cities[scene.active_city_index]
	var runtime:Dictionary=scene.ensure_city_runtime(capital)
	for second in 12*60*60:
		scene._process(1.)
		if second%4==0 and scene.game.cities.has(capital):
			scene.tick_ai_build(capital,runtime)
			scene.tick_ai_field(capital,capital)
		if second%12==0:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
		if ages!=scene.game.ages:
			ages=scene.game.ages.duplicate()
			print("AGES ",scene.game.time," ",JSON.stringify(ages))
		if second%15==0:
			for city:Dictionary in scene.game.cities:
				var realm:Dictionary=city.economy.realms[city.team]
				for event:Dictionary in realm.get("log",[]):
					var desc:=str(event.get("text",""));var key:="%s:%s:%s"%[city.id,event.time,desc]
					if not seen.has(key) and (desc.begins_with("Construction:") or desc.begins_with("Finished:") or "attack" in desc or "raid" in desc or "settle" in desc):
						seen[key]=true;print("EVENT ",city.name," ",event.time," ",desc)
		if second%60==0:
			await process_frame
			if second%300==0 or second==0:
				var towns:Array=[]
				for city:Dictionary in scene.game.cities:
					var building_list:Array=District.all_buildings(city)
					var ready:Array=building_list.filter(func(b):return b.ready and float(b.hp)>0. and not b.get("virtual",false))
					var realm:Dictionary=city.economy.realms[city.team]
					towns.append({"name":city.name,"team":city.team,"pop":realm.pop,"houses":ready.filter(func(b):return b.type=="house").size(),"crews":city.get("buildersAssigned",0),"well":ready.any(func(b):return b.type=="well"),"food_shortage":realm.get("foodShortage",false),"wall":city.get("perimeterIntegrity",{}).get("closed",false),"wall_plan":city.get("aiStoneDefenseStatusV166",{}).get("reason",""),"research":scene.game.research[city.team].get("active"),"age_wait":scene.game.research[city.team].get("ageWait")})
				print("SNAPSHOT ",scene.game.time," ",JSON.stringify(towns))
			if second>0 and second%1800==0:scene.save_partial(false,args[0].path_join("campaign-"+str(second/60)+".json"))
		if int(scene.game.ages[0])>=3:
			var saved:bool=scene.save_partial(false,args[0].path_join("campaign-finish.json"))
			print("CAMPAIGN_FINISH ",scene.game.time," ",saved)
			quit(0 if saved else 3);return
	scene.save_partial(false,args[0].path_join("campaign-limited.json"))
	print("CAMPAIGN_LIMIT ",scene.game.time," ",JSON.stringify(ages))
	quit(4)
