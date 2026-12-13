extends RefCounted
## Optional fitted art for the existing Founders military patterns. Geometry
## lives in the same bind space as the clothing; no animation-time rebuilding.
## No stock, age, material, physical stats or coverage data comes from sliders.
const Paint = preload("res://scripts/armour_forge.gdshader")
const Form = preload("res://scripts/armour_forge_form.gd")
const CLOTH := ["unit","ochre","forest","navy","charcoal"]
const EDGE := ["natural","ochre","forest","navy","charcoal"]
const SWATCH := {"ochre":"ba813b","forest":"3d553e","navy":"364d70","charcoal":"383338"}
const MATERIAL := {
	"mil_hide_armor":"leather", "mil_leather_cuirass":"leather", "mil_bronze_cuirass":"bronze",
	"mil_mail_shirt":"iron", "mil_mail_hauberk":"iron", "mil_gambeson":"linen", "mil_plate_cuirass":"steel",
}
const CHEST_LABELS := {"smooth":"Smooth breast", "ribbed":"Fluted breast", "banded":"Overlapping bands", "lamellar":"Laced scales", "quilted":"Quilted panels",
	"chevron":"Chevron plates","brigandine":"Studded jack","crosswrap":"Crossed sash"}
const SHOULDER_LABELS := {"round":"Rounded cap","square":"Squared cap","leaf":"Leaf-shaped cap","wing":"Winged cap",
	"mantle":"Draped mantle","crested":"Crested cap","gryphon":"Griffin feathers"}
const HEM_LABELS := {"round":"Rounded hem","scalloped":"Scalloped edge","tabs":"Split panels","pointed":"Central point",
	"rider":"Riding splits","pennon":"Pennant panels"}
const COLLAR_LABELS := {"rolled":"Rolled collar","shawl":"Folded shawl","gorget":"Raised collar","fan":"Fan collar"}
const BUCKLE_LABELS := {"frame":"Frame buckle","round":"Disc clasp","lozenge":"Diamond clasp","rose":"Sun clasp"}
const BORDER_LABELS := {"plain":"Plain edging","braid":"Braided cord","frets":"Meander","vine":"Leaf scroll","runes":"Runic border"}
const DRAPE_LABELS := {"none":"No front panel","banner":"Long panel","fork":"Forked panel","kite":"Pointed panel","twin":"Twin panels"}
const FANTASY := ["wing","gryphon","fan","rose","runes"]
const PALETTE := {"steel":"8c9dac", "iron":"626f80", "bronze":"b3753e", "leather":"825638", "linen":"cabc93"}
const FAMILY := {"steel":0, "bronze":1, "iron":2, "leather":3, "linen":4}
const FORM_LIMIT := 36
const PAINT_LIMIT := 72
static var forms: Dictionary={}
static var paints: Dictionary={}

static func supports(body: String) -> bool:
	return MATERIAL.has(body)

static func cloth_options(body: String) -> Array:
	return ["unit","ochre","forest","charcoal"] if body in ["mil_hide_armor","mil_bronze_cuirass"] else CLOTH

static func edge_options(body: String) -> Array:
	return ["natural","ochre","forest","charcoal"] if body in ["mil_hide_armor","mil_bronze_cuirass"] else EDGE

static func chest_styles(body: String) -> Array:
	match MATERIAL.get(body,""):
		"steel":return ["smooth","ribbed","banded","lamellar","chevron","brigandine","crosswrap"]
		"bronze":return ["smooth","ribbed","banded","lamellar","chevron","crosswrap"]
		"iron":return ["smooth","banded","lamellar","chevron","brigandine","crosswrap"] if body=="mil_mail_hauberk" else ["smooth","banded","lamellar","chevron","crosswrap"]
		"linen":return ["smooth","quilted","crosswrap"]
		"leather":return ["smooth","quilted","crosswrap"] if body=="mil_hide_armor" else ["smooth","quilted","banded","lamellar","chevron","crosswrap"]
	return []

static func shoulder_shapes(body: String) -> Array:
	match MATERIAL.get(body,""):
		"steel","iron","bronze":return SHOULDER_LABELS.keys()
		"linen","leather":return ["round","square","leaf","mantle"]
	return []

