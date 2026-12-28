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

# County depots grow through real deliveries. Re-evaluate the facilities
# at each review, so a ruined or closed freight yard loses its bonus.
static func freight(services:Dictionary,age:int,trips:int,market:bool)->Dictionary:
 var payload:=16. if market else 8.
 var space:=48. if services.has("warehouse") else 24. if market else 12.
 var stage:=0
 if age>=3 and trips>=2 and services.has("hospitality"):stage=1
 if age>=4 and trips>=4 and services.has("exchange"):stage=2
 if age>=5 and trips>=6 and services.has("railstation") and services.has("warehouse"):stage=3
 if age>=6 and trips>=8 and services.has("road_depot") and services.has("warehouse"):stage=4
 return {"stage":stage,"payload":payload+stage*4.,"limit":space+stage*8.}

static func review(parent:Dictionary,now:float,age:int=-1)->void:
 if age<0:age=int(parent.get("reviewEra",0))
 # Railway stations belong in town. A county warehouse can consolidate
 # loads bound for that staffed station without building rails in a field.
 var station:bool=age>=5 and parent.economy.buildings.any(func(b):return b.type=="railstation" and Economy.Access.open(b))
 var residents:=census(parent)
 var weighted:=0.
 var happiness:=float(parent.get("wellbeing",{}).get("happiness",60.))
 var realm:Dictionary=parent.economy.realms[int(parent.team)]
 for key in parent.get("districts",{}):
  var ctx:Dictionary=parent.districts[key]
  var kind:=Rural.village_kind(parent,ctx)
  var idle:=kind=="Village" and Rural.active_village(parent,ctx).is_empty()
  for house:Dictionary in ctx.economy.buildings:
   if not idle and not kind.is_empty() and age>=3 and house.type in ["farm","orchard","vegetable_garden","spice_garden","pasture","coffee_farm","forester","quarry"]:
    house.villageSource=key
   else:house.erase("villageSource")
   if house.type=="house":
    if kind.is_empty():house.erase("hamletKey")
    else:house.hamletKey=key
  if kind.is_empty():
   ctx.erase("village")
   continue
  var services:={}
  if station:services.railstation=true
  for b:Dictionary in ctx.economy.buildings:
   if b.get("virtual",false) or not b.get("ready",false) or b.get("disabled",false) or float(b.hp)<=0.:continue
   if b.type in ["inn","taberna"] and float(b.get("assigned",0.))>=.5:services["hospitality"]=true
   if b.type in ["trade_yard","merchant_house","market","trading_post"] and float(b.get("assigned",0.))>=.25:services["exchange"]=true
   if b.type in ["railstation","road_depot"] and float(b.get("assigned",0.))<.25:continue
   services[b.type]=true
  var guarded:=false
  for tower in Defences.TOWERS:
   if services.has(tower):guarded=true
  if not ctx.has("villageStore"):ctx.villageStore={}
  var blocked:=total(ctx.villageStore)>0. and now-float(ctx.get("lastCollection",now))>90.
  var mood:=happiness+(4. if guarded else 0.)+(4. if services.has("hospitality") else 0.)
  if not services.has("well") and realm.get("waterShortage",false):mood-=10.
  if blocked:mood-=8.
  if preload("res://scripts/mythic_frontier.gd").disrupted(ctx,int(parent.team),now):mood-=6.
  if ctx.get("outpost",{}).get("held",false):mood-=18.
  if parent.get("besieged",false) and not guarded:mood-=12.
  var pop:=int(residents.get(key,0))
  mood=clampf(mood,0.,100.)
  var trips:=int(ctx.get("completedCollections",0))
  var since:=float(ctx.get("village",{}).get("idleSince",now))
  ctx.village=freight(services,age,trips,kind=="Market town")
  if idle:ctx.village.idleSince=since
  ctx.village.merge({"population":pop,"happiness":mood,"kind":kind,"guarded":guarded,"blocked":blocked,"deliveries":trips})
  weighted+=(mood-happiness)*pop
 parent.villageAppeal=weighted/maxf(1.,float(realm.pop))

# Only public goods produced at permanent village workplaces enter the local
# store. The household already owns its private share and has paid its tax.
static func capacity(ctx:Dictionary,free:float)->float:
 if not ctx.has("village"):return free
 return minf(free,maxf(0.,float(ctx.village.limit)-total(ctx.villageStore)))

