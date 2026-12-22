extends RefCounted
## Sõdurite relvad: ajastule sobivad relvamudelid, väeliikide relvavalik ja vanade lihtsate
## relvade asendamine (ainult välimus; lahingureeglid ja väeliikide näitajad ei muutu).
##
## Relv on luustiku käe külge seotud nahastatud võrk (GPU liigutab, protsessorit ei koorma).
## Vanast SoldierGear-võrgust eemaldatakse käes hoitud relvad; kilbid, tupped ja nooletupp jäävad.
## Relva ruum: +Z tera/ots (sõrmede suund), +Y "üles" (kirve tera on -Y poolel), alguspunkt = käepide.
## Liigutused: scripts/combat_moves.gd (igal relvatüübil 3 rünnakut ja 2 kaitset).

const Blades=preload("res://scripts/armorial_blades.gd")
const Shields=preload("res://scripts/armorial_shields.gd")
const Moves=preload("res://scripts/combat_moves.gd")
const Heritage=preload("res://scripts/heritage_arms.gd")

## Relvad: perekond (määrab liigutused), ajastu (0 kiviaeg … 5 tööstusaeg), käsi, nimi (proovipiltidele).
## "new": selle tööga ajastusse lisatud relv (enne seda ei olnud seda relva mängus).
const WEAPONS:={
	"spear_flint":{"family":"spear","era":0,"name":"Flint spear"},
	"spear_fire":{"family":"spear","era":0,"name":"Fire-hardened spear","new":true},
	"club_wood":{"family":"mace","era":0,"name":"Knotted club","new":true},
	"mace_stone":{"family":"mace","era":0,"name":"Stone mace","new":true},
	"axe_stone":{"family":"axe","era":0,"name":"Stone axe"},
	"knife_flint":{"family":"sword","era":0,"name":"Flint knife","new":true},
	"sling":{"family":"sling","era":0,"name":"Sling"},
	"bow_self":{"family":"bow","era":0,"name":"Self bow","hand":"L"},
	"spear_bronze":{"family":"spear","era":1,"name":"Bronze spear"},
	"axe_bronze":{"family":"axe","era":1,"name":"Bronze crescent axe"},
	"khopesh":{"family":"sword","era":1,"name":"Khopesh","new":true},
	"mace_bronze":{"family":"mace","era":1,"name":"Bronze mace","new":true},
	"sword_leaf":{"family":"sword","era":1,"name":"Bronze leaf sword"},
	"bow_composite":{"family":"bow","era":1,"name":"Composite bow","hand":"L"},
	"spear_iron":{"family":"spear","era":2,"name":"Iron spear"},
	"javelin":{"family":"javelin","era":2,"name":"Javelin"},
	"gladius":{"family":"sword","era":2,"name":"Short sword"},
	"spatha":{"family":"sword","era":2,"name":"Long sword","new":true},
	"axe_bearded":{"family":"axe","era":2,"name":"Bearded axe","new":true},
	"seax":{"family":"sword","era":2,"name":"Seax","new":true},
	"bow_long":{"family":"bow","era":2,"name":"Longbow","hand":"L"},
	"halberd":{"family":"polearm","era":3,"name":"Halberd"},
	"bill":{"family":"polearm","era":3,"name":"Bill","new":true},
	"poleaxe":{"family":"polearm","era":3,"name":"Poleaxe","new":true},
	"arming_sword":{"family":"sword","era":3,"name":"Arming sword"},
	"falchion":{"family":"sword","era":3,"name":"Falchion","new":true},
	"mace_flanged":{"family":"mace","era":3,"name":"Flanged mace","new":true},
	"warhammer":{"family":"mace","era":3,"name":"War hammer","new":true},
	"crossbow":{"family":"crossbow","era":3,"name":"Crossbow"},
	"lance":{"family":"lance","era":3,"name":"Lance"},
	"pike":{"family":"pike","era":4,"name":"Pike"},
	"arquebus":{"family":"gun","era":4,"name":"Arquebus"},
	"musket":{"family":"gun","era":4,"name":"Musket"},
	"sabre":{"family":"sword","era":4,"name":"Sabre"},
	"pistol":{"family":"gun","era":4,"name":"Wheellock pistol","new":true},
	"rifle":{"family":"gun","era":5,"name":"Rifle with bayonet"},
	# vibu juurde: nool vinnas (näidatakse ainult tõmbe ajal)
	"arrow":{"family":"bow","era":0,"name":"Arrow","item":true},
	# tornikaitsja viskekivi (heiteoda liigutustega: vise üle õla või küljelt)
	"throw_stone":{"family":"javelin","era":0,"name":"Throwing stone","item":true},
	"carbine":{"family":"gun","era":5,"name":"Carbine"},
}

## Väeliik -> relvad. melee: lähivõitluse relvad (iga sõdur saab ühe, valik sõduri järgi, et salgas
## oleks vaheldust); ranged: kaugrelv, mida näidatakse, kui sõdur laseb (vibu, püss).
## extra: lisavarustus vasakus käes (heiteodade kimp). mounted: ratsanik (jalgu ei liigutata).
const LOADOUTS:={
	"scout":{"melee":["spear_flint","spear_fire"]},
	"militia":{"melee":["club_wood","spear_fire","axe_stone","club_wood"]},
	"stone_guard":{"melee":["mace_stone"],"ranged":"throw_stone"},
	"slinger":{"melee":[],"ranged":"sling"},
	"spearman":{"melee":["spear_flint","spear_fire","spear_flint"]},
	"axeman":{"melee":["axe_stone","mace_stone","axe_stone","club_wood"]},
	"archer":{"melee":["knife_flint"],"ranged":"bow_self"},
	"bronze_spearman":{"melee":["spear_bronze"]},
	"bronze_axeman":{"melee":["axe_bronze","khopesh","axe_bronze","mace_bronze"]},
	"bronze_archer":{"melee":["sword_leaf"],"ranged":"bow_composite"},
	"bronze_cavalry":{"melee":["spear_bronze"],"mounted":true},
	"infantry":{"melee":["gladius","spatha","gladius","axe_bearded"]},
	"iron_archer":{"melee":["seax"],"ranged":"bow_long"},
	"javelinman":{"melee":[],"ranged":"javelin","extra":"javelin_bundle"},
	"cavalry":{"melee":["spear_iron","spatha"],"mounted":true},
	"crossbowman":{"melee":["falchion"],"ranged":"crossbow"},
	"halberdier":{"melee":["halberd","bill","halberd","poleaxe"]},
	"knight":{"melee":["lance"],"mounted":true},
	"heavy_cavalry":{"melee":["mace_flanged","warhammer","arming_sword"],"mounted":true},
	"man_at_arms":{"melee":["arming_sword","mace_flanged","warhammer","falchion"]},
	"pikeman":{"melee":["pike"]},
	"arquebusier":{"melee":[],"ranged":"arquebus"},
	"musketeer":{"melee":[],"ranged":"musket"},
	"cuirassier":{"melee":["sabre"],"ranged":"pistol","mounted":true},
	"dragoon":{"melee":["sabre"],"ranged":"carbine","mounted":true},
	"line_infantry":{"melee":[],"ranged":"rifle"},
	"rifleman":{"melee":[],"ranged":"rifle"},
}

## Vanad relvaosad, mis peidetakse (eraldi võrgud).
const OLD_WEAPON_NODES:=["bowWeapon","swordWeapon","sideWeapon","mountedGun"]
const DETAIL_DISTANCE:=45.0

static var meshes: Dictionary={}
static var stripped: Dictionary={}
static var skins: Dictionary={}

static func family(id: String) -> String:
	return str(WEAPONS.get(id,{}).get("family",""))

## Sõduri relvad (deterministlik: sama sõdur saab alati sama relva).
static func pick(kind: String,seed: int) -> Dictionary:
	var loadout: Dictionary=LOADOUTS.get(kind,{})
	var melee: Array=loadout.get("melee",[])
	return {"melee":str(melee[posmod(seed,melee.size())]) if not melee.is_empty() else "","ranged":str(loadout.get("ranged","")),
		"extra":str(loadout.get("extra","")),"mounted":bool(loadout.get("mounted",false))}

