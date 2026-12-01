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
		for p in floor_outline:house.append(center+p*factor)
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

# Retain a plan per Roman variant so testing a cursor position only reads polygons.
static var roman_layouts := {}
static func roman_layout(shape: int) -> Dictionary:
	if roman_layouts.has(shape):return roman_layouts[shape]
	var plan := Period.get_plan("house@2").duplicate(true)
	var side := float([0,1,-1][shape])
	var rear: Dictionary = plan.rooms[0]
	var join_z := float(rear.b.y)
	var x_mid := (float(rear.a.x)+float(rear.b.x))*0.5
	var wing_depth := float(plan.rooms[1].b.y)-join_z
	var transform_point := func(point: Dictionary):
		var across := clampf((x_mid-float(point.x))/70.0,-1.0,1.0)
		var front := maxf(0.0,(float(point.y)-join_z)/wing_depth)
		point.y = join_z+(float(point.y)-join_z)*0.84 + side*across*front*24.0
		point.x = x_mid+(float(point.x)-x_mid)*0.84
	for collection in [plan.rooms,plan.inner,plan.openings,plan.items]:
		for item in collection:
			for key in ["a","b","point"]:
				if item.has(key):transform_point.call(item[key])
	for opening in plan.openings:
		if opening.type=="door" and opening.group=="outer" and is_equal_approx(opening.point.y,join_z):
			opening.point.x+=side*24.0
	for prop in plan.items:
		if prop.type=="romanBasin":prop.point.x-=side*15.0
	var left: Dictionary=plan.rooms[1]
	var right: Dictionary=plan.rooms[2]
	var corners := [Geometry.point(rear.a),Vector2(rear.b.x,rear.a.y),Geometry.point(right.b),
		Vector2(right.a.x,right.b.y),Geometry.point(right.a),Vector2(left.b.x,left.a.y),
		Geometry.point(left.b),Vector2(left.a.x,left.b.y)]
	var origin := (Geometry.point(rear.a)+Vector2(right.b.x,maxf(left.b.y,right.b.y)))*0.5
	var scale := float(Fits.data["house@2"].scale[0])/Geometry.PX_PER_M
	var outline := PackedVector2Array()
	for corner: Vector2 in corners:outline.append((corner-origin)*scale)
	var bounds := Rect2(outline[0],Vector2.ZERO)
	for corner in outline:bounds=bounds.expand(corner)
	var w:=bounds.size.x*0.5
	var h:=bounds.size.y*0.5
	var cut:=0.24+0.12*side
	var lot: Array=[Vector2(-w,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),
		Vector2(w,h),Vector2(-w+cut,h),Vector2(-w,h-cut)]
	var factor:=sqrt((area(Array(outline))+YARD_AREA)/area(lot))
	var yard:=PackedVector2Array()
	plan.yard=[]
	for p: Vector2 in lot:
		var local_point:=p*factor
		yard.append(local_point)
		var pixel:=origin+local_point/scale
		plan.yard.append({"x":pixel.x,"y":pixel.y})
	plan.romanCourtyardVariant=1
	plan.siteShape=shape
	var layout := {"plan":plan,"outline":outline,"yard":yard}
	roman_layouts[shape]=layout
	return layout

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
		var roman: Dictionary=roman_layout(shape).plan.duplicate(true)
		roman.siteMaterial=material
		var wing: Dictionary=roman.rooms[2]
		roman.wallFinishes=[{"group":"outer","a":{"x":wing.a.x,"y":wing.b.y},"b":wing.b.duplicate(),
			"finish":["wood","romanTravertine","romanBrick","plank"][material]}]
		return roman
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
	for corner in footprint(shape,id):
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
			neighbors.append(parcel(old.id,int(old.siteShape),center,float(b.get("buildingRotationV228",0)),not old.has("romanCourtyardVariant")))
	var first_yaw := float(angle) if angle!=null else 0.0
	for i in (3 if mode==0 else 1):
		var shape := (start+i)%3
		for turn in (2 if angle==null else 1):
			var yaw := first_yaw+turn*PI/2
			if level_house(shape,id,position,yaw,heights) and (nav==null or fits(parcel(id,shape,position,yaw),nav,neighbors)):return {"shape":shape,"yaw":yaw}
	return {"shape":start,"yaw":first_yaw,"error":"Hoov ei mahu siia. Vali vabam koht või proovi teist majatüüpi."}
