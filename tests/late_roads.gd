extends SceneTree

# Use the live building rules, payment code, freight links and road crew.
# Only terrain selection and the survey's final lot coordinate are fixtures.
const Roads=preload("res://scripts/world_roads.gd")
const Works=preload("res://scripts/bridge_rules.gd")
const Freight=preload("res://scripts/modern_freight.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
var game:Dictionary
var territory_allocation:={"territory":{}}
var connected:=true
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)

func building(kind:String)->Dictionary:
 return {"type":kind,"team":1,"x":1.,"z":1.,"ready":true,"assigned":1.,"hp":100.}

func town(id:int,c:int)->Dictionary:
 var econ:=Econ.initial_state(3,"inland",2)
 econ.buildings=[building("hall"),building("house"),building("market")]
 var realm:Dictionary=econ.realms[1]
 realm.pop=50.
 realm.resources={"bread":500.,"water":500.,"wood":500.,"stone":500.,"plank":500.,"cutstone":50.,"steel":100.,"iron":100.,"machines":100.,"fuel":100.}
 return {"id":id,"name":"Road town","team":1,"c":c,"r":5,"districts":{},"economy":econ}

func reset(age:int,known:Array)->void:
 connected=true
 game={"time":1200.,"ages":[0,age],"cities":[town(1,5),town(2,11)],"research":[{},{"known":known}]}

func merchant_land_path(a:Dictionary,b:Dictionary,_team:int)->Variant:
 if not connected:return null
 var path:=[]
 var step:=1 if b.c>a.c else -1
 for x in range(a.c+step,b.c+step,step):path.append({"c":x,"r":5})
 return path

func city_build_error(city:Dictionary,kind:String)->String:
 return Rules.urban_rule(game,city,{"mountain":false},kind,false)

func ensure_city_runtime(_city:Dictionary)->Dictionary:return {}

func place_ai_building(city:Dictionary,_rt:Dictionary,kind:String,_parent:Dictionary,_preview:bool,_tries:int)->bool:
 var site:=Vector2(20.+city.economy.buildings.size()*10.,24.)
 var order:=Econ.place_building(city.economy,1,kind,site,func(_x,_y,_team):return true,Callable(),true)
 return order.has("building")

func roads()->void:
 reset(2,[])
 var city:Dictionary=game.cities[0]
 var dest:={"c":6,"r":5}
 var depot:=building("road_depot")
 city.economy.buildings.append(depot)
 var stock:Dictionary=city.economy.realms[1].resources
 for i in 26:Roads.record_step(game,city,dest,"caravan",game.time)
 var speed:=Roads.road_boost(game,city,dest,game.time)
 check(not Roads.needs_crew(game,city,depot),"Ancient paved road cannot buy a later surface")
 game.ages[1]=3
 check(not Roads.needs_crew(game,city,depot),"Surfacing requires its discovery")
 game.research[1].known.append("city_trade")
 city.transitionReserve={"cutstone":49.}
 check(not Roads.needs_crew(game,city,depot),"Crews protect material earmarked for the next era")
 city.transitionReserve={}
 for i in Roads.SURFACING.size():
  var row:Dictionary=Roads.SURFACING[i]
  game.ages[1]=row.age
  game.research[1].known.append(row.tech)
  game.time+=181.
  Roads.record_step(game,city,dest,"caravan",game.time)
  var before:=stock.duplicate()
  check(Roads.needs_crew(game,city,depot) and Roads.maintain(game,city)==1,"A crew improves a busy road in age %d"%row.age)
  check(stock.stone==before.stone-1.,"Every upgrade costs one stone")
  for key:String in row.materials:
   check(stock[key]==before[key]-row.materials[key],"Road improvement pays for "+key)
  var upgraded:=Roads.road_boost(game,dest,city,game.time)
  check(upgraded>speed and upgraded<1.8,"Progressive speeds in both directions preserve the port advantage")
  speed=upgraded
  check(not Roads.needs_crew(game,city,depot),"Completed work is not billed a second time")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(game.worldRoads))
 game.worldRoads=saved
 check(is_equal_approx(Roads.road_boost(game,dest,city,game.time),speed),"Surface survives save and load")
 var key:=Roads.road_key(city,dest)
 saved[key].heat=70.
 check(Roads.road_boost(game,dest,city,game.time)==Roads.SPEEDS[3],"Neglected roads lose their full speed")
 game.worldRoads={}
 for i in 40:Roads.record_step(game,city,dest,"army",game.time)
 check(not Roads.needs_crew(game,city,depot),"Marching alone does not commission freight surfacing")

func services()->void:
 reset(3,["city_trade","storage"])
 var city:Dictionary=game.cities[0]
 var stock:Dictionary=city.economy.realms[1].resources
 for i in 16:Roads.record_step(game,city,{"c":6,"r":5},"caravan",game.time)
 check(Works.plan_infrastructure(self,city),"Open a busy medieval trade stop")
 var inn:Dictionary=city.economy.buildings.back()
 check(inn.type=="inn" and stock.plank==468. and stock.stone==481.,"Inn is commissioned at the catalogue price")
 check(not Roads.rest_stop(city,city),"No rest during construction")
 inn.ready=true
 inn.assigned=1.
 check(Roads.rest_stop(city,city),"A staffed central inn accepts travellers")
 inn.shopClosed=true
 check(not Roads.rest_stop(city,city),"Closed inns do not serve travellers")
 inn.shopClosed=false
 var outpost:={"team":1,"c":7,"r":5,"economy":{"buildings":[building("inn")]}}
 city.districts["7:5"]=outpost
 var cart:={"team":1,"c":7,"r":5,"mode":"road","goods":{"wood":10.},"to":2}
 check(Merchants.rest_city(game,cart).get("id")==city.id,"District inn serves the exact cargo tile")
 city.besieged=true
 check(Merchants.rest_city(game,cart).is_empty(),"No stop in a besieged town's district")
 city.besieged=false
 outpost.team=2
 check(Merchants.rest_city(game,cart).is_empty(),"No stop in a lost district")
 city.districts.clear()
 game.time+=121.
 check(Works.plan_infrastructure(self,city) and city.economy.buildings.back().type=="trade_yard","A wholesale yard follows the inn on a busy road")
 game.ages[1]=4
 game.time+=121.
 check(Works.plan_infrastructure(self,city) and city.economy.buildings.back().type=="warehouse","Renaissance hub orders storage")
 game.time+=121.
 check(not Works.plan_infrastructure(self,city),"Existing and pending facilities are not duplicated")

