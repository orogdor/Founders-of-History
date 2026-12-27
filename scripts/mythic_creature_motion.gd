extends RefCounted
## Orkide, goblinite ja trollide tegevuste liigutused (detailvaade).
##
## Mudelitel (assets/mythic/models) on 17 luuga skelett ja kuus põhiklippi (idle, walk, run, attack,
## sleep, death). Siin tehakse neist küla tegevuste klipid: põhiklipi hingamine/kõnd venitatakse
## tegevuse pikkuseks ja iga luu peale liidetakse tegevuse liigutus (x = ette/taha, y = keeramine,
## z = külgsuunas, maailma telgede järgi luu puhkeasendis). Puus laskub istudes, põlvitades ja kükitades.
## Klipid tehakse üks kord mudeli kohta (jagatud AnimationLibrary). Kõik on ainult välimus.
##
## Märgid: positiivne x painutab selgroogu/pead ette, negatiivne x tõstab jäseme ette/üles;
## positiivne y pöörab vasakule (mudeli +X poole); käe z: vasak +, parem - viib käe kehast eemale.

const Poses=preload("res://scripts/mythic_activity_poses.gd")
const Folk=preload("res://scripts/folk.gd")
const FPS:=20.0
## klipp -> [põhiklipp, pikkus sekundites, asend]. Asend: stand, sit, kneel, crouch.
const CLIPS:={
	"chop":["idle",1.5,"stand"],
	"smash":["idle",2.1,"stand"],
	"hammer":["idle",1.15,"stand"],
	"scrape":["idle",1.7,"stand"],
	"spar":["attack",1.7,"stand"],
	"lookout":["idle",4.2,"stand"],
	"stretch":["idle",4.8,"stand"],
	"push":["idle",2.2,"stand"],
	"lift":["idle",2.4,"stand"],
	"scoop":["idle",2.6,"stand"],
	"dance":["idle",1.3,"stand"],
	"tend":["idle",3.2,"kneel"],
	"dig":["idle",1.4,"kneel"],
	"rummage":["idle",2.6,"crouch"],
	"count":["idle",2.8,"crouch"],
	"tinker":["idle",2.4,"crouch"],
	"drum":["idle",1.0,"sit"],
	"sharpen":["idle",1.7,"sit"],
	"laugh":["idle",2.0,"sit"],
	"roast":["idle",3.2,"sit"],
	"gnaw":["idle",2.6,"sit"],
	"drink":["idle",3.4,"sit"],
	"shoulder":["walk",0.0,"stand"],
	"haul":["walk",0.0,"stand"],
	"sit_rest":["idle",5.0,"sit"],
	"eat_bowl":["idle",2.2,"sit"],
}
## Tööriist käes (vt tool_mesh): klipp -> tööriist.
const TOOLS:={"show_find":"coin","hone":"blade","parry":"club","lunge":"blade","feint":"blade","chop":"axe","hammer":"hammer","smash":"club","spar":"club","sharpen":"blade","gnaw":"bone",
	"drink":"cup","stir":"ladle","tend":"herbs","roast":"spit","tinker":"gadget","count":"coin","dig":"stick","drum":"stick","haul":"load","eat_bowl":"meat",
	"scoop":"bucket","water_walk":"bucket","pour":"bucket","lift":"load","shoulder":"boulder","signal":"horn","snatch":"sack","escape":"sack"}
## Kui palju käsi keha ette tuua (radiaanides), et tööd tehakse keha ees, mitte laiali kätega.
const INWARD:={"chop":.55,"smash":.5,"hammer":.45,"scrape":.55,"push":.45,"lift":.75,"scoop":.6,"tend":.7,"dig":.65,
	"rummage":.45,"count":.5,"tinker":.6,"drum":.45,"sharpen":.5,"roast":.4,"gnaw":.8,"drink":.5,"spar":.3,"shoulder":.2,
	"haul":.75,"sit_rest":.6,"eat_bowl":.6,"laugh":.35}
const BONES:=["root","leg_upper_L","leg_lower_L","foot_L","leg_upper_R","leg_lower_R","foot_R","spine","chest",
	"arm_upper_L","arm_lower_L","hand_L","arm_upper_R","arm_lower_R","hand_R","neck","head"]

## Mudelite käed on puhkeasendis ~40° kehast eemal (A-asend) ja jäid nii ka seistes ja kõndides.
## Lõdvestus toob õlavarre keha poole (radiaanides); suure kõhuga troll vähem, et käsi ei läheks kehast läbi.
const RELAX:={"orc":.42,"goblin":.45,"troll":.3}
const RELAX_CLIPS:=["idle","walk","run"]

