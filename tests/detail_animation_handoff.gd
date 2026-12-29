extends SceneTree
# Regression checks for passing a worker or a camera between town views.
const District=preload("res://scripts/district_builders.gd")
const Production=preload("res://scripts/lumber_production.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Watch=preload("res://scripts/gate_watch.gd")

class Scene extends "res://scripts/main.gd":
	var calls:=[]
	func _ready()->void:set_process(false)
	func move_people_in(view:Node,_parent:Dictionary,_site:Dictionary,_delta:float)->void:
		calls.append(view.name)

var failures:=0
func _initialize()->void:run.call_deferred()

func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func crew()->void:
	var city:={"id":5,"c":1,"r":3,"team":0,"economy":Econ.initial_state(31,"tectonic",1),"world":{"resources":[],"workers":{},"revision":0}}
	city.economy.buildings=[{"type":"hall","x":0,"z":0,"team":0,"hp":350.,"ready":true}]
	var game:={"ages":[1],"research":[{"known":[]}],"time":23.,"cities":[city]}
	var nav:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	var production:=Production.new()
	var builder:={"c":1,"r":3,"workerKey":"builder:5:0","kind":"builder","x":2.,"z":3.,"working":false,"moving":true,"offDuty":false}
	District.attach(city,builder,func(_at):return city)
	check(is_same(city.world.workers[builder.workerKey],builder),"District lists the actual builder")
	for phase in ["moving","working","offDuty"]:
		for flag in ["moving","working","offDuty"]:builder[flag]=flag==phase
		var expected:=builder.duplicate()
		production.tick(game,city,nav,.1,[])
		check(builder==expected,"Production must preserve construction state: "+phase)

	# When the granary fills, the previously active field workers should
	# rest in place, not appear for a single tick every time a sack sells.
	var farm:={"type":"farm","x":14.,"z":1.,"team":0,"hp":100.,"ready":true,"assigned":1.,"efficiency":1.,"timer":2.}
	city.economy.buildings.append(farm)
	city.economy.buildings.append({"type":"field","x":30.,"z":1.,"team":0,"hp":100.,"ready":true})
	var hand:={"kind":"farm","building":1,"x":21.,"z":1.,"team":0,"working":true,"moving":true,"visible":true}
	city.world.workers["farm:1:0"]=hand
	city.economy.realms[0].resources.grain=99999.
	production.tick(game,city,nav,.1,[])
	check(farm.get("status","")=="Food store full" and farm.timer==2.,"A full granary still stops production")
	check(hand.visible and not hand.moving and not hand.working and hand.x==21.,"Keep assigned field workers at rest while storage is full")
	farm.assigned=0.
	production.tick(game,city,nav,.1,[])
	check(not hand.visible,"A former field worker must leave when reassigned")

func schedule()->void:
	var scene:=Scene.new()
	root.add_child(scene)
	scene.detail_mode=true
	scene.detail_inspection=true
	scene.city_created=true
	var views:=[]
	for name in ["west","centre","east"]:
		var view:=Node3D.new()
		view.name=name
		root.add_child(view)
		views.append(view)
		scene.live_views[view.get_instance_id()]={"view":view,"parent":{},"site":{}}
	scene.detail_root=views[1]
	for cursor in 3:
		scene.live_cursor=cursor
		scene.calls.clear()
		scene.move_visible_people(.016)
		check(scene.calls.front()=="centre" and scene.calls.count("centre")==1,"Focus is always first and updated once")
		check(scene.calls.count("west")==1 and scene.calls.count("east")==1,"No neighbour lost to focus substitution")
	scene.detail_inspection=false
	scene.calls.clear()
	scene.move_visible_people(.016)
	check(not scene.calls.has("centre"),"The player town has a dedicated update")
	for view in views:view.free()
	scene.free()

class GateHost extends Node3D:
	var fpv_walker:={"active":true,"pos":Vector3.ZERO}
	var detail_root:Node3D
	var elapsed:=14.*60. # 22:00
	var game:={}

func gates()->void:
	var host:=GateHost.new()
	root.add_child(host)
	host.detail_root=Node3D.new()
	host.add_child(host.detail_root)
	var town:=preload("res://scripts/detail_view.gd").new()
	host.add_child(town)
	town.position.x=225.
	check(is_equal_approx(town.patrol_delta(1.,.02),.02),"Use the first visible frame for a new patrol")
	check(is_equal_approx(town.patrol_delta(1.08,.02),.08),"Neighbour patrols retain all four frames of movement")
	check(town.patrol_delta(1.08,.02)==0.,"Pausing freezes a patrol")
	check(is_equal_approx(town.patrol_delta(15.,.02),.02),"A long hidden interval must not launch the guard across town")
	var leaves:=preload("res://scripts/gate_leaves.gd").new()
	town.add_child(leaves)
	var watch:=Watch.new()
	town.add_child(watch)
	watch.host=host
	watch.view=town
	watch.gates=[{"at":Vector2.ZERO,"leaves":leaves}]
	watch.tend(true)
	check(leaves.share==0.,"Distant walker at identical tile coordinates must not open the gate")
	host.fpv_walker.pos.x=219.
	host.game.relations={"0:1":{"status":"war"}}
	watch.city.team=1
	watch.tend(true)
	check(leaves.share==0.,"An enemy approaching on foot cannot request entry")
	host.game.relations.clear()
	watch.tend()
	for frame in 30:leaves._process(1./60.)
	var opening:float=leaves.share
	check(opening>0. and opening<1.,"Real approach opens the leaves progressively")
	host.fpv_walker.pos.x=150.
	watch.tend()
	leaves._process(1./60.)
	check(leaves.share>0. and leaves.share<opening,"An interrupted swing reverses without snapping")
	host.free()

func run()->void:
	crew()
	schedule()
	gates()
	print("DETAIL_ANIMATION_HANDOFF failures=",failures)
	quit(int(failures>0))
