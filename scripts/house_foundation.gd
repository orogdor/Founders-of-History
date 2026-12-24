extends RefCounted
## Site-specific masonry and stairs. Vertices and walking surfaces share
## detail-map coordinates. Never modify a mesh from the house design cache.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Finish=preload("res://scripts/bronze_home_materials.gd")
const DomesticYard=preload("res://scripts/house_domestic_yard.gd")
const MAP_SIZE:=Vector2(225.,195.)
const CELL:=MAP_SIZE/preload("res://scripts/detail_terrain.gd").MESH_DIVISIONS
const Survey=preload("res://scripts/house_plan_survey.gd")
const MIN_TERRACE_ANGLE:=10.
const MIN_HILLSIDE_SHARE:=.60
const STEP:=.19
const RUN:=.31
const BIN:=3.

# Index nearby titles once per detail rebuild, independently of construction
# order. Opposing entrances share the gap and leave a passage in the middle.
const SITE_BIN:=12.
const MAX_RUN:=3.
const HALF_WIDTH:=.57

static func index_yard(index:Dictionary,center:Vector2,polygon:PackedVector2Array)->void:
	if polygon.size()<3:return
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:bounds=bounds.expand(p)
	bounds=bounds.grow(MAX_RUN*2.+1.)
	for z in range(floori(bounds.position.y/SITE_BIN),floori(bounds.end.y/SITE_BIN)+1):
		for x in range(floori(bounds.position.x/SITE_BIN),floori(bounds.end.x/SITE_BIN)+1):
			var key:=Vector2i(x,z)
			if not index.has(key):index[key]=[]
			index[key].append([center,polygon])

static func stair_room(index:Dictionary,center:Vector2,gate:Vector2,out:Vector2,half:=HALF_WIDTH)->float:
	var key:=Vector2i((gate/SITE_BIN).floor())
	if not index.has(key):return MAX_RUN
	var side:=out.orthogonal()*half
	var end:=gate+out*(MAX_RUN*2.+1.)
	var strip:=PackedVector2Array([gate-side,gate+side,end+side,end-side])
	var space:=MAX_RUN
	for row:Array in index[key]:
		if center.is_equal_approx(row[0]):continue
		for overlap in Geometry2D.intersect_polygons(strip,row[1]):
			for point in overlap:
				var gap:float=(point-gate).dot(out)
				space=minf(space,maxf(gap*.5-.5,gap*.25))
	return space

static func vertex(p:Vector2,y:float)->Vector3:
	return Vector3(p.x,y,p.y)

static func quad(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,normal:Vector3)->void:
	surface.set_normal(normal)
	for p in [a,b,c,a,c,d]:surface.add_vertex(p)

static func contains(floors:Array,p:Vector2)->bool:
	for polygon:PackedVector2Array in floors:
		if Geometry2D.is_point_in_polygon(p,polygon):return true
	return false

static func surface_at(floors:Array,edge:Dictionary)->Vector2:
	var along:Vector2=edge.a.direction_to(edge.b)
	var side:=along.orthogonal()
	if contains(floors,(edge.a+edge.b)*.5+side*.025):side=-side
	return side

# The same rectangle defines the visible tread and its walking surface.
static func tread(mesh:SurfaceTool,walk:Array,start:Vector2,out:Vector2,depth:float,width:float,top:float,sample:Callable)->void:
	var right:=out.orthogonal()
	var half:=right*width*.5
	var end:=start+out*depth
	var outline:=PackedVector2Array([start-half,start+half,end+half,end-half])
	var base:=top-STEP-.08
	for p in outline:base=minf(base,float(sample.call(p.x,p.y))-.06)
	quad(mesh,vertex(outline[0],top),vertex(outline[1],top),vertex(outline[2],top),vertex(outline[3],top),Vector3.UP)
	var normals:=[-out,right,out,-right]
	for j in 4:
		var a:Vector2=outline[j]
		var b:Vector2=outline[(j+1)%4]
		quad(mesh,vertex(a,top),vertex(b,top),vertex(b,base),vertex(a,base),vertex(normals[j],0.))
	walk.append([outline,top])

