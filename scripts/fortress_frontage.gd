extends RefCounted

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
static func passage(b:Dictionary)->PackedVector2Array:
	if b.type in Profile.TOWERS:
		var depth:=doorway_depth(b)
		return rectangle(b,1.65,0.,depth+5.)
	if b.type in Profile.GATES:return rectangle(b,2.1,-8.,8.)
	return PackedVector2Array()

static func blocks_passage(poly:PackedVector2Array,buildings:Array)->bool:
	if poly.size()<3:return false
	var box:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	for b:Dictionary in buildings:
		if b.get("type") not in Profile.TOWERS+Profile.GATES or b.get("virtual",false) or b.get("hp",1)<=0:continue
		if not box.grow(12.).has_point(Vector2(b.x,b.z)):continue
		if not Geometry2D.intersect_polygons(poly,passage(b)).is_empty():return true
	return false

static func walkable(b:Dictionary)->bool:
	return b.get("type") in Profile.WALLS+Profile.GATES and not Profile.small_timber(b) and not (b.type=="woodgate" and int(b.get("woodFortTierV1757",1))==Profile.TIMBER_SMALL)

# Nearest endpoint of an exposed wall walk to its adjoining tower.
static func landing(tower:Dictionary,wall:Dictionary,interval:Vector2)->Vector2:
	var station:=clampf(Profile.local_point(Vector2(tower.x,tower.z),wall).x,interval.x,interval.y)
	return Profile.world_point(Vector2(station,0.),wall)

static func linked(tower:Dictionary,wall:Dictionary)->bool:
	return tower.get("team",-1)==wall.get("team",-2) and walkable(wall) and Walls.tower_joins(tower,wall)
