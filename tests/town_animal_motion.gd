extends SceneTree
# Test actual animal clips using a deterministic simulation clock.
const Animals=preload("res://scripts/town_animals.gd")
const Motion=preload("res://scripts/animal_motion.gd")
const Beasts=preload("res://scripts/beasts.gd")

class Ground extends Node3D:
	func display_height(_x:float,_z:float)->float:return 0.
	func is_open(_x:float,_z:float)->bool:return true
	func index(_x:float,_z:float)->int:return -1

var checks:=0
var failures:=0
func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func _initialize()->void:run.call_deferred()

func run()->void:
	var slow:=start_and_pause(30)
	var fast:=start_and_pause(120)
	print("GAIT filtered speed at 0.1s, 30 and 120 Hz ",slow," ",fast)
	check(absf(slow-fast)<.005,"The same acceleration should give the same stride across displays")
	var yard:=Animals.new()
	var flat:=Ground.new()
	root.add_child(flat)
	flat.add_child(yard)
	yard.view=flat
	var a:={"x":1.,"z":0.,"landEntry":{"x":1.,"z":2.}}
	# The houses share a coat seed (31*x + 17*z) but never a position.
	var b:={"x":18.,"z":-31.,"landEntry":{"x":18.,"z":-29.}}
	yard.rebuild([a],flat,1)
	var old:Node3D=yard.homes.values()[0].hens[0].node
	yard.rebuild([a,b],flat,1)
	check(yard.homes.size()==2,"Each real courtyard should be tracked once")
	check(not old.is_queued_for_deletion(),"A new house should not restart all animals")
	yard.rebuild([b],flat,1)
	check(old.is_queued_for_deletion() and yard.homes.size()==1,"A demolished yard should not leave orphaned animals")
	dog_rest(yard,flat)
	blocked_hen(yard)
	flat.free()
	print("TOWN_ANIMAL_MOTION checks=",checks," failures=",failures)
	quit(int(failures>0))

func start_and_pause(hz:int)->float:
	var dog:=Beasts.make("dog",17)
	root.add_child(dog)
	Motion.pose(dog,"idle",0.,0.)
	Motion.pose(dog,"idle",.1,0.)
	for f in range(1,hz/10+1):
		dog.position.x=2.*float(f)/hz
		Motion.pose(dog,"run",.1+float(f)/hz,0.)
	var speed:float=dog.get_meta("animal_speed")
	var player:AnimationPlayer=dog.get_meta("animal_player")
	var gait:=player.assigned_animation
	var progress:=player.current_animation_position
	for i in 12:Motion.pose(dog,"run",.2,0.)
	check(player.assigned_animation==gait and is_equal_approx(progress,player.current_animation_position),"Pausing keeps the actual gait and phase")
	Motion.pose(dog,"idle",.25,0.)
	check(player.assigned_animation=="idle","The next real step accepts a new gait")
	dog.free()
	return speed

func dog_rest(yard:Node3D,flat:Node3D)->void:
	var pet:=preload("res://scripts/scout_dog.gd").new()
	yard.add_child(pet)
	var d:={"node":pet,"at":Vector2.ZERO,"bed":Vector2.ZERO,"next":10.,"target":Vector2.ZERO,"heading":0.,"mode":"rest"}
	yard.step_dog(d,1.,.02,flat,[],false)
	var player:AnimationPlayer=pet.animal.get_meta("animal_player")
	check(player.assigned_animation=="lie","Sleeping by the door")
	d.target=Vector2(3.,0.)
	d.mode="roam"
	for frame in range(1,21):yard.step_dog(d,1.+float(frame)/60.,1./60.,flat,[],false)
	check(player.assigned_animation=="rise" and d.at==Vector2.ZERO,"Finish getting up before leaving the bed")
	for frame in range(21,151):yard.step_dog(d,1.+float(frame)/60.,1./60.,flat,[],false)
	check(player.assigned_animation in Motion.GAITS and d.at.x>.35,"Start moving after standing up")

class Wall extends RefCounted:
	func is_open(_x:float,_z:float)->bool:return false

func blocked_hen(yard:Node3D)->void:
	var hen:=Animals.build_hen(3)
	yard.add_child(hen.node)
	hen.merge({"anchor":Vector2.ZERO,"at":Vector2.ZERO,"target":Vector2.ONE,"next":5.,"heading":0.,"phase":.4,"flee_until":3.})
	yard.step_hen(hen,{},1.,.1,Wall.new(),[])
	check(hen.at==Vector2.ZERO and hen.node.get_meta("animal_player").assigned_animation not in Motion.GAITS,"A blocked hen should stop running against the wall")
