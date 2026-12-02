extends RefCounted
## Liigutusteek uutele inimestele: Quaternius Universal Animation Library 1 ja 2 (CC0),
## üle kantud iga keha (mees, naine, poiss, tüdruk) luustikule skriptiga tools/retarget_ual.py.
## Fail: res://assets/people/animations/<keha>.glb. HumanMotion.apply valib siit mängu tegevusele klipi.

static var libraries: Dictionary={}
const Rig=preload("res://scripts/human_rig.gd")
const ACTIVITY_SECONDS:={"saw":1.1,"mill":1.3,"mine":1.75,"forge":1.45,"bake":2.5,"pottery":2.4,
	"fishing":4.0,"study":3.4,"herd":4.5,"trade":2.6,"dig":1.7}
## Klipid, mis mängivad ühe korra (ülejäänud korduvad).
const ONCE:=["death","sit_down","sit_up","get_up","hit","hit_back"]
## Mängu tegevus -> klipp (seistes). Mitu valikut: inimene saab oma seemne järgi ühe.
const WORK:={
	"chop":["chop"],
	"build":["fix_kneel","interact"],"work":["interact"],"trade":["interact"],
	"gather":["harvest"],"plant":["plant"],"farm":["plant","harvest"],"water":["water"],
	"fishing":["hold_up"],"hunt":["throw"],"study":["talk"],"herd":["hold_up"],
	"sit":["sit"],"eat":["eat"],"play":["dance"],"guard":["shield_idle","idle_arms"],"talk":["talk"],
	"train":["sword_a","sword_b","sword_c","sword_attack"],"carry":["idle"],"stalk":["crouch"],
}
const IDLE:=["idle","idle","idle","idle_arms","idle","idle_arms","idle_no"]
const BLEND:=0.3

static func library(body: String) -> AnimationLibrary:
	if libraries.has(body):return libraries[body]
	var lib: AnimationLibrary=null
	var path:=body if body.begins_with("res://") else "res://assets/people/animations/%s.glb" % body
	if ResourceLoader.exists(path):
		var scene: Node=(load(path) as PackedScene).instantiate()
		var player: AnimationPlayer=scene.find_child("AnimationPlayer",true,false)
		if player!=null and player.has_animation_library(""):
			lib=player.get_animation_library("")
			for name in lib.get_animation_list():
				lib.get_animation(name).loop_mode=Animation.LOOP_NONE if name in ONCE else Animation.LOOP_LINEAR
		scene.free()
	libraries[body]=lib
	return lib

## body: keha nimi (man, woman, ...) või liigutusteegi faili tee (res://...).
## Lisab kehale AnimationPlayeri (aega juhib HumanMotion mänguaja järgi). Tagastab null, kui teeki pole.
static func attach(model: Node3D,body: String) -> AnimationPlayer:
	var lib:=library(body)
	if lib==null:return null
	var skeleton:=Rig.find_skeleton(model)
	var rig: Variant=Rig.of(skeleton)
	if rig!=null and not lib.has_animation("activity_saw"):
		add_activity_clips(lib,model,skeleton,rig)
	var player:=AnimationPlayer.new();player.name="Clips"
	model.add_child(player)
	player.add_animation_library("",lib)
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return player

static func pick(list: Array,seed: int) -> String:
	return str(list[absi(seed)%list.size()])

## Klipp tegevuse järgi.
static func clip_for(moving: bool,action: String,seed: int,child: bool) -> String:
	if moving:
		if action=="carry":return "walk_carry"
		if action=="stalk":return "sneak"
		if action=="panic":return "sprint"
		if action=="play" or (child and seed%3==0):return "jog"
		return "walk"
	if action.is_empty():return pick(IDLE,seed)
	if ACTIVITY_SECONDS.has(action):return "activity_"+action
	return pick(WORK.get(action,["interact"]),seed)

static func add_activity_clips(lib: AnimationLibrary,model: Node3D,skeleton: Skeleton3D,rig: Variant) -> void:
	var skeleton_path:=str(model.get_path_to(skeleton))
	var hips: int=rig.index["hips"]
	var saved_hips:=skeleton.get_bone_pose_position(hips)
	var rotations: Dictionary={}
	for bone: int in rig.index.values():rotations[bone]=skeleton.get_bone_pose_rotation(bone)
	for activity: String in ACTIVITY_SECONDS:
		var clip:=Animation.new()
		clip.length=ACTIVITY_SECONDS[activity]
		clip.loop_mode=Animation.LOOP_LINEAR
		var tracks: Dictionary={}
		for bone: int in rotations:
			var track:=clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track,NodePath(skeleton_path+":"+skeleton.get_bone_name(bone)))
			tracks[bone]=track
		var position:=clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(position,NodePath(skeleton_path+":"+skeleton.get_bone_name(hips)))
		for sample in 33:
			var t:=float(sample)/32.0
			rig.apply_pose(activity_pose(activity,t))
			for bone: int in tracks:
				clip.rotation_track_insert_key(tracks[bone],t*clip.length,skeleton.get_bone_pose_rotation(bone))
			clip.position_track_insert_key(position,t*clip.length,skeleton.get_bone_pose_position(hips))
		lib.add_animation("activity_"+activity,clip)
	for bone: int in rotations:skeleton.set_bone_pose_rotation(bone,rotations[bone])
	skeleton.set_bone_pose_position(hips,saved_hips)

