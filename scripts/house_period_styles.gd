extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Shared art direction for all views, with legacy saved room geometry kept.
const Defaults=preload("res://data/house_default_designs.json")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Catalogue=preload("res://data/house_editor_catalog.json")
const BronzePlans=preload("res://scripts/bronze_age_plans.gd")
const IronPlans=preload("res://scripts/iron_age_plans.gd")
const Production=preload("res://scripts/production_bonuses.gd")

const NAMES := {
	"aegeanStone":"Mycenaean stone", "aegeanPlaster":"Warm lime plaster",
	"aegeanBlue":"Aegean blue", "aegeanFrieze":"Painted frieze", "aegeanRed":"Painted red timber", "aegeanSlab":"Sandstone slab",
	"romanBrick":"Roman brick", "romanTravertine":"Travertine", "romanStucco":"Roman plaster",
	"romanRed":"Pompeian red", "romanTile":"Roman roof tile", "romanMosaic":"Stone mosaic",
	"norseTimber":"Dark Nordic planking", "norseShingle":"Split shingles", "medievalMasonry":"Medieval masonry",
	"medievalLime":"Limewashed timber frame", "norsePaint":"Madder-red timber",
	"lappedPine":"Horizontal cladding", "navalPlank":"Harbour planks", "maritimePaint":"Blue-grey boards",
	"portBrick":"Harbour brick", "slate":"Slate", "millBrick":"Mill brick", "sootBrick":"Soot-stained brick",
	"corrugation":"Corrugated iron", "castIron":"Cast iron", "khakiCanvas":"Canvas",
	"boardConcrete":"Board-formed concrete", "darkCladding":"Dark cladding",
	"membrane":"Roof membrane", "metalTrim":"Anodised metal", "modernCedar":"Cedar",
	"pavingSetts":"Paving stone", "aegeanGravel":"Aegean gravel", "romanBasalt":"Roman basalt road",
	"railBallast":"Railway ballast", "asphalt":"Asphalt",
	"cutClay":"Dry clay layer", "dampClay":"Damp clay layer",
}

const WALLS := [
	[],["aegeanStone","aegeanPlaster","aegeanBlue","aegeanFrieze","aegeanRed","aegeanSlab"],
	["romanBrick","romanTravertine","romanStucco","romanRed","romanMosaic"],
	["norseTimber","medievalMasonry","medievalLime","norsePaint"],
	["lappedPine","navalPlank","maritimePaint","portBrick","romanTravertine"],
	["millBrick","sootBrick","corrugation","castIron","khakiCanvas"],
	["boardConcrete","darkCladding","metalTrim","modernCedar","romanStucco"],
]

const ROOM_FLOORS := ["floor","aegeanSlab","romanMosaic","norseTimber","navalPlank","lappedPine","boardConcrete"]

const ROOFS := [
	[],["aegeanSlab"],["romanTile","aegeanSlab"],
	["norseShingle","slate"],["slate","norseShingle"],
	["slate","corrugation","khakiCanvas"],["membrane","darkCladding","metalTrim"],
]

const CIVIC := ["hall","academy","study","library","school","public_school","high_school","university","polytechnic","guildhall","chapel","monastery","observatory","market","printer","scriptorium"]
const COUNTRYSIDE := ["house","hunter","farm","lumber","forester","dairy","fisher","stable","bakery","windmill","watermill","saw"]
const INDUSTRY := ["steelworks","engineworks","smelter","smith","powdermill","powerplant","autofactory","refinery","electronics_factory","laboratory","railstation","airfield","chocolatier","master_workshop"]
const COAST := ["fisher","harbor","warehouse","trade_yard","road_depot"]
const MILITARY := ["barracks","archery","stable","armor_workshop","crossbow_range","siegeworkshop"]
const DEFENSE := ["keep","stonewall","reinforced_wall","watchtower","stonetower","gatehouse","woodgate","palisade"]
const EXTRACTION := ["claypit","quarry","coppermine","tinmine","mine","gem_mine","coal","nitrate"]
const ARTWORK := [
	"","Aegean Bronze Age","Roman towns","The Middle Ages and the Vikings",
	"Napoleonic era, civil war and privateers","Industry and the First World War era","Present day",
]

