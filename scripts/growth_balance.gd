class_name GrowthBalance
extends RefCounted

# Only reachable settlements and claimed villages count towards this goal.
# It affects expedition planning, never ownership or fog of war.
const MAX_AI_CITIES := 12

static func frontier_pressure(age:int, covered:int, land:int)->bool:
	return age==2 and land>0 and covered*3<land

# Give the first overland expedition a limited saving window. Wars,
# sieges and prolonged shortages must not stall fortifications indefinitely.
static func preparing_expedition(state:Dictionary,city:Dictionary)->bool:
	var team:=int(city.team)
	var now:=float(state.get("time",0))
	if team<=0 or now<900. or now>=2400. or state.get("singleCityScenarioV176",false) or city.get("besieged",false):return false
	if state.get("ages",[]).size()<=team or int(state.ages[team])!=0 or state.get("research",[]).size()<=team:return false
	if "settlement" not in state.research[team].get("known",[]) or state.get("aiSettlerLastAt",{}).has(str(team)):return false
	if state.get("settlers",[]).any(func(s):return s.team==team):return false
	var towns:=0
	for other:Dictionary in state.get("cities",[]):
		if other.team==team:towns+=1
		elif preload("res://scripts/diplomacy_rules.gd").at_war(state,team,other.team):return false
	return towns==1

static func city_capacity(time: float, age: int, frontier:=false) -> int:
	# Two founding settlements, then allow one more expedition per 15 min.
	var era_limit:=MAX_AI_CITIES if age>=2 and frontier else 2 + maxi(0,age)*3
	return mini(MAX_AI_CITIES, mini(era_limit, 2 + floori(maxf(0., time) / 900.)))

static func settler_policy(time: float, age: int, cities: int, pending: int, population: float, food: float, last_at: float, has_settlement: bool, frontier:=false) -> Dictionary:
	var capacity := city_capacity(time, age, frontier)
	var expeditions := 2 if frontier and age==2 and cities>=4 else 1
	var interval := 480 if cities < 2 else 600
	var surplus := population >= (8 if cities < 2 else 14) and food >= 15. + maxf(10., population)
	var allowed := has_settlement and cities + pending < capacity and pending < expeditions and surplus and time >= interval and time - last_at >= interval
	return {"capacity": capacity, "allow": allowed, "interval": interval}

static func army_capacity(own_cities: int, age: int, at_war := false) -> int:
	var peacetime := 4 if age == 0 else 4 + age * 4 + own_cities * 4
	return mini(44, peacetime + (7 if at_war else 0))

static func knowledge_cost_factor(age: int) -> float:
	return [0.75, 2.8, 3.3, 3.9, 4.4, 5.0, 5.6][clampi(age, 0, 6)]

static func knowledge_city_multiplier(n: int) -> float:
	if n <= 1:
		return 1.0
	return minf(1.8, 1.0 + 0.12 * sqrt(n - 1))
