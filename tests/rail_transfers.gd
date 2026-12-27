extends SceneTree

const PanelRoutes=preload("res://scripts/trade_panel.gd")
const Freight=preload("res://scripts/modern_freight.gd")
const Econ=preload("res://scripts/economy_rules.gd")
var checks:=0
var failures:=0
var closed:={}

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func town(id:int,c:int,r:int)->Dictionary:
 var economy:=Econ.initial_state(3,"inland",2)
 economy.buildings=[]
 for kind in ["hall","warehouse","railstation"]:
  economy.buildings.append({"type":kind,"team":1,"ready":true,"hp":100.,"assigned":1.,"x":1.,"z":1.})
 economy.realms[1].pop=15.
 economy.realms[1].resources={"steel":100.,"machines":100.,"wood":50.}
 return {"id":id,"team":1,"c":c,"r":r,"economy":economy,"districts":{}}

func world(cities:Array)->Dictionary:
 closed.clear()
 return {"cities":cities,"time":0.,"ages":[0,5],"research":[{},{"known":["railways"]}],"shipments":[],"railLinks":{}}

func permit(team:int,p:Dictionary)->bool:
 return team==1 and not closed.has(Vector2i(p.c,p.r))

func path(a:Dictionary,b:Dictionary,_team:int)->Array:
 var result:=[]
 var p:=Vector2i(a.c,a.r)
 while p.x!=int(b.c):
  p.x+=signi(int(b.c)-p.x)
  result.append({"c":p.x,"r":p.y})
 while p.y!=int(b.r):
  p.y+=signi(int(b.r)-p.y)
  result.append({"c":p.x,"r":p.y})
 return result

func add_link(game:Dictionary,a:Dictionary,b:Dictionary)->void:
 var tiles:=[{"c":a.c,"r":a.r}]
 tiles.append_array(path(a,b,1))
 game.railLinks[Freight.link_key(a,b)]={"from":a.id,"to":b.id,"team":1,"tiles":tiles}

