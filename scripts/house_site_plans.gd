extends RefCounted

const Geometry = preload("res://scripts/house_plan_geometry.gd")
const Terrain = preload("res://scripts/detail_terrain.gd")
const Fits = preload("res://data/building_fits.json")
const Period = preload("res://scripts/house_period_styles.gd")
const MODES := ["Automaatne", "Tüüp 1", "Tüüp 2", "Tüüp 3", "Ehita ise"]
const MANUAL := 4
const YARD_AREA := 24.0
const RECIPES := [{"wood":12}, {"wood":4,"stone":8}, {"wood":4,"clay":8}, {"plank":12}]
const WALLS := ["wood","stone","clay","plank"]
const OUTLINES := [
	[Vector2(-2.6,-1.2),Vector2(2.6,-1.2),Vector2(2.6,1.2),Vector2(-2.6,1.2)],
	[Vector2(-1.3,-1.7),Vector2(1.3,-1.7),Vector2(2,0),Vector2(1.3,1.7),Vector2(-1.3,1.7),Vector2(-2,0)],
	[Vector2(-2,-1.7),Vector2(2,-1.7),Vector2(2,-0.2),Vector2(0,-0.2),Vector2(0,1.7),Vector2(-2,1.7)]
]
const LOTS := [
	[Vector2(-4,-2),Vector2(4,-2),Vector2(4,2),Vector2(-4,2)],
	[Vector2(-2,-3),Vector2(2,-3),Vector2(3.2,-1),Vector2(3.2,1.5),Vector2(1.6,3),Vector2(-2.7,3),Vector2(-3.2,0)],
	[Vector2(-3,-3),Vector2(3,-3),Vector2(3,1),Vector2(1.4,3),Vector2(-3,3)]
]

class CardPreview extends Control:
	var shape := -1
	var yard := PackedVector2Array()
	var floor_outline := PackedVector2Array()
	var plan_id := ""
	var roman_floors: Array=[]
	var material_index := 0

	func _draw() -> void:
		if shape<0 or yard.is_empty():return
		draw_rect(Rect2(Vector2.ZERO,size),Color("d8c59d"))
		var bounds := Rect2(yard[0],Vector2.ZERO)
		for vertex in yard:bounds=bounds.expand(vertex)
		var factor := minf(size.x*0.89/bounds.size.x,size.y*0.68/bounds.size.y)
		var center := size*Vector2(0.5,0.59)-bounds.get_center()*factor
		var garden := PackedVector2Array()
		for p in yard:garden.append(center+p*factor)
		draw_colored_polygon(garden,Color("98a678"))
		garden.append(garden[0]);draw_polyline(garden,Color("67734e"),1.5,true)
		var polygons: Array=roman_floors if plan_id=="house@2" else [floor_outline]
		for polygon in polygons:
			var house:=PackedVector2Array()
			for p in polygon:house.append(center+p*factor)
			draw_colored_polygon(house,Color("a86548") if plan_id=="house@2" else [Color("926d47"),Color("9d998e"),Color("b87953"),Color("a57f51")][material_index])
			house.append(house[0]);draw_polyline(house,Color("493b31"),1.5,true)

static func recipe(stock: Dictionary) -> int:
	var best := 0
	var min_shortage := INF
	var min_share := INF
	for i in RECIPES.size():
		var shortage := 0.0
		var share := 0.0
		for key in RECIPES[i]:
			var needed := float(RECIPES[i][key])
			var available := float(stock.get(key,0))
			shortage += maxf(0,needed-available)
			share = maxf(share,needed/maxf(0.01,available))
		if shortage < min_shortage or (shortage == min_shortage and share < min_share):
			best = i
			min_shortage = shortage
			min_share = share
	return best

static func area(points: Array) -> float:
	var twice := 0.0
	for i in points.size():
		twice += points[i].cross(points[(i+1)%points.size()])
	return absf(twice)*0.5

const RomanPlans = preload("res://data/roman_house_sites.json")
const Recipe = preload("res://scripts/period_plan_recipe.gd")
const Collision = preload("res://scripts/house_plan_collision.gd")
const ROMAN_NAMES := ["Automaatne","Odav","Keskmine","Kallis","Ehita ise"]
const ROMAN_COSTS := [{"wood":7,"clay":5},{"wood":8,"stone":12,"clay":10},{"wood":16,"stone":28,"clay":20,"cutstone":8}]

static func roman_cost(shape: int,stock: Dictionary) -> Dictionary:
	var cost: Dictionary=ROMAN_COSTS[shape].duplicate()
	# Boards can replace lumber for framing, including partial stocks of either.
	var boards:=mini(int(cost.wood),mini(floori(stock.get("plank",0)),maxi(0,int(cost.wood)-floori(stock.get("wood",0)))))
	if boards>0:
		cost.plank=boards;cost.wood-=boards
		if cost.wood==0:cost.erase("wood")
	return cost

