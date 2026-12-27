class_name EconomyRules
extends RefCounted
const Water=preload("res://scripts/water_supply.gd")
const Aside=preload("res://scripts/aside.gd")
const Compute=preload("res://scripts/economy_compute.gd")
const DATA := preload("res://data/economy.json")
const Walls=preload("res://scripts/wall_draw.gd")
const Availability = preload("res://scripts/era_availability.gd")
const Society=preload("res://scripts/town_society.gd")
const Access=preload("res://scripts/market_access.gd")
const Taxes=preload("res://scripts/trade_policy.gd")
const Needs = preload("res://scripts/city_needs.gd")

static func tempo_factor(state: Dictionary) -> float:
	return float({"fast":0.7,"normal":1.0,"epic":1.5}.get(state.get("tempo","normal"),1.0))

static func can_afford(resources: Dictionary, cost: Dictionary) -> bool:
	Aside.breathe()
	var available := resources.duplicate()
	for key in cost:
		if key == "bread": continue
		if float(available.get(key,0.0)) < float(cost[key]): return false
		available[key] -= cost[key]
	if not cost.has("bread") or float(cost.bread) == 0.0: return true
	var food := 0.0
	for key in DATA.data.food_nutrition:
		food += maxf(0.0,float(available.get(key,0.0))) * float(DATA.data.food_nutrition[key])
	return food >= float(cost.bread)

static func take_food(stock: Dictionary, meals: float) -> float:
	Aside.breathe()
	var need := maxf(0.0,meals)
	var served := 0.0
	var keys: Array = DATA.data.food_keys.duplicate()
	# Original JavaScript sort is stable for stocks of equal size.
	var order := {}
	for i in keys.size(): order[keys[i]] = i
	keys.sort_custom(func(a,b):
		var x: float = stock.get(a,0.0)
		var y: float = stock.get(b,0.0)
		return order[a] < order[b] if x == y else x > y)
	for key in keys:
		if need <= 0.0000001: break
		var nutrition: float = DATA.data.food_nutrition[key]
		var available := maxf(0.0,float(stock.get(key,0.0)))
		var units := minf(available,need/nutrition)
		stock[key] = maxf(0.0,available-units)
		served += units*nutrition
		need -= units*nutrition
	return served

static func spend_resources(stock: Dictionary, cost: Dictionary) -> void:
	for key in cost:
		if key != "bread": stock[key] = float(stock.get(key,0.0))-float(cost[key])
	if cost.has("bread") and float(cost.bread) != 0: take_food(stock,float(cost.bread))

static func storage_limit(buildings: Array, key: String) -> float:
	return storage_limit_for_counts(storage_counts(buildings), key)

static func storage_counts(buildings: Array) -> Dictionary:
	var counts := {}
	for b in buildings:
		if b.get("ready",false) and float(b.get("hp",0)) > 0 and not b.get("virtual",false) and b.get("type","") in ["hall","well","cellar","pottery_kiln","warehouse"]:
			counts[b.type] = float(counts.get(b.type,0))+float(b.get("fixtureOutput",1.))
	return counts

static func storage_limit_for_counts(counts: Dictionary, key: String) -> float:
	var halls := float(counts.get("hall",1.))
	if key == "gold": return INF
	if key == "power": return 100.0
	if key == "water": return 100.0*halls+80.0*float(counts.get("well",0))
	if key in DATA.data.food_keys: return 100.0*halls+200.0*float(counts.get("cellar",0))+60.0*float(counts.get("pottery_kiln",0))
	if key in DATA.data.material_keys: return 240.0*halls+300.0*float(counts.get("warehouse",0))
	return INF

# Shift towns need fifteen hourly meals from closing to opening plus
# the first deliveries. The cellar stores sacks, not meal equivalents.
const Shifts=preload("res://scripts/resident_shifts.gd")
const SHIFT_LENGTH:=Shifts.CLOSE-Shifts.MORNING
const NIGHT_MEALS:=(Shifts.DAY-SHIFT_LENGTH)/60.+1.
const MEAL:=preload("res://scripts/food_rations.gd").PER_RESIDENT_MINUTE

static func reserve_hours(city:Dictionary,now:float)->float:
	if not city.get("residentLife",{}).has("workPhases"):return 0.
	var since_open:=fposmod(now,Shifts.DAY)
	if since_open>=SHIFT_LENGTH:return (Shifts.DAY-since_open)/60.+1.
	return lerpf(4.,NIGHT_MEALS,since_open/SHIFT_LENGTH)

