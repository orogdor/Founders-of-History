class_name MarketHouseholds
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Travelers=preload("res://scripts/district_builders.gd")
const HANDOVER_SECONDS := 0.8

# A household may fetch supplies from a market on a different city tile.
func tick(state: Dictionary,city: Dictionary,dt: float,context_at: Callable,nav_for: Callable,path_for: Callable) -> void:
 Aside.breathe()
 if dt<=0:return
 var contexts:=District.contexts(city);var houses: Array=[];var markets: Array=[]
 var stock: Dictionary=city.economy.realms[city.team].resources
 var occupancy:=Econ.household_occupancy(District.all_buildings(city),float(city.economy.realms[city.team].pop))
 # Occupied houses come back in the same order this loop visits them, so one
 # cursor finds each house's household (a scan per house grew with the square).
 var occupied: Array=[]
 for entry:Dictionary in occupancy:
  if entry.kind=="house":occupied.append(entry)
 var cursor:=0
 for ctx in contexts:
  if not ctx.world.has("workers"):ctx.world.workers={}
  var slot:=-1
  for b in ctx.economy.buildings:
   slot+=1
   if b.type=="house" and b.get("ready",false) and not b.get("virtual",false) and float(b.get("hp",0))>0:
    var occupants:=0.
    if cursor<occupied.size() and is_same(occupied[cursor].building,b):
     occupants=float(occupied[cursor].occupants);cursor+=1
    # Older saves filled every empty house, locking much of the town's food
    # away from its actual residents. Return only unoccupied pantry supplies.
    if occupants<=0:
     stock.bread=float(stock.get("bread",0))+maxf(0,float(b.get("foodHeld",0)));stock.water=float(stock.get("water",0))+maxf(0,float(b.get("waterHeld",0)))
     b.foodHeld=0.;b.waterHeld=0.
    houses.append({"ctx":ctx,"building":b,"occupants":occupants,"slot":slot})
   if b.type in ["market","trading_post","merchant_house"] and b.get("ready",false) and not b.get("virtual",false) and not b.get("disabled",false) and float(b.get("hp",0))>0 and float(b.get("assigned",0 if b.type=="merchant_house" else 1))>0.01:markets.append({"ctx":ctx,"building":b})
 if markets.is_empty():
  var returning := false
  for ctx in contexts:
   for id in ctx.world.workers:
    if not str(id).begins_with("shopper:"):continue
    var shopper: Dictionary = ctx.world.workers[id]
    if shopper.get("shoppingPhase")=="home" and float(shopper.get("carried",0))>0:returning=true
    else:
     clear_handover(shopper)
     shopper.visible=false;shopper.moving=false
  if not returning:return
 for index in mini(64,houses.size()):
  var home: Dictionary=houses[index].ctx;var house: Dictionary=houses[index].building
  var occupants:float=houses[index].occupants
  var food_target:=occupants*Econ.MEAL*2.;var water_target:=occupants*.45*2.
  var id: String="shopper:%d:%d:%d:%d" % [int(city.id),int(home.c),int(home.r),int(houses[index].slot)]
  var worker: Variant=null
  for ctx in contexts:
   if ctx.world.workers.has(id):worker=ctx.world.workers[id];break
  if occupants<=0 and (worker==null or float(worker.get("carried",0))<=0):
   if worker!=null:clear_handover(worker);worker.visible=false;worker.moving=false
   continue
  if markets.is_empty() and (worker==null or float(worker.get("carried",0))<=0):continue
  if worker==null:
   var initial: Dictionary={"workerKey":id};var nav: LocalNavigation=nav_for.call(home,initial)
   var point: Variant=nav.nearest(Nav.door(house))
   if point==null:continue
   worker={"x":point.x,"z":point.z,"c":home.c,"r":home.r,"team":city.team,"kind":"market_woman","workerKey":id,"visible":true,"shoppingPhase":"market","carried":0}
  worker.kind="market_woman";worker.visible=true;worker.team=city.team;worker.moving=false;worker.working=false;worker.action=null
  if worker.get("shoppingPhase")=="home" and float(worker.get("carried",0))>0:
   worker.status="Bringing food to the family"
   if Travelers.travel(state,worker,home,dt,context_at,nav_for,path_for):
    var nav: LocalNavigation=nav_for.call(home,worker)
    if nav.move(worker,Nav.door(house),dt,3.0,true):
     house.foodHeld=float(house.get("foodHeld",0))+float(worker.get("breadLoad",0));house.waterHeld=float(house.get("waterHeld",0))+float(worker.get("waterLoad",0))
     worker.carried=0;worker.breadLoad=0;worker.waterLoad=0;worker.shoppingPhase="market";worker.status="Took food home"
   Travelers.attach(city,worker,context_at);continue
  if float(house.get("foodHeld",0))>=food_target and float(house.get("waterHeld",0))>=water_target:
   clear_handover(worker)
   worker.status="At home";worker.carried=0
   if Travelers.travel(state,worker,home,dt,context_at,nav_for,path_for):
    var nav: LocalNavigation=nav_for.call(home,worker);nav.move(worker,Nav.door(house),dt,3.0,true)
   Travelers.attach(city,worker,context_at);continue
  var ordered:=markets.duplicate()
  ordered.sort_custom(func(a,b):
   var da:=absi(int(a.ctx.c)-int(home.c))+absi(int(a.ctx.r)-int(home.r))
   var db:=absi(int(b.ctx.c)-int(home.c))+absi(int(b.ctx.r)-int(home.r))
   if da!=db:return da<db
   var origin:=Vector2(house.x,house.z)
   return origin.distance_squared_to(Vector2(a.building.x,a.building.z))<origin.distance_squared_to(Vector2(b.building.x,b.building.z)))
  var market: Variant=null
  for choice in ordered:
   if is_same(choice.ctx,home) or path_for.call(worker,choice.ctx,int(worker.team))!=null:market=choice;break
  if market==null:
   clear_handover(worker)
   worker.status="No road to the market";Travelers.attach(city,worker,context_at);continue
  worker.status="Going to the merchant" if market.building.type=="merchant_house" else "Going to the market for food"
  if not Travelers.travel(state,worker,market.ctx,dt,context_at,nav_for,path_for):
   clear_handover(worker)
   Travelers.attach(city,worker,context_at);continue
  var nav: LocalNavigation=nav_for.call(market.ctx,worker)
  if not nav.move(worker,Nav.door(market.building),dt,3.0,true):
   clear_handover(worker)
   Travelers.attach(city,worker,context_at);continue
  var food_need:=minf(3,maxf(0,food_target-float(house.get("foodHeld",0))))
  var water_load:=minf(2,minf(maxf(0,water_target-float(house.get("waterHeld",0))),float(stock.get("water",0))))
  var food_available := food_need > 0.0 and Econ.DATA.data.food_keys.any(func(key):return float(stock.get(key,0))>0.0)
  if not food_available and water_load<0.01:
   clear_handover(worker)
   worker.status="The market has no food or water";Travelers.attach(city,worker,context_at);continue
  if not hand_over(worker,market,dt):
   Travelers.attach(city,worker,context_at);continue
  clear_handover(worker)
  var food_load:=Econ.Access.meal(stock,food_need,city.economy.realms[city.team],true)
  food_load+=Econ.take_food(stock,food_need-food_load)
  if food_load<0.01 and water_load<0.01:worker.status="The market has no food or water";Travelers.attach(city,worker,context_at);continue
  stock.water=float(stock.get("water",0))-water_load;worker.breadLoad=food_load;worker.waterLoad=water_load;worker.carried=food_load+water_load;worker.shoppingPhase="home";worker.status="Bought food and water"
  Travelers.attach(city,worker,context_at)


static func clear_handover(worker: Dictionary) -> void:
 worker.erase("marketHandover")
 worker.erase("marketHandoverTime")


static func hand_over(worker: Dictionary, market: Dictionary, dt: float) -> bool:
 Aside.breathe()
 var building: Dictionary = market.building
 var context: Dictionary = market.ctx
 var site := "%d:%d:%s:%s:%s" % [int(context.c),int(context.r),building.type,str(building.x),str(building.z)]
 if worker.get("marketHandover","") != site:
  worker.marketHandover = site
  worker.marketHandoverTime = 0.0
 else:
  worker.marketHandoverTime = float(worker.get("marketHandoverTime",0.0)) + dt
 if float(worker.marketHandoverTime) >= HANDOVER_SECONDS:
  return true
 worker.moving = false
 worker.working = true
 worker.action = "trade"
 worker.heading = atan2(float(building.x)-float(worker.x),float(building.z)-float(worker.z))
 worker.status = "Collecting goods from the merchant" if building.type=="merchant_house" else "Collecting goods at the market"
 return false