# Stay flush with the retaining wall. The lowest step must meet the terrain
# at the foot of the flight, which may be higher or lower than at the gate.
static func side_flight(start:Vector2,side:Vector2,width:float,room:float,level:float,sample:Callable,areas:Array)->Dictionary:
	var flight:Dictionary={}
	var across:=side.orthogonal()*(width*.5-.015)
	for j in range(1,floori(room*10.)+1):
		var length:=j*.1
		var foot:=start+side*length
		if contains(areas,foot) or contains(areas,foot+across) or contains(areas,foot-across):break
		var drop:=level-float(sample.call(foot.x,foot.y))
		if drop<.09:break
		var count:=maxi(1,ceili(drop/STEP)-1)
		flight={"start":start,"out":side,"run":length/count,"count":count,"rise":drop/(count+1)}
		if length>=RUN*count:break
	return flight

static func plan_stairs(hit:Dictionary,out:Vector2,site:Dictionary)->Dictionary:
	var gate:Vector2=hit.point
	if site.level-float(site.sample.call(gate.x,gate.y))<.12:return {}
	var width:=minf(HALF_WIDTH*2.,stair_room(site.sites,site.center,gate,out))
	if site.street:width=minf(width,1.)
	if width<.25:return {}
	var landing:=gate+out*width*.5
	var best:Dictionary={}
	for side:Vector2 in [-out.orthogonal(),out.orthogonal()]:
		var start:=landing+side*HALF_WIDTH
		var room:=stair_room(site.sites,site.center,start,side,width*.5)
		# A round hut consists of many short chords. Use the actual floor
		# test there, instead of treating every chord as a building corner.
		if hit.edge.a.distance_to(hit.edge.b)>HALF_WIDTH*2.:
			var edge_length:=maxf(side.dot(hit.edge.a-gate),side.dot(hit.edge.b-gate))
			room=minf(room,edge_length-HALF_WIDTH)
		for other:Vector2 in site.entries:
			var along:=side.dot(other-gate)
			if along>HALF_WIDTH*2. and absf(out.dot(other-gate))<2.:room=minf(room,(along-HALF_WIDTH*2.-.1)*.5)
		var flight:=side_flight(start,side,width,room,site.level,site.sample,site.areas)
		if flight.is_empty():continue
		if best.is_empty() or flight.run>best.run:
			best=flight
			best.width=width
		if best.run>=.22:break
	return best

# The visible terrain is a grid of triangles. Between crossings of its
# horizontal, vertical and diagonal edges the ground is exactly linear.
static func edge_stations(a:Vector2,b:Vector2)->PackedFloat32Array:
	var start:=(a+MAP_SIZE*.5)/CELL
	var end:=(b+MAP_SIZE*.5)/CELL
	var stations:=PackedFloat32Array([0.,1.])
	var u:=Vector3(start.x,start.y,start.x+start.y)
	var v:=Vector3(end.x,end.y,end.x+end.y)
	for axis in 3:
		for i in range(floori(minf(u[axis],v[axis]))+1,ceili(maxf(u[axis],v[axis]))):
			stations.append((i-u[axis])/(v[axis]-u[axis]))
	stations.sort()
	return stations

# Only a sustained hillside needs a raised courtyard. Count the clipped
# area of steep faces, weighted by their uphill directions. A bank touching
# one corner, a hollow and the overall length of a plot cannot force a deck.
static func yard_needs_terrace(polygon:PackedVector2Array,sample:Callable)->bool:
	if polygon.size()<3:return false
	var area:=Survey.polygon_area(polygon)
	if area<.001:return false
	var uphill:=Vector2.ZERO
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:bounds=bounds.expand(p)
	var first:=Vector2i(((bounds.position+MAP_SIZE*.5)/CELL).floor())
	var last:=Vector2i(((bounds.end+MAP_SIZE*.5)/CELL).ceil())
	var heights:Dictionary={}
	var ground:=func(point:Vector2i)->float:
		if not heights.has(point):
			var p:=Vector2(point)*CELL-MAP_SIZE*.5
			heights[point]=float(sample.call(p.x,p.y))
		return heights[point]
	var threshold:=pow(tan(deg_to_rad(MIN_TERRACE_ANGLE)),2.)
	for z in range(first.y,last.y):
		for x in range(first.x,last.x):
			var key:=Vector2i(x,z)
			var a:=Vector2(key)*CELL-MAP_SIZE*.5
			var b:=a+Vector2(CELL.x,0.)
			var c:=a+Vector2(0.,CELL.y)
			var d:=a+CELL
			var ha:float=ground.call(key);var hb:float=ground.call(key+Vector2i.RIGHT)
			var hc:float=ground.call(key+Vector2i.DOWN);var hd:float=ground.call(key+Vector2i.ONE)
			var first_gradient:=Vector2((hb-ha)/CELL.x,(hc-ha)/CELL.y)
			var second_gradient:=Vector2((hd-hc)/CELL.x,(hd-hb)/CELL.y)
			if first_gradient.length_squared()+.0000001>=threshold:
				for patch in Geometry2D.intersect_polygons(polygon,PackedVector2Array([a,b,c])):
					uphill+=first_gradient.normalized()*Survey.polygon_area(patch)
			if second_gradient.length_squared()+.0000001>=threshold:
				for patch in Geometry2D.intersect_polygons(polygon,PackedVector2Array([d,c,b])):
					uphill+=second_gradient.normalized()*Survey.polygon_area(patch)
	return uphill.length()>=area*MIN_HILLSIDE_SHARE