## Relvastab sõdurimudeli. Tagastab false, kui väeliigil uut relvastust pole (jääb vana mudel).
static func arm(model: Node3D,kind: String,seed: int,design: Dictionary={},team:=0,champion:=false) -> bool:
	if not LOADOUTS.has(kind):return false
	var skeleton:=find_skeleton(model)
	if skeleton==null or skeleton.find_bone("hand_R")<0:return false
	var kit:=pick(kind,seed)
	# A hero carries the weapon of his class and tier instead of the squad pick.
	var own:=str(design.get("hero_weapon",""))
	if WEAPONS.has(own):
		if family(own) in ["bow","crossbow","gun"]:kit.ranged=own
		else:kit.melee=own
	var chosen:=str(design.get("attire",{}).get("weapon",""))
	if own.is_empty() and not chosen.is_empty() and family(chosen) in LOADOUTS[kind].get("melee",[]).map(family):kit.melee=chosen
	kit["nock"]="arrow" if family(kit.ranged)=="bow" else ""
	strip_old_weapons(model,skeleton)
	Shields.replace(model,skeleton,kind,team,design)
	var style:=Blades.style_for(kit.melee,str(design.get("sword","")))
	if not style.is_empty():model.set_meta("arsenal_sword_style",style)
	var size:=rig_scale(skeleton)
	var nodes: Dictionary={}
	for slot in ["melee","ranged","extra","nock"]:
		var id: String=kit[slot]
		if id.is_empty():continue
		var holder:=attach(skeleton,id,hand_of(id,slot),size,style)
		nodes[slot]=holder.get_children()
		if slot in ["melee","ranged"]:apply_tier(holder,int(design.get("hero_weapon_tier",1)))
	model.set_meta("hero_weapon_tier",int(design.get("hero_weapon_tier",1)))
	model.set_meta("arsenal",kit);model.set_meta("arsenal_nodes",nodes)
	model.set_meta("arsenal_mode","")
	show_mode(model,"ranged" if kit.melee.is_empty() else "melee")
	var families: Array=[]
	for slot in ["melee","ranged"]:
		if not str(kit[slot]).is_empty():families.append(family(kit[slot]))
	# salga eri relvad (nt mõõk ja kirves) jagavad sama teeki
	for id in LOADOUTS[kind].get("melee",[]):
		if not family(id) in families:families.append(family(id))
	Moves.install(model,skeleton,kit.mounted,families,champion)
	return true

## A hero's weapon tier shows as an additive sheen, plain at tier 1 and a
## coloured glow at the runed tiers. Applies to every mesh under `node`.
static var sheens: Dictionary={}
## Additive sheen by hero weapon tier: [colour, strength]. Tier 1 is plain.
const SHEEN:=[["ffffff",0.0],["dfe8ee",.08],["e8eef2",.13],["f0c37a",.16],["ffd27a",.22],["ffc04a",.3],["ffb43a",.38],["6fb6ff",.55],["c08aff",.7],["ffe08a",.9]]
const SHEEN_SHADER:="shader_type spatial;\nrender_mode blend_add,unshaded,cull_back,depth_draw_never,shadows_disabled;\nuniform vec4 tint:source_color;\nuniform float strength;\nvoid fragment(){float rim=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);ALBEDO=tint.rgb*strength*(0.35+rim);}"
static func apply_tier(node: Node,tier: int) -> void:
	var table: Array=SHEEN
	tier=clampi(tier,1,table.size())
	if float(table[tier-1][1])<=0.0:return
	if not sheens.has(tier):
		var shader:=Shader.new();shader.code=SHEEN_SHADER
		var material:=ShaderMaterial.new();material.shader=shader
		material.set_shader_parameter("tint",Color(str(table[tier-1][0])))
		material.set_shader_parameter("strength",float(table[tier-1][1]))
		sheens[tier]=material
	if node is GeometryInstance3D:(node as GeometryInstance3D).material_overlay=sheens[tier]
	for child in node.get_children():apply_tier(child,tier)

## Kumb relv on käes: "melee" või "ranged" (vibukütt mõõgaga, ratsalaskur mõõga/püssiga).
static func show_mode(model: Node3D,mode: String) -> void:
	if str(model.get_meta("arsenal_mode",""))==mode:return
	var kit: Dictionary=model.get_meta("arsenal")
	if mode=="ranged" and kit.ranged.is_empty():mode="melee"
	if mode=="melee" and kit.melee.is_empty():mode="ranged"
	model.set_meta("arsenal_mode",mode)
	var nodes: Dictionary=model.get_meta("arsenal_nodes")
	for slot in nodes:
		var shown: bool=(slot==mode or (slot=="extra" and mode=="ranged")) and not model.has_meta("arsenal_dropped")
		for child in nodes[slot]:
			if is_instance_valid(child):(child as Node3D).visible=shown

## Ühe relvaosa nähtavus (nool vinnas tõmbe ajal, heiteoda kaob käest pärast viset).
static func hold(model: Node3D,slot: String,shown: bool) -> void:
	if shown and model.has_meta("arsenal_dropped"):return
	var nodes: Dictionary=model.get_meta("arsenal_nodes",{})
	if not nodes.has(slot):return
	for child in nodes[slot]:
		if is_instance_valid(child) and (child as Node3D).visible!=shown:(child as Node3D).visible=shown

## Käe asend maailmas (sõdurimudeli luustikult, ilma mõõtkavata): relva kukkumine ja püssi suue.
static func hand_world(model: Node3D,hand: String) -> Transform3D:
	var skeleton:=find_skeleton(model)
	if skeleton==null:return model.global_transform
	var bone:=skeleton.find_bone("hand_"+hand)
	if bone<0:return model.global_transform
	var t:=skeleton.global_transform*skeleton.get_bone_global_pose(bone)
	return Transform3D(t.basis.orthonormalized(),t.origin)

const BARRELS:={"arquebus":0.78,"musket":1.02,"rifle":0.86,"carbine":0.56,"pistol":0.34}
## Püssi suu asukoht ja suund maailmas (tühi, kui käes pole tulirelva).
static func muzzle(model: Node3D) -> Array:
	var id:=current(model)
	if not BARRELS.has(id):return []
	var hand:=hand_world(model,"R")
	var grip:=grip_transform(1.0,"R")
	var at:=hand*(grip*Vector3(0,0,float(BARRELS[id])))
	return [at,(hand.basis*(grip.basis*Vector3(0,0,1))).normalized()]

## Relv kukub käest (langenu või põgeneja): käe relv läheb lahinguvälja efektidesse, käes peidetakse.
static func drop(model: Node3D,effects: Node) -> void:
	if not model.has_meta("arsenal") or model.has_meta("arsenal_dropped"):return
	var id:=current(model)
	var mode:=str(model.get_meta("arsenal_mode","melee"))
	if not id.is_empty() and effects!=null and effects.has_method("drop_weapon"):
		var hand:=hand_of(id,mode)
		effects.drop_weapon(static_mesh(id,hand,model.get_meta("arsenal_sword_style","")),hand_world(model,hand))
	model.set_meta("arsenal_dropped",true)
	var nodes: Dictionary=model.get_meta("arsenal_nodes",{})
	for slot in nodes:hold(model,slot,false)

static func hand_of(id: String,slot: String) -> String:
	return "L" if WEAPONS.get(id,{}).get("hand","")=="L" or slot=="extra" else "R"

## Riietatud sõdur (HumanCreatori inimene lähedal): lähivaate relv läheb inimese enda käe külge
## (BoneAttachment3D + Rig.prop_frame), et relv oleks täpselt nähtavas käes ka siis, kui inimese ja
## sõdurimudeli käte pikkus erineb. Kaugvaates jääb sõdurimudeli käe külge seotud lihtne relv.
static func attach_near(model: Node3D,detail_distance: float) -> void:
	if not model.has_meta("arsenal") or not model.has_meta("soldier_rig") or model.has_meta("arsenal_near"):return
	var rig: Variant=model.get_meta("soldier_rig")
	if rig==null:return
	var human_skeleton: Skeleton3D=rig.skeleton
	# On these foot soldiers, the split gear contains the old rigid sleeves
	# and the scabbard. Once the board has its own holder, let those sleeves
	# switch with the coarse body instead of showing a second pair of arms.
	var gear:=model.find_child("SoldierGear",true,false) as MeshInstance3D
	if gear!=null and gear.has_meta("armorial_rebuilt"):
		gear.visibility_range_begin=detail_distance
		gear.visibility_range_begin_margin=3.0
		Shields.attach_near(model,rig,detail_distance)
	elif gear!=null and gear.has_meta("armorial_mounted"):Shields.attach_near(model,rig,detail_distance)
	elif gear!=null and gear.visible and model.has_meta("soldier_player"):near_gear(gear,detail_distance)
	var kit: Dictionary=model.get_meta("arsenal");var nodes: Dictionary=model.get_meta("arsenal_nodes")
	for slot in nodes:
		var id: String=kit[slot]
		var hand:=hand_of(id,slot)
		var bone_name: String=rig.bone_name("hand_"+hand)
		if human_skeleton.find_bone(bone_name)<0:continue
		var attachment:=BoneAttachment3D.new();attachment.name="Arsenal_"+id;attachment.bone_name=bone_name;human_skeleton.add_child(attachment)
		var style:=Blades.style_for(id,model.get_meta("arsenal_sword_style",""))
		var mi:=near_mesh(rig,id,hand,style);attachment.add_child(mi)
		if hand=="R" and family(id) in ["axe","mace","sword"] and not style.is_empty():fitted_cuff(rig,id,detail_distance)
		mi.visibility_range_end=detail_distance;mi.visibility_range_end_margin=3.0
		if slot in ["melee","ranged"]:apply_tier(mi,int(model.get_meta("hero_weapon_tier",1)))
		var parts: Array=[]
		for node in nodes[slot]:
			if not is_instance_valid(node):continue
			if str(node.name)=="Near":node.queue_free();continue   # nahastatud lähivõrk asendub
			(node as GeometryInstance3D).visibility_range_begin=detail_distance;parts.append(node)
		parts.append(mi);nodes[slot]=parts
	model.set_meta("arsenal_near",true)
	if family(str(kit.ranged))=="bow" and nodes.has("ranged") and nodes.has("nock"):
		add_string(model,(nodes.ranged as Array).back(),(nodes.nock as Array).back(),detail_distance)
	var mode:=str(model.get_meta("arsenal_mode",""));model.set_meta("arsenal_mode","");show_mode(model,mode)

