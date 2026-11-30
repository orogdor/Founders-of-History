extends RefCounted

const Nature=preload("res://scripts/detail_nature_models.gd")
const Water=preload("res://scripts/landform_water.gdshader")
const KINDS:=["outcrop","rock","cascade","reeds","pool","meadow"]
static var library: Dictionary={}
static var finishes: Dictionary={}

static func finish(kind:String) -> Material:
	if finishes.has(kind):return finishes[kind]
	var mat: Material
	if kind=="cliff":
		var stone:=ShaderMaterial.new()
		stone.shader=preload("res://scripts/cliff_paint.gdshader")
		stone.set_shader_parameter("strata",preload("res://assets/painted/nature/limestone.png"))
		stone.set_shader_parameter("turf",preload("res://assets/painted/nature/wild_grass.png"))
		mat=stone
	elif kind in ["pool","cascade"]:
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
	if kind=="outcrop":
		st.set_material(finish("cliff"))
		escarpment(st,variant,detail)
	elif kind=="rock":
		var role:="boulder"
		var base:=Nature.rock_mesh(role,variant)
		var material:ShaderMaterial=base.surface_get_material(0).duplicate()
		material.set_shader_parameter("object_paint",true)
		material.set_shader_parameter("limestone",preload("res://assets/painted/nature/outcrop_paint.webp"))
		st.set_material(material)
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
	var mesh:=st.commit()
	if kind=="cascade":
		var wall:=SurfaceTool.new()
		wall.begin(Mesh.PRIMITIVE_TRIANGLES)
		cascade_rock(wall,variant,detail)
		wall.commit(mesh)
	library[key]=mesh
	return mesh

# The first and last cross sections are invariant across LOD and variant.
# Side A is the exposed rock face. The opposite bank slopes back into soil.
static func escarpment(st:SurfaceTool,variant:int,detail:bool) -> void:
	var spans:=32 if detail else 16
	var profile:=[Vector2(1.15,-2.8),Vector2(.94,-.66),Vector2(.83,-.44),Vector2(.79,-.415),Vector2(.87,-.385),Vector2(.71,-.22),Vector2(.68,-.195),Vector2(.75,-.175),Vector2(.61,-.045),Vector2(.43,0),Vector2(.05,.024),Vector2(-.43,-.09),Vector2(-1.08,-.42),Vector2(-1.9,-1.7)]
	var paints:=["615b50","948a71","686251","b5a684","938775","695f54","c2b199","a99982","c3b598","aaac7b","889162","777f50","676e46"]
	var prior:Array[Vector3]=[]
	for i in range(spans+1):
		var t:=float(i)/spans
		var z:=2*t-1
		var envelope:=sin(PI*t)
		var rough:=sin(t*8.2+variant)*.65+sin(t*17.6-variant*2)*.35
		var row:Array[Vector3]=[]
		for j in profile.size():
			var layer:Vector2=profile[j]
			var fault:=t-(.28+.17*variant+.065*layer.y)
			var fracture:=maxf(0.0,1.0-absf(fault)/.098)
			var notch:=maxf(0.0,1.0-absf(t-.76+.05*variant)/.17)
			var x:=layer.x+envelope*(rough*.26-fracture*.62-notch*.17+sin(j*3.4+variant)*.07)
			var y:=layer.y+envelope*(rough*.095+sin(t*8+layer.y*3)*.057-.42*fracture-.14*notch)
			row.append(Vector3(x,y,z))
		if i>0:
			for j in row.size()-1:
				var tint:=Color(paints[j]).darkened(.065*maxf(0,rough))
				tint.a=clampf((j-8.3)/3.2,0,.98)
				var a:=prior[j];var b:=row[j];var c:=row[j+1];var d:=prior[j+1]
				var uv_a:=Vector2(a.z,a.y-a.x*.28);var uv_b:=Vector2(b.z,b.y-b.x*.28)
				var uv_c:=Vector2(c.z,c.y-c.x*.28);var uv_d:=Vector2(d.z,d.y-d.x*.28)
				face(st,a,c,b,tint,uv_a,uv_c,uv_b)
				face(st,a,d,c,tint,uv_a,uv_d,uv_c)
		prior=row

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

