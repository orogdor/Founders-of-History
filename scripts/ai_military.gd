class_name AIMilitary
extends RefCounted
const Fortifications=preload("res://scripts/fortifications.gd")
const District=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Availability=preload("res://scripts/era_availability.gd")
const Recruitment=preload("res://scripts/military_recruitment.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Siege=preload("res://scripts/battle_siege.gd")
const RESEARCH=preload("res://data/research.json")
const Watch=preload("res://scripts/civic_watch.gd")
const Raids=preload("res://scripts/world_raids.gd")
const EXCLUDED=["scout","militia","stone_guard","transport","warship"]

static func combat(unit: Dictionary) -> bool:
 return float(unit.get("hp",0))>0 and unit.kind not in EXCLUDED
static func role(kind: String) -> String:
 var definition: Dictionary=Economy.DATA.data.troops.get(kind,{})
 if definition.has("role"):return definition.role
 if kind in ["archer","slinger","stone_guard","crossbowman","musketeer","rifleman","motorized"]:return "ranged"
 if kind in ["cavalry","knight","heavy_cavalry"]:return "cavalry"
 if kind in ["catapult","battering_ram","siege_tower"]:return "siege"
 return "melee"
static func choices(state: Dictionary,team: int,city: Dictionary) -> Array:
 var age:=int(state.ages[team]);var known: Array=state.research[team].known;var counts: Dictionary={};var actual:=0;var queued:=0
 for unit in state.units:
  if int(unit.team)==team and combat(unit):
   actual+=1;var r:=role(unit.kind);counts[r]=int(counts.get(r,0))+1
 for town in state.cities:
  if int(town.team)!=team:continue
  for job in town.get("training",[]):
   if job.get("ship",false) or job.kind=="scout":continue
   queued+=1;var r:=role(job.kind);counts[r]=int(counts.get(r,0))+1
 var weights: Dictionary={"melee":0.65,"ranged":0.35} if age<1 else {"melee":0.5,"ranged":0.3,"cavalry":0.2} if age<2 else {"melee":0.45,"ranged":0.3,"cavalry":0.2,"siege":0.05} if age<4 else {"melee":0.3,"ranged":0.4,"cavalry":0.2,"siege":0.1} if age<5 else {"ranged":0.65,"cavalry":0.2,"siege":0.15} if age<6 else {"ranged":0.65,"vehicle":0.2,"siege":0.15}
 var n:=actual+queued+1;var result: Array=[]
 var shared_economy: Dictionary=city.economy.duplicate();shared_economy.buildings=District.all_buildings(city)
 var town:={"buildings":shared_economy.buildings,"resources":city.economy.realms[team].resources}
 for kind in Economy.DATA.data.troops:
  var d: Dictionary=Economy.DATA.data.troops[kind]
  if kind in EXCLUDED or kind=="bronze_cavalry" or int(d.get("age",99))>age or Availability.unit_successor(state,team,kind,town)!=null:continue
  var tech: String=RESEARCH.data.unit_tech.get(kind,"")
  if not tech.is_empty() and tech not in known:continue
  var ready:=true
  for req in d.get("requires",[]):
   if not Economy.ready(shared_economy,team,req):ready=false;break
  if not ready:continue
  var r:=role(kind);var score: float=(float(weights.get(r,0.03))*n-int(counts.get(r,0)))*100+int(d.get("age",0))*8+float(d.get("dmg",0))*0.02
  result.append({"id":kind,"score":score})
 result.sort_custom(func(a,b):return a.id<b.id if absf(a.score-b.score)<0.0000001 else a.score>b.score)
 return result.map(func(entry):return entry.id)

# A rival assigns an existing soldier only when four mobile combat units
# remain and a ready wall in this town has no garrison.
static func station_wall(state: Dictionary,city: Dictionary) -> bool:
 var team:=int(city.team);var wall: Variant=null;var mobile:=0
 for building in city.economy.buildings:
  if building.type in ["palisade","stonewall"] and building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("disabled",false):wall=building;break
 if wall==null:return false
 for unit in state.units:
  if int(unit.team)==team and combat(unit) and not unit.get("garrison") is Dictionary:mobile+=1
 if mobile<4 or not Fortifications.guards(state,city,wall).is_empty():return false
 for source in state.units.size():
  var unit:Dictionary=state.units[source]
  if int(unit.team)!=team or not combat(unit) or unit.get("garrison") is Dictionary:continue
  for army in state.armies:
   if int(army.team)==team and int(army.get("id",0))==int(unit.get("armyId",0)) and int(army.c)==int(city.c) and int(army.r)==int(city.r) and army.get("path",[]).is_empty():
    return Fortifications.station(state,city,wall,source).has("ok")
 return false

static func emergency_recruit(state:Dictionary,city:Dictionary)->bool:
 var event:=Watch.nearby_route(state,city)
 if event.is_empty() or int(event.pressure)<=4 or int(event.hits)<1:return false
 var team:=int(city.team)
 var site:=Raids.raid_site(city,event)
 var guard:=Raids.defence(state,site,int(state.ages[team]),event)
 if guard.full:return false
 var stock:Dictionary=city.economy.realms[team].resources
 var pop:=float(city.economy.realms[team].pop)
 var jobs:Array=city.get("training",[])
 if pop<8.0 or Needs.food_total(stock)<maxf(14.0,pop*1.35) or jobs.size()>=2:return false
 var want:=ceili(maxf(0.0,float(event.pressure)-float(guard.civic))/2.0)
 if int(guard.military)+jobs.size()>=want:return false
 if float(city.get("civicRecruitAtV1",0.0))>float(state.time):return true
 for kind:String in choices(state,team,city):
  var cost:=Recruitment.troop_cost(Economy.DATA.data.troops[kind])
  if not Economy.can_afford(stock,cost) or float(stock.get("wood",0))-float(cost.get("wood",0))<10.0 or float(stock.get("stone",0))-float(cost.get("stone",0))<4.0:continue
  var result:=Recruitment.queue_land_unit(state,city,kind)
  if result.has("unit"):
   city.civicRecruitAtV1=float(state.time)+72.0
   return true
 return false

# A brief delay at a wagon stop is normal. After three missed issues
# slow new levies when a third of the mobile army is still going hungry.
static func supply_crisis(state:Dictionary,team:int,mobile:int)->bool:
 if mobile<5:return false
 var hungry:=0
 for army:Dictionary in state.get("armies",[]):
  if int(army.team)!=team or army.get("embarked")!=null or int(army.get("shortageReviews",0))<3:continue
  hungry+=int(army.get("hungry",0))
 return hungry*3>=mobile

static func tick(state: Dictionary,city: Dictionary) -> void:
 var team:=int(city.team);var age:=int(state.ages[team]);var realm: Dictionary=city.economy.realms[team];var stock: Dictionary=realm.resources
 if not state.has("aiRecruitAt"):state.aiRecruitAt={}
 var key:=str(team)
 if not state.aiRecruitAt.has(key):state.aiRecruitAt[key]=210.0
 var own:=0;var units: Array=[];var queued:=0;var war:=false
 for town in state.cities:
  if int(town.team)==team:
   own+=1
   for job in town.get("training",[]):
    if not job.get("ship",false) and job.get("upgradeSource")==null:queued+=1
  elif Diplomacy.at_war(state,team,int(town.team)):war=true
 for unit in state.units:
  if int(unit.team)==team and combat(unit) and not unit.get("garrison",false):units.append(unit)
 # Raids can draw on the wartime reserve, but several towns responding
 # to one prolonged raid must not recruit the entire civilian workforce.
 if units.size()+queued<GrowthBalance.army_capacity(own,age,true) and emergency_recruit(state,city):return
 station_wall(state,city)
 var warlike:=Diplomacy.outlook(state,team)=="Conqueror"
 if float(state.time)<float(state.aiRecruitAt[key]) or city.get("training",[]).size()>=2:return
 if float(realm.pop)<(12 if age==1 else 9 if warlike else 10) or (warlike and age==0 and units.size()>=4):return
 if realm.get("foodShortage",false) or realm.get("waterShortage",false):return
 if Needs.food_total(stock)<maxf(24,float(realm.pop)*(1.35 if age==1 else 2.)):return
 if not war and age>=1 and own>=2 and not city.get("besieged",false) and float(stock.get("wood",0))>=30. and float(state.time)>=float(state.get("scoutReplacement",{}).get(key,0)):
  var lost:=false
  var active:=false
  for u:Dictionary in state.units:
   if u.team!=team or u.kind!="scout":continue
   if float(u.hp)<=0.:lost=true
   else:active=true
  if lost and not active and not state.cities.any(func(t):return t.team==team and t.get("training",[]).any(func(job):return job.kind=="scout")):
   if Recruitment.queue_land_unit(state,city,"scout").has("unit"):
    if not state.has("scoutReplacement"):state.scoutReplacement={}
    state.scoutReplacement[key]=float(state.time)+900.
    state.aiRecruitAt[key]=float(state.time)+60.
    return
 var desired:=GrowthBalance.army_capacity(own,age,war)
 if warlike and age>0:desired+=2
 if not war and supply_crisis(state,team,units.size()):desired=units.size()
 for kind in choices(state,team,city):
  var d: Dictionary=Economy.DATA.data.troops[kind]
  var cost:=Recruitment.troop_cost(d)
  if not Economy.can_afford(stock,cost):continue
  if age==1 and not war and (float(stock.get("wood",0))-float(cost.get("wood",0))<12. or float(stock.get("stone",0))-float(cost.get("stone",0))<5.):continue
  var retrain_source:=-1
  for unit in units:
   if int(Economy.DATA.data.troops.get(unit.kind,{}).get("age",0))>=int(d.age):continue
   for army in state.armies:
    if int(army.team)==team and int(army.get("id",0))==int(unit.get("armyId",0)) and int(army.c)==int(city.c) and int(army.r)==int(city.r) and army.get("path",[]).is_empty():
     var source: int=state.units.find(unit);var already:=false
     for town in state.cities:
      for job in town.get("training",[]):
       if job.get("upgradeSource")!=null and int(job.upgradeSource)==source:already=true;break
     if not already:retrain_source=source;break
   if retrain_source>=0:break
  if retrain_source<0 and units.size()+queued>=desired:continue
  var result:=Recruitment.queue_retraining(state,city,retrain_source,kind) if retrain_source>=0 else Recruitment.queue_land_unit(state,city,kind)
  if not result.has("unit"):continue
  state.aiRecruitAt[key]=float(state.time)+(60 if age==1 else 85 if age==0 and warlike else 100 if age==0 else 90 if age<=3 else 75)
  return

static func protects_home(state:Dictionary,army:Dictionary)->bool:
 for city:Dictionary in state.cities:
  if int(city.team)!=int(army.team):continue
  var event:=Watch.nearby_route(state,city)
  if event.is_empty() or int(event.pressure)<=4:continue
  if int(army.get("civicDefendIdV1",-1))==int(city.id):return true
  if distance(city,army)<=1 or distance(Raids.raid_site(city,event),army)<=1:return true
 return false

static func reinforce_raid(state:Dictionary,team:int,find_path:Callable)->void:
 if not find_path.is_valid() or state.get("battle")!=null:return
 for city:Dictionary in state.cities:
  if int(city.team)!=team:continue
  var event:=Watch.nearby_route(state,city)
  if event.is_empty() or int(event.pressure)<=4 or int(event.hits)<1:continue
  var target:=Raids.raid_site(city,event)
  var guard:=Raids.defence(state,target,int(state.ages[team]),event)
  if guard.full:continue
  var candidates:Array=[]
  for army:Dictionary in state.armies:
   if int(army.team)!=team:continue
   if int(army.get("civicDefendIdV1",-1))==int(city.id) and not army.get("path",[]).is_empty():
    candidates.clear()
    break
   if army.get("embarked")!=null or not army.get("path",[]).is_empty() or distance(army,target)<=1 or distance(army,target)>10:continue
   if protects_home(state,army) and distance(army,city)>1:continue
   if state.units.any(func(unit):return combat(unit) and int(unit.team)==team and int(unit.get("armyId",-1))==int(army.get("id",-2)) and unit.get("garrison")==null):
    candidates.append(army)
  candidates.sort_custom(func(a,b):return distance(a,target)<distance(b,target))
  for army:Dictionary in candidates.slice(0,3):
   var path:Variant=find_path.call(army,target,team)
   if path is Array and not path.is_empty():
    army.path=path
    army.civicDefendIdV1=city.id
    return

# Seek the edge of the team's explored map. A city can fill the old
# seven-tile search window as it expands. Look farther before giving up.
static func scout(state:Dictionary,team:int,can_traverse:Callable,find_path:Callable,visible:Callable)->void:
 reinforce_raid(state,team,find_path)
 if float(state.time)<=360 or team<=0 or state.get("battle")!=null:return
 var scout_army:Dictionary={}
 var best:=4
 var units:={}
 for u:Dictionary in state.units:
  if int(u.team)!=team or float(u.get("hp",0))<=0. or u.get("garrison",false) or u.kind in ["transport","warship"]:continue
  var id:=int(u.get("armyId",0))
  if not units.has(id):units[id]={"total":0,"scout":false}
  units[id].total+=1
  if u.kind=="scout":units[id].scout=true
 for army:Dictionary in state.armies:
  if int(army.team)!=team or army.get("embarked")!=null or army.get("hiddenInBandV274",false):continue
  var roster:Dictionary=units.get(int(army.get("id",0)),{})
  if roster.is_empty() or roster.total>2 or int(army.get("hungry",0))>0:continue
  var score:=int(roster.total)-(3 if roster.scout else 0)
  if score>=best or protects_home(state,army):continue
  scout_army=army
  best=score
 if scout_army.is_empty() or not scout_army.get("path",[]).is_empty():return
 if not units[int(scout_army.get("id",0))].scout:
  # A small ordinary squad may patrol locally, but does not replace a
  # long-range scout or abandon a visible hostile approach.
  for city:Dictionary in state.cities:
   if int(city.team)!=team and visible.call(team,city):return
 var retry:=float(scout_army.get("scoutRetry",0))
 if retry>float(state.time):return
 var origin:=Vector2i(scout_army.c,scout_army.r)
 var explored:Dictionary=state.explored[team]
 var course:float=float(scout_army.get("scoutBearing",posmod(int(state.get("seed",0))+team*5,16)*TAU/16.))
 var bounds:=Rect2i(0,0,CampaignGrid.COLS,CampaignGrid.ROWS)
 var long_range:bool=units[int(scout_army.get("id",0))].scout
 # A long-range scout that has charted his surroundings strikes out farther
 # rather than circling, so distant realms eventually meet.
 for radius:int in ([5,9,15,23,35,50] if long_range else [5,8]):
  var options:=[]
  for i in 16:
   var bearing:=course+TAU*i/16.
   var tile:=origin+Vector2i((Vector2.from_angle(bearing)*radius).round())
   if not bounds.has_point(tile) or explored.has("%d:%d"%[tile.x,tile.y]):continue
   var target:={"c":tile.x,"r":tile.y}
   if not can_traverse.call(target):continue
   var gain:=0
   for offset:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
    var side:=tile+offset*2
    if bounds.has_point(side) and not explored.has("%d:%d"%[side.x,side.y]):gain+=1
   options.append({"tile":target,"heading":bearing,"score":gain+cos(bearing-course)})
  options.sort_custom(func(a,b):return a.score>b.score)
  for choice:Dictionary in options.slice(0,4):
   var route:Variant=find_path.call(scout_army,choice.tile,team)
   if not route is Array or route.is_empty() or route.size()>radius*2+3:continue
   scout_army.path=route
   scout_army.scoutBearing=fposmod(float(choice.heading),TAU)
   return
 scout_army.scoutBearing=fposmod(course+.61,TAU)
 scout_army.scoutRetry=float(state.time)+90.

static func distance(a: Dictionary,b: Dictionary) -> int:
 return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func seen(state: Dictionary,team: int,target: Dictionary) -> bool:
 return state.explored[team].has(str(int(target.c))+":"+str(int(target.r)))

static func plan_war(state: Dictionary,team: int,path:=Callable()) -> void:
 var warlike:=Diplomacy.outlook(state,team)=="Conqueror"
 if Diplomacy.outlook(state,team)=="Defender":return
 if not state.get("strategyPacingV125",true) or float(state.time)<=(maxf(3600,float(state.get("peaceUntilV276",0))) if warlike else 10800):return
 if not state.has("aiLastWarAt"):state.aiLastWarAt={}
 var key:=str(team);var last:=float(state.aiLastWarAt.get(key,0));var minimum:=5 if warlike else 8
 if not (warlike and last==0) and float(state.time)-last<=(5400 if warlike else 9000):return
 var mobile:=0;var own: Array=[];var rivals: Array=[]
 for unit in state.units:
  if int(unit.team)==team and combat(unit) and not unit.get("garrison",false) and float(unit.get("supplyPenalty",0))<12.:mobile+=1
 if mobile<minimum:return
 for city in state.cities:
  if int(city.team)==team:own.append(city)
  elif seen(state,team,city) and Diplomacy.can_declare(state,team,int(city.team)) and Diplomacy.relation(state,team,int(city.team))=="neutral":rivals.append(city)
 var candidate: Variant=null;var best:=42
 for city in rivals:
  for home in own:
   var d:=distance(home,city)
   if d>42:continue
   var specialist:bool=city.get("economicRole","trade") in ["industry","port","food"]
   var score:=d-(9 if specialist else 0)
   if score>=best:continue
   if path.is_valid():
    var route:Variant=path.call(home,city,team)
    if not route is Array or route.is_empty() or route.size()>52:continue
   best=score;candidate=city
 if candidate==null:return
 var enemy:=0
 for unit in state.units:
  if int(unit.team)==int(candidate.team) and combat(unit) and not unit.get("garrison",false):enemy+=1
 if mobile>=maxi(minimum,ceili(enemy*(0.6 if warlike else 0.75))):
  Diplomacy.set_relation(state,team,int(candidate.team),"war");state.aiLastWarAt[key]=state.time
  Diplomacy.claim(state,team,candidate)

static func plan_attack(state: Dictionary,team: int,find_path: Callable) -> void:
 if float(state.time)<float(state.get("aiPeaceUntil",540)) or state.get("battle")!=null:return
 var army: Variant=null;var strongest:=-1
 for candidate in state.armies:
  if int(candidate.team)!=team or protects_home(state,candidate) or int(candidate.get("hungry",0))>0:continue
  var n:=0
  for unit in state.units:
   if int(unit.team)==team and float(unit.get("hp",0))>0 and not unit.get("garrison",false) and int(unit.get("armyId",0))==int(candidate.get("id",0)):n+=1
  if n>strongest:army=candidate;strongest=n
 if army==null or army.get("embarked")!=null or not army.get("path",[]).is_empty() or strongest<3:return
 var targets: Array=[]
 for city in state.cities:
  # Target only siege layouts supported by the battle simulation.
  if Diplomacy.at_war(state,team,int(city.team)) and seen(state,team,city) and Siege.supported(city):targets.append(city)
 for settler in state.settlers:
  if settler.get("embarked")==null and Diplomacy.at_war(state,team,int(settler.team)) and seen(state,team,settler):targets.append(settler)
 var rank:=func(t):
  var treaty:=Diplomacy.terms(state,team,int(t.team))
  return distance(t,army)-(50 if t.has("economy") and treaty.get("claim")==t.id else 0)
 targets.sort_custom(func(a,b):return rank.call(a)<rank.call(b))
 if targets.is_empty():return
 var path: Variant=find_path.call(army,targets[0],team)
 if path is Array:army.path=path