static func food_production_allowed(stock: Dictionary,cargo: Array,key: String,rate: float,cap: float,input: Dictionary={}) -> bool:
	Aside.breathe()
	if not is_finite(cap):return true
	var pending:=0.0;var output_pending:=0.0
	for c in cargo:
		if c.key in DATA.data.food_keys:pending+=float(c.amount)
		if c.key==key:output_pending+=float(c.amount)
	var used:=pending+food_storage_total(stock)
	var output_stock:=float(stock.get(key,0))+output_pending
	var raw_share:=0.75 if key=="grain" else (0.42 if key=="flour" else 1.0)
	if output_stock+rate>cap*raw_share+0.0000001:return false
	var reclaim:=0.0
	for ingredient in input:
		if ingredient in DATA.data.food_keys:reclaim+=float(input[ingredient])
	return used-reclaim+rate<=cap+0.0000001

# Storage holds physical goods, not their calorie equivalents. Nutrition is
# intentionally separate: a sack of coffee still occupies a full storage unit.
static func food_storage_total(stock:Dictionary)->float:
	var total:=0.0
	for key in DATA.data.food_keys:total+=maxf(0,float(stock.get(key,0)))
	return total

static func realm() -> Dictionary:
	return {"resources":DATA.data.start.duplicate(true),"pop":3,"tech":0,"aiClock":0,"log":[]}

static func initial_state(seed: int, map_type := "continents", team_count := 4) -> Dictionary:
	var realms: Array = []
	for team in team_count: realms.append(realm())
	return {"economyVersion":2,"time":0,"realms":realms,"resources":DATA.data.start.duplicate(true),"pop":3,"tech":0,"settlers":[{"team":0,"x":-8,"z":0,"target":null,"founded":false},{"team":1,"x":-8,"z":0,"target":null,"founded":false}],"buildings":[],"units":[],"cargo":[],"ended":false,"world":{"seed":seed,"type":map_type}}

static func ready(state: Dictionary, team: int, type: String) -> bool:
	for b in state.buildings:
		if b.team == team and Availability.supplies_building(b.type,type) and b.get("ready",false) and float(b.get("hp",0))>0: return true
	return false

# A working exchange in an established settlement supplies the same
# passing customers as a market. The normal era, price and crew still apply.
static func hospitality_market(state:Dictionary,team:int)->bool:
	var homes:=0
	var exchange:=false
	for building in state.buildings:
		if int(building.team)!=team or building.get("virtual",false) or not building.get("ready",false) or building.get("disabled",false) or float(building.get("hp",0))<=0.:continue
		if building.type=="house":homes+=1
		elif building.type=="trading_post" and not building.get("shopClosed",false):exchange=true
	return homes>=3 and exchange

static func requirement(state: Dictionary, team: int, type: String, imported_stone:=false) -> String:
	var definitions: Dictionary = DATA.data.buildings
	var missing: Array[String] = []
	for id in definitions.get(type,{}).get("requires",[]):
		if imported_stone and id=="quarry":continue
		if ready(state,team,id):continue
		if id=="market" and type in ["taberna","inn"] and hospitality_market(state,team):continue
		missing.append(definitions[id].name)
	return "Needs: "+", ".join(missing) if not missing.is_empty() else ""

