extends RefCounted
## Era-specific, material-batched fortifications. Gameplay dimensions live in Profile.
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
const Timber=preload("res://scripts/timber_fortifications.gd")
const TimberTowers=preload("res://scripts/timber_towers.gd")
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
## Vitsast punutis (võrgu UV-ga) ja pronks (kilbid).
const WATTLE=16
const BRONZE=17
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

	## Üksik kivi: esikülg on nelinurk (nurgad näo tasandis vastupäeva, vaadates +Z suunast), servad
	## kaldu tagaküljele. bulge > 0 punnitab esikülje keskelt välja (ümar maakivi, padjandiga plokk).
	func stone(kind:int,corners:Array,depth:float,bevel:float,bulge:=0.0) -> void:
		var center:Vector2=(corners[0]+corners[1]+corners[2]+corners[3])*.25
		var face:Array[Vector3]=[];var back:Array[Vector3]=[]
		for c:Vector2 in corners:
			var inset:Vector2=c+(center-c).limit_length(bevel)
			face.append(Vector3(inset.x,inset.y,depth));back.append(Vector3(c.x,c.y,0.0))
		if bulge>0.0:
			var top:=Vector3(center.x,center.y,depth+bulge)
			for i in 4:triangle(kind,face[i],face[(i+1)%4],top,Vector2(face[i].x,face[i].y),Vector2(face[(i+1)%4].x,face[(i+1)%4].y),center)
		else:quad(kind,face[0],face[1],face[2],face[3],Vector2(corners[1].x-corners[0].x,corners[3].y-corners[0].y))
		for i in 4:quad(kind,back[i],back[(i+1)%4],face[(i+1)%4],face[i])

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
	var wattle:=StandardMaterial3D.new();wattle.resource_name="fort_weave"
	wattle.albedo_texture=Painted.texture("weave",variant);wattle.albedo_color=Color(.8,.72,.6)
	wattle.roughness=1.;wattle.cull_mode=BaseMaterial3D.CULL_DISABLED;wattle.vertex_color_use_as_albedo=true
	var weave_normal:=Painted.texture("weave",variant).resource_path.replace(".png","_normal.png")
	if ResourceLoader.exists(weave_normal):wattle.normal_enabled=true;wattle.normal_texture=load(weave_normal);wattle.normal_scale=.9
	result.append(wattle)
	var bronze:=result[IRON].duplicate() as ShaderMaterial
	bronze.set_shader_parameter("tint",Color("b07c3e"));bronze.set_shader_parameter("metal",.8);bronze.set_shader_parameter("material_roughness",.55)
	result.append(bronze)
	palettes[key]=result;return result

static func create(building: Dictionary,age: int,neighbors: Array=[],detail:=true) -> Node3D:
	var root:=Node3D.new();root.name="HistoricalFortification";root.set_meta("fortification_model",true)
	var type:=str(building.type);var era:=Profile.era(building,age);var finish:=posmod(int(building.get("fortificationFinish",0)),3)
	var tier:=int(building.get("woodFortTierV1757",1));var sections:Array=[Vector2(-3.5,3.5)]
	if type in Profile.WALLS:sections=Walls.visible_spans(building,neighbors)
	for interval:Vector2 in sections:
		var length:=interval.y-interval.x
		# Kivi- ja pronksiaja ümartorn ehitatakse päris raadiusega (väike torn ei ole kokku surutud).
		var true_size:=type=="stonetower" and era<=1
		var radius_scale:=Profile.tower_radius(building)/4.35 if true_size else 1.0
		var key:="%s:%d:%d:%d:%.3f:%s:%.3f"%[type,era,tier,finish,length,detail,radius_scale]
		if not prototypes.has(key):
			var b:=MeshBuilder.new();var floor_y:=Profile.floor_height(building,age)
			if type in Profile.WALLS:wall(b,type,era,tier,length,floor_y,detail)
			elif type in Profile.TOWERS:tower(b,type,era,floor_y,detail,tier,radius_scale)
			else:gate(b,type,era,floor_y,detail)
			# Bound dynamic lengths; detached nodes keep their shared mesh alive.
			if prototypes.size()>512:prototypes.clear()
			prototypes[key]=b.finish(palette(era,finish,detail))
		var visual:=MeshInstance3D.new();visual.mesh=prototypes[key]
		visual.position.x=(interval.x+interval.y)*.5 if type in Profile.WALLS else 0.0
		if type in Profile.TOWERS and not Profile.small_tower(building) and not true_size:visual.scale=Vector3(Profile.tower_radius(building)/4.35,1,Profile.tower_radius(building)/4.35)
		if type in Profile.GATES and building.get("extendedPalisadeV166",false):visual.scale.x=2.0
		root.add_child(visual)
	return root

