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
	var material_index := 0

	func _draw() -> void:
		if shape<0 or yard.is_empty():return
		draw_rect(Rect2(Vector2.ZERO,size),Color("d8c59d"))
		var factor := minf(size.x*0.105,size.y*0.107)
		var center := size*Vector2(0.5,0.56)
		var garden := PackedVector2Array()
		for p in yard:garden.append(center+p*factor)
		draw_colored_polygon(garden,Color("98a678"))
		garden.append(garden[0]);draw_polyline(garden,Color("67734e"),1.5,true)
		var house := PackedVector2Array()
		for p in OUTLINES[shape]:house.append(center+p*factor)
		draw_colored_polygon(house,[Color("926d47"),Color("9d998e"),Color("b87953"),Color("a57f51")][material_index])
		house.append(house[0]);draw_polyline(house,Color("493b31"),2.0,true)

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

static func boundary(shape: int) -> PackedVector2Array:
	var polygon := PackedVector2Array(LOTS[shape])
	var factor := sqrt((YARD_AREA+area(OUTLINES[shape]))/area(LOTS[shape]))
	for i in polygon.size():polygon[i] *= factor
	return polygon

static func plan_point(point: Vector2, scale: float) -> Dictionary:
	return {"x":480.0+point.x*Geometry.PX_PER_M/scale,"y":312.0+point.y*Geometry.PX_PER_M/scale}

static func design(id: String, shape: int, material: int) -> Dictionary:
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
	var opening := {"type":"door","group":"outer","style":"plank","point":plan_point(door,scale)}
	var age := Period.age_of(id)
	var roof: String = Period.get_plan(id).get("roofMat","reed")
	return {"id":id,"periodStyle":age,"rooms":rooms,"yard":yard,"wallStyle":WALLS[material],
		"roofMat":roof,"roofForm":["gable","hip","gable"][shape],"build":"wall","wallScale":[98,108,100][shape],
		"roofHeight":[85,105,78][shape],"inner":[],"fences":[],"wallRuns":[],"wallFinishes":[],
		"openings":[opening,{"type":"window","group":"outer","style":"hole","point":plan_point(Vector2(0,OUTLINES[shape][0].y),scale)}],
		"items":[{"type":"bed","point":plan_point(Vector2(-1.1,-0.5),scale)},{"type":"basket","point":plan_point(door+Vector2(0.7,0.5),scale)}],
		"siteShape":shape,"siteMaterial":material}

static func parcel(id: String, shape: int, position: Vector2, yaw: float) -> PackedVector2Array:
	var offset: Array = Fits.data[id].offset
	var outline := boundary(shape)
	for i in outline.size():outline[i] = position+(outline[i]+Vector2(offset[0],offset[2])).rotated(-yaw)
	return outline

static func fits(polygon: PackedVector2Array, nav: LocalNavigation, neighbors: Array) -> bool:
	for other in neighbors:
		if not Geometry2D.intersect_polygons(polygon,other).is_empty():return false
	var bounds := Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:
		if not nav.is_open(p.x,p.y):return false
		bounds = bounds.expand(p)
	for z in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
		for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
			if Geometry2D.is_point_in_polygon(Vector2(x,z),polygon) and not nav.is_open(x,z):return false
	return true

static func level_house(shape: int, id: String, position: Vector2, yaw: float, heights: Array) -> bool:
	var low := INF
	var high := -INF
	var offset: Array = Fits.data[id].offset
	for corner in OUTLINES[shape]:
		var at: Vector2 = position+(corner+Vector2(offset[0],offset[2])).rotated(-yaw)
		var h := Terrain.detail_height(heights,at.x,at.y)
		low=minf(low,h);high=maxf(high,h)
	return high-low<=1.8

static func choose(id: String, mode: int, position: Vector2, angle: Variant, seed_value: int, nav: LocalNavigation, buildings: Array, heights: Array) -> Dictionary:
	var start := posmod(hash([seed_value,position]),3) if mode==0 else mode-1
	var neighbors := []
	for b in buildings:
		var old: Dictionary = b.get("houseDesignV354",{})
		if not old.has("siteShape") or float(b.get("hp",0))<=0:continue
		var center := Vector2(b.x,b.z)
		if center.distance_squared_to(position)<144:
			neighbors.append(parcel(old.id,int(old.siteShape),center,float(b.get("buildingRotationV228",0))))
	var first_yaw := float(angle) if angle!=null else 0.0
	for i in (3 if mode==0 else 1):
		var shape := (start+i)%3
		for turn in (2 if angle==null else 1):
			var yaw := first_yaw+turn*PI/2
			if level_house(shape,id,position,yaw,heights) and (nav==null or fits(parcel(id,shape,position,yaw),nav,neighbors)):return {"shape":shape,"yaw":yaw}
	return {"shape":start,"yaw":first_yaw,"error":"Hoov ei mahu siia. Vali vabam koht või proovi teist majatüüpi."}
