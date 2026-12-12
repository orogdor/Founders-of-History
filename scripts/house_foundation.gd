extends RefCounted
## Site-specific masonry and stairs. Vertices and walking surfaces share
## detail-map coordinates. Never modify a mesh from the house design cache.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Finish=preload("res://scripts/bronze_home_materials.gd")
const STEP:=.19
const RUN:=.31
const BIN:=3.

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

static func add_stairs(mesh:SurfaceTool,walk:Array,threshold:Vector2,out:Vector2,level:float,sample:Callable,floors:Array,yard:PackedVector2Array)->void:
	# Solve the height at the foot of the stairs, not just at the door.
	# Shorten the run on a downhill approach or inside a narrow yard.
	var drop:float=level-sample.call(threshold.x,threshold.y)
	if drop<.12:return
	var length:=0.
	var count:=0
	var right:=out.orthogonal()*.57
	for i in range(1,43):
		var p:=threshold+out*(i*.1)
		if contains(floors,p) or (yard.size()>=3 and not Geometry2D.is_point_in_polygon(p,yard)):break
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

static func fit(model:Node3D,design:Dictionary,sample:Callable)->void:
	if design.is_empty() or model.get_child_count()==0:return
	var kind:=str(design.get("id","")).get_slice("@",0)
	if kind in ["field","bridge","dock","harbor","fisher","shipyard","watermill","theater","story_circle"] or kind in preload("res://scripts/fortification_profile.gd").TYPES:return
	var geometry:=Plan.plan_geometry(design)
	if geometry.floors.is_empty():return
	var raw:Node3D=model.get_child(0)
	var pose:=model.transform*raw.transform
	var origin:=Collision.origin(design)
	var locate:=func(p:Vector2)->Vector2:
		var v:Vector3=pose*vertex((p-origin)/Plan.PX_PER_M,0.)
		return Vector2(v.x,v.z)
	var floors:Array[PackedVector2Array]=[]
	var low:=INF
	var high:=-INF
	var walls:Array[Dictionary]=[]
	for polygon:PackedVector2Array in geometry.floors:
		var floor_poly:=PackedVector2Array()
		for p in polygon:floor_poly.append(locate.call(p))
		if floor_poly.size()>=3:floors.append(floor_poly)
	if floors.is_empty():return
	for wall:Dictionary in geometry.walls:
		if wall.group!="outer":continue
		var a:Vector2=locate.call(wall.a)
		var b:Vector2=locate.call(wall.b)
		if a.distance_squared_to(b)<.00001:continue
		var n:=ceili(a.distance_to(b)/.65)
		var levels:=PackedFloat32Array()
		for i in n+1:
			var p:=a.lerp(b,float(i)/n)
			var h:=float(sample.call(p.x,p.y))
			levels.append(h)
			high=maxf(high,h)
			low=minf(low,h)
		walls.append({"a":a,"b":b,"levels":levels})
	if walls.is_empty() or (high-low<.065 and absf(pose.origin.y-low)<.07):return
	var level:=maxf(high+.035,pose.origin.y)
	model.position.y+=level-pose.origin.y
	var walk:Array=[]
	for floor_poly in floors:walk.append([floor_poly,level+.008*pose.basis.y.length()])
	var skirt:=SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var variant:=int(model.get_meta("material_variant",0))
	skirt.set_material(Finish.get_finish("rubble",variant))
	for edge:Dictionary in walls:
		var normal:=vertex(surface_at(floors,edge),0.)
		var n:int=edge.levels.size()-1
		for i in n:
			var a:Vector2=edge.a.lerp(edge.b,float(i)/n)
			var b:Vector2=edge.a.lerp(edge.b,float(i+1)/n)
			quad(skirt,vertex(a,level+.004),vertex(b,level+.004),vertex(b,edge.levels[i+1]-.14),vertex(a,edge.levels[i]-.14),normal)
	var mesh:=skirt.commit()
	var yard:=PackedVector2Array()
	for p:Dictionary in design.get("yard",[]) if design.get("yard") is Array else []:yard.append(locate.call(Plan.point(p)))
	var stairs:=SurfaceTool.new()
	stairs.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs.set_material(Finish.get_finish("wood" if str(design.get("wallStyle","")) in ["wood","stave","thatch","wattle","plank"] or kind=="house" and not "@" in str(design.id) else "rubble",variant))
	for opening:Dictionary in design.get("openings",[]):
		if opening.type!="door" or opening.get("group","outer")!="outer":continue
		var door:Vector2=locate.call(Plan.point(opening.point))
		var hit:=Plan.nearest_wall(door,walls,.28)
		if hit.is_empty():continue
		var out:=surface_at(floors,hit.edge)
		if hit.edge.a.distance_to(hit.edge.b)<.7:
			# At the junction of two segments of a round hut, bisect the turn.
			var normals:=Vector2.ZERO
			for edge:Dictionary in walls:
				if minf(door.distance_to(edge.a),door.distance_to(edge.b))<.04:normals+=surface_at(floors,edge)
			if normals.length_squared()>.1:out=normals.normalized()
		add_stairs(stairs,walk,hit.point,out,level,sample,floors,yard)
	if walk.size()>floors.size():stairs.commit(mesh)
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
