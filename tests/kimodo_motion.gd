extends SceneTree
## godot --headless -s tests/kimodo_motion.gd
const Layer := preload("res://tools/human_moves/kimodo_layer.gd")
const Bake := preload("res://tools/human_moves/bake.gd")
const Hands := preload("res://scripts/first_person_motion.gd")
const Folk := preload("res://tools/mythic_assets/folk_moves.gd")
const Libraries := [
	"res://assets/people/hc/animations/moves_man.res",
	"res://assets/people/hc/animations/moves_woman.res",
	"res://assets/people/hc/animations/moves_child.res",
	"res://assets/mythic/people/moves_orc.res",
	"res://assets/mythic/people/moves_goblin.res",
	"res://assets/mythic/people/moves_troll.res",
	"res://assets/soldiers/arms_moves.res",
]
var failures := 0
var inspected := 0
var worst := 0.0
var contacts_checked := 0
var max_error := 0.0

class Walker extends "res://scripts/fpv_walker.gd":
	var wall := false
	func ground_height(_x: float, _z: float) -> float: return 0.0
	func blocked(_x: float, _z: float) -> bool: return wall
	func apply_camera() -> void: pass

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 12: push_error(message)

func _initialize() -> void:
	if not Layer.read_layers():
		push_error("Missing or corrupt motion data")
		quit(1)
		return
	contacts()
	first_person()
	for path in Libraries:
		var lib: AnimationLibrary = load(path)
		check(lib.get_animation_list().size() > 0, path)
		for name in lib.get_animation_list():
			var clip := lib.get_animation(name)
			inspected += 1
			check(clip.get_meta("motion_source","") == Layer.SOURCE, "Unbaked " + name)
			for track in clip.get_track_count():
				if clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
					var last := clip.track_get_key_count(track) - 1
					var start: Vector3 = clip.track_get_key_value(track,0)
					var end: Vector3 = clip.track_get_key_value(track,last)
					if clip.loop_mode == Animation.LOOP_LINEAR:
						check(start.distance_to(end) < 0.001, "Open position loop " + name)
					continue
				if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D: continue
				var previous: Quaternion = clip.track_get_key_value(track,0)
				var first := previous
				for key in range(1, clip.track_get_key_count(track)):
					var value: Quaternion = clip.track_get_key_value(track,key)
					var dt := clip.track_get_key_time(track,key) - clip.track_get_key_time(track,key-1)
					if not value.is_finite() or not value.is_normalized() or dt <= 0.0:
						check(false,"Invalid rotation in " + name)
						break
					var speed := rad_to_deg(previous.angle_to(value)) / (30.0 * dt)
					if speed > 90.0: check(false, "%s %s %s %.1f deg per 1/30 s" % [path,name,clip.track_get_path(track),speed])
					worst = maxf(worst,speed)
					previous = value
				if clip.loop_mode == Animation.LOOP_LINEAR:
					check(first.angle_to(previous) < 0.003, "Open loop " + name)
	print("KIMODO guides=",Layer.layers.size()," baked=",inspected," hit_times=",contacts_checked," max_contact_mm=",max_error * 1000.0," max_deg_per_30hz=",worst," failures=",failures)
	quit(int(failures > 0))

