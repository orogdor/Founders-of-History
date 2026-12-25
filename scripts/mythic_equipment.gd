extends RefCounted
## What orcs, goblins and trolls carry. Looks only: strength comes from the catalogue as before.
##
## Models are our own (tools/mythic_assets/gear.py) and share the surfaces of the human armoury
## (scripts/attire.gd). Orcs forge for themselves and follow their age; goblins tie together what
## they found or took from others; trolls pick up trees, boulders and bones.
const Armoury=preload("res://scripts/heritage_arms.gd")
const Attire=preload("res://scripts/attire.gd")
const DIR:="res://assets/mythic/gear/"
const RANKS:=["chief","shaman","warrior","hunter","hand"]

## kind -> rank -> weapons by age (the last list also serves every later age).
const ARMS:={
	"orc":{
		"chief":[["orc_great_axe_stone"],["orc_great_axe"]],
		"shaman":[["orc_staff"]],
		"warrior":[["orc_axe_stone","orc_club","orc_maul_stone","orc_spear_stone"],["orc_cleaver","orc_axe_bronze","orc_spear_bronze"],["orc_cleaver_iron","orc_axe_iron","orc_maul_iron","orc_glaive"]],
		"hunter":[["orc_spear_stone","orc_club"],["orc_spear_bronze"],["orc_glaive","orc_cleaver_iron"]],
		"hand":[["orc_club","orc_axe_stone"],["orc_cleaver","orc_axe_bronze"],["orc_axe_iron","orc_cleaver_iron"]],
	},
	"goblin":{
		"chief":[["goblin_hook"],["goblin_blade"]],
		"shaman":[["goblin_staff"]],
		"warrior":[["goblin_spear","goblin_club","goblin_hook"],["goblin_blade","goblin_spear","goblin_hook"]],
		"hunter":[["goblin_dagger","goblin_spear"],["goblin_blade","goblin_spear"]],
		"hand":[["goblin_dagger","goblin_club"],["goblin_hook","goblin_dagger","goblin_club"]],
	},
	"troll":{
		"chief":[["troll_axe"]],"shaman":[["troll_bone"]],"warrior":[["troll_hammer","troll_trunk"]],"hunter":[["troll_trunk","troll_bone"]],"hand":[["troll_trunk","troll_hammer"]],
	},
}
## Shields: kind -> by age. Two-handed weapons go without.
const SHIELDS:={"orc":["orc_shield_hide","orc_shield_wood","orc_shield_iron"],"goblin":["goblin_shield","goblin_shield_scrap"],"troll":[]}
const TWO_HANDED:=["orc_great_axe","orc_great_axe_stone","orc_maul_stone","orc_maul_iron","orc_glaive","orc_staff","goblin_staff","troll_hammer","troll_trunk","troll_axe"]
const SHIELD_CHANCE:={"warrior":.75,"chief":0.,"hunter":0.,"hand":.35,"shaman":0.}
const METALS:=["#a98a5a","#b08d56","#767b80","#7f858b"]
const PAINT:="#7c2c20"
static var paints: Dictionary={}

## First in the camp leads, the second speaks with the spirits; the rest fight, hunt or work.
static func rank(kind: String,site: int,member: int,ranged:=false) -> String:
	if member==0:return "chief"
	if ranged:return "hunter"
	if member==1 and kind!="troll":return "shaman"
	return ["warrior","warrior","hunter","hand"][posmod(member*7+site*3,4)]

static func pick(list: Array,seed_: int) -> String:return str(list[posmod(seed_,list.size())])

static func loadout(kind: String,age: int,rank_: String,seed_: int,ranged:=false) -> Dictionary:
	if not ARMS.has(kind):return {}
	var by_age: Array=ARMS[kind].get(rank_,ARMS[kind].warrior)
	var weapon:=pick(by_age[mini(maxi(age,0),by_age.size()-1)],seed_)
	if ranged:weapon="orc_throw_stone" if kind=="orc" else "troll_stone" if kind=="troll" else weapon
	var shield:="";var shields: Array=SHIELDS[kind]
	if not shields.is_empty() and not ranged and weapon not in TWO_HANDED and fposmod(sin(seed_*12.9898)*43758.5453,1.)<float(SHIELD_CHANCE.get(rank_,0.)):
		shield=str(shields[mini(age,shields.size()-1)]) if kind=="orc" else pick(shields,seed_)
	return {"weapon":weapon,"shield":shield}

