extends RefCounted

const Forms=preload("res://scripts/atlas_forms.gd")
const Nature=preload("res://scripts/detail_nature_models.gd")
const Water=preload("res://scripts/landform_water.gdshader")
const Flora=preload("res://scripts/coastal_flora.gd")
const KINDS:=["outcrop","sea_arch","talus","rock","cascade","reeds","pool","meadow"]
static var library: Dictionary={}
static var finishes: Dictionary={}

static func finish(kind:String) -> Material:
	if finishes.has(kind):return finishes[kind]
	var mat: Material
	if kind in ["cliff","coastal_cliff","wet_cliff","fallen_stone","sea_cliff_face"]:
		var stone:=ShaderMaterial.new()
		stone.shader=preload("res://scripts/cliff_paint.gdshader")
		stone.set_shader_parameter("shore",kind=="coastal_cliff")
		stone.set_shader_parameter("spring",kind=="wet_cliff")
		stone.set_shader_parameter("fallen",kind=="fallen_stone")
		stone.set_shader_parameter("sea_cliff_face",kind=="sea_cliff_face")
		stone.set_shader_parameter("strata",preload("res://assets/painted/nature/limestone.png"))
		stone.set_shader_parameter("turf",preload("res://assets/painted/nature/wild_grass.png"))
		mat=stone
	elif kind=="reeds":
		var reed_paint:=ShaderMaterial.new()
		reed_paint.shader=Flora.PAINT
		reed_paint.set_shader_parameter("sway",.063)
		mat=reed_paint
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
	if kind in Forms.KINDS:
		library[key]=Forms.mesh(kind,detail)
		return library[key]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random:=RandomNumberGenerator.new()
	random.seed=7411+variant*5801+kind.hash()
	if kind=="outcrop":
		st.set_material(finish("sea_cliff_face"))
		escarpment(st,variant,detail)
	elif kind=="talus":
		st.set_material(finish("fallen_stone"))
		fallen_slab(st,variant,detail)
	elif kind=="sea_arch":
		st.set_material(finish("coastal_cliff"))
		sea_arch(st,variant,detail)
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
	elif kind=="reeds":
		st.set_material(finish(kind));reed_bed(st,random,detail)
	else:
		st.set_material(finish(kind));plants(st,random,true,detail)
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
	var profile:=[Vector2(1.15,-2.8),Vector2(.94,-.66),Vector2(.83,-.44),Vector2(.79,-.415),Vector2(.87,-.385),Vector2(.71,-.22),Vector2(.68,-.195),Vector2(.75,-.175),Vector2(.61,-.045),Vector2(.48,0),Vector2(-.26,-.09),Vector2(-.66,-.24),Vector2(-.96,-.55),Vector2(-1.28,-1.2)]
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
			var exposed:=1.-smoothstep(8.,12.,float(j))
			var toe:=smoothstep(.06,.68,-layer.y)
			# Keep the exposed lower wall ahead of the actual coastal slope.
			# If the notches cut too far inland, the ground passes through in
			# big triangular wedges. Toe/apron offsets are invariant at each
			# endpoint, so neither the ridge nor the underlying ground moves.
			var buttress:=.15*toe*(.55+.45*cos(t*12.+variant))
			var platform:=.31*toe+.055*exposed
			var x:=layer.x+platform+envelope*(rough*.11-fracture*.145-notch*.065+buttress+sin(j*3.4+variant)*.030)
			var y:=layer.y+envelope*(rough*.035+sin(t*8+layer.y*3)*.016-exposed*(.064*fracture+.037*notch))
			row.append(Vector3(x,y,z))
		if i>0:
			for j in row.size()-1:
				var tint:=Color(paints[j]).darkened(.065*maxf(0,rough))
				tint.a=clampf((j-8.6)/2.8,0,.64)
				var a:=prior[j];var b:=row[j];var c:=row[j+1];var d:=prior[j+1]
				var uv_a:=Vector2(a.z,a.y-a.x*.28);var uv_b:=Vector2(b.z,b.y-b.x*.28)
				var uv_c:=Vector2(c.z,c.y-c.x*.28);var uv_d:=Vector2(d.z,d.y-d.x*.28)
				face(st,a,c,b,tint,uv_a,uv_c,uv_b)
				face(st,a,d,c,tint,uv_a,uv_d,uv_c)
		prior=row