## A soldier on foot moves with his own body, so the figure's old sleeves and cuffs stay with the
## figure in the distance; only what hangs on the belt and the back (sheath, quiver) is shown near.
static var worn: Dictionary={}
static func near_gear(gear: MeshInstance3D,detail_distance: float) -> void:
	var skeleton:=gear.get_node_or_null(gear.skeleton) as Skeleton3D
	if skeleton==null:return
	var key:=gear.mesh.get_instance_id()
	if not worn.has(key):
		var arms:=PackedInt32Array()
		for name in ["hand_R","hand_L","forearm_R","forearm_L","upperArm_R","upperArm_L"]:arms.append(skeleton.find_bone(name))
		worn[key]=without_held(gear.mesh as ArrayMesh,arms,0.0,gear.skin,skeleton)
	if worn[key]==null:return
	var near:=gear.duplicate(0) as MeshInstance3D
	near.name="WornGear";near.mesh=worn[key];gear.get_parent().add_child(near)
	near.visibility_range_end=detail_distance;near.visibility_range_end_margin=3.0
	gear.visibility_range_begin=detail_distance;gear.visibility_range_begin_margin=3.0

## The weapon as the person's own fist holds it: a shaft or blade runs through the closed hand towards
## the thumb with its edge towards the knuckles; a bow, crossbow, gun or arrow points where the
## knuckles point. Sized to the person (figures are 1.66 times smaller than their dressed body).
const AIMED:=["bow","crossbow","gun"]
static func near_mesh(rig: Variant,id: String,hand: String,style: String) -> MeshInstance3D:
	var mi:=MeshInstance3D.new();mi.name="Near";mi.mesh=static_mesh(id,hand,style)
	var palm: Node3D=rig.grip_frame("hand_"+hand)
	var turned:=Basis.IDENTITY
	if palm.name=="GripFrame":turned=Basis(Vector3(0,0,-1),Vector3(-1,0,0),Vector3(0,1,0)) if family(id) in AIMED else Basis(Vector3(0,0,1),Vector3(0,-1,0),Vector3(1,0,0))
	var basis:=palm.transform.basis*turned*Basis.from_scale(Vector3.ONE/1.66)
	mi.transform=Transform3D(basis,palm.position-basis*grip_transform(1.,hand).origin)
	palm.free()
	return mi

## Close the seam between a fitted sleeve and the angled wrist. Kept off
## the cheap, distant models. One shared vertex-colour surface per metal.
static func fitted_cuff(rig: Variant,id: String,detail_distance:=0.,palm:=Vector3.ZERO) -> void:
	var skeleton: Skeleton3D=rig.skeleton
	var arm:=skeleton.find_bone(rig.bone_name("forearm_R"))
	var wrist:=skeleton.find_bone(rig.bone_name("hand_R"))
	if arm<0 or wrist<0 or skeleton.find_bone("middle_01_r")<0:return
	var end:=skeleton.get_bone_global_rest(arm).affine_inverse()*skeleton.get_bone_global_rest(wrist).origin
	if end.length()<.001:return
	var attachment:=BoneAttachment3D.new()
	attachment.name="ArmorialCuff"
	attachment.bone_name=skeleton.get_bone_name(arm)
	skeleton.add_child(attachment)
	var cuff:=MeshInstance3D.new()
	var early:=int(WEAPONS[id].era)<=1
	var key:="cuff:bronze" if early else "cuff:iron"
	if not meshes.has(key):
		var b:=Builder.new(true)
		var gold:=Color("c99350") if early else Color("939eac")
		b.shaft(-.063,.043,.047,.040,Color("48322d"),false,10)
		b.shaft(-.06,-.051,.048,.048,gold,false,10)
		b.shaft(-.045,.022,.0465,.042,Color("744935"),false,10)
		b.shaft(.026,.036,.0425,.042,gold,false,10)
		meshes[key]=b.commit(Transform3D.IDENTITY,false)
	cuff.mesh=meshes[key]
	var dir:=end.normalized()
	if not palm.is_zero_approx():
		dir=dir.lerp(palm.normalized(),.5).normalized()
		end+=dir*.012
	var up:=Vector3.UP if absf(dir.x)>.90 else Vector3.RIGHT
	cuff.transform=Transform3D(Basis.looking_at(-dir,up),end)
	if detail_distance>0.:
		cuff.visibility_range_end=detail_distance
		cuff.visibility_range_end_margin=3.
	attachment.add_child(cuff)

## Nahastuseta relvavõrk (käe kinnituse jaoks), sama kuju ja asend käe suhtes.
static func static_mesh(id: String,hand: String,style: String="") -> ArrayMesh:
	if Heritage.has(id):
		var made:=Heritage.weapon(id,grip_transform(1.0,hand),hand)
		if Heritage.TIPS.has(id) and not made.has_meta("string_tips"):
			var at:=grip_transform(1.0,hand);var tip: Array=Heritage.TIPS[id]
			made.set_meta("string_tips",[at*Vector3(0,tip[0],tip[1]),at*Vector3(0,-float(tip[0]),tip[1])])
		return made
	style=Blades.style_for(id,style)
	var key:="%s:static:%s:%s" % [id,hand,style]
	if not meshes.has(key):
		var b:=Builder.new(true);b.loose_string=true
		if not style.is_empty():Blades.draw(b,id,style)
		else:build(b,id)
		meshes[key]=b.commit(grip_transform(1.0,hand),false)
		if not b.tips.is_empty():
			var grip:=grip_transform(1.0,hand)
			meshes[key].set_meta("string_tips",[grip*(b.tips[0] as Vector3),grip*(b.tips[1] as Vector3)])
	return meshes[key]

## Vibunöör lähivaates: otsad vibu otstes, tõmbel noole sabas (uuendatakse igal kaadril).
static var string_material: StandardMaterial3D
static func add_string(model: Node3D,bow: MeshInstance3D,arrow: MeshInstance3D,detail_distance: float) -> void:
	if not bow.mesh.has_meta("string_tips"):return
	if string_material==null:
		string_material=StandardMaterial3D.new();string_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		string_material.albedo_color=Color("d8d0bc")
	var line:=MeshInstance3D.new();line.name="BowString";line.top_level=true;line.mesh=ImmediateMesh.new()
	line.material_override=string_material;line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.visibility_range_end=detail_distance;line.custom_aabb=AABB(Vector3(-2,-2,-2),Vector3(4,4,4))
	model.add_child(line)
	var nock:=grip_transform(1.0,"R")*Vector3(0,0,-0.01)
	model.set_meta("arsenal_string",{"line":line,"bow":bow,"arrow":arrow,"nock":nock})

