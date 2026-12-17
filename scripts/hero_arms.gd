extends RefCounted
## Hero classes and their ten weapon and ten armour tiers.
## A class decides which kind of weapon a hero fights with and which soldier
## of the era he dresses as. Tier 1 is that era soldier's own issue; each
## higher tier is bought in town (one master-made piece plus gold) once the
## hero's level reaches it, adds attack or defence, and looks grander.
## Higher tiers stay within the hero's era: they change finish, decoration
## and silhouette choice, never introduce a later-era weapon.
const Wardrobe=preload("res://scripts/hero_wardrobe.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")

const MAX_TIER:=10
const CLASSES:=["blade","axe","spear","mace","bow"]
const CLASS_NAMES:={"blade":"Blade master","axe":"Axe warrior","spear":"Spear warden","mace":"Mace guardian","bow":"Ranger"}
## Weapon families each class may carry.
const FAMILIES:={"blade":["sword"],"axe":["axe"],"spear":["spear","polearm","pike"],"mace":["mace"],"bow":["bow","crossbow","gun"]}
## The soldier a hero of this class dresses and fights as. Past the end of a
## list the period's line soldier serves every class.
const KINDS:={
	"blade":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"axe":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"spear":["spearman","bronze_spearman","infantry","halberdier","pikeman"],
	"mace":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"bow":["archer","bronze_archer","iron_archer","crossbowman","arquebusier","rifleman"],
}
## Attack per weapon tier and defence per armour tier. Tier 1 adds nothing,
## so a new hero keeps the earlier balance; classes part ways as they climb.
const PROFILE:={
	"blade":{"attack":1.5,"defense":1.0,"baseAttack":0,"baseDefense":0},
	"axe":{"attack":2.0,"defense":1.0,"baseAttack":0,"baseDefense":0},
	"spear":{"attack":1.25,"defense":1.25,"baseAttack":0,"baseDefense":0},
	"mace":{"attack":1.25,"defense":1.5,"baseAttack":0,"baseDefense":0},
	"bow":{"attack":1.75,"defense":1.0,"baseAttack":0,"baseDefense":0},
}
## Finer silhouettes later in each list; tier 5+ carries the finest of the era.
const PRESTIGE:=["knife_flint","sword_leaf","khopesh","seax","gladius","spatha","falchion","arming_sword","sabre",
	"axe_stone","axe_bronze","axe_bearded","spear_fire","spear_flint","spear_bronze","spear_iron","bill","halberd","poleaxe","pike",
	"club_wood","mace_stone","mace_bronze","mace_flanged","warhammer","bow_self","bow_composite","bow_long","crossbow","arquebus","musket","carbine","rifle"]
## Light or heavy armour, chosen per hero (default by class). Light is quicker
## on the road and turns some armour into striking power; heavy guards more.
const WEIGHTS:=["light","heavy"]
const WEIGHT_NAMES:={"light":"Light armour","heavy":"Heavy armour"}
const DEFAULT_WEIGHT:={"blade":"heavy","axe":"light","spear":"heavy","mace":"heavy","bow":"light"}
const WEIGHT_PROFILE:={"light":{"defense":.8,"attack":.5,"road":1},"heavy":{"defense":1.3,"attack":0.,"road":-1}}
## Helmet and body for each era, light and heavy (Stone Age to Modern).
const PIECES:=[
	{"light":{"head":"stone_fur_hood"},"heavy":{"head":"stone_fur_hood","body":"mil_hide_armor"}},
	{"light":{"head":"bronze_felt_cap","body":"mil_leather_cuirass"},"heavy":{"head":"mil_bronze_helmet","body":"mil_bronze_cuirass"}},
	{"light":{"head":"mil_negau_bronze","body":"mil_leather_cuirass"},"heavy":{"head":"mil_iron_riveted_helm","body":"mil_mail_shirt"}},
	{"light":{"head":"mil_kettle_hat","body":"mil_gambeson"},"heavy":{"head":"mil_great_helm","body":"mil_plate_cuirass"}},
	{"light":{"head":"mil_felt_hat","body":"mil_gambeson"},"heavy":{"head":"mil_morion","body":"mil_plate_cuirass"}},
	{"light":{"head":"mil_kepi","body":"mil_team_coat"},"heavy":{"head":"mil_shako","body":"mil_team_coat"}},
	{"light":{"head":"mod_cap"},"heavy":{"head":"mil_combat_helmet","body":"mil_plate_carrier"}},
]
## Helmet crest that matches the hero's personal style.
const CRESTS:={"sun":"sun","raven":"wing","grove":"ridge","myth":"wing"}
## Grandest era finish a piece can take, best first.
const FINISH_ORDER:=["burnished","darkened","smoked","waxed","matte"]
## After the Renaissance the spear class fights with the bayonet.
const LATE_WEAPON:={"spear":"rifle"}
const WEAPON_TIERS:=["Issued","Honed","Fine","Engraved","Masterwork","Gilded","Champion's","Runed","Heroic","Legendary"]
const ARMOUR_TIERS:=["Issued kit","Reinforced armour","Fitted armour","Emblazoned armour","Masterwork armour","Burnished armour","Champion's armour","Runed armour","Heroic regalia","Legendary regalia"]

