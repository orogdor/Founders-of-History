extends RefCounted
## Close-view hands and sleeves. All the needlework, bindings, finger joints
## and rivets on a part share one surface. Distances and the UVs are in metres.
## Meshes are immutable and shared across changes of gear.
const Attire=preload("res://scripts/attire.gd")
const CORD:=Color("c49a61")
const THREAD:=Color("b89568")
const BROWN:=Color("70432d")
const UMBER:=Color("38251e")
const RUSSET:=Color("a05a36")
const BRASS:=Color("c6924a")
const STEEL:=Color("acb8bf")
const NIGHT:=Color("39444d")
const WOOL:=Color("315076")
const SKIN:=Color("b78d70")
const SKIN_LAYER:=16
const ARMOURS=preload("res://scripts/player_items.gd").BODY
# Reverse Z places the near plane at z=w on both Vulkan and OpenGL.
# Compress the projected depth of camera meshes only. This preserves
# internal occlusion at walls without drawing a second scene or changing
# the world's near plane, the launched arrows or any other character.
const CAMERA_DEPTH:=.59
const CAMERA_VERTEX:="""
    POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
    POSITION.z = mix(POSITION.z,POSITION.w,uCameraDepth);
"""
const PLAIN:="""
shader_type spatial;
render_mode cull_disabled;
uniform float uCameraDepth;
uniform vec4 tint : source_color;
uniform bool painted;
uniform bool glow;
uniform float metal;
void vertex() {
""" + CAMERA_VERTEX + """
}
void fragment() {
    ALBEDO = painted ? COLOR.rgb : tint.rgb;
    METALLIC = metal;
    ROUGHNESS = metal > .2 ? .38 : .82;
    if (glow) EMISSION = vec3(3.2,1.05,.28);
}
"""
const SURFACE:="""
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2DArray surface_maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_maps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float uCameraDepth;
varying flat int layer;
void vertex() {
""" + CAMERA_VERTEX + """
    layer = int(round(COLOR.a * 16.));
}
void fragment() {
    bool skin = layer == 16;
    bool metal = layer == 7;
    bool iron = metal || layer == 6;
    float tile = iron ? (metal ? 0.30 : 0.128) : (layer == 8 ? 0.43 : 0.16);
    vec3 address = vec3(UV / tile, skin ? 3. : float(layer));
    vec3 m = texture(surface_maps, address).rgb;
    float grain = mix(m.r, 0.5, skin ? 0.69 : 0.05);
    vec3 tint = pow(COLOR.rgb, vec3(1.86)) * (0.50 + grain);
    if (metal) {
        tint *= 1.18;
        tint *= 1.0 - 0.30 * smoothstep(0.52,0.88,m.b);
    }
    ALBEDO = tint;
    ROUGHNESS = skin ? .65 : clamp(m.g, metal ? .20 : .35, metal ? .54 : .94);
    METALLIC = iron ? (metal ? .65 : step(m.g,.62) * .46) : 0.;
    SPECULAR = iron ? 0.56 : 0.29;
    NORMAL_MAP = texture(normal_maps,address).rgb;
    NORMAL_MAP_DEPTH = skin ? .25 : .85;
    AO = .68 + .32 * grain;
}
"""
static var _plain: Shader
static var _surface: ShaderMaterial
static var _parts: Dictionary={}
var _points:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _colours:=PackedColorArray()
var _uv:=PackedVector2Array()
var _tangents:=PackedFloat32Array()
var _triangles:=PackedInt32Array()

## Never modify a shared shader material. The world, detached arrow and
## inventory portrait may be using the same mesh in the very same frame.
static func camera_material(source: Material) -> Material:
	var surface: ShaderMaterial
	if source is ShaderMaterial and source.shader==Attire.SHADER:
		surface=source.duplicate()
	elif source is StandardMaterial3D:
		if _plain==null:
			_plain=Shader.new()
			_plain.code=PLAIN
		surface=ShaderMaterial.new()
		surface.shader=_plain
		surface.set_shader_parameter("tint",source.albedo_color)
		surface.set_shader_parameter("painted",source.vertex_color_use_as_albedo)
		surface.set_shader_parameter("glow",source.emission_enabled)
		surface.set_shader_parameter("metal",source.metallic)
	else:return source
	surface.set_shader_parameter("uCameraDepth",CAMERA_DEPTH)
	return surface

