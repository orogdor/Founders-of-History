extends RefCounted
const Strikes=preload("res://scripts/battle_strikes.gd")
## Relvatüüpide võitlusliigutused lihtsatel sõdurikujudel: rünnakud, kaitsed, laadimine, valvelolek,
## hoiakud ja kandmine (ainult välimus). Liigutused on küpsetatud failis MOVES üldiste luunimedega
## (B keha, C rind, H pea, UR/FR/HR parem õlavars/küünarvars/käsi, UL/FL/HL vasak, TL/SL TR/SR
## reis ja säär) ja saavad siin iga sõduriluustiku enda luunimed (teek "arms", nt
## "arms/spear_attack_2"). Lähedalt nähtav inimene mängib sama liigutust oma teegist ("w_spear_attack_2").

const BONES:={"B":["body","hips"],"C":["chest"],"H":["head"],"UR":["upperArm_R"],"FR":["forearm_R"],"HR":["hand_R"],
	"UL":["upperArm_L"],"FL":["forearm_L"],"HL":["hand_L"],"TL":["thigh_L"],"SL":["shin_L"],"TR":["thigh_R"],"SR":["shin_R"]}
const UPPER:=["C","H","UR","FR","HR","UL","FL","HL"]
const ATTACK_LENGTH:=0.72
const GUARD_LENGTH:=0.62
## Relvad, mille kandmisel kõndides on oma klipp, ja rivi hoiakud relvatüübi kaupa.
const CARRY:=["pike","polearm","spear","javelin","gun","crossbow","sword","axe","mace","bow"]
const HOLDS:={"spear":["wall","brace"],"javelin":["wall"],"pike":["brace","wall"],"polearm":["brace","wall"],"sword":["wall"],"axe":["wall"],"mace":["wall"]}
## Kaugrelva uuesti laadimine pärast lasku (vibu: uus nool, amb: vinnastamine, püss: laadimisvarras).
const RELOAD_LENGTHS:={"bow":1.1,"crossbow":1.5,"gun":1.8}
## Relvatüübid ja löögi hetk igas rünnakus (sekundites). Liigutused ise: tools/human_moves/arms.gd,
## küpsetatud faili MOVES (lihtsad sõdurikujud) ja inimeste liigutusteeki (klipid "w_<relv>_…").
const FAMILIES:={
	"spear":{"attack":[0.33,0.36,0.34],"guard":[0.14,0.14]},
	"javelin":{"attack":[0.40,0.33,0.34],"guard":[0.14,0.14]},
	"pike":{"attack":[0.36,0.36,0.36],"guard":[0.22,0.15]},
	"polearm":{"attack":[0.39,0.34,0.42],"guard":[0.15,0.15]},
	"sword":{"attack":[0.34,0.35,0.32],"guard":[0.14,0.14]},
	"axe":{"attack":[0.368,0.378,0.35],"guard":[0.14,0.14]},
	"mace":{"attack":[0.38,0.39,0.35],"guard":[0.14,0.14]},
	"sling":{"attack":[0.42,0.44,0.33],"guard":[0.15,0.16]},
	"bow":{"attack":[0.50,0.28,0.48],"guard":[0.15,0.16],"reload":[0.36]},
	"crossbow":{"attack":[0.42,0.46,0.34],"guard":[0.15,0.16],"reload":[0.80]},
	"gun":{"attack":[0.42,0.46,0.34],"guard":[0.15,0.16],"reload":[0.52]},
	"lance":{"attack":[0.31,0.36,0.38],"guard":[0.15,0.15]},
}
const MOVES:="res://assets/soldiers/arms_moves.res"

static var libraries: Dictionary={}

# Re-time a stroke in two pieces, pinning its authored impact and both
# endpoints. The back-swing gathers force, the edge accelerates into contact
# and the follow-through slows as the weapon is brought back under control.
static func stroke_time(t:float,hit:float,duration:float,weight:float)->float:
	var phase:=clampf(t,0.,duration)
	if phase<hit:
		var u:=phase/hit
		return phase-hit*weight*u*u*(1.-u)
	var v:=(phase-hit)/maxf(.001,duration-hit)
	return phase+(duration-hit)*weight*v*(1.-v)*(1.-v)

static func clip(family: String,action: String,number: int) -> String:
	return "arms/%s_%s_%d" % [family,action,number]