# The waterfall faces local +Z, toward the river. Its crown is a spring
# recessed between fractured buttresses. The solid sill and water share a lip.
static func cascade_rock(st:SurfaceTool,v:int,detail:bool) -> void:
	st.set_material(finish("cliff"))
	# A wet spine undercuts the lip and changes width down the face.
	# Its crown is just under the spring and its foot sits under the splash.
	var apron:Array[Vector3]=[]
	for tier in [Vector3(-.6,.38,.16),Vector3(.12,.33,.15),Vector3(.40,.27,.12),Vector3(.61,.20,.08),Vector3(.80,.24,.055),Vector3(.928,.19,.075)]:
		var row:Array[Vector3]=[]
		for k in range(9):
			var t:=float(k)/8.0
			row.append(Vector3((t*2-1)*tier.y,tier.x+.012*sin(t*9.0),tier.z-.36*pow(absf(t*2.-1.),1.8)+sin(k*3.1+tier.x)*.028))
		for k in range(8):
			if not apron.is_empty():
				var wet:=Color("656861").lightened(.11*tier.x)
				wet.a=0
				paint_quad(st,apron[k],row[k],row[k+1],apron[k+1],wet)
		apron=row
	for k in range(8):
		var back:=Vector3(0,-.005,-.55)
		var wet:=Color("747967");wet.a=.14
		paint_quad(st,apron[k],apron[k]+back,apron[k+1]+back,apron[k+1],wet)
	# Overlapping fins have distinct tips and recessed breaks between them.
	var fins:=[
		[Vector2(-1.01,-.21),Vector2(.42,.52),.55],
		[Vector2(-.76,-.22),Vector2(.43,.64),.94],
		[Vector2(-.48,-.16),Vector2(.37,.54),1.23],
		[Vector2(-.27,-.28),Vector2(.23,.45),1.09],
		[Vector2(.28,-.33),Vector2(.23,.47),1.18],
		[Vector2(.55,-.18),Vector2(.38,.60),1.31],
		[Vector2(.84,-.24),Vector2(.42,.55),.91],
		[Vector2(1.11,-.32),Vector2(.41,.44),.60],
		[Vector2(-.53,.26),Vector2(.29,.30),.52],
		[Vector2(.48,.23),Vector2(.26,.26),.65]]
	for i in fins.size():
		var f:Array=fins[i]
		spur(st,f[0],f[1],f[2],i+v*11,detail)
	var chips:=10 if detail else 6
	for i in chips:
		var side:=1.0 if i%2==0 else -1.0
		var x:=side*(.29+.7*fposmod(i*.618+v*.23,1))
		var z:=.29+.33*fposmod(i*.414+v*.13,1)
		var size:=.11+.10*fposmod(i*.73,1)
		spur(st,Vector2(x,z),Vector2(size,size*.74),.05+size*.67,i+41,false)

static func paint_quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	var n:=(b-a).cross(c-a)
	var shift:=Vector3(.4,0,.7)
	if absf(n.y)>maxf(absf(n.x),absf(n.z)):shift=Vector3.RIGHT
	var uv:=PackedVector2Array()
	for p:Vector3 in [a,b,c,d]:
		uv.append(Vector2(p.dot(shift),p.y+.40*p.z))
	face(st,a,b,c,tint,uv[0],uv[1],uv[2]);face(st,a,c,d,tint,uv[0],uv[2],uv[3])

static func spur(st:SurfaceTool,at:Vector2,radius:Vector2,height:float,id:int,detail:bool) -> void:
	var sides:=10 if detail else 8
	var layers:=[Vector2(-.85,1.21),Vector2(.12,1.07),Vector2(.44,.94),Vector2(.49,.85),Vector2(.53,.93),Vector2(.85,.76),Vector2(1.,.57)]
	var previous:Array[Vector3]=[]
	for j in layers.size():
		var ring:Array[Vector3]=[]
		var level:Vector2=layers[j]
		for k in sides:
			var a:=TAU*k/sides+.21*sin(id*3.17)+.080*sin(k*7.7+id)
			var cut:=.86+.15*cos(a*3+id*.53)+.07*sin(a*5-id)
			var joint:=.11*sin(id+4*a)*sin(PI*clampf(level.x,0,1))
			var x:=cos(a)*cut*level.y
			var z:=sin(a)*cut*level.y
			var tip:=height*(level.x+maxf(level.x,0)*(.14*x+.072*sin(a*2.0+id)+.032*sin(a*4.0-id)))
			ring.append(Vector3(at.x+radius.x*(x+(.12+.16*sin(id))*level.x+joint),tip,at.y+radius.y*(z-.24*level.x+joint*.48)))
		if j>0:
			for k in sides:
				var next:=(k+1)%sides
				var foot:=Color("605b53").lerp(Color("a49985"),.45+.32*cos(k*2.3+id*.9))
				var color:=foot.lightened(.07*j) if j>=4 else foot
				if j==3:color=foot.darkened(.14)
				color.a=.11 if j>=5 else .02
				paint_quad(st,previous[k],ring[k],ring[next],previous[next],color)
		previous=ring
	var crown:=Vector3(at.x+(.10+.22*sin(id))*radius.x,height*(1.025+.09*cos(id)),at.y-.16*radius.y)
	for k in sides:
		var tint:=Color("aaa38c").lerp(Color("81905c"),.41+.34*sin(id+k*.65))
		tint.a=.50+.32*sin(k*1.25+id)
		face(st,crown,previous[(k+1)%sides],previous[k],tint)
	if detail and height>.5:
		# Narrow weathered joints descending from selected crown notches.
		for k in [1,3]:
			var p:=previous[k]
			var out:=Vector3((p.x-at.x)/radius.x,0,(p.z-at.y)/radius.y).normalized()
			var split:=p+out*.005
			var base:=split+out*radius.x*.105-Vector3.UP*height*.22
			face(st,split,base,base+Vector3(.009,0,.004),Color("5f615400"))