static func grain(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

## Kiviaeg: kuivlaotud maakivid (ümarad, eri suurusega, sidumata). Pronksiaeg: kükloopiline müür
## (suured hulknurksed plokid, kaldus vuugid, padjandiga esikülg). Hilisemad ajastud: tahutud kvaadrid.
static func dressed_face(b:MeshBuilder,at:Vector3,width:float,height:float,age:int,openings:Array=[]) -> void:
	if age==0:fieldstone_face(b,at,width,height,openings);return
	if age==1:cyclopean_face(b,at,width,height,openings);return
	ashlar_face(b,at,width,height,age,openings)

## Ava kohal lõigatakse kivi ristkülikuteks (nagu kvaadrid), muidu laotakse terve kivi.
static func cut_piece(rect:Rect2,openings:Array) -> Array[Rect2]:
	var pieces:Array[Rect2]=[rect]
	for hole:Rect2 in openings:
		var remaining:Array[Rect2]=[]
		for piece:Rect2 in pieces:
			if not piece.intersects(hole):remaining.append(piece);continue
			var overlap:=piece.intersection(hole)
			for cut:Rect2 in [Rect2(piece.position,Vector2(overlap.position.x-piece.position.x,piece.size.y)),Rect2(overlap.end.x,piece.position.y,piece.end.x-overlap.end.x,piece.size.y),Rect2(overlap.position.x,piece.position.y,overlap.size.x,overlap.position.y-piece.position.y),Rect2(overlap.position.x,overlap.end.y,overlap.size.x,piece.end.y-overlap.end.y)]:
				if cut.size.x>.012 and cut.size.y>.012:remaining.append(cut)
		pieces=remaining
	return pieces

static func fieldstone_face(b:MeshBuilder,at:Vector3,width:float,height:float,openings:Array=[]) -> void:
	var y:=0.0;var row:=0
	while y<height-.04:
		var h:=minf(.30+grain(row*7.7+width*.31)*.27,height-y)
		if height-y-h<.2:h=height-y
		var x:=-width*.5-grain(row*3.3)*.3;var i:=0
		while x<width*.5-.03:
			var w:=.34+grain(row*13.1+i*5.3+width*.7)*.62
			var left:=maxf(x,-width*.5);var right:=minf(x+w,width*.5)
			if width*.5-right<.16:right=width*.5
			var seed:=row*31.0+i*17.0+width
			var stone_h:=h*(.82+grain(seed+2.0)*.18)
			var rect:=Rect2(left+.025,y+.02,right-left-.05,stone_h-.04)
			b.color=Color.WHITE*(.78+grain(seed)*.34)
			if rect.size.x>.05 and rect.size.y>.05:
				if openings.any(func(hole):return rect.grow(.02).intersects(hole)):
					for piece:Rect2 in cut_piece(rect,openings):b.front_block(STONE,at+Vector3(piece.get_center().x,piece.get_center().y,0),Vector3(piece.size.x,piece.size.y,.07),.03)
				else:
					var j:=func(k:float)->float:return (grain(seed+k)-.5)
					var corners:=[Vector2(rect.position.x+j.call(3.)*.07,rect.position.y+j.call(4.)*.05),Vector2(rect.end.x+j.call(5.)*.07,rect.position.y+j.call(6.)*.05),Vector2(rect.end.x+j.call(7.)*.06,rect.end.y+j.call(8.)*.05),Vector2(rect.position.x+j.call(9.)*.06,rect.end.y+j.call(10.)*.05)]
					b.pose=b.pose*Transform3D(Basis.IDENTITY,at)
					b.stone(STONE,corners,.05+grain(seed+11.)*.06,minf(.09,minf(rect.size.x,rect.size.y)*.3),.04+grain(seed+12.)*.04)
					b.pose=b.pose*Transform3D(Basis.IDENTITY,-at)
			x+=w;i+=1
		y+=h;row+=1
	b.color=Color.WHITE

static func cyclopean_face(b:MeshBuilder,at:Vector3,width:float,height:float,openings:Array=[]) -> void:
	var y:=0.0;var row:=0
	while y<height-.04:
		var h:=minf(.72+grain(row*5.9+width*.17)*.44,height-y)
		if height-y-h<.35:h=height-y
		# Vuugid on kaldus ja naaberplokkidel ühised, nii et plokid sobituvad nagu Mükeene müüris.
		var joints:Array[float]=[];var slants:Array[float]=[]
		var x:=-width*.5-grain(row*2.1)*.8
		while x<width*.5:
			joints.append(x);slants.append((grain(row*19.0+joints.size()*3.7)-.5)*.42)
			x+=1.05+grain(row*11.0+joints.size()*2.3)*1.05
		joints.append(x);slants.append((grain(row*19.0+joints.size()*3.7)-.5)*.42)
		for i in joints.size()-1:
			var x0:=joints[i];var x1:=joints[i+1]
			var left:=maxf(x0,-width*.5);var right:=minf(x1,width*.5)
			if right-left<.08:continue
			var seed:=row*29.0+i*13.0+width
			var rect:=Rect2(left+.02,y+.018,right-left-.04,h-.036)
			b.color=Color.WHITE*(.82+grain(seed)*.26)
			if openings.any(func(hole):return rect.grow(.02).intersects(hole)) or x0< -width*.5 or x1>width*.5:
				for piece:Rect2 in cut_piece(rect,openings):b.front_block(STONE,at+Vector3(piece.get_center().x,piece.get_center().y,0),Vector3(piece.size.x,piece.size.y,.08),.05)
			else:
				var sl:=slants[i]*h;var sr:=slants[i+1]*h
				var corners:=[Vector2(rect.position.x-sl*.5,rect.position.y),Vector2(rect.end.x-sr*.5,rect.position.y),Vector2(rect.end.x+sr*.5,rect.end.y),Vector2(rect.position.x+sl*.5,rect.end.y)]
				b.pose=b.pose*Transform3D(Basis.IDENTITY,at)
				b.stone(STONE,corners,.07+grain(seed+4.)*.05,.06,.035+grain(seed+5.)*.03)
				b.pose=b.pose*Transform3D(Basis.IDENTITY,-at)
		y+=h;row+=1
	b.color=Color.WHITE

static func ashlar_face(b:MeshBuilder,at:Vector3,width:float,height:float,age:int,openings:Array=[]) -> void:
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

static func parapet(b: MeshBuilder,length: float,y: float,z: float,age: int,detail: bool) -> void:
	if age==0:
		# Kiviaeg: madal maakivist rinnatis ja välisküljel teravatipuline palkrinnatis (hambulisi
		# müürisakke tol ajal ei laotud).
		masonry(b,Vector3(0,y+.29,z),Vector3(length,.58,.44),age,detail)
		b.box(CAP,Vector3(0,y+.6,z),Vector3(length,.07,.47))
		if z<0.0:breastwork(b,length,y+.55,z-.05,.95,detail)
		return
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

## Teravatipuliste palkide rida (rinnatis) pikkusega length, alates kõrguselt y.
## Kauge vaate teravatipuline palkrida: kahepoolne sakiline riba punktist a punktini c (alus a.y),
## teeth tippu. Üks riba asendab kümneid palke.
static func teeth_band(b:MeshBuilder,a:Vector3,c:Vector3,height:float,teeth:int,tip:=.32) -> void:
	for i in teeth:
		var p:=a.lerp(c,float(i)/teeth);var q:=a.lerp(c,float(i+1)/teeth)
		var top:=Vector3.UP*height;var peak:=(p+q)*.5+Vector3.UP*(height+tip)
		b.color=Color.WHITE*(.8+grain(i*3.7+a.x)*.28)
		b.quad(WOOD,p,q,q+top,p+top,Vector2(p.distance_to(q),height))
		b.quad(WOOD,q,p,p+top,q+top,Vector2(p.distance_to(q),height))
		b.triangle(WOOD,p+top,q+top,peak);b.triangle(WOOD,q+top,p+top,peak)
	b.color=Color.WHITE

static func breastwork(b:MeshBuilder,length:float,y:float,z:float,height:float,detail:bool) -> void:
	if not detail:
		teeth_band(b,Vector3(-length*.5,y,z),Vector3(length*.5,y,z),height,maxi(2,ceili(length/.5)));return
	var count:=maxi(2,ceili(length/.27));var step:=length/count
	for i in count:
		var x:=-length*.5+(i+.5)*step
		b.color=Color.WHITE*(.8+grain(i*3.7+length)*.28)
		Timber.post(b,Vector3(x,y,z),height+(grain(i*5.1+length)-.5)*.16,step*.52,detail,true)
	b.color=Color.WHITE
	if detail:b.box(WOOD,Vector3(0,y+height*.55,z+.16),Vector3(length,.13,.1))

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

## Ümartorn kivi- ja pronksiajal. Kiviaeg: Jeeriko torni moodi kaldus kuivlaotud maakivitorn,
## peal palkrinnatis ja koonusjas õlgkatus. Pronksiaeg: nuraagi / Mükeene moodi kükloopiline torn,
## ülal välja ulatuvad kandekivid, kivirinnatis ja laudkatus värvitud vöödiga.
## Uks on +Z küljel (nagu navigatsioonis), müüride käigud ühenduvad ±X küljelt.
const ROUND_BASE:=4.2
const ROUND_TOP:=3.72

static func angle_hits(a0:float,a1:float,center:float,half:float) -> bool:
	var mid:=wrapf((a0+a1)*.5-center,-PI,PI)
	return absf(mid)<half+(a1-a0)*.5

## Kivid ümber silindri: read alates h0 kuni h1, raadius funktsioonist; välja jäetakse avad
## (nurga keskpunkt, poollaius nurgana, alumine ja ülemine kõrgus).
static func round_stones(b:MeshBuilder,age:int,h0:float,h1:float,radius:Callable,batter:float,holes:Array,seed:float) -> void:
	var saved:=b.pose
	var h:=h0;var row:=0
	while h<h1-.04:
		var course:=(.30+grain(row*7.7+seed)*.27) if age==0 else (.70+grain(row*5.9+seed)*.42)
		course=minf(course,h1-h)
		if h1-h-course<(.2 if age==0 else .32):course=h1-h
		var r: float=radius.call(h+course*.5)
		var theta:=grain(row*3.3+seed)*TAU;var end:=theta+TAU;var i:=0
		var slant_prev:=(grain(row*19.+seed)-.5)*.4
		while theta<end-.01:
			var w:=(.36+grain(row*13.1+i*5.3+seed)*.6) if age==0 else (1.0+grain(row*11.+i*2.3+seed)*1.0)
			var step:=minf(w/r,end-theta)
			if end-theta-step<.18/r:step=end-theta
			var skip:=false
			for hole:Array in holes:
				if h<float(hole[3]) and h+course>float(hole[2]) and angle_hits(theta,theta+step,float(hole[0]),float(hole[1])):skip=true;break
			var slant_next:=(grain(row*19.+(i+1)*3.7+seed)-.5)*.4
			if not skip:
				var phi:=theta+step*.5;var width:=step*r
				b.pose=saved*Transform3D(Basis(Vector3.UP,phi)*Basis(Vector3.RIGHT,-batter),Vector3(sin(phi)*r,h+course*.5,cos(phi)*r))
				var k:=row*31.0+i*17.0+seed
				b.color=Color.WHITE*((.78+grain(k)*.34) if age==0 else (.82+grain(k)*.26))
				var hw:=width*.5-.025;var hh:=course*.5-.02
				var corners: Array
				if age==0:
					var j:=func(n:float)->float:return grain(k+n)-.5
					hh*=.84+grain(k+2.)*.16
					corners=[Vector2(-hw+j.call(3.)*.07,-hh+j.call(4.)*.05),Vector2(hw+j.call(5.)*.07,-hh+j.call(6.)*.05),Vector2(hw+j.call(7.)*.06,hh+j.call(8.)*.05),Vector2(-hw+j.call(9.)*.06,hh+j.call(10.)*.05)]
					b.stone(STONE,corners,.05+grain(k+11.)*.06,minf(.09,minf(hw,hh)*.6),.04+grain(k+12.)*.04)
				else:
					var sl:=slant_prev*course;var sr:=slant_next*course
					corners=[Vector2(-hw-sl*.5,-hh),Vector2(hw-sr*.5,-hh),Vector2(hw+sr*.5,hh),Vector2(-hw+sl*.5,hh)]
					b.stone(STONE,corners,.07+grain(k+4.)*.05,.06,.035+grain(k+5.)*.03)
			slant_prev=slant_next
			theta+=step;i+=1
		h+=course;row+=1
	b.pose=saved;b.color=Color.WHITE

## Tüvikoonus (kaldus müüri tuum või katus): nurgavahemik a0..a1, kõrgused ja raadiused.
static func frustum(b:MeshBuilder,kind:int,a0:float,a1:float,h0:float,h1:float,r0:float,r1:float,segments:int,uv_scale:=Vector2.ONE) -> void:
	var steps:=maxi(1,ceili(segments*(a1-a0)/TAU))
	var slope:=Vector2(r0-r1,h1-h0).length()
	for i in steps:
		var a:=lerpf(a0,a1,float(i)/steps);var c:=lerpf(a0,a1,float(i+1)/steps)
		var p:=Vector3(sin(a)*r0,h0,cos(a)*r0);var q:=Vector3(sin(c)*r0,h0,cos(c)*r0)
		var t:=Vector3(sin(c)*r1,h1,cos(c)*r1);var u:=Vector3(sin(a)*r1,h1,cos(a)*r1)
		var ua:=a*r0*uv_scale.x;var uc:=c*r0*uv_scale.x
		b.triangle(kind,p,q,t,Vector2(ua,0),Vector2(uc,0),Vector2(uc,slope*uv_scale.y))
		b.triangle(kind,p,t,u,Vector2(ua,0),Vector2(uc,slope*uv_scale.y),Vector2(ua,slope*uv_scale.y))

static func round_tower(b:MeshBuilder,age:int,y:float,detail:bool,scale:=1.0) -> void:
	# scale < 1 ehitab väikese (pronksimüüri) torni päris mõõdus, mitte kokku surutud kivide ja uksega.
	var base_r:=ROUND_BASE*scale;var top_r0:=ROUND_TOP*scale
	var radius:=func(h:float)->float:return lerpf(base_r,top_r0,clampf(h/y,0.,1.))
	var batter:=atan2(base_r-top_r0,y)
	var door_half:=.74;var door_top:=2.32
	var door_angle:=(door_half+.06)/base_r
	var segments:=(28 if detail else 14) if scale>.8 else (20 if detail else 10)
	# vundament ja tuum (tuum täidab kivide vahed; kaugelt on ta ise müür)
	frustum(b,STONE,door_angle,TAU-door_angle,-1.1,.0,base_r+.32,base_r+.22,segments)
	var core:=MORTAR if detail else STONE
	var inset:=.06 if detail else 0.0
	frustum(b,core,door_angle,TAU-door_angle,0.,door_top,base_r-inset,float(radius.call(door_top))-inset,segments)
	frustum(b,core,0.,TAU,door_top,y,float(radius.call(door_top))-inset,top_r0-inset,segments)
	var holes:Array=[[0.,door_angle,-1.,door_top]]
	var slits:Array=[]
	if age==1:
		for a in [PI*.5+.55,PI,PI*1.5-.55]:slits.append(a);holes.append([a,.24/base_r,y*.48,y*.48+.95])
	if detail:round_stones(b,age,0.,y-.02,radius,batter,holes,17.0+age*5.0)
	# ukseava: sügav süvend, piidakivid ja sillus. Pronksiajal (nuraag) on silluse kohal kergendusaken.
	var front:=base_r+.05
	b.box(DARK,Vector3(0,door_top*.5,base_r-1.25),Vector3(door_half*2.,door_top,.05))
	for side in [-1,1]:
		b.box(MORTAR,Vector3(side*(door_half+.02),door_top*.5,base_r-.6),Vector3(.05,door_top,1.25))
		if age==0:b.front_block(STONE,Vector3(side*(door_half+.24),door_top*.5-.02,front-.06),Vector3(.5,door_top+.02,.42),.07)
		else:b.front_block(CAP,Vector3(side*(door_half+.27),door_top*.5,front-.05),Vector3(.56,door_top,.48),.05)
	b.box(MORTAR,Vector3(0,door_top-.02,base_r-.6),Vector3(door_half*2.,.05,1.25))
	if age==0:
		b.front_block(STONE,Vector3(0,door_top+.2,front-.02),Vector3(door_half*2.+1.2,.42,.52),.08)
	else:
		b.front_block(CAP,Vector3(0,door_top+.27,front),Vector3(door_half*2.+1.5*clampf(scale,.45,1.),.55,.6),.05)
		if detail:
			b.box(DARK,Vector3(0,door_top+.86,front-.05),Vector3(.5,.5,.1))
			for side in [-1,1]:b.front_block(CAP,Vector3(side*.42,door_top+.86,front-.02),Vector3(.3,.62,.34),.04)
			b.front_block(CAP,Vector3(0,door_top+1.28,front-.03),Vector3(1.3,.3,.4),.04)
	b.box(WALK,Vector3(0,.04,base_r+.2),Vector3(door_half*2.+.5,.08,.7))
	for a in slits:
		var r:=float(radius.call(y*.48+.47))
		var saved:=b.pose
		b.pose=saved*Transform3D(Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,-batter),Vector3(sin(a)*r,y*.48,cos(a)*r))
		b.box(DARK,Vector3(0,.47,-.1),Vector3(.16,.95,.05))
		for side in [-1,1]:b.front_block(CAP,Vector3(side*.2,.47,.02),Vector3(.2,1.0,.16),.03)
		b.front_block(CAP,Vector3(0,1.03,.03),Vector3(.68,.16,.2),.03)
		b.pose=saved
	# ülaosa: lame katuseterrass (ajalooliselt pole koonuskatusest märki), rinnatis müürikäigu avadega ±X
	var deck:=PackedVector2Array()
	for i in 24:deck.append(Vector2(sin(TAU*i/24.)*(top_r0+.05),cos(TAU*i/24.)*(top_r0+.05)))
	if age==0:
		# Jeeriko torn: kuivlaotud maakividest madal rinnatis, katteks lamedad kivid; savipõrand.
		stone_course(b,deck,y-.16,y,1.,1.,WALK,true)
		var wall_r:=top_r0-.02
		var passage:=.66/wall_r
		var gaps:Array=[[PI*.5,passage,y-1.,y+2.],[PI*1.5,passage,y-1.,y+2.]]
		frustum(b,core,0.,TAU,y,y+.78,wall_r-.04,wall_r-.08,segments)
		frustum(b,MORTAR if detail else STONE,TAU,0.,y,y+.78,wall_r-.5,wall_r-.52,segments)
		if detail:round_stones(b,0,y,y+.78,func(_h:float)->float:return wall_r,0.,gaps,29.0)
		frustum(b,CAP,0.,TAU,y+.78,y+.86,wall_r+.04,wall_r-.56,segments)
	else:
		# Nuraag: pikad konsoolkivid kannavad väljaulatuvat rinnatist; terrassil valmis signaaltule riit.
		var reach:=.5*minf(1.,scale*1.4)
		frustum(b,CAP,0.,TAU,y-.7,y-.42,top_r0+.02,top_r0+reach-.04,segments)
		if detail:
			var count:=maxi(14,roundi(TAU*top_r0/.6))
			for i in count:
				var a:=TAU*(i+.5)/count;var r:=top_r0
				var saved:=b.pose
				b.pose=saved*Transform3D(Basis(Vector3.UP,a),Vector3(sin(a)*r,y-.98,cos(a)*r))
				b.color=Color.WHITE*(.86+grain(i*3.1)*.22)
				b.front_block(CAP,Vector3(0,0,reach*.5-.04),Vector3(.34,.5,reach+.1),.04)
				b.pose=saved
			b.color=Color.WHITE
		var top_r:=top_r0+reach
		var parapet_r:=func(_h:float)->float:return top_r
		stone_course(b,deck,y-.42,y-.06,1.+reach/top_r0,1.+reach/top_r0,STONE)
		stone_course(b,deck,y-.12,y,1.,1.,WALK,true)
		var passage:=.62/top_r
		frustum(b,core,0.,TAU,y-.42,y+.95,top_r-.06,top_r-.06,segments)
		frustum(b,MORTAR if detail else STONE,TAU,0.,y,y+.95,top_r-.5,top_r-.5,segments)
		if detail:round_stones(b,1,y-.42,y+.95,parapet_r,0.,[[PI*.5,passage,y,y+2.],[PI*1.5,passage,y,y+2.]],41.0)
		frustum(b,CAP,0.,TAU,y+.95,y+1.09,top_r+.06,top_r-.56,segments)
		if detail and scale>.8:
			# signaaltule riit kiviringis (süüdatakse vaenlase lähenedes)
			var pit:=Vector3(0,y,-top_r0+1.05)
			for i in 9:
				var a:=TAU*i/9.
				var rock:=SphereMesh.new();rock.radius=.17;rock.height=.22;rock.radial_segments=6;rock.rings=3
				b.color=Color.WHITE*(.8+grain(i*2.7)*.25)
				b.primitive(STONE,rock,Transform3D(Basis(Vector3.UP,a),pit+Vector3(cos(a)*.55,.08,sin(a)*.55)))
			b.color=Color.WHITE*.9
			for i in 6:
				var a:=TAU*i/6.+.3
				b.bar(WOOD,pit+Vector3(cos(a)*.42,.05,sin(a)*.42),pit+Vector3(cos(a)*.06,.78,sin(a)*.06),.055,5)
			b.color=Color.WHITE

