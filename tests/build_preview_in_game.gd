extends SceneTree
# Short native integration fixture for the actual construction screen.
# Run: godot --headless --path . -s tests/build_preview_in_game.gd

const Economy=preload("res://scripts/economy_rules.gd")
const Guide=preload("res://scripts/build_placement_guide.gd")
const KIND := "tailor"
var failures := 0

func _initialize() -> void:call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)

func screen_for(scene: Node, at: Vector2) -> Vector2:
	scene.camera_target=Vector3(at.x,0,at.y)
	scene.zoom=35.0
	scene.map_change_time=0.0
	scene.update_camera()
	return scene.camera.unproject_position(Vector3(at.x,scene.detail_rendered_height(at.x,at.y),at.y))

func select_kind(scene: Node, kind: String) -> void:
	for i in scene.build_select.item_count:
		if scene.build_select.get_item_metadata(i)==kind:
			scene.game_hud.dock_menu.choose_building(i)
			return

func tap(scene: Node, screen: Vector2) -> void:
	# The dummy window can have a tiny desktop and route parsed input into
	# an overlapping HUD control. Feed the same mouse-emulated touch events
	# to the production unhandled handler once the scene is underneath.
	for pressed in [true,false]:
		var touched:=InputEventMouseButton.new()
		touched.device=InputEvent.DEVICE_ID_EMULATION
		touched.button_index=MOUSE_BUTTON_LEFT
		touched.position=screen
		touched.pressed=pressed
		scene._unhandled_input(touched)

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene);current_scene=scene
	for i in 3:await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu();menu.seed.text="3141";menu.size_choice.select(0);menu.start_new()
	var deadline:=Time.get_ticks_msec()+200000
	while (scene.generation_thread!=null or not scene.pending_load.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame
	menu.close_menu();scene.set_process(false);scene.paused=false
	for i in 1600:
		if scene.city_created:break
		# After the migration the player picks the town site.
		if scene.game.get("migrationV274",{}).get("done",false):scene.found_suggested_migration_city()
		scene._process(.25)
		if i%40==0:await process_frame
	if not scene.city_created:
		check(false,"First city did not start in test world.")
		quit(1)
		return
	var city: Dictionary=scene.game.cities[scene.active_city_index]
	if not scene.detail_mode:scene.toggle_detail()
	for i in 36:await process_frame
	var stock: Dictionary=city.economy.realms[city.team].resources
	for key in Economy.DATA.data.resource_names:stock[key]=900.
	var hall: Dictionary=city.economy.buildings[0]
	var origin:=Vector2(hall.x,hall.z)
	select_kind(scene,KIND)
	scene.build_angle=PI/2.
	var position:=Vector2.INF
	var nav: LocalNavigation=scene.ensure_city_runtime(city).nav
	# Add a controlled worn street cell to the usual city route graph, then
	# confirm the real preview finds it from the rotated doorway.
	var rejected: Dictionary={}
	for step_x: int in [14,-14,20,-20,26,-26,32,-32,0]:
		for step_z in range(-24,29,6):
			var p:=origin+Vector2(step_x,step_z)
			var site: Dictionary=scene.building_site_check(city,KIND,p,{},"",true)
			if site.has("error"):
				var reason:=str(site.error)
				rejected[reason]=int(rejected.get(reason,0))+1
				continue
			var door := Vector2(site.entrance.x,site.entrance.z)
			for offset: Vector2 in [Vector2(7,4),Vector2(8,0),Vector2(5,-3)]:
				var road:=door+offset
				var index:=nav.index(road.x,road.y)
				if index<0 or nav.mask[index]==0:continue
				nav.heat[str(index)]=7.0
				var route:=Guide.connect_street(nav,site.preview_candidate,door,Vector2.RIGHT,[])
				if not route.path.is_empty():
					position=p
					break
				nav.heat.erase(str(index))
			if position.is_finite():break
		if position.is_finite():break
	if not position.is_finite():
		check(false,"No suitable building + street pair found in starter city: "+str(rejected))
		quit(1)
		return
	var screen:=screen_for(scene,position)
	scene.update_building_preview(screen)
	var check_result: Dictionary=scene.preview_site_cache.get("check",{})
	check(not check_result.has("error") and scene.build_preview_note.contains("Walkable connection to street"),"the regular matching ghost shows the public route")
	check(is_instance_valid(scene.preview_entrance) and scene.preview_entrance.visible and scene.preview_entrance.mesh!=null,"real city scene mounts the entrance and path mesh")
	check(is_instance_valid(scene.preview_entrance_label) and scene.preview_entrance_label.visible,"real city entrance callout visible")
	scene.update_status("Unrelated notification",false)
	scene.game_hud._process(9.)
	check(str(scene.game_hud.labels.status_line.text)==scene.build_preview_note and scene.game_hud.labels.status_line.visible,"placement verdict survives a notification and does not time out")
	# Stocks may change after the build catalogue has already opened.
	var price: Dictionary=scene.placement_cost(city,KIND)
	var good: String=price.keys()[0]
	var stocked: float=stock[good]
	stock[good]=0.0
	scene.preview_site_cache.clear()
	scene.update_building_preview(screen)
	check(scene.build_preview_blocked and scene.build_preview_note.begins_with("Missing:"),"an unaffordable preview shows the actual missing resource")
	stock[good]=stocked
	scene.preview_site_cache.clear()
	var count:int=city.economy.buildings.size()
	var blocked_screen:=screen_for(scene,origin)
	scene.update_building_preview(blocked_screen)
	var blocked: Dictionary=scene.preview_site_cache.get("check",{})
	check(blocked.has("error") and scene.build_preview_blocked,"blocked ghost explains the actual validator reason")
	if blocked.has("preview_obstacle"):
		var name:=str(Economy.DATA.data.buildings.get(blocked.preview_obstacle.type,{}).get("name",""))
		check(scene.build_preview_note.contains(name) and blocked.preview_obstacle.type=="hall","placement guide names the blocking building")
	else:
		check(scene.build_preview_note==tr(str(blocked.get("error",""))),"preview preserves other exact validation reasons")
	check(city.economy.buildings.size()==count,"preview and road query don't place anything")
	screen=screen_for(scene,position)
	tap(scene,screen)
	check(city.economy.buildings.size()==count and not scene.preview_touch_site.is_empty() and scene.build_preview_note.contains("Tap this spot again"),
		"first touch previews without placing: "+str([scene.build_preview_note,scene.preview_touch_site,scene.build_placement_mode,scene.menu_open,screen,scene.get_viewport().size]))
	tap(scene,screen)
	check(city.economy.buildings.size()==count+1 and city.economy.buildings[-1].type==KIND,"second touch uses the ordinary valid placement")
	check(scene.build_preview_note.is_empty() and scene.preview_touch_site.is_empty() and not is_instance_valid(scene.preview_entrance_label),"successful placement clears its preview")
	# The eastern tile of this seed belongs to the starter city. Aim at it
	# while the camera is still on the central tile, as in normal panning.
	scene.refresh_city_territory()
	var east:=Vector2i(city.c+1,city.r)
	var here:=Vector2i(city.c,city.r)
	check(scene.build_tile_error(east).is_empty(),"Starter town owns an explored eastern district")
	check(not scene.build_tile_error(Vector2i(-1,-1)).is_empty(),"Unexplored land cannot be opened for building")
	select_kind(scene,KIND)
	scene.build_angle=.3
	scene.camera_target=Vector3(101.,0.,-24.)
	scene.zoom=214.
	scene.map_change_time=0.
	scene.update_camera()
	var remote:=Vector2(193.,-24.)
	screen=scene.camera.unproject_position(Vector3(remote.x,scene.detail_rendered_height(remote.x,remote.y),remote.y))
	var original_count:int=city.economy.buildings.size()
	var district_count:int=city.get("districts",{}).size()
	scene.update_building_preview(screen)
	check(city.get("districts",{}).size()==district_count and not scene.build_preview_blocked,"Hovering over a visible neighbour does not create a district")
	tap(scene,screen)
	var ctx:Dictionary=scene.current_build_context()
	check(ctx.has("districtOf") and Vector2i(ctx.c,ctx.r)==east and scene.build_placement_mode and scene.build_angle==.3,"Crossing the border keeps the placement tool and rotation")
	if ctx.has("districtOf"):
		var local:=Vector2(-32.,-24.)
		var district_size:int=ctx.economy.buildings.size()
		check(district_size==1 and scene.preview_touch_site.get("point",Vector2.INF).distance_to(local)<.1,"First tap moves only the preview into district coordinates")
		screen=screen_for(scene,local)
		tap(scene,screen)
		check(ctx.economy.buildings.size()==district_size+1 and ctx.economy.buildings.back().type==KIND,"Second tap places the building in the selected district")
		check(city.economy.buildings.size()==original_count,"Cross-border construction does not duplicate buildings in the parent town")
		# Advance the actual builders, including stock collection and edge crossing.
		var placed:Dictionary=ctx.economy.buildings.back()
		city.buildersAssigned=3.
		for tick in 2400:
			if placed.get("ready",false):break
			scene.game.time+=1.
			city.economy.time+=1.
			scene.DistrictBuilders.tick(scene.game,city,1.,func(tile):return scene.district_context_at(city,tile,true),scene.district_nav_for,scene.district_land_path.bind(city))
		check(placed.get("ready",false) and placed.get("materialsRemaining",-1.)==0.,"Builders deliver materials across the border and finish construction")
		select_kind(scene,KIND)
		check(scene.transition_detail_tile(here,Vector2i.LEFT),"Can pan back to the central tile")
		check(scene.build_placement_mode and is_same(scene.current_build_context(),city),"Panning back restores the parent and selected building")
		check(scene.city_nav==scene.ensure_city_runtime(city).nav,"Panning back restores the parent navigation")
		scene.cancel_build_placement()
	print("BUILD_PREVIEW_IN_GAME failures=",failures)
	quit(failures)