## Toob põhiklippides (seis, kõnd, jooks) käed keha kõrvale. Teeb seda üks kord teegi kohta.
static func relax_arms(library: AnimationLibrary,skeleton: Skeleton3D,skeleton_path: String,kind: String) -> void:
	var amount: float=RELAX.get(kind,0.0)
	if amount<=0.0 or library.has_meta("arms_relaxed"):return
	library.set_meta("arms_relaxed",true)
	for clip_name in RELAX_CLIPS:
		if not library.has_animation(clip_name):continue
		var clip:=library.get_animation(clip_name)
		for bone in ["arm_upper_L","arm_upper_R"]:
			var index:=skeleton.find_bone(bone)
			if index<0:continue
			var axes:=skeleton.get_bone_global_rest(index).basis.orthonormalized().inverse()
			var turn:=Quaternion(axes*Vector3.BACK,(-1.0 if bone.ends_with("L") else 1.0)*amount)
			var path:=NodePath("%s:%s" % [skeleton_path,bone])
			var track:=clip.find_track(path,Animation.TYPE_ROTATION_3D)
			if track<0:
				track=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(track,path)
				clip.rotation_track_insert_key(track,0.0,skeleton.get_bone_rest(index).basis.get_rotation_quaternion())
			for key in clip.track_get_key_count(track):
				var q: Quaternion=clip.track_get_key_value(track,key)
				clip.track_set_key_value(track,key,(q*turn).normalized())

## Lisab puuduvad tegevusklipid mudeli liigutusteeki.
static func add_clips(library: AnimationLibrary,skeleton: Skeleton3D,skeleton_path: String,kind:="") -> void:
	if library.has_animation("chop"):return
	var thigh:=skeleton.find_bone("leg_lower_L");var shin:=skeleton.find_bone("foot_L")
	var thigh_len:=skeleton.get_bone_rest(thigh).origin.length() if thigh>=0 else .45
	var shin_len:=skeleton.get_bone_rest(shin).origin.length() if shin>=0 else .4
	var clips:=CLIPS.duplicate()
	for key:String in Poses.SHARED:
		if kind=="troll" and key in ["water_walk","pour","hone"]:continue
		clips[key]=Poses.SHARED[key]
	clips.merge(Poses.LOCAL.get(kind,{}))
	for name: String in clips:
		var spec: Array=clips[name]
		if not library.has_animation(spec[0]):continue
		library.add_animation(name,build(library.get_animation(spec[0]),skeleton,skeleton_path,name,float(spec[1]),str(spec[2]),thigh_len,shin_len,float(RELAX.get(kind,0.0)) if library.has_meta("arms_relaxed") else 0.0))

static func build(base: Animation,skeleton: Skeleton3D,skeleton_path: String,name: String,seconds: float,stance: String,thigh_len: float,shin_len: float,relaxed:=0.0) -> Animation:
	var length:=base.length if seconds<=0.0 else seconds
	var clip:=Animation.new();clip.length=length;clip.loop_mode=Animation.LOOP_LINEAR
	var base_name: String="attack" if name=="spar" else "idle"
	# Slow breathing and resting poses need fewer keys than tool strikes.
	var fps:=8. if name in ["slumber","tell","sit_rest","lookout","stretch","listen"] else FPS
	var keys:=maxi(8,int(ceil(length*fps)))
	# puusa langus asendi järgi (sama mõte kui mythic_world.gd istumisel)
	var drop: float={"sit":thigh_len*.9,"kneel":shin_len*.95,"crouch":(thigh_len+shin_len)*.42}.get(stance,0.0)
	for bone: String in BONES:
		var index:=skeleton.find_bone(bone)
		if index<0:continue
		var path:=NodePath("%s:%s" % [skeleton_path,bone])
		var source:=base.find_track(path,Animation.TYPE_ROTATION_3D)
		var rest:=skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
		var axes:=skeleton.get_bone_global_rest(index).basis.orthonormalized().inverse()
		var hinge:=Vector3.ZERO
		if bone.begins_with("arm_lower"):
			var along:=skeleton.get_bone_global_rest(index).basis.y.normalized()
			hinge=(axes*along.cross(Vector3.BACK)).normalized()
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(track,path)
		for k in keys+1:
			var time:=length*k/float(keys)
			var t:=time/length
			var at:=fposmod(t*base.length,base.length)
			var value: Quaternion=base.rotation_track_interpolate(source,at) if source>=0 else rest
			var d:=stance_pose(stance,bone)+gesture(name,bone,fposmod(t,1.0))
			# mudelite käed on puhkeasendis ~40° kehast eemal: töös tuuakse need keha ette
			# põhiklipp on juba lõdvestatud (relax_arms): sissepoole tuuakse ainult ülejäänu
			if bone.begins_with("arm_upper") and INWARD.has(name):d.z+=(-1.0 if bone.ends_with("L") else 1.0)*(float(INWARD[name])-relaxed*(1.0 if base_name in RELAX_CLIPS else 0.0))
			if not d.is_zero_approx():
				if hinge!=Vector3.ZERO:
					# küünarnukk on hing: kõverdub käe ja ettesuuna tasandis (käsi tuleb keha ette ja üles)
					value=value*Quaternion(hinge,-d.x)*Quaternion(axes*Vector3.UP,d.y)
				else:
					value=value*Quaternion(axes*Vector3.RIGHT,d.x)*Quaternion(axes*Vector3.UP,d.y)*Quaternion(axes*Vector3.BACK,d.z)
			clip.rotation_track_insert_key(track,time,value.normalized())
		if bone=="root":
			var position:=base.find_track(path,Animation.TYPE_POSITION_3D)
			var p_track:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(p_track,path)
			for k in keys+1:
				var time:=length*k/float(keys);var t:=time/length
				var p: Vector3=base.position_track_interpolate(position,fposmod(t*base.length,base.length)) if position>=0 else skeleton.get_bone_rest(index).origin
				p.y-=drop+lift(name,fposmod(t,1.0))*-thigh_len
				clip.position_track_insert_key(p_track,time,p)
	return clip