func transfers()->void:
 var a:=town(1,3,5)
 var b:=town(2,33,5)
 var c:=town(3,63,5)
 var game:=world([a,b,c])
 check(Freight.build_rails(game,path)==2,"Two 30-tile tracks fit, a direct 60-tile track does not")
 var forward:Variant=Freight.rail_route(game,a,c,permit)
 var backward:Variant=Freight.rail_route(game,c,a,permit)
 check(forward==path(a,c,1),"Forward itinerary omits the origin and visits the interchange once")
 check(backward==path(c,a,1),"Both links work in reverse")
 check(Freight.rail_route(game,a,a,permit)==null,"No self shipment")
 if forward is Array and not forward.is_empty():
  forward[0].c=1000
  check(Freight.rail_route(game,a,c,permit)==path(a,c,1),"A moving cargo cannot mutate stored alignment")
 var train:=Freight.router(game,permit).call(a,c) as Dictionary
 train.merge({"team":1,"from":1,"to":3,"c":3,"r":5})
 var continuous:=train.duplicate(true)
 Freight.advance(game,train,45.75,permit)
 for i in 183:Freight.advance(game,continuous,.25,permit)
 check(train==continuous and train.c==48 and train.railStops[0].left==15,"Catch up over a transfer in one long step")
 closed[Vector2i(59,5)]=true
 Freight.advance(game,train,15.,permit)
 check(train.blocked and train.c==58,"A long catch-up cannot skip a blocked edge")
 closed.clear()
 var station:Dictionary=b.economy.buildings.back()
 for key:String in ["disabled","virtual","shopClosed"]:
  station[key]=true
  check(Freight.rail_route(game,a,c,permit)==null,"Reject an unavailable transfer station: "+key)
  station.erase(key)
 station.hp=0.
 check(Freight.rail_route(game,a,c,permit)==null,"Destroyed transfer station closes the itinerary")
 station.hp=100.
 station.ready=false
 check(Freight.rail_route(game,a,c,permit)==null,"Pending construction is not a station")
 station.ready=true
 station.team=2
 check(Freight.rail_route(game,a,c,permit)==null,"Hostile building on a domestic tile is unavailable")
 station.team=1
 b.team=2
 check(Freight.rail_route(game,a,c,permit)==null,"A captured town breaks its old domestic transfer")
 b.team=1
 b.tradeDisabled=true
 check(Freight.rail_route(game,a,c,permit)==null,"No transfer at a closed trading town")
 b.tradeDisabled=false
 b.besieged=true
 check(Freight.rail_route(game,a,c,permit)==null,"No transfer during siege")
 b.besieged=false
 game.cities=[a,c]
 check(Freight.rail_route(game,a,c,permit)==null,"Orphaned track cannot create a missing station")
 game.cities=[a,b,c]
 var first:Dictionary=game.railLinks[Freight.link_key(a,b)]
 first.team=2
 check(Freight.rail_route(game,a,c,permit)==null,"Foreign-owned links cannot be used")
 first.team=1
 var original:Array=first.tiles.duplicate(true)
 first.tiles[1]={"c":12,"r":5}
 check(Freight.rail_route(game,a,c,permit)==null,"A discontinuous recorded track cannot teleport freight")
 first.tiles[1]=null
 check(Freight.rail_route(game,a,c,permit)==null,"A malformed point invalidates only its track")
 first.tiles=original
 b.c=32
 check(Freight.rail_route(game,a,c,permit)==null,"Stale link endpoints are rejected")
 b.c=33
 closed[Vector2i(16,5)]=true
 check(Freight.rail_route(game,a,c,permit)==null,"A closed ford blocks transfer even beyond the first tile")
 closed.clear()
 var restored:Dictionary=JSON.parse_string(JSON.stringify(game.railLinks))
 game.railLinks=restored
 check(Freight.rail_route(game,a,c,permit)==path(a,c,1),"JSON numeric coordinates survive reload")
 for city:Dictionary in game.cities:
  city.economy.realms[1].resources.steel=0.
  city.economy.realms[1].resources.machines=0.
 a.economy.realms[1].resources.wood=100.
 c.economy.realms[1].resources.wood=0.
 check(Freight.plan(game,permit)==1,"Normal dispatch finds a remote town via an interchange")
 if game.shipments.size()!=1:return
 var cargo:Dictionary=game.shipments[0]
 check(cargo.mode=="rail" and cargo.path.size()==60 and cargo.to==c.id,"Dispatch uses the full rail itinerary")
 for i in 60:
  game.time+=1.
  Freight.advance(game,cargo,1.,permit)
 check(cargo.c==c.c and cargo.r==c.r and cargo.path.is_empty(),"Train finishes in 60 seconds with no extra interchange step")
 Freight.receive(game,cargo,path,permit)
 check(game.shipments.is_empty() and c.economy.realms[1].resources.wood>0.,"Final town receives the freight")
 check(is_equal_approx(a.economy.realms[1].resources.wood+c.economy.realms[1].resources.wood,100.),"No cargo duplication in transfer")

func alternatives()->void:
 var a:=town(1,2,2)
 var b:=town(2,5,2)
 var c:=town(3,8,2)
 var d:=town(4,2,4)
 var game:=world([a,b,c,d])
 add_link(game,a,d)
 add_link(game,d,c)
 add_link(game,b,a)
 add_link(game,b,c)
 check(Freight.rail_route(game,a,c,permit)==path(a,c,1),"Least time wins over link insertion order")
 closed[Vector2i(5,2)]=true
 var detour:=path(a,d,1)
 detour.append_array(path(d,c,1))
 check(Freight.rail_route(game,a,c,permit)==detour,"Closed short link selects the longer line")
 closed[Vector2i(2,3)]=true
 check(Freight.rail_route(game,a,c,permit)==null,"All routes blocked returns no itinerary")
 closed.clear()
 check(Freight.rail_route(game,a,c,permit)==path(a,c,1),"Next pass discovers reopened track")

