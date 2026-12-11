extends SceneTree

const View=preload("res://scripts/port_view.gd")
const Economy=preload("res://scripts/economy_rules.gd")

class FlatBank extends Node3D:
	func display_height(_x:float,_z:float)->float:
		return .35

var passed:=0
var failed:=0

func check(ok:bool,message:String)->void:
	if ok:passed+=1
	else:
		push_error(message)
		failed+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var map:=FlatBank.new()
	root.add_child(map)
	var view:=View.new()
	var dock:={"type":"dock","ready":true,"hp":200.,"assigned":2.,"x":1.,"z":5.,"shoreAngle":PI/2,"unloadStart":100.,"unloadUntil":116.}
	var city:={"id":3,"team":0,"c":7,"r":3,"economy":Economy.initial_state(1,"inland",1)}
	city.economy.buildings=[dock]
	view.update(map,city,100.,1)
	check(view.booths.is_empty() and view.porters.is_empty(),"Bare landing has no office jobs")
	dock.harborOffice=true
	view.update(map,city,100.,1)
	check(view.booths.size()==1 and view.porters.size()==2,"Office and assigned workers appear")
	if not view.porters.is_empty():
		var carrier:Dictionary=view.porters.values()[0]
		var start:Vector3=carrier.model.position
		check(carrier.crate.visible,"A shorebound worker carries freight")
		view.update(map,city,104.,1)
		check(carrier.model.position.x>start.x+7. and is_equal_approx(carrier.model.position.y,.35),"Cargo follows the rotated shore and terrain")
		check(not carrier.crate.visible,"Returning porters carry no crate")
	dock.assigned=1.
	view.update(map,city,106.,1)
	await process_frame
	check(view.porters.size()==1 and map.get_child_count()==2,"Smaller crew releases excess worker instances")
	view.update(map,city,116.,1)
	await process_frame
	check(view.porters.is_empty() and map.get_child_count()==1,"Idle dock keeps just its office")
	city.economy.buildings.clear()
	view.update(map,city,120.,1)
	await process_frame
	check(view.booths.is_empty() and map.get_child_count()==0,"Demolishing the dock removes its office")
	map.queue_free()
	await process_frame
	print("PORT_HANDLING_VIEW passed=%d failed=%d"%[passed,failed])
	quit(1 if failed else 0)
