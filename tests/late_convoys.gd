extends SceneTree
# Paid construction, transformation on research, troop landing and local
# resupply in two age-specific campaigns across an open ocean.
const Naval=preload("res://scripts/naval_rules.gd")
const Navy=preload("res://scripts/ai_navy.gd")
const Training=preload("res://scripts/military_training.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Markers=preload("res://scripts/world_marker_models.gd")
const Grid=Naval.Grid
const Shipyard=preload("res://scripts/shipyard_work.gd")
class Shore extends Node3D:
 func display_height(_x:float,z:float)->float:return clampf((z+15.)*.025,-.09,.55)

var checks:=0
var failures:=0
var cells:Array=[]
var distances:PackedInt32Array

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func town(id:int,c:int)->Dictionary:
 var econ:=Naval.Economy.initial_state(7,"continents",2)
 econ.buildings=[]
 for kind:String in ["hall","harbor","barracks","steelworks","autofactory"]:
  econ.buildings.append({"type":kind,"x":10*econ.buildings.size(),"z":0,"hp":1000.,"ready":true,"team":1})
 econ.realms[1].pop=42.
 econ.realms[1].resources.merge({"bread":500.,"wood":620.,"stone":260.,"plank":280.,"iron":90.,"gunpowder":120.,"weapons":80.,"steel":150.,"machines":40.,"vehicles":30.,"fuel":180.},true)
 return {"id":id,"team":1,"c":c,"r":4,"world":{"resources":[],"revision":0},"economy":econ,"districts":{},"name":"Port %d"%id,"training":[]}

func models(age:int)->void:
 var mounts:=[]
 for kind:String in ["dispatch","warship","ram_galley"]:
  var marker:=Node3D.new()
  var local:=Node3D.new()
  Markers.add_ship(marker,kind,1,age)
  Markers.add_ship(local,kind,1,age,true)
  var section:="PeriodShip/"+("SurveyLaunch" if kind=="dispatch" else "Turrets")
  check(marker.has_node(section) and local.has_node(section),"Missing %s duty model"%kind)
  if marker.has_node(section):
   var mesh:Mesh=marker.get_node(section).mesh
   check(mesh==local.get_node(section).mesh and mesh.get_surface_count()==1,"Shared mesh for local and atlas models")
   check(not mesh in mounts,"Class-specific working deck")
   mounts.append(mesh)
  Markers.animate_ship(marker,{},2.1)
  local.scale=Vector3.ONE*16.
  Markers.animate_ship(local,{"path":[{}]},2.1)
  var wake:Node3D=local.get_node("PeriodShip/Wake")
  check(wake.visible and local.get_node("PeriodShip").basis.y.length()>0.,"Sailing wake")
  if age==5:check(local.get_node("PeriodShip/PeriodVapor").visible,"Steam under way")
  Markers.animate_ship(local,{},3.)
  check(not wake.visible,"Clear wake when lying in port")
  if age==5:check(not local.get_node("PeriodShip/PeriodVapor").visible,"No plume when idle")
  check(marker.has_node("PeriodShip/Radar")== (age==6),"Modern radar only")
  if age==6:check(absf(marker.get_node("PeriodShip/Radar").rotation.y)>0.1,"Radar rotates")
  marker.free()
  local.free()

func build(state:Dictionary,city:Dictionary,training:MilitaryTraining,nav:LocalNavigation,kind:String)->bool:
 check(city.training.size()==1 and city.training[0].kind==kind,"Order: "+kind)
 if city.training.is_empty():return false
 var job:Dictionary=city.training.front()
 job.efficiency=1.
 var launch:=func(s,t,j):return Naval.finish_ship(s,t,j,cells,distances)
 for i in 240:
  state.time+=1.
  var event:=training.tick(state,city,nav,1.,launch)
  if event.get("completedShip",event.get("completed",""))==kind:return city.training.is_empty()
 return false

func late_slipway(state:Dictionary,age:int)->void:
 var flat:=Shore.new()
 var yard:=Shipyard.new()
 var test:=state.duplicate(true)
 var city:Dictionary=test.cities[0]
 var order:=Naval.queue_ship(test,city,"ram_galley","standard",cells,distances)
 check(order.has("queued") and order.queued.hullEra==age,"Yard records researched model")
 if order.has("queued"):
  order.queued.progress=order.queued.total*.84
  yard.update(flat,city,age)
  check(yard.frame!=null and yard.frame.has_node("PeriodShip/ArmouredHull"),"Actual armoured model on stocks")
  city.training.clear()
  yard.update(flat,city,age)
  check(yard.frame==null,"Clear model after launch")
 flat.free()

func battle(state:Dictionary,escort:Dictionary,age:int)->void:
 var scenario:=state.duplicate(true)
 scenario.research[0]=scenario.research[1].duplicate(true)
 var guard:=escort.duplicate(true)
 var opponent:=escort.duplicate(true)
 opponent.team=0
 opponent.id=30
 opponent.c+=1
 scenario.ships=[guard,opponent]
 scenario.cities=[]
 Naval.tick_fleet(scenario,cells,distances,1.)
 check(guard.hp==escort.hp and opponent.hp==escort.hp,"Neutral ships hold fire")
 scenario.relations={"0:1":{"status":"war"}}
 Naval.tick_fleet(scenario,cells,distances,1.)
 var hit:=float(Naval.SHIPS.data.ram_galley.damage)*(1.+age*.2)
 check(is_equal_approx(guard.hp,escort.hp-hit) and is_equal_approx(opponent.hp,guard.hp),"Researched guns in fleet combat")
 Naval.tick_fleet(scenario,cells,distances,.5)
 check(is_equal_approx(guard.hp,escort.hp-hit),"Guns respect cooldown")

func exercise(age:int)->void:
 var city:=town(1,2)
 var known:=["iron","navigation","ocean_sailing","rifles","renaissance"]
 if age==6:known.append("industrialization")
 var state:={"seed":7,"time":7300.,"ages":[age,age],"cities":[city],"ships":[],"armies":[],"units":[],"settlers":[],"supplyWagons":[],"events":[],"landmarks":[],"explored":[{},{}],"research":[{"known":[]},{"known":known}]}
 var nav:=LocalNavigation.new(-60,-60,120,120,func(_x,_z):return true)
 var training:=Training.new()
 var stock:Dictionary=city.economy.realms[1].resources
 var before:=stock.duplicate()
 check(Naval.fleet_era(state,1)==age-1,"Era transition alone cannot refit the fleet")
 check(Naval.queue_ship(state,city,"dispatch","standard",cells,distances).has("error") and before==stock,"Locked hull is not billed")
 Navy.plan(state,1,cells,distances)
 check(city.training.is_empty() and not city.has("navalSupply"),"No stock demand for locked vessels")
 known.append("shipbuilding")
 var harbor:Dictionary=city.economy.buildings[1]
 harbor.disabled=true
 check(Naval.queue_ship(state,city,"dispatch","standard",cells,distances).has("error") and before==stock,"Closed yard cannot issue an order")
 harbor.disabled=false
 stock.wood=0.
 Navy.plan(state,1,cells,distances)
 check(city.training.is_empty() and city.get("navalSupply",{})==Naval.SHIPS.data.dispatch.cost,"Request missing shipyard materials")
 stock.wood=before.wood
 for kind:String in ["dispatch","transport","ram_galley"]:
  before=stock.duplicate()
  if kind=="ram_galley":
   var reduced:=state.duplicate(true)
   reduced.cities[0].economy.realms[1].resources.wood=94.
   Navy.plan(reduced,1,cells,distances)
   check(reduced.cities[0].training.front().kind=="warship","An affordable escort instead of an unaffordable heavy ship")
   var no_stone:=state.duplicate(true)
   var depot_stock:Dictionary=no_stone.cities[0].economy.realms[1].resources
   depot_stock.stone=0.
   depot_stock.iron=6.
   Navy.plan(no_stone,1,cells,distances)
   check(no_stone.cities[0].training.front().kind=="ram_galley","Use spare iron when only the heavy hull is affordable")
  Navy.plan(state,1,cells,distances)
  check(not city.has("navalSupply"),"Stock request cleared")
  for key in Naval.SHIPS.data[kind].cost:
   check(is_equal_approx(before[key]-stock[key],Naval.SHIPS.data[kind].cost[key]),"Exact bill for "+kind+" "+key)
  var built:=build(state,city,training,nav,kind)
  check(built,"Launch "+kind)
  if not built:return
  state.ships.back().nextSurvey=INF
 var transport:Dictionary=state.ships[1]
 var escort:Dictionary=state.ships[2]
 Naval.tick_fleet(state,cells,distances,1.)
 var hp:=float(escort.hp)
 known.append("industrialization" if age==5 else "modernity")
 Naval.tick_fleet(state,cells,distances,1.)
 check(Naval.fleet_era(state,1)==age and escort.upgrade==age and escort.hp>hp and is_equal_approx(escort.maxHp,escort.hp),"Existing warship gains one researched upgrade")
 check(Naval.vessel_title(escort.kind,age)!=Naval.vessel_title(escort.kind,age-1),"New hull name after refit")
 late_slipway(state,age)
 battle(state,escort,age)
 var dock:={"type":"dock","team":1,"x":12,"z":12,"ready":true,"hp":100.,"harborOffice":true,"fittings":{"slip":true},"assigned":0.}
 city.economy.buildings.append(dock)
 escort.hp-=10.
 var timber:=float(stock.wood)
 Naval.tick_fleet(state,cells,distances,30.)
 check(escort.hp<escort.maxHp and stock.wood==timber,"Unstaffed slip cannot repair")
 dock.assigned=2.
 Naval.tick_fleet(state,cells,distances,30.)
 check(is_equal_approx(escort.hp,escort.maxHp) and is_equal_approx(timber-stock.wood,2.),"Paid repairs on staffed slip")
 var kind:="rifleman" if age==5 else "modern_infantry"
 for i in 6:
  var order:=Naval.Recruitment.queue_land_unit(state,city,kind)
  check(order.has("queued"),"Recruit %s: %s"%[kind,order.get("error","")])
  if not order.has("queued"):return
  check(build(state,city,training,nav,kind),"Train "+kind)
 var army:Dictionary=state.armies.front()
 state.units.append(state.units.back().duplicate())
 check(not Naval.embark_army(state,transport,army.id,cells).is_empty() and transport.cargo==null,"Seven squads cannot embark")
 state.units.pop_back()
 check(Naval.embark_army(state,transport,army.id,cells).is_empty(),"Load six squads")
 var start:=Vector2i(transport.c,transport.r)
 var end:=Vector2i(13,4)
 check(Naval.sea_path(cells,distances,["shipbuilding","navigation"],start,end)==null,"No deep ocean shortcut")
 transport.path=Naval.sea_path(cells,distances,known,start,end)
 check(transport.path.size()==10,"Deep sea sailing unlocks passage")
 var small_steps:=transport.duplicate(true)
 for i in 300:Naval.advance_ship_movement(state,small_steps,cells,distances,.1)
 Naval.tick_fleet(state,cells,distances,30.)
 check(army.c==13 and army.c==small_steps.c and transport.path.is_empty(),"Fleet, passenger and fractional step reach the same shore")
 var can_land:=func(_team,p):return cells[p.r*Grid.COLS+p.c].land
 check(Naval.disembark_army(state,transport,{"c":14,"r":4},cells,can_land).is_empty() and army.c==14 and army.embarked==null,"Disembark on shore")
 var depot:=town(2,16)
 state.cities.append(depot)
 var route:=func(a,_b,_team):return [{"c":15,"r":4},{"c":14,"r":4}] if a.c==16 else []
 var meals:=float(depot.economy.realms[1].resources.bread)
 Supply.dispatch(state,army,12.,route)
 Supply.dispatch(state,army,12.,route)
 check(state.supplyWagons.size()==1 and depot.economy.realms[1].resources.bread<meals,"One wagon from local depot")
 Supply.advance(state,180.,route,func(p):return can_land.call(1,p))
 check(state.supplyWagons.is_empty() and state.units.all(func(u):return is_equal_approx(u.get("rations",0.),2.)),"All six squads receive rations")

func _initialize()->void:
 Grid.set_size(Vector2i(18,9))
 for r in Grid.ROWS:
  for c in Grid.COLS:
   cells.append({"c":c,"r":r,"land":c<3 or c>=14,"mountain":false,"deposits":{}})
 distances=Naval.sea_distances(cells)
 for age in [5,6]:
  models(age)
  exercise(age)
 print("LATE_CONVOYS %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