## Valvel olek lähivõitluses löökide vahel (kordub): relvatüübi ootepoos, kerge hingamine ja raskuse nihe.
## Vibu: nool on vinnas tõmbe algusest vabastuseni (sekundites rünnaku alguse suhtes).
const NOCK_WINDOWS:={1:[0.1,0.53],2:[0.06,0.29],3:[0.12,0.5]}
## Heiteoda: vise lahkub käest (rünnaku number -> aeg); oda ilmub tagasi klipi lõpus (uus kimbust).
const THROW_RELEASE:={1:0.4,3:0.34,4:0.36}

static func carry_clip(family: String) -> String:
	return "arms/%s_carry" % family

## Kandekõnd: mudeli enda "walk" klipp, kus käed hoiavad relva kandeasendis.
static func add_carry(library: AnimationLibrary,walk: Animation,skeleton: Skeleton3D,path: String,families: Array) -> void:
	for family in families:
		var name:="%s_carry"%family
		if not CARRY.has(family) or library.has_animation(name):continue
		var pose:=moves().get_animation(name)
		var anim:=walk.duplicate(true) as Animation
		anim.loop_mode=Animation.LOOP_LINEAR
		for short in ["UR","FR","HR","UL","FL","HL"]:
			var bone_name:=bone_for(skeleton,short)
			if bone_name.is_empty():continue
			var track:=anim.find_track(NodePath(path+":"+bone_name),Animation.TYPE_ROTATION_3D)
			if track>=0:anim.remove_track(track)
			track=anim.add_track(Animation.TYPE_ROTATION_3D);anim.track_set_path(track,NodePath(path+":"+bone_name))
			var source:=pose.find_track(NodePath("Moves:"+short),Animation.TYPE_ROTATION_3D)
			for i in 9:anim.rotation_track_insert_key(track,anim.length*i/8.0,pose.rotation_track_interpolate(source,pose.length*i/8.0))
		library.add_animation(name,anim)

static func ready_clip(family: String) -> String:
	return "arms/%s_ready" % family
const READY_LENGTH:=1.3

static func length(action: String,family:="") -> float:
	if action=="reload":return float(RELOAD_LENGTHS.get(family,1.2))
	return ATTACK_LENGTH if action=="attack" else GUARD_LENGTH

## Rünnaku valik: kaugrelvad lasevad kaugele (1-2), lähedal kasutavad lähivõitluse liigutust (3).
## Heiteoda: kaugel vise (1 või 3), lähedal torge (2). Lähivõitlusrelvad vahelduvad (1-3).
static func attack_number(family: String,distance: float,roll: int) -> int:
	var close:=distance>=0.0 and distance<3.4
	match family:
		"bow":return 1+posmod(roll,3) if not close else 1+posmod(roll,2)
		"sling":return 1+posmod(roll,3)
		"crossbow","gun":return 3 if close else 1+posmod(roll,2)
		"javelin":return 2 if close else [1,3][posmod(roll,2)]
	return 1+posmod(roll,3)

## In a hybrid loadout the contact and projectile pools are disjoint.
## Distance alone is not reliable: a point-blank shot can still be ranged.
const HYBRID:=["javelin","bow","crossbow","gun","sling"]
const FLASH_AT:={1:.42,2:.46,4:.34}
static func attack_pool(family: String,ranged: bool) -> Array:
	if family=="javelin":return [1,3,4] if ranged else [2,5,6]
	if family in ["crossbow","gun"]:return [1,2,4] if ranged else [3,5,6]
	if family in ["bow","sling"]:return [1,2,3] if ranged else [4,5,6]
	return [1,2,3]

## Lisab sõduri AnimationPlayerisse relvaliigutuste teegi (luustikul, mille kaudu relv liigub).
## families: ainult selle sõduri relvade liigutused (küpsetatakse üks kord iga luustiku kohta).
static func install(model: Node3D,skeleton: Skeleton3D,mounted: bool,families: Array=[],champion:=false) -> AnimationPlayer:
	var player:=own_player(model)
	if player==null:
		player=AnimationPlayer.new();player.name="ArsenalPlayer";model.add_child(player)
		player.root_node=player.get_path_to(model)
		model.set_meta("arsenal_player_own",true)
	var root:=player.get_node(player.root_node)
	var path:=str(root.get_path_to(skeleton))
	if families.is_empty():families=FAMILIES.keys()
	var wanted:=families.duplicate();wanted.sort()
	var key:="%s|%s|%s|%s" % [signature(skeleton,path,mounted),",".join(wanted),skeleton.get_bone_count(),champion]
	if not libraries.has(key):
		libraries[key]=build_library(skeleton,path,mounted,wanted,champion)
		if not mounted and player.has_animation("walk"):add_carry(libraries[key],player.get_animation("walk"),skeleton,path,wanted)
	if not player.has_animation_library("arms"):player.add_animation_library("arms",libraries[key])
	model.set_meta("arsenal_player",player)
	return player

