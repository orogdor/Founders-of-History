extends RefCounted
## Inimeste liigutused: mis klippi inimene mingis tegevuses, mingi tööriistaga ja mis kiirusel mängib.
## Klipid on oma töö, kirjeldatud kaustas tools/human_moves (käed haaravad tööriista, jalad seisavad
## maas) ja küpsetatud skriptiga tools/human_moves/bake.gd failidesse
## assets/people/hc/animations/moves_{man,woman,child}.res. HumanMotion mängib neid mängu aja järgi.

static var libraries: Dictionary={}
const Rig=preload("res://scripts/human_rig.gd")
const Civic=preload("res://scripts/civic_gestures.gd")
const LIBRARY:="res://assets/people/hc/animations/moves_%s.res"
const ACTIVITY_SECONDS:={"saw":1.1,"mill":1.7,"mine":1.9,"forge":1.25,"bake":2.0,"pottery":4.8,
	"fishing":6.0,"study":4.6,"herd":5.2,"trade":4.2,"dig":2.6,"weave":2.4,"dress_stone":1.5,"sew":2.2}
## Klipid, mis mängivad ühe korra (ülejäänud korduvad).
const ONCE:=["death","sit_down","sit_up","get_up","hit","hit_back","wipe_brow","stretch","scratch","activity_sit_ground_down","activity_sit_ground_up"]
## Seisuasendid: igal inimesel üks, seemne järgi.
const IDLE:=["idle","idle","idle_hips","idle_arms","idle","idle_back","idle_hip"]
const IDLE_WOMAN:=["idle","idle_front","idle","idle_hip","idle_front","idle_arms"]
## Tööriist käes: seisab ja kõnnib tööriista järgi.
const TOOL_IDLE:={"axe":"idle_tool","pick":"idle_tool","hoe":"idle_tool","spade":"idle_tool","fork":"idle_tool","scythe":"idle_tool","staff":"lean_staff","spear":"stand_spear"}
const TOOL_WALK:={"axe":"walk_tool","pick":"walk_tool","hoe":"walk_tool","spade":"walk_tool","fork":"walk_tool","scythe":"walk_tool","net":"walk_patrol","staff":"walk_staff","spear":"walk_patrol","basket":"walk_water","jug":"walk_water"}
const BLEND:=0.3