static func tower(b: MeshBuilder,type: String,age: int,y: float,detail: bool,tier:=1,scale:=1.0) -> void:
	if type=="watchtower":
		TimberTowers.tower(b,y,tier==Profile.TIMBER_SMALL,detail,age)
		return
	if age<=1:
		round_tower(b,age,y,detail,scale)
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

## Lahti avatud plankudest väravatiib (plangud, põiklauad ja diagonaaltugi); x = tiiva tasand.
static func plank_leaf(b:MeshBuilder,at:Vector3,side:int,height:float,width:float,age:int) -> void:
	var count:=6
	for i in count:
		var z:=at.z-width*.5+(i+.5)*width/count
		b.color=Color.WHITE*(.8+grain(i*4.1+side)*.26)
		b.box(WOOD,Vector3(at.x,height*.5+(grain(i*2.3)-.5)*.04,z),Vector3(.1,height-(grain(i*7.7)*.08 if age==0 else 0.),width/count-.012))
	b.color=Color.WHITE*.86
	var face:=at.x-side*.085
	for h in [.42,height-.45]:b.box(WOOD,Vector3(face,h,at.z),Vector3(.07,.16,width-.06))
	var lo:=Vector3(face,.5,at.z-width*.42);var hi:=Vector3(face,height-.52,at.z+width*.42)
	b.bar(WOOD,lo,hi,.06,5)
	if age==1:
		for h in [.42,height-.45]:
			for k in 3:b.bar(IRON,Vector3(face-side*.04,h,at.z-width*.38+k*width*.38),Vector3(face-side*.07,h,at.z-width*.38+k*width*.38),.035,6)
	b.color=Color.WHITE