func _vertex(pos: Vector3,n: Vector3,t: Vector3,uv: Vector2,colour: Color) -> void:
	_points.append(pos)
	_normals.append(n)
	_colours.append(colour)
	_uv.append(uv)
	_tangents.append(t.x)
	_tangents.append(t.y)
	_tangents.append(t.z)
	_tangents.append(1.)

## Sweep an ellipse along a centreline. Carry forward the local axis so
## knuckles and the thread around a shaft do not twist at sharp curves.
func _tube(points: Array,radii: Array,dye: Color,layer: int,flat:=1.,segments:=14,axis:=Vector3.RIGHT) -> void:
	var start:=_points.size()
	var along:=0.
	var circumference:=float(radii[radii.size() >> 1])*TAU
	dye.a=layer/16.
	for i in points.size():
		var a:=maxi(0,i-1)
		var b:=mini(points.size()-1,i+1)
		var center: Vector3=points[i]
		var step: Vector3=points[b]-points[a]
		var direction:=step.normalized()
		if absf(axis.dot(direction))>.96:axis=Vector3.UP if absf(direction.y)<.85 else Vector3.FORWARD
		axis=axis.slide(direction).normalized()
		var second:=direction.cross(axis)
		var slope: float=(radii[b]-radii[a])/maxf(.0001,step.length())
		if i>0:along+=center.distance_to(points[i-1])
		for j in segments+1:
			var u:=float(j)/segments
			var x:=cos(TAU*u)
			var y:=sin(TAU*u)
			var n: Vector3=(axis*x+second*(y/flat)-direction*slope).normalized()
			var tangent: Vector3=(second*(x*flat)-axis*y).normalized()
			_vertex(center+(axis*x+second*(y*flat))*float(radii[i]),n,tangent,Vector2(u*circumference,along),dye)
			if i>0 and j>0:
				var p:=_points.size()-1
				var q:=p-segments-1
				_triangles.append_array([q-1,p-1,q,q,p-1,p])
	# Flat ends on closed pieces. Sections ending in a tiny radius are
	# already rounded off.
	for tip in [0,points.size()-1]:
		if float(radii[tip])<.0004:continue
		var edge: int=start+int(tip)*(segments+1)
		for j in range(1,segments-1):
			if tip==0:_triangles.append_array([edge,edge+j,edge+j+1])
			else:_triangles.append_array([edge,edge+j+1,edge+j])

func _band(a: float,b: float,r1: float,r2: float,dye: Color,layer: int,flat:=1.) -> void:
	# Hand-rolled hems catch light at a grazing angle.
	var lift:=minf(.0015,(b-a)*.22)
	_tube([Vector3.BACK*a,Vector3.BACK*(a+lift),Vector3.BACK*(b-lift),Vector3.BACK*b],
		[r1-lift,r1,r2,r2-lift],dye,layer,flat,24)

func _cord(points: Array,r: float,dye: Color,layer:=0) -> void:
	var widths: Array=[]
	widths.resize(points.size())
	widths.fill(r)
	_tube(points,widths,dye,layer,1.,7)

func _stud(pos: Vector3,direction: Vector3,r: float,dye: Color,layer:=7) -> void:
	var d:=r*direction
	_tube([pos-.4*d,pos,pos+.36*d,pos+.52*d],[r*.86,r,r*.75,.0001],dye,layer,1.,10)

func _finish(key: String) -> ArrayMesh:
	if _surface==null:
		var shader:=Shader.new()
		shader.code=SURFACE
		_surface=ShaderMaterial.new()
		_surface.shader=shader
		_surface.set_shader_parameter("uCameraDepth",CAMERA_DEPTH)
		Attire.maps(_surface)
	var data: Array=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_points
	data[Mesh.ARRAY_NORMAL]=_normals
	data[Mesh.ARRAY_TANGENT]=_tangents
	data[Mesh.ARRAY_COLOR]=_colours
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_triangles
	var mesh:=ArrayMesh.new()
	mesh.resource_name=key
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,_surface)
	_parts[key]=mesh
	return mesh

