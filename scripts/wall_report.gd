extends RefCounted
## The state of the walls of one town tile, for the player: is the ring closed, where does
## it stand open, what is damaged and what would the repair take.
const Aside=preload("res://scripts/aside.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Perimeter=preload("res://scripts/ai_perimeter.gd")
const Operations=preload("res://scripts/building_operations.gd")
## Two loose ends closer than this are the two sides of one opening.
const PAIR:=42.

static func standing(b:Dictionary)->bool:
	return b.type in Profile.TYPES and b.get("ready",false) and not b.get("virtual",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.

## Ends of standing walls and gates that meet nothing: no wall, gate, tower or natural
## barrier. `feature` names the ground at a point, as for the defence planner.
static func loose_ends(buildings:Array,feature:=Callable())->Array:
	Aside.breathe()
	var forts:=buildings.filter(standing)
	var found:=[]
	for b:Dictionary in forts:
		if b.type in Profile.TOWERS:
			# A tower at the end of a line of walls: the ring goes no further there.
			var met:=forts.filter(func(o):return o.type not in Profile.TOWERS and touches(b,o))
			if met.size()==1:
				var away:=(Vector2(b.x,b.z)-Vector2(met[0].x,met[0].z)).normalized()
				var edge:=Vector2(b.x,b.z)+away*(Profile.tower_radius(b)+.8)
				if not natural(edge,away,feature):found.append(edge)
			continue
		var half:=Profile.span(b)*.5
		var others:=forts.filter(func(o):return not is_same(o,b) and Vector2(o.x,o.z).distance_to(Vector2(b.x,b.z))<half+Profile.span(o)*.5+6.)
		for side:float in [-1.,1.]:
			var tip:=Profile.world_point(Vector2(side*half,0),b)
			var joined:=false
			for step:float in [-.4,.1,.6,1.1]:
				if Perimeter.at(Profile.world_point(Vector2(side*(half+step),0),b),others,true):joined=true;break
			if not joined and not natural(tip,(tip-Vector2(b.x,b.z)).normalized(),feature):found.append(tip)
	return found

static func natural(tip:Vector2,away:Vector2,feature:Callable)->bool:
	if not feature.is_valid():return false
	for step:float in [1.,2.5,4.]:
		var p:=tip+away*step
		if str(feature.call(p.x,p.y)) in Perimeter.NATURAL_BARRIERS:return true
	return false

static func touches(tower:Dictionary,wall:Dictionary)->bool:
	var half:=Profile.span(wall)*.5
	for side:float in [-1.,1.]:
		var local:=Profile.local_point(Profile.world_point(Vector2(side*half,0),wall),tower)
		if maxf(absf(local.x),absf(local.y))<Profile.tower_radius(tower)+1.2:return true
	return Walls.tower_joins(tower,wall)

## One point for each opening; a lone end stands for itself.
static func openings(ends:Array)->Array:
	var left:=ends.duplicate();var result:=[]
	while not left.is_empty():
		var a:Vector2=left.pop_back()
		var best:=-1;var near:=PAIR
		for i in left.size():
			var gap:float=a.distance_to(left[i])
			if gap<near:near=gap;best=i
		if best<0:result.append({"at":a,"width":0.,"ends":[a]})
		else:
			result.append({"at":(a+left[best])*.5,"width":near,"ends":[a,left[best]]})
			left.remove_at(best)
	return result

static func of(city:Dictionary,feature:=Callable())->Dictionary:
	var buildings:Array=city.economy.buildings
	var unfinished:=0;var ruined:=0;var damaged:=0;var sections:=0
	for b:Dictionary in buildings:
		if b.type not in Profile.TYPES or b.get("virtual",false):continue
		sections+=1
		if float(b.get("hp",0))<=0.:ruined+=1
		elif not b.get("ready",false):unfinished+=1
		elif Operations.damage_share(b)>.005:damaged+=1
	var closed:bool=city.get("civicWallClosedV2",false)
	return {"sections":sections,"unfinished":unfinished,"ruined":ruined,"damaged":damaged,"closed":closed,"openings":[] if closed else openings(loose_ends(buildings,feature))}

## Metres from the road of a band within which a manned tower meets it (world_raids.gd).
static func reach(type:String)->float:
	return 31. if type in ["stonetower","keep","gatehouse"] else 25. if type=="watchtower" else 0.