## Töörütmid: tegevus -> lõikude jada [klipp, kordused]. Inimene käib jada läbi oma seemnest
## sõltuvast kohast; korduvate klippide kordusi muudetakse seemne järgi (±30 %), et sama töö
## tegijad ei liiguks ühes taktis ega korraks sama mustrit. Tühi nimi = inimese enda seisuasend.
## Puhkehetked on lühikesed: töö tempo ja tootmine ei muutu, see on ainult välimus.
const ROUTINES:={
	"chop":[["chop",5],["wipe_brow",1],["chop",4],["",0.4]],
	"mine":[["activity_mine",4],["lift_stone",1],["activity_mine",4],["wipe_brow",1]],
	"forge":[["activity_forge",6],["idle_look",0.5],["activity_forge",5],["bellows",3]],
	"build":[["hammer_wall",5],["fit_beam",1],["hammer_kneel",5],["measure",1],["plaster",2],["lift_stone",1]],
	"work":[["interact",2],["lift_stone",1],["interact",2],["push",2],["idle_look",0.5]],
	"gather":[["harvest",3],["pick_low",2],["harvest",2],["stretch",1]],
	"plant":[["plant",2],["sow",3],["plant",2],["stretch",1]],
	"farm":[["sow",4],["plant",2],["harvest",2],["stretch",1]],
	"water":[["water",4],["pour_water",1],["water",4],["wipe_brow",1]],
	"hunt":[["crouch",1],["throw",1],["look_far",0.6],["throw",1]],
	"fishing":[["activity_fishing",2],["hold_up",1],["activity_fishing",2],["look_far",0.5]],
	"herd":[["activity_herd",2],["look_far",1],["activity_herd",1],["idle_no",1]],
	"study":[["activity_study",3],["read_scroll",1],["activity_study",2],["listen",0.6]],
	"trade":[["activity_trade",2],["talk",1],["yes",1],["activity_trade",2],["listen",0.7]],
	"talk":[["talk",2],["yes",1],["listen",1],["talk_point",1],["",0.5],["talk_laugh",1],["talk",1]],
	"bench":[["sit",2],["sit_lean",1],["sit",1],["sit_talk",1]],
	"sit":[["activity_sit_ground",2],["activity_sit_talk",1],["activity_sit_knees",1],["activity_sit_warm",2],["activity_sit_ground",1]],
	"eat":[["activity_sit_eat",3],["activity_sit_drink",1],["activity_sit_eat",2],["activity_sit_talk",1]],
	"play":[["dance",3],["activity_clap",4],["dance_ring",3],["jump_joy",2]],
	"hungry":[["hungry",3],["rest_knees",2],["idle_no",1]],
	"warm":[["activity_sit_warm",3],["activity_sit_talk",1],["activity_sit_warm",2]],
	"cook":[["cook",4],["tend_fire",1],["cook",3]],
	"pray":[["pray_kneel",3],["pray_kneel",2]],
	"guard":[["idle_back",1],["idle_no",1],["look_far",1],["idle_hips",1]],
	"train":[["w_sword_ready",2],["w_sword_attack_1",2],["w_sword_attack_2",2],["w_sword_guard_1",1],["w_sword_attack_3",2],["w_sword_guard_2",1],["stretch",1],["jump_joy",3]],
	"saw":[["activity_saw",6],["wipe_brow",1]],
	"mill":[["activity_mill",6],["pour_grain",1]],
	"bake":[["activity_bake",5],["pour_grain",1],["activity_bake",4],["wipe_brow",1]],
	"pottery":[["activity_pottery",3],["idle_look",0.4]],
	"weave":[["activity_weave",5],["stretch",1]],
	"dress_stone":[["activity_dress_stone",6],["brush_off",1]],
	"sew":[["activity_sew",5],["activity_sew",3]],
	"dig":[["activity_dig",4],["wipe_brow",1],["activity_dig",3],["lift_stone",1]],
	"quest_pickup":[["pick_up",1]],
	"rescue":[["lift_stone",1]],
	"negotiate":[["bow",1],["talk",1],["yes",1]],
	"scout_around":[["look_far",1],["crouch",1]],
	"drive_off":[["activity_herd",1],["cheer_up",1]],
	"greet":[["greet",1],["talk",1]],
	"school":[["activity_sit_knees",1],["activity_sit_ground",2],["activity_sit_talk",1]],
	"fire_chat":[["activity_fire_chat",2],["sit_talk",1],["activity_fire_chat",1],["sit_lean",1]],
	"reins":[["crew_reins",1]],"reins_fast":[["crew_reins_fast",1]],"ram":[["crew_ram",1]],"wind":[["crew_wind",1]],"gun":[["crew_gun",1]],"belt":[["crew_belt",1]],"drive":[["crew_drive",1]],
	"stalk":[["crouch",2],["look_far",0.6]],
	"carry":[["idle",1]],
}
## Sama tegevus kindla tööriistaga (liik: HumanEquipment.STYLES).
const TOOL_ROUTINES:={
	"axe":{"chop":[["chop",5],["wipe_brow",1],["chop_low",4],["idle_tool",0.4]],"train":[["w_axe_ready",2],["w_axe_attack_1",2],["w_axe_attack_2",2],["w_axe_guard_1",1],["w_axe_attack_3",2]]},
	"pick":{"mine":[["activity_mine",5],["pry",2],["activity_mine",4],["idle_tool",0.5]],"dig":[["activity_mine",5],["pry",2],["wipe_brow",1]]},
	"saw":{"chop":[["saw_two",8],["wipe_brow",1],["saw_two",6]]},
	"engine_saw":{"chop":[["engine_saw",3],["idle_look",0.5]]},
	"drill":{"mine":[["drill",3],["idle_look",0.5]],"build":[["drill",3],["idle_look",0.5],["drill",2]],"work":[["drill",2],["idle_look",0.6]],"forge":[["drill",3],["idle_look",0.5]]},
	"hammer":{"build":[["hammer_wall",6],["idle_look",0.6],["hammer_kneel",6],["wipe_brow",1]],"forge":[["activity_forge",6],["idle_look",0.5],["activity_forge",5],["wipe_brow",1]],"work":[["hammer_kneel",4],["idle_look",0.6],["hammer_wall",4]]},
	"chisel":{"build":[["carve",5],["idle_look",0.6],["carve",4]],"work":[["carve",5],["idle_look",0.6]],"forge":[["carve",5],["idle_look",0.6]]},
	"tongs":{"forge":[["tongs",2],["wipe_brow",1],["tongs",1]],"work":[["tongs",2],["idle_look",0.6]]},
	"sickle":{"farm":[["reap",5],["stretch",1],["reap",4]],"plant":[["plant",2],["reap",3]],"gather":[["reap",4],["stretch",1]]},
	"hoe":{"farm":[["hoe",6],["wipe_brow",1],["hoe",5],["idle_tool",0.4]],"plant":[["hoe",5],["idle_tool",0.4]]},
	"spade":{"dig":[["activity_dig",4],["wipe_brow",1],["activity_dig",3],["idle_tool",0.4]],"farm":[["activity_dig",4],["idle_tool",0.4]],"plant":[["activity_dig",3],["idle_tool",0.4]]},
	"scythe":{"farm":[["scythe",7],["wipe_brow",1],["scythe",6]]},
	"fork":{"farm":[["pitchfork",4],["idle_tool",0.4]],"herd":[["pitchfork",3],["idle_tool",0.6]]},
	# Keep the shaft upright. Empty-handed fidgets swing it through the torso.
	"net":{"":[["stand_spear",2]],"fishing":[["dip_net",2],["look_far",0.5],["dip_net",2],["hold_up",1]]},
	"spear":{"":[["stand_spear",2]],"fishing":[["spear_fish",2],["hold_up",1],["spear_fish",2]],"hunt":[["crouch",1],["throw",1],["stand_spear",0.5],["throw",1]],"guard":[["stand_spear",2],["look_far",0.7]],
		"train":[["w_spear_ready",2],["w_spear_attack_1",2],["w_spear_attack_2",2],["w_spear_guard_1",1],["w_spear_attack_3",2]]},
	"staff":{"herd":[["activity_herd",2],["lean_staff",1],["activity_herd",1]],"study":[["lean_staff",1],["activity_herd",0.5]],"talk":[["lean_staff",1],["activity_herd",0.5]]},
	"basket":{"gather":[["pick_basket",3],["pick_basket_low",2],["pick_basket",2]],"farm":[["pick_basket",3],["pick_basket_low",2]],"trade":[["pick_basket",1],["activity_shopping",1]]},
	"jug":{"water":[["fill_jug",2],["idle_no",0.6],["fill_jug",1]]},
	"spindle":{"work":[["spin_thread",4],["idle_look",0.4]]},
}
const CHILD_ROUTINES:={
	"play":[["play_tag",3],["jump_joy",2],["play_ground",2],["dance",2],["dance_ring",2]],
	"sit":[["activity_sit_ground",1],["play_ground",1],["activity_sit_knees",1]],
	"talk":[["talk",1],["jump_joy",1],["talk_point",1],["listen",1]],
}
## Seisja („“): põhiseisund + aeg-ajalt ringivaatamine ja väike harjumus. Lastel hüplemine.
const IDLE_ROUTINE:=[["",2],["idle_no",1],["",2],["scratch",1],["",2],["stretch",1]]
const TOOL_IDLE_ROUTINE:=[["",2],["idle_no",0.6],["",2]]
const CHILD_IDLE_ROUTINE:=[["",2],["idle_no",1],["jump_joy",1],["",2]]
## Tegevusse sisenemine: enne korduvat klippi mängitakse üleminek (istuma laskumine).
const ENTER:={"fire_chat":"sit_down","relax":"sit_down","play_table":"sit_down","bench":"sit_down","sit":"activity_sit_ground_down","eat":"activity_sit_ground_down","warm":"activity_sit_ground_down","school":"activity_sit_ground_down"}
## Tegevusest väljumine paigal seistes (istumisest püsti tõusmine).
const EXIT:={"fire_chat":"sit_up","relax":"sit_up","play_table":"sit_up","bench":"sit_up","sit":"activity_sit_ground_up","eat":"activity_sit_ground_up","warm":"activity_sit_ground_up","school":"activity_sit_ground_up"}
## Žestid, mis algavad alati algusest (korduvad tööklipid algavad inimese oma kohast).
const GESTURES:=["yes","idle_no","throw","hold_up","lift_stone","fit_beam","measure","pour_grain","pour_water","brush_off","fill_jug","talk_point","talk_laugh","jump_joy","pry",
	"w_sword_attack_1","w_sword_attack_2","w_sword_attack_3","w_sword_guard_1","w_sword_guard_2","w_axe_attack_1","w_axe_attack_2","w_axe_attack_3","w_axe_guard_1","w_spear_attack_1","w_spear_attack_2","w_spear_attack_3","w_spear_guard_1"]