static func update_string(model: Node3D) -> void:
	if not model.has_meta("arsenal_string"):return
	var info: Dictionary=model.get_meta("arsenal_string")
	var line: MeshInstance3D=info.line;var bow: MeshInstance3D=info.bow
	if not is_instance_valid(line) or not is_instance_valid(bow):return
	line.visible=bow.is_visible_in_tree()
	if not line.visible:return
	var tips: Array=bow.mesh.get_meta("string_tips")
	var top:=bow.global_transform*(tips[0] as Vector3);var bottom:=bow.global_transform*(tips[1] as Vector3)
	var arrow: MeshInstance3D=info.arrow
	var middle:=(top+bottom)*0.5
	if is_instance_valid(arrow) and arrow.is_visible_in_tree():middle=arrow.global_transform*(info.nock as Vector3)
	line.global_transform=Transform3D.IDENTITY
	var mesh: ImmediateMesh=line.mesh;mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for p in [top,middle,middle,bottom]:mesh.surface_add_vertex(p)
	mesh.surface_end()

## Relv, mida sõdur hetkel kasutab.
static func current(model: Node3D) -> String:
	var kit: Dictionary=model.get_meta("arsenal",{})
	if kit.is_empty():return ""
	return str(kit.get(str(model.get_meta("arsenal_mode","melee")),""))

## Lahingu relvaväli (battle_simulation man.weapon) -> näidatav relv.
static func mode_for(kind: String,weapon: Variant) -> String:
	var kit: Dictionary=LOADOUTS.get(kind,{})
	if str(kit.get("ranged","")).is_empty():return "melee"
	if kit.get("melee",[]).is_empty():return "ranged"
	return "ranged" if str(weapon) in ["bow","gun","stone"] else "melee"

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:return node
	for child in node.get_children():
		if child.has_meta("human_real"):continue
		var found:=find_skeleton(child)
		if found!=null:return found
	return null

## Luustiku suurus võrreldes jagatud sõdurimudeliga (v262 sõdalased on väiksema luustikuga).
static func rig_scale(skeleton: Skeleton3D) -> float:
	var forearm:=skeleton.find_bone("forearm_R")
	if forearm<0:return 1.0
	return clampf(skeleton.get_bone_rest(forearm).origin.length()/0.296,0.3,2.0)

## Käes hoitud vana relv = sidus osa, mille kõik tipud on peamiselt käeluu küljes ja mis on
## pikem kui käsi. Kilbid (küünarvarre küljes), tupped ja varustus jäävad alles.
static func strip_old_weapons(model: Node3D,skeleton: Skeleton3D) -> void:
	for name in OLD_WEAPON_NODES:
		for node in model.find_children(name,"MeshInstance3D",true,false):
			(node as MeshInstance3D).visible=false;node.set_meta("arsenal_hidden",true)
	var hands:=PackedInt32Array([skeleton.find_bone("hand_R"),skeleton.find_bone("hand_L")])
	var limit:=0.2*rig_scale(skeleton)
	var wrist:=PackedInt32Array()
	if skeleton.find_bone("hips")>=0:
		# kiviaja sõdalase (v262) relv on maalitud paljudest väikestest tükkidest käe ja randme ümber
		limit=0.0;wrist.append(skeleton.find_bone("forearm_R"))
	for node in model.find_children("SoldierGear","MeshInstance3D",true,false):
		var gear:=node as MeshInstance3D
		if gear.mesh==null:continue
		var key:=str(gear.mesh.get_instance_id())
		if not stripped.has(key):stripped[key]=without_held(gear.mesh as ArrayMesh,hands,limit,gear.skin,skeleton,wrist)
		if stripped[key]!=null:gear.mesh=stripped[key]
		# The axeman v262 split has no mount, shield or scabbard in this layer:
		# it consists of scraps from a single painted body/prop. Some faces
		# are weighted to the elbow, upper arm and even the thigh. Retire the
		# *layer*, not just its hand-weighted faces, on both near and far rigs.
		# The spearman's layer is the same kind of scraps, floating beside him.
		if model.scene_file_path in ["res://assets/soldiers/split/axeman_v262.glb","res://assets/soldiers/split/spearman_v262.glb"]:
			gear.visible=false
			gear.set_meta("arsenal_hidden",true)

static func without_held(mesh: ArrayMesh,hands: PackedInt32Array,limit: float,skin: Skin,skeleton: Skeleton3D,wrist:=PackedInt32Array()) -> ArrayMesh:
	if mesh==null:return null
	# nahastuse luuindeksid viitavad skin-i seostele; teisenda luunumbriteks
	var bind_bone: Array=[]
	if skin!=null:
		for i in skin.get_bind_count():
			var bone:=skin.get_bind_bone(i)
			if bone<0:bone=skeleton.find_bone(skin.get_bind_name(i))
			bind_bone.append(bone)
	var out:=ArrayMesh.new();var changed:=false
	for s in mesh.get_surface_count():
		var arrays: Array=mesh.surface_get_arrays(s)
		var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var bones=arrays[Mesh.ARRAY_BONES];var weights=arrays[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if bones==null or weights==null or index.is_empty():
			out.add_surface_from_arrays(mesh.surface_get_primitive_type(s),arrays);out.surface_set_material(out.get_surface_count()-1,mesh.surface_get_material(s));continue
		var per:=int(bones.size()/maxi(verts.size(),1))
		var dominant:=PackedInt32Array();dominant.resize(verts.size())
		for v in verts.size():
			var best:=0;var bw:=-1.0
			for k in per:
				if float(weights[v*per+k])>bw:bw=float(weights[v*per+k]);best=int(bones[v*per+k])
			dominant[v]=int(bind_bone[best]) if best<bind_bone.size() else best
		# sidusad osad (tipud, mis jagavad kolmnurka)
		var parent:=PackedInt32Array();parent.resize(verts.size())
		for v in verts.size():parent[v]=v
		for t in range(0,index.size(),3):
			var a:=root_of(parent,index[t])
			for k in [1,2]:
				var b:=root_of(parent,index[t+k])
				if b!=a:parent[b]=a
		var lo: Dictionary={};var hi: Dictionary={};var held: Dictionary={};var in_hand: Dictionary={}
		for v in verts.size():
			var r:=root_of(parent,v)
			if not held.has(r):held[r]=true;lo[r]=verts[v];hi[r]=verts[v];in_hand[r]=false
			if dominant[v] in hands:in_hand[r]=true
			elif not dominant[v] in wrist:held[r]=false
			lo[r]=(lo[r] as Vector3).min(verts[v]);hi[r]=(hi[r] as Vector3).max(verts[v])
		var keep:=PackedInt32Array()
		for t in range(0,index.size(),3):
			var r:=root_of(parent,index[t])
			if held[r] and in_hand[r] and ((hi[r] as Vector3)-(lo[r] as Vector3)).length()>=limit:changed=true;continue
			keep.append(index[t]);keep.append(index[t+1]);keep.append(index[t+2])
		if keep.is_empty():keep=PackedInt32Array([0,0,0])   # pind jääb alles (materjalide järjekord)
		arrays[Mesh.ARRAY_INDEX]=keep
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s),arrays)
		out.surface_set_material(out.get_surface_count()-1,mesh.surface_get_material(s))
	return out if changed else null

static func root_of(parent: PackedInt32Array,v: int) -> int:
	while parent[v]!=v:
		parent[v]=parent[parent[v]];v=parent[v]
	return v

## Relv käeluu külge: lähedal detailne võrk, kaugel lihtne (sama asend).
static func attach(skeleton: Skeleton3D,id: String,hand: String,size: float,style: String="") -> Node3D:
	var holder:=Node3D.new();holder.name="Arsenal_"+id;skeleton.add_child(holder)
	var bone:=skeleton.find_bone("hand_"+hand)
	for detail in [true,false]:
		var mi:=MeshInstance3D.new();mi.name="Near" if detail else "Far"
		mi.mesh=weapon_mesh(id,detail,size,hand,style)
		mi.skin=bone_skin(bone)
		holder.add_child(mi);mi.skeleton=mi.get_path_to(skeleton)
		mi.custom_aabb=AABB(Vector3(-4,-4,-4),Vector3(8,8,8))
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detail else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if detail:mi.visibility_range_end=DETAIL_DISTANCE;mi.visibility_range_end_margin=3.0
		else:mi.visibility_range_begin=DETAIL_DISTANCE;mi.visibility_range_begin_margin=3.0
	return holder

## Üks seos: tipud on käeluu ruumis (seose poos = ühik), nii sobib sama võrk igale luustikule.
static func bone_skin(bone: int) -> Skin:
	if not skins.has(bone):
		var skin:=Skin.new();skin.add_bind(bone,Transform3D.IDENTITY);skins[bone]=skin
	return skins[bone]