static func deposit(ctx:Dictionary,stock:Dictionary,key:String,amount:float)->void:
 if amount<=0.:return
 if ctx.has("village") and key not in ["power","gold"]:
  if ctx.villageStore.is_empty():ctx.lastCollection=ctx.economy.time
  ctx.villageStore[key]=float(ctx.villageStore.get(key,0.))+amount
 else:stock[key]=float(stock.get(key,0.))+amount

# Reserve physical space once for all county wagons, including a shared
# cellar for food. Skip a full stock line instead of trapping an entire
# mixed shipment at the gate while workshops run out of other inputs.
static func load_for(state:Dictionary,parent:Dictionary,store:Dictionary,room:float)->Dictionary:
 var stock:Dictionary=parent.economy.realms[int(parent.team)].resources
 var counts:=Economy.storage_counts(District.all_buildings(parent))
 var incoming:=Economy.Access.incoming_goods(state,parent)
 var cellar:=Economy.storage_limit_for_counts(counts,"bread")-Economy.food_storage_total(stock)-Economy.food_storage_total(incoming)
 var urgency:Dictionary={}
 var items:=store.keys()
 for item:String in items:
  var target:=maxf(float(parent.get("transitionReserve",{}).get(item,0)),float(parent.get("marketInputs",{}).get(item,0)))
  target=maxf(target,float(parent.get("importRequests",{}).get(item,0)))
  var held:=maxf(0.,float(stock.get(item,0))+float(incoming.get(item,0)))
  var shortage:=maxf(0.,target-held)/maxf(1.,target)
  var famine:bool=parent.economy.realms[int(parent.team)].get("foodShortage",false) and item in Economy.DATA.data.food_keys
  urgency[item]=(2. if famine else 0.)+shortage+1./(held+1.)
 items.sort_custom(func(a,b):return urgency[a]>urgency[b] if urgency[a]!=urgency[b] else a<b)
 var load:={}
 for good:String in items:
  var food:=good in Economy.DATA.data.food_keys
  var free:=cellar if food else Economy.storage_limit_for_counts(counts,good)-float(stock.get(good,0))-float(incoming.get(good,0))
  var take:=minf(float(store[good]),minf(free,room))
  if take<=0.:continue
  load[good]=take
  if food:cellar-=take
  room-=take
  if room<=0.:break
 return load

static func dispatch(state:Dictionary,parent:Dictionary,key:String,ctx:Dictionary,route:Callable)->void:
 if parent.get("besieged",false) or ctx.get("outpost",{}).get("held",false):return
 var store:Dictionary=ctx.get("villageStore",{})
 if store.is_empty() or float(state.time)<float(ctx.get("nextCollection",0.)):return
 ctx.nextCollection=float(state.time)+20.
 for wagon:Dictionary in state.villageWagons:
  if wagon.to==parent.id and wagon.origin==key:return
 var village:Dictionary=ctx.get("village",{})
 var room:=float(village.get("payload",16. if village.get("kind")=="Market town" else 8.))
 var load:=load_for(state,parent,store,room)
 if load.is_empty():return
 var way:Variant=route.call(ctx,parent,int(parent.team),parent)
 if way==null or way.is_empty():return
 for good:String in load:
  store[good]-=load[good]
  if float(store[good])<=.000001:store.erase(good)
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
 if cart.goods.is_empty():
  parent.villageTrips=int(parent.get("villageTrips",0))+1
  var origin:Dictionary=parent.get("districts",{}).get(cart.origin,{})
  if not origin.is_empty():origin.completedCollections=int(origin.get("completedCollections",0))+1

static func tick(state:Dictionary,dt:float,route:Callable,passable:Callable)->void:
 if dt<=0.:return
 var now:=float(state.time)
 if not state.has("villageWagons"):state.villageWagons=[]
 if now>=float(state.get("nextVillageReview",0.)):
  state.nextVillageReview=now+15.
  for parent:Dictionary in state.cities:
   if parent.get("districts",{}).is_empty():continue
   review(parent,now,int(state.ages[parent.team]))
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
  Move.advance_settler(cart,dt,false,func(a,b):return Roads.freight_boost(state,a,b,now,int(cart.team)),func(a,b):Roads.record_step(state,a,b,"caravan",now),allowed)
  if not cart.path.is_empty() and Frontier.blocked(state,int(cart.team),cart.path[0]):cart.travelClock=0.
  if not cart.path.is_empty():continue
  if int(cart.c)!=int(town.c) or int(cart.r)!=int(town.r):continue
  receive(town,cart,now)
  if cart.goods.is_empty():state.villageWagons.erase(cart)
  else:cart.retry=now+10.
