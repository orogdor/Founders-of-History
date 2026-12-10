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
const TOOLS:={"chop":"axe","hammer":"hammer","smash":"club","spar":"club","sharpen":"blade","gnaw":"bone",
	"drink":"horn","roast":"spit","tinker":"gadget","count":"coin","dig":"stick","drum":"stick","haul":"load","eat_bowl":"meat",
	"scoop":"bucket","lift":"load","shoulder":"boulder"}
## Kui palju käsi keha ette tuua (radiaanides), et tööd tehakse keha ees, mitte laiali kätega.
const INWARD:={"chop":.55,"smash":.5,"hammer":.45,"scrape":.55,"push":.45,"lift":.75,"scoop":.6,"tend":.7,"dig":.65,
	"rummage":.45,"count":.5,"tinker":.6,"drum":.45,"sharpen":.5,"roast":.4,"gnaw":.8,"drink":.5,"spar":.3,"shoulder":.2,
	"haul":.75,"sit_rest":.6,"eat_bowl":.6,"laugh":.35}
const BONES:=["root","leg_upper_L","leg_lower_L","foot_L","leg_upper_R","leg_lower_R","foot_R","spine","chest",
	"arm_upper_L","arm_lower_L","hand_L","arm_upper_R","arm_lower_R","hand_R","neck","head"]

## Lisab puuduvad tegevusklipid mudeli liigutusteeki.
static func add_clips(library: AnimationLibrary,skeleton: Skeleton3D,skeleton_path: String) -> void:
	if library.has_animation("chop"):return
	var thigh:=skeleton.find_bone("leg_lower_L");var shin:=skeleton.find_bone("foot_L")
	var thigh_len:=skeleton.get_bone_rest(thigh).origin.length() if thigh>=0 else .45
	var shin_len:=skeleton.get_bone_rest(shin).origin.length() if shin>=0 else .4
	for name: String in CLIPS:
		var spec: Array=CLIPS[name]
		if not library.has_animation(spec[0]):continue
		library.add_animation(name,build(library.get_animation(spec[0]),skeleton,skeleton_path,name,float(spec[1]),str(spec[2]),thigh_len,shin_len))

static func build(base: Animation,skeleton: Skeleton3D,skeleton_path: String,name: String,seconds: float,stance: String,thigh_len: float,shin_len: float) -> Animation:
	var length:=base.length if seconds<=0.0 else seconds
	var clip:=Animation.new();clip.length=length;clip.loop_mode=Animation.LOOP_LINEAR
	var keys:=maxi(8,int(ceil(length*FPS)))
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
			if bone.begins_with("arm_upper") and INWARD.has(name):d.z+=(-1.0 if bone.ends_with("L") else 1.0)*float(INWARD[name])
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
	return 0.0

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
	return Vector3.ZERO

# ---------------------------------------------------------------- tööriistad käes

## Tööriist paremasse kätte (vasak käsi: münt ja vidin). Mõõdud trolli/orki/goblini järgi (size = puusa kõrgus).
static func tool_mesh(tool: String,size: float) -> Node3D:
	var root:=Node3D.new();root.name="Tool_"+tool
	var wood:=material(Color("8a6b4a"));var metal:=material(Color("8d9096"),.45);var bone_:=material(Color("e7dcc2"))
	var k:=size
	match tool:
		"axe":
			part(root,cylinder(.025*k,.75*k),wood,Vector3(0,0,0))
			part(root,box(Vector3(.05*k,.16*k,.2*k)),metal,Vector3(0,.33*k,.09*k))
		"hammer":
			part(root,cylinder(.022*k,.45*k),wood,Vector3(0,0,0))
			part(root,box(Vector3(.09*k,.09*k,.16*k)),metal,Vector3(0,.22*k,0))
		"club":
			part(root,cylinder(.045*k,.85*k,.09*k),wood,Vector3(0,.1*k,0))
		"blade":
			part(root,box(Vector3(.018*k,.5*k,.06*k)),metal,Vector3(0,.12*k,0))
		"bone":
			part(root,cylinder(.03*k,.38*k),bone_,Vector3(0,0,0))
			part(root,sphere(.055*k),bone_,Vector3(0,.19*k,0));part(root,sphere(.055*k),bone_,Vector3(0,-.19*k,0))
		"horn":
			part(root,cylinder(.035*k,.3*k,.018*k),bone_,Vector3(0,.08*k,0))
		"spit":
			part(root,cylinder(.012*k,.9*k),wood,Vector3(0,0,0))
			part(root,sphere(.09*k),material(Color("7a3f26")),Vector3(0,.25*k,0))
		"gadget":
			part(root,box(Vector3(.12*k,.08*k,.1*k)),metal,Vector3(0,.04*k,0))
			part(root,cylinder(.03*k,.05*k),material(Color("b07a3a"),.5),Vector3(.06*k,.08*k,0))
		"coin":
			part(root,cylinder(.035*k,.012*k),material(Color("d8b04a"),.35),Vector3(0,.02*k,0))
		"stick":
			part(root,cylinder(.018*k,.45*k),wood,Vector3(0,.08*k,0))
		"load":   # puuhalgude kimp
			for i in 3:part(root,cylinder(.05*k,.55*k),wood,Vector3((i-1)*.1*k,0,.12*k))
		"boulder":
			part(root,sphere(.24*k),material(Color("8f8b80")),Vector3.ZERO)
		"meat":
			part(root,sphere(.07*k),material(Color("8a4a32")),Vector3(0,.05*k,0))
		"bucket":
			part(root,cylinder(.1*k,.16*k,.12*k),wood,Vector3(0,-.12*k,0))
	return root