## Relva ruum -> käeluu ruum: ots sõrmede suunas (-Y), "üles" käe +Z suunas, käepide peopesas.
static func grip_transform(size: float,hand: String) -> Transform3D:
	var basis:=Basis(Vector3(1,0,0),Vector3(0,0,1),Vector3(0,-1,0))
	return Transform3D(basis.scaled(Vector3.ONE*size),Vector3(0,-0.085*size,0.01*size))

static func weapon_mesh(id: String,detail: bool,size: float,hand:="R",style: String="") -> ArrayMesh:
	style=Blades.style_for(id,style) if detail else ""
	var key:="%s:%s:%.3f:%s:%s" % [id,detail,size,hand,style]
	if not meshes.has(key):
		var b:=Builder.new(detail)
		if not style.is_empty():Blades.draw(b,id,style)
		else:build(b,id)
		meshes[key]=b.commit(grip_transform(size,hand))
	return meshes[key]

# ---------------------------------------------------------------- värvid
const WOOD:=Color("74512f");const DARK_WOOD:=Color("4b3220");const ASH:=Color("9a7a52");const LEATHER:=Color("3e2b1d")
const CORD:=Color("8c7553");const FLINT:=Color("6d6258");const CHERT:=Color("8a7f72");const STONE:=Color("7b766e")
const BRONZE:=Color("b07a3a");const IRON:=Color("6f7277");const STEEL:=Color("a7abb1");const BRASS:=Color("b9984c")
const HORN:=Color("d7c7a5");const BONE:=Color("ddd2b8");const CHAR:=Color("2b1d14");const SINEW:=Color("b29a6e")
const HIDE:=Color("6b4a30");const FUR:=Color("5a4330");const GREENSTONE:=Color("7b8a6c");const GRANITE:=Color("8a827a")

