extends SceneTree
# godot --headless --path . -s res://tests/resident_animation.gd
# Real resident view, navigation, wardrobe, skeleton and motion clips on level ground.
const View=preload("res://scripts/village_life.gd")
const Navigation=preload("res://scripts/local_navigation.gd")

class Client extends Node:
	var game:Dictionary={"time":60.,"ages":[0],"peaceUntilV276":1200.}
	var city_runtimes:={}
	var city_created:=true
	var player:=Vector2i.ZERO
	var settler_mode:=false
	var city_nav
	var paused:=false
	var simulation_paused:=false
	var menu_open:=false
	var detail_mode:=true

class Ground extends Node3D:
	var people_spacing=preload("res://scripts/person_spacing.gd").new()
	var worker_models:={}
	var builder_people:=[]
	func step_support(_x:float,_z:float,_y:float)->float:return 1.

var failures:=0
var checks:=0
var host:Client
var view:View

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func resident(id:int,x:float,z:float,to:Vector2)->Dictionary:
	return {"id":id,"x":x,"z":z,"at":60.,"home":[x,z],"job":[to.x,to.y],
		"jobKind":"study","activity":"home","phase":0.,"adultAt":-1.}

func start(people:Array,nav:Variant=null)->void:
	host=Client.new();root.add_child(host)
	host.city_nav=nav
	var ground:=Ground.new();host.add_child(ground)
	view=View.new();ground.add_child(view);view.set_process(false)
	view.site={"id":1,"c":0,"r":0,"team":0,"residentLife":{"people":people,"homes":[[0.,0.]],"square":[0.,7.]}}
	view.host=host;view.tile_site=view.site;view.site_id="city:1";view.team=0
	view.heights.resize(81);view.heights.fill(1.)
	view.refresh_people()

func advance(dt:float)->void:
	if not host.paused:host.game.time+=dt
	view._process(dt)

func walk_to_work(hz:int)->void:
	var person:=resident(0,-4.,0.,Vector2(4,0))
	start([person],Navigation.new(-10,-10,21,21,func(_x,_z):return true))
	var actor:Dictionary=view.actors[0]
	check(View.Humans.is_real(actor.figure),"Test requires a real resident model")
	var premature:=0;var stalls:=0
	var dt:=1./hz
	for frame in 5*hz:
		var before:Vector3=actor.root.position
		advance(dt)
		var left:=4.-float(person.x)
		if left>.001:
			if actor.motion.current_action=="study" or person.activity=="work":premature+=1
			if before.distance_to(actor.root.position)<.001:stalls+=1
		if frame==hz:
			host.paused=true
			var stamp:float=actor.motion.last_time
			var stopped:Vector3=actor.root.position
			advance(.25)
			check(actor.motion.last_time==stamp and stopped==actor.root.position,"Pause must freeze the actor and clip")
			host.paused=false
	check(premature==0,"Work must start at the workplace, including on the final approach")
	check(stalls==0,"A clear, straight route cannot stall on grid points")
	check(absf(float(person.x)-4.)<.001 and actor.motion.current_action=="study","Arrived employee takes up their work")
	print("RESIDENT_MOTION hz=",hz," premature=",premature," stalls=",stalls," final_x=",person.x)
	host.free()

func crossing_walkers(hz:int)->void:
	start([resident(0,-3.,0.,Vector2(4,0)),resident(1,3.,0.,Vector2(-4,0))])
	var peak:=0.;var separation:=0.;var closest:=INF
	var other:Dictionary=view.actors[1]
	for frame in 4*hz:
		var before:Vector3=other.root.position
		advance(1./hz)
		peak=maxf(peak,before.distance_to(other.root.position)*hz)
		separation=maxf(separation,absf(other.root.position.z))
		closest=minf(closest,other.root.position.distance_to(view.actors[0].root.position))
	check(peak<=4.2,"A passing neighbour must not move a resident by a whole spacing ring in one frame")
	check(closest>=.74,"Opposing walkers must keep enough space to pass")
	check(other.root.position.distance_to(Vector3(-4,1,0))<.001,"After a pass the walker rejoins the path")
	print("RESIDENT_MOTION hz=",hz," peak_mps=",peak," sidestep_m=",separation," closest_m=",closest)
	host.free()

