class_name AISettlement
extends RefCounted
const Market=preload("res://scripts/land_market.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Settlement=preload("res://scripts/settlement_rules.gd")
const Minerals=preload("res://scripts/mineral_sites.gd")
const DATA=preload("res://data/build_rules.json")
const WEIGHT={"wood":22,"stone":22,"water":28,"grain":30,"game":14,"fish":12,"clay":16,"copper":30,"tin":30,"ore":60,"oil":100}
const AGE={"wood":0,"stone":0,"water":0,"grain":0,"game":0,"fish":0,"clay":0,"copper":1,"tin":1,"ore":1,"oil":5}

# V169: a first village prefers a dry reserved defensive perimeter. The
# assessment callback performs the terrain, route and perimeter survey.
static func first_village_site(target: Dictionary,assess: Callable) -> Dictionary:
 var best: Variant=assess.call(target)
 if best is Dictionary and int(best.blocked)==0:return target
 for offset in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,-1),Vector2i(1,1),Vector2i(-1,1)]:
  var candidate={"c":int(target.c)+offset.x,"r":int(target.r)+offset.y}
  var next: Variant=assess.call(candidate)
  if not next is Dictionary:continue
  var score:float=float(next.blocked)*100+(0 if next.water else 6)+int(next.distance)*2+(0 if next.coast else 1)
  var old_score:float=INF if not best is Dictionary else float(best.blocked)*100+(0 if best.water else 6)+int(best.distance)*2+(0 if best.coast else 1)
  if score<old_score:best=next
 return best.cell if best is Dictionary else target
static func policy(time: float,age: int,cities: int,pending: int,pop: float,food: float,last: float,has_settlement: bool) -> Dictionary:
 var capacity:=mini(12,maxi(2,2+floori(maxf(0,time)/(26*60))));var interval:=600 if age<=1 else 720
 var concentrate: bool=(age==0 and cities>=2) or (cities>=2 and pop<26)
 return {"capacity":capacity,"allow":has_settlement and cities+pending<capacity and pending<1 and not concentrate and time>=900 and time-last>=interval and pop>=(12 if cities<2 else 26) and food>=15.+maxf(15.,pop*1.5),"interval":interval}
static func recruit(state: Dictionary,city: Dictionary) -> Dictionary:
 var team:=int(city.team);var age:=int(state.ages[team]);var towns:=0;var pending:=0
 for c in state.cities:
  if int(c.team)==team:towns+=1
 for settler in state.settlers:
  if int(settler.team)==team:pending+=1
 if not state.has("aiSettlerLastAt"):state.aiSettlerLastAt={}
 var realm: Dictionary=city.economy.realms[team];var key:=str(team)
 if float(realm.resources.get("water",0))<float(realm.pop) or realm.get("housingShortage",false):return {}
 var decision:=policy(float(state.time),age,towns,pending,float(realm.pop),Needs.food_total(realm.resources),float(state.aiSettlerLastAt.get(key,0)),"settlement" in state.research[team].known)
 if not decision.allow or state.get("singleCityScenarioV176",false):return {}
 # Do not let an expedition take the last logs and stone from its
 # home town. Buy the shortfall locally only when the whole order fits.
 var reserve:Dictionary=Market.Economy.DATA.data.buildings.house.cost
 var purchases:Dictionary={}
 for good:String in ["wood","stone"]:
  var missing:=maxf(0.,Settlement.RECRUIT_COST[good]+float(reserve[good])-float(realm.resources.get(good,0)))
  if missing>Market.available(city,good):return {}
  if missing>0:purchases[good]=missing
 if Market.Budget.price(purchases)>Market.Economy.Taxes.funds(city):return {}
 for good:String in purchases:Market.buy(city,good,purchases[good])
 var result:=Settlement.recruit_settler(state,city)
 if result.has("settler"):state.aiSettlerLastAt[key]=state.time;city.lastSettler=state.time
 return result
static func missing_resources(state: Dictionary,team: int,cell_at: Callable,shore: Callable) -> Array:
 var mapping={"wood":"lumber","stone":"quarry","ore":"mine","copper":"coppermine","tin":"tinmine","clay":"claypit","oil":"oilwell","water":"well","grain":"farm","game":"hunter","fish":"fisher"}
 for type in DATA.data.good_buildings:
  var d: Dictionary=DATA.data.good_buildings[type]
  if d.get("deposit")!=null:mapping[d.deposit]=type
 var missing: Array=[]
 for kind in mapping:
  var type: String=mapping[kind];var required: int=AGE.get(kind,DATA.data.good_buildings.get(type,{}).get("age",0))
  if required>int(state.ages[team]):continue
  var found:=false
  for city in state.cities:
   if int(city.team)!=team:continue
   if int(city.get("countyResources",{}).get(kind,0))>0:found=true;break
   var cell: Dictionary=cell_at.call(city)
   if kind=="fish":
    if shore.call(int(city.c),int(city.r)):found=true;break
    continue
   if not cell.get("deposits",{}).get(kind,false):continue
   if Minerals.TYPES.has(type) and city.has("world") and Minerals.mineral_site(city.world,type)==null:continue
   found=true;break
  if not found:missing.append(kind)
 return missing
static func score(cell: Dictionary,missing: Array,shore: bool) -> float:
 var result:=0.0
 for kind in missing:
  if shore if kind=="fish" else cell.get("deposits",{}).get(kind,false):result+=float(WEIGHT.get(kind,18))
 return result
static func specialize(state: Dictionary,city: Dictionary,missing: Array,cell: Dictionary,shore: bool) -> void:
 var available:Dictionary=cell.get("deposits",{}).duplicate()
 for kind in city.get("countyResources",{}):
  if int(city.countyResources[kind])>0:available[kind]=true
 if shore:available.fish=true
 var resources: Array=[]
 for kind in missing:
  if available.get(kind,false):resources.append(kind)
 resources.sort_custom(func(a,b):return int(WEIGHT.get(a,18))>int(WEIGHT.get(b,18)))
 city.resourceSpecialization=resources
 var choices:=available.keys().filter(func(key):return available[key] and int(AGE.get(key,0))<=int(state.ages[city.team]))
 choices.sort_custom(func(a,b):return int(WEIGHT.get(a,18))>int(WEIGHT.get(b,18)))
 city.foundingSurvey={"purpose":resources[0] if not resources.is_empty() else (choices[0] if not choices.is_empty() else "trade"),"river":cell.get("river",false),"coast":shore}
 var d: Dictionary=available
 if d.get("oil",false):
  city.economicRole="energy"
 elif resources.any(func(key):return key in ["ore","coal","copper","tin","gems"]):
  city.economicRole="industry"
 elif shore and ("fish" in resources or not d.get("grain",false)):
  city.economicRole="port"
 elif "clay" in resources or d.get("gems",false):
  city.economicRole="craft"
 elif d.get("grain",false) or d.get("game",false):
  city.economicRole="food"
 elif d.get("wood",false):
  city.economicRole="timber"
 else:
  city.economicRole="trade"
 for other in state.cities:
  if int(other.team)!=int(city.team) or int(other.id)==int(city.id):continue
  if not other.has("importRequests"):other.importRequests={}
  for resource in resources:
   if resource in ["stone","ore","copper","tin","clay","oil"]:other.importRequests[resource]=maxf(float(other.importRequests.get(resource,0)),16)