static func cascade(st:SurfaceTool,variant:int,detail:bool) -> void:
	var edges:=12 if detail else 8
	# Elevation, downstream offset, half width. Water thins below the lip
	# then widens and breaks into whitewater at the point of impact.
	var profile:=[Vector3(.97,-.42,.053),Vector3(.972,-.14,.067),Vector3(.958,.07,.092),Vector3(.91,.135,.091),Vector3(.72,.175,.078),Vector3(.43,.203,.070),Vector3(.17,.24,.084),Vector3(.041,.27,.11),Vector3(.024,.37,.17),Vector3(.013,.58,.23),Vector3(.009,.84,.19)]
	var previous:Array[Vector3]=[]
	var prev_v:=0.0
	for j in profile.size():
		var section:Vector3=profile[j]
		var row:Array[Vector3]=[]
		var v:=float(j)/(profile.size()-1)
		for k in range(edges+1):
			var u:=float(k)/edges
			var lip:=sin(u*8.4+variant)*.013+sin(u*14.1)*.007
			var fan:=sin(v*PI)*.018
			row.append(Vector3(.026+(u*2-1)*section.z+fan,section.x+lip*.35,section.y+lip))
		if j>0:
			for k in edges:
				var x:=float(k)/edges;var nx:=float(k+1)/edges
				face(st,previous[k],row[k],row[k+1],Color.WHITE,Vector2(x,prev_v),Vector2(x,v),Vector2(nx,v))
				face(st,previous[k],row[k+1],previous[k+1],Color.WHITE,Vector2(x,prev_v),Vector2(nx,v),Vector2(nx,prev_v))
		previous=row;prev_v=v

	# A broken oval of foam meets the river and fades into the downstream fan.
	var impact:=Vector3(.026,.023,.34)
	for i in 20:
		var a:=TAU*i/20;var b:=TAU*(i+1)/20
		var da:=Vector2(cos(a),sin(a));var db:=Vector2(cos(b),sin(b))
		var ra:=1.+.08*sin(a*3+variant);var rb:=1.+.08*sin(b*3+variant)
		var pa:=impact+Vector3(da.x*.32*ra,0,da.y*.46*ra)
		var pb:=impact+Vector3(db.x*.32*rb,0,db.y*.46*rb)
		face(st,impact,pb,pa,Color.WHITE,Vector2(.5,4.5),Vector2(.5,4.5)+db*.5,Vector2(.5,4.5)+da*.5)
	# Soft upright sheets share the waterfall draw call. Their UV band selects
	# drifting mist and lets the actual river show through at the outer edges.
	for i in (5 if detail else 3):
		var angle:=float(i)*2.399+variant
		var root:=Vector3(.026+sin(angle)*.072,.009,.31+cos(angle)*.07)
		var side:=Vector3(cos(angle),0,sin(angle))*(.145+.035*sin(i*4.1))
		var top:=Vector3(.014*sin(i),.15+.035*cos(i),.028)
		face(st,root-side,root+side,root-side+top,Color.WHITE,Vector2(0,2),Vector2(1,2),Vector2(0,3))
		face(st,root+side,root+side+top,root-side+top,Color.WHITE,Vector2(1,2),Vector2(1,3),Vector2(0,3))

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
