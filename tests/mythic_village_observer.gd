extends SceneTree
## godot --headless -s res://tests/mythic_village_observer.gd
## Exercise the camera independently from world generation and rendering.
const Observer=preload("res://scripts/mythic_village_observer.gd")

class Host extends Node:
	var camera:=Camera3D.new()
	var camera_target:=Vector3(3.,0.,6.)
	var zoom:=29.
	var detail_mode:=true
	var battle_view:Node
	var paused:=false
	var simulation_paused:=false

	func update_camera()->void:
		camera.position=camera_target+Vector3.UP*zoom

class World extends Node:
	var models:Array=[]
	var known:=false

	func seen(_site:Dictionary)->bool:
		return known

var host:=Host.new()
var world:=World.new()
var observer:=Observer.new()
var site:={"kind":"orc","id":13,"members":[{"hp":4.},{"hp":2.},{"hp":3.}]}
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func person(index:int)->Node3D:
	var model:=Node3D.new()
	host.add_child(model)
	model.position=Vector3(float(index)*6.,1.,-8.)
	model.set_meta("motion_started",true)
	model.set_meta("kind","orc")
	model.set_meta("clip","water_walk")
	model.set_meta("actor",{"raid":false,"site":site,"member":index,"record":{}})
	world.models.append(weakref(model))
	return model

func run()->void:
	root.add_child(host)
	host.add_child(world)
	host.add_child(host.camera)
	observer.row=HBoxContainer.new()
	observer.leave=Button.new()
	observer.watch=Button.new()
	host.add_child(observer.row)
	observer.row.add_child(observer.watch)
	observer.row.add_child(observer.leave)
	var first:=person(0)
	var sleeper:=person(1)
	sleeper.set_meta("tent_sleepers",[])
	var last:=person(2)
	var obsolete:=person(4)
	check(not Observer.available(obsolete,13),"Stale model survived roster change")
	obsolete.free()
	check(not Observer.available(first,15),"Wrong settlement")
	check(not Observer.available(sleeper,13),"Hidden sleeper is selectable")
	last.get_meta("actor").raid=true
	check(not Observer.available(last,13),"Raid actor treated as a villager")
	last.get_meta("actor").raid=false
	observer.refresh(host,world,site)
	observer.choose(host,world,site)
	check(not observer.row.visible and observer.watched==null,"Unseen village exposed")
	world.known=true
	host.detail_mode=false
	observer.refresh(host,world,site)
	observer.choose(host,world,site)
	check(not observer.row.visible and observer.watched==null,"Follow active on world map")
	host.detail_mode=true
	TranslationServer.set_locale("et")
	observer.refresh(host,world,site)
	check(observer.row.visible and observer.watch.text=="Vaata külaelu","Missing localized watch action")
	for caption:String in Observer.LABELS.values():
		check(TranslationServer.translate(caption)!=caption,"Missing translation for "+caption)
	var target:=host.camera_target
	var zoom:=host.zoom
	observer.choose(host,world,site)
	check(observer.watched.get_ref()==first and observer.watch.text=="Läheb vee järele","Watch first resident")
	first.set_meta("loaded",true)
	observer.refresh(host,world,site)
	check(observer.watch.text=="Kannab vett","Missing full bucket caption")
	observer.choose(host,world,site)
	check(observer.watched.get_ref()==last,"Cycle past sleeper")
	observer.choose(host,world,site)
	check(observer.watched.get_ref()==first,"Cycle to first")
	var initial:=host.camera.global_transform
	for pause_flag:String in ["paused","simulation_paused"]:
		host.set(pause_flag,true)
		first.position.x+=1.
		observer.update(host,world,13,.4)
		check(host.camera.global_transform.is_equal_approx(initial),"Drift with "+pause_flag)
		host.set(pause_flag,false)
	first.set_meta("clip","chop")
	var start:=observer.framing.y
	observer.update(host,world,13,.05)
	check(host.camera_target.x>0. and host.camera_target.x<first.position.x,"Pan failed to ease")
	check(observer.framing.y>start and observer.framing.y<Observer.shot(first).y,"Framing snapped")
	observer.stop(host)
	check(host.camera_target==target and host.zoom==zoom and not observer.leave.visible,"Close did not restore camera")
	observer.choose(host,world,site)
	var panned:=host.camera_target+Vector3.RIGHT
	host.camera_target=panned
	observer.update(host,world,13,.01)
	check(observer.watched==null and host.camera_target==panned and host.zoom==zoom,"Manual pan overridden")
	observer.choose(host,world,site)
	host.zoom=20.
	observer.update(host,world,13,.01)
	check(observer.watched==null and host.zoom==20.,"Manual zoom overridden")
	observer.choose(host,world,site)
	world.known=false
	observer.update(host,world,13,.01)
	check(observer.watched==null,"Lost visibility but kept following")
	world.known=true
	observer.choose(host,world,site)
	site.members[0].hp=0.
	observer.update(host,world,13,.01)
	check(observer.watched==null,"Dead resident still followed")
	observer.choose(host,world,site)
	check(observer.watched.get_ref()==last,"Live resident not selected")
	last.free()
	observer.update(host,world,13,.01)
	check(observer.watched==null,"Unloaded actor retained")
	observer.refresh(host,world,site)
	check(not observer.row.visible,"Empty site still selectable")
	host.free()
	print("VILLAGE_OBSERVER checks=",checks," failures=",failures)
	quit(1 if failures else 0)
