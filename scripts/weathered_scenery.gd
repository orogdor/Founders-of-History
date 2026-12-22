extends RefCounted
## Low-poly scenic meshes. Land cover owns all positions, clearances and batches.
## These props never introduce resources, collision bodies or a save dependency.
const Stone = preload("res://scripts/detail_nature_models.gd")
const Ground = preload("res://scripts/detail_ground_material.gd")
const ROCK_PAINT=preload("res://scripts/detail_rock.gdshader")
const TYPES:=["bank_gravel","driftwood","shingle","shore_boulder","shore_shelf","log"]
static var cache:Dictionary={}
static var rock_paint:ShaderMaterial
static var wood_paint:StandardMaterial3D

static func mesh_for(kind:String, variant:int)->Mesh:
	var key:="%s:%d"%[kind,variant]
	if cache.has(key):return cache[key]
	var rng:=RandomNumberGenerator.new()
	rng.seed=73981+kind.hash()+variant*3119
	var out:=SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_color(Color.WHITE)
	if kind in ["driftwood","log"]:
		if wood_paint==null:
			wood_paint=StandardMaterial3D.new()
			wood_paint.vertex_color_use_as_albedo=true
			wood_paint.roughness=.92
		out.set_material(wood_paint)
		if kind=="log":windthrow(out,rng)
		else:driftwood(out,rng,variant)
	else:
		if rock_paint==null:
			rock_paint=ShaderMaterial.new()
			rock_paint.shader=ROCK_PAINT
			preload("res://scripts/ground_layers.gd").bind(rock_paint)
			rock_paint.set_shader_parameter("limestone",load(Ground.NATURE_ART+"limestone.png"))
			rock_paint.set_shader_parameter("moss",load(Ground.NATURE_ART+"wild_grass.png"))
			rock_paint.set_shader_parameter("weathered_patina",true)
		out.set_material(rock_paint)
		match kind:
			"shingle": cobble(out,Vector3.ZERO,Vector3(.66,.27,.54),rng,Color("d4d7cf").lerp(Color("b2c2c8"),rng.randf()))
			"shore_boulder":
				var tint:=Color("bac5ca").lerp(Color("e5d7c3"),rng.randf())
				if variant==0:
					cobble(out,Vector3.ZERO,Vector3(1.45,.95,1.22),rng,tint)
					cobble(out,Vector3(1.02,-.08,-.42),Vector3(.62,.42,.60),rng,tint.darkened(.06))
				else:
					shelf(out,rng,tint,Vector3(1.55,1.20,1.10),.57)
			"shore_shelf":
				shelf(out,rng,Color("c5c6b6") if variant%2==0 else Color("b4c3ce"),Vector3(2.85,1.28,1.49),.17)
			"ledge":
				# Two shapes seen from above: gently tilted bedding planes
				# and a steep glacial block with a broken cheek.
				if variant==0:shelf(out,rng,Color("e4dbcb"),Vector3(2.74,1.46,1.56),.23)
				else:
					out.set_color(Color("dbd1c5"))
					Stone.fracture(out,Vector3(-.72,-.06,.08),Vector3(1.54,1.23,1.65),rng)
					out.set_color(Color("c2c8ce"))
					Stone.fracture(out,Vector3(.56,-.11,-.33),Vector3(1.21,1.58,1.28),rng)
					cobble(out,Vector3(1.64,-.10,.66),Vector3(.75,.49,.56),rng,Color("d2c9b9"),6)
			"bank_gravel":
				# Coarse rounded gravel, nested into low fans; one surface,
				# not seven instances per fan and not raised islands in the ford.
				for k in 6:
					var spin:=k*2.39996+rng.randf_range(-.24,.24)
					var rad:=sqrt(float(k))*.51
					var p:=Vector3(cos(spin)*rad*1.25,-.035,sin(spin)*rad*.63)
					var size:=rng.randf_range(.24,.43)*(1.26 if k==0 else 1.)
					var tint:=Color("aababb").lerp(Color("e3d1ab"),rng.randf())
					cobble(out,p,Vector3(size,size*.52,size*.81),rng,tint,6)
	var mesh:=out.commit()
	if kind not in ["driftwood","log"]:mesh=preload("res://scripts/weathered_rock.gd").carve(mesh,1 if kind in ["bank_gravel","shingle"] else 2)
	cache[key]=mesh
	return mesh

