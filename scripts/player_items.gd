extends RefCounted
## Personal property shared by player and roaming heroes. Prices are base
## values. The physical outfitter quotes the local cost before each trade.
## Weapon and armour IDs deliberately match WeaponArsenal and WardrobeIssue.

const MELEE := ["axe_stone", "sword_leaf", "gladius", "arming_sword", "sabre", "sabre", "sabre"]
const RANGED := ["bow_self", "bow_composite", "bow_long", "crossbow", "musket", "rifle", "carbine"]
const HEAD := ["stone_fur_hood", "mil_bronze_helmet", "mil_iron_riveted_helm", "mil_kettle_hat", "mil_morion", "mil_shako", "mil_combat_helmet"]
const BODY := ["mil_hide_armor", "mil_bronze_cuirass", "mil_mail_shirt", "mil_mail_hauberk", "mil_plate_cuirass", "mil_team_coat", "mil_plate_carrier"]
const SHIELD := ["hide_shield", "round_shield", "boss_shield", "heater_shield"]
const KEEPSAKES := ["oak_pin", "waystone", "bronze_mark"]
const AMMO := {"bow":"arrow", "crossbow":"bolt", "gun":"shot"}
const RECIPES := {
	"bandage":{"herb":1, "cloth":1},
	"ration":{"game":1, "herb":1},
	"salve":{"herb":2, "cloth":1, "hide":1},
	"arrow":{"wood":1, "flint":1},
	"bolt":{"wood":1, "iron":1},
	"shot":{"iron":1, "powder":1},
	"fang_necklace":{"fang":2, "hide":1},
	"hide_boots":{"hide":2},
	"hide_shield":{"wood":2, "hide":1},
	"knife_flint":{"flint":1, "wood":1},
	"axe_stone":{"flint":2, "wood":1, "hide":1},
	"spear_flint":{"flint":2, "wood":2},
	"bow_self":{"wood":2, "hide":1, "cloth":1},
	"spear_bronze":{"bronze":1, "wood":2, "hide":1},
	"axe_bronze":{"bronze":2, "wood":1},
	"axe_bearded":{"iron":2, "wood":1},
	"spear_iron":{"iron":1, "wood":2, "hide":1},
	"warhammer":{"iron":2, "wood":1, "hide":1},
}
const BATCH := {"arrow":4, "bolt":4, "shot":5}
# Basic first aid, rations, arrows and a flint knife can be made untrained.
# Intermediate recipes open with a relevant skill, even for wandering heroes.
const TRAINING := {
	"salve":{"skill":"survival","rank":2},
	"fang_necklace":{"skill":"survival","rank":1},
	"hide_boots":{"skill":"survival","rank":1},
	"hide_shield":{"skill":"guard","rank":1},
	"bow_self":{"skill":"marksman","rank":1},
	"bolt":{"skill":"marksman","rank":1},
	"shot":{"skill":"marksman","rank":2},
	"axe_stone":{"skill":"might","rank":1},
	"spear_flint":{"skill":"might","rank":1},
	"axe_bronze":{"skill":"might","rank":1},
	"spear_bronze":{"skill":"might","rank":1},
	"axe_bearded":{"skill":"might","rank":2},
	"spear_iron":{"skill":"might","rank":2},
	"warhammer":{"skill":"might","rank":3},
}

static func _weapon(title:String, age:int, style:String, price:int, kg:float,
		power:int, reach:float, cost:int, delay:float, desc:String) -> Dictionary:
	return {"name":title,"kind":"weapon","slot":"weapon","style":style,"price":price,
		"weight":kg,"age":age,"damage":power,"range":reach,"cost":cost,"delay":delay,
		"ammo":AMMO.get(style,""),"desc":desc}

static func _gear(title:String, age:int, slot:String, price:int, kg:float,
		armor:int, desc:String, bonus:Dictionary={}) -> Dictionary:
	var piece := {"name":title,"kind":"charm" if slot=="charm" else "armor",
		"slot":slot,"price":price,"weight":kg,"age":age,"armor":armor,"desc":desc}
	piece.merge(bonus)
	return piece

static func _goods(title:String, age:int, kind:String, price:int, kg:float,
		desc:String, healing:int=0, energy:int=0) -> Dictionary:
	return {"name":title,"kind":kind,"slot":"","price":price,"weight":kg,
		"age":age,"desc":desc,"healing":healing,"energy":energy}

