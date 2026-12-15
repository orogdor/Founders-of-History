extends "res://tests/era_playtest.gd"
## Loomulik läbimäng kiviajast raua ajani (ilma ajastu-hüppeta).
## Mängija linn ja uurimused käivad sama automaatikaga nagu AI-l.
## godot --path . -s tests/natural_iron_playtest.gd -- <seeme> <maailm> <max minutid> [piltide kaust]

func run():
	var a:=OS.get_cmdline_user_args()
	var seed_text:=a[0] if a.size()>0 else "4242";var world:=a[1] if a.size()>1 else "inland"
	var max_minutes:=float(a[2]) if a.size()>2 else 600.0
	out_dir=a[3] if a.size()>3 else "";tag="nat_%s" % seed_text
	var wall0:=Time.get_ticks_msec()
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var save_path:="user://natural_playtest_%s.json" % seed_text
	var resume:=a.size()>4 and a[4]=="load"
	var menu=scene.game_hud.game_menu
	var started:=Time.get_ticks_msec()
	if resume:
		scene.load_partial(save_path)
	else:
		menu.open_menu();menu.seed.text=seed_text
		for i in menu.world_type.item_count:
			if menu.world_type.get_item_metadata(i)==world:menu.world_type.select(i)
		menu.difficulty.select(1);menu.start_new()
	await process_frame
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>600000:note("maailma loomine üle 10 minuti");break
		await process_frame
	print("MAAILM_VALMIS sek ",(Time.get_ticks_msec()-started)/1000.0," jätk ",resume," T ",float(scene.game.time)/60.0)
	menu.close_menu();scene.set_process(false);scene.paused=false
	var steps:=0
	while float(scene.game.time)<121.0 and steps<1200:
		scene._process(0.25);steps+=1
		if steps%40==0:await process_frame
	var mine:=-1
	if not scene.city_created:
		print("RÄNNE LÕPPES, mängija valib soovitatud asukoha: ",scene.migration_suggestions().size()," soovitust")
		scene.found_suggested_migration_city()
		for f in 30:
			scene._process(0.25);await process_frame
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	if mine<0:note("mängijal pole rände lõpus linna");finish();return
	var city: Dictionary=scene.game.cities[mine]
	var runtime: Dictionary=scene.ensure_city_runtime(city)
	print("ALGUS ",tag," linnu ",scene.game.cities.size()," ajastud ",scene.game.ages)
	var last_ready:={};var stalled:={}
	var last_age:=int(scene.game.ages[0]);var last_known:int=scene.game.research[0].known.size() if resume else 0
	var s:=0;var wall_sim:=Time.get_ticks_msec()
	var idle_research:=0.0
	var milestones:={}
	while float(scene.game.time)<max_minutes*60.0:
		scene._process(0.25)
		if s%8==0 and scene.game.cities.size()>mine:
			if not runtime.has("plotSurvey"):follow_era_notice(scene,city,runtime)
			scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
		if s%48==0:
			AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
			# The player follows the household-needs hint once cloth can be made.
			if int(scene.game.ages[0])>=1 and not city.get("homeCraftOrders",false):
				city.homeCraftOrders=true;print("MÄNGIJA TEGEVUS: kodune käsitöö sisse T",float(scene.game.time)/60.0)
		var r: Dictionary=scene.game.research[0]
		if r.get("active")==null:idle_research+=0.25
		if s%40==0:await process_frame
		if s%240==239:check_minute(scene,mine,s,last_ready,stalled)
		var known: Array=r.known
		if known.size()!=last_known:
			for k in range(last_known,known.size()):
				print("UURITUD T%.1fmin %s (ajastu %d)" % [float(scene.game.time)/60.0,known[k],int(scene.game.ages[0])])
			last_known=known.size()
		var age:=int(scene.game.ages[0])
		if age!=last_age:
			print("AJASTU %d -> %d mänguaeg %.1f min, päris %.0f s" % [last_age,age,float(scene.game.time)/60.0,(Time.get_ticks_msec()-wall_sim)/1000.0])
			milestones[age]=float(scene.game.time)/60.0
			last_age=age
			summary(scene,mine)
			if out_dir!="":await detail_city(scene,mine,age)
			if age>=2:
				print("SALVESTUS ",scene.save_partial(false,save_path)," T ",float(scene.game.time)/60.0)
				break
		if s%2400==2399:
			print("SALVESTUS ",scene.save_partial(false,save_path)," T ",float(scene.game.time)/60.0)
		if s%1200==0:
			var sci:=Research.science_rate(scene.game,0)
			var act=r.get("active")
			print("OLEK mem %dMB T%.0fmin ajastu %d teadus %.3f/s aktiivne %s teada %d jõudeaeg %.0fs päris %.0fs" % [OS.get_static_memory_usage()/1048576,float(scene.game.time)/60.0,age,sci,str(act.get("id","")) if act is Dictionary else str(act),known.size(),idle_research,(Time.get_ticks_msec()-wall_sim)/1000.0])
		s+=1
	print("VERSTAPOSTID ",milestones," lõpp T ",float(scene.game.time)/60.0," min")
	if int(scene.game.ages[0])<2:note("raua aega ei jõutud %.0f mänguminutiga (ajastu %d)" % [max_minutes,int(scene.game.ages[0])])
	summary(scene,mine)
	check_locks(scene)
	if out_dir!="" and int(scene.game.ages[0])<2:await detail_city(scene,mine,int(scene.game.ages[0]))
	print("PÄRIS AEG KOKKU s ",(Time.get_ticks_msec()-wall0)/1000.0)
	finish()

