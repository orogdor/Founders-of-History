extends SceneTree
## Speeds are in horizontal world metres per active second.
const Field=preload("res://tests/kelden_formation.gd")
const Sim=Field.Sim
const Fighter=preload("res://scripts/folk_battle_view.gd")
const Manners=preload("res://scripts/folk_manners.gd")
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	if ok:return
	failures+=1
	push_error(message)

func sample(fps:int)->Array:
	var b:=Field.make({"c":24,"r":121})
	var sim:=Sim.new()
	var dt:=1./fps
	var lengths:=[0.,0.,0.,0.,0.]
	var before:Dictionary={}
	for k in 4*fps:
		sim.step(b,dt,[1,1])
		for i in lengths.size():
			var u:Dictionary=b.squads[i]
			for m in u.men:
				var pos:=Vector2(m.x,m.z)
				if k>=fps:lengths[i]+=pos.distance_to(before[m.id])/(3.*u.men.size())
				before[m.id]=pos
	check(absf(b.elapsed-4.*Sim.COMBAT_RATE)<.00001,"Cooldown clock changed")
	var saved:=JSON.stringify(b)
	sim.step(b,0.,[1,1])
	check(JSON.stringify(b)==saved,"Paused step moved troops")
	print("m/s at ",fps," fps ",lengths)
	return lengths

func test_gait(kind:String)->void:
	var unit:=Field.Combat.band(kind,3,1,1,4)
	var figure:=Fighter.fighter(unit,1,37)
	root.add_child(figure)
	var player:AnimationPlayer=figure.get_meta("player")
	var m:={"index":1,"moving":true}
	for speed:float in [.93,1.52,3.2,3.55]:
		Fighter.animate(figure,m,1.,false,false,false,speed)
		var action:="walk" if speed<2. else "run"
		check(figure.get_meta("pose_stamp")==action,kind+" chose wrong gait")
		check(absf(player.speed_scale*Manners.gait(kind,action,true)-speed)<.0001,kind+" pace mismatch")
	Fighter.animate(figure,m,1.,false,true,false,0.)
	check(player.speed_scale==0.,kind+" runs in pause")
	Fighter.animate(figure,m,1.,false,false,false,0.)
	check(figure.get_meta("pose_stamp")=="brace",kind+" runs in place")
	figure.free()

func run()->void:
	var expected:=[4.3,2.5,3.,3.024,3.304]
	for fps in [15,30,60]:
		var speed:=sample(fps)
		for i in speed.size():
			check(absf(speed[i]-expected[i])<.17,"Travel speed at %d fps for group %d"%[fps,i])
	for kind in ["orc","troll"]:test_gait(kind)
	var knight:={"kind":"knight","formation":"charge"}
	var charging:=Sim.Tactics.tactical_stats(Sim.DATA.data.troops.knight,knight)
	check(charging.speed>7. and charging.speed<9.,"No gallop on charge")
	var view:=preload("res://scripts/battle_view.gd").new()
	view.face_dt=.05
	view.measure_motion("1",{"x":0.,"z":0.})
	view.measure_motion("1",{"x":.2,"z":0.})
	check(is_equal_approx(view.ground_speed("1"),4.),"Travel measured from model instead of simulation")
	view.measure_motion("1",{"x":30.,"z":0.})
	check(view.ground_speed("1")==0.,"Redeployment counted as running")
	# 10 Hz simulation of a very large group, rendered at 60 Hz. A pause
	# halfway through must not consume the rest of the visual step.
	view.motion_remaining=.1
	var target:={"x":30.4,"z":0.}
	for k in 6:
		if k==3:
			view.face_dt=0.
			check(absf(view.measure_motion("1",target).x-30.2)<.00001,"Motion continued during pause")
		view.face_dt=1./60.
		var at:=view.measure_motion("1",target)
		check(absf(view.ground_speed("1")-4.)<.001,"Batched motion stutter")
		check(absf(at.x-(30.+.4*(k+1)/6.))<.00001,"Wrong intermediate position")
		view.motion_remaining=maxf(0.,view.motion_remaining-view.face_dt)
	check(is_equal_approx(target.x,30.4),"Presentation moved a simulation unit")
	view.free()
	print("BATTLE_SPEED failures=",failures)
	quit(1 if failures>0 else 0)