static func own_player(node: Node) -> AnimationPlayer:
	if node.has_meta("human_real"):return null
	if node is AnimationPlayer:return node
	for child in node.get_children():
		var found:=own_player(child)
		if found!=null:return found
	return null

static var baked: Dictionary={}

## Luustiku tunnus: sama ehitusega luustikud (kõik jagatud sõdurimudelid) jagavad küpsetatud liigutusi.
static func signature(skeleton: Skeleton3D,path: String,mounted: bool) -> String:
	var parts: Array=[path,str(mounted)]
	for short in BONES:
		for name in BONES[short]:
			var bone:=skeleton.find_bone(name)
			if bone>=0:parts.append(name+str(skeleton.get_bone_rest(bone).origin.snapped(Vector3.ONE*0.001)));break
	return "|".join(parts)

static var source: AnimationLibrary
static func moves() -> AnimationLibrary:
	if source==null:source=load(MOVES)
	return source

static func bone_for(skeleton: Skeleton3D,short: String) -> String:
	for name in BONES[short]:
		if skeleton.find_bone(name)>=0:return name
	return ""

## Selle luustiku liigutused: üldised rajad (Moves:UR …) saavad luustiku enda luunimed.
## Ratsanikul muutub ainult ülakeha; suured löögid on ainult kangelasel (champion).
static func build_library(skeleton: Skeleton3D,path: String,mounted: bool,families: Array,champion:=false) -> AnimationLibrary:
	var library:=AnimationLibrary.new()
	var sig:=signature(skeleton,path,mounted)
	for family: String in families:
		for name: String in moves().get_animation_list():
			if not name.begins_with(family+"_"):continue
			var kind:=name.trim_prefix(family+"_")
			if kind in ["carry","run","stand","hit"]:continue
			if kind.begins_with("power") and (not champion or mounted):continue
			if not baked.has(sig+name):baked[sig+name]=fit(moves().get_animation(name),skeleton,path,mounted)
			library.add_animation(name,baked[sig+name])
	return library

static func fit(general: Animation,skeleton: Skeleton3D,path: String,mounted: bool) -> Animation:
	var anim:=general.duplicate(true) as Animation
	var size:=1.0
	var forearm:=skeleton.find_bone("forearm_R")
	if forearm>=0:size=skeleton.get_bone_rest(forearm).origin.length()/0.296
	for track in range(anim.get_track_count()-1,-1,-1):
		var short:=str(anim.track_get_path(track)).get_slice(":",1)
		var bone:=bone_for(skeleton,short)
		if bone.is_empty() or mounted and not short in UPPER:anim.remove_track(track);continue
		anim.track_set_path(track,NodePath(path+":"+bone))
		if anim.track_get_type(track)==Animation.TYPE_POSITION_3D:
			var rest:=skeleton.get_bone_rest(skeleton.find_bone(bone)).origin
			for key in anim.track_get_key_count(track):anim.track_set_key_value(track,key,rest+(anim.track_get_key_value(track,key) as Vector3)*size)
	return anim

const CHEER_LENGTH:=1.2
const TIRED_LENGTH:=2.6
const WAVER_LENGTH:=3.2

static func clip_for_mood(family: String,mood: String) -> String:
	return tired_clip(family) if mood=="tired" else waver_clip(family)

static func tired_clip(family: String) -> String:
	return "arms/%s_tired" % family

static func waver_clip(family: String) -> String:
	return "arms/%s_waver" % family

## Korduvate klippide algushetk ja tempo on igal sõduril veidi erinev (rivi ei hinga ühes taktis).
static func phase_of(seed: int,length: float) -> float:
	return float(posmod(seed,997))/997.0*length

static func tempo_of(seed: int) -> float:
	return 0.88+float(posmod(seed/7,25))/100.0

static func hold_clip(family: String,hold: String) -> String:
	return "arms/%s_hold_%s" % [family,hold]

static func cheer_clip(family: String) -> String:
	return "arms/%s_cheer" % family