# An eroded headland projecting along +Z. The vault is actually open on both
# sides. Each section runs from one wet foot across the crown to the other.
static func sea_arch(st:SurfaceTool,v:int,detail:bool) -> void:
	var spans:=48 if detail else 24
	var previous:Array[Vector3]=[]
	var profile:=[Vector2(-.86,0.),Vector2(-.97,.18),Vector2(-.83,.24),
		Vector2(-.90,.46),Vector2(-.75,.52),Vector2(-.71,.89),Vector2(-.51,1.),
		Vector2(.18,1.025),Vector2(.62,.95),Vector2(.81,.75),Vector2(.74,.67),
		Vector2(.90,.54),Vector2(.87,.29),Vector2(1.,.22),Vector2(.89,0.)]
	for i in range(spans+1):
		var t:=float(i)/spans
		var z:=lerpf(-.45,1.94,t)
		var reach:=(z-1.10)/(.54 if z<1.10 else .42)
		var opening:=1.-reach*reach
		var soffit:=-.12+.72*sqrt(maxf(0.,opening))-.40*smoothstep(0.,.75,-opening)
		soffit+=.035*sin(8.7*z+v)-.05*reach*exp(-reach*reach)
		var nose:=smoothstep(1.63,2.01,z)
		var crown:=1.-.21*t-.62*nose+.042*sin(5.1*z+v)
		var width:=(1.-.47*t)*(.95+.09*sin(5*z+v))
		var row:Array[Vector3]=[]
		for j in profile.size():
			var layer:Vector2=profile[j]
			var inner:=soffit+.048*layer.x+.025*sin(8.*z+layer.x*2.)
			# Cut the vault through already-bedded rock. Exposed seams keep
			# their elevation across the opening instead of tracing its roof.
			var level:=lerpf(-.52,crown,layer.y)
			var radius:=layer.x
			if level<inner:
				var inward:=1 if j<7 else -1
				var k:=j
				while profile[k+inward].y<(inner+.52)/(crown+.52):
					k+=inward
				var lower:Vector2=profile[k]
				var upper:Vector2=profile[k+inward]
				radius=lerpf(lower.x,upper.x,clampf(inverse_lerp(lower.y,upper.y,(inner+.52)/(crown+.52)),0.,1.))
			var cut_y:=maxf(inner,level)
			# Surf undercuts the foot. A tilted joint interrupts the outer pier
			# above the waterline and continues over the flank of the arch.
			var surf_cut:=.12*exp(-pow((cut_y-.12)/.12,2.))
			var fissure:=.10*exp(-pow((z-1.62-cut_y*.13)/.055,2.))
			radius*=1.-surf_cut-fissure
			var x:=radius*width*(1.+.037*sin(z*17.+cut_y*2.+v))+.19*sin(z*1.9+v)
			var lip:=smoothstep(.72,.98,layer.y)*(.032*sin(z*7.1+v)+.027*sin(3.2*z+4.*layer.x))
			row.append(Vector3(x,cut_y+lip,z))
		if i>0:
			for j in range(row.size()):
				var k:=(j+1)%row.size()
				var color:=Color("b1a184") if j<row.size()-1 else Color("4a4b46")
				color.a=.86 if j in [6,7] else .06
				paint_quad(st,previous[j],row[j],row[k],previous[k],color)
		if i in [0,spans]:
			for j in range(1,row.size()-1):
				var tint:=Color("837967");tint.a=.02
				face(st,row[0],row[j],row[j+1],tint)
		previous=row

# Three silhouettes for rubble below an existing escarpment: plates,
# oblique granite and a shattered wedge. Keep the same grounded footprint
# in detail and atlas. Smaller chips are part of the detail mesh, not draws.
static func fallen_slab(st:SurfaceTool,v:int,detail:bool) -> void:
	var shape:=posmod(v,3)
	var widths:=[.97,.80,.85]
	var depths:=[.82,.94,.61]
	var peaks:=[.57,.96,.78]
	var core:=Vector3(float(widths[shape]),float(peaks[shape]),float(depths[shape]))
	slumped_stone(st,v,core,Vector3.ZERO,detail)
	if not detail:return
	var chip:=Vector3(-.59,-.14,.36) if shape==0 else Vector3(.47,-.15,-.37)
	slumped_stone(st,v+3,core*Vector3(.34,.32,.5),chip,false)
	if shape==1:
		slumped_stone(st,v-1,Vector3(.20,.20,.27),Vector3(-.55,-.12,-.40),false)