static func hem_shapes(body: String) -> Array:
	if not supports(body):return []
	return ["round","scalloped","pointed","rider","pennon"] if body=="mil_hide_armor" else HEM_LABELS.keys()

static func collar_styles(body: String) -> Array:
	if not supports(body):return []
	return COLLAR_LABELS.keys() if MATERIAL[body] in ["steel","iron","bronze"] else ["rolled","shawl"]

static func buckle_styles(body: String) -> Array:
	if not supports(body):return []
	return ["frame","round","lozenge"] if body=="mil_hide_armor" else BUCKLE_LABELS.keys()

static func border_styles(body: String) -> Array:
	return BORDER_LABELS.keys() if supports(body) else []

static func drape_styles(body: String) -> Array:
	if not supports(body):return []
	return ["none","banner","fork","kite"] if body=="mil_hide_armor" else DRAPE_LABELS.keys()

static func defaults(body: String) -> Dictionary:
	if not supports(body):return {}
	var plate:=body in ["mil_plate_cuirass","mil_bronze_cuirass"]
	var count:=3 if plate else (2 if body=="mil_leather_cuirass" else 1)
	var d:={"chest_style":"smooth","chest_width":43,"chest_curve":42 if plate else 24,
		"chest_ridge":38 if plate else 20,"collar":36,"waist_width":30,
		"belt_width":42,"buckle":43,"hem_length":52 if plate else 32,
		"hem_shape":"round","hem_flare":32,"hem_curve":58,"hem_count":count,"hem_overlap":42,
		"mirror":true,"mythic":false,"cloth_tint":"unit","edge_tint":"natural","polish":48,
		"collar_style":"rolled","buckle_style":"frame","border_style":"plain","drape_style":"none","drape_length":50,
		"badge_x":50,"badge_y":50,"badge_size":50}
	for side: String in ["left_","right_"]:
		d[side+"shape"]="round"
		d[side+"width"]=47 if plate else 23
		d[side+"height"]=44 if plate else 20
		d[side+"angle"]=46
		d[side+"curve"]=48
		d[side+"count"]=count
		d[side+"overlap"]=50
	return d

static func ranges(body: String) -> Dictionary:
	var result: Dictionary={}
	var layers:=5
	match MATERIAL.get(body,""):
		"linen","leather":layers=2
		"iron":layers=3
		"bronze":layers=4
	for key: String in defaults(body):
		if key.ends_with("_shape") or key.ends_with("_style") or key in ["mirror","mythic","cloth_tint","edge_tint"]:continue
		result[key]=[0,layers,1] if key.ends_with("_count") else [0,100,1]
	return result

static func clean(body: String, raw: Variant) -> Dictionary:
	if not supports(body) or not raw is Dictionary or raw.is_empty():return {}
	var d:=defaults(body)
	var fields:=ranges(body)
	var used:=false
	for key: String in d:
		if not raw.has(key):continue
		var value: Variant=raw[key]
		if fields.has(key):
			if not (value is float or value is int) or not is_finite(float(value)):continue
			d[key]=roundi(clampf(float(value),0.,float(fields[key][1])))
		elif key in ["mirror","mythic"]:
			if not value is bool:continue
			d[key]=value
		elif not value is String:continue
		elif key=="collar_style" and value in collar_styles(body):d[key]=value
		elif key=="buckle_style" and value in buckle_styles(body):d[key]=value
		elif key=="drape_style" and value in drape_styles(body):d[key]=value
		elif key=="border_style" and value in border_styles(body):d[key]=value
		elif key in ["left_shape","right_shape"] and value in shoulder_shapes(body):d[key]=value
		elif key=="hem_shape" and value in hem_shapes(body):d[key]=value
		elif key=="chest_style" and value in chest_styles(body):d[key]=value
		elif key=="edge_tint" and value in edge_options(body):d[key]=value
		elif key=="cloth_tint" and value in cloth_options(body):d[key]=value
		else:continue
		used=true
	if not used:return {}
	if d.mirror:
		for key: String in d:
			if key.begins_with("left_"):d["right_"+key.trim_prefix("left_")]=d[key]
	return d

static func pick(choices: Array,mythic: bool,rng: RandomNumberGenerator) -> String:
	var pool:=choices if mythic else choices.filter(func(k: String) -> bool:return not k in FANTASY)
	return pool[rng.randi_range(0,pool.size()-1)]