## These begin at the shot itself; the crew loads again afterwards (parts of the clip).
const START:={"crew_gun":0.55,"crew_wind":0.64,"crew_ram":0.42}
## Mitu meetrit maad katab üks tsükkel (kaks sammu) täiskasvanul, kelle suurus on 1; tools/human_moves/gaits.gd.
const STRIDES:={"walk":1.62,"walk_carry":1.36,"walk_shoulder":1.42,"walk_water":1.24,"walk_tool":1.6,"walk_staff":1.42,"walk_elder":0.98,"walk_formal":1.6,
	"walk_patrol":1.5,"walk_hurt":1.0,"walk_plough":1.2,"sneak":1.12,"jog":2.75,"jog_armed":2.7,"sprint":3.7,"panic":3.3,"skip":2.0,"crew_haul":1.0,"walk_lead":1.45}
static func is_stride(clip: String) -> bool:
	return STRIDES.has(clip) or (clip.begins_with("w_") and (clip.ends_with("_carry") or clip.ends_with("_run")))

static func stride(clip: String) -> float:
	if clip.ends_with("_carry") and clip.begins_with("w_"):return STRIDES.walk_formal
	if clip.ends_with("_run"):return STRIDES.jog_armed
	return float(STRIDES.get(clip,1.62))
## Liikumise kiiruse (m/s, täiskasvanul) piirid klipi valikuks: kiirem liikuja hakkab sörkima/jooksma.
const JOG_SPEED:=3.7
const SPRINT_SPEED:=5.3