## Origin on the grip. The four fingers wind round Y, thumb above,
## wrist towards Z. The bow hand pinches the nock rather than a shaft.
static func fist(gloved: bool,grip: String,left:=false) -> ArrayMesh:
	var key:="Palm_%s_%s_%s"%[gloved,grip,left]
	if _parts.has(key):return _parts[key]
	var b:=new()
	b._fingers(gloved,grip)
	if left:b._mirror()
	return b._finish(key)

func _mirror() -> void:
	# Mirroring an instance transform reverses normal maps in some renderers.
	for i in _points.size():
		_points[i].x*=-1.
		_normals[i].x*=-1.
		_tangents[i*4]*=-1.
		_tangents[i*4+3]*=-1.
	for i in range(0,_triangles.size(),3):
		var tmp:=_triangles[i]
		_triangles[i]=_triangles[i+1]
		_triangles[i+1]=tmp

func _fingers(gloved: bool,grip: String) -> void:
	var leather:=Color("68452f")
	var tint:=leather if gloved else SKIN
	var layer:=3 if gloved else SKIN_LAYER
	var radius:=.018
	match grip:
		"empty","nock":radius=.008
		"stock":radius=.026
	var offset:=radius-.018
	var wrist:=Vector3(.014,-.011,.078)
	_tube([Vector3(.027+offset,.001,-.017),Vector3(.027+offset,.002,-.006),Vector3(.025+offset,.001,.012),
		Vector3(.018+offset*.40,-.003,.036),Vector3(.014,-.009,.059),wrist,wrist+Vector3.BACK*.028],
		[.009,.021,.022,.027,.026,.025,.0001],tint,layer,1.66,18)
	for i in 4:
		var y:=.034-.022*i
		var r:=float([.011,.0118,.011,.0096][i])
		var z:=.005 if i==3 else 0.
		var spread:=.012 if grip=="nock" and i<2 else 0.
		var tip:=Vector3(-radius*.50,y-.004,radius+.005)
		var f:=[Vector3(radius+.013,y,.02),Vector3(radius+.015,y,.003),
			Vector3(radius+.012,y,-.014-z),Vector3(radius+.004,y,-radius-.005-z),
			Vector3(.001,y,-radius-.009-z-spread),Vector3(-radius*.83,y-.002,-radius-.006-spread),
			Vector3(-radius-.009,y-.003,-.006),Vector3(-radius-.009,y-.004,.007),tip,tip+Vector3.RIGHT*.006]
		var shade:=tint.darkened(i*.035)
		_tube(f,[r*.7,r*1.1,r*1.18,r*1.06,r,r*1.11,r*.93,r*.97,r*.78,.0001],shade,layer,1.,12,Vector3.UP)
		if gloved:
			_cord([f[1]+Vector3.RIGHT*.012,f[2]+Vector3.RIGHT*.012,f[3]+Vector3.FORWARD*.011],.00095,BROWN,3)
		elif i<3:
			var wrinkle: Vector3=f[5]+Vector3(-.007,.001,-.003)
			_cord([wrinkle,wrinkle+Vector3(-.002,-.004,.003)],.00058,SKIN.darkened(.17),SKIN_LAYER)
	# Opposing thumb, padded base and a curved thumbnail.
	var thumb:=[Vector3(.018,.009,.057),Vector3(.006,.019,.049),Vector3(-.008,.03,.044),
		Vector3(-.022,.038,.032),Vector3(-.031,.037,.021),Vector3(-.036,.032,.006),
		Vector3(-.035,.029,-.006),Vector3(-.032,.029,-.011)]
	_tube(thumb,[.016,.025,.021,.016,.014,.014,.0105,.0001],tint.lightened(.025),layer,1.,14,Vector3.UP)
	if gloved:
		_cord([Vector3(-.010,.042,.052),Vector3(-.028,.051,.035),Vector3(-.041,.046,.023),
			Vector3(-.047,.038,.006),Vector3(-.044,.035,-.005)],.0012,Color("ae754b"),3)
	else:
		_tube([Vector3(-.046,.036,.012),Vector3(-.048,.036,.008),Vector3(-.048,.033,.000),Vector3(-.045,.031,-.005)],
			[.002,.0077,.0074,.004],Color("c29376"),layer,.32,12,Vector3.UP)

