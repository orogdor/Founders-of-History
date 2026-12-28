class_name AIBuildPlanning
extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Economy=preload("res://scripts/economy_rules.gd")
const HouseSites=preload("res://scripts/house_site_plans.gd")
const Era=preload("res://scripts/era_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Availability=preload("res://scripts/era_availability.gd")
const BuildData=preload("res://data/build_rules.json")
const Water=preload("res://scripts/water_supply.gd")
const Works=preload("res://scripts/great_works.gd")
const Growth=preload("res://scripts/ai_growth_policy.gd")
const Rail=preload("res://scripts/rail_investment.gd")
const Regional=preload("res://scripts/regional_architecture.gd")

# The callback reports whether the city's terrain and research permit a type.
static func foundation_needs(state: Dictionary,city: Dictionary,build_rule: Callable) -> Array:
 Aside.breathe()
 var buildings: Array=city.economy.buildings;var team:=int(city.team);var known: Array=state.research[team].known;var age:=int(state.ages[team]);var result: Array=[]
 var has=func(type):return buildings.any(func(b):return b.type==type and float(b.hp)>0 and not b.get("disabled",false))
 var add=func(type):
  if not has.call(type) and Economy.DATA.data.buildings.has(type) and str(build_rule.call(type)).is_empty():result.append(type)
 add.call("well");add.call("lumber")
 var food:=false
 for type in ["hunter","fisher","farm","pasture","bakery"]:
  if has.call(type):food=true;break
 if not food:
  for type in ["hunter","fisher","farm"]:
   if str(build_rule.call(type)).is_empty():result.append(type);break
 add.call("quarry")
 if Growth.needs_masonry(state,city):add.call("mason")
 if Growth.needs_housing(buildings,float(city.economy.realms[team].pop)):
  if age==2 and float(city.economy.realms[team].resources.get("clay",0))<10:add.call("claypit")
  add.call("house")
 if age==1 and float(city.economy.realms[team].pop)>=12 and food:
  add.call("barracks")
  var metal:Dictionary=preload("res://scripts/ai_rural.gd").realm_works(state,team)
  if (has.call("coppermine") and has.call("tinmine")) or (metal.has("coppermine") and metal.has("tinmine") and not metal.has("bronze_foundry")):add.call("bronze_foundry")
 if "woodworking" in known:add.call("saw")
 var study: Variant=Availability.building_successor(state,team,"study")
 if float(city.economy.realms[team].pop)>=6:add.call(study if study!=null else "study")
 if float(city.economy.realms[team].pop)>=12:
  if age>=1 and "literacy" in known:add.call("library")
  if age>=2 and "philosophy" in known:
   var higher:Variant=Availability.building_successor(state,team,"academy")
   add.call(higher if higher!=null else "academy")
 if age>=2 and float(city.economy.realms[team].pop)>=16:
  add.call("mine");add.call("coal")
  if "smelting" in known:add.call("smelter")
 return result

static func reserves_foundation(state: Dictionary,city: Dictionary,type: String,build_rule: Callable) -> bool:
 return reserves_needed_foundation(state,city,type,foundation_needs(state,city,build_rule))

static func reserves_needed_foundation(state: Dictionary,city: Dictionary,type: String,missing: Array,quoted:Dictionary={}) -> bool:
 Aside.breathe()
 var team:=int(city.team);var realm: Dictionary=city.economy.realms[team];var buildings: Array=city.economy.buildings;var stock: Dictionary=realm.resources
 var cost: Dictionary=quoted if not quoted.is_empty() else Economy.DATA.data.buildings.get(type,{}).get("cost",{})
 # Keep the transition stock for research, but never block basic needs,
 # defence or a producer required to remedy the shortage itself.
 # The planner may temporarily mark a discretionary investment as its
 # sole foundation. The steelworks and engine works remain eligible.
 var investment:=type in ["printer","observatory","polytechnic","railstation","laboratory","chocolatier","autofactory","oilwell","refinery","powerplant","airfield"]
 var elective:=type not in missing and type in ["inn","taberna","guildhall","great_fountain","theater","market","trade_yard","merchant_house","master_workshop","triumphal_arch","trading_post"]
 if team>0 and (investment or elective):
  for key in city.get("transitionReserve",{}):
   if float(cost.get(key,0))>0. and float(stock.get(key,0))-float(cost[key])<float(city.transitionReserve[key]):return true
 # A functioning lumber yard can replenish the house reserve before the
 # next workshop order. Never hold up shelter, food, water or the yard itself.
 if team>0 and int(state.ages[team])>=1 and type not in ["house","well","lumber","forester","hunter","fisher","farm","field","pasture","cellar","quarry","claypit"]:
  var timber:=float(cost.get("wood",0))
  if timber>0. and float(stock.get("wood",0))-timber<float(Economy.DATA.data.buildings.house.cost.wood):
   for b:Dictionary in buildings:
    if b.type=="lumber" and b.get("ready",false) and float(b.hp)>0. and not b.get("disabled",false) and not b.get("timberExhausted",false) and float(b.get("assigned",0))>0.:return true
 if missing.is_empty() or type in missing:return false
 var houses:=0;var market:=false;var any_market:=false
 for b in buildings:
  if b.type=="house" and b.get("ready",false) and float(b.hp)>0:houses+=1
  if b.type=="market" and float(b.hp)>0:
   any_market=true
   if b.get("ready",false):market=true
 if type in ["hunter","fisher","farm"] and Needs.food_total(stock)<float(realm.pop)*3:return false
 if type=="cellar" and needs_cellar(city) and "lumber" not in missing and "quarry" not in missing and "house" not in missing:return false
 if type=="well" and float(stock.get("water",0))<float(realm.pop)*2:return false
 if type=="house" and Growth.needs_housing(buildings,float(realm.pop)):return false
 if type in ["mason","barracks"] and int(state.ages[team])>=1 and float(realm.pop)>=11 and houses>=4 and market and Needs.food_total(stock)>=float(realm.pop)*3 and float(stock.get("water",0))>=float(realm.pop)*1.5 and float(stock.get("wood",0))-float(cost.get("wood",0))>=23 and float(stock.get("stone",0))-float(cost.get("stone",0))>=18:return false
 if type=="market" and int(state.ages[team])>=1 and float(realm.pop)>=6 and not any_market and Needs.food_total(stock)>=float(realm.pop)*2.5 and float(stock.get("water",0))>=float(realm.pop)*1.3 and float(stock.get("wood",0))-float(cost.get("wood",0))>=18 and float(stock.get("stone",0))-float(cost.get("stone",0))>=12:return false
 # A missing industrial import must not block an unrelated workshop.
 # Established towns can put daily supply before their next industrial
 # expansion, but still reserve the material for housing and basic jobs.
 var supply:bool=type in Growth.LOCAL_SUPPLY or type in ["market","cellar"]
 var established:bool=houses>=4 and float(realm.pop)>=18 and int(state.ages[team])>=1
 var working_stock:bool=float(stock.get("wood",0))-float(cost.get("wood",0))>=8. and float(stock.get("stone",0))-float(cost.get("stone",0))>=5.
 for need in missing:
  if established and supply and working_stock and (need in ["mine","coal","smelter"] or need in Growth.EDUCATION):continue
  for key in Economy.DATA.data.buildings[need].cost:
   if float(cost.get(key,0))>0. and float(stock.get(key,0))-float(cost[key])<float(Economy.DATA.data.buildings[need].cost[key]):return true
 return false

static func resource_priorities(state: Dictionary,team: int,city: Dictionary) -> Array:
 Aside.breathe()
 var stock: Dictionary=city.economy.realms[team].resources;var pop:=float(city.economy.realms[team].get("pop",3));var age:=int(state.ages[team]);var science: Dictionary=state.research[team]
 var age_wait: Variant=science.get("ageWait");var needs: Dictionary=Era.age_deficit(state,team,str(age_wait.id)) if age_wait is Dictionary else {}
 var targets={"bread":maxf(16,pop*6),"water":maxf(18,pop*5),"wood":65,"stone":40,"plank":30 if age>=1 else 0,"bronze":12 if age>=1 else 0,"weapons":12 if age>=2 else 0,"iron":18 if age>=2 else 0,"coal":12 if age>=2 else 0,"gunpowder":10 if age>=4 else 0,"steel":15 if age>=5 else 0,"machines":12 if age>=5 else 0,"oil":12 if age>=5 else 0,"fuel":10 if age>=5 else 0,"vehicles":4 if age>=6 else 0,"paper":24 if age>=4 else 0}
 if age>=1:targets.clay=12. if age==2 else 6.
 # Mature towns often hold less than five minutes of meals in public
 # storage even when every family has been served. Keep a regular food
 # target, but reserve emergency priority for less than two minutes.
 var emergency:=pop*3.
 if age>=1 and pop>=18. and not city.economy.realms[team].get("foodShortage",false):
  emergency=pop*1.2
 var result: Array=[]
 for resource in targets:
  var target:=float(targets[resource]);var actual:=Era.edible_supply(stock) if resource=="bread" else float(stock.get(resource,0));var shortfall:=maxf(0,target-actual);var age_missing:=float(needs.get(resource,0))
  if shortfall<=0 and age_missing<=0:continue
  # A material the next age is waiting for outranks ordinary development
  # and walls; only an acute food or water emergency comes first.
  var pressure: float=(260 if resource=="bread" and actual<emergency else 0)+(250 if resource=="water" and actual<pop*2 else 0)+(240 if age_missing>0 else 0)+minf(25,20*shortfall/maxf(1,target))
  result.append({"resource":resource,"target":target,"actual":actual,"shortfall":shortfall,"ageMissing":age_missing,"pressure":pressure})
 result.sort_custom(func(a,b):return a.pressure>b.pressure)
 return result

const CHAINS={"wood":["lumber"],"stone":["quarry"],"bread":["hunter","fisher","farm","mill","bakery"],"water":["well"],"grain":["farm"],"plank":["lumber","saw"],"ore":["mine"],"coal":["coal"],"iron":["mine","coal","smelter"],"weapons":["smith"],"paper":["printer"],"saltpeter":["nitrate"],"gunpowder":["nitrate","coal","powdermill"],"steel":["mine","coal","smelter","steelworks"],"machines":["steelworks","engineworks"],"oil":["oilwell"],"fuel":["oilwell","refinery"],"vehicles":["oilwell","refinery","powerplant","autofactory"],"clay":["claypit"],"pottery":["claypit","pottery_kiln"],"cutstone":["quarry","mason"],"copper":["coppermine"],"tin":["tinmine"],"bronze":["coppermine","tinmine","bronze_foundry"],"carts":["cartwright"]}
const DEFENSE=["palisade","woodgate","stonewall","reinforced_wall","gatehouse","watchtower","stonetower"]
const SUPPORTED=["standing_stones","great_fountain","triumphal_arch","civic_watch_house","house","merchant_house","taberna","trading_post","tannery","lumber","quarry","well","hunter","fisher","farm","saw","mill","bakery","warehouse","cellar","forester","claypit","pottery_kiln","mason","coppermine","tinmine","bronze_foundry","cartwright","road_depot","coal","mine","smelter","smith","study","scriptorium","library","academy","barracks","archery","vegetable_garden","orchard","flax_farm","weaver","jeweler","dock","harbor","market","pasture","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory","printer","nitrate","powdermill","steelworks","engineworks","oilwell","refinery","powerplant","autofactory","watermill","windmill","guildhall","master_workshop","armor_workshop","infirmary","trade_yard","inn","railstation","airfield","stable","crossbow_range","siegeworkshop","gem_mine","dairy","spice_garden","coffee_farm","silk_farm","dye_garden","cocoa_farm","rubber_farm","silk_weaver","perfumery","chocolatier","electronics_factory"]
# Direct producers can feed households without waiting for a processing chain.
const PRIMARY_FOOD=["farm","hunter","fisher","vegetable_garden","orchard","pasture"]
const FOOD_WORK=["field","farm","hunter","fisher","vegetable_garden","orchard","pasture","mill","bakery","watermill","windmill"]

static func growth_pressure(city:Dictionary,buildings:Array)->String:
 Aside.breathe()
 var realm:Dictionary=city.economy.realms[int(city.team)]
 var pop:=float(realm.pop)
 var spare:=Economy.housing_capacity(buildings)-pop
 # Require two missed provision cycles and room for at least another family.
 # A momentary empty municipal store need not mean that households went hungry.
 if pop>=6. and spare>=maxf(4.,pop*.1) and realm.get("foodShortage",false) and int(realm.get("shortageTurns",0))>=2:
  return "food"
 if not realm.get("foodShortage",false) and not realm.get("waterShortage",false) and Growth.needs_housing(buildings,pop):
  return "housing"
 return ""

static func active_food_work(buildings:Array,now:float)->bool:
 return buildings.any(func(b):
  return (b.type in FOOD_WORK and not b.get("virtual",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.
   and not b.get("ready",false) and float(b.get("workerLimit",1))>0. and float(b.get("deliveryRetryAfter",0))<=now)
 )

var plan_state: Dictionary
var plan_city: Dictionary
var plan_foundation: Array=[]
var plan_rule: Callable
var plan_excluded: Array
var candidates: Array
var visiting: Dictionary
var pending: int
var pressure: String
var food_in_progress: bool

static func needs_cellar(city:Dictionary,buildings:Array=[])->bool:
 var pop:=float(city.economy.realms[city.team].pop)
 var hours:=maxf(2.,float(city.get("pantryReserve",3)))
 if city.get("residentLife",{}).has("workPhases"):hours=maxf(hours,Economy.NIGHT_MEALS)
 # A mixed harvest contains grain (0.7 meals per sack) and ready food.
 return Economy.storage_limit(city.economy.buildings if buildings.is_empty() else buildings,"bread")<pop*Economy.MEAL*hours/.85

func add_candidate(type: String,priority: float,reason: String,essential_supply:=false) -> void:
 Aside.breathe()
 if type.is_empty() or type in plan_excluded or type in DEFENSE or type not in SUPPORTED or not Economy.DATA.data.buildings.has(type):return
 if pressure=="food" and (type=="house" or (food_in_progress and type in FOOD_WORK)):return
 var team:=int(plan_city.team);var realm: Dictionary=plan_city.economy.realms[team];var stock: Dictionary=realm.resources;var buildings: Array=plan_city.economy.buildings;var age:=int(plan_state.ages[team]);var exists:=false;var unfinished:=false;var any_unfinished:=false;var count:=0
 if float(realm.pop)>=9. and pressure!="food" and type in preload("res://scripts/realm_strategy.gd").PROJECTS.get(plan_city.get("nationalFocus",""),[]):
  priority+=17.
 if not Growth.can_develop(type,plan_city,plan_foundation,priority):return
 for b in buildings:
  if b.type!=type or float(b.get("hp",0))<=0:continue
  count+=1
  if not b.get("ready",false):any_unfinished=true
  if not b.get("disabled",false):
   if not b.get("ready",false):unfinished=true
   if not (b.get("ready",false) and ("accessible raw materials" in str(b.get("status","")) or "deposit is exhausted" in str(b.get("status","")))):exists=true
 if type=="house":
  if any_unfinished:return
 elif exists:
  var food_expand: bool=type in ["hunter","fisher","farm"] and float(realm.pop)>=(3 if age==0 else 5) and Era.edible_supply(stock)<float(realm.pop)*(4 if age==1 else 3) and not unfinished
  var wood_expand: bool=type=="lumber" and age>=1 and float(realm.pop)>=16 and float(stock.get("wood",0))<float(realm.pop)*2 and not unfinished
  var quarry_expand: bool=type=="quarry" and age>=1 and float(realm.pop)>=18 and float(stock.get("stone",0))<float(realm.pop)*2 and not unfinished
  var more_wells:bool=type=="well" and not unfinished and Water.stage(plan_city)>0 and count<1+ceili(float(realm.pop)/Water.WELL)
  var more_storage:=type=="cellar" and not unfinished and needs_cellar(plan_city)
  if not food_expand and not wood_expand and not quarry_expand and not more_storage and not more_wells:return
  if not more_wells and not Growth.source_staffed(type,buildings):return
 if type in ["quarry","lumber","hunter","fisher","well","farm"] and count>=(9 if type=="well" and Water.stage(plan_city)>0 else 3 if type in ["hunter","fisher","farm"] and float(realm.pop)>=18 else 2):return
 if type in ["harbor","dock"] and count>0:return
 var rule:=str(plan_rule.call(type))
 var cost: Dictionary=Economy.DATA.data.buildings[type].cost
 if type=="house" and age==2:cost=HouseSites.roman_cost(HouseSites.preferred_roman(0,stock),stock)
 var zone:=str(plan_city.get("buildSurveyClimate","temperate"))
 if rule.is_empty() and age>0 and plan_city.has("buildSurveyClimate") and not Economy.can_afford(stock,cost):
  var source:Dictionary=HouseSites.roman_layout(HouseSites.preferred_roman(0,stock)).plan if type=="house" and age==2 else Regional.Styles.get_plan(Regional.Styles.designer_id(type,age))
  cost=Regional.quote(type,age,source,cost,stock,zone).cost
 # Essential saws and charcoal burners must buy enough timber to cover
 # both the works and the same housing floor used by the planner. A
 # four-log margin alone cannot open a kiln in a town buying its lumber.
 if team>0 and essential_supply and rule.is_empty() and type in ["saw","coal"]:
  var target:=float(cost.get("wood",0.))+float(Economy.DATA.data.buildings.house.cost.wood)
  if float(stock.get("wood",0.))<target:
   if not plan_city.has("aiImportRequestsV128"):plan_city.aiImportRequestsV128={}
   plan_city.aiImportRequestsV128.wood=maxf(float(plan_city.aiImportRequestsV128.get("wood",0.)),target)
 if not rule.is_empty() or pending>=12 or not Economy.can_afford(stock,cost):
  if rule.is_empty():
   if not plan_city.has("aiImportRequestsV128"):plan_city.aiImportRequestsV128={}
   for key in cost:
    var n: float=cost[key]
    if float(stock.get(key,0))<n+4:plan_city.aiImportRequestsV128[key]=maxf(float(plan_city.aiImportRequestsV128.get(key,0)),n+4)
  if not visiting.has(type):
   visiting[type]=true
   for dep in Economy.DATA.data.buildings[type].get("requires",[]):
    if not Economy.ready(plan_city.economy,team,dep):add_candidate(dep,priority+0.5,"Prerequisite: "+type)
   visiting.erase(type)
  return
 if reserves_needed_foundation(plan_state,plan_city,type,plan_foundation,cost):return
 var wait: Variant=plan_state.research[team].get("ageWait");var gaps: Dictionary=Era.age_deficit(plan_state,team,str(wait.id)) if wait is Dictionary else {}
 # Avoid spending the last part of the payment on optional construction.
 # Housing, food and material sources must still be able to break shortages.
 if not gaps.is_empty() and type not in ["house","well","hunter","fisher","farm","lumber","quarry","saw","warehouse","cellar","forester","market","trading_post"] and type not in plan_foundation:
  var reserve:Dictionary=Era.DATA.data.era_materials.get(str(wait.id),{})
  for key:String in cost:
   if reserve.has(key) and float(stock.get(key,0))-float(cost[key])<float(reserve[key]):return
 var critical=["lumber","quarry","well","hunter","fisher","farm","saw","mill","bakery","mine","coal","smelter","house","warehouse","cellar","forester","claypit","pottery_kiln","mason","coppermine","tinmine","bronze_foundry","cartwright","study","scriptorium","market","gem_mine","oilwell","nitrate","powdermill","steelworks","engineworks","refinery"]
 if not essential_supply and not gaps.is_empty() and type not in critical and not (type=="trading_post" and type in plan_foundation) and type not in ["barracks","archery","harbor","armor_workshop","trade_yard","inn","stable","crossbow_range","siegeworkshop"]:return
 candidates.append({"type":type,"priority":priority,"reason":reason,"essential_supply":essential_supply})

# Source priorities for buildings implemented in this port. Full districts,
# defensive planning, and later civic building types are still separate work.
# Keep one local project viable without restarting the whole remote queue.
static func starter_core_need(state:Dictionary,city:Dictionary,buildings:Array,pending:int)->Array[String]:
 Aside.breathe()
 var team:=int(city.team)
 if team<=0 or int(state.ages[team])>1 or pending>=4:return []
 var local:Array=city.get("_starterLocalBuildings",city.economy.buildings)
 var outside:Dictionary={}
 for district:Dictionary in city.get("districts",{}).values():
  for b:Dictionary in district.get("economy",{}).get("buildings",[]):
   if b.get("virtual",false):continue
   outside[hash(b)]=true
 var homes:=0
 var local_pending:=0
 var locals_ready:Dictionary={}
 var local_queued:Dictionary={}
 for b:Dictionary in buildings:
  if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
  if outside.has(hash(b)) and not local.any(func(inside):return is_same(inside,b)):continue
  if b.get("ready",false):
   locals_ready[b.type]=true
   if b.type=="house":homes+=1
  elif b.type not in DEFENSE:
   local_pending+=1
   local_queued[b.type]=true
   if b.get("starterCoreJobV1",false):return []
 if local_pending>=3 or (pending>=3 and local_pending==pending):return []
 var realm:Dictionary=city.economy.realms[team]
 var pop:=float(realm.pop)
 var nearby_water:bool=city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false) and not realm.get("waterShortage",false)
 var options:Array[String]=[]
 var free_rooms:=Economy.housing_capacity(buildings)-pop
 var house_due:=not local_queued.has("house") and (homes==0 or free_rooms<=clampf(pop*.15,3.,5.))
 var need_well:=not nearby_water and not locals_ready.has("well") and not local_queued.has("well") and float(realm.resources.get("water",0))<pop*2.
 if house_due and (homes==0 or free_rooms<=1.):options.append("house")
 if need_well:options.append("well")
 if house_due and not "house" in options:options.append("house")
 if homes>=1 and pop>=6.:
  var town_services:=["well","study","market","warehouse","cellar"]
  if not town_services.any(func(type):return locals_ready.has(type) or local_queued.has(type)) and not (nearby_water and locals_ready.has("lumber")):
   if not "well" in options:options.append("well")
   options.append("lumber" if nearby_water and not local_queued.has("lumber") else "study")
 if pop>=5. and pending>=3:
  var food_types:=["hunter","fisher","farm"]
  if not food_types.any(func(type):return locals_ready.has(type) or local_queued.has(type)) and Needs.food_total(realm.resources)<pop:
   options.append_array(["hunter","fisher","farm"])
 return options

# The next eras are paid for in planks. The largest town sets up a saw long before,
# and any grown town does once the realm is already waiting.
static func vital_work(state:Dictionary,city:Dictionary,buildings:Array,homes:int)->String:
 var team:=int(city.team);var age:=int(state.ages[team]);var pop:=float(city.economy.realms[team].pop)
 if team<=0 or age<1 or age>4 or pop<14. or homes<3:return ""
 if not buildings.any(func(b):return b.type=="lumber" and b.get("ready",false) and float(b.get("hp",0))>0.):return ""
 if buildings.any(func(b):return b.type=="saw" and float(b.get("hp",0))>0. and not b.get("disabled",false)):return ""
 var wait:Variant=state.research[team].get("ageWait")
 if wait is Dictionary and Era.age_deficit(state,team,str(wait.id)).has("plank"):return "saw"
 if float(city.economy.realms[team].resources.get("plank",0))>=60.:return ""
 for town:Dictionary in state.cities:
  if int(town.team)!=team or town.id==city.id:continue
  if float(town.economy.realms[team].pop)>pop:return ""
  if town.economy.buildings.any(func(b):return b.type=="saw" and float(b.get("hp",0))>0.):return ""
 return "saw"

const CivicWatch=preload("res://scripts/civic_watch.gd")
func choose(state: Dictionary,city: Dictionary,build_rule: Callable,excluded: Array=[]) -> Variant:
 Aside.breathe()
 plan_state=state;plan_city=city;plan_rule=build_rule;plan_excluded=excluded;candidates=[];visiting={};pending=0
 var team:=int(city.team);var age:=int(state.ages[team]);var realm: Dictionary=city.economy.realms[team];var stock: Dictionary=realm.resources;var buildings: Array=city.economy.buildings;var science: Dictionary=state.research[team];var pop:=float(realm.pop);var homes:=0;var defenders:=0;var city_count:=0
 pressure=growth_pressure(city,buildings)
 food_in_progress=active_food_work(buildings,float(state.get("time",0)))
 var deferred:=0
 for b in buildings:
  if not b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false) and b.type not in DEFENSE:
   pending+=1
   if float(b.get("deliveryRetryAfter",0))>float(state.get("time",0)):deferred+=1
  if b.type=="house" and b.get("ready",false) and float(b.get("hp",0))>0:homes+=1
 # Keep the existing queue bounded. Recovery from temporarily deferred work
 # can consider one alternative, but a live food project already covers it.
 if pressure=="food" and not food_in_progress and pending<4 and (pending<3 or deferred==pending):
  var basic:=foundation_needs(state,city,build_rule)
  var food_types:Array=PRIMARY_FOOD if age>=1 else ["hunter","fisher","farm"]
  for i in food_types.size():
   var type:String=food_types[i]
   plan_foundation=basic.duplicate()
   if type not in plan_foundation:plan_foundation.append(type)
   add_candidate(type,420.-float(i),TranslationServer.translate("Households need food before more homes"),true)
   for option:Dictionary in candidates:
    if option.type==type:return option
   candidates.clear()
 # A saved town may have an entire backlog on inaccessible ground. Keep
 # the reservations, but leave one slot for work on the accessible bank.
 var essential:=starter_core_need(state,city,buildings,pending)
 if not essential.is_empty():
  var ordinary:=foundation_needs(state,city,build_rule)
  for type in essential:
   if type in excluded:continue
   plan_foundation=ordinary.duplicate()
   if not type in plan_foundation:plan_foundation.append(type)
   add_candidate(type,400,"Essential local construction")
   for option:Dictionary in candidates:
    if option.type==type:return option.merged({"starter_core":true})
   candidates.clear()
 # After warrior training a settled village can afford a small guard. Keep
 # timber for the next home and stock for the first hand weapons.
 if age==0 and "warfare" in science.known and pending<3 and homes>=3 and pop>=11. and pressure!="food" and not realm.get("housingShortage",false) and not realm.get("waterShortage",false) and not realm.get("foodShortage",false):
  var camp_cost:Dictionary=Economy.DATA.data.buildings.barracks.cost
  if Needs.food_total(stock)>=maxf(24.,pop*2.) and float(stock.get("wood",0))>=float(camp_cost.wood)+float(Economy.DATA.data.buildings.house.cost.wood)+10. and float(stock.get("stone",0))>=float(camp_cost.stone)+10.:
   # A local water source is adequate even if the town keeps no
   # barrels in stock. Protect actual food, timber and water work.
   plan_foundation=foundation_needs(state,city,build_rule).filter(func(k):return k in ["hunter","farm","fisher","well","lumber","quarry"])
   if city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false):plan_foundation.erase("well")
   if plan_foundation.is_empty():plan_foundation=["barracks"]
   add_candidate("barracks",305,TranslationServer.translate("Train a local guard before the next raid"),true)
   for candidate:Dictionary in candidates:
    if candidate.type=="barracks":return candidate
 # One working garrison per established town. Do not wait on distant
 # mining deliveries when the town has crews and stores for a local camp.
 if age==1 and not realm.get("foodShortage",false) and not realm.get("housingShortage",false) and pending<5 and pop>=14 and homes>=4 and Needs.food_total(stock)>=pop*1.35 and not realm.get("waterShortage",false):
  if not buildings.any(func(b):return b.type=="barracks" and b.hp>0):
   plan_foundation=["barracks"]
   add_candidate("barracks",310,TranslationServer.translate("Establish a field army"),true)
   for candidate:Dictionary in candidates:
    if candidate.type=="barracks":return candidate
 # Once the realm digs copper and tin or iron ore, one garrison town turns it
 # into metal. Without this the army would carry stone axes in every era.
 # Whatever the next era waits for comes first.
 if age in [1,2] and pending<5 and pop>=14 and homes>=4 and not science.get("ageWait") is Dictionary and not realm.get("foodShortage",false) and not realm.get("waterShortage",false) and Economy.ready(city.economy,team,"barracks"):
  var works:Dictionary=preload("res://scripts/ai_rural.gd").realm_works(state,team)
  var metal:=""
  if works.has("coppermine") and works.has("tinmine") and not works.has("bronze_foundry"):metal="bronze_foundry"
  elif age==2 and works.has("mine") and not works.has("smelter"):metal="smelter" if Economy.ready(city.economy,team,"coal") else "coal"
  # Ore under the town itself is dug here; the outlying planner leaves it alone.
  for type:String in preload("res://scripts/ai_rural.gd").missing_metal(state,city):
   if type not in excluded and str(build_rule.call(type)).is_empty() and Economy.can_afford(stock,Economy.DATA.data.buildings[type].cost):metal=type;break
  if not metal.is_empty() and metal not in excluded and not buildings.any(func(b):return b.type==metal and float(b.get("hp",0))>0):
   plan_foundation=[metal]
   add_candidate(metal,309,TranslationServer.translate("Metal for the army"),true)
   for candidate:Dictionary in candidates:
    if candidate.type==metal:return candidate
 # The steel for an engine works is a production input, not a payment
 # for Modernity. Reserve the workshop first or the realm can deadlock.
 if team>0 and age>=2 and pending<6 and homes>=3 and pop>=14 and pressure!="food" and not realm.get("waterShortage",false):
  var gate:Variant=science.get("ageWait")
  var next_age:=Era.next_gate(age)
  var need:=Era.age_deficit(state,team,next_age)
  if (gate is Dictionary or age>=5) and not need.is_empty():
   var chain:=[]
   if need.has("plank"):chain.append_array(["lumber","saw"])
   if need.has("iron") or need.has("steel") or need.has("machines"):
    chain.append_array(["mine","coal","smelter"])
   if need.has("steel") or need.has("machines"):chain.append("steelworks")
   if need.has("machines"):chain.append("engineworks")
   for kind:String in chain:
    if kind in excluded or buildings.any(func(b):return b.type==kind and float(b.hp)>0. and not b.get("disabled",false)):continue
    if not str(build_rule.call(kind)).is_empty():continue
    plan_foundation=[kind]
    add_candidate(kind,307,TranslationServer.translate("Supply the next era"),true)
    for candidate:Dictionary in candidates:
     if candidate.type==kind:return candidate
 # Never let a full queue hold back the one workshop the next era waits for.
 var vital:=vital_work(state,city,buildings,homes)
 if not vital.is_empty() and vital not in excluded and pending<8 and not realm.get("foodShortage",false):
  plan_foundation=[vital]
  add_candidate(vital,308,TranslationServer.translate("Prepare for the next age"),true)
  for candidate:Dictionary in candidates:
   if candidate.type==vital:return candidate
 # A planned line needs a second industrial centre even after the last
 # era. Route this project through ordinary parcel and material checks.
 if team>0 and age>=5 and pending<5 and pressure!="food" and not science.get("ageWait") is Dictionary and not realm.get("needsShortage",false):
  var project:=str(Rail.active(state,city).get("work",""))
  if project in ["steelworks","engineworks"] and project not in excluded:
   plan_foundation=[project]
   add_candidate(project,306.,TranslationServer.translate("Supply the railway workshops"),true)
   for candidate:Dictionary in candidates:
    if candidate.type==project:return candidate
 # A full treasury buys something the whole town can be proud of.
 if pending<4 and pop>=24 and homes>=4 and pressure!="food" and not science.get("ageWait") is Dictionary and not realm.get("needsShortage",false):
  for work:String in Works.TYPES:
   var price:Dictionary=Economy.DATA.data.buildings[work].cost
   if work in excluded or float(stock.get("gold",0))<float(price.gold)+240. or buildings.any(func(b):return b.type==work and float(b.get("hp",0))>0):continue
   plan_foundation=[work]
   add_candidate(work,240.,TranslationServer.translate("A great work for the town"),true)
   for candidate:Dictionary in candidates:
    if candidate.type==work:return candidate
   if not str(build_rule.call(work)).is_empty():continue
   # Ask for the dressed stone it lacks instead of forgetting the plan.
   if not city.has("aiImportRequestsV128"):city.aiImportRequestsV128={}
   for key:String in price:
    if key!="gold":city.aiImportRequestsV128[key]=maxf(float(city.aiImportRequestsV128.get(key,0)),float(price[key])+4.)
   break
 if pending>=3 and deferred==pending:pending=2
 # Long cross-district hauls can occupy the queue for many game minutes.
 # Keep one municipal outlet possible, without allowing another wave of
 # construction or making the same exception for three busy local sites.
 if pending>=3:
  if pending>=5 or age<1 or pop<10 or homes<4:return null
  if buildings.any(func(b):return b.type in ["market","trading_post"] and float(b.get("hp",0))>0):return null
  var distant:=0
  for district:Dictionary in city.get("districts",{}).values():
   if district.get("urbanExpansionV138",false) or maxi(absi(int(district.c)-int(city.c)),absi(int(district.r)-int(city.r)))<=1:continue
   for site:Dictionary in district.economy.buildings:
    if site.type not in DEFENSE and not site.get("virtual",false) and not site.get("ready",false) and float(site.get("hp",0))>0 and not site.get("disabled",false):distant+=1
  if pending-distant>=3:return null
  if not buildings.any(func(b):return b.type in ["farm","hunter","fisher","pasture"] and Economy.Access.open(b)):return null
  plan_foundation=foundation_needs(state,city,build_rule)
  add_candidate("market",292,TranslationServer.translate("First market for local households"))
  if candidates.is_empty():
   plan_foundation.append("trading_post")
   add_candidate("trading_post",289,TranslationServer.translate("Open a smaller market on a street"))
  return candidates[0] if not candidates.is_empty() else null
 for unit in state.get("units",[]):
  if int(unit.team)==team and float(unit.get("hp",0))>0 and unit.kind not in ["scout","militia","stone_guard","transport","warship"] and not unit.get("garrison",false):defenders+=1
 for town in state.cities:
  if int(town.team)==team:city_count+=1
 var wait: Variant=science.get("ageWait");var gaps: Dictionary=Era.age_deficit(state,team,str(wait.id)) if wait is Dictionary else {};var missing:=not gaps.is_empty();var capacity:=Economy.housing_capacity(buildings)
 plan_foundation=foundation_needs(state,city,build_rule)
 # The normal house candidate still checks materials, tech and existing
 # orders. Higher priority applies only while households are provisioned.
 if pressure=="housing":
  add_candidate("house",390.,TranslationServer.translate("Build a home before the town runs out of space"),true)
 for i in plan_foundation.size():add_candidate(plan_foundation[i],220-i,"Main town building")
 if not buildings.any(func(b):return b.type in ["hunter","farm","fisher","pasture"] and b.get("hp",0)>0 and not b.get("disabled",false)):
  for kind in ["hunter","fisher","farm"]:add_candidate(kind,282,TranslationServer.translate("Secure the first food supply"))
 var local_watch:=buildings.any(func(b):return b.type==CivicWatch.HOUSE and float(b.get("hp",0))>0)
 var exposed:=not CivicWatch.nearby_route(state,city).is_empty()
 if not local_watch and pop>=6 and float(stock.get("wood",0))>=26:
  add_candidate(CivicWatch.HOUSE,231 if exposed else 164,"Patrols the town and nearby villages")
 if pop>=5 and float(stock.get("wood",0))>=35:add_candidate("fisher",250,"Coastal fishing adds variety to the diet")
 var resource_types={"wood":"lumber","stone":"quarry","ore":"mine","copper":"coppermine","tin":"tinmine","clay":"claypit","oil":"oilwell","water":"well","grain":"farm","game":"hunter","fish":"fisher"}
 for type in BuildData.data.good_buildings:
  var d: Dictionary=BuildData.data.good_buildings[type]
  if d.get("deposit")!=null:resource_types[d.deposit]=type
 var shops:=Economy.ready(city.economy,team,"market") or Economy.ready(city.economy,team,"trading_post")
 # If the marketplace survey failed, let an established neighbourhood
 # open a small street-side exchange before surveying the whole town again.
 var street_market:=age>=1 and pop>=10 and not shops and "market" in excluded and "trading_post" not in excluded and buildings.any(func(b):return b.type in ["farm","hunter","fisher","pasture"] and Economy.Access.open(b))
 if street_market:
  plan_foundation.append("trading_post")
  add_candidate("trading_post",289,TranslationServer.translate("Open a smaller market on a street"))
  plan_foundation.pop_back()
 if age>=1 and pop>=10 and Needs.food_total(stock)>=pop*Economy.MEAL and shops:
  var needs:=Needs.calculate(city,age)
  if needs.fabrics.size()<int(needs.need.fabric):
   add_candidate("tannery",216 if float(stock.get("raw_hide",0))>=4 else 193,TranslationServer.translate("Households need clothing materials"))
   add_candidate("flax_farm",191,TranslationServer.translate("Grow flax for local weavers"))
   if float(stock.get("flax",0))>=2:add_candidate("weaver",218,TranslationServer.translate("Weave the local flax harvest"))
  if needs.luxuries.size()<int(needs.need.luxury):
   add_candidate("pasture",208,TranslationServer.translate("Milk and cheese for the market"))
   add_candidate("forester",178,TranslationServer.translate("Wild honey for the market"))
   if age>=2:add_candidate("vegetable_garden",182,TranslationServer.translate("Regional crops for trade"))
 var trade:Dictionary=city.get("exchange",{})
 if not trade.is_empty() and float(trade.ledger.get("sales",0))>10.:
  var used:=0.
  for qty in trade.stock.values():used+=float(qty)
  if used>=float(trade.capacity)*.55:add_candidate("warehouse",168,"The merchant's storeroom is filling up")
  if float(trade.ledger.get("traded",0))>40.:add_candidate("merchant_house",161,"Growing local trade")
 if age>=1 and pop>=10 and not street_market:add_candidate("trading_post",254 if not shops else (180 if age in [1,2] else 172),"Trading post by a gate or street")
 if age>=1 and pop>=14 and float(stock.get("raw_hide",0))>=2:add_candidate("tannery",164,"Local leatherwork")
 if age==2 and pop>=16:add_candidate("taberna",185,"Market-goers and locals need a place to eat")
 if age==2 and pop>=20 and Economy.ready(city.economy,team,"market"):
  add_candidate("merchant_house",163,"Trade yard, salesroom and living quarters")
 if age>=1 and Growth.independent_home(city):add_candidate("house",205,"A family can move from the shared hall into its own home")
 for resource in city.get("resourceSpecialization",[]):add_candidate(resource_types.get(resource,""),139,"Producing a resource the realm lacks")
 if defenders<GrowthBalance.army_capacity(city_count,age):
  var military=[["barracks",188],["archery",173]]
  if age>=1:military.append_array([["mason",184],["coppermine",183],["tinmine",182],["bronze_foundry",181]])
  if age>=2:military.append_array([["coal",180],["smelter",179],["smith",178]])
  for item in military:
   var muster:bool=age==1 and pop>=12 and item[0] in ["barracks","bronze_foundry","tinmine","coppermine"]
   add_candidate(item[0],item[1]+(96 if muster else 0),"Equipping an army suited to the era",muster)
 if Water.stage(city)>0 and pop>=12:add_candidate("well",287.+Water.stage(city)*4.,TranslationServer.translate("Another well for the growing town"),true)
 if Growth.needs_masonry(state,city):
  add_candidate("quarry",302,"Building stone for the town wall")
  add_candidate("mason",301,"Stonecutter for the wall builders")
 var has_civic:=false
 for b in buildings:
  if b.type=="market" and b.get("ready",false) and float(b.get("hp",0))>0:has_civic=true;break
 if age>=1 and pop>=10 and has_civic and Era.edible_supply(stock)>=pop*2.3 and float(stock.get("stone",0))>=45:
  var mason:=false;var barracks:=false
  for b in buildings:
   if b.type=="mason" and float(b.get("hp",0))>0:mason=true
   if b.type=="barracks" and float(b.get("hp",0))>0:barracks=true
  if float(stock.get("cutstone",0))<26 and not mason:add_candidate("mason",279 if pop>=14 else 248,"Stonecutter for building the town wall")
  if not barracks:add_candidate("barracks",268 if pop>=14 else 243,"The town's first barracks and field army training")
 if age>=1 and pop>=6:add_candidate("market",minf(298,268+(24 if pop>=10 else 0)),"A first market and varied food speed up the town's growth")
 if age>=1 and pop>=8:add_candidate("warehouse",172,"Main stores for trade goods and building materials")
 if age>=1 and pop>=10:
  var limited:=needs_cellar(city)
  add_candidate("cellar",296 if limited else 168,"Shared food cellar for the townsfolk")
 if age>=3 and pop>=16 and pressure!="food" and not missing:
  # Select the country's priorities even if an older workshop fills the
  # equivalent role. The ordinary rules check sites, workers and discoveries.
  for kind:String in preload("res://scripts/realm_strategy.gd").PROJECTS.get(city.get("nationalFocus",""),[]):
   if kind in ["railstation","airfield"]:continue
   var introduced:=int(preload("res://data/build_rules.json").data.age.get(kind,0))
   if introduced>=3 and introduced<=age:add_candidate(kind,181.+float(introduced),TranslationServer.translate("National development"))
 if age>=3 and pop>=11:
  add_candidate("inn",129,"Historic guesthouse");add_candidate("trade_yard",126,"Merchants' yard")
 if age>=1 and pop>=12:add_candidate("road_depot",126,"Upkeep of the main streets and roads")
 var successor: Variant=Availability.building_successor(state,team,"study");var study: String=successor if successor!=null else "study"
 if pop>=5:add_candidate(study,226,"Central workplace for science and learning")
 if pop>=6:
  var education:=false
  for b in buildings:
   if b.type in ["study","scriptorium","library","school","academy","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory"] and float(b.hp)>0 and not b.get("disabled",false):education=true;break
  if not education:
   for type in ["study","scriptorium","library","school"]:add_candidate(type,200,"The town's first place of learning")
 if pop>=11:
  add_candidate("library",190,TranslationServer.translate("Local library"))
  for type in ["scriptorium","school","academy"]:add_candidate(type,141,"The next level of education")
 if age>=1 and pop>=9:add_candidate("scriptorium",164,"The historic town's scriptorium")
 if age>=1 and pop>=10:
  # The site rule verifies navigable water and the era. A shipyard follows
  # an operational quay; neither may displace the first food supply.
  if pressure!="food":
   add_candidate("dock",298 if pop>=16 else 236,TranslationServer.translate("Waterborne trade"),true)
   if buildings.any(func(b):return b.type=="dock" and Economy.Access.open(b)):
    add_candidate("harbor",261,TranslationServer.translate("Shipyard"),true)
 var roles={"food":["farm","pasture","mill","bakery","watermill"],"timber":["lumber","saw","forester","cartwright"],"industry":["mine","coppermine","tinmine","coal","smelter","steelworks","engineworks"],"craft":["pottery_kiln","weaver","jeweler","merchant_house","master_workshop"],"energy":["oilwell","refinery","powerplant","engineworks"],"port":["fisher","harbor","warehouse","cartwright"],"trade":["market","warehouse","saw","trade_yard"]}
 var role: String=city.get("economicRole","trade");var role_types: Array=roles.get(role,[])
 for i in role_types.size():add_candidate(role_types[i],(178 if missing else 152)-i,"Settlement specialty")
 if pop>=10:
  if city.get("redistributes",false):
   for kind in ["warehouse","inn","merchant_house","trade_yard"]:add_candidate(kind,186,"Regional trade hub")
  if city.get("frontier",false):add_candidate("barracks",183,"Frontier defence")
  var interests:Dictionary={"Scholar":[study,"school","library","academy"],"Builder":["saw","mason","warehouse","cartwright"],"Merchant":["market","trading_post","inn","merchant_house"],"Conqueror":["barracks","smith","bronze_foundry"],"Defender":["watchtower","barracks","smith"]}
  for kind in interests.get(city.get("rulerOutlook",""),[]):add_candidate(kind,166,"Ruler priority")
 for pair in [["lumber",125],["well",118],["hunter",115],["fisher",109],["farm",146],["quarry",103],[study,98]]:add_candidate(pair[0],pair[1],"Starting economy")
 if "shipbuilding" in science.known:
  var ship:=false;var harbor:=false
  for s in state.get("ships",[]):
   if int(s.team)==team and float(s.hp)>0:ship=true;break
  for b in buildings:
   if b.type=="harbor" and float(b.hp)>0:harbor=true;break
  if not ship and not harbor and buildings.any(func(b):return b.type=="dock" and Economy.Access.open(b)):add_candidate("harbor",136,"A way out to other continents")
 if age>=1 and "forestry" in science.known:
  var exhausted:=false
  for b in buildings:
   if b.type=="lumber" and "accessible raw materials" in str(b.get("status","")):exhausted=true;break
  if float(stock.get("wood",0))<90 or exhausted:add_candidate("forester",135,"Restoring the forest")
 var happiness:=Needs.calculate(city,age)
 if int(happiness.missing)>0 and pop>=10:
  for type in BuildData.data.good_buildings:
   var d: Dictionary=BuildData.data.good_buildings[type]
   if int(d.age)<=age and float(stock.get(d.out,0))<float(happiness.threshold)*3:add_candidate(type,167 if int(happiness.missing)>=2 else 145,"Food variety and residents' wellbeing")
 for need in resource_priorities(state,team,city):
  var chain: Array=CHAINS.get(need.resource,[])
  # A producer the next age is waiting for is built by the town itself, not
  # only offered as a plot that private builders may never take.
  for i in chain.size():add_candidate(chain[i],float(need.pressure)+maxi(1,chain.size()-i)*0.4,"Missing: "+str(need.resource),float(need.ageMissing)>0)
 if Growth.needs_housing(buildings,pop):
  var cost: Dictionary=Economy.DATA.data.buildings.house.cost
  var enough: bool=not missing or (float(gaps.get("plank",0))>35 and float(stock.get("plank",0))>=float(cost.get("plank",0))+12) or float(gaps.get("bread",0))>0 or (float(gaps.get("wood",0))>0 and float(stock.get("wood",0))>=float(cost.get("wood",0))+20)
  if enough or capacity<=pop+1.5:add_candidate("house",274 if capacity<=pop else 238,"Living space and room for one household to grow")
 var food_cap:=Economy.storage_limit(buildings,"bread");var material_cap:=Economy.storage_limit(buildings,"plank")
 var era_cost: Dictionary=Era.DATA.data.era_materials.get(str(wait.id),{}) if wait is Dictionary else {}
 if (float(era_cost.get("bread",0))>food_cap-5 or Economy.food_storage_total(stock)>=food_cap*0.86) and age>=1:add_candidate("cellar",133 if missing else 100,"Food storage limit")
 var needs_storage:=false
 for key in era_cost:
  if key!="bread" and Economy.storage_limit(buildings,key)<float(era_cost[key]):needs_storage=true;break
 if (needs_storage or material_cap<120 and age>=1) and age>=1:add_candidate("warehouse",134 if missing else 108,"Material store limit")
 if not missing:
  var development=["house","barracks","archery","watchtower","palisade","claypit","pottery_kiln","pasture","mason"]
  if age>=1:development.append_array(["stonetower","stonewall","cartwright","coppermine","tinmine","bronze_foundry","road_depot","saw","warehouse","cellar","market","scriptorium","forester","mill","bakery","harbor"])
  if age>=2:development.append_array(["mine","coal","smelter","smith","academy","stable","siegeworkshop"])
  if age>=3:development.append_array(["guildhall","master_workshop","watermill","windmill","infirmary","trade_yard","inn","armor_workshop","crossbow_range","monastery","chapel","keep","gatehouse","siegeworkshop","reinforced_wall","university"])
  if age>=4:development.append_array(["printer","observatory","nitrate","powdermill","spice_garden","perfumery"])
  if age>=5:development.append_array(["steelworks","engineworks","polytechnic","public_school","high_school","oilwell","refinery","powerplant","coffee_farm","cocoa_farm","chocolatier"])
  if age>=6:development.append_array(["autofactory","laboratory","electronics_factory","rubber_farm"])
  for i in development.size():
   if development[i]=="house" and homes>0:continue
   add_candidate(development[i],42-i*0.3,"Normal development")
 # One building can be wanted for several reasons. Keep its best priority
 # and let any essential reason make it essential, so a lower-ranked
 # "Missing: plank" entry is not hidden behind an ordinary duplicate.
 var merged:Dictionary={}
 for entry:Dictionary in candidates:
  var seen:Variant=merged.get(entry.type)
  if seen==null:merged[entry.type]=entry;continue
  var any_essential:bool=seen.get("essential_supply",false) or entry.get("essential_supply",false)
  if float(entry.priority)>float(seen.priority):merged[entry.type]=entry
  merged[entry.type].essential_supply=any_essential
 candidates=merged.values()
 candidates.sort_custom(func(a,b):return a.priority>b.priority if not is_equal_approx(float(a.priority),float(b.priority)) else str(a.type)<str(b.type))
 return candidates[0] if not candidates.is_empty() else null