## Puusa kerkimine (+) või langus (-) reie pikkuse osades: hüpped, kükitamine löögil.
static func lift(name: String,t: float) -> float:
	match name:
		"dance":return .22*absf(sin(t*TAU*2.0))
		"chop":return -.12*strike(t)
		"smash":return -.3*strike(t)
		"lift","scoop":return -.55*bow(t)
		"laugh":return .04*absf(sin(t*TAU*4.0))
	return Poses.height(name,t)

## Hoog: tõste 0..0,55, kiire löök 0,55..0,68, siis puhkus.
static func raise(t: float) -> float:
	if t<.55:return smoothstep(0.0,.55,t)
	if t<.68:return 1.0-smoothstep(.55,.68,t)
	return 0.0
## Löögi järelvõnge (keha painutus) 0,6..0,95.
static func strike(t: float) -> float:
	return smoothstep(.58,.68,t)*(1.0-smoothstep(.72,.98,t))
## Kummardus ja tõus (tõstmine, ammutamine).
static func bow(t: float) -> float:
	return smoothstep(.05,.35,t)*(1.0-smoothstep(.6,.9,t))

static func stance_pose(stance: String,bone: String) -> Vector3:
	match stance:
		"sit":
			if bone.begins_with("leg_upper"):return Vector3(-1.45,0,0)
			if bone.begins_with("leg_lower"):return Vector3(1.5,0,0)
			if bone.begins_with("foot"):return Vector3(-.1,0,0)
		"kneel":   # vasak jalg ees (pöid maas), parem põlv maas
			match bone:
				"leg_upper_L":return Vector3(-1.45,0,.06)
				"leg_lower_L":return Vector3(1.45,0,0)
				"leg_upper_R":return Vector3(-.15,0,-.05)
				"leg_lower_R":return Vector3(1.55,0,0)
				"foot_R":return Vector3(.6,0,0)
		"crouch":
			if bone.begins_with("leg_upper"):return Vector3(-1.35,0,.25 if bone.ends_with("L") else -.25)
			if bone.begins_with("leg_lower"):return Vector3(2.0,0,0)
			if bone.begins_with("foot"):return Vector3(-.55,0,0)
	return Vector3.ZERO