static func sleeve(body: String) -> ArrayMesh:
	var tier:=ARMOURS.find(body)
	var key:="Sleeve_%d"%tier
	if _parts.has(key):return _parts[key]
	var b:=new()
	b._brace(tier)
	return b._finish(key)

## Wrappings for the stone-age hunter, metal or mail for soldiers, wool
## with piping for a line coat and dark webbing on modern kit.
func _brace(tier: int) -> void:
	var cloth:=WOOL if tier in [3,4,5] else Color("556048") if tier==6 else BROWN
	var plate:=tier in [1,3,4]
	var trim:=BRASS if plate or tier==5 else CORD if tier<3 else NIGHT
	var hide:=Color("483024") if tier<6 else Color("282921")
	_tube([Vector3.BACK*-.018,Vector3.BACK*-.004,Vector3.BACK*.028,Vector3.BACK*.12,Vector3.BACK*.23,Vector3.BACK*.38],
		[.0001,.027,.031,.035,.047,.055],SKIN if tier<3 else hide,SKIN_LAYER if tier<3 else 3,1.14,22)
	if tier<0:
		_band(.11,.38,.049,.068,cloth,1)
		for j in 3:_band(.105+j*.006,.111+j*.006,.05,.05,CORD,0)
		return
	_band(-.006,.019,.036,.038,hide,3,1.04)
	_band(-.004,.001,.038,.039,RUSSET if tier<3 else NIGHT,3,1.06)
	_band(.008,.20,.037,.054,hide,3)
	_band(.19,.38,.06,.073,cloth,1)
	_band(.18,.20,.059,.062,cloth.lightened(.08),1)
	if tier==0:
		for i in 6:
			var k:=i*.029
			_band(.012+k,.045+k,.040+k*.096,.043+k*.096,BROWN.lightened(.042*(i%3)),4)
		# Two winding cords, different pitches, visibly crossing on the hide.
		for sign_value in [-1.,1.]:
			var spiral: Array=[]
			for i in 82:
				var t:=float(i)/81.
				spiral.append(Vector3(cos(t*20.*sign_value),sin(t*20.*sign_value),0)*(.042+t*.016)+Vector3.BACK*(.016+.17*t))
			_cord(spiral,.0015,THREAD if sign_value>0 else CORD)
	elif plate:
		var metal:=Color("b67a46") if tier==1 else STEEL
		for i in 3:
			var k:=i*.052
			_band(.016+k,.074+k,.042+k*.103,.047+k*.103,metal.darkened(.06*i),7)
			_band(.018+k,.023+k,.0429+k*.103,.0433+k*.103,trim,7)
			for j in 10:
				var d:=Vector3(cos(j*TAU/10.),sin(j*TAU/10.),0.)
				_stud(d*(.043+k*.103)+Vector3.BACK*(.03+k),d,.0033,trim)
	elif tier==2:
		_band(.015,.194,.042,.059,STEEL,6)
		for j in 2:
			var k:=.132*j
			_band(.022+k,.045+k,.044+.1*k,.0465+.1*k,BROWN,3)
	elif tier>=5:
		for j in 4:
			var k:=.042*j
			_band(.014+k,.064+k,.044+k*.1,.047+k*.1,cloth.lightened(.02*(j%2)),1)
		_band(.029,.073,.047,.05,Color("983826") if tier==5 else NIGHT,1)
	for end in [0.,.163]:
		var radius: float=.0445+end*.103
		_band(.009+end,.020+end,radius,radius+.0008,hide,3)
		_band(.012+end,.016+end,radius+.0008,radius+.0013,trim,7 if plate else 0)

