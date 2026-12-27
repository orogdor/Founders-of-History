extends RefCounted

const Relations=preload("res://scripts/diplomacy_rules.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const History=preload("res://scripts/world_annals.gd")

static func blocked(state:Dictionary,team:int,step:Dictionary)->bool:
 var enemy:=int(state.get("checkpoints",{}).get("%d:%d"%[step.c,step.r],-1))
 return enemy>=0 and enemy!=team and Relations.at_war(state,team,enemy)

static func integrate(city:Dictionary,seconds:float)->void:
 var culture:Dictionary=city.get("occupation",{})
 if culture.is_empty():return
 var realm:Dictionary=city.economy.realms[int(city.team)]
 var safe:bool=not city.get("besieged",false) and not realm.get("foodShortage",false)
 var mood:=float(city.get("wellbeing",{}).get("happiness",60.))
 var change:=(1. if mood>=50. else .35) if safe else -.25
 culture.acceptance=clampf(float(culture.acceptance)+seconds*change/2400.,0.,1.)
 city.resistance=1.-float(culture.acceptance)
 if city.resistance<=0.:city.erase("occupation")

# Occupying a village controls the supply depot. Legal ownership and local
# families stay with the county until its town actually changes hands.
static func control(state:Dictionary,town:Dictionary,key:String,site:Dictionary,guards:Dictionary)->void:
 var current:Dictionary=site.get("outpost",{})
 var side:=int(guards.get("team",-1))
 var strength:=int(guards.get("count",0))
 var town_side:=int(town.team)
 if not current.is_empty() and (side==town_side or not Relations.at_war(state,town_side,current.team) or (side!=current.team and float(state.time)>=float(current.until))):
  History.record(state,{"kind":"Village liberated","name":town.name+" · "+key,"teams":[town_side]})
  site.erase("outpost")
  current={}
 if side<0 or side==town_side or not Relations.at_war(state,town_side,side):return
 if strength<(4 if site.village.guarded else 2):return
 if current.is_empty() or current.team!=side:
  current={"team":side,"since":state.time,"held":false}
  site.outpost=current
 current.until=float(state.time)+(180. if current.held else 16.)
 if not current.held and float(state.time)-float(current.since)>=45.:
  current.held=true
  current.until=float(state.time)+180.
  History.record(state,{"kind":"Village occupied","name":town.name+" · "+key,"teams":[town_side,side]})
 if float(site.get("raidedUntil",0.))>float(state.time):return
 var food:=0.
 for good in ["bread","berries","fish","meat"]:
  var take:=minf(float(site.villageStore.get(good,0.)),float(strength)*2.-food)
  if take<=0.:continue
  food+=take
  site.villageStore[good]-=take
  if site.villageStore[good]<=.00001:site.villageStore.erase(good)
 if food>0.:
  for unit in guards.units:unit.rations=float(unit.get("rations",0.))+food/strength
  site.raidedUntil=float(state.time)+300.
  History.record(state,{"kind":"Village raid","name":town.name+" · "+key,"teams":[side,town_side],"food":food})

static func tick(state:Dictionary)->void:
 var now:=float(state.time)
 if now<float(state.get("borderReview",0.)):return
 state.borderReview=now+15.
 var posts:={}
 state.checkpoints={}
 if not Relations.peace(state):
  for army:Dictionary in state.get("armies",[]):
   if army.get("embarked")!=null or int(army.get("hungry",0))>0:continue
   var units:=Supply.troops(state,army)
   if units.size()<2:continue
   var key:="%d:%d"%[army.c,army.r]
   if posts.has(key) and posts[key].count>=units.size():continue
   posts[key]={"team":army.team,"count":units.size(),"units":units}
   state.checkpoints[key]=army.team
 for town:Dictionary in state.cities:
  integrate(town,15.)
  for key in town.get("districts",{}):
   var site:Dictionary=town.districts[key]
   if site.has("village") and (posts.has(key) or site.has("outpost")):control(state,town,key,site,posts.get(key,{}))