## Tegevuse liigutus luu kaupa, t = 0..1 klipi pikkusest.
static func gesture(name: String,bone: String,t: float) -> Vector3:
	var s:=sin(t*TAU);var c:=cos(t*TAU)
	match name:
		"chop":   # kahe käega kirves üle pea ja alla ette
			var r:=raise(t);var h:=strike(t)
			match bone:
				"arm_upper_L":return Vector3(-.55-2.1*r,0,-.3)
				"arm_upper_R":return Vector3(-.55-2.1*r,0,.3)
				"arm_lower_L","arm_lower_R":return Vector3(-.35-.9*r,0,0)
				"spine":return Vector3(.08-.2*r+.45*h,0,0)
				"chest":return Vector3(-.1*r+.2*h,0,0)
				"head":return Vector3(.15+.1*h,0,0)
				"leg_upper_L","leg_upper_R":return Vector3(-.25*h,0,0)
				"leg_lower_L","leg_lower_R":return Vector3(.45*h,0,0)
		"smash":  # troll: nui kahe käega kivihunnikule, sügav kummardus
			var r:=raise(t);var h:=strike(t)
			match bone:
				"arm_upper_L":return Vector3(-.4-1.5*r,0,-.35)
				"arm_upper_R":return Vector3(-.4-1.5*r,0,.35)
				"arm_lower_L","arm_lower_R":return Vector3(-.25-1.1*r,0,0)
				"spine":return Vector3(.15-.3*r+.7*h,0,0)
				"chest":return Vector3(-.15*r+.25*h,0,0)
				"head":return Vector3(-.15*r+.2*h,0,0)
				"leg_upper_L":return Vector3(-.5*h-.2,0,.12)
				"leg_upper_R":return Vector3(-.5*h+.15,0,-.12)
				"leg_lower_L","leg_lower_R":return Vector3(.8*h+.1,0,0)
		"hammer": # parem käsi vasardab, vasak hoiab tööd alasil
			var r:=raise(t);var h:=strike(t)
			match bone:
				"arm_upper_R":return Vector3(-.5-1.85*r,0,-.12)
				"arm_lower_R":return Vector3(-.5-1.0*r+.25*h,0,0)
				"arm_upper_L":return Vector3(-.75,0,-.12)
				"arm_lower_L":return Vector3(-.9,0,0)
				"spine":return Vector3(.25+.12*h,0,0)
				"chest":return Vector3(0,.12*r,0)
				"head":return Vector3(.3,0,0)
		"scrape": # naha kaabitsemine raamil: mõlemad käed üles-alla
			match bone:
				"arm_upper_L","arm_upper_R":return Vector3(-1.05+.4*s,0,-.15 if bone.ends_with("L") else .15)
				"arm_lower_L","arm_lower_R":return Vector3(-.55-.35*s,0,0)
				"spine":return Vector3(.18+.1*s,0,0)
				"head":return Vector3(.1,0,0)
		"spar":   # harjutab puunuku vastu: jalad laias asendis, keha keerab löögiga
			match bone:
				"leg_upper_L":return Vector3(-.4,0,.12)
				"leg_lower_L":return Vector3(.45,0,0)
				"leg_upper_R":return Vector3(.3,0,-.12)
				"leg_lower_R":return Vector3(.25,0,0)
				"chest":return Vector3(0,.35*s,0)
				"spine":return Vector3(.15,.15*s,0)
				"arm_upper_L":return Vector3(-.6,0,.1)
				"arm_lower_L":return Vector3(-1.1,0,0)
		"lookout":# käsi silmade kohal, vaatab kaugusse ringi
			match bone:
				"arm_upper_R":return Vector3(-1.5,0,.5)
				"arm_lower_R":return Vector3(-2.1,0,0)
				"head":return Vector3(-.12,.65*s,0)
				"neck":return Vector3(0,.2*s,0)
				"chest":return Vector3(0,.2*s,0)
		"stretch":# troll siruttab käed üles, siis kratsib pead
			var up:=smoothstep(.0,.25,t)*(1.0-smoothstep(.4,.55,t))
			var scratch:=smoothstep(.5,.6,t)*(1.0-smoothstep(.9,1.0,t))
			match bone:
				"arm_upper_L":return Vector3(-2.3*up,0,.2*up)
				"arm_upper_R":return Vector3(-2.3*up-2.2*scratch,0,-.2*up+.3*scratch)
				"arm_lower_R":return Vector3(-.3*up-1.5*scratch+.35*sin(t*TAU*9.0)*scratch,0,0)
				"spine":return Vector3(-.25*up,0,0)
				"chest":return Vector3(-.15*up,0,0)
				"head":return Vector3(-.4*up+.2*scratch,0,.15*scratch)
		"push":   # troll lükkab kivirahnu: jalad taga, keha ette, käed ees, rütmiline tõuge
			match bone:
				"leg_upper_L":return Vector3(-.65,0,.1)
				"leg_lower_L":return Vector3(.7,0,0)
				"leg_upper_R":return Vector3(.35+.08*s,0,-.1)
				"leg_lower_R":return Vector3(.35,0,0)
				"spine":return Vector3(.55+.08*s,0,0)
				"chest":return Vector3(.15,0,0)
				"arm_upper_L","arm_upper_R":return Vector3(-1.45-.12*s,0,-.25 if bone.ends_with("L") else .25)
				"arm_lower_L","arm_lower_R":return Vector3(-.35,0,0)
				"head":return Vector3(-.35,0,0)
		"lift":   # kummardub, haarab koorma, tõuseb ja paneb uuesti maha
			var b:=bow(t)
			match bone:
				"spine":return Vector3(.85*b,0,0)
				"chest":return Vector3(.25*b,0,0)
				"leg_upper_L","leg_upper_R":return Vector3(-.75*b,0,0)
				"leg_lower_L","leg_lower_R":return Vector3(1.2*b,0,0)
				"arm_upper_L","arm_upper_R":return Vector3(-.6-.4*b,0,-.15 if bone.ends_with("L") else .15)
				"arm_lower_L","arm_lower_R":return Vector3(-.4,0,0)
				"head":return Vector3(-.2*b,0,0)
		"scoop":  # ammutab vett: kummardub, ämber alla ja üles
			var b:=bow(t)
			match bone:
				"spine":return Vector3(.95*b,0,0)
				"leg_upper_L","leg_upper_R":return Vector3(-.6*b,0,0)
				"leg_lower_L","leg_lower_R":return Vector3(.9*b,0,0)
				"arm_upper_R":return Vector3(-.3-.6*b,0,.1)
				"arm_lower_R":return Vector3(-.2,0,0)
				"arm_upper_L":return Vector3(-.4*b,0,-.1)
				"head":return Vector3(.2*b,0,0)
		"dance":  # goblin tantsib lõkke ümber: hüpped, käed üleval
			var l:=maxf(0.0,sin(t*TAU*2.0));var r:=maxf(0.0,-sin(t*TAU*2.0))
			match bone:
				"leg_upper_L":return Vector3(-.75*l,0,0)
				"leg_lower_L":return Vector3(1.1*l,0,0)
				"leg_upper_R":return Vector3(-.75*r,0,0)
				"leg_lower_R":return Vector3(1.1*r,0,0)
				"arm_upper_L":return Vector3(-2.2+.45*s,0,.35)
				"arm_upper_R":return Vector3(-2.2-.45*s,0,-.35)
				"arm_lower_L","arm_lower_R":return Vector3(-.5,0,0)
				"chest":return Vector3(0,.35*s,0)
				"head":return Vector3(-.15,-.2*s,.15*c)
		"tend":   # põlvitab ja hoolitseb taimede eest: käed maas, patsutab mulda
			match bone:
				"spine":return Vector3(.6+.05*s,0,0)
				"chest":return Vector3(.15,0,0)
				"arm_upper_L":return Vector3(-.75+.2*s,0,-.05)
				"arm_upper_R":return Vector3(-.75-.2*s,0,.05)
				"arm_lower_L","arm_lower_R":return Vector3(-.3,0,0)
				"head":return Vector3(.45,.15*sin(t*TAU*.5),0)
		"dig":    # goblin kaevab püüniseauku: käed vaheldumisi mulda
			match bone:
				"spine":return Vector3(.75,0,0)
				"arm_upper_L":return Vector3(-.75+.5*s,0,-.05)
				"arm_upper_R":return Vector3(-.75-.5*s,0,.05)
				"arm_lower_L":return Vector3(-.3-.4*maxf(0.0,s),0,0)
				"arm_lower_R":return Vector3(-.3-.4*maxf(0.0,-s),0,0)
				"head":return Vector3(.35,.15*s,0)
		"rummage":# sorib saaki: käed sobravad, vahel tõstab leiu silme ette
			var look:=smoothstep(.62,.72,t)*(1.0-smoothstep(.88,.98,t))
			var dig_:=1.0-look
			match bone:
				"spine":return Vector3(.55-.3*look,0,0)
				"arm_upper_L":return Vector3((-.9+.45*sin(t*TAU*3.0))*dig_-.4*look,0,-.1)
				"arm_upper_R":return Vector3((-.9-.45*sin(t*TAU*3.0))*dig_-1.35*look,0,.1)
				"arm_lower_L":return Vector3(-.4*dig_-.6*look,0,0)
				"arm_lower_R":return Vector3(-.4*dig_-1.8*look,0,0)
				"head":return Vector3(.35-.45*look,.25*look,.2*look)
		"count":  # loeb münte: vasak käsi peopesa ees, parem tõstab mündi korraga
			var tick:=absf(sin(t*TAU*2.5))
			match bone:
				"spine":return Vector3(.45,0,0)
				"arm_upper_L":return Vector3(-.85,0,-.2)
				"arm_lower_L":return Vector3(-1.35,0,0)
				"arm_upper_R":return Vector3(-.55-.4*tick,0,.15)
				"arm_lower_R":return Vector3(-.8-.6*tick,0,0)
				"head":return Vector3(.4+.08*tick,.12*sin(t*TAU*.5),0)
		"tinker": # nokitseb varastatud vidinaga: käed koos ees, kiired väikesed liigutused, pea viltu
			var f:=sin(t*TAU*4.0)
			match bone:
				"spine":return Vector3(.4,0,0)
				"arm_upper_L":return Vector3(-1.0+.08*f,0,-.28)
				"arm_upper_R":return Vector3(-1.0-.08*f,0,.28)
				"arm_lower_L":return Vector3(-1.3+.25*f,0,0)
				"arm_lower_R":return Vector3(-1.3-.25*f,0,0)
				"head":return Vector3(.35,.15*s,.22*sin(t*TAU*.5))
		"drum":   # istub ja trummeldab vaheldumisi kahe käega
			var l:=maxf(0.0,sin(t*TAU));var r:=maxf(0.0,-sin(t*TAU))
			match bone:
				"arm_upper_L":return Vector3(-.65-.35*l,0,-.1)
				"arm_upper_R":return Vector3(-.65-.35*r,0,.1)
				"arm_lower_L":return Vector3(-.9-.6*l,0,0)
				"arm_lower_R":return Vector3(-.9-.6*r,0,0)
				"spine":return Vector3(.18,0,0)
				"head":return Vector3(.1+.1*absf(s),0,0)
		"sharpen":# teritab tera: vasak hoiab tera risti, parem tõmbab luisku mööda
			match bone:
				"arm_upper_L":return Vector3(-.8,0,-.35)
				"arm_lower_L":return Vector3(-1.25,0,0)
				"arm_upper_R":return Vector3(-.75+.25*s,.2*s,.3)
				"arm_lower_R":return Vector3(-1.0-.35*s,0,0)
				"spine":return Vector3(.3,0,0)
				"head":return Vector3(.4,0,0)
		"laugh":  # istub, naerab: pea taha, õlad värisevad, käsi patsutab põlve
			var shake:=sin(t*TAU*6.0)
			match bone:
				"spine":return Vector3(-.12+.05*shake,0,0)
				"chest":return Vector3(-.1+.05*shake,0,0)
				"head":return Vector3(-.35+.08*shake,.2*s,0)
				"arm_upper_R":return Vector3(-.35,0,.1)
				"arm_lower_R":return Vector3(-.45-.45*absf(sin(t*TAU*2.0)),0,0)
				"arm_upper_L":return Vector3(-.2,0,.15)
		"roast":  # istub lõkke ääres ja keerab vardas liha
			match bone:
				"arm_upper_R":return Vector3(-1.0+.2*s,0,.15*c+.1)
				"arm_lower_R":return Vector3(-.55-.25*c,0,0)
				"arm_upper_L":return Vector3(-.85,0,-.1)
				"arm_lower_L":return Vector3(-.6,0,0)
				"spine":return Vector3(.25,0,0)
				"head":return Vector3(.15,0,0)
		"gnaw":   # närib kondit: mõlemad käed suu juures, pea rebib
			var tear:=smoothstep(.3,.45,t)*(1.0-smoothstep(.55,.75,t))
			match bone:
				"arm_upper_L":return Vector3(-1.05,0,-.3)
				"arm_upper_R":return Vector3(-1.05,0,.3)
				"arm_lower_L","arm_lower_R":return Vector3(-1.85+.2*tear,0,0)
				"head":return Vector3(.15+.3*tear,.25*s,.1*tear)
				"spine":return Vector3(.22,0,0)
		"drink":  # tõstab sarve suule ja joob pea taga
			var up:=smoothstep(.1,.35,t)*(1.0-smoothstep(.65,.85,t))
			match bone:
				"arm_upper_R":return Vector3(-.4-1.25*up,0,.2*up)
				"arm_lower_R":return Vector3(-.6-1.3*up,0,0)
				"arm_upper_L":return Vector3(-.3,0,.05)
				"arm_lower_L":return Vector3(-.5,0,0)
				"head":return Vector3(.1-.55*up,0,0)
				"spine":return Vector3(.15-.2*up,0,0)
		"haul":   # kannab koormat kõndides kahe käega keha ees
			match bone:
				"arm_upper_L","arm_upper_R":return Vector3(-.75,0,0)
				"arm_lower_L","arm_lower_R":return Vector3(-1.1,0,0)
				"spine":return Vector3(-.08,0,0)
				"head":return Vector3(-.05,0,0)
		"sit_rest": # istub, käed põlvedel, vaatab rahulikult ringi
			match bone:
				"arm_upper_L","arm_upper_R":return Vector3(-.55,0,0)
				"arm_lower_L","arm_lower_R":return Vector3(-.45,0,0)
				"spine":return Vector3(.2+.02*s,0,0)
				"head":return Vector3(.05,.45*sin(t*TAU),0)
		"eat_bowl": # istub ja sööb: parem käsi viib tüki suhu, vasak hoiab süles
			var bite:=smoothstep(.1,.3,t)*(1.0-smoothstep(.45,.65,t))
			match bone:
				"arm_upper_R":return Vector3(-.6-.5*bite,0,0)
				"arm_lower_R":return Vector3(-.7-1.15*bite,0,0)
				"arm_upper_L":return Vector3(-.6,0,0)
				"arm_lower_L":return Vector3(-.9,0,0)
				"head":return Vector3(.2-.15*bite,0,0)
				"spine":return Vector3(.22,0,0)
		"shoulder": # troll kannab kivirahnu õlal (kõnd)
			match bone:
				"arm_upper_R":return Vector3(-1.25,0,-.75)
				"arm_lower_R":return Vector3(-2.1,0,0)
				"arm_upper_L":return Vector3(-.2,0,.15)
				"head":return Vector3(.05,0,-.15)
				"spine":return Vector3(.1,0,-.06)
	return Poses.pose(name,bone,t)

