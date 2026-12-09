extends SceneTree
const Rules=preload("res://scripts/mythic_rules.gd")
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,label:String)->bool:
	if not ok:push_error(label);quit(1)
	return ok
func run()->void:
	var script:Script=load("res://scripts/main.gd")
	if not check(script.can_instantiate(),"Main scene failed to compile"):return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	scene.set_process(false)
	scene.begin_world_generation(3141)
	while scene.generation_thread!=null:await process_frame
	if not check(scene.game.get("mythicWorld",{}).has("sites"),"Real main scene did not bind mythic system"):return
	scene.game.time=121.;scene.end_migration()
	scene.game.ages[0]=1
	var orcs:Array=scene.game.mythicWorld.sites.filter(func(s):return s.kind=="orc")
	var goblins:Array=scene.game.mythicWorld.sites.filter(func(s):return s.kind=="goblin")
	if not check(not orcs.is_empty() and not goblins.is_empty(),"Seeded map did not create both tribes"):return
	var orc:Dictionary=orcs[0]
	var goblin:Dictionary=goblins[0]
	var orc_id:int=orc.id
	var goblin_id:int=goblin.id
	scene.game.mythicWorld.sites=[orc,goblin]
	goblin.c=orc.c;goblin.r=orc.r;goblin.clock=360.
	scene.game.peaceUntilV276=0.
	scene.game.time=800.
	scene.game.mythicWorld.time=800.
	scene.paused=false
	for i in 52:
		scene.game.time+=2.
		scene.mythic_world.simulation_step(2.)
	if not check(goblin.get("crafts",[])==["orc_tools"],"Live simulation bridge did not complete a goblin night theft"):return
	if not check(orc.get("campStores",{}).has("food"),"Orc stocks did not evolve without player interaction"):return
	scene.game.explored[0]["%d:%d"%[int(goblin.c),int(goblin.r)]]=true
	scene.mythic_world.ui.show_site(goblin)
	var ui_text:String=scene.mythic_world.ui.hint.text
	if not check(ui_text.contains("Orkide tööriistad"),"Creature atlas did not report copied knowledge"):return
	var save:="user://mythic-main-smoke.json"
	if not check(scene.save_partial(false,save),"Game save failed"):return
	scene.load_partial(save)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	var saved_goblin:=Rules.site_by_id(scene.game,goblin_id)
	var saved_orc:=Rules.site_by_id(scene.game,orc_id)
	if not check(saved_goblin.get("crafts",[])==["orc_tools"] and saved_orc.get("campStores",{})==orc.campStores,"Real save/reload lost tribe progress"):return
	print("MYTHIC_MAIN_SMOKE_PASS orcs=",orcs.size()," goblins=",goblins.size()," technology=",saved_goblin.crafts," stores=",saved_orc.campStores)
	quit()
