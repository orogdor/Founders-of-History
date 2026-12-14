extends RefCounted
## Workshop helmet art. Input is scoped to the equipped pattern, never a recipe,
## combat modifier or alternate way to unlock a material. All dimensions below
## are in the stylised game avatar's bind space.
const FORMS := {
	"mil_iron_riveted_helm":["open","cheeks","nasal","spectacles","arched"],
	"mil_bronze_helmet":["open","cheeks","corinthian","aegis"],
	"mil_negau_bronze":["open","cheeks","corinthian","aegis"],
	"mil_spangenhelm":["open","nasal","spectacles","cheeks","lower_mask","arched"],
	"mil_kettle_hat":["open","cheeks","nasal"],
	"mil_great_helm":["open","slit","paired","tapered","oval_eyes","hex","beak","lower_mask","spectacles","nasal","cheeks","arched","bellows"],
	"mil_morion":["open","cheeks"],
}
const LABELS := {
	"open":"Open face", "cheeks":"Open face with cheek guards", "nasal":"Nose guard",
	"spectacles":"Rounded eye openings", "slit":"Single narrow eye slit",
	"paired":"Two straight eye slits", "tapered":"Two angled eye slits", "oval_eyes":"Two oval eye openings",
	"lower_mask":"Short face mask", "hex":"Two angular openings", "corinthian":"Bronze T opening", "beak":"Peaked visor",
	"arched":"Arched eye mask", "aegis":"Layered cheek guards", "bellows":"Pleated visor",
}
const CLOSED := ["slit","paired","tapered","oval_eyes","lower_mask","hex","beak","bellows"]
const EYES := CLOSED + ["spectacles","corinthian","arched"]
const CROWNS := {
	"mil_iron_riveted_helm":["dome","segmented","cone","brim","fluted"],
	"mil_bronze_helmet":["dome","cone","phrygian","brim","attic"],
	"mil_negau_bronze":["brim","dome","cone","phrygian","comb","attic"],
	"mil_spangenhelm":["segmented","dome","cone","bascinet","fluted"],
	"mil_kettle_hat":["brim","dome","sallet","lobster"],
	"mil_great_helm":["barrel","dome","cone","segmented","bascinet","sallet","fluted","sugarloaf"],
	"mil_morion":["comb","brim","dome","lobster"],
}
const CROWN_LABELS := {
	"dome":"Round dome", "cone":"Conical", "segmented":"Banded dome",
	"barrel":"Flat crown", "bascinet":"Swept point", "sallet":"Sallet",
	"brim":"Wide brim", "phrygian":"Forward peak", "comb":"High comb",
	"fluted":"Fluted bowl", "attic":"Attic crest", "sugarloaf":"Sugarloaf", "lobster":"Shelled crown",
}
const ORNAMENT_LABELS := {
	"none":"Plain", "ridge":"Raised ridge", "plume":"Feathers", "brush":"Long crest", "transverse":"Cross crest",
	"horns":"Horns", "ram":"Ram horns", "wings":"Wings", "antlers":"Antlers", "crescent":"Crescent", "fins":"Sea fins", "tail":"Horsehair tail",
}
const BROW_LABELS := {"plain":"Plain", "rope":"Twisted cord", "meander":"Greek key", "laurel":"Laurel leaves", "sunburst":"Sun disk", "raven":"Raven brow"}
const NAPE_LABELS := {"plain":"Plain", "lames":"Stepped plates", "scales":"Overlapping scales", "mail":"Mail curtain"}
const CREST_DYE_LABELS := {"linked":"Shared ornament finish","natural":"Natural fibre","team":"Unit colour","brick":"Brick red","ochre":"Ochre yellow","smoke":"Smoke grey"}
const FINISH_LABELS := {"natural":"Natural ornament","dyed":"Dyed ornament","metal":"Matching metal","gilt":"Gold accents"}
const TRIM_LABELS := {"natural":"Natural edge","metal":"Same metal","aged":"Antiqued edge","brass":"Brass tone"}
const TONE_LABELS := {"natural":"Natural tone","dark":"Dark tone","warm":"Warm tone","cool":"Cool tone"}
const GRILLE_LABELS := {"bars":"Vertical vents","dots":"Pierced dots","diamond":"Diamond vents","plain":"Plain"}
const SIDE_LABELS := {"pair":"Both sides","left":"Left side","right":"Right side"}
const MYTHIC := ["horns","ram","wings","antlers","crescent","fins"]
const MATERIAL := preload("res://scripts/helmet_front_paint.gdshader")
const PRIMARY := Color(0,0,1)
const TRIM := Color(0,1,0)
const LINING := Color(.56,.08,.19)
const CACHE_LIMIT := 64
static var meshes: Dictionary = {}
static var paints: Dictionary = {}

