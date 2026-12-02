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
const WALK=6
const MORTAR=7
const ROOF=8
const ROPE=9
const SURFACE=preload("res://scripts/fortification_surface.gdshader")

class MeshBuilder:
	extends RefCounted
	var surfaces: Dictionary={}
	var pose:=Transform3D.IDENTITY
	var color:=Color.WHITE
	func surface(kind: int) -> SurfaceTool:
		if not surfaces.has(kind):
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[kind]=st
		return surfaces[kind]
	func triangle(kind: int,a: Vector3,b: Vector3,c: Vector3,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.ONE) -> void:
		var st:=surface(kind);var normal:=(b-a).cross(c-a).normalized()
		# Godot's front faces use clockwise winding. Keep the outward normal
		# when reversing vertices so double-sided cloth is not lit from below.
		for vertex: Array in [[a,uv_a],[c,uv_c],[b,uv_b]]:
			st.set_normal((pose.basis*normal).normalized());st.set_color(color);st.set_uv(vertex[1]);st.add_vertex(pose*vertex[0])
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
			st.set_normal((pose.basis*transform.basis*normals[n]).normalized());st.set_color(color);st.set_uv(uvs[n]);st.add_vertex(pose*transform*vertices[n])
	func bar(kind: int,a: Vector3,b: Vector3,radius: float,sides:=6) -> void:
		var cylinder:=CylinderMesh.new();cylinder.top_radius=radius*.9;cylinder.bottom_radius=radius;cylinder.height=a.distance_to(b);cylinder.radial_segments=sides;cylinder.rings=1
		primitive(kind,cylinder,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5))
	func box(kind: int,at: Vector3,size: Vector3,yaw:=0.0) -> void:
		var cube:=BoxMesh.new();cube.size=size;primitive(kind,cube,Transform3D(Basis(Vector3.UP,yaw),at))
	func front_block(kind:int,at:Vector3,size:Vector3,bevel:=.028,yaw:=0.0) -> void:
		var saved:=pose;pose=pose*Transform3D(Basis(Vector3.UP,yaw),at)
		var x:=size.x*.5;var y:=size.y*.5;var z:=size.z*.5;var cut:=minf(bevel,minf(x,y)*.22)
		var back:Array[Vector3]=[Vector3(-x,-y,-z),Vector3(x,-y,-z),Vector3(x,y,-z),Vector3(-x,y,-z)]
		var face:Array[Vector3]=[Vector3(-x+cut,-y+cut,z),Vector3(x-cut,-y+cut,z),Vector3(x-cut,y-cut,z),Vector3(-x+cut,y-cut,z)]
		quad(kind,face[0],face[1],face[2],face[3],Vector2(size.x,size.y))
		for i in 4:quad(kind,back[i],back[(i+1)%4],face[(i+1)%4],face[i])
		pose=saved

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

static func palette(age: int,finish: int,detail:=true) -> Array[Material]:
	var key:=Vector3i(age,finish,int(detail))
	if palettes.has(key):return palettes[key]
	var result:Array[Material]=[]
	var stone_color:Color=Color(["c6bda4","b49e7a","aaa99e"][finish])
	if age==2:stone_color=Color(["d0c8ab","c0a682","e4decc"][finish])
	if age==3:stone_color=Color(["aaa99b","bca882","d8d5c8"][finish])
	if age>=5:stone_color=Color(["a1a7a4","b4ac96","cdd0ca"][finish])
	for i in 10:
		var m:=ShaderMaterial.new();m.shader=SURFACE
		var colors: Array[Color]=[stone_color,Color(["b8aa91","8f8170","b1b2a1"][finish]),Color("82734e"),stone_color.lightened(.11),Color("555c58"),Color("37352b"),Color("b8af97"),stone_color.darkened(.24),Color("9a885b"),Color("c3ad7a")]
		var family:String=["plaster","wood","earth","plaster","metal","wood","designer_proc-limestone","plaster","reed","linen"][i]
		if age==1 and i in [STONE,CAP]:family="period_aegeanPlaster"
		if age==4 and i==STONE:family="brick" if finish==2 else "designer_proc-cutstone"
		if age>=5 and i in [STONE,CAP,WALK]:family="period_boardConcrete"
		if i==WALK and age==4:family="earth";colors[i]=Color("9c8b62")
		if i==WALK and age<4:family="plaster"
		m.set_shader_parameter("tint",colors[i]);m.set_shader_parameter("paint",Painted.texture(family,finish));m.set_shader_parameter("relief",Painted.texture(family,finish,true))
		m.set_shader_parameter("texture_scale",.45 if i==WALK else .75 if i in [WOOD,ROOF] else .6)
		m.set_shader_parameter("neutralize",.75 if i==WOOD else .55 if i==ROOF else .25 if i in [EARTH,WALK] else .15 if age==4 and i==STONE else .9)
		if i==WALK and age<4:m.set_shader_parameter("paving",1.0)
		if i==WALK and age<4:m.set_shader_parameter("neutralize",.9)
		if not detail and i==STONE and age<=3:m.set_shader_parameter("distant_courses",1.0)
		m.set_shader_parameter("depth",.012 if i==WOOD else .022 if i==EARTH else .009 if i in [IRON,MORTAR] else .017)
		m.set_shader_parameter("weathering",.16 if i in [STONE,WOOD,EARTH] else .07)
		if i==IRON:m.set_shader_parameter("metal",.65);m.set_shader_parameter("material_roughness",.76)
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
			prototypes[key]=b.finish(palette(era,finish,detail))
		var visual:=MeshInstance3D.new();visual.mesh=prototypes[key]
		visual.position.x=(interval.x+interval.y)*.5 if type in Profile.WALLS else 0.0
		if type in Profile.TOWERS:visual.scale=Vector3(Profile.tower_radius(building)/4.35,1,Profile.tower_radius(building)/4.35)
		root.add_child(visual)
	return root