# ---------------------------------------------------------------- tööriistad käes

## Names of the models in assets/mythic/tools where they differ.
const BODY:={"boulder":Vector3(-.55,1.86,.0),"bucket":Vector3(-.545,1.01,.26),"load":Vector3(0,1.20,.50)}
const OWN:={"club":"maul","gadget":"cog","load":"logs","bucket":"pail"}
## Tööriist paremasse kätte. Mõõdud olendi järgi (size = puusa kõrgus). Puit, kivi ja nahk
## kasutavad samu käsitsi maalitud tekstuure nagu külade hooned; terad on vormitud
## (väljapressitud kontuurid), mitte kastid.
static func tool_mesh(tool: String,size: float) -> Node3D:
	var root:=Node3D.new();root.name="Tool_"+tool
	var own: String=OWN.get(tool,tool)
	if ResourceLoader.exists("res://assets/mythic/tools/tool_"+own+".glb"):
		var piece: MeshInstance3D=load("res://scripts/folk_camp.gd").tool(own);var unit:=size/1.05;piece.scale=Vector3.ONE*unit*(.26 if tool=="boulder" else 1.)
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# What hangs from the hand hangs along the fingers.
		if tool=="sack":piece.basis=Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK).scaled(Vector3.ONE*unit)
		root.add_child(piece);return root
	var wood:=painted(Color("9a7a55"),"bark");var dark_wood:=painted(Color("6e5238"),"bark")
	var iron:=material(Color("7f858c"),.4);var bronze:=material(Color("a8773f"),.45)
	var stone:=painted(Color("9b968a"),"stone");var bone_:=material(Color("e9dfc6"),.8);var hide:=painted(Color("8a6a4c"),"hide")
	var k:=size
	match tool:
		"axe":
			part(root,cylinder(.024*k,.78*k,-1.0,8),wood,Vector3(0,0,0))
			# kirvetera: kaardus lõikeserv, kitsenev kael
			var blade:=PackedVector2Array([Vector2(0,-.05),Vector2(.07,-.07),Vector2(.17,-.12),Vector2(.2,-.02),Vector2(.2,.07),Vector2(.17,.15),Vector2(.07,.07),Vector2(0,.05)])
			part(root,prism(scaled(blade,k),.035*k),iron,Vector3(.012*k,.31*k,0))
			part(root,cylinder(.03*k,.07*k,-1.0,8),hide,Vector3(0,.27*k,0))   # sidumine
		"hammer":
			part(root,cylinder(.022*k,.48*k,-1.0,8),wood,Vector3(0,0,0))
			var head:=cylinder(.055*k,.2*k,.05*k,8);var h:=part(root,head,iron,Vector3(0,.24*k,0));h.rotation.z=PI*.5
		"club":
			part(root,cylinder(.03*k,.9*k,.075*k,8),dark_wood,Vector3(0,.1*k,0))
			for i in 4:   # oksakohad ja kivinaelad nuia otsas
				var a:=i*TAU/4.0+.4
				part(root,sphere(.035*k),stone,Vector3(cos(a)*.07*k,(.4+.06*(i%2))*k,sin(a)*.07*k))
		"blade":
			var sword:=PackedVector2Array([Vector2(-.025,0),Vector2(.025,0),Vector2(.02,.42),Vector2(0,.5),Vector2(-.02,.42)])
			part(root,prism(scaled(sword,k),.012*k),iron,Vector3(0,.05*k,0))
			part(root,box(Vector3(.12*k,.02*k,.03*k)),bronze,Vector3(0,.05*k,0))
			part(root,cylinder(.016*k,.12*k,-1.0,6),hide,Vector3(0,-.02*k,0))
		"bone":
			part(root,cylinder(.026*k,.36*k,.022*k,8),bone_,Vector3(0,0,0))
			for end in [-1.0,1.0]:
				part(root,sphere(.042*k),bone_,Vector3(.025*k,end*.18*k,0));part(root,sphere(.042*k),bone_,Vector3(-.025*k,end*.18*k,0))
		"horn":   # kaardus joogisarv: kolm kitsenevat lüli kaares, ots kitsas
			var r:=.045*k;var at:=Vector3.ZERO;var angle:=0.0
			for i in 4:
				var length:=.09*k
				var seg:=part(root,cylinder(r*.78,length,r,8),bone_ if i<3 else material(Color("4a3a2a"),.6),at+Vector3(sin(angle),cos(angle),0)*length*.5)
				seg.rotation.z=-angle
				at+=Vector3(sin(angle),cos(angle),0)*length;angle+=.35;r*=.78
		"spit":
			part(root,cylinder(.011*k,.9*k,-1.0,6),dark_wood,Vector3(0,0,0))
			var meat:=part(root,sphere(.09*k),painted(Color("8c4a2c"),"hide"),Vector3(0,.25*k,0));meat.scale=Vector3(1,1.5,1)
		"gadget":
			part(root,box(Vector3(.12*k,.08*k,.1*k)),bronze,Vector3(0,.04*k,0))
			var gear:=part(root,cylinder(.045*k,.02*k,-1.0,10),iron,Vector3(.06*k,.09*k,0))
			for i in 8:part(gear,box(Vector3(.016*k,.02*k,.016*k)),iron,Vector3(cos(i*TAU/8)*.05*k,0,sin(i*TAU/8)*.05*k))
		"sack":
			var body:=part(root,sphere(.30*k),hide,Vector3(0.,-.31*k,0.))
			body.scale=Vector3(.92,1.1,.75)
			part(root,cylinder(.1*k,.18*k,.19*k,8),hide,Vector3(0.,.04*k,0.))
			part(root,cylinder(.13*k,.065*k,.13*k,8),dark_wood,Vector3.ZERO)
		"coin":
			part(root,cylinder(.035*k,.01*k,-1.0,12),material(Color("d8b04a"),.3),Vector3(0,.02*k,0))
		"stick":
			part(root,cylinder(.016*k,.45*k,.012*k,6),wood,Vector3(0,.08*k,0))
		"load":   # halukimp nahkrihmaga
			for i in 3:
				var log_:=part(root,cylinder(.05*k,.55*k,-1.0,7),wood,Vector3((i-1)*.1*k,0,.12*k));log_.rotation.y=(i-1)*.08
			var band:=TorusMesh.new();band.inner_radius=.14*k;band.outer_radius=.16*k;band.rings=12;band.ring_segments=4
			var strap:=part(root,band,hide,Vector3(0,0,.12*k));strap.rotation.x=PI*.5;strap.scale=Vector3(1.05,1,.55)
		"boulder":
			var rock:=part(root,sphere(.24*k),stone,Vector3.ZERO);rock.scale=Vector3(1.1,.85,1.0)
		"meat":
			var chunk:=part(root,sphere(.07*k),painted(Color("8a4a32"),"hide"),Vector3(0,.05*k,0));chunk.scale=Vector3(1,.8,1.2)
		"bucket":
			part(root,cylinder(.1*k,.16*k,.12*k,10),wood,Vector3(0,-.12*k,0))
			var hoop:=TorusMesh.new();hoop.inner_radius=.105*k;hoop.outer_radius=.118*k;hoop.rings=14;hoop.ring_segments=4
			part(root,hoop,iron,Vector3(0,-.08*k,0))
	return root