## Weapon in the hand of the hero, a watchman or a recruit: tool "w_<family>" (combat_moves.FAMILIES).
## The same stance, march, run and blows as a soldier with that weapon.
static func weapon_routine(action: String,tool: String) -> Array:
	var a:=tool+"_attack_"
	match action:
		"attack":return [[a+"1",1],[tool+"_ready",0.3],[a+"2",1],[a+"3",1]]
		"train":return [[tool+"_ready",1],[a+"1",2],[a+"2",2],[tool+"_guard_1",1],[a+"3",2],[tool+"_guard_2",1]]
		"","guard":return [[tool+"_stand",3],[tool+"_ready",0.5]] if action=="guard" else [[tool+"_stand",1]]
		"cheer","drive_off":return [[tool+"_cheer",1]]
	return []

## Tegevuse töörütm selle inimese, tööriista ja vanuse järgi.
static func routine(action: String,child: bool,tool:="") -> Array:
	if tool.begins_with("w_"):
		var armed:=weapon_routine(action,tool)
		if not armed.is_empty():return armed
	if TOOL_ROUTINES.has(tool) and TOOL_ROUTINES[tool].has(action):return TOOL_ROUTINES[tool][action]
	if action.is_empty():return CHILD_IDLE_ROUTINE if child else TOOL_IDLE_ROUTINE if TOOL_IDLE.has(tool) else IDLE_ROUTINE
	if child and CHILD_ROUTINES.has(action):return CHILD_ROUTINES[action]
	if ROUTINES.has(action):return ROUTINES[action]
	if ACTIVITY_SECONDS.has(action) or Civic.SECONDS.has(action):return [["activity_"+action,1]]
	return [["interact",1]]