func funding()->void:
 var a:=town(1,2,5)
 var b:=town(2,8,5)
 var game:=world([a,b])
 var left:Dictionary=a.economy.realms[1].resources
 var right:Dictionary=b.economy.realms[1].resources
 left.steel=39.
 left.stone=200.
 check(Freight.rail_shares(a,b,6,true,false).is_empty(),"A partner cannot pay for an unaffordable terminal")
 left.steel=50.
 left.stone=94.
 check(Freight.rail_shares(a,b,6,true,false).is_empty(),"A station needs its own masonry before track is quoted")
 left.stone=100.
 a.transitionReserve={"stone":6.}
 check(Freight.rail_shares(a,b,6,true,false).is_empty(),"A station's own reserve is protected")
 a.transitionReserve={}
 left.steel=0.
 left.machines=0.
 right.steel=8.
 right.machines=3.
 check(Freight.build_rails(game,path)==1 and right.steel==2. and right.machines==1.,"Partner funds all six steel and two machines")
 check(Freight.build_rails(game,path)==0 and right.steel==2. and right.machines==1.,"No second payment")
 game=world([a,b])
 left.steel=7.
 left.machines=5.
 right.steel=6.
 right.machines=2.
 a.transitionReserve={"steel":5.,"machines":4.}
 b.transitionReserve={"steel":2.,"machines":2.}
 check(Freight.build_rails(game,path)==0 and game.railLinks.is_empty(),"A shortfall of one machine leaves track unbuilt")
 check(left.steel==7. and left.machines==5. and right.steel==6. and right.machines==2.,"Both bills are atomic")
 right.machines=3.
 check(Freight.build_rails(game,path)==1,"Together two towns cover the track")
 check(left.steel==5. and left.machines==4. and right.steel==2. and right.machines==2.,"All earmarked goods survive pooling")
 game=world([a,b])
 left.steel=100.
 left.machines=100.
 b.economy.buildings.back().disabled=true
 check(Freight.build_rails(game,path)==0 and left.steel==100.,"No bill to a closed station")
 b.economy.buildings.back().disabled=false
 var jump:=func(_a,_b,_team):return [{"c":8,"r":5}]
 check(Freight.build_rails(game,jump)==0 and left.steel==100.,"Rejected track survey costs nothing")

func interrupted()->void:
 var a:=town(1,2,2)
 var b:=town(2,5,2)
 var c:=town(3,8,2)
 var d:=town(4,2,4)
 var game:=world([a,b,c,d])
 for city in game.cities:
  city.economy.realms[1].resources.steel=0.
  city.economy.realms[1].resources.machines=0.
 a.economy.realms[1].resources.wood=100.
 c.economy.realms[1].resources.wood=0.
 add_link(game,a,b)
 add_link(game,b,c)
 add_link(game,a,d)
 add_link(game,d,c)
 check(Freight.plan(game,permit)==1,"Dispatch via the shorter of two interchanges")
 if game.shipments.size()!=1:return
 var cargo:Dictionary=game.shipments[0]
 check(cargo.railStops[0].to==b.id and cargo.path.size()==6,"Reserve the shorter line")
 b.economy.buildings.back().disabled=true
 Freight.advance(game,cargo,1.,permit)
 check(cargo.blocked and cargo.path.is_empty() and cargo.c==a.c and cargo.r==a.r,"No departure towards a shuttered station")
 Freight.receive(game,cargo,path,permit)
 check(not cargo.blocked and cargo.mode=="rail" and cargo.railStops[0].to==d.id and cargo.path.size()==10,"An alternate interchange keeps the train running")
 Freight.advance(game,cargo,1.25,permit)
 check(cargo.c==2 and cargo.r==3 and cargo.railSteps==1 and cargo.railTrail==[{"c":2,"r":2}],"Record actual previous track for the carriages")
 cargo=JSON.parse_string(JSON.stringify(cargo))
 game.shipments[0]=cargo
 d.economy.buildings.back().ready=false
 Freight.advance(game,cargo,.75,permit)
 check(cargo.blocked and cargo.r==3,"A closure after loading stops the train outside the transfer station")
 var no_route:=func(_a,_b,_team):return null
 Freight.receive(game,cargo,no_route,permit)
 check(cargo.blocked and cargo.r==3 and cargo.goods.wood>0.,"Stranded freight stays in transit")
 Freight.receive(game,cargo,path,permit)
 check(not cargo.blocked and cargo.mode=="road" and cargo.path==path(cargo,c,1) and not cargo.has("railStops"),"Continue by road from the last reachable tile")
 c.team=0
 Freight.receive(game,cargo,path,permit)
 check(cargo.to==a.id and cargo.path==path(cargo,a,1) and cargo.r==3,"Divert a shipment to its home after capture")
 Freight.advance(game,cargo,100.,permit)
 Freight.receive(game,cargo,path,permit)
 check(game.shipments.is_empty() and a.economy.realms[1].resources.wood==100. and c.economy.realms[1].resources.wood==0.,"Return every unit without supplying the enemy")

