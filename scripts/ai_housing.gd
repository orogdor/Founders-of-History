extends RefCounted
const Ops=preload("res://scripts/building_operations.gd")
const District=preload("res://scripts/district_context.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Nav=preload("res://scripts/local_navigation.gd")

# Legacy AI houses have no saved plan and otherwise keep the old stock model.
# This is an appearance migration: preserve occupancy, costs, HP and location.
static func refresh_models(state:Dictionary,city:Dictionary)->int:
 var team:=int(city.team)
 if team<=0 or int(state.ages[team])!=2:return 0
 var count:=District.all_buildings(city).size()
 if city.get("aiHouseModels",{})=={"version":2,"count":count}:return 0
 var changed:=0
 for ctx:Dictionary in District.contexts(city):
  var neighbors:=District.physical_buildings(city,ctx)
  for b:Dictionary in ctx.economy.buildings:
   if b.type!="house" or b.get("virtual",false) or float(b.get("hp",0))<=0 or not b.get("houseDesignV354",{}).is_empty():continue
   var preferred:=0 if posmod(int(state.get("seed",0))+int(b.x*7)+int(b.z*13),4)==0 else 1
   var shape:=preferred
   if shape==1 and not parcel_clear(b,shape,neighbors):shape=0
   # Both plans' walls fit within the old house's reserved footprint. A tight
   # inherited lot uses the compact two-storey plan, never the old model.
   b.houseDesignV354=Sites.design("house@2",shape,0);b.aiAutoHouse=true;changed+=1
 city.aiHouseModels={"version":2,"count":count}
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
