extends RefCounted
## Baked coverings for the heritage houses: colour, normals and a packed
## surface map (height, roughness, shade) at 1024 pixels a metre. The maps come
## from modelled straw, tiles and stones; see tools/heritage/bake_coverings.py.
const FOLDER:="res://assets/heritage/"
const Depths=preload("res://assets/heritage/surfaces.json")
const SURFACE=preload("res://scripts/heritage_surface.gdshader")
## Metres covered by one repeat of the map.
const REPEAT:={"wattle":1.,"lattice":.5,"signs":1.,"paint":1.,"iron":1.,"leaf":1.}
const TWO_SIDED:=["cloth","hide","lattice"]
const COVER:=["thatch","oldreed","turf","bark","claytile","romantile","shingle","slate","stoneslab"]
const WOOD:=["timber","paletimber","boards","wattle"]
const LIME:=["limewash","daub","mudplaster","claydeck","mudbrick"]
static var cache:={}
static var open_shader:Shader

static func density(name:String)->float:
	return 1./float(REPEAT.get(name,2.))

static func surface(name:String)->Material:
	if cache.has(name):return cache[name]
	var made:Material=plain(name) if name in ["paint","signs","iron","leaf"] else covering(name)
	made.resource_name="heritage_"+name
	cache[name]=made
	return made

static func covering(name:String)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=SURFACE
	if name in TWO_SIDED:
		if open_shader==null:
			open_shader=Shader.new()
			open_shader.code=SURFACE.code.replace("render_mode diffuse_burley","render_mode cull_disabled, diffuse_burley")
		mat.shader=open_shader
	mat.set_shader_parameter("albedo_map",load(FOLDER+name+".webp"))
	mat.set_shader_parameter("normal_map",load(FOLDER+name+"_normal.webp"))
	mat.set_shader_parameter("surface_map",load(FOLDER+name+"_surface.webp"))
	mat.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
	# Straw is deep; tracing its full pile would tear the eaves.
	mat.set_shader_parameter("relief",minf(.028,float(Depths.data.get(name,.0))*density(name)) if name not in ["cloth","lattice"] else 0.)
	mat.set_shader_parameter("roof",name in COVER)
	mat.set_shader_parameter("normal_depth",.7 if name in ["rubble","fieldstone","ashlar","mudbrick"] else 1.)
	mat.set_shader_parameter("growth",.18 if name=="claydeck" else 1.)
	mat.set_shader_parameter("grain",1 if name in WOOD else 2 if name in LIME else 0)
	mat.set_shader_parameter("gloss",.5 if name=="lattice" else .26 if name=="slate" else .16)
	return mat

static func plain(name:String)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.9
	mat.metallic_specular=.16
	match name:
		"signs":
			mat.albedo_texture=load(FOLDER+"signs.webp")
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"iron":
			mat.roughness=.56
			mat.metallic=.55
			mat.metallic_specular=.42
		"leaf":
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			mat.roughness=.62
			mat.backlight_enabled=true
			mat.backlight=Color(.16,.20,.05)
	return mat
