extends SceneTree
# Verify payment through the embedded town screen and a real Main save/load.
const Rules=preload("res://scripts/mythic_rules.gd")
const F=Rules.Frontier

func _initialize()->void:run.call_deferred()

func fail(reason:String)->void:
	push_error(reason)
	quit(1)

func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	scene.pending_world_type="inland"
	scene.pending_teams=2
	scene.pending_size=0
	scene.begin_world_generation(1598844)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false)
	scene.autosave_suspended=true
	scene.game.time=121.
	scene.end_migration()
	if not scene.city_created:scene.found_suggested_migration_city()
	if not scene.city_created:return fail("Could not found town")
	var town:Dictionary=scene.game.cities[scene.active_city_index]
	var stock:=Rules.city_stock(town)
	stock.bread=50.
	stock.iron=6.
	var dock=scene.game_hud.dock_menu
	dock.open_menu("city")
	var screen=dock.embedded_overview
	scene.simulation_paused=true
	screen.refresh()
	if not screen.watch_button.disabled:return fail("Watch enabled while paused")
	scene.simulation_paused=false
	scene.paused=false
	screen.refresh()
	if screen.watch_button.disabled or not screen.watch_button.visible:return fail("No watch in town overview")
	var meals:=Rules.Economy.Needs.food_total(stock)
	screen.watch_button.pressed.emit()
	screen.watch_button.pressed.emit()
	if not F.watching(town,scene.game.time) or not is_equal_approx(meals-Rules.Economy.Needs.food_total(stock),4.):return fail("Watch not paid for exactly once")
	dock.close_menu()
	# Controlled encounter with a settled clan and a visiting settler.
	scene.game.ages[0]=1
	var clan:=Rules.new_site("orc",98765,Vector2i(town.c+1,town.r),36,1)
	clan.campStores={"food":8.,"wood":22.}
	scene.game.mythicWorld.sites.append(clan)
	scene.game.mythicWorld.revision+=1
	var envoy:={"id":2789,"team":0,"c":town.c,"r":town.r}
	scene.game.settlers.append(envoy)
	if not Rules.act(scene.game,clan.id,"barter").get("ok",false):return fail("Could not barter")
	scene.game.settlers.erase(envoy)
	var path:="user://mythic-watch-save.json"
	var after:=Rules.Economy.Needs.food_total(stock)
	if not scene.save_partial(false,path):return fail("Save failed")
	scene.load_partial(path)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	var loaded:=Rules.site_by_id(scene.game,int(clan.id))
	var home:=Rules.CartThefts.town(scene.game,int(town.id))
	if home.is_empty() or loaded.is_empty():return fail("Missing town or orc village")
	if not F.watching(home,scene.game.time) or not is_equal_approx(after,Rules.Economy.Needs.food_total(Rules.city_stock(home))):return fail("Watch changed across reload")
	if F.standing(loaded,0,scene.game.time)!=1 or loaded.campStores.wood!=16. or float(loaded.loot.iron)!=2.:return fail("Deal changed across reload")
	print("WATCH_CAMPAIGN_PASS town=",home.name," watch=",home.villageWatchUntil," safe passage=",F.terms(loaded,0).until)
	scene.queue_free()
	await process_frame
	quit(0)