func contacts() -> void:
	var human := Bake.collect("man")
	for who in Bake.PEOPLE:
		var clips := human if who == "man" else Bake.collect(who)
		for name: String in clips:
			check(clips[name].guide == name and Layer.layers.has(name), "Wrong motion guide for " + who + "/" + name)
	for kind: String in Folk.STYLE:
		var native := Folk.with_props(kind)
		native.merge(Folk.own(kind),true)
		for name: String in native:
			check(Layer.layers.has(kind+"/"+name), "Missing " + kind + "/" + name)
	var model := (load("res://assets/people/hc/base/base_male.glb") as PackedScene).instantiate()
	var solver := Bake.Solver.new(model.find_children("*","Skeleton3D",true,false)[0])
	# A gameplay impact can fall between two fixed-rate frames. It must
	# be sampled directly in the saved resource, even after key reduction.
	var lib: AnimationLibrary = load(Libraries[0])
	for name: String in human:
		var spec: Dictionary = human[name]
		for key in spec.get("keys", []):
			if key.size() < 3 or key[2] != "hit": continue
			contacts_checked += 1
			var clip := lib.get_animation(name)
			var track := clip.find_track(Hands.PELVIS,Animation.TYPE_POSITION_3D)
			var t: float = key[0]*clip.length
			var i := clip.track_find_key(track,t,Animation.FIND_MODE_APPROX)
			check(i >= 0 and absf(clip.track_get_key_time(track,i)-t) < 0.00001,"Missing contact key " + name)
			var action := Bake.Moves.new(spec,solver)
			solver.solve(action.pose(key[0]))
			check_contact(clip,t,solver)
	check(contacts_checked > 0, "No contact keys checked")
	for name: String in ["walk","jog","walk_tool","w_sword_run","w_pike_power_2","chop","activity_mine","activity_forge"]:
		var motion := Bake.Moves.new(human[name],solver)
		var changed := false
		solver.missed = 0.0
		for i in 61:
			var t := i / 60.0
			var base := motion.pose(t)
			var p := Layer.pose(motion,t)
			changed = changed or (p.sp as Vector3).distance_to(base.get("sp",Vector3.ZERO)) > 0.25
			solver.solve(p)
			for side: String in ["l","r"]:
				var foot := "f"+side
				if not base.has(foot): continue
				var toe: Vector3 = base.get("t"+side,Vector3.ZERO)
				if base[foot].y - Layer.Gaits.pitch_offset(toe.x).x < .005:
					check(base[foot].is_equal_approx(p[foot]),"Sliding support foot " + name)
		check(changed, "Inactive layer " + name)
		check(solver.missed < .03, "Unreachable grip " + name + " " + str(solver.missed))
		for i in motion.hits.size():
			if not motion.hits[i]: continue
			var p := motion.pose(motion.times[i])
			var result := Layer.pose(motion,motion.times[i])
			for channel in ["hip","tilt","sp","hr","hl"]:
				check(p.get(channel,Vector3.ZERO).is_equal_approx(result.get(channel,Vector3.ZERO)), "Moved contact " + name)
	model.free()

## Evaluate the final, compressed tracks in skeleton space. An exact input
## target alone does not guarantee that the saved animation still reaches it.
func check_contact(clip: Animation, t: float, solver: Bake.Solver) -> void:
	var skeleton := solver.skeleton
	var local: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		local.append(skeleton.get_bone_rest(i))
	for i in clip.get_track_count():
		var bone := skeleton.find_bone(str(clip.track_get_path(i)).get_slice(":",1))
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			local[bone].basis = Basis(clip.rotation_track_interpolate(i,t))
		elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			local[bone].origin = clip.position_track_interpolate(i,t)
	for name in ["hand_l","hand_r","foot_l","foot_r"]:
		var id: int = solver.id[name]
		var at := Vector3.ZERO
		var b := id
		while b >= 0:
			at = local[b] * at
			b = skeleton.get_bone_parent(b)
		var distance := at.distance_to(solver.at[id])
		max_error = maxf(distance,max_error)
		check(distance < 0.01, "Saved contact moved %s by %.3f m at %.3f s" % [name,distance,t])

func first_person() -> void:
	var walker := Walker.new()
	walker.active = true
	walker.wall = true
	walker.step(.05, Vector2.UP, false)
	check(not walker.moving and walker.bob == 0.0, "Walking into a wall cannot advance a footfall")
	walker.wall = false
	walker.step(.05, Vector2.UP, false)
	var distance := Vector2(walker.pos.x,walker.pos.z).length()
	check(is_equal_approx(walker.bob, TAU*2.0*distance/(1.66*Layer.Clips.stride("walk"))), "Footfalls follow distance")
	walker.free()
	for style in Hands.STRIKE:
		check(Hands.strike(style,false,0.2).is_zero_approx(), "Keep the reticle steady at impact")
		check(Hands.strike(style,true,0.55).length() > 0.001, "Missing first-person recovery " + style)
	check(Hands.carry(0.3,0.0).is_zero_approx(), "No stepping while standing still")
	for pace in [0.8,1.0,1.5]:
		check(Hands.carry(0.0,pace).is_equal_approx(Hands.carry(1.0,pace)), "First-person cycle join")
		check(Hands.carry(0.25,pace).length() > 0.001, "Missing first-person stride")
