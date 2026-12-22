extends RefCounted
## The standard kit is already included in the unit price. Special finishes
## draw additional supplies once, through the campaign's normal paid order.
const NAMES:={"standard":"Standard issue","field":"Field issue","dress":"Dress issue"}
const FIELD:=[{"raw_hide":1.0},{"wool_cloth":1.0},{"wool_cloth":1.0},{"tanned_hide":1.5},{"cloth":1.5},{"wool_cloth":1.5},{"rubber":1.0}]
const DRESS:=[{"cloth_pigment":.5},{"bronze":.5},{"iron":.5},{"dyes":.5},{"silkcloth":.5},{"dyes":.75},{"cloth":1.0}]
const FIELD_HEAD:=["stone_fur_hood","bronze_felt_cap","iron_wool_cap","mil_kettle_hat","mil_felt_hat","mil_kepi","mil_combat_helmet"]

static func surcharge(age: int,issue: String) -> Dictionary:
	if issue=="field":return FIELD[clampi(age,0,6)]
	if issue=="dress":return DRESS[clampi(age,0,6)]
	return {}

static func pigment(team: Color) -> Color:
	# Keep the banner hue legible in a dyed textile at city and battle distance.
	return Color.from_hsv(team.h,clampf(team.s*.79,0.,.86),clampf(team.v*.74+.04,.3,.80))

static func label(issue: String) -> String:
	return TranslationServer.translate(NAMES.get(issue,NAMES.standard))

const UNITS=preload("res://data/human_outfits.json")
const Attire=preload("res://scripts/attire.gd")
const PATTERNS=preload("res://data/wardrobe_patterns.json")
const HelmetFront=preload("res://scripts/helmet_front.gd")
const ArmourForge=preload("res://scripts/armour_forge.gd")
const Sewing=preload("res://scripts/garment_construction.gd")
const CAPS:=[
	["stone_fur_hood"],["bronze_felt_cap","mil_bronze_helmet"],["iron_wool_cap","mil_negau_bronze","mil_iron_riveted_helm"],
	["mil_mail_coif","mil_spangenhelm","mil_kettle_hat","mil_great_helm"],["mil_felt_hat","mil_morion"],
	["mil_kepi","mil_shako"],["mod_cap","mil_combat_helmet"]]
const ARMOUR:=[
	["mil_hide_armor"],["mil_leather_cuirass","mil_bronze_cuirass"],["mil_leather_cuirass","mil_mail_shirt"],
	["mil_gambeson","mil_mail_hauberk","mil_plate_cuirass"],["mil_gambeson","mil_plate_cuirass"],
	["mil_team_coat"],["mil_plate_carrier"]]
const BODY_SLOTS:=["armor","cuirass"]
const EDGING:={"": "Unit colours","undyed":"Undyed binding","ochre":"Ochre trim","indigo":"Indigo trim"}
const EDGE_COLOUR:={"undyed":"#c7b59b","ochre":"#ac8055","indigo":"#445b78"}

const FINISHES:={
	"smoked":{"name":"Smoked hide","materials":["leather"],"first":0,"code":1,"work":2.,"stock":"wood","amount":.15},
	"burnished":{"name":"Burnished metal","materials":["bronze","iron","steel"],"first":1,"code":2,"work":2.5},
	"darkened":{"name":"Darkened iron or steel","materials":["iron","steel"],"first":2,"code":3,"work":3.,"stock":"wood","amount":.20},
	"waxed":{"name":"Waxed fabric","materials":["twill","cotton","wool","linen","nylon"],"first":5,"code":4,"work":2.,"stock":"oil","amount":.10},
	"matte":{"name":"Matte surface","materials":["composite","nylon"],"first":6,"code":5,"work":1.5},
}
const FINISH_SLOTS:=["head","armor","cuirass","outer","torso"]
## Only offer a finish if one of the selected pieces can actually show it.
static func surface_options(kind: String,custom: Dictionary) -> Array:
	var available: Array=[]
	var safe: Dictionary={}
	var age:=era_of(kind)
	for field: String in ["head","body"]:
		if custom.get(field,"") in (CAPS[age] if field=="head" else ARMOUR[age]):safe[field]=custom[field]
	var materials: Array=[]
	for id: String in select_cuts(PATTERNS.data.army.get(kind,[]),safe):
		var item: Dictionary=PATTERNS.data.items[id]
		if item.slot in FINISH_SLOTS and item.f.mat not in materials:materials.append(item.f.mat)
	for key: String in FINISHES:
		var recipe: Dictionary=FINISHES[key]
		if age>=int(recipe.first) and materials.any(func(mat):return mat in recipe.materials):available.append(key)
	return available


