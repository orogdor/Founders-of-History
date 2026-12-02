extends RefCounted
## Era-specific, material-batched fortifications. Gameplay dimensions live in Profile.
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
static var prototypes: Dictionary={}
static var palettes: Dictionary={}
const STONE=0
const WOOD=1
const EARTH=2
const CAP=3
const IRON=4
const DARK=5

class MeshBuilder:
	extends RefCounted
	var surfaces: Dictionary={}
	func surface(kind: int) -> SurfaceTool:
		if not surfaces.has(kind):
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[kind]=st
		return surfaces[kind]
	func triangle(kind: int,a: Vector3,b: Vector3,c: Vector3,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.ONE) -> void:
		var st:=surface(kind);var normal:=(b-a).cross(c-a).normalized()
		# Godot's front faces use clockwise winding. Keep the outward normal
		# when reversing vertices so double-sided cloth is not lit from below.
		for vertex: Array in [[a,uv_a],[c,uv_c],[b,uv_b]]:
			st.set_normal(normal);st.set_uv(vertex[1]);st.add_vertex(vertex[0])
	func quad(kind: int,a: Vector3,b: Vector3,c: Vector3,d: Vector3,uv_size:=Vector2.ONE) -> void:
		triangle(kind,a,b,c,Vector2.ZERO,Vector2(uv_size.x,0),uv_size)
		triangle(kind,a,c,d,Vector2.ZERO,uv_size,Vector2(0,uv_size.y))
	func primitive(kind: int,mesh: Mesh,transform: Transform3D) -> void:
		# Keep one unindexed stream until finish(); append_from() would add
		# indices for primitives but leave later custom quads unreferenced.
		var arrays:=mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var st:=surface(kind)
		for i in indices.size() if not indices.is_empty() else vertices.size():
			var n:=indices[i] if not indices.is_empty() else i
			st.set_normal((transform.basis*normals[n]).normalized());st.set_uv(uvs[n]);st.add_vertex(transform*vertices[n])
	func bar(kind: int,a: Vector3,b: Vector3,radius: float,sides:=6) -> void:
		var cylinder:=CylinderMesh.new();cylinder.top_radius=radius*.9;cylinder.bottom_radius=radius;cylinder.height=a.distance_to(b);cylinder.radial_segments=sides;cylinder.rings=1
		primitive(kind,cylinder,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5))
	func box(kind: int,at: Vector3,size: Vector3,yaw:=0.0) -> void:
		var cube:=BoxMesh.new();cube.size=size;primitive(kind,cube,Transform3D(Basis(Vector3.UP,yaw),at))
	func ring(kind: int,radius: Vector2,y: float,thickness: float,segments: int,offset:=Vector3.ZERO,opening_half:=0.0) -> void:
		for i in segments:
			var a:=TAU*i/segments;var b:=TAU*(i+1)/segments
			if opening_half>0 and cos((a+b)*.5)>cos(opening_half):continue
			bar(kind,Vector3(sin(a)*radius.x,y,cos(a)*radius.y)+offset,Vector3(sin(b)*radius.x,y,cos(b)*radius.y)+offset,thickness,5)
	func finish(mats: Array[Material]) -> ArrayMesh:
		var mesh:=ArrayMesh.new()
		for kind: int in surfaces:
			var st: SurfaceTool=surfaces[kind];st.set_material(mats[kind]);st.generate_tangents();st.index();st.commit(mesh)
		return mesh

static func palette(age: int,finish: int) -> Array[Material]:
	var key:=Vector2i(age,finish)
	if palettes.has(key):return palettes[key]
	var result:Array[Material]=[]
	var stone_color:Color=Color(["bcb39e","c2aa86","d6d2c3"][finish])
	if age==3:stone_color=Color(["a3a39b","c6b28b","d9d4c2"][finish])
	if age>=5:stone_color=Color(["a6aaa6","b6ac8c","d0d1c9"][finish])
	for i in 6:
		var m:=StandardMaterial3D.new();m.roughness=1;m.metallic_specular=.12;m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.albedo_color=[stone_color,Color(["a48b6a","75634c","b5b2a1"][finish]),Color("77714e"),stone_color.lightened(.12),Color("5d6767"),Color("30302a")][i]
		var family:String=["stone","wood","earth","stone","metal","wood"][i]
		if i in [STONE,CAP]:
			if age==1:family="period_aegeanStone"
			elif age==2:family=["period_romanTravertine","designer_proc-limestone","period_romanStucco"][finish]
			elif age==3:family=["period_medievalMasonry","designer_proc-limestone","period_medievalLime"][finish]
			elif age==4:family="designer_proc-cutstone"
			elif age>=5:family="period_boardConcrete"
		if age==4 and finish==2 and i==STONE:family="brick";m.albedo_color=Color("aa8670")
		m.albedo_texture=Painted.texture(family,finish);m.uv1_triplanar=true;m.uv1_scale=Vector3.ONE*.45
		m.normal_texture=load("res://assets/painted/variants/%s_%d_normal.png"%[family,finish]);m.normal_enabled=true;m.normal_scale=.35
		if i==IRON:m.metallic=.55
		result.append(m)
	palettes[key]=result;return result