static func mesh(name: String) -> Mesh:
	var at: String=DIR+name
	if not Armoury.sources.has(at):
		if not ResourceLoader.exists(at+".glb"):Armoury.sources[at]=null;return null
		var node:=(load(at+".glb") as PackedScene).instantiate();var found: Mesh=null
		for child in [node]+node.find_children("*","MeshInstance3D",true,false):
			if child is MeshInstance3D:found=child.mesh
		Armoury.sources[at]=found;node.free()
	return Armoury.sources[at]

static func material(name: String,age: int) -> ShaderMaterial:
	var era:=clampi(age,0,3);var key:="%s:%d"%[name,era]
	if not paints.has(key):
		var m:=Armoury.base_material(era);var shield:=name.contains("shield")
		var stolen:=name.begins_with("goblin")
		m.set_shader_parameter("uMetal",Armoury.vec("#83868a" if stolen else METALS[era]));m.set_shader_parameter("uWear",.42 if stolen else .30)
		m.set_shader_parameter("uC1",Armoury.vec("#8a7760" if shield else "#77746b"));m.set_shader_parameter("uC2",Armoury.vec(PAINT if not stolen else "#4e5a34"))
		var flint:=name.contains("axe") or name.contains("spear") or name.contains("dagger")
		m.set_shader_parameter("uLayer",4 if name=="orc_shield_hide" else 15 if shield else 10 if flint and not name.begins_with("troll") else 13)
		m.set_shader_parameter("uWood",Armoury.vec("#5a4430" if name.begins_with("troll") else "#5d4229" if name.begins_with("orc") else "#6b5338"))
		m.set_shader_parameter("uStrap",Armoury.vec("#4a3020"));m.set_shader_parameter("uTuft",Armoury.vec("#2b211b"));m.set_shader_parameter("uHideFace",1. if name=="orc_shield_hide" else 0.)
		paints[key]=m
	return paints[key]

static func piece(name: String,age: int) -> MeshInstance3D:
	var shape:=mesh(name)
	if shape==null:return null
	var node:=MeshInstance3D.new();node.name=name.to_pascal_case();node.mesh=shape;node.material_override=material(name,age);return node

## Fist and forearm of the old bodies in the model's rest pose: place, way the weapon points, up.
const SEATS:={"orc":[Vector3(-.955,1.10,.17),Vector3(.10,.10,.99)],"goblin":[Vector3(-.50,.545,.085),Vector3(.10,.16,.98)],"troll":[Vector3(-1.60,.90,.20),Vector3(.12,.30,.95)]}
static func seat(skeleton: Skeleton3D,bone: String,at: Vector3,way: Vector3,up:=Vector3.UP) -> Transform3D:
	var z:=way.normalized();var x:=up.cross(z).normalized();var y:=z.cross(x)
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()*Transform3D(Basis(x,y,z),at)

static func hold(skeleton: Skeleton3D,bone: String,label: String) -> BoneAttachment3D:
	var hand:=BoneAttachment3D.new();hand.bone_name=bone;hand.name=label;skeleton.add_child(hand);return hand

## Arms a model. `gear` meta holds everything that is put away for work, meals and sleep.
static func equip(model: Node3D,age: int,ranged:=false,rank_:="warrior",seed_:=0) -> void:
	var kind:=str(model.get_meta("kind","orc"))
	if not ARMS.has(kind) or model.has_meta("orc_gear"):return
	var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton==null or skeleton.find_bone("hand_R")<0:return
	var set_:=loadout(kind,age,rank_,seed_,ranged);var gear: Array=[]
	var place: Array=SEATS[kind]
	var right:=hold(skeleton,"hand_R","CreatureWeapon");var arm:=piece(set_.weapon,age)
	if arm!=null:arm.transform=seat(skeleton,"hand_R",place[0],place[1]);right.add_child(arm)
	gear.append(right)
	if not str(set_.shield).is_empty():
		var left:=hold(skeleton,"arm_lower_L","CreatureShield");var board:=piece(set_.shield,age)
		if board!=null:
			var at: Vector3=place[0];at.x=-at.x+(.10 if kind=="orc" else .05);at.y+=.12 if kind=="orc" else .05
			board.transform=seat(skeleton,"arm_lower_L",at,Vector3(.75,.05,.65));left.add_child(board)
		gear.append(left)
	model.set_meta("orc_gear",right);model.set_meta("gear",gear);model.set_meta("loadout",set_)

static func show_gear(model: Node3D,shown: bool) -> void:
	for node: Node3D in model.get_meta("gear",[]):
		if is_instance_valid(node):node.visible=shown