static func options(cut: String) -> Array:
	return FORMS.get(cut, [])

static func crowns(cut: String) -> Array:
	return CROWNS.get(cut, [])

static func ornaments(cut: String) -> Array:
	return ORNAMENT_LABELS.keys() if FORMS.has(cut) else []

static func nape_options(cut:String)->Array:
	if not FORMS.has(cut):return []
	if cut in ["mil_bronze_helmet","mil_negau_bronze"]:return ["plain","lames","scales"]
	return NAPE_LABELS.keys()

static func crest_dye_options(ornament:String)->Array:
	return CREST_DYE_LABELS.keys() if ornament in ["brush","transverse","plume","tail"] else []

static func face_knobs(form:String)->Array:
	var knobs: Array=[]
	if form in CLOSED or form=="corinthian":knobs.append("bevor")
	if form in ["nasal","corinthian","spectacles","arched"]:knobs.append("nose_drop")
	return knobs

static func grille_options(form:String)->Array:
	return GRILLE_LABELS.keys() if form in CLOSED and form!="lower_mask" else []

static func clean(cut: String,form: String,raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.is_empty() or not FORMS.has(cut):
		return {}
	var detail: Dictionary={}
	var knobs:=["height","width","neck","sweep","polish","wear"]
	knobs.append_array(face_knobs(form))
	if form in EYES:
		knobs.append_array(["opening","v_opening","tilt","rounding","eye_level"])
		if form!="slit":knobs.append("spacing")
	if raw.get("grille") in grille_options(form):detail.grille=raw.grille
	if raw.get("crown") in crowns(cut):detail.crown=raw.crown
	if raw.get("metal_tone") in TONE_LABELS:detail.metal_tone=raw.metal_tone
	if raw.get("trim_tone") in TRIM_LABELS:detail.trim_tone=raw.trim_tone
	if raw.get("brow") in BROW_LABELS:detail.brow=raw.brow
	if raw.get("nape") in nape_options(cut):detail.nape=raw.nape
	if raw.get("ornament") in ORNAMENT_LABELS:detail.ornament=raw.ornament
	# Legacy single-slot ornament saves can still remove only the sides.
	if raw.get("sides")=="none" and detail.get("ornament","none") in MYTHIC:
		detail.erase("ornament")
	if raw.get("sides") in MYTHIC and detail.get("ornament","none") not in MYTHIC:
		detail.sides=raw.sides
	if detail.has("sides") or detail.get("ornament") in MYTHIC:
		knobs.append_array(["side_size","side_angle","side_shift"])
		if raw.get("side_layout") in SIDE_LABELS:detail.side_layout=raw.side_layout
	if raw.get("crest_dye") in crest_dye_options(detail.get("ornament","none")) and raw.crest_dye!="linked":
		detail.crest_dye=raw.crest_dye
	if detail.has("sides") or detail.get("ornament","none")!="none":
		knobs.append_array(["size","angle","ornament_shift"])
		if raw.get("ornament_finish") in FINISH_LABELS:detail.ornament_finish=raw.ornament_finish
	for key: String in knobs:
		var n: Variant=raw.get(key)
		if (n is float or n is int) and is_finite(float(n)):
			detail[key]=roundi(clampf(float(n),0.,100.))
	return detail

const Forge = preload("res://scripts/helmet_forge.gd")

## Bind-space guides are evaluated from the exact shaped shell rather than
## guessing a location from the slider. The UI can project these in either view.
static func handles(cut: String,form: String,detail: Dictionary={}) -> Dictionary:
	if not FORMS.has(cut):return {}
	var builder:=Forge.new()
	builder.configure(str(crowns(cut)[0]),form,clean(cut,form,detail))
	return builder.guides()

static func fit(hat: MeshInstance3D, fabric: Dictionary) -> void:
	var old := hat.get_node_or_null("HelmetFront") as MeshInstance3D
	var form := str(fabric.get("helmet_front",""))
	var cut := str(fabric.get("helmet_pattern",""))
	var detail:=clean(cut,form,fabric.get("forge_helmet",{}))
	if form.is_empty() and not detail.is_empty():form="open"
	if not form in options(cut):
		if old!=null:
			old.free()
			hat.layers=int(hat.get_meta("base_hat_layers",1))
			hat.cast_shadow=int(hat.get_meta("base_hat_shadows",GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
		return
	var bind:=-1
	if hat.skin!=null:
		for i in hat.skin.get_bind_count():
			if str(hat.skin.get_bind_name(i)).to_lower()=="head":
				bind=i
				break
		if bind<0:return
	if old==null:
		hat.set_meta("base_hat_layers",hat.layers)
		hat.set_meta("base_hat_shadows",hat.cast_shadow)
		old=MeshInstance3D.new()
		old.name="HelmetFront"
		old.skin=hat.skin
		if bind>=0:old.skeleton=NodePath("../..")
		old.visibility_range_end=hat.visibility_range_end
		old.visibility_range_end_margin=hat.visibility_range_end_margin
		old.lod_bias=hat.lod_bias
		hat.add_child(old)
	old.mesh=build(cut,form,bind,detail)
	old.material_override=paint(fabric)
	old.layers=int(hat.get_meta("base_hat_layers",1))
	old.cast_shadow=int(hat.get_meta("base_hat_shadows",GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	hat.layers=0
	hat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func paint(fabric: Dictionary) -> ShaderMaterial:
	var mat := str(fabric.get("mat","iron"))
	if fabric.get("helmet_pattern")=="mil_iron_riveted_helm":mat="iron"
	var finish := int(fabric.get("surface",0))
	var raw: Variant=fabric.get("forge_helmet")
	var detail: Dictionary=raw if raw is Dictionary else {}
	var tone:=str(detail.get("metal_tone","natural"))
	var edge_tone:=str(detail.get("trim_tone","natural"))
	var polish:=clampf(float(detail.get("polish",50))*.01,0.,1.)
	var wear:=clampf(float(detail.get("wear",25))*.01,0.,1.)
	var dye:=Color.from_string(str(fabric.get("armour_dye","#9c3934")),Color("9c3934"))
	var crest_dye:=str(detail.get("crest_dye","linked"))
	var crest:Color={"natural":Color("d8c49e"),"brick":Color("ad4229"),"ochre":Color("daa23e"),"smoke":Color("5f6368")}.get(crest_dye,dye)
	var key := "%s:%d:%s:%s:%s:%s:%s:%s" % [mat,finish,tone,polish,wear,edge_tone,dye.to_html(false),crest.to_html(false)]
	if paints.has(key):return paints[key]
	var metal := Color("b3753e") if mat=="bronze" else Color("626f80") if mat=="iron" else Color("8c9dac")
	if finish==2:metal=metal.lightened(.11)
	elif finish==3:metal=metal.darkened(.28)
	match tone:
		"dark":metal=metal.darkened(.29)
		"warm":metal*=Color(1.13,1.,.86)
		"cool":metal*=Color(.84,.99,1.14)
	# Edge treatment is a render tint, never a substitution of game resources.
	var trim:=Color("c69f69") if mat=="steel" else Color("968266") if mat=="iron" else Color("dba961")
	match edge_tone:
		"metal":trim=metal.lightened(.20)
		"aged":trim=metal.lerp(Color("715438"),.65)
		"brass":trim=Color("dfaf62")
	var result:=ShaderMaterial.new()
	result.shader=MATERIAL
	result.set_shader_parameter("cloth",Vector3(dye.r,dye.g,dye.b))
	result.set_shader_parameter("fibres",Vector3(crest.r,crest.g,crest.b))
	result.set_shader_parameter("edging",Vector3(trim.r,trim.g,trim.b))
	result.set_shader_parameter("facing",Vector3(metal.r,metal.g,metal.b))
	result.set_shader_parameter("wear",wear)
	result.set_shader_parameter("sheen",clampf(.20+.75*polish+(.18 if finish==2 else -.10 if finish==3 else 0.),0.,1.))
	if paints.size()>=CACHE_LIMIT:paints.erase(paints.keys()[0])
	paints[key]=result
	return result

static func build(cut: String,form: String,bind: int,detail: Dictionary={}) -> ArrayMesh:
	if form not in options(cut):return null
	var shape:=clean(cut,form,detail)
	# Surface-only changes rebind the paint, not the skin or tessellation.
	if shape.has("crest_dye"):shape.crest_dye="independent"
	shape.erase("polish")
	shape.erase("wear")
	shape.erase("trim_tone")
	shape.erase("metal_tone")
	var key:="%s:%s:%d:%s" % [cut,form,bind,JSON.stringify(shape,"",true)]
	if meshes.has(key):return meshes[key]
	var builder:=Forge.new()
	builder.configure(str(crowns(cut)[0]),form,shape)
	var mesh:=builder.bake(bind)
	mesh.set_meta("helmet_form",form)
	mesh.set_meta("helmet_crown",builder.crown)
	mesh.set_meta("helmet_ornament",builder.ornament)
	mesh.set_meta("helmet_sides",builder.sides)
	if meshes.size()>=CACHE_LIMIT:meshes.erase(meshes.keys()[0])
	meshes[key]=mesh
	return mesh