const DETAIL_MATERIALS := [
	{},
	{"stone":"aegeanStone","cutstone":"aegeanSlab","marble":"aegeanSlab","minoanRed":"aegeanRed","plaster":"aegeanPlaster"},
	{"stone":"romanTravertine","cutstone":"romanTravertine","brick":"romanBrick","plaster":"romanStucco","tile":"romanTile","marble":"romanTravertine"},
	{"wood":"norseTimber","stone":"medievalMasonry","cutstone":"medievalMasonry","plaster":"medievalLime"},
	{"wood":"navalPlank","stone":"pavingSetts","cutstone":"romanTravertine","plaster":"romanStucco","brick":"portBrick"},
	{"brick":"millBrick","stone":"pavingSetts","cutstone":"sootBrick","metal":"castIron","ironTrim":"castIron"},
	{"metal":"metalTrim","ironTrim":"metalTrim","stone":"boardConcrete","cutstone":"boardConcrete","wood":"modernCedar"},
]
const SAVED_FINISHES := {
	"clay":"plaster","mudbrick":"brick","cyclopean":"stone","cutstone":"stone","limestone":"stone",
	"reticulatum":"stone","marble":"stone","prestigePlaster":"plaster","fresco":"plaster","halftimber":"plaster",
	"plank":"wood","stave":"wood","roofplank":"wood",
}
const SURFACE_GROUPS := [
	{},
	{"stone":"aegeanStone","plaster":"aegeanPlaster","brick":"aegeanSlab","wood":"aegeanRed","tile":"romanTile","shingle":"norseShingle"},
	{"stone":"romanTravertine","plaster":"romanStucco","brick":"romanBrick","wood":"navalPlank","tile":"romanTile","shingle":"norseShingle"},
	{"stone":"medievalMasonry","plaster":"medievalLime","brick":"medievalMasonry","wood":"norseTimber","tile":"slate","shingle":"norseShingle"},
	{"stone":"pavingSetts","plaster":"romanStucco","brick":"portBrick","wood":"navalPlank","tile":"slate","shingle":"slate"},
	{"stone":"pavingSetts","plaster":"romanStucco","brick":"millBrick","wood":"lappedPine","tile":"slate","shingle":"slate"},
	{"stone":"boardConcrete","plaster":"romanStucco","brick":"portBrick","wood":"modernCedar","tile":"membrane","shingle":"membrane"},
]

static func detail_material(style: String,age: int) -> String:
	return str(DETAIL_MATERIALS[clampi(age,0,6)].get(style,style))

static func saved_surface(style: String,age: int) -> String:
	var group: String=SAVED_FINISHES.get(style,style)
	return str(SURFACE_GROUPS[age].get(group,detail_material(style,age)))

static var plans: Dictionary={}

static func campaign_age(state: Dictionary,team: int) -> int:
	var ages: Array=state.get("ages",[])
	if team>=0 and team<ages.size():
		return clampi(int(ages[team]),0,6)
	var research: Array=state.get("research",[])
	return Production.upgrade_level(state,team) if team>=0 and team<research.size() else 0

static func age_of(id: String) -> int:
	return clampi(int(Catalogue.data.catalog.get(id,{}).get("era",0)),0,6)

static func texture_family(style: String) -> String:
	return "period_"+style if NAMES.has(style) else ""

static func portrait_path(id: String) -> String:
	if id.is_empty():
		return ""
	var path:="res://assets/house_designer/period_portraits/"+id+".jpg"
	return path if ResourceLoader.exists(path) else ""

## The card of a kind of building in an age: its own picture, or that of the building whose
## sheet it is designed on (a tavern on the inn, a watch house on the barracks).
static func card_path(kind: String,age: int) -> String:
	for era in range(clampi(age,0,6),0,-1):
		var own:=portrait_path(kind+"@"+str(era))
		if not own.is_empty():return own
	return portrait_path(designer_id(kind,age))

## The card of a building that stands: by the kind and age it was raised in.
static func card_of(building: Dictionary,age: int) -> String:
	var plan: Dictionary=building.get("houseDesignV354",{})
	var raised: Dictionary=plan.get("proportionsV1",{})
	if raised.is_empty() and plan.has("id") and str(plan.id).get_slice("@",0)==str(building.type):
		var own:=portrait_path(str(plan.id))
		if not own.is_empty():return own
	return card_path(str(raised.get("kind",building.type)),int(raised.get("age",age)))

static func label_for(style: String) -> String:
	return NAMES.get(style,style)

