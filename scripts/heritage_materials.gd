extends RefCounted
## Baked coverings for the heritage houses. The maps come from modelled straw,
## tiles and stones; see tools/heritage/bake_coverings.py.
const FOLDER:="res://assets/heritage/"
## Metres covered by one repeat of the map.
const REPEAT:={"wattle":1.,"lattice":.5,"signs":1.,"paint":1.}
const TWO_SIDED:=["cloth","hide","lattice"]
static var cache:={}

static func density(name:String)->float:
	return 1./float(REPEAT.get(name,2.))

static func surface(name:String)->Material:
	if cache.has(name):return cache[name]
	var mat:=StandardMaterial3D.new()
	mat.resource_name="heritage_"+name
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.93
	mat.metallic_specular=.16
	if name!="paint":
		mat.albedo_texture=load(FOLDER+name+".webp")
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if name not in ["paint","signs"]:
		mat.normal_enabled=true
		mat.normal_texture=load(FOLDER+name+"_normal.webp")
		mat.normal_scale=.85
	if name in TWO_SIDED:mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	match name:
		"lattice":
			mat.roughness=.32
			mat.metallic_specular=.55
		"slate":mat.roughness=.72
		"cloth":mat.normal_scale=.5
	cache[name]=mat
	return mat
