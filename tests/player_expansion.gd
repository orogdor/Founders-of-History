extends SceneTree

const Settlement=preload("res://scripts/settlement_rules.gd")
const Growth=preload("res://scripts/residential_growth.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Movement=preload("res://scripts/world_movement.gd")

func _initialize()->void:
	run.call_deferred()

func fail(reason:String)->void:
	push_error(reason)
	quit(1)

func run()->void:
	var old_centres:=[{"c":0,"r":0}]
	if Settlement.spaced(8,8,old_centres) or not Settlement.spaced(9,0,old_centres):return fail("Founding distance must use the same nine-cell boundary on land and at sea")
	var unfurnished:={"type":"house","ready":true,"hp":350,"hasSleepingPlace":false}
	var small:=unfurnished.merged({"hasSleepingPlace":true,"streetHome":true},true)
	var occupancy:=Economy.household_occupancy([unfurnished,small],6.)
	if occupancy.back().kind!="house" or occupancy.back().occupants!=2:return fail("An unfurnished house must not hide beds farther along the street")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.pending_world_type="inland"
	scene.begin_world_generation(4242)
	while scene.generation_thread!=null:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false)
	scene.game.time=121.
	scene.end_migration()
	if not scene.city_created:scene.found_suggested_migration_city()
	var home:Dictionary=scene.game.cities[scene.active_city_index]
	var realm:Dictionary=home.economy.realms[0]
	var dock=scene.game_hud.dock_menu
	dock.open_menu("city")
	var toggle:CheckBox=dock.embedded_overview.private_builds
	toggle.button_pressed=false
	if home.get("privateHomeConstruction",true):return fail("Construction permission did not change the active town")
	toggle.button_pressed=true
	if not home.privateHomeConstruction:return fail("Manual offers cannot be reopened")
	dock.close_menu()
	dock.open_menu("cities")
	var recruit:Button=dock.row.get_child(0)
	if not recruit.tooltip_text.contains("45 wood"):return fail("Recruitment price missing from first city action: "+recruit.tooltip_text)
	var previous:int=scene.game.settlers.size()
	recruit.pressed.emit()
	if not dock.visible or scene.game.settlers.size()!=previous:return fail("Locked recruitment closed the menu or spawned a settler")
	scene.game.research[0].known.append("settlement")
	realm.pop=9.;realm.resources.wood=55.;realm.resources.stone=30.;realm.resources.bread=26.
	recruit.pressed.emit()
	if dock.visible or not scene.settler_mode or scene.selected_entity!="settler":return fail("The recruited settler must be selected on the map")
	if realm.pop!=7. or realm.resources.wood!=10. or realm.resources.stone!=10. or realm.resources.bread!=11.:return fail("Recruitment must debit the source city once")
	if int(scene.settler.population)!=2:return fail("Recruitment must transfer two residents")
	# The band still stands on the town's own tile: every way into the town stays open.
	scene.toggle_detail()
	if not scene.detail_mode or scene.settler_mode or scene.selected_entity!="city":return fail("The waiting settler must not bar the way into the town")
	scene.toggle_detail()
	scene.select_owned_settler();scene.selected=scene.player;scene.open_selected_tile()
	if not scene.detail_mode or scene.detail_inspection or scene.settler_mode:return fail("Opening the town tile must open the town")
	scene.toggle_detail();scene.select_owned_settler()
	if not scene.settler_mode:return fail("The settler can be chosen again")
	# “Choose town site” never opens the first town: at home it leads on to the next click.
	scene.choose_town_site()
	if scene.detail_mode or not scene.settler_mode or not scene.settler_command_mode:return fail("Choosing a site at home must ask for a destination, not open the old town")
	if not scene.status.text.contains(str(home.name)):return fail("The player must learn which town is too close: "+scene.status.text)
	scene.stop_selected_settler()
	# An explored inland map lets the test exercise the route and founding controls.
	scene.reveal_all=true
	var near_home:=Vector2i(-1,-1)
	for step in range(3,Settlement.MIN_CITY_DISTANCE):
		for way:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var at:Vector2i=Vector2i(home.c,home.r)+way*step
			if at.x<0 or at.y<0 or at.x>=scene.Grid.COLS or at.y>=scene.Grid.ROWS:continue
			var cell:Dictionary=scene.grid[at.y*scene.Grid.COLS+at.x]
			if near_home.x<0 and cell.land and not cell.get("mountain",false):near_home=at
	var stood:=[scene.settler.c,scene.settler.r]
	scene.settler.c=near_home.x;scene.settler.r=near_home.y;scene.player=near_home
	scene.choose_town_site()
	if scene.detail_mode or not scene.settler_mode or not scene.settler_command_mode:return fail("Land too close to the first town must not open that town")
	scene.stop_selected_settler()
	# The map of such land still opens, there and not at the first town, and gives the band back.
	scene.toggle_detail()
	if not scene.detail_mode or not scene.detail_inspection or scene.selected!=near_home:return fail("The map must open where the settlers stand")
	if not scene.status.text.contains(str(home.name)):return fail("The reason is missing on the settlers' map: "+scene.status.text)
	scene.toggle_detail()
	if scene.detail_mode or not scene.settler_mode or scene.selected_entity!="settler" or scene.player!=near_home:return fail("The settlers must stay selected after their map closes")
	# On the road: the button explains, and the own town still opens at a double click.
	scene.settler.path=[{"c":near_home.x,"r":near_home.y}]
	scene.choose_town_site()
	if scene.detail_mode or not scene.settler_mode:return fail("Travelling settlers must not send the player to the first town")
	scene.selected=Vector2i(home.c,home.r);scene.open_selected_tile()
	if not scene.detail_mode or scene.detail_inspection or scene.selected_entity!="city":return fail("The own town must open while settlers travel")
	scene.toggle_detail()
	scene.settler.path=[];scene.settler.c=stood[0];scene.settler.r=stood[1]
	scene.select_owned_settler()
	var options:Array=scene.migration_suggestions()
	if options.is_empty():return fail("The hometown must have reachable expansion recommendations")
	var destination:Dictionary=options[0]
	var band:Dictionary=scene.settler
	for tile:Dictionary in options:
		if not Settlement.spaced(tile.c,tile.r,scene.game.cities):return fail("Suggestion is too close to an existing city")
		var k:="%d:%d"%[tile.c,tile.r]
		if scene.territory_allocation.national.has(k):return fail("Suggestion is inside claimed land")
	band.path=scene.merchant_land_path(band,destination,0)
	if band.path.is_empty():return fail("Suggestion has no route")
	while not band.path.is_empty():
		var events:=Movement.advance_settler(band,600.,false,Callable(),Callable(),scene.army_can_traverse)
		if events.is_empty():return fail("Settler cannot follow suggested route")
	scene.player=Vector2i(band.c,band.r)
	if not scene.settlement_refusal(band).is_empty():return fail("A recommended tile was refused: "+scene.settlement_refusal(band))
	scene.choose_town_site()
	if not scene.detail_mode or scene.detail_inspection or not scene.settler_mode:return fail("Cannot open settler detail map")
	var target:Dictionary={}
	for z in range(-24,25,4):
		for x in range(-32,33,4):
			if not Settlement.site_rule(band,Vector2(x,z),scene.game.cities,false,false,scene.local_dry,scene.detail_root.resources).is_empty():continue
			if scene.local_nav.route(band,{"x":x,"z":z})==null:continue
			target={"x":x,"z":z}
			break
		if not target.is_empty():break
	if target.is_empty():return fail("Recommended tile has no reachable founding site")
	var arrived:=false
	for i in 200:
		if scene.local_nav.move(band,target,2.,3.):arrived=true;break
	if not arrived:return fail("Settler could not walk to the founding point")
	var count:int=scene.game.cities.size()
	# A rock under the feet is no obstacle: the hall takes the nearest level ground.
	var blocked:Vector2=Vector2.INF
	for z in range(-90,91,6):
		for x in range(-104,105,6):
			if blocked==Vector2.INF and not Settlement.site_rule(band,Vector2(x,z),scene.game.cities,false,false,scene.local_dry,scene.detail_root.resources,int(scene.game.ages[0])).is_empty():blocked=Vector2(x,z)
	if blocked!=Vector2.INF:band.x=blocked.x;band.z=blocked.y
	scene.choose_town_site()
	if scene.game.cities.size()!=count+1 or scene.game.settlers.has(band):return fail("Confirming the site must found one city")
	var next:Dictionary=scene.game.cities[scene.active_city_index]
	if next.team!=0 or next.id==home.id or next.name==home.name or next.economy.realms[0].pop!=2:return fail("New city identity or population was lost")
	if not is_equal_approx(Growth.evening_seconds(2880.)-Growth.evening_seconds(1440.),240.):return fail("Households must have a bounded building shift")
	print("PLAYER_EXPANSION_OK ",home.name," → ",next.name," at ",next.c,",",next.r)
	scene.queue_free()
	quit()