static func idle_for(seed: int,woman: bool,child: bool,tool:="") -> String:
	if child:return "idle"
	if tool.begins_with("w_"):return tool+"_stand"
	if TOOL_IDLE.has(tool):return TOOL_IDLE[tool]
	return pick(IDLE_WOMAN if woman else IDLE,seed)

## Liikumisklipp tegevuse, tööriista ja mõõdetud kiiruse järgi. size: inimese suurus (laps ~0,6).
static func locomotion(action: String,speed: float,seed: int,child: bool,current: String,tool:="",size:=1.0) -> String:
	if action=="carry":return "walk_carry"
	if action=="stalk":return "sneak"
	if action=="panic":return "panic"
	if action=="plough":return "walk_plough"
	if action=="hurt":return "walk_hurt"
	if action=="lead":return "walk_lead"
	if action=="haul":return "crew_haul"
	speed/=maxf(0.3,size)
	# hüsterees: juba sörkiv inimene jääb sörkima veidi aeglasemaltki
	var jog:=JOG_SPEED*(0.85 if current in ["jog","jog_armed","sprint"] or current.ends_with("_run") else 1.0)
	var sprint:=SPRINT_SPEED*(0.88 if current=="sprint" else 1.0)
	if tool.begins_with("w_"):return tool+("_run" if speed>jog else "_carry")
	if speed>sprint:return "sprint"
	if speed>jog:return "jog_armed" if TOOL_WALK.has(tool) else "jog"
	if child and (action=="play" or seed%3==0):return "skip"
	if action=="play":return "jog"
	return TOOL_WALK.get(tool,"walk")

static func library(path: String) -> AnimationLibrary:
	if not libraries.has(path):libraries[path]=load(path) if ResourceLoader.exists(path) else null
	return libraries[path]

## body: man, woman, boy, girl.
static func library_path(body: String) -> String:
	return LIBRARY%({"boy":"child","girl":"child","woman":"woman"}.get(body,"man"))

## Lisab kehale AnimationPlayeri (aega juhib HumanMotion mänguaja järgi). Tagastab null, kui
## luustik ei ole see, millele liigutused on tehtud.
static func attach(model: Node3D,body: String) -> AnimationPlayer:
	var lib:=library(library_path(body))
	if lib==null or model.get_node_or_null("Armature/Skeleton3D")==null:return null
	var skeleton:=model.get_node("Armature/Skeleton3D") as Skeleton3D
	if skeleton.find_bone("pelvis")<0 or skeleton.find_bone("middle_01_r")<0:return null
	var player:=AnimationPlayer.new();player.name="Clips"
	model.add_child(player)
	player.add_animation_library("",lib)
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return player

static func pick(list: Array,seed: int) -> String:
	return str(list[absi(seed)%list.size()])

## Lihtsa kauguskuju poosid (HumanMotion.calculate): kangur, kiviraidur ja õmbleja.
static func activity_pose(activity: String,t: float) -> Dictionary:
	var dip:=0.0
	var pose: Dictionary={"spine":Vector3(0.12,0,0),"head":Vector3(-0.06,0,0),
		"upperArm_L":Vector3(-0.48,0,0.12),"upperArm_R":Vector3(-0.48,0,-0.12),
		"forearm_L":Vector3(-0.7,0,0),"forearm_R":Vector3(-0.7,0,0)}
	match activity:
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
	if dip>0.0:
		for side in ["L","R"]:
			pose["thigh_"+side]=Vector3(-dip*3.1,0,0)
			pose["shin_"+side]=Vector3(dip*6.2,0,0)
			pose["foot_"+side]=Vector3(-dip*3.1,0,0)
	return {"poses":pose,"hip_y":0.50-dip*0.48}
