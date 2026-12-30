extends SceneTree
## godot --path . --script res://tests/kelden_replay.gd
## Render a field exercise on the game's own map. Use --headless for a faster
## integration test. The campaign clock and campaign result settlement stay off.
const Field=preload("res://tests/kelden_formation.gd")
const LENGTH:=120.
const OPENING:=4.
const STEP:=1./12.
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	if ok:return
	failures+=1
	push_error(message)

# Move blocked starting positions to a nearby free point before the first order.
func deploy(b:Dictionary,nav:Variant)->void:
	for u in b.squads:
		for m in u.men:
			if nav.is_open(m.x,m.z):continue
			for radius in range(1,10):
				var found:=false
				for i in 12:
					var p:=Vector2(m.x,m.z)+Vector2.from_angle(i*PI/6)*radius
					if not nav.is_open(p.x,p.y):continue
					if u.men.any(func(other):return Vector2(other.x,other.z).distance_to(p)<m.radius+other.radius+.05):continue
					m.x=p.x
					m.z=p.y
					found=true
					break
				if found:break
			check(nav.is_open(m.x,m.z),"Blocked deployment")

# Interpolate positions and facing between fixed simulation beats. Damage,
# targets, weapons and losses come directly from the combat engine.
func sample(prev:Dictionary,live:Dictionary,frac:float)->Dictionary:
	var b:=live.duplicate(true)
	b.elapsed=lerpf(prev.elapsed,live.elapsed,frac)
	for i in b.squads.size():
		var now:Dictionary=b.squads[i]
		var old:Dictionary=prev.squads[i]
		now.x=lerpf(old.x,now.x,frac)
		now.z=lerpf(old.z,now.z,frac)
		for j in now.men.size():
			var m:Dictionary=now.men[j]
			var before:Dictionary=old.men[j]
			m.x=lerpf(before.x,m.x,frac)
			m.z=lerpf(before.z,m.z,frac)
			if m.has("heading"):m.heading=lerp_angle(before.heading,m.heading,frac)
	return b

func run()->void:
	var headless:=DisplayServer.get_name()=="headless"
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	menu.difficulty.select(1)
	menu.start_new()
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>600000:
			push_error("World generation timed out")
			quit(1)
			return
		if headless:OS.delay_msec(12)
		await process_frame
	menu.close_menu()
	scene.paused=false
	scene.set_process(false)
	scene.set_process_input(false)
	scene.set_process_unhandled_input(false)
	var at:Vector2i=scene.player
	var live:=Field.make({"c":at.x,"r":at.y})
	scene.game.battle=live
	scene.restore_field_battle()
	var v=scene.battle_view
	v.set_process(false)
	v.outer_tiles_pending.clear()
	v.layer.visible=false
	var cam:Camera3D=scene.camera
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.near=.15
	cam.far=96.
	scene.sunlight.directional_shadow_max_distance=30.
	scene.sunlight.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	var env:Environment=scene.world_environment.environment
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_light_color=env.background_color
	env.fog_light_energy=env.background_energy_multiplier
	env.fog_sky_affect=0.
	env.fog_enabled=true
	env.fog_density=1.
	env.fog_depth_begin=32.
	env.fog_depth_end=67.
	deploy(live,scene.battle_nav)
	var sim=scene.battle_sim
	var seen:={}
	var strokes:={}
	var prev:Dictionary=live
	var last:=0
	var t:=0.
	print("KELDEN map ",at," models ",v.models.size())
	while t<LENGTH:
		var dt:=STEP if headless else clampf(root.get_process_delta_time(),.001,STEP)
		# One active second of the film equals one second of game time.
		var tick:=maxf(0.,(t-OPENING)/STEP)
		while last<ceili(tick):
			prev=live.duplicate(true)
			if live.result==null:sim.step(live,STEP,[1,1],scene.battle_nav)
			last+=1
		var b:=sample(prev,live,1.+tick-last)
		scene.game.battle=b
		v.battle=b
		var wide:=t<4. or (t>=19. and t<24.)
		env.fog_depth_begin=62. if wide else 32.
		env.fog_depth_end=93. if wide else 67.
		aim(t,cam,v,b,dt)
		v._process(dt)
		for m in v.markers.values():m.visible=false
		for p in v.animations.values():
			var clip:=str(p.current_animation)
			if not clip.begins_with("duel_"):continue
			strokes[clip]=true
			for opponent in ["foot","rider","giant"]:
				if clip.contains("_"+opponent+"_"):seen[opponent]=true
		await process_frame
		t+=dt
	check(seen.size()==3,"Not all three target classes triggered an orc animation")
	# Routed orcs can still be leaving the field as the camera pulls back.
	var resisting:=0
	for squad in live.squads:
		if squad.team==1:
			for m in squad.men:
				if m.hp>0 and not m.get("routing",false):resisting+=1
	check(live.result!=null or resisting==0,"Encounter still contested at the final shot")
	check(absf(last*STEP-(LENGTH-OPENING))<=STEP,"Replay clock drift")
	print("KELDEN result ",live.result," survivors ",live.squads.map(func(u):return u.menAlive)," profiles ",seen," clips ",strokes.size()," failures ",failures)
	quit(1 if failures>0 else 0)