func summary(scene,mine:int)->void:
	var needs_mod=preload("res://scripts/city_needs.gd")
	for town: Dictionary in scene.game.cities:
		var done:=0;var kinds:={}
		for b: Dictionary in town.economy.buildings:
			if b.get("ready",false) and not b.get("virtual",false):done+=1;kinds[b.type]=int(kinds.get(b.type,0))+1
		var realm_end: Dictionary=town.economy.realms[int(town.team)]
		var age:=int(scene.game.ages[town.team])
		var needs=needs_mod.calculate(town,age)
		print("  LINN %s tiim %d ajastu %d hooneid %d rahvas %.1f õnn %.1f toite %d riie %d luksus %d" % [town.get("name","?"),int(town.team),age,done,float(realm_end.get("pop",0)),needs.happiness,needs.foods.size(),needs.fabrics.size(),needs.luxuries.size()])
		if int(town.team)==0:
			print("    hooned ",kinds)
			var res:={}
			for k in realm_end.resources:res[k]=snappedf(float(realm_end.resources[k]),1)
			print("    varud ",res)

var player_built:={}
func player_build(scene,city:Dictionary,runtime:Dictionary,type:String)->void:
	if player_built.has(type):return
	for ctx in preload("res://scripts/district_context.gd").contexts(city):
		for b in ctx.economy.buildings:
			if b.type==type:player_built[type]=true;print("MÄNGIJA HOONE olemas ",type," valmis ",b.get("ready",false));return
	var ordered:Array=scene.ai_urban_contexts(city)
	ordered.sort_custom(func(a,b):return pow(float(a.c-city.c),2)+pow(float(a.r-city.r),2)<pow(float(b.c-city.c),2)+pow(float(b.r-city.r),2))
	var sites:=[]
	for c in ordered:sites.append({"tile":Vector2i(int(c.c),int(c.r)),"zone":-1})
	print("MÄNGIJA TEGEVUS: paigutan ",type," T",float(scene.game.time)/60.0)
	runtime.plotSurvey={"sites":sites,"index":0,"type":type,"offer":false,"starter_core":false}

# The player reads the era notice and builds the workshop it names.
func follow_era_notice(scene,city:Dictionary,runtime:Dictionary)->void:
	var wait:Variant=scene.game.research[0].get("ageWait")
	if not wait is Dictionary:return
	var economy:Dictionary=preload("res://data/economy.json").data
	for good:String in wait.get("missing",{}):
		for kind:String in economy.buildings:
			if str(economy.buildings[kind].get("out",""))==good and economy.buildings[kind].get("requires",[]).all(func(r):return r=="hall" or city.economy.buildings.any(func(b):return b.type==r)):
				player_build(scene,city,runtime,kind);return
