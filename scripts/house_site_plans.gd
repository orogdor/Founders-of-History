extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Sections = preload("res://scripts/envelope_profiles.gd")
const Geometry = preload("res://scripts/house_plan_geometry.gd")
const Terrain = preload("res://scripts/detail_terrain.gd")
const Fits = preload("res://data/building_fits.json")
const Period = preload("res://scripts/house_period_styles.gd")
const MODES := ["Automatic", "Type 1", "Type 2", "Type 3", "Build it yourself"]
const MANUAL := 4
const YARD_AREA := 24.0
const RECIPES := [{"wood":6}, {"wood":2,"stone":4}, {"wood":2,"clay":4}, {"plank":6}]
const WALLS := ["wood","stone","clay","plank"]
# Finishes follow the selected stock recipe in the order timber, stone, clay, boards.
const SITE_FINISHES := [[],
	["wood","aegeanStone","aegeanPlaster","plank"], [],
	["norseTimber","medievalMasonry","medievalLime","norseTimber"],
	["lappedPine","romanTravertine","portBrick","navalPlank"],
	["lappedPine","stone","millBrick","plank"],
	["modernCedar","boardConcrete","brick","darkCladding"]]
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
	var floor_polygons: Array=[]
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
		var polygons: Array=floor_polygons if not floor_polygons.is_empty() else [floor_outline]
		for polygon in polygons:
			var house:=PackedVector2Array()
			for p in polygon:house.append(center+p*factor)
			draw_colored_polygon(house,Color("a86548") if plan_id=="house@2" else [Color("926d47"),Color("9d998e"),Color("b87953"),Color("a57f51")][material_index])
			house.append(house[0]);draw_polyline(house,Color("493b31"),1.5,true)

static func recipe(stock: Dictionary) -> int:
	Aside.breathe()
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
const ROMAN_NAMES := ["Automatic","Cheap","Medium","Expensive","Build it yourself"]
const ROMAN_COSTS := [{"wood":3.5,"clay":2.5},{"wood":4,"stone":6,"clay":5},{"wood":8,"stone":14,"clay":10,"cutstone":4}]

static func roman_cost(shape: int,stock: Dictionary) -> Dictionary:
	var cost: Dictionary=ROMAN_COSTS[shape].duplicate()
	# Boards can replace lumber for framing, including partial stocks of either.
	var boards:=minf(float(cost.wood),minf(float(stock.get("plank",0)),maxf(0.,float(cost.wood)-float(stock.get("wood",0)))))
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
static func roman_layout(shape: int, legacy := false, calibrated := true) -> Dictionary:
	Aside.breathe()
	var key := Vector2i(shape, int(legacy)+2*int(calibrated))
	if roman_layouts.has(key):return roman_layouts[key]
	var spec: Dictionary=RomanPlans.data[shape].duplicate()
	if not legacy:
		spec.merge(spec.streetHouse, true)
		for optional in ["ring", "upper"]:
			if spec.get(optional) == null:
				spec.erase(optional)
	var plan:=Period.get_plan("house@2").duplicate(true)
	Recipe.set_rooms(plan,spec,"plank" if shape==0 else "arched","lattice")
	Recipe.set_yard_and_items(plan,spec)
	plan.wallStyle=spec.wall;plan.wallScale=spec.height;plan.roofForm=spec.roof;plan.roofHeight=spec.rise
	if spec.has("ring"):plan.courtRoof=spec.ring.duplicate()
	plan.base=spec.base;plan.porch=spec.get("porch","none");plan.romanCourtyardVariant=2;plan.siteShape=shape
	if not legacy:
		plan.streetHouse=true
		plan.columns=["post", "post", "ionic"][shape]
		if spec.has("yardOutline"):
			plan.yard=[]
			for p: Array in spec.yardOutline:
				plan.yard.append(Recipe.point(p[0],p[1]))
		if calibrated and shape<2:
			# Resize the floor plan around its entrance. Keep yard and furnishing sizes.
			var ratio:=Vector2(1.27,1.30) if shape==0 else Vector2(1.12,1.16)
			var pivot:=Geometry.point(plan.openings[0].point)
			for room:Dictionary in plan.rooms:
				room.a=Geometry.dict_point(pivot+(Geometry.point(room.a)-pivot)*ratio)
				room.b=Geometry.dict_point(pivot+(Geometry.point(room.b)-pivot)*ratio)
			for opening:Dictionary in plan.openings:
				opening.point=Geometry.dict_point(pivot+(Geometry.point(opening.point)-pivot)*ratio)
			plan.historicSizeV1=true
	if spec.has("upper"):
		var floor: Dictionary={}
		Recipe.set_rooms(floor,spec.upper,"plank","lattice")
		Recipe.set_yard_and_items(floor,spec.upper)
		var stairs: Array=spec.upper.stairs
		floor.stairs={"start":Recipe.point(stairs[0][0],stairs[0][1]),"end":Recipe.point(stairs[1][0],stairs[1][1])}
		floor.wallStyle=spec.upper.wall;floor.wallScale=spec.upper.height
		plan.upper=floor
	if not legacy:Period.enlarge_home_yard(plan)
	var layout:=layout_from_plan(plan)
	roman_layouts[key]=layout
	return layout

static func layout_from_plan(plan: Dictionary) -> Dictionary:
	Aside.breathe()
	var origin:=Collision.origin(plan)
	var scale:=float(Fits.data[plan.id].scale[0])/Geometry.PX_PER_M
	var floors: Array=[]
	var corners:=PackedVector2Array()
	for room in plan.rooms:
		var poly:=Geometry.room_polygon(room)
		for i in poly.size():poly[i]=(poly[i]-origin)*scale
		floors.append(poly);corners.append_array(poly)
	var yard:=PackedVector2Array()
	for point in plan.yard:yard.append((Geometry.point(point)-origin)*scale)
	return {"plan":plan,"outline":corners,"floors":floors,"yard":yard}

static var period_homes := {}
static func middle_home(id: String) -> Dictionary:
	if not period_homes.has(id):
		var plan:=Period.new_home_plan(id)
		plan.siteShape=1
		period_homes[id]=layout_from_plan(plan)
	return period_homes[id]