static func activity_pose(activity: String,t: float) -> Dictionary:
	var wave:=sin(t*TAU)
	var roll:=cos(t*TAU)
	var dip:=0.0
	var pose: Dictionary={"spine":Vector3(0.12,0,0),"head":Vector3(-0.06,0,0),
		"upperArm_L":Vector3(-0.48,0,0.12),"upperArm_R":Vector3(-0.48,0,-0.12),
		"forearm_L":Vector3(-0.7,0,0),"forearm_R":Vector3(-0.7,0,0)}
	match activity:
		"saw":
			pose.spine=Vector3(0.34+wave*0.055,wave*0.13,0)
			pose.upperArm_R=Vector3(-0.89+wave*0.30,0,-0.12)
			pose.forearm_R=Vector3(-0.68-wave*0.46,0,0)
			pose.upperArm_L=Vector3(-0.70,0,0.12)
			dip=0.07
		"mill","pottery":
			var grind:=activity=="mill"
			pose.spine=Vector3((0.37 if grind else 0.53)+roll*0.035,wave*0.13 if grind else 0.02,0)
			pose.head=Vector3(0.16,0,0)
			pose.upperArm_R=Vector3(-0.77+wave*0.15,roll*0.18,-0.12)
			pose.upperArm_L=Vector3(-0.77+(wave if grind else -wave)*0.15,roll*0.18,0.12)
			pose.forearm_R=Vector3(-0.62+roll*0.19,0,0)
			pose.forearm_L=Vector3(-0.62+roll*0.19,0,0)
			dip=0.09 if grind else 0.19
		"mine","forge","dig":
			var wind:=smoothstep(0.04,0.47,t)*(1.0-smoothstep(0.48,0.64,t))
			var strike:=smoothstep(0.49,0.64,t)*(1.0-smoothstep(0.65,0.94,t))
			var reach: float={"mine":1.66,"forge":1.04,"dig":0.69}[activity]
			pose.spine=Vector3(0.15+strike*0.32,wind*0.16-strike*0.14,0)
			pose.upperArm_R=Vector3(-0.68-wind*reach+strike*0.38,0,-0.12)
			pose.forearm_R=Vector3(-0.72-wind*0.5+strike*0.24,0,0)
			pose.upperArm_L=Vector3(-0.66-wind*(reach*0.78 if activity!="forge" else 0.0),0,0.14)
			dip=0.04+0.055*strike
		"bake","trade":
			var offer:=smoothstep(0.1,0.43,t)*(1.0-smoothstep(0.62,0.95,t))
			pose.spine=Vector3(0.08+offer*(0.39 if activity=="bake" else 0.13),0,0)
			pose.upperArm_R=Vector3(-0.47-0.64*offer,0,-0.11)
			pose.upperArm_L=Vector3(-0.45-0.57*offer,0,0.11)
			pose.forearm_R=Vector3(-1.26+0.73*offer,0,0)
			pose.forearm_L=pose.forearm_R
			dip=0.035*offer
		"fishing":
			var cast:=smoothstep(0.12,0.31,t)*(1.0-smoothstep(0.32,0.47,t))
			var reel:=smoothstep(0.56,0.67,t)*(1.0-smoothstep(0.92,1.0,t))
			pose.spine=Vector3(0.09-cast*0.18,cast*0.25,0)
			pose.upperArm_R=Vector3(-0.92-1.30*cast,0,-0.15)
			pose.forearm_R=Vector3(-0.62-0.54*cast,0,0)
			pose.forearm_L=Vector3(-0.91+reel*sin(t*TAU*4.0)*0.32,0,0)
		"study","herd":
			var gesture:=smoothstep(0.24,0.46,t)*(1.0-smoothstep(0.69,0.96,t))
			pose.head=Vector3(0.22 if activity=="study" else -0.02,wave*0.27,0.0)
			pose.upperArm_R=Vector3(-0.46-gesture*(0.65 if activity=="study" else 1.04),0,-0.12-0.24*gesture)
			pose.forearm_R=Vector3(-0.8-0.4*gesture,0,0)
			pose.forearm_L=Vector3(-1.15 if activity=="study" else -0.58,0,0)
	if dip>0.0:
		for side in ["L","R"]:
			pose["thigh_"+side]=Vector3(-dip*3.1,0,0)
			pose["shin_"+side]=Vector3(dip*6.2,0,0)
			pose["foot_"+side]=Vector3(-dip*3.1,0,0)
	return {"poses":pose,"hip_y":0.50-dip*0.48}
