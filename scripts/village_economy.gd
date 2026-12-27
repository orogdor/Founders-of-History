extends RefCounted

const District=preload("res://scripts/district_context.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Commutes=preload("res://scripts/resident_commutes.gd")
const Frontier=preload("res://scripts/frontier_control.gd")
const Move=preload("res://scripts/world_movement.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Defences=preload("res://scripts/fortification_profile.gd")

# Village population is a census of real residents by home address. Never add
# these people to realm.pop or charge them twice for food, taxes or education.
static func census(parent:Dictionary)->Dictionary:
 var result:={}
 for person:Dictionary in parent.get("residentLife",{}).get("people",[]):
  var home:Array=person.get("home",[])
  if home.size()<2:continue
  var offset:=Commutes.tile(Vector2(home[0],home[1]))
  var key:=District.key(Vector2i(parent.c,parent.r)+offset)
  result[key]=int(result.get(key,0))+1
 return result

static func total(stock:Dictionary)->float:
 var amount:=0.
 for value in stock.values():amount+=float(value)
 return amount

static func review(parent:Dictionary,now:float)->void:
 var residents:=census(parent)
 var weighted:=0.
 var happiness:=float(parent.get("wellbeing",{}).get("happiness",60.))
 var realm:Dictionary=parent.economy.realms[int(parent.team)]
 for key in parent.get("districts",{}):
  var ctx:Dictionary=parent.districts[key]
  var kind:=Rural.village_kind(parent,ctx)
  for house:Dictionary in ctx.economy.buildings:
   if house.type=="house":
    if kind.is_empty():house.erase("hamletKey")
    else:house.hamletKey=key
  if kind.is_empty():
   ctx.erase("village")
   continue
  var services:={}
  for b:Dictionary in ctx.economy.buildings:
   if b.get("virtual",false) or not b.get("ready",false) or b.get("disabled",false) or float(b.hp)<=0.:continue
   if b.type in ["inn","taberna"] and float(b.get("assigned",0.))>=.5:services["hospitality"]=true
   services[b.type]=true
  var guarded:=false
  for tower in Defences.TOWERS:
   if services.has(tower):guarded=true
  if not ctx.has("villageStore"):ctx.villageStore={}
  var blocked:=total(ctx.villageStore)>0. and now-float(ctx.get("lastCollection",now))>90.
  var mood:=happiness+(4. if guarded else 0.)+(4. if services.has("hospitality") else 0.)
  if not services.has("well") and realm.get("waterShortage",false):mood-=10.
  if blocked:mood-=8.
  if ctx.get("outpost",{}).get("held",false):mood-=18.
  if parent.get("besieged",false) and not guarded:mood-=12.
  var pop:=int(residents.get(key,0))
  mood=clampf(mood,0.,100.)
  ctx.village={"population":pop,"happiness":mood,"kind":kind,"guarded":guarded,"blocked":blocked,"limit":48. if services.has("warehouse") else 24. if kind=="Market town" else 12.}
  weighted+=(mood-happiness)*pop
 parent.villageAppeal=weighted/maxf(1.,float(realm.pop))

# Only public goods produced at permanent village workplaces enter the local
# store. The household already owns its private share and has paid its tax.
static func capacity(ctx:Dictionary,free:float)->float:
 if not ctx.has("village"):return free
 return minf(free,maxf(0.,float(ctx.village.limit)-total(ctx.villageStore)))

static func deposit(ctx:Dictionary,stock:Dictionary,key:String,amount:float)->void:
 if amount<=0.:return
 if ctx.has("village"):
  if ctx.villageStore.is_empty():ctx.lastCollection=ctx.economy.time
  ctx.villageStore[key]=float(ctx.villageStore.get(key,0.))+amount
 else:stock[key]=float(stock.get(key,0.))+amount

static func dispatch(state:Dictionary,parent:Dictionary,key:String,ctx:Dictionary,route:Callable)->void:
 if parent.get("besieged",false) or ctx.get("outpost",{}).get("held",false):return
 var store:Dictionary=ctx.get("villageStore",{})
 if store.is_empty() or float(state.time)<float(ctx.get("nextCollection",0.)):return
 ctx.nextCollection=float(state.time)+20.
 for wagon:Dictionary in state.villageWagons:
  if wagon.to==parent.id and wagon.origin==key:return
 var way:Variant=route.call(ctx,parent,int(parent.team),parent)
 if way==null or way.is_empty():return
 var load:={}
 var room:=16. if ctx.get("village",{}).get("kind","")=="Market town" else 8.
 for good in store.keys():
  var take:=minf(float(store[good]),room)
  if take<=0.:continue
  load[good]=take
  store[good]-=take
  if float(store[good])<=.000001:store.erase(good)
  room-=take
  if room<=0.:break
 if load.is_empty():return
 state.villageSequence=int(state.get("villageSequence",0))+1
 ctx.lastCollection=state.time
 state.villageWagons.append({"id":-int(state.villageSequence),"origin":key,"c":ctx.c,"r":ctx.r,"team":parent.team,"from":parent.id,"to":parent.id,"mode":"road","goods":load,"cargo":true,"path":way,"travelClock":0.,"travelDuration":0.})

static func receive(parent:Dictionary,cart:Dictionary,now:float)->void:
 if cart.goods.is_empty():return
 var realm:Dictionary=parent.economy.realms[int(parent.team)]
 var stock:Dictionary=realm.resources
 var stores:Variant=Economy.storage_counts(District.all_buildings(parent))
 for good in cart.goods.keys():
  var used:=Economy.food_storage_total(stock) if good in Economy.DATA.data.food_keys else float(stock.get(good,0.))
  var space:=maxf(0.,Economy.storage_limit_for_counts(stores,good)-used)
  var amount:=minf(space,float(cart.goods[good]))
  if amount<=0.:continue
  stock[good]=float(stock.get(good,0.))+amount
  cart.goods[good]-=amount
  if float(cart.goods[good])<=.000001:cart.goods.erase(good)
  parent.villageReceived=float(parent.get("villageReceived",0.))+amount
  parent.lastVillageDelivery={"at":now,"key":good,"amount":amount,"origin":cart.origin}
 if cart.goods.is_empty():parent.villageTrips=int(parent.get("villageTrips",0))+1

static func tick(state:Dictionary,dt:float,route:Callable,passable:Callable)->void:
 if dt<=0.:return
 var now:=float(state.time)
 if not state.has("villageWagons"):state.villageWagons=[]
 if now>=float(state.get("nextVillageReview",0.)):
  state.nextVillageReview=now+15.
  for parent:Dictionary in state.cities:
   if parent.get("districts",{}).is_empty():continue
   review(parent,now)
   for key:String in parent.districts:
    dispatch(state,parent,key,parent.districts[key],route)
 if state.villageWagons.is_empty():return
 var towns:={}
 for parent:Dictionary in state.cities:towns[int(parent.id)]=parent
 for cart:Dictionary in state.villageWagons.duplicate():
  var town:Dictionary=towns.get(int(cart.to),{})
  if town.is_empty() or int(town.team)!=int(cart.team):
   state.villageWagons.erase(cart)
   continue
  if now<float(cart.get("retry",0.)):continue
  if not cart.path.is_empty() and not passable.call(cart.path[0]):
   var way:Variant=route.call(cart,town,int(cart.team),town)
   if way==null or way.is_empty():
    cart.retry=now+15.
    continue
   cart.path=way
   cart.travelClock=0.
  if town.get("besieged",false) or (not cart.path.is_empty() and Frontier.blocked(state,int(cart.team),cart.path[0])):continue
  # A long update can span several links. Check each crossing and discard
  # surplus time at a blockade so a waiting cart cannot jump ahead later.
  var allowed:=func(step):return passable.call(step) and not Frontier.blocked(state,int(cart.team),step)
  Move.advance_settler(cart,dt,false,func(a,b):return Roads.road_boost(state,a,b,now),func(a,b):Roads.record_step(state,a,b,"caravan",now),allowed)
  if not cart.path.is_empty() and Frontier.blocked(state,int(cart.team),cart.path[0]):cart.travelClock=0.
  if not cart.path.is_empty():continue
  if int(cart.c)!=int(town.c) or int(cart.r)!=int(town.r):continue
  receive(town,cart,now)
  if cart.goods.is_empty():state.villageWagons.erase(cart)
  else:cart.retry=now+10.
