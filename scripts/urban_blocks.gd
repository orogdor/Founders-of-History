extends RefCounted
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
	var best := {}
	var longest := 1.8
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i+1)%poly.size()]
		var length := a.distance_to(b)
		if length <= longest:continue
		var mid := (a+b)*.5
		for road: Dictionary in index.get(Vector2i((mid/CELL).floor()),[]):
			if absf((b-a).normalized().dot(road.axis)) < .99:continue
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

# Keep the usable land on either side of a public reserve. Clipper returns
# enclosed holes as reversed rings; split through the reserve so subsequent
# plot carving only has to represent simple polygons.
static func subtract_reserve(block: PackedVector2Array, reserve: PackedVector2Array, split := true) -> Array:
	var bounds := Land.bounds(reserve)
	if not Land.bounds(block).intersects(bounds):return [block]
	var kept := []
	for piece in Geometry2D.clip_polygons(block,reserve):
		if Geometry2D.is_polygon_clockwise(piece):
			if not split:return []
			var axis := Vector2.RIGHT if bounds.size.x>=bounds.size.y else Vector2.DOWN
			var result := []
			for half in bisect(block,axis,bounds.get_center().dot(axis)):
				result.append_array(subtract_reserve(half,reserve,false))
			return result
		if Land.area(piece)>=20.:kept.append(piece)
	return kept

static func overlaps_reserve(polygon: PackedVector2Array, reserve: Rect2, offset := Vector2.ZERO) -> bool:
	var local := Rect2(reserve.position-offset,reserve.size)
	if not local.has_area() or not Land.bounds(polygon).intersects(local):return false
	for overlap in Geometry2D.intersect_polygons(polygon,Land.rect_points(local)):
		if Land.area(overlap)>.01:return true
	return false

static func survey(boundary: PackedVector2Array, lanes: Array, center: Vector2, offset: Vector2, walled: bool, plaza: Rect2) -> Array:
	var blocks: Array = [boundary]
	var index := {}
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
			for block:PackedVector2Array in blocks:
				next.append_array(subtract_reserve(block,strip))
			blocks=next
	if plaza.has_area():
		var free := []
		for block:PackedVector2Array in blocks:
			free.append_array(subtract_reserve(block,Land.rect_points(plaza)))
		blocks=free
	var result := []
	while not blocks.is_empty():
		var plot:PackedVector2Array=blocks.pop_back()
		var front:=street_edge(plot,index)
		if front.is_empty():continue
		var inward:Vector2=front.door.direction_to(front.mid)
		var axis:Vector2=front.axis
		var box:=Rect2(Vector2(plot[0].dot(axis),plot[0].dot(inward)),Vector2.ZERO)
		for v in plot:box=box.expand(Vector2(v.dot(axis),v.dot(inward)))
		var area:=Land.area(plot)
		var cut_depth:=box.size.y>18. and (box.size.x<17. or box.size.y>box.size.x)
		var min_area:=64. if walled else 95.
		var max_frontage:=11.4 if walled else 13.
		if area>min_area and (box.size.x>max_frontage or box.size.y>18.):
			var divided:=false
			# A cut across a deep one-sided block would landlock the rear title.
			# In that case divide along the frontage and retain deep private yards.
			for depth:bool in [cut_depth,not cut_depth]:
				var normal:=inward if depth else axis
				var lo:=box.position.y if depth else box.position.x
				var span:=box.size.y if depth else box.size.x
				if span<(15. if depth else 10.):continue
				# Keep the organic, off-centre cut when it works. A notch can
				# leave a small inaccessible sliver; try the centre before
				# abandoning a whole large block.
				var jitter:=.46+.01*posmod(hash(front.mid.round()),9)
				for fraction:float in [jitter,.5,.4,.6]:
					var parts:=bisect(plot,normal,lo+span*fraction)
					if parts.size()<2 or not parts.all(func(p):return Land.area(p)>=(32. if walled else 16.) and Land.area(p)<area-1.):continue
					if not parts.all(func(p):return not street_edge(p,index).is_empty()):continue
					blocks.append_array(parts)
					divided=true
					break
				if divided:break
			if divided:continue
		if area<32. or area>300.:continue
		var at:Vector2=front.mid+inward*minf(4.,box.size.y*.45)
		if not Geometry2D.is_point_in_polygon(at,plot):continue
		var yaw:=atan2(-inward.x,-inward.y)
		var outline:=[]
		for v in plot:
			var local:Vector2=(v-at).rotated(yaw)
			outline.append({"x":local.x,"y":local.y})
		var door:Vector2=front.door-offset
		var location:=at-offset
		var zone: String="centre" if at.distance_to(center)<30. else "residential" if walled or at.distance_to(center)<60. else "suburb"
		result.append({"type":"house","x":location.x,"z":location.y,"angle":yaw,"width":box.size.x,"depth":box.size.y,"outline":outline,"urbanZone":zone,"denseRow":walled,"streetHome":true,"plannedByCity":true,"clipped":false,"interest":0.,"streetAddress":{"lane":front.lane,"station":front.station,"x":door.x,"z":door.y,"width":front.width,"from":{"x":front.from.x-offset.x,"z":front.from.y-offset.y},"to":{"x":front.to.x-offset.x,"z":front.to.y-offset.y}}})
	result.sort_custom(func(a,b):return Vector2(a.x,a.z).distance_squared_to(center-offset)<Vector2(b.x,b.z).distance_squared_to(center-offset))
	return result