func flights()->void:
 var a:=town(1,3,5)
 var b:=town(2,63,5)
 var game:=world([a,b])
 game.ages[1]=6
 game.research[1].known=["aviation"]
 for city in game.cities:
  city.economy.buildings.back().type="airfield"
  city.economy.realms[1].resources={"fuel":80.}
 var home:Dictionary=a.economy.realms[1].resources
 home.wood=100.
 check(Freight.plan(game,permit)==1,"An overseas flight can dispatch without rail")
 if game.shipments.size()!=1:return
 var cargo:Dictionary=game.shipments[0]
 check(cargo.mode=="air" and cargo.flightPosition=={"c":3,"r":5} and home.fuel==80.-Freight.air_cost(a,b),"Charge takeoff fuel once")
 Freight.advance(game,cargo,cargo.flightDuration*.275,permit)
 check(is_equal_approx(cargo.flightPosition.c,19.5) and cargo.c==20,"Flight marker uses the unstuttered fractional position")
 var height:=Freight.Motion.climb(cargo)
 var spin:=Freight.Motion.rotor(cargo)
 var point:Dictionary=cargo.flightPosition
 var fuel_before:=float(home.fuel)
 b.economy.buildings.back().disabled=true
 Freight.receive(game,cargo,path,permit)
 check(is_equal_approx(height,Freight.Motion.climb(cargo)) and is_equal_approx(spin,Freight.Motion.rotor(cargo)),"A diversion keeps the aircraft aloft with no rotor jump")
 check(cargo.to==a.id and cargo.flightPosition==point and cargo.flightTarget=={"c":3,"r":5},"Divert in flight from the exact position")
 check(home.fuel==fuel_before-Freight.air_cost(point,a),"Diverting spends fuel for the remaining leg")
 Freight.receive(game,cargo,path,permit)
 check(home.fuel==fuel_before-Freight.air_cost(point,a) and home.wood<100.,"Do not charge twice or unload en route")
 Freight.advance(game,cargo,cargo.flightDuration,permit)
 Freight.receive(game,cargo,path,permit)
 check(game.shipments.is_empty() and home.wood==100.,"A diverted flight comes home with its cargo")
 b.economy.buildings.back().disabled=false
 check(Freight.plan(game,permit)==1,"Dispatch after the terminal reopens")
 if game.shipments.size()!=1:return
 cargo=game.shipments[0]
 Freight.advance(game,cargo,cargo.flightDuration*.5,permit)
 game.cities=[a]
 home.fuel=0.
 Freight.receive(game,cargo,path,permit)
 check(cargo.blocked and cargo.goods.wood>0.,"Hold the load when a diversion cannot be paid")
 home.fuel=60.
 a.transitionReserve={"fuel":56.}
 Freight.receive(game,cargo,path,permit)
 check(cargo.blocked and home.fuel==60.,"A diversion cannot consume fuel reserved for the next era")
 a.erase("transitionReserve")
 Freight.receive(game,cargo,path,permit)
 check(not cargo.blocked and cargo.to==a.id,"Resume once fuel is available")
 Freight.advance(game,cargo,100.,permit)
 Freight.receive(game,cargo,path,permit)
 check(game.shipments.is_empty() and home.wood==100.,"No shipment is lost when the intended airfield vanishes")

 # If the home runway is conquered and the destination is closed, pay
 # from the accepting town, with neither stock nor taxes given to the enemy.
 game.cities=[a,b]
 check(Freight.plan(game,permit)==1,"Load a final aircraft")
 if game.shipments.size()!=1:return
 cargo=game.shipments[0]
 Freight.advance(game,cargo,cargo.flightDuration*.5,permit)
 var alternate:=town(3,30,7)
 alternate.economy.buildings.back().type="airfield"
 var stock:Dictionary=alternate.economy.realms[1].resources
 stock.fuel=25.
 stock.wood=0.
 game.cities.append(alternate)
 a.team=0
 b.economy.buildings.back().disabled=true
 var cost:=Freight.air_cost(cargo.flightPosition,alternate)
 var before:=float(home.fuel)
 var shipment:=float(cargo.goods.wood)
 Freight.receive(game,cargo,path,permit)
 check(cargo.to==3 and stock.fuel==25.-cost and home.fuel==before,"A friendly alternate funds the rescue")
 Freight.advance(game,cargo,60.,permit)
 Freight.receive(game,cargo,path,permit)
 check(game.shipments.is_empty() and stock.wood==shipment,"The alternate receives exactly the rescued goods")

