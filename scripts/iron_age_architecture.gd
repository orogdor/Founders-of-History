extends RefCounted
const Sections=preload("res://scripts/envelope_profiles.gd")
const Kit=preload("res://scripts/iron_age_mesh.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Mason=preload("res://scripts/bronze_home_structure.gd")
const WallJoints=preload("res://scripts/house_wall_joints.gd")
const DomesticYard=preload("res://scripts/house_domestic_yard.gd")

static func tiled_roof(model:Node3D,room:Dictionary,design:Dictionary,height:float) -> bool:
	var form:String=design.get("roofForm","gable")
	if room.type!="rect" or form not in ["hip","gable","pediment"] or design.get("roofMat","") not in ["tile","romanTile"]:return false
	if model.residential and form!="pediment" and Sections.attached_row(design):return false
	var a:Vector3=model.local(Geo.point(room.a))
	var b:Vector3=model.local(Geo.point(room.b))
	var tall:=Mason.room_height(room,height)
	if room.has("shedHigh"):
		shed_roof(model,room,design,tall)
		return true
	var rotate:=absf(b.x-a.x)<absf(b.z-a.z)
	var section:=Sections.get_section(str(design.get("wallStyle","romanStucco")))
	var reach:=.21
	if model.residential:
		reach=preload("res://scripts/envelope_roofs.gd").reach(design,section)
	var length:=maxf(absf(a.x-b.x),absf(a.z-b.z))+2.*(reach-.04)
	var width:=minf(absf(a.x-b.x),absf(a.z-b.z))+2.*reach
	var h:=width*.245*clampf(float(design.get("roofHeight",100))*.01,.35,1.7)
	if model.residential:h*=section.pitch
	var hx:=length*.5
	var hz:=width*.5
	var shortened:=minf(hz*.83,hx-.025) if form=="hip" else 0.0
	var eave:=tall+.085
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	var n0:=Vector3(-hx,eave,-hz)
	var n1:=Vector3(hx,eave,-hz)
	var s0:=Vector3(-hx,eave,hz)
	var s1:=Vector3(hx,eave,hz)
	var left:=Vector3(-hx+shortened,eave+h,0)
	var right:=Vector3(hx-shortened,eave+h,0)
	kit.tiled_plane(n0,n1,right,left)
	kit.tiled_plane(s0,s1,right,left)
	for side:int in [-1,1]:
		var x:=hx*side
		var gable:=Vector3(x,eave,0)
		if form=="hip":
			kit.member(Vector3(x,eave-.075,-hz),Vector3(x,eave-.075,hz),.15,.10,"wood")
			var peak:=right if side==1 else left
			kit.tiled_plane(gable+Vector3.BACK*hz,gable+Vector3.FORWARD*hz,peak,peak)
			for z:float in [-hz,hz]:kit.ridge(Vector3(x,eave+.035,z),peak+Vector3.UP*.044,.074)
		else:
			var panel:=kit.builder(gable_finish(design))
			var end:=Vector3(side*(hx-reach+.05),tall-.018,0)
			var foot:=hz-reach+.025
			var shoulder:=end+Vector3.UP*(eave-tall+.017+h*(hz-foot)/hz)
			var extent:=Vector3.BACK*foot
			Mason.quad(panel,end-extent,end+extent,shoulder+extent,shoulder-extent,Vector3.RIGHT*side)
			Mason.triangle(panel,shoulder-extent,shoulder+extent,Vector3(end.x,eave+h,0),Vector3.RIGHT*side)
			if form=="gable":
				for z:float in [-hz,hz]:
					kit.beam(gable+Vector3.BACK*z,gable+Vector3.UP*h,.065,"wood",.065,6)
			if form=="pediment":
				kit.member(gable+Vector3.FORWARD*hz,gable+Vector3.BACK*hz,.13,.18,"ashlar")
				for z:float in [-hz,hz]:
					kit.beam(gable+Vector3.BACK*z,gable+Vector3.UP*h,.062,"ashlar",.062,6)
	for z:float in [-hz,hz]:
		kit.member(Vector3(-hx,eave-.075,z),Vector3(hx,eave-.075,z),.145,.105,"wood")
	kit.ridge(left+Vector3.UP*.05,right+Vector3.UP*.05)
	Kit.install(model,kit.meshes(),(a+b)*.5,"RoofDeck",PI*.5 if rotate else 0.0)
	return true

static func gable_finish(design: Dictionary) -> String:
	match design.get("wallStyle","romanStucco"):
		"romanTravertine": return "ashlar"
		"plank": return "boards"
		"wood": return "wood"
		"romanBrick": return "brick"
	return "lime"

static func shed_roof(model: Node3D, room: Dictionary, design: Dictionary, height: float) -> void:
	var outline := Geo.shed_outline(room)
	var a: Vector3 = model.local(outline[0],height)
	var b: Vector3 = model.local(outline[1],height)
	var c: Vector3 = model.local(outline[2],height)
	var d: Vector3 = model.local(outline[3],height)
	var rise := Vector3.UP * minf(0.72,a.distance_to(d)*0.24)
	var across := (b-a).normalized()
	var uphill := (d-a).normalized()
	var kit := Kit.new()
	kit.variation = model.texture_variant
	var wall := kit.builder(gable_finish(design))
	Mason.triangle(wall,a,d,d+rise,-across)
	Mason.triangle(wall,b,c,c+rise,across)
	Mason.quad(wall,d,c,c+rise,d+rise,uphill)
	var overhang := across*0.14
	var lip := uphill*0.13
	var eave := Vector3.UP*0.06
	kit.tiled_plane(a-overhang-lip+eave,b+overhang-lip+eave,c+overhang+lip+rise+eave,d-overhang+lip+rise+eave)
	kit.member(a-overhang-lip,b+overhang-lip,0.12,0.11,"wood")
	Kit.install(model,kit.meshes(),Vector3.ZERO,"RomanShedRoof")

static func exterior(model:Node3D,design:Dictionary,geometry:Dictionary,height:float) -> void:
	if design.get("build","wall")=="open":return
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	var corners := WallJoints.right_angles(geometry.walls)
	for edge in geometry.walls:
		if edge.group!="outer":continue
		var normal:=Facade.exterior(edge,geometry.floors)
		var out:=Vector3(normal.x,0,normal.y)
		var y:=Mason.wall_height(edge,design.rooms,height)
		var a:Vector3=model.local(edge.a)
		var b:Vector3=model.local(edge.b)
		if b.distance_to(a)<.04:continue
		var axis:=(b-a).normalized()
		for span in Geo.split_wall(edge,design,"romanStucco"):
			var first:Vector3=model.local(span.a)
			var last:Vector3=model.local(span.b)
			var finish:=str(span.finish)
			if first.distance_squared_to(last)<.001 or finish not in ["romanStucco","romanTravertine","romanBrick","romanRed","romanMosaic"]:continue
			var gap:String=span.get("type","")
			var ends := WallJoints.band_ends(span.a, span.b, corners)
			if gap!="door" and design.get("base","plinth")!="none" and not design.get("upperLevel",false):
				var foundation:=out*.048+Vector3.UP*.127
				facade_member(kit, first, last, foundation, ends, 0.254, 0.218, "ashlar")
			if gap!="door" and finish=="romanStucco" and design.ironFamily in ["house","civic","scribe","trade"]:
				var dado:=out*.102+Vector3.UP*.43
				facade_member(kit, first, last, dado, ends, 0.42, 0.018, "redpaint")
				facade_member(kit, first, last, dado + Vector3.UP * 0.218, ends, 0.023, 0.021, "ochre")
			if finish == "romanBrick" and y>1.3 and gap=="":
				var bond:=out*.103+Vector3.UP*(y*.55)
				facade_member(kit, first, last, bond, ends, 0.093, 0.027, "brick")
			var cornice:=out*.016+Vector3.UP*(y-.055)
			facade_member(kit, first, last, cornice, ends, 0.105, 0.275, "wood" if design.ironFamily in ["craft","forge","farm","wood","dock","kiln"] else "ashlar")
			if gap=="window":
				var sill:Vector2=Geo.window_span(2,span.opening.get("style",""))
				var step:=out*.044+Vector3.UP*(sill.x-.05)
				kit.member(first-axis*.064+step,last+axis*.064+step,.093,.31,"ashlar")
	if design.get("buttresses",false):
		for point: Vector2 in Geo.granary_supports(design):
			var foot: Vector3 = model.local(point)
			kit.block(foot+Vector3.UP*0.52,Vector3(0.75,1.04,0.34),"ashlar")
			kit.block(foot+Vector3.UP*1.35,Vector3(0.51,0.62,0.31),"ashlar")
	Kit.install(model,kit.meshes(),Vector3.ZERO,"RomanFacade")
	porch(model,design,geometry,height)

static func facade_member(kit: Kit, a: Vector3, b: Vector3, offset: Vector3, ends: Vector2, height: float, depth: float, finish: String) -> void:
	var join := WallJoints.safe_band_ends(a, b, offset, depth, ends)
	var band := WallJoints.offset_band(a, b, offset, join)
	kit.member(band[0], band[1], height, depth, finish, join * depth * 0.5)

static func porch(model:Node3D,design:Dictionary,geometry:Dictionary,height:float) -> void:
	if design.get("porch","none")=="none" or design.get("upperLevel",false):return
	# The surveyed curia already has a four-column portico across this door.
	if model.historical_cover and design.proportionsV1.get("columns")=="porch" and design.rooms[0].type=="rect":return
	for opening in design.get("openings",[]):
		if opening.type!="door" or opening.group!="outer" or opening.get("style")=="openWorkshop":continue
		var p:=Geo.point(opening.point)
		for edge in geometry.walls:
			if edge.group!="outer" or p.distance_to(Geo.closest(p,edge.a,edge.b))>.7:continue
			var outward:=Facade.exterior(edge,geometry.floors)
			var frontage:float=model.local(edge.a).distance_to(model.local(edge.b))
			var wide:=minf(4.05 if design.ironFamily in ["civic","scribe"] else 2.8,frontage-.13)
			if wide<1.24:continue
			var top:=minf(2.92,Mason.wall_height(edge,design.rooms,height)-.19)
			var depth:=1.20 if wide>3 else .94
			var kit:=Kit.new()
			kit.variation=model.texture_variant
			for x:float in [-wide*.5+.16,wide*.5-.16]:
				kit.pillar(Vector3(x,0,depth),top,str(design.get("columns","doric")))
			kit.cover=true
			for level in 2:
				kit.member(Vector3(-wide*.5,top+.05+level*.105,depth),Vector3(wide*.5,top+.05+level*.105,depth),.10,.27+level*.055,"ashlar" if level==0 else "brick")
			var plane_a:=Vector3(-wide*.5-.12,top+.20,depth+.16)
			var plane_b:=Vector3(wide*.5+.12,top+.20,depth+.16)
			var peak:=Vector3(0,clampf(depth*.35,.26,.56),-depth-.16)
			if model.historical_cover or (model.residential and model.roof_material not in ["romanTile","tile"]):
				var roof:=Mason.surface(model.roof_surface_material())
				var repeat:=Vector2(.62,.62)
				if model.historical_cover:
					repeat=preload("res://scripts/historical_roof_materials.gd").density(design)*Vector2(1,-1)
				model.roof_panel(roof,plane_a,plane_b,plane_a+peak,plane_b+peak,repeat)
				roof.generate_normals()
				var shelter:=MeshInstance3D.new()
				shelter.mesh=roof.commit()
				shelter.name="PorticoRoof"
				shelter.position=model.local(p)
				shelter.rotation.y=atan2(outward.x,outward.y)
				shelter.set_meta("house_roof",true)
				model.add_child(shelter)
			else:
				kit.tiled_plane(plane_a,plane_b,plane_b+peak,plane_a+peak)
				var rim:=Vector3.UP*.019
				kit.ridge(plane_a+peak+rim,plane_b+peak+rim,.054)
			Kit.install(model,kit.meshes(),model.local(p),"RomanPortico",atan2(outward.x,outward.y))
			return

static func fortified_edge(model:Node3D,fence:Dictionary,a:Vector3,b:Vector3,stair:Dictionary) -> void:
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	var axis:=(b-a).normalized()
	var out:=axis.cross(Vector3.UP)
	var len:=a.distance_to(b)
	var heavy:bool=fence.kind=="highStone"
	var half:=.73 if heavy else .25
	var top:=2.24 if heavy else .78
	kit.member(a+Vector3.UP*top*.5,b+Vector3.UP*top*.5,top,half*2,"ashlar")
	for i in (3 if heavy else 1):
		var h:=.32+i*.65
		kit.member(a+Vector3.UP*h,b+Vector3.UP*h,.106,half*2+.075,"brick")
	if heavy:
		for side:float in [-1,1]:
			var lateral:=out*side*(half-.14)
			var cut:float=a.distance_to(model.local(stair.opening)) if not stair.is_empty() and stair.wall==fence and int(stair.side)==side else -100.0
			var clearance:=float(stair.get("landingWidth",0.0))/Geo.PX_PER_M*.55
			var count:=maxi(2,roundi(len/.73))
			for i in count:
				var x:float=(i+.5)*len/count
				if absf(x-cut)<clearance+.22:continue
				var at:=a+axis*x+lateral+Vector3.UP*top
				Mason.bar(kit.builder("ashlar"),at+Vector3.UP*.19,axis,out,len/count+.007,.38,.27)
				if i%2==0:
					Mason.bar(kit.builder("ashlar"),at+Vector3.UP*.61,axis,out,len/count*.81,.48,.27)
					Mason.bar(kit.builder("brick"),at+Vector3.UP*.87,axis,out,len/count*.88,.074,.34)
	else:
		kit.member(a+Vector3.UP*(top+.037),b+Vector3.UP*(top+.037),.075,.55,"brick")
	Kit.install(model,kit.meshes(),Vector3.ZERO,"RomanStoneWall")

static func tower_deck(model:Node3D,room:Dictionary,height:float) -> void:
	var outline:=Geo.room_polygon(room)
	var indices:=Geometry2D.triangulate_polygon(outline)
	if indices.is_empty():return
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	var top:=Mason.room_height(room,height)
	var deck:=kit.builder("brick")
	for i in range(0,indices.size(),3):
		Mason.triangle(deck,model.local(outline[indices[i]],top+.038),model.local(outline[indices[i+1]],top+.038),model.local(outline[indices[i+2]],top+.038),Vector3.UP)
	for edge in Geo.edges(outline):
		var a:Vector3=model.local(edge.a,top)
		var b:Vector3=model.local(edge.b,top)
		var length:=a.distance_to(b)
		if length<.07:continue
		var axis:=(b-a)/length
		var out:=axis.cross(Vector3.UP)
		kit.member(a+Vector3.UP*.16,b+Vector3.UP*.16,.32,.28,"ashlar")
		kit.member(a+Vector3.UP*.32,b+Vector3.UP*.32,.075,.32,"brick")
		var count:=maxi(1,roundi(length/.89))
		for j in count:
			var pos:=a.lerp(b,(j+.5)/count)
			Mason.bar(kit.builder("ashlar"),pos+Vector3.UP*.54,axis,out,length/count*.55,.42,.28)
			Mason.bar(kit.builder("tile"),pos+Vector3.UP*.78,axis,out,length/count*.61,.081,.35)
	Kit.install(model,kit.meshes(),Vector3.ZERO,"RomanRampartDeck")

static func door_arch(model:Node3D,first:Vector3,last:Vector3,top:float) -> void:
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	var axis:=(last-first).normalized()
	var out:=axis.cross(Vector3.UP)
	var mid:=(first+last)*.5
	var radius:=first.distance_to(last)*.5
	var rise:=radius*.86
	var spring:=top-rise
	var finish:="brick" if model.iron_family in ["house","civic","scribe","farm","trade","stable","well"] else "ashlar"
	kit.arch(mid+Vector3.UP*spring,axis,out,radius,rise,.107,.259,finish,11)
	for pos:Vector3 in [first-axis*.049,last+axis*.049]:
		var n:=maxi(3,roundi(spring/.32))
		for j in n:
			Mason.bar(kit.builder(finish),pos+Vector3.UP*((j+.5)*spring/n),axis,out,.106,spring/n-.008,.236)
	Kit.install(model,kit.meshes(),Vector3.ZERO,"RomanDoorArch")

# The atrium opens over its impluvium. The peristyle has a wider opening and
# column-supported eaves around its planted court.
static func domestic_details(model: Node3D,design: Dictionary,height: float) -> void:
	var shape:=int(design.siteShape)
	var kit:=Kit.new()
	kit.variation=model.texture_variant
	if shape==0 and not design.get("rooms",[]).is_empty():
		var room: Dictionary=design.rooms[0]
		var floor:=Geo.room_polygon(room)
		for i in floor.size():
			var first:Vector3=model.local(floor[i])
			var last:Vector3=model.local(floor[(i+1)%floor.size()])
			var normal:Vector3=Vector3.UP.cross(last-first).normalized()
			first+=normal*0.155;last+=normal*0.155
			kit.member(first+Vector3.UP*(height-0.05),last+Vector3.UP*(height-0.05),0.11,0.12,"wood")
			var count:=maxi(2,roundi(first.distance_to(last)/1.15))
			for j in count:
				var p:=first.lerp(last,float(j)/count)
				var blocked:=false
				for opening in design.openings:
					var op:Vector3=model.local(Geo.point(opening.point))
					if Vector2(op.x-p.x,op.z-p.z).length()<(0.94 if opening.style=="tabernaFront" else 0.44):blocked=true;break
				if not blocked:kit.beam(p,p+Vector3.UP*height,0.085,"wood",0.085,4)
	if not design.get("upperLevel",false):
		var yard:Array=design.yard if design.get("yard") is Array and not design.has("lotOrigin") else []
		var paths := DomesticYard.paths(design) if design.get("streetHouse",false) else []
		var gates: Array[Vector3]=[]
		for route: Dictionary in paths:
			if route.reaches_edge:gates.append(model.local(route.end))
		for i in yard.size():
			var a:Vector3=model.local(Geo.point(yard[i]))
			var b:Vector3=model.local(Geo.point(yard[(i+1)%yard.size()]))
			var h:=0.30 if shape==0 else 0.47
			var start := a + Vector3.UP*h/2
			var finish := b + Vector3.UP*h/2
			var length := a.distance_to(b)
			var gaps: Array[float]=[]
			if not gates.is_empty() and length>0.1:
				var axis := (b-a)/length
				for gate: Vector3 in gates:
					var d := (gate-a).dot(axis)
					if d>=-0.1 and d<=length+0.1 and (gate-a-axis*d).length()<0.05:
						gaps.append(clampf(d/length,0.0,1.0))
			elif i==2 and not design.get("streetHouse",false):
				gaps.append(0.505)
			gaps.sort()
			var previous:=0.0
			for opening: float in gaps:
				var half:=minf(0.45,0.53/maxf(0.1,length)) if design.get("streetHouse",false) else 0.085
				var edge:=opening-half
				if edge>previous:kit.member(start.lerp(finish,previous),start.lerp(finish,edge),h,0.13,"ashlar")
				previous=maxf(previous,opening+half)
			if previous<1.0:kit.member(start.lerp(finish,previous),finish,h,0.13,"ashlar")
		Kit.install(model,kit.meshes(),Vector3.ZERO,"CourtBoundaryAndFraming")
		if design.has("courtRoof"):
			var ring:Array=design.courtRoof
			var outside:=Geo.room_polygon({"type":"rect","a":{"x":ring[0],"y":ring[1]},"b":{"x":ring[2],"y":ring[3]}})
			var inside:=Geo.room_polygon({"type":"rect","a":{"x":ring[4],"y":ring[5]},"b":{"x":ring[6],"y":ring[7]}})
			var cover:=Kit.new()
			var posts:=Kit.new()
			var eave:=height-0.15
			for i in 4:
				var j:=(i+1)%4
				var a:Vector3=model.local(inside[i]);var b:Vector3=model.local(inside[j])
				cover.tiled_plane(a+Vector3.UP*eave,b+Vector3.UP*eave,model.local(outside[j],height+0.20),model.local(outside[i],height+0.20))
				posts.member(a+Vector3.UP*(eave-0.06),b+Vector3.UP*(eave-0.06),0.12,0.13,"wood")
				if shape==2:
					var spans:=maxi(1,roundi(a.distance_to(b)/1.55))
					for k in spans:posts.pillar(a.lerp(b,float(k)/spans),eave-0.12,"ionic")
			Kit.install(model,posts.meshes(),Vector3.ZERO,"CourtSupports")
			var first_child:=model.get_child_count()
			Kit.install(model,cover.meshes(),Vector3.ZERO,"CourtRoof")
			for i in range(first_child,model.get_child_count()):model.get_child(i).set_meta("house_roof",true)
	else:
		Kit.install(model,kit.meshes(),Vector3.ZERO,"UpperTimberFrame")

static func court(model:Node3D,design:Dictionary,geometry:Dictionary) -> void:
	if not design.get("yard") is Array or design.get("upperLevel",false):return
	var lo:=Vector2(INF,INF)
	var hi:=Vector2(-INF,-INF)
	for polygon in geometry.floors:
		for point:Vector2 in polygon:
			lo=lo.min(point)
			hi=hi.max(point)
	if lo.x>=hi.x:return
	var areas: Array=[PackedVector2Array([lo,Vector2(hi.x,lo.y),hi,Vector2(lo.x,hi.y)])]
	for floor in geometry.floors:
		var remainder:Array=[]
		for area in areas:remainder.append_array(Geometry2D.clip_polygons(area,floor))
		areas=remainder
	for item in design.get("items",[]):
		if item.type!="romanBasin":continue
		for polygon in areas:
			if not Geometry2D.is_point_in_polygon(Geo.point(item.point),polygon):continue
			var indices:=Geometry2D.triangulate_polygon(polygon)
			if indices.is_empty():continue
			var paving:=Mason.surface(model.material_for("romanMosaic"))
			for index in indices:
				var p:Vector3=model.local(polygon[index],.018)
				paving.set_normal(Vector3.UP)
				paving.set_uv(Vector2(p.x,p.z)*.93)
				paving.add_vertex(p)
			Mason.finish(model,paving,"CourtyardPaving")
			return
