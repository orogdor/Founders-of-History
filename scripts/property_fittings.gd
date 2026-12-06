extends RefCounted
## Count distinct useful fixtures from both storeys of the actual house plan.
const REST := ["inn","chapel","monastery","infirmary"]
const SLEEP := ["bed","norseSleepingBench","periodReedMat"]
const TABLE := ["table","periodMeal","desk"]
const SHELF := ["shelf","bookshelf","periodPantry"]
const SEAT := ["bench","periodSeat"]
const COMFORT_LEVELS:=6.
const GARDEN := ["periodGarden","vegBed","fruitTree","modernPlanter"]
const FIREBOX := ["forge","furnace","bronzeHearth","hearthStove","kiln","oven"]
const QUENCH := ["bronzeQuenchTrough","trough","romanBasin"]
const BENCH := ["workbench","sawBench","bronzeToolBench","breadBoard","jewelBench","desk","millstone","quern","loom","workShelter","periodCraft"]
const TOOLS := ["tools","anvil","bronzeMoulds","bronzeCrucibleRack","net","bronzeNet","periodHarvest","periodStone","periodTimber","wheelParts","saddleQuern"]
const STORAGE := ["rack","shelf","crate","basket","barrel","stockShelter","ore","manger","grain","periodCargo","periodPantry"]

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
	for group:Array in [TABLE,SHELF,SEAT,GARDEN,["fence"],["periodYardBench"]]:
		if has_any(counts,group):score+=1
	return score

static func output_factor(kind:String,counts:Dictionary)->float:
	if kind=="smith":
		if not has_any(counts,FIREBOX):return 0.
		return .65+(.23 if has_any(counts,QUENCH) else 0.)+(.30 if counts.has("anvil") else 0.)+(.12 if has_any(counts,BENCH) else 0.)+.04*mini(2,maxi(0,int(counts.get("workbench",0))-1))
	var score:=0
	for group:Array in [BENCH,TOOLS,STORAGE]:
		if has_any(counts,group):score+=1
	var benches:=0
	for key:String in BENCH:benches+=int(counts.get(key,0))
	return .90+.10*score+.04*mini(3,maxi(0,benches-1))