func frame_rates()->void:
 var a:=town(1,2,2)
 var b:=town(2,5,2)
 var game:=world([a,b])
 add_link(game,a,b)
 for fps in [10,30,60,90,120,240]:
  var train:={"team":1,"from":1,"to":2,"c":2,"r":2,"path":path(a,b,1),"mode":"rail","travelDuration":1.}
  var plane:={"team":1,"from":1,"to":2,"c":2,"r":2,"path":[],"mode":"air"}
  Freight.start_flight(plane,a,b)
  var dt:=1./float(fps)
  for i in fps*3:Freight.advance(game,train,dt,permit)
  check(train.path.is_empty() and train.c==5 and train.railSteps==3,"Arrive at exactly three seconds at %d fps"%fps)
  var duration:=float(plane.flightDuration)
  var frames:=floori(duration*fps)
  for i in frames:Freight.advance(game,plane,dt,permit)
  Freight.advance(game,plane,duration-float(frames)*dt,permit)
  check(plane.flightLeft==0. and plane.c==b.c and Freight.Motion.climb(plane)==0.,"Ready for receipt at exact touchdown at %d fps"%fps)
 var legacy:={"team":1,"from":1,"to":2,"c":2,"r":2,"path":[],"mode":"air","flightDuration":0.}
 Freight.advance(game,legacy,1.,permit)
 check(legacy.flightLeft==0. and legacy.c==5 and Freight.Motion.climb(legacy)==0.,"Empty old timer is safe at touchdown")

func market_tick(game:Dictionary,dt:float)->void:
 game.time+=dt
 Freight.Merchants.tick(game,dt,path,permit,[],PackedInt32Array(),Callable(),func():Freight.advance_shipments(game,dt,permit),func(cargo):Freight.receive(game,cargo,path,permit),Freight.router)

