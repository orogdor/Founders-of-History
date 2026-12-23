extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")

static func standing(b:Dictionary)->bool:
	return b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false) and not b.get("virtual",false)

static func rectangle(b:Dictionary,half_width:float,start:float,end:float)->PackedVector2Array:
	var points:=PackedVector2Array()
	for p:Vector2 in [Vector2(-half_width,start),Vector2(half_width,start),Vector2(half_width,end),Vector2(-half_width,end)]:
		points.append(Profile.world_point(p,b))
	return points

static func doorway_depth(b:Dictionary)->float:
	if b.type=="watchtower":return float(Profile.timber_tower_layout(Profile.small_tower(b)).base.y)
	return Profile.tower_radius(b)

# Keep the approach as public land right up to the threshold. Incomplete
# municipal works already reserve their future door or gate.
static func has_passage(b:Dictionary)->bool:
	return b.get("type") in Profile.TOWERS+Profile.GATES or (b.get("type") in Profile.WALLS and b.get("wallStair",false))

# Local +Z faces the defenders. Keep the public landing and the narrow
# flight clear, without reserving the inside edge of the whole curtain.
static func stair(b:Dictionary)->Dictionary:
	var half:=minf(3.2,Profile.span(b)*.5)-.55
	var offset:=Profile.depth(b)+1.4
	return {"foot":Profile.world_point(Vector2(-half,offset),b),
		"turn":Profile.world_point(Vector2(half,offset),b),
		"top":Profile.world_point(Vector2(half,0.),b)}

static func stair_entry(b:Dictionary)->Dictionary:
	return Walls.as_point(stair(b).foot)

static func passage(b:Dictionary,outside_only:=false)->PackedVector2Array:
	Aside.breathe()
	if b.type in Profile.WALLS and b.get("wallStair",false):
		return rectangle(b,minf(3.2,Profile.span(b)*.5)+.2,Profile.depth(b),Profile.depth(b)+2.65)
	if b.type in Profile.TOWERS:
		var depth:=doorway_depth(b)
		var approach:=rectangle(b,1.65,depth+.08 if outside_only else 0.,depth+5.)
		if b.has("seaFooting") and b.has("landEntry"):
			var end:=Vector2(b.landEntry.x,b.landEntry.z)
			for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:approach.append(end+corner*1.35)
			approach=Geometry2D.convex_hull(approach)
			approach.resize(approach.size()-1)
		return approach
	if b.type in Profile.GATES:return rectangle(b,2.1,-8.,8.)
	return PackedVector2Array()

# An attached curtain is clipped inside the tower but must never
# re-emerge through the door or across a seaward tower's landing.
static func cuts_entry(wall:Dictionary,tower:Dictionary)->bool:
	if wall.type not in Profile.WALLS or tower.type not in Profile.TOWERS:return false
	if Vector2(wall.x,wall.z).distance_squared_to(Vector2(tower.x,tower.z))>pow(Profile.span(wall)*.5+16.,2):return false
	var width:=Profile.depth(wall)
	var footprint:=rectangle(wall,Profile.span(wall)*.5,-width,width)
	return not Geometry2D.intersect_polygons(footprint,passage(tower,true)).is_empty()

static func blocks_passage(poly:PackedVector2Array,buildings:Array)->bool:
	if poly.size()<3:return false
	var box:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	for b:Dictionary in buildings:
		if not has_passage(b) or b.get("virtual",false) or b.get("hp",1)<=0:continue
		if not box.grow(15.).has_point(Vector2(b.x,b.z)):continue
		if not Geometry2D.intersect_polygons(poly,passage(b)).is_empty():return true
	return false

static func walkable(b:Dictionary)->bool:
	return b.get("type") in Profile.WALLS+Profile.GATES and not Profile.small_timber(b) and not (b.type=="woodgate" and int(b.get("woodFortTierV1757",1))==Profile.TIMBER_SMALL)

# Nearest endpoint of an exposed wall walk to its adjoining tower.
static func landing(tower:Dictionary,wall:Dictionary,interval:Vector2)->Vector2:
	var station:=clampf(Profile.local_point(Vector2(tower.x,tower.z),wall).x,interval.x,interval.y)
	return Profile.world_point(Vector2(station,0.),wall)

static func linked(tower:Dictionary,wall:Dictionary)->bool:
	return tower.get("team",-1)==wall.get("team",-2) and walkable(wall) and Walls.tower_intersects_wall(tower,wall,Vector2.ONE*(Profile.tower_radius(tower)+.55))