static func wall_choices(age: int) -> Array:
	return WALLS[age]+Catalogue.data.ERA_WALLS[age]

static func designer_id(kind: String,age: int) -> String:
	Aside.breathe()
	if kind=="civic_watch_house":kind="barracks"
	if age in [1,2]:
		var authored:=kind+"@"+str(age)
		if Defaults.data.has(authored):return authored
	if kind=="trading_post":kind="market"
	elif kind=="taberna":kind="merchant_house" if age<=2 else "inn"
	elif kind=="dye_garden" and age<4:kind="field"
	for era in range(clampi(age,0,6),0,-1):
		var key:=kind+"@"+str(era)
		if Defaults.data.has(key):
			return key
	return kind if Defaults.data.has(kind) else ""

static func get_plan(id: String) -> Dictionary:
	Aside.breathe()
	if not Defaults.data.has(id):
		return {}
	var source: Dictionary=Defaults.data[id]
	var age:=age_of(id)
	if age==0:
		return source
	if not plans.has(id):
		var plan:=source.duplicate(true)
		var kind:=id.get_slice("@",0)
		style_plan(plan,kind,age)
		if (age==1 and kind in ["saw","cartwright","bronze_foundry"]) or (age in [3,4] and kind in ["smith","master_workshop","smelter","bronze_foundry","saw"]):
			# The working yard lies south of the first range in these plans.
			# Keep any separate service entrance in the side wall.
			var bay:Dictionary=plan.rooms[0]
			var front:=Vector2((bay.a.x+bay.b.x)*.5,bay.b.y)
			var opened:=Plan.apply_opening(plan,front,"door","openWorkshop")
			if not opened.is_empty():
				plan=opened
				plan.wallScale=maxf(float(plan.wallScale),146. if age==1 else 135.)
				if kind in ["smith","master_workshop"]:
					# Clear the approach. Put the hearth under the main roof
					# and the yard bench under the former side shelter.
					for fixture:Dictionary in plan.items:
						match fixture.type:
							"forge":fixture.point=point(518,148)
							"anvil":fixture.point=point(453,226)
							"barrel":fixture.point=point(593,263)
							"workbench":
								if fixture.point.y>350:fixture.point=point(730,321)
		if age>=3 and kind in ["dairy","printer","engineworks","electronics_factory"]:
			load("res://scripts/late_workshop_plans.gd").fit(plan,kind)
		plans[id]=plan
	return plans[id]

static func new_home_plan(id: String) -> Dictionary:
	var plan := get_plan(id)
	if not id.begins_with("house@") or not plan.get("yard") is Array:
		return plan
	var fresh := plan.duplicate(true)
	enlarge_home_yard(fresh)
	return fresh

# Grow into the available space on each side of the editor sheet. Keep the
# house, thresholds and the part of the court already in use in place.
static func enlarge_home_yard(plan: Dictionary) -> void:
	Aside.breathe()
	var yard: Array = plan.yard
	if yard.size()<3:return
	var bounds := Rect2(Plan.point(yard[0]), Vector2.ZERO)
	for vertex in yard:
		bounds = bounds.expand(Plan.point(vertex))
	if not bounds.has_area():return
	var start := (bounds.position - Vector2(56, 33)).max(Vector2(4, 4))
	var end := (bounds.end + Vector2(56, 63)).min(Vector2(956, 621))
	for i in yard.size():
		var uv := (Plan.point(yard[i]) - bounds.position) / bounds.size
		var p := start + (end - start) * uv
		yard[i] = point(p.x, p.y)

static func coast_yaw(design: Dictionary) -> float:
	Aside.breathe()
	var pier: Variant=design.get("pier")
	if int(design.get("periodStyle",0))<=0 or not pier is Dictionary:
		return 0.0
	var start:=Plan.point(pier.a)
	var end:=Plan.point(pier.b)
	var inland_center:=Vector2.ZERO
	var rooms: Array=design.get("rooms",[])
	var count:=0
	for room_def in rooms:
		for vertex in Plan.room_polygon(room_def):
			inland_center+=vertex
			count+=1
	if count>0:
		inland_center/=count
	else:
		inland_center=Vector2(480,312)
	var water_direction: Vector2=end-start if end.distance_squared_to(inland_center)>=start.distance_squared_to(inland_center) else start-end
	return PI-atan2(water_direction.x,water_direction.y) if water_direction.length_squared()>0.001 else 0.0