static func survey(edges:Array,areas:Array,sample:Callable)->Vector2:
	var limits:=Vector2(INF,-INF)
	for edge:Dictionary in edges:
		edge.stations=edge_stations(edge.a,edge.b)
		edge.levels=PackedFloat32Array()
		for t:float in edge.stations:
			var p:Vector2=edge.a.lerp(edge.b,t)
			var h:=float(sample.call(p.x,p.y))
			edge.levels.append(h)
			limits=Vector2(minf(limits.x,h),maxf(limits.y,h))
	# A crest or hollow can be entirely inside a large courtyard.
	for area:PackedVector2Array in areas:
		var bounds:=Rect2(area[0],Vector2.ZERO)
		for p in area:bounds=bounds.expand(p)
		var first:=((bounds.position+MAP_SIZE*.5)/CELL).ceil()
		var last:=((bounds.end+MAP_SIZE*.5)/CELL).floor()
		for z in range(int(first.y),int(last.y)+1):
			for x in range(int(first.x),int(last.x)+1):
				var p:=Vector2(x,z)*CELL-MAP_SIZE*.5
				if not Geometry2D.is_point_in_polygon(p,area):continue
				var h:=float(sample.call(p.x,p.y))
				limits=Vector2(minf(limits.x,h),maxf(limits.y,h))
	return limits

static func yard_entries(design:Dictionary,locate:Callable,edges:Array)->PackedVector2Array:
	var entries:=PackedVector2Array()
	if design.get("lotGate") is Dictionary:
		entries.append(locate.call(Plan.point(design.lotGate)))
	for fence:Dictionary in design.get("fences",[]):
		if fence.kind!="gateLine":continue
		var point:Vector2=locate.call((Plan.point(fence.a)+Plan.point(fence.b))*.5)
		if not Plan.nearest_wall(point,edges,.45).is_empty():entries.append(point)
	if entries.is_empty():
		for path:Dictionary in DomesticYard.paths(design):
			if path.reaches_edge:entries.append(locate.call(path.end))
	return entries

# Placement and rendering must agree about the support outline. On a
# gentle grade the doorstep belongs to the house, not the garden gate.
static func footing(design:Dictionary,locate:Callable,yard:PackedVector2Array,terraced:bool)->Dictionary:
	var geometry:=Plan.plan_geometry(design)
	var areas:Array[PackedVector2Array]=[]
	var walls:Array=[]
	if terraced:
		areas.append(yard)
		walls=Plan.edges(yard)
	for polygon:PackedVector2Array in geometry.floors:
		var floor_poly:=PackedVector2Array()
		for p in polygon:floor_poly.append(locate.call(p))
		if floor_poly.size()<3:continue
		if terraced:
			# Edited plans may have a wing projecting beyond the yard.
			for wing in Geometry2D.clip_polygons(floor_poly,yard):
				areas.append(wing)
				walls.append_array(Plan.edges(wing))
		else:areas.append(floor_poly)
	if not terraced:
		for wall:Dictionary in geometry.walls:
			if wall.group=="outer":walls.append({"a":locate.call(wall.a),"b":locate.call(wall.b)})
	return {"walls":walls,"areas":areas}

static func access_points(design:Dictionary,locate:Callable,walls:Array,terraced:bool)->PackedVector2Array:
	var entries:=yard_entries(design,locate,walls) if terraced else PackedVector2Array()
	if entries.is_empty():
		for opening:Dictionary in design.get("openings",[]):
			if opening.type=="door" and opening.get("group","outer")=="outer":entries.append(locate.call(Plan.point(opening.point)))
	return entries

