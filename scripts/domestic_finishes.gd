extends RefCounted

# Tile size is in model metres. The baked colour maps already include brush
# grain and mortar, so a distant street needs no additional height pass.
const MAPS:={
	"adobe":preload("res://assets/domestic/adobe.png"),
	"fieldstone":preload("res://assets/domestic/fieldstone.png"),
	"limewash":preload("res://assets/domestic/limewash.png"),
	"osier":preload("res://assets/domestic/osier.png"),
	"kilim":preload("res://assets/domestic/kilim.png"),
	"cedar":preload("res://assets/domestic/cedar.png")
}
const SCALES:={"adobe":.44,"fieldstone":.53,"limewash":.49,"osier":.7,"cedar":.62}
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
