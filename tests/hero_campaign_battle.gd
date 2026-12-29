extends SceneTree
## Fresh game through the real menu, hero ledger, field encounter, simulation
## and battle result. The test fast-forwards to the Iron Age and stages troop
## sizes for reproducibility; it never uses or saves a player's own game.
const Campaign=preload("res://scripts/hero_campaign.gd")
const Heroes=preload("res://scripts/roaming_heroes.gd")
const Progress=preload("res://scripts/hero_progression.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Orders=preload("res://scripts/battle_orders.gd")
const Research=preload("res://scripts/research_rules.gd")

var checked:=0
var failed:=0
var shots:=""
var scene: Node
var started:=0

func _initialize() -> void:run.call_deferred()

func check(ok: bool, what: String) -> void:
	checked+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",what)

func finish() -> void:
	print("HERO_CAMPAIGN_BATTLE checked=",checked," failures=",failed," real_s=",float(Time.get_ticks_msec()-started)*.001)
	quit(0 if failed==0 else 1)

func photo(file: String) -> void:
	if shots.is_empty():return
	for i: int in 6:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	check(im.save_png(shots.path_join(file+".png"))==OK,"wrote "+file)

func land_for_test(city: Dictionary) -> Dictionary:
	for rad in range(2,7):
		for dy in range(-rad,rad+1):
			for dx in range(-rad,rad+1):
				if maxi(absi(dx),absi(dy))!=rad:continue
				var c:=int(city.c)+dx;var r:=int(city.r)+dy
				if c<1 or c>=Grid.COLS-1 or r<1 or r>=Grid.ROWS-1:continue
				var tile: Dictionary=scene.grid[r*Grid.COLS+c]
				if not scene.army_can_traverse({"c":c,"r":r}):continue
				if tile.get("hill",false) or tile.get("river",false):continue
				if scene.game.cities.any(func(other):return int(other.c)==c and int(other.r)==r):continue
				return {"c":c,"r":r}
	return {}

func close_on_hero(b: Dictionary, zoom_value: float, toward_enemy: bool) -> void:
	for squad: Dictionary in b.squads:
		if not squad.has("heroId"):continue
		var point:=Vector3(float(squad.x),0,float(squad.z))
		var ground: float=scene.battle_view.ground(point.x,point.z)
		var heading:=float(squad.heading)
		if not squad.get("men",[]).is_empty():heading=float(squad.men[0].get("heading",heading))
		# Camera on the hero's front quarter. Still the actual world mesh,
		# existing battle HUD, time, unit models and tactical simulation.
		var dir:=Vector3(sin(heading),0,cos(heading)).normalized()
		var lateral:=Vector3(-dir.z,0,dir.x)
		var target:=point+Vector3.UP*(ground+.92)
		if toward_enemy:target+=dir*1.6
		scene.camera.size=zoom_value
		scene.camera.position=target+dir*6.0+lateral*5.0+Vector3.UP*2.7
		scene.camera.look_at(target,Vector3.UP)
		return

func enemy_unit(round_number: int) -> Dictionary:
	return {"kind":"axeman","team":1,"armyId":46,"hp":42.+6.*round_number,"maxHp":42.+6.*round_number,"menCount":6,"grade":"standard","combatMode":"auto","morale":82}

func battle_round(round_number: int,hero: Dictionary,tile: Dictionary) -> void:
	var game: Dictionary=scene.game
	var host_army:=Campaign.army_for(game,45)
	host_army.c=tile.c;host_army.r=tile.r
	game.armies=[host_army,{"id":46,"team":1,"c":tile.c,"r":tile.r,"path":[],"progress":0.}]
	game.units=[{"kind":"infantry","team":0,"armyId":45,"hp":132.,"maxHp":132.,"menCount":12,"grade":"standard","combatMode":"auto","morale":100},enemy_unit(round_number)]
	Campaign.follow(game,hero)
	scene.tick_field_battle(.05)
	var b: Variant=game.get("battle")
	check(b is Dictionary and b.has("heroBattleSerialV1"),"native encounter enrolled the hero")
	if not b is Dictionary or not b.has("heroBattleSerialV1"):return
	var hero_squad: Dictionary={}
	for u: Dictionary in b.squads:
		if u.has("heroId"):hero_squad=u;break
	check(not hero_squad.is_empty() and hero_squad.men.size()==1 and Orders.available(hero_squad),"one named selectable hero in a real squad")
	if hero_squad.is_empty():return
	check(game.units.size()==2 and game.units.all(func(u):return not u.has("heroId")),"hero never duplicated into campaign units")
	check(hero_squad.get("kitPattern")==Campaign.look(game,hero).kit and int(hero_squad.heroLevel)==int(Progress.stats(hero).level),"battle uses the actual hero kit and level")
	if not shots.is_empty() and round_number==0:
		scene.battle_view.selected_source=hero_squad.source
		scene.battle_view.group_filter=""
		scene.battle_view.refresh_ui()
		scene.battle_view.sync_models()
		var actor: Node3D
		for model: Node3D in scene.battle_view.models.values():
			if model.find_child("HeroNameplate",false,false)!=null:actor=model;break
		check(actor!=null and actor.find_child("HelmetFront",true,false)!=null and actor.find_child("ArmourForge",true,false)!=null,"real battle mesh wears the hero outfit")
		close_on_hero(b,11.5,false)
		await photo("02-Kangelane-enne-kokkuporget")
	var enemy_squad: Dictionary={}
	for su: Dictionary in b.squads:
		if int(su.team)==1:enemy_squad=su;break
	# Let the formations close using the actual navigation and tactics.
	# During the test only, march from closer positions (still ample deployment)
	# so the full encounter can be seen inside one short reproducible test.
	for u: Dictionary in b.squads:
		for man: Dictionary in u.men:man.x=lerpf(float(man.x),0.,.77)
		u.x=lerpf(float(u.x),0.,.77)
		u.anchor={"x":u.x,"z":u.z}
		u.deployment={"x":u.x,"z":u.z}
	var contact_shot:=false
	var strike_shot:=false
	var iterations:=0
	while b.get("result")==null and iterations<1850:
		scene.tick_field_battle(.2)
		iterations+=1
		if iterations%6==0:
			await process_frame
			if not shots.is_empty() and round_number==0 and not contact_shot and float(hero_squad.get("hp",0.))>0.:
				var active_distance:=INF
				for e: Dictionary in enemy_squad.get("men",[]):
					if float(e.hp)>0.:
						active_distance=minf(active_distance,Vector2(float(e.x)-float(hero_squad.x),float(e.z)-float(hero_squad.z)).length())
				if active_distance<4.8 and b.get("result")==null:
					close_on_hero(b,13.2,true)
					scene.battle_view.sync_models()
					await photo("03-Kangelane-paris-lahingus")
					contact_shot=true
			if not shots.is_empty() and round_number==0 and contact_shot and not strike_shot and b.get("result")==null and float(hero_squad.get("hp",0.))>0.:
				var individual: Dictionary=hero_squad.men[0]
				if float(individual.get("damageDealt",0.))>0. and float(b.elapsed)-float(individual.get("attackTime",-99.))<1.6:
					close_on_hero(b,11.8,true)
					scene.battle_view.sync_models()
					await photo("03b-Kangelane-voitleb")
					strike_shot=true
		if not is_instance_valid(scene.battle_view):break
	check(b.get("result")=="victory" and b.get("applied",false),"battle resolved through normal simulation, winning side")
	print("HERO_TEST_ROUND ",round_number+1," game_seconds=",b.elapsed," result=",b.result," hero_hp=",hero_squad.hp," xp=",hero.get("xp")," contact=",contact_shot)
	if not shots.is_empty() and round_number==0:
		check(contact_shot,"made a screenshot during live contact")
	var xp:=int(Progress.stats(hero).xp)
	check(Campaign.settle_battle(game,b).is_empty() and int(Progress.stats(hero).xp)==xp,"repeated settlement cannot pay another reward")
	if is_instance_valid(scene.battle_view):scene.close_battle_view()
	await process_frame

func run() -> void:
	started=Time.get_ticks_msec()
	root.gui_embed_subwindows=true
	root.size=Vector2i(1370,860)
	TranslationServer.set_locale("et")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		shots=args[0];DirAccess.make_dir_recursive_absolute(shots)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	for i: int in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i)
	menu.difficulty.select(1)
	menu.start_new()
	var deadline:=Time.get_ticks_msec()+330000
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()>deadline:check(false,"native map generated");finish();return
		await process_frame
	menu.close_menu()
	scene.set_process(false);scene.paused=false
	var iter:=0
	while float(scene.game.time)<122. and iter<1200:
		scene._process(.25);iter+=1
		if iter%40==0:await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	var own:=-1
	for i: int in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:own=i;break
	check(own>=0,"native new game founded a town")
	if own<0:finish();return
	scene.active_city_index=own
	scene.city_created=true
	var state: Dictionary=scene.game
	var city: Dictionary=state.cities[own]
	state.ages[0]=Research.MAX_AGE
	state.ages[1]=Research.MAX_AGE
	state.peaceUntilV276=0.
	Diplomacy.set_relation(state,0,1,"war")
	var from_city:={"id":45,"team":0,"c":city.c,"r":city.r,"path":[],"progress":0.}
	state.armies=[from_city]
	state.units=[{"kind":"infantry","team":0,"armyId":45,"hp":132.,"maxHp":132.,"menCount":12}]
	if not state.has("roamingHeroesV1"):state.roamingHeroesV1={"heroes":[],"origins":[]}
	Heroes.spawn(state,state.roamingHeroesV1)
	var hero: Dictionary={}
	for h: Dictionary in Campaign.roster(state):
		if int(h.home)==int(city.id):hero=h;break
	check(not hero.is_empty(),"Bronze-and-later system spawns actual named hero")
	if hero.is_empty():finish();return
	scene.refresh_army_options()
	scene.army_select.select(0)
	scene.open_hero_ledger()
	for i: int in 4:await process_frame
	var ledger: Window=scene.hero_ledger
	var swatch:=ledger.find_child("HeroStyle_"+str(hero.id),true,false) as OptionButton
	if swatch!=null:
		for i: int in swatch.item_count:
			if swatch.get_item_metadata(i)=="raven":
				swatch.select(i);swatch.item_selected.emit(i);break
		await process_frame
		check(hero.get("style")=="raven","actual ledger selects the decorated Iron hero pattern")
	var button:=ledger.find_child("JoinHero_"+str(hero.id),true,false) as Button
	check(button!=null and not button.disabled,"real ledger lets an acquainted hero accept nearby selected army")
	if button!=null:button.pressed.emit()
	check(int(hero.get("party",-1))==45,"selected hero accompanied the actual player army")
	await photo("01-Kangelane-ja-varustus")
	ledger.canceled.emit();await process_frame
	var tile:=land_for_test(city)
	check(not tile.is_empty(),"suitable real terrain away from town")
	if failed>0:finish();return
	for round_number: int in 2:
		await battle_round(round_number,hero,tile)
		if failed>0:break
	var d:=Progress.stats(hero)
	check(int(d.level)>=2 and int(d.xp)>=100,"same hero earned level two from two real victories")
	check(d.gear.values().any(func(grade):return int(grade)>1),"winning improved an actual equipment grade")
	var copy: Dictionary=JSON.parse_string(JSON.stringify(state))
	var restored:=Campaign.hero_for(copy,int(hero.id))
	check(not restored.is_empty() and Progress.stats(restored)==d,"hero level and gear survived real campaign JSON roundtrip")
	var upgrade_case:=copy.duplicate(true)
	# The battles exercise the current last age. This fixture explicitly
	# measures Bronze to Iron and must not silently request modern weapons.
	upgrade_case.ages[0]=2
	var old_city: Dictionary=upgrade_case.cities[own]
	var old_hero:=Campaign.hero_for(upgrade_case,int(hero.id))
	old_hero.age=1;old_hero.c=old_city.c;old_hero.r=old_city.r
	old_hero.erase("authoredKit")
	old_hero.classV1="spear"  # the Bronze spearman to Iron infantry path this case measures
	old_city.economy.realms[0].resources.iron=50.
	Campaign.ensure(upgrade_case,old_hero)
	var before_refit:=Progress.stats(old_hero)
	check(Campaign.refit_for_age(upgrade_case,old_hero,old_city),"experienced Bronze hero pays to equip the Iron Age cut")
	var after_refit:=Progress.stats(old_hero)
	check(old_hero.age==2 and old_hero.kind=="infantry" and after_refit.level==before_refit.level and before_refit.gear==after_refit.gear and old_city.economy.realms[0].resources.iron==47.,"paid refit preserves rank and gear grades, never charges twice")
	check(not Campaign.refit_for_age(upgrade_case,old_hero,old_city) and old_city.economy.realms[0].resources.iron==47.,"same age cannot refit or charge twice")
	upgrade_case.ages[0]=Research.MAX_AGE
	var stock:Dictionary=old_city.economy.realms[0].resources
	stock.weapons=10.
	check(Campaign.refit_for_age(upgrade_case,old_hero,old_city) and old_hero.age==Research.MAX_AGE,"the last age can refit the same veteran")
	check(stock.weapons==7. and stock.iron==47. and not Campaign.refit_for_age(upgrade_case,old_hero,old_city),"the last age charges weapons only once")
	hero.c=city.c;hero.r=city.r
	scene.open_hero_ledger()
	await photo("04-Kangelane-parast-lahinguid")
	finish()
