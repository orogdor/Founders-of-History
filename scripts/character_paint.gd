extends RefCounted

const ROOT:="res://assets/painted/people/"
const Relief=preload("res://scripts/hd_texture_relief.gd")
const SKIN_SHADER=preload("res://scripts/painted_skin.gdshader")
const CLOTH_SHADER=preload("res://scripts/character_cloth.gdshader")
const SWATCHES:={
	"fur":preload(ROOT+"fur.webp"),"leather":preload(ROOT+"leather.webp"),
	"cloth":preload(ROOT+"cloth.webp"),"metal":preload(ROOT+"metal.webp")
}
const SKIN:={"male":preload(ROOT+"skin_male.webp"),"female":preload(ROOT+"skin_female.webp")}
const MARKERS:={
	"human_far_0":preload(ROOT+"human_far.webp"),"spearman_v262_0":preload(ROOT+"spearman_v262.webp"),
	"axeman_v262_0":preload(ROOT+"axeman_v262.webp"),"slinger_v262_0":preload(ROOT+"slinger_v262.webp")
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
				Relief.bind(copy)
				copy.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
				copy.roughness=0.93
				marker_materials[original]=copy
			node.set_surface_override_material(surface,marker_materials[original])
	for child in node.get_children():paint_marker(child,scene_key)