## Relvade kuju. Mõõdud meetrites, käepide z=0.
static func build(b: Builder,id: String) -> void:
	match id:
		"spear_flint":
			# Knapped leaf point lashed with sinew; a hide grip and a fur tuft.
			b.shaft(-0.78,1.30,0.018,0.016,ASH);b.band(-0.06,0.16,0.022,HIDE)
			b.band(1.20,1.25,0.022,SINEW);b.band(1.28,1.34,0.021,SINEW)
			b.sphere(Vector3(0,0,1.17),0.03,FUR,false,Vector3(1,1,1.6))
			b.blade(1.30,1.64,[0.014,0.034,0.044,0.040,0.026,0.0],0.013,FLINT,false,true)
		"spear_fire":
			b.shaft(-0.85,1.46,0.019,0.016,WOOD);b.knots(-0.6,1.3,0.019,5)
			b.band(-0.06,0.14,0.022,HIDE);b.band(1.36,1.42,0.019,SINEW)
			b.cone2(1.42,1.52,0.017,0.016,CHAR.lightened(0.15));b.cone(1.52,1.80,0.016,CHAR)
		"spear_bronze":
			b.shaft(-0.80,1.20,0.018,0.016,ASH);b.cone(-0.80,-0.95,0.019,BRONZE,true)
			b.shaft(1.18,1.32,0.022,0.018,BRONZE,true);b.blade(1.30,1.64,[0.028,0.048,0.038,0.0],0.012,BRONZE,true,true)
			b.band(0.0-0.12,0.12,0.020,LEATHER)
		"spear_iron":
			b.shaft(-0.85,1.24,0.018,0.016,ASH);b.cone(-0.85,-0.97,0.018,IRON,true)
			b.shaft(1.22,1.36,0.021,0.016,IRON,true);b.blade(1.34,1.76,[0.026,0.034,0.03,0.0],0.012,IRON,true,true)
		"javelin":
			b.shaft(-0.55,0.86,0.013,0.012,ASH);b.band(-0.04,0.06,0.016,LEATHER)
			b.shaft(0.84,1.10,0.006,0.005,IRON,true);b.cone(1.10,1.18,0.012,IRON,true,4)
		"javelin_bundle":
			for o in [Vector2(0.0,0.0),Vector2(0.025,0.02),Vector2(-0.02,0.025)]:
				b.offset=Vector3(o.x,o.y,0.0)
				b.shaft(-0.50,0.86,0.012,0.011,ASH);b.shaft(0.84,1.08,0.005,0.005,IRON,true);b.cone(1.08,1.15,0.011,IRON,true,4)
			b.offset=Vector3.ZERO;b.band(-0.03,0.03,0.04,LEATHER)
		"pike":
			b.shaft(-1.55,3.05,0.020,0.016,ASH);b.cone(-1.55,-1.62,0.021,IRON,true)
			b.shaft(2.96,3.12,0.019,0.015,IRON,true)
			for side in [-1,1]:b.box(Vector3(0,0.017*side,2.85),Vector3(0.008,0.006,0.28),IRON,true)
			b.blade(3.10,3.32,[0.02,0.026,0.018,0.0],0.012,STEEL,true,true)
		"halberd":
			b.shaft(-1.00,1.62,0.019,0.017,ASH);b.cone(-1.0,-1.08,0.02,IRON,true)
			b.blade(1.60,1.92,[0.022,0.026,0.016,0.0],0.012,STEEL,true,true)
			b.shaft(1.30,1.62,0.022,0.022,IRON,true)
			b.plate([Vector2(1.34,-0.02),Vector2(1.30,-0.10),Vector2(1.26,-0.21),Vector2(1.38,-0.235),Vector2(1.52,-0.22),Vector2(1.58,-0.12),Vector2(1.56,-0.02)],0.006,STEEL)
			b.plate([Vector2(1.44,0.02),Vector2(1.47,0.10),Vector2(1.58,0.15),Vector2(1.52,0.06),Vector2(1.52,0.02)],0.008,STEEL)
			for side in [-1,1]:b.box(Vector3(0,0.02*side,1.15),Vector3(0.006,0.006,0.32),IRON,true)
		"bill":
			b.shaft(-1.00,1.50,0.019,0.017,WOOD);b.cone(-1.0,-1.07,0.02,IRON,true)
			b.shaft(1.30,1.52,0.022,0.02,IRON,true)
			b.plate([Vector2(1.36,0.02),Vector2(1.38,-0.08),Vector2(1.50,-0.11),Vector2(1.66,-0.07),Vector2(1.80,0.04),Vector2(1.72,0.06),Vector2(1.64,-0.0),Vector2(1.56,0.03),Vector2(1.50,0.02)],0.007,STEEL)
			b.plate([Vector2(1.42,0.02),Vector2(1.46,0.11),Vector2(1.52,0.02)],0.008,STEEL)
			b.blade(1.50,1.72,[0.016,0.02,0.012,0.0],0.01,STEEL,true,true)
		"poleaxe":
			b.shaft(-0.90,1.10,0.019,0.018,DARK_WOOD);b.cone(-0.9,-1.0,0.02,STEEL,true)
			b.shaft(0.95,1.14,0.023,0.023,STEEL,true)
			b.plate([Vector2(1.00,-0.02),Vector2(0.96,-0.12),Vector2(1.04,-0.17),Vector2(1.16,-0.16),Vector2(1.18,-0.02)],0.007,STEEL)
			b.box(Vector3(0,0.06,1.08),Vector3(0.045,0.08,0.045),STEEL,true)
			b.blade(1.14,1.38,[0.02,0.022,0.014,0.0],0.012,STEEL,true,true)
			for side in [-1,1]:b.box(Vector3(0,0.022*side,0.84),Vector3(0.006,0.006,0.24),STEEL,true)
		"sword_leaf":
			hilt(b,0.10,BRONZE,LEATHER,"disc")
			b.blade(0.06,0.66,[0.018,0.022,0.026,0.03,0.022,0.0],0.008,BRONZE,true,true)
		"khopesh":
			b.shaft(-0.10,0.08,0.016,0.016,DARK_WOOD);b.sphere(Vector3(0,0,-0.11),0.02,BRONZE,true)
			b.shaft(0.08,0.30,0.012,0.012,BRONZE,true)
			b.plate([Vector2(0.28,0.01),Vector2(0.36,-0.02),Vector2(0.46,-0.07),Vector2(0.55,-0.14),Vector2(0.60,-0.20),Vector2(0.58,-0.25),Vector2(0.52,-0.20),Vector2(0.45,-0.13),Vector2(0.38,-0.07),Vector2(0.30,-0.02)],0.008,BRONZE)
		"knife_flint":
			# Antler grip, sinew lashing and a long knapped chert blade.
			b.shaft(-0.11,0.05,0.017,0.015,HORN);b.sphere(Vector3(0,0,-0.115),0.019,HORN.darkened(0.15))
			b.band(0.01,0.06,0.019,SINEW)
			b.blade(0.05,0.27,[0.016,0.024,0.022,0.014,0.0],0.008,CHERT,false,true)
		"gladius":
			hilt(b,0.10,DARK_WOOD,BONE,"ball")
			b.box(Vector3(0,0,0.055),Vector3(0.05,0.075,0.03),DARK_WOOD)
			b.blade(0.07,0.58,[0.024,0.024,0.023,0.022,0.0],0.009,STEEL,true,true)
		"spatha":
			hilt(b,0.11,IRON,LEATHER,"ball")
			b.box(Vector3(0,0,0.06),Vector3(0.03,0.09,0.022),IRON,true)
			b.blade(0.07,0.84,[0.022,0.022,0.021,0.02,0.015,0.0],0.008,STEEL,true,true)
		"seax":
			b.shaft(-0.11,0.04,0.016,0.015,HORN);b.box(Vector3(0,0,0.045),Vector3(0.022,0.05,0.015),BRASS,true)
			b.plate([Vector2(0.05,0.012),Vector2(0.30,0.016),Vector2(0.40,0.0),Vector2(0.43,-0.02),Vector2(0.30,-0.028),Vector2(0.05,-0.022)],0.007,STEEL)
		"arming_sword":
			hilt(b,0.12,STEEL,LEATHER,"wheel")
			b.box(Vector3(0,0,0.06),Vector3(0.018,0.22,0.018),STEEL,true)
			b.blade(0.07,0.90,[0.024,0.023,0.02,0.016,0.01,0.0],0.008,STEEL,true,true)
		"falchion":
			hilt(b,0.11,STEEL,LEATHER,"wheel")
			b.box(Vector3(0,0,0.06),Vector3(0.016,0.17,0.016),STEEL,true)
			b.plate([Vector2(0.07,0.016),Vector2(0.55,0.022),Vector2(0.72,0.02),Vector2(0.78,-0.01),Vector2(0.70,-0.05),Vector2(0.40,-0.04),Vector2(0.07,-0.022)],0.006,STEEL)
		"sabre":
			b.shaft(-0.10,0.05,0.015,0.014,LEATHER);b.sphere(Vector3(0,0,-0.11),0.016,BRASS,true)
			b.arc([Vector3(0,-0.03,-0.08),Vector3(0,-0.06,-0.02),Vector3(0,-0.055,0.04),Vector3(0,-0.02,0.07)],0.005,BRASS)
			b.box(Vector3(0,0,0.06),Vector3(0.02,0.06,0.014),BRASS,true)
			b.plate([Vector2(0.06,0.014),Vector2(0.40,0.03),Vector2(0.70,0.07),Vector2(0.86,0.12),Vector2(0.84,0.10),Vector2(0.68,0.045),Vector2(0.40,0.002),Vector2(0.06,-0.016)],0.006,STEEL)
		"axe_stone":
			# A polished greenstone celt through a thickened haft, bound with
			# sinew above and below; a hide grip at the butt.
			b.shaft(-0.08,0.40,0.017,0.020,WOOD);b.shaft(0.40,0.62,0.020,0.026,WOOD)
			b.sphere(Vector3(0,0,0.62),0.026,WOOD)
			b.band(-0.07,0.13,0.022,HIDE)
			b.sphere(Vector3(0,-0.07,0.52),0.05,GREENSTONE,false,Vector3(0.42,2.0,0.95))
			b.sphere(Vector3(0,-0.16,0.52),0.036,GREENSTONE.lightened(0.2),false,Vector3(0.25,0.6,1.3))
			b.band(0.44,0.48,0.030,SINEW);b.band(0.56,0.60,0.031,SINEW)
		"axe_bronze":
			b.shaft(-0.08,0.62,0.016,0.018,WOOD)
			b.shaft(0.47,0.58,0.024,0.024,BRONZE,true)
			b.plate([Vector2(0.48,-0.02),Vector2(0.44,-0.10),Vector2(0.38,-0.17),Vector2(0.46,-0.16),Vector2(0.52,-0.15),Vector2(0.60,-0.16),Vector2(0.66,-0.17),Vector2(0.60,-0.10),Vector2(0.57,-0.02)],0.009,BRONZE)
		"axe_bearded":
			b.shaft(-0.08,0.76,0.017,0.019,ASH);b.band(-0.06,0.12,0.02,LEATHER)
			b.shaft(0.64,0.74,0.024,0.024,IRON,true)
			b.plate([Vector2(0.66,-0.02),Vector2(0.62,-0.06),Vector2(0.50,-0.12),Vector2(0.48,-0.17),Vector2(0.60,-0.18),Vector2(0.74,-0.19),Vector2(0.78,-0.15),Vector2(0.73,-0.02)],0.008,IRON)
		"club_wood":
			b.shaft(-0.10,0.40,0.019,0.034,DARK_WOOD);b.shaft(0.40,0.66,0.034,0.05,DARK_WOOD)
			b.sphere(Vector3(0,0,0.66),0.052,DARK_WOOD);b.knots(0.2,0.62,0.042,6)
			b.band(-0.08,0.10,0.022,HIDE);b.band(0.11,0.13,0.023,SINEW)
		"mace_stone":
			# A perforated, ground stone disc on the haft, wedged with sinew.
			b.shaft(-0.10,0.62,0.017,0.019,WOOD);b.band(-0.08,0.10,0.021,HIDE)
			b.sphere(Vector3(0,0,0.55),0.068,GRANITE,false,Vector3(1.15,1.15,0.72))
			b.sphere(Vector3(0,0,0.55),0.060,GRANITE.lightened(0.12),false,Vector3(1.22,1.22,0.35))
			b.band(0.47,0.50,0.023,SINEW);b.band(0.60,0.63,0.022,SINEW)
		"mace_bronze":
			b.shaft(-0.10,0.54,0.016,0.018,WOOD)
			b.sphere(Vector3(0,0,0.58),0.05,BRONZE,true,Vector3(1,1,1.3))
			for a in 6:
				var angle:=TAU*a/6.0
				b.sphere(Vector3(cos(angle)*0.048,sin(angle)*0.048,0.58),0.016,BRONZE,true)
		"mace_flanged":
			b.shaft(-0.12,0.50,0.015,0.016,STEEL,true);b.band(-0.10,0.08,0.019,LEATHER);b.sphere(Vector3(0,0,-0.12),0.02,STEEL,true)
			for a in 6:
				var angle:=TAU*a/6.0
				var dir:=Vector3(cos(angle),sin(angle),0)
				b.plate_at(dir,[Vector2(0.44,0.012),Vector2(0.48,0.055),Vector2(0.58,0.058),Vector2(0.62,0.012)],0.006,STEEL)
			b.cone(0.60,0.68,0.014,STEEL,true)
		"warhammer":
			b.shaft(-0.10,0.70,0.016,0.017,DARK_WOOD);b.band(-0.08,0.10,0.019,LEATHER)
			for side in [-1,1]:b.box(Vector3(0,0.018*side,0.52),Vector3(0.006,0.005,0.22),STEEL,true)
			b.box(Vector3(0,-0.055,0.64),Vector3(0.045,0.07,0.045),STEEL,true)
			b.box(Vector3(0,-0.095,0.64),Vector3(0.055,0.012,0.055),STEEL,true)
			b.spike(Vector3(0,0.02,0.64),Vector3(0,0.14,0.60),0.016,STEEL)
			b.cone(0.66,0.76,0.012,STEEL,true)
		"throw_stone":
			b.sphere(Vector3(0,0.0,0.02),0.055,STONE,false,Vector3(1.0,0.85,1.15))
		"arrow":
			b.shaft(-0.02,0.70,0.0045,0.0045,ASH);b.cone(0.70,0.76,0.008,IRON,true,4)
			for a in 3:
				var angle:=TAU*a/3.0
				b.plate_at(Vector3(cos(angle),sin(angle),0),[Vector2(0.0,0.004),Vector2(0.03,0.022),Vector2(0.13,0.016),Vector2(0.12,0.004)],0.001,Color("c9c2b0"),true)
		"sling":
			for side in [-1,1]:b.arc([Vector3(0.0,0,0.0),Vector3(0.012*side,0.0,0.24),Vector3(0.03*side,0.0,0.46)],0.0035,CORD)
			b.sphere(Vector3(0,0,0.5),0.035,LEATHER,false,Vector3(1.3,0.6,1.0));b.sphere(Vector3(0,0.01,0.5),0.026,STONE)
			b.sphere(Vector3(0,0,0.0),0.014,CORD)
		"bow_self":bow(b,0.82,0.16,0.0,WOOD,0.016)
		"bow_composite":bow(b,0.62,0.10,0.09,SINEW,0.017)
		"bow_long":bow(b,0.95,0.17,0.0,ASH,0.017)
		"crossbow":
			b.box(Vector3(0,0.0,-0.05),Vector3(0.04,0.05,0.62),WOOD)
			b.box(Vector3(0,-0.04,-0.28),Vector3(0.045,0.09,0.2),WOOD)
			b.box(Vector3(0,0.03,0.08),Vector3(0.014,0.012,0.36),IRON,true)
			b.arc([Vector3(-0.33,0.01,0.16),Vector3(-0.17,0.01,0.25),Vector3(0,0.01,0.28),Vector3(0.17,0.01,0.25),Vector3(0.33,0.01,0.16)],0.012,STEEL)
			b.arc([Vector3(-0.33,0.012,0.16),Vector3(0,0.012,0.02),Vector3(0.33,0.012,0.16)],0.0025,CORD)
			b.arc([Vector3(-0.05,0.0,0.27),Vector3(-0.06,0.0,0.36),Vector3(0.0,0.0,0.40),Vector3(0.06,0.0,0.36),Vector3(0.05,0.0,0.27)],0.006,IRON)
			b.box(Vector3(0,-0.05,-0.02),Vector3(0.008,0.06,0.012),IRON,true)
			b.shaft(0.02,0.30,0.005,0.005,ASH);b.cone(0.30,0.34,0.008,IRON,true,4)
		"arquebus":gun(b,0.78,0.013,0.40,true,false)
		"musket":gun(b,1.02,0.012,0.46,true,false)
		"rifle":gun(b,0.86,0.011,0.46,false,true)
		"carbine":gun(b,0.56,0.011,0.40,false,false)
		"pistol":
			b.shaft(0.02,0.34,0.011,0.01,IRON,true);b.box(Vector3(0,0.0,0.12),Vector3(0.03,0.03,0.2),WOOD)
			b.sphere(Vector3(0.0,0.025,0.04),0.026,IRON,true,Vector3(0.5,1,1))
			b.box(Vector3(0,-0.07,-0.03),Vector3(0.028,0.13,0.04),WOOD);b.sphere(Vector3(0,-0.14,-0.05),0.03,BRASS,true)
		"lance":
			b.shaft(-0.90,0.12,0.026,0.03,WOOD);b.cone(-0.9,-1.0,0.026,IRON,true)
			b.shaft(0.30,2.55,0.03,0.016,ASH);b.band(-0.05,0.08,0.03,LEATHER)
			b.cone2(0.10,0.36,0.03,0.11,STEEL)
			b.blade(2.53,2.72,[0.016,0.02,0.012,0.0],0.012,STEEL,true,true)
			b.flag(2.2,2.45,0.16,Color("e8e0c8"))

