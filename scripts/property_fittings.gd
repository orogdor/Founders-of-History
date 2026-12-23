extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Count distinct useful fixtures from both storeys of the actual house plan.
const REST := ["inn","taberna","chapel","monastery","infirmary"]
const SLEEP := ["bed","norseSleepingBench","periodReedMat"]
const TABLE := ["table","periodMeal","desk","trestleTable","writingBureau"]
const SHELF := ["shelf","bookshelf","periodPantry","paintedCoffer","linenPress","scrollPress"]
const SEAT := ["bench","periodSeat","reedStool","panelSettle","diningCouch","springSofa"]
const COMFORT_LEVELS:=6.
const GARDEN := ["periodGarden","vegBed","fruitTree","modernPlanter","dyeBed","arbor","herbTrough"]
const FIREBOX := ["forge","furnace","bronzeHearth","hearthStove","kiln","oven"]
const QUENCH := ["bronzeQuenchTrough","trough","romanBasin"]
const BENCH := ["workbench","sawBench","bronzeToolBench","breadBoard","jewelBench","desk","millstone","quern","loom","workShelter","periodCraft","romanMill"]
const TOOLS := ["tools","anvil","bronzeMoulds","bronzeCrucibleRack","net","bronzeNet","periodHarvest","periodStone","periodTimber","wheelParts","saddleQuern"]
const STORAGE := ["rack","shelf","crate","basket","barrel","stockShelter","ore","manger","grain","periodCargo","periodPantry","storagePithos","egyptianGrainBin","romanTileStack","paintedCoffer","linenPress","jarCradle"]

static func inventory(plan:Dictionary)->Dictionary:
	var counts:Dictionary={}
	for floor_plan:Dictionary in [plan,plan.get("upper",{})]:
		for item:Dictionary in floor_plan.get("items",[]):
			var key:=str(item.get("type",""))
			counts[key]=int(counts.get(key,0))+1
	if not plan.get("fences",[]).is_empty():counts["fence"]=plan.fences.size()
	return counts

static func has_any(counts:Dictionary,types:Array)->bool:
	for key:String in types:
		if counts.has(key):return true
	return false

static func sleeping(building:Dictionary)->bool:
	if building.has("hasSleepingPlace"):return building.hasSleepingPlace
	var custom:Dictionary=building.get("houseDesignV354",{})
	if custom.has("items"):return has_any(inventory(custom),SLEEP)
	return building.get("hasSleepingPlace",true)

static func comfort(counts:Dictionary)->int:
	var score:=0
	for group:Array in [TABLE,SHELF,SEAT,GARDEN,["fence","wovenCarpet","enamelStand"],["periodYardBench","gardenSeat"]]:
		if has_any(counts,group):score+=1
	return score

const MATERIALS:=["ore","coalPile","ingots","logs","stone","grain","fish","gems","flaxRow","claySite"]
const STATIONS:=["shaft","quarrySite","claySite","well","wellSweep","stall","fruitTree","vegBed","crop","grain","kiln","oven","furnace","loom","waterwheel","millstone","target","tower","stoneTower","wellRoof","manger","factoryLathe","labStation","airfieldPlane","substation","processVessels","dockCrane"]