static func _catalogue() -> Dictionary:
	var all := {
		# A shorter blade costs less stamina. A spear trades recovery for reach.
		"club_wood":_weapon("Knotted club",0,"club",5,1.3,14,1.85,13,.70,"Easy to swing, even when tired."),
		"knife_flint":_weapon("Flint knife",0,"sword",8,.35,11,1.38,8,.42,"Quick cuts within arm's reach."),
		"axe_stone":_weapon("Stone axe",0,"axe",14,1.4,18,1.9,16,.76,"A ground edge bound to an ash haft."),
		"spear_flint":_weapon("Flint spear",0,"spear",13,1.5,22,3.10,20,1.04,"Keep a charging animal at a distance."),
		"bow_self":_weapon("Self bow",0,"bow",16,.85,15,28.,14,.93,"A single bent stave. Uses arrows."),
		"sword_leaf":_weapon("Bronze leaf sword",1,"sword",24,1.0,20,2.1,14,.68,"A broad leaf blade with a solid grip."),
		"axe_bronze":_weapon("Bronze crescent axe",1,"axe",26,1.8,25,2.,19,.86,"The heavy crescent lands a deep cut."),
		"mace_bronze":_weapon("Bronze mace",1,"club",25,1.75,26,1.95,19,.89,"A cast bronze head on a hide-bound haft."),
		"spear_bronze":_weapon("Bronze spear",1,"spear",23,1.6,25,3.2,19,1.0,"A cast tip with a socket for the shaft."),
		"bow_composite":_weapon("Composite bow",1,"bow",28,1.,19,34.,15,.94,"Horn, sinew and wood. Uses arrows."),
		"gladius":_weapon("Short sword",2,"sword",32,1.,22,2.,14,.64,"A short thrusting blade for close quarters."),
		"axe_bearded":_weapon("Bearded axe",2,"axe",34,1.8,29,2.15,20,.89,"A long cutting edge on a light head."),
		"spear_iron":_weapon("Iron spear",2,"spear",30,1.8,28,3.3,19,.97,"A narrow forged point and a long shaft."),
		"bow_long":_weapon("Longbow",2,"bow",35,1.2,24,42.,18,1.04,"A long draw and a heavy shaft. Uses arrows."),
		"arming_sword":_weapon("Arming sword",3,"sword",42,1.25,25,2.35,15,.68,"A straight double edge and cross guard."),
		"warhammer":_weapon("War hammer",3,"club",44,2.,34,2.,22,.96,"A heavy head for a crushing blow."),
		"crossbow":_weapon("Crossbow",3,"crossbow",46,3.1,34,44.,15,1.43,"A powerful shot with a slow reload. Uses bolts."),
		"sabre":_weapon("Sabre",4,"sword",46,1.,27,2.40,14,.63,"A curved blade for sweeping cuts."),
		"musket":_weapon("Musket",4,"gun",52,4.1,42,49.,14,1.62,"A slow muzzle loader. Uses shot."),
		"rifle":_weapon("Rifle",5,"gun",66,4.,44,62.,13,1.25,"A long barrel for distant targets. Uses shot."),
		"carbine":_weapon("Carbine",6,"gun",78,3.,39,58.,11,.84,"A compact shoulder arm. Uses shot."),

		"stone_fur_hood":_gear("Fur hood",0,"head",8,.38,1,"A warm hood lined with hide."),
		"mil_bronze_helmet":_gear("Bronze helmet",1,"head",17,1.1,2,"A hammered bronze bowl with a padded rim."),
		"mil_iron_riveted_helm":_gear("Riveted helmet",2,"head",23,1.5,3,"Riveted iron plates with a cheek guard."),
		"mil_kettle_hat":_gear("Kettle hat",3,"head",31,1.8,4,"A broad brim guards the face."),
		"mil_morion":_gear("Morion",4,"head",37,1.7,5,"A high comb stiffens the steel shell."),
		"mil_shako":_gear("Shako",5,"head",22,.9,2,"A light felt cap with a leather peak."),
		"mil_combat_helmet":_gear("Combat helmet",6,"head",45,1.4,6,"A composite shell with a cushioned liner."),
		"mil_hide_armor":_gear("Hide coat",0,"body",14,2.4,2,"Stitched hides protect the torso."),
		"mil_bronze_cuirass":_gear("Bronze cuirass",1,"body",32,5.,4,"A fitted breastplate with reinforced shoulders."),
		"mil_mail_shirt":_gear("Mail shirt",2,"body",41,6.,6,"Interlocking iron rings over a woven lining."),
		"mil_mail_hauberk":_gear("Mail hauberk",3,"body",55,8.,8,"A long coat of riveted mail."),
		"mil_plate_cuirass":_gear("Plate cuirass",4,"body",62,7.,10,"Shaped breast and back plates."),
		"mil_team_coat":_gear("Field coat",5,"body",36,2.6,4,"A lighter coat for a long march.",{"speed":.04}),
		"mil_plate_carrier":_gear("Plate carrier",6,"body",82,7.,12,"A woven vest with hard armour inserts."),
		"hide_shield":_gear("Hide shield",0,"shield",12,1.9,1,"A light hoop faced with stretched hide.",{"block":.60}),
		"round_shield":_gear("Round shield",1,"shield",22,2.6,2,"Layers of wood bound with hide.",{"block":.66}),
		"boss_shield":_gear("Boss shield",2,"shield",30,3.1,3,"A raised iron boss guards the grip.",{"block":.72}),
		"heater_shield":_gear("Heater shield",3,"shield",42,3.6,4,"A tapered shield with a reinforced rim.",{"block":.78}),
		"hide_boots":_gear("Hide boots",0,"feet",12,.7,1,"Soft soles for a quicker step.",{"speed":.04}),
		"march_boots":_gear("Marching boots",2,"feet",26,1.2,2,"Thick soles and sturdy laces.",{"speed":.06}),
		"field_boots":_gear("Field boots",5,"feet",33,1.1,2,"Treaded soles for rugged ground.",{"speed":.09}),

		"fang_necklace":_gear("Fang necklace",0,"charm",12,.1,0,"Two fangs strung on a hide cord. +2 melee damage.",{"melee":2}),
		"oak_pin":_gear("Oak pin",0,"charm",0,0.,0,"A gift for serving the settlement. +12 maximum health.",{"hp":12}),
		"waystone":_gear("Waystone",0,"charm",0,0.,0,"A guide on long journeys. +8 maximum stamina and +8% speed.",{"stamina":8,"speed":.08}),
		"bronze_mark":_goods("Training token",0,"trophy",0,0.,"A token earned in the practice yard."),

		"ration":_goods("Trail ration",0,"supply",6,.24,"A packed meal restores stamina and a little health.",8,42),
		"bandage":_goods("Bandage",0,"supply",7,.08,"Clean cloth with crushed herbs.",32),
		"salve":_goods("Herbal salve",0,"supply",13,.16,"A strong dressing for serious wounds.",62),
		"arrow":_goods("Arrow",0,"ammo",2,.04,"Fletched ammunition for bows."),
		"bolt":_goods("Bolt",3,"ammo",3,.06,"A short shaft for the crossbow."),
		"shot":_goods("Shot",4,"ammo",3,.04,"One charge and projectile for a firearm."),
		"herb":_goods("Healing herbs",0,"material",2,.06,"Use in dressings or trail rations."),
		"game":_goods("Game meat",0,"material",3,.38,"Prepare with herbs for the road."),
		"hide":_goods("Cured hide",0,"material",5,.50,"Cut into bindings, straps and boot soles."),
		"cloth":_goods("Cloth strip",0,"material",2,.09,"A strip of woven fibre for dressings or bow grips."),
		"wood":_goods("Ash wood",0,"material",3,.5,"Straight grain for handles and shafts."),
		"flint":_goods("Flint",0,"material",2,.2,"Knapped into points and blades."),
		"fang":_goods("Beast fang",0,"material",4,.07,"Collect a pair for a hunter's necklace."),
		"bronze":_goods("Bronze bar",1,"material",8,.8,"Cast into an axe or spearhead."),
		"iron":_goods("Iron bar",2,"material",10,.8,"Work into a weapon head or ammunition."),
		"powder":_goods("Powder",4,"material",5,.1,"Combine with metal for firearm ammunition."),
	}
	for id:String in all:
		var d:Dictionary = all[id]
		d.id = id
		d.style = d.get("style","")
		d.keepsake = id in KEEPSAKES
		d.stack = 9999 if d.kind=="trophy" else (50 if d.slot=="" else 1)
		d.make_read_only()
	all.make_read_only()
	return all

