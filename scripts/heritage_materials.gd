extends RefCounted
## Baked coverings for the heritage houses: colour, normals and a packed
## surface map (height, roughness, shade) at 1024 pixels a metre. The maps come
## from modelled straw, tiles and stones; see tools/heritage/bake_coverings.py.
const Aside=preload("res://scripts/aside.gd")
const FOLDER:="res://assets/heritage/"
const Depths=preload("res://assets/heritage/surfaces.json")
const SURFACE=preload("res://scripts/heritage_surface.gdshader")
## Metres covered by one repeat of the map.
const REPEAT:={"wattle":1.,"lattice":.5,"signs":1.,"paint":1.,"iron":1.,"leaf":1.}
const TWO_SIDED:=["cloth","hide","rawhide","lattice"]
const COVER:=["thatch","oldreed","turf","bark","claytile","romantile","shingle","slate","stoneslab"]
const WOOD:=["timber","paletimber","boards","wattle"]
const LIME:=["limewash","daub","mudplaster","claydeck","mudbrick"]
## How the upper covering of a wall ends above the lower one: metres below and above the
## border, then those over which the coat closes, its long wander, its ragged edge, the share
## of the stones' height it has to climb, and its thickness at the edge. "patch" is a hole in
## the upper covering, measured from its rim. "foot" and "patch" lie on a finished wall and
## dip behind its face where the upper covering is whole again.
const SEAMS:={
	"coat":[-.22,.25,.20,.50,.20,1.,.012],
	"fine":[-.16,.18,.17,.22,.30,.9,.007],
	"bed":[-.10,.06,.10,.30,.40,1.,.006],
	"haunch":[-.10,.11,.10,.30,.40,1.,.006],
	"skirt":[-.34,.26,.20,1.15,.62,.8,.016],
	"foot":[-.18,.17,.16,.42,.22,1.,.012],
	"cove":[-.05,.13,.07,.36,.34,.6,.005],
	"patch":[-9.,9.,.11,0.,.62,.75,.014],
}
## The covering of a stone that has been modelled: no second, traced relief on its face.
const SOLID:="solid:"
static var cache:={}
static var open_shader:Shader
static var seam_shaders:={}

static func density(name:String)->float:
	return 1. if name.begins_with("seam:") else 1./float(REPEAT.get(name.trim_prefix(SOLID),2.))

## Name of the covering for a strip where `upper` runs out over `lower`. A solid one belongs
## to modelled stones, which need no traced relief.
static func seam(lower:String,upper:String,kind:String,solid:=false)->String:
	return "seam:%s:%s:%s:%d"%[lower,upper,kind,int(solid)]

static func joined(name:String)->ShaderMaterial:
	var part:=name.split(":")
	var kind:Array=SEAMS[part[3]]
	var mat:=covering(part[1])
	var flag:="#define SEAM\n"+("#define RADIAL\n" if part[3]=="patch" else "")
	if not seam_shaders.has(flag):
		var shader:=Shader.new()
		shader.code=SURFACE.code.replace("shader_type spatial;","shader_type spatial;\n"+flag)
		seam_shaders[flag]=shader
	var shown:=covering(part[2])
	mat.shader=seam_shaders[flag]
	# A shader without the old name forgets nothing: the parameters stay by name.
	for pair:Array in [["upper_albedo","albedo_map"],["upper_normal","normal_map"],["upper_surface","surface_map"],["upper_grain","grain"],["upper_normal_depth","normal_depth"]]:
		mat.set_shader_parameter(pair[0],shown.get_shader_parameter(pair[1]))
	mat.set_shader_parameter("repeats",Vector2(density(part[1]),density(part[2])))
	mat.set_shader_parameter("reach",Vector2(kind[0],kind[1]))
	mat.set_shader_parameter("border",Vector4(kind[2],kind[3],kind[4],kind[5]))
	mat.set_shader_parameter("lip",kind[6])
	if part[4]=="1":mat.set_shader_parameter("relief",0.)
	return mat

static func surface(name:String)->Material:
	Aside.breathe()
	if cache.has(name):return cache[name]
	if name.begins_with(SOLID):
		var bare:=covering(name.trim_prefix(SOLID))
		bare.set_shader_parameter("relief",0.)
		bare.resource_name="heritage_"+name
		cache[name]=bare
		return bare
	var made:Material=joined(name) if name.begins_with("seam:") else plain(name) if name in ["paint","signs","iron","leaf"] else covering(name)
	made.resource_name="heritage_"+name
	cache[name]=made
	return made

static func covering(name:String)->ShaderMaterial:
	Aside.breathe()
	var mat:=ShaderMaterial.new()
	mat.shader=SURFACE
	if name in TWO_SIDED:
		if open_shader==null:
			open_shader=Shader.new()
			open_shader.code=SURFACE.code.replace("render_mode diffuse_burley","render_mode cull_disabled, diffuse_burley")
		mat.shader=open_shader
	mat.set_shader_parameter("albedo_map",load(FOLDER+name+".webp"))
	Aside.breathe()
	mat.set_shader_parameter("normal_map",load(FOLDER+name+"_normal.webp"))
	Aside.breathe()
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
