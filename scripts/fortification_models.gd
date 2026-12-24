extends RefCounted
## Era-specific, material-batched fortifications. Gameplay dimensions live in Profile.
const Finish=preload("res://scripts/tower_finish.gd")
const PeriodWalls=preload("res://scripts/period_walls.gd")
const Town=preload("res://scripts/town_parts.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
const Timber=preload("res://scripts/timber_fortifications.gd")
const Leaves=preload("res://scripts/gate_leaves.gd")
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
## Kiviaja kihid: õlgkatus (sama "reed" tekstuur nagu kiviaja onnidel), koorega tüved ja nahad.
const THATCH=10
const BARK=11
const HIDE=12
const TILES=13
const FIRED_TILE=16
const GRANITE=17
const TIMBER_BEAM=18
const BOARD=19
const SLATE=20
const STEEL=21
const BRICK=22
const SURFACE=preload("res://scripts/fortification_surface.gdshader")

class MeshBuilder:
	extends RefCounted
	var surfaces: Dictionary={}
	var pigments:Dictionary={}
	var curtain:Material
	var paint:=Color.WHITE
	func tower_paint(era:int,wood:bool,finish:int,detail:bool,strong:=false)->void:
		pigments=Finish.paint(era,strong)
		curtain=Finish.material(era,wood,finish,detail)
	var pose:=Transform3D.IDENTITY
	var color:=Color.WHITE
	func surface(kind: int) -> SurfaceTool:
		paint=color
		if pigments.has(kind):
			var c:Color=pigments[kind]
			paint=Color(c.r*color.r,c.g*color.g,c.b*color.b,c.a)
			kind=-1
		if not surfaces.has(kind):
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[kind]=st
		return surfaces[kind]
	func triangle(kind: int,a: Vector3,b: Vector3,c: Vector3,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.ONE) -> void:
		var st:=surface(kind);var normal:=(b-a).cross(c-a).normalized()
		# Godot's front faces use clockwise winding. Keep the outward normal
		# when reversing vertices so double-sided cloth is not lit from below.
		for vertex: Array in [[a,uv_a],[c,uv_c],[b,uv_b]]:
			st.set_normal((pose.basis*normal).normalized());st.set_color(paint);st.set_uv(vertex[1]);st.add_vertex(pose*vertex[0])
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
			st.set_normal((pose.basis*transform.basis*normals[n]).normalized());st.set_color(paint);st.set_uv(uvs[n]);st.add_vertex(pose*transform*vertices[n])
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
			var st:SurfaceTool=surfaces[kind]
			st.set_material(curtain if kind==-1 else mats[kind])
			if kind!=-1:st.generate_tangents()
			st.index()
			st.commit(mesh)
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
		var colors: Array[Color]=[stone_color,Color(["b8aa91","8f8170","b1b2a1"][finish]),Color("82734e"),stone_color.lightened(.11),Color("555c58"),Color("37352b"),Color("b8af97"),stone_color.darkened(.24),Color(["ae9472","85745f","aca695"][finish]),Color("c3ad7a")]
		var family:String=["plaster","wood","earth","plaster","metal","wood","designer_proc-limestone","plaster","wood","linen"][i]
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
		m.set_shader_parameter("weathering",.30 if detail and i in [STONE,EARTH] else .16 if i in [STONE,WOOD,EARTH] else .07)
		if i==IRON:m.set_shader_parameter("metal",.65);m.set_shader_parameter("material_roughness",.76)
		result.append(m)
	# Õlgkatus kasutab võrgu UV-d (kõrred jooksevad mööda katusekallet), mitte kolmtasandi projektsiooni.
	var variant:=posmod(finish*3+1,Painted.VARIANTS)
	for family:String in ["reed","bark","hide"]:
		var sm:=StandardMaterial3D.new();sm.resource_name="fort_"+family
		sm.albedo_texture=Painted.texture(family,variant)
		sm.albedo_color=Color(.82,.74,.62) if family=="bark" else Color(.86,.77,.6) if family=="reed" else Color(1,1,1)
		sm.roughness=.95;sm.cull_mode=BaseMaterial3D.CULL_DISABLED
		var normal:=Painted.texture(family,variant).resource_path.replace(".png","_normal.png")
		if ResourceLoader.exists(normal):sm.normal_enabled=true;sm.normal_texture=load(normal);sm.normal_scale=.8
		if family=="bark":sm.uv1_triplanar=true;sm.uv1_scale=Vector3(.85,.85,.85)
		result.append(sm)
	var tile:=StandardMaterial3D.new()
	tile.albedo_texture=Painted.texture("tile",variant);tile.albedo_color=Color(.64,.55,.48)
	tile.roughness=.92;result.append(tile)
	var flame:=ShaderMaterial.new()
	flame.shader=preload("res://scripts/city_fire.gdshader")
	result.append(flame)
	var blue:=result[WOOD].duplicate() as ShaderMaterial
	blue.set_shader_parameter("tint",Color("607da4"))
	result.append(blue)
	palettes[key]=result;return result

static func town_id(kind:String,tier:int)->String:
	match kind:
		"watchtower":return "Village" if tier==Profile.TIMBER_SMALL else "TimberTower"
		"stonetower":return "StoneTower"
		"woodgate":return "HighGate" if tier==2 else "WoodGate"
		"gatehouse":return "StoneGate"
		"palisade":return "LogsHedge" if tier==Profile.TIMBER_SMALL else "LogsTall" if tier==2 else "Logs"
		"stonewall":return "Curtain"
		"reinforced_wall":return "Rampart"
	return ""

static func create(building: Dictionary,age: int,neighbors: Array=[],detail:=true) -> Node3D:
	var root:=Node3D.new();root.name="HistoricalFortification";root.set_meta("fortification_model",true)
	var type:=str(building.type);var era:=Profile.era(building,age);var finish:=posmod(int(building.get("fortificationFinish",0)),3)
	var tier:=int(building.get("woodFortTierV1757",1));var sections:Array=[Vector2(-3.5,3.5)]
	if type in Profile.WALLS:
		sections=Walls.visible_spans(building,neighbors)
		if not OS.get_cmdline_user_args().has("--classic-homes"):
			PeriodWalls.build(root,sections,PeriodWalls.design(type,era,tier),finish,detail)
			return root
	if era<=1 and not OS.get_cmdline_user_args().has("--classic-homes"):
		var id:=town_id(type,tier)
		if not id.is_empty():
			for interval:Vector2 in sections:
				var span:=interval.y-interval.x
				if span<.001:continue
				var wall:bool=type in Profile.WALLS
				var count:=maxi(1,roundi(span/7.)) if wall else 1
				var scale:=Vector3.ONE
				if wall:scale.x=span/(7.*count)
				if type in Profile.GATES:scale.x=Profile.span(building)/7.
				if type=="stonetower":
					scale.x=Profile.tower_radius(building)/4.35
					scale.z=scale.x
					scale.y=Profile.floor_height(building,age)/5.6
				for j in count:
					var x:=interval.x+span*(j+.5)/count if wall else 0.
					Town.create(root,id,finish,detail,Vector3(x,0,0),scale)
			if detail and type in Profile.GATES:Leaves.hang(root,building,era,finish)
			return root
	for interval:Vector2 in sections:
		var length:=interval.y-interval.x
		var key:="%s:%d:%d:%d:%.3f:%s"%[type,era,tier,finish,length,detail]
		if not prototypes.has(key):
			var b:=MeshBuilder.new();var floor_y:=Profile.floor_height(building,age)
			if type in Profile.WALLS:wall(b,type,era,tier,length,floor_y,detail)
			elif type in Profile.TOWERS:
				b.tower_paint(era,type=="watchtower",finish,detail)
				tower(b,type,era,floor_y,detail,tier)
			else:
				b.tower_paint(era,type=="woodgate",finish,detail)
				gate(b,type,era,floor_y,detail)
			# Bound dynamic lengths; detached nodes keep their shared mesh alive.
			if prototypes.size()>512:prototypes.clear()
			prototypes[key]=b.finish(palette(era,finish,detail))
		var visual:=MeshInstance3D.new();visual.mesh=prototypes[key]
		visual.position.x=(interval.x+interval.y)*.5 if type in Profile.WALLS else 0.0
		if type=="stonetower":visual.scale=Vector3(Profile.tower_radius(building)/4.35,1,Profile.tower_radius(building)/4.35)
		if type in Profile.GATES and building.get("extendedPalisadeV166",false):visual.scale.x=2.0
		root.add_child(visual)
	if detail and type in Profile.GATES and not OS.get_cmdline_user_args().has("--classic-homes"):Leaves.hang(root,building,era,finish)
	return root

static func grain(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

# Faceted fieldstones have chipped corners and a few small pinning stones
# in the wider joints. The back stays inside the same opening-safe rectangle.
static func fieldstone(b:MeshBuilder,at:Vector3,w:float,h:float,seed:float)->void:
	var x:=w*.5
	var y:=h*.5
	var outline:=[Vector2(-1,-.63),Vector2(-.68,-1),Vector2(.71,-1),Vector2(1,-.65),
		Vector2(1,.66),Vector2(.67,1),Vector2(-.71,1),Vector2(-1,.68)]
	var corners:Array[Vector3]=[]
	var back:Array[Vector3]=[]
	var kind:=GRANITE if grain(seed+.3)<.24 else STONE
	for i in 8:
		var q:Vector2=outline[i]
		var point:=Vector3(q.x*x,q.y*y,0)
		back.append(at+point-Vector3.BACK*.034)
		point.x*=.817+.159*grain(seed+i)
		point.y*=.82+.156*grain(seed*5.+i)
		point.z=.038+.066*grain(seed+i*2.7)
		corners.append(at+point)
	var centre:=at+Vector3.BACK*.108
	for i in 8:
		var j:=(i+1)%8
		b.triangle(kind,centre,corners[i],corners[j])
		b.quad(kind,back[i],back[j],corners[j],corners[i])
	for i in 3:
		var f:=grain(seed+i*2.3)
		b.front_block(GRANITE if f<.5 else STONE,at+Vector3((i-1)*w*.36,-y+.019,.066),Vector3(w*(.12+f*.115),.056+f*.048,.084),.026)

static func dressed_face(b:MeshBuilder,at:Vector3,width:float,height:float,age:int,openings:Array=[],kind:=STONE,interior:=false) -> void:
	var cell:Vector2=Finish.SIZES[age] if b.curtain!=null else Vector2(1.52,.86) if age==1 else Vector2(1.24,.58)
	if interior:cell=Vector2(1.25,.56)
	elif age==5 and kind==GRANITE:cell=Vector2(.62,.27)
	elif age==4 and kind==EARTH:cell=Vector2(1.37,.54)
	var courses:=maxi(1,roundi(height/cell.y));var h:=height/courses
	var block_width:=cell.x
	var joint:=minf(.012,h*.033)
	for row in courses:
		var x:float=-width*.5-(block_width*.5 if row%2 else 0.0);var index:=0
		while x<width*.5:
			var stone_w:=block_width*(.84+.32*grain(row*79+index*3.1+width));var left:=maxf(x,-width*.5);var right:=minf(x+stone_w,width*.5)
			if width*.5-right<.18:right=width*.5;stone_w=right-x
			if right-left>.04:
				var pieces:Array[Rect2]=[Rect2(left+joint,row*h+joint,right-left-joint*2.,h-joint*2.)]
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
					var centre:=at+Vector3(piece.get_center().x,piece.get_center().y,0)
					if age==1 and not interior and b.curtain!=null and piece.size.x>.32 and piece.size.y>.31:
						fieldstone(b,centre,piece.size.x,piece.size.y,noise*34.)
					else:
						b.front_block(kind,centre,Vector3(piece.size.x,piece.size.y,.055+noise*.025),.045 if age==1 else .024)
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
		Timber.wall(b,length,y,tier,detail);return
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

# Faceted foundation and projecting stone courses share the tower's footprint.
static func stone_course(b:MeshBuilder,ring:PackedVector2Array,low:float,high:float,foot:float,head:float,kind:int,cap:=false,door:=false) -> void:
	for i in ring.size():
		var p:=ring[i];var q:=ring[(i+1)%ring.size()]
		var a:=Vector3(p.x*foot,low,p.y*foot);var c:=Vector3(q.x*foot,low,q.y*foot)
		var d:=Vector3(q.x*head,high,q.y*head);var e:=Vector3(p.x*head,high,p.y*head)
		if door and i==0:
			var foot_edge:=Vector3(-.78,low,a.z);var head_edge:=Vector3(-.78,high,e.z)
			b.quad(kind,a,foot_edge,head_edge,e)
			b.quad(kind,Vector3(.78,low,c.z),c,d,Vector3(.78,high,d.z))
		else:b.quad(kind,a,c,d,e)
		if cap and not (door and i==0):b.triangle(kind,Vector3(0,high,0),e,d)

# Hipped roof with a short ridge. UVs follow the fall of the tiles on each slope.
static func hipped_roof(b:MeshBuilder,half:Vector2,eave:float,rise:float,kind:int,detail:bool) -> void:
	var p:=Vector3(-half.x,eave,half.y);var q:=Vector3(half.x,eave,half.y)
	var r:=Vector3(half.x,eave,-half.y);var s:=Vector3(-half.x,eave,-half.y)
	var ridge:=half.x*.42
	var left:=Vector3(-ridge,eave+rise,0);var right:=Vector3(ridge,eave+rise,0)
	var slope:=Vector2(half.y,rise).length()
	b.quad(kind,p,q,right,left,Vector2(half.x,slope*.65))
	b.quad(kind,r,s,left,right,Vector2(half.x,slope*.65))
	b.triangle(kind,q,r,right,Vector2.ZERO,Vector2(half.y,0),Vector2(half.y*.5,slope*.65))
	b.triangle(kind,s,p,left,Vector2.ZERO,Vector2(half.y,0),Vector2(half.y*.5,slope*.65))
	b.box(WOOD,Vector3(0,eave-.085,0),Vector3(half.x*2,.17,half.y*2))
	if detail:
		b.bar(kind,left,right,.105)
		for corner:Vector3 in [p,q,r,s]:b.bar(kind,corner,left if corner.x<0 else right,.075)
		for side in [-1,1]:
			for x in range(-floori(half.x),floori(half.x)+1):
				b.box(WOOD,Vector3(x,eave-.17,side*(half.y-.19)),Vector3(.15,.16,.38))

# Pier-and-arch gallery. Open bays on both faces let the sentries see across
# the wall and leave their deck at its simulation height.
static func gallery_arcade(b:MeshBuilder,width:float,count:int,detail:bool) -> void:
	var bay:=width/count;var half_open:=bay*.36;var spring:=1.52;var rise:=.53
	for i in count+1:
		var x:float=-width*.5+i*bay
		var pier_width:=bay-2.*half_open
		var pier_top:=spring if detail else 2.07
		b.box(STONE,Vector3(x,pier_top*.5,0),Vector3(pier_width,pier_top,.34))
		if detail:b.box(CAP,Vector3(x,spring-.04,0),Vector3(pier_width+.13,.15,.44))
	b.box(CAP,Vector3(0,2.18,0),Vector3(width+bay*.30,.27,.42))
	if not detail:return
	for i in count:
		var x:float=-width*.5+(i+.5)*bay
		for j in 7:
			var a:=PI*j/7.;var c:=PI*(j+1)/7.
			var p:=Vector3(x+half_open*cos(a),spring+rise*sin(a),.18)
			var q:=Vector3(x+half_open*cos(c),spring+rise*sin(c),.18)
			b.quad(STONE,Vector3(q.x,2.12,.18),q,p,Vector3(p.x,2.12,.18))
			b.quad(STONE,Vector3(p.x,2.12,-.18),Vector3(p.x,p.y,-.18),Vector3(q.x,q.y,-.18),Vector3(q.x,2.12,-.18))
			b.quad(CAP,Vector3(p.x,p.y,-.18),p,q,Vector3(q.x,q.y,-.18))
	# Close the spandrels above the capitals between neighbouring arches.
	for i in count+1:
		b.box(STONE,Vector3(-width*.5+i*bay,1.86,0),Vector3(bay-2.*half_open,.68,.36))

static func gallery(b:MeshBuilder,half:Vector2,deck_y:float,rise:float,kind:int,detail:bool) -> void:
	var eave:=deck_y+2.47
	if kind==TILES:
		var saved:=b.pose
		var w:=half.x-.55;var d:=half.y-.57
		for side in 4:
			var face:=Basis(Vector3.UP,side*PI*.5)
			var length:float=w if side%2==0 else d
			var inset:float=d if side%2==0 else w
			b.pose=saved*Transform3D(face,face*Vector3(0,deck_y,inset))
			gallery_arcade(b,length*2.,3 if length>3.4 else 2,detail)
		b.pose=saved
		hipped_roof(b,half,eave-.06,rise,kind,detail)
		return
	for side in [-1,1]:
		var z:float=side*(half.y-.44)
		for x:float in [-half.x+.45,0.,half.x-.45]:
			b.box(WOOD,Vector3(x,deck_y+1.20,z),Vector3(.22,2.4,.22))
			if detail:
				for sign_ in [-1,1]:
					if absf(x+sign_*.47)>half.x-.25:continue
					b.bar(WOOD,Vector3(x,eave-.73,z),Vector3(x+sign_*.48,eave-.17,z),.075,5)
		b.box(WOOD,Vector3(0,eave-.22,z),Vector3(half.x*2-.45,.22,.24))
	if detail:
		# Timber shutters and kickboards run below the open lookout windows.
		for side in [-1,1]:
			for j in 3:b.box(WOOD,Vector3(0,deck_y+.22+j*.20,side*(half.y-.44)),Vector3(half.x*2.-.7,.17,.16))
	hipped_roof(b,half,eave,rise,kind,detail)

# Split a course at real openings. A decorative strip must never close a
# doorway or run through a firing slit, even at a stepped junction.
static func tower_course(b:MeshBuilder,kind:int,width:float,y:float,h:float,depth:float,holes:Array,unit:float)->void:
	var parts:=[Vector2(-width*.5,width*.5)]
	for opening:Rect2 in holes:
		if y+h*.5<opening.position.y-.12 or y-h*.5>opening.end.y+.16:continue
		var next:=[]
		for part:Vector2 in parts:
			if part.x<opening.position.x-.12:next.append(Vector2(part.x,minf(part.y,opening.position.x-.12)))
			if part.y>opening.end.x+.12:next.append(Vector2(maxf(part.x,opening.end.x+.12),part.y))
		parts=next
	for part:Vector2 in parts:
		var count:=maxi(1,roundi((part.y-part.x)/unit))
		var pitch:float=(part.y-part.x)/count
		if pitch<.045:continue
		for i in count:
			b.color=Color.WHITE*(.9+.15*grain(y*7.+i))
			b.front_block(kind,Vector3(part.x+pitch*(i+.5),y,.055),Vector3(pitch-.006,h,depth),.012)
	b.color=Color.WHITE

static func relieving_arch(b:MeshBuilder,hole:Rect2,era:int)->void:
	var radius:=hole.size.x*.53
	var kind:=FIRED_TILE if era==2 else CAP
	var spring:=Vector3(hole.get_center().x,hole.end.y+.115,.106)
	var count:=15 if era==2 else 11
	for i in count:
		var a:=PI*(i+.5)/count
		var depth:=.256 if i==count/2 else .198
		var axis:=Vector3(cos(a),sin(a),0)
		var saved:=b.pose
		b.pose=saved*Transform3D(Basis(Vector3.BACK,a-PI*.5),spring+axis*(radius+depth*.5))
		b.color=Color.WHITE*(.89+grain(i*4.3)*.18)
		b.front_block(CAP if i==count/2 else kind,Vector3.ZERO,Vector3(PI*(radius+.05)/count-.006,depth,.16),.017)
		b.pose=saved
	b.color=Color.WHITE

static func tower_trim(b:MeshBuilder,age:int,width:float,top:float,walk:float,holes:Array,strong:bool,detail:bool)->void:
	if age==2:
		# The curtain has two courses of tegulae at each levelling band.
		var breaks:=holes.duplicate()
		for opening:Rect2 in holes:
			if opening.position.y<.1 and opening.size.y>1.5:
				breaks.append(Rect2(opening.position.x-.12,opening.end.y,opening.size.x+.24,1.04))
		var bands:=4 if strong else 3
		for i in range(1,bands):
			var y:float=(walk-.15)*i/bands
			if detail:
				for dy in [-.044,.044]:tower_course(b,FIRED_TILE,width+.09,y+dy,.079,.13,breaks,.43+dy)
			else:tower_course(b,FIRED_TILE,width+.09,y,.15,.13,holes,width*2.)
	if not detail:return
	tower_course(b,GRANITE if age<5 else SLATE,width+.115,.18,.245,.178,holes,1.05)
	if age<5:
		tower_course(b,CAP,width+.13,walk-.266,.165,.161,holes,.78)
		tower_course(b,GRANITE if age==1 else CAP,width+.16,top-.305,.161,.196,holes,.72)
	for opening:Rect2 in holes:
		if opening.position.y<.1 and opening.size.y>1.5:
			if age in [2,3] and top>opening.end.y+1.25:
				relieving_arch(b,opening,age)
			elif age==1:
				b.front_block(GRANITE,Vector3(opening.get_center().x,opening.end.y+.23,.113),Vector3(opening.size.x+.81,.36,.225),.06)
		elif opening.size.y<1.4:
			b.front_block(CAP,Vector3(opening.get_center().x,opening.position.y-.073,.139),Vector3(opening.size.x+.39,.119,.237))
			if age>=4:
				for j in 3:
					b.box(STEEL,Vector3(opening.get_center().x,opening.end.y-.1-j*.081,.068),Vector3(opening.size.x,.043,.095))
	if age<=1:
		# Larger staggered quoins and small packing stones in a rough face.
		for i in floori(top/.76):
			b.front_block(GRANITE,Vector3(-width*.5+.14,.56+i*.76,.062),Vector3(.32+float(i%2)*.13,.53,.161),.064)
			for j in 2:
				b.front_block(STONE,Vector3(-width*.5+.083+j*.169,.245+i*.76,.068),Vector3(.162,.091,.16))
	elif age==3:
		var count:=maxi(1,roundi(width/.87))
		for i in count:
			var x:=width*((i+.5)/count-.5)
			if holes.any(func(h):return h.grow(.29).intersects(Rect2(x-.1,top-.85,.20,.8))):continue
			for step in 3:
				b.front_block(CAP,Vector3(x,top-.34-step*.16,.169-step*.052),Vector3(.224-step*.014,.16,.28-step*.047),.021)
			if i==1 and width>3.:
				b.box(SLATE,Vector3(x,top-.153,.26),Vector3(.25,.105,.63))
				for side in [-.115,.115]:b.box(CAP,Vector3(x+side,top-.092,.26),Vector3(.049,.156,.66))
	elif age==4:
		for i in range(1,ceili(top/.46)):
			b.front_block(GRANITE,Vector3(-width*.5+.164,.46*i,.08),Vector3(.48 if i%2 else .36,.43,.155))
	elif age==5:
		for x:float in [-width*.5+.24,width*.5-.24]:
			b.box(BRICK,Vector3(x,top*.5,.087),Vector3(.26,top,.147))
			b.front_block(CAP,Vector3(x,top-.24,.142),Vector3(.38,.17,.22))
			for y:float in [top*.29,top*.72]:
				b.box(IRON,Vector3(x,y,.173),Vector3(.19,.21,.038))
				b.bar(STEEL,Vector3(x,y,.188),Vector3(x,y,.222),.043)
	elif age==6:
		# Formwork joints and recessed tie sockets.
		for i in range(1,ceili(top/.81)):
			for x:float in [-width*.5+.24,width*.5-.24]:
				b.bar(SLATE,Vector3(x,i*.81-.275,.05),Vector3(x,i*.81-.275,.085),.036)

static func timber_trim(b:MeshBuilder,width:float,top:float,walk:float,holes:Array,era:int)->void:
	for y:float in [.32,walk-.187,top-.345]:
		tower_course(b,TIMBER_BEAM,width+.14,y,.17,.232,holes,width+1.)
	for side:float in [-1.,1.]:
		var x:=side*(width*.5-.19)
		b.box(TIMBER_BEAM,Vector3(x,top*.5,.093),Vector3(.229,top,.213))
		for y:float in [.32,walk-.187,top-.345]:
			if era<2:
				for j in 3:b.box(ROPE,Vector3(x,y+(j-1)*.063,.101),Vector3(.274,.047,.271))
			else:
				b.box(IRON,Vector3(x,y,.10),Vector3(.25,.177,.242))
				for dx in [-.06,.06]:b.bar(STEEL,Vector3(x+dx,y,.206),Vector3(x+dx,y,.253),.024)
		for upper:float in [walk-.19,top-.36]:
			var run:=minf(width*.21,1.09)
			var corner:=Vector3(x,upper-run,.12)
			var end:=Vector3(x-side*run,upper,.12)
			var box:=Rect2(Vector2(corner.x,corner.y),Vector2.ZERO).expand(Vector2(end.x,end.y)).grow(.125)
			if holes.any(func(h):return h.intersects(box)):continue
			b.bar(TIMBER_BEAM,corner,end,.108,8)
			for t in [.14,.86]:
				var pin:=corner.lerp(end,t)+Vector3.BACK*.102
				b.bar(WOOD if era<2 else STEEL,pin,pin+Vector3.BACK*.055,.034,6)

static func masonry_tower(b:MeshBuilder,age:int,y:float,detail:bool) -> void:
	var ring:=PackedVector2Array([Vector2(-2.8,3.55),Vector2(2.8,3.55),Vector2(4.12,2.32),Vector2(4.12,-2.4),Vector2(2.8,-3.65),Vector2(-2.8,-3.65),Vector2(-4.12,-2.4),Vector2(-4.12,2.32)])
	if age==3:
		# Flat gorge against the town and a rounded face outside the curtain.
		ring=PackedVector2Array([Vector2(-3.95,3.35),Vector2(3.95,3.35),Vector2(4.10,-.45)])
		for i in range(1,9):
			var angle:=i*PI/8.
			ring.append(Vector2(4.10*cos(angle),-.45-3.8*sin(angle)))
	stone_course(b,ring,-1.1,.3,1.07,1.07,STONE,false,true)
	stone_course(b,ring,.3,1.1,1.07,1.,STONE,true,true)
	var saved:=b.pose
	for i in ring.size():
		var a:=ring[i];var c:=ring[(i+1)%ring.size()]
		var mid:Vector2=(a+c)*.5;var width:=a.distance_to(c)
		b.pose=saved*Transform3D(Basis(Vector3.UP,-(c-a).angle()),Vector3(mid.x,0,mid.y))
		var holes:Array=[]
		if i==0:holes.append(Rect2(-.71,0,1.42,2.28))
		elif width>2.4:holes.append(Rect2(-.16,y*.55,.32,.90))
		if detail:
			facade(b,width+.10,y-.2,age,holes,true)
			if i==0:
				b.box(CAP,Vector3(0,.085,.42),Vector3(1.62,.17,.84))
				# Show the inward-opening leaf against the jamb.
				for j in 6:b.box(WOOD,Vector3(.68,1.10,-.10-j*.23),Vector3(.15,2.20,.216))
				for h in [.55,1.69]:b.box(IRON,Vector3(.59,h,-.68),Vector3(.05,.09,1.27))
		else:
			b.box(STONE,Vector3(0,y*.5,0),Vector3(width+.1,y,.70))
			for hole:Rect2 in holes:
				b.box(DARK,Vector3(hole.get_center().x,hole.get_center().y,.36),Vector3(hole.size.x,hole.size.y,.025))
		if detail:
			b.pose=b.pose*Transform3D(Basis.IDENTITY,Vector3(0,0,.359))
			tower_trim(b,age,width,y,Profile.floor_height({"type":"stonewall"},age),holes,false,true)
		b.pose=saved
	stone_course(b,ring,y-.43,y-.12,1.03,1.12,CAP)
	stone_course(b,ring,y-.12,y,1.12,1.12,WALK,true)
	for i in ring.size():
		var a:=ring[i]*1.055;var c:=ring[(i+1)%ring.size()]*1.055
		var mid:Vector2=(a+c)*.5;var width:=a.distance_to(c)
		b.pose=saved*Transform3D(Basis(Vector3.UP,-(c-a).angle()),Vector3(mid.x,y,mid.y))
		b.box(STONE,Vector3(0,.33,0),Vector3(width+.09,.66,.4))
		if age==3:
			var count:=maxi(1,roundi(width/1.5))
			for j in count:
				var x:=((j+.5)/count-.5)*width
				b.box(STONE,Vector3(x,.95,0),Vector3(width/count*.62,.65,.45))
				if detail:b.box(CAP,Vector3(x,1.31,0),Vector3(width/count*.62+.08,.10,.53))
		else:b.box(CAP,Vector3(0,.68,0),Vector3(width+.12,.12,.48))
		b.pose=saved
	if age<=2:
		var roof_kind:=TILES if age==2 else ROOF
		gallery(b,Vector2(4.45,3.95) if age==2 else Vector2(3.85,3.25),y,1.55 if age==2 else 1.25,roof_kind,detail)

static func tower(b: MeshBuilder,type: String,age: int,y: float,detail: bool,tier:=1) -> void:
	if type=="watchtower":
		Timber.watch_tower(b,y,tier==Profile.TIMBER_SMALL,detail)
		return
	if age>=4:
		# Angular gun platform / low concrete blockhouse, not a castle turret.
		var ring: Array[Vector2]=[Vector2(-4.3,3.9),Vector2(4.3,3.9),Vector2(4.3,-1.7),Vector2(0,-4.3),Vector2(-4.3,-1.7)]
		stone_course(b,PackedVector2Array(ring),-1.1,.0,1.,1.,STONE)
		for i in ring.size():
			var a:=ring[i];var c:=ring[(i+1)%ring.size()]
			b.quad(STONE,Vector3(a.x,0,a.y),Vector3(c.x,0,c.y),Vector3(c.x*.9,y,c.y*.9),Vector3(a.x*.9,y,a.y*.9),Vector2(a.distance_to(c),y))
			b.triangle(WALK,Vector3(0,y,0),Vector3(a.x*.9,y,a.y*.9),Vector3(c.x*.9,y,c.y*.9))
			var center:Vector2=(a+c)*.45;var angle:float=-atan2(c.y-a.y,c.x-a.x)
			b.box(STONE,Vector3(center.x,y+.38,center.y),Vector3(a.distance_to(c)*.67,.76,.55),angle)
			b.box(CAP,Vector3(center.x,y+.80,center.y),Vector3(a.distance_to(c)*.70,.12,.65),angle)
			b.box(CAP,Vector3(center.x,y-.1,center.y),Vector3(a.distance_to(c)*.91,.16,.35),angle)
			if detail:
				# Tie plates and battered corner stones on detached redoubts.
				var tangent:Vector2=a.direction_to(c)
				var outward:Vector2=-tangent.orthogonal()
				for row in range(1,ceili(y/.48)):
					var t:=row*.48/y
					var anchor:Vector2=a.lerp(c,.08)*(1.-.1*t)+outward*.027
					b.box(GRANITE if age==4 else BRICK if age==5 else SLATE,Vector3(anchor.x,t*y,anchor.y),Vector3(.39 if age<6 else .101,.42 if age<6 else .102,.134),angle)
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
	masonry_tower(b,age,y,detail)

static func gate(b:MeshBuilder,type:String,age:int,y:float,detail:bool) -> void:
	if type=="woodgate":
		Timber.gate(b,y,detail)
		hipped_roof(b,Vector2(3.85,1.53),y+2.34,.95,THATCH if age==0 else ROOF,detail)
		return
	var depth:=1.52 if age<=3 else 1.12
	for side in [-1,1]:
		var x:float=side*2.65
		masonry(b,Vector3(x,(y-1.)*.5,0),Vector3(1.7,y+1.,depth*2.),age,detail)
		band(b,Vector3(x,.14,0),1.82,depth*2.+.24,.22)
		if age<=3:
			# The gate face projects beyond the curtain, so the portal reads from above.
			masonry(b,Vector3(x,y*.47,-depth-.23),Vector3(1.61,y*.94,.50),age,detail)
			band(b,Vector3(x,2.39,-.18),1.86,depth*2.+.74,.18)
	# Timber leaves are hooked open against the jambs on the town side.
	for side in [-1,1] if not detail else []:
		var x:float=side*1.75
		b.box(WOOD,Vector3(x,1.24,.58),Vector3(.15,2.48,1.48))
		if detail:
			for h in [.43,1.92]:b.box(IRON,Vector3(x-side*.095,h,.58),Vector3(.05,.10,1.46))
	if detail:
		for i in 5:b.box(WALK,Vector3((i-2)*.70,.035,-depth+.23),Vector3(.69,.07,.80))
	if age<=1:
		b.box(CAP,Vector3(0,y-.35,-.15),Vector3(6.75,.70,depth*2.+.76))
		if age==1:
			# A broad lower lintel and a triangular relief panel on the
			# approach side of the gate, after the Lion Gate at Mycenae.
			b.box(CAP,Vector3(0,y-.20,-depth-.47),Vector3(3.84,.49,.48))
			var face:float=-depth-.73
			b.triangle(EARTH,Vector3(-1.39,y+.08,face),Vector3(0,y+1.32,face),Vector3(1.39,y+.08,face))
			if detail:
				b.box(CAP,Vector3(0,y+.61,face-.027),Vector3(.14,.81,.083))
				b.box(CAP,Vector3(0,y+.20,face-.037),Vector3(.67,.14,.094))
				for side in [-1,1]:
					b.box(CAP,Vector3(side*.56,y+.42,face-.033),Vector3(.43,.17,.078))
					b.bar(CAP,Vector3(side*.44,y+.43,face-.04),Vector3(side*.26,y+.70,face-.04),.071,5)
					b.bar(CAP,Vector3(side*.73,y+.45,face-.04),Vector3(side*.87,y+.20,face-.04),.065,5)

		for side in [-1,1]:
			for step in 3:
				var width:=1.30+step*.45
				b.box(STONE,Vector3(side*(2.38-step*.34),y+.21+step*.41,-depth+.10),Vector3(width,.42,.85))
		b.box(CAP,Vector3(0,y+1.39,-depth+.10),Vector3(4.45,.32,.98))
		b.box(WALK,Vector3(0,y-.06,0),Vector3(7,.12,depth*2.))
		for side in [-1,1]:b.box(CAP,Vector3(side*2.82,y+.42,.24),Vector3(1.16,.84,depth*2.-.35))
		return
	if age in [2,3,4]:
		var spring:=2.46;var rise:=minf(1.1,y-spring-.4);var segments:=13
		for i in segments:
			var a:=PI*i/segments;var c:=PI*(i+1)/segments
			var ia:=Vector2(cos(a)*1.80,spring+sin(a)*rise)
			var ic:=Vector2(cos(c)*1.80,spring+sin(c)*rise)
			var oa:=Vector2(cos(a)*2.19,spring+sin(a)*(rise+.39))
			var oc:=Vector2(cos(c)*2.19,spring+sin(c)*(rise+.39))
			for side in [-1,1]:
				var front:float=side*(depth+.23+(.07 if i==6 else 0.))
				b.color=Color.WHITE*(.90+grain(i)*.16)
				var p:=Vector3(ia.x,ia.y,front);var q:=Vector3(ic.x,ic.y,front)
				var r:=Vector3(oc.x,oc.y,front);var s:=Vector3(oa.x,oa.y,front)
				if side<0:b.quad(CAP,p,q,r,s)
				else:b.quad(CAP,s,r,q,p)
				var z:float=side*depth
				# Return the projecting arch stones into the masonry behind them.
				if side<0:b.quad(CAP,s,r,Vector3(oc.x,oc.y,z),Vector3(oa.x,oa.y,z))
				else:b.quad(CAP,r,s,Vector3(oa.x,oa.y,z),Vector3(oc.x,oc.y,z))
				var top_a:=Vector3(oa.x,y,z);var top_c:=Vector3(oc.x,y,z)
				var base_a:=Vector3(oa.x,oa.y,z);var base_c:=Vector3(oc.x,oc.y,z)
				if side<0:b.quad(STONE,base_a,base_c,top_c,top_a)
				else:b.quad(STONE,top_a,top_c,base_c,base_a)
			b.color=Color.WHITE
			b.quad(CAP,Vector3(ia.x,ia.y,-depth-.23),Vector3(ia.x,ia.y,depth+.23),Vector3(ic.x,ic.y,depth+.23),Vector3(ic.x,ic.y,-depth-.23))
	else:b.box(STONE,Vector3(0,y-.26,0),Vector3(7,.52,depth*2.))
	b.box(WALK,Vector3(0,y-.075,0),Vector3(7.16,.15,depth*2.+.24))
	for z in [-depth,depth]:
		b.box(STONE,Vector3(0,y+.32,z),Vector3(7.06,.64,.36))
		b.box(CAP,Vector3(0,y+.67,z),Vector3(7.2,.1,.46))
	if age==2:
		gallery(b,Vector2(3.82,depth+.71),y,1.08,TILES,detail)
	elif age==3:
		for side in [-1,1]:
			for z in [-depth-.05,depth+.05]:
				for i in 2:b.box(STONE,Vector3(side*(2.05+i*.95),y+1.04,z),Vector3(.65,.72,.51))
			var pier:=CylinderMesh.new();pier.bottom_radius=.84;pier.top_radius=.76;pier.height=y+1.38;pier.radial_segments=8;pier.rings=0
			b.primitive(STONE,pier,Transform3D(Basis.IDENTITY,Vector3(side*2.76,(y+1.38)*.5,-depth-.1)))
	elif age>=5:
		for side in [-1,1]:b.box(CAP,Vector3(side*2.75,y+.8,0),Vector3(1.32,.26,depth*2.+.4))