func goals_and_obstacles()->void:
	var person:=resident(0,0.,0.,Vector2(5,0))
	start([person],Navigation.new(-10,-10,21,21,func(_x,_z):return true))
	advance(.1);advance(.1)
	host.city_nav.revision+=1
	advance(.1)
	check(is_equal_approx(person.x,.63),"Replanning in mid-stride cannot send someone back to the middle of a cell")
	host.free()
	person=resident(0,0.,0.,Vector2(5,0))
	start([person,resident(1,0.,4.,Vector2(5,4))],Navigation.new(-10,-10,21,21,func(_x,_z):return true))
	advance(.1)
	var before:=float(person.x)
	person.job=[-4.,0.]
	advance(.1)
	check(float(person.x)<=before,"Never continue along the old path while a new destination waits for a route")
	host.free()
	person=resident(0,-2.,0.,Vector2(4,0))
	start([person],Navigation.new(-10,-10,21,21,func(x,_z):return x!=0))
	for frame in 6:advance(.1)
	check(is_equal_approx(person.x,-2.) and person.activity=="waiting" and view.actors[0].motion.current_action!="study","An unreachable workshop cannot start a work animation")
	host.free()

func staggered_routes()->void:
	for blocked in [false,true]:
		var person:=resident(0,0.,0.,Vector2(5,0))
		start([person,resident(1,0.,4.,Vector2(5,4))],Navigation.new(-10,-10,21,21,func(_x,_z):return true))
		for i in 3:advance(.05)
		var before:=float(person.x)
		if blocked:host.city_nav.paint(1.,0.,0.,0.,false)
		host.city_nav.revision+=1
		advance(.05)
		if blocked:
			check(is_equal_approx(person.x,before),"A new wall immediately closes the path, even between planning turns")
		else:
			check(is_equal_approx(person.x,before+.105),"Other construction does not freeze walkers while their new routes wait")
		host.free()

func commute_handoff()->void:
	var person:=resident(0,0.,0.,Vector2(135,0))
	start([person])
	var actor:Dictionary=view.actors[0]
	var peak:=0.
	# Two simulation reports, then a different job in the local district.
	# The display is still catching up to the latest shared position.
	for i in 145:
		var before:Vector3=actor.root.position
		if i in [40,80]:
			View.Residents.travel(host.game,view.site,person,Vector2(4.2*(i/40),0),60.+i*.05,[],"walk")
		if i==90:person.job=[12.,0.]
		advance(.05)
		peak=maxf(peak,before.distance_to(actor.root.position)*20.)
	check(peak<=4.2,"A commuter must not jump to the last simulation report on starting a local job")
	check(not actor.has("wayTo") and is_equal_approx(person.x,12.),"Local work takes over the same commuter and closes the old interpolation")
	print("RESIDENT_MOTION commute_peak_mps=",peak)
	host.free()

func raised_seat()->void:
	var person:=resident(0,0.,0.,Vector2.ZERO)
	person.job=[]
	start([person])
	view.site.residentLife.cultureGuestsV1={"0":{"index":0,"start":60.,"end":61.1,"act":"performance","goal":[.1,.1],
		"stage":[0.,-2.5],"center":[0.,0.],"period":2,"rise":.66}}
	var actor:Dictionary=view.actors[0]
	var peak:=0.;var highest:=1.
	# Start on the ground, settle on the back bench, then leave the theatre.
	actor.root.position.y=1.
	for i in 120:
		var before:float=actor.root.position.y
		advance(1./60.)
		peak=maxf(peak,absf(before-actor.root.position.y))
		highest=maxf(highest,actor.root.position.y)
		if i==5:
			var first:Vector3=actor.root.position
			view._process(1./60.)
			check(actor.root.position==first,"Drawing the same tick twice cannot climb an extra step")
	check(peak<.05,"Entering and leaving the theatre cannot cause a vertical jump")
	check(is_equal_approx(highest,1.66) and is_equal_approx(actor.root.position.y,1.),"The raised seat and ground are both reached")
	print("RESIDENT_MOTION seat_peak_metres=",peak)
	host.free()

func roster_change()->void:
	var people:=[]
	for i in 4:people.append(resident(i,0.,i*2.,Vector2(5,i*2.)))
	start(people)
	advance(.1)
	var bodies:={}
	for a:Dictionary in view.actors:bodies[a.resident]=a.figure.get_instance_id()
	people[0].x=140.
	view.refresh_people()
	var kept:=0
	for a:Dictionary in view.actors:
		if bodies[a.resident]==a.figure.get_instance_id():kept+=1
		check(a.resident==people[a.index].id,"The displayed body follows the same resident")
	check(view.actors.size()==3 and kept==3,"Reordering residents preserves the surviving skeletons and their clip clocks")
	people.reverse()
	advance(.1)
	check(view.actors.all(func(a):return a.resident==people[a.index].id and bodies[a.resident]==a.figure.get_instance_id()),"An equal-size roster edit must not give a different resident the old body and trip")
	print("RESIDENT_MOTION retained=",kept,"/3")
	host.free()