static var catalog := _catalogue()

# Transparent inventory miniatures. Vector reliefs are rasterized on first
# use at four times the belt's display resolution and shared across saves.
const FINISHES := {
	"steel":["fff9e6","cbdde4","66859b","344458"],
	"bronze":["fff2bf","ffc06b","bb6335","783a22"],
	"gold":["fff3b1","ffcf60","c17d24","824013"],
	"stone":["f9f4dc","b1b8b2","737777","353841"],
	"timber":["ffda8b","cc8041","824226","492418"],
	"leather":["efaf61","ac572a","733921","401f1b"],
	"linen":["fff9de","f7e7b9","c1a175","765641"],
	"blue":["9dd2e9","387ca8","19507d","112c50"],
	"jade":["b0fff2","44cbc0","16817d","0c4449"],
	"moss":["ece97c","b1ce50","538447","174038"],
	"red":["ffba7d","db5339","983434","4c1724"],
	"slate":["bfd3da","547185","2d4254","1a222e"],
}
const INK := "#27191d"
const GLINT := "#fff1bd"
const SEAM := "#572e23"
const ALT := {
	"might":"warhammer", "agility":"march_boots", "vigor":"heart",
	"guard":"heater_shield", "survival":"herb", "marksman":"target",
}
static var _icons:Dictionary = {}

static func _colour(fill:String) -> String:
	return "url(#"+fill+")" if FINISHES.has(fill) else fill

static func _shape(fill:String, path:String, width:float=1.8) -> String:
	return '<path fill="%s" stroke="%s" stroke-width="%s" d="%s"/>' % [_colour(fill),INK,width,path]

static func _line(colour:String, path:String, width:float=1.5) -> String:
	return '<path fill="none" stroke="%s" stroke-width="%s" d="%s"/>' % [_colour(colour),width,path]

static func _disk(fill:String, x:int, y:int, radius:int, width:float=1.6) -> String:
	return '<circle fill="%s" stroke="%s" stroke-width="%s" cx="%d" cy="%d" r="%d"/>' % [_colour(fill),INK,width,x,y,radius]

static func _pose(body:String, transform:String) -> String:
	return '<g transform="'+transform+'">'+body+'</g>'

static func _finish_defs(art:String) -> String:
	var defs := "<defs>"
	for finish:String in FINISHES:
		if not art.contains("url(#"+finish+")"): continue
		var c:Array = FINISHES[finish]
		defs += '<linearGradient id="%s" x1="0%%" y1="0%%" x2="95%%" y2="23%%">' % finish
		for i:int in 6:
			defs += '<stop offset="%s" stop-color="#%s"/>' % [[0,.22,.38,.72,.86,1][i],c[[1,0,1,2,3,2][i]]]
		defs += '</linearGradient>'
	return defs+"</defs>"

static func icon(id:String) -> Texture2D:
	var key:String = ALT.get(id,id)
	if _icons.has(key): return _icons[key]
	var d:Dictionary = catalog.get(key,{})
	var art := ""
	match d.get("slot",""):
		"weapon": art=_weapon_art(d)
		"shield": art=_shield_art(key)
		"head": art=_helm_art(key)
		"body": art=_coat_art(key)
		"feet": art=_boot_art(key)
		_: art=_provisions_art(key)
	if art=="": return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 96 96">'
	svg += _finish_defs(art)+'<g stroke-linejoin="round" stroke-linecap="round">'+art+'</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_icons[key] = texture
	return texture

