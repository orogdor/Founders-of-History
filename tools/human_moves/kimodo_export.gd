extends SceneTree
## Authoring only. Export solved in-game poses in metres (+Y up, +Z forward).
## Every row contains the reference joints and orientation of the trunk.
const Bake := preload("res://tools/human_moves/bake.gd")
const Solver := preload("res://tools/human_moves/solver.gd")
const Moves := preload("res://tools/human_moves/motion.gd")
const Clips := preload("res://scripts/human_clips.gd")
const Folk := preload("res://tools/mythic_assets/folk_moves.gd")
const LIMBS := ["upperarm", "lowerarm", "hand", "middle_03", "thigh", "calf", "foot", "ball"]
const TRUNK := ["pelvis", "spine_03", "Head"]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass a .jsonl output path after --")
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		push_error("Cannot write " + args[0])
		quit(1)
		return
	var scene := (load("res://assets/people/hc/base/base_male.glb") as PackedScene).instantiate()
	var solver := Solver.new(scene.find_children("*","Skeleton3D",true,false)[0])
	var clips := Bake.collect("man")
	for kind: String in Folk.STYLE:
		var own := Folk.with_props(kind)
		own.merge(Folk.own(kind), true)
		for name: String in own:
			clips[kind + "/" + name] = own[name]
	for name: String in clips:
		var spec: Dictionary = clips[name]
		var motion := Moves.new(spec, solver)
		var count := maxi(2, roundi(float(spec.len) * 30.0))
		var stride := 0.0
		if Clips.is_stride(name):
			stride = Clips.stride(name)
		var frames := []
		for i in count + 1:
			solver.solve(motion.pose(float(i) / count))
			var row := PackedFloat32Array()
			for bone in TRUNK:
				var idx: int = solver.id[bone]
				var v := solver.at[idx]
				var q := solver.turn[idx].get_rotation_quaternion()
				row.append_array([v.x,v.y,v.z,q.x,q.y,q.z,q.w])
			for side in ["l","r"]:
				for bone in LIMBS:
					var v := solver.at[solver.id[bone+"_"+side]]
					row.append_array([v.x,v.y,v.z])
			frames.append(row)
		var hits := []
		for k in motion.hits.size():
			if motion.hits[k]: hits.append(motion.times[k])
		file.store_line(JSON.stringify({"name":name, "loop":motion.loop, "stride":stride, "hits":hits, "frames":frames}))
	print("Exported ", clips.size(), " motion guides")
	scene.free()
	file.close()
	quit()
