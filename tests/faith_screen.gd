extends SceneTree
# godot --headless --path . -s tests/faith_screen.gd
# Real campaign scene, HUD and city construction path. No external saves.
const Faith = preload("res://scripts/faith_rules.gd")
const Places = preload("res://scripts/faith_places.gd")
const Town = preload("res://scripts/world_city_layout.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Builders = preload("res://scripts/builder_sim.gd")
const Labor = preload("res://scripts/labor_allocation.gd")
var checks:=0
var failures:=0
var scene

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func settle() -> void:
	for i in 3: await process_frame

func run() -> void:
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	scene.autosave_suspended=true
	await settle()
	var hud=scene.game_hud
	var menu=hud.game_menu
	menu.open_menu()
	menu.seed.text="3141"
	menu.size_choice.select(0)
	menu.start_new()
	var deadline:=Time.get_ticks_msec()+200000
	while (scene.generation_thread!=null or not scene.pending_load.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame
	menu.close_menu()
	scene.set_process(false)
	scene.paused=false
	for i in 1600:
		if scene.city_created:break
		scene._process(.25)
		if i%40==0:await process_frame
	if not scene.city_created:
		push_error("No starting city.")
		quit(1)
		return
	var city: Dictionary=scene.game.cities[scene.active_city_index]
	var screen=hud.faith_screen
	Faith.tick(city,0,3000.)
	screen.refresh_badge()
	var elements: Dictionary=hud.elements
	# The headless backend always uses a dummy 64 x 64 viewport. Exercise a real handset size.
	hud.layout_narrow_header(Vector2(390,844))
	check(not elements.science_button.get_global_rect().intersects(elements.faith_button.get_global_rect()),"Distinct faith & science")
	elements.faith_button.pressed.emit()
	await settle()
	check(screen.visible and screen.tabs.get_child_count()==4,"Four selectable roots")
	for id in Faith.ROOTS:
		screen.tabs.get_node("FaithRoot_"+id).pressed.emit()
		check(screen.selected==id and screen.boxes.size()==25,"Each tree has 25 nodes: "+id)
	check(Faith.state(city).path.is_empty(),"Preview has no side effects")
	screen.tabs.get_node("FaithRoot_ancestors").pressed.emit()
	screen.body.get_node("FaithChoose").pressed.emit()
	check(screen.confirming and Faith.state(city).path.is_empty(),"Confirmation step")
	screen.cancel()
	check(not screen.confirming and Faith.state(city).path.is_empty(),"Cancel has no side effects")
	screen.body.get_node("FaithChoose").pressed.emit()
	screen.body.get_node("FaithConfirm").pressed.emit()
	check(screen.data.path==["ancestors"] and screen.choices.size()==2 and screen.tabs.get_child_count()==1,"Lock siblings and reveal next fork")
	screen.body.get_node("Choice_hearth").pressed.emit()
	screen.body.get_node("FaithChoose").pressed.emit()
	screen.body.get_node("FaithConfirm").pressed.emit()
	check(not screen.boxes.has("wayfarers") and screen.data.path==["ancestors","hearth"],"Second fork prunes descendants")
	check(screen.body.get_node_or_null("FaithChoose")==null,"Age lock disabled")
	screen.close_screen()
	hud.open_faith()
	check(screen.data.path==["ancestors","hearth"],"Reopen keeps city path")
	var stock: Dictionary=city.economy.realms[0].resources
	for key in Economy.DATA.data.resource_names:stock[key]=900.
	for era in 3:
		scene.game.ages[0]=era
		var kind: String=Places.TYPES[era]
		var available: Array=hud.dock_menu.available_buildings(city)
		var entries:=available.map(func(index):return scene.build_select.get_item_metadata(index))
		for tier in 3:
			check(entries.has(Places.TYPES[tier])==(tier<=era),"Age gate: %d / %s" % [era,Places.TYPES[tier]])
		check(hud.dock_menu.building_category(kind)=="services","Construction tab: "+kind)
		var model:=Places.create(kind)
		var distant:=Places.mesh_for(kind,true)
		var mesh: Mesh=model.get_child(0).mesh
		check(mesh.get_surface_count()>=4 and distant.get_surface_count()==1,"Material batching: "+kind)
		var world:=Town.build([{"type":kind,"x":0.,"z":0.,"hp":100,"ready":true}],Vector3.ZERO,func(_p):return 0.,Vector2i.ZERO,era)
		check(world.get_child_count()>0 and world.get_child(0).multimesh.mesh==distant,"World landmark: "+kind)
		world.free()
		model.free()
		scene.game.ages[0]=0
	screen.body.get_node("Build_sacred_site").pressed.emit()
	await settle()
	check(scene.build_placement_mode and scene.build_select.get_item_metadata(scene.build_select.selected)=="sacred_site","Enter placement from faith screen")
	var hall: Dictionary=city.economy.buildings[0]
	var origin:=Vector2(hall.x,hall.z)
	var previous:=Faith.state(city)
	var built: Dictionary={}
	for x in [14,-14,20,-20,26,-26,32,-32,0]:
		for z in range(-24,29,6):
			var p:=origin+Vector2(x,z)
			var site: Dictionary=scene.building_site_check(city,"sacred_site",p,{},"",true)
			if site.has("error"):continue
			scene.build_position=p
			scene.place_city_building()
			if city.economy.buildings.back().type=="sacred_site":
				built=city.economy.buildings.back()
				break
		if not built.is_empty():break
	check(not built.is_empty(),"Site was added via normal placement")
	if not built.is_empty():
		check(not scene.city_build_error(city,"sacred_site").is_empty(),"Reject duplicate construction")
		check(is_equal_approx(previous.rate,Faith.state(city).rate),"No Faith while unfinished")
		var nav=scene.ensure_city_runtime(city).nav
		var cache: Dictionary={}
		Labor.allocate(scene.game,city)
		for step in 1600:
			scene.game.time+=.25
			Builders.tick(scene.game,city,nav,.25,cache)
			if built.ready:break
		check(built.ready,"Builders delivered materials and finished")
		check(is_equal_approx(Faith.state(city).rate,previous.rate+.75),"Finished site supplies local Faith")
		built.disabled=true
		check(is_equal_approx(Faith.state(city).rate,previous.rate),"No income when disabled")
	print("FAITH_SCREEN checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