static func _weapon_art(d:Dictionary) -> String:
	var metal:String = ["stone","bronze","steel"][mini(2,d.age)]
	var art := ""
	match d.style:
		"sword":
			var blades := {
				"knife_flint":"M43 69L38 53L40 46L37 39L41 31L40 25L47 10L54 27L53 33L57 43L55 52L57 59L52 69Z",
				"sword_leaf":"M43 68Q46 56 39 40Q35 19 48 -3Q61 19 57 40Q50 56 53 68Z",
				"gladius":"M40 68L40 18L48 -4L56 18L56 68Z",
				"arming_sword":"M40 68L44 11L48 -5L52 11L56 68Z",
				"sabre":"M42 67Q56 28 41 -5Q66 26 52 67Z",
			}
			art = _shape(metal,blades[d.id])
			if d.id=="knife_flint":
				art += _line(GLINT,"M46 20L44 35L46 39L42 49L45 62")
				art += _line("#535358","M54 45L47 47L54 51 M51 37L46 32L52 33")
			elif d.id=="sabre":
				art += _line(GLINT,"M46 63Q57 28 48 11")
				art += _line("gold","M48 94Q75 81 59 65",5.)
			else:
				art += _line(GLINT,"M48 5V61",1.3)+_line("#47403c","M50 14V61",1.1)
			art += _shape("leather","M43 69H53L52 93H44Z")
			art += _line("#edaf66","M44 76L51 73 M44 82L51 79 M44 88L51 85")
			art += _disk("gold",48,94,6)
			art += _shape("gold" if d.age>0 else "timber","M29 70Q48 56 67 70L66 74Q48 69 30 74Z")
			if d.age>0: art += _disk("jade",48,68,4)
		"bow":
			var limb:String = {
				"bow_self":"M33 -2C87 27 87 69 33 98",
				"bow_composite":"M35 -2Q34 10 54 15Q79 27 69 48Q79 69 54 81Q34 86 35 98",
				"bow_long":"M32 -8Q92 48 32 104",
			}[d.id]
			art = _line(GLINT,"M32 -8V104" if d.id=="bow_long" else "M33 -2V98",1.8)
			art += _line(INK,limb,10.)+_line("timber",limb,7.)+_line("#f5ba66",limb,1.8)
			art += _line("leather","M71 38V58",10.)
			art += _line(GLINT,"M67 39H75 M67 57H75 M67 45L75 42 M67 51L75 48")
			art += _line("gold","M3 48H77",2.4)
			art += _shape(metal,"M74 42L90 48L74 54Z")
			art += _shape("red","M15 48L6 41H21L29 48L21 55H6Z")
		"crossbow":
			art = _shape("timber","M44 7H52L54 51L60 92L42 96L43 50Z")
			art += _line(INK,"M13 44Q48 7 83 44",11.)+_line("steel","M13 44Q48 7 83 44",8.)
			art += _line(GLINT,"M12 43L48 60L84 43 M46 12V66")
			art += _shape("steel","M48 -3L41 13H55Z")
			art += _shape("gold","M39 59H56V67H39Z")
			art += _line(SEAM,"M50 74L53 89",3.)
		"gun":
			art = _shape("timber" if d.id!="carbine" else "slate","M42 95L42 18H52L56 48L53 60L59 69L65 93Z")
			art += _shape("steel","M40 -3H49V61H40Z")
			art += _line(GLINT,"M42 0V55",1.2)
			art += _line(INK,"M54 49Q77 55 56 65 M55 53L60 59",4.)
			art += _line(metal,"M54 49Q77 55 56 65",2.)
			art += _line("gold" if d.id=="musket" else "slate","M39 23H53 M39 39H54 M41 92L64 90",5.)
			if d.id=="carbine":
				art += _shape("slate","M54 35L75 39L73 50L54 45Z M28 27H39V51H28Z")
				art += _line("#c2d5d5","M30 30V45 M58 39L71 42")
			else:
				art += _shape("gold" if d.id=="musket" else "steel","M34 60L33 47L30 44L35 41L41 48L45 60Z")
		_:
			art = _shape("timber","M43 5H53V59L54 95L43 99Z")
			art += _line(GLINT,"M46 9V93",1.)
			art += _shape("leather","M42 65H54V95L42 98Z")
			art += _line("#df9c50","M43 72L53 68 M43 79L53 75 M43 86L53 82 M43 93L53 89")
			if d.style=="spear":
				art += _shape(metal,"M48 -8L62 20L53 34H43L34 20Z")
				art += _line(GLINT,"M48 -2V30L36 20")
				art += _line(SEAM,"M51 12L57 20L51 26",1.)
				art += _shape("gold","M42 31H54V38H42Z")
			elif d.id=="club_wood":
				art += _shape("timber","M42 58Q42 47 28 25L32 16L29 10Q41 -3 56 1L66 14L64 33L54 58Z")
				art += _line(SEAM,"M37 17Q48 31 45 39 M52 7L55 27L49 51")
				art += _disk("leather",43,13,5)
			elif d.id=="mace_bronze":
				art += _shape("bronze","M41 3H55L65 14V27L55 39H41L31 27V14Z")
				art += _shape("gold","M46 2H50L55 13V27L50 40H46L41 27V13Z")
				art += _line(GLINT,"M38 10L35 17V25L39 30 M46 10V25")
				art += _shape("bronze","M39 37H57V45H39Z")
				art += _disk("jade",48,41,3)
			elif d.id=="warhammer":
				art += _shape("steel","M9 10L49 14L72 10V36L49 32L28 30L15 35L28 22Z")
				art += _shape("steel","M68 8H82V38H68Z")
				art += _shape("gold","M40 11H56V35H40Z")
				art += _disk("slate",48,23,4)
			else:
				var outline:String = {
					"axe_stone":"M14 8Q28 11 57 10L63 21L57 29Q39 27 14 42Q5 28 14 8Z",
					"axe_bronze":"M22 -1Q30 8 55 13L55 27Q25 32 20 47Q-2 23 22 -1Z",
					"axe_bearded":"M16 0Q35 13 57 9L57 27Q20 22 33 51Q2 33 16 0Z",
				}[d.id]
				art += _shape(metal,outline)
				art += _line(GLINT,"M16 7Q8 23 18 37",2.2)
				art += _shape("leather" if d.age==0 else "gold","M40 8L56 9L55 31L41 30Z")
				art += _line(GLINT,"M42 14L54 11 M42 20L54 17 M42 26L54 23")
	art = _pose(art,"rotate(43 48 48)")
	if d.id=="warhammer": return _pose(art,"translate(1 13) scale(.86)")
	if d.style=="axe": return _pose(art,"translate(8 14) scale(.87)")
	if d.style=="bow": return _pose(art,"translate(13 14) scale(.88)")
	return art