## Kiviaja kivivärav: maakivist tornid, raske palksillus, palksild ja rinnatis, kolp sillusel ning
## kaks püstkivi (menhiri) värava ees.
static func stone_age_gate_top(b:MeshBuilder,y:float,depth:float,detail:bool) -> void:
	var front:=-depth-.5
	for k in 3:
		var z:=lerpf(front+.2,depth-.15,k/2.)
		b.color=Color.WHITE*(.82+grain(k*3.)*.2)
		b.bar(WOOD,Vector3(-3.5,y-.42,z),Vector3(3.5,y-.38,z),.24,8 if detail else 5)
	b.color=Color.WHITE
	Timber.deck(b,7.0,depth*2.+.6,y,detail)
	breastwork(b,7.0,y-.05,front,1.15,detail)
	b.box(WOOD,Vector3(0,y+.95,depth-.1),Vector3(7.0,.14,.13))
	for x in [-3.3,-1.1,1.1,3.3]:Timber.post(b,Vector3(x,y-.05,depth-.1),1.05,.09,detail)
	if detail:
		Timber.bucranium(b,Vector3(0,y-.55,front-.15),1.15)
		for side in [-1,1]:
			# Kaks püstkivi (menhiri) vastu piitade esikülge, mõlemal tõrvik.
			var saved:=b.pose
			var at:=Vector3(side*2.62,0,front-.5)
			b.color=Color.WHITE*.9
			b.pose=saved*Transform3D(Basis(Vector3.UP,PI+side*.12)*Basis(Vector3.FORWARD,side*.04),at)
			b.stone(STONE,[Vector2(-.36,-.3),Vector2(.34,-.3),Vector2(.2,2.62),Vector2(-.24,2.48)],.2,.12,.12)
			b.pose=saved*Transform3D(Basis(Vector3.UP,side*.12)*Basis(Vector3.FORWARD,side*.04),at)
			b.stone(STONE,[Vector2(-.34,-.3),Vector2(.36,-.3),Vector2(.24,2.48),Vector2(-.2,2.62)],.2,.12,.12)
			b.pose=saved
			b.color=Color.WHITE
			Timber.watch_torch(b,Vector3(side*1.98,2.35,front-.2),detail)