## A proper grip, the paired attaching straps, bindings and bronze pegs
## face the carrier on the inner surface of the shield.
static func shield_back(early: bool) -> ArrayMesh:
	var key:="Shield_grip_%s"%early
	if _parts.has(key):return _parts[key]
	var b:=new()
	var pegs:=CORD if early else BRASS
	var layer:=9 if early else 7
	b._cord([Vector3(0,-.116,-.097),Vector3(0,-.092,0),Vector3(0,.092,0),Vector3(0,.116,-.097)],.017,BROWN,8)
	for s in [-1.,1.]:
		var a:=Vector3(0,.117*s,-.102)
		b._cord([a+Vector3.LEFT*.108,a+Vector3.BACK*.008,a+Vector3.RIGHT*.108],.0145,BROWN,3)
		for x in [-.08,.08]:
			b._stud(a+Vector3(x,0,.013),Vector3.BACK,.008,pegs,layer)
		b._cord([a,a*.76+Vector3.BACK*.075],.021,UMBER,3)
	for i in 9:
		var y:=.007*i-.03
		b._tube([Vector3.UP*y,Vector3.UP*(y+.0062)],[.018,.0185],RUSSET,3)
	return b._finish(key)

## Stitching sits directly on the curved inner rim. Every fifth stitch
## gets the larger fixing. A boss shield gets a separate iron socket.
static func rim(shape: String) -> ArrayMesh:
	var key:="Inner_rim_"+shape
	if _parts.has(key):return _parts[key]
	var b:=new()
	var path: Array=[]
	if shape=="heater":
		# Tapered board with arched lower edges and a flat top.
		var profile: Array=[Vector2(0,-.39),Vector2(.108,-.29),Vector2(.205,-.17),Vector2(.25,-.06),
			Vector2(.27,.064),Vector2(.27,.275),Vector2(0,.275)]
		for i in range(5,-1,-1):profile.append(profile[i]*Vector2(-1,1))
		for i in profile.size()-1:
			for j in 6:
				var p: Vector2=profile[i].lerp(profile[i+1],float(j)/6.)
				path.append(Vector3(p.x,p.y,-.038+.047*pow(p.x/.28,2.)))
	else:
		for i in 80:
			var angle:=TAU*i/80.
			var x:=cos(angle)
			var y:=sin(angle)
			if shape=="hide":
				x*=.252*(1.+.90*y*y)
				path.append(Vector3(x,.506*y,-.035+.026*pow(x/.29,2.)))
			elif shape=="bronze":
				path.append(Vector3(x*.381,y*.381,.012))
			else:
				path.append(Vector3(x*.38,y*.38,.015))
	var early:=shape=="hide"
	var edge: Array=[]
	for i in path.size():
		var anchor: Vector3=path[i]
		var nearer:=anchor*Vector3(.89,.89,1.)
		nearer.z-=.006
		edge.append(nearer)
		var cord:=THREAD if early else BRASS
		if i%4==0:b._stud(anchor+Vector3.BACK*.012,Vector3.BACK,.009 if early else .012,cord,9 if early else 7)
		var after: Vector3=path[(i+1)%path.size()]
		after=anchor.lerp(after,.5)
		b._cord([nearer,anchor+Vector3.BACK*.014,after+Vector3.BACK*.012],.0025,cord)
	path.append(path[0])
	edge.append(edge[0])
	b._cord(path,.014,RUSSET if early else NIGHT if shape=="round" else BROWN,3)
	b._cord(edge,.0065,UMBER,3)
	if shape=="round":
		for sign_value in [-1.,1.]:
			b._cord([Vector3(.158*sign_value,-.3,0.),Vector3(.158*sign_value,0.,-.015),
				Vector3(.158*sign_value,.3,.0)],.017,UMBER,3)
			for y in [-.27,-.11,.11,.27]:b._stud(Vector3(.158*sign_value,y,.008),Vector3.BACK,.012,STEEL)
	return b._finish(key)

