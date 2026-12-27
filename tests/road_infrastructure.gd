extends SceneTree

const Roads=preload("res://scripts/world_roads.gd")
const Bridges=preload("res://scripts/bridge_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Move=preload("res://scripts/world_movement.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const CityRules=preload("res://scripts/city_build_rules.gd")
const Econ=preload("res://scripts/economy_rules.gd")

var checks:=0
var failures:=0
var game:={"time":1200.,"ages":[1,1],"research":[{},{"known":["bridges","road_construction"]}],"units":[]}
var grid:=[]
var territory_allocation:={"territory":{"6:5":{"id":3}}}
var connected:=true
var nav:=Nav.new(-14,-14,29,29,func(_x,_z):return true)
var district_nav:=Nav.new(-14,-14,29,29,func(_x,_z):return true)
var planned:=""

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func site(kind:String)->Dictionary:
 return {"type":kind,"team":1,"ready":true,"assigned":1.,"hp":100.,"x":1.,"z":1.}

func district_land_path(_parent,point,_team,_city)->Variant:
 return [point] if connected else null

func district_context_at(parent,tile,_create)->Variant:
 return District.existing(parent,tile)

func ensure_city_runtime(ctx)->Dictionary:
 return {"nav":district_nav if ctx.has("districtOf") else nav}

func city_build_error(ctx,kind)->String:
 if kind!="bridge":return ""
 return CityRules.urban_rule(game,ctx,grid[ctx.r*Grid.COLS+ctx.c],kind,false,true,District.all_buildings(game.cities[0]))

func place_ai_building(_ctx,_rt,kind,_parent,_preview,_tries)->bool:
 planned=kind
 return true

func mobility()->void:
 var a:={"c":1,"r":2}
 var b:={"c":2,"r":2}
 var key:=Roads.road_key(a,b)
 var last:=INF
 game.worldRoads={}
 for heat in [0.,12.,25.,60.,120.]:
  game.worldRoads[key]={"heat":heat,"last":game.time}
  var boost:=func(x,y):return Roads.road_boost(game,x,y,game.time)
  var seconds:=Move.duration(Vector2i(1,2),Vector2i(2,2),3.,boost.call(a,b))
  check(seconds<last,"Each road upgrade cuts journey time")
  last=seconds
  var army:={"id":3,"team":1,"c":1,"r":2,"path":[b]}
  var cart:={"team":1,"cargo":{},"c":1,"r":2,"path":[b]}
  var enter:=func(_team,_point):return true
  Move.advance_army(game,army,seconds-.1,false,enter,boost)
  Move.advance_settler(cart,seconds-.1,false,boost)
  check(army.c==1 and cart.c==1,"No early army or cargo arrival")
  Move.advance_army(game,army,.11,false,enter,boost)
  Move.advance_settler(cart,.11,false,boost)
  check(army.c==2 and cart.c==2,"Army and cart match displayed duration")
 game.portRoads={key:{"stage":1}}
 check(Roads.road_boost(game,b,a,game.time)==1.8,"Dedicated harbour route retains its higher speed")
 game.portRoads.clear()
 game.worldRoads.clear()

func crossings(city:Dictionary,ctx:Dictionary,stock:Dictionary)->void:
 var cell:Dictionary=grid[5*Grid.COLS+6]
 var end:={"c":7,"r":5}
 check(not Bridges.plan_infrastructure(self,city),"No bridge over an unused ford")
 for i in 4:
  Roads.record_step(game,city,ctx,"caravan",game.time)
  Roads.record_step(game,ctx,end,"caravan",game.time)
 check(not Bridges.plan_infrastructure(self,{"team":0}),"No automatic player orders")
 game.ages[1]=0
 check(not Bridges.plan_infrastructure(self,city),"No Stone Age bridge")
 game.ages[1]=1
 game.time+=121.
 cell.floodedFord=true
 check(Bridges.ford_sites(self,city).is_empty(),"No work on a submerged ford")
 cell.floodedFord=false
 territory_allocation.territory["6:5"].id=7
 check(Bridges.ford_sites(self,city).is_empty(),"No construction on foreign land")
 territory_allocation.territory["6:5"].id=3
 city.transitionReserve={"wood":99.}
 check(not Bridges.can_invest(game,city,"bridge"),"Protect supplies for research")
 city.transitionReserve={}
 game.research[1].known=[]
 check(not Bridges.can_invest(game,city,"bridge"),"No work without a bridge technology")
 game.research[1].known=["bridges"]
 stock.wood=48.
 Bridges.plan_infrastructure(self,city)
 check(city.get("bridgeSupply",{}).get("wood",0.)==79. and stock.wood==48.,"Request wood including the safety stock without minting it")
 check(city.get("bridgeSupplyUntil",0.)==game.time+120.,"Bridge orders expire at the next survey")
 game.time+=121.
 connected=false
 check(not Bridges.plan_infrastructure(self,city),"No world route means no work")
 check(not city.has("bridgeSupply"),"Drop demand when a route is cut")
 stock.wood=100.
 connected=true
 game.time+=121.
 district_nav=Nav.new(-14,-14,29,29,func(x,_z):return x> -10)
 check(not Bridges.plan_infrastructure(self,city),"A blocked tile border prevents deliveries")
 check(stock.wood==100. and ctx.economy.buildings.size()==1,"Rejected work saves all materials and queue slots")
 game.time+=121.
 district_nav=Nav.new(-14,-14,29,29,func(_x,_z):return true)
 var success:=Bridges.plan_infrastructure(self,city)
 check(success,"An owned busy ford receives a bridge")
 if not success:return
 var work:Dictionary=ctx.economy.buildings.back()
 check(stock.wood==46. and stock.stone==82. and work.get("materialsRemaining",0)==72.,"Bridge pays for real cart deliveries")
 check(work.has("accessEntry") and not work.ready,"Surveyed bank remains a construction site")
 check(not Bridges.plan_infrastructure(self,city),"One order per survey")
 check(Bridges.preview(ctx,cell).has("error"),"A pending order cannot be duplicated")
 check(Bridges.restore(grid,[city])==0,"Unfinished crossing does not open on loading")
 work.ready=true
 check(Bridges.restore(grid,[city])==1 and cell.bridge,"Completed crossing restored from the district")
 check(Bridges.ford_sites(self,city).is_empty(),"Completed crossing needs no duplicate order")
 game.time+=121.
 game.ages[1]=3
 game.research[1].known.append("city_trade")
 ctx.economy.buildings.append(site("house"))
 ctx.economy.buildings.append(site("trading_post"))
 game.ages[1]=2
 var economy:=preload("res://scripts/economy_rules.gd")
 var lane:={"buildings":[site("house"),site("house"),site("trading_post")]}
 check(not economy.requirement(lane,1,"taberna").is_empty(),"Two cottages are not an established market")
 lane.buildings.append(site("house"))
 check(economy.requirement(lane,1,"taberna").is_empty(),"A functioning market town may supply an Iron Age tavern")
 lane.buildings[2].shopClosed=true
 check(not economy.requirement(lane,1,"taberna").is_empty(),"A closed exchange cannot supply a tavern")
 stock.clay=24.
 # The extra bridge survey has outlived the original convoy. Resume freight.
 Roads.record_step(game,city,ctx,"caravan",game.time)
 Roads.record_step(game,ctx,end,"caravan",game.time)
 check(Bridges.plan_infrastructure(self,city) and planned=="taberna","Iron Age roadside meal stop")
 var tavern:=site("taberna")
 ctx.economy.buildings.append(tavern)
 check(Roads.rest_stop(city,ctx),"A staffed taberna is a local stop")
 ctx.economy.buildings.erase(tavern)
 game.ages[1]=3
 game.time+=121.
 Roads.record_step(game,city,ctx,"caravan",game.time)
 Roads.record_step(game,ctx,end,"caravan",game.time)
 check(Bridges.plan_infrastructure(self,city) and planned=="inn","A staffed roadside market is a priority for an inn")
 var inn:=site("inn")
 ctx.economy.buildings.append(inn)
 check(Roads.rest_stop(city,ctx) and not Roads.rest_stop(city,city),"Only the district with the inn permits rest")
 inn.assigned=0.
 check(not Roads.rest_stop(city,ctx),"Unstaffed district inn cannot serve caravans")

func maintenance(city:Dictionary,ctx:Dictionary,stock:Dictionary)->void:
 game.worldRoads={}
 game.ages[1]=1
 var depot:=site("road_depot")
 city.economy.buildings.append(depot)
 var next:={"c":7,"r":5}
 var other:={"c":5,"r":6}
 for i in 13:Roads.record_step(game,city,ctx,"caravan",game.time)
 for i in 8:Roads.record_step(game,city,other,"army",game.time)
 Roads.record_step(game,ctx,next,"caravan",game.time)
 city.transitionReserve={"stone":stock.stone}
 check(Roads.maintain(game,city)==0,"Road crews respect research stock")
 city.transitionReserve={}
 game.time+=180.
 check(Roads.maintain(game,city)==1 and Roads.road_boost(game,ctx,next,game.time)>1.,"Improve a busy district link beyond the depot")
 check(depot.get("lastRoadSegment")==Roads.road_key(ctx,next),"Priority goes to freight over marching armies")
 check(Roads.maintain(game,city)==0,"No second charge in a work shift")
 game.time+=600.
 Roads.decay(game,600.)
 check(not Roads.needs_crew(game,city,depot) and Roads.maintain(game,city)==0,"Decay and maintenance alone cannot keep an abandoned route active")
 game.worldRoads={}
 for i in 13:Roads.record_step(game,city,ctx,"caravan",game.time)
 check(not Roads.needs_crew(game,city,depot),"Bronze Age crews stop at a trunk road")
 game.ages[1]=2
 check(Roads.needs_crew(game,city,depot),"Iron Age crews can pave a trunk road")

func _initialize()->void:
 mobility()
 grid.resize(Grid.COLS*Grid.ROWS)
 grid.fill({"land":true,"mountain":false})
 grid[5*Grid.COLS+6]={"land":true,"mountain":false,"river":true,"ford":true}
 var stock:={"wood":100.,"stone":100.,"bread":100.,"water":100.,"plank":80.}
 var city:={"id":3,"name":"East","team":1,"c":5,"r":5,"districts":{},"economy":Econ.initial_state(3,"inland",2)}
 city.economy.realms[1].resources=stock
 city.economy.realms[1].pop=15.
 city.economy.buildings=[site("hall")]
 var ctx:=District.create(city,Vector2i(6,5),{},3,game.time)
 game.cities=[city]
 crossings(city,ctx,stock)
 maintenance(city,ctx,stock)
 print("ROAD_INFRASTRUCTURE %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