# Test a steep site before committing resources. Use the same terrace edge
# and side-flight calculation that builds the visible steps and walk mesh.
static func reachable_terrace(building:Dictionary,sample:Callable,dry:Callable,nearby:Dictionary={})->bool:
	var design:Dictionary=building.houseDesignV354
	if not design.get("yard") is Array or design.get("rooms",[]).is_empty():return false
	if building.type in ["fisher","harbor","watermill","dock","quay","breakwater","harborcrane","lighthouse"]:return false
	var center:=Vector2(building.x,building.z)
	var angle:=-float(building.get("buildingRotationV228",0.))
	var locate:=func(vertex:Vector2)->Vector2:
		return center+preload("res://scripts/building_proportions.gd").local_point(design,vertex).rotated(angle)
	var polygon:=PackedVector2Array()
	for p in design.yard:
		var at:Vector2=locate.call(Plan.point(p))
		if not dry.call(at.x,at.y):return false
		polygon.append(at)
	if polygon.size()<3:return false
	var terraced:=yard_needs_terrace(polygon,sample)
	var base:=footing(design,locate,polygon,terraced)
	var walls:Array=base.walls
	var areas:Array=base.areas
	if walls.is_empty() or areas.is_empty():return false
	var limits:=survey(walls,areas,sample)
	if limits.y-limits.x>5.:return false
	var entries:=access_points(design,locate,walls,terraced)
	if entries.is_empty():return false
	var site:={"areas":areas,"entries":entries,"level":maxf(limits.y+.035,float(sample.call(center.x,center.y))),"sample":sample,
		"sites":nearby,"center":center,"street":design.get("streetLineV1",false)}
	for door in entries:
		if not dry.call(door.x,door.y):return false
		if site.level-float(sample.call(door.x,door.y))<.12:continue
		var hit:=Plan.nearest_wall(door,walls,.45 if terraced else .28)
		if hit.is_empty():return false
		var flight:=plan_stairs(hit,surface_at(areas,hit.edge),site)
		if flight.is_empty() or flight.run<.18:return false
		var foot:Vector2=flight.start+flight.out*(flight.run*flight.count)
		if not dry.call(foot.x,foot.y):return false
	return true