static var bronze_homes:Dictionary={}
static func bronze_layout(shape:int)->Dictionary:
	Aside.breathe()
	if shape==1:return middle_home("house@1")
	if bronze_homes.has(shape):return bronze_homes[shape]
	var plan:=Period.get_plan("house@1").duplicate(true)
	var fit:=float(Fits.data[plan.id].scale[0])
	var px:=func(x:float,z:float):return plan_point(Vector2(x,z),fit)
	var room:=func(x:float,z:float,ex:float,ez:float):return {"type":"rect","a":px.call(x,z),"b":px.call(ex,ez)}
	plan.rooms=[room.call(-2.4,-1.9,2.4,1.9)] if shape==0 else [room.call(-3.9,-3.35,3.9,.55),room.call(-3.9,.55,.7,3.55)]
	var front:Dictionary=px.call(0. if shape==0 else -1.7,1.9 if shape==0 else 3.55)
	var back:Dictionary=px.call(1.35 if shape==0 else .7,-1.9 if shape==0 else -3.35)
	plan.openings=[{"type":"door","group":"outer","style":"timberLintel","point":front},{"type":"window","group":"outer","style":"hole","point":back}]
	plan.inner=[]
	if shape==2:
		plan.inner.append({"a":px.call(-3.9,.55),"b":px.call(.7,.55)})
		plan.openings.append({"type":"door","group":"inner","style":"plank","point":px.call(-1.7,.55)})
	plan.items=[{"type":"bed","point":px.call(-1.4,-.9 if shape==0 else -2.35)},{"type":"fire","point":px.call(.4,-.7 if shape==0 else -1.5)},{"type":"householdJar","point":px.call(1.65,-.95 if shape==0 else -2.1)},{"type":"saddleQuern","point":px.call(-1.35,2.7 if shape==0 else 4.3)}]
	if shape==2:plan.items.append({"type":"table","point":px.call(-2.6,2.1)})
	plan.yard=[]
	var points:=[Vector2(-4.3,-3.55),Vector2(3.9,-3.55),Vector2(4.5,-2.85),Vector2(4.5,4.35),Vector2(-4.3,4.35)] if shape==0 else [Vector2(-6.1,-5.7),Vector2(5.8,-5.7),Vector2(6.7,-4.75),Vector2(6.7,5.9),Vector2(-6.1,5.9)]
	for at:Vector2 in points:plan.yard.append(px.call(at.x,at.y))
	plan.siteShape=shape
	plan.historicSizeV1=true
	plan.modelOrigin=px.call(0.,0.)
	plan.fences=[];plan.wallRuns=[];plan.wallFinishes=[];plan.plot=null
	bronze_homes[shape]=layout_from_plan(plan)
	return bronze_homes[shape]

static func automatic_shapes(id:String, position:Vector2, seed_value:int, stock:Dictionary)->Array:
	if id=="house@2":return [1,0] if preferred_roman(0,stock)==1 else [0]
	var first:=posmod(hash([seed_value,position]),3)
	return [first,(first+1)%3,(first+2)%3]

static func base_for_house(building:Dictionary,age:int,stock:Dictionary={})->Dictionary:
	Aside.breathe()
	var saved:Dictionary=building.get("houseDesignV354",{})
	if saved.get("plotRoof",false) or saved.has("proportionsV1"):return saved.duplicate(true)
	var id:=str(saved.get("id",Period.designer_id("house",age)))
	var position:=Vector2(building.get("x",0.),building.get("z",0.))
	if int(building.get("housePlanMode",-1))==MANUAL and not saved.has("siteShape"):return Period.get_plan(id)
	var shape:=int(saved.siteShape) if saved.has("siteShape") else int(automatic_shapes(id,position,0,stock)[0])
	if shape<0 or shape>2:shape=1
	var plan:=design(id,shape,clampi(int(saved.get("siteMaterial",recipe(stock))),0,3))
	if plan.has("historicSizeV1") and not saved.has("historicSizeV1") and not saved.get("rooms",[]).is_empty():
		# Refit an existing house on its original footprint.
		var original:Dictionary=roman_layout(shape,false,false).plan if id=="house@2" else saved
		plan=original.duplicate(true)
		for key:String in ["rooms","inner","openings","modelOrigin","yard"]:
			if saved.has(key):plan[key]=saved[key].duplicate(true)
	if building.get("inheritedHouseLot",false) and saved.get("yard") is Array:plan.yard=saved.yard.duplicate(true)
	if saved.get("streetLineV1",false) and not saved.get("rooms",[]).is_empty():
		# A street house was built to its plot. Its as-built rooms, storey
		# and furnishings are its base plan, not the generic shape.
		for key in ["rooms","inner","openings","items","modelOrigin","upper","streetProportion","streetStorey","streetWing","streetLineV1","partyWallSide","denseRow","denseRowAreaRatio","coveredPassage","plotRoof","floorArea","plotCoverage"]:
			if saved.has(key):plan[key]=saved[key].duplicate(true) if saved[key] is Dictionary or saved[key] is Array else saved[key]
			else:plan.erase(key)
	if saved.has("lotOrigin"):
		for key in ["yard","lotOrigin","lotGate","lotArea","wallStyle","familyFinish","yardSurface"]:
			if saved.has(key):plan[key]=saved[key]
		plan.fences=[]
		var border:=PackedVector2Array()
		for p:Dictionary in plan.yard:border.append(Geometry.point(p))
		plan.items=plan.items.filter(func(item):return Geometry2D.is_point_in_polygon(Geometry.point(item.point),border))
	return plan

static func preview_floors(id: String, shape: int) -> Array:
	if id=="house@2":return roman_layout(shape).floors
	if id=="house@1":return bronze_layout(shape).floors
	if shape==1 and id.begins_with("house@"):return middle_home(id).floors
	return []

# Update only exact copies of the former automatic house. A player's edited
# shopfront or furniture is part of their saved design.
static var former_shopfront := {}
static var former_street_plans: Array[Dictionary] = []
static func update_stock_houses(city: Dictionary) -> void:
	Aside.breathe()
	var contexts := [city]
	contexts.append_array(city.get("districts",{}).values())
	if former_shopfront.is_empty():
		# Match the shopfront that was copied into the old home before later
		# merchant houses got a separate shop and residential yard.
		former_shopfront=Period.Defaults.data.merchant_house.duplicate(true)
		former_shopfront.id="house@2"
		for shape in RomanPlans.data.size():
			former_street_plans.append(JSON.parse_string(JSON.stringify(roman_layout(shape,true).plan)))
	for context in contexts:
		for building in context.economy.buildings:
			var design: Dictionary = building.get("houseDesignV354",{})
			if building.type!="house" or design.get("id","")!="house@2":continue
			var shape:=int(design.get("siteShape",-1))
			if shape<0 or shape>=RomanPlans.data.size():continue
			if (shape==0 and design==former_shopfront) or design==former_street_plans[shape] or design==roman_layout(shape,true).plan:
				var plan: Dictionary=design_for_existing_lot(shape)
				building.houseDesignV354=plan
				building.inheritedHouseLot=true