static func face(out:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,facing:Vector3,tint:Color,bell:=Vector3.ZERO,ellipsoid:=Vector3.ZERO)->void:
	var normal:=(c-a).cross(b-a).normalized()
	var flip:=normal.dot(facing)<0.
	if flip:normal=-normal
	for vertex:Vector3 in ([a,c,b] if flip else [a,b,c]):
		var shading:=normal
		if ellipsoid.x>0.:
			var round_corner:=((vertex-bell)/(ellipsoid*ellipsoid)).normalized()
			if round_corner.dot(normal)>.12:shading=normal.lerp(round_corner,.66).normalized()
		out.set_color(tint)
		out.set_normal(shading)
		out.add_vertex(vertex)

static func bridge(out:SurfaceTool,lower:PackedVector3Array,upper:PackedVector3Array,center:Vector3,tint:Color,bell:=Vector3.ZERO,ellipsoid:=Vector3.ZERO)->void:
	for i in lower.size():
		var j:=(i+1)%lower.size()
		var outward:=(lower[i]+lower[j]+upper[i]+upper[j])*.25-center
		face(out,lower[i],lower[j],upper[i],outward,tint,bell,ellipsoid)
		face(out,upper[i],lower[j],upper[j],outward,tint.lightened(.025),bell,ellipsoid)

static func cap(out:SurfaceTool,rim:PackedVector3Array,at:Vector3,facing:Vector3,tint:Color,bell:=Vector3.ZERO,ellipsoid:=Vector3.ZERO)->void:
	for i in rim.size():
		face(out,rim[i],rim[(i+1)%rim.size()],at,facing,tint,bell,ellipsoid)

static func cobble(out:SurfaceTool,at:Vector3,size:Vector3,rng:RandomNumberGenerator,tint:Color,count:=9)->void:
	var rim:=PackedVector3Array()
	var wet:=PackedVector3Array()
	var shoulders:=PackedVector3Array()
	var upper:=PackedVector3Array()
	var yaw:=rng.randf()*TAU
	for i in count:
		var theta:=TAU*(float(i)+rng.randf_range(-.11,.11))/count
		var point:=Vector3(cos(theta)*size.x,0.,sin(theta)*size.z).rotated(Vector3.UP,yaw)
		point*=rng.randf_range(.88,1.06)
		var dip:=size.y*rng.randf_range(-.12,.14)
		rim.append(at+point*.80+Vector3.UP*(-size.y*.38+dip))
		wet.append(at+point+Vector3.UP*(size.y*.10+dip))
		shoulders.append(at+point*.82+Vector3.UP*(size.y*.56+dip))
		upper.append(at+point*.49+Vector3(size.x*.10,size.y*.86+dip*.65,0))
	# Water-rounded stones shade continuously across the bevel; bedrock slabs
	# below keep their sharp edges. Both preserve the same actual silhouette.
	var center:=at+Vector3.UP*size.y*.18
	var ellipse:=size*Vector3(1.,.79,1.)
	bridge(out,rim,wet,at-Vector3.UP*size.y*.31,tint.darkened(.17),center,ellipse)
	bridge(out,wet,shoulders,at+Vector3.UP*size.y*.2,tint.darkened(.07),center,ellipse)
	bridge(out,shoulders,upper,at+Vector3.UP*size.y*.31,tint,center,ellipse)
	cap(out,upper,at+Vector3(size.x*.11,size.y*.94,0),Vector3.UP,tint.lightened(.025),center,ellipse)

static func shelf(out:SurfaceTool,rng:RandomNumberGenerator,tint:Color,size:Vector3,steep:float)->void:
	var outer:=PackedVector2Array([Vector2(-1,-.38),Vector2(-.65,-.88),Vector2(.29,-.92),Vector2(.91,-.56),Vector2(1,.22),Vector2(.49,.79),Vector2(-.24,.76),Vector2(-.88,.46)])
	for tier in 3:
		var lower:=PackedVector3Array()
		var upper:=PackedVector3Array()
		var t:=float(tier)
		var center:=Vector3(-t*size.x*.16,t*size.y*.32-size.y*.30,t*size.z*.09)
		for edge:Vector2 in outer:
			var p:=Vector3(edge.x*size.x,0,edge.y*size.z)*(1.-t*.18)*rng.randf_range(.92,1.09)
			var tilt:=p.x*steep*.27-p.z*.08
			lower.append(center+p*.99+Vector3.UP*tilt)
			upper.append(center+p*.96+Vector3.UP*(tilt+size.y*(.38 if tier<2 else .29)))
		bridge(out,lower,upper,center+Vector3.UP*size.y*.15,tint.darkened(.16-t*.04))
		cap(out,upper,center+Vector3.UP*size.y*.39,Vector3.UP,tint.lightened(t*.055))

