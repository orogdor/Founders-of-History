extends RefCounted
## Liigutusteek uutele inimestele: Quaternius Universal Animation Library 1 ja 2 (CC0),
## üle kantud iga keha (mees, naine, poiss, tüdruk) luustikule skriptiga tools/retarget_ual.py.
## Fail: res://assets/people/animations/<keha>.glb. HumanMotion.apply valib siit mängu tegevusele klipi.

static var libraries: Dictionary={}
const Rig=preload("res://scripts/human_rig.gd")
const Civic=preload("res://scripts/civic_gestures.gd")
const ACTIVITY_SECONDS:={"saw":1.1,"mill":1.3,"mine":1.75,"forge":1.45,"bake":2.5,"pottery":2.4,
	"fishing":4.0,"study":3.4,"herd":4.5,"trade":2.6,"dig":1.7,"weave":2.4,"dress_stone":1.5,"sew":2.2}
## Maas istumine (teegi „sit“ eeldab tooli, mida külas pole): jalad ees, põlved üleval,
## istuma laskumine ja püsti tõusmine. Need on klipid, mitte mängu tegevused.
const GROUND_CLIPS:={"sit_ground":4.0,"sit_knees":4.6,"sit_eat":3.2,"sit_ground_down":1.15,"sit_ground_up":1.05}
const GROUND_ONCE:=["sit_ground_down","sit_ground_up"]
## Klipid, mis mängivad ühe korra (ülejäänud korduvad).
const ONCE:=["death","sit_down","sit_up","get_up","hit","hit_back","activity_sit_ground_down","activity_sit_ground_up"]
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

## Töörütmid: tegevus -> lõikude jada [klipp, kordused]. Inimene käib jada läbi oma seemnest
## sõltuvast kohast; korduvate klippide kordusi muudetakse seemne järgi (±30 %), et sama töö
## tegijad ei liiguks ühes taktis ega korraks sama mustrit. Ühekordsed klipid (pick_up, yes...)
## mängitakse üks kord. Kui klippi teegis pole, jäetakse lõik vahele.
## Puhkehetked (idle, idle_arms) on lühikesed: töö tempo ja tootmine ei muutu, see on ainult välimus.
const ROUTINES:={
	"chop":[["chop",5],["idle_arms",0.45],["chop",4],["idle",0.35]],
	"mine":[["activity_mine",4],["idle",0.3],["activity_mine",3],["idle_arms",0.35]],
	"forge":[["activity_forge",5],["interact",1],["activity_forge",4],["idle",0.3]],
	"build":[["activity_forge",4],["fix_kneel",1],["interact",2],["pick_up",1],["activity_forge",3],["interact",1]],
	"work":[["interact",2],["pick_up",1],["interact",2],["push",1],["idle",0.3]],
	"gather":[["harvest",2],["pick_up",1],["harvest",2],["idle_arms",0.3]],
	"plant":[["plant",2],["harvest",1],["plant",1]],
	"farm":[["plant",1],["harvest",2],["activity_dig",3],["idle",0.3]],
	"water":[["water",1],["idle",0.3]],
	"hunt":[["crouch",0.6],["throw",1],["idle_no",0.6],["throw",1]],
	"fishing":[["activity_fishing",2],["hold_up",1],["activity_fishing",2],["idle_no",0.5]],
	"herd":[["activity_herd",2],["hold_up",2],["idle_no",0.7],["idle_arms",0.5]],
	"study":[["activity_study",3],["talk",1],["activity_study",2],["yes",0.6]],
	"trade":[["activity_trade",2],["talk",1],["yes",0.6],["interact",1],["activity_trade",1]],
	"talk":[["talk",2],["yes",0.6],["talk",1],["idle_no",0.5],["idle_arms",0.7],["talk",1]],
	"bench":[["sit",1]],
	"sit":[["activity_sit_ground",3],["activity_sit_knees",2],["activity_sit_ground",2]],
	"eat":[["activity_sit_eat",3],["activity_sit_ground",1],["activity_sit_eat",2]],
	"play":[["dance",3],["throw",1],["yes",0.6],["dance",2],["idle_no",0.4]],
	"guard":[["shield_idle",2],["idle_no",1],["idle_arms",1.2],["shield_idle",1]],
	"train":[["sword_idle",1],["sword_a",2],["sword_b",2],["sword_block",1],["sword_c",1],["shield_bash",1],["sword_attack",1],["sword_idle",1]],
	"saw":[["activity_saw",6],["idle_arms",0.35]],
	"mill":[["activity_mill",6],["idle",0.3]],
	"bake":[["activity_bake",3],["pick_up",1],["activity_bake",2]],
	"pottery":[["activity_pottery",4],["idle",0.3]],
	"weave":[["activity_weave",4],["idle",0.28]],
	"dress_stone":[["activity_dress_stone",5],["idle_arms",0.25]],
	"sew":[["activity_sew",5],["activity_sew",3]],
	"dig":[["activity_dig",5],["idle_arms",0.35]],
	"stalk":[["crouch",2],["idle_no",0.5]],
	"carry":[["idle",1]],
}
## Seisja („“): põhiseisund + aeg-ajalt ringivaatamine. Lastel vahel hüplemine.
const IDLE_ROUTINE:=[["",3],["idle_no",1],["",2],["idle_arms",0.8]]
const CHILD_IDLE_ROUTINE:=[["",2],["idle_no",1],["dance",1],["",2]]
## Tegevusse sisenemine: enne korduvat klippi mängitakse üleminek (istuma laskumine).
const ENTER:={"fire_chat":"sit_down","relax":"sit_down","play_table":"sit_down","bench":"sit_down","sit":"activity_sit_ground_down","eat":"activity_sit_ground_down"}
## Tegevusest väljumine paigal seistes (istumisest püsti tõusmine).
const EXIT:={"fire_chat":"sit_up","relax":"sit_up","play_table":"sit_up","bench":"sit_up","sit":"activity_sit_ground_up","eat":"activity_sit_ground_up"}
## Žestid, mis algavad alati algusest (korduvad tööklipid algavad inimese oma kohast).
const GESTURES:=["pick_up","yes","idle_no","throw","shield_bash","sword_a","sword_b","sword_c","sword_attack","sword_block",
	"fix_kneel","push","hold_up","interact"]