static func functions_for(kind:String,age:=-1)->Array:
	Aside.breathe()
	if kind=="hunter":return [["spears","tools","periodHunt"],["hide","periodDrying","fire"],STORAGE]
	if kind=="fisher":return [["net","bronzeNet","boat"],["fish","periodFish","periodDrying"],STORAGE]
	if kind=="forester":return [["saplings","fruitTree","periodTimber"],["tools","logs","sawBench"],STORAGE]
	if kind=="bridge":return [["bridgeSpan","archGate"],["post","roadStones","signpost"],["logs","stone","tools"]]
	if kind in ["pottery_kiln","perfumery"]:return [FIREBOX,["workbench","periodPottery","bronzeToolBench"],["jar","shelf","stockShelter"]]
	if kind=="printer":return [["desk","workbench"],["scrolls","periodWriting"],["bookshelf","shelf"]]
	if kind=="guildhall":return [TABLE,SEAT,SHELF+["chest","scrolls"]]
	if kind=="tannery":return [["tanningVat","trough"],["hide","rack","periodDrying"],["tools","workbench","bench"]]
	if kind=="tailor":return [["loom","hide","workbench","periodWeaving"],["flaxRow","clothRack","periodDrying","tools","fire"],STORAGE]
	if kind=="taberna" and age==2:return [["romanTaberna","fire","breadBoard"],TABLE+SEAT,STORAGE+["jar"]]
	if kind=="dye_garden" and age==2:return [["dyeBed","vegBed"],TOOLS,STORAGE+["jar"]]
	if kind in ["story_circle","theater"]:
		return [["periodSeat","periodYardBench","bench"],["signpost","post"],["periodWaterStand","jar","basket"]]
	if kind=="warehouse":return [STORAGE,["cart","loadingPallet","bronzeSledge","workbench","dockCrane"],["grain","periodCargo","bronzeCargo","logs","stone","jar","storagePithos"]]
	if kind in ["house","hall","courtyard_house","bronze_noble_house"] or kind in REST:
		return [SLEEP,TABLE,SHELF+SEAT]
	if kind=="smith":return [FIREBOX,QUENCH,["anvil"]]
	if kind in ["study","academy","library","school","university","scriptorium","high_school","public_school","polytechnic","laboratory","observatory"]:
		return [TABLE+["labStation","observatoryDome"],SEAT,SHELF+["periodWriting","scrolls","labCabinet","clayTablet"]]
	if kind in ["market","trading_post","merchant_house","warehouse","trade_yard","dock","harbor","road_depot"]:
		return [["stall","periodMarket","net","workShelter","dockCrane","workbench","desk","signpost","romanTaberna","marketTholos"],STORAGE,["cart","bronzeCargo","periodCargo","boat","bronzeBoat","navalBales","loadingPallet","bronzeNet","fish","aegeanAmphoraRack","jar"]]
	if kind in ["palisade","woodgate","gatehouse","keep","watchtower","stonetower","stonewall","reinforced_wall","archery","barracks","crossbow_range"]:
		return [["ladder","target","tower","stoneTower","periodGuard","spears"],SEAT+["canopy","workShelter","hide"],STORAGE+["chest","logs","stone"]]
	return [BENCH+STATIONS,TOOLS+MATERIALS+["periodHarvest","periodHunt","periodWeaving","periodFish","trough","wheelLoader","labCabinet"],STORAGE+["jar","woodshed"]]

static func clear_entry(plan:Dictionary)->bool:
	Aside.breathe()
	for door:Dictionary in plan.get("openings",[]):
		if door.get("type")!="door" or door.get("group")=="inner":continue
		var at:=Vector2(door.point.x,door.point.y)
		var clear:=true
		for item:Dictionary in plan.get("items",[]):
			if not item.has("point") or item.type in ["romanTaberna","canopy","banner"]:continue
			var dims:Array=preload("res://data/house_editor_catalog.json").data.itemSizes.get(item.type,[20,20])
			var extent:=Vector2(dims[0],dims[1])*.5
			var center:=Vector2(item.point.x,item.point.y)
			if Rect2(center-extent,extent*2.).grow(5.).has_point(at):
				clear=false
				break
		if clear:return true
	return false

# Shell and entrance (3), ground and outdoor amenities (2), and fittings (5).
static func design_points(kind:String,plan:Dictionary,counts:Dictionary,choices:Array)->Array[int]:
	Aside.breathe()
	var open_site:=bool(plan.get("openSite",false))
	var structure:=1
	if not plan.get("rooms",[]).is_empty() or (open_site and plan.get("plot")):structure+=1
	if open_site or clear_entry(plan):structure+=1
	var grounds:=0
	if plan.get("yard") or plan.get("plot"):grounds+=1
	if plan.has("luxuryInlay") or has_any(counts,GARDEN+["fence","periodYardBench","workShelter","stockShelter","periodWaterStand"]):grounds+=1
	var equipment:=0
	# Keep the original fitting score for saved tailor-based tanneries.
	var legacy_tannery:=kind=="tannery" and str(plan.get("id","")).get_slice("@",0)=="tailor"
	for group:Array in functions_for("tailor" if legacy_tannery else kind,int(plan.get("periodStyle",0))):
		if has_any(counts,group):equipment+=1
	var variety:=0
	for option in choices:
		if counts.has(option):variety+=1
	if variety>=3:equipment+=1
	if variety>=6:equipment+=1
	return [structure,grounds,equipment]

static func house_capacity(building:Dictionary)->float:
	if not sleeping(building):return 0.
	if int(building.get("housingUnitsV1",1))>1 and building.get("houseDesignV354",{}).get("upper") is Dictionary:
		return 2.*clampi(int(building.housingUnitsV1),1,2)+(1. if int(building.get("houseUpgradeLevelV218",0))>0 else 0.)
	if building.get("streetHome",false):return 3. if int(building.get("houseUpgradeLevelV218",0))>0 else 2.
	var definition:Dictionary=preload("res://data/economy.json").data.buildings.house
	return float(definition.get("housingUpgraded",6) if int(building.get("houseUpgradeLevelV218",0))>=1 else definition.get("housing",4))