## Lame kujund: 2D-profiil (XY-tasandis) pressitakse z0..z1 vahele; nõgus profiil on lubatud.
static func profile_slab(b:MeshBuilder,kind:int,points:PackedVector2Array,z0:float,z1:float) -> void:
	var area:=0.0
	for i in points.size():area+=points[i].cross(points[(i+1)%points.size()])
	if area<0.0:points.reverse()
	var triangles:=Geometry2D.triangulate_polygon(points)
	for i in range(0,triangles.size(),3):
		var p:=points[triangles[i]];var q:=points[triangles[i+1]];var r:=points[triangles[i+2]]
		if (q-p).cross(r-p)<0.0:var swap:=q;q=r;r=swap
		b.triangle(kind,Vector3(p.x,p.y,z1),Vector3(q.x,q.y,z1),Vector3(r.x,r.y,z1),p,q,r)
		b.triangle(kind,Vector3(p.x,p.y,z0),Vector3(r.x,r.y,z0),Vector3(q.x,q.y,z0),p,r,q)
	for i in points.size():
		var p:=points[i];var q:=points[(i+1)%points.size()]
		b.quad(kind,Vector3(p.x,p.y,z0),Vector3(q.x,q.y,z0),Vector3(q.x,q.y,z1),Vector3(p.x,p.y,z1),Vector2(p.distance_to(q),z1-z0))

