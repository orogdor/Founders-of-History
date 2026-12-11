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
	"motorized":{"end":11,"at":[Vector3(-.28,.86,-.12)],"scale":.73,"seat":true},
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
		people.append({"actor":human,"motion":preload("res://scripts/human_motion.gd").new()})
	for old in originals:
		old.visibility_range_begin=distance;old.visibility_range_begin_margin=3.
	model.set_meta("crew_people",people)
	model.set_meta("crew_seated",bool(layout.get("seat",false)))
	model.set_meta("soldier_human",people[0].actor)
	model.set_meta("soldier_kind",kind)
	animate(model,0.,0.)
	return true

static func animate(model: Node3D,dt: float,metres: float) -> void:
	var clock:=float(model.get_meta("crew_clock",0.))+dt
	model.set_meta("crew_clock",clock)
	var seated:=bool(model.get_meta("crew_seated",false))
	for member: Dictionary in model.get_meta("crew_people"):
		var state:=str(model.get_meta("soldier_anim","idle"))
		var walk:=not seated and str(model.get_meta("soldier_kind"))!="chariot" and state in ["march","walk","run"]
		member.motion.apply(member.actor,clock,walk,"sit" if seated else "",1.,metres)
