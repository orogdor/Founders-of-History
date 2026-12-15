extends SceneTree
const District=preload("res://scripts/district_context.gd")
const AIResearch=preload("res://scripts/ai_research.gd")
var ages:Array=[]
var seen:Dictionary={}
var raid_states:Dictionary={}
var raid_totals:Dictionary={}
var contact_states:Dictionary={}
func census(state:Dictionary)->Dictionary:
	var kinds:Dictionary={}
	for site:Dictionary in state.get("mythicWorld",{}).get("sites",[]):
		var kind:=str(site.kind)
		kinds[kind]=int(kinds.get(kind,0))+1
	return kinds
func observe_mythic(state:Dictionary)->void:
	var world:Dictionary=state.get("mythicWorld",{})
	for raid:Dictionary in world.get("raids",[]):
		var id:=str(raid.get("id",""))
		var phase:=str(raid.get("phase",""))
		if raid_states.get(id, "")==phase:continue
		if not raid_states.has(id):
			var category:="%s/%s" % [raid.get("kind"),"hõim" if int(raid.get("tribeTarget",-1))>=0 else "mängija" if int(raid.get("team",-1))==0 else "AI" if int(raid.get("team",-1))>0 else "muu"]
			raid_totals[category]=int(raid_totals.get(category,0))+1
		raid_states[id]=phase
		print("MYTHIC_TRIP ",state.time," ",JSON.stringify(raid))
	for site:Dictionary in world.get("sites",[]):
		if not site.kind in ["orc","goblin"]:continue
		var signature:=[site.get("settled",false),site.get("discovered",false),site.get("angerTeam",-1),site.get("pacifiedUntil",0),site.get("crafts",[]).duplicate()]
		if contact_states.get(site.id,[])==signature:continue
		contact_states[site.id]=signature
		print("MYTHIC_SITE ",state.time," ",JSON.stringify({"id":site.id,"kind":site.kind,"c":site.c,"r":site.r,"state":signature}))
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():push_error("Pass a writable output directory");quit(2);return
	var until:=5400.0 if args.size()<2 else maxf(120.,float(args[1]))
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
	if int(scene.game.seed)!=1598844 or scene.game.cities.size()!=2:
		push_error("New world diverged from the comparison fixture");quit(2);return
	for city:Dictionary in scene.game.cities:
		var hall:Dictionary=city.economy.buildings.filter(func(b):return b.type=="hall")[0]
		var water:Dictionary=scene.migration_freshwater(int(city.c),int(city.r))
		if water.is_empty():push_error("Test seed start did not reach natural freshwater: "+str(city.name));quit(5);return
		print("FRESH_START ",city.name," ",JSON.stringify([city.c,city.r,hall.x,hall.z,city.economy.realms[city.team].pop])," WATER ",JSON.stringify(water))
	print("MYTHIC_CENSUS ",JSON.stringify(census(scene.game)))
	observe_mythic(scene.game)
	var capital:Dictionary=scene.game.cities[scene.active_city_index]
	var runtime:Dictionary=scene.ensure_city_runtime(capital)
	for second in range(1,ceili(until)+1):
		scene._process(minf(1.,until-float(scene.game.time)))
		if second%5==0:observe_mythic(scene.game)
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
					if not seen.has(key) and (desc.begins_with("Construction:") or desc.begins_with("Finished:") or "attack" in desc or "raid" in desc or "settle" in desc or "new resident" in desc):
						seen[key]=true;print("EVENT ",city.name," ",event.time," ",desc)
		if second%60==0:
			await process_frame
			if second%300==0 or second==0:
				var towns:Array=[]
				for city:Dictionary in scene.game.cities:
					var building_list:Array=District.all_buildings(city)
					var ready:Array=building_list.filter(func(b):return b.ready and float(b.hp)>0. and not b.get("virtual",false))
					var realm:Dictionary=city.economy.realms[city.team]
					towns.append({"name":city.name,"team":city.team,"pop":realm.pop,"capacity":realm.get("housingCapacity",0),"food":float(realm.resources.get("bread",0))+float(realm.resources.get("grain",0))+float(realm.resources.get("fish",0))+float(realm.resources.get("meat",0)), "houses":ready.filter(func(b):return b.type=="house").size(),"crews":city.get("buildersAssigned",0),"well":ready.any(func(b):return b.type=="well"),"food_shortage":realm.get("foodShortage",false),"wall":city.get("perimeterIntegrity",{}).get("closed",false),"wall_plan":city.get("aiStoneDefenseStatusV166",{}).get("reason",""),"research":scene.game.research[city.team].get("active"),"age_wait":scene.game.research[city.team].get("ageWait")})
				print("SNAPSHOT ",scene.game.time," ",JSON.stringify(towns))
			if second%600==0:scene.save_partial(false,args[0].path_join("checkpoint-"+str(int(scene.game.time))+".json"))
		if float(scene.game.time)>=until:break
	observe_mythic(scene.game)
	var saved:bool=scene.save_partial(false,args[0].path_join("fresh-finish.json"))
	print("MYTHIC_TRIP_TOTALS ",JSON.stringify(raid_totals))
	print("CAMPAIGN_FINISH ",scene.game.time," ",saved)
	quit(0 if saved else 3)
