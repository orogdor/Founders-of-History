extends Node3D
## A dog with its own moods: the scout's companion and the watchdog at the door.
const Beasts=preload("res://scripts/beasts.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
var coat:=0
var animal: Node3D

func _ready() -> void:
	animal=Beasts.make("dog",coat);animal.scale=Vector3.ONE*.88;add_child(animal)

func pose(time: float,moving: bool) -> void:
	act("run" if moving and speed>2.6 else "walk" if moving else ["idle","sit","sniff","idle"][int(time*.11+coat)%4],time)

var speed:=0.0
func act(clip: String,time: float) -> void:
	if animal==null:return
	speed=float(animal.get_meta("animal_speed",0.0))/maxf(.05,global_basis.get_scale().x)
	AnimalMotion.pose(animal,clip,time,float(coat)*1.7)