static func build_rule(state: Dictionary, team: int, type: String, at: Vector2, passable: Callable, can_build: Callable = Callable(), unlimited_range := false, cost_override: Dictionary = {}, site_angle: Variant = null) -> Dictionary:
	Aside.breathe()
	var definitions: Dictionary = DATA.data.buildings
	if not definitions.has(type) or type == "hall": return {"error":"This building cannot be built."}
	var locked := requirement(state,team,type)
	if not locked.is_empty(): return {"error":locked}
	var cost: Dictionary = cost_override if not cost_override.is_empty() else definitions[type].cost
	if not can_afford(state.realms[team].resources,cost): return {"error":"Not enough building materials."}
	var unfinished := 0
	for b in state.buildings:
		if b.team == team and not b.get("ready",false): unfinished += 1
	if unfinished >= 12: return {"error":"The build queue is full (12)."}
	if not passable.call(at.x,at.y,team): return {"error":"You can build only on dry land."}
	for b in state.buildings:
		if b.team != team or b.get("virtual",false) or float(b.get("hp",0)) <= 0: continue
		if b.type=="dock" and (b.get("cargoYard",false) or b.get("portJob",{}).get("task","")=="yard"):
			var yard:=Vector2(b.x,b.z)+Vector2(-6.1,2.5).rotated(-float(b.get("shoreAngle",0)))
			if yard.distance_to(at)<9.:return {"error":"Another building is too close."}
		if Walls.shares_wall({"type":type,"x":at.x,"z":at.y,"team":team},b):continue
		if preload("res://scripts/waterfront.gd").shares({"type":type},b):continue
		if site_angle!=null and type in Walls.Profile.GATES and Walls.gate_joins_flank({"type":type,"x":at.x,"z":at.y,"team":team,"wallAngleV175":site_angle},b):continue
		if type == "market" or b.type == "market":
			var x_size := (11.0 if type == "market" else 5.0)+(11.0 if b.type == "market" else 5.0)+1.5
			var z_size := (10.2 if type == "market" else 5.0)+(10.2 if b.type == "market" else 5.0)+1.5
			if absf(b.x-at.x)<x_size and absf(b.z-at.y)<z_size: return {"error":"Another building is too close."}
		elif sqrt(pow(float(b.x)-at.x,2)+pow(float(b.z)-at.y,2)) < 5:
			return {"error":"Another building is too close."}
	var links: Array = []
	for i in state.buildings.size():
		var b: Dictionary = state.buildings[i]
		var d := sqrt(pow(float(b.x)-at.x,2)+pow(float(b.z)-at.y,2))
		if b.team == team and b.get("ready",false) and (unlimited_range or d <= 13): links.append({"index":i,"distance":d})
	links.sort_custom(func(a,b): return a.index < b.index if a.distance == b.distance else a.distance < b.distance)
	if can_build.is_valid() and not can_build.call(at.x,at.y,type,team): return {"error":"Access to the building site or deposit is blocked."}
	if not links.is_empty(): return {"parent":links[0].index}
	return {"error":"No road link to one of your finished buildings (up to 13 steps)."}

static func place_building(state: Dictionary, team: int, type: String, at: Vector2, passable: Callable, can_build: Callable = Callable(), unlimited_range := false, cost_override: Dictionary = {}, site_angle: Variant = null) -> Dictionary:
	Aside.breathe()
	var check := build_rule(state,team,type,at,passable,can_build,unlimited_range,cost_override,site_angle)
	if check.has("error"): return check
	var definition: Dictionary = DATA.data.buildings[type]
	var stock: Dictionary = state.realms[team].resources
	var cost: Dictionary = cost_override if not cost_override.is_empty() else definition.cost
	var reservation: Dictionary = cost.duplicate()
	if cost.has("bread"):
		var original := stock.duplicate()
		spend_resources(stock, cost)
		# A meal cost can reserve several different foods. Refund the supplies actually used.
		reservation.erase("bread")
		for key in DATA.data.food_keys:
			var consumed := float(original.get(key, 0.0)) - float(stock.get(key, 0.0))
			if consumed > 0.0:reservation[key] = consumed
	else:
		spend_resources(stock, cost)
	var total := 0.0
	# Gold pays the masters on the spot. Only goods are carted to the site.
	for key in cost:
		if key!="gold":total += float(cost[key])
	var building := {"type":type,"x":at.x,"z":at.y,"team":team,"hp":350,"ready":false,"progress":0,"parent":check.parent,"timer":0,"materialsRemaining":total,"materialsTotal":total,"constructionReservation":reservation}
	state.buildings.append(building)
	var logs: Array = state.realms[team].log
	logs.append({"time":floori(state.time),"text":"Construction: "+definition.name})
	if logs.size()>80: logs.pop_front()
	return {"building":building}

static func housing_capacity(buildings: Array) -> float:
	var capacity := 4.0
	for b in buildings:
		if b.type == "house" and b.get("ready",false) and float(b.get("hp",0)) > 0 and not b.get("virtual",false):
			capacity += house_capacity(b)
	return capacity

static func house_capacity(building:Dictionary)->float:
	return preload("res://scripts/property_fittings.gd").house_capacity(building)