## Pühitsemissarved (Kreeta-Mükeene sümbol): U-kujuline kivi, kaks ülespoole kaarduvat sarve.
static func consecration_horns(b:MeshBuilder,at:Vector3,size:float,detail:bool) -> void:
	var outline:=[Vector2(-.5,0),Vector2(.5,0),Vector2(.5,.13),Vector2(.45,.2),Vector2(.47,.5),Vector2(.53,.76),Vector2(.5,.84),
		Vector2(.4,.76),Vector2(.33,.5),Vector2(.24,.32),Vector2(.12,.26),Vector2(0,.25),Vector2(-.12,.26),Vector2(-.24,.32),
		Vector2(-.33,.5),Vector2(-.4,.76),Vector2(-.5,.84),Vector2(-.53,.76),Vector2(-.47,.5),Vector2(-.45,.2),Vector2(-.5,.13)]
	if not detail:outline=[Vector2(-.5,0),Vector2(.5,0),Vector2(.52,.8),Vector2(.38,.8),Vector2(.24,.3),Vector2(-.24,.3),Vector2(-.38,.8),Vector2(-.52,.8)]
	var points:=PackedVector2Array()
	for point:Vector2 in outline:points.append(point*size)
	var saved:=b.pose;b.pose=saved*Transform3D(Basis.IDENTITY,at)
	profile_slab(b,CAP,points,-.17*size,.17*size)
	b.pose=saved

