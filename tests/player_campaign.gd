extends SceneTree
## Pass an existing pre-hero save after --. The input file is only read.
## Optional second argument is wall-clock seconds of active exercise after
## the round trip. Example: godot --headless --fixed-fps 8 --script
## res://tests/player_campaign.gd -- /path/to/old-town.json 900
const Kit=preload("res://scripts/player_kit.gd")
const Journey=preload("res://scripts/player_journey.gd")
var host:Node
var walker:Node
var session:Node
var checks:=0
var failures:=0
var started:=0
var snapshot:=""


func _initialize()->void:
	run.call_deferred()

func expect(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(what)

func send(code:Key,down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code:Key)->void:
	send(code,true)
	send(code,false)

func shot(index:MouseButton,down:bool)->void:
	# The headless display server never captures a pointer. Exercise the
	# same weapon dispatch as a captured click. A window uses real events.
	if DisplayServer.get_name()=="headless":
		session.weapon_input(index,down)
		return
	var e:=InputEventMouseButton.new()
	e.position=root.size*.5
	e.button_index=index
	e.pressed=down
	root.push_input(e,true)

func action()->void:
	shot(MOUSE_BUTTON_LEFT,true)
	shot(MOUSE_BUTTON_LEFT,false)

func frames(n:int)->void:
	for i in n:await process_frame

func restore(path:String)->void:
	host.load_partial(path)
	while host.generation_thread!=null or not host.pending_load.is_empty():await process_frame
	host.autosave_suspended=true
	host.game_hud.game_menu.close_menu()
	host.paused=false
	host.simulation_paused=false
	await frames(2)

func inspect(label:String)->void:
	var p:Dictionary=session.p
	print("CHECKPOINT ",label," wall=",(Time.get_ticks_msec()-started)/1000.," game=",host.game.time," loc=",walker.tile," pos=",walker.pos," hp=",p.hp," level=",p.level," chapter=",p.chapter," supplies=",p.bag.size()," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," orphan=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

func verify_record()->void:
	var p:Dictionary=session.p
	var a:=Kit.stats(p)
	expect(p.hp>=0. and p.hp<=a.hp and p.stamina>=0. and p.stamina<=a.stamina,"bounds after actions")
	expect(p.gold>=0 and Kit.chest_gold(p)>=0,"gold remains non-negative")
	var seen:={}
	for stacks:Array in [p.bag,Kit.chest(p)]:
		for st:Dictionary in stacks:
			var id:=int(st.uid)
			expect(not seen.has(id) and int(st.count)>0,"distinct positive stacks")
			seen[id]=true
	for item in p.gear.values():
		expect(int(item)==0 or not Kit.stack(p,int(item)).is_empty(),"gear links resolve")
	expect(walker.pos.is_finite() and host.camera.position.is_finite(),"finite transform")
	expect(is_same(p,host.game.playerHero),"same adventurer in campaign and camera")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not FileAccess.file_exists(args[0]):
		print("Supply an old campaign with a player town after --")
		quit(2)
		return
	started=Time.get_ticks_msec()
	root.size=Vector2i(1280,720)
	RenderingServer.render_loop_enabled=false
	snapshot="user://player-replay-%d.json"%OS.get_process_id()
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	await restore(args[0])
	walker=host.fpv_walker
	var town:=Journey.capital(host.game)
	if town.is_empty() or host.game.has("playerHero"):
		print("This test needs a town predating the first hero visit.")
		await end_run(2)
		return
	var initial_camera:float=host.camera.fov
	var foreign:=-1
	for i in host.city_select.item_count:
		if int(host.city_select.get_item_metadata(i))!=int(town.id):foreign=i
	if foreign>=0:host.switch_city(foreign)
	key(KEY_H)
	await frames(3)
	expect(walker.active and walker.tile==Journey.tile_of(town),"H selects the capital even if another city was selected")
	if not walker.active:
		await end_run(1)
		return
	session=walker.hero
	expect(session.book.page=="create" and walker.holds_clock(),"character creation")
	key(KEY_ESCAPE)
	await frames(2)
	expect(not walker.active and not walker.placed and not host.game.has("playerHero") and not walker.model.visible,"cancelling creation leaves no adventurer")
	key(KEY_H)
	await frames(2)
	expect(walker.active and session.book.page=="create","creation can be restarted")
	session.command("create",{"title":"Maru","calling":"ranger"})
	await frames(3)
	var p:Dictionary=session.p
	expect(session.live and p.name=="Maru" and session.stats.ranged,"new ranger")
	inspect("started")
	verify_record()
	await research_during_visit()
	var ammo:=Kit.ammo(p)
	var start_time:float=host.game.time
	action()
	action()
	expect(Kit.ammo(p)==ammo-1,"no double shot inside cooldown")
	for i in 4:
		if p.practices>0:break
		for step in 90:
			if float(host.game.time)-start_time>=float(session.stats.delay)+.15:break
			await process_frame
		start_time=host.game.time
		action()
	expect(p.practices==1 and p.chapter=="provisions","practice dummy takes actual hits")
	key(KEY_I)
	var paused_at:float=host.game.time
	var before_ammo:=Kit.ammo(p)
	var ammo_id:=str(Kit.equipped(p,"weapon").ammo)
	var hp:float=p.hp
	await frames(5)
	expect(walker.holds_clock() and session.book.page=="pack" and host.game.time==paused_at and Kit.ammo(p)==before_ammo and p.hp==hp,"book suspends the world")
	expect(session.service.get("site","")=="hall" and session.can_store(),"usable capital services")
	session.command("reply","trail")
	expect(p.chapter=="expedition","branch choice")
	var balance:=int(p.gold)
	session.command("contract","medicine")
	session.command("contract","turn_in")
	session.command("contract","turn_in")
	expect(int(p.gold)==balance+13 and Kit.count(p,"bandage")==0,"one verified hand-in")
	key(KEY_T)
	expect(session.book.page=="travel" and walker.holds_clock(),"T opens the travel book")
	key(KEY_E)
	expect(session.book.page=="town","E returns to the counter")
	session.book.navigate("shop")
	expect(session.book.page=="shop" and session.book.choose_list().has("ration"),"hall has local supplies")
	var offer:=Journey.Merchants.quote(host.game,town,p,"hall","ration")
	var count:=Kit.count(p,"ration")
	var prior:=int(p.gold)
	if offer.available>0 and prior>=int(offer.price) and Kit.can_add(p,"ration"):
		session.book.select_item("ration")
		session.book.canvas.get_node("Buy").pressed.emit()
		expect(p.gold==prior-offer.price and Kit.count(p,"ration")==count+1,"real counter sale at hall")
	else:
		session.command("buy","ration")
		expect(p.gold==prior and Kit.count(p,"ration")==count,"shortage at hall")
	session.command("buy","bandage")
	expect(Kit.count(p,"bandage")==0,"hall cannot supply tailor goods")
	var amount:=int(p.gold)
	session.command("deposit",3)
	expect(Kit.chest_gold(p)==3 and p.gold==amount-3,"chest gold separated")
	var ration:=Journey.shortcut(p,4)
	var uid:=int(ration.get("uid",0))
	session.command("store",uid)
	expect(Kit.stack(p,uid).is_empty() and not Kit.chest_stack(p,uid).is_empty(),"stored ration")
	key(KEY_C)
	key(KEY_J)
	key(KEY_K)
	key(KEY_ESCAPE)
	expect(walker.active and not walker.holds_clock(),"Esc leaves pack before strategy")
	key(KEY_1)
	expect(not session.stats.ranged,"belt weapon")
	key(KEY_R)
	var power_end:=float(p.powerUntil)
	key(KEY_P)
	var frozen:Vector3=walker.pos
	var old_stamina:float=p.stamina
	send(KEY_W,true)
	key(KEY_Q)
	action()
	await frames(3)
	send(KEY_W,false)
	expect(walker.pos==frozen and p.stamina==old_stamina,"paused movement, dodge and attack")
	key(KEY_P)
	await frames(2)
	expect(host.simulation_paused==false,"resume")
	key(KEY_ESCAPE)
	expect(not walker.active and is_equal_approx(host.camera.fov,initial_camera),"strategy camera restored")
	var written:bool=host.save_partial(false,snapshot)
	expect(written,"save written")
	if not written:
		await end_run(1)
		return
	inspect("before_load")
	await restore(snapshot)
	key(KEY_H)
	await frames(3)
	expect(walker.active and not walker.holds_clock(),"H resumes hero after load")
	if not walker.active:
		await end_run(1)
		return
	p=session.p
	expect(p.name=="Maru" and p.chapter=="expedition" and int(p.assists)==1,"identity, quest and receipt restored")
	expect(walker.pos.distance_to(frozen)<.55 and not session.stats.ranged and Kit.count(p,ammo_id)==before_ammo,"saved feet and gear")
	expect(Kit.chest_gold(p)==3 and not Kit.chest_stack(p,uid).is_empty() and p.gold==amount-3,"chest and purse restored")
	expect(is_equal_approx(p.powerUntil,power_end) and int(p.skills.marksman)==1 and int(p.skills.agility)==1,"cooldown and skills restored")
	inspect("restored")
	verify_record()
	if args.size()>1:await exercise(maxi(0,int(args[1])))
	await end_run(1 if failures>0 else 0)

func exercise(duration:int)->void:
	var stop:=Time.get_ticks_msec()+duration*1000
	var last_print:=Time.get_ticks_msec()
	var first_tick:float=host.game.time
	var last_tick:=first_tick
	var i:=0
	var profile:=[]
	while Time.get_ticks_msec()<stop:
		if not walker.active or host.game.get("winner")!=null or host.battle_view!=null:
			print("PAUSED FOR STRATEGY ",host.game.time)
			break
		if session.book.visible:
			if session.p.hp<=0:session.command("revive")
			else:key(KEY_ESCAPE)
		if i%150==0:
			verify_record()
			key([KEY_I,KEY_C,KEY_K,KEY_J,KEY_F1][(i/150)%5])
			await frames(3)
			key(KEY_ESCAPE)
		if i%83==0:key(KEY_1 if (i/83)%2==0 else KEY_2)
		if i%47==0:key(KEY_TAB)
		if i%23==0:action()
		if i%115==0:key(KEY_R)
		if i%96==0:shot(MOUSE_BUTTON_RIGHT,true)
		if i%96==6:shot(MOUSE_BUTTON_RIGHT,false)
		if i%15==0:
			var origin:=Journey.door(Journey.hall_of(Journey.capital(host.game)))
			var relative:Vector2=session.foot()-origin
			var target:=origin+Vector2.from_angle(i*.033)*5.
			var dir:Vector2=target-session.foot()
			if relative.length()>8.:dir=-relative
			walker.yaw=atan2(-dir.x,-dir.y)
			walker.apply_camera()
			send(KEY_W,true)
		if i%15==5:send(KEY_W,false)
		if i%120==11:key(KEY_Q)
		var then:=Time.get_ticks_usec()
		await process_frame
		profile.append(Time.get_ticks_usec()-then)
		i+=1
		if Time.get_ticks_msec()-last_print>=60000:
			expect(host.game.time>last_tick,"unpaused clock advances")
			last_tick=host.game.time
			last_print=Time.get_ticks_msec()
			profile.sort()
			print("AUDIT frames=",i," elapsed=",last_tick-first_tick," p95_ms=",profile[floori(profile.size()*.95)]/1000.)
			profile.clear()
			inspect("patrol")
	send(KEY_W,false)
	shot(MOUSE_BUTTON_RIGHT,false)
	verify_record()
	inspect("finish")

func research_during_visit()->void:
	var rules=preload("res://scripts/research_rules.gd")
	var previous:Dictionary=host.game.research[0]
	var r:Dictionary=rules.new_research()
	host.game.research[0]=r
	var id:String=rules.auto_topic(host.game,0)
	rules.start_research(host.game,0,id)
	r.progress[id]=rules.research_cost(host.game,rules.DATA.data.techs[id])
	host.research_clock=1.
	await frames(3)
	var screen=host.game_hud.research_screen
	expect(screen.is_visible_in_tree() and screen.choosing and host.simulation_paused,"discovery interrupts first person with visible choice")
	var frozen:float=host.game.time
	await frames(3)
	expect(host.game.time==frozen and r.active==null,"no time or science spent during prompt")
	screen.start_selected()
	await frames(2)
	expect(r.active!=null and not host.simulation_paused and not screen.visible,"chosen discovery resumes game")
	expect(walker.active and session.live and screen.get_parent()==host.game_hud,"restore hero controls and tech tree")
	host.game.research[0]=previous

func end_run(code:int)->void:
	if is_instance_valid(walker) and walker.active:walker.exit_walking()
	if host.detail_mode:host.toggle_detail()
	host.queue_free()
	await frames(5)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(snapshot+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(snapshot+suffix))
	print("PLAYER CAMPAIGN checks=",checks," failures=",failures," wall_s=",(Time.get_ticks_msec()-started)/1000.," orphans=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	quit(code)
