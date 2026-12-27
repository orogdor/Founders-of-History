extends SceneTree

const Traffic=preload("res://scripts/detail_travellers.gd")
const Vehicles=preload("res://scripts/freight_vehicles.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Freight=preload("res://scripts/modern_freight.gd")
const Main=preload("res://scripts/main.gd")

class TravelMap extends Main:
 var ground:=6.
 func _ready()->void:pass
 func detail_rendered_height(_x:float,_z:float)->float:return ground

var host:TravelMap
var traffic:Traffic
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func sync(cargo:Dictionary)->Array:
 host.game.shipments=[cargo]
 host.detail_mode=false
 host.update_merchant_markers()
 host.detail_mode=true
 traffic.sync()
 var icon:Node3D=host.merchant_markers[str(int(cargo.id))]
 var detail:Node3D=traffic.entries["trade:%d"%cargo.id].root
 return [icon,detail]

func trains()->void:
 var cargo:={"id":12,"c":4,"r":3,"team":0,"goods":{"wood":6.},"path":[{"c":5,"r":3}],"mode":"rail","travelDuration":1.,"travelClock":.5}
 for age in [5,6]:
  host.game.ages[0]=age
  cargo.travelClock=.5
  cargo.erase("railTrail")
  var pair:=sync(cargo)
  var icon:Node3D=pair[0]
  var detail:Node3D=pair[1]
  var atlas:Node3D=icon.get_node("PeriodFreight")
  var train:Node3D=detail.get_node("PeriodFreight")
  var engine:MeshInstance3D=train.get_node("Locomotive")
  check(icon.position.is_equal_approx(host.cell_position(Vector2i(4,3))+Vector3(2.,0,1.)),"Halfway along the world tile centreline")
  check(detail.position.is_equal_approx(Vector3(112.5,6.,0.)),"Detail locomotive halfway along the track")
  check(is_equal_approx(train.global_basis.x.length()*Vehicles.GAUGE,1.12) and is_equal_approx(train.global_position.y,6.128),"Detail wheel gauge and height match the rail strips")
  check(is_equal_approx(atlas.global_basis.x.length()*Vehicles.GAUGE,.096),"World gauge matches world rails")
  check(engine.mesh==atlas.get_node("Locomotive").mesh,"Both views reuse the same indexed locomotive")
  check(train.get_node("CarA").mesh!=train.get_node("CarB").mesh,"Train carries two different cars")
  check(engine.has_node("CouplingRods")==bool(age==5),"Driving rods are specific to steam")
  check(engine.global_basis.z.normalized().is_equal_approx(Vector3.RIGHT),"Locomotive travels nose first")
  var axle:Node3D=engine.get_node("Axle0")
  var angle:=axle.rotation.x
  sync(cargo)
  check(is_equal_approx(axle.rotation.x,angle),"No wheel movement in pause")
  cargo.travelClock=.51
  sync(cargo)
  check(not is_equal_approx(axle.rotation.x,angle),"Wheel rotation follows progress")
  if age==5:
   var y:=.354+.203*cos(axle.rotation.x)
   check(is_equal_approx(engine.get_node("CouplingRods").position.y,y),"Coupling rod follows crank pins")
  cargo.railTrail=[{"c":4,"r":2}]
  cargo.travelClock=.01
  sync(cargo)
  var rear:Node3D=train.get_node("CarB")
  check(absf(rear.global_position.x)<.001 and rear.global_position.z< -7.,"Rear car remains over the incoming detail alignment")
  check(rear.global_basis.z.normalized().is_equal_approx(Vector3.BACK),"Rear car does not rotate prematurely")
  check(absf(atlas.get_node("CarB").global_position.x-(host.cell_position(Vector2i(4,3)).x+1.))<.001,"World rear car follows previous tile too")
  check(cargo.goods=={"wood":6.} and cargo.path.size()==1,"Rendering cannot move the goods")

func aircraft()->void:
 var cargo:={"id":12,"team":0,"mode":"air","c":3,"r":2,"goods":{"steel":5.},"path":[]}
 Freight.start_flight(cargo,cargo,{"c":5,"r":4})
 host.ground=-2.
 traffic.center=Vector2i(3,2)
 var pair:=sync(cargo)
 var icon:Node3D=pair[0]
 var detail:Node3D=pair[1]
 var plane:Node3D=detail.get_node("PeriodFreight")
 var gear:Node3D=plane.get_node("LandingGear")
 var prop:Node3D=plane.get_node("PortPropeller")
 check(plane.has_node("Turboprop") and not plane.has_node("Locomotive"),"Switching mode on the same shipment replaces the vessel")
 check(gear.visible and is_zero_approx(plane.rotation.x) and is_zero_approx(detail.position.y),"Start with gear at safe waterline")
 check(plane.get_node("Turboprop").mesh==icon.get_node("PeriodFreight/Turboprop").mesh,"World and detail use the same airframe")
 var clock:=float(cargo.flightDuration)
 Freight.advance(host.game,cargo,.10*clock,Callable())
 sync(cargo)
 check(gear.visible and plane.rotation.x<0.,"Pitch up with gear still extended")
 check(is_equal_approx(detail.position.y,18.*smoothstep(0.,1.,1./3.)),"Smooth takeoff altitude")
 check(is_equal_approx(detail.position.x,45.) and is_equal_approx(detail.position.z,39.),"Airframe follows exact fractional flight position")
 check(is_equal_approx(detail.rotation.y,atan2(225.,195.)) and is_equal_approx(icon.rotation.y,PI*.25),"Correct headings for the two map scales")
 var spin:=prop.rotation.z
 sync(cargo)
 check(prop.rotation.z==spin,"Paused props stay still")
 Freight.advance(host.game,cargo,.4*clock,Callable())
 host.ground=6.
 traffic.center=Vector2i(4,3)
 sync(cargo)
 check(not gear.visible and is_zero_approx(plane.rotation.x) and is_equal_approx(detail.position.y,24.),"Cruise above terrain with landing gear retracted")
 check(is_equal_approx(icon.position.y,2.6+Main.WorldTerrain.OCEAN_Y) and prop.rotation.z!=spin,"World cruise altitude and animated rotor")
 Freight.advance(host.game,cargo,.4*clock,Callable())
 traffic.center=Vector2i(5,4)
 sync(cargo)
 check(gear.visible and plane.rotation.x>0.,"Descent with gear down")
 Freight.advance(host.game,cargo,.2*clock,Callable())
 sync(cargo)
 check(detail.position.is_equal_approx(Vector3(0,6.,0.)) and is_zero_approx(plane.rotation.x),"Level at touchdown")
 host.game.shipments=[]
 traffic.sync()
 host.detail_mode=false
 host.update_merchant_markers()
 check(traffic.entries.is_empty() and host.merchant_markers.is_empty(),"Unload clears both markers")

func fleet()->void:
 host.ship_root=Node3D.new()
 host.add_child(host.ship_root)
 host.game.ages=[6]
 host.game.research=[{"known":["shipbuilding","industrialization"]}]
 var ship:={"id":21,"kind":"ram_galley","team":0,"hp":610.,"c":4,"r":3,"heading":1.21,"path":[]}
 host.game.ships=[ship]
 traffic.center=Vector2i(4,3)
 host.ground=-2.
 for refitted in [false,true]:
  if refitted:
   host.game.research[0].known.append("modernity")
   ship.path=[{"c":5,"r":3}]
   ship.clock=NavalRules.step_duration(ship,host.grid)*.5
  host.elapsed=5.
  host.detail_mode=false
  host.update_ship_markers()
  host.detail_mode=true
  traffic.sync()
  var world:Node3D=host.ship_markers["21"]
  var local:Node3D=traffic.entries["fleet:21"].root
  for marker:Node3D in [world,local]:
   check(marker.has_node("PeriodShip/Radar")==refitted,"Both maps replace the old hull only when refitted")
   var heading:=PI*.5 if refitted else 1.21
   check(is_equal_approx(marker.rotation.y,heading),"Stored heading at rest and new course while under way")
  check(world.get_node("PeriodShip/ArmouredHull").mesh==local.get_node("PeriodShip/ArmouredHull").mesh,"Both maps render the commissioned hull")
  check(not world.has_node("PeriodShip/Wake") and local.get_node("PeriodShip/Wake").visible==refitted,"Wake appears only in detail and under way")
  if refitted:
   check(is_equal_approx(local.position.x,112.5) and is_equal_approx(local.position.y,.25),"Frigate follows the sea surface between adjacent tiles")
   check(is_equal_approx(world.position.x,host.cell_position(Vector2i(4,3)).x+2.),"Frigate halfway through the same atlas edge")
  else:check(local.has_node("PeriodShip/PeriodVapor"),"Show the steam plant before modernisation")
 ship.hp=0.
 host.detail_mode=false
 host.update_ship_markers()
 host.detail_mode=true
 traffic.sync()
 check(traffic.entries.is_empty() and host.ship_markers.is_empty(),"A sunken ship leaves neither map marker")

func run()->void:
 Grid.set_size(Vector2i(12,9))
 host=TravelMap.new()
 host.process_mode=Node.PROCESS_MODE_DISABLED
 root.add_child(host)
 host.game={"time":0.,"ages":[5],"cities":[],"shipments":[]}
 host.merchant_root=Node3D.new()
 host.add_child(host.merchant_root)
 host.world_mesh_samples=PackedFloat32Array()
 traffic=Traffic.new()
 host.add_child(traffic)
 traffic.setup(host,Vector2i(4,3))
 trains()
 aircraft()
 fleet()
 host.free()
 check(checks>=40,"Both eras and the entire flight were exercised")
 print("FREIGHT_VEHICLES %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)

func _initialize()->void:
 run.call_deferred()