static func class_of(hero: Dictionary) -> String:
	var chosen:=str(hero.get("classV1",""))
	if chosen in CLASSES:return chosen
	return CLASSES[posmod(hash(str(hero.get("name",""))+":class:"+str(int(hero.get("id",0)))),CLASSES.size())]

static func kind_for(hero_class: String,era: int) -> String:
	var kinds: Array=KINDS.get(hero_class,KINDS.blade)
	if era>=kinds.size():return Wardrobe.kind_for_age(era)
	return str(kinds[clampi(era,0,kinds.size()-1)])

## Tier 1..10 for "weapon" or "armour". Older saves carried two master-made flags.
static func tier(hero: Dictionary,slot: String) -> int:
	var arms: Variant=hero.get("armsV1",{})
	var value:=int(arms.get(slot,1)) if arms is Dictionary else 1
	var old: Variant=hero.get("fineGearV1",{})
	if old is Dictionary and old.get("fine_weapon" if slot=="weapon" else "fine_armour",false):value=maxi(value,2)
	return clampi(value,1,MAX_TIER)

static func weight_of(hero: Dictionary) -> String:
	var chosen:=str(hero.get("armourWeightV1",""))
	return chosen if chosen in WEIGHTS else str(DEFAULT_WEIGHT[class_of(hero)])

static func set_tier(hero: Dictionary,slot: String,value: int) -> void:
	var arms: Dictionary=hero.get("armsV1",{}) if hero.get("armsV1",{}) is Dictionary else {}
	arms[slot]=clampi(value,1,MAX_TIER)
	hero.armsV1=arms

## Gold for one step up to `value`, on top of one master-made piece from the town.
static func price(slot: String,value: int) -> int:
	var step:=maxi(0,value-1)
	var gold:=8*step+2*step*step
	return int(ceil(gold*1.25)) if slot=="armour" else gold

static func bonus(hero: Dictionary) -> Dictionary:
	var p: Dictionary=PROFILE[class_of(hero)]
	var w: Dictionary=WEIGHT_PROFILE[weight_of(hero)]
	var armour:=tier(hero,"armour")-1
	return {"attack":int(p.baseAttack)+roundi(float(p.attack)*(tier(hero,"weapon")-1)+float(w.attack)*armour),
		"defense":int(p.baseDefense)+roundi(float(p.defense)*float(w.defense)*armour)}

## Tiles added to or taken from a hero's daily road by the armour weight.
static func road(hero: Dictionary) -> int:
	return int(WEIGHT_PROFILE[weight_of(hero)].road)

## Weapons this class may carry in the era, earliest first.
static func allowed(hero_class: String,era: int) -> Array:
	var ids: Array=[]
	for id: String in Arsenal.WEAPONS:
		var w: Dictionary=Arsenal.WEAPONS[id]
		if w.get("item",false) or int(w.era)>era or str(w.family) not in FAMILIES[hero_class]:continue
		ids.append(id)
	ids.sort_custom(func(a,b):return int(Arsenal.WEAPONS[a].era)<int(Arsenal.WEAPONS[b].era))
	return ids

## Tier 1 is the era soldier's own weapon; from tier 5 the finest silhouette of the era.
static func weapon_id(hero_class: String,era: int,value: int) -> String:
	if era>=5 and LATE_WEAPON.has(hero_class):return str(LATE_WEAPON[hero_class])
	var ids:=allowed(hero_class,era)
	if ids.is_empty():return ""
	var newest:=int(Arsenal.WEAPONS[ids.back()].era)
	var current: Array=ids.filter(func(id):return int(Arsenal.WEAPONS[id].era)==newest)
	var loadout: Dictionary=Arsenal.LOADOUTS.get(kind_for(hero_class,era),{})
	var standard:=str(current[0])
	for id: String in loadout.get("melee",[])+[str(loadout.get("ranged",""))]:
		if id in current:standard=id;break
	if value<5:return standard
	var best:=standard
	for id: String in current:
		if PRESTIGE.find(id)>PRESTIGE.find(best):best=id
	return best

