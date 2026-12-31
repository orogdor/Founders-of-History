extends RefCounted
## Camera-space weight shifts from the same baked movement as the visible hero.
## No skeleton, diffusion model or second animation player in first person.
const Clips := preload("res://scripts/human_clips.gd")
const PELVIS := NodePath("Armature/Skeleton3D:pelvis")
const STRIKE := {"sword":"sword", "axe":"axe", "club":"mace", "spear":"spear"}
static var curves := {}

static func sample(clip_name: String, phase: float) -> Vector3:
	if not curves.has(clip_name):
		var library := Clips.library(Clips.library_path("man"))
		if library == null or not library.has_animation(clip_name): return Vector3.ZERO
		var animation := library.get_animation(clip_name)
		var track := animation.find_track(PELVIS, Animation.TYPE_POSITION_3D)
		if track < 0: return Vector3.ZERO
		var origin := animation.position_track_interpolate(track, 0)
		if Clips.is_stride(clip_name):
			origin = Vector3.ZERO
			for i in 16:
				origin += animation.position_track_interpolate(track, animation.length*i/16.0)/16.0
		curves[clip_name] = [animation, track, origin]
	var row: Array = curves[clip_name]
	var clip: Animation = row[0]
	var offset := clip.position_track_interpolate(row[1], clip.length * phase) - Vector3(row[2])
	# HC pelvis parent uses Z up and -Y forward. The camera looks along -Z.
	return Vector3(-offset.x, offset.z, offset.y)

static func carry(phase: float, pace: float) -> Vector3:
	if pace < 0.001: return Vector3.ZERO
	var mix := smoothstep(0.90, 1.45, pace)
	var shift := sample("jog_armed" if mix >= 1.0 else "walk", phase)
	if mix > 0.0 and mix < 1.0:
		shift = shift.lerp(sample("jog_armed", phase), mix)
	return shift.limit_length(0.06) * Vector3(0.56, 0.26, 0.20)

static func strike(style: String, reverse: bool, phase: float) -> Vector3:
	if not STRIKE.has(style) or phase <= 0.0 or phase >= 1.0: return Vector3.ZERO
	# Keep the existing reticle contact window and the hand/weapon constraints.
	var weight := 1.0 - smoothstep(0.10, 0.18, phase) + smoothstep(0.26, 0.40, phase)
	var progress := remap(phase, 0.0, 0.2, 0.0, 0.48) if phase < 0.2 else remap(phase, 0.2, 1.0, 0.48, 1.0)
	var clip := "w_%s_attack_%d" % [STRIKE[style], 2 if reverse else 1]
	return sample(clip, progress).limit_length(0.22) * Vector3(0.35, 0.12, 0.14) * weight
