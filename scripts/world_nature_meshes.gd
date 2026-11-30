extends RefCounted

const Nature=preload("res://scripts/detail_nature_models.gd")
const Water=preload("res://scripts/landform_water.gdshader")
const KINDS:=["outcrop","rock","cascade","reeds","pool","meadow"]
static var library: Dictionary={}
static var finishes: Dictionary={}

static func finish(kind:String) -> Material:
	if finishes.has(kind):return finishes[kind]
	var mat: Material
	if kind in ["pool","cascade"]:
		var water:=ShaderMaterial.new()
		water.shader=Water
		water.set_shader_parameter("pigment",preload("res://assets/painted/water.webp"))
		water.set_shader_parameter("falling",kind=="cascade")
		mat=water
	else:
		var plant:=StandardMaterial3D.new()
		plant.vertex_color_use_as_albedo=true
		plant.cull_mode=BaseMaterial3D.CULL_DISABLED
		plant.roughness=0.93
		mat=plant
	finishes[kind]=mat
	return mat

static func face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ink:Color,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.DOWN) -> void:
	var normal:=(b-a).cross(c-a).normalized()
	if normal.length_squared()<0.5:return
	for pair in [[a,uv_a],[c,uv_c],[b,uv_b]]:
		st.set_normal(normal);st.set_color(ink.srgb_to_linear());st.set_uv(pair[1]);st.add_vertex(pair[0])

static func make(kind:String,variant:=0,detail:=false) -> ArrayMesh:
	var key:="%s:%d:%s" % [kind,variant,detail]
	if library.has(key):return library[key]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random:=RandomNumberGenerator.new()
	random.seed=7411+variant*5801+kind.hash()
	if kind in ["outcrop","rock"]:
		var role:="ledge" if kind=="outcrop" else "boulder"
		var base:=Nature.rock_mesh(role,variant)
		var material:ShaderMaterial=base.surface_get_material(0).duplicate()
		material.set_shader_parameter("object_paint",true)
		material.set_shader_parameter("limestone",preload("res://assets/painted/nature/outcrop_paint.webp"))
		st.set_material(material)
		if kind=="outcrop":
			escarpment(st,variant,detail)
		else:
			var size:Vector3=Nature.NaturalSizes[role]
			st.append_from(base,0,Transform3D(Basis.from_scale(Vector3.ONE/size),Vector3.ZERO))
		if detail:
			for i in 5:
				var yaw:=random.randf_range(0,TAU)
				var rubble:=Nature.rock_mesh("stone",i%3)
				var scale:=random.randf_range(0.13,0.36)
				st.append_from(rubble,0,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),Vector3(cos(yaw),-0.09,sin(yaw))*0.91))
	elif kind=="pool":
		st.set_material(finish(kind));pool(st,variant,detail)
	elif kind=="cascade":
		st.set_material(finish(kind));cascade(st,variant,detail)
	else:
		st.set_material(finish(kind));plants(st,random,kind=="meadow",detail)
	var mesh:=st.commit();library[key]=mesh
	return mesh

# A continuous wall of tilted strata, recessed joints and an uneven turf cap.
# The buried skirt keeps the face grounded on steep atlas slopes.
static func escarpment(st:SurfaceTool,variant:int,detail:bool) -> void:
	var spans:=16 if detail else 8
	var rings:=[Vector2(-1.6,.67),Vector2(-.02,1.00),Vector2(.23,.89),Vector2(.29,.98),Vector2(.53,.82),Vector2(.59,.87),Vector2(.82,.71),Vector2(1.0,.62)]
	var previous:Array[Vector3]=[]
	for i in range(spans+1):
		var t:=float(i)/spans
		var z:=lerpf(-1.0,1.0,t)
		var taper:=.44+.56*sin(t*PI)
		var crest:=.52+.44*sin(PI*t)+.13*sin(z*5.2+variant)
		var bend:=.18*sin(z*3.1+variant)+.10*cos(z*7.5-variant)
		var row:Array[Vector3]=[]
		for level:Vector2 in rings:
			var joint:=.05*cos(z*12.7+variant)*smoothstep(.0,.32,level.x)
			row.append(Vector3(bend+level.y*taper+joint,level.x*crest+.11*z,z))
		row.append(Vector3(bend-.47*taper,crest*.89+.12*z,z+.045))
		row.append(Vector3(bend-1.10*taper,-1.45,z))
		if i>0:
			for j in row.size()-1:
				Nature.add_face(st,previous[j],row[j],row[j+1],Vector3(1,.12,0) if j<rings.size()-1 else Vector3.UP if j==rings.size()-1 else Vector3(-1,.5,0))
				Nature.add_face(st,previous[j],row[j+1],previous[j+1],Vector3.RIGHT if j<rings.size()-1 else Vector3.UP if j==rings.size()-1 else Vector3.LEFT)
		if i==0 or i==spans:
			for j in range(1,row.size()-1):
				Nature.add_face(st,row[0],row[j],row[j+1],Vector3.FORWARD if i==0 else Vector3.BACK)
		previous=row