static func point(x: float,y: float) -> Dictionary:
	return {"x":x,"y":y}

static func room(ax: float,ay: float,bx: float,by: float) -> Dictionary:
	return {"type":"rect","a":point(ax,ay),"b":point(bx,by)}

static func opening(kind: String,x: float,y: float,style: String) -> Dictionary:
	return {"type":kind,"group":"outer","point":point(x,y),"style":style}

static func item(kind: String,x: float,y: float) -> Dictionary:
	return {"type":kind,"point":point(x,y)}

static func frontage(plan: Dictionary, styles: Array) -> void:
	for entry in plan.get("openings",[]):
		if entry.get("group","")!="outer":
			continue
		if entry.get("type","")=="door" and not styles[0].is_empty():
			entry["style"]=styles[0]
		elif entry.get("type","")=="window" and not styles[1].is_empty():
			entry["style"]=styles[1]

static func style_plan(plan: Dictionary,kind: String,age: int) -> void:
	Aside.breathe()
	plan["periodStyle"]=age
	# These plans already include their period finishes and equipment.
	# In particular, do not add another loom or replace the shop window.
	if plan.get("authoredWorkshop",false):return
	if kind in ["story_circle","theater"]:
		if age==1:plan.bronzeFamily="court"
		if age==2:
			plan.ironFamily="civic"
			plan.wallStyle="romanStucco"
		return
	if kind=="dock":
		if age==1:plan.bronzeFamily="dock"
		elif age==2:plan.ironFamily="dock"
		return
	var roof: String
	var wall: String
	var shape: String
	var upper: Variant=plan.get("upper")
	var open_site: bool=plan.get("rooms",[]).is_empty()
	var special_roof: bool=plan.get("build","wall")=="tower" or plan.get("roofForm","") in ["battlement","none"]
	match age:
		1:
			if kind == "house":
				make_aegean_house(plan)
			else:
				BronzePlans.apply(plan, kind)
			return
		2:
			IronPlans.apply(plan, kind)
			return
		3:
			var longhouse:=kind in COUNTRYSIDE+MILITARY+["hall"] and not plan.get("pier") is Dictionary
			wall="norseTimber" if longhouse else "medievalMasonry" if kind in DEFENSE+["chapel","monastery"] else "medievalLime"
			roof="norseShingle" if longhouse else "slate"
			shape="norse" if longhouse else "gable"
			if kind in ["house","hall","barracks","stable","farm"] and longhouse:
				make_longhouse(plan,kind)
				upper=null
			elif longhouse:
				plan["roofHeight"]=118
			elif kind=="chapel":
				plan["roofHeight"]=150
		4:
			var maritime:=kind in COAST
			wall="navalPlank" if maritime else "portBrick" if kind in DEFENSE+MILITARY+INDUSTRY+["market","printer"] else "romanTravertine" if kind in CIVIC else "lappedPine"
			roof="norseShingle" if maritime else "slate"
			shape="pediment" if kind in ["hall","academy","guildhall","university","public_school"] else "gable" if maritime or kind in MILITARY else "hip"
			if shape=="pediment" and not special_roof:
				plan["porch"]="front"
				plan["columns"]="doric"
				plan["base"]="steps"
			if kind in CIVIC+["house","inn","barracks"]:
				frontage(plan,["double","sash"])
			elif maritime:
				frontage(plan,["double","shutter"])
		5:
			var industrial:=kind in INDUSTRY
			wall="millBrick" if industrial or kind in CIVIC+["house","inn"] else "sootBrick" if kind in DEFENSE+MILITARY else "lappedPine"
			roof="corrugation" if industrial or kind in MILITARY else "slate"
			shape="sawtooth" if kind in ["steelworks","engineworks","refinery","powerplant","autofactory","electronics_factory","master_workshop"] else "gable"
			if kind in ["barracks","crossbow_range","powdermill"]:
				shape="barrelRoof"
				roof="corrugation"
			if industrial or kind in CIVIC:
				frontage(plan,["double","factoryWindow"])
			elif kind=="house":
				frontage(plan,["","sash"])
		_:
			wall="darkCladding" if kind in INDUSTRY+COAST else "boardConcrete"
			roof="membrane"
			shape="roofTerrace"
			if kind in ["house","inn","market"]:
				wall="modernCedar"
			if kind in INDUSTRY+COAST+CIVIC+["house","inn","market","barracks"]:
				frontage(plan,["double","pictureWindow" if kind in ["market","laboratory","university","high_school","public_school","polytechnic","infirmary"] else "glazed"])
	plan["wallStyle"]=wall
	if not special_roof and not open_site:
		plan["roofMat"]=roof
		plan["roofForm"]=shape
	if age>=4 and shape not in ["flat","pediment"]:
		plan["porch"]="none"
	if upper is Dictionary:
		upper["wallStyle"]="boardConcrete" if age==6 else wall
		upper["roofMat"]=roof
		upper["roofForm"]=shape
		upper["porch"]="none"
		upper["base"]="none"
		if age>=4:
			frontage(upper,["","glazed" if age==6 else "sash"])
	# Keep modern additions and historic wall finishes distinct from the
	# textures found in the old blueprints.
	if kind=="house":
		match age:
			4: make_renaissance_house(plan)
			5: make_industrial_house(plan)
			6: make_modern_house(plan)
	add_architecture(plan,kind,age)
	decorate_workplace(plan,kind,age)

