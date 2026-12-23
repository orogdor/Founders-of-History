extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Historical European/Mediterranean town layout policy, not a universal town template.
const Terrain=preload("res://scripts/terrain_defense_plan.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const CORE=["hall","well","market","warehouse","cellar","study","barracks","archery","chapel","temple","keep","school","library","townhall","guildhall","scriptorium","academy","public_school","high_school"]
const CENTRAL=["market","warehouse","study","cellar","chapel","temple","school","library","townhall","guildhall","scriptorium","academy","public_school","high_school"]
const District=preload("res://scripts/district_context.gd")
const Availability=preload("res://scripts/era_availability.gd")
const CRAFT=["taberna","trading_post","smith","saw","mason","bakery","mill","cartwright","merchant_house","weaver","tailor","jeweler"]
# These parcels have no fixed shore, deposit or field attachment.
const RELOCATABLE=["house","warehouse","study","scriptorium","cellar","library","school","chapel","barracks","archery","mason","saw","smith","bakery","mill","cartwright","weaver","tailor","jeweler","merchant_house","inn","stable"]
const AGRICULTURE=["farm","field","pasture"]
const FIRE_WORKS=["pottery_kiln","bronze_foundry","smelter","coal","powdermill","steelworks","engineworks"]
const OUTER_WORKS=FIRE_WORKS+["saw","mason"]

static func outline(plan:Dictionary)->Array:
	Aside.breathe()
	if plan.get("boundaryV186",[]) is Array and plan.get("boundaryV186",[]).size()>=3:return plan.boundaryV186
	if plan.get("outlineV176",[]) is Array and plan.get("outlineV176",[]).size()>=3:return plan.outlineV176
	if not plan.get("sharedArc",[]).is_empty():
		var result:Array=plan.sharedArc.duplicate()
		for i in range(plan.get("slots",[]).size()-1,-1,-1):
			if plan.slots[i].get("to") is Dictionary:result.append(plan.slots[i].to)
		return result if result.size()>=3 else []
	if plan.get("shape","")=="rectangular-wooden-palisade" and not plan.get("slots",[]).is_empty():
		var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
		for slot in plan.slots:low=low.min(Vector2(slot.x,slot.z));high=high.max(Vector2(slot.x,slot.z))
		return [{"x":low.x,"z":low.y},{"x":high.x,"z":low.y},{"x":high.x,"z":high.y},{"x":low.x,"z":high.y}]
	return []

# Small rectangular palisades have four saved corners. Sample their actual
# edges for the same arc survey used on terrain-following fortifications.
static func survey_outline(plan:Dictionary)->Array:
	Aside.breathe()
	var corners:=outline(plan)
	if corners.size()<3 or corners.size()>=8:return corners
	var samples:=[]
	for i in corners.size():
		var start:=Terrain.point(corners[i]);var end:=Terrain.point(corners[(i+1)%corners.size()])
		var steps:=clampi(ceili(start.distance_to(end)/18.),3,10)
		for j in steps:
			var sample:=start.lerp(end,float(j)/steps)
			samples.append({"x":sample.x,"z":sample.y})
	return samples

const SUPPLY_PAIRS:={"saw":"lumber","mason":"quarry","bakery":"mill","mill":"farm","weaver":"flax_farm","tailor":"weaver","merchant_house":"warehouse","pottery_kiln":"claypit","smith":"smelter","dairy":"pasture"}

static func context(parent:Dictionary,age:int,boundaries_only:=false)->Dictionary:
	Aside.breathe()
	var result:Dictionary={"age":age,"outlines":[],"packedOutlines":[],"slots":[],"core_counts":{},"suppliers":{},"gates":[],"center":Vector2.ZERO,"market":null,"inner":PackedVector2Array()}
	var plans:Array=[]
	var inner:Variant=parent.get("stoneDefensePlanV166")
	if not inner is Dictionary:inner=parent.get("defensePlanV139")
	if not inner is Dictionary:inner=parent.get("stoneDefenseReserveV168")
	if inner is Dictionary:
		plans.append(inner)
		for v:Dictionary in outline(inner):result.inner.append(Terrain.point(v))
	if parent.get("outerRingV184") is Dictionary:plans.append(parent.outerRingV184)
	for plan:Dictionary in plans:
		var boundary:=outline(plan)
		if boundary.size()>=3:
			result.outlines.append(boundary)
			var polygon:=PackedVector2Array()
			for vertex:Dictionary in boundary:polygon.append(Terrain.point(vertex))
			result.packedOutlines.append(polygon)
		if not boundaries_only:
			for slot:Dictionary in plan.get("slots",[]):
				result.slots.append(slot)
				if slot.get("type","") in Profile.GATES:result.gates.append(slot)
	if boundaries_only:return result
	for ctx:Dictionary in District.contexts(parent):
		var offset:=Vector2((int(ctx.get("c",0))-int(parent.get("c",0)))*225.,(int(ctx.get("r",0))-int(parent.get("r",0)))*195.)
		for b:Dictionary in ctx.get("economy",{}).get("buildings",[]):
			if float(b.get("hp",0))<=0 or b.get("virtual",false):continue
			if b.get("ready",false) and not b.get("disabled",false) and SUPPLY_PAIRS.values().has(b.type):
				if not result.suppliers.has(b.type):result.suppliers[b.type]=[]
				result.suppliers[b.type].append(Vector2(b.x,b.z)+offset)
			if b.type not in CORE:continue
			var physical:=b
			if offset!=Vector2.ZERO:
				physical=b.duplicate();physical.x+=offset.x;physical.z+=offset.y
			if b.type=="hall":result.center=Vector2(physical.x,physical.z)
			if result.inner.is_empty() or fits_inner(result,physical):
				result.core_counts[b.type]=int(result.core_counts.get(b.type,0))+1
				if b.type=="market":result.market=Vector2(physical.x,physical.z)
	return result

# Check the occupied rectangle, including any concave cut into its edge.
static func fits_inner(layout:Dictionary,b:Dictionary)->bool:
	var polygon:PackedVector2Array=layout.inner
	if polygon.size()<3:return false
	var center:=Vector2(b.x,b.z)
	var h:=half_size(b)+Vector2.ONE
	var corners:=[center-h,center+Vector2(h.x,-h.y),center+h,center+Vector2(-h.x,h.y)]
	return contains_parcel(polygon,PackedVector2Array(corners))

static func contains_parcel(polygon:PackedVector2Array,parcel:PackedVector2Array)->bool:
	Aside.breathe()
	if polygon.size()<3 or parcel.size()<3:return false
	var bounds:=Rect2(parcel[0],Vector2.ZERO)
	for p:Vector2 in parcel:
		if not Geometry2D.is_point_in_polygon(p,polygon):return false
		bounds=bounds.expand(p)
	for i in polygon.size():
		var a:=polygon[i];var end:=polygon[(i+1)%polygon.size()]
		if maxf(a.x,end.x)<bounds.position.x or minf(a.x,end.x)>bounds.end.x or maxf(a.y,end.y)<bounds.position.y or minf(a.y,end.y)>bounds.end.y:continue
		for j in parcel.size():
			if Geometry2D.segment_intersects_segment(a,end,parcel[j],parcel[(j+1)%parcel.size()])!=null:return false
	return true

static func needs_inner(layout:Dictionary,type:String)->bool:
	return not layout.inner.is_empty() and type in CENTRAL and (type=="market" or first_core_service(layout,type))

static func street_front(layout:Dictionary,type:String,p:Vector2)->float:
	Aside.breathe()
	var score:=preload("res://scripts/historical_town_patterns.gd").near_trade_score(layout,type,p)
	if SUPPLY_PAIRS.has(type):
		var nearest:=INF
		for point:Vector2 in layout.get("suppliers",{}).get(SUPPLY_PAIRS[type],[]):
			nearest=minf(nearest,p.distance_to(point))
		if is_finite(nearest):score+=minf(80.,maxf(0.,nearest-14.))*.48
	if type=="market" and not layout.gates.is_empty():
		var lane:=INF
		for gate:Dictionary in layout.gates:
			var end:=Vector2(gate.x,gate.z)
			if end.distance_squared_to(layout.center)<1.:continue
			lane=minf(lane,p.distance_to(Geometry2D.get_closest_point_to_segment(p,layout.center,end)))
		if lane<INF:score+=absf(lane-13.)*.65+absf(p.distance_to(layout.center)-27.)*.45
	if layout.market!=null and type in ["house","warehouse","merchant_house","inn","study","guildhall"]:
		score+=minf(70.,absf(p.distance_to(layout.market)-(30. if type=="house" else 23.)))*.22
	return score

static func has_protected_successor(layout:Dictionary,type:String,square:Dictionary,buildings:Array)->bool:
	for b:Dictionary in buildings:
		if b.type==type or b.get("virtual",false) or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
		if not Availability.supplies_building(b.type,type):continue
		if type in CORE and not fits_inner(layout,b):continue
		var h:=half_size(b)
		if absf(b.x-square.x)<12.5+maxf(5.,h.x) and absf(b.z-square.z)<11.7+maxf(5.,h.y):continue
		return true
	return false

static func first_core_service(layout:Dictionary,type:String)->bool:
	return type in CORE and int(layout.core_counts.get(type,0))==0

static func inside_any(layout:Dictionary,p:Vector2)->bool:
	for polygon:PackedVector2Array in layout.packedOutlines:
		if Geometry2D.is_point_in_polygon(p,polygon):return true
	return false

static func half_size(b:Dictionary)->Vector2:
	if b.type=="field":return Vector2(float(b.get("width",48))*.5,float(b.get("depth",32))*.5)
	var size:Variant=Nav.clearance(b)
	return Vector2(size.rx,size.rz) if size!=null else Vector2(5,5)

static func overlap(p:Vector2,half:Vector2,center:Vector2,extent:Vector2,angle:float)->bool:
	var u:=Vector2(cos(angle),-sin(angle));var v:=Vector2(sin(angle),cos(angle));var d:=p-center
	for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN,u,v]:
		if absf(d.dot(axis))>=half.x*absf(axis.x)+half.y*absf(axis.y)+extent.x*absf(axis.dot(u))+extent.y*absf(axis.dot(v)):return false
	return true