static var _materials: Dictionary={}
static func material(c: Color,rough:=1.0) -> StandardMaterial3D:
	var key:=c.to_html()+str(rough)
	if not _materials.has(key):
		var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;m.metallic=.55 if rough<.6 else 0.0
		m.cull_mode=BaseMaterial3D.CULL_DISABLED;_materials[key]=m
	return _materials[key]
## Maalitud tekstuuriga materjal (bark, stone, hide ...) nagu külade hoonetel.
static func painted(c: Color,family: String) -> StandardMaterial3D:
	var key:=family+c.to_html()
	if not _materials.has(key):
		var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=1.0
		m.albedo_texture=preload("res://scripts/painted_building_materials.gd").texture(family,0)
		m.uv1_scale=Vector3(3,3,3);m.cull_mode=BaseMaterial3D.CULL_DISABLED;_materials[key]=m
	return _materials[key]
static func part(root: Node3D,mesh: Mesh,mat: Material,at: Vector3) -> MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(n)
	return n
static func cylinder(r: float,h: float,top:=-1.0,sides:=6) -> Mesh:
	var m:=CylinderMesh.new();m.bottom_radius=r;m.top_radius=r if top<0 else top;m.height=h;m.radial_segments=sides;m.rings=1;return m
static func box(size: Vector3) -> Mesh:
	var m:=BoxMesh.new();m.size=size;return m
