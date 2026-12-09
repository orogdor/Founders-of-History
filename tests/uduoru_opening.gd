extends SceneTree
## Open through the title menu, drive the actual scenario/labor/building hooks.
## godot --headless --path . -s tests/uduoru_opening.gd -- trade|watch [capture-directory]
const Rules=preload("res://scripts/uduoru_opening.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Needs=preload("res://scripts/city_needs.gd")
var host:Node
var failures:=0
var out:=""
var plan:="trade"

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,description:String)->void:
	if ok:return
	failures+=1
	printerr("UDUORU_OPENING_FAIL ",description)

func shot(name:String,settle:=false)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=false
	if settle:
		for i in 46:
			host.DetailView.poll_nature_assets()
			host.DetailGroundMaterial.poll()
			host.mythic_world._process(.05)
			await process_frame
	host.game_hud.opening_guide._process(.4)
	Rules.show_scene(host)
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var actual:=root.get_texture().get_image()
	check(actual!=null and actual.save_png(out.path_join(name+".png"))==OK,"failed to capture "+name)
	print("UDUORU_SHOT ",name)
	RenderingServer.render_loop_enabled=false

func step_city(city:Dictionary,runtime:Dictionary)->void:
	var s:Dictionary=host.game.uduoru
	host.elapsed+=1.
	host.game.time=host.elapsed
	Rules.update(host.game,1.)
	Labor.allocate(host.game,city)
	var nav:LocalNavigation=runtime.nav
	nav.trail_time=host.elapsed
	Builder.tick(host.game,city,nav,1.,runtime.builder_navs)
	var economy_time:=float(city.economy.time)
	runtime.production.tick(host.game,city,nav,1.,host.grid,1.)
	if float(city.economy.time)==economy_time:city.economy.time=host.elapsed

