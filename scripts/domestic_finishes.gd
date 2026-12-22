extends RefCounted

# Tile size is in model metres. The baked colour maps already include brush
# grain and mortar, so a distant street needs no additional height pass.
const TRAMPLED=preload("res://assets/domestic/trampled.png")
const HERBAGE=preload("res://assets/domestic/herbage.png")
const MAPS:={
	"terracotta":preload("res://assets/domestic/terracotta.png"),
	"adobe":preload("res://assets/domestic/adobe.png"),
	"fieldstone":preload("res://assets/domestic/fieldstone.png"),
	"limewash":preload("res://assets/domestic/limewash.png"),
	"osier":preload("res://assets/domestic/osier.png"),
	"kilim":preload("res://assets/domestic/kilim.png"),
	"cedar":preload("res://assets/domestic/cedar.png")
}
const SCALES:={"terracotta":.54,"adobe":.44,"fieldstone":.53,"limewash":.49,"osier":.7,"cedar":.62}
const TINTS:=["fff4de","fffef6","edd8bc","f8ecd5","f2dcbd","f6e5d4","ffefcc","f3ede0"]
static var cache:={}

static func surface(key:String,variant:int)->StandardMaterial3D:
	var i:=posmod(variant,TINTS.size())
	var tag:=key+str(i)
	if cache.has(tag):return cache[tag]
	var mat:=StandardMaterial3D.new()
	mat.resource_name=tag
	mat.albedo_texture=MAPS[key]
	mat.albedo_color=Color(TINTS[i])
	mat.roughness=.94
	mat.metallic_specular=.13
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if key!="kilim":
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3.ONE*float(SCALES[key])
		mat.uv1_offset=Vector3(.32,.23,.47)*i
	cache[tag]=mat
	return mat

# Shared, alpha-blended ground follows the original triangulation. No planes
# reach beyond the legal title or across the street between two gardens.
static func ground(plan:Dictionary,variant:int)->ShaderMaterial:
	var climate:=str(plan.get("regionalArchitectureV1",{}).get("climate","temperate"))
	var village:bool=plan.get("yardSetting")=="village"
	var green:=climate!="dry" and (village or climate in ["wet","monsoon"] or variant%3==0)
	var i:=posmod(variant,8)
	var tag:=("grass" if green else "packed")+str(i)
	if cache.has(tag):return cache[tag]
	var mat:=ShaderMaterial.new()
	mat.resource_name=tag
	mat.shader=preload("res://scripts/house_domestic_soil.gdshader")
	mat.set_shader_parameter("painted_yard",true)
	preload("res://scripts/ground_layers.gd").bind(mat)
	mat.set_shader_parameter("bed_layer",0. if green else 2.)
	mat.set_shader_parameter("earth",HERBAGE if green else TRAMPLED)
	mat.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
	mat.set_shader_parameter("soil",Color(TINTS[i],.67 if green else .57))
	mat.set_shader_parameter("tile_offset",Vector2(.25,.37)*i)
	cache[tag]=mat
	return mat
