extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Fit a private yard in world space. Only the finished outline is saved.
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Collision = preload("res://scripts/house_plan_collision.gd")
const Fits = preload("res://data/building_fits.json")
const Farm = preload("res://scripts/farming.gd")

static func rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])

static func bounds(poly: PackedVector2Array) -> Rect2:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly: box = box.expand(p)
	return box

static func area(poly: PackedVector2Array) -> float:
	var total := 0.
	for i in poly.size(): total += poly[i].cross(poly[(i+1)%poly.size()])
	return absf(total)*.5

static func transform_poly(poly: PackedVector2Array, at: Vector2, yaw: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly: result.append(at+p.rotated(-yaw))
	return result

# Only the connected piece containing the entire house can belong to the family.
# Keep blocked islands outside the claim by giving them a passage to the edge.
static func subtract(lot: PackedVector2Array, blocker: PackedVector2Array, core: PackedVector2Array) -> PackedVector2Array:
	Aside.breathe()
	if not bounds(lot).intersects(bounds(blocker)): return lot
	var pieces := Geometry2D.clip_polygons(lot,blocker)
	if pieces.any(func(piece):return Geometry2D.is_polygon_clockwise(piece)):
		# A road can enter the envelope halfway down a scan row. Open the
		# isolated obstacle to the nearest edge which preserves the house.
		var obstacle:=bounds(blocker)
		var enclosing:=bounds(lot).grow(.1)
		var options:=[Rect2(Vector2(enclosing.position.x,obstacle.position.y),Vector2(obstacle.end.x-enclosing.position.x,obstacle.size.y)),Rect2(obstacle.position,Vector2(enclosing.end.x-obstacle.position.x,obstacle.size.y)),Rect2(Vector2(obstacle.position.x,enclosing.position.y),Vector2(obstacle.size.x,obstacle.end.y-enclosing.position.y)),Rect2(obstacle.position,Vector2(obstacle.size.x,enclosing.end.y-obstacle.position.y))]
		options.sort_custom(func(a,b):return a.get_area()<b.get_area())
		for strip:Rect2 in options:
			for piece in Geometry2D.clip_polygons(lot,rect_points(strip)):
				if not Geometry2D.is_polygon_clockwise(piece) and Geometry2D.clip_polygons(core,piece).is_empty():return piece
		return PackedVector2Array()
	for piece in pieces:
		if Geometry2D.clip_polygons(core,piece).is_empty(): return piece
	return PackedVector2Array()

static func align_front(plan: Dictionary) -> Vector2:
	for opening: Dictionary in plan.get("openings",[]):
		if opening.type=="door" and opening.get("group","outer")=="outer": return Plan.point(opening.point)
	return Collision.origin(plan)

static func soften(poly:PackedVector2Array,core:PackedVector2Array)->PackedVector2Array:
	Aside.breathe()
	# Remove short outward grid steps without claiming any blocked cell.
	var i:=0
	while i<poly.size() and poly.size()>4:
		var a:=poly[(i+poly.size()-1)%poly.size()]
		var b:=poly[i]
		var c:=poly[(i+1)%poly.size()]
		if (b-a).cross(c-b)>=0. and b.distance_to(Geometry2D.get_closest_point_to_segment(b,a,c))<=.77:
			var candidate:=poly.duplicate();candidate.remove_at(i)
			if Geometry2D.clip_polygons(core,candidate).is_empty() and Geometry2D.clip_polygons(candidate,poly).is_empty():
				poly=candidate;continue
		i+=1
	return poly

# On a party side a town house stands against the plot boundary and the
# neighbouring house, as in a continuous street row. Keep only the wall.
const PARTY_MARGIN:=.04

# Only new, unsurveyed homes use this allowance. The saved polygon remains
# authoritative, even if a village later becomes part of a walled town.
static func setting(city:Dictionary, position:Vector2, offer:Dictionary={}) -> String:
	Aside.breathe()
	var address:String=offer.get("streetAddress",{}).get("lane","")
	if offer.get("denseRow",false) or offer.get("urbanZone","")=="centre" or address.begins_with("core/") or address.begins_with("wallside/") or address.begins_with("borough/"):
		return "town"
	if offer.get("urbanZone","")=="suburb" or city.get("villageStop",false) or city.has("districtOf"):
		return "village"
	var nearby:=0
	var settled:=0
	var centre:=Vector2.ZERO
	for b:Dictionary in city.economy.buildings:
		if b.get("virtual",false) or float(b.get("hp",1.))<=0.:continue
		if b.type=="hall":centre=Vector2(b.x,b.z)
		if b.type=="house":settled+=1
		if b.type in ["house","market","hall","trading_post"] and position.distance_squared_to(Vector2(b.x,b.z))<24.*24.:
			nearby+=1
	if settled<3:return "first"
	if nearby>=4 or position.distance_squared_to(centre)<50.*50.:return "town"
	return "village"

static func preferred_depth(context:String, position:Vector2)->float:
	var roll:=posmod(hash([Vector2i(position.round()),"rear"]),8)
	match context:
		"first":return 1.85+roll*.07
		"town":return 1.85+roll*.16
		"village":return 5.8+roll*.54
	return 4.

# A shared threshold and the front corners never move when the owner
# drags the rear edge. The side returns vary independently. Rear corners
# can be splayed, stepped around a work bay, or follow a sloping boundary.
static func garden(core:Rect2,front:float,depth:float,width:float,position:Vector2,context:String,extra:float)->PackedVector2Array:
	Aside.breathe()
	var seed_value:=hash([Vector2i(position.round()),"boundary"])
	var hand:=posmod(seed_value,2)
	var rear:=core.position.y-clampf(depth,1.8,11.)
	var allowance:=width
	match context:
		"first":allowance=width*.49
		"town":allowance=width*.56
		"village":allowance=width*1.36
	var wider:=allowance*(1.02+.09*posmod(seed_value>>4,5))+extra
	var narrower:=allowance*(.68+.06*posmod(seed_value>>8,5))+extra
	var x0:=core.position.x-(wider if hand==0 else narrower)
	var x1:=core.end.x+(wider if hand==1 else narrower)
	var cut:=minf((x1-x0)*.26,depth*.53)
	var corner:=minf(.86,allowance*.58)
	var shape:=posmod(seed_value>>11,5)
	var points:=PackedVector2Array()
	match shape:
		0:
			points.append_array(PackedVector2Array([Vector2(x0,rear+.54*cut),Vector2(x1-cut,rear),Vector2(x1,rear+cut)]))
		1:
			points.append_array(PackedVector2Array([Vector2(x0,rear+cut),Vector2(x0+cut,rear+cut),Vector2(x0+cut,rear),Vector2(x1,rear+cut*.3)]))
		2:
			points.append_array(PackedVector2Array([Vector2(x0+cut,rear),Vector2(x1,rear+.75*cut),Vector2(x1,core.position.y)]))
		3:
			points.append_array(PackedVector2Array([Vector2(x0,rear),Vector2(x1-cut,rear),Vector2(x1-cut,rear+cut*.76),Vector2(x1,rear+cut*.76)]))
		_:
			points.append_array(PackedVector2Array([Vector2(x0,rear+cut*.75),Vector2(x0+cut,rear),Vector2(x1-cut*.7,rear),Vector2(x1,rear+cut)]))
	if shape==2:points.insert(0,Vector2(x0,core.position.y))
	if hand==1:points.append(Vector2(x1,front-corner))
	points.append(Vector2(x1-corner if hand==1 else x1,front))
	points.append(Vector2(x0+corner if hand==0 else x0,front))
	if hand==0:points.append(Vector2(x0,front-corner))
	return points

static func fit(plan: Dictionary, position: Vector2, yaw: float, nav: LocalNavigation, blockers: Array, depth: float, visual: PackedVector4Array, extra_width:=0., parcel:=PackedVector2Array(), party:=0., context:="", neighbours:Array[PackedVector2Array]=[]) -> Dictionary:
	Aside.breathe()
	var model: Dictionary=Fits.data[plan.id]
	var factor:=Vector2(model.scale[0],model.scale[2])/Plan.PX_PER_M
	var offset:=Vector2(model.offset[0],model.offset[2])
	var origin:=Collision.origin(plan)
	var floors:=PackedVector2Array()
	for room: Dictionary in plan.rooms:
		for p in Plan.room_polygon(room): floors.append((p-origin)*factor+offset)
	if floors.is_empty(): return {}
	var core_box:=bounds(floors).grow(.42)
	if plan.get("denseRow",false) and parcel.size()>=3:
		core_box=bounds(floors).grow(.04)
	elif party!=0. and parcel.size()>=3:
		core_box=bounds(floors).grow_individual(PARTY_MARGIN if party<0. else .42,.42,PARTY_MARGIN if party>0. else .42,.42)
	var core:=transform_poly(rect_points(core_box),position,yaw)
	if plan.get("plotRoof",false):core=transform_poly(floors,position,yaw)
	var front:=(align_front(plan)-origin)*factor+offset
	var width:float=[1.85,2.45,3.2][int(plan.siteShape)]
	var front_z:=maxf(front.y+1.35,core_box.end.y+.7)
	var lot:=PackedVector2Array()
	if parcel.is_empty():
		var extent:=preferred_depth(context,position) if depth<=0. else depth
		lot=transform_poly(garden(core_box,front_z,extent,width,position,context,extra_width),position,yaw)
	if parcel.size()>=3:
		# Keep the boundary wall within the title, even between adjoining yards.
		if plan.get("partyFrontage",false):
			# Check against the legal title with a millimetre of tolerance for
			# the two model/world floating-point coordinate conversions.
			var limit:=Geometry2D.offset_polygon(parcel,.001,Geometry2D.JOIN_MITER)
			if limit.size()!=1 or not Geometry2D.clip_polygons(core,limit[0]).is_empty():return {}
			lot=parcel
		else:
			var inner:=Geometry2D.offset_polygon(parcel,-.09)
			if inner.size()!=1 or not Geometry2D.clip_polygons(core,inner[0]).is_empty():return {}
			lot=inner[0]
	var desired_area:=area(lot)
	var box:=bounds(lot)
	for blocker: PackedVector2Array in blockers:
		lot=subtract(lot,blocker,core)
		if lot.is_empty(): return {}
	if nav!=null:
		var reference:=0.
		if not visual.is_empty(): reference=preload("res://scripts/detail_terrain.gd").visual_sample(visual,position.x,position.y).z
		# A party wall stands on the title boundary. The neighbour's blocked
		# cells reach over that line on the one-metre grid; the neighbour's
		# title is already a blocker, so only cells well inside this title count.
		var own:=PackedVector2Array()
		if (party!=0. or plan.get("partyFrontage",false) or plan.get("denseRow",false)) and parcel.size()>=3:
			var shrunk:=Geometry2D.offset_polygon(parcel,-.6)
			if shrunk.size()==1:own=shrunk[0]
		# An angled neighbour's surveyed polygon is already subtracted above.
		# Do not carve a second, stepped line along its side just because
		# the neighbour's fence also marked an entire navigation cell.
		var adjacent:Array[PackedVector2Array]=[]
		for title in neighbours:
			if bounds(title).intersects(box.grow(.74)):adjacent.append(title)
		# Clip each contiguous blocked run, including the full width of the road cells.
		for z in range(floori(box.position.y-.5),ceili(box.end.y+.5)+1):
			var start:=0
			var in_run:=false
			var last:=ceili(box.end.x+.5)+1
			for x in range(floori(box.position.x-.5),last+1):
				var blocked:=false
				if x<last and (own.is_empty() or Geometry2D.is_point_in_polygon(Vector2(x,z),own)):
					var cell:=nav.index(x,z)
					var reserved:=cell<0 or nav.road_strength(cell)>=4.
					blocked=reserved or not nav.is_site_open(x,z)
					if blocked and not reserved and not adjacent.is_empty() and cell<nav.base.size() and nav.base[cell]!=0 and not nav.is_open(x,z):
						var point:=Vector2(x,z)
						for title in adjacent:
							if Geometry2D.is_point_in_polygon(point,title) and not Geometry2D.is_point_in_polygon(point,lot):
								blocked=false
								break
					if not blocked and not visual.is_empty():
						var sample:=preload("res://scripts/detail_terrain.gd").visual_sample(visual,x,z)
						blocked=sample.z<0. or absf(sample.z-reference)>1.8
				if blocked and not in_run: start=x;in_run=true
				elif not blocked and in_run:
					in_run=false
					lot=subtract(lot,rect_points(Rect2(start-.51,z-.51,x-start+.02,1.02)),core)
					if lot.is_empty(): return {}
	if area(lot)<desired_area-.01:lot=soften(lot,core)
	if parcel.is_empty() and extra_width==0. and area(lot)<desired_area*.82:
		var width_gain:=minf(2.,(desired_area-area(lot))/maxf(2.,box.size.y*2.))
		var wider:=fit(plan,position,yaw,nav,blockers,depth,visual,width_gain,parcel,party,context,neighbours)
		if wider.has("parcel") and area(wider.parcel)>area(lot)+.5:return wider
	if area(lot)-area(core)<(3. if plan.get("plotRoof",false) else [7.,13.,22.][int(plan.siteShape)]): return {}
	var usable:=false
	var usable_core:=Geometry2D.offset_polygon(core,.85)
	for interior in Geometry2D.offset_polygon(lot,-.85):
		if not usable_core.is_empty() and not Geometry2D.clip_polygons(interior,usable_core[0]).is_empty(): usable=true
	if not usable:return {}
	var door:=position+front.rotated(-yaw)
	var ray:=Vector2.DOWN.rotated(-yaw)
	var gate:=door
	var closest:=INF
	for i in lot.size():
		var hit:Variant=Geometry2D.segment_intersects_segment(door,door+ray*48.,lot[i],lot[(i+1)%lot.size()])
		if hit is Vector2 and door.distance_to(hit)<closest:
			closest=door.distance_to(hit);gate=hit
	if not is_finite(closest) or closest<(.04 if plan.get("plotRoof",false) else .55): return {}
	var local_point:=func(p:Vector2)->Vector2: return origin+((p-position).rotated(yaw)-offset)/factor
	var result:=plan.duplicate(true)
	if not context.is_empty():result.yardSetting=context
	result.lotOrigin=Plan.dict_point(origin)
	result.lotGate=Plan.dict_point(local_point.call(gate))
	result.lotArea=snappedf(area(lot),.1)
	result.yard=[]
	var local_boundary:=PackedVector2Array()
	for p in lot:
		var v:Vector2=local_point.call(p)
		local_boundary.append(v);result.yard.append(Plan.dict_point(v))
	# A stock garden may have had beds and trees in the land trimmed away.
	result.items=result.items.filter(func(item):
		var dims:Array=preload("res://data/house_editor_catalog.json").data.itemSizes.get(item.type,[12,12])
		var size:=Vector2(float(dims[0]),float(dims[1]))
		return Geometry2D.clip_polygons(rect_points(Rect2(Plan.point(item.point)-size*.5,size)),local_boundary).is_empty())
	result.fences=[]
	return {"design":result,"parcel":lot,"gate":gate,"point":position}

static func field_outline(field:Dictionary)->PackedVector2Array:
	var size:=Farm.field_size(field)
	var dim:=Vector2(size.width,size.depth)
	var angle:=float(field.get("buildingRotationV228",0.)) if field.get("freeRotationV243",false) else 0.
	return transform_poly(rect_points(Rect2(-dim*.5,dim)),Vector2(field.x,field.z),angle)
