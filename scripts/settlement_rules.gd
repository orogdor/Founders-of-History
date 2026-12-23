class_name SettlementRules
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const MIN_CITY_DISTANCE := 9

const BuildFeedback = preload("res://scripts/build_feedback.gd")
const RECRUIT_COST := {"wood":45,"stone":20,"bread":15}
const RECRUIT_TERMS := "45 wood, 20 stone and 15 food. The town needs at least 6 residents, 2 of whom leave with the settler."

static func spaced(c:int,r:int,cities:Array)->bool:
	for city:Dictionary in cities:
		if maxi(absi(int(city.c)-c),absi(int(city.r)-r))<MIN_CITY_DISTANCE:return false
	return true

# A recruited household may split off an unused edge of its own county.
# Existing districts (including works in progress), village claims and
# other realms remain protected. The normal city spacing rule still applies.
static func claimed_site(band:Dictionary,key:String,national:Dictionary)->bool:
	var owner:Variant=national.get(key)
	if owner==null:return false
	if not band.has("cargo") or int(owner.team)!=int(band.team) or int(owner.get("id",-1))<0:return true
	if owner.get("districts",{}).has(key):return true
	var pair:=key.split(":")
	return not spaced(int(pair[0]),int(pair[1]),[owner])

# Equivalent to the checks in Civilization.siteRule. The caller supplies the
# authoritative city/territory and local-navigation data for the tile.
const TILE_HALF:=Vector2(112,97)
const EDGE_ROOM:=6
static var hall_sizes:Dictionary={}

static func hall_extent(age:int)->Vector2i:
	if not hall_sizes.has(age):
		var plan:=preload("res://scripts/building_proportions.gd").fresh("hall",age)
		hall_sizes[age]=Vector2i(ceili(float(plan.get("extentX",5.))),ceili(float(plan.get("extentZ",5.))))
	return hall_sizes[age]

static func site_rule(settler: Dictionary, point: Vector2, cities: Array, occupied: bool, territory_owned: bool, passable: Callable, resources: Array, age:=0) -> String:
	Aside.breathe()
	if not settler.get("landed",false) or not settler.get("path",[]).is_empty(): return "First open the settler's detail map."
	if occupied: return "There is already a town on this tile."
	if territory_owned: return "This tile already belongs to the realm."
	if not spaced(int(settler.c),int(settler.r),cities):
		return "There must be at least %d tiles between town centres." % MIN_CITY_DISTANCE
	# Any spot on the tile is as good as another. Only the hall itself, its
	# doorstep and a cart's width of ground have to stay inside the edges.
	var half:=hall_extent(age)
	if absf(point.x)>TILE_HALF.x-half.x-EDGE_ROOM or absf(point.y)>TILE_HALF.y-half.y-EDGE_ROOM: return TranslationServer.translate("The town hall must fit inside this map tile.")
	# Test the occupied terrain cells and the front loading point using
	# the same terrain restrictions as the builders after settlement.
	if not passable.call(point.x,point.y) or not passable.call(point.x,point.y+half.y+1.):
		return TranslationServer.translate("The hall needs level ground and a clear entrance.")
	for dx in range(-half.x,half.x+1):
		for dz in range(-half.y,half.y+2):
			if not passable.call(point.x+dx,point.y+dz):return TranslationServer.translate("The hall needs level ground and a clear entrance.")
	for resource in resources:
		if resource.kind not in ["tree","berry","game","fish"] and not resource.get("removed",false) and absf(resource.x-point.x)<half.x and absf(resource.z-point.y)<half.y:
			return "A town cannot be founded on a stone deposit."
	return ""

# The nearest valid site to the band wins, wherever on the tile it stands.
# The spiral covers the whole tile, including pockets between ridges and
# rivers.
static func hall_site(band:Dictionary,origin:Vector2,cities:Array,passable:Callable,resources:Array,age:=0,usable:=Callable())->Vector2:
	Aside.breathe()
	if site_rule(band,origin.round(),cities,false,false,passable,resources,age).is_empty() and (not usable.is_valid() or usable.call(origin.round())):return origin.round()
	var start:=origin.round().clamp(-TILE_HALF,TILE_HALF)
	for radius in range(4,2*int(TILE_HALF.x)+1,4):
		for z in range(-radius,radius+1,4):
			for x in range(-radius,radius+1,4 if absi(z)==radius else 2*radius):
				var at:=start+Vector2(x,z)
				if absf(at.x)>TILE_HALF.x or absf(at.y)>TILE_HALF.y:continue
				if usable.is_valid() and not usable.call(at):continue
				if site_rule(band,at,cities,false,false,passable,resources,age).is_empty():return at
	return Vector2.INF

