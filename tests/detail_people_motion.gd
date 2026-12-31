extends SceneTree
# godot --headless --script res://tests/detail_people_motion.gd
# Drive the actual model, spacing and pose code against a stepped economy.
class Street extends "res://scripts/detail_view.gd":
	func display_height(_x:float,_z:float)->float:return 0.
	func step_support(_x:float,_z:float,_previous:float)->float:return 0.

var failures:=0
var visibility_events:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)

func run()->void:
	for hz in [30,60,120]:
		walk(hz)
	builders()
	workshop()
	cargo()
	field_shift()
	narrow_lane()
	print("DETAIL_PEOPLE failures=",failures)
	quit(int(failures>0))

func walk(hz:int)->void:
	var street:=Street.new()
	root.add_child(street)
	var actor:={"kind":"lumber","x":0.0,"z":0.0,"heading":0.0,"moving":true}
	var other:={"kind":"hunter","x":8.0,"z":0.0}
	var city:={"c":0,"r":0,"world":{"workers":{"one":other,"two":actor}},"economy":{"cargo":[],"buildings":[]}}
	street.sim_step=.1
	street.update_workers(city,0.,1)
	var body:Node3D=street.worker_models.two
	visibility_events=0
	body.visibility_changed.connect(func():visibility_events+=1)
	var worst:=0.
	var angle_error:=0.
	var last:=body.position
	for frame in range(1,2*hz+1):
		var now:=float(frame)/hz
		actor.heading=PI*.5
		actor.x=floorf(now*10.)*.2
		# Pass a neighbour and then return to the original track.
		if frame==hz:other.x=2.
		if frame==hz*3/2:other.x=8.
		street.update_workers(city,now,1)
		if frame==hz/2:angle_error=absf(angle_difference(body.rotation.y,PI*.5))
		worst=maxf(worst,body.position.distance_to(last)*hz)
		last=body.position
	print("WALK hz=",hz," yaw_error_deg=",rad_to_deg(angle_error)," peak_mps=",worst," visibility_events=",visibility_events)
	check(angle_error<deg_to_rad(3.),"Face the direction of travel within half a second at %d Hz"%hz)
	check(worst<5.,"No instantaneous sidestep at %d Hz"%hz)
	check(visibility_events==0,"A steady worker stays visible between frames")
	actor.moving=false
	actor.working=true
	actor.action="chop"
	street.update_workers(city,2.+1./hz,1)
	check(street.worker_motions.two.state_moving,"Keep stepping on the final approach")
	street.update_workers(city,2.4,1)
	street.update_workers(city,2.5,1)
	check(not street.worker_motions.two.state_moving,"Plant the feet to work after arriving")
	actor.offDuty=true
	street.update_workers(city,2.6,1)
	check(not body.visible,"An off-duty worker leaves the scene")
	actor.offDuty=false
	street.update_workers(city,2.7,1)
	check(body.visible,"A worker returning to duty is visible")
	city.world.workers.erase("two")
	street.update_workers(city,2.8,1)
	check(not body.visible or body.is_queued_for_deletion(),"No missing worker stays in the scene")
	street.free()

func builders()->void:
	var street:=Street.new()
	root.add_child(street)
	var a:={"x":0.,"z":1.,"workerKey":"builder:12:0","moving":true}
	var b:={"x":8.,"z":1.,"workerKey":"builder:12:1","moving":true}
	var city:={"c":0,"r":0,"builderAgents":[a,b]}
	street.update_builder(city,1.,1)
	var body:Node3D=street.builder_people[1]
	var gait:HumanMotion=street.builder_motions[1]
	city.builderAgents=[b]
	street.update_builder(city,1.05,1)
	check(street.builder_person==body and street.builder_motions[0]==gait,"Crossing into another district preserves the crew that stays behind")
	city.builderAgents=[a,b]
	street.newcomers=0
	street.update_builder(city,1.1,1)
	check(street.builder_person==body and body.visible,"One queued newcomer must not make an active builder vanish")
	street.newcomers=1
	street.update_builder(city,1.15,1)
	check(street.builder_people.size()==2 and street.builder_people[1]==body,"Returning builders keep the others in place")
	b.moving=false
	b.working=true
	b.action="build"
	preload("res://scripts/builder_sim.gd").face_site(b,{"x":8.,"z":-3.})
	street.update_builder(city,1.20,1)
	check(gait.current_action!="build","Turn towards the site before swinging the hammer")
	for frame in 20:street.update_builder(city,1.25+frame*.05,1)
	check(gait.current_action=="build" and absf(angle_difference(body.rotation.y,PI))<.01,"Resume building after the turn")
	# A stationary simulation target at a door still causes a visible
	# sidestep. The animation must cover that step before starting work.
	var nav:=LocalNavigation.new(-112,-97,225,195,func(_x,_z):return true)
	var plans=preload("res://scripts/building_proportions.gd")
	var hall:={"type":"hall","x":0.,"z":0.,"team":0,"hp":100.,"ready":true,"houseDesignV354":plans.fresh("hall",0)}
	city.world={"workers":{}}
	city.economy={"cargo":[],"buildings":[hall]}
	nav.rebuild([hall],[])
	var worker:={"x":0.,"z":9.,"workerKey":"builder:12:3","moving":true}
	city.builderAgents=[worker]
	street.newcomers=1
	street.update_workers(city,3.,1,nav,city)
	worker.moving=false
	worker.working=true
	worker.action="build"
	preload("res://scripts/builder_sim.gd").face_site(worker,hall)
	street.update_workers(city,3.05,1,nav,city)
	var stepper:HumanMotion=street.builder_motions[0]
	check(absf(street.builder_person.position.x)>.02 and stepper.state_moving and stepper.current_action!="build","Step away from the door before working")
	for frame in 44:street.update_workers(city,3.10+frame*.05,1,nav,city)
	check(not stepper.state_moving and stepper.current_action=="build","Plant feet when clear of the doorway")
	street.free()

