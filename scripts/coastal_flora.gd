extends RefCounted

const TYPES:=["marram","rush","sea_thrift","juniper","alpine_bloom"]
const PAINT:=preload("res://scripts/coastal_flora.gdshader")
static var cache:Dictionary={}

static func triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color)->void:
	var normal:=(b-a).cross(c-a).normalized()
	for p:Vector3 in [a,b,c]:
		st.set_normal(normal);st.set_color(color);st.add_vertex(p)

static func blade(st:SurfaceTool,base:Vector3,top:Vector3,width:float,color:Color)->void:
	var side:=(top-base).cross(Vector3(0.31,0.19,0.77)).normalized()*width
	var bend:=base.lerp(top,0.57)+Vector3.UP*0.04
	triangle(st,base-side*.36,bend-side,bend+side,color.darkened(.16))
	triangle(st,base-side*.36,bend+side,base+side*.36,color)
	triangle(st,bend-side,top,bend+side,color.lightened(.10))

static func head(st:SurfaceTool,at:Vector3,radius:float,height:float,color:Color)->void:
	for k in 6:
		var a:=Vector3(cos(k*TAU/6),0,sin(k*TAU/6))*radius
		var b:=a.rotated(Vector3.UP,-TAU/6)
		triangle(st,at+a,at+Vector3.UP*height,at+b,color.lightened(.10))
		triangle(st,at+a,at+b,at-Vector3.UP*height*.56,color)

# A feathery, nodding seed head with side branches, open against the sky.
static func reed_plume(st:SurfaceTool,top:Vector3,dir:Vector3,color:Color)->void:
	var tip:=top+Vector3.UP*.23+dir*.14
	blade(st,top-Vector3.UP*.045,tip,.021,color)
	for j in 3:
		var start:=top.lerp(tip,.12+j*.20)
		var side:=dir.rotated(Vector3.UP,j*2.4)
		triangle(st,start,start+side*.057+Vector3.UP*.082,start+side*.085+Vector3.UP*.076,color.lightened(.045*j))

static func mesh_for(kind:String)->Mesh:
	if cache.has(kind):return cache[kind]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material:=ShaderMaterial.new();material.shader=PAINT
	material.set_shader_parameter("sway",0.08 if kind=="juniper" else 0.18);st.set_material(material)
	if kind=="rush":material.set_shader_parameter("tint",Color("a2b680"))
	var rng:=RandomNumberGenerator.new();rng.seed=391+TYPES.find(kind)
	var count:=42 if kind=="rush" else 28 if kind=="juniper" else 24
	for i in count:
		var phi:=i*2.39996
		var dir:=Vector3(cos(phi),0,sin(phi))
		var base:=dir*(sqrt(rng.randf())*1.48 if kind=="rush" else rng.randf_range(.02,.42))
		var green:=Color("708249").lerp(Color("a29b54"),rng.randf())
		match kind:
			"rush":
				var stem:=Color("527438").lerp(Color("9b9052"),rng.randf())
				var height:=rng.randf_range(1.16,2.06)
				var top:=base+dir*.17+Vector3.UP*height
				blade(st,base,top,.032,stem)
				var leaf:=base.lerp(top,.34)
				blade(st,leaf,leaf+dir*.56+Vector3.UP*.28,.085,green)
				if i%2==0:
					leaf=base.lerp(top,.60)
					blade(st,leaf,leaf-dir*.42+Vector3.UP*.18,.055,stem)
					reed_plume(st,top,dir,Color("907249").lerp(Color("baa176"),rng.randf()))
			"marram":
				blade(st,base,base+dir*.40+Vector3.UP*rng.randf_range(.32,.81),.033,green.lerp(Color("c5b176"),.52))
			"juniper":
				var top:=Vector3.UP*(.37+.56*(1.0-base.length()))+dir*rng.randf_range(.18,.52)
				blade(st,base*.34,top,.036,Color("6d583e"))
				for j in 4:
					var p:=base.lerp(top,.28+j*.18)
					blade(st,p,p+dir*.20+Vector3.UP*.16,.075,Color("576c56"))
				if i%4==0:head(st,top,.034,.034,Color("535e78"))
			_:
				blade(st,base,base+dir*.23+Vector3.UP*.16,.042,green)
				if i%2==0:
					var top:=base+Vector3.UP*rng.randf_range(.22,.48)+dir*.06
					blade(st,base,top,.013,green)
					head(st,top,.075,.050,Color("d78b9f") if kind=="sea_thrift" else Color("b6adcf"))
	var mesh:=st.commit();cache[kind]=mesh;return mesh

static func matches(kind:String,coast:int)->bool:
	match kind:
		"marram":return coast in [0,1,5]
		"rush":return coast in [2,3]
		"sea_thrift":return coast in [1,4,7]
		"juniper":return coast in [6,7,8]
	return false
