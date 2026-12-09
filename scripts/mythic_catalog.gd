class_name MythicCatalog
extends RefCounted

const VERSION := 1
const VARIANTS := 5
const KINDS := ["goblin","wolf","griffin","dragon","orc","troll","forest_spirit","bog_beast","stone_golem","harpy","unicorn"]
const DATA := {
	"goblin":{"name":"Goblin","home":"Goblinite küla","habitat":"hills","count":8,"hp":90.0,"damage":5.0,"radius":1.0,"range":8,"interval":360.0,"height":1.3,"color":"8f9a55","hint":"Öösel otsib ligipääsetavat ladu või orkide asulat. Koju jõudnud varas võib kohandada leitud töövõtteid. Kaitsjad saavad varastatud koorma tagasi."},
	"wolf":{"name":"Hunt","home":"Hundikoobas","habitat":"forest","count":12,"hp":100.0,"damage":8.0,"radius":0.7,"range":6,"interval":300.0,"height":1.0,"color":"aab1b4","hint":"Jahib kaitseta kariloomi. Karjane, piirded ja valvurid kaitsevad karja."},
	"griffin":{"name":"Grifoon","home":"Grifoonipesa","habitat":"hills","count":5,"hp":650.0,"damage":22.0,"radius":1.0,"range":10,"interval":540.0,"height":2.7,"color":"d4b77a","flying":true,"hint":"Lendab kariloomi jahtima. Vibukütid ja mehitatud tornid peletavad ta eemale."},
	"dragon":{"name":"Draakon","home":"Draakoni aardekoobas","habitat":"hills","count":3,"hp":2400.0,"damage":60.0,"radius":0.0,"range":24,"interval":600.0,"height":5.5,"color":"bd754d","flying":true,"hint":"Valvab aaret. Rahulikult möödumine on ohutu; ründamine või aarde võtmine vallandab kättemaksu sinu linnale."},
	"orc":{"name":"Ork","home":"Orkide laager","habitat":"plains","count":7,"hp":280.0,"damage":24.0,"radius":1.5,"range":0,"interval":180.0,"height":2.25,"color":"8b9b61","hint":"Kiviajal rändab, sinu pronksiajal jääb paikseks. Orkid koguvad oma varud ja vahetavad neid naaberhõimudega. Liigne raie või küttimine laiendab valvatavat ala rikkuja suhtes."},
	"troll":{"name":"Troll","home":"Trolli urg","habitat":"hills","count":5,"hp":900.0,"damage":32.0,"radius":1.0,"range":0,"interval":420.0,"height":3.6,"color":"8c9680","hint":"Valvab kitsast läbipääsu. Öösel ohtlikum; toiduand rahustab ta mõneks ajaks. Päeval on ta nõrgem."},
	"forest_spirit":{"name":"Metsavaim","home":"Püha hiis","habitat":"forest","count":4,"hp":850.0,"damage":20.0,"radius":0.0,"range":1,"interval":600.0,"height":3.1,"color":"8ca66b","hint":"Rahumeelne metsa valvur. Hiie lähedal langetamine vihastab teda; puiduand taastab rahu ja õnnistab metsatööd."},
	"bog_beast":{"name":"Sookoll","home":"Sookolli laugas","habitat":"marsh","count":4,"hp":600.0,"damage":20.0,"radius":0.8,"range":0,"interval":420.0,"height":2.5,"color":"8b9874","hint":"Varitseb märjal maal. Toiduand tagab ajutise turvalise läbipääsu; kuivale maale ei jälita."},
	"stone_golem":{"name":"Kivigargui","home":"Unustatud kiviring","habitat":"hills","count":4,"hp":1500.0,"damage":35.0,"radius":0.0,"range":1,"interval":600.0,"height":3.3,"color":"aaa99b","hint":"Tiibadega kivivalvur magab maardla kõrval. Kaevandamine äratab ta; kiviand lubab viis minutit rahulikult kaevandada. Rasked kivitiivad teda lendu ei tõsta."},
	"harpy":{"name":"Harpia","home":"Harpiate kaljupesa","habitat":"hills","count":5,"hp":180.0,"damage":10.0,"radius":1.0,"range":6,"interval":420.0,"height":1.9,"color":"ba9876","flying":true,"hint":"Röövib lähedaste kaubavooride toitu. Sõjaväeline saatja või vibukütid ajavad parve laiali."},
	"unicorn":{"name":"Ükssarvik","home":"Ükssarviku lagendik","habitat":"forest","count":3,"hp":450.0,"damage":0.0,"radius":0.0,"range":0,"interval":600.0,"height":2.25,"color":"dbe1cf","hint":"Haruldane rahumeelne olend. Toiduand tervendab lähedal olevat väge; ründamise järel kaob ta hiide."}
}

static func entry(kind: String) -> Dictionary:
	return DATA.get(kind,DATA.wolf)

static func flying(kind: String) -> bool:
	return bool(entry(kind).get("flying",false))

static func title(site: Dictionary) -> String:
	if site.kind=="goblin" and site.get("villageStyle","")=="stilt":return "Goblinite sooküla"
	if site.kind=="orc":return "Orkide küla" if site.get("settled",false) else "Orkide rändlaager"
	return str(entry(str(site.kind)).home)

static func appearance(seed: int, id: int, member: int) -> int:
	return posmod(seed*31+id*173+member*19,VARIANTS)

static func orc_stats(age: int, ranged := false) -> Dictionary:
	var troops: Dictionary=preload("res://data/economy.json").data.troops
	var base: Dictionary=troops.archer if ranged else troops.axeman if age==0 else troops.get("bronze_swordsman",troops.bronze_axeman) if age==1 else troops.infantry
	return {"hp":float(base.hp),"damage":float(troops.archer.dmg)/3.0 if ranged else float(base.dmg)*2.0,"range":10.0 if ranged else 3.0,"role":"stone_thrower" if ranged else "melee"}
