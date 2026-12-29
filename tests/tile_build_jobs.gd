extends SceneTree
# Finish, reuse and retire a tile while the next house is being prepared.
# No real meshes or worker timing are needed to force each handoff.
class View extends "res://scripts/detail_view.gd":
	var latest:Node3D
	var cancel:=false
	func create_designed_building(_type:String,_age:int,_design:Dictionary={},_tier:=1,_variation:=0,_inland_coast:=false,_for_footprint:=false)->Node3D:
		latest=Node3D.new()
		if cancel:
			release_house_batch()
			made_hall={}
		return latest

var checks:=0
var failures:=0
func check(condition:bool,what:String)->void:
	checks+=1
	if not condition:
		push_error(what)
		failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var view:=View.new()
	var house:={"type":"house","x":2.,"z":1.}
	var batch:=view.pending_houses
	view.make_house(batch,0,house,{},1)
	var used:=view.latest
	batch[0]=null
	view.add_child(used)
	view.make_house(batch,1,house,{},1)
	var unused:=view.latest
	view.release_house_batch()
	check(is_instance_valid(used) and used.get_parent()==view,"Installed model remains in scene")
	check(not is_instance_valid(unused),"Reusing a house frees the unused replacement")
	view.latest=null
	view.make_house(batch,2,house,{},1)
	check(view.latest==null,"Superseded work does not start")
	view.cancel=true
	view.make_house(view.pending_houses,3,house,{},1)
	check(not is_instance_valid(view.latest),"Late house is released")
	view.made_hall={"asked":1}
	view.make_hall(view.made_hall,1,{},0.,0.)
	check(not is_instance_valid(view.latest),"Late hall is released")
	view.cancel=false
	view.made_hall={"asked":2}
	view.make_hall(view.made_hall,1,{},0.,0.)
	var hall:=view.latest
	view.make_house(view.pending_houses,4,house,{},1)
	var queued:=view.latest
	check(is_instance_valid(queued) and is_instance_valid(hall),"Two models wait for the next frame")
	view.free()
	check(not is_instance_valid(queued) and not is_instance_valid(hall) and not is_instance_valid(used),"Retiring tile frees both pending and installed models")
	print("TILE_BUILD_JOBS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
