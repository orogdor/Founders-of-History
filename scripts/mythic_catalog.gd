class_name MythicCatalog
extends RefCounted

const VERSION := 1
const VARIANTS := 5
const KINDS := ["goblin","wolf","griffin","dragon","orc","troll","forest_spirit","bog_beast","stone_golem","harpy","unicorn"]
const DATA := {
	"goblin":{"name":"Goblin","home":"Goblin village","habitat":"hills","count":8,"hp":90.0,"damage":5.0,"radius":1.0,"range":8,"interval":360.0,"height":1.3,"color":"8f9a55","hint":"At night it looks for a reachable store or an orc settlement. A thief that gets home can adapt the techniques it found. Defenders can win back the stolen load."},
	"wolf":{"name":"Wolf","home":"Wolf den","habitat":"forest","count":12,"hp":100.0,"damage":8.0,"radius":0.7,"range":6,"interval":300.0,"height":1.0,"color":"aab1b4","hint":"Hunts unprotected livestock. A herder, fences and guards protect the herd."},
	"griffin":{"name":"Griffin","home":"Griffin nest","habitat":"hills","count":5,"hp":650.0,"damage":22.0,"radius":1.0,"range":10,"interval":540.0,"height":2.7,"color":"d4b77a","flying":true,"hint":"Flies out to hunt livestock. Archers and manned towers scare it away."},
	"dragon":{"name":"Dragon","home":"Dragon's treasure cave","habitat":"hills","count":3,"hp":2400.0,"damage":60.0,"radius":0.0,"range":24,"interval":600.0,"height":5.5,"color":"bd754d","flying":true,"hint":"Guards a treasure. Passing by calmly is safe; attacking it or taking the treasure provokes revenge on your town."},
	"orc":{"name":"Orc","home":"Orc camp","habitat":"plains","count":7,"hp":280.0,"damage":24.0,"radius":1.5,"range":0,"interval":180.0,"height":2.25,"color":"8b9b61","hint":"Roams in the Stone Age and settles down in your Bronze Age. Orcs gather their own stores and trade them with neighbouring tribes. Too much felling or hunting widens the area they guard against the offender."},
	"troll":{"name":"Troll","home":"Troll den","habitat":"hills","count":5,"hp":900.0,"damage":32.0,"radius":1.0,"range":0,"interval":420.0,"height":3.6,"color":"8c9680","hint":"Guards a narrow pass. More dangerous at night; an offering of food calms it for a while. It is weaker by day."},
	"forest_spirit":{"name":"Forest spirit","home":"Sacred grove","habitat":"forest","count":4,"hp":850.0,"damage":20.0,"radius":0.0,"range":1,"interval":600.0,"height":3.1,"color":"8ca66b","hint":"A peaceful forest guardian. Felling near the grove angers it; an offering of wood restores peace and blesses forest work."},
	"bog_beast":{"name":"Bog troll","home":"Bog troll's pool","habitat":"marsh","count":4,"hp":600.0,"damage":20.0,"radius":0.8,"range":0,"interval":420.0,"height":2.5,"color":"8b9874","hint":"Lurks on wet ground. An offering of food grants temporary safe passage; it does not follow onto dry land."},
	"stone_golem":{"name":"Stone gargoyle","home":"Forgotten stone circle","habitat":"hills","count":4,"hp":1500.0,"damage":35.0,"radius":0.0,"range":1,"interval":600.0,"height":3.3,"color":"aaa99b","hint":"A winged stone guardian sleeps beside a deposit. Mining wakes it; an offering of stone allows five minutes of peaceful mining. Its heavy stone wings do not lift it into the air."},
	"harpy":{"name":"Harpy","home":"Harpies' cliff nest","habitat":"hills","count":5,"hp":180.0,"damage":10.0,"radius":1.0,"range":6,"interval":420.0,"height":1.9,"color":"ba9876","flying":true,"hint":"Robs food from nearby trade caravans. A military escort or archers scatter the flock."},
	"unicorn":{"name":"Unicorn","home":"Unicorn glade","habitat":"forest","count":3,"hp":450.0,"damage":0.0,"radius":0.0,"range":0,"interval":600.0,"height":2.25,"color":"dbe1cf","hint":"A rare peaceful creature. An offering of food heals a nearby army; after an attack it vanishes into the grove."}
}

static func entry(kind: String) -> Dictionary:
	return DATA.get(kind,DATA.wolf)

static func flying(kind: String) -> bool:
	return bool(entry(kind).get("flying",false))

static func title(site: Dictionary) -> String:
	if site.kind=="goblin" and site.get("villageStyle","")=="stilt":return "Goblin marsh village"
	if site.kind=="orc":return "Orc village" if site.get("settled",false) else "Orc nomad camp"
	return str(entry(str(site.kind)).home)

static func appearance(seed: int, id: int, member: int) -> int:
	return posmod(seed*31+id*173+member*19,VARIANTS)

static func orc_stats(age: int, ranged := false) -> Dictionary:
	var troops: Dictionary=preload("res://data/economy.json").data.troops
	var base: Dictionary=troops.archer if ranged else troops.axeman if age==0 else troops.get("bronze_swordsman",troops.bronze_axeman) if age==1 else troops.infantry
	return {"hp":float(base.hp)*(1. if ranged else 1.45),"damage":float(troops.archer.dmg)/3.0 if ranged else float(base.dmg)*2.0,"range":10.0 if ranged else 3.0,"role":"stone_thrower" if ranged else "melee"}
