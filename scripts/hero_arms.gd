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
## The soldier a hero of this class dresses and fights as, Stone Age to Renaissance.
## Later eras use the period's line soldier for every class.
const KINDS:={
	"blade":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"axe":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"spear":["spearman","bronze_spearman","infantry","halberdier","pikeman"],
	"mace":["axeman","bronze_axeman","infantry","man_at_arms","pikeman"],
	"bow":["archer","bronze_archer","iron_archer","crossbowman","arquebusier"],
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
const WEAPON_TIERS:=["Issued","Honed","Fine","Engraved","Masterwork","Gilded","Champion's","Runed","Heroic","Legendary"]
const ARMOUR_TIERS:=["Issued kit","Reinforced armour","Fitted armour","Emblazoned armour","Masterwork armour","Burnished armour","Champion's armour","Runed armour","Heroic regalia","Legendary regalia"]

static func class_of(hero: Dictionary) -> String:
	var chosen:=str(hero.get("classV1",""))
	if chosen in CLASSES:return chosen
	return CLASSES[posmod(hash(str(hero.get("name",""))+":class:"+str(int(hero.get("id",0)))),CLASSES.size())]

static func kind_for(hero_class: String,era: int) -> String:
	if era>4:return Wardrobe.kind_for_age(era)
	return str(KINDS.get(hero_class,KINDS.blade)[clampi(era,0,4)])

## Tier 1..10 for "weapon" or "armour". Older saves carried two master-made flags.
static func tier(hero: Dictionary,slot: String) -> int:
	var arms: Variant=hero.get("armsV1",{})
	var value:=int(arms.get(slot,1)) if arms is Dictionary else 1
	var old: Variant=hero.get("fineGearV1",{})
	if old is Dictionary and old.get("fine_weapon" if slot=="weapon" else "fine_armour",false):value=maxi(value,2)
	return clampi(value,1,MAX_TIER)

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
	return {"attack":int(p.baseAttack)+roundi(float(p.attack)*(tier(hero,"weapon")-1)),
		"defense":int(p.baseDefense)+roundi(float(p.defense)*(tier(hero,"armour")-1))}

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
		# Tier 1: the era's issued helmet and body armour, undecorated.
		for key: String in ["head","body"]:
			if full.has(key):kit[key]=full[key]
		if level>=2:
			for key: String in ["armour_mark"]:
				if full.has(key):kit[key]=full[key]
			kit.edging="undyed"
		if level>=3:
			for key: String in ["helmet_front","forge_helmet","shield_mark","sword","legs"]:
				if full.has(key):kit[key]=full[key]
		if level>=4:
			for key: String in ["armour_forge"]:
				if full.has(key):kit[key]=full[key]
		if level>=5 and era<=4:
			kit.body=Rules.ARMOUR[era].back()
			kit.head=Rules.CAPS[era].back()
	if level>=6:
		kit.surface="burnished"
		var forge: Dictionary=kit.get("armour_forge",{}).duplicate()
		if level>=10 and era in [1,2,3,4]:forge=Wardrobe.regalia(era,"myth")
		forge.polish=[0,0,0,0,0,70,82,90,96,100][level-1]
		if level>=7:forge.edge_tint="ochre"
		if level>=9 and era in [1,2,3,4]:forge.mythic=true
		kit.armour_forge=forge
	if level>=7:result.grade="elite"
	if level>=8:kit.edging="ochre"
	var bought: Variant=hero.get("fineGearV1",{})
	if bought is Dictionary and bought.get("travel_cloak",false):kit.cloak=true
	result.kit=Rules.clean(kind,kit)
	var weapon_tier:=tier(hero,"weapon")
	result.weapon=weapon_id(hero_class,era,weapon_tier)
	result.weaponTier=weapon_tier
	return result
