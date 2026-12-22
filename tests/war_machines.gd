extends SceneTree
## War machines and cavalry: every kind builds, its crew stands at it, and its parts move as they should.
## godot --headless --path . -s tests/war_machines.gd
const Machines=preload("res://scripts/war_machines.gd")
const Crew=preload("res://scripts/vehicle_crew.gd")
const Cavalry=preload("res://scripts/cavalry.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Siege=preload("res://scripts/siege_visual.gd")
var checks:=0
var failures:=0

func _initialize() -> void:run.call_deferred()
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label);print("  VIGA ",label)

func sound(node: Node3D) -> bool:
	for part in node.find_children("*","Node3D",true,false):
		if not (part as Node3D).transform.is_finite() or absf((part as Node3D).transform.basis.determinant())<1e-9 and (part as Node3D).visible and String(part.name) not in ["Rope"]:return false
	return true

func run() -> void:
	for kind: String in Machines.KINDS+["ballista"]:
		var m:=Machines.scene(kind,2).instantiate() as Node3D;root.add_child(m)
		check(int(m.get_meta("triangles"))>1200,kind+" is too plain")
		check(m.get_meta("war_machine")==kind,kind+" keeps its name")
		m.set_meta("soldier_anim","walk")
		for i in 8:Crew.animate(m,.05,.1)
		check(sound(m),kind+" moves soundly")
		if m.has_meta("wheel_radius"):
			var turn:=Machines.part(m,"Wheel0").rotation.x;check(absf(turn-.8/float(m.get_meta("wheel_radius")))<.02,kind+" wheels roll with the ground (%.2f)"%turn)
		m.set_meta("soldier_anim","attack");Crew.animate(m,.05,-1.)
		var name: String={"battering_ram":"Ram","catapult":"Arm","bronze_catapult":"ArmL","field_cannon":"Gun","industrial_artillery":"Barrel","tank":"Barrel","siege_tower":"Bridge","machinegun_team":"Gun"}.get(kind,"")
		if name!="":
			var part:=Machines.part(m,name);var before:=part.transform;var far:=0.
			m.set_meta("soldier_anim","idle")
			for i in 24:Crew.animate(m,.025,-1.);far=maxf(far,part.transform.origin.distance_to(before.origin)+part.transform.basis.get_rotation_quaternion().angle_to(before.basis.get_rotation_quaternion()))
			check(far>.005,kind+" "+name+" does not work");check(sound(m),kind+" shoots soundly")
			for i in 80:Crew.animate(m,.15,-1.)
			if kind in ["catapult","bronze_catapult"]:check(Machines.part(m,"Stone").visible,kind+" is loaded again")
			if kind in ["field_cannon","industrial_artillery"]:check(absf(Machines.part(m,"Gun").position.z)<.01,kind+" runs up again")
		Machines.wreck(m,2.,1.);check(sound(m),kind+" wreck");m.free()
	for kind: String in Crew.LAYOUT:
		check(Crew.DUTIES[kind].size()==Crew.LAYOUT[kind].at.size(),kind+" duties")
		var m:=Machines.scene(kind,1).instantiate() as Node3D;root.add_child(m)
		check(Humans.dress_soldier(m,kind,1,11,1.),kind+" has a crew")
		check((m.get_meta("crew_people",[]) as Array).size()==Crew.LAYOUT[kind].at.size(),kind+" crew size")
		m.set_meta("soldier_anim","attack")
		for i in 6:Crew.animate(m,.05,-1.)
		check(sound(m),kind+" with crew");m.free()
	for kind: String in Cavalry.KINDS:
		var m:=(load("res://assets/soldiers/split/%s.glb"%kind) as PackedScene).instantiate() as Node3D;root.add_child(m)
		check(Cavalry.mount(m,kind,0,5),kind+" is mounted");var horse: Node3D=m.get_node("Mount")
		var tack:=horse.find_children("Tack_*","BoneAttachment3D",true,false).size();check(tack>=2,kind+" horse has a saddle and a bridle")
		check(horse.find_child("Caparison*",true,false)!=null if kind in ["knight","heavy_cavalry"] else true,kind+" horse is barded")
		m.set_meta("soldier_anim","walk")
		for i in 10:m.position.z+=.23;Cavalry.update(m,.05)
		check((horse.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation in ["run","trot"],kind+" gallops")
		m.set_meta("soldier_anim","death")
		for i in 40:Cavalry.update(m,.05)
		check((horse.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation=="death" and sound(m),kind+" falls");m.free()
	var bolt:=Siege.bolt();check(bolt.get_child_count()>0,"bolt");bolt.free()
	print("WAR_MACHINES ",checks," checks, ",failures," failures");quit(int(failures>0))