static func hilt(b: Builder,grip: float,metal: Color,wrap: Color,pommel: String) -> void:
	b.shaft(-grip,0.05,0.015,0.014,wrap)
	match pommel:
		"disc":b.cone2(-grip-0.02,-grip,0.035,0.012,metal,true)
		"ball":b.sphere(Vector3(0,0,-grip-0.012),0.024,metal,metal!=DARK_WOOD)
		"wheel":b.shaft(-grip-0.02,-grip+0.005,0.03,0.03,metal,true)

static func bow(b: Builder,half: float,bend: float,recurve: float,color: Color,thick: float) -> void:
	var pts: Array=[]
	for i in 13:
		var y:=lerpf(-half,half,i/12.0)
		var u:=absf(y)/half
		var z:=-bend*u*u+recurve*maxf(0.0,(u-0.8)/0.2)*maxf(0.0,(u-0.8)/0.2)
		pts.append(Vector3(0,y,z))
	b.arc(pts,thick,color,true)
	b.band(-0.07,0.07,thick+0.006,LEATHER,Vector3.UP)
	var top: Vector3=pts[12];var bottom: Vector3=pts[0]
	b.tips=[top,bottom]
	# lähivaates joonistatakse vibunöör eraldi (tõmbub noolega kaasa), kaugel on see võrgu osa
	if not b.loose_string:b.arc([top,Vector3(0,0,top.z-0.02),bottom],0.0022,BONE)

static func gun(b: Builder,barrel: float,bore: float,stock: float,match_lock: bool,bayonet: bool) -> void:
	b.shaft(-0.02,barrel,bore+0.004,bore+0.002,IRON,true)
	b.box(Vector3(0,-0.022,barrel*0.42),Vector3(0.03,0.025,barrel*0.85),WOOD)
	b.shaft(0.05,barrel*0.95,0.0035,0.0035,ASH)
	b.offset=Vector3(0,-0.035,0);b.shaft(0.05,barrel*0.9,0.0035,0.0035,IRON,true);b.offset=Vector3.ZERO
	# kolb: kitsas kael käe juures, laieneb ja langeb veidi tagumiku poole (raua joonel)
	b.box(Vector3(0,-0.022,-0.05),Vector3(0.03,0.04,0.12),WOOD)
	b.box(Vector3(0,-0.035,-0.11-stock*0.25),Vector3(0.034,0.06,stock*0.5),WOOD)
	b.box(Vector3(0,-0.05,-0.11-stock*0.72),Vector3(0.038,0.085,stock*0.46),WOOD)
	b.box(Vector3(0,-0.05,-0.11-stock*0.96),Vector3(0.04,0.088,0.012),BRASS,true)
	b.box(Vector3(0.022,0.0,0.03),Vector3(0.008,0.028,0.09),IRON,true)
	if match_lock:b.arc([Vector3(0.026,-0.01,-0.02),Vector3(0.03,0.02,0.0),Vector3(0.028,0.03,0.03)],0.004,IRON)
	else:b.box(Vector3(0.024,0.018,0.0),Vector3(0.008,0.02,0.02),IRON,true)
	b.box(Vector3(0,-0.04,-0.01),Vector3(0.006,0.04,0.006),IRON,true)
	for z in [barrel*0.3,barrel*0.65]:b.band(z-0.01,z+0.01,bore+0.012,BRASS)
	if bayonet:
		b.shaft(barrel-0.04,barrel+0.03,bore+0.007,bore+0.007,STEEL,true)
		b.offset=Vector3(0,0.025,0)
		b.blade(barrel+0.02,barrel+0.42,[0.012,0.011,0.008,0.0],0.008,STEEL,true,true)
		b.offset=Vector3.ZERO


