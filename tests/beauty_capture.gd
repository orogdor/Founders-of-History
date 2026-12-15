extends SceneTree
## Päris mängu detailvaate pildid välimuse võrdlemiseks (enne/pärast).
## 1) Mäng valmis ja salvesta:
##    godot --headless --path . -s tests/beauty_capture.gd -- make <seeme> <ajastu 0-2> <minutid> <salvestus.json>
## 2) Pildid salvestusest (päev/õhtu/öö, kaugelt ja lähedalt, ilma kasutajaliideseta):
##    godot --path . --resolution 1600x900 -s tests/beauty_capture.gd -- shoot <salvestus.json> <kaust> [vaated]
##    vaated: komadega, nt day_far,day_near,evening_near,night_near,rain_near (vaikimisi kõik)
## Keskkonnamuutuja FOH_RAIN=1 sunnib vihma (kui mängus on vihm).
const Research=preload("res://scripts/research_rules.gd")
const VIEWS:=["day_far","day_near","evening_near","night_near","rain_near","day_edge"]

func _initialize() -> void:call_deferred("run")

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	if a.size()<3:print("kasutus: make|shoot ...");quit(1);return
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	if a[0]=="make":await make(scene,a[1],int(a[2]),float(a[3]),a[4])
	else:await shoot(scene,a[1],a[2],a[3].split(",") if a.size()>3 else PackedStringArray(VIEWS))
	quit()

func wait_world(scene) -> void:
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>400000:print("PROBLEEM maailm ei valminud");break
		await process_frame

func make(scene,seed_text: String,era: int,minutes: float,path: String) -> void:
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text=seed_text
	menu.difficulty.select(1);menu.start_new()
	await wait_world(scene)
	menu.close_menu();scene.set_process(false);scene.paused=false
	var steps:=0
	while float(scene.game.time)<121.0 and steps<1200:
		scene._process(0.25);steps+=1
		if steps%40==0:await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	if mine<0:print("PROBLEEM mängijal pole linna");return
	var techs: Dictionary=Research.DATA.data.techs
	for team in scene.game.ages.size():
		scene.game.ages[team]=era
		var known: Array=scene.game.research[team].known
		for id in techs:
			if int(techs[id].age)<era and id not in known:known.append(id)
	var city: Dictionary=scene.game.cities[mine]
	var runtime: Dictionary=scene.ensure_city_runtime(city)
	for s in int(minutes*240.0):
		scene._process(0.25)
		if s%8==0:scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
		if s%40==0:await process_frame
	scene.active_city_index=mine
	print("SALVESTUS ",path," ",scene.save_partial(false,path))

func shoot(scene,path: String,out_dir: String,views: PackedStringArray) -> void:
	scene.load_partial(path)
	await wait_world(scene)
	for f in 20:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false);scene.paused=false
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city: Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	for f in 300:
		scene._process(1.0/30.0);await process_frame
		if not scene.detail_root.tree_pending and f>60:break
	for f in 90:
		scene._process(1.0/30.0);await process_frame
	scene.game_hud.visible=false
	# hoonete keskpunkt (linna süda), mitte esimene hoone (see võib olla metsa all)
	var centre:=Vector3.ZERO;var counted:=0
	for b: Dictionary in city.economy.buildings:
		if b.get("virtual",false) or not b.has("x"):continue
		centre+=Vector3(float(b.x),0,float(b.z));counted+=1
	centre/=maxf(1,counted)
	if OS.get_environment("FOH_SHOT_AT")!="":
		var at:=OS.get_environment("FOH_SHOT_AT").split(",");centre=Vector3(float(at[0]),0,float(at[1]))
	print("KESKPUNKT ",centre)
	for view in views:
		var parts:=view.split("_")
		scene.graphics_daylight="day" if parts[0]=="rain" else parts[0]
		if parts[0]=="rain":OS.set_environment("FOH_RAIN","1")
		else:
			OS.set_environment("FOH_RAIN","")
			# eelmise vaate sunnitud vihm ei tohi järgmisse pilti jääda
			if is_instance_valid(scene.precipitation):scene.precipitation.amount=0.0
		var far:=parts[1]=="far"
		scene.camera_target=centre+(Vector3(26,0,-18) if parts[1]=="edge" else Vector3.ZERO)
		scene.zoom=95.0 if far else 34.0
		for f in 45:
			scene._process(1.0/30.0);scene.update_camera();await process_frame
		await process_frame
		var img:=root.get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir,view]);print("PILT ",view)