## The finest sewing choice the era allows, from a list ordered plain to fine.
static func best_of(order: Array,field: String,era: int) -> String:
	var best:="none"
	for key: String in order:
		if int(Rules.Sewing.choice(field,key,era).code)>0:best=key
	return best

static func class_name_of(hero: Dictionary) -> String:
	return CLASS_NAMES[class_of(hero)]

static func weapon_name(hero_class: String,era: int,value: int) -> String:
	var id:=weapon_id(hero_class,era,value)
	var noun:=TranslationServer.translate(str(Arsenal.WEAPONS.get(id,{}).get("name","Weapon")))
	return "%s %s" % [TranslationServer.translate(WEAPON_TIERS[clampi(value,1,MAX_TIER)-1]),noun.to_lower() if value>1 else noun]

static func armour_name(value: int) -> String:
	return TranslationServer.translate(ARMOUR_TIERS[clampi(value,1,MAX_TIER)-1])

## The figure for a hero: class soldier, armour tier finish, bought cloak.
static func outfit(era: int,hero: Dictionary) -> Dictionary:
	era=clampi(era,0,Wardrobe.CARRIERS.size()-1)
	var hero_class:=class_of(hero)
	var kind:=kind_for(hero_class,era)
	var personal:=Wardrobe.look(era,int(hero.get("id",0)),str(hero.get("style","")),{},kind)
	var result:={"kind":kind,"style":personal.style,"issue":"standard","grade":"standard"}
	var level:=tier(hero,"armour")
	var authored: Dictionary=hero.get("authoredKit",{}) if hero.get("authoredKit",{}) is Dictionary else {}
	var kit: Dictionary={}
	if not authored.is_empty():
		kit=authored.duplicate(true)
	else:
		var full: Dictionary=personal.kit
		# Tier 1: the era's light or heavy issue helmet and body, undecorated.
		var weight:=weight_of(hero)
		kit.merge(PIECES[era][weight],true)
		# Leg wear follows the weight from the start: wraps or puttees for light,
		# hide, greaves or padding for heavy.
		kit.legs="wraps" if weight=="light" else "hide" if era==0 else "greaves" if era<=4 else "padded"
		if level>=2:
			if full.has("armour_mark"):kit.armour_mark=full.armour_mark
			kit.edging="undyed"
		if level>=3:
			for key: String in ["helmet_front","forge_helmet","shield_mark","sword"]:
				if full.has(key):kit[key]=full[key]
		if level>=3:kit.crest=CRESTS.get(str(personal.style),"ridge")
		if level>=4:
			if full.has("armour_forge"):kit.armour_forge=full.armour_forge
			kit.closure=best_of(["tie","toggle","pin","buttons","zip"],"closure",era)
		if level>=5 and era>=5:
			result.issue="dress"
			if weight=="heavy" and era==5:kit.cloak=true
		if level>=6:kit.lining=best_of(["fur","linen","wool","quilt","silk"],"lining",era)
	if level>=6:
		for finish: String in FINISH_ORDER:
			if finish in Rules.surface_options(kind,kit):
				kit.surface=finish
				break
		if era<=4:
			var forge: Dictionary=kit.get("armour_forge",{}).duplicate()
			if forge.is_empty() and era<=4:forge=Wardrobe.regalia(era,str(personal.style))
			if level>=10 and era in [1,2,3,4]:forge=Wardrobe.regalia(era,"myth")
			forge.polish=[0,0,0,0,0,70,82,90,96,100][level-1]
			if level>=7:forge.edge_tint="ochre"
			if level>=9:
				if era in [1,2,3,4]:forge.mythic=true
				else:forge.border_style="frets"
			kit.armour_forge=forge
	if level>=7:result.grade="elite"
	if level>=8:
		kit.edging="ochre"
		result.issue="dress"
	var bought: Variant=hero.get("fineGearV1",{})
	if bought is Dictionary and bought.get("travel_cloak",false):kit.cloak=true
	result.kit=Rules.clean(kind,kit)
	result.weight=weight_of(hero)
	var weapon_tier:=tier(hero,"weapon")
	result.weapon=weapon_id(hero_class,era,weapon_tier)
	result.weaponTier=weapon_tier
	return result