func district_handoff()->void:
	for receiver_first in [false,true]:
		var person:=resident(0,110.,0.,Vector2(120.,0.))
		start([person])
		# A departure must hand off before a local replacement fills the slot.
		view.actor_limit=1
		view.site.residentLife.people.append(resident(1,10.,0.,Vector2(12.,0.)))
		var actor:Dictionary=view.actors[0]
		var figure:Node3D=actor.figure
		var second:=Ground.new();host.add_child(second)
		second.position.x=225.
		var neighbor:=View.new();second.add_child(neighbor);neighbor.set_process(false)
		neighbor.host=host;neighbor.site=view.site;neighbor.site_id=view.site_id;neighbor.team=view.team
		neighbor.tile_offset=Vector2(225.,0.);neighbor.site_tile=Vector2i.RIGHT
		neighbor.tile_site={};neighbor.heights=view.heights
		host.city_runtimes={"1:1:0":{"nav":Navigation.new(-112,-10,21,21,func(_x,_z):return true)}}
		neighbor.refresh_people()
		var last:Vector3=actor.root.global_position
		var peak:=0.;var missing:=0
		for i in 145:
			host.game.time+=.05
			if i==39:
				View.Residents.travel(host.game,view.site,person,Vector2(114.2,0),host.game.time,[],"walk")
				view.refresh_at=0.
				neighbor.refresh_at=0. if receiver_first else host.game.time+.9
			if receiver_first:neighbor._process(.05)
			view._process(.05)
			if not receiver_first:neighbor._process(.05)
			var active:Array=(view.actors+neighbor.actors).filter(func(a):return a.resident==0)
			if active.size()!=1 or not active[0].root.visible:
				missing+=1
				continue
			var point:Vector3=active[0].root.global_position
			peak=maxf(peak,last.distance_to(point)*20.)
			last=point
		check(view.actors.size()==1 and view.actors[0].resident==1,"The departure frees the former district slot")
		check(missing==0,"A resident must not vanish or double up at the edge of two visible districts")
		check(neighbor.actors.size()==1 and neighbor.actors[0].figure==figure,"The same rig must walk into the adjacent district in either refresh order")
		check(peak<=4.2 and is_equal_approx(last.x,120.),"A district seam must not cause a several-metre jump")
		print("RESIDENT_MOTION seam_receiver_first=",receiver_first," peak_mps=",peak," missing=",missing)
		host.free()

func worker_handoff()->void:
	var person:=resident(0,0.,0.,Vector2.ZERO)
	person.jobKind="lumber"
	start([person])
	advance(.05)
	var actor:Dictionary=view.actors[0]
	var tool:Node3D=actor.figure.get_meta("job_tool",null)
	check(is_instance_valid(tool) and tool.visible,"A woodcutter uses the axe only at the workplace")
	person.job=[133.,0.]
	advance(.05)
	check(is_instance_valid(tool) and not tool.visible and actor.has("wayTo"),"An outgoing commuter puts away the old tool")
	var model:=Node3D.new()
	var ground:Ground=view.get_parent()
	ground.add_child(model);ground.worker_models["axe"]=model
	# The visible worker is stepping aside. His display and logical
	# positions intentionally differ by one metre.
	model.position=Vector3(2.,1.,1.)
	view.site.world={"workers":{"axe":{"x":2.,"z":0.}}}
	person.job=[4.,0.];person.workTile=[0,0];person.workerKey="axe"
	advance(.05)
	check(not actor.root.visible and actor.get("workFigure")==model and not actor.has("wayTo"),"A worker and its resident are a single person")
	model.hide()
	advance(.05)
	var shift:float=model.position.distance_to(actor.root.position)
	check(actor.root.visible and not actor.has("workFigure") and shift<.22,"A returning resident must start at the last drawn worker position")
	for frame in 35:advance(.05)
	check(actor.root.position.is_equal_approx(Vector3(4.,1.,0.)) and is_instance_valid(tool) and tool.visible,"Completing the walk restores the worker and tool")
	print("RESIDENT_MOTION worker_return_metres=",shift)
	host.free()

func _initialize()->void:
	run.call_deferred()

func run()->void:
	for hz in [15,30,60]:
		walk_to_work(hz)
		crossing_walkers(hz)
	goals_and_obstacles()
	staggered_routes()
	commute_handoff()
	district_handoff()
	worker_handoff()
	raised_seat()
	roster_change()
	print("RESIDENT_ANIMATION checks=",checks," failures=",failures)
	quit(1 if failures else 0)