static func create(building: Dictionary,age: int,neighbors: Array=[],detail:=true) -> Node3D:
	var root:=Node3D.new();root.name="HistoricalFortification";root.set_meta("fortification_model",true)
	var type:=str(building.type);var era:=Profile.era(building,age);var finish:=posmod(int(building.get("fortificationFinish",0)),3)
	var tier:=int(building.get("woodFortTierV1757",1));var sections:Array=[Vector2(-3.5,3.5)]
	if type in Profile.WALLS:sections=Walls.visible_spans(building,neighbors)
	for interval:Vector2 in sections:
		var length:=interval.y-interval.x
		var key:="%s:%d:%d:%d:%.3f:%s"%[type,era,tier,finish,length,detail]
		if not prototypes.has(key):
			var b:=MeshBuilder.new();var floor_y:=Profile.floor_height(building,age)
			if type in Profile.WALLS:wall(b,type,era,tier,length,floor_y,detail)
			elif type in Profile.TOWERS:tower(b,type,era,floor_y,detail)
			else:gate(b,type,era,floor_y,detail)
			# Bound dynamic lengths; detached nodes keep their shared mesh alive.
			if prototypes.size()>512:prototypes.clear()
			prototypes[key]=b.finish(palette(era,finish))
		var visual:=MeshInstance3D.new();visual.mesh=prototypes[key]
		visual.position.x=(interval.x+interval.y)*.5 if type in Profile.WALLS else 0.0
		if type in Profile.TOWERS:visual.scale=Vector3(Profile.tower_radius(building)/4.35,1,Profile.tower_radius(building)/4.35)
		root.add_child(visual)
	return root

static func masonry(b: MeshBuilder,at: Vector3,size: Vector3,age: int,detail: bool) -> void:
	b.box(STONE,at,size)
	if not detail:return
	var courses:=maxi(1,roundi(size.y/(.78 if age==1 else .52)));var h:=size.y/courses
	var width:=1.35 if age==1 else .95
	for row in courses:
		var x:float=-size.x*.5-(width*.5 if row%2 else 0.0)
		while x<size.x*.5:
			var left:=maxf(x,-size.x*.5);var right:=minf(x+width,size.x*.5)
			if right-left>.06:
				for side in [-1,1]:
					b.box(CAP if (row+roundi(x/width))%7==0 else STONE,at+Vector3((left+right)*.5,(row+.5)*h-size.y*.5,side*(size.z*.5+.025)),Vector3(right-left-.035,h-.035,.09))
			x+=width

static func stakes(b: MeshBuilder,length: float,height: float,z: float,detail: bool,offset:=0.0) -> void:
	var count:=maxi(1,ceili(length/.31));var spacing:=length/count
	for i in count:
		var h:=height+sin(i*2.7)*.09;var log:=CylinderMesh.new();log.radial_segments=7 if detail else 5;log.rings=1;log.height=h+1.48;log.top_radius=spacing*.48;log.bottom_radius=spacing*.49
		var x:=offset-length*.5+(i+.5)*spacing
		b.primitive(WOOD,log,Transform3D(Basis.IDENTITY,Vector3(x,(h-.32)*.5-.9,z)))
		var tip:=CylinderMesh.new();tip.radial_segments=log.radial_segments;tip.rings=1;tip.height=.45;tip.top_radius=0;tip.bottom_radius=spacing*.48
		b.primitive(WOOD,tip,Transform3D(Basis.IDENTITY,Vector3(x,h-.16,z)))
	for y in [.65,height*.63]:b.box(WOOD,Vector3(offset,y,z+.2),Vector3(length,.17,.16))

