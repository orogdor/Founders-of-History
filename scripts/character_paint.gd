extends RefCounted

const ROOT:="res://assets/painted/people/"
const Relief=preload("res://scripts/hd_texture_relief.gd")
const SKIN_SHADER=preload("res://scripts/painted_skin.gdshader")
const CLOTH_SHADER=preload("res://scripts/character_cloth.gdshader")
const SWATCHES:={
	"fur":preload(ROOT+"fur.webp"),"leather":preload(ROOT+"leather.webp"),
	"cloth":preload(ROOT+"cloth.webp"),"metal":preload(ROOT+"metal.webp")
}
const SKIN:={"male":preload(ROOT+"illustrated_skin_male.webp"),"female":preload(ROOT+"illustrated_skin_female.webp")}
const HAIR_SHADER=preload("res://scripts/painted_hair.gdshader")
const CARD_SHADER=preload("res://scripts/painted_hair_cards.gdshader")
const EYE_SHADER=preload("res://scripts/painted_eye.gdshader")
const IRIS:=[Color("#725034"),Color("#674738"),Color("#758071"),Color("#718995"),Color("#8a7847")]
const EYE_PAINT=preload(ROOT+"groom/iris.png")

static func eye(variant: int) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=EYE_SHADER
	mat.set_shader_parameter("portrait_eye",EYE_PAINT)
	var dye: Color=IRIS[posmod(variant,IRIS.size())]
	mat.set_shader_parameter("iris_dye",Vector3(dye.r,dye.g,dye.b))
	return mat

static func groom_paint_name(style: String,sex: String) -> String:
	if not style.begins_with("fitted/"):return style
	var cut:=style.get_file().trim_suffix("_"+sex)
	if cut=="mh_beard_goatee":cut="mh_beard_viking"
	elif cut=="mh_moustache":cut="mh_moustache_viking"
	return cut+"_albedo"

static func hair(source: BaseMaterial3D,dye: Color,brow: bool,young: bool,chart: String) -> Material:
	var name:=chart
	if name.is_empty() and source.albedo_texture!=null:
		name=source.albedo_texture.resource_path.get_file().get_basename().trim_suffix("_hair")
	var path:=ROOT+"groom/"+name+".png"
	if name.is_empty() or not ResourceLoader.exists(path):
		var fallback: BaseMaterial3D=source.duplicate()
		fallback.albedo_color=dye
		return fallback
	var mat:=ShaderMaterial.new()
	var cards:=brow or source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.shader=CARD_SHADER if cards else HAIR_SHADER
	mat.set_shader_parameter("locks",load(path))
	mat.set_shader_parameter("hair_dye",Vector3(dye.r,dye.g,dye.b))
	if cards:
		var threshold:=maxf(.015,source.alpha_scissor_threshold)
		if brow:threshold=.52 if young else .28
		mat.set_shader_parameter("cut_alpha",threshold)
	mat.set_shader_parameter("brow",brow)
	return mat

const MARKERS:={
	"human_far_0":preload(ROOT+"illustrated_human_far.webp"),"spearman_v262_0":preload(ROOT+"illustrated_spearman_v262.webp"),
	"axeman_v262_0":preload(ROOT+"illustrated_axeman_v262.webp"),"slinger_v262_0":preload(ROOT+"illustrated_slinger_v262.webp")
}
# Roughness, metallic, specular and painted height in metres. Mail keeps
# dark gaps between links while broad bronze surfaces take a wider highlight.
const FINISH:={
	"cloth":Vector4(.94,0.,.18,.0025), "linen":Vector4(.87,0.,.23,.0016),
	"fur":Vector4(.99,0.,.10,.0065), "leather":Vector4(.74,0.,.33,.0030),
	"bronze":Vector4(.50,.44,.55,.0021), "iron":Vector4(.62,.42,.49,.0028),
	"mail":Vector4(.69,.46,.54,.0042)
}
static var marker_materials: Dictionary={}

static func garment(name: String,pattern: Texture2D,height: Texture2D,tint: Color,variant: int) -> ShaderMaterial:
	var family:="cloth"
	if name in ["fur","fur_light"]:family="fur"
	elif name in ["leather","boot","shoe","pteruges","pelte","aspis","shield_round"]:family="leather"
	elif name in ["iron","mail","bronze","bronze_armor","bronze_disc","spiral"]:family="metal"
	var material:=ShaderMaterial.new()
	material.shader=CLOTH_SHADER
	material.set_shader_parameter("pigment",SWATCHES[family])
	material.set_shader_parameter("pattern",pattern)
	material.set_shader_parameter("pattern_height",height)
	material.set_shader_parameter("dye",tint)
	material.set_shader_parameter("offset",Vector2(variant*0.31,variant*0.19))
	material.set_shader_parameter("brush_scale",2.1 if family=="fur" else 1.35)
	var finish:=family
	if family=="metal":finish=name if name in ["iron","mail"] else "bronze"
	elif name in ["linen","linen_hem"]:finish="linen"
	material.set_shader_parameter("finish",FINISH[finish])
	material.set_shader_parameter("pattern_weight",0.68 if name in ["trim","linen_hem","wool_hem","mail","aspis","shield_round"] else 0.22)
	return material

static func paint_marker(node: Node,scene_key: String="") -> void:
	if not node.scene_file_path.is_empty():
		scene_key=node.scene_file_path.get_file().get_basename()+"_0"
	if node is MeshInstance3D and node.mesh!=null:
		for surface in node.mesh.get_surface_count():
			var original: Material=node.get_active_material(surface)
			if not original is BaseMaterial3D or original.albedo_texture==null:continue
			var original_name: String=original.albedo_texture.resource_path.get_file().get_basename()
			if not MARKERS.has(original_name) and original.albedo_texture.resource_path.begins_with("res://assets/hd_embedded/"):
				original_name=scene_key
			if not MARKERS.has(original_name):continue
			if not marker_materials.has(original):
				var copy: BaseMaterial3D=original.duplicate()
				copy.albedo_texture=MARKERS[original_name]
				copy.heightmap_texture=null
				copy.heightmap_enabled=false
				Relief.bind(copy,ROOT+original_name.trim_suffix("_0")+".webp")
				copy.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
				copy.roughness=0.93
				marker_materials[original]=copy
			node.set_surface_override_material(surface,marker_materials[original])
	for child in node.get_children():paint_marker(child,scene_key)