static func design_for_existing_lot(shape: int) -> Dictionary:
	var plan: Dictionary=roman_layout(shape,false,false).plan.duplicate(true)
	# Keep the original reservation when replacing an unedited saved house.
	plan.yard=roman_layout(shape,true).plan.yard.duplicate(true)
	return plan

static func footprint(shape: int,id: String) -> PackedVector2Array:
	Aside.breathe()
	if id=="house@2":return roman_layout(shape).outline
	if id=="house@1":return bronze_layout(shape).outline
	if shape==1 and id.begins_with("house@"):return middle_home(id).outline
	if id=="house" and shape==1:
		var circle:=PackedVector2Array()
		for i in 32:
			circle.append(Vector2.from_angle(TAU*float(i)/32.0)*1.78)
		return circle
	return PackedVector2Array(OUTLINES[shape])

static func boundary(shape: int,id: String="") -> PackedVector2Array:
	if id=="house@2":return roman_layout(shape).yard
	if id=="house@1":return bronze_layout(shape).yard
	if shape==1 and id.begins_with("house@"):return middle_home(id).yard
	var polygon := PackedVector2Array(LOTS[shape])
	var free_area := (36.0 if shape==0 else 42.0) if id.begins_with("house@") else YARD_AREA
	var factor := sqrt((free_area+area(Array(footprint(shape,id))))/area(LOTS[shape]))
	for i in polygon.size():polygon[i] *= factor
	return polygon

static func plan_point(point: Vector2, scale: float) -> Dictionary:
	return {"x":480.0+point.x*Geometry.PX_PER_M/scale,"y":312.0+point.y*Geometry.PX_PER_M/scale}

static func design(id: String, shape: int, material: int) -> Dictionary:
	Aside.breathe()
	if id=="house@2":
		return roman_layout(shape).plan.duplicate(true)
	if id=="house@1":
		var plan:Dictionary=bronze_layout(shape).plan.duplicate(true)
		plan.siteMaterial=material
		if shape!=1:plan.wallStyle=SITE_FINISHES[1][material]
		Sections.fit_cover(plan,1,"temperate")
		return plan
	if shape==1 and id.begins_with("house@"):
		var plan: Dictionary=middle_home(id).plan.duplicate(true)
		plan.siteMaterial=material
		return plan
	var scale := float(Fits.data[id].scale[0])
	var rooms := []
	if shape == 2:
		for corners in [[Vector2(-2,-1.7),Vector2(2,-0.2)],[Vector2(-2,-0.2),Vector2(0,1.7)]]:
			rooms.append({"type":"rect","a":plan_point(corners[0],scale),"b":plan_point(corners[1],scale)})
	elif shape == 0:
		rooms.append({"type":"rect","a":plan_point(OUTLINES[0][0],scale),"b":plan_point(OUTLINES[0][2],scale)})
	elif id=="house":
		rooms.append({"type":"round","a":plan_point(Vector2.ZERO,scale),"r":1.78*Geometry.PX_PER_M/scale})
	else:
		var points := []
		for p in OUTLINES[shape]:points.append(plan_point(p,scale))
		rooms.append({"type":"free","points":points})
	var yard := []
	for p in boundary(shape,id):yard.append(plan_point(p,scale))
	var door: Vector2 = [Vector2(0.82 if id=="house" else 0.0,1.2),Vector2(0,1.7),Vector2(-1,1.7)][shape]
	if id=="house" and shape==1:
		door=Vector2.from_angle(TAU*7.0/32.0)*1.78
	var stone_l := id=="house" and shape==2
	var opening := {"type":"door","group":"outer","style":"hide" if stone_l or (id=="house" and shape==1) else "wattle" if id=="house" else "plank","point":plan_point(door,scale)}
	var age := Period.age_of(id)
	var roof: String = Period.get_plan(id).get("roofMat","reed")
	var items:=[{"type":"bed","point":plan_point(Vector2(-1.1,-0.5),scale)},{"type":"basket","point":plan_point(door+Vector2(0.7,0.5),scale)}]
	if stone_l:
		items.append({"type":"bench","point":plan_point(door+Vector2(-0.88,0.62),scale)})
		items.append({"type":"jar","point":plan_point(door+Vector2(1.03,0.37),scale)})
	var plan: Dictionary={"id":id,"periodStyle":age,"rooms":rooms,"yard":yard,"wallStyle":WALLS[material],
		"roofMat":roof,"roofForm":"hip" if stone_l else ["gable","hip","gable"][shape],"build":"wall","wallScale":[98,108,100][shape],
		"roofHeight":[85,105,78][shape],"inner":[],"fences":[],"wallRuns":[],"wallFinishes":[],
		"openings":[opening,{"type":"window","group":"outer","style":"hole","point":plan_point(Vector2(0,-1.78 if id=="house" and shape==1 else OUTLINES[shape][0].y),scale)}],
		"items":items,
		"siteShape":shape,"siteMaterial":material}
	if age>0:
		var stock_plan:=Period.get_plan(id)
		plan.wallStyle=SITE_FINISHES[age][material]
		plan.wallScale=stock_plan.wallScale
		plan.roofHeight=stock_plan.roofHeight
		plan.roofForm=stock_plan.roofForm
		plan.periodOrnament=stock_plan.get("periodOrnament","")
		Sections.stock_cover(plan,age)
		var window_style: String=["","hole","","shutter","sash","sash","pictureWindow"][age]
		plan.openings[0].style="timberLintel" if age==1 else "double" if age==4 or age==6 else "plank"
		plan.openings[1].style=window_style
		var side_x:float=OUTLINES[shape][0].x
		plan.openings.append({"type":"window","group":"outer","style":window_style,"point":plan_point(Vector2(side_x,0.0),scale)})
		var front_window:=Vector2(1.42,door.y) if shape==0 else Vector2(1.04,-0.2)
		plan.openings.append({"type":"window","group":"outer","style":window_style,"point":plan_point(front_window,scale)})
	if age==1:
		# Compact Gournia-inspired houses keep the stone footings and a
		# cooking/storage corner even when a family can only afford one room.
		plan.base="plinth"
		plan.items.append({"type":"fire","point":plan_point(Vector2(-.05,-.62 if shape==0 else -.95),scale)})
		plan.items.append({"type":"householdJar","point":plan_point(Vector2(1.38,-.60 if shape==0 else -1.05),scale)})
		plan.items.append({"type":"saddleQuern","point":plan_point(Vector2(-1.30,1.74 if shape==0 else .60),scale)})
		if shape==2:
			var seam_start:=plan_point(Vector2(-2,-.2),scale)
			var seam_end:=plan_point(Vector2(0,-.2),scale)
			plan.inner.append({"a":seam_start,"b":seam_end})
			plan.openings.append({"type":"door","group":"inner","style":"plank","point":plan_point(Vector2(-.96,-.2),scale)})
	return plan

