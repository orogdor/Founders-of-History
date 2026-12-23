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

## A long leaf or stem with an arching line and rounded shading, for plants a
## walker sees at arm's length. `droop` bows the tip down along the way.
static func ribbon(st:SurfaceTool,base:Vector3,top:Vector3,width:float,color:Color,droop:=0.0,parts:=4,leaf:=true)->void:
	var axis:=top-base
	var side:=axis.cross(Vector3(0.31,0.19,0.77)).normalized()
	var face:=side.cross(axis).normalized()
	if face.y<0.0:face=-face
	var last:Array=[]
	for k in parts+1:
		var t:=float(k)/parts
		var p:=base+axis*t+Vector3.UP*droop*(4.0*t*(1.0-t)-t*t)
		var w:=width*(sin(PI*(.10+.86*t)) if leaf else 1.0-.72*t)
		if k==parts:w=0.0
		var tone:=color.darkened(.30*(1.0-t)).lightened(.10*t)
		var row:=[p-side*w,p+side*w,(face-side*.55).normalized(),(face+side*.55).normalized(),tone]
		if k>0:
			ribbon_quad(st,last,row,k==parts)
		last=row

static func ribbon_quad(st:SurfaceTool,a:Array,b:Array,tip:bool)->void:
	var corners:=[[a,0],[b,0],[a,1]] if tip else [[a,0],[b,0],[b,1],[a,0],[b,1],[a,1]]
	for corner:Array in corners:
		var row:Array=corner[0];var s:int=corner[1]
		st.set_normal(row[2+s]);st.set_color(row[4]);st.add_vertex(row[s])

static func head(st:SurfaceTool,at:Vector3,radius:float,height:float,color:Color)->void:
	for k in 6:
		var a:=Vector3(cos(k*TAU/6),0,sin(k*TAU/6))*radius
		var b:=a.rotated(Vector3.UP,-TAU/6)
		triangle(st,at+a,at+Vector3.UP*height,at+b,color.lightened(.10))
		triangle(st,at+a,at+b,at-Vector3.UP*height*.56,color)

# A feathery, nodding seed head with side branches, open against the sky.
static func reed_plume(st:SurfaceTool,top:Vector3,dir:Vector3,color:Color)->void:
	# Slim awns hang mostly to the lee side, longest in the middle.
	var tip:=top+Vector3.UP*.25+dir*.10
	ribbon(st,top-Vector3.UP*.04,tip,.007,color,.02,2)
	for j in 8:
		var t:=float(j)/7.0
		var start:=top.lerp(tip,.04+t*.88)
		var out:=dir.rotated(Vector3.UP,sin(j*2.4)*1.15)
		var length:=(.055+.075*sin(PI*(.18+.72*t)))
		ribbon(st,start,start+out*length+Vector3.UP*length*.55,.0085,color.lightened(.03*(j%4)),.018,2)

## An open flower: cupped petals round a small raised heart.
static func bloom(st:SurfaceTool,at:Vector3,radius:float,color:Color,heart:Color,turn:float)->void:
	var petals:=7
	for k in petals:
		var a:=turn+TAU*k/petals
		var out:=Vector3(cos(a),0,sin(a));var side:=Vector3(-out.z,0,out.x)
		var mid:=at+out*radius*.62+Vector3.UP*radius*.24
		var tip:=at+out*radius+Vector3.UP*radius*.12
		var tint:=color.darkened(.07*(k%2))
		triangle(st,at,mid-side*radius*.30,mid+side*radius*.30,tint.darkened(.12))
		triangle(st,mid-side*radius*.30,tip,mid+side*radius*.30,tint)
	head(st,at+Vector3.UP*radius*.10,radius*.27,radius*.20,heart)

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
				ribbon(st,base,top,.0085,stem,0.0,2,false)
				# Narrow leaves leave the stem in turn and bow under their weight.
				for j in 3:
					var from:=base.lerp(top,.26+j*.20)
					var away:=dir.rotated(Vector3.UP,j*2.5+rng.randf_range(-.5,.5))
					var reach:=rng.randf_range(.34,.56)*(1.0-j*.14)
					ribbon(st,from,from+away*reach+Vector3.UP*reach*.62,rng.randf_range(.0125,.0185),green.lerp(stem,.3*j),.07,4)
				if i%2==0:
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
