extends RefCounted
## Site-specific masonry and stairs. Vertices and walking surfaces share
## detail-map coordinates. Never modify a mesh from the house design cache.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Finish=preload("res://scripts/bronze_home_materials.gd")
const DomesticYard=preload("res://scripts/house_domestic_yard.gd")
const MAP_SIZE:=Vector2(225.,195.)
const CELL:=MAP_SIZE/preload("res://scripts/detail_terrain.gd").MESH_DIVISIONS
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

static func stair_room(index:Dictionary,center:Vector2,gate:Vector2,out:Vector2)->float:
	var key:=Vector2i((gate/SITE_BIN).floor())
	if not index.has(key):return MAX_RUN
	var side:=out.orthogonal()*HALF_WIDTH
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

static func add_stairs(mesh:SurfaceTool,walk:Array,threshold:Vector2,out:Vector2,level:float,sample:Callable,floors:Array,available:float)->void:
	# Solve the height at the foot of the stairs, not just at the door.
	# Shorten the run on a downhill approach or near another wing.
	var drop:float=level-sample.call(threshold.x,threshold.y)
	if drop<.12:return
	var length:=0.
	var count:=0
	var right:=out.orthogonal()*HALF_WIDTH
	for i in range(1,floori(available*10.)+1):
		var p:=threshold+out*(i*.1)
		if contains(floors,p):break
		length=i*.1
		drop=level-float(sample.call(p.x,p.y))
		count=maxi(1,ceili(drop/STEP))
		if length>=RUN*count:break
	if length<.1 or drop<.09:return
	var depth:=length/count
	var rise:=drop/count
	for i in count:
		var start:=threshold+out*(i*depth-.035)
		var end:=threshold+out*((i+1)*depth)
		var top:=level-rise*i
		var outline:=PackedVector2Array([start-right,start+right,end+right,end-right])
		var base:=top-rise-.08
		for p in outline:base=minf(base,float(sample.call(p.x,p.y))-.06)
		quad(mesh,vertex(outline[0],top),vertex(outline[1],top),vertex(outline[2],top),vertex(outline[3],top),Vector3.UP)
		for j in [1,2,3]:
			var a:Vector2=outline[j]
			var b:Vector2=outline[(j+1)%4]
			var normal:=out if j==2 else right.normalized()*(1. if j==1 else -1.)
			quad(mesh,vertex(a,top),vertex(b,top),vertex(b,base),vertex(a,base),vertex(normal,0.))
		walk.append([outline,top])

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

static func fit(model:Node3D,design:Dictionary,sample:Callable,sites:Dictionary={})->void:
	# The build preview moves the same instance between flat and sloping sites.
	var old:=model.get_node_or_null("HouseFoundation")
	if old!=null:old.free()
	model.remove_meta("foundation_walk")
	model.remove_meta("terraced_yard")
	if design.is_empty() or model.get_child_count()==0:return
	var kind:=str(design.get("id","")).get_slice("@",0)
	if kind in ["field","bridge","dock","harbor","fisher","shipyard","watermill","theater","story_circle"] or kind in preload("res://scripts/fortification_profile.gd").TYPES:return
	var geometry:=Plan.plan_geometry(design)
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
	var terraced:=not triangles.is_empty()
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
		var normal:=vertex(surface_at(areas,edge),0.)
		for i in edge.stations.size()-1:
			var a:Vector2=edge.a.lerp(edge.b,edge.stations[i])
			var b:Vector2=edge.a.lerp(edge.b,edge.stations[i+1])
			if a.distance_squared_to(b)<.000001:continue
			quad(skirt,vertex(a,level),vertex(b,level),vertex(b,edge.levels[i+1]-.14),vertex(a,edge.levels[i]-.14),normal)
	var mesh:=skirt.commit()
	var entries:=PackedVector2Array()
	if terraced:
		# The original yard has translucent, feathered edges. Give the
		# entire polygon an opaque cap under its paving, paths and soil.
		var deck:=SurfaceTool.new()
		deck.begin(Mesh.PRIMITIVE_TRIANGLES)
		deck.set_material(Finish.get_finish("earth",variant))
		deck.set_normal(Vector3.UP)
		for i in triangles:deck.add_vertex(vertex(yard[i],level))
		deck.commit(mesh)
		model.set_meta("terraced_yard",true)
		entries=yard_entries(design,locate,walls)
	if entries.is_empty():
		for opening:Dictionary in design.get("openings",[]):
			if opening.type=="door" and opening.get("group","outer")=="outer":entries.append(locate.call(Plan.point(opening.point)))
	var stairs:=SurfaceTool.new()
	stairs.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs.set_material(Finish.get_finish("wood" if str(design.get("wallStyle","")) in ["wood","stave","thatch","wattle","plank"] or kind=="house" and not "@" in str(design.id) else "rubble",variant))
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
		var room:=4.2
		if terraced:
			room=stair_room(sites,Vector2(model.position.x,model.position.z),hit.point,out)
			if design.get("streetLineV1",false):room=minf(room,1.)
		add_stairs(stairs,walk,hit.point,out,level,sample,areas,room)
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
