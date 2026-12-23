extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Occupied buildings with enclosed rooms and interchangeable interior uses.
const USES=["house","warehouse","study","merchant_house","tailor","school","library","scriptorium","guildhall","inn"]
const SOURCES=USES+["hunter","lumber","barracks","archery","saw","bakery"]
const Period=preload("res://scripts/house_period_styles.gd")
const Geometry=preload("res://scripts/house_plan_geometry.gd")
const Survey=preload("res://scripts/house_plan_survey.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")

static func rooms_of(design:Dictionary)->Array:
	var rooms:Array=[]
	for room:Dictionary in design.get("rooms",[]):
		var poly:=Geometry.room_polygon(room)
		if poly.size()>=3:rooms.append(poly)
	return rooms

static func room_at(point:Vector2,rooms:Array,margin:float)->bool:
	for room:PackedVector2Array in rooms:
		if not Geometry2D.is_point_in_polygon(point,room):continue
		var clear:=true
		for i in room.size():
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point,room[i],room[(i+1)%room.size()]))<margin:clear=false;break
		if clear:return true
	return false

static func floor_area(rooms:Array)->float:
	var area:=0.
	for room:PackedVector2Array in rooms:area+=Survey.polygon_area(room)
	return area

static func furniture_fits(shell:Dictionary,target:Dictionary)->Dictionary:
	Aside.breathe()
	var rooms:=rooms_of(shell);var wanted:=rooms_of(target)
	# A modestly tighter arrangement is possible when every fixture fits with working clearance.
	if rooms.is_empty() or wanted.is_empty() or floor_area(rooms)<floor_area(wanted)*.85:return {}
	var placed:Array=[];var occupied:Array[Vector2]=[]
	var spare:Array[Vector2]=[]
	for room:PackedVector2Array in rooms:
		var bounds:=Rect2(room[0],Vector2.ZERO)
		for point in room:bounds=bounds.expand(point)
		for y in range(ceili(bounds.position.y)+30,floori(bounds.end.y),52):
			for x in range(ceili(bounds.position.x)+30,floori(bounds.end.x),52):
				var p:=Vector2(x,y)
				if room_at(p,rooms,24.):spare.append(p)
	for item:Dictionary in target.get("items",[]):
		if not item.get("point") is Dictionary:continue
		var desired:=Geometry.point(item.point)
		if not room_at(desired,wanted,0.):continue
		var spots:Array[Vector2]=[desired];spots.append_array(spare)
		var found:=false
		for p:Vector2 in spots:
			if not room_at(p,rooms,22.) or occupied.any(func(other:Vector2):return other.distance_squared_to(p)<48.*48.):continue
			var clear:=true
			for opening:Dictionary in shell.get("openings",[]):
				if opening.get("type")=="door" and opening.get("point") is Dictionary and p.distance_to(Geometry.point(opening.point))<42.:clear=false;break
			if not clear:continue
			for wall:Dictionary in shell.get("inner",[]):
				if wall.get("a") is Dictionary and wall.get("b") is Dictionary and p.distance_to(Geometry2D.get_closest_point_to_segment(p,Geometry.point(wall.a),Geometry.point(wall.b)))<24.:clear=false;break
			var passage:Array=shell.get("coveredPassage",[])
			for segment in range(1,passage.size()):
				var a:=Geometry.point(passage[segment-1])
				var b:=Geometry.point(passage[segment])
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<40.:clear=false;break
			if not clear:continue
			var copy:=item.duplicate(true);copy.point={"x":p.x,"y":p.y}
			placed.append(copy);occupied.append(p);found=true;break
		if not found:return {}
	var refitted:=shell.duplicate(true)
	for item:Dictionary in shell.get("items",[]):
		if item.get("type") in ["tree","bush","basket","jar","barrel","bench"] and item.get("point") is Dictionary and not room_at(Geometry.point(item.point),rooms,0.):placed.append(item.duplicate(true))
	refitted.items=placed
	if target.get("upper") is Dictionary and not target.upper.get("rooms",[]).is_empty():
		if not shell.get("upper") is Dictionary:return {}
		var upstairs:=furniture_fits(shell.upper,target.upper)
		if upstairs.is_empty():return {}
		refitted.upper=upstairs
	elif refitted.get("upper") is Dictionary:refitted.upper.items=[]
	return refitted

static func quote(source:Dictionary,target:String,age:int,stock:Dictionary={})->Dictionary:
	Aside.breathe()
	if source.type not in SOURCES or target not in USES or source.type==target or not source.get("ready",false) or source.get("virtual",false) or float(source.get("hp",0))<=0:return {"error":"Choose a finished building and a new use."}
	var shell_type:=str(source.get("shellType",source.type))
	var shell:Dictionary=source.get("houseDesignV354",{})
	if shell.is_empty():
		shell=preload("res://scripts/house_site_plans.gd").base_for_house(source,age,stock) if shell_type=="house" else Period.get_plan(Period.designer_id(shell_type,age))
	var wanted:=Period.get_plan(Period.designer_id(target,age))
	if wanted.is_empty():return {"error":"This building has no plan."}
	var design:=furniture_fits(shell,wanted)
	var fit:=not design.is_empty()
	var cost:Dictionary={}
	for key in Economy.DATA.data.buildings[target].cost:
		var price:=float(Economy.DATA.data.buildings[target].cost[key])
		cost[key]=ceili(price*.4) if fit and key in ["wood","stone","plank","clay","cutstone","brick"] else price
	var def:Dictionary=Economy.DATA.data.buildings[target]
	var site:Dictionary={"type":target,"x":source.x,"z":source.z,"team":source.team,"buildingRotationV228":source.get("buildingRotationV228",0.),"buildTimeV1757":ceilf(float(def.time)*(.5 if fit else 1.))}
	if fit:
		var footprint:Variant=Nav.clearance({"type":shell_type,"navWidth":source.get("navWidth",0),"navDepth":source.get("navDepth",0)})
		site.shellType=shell_type;site.houseDesignV354=design
		site.navWidth=footprint.rx;site.navDepth=footprint.rz
		if shell_type=="house" and int(source.get("houseUpgradeLevelV218",0))>0:site.shellScale=[1.12,1.42,1.10]
		if source.has("shellScale"):site.shellScale=source.shellScale
	if target=="house" and not fit:
		var plan:=preload("res://scripts/house_site_plans.gd").base_for_house({"x":source.x,"z":source.z},age,stock)
		site.houseDesignV354=plan;site.housePlanMode=0
		if age==2:cost=preload("res://scripts/house_site_plans.gd").roman_cost(int(plan.siteShape),stock)
	if source.has("freeRotationV243"):site.freeRotationV243=source.freeRotationV243
	if source.has("tenure"):
		for key in ["tenure","ownerFamily","ownerName","ownerAuto","ownerPerson"]:
			if source.has(key):site[key]=source[key]
	return {"reuse":fit,"cost":cost,"site":site}
