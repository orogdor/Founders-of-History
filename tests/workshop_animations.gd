extends SceneTree
## Focused integration: real economy tick -> arrived worker -> native detail
## view -> workshop prop. The render path must never change economic state.
const View=preload("res://scripts/detail_view.gd")
const Workshop=preload("res://scripts/workshop_motion.gd")
const Lumber=preload("res://scripts/lumber_production.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Clips=preload("res://scripts/human_clips.gd")
class FlatDetail extends "res://scripts/detail_view.gd":
	func display_height(_x: float,_z: float) -> float:
		return 0.0
	func step_support(_x: float,_z: float,_previous: float) -> float:
		return 0.0

var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(result: bool, info: String)->void:
	if not result:
		failures+=1
		push_error(info)
func building(type: String,x: int,z: int) -> Dictionary:
	return {"type":type,"x":x,"z":z,"team":0,"hp":350.,"ready":true,"assigned":2.,"efficiency":1.,"timer":0.}
func run()->void:
	var economy:=Econ.initial_state(31,"tectonic",1)
	economy.buildings=[building("hall",0,15),building("saw",-22,-12),building("mason",-7,-12),building("weaver",7,-12),building("pottery_kiln",22,-12)]
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":economy,"world":{"resources":[],"workers":{},"revision":0}}
	var game:={"ages":[1],"research":[{"known":[]}],"time":23.,"cities":[city]}
	var stock: Dictionary=economy.realms[0].resources
	stock.wood=55.;stock.stone=50.;stock.flax=52.;stock.clay=49.
	var nav:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	var production:=Lumber.new()
	# Seed existing workers at the actual real service doors. The ordinary
	# production step is responsible for work flags, action and timers.
	for i in range(1,5):
		var b: Dictionary=economy.buildings[i]
		var at:=Nav.door(b)
		city.world.workers["job:"+str(i)]={"kind":b.type,"team":0,"x":roundf(at.x),"z":roundf(at.z)}
	production.tick(game,city,nav,.20,[])
	var expected:=["saw","dress_stone","weave","pottery"]
	for i in range(1,5):
		var worker: Dictionary=city.world.workers["job:"+str(i)]
		check(worker.get("working",false) and worker.get("action","")==expected[i-1],"Real producer starts expected workshop animation: "+str(i))
		check(float(economy.buildings[i].timer)>0.0,"Motion is paired with an advancing real recipe timer.")
	var before:=JSON.stringify(city)
	var view:=FlatDetail.new()
	root.add_child(view)
	view.update_workers(city,23.2,1,nav)
	check(view.workshop_stages.size()==4,"Four ready producers use the real detail workers (no duplicate population).")
	for key: String in view.workshop_stages:
		var stage: Node3D=view.workshop_stages[key]
		check(stage.has_node("Bench") and stage.has_node("Moving"),"Workshop prop is visible in the native detail tree.")
		var role: String=stage.get_meta("role")
		var item:=stage.get_node("Moving") as Node3D
		Workshop.pose(stage,24.,.62,true)
		var a:=item.transform
		Workshop.pose(stage,24.,.62,true)
		check(item.transform.is_equal_approx(a),"An unchanged simulation clock produces the same pose.")
		Workshop.pose(stage,24.3,.73,true)
		check(not item.transform.is_equal_approx(a),"Active prop visibly changes pose: "+role)
	check(JSON.stringify(city)==before,"Rendering and animation do not write to city, outputs, or saved worker state.")
	check(Clips.activity_pose("weave",.2).poses!=Clips.activity_pose("weave",.6).poses,"Weaver has a distinct time-varying human pose.")
	check(Clips.activity_pose("dress_stone",.37).poses!=Clips.activity_pose("dress_stone",.62).poses,"Mason has a distinct impact human pose.")
	stock.wood=0.
	economy.buildings[2].assigned=0.
	economy.buildings[3].fixtureOutput=0.
	economy.buildings[4].disabled=true
	game.time=23.4
	production.tick(game,city,nav,.20,[])
	view.update_workers(city,23.4,1,nav)
	for i in range(1,5):
		var key:="job:"+str(i)
		var worker: Dictionary=city.world.workers[key]
		check(not worker.get("working",false),"Blocked/unassigned/unusable/disabled work is not animated.")
		if view.workshop_stages.has(key):
			check(not view.workshop_stages[key].get_meta("working",false),"Existing prop stops when work ends.")
	view.queue_free()
	await process_frame
	print("WORKSHOP_ANIMATIONS failures=",failures)
	quit(failures)
