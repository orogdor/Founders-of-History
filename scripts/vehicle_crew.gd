extends RefCounted
## Crew anchors are local to the shipped vehicle meshes. Only the embedded
## people switch at the character LOD distance. The carriage and horses keep
## their original animation, materials and visibility at every distance.
const LAYOUT:={
	"chariot":{"parts":[0,1,2,3,4,5,6,7,8,9,10,11,12,21,22],"at":[Vector3(.4,.91,-1.15),Vector3(-.43,.93,-1.13)],"scale":1.0},
	"battering_ram":{"end":11,"at":[Vector3(-1.32,.0,-.52)],"scale":.84},
	"siege_tower":{"end":11,"at":[Vector3(-1.34,.0,-.56)],"scale":.84},
	"catapult":{"end":11,"at":[Vector3(-1.33,.0,-.63)],"scale":.84},
	"field_cannon":{"end":10,"at":[Vector3(-1.17,.0,-.22)],"scale":.95},
	"industrial_artillery":{"end":10,"at":[Vector3(-1.17,.0,-.22)],"scale":.95},
	"machinegun_team":{"end":10,"at":[Vector3(-.73,.0,-.33)],"scale":.92},
	"motorized":{"end":11,"at":[Vector3(-.28,.6,-.12)],"scale":.73,"seat":true},
}

static func mount(model: Node3D,kind: String,build: Callable,distance: float) -> bool:
	var layout: Dictionary=LAYOUT[kind]
	var slots: Array=layout.get("parts",range(int(layout.get("end",0))))
	var originals: Array[GeometryInstance3D]=[]
	for index: int in slots:
		var old:=model.find_child("part_%d"%index,true,false) as GeometryInstance3D
		if old==null:return false
		originals.append(old)
	var people: Array=[]
	for point: Vector3 in layout.at:
		var human: Node3D=build.call(people.size())
		human.name="CrewMember%d"%people.size()
		human.scale=Vector3.ONE*1.66*float(layout.scale)
		model.add_child(human);human.position=point
		for visible: GeometryInstance3D in human.find_children("*","GeometryInstance3D",true,false):
			visible.visibility_range_end=distance;visible.visibility_range_end_margin=3.
		# The second man in a chariot fights with a spear.
		if kind=="chariot" and people.size()==1:preload("res://scripts/world_marker_models.gd").hold_weapon(human,"spear_bronze",1,{})
		people.append({"actor":human,"motion":preload("res://scripts/human_motion.gd").new()})
	for old in originals:
		old.visibility_range_begin=distance;old.visibility_range_begin_margin=3.
	model.set_meta("crew_people",people)
	model.set_meta("crew_seated",bool(layout.get("seat",false)))
	model.set_meta("soldier_human",people[0].actor)
	model.set_meta("soldier_kind",kind)
	animate(model,0.,0.)
	return true

## Seconds a crew needs to load again (the length of its movement).
const RELOAD:={"battering_ram":2.4,"catapult":6.0,"field_cannon":7.0,"industrial_artillery":7.0}
## What each member does (by place in LAYOUT.at) while standing, on the move and in battle.
const DUTIES:={
	"chariot":[["reins","reins_fast","reins_fast"],["","","attack"]],
	"battering_ram":[["","haul","ram"]],"siege_tower":[["","haul","haul"]],"catapult":[["","haul","wind"]],
	"field_cannon":[["","haul","gun"]],"industrial_artillery":[["","haul","gun"]],"machinegun_team":[["belt","haul","belt"]],
	"motorized":[["drive","drive","drive"]],
}
static func animate(model: Node3D,dt: float,metres: float) -> void:
	var clock:=float(model.get_meta("crew_clock",0.))+dt
	model.set_meta("crew_clock",clock)
	var kind:=str(model.get_meta("soldier_kind"))
	var rides:=bool(model.get_meta("crew_seated",false)) or kind=="chariot"
	var state:=str(model.get_meta("soldier_anim","idle"))
	var under_way:=state in ["march","walk","run"]
	var people: Array=model.get_meta("crew_people")
	# The shot itself is over in a moment; the crew goes on until the machine is ready again.
	var fighting:=state.begins_with("attack") or state=="combat"
	if fighting and not bool(model.get_meta("crew_fighting",false)):
		model.set_meta("crew_busy",clock+float(RELOAD.get(kind,1.6)))
		if RELOAD.has(kind):
			for member: Dictionary in people:member.motion.state_action="?";member.motion.current_clip="-"
	model.set_meta("crew_fighting",fighting)
	if clock<float(model.get_meta("crew_busy",0.)):fighting=true
	for i in people.size():
		var duty: Array=DUTIES[kind][i]
		var action:=str(duty[1] if under_way else duty[2] if fighting else duty[0])
		people[i].motion.apply(people[i].actor,clock,under_way and not rides,action,1.,metres)