static func pool(st:SurfaceTool,variant:int,detail:bool) -> void:
	var count:=48 if detail else 24
	var rings:=12 if detail else 5
	for i in count:
		var a:=TAU*i/count
		var b:=TAU*(i+1)/count
		var left:=bank(a,variant);var right:=bank(b,variant)
		for j in rings:
			var inner:=float(j)/rings;var outer:=float(j+1)/rings
			var p:=left*inner;var q:=right*inner
			var u:=left*outer;var v:=right*outer
			face(st,p,v,u,Color.WHITE,Vector2(p.x,p.z),Vector2(v.x,v.z),Vector2(u.x,u.z))
			face(st,p,q,v,Color.WHITE,Vector2(p.x,p.z),Vector2(q.x,q.z),Vector2(v.x,v.z))

static func bank(angle:float,variant:int) -> Vector3:
	var rad:=0.85+0.11*sin(angle*3+variant)+0.085*cos(angle*5-variant)+0.04*sin(8*angle+0.5)
	return Vector3(cos(angle)*rad,0,sin(angle)*rad)

static func cascade(st:SurfaceTool,variant:int,detail:bool) -> void:
	var columns:=23 if detail else 13
	var levels:=[Vector2(.77,-.27),Vector2(.96,-.08),Vector2(1.0,.11),Vector2(.90,.27),Vector2(.35,.47),Vector2(.045,.65),Vector2(.018,.83),Vector2(.01,1.15)]
	for i in columns:
		for j in range(levels.size()-1):
			var corners:Array[Vector3]=[]
			var uv:Array[Vector2]=[]
			for corner in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var t:=float(corner.x)/columns
				var step:Vector2=levels[corner.y]
				var lip:=sin(t*12+variant)*.042+sin(t*26)*.021
				corners.append(Vector3((t-.5)*(1+.20*step.y),step.x+.045*sin(t*16)*step.x,step.y+lip))
				uv.append(Vector2(t,step.y))
			var tint:=Color.WHITE
			face(st,corners[0],corners[2],corners[1],tint,uv[0],uv[2],uv[1])
			face(st,corners[0],corners[3],corners[2],tint,uv[0],uv[3],uv[2])

static func plants(st:SurfaceTool,rng:RandomNumberGenerator,meadow:bool,detail:bool) -> void:
	var count:=(52 if detail else 24) if not meadow else (65 if detail else 30)
	for i in count:
		var yaw:=rng.randf_range(0,TAU)
		var ray:=Vector3(cos(yaw),0,sin(yaw))
		var root:=ray*sqrt(rng.randf())*.9
		var side:=ray.cross(Vector3.UP)
		var height:=rng.randf_range(.45,1.1)
		var swatch:=Color("76894e").lerp(Color("b2a25c"),rng.randf())
		var tip:=root+Vector3.UP*height+ray*.15
		var lean:=.32 if detail else 1.0
		tip=root+Vector3.UP*height+ray*.15*lean
		var stalk:=side*(.010 if detail else .024)
		face(st,root-stalk,root+stalk,tip,swatch)
		for sign_value:float in [-1,1]:
			var foot:=root+Vector3.UP*height*.22
			var mid:=root+Vector3.UP*height*.55+side*sign_value*.12*lean
			var blade_tip:=mid+side*sign_value*.16*lean+ray*.06*lean+Vector3.UP*height*.09
			face(st,foot,mid-ray*.043*lean,mid+ray*.043*lean,swatch.darkened(.16))
			face(st,mid-ray*.043*lean,blade_tip,mid+ray*.043*lean,swatch)
		if i%3==0:
			var color:=Color("d7c784") if meadow else Color("795638")
			var length:=.07 if meadow else .19
			for j in 4:
				var a:=Vector3(cos(j*PI/2),0,sin(j*PI/2))*.032
				var b:=a.rotated(Vector3.UP,PI/2)
				face(st,tip+a,tip+b,tip+Vector3.UP*length,color)