static func parcel(id: String, shape: int, position: Vector2, yaw: float, legacy := false) -> PackedVector2Array:
	var offset: Array = Fits.data[id].offset
	var outline := boundary(shape,"" if legacy else id).duplicate()
	for i in outline.size():outline[i] = position+(outline[i]+Vector2(offset[0],offset[2])).rotated(-yaw)
	return outline

static func saved_parcel(building: Dictionary) -> PackedVector2Array:
	Aside.breathe()
	var polygon:=PackedVector2Array()
	if building.has("retainedLot"):
		for v:Dictionary in building.retainedLot:polygon.append(Vector2(building.x,building.z)+Geometry.point(v).rotated(-float(building.get("buildingRotationV228",0.))))
		return polygon
	var plan: Dictionary=building.get("houseDesignV354",{})
	var id:=str(plan.get("id",""))
	if not plan.get("yard") is Array or not Fits.data.has(id):return polygon
	var center:=Vector2(building.x,building.z)
	var origin:=Collision.origin(plan)
	var fit: Dictionary=Fits.data[id]
	var scale:=Vector2(fit.scale[0],fit.scale[2])/Geometry.PX_PER_M
	var offset:=Vector2(fit.offset[0],fit.offset[2])
	var yard_scale:=Vector2(1.12,1.10) if int(building.get("houseUpgradeLevelV218",0))>0 and not plan.has("lotOrigin") else Vector2.ONE
	var yaw:=-float(building.get("buildingRotationV228",0.0))
	for point in plan.yard:
		var p:Vector2=((Geometry.point(point)-origin)*scale+offset)*yard_scale
		polygon.append(center+p.rotated(yaw))
	return polygon

static func overlaps_private(candidate:Dictionary,buildings:Array)->bool:
	Aside.breathe()
	var at:=Vector2(candidate.x,candidate.z)
	var poly:=PackedVector2Array()
	for b:Dictionary in buildings:
		if float(b.get("hp",0))<=0 or not (b.get("houseDesignV354",{}).has("lotOrigin") or b.has("retainedLot")) or is_same(candidate,b):continue
		if candidate.type!="field" and at.distance_squared_to(Vector2(b.x,b.z))>48.*48.:continue
		if poly.is_empty():
			if candidate.type=="field":poly=FreeLot.field_outline(candidate)
			elif candidate.get("houseDesignV354",{}).has("yard"):poly=saved_parcel(candidate)
			else:
				var half:Variant=LocalNavigation.clearance(candidate)
				if half==null:return false
				var size:=Vector2(half.rx,half.rz)
				poly=FreeLot.rect_points(Rect2(at-size,size*2.))
		if poly.size()>=3 and not Geometry2D.intersect_polygons(poly,saved_parcel(b)).is_empty():return true
	return false

static func fits(polygon: PackedVector2Array, nav: LocalNavigation, neighbors: Array) -> bool:
	Aside.breathe()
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

const FreeLot = preload("res://scripts/house_free_lot.gd")

# Only new automatic homes opt in. Designer templates and inherited lots retain their borders.
# Starter families can arrange the same floor area as a front room and a
# narrower rear wing. Keep the entrance, furnishings and windows attached.
static func street_house(plan:Dictionary,position:Vector2,finish:="")->Dictionary:
	Aside.breathe()
	if plan.rooms.size()!=1 or plan.rooms[0].type!="rect":return plan
	var variant:=posmod(hash(Vector2i(position.round())),5)
	if variant==0:return plan
	var room:Dictionary=plan.rooms[0]
	var a:=Geometry.point(room.a)
	var b:=Geometry.point(room.b)
	var lo:=a.min(b)
	var hi:=a.max(b)
	var size:=hi-lo
	# A broad load-bearing return, a light framed bay and a stepped
	# earth wall need different spans. Dividing by the width below keeps
	# the original floor area and preserves each item in its own room.
	var section:=Sections.get_section(finish if not finish.is_empty() else str(plan.get("wallStyle","plaster")))
	var proportions:=section.wing()
	var seam:=lo.y+size.y*(proportions.y+(-.042 if variant<=2 else .042))
	var width:=proportions.x+(-.053 if variant<=2 else .053)
	var left:=lo.x if variant%2==1 else hi.x-size.x*width
	var back:=seam-(seam-lo.y)/width
	var wing:=room.duplicate()
	wing.a=Geometry.dict_point(Vector2(left,back))
	wing.b=Geometry.dict_point(Vector2(left+size.x*width,seam))
	plan.modelOrigin=Geometry.dict_point(Collision.origin(plan))
	room.a=Geometry.dict_point(Vector2(lo.x,seam))
	room.b=Geometry.dict_point(hi)
	plan.rooms.append(wing)
	plan.streetWing=variant
	if plan.get("roofForm")=="norse":plan.roofForm="gable"
	for group:String in ["openings","items"]:
		for part:Dictionary in plan.get(group,[]):
			var at:=Geometry.point(part.point)
			if at.y>=seam or at.y<lo.y-.01 or at.x<lo.x-.01 or at.x>hi.x+.01:continue
			part.point=Geometry.dict_point(Vector2(left+(at.x-lo.x)*width,seam-(seam-at.y)/width))
	return plan

# Urban street houses on narrow and deep plots. In Gournia the town houses
# stood wall to wall with small rooms and often a second storey (Baikie,
# The Sea-Kings of Crete, pp. 129-132). Pompeian shop-houses had narrow
# street fronts with rooms behind and rented rooms upstairs (Mau, Pompeii,
# shops and pergulae). The same floor area is rearranged to the plot: a
# narrow deep house, a slightly deep one or a broad shallow one. These are
# game proportions, not measured copies of individual excavated houses.
const STREET_PROPORTIONS:=[.74,.86,1.18]
const UPPER_SHARE:=.45

static func rect_rooms(plan:Dictionary)->bool:
	if plan.get("rooms",[]).is_empty() or plan.has("courtRoof") or plan.get("upper") is Dictionary:return false
	return plan.rooms.all(func(room):return room.get("type","")=="rect")