const Economy = preload("res://scripts/economy_rules.gd")
const Names = preload("res://scripts/village_names.gd")

static func found_city(state: Dictionary, settler: Dictionary, world: Dictionary) -> Dictionary:
	Aside.breathe()
	if not state.settlers.has(settler): return {"error":"No settler."}
	if settler.get("localTarget") != null: return {"error":"Wait for the settler to arrive."}
	var x := floori(float(settler.get("x",0))+0.5)
	var z := floori(float(settler.get("z",0))+0.5)
	var migration: Dictionary = state.get("migrationV274",{})
	if not migration.is_empty() and not migration.get("done",false) and state.time < migration.get("until",0):
		settler.chosenSiteV274 = {"c":settler.c,"r":settler.r,"x":x,"z":z}
		return {"chosen":true,"message":"Migration: the town site is chosen. The town will be founded here at the start of the Stone Age (%d s)." % maxi(0,ceili(migration.until-state.time))}
	var next_id := -1
	var city_number := 1
	var names: Array = []
	for city in state.cities:
		next_id = maxi(next_id,int(city.id))
		names.append(city.name)
		if city.team == settler.team: city_number += 1
	next_id += 1
	var economy := Economy.initial_state(state.seed,str(state.get("type","continents")),state.get("ages",[0,0,0,0]).size())
	economy.settlers = []
	var team: int = settler.team
	var stock: Dictionary = Economy.DATA.data.start.duplicate(true)
	# The first band arrives partway through the day. Pack one full day
	# of meals for its three founders. Later expeditions keep their cargo.
	stock.merge({"wood":100,"stone":55,"plank":0,"gold":0,"water":40,"bread":44},true)
	if settler.has("cargo"): stock = settler.cargo.duplicate(true)
	economy.realms[team].resources = stock
	# Initial migrating bands contain three people; recruited expeditions
	# bring exactly the people removed from their parent settlement.
	economy.realms[team].pop = maxi(1,int(settler.get("population",3)))
	economy.realms[team].growthProgress = 0
	economy.buildings = [{"type":"hall","x":x,"z":z,"team":team,"hp":1200,"ready":true}]
	var hall_plan:=preload("res://scripts/building_proportions.gd").fresh("hall",int(state.get("ages",[])[team]) if team<state.get("ages",[]).size() else 0)
	if not hall_plan.is_empty():economy.buildings[0].houseDesignV354=hall_plan
	economy.units = []
	economy.cargo = []
	var changed := false
	for resource in world.get("resources",[]):
		if resource.kind in ["tree","berry"] and not resource.get("removed",false) and absf(resource.x-x)<maxf(6.1,float(hall_plan.get("extentX",0.))+1.) and absf(resource.z-z)<maxf(5.5,float(hall_plan.get("extentZ",0.))+1.):
			resource.removed = true
			resource.cleared = true
			resource.amount = 0
			changed = true
	if changed: world.revision = int(world.get("revision",0))+1
	var city := {"id":next_id,"team":team,"c":settler.c,"r":settler.r,"foundedAt":state.time,"name":Names.name_for(int(state.seed),team,city_number,names,state.get("factionNames",[])),"economy":economy,"world":world,"hp":600}
	state.cities.append(city)
	if state.has("tileWorlds"): state.tileWorlds.erase(str(int(settler.c))+":"+str(int(settler.r)))
	state.settlers.erase(settler)
	return {"city":city}

static func recruit_error(state:Dictionary,city:Dictionary)->String:
	var team:=int(city.team)
	if "settlement" not in state.research[team].known:return "The research “%s” is needed." % ResearchRules.translated(str(ResearchRules.DATA.data.techs.settlement.name))
	if float(city.economy.realms[team].pop)<6:return "The town needs at least 6 residents."
	var missing:=BuildFeedback.shortage(city.economy.realms[team].resources,RECRUIT_COST)
	if not missing.is_empty():return "The settler's route is missing "+BuildFeedback.format(missing).to_lower()+"."
	return ""

