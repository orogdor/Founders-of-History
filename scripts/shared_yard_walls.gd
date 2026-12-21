extends RefCounted
## Resolve adjoining private walls from their surveyed geometry. Each title
## retains its full boundary so removing a neighbour restores the exposed side.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Fits=preload("res://data/building_fits.json")
const Fence=preload("res://scripts/house_fence.gd")
const Fort=preload("res://scripts/fortress_frontage.gd")
static var cache:Dictionary={}

static func house_scale(b:Dictionary)->Vector2:
	var scale:Variant=b.get("shellScale")
	if scale is Array and scale.size()==3:return Vector2(scale[0],scale[2])
	if int(b.get("houseUpgradeLevelV218",0))>0 and not b.houseDesignV354.has("lotOrigin"):return Vector2(1.12,1.10)
	return Vector2.ONE

static func resolved_plan(plan:Dictionary,fences:Array)->Dictionary:
	# Hand-drawn houses may be centered on their original fence extents.
	return plan.merged({"fences":fences,"modelOrigin":Plan.dict_point(Collision.origin(plan))},true)

static func overlap_on_wall(a:Vector2,b:Vector2,center:Vector2,edge:Dictionary)->Vector2:
	var length:=a.distance_to(b)
	if length<1.:return Vector2.ZERO
	var axis:=a.direction_to(b)
	var c:Vector2=edge.a
	var d:Vector2=edge.b
	if absf(axis.cross(c.direction_to(d)))>(.12 if edge.has("curtain") else .05):return Vector2.ZERO
	var pad:=1.65 if edge.has("curtain") else .55
	var first:=Geometry2D.get_closest_point_to_segment(a,c,d)
	var last:=Geometry2D.get_closest_point_to_segment(b,c,d)
	if maxf(absf(axis.cross(first-a)),absf(axis.cross(last-a)))>pad:return Vector2.ZERO
	if axis.cross(center-a)*axis.cross(edge.center-a)>=0.:return Vector2.ZERO
	var lo:=maxf(0.,minf(axis.dot(c-a),axis.dot(d-a)))
	var hi:=minf(length,maxf(axis.dot(c-a),axis.dot(d-a)))
	return Vector2(lo/length,hi/length) if hi-lo>=1. else Vector2.ZERO