static func parapet(b: MeshBuilder,length: float,y: float,z: float,age: int,detail: bool) -> void:
	b.box(STONE,Vector3(0,y+.23,z),Vector3(length,.46,.36))
	if age==1:
		masonry(b,Vector3(0,y+.63,z),Vector3(length,.46,.44),age,detail);return
	if age>=4:
		# Broad embrasures instead of medieval battlements.
		var count:=maxi(1,ceili(length/2.5))
		for i in count:b.box(EARTH if age==4 else STONE,Vector3(-length*.5+(i+.5)*length/count,y+.7,z),Vector3(length/count*.73,.55,.55))
		return
	var count:=maxi(1,ceili(length/1.15))
	for i in count:
		var x:float=-length*.5+(i+.5)*length/count
		b.box(STONE,Vector3(x,y+.76,z),Vector3(length/count*.62,.64,.42))
		b.box(CAP,Vector3(x,y+1.1,z),Vector3(length/count*.68,.10,.49))

static func wall(b: MeshBuilder,type: String,age: int,tier: int,length: float,y: float,detail: bool) -> void:
	if type=="palisade":
		stakes(b,length,y+.4,-.48,detail)
		if tier==2:
			b.box(WOOD,Vector3(0,y-.12,.62),Vector3(length,.24,2.1))
			for x in [-length*.36,length*.36]:
				b.bar(WOOD,Vector3(x,0,1.4),Vector3(x,y,1.4),.15)
				b.bar(WOOD,Vector3(x,.3,1.4),Vector3(x,y-.2,-.4),.11)
			b.box(WOOD,Vector3(0,y+.8,1.6),Vector3(length,.16,.15))
		return
	b.box(STONE,Vector3(0,-.9,0),Vector3(length,1.8,1.8))
	if age<=3:
		masonry(b,Vector3(0,y*.5,0),Vector3(length,y,1.8),age,detail)
		b.box(CAP,Vector3(0,y-.07,0),Vector3(length,.18,2.15))
		for z in [-.88,.88]:parapet(b,length,y,z,age,detail)
	else:
		# Battered revetment with an earthen core; concrete replaces masonry later.
		var lower:=1.05;var upper:=.65
		b.quad(STONE,Vector3(-length*.5,0,-lower),Vector3(length*.5,0,-lower),Vector3(length*.5,y,-upper),Vector3(-length*.5,y,-upper),Vector2(length,y))
		b.quad(STONE if age>=6 else EARTH,Vector3(length*.5,0,lower),Vector3(-length*.5,0,lower),Vector3(-length*.5,y,upper),Vector3(length*.5,y,upper),Vector2(length,y))
		b.box(EARTH if age<6 else STONE,Vector3(0,y-.08,0),Vector3(length,.16,1.35))
		for x in [-length*.5,length*.5]:b.box(STONE,Vector3(x,y*.5,0),Vector3(.06,y,1.5))
		if age<6:parapet(b,length,y,-.6,age,detail)
		else:
			b.box(CAP,Vector3(0,y+.22,-.62),Vector3(length,.44,.28))
			var count:=maxi(1,ceili(length/2.2))
			for i in range(count+1):
				var x:float=-length*.5+length*i/count
				b.box(CAP,Vector3(x,y*.5,-.88),Vector3(.16,y,.35))
				b.bar(IRON,Vector3(x,y+.4,-.65),Vector3(x,y+1,-.82),.035,4)
			for h in [.66,.93]:b.bar(IRON,Vector3(-length*.5,y+h,-.76),Vector3(length*.5,y+h,-.76),.018,4)