## The soldier's fixed crossbow has a bolt and drawn cord baked in.
## Keep its proportions here but separate the tiller, string and quarrel.
const NOCK:=Vector3(.357,.014,.137)
const GROOVE:=Vector3(0,.026,-.012)
static func crossbow() -> ArrayMesh:
	var key:="Windlass"
	if _parts.has(key):return _parts[key]
	var b:=new()
	var timber:=Color("99542b")
	var steel:=Color("6b7780")
	b._tube([Vector3(0,-.035,-.424),Vector3(0,-.032,-.397),Vector3(0,-.021,-.131),
		Vector3(0,-.009,-.064),Vector3(0,-.006,.115),Vector3(0,-.005,.273)],
		[.023,.024,.021,.022,.024,.021],timber,8,1.25,8)
	# Raised bone guides bordering the channel and a brass slotted nut.
	for direction in [-1.,1.]:
		var x: float=direction*.013
		b._cord([Vector3(x,.015,-.106),Vector3(x,.02,.061),Vector3(x,.018,.254)],.0024,CORD,9)
		b._cord([Vector3(x*1.6,-.004,-.163),Vector3(x*1.64,.003,-.065),Vector3(x*1.78,.004,.191)],.0022,BRASS,7)
		b._stud(Vector3(x*1.66,0,-.027),Vector3.RIGHT*direction,.007,BRASS)
		b._cord([Vector3(x,.009,-.031),Vector3(x,.031,-.032)],.006,BRASS,7)
	b._cord([Vector3(0,-.02,-.167),Vector3(0,-.069,-.102),Vector3(0,-.066,-.017),Vector3(0,-.02,.04)],.0055,steel,7)
	# Forged stirrup beyond the lashing at the nose of the tiller.
	b._cord([Vector3(-.017,-.004,.253),Vector3(-.059,-.003,.282),Vector3(-.059,-.003,.369),
		Vector3(-.05,-.003,.383),Vector3(.05,-.003,.383),Vector3(.059,-.003,.369),
		Vector3(.059,-.003,.282),Vector3(.017,-.004,.253)],.006,steel,7)
	# The steel limbs narrow towards both horn tips.
	var path: Array=[]
	var widths: Array=[]
	for i in 25:
		var t:=(i-12.)/12.
		path.append(Vector3(NOCK.x*t,.008,.25-(.25-NOCK.z)*t*t))
		widths.append(.019-.012*absf(t))
	b._tube(path,widths,steel,7,.54,12,Vector3.UP)
	for j in [0,5,17,22]:
		b._tube([path[j],path[j].lerp(path[j+1],.34)],[widths[j]+.0017,widths[j]+.0017],BRASS,7,.7,12,Vector3.UP)
	for i in 6:
		var x:=.028+.005*i
		b._cord([Vector3(-x,-.017,.222),Vector3(-x,.025,.237),Vector3(-x,.024,.264),Vector3(-x,-.016,.272)],.003,CORD)
		b._cord([Vector3(x,-.017,.222),Vector3(x,.025,.237),Vector3(x,.024,.264),Vector3(x,-.016,.272)],.003,CORD)
	return b._finish(key)

static func quarrel() -> ArrayMesh:
	var key:="Quarrel"
	if _parts.has(key):return _parts[key]
	var b:=new()
	b._band(.0,.309,.006,.006,CORD,8)
	b._tube([Vector3.BACK*.296,Vector3.BACK*.317,Vector3.BACK*.368],[.006,.012,.0001],STEEL,7,.64,4)
	for side in [-1.,1.]:
		b._tube([Vector3(side*.006,0,.012),Vector3(side*.011,0,.022),Vector3(side*.006,0,.074)],
			[.002,.007,.0008],RUSSET if side>0. else THREAD,0,.22,6)
	return b._finish(key)