static func slumped_stone(st:SurfaceTool,v:int,size:Vector3,at:Vector3,detail:bool)->void:
	var variant:=posmod(v,3)
	var outlines:=[
		[Vector2(-.88,-.37),Vector2(-.51,-.82),Vector2(.37,-.84),Vector2(.90,-.35),Vector2(.82,.31),Vector2(.26,.86),Vector2(-.61,.64)],
		[Vector2(-.83,-.47),Vector2(-.29,-.94),Vector2(.47,-.72),Vector2(.88,-.17),Vector2(.69,.60),Vector2(.11,.87),Vector2(-.84,.49)],
		[Vector2(-.95,-.47),Vector2(-.47,-.64),Vector2(.52,-.65),Vector2(.91,-.12),Vector2(.72,.58),Vector2(-.08,.77),Vector2(-.70,.57)]]
	var outline:Array=outlines[variant]
	var previous:Array[Vector3]=[]
	var profile:=[Vector2(-.44,.78),Vector2(.08,1.0),Vector2(.49,.90),Vector2(.66,.84),Vector2(.82,.61)]
	if not detail:profile.remove_at(3)
	var tint:Color=[Color("ada58e"),Color("a7b3b0"),Color("a99679")][variant]
	for i in profile.size():
		var tier:Vector2=profile[i]
		var row:Array[Vector3]=[]
		for k in outline.size():
			var base:Vector2=outline[k]
			var edge:=.9+.105*sin(k*2.65+v*1.73)+.08*cos(4.3*k-v*1.13)
			var p:=base*tier.y*edge
			# Whole cut face tilts. Individual layers shift slightly near
			# the fault on one cheek instead of looking like stacked discs.
			var shear:=tier.x*(.10 if variant==0 else .19)
			var y:=tier.x+.19*p.x-.21*p.y+.055*sin(k+v)
			if i in [2,3]:
				p.x+=.10*sin(k*1.65+v)*float(i-1)
				y-=.065*smoothstep(-.30,.55,p.x)
			row.append(at+Vector3(p.x+shear,y,p.y-shear*.31)*size)
		if not previous.is_empty():
			for k in row.size():
				var n:=(k+1)%row.size()
				var ink:=tint.lightened(.11*sin(k*2.6+v)).darkened(.13 if i==3 else .04)
				ink.a=.25 if i==4 and variant==0 else .06
				paint_quad(st,previous[k],row[k],row[n],previous[n],ink)
		previous=row
	var top:=at+Vector3(-.09,.86,.04)*size
	for k in previous.size():
		var ink:=tint.lightened(.10)
		ink.a=.24+.17*sin(k+v)
		face(st,top,previous[(k+1)%previous.size()],previous[k],ink)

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
	st.set_material(finish("wet_cliff"))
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
	# One continuous table of rock feeds the spring. The brow retreats into
	# a notch at the water lip and both wings descend into the riverbank.
	var wall:Array[PackedVector3Array]=[]
	var steps:=80 if detail else 40
	var tiers:=22 if detail else 12
	for i in range(steps+1):
		var x:=lerpf(-2.9,3.35,float(i)/steps)
		var taper:=smoothstep(-2.9,-1.48,x)*smoothstep(-3.35,-1.82,-x)
		var slit:=exp(-pow(x/.22,2))
		var ledge:=sin(x*2.7+.3*v)*.083+sin(x*5.7+v)*.029
		var channel:=exp(-pow((x-.026)/.24,2.))
		var brow:=(1.03+ledge-.16*channel)*taper-.14*(1.-taper)
		var row:=PackedVector3Array()
		for j in range(tiers+1):
			var t:=float(j)/tiers
			var h:=lerpf(-.45,brow,t)
			var cut:=x+.085*h+.052*sin(x*2.3+h*4.1)
			var fault:=pow(maxf(0.,cos(cut*9.+1.2*sin(cut*2.1)+v)),5.)
			var ribs:=.105*sin(cut*3.1)+.075*sin(cut*6.7+v)-.14*fault
			var toe:=1.-smoothstep(.07,.38,h)
			var z:=.045+.31*(1.-t)+toe*(.11+.13*cos(x*3.5))
			z+=ribs*(1.-slit)-.52*slit-.10*absf(x)
			# The resistant beds pinch out laterally, leaving separate shelves.
			var dip:=.052*sin(x*2.1)+.028*x
			var shelf:=smoothstep(.18,.88,cos(x*2.8+v))
			z+=.12*shelf*exp(-pow((h-.39-dip)/.073,2))
			z+=.092*(1.-shelf)*exp(-pow((h-.71+.041*sin(x*3.))/.055,2))
			row.append(Vector3(x,h,z))
		var edge:=row[-1]
		row.append(edge+Vector3(0,.016,-.17))
		row.append(Vector3(x,brow*.95,edge.z-.69))
		row.append(Vector3(x,-.45,edge.z-1.42))
		wall.append(row)
	# Average tangents along the exposed face so narrow joints catch light
	# without a hard lighting break at each tessellation row.
	var normals:Array[PackedVector3Array]=[]
	for i in wall.size():
		var column:=PackedVector3Array()
		for j in wall[i].size():
			var dx:=wall[mini(i+1,steps)][j]-wall[maxi(i-1,0)][j]
			var dy:=wall[i][mini(j+1,wall[i].size()-1)]-wall[i][maxi(0,j-1)]
			column.append(dx.cross(dy).normalized())
		normals.append(column)
	for i in steps:
		for j in wall[i].size()-1:
			var shade:=Color("9b927f")
			shade.a=smoothstep(tiers-.3,tiers+1.5,float(j))*.76
			st.set_color(shade.srgb_to_linear())
			for k:Vector2i in [Vector2i(i,j),Vector2i(i+1,j+1),Vector2i(i+1,j),
					Vector2i(i,j),Vector2i(i,j+1),Vector2i(i+1,j+1)]:
				st.set_normal(normals[k.x][k.y])
				st.set_uv(Vector2.ZERO)
				st.add_vertex(wall[k.x][k.y])
	# Broken slabs below the falls nest in two uneven banks of scree. Keep
	# the central plunge pool clear, with the largest fragments close to rock.
	var rng:=RandomNumberGenerator.new()
	rng.seed=17341+v*9127
	for i in (17 if detail else 8):
		var side:float=-1. if i%2==0 else 1.
		var size:=rng.randf_range(.15,.31) if i<6 else rng.randf_range(.048,.15)
		var x:=side*rng.randf_range(.39,1.56)
		var z:=rng.randf_range(.17,.43)+(.25-size)*.85
		var point:=Vector3(x,.015 if i<6 else -.012,z)
		var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(size,size*.52,size*.81))
		st.append_from(make("talus",i%3,detail),0,Transform3D(basis,point))