static func _shield_art(key:String) -> String:
	var art := ""
	match key:
		"hide_shield":
			art = _disk("timber",48,48,38)+_disk("leather",48,48,33)
			for i:int in 16:
				art += _pose(_line("#eed196","M45 12L49 18",2.5),"rotate(%s 48 48)" % (22.5*i))
			art += _shape("linen","M29 40L42 46L48 27L55 46L67 40L58 53L64 68L48 61L32 68L39 53Z")
			art += _disk("leather",48,50,8)
		"round_shield":
			art = _disk("bronze",48,48,40)+_disk("red",48,48,33)
			for i:int in 8:
				art += _pose(_shape("gold","M48 18L41 28L48 42L55 28Z",1.),"rotate(%d 48 48)" % (45*i))
			art += _disk("bronze",48,48,14)+_disk("red",48,48,7)
		"boss_shield":
			art = _disk("steel",48,48,40)+_disk("timber",48,48,35)
			art += _shape("blue","M13 48A35 35 0 0 1 48 13V48ZM48 48H83A35 35 0 0 1 48 83Z")
			art += _line(INK,"M28 22V74 M39 16V80 M57 16V80 M68 22V74",1.)
			art += _disk("gold",48,48,19)+_disk("steel",48,48,14)
			art += _line(GLINT,"M38 47Q39 40 45 38",2.4)
		"heater_shield":
			art = _shape("gold","M10 12Q48 6 86 12L82 48Q78 69 48 89Q18 69 14 48Z")
			art += _shape("blue","M17 18Q48 12 79 18L76 46Q72 64 48 80Q24 64 20 46Z")
			art += _shape("gold","M48 20L54 35L69 41L54 47L48 69L42 47L27 41L42 35Z")
			art += _disk("jade",48,41,6)
	if key in ["boss_shield","round_shield"]:
		for i:int in 12:
			art += _pose(_disk("gold",48,11,2,1.),"rotate(%d 48 48)" % (30*i))
	return art

static func _helm_art(key:String) -> String:
	var art := ""
	match key:
		"stone_fur_hood":
			art = _shape("leather","M12 69L20 42L17 29L23 34L22 23L32 26Q42 3 62 12Q83 19 80 50L87 77L75 73L76 83L45 74L19 84L20 72Z")
			art += _shape("linen","M33 76Q21 61 24 40L32 25L47 20L43 25L55 24Q72 47 53 73L47 67Z")
			art += _shape("#412a28","M37 67Q24 49 37 34Q50 25 57 47Q55 62 37 67Z")
			art += _line("#e1a462","M55 15L65 23 M66 25L73 44 M69 54L74 67 M59 67L62 60 M22 66L19 71")
		"mil_shako":
			art = _shape("blue","M14 14Q41 4 82 13L75 68Q60 76 24 68Z")
			art += _shape("gold","M15 13Q45 6 82 12L81 20Q49 15 16 22Z M22 58Q44 54 76 59L75 67Q50 62 24 68Z")
			art += _shape("slate","M23 67Q46 63 63 67L39 81Q24 85 6 76Z")
			art += _disk("gold",39,39,12)+_disk("red",39,39,6)
			art += _line("gold","M40 53Q70 63 80 29",3.)
		"mil_kettle_hat","mil_morion":
			art = _shape("slate","M16 62Q20 78 66 74L82 53Z")
			art += _shape("steel","M18 53Q15 19 46 14Q75 10 76 52L38 64Z")
			if key=="mil_morion":
				art += _shape("steel","M31 38L34 16L55 4L65 15L67 30Q54 15 31 38Z")
				art += _shape("bronze","M6 38Q32 61 88 34L80 57Q31 75 13 61Z")
			else:
				art += _shape("steel","M18 43Q47 47 76 40L91 61Q33 74 5 61Z")
				art += _line(GLINT,"M10 59Q37 66 66 60",2.)
			art += _line("timber","M19 48Q45 51 77 43",4.)
			for x:int in [24,36,49,62,73]:
				art += _disk("gold",x,50-floori((x-24)*.08),2,1.)
		"mil_combat_helmet":
			art = _shape("slate","M10 51Q16 10 50 12Q87 12 87 65L74 72L70 63L64 73L49 71L44 56L9 60Z")
			art += _shape("moss","M11 45Q20 7 62 13Q84 18 86 52L73 55L65 46L46 44L38 51L10 54Z")
			art += _shape("slate","M17 30L23 24L28 42L17 44Z M44 39L73 36L76 55L47 58Z")
			art += _line("#d7ddba","M22 47L42 45 M52 45L69 42 M52 51L66 48",2.)
			art += _line("timber","M60 68Q46 91 23 62",4.)
		_:
			var metal := "bronze" if key=="mil_bronze_helmet" else "steel"
			art = _shape("slate","M21 45H62L73 76L36 79L22 61Z")
			art += _shape(metal,"M16 47Q15 12 45 8Q79 7 82 52L88 75L68 78L60 57L48 83L35 80L43 54L30 50L24 70L17 68L22 51Z")
			art += _line(GLINT,"M25 35Q26 20 42 13 M42 75L51 58",2.)
			art += _shape("gold","M14 41Q43 43 82 37L82 45Q52 52 15 49Z")
			if metal=="steel": art += _shape("steel","M45 9L55 12L51 41L39 42Z")
			for x:int in [21,34,48,61,75]:
				art += _disk("gold",x,45-floori((x-20)*.048),2,1.)
	return art