static func sphere(r: float) -> Mesh:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2;m.radial_segments=8;m.rings=4;return m
static func scaled(points: PackedVector2Array,k: float) -> PackedVector2Array:
	var out:=PackedVector2Array()
	for p in points:out.append(p*k)
	return out
## Kumer kontuur XY-tasandil, välja pressitud Z suunas (paksus). Terade ja kirvepeade jaoks.
static func prism(outline: PackedVector2Array,thickness: float) -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half:=thickness*.5;var n:=outline.size()
	var centre:=Vector2.ZERO
	for p in outline:centre+=p
	centre/=n
	for side in [1.0,-1.0]:
		for i in n:
			var a:=outline[i];var b:=outline[(i+1)%n]
			st.set_normal(Vector3(0,0,side))
			# tera serv on õhem: keskpunkt paksem
			var tri:=[Vector3(centre.x,centre.y,half*side*1.4),Vector3(a.x,a.y,half*side),Vector3(b.x,b.y,half*side)]
			if side<0:tri=[tri[0],tri[2],tri[1]]
			for v in tri:st.set_uv(Vector2(v.x,v.y)*4.0);st.add_vertex(v)
	for i in n:
		var a:=outline[i];var b:=outline[(i+1)%n]
		var edge:=(b-a).normalized();var normal:=Vector3(edge.y,-edge.x,0)
		st.set_normal(normal)
		for v in [Vector3(a.x,a.y,half),Vector3(a.x,a.y,-half),Vector3(b.x,b.y,-half),Vector3(a.x,a.y,half),Vector3(b.x,b.y,-half),Vector3(b.x,b.y,half)]:
			st.set_uv(Vector2(v.x+v.z,v.y)*4.0);st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## Näitab käes selle klipi tööriista (teised peidetakse). Kinnitused tehakse esimesel vajadusel.