static func make_longhouse(plan: Dictionary,kind: String) -> void:
	Aside.breathe()
	var wide:=kind in ["hall","barracks"]
	var left:=185.0 if wide else 218.0
	var right:=775.0 if wide else 742.0
	var top:=165.0 if wide else 180.0
	var bottom:=458.0 if wide else 443.0
	plan["rooms"]=[room(left,top,right,bottom)]
	plan["inner"]=[]
	plan["openings"]=[opening("door",480,bottom,"double"),opening("door",right,(top+bottom)/2.0,"plank")]
	plan["yard"]=[point(left-60,top-53),point(right+60,top-53),point(right+60,bottom+70),point(left-60,bottom+70)]
	plan["wallRuns"]=[]
	plan["wallFinishes"]=[]
	plan["base"]="none"
	plan["porch"]="none"
	plan["wallScale"]=110 if wide else 103
	plan["roofHeight"]=132 if wide else 120
	plan.erase("upper")
	plan.erase("courtyardStyle")
	plan["items"]=[item("norseHearth",479,(top+bottom)/2.0),item("norseSleepingBench",350,top+48),
		item("norseSleepingBench",609,top+48),item("bench",left+80,bottom-78),item("chest",right-84,bottom-73)]
	if kind in ["farm","stable"]:
		plan["items"].append(item("trough",right-75,top+55))
	elif kind in ["house","hall"]:
		plan["items"].append(item("norseLoom",480,top+39))

static func set_house(plan: Dictionary, rooms: Array, entrances: Array, yard: Array, things: Array) -> void:
	Aside.breathe()
	plan["rooms"]=rooms
	plan["inner"]=[]
	plan["openings"]=entrances
	plan["yard"]=yard
	plan["items"]=things
	plan["fences"]=[]
	plan["wallRuns"]=[]
	plan["wallFinishes"]=[]
	plan["porch"]="none"
	plan.erase("upper")
	plan.erase("courtyardStyle")
	plan.erase("bronzePrestige")

static func make_aegean_house(plan: Dictionary) -> void:
	Aside.breathe()
	var store:=room(590,157,744,369)
	store.heightFactor=0.72
	var passage:=opening("door",590,265,"plank")
	passage.group="inner"
	set_house(plan,[room(216,125,590,411),store],
		[opening("door",443,411,"timberLintel"),opening("window",295,411,"hole"),
		opening("window",665,369,"hole"),opening("window",216,230,"hole"),passage],
		[point(180,104),point(786,104),point(786,558),point(180,558)],
		[item("bed",312,179),item("fire",469,216),item("periodHearthKit",530,171),
		item("basket",687,210),item("jar",657,306),
		item("saddleQuern",621,415),item("householdJar",678,408),item("householdJar",728,425)])
	plan.inner=[{"a":point(590,157),"b":point(590,369)}]
	plan.fences=[
		{"kind":"stoneLine","a":point(197,412),"b":point(197,540)},
		{"kind":"stoneLine","a":point(197,540),"b":point(389,540)},
		{"kind":"stoneLine","a":point(497,540),"b":point(769,540)},
		{"kind":"stoneLine","a":point(769,540),"b":point(769,369)}]
	plan.wallStyle="aegeanPlaster"
	plan.wallScale=155
	plan.roofForm="earthenShed"
	plan.roofMat="earth"
	plan.base="plinth"
	plan.columns="post"
	plan.periodOrnament="aegeanHousehold"