static func preferred_roman(mode: int,stock: Dictionary) -> int:
	if mode!=0:return mode-1
	var middle:=roman_cost(1,stock)
	for key in middle:
		if float(stock.get(key,0))<float(middle[key]):return 0
	return 1

static var roman_layouts := {}
static func roman_layout(shape: int) -> Dictionary:
	if roman_layouts.has(shape):return roman_layouts[shape]
	var spec: Dictionary=RomanPlans.data[shape]
	var plan:=Period.get_plan("house@2").duplicate(true)
	Recipe.set_rooms(plan,spec,"plank" if shape==0 else "arched","lattice")
	Recipe.set_yard_and_items(plan,spec)
	plan.wallStyle=spec.wall;plan.wallScale=spec.height;plan.roofForm=spec.roof;plan.roofHeight=spec.rise
	if spec.has("ring"):plan.courtRoof=spec.ring.duplicate()
	plan.base=spec.base;plan.porch="none";plan.romanCourtyardVariant=2;plan.siteShape=shape
	if spec.has("upper"):
		var floor: Dictionary={}
		Recipe.set_rooms(floor,spec.upper,"plank","lattice")
		Recipe.set_yard_and_items(floor,spec.upper)
		var stairs: Array=spec.upper.stairs
		floor.stairs={"start":Recipe.point(stairs[0][0],stairs[0][1]),"end":Recipe.point(stairs[1][0],stairs[1][1])}
		floor.wallStyle=spec.upper.wall;floor.wallScale=spec.upper.height
		plan.upper=floor
	var origin:=Collision.origin(plan)
	var scale:=float(Fits.data["house@2"].scale[0])/Geometry.PX_PER_M
	var floors: Array=[]
	var corners:=PackedVector2Array()
	for room in plan.rooms:
		var poly:=Geometry.room_polygon(room)
		for i in poly.size():poly[i]=(poly[i]-origin)*scale
		floors.append(poly);corners.append_array(poly)
	var yard:=PackedVector2Array()
	for point in plan.yard:yard.append((Geometry.point(point)-origin)*scale)
	var layout:={"plan":plan,"outline":corners,"floors":floors,"yard":yard}
	roman_layouts[shape]=layout
	return layout

# Update only exact copies of the former automatic house. A player's edited
# shopfront or furniture is part of their saved design.
static var former_shopfront := {}
static func update_old_shopfronts(city: Dictionary) -> void:
	var contexts := [city]
	contexts.append_array(city.get("districts",{}).values())
	if former_shopfront.is_empty():
		former_shopfront=JSON.parse_string(JSON.stringify(Period.get_plan("merchant_house")))
		former_shopfront.id="house@2"
	for context in contexts:
		for building in context.economy.buildings:
			var design: Dictionary = building.get("houseDesignV354",{})
			if building.type=="house" and design.get("id","")=="house@2" and design.get("siteShape",-1)==0 and design==former_shopfront:
				building.houseDesignV354=roman_layout(0).plan.duplicate(true)

static func footprint(shape: int,id: String) -> PackedVector2Array:
	return roman_layout(shape).outline if id=="house@2" else PackedVector2Array(OUTLINES[shape])

static func boundary(shape: int,id: String="") -> PackedVector2Array:
	if id=="house@2":return roman_layout(shape).yard
	var polygon := PackedVector2Array(LOTS[shape])
	var factor := sqrt((YARD_AREA+area(OUTLINES[shape]))/area(LOTS[shape]))
	for i in polygon.size():polygon[i] *= factor
	return polygon

static func plan_point(point: Vector2, scale: float) -> Dictionary:
	return {"x":480.0+point.x*Geometry.PX_PER_M/scale,"y":312.0+point.y*Geometry.PX_PER_M/scale}