static func boundary_distance(p:Vector2,boundary:Array)->float:
	var distance:=INF
	for i in boundary.size():
		distance=minf(distance,p.distance_to(Geometry2D.get_closest_point_to_segment(p,Terrain.point(boundary[i]),Terrain.point(boundary[(i+1)%boundary.size()]))))
	return distance

# One survey checks hundreds of lots against the same immutable plan slots.
const PLACEMENT_BUCKET:=24.

static func prepare_placement_axes(layout:Dictionary)->void:
	Aside.breathe()
	if layout.has("placementWallAxes"):return
	var prepared:Array=[]
	for slot:Dictionary in layout.slots:
		prepared.append(Walls.overlap_axes(slot,.3) if slot.get("type","") in Profile.WALLS else [])
	layout.placementWallAxes=prepared
	if prepared.size()<24:return
	var buckets:Dictionary={}
	var other:Array[int]=[]
	for i in prepared.size():
		var rec:Array=prepared[i]
		if rec.is_empty():
			other.append(i)
			continue
		var at:Vector2=rec[0]
		var radius:=Vector2(rec[2][0],rec[2][1])+Vector2.ONE*.25
		var lo:=Vector2i(((at-radius)/PLACEMENT_BUCKET).floor())
		var hi:=Vector2i(((at+radius)/PLACEMENT_BUCKET).floor())
		if hi.x-lo.x>32 or hi.y-lo.y>32:
			other.append(i)
			continue
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key:=Vector2i(x,z)
				if not buckets.has(key):buckets[key]=[]
				buckets[key].append(i)
	layout.placementWallBuckets=buckets
	layout.placementOtherSlots=other

