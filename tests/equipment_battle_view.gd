extends SceneTree
## Actual BattleView squads, including shield wall animation and existing
## weapon families. Optional screenshot folder passed after --.
const Arsenal = preload("res://scripts/weapon_arsenal.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const Issue = preload("res://scripts/wardrobe_issue.gd")
const Humans = preload("res://scripts/human_factory.gd")
const ERA_GEAR := [
	["bronze_axeman", {"head":"mil_bronze_helmet","body":"mil_bronze_cuirass","surface":"burnished","crest":"ridge","armour_mark":"sun","shield":"round","sword":"sun","shield_mark":"sun"}],
	["infantry", {"head":"mil_negau_bronze","body":"mil_mail_shirt","surface":"darkened","crest":"sun","armour_mark":"knot","shield":"oval","sword":"knot","shield_mark":"knot"}],
	["man_at_arms", {"head":"mil_great_helm","body":"mil_plate_cuirass","surface":"burnished","crest":"wing","armour_mark":"wing","shield":"heater","sword":"wing","shield_mark":"wing"}],
]
const NEW_SAMPLES := [
	{"head":"attic_guard","body":"sun_guard"},
	{"head":"ember_watch","body":"forest_path"},
	{"head":"vault","body":"dawn_wing"},
]
class FlatView extends "res://scripts/battle_view.gd":
	func ground(_x: float, _z: float) -> float:return 0.
	func is_selected(_unit: Dictionary) -> bool:return false

class Host extends Node:
	var camera: Camera3D
	var simulation_paused := false
	var paused := false
	var menu_open := false

var failures := 0

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var host := Host.new()
	world.add_child(host)
	host.camera = Camera3D.new()
	host.camera.fov = 34.
	world.add_child(host.camera)
	host.camera.position = Vector3(3.9,3.8,16.)
	host.camera.look_at(Vector3(3.9,.8,0.))
	var output := OS.get_cmdline_user_args()
	var render := not output.is_empty() and not output[0].begins_with("--") and DisplayServer.get_name() != "headless"
	var upgraded := "--precision-v2" in output
	if render:root.size=Vector2i(1280,800)
	if render:
		var environment := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("29343a")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("aeb8c4")
		env.ambient_light_energy = .64
		environment.environment = env
		world.add_child(environment)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-37,17,0)
		sun.light_energy = .91
		sun.shadow_enabled = true
		world.add_child(sun)
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(180,180)
		var matte := StandardMaterial3D.new()
		matte.albedo_color = Color("536249")
		plane.material = matte
		ground.mesh = plane
		ground.position.y = -.03
		world.add_child(ground)
	var view := FlatView.new()
	view.host = host
	var squads: Array = []
	for i in ERA_GEAR.size():
		var pair: Array = ERA_GEAR[i]
		var kit: Dictionary=pair[1].duplicate(true)
		if upgraded:
			if i==1:kit.head="mil_iron_riveted_helm"
			kit=Profiles.helmet(kit,kit.head,NEW_SAMPLES[i].head)
			kit=Profiles.armour(kit,kit.body,NEW_SAMPLES[i].body)
			kit=Issue.clean(pair[0],kit)
			check(kit.has("forge_helmet") and kit.has("armour_forge"),"stage-supported sample "+str(i))
		var members: Array = []
		for j in 8:
			members.append({"id":j,"index":j,"x":float(i)*3.9+float(j%3)*.95-.95,"z":-floorf(float(j)/3.)*1.35,"hp":10.,"heading":.14,"moving":false})
		squads.append({"source":i,"team":i,"kind":pair[0],"men":members,"hp":80.,"x":float(i)*3.9,"z":0.,"formation":"shield_wall" if i==1 else "line","kitPattern":kit})
	view.battle = {"elapsed":0., "squads":squads}
	world.add_child(view)
	view.set_process(false)
	var before := Time.get_ticks_msec()
	view.sync_models()
	print("EQUIPMENT_BATTLE first_sync_ms=", Time.get_ticks_msec()-before, " soldiers=",view.models.size())
	check(view.models.size()==24, "24 living soldiers render in BattleView")
	for key: String in view.models:
		var team := int(key.get_slice(":",0))
		var spec: Dictionary = ERA_GEAR[team][1]
		var unit_kind := str(ERA_GEAR[team][0])
		var actor: Node3D = view.models[key]
		var expected := Arsenal.pick(unit_kind, Humans.stable_hash(key))
		check(actor.has_meta("arsenal"), "Arsenal present on " + key)
		if actor.has_meta("arsenal"):
			check(actor.get_meta("arsenal").melee == expected.melee, "Decoration does not replace weapon family on " + key)
			if not expected.melee.is_empty() and Arsenal.family(expected.melee) == "sword":
				check(actor.get_meta("arsenal_sword_style","") == spec.sword, "Sword style applied on " + key)
		check(actor.find_child("ArmorialShield", true, false) != null, "Updated shield attached on " + key)
		if upgraded:
			var head:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
			var body:=actor.find_child("ArmourForge",true,false) as MeshInstance3D
			check(head!=null and body!=null,"battle actor wears exact authored fittings "+key)
			if head!=null and body!=null:
				check(head.skin!=null and body.skin!=null,"full battle fittings follow skeleton "+key)
	if upgraded:
		var old_meshes: Dictionary={}
		for key: String in view.models:
			var model: Node3D=view.models[key]
			var hm:=model.find_child("HelmetFront",true,false) as MeshInstance3D
			var bm:=model.find_child("ArmourForge",true,false) as MeshInstance3D
			if hm!=null and bm!=null:old_meshes[key]=[hm.mesh,bm.mesh,model.position]
		for frame: int in 24:
			for squad: Dictionary in squads:
				for soldier: Dictionary in squad.men:
					soldier.moving=true
					soldier.z+=.038
			view.battle.elapsed+=1./60.
			view.sync_models()
			await process_frame
			view.follow_soldiers(1./60.)
		for key: String in old_meshes:
			var model: Node3D=view.models[key]
			var hm:=model.find_child("HelmetFront",true,false) as MeshInstance3D
			var bm:=model.find_child("ArmourForge",true,false) as MeshInstance3D
			check(hm!=null and bm!=null and hm.mesh==old_meshes[key][0] and bm.mesh==old_meshes[key][1],"march reuses armour and helm meshes "+key)
			check(model.position.distance_to(old_meshes[key][2])>.5 and model.get_meta("soldier_anim","") in ["walk","run"],"battle formation marches visibly "+key)
	if render:
		for frame in 15:
			await process_frame
			view.follow_soldiers(1.0/60.0)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		check(shot.save_png(output[0].path_join("equipment-battle-lineup.png")) == OK, "Battle screenshot written")
		if upgraded:
			# Compare the same live units at a higher and more distant
			# battle view. Instanced gear and animation stay unchanged.
			host.camera.position=Vector3(3.9,12.5,26.)
			host.camera.look_at(Vector3(3.9,0.,-.7))
			for frame in 5:await process_frame
			await RenderingServer.frame_post_draw
			shot=root.get_texture().get_image();shot.convert(Image.FORMAT_RGB8)
			check(shot.save_png(output[0].path_join("equipment-battle-distant.png"))==OK,"Distant battle screenshot written")
		print("EQUIPMENT_BATTLE draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	world.queue_free()
	await process_frame
	print("EQUIPMENT_BATTLE_VIEW failures=", failures)
	quit(0 if failures==0 else 1)
