extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Survey land between road reserves, then split each block into street titles.
const Land = preload("res://scripts/house_free_lot.gd")
const CELL := 24.

static func cells(box: Rect2) -> Array:
	var result := []
	for x in range(floori(box.position.x/CELL),floori(box.end.x/CELL)+1):
		for z in range(floori(box.position.y/CELL),floori(box.end.y/CELL)+1):
			result.append(Vector2i(x,z))
	return result

static func width(lane: Dictionary) -> float:
	var rank := float(lane.priority)
	var spread := posmod(hash(lane.key),101)*.01
	if rank <= 0.:return 5.+3.*spread
	if rank < 8.:return 2.5+1.5*spread
	return 1.+spread

static func street_edge(poly: PackedVector2Array, index: Dictionary) -> Dictionary:
	Aside.breathe()
	var best := {}
	var longest := 1.8
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i+1)%poly.size()]
		var length := a.distance_to(b)
		if length <= longest:continue
		var mid := (a+b)*.5
		var direction:=(b-a).normalized()
		for road: Dictionary in index.get(Vector2i((mid/CELL).floor()),[]):
			if absf(direction.dot(road.axis)) < .99:continue
			var curb := Geometry2D.get_closest_point_to_segment(mid,road.a,road.b)
			if absf(mid.distance_to(curb)-float(road.half)) > .08:continue
			longest=length
			best={"from":Geometry2D.get_closest_point_to_segment(a,road.a,road.b),"to":Geometry2D.get_closest_point_to_segment(b,road.a,road.b),"mid":mid,"door":curb,"axis":road.axis,"lane":road.lane,"station":road.station+curb.distance_to(road.a),"width":road.half*2.}
	return best

static func bisect(poly: PackedVector2Array, normal: Vector2, t: float) -> Array:
	var side := normal.orthogonal()
	var pivot := normal*t
	var mask := PackedVector2Array([pivot-side*2048.,pivot+side*2048.,pivot+side*2048.+normal*2048.,pivot-side*2048.+normal*2048.])
	var parts := Geometry2D.intersect_polygons(poly,mask)
	parts.append_array(Geometry2D.clip_polygons(poly,mask))
	return parts

# Join adjoining vacant titles for a larger service or workshop. The union
# must contain the entire footprint. A street gap or an enclosed island
# produces multiple rings and cannot be purchased as one parcel.
static func assemble(lot:Dictionary,needed:PackedVector2Array,index:Dictionary,available:Callable)->Dictionary:
	Aside.breathe()
	var market:=preload("res://scripts/land_market.gd")
	var total:=market.polygon(lot)
	if not available.call(total):return {}
	var near:=[]
	for cell in cells(Land.bounds(needed)):
		for other:Dictionary in index.get(cell,[]):
			if other==lot or near.has(other):continue
			if not Geometry2D.intersect_polygons(needed,market.polygon(other)).is_empty():near.append(other)
	for step in 5:
		if Geometry2D.clip_polygons(needed,total).is_empty():
			var combined:=lot.duplicate(true)
			combined.outline=[]
			var origin:=Vector2(lot.x,lot.z)
			for vertex in total:
				var p:Vector2=(vertex-origin).rotated(lot.angle)
				combined.outline.append({"x":p.x,"y":p.y})
			return combined
		var enlarged:=false
		for i in near.size():
			var candidate:=market.polygon(near[i])
			var union:=Geometry2D.merge_polygons(total,candidate)
			if union.size()!=1 or not available.call(candidate):continue
			total=union[0]
			near.remove_at(i)
			enlarged=true
			break
		if not enlarged:break
	return {}