static func grain(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

static func dressed_face(b:MeshBuilder,at:Vector3,width:float,height:float,age:int,openings:Array=[]) -> void:
	var courses:=maxi(1,roundi(height/(.86 if age==1 else .58)));var h:=height/courses
	var block_width:=1.52 if age==1 else 1.24
	for row in courses:
		var x:float=-width*.5-(block_width*.5 if row%2 else 0.0);var index:=0
		while x<width*.5:
			var stone_w:=block_width*(.84+.32*grain(row*79+index*3.1+width));var left:=maxf(x,-width*.5);var right:=minf(x+stone_w,width*.5)
			if width*.5-right<.18:right=width*.5;stone_w=right-x
			if right-left>.04:
				var pieces:Array[Rect2]=[Rect2(left+.012,row*h+.014,right-left-.024,h-.028)]
				for hole:Rect2 in openings:
					var remaining:Array[Rect2]=[]
					for piece:Rect2 in pieces:
						if not piece.intersects(hole):remaining.append(piece);continue
						var overlap:=piece.intersection(hole)
						for cut:Rect2 in [Rect2(piece.position,Vector2(overlap.position.x-piece.position.x,piece.size.y)),Rect2(overlap.end.x,piece.position.y,piece.end.x-overlap.end.x,piece.size.y),Rect2(overlap.position.x,piece.position.y,overlap.size.x,overlap.position.y-piece.position.y),Rect2(overlap.position.x,overlap.end.y,overlap.size.x,piece.end.y-overlap.end.y)]:
							if cut.size.x>.012 and cut.size.y>.012:remaining.append(cut)
					pieces=remaining
				var noise:=grain(row*8.3+index*1.7);b.color=Color.WHITE*(.86+noise*.25)
				for piece:Rect2 in pieces:
					b.front_block(STONE,at+Vector3(piece.get_center().x,piece.get_center().y,0),Vector3(piece.size.x,piece.size.y,.055+noise*.025),.045 if age==1 else .024)
			x+=stone_w;index+=1
	b.color=Color.WHITE

static func masonry(b: MeshBuilder,at: Vector3,size: Vector3,age: int,detail: bool) -> void:
	b.box(MORTAR if detail else STONE,at,size)
	if not detail:return
	var saved:=b.pose
	for side in [-1,1]:
		b.pose=saved*Transform3D(Basis(Vector3.UP,PI if side<0 else 0.0),at+Vector3(0,-size.y*.5,side*(size.z*.5+.025)))
		dressed_face(b,Vector3.ZERO,size.x,size.y,age)
	b.pose=saved

static func band(b:MeshBuilder,at:Vector3,width:float,depth:float,height:=.16) -> void:
	b.box(CAP,at,Vector3(width,height,depth))
	b.box(CAP,at+Vector3(0,height*.55,0),Vector3(width-.08,.07,depth-.08))

static func facade(b:MeshBuilder,width:float,height:float,age:int,openings:Array,detail:bool) -> void:
	var xs:Array[float]=[-width*.5,width*.5];var ys:Array[float]=[0.,height]
	for hole:Rect2 in openings:
		xs.append(hole.position.x);xs.append(hole.end.x);ys.append(hole.position.y);ys.append(hole.end.y)
	xs.sort();ys.sort()
	for ix in range(xs.size()-1):
		for iy in range(ys.size()-1):
			var w:=xs[ix+1]-xs[ix];var h:=ys[iy+1]-ys[iy]
			if w<.005 or h<.005:continue
			var center:=Vector2((xs[ix]+xs[ix+1])*.5,(ys[iy]+ys[iy+1])*.5)
			if openings.any(func(hole):return hole.has_point(center)):continue
			b.box(MORTAR if detail else STONE,Vector3(center.x,center.y,0),Vector3(w,h,.70))
	if detail:dressed_face(b,Vector3(0,0,.375),width,height,age,openings)
	for hole:Rect2 in openings:
		var center:=hole.get_center();var w:=hole.size.x;var h:=hole.size.y
		# Splayed jambs and a shaded recess give slits real depth.
		b.box(DARK,Vector3(center.x,center.y,-.28),Vector3(w,h,.04))
		for side in [-1,1]:b.box(CAP,Vector3(center.x+side*(w*.5+.065),center.y,.36),Vector3(.13,h+.22,.14))
		b.box(CAP,Vector3(center.x,hole.end.y+.09,.38),Vector3(w+.42,.18,.23))
		b.box(CAP,Vector3(center.x,hole.position.y-.04,.40),Vector3(w+.28,.08,.28))

static func stakes(b: MeshBuilder,length: float,height: float,z: float,detail: bool,offset:=0.0) -> void:
	var count:=maxi(1,ceili(length/.31));var spacing:=length/count
	for i in count:
		var h:=height+sin(i*2.7)*.09;var log:=CylinderMesh.new();log.radial_segments=7 if detail else 5;log.rings=1;log.height=h+1.48;log.top_radius=spacing*.48;log.bottom_radius=spacing*.49
		var x:=offset-length*.5+(i+.5)*spacing
		b.primitive(WOOD,log,Transform3D(Basis.IDENTITY,Vector3(x,(h-.32)*.5-.9,z)))
		var tip:=CylinderMesh.new();tip.radial_segments=log.radial_segments;tip.rings=1;tip.height=.45;tip.top_radius=0;tip.bottom_radius=spacing*.48
		b.primitive(WOOD,tip,Transform3D(Basis.IDENTITY,Vector3(x,h-.16,z)))
	for y in [.65,height*.63]:
		b.box(WOOD,Vector3(offset,y,z+.2),Vector3(length,.21,.21))
		if detail:
			for i in range(1,count,3):
				var x:=offset-length*.5+(i+.5)*spacing
				for dy in [-.065,.065]:b.box(ROPE,Vector3(x,y+dy,z+.32),Vector3(.32,.035,.04))
	if detail:
		for i in maxi(1,ceili(length/3.2)):
			var x:=offset-length*.5+(i+.5)*length/maxi(1,ceili(length/3.2))
			b.bar(WOOD,Vector3(x-.9,.6,z+.23),Vector3(x+.9,height*.63,z+.23),.065,5)

static func parapet(b: MeshBuilder,length: float,y: float,z: float,age: int,detail: bool) -> void:
	masonry(b,Vector3(0,y+.24,z),Vector3(length,.48,.42),age,detail)
	b.box(CAP,Vector3(0,y+.5,z),Vector3(length,.09,.49))
	if age==1:
		masonry(b,Vector3(0,y+.73,z),Vector3(length,.40,.44),age,detail)
		b.box(CAP,Vector3(0,y+.96,z),Vector3(length,.12,.55));return
	if age>=4:
		var count:=maxi(1,roundi(length/2.5))
		for i in count:
			var x:float=-length*.5+(i+.5)*length/count
			b.box(EARTH if age==4 else STONE,Vector3(x,y+.76,z),Vector3(length/count*.70,.60,.65))
			b.box(CAP,Vector3(x,y+1.08,z),Vector3(length/count*.72,.10,.72))
		return
	var effective:=maxf(.3,length-.5);var count:=maxi(1,roundi(effective/1.5))
	for i in count:
		var x:float=-effective*.5+(i+.5)*effective/count;var w:=minf(effective/count*.67,1.08)
		if not detail:
			b.box(STONE,Vector3(x,y+.9,z),Vector3(w,.8,.54));continue
		masonry(b,Vector3(x,y+.86,z),Vector3(w,.69,.49),age,detail)
		b.box(CAP,Vector3(x,y+1.23,z),Vector3(w+.09,.12,.62))
		if detail and age==3 and w>.5:
			for side in [-1,1]:b.box(DARK,Vector3(x,y+.85,z+side*.30),Vector3(.07,.32,.014))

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
		band(b,Vector3(0,.18,0),length,1.98,.24)
		band(b,Vector3(0,y-.29,0),length,2.02,.16)
		b.box(WALK,Vector3(0,y-.07,0),Vector3(length,.14,2.15))
		for z in [-.88,.88]:parapet(b,length,y,z,age,detail)
	else:
		# Battered revetment with an earthen core; concrete replaces masonry later.
		var lower:=1.05;var upper:=.65
		b.quad(STONE,Vector3(-length*.5,0,-lower),Vector3(length*.5,0,-lower),Vector3(length*.5,y,-upper),Vector3(-length*.5,y,-upper),Vector2(length,y))
		b.quad(STONE if age>=6 else EARTH,Vector3(length*.5,0,lower),Vector3(-length*.5,0,lower),Vector3(-length*.5,y,upper),Vector3(length*.5,y,upper),Vector2(length,y))
		b.box(WALK,Vector3(0,y-.08,0),Vector3(length,.16,1.35))
		band(b,Vector3(0,.13,0),length,2.17,.20)
		for side in [-1,1]:
			b.box(CAP,Vector3(0,y-.09,side*.67),Vector3(length,.18,.18))
		if detail:
			for i in range(1,ceili(length/2.0)):
				var x:float=-length*.5+i*2.0
				b.bar(MORTAR,Vector3(x,.26,-1.03),Vector3(x,y-.2,-.69),.022,4)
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
		for z in [-4.7,4.7]:b.quad(ROOF,Vector3(-4.7,y+1.9,z),Vector3(4.7,y+1.9,z),Vector3(4.7,y+3,0),Vector3(-4.7,y+3,0),Vector2(4,3))
		b.bar(WOOD,Vector3(-4.8,y+3,0),Vector3(4.8,y+3,0),.12)
		for x in [-4.7,4.7]:
			for z in [-4.7,4.7]:b.bar(WOOD,Vector3(x,y+1.9,z),Vector3(x,y+3,0),.12)
		for i in 12:b.box(WOOD,Vector3(0,.15+i*y/12,3.7-i*.25),Vector3(1.3,.16,.32))
		return
	b.box(STONE,Vector3(0,-.9,0),Vector3(8.7,1.8,8.7))
	if age>=4:
		# Angular gun platform / low concrete blockhouse, not a castle turret.
		var ring: Array[Vector2]=[Vector2(-4.3,3.9),Vector2(4.3,3.9),Vector2(4.3,-1.7),Vector2(0,-4.3),Vector2(-4.3,-1.7)]
		for i in ring.size():
			var a:=ring[i];var c:=ring[(i+1)%ring.size()]
			b.quad(STONE,Vector3(a.x,0,a.y),Vector3(c.x,0,c.y),Vector3(c.x*.9,y,c.y*.9),Vector3(a.x*.9,y,a.y*.9),Vector2(a.distance_to(c),y))
			b.triangle(WALK,Vector3(0,y,0),Vector3(a.x*.9,y,a.y*.9),Vector3(c.x*.9,y,c.y*.9))
			var center:Vector2=(a+c)*.45;var angle:float=-atan2(c.y-a.y,c.x-a.x)
			b.box(STONE,Vector3(center.x,y+.38,center.y),Vector3(a.distance_to(c)*.67,.76,.55),angle)
			b.box(CAP,Vector3(center.x,y+.80,center.y),Vector3(a.distance_to(c)*.70,.12,.65),angle)
			b.box(CAP,Vector3(center.x,y-.1,center.y),Vector3(a.distance_to(c)*.91,.16,.35),angle)
			if detail:
				for t in [.25,.5,.75]:
					var point:Vector2=a.lerp(c,t)
					b.bar(MORTAR,Vector3(point.x,.2,point.y),Vector3(point.x*.9,y-.24,point.y*.9),.025,4)
		if age>=5:
			# Keep the central guard slots clear of the firing shelter.
			b.box(CAP,Vector3(0,y+2.35,-2.35),Vector3(3.8,.28,2.2))
			for x in [-1.6,1.6]:b.box(STONE,Vector3(x,y+1.1,-2.35),Vector3(.35,2.2,1.9))
			b.box(STONE,Vector3(0,y+.6,-3.15),Vector3(3.5,1.2,.35))
			b.box(STONE,Vector3(0,y+1.97,-3.15),Vector3(3.5,.48,.35))
		return
	if not detail:
		# The world map preserves the silhouette without hidden shell geometry.
		b.box(STONE,Vector3(0,y*.5,0),Vector3(8.7,y,8.7))
		b.box(DARK,Vector3(0,1.13,4.36),Vector3(1.48,2.26,.025))
		band(b,Vector3(0,y-.28,0),8.94,8.94,.18)
		b.box(WALK,Vector3(0,y-.07,0),Vector3(9.0,.14,9.0))
		for side in 4:
			b.pose=Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
			parapet(b,8.8,y,4.25,age,false)
			b.pose=Transform3D.IDENTITY
		return
	# Four masonry shells leave real entrances and deep, splayed arrow slits.
	for side in 4:
		var angle:=side*PI*.5;var direction:=Basis(Vector3.UP,angle)
		b.pose=Transform3D(direction,direction*Vector3(0,0,4.0))
		var holes:Array=[]
		if side==0:holes.append(Rect2(-.76,0,1.52,2.35))
		if age>=2:
			for x in [-2.5,2.5]:holes.append(Rect2(x-.12,y*.61,.24,.82))
		facade(b,8.7,y,age,holes,detail)
		# A heavier lower course, dressed corners and a restrained string course.
		for x in [-2.6,2.6]:band(b,Vector3(x,.18,.04),3.45,.85,.25)
		if side!=0:band(b,Vector3(0,.18,.04),1.75,.85,.25)
		b.box(CAP,Vector3(0,y*.42,.4),Vector3(8.7,.12,.14))
		if detail:
			var rows:=maxi(1,roundi(y/.63))
			for row in rows:
				for x in [-4.03,4.03]:
					b.front_block(CAP,Vector3(x,(row+.5)*y/rows,.40),Vector3(.64 if row%2==0 else .44,y/rows-.02,.13),.028)
		if side==0:
			b.box(WOOD,Vector3(0,1.12,-.12),Vector3(1.42,2.24,.15))
			for h in [.5,1.8]:b.box(IRON,Vector3(0,h,-.025),Vector3(1.34,.075,.035))
			b.box(IRON,Vector3(.48,1.07,.01),Vector3(.05,.21,.05))
		b.pose=Transform3D.IDENTITY
	band(b,Vector3(0,y-.28,0),8.94,8.94,.18)
	b.box(WALK,Vector3(0,y-.07,0),Vector3(9.0,.14,9.0))
	for side in 4:
		b.pose=Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		parapet(b,8.8,y,4.25,age,detail)
		b.pose=Transform3D.IDENTITY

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
		# A continuous elliptical arch with wedge-shaped voussoirs, not floating cubes.
		var spring:=2.5;var rise:=minf(.85,y-spring-.38);var segments:=11
		for i in segments:
			var a:=PI*i/segments;var c:=PI*(i+1)/segments
			var inner_a:=Vector2(cos(a)*1.8,spring+sin(a)*rise)
			var inner_c:=Vector2(cos(c)*1.8,spring+sin(c)*rise)
			var outer_a:=Vector2(cos(a)*2.12,spring+sin(a)*(rise+.34))
			var outer_c:=Vector2(cos(c)*2.12,spring+sin(c)*(rise+.34))
			b.color=Color.WHITE*(.95+grain(i)*.07)
			for z in [-1.09,1.09]:
				b.quad(CAP,Vector3(inner_a.x,inner_a.y,z),Vector3(inner_c.x,inner_c.y,z),Vector3(outer_c.x,outer_c.y,z),Vector3(outer_a.x,outer_a.y,z))
				b.quad(STONE,Vector3(outer_a.x,outer_a.y,z*.94),Vector3(outer_c.x,outer_c.y,z*.94),Vector3(outer_c.x,y-.25,z*.94),Vector3(outer_a.x,y-.25,z*.94))
			b.quad(CAP,Vector3(inner_a.x,inner_a.y,-1.09),Vector3(inner_a.x,inner_a.y,1.09),Vector3(inner_c.x,inner_c.y,1.09),Vector3(inner_c.x,inner_c.y,-1.09))
		b.color=Color.WHITE
		if detail:
			for side in [-1,1]:
				# Open leaves sit along the passage walls.
				b.box(WOOD,Vector3(side*1.72,1.15,.2),Vector3(.13,2.3,1.6))
				for h in [.42,1.85]:b.box(IRON,Vector3(side*1.64,h,.2),Vector3(.05,.11,1.55))
	elif age==1:
		b.box(CAP,Vector3(0,y-.55,0),Vector3(4.25,.4,2.16))
	for x in [-2.65,2.65]:band(b,Vector3(x,.16,0),1.83,2.20,.22)
