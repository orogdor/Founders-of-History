extends "res://tests/player_campaign.gd"
## A new game through the first settlement. No external save needed.
## godot --headless --fixed-fps 8 --script res://tests/player_foundation.gd -- 4242

func run()->void:
	var args:=OS.get_cmdline_user_args()
	started=Time.get_ticks_msec()
	root.size=Vector2i(1280,720)
	RenderingServer.render_loop_enabled=false
	snapshot="user://unused-founder-%d.json"%OS.get_process_id()
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	var menu=host.game_hud.game_menu
	menu.open_menu()
	menu.seed.text=args[0] if not args.is_empty() else "4242"
	menu.start_new()
	while host.generation_thread!=null or not host.pending_load.is_empty():await process_frame
	host.autosave_suspended=true
	menu.close_menu()
	host.paused=false
	host.simulation_paused=false
	walker=host.fpv_walker
	key(KEY_H)
	await frames(2)
	expect(not walker.active and not host.game.has("playerHero") and not walker.placed,"no deployment without a capital")
	var ticks:=0
	host.set_process(false)
	while float(host.game.time)<121. and ticks<1200:
		host._process(.25)
		ticks+=1
		if ticks%32==0:await process_frame
	expect(not host.city_created and not host.game.has("playerHero"),"the player still chooses the first settlement")
	host.found_suggested_migration_city()
	host.set_process(true)
	await frames(4)
	var capital:=Journey.capital(host.game)
	expect(host.city_created and not capital.is_empty(),"found a capital")
	if capital.is_empty():
		await end_run(1)
		return
	host.game_hud.elements.walk.pressed.emit()
	await frames(3)
	expect(walker.active and walker.holds_clock() and walker.tile==Journey.tile_of(capital),"hero action from the new campaign")
	if not walker.active:
		await end_run(1)
		return
	session=walker.hero
	key(KEY_RIGHT)
	expect(session.book.calling=="ranger","keyboard selection")
	key(KEY_TAB)
	await process_frame
	expect(root.gui_get_focus_owner()==session.book.name_entry,"keyboard name")
	session.book.name_entry.text="Meri"
	key(KEY_ENTER)
	await frames(3)
	if not host.game.has("playerHero"):
		expect(false,"keyboard confirmation")
		await end_run(1)
		return
	expect(session.p.name=="Meri" and session.p.calling=="ranger" and session.p.age==0,"stone age hero")
	var distance:float=session.foot().distance_to(Journey.door(Journey.hall_of(capital)))
	expect(distance<=Journey.SERVICE_RADIUS,"appears within reach of the town hall")
	expect(session.service.get("site","")=="hall" and session.can_store(),"accessible service")
	expect(is_instance_valid(walker.training_dummy) and session.combat.target(walker,session.p,session.stats).get("reach",false),"clear training shot")
	var before:=Kit.ammo(session.p)
	action()
	expect(Kit.ammo(session.p)==before-1 and float(session.p.combat.get("straw",40.))<40.,"hit in the new capital")
	verify_record()
	key(KEY_I)
	await process_frame
	expect(session.book.page=="pack" and walker.holds_clock(),"inventory accessible")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	await frames(2)
	expect(not walker.active and walker.model.visible,"visible on the strategy detail map")
	print("FOUNDER seed=",menu.seed.text," town=",capital.name," tile=",walker.tile," door_distance=",distance," hero=",session.p.name," failures=",failures)
	await end_run(1 if failures>0 else 0)