static func survey(boundary: PackedVector2Array, lanes: Array, center: Vector2, offset: Vector2, walled: bool, plaza: Rect2) -> Array:
	Aside.breathe()
	var blocks: Array = [boundary]
	var block_bounds:Array[Rect2]=[Land.bounds(boundary)]
	var index := {}
	var holes := []
	for lane: Dictionary in lanes:
		var half := width(lane)*.5
		for i in range(1,lane.points.size()):
			var a:Vector2=lane.points[i-1]
			var b:Vector2=lane.points[i]
			if a.distance_squared_to(b)<.01:continue
			var segment := {"a":a,"b":b,"axis":a.direction_to(b),"half":half,"lane":lane.key,"station":lane.distances[i-1]}
			for cell in cells(Rect2(a,Vector2.ZERO).expand(b).grow(half+.2)):
				if not index.has(cell):index[cell]=[]
				index[cell].append(segment)
		for strip in Geometry2D.offset_polyline(lane.points,half,Geometry2D.JOIN_MITER,Geometry2D.END_SQUARE):
			var next := []
			var next_bounds:Array[Rect2]=[]
			var envelope := Land.bounds(strip)
			for k in blocks.size():
				var block:PackedVector2Array=blocks[k]
				if not block_bounds[k].intersects(envelope):
					next.append(block)
					next_bounds.append(block_bounds[k])
					continue
				for piece in Geometry2D.clip_polygons(block,strip):
					if Geometry2D.is_polygon_clockwise(piece):holes.append(piece)
					elif Land.area(piece)>=20.:
						next.append(piece)
						next_bounds.append(Land.bounds(piece))
			blocks=next
			block_bounds=next_bounds
	if plaza.has_area():holes.append(Land.rect_points(plaza))
	var result := []
	var pending_fronts:Array[Dictionary]=[]
	pending_fronts.resize(blocks.size())
	pending_fronts.fill({})
	while not blocks.is_empty():
		var plot:PackedVector2Array=blocks.pop_back()
		var front:Dictionary=pending_fronts.pop_back()
		if front.is_empty():front=street_edge(plot,index)
		if front.is_empty():continue
		var inward:Vector2=front.door.direction_to(front.mid)
		var axis:Vector2=front.axis
		var box:=Rect2(Vector2(plot[0].dot(axis),plot[0].dot(inward)),Vector2.ZERO)
		for v in plot:box=box.expand(Vector2(v.dot(axis),v.dot(inward)))
		var area:=Land.area(plot)
		# Use the access street, not the rear tip of an irregular plot, to
		# decide whether to reserve growing space or make room for neighbours.
		var distance:float=front.door.distance_to(center)
		var suburban:=not walled and distance>54.
		var central:=walled or distance<40.
		var max_depth:=21.5 if suburban else 14.8 if central else 16.8
		var cut_depth:=box.size.y>max_depth and (box.size.x<17. or box.size.y>box.size.x)
		var min_area:=138. if suburban else 64. if central else 82.
		var max_frontage:=20. if suburban else 10.9 if central else 12.5
		if area>min_area and (box.size.x>max_frontage or box.size.y>max_depth or area>300.):
			var divided:=false
			# A cut across a deep one-sided block would landlock the rear title.
			# In that case divide along the frontage and retain deep private yards.
			for depth:bool in [cut_depth,not cut_depth]:
				var normal:=inward if depth else axis
				var lo:=box.position.y if depth else box.position.x
				var span:=box.size.y if depth else box.size.x
				if span<((14. if central else 15.) if depth else 10.):continue
				var t:=lo+span*(.46+.01*posmod(hash(front.mid.round()),9))
				var parts:=bisect(plot,normal,t)
				if parts.size()<2 or not parts.all(func(p):return Land.area(p)>=(52. if suburban else 32.) and Land.area(p)<area-1.):continue
				var child_fronts:Array[Dictionary]=[]
				for part:PackedVector2Array in parts:
					var child_front:=street_edge(part,index)
					if child_front.is_empty():break
					child_fronts.append(child_front)
				if child_fronts.size()==parts.size():
					blocks.append_array(parts)
					pending_fronts.append_array(child_fronts)
					divided=true
					break
			if divided:continue
		if area<32. or area>300.:continue
		if holes.any(func(h):return not Geometry2D.intersect_polygons(plot,h).is_empty()):continue
		var at:Vector2=front.mid+inward*minf(4.,box.size.y*.45)
		if not Geometry2D.is_point_in_polygon(at,plot):continue
		var yaw:=atan2(-inward.x,-inward.y)
		var outline:=[]
		for v in plot:
			var local:Vector2=(v-at).rotated(yaw)
			outline.append({"x":local.x,"y":local.y})
		var door:Vector2=front.door-offset
		var location:=at-offset
		var zone: String="suburb" if suburban else "centre" if distance<30. else "residential"
		result.append({"type":"house","x":location.x,"z":location.y,"angle":yaw,"width":box.size.x,"depth":box.size.y,"outline":outline,"urbanZone":zone,"denseRow":walled,"streetHome":true,"plannedByCity":true,"clipped":false,"interest":0.,"streetAddress":{"lane":front.lane,"station":front.station,"x":door.x,"z":door.y,"width":front.width,"from":{"x":front.from.x-offset.x,"z":front.from.y-offset.y},"to":{"x":front.to.x-offset.x,"z":front.to.y-offset.y}}})
	result.sort_custom(func(a,b):return Vector2(a.x,a.z).distance_squared_to(center-offset)<Vector2(b.x,b.z).distance_squared_to(center-offset))
	return result