static func era_of(kind: String) -> int:
	return int(UNITS.data.units.get(kind,{}).get("era",0))

## Only allow a front that matches an actually fitted metal cut and era.
static func helmet_pattern(kind: String,spec: Dictionary) -> String:
	var age:=era_of(kind)
	var override:=str(spec.get("head",""))
	if override in CAPS[age]:return override
	for id: String in PATTERNS.data.army.get(kind,[]):
		if PATTERNS.data.items[id].slot=="head":return id
	return ""

## Resolve the visible body base without giving the player any locked cut.
static func body_pattern(kind: String,spec: Dictionary) -> String:
	var override:=str(spec.get("body",""))
	if override in ARMOUR[era_of(kind)]:return override
	var base: Array=PATTERNS.data.army.get(kind,[])
	for slot: String in ["cuirass","armor","torso","outer"]:
		for item: String in base:
			if PATTERNS.data.items[item].slot==slot and ArmourForge.supports(item):return item
	return ""

static func helmet_front_options(kind: String,spec: Dictionary) -> Array:
	if not UNITS.data.units.has(kind) or era_of(kind) not in [1,2,3,4]:return []
	return HelmetFront.options(helmet_pattern(kind,spec))

## Visual choices describe artwork, not a change of weapon or combat stats.
## Only units with the corresponding hand props may keep those markings.
const SHIELD_UNITS:=["bronze_axeman","bronze_spearman","infantry","javelinman","man_at_arms"]
const SWORD_UNITS:=["bronze_axeman","bronze_archer","infantry","iron_archer","cavalry","crossbowman","heavy_cavalry","man_at_arms","cuirassier","dragoon"]
const MOTIFS:=["sun","wing","knot"]
const CRESTS:=["sun","wing","ridge"]
## Period cut for a hero's fine travelling cloak.
const CLOAKS:=["stone_fur_cape","iron_cloak_brooch","iron_cloak_brooch","med_wool_mantle","ren_coat","ind_greatcoat","ind_greatcoat"]
const STYLE_FIELDS:=["crest","armour_mark","shield","shield_mark","sword","legs"]

static func style_options(kind: String,field: String,draft: Dictionary) -> Array:
	if not UNITS.data.units.has(kind):return []
	var age:=era_of(kind)
	match field:
		"crest":
			if draft.get("head","") in CAPS[age]:return CRESTS
			for item: String in PATTERNS.data.army.get(kind,[]):
				if PATTERNS.data.items[item].slot=="head":return CRESTS
		"armour_mark":return MOTIFS
		"shield":
			if kind not in SHIELD_UNITS:return []
			if age>=3:return ["round","oval","kite","heater"]
			return ["round","oval","kite"] if age>=2 else ["round","oval"]
		"shield_mark":
			if kind in SHIELD_UNITS:return ["plain"]+MOTIFS
		"sword":
			if kind in SWORD_UNITS:return MOTIFS
		"legs":
			if age==0:return ["wraps","hide"]
			return ["wraps","hide","greaves" if age<=4 else "padded"]
	return []

