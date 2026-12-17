extends RefCounted
## Appearance only. The caller passes the returned carrier and fitted pattern
## to HumanFactory, never to recruitment, production, combat or research.
const Rules=preload("res://scripts/wardrobe_issue.gd")
const CARRIERS:=["stone_guard","bronze_spearman","infantry","man_at_arms","pikeman","line_infantry","modern_infantry"]
const LABELS:={"sun":"Sun bearer","raven":"Raven oath","grove":"Forest warden","myth":"Tide spirit (mythic)"}
const COMMON:=["sun","raven","grove"]
const EMBLEM:={"sun":"sun","raven":"wing","grove":"knot","myth":"wing"}
const BODIES:=["mil_hide_armor","mil_bronze_cuirass","mil_mail_shirt","mil_plate_cuirass","mil_plate_cuirass","mil_team_coat","mil_plate_carrier"]
const HEADS:=["stone_fur_hood","mil_bronze_helmet","mil_iron_riveted_helm","mil_great_helm","mil_morion","mil_shako","mil_combat_helmet"]

static func kind_for_age(age: int) -> String:
	return CARRIERS[clampi(age,0,CARRIERS.size()-1)]

static func options(age: int) -> Array:
	return COMMON+["myth"] if age in [1,2,3,4] else COMMON.duplicate()

## The chosen identity follows this hero across eras; no campaign RNG.
## A non-empty authored outfit replaces (not merges with) the automatic kit.
static func look(age: int,seed_value: int=0,style: String="",authored: Dictionary={},kind_override: String="") -> Dictionary:
	var era:=clampi(age,0,CARRIERS.size()-1)
	var kind:=kind_override if Rules.UNITS.data.units.has(kind_override) else kind_for_age(era)
	if style not in options(era):style=COMMON[posmod(seed_value,COMMON.size())]
	var result:={"kind":kind,"style":style,"issue":"standard","grade":"standard"}
	if not authored.is_empty():
		result.kit=Rules.clean(kind,authored)
		return result
	# Do not swap the equipped base item when changing a cosmetic profile.
	var kit:={"head":HEADS[era],"body":BODIES[era],"armour_mark":EMBLEM[style]}
	if kind in Rules.SHIELD_UNITS:kit.shield_mark=EMBLEM[style]
	# The personal colours carry through to an eligible near-view prop;
	# authored choices and the cheap shared distant silhouette remain intact.
	if kind in Rules.SWORD_UNITS:kit.sword=EMBLEM[style]
	if era==0:
		kit.legs="wraps" if style=="grove" else "hide"
	elif era<=4:
		kit.legs="wraps" if style=="grove" else "greaves"
		var shape:=helmet(era,style)
		kit.helmet_front=shape.front
		shape.erase("front")
		kit.forge_helmet=shape
	else:
		# Later patterns use the fitted coat, carrier, patch and binding,
		# not an ancient crest transplanted onto modern kit.
		kit.edging="indigo" if style=="raven" else "undyed" if style=="grove" else "ochre"
	if era<=4:kit.armour_forge=regalia(era,style)
	result.kit=Rules.clean(kind,kit)
	return result

static func helmet(era: int,style: String) -> Dictionary:
	var cap: Dictionary={}
	match style:
		"sun":
			cap={"brow":"sunburst","nape":"lames","trim_tone":"brass","polish":74,"wear":12,
				"ornament":"brush","size":43,"crest_dye":"brick","opening":62}
			match era:
				1:cap.merge({"crown":"attic","front":"aegis","brow":"meander"},true)
				2:cap.merge({"crown":"fluted","front":"arched","ornament":"tail","nose_drop":59},true)
				3:cap.merge({"crown":"sugarloaf","front":"bellows","ornament":"plume","grille":"diamond"},true)
				4:cap.merge({"crown":"comb","front":"cheeks","ornament":"plume"},true)
		"raven":
			cap={"brow":"raven","ornament":"ridge","size":22,"trim_tone":"brass","polish":59,
				"metal_tone":"dark","nape":"mail","opening":60,"rounding":84,"nose_drop":58}
			match era:
				1:cap.merge({"crown":"dome","front":"corinthian","nape":"scales"},true)
				2,3:cap.merge({"crown":"segmented","front":"spectacles"},true)
				4:cap.merge({"crown":"lobster","front":"cheeks","nape":"lames"},true)
		"grove":
			cap={"brow":"laurel","nape":"scales","trim_tone":"aged","polish":39,"wear":32,
				"ornament":"plume","size":34,"crest_dye":"natural","metal_tone":"warm"}
			match era:
				1:cap.merge({"crown":"phrygian","front":"cheeks"},true)
				2,3:cap.merge({"crown":"cone","front":"nasal","nose_drop":61},true)
				4:cap.merge({"crown":"brim","front":"open"},true)
		"myth":
			cap={"brow":"sunburst","trim_tone":"brass","nape":"lames","metal_tone":"cool",
				"sides":"fins","side_size":33,"side_angle":61,"side_shift":46,"polish":72,
				"ornament":"plume","size":39,"crest_dye":"ochre"}
			match era:
				1:cap.merge({"crown":"attic","front":"aegis"},true)
				2:cap.merge({"crown":"fluted","front":"arched"},true)
				3:cap.merge({"crown":"sugarloaf","front":"arched"},true)
				4:cap.merge({"crown":"dome","front":"cheeks"},true)
	return cap

static func regalia(era: int,style: String) -> Dictionary:
	var shape: Dictionary={}
	match style:
		"sun":
			shape={"chest_style":"chevron","left_shape":"crested","left_count":3,
				"left_width":62,"left_height":61,"hem_shape":"pennon","hem_count":3,
				"collar_style":"gorget","buckle_style":"round","border_style":"frets",
				"drape_style":"banner","drape_length":54,"badge_size":55,"polish":72}
		"raven":
			shape={"chest_style":"banded","left_shape":"leaf","left_width":48,"left_height":59,
				"left_count":2,"hem_shape":"pointed","hem_count":2,"hem_length":55,
				"collar_style":"gorget","buckle_style":"lozenge","border_style":"braid",
				"drape_style":"fork","drape_length":63,"cloth_tint":"charcoal","polish":53}
		"grove":
			shape={"chest_style":"crosswrap","left_shape":"mantle","left_count":1,
				"left_width":46,"left_height":51,"hem_shape":"rider","hem_count":2,"hem_length":60,
				"collar_style":"shawl","buckle_style":"lozenge","border_style":"vine",
				"drape_style":"kite","drape_length":43,"cloth_tint":"forest","polish":38}
		"myth":
			shape={"mythic":true,"chest_style":"lamellar","left_shape":"gryphon","left_count":2,
				"left_width":59,"left_height":63,"hem_shape":"tabs","hem_count":3,
				"collar_style":"fan","buckle_style":"rose","border_style":"runes",
				"drape_style":"twin","drape_length":48,"polish":76}
	if era==0:
		# Distinguish the three early travellers by wrap, stitched cloth
		# and hide silhouette rather than later metal, mail or helms.
		shape.merge({"chest_style":"quilted" if style=="raven" else "crosswrap",
			"left_shape":"leaf" if style=="sun" else "mantle",
			"left_count":1,"hem_count":2,"collar_style":"shawl","polish":21},true)
	return shape
