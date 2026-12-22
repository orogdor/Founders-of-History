extends RefCounted
## People who serve the war machines (war_machines.gd). The anchors are where the hands of their movements
## (tools/human_moves/crew.gd) meet the machine: reins, ram ropes, handspikes, breech, belt and steering wheel.
## Detailed people show close by; farther away plain figures of the same colour stand in their places.
const Machines=preload("res://scripts/war_machines.gd")
const Builder=preload("res://scripts/heritage_mesh.gd")
const LAYOUT:={
	"chariot":{"at":[Vector3(.27,.62,-1.20),Vector3(-.27,.62,-1.10)]},
	"battering_ram":{"at":[Vector3(-.42,0,-.65),Vector3(-.42,0,.52)]},
	"siege_tower":{"at":[Vector3(-.50,0,-1.84),Vector3(.38,0,-1.84),Vector3(.05,4.86,.12)]},
	"catapult":{"at":[Vector3(-.69,0,-1.84),Vector3(.46,0,-1.84)]},
	"bronze_catapult":{"at":[Vector3(-.53,0,-1.64),Vector3(.31,0,-1.64)]},
	"field_cannon":{"at":[Vector3(-.44,0,-1.05),Vector3(.82,0,-.92)]},
	"industrial_artillery":{"at":[Vector3(-.46,0,-1.12),Vector3(.80,0,-1.0)]},
	"machinegun_team":{"at":[Vector3(-.42,0,-.44)]},
	"motorized":{"at":[Vector3(-.36,.75,-.25),Vector3(0,.84,-1.95)],"seat":true},
}
## Units without clothes of their own dress like these.
const DRESS:={"bronze_catapult":"battering_ram"}

static func mount(model: Node3D,kind: String,build: Callable,distance: float,team:=0) -> bool:
	var layout: Dictionary=LAYOUT[kind];var people: Array=[]
	if not model.has_meta("war_machine"):return false
	for point: Vector3 in layout.at:
		var human: Node3D=build.call(people.size())
		human.name="CrewMember%d"%people.size()
		human.scale=Vector3.ONE*1.66
		model.add_child(human);human.position=point
		for visible: GeometryInstance3D in human.find_children("*","GeometryInstance3D",true,false):
			if visible.visibility_range_end<=0. or visible.visibility_range_end>distance:visible.visibility_range_end=distance;visible.visibility_range_end_margin=3.
		if kind=="chariot" and people.size()==1:preload("res://scripts/world_marker_models.gd").hold_weapon(human,"spear_bronze",1,{})
		if kind=="siege_tower" and people.size()==2:preload("res://scripts/world_marker_models.gd").hold_weapon(human,"spear_iron",2,{})
		var plain:=MeshInstance3D.new();plain.name="CrewFar%d"%people.size();plain.mesh=figure(team,bool(layout.get("seat",false)) and people.is_empty());plain.position=point
		plain.visibility_range_begin=distance;plain.visibility_range_begin_margin=3.;plain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;model.add_child(plain)
		people.append({"actor":human,"motion":preload("res://scripts/human_motion.gd").new()})
	model.set_meta("crew_people",people)
	model.set_meta("crew_seated",bool(layout.get("seat",false)))
	model.set_meta("soldier_human",people[0].actor)
	model.set_meta("soldier_kind",kind)
	animate(model,0.,0.)
	return true

static var figures: Dictionary={}
static func figure(team: int,seated: bool) -> Mesh:
	var key:="%d:%s"%[team,seated]
	if figures.has(key):return figures[key]
	var m:=Builder.new();var cloth:=Machines.dye(team);var dark:=Color(.30,.24,.19);var skin:=Color(.72,.52,.40);var low:=-.40 if seated else 0.
	for s: float in [-.10,.10]:
		if seated:m.pole(Vector3(s,.54,.0),Vector3(s,.50,.42),.075,.06,"paint",dark,5);m.pole(Vector3(s,.50,.42),Vector3(s,.05,.44),.06,.05,"paint",dark,5)
		else:m.pole(Vector3(s,.0,.0),Vector3(s*.9,.88,.0),.05,.085,"paint",dark,5)
		m.pole(Vector3(s*2.,1.40+low,.0),Vector3(s*1.6,1.08+low,.32),.05,.04,"paint",cloth,5)
	m.pole(Vector3(0,.80+low,.0),Vector3(0,1.46+low,.0),.18,.17,"paint",cloth,7);m.pole(Vector3(0,1.50+low,.01),Vector3(0,1.76+low,.02),.085,.095,"paint",skin,7);m.pole(Vector3(0,1.68+low,.01),Vector3(0,1.80+low,.01),.11,.05,"paint",dark,7)
	var hold:=Node3D.new();m.install(hold,1.);figures[key]=(hold.get_child(0) as MeshInstance3D).mesh;hold.free();return figures[key]

## Seconds a crew needs to load again (the length of its movement).
const RELOAD:={"battering_ram":2.4,"catapult":6.0,"bronze_catapult":6.0,"field_cannon":7.0,"industrial_artillery":7.0}
## What each member does (by place in LAYOUT.at) while standing, on the move and in battle.
const DUTIES:={
	"chariot":[["reins","reins_fast","reins_fast"],["","","attack"]],
	"battering_ram":[["","haul","ram"],["","haul","ram"]],"siege_tower":[["","haul","haul"],["","haul","haul"],["guard","guard","guard"]],
	"catapult":[["","haul","wind"],["","haul","wind"]],"bronze_catapult":[["","haul","wind"],["","haul","wind"]],
	"field_cannon":[["","haul","gun"],["","haul",""]],"industrial_artillery":[["","haul","gun"],["","haul",""]],"machinegun_team":[["belt","haul","belt"]],
	"motorized":[["drive","drive","drive"],["reins","reins","reins"]],
}
## People stay put on what they ride, whatever the machine does under them.
const ABOARD:={"siege_tower":[2],"chariot":[0,1],"motorized":[0,1]}

static func animate(model: Node3D,dt: float,metres: float,detailed:=true) -> void:
	var clock:=float(model.get_meta("crew_clock",0.))+dt
	model.set_meta("crew_clock",clock)
	var state:=str(model.get_meta("soldier_anim","idle"))
	var kind:=str(model.get_meta("war_machine",model.get_meta("soldier_kind","")))
	# The shot itself is over in a moment; the crew goes on until the machine is ready again.
	var fighting:=state.begins_with("attack") or state=="combat"
	var people: Array=model.get_meta("crew_people",[])
	if fighting and not bool(model.get_meta("crew_fighting",false)):
		model.set_meta("crew_shot",clock)
		model.set_meta("crew_busy",clock+float(RELOAD.get(kind,1.6)))
		if RELOAD.has(kind):
			for member: Dictionary in people:member.motion.state_action="?";member.motion.current_clip="-"
	model.set_meta("crew_fighting",fighting)
	var since:=clock-float(model.get_meta("crew_shot")) if model.has_meta("crew_shot") else INF
	if model.has_meta("war_machine"):Machines.animate(model,clock,dt,metres,state,since)
	if not detailed:return
	var under_way:=state in ["march","walk","run"]
	if clock<float(model.get_meta("crew_busy",0.)):fighting=true
	for i in people.size():
		var duty: Array=DUTIES[kind][i];var rides: bool=i in ABOARD.get(kind,[])
		var action:=str(duty[1] if under_way else duty[2] if fighting else duty[0])
		people[i].motion.apply(people[i].actor,clock,under_way and not rides,action,1.,metres)