static func randomize(body: String,rng: RandomNumberGenerator) -> Dictionary:
	var d:=defaults(body)
	if d.is_empty():return {}
	var limits:=ranges(body)
	for key: String in limits:
		d[key]=rng.randi_range(1,int(limits[key][1])) if key.ends_with("_count") else rng.randi_range(8,92)
	var cuts:=chest_styles(body)
	d.chest_style=cuts[rng.randi_range(0,cuts.size()-1)]
	d.mirror=rng.randf()<.82
	d.mythic=rng.randf()<.19
	var shoulders:=shoulder_shapes(body)
	var ends:=hem_shapes(body)
	d.left_shape=pick(shoulders,d.mythic,rng)
	d.right_shape=pick(shoulders,d.mythic,rng)
	d.hem_shape=pick(ends,d.mythic,rng)
	d.collar_style=pick(collar_styles(body),d.mythic,rng)
	d.buckle_style=pick(buckle_styles(body),d.mythic,rng)
	d.border_style=pick(border_styles(body),d.mythic,rng)
	d.drape_style=pick(drape_styles(body),d.mythic,rng) if rng.randf()<.62 else "none"
	var tones:=cloth_options(body)
	d.cloth_tint=tones[rng.randi_range(0,tones.size()-1)]
	return clean(body,d)

## Called after standard cut selection, finish and trim. Never change which
## pieces are actually ordered, and only attach to one visible body piece.
static func prepare(pieces: Dictionary,kit: Dictionary,age: int,team: Color) -> void:
	if not kit.has("armour_forge"):return
	var id:=str(kit.get("body",""))
	if id.is_empty():
		for pattern: String in ["mil_plate_cuirass","mil_bronze_cuirass","mil_leather_cuirass","mil_mail_hauberk","mil_mail_shirt","mil_hide_armor","mil_gambeson"]:
			if pieces.has(pattern):
				id=pattern
				break
	if not pieces.has(id):return
	var d:=clean(id,kit.armour_forge)
	if d.is_empty():return
	var f: Dictionary=pieces[id].f
	if f.mat!=MATERIAL[id]:return
	f.armour_forge=d
	f.forge_cut=id
	f.forge_team="#"+team.to_html(false)
	f.armour_age=age
	# Keep the existing neckline and sleeves. Tuck cloth beneath the new
	# breast and the old sash under its hand-coloured belt, not through it.
	f.armour_fit=9. if id in ["mil_plate_cuirass","mil_leather_cuirass","mil_bronze_cuirass","mil_hide_armor"] else 8.
	for item: String in ["mil_team_tunic","mil_team_doublet","mil_team_surcoat","mil_gambeson","mil_mail_hauberk","mil_mail_shirt"]:
		if pieces.has(item):pieces[item].f.armour_fit=8.
	# Painted sleeve and hem work belongs to the underlying cloth (not
	# the mail). Reuse its fitted bind UV and the team's original colours.
	for item: String in ["mil_gambeson","mil_team_tunic","mil_team_doublet"]:
		if not pieces.has(item):continue
		var cloth: Dictionary=pieces[item].f
		cloth.armour_site=11 if item=="mil_team_tunic" else (12 if item=="mil_team_doublet" else 10)
		cloth.armour_age=age
		cloth.armour_dye="#"+str(SWATCH.get(d.edge_tint,"bb8853"))
	if pieces.has("mil_team_sash"):pieces.mil_team_sash.f.armour_fit=10.
	if d.cloth_tint!="unit":
		if pieces.has("mil_team_sash"):pieces.mil_team_sash.f.c1="#"+SWATCH[d.cloth_tint]
		for item: String in ["mil_team_tunic","mil_team_doublet","mil_team_surcoat","mil_gambeson"]:
			if pieces.has(item):pieces[item].f.c1="#"+SWATCH[d.cloth_tint]

static func handles(body: String, detail: Dictionary,actor: Node3D=null) -> Dictionary:
	if not supports(body):return {}
	var d:=clean(body,detail)
	return Form.handles(defaults(body) if d.is_empty() else d,actor)

static func rgb(c: Color) -> Vector3:
	return Vector3(c.r,c.g,c.b)

