extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Front=preload("res://scripts/fortress_frontage.gd")
const Profile=Front.Profile
const Lots=preload("res://scripts/land_market.gd")
const Public=preload("res://scripts/public_spaces.gd")

# Prefer existing flights across rebuilds and saves. Short stockades,
# submerged foundations and stretches covered by towers get no staircase.
static func survey(nav:LocalNavigation,buildings:Array,city:Dictionary)->void:
	Aside.breathe()
	if not is_same(buildings,city.economy.buildings):return
	var source:Variant=null
	var hall:Variant=null
	var existing:Array=[]
	var candidates:Array=[]
	var entries:Array=[]
	for b:Dictionary in buildings:
		if b.get("virtual",false) or b.get("hp",0)<=0 or b.get("disabled",false):continue
		if b.type=="hall":hall=Vector2(b.x,b.z)
		if b.type=="hall" or (source==null and b.type in Profile.GATES):source=nav.nearest(LocalNavigation.door(b),4)
		if b.type in Profile.TOWERS+Profile.GATES:entries.append(b)
		if b.type not in Profile.WALLS:continue
		var retained:bool=b.get("wallStair",false)
		b.erase("wallStair")
		if not Front.walkable(b) or not Profile.uses_model(b) or b.has("seaFooting") or Profile.span(b)<5.:continue
		if retained:existing.append(b)
		else:candidates.append(b)
	var sites:Array[Vector2]=[]
	for wall:Dictionary in existing+candidates:
		var center:=Vector2(wall.x,wall.z)
		# Legacy town plans can have outward-facing runs. Preserve an
		# explicitly flipped player stroke.
		if hall!=null and wall.get("plannedDefense",false):Front.Walls.face_interior(wall,hall,false)
		var close:=false
		for other in sites:
			if other.distance_squared_to(center)<26.*26.:
				close=true
				break
		if close:continue
		var flight:=Front.stair(wall)
		var foot:Vector2=flight.foot
		if not nav.is_open(foot.x,foot.y):continue
		if source!=null and not nav.reachable(source,Front.Walls.as_point(foot)):continue
		var clear:=true
		for n in range(1,7):
			var p:=foot.lerp(flight.turn,n/6.)
			if not nav.is_open(p.x,p.y):
				clear=false
				break
		if not clear:continue
		wall.wallStair=true
		var boundary:=Front.passage(wall)
		if Front.blocks_passage(boundary,entries) or Lots.intersects_offers(city,boundary) or Public.conflicts(city,boundary) or occupied(wall,boundary,buildings):
			wall.erase("wallStair")
			continue
		sites.append(center)

static func occupied(wall:Dictionary,boundary:PackedVector2Array,buildings:Array)->bool:
	Aside.breathe()
	var center:=Vector2(wall.x,wall.z)
	for b:Dictionary in buildings:
		if b.get("hp",0)<=0 or b.get("virtual",false) or is_same(b,wall):continue
		if center.distance_squared_to(Vector2(b.x,b.z))>32.*32.:continue
		if b.type in Profile.WALLS:
			# The neighbour can meet the end of this wall at an angle.
			if Front.Walls.end_join(b,wall):continue
		if not Geometry2D.intersect_polygons(boundary,Lots.footprint(b,Profile.era(wall))).is_empty():return true
	return false