func workshop()->void:
	var street:=Street.new()
	root.add_child(street)
	var worker:={"x":1.,"z":2.,"kind":"saw","working":true}
	var building:={"type":"saw","ready":true,"hp":100,"assigned":1,"efficiency":1.}
	var city:={"c":0,"r":0,"world":{"workers":{"job:0":worker}},"economy":{"cargo":[],"buildings":[building]}}
	street.update_workers(city,1.,1)
	var body:Node3D=street.worker_models["job:0"]
	check(street.workshop_stages.has("job:0"),"A bench is installed for the active job")
	worker.kind="weaver"
	building.type="weaver"
	street.update_workers(city,1.05,1)
	var next:Node3D=street.worker_models["job:0"]
	check(body.is_queued_for_deletion() and next.get_meta("job_kind")=="weaver","Reusing a job index replaces the old tool and clothing")
	check(street.workshop_stages.has("job:0") and street.workshop_stages["job:0"].get_meta("role")=="weave","Retire the saw before installing the loom")
	street.free()

func cargo()->void:
	var street:=Street.new()
	root.add_child(street)
	var shipments:=[]
	for good in ["wood","water","berries","grain"]:
		shipments.append({"key":good,"portCargoId":shipments.size(),"x":shipments.size()*2.,"z":0.,"moving":true})
	shipments.append({"key":"grain","x":10.,"z":0.})
	shipments.append(shipments.back().duplicate())
	var city:={"c":0,"r":0,"world":{"workers":{}},"economy":{"cargo":shipments,"buildings":[]}}
	var props:=["wood","jug","basket","sack"]
	for age in [0,1,2,3]:
		street.update_workers(city,2.+age*.1,age)
		check(street.worker_models.size()==6,"Identical loads without ids still have distinct carriers")
		for i in props.size():
			var person:Node3D=street.worker_models["cargo:"+str(i)]
			check(not person.has_meta("job_tool"),"No shovel in the hand supporting the load")
			var load_node:Node3D=person.get_meta("job_load")
			check(load_node.visible and load_node.scene_file_path.ends_with("load_"+props[i]+".glb"),"Show the correct cargo for "+shipments[i].key)
	shipments.clear()
	street.update_workers(city,2.4,3)
	check(street.worker_models.is_empty() and street.worker_motions.is_empty(),"Unload and release completed shipments")
	street.free()

func field_shift()->void:
	var street:=Street.new()
	root.add_child(street)
	street.sim_step=.1
	var hand:={"kind":"farm","building":0,"x":1.,"z":2.,"working":true,"action":"farm","visible":true}
	var city:={"c":0,"r":0,"world":{"workers":{"farm:0:0":hand}},"economy":{"cargo":[],"buildings":[]}}
	for frame in 6:street.update_workers(city,frame/60.,1)
	hand.visible=false
	street.update_workers(city,.1,1)
	check(street.worker_models.is_empty(),"A one-tick assignment should not flash a farmer onto the field")
	hand.visible=true
	for frame in 18:street.update_workers(city,.2+frame/60.,1)
	check(street.worker_models.has("farm:0:0") and street.worker_models["farm:0:0"].visible,"A sustained farm shift is shown")
	hand.offDuty=true
	street.update_workers(city,.6,1)
	check(not street.worker_models["farm:0:0"].visible,"Farmers leave at the end of the shift")
	street.free()

class Corner extends RefCounted:
	func is_open(x:float,z:float)->bool:return x<=0. or z<=.05
	func clear_line(_a:Dictionary,b:Dictionary)->bool:return is_open(b.x,b.z)

func narrow_lane()->void:
	var street:=Street.new()
	root.add_child(street)
	var nav:=Corner.new()
	var person:=Node3D.new()
	street.add_child(person)
	# The old passing lane ends at a corner beside the doorway.
	var last:=Vector2(-.01,.8)
	person.set_meta("standing_position",last)
	person.set_meta("standing_shown",Vector2(0.,.8))
	person.set_meta("standing_offset",Vector2(0.,.8))
	person.set_meta("standing_at",1.)
	var peak:=0.
	var valid:=true
	for frame in range(1,31):
		street.people_spacing.cells.clear()
		var shown:=street.place_visible_person(person,Vector2(.05,0.),"cargo:0",nav,1.+frame/60.)
		peak=maxf(peak,last.distance_to(shown))
		valid=valid and nav.is_open(shown.x,shown.y)
		last=shown
	check(valid and peak<.12,"Leaving a blocked side lane neither crosses the wall nor jumps to a new lane")
	check(last.distance_to(Vector2(.05,0.))<.01,"Carrier reaches the opening after rounding the corner")
	street.free()
