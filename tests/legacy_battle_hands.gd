extends SceneTree
## Stock Stone Age fighters beside fitted Iron Age infantry in the real
## BattleView. Exercise carrier selection, polling, palm transforms and LOD.
## godot --headless --path . -s tests/legacy_battle_hands.gd
const Arsenal = preload("res://scripts/weapon_arsenal.gd")
const Moves = preload("res://scripts/combat_moves.gd")
const Humans = preload("res://scripts/human_factory.gd")
const CASES := [
	["axeman","axe_stone"], ["axeman","mace_stone"], ["infantry","axe_bearded"],
	["stone_guard","mace_stone"], ["spearman","spear_flint"], ["infantry","gladius"]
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
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func check_clips(player: AnimationPlayer, family: String) -> void:
	var variants: Array = Moves.FAMILIES[family].attack
	for i in variants.size():
		var clip := Moves.clip(family,"attack",i+1)
		var anim := player.get_animation(clip)
		check(is_equal_approx(anim.length,Moves.ATTACK_LENGTH),clip+" unchanged length")
		# Just after the blow lands the body must go on moving, and end where it began.
		var begin := float(variants[i])+.025
		var end := begin+.07
		var motion := 0.
		var gap := 0.
		for track in anim.get_track_count():
			if anim.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
			motion = maxf(motion,anim.rotation_track_interpolate(track,begin).angle_to(anim.rotation_track_interpolate(track,end)))
			gap = maxf(gap,anim.rotation_track_interpolate(track,0.).angle_to(anim.rotation_track_interpolate(track,anim.length)))
		check(motion>.003,clip+" no frozen hold")
		check(gap<.003,clip+" returns to starting pose")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var host := Host.new()
	world.add_child(host)
	host.camera = Camera3D.new()
	world.add_child(host.camera)
	host.camera.position = Vector3(0,2,9)
	var view := FlatView.new()
	view.host = host
	var squads: Array = []
	for i in CASES.size():
		var kind: String = CASES[i][0]
		var j := 0
		while j<32 and Arsenal.pick(kind,Humans.stable_hash("%s:%s"%[i,j])).melee!=CASES[i][1]:j+=1
		var x := (i-2.5)*1.5
		var man := {"id":j,"index":0,"x":x,"z":0.,"hp":100.,"heading":-.6,"moving":false,"attackTime":1.0}
		var squad := {"source":i,"team":i,"kind":kind,"men":[man],"hp":100.,"x":x,"z":0.,"formation":"line"}
		if kind=="infantry":squad.kitPattern={"shield":"oval","shield_mark":"wing","sword":"wing"}
		if i==2:squad.merge({"heroId":1,"heroName":"Roog","heroLevel":1})
		squads.append(squad)
	view.battle = {"elapsed":1.04,"squads":squads}
	world.add_child(view)
	view.set_process(false)
	view.sync_models()
	check(view.models.size()==CASES.size(),"all carriers spawned")
	for key in view.models:
		var model: Node3D = view.models[key]
		var idx := int(str(key).get_slice(":",0))
		var gear := model.find_child("SoldierGear",true,false) as MeshInstance3D
		var retired: bool = CASES[idx][0] in ["axeman","stone_guard","spearman"]
		check(gear!=null and gear.visible!=retired and gear.get_meta("arsenal_hidden",false)==retired,key+" retires only the painted carrier scraps")
		check(Arsenal.current(model)==CASES[idx][1],key+" correct item")
		var parts: Array = model.get_meta("arsenal_nodes").melee
		check(parts.size()>=2 and parts.front().visible and parts.back().visible and parts.front().visibility_range_begin==Humans.SOLDIER_DETAIL_DISTANCE and parts.back().visibility_range_end==Humans.SOLDIER_DETAIL_DISTANCE,key+" paired far and near props")
		var player: AnimationPlayer = model.get_meta("arsenal_player")
		var family := Arsenal.family(Arsenal.current(model))
		if family in ["axe","mace","sword"]:
			check(absf(player.current_animation_position-.04)<.001,key+" compensated animation poll")
			check_clips(player,family)
	for t in [.0,.22,.38,.48,.7]:
		for model in view.models.values():
			var player: AnimationPlayer = model.get_meta("arsenal_player")
			player.play(player.assigned_animation,0.)
			player.advance(.14)
			player.seek(float(t),true)
			player.pause()
		view.follow_soldiers(.016)
		await process_frame
		view.follow_soldiers(0.)
		await process_frame
		for key in view.models:
			var model: Node3D = view.models[key]
			if Arsenal.family(Arsenal.current(model)) not in ["axe","mace","sword"]:continue
			var rig: Variant = model.get_meta("soldier_rig")
			var sk: Skeleton3D = rig.skeleton
			var node: MeshInstance3D = model.get_meta("arsenal_nodes").melee.back()
			var grip: Node3D = rig.grip_frame("hand_R")
			var palm := sk.global_transform*sk.get_bone_global_pose(sk.find_bone(rig.bone_name("hand_R")))*grip.position
			var err := palm.distance_to(node.global_transform*Arsenal.grip_transform(1.,"R").origin)
			check(err<.0001,"%s palm drift at %s: %s"%[key,t,err])
			grip.free()
	world.free()
	print("LEGACY_BATTLE_HANDS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
