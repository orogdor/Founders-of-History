extends RefCounted
## What orcs, goblins and trolls carry. Looks only: strength comes from the catalogue as before.
##
## Models are our own (tools/mythic_assets/gear.py) and share the surfaces of the human armoury
## (scripts/attire.gd). Orcs forge for themselves and follow their age; goblins tie together what
## they found or took from others; trolls pick up trees, boulders and bones.
const Armoury=preload("res://scripts/heritage_arms.gd")
const Attire=preload("res://scripts/attire.gd")
const Folk=preload("res://scripts/folk.gd")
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
## Later fighting styles use the tribe's own gear, never the human tech tree.
## One-handed alternatives keep a shield possible. Each troll carries just one
## of the things it can find around the den. A stone thrower always overrides this.
const LATE_ARMS:={
	"orc":{
		"chief":["orc_great_axe","orc_glaive","orc_maul_iron","orc_great_axe"],
		"warrior":["orc_cleaver_iron","orc_glaive","orc_maul_iron","orc_axe_iron"],
		"hunter":["orc_glaive","orc_axe_iron","orc_cleaver_iron","orc_glaive"],
		"hand":["orc_axe_iron","orc_cleaver_iron","orc_maul_iron","orc_axe_iron"]},
	"goblin":{
		"chief":["goblin_hook","goblin_blade","goblin_spear","goblin_hook"],
		"warrior":["goblin_spear","goblin_hook","goblin_club","goblin_blade"],
		"hunter":["goblin_dagger","goblin_spear","goblin_blade","goblin_hook"],
		"hand":["goblin_club","goblin_hook","goblin_dagger","goblin_blade"]},
	"troll":{"chief":["troll_trunk","troll_axe","troll_hammer","troll_bone"]},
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

static func loadout(kind: String,age: int,rank_: String,seed_: int,ranged:=false,metalwork:=false) -> Dictionary:
	if not ARMS.has(kind):return {}
	var by_age: Array=ARMS[kind].get(rank_,ARMS[kind].warrior)
	var weapon:=pick(by_age[mini(maxi(age,0),by_age.size()-1)],seed_)
	if age>=3 and LATE_ARMS[kind].has(rank_):
		var options: Array=LATE_ARMS[kind][rank_]
		var offset:=0 if rank_=="chief" else Folk.roll(seed_,"arms",options.size())
		weapon=options[(mini(age,6)-3+offset)%options.size()]
		if kind=="goblin" and weapon=="goblin_blade" and not metalwork:weapon="goblin_hook"
	if ranged:weapon="orc_throw_stone" if kind=="orc" else "troll_stone" if kind=="troll" else weapon
	var shield:="";var shields: Array=SHIELDS[kind]
	if not shields.is_empty() and not ranged and weapon not in TWO_HANDED and fposmod(sin(seed_*12.9898)*43758.5453,1.)<float(SHIELD_CHANCE.get(rank_,0.)):
		shield=str(shields[mini(age,shields.size()-1)]) if kind=="orc" else pick(shields,seed_)
		if kind=="goblin" and age>=3:shield="goblin_shield_scrap" if metalwork else "goblin_shield"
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
	var era:=clampi(age,0,6);var key:="%s:%d"%[name,era]
	if not paints.has(key):
		var m:=Armoury.base_material(mini(era,3));var shield:=name.contains("shield")
		var stolen:=name.begins_with("goblin")
		var metal:String=METALS[mini(era,3)]
		if era>=3 and name.begins_with("orc"):metal=Folk.METAL_TINT[era-3]
		m.set_shader_parameter("uMetal",Armoury.vec("#83868a" if stolen else metal));m.set_shader_parameter("uWear",.42 if stolen else .30)
		m.set_shader_parameter("uC1",Armoury.vec("#8a7760" if shield else "#77746b"));m.set_shader_parameter("uC2",Armoury.vec(PAINT if not stolen else "#4e5a34"))
		var flint:=name.contains("axe") or name.contains("spear") or name.contains("dagger")
		m.set_shader_parameter("uLayer",4 if name=="orc_shield_hide" else 15 if shield else 10 if flint and not name.begins_with("troll") else 13)
		m.set_shader_parameter("uWood",Armoury.vec("#5a4430" if name.begins_with("troll") else "#5d4229" if name.begins_with("orc") else "#6b5338"))
		m.set_shader_parameter("uStrap",Armoury.vec("#4a3020"));m.set_shader_parameter("uTuft",Armoury.vec("#2b211b"));m.set_shader_parameter("uHideFace",1. if name=="orc_shield_hide" else 0.)
		if era>=3:
			var kind:=name.get_slice("_",0)
			var tones: Array=Folk.LATE_DYES[kind][era-3]
			m.set_shader_parameter("uC2",Armoury.vec(tones[0]))
			m.set_shader_parameter("uStrap",Armoury.vec(tones[1]))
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

## On our own bodies: the weapon lies along the closed fist (point past the thumb, edge past the knuckles),
## the shield is strapped along the forearm with its face to the outside.
static func fist(skeleton: Skeleton3D) -> Transform3D:
	var g:=Folk.grip(skeleton,"r");var hand:=skeleton.get_bone_global_rest(skeleton.find_bone("hand_r"))
	return hand.affine_inverse()*Transform3D(Basis(-g.basis.z,-g.basis.x,g.basis.y),g.origin)
static func strapped(skeleton: Skeleton3D,size: float) -> Transform3D:
	var arm:=skeleton.get_bone_global_rest(skeleton.find_bone("lowerarm_l"));var hand:=skeleton.get_bone_global_rest(skeleton.find_bone("hand_l")).origin
	# at rest the arm lies along +X, palm down: the back of the forearm looks up
	var along:=(hand-arm.origin).normalized();var out:=(Vector3.UP-along*Vector3.UP.dot(along)).normalized();var up:=out.cross(along).normalized()
	return arm.affine_inverse()*Transform3D(Basis(up.cross(out),up,out).orthonormalized(),arm.origin.lerp(hand,.62)+out*size)
const FAMILY:={"orc_club":"mace","orc_axe_stone":"axe","orc_spear_stone":"spear","orc_maul_stone":"polearm","orc_cleaver":"sword","orc_cleaver_iron":"sword","orc_axe_bronze":"axe","orc_spear_bronze":"spear","orc_axe_iron":"axe","orc_maul_iron":"polearm","orc_glaive":"polearm","orc_great_axe":"polearm","orc_great_axe_stone":"polearm","orc_staff":"polearm","orc_throw_stone":"javelin",
	"goblin_dagger":"sword","goblin_blade":"sword","goblin_spear":"spear","goblin_hook":"axe","goblin_club":"mace","goblin_staff":"spear","goblin_lantern":"spear","goblin_bow":"bow","troll_trunk":"mace","troll_hammer":"polearm","troll_bone":"mace","troll_axe":"polearm","troll_stone":"mace"}

## Arms a model. `gear` meta holds everything that is put away for work, meals and sleep.
static func equip(model: Node3D,age: int,ranged:=false,rank_:="warrior",seed_:=0) -> void:
	var kind:=str(model.get_meta("kind","orc"))
	if not ARMS.has(kind) or model.has_meta("orc_gear"):return
	var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton==null or Folk.bone(skeleton,"hand_R")<0:return
	var figure:=Folk.is_figure(skeleton)
	var set_:=loadout(kind,age,rank_,seed_,ranged,bool(model.get_meta("metalwork",false)));var gear: Array=[]
	var place: Array=SEATS[kind]
	var right:=hold(skeleton,"hand_r" if figure else "hand_R","CreatureWeapon");var arm:=piece(set_.weapon,age)
	if arm!=null:arm.transform=fist(skeleton) if figure else seat(skeleton,"hand_R",place[0],place[1]);right.add_child(arm)
	gear.append(right)
	if not str(set_.shield).is_empty():
		var left:=hold(skeleton,"lowerarm_l" if figure else "arm_lower_L","CreatureShield");var board:=piece(set_.shield,age)
		if board!=null and figure:board.transform=strapped(skeleton,.12 if kind=="orc" else .055);left.add_child(board)
		elif board!=null:
			var at: Vector3=place[0];at.x=-at.x+(.10 if kind=="orc" else .05);at.y+=.12 if kind=="orc" else .05
			board.transform=seat(skeleton,"arm_lower_L",at,Vector3(.75,.05,.65));left.add_child(board)
		gear.append(left)
	for mesh in skeleton.get_children():
		if mesh.has_meta("war_piece"):gear.append(mesh)
	model.set_meta("orc_gear",right);model.set_meta("gear",gear);model.set_meta("armed",true);model.set_meta("loadout",set_);model.set_meta("arms",FAMILY.get(set_.weapon,"axe"))

static func show_gear(model: Node3D,shown: bool) -> void:
	for node: Node3D in model.get_meta("gear",[]):
		if is_instance_valid(node):node.visible=shown