## Lihtne võrgu koostaja: kaks pinda (0 orgaaniline: puit, nahk, kivi; 1 metall), tipuvärvid.
class Builder:
	static var cache: Dictionary={}
	var detail: bool
	var loose_string:=false
	var tips: Array=[]
	var offset:=Vector3.ZERO
	var parts:=[{"v":[],"n":[],"c":[]},{"v":[],"n":[],"c":[]}]
	func _init(fine: bool) -> void:detail=fine
	func sides(n: int) -> int:return n if detail else maxi(3,int(n/2))
	func tri(a: Vector3,b: Vector3,c: Vector3,color: Color,metal: bool) -> void:
		var p: Dictionary=parts[1 if metal else 0]
		var n:=(b-a).cross(c-a)
		if n.length_squared()<1e-14:return
		n=n.normalized()
		if detail:
			# Brush the palette once as the shared near mesh is built. Work in
			# local art space, before posing: no screen shimmer, no extra pass.
			# Warm exposed planes, cool half-tones and a softer organic wash.
			var enamel:=clampf(.50+.37*n.y-.28*n.x+.20*n.z,0.,1.)
			var tone:=Color(.67,.75,.84).lerp(Color(1.09,1.04,.93),enamel) if metal else Color(.77,.74,.72).lerp(Color(1.08,1.04,.96),enamel)
			color=(color*tone).clamp()
		for v in [a,c,b]:   # Godot: päripäeva esikülg
			p.v.append(v+offset);p.n.append(n);p.c.append(color)
	func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,metal: bool) -> void:
		tri(a,b,c,color,metal);tri(a,c,d,color,metal)
	## silinder piki z-telge (kooniline)
	func shaft(z0: float,z1: float,r0: float,r1: float,color: Color,metal:=false,count:=8) -> void:
		var n:=sides(count)
		for i in n:
			var a0:=TAU*i/n;var a1:=TAU*(i+1)/n
			var s0:=Vector3(cos(a0),sin(a0),0);var s1:=Vector3(cos(a1),sin(a1),0)
			# varjundamine: väike värvikõikumine ümbermõõdul
			var shade:=color.darkened(0.06*(1.0+sin(a0*3.0)))
			quad(s0*r0+Vector3(0,0,z0),s1*r0+Vector3(0,0,z0),s1*r1+Vector3(0,0,z1),s0*r1+Vector3(0,0,z1),shade,metal)
			tri(Vector3(0,0,z1),s0*r1+Vector3(0,0,z1),s1*r1+Vector3(0,0,z1),color,metal)
			tri(Vector3(0,0,z0),s1*r0+Vector3(0,0,z0),s0*r0+Vector3(0,0,z0),color,metal)
	func band(z0: float,z1: float,r: float,color: Color,axis:=Vector3.BACK) -> void:
		if axis==Vector3.UP:
			var saved:=offset
			for i in 4:
				var y:=lerpf(z0,z1,i/3.0)
				sphere(Vector3(0,y,0),r,color,false,Vector3(1,0.35,1))
			offset=saved;return
		shaft(z0,z1,r,r,color,false,8)
	func cone(z0: float,z1: float,r: float,color: Color,metal:=false,count:=8) -> void:
		shaft(z0,z1,r,0.0005,color,metal,count)
	func cone2(z0: float,z1: float,r0: float,r1: float,color: Color,metal:=false) -> void:
		shaft(z0,z1,r0,r1,color,metal,10)
	## Lehekujuline tera: lõiked piki z-telge, laius profiili järgi, ristlõige romb (servad ±Y).
	func blade(z0: float,z1: float,widths: Array,thick: float,color: Color,metal: bool,rib: bool) -> void:
		var count:=widths.size()
		var rings: Array=[]
		for i in count:
			var z:=lerpf(z0,z1,float(i)/float(count-1))
			var w: float=widths[i];var t:=thick*(1.0 if rib else 0.7)*(0.35+0.65*w/maxf(0.001,widths.max()))
			rings.append([Vector3(0,w,z),Vector3(t,0,z),Vector3(0,-w,z),Vector3(-t,0,z)])
		var edge:=color.lightened(0.25)
		for i in count-1:
			var r0: Array=rings[i];var r1: Array=rings[i+1]
			for k in 4:
				var k2:=(k+1)%4
				var c:=edge if k in [0,3] else color
				quad(r0[k],r0[k2],r1[k2],r1[k],color if k%2==0 else color.darkened(0.08),metal)
		# alumine ots kinni
		var first: Array=rings[0]
		tri(first[0],first[1],first[2],color,metal);tri(first[0],first[2],first[3],color,metal)
	## Lame plaat (kirve-, hellebardi- ja kõvera mõõga tera): profiil (z,y) tasandis, paksus x-teljel,
	## serv (profiili välimised punktid) teravneb.
	func plate(profile: Array,thick: float,color: Color,stone:=false) -> void:
		plate_at(Vector3.UP,profile,thick,color,stone)
	func plate_at(up: Vector3,profile: Array,thick: float,color: Color,stone:=false) -> void:
		var side:=Vector3.BACK.cross(up).normalized()
		var poly:=PackedVector2Array()
		for p in profile:poly.append(p)
		var tris:=Geometry2D.triangulate_polygon(poly)
		if tris.is_empty():
			poly.reverse();tris=Geometry2D.triangulate_polygon(poly)
		var metal:=not stone
		var to3:=func(p: Vector2,s: float) -> Vector3:return up*p.y+Vector3(0,0,p.x)+side*s
		var mid:=Vector2.ZERO
		for p in poly:mid+=p
		mid/=poly.size()
		for i in range(0,tris.size(),3):
			var a:=poly[tris[i]];var b:=poly[tris[i+1]];var c:=poly[tris[i+2]]
			tri(to3.call(a,thick*0.5),to3.call(b,thick*0.5),to3.call(c,thick*0.5),color,metal)
			tri(to3.call(a,-thick*0.5),to3.call(c,-thick*0.5),to3.call(b,-thick*0.5),color,metal)
		var edge:=color.lightened(0.3) if metal else color.lightened(0.12)
		for i in poly.size():
			var a:=poly[i];var b:=poly[(i+1)%poly.size()]
			# serv kitsam kui keskosa (teritatud)
			var ta:=thick*0.5*(0.25 if (a-mid).length()>0.04 and not stone else 1.0)
			var tb:=thick*0.5*(0.25 if (b-mid).length()>0.04 and not stone else 1.0)
			quad(to3.call(a,ta),to3.call(b,tb),to3.call(b,-tb),to3.call(a,-ta),edge,metal)
	func box(center: Vector3,size: Vector3,color: Color,metal:=false) -> void:
		var h:=size*0.5
		var c:=[Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),
			Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z)]
		for f in [[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]:
			quad(center+c[f[0]],center+c[f[1]],center+c[f[2]],center+c[f[3]],color.darkened(0.04*f[0]),metal)
	func sphere(center: Vector3,r: float,color: Color,metal:=false,stretch:=Vector3.ONE) -> void:
		var rings:=4 if detail else 2;var seg:=sides(8)
		for i in rings:
			var t0:=PI*i/rings;var t1:=PI*(i+1)/rings
			for j in seg:
				var p0:=TAU*j/seg;var p1:=TAU*(j+1)/seg
				var f:=func(t: float,p: float) -> Vector3:return center+Vector3(sin(t)*cos(p),sin(t)*sin(p),cos(t))*r*stretch
				quad(f.call(t0,p0),f.call(t0,p1),f.call(t1,p1),f.call(t1,p0),color.darkened(0.1*float(i)/rings),metal)
	## Painduv nöör/varb punktide kaudu.
	func arc(points: Array,r: float,color: Color,metal:=false) -> void:
		for i in points.size()-1:
			var a: Vector3=points[i];var b: Vector3=points[i+1]
			var dir:=(b-a).normalized()
			var u:=dir.cross(Vector3.UP if absf(dir.y)<0.9 else Vector3.RIGHT).normalized();var v:=dir.cross(u)
			var n:=sides(6)
			for k in n:
				var a0:=TAU*k/n;var a1:=TAU*(k+1)/n
				var o0:=(u*cos(a0)+v*sin(a0))*r;var o1:=(u*cos(a1)+v*sin(a1))*r
				quad(a+o0,a+o1,b+o1,b+o0,color,metal)
	func spike(from: Vector3,to: Vector3,r: float,color: Color) -> void:
		var dir:=(to-from).normalized()
		var u:=dir.cross(Vector3.BACK if absf(dir.z)<0.9 else Vector3.RIGHT).normalized();var v:=dir.cross(u)
		for k in 4:
			var a0:=TAU*k/4.0;var a1:=TAU*(k+1)/4.0
			tri(from+(u*cos(a0)+v*sin(a0))*r,from+(u*cos(a1)+v*sin(a1))*r,to,color,true)
	func knots(z0: float,z1: float,r: float,count: int) -> void:
		if not detail:return
		for i in count:
			var z:=lerpf(z0,z1,(i+0.5)/count);var a:=float(i)*2.4
			sphere(Vector3(cos(a)*r,sin(a)*r,z),r*0.28,DARK_WOOD)
	## Väike lipuke (piigi- või odalipp).
	func flag(z0: float,z1: float,length: float,color: Color) -> void:
		var a:=Vector3(0,0.03,z0);var b:=Vector3(0,0.03,z1);var tip:=Vector3(0,0.03+length,(z0+z1)*0.5-0.04)
		tri(a,b,tip,color,false);tri(a,tip,b,color.darkened(0.15),false)
	func commit(grip: Transform3D,skinned:=true) -> ArrayMesh:
		var mesh:=ArrayMesh.new()
		for metal in [false,true]:
			var p: Dictionary=parts[1 if metal else 0]
			if p.v.is_empty():continue
			var verts:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray(p.c)
			var bones:=PackedInt32Array();var weights:=PackedFloat32Array()
			for i in p.v.size():
				verts.append(grip*p.v[i]);normals.append((grip.basis*p.n[i]).normalized())
				bones.append_array([0,0,0,0]);weights.append_array([1.0,0.0,0.0,0.0])
			var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colors
			if skinned:arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,material(metal))
		return mesh
	static func material(metal: bool) -> StandardMaterial3D:
		var key:="metal" if metal else "organic"
		if not Builder.cache.has(key):
			var m:=StandardMaterial3D.new();m.resource_name="arsenal_"+key
			m.vertex_color_use_as_albedo=true
			m.roughness=0.38 if metal else 0.82
			m.metallic=0.75 if metal else 0.0
			m.metallic_specular=0.6 if metal else 0.35
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			Builder.cache[key]=m
		return Builder.cache[key]