static func tower(b: MeshBuilder,type: String,age: int,y: float,detail: bool) -> void:
	if type=="watchtower":
		# A closed stockade base prevents an inserted tower opening a wall gap.
		stakes(b,8.7,2.5,-4.05,detail)
		for x in [-4.05,4.05]:
			b.box(WOOD,Vector3(x,1.15,0),Vector3(.30,2.3,8.1))
			for z in [-4.05,4.05]:b.bar(WOOD,Vector3(x,-1.8,z),Vector3(x,y+1.9,z),.23)
			b.bar(WOOD,Vector3(x,.4,-4),Vector3(x,y-.2,4),.14)
		for x in [-2.5,2.5]:stakes(b,3.65,2.5,4.05,detail,x)
		b.box(WOOD,Vector3(0,y-.15,0),Vector3(8.7,.3,8.7))
		for z in [-4.1,4.1]:b.box(WOOD,Vector3(0,y+.7,z),Vector3(8.6,.18,.18))
		for x in [-4.1,4.1]:b.box(WOOD,Vector3(x,y+.7,0),Vector3(.18,.18,8.6))
		for z in [-4.7,4.7]:b.quad(WOOD,Vector3(-4.7,y+1.9,z),Vector3(4.7,y+1.9,z),Vector3(4.7,y+3,0),Vector3(-4.7,y+3,0),Vector2(4,3))
		for i in 12:b.box(WOOD,Vector3(0,.15+i*y/12,3.7-i*.25),Vector3(1.3,.16,.32))
		return
	b.box(STONE,Vector3(0,-.9,0),Vector3(8.7,1.8,8.7))
	if age>=4:
		# Angular gun platform / low concrete blockhouse, not a castle turret.
		var ring: Array[Vector2]=[Vector2(-4.3,3.9),Vector2(4.3,3.9),Vector2(4.3,-1.7),Vector2(0,-4.3),Vector2(-4.3,-1.7)]
		for i in ring.size():
			var a:=ring[i];var c:=ring[(i+1)%ring.size()]
			b.quad(STONE,Vector3(a.x,0,a.y),Vector3(c.x,0,c.y),Vector3(c.x*.9,y,c.y*.9),Vector3(a.x*.9,y,a.y*.9),Vector2(a.distance_to(c),y))
			b.triangle(EARTH if age==4 else CAP,Vector3(0,y,0),Vector3(a.x*.9,y,a.y*.9),Vector3(c.x*.9,y,c.y*.9))
			var center:Vector2=(a+c)*.45;var angle:float=-atan2(c.y-a.y,c.x-a.x)
			b.box(STONE,Vector3(center.x,y+.38,center.y),Vector3(a.distance_to(c)*.67,.76,.55),angle)
		if age>=5:
			b.box(CAP,Vector3(0,y+1,0),Vector3(4.2,.3,3.4))
			for x in [-1.8,1.8]:b.box(STONE,Vector3(x,y+.4,0),Vector3(.45,1.1,3.1))
		return
	# Square ancient/medieval towers have a real recessed entrance and roof walk.
	for x in [-2.55,2.55]:masonry(b,Vector3(x,y*.5,0),Vector3(3.6,y,8.7),age,detail)
	masonry(b,Vector3(0,y*.5,-3.65),Vector3(1.5,y,1.4),age,detail)
	b.box(STONE,Vector3(0,(y+2.35)*.5,3.65),Vector3(1.5,y-2.35,1.4))
	b.box(DARK,Vector3(0,1.1,2.8),Vector3(1.45,2.2,.12))
	b.box(CAP,Vector3(0,y-.1,0),Vector3(9.0,.2,9.0))
	for z in [-4.25,4.25]:parapet(b,8.8,y,z,age,detail)
	for x in [-4.25,4.25]:
		b.box(STONE,Vector3(x,y+.28,0),Vector3(.4,.56,8.7))
		for z in [-3.6,-2.4,-1.2,0.0,1.2,2.4,3.6]:b.box(CAP,Vector3(x,y+.85,z),Vector3(.48,.8,.7))
	if detail:
		for x in [-2.7,2.7]:
			for h in [y*.4,y*.72]:
				b.box(DARK,Vector3(x,h,-4.41),Vector3(.16,.75,.03))
				b.box(CAP,Vector3(x,h-.44,-4.43),Vector3(.4,.12,.20))

static func gate(b: MeshBuilder,type: String,age: int,y: float,detail: bool) -> void:
	if type=="woodgate":
		for x in [-2.9,2.9]:
			stakes(b,1.2,y+.5,0,detail,x)
			b.bar(WOOD,Vector3(x,0,.4),Vector3(x,y+.3,.4),.22)
		b.box(WOOD,Vector3(0,y,0),Vector3(7,.35,1.6));b.box(WOOD,Vector3(0,y+.7,-.6),Vector3(7,.18,.18))
		return
	for x in [-2.65,2.65]:masonry(b,Vector3(x,(y-1.8)*.5,0),Vector3(1.7,y+1.8,2.05),age,detail)
	# Bronze Age lintel; later gateways retain a clear central passage.
	b.box(CAP,Vector3(0,y-.23,0),Vector3(7,.46,2.18))
	for z in [-.87,.87]:
		if age<5:parapet(b,7,y,z,age,detail)
		else:b.box(CAP,Vector3(0,y+.2,z),Vector3(7,.4,.32))
	if age in [2,3,4]:
		for i in 9:
			var a:float=PI*(i+.5)/9;var x:=cos(a)*1.7;var h:=2.25+sin(a)*.75
			b.box(CAP,Vector3(x,h,-1.08),Vector3(.45,.35,.16))