static func paint_quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	var n:=(b-a).cross(c-a)
	var shift:=Vector3(.4,0,.7)
	if absf(n.y)>maxf(absf(n.x),absf(n.z)):shift=Vector3.RIGHT
	var uv:=PackedVector2Array()
	for p:Vector3 in [a,b,c,d]:
		uv.append(Vector2(p.dot(shift),p.y+.40*p.z))
	face(st,a,b,c,tint,uv[0],uv[1],uv[2]);face(st,a,c,d,tint,uv[0],uv[2],uv[3])

# Join a spring on the upper shoulder to the lip of the falls. The submerged
# rock bed spans the gap between the terrain and the crown of the cliff mesh.
static func spring_stream(frame:Transform3D,ground_at:Callable,material:Material) -> ArrayMesh:
	var water:=SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	water.set_material(material)
	var stone:=SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_material(finish("wet_cliff"))
	var previous_water:=PackedVector3Array()
	var previous_bed:=PackedVector3Array()
	# Cross-valley offset, downstream offset, and half-width, in cliff mesh units.
	# A spring peeks out from a recess on the upper bench. The short,
	# tapering reach hugs that bench, rather than spanning the next hollow.
	var bends:=[Vector3(-.14,-1.56,.002),Vector3(-.165,-1.43,.040),
		Vector3(-.15,-1.31,.101),Vector3(-.105,-1.19,.137),
		Vector3(-.047,-1.03,.120),Vector3(.01,-.87,.108),
		Vector3(.054,-.71,.095),Vector3(.026,-.49,.082),
		Vector3(.026,-.18,.065)]
	var path:=PackedVector3Array()
	for i in bends.size()-1:
		for j in 3:
			path.append(bends[i].lerp(bends[i+1],float(j)/3.))
	path.append(bends[-1])
	var lip:float=(frame*Vector3(.026,.973,-.42)).y
	var last_level:=lip
	var last_center:=frame*Vector3(.026,.973,path[-1].y)
	var levels:=PackedFloat32Array()
	levels.resize(path.size())
	for i in range(path.size()-1,-1,-1):
		var section:Vector3=path[i]
		var point:=frame*Vector3(section.x,.973,section.y)
		if section.y<-.50:
			var wing:Vector3=frame.basis.x*section.z*.68
			var ground:=minf(float(ground_at.call(point)),lerpf(float(ground_at.call(point-wing)),float(ground_at.call(point+wing)),.5))
			# Don't lift a whole reach to the highest outer bank. Fit a gently
			# sloping spring bed; where higher land closes over the narrow
			# upstream end the stream naturally resurfaces below.
			var run:=Vector2(point.x-last_center.x,point.z-last_center.z).length()
			last_level=clampf(ground+.22,last_level,last_level+minf(1.05,run*.24))
		levels[i]=last_level
		last_center=point
	for i in path.size():
		var section:Vector3=path[i]
		var row:=PackedVector3Array()
		var bed:=PackedVector3Array()
		for side in [-1,0,1]:
			var point:=frame*Vector3(section.x+side*section.z,.973,section.y)
			point.y=levels[i]
			row.append(point)
		var center:Vector3=row[1]
		var bank_gap:=maxf(0.,levels[i]-float(ground_at.call(center)))
		for across in [-1.0,-.52,.52,1.0]:
			# A wider natural apron only where the underlying ground is
			# lower than the river, not a narrow parallel-sided aqueduct.
			var widening:=minf(.75,bank_gap*.095)*smoothstep(-1.55,-1.16,section.y)*(1.-smoothstep(-1.05,-.56,section.y))
			var shoulder:float=section.z+.16
			var point:=frame*Vector3(section.x+across*(shoulder+(widening if absf(across)>=1. else 0.)),.973,section.y)
			point.y=levels[i]-.24 if absf(across)<1. else minf(float(ground_at.call(point))-.04,levels[i]-.12)
			bed.append(point)
		if i>0:
			for j in [0,1,3,3,1,4,1,2,4,4,2,5]:
				var point:=previous_water[j] if j<3 else row[j-3]
				var edge:=0. if j%3==1 else 1.
				water.set_color(Color(edge,0,0,1))
				water.set_normal(Vector3.UP)
				water.add_vertex(point)
			for j in 3:
				paint_quad(stone,previous_bed[j],bed[j],bed[j+1],previous_bed[j+1],Color("6d7569"))
		previous_water=row
		previous_bed=bed
	var mesh:=water.commit()
	stone.commit(mesh)
	return mesh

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