## Never draw from the campaign RNG and avoid repeating the same motif.
static func variation(options: Array,current: String,rng: RandomNumberGenerator) -> String:
	var pool:=options.duplicate()
	if pool.size()>1:pool.erase(current)
	return pool[rng.randi_range(0,pool.size()-1)]

## Older sets store the shared motif only on the chest. Freeze its current
## appearance on the shield before changing the chest, unless the player
## deliberately selected the chain icon. "plain" is a real unpainted override.
static func preserve_shield(kind: String,draft: Dictionary) -> void:
	if kind in SHIELD_UNITS and not draft.has("shield_mark") and not draft.get("shield_link",false):
		draft.shield_mark=draft.get("armour_mark","plain")

## Replace one piece. A cut change must not remove a shared surface finish
## (which would alter the appearance and quote of another piece).
static func generate_piece(kind: String,piece: String,seed_value: int,previous: Dictionary,ornaments_only:=false) -> Dictionary:
	var draft:=clean(kind,previous)
	if not UNITS.data.units.has(kind):return draft
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var age:=era_of(kind)
	if not ornaments_only and piece in ["head","body"]:
		var compatible: Array=[]
		for cut: String in (CAPS[age] if piece=="head" else ARMOUR[age]):
			var trial:=draft.duplicate()
			trial[piece]=cut
			if not draft.has("surface") or draft.surface in surface_options(kind,trial):compatible.append(cut)
		if not compatible.is_empty():draft[piece]=variation(compatible,draft.get(piece,""),rng)
	match piece:
		"head":
			if not style_options(kind,"crest",draft).is_empty():
				draft.crest=variation(CRESTS,draft.get("crest",""),rng)
			var fronts:=helmet_front_options(kind,draft)
			if not ornaments_only and not fronts.is_empty():draft.helmet_front=variation(fronts,draft.get("helmet_front",""),rng)
		"body":
			preserve_shield(kind,draft)
			draft.armour_mark=variation(MOTIFS,draft.get("armour_mark",""),rng)
		"shield":
			if kind in SHIELD_UNITS:
				var current: String=draft.get("shield_mark",draft.get("armour_mark","plain"))
				draft.shield=variation(style_options(kind,"shield",draft),draft.get("shield",""),rng)
				draft.shield_mark=variation(MOTIFS,current,rng)
				draft.erase("shield_link")
		"sword","legs":
			var options:=style_options(kind,piece,draft)
			if not options.is_empty():draft[piece]=variation(options,draft.get(piece,""),rng)
	return clean(kind,draft)

## Roll a complete, editable design, never a recipe that has to be regenerated
## after loading. A private RNG keeps the simulation's next random event intact.
## In ornament-only mode even an implicit unit cut must remain implicit.
static func generate(kind: String,seed_value: int,previous: Dictionary={},ornaments_only:=false) -> Dictionary:
	if not UNITS.data.units.has(kind):return {}
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var age:=era_of(kind)
	var mark:=variation(MOTIFS,str(previous.get("armour_mark","")),rng)
	var draft:=clean(kind,previous) if ornaments_only else {}
	if not ornaments_only:
		# Pick a main shape, then echo the chosen motif in the trim and finish.
		# Prefer the fitted metal pieces when this era has them, but keep the
		# lighter cloth and leather silhouettes in the pool.
		for field: String in ["head","body"]:
			var cuts: Array=CAPS[age] if field=="head" else ARMOUR[age]
			draft[field]=cuts[-1] if rng.randf()<.4 else cuts[rng.randi_range(0,cuts.size()-1)]
		var finishes:=surface_options(kind,draft)
		var preference: String={"wing":"burnished","knot":"darkened","sun":"burnished"}[mark]
		if preference in finishes:draft.surface=preference
		elif not finishes.is_empty():draft.surface=finishes[rng.randi_range(0,finishes.size()-1)]
		draft.edging="indigo" if mark=="knot" and age>=2 else ("ochre" if mark=="sun" else "undyed")
		if rng.randf()<.55:draft.closure="pin" if age>=1 else "tie"
		if rng.randf()<.45:draft.lining="linen" if age>=1 else "fur"
	draft.armour_mark=mark
	if not style_options(kind,"crest",draft).is_empty():draft.crest="ridge" if mark=="knot" else mark
	if not ornaments_only:
		var fronts:=helmet_front_options(kind,draft)
		if not fronts.is_empty() and rng.randf()<.66:draft.helmet_front=variation(fronts,str(previous.get("helmet_front","")),rng)
	var shapes:=style_options(kind,"shield",draft)
	if not shapes.is_empty():draft.shield=shapes[rng.randi_range(0,shapes.size()-1)]
	# Whole sets start with matching heraldry. Preserve an explicit link.
	draft.erase("shield_mark")
	if previous.get("shield_link") is bool and previous.shield_link:draft.shield_link=true
	if not style_options(kind,"sword",draft).is_empty():draft.sword=mark
	draft.legs=variation(style_options(kind,"legs",draft),str(previous.get("legs","")),rng)
	return clean(kind,draft)