static func effective(buildings:Array)->Dictionary:
	var homes:Array=[]
	var signature:Array=[]
	var curtains:Array=[]
	var entrances:Array=[]
	for i in buildings.size():
		var b:Dictionary=buildings[i]
		if not Fort.standing(b):continue
		if b.type in Fort.Profile.TYPES:
			signature.append([i,b.type,b.x,b.z,Fort.Profile.angle(b),Fort.Profile.span(b),Fort.Profile.depth(b),Fort.Profile.tower_radius(b),b.get("team",-1),Fort.Profile.uses_model(b),b.get("wallStair",false)])
			if b.type in Fort.Profile.WALLS and Fort.Profile.uses_model(b):curtains.append(b)
			if Fort.has_passage(b):entrances.append(b)
			continue
		if b.type!="house":continue
		var plan:Dictionary=b.get("houseDesignV354",{})
		if not Fits.data.has(plan.get("id","")) or plan.get("fences",[]).is_empty():continue
		homes.append(i)
		var origin_key:Variant=plan.get("modelOrigin",plan.get("lotOrigin"))
		if origin_key==null:origin_key=hash(plan)
		signature.append([i,b.x,b.z,b.get("buildingRotationV228",0.),plan.id,origin_key,house_scale(b),hash(plan.fences),b.get("team",-1)])
	if homes.is_empty() or (homes.size()==1 and curtains.is_empty() and entrances.is_empty()):return {}
	if cache.has(signature):return cache[signature]
	var result:Dictionary={}
	var grid:Dictionary={}
	for wall:Dictionary in curtains:
		var face:float=Fort.Profile.depth(wall)
		for interval:Vector2 in Fort.Walls.visible_spans(wall,buildings):
			for side:float in [-1.,1.]:
				var a:=Fort.Profile.world_point(Vector2(interval.x,face*side),wall)
				var d:=Fort.Profile.world_point(Vector2(interval.y,face*side),wall)
				var edge:={"a":a,"b":d,"center":Vector2(wall.x,wall.z),"curtain":true,"team":wall.get("team",-1)}
				var box:=Rect2(a,Vector2.ZERO).expand(d)
				for x in range(floori(box.position.x/16.),floori(box.end.x/16.)+1):
					for z in range(floori(box.position.y/16.),floori(box.end.y/16.)+1):
						var key:=Vector2i(x,z)
						if not grid.has(key):grid[key]=[]
						grid[key].append(edge)
	for i:int in homes:
		var b:Dictionary=buildings[i]
		var plan:Dictionary=b.houseDesignV354
		var fit:Dictionary=Fits.data[plan.id]
		var scale:=Vector2(fit.scale[0],fit.scale[2])/Plan.PX_PER_M
		var origin:=Collision.origin(plan)
		var yaw:=-float(b.get("buildingRotationV228",0.))
		var center:=Vector2(b.x,b.z)
		var pose:=Transform2D(yaw,house_scale(b),0.,center)*Transform2D(0.,scale,0.,Vector2(fit.offset[0],fit.offset[2])-origin*scale)
		var cell:=Vector2i((center/16.).floor())
		var nearby:Array=[]
		for dx in range(-1,2):
			for dz in range(-1,2):
				for edge:Dictionary in grid.get(cell+Vector2i(dx,dz),[]):
					if edge.get("team",-1)==b.get("team",-1) and not nearby.has(edge):nearby.append(edge)
		var visible:Array=[]
		var edges:Array=[]
		var shared:=false
		var lines:Array=Fence.layout(plan) if plan.fences.any(func(f):return f.kind in ["rail","stoneLine","palisadeLine"] and not f.get("domesticWall",false)) else Fence.front_returns(plan)
		for f:Dictionary in lines:
			if f.kind not in ["rail","stoneLine","palisadeLine"]:
				visible.append(f)
				continue
			var parts:=[f]
			for entry:Dictionary in entrances:
				if center.distance_squared_to(Vector2(entry.x,entry.z))>625.:continue
				var a:=pose*Plan.point(f.a)
				var end:=pose*Plan.point(f.b)
				var clipped:=Geometry2D.clip_polyline_with_polygon(PackedVector2Array([a,end]),Fort.passage(entry))
				if clipped.size()==1 and clipped[0][0].distance_to(a)<.005 and clipped[0][-1].distance_to(end)<.005:continue
				shared=true
				var outside:Array=[]
				for part:Dictionary in parts:
					var segment:=PackedVector2Array([pose*Plan.point(part.a),pose*Plan.point(part.b)])
					for line:PackedVector2Array in Geometry2D.clip_polyline_with_polygon(segment,Fort.passage(entry)):
						if line.size()>=2:outside.append(part.merged({"a":Plan.dict_point(pose.affine_inverse()*line[0]),"b":Plan.dict_point(pose.affine_inverse()*line[-1])},true))
				parts=outside
			for edge:Dictionary in nearby:
				var trimmed:Array=[]
				for part:Dictionary in parts:
					var a:=pose*Plan.point(part.a)
					var b_end:=pose*Plan.point(part.b)
					var span:=overlap_on_wall(a,b_end,center,edge)
					if span==Vector2.ZERO:
						trimmed.append(part)
						continue
					shared=true
					trimmed.append_array(Fence.subtract(part,span.x,span.y))
					# Return the two short ends to the existing neighbour's wall.
					for station:float in [span.x,span.y]:
						var end:=a.lerp(b_end,station)
						var contact:=Geometry2D.get_closest_point_to_segment(end,edge.a,edge.b)
						if end.distance_to(contact)>.08 and not entrances.any(func(entry):return end.distance_squared_to(Vector2(entry.x,entry.z))<144. and not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([end,contact]),Fort.passage(entry)).is_empty()):
							visible.append(f.merged({"a":Plan.dict_point(pose.affine_inverse()*end),"b":Plan.dict_point(pose.affine_inverse()*contact)},true))
				parts=trimmed
				if parts.is_empty():break
			visible.append_array(parts)
			for part:Dictionary in parts:
				edges.append({"a":pose*Plan.point(part.a),"b":pose*Plan.point(part.b),"center":center,"team":b.get("team",-1)})
		if shared:result[i]=visible
		if not grid.has(cell):grid[cell]=[]
		grid[cell].append_array(edges)
	if cache.size()>=8:cache.erase(cache.keys()[0])
	cache[signature]=result
	return result