## Pronksiaja kivivärav Mükeene Lõvivärava eeskujul: monoliitne sillus, kergenduskolmnurk
## reljeefiga, kükloopilised piidad ja kivirinnatis.
static func lion_gate_top(b:MeshBuilder,y:float,depth:float,detail:bool) -> void:
	b.box(CAP,Vector3(0,y-.35,-.15),Vector3(6.75,.70,depth*2.+.76))
	b.front_block(CAP,Vector3(0,y-.2,-depth-.47),Vector3(4.2,.62,.5),.06)
	var face:float=-depth-.73
	b.triangle(EARTH,Vector3(-1.39,y+.1,face),Vector3(0,y+1.42,face),Vector3(1.39,y+.1,face))
	if detail:
		# kaks kivist lõvi kolonni kõrval (lihtsustatud reljeef) ja kolonn keskel
		b.box(CAP,Vector3(0,y+.66,face-.027),Vector3(.15,.86,.083))
		b.box(CAP,Vector3(0,y+1.1,face-.037),Vector3(.42,.1,.094))
		b.box(CAP,Vector3(0,y+.22,face-.037),Vector3(.67,.14,.094))
		for side in [-1,1]:
			b.box(CAP,Vector3(side*.56,y+.44,face-.033),Vector3(.43,.17,.078))
			b.bar(CAP,Vector3(side*.44,y+.45,face-.04),Vector3(side*.26,y+.74,face-.04),.071,5)
			b.bar(CAP,Vector3(side*.73,y+.47,face-.04),Vector3(side*.87,y+.22,face-.04),.065,5)
			b.bar(CAP,Vector3(side*.3,y+.76,face-.04),Vector3(side*.22,y+.98,face-.06),.06,5)
	b.box(WALK,Vector3(0,y-.06,0),Vector3(7,.12,depth*2.))
	for z in [-depth+.12,depth-.12]:
		masonry(b,Vector3(0,y+.45,z),Vector3(7.0,.9,.5),1,detail)
		b.box(CAP,Vector3(0,y+.95,z),Vector3(7.1,.12,.58))
	# Pühitsemissarved (Kreeta-Mükeene sümbol) piitade kohal ja tõrvikud värava esiküljel.
	for side in [-1,1]:
		consecration_horns(b,Vector3(side*2.62,y+1.01,-depth+.12),.95,detail)
		if detail:Timber.watch_torch(b,Vector3(side*2.02,2.5,-depth-.86),detail)

static func gate(b:MeshBuilder,type:String,age:int,y:float,detail:bool) -> void:
	if type=="woodgate":
		Timber.gate(b,y,detail,age)
		hipped_roof(b,Vector2(3.85,1.53),y+2.34,1.25 if age==0 else .95,THATCH if age==0 else ROOF,detail)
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
	for side in [-1,1]:
		var x:float=side*1.75
		if detail and age<=1:plank_leaf(b,Vector3(x,0,.58),side,2.48,1.48,age)
		else:
			b.box(WOOD,Vector3(x,1.24,.58),Vector3(.15,2.48,1.48))
			if detail:
				for h in [.43,1.92]:b.box(IRON,Vector3(x-side*.095,h,.58),Vector3(.05,.10,1.46))
	if detail:
		for i in 5:b.box(WALK,Vector3((i-2)*.70,.035,-depth+.23),Vector3(.69,.07,.80))
	if age<=1:
		if age==0:stone_age_gate_top(b,y,depth,detail)
		else:lion_gate_top(b,y,depth,detail)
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