# Consumption, resident homes and shoppers all use the same occupancy order.
# Temporary camp residents also eat; exceeding housing never creates free food.
static func household_occupancy(buildings:Array,pop:float)->Array:
	Aside.breathe()
	var hall:Dictionary={};var houses:=[]
	for b:Dictionary in buildings:
		if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		if b.type=="hall" and hall.is_empty():hall=b
		elif b.type=="house":houses.append(b)
	var result:=[];var left:=maxf(0,pop);var initial:=minf(left,4.)
	if initial>0:result.append({"building":hall,"occupants":initial,"kind":"hall"});left-=initial
	# Reserve the first household at each working village before filling
	# spare beds in the core. Keep a single occupancy record per building.
	var groups:={}
	for b:Dictionary in houses:
		if b.has("hamletKey") and not groups.has(b.hamletKey):groups[b.hamletKey]=b
	var booked:={}
	if not groups.is_empty():
		for b:Dictionary in groups.values():
			if left<2.:break
			var beds:=minf(2.,house_capacity(b))
			if beds<=0.:continue
			booked[b.hamletKey]={"building":b,"occupants":beds,"kind":"house"}
			result.append(booked[b.hamletKey])
			left-=beds
	for b:Dictionary in houses:
		if left<=0:break
		var booking:Dictionary=booked.get(b.get("hamletKey",""),{})
		if not booking.is_empty() and is_same(booking.building,b):
			var extra:=minf(left,house_capacity(b)-float(booking.occupants))
			booking.occupants+=extra
			left-=extra
			continue
		var count:=minf(left,house_capacity(b))
		if count<=0:continue
		result.append({"building":b,"occupants":count,"kind":"house"});left-=count
	if left>0:result.append({"building":{},"occupants":left,"kind":"unhoused"})
	return result

static func worker_efficiency(assigned: float, need: float) -> float:
	return clampf(assigned/need,0,1) if need>0 else 1.0

# First row holds city totals, subsequent rows are the occupied homes in
# consumption order. Fractional populations and custom rates retain precision.
static func demand(households:Array, pop:float, ration:float, tax:float)->PackedInt32Array:
	Aside.breathe()
	var food:=roundi(MEAL*100)
	var water:=roundi(ration*100)
	var levy:=roundi(tax*1000)
	if pop<0 or pop>1000000 or pop!=int(pop) or absf(water*.01-ration)>1e-10 or absf(levy*.001-tax)>1e-10 or absi(water)>1000:
		return PackedInt32Array()
	var data:=PackedInt32Array([food,water,levy,int(pop)])
	for home:Dictionary in households:
		if home.occupants!=int(home.occupants):return PackedInt32Array()
		data.append(int(home.occupants))
	var result:=Compute.run(Compute.HOUSEHOLDS,data,households.size()+1)
	if not result.is_empty():return result
	result.resize((households.size()+1)*4)
	for i in households.size()+1:
		for j in 3:result[4*i+j]=data[3+i]*data[j]
	return result

static func consume_households(city: Dictionary, realm: Dictionary, buildings: Array, near_water: bool, households:Array=[], needs:=PackedInt32Array()) -> bool:
	Aside.breathe()
	var well := false
	for b in buildings:
		if b.type == "well" and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("virtual",false) and not b.get("disabled",false): well = true
	var pop: float = realm.pop
	var ration:=float(realm.get("waterPerPerson",.45))
	var water_need:=pop*ration if needs.is_empty() else needs[1]/100.
	city.waterFetchV267 = false
	city.waterFetchFarV280 = false
	if households.is_empty():households=household_occupancy(buildings,pop)
	var held_water:=0.
	for home:Dictionary in households:
		held_water+=minf(float(home.building.get("waterHeld",0)),float(home.occupants)*ration)
	var lack:=maxf(0.,water_need-held_water-float(realm.resources.get("water",0)))
	if lack>.00001:
		# A family can draw a bucket even when the professional carrier is at home.
		# Only this meal's shortfall is fetched; it cannot create saleable stock.
		realm.resources.water=float(realm.resources.get("water",0))+lack
		city.waterFetchV267=true;city.waterFetchFarV280=not well and not near_water
		city.waterFetchSource="well" if well else "river" if near_water else "spring"
	else:city.erase("waterFetchSource")
	var market:=buildings.any(func(b):return b.type in ["market","trading_post","merchant_house"] and Access.open(b))
	var food_ok:=true;var water_ok:=true
	var row:=0
	for household:Dictionary in households:
		row+=4
		var occupants:float=household.occupants;var home:Dictionary=household.building
		var meal := occupants*MEAL if needs.is_empty() else needs[row]/100.
		var water := occupants*ration if needs.is_empty() else needs[row+1]/100.
		var accounts:Dictionary=city.get("familyAccounts",{})
		var pantry:Dictionary=accounts.get(str(home.get("ownerFamily","")),{}).get("goods",{})
		if not pantry.is_empty():
			meal-=Access.meal(pantry,meal,realm,true)
			meal-=take_food(pantry,meal)
		if market and meal>float(home.get("foodHeld",0)):
			var families:Array=home.get("residentFamilies",[])
			if not families.is_empty():
				var share:=(meal-float(home.get("foodHeld",0)))/families.size()
				for family:String in families:
					meal-=Society.order(city,realm,accounts.get(family,{}),share)
		if not consume_household_item(realm.resources,"bread",meal,home,realm,market):food_ok=false
		if not consume_household_item(realm.resources,"water",water,home):water_ok=false
	realm.foodShortage=not food_ok;realm.waterShortage=not water_ok
	return food_ok and water_ok

