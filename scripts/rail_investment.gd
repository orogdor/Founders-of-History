extends RefCounted
## Survey one domestic corridor at a time. This is a timed procurement
## request, never a loan, a placement permission or a free building.
const Data=preload("res://data/economy.json")
const Research=preload("res://data/research.json")
const Growth=preload("res://scripts/ai_growth_policy.gd")
const District=preload("res://scripts/district_context.gd")
const CHAIN:=["smelter","steelworks","engineworks","railstation"]
const REVIEW:=120.

static func active(state:Dictionary,city:Dictionary)->Dictionary:
 var plan:Dictionary=city.get("railPlan",{})
 if plan.is_empty() or city.team<=0 or city.team!=plan.team or float(state.time)>=float(plan.until):return {}
 if city.get("besieged",false) or city.get("tradeDisabled",false):return {}
 var realm:Dictionary=city.economy.realms[city.team]
 if realm.get("foodShortage",false) or realm.get("waterShortage",false) or realm.get("needsShortage",false):return {}
 if state.get("railLinks",{}).has("%d:%d"%[mini(city.id,plan.peer),maxi(city.id,plan.peer)]):return {}
 # A paid order already holds its construction materials. Drop the
 # completed request now, even before the next municipal review.
 if not plan.work.is_empty():
  for ctx:Dictionary in District.contexts(city):
   if int(ctx.get("team",city.team))!=int(city.team):continue
   for b:Dictionary in ctx.economy.buildings:
    if b.type==plan.work and float(b.get("hp",0))>0. and not b.get("virtual",false):return {}
 for peer:Dictionary in state.cities:
  if peer.id==plan.peer and peer.team==city.team and not peer.get("besieged",false) and not peer.get("tradeDisabled",false):return plan
 return {}

static func owned_works(city:Dictionary)->Array:
 var buildings:=[]
 for ctx:Dictionary in District.contexts(city):
  if int(ctx.get("team",city.team))!=int(city.team):continue
  for b:Dictionary in ctx.economy.buildings:
   if not b.get("virtual",false) and int(b.get("team",city.team))==int(city.team) and not b.get("disabled",false) and not b.get("shopClosed",false):
    buildings.append(b)
 return buildings

# A smelting town may become the second industrial centre. Respect local
# queues and exclude damaged, foreign or shuttered works from the forecast.
static func candidate(city:Dictionary,known:Array)->Dictionary:
 var team:=int(city.team)
 var realm:Dictionary=city.economy.realms[team]
 if float(realm.pop)<Growth.minimum_population("railstation") or city.get("besieged",false) or city.get("tradeDisabled",false):return {}
 if realm.get("foodShortage",false) or realm.get("waterShortage",false) or realm.get("needsShortage",false):return {}
 var stage:=-1
 var closed:={}
 var backlog:=0
 for ctx:Dictionary in District.contexts(city):
  if int(ctx.get("team",team))!=team:continue
  for b:Dictionary in ctx.economy.buildings:
   if b.get("virtual",false) or int(b.get("team",team))!=team or float(b.get("hp",0))<=0.:continue
   if not b.get("ready",false):backlog+=1
   if b.type not in CHAIN:continue
   if b.get("disabled",false) or b.get("shopClosed",false):
    closed[b.type]=true
    continue
   stage=maxi(stage,CHAIN.find(b.type))
 if stage<0 or backlog>=5:return {}
 var work:String=CHAIN[stage+1] if stage<CHAIN.size()-1 else ""
 if not work.is_empty() and (closed.has(work) or Research.data.build_tech.get(work,"") not in known):return {}
 return {"city":city,"stage":stage,"work":work,"backlog":backlog}

static func request(site:Dictionary,peer:Dictionary,shares:Dictionary,until:float)->void:
 var city:Dictionary=site.city
 var target:Dictionary=Data.data.buildings[site.work].cost.duplicate() if not site.work.is_empty() else {}
 # A paid order already includes the terminal itself. Only the track
 # remains. Reserve the transition and the ordinary civic stone floor.
 if site.stage>=2:
  for key:String in shares:target[key]=float(target.get(key,0))+float(shares[key])
 for key:String in target:
  target[key]+=maxf(15. if key=="stone" else 0.,float(city.get("transitionReserve",{}).get(key,0.)))
 city.railPlan={"team":city.team,"peer":peer.city.id,"work":site.work,"target":target,"until":until}

static func survey(host,team:int,span:int,track_cost:Callable)->void:
 var state:Dictionary=host.game
 if team<=0 or int(state.ages[team])<5 or "railways" not in state.research[team].known:return
 var key:=str(team)
 if float(state.get("railSurveyAt",{}).get(key,0))>float(state.time):return
 if not state.has("railSurveyAt"):state.railSurveyAt={}
 state.railSurveyAt[key]=float(state.time)+REVIEW
 var sites:=[]
 for index in state.cities.size():
  var city:Dictionary=state.cities[index]
  if int(city.team)!=team:continue
  city.erase("railPlan")
  var site:=candidate(city,state.research[team].known)
  if not site.is_empty():site.index=index;sites.append(site)
 sites.sort_custom(func(a,b):return a.stage>b.stage if a.stage!=b.stage else a.backlog<b.backlog)
 # Avoid an all-pairs path search each tick. Use the same merchant path
 # and city order as construction, including detours around water.
 var best:={}
 var score:=-INF
 for i in mini(6,sites.size()):
  var left:Dictionary=sites[i]
  for j in range(i+1,mini(6,sites.size())):
   var right:Dictionary=sites[j]
   var a:Dictionary=left.city
   var b:Dictionary=right.city
   if state.get("railLinks",{}).has("%d:%d"%[mini(a.id,b.id),maxi(a.id,b.id)]):continue
   var distance:=absi(int(a.c-b.c))+absi(int(a.r-b.r))
   if distance==0 or distance>span:continue
   var forward:bool=left.index<right.index
   var path:Variant=host.merchant_land_path(a,b,team) if forward else host.merchant_land_path(b,a,team)
   if not path is Array or path.is_empty() or path.size()>span:continue
   var value:=100.*float(left.stage+right.stage)-float(path.size())-float(left.backlog+right.backlog)*3.
   if value>score:
    score=value
    best={"left":left,"right":right,"length":path.size()}
 if best.is_empty():return
 var cost:Dictionary=track_cost.call(best.length)
 var first:={}
 var second:={}
 for item:String in cost:
  first[item]=cost[item] if best.left.stage>best.right.stage else ceili(float(cost[item])*.5)
  second[item]=cost[item]-first[item]
 var until:=float(state.time)+REVIEW+45.
 request(best.left,best.right,first,until)
 request(best.right,best.left,second,until)
