extends SceneTree

const Parking=preload("res://scripts/airfield_parking.gd")
const Metric=preload("res://scripts/building_proportions.gd")
const Models=preload("res://scripts/house_plan_model.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Dock=preload("res://scripts/dock_menu.gd")
const Freight=preload("res://scripts/modern_freight.gd")

class Host extends Node:
 var game:Dictionary
 var build_select:=OptionButton.new()

var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func shape(plan:Dictionary,points:Array)->PackedVector2Array:
 var outline:=PackedVector2Array()
 for point:Dictionary in points:outline.append(Metric.local_point(plan,Metric.Geo.point(point)))
 return outline

func parking(plan:Dictionary,full_size:bool)->void:
 var parked:Array=plan.items.filter(func(i):return i.type=="airfieldPlane")
 check(parked.size()==1,"Exactly one parked transport in this plan")
 if parked.size()!=1:return
 var item:Dictionary=parked.front()
 var at:=Metric.Geo.point(item.point)
 check(Parking.Edit.item_zone(plan,"airfieldPlane",at)==("house" if full_size else "yard"),"Parked aircraft has legal editor placement")
 var model:=Models.new()
 model.origin=Metric.Geo.point(plan.get("modelOrigin",{"x":480,"y":312}))
 model.design_period=6
 model.add_plan_item(plan,item,[],6,6.5,false)
 var rig:Node3D=model.get_node_or_null("ParkedAircraft")
 check(rig!=null,"The real airfield item produces a plane")
 if rig==null:
  model.free()
  return
 var shell:Node3D=rig.get_node("PeriodFreight")
 check(is_equal_approx(rig.scale.x,Parking.MAX_SCALE) if full_size else rig.scale.x<Parking.MAX_SCALE,"Use the parking space actually available")
 var body:MeshInstance3D=shell.get_node("Turboprop")
 var bounds:=body.mesh.get_aabb()
 var fit:Dictionary=Metric.Fits.data[plan.id]
 var unit:=Vector2(fit.scale[0],fit.scale[2])
 var offset:=Vector2(fit.offset[0],fit.offset[2])
 var field:=shape(plan,plan.yard)
 var room:Dictionary=plan.rooms[0]
 var hangar:=shape(plan,[room.a,{"x":room.b.x,"y":room.a.y},room.b,{"x":room.a.x,"y":room.b.y}])
 var inside:=true
 var outside:=true
 for flip in [false,true]:
  for turn in [0.,PI*.5,.71,PI]:
   var map:=Transform2D(turn,Vector2(45.,-8.)).scaled_local(Vector2(-1. if flip else 1.,1.))
   var yard:PackedVector2Array=map*field
   var floor_:PackedVector2Array=map*hangar
   for n in 8:
    var vertex:=rig.transform*shell.transform*body.transform*bounds.get_endpoint(n)
    var point:=map*(Vector2(vertex.x,vertex.z)*unit+offset)
    inside=inside and Geometry2D.is_point_in_polygon(point,yard)
    outside=outside and Geometry2D.is_point_in_polygon(point,floor_)==full_size
 check(inside,"All airframe bounds fit the rotated and mirrored plot")
 check(outside,"The parked aircraft never straddles the hangar wall")
 model.free()

func build(terminal:String,tech:String,prerequisite:String,age:int)->void:
 var host:=Host.new()
 host.add_child(host.build_select)
 host.build_select.add_item(terminal)
 host.build_select.set_item_metadata(0,terminal)
 var menu:=Dock.new()
 host.add_child(menu)
 menu.host=host
 var economy:=Builder.Econ.initial_state(3,"inland",1)
 economy.buildings=[]
 for kind in ["hall",prerequisite]:
  economy.buildings.append({"type":kind,"team":0,"x":-18. if kind=="hall" else 18.,"z":0.,"ready":true,"assigned":1.,"hp":100.})
 var stock:={"steel":150.,"stone":200.,"machines":100.,"fuel":100.}
 economy.realms[0].resources=stock
 var city:={"id":1,"c":1,"r":1,"team":0,"economy":economy,"world":{"resources":[]}}
 host.game={"time":0.,"ages":[age-1],"research":[{"known":[tech]}],"cities":[city]}
 check(menu.building_category(terminal)=="services","Find "+terminal+" under infrastructure")
 check(menu.available_buildings(city).is_empty(),"No construction in the previous era")
 host.game.ages[0]=age
 host.game.research[0].known=[]
 check(menu.available_buildings(city).is_empty(),"Research is required")
 host.game.research[0].known=[tech]
 check(menu.available_buildings(city)==[0],"The actual build menu offers "+terminal)
 check(Dock.CityRules.urban_rule(host.game,city,{"mountain":false},terminal,false).is_empty(),"Placing the terminal is permitted")
 var before:=stock.duplicate()
 var result:=Builder.Econ.place_building(economy,0,terminal,Vector2(0,18),func(_x,_y,_team):return true,Callable(),true)
 check(result.has("building"),"Select a usable lot")
 if result.has("building"):
  var job:Dictionary=result.building
  var bill:Dictionary=Builder.Econ.DATA.data.buildings[terminal].cost
  for key in bill:check(before[key]-stock[key]==bill[key],"Paid %s for %s"%[key,terminal])
  check(not Freight.ready(city,terminal),"An unfinished station cannot send a load")
  var nav:=LocalNavigation.new(-40,-40,81,81,func(_x,_z):return true)
  nav.rebuild(economy.buildings,[])
  var worker:={"x":-17.,"z":7.,"workerKey":"builder:0:0"}
  job.workThisTick=0.
  var ticks:=0
  while ticks<1800 and not job.ready:
   ticks+=1
   host.game.time+=1.
   Builder.tick_worker(host.game,city,worker,job,2,economy.buildings[0],nav,1.,1.)
  check(job.ready and job.materialsRemaining==0.,"A builder reaches the store and completes "+terminal)
  check(Freight.ready(city,terminal),"The actual finished terminal accepts freight")
  for key in bill:check(before[key]-stock[key]==bill[key],"No second charge for delivered "+str(key))
  print(terminal," builder seconds ",ticks," work ",job.progress," remainder ",job.materialsRemaining)
 host.free()

func _initialize()->void:
 parking(Metric.Period.get_plan("airfield@6"),false)
 for variant in [0,1,2]:parking(Metric.fresh("airfield",6,variant),true)
 for age in [5,6]:
  var station:=Metric.fresh("railstation",age)
  check(station.items.filter(func(i):return i.type=="bench").size()==4 and station.items.any(func(i):return i.type=="civicClock"),"The station has waiting seats and a clock")
 build("railstation","railways","engineworks",5)
 build("airfield","aviation","autofactory",6)
 check(checks>=54,"Completed all construction and parking cases")
 print("FREIGHT_TERMINALS %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
