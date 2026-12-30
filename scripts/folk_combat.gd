extends RefCounted
## A mythic band uses the existing melee formation and navigation. Its warriors
## keep their own strength, spacing and weapons. Never edit shared troop data.
const Contact=preload("res://scripts/battle_contact.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")

static func opponent(unit:Dictionary,man:Dictionary={}) -> String:
	var kind:=str(unit.get("mythicKind",unit.get("kind","")))
	if kind in ["troll","giant","stone_golem"]:return "giant"
	if not man.get("dismounted",false) and (Contact.troop_role(kind)=="cavalry" or kind in ["bronze_cavalry","dragoon","cuirassier"]):return "rider"
	return "foot"

static func counter(profile:String) -> float:
	return 1.32 if profile=="rider" else 1.14 if profile=="giant" else 1.

static func band(kind:String,age:int,team:int,army:int,count:int,thrower:=false) -> Dictionary:
	assert(kind in ["orc","troll"] and count>0)
	var stats:=Catalog.orc_stats(age,thrower) if kind=="orc" else Catalog.entry(kind)
	var base:="slinger" if thrower else "axeman" if age==0 else "bronze_axeman" if age==1 else "infantry"
	var unit:={"kind":base,"mythicKind":kind,"mythicAge":age,"team":team,"armyId":army,"menCount":count}
	var hp:=float(stats.hp)*count/float(Contact.band_size(kind))
	unit.hp=hp
	unit.maxHp=hp
	return unit