static func fit(model:Node3D,design:Dictionary,sample:Callable,sites:Dictionary={})->void:
	# The build preview moves the same instance between flat and sloping sites.
	var old:=model.get_node_or_null("HouseFoundation")
	if old!=null:old.free()
	model.remove_meta("foundation_walk")
	model.remove_meta("terraced_yard")
	if design.is_empty() or model.get_child_count()==0:return
	var kind:=str(design.get("id","")).get_slice("@",0)
	if kind in ["quay","breakwater","harborcrane","lighthouse","field","bridge","dock","harbor","fisher","shipyard","watermill","theater","story_circle"] or kind in preload("res://scripts/fortification_profile.gd").TYPES:return
	var raw:Node3D=model.get_child(0)
	var pose:=model.transform*raw.transform
	var origin:=Collision.origin(design)
	var locate:=func(p:Vector2)->Vector2:
		var v:Vector3=pose*vertex((p-origin)/Plan.PX_PER_M,0.)
		return Vector2(v.x,v.z)
	var yard:=PackedVector2Array()
	if design.get("yard") is Array:
		for p:Dictionary in design.yard:yard.append(locate.call(Plan.point(p)))
	var triangles:=Geometry2D.triangulate_polygon(yard) if yard.size()>=3 else PackedInt32Array()
	var terraced:=not triangles.is_empty() and yard_needs_terrace(yard,sample)
	var base:=footing(design,locate,yard,terraced)
	var areas:Array=base.areas
	var walls:Array=base.walls
	if walls.is_empty() or areas.is_empty():return
	var heights:=survey(walls,areas,sample)
	if heights.y-heights.x<.065 and absf(pose.origin.y-heights.x)<.07:return
	var level:=maxf(heights.y+.035,pose.origin.y)
	model.position.y+=level-pose.origin.y
	var walk:Array=[]
	for area in areas:walk.append([area,level+.008*pose.basis.y.length()])
	var skirt:=SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var variant:=int(model.get_meta("material_variant",0))
	skirt.set_material(Finish.get_finish("rubble",variant))
	for edge:Dictionary in walls:
		var outward:=surface_at(areas,edge)
		var normal:=vertex(outward,0.)
		# A narrow stone coping follows the actual retaining wall, with
		# no extra draw call or obstacle across the stair landing.
		if terraced and edge.a.distance_squared_to(edge.b)>.09:
			var inset:=outward*.12
			var cap:=level+.009
			quad(skirt,vertex(edge.a,cap),vertex(edge.b,cap),vertex(edge.b-inset,cap),vertex(edge.a-inset,cap),Vector3.UP)
		for i in edge.stations.size()-1:
			var a:Vector2=edge.a.lerp(edge.b,edge.stations[i])
			var b:Vector2=edge.a.lerp(edge.b,edge.stations[i+1])
			if a.distance_squared_to(b)<.000001:continue
			quad(skirt,vertex(a,level),vertex(b,level),vertex(b,edge.levels[i+1]-.14),vertex(a,edge.levels[i]-.14),normal)
	var mesh:=skirt.commit()
	if terraced:
		# The original yard has translucent, feathered edges. Give the
		# entire polygon an opaque cap under its paving, paths and soil.
		var deck:=SurfaceTool.new()
		deck.begin(Mesh.PRIMITIVE_TRIANGLES)
		var paving:="rubble" if design.get("wallStyle","") in ["stone","ashlar","masonry","aegeanStone","romanTravertine","medievalMasonry","limestone"] else "earth"
		var pattern:=variant+floori(pose.origin.x*3.+pose.origin.z*7.)
		deck.set_material(Finish.get_finish(paving,pattern))
		deck.set_normal(Vector3.UP)
		for i in triangles:deck.add_vertex(vertex(yard[i],level))
		deck.commit(mesh)
		model.set_meta("terraced_yard",true)
	var entries:=access_points(design,locate,walls,terraced)
	var stairs:=SurfaceTool.new()
	stairs.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs.set_material(Finish.get_finish("rubble",variant))
	var site:={"areas":areas,"entries":entries,"level":level,"sample":sample,"sites":sites,
		"center":Vector2(model.position.x,model.position.z),"street":design.get("streetLineV1",false)}
	var built:Array[Vector2]=[]
	for door in entries:
		var hit:=Plan.nearest_wall(door,walls,.45 if terraced else .28)
		if hit.is_empty() or built.any(func(p:Vector2):return p.distance_to(hit.point)<1.14):continue
		var out:=surface_at(areas,hit.edge)
		if hit.edge.a.distance_to(hit.edge.b)<.7:
			# At the junction of two segments of a round hut, bisect the turn.
			var normals:=Vector2.ZERO
			for edge:Dictionary in walls:
				if minf(door.distance_to(edge.a),door.distance_to(edge.b))<.04:normals+=surface_at(areas,edge)
			if normals.length_squared()>.1:out=normals.normalized()
		var flight:=plan_stairs(hit,out,site)
		if flight.is_empty():continue
		# A single level stone landing opens directly onto the gate. All
		# descending treads run parallel to the wall, even in narrow alleys.
		tread(stairs,walk,hit.point-out*.035,out,flight.width+.035,HALF_WIDTH*2.,level,sample)
		for i in flight.count:
			tread(stairs,walk,flight.start+flight.out*(i*flight.run-.02),flight.out,flight.run+.02,flight.width,level-flight.rise*(i+1),sample)
		built.append(hit.point)
	if walk.size()>areas.size():stairs.commit(mesh)
	var support:=MeshInstance3D.new()
	support.name="HouseFoundation"
	support.mesh=mesh
	model.add_child(support)
	support.transform=model.transform.affine_inverse()
	model.set_meta("foundation_walk",walk)

static func register(model:Node3D,index:Dictionary)->void:
	for row:Array in model.get_meta("foundation_walk",[]):
		var polygon:PackedVector2Array=row[0]
		var box:=Rect2(polygon[0],Vector2.ZERO)
		for p in polygon:box=box.expand(p)
		for z in range(floori(box.position.y/BIN),floori(box.end.y/BIN)+1):
			for x in range(floori(box.position.x/BIN),floori(box.end.x/BIN)+1):
				var key:=Vector2i(x,z)
				if not index.has(key):index[key]=[]
				index[key].append(row)