static func paint(f: Dictionary) -> ShaderMaterial:
	var d: Dictionary=f.armour_forge
	var mat:=str(MATERIAL[f.forge_cut])
	var key:=str([mat,d.mythic,d.polish,d.badge_x,d.badge_y,d.badge_size,d.edge_tint,d.cloth_tint,d.border_style,f.forge_team,f.get("surface",0),f.get("armour_mark",""),f.get("trim",""),f.get("t1",""),f.get("closure","none"),f.get("lining","none"),f.get("wear",.12)])
	if paints.has(key):return paints[key]
	var base:=Color(str(PALETTE[mat]))
	match int(f.get("surface",0)):
		1:base=base.darkened(.22)
		2:base=base.lightened(.12)
		3:base=base.darkened(.34)
	var tint:=Color(str(SWATCH.get(d.cloth_tint,f.forge_team)))
	if mat=="linen":base=base.lerp(tint,.52)
	var natural:="bd9e72" if mat in ["leather","linen"] else "c08850"
	if f.get("trim","")=="band" and f.has("t1"):natural=str(f.t1)
	var edge:=Color(str(SWATCH.get(d.edge_tint,natural)))
	var shader:=ShaderMaterial.new()
	shader.shader=Paint
	shader.set_shader_parameter("stroke_atlas",preload("res://assets/painted/people/costume_brushwork.png"))
	shader.set_shader_parameter("armour_plates",preload("res://assets/painted/people/armour_devices.svg"))
	shader.set_shader_parameter("face",rgb(base))
	shader.set_shader_parameter("cloth",rgb(tint))
	shader.set_shader_parameter("edge",rgb(edge))
	shader.set_shader_parameter("family",int(FAMILY[mat]))
	shader.set_shader_parameter("closure",["none","tie","toggle","pin","buttons"].find(f.get("closure","none")))
	shader.set_shader_parameter("lining",["none","fur","linen","wool","silk","quilt"].find(f.get("lining","none")))
	shader.set_shader_parameter("badge",["","sun","wing","knot"].find(f.get("armour_mark","")))
	shader.set_shader_parameter("mythic",d.mythic)
	shader.set_shader_parameter("border",BORDER_LABELS.keys().find(d.border_style))
	shader.set_shader_parameter("badge_drag",Vector3(d.badge_x,d.badge_y,d.badge_size)*.01)
	shader.set_shader_parameter("polish",float(d.polish)*.01)
	shader.set_shader_parameter("wear",float(f.get("wear",.12)))
	if paints.size()>=PAINT_LIMIT:paints.erase(paints.keys()[0])
	paints[key]=shader
	return shader

static func build(body: String,detail: Dictionary,skin: Skin=null) -> ArrayMesh:
	var d:=clean(body,detail)
	if d.is_empty():return null
	var rig:=Form.bindings(skin)
	if skin!=null and rig.is_empty():return null
	var shape:=d.duplicate()
	for k: String in ["polish","cloth_tint","edge_tint","badge_x","badge_y","badge_size","border_style"]:shape.erase(k)
	if d.drape_style=="none":shape.erase("drape_length")
	var key:=str([shape,rig])
	if forms.has(key):return forms[key]
	var mesh:=Form.new().bake(d,rig)
	if forms.size()>=FORM_LIMIT:forms.erase(forms.keys()[0])
	forms[key]=mesh
	return mesh

static func fit(source: MeshInstance3D,f: Dictionary) -> void:
	var layer:=source.get_node_or_null("ArmourForge") as MeshInstance3D
	# Some garments are a shirt plus a skirt. Attach only to the shirt.
	if not f.has("armour_forge") or source.mesh==null or source.mesh.get_aabb().end.y<1.30:
		if layer!=null:layer.free()
		return
	var mesh:=build(str(f.get("forge_cut","")),f.armour_forge,source.skin)
	if mesh==null:
		if layer!=null:layer.free()
		return
	if layer==null:
		layer=MeshInstance3D.new()
		layer.name="ArmourForge"
		layer.skin=source.skin
		if source.skin!=null:layer.skeleton=NodePath("../..")
		layer.visibility_range_end=source.visibility_range_end
		layer.visibility_range_end_margin=source.visibility_range_end_margin
		layer.lod_bias=source.lod_bias
		layer.layers=source.layers
		source.add_child(layer)
	layer.mesh=mesh
	layer.material_override=paint(f)