static func _coat_art(key:String) -> String:
	var metal:String = {
		"mil_hide_armor":"leather","mil_bronze_cuirass":"bronze","mil_mail_shirt":"steel",
		"mil_mail_hauberk":"slate","mil_plate_cuirass":"steel","mil_team_coat":"blue","mil_plate_carrier":"moss",
	}[key]
	var mail := key in ["mil_mail_shirt","mil_mail_hauberk"]
	var art := _shape("slate","M23 15Q48 2 73 15L72 34H22Z")
	if mail or key=="mil_team_coat":
		art += _shape(metal,"M25 14L12 21L3 49L20 56L27 44L69 44L76 56L93 49L84 21L71 14Z")
		art += _line("gold","M5 46L19 51 M77 51L91 46",3.)
	art += _shape(metal,"M30 11L17 16L24 36L21 48L27 60L22 80Q48 88 74 80L69 60L75 48L72 36L79 16L66 11Q48 38 30 11Z")
	if mail:
		for j:int in 7:
			var rings := ""
			for i:int in 5: rings += "M%d %dq4 8 8 0" % [26+8*i+(j%2)*3,31+j*7]
			art += _line("#273340",rings,3.8)+_line("#c4d6dc",rings,1.3)
		if key=="mil_mail_hauberk":
			art += _shape("gold","M29 11Q49 39 67 11L70 16Q50 50 25 16Z")
	elif key=="mil_team_coat":
		art += _shape("red","M29 9L20 19L40 41L48 25Z M67 9L76 19L56 41L48 25Z")
		art += _line("gold","M48 26L49 80",2.)
		for y:int in [37,49,61]:
			art += _disk("gold",42,y,3)
			art += _disk("gold",54,y,3)
	elif key=="mil_plate_carrier":
		art += _shape("slate","M24 13H34V39H24Z M62 13H72V39H62Z M23 38H73V65H23Z")
		for x:int in [25,41,57]:
			art += _pose(_shape("moss","M0 42H14V64H0Z M1 42H13L14 49L7 53L0 49Z"),"translate(%d 0)" % x)
	else:
		art += _line("#382825","M27 43Q41 50 48 42Q55 50 69 43 M48 26V58",2.)
		art += _line(GLINT,"M31 35L29 37 M28 45Q41 52 48 45Q55 52 68 45 M44 31L44 39",1.3)
		if metal=="leather":
			art += _shape("linen","M16 18L18 11L30 8L47 24L37 39L35 32L23 36L26 27Z M80 18L77 11L66 8L49 24L59 39L61 32L73 36L70 27Z")
			art += _line("#f9d59b","M41 49L55 57 M41 57L55 49")
		else:
			art += _shape("gold","M24 18L30 12Q48 36 66 12L72 18Q48 46 24 18Z")
			art += _disk("red",48,29,5)
	art += _shape("leather","M25 59Q48 65 71 59L73 69Q48 74 23 69Z")
	art += _shape("gold","M38 60H56V73H38Z")+_shape("leather","M43 64H52V69H43Z",1.)
	art += _line(GLINT,"M25 79Q47 85 71 79")
	return art

static func _boot_art(key:String) -> String:
	var finish := "leather" if key=="hide_boots" else ("timber" if key=="march_boots" else "slate")
	var boot := _shape(finish,"M32 10L63 9Q56 28 59 60L45 66H12Q5 64 11 54L29 46L33 33Z")
	boot += _shape("slate","M9 61L57 57L60 65L45 70H11Z")
	boot += _shape("linen" if key=="hide_boots" else "leather","M28 7H65L64 19L30 21Z")
	boot += _line("#f4ca89","M15 55L29 50 M36 25L48 35 M36 35L48 25 M33 37L44 46 M31 46L44 37",1.9)
	return _pose(boot,"translate(1 5)")+_pose(boot,"translate(25 17)")

