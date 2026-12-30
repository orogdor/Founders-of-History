extends RefCounted
## Retarget the armed orc's existing grip, leg work and recovery. Bone axes in
## Folk are actor-local (+Z forward, +Y up). Cache one clip per weapon and stroke.
const SOURCES:={"foot":["attack_1","attack_3"],"rider":["attack_2","power_1"],"giant":["power_2","attack_1"]}
const JOINTS:=["spine_01","spine_03","neck_01","upperarm_r","lowerarm_r","upperarm_l","hand_r"]

static func offset(bone:String,profile:String,t:float,sign_:float)->Vector3:
	var brace:=smoothstep(.0,.18,t)*(1.-smoothstep(.24,.45,t))
	var hit:=smoothstep(.22,.47,t)*(1.-smoothstep(.53,.87,t))
	var follow:=smoothstep(.47,.67,t)*(1.-smoothstep(.72,1.,t))
	var drive:=smoothstep(.23,.48,t)*(1.-smoothstep(.48,.66,t))
	var settle:=smoothstep(.56,.71,t)*(1.-smoothstep(.72,.99,t))
	var sweep:=sign_*(follow-brace+.31*drive-.16*settle)
	# Delay the weapon hand slightly behind the torso, then check the
	# wrist and bring the head back to the opponent during recovery.
	if bone=="hand_r":
		var bias:=-.13 if profile=="rider" else .19 if profile=="giant" else 0.
		return Vector3(bias*hit+.12*(brace-settle),-.09*sign_*drive,.075*sign_*settle)
	if bone=="neck_01" and profile=="foot":
		return Vector3(-.08*drive,-.14*sweep,.045*settle)
	match profile:
		"rider": # plant the shield, hook upwards, turn out of the charge
			match bone:
				"spine_01":return Vector3(.13*brace-.12*hit,.21*sweep,.13*follow)
				"spine_03":return Vector3(-.14*hit,.12*sweep,0)
				"neck_01":return Vector3(-.22*brace-.10*hit,0,0)
				"upperarm_l":return Vector3(-.3*brace,.14*hit,0)
				"upperarm_r":return Vector3(.20*brace-.46*hit,.13*follow,-.14*hit)
				"lowerarm_r":return Vector3(-.11*hit,0,-.18*brace)
		"giant": # duck under a high swing, cut at the knee, raise guard
			match bone:
				"spine_01":return Vector3(.26*brace+.24*hit,.24*sweep,-.21*brace)
				"spine_03":return Vector3(.17*hit-.15*follow,.12*sweep,0)
				"neck_01":return Vector3(-.46*brace-.33*hit-.20*follow,0,0)
				"upperarm_l":return Vector3(-.46*(brace+follow),0,.22*brace)
				"upperarm_r":return Vector3(.42*hit,.29*sweep,.12*hit)
				"lowerarm_r":return Vector3(.14*hit,.10*sweep,0)
		"foot": # short diagonal cut behind the shield
			match bone:
				"spine_01":return Vector3(.11*hit,.20*sweep,0)
				"spine_03":return Vector3(0,.14*sweep,.09*hit)
				"upperarm_l":return Vector3(-.18*brace,.19*hit,0)
				"upperarm_r":return Vector3(.14*hit,.17*sweep,-.11*brace)
				"lowerarm_r":return Vector3(0,.15*hit,0)
	return Vector3.ZERO

static func stroke(player:AnimationPlayer,family:String,profile:String,index:int)->String:
	if not SOURCES.has(profile) or not player.has_animation_library(""):return "attack"
	var which:=posmod(index,2)
	var name:="duel_%s_%s_%d"%[family,profile,which]
	var library:=player.get_animation_library("")
	if library.has_animation(name):return name
	var base:="w_%s_%s"%[family,SOURCES[profile][which]]
	if not library.has_animation(base):return "attack"
	var clip:Animation=library.get_animation(base).duplicate()
	clip.loop_mode=Animation.LOOP_NONE
	for track in clip.get_track_count():
		if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
		var bone:=str(clip.track_get_path(track).get_subname(0))
		if bone not in JOINTS:continue
		for k in clip.track_get_key_count(track):
			var t:=clip.track_get_key_time(track,k)/clip.length
			var turn:=offset(bone,profile,t,1. if which==0 else -1.)
			var original:Quaternion=clip.track_get_key_value(track,k)
			clip.track_set_key_value(track,k,(Quaternion.from_euler(turn)*original).normalized())
	library.add_animation(name,clip)
	return name