static func make_renaissance_house(plan: Dictionary) -> void:
	Aside.breathe()
	# Narrow street front, arched entry and an offset passage through the
	# screen between the main room and the rear sleeping chamber.
	set_house(plan,[room(261,81,699,473)],
		[opening("door",587,473,"arched"),opening("window",351,473,"lattice"),opening("window",455,473,"lattice"),
		opening("window",261,209,"lattice"),opening("window",699,366,"lattice"),
		opening("window",363,81,"lattice"),opening("window",574,81,"lattice")],
		[point(183,40),point(775,40),point(775,577),point(183,577)],
		[item("bed",354,177),item("table",461,375),item("hearthStove",327,340),item("bench",353,530),
		item("barrel",680,524),item("desk",595,165)])
	plan["inner"]=[{"a":point(261,277),"b":point(516,277)},{"a":point(633,277),"b":point(699,277)}]
	plan["wallStyle"]="portBrick"
	plan["roofForm"]="gable"
	plan["roofMat"]="slate"
	plan["roofHeight"]=124
	plan["wallScale"]=129

static func make_industrial_house(plan: Dictionary) -> void:
	Aside.breathe()
	set_house(plan,[room(210,129,750,431)],
		[opening("door",292,431,"plank"),opening("window",403,431,"sash"),opening("window",561,431,"sash"),
		opening("door",667,431,"plank"),opening("window",318,129,"sash"),opening("window",544,129,"sash"),
		opening("window",750,301,"sash")],
		[point(151,59),point(804,59),point(804,507),point(151,507)],
		[item("hearthStove",407,213),item("hearthStove",644,215),item("bed",290,231),item("table",579,320),
		item("bench",503,491),item("workerChimney",644,158),item("workerChimney",407,158)])
	plan["inner"]=[{"a":point(487,129),"b":point(487,431)}]
	plan["wallStyle"]="millBrick"
	plan["roofMat"]="slate"
	plan["roofForm"]="gable"
	plan["roofHeight"]=129
	plan["wallScale"]=139

static func make_modern_house(plan: Dictionary) -> void:
	Aside.breathe()
	set_house(plan,[room(205,156,501,444),room(501,156,754,359)],
		[opening("door",419,444,"plank"),opening("window",308,444,"pictureWindow"),opening("window",205,290,"glazed"),
		opening("window",617,359,"pictureWindow"),opening("window",754,252,"glazed"),
		opening("door",615,156,"double")],
		[point(142,87),point(817,87),point(817,537),point(142,537)],
		[item("bed",306,242),item("table",410,317),item("desk",658,239),item("bench",644,409),item("modernPlanter",751,427)])
	plan["wallStyle"]="boardConcrete"
	plan["roofForm"]="roofTerrace"
	plan["roofMat"]="membrane"
	plan["wallScale"]=129
	plan["wallFinishes"]=[
		{"group":"outer","a":point(205,444),"b":point(501,444),"finish":"modernCedar"}
	]

static func add_architecture(plan: Dictionary,kind: String,age: int) -> void:
	Aside.breathe()
	# Additional ornaments do not replace the designer's interactive items.
	# They are placed from the edited plan by HousePeriodDetails.
	if age==3 and kind in COUNTRYSIDE+MILITARY+["hall"]:
		plan["periodOrnament"]="norse"
	elif age==3 and kind in ["chapel","monastery"]:
		plan["items"].append(item("medievalBelfry",335,244))
	elif age==4 and kind in COAST:
		plan["periodOrnament"]="dock"
		if kind in ["harbor","warehouse"]:
			var cargo: Array=[]
			for entry in plan["items"]:
				if str(entry.get("type","")).begins_with("bronze"):
					if entry.type in ["bronzeCargo","bronzeNet"]:
						cargo.append({"type":"crate" if entry.type=="bronzeCargo" else "net","point":entry.point})
				else:
					cargo.append(entry)
			plan["items"]=cargo
			plan["items"].append(item("dockCrane",609,514) if kind=="warehouse" else item("dockCrane",681,458))
			plan["items"].append(item("barrel",681,519))
	elif age==4 and kind in ["inn","barracks","stable","hall"]:
		plan["periodOrnament"]="veranda"
	elif age==4 and kind in ["academy","guildhall","university","public_school"]:
		plan["items"].append(item("civicClock",480,275))
	elif age==5 and kind in MILITARY+DEFENSE:
		plan["periodOrnament"]="camp"
		if kind in ["barracks","archery","crossbow_range"]:
			plan["items"].append(item("canvasShelter",102,325) if kind=="barracks" else item("canvasShelter",520,392))
	elif age==5 and kind in INDUSTRY:
		plan["periodOrnament"]="factory"
		if kind=="railstation":
			plan["items"].append(item("civicClock",480,295))
	elif age==6 and kind in CIVIC+INDUSTRY+["house","market","inn","barracks"]:
		plan["periodOrnament"]="modern"
		plan["items"]=plan.get("items",[]).filter(func(entry):return entry.get("type","")!="factoryChimney" or kind in ["powerplant","steelworks","refinery"])