static func recruit_settler(state: Dictionary,city: Dictionary) -> Dictionary:
	Aside.breathe()
	if city.get("districtOf")!=null:
		var parent: Variant=null
		for candidate in state.get("cities",[]):
			if candidate.id==city.districtOf:parent=candidate;break
		if parent==null:return {"error":"Town not found."}
		return recruit_settler(state,parent)
	var team:=int(city.team)
	var reason:=recruit_error(state,city)
	if not reason.is_empty():return {"error":reason}
	var realm:Dictionary=city.economy.realms[team]
	Economy.spend_resources(realm.resources,RECRUIT_COST)
	realm.pop-=2
	var cargo: Dictionary=Economy.DATA.data.start.duplicate(true)
	cargo.merge({"wood":65,"stone":35,"plank":0,"bread":22,"water":45,"gold":0},true)
	var next:=int(state.nextSettler);state.nextSettler=next+1
	var settler={"id":next,"team":team,"c":city.c,"r":city.r,"x":0,"z":0,"path":[],"landed":false,"localTarget":null,"cargo":cargo,"population":2}
	state.settlers.append(settler)
	return {"settler":settler}

# Civilization.siteSuggestionsV280: candidate ordering and minimum spacing.
static func site_suggestions(state: Dictionary,band: Dictionary,cell_at: Callable,prepare: Callable=Callable(),eligible:Callable=Callable(),freshwater:Callable=Callable()) -> Array:
	Aside.breathe()
	if band.is_empty() or band.get("embarked")!=null:return []
	var choices: Array=[]
	var expansion:bool=state.get("cities",[]).any(func(city):return city.team==band.get("team",0))
	var radius:=16 if expansion else 7
	for dr in range(-radius,radius+1):
		for dc in range(-radius,radius+1):
			var cell: Variant=cell_at.call(int(band.c)+dc,int(band.r)+dr)
			if not cell is Dictionary or cell.is_empty() or not cell.get("land",false) or cell.get("mountain",false) or cell.get("river",false):continue
			if not spaced(int(cell.c),int(cell.r),state.get("cities",[])):continue
			if eligible.is_valid() and not eligible.call(cell):continue
			if prepare.is_valid():prepare.call(cell)
			var water:=0
			for y in range(-2,3):
				for x in range(-2,3):
					var neighbor: Variant=cell_at.call(int(cell.c)+x,int(cell.r)+y)
					if neighbor is Dictionary and (neighbor.get("river",false) or neighbor.get("lake",false) or neighbor.get("lakeOutletV275",false)):
						water=maxi(water,3-maxi(absi(x),absi(y)))
			var fresh:Dictionary=freshwater.call(int(cell.c),int(cell.r)) if not expansion and freshwater.is_valid() else {}
			var deposits: Dictionary=cell.get("deposits",{})
			var score: float=water*9+(8 if deposits.get("wood",false) else 0)+(6 if deposits.get("stone",false) else 0)+(5 if deposits.get("game",false) else 0)+(6 if deposits.get("grain",false) else 0)+(5 if cell.get("coast",false) else 0)-(absi(dc)+absi(dr))*1.2
			# First-town callers explicitly supply walkable freshwater evidence. A
			# nearby coast or a lake across an impassable ridge earns no bonus.
			if not expansion and freshwater.is_valid():
				score+=140.-float(fresh.get("walk",0))*22. if not fresh.is_empty() else 0.
				if str(fresh.get("landscape","")) in ["major_river","forest_edge"]:score+=220.
			choices.append({"c":int(cell.c),"r":int(cell.r),"score":score,"water":not fresh.is_empty() if not expansion and freshwater.is_valid() else water>0,"freshwater":fresh,"order":choices.size()})
	choices.sort_custom(func(a,b):return int(a.order)<int(b.order) if is_equal_approx(float(a.score),float(b.score)) else float(a.score)>float(b.score))
	var picked: Array=[]
	for p in choices:
		var apart:=true
		for q in picked:
			if absi(int(q.c)-int(p.c))+absi(int(q.r)-int(p.r))<4:apart=false;break
		if not apart:continue
		picked.append({"c":p.c,"r":p.r,"score":p.score,"water":p.water,"freshwater":p.freshwater})
		if picked.size()==3:break
	return picked