# All candidates retain original traversal order, including mixed walls,
# gates and towers. Wall-backed irregular titles use their original full scan.
static func placement_slots(layout:Dictionary,p:Vector2,half:Vector2,backed:bool)->Variant:
	Aside.breathe()
	if backed or not layout.has("placementWallBuckets") or not p.is_finite() or not half.is_finite() or half.x<0. or half.y<0.:return layout.slots.size()
	var lo:=Vector2i(((p-half)/PLACEMENT_BUCKET).floor())
	var hi:=Vector2i(((p+half)/PLACEMENT_BUCKET).floor())
	if hi.x-lo.x>8 or hi.y-lo.y>8:return layout.slots.size()
	var indexed:Dictionary=layout.placementWallBuckets
	var found:Dictionary={}
	for i:int in layout.placementOtherSlots:found[i]=true
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,z)
			if not indexed.has(key):continue
			for i:int in indexed[key]:found[i]=true
	var visit:=found.keys()
	visit.sort()
	return visit

static func placement_error(layout:Dictionary,b:Dictionary)->String:
	Aside.breathe()
	if b.get("type","") in Profile.TYPES or b.get("type","")=="bridge":return ""
	var p:=Vector2(b.x,b.z);var half:=half_size(b)
	var title:=PackedVector2Array()
	if b.has("width") and b.has("depth") and b.has("angle"):title=preload("res://scripts/land_market.gd").polygon(b)
	var frontage=preload("res://scripts/fortress_frontage.gd")
	# All eras protect the same planned and standing curtains, not just age zero.
	var prepared:Array=layout.get("placementWallAxes",[])
	for slot_index in placement_slots(layout,p,half,b.get("wallBacked",false)):
		var slot:Dictionary=layout.slots[slot_index]
		var type:=str(slot.get("type",""));var center:=Vector2(slot.x,slot.z)
		if type in Profile.WALLS:
			if b.get("wallBacked",false) and not title.is_empty():
				if p.distance_to(center)>Profile.span(slot)*.5+maxf(b.width,b.depth)+3.:continue
				var wall:PackedVector2Array=frontage.rectangle(slot,Profile.span(slot)*.5,-Profile.depth(slot),Profile.depth(slot))
				if not Geometry2D.intersect_polygons(title,wall).is_empty():return "wall-corridor"
			elif Walls.overlaps_prepared_box(prepared[slot_index],p,half) if not prepared.is_empty() else Walls.overlaps_box(slot,p,half,.3):return "wall-corridor"
		elif type in Profile.GATES:
			if overlap(p,half,center,Vector2(3.0,18.0 if int(layout.age)>=4 else 14.0),Profile.angle(slot)):return "gate-approach"
		elif type in Profile.TOWERS:
			if overlap(p,half,center,Vector2.ONE*(Profile.tower_radius(slot)+1.5),Profile.angle(slot)):return "tower-access"
			if not title.is_empty() and frontage.blocks_passage(title,[slot]):return "tower-access"
	if b.type in ["field","pasture"]:
		var outer_half:=half+Vector2.ONE*2.
		for boundary:Array in layout.outlines:
			for delta:Vector2 in [Vector2.ZERO,Vector2(-outer_half.x,-outer_half.y),Vector2(-outer_half.x,outer_half.y),Vector2(outer_half.x,-outer_half.y),Vector2(outer_half.x,outer_half.y)]:
				if Terrain.inside(p+delta,boundary):return "agricultural-land-outside"
			var corners:=[p+Vector2(-outer_half.x,-outer_half.y),p+Vector2(outer_half.x,-outer_half.y),p+Vector2(outer_half.x,outer_half.y),p+Vector2(-outer_half.x,outer_half.y)]
			for i in boundary.size():
				for j in 4:
					if Geometry2D.segment_intersects_segment(Terrain.point(boundary[i]),Terrain.point(boundary[(i+1)%boundary.size()]),corners[j],corners[(j+1)%4])!=null:return "agricultural-land-outside"
			# A large field can surround a narrow enclosure without a corner inside it.
			for vertex:Dictionary in boundary:
				var d:=Terrain.point(vertex)-p
				if absf(d.x)<outer_half.x and absf(d.y)<outer_half.y:return "agricultural-land-outside"
	# Leave a clear firing slope in front of artillery-era fortifications.
	if int(layout.age)>=4 and b.type!="field" and not inside_any(layout,p):
		for boundary:Array in layout.outlines:
			if boundary_distance(p,boundary)<12.+maxf(half.x,half.y):return "artillery-clearance"
	return ""