static func consume_household_item(stock: Dictionary, key: String, amount: float, house: Dictionary,realm:Dictionary={},market:=false) -> bool:
	Aside.breathe()
	var held_key := "foodHeld" if key == "bread" else "waterHeld"
	var remaining := amount
	if not house.is_empty():
		var held := minf(remaining,float(house.get(held_key,0)))
		house[held_key] = maxf(0,float(house.get(held_key,0))-held)
		remaining -= held
	if key=="bread" and not realm.is_empty():remaining-=Access.meal(stock,remaining,realm,market)
	var used := take_food(stock,remaining) if key == "bread" else minf(remaining,float(stock.get(key,0)))
	if key != "bread": stock[key] = maxf(0,float(stock.get(key,0))-used)
	return remaining-used < 0.0001

static func market_food_growth(buildings: Array, _stock: Dictionary, _pop: float, age: int,realm:Dictionary={}) -> Dictionary:
	Aside.breathe()
	var market := false
	for b in buildings:
		if b.get("type", "") == "market" and b.get("ready", false) and float(b.get("hp", 0)) > 0 and not b.get("disabled", false) and not b.get("virtual", false):
			market = true
			break
	var varieties: Array = []
	if market:varieties=Access.available(realm,"food",age)
	var bonus := 0.05 * varieties.size()
	return {"varieties":varieties, "bonus":bonus, "multiplier":1.0+bonus}

static func prosperous_town_growth(age: int, pop: float, stock: Dictionary, market_varieties: int, housing_free: float) -> float:
	var food:=0.0
	for key in DATA.data.food_nutrition:food+=maxf(0,float(stock.get(key,0)))*float(DATA.data.food_nutrition[key])
	if food < pop*1.6 or float(stock.get("water",0)) < pop*1.1 or housing_free < 1: return 1.0
	return 1.10+(0.10 if market_varieties>=2 else 0.0)+(0.05 if age>=1 and food>=pop*3 else 0.0)

