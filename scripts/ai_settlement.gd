class_name AISettlement
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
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
 Aside.breathe()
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
# Known nests can move while a household is on the road. Only the
# explored part of the map is available to this particular kingdom.
static func route_hazards(state:Dictionary,team:int)->Dictionary:
 Aside.breathe()
 var blocked:Dictionary={}
 if team>=state.get("explored",[]).size():return blocked
 for site:Dictionary in state.get("mythicWorld",{}).get("sites",[]):
  if not state.explored[team].has(CityTerritory.key_of(site)):continue
  if not MythicRules.alive(site) or float(site.get("pacifiedUntil",0))>float(state.time):continue
  if MythicRules.Frontier.standing(site,team,float(state.time))>0:continue
  if MythicRules.Frontier.truce(site,team,float(state.time)):continue
  if site.kind in ["dragon","forest_spirit","stone_golem"] and team!=int(site.get("angerTeam",-1)):continue
  var radius:=float(MythicRules.Catalog.entry(site.kind).radius)
  if int(site.get("angerTeam",-1))>=0:radius=maxf(radius,1.25)
  if radius<=0.:continue
  radius=MythicRules.Tribes.range_for(site,team,radius)
  if site.kind=="orc" and not site.get("settled",false):radius+=1.
  var span:=floori(radius)
  for dy in range(-span,span+1):
   for dx in range(-span,span+1):
    if dx*dx+dy*dy<=radius*radius:blocked["%d:%d"%[int(site.c)+dx,int(site.r)+dy]]=true
 return blocked

# Keep simultaneous expeditions apart without claiming tiles in advance.
static func other_destinations(state:Dictionary,person:Dictionary)->Array:
 var reserved:=[]
 for other:Dictionary in state.get("settlers",[]):
  if is_same(other,person) or int(other.team)!=int(person.team):continue
  if other.get("aiSettlementGoal") is Dictionary:reserved.append(other.aiSettlementGoal)
  elif other.get("landed",false):reserved.append(other)
 return reserved

static func policy(time: float,age: int,cities: int,pending: int,pop: float,food: float,last: float,has_settlement: bool,frontier:=false) -> Dictionary:
 return GrowthBalance.settler_policy(time,age,cities,pending,pop,food,last,has_settlement,frontier)
static func recruit(state: Dictionary,city: Dictionary,frontier:=false) -> Dictionary:
 Aside.breathe()
 var team:=int(city.team);var age:=int(state.ages[team]);var towns:=0;var pending:=0;var stranded:=false
 for c in state.cities:
  if int(c.team)==team:towns+=1
 for settler in state.settlers:
  if int(settler.team)!=team:continue
  if settler.get("originCity")==city.id:return {}
  pending+=1
  # Allow one additional, paid expedition from a different town only
  # when one household has been stranded for ten minutes. It still
  # counts against the age's city limit and keeps all its own goods.
  if settler.has("isolatedSince") and float(state.time)-float(settler.isolatedSince)>=600. and settler.get("path",[]).is_empty():
   stranded=true
 if not state.has("aiSettlerLastAt"):state.aiSettlerLastAt={}
 var realm: Dictionary=city.economy.realms[team];var key:=str(team)
 if city.get("besieged",false) or realm.get("foodShortage",false) or realm.get("waterShortage",false) or realm.get("housingShortage",false):return {}
 var nearby_water:bool=city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false)
 if not nearby_water and float(realm.resources.get("water",0))<float(realm.pop):return {}
 var decision:=policy(float(state.time),age,towns+(1 if stranded else 0),pending-(1 if stranded else 0),float(realm.pop),Needs.food_total(realm.resources),float(state.aiSettlerLastAt.get(key,0)),"settlement" in state.research[team].known,frontier)
 if not decision.allow or state.get("singleCityScenarioV176",false):return {}
 # Do not let an expedition take the last logs and stone from its
 # home town. Buy the shortfall locally only when the whole order fits.
 var reserve:Dictionary=Market.Economy.DATA.data.buildings.house.cost
 var purchases:Dictionary={}
 # A housed founding town may use some of its spare logs if the next
 # shift is staffed. Keep the full reserve for an exhausted forest.
 var logs:=float(reserve.wood)
 if towns==1 and float(realm.get("housingCapacity",0))>=float(realm.pop)+2. and not state.get("singleCityScenarioV176",false):
  for b:Dictionary in preload("res://scripts/district_context.gd").all_buildings(city):
   if b.type=="lumber" and b.get("ready",false) and float(b.get("hp",0))>0. and float(b.get("assigned",0))>=1. and not b.get("disabled",false) and not b.get("timberExhausted",false) and not b.get("shopClosed",false) and not b.get("virtual",false):
    logs=minf(logs,3.)
    break
 for good:String in ["wood","stone"]:
  var missing:=maxf(0.,Settlement.RECRUIT_COST[good]+(logs if good=="wood" else float(reserve[good]))-float(realm.resources.get(good,0)))
  if missing>Market.available(city,good):return {}
  if missing>0:purchases[good]=missing
 if Market.basket(city,purchases)>Market.Economy.Taxes.funds(city):return {}
 for good:String in purchases:Market.buy(city,good,purchases[good])
 var result:=Settlement.recruit_settler(state,city)
 if result.has("settler"):
  result.settler.originCity=city.id
  state.aiSettlerLastAt[key]=state.time
  city.lastSettler=state.time
 return result
