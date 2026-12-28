extends "res://tests/natural_iron_playtest.gd"
## Run with --headless -s tests/realm_openings.gd -- 0 10 45
## Optional fourth argument is a player policy script. Opponents always use the game AI.
const Settlers=preload("res://scripts/ai_settlement.gd")
const Mil=preload("res://scripts/ai_military.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Needs=preload("res://scripts/city_needs.gd")
const MAPS=[[4242,2],[2831,1],[7351,0],[8467,2],[2399,0],[9323,1],[1181,2],[1811,1],[5441,0],[6733,2]]

func run():
	var args:=OS.get_cmdline_user_args()
	var start:=int(args[0]) if args.size()>0 else 0
	var count:=int(args[1]) if args.size()>1 else MAPS.size()
	var minutes:=int(args[2]) if args.size()>2 else 45
	var policy=load(args[3]) if args.size()>3 else null
	var failed:=false
	for i in range(start,mini(start+count,MAPS.size())):
		if not await opening(i,minutes,policy.new() if policy else null):failed=true
	quit(1 if failed else 0)

func opening(index:int,minutes:int,policy)->bool:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	var key:int=MAPS[index][0]
	seed(key)
	menu.open_menu()
	menu.seed.text=str(key)
	menu.size_choice.select(0)
	menu.opponents.select(1)
	menu.world_type.select(MAPS[index][1])
	menu.difficulty.select(1)
	menu.tempo.select(1)
	print("GENERATE ",key," ",menu.world_type.get_item_metadata(MAPS[index][1]))
	menu.start_new()
	await process_frame
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	menu.close_menu()
	scene.set_process(false)
	scene.paused=false
	scene.autosave_suspended=true
	var g:Dictionary=scene.game
	for i in 65:
		if float(g.time)>=121.:break
		scene._process(2.)
		if i%10==0:await process_frame
	if not scene.city_created:scene.found_suggested_migration_city()
	for i in 5:await process_frame
	var ok:bool=scene.city_created
	var step:=0
	var first:={}
	var terrain:=PackedByteArray()
	for cell in scene.grid:terrain.append(1 if cell.land else 0)
	while ok and float(g.time)<minutes*60. and g.get("winner")==null:
		if policy:policy.act(scene,step)
		var prev:float=g.time
		scene._process(10.)
		step+=1
		if prev==g.time:ok=false
		if step%3==0:await process_frame
		AIResearch.plan(g,0,scene.ai_has_coastal_county(0))
		for c:Dictionary in g.cities.duplicate():
			if int(c.team)!=0:continue
			var rt:Dictionary=scene.ensure_city_runtime(c)
			if not rt.has("plotSurvey"):follow_era_notice(scene,c,rt)
			scene.tick_ai_build(c,rt)
			scene.tick_ai_field(c,c)
			for d in c.get("districts",{}).values():scene.tick_ai_field(d,c)
			if step%3==1:
				Mil.tick(g,c)
				Settlers.recruit(g,c)
		scene.manage_ai_settlers(0)
		if step%6!=0 and ok:continue
		var results:=[]
		for t in g.ages.size():
			var towns:=0
			var pop:=0
			var villages:=0
			var food:=0.
			var trips:=0
			var combat:=0
			for c in g.cities:
				if int(c.team)!=t:continue
				towns+=1
				var re:Dictionary=c.economy.realms[t]
				pop+=int(re.pop)
				food+=Needs.food_total(re.resources)
				trips+=int(c.get("villageTrips",0))
				for d in c.get("districts",{}).values():
					if not Rural.village_kind(c,d).is_empty():villages+=1
			for u in g.units:
				if int(u.team)==t and Mil.combat(u):combat+=1
			if villages and not first.has(t):first[t]=g.time
			results.append([towns,pop,villages,trips,roundi(food),combat,first.get(t,0),g.research[t].known.size()])
		if step%90==0 or float(g.time)>=minutes*60. or not ok:
			print("GROWTH ",JSON.stringify([key,terrain.hex_encode().hash(),g.time,results,g.get("townNoticeBoardV1",{}).get("next",1)-1,ok]))
	print("COMPLETE ",key," ",g.time," ",ok)
	scene.queue_free()
	await process_frame
	await process_frame
	return ok