static func driftwood(out:SurfaceTool,rng:RandomNumberGenerator,variant:int)->void:
	var bark:=Color("7e7460").lerp(Color("a59b85"),rng.randf())
	var exposed:=Color("cbb99b")
	if variant==0:
		wood_limb(out,[Vector3(-2.10,.21,.08),Vector3(-1.26,.24,.14),Vector3(-.46,.21,.07),Vector3(.50,.26,-.12),Vector3(1.78,.13,-.41)],[.24,.31,.25,.17,.065],rng,bark,exposed)
		wood_limb(out,[Vector3(-1.25,.25,.14),Vector3(-1.58,.44,.49),Vector3(-1.84,.39,.87)],[.17,.102,.018],rng,bark,exposed)
		wood_limb(out,[Vector3(-1.31,.24,.13),Vector3(-1.62,.39,-.27),Vector3(-2.14,.20,-.61)],[.15,.10,.018],rng,bark,exposed)
		wood_limb(out,[Vector3(.46,.29,-.13),Vector3(.78,.43,.20),Vector3(1.21,.38,.49)],[.118,.076,.022],rng,bark,exposed)
	else:
		wood_limb(out,[Vector3(-1.72,.18,-.34),Vector3(-.97,.23,-.20),Vector3(-.18,.27,.04),Vector3(.64,.26,.08),Vector3(1.42,.12,.19)],[.15,.24,.27,.22,.07],rng,bark,exposed)
		wood_limb(out,[Vector3(-.37,.27,.00),Vector3(-.08,.38,.54),Vector3(.42,.33,.79),Vector3(.83,.23,.95)],[.126,.097,.052,.016],rng,bark,exposed)
		wood_limb(out,[Vector3(.26,.26,.03),Vector3(.19,.38,-.46),Vector3(.60,.245,-.71)],[.108,.059,.015],rng,bark,exposed)

static func windthrow(out:SurfaceTool,rng:RandomNumberGenerator)->void:
	# A broken root crown holds one end up. Woodland bark stays darker
	# than wave-polished timber, with a warmer exposed heartwood.
	var bark:=Color("735d44")
	var heart:=Color("b78d64")
	wood_limb(out,[Vector3(-1.55,.29,-.16),Vector3(-.69,.29,-.11),Vector3(.34,.21,.03),Vector3(1.38,.13,.29)],[.32,.29,.23,.09],rng,bark,heart)
	for i in 4:
		var angle:=(i+1)*1.61
		var lateral:=Vector3(.08*cos(angle),.19+.23*sin(angle),.49*cos(angle))
		wood_limb(out,[Vector3(-1.32,.28,-.16),Vector3(-1.39,.24,-.14)+lateral*.57,Vector3(-1.11,.26,-.16)+lateral],[.15,.095,.023],rng,bark.lerp(Color("656b4d"),.37),heart)
	wood_limb(out,[Vector3(.17,.24,.0),Vector3(.38,.33,-.38),Vector3(.70,.27,-.55)],[.10,.058,.018],rng,bark,heart)
	wood_limb(out,[Vector3(.51,.21,.11),Vector3(.78,.32,.50),Vector3(1.19,.25,.58)],[.089,.06,.018],rng,bark,heart)

static func wood_limb(out:SurfaceTool,pts:Array[Vector3],radii:Array[float],rng:RandomNumberGenerator,bark:Color,exposed:Color)->void:
	var rows:Array[PackedVector3Array]=[]
	for i in pts.size():
		var tangent:=(pts[mini(i+1,pts.size()-1)]-pts[maxi(i-1,0)]).normalized()
		var side:=Vector3.UP.cross(tangent).normalized()
		var top:=tangent.cross(side).normalized()
		var rim:=PackedVector3Array()
		for spoke in 6:
			var angle:=spoke*TAU/6.
			var ridge:=(cos(angle)*side+sin(angle)*top)*radii[i]*rng.randf_range(.79,1.13)
			rim.append(pts[i]+ridge+(tangent*radii[i]*rng.randf_range(-.5,.51) if i in [0,pts.size()-1] else Vector3.ZERO))
		rows.append(rim)
	for i in rows.size()-1:
		for j in 6:
			var k:=(j+1)%6
			var base:Vector3=rows[i][j]
			var other:Vector3=rows[i][k]
			var next:Vector3=rows[i+1][j]
			var adjacent:Vector3=rows[i+1][k]
			var facing:=(base+other+next+adjacent)*.25-pts[i].lerp(pts[i+1],.5)
			var pigment:=bark.lerp(exposed,.45 if j in [2,3] else .06).darkened(.14 if j in [0,5,6] else 0.)
			face(out,base,other,next,facing,pigment)
			face(out,next,other,adjacent,facing,pigment.lightened(.04))
	cap(out,rows.front(),pts[0],pts[0]-pts[1],exposed.darkened(.12))
	cap(out,rows.back(),pts[-1],pts[-1]-pts[-2],exposed.lightened(.075))