static func rooms_box(plan:Dictionary)->Rect2:
	var box:=Rect2()
	var first:=true
	for room:Dictionary in plan.rooms:
		for p:Vector2 in Geometry.room_polygon(room):
			if first:box=Rect2(p,Vector2.ZERO);first=false
			else:box=box.expand(p)
	return box

# Floor extent in model metres, the same frame FreeLot.fit uses.
static func floor_box(plan:Dictionary)->Rect2:
	var model:Dictionary=Fits.data[plan.id]
	var factor:=Vector2(model.scale[0],model.scale[2])/Geometry.PX_PER_M
	var offset:=Vector2(model.offset[0],model.offset[2])
	var origin:=Collision.origin(plan)
	var box:=rooms_box(plan)
	return Rect2((box.position-origin)*factor+offset,box.size*factor)

# Yard furnishings placed in front of a house would stand in the street once
# the house is built on the street line. Move them to the yard behind it.
static func yard_behind(plan:Dictionary)->void:
	var box:=rooms_box(plan)
	if not box.has_area():return
	for item:Dictionary in plan.get("items",[]):
		var at:=Geometry.point(item.point)
		if at.y>box.end.y+8.:item.point=Geometry.dict_point(Vector2(at.x,box.position.y-(at.y-box.end.y)))

static func proportioned(source:Dictionary,k:float,depth_scale:=0.)->Dictionary:
	Aside.breathe()
	var plan:=source.duplicate(true)
	var box:=rooms_box(plan)
	plan.modelOrigin=Geometry.dict_point(Collision.origin(plan))
	var cx:=box.get_center().x
	var front:=box.end.y
	var depth_factor:=depth_scale if depth_scale>0. else 1./k
	var move:=func(p:Dictionary)->Dictionary:
		var at:=Vector2(p.x,p.y)
		return Geometry.dict_point(Vector2(cx+(at.x-cx)*k,front-(front-at.y)*depth_factor))
	for room:Dictionary in plan.rooms:
		room.a=move.call(room.a);room.b=move.call(room.b)
	for group in ["inner","wallFinishes"]:
		for wall:Dictionary in plan.get(group,[]):
			wall.a=move.call(wall.a)
			wall.b=move.call(wall.b)
	for entry:Dictionary in plan.get("openings",[]):
		var at:=Vector2(entry.point.x,entry.point.y)
		# Doors and windows stay on their wall.
		if at.y>=front-1.:entry.point=Geometry.dict_point(Vector2(cx+(at.x-cx)*k,front))
		else:entry.point=move.call(entry.point)
	for item:Dictionary in plan.get("items",[]):
		var at:=Vector2(item.point.x,item.point.y)
		if at.y<=front:item.point=move.call(item.point)
	plan.streetProportion=k
	# A narrow deep house is divided into a front work or shop room and a
	# living room behind it, as in Gournia and Pompeian street houses.
	if k<.8 and plan.rooms.size()==1:
		var room:Dictionary=plan.rooms[0]
		var a:=Geometry.point(room.a);var b:=Geometry.point(room.b)
		var lo:=a.min(b);var hi:=a.max(b)
		var seam:=hi.y-(hi.y-lo.y)*.46
		plan.inner=plan.get("inner",[])
		plan.inner.append({"a":Geometry.dict_point(Vector2(lo.x,seam)),"b":Geometry.dict_point(Vector2(hi.x,seam))})
		var style:="plank"
		plan.openings.append({"type":"door","group":"inner","style":style,"point":Geometry.dict_point(Vector2(lo.x+(hi.x-lo.x)*.32,seam))})
	return plan

# A range narrower than a bed is long is no room, and an upper storey asks for a broader
# house below it. The plan is drawn out through the middle of such a range: everything behind
# the cut moves back with its doors, windows and furniture. The lot check that follows decides
# whether the plot has the room; if not, the plan as it was is still tried.
const LEAST_ROOM:=2.6
const LEAST_UNDER_STOREY:=3.9
static func roomier(source:Dictionary,least:=LEAST_ROOM,across:=true)->Dictionary:
	Aside.breathe()
	if source.has("proportionsV1") or source.has("courtRoof") or source.get("rooms",[]).is_empty():return source
	if source.rooms.any(func(room):return room.get("type","")!="rect"):return source
	var metre:=float(Fits.data[source.id].scale[0])/Geometry.PX_PER_M
	if source.get("upper") is Dictionary:least=maxf(least,LEAST_UNDER_STOREY)
	var plan:=source
	for i in source.rooms.size():
		for axis in 2:
			var a:=Geometry.point(plan.rooms[i].a);var b:=Geometry.point(plan.rooms[i].b)
			var size:=(b-a).abs()*metre
			if axis==0 and not across:continue
			# A long range is deeper as well; it would read as a wall with windows otherwise.
			var wanted:=maxf(least,minf(3.6,size[1-axis]*.42)) if size[axis]<size[1-axis]+.01 else least
			var more:=(wanted-size[axis])/metre
			if more*metre<.15:continue
			if is_same(plan,source):plan=source.duplicate(true)
			var cut:=(a[axis]+b[axis])*.5
			draw_out(plan,axis,cut,more)
	return plan

# Sideways the part to the right of the cut moves, lengthways the part away from the street.
static func draw_out(plan:Dictionary,axis:int,cut:float,more:float)->void:
	var key:="x" if axis==0 else "y"
	var move:=func(p:Dictionary)->void:
		if axis==0 and float(p.x)>cut:p.x=float(p.x)+more
		elif axis==1 and float(p.y)<cut:p.y=float(p.y)-more
	var levels:=[plan]
	if plan.get("upper") is Dictionary:levels.append(plan.upper)
	for level:Dictionary in levels:
		for group:String in ["rooms","inner","wallFinishes","wallRuns"]:
			for part:Dictionary in level.get(group,[]):
				for end:String in ["a","b"]:
					if part.get(end) is Dictionary and part[end].has(key):move.call(part[end])
		for group:String in ["openings","items"]:
			for part:Dictionary in level.get(group,[]):
				if part.get("point") is Dictionary:move.call(part.point)
		if level.get("stairs") is Dictionary:
			for end:String in ["start","end"]:
				if level.stairs.get(end) is Dictionary:move.call(level.stairs[end])
	if plan.get("yard") is Array:
		for p:Dictionary in plan.yard:move.call(p)

