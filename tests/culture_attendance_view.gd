extends SceneTree
# Target the exact normal resident-view and motion classes; economy loads and
# venue/actor positions come from real simulation, not a row of staged models.
const R=preload("res://scripts/settlement_residents.gd")
const C=preload("res://scripts/city_culture.gd")
const V=preload("res://scripts/village_life.gd")
const E=preload("res://scripts/economy_rules.gd")
const Clips=preload("res://scripts/human_clips.gd")
class Client extends Node:
	var game:Dictionary
	var city_runtimes:={}
	var paused:=false
	var simulation_paused:=false
	var menu_open:=false
	var detail_mode:=true
	var city_created:=true
	var settler_mode:=false
	var player:=Vector2i(3,4)
	var city_nav
class TerrainStub extends Node3D:
	var people_spacing=preload("res://scripts/person_spacing.gd").new()
	var worker_models:={}
	var builder_people:=[]
	func step_support(_x:float,_z:float,_y:float)->float:return 0.3
func b(kind:String,x:float,z:float,staff:=0.)->Dictionary:
	return {"type":kind,"team":0,"x":x,"z":z,"hp":100.,"ready":true,"assigned":staff,"efficiency":staff}
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var failures:=0
	for age in [0,1,2]:failures+=check_age(age)
	quit(1 if failures else 0)

# A listener can lean or talk on a bench. Check both the chosen routine
# and the rendered pelvis height, relative to each adult or child's stature.
func seated_pose(actor:Dictionary,ground:bool)->bool:
	var routine:=Clips.routine("sit" if ground else "bench",actor.figure.has_meta("human_child"))
	if not routine.any(func(step:Array)->bool:return step[0]==actor.motion.current_clip):return false
	var skeleton:=V.Humans.Rig.find_skeleton(actor.figure)
	var hips:int=V.Humans.Rig.of(skeleton).index["hips"]
	var upright:float=skeleton.to_global(skeleton.get_bone_global_rest(hips).origin).y-actor.root.global_position.y
	var posed:float=skeleton.to_global(skeleton.get_bone_global_pose(hips).origin).y-actor.root.global_position.y
	return posed>0.0 and posed<upright*.35 if ground else posed>upright*.35 and posed<upright*.8

func check_age(age:int)->int:
	var kind:="story_circle" if age<2 else "theater"
	var e:=E.initial_state(3141,"tectonic",1)
	var bs:=[b("hall",0.,0.),b("house",-20.,8.),b("house",-11.,-12.),b("market",-15.,24.,1.),b(kind,16.,16.,1.),b("farm",15.,-14.,1.)]
	e.buildings=bs;e.realms[0].pop=18.;e.realms[0].resources={"bread":110.,"gold":80.}
	var city:={"team":0,"id":1,"name":"Ukuvere","c":3,"r":4,"foundedAt":0.,"economy":e}
	var h:=Client.new();root.add_child(h)
	var detail:=TerrainStub.new();h.add_child(detail)
	var sim:=R.new()
	var nav:=R.Navigation.new(-45,-42,91,88,func(_x,_z):return true)
	nav.rebuild(bs,[])
	h.city_nav=nav
	h.game={"cities":[city],"landmarks":[],"raidsV276":[],"units":[],"time":330.,"ages":[age]}
	var life:=R.prepare(city,330.,age)
	for p:Dictionary in life.people:p.phase=0.
	C.remember(city,"founding",0.);C.host_fair(city,bs,age,330.,{})
	if not C.perform(city,bs,"founding").is_empty():
		h.free();return 1
	for t in range(330,393,2):
		h.game.time=float(t)
		sim.update_site(h.game,city,float(t),true,{"nav":nav})
		C.tick(city,bs,2.,float(t),Callable(),Callable(),0)
	var v:=V.new();detail.add_child(v)
	v.setup(h,"city:1",Vector2i(3,4),[],0,false)
	# A shift can begin while a saved homeward trip from a previous fair
	# still exists. One ID in two priorities must never create two bodies.
	if not life.has("cultureStorytellerV1"):
		push_error("No performing employee in age %d"%age)
		h.free();return 1
	var lead:Dictionary=life.cultureStorytellerV1
	life.cultureReturnV1={str(lead.id):{"index":lead.index,"start":391.,"end":480.}}
	v.refresh_people()
	for i in 30:
		h.game.time+=.1
		v._process(.1)
	var bad:=0;var real_bodies:=0;var seen:={};var seated:=0;var market:=0;var host_ok:=false
	for a:Dictionary in v.actors:
		if V.Humans.is_real(a.figure):real_bodies+=1
		if seen.has(a.resident):bad+=1
		seen[a.resident]=true
		if a.activity=="performance" and a.root.visible and a.motion.state_action==("sit" if age==0 else "bench") and a.motion.look_point!=null:
			var seat:=R.Attendance.Layout.listener_position(life.cultureGuestsV1[str(a.resident)].seat,age)
			var expected:=Vector3(16.+seat.x,.3+seat.y,16.+seat.z)
			if a.root.position.distance_to(expected)<.02 and seated_pose(a,age==0):seated+=1
		if a.activity=="fair" and a.root.visible and a.motion.state_action=="talk":market+=1
		if a.resident==int(life.cultureStorytellerV1.id):
			print("PRESENTER activity=",a.activity," pose=",a.motion.state_action," clip=",a.motion.current_clip," facing=",a.motion.look_point)
			var on_stage:bool=a.root.position.distance_to(Vector3(16.,.3,16.)+R.Attendance.Layout.performer_position(age))<.02
			host_ok=on_stage and a.activity=="work" and a.root.visible and a.motion.state_action=="talk" and a.motion.look_point!=null
	if v.actors.size()>12 or real_bodies!=v.actors.size() or seated!=5 or market!=5 or not host_ok:bad+=1
	print("NATIVE_EVENT_ACTORS age=",age," slots=",v.actors.size()," seated=",seated," market=",market," genuine humanoids=",real_bodies," individual ids=",seen.size()," failures=",bad)
	h.free();return bad
