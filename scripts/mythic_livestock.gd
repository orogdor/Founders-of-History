extends RefCounted
const Beasts=preload("res://scripts/beasts.gd")
const MEMBERS:=["sheep","goat","cow","ram","pig","sheep"]

static func build(building: Dictionary) -> Node3D:
	var herd:=Node3D.new()
	herd.name="PastureHerd"
	var seed:=roundi(absf(float(building.get("x",0))*3.0+float(building.get("z",0))))
	for i in MEMBERS.size():
		var animal:=Beasts.make(MEMBERS[i],seed+i*3)
		animal.set_meta("herd_index",i)
		animal.visible=i<clampi(int(building.get("mythicHerd",6)),0,MEMBERS.size())
		herd.add_child(animal)
	return herd

## Mostly grazes, looks around, and now and then lies down to chew.
static func activity(clock: float,index: int) -> String:
	if fposmod(clock*0.011+index*0.29,1.0)<0.24:return "lie"
	return "graze" if fposmod(clock,13.0)<8.5 else "idle"