# A continuous row needs a route through each house to its rear yard.
# Keep the original period rooms and move furnishings away from the passage.
static func row_passage(plan:Dictionary)->Dictionary:
	Aside.breathe()
	if not plan.get("inner",[]).is_empty():return {}
	var rooms:Array=plan.get("rooms",[])
	if rooms.is_empty():return {}
	var outline:=Geometry.room_polygon(rooms[0])
	for room:Dictionary in rooms.slice(1):
		var combined:=Geometry2D.merge_polygons(outline,Geometry.room_polygon(room))
		if combined.size()!=1:return {}
		outline=combined[0]
	var front:=FreeLot.align_front(plan)
	var rear:=Vector2.ZERO
	var score:=INF
	for wall:Dictionary in Geometry.edges(outline):
		var a:Vector2=wall.a
		var b:Vector2=wall.b
		if absf(a.y-b.y)>.01 or a.distance_to(b)<85.:continue
		var x:=clampf(front.x,minf(a.x,b.x)+42.,maxf(a.x,b.x)-42.)
		var candidate:=Vector2(x,a.y)
		var rank:=candidate.y+absf(candidate.x-front.x)*.04
		if rank<score:score=rank;rear=candidate
	if not is_finite(score) or front.distance_to(rear)<70.:return {}
	var rear_exists:=false
	for opening:Dictionary in plan.get("openings",[]):
		if opening.get("type")=="door" and opening.get("group","outer")=="outer" and Geometry.point(opening.point).distance_to(rear)<48.:
			rear=Geometry.point(opening.point)
			rear_exists=true
			break
	var connections:=PackedInt32Array()
	for i in outline.size():connections.append_array([i,(i+1)%outline.size()])
	var finder:=PolygonPathFinder.new()
	finder.setup(outline,connections)
	var path:=finder.find_path(front,rear)
	if path.size()<2:return {}
	var result:=plan.duplicate(true)
	result.openings=result.get("openings",[]).filter(func(opening):
		return opening.get("type")!="window" or Geometry.point(opening.point).distance_to(rear)>48.)
	if not rear_exists:result.openings.append({"type":"door","group":"outer","style":"plank","point":Geometry.dict_point(rear)})
	result.coveredPassage=[]
	for point:Vector2 in path:result.coveredPassage.append(Geometry.dict_point(point))
	return preload("res://scripts/building_refit.gd").furniture_fits(result,result)

# A second storey on a narrow plot: the house grows upward when its plot
# has no room to grow sideways. Outside stairs stand in the rear yard.
static func with_storey(source:Dictionary)->Dictionary:
	Aside.breathe()
	var plan:=source.duplicate(true)
	var box:=rooms_box(plan)
	var middle:=box.get_center().x
	var openings:Array=plan.get("openings",[]).filter(func(item):return item.type=="window").duplicate(true)
	var top:=Vector2(middle,box.position.y)
	openings.append({"type":"door","group":"outer","style":"plank","point":Geometry.dict_point(top)})
	var wall_scale:=float(plan.get("wallScale",100))
	plan.upper={"rooms":plan.rooms.duplicate(true),"inner":[],"wallRuns":[],"wallFinishes":[],"openings":openings,
		"items":plan.get("items",[]).filter(func(item):return item.type in ["bed","table","chest"]).duplicate(true),
		"wallStyle":plan.wallStyle,"wallScale":minf(wall_scale,100.),"build":"wall",
		"stairs":{"start":Geometry.dict_point(top-Vector2(0,62.)),"end":Geometry.dict_point(top)}}
	plan.streetStorey=true
	return plan

# Candidate plans for one street plot, most compact first on a narrow plot.
static func street_variants(plan:Dictionary,position:Vector2,lot_width:float,age:int,finish:="")->Array[Dictionary]:
	Aside.breathe()
	var result:Array[Dictionary]=[]
	if age<1 or not rect_rooms(plan):return result
	var spin:=posmod(hash([Vector2i(position.round()),"street"]),6)
	var order:Array=[[.74,.86,1.18],[.86,1.18,.74],[1.18,.86,.74],[.86,.74,1.18],[.74,1.18,.86],[1.18,.74,.86]][spin]
	if lot_width<8.:order=[.74,.86]
	var section:=Sections.get_section(finish if not finish.is_empty() else str(plan.get("wallStyle","plaster")))
	for ratio:float in order:
		# Preserve the deep and divided option even for heavy masonry.
		# No candidate is accepted without the usual lot and route checks.
		var k:=ratio*section.frontage()
		if ratio<.8:k=minf(.79,k)
		else:k=maxf(.81,k)
		var variant:=proportioned(plan,k)
		yard_behind(variant)
		# Upper storeys were common in Gournia and in Pompeian street houses.
		if k<.8 and (lot_width<8.6 or posmod(spin,3)==0):result.append(with_storey(variant))
		result.append(variant)
	return result

# Plot frame for a street house: the front edge faces the street.
static func plot_frame(parcel:PackedVector2Array,center:Vector2,yaw:float)->Dictionary:
	var axis:=Vector2.RIGHT.rotated(-yaw)
	var inward:=Vector2.DOWN.rotated(-yaw)
	var front:=-INF;var left:=INF;var right:=-INF
	for v:Vector2 in parcel:
		front=maxf(front,(v-center).dot(inward))
		left=minf(left,(v-center).dot(axis));right=maxf(right,(v-center).dot(axis))
	return {"front":front,"left":left,"right":right,"width":right-left,"axis":axis,"inward":inward}

# Put the house on the street line instead of in the middle of its plot.
# Neighbours lean to one side and leave a narrow eaves passage on the other.
# Distance from a party-side wall to the plot boundary. Neighbouring houses
# that lean together stand almost wall to wall (party wall).
const PARTY_GAP:=.14

static func street_line_position(plan:Dictionary,center:Vector2,yaw:float,frame:Dictionary,party:=0.)->Vector2:
	Aside.breathe()
	var box:=floor_box(plan)
	var spare:=maxf(0.,(float(frame.width)-.18)*.5-(box.size.x*.5+.42)-.05)
	var hand: float=[-1.,1.,0.][posmod(hash([Vector2i(center.round()),"side"]),3)]
	if plan.get("denseRow",false):
		hand=0.
	elif party!=0.:
		hand=signf(party)
		spare=maxf(0.,float(frame.width)*.5-box.size.x*.5-PARTY_GAP)
	var along:=(float(frame.left)+float(frame.right))*.5+hand*spare-box.get_center().x
	return center+frame.inward*(float(frame.front)-.75-box.end.y)+frame.axis*along