static func show_tool(model: Node3D,clip: String) -> void:
	var want: String=(model.get_meta("tools",{}) as Dictionary).get(clip,TOOLS.get(clip,""))
	if want in ["blade","club"] and bool(model.get_meta("armed",false)):want=""   # the own weapon is in hand
	var holder: Node3D=model.get_meta("tool_holder") if model.has_meta("tool_holder") else null
	if holder==null:
		if want.is_empty():return
		var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
		if skeleton==null:return
		var hand:=Folk.bone(skeleton,"hand_R")
		if hand<0:return
		var figure:=Folk.is_figure(skeleton)
		var attach:=BoneAttachment3D.new();attach.bone_name=skeleton.get_bone_name(hand);skeleton.add_child(attach)
		holder=Node3D.new();holder.name="Tools";attach.add_child(holder)
		# meie kehadel: vars suletud rusikas, väikesest sõrmest pöidla poole
		if figure:holder.transform=skeleton.get_bone_global_rest(hand).affine_inverse()*Folk.grip(skeleton,"r");holder.set_meta("fist",true)
		# luu Y on käe suund; vars risti käega, pea ette (kehast eemale)
		var hips:=skeleton.get_bone_global_rest(Folk.bone(skeleton,"leg_upper_L")).origin.y if Folk.bone(skeleton,"leg_upper_L")>=0 else 1.0
		holder.set_meta("size",hips)
		model.set_meta("tool_holder",holder)
	for child in holder.get_children():child.visible=child.name=="Tool_"+want
	# Loads are carried by the body, not by one fist: a boulder on the shoulder, logs before the chest, a pail at the side.
	for name: String in BODY:
		var held: Node3D=model.get_node_or_null("Tool_"+name)
		if held!=null:held.visible=want==name
	if BODY.has(want):
		if not model.has_node("Tool_"+want):
			var k:=float(holder.get_meta("size",1.0));var load:=tool_mesh(want,k);load.name="Tool_"+want;load.position=(BODY[want] as Vector3)*k/1.05;model.add_child(load)
		return
	if want.is_empty() or holder.has_node("Tool_"+want):return
	var tool:=tool_mesh(want,float(holder.get_meta("size",1.0)))
	# käe luu: +Y sõrmede poole; vars läheb läbi rusika luu X-telje suunas
	if not holder.has_meta("fist"):tool.rotation=Vector3(0,0,PI*.5);tool.position=Vector3(0,float(holder.get_meta("size",1.0))*.06,0)
	holder.add_child(tool)
