extends RefCounted

const Sheep=preload("res://assets/livestock/sheep.glb")
const Goat=preload("res://assets/livestock/goat.glb")
const Ox=preload("res://assets/livestock/ox.glb")
const MEMBERS: Array[PackedScene]=[Sheep,Goat,Ox,Sheep,Goat,Sheep]

static func build(building: Dictionary) -> Node3D:
	var herd:=Node3D.new()
	herd.name="PastureHerd"
	for i in MEMBERS.size():
		var animal: Node3D=MEMBERS[i].instantiate()
		animal.set_meta("herd_index",i)
		animal.visible=i<clampi(int(building.get("mythicHerd",6)),0,MEMBERS.size())
		herd.add_child(animal)
	return herd
