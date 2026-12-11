@tool
extends RefCounted

const MANIFEST:="res://assets/hd_height_manifest.json"
static var surfaces: Dictionary={}
static var scanned:=false

static func baked() -> bool:
	if not scanned:
		scanned=true
		var text:=FileAccess.get_file_as_string(MANIFEST) if FileAccess.file_exists(MANIFEST) else ""
		var data: Variant=JSON.parse_string(text) if not text.is_empty() else null
		if data is Dictionary:surfaces=data
	return not surfaces.is_empty()

static func height_for(texture: Texture2D,previous_path: String="") -> Texture2D:
	if texture==null or not baked():return null
	var keys: Array=surfaces.get(texture.resource_path,surfaces.get(previous_path,[]))
	return load(keys[0]) as Texture2D if not keys.is_empty() else null

static func bind(material: BaseMaterial3D,previous_path: String="") -> void:
	if material.albedo_texture==null or material.heightmap_texture!=null or not baked():return
	var keys: Array=surfaces.get(material.albedo_texture.resource_path,surfaces.get(previous_path,[]))
	if keys.is_empty():return
	material.heightmap_texture=load(keys[0])
	material.heightmap_enabled=material.heightmap_texture!=null and not material.uv1_triplanar and material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	material.heightmap_scale=0.8
	material.heightmap_deep_parallax=false
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if material.normal_texture==null and not String(keys[1]).is_empty():
		material.normal_texture=load(keys[1])
		material.normal_enabled=material.normal_texture!=null
		material.normal_scale=0.48

static func bind_shader(material: ShaderMaterial,texture: Texture2D,parameter: StringName,previous_path: String="") -> void:
	var depth:=height_for(texture,previous_path)
	if depth!=null:
		material.set_shader_parameter(parameter,depth)
		material.set_shader_parameter("has_detail_height",true)