static func _provisions_art(key:String) -> String:
	var art := ""
	match key:
		"fang","fang_necklace":
			var tooth := _shape("linen","M27 8Q46 1 69 14Q77 53 24 83Q44 41 27 8Z")
			tooth += _line("#a67e48","M40 23Q47 42 39 61 M57 21L53 40",1.3)
			if key=="fang": return _pose(tooth,"rotate(15 48 48)")
			art = _line("timber","M11 8Q8 38 44 45Q87 39 85 8",5.)
			for x:int in [11,25,41,57]:
				art += _disk("gold",x+12,32 if x==11 or x==57 else 42,6)
			art += _pose(tooth,"translate(25 36) scale(.6)")
			art += _pose(tooth,"translate(72 36) scale(-.6 .6)")
			art += _disk("red",48,44,10)
		"oak_pin":
			art = _shape("gold","M46 7Q56 6 55 18Q71 9 72 22Q76 29 66 35Q85 31 84 46Q84 54 68 56Q86 68 62 73L48 71L43 91L37 89L41 71Q17 74 16 61Q12 53 29 52Q6 39 16 32Q22 26 34 32Q19 13 40 18Z")
			art += _line(SEAM,"M43 69L48 15 M47 40L30 21 M45 58L24 40 M46 46L67 24 M43 63L75 41",2.4)
			art += _disk("jade",48,57,9)+_line(GLINT,"M44 54L47 52")
			art = _pose(art,"rotate(22 48 48)")
		"waystone":
			art = _line("leather","M19 11L48 30L77 11",5.)+_disk("gold",48,28,12)
			art += _shape("gold","M48 20L80 50L68 78L48 90L21 75L15 41Z")
			art += _shape("jade","M48 28L73 50L63 74L49 82L27 70L22 45Z")
			art += _shape("#156761","M48 56L73 50L63 74L49 82L27 70Z",0.)
			art += _line(GLINT,"M36 58L48 41L60 58L48 53V70",3.)
		"bronze_mark","gold":
			if key=="bronze_mark":
				art = _shape("blue","M7 6H84L58 42H35Z")
				art += _shape("red","M22 6H69L52 39H42Z")
				art += _disk("bronze",48,54,34)+_disk("leather",48,54,27)
			else:
				for x:int in [0,18]:
					art += _disk("gold",35+x,42-floori(x*.5),27)+_disk("bronze",35+x,42-floori(x*.5),19)
				art += _disk("gold",48,55,34)+_disk("bronze",48,55,27)
			art += _shape("gold","M48 32L55 47L71 49L59 60L63 76L48 68L33 76L37 60L25 49L41 47Z")
		"ration":
			art = _shape("timber","M10 61Q4 24 50 16Q85 9 88 47Q96 78 49 81Q20 83 10 61Z")
			art += _shape("linen","M16 48Q40 52 50 19Q21 27 16 48Z M38 61Q78 48 70 21Q59 44 38 61Z")
			art += _line("#ffdc84","M20 65Q43 73 58 66 M76 48L78 43",2.)
			art += _line(SEAM,"M21 49Q41 52 47 28 M52 56Q72 49 71 30")
		"bandage":
			art = _shape("linen","M11 54Q40 76 81 59L89 75Q45 89 6 68Z")
			art += _shape("linen","M16 32L53 12Q75 11 83 38Q86 53 72 58L43 75Z")
			art += _disk("linen",30,52,25)+_disk("#edc88d",30,52,18)+_disk("leather",30,52,10)
			art += _line("#fbe6cb","M10 50Q11 31 29 32 M39 49Q33 41 27 46",2.)
			art += _shape("red","M50 17L61 13Q82 30 80 54L67 61Q72 40 50 17Z",1.3)
		"salve":
			art = _shape("jade","M31 19H65V31Q82 37 81 60Q78 90 48 88Q18 89 15 61Q14 37 31 31Z")
			art += _shape("timber","M26 9H70L66 25H30Z")
			art += _shape("gold","M24 19H72V29H24Z")
			art += _shape("linen","M18 45Q46 49 78 45V70Q49 75 18 70Z")
			art += _shape("moss","M37 67Q30 49 60 51Q57 69 37 67Z",1.)
			art += _line(SEAM,"M37 67L51 56")
		"arrow","bolt":
			art = _line("timber","M33 18V87 M63 18V87",6.)
			art += _shape("steel","M33 4L24 26L33 21L42 26Z M63 4L54 26L63 21L72 26Z")
			art += _shape("red" if key=="arrow" else "blue","M33 60L24 68V89L33 83L42 89V68Z M63 60L54 68V89L63 83L72 89V68Z")
			art += _line(GLINT,"M33 63V86 M63 63V86 M32 26V56 M62 26V56")
			if key=="bolt": art = _pose(art,"translate(-9 16) scale(1.2 .68)")
			art = _pose(art,"translate(3 1) scale(.94) rotate(38 48 48)")
		"shot":
			art = _disk("steel",54,31,22)+_disk("steel",67,62,20)+_disk("slate",31,59,25)
			art += _line(GLINT,"M17 56Q18 44 31 42 M42 26Q44 17 51 18 M62 57Q64 51 69 50",2.8)
		"herb":
			var leaf := _shape("moss","M47 58Q16 34 49 5Q76 39 47 58Z")
			leaf += _line("#2e532e","M48 67V18 M47 43L36 33 M48 40L57 29",1.6)
			art = _pose(leaf,"rotate(-52 48 58)")+_pose(leaf,"rotate(55 48 58)")+leaf
			art += _line("moss","M48 58L35 82 M49 58L51 85 M53 58L61 79",6.)
			art += _shape("gold","M32 56H63L59 68L34 73Z")
			art += _line(SEAM,"M34 67L59 58 M36 60L57 65")
		"game":
			art = _shape("linen","M65 27V12Q68 3 81 12L84 19Q97 29 86 37L74 35L58 47L51 36Z")
			art += _shape("red","M9 65Q3 28 45 23Q61 20 73 35Q87 64 52 80Q17 93 9 65Z")
			art += _disk("linen",34,56,25)+_disk("red",34,56,20)+_disk("linen",32,54,6)
			art += _line("#ffb684","M23 45Q30 38 41 42 M44 59L42 65 M55 28L61 32",2.)
		"hide":
			art = _shape("timber","M11 17L26 10L32 17L46 13L62 21L76 9L86 24Q59 47 85 77L73 88L58 74L45 81L32 74L18 85L9 73Q34 51 11 17Z")
			art += _shape("leather","M27 25L47 20L68 29Q54 45 68 65L46 72L26 62Q43 46 27 25Z",.7)
			art += _line("#ffe6a9","M19 20L26 30 M24 70L19 76 M68 23L76 16 M47 30L46 47",1.6)
		"cloth":
			art = _shape("linen","M9 27L57 10L87 29V72L42 86L9 64Z")
			art += _shape("linen","M9 27L57 10L87 29L42 46Z")
			art += _line(SEAM,"M43 45V83 M10 39L42 59L86 43 M10 53L42 73L87 56")
			art += _shape("red","M24 21L36 17L72 35V76L60 81V39Z",1.)
			art += _line(GLINT,"M28 20L62 38V78",1.4)
		"wood":
			for x:int in [0,30,15]:
				var log := _shape("timber","M19 44L54 24Q65 19 75 37L70 52L32 72Z")
				log += _line(SEAM,"M33 46L60 30 M42 56L68 39 M40 63L62 52")
				log += _disk("linen",24,58,16)+_disk("timber",24,58,9)+_disk("bronze",24,58,4,1.)
				art += _pose(log,"translate(%d %d) scale(.82)" % [x,-7 if x==15 else 21])
		"flint":
			art = _shape("slate","M14 66L19 40L39 26L54 9L74 16L84 46L65 67L50 83L22 81Z")
			art += _shape("steel","M19 40L39 26L54 9L74 16L59 37L36 50L14 66Z M84 46L65 67L50 83L53 60Z",1.)
			art += _shape("stone","M22 81L36 50L59 37L53 60Z",1.)
			art += _line(GLINT,"M26 39L41 29 M42 46L58 37 M57 10L71 16",1.7)
		"bronze","iron":
			var metal := "bronze" if key=="bronze" else "steel"
			art = _shape(metal,"M10 42L55 15L80 25L88 49L43 80L6 67Z")
			art += _shape(metal,"M10 42L55 15L80 25L37 53Z")
			art += _line(INK,"M37 53L43 79")
			art += _line(GLINT,"M15 42L37 50L76 25 M39 56L42 70",1.6)
		"powder":
			art = _shape("timber","M29 15Q48 6 67 15L58 30Q96 52 76 79Q49 88 20 79Q1 50 38 29Z")
			art += _shape("gold","M29 23H68L62 35H33Z")
			art += _line(SEAM,"M20 67Q25 47 34 44 M62 44Q73 52 75 64")
			for x:int in [0,13,26,39]:
				art += _disk("slate",23+x,64-floori(x*.21),9)
				art += _disk("slate",33+x,74-floori(x*.15),10)
		"fist":
			art = _shape("bronze","M30 89L23 67L14 50L17 23L35 18L60 19L80 36L77 63L62 86Z")
			for i:int in 4:
				var finger := _shape("bronze","M0 16Q6 6 15 14L18 42L4 48L0 34Z")
				finger += _line("#ffddb0","M4 20L6 31 M4 17L11 14")
				art += _pose(finger,"translate(%d %d)" % [13+i*16,[4,0,4,12][i]])
			art += _shape("bronze","M20 62Q10 51 22 42L46 32Q61 32 59 44L40 55L45 67Z")
			art += _shape("leather","M25 69Q46 76 73 66L67 85L31 89Z")
			art += _line("gold","M28 73L68 81 M37 84L61 72",2.)
		"heart":
			art = _shape("red","M48 85Q6 52 9 31Q14 -1 48 22Q78 -1 87 30Q90 50 48 85Z")
			art += _line(GLINT,"M20 32Q23 19 35 24",3.)
			art += _shape("gold","M48 25L55 44L72 48L55 53L48 72L41 53L24 48L41 44Z")
		"target":
			art = _disk("timber",43,54,37)+_disk("linen",43,54,30)+_disk("red",43,54,22)+_disk("gold",43,54,11)
			art += _line(INK,"M43 54L85 11",6.)+_line("#f4ca7d","M43 54L85 11",3.)
			art += _shape("blue","M61 35V19L79 4L80 16H92L79 34Z")
			art += _line(GLINT,"M60 36L83 12")
	return art