# Read as long, bending bankside grass close up, not a row of dark pennants.
# The same clump has a cheaper but still legible silhouette on the atlas.
static func reed_bed(st:SurfaceTool,rng:RandomNumberGenerator,detail:bool)->void:
	var count:=32 if detail else 14
	for i in count:
		var angle:=float(i)*2.39996+rng.randf_range(-.21,.21)
		var heading:=Vector3(cos(angle),0,sin(angle))
		var base:=heading*(.84*sqrt(rng.randf()))
		var height:=rng.randf_range(.41,1.04)
		var bend:=heading*rng.randf_range(.032,.118)
		var top:=base+Vector3.UP*height+bend
		var stalk:=Color("738d49").lerp(Color("ac9f62"),rng.randf()).srgb_to_linear()
		Flora.blade(st,base,top,.008 if detail else .015,stalk)
		for j in (2 if detail else 1):
			var anchor:=base.lerp(top,.23+.24*j)
			var direction:=heading.rotated(Vector3.UP,1.1 if j==0 else -.78)
			Flora.blade(st,anchor,anchor+direction*rng.randf_range(.12,.23)+Vector3.UP*rng.randf_range(.09,.23),
				.020 if detail else .030,stalk.lightened(.09))
		if i%3==0:
			var wheat:=Color("ab895e").lerp(Color("d2b077"),rng.randf()).srgb_to_linear()
			Flora.head(st,top,.015 if detail else .024,.058,wheat)
			if detail:
				var upper:=top+Vector3.UP*.058+bend*.28
				Flora.blade(st,top,upper+Vector3.UP*.047,.008,wheat.lightened(.12))
				for j in 3:
					var spray:=heading.rotated(Vector3.UP,j*2.39996)
					Flora.blade(st,top+Vector3.UP*(.012+j*.014),upper+spray*(.015+.004*j),.006,wheat)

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