static var _materials: Dictionary={}
static func material(c: Color,rough:=1.0) -> StandardMaterial3D:
	var key:=c.to_html()+str(rough)
	if not _materials.has(key):
		var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;m.metallic=.5 if rough<.6 else 0.0;_materials[key]=m
	return _materials[key]
static func part(root: Node3D,mesh: Mesh,mat: Material,at: Vector3) -> void:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(n)
static func cylinder(r: float,h: float,top:=-1.0) -> Mesh:
	var m:=CylinderMesh.new();m.bottom_radius=r;m.top_radius=r if top<0 else top;m.height=h;m.radial_segments=6;m.rings=1;return m
static func box(size: Vector3) -> Mesh:
	var m:=BoxMesh.new();m.size=size;return m
static func sphere(r: float) -> Mesh:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2;m.radial_segments=6;m.rings=3;return m

## Näitab käes selle klipi tööriista (teised peidetakse). Kinnitused tehakse esimesel vajadusel.
static func show_tool(model: Node3D,clip: String) -> void:
	var want: String=TOOLS.get(clip,"")
	var holder: Node3D=model.get_meta("tool_holder") if model.has_meta("tool_holder") else null
	if holder==null:
		if want.is_empty():return
		var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
		if skeleton==null:return
		var hand:=skeleton.find_bone("hand_R")
		if hand<0:return
		var attach:=BoneAttachment3D.new();attach.bone_name="hand_R";skeleton.add_child(attach)
		holder=Node3D.new();holder.name="Tools";attach.add_child(holder)
		# luu Y on käe suund; vars risti käega, pea ette (kehast eemale)
		var hips:=skeleton.get_bone_global_rest(skeleton.find_bone("leg_upper_L")).origin.y if skeleton.find_bone("leg_upper_L")>=0 else 1.0
		holder.set_meta("size",hips)
		model.set_meta("tool_holder",holder)
	for child in holder.get_children():child.visible=child.name=="Tool_"+want
	var shoulder_load: Node3D=model.get_node_or_null("Tool_boulder")
	if shoulder_load:shoulder_load.visible=want=="boulder"
	if want=="boulder":
		# kivirahn õlal: mudeli küljes parema õla kohal (kõnnil kõigub keha temaga koos piisavalt vähe)
		if shoulder_load==null:
			var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
			var shoulder:=skeleton.get_bone_global_rest(skeleton.find_bone("arm_upper_R")).origin
			var load:=tool_mesh("boulder",float(holder.get_meta("size",1.0)));load.name="Tool_boulder"
			var k:=float(holder.get_meta("size",1.0))
			load.position=Vector3(shoulder.x*1.45,shoulder.y+k*.29,0.0);model.add_child(load)
		return
	if want.is_empty() or holder.has_node("Tool_"+want):return
	var tool:=tool_mesh(want,float(holder.get_meta("size",1.0)))
	# käe luu: +Y sõrmede poole; vars läheb läbi rusika luu X-telje suunas
	tool.rotation=Vector3(0,0,PI*.5);tool.position=Vector3(0,float(holder.get_meta("size",1.0))*.06,0)
	holder.add_child(tool)