var focus:=Vector3.ZERO
var last:int=-1
# Each shot follows a formation or a fixed contact point.
# [time, troop or point, elevation of focus, start, end, lens]
var cuts=[
	[0.,Vector2(-87,1),.7,Vector3(-8,26,23),Vector3(-10,16,14),50],
	[4.,5,1.3,Vector3(-9,2,6),Vector3(-5,.8,4),47],
	[9.,0,1.6,Vector3(6,3,-8),Vector3(3,1.2,-8),48],
	[14.,1,1.2,Vector3(6,1.3,-6),Vector3(3,1.2,-6),46],
	[19.,Vector2(-10,0),.35,Vector3(-7,46,26),Vector3(4,38,19),58],
	[24.,0,1.7,Vector3(5,1.8,8),Vector3(2,1.1,7),49],
	[29.,Vector2(-4,-10),1.25,Vector3(4,5,12),Vector3(0,1.7,8),50],
	[34.,3,1.8,Vector3(6,2,6),Vector3(2,1,7),50],
	[39.,2,1.36,Vector3(-6,1.6,4),Vector3(-5,1.1,1),47],
	[44.,Vector2(-8,4),1.25,Vector3(3,2,-8),Vector3(1,.9,-6),45],
	[49.,Vector2(-3,-10),1.42,Vector3(-5,1.4,-7),Vector3(-1,1,-7),45],
	[54.,Vector2(-6,0),.5,Vector3(-7,26,11),Vector3(1,21,6),51],
	[59.,Vector2(-8,8),1.5,Vector3(4,2,8),Vector3(0,1.4,6),48],
	[64.,Vector2(-3,-10),1.44,Vector3(4,2,-7),Vector3(6,1,-3),46],
	[69.,Vector2(-7,5),1.15,Vector3(7,2,0),Vector3(6,1.1,3),47],
	[74.,Vector2(-6,4),.84,Vector3(-7,14,-5),Vector3(3,11,-5),49],
	[79.,Vector2(-4,-10),1.3,Vector3(-6,2,-4),Vector3(-4,1,-6),46],
	[84.,Vector2(-7,7),1.37,Vector3(7,1.1,5),Vector3(4,1.9,6),49],
	[89.,Vector2(-5,0),.5,Vector3(1,27,6),Vector3(4,25,11),54],
	[94.,0,1.4,Vector3(4,2,8),Vector3(-1,1.4,8),49],
	[99.,4,1.3,Vector3(8,2,-6),Vector3(5,1.6,-7),48],
	[104.,0,1.25,Vector3(-7,3,5),Vector3(-6,2,2),51],
	[109.,4,1.2,Vector3(-3,12,10),Vector3(0,18,8),55],
	[114.,Vector2(-10,6),.5,Vector3(-5,12,13),Vector3(6,31,24),50]]
func aim(t,cam,v,b,dt):
	var index=0
	for i in cuts.size():
		if cuts[i][0]<=t:index=i
	var cut=cuts[index]
	var pct=clampf((t-cut[0])/((cuts[index+1][0] if index+1<cuts.size() else 120.)-cut[0]),0,1)
	var loc=cut[1]
	if loc is int:
		var unit=b.squads[loc]
		loc=Vector2(unit.x,unit.z)
	var goal=Vector3(loc.x,v.ground(loc.x,loc.y)+cut[2],loc.y)
	focus=goal if last!=index else focus.lerp(goal,1.-pow(.68,dt*24.))
	last=index
	var delta=cut[3].lerp(cut[4],pct)
	cam.fov=cut[5]
	cam.position=focus+delta
	cam.position.y=max(cam.position.y,v.ground(cam.position.x,cam.position.z)+.68)
	cam.look_at(focus)