func snapshot(s:Dictionary,city:Dictionary)->Dictionary:
	return {"time":s.time,"deliveries":s.arrived,"losses":s.lost,"deterred":s.intercepted,"storeRaids":s.stockRaids,"repelled":s.stockSaved,"importWood":s.wood,
		"importFood":s.food,"pantry":Needs.food_total(city.economy.realms[0].resources),"watchPost":Rules.tower_active(city),
		"tower":Rules.tower_for(city),"escort":s.reserved,"event":s.event}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():plan=args[0]
	if args.size()>1 and args[1]!="--reload":
		out=args[1]
		DirAccess.make_dir_recursive_absolute(out)
	host=load("res://main.tscn").instantiate()
	root.add_child(host);current_scene=host
	host.set_process(false)
	if not out.is_empty():RenderingServer.render_loop_enabled=false
	await process_frame
	var menu:Control=host.game_hud.game_menu
	check(menu.uduoru_tile.visible,"title has no scenario button")
	menu.uduoru_tile.pressed.emit()
	while host.generation_thread!=null:await process_frame
	check(host.game.has("uduoru"),"real menu did not create an Uduoru opening")
	if failures>0:quit(1);return
	host.autosave_suspended=true
	host.detail_loading_overlay.hide()
	host.graphics_daylight="day"
	host.graphics_shadows=true;host.update_daylight()
	var s:Dictionary=host.game.uduoru
	var city:=Rules.city_for(host.game)
	var runtime:Dictionary=host.ensure_city_runtime(city)
	check(not s.village.is_empty(),"no real nearby tribe on a water bank")
	check(s.route.size()>33 and float(s.narrow)>0.,"route does not lead through a surveyed pinch point")
	check(host.simulation_paused and s.plan=="","choice not ready before gameplay")
	var time_before:=float(host.game.time)
	host._process(.05)
	check(is_equal_approx(time_before,float(host.game.time)),"paused opening changed game time")
	print("UDUORU_LAYOUT ",JSON.stringify({"hall":city.economy.buildings[0],"route":[s.route[0],s.route.back(),s.route.size()],"pass":s["pass"],"tower":s.towerPlot,"village":s.village,"narrow":s.narrow,"buildings":city.economy.buildings.map(func(b):return [b.type,b.x,b.z])}))
	if not out.is_empty() and plan=="trade":await shot("opening-decision",true)
	var guide:Control=host.game_hud.opening_guide
	guide.show_uduoru()
	var btn:Button=guide.primary if plan!="watch" else guide.secondary
	btn.pressed.emit()
	check(str(s.plan)==("trade" if plan=="risky" else plan),"opening choice button did not set plan")
	if failures>0:quit(1);return
	if plan=="risky":guide.toggle_uduoru_escort()
	var paid_wood:=float(city.economy.realms[0].resources.wood)
	check(is_equal_approx(paid_wood,44. if plan=="watch" else 62.),"reserve charged incorrectly")
	var midday:Dictionary={}
	for i in range(1,1501):
		step_city(city,runtime)
		if i in [51,300,1500]:
			print("UDUORU_PROGRESS ",plan," ",JSON.stringify(snapshot(s,city)))
		if i==54 and plan=="trade":
			check(float(s.reserved)==2.,"two workers were not reserved during escorted trip")
			if not out.is_empty():
				var p:=Rules.point(s.route[s.route.size()/2])
				host.camera_target=Vector3(p.x,0.,p.y);host.zoom=58.;host.update_camera()
				await shot("escorted-caravan",true)
		if i==300:
			midday=snapshot(s,city)
			if not out.is_empty() and plan=="watch":
				host.detail_root.sync_buildings(city,0)
				var p:=Rules.point(s.towerPlot)
				host.camera_target=Vector3(p.x,0.,p.y);host.zoom=44.;host.update_camera()
				await shot("staffed-watchtower",true)
				var eye:=p+Vector2(18.,-22.)
				var foot:float=host.detail_rendered_height(p.x,p.y)
				var eye_ground:float=host.detail_rendered_height(eye.x,eye.y)
				host.camera.position=Vector3(eye.x,maxf(foot+8.,eye_ground+5.),eye.y)
				host.camera.look_at(Vector3(p.x,foot+3.1,p.y))
				await shot("watch-from-the-river-side")
		if i%150==0:await process_frame
	check(int(midday.deliveries)>0,"no deliveries by five minutes")
	if plan=="watch":
		check(midday.watchPost,"tower not ready and staffed by five minutes")
		check(int(s.arrived)>=7 and int(s.lost)==0 and int(s.stockRaids)==0 and int(s.stockSaved)==4,"watchtower path does not sustain safe deliveries")
	elif plan=="trade":
		check(int(s.arrived)>=9 and int(s.lost)==0 and int(s.stockRaids)==4,"escorted trade did not secure supplies")
	else:
		check(int(s.lost)>=3 and int(s.arrived)>=5,"unguarded route did not demonstrate tradeoff")
	check(s.complete and float(s.reserved)==0. and s.trip.is_empty(),"opening does not finish at 25 minutes")
	# The scenario payload must be JSON-safe; this is the form the normal save writes.
	var resumed:Variant=JSON.parse_string(JSON.stringify(s))
	check(resumed is Dictionary and resumed.plan==s.plan and resumed.route.size()==s.route.size() and resumed.arrived==s.arrived,"scenario not preserved in JSON")
	if not out.is_empty() and plan=="trade" and not s.village.is_empty():
		guide.focus_uduoru_village()
		var village:Dictionary={}
		for site:Dictionary in host.game.mythicWorld.sites:
			if int(site.id)==int(s.village.id):village=site;break
		if host.detail_mode and not village.is_empty():
			host.camera_target=Vector3(village.x,0.,village.z);host.zoom=65.;host.map_change_time=0.;host.update_camera()
			await shot("goblin-river-village",true)
	if "--reload" in args:
		var file:="user://uduoru-opening-regression.json"
		check(host.save_partial(false,file),"native campaign save failed")
		host.load_partial(file)
		while host.generation_thread!=null or not host.pending_load.is_empty():
			await process_frame
		var loaded:Dictionary=host.game.get("uduoru",{})
		check(loaded.get("plan","")==s.plan and loaded.get("time",-1)==s.time and loaded.get("arrived",-1)==s.arrived and not Rules.city_for(host.game).is_empty(),"campaign reload did not restore run")
		print("UDUORU_RELOADED ",loaded.get("plan","")," at ",loaded.get("time",-1))
	print("UDUORU_OPENING ",plan," failures=",failures)
	quit(0 if failures==0 else 1)
