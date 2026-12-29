extends "res://tests/player_campaign.gd"
## Seven controlled character starts in one real town. Only the player's
## unlocked age changes between fixtures. Never write the source campaign.
const Drops=preload("res://scripts/player_drops.gd")

func look_at_dummy()->void:
	var delta:Vector3=walker.training_dummy.global_position+Vector3.UP*1.76-host.camera.global_position
	walker.yaw=atan2(-delta.x,-delta.z)
	walker.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	walker.apply_camera()

func era_trial(age:int)->void:
	var prefix:="Age %d "%age
	host.game.ages[0]=age
	host.game.erase("playerHero")
	walker.reset_campaign()
	key(KEY_H)
	await frames(2)
	if not walker.active or not walker.holds_clock():
		expect(false,prefix+"create page")
		return
	session=walker.hero
	session.command("create",{"title":"Kai","calling":["warden","ranger","traveller"][age%3]})
	await frames(4)
	var p:Dictionary=session.p
	expect(walker.active and p.age==age and session.live,prefix+"starts in the correct era")
	expect(Journey.shortcut(p,1).id==Kit.Items.MELEE[age] and Journey.shortcut(p,2).id==Kit.Items.RANGED[age],prefix+"starting weapons")
	expect(is_instance_valid(walker.training_dummy),prefix+"practice yard")
	if not is_instance_valid(walker.training_dummy):return
	key(KEY_I)
	var uid:int=Journey.shortcut(p,4).uid
	var previous:=Kit.count(p,"ration")
	session.command("drop",uid)
	expect(Kit.count(p,"ration")==previous-1,prefix+"one ration on ground")
	key(KEY_ESCAPE)
	await frames(3)
	expect(is_instance_valid(session.sacks.holder),prefix+"visible bag in town")
	key(KEY_F)
	await frames(3)
	expect(Kit.count(p,"ration")==previous and session.p.finds.is_empty() and not is_instance_valid(session.sacks.holder),prefix+"one pickup, and scene cleaned")
	key(KEY_2)
	look_at_dummy()
	shot(MOUSE_BUTTON_RIGHT,true)
	await frames(2)
	var ammunition:=Kit.ammo(p)
	expect(session.aiming and host.camera.fov<60.,prefix+"aim")
	action()
	shot(MOUSE_BUTTON_RIGHT,false)
	expect(Kit.ammo(p)==ammunition-1 and float(p.combat.get("straw",40.))<40.,prefix+"ammunition and hit")
	key(KEY_1)
	await frames(2)
	# If the first shot killed the dummy, allow it to recover for the melee test.
	p.combat.erase("stoodUp")
	p.combat.straw=40.
	await frames(3)
	send(KEY_W,true)
	for j in 35:
		look_at_dummy()
		if session.combat.target(walker,p,session.stats).get("reach",false):break
		await process_frame
	send(KEY_W,false)
	await frames(2)
	look_at_dummy()
	shot(MOUSE_BUTTON_RIGHT,true)
	await frames(3)
	expect(session.fight.get("guarding",false),prefix+"guard")
	for i in 30:
		if host.game.time>float(p.combat.ready)+.1:break
		await process_frame
	shot(MOUSE_BUTTON_RIGHT,false)
	expect(not session.combat.held,prefix+"immediate riposte allowed")
	look_at_dummy()
	var can_hit:bool=session.combat.target(walker,p,session.stats).get("reach",false)
	expect(can_hit,prefix+"walked within striking distance")
	action()
	expect(float(p.combat.get("straw",40.))<40.,prefix+"melee")
	key(KEY_R)
	var ready:float=p.powerReady
	key(KEY_R)
	expect(ready>host.game.time and ready==p.powerReady,prefix+"no immediate repeat of a power")
	verify_record()
	print("ERA ",age," ",p.calling," weapon=",session.stats.weapon," reach=",can_hit," hp=",p.hp," position=",walker.pos," failures=",failures)
	key(KEY_ESCAPE)
	await frames(3)
	expect(not walker.active and walker.model.visible,prefix+"return to strategy")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not FileAccess.file_exists(args[0]):
		print("Supply an old campaign with a player town after --")
		quit(2)
		return
	started=Time.get_ticks_msec()
	root.size=Vector2i(1280,720)
	RenderingServer.render_loop_enabled=false
	snapshot="user://unused-eras-%d.json"%OS.get_process_id()
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	await restore(args[0])
	walker=host.fpv_walker
	for age in 7:
		await era_trial(age)
		if failures>0:break
	await end_run(1 if failures>0 else 0)