# New automatically fitted rows only. A window on the shared side
# would open into the neighbour's wall. Prefer the largest clear stretch
# facing the court, then the street. Never cut into a door or another
# window. A short landlocked wall may need to lose the opening.
static func face_openings(level:Dictionary,shared:Dictionary) -> void:
	Aside.breathe()
	if not Sections.attached_row(shared) or level.get("openings",[]).is_empty():return
	var bounds:=rooms_box(level)
	if not bounds.has_area():return
	var left:=Sections.shared(shared,Vector2.LEFT)
	var right:=Sections.shared(shared,Vector2.RIGHT)
	# A one-room longhouse can have a second door on the short side.
	# In a row it leads to the rear instead, or uses the covered passage
	# already surveyed by row_passage. Preserve stairs and the front entry.
	var front:=FreeLot.align_front(level)
	var second_exit:bool=level.rooms.size()==1 and not level.has("stairs")
	var displaced:=[]
	var kept:=[]
	for opening:Dictionary in level.openings:
		var x:=Geometry.point(opening.point).x
		var against:bool=(left and absf(x-bounds.position.x)<.1) or (right and absf(x-bounds.end.x)<.1)
		if against and opening.type=="window" and opening.get("group","outer")=="outer":
			displaced.append(opening)
		elif against and second_exit and opening.type=="door" and opening.get("group","outer")=="outer" and not Geometry.point(opening.point).is_equal_approx(front):
			if not level.has("coveredPassage"):displaced.push_front(opening)
		else:kept.append(opening)
	if kept.size()==level.openings.size():return
	level.openings=kept
	var geometry:=Geometry.plan_geometry(level)
	for opening:Dictionary in displaced:
		var best:=-INF
		var center:=Vector2.ZERO
		for edge:Dictionary in geometry.walls:
			if edge.group!="outer" or edge.get("curved",false) or absf(edge.a.direction_to(edge.b).x)<.94:continue
			if opening.type=="door" and minf(edge.a.y,edge.b.y)>bounds.position.y+1.:continue
			var width:=Geometry.opening_width(opening,edge)
			for span:Dictionary in Geometry.split_wall(edge,level):
				if span.has("opening"):continue
				var spare:float=span.a.distance_to(span.b)-width
				if spare<25.:continue
				var middle:Vector2=span.a.lerp(span.b,.5)
				var rank:=spare-(middle.y-bounds.position.y)*.45
				if rank>best:
					best=rank
					center=middle
		if is_finite(best):
			var moved:=opening.duplicate(true)
			moved.point=Geometry.dict_point(center)
			kept.append(moved)


