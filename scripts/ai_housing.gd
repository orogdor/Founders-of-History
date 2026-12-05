extends RefCounted
const Ops=preload("res://scripts/building_operations.gd")
const District=preload("res://scripts/district_context.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Clearing=preload("res://scripts/builder_sim.gd")

# Entrances address a real street, or the shared village center before roads
# have worn in. Keep neighboring facades in a small set of coherent angles.
static func frontage_yaws(position:Vector2,buildings:Array,streets:Dictionary)->Array:
 var destination:=Vector2.ZERO;var nearest:=INF;var found:=false
 var bucket:=Vector2i((position/12.).floor())
 for dz in range(-3,4):
  for dx in range(-3,4):
   for p:Vector2 in streets.get(bucket+Vector2i(dx,dz),[]):
    var distance:=p.distance_squared_to(position)
    if distance<nearest and distance>=16. and distance<32.*32.:nearest=distance;destination=p;found=true
 if not found:
  for b:Dictionary in buildings:
   if b.type not in ["hall","market","well"] or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
   var p:=Vector2(b.x,b.z);var distance:=p.distance_squared_to(position)
   if distance<nearest:nearest=distance;destination=p;found=true
 var direction:=destination-position
 var yaw:=snappedf(atan2(direction.x,direction.y),PI/12.) if found and direction.length_squared()>1. else 0.
 return [yaw,yaw+PI*.5,yaw-PI*.5,yaw+PI]

static func choose_site(position:Vector2,seed_value:int,nav:LocalNavigation,buildings:Array,heights:Array,stock:Dictionary,streets:Dictionary,inside:Callable=Callable(),clear:Callable=Callable(),id:="house@2")->Dictionary:
 var variety:=posmod(hash([seed_value,position]),12)
 var shapes:Array=[variety%3,(variety+1)%3,(variety+2)%3]
 if id=="house@2":
  shapes=[1,0] if Sites.preferred_roman(0,stock)==1 else [0]
  # Mix regular street houses with smaller infill, reserving larger houses
  # for healthy treasuries with room left on the street.
  if inside.is_valid() and shapes.size()>1:
   if variety%3!=0:shapes.reverse()
   if variety==0 and Econ.can_afford(stock,{"wood":52,"stone":82,"clay":60,"cutstone":22}):shapes.push_front(2)
 var angles:=frontage_yaws(position,buildings,streets)
 for yaw:float in angles:
  for shape:int in shapes:
   if inside.is_valid() and not inside.call(Sites.parcel(id,shape,position,yaw)):continue
   if clear.is_valid() and not clear.call(shape,yaw):continue
   var choice:=Sites.choose(id,shape+1,position,yaw,seed_value,nav,buildings,heights,stock)
   if not choice.has("error"):return choice
 return {"error":"House courtyard does not fit the available frontage."}

# Legacy AI houses have no saved plan and otherwise keep the old stock model.
# This is an appearance migration: preserve occupancy, costs, HP and location.
static func refresh_models(state:Dictionary,city:Dictionary)->int:
 var team:=int(city.team)
 if team<=0 or int(state.ages[team])!=2:return 0
 var count:=District.all_buildings(city).size()
 if city.get("aiHouseModels",{})=={"version":3,"count":count}:return 0
 var changed:=0
 for ctx:Dictionary in District.contexts(city):
  var neighbors:=District.physical_buildings(city,ctx)
  for b:Dictionary in ctx.economy.buildings:
   if b.get("aiAutoHouse",false) and not b.get("aiCourtyardCleared",false) and ctx.has("world"):
    Clearing.clear_footprint(ctx.world,b);b.aiCourtyardCleared=true
   if b.type!="house" or b.get("virtual",false) or float(b.get("hp",0))<=0 or not b.get("houseDesignV354",{}).is_empty():continue
   var preferred:=0 if posmod(int(state.get("seed",0))+int(b.x*7)+int(b.z*13),4)==0 else 1
   var shape:=preferred
   if shape==1 and not parcel_clear(b,shape,neighbors):shape=0
   # Both plans' walls fit within the old house's reserved footprint. A tight
   # inherited lot uses the compact plan.
   b.houseDesignV354=Sites.design_for_existing_lot(shape);b.aiAutoHouse=true;changed+=1
   if ctx.has("world"):Clearing.clear_footprint(ctx.world,b);b.aiCourtyardCleared=true
 city.aiHouseModels={"version":3,"count":count}
 return changed

static func parcel_clear(building:Dictionary,shape:int,neighbors:Array)->bool:
 var polygon:=Sites.parcel("house@2",shape,Vector2(building.x,building.z),float(building.get("buildingRotationV228",0)))
 for other:Dictionary in neighbors:
  if is_same(other,building) or other.get("virtual",false) or float(other.get("hp",0))<=0:continue
  var size:Variant=Nav.clearance(other)
  if size==null:continue
  var p:=Vector2(other.x,other.z);var half:=Vector2(size.rx,size.rz)+Vector2.ONE*.3
  var rectangle:=PackedVector2Array([p+Vector2(-half.x,-half.y),p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)])
  if not Geometry2D.intersect_polygons(polygon,rectangle).is_empty():return false
 return true

# planAIHouseUpgradesV218: improve an eligible central house when housing
# approaches capacity, using the ordinary costs and a 36-second retry timer.
static func plan(state: Dictionary,city: Dictionary) -> bool:
 var team:=int(city.team);var realm:Dictionary=city.economy.realms[team]
 if float(state.time)<float(city.get("nextHouseUpgradeV218",0)):return false
 city.nextHouseUpgradeV218=float(state.time)+36
 if Econ.housing_capacity(District.all_buildings(city))>float(realm.pop)+5:return false
 for ctx in District.contexts(city):
  for b in ctx.economy.buildings:
   var preview:=Ops.house_upgrade_preview(state,ctx,b,true)
   if preview.has("error") or not Econ.can_afford(realm.resources,preview.cost):continue
   if Ops.upgrade_house(state,ctx,b,true).has("upgrade"):return true
 return false
