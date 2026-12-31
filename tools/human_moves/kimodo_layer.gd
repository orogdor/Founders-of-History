extends RefCounted
## Offline SOMA retargeting. The game loads baked AnimationLibraries only.
const Clips := preload("res://scripts/human_clips.gd")
const PATH := "res://tools/human_moves/kimodo.bin"
const CHANNELS := 8
const SOURCE := "Kimodo-SOMA-RP-v1.2"
const Gaits := preload("res://tools/human_moves/gaits.gd")
const BYTES_PER_FRAME := CHANNELS * 3 * 2
static var layers: Dictionary = {}

static func read_layers() -> bool:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "KMD1":
		return false
	var parsed := {}
	while file.get_position() < file.get_length():
		var length := file.get_32()
		var count := file.get_16()
		if length < 1 or length > 128 or count < 3 or count > 900:
			return false
		var clip := file.get_buffer(length).get_string_from_ascii()
		var raw := file.get_buffer(count * BYTES_PER_FRAME)
		if raw.size() != count * BYTES_PER_FRAME or parsed.has(clip):
			return false
		var track := PackedVector3Array()
		for offset in range(0, raw.size(), 6):
			var value := Vector3(raw.decode_half(offset),raw.decode_half(offset+2),raw.decode_half(offset+4))
			if not value.is_finite(): return false
			track.append(value)
		parsed[clip] = track
	layers = parsed
	return not layers.is_empty()

## The same generated motion feeds close bodies and distant battle figures.
## Leave shaft directions, absolute grips, IK poles and finger curls to the solver.
static func pose(moves: RefCounted, t: float) -> Dictionary:
	var p: Dictionary = moves.pose(t).duplicate()
	var name: String = moves.spec.get("guide", "")
	if not layers.has(name):
		return p
	var data: PackedVector3Array = layers[name]
	var last := data.size() / CHANNELS - 1
	var frame := clampf(t, 0, 1) * last
	var i := mini(floori(frame), last - 1)
	var delta := PackedVector3Array()
	for channel in CHANNELS:
		var j := i * CHANNELS + channel
		delta.append(data[j].lerp(data[j + CHANNELS], frame - i))
	# Keep authored impact poses exact. Ease back to the generated follow-through.
	var weight := 0.78
	for k in moves.hits.size():
		if moves.hits[k]:
			weight *= smoothstep(0.0, 0.105, absf(t - moves.times[k]) * moves.spec.len)
	# On the long pike, slide the lead hand down the shaft while drawing
	# back across the right shoulder, then recover the wide grip at impact.
	if name == "w_pike_power_2":
		var windup := smoothstep(0.06, 0.19, t) * (1.0 - smoothstep(0.35, 0.47, t))
		p.two = lerpf(p.two, minf(0.40, p.two), windup)
	var walking := Clips.is_stride(name)
	var hip: Vector3 = p.get("hip", Vector3.ZERO)
	# Sitting, kneeling or lying down must retain the authored seat/ground height.
	var standing := smoothstep(-0.37, -0.18, hip.y)
	p.hip = hip + delta[0] * weight * standing
	for k in 3:
		var key: String = ["tilt","sp","nk"][k]
		var amount := weight * lerpf(0.48, 1.0, standing)
		p[key] = p.get(key, Vector3.ZERO) + delta[k+1] * amount
	for k in 2:
		var side := "l" if k == 0 else "r"
		if p.has("a"+side) and not p.has("h"+side) and not p.has("d"+side) and not p.has("two") and not p.has("fore"):
			p["a"+side] += delta[4+k] * weight
		if walking:
			# Modify only the airborne arc. Heel roll and toe-off also raise the
			# ankle, so subtract the pivot height before deciding it is free.
			var foot: Vector3 = p["f"+side]
			var toes: Vector3 = p["t"+side]
			var pivot := Gaits.pitch_offset(toes.x)
			var free := smoothstep(0.005, 0.055, foot.y - pivot.x)
			p["f"+side] = foot + delta[6+k] * weight * free
	return p

## Sample the *instant* of each contact even if it falls between frames.
## Distribute the other keys uniformly within each side of the impact.
static func phases(moves: RefCounted, count: int) -> PackedFloat64Array:
	var times := PackedFloat64Array([0.0])
	var start := 0
	for k in moves.hits.size() + 1:
		var end := count
		var phase := 1.0
		if k < moves.hits.size():
			if not moves.hits[k]: continue
			phase = moves.times[k]
			end = roundi(phase * count)
			if end <= start or end >= count: continue
		var prev := times[start]
		for i in range(start + 1, end + 1):
			times.append(lerpf(prev, phase, float(i-start) / (end-start)))
		start = end
	return times

## IK near a straight limb can switch bend planes in a single frame. Spread
## only excessive angular travel over neighbouring samples. Protect the exact
## endpoints. Keep strikes pinned when there is time to interpolate to them.
static func stabilize(samples: Array, moves: RefCounted, bones: Array, times: PackedFloat64Array) -> void:
	var last := samples.size() - 1
	var rate := deg_to_rad(52.0) * 30.0 * float(moves.spec.len)
	for bone in bones:
		var fixed := {0:true, last:true}
		for k in moves.hits.size():
			if not moves.hits[k]: continue
			var key := roundi(last * moves.times[k])
			var viable := true
			for other: int in fixed:
				var turn: float = samples[key][bone].angle_to(samples[other][bone])
				if turn > rate * absf(times[other] - times[key]): viable = false
			if viable: fixed[key] = true
		for sweep in 18:
			var changed := false
			for i in last:
				var j := i + 1
				var a: Quaternion = samples[i][bone]
				var b: Quaternion = samples[j][bone]
				var angle := a.angle_to(b)
				var limit := rate * (times[j] - times[i])
				if angle <= limit + 0.0001: continue
				var excess := 1.0 - limit / angle
				if not fixed.has(i):
					samples[i][bone] = a.slerp(b, excess if fixed.has(j) else excess * 0.5).normalized()
				if not fixed.has(j):
					samples[j][bone] = b.slerp(a, excess if fixed.has(i) else excess * 0.5).normalized()
				changed = true
			if not changed: break
		# A wrist can wind almost a full turn between two pinned poses.
		# Local averaging cannot unwind that path. Refit the shortest
		# feasible interval around the jump without crossing a contact.
		for i in last:
			var start := i
			var end := i + 1
			var turn: float = samples[start][bone].angle_to(samples[end][bone])
			if turn <= rate * (times[end]-times[start]) * 1.4: continue
			while turn > rate * (times[end]-times[start]):
				if fixed.has(start) and fixed.has(end): break
				if not fixed.has(start): start -= 1
				if not fixed.has(end): end += 1
				turn = samples[start][bone].angle_to(samples[end][bone])
			var from: Quaternion = samples[start][bone]
			for j in range(start+1,end):
				var u := inverse_lerp(times[start],times[end],times[j])
				samples[j][bone] = from.slerp(samples[end][bone],u).normalized()

static func limb_tracks(skeleton: Skeleton3D, bones: Array) -> Array:
	var result := []
	for i in bones.size():
		var bone := str(skeleton.get_bone_name(bones[i])).get_slice("_", 0)
		if bone in ["upperarm", "lowerarm", "hand", "thigh", "calf"]:
			result.append(i)
	return result
