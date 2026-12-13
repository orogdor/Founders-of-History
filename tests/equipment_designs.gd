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

func _initialize() -> void:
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
	check("stone_fur_cape" in Rules.select_cuts(spear,{"armour_mark":"sun"}),"Standard spearman retains the cape")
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
