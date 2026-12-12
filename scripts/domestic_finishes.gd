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
static func ground(plan:Dictionary,variant:int)->StandardMaterial3D:
	var climate:=str(plan.get("regionalArchitectureV1",{}).get("climate","temperate"))
	var village:bool=plan.get("yardSetting")=="village"
	var green:=climate!="dry" and (village or climate in ["wet","monsoon"] or variant%3==0)
	var i:=posmod(variant,8)
	var tag:=("grass" if green else "packed")+str(i)
	if cache.has(tag):return cache[tag]
	var mat:=StandardMaterial3D.new()
	mat.resource_name=tag
	mat.albedo_texture=HERBAGE if green else TRAMPLED
	mat.albedo_color=Color(TINTS[i],.67 if green else .57)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.roughness=1.
	mat.metallic_specular=.11
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.uv1_scale=Vector3(.456,.456,1.)
	mat.uv1_offset=Vector3(.25,.37,0.)*i
	cache[tag]=mat
	return mat