func compete()->void:
 var a:=town(1,3,5)
 var b:=town(2,7,5)
 var c:=town(3,10,5)
 var game:=world([a,b,c])
 game.landmarks=[]
 add_link(game,a,b)
 add_link(game,b,c)
 for city in game.cities:
  city.economy.realms[1].resources={"bread":60.,"water":50.,"wood":50.,"gold":80.}
 var src:Dictionary=a.economy.realms[1].resources
 var dst:Dictionary=c.economy.realms[1].resources
 src.wood=100.
 dst.wood=0.
 c.preferredImport={"source":1,"key":"wood","quantity":11.,"target":11.,"until":300.}
 game.tradeClock=14.75
 market_tick(game,.25)
 check(game.shipments.size()==1,"A public order books one vehicle when the road and railway compete")
 if game.shipments.size()!=1:return
 var train:Dictionary=game.shipments[0]
 check(train.mode=="rail" and train.path.size()==7 and train.railStops.size()==2,"A road does not pre-empt the transfer train")
 var panel:=PanelRoutes.new()
 panel.city=b
 var card:=PanelRoutes.RouteCard.new()
 card.cargo=train
 var progress:=PanelRoutes.RouteCard.progress(train)
 check(is_equal_approx(progress,.25/7.) and "7" in card.status(progress),"The rail card shows fractional progress and time remaining")
 check(panel.shows_shipment(train) and PanelRoutes.RouteCard.interchanges(train)==[b.id],"List active transfers on the interchange panel")
 check(src.wood==89. and train.goods.wood==11. and not c.has("preferredImport"),"One-time market quantity dispatched exactly once")
 check(src.gold==80. and dst.gold==80.,"Domestic rail movement does not reserve a road purse")
 for i in 9:market_tick(game,1.)
 check(not panel.shows_shipment(train) and PanelRoutes.RouteCard.progress(train)==1.,"No stale interchange after arrival")
 card.free()
 panel.free()
 check(game.shipments.is_empty() and dst.wood==11. and src.wood==89.,"Receive once at the normal three-second market interval")
 check(c.lastFreight.incoming and c.lastFreight.key=="wood" and a.lastFreight.amount==11.,"Trade history records both ends of a rail shipment")
 b.economy.buildings.back().disabled=true
 game.tradeClock=14.75
 market_tick(game,.25)
 check(game.shipments.size()==1 and game.shipments[0].mode=="road","A closed interchange restores ordinary cart service")

func air_market()->void:
 for enough in [true,false]:
  var a:=town(1,3,5)
  var b:=town(2,10,5)
  var game:=world([a,b])
  game.landmarks=[]
  game.ages[1]=6
  game.research[1].known=["aviation"]
  for city in game.cities:
   city.economy.buildings.back().type="airfield"
   city.economy.realms[1].resources={"bread":60.,"water":50.,"gold":80.,"fuel":10.}
  var src:Dictionary=a.economy.realms[1].resources
  var dst:Dictionary=b.economy.realms[1].resources
  src.wood=100.
  dst.wood=0.
  var cost:=Freight.air_cost(a,b)
  a.transitionReserve={"fuel":20.}
  src.fuel=20.+cost-(0. if enough else 1.)
  game.tradeClock=14.75
  market_tick(game,.25)
  check(game.shipments.size()==1,"Select one transport mode per public order")
  if game.shipments.size()!=1:continue
  var cargo:Dictionary=game.shipments[0]
  check(cargo.mode==("air" if enough else "road"),"Air freight needs fuel above the protected reserve")
  if enough:
   var card:=PanelRoutes.RouteCard.new()
   card.cargo=cargo
   var progress:=PanelRoutes.RouteCard.progress(cargo)
   check(is_equal_approx(progress,.25/cargo.flightDuration) and str(ceili(cargo.flightLeft)) in card.status(progress),"Flight progress and ETA follow the actual clock")
   card.free()
  check(src.fuel==(20. if enough else 19.+cost),"Only an accepted flight burns fuel")
  check(src.wood+cargo.goods.wood==100. and src.gold==80. and dst.gold==80.,"Single cargo debit, no double payment on fallback")

func _initialize()->void:
 transfers()
 alternatives()
 funding()
 interrupted()
 flights()
 frame_rates()
 compete()
 air_market()
 print("RAIL_TRANSFERS %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