## First-person finish for the long guns. The distant arsenal meshes are
## deliberately simple. Up close the shooter sees the lock, stock and sights.
static func firearm(id: String,length: float) -> ArrayMesh:
	var key:="Lockwork_"+id
	if _parts.has(key):return _parts[key]
	var b:=new()
	var old:=id=="musket"
	var modern:=id=="carbine"
	var stock:=Color("42493b") if modern else Color("895434")
	var trim:=BRASS if old else NIGHT if modern else STEEL
	var base:=3 if modern else 8
	b._band(-.032,length,.018,.012,NIGHT,7)
	b._band(length-.024,length,.015,.015,trim,7)
	var butt:=[Vector3(-.163,-.196,-.419),Vector3(-.126,-.142,-.315),Vector3(-.064,-.074,-.20),
		Vector3(-.015,-.037,-.102),Vector3(0,-.021,-.024),Vector3(0,-.02,.108),Vector3(0,-.022,length*.75)]
	b._tube(butt,[.031,.033,.031,.023,.022,.021,.015],stock,base,1.37,16)
	b._band(-.058,.151,.025,.022,NIGHT.lightened(.08),7)
	for z in [-.05,.003,.141,.205,length*.6]:
		var radius:=.025 if z<.15 else .019
		b._band(z,z+.009,radius+.001,radius,trim,7)
	# Interrupted rear notch and contrasting foresight.
	for s in [-1.,1.]:
		b._cord([Vector3(s*.020,.012,.07),Vector3(s*.014,.031,.068),Vector3(s*.008,.031,.067)],.0045,NIGHT,7)
		b._stud(Vector3(s*.024,0,.03),Vector3.RIGHT*s,.004,trim)
	b._cord([Vector3(0,.01,length-.052),Vector3(0,.039,length-.052)],.0026,NIGHT,7)
	b._stud(Vector3(0,.039,length-.052),Vector3.FORWARD,.0036,BRASS)
	b._cord([Vector3(0,-.027,-.03),Vector3(0,-.071,-.001),
		Vector3(0,-.069,.048),Vector3(0,-.033,.059)],.005,trim,7)
	if old:
		b._cord([Vector3(-.023,-.01,-.035),Vector3(-.029,.025,-.056),
			Vector3(-.029,.043,-.021),Vector3(-.029,.035,.01)],.0055,BRASS,7)
		b._stud(Vector3(-.029,0,-.033),Vector3.LEFT,.009,BRASS)
		b._cord([Vector3(0,-.039,.088),Vector3(0,-.038,length*.8)],.0055,STEEL,7)
	elif modern:
		b._tube([Vector3(0,-.012,.12),Vector3(0,-.109,.12),Vector3(0,-.145,.128)],
			[.021,.021,.023],NIGHT,7,1.86,8)
		for j in 10:
			var z:=.16+.023*j
			b._band(z,z+.015,.021,.021,NIGHT,7)
	else:
		b._cord([Vector3(-.016,0,.012),Vector3(-.057,-.014,.012)],.006,STEEL,7)
		b._stud(Vector3(-.058,-.014,.012),Vector3.LEFT,.012,NIGHT)
	return b._finish(key)

static func provision(id: String) -> ArrayMesh:
	var key:="Supply_"+id
	if _parts.has(key):return _parts[key]
	var b:=new()
	match id:
		"ration":
			b._tube([Vector3.UP*-.07,Vector3.UP*-.047,Vector3.UP*.074,Vector3.UP*.122,Vector3.UP*.139],
				[.011,.023,.038,.033,.006],Color("c9813c"),4,.77,18)
			for j in 4:
				var point:=Vector3(0,.053+j*.019,.027-j*.0006)
				b._cord([point+Vector3(-.024,.01,-.007),point,point+Vector3(.021,-.009,-.007)],.0035,CORD,0)
		"salve":
			b._tube([Vector3.UP*-.058,Vector3.UP*-.048,Vector3.UP*.033,Vector3.UP*.047,Vector3.UP*.07],
				[.017,.026,.026,.02,.02],Color("577d42"),9,1.,18)
			b._cord([Vector3.UP*.067,Vector3.UP*.076],.026,BRASS,7)
			b._cord([Vector3.UP*.076,Vector3.UP*.081],.022,BROWN,8)
		_:
			b._tube([Vector3.UP*-.051,Vector3.UP*.074],[.022,.025],Color("e7dfc3"),0,1.,18)
			b._cord([Vector3.UP*.047,Vector3.UP*.059],.026,RUSSET,0)
			b._cord([Vector3.UP*.074,Vector3.UP*.075],.010,BROWN,8)
	return b._finish(key)