static func design(id: String, shape: int, material: int) -> Dictionary:
	if id=="house@2":
		return roman_layout(shape).plan.duplicate(true)
	var scale := float(Fits.data[id].scale[0])
	var rooms := []
	if shape == 2:
		for corners in [[Vector2(-2,-1.7),Vector2(2,-0.2)],[Vector2(-2,-0.2),Vector2(0,1.7)]]:
			rooms.append({"type":"rect","a":plan_point(corners[0],scale),"b":plan_point(corners[1],scale)})
	elif shape == 0:
		rooms.append({"type":"rect","a":plan_point(OUTLINES[0][0],scale),"b":plan_point(OUTLINES[0][2],scale)})
	else:
		var points := []
		for p in OUTLINES[shape]:points.append(plan_point(p,scale))
		rooms.append({"type":"free","points":points})
	var yard := []
	for p in boundary(shape):yard.append(plan_point(p,scale))
	var door: Vector2 = [Vector2(0,1.2),Vector2(0,1.7),Vector2(-1,1.7)][shape]
	var stone_l := id=="house" and shape==2
	var opening := {"type":"door","group":"outer","style":"hide" if stone_l else "plank","point":plan_point(door,scale)}
	var age := Period.age_of(id)
	var roof: String = Period.get_plan(id).get("roofMat","reed")
	var items:=[{"type":"bed","point":plan_point(Vector2(-1.1,-0.5),scale)},{"type":"basket","point":plan_point(door+Vector2(0.7,0.5),scale)}]
	if stone_l:
		items.append({"type":"bench","point":plan_point(door+Vector2(-0.88,0.62),scale)})
		items.append({"type":"jar","point":plan_point(door+Vector2(1.03,0.37),scale)})
	return {"id":id,"periodStyle":age,"rooms":rooms,"yard":yard,"wallStyle":WALLS[material],
		"roofMat":roof,"roofForm":"hip" if stone_l else ["gable","hip","gable"][shape],"build":"wall","wallScale":[98,108,100][shape],
		"roofHeight":[85,105,78][shape],"inner":[],"fences":[],"wallRuns":[],"wallFinishes":[],
		"openings":[opening,{"type":"window","group":"outer","style":"hole","point":plan_point(Vector2(0,OUTLINES[shape][0].y),scale)}],
		"items":items,
		"siteShape":shape,"siteMaterial":material}

static func parcel(id: String, shape: int, position: Vector2, yaw: float, legacy := false) -> PackedVector2Array:
	var offset: Array = Fits.data[id].offset
	var outline := boundary(shape,"" if legacy else id).duplicate()
	for i in outline.size():outline[i] = position+(outline[i]+Vector2(offset[0],offset[2])).rotated(-yaw)
	return outline

static func fits(polygon: PackedVector2Array, nav: LocalNavigation, neighbors: Array) -> bool:
	for other in neighbors:
		if not Geometry2D.intersect_polygons(polygon,other).is_empty():return false
	var bounds := Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:
		if not nav.is_site_open(p.x,p.y):return false
		bounds = bounds.expand(p)
	for z in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
		for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
			if Geometry2D.is_point_in_polygon(Vector2(x,z),polygon) and not nav.is_site_open(x,z):return false
	return true

static func level_house(shape: int, id: String, position: Vector2, yaw: float, heights: Array,visual:=PackedVector4Array()) -> bool:
	var low := INF
	var high := -INF
	var offset: Array = Fits.data[id].offset
	for corner in footprint(shape,id):
		var at: Vector2 = position+(corner+Vector2(offset[0],offset[2])).rotated(-yaw)
		var h := Terrain.visual_sample(visual,at.x,at.y).z if not visual.is_empty() else Terrain.detail_height(heights,at.x,at.y)
		low=minf(low,h);high=maxf(high,h)
	return high-low<=1.8

static func choose(id: String, mode: int, position: Vector2, angle: Variant, seed_value: int, nav: LocalNavigation, buildings: Array, heights: Array, stock: Dictionary={},visual:=PackedVector4Array()) -> Dictionary:
	var start := posmod(hash([seed_value,position]),3) if mode==0 else mode-1
	var order: Array=[start,(start+1)%3,(start+2)%3] if mode==0 else [start]
	if id=="house@2" and mode==0:
		start=preferred_roman(mode,stock)
		order=[1,0] if start==1 else [0]
	var neighbors := []
	for b in buildings:
		var old: Dictionary = b.get("houseDesignV354",{})
		if not old.has("siteShape") or float(b.get("hp",0))<=0:continue
		var center := Vector2(b.x,b.z)
		if center.distance_squared_to(position)>900:continue
		var yaw:=float(b.get("buildingRotationV228",0))
		if old.get("yard") is Array and (old.id=="merchant_house" or (old.id=="house@2" and old.get("romanCourtyardVariant",0)!=2)):
			var poly:=PackedVector2Array()
			var origin:=Collision.origin(old)
			var fit: Dictionary=Fits.data[old.id]
			for point in old.yard:
				var p:Vector2=(Geometry.point(point)-origin)*float(fit.scale[0])/Geometry.PX_PER_M
				poly.append(center+(p+Vector2(fit.offset[0],fit.offset[2])).rotated(-yaw))
			neighbors.append(poly)
		else:neighbors.append(parcel(old.id,int(old.siteShape),center,yaw))
	var first_yaw := float(angle) if angle!=null else 0.0
	for shape: int in order:
		for turn in (2 if angle==null else 1):
			var yaw := first_yaw+turn*PI/2
			if level_house(shape,id,position,yaw,heights,visual) and (nav==null or fits(parcel(id,shape,position,yaw),nav,neighbors)):return {"shape":shape,"yaw":yaw}
	return {"shape":start,"yaw":first_yaw,"error":"Hoov ei mahu siia. Vali vabam koht või proovi teist majatüüpi."}
