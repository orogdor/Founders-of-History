extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const District=preload("res://scripts/district_context.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Layout=preload("res://scripts/historic_city_layout.gd")
const Perimeter=preload("res://scripts/ai_perimeter.gd")
const FAMILY_DUE:=.04
const HAPPINESS:=4.

static func footprint(b:Dictionary)->PackedVector2Array:
	var half:=Vector2(Profile.span(b)*.5+.15,Profile.depth(b)+.15)
	if b.type in Profile.GATES:half=Vector2(Profile.span(b)*.5+.25,1.4)
	if b.type in Profile.TOWERS:half=Vector2.ONE*Profile.tower_radius(b)
	var shape:=PackedVector2Array([-half,Vector2(half.x,-half.y),half,Vector2(-half.x,half.y)])
	for i in shape.size():shape[i]=Profile.world_point(shape[i],b)
	return shape

# A bounded hole in the union of standing fortifications is protected, including
# rings drawn by the player and multiple independent or nested enclosures.
static func protected_zones(city:Dictionary,cache:Dictionary,feature:=Callable(),terrain_revision:=Vector2i.ZERO)->Array:
	Aside.breathe()
	var walls:Array=[]
	var signature:Array=[terrain_revision,feature.is_valid()]
	for ctx:Dictionary in District.contexts(city):
		var offset:=Vector2((int(ctx.get("c",0))-int(city.get("c",0)))*225.,(int(ctx.get("r",0))-int(city.get("r",0)))*195.)
		for b:Dictionary in ctx.economy.buildings:
			if b.type not in Profile.TYPES or not b.get("ready",false) or float(b.get("hp",0))<=0 or b.get("disabled",false) or b.get("virtual",false):continue
			var physical:=b if offset==Vector2.ZERO else b.merged({"x":float(b.x)+offset.x,"z":float(b.z)+offset.y},true)
			signature.append([b.type,Vector2(physical.x,physical.z),Profile.angle(b),Profile.span(b),Profile.depth(b),Profile.tower_radius(b)])
			walls.append(physical)
	var surveyed:Array=[]
	for key in ["stoneDefensePlanV166","outerRingV184"]:
		var plan:Variant=city.get(key)
		if not plan is Dictionary or not plan.get("slots",[]).any(func(slot):return slot.type in Profile.WALLS or slot.type in Profile.GATES):continue
		var outline:=Layout.outline(plan)
		if outline.size()<3:continue
		var barriers:Array=plan.get("naturalBarriersV176",[])
		var shore:Variant=plan.get("naturalBoundaryV194")
		if barriers.is_empty() and shore is Dictionary:barriers=[{"points":shore.get("trace",[])}]
		if not barriers.is_empty() and not feature.is_valid():continue
		var perimeter:Dictionary={"outlineV176":outline,"slots":plan.slots,"naturalBarriersV176":barriers,"sharedArc":plan.get("sharedArc",[])}
		surveyed.append(perimeter)
		signature.append(perimeter)
	var stamp:=hash(signature)
	if cache.get("stamp")==stamp:return cache.zones
	var zones:Array=[]
	var solids:Array=[]
	for wall:Dictionary in walls:
		var shape:=footprint(wall)
		var bounds:=Parcels.box_of(shape)
		for index in range(solids.size()-1,-1,-1):
			var other:Dictionary=solids[index]
			if not bounds.intersects(other.bounds,true):continue
			var parts:=Geometry2D.merge_polygons(shape,other.polygon)
			var outer:=PackedVector2Array()
			var holes:Array=[]
			for part:PackedVector2Array in parts:
				if Geometry2D.is_polygon_clockwise(part):holes.append(part)
				elif outer.is_empty():outer=part
				else:
					outer.clear()
					break
			if outer.is_empty():continue
			solids.remove_at(index)
			shape=outer
			bounds=bounds.merge(other.bounds)
			zones.append_array(holes)
		solids.append({"polygon":shape,"bounds":bounds})
	# Surveyed gates and angled panels can stop a walking resident even when
	# their visual polygons leave a hairline seam. Use the same physical
	# breach test as the guards, only after the actual curtain is standing.
	for perimeter:Dictionary in surveyed:
		if walls.is_empty() or not perimeter.slots.all(func(slot):return slot.type in Profile.TOWERS or Perimeter.covered(slot,walls,true)):continue
		if not shared_curtain_stands(perimeter.sharedArc,walls):continue
		if perimeter.naturalBarriersV176.is_empty():
			if Perimeter.breach(perimeter,walls,Callable()):continue
		elif not Perimeter.status(perimeter,walls,feature).closed:continue
		var outline:=PackedVector2Array()
		for p:Dictionary in perimeter.outlineV176:outline.append(Vector2(p.x,p.z))
		zones.append(outline)
	cache.stamp=stamp
	cache.zones=zones
	return zones

static func shared_curtain_stands(arc:Array,walls:Array)->bool:
	for i in range(1,arc.size()):
		var start:=Vector2(arc[i-1].x,arc[i-1].z)
		var end:=Vector2(arc[i].x,arc[i].z)
		var steps:=maxi(1,ceili(start.distance_to(end)))
		for j in range(steps+1):
			if not Perimeter.at(start.lerp(end,float(j)/steps),walls,true):return false
	return true

static func contains(zones:Array,point:Vector2)->bool:
	for polygon:PackedVector2Array in zones:
		if Geometry2D.is_point_in_polygon(point,polygon):return true
	return false

static func assess(city:Dictionary,people:Array,homes:Dictionary,adult_families:Dictionary,stock:Dictionary,collect:bool)->void:
	Aside.breathe()
	var families:Dictionary={}
	var beds:=homes.duplicate()
	var residents:=0
	for person:Dictionary in people:
		var home:Array=person.get("home",[])
		if home.size()<2:continue
		var address:=Vector2i(home[0],home[1])
		var available:=int(beds.get(address,0))
		if available==0:continue
		if available>0:beds[address]=available-1
		residents+=1
		var family:=str(int(person.get("familyId",person.id)))
		if adult_families.has(family):families[family]=true
	var revenue:=0.
	if collect:
		for family:String in families:
			var wallet:Dictionary=city.familyAccounts[family]
			var due:=clampf(float(wallet.get("gold",0))-1.1,0.,FAMILY_DUE)
			wallet.gold-=due
			revenue+=due
		stock.gold=float(stock.get("gold",0))+revenue
		city.propertyTax=float(city.get("propertyTax",0))+revenue
	var total:=float(city.get("wallProtection",{}).get("totalTax",0))+revenue
	city.wallProtection={"residents":residents,"families":families.size(),"lastTax":revenue,"totalTax":total,"happiness":HAPPINESS*residents/maxi(1,people.size())}