static func clean(kind: String,draft: Dictionary) -> Dictionary:
	if not UNITS.data.units.has(kind):return {}
	var era:=era_of(kind)
	var output: Dictionary={}
	for field: String in ["head","body"]:
		var id:=str(draft.get(field,""))
		if field=="head" and era==2 and id=="mil_spangenhelm":id="mil_negau_bronze"
		if id in (CAPS[era] if field=="head" else ARMOUR[era]):output[field]=id
	for field: String in ["closure","lining"]:
		var id:=str(draft.get(field,"none"))
		if id!="none" and int(Sewing.choice(field,id,era).code)>0:output[field]=id
	var edging:=str(draft.get("edging",""))
	if not edging.is_empty() and EDGING.has(edging) and (edging!="indigo" or era>=2):output.edging=edging
	var finish:=str(draft.get("surface",""))
	if not finish.is_empty() and finish in surface_options(kind,output):output.surface=finish
	for field: String in STYLE_FIELDS:
		if not draft.has(field):continue
		var id:=str(draft[field])
		if id in style_options(kind,field,output):output[field]=id
	var front:=str(draft.get("helmet_front",""))
	if front in helmet_front_options(kind,output):output.helmet_front=front
	var helm: Variant=draft.get("forge_helmet",{})
	if helm is Dictionary and not helm.is_empty():
		var cut:=helmet_pattern(kind,output)
		var options:=helmet_front_options(kind,output)
		if not options.is_empty():
			var safe: Dictionary=HelmetFront.clean(cut,str(output.get("helmet_front",options[0])),helm)
			if not safe.is_empty():
				output.forge_helmet=safe
				if not output.has("helmet_front"):output.helmet_front=options[0]
	var armour: Dictionary=ArmourForge.clean(body_pattern(kind,output),draft.get("armour_forge",{}))
	if not armour.is_empty():output.armour_forge=armour
	# A bought travelling cloak is worn over the period armour.
	if draft.get("cloak") is bool and draft.cloak:output.cloak=true
	if kind in SHIELD_UNITS and not output.has("shield_mark") and draft.get("shield_link") is bool and draft.shield_link:
		output.shield_link=true
	var attire:=Attire.clean(era,draft.get("attire",{}))
	if not attire.is_empty():output.attire=attire
	return output

static func cut_cost(mat: String,era: int) -> String:
	match mat:
		"bronze","iron","steel":return mat
		"fur":return "raw_hide"
		"leather":return "tanned_hide"
		"wool","felt","knit":return "wool_cloth" if era>0 else "raw_hide"
		"nylon","composite":return "oil"
	return "cloth" if era>0 else "cloth_fiber"