## Liikumise kiiruse (m/s) piirid klipi valikuks: kiirem liikuja hakkab sörkima/jooksma.
const JOG_SPEED:=3.7
const SPRINT_SPEED:=5.3

## Lõigu klipp: tühi nimi = inimese enda seisuasend.
static func routine(action: String,child: bool) -> Array:
	if action.is_empty():return CHILD_IDLE_ROUTINE if child else IDLE_ROUTINE
	if ROUTINES.has(action):return ROUTINES[action]
	if ACTIVITY_SECONDS.has(action) or Civic.SECONDS.has(action):return [["activity_"+action,1]]
	return [[pick(WORK.get(action,["interact"]),0),1]]

## Liikumisklipp tegevuse ja mõõdetud kiiruse järgi.
static func locomotion(action: String,speed: float,seed: int,child: bool,current: String) -> String:
	if action=="carry":return "walk_carry"
	if action=="stalk":return "sneak"
	if action=="panic":return "sprint"
	# hüsterees: juba sörkiv inimene jääb sörkima veidi aeglasemaltki
	var jog:=JOG_SPEED*(0.85 if current in ["jog","sprint"] else 1.0)
	var sprint:=SPRINT_SPEED*(0.88 if current=="sprint" else 1.0)
	if speed>sprint:return "sprint"
	if speed>jog:return "jog"
	if action=="play" or (child and seed%3==0):return "jog"
	return "walk"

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
	if rig!=null and not lib.has_animation("activity_sit_ground"):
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
	if ACTIVITY_SECONDS.has(action) or Civic.SECONDS.has(action):return "activity_"+action
	return pick(WORK.get(action,["interact"]),seed)

static func add_activity_clips(lib: AnimationLibrary,model: Node3D,skeleton: Skeleton3D,rig: Variant) -> void:
	var skeleton_path:=str(model.get_path_to(skeleton))
	var hips: int=rig.index["hips"]
	var saved_hips:=skeleton.get_bone_pose_position(hips)
	var rotations: Dictionary={}
	for bone: int in rig.index.values():rotations[bone]=skeleton.get_bone_pose_rotation(bone)
	var seconds:=ACTIVITY_SECONDS.merged(GROUND_CLIPS).merged(Civic.SECONDS)
	for activity: String in seconds:
		var clip:=Animation.new()
		clip.length=seconds[activity]
		clip.loop_mode=Animation.LOOP_NONE if activity in GROUND_ONCE else Animation.LOOP_LINEAR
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