static func fit_automatic(id:String, position:Vector2, angles:Array, nav:LocalNavigation, buildings:Array, heights:Array, stock:Dictionary, shapes:Array, visual:=PackedVector4Array(), depth:=4., anchor:=false, inside:=Callable(), clear:=Callable(), parcel:=PackedVector2Array(),strict_parcel:=false,strict_larger:=false,street_front:=false,party:=0.,zone:="",dense_row:=false,context:="",frontages:Dictionary={},preset_band:=-1)->Dictionary:
	Aside.breathe()
	var blockers:Array=[]
	var neighbours:Array[PackedVector2Array]=[]
	var Fort:=preload("res://scripts/fortress_frontage.gd")
	var Parcel:=preload("res://scripts/urban_building_parcels.gd")
	for b:Dictionary in buildings:
		if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		if Vector2(b.x,b.z).distance_squared_to(position)>=2500.:continue
		if b.type in Fort.Profile.WALLS:
			if Fort.has_passage(b):blockers.append(Fort.passage(b))
			blockers.append(Fort.rectangle(b,Fort.Profile.span(b)*.5,-Fort.Profile.depth(b),Fort.Profile.depth(b)))
			continue
		if b.type in Fort.Profile.TOWERS+Fort.Profile.GATES:
			blockers.append(Fort.passage(b))
			var footprint:=Parcel.outline(b,Period.age_of(id))
			if footprint.size()>=3:blockers.append(footprint)
			continue
		if b.type=="field":
			blockers.append(FreeLot.field_outline(b))
		elif (b.type=="house" or b.has("retainedLot") or b.get("houseDesignV354",{}).has("lotOrigin")) and Vector2(b.x,b.z).distance_squared_to(position)<1600.:
			var lot:=saved_parcel(b)
			if lot.size()>=3:
				blockers.append(lot)
				if b.type=="house" and not context.is_empty():neighbours.append(lot)
			elif b.type=="house":blockers.append(Parcel.outline(b,Period.age_of(id)))
	var material:=recipe(stock)
	for shape:int in shapes:
		var plan:=design(id,shape,material)
		var finish:=str(frontages.get(shape,plan.get("wallStyle","plaster")))
		var plans:Array[Dictionary]=[plan]
		if not parcel.is_empty() and shape==0 and Period.age_of(id)>0:
			var wing:=street_house(plan.duplicate(true),position,finish)
			if wing.has("streetWing"):plans.push_front(wing)
		if street_front and parcel.size()>=3:
			var width:=float(plot_frame(parcel,position,float(angles[0]) if not angles.is_empty() else 0.).width)
			var shaped:=street_variants(plan,position,width,Period.age_of(id),finish)
			if not shaped.is_empty():
				# Two-room plans keep their own proportions after the reshaped
				# single-room houses; narrow plots try compact plans first.
				var keep:=plans.duplicate()
				plans.clear();plans.append_array(shaped)
				if width>=8.:
					for other:Dictionary in keep:plans.insert(posmod(hash([Vector2i(position.round()),plans.size()]),plans.size()+1),other)
				else:plans.append_array(keep)
			if dense_row and rect_rooms(plan) and Period.age_of(id)>=1 and not angles.is_empty():
				var row_plan:=plan
				if shape==0 and posmod(hash([Vector2i(position.round()),"row-wing"]),3)==0:
					row_plan=street_house(plan.duplicate(true),position,finish)
				var box:=floor_box(row_plan)
				var ratio:float=(width-.42)/box.size.x if box.size.x>.01 else 0.
				if ratio>=.88 and ratio<=1.65:
					var depth_factor:=maxf(1./ratio,2.4/box.size.y)
					var connected:=proportioned(row_plan,ratio,depth_factor)
					connected.denseRow=true
					connected.denseRowAreaRatio=ratio*depth_factor
					# The deeper house comes first; it costs what the plot was priced for.
					for row_house:Dictionary in [connected,roomier(connected,LEAST_ROOM,false)]:
						if is_same(row_house,connected) and plans[0].get("denseRow",false):continue
						var accessible:=row_passage(row_house)
						if not accessible.is_empty():plans.push_front(accessible)
			for i in plans.size():
				plans[i]=plans[i].duplicate(true)
				yard_behind(plans[i])
		if strict_larger and not parcel.is_empty() and id=="house@2" and shape==1:
			# Pompeian lots put the wing on either side of the court.
			# Try the other side if the door has no room on this title.
			var mirror:=Recipe.mirrored_workyard(plan,Collision.origin(plan).x)
			mirror.erase("mirroredWorkyard")
			mirror.mirroredCourt=true
			if posmod(hash(Vector2i(position.round())),2)==0:plans.push_front(mirror)
			else:plans.append(mirror)
		if id=="house@2" and shape==1:
			# The original shallow workshop-wing house is useful on short
			# parcels and beside towers where the deeper plan cannot fit.
			plans.append(roman_layout(shape,false,false).plan)
		# Try an age-sized range first. Existing lot-specific, courtyard
		# and row plans are still available on irregular or very small sites.
		var rental_stair:=id=="house@2" and shape==1 and posmod(hash(Vector2i(position.round())),3)==0 and not parcel.is_empty()
		if Period.age_of(id)>0 and not dense_row and (not rental_stair or preset_band>=0):
			var metric:=preload("res://scripts/building_proportions.gd")
			var chosen:=metric.home_band(position)
			if shape==0:chosen=mini(2,chosen)
			elif shape==1:chosen=clampi(chosen,1,3)
			elif shape==2:chosen=maxi(3,chosen)
			if preset_band>=0:chosen=preset_band
			var draft:=metric.fresh("house",Period.age_of(id),chosen-2)
			if not draft.is_empty():
				if preset_band>=0:plans.clear()
				draft.siteShape=shape
				draft.siteMaterial=material
				draft.wallStyle=finish
				if street_front:
					yard_behind(draft)
				plans.push_front(draft)
		var model:Dictionary=Fits.data[id]
		var factor:=float(model.scale[0])/Geometry.PX_PER_M
		var offered:Array[Dictionary]=[]
		for candidate:Dictionary in plans:
			if not candidate.get("denseRow",false):
				var better:=roomier(candidate,3. if rental_stair else LEAST_ROOM)
				if not is_same(better,candidate):offered.append(better)
			offered.append(candidate)
		for candidate:Dictionary in offered:
			var origin:=Collision.origin(candidate)
			var front:=(FreeLot.align_front(candidate)-origin)*factor+Vector2(model.offset[0],model.offset[2])
			for yaw:float in angles:
				var at:=position-(front+Vector2.DOWN*1.7).rotated(-yaw) if anchor else position
				if street_front and parcel.size()>=3:at=street_line_position(candidate,position,yaw,plot_frame(parcel,position,yaw),party)
				if nav!=null and not nav.is_site_open(at.x,at.y):continue
				if is_same(candidate,plan) and not street_front:
					if not level_house(shape,id,at,yaw,heights,visual):continue
				elif not level_plan(candidate,at,yaw,heights,visual):continue
				if clear.is_valid():
					var free:bool=clear.call(shape,yaw,candidate) if clear.get_argument_count()>=3 else clear.call(shape,yaw)
					if not free:continue
				var fit:=FreeLot.fit(candidate,at,yaw,nav,blockers,depth,visual,0.,parcel,party if street_front else 0.,context,neighbours)
				if fit.is_empty() and not parcel.is_empty() and not strict_parcel and not street_front and not (strict_larger and shape>0):fit=FreeLot.fit(candidate,at,yaw,nav,blockers,depth,visual,0.,PackedVector2Array(),0.,context,neighbours)
				if fit.is_empty() or (inside.is_valid() and not inside.call(fit.parcel.duplicate())):continue
				if candidate.get("denseRow",false):
					var back:Vector2=Geometry.point(candidate.coveredPassage.back())
					var rear:Vector2=at+((back-origin)*factor+Vector2(model.offset[0],model.offset[2])+Vector2(0.,-.6)).rotated(-yaw)
					if not Geometry2D.is_point_in_polygon(rear,fit.parcel):continue
				fit.shape=shape;fit.yaw=yaw
				if street_front:
					fit.design.streetLineV1=true
					if party!=0.:fit.design.partyWallSide=signf(party)
					face_openings(fit.design,fit.design)
					if fit.design.get("upper") is Dictionary:
						face_openings(fit.design.upper,fit.design)
				return fit
	return {"error":"A house and a usable yard do not fit behind this gate. Move the gate or rotate the house."}

static func level_plan(plan:Dictionary,position:Vector2,yaw:float,heights:Array,visual:PackedVector4Array)->bool:
	var low:=INF
	var high:=-INF
	var offset:Array=Fits.data[plan.id].offset
	for vertex:Vector2 in layout_from_plan(plan).outline:
		var at:=position+(vertex+Vector2(offset[0],offset[2])).rotated(-yaw)
		var h:=Terrain.visual_sample(visual,at.x,at.y).z if not visual.is_empty() else Terrain.detail_height(heights,at.x,at.y)
		low=minf(low,h);high=maxf(high,h)
	return high-low<=1.8

static func choose(id: String, mode: int, position: Vector2, angle: Variant, seed_value: int, nav: LocalNavigation, buildings: Array, heights: Array, stock: Dictionary={},visual:=PackedVector4Array(), approaches: Array=[]) -> Dictionary:
	Aside.breathe()
	var order:Array=automatic_shapes(id,position,seed_value,stock) if mode==0 else [mode-1]
	var start:=int(order[0])
	var neighbors := []
	for b in buildings:
		var old: Dictionary = b.get("houseDesignV354",{})
		if float(b.get("hp",0))<=0:continue
		if not old.has("siteShape") and not (id.begins_with("house@") and b.get("type")=="house" and old.get("yard") is Array):continue
		var center := Vector2(b.x,b.z)
		if center.distance_squared_to(position)>900:continue
		var yaw:=float(b.get("buildingRotationV228",0))
		var yard:=saved_parcel(b)
		if yard.size()>=3:neighbors.append(yard)
		elif old.has("siteShape"):neighbors.append(parcel(old.id,int(old.siteShape),center,yaw))
	var yaws: Array = [float(angle)] if angle!=null else approaches if not approaches.is_empty() else [0.0,PI/2]
	var first_yaw: float = yaws[0]
	for shape: int in order:
		for yaw: float in yaws:
			if level_house(shape,id,position,yaw,heights,visual) and (nav==null or fits(parcel(id,shape,position,yaw),nav,neighbors)):return {"shape":shape,"yaw":yaw}
	return {"shape":start,"yaw":first_yaw,"error":"The yard does not fit here. Choose a roomier spot or try another house type."}