static func pattern_cost(kind: String,draft: Dictionary) -> Dictionary:
	var result: Dictionary={}
	var spec:=clean(kind,draft)
	var original: Array=PATTERNS.data.army.get(kind,[])
	for slot: String in ["head","body"]:
		var id:=str(spec.get(slot,""))
		if id.is_empty() or id in original:continue
		var stock:=cut_cost(str(PATTERNS.data.items[id].f.mat),era_of(kind))
		result[stock]=float(result.get(stock,0.))+(.5 if slot=="head" else 1.)
	var surface: Dictionary=FINISHES.get(spec.get("surface",""),{})
	if surface.has("stock"):result[surface.stock]=float(result.get(surface.stock,0.))+float(surface.amount)
	Sewing.stock_needs(spec,era_of(kind),4,result)
	var made:=Attire.cost(kind,era_of(kind),spec.get("attire",{}))
	for key: String in made:result[key]=float(result.get(key,0.))+float(made[key])
	if spec.get("edging","")=="indigo":result.dyes=float(result.get("dyes",0.))+.25
	if spec.get("edging","")=="ochre":result.cloth_pigment=float(result.get("cloth_pigment",0.))+.2
	return result

## Additional labour is budgeted in simulation seconds at full staffing.
## Ordinary issue is already part of the troop's original training time.
static func fitting_time(kind: String,issue: String,draft: Dictionary) -> float:
	var spec:=clean(kind,draft)
	var seconds:=3. if issue=="field" else 6. if issue=="dress" else 0.
	var originals: Array=PATTERNS.data.army.get(kind,[])
	for slot: String in ["head","body"]:
		if spec.has(slot) and spec[slot] not in originals:seconds+=2. if slot=="head" else 4.
	for field: String in ["closure","lining"]:
		if spec.has(field):seconds+=10.*float(Sewing.choice(field,spec[field],era_of(kind)).get("work",0.))
	if spec.has("edging"):seconds+=1.5
	seconds+=Attire.work(kind,spec.get("attire",{}))
	if spec.has("surface"):seconds+=float(FINISHES[spec.surface].work)
	return seconds

static func stage(job: Dictionary) -> String:
	var work:=float(job.get("equipmentWork",0.))
	if work<=0:return ""
	var progress:=float(job.get("progress",0.))/work
	if progress>=1.:return TranslationServer.translate("Unit training")
	if progress<.45:return TranslationServer.translate("Preparing equipment")
	if progress<.80:return TranslationServer.translate("Fitting the kit")
	return TranslationServer.translate("Finishing the equipment")

static func select_cuts(cuts: Array,custom: Dictionary) -> Array:
	var result:=cuts.duplicate()
	for choice: String in ["head","body"]:
		if not custom.has(choice):continue
		var id:=str(custom[choice])
		var target:=str(PATTERNS.data.items[id].slot)
		if choice=="head":
			result=result.filter(func(piece):return PATTERNS.data.items[piece].slot!="head")
		elif id=="mil_gambeson":
			# The padded coat is normally under armour. Selecting it as the
			# visible body cut replaces both that base and the overlying armour.
			result=result.filter(func(piece):return PATTERNS.data.items[piece].slot not in ["torso","armor","cuirass","armarm"])
		elif target in BODY_SLOTS:
			result=result.filter(func(piece):return PATTERNS.data.items[piece].slot not in BODY_SLOTS)
		else:
			result=result.filter(func(piece):return PATTERNS.data.items[piece].slot!=target)
		result.append(id)
		# Keep standard layers unless they obscure an explicit body design.
		if choice!="body":continue
		if id=="mil_hide_armor":
			result.erase("stone_fur_cape")
		elif id in ["mil_leather_cuirass","mil_mail_shirt"]:
			result.erase("iron_cloak_brooch")
		if result.has("mil_team_surcoat"):
			result.erase("mil_team_surcoat")
			if not result.has("mil_team_sash"):result.append("mil_team_sash")
	return result