static func missing_resources(state: Dictionary,team: int,cell_at: Callable,shore: Callable) -> Array:
 Aside.breathe()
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
 Aside.breathe()
 var available:Dictionary=cell.get("deposits",{}).duplicate()
 for kind in city.get("countyResources",{}):
  if int(city.countyResources[kind])>0:available[kind]=true
 if shore:available.fish=true
 var resources: Array=[]
 for kind in missing:
  if available.get(kind,false) and int(AGE.get(kind,0))<=int(state.ages[city.team]):resources.append(kind)
 resources.sort_custom(func(a,b):return int(WEIGHT.get(a,18))>int(WEIGHT.get(b,18)))
 city.resourceSpecialization=resources
 var choices:=available.keys().filter(func(key):return available[key] and int(AGE.get(key,0))<=int(state.ages[city.team]))
 choices.sort_custom(func(a,b):return int(WEIGHT.get(a,18))>int(WEIGHT.get(b,18)))
 city.foundingSurvey={"purpose":resources[0] if not resources.is_empty() else (choices[0] if not choices.is_empty() else "trade"),"river":cell.get("river",false),"coast":shore}
 var era:=int(state.ages[city.team])
 city.specialtyEra=era
 var supplied:={}
 for neighbor:Dictionary in state.cities:
  if neighbor.team==city.team and neighbor.id!=city.id:
   var role:=str(neighbor.get("economicRole","trade"))
   supplied[role]=int(supplied.get(role,0))+1
 city.economicRole=regional_role(city,cell,resources,era,shore,supplied)
 for other in state.cities:
  if int(other.team)!=int(city.team) or int(other.id)==int(city.id):continue
  if not other.has("importRequests"):other.importRequests={}
  for resource in resources:
   if resource in ["stone","ore","copper","tin","clay","oil"]:other.importRequests[resource]=maxf(float(other.importRequests.get(resource,0)),16)

# A large county eventually contains nearly every resource. Compare nearby
# concentrations and the actual centre rather than taking the first deposit.
static func regional_role(city:Dictionary,cell:Dictionary,missing:Array,era:int,shore:bool,supplied:Dictionary={})->String:
 Aside.breathe()
 var county:Dictionary=city.get("countyResources",{})
 var local:Dictionary=cell.get("deposits",{})
 var roles:={"grain":"food","game":"food","wood":"timber","clay":"craft","copper":"industry","tin":"industry","ore":"industry","oil":"energy"}
 var weights:={"grain":1.6,"game":.6,"wood":1.,"clay":1.35,"copper":3.,"tin":3.,"ore":3.5,"oil":3.}
 var peak:=1.
 for key:String in roles:
  if int(AGE.get(key,0))<=era:peak=maxf(peak,float(county.get(key,0))*float(weights[key]))
 var scores:={"trade":2. if cell.get("river",false) else 0.}
 if shore:scores.port=8. if city.get("rulerOutlook")=="Merchant" or "fish" in missing else 5.
 for key:String in roles:
  if int(AGE.get(key,0))>era:continue
  var density:=float(county.get(key,0))*float(weights[key])/peak
  if density<=0. and not local.get(key,false):continue
  var value:=density*4.+(4. if local.get(key,false) else 0.)+(5. if key in missing else 0.)
  var role:String=roles[key]
  scores[role]=maxf(value,float(scores.get(role,0)))
 # Regional demand can favour a second viable industry over another
 # identical exporter, but cannot create a resource that is absent.
 var uses:={"farm":"food","pasture":"food","mill":"food","mason":"craft","pottery_kiln":"craft","saw":"timber","mine":"industry","tinmine":"industry","coppermine":"industry","dock":"port"}
 for b:Dictionary in city.get("economy",{}).get("buildings",[]):
  if not b.get("ready",false) or b.get("disabled",false) or not uses.has(b.type):continue
  var role:String=uses[b.type]
  if scores.has(role):scores[role]+=1.25
 for role:String in scores:
  if role=="trade":continue
  if int(supplied.get(role,0))>0:scores[role]*=.34
  if role=="industry" and era in [1,2]:scores[role]+=1.5
 if cell.get("river",false) and city.get("rulerOutlook")=="Merchant":scores.trade+=4.
 var best:="trade"
 for role:String in scores:
  if scores[role]>scores[best]:best=role
 return best