static func priority(layout:Dictionary,type:String,p:Vector2)->float:
	Aside.breathe()
	if layout.outlines.is_empty():return 0.
	var inside:=inside_any(layout,p)
	var bronze_or_iron:=int(layout.age) in [1,2]
	if type=="house":return -42. if inside else 18.
	# Charcoal clamps, furnaces, kilns and timber and stone yards need room,
	# carts and distance from roofs. In walled Bronze and Iron Age towns they
	# stand just outside the curtain, leaving the enclosure to homes, shops
	# and civic buildings. Pompeii's potteries and the Bibracte metalworking
	# quarter lay by gates and roads; fire was a danger to packed houses.
	if int(layout.age)>=1 and type in OUTER_WORKS:
		var edge:=boundary_distance(p,layout.outlines[0])
		return 40.+maxf(0.,22.-edge) if inside else -70.+absf(edge-20.)*.3
	if bronze_or_iron and type=="tannery":
		var edge:=boundary_distance(p,layout.outlines[0])
		return 30.+edge if inside else absf(edge-8.)*.55
	if (type in ["inn","taberna","merchant_house","stable"] or (bronze_or_iron and type=="trading_post")) and not layout.gates.is_empty():
		var gate_distance:=INF
		for gate:Dictionary in layout.gates:gate_distance=minf(gate_distance,p.distance_to(Vector2(gate.x,gate.z)))
		var setback:=float(preload("res://scripts/historical_town_patterns.gd").profile(int(layout.age)).gateSetback) if int(layout.age)>0 else 20.
		return absf(gate_distance-setback)*.65+(-9. if inside else 0.)
	if type in CORE:return -28. if inside else 150. if first_core_service(layout,type) else 25.
	if type in CRAFT:return -24. if inside else 12.
	if type in AGRICULTURE:return 160. if inside else 0.
	if type in FIRE_WORKS:
		var edge:=boundary_distance(p,layout.outlines[0])
		return maxf(0.,edge-18.)*.8 if inside else absf(edge-24.)*.25
	return 0.