static func demographics_turn(city: Dictionary, economy: Dictionary, buildings: Array, near_water: bool, age := 0, growth_factor := 1.0, water_per_person:=.45,now:float=-1.) -> void:
	Aside.breathe()
	var team: int = city.team
	var realm: Dictionary = economy.realms[team]
	var cap := housing_capacity(buildings)
	var households:=household_occupancy(buildings,realm.pop)
	var tax:=Taxes.rate(city,"household")
	var needs:=demand(households,realm.pop,water_per_person,tax)
	var food_need: float = floor(float(realm.pop)*MEAL*100+0.5)/100.0 if needs.is_empty() else needs[0]/100.
	realm.waterPerPerson=water_per_person
	var water_need:float=float(realm.pop)*water_per_person if needs.is_empty() else needs[1]/100.
	# Keep the old revenue at the default household rate, with an explicit tax base.
	var assessment:=float(realm.pop)*tax if needs.is_empty() else needs[2]/1000.
	Taxes.credit(city,"household",assessment/Taxes.DEFAULTS.household*Society.levy_share(city))
	realm.housingCapacity = cap
	realm.householdNeed = food_need
	realm.foodNeed = food_need
	realm.waterNeed = water_need
	var supplied := consume_households(city,realm,buildings,near_water,households,needs)
	Water.review(city,realm,buildings,near_water,now)
	realm.housingShortage=float(realm.pop)>cap
	realm.needsShortage=not supplied
	if not realm.has("growthProgress"): realm.growthProgress = 0.0
	var growth := market_food_growth(buildings, realm.resources, realm.pop, age,realm)
	var prosperity := prosperous_town_growth(age, realm.pop, realm.resources, growth.varieties.size(), cap-realm.pop)
	realm.marketFoodVarietiesV137 = growth.varieties.size()
	realm.marketFoodBonusV137 = growth.bonus
	for building in buildings:
		if building.type=="inn" and building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("disabled",false) and float(building.get("assigned",0))>=0.5:
			growth_factor*=0.86;break
	# A small settlement welcomes a person every few supplied game minutes.
	# Larger towns grow gradually without the old Bronze Age population surge.
	realm.growthNeed = (1.6+sqrt(maxf(1,float(realm.pop)))*.52)*growth_factor/(maxf(1,growth.multiplier)*maxf(1,prosperity))
	var wellbeing:=Needs.calculate(city,age)
	var happiness_growth:float=wellbeing.get("happiness_growth",1.0)
	var culture_bonus:=preload("res://scripts/city_culture.gd").growth_bonus(city,buildings,supplied,cap-float(realm.pop))
	realm.cultureGrowthV1=culture_bonus
	# Supplied towns with spare homes attract additional settlers. Hunger,
	# overcrowding and distant water still limit the ordinary growth loop.
	if realm.pop>=8 and cap-realm.pop>=2 and float(wellbeing.food_minutes)>=2. and (float(wellbeing.water_minutes)>=1. or (city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false))):
		var appeal:=clampf((float(wellbeing.happiness)-45.)/30.,0.,1.)
		happiness_growth*=1.+1.45*appeal
	happiness_growth*=Water.growth(city)
	if Water.leaves(city) and float(realm.pop)>6.:
		realm.pop-=1.
		realm.log.append({"time":floori(economy.time),"text":"A resident left because of the water shortage"})
	var free_cap:=floorf(cap)-maxi(0,int(city.get("incomingPeople",0)))
	if supplied:
		realm.shortageTurns = 0
		if realm.pop>0 and realm.pop < free_cap:
			var reserves := 1.2 if float(wellbeing.food_minutes)>=10./3. and float(realm.resources.get("water",0))>=realm.pop*1.5 else 1.0
			# A household waiting overnight gets the first available place.
			# Do not credit another full shift while the queue is blocked.
			if realm.growthProgress < realm.growthNeed:
				realm.growthProgress += 2.0*reserves*happiness_growth*(1.+culture_bonus)
			# During the night, invite new residents only when the town can
			# feed them until the morning deliveries. Preserve earned progress.
			var hours:=reserve_hours(city,now) if now>=0. else 0.
			var night:=hours>0. and fposmod(now,Shifts.DAY)>=SHIFT_LENGTH
			var meal_supply:float=float(wellbeing.food_minutes)*realm.pop
			while realm.growthProgress >= realm.growthNeed and realm.pop < free_cap:
				if night and meal_supply<hours*(realm.pop+1.):
					realm.growthProgress=realm.growthNeed
					break
				realm.growthProgress -= realm.growthNeed
				realm.pop += 1
				realm.log.append({"time":floori(economy.time),"text":"A new resident came to the town"})
		else: realm.growthProgress = minf(realm.growthProgress,realm.growthNeed)
	else:
		realm.growthProgress = maxf(0,realm.growthProgress-0.7)
		realm.shortageTurns = int(realm.get("shortageTurns",0))+1
		# A housed family can wait through a missed market or an overnight
		# interruption. Unhoused residents in a hungry town leave sooner.
		var tolerance:=3 if realm.housingShortage else 10
		if realm.shortageTurns >= tolerance:
			realm.shortageTurns = 0
			realm.pop = maxf(minf(3,float(realm.pop)),realm.pop-1)
			realm.log.append({"time":floori(economy.time),"text":"A resident left after a long shortage"})
	if realm.log.size()>80: realm.log.pop_front()
