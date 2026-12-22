extends SceneTree
## Generated and manual artwork is carried as ordinary sanitized kit fields.
## No models, HUD or campaign load required.
const Rules=preload("res://scripts/wardrobe_issue.gd")
var failures:=0
var count:=0

func check(ok: bool,caption: String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",caption)

func check_pieces() -> void:
	var fields:={"head":["head","crest","helmet_front"],"body":["body","armour_mark"],"shield":["shield","shield_mark","shield_link"],"sword":["sword"],"legs":["legs"]}
	var legs: Dictionary={}
	for kind: String in Rules.UNITS.data.units:
		var source:=Rules.generate(kind,12)
		if source.has("shield"):source.shield_mark="sun"
		var original:=source.duplicate()
		var age:=Rules.era_of(kind)
		var options:=Rules.style_options(kind,"legs",source)
		check(("greaves" in options)==(age in [1,2,3,4]) and ("padded" in options)==(age>=5),"Period leg styles: "+kind)
		for i in 12:
			var full:=Rules.generate(kind,i)
			check(full.legs in options,"Legal leg style: "+kind)
			legs[full.legs]=true
		for piece: String in fields:
			for keep in [true,false]:
				var draft:=Rules.generate_piece(kind,piece,25,source,keep)
				var caption:=kind+"/"+piece
				check(draft==Rules.generate_piece(kind,piece,25,source,keep) and source==original,"Stable independent roll: "+caption)
				check(draft==Rules.clean(kind,JSON.parse_string(JSON.stringify(draft))),"Piece round trip: "+caption)
				var allowed:=piece not in ["sword","shield"] or original.has(piece)
				check((draft!=original)==allowed,"Only eligible pieces change: "+caption)
				if keep or piece not in ["head","body"]:
					check(Rules.pattern_cost(kind,draft)==Rules.pattern_cost(kind,source),"No extra supplies: "+caption)
					check(Rules.fitting_time(kind,"field",draft)==Rules.fitting_time(kind,"field",source),"No extra labour: "+caption)
				var rest:=source.duplicate()
				for key: String in fields[piece]:
					if keep and key in ["head","body"]:continue
					draft.erase(key)
					rest.erase(key)
				check(draft==rest,"All other selections stay put: "+caption)
	check(legs.size()==4,"Whole kits can generate every leg guard style")
	check(Rules.clean("infantry",{"legs":"padded","shield_link":"true"}).is_empty(),"Reject invalid era and link type")
	check(Rules.clean("scout",{"shield_link":true}).is_empty(),"Reject unsupported shield link")
	check(Rules.generate_piece("javelinman","head",123,{},true).is_empty(),"Cannot decorate a bare head")
	check(Rules.generate_piece("javelinman","head",123,{}).has("crest"),"Head roll can add headwear")
	check(Rules.generate_piece("infantry","body",3,{}).shield_mark=="plain","Keep unpainted shield")
	var saved:={"armour_mark":"wing"}
	check(Rules.generate_piece("infantry","body",3,saved).shield_mark=="wing","Keep old implicit shield motif")
	saved.shield_link=true
	var changed:=Rules.generate_piece("infantry","body",3,saved)
	check(changed.get("shield_link",false) and not changed.has("shield_mark") and changed.armour_mark!="wing","Explicitly linked shield follows armour")
	var reroll:=Rules.generate_piece("infantry","shield",3,saved)
	check(not reroll.has("shield_link") and reroll.shield_mark!="wing" and reroll.armour_mark=="wing","Shield roll overrides link")
	check(Rules.clean("infantry",{"shield_link":true,"shield_mark":"plain"})=={"shield_mark":"plain"},"Explicit paint wins over link")
	var leather:={"body":"mil_leather_cuirass","surface":"smoked"}
	check(Rules.generate_piece("infantry","body",33,leather).get("surface","")=="smoked","Body roll respects an existing finish")

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	var all_shapes: Dictionary={}
	var all_symbols: Dictionary={}
	seed(4242)
	var baseline:=randi()
	seed(4242)
	for kind: String in Rules.UNITS.data.units:
		var age:=Rules.era_of(kind)
		for index in 12:
			var draft:=Rules.generate(kind,index)
			check(draft==Rules.generate(kind,index),"Stable seed: "+kind)
			check(draft.head in Rules.CAPS[age] and draft.body in Rules.ARMOUR[age],"Period cuts: "+kind)
			check(draft.get("surface","")=="" or draft.surface in Rules.surface_options(kind,draft),"Supported material: "+kind)
			check(draft.crest in Rules.CRESTS and draft.armour_mark in Rules.MOTIFS,"Complete decoration: "+kind)
			check(draft.has("sword")==(kind in Rules.SWORD_UNITS) and draft.has("shield")==(kind in Rules.SHIELD_UNITS),"Actual unit gear: "+kind)
			check(draft.get("sword",draft.armour_mark)==draft.armour_mark and not draft.has("shield_mark"),"Emblems match: "+kind)
			all_symbols[draft.armour_mark]=true
			if draft.has("shield"):all_shapes[draft.shield]=true
			var copy: Dictionary=JSON.parse_string(JSON.stringify(draft))
			check(Rules.clean(kind,copy)==draft,"Round trip: "+kind)
			var art:=Rules.generate(kind,index,draft,true)
			check(copy==draft and art.armour_mark!=draft.armour_mark,"New artwork leaves original unchanged: "+kind)
			check(Rules.pattern_cost(kind,art)==Rules.pattern_cost(kind,draft),"Same material cost: "+kind)
			check(Rules.fitting_time(kind,"dress",art)==Rules.fitting_time(kind,"dress",draft),"Same fitting time: "+kind)
	check_pieces()
	check(randi()==baseline,"Generation does not consume the simulation RNG")
	check(all_shapes.size()==4 and all_symbols.size()==3,"All shapes and motifs are reachable")
	check(Rules.generate("unknown",0).is_empty(),"No designs for an unknown unit")
	check(Rules.clean("scout",{"shield":"oval","shield_mark":"sun","sword":"sun"}).is_empty(),"No new hand gear for scouts")
	check(Rules.clean("bronze_axeman",{"shield":"kite"}).is_empty(),"No Iron Age shield in Bronze")
	check(Rules.clean("infantry",{"shield":"heater"}).is_empty(),"No medieval shield in Iron")
	check(Rules.clean("man_at_arms",{"shield":"heater","shield_mark":"wing"})=={"shield":"heater","shield_mark":"wing"},"Independent shield emblem persists")
	check(Rules.clean("javelinman",{"crest":"sun"}).is_empty(),"No floating crest over a bare head")
	check(Rules.clean("javelinman",{"head":"mil_negau_bronze","crest":"sun"}).has("crest"),"Headwear enables its crest")
	var forged:={"crest":"unknown","armour_mark":-7,"shield_mark":{},"shield":null,"sword":"not_a_style"}
	check(Rules.clean("infantry",forged).is_empty(),"Untrusted style values are stripped")
	var legacy:={"head":"mil_spangenhelm","body":"mil_mail_shirt","surface":"darkened","edging":"indigo"}
	check(Rules.clean("infantry",legacy)=={"head":"mil_negau_bronze","body":"mil_mail_shirt","surface":"darkened","edging":"indigo"},"Legacy saves keep historical migration and have no implicit cosmetics")
	var plain:=Rules.generate("infantry",3,{},true)
	check(Rules.pattern_cost("infantry",plain).is_empty() and Rules.fitting_time("infantry","standard",plain)==0.,"Decorating a default kit stays free")
	var spear: Array=Rules.PATTERNS.data.army.spearman
	check("stone_fur_mantle" in Rules.select_cuts(spear,{"armour_mark":"sun"}),"Standard spearman retains the fur mantle")
	check("stone_fur_cape" not in Rules.select_cuts(spear,{"body":"mil_hide_armor"}),"Explicit hide armour is not covered by the cape")
	var cavalry: Array=Rules.PATTERNS.data.army.cavalry
	check("iron_cloak_brooch" in Rules.select_cuts(cavalry,{}),"Standard cavalry retains its cloak")
	for body: String in Rules.ARMOUR[2]:
		var pieces:=Rules.select_cuts(cavalry,{"body":body})
		check(body in pieces and "iron_cloak_brooch" not in pieces,"Chosen cavalry armour is visible: "+body)
	for kind: String in Rules.UNITS.data.units:
		if "mil_gambeson" not in Rules.ARMOUR[Rules.era_of(kind)]:continue
		var standard: Array=Rules.PATTERNS.data.army[kind]
		var padded:=Rules.select_cuts(standard,{"body":"mil_gambeson"})
		var covered:=padded.any(func(id):return Rules.PATTERNS.data.items[id].slot in Rules.BODY_SLOTS or id in ["mil_team_surcoat","mil_plate_arms"])
		check(not covered and padded.count("mil_gambeson")==1,"Padded coat visible on "+kind)
		check(Rules.select_cuts(standard,{"armour_mark":"sun"})==standard,"Emblem alone keeps original layers on "+kind)
	print("EQUIPMENT_DESIGNS checks=",count," failures=",failures)
	quit(0 if failures==0 else 1)