## Maas istumise poosid samas kujus nagu HumanMotion.calculate (hip_y 0,5 = püsti).
static func ground_pose(kind: String,t: float) -> Dictionary:
	var breath:=sin(t*TAU)
	var pose: Dictionary={}
	match kind:
		"knees":   # põlved üleval, käed ümber põlvede
			pose={"thigh_L":Vector3(-1.95,0,0.16),"thigh_R":Vector3(-1.95,0,-0.16),"shin_L":Vector3(2.05,0,0),"shin_R":Vector3(2.05,0,0),
				"foot_L":Vector3(0.15,0,0),"foot_R":Vector3(0.15,0,0),"spine":Vector3(0.32+0.02*breath,0,0),"chest":Vector3(0.08,0,0),
				"head":Vector3(-0.22,0.25*sin(t*TAU*2.0+0.5)*0.5,0),"upperArm_L":Vector3(-0.85,0,0.26),"upperArm_R":Vector3(-0.85,0,-0.26),
				"forearm_L":Vector3(-0.95,0,0),"forearm_R":Vector3(-0.95,0,0)}
			return {"poses":pose,"hip_y":0.115}
		"crouch":  # vahepealne kükk laskumisel ja tõusmisel
			pose={"thigh_L":Vector3(-1.45,0,0.1),"thigh_R":Vector3(-1.45,0,-0.1),"shin_L":Vector3(1.75,0,0),"shin_R":Vector3(1.75,0,0),
				"foot_L":Vector3(-0.3,0,0),"foot_R":Vector3(-0.3,0,0),"spine":Vector3(0.42,0,0),"head":Vector3(-0.25,0,0),
				"upperArm_L":Vector3(-0.55,0,0.2),"upperArm_R":Vector3(-0.35,0,-0.12),"forearm_L":Vector3(-0.4,0,0),"forearm_R":Vector3(-0.3,0,0)}
			return {"poses":pose,"hip_y":0.24}
		"stand":
			pose={"upperArm_L":Vector3(-0.11,0,0.08),"upperArm_R":Vector3(-0.11,0,-0.08),"forearm_L":Vector3(-0.23,0,0),"forearm_R":Vector3(-0.23,0,0)}
			return {"poses":pose,"hip_y":0.5}
	# jalad ees, üks põlv veidi kõverdatud, käed süles; pea vaatab rahulikult ringi
	var look:=sin(t*TAU)*0.35
	pose={"thigh_L":Vector3(-1.5,0,0.22),"thigh_R":Vector3(-1.38,0,-0.2),"shin_L":Vector3(0.1,0,0),"shin_R":Vector3(0.55,0,0),
		"foot_L":Vector3(0.25,0,0),"foot_R":Vector3(0.1,0,0),"spine":Vector3(0.14+0.015*breath,0.05*look,0),"chest":Vector3(0.02*breath,0,0),
		"head":Vector3(-0.05+0.03*sin(t*TAU*2.0),look,0),"upperArm_L":Vector3(-0.3,0,0.06),"upperArm_R":Vector3(-0.3,0,-0.06),
		"forearm_L":Vector3(-0.5,0,0),"forearm_R":Vector3(-0.5,0,0)}
	return {"poses":pose,"hip_y":0.1}

static func blend_pose(a: Dictionary,b: Dictionary,w: float) -> Dictionary:
	var pose: Dictionary={}
	for name in a.poses.keys()+b.poses.keys():
		pose[name]=(a.poses.get(name,Vector3.ZERO) as Vector3).lerp(b.poses.get(name,Vector3.ZERO),w)
	return {"poses":pose,"hip_y":lerpf(float(a.hip_y),float(b.hip_y),w)}