func rail()->void:
 reset(5,["railways"])
 var a:Dictionary=game.cities[0]
 var b:Dictionary=game.cities[1]
 a.economy.buildings.append(building("engineworks"))
 check(Works.transport_terminal(self,a).is_empty(),"No station without a partner able to build a terminus")
 b.economy.buildings.append(building("engineworks"))
 var stock:Dictionary=a.economy.realms[1].resources
 game.research[1].known=[]
 check(Works.transport_terminal(self,a).is_empty(),"No railway works before discovery")
 game.research[1].known=["railways"]
 b.team=0
 check(Works.transport_terminal(self,a).is_empty(),"A foreign station cannot supply domestic rail freight")
 b.team=1
 b.c=51
 check(Works.transport_terminal(self,a).is_empty(),"No industrial track beyond 45 tiles")
 b.c=11
 a.transitionReserve={"steel":60.}
 b.transitionReserve={"steel":60.}
 check(Works.transport_terminal(self,b).is_empty(),"Both terminals and the track must leave discovery stock intact")
 a.transitionReserve={}
 b.transitionReserve={}
 stock.steel=45.
 check(Works.transport_terminal(self,b)=="railstation","A solvent partner can pay the first town's track cost")
 b.economy.realms[1].resources.steel=40.
 check(Works.transport_terminal(self,b).is_empty(),"Both terminal bills leave only five steel for a six-steel track")
 b.economy.realms[1].resources.steel=100.
 stock.steel=100.
 connected=false
 check(Works.transport_terminal(self,a).is_empty(),"Disconnected towns cannot order rail links")
 connected=true
 b.tradeDisabled=true
 check(Works.transport_terminal(self,a).is_empty(),"Embargoed town is not a partner")
 b.tradeDisabled=false
 var blocked:=building("railstation")
 blocked.shopClosed=true
 b.economy.buildings.append(blocked)
 check(Works.transport_terminal(self,a).is_empty(),"No orphan terminus opposite a shuttered station")
 var partner:=building("railstation")
 b.districts["12:5"]={"economy":{"buildings":[partner]}}
 check(Works.endpoint(self,b,"railstation")=="ready" and Freight.ready(b,"railstation"),"A district terminal can still connect the county")
 partner.ready=false
 check(Works.endpoint(self,b,"railstation")=="ordered" and not Freight.ready(b,"railstation"),"No duplicate order while the district terminal is unfinished")
 partner.disabled=true
 check(Works.endpoint(self,b,"railstation").is_empty(),"All county terminals closed")
 b.districts.clear()
 b.economy.buildings.pop_back()
 check(Works.plan_infrastructure(self,a) and a.economy.buildings.back().type=="railstation","Order first industrial station")
 check(stock.steel==60. and stock.stone==405. and stock.machines==85.,"Station stock is charged immediately")
 check(Works.plan_infrastructure(self,b) and b.economy.buildings.back().type=="railstation","Order second terminal against the paid first terminus")
 check(Freight.build_rails(game,merchant_land_path)==0,"No freight link while stations are incomplete")
 a.economy.buildings.back().ready=true
 b.economy.buildings.back().ready=true
 check(Freight.build_rails(game,merchant_land_path)==1,"Connect the two finished stations")
 check(stock.steel==54. and stock.machines==83. and game.railEdges.size()==6,"Six tiles of real track are paid for once")
 check(Freight.build_rails(game,merchant_land_path)==0 and Works.transport_terminal(self,a).is_empty(),"No duplicate rails or stations")

func aviation()->void:
 reset(6,["aviation"])
 var a:Dictionary=game.cities[0]
 var b:Dictionary=game.cities[1]
 for ctx:Dictionary in game.cities:ctx.economy.buildings.append(building("autofactory"))
 check(Works.transport_terminal(self,a).is_empty(),"Avoid air terminals for a short connected route")
 b.c=51
 check(Works.transport_terminal(self,a)=="airfield","Distant markets can justify a flight")
 b.c=11
 connected=false
 var stock:Dictionary=b.economy.realms[1].resources
 stock.fuel=25.
 check(Works.transport_terminal(self,a).is_empty(),"Airport fuel must cover the building and a first flight")
 stock.fuel=80.
 check(Works.plan_infrastructure(self,a) and Works.plan_infrastructure(self,b),"Order both airfields for disconnected cities")
 check(not Freight.air_available(game,a,b),"No flight before completion")
 a.economy.buildings.back().ready=true
 b.economy.buildings.back().ready=true
 check(Freight.air_available(game,a,b) and stock.fuel==55.,"Paid operating airfields enable freight")

func _initialize()->void:
 roads()
 services()
 rail()
 aviation()
 print("LATE_ROADS %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