static func scaled_location(plan: Dictionary,kind: String,u: float,v: float) -> Dictionary:
	Aside.breathe()
	for floor in plan.get("rooms",[]):
		if floor.get("type","")=="rect":
			var a:=Plan.point(floor.a)
			var b:=Plan.point(floor.b)
			return item(kind,lerpf(a.x,b.x,u),lerpf(a.y,b.y,v))
		var outline:=Plan.room_polygon(floor)
		if outline.size()>0:
			var center:=Vector2.ZERO
			for vertex in outline:center+=vertex
			center/=outline.size()
			return item(kind,center.x+0.8,center.y-35.0)
	return item(kind,490,318)

static func decorate_workplace(plan: Dictionary,kind: String,age: int) -> void:
	Aside.breathe()
	if age>=5 and kind in EXTRACTION:
		for entry in plan["items"]:
			if entry.type=="canopy":
				entry.type="siteShelter"
			elif age==6 and entry.type=="cart":
				entry.type="wheelLoader"
	if age==3 and kind in ["weaver","silk_weaver"]:
		plan["items"].append(scaled_location(plan,"norseLoom",0.76,0.30))
	elif age==4 and kind in ["harbor","warehouse","trade_yard"]:
		if kind=="warehouse":
			plan["items"].append(scaled_location(plan,"navalBales",0.52,0.62))
			plan["items"].append(scaled_location(plan,"navalBales",0.26,0.48))
		else:
			plan["items"].append(item("navalBales",810,273) if kind=="trade_yard" else item("navalBales",670,404))
	elif age==5 and kind=="engineworks":
		# The steam engine and its drive occupy the centre bay. Leave the
		# side entrance clear instead of adding a second generic drive.
		frontage(plan,["loadingDoor",""])
	elif age==5 and kind in ["steelworks","powerplant","master_workshop","refinery","autofactory","electronics_factory"]:
		plan["items"].append(scaled_location(plan,"factoryLathe",0.49,0.38))
		plan["items"].append(scaled_location(plan,"factorySwitchboard",0.17,0.50))
		plan["items"].append(scaled_location(plan,"factoryDrive",0.77,0.35))
		frontage(plan,["loadingDoor",""])
	elif age==6:
		if kind in ["laboratory","polytechnic","infirmary","public_school","high_school","research"]:
			var replaced:=["bench","table","desk","chest","workbench","shelf","jar"]
			plan["items"]=plan.get("items",[]).filter(func(entry):return entry.get("type","") not in replaced)
			plan["items"].append(scaled_location(plan,"labStation",0.72,0.44))
			plan["items"].append(scaled_location(plan,"labStation",0.48,0.70))
			plan["items"].append(scaled_location(plan,"labCabinet",0.22,0.20))
		if kind in ["warehouse","autofactory","airfield","harbor","electronics_factory","refinery"]:
			plan["items"].append(scaled_location(plan,"loadingPallet",0.77,0.48))
			frontage(plan,["loadingDoor",""])
		if kind=="airfield":
			plan["items"].append(item("airfieldPlane",796,325))
		if kind=="powerplant":
			plan["items"]=plan["items"].filter(func(entry):return entry.type not in ["furnace","wheelParts","coalPile"])
			plan["items"].append(item("substation",775,468))
		if kind=="refinery":
			plan["items"]=plan["items"].filter(func(entry):return entry.type not in ["furnace","storageTank"])
			plan["items"].append(item("processVessels",785,349))