static func activity_pose(activity: String,t: float) -> Dictionary:
	if Civic.SECONDS.has(activity):return Civic.pose(activity,t)
	match activity:
		"sit_eat":
			# istub maas, kauss vasakus käes süles, parem käsi viib toidu suhu
			var r:=ground_pose("ground",t)
			var bite:=smoothstep(0.12,0.32,t)*(1.0-smoothstep(0.42,0.62,t))
			r.poses.upperArm_L=Vector3(-0.42,0,0.02);r.poses.forearm_L=Vector3(-1.35,0,0)
			r.poses.upperArm_R=Vector3(-0.38-0.45*bite,0,-0.04);r.poses.forearm_R=Vector3(-1.2-0.9*bite,0,0)
			r.poses.head=Vector3(0.12-0.2*bite,0,0);r.poses.spine=Vector3(0.2+0.06*bite,0,0)
			return r
		"sit_ground":return ground_pose("ground",t)
		"sit_knees":return ground_pose("knees",t)
		"sit_ground_down","sit_ground_up":
			var u:=t if activity=="sit_ground_down" else 1.0-t
			var ease:=u*u*(3.0-2.0*u)
			if ease<0.55:return blend_pose(ground_pose("stand",0),ground_pose("crouch",0),ease/0.55)
			return blend_pose(ground_pose("crouch",0),ground_pose("ground",0),(ease-0.55)/0.45)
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
		"weave":
			# One shuttle hand reaches across, followed by a short pull
			# against the cloth. Both movements share the loom's stroke.
			var slide:=smoothstep(.0,.30,t)-smoothstep(.58,.88,t)
			var pack:=smoothstep(.33,.51,t)*(1.0-smoothstep(.70,.97,t))
			pose.spine=Vector3(.34+pack*.17,(slide-.5)*.24,0)
			pose.head=Vector3(.19,slide*.31-.15,0)
			pose.upperArm_R=Vector3(-.75-pack*.14,.16-slide*.38,-.20)
			pose.upperArm_L=Vector3(-.68-pack*.17,.08+slide*.22,.20)
			pose.forearm_R=Vector3(-.89+slide*.53,0,0)
			pose.forearm_L=Vector3(-.61-pack*.38,0,0)
			dip=.07+pack*.025
		"dress_stone":
			# Left hand holds the chisel point; a compact downstroke
			# distinguishes masonry from felling, mining and smithing.
			var lift:=smoothstep(.085,.45,t)*(1.0-smoothstep(.46,.61,t))
			var hit:=smoothstep(.46,.61,t)*(1.0-smoothstep(.64,.89,t))
			pose.spine=Vector3(.32+hit*.17,.11*lift,0)
			pose.head=Vector3(.25+.07*hit,0,0)
			pose.upperArm_R=Vector3(-.63-lift*.79+hit*.12,0,-.10)
			pose.forearm_R=Vector3(-.89-lift*.40+hit*.45,0,0)
			pose.upperArm_L=Vector3(-.69,.12,.17)
			pose.forearm_L=Vector3(-.82,0,0)
			dip=.11+hit*.028
		"sew":
			var stitch:=smoothstep(.0,.28,t)*(1.0-smoothstep(.35,.68,t))
			var pull:=smoothstep(.37,.69,t)*(1.0-smoothstep(.72,.99,t))
			pose.spine=Vector3(.16+stitch*.07,.04-stitch*.064,0)
			pose.head=Vector3(.17+stitch*.12,-.14+.09*pull,0)
			# Keep the patch in front of the chest while the needle crosses
			# to the cloth, then pull the thread back away from the seam.
			pose.upperArm_L=Vector3(-.65,-.42,.09).lerp(Vector3(-.74,-.26,-.03),stitch).lerp(Vector3(-.60,-.46,.17),pull)
			pose.forearm_L=Vector3(-1.34,-.03,0).lerp(Vector3(-1.26,-.05,-.04),stitch)
			pose.hand_L=Vector3(.10-.08*stitch,0,.13+.07*pull)
			pose.upperArm_R=Vector3(-.32,.12,.63).lerp(Vector3(-.65,1.25,-.36),stitch).lerp(Vector3(-.70,-.12,.03),pull)
			pose.forearm_R=Vector3(-1.04,.20,.02).lerp(Vector3(-.95,-.14,0),stitch).lerp(Vector3(-1.29,.24,.04),pull)
			pose.hand_R=Vector3(.23*stitch-.20*pull,.05-.16*stitch,0)
			dip=.035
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
