extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Ops=preload("res://scripts/building_operations.gd")
const District=preload("res://scripts/district_context.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Fittings=preload("res://scripts/property_fittings.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Clearing=preload("res://scripts/builder_sim.gd")

# Entrances address a real street, or the shared village center before roads
# have worn in. Keep neighboring facades in a small set of coherent angles.
static func frontage_yaws(position:Vector2,buildings:Array,streets:Dictionary)->Array:
 Aside.breathe()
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

static func choose_site(position:Vector2,seed_value:int,nav:LocalNavigation,buildings:Array,heights:Array,stock:Dictionary,streets:Dictionary,inside:Callable=Callable(),clear:Callable=Callable(),id:="house@2",context:="")->Dictionary:
 Aside.breathe()
 var variety:=posmod(hash([seed_value,position]),12)
 var shapes:Array=[variety%3,(variety+1)%3,(variety+2)%3]
 if id=="house@1":
  shapes=shapes.filter(func(shape):return shape==0 or Econ.can_afford(stock,bronze_cost(shape)))
 if id=="house@2":
  shapes=[1,0] if Sites.preferred_roman(0,stock)==1 else [0]
  # Mix regular street houses with smaller infill, reserving larger houses
  # for healthy treasuries with room left on the street.
  if inside.is_valid() and shapes.size()>1:
   if variety%3==0:shapes.reverse()
   if variety==0 and Econ.can_afford(stock,{"wood":52,"stone":82,"clay":60,"cutstone":22}):shapes.push_front(2)
 var angles:=frontage_yaws(position,buildings,streets)
 if context!="":
  var fitted:=Sites.fit_automatic(id,position,angles,nav,buildings,heights,stock,shapes,PackedVector4Array(),0.,false,inside,clear,PackedVector2Array(),false,false,false,0.,"",false,context)
  if not fitted.has("error"):return fitted
 for yaw:float in angles:
  for shape:int in shapes:
   if inside.is_valid() and not inside.call(Sites.parcel(id,shape,position,yaw)):continue
   if clear.is_valid() and not clear.call(shape,yaw):continue
   var choice:=Sites.choose(id,shape+1,position,yaw,seed_value,nav,buildings,heights,stock)
   if not choice.has("error"):return choice
 return {"error":"House courtyard does not fit the available frontage."}

static func bronze_cost(shape:int)->Dictionary:
 var cost:Dictionary=Econ.DATA.data.buildings.house.cost.duplicate()
 for good:String in cost:cost[good]=ceilf(float(cost[good])*[1.,1.2,1.45][shape]*2.)*.5
 return cost

# Stock houses in old saves have no parcel instructions. Resolve them before rendering
# or assigning family furniture, for the player, rivals and outlying districts alike.
static func refresh_models(state:Dictionary,city:Dictionary,loading:=false,on_changed:=Callable(),climate_at:=Callable())->int:
 Aside.breathe()
 var team:=int(city.team)
 var age:=Sites.Period.campaign_age(state,team)
 var count:int=city.economy.buildings.size()
 for district:Dictionary in city.get("districts",{}).values():count+=district.economy.buildings.size()
 var stamp:={"version":6,"count":count,"age":age,"completed":city.get("propertyRevision",0)}
 if not loading and city.get("aiHouseModels",{})==stamp:return 0
 var changed:=0
 var stock:Dictionary=city.economy.realms[team].get("resources",{})
 for ctx:Dictionary in District.contexts(city):
  var zone:String=climate_at.call(ctx) if age>0 and climate_at.is_valid() else "temperate"
  var before:=changed
  var neighbors:Array=[]
  for b:Dictionary in ctx.economy.buildings:
   if b.type=="woodgate" and restore_public_gate(b):changed+=1
   if b.get("aiAutoHouse",false) and not b.get("aiCourtyardCleared",false) and ctx.has("world"):
    Clearing.clear_footprint(ctx.world,b);b.aiCourtyardCleared=true
   if b.type!="house" or b.get("shellType","house")!="house" or b.get("virtual",false) or float(b.get("hp",0))<=0 or int(b.get("housePlanMode",-1))==Sites.MANUAL:continue
   var old:Dictionary=b.get("houseDesignV354",{})
   if old.has("siteShape"):
    if restore_stock_bed(b,old):changed+=1
    if preload("res://scripts/household_courtyards.gd").update(b,age,zone):changed+=1
    continue
   var extras:Array=[]
   if not old.is_empty():
    if not legacy_furnishings(b,old,extras):continue
   var id:=str(old.get("id",Sites.Period.designer_id("house",age)))
   var position:=Vector2(b.x,b.z)
   var choices:=Sites.automatic_shapes(id,position,int(state.get("seed",0)),stock)
   if neighbors.is_empty():neighbors=District.physical_buildings(city,ctx)
   var shape:=int(choices.back())
   for candidate:int in choices:
    if parcel_clear(b,candidate,neighbors,id):shape=candidate;break
   var plan:=Sites.design_for_existing_lot(shape) if id=="house@2" else Sites.design(id,shape,Sites.recipe(stock))
   Sites.Sections.fit_cover(plan,Sites.Period.age_of(id),zone)
   var fits:=true
   for item:Dictionary in extras:
    var placed:=Properties.free_place(plan,str(item.type))
    if placed.is_empty():fits=false;break
    var copy:=item.duplicate(true);copy.point=placed.point;plan.items.append(copy)
   if not fits:continue
   b.houseDesignV354=plan;b.housePlanMode=0;b.inheritedHouseLot=true
   b.erase("fixtureAge")
   if team>0:b.aiAutoHouse=true
   preload("res://scripts/household_courtyards.gd").update(b,age,zone)
   if ctx.has("world"):Clearing.clear_footprint(ctx.world,b);b.aiCourtyardCleared=true
   changed+=1
  if changed!=before and on_changed.is_valid():on_changed.call(ctx)
 city.aiHouseModels=stamp
 if changed>0:city.erase("wellbeingHouseholds")
 return changed

# Earlier saves assigned a household to public wooden gates. Recognise only
# the unedited municipal shell, keeping its inventory in the save.
static func restore_public_gate(b:Dictionary)->bool:
 Aside.breathe()
 if b.get("municipalGateShell",false) or not b.get("plannedDefense",false) or not b.get("ownerAuto",true) or not b.has("ownerInvestments") or b.has("tenure"):return false
 var design:Dictionary=b.get("houseDesignV354",{})
 var id:=str(design.get("id",""))
 if id.get_slice("@",0)!="woodgate":return false
 var stock:=Sites.Period.get_plan(id)
 var shell:=design.duplicate()
 shell.items=stock.get("items",[])
 if not same_saved_value(shell,stock):return false
 b.municipalGateShell=true
 return true

static func restore_stock_bed(b:Dictionary,old:Dictionary)->bool:
 Aside.breathe()
 if old.get("id")!="house@2" or not old.get("streetHouse",false) or int(old.siteShape) not in [0,1]:return false
 if not b.get("ownerAuto",true) or Fittings.has_any(Fittings.inventory(old),Fittings.SLEEP):return false
 var standard:Dictionary=Sites.roman_layout(int(old.siteShape),false,old.get("historicSizeV1",false)).plan.duplicate(true)
 var bed:Dictionary=standard.items.pop_front()
 if bed.type!="bed":return false
 var shape:=int(old.siteShape)
 var first_yard:Array=[]
 for vertex:Array in Sites.RomanPlans.data[shape].streetHouse.get("yardOutline",[]):
  first_yard.append(Sites.Recipe.point(vertex[0],vertex[1]))
 var inherited_yard:bool=same_saved_value(old.get("yard",[]),first_yard) or same_saved_value(old.get("yard",[]),Sites.roman_layout(shape,true).plan.yard)
 if inherited_yard:standard.yard=old.yard
 var original_count:int=standard.items.size()
 var extra_count:int=old.items.size()-original_count
 if extra_count<0 or extra_count>int(b.get("ownerInvestments",0)):return false
 var compare:=old.duplicate()
 compare.items=old.items.slice(0,original_count)
 if not same_saved_value(compare,standard):return false
 if extra_count>0:
  bed=Properties.free_place(old,"bed")
  if bed.is_empty():return false
 var fixed:=old.duplicate(true)
 fixed.items.push_front(bed);b.houseDesignV354=fixed;b.erase("fixtureAge")
 if inherited_yard:b.inheritedHouseLot=true
 return true

static func same_saved_value(left:Variant,right:Variant)->bool:
 # JSON saves read integral coordinates and counters back as floating point.
 return left==right or JSON.parse_string(JSON.stringify(left))==JSON.parse_string(JSON.stringify(right))

static func legacy_furnishings(b:Dictionary,old:Dictionary,extras:Array)->bool:
 Aside.breathe()
 # Only the former owner system appended purchases to an untouched reference
 # plan. Any hand-drawn walls, openings, yard or moved item must survive.
 var paid:=int(b.get("ownerInvestments",0))
 if paid==0 or not b.get("ownerAuto",true) or not old.has("id") or not old.has("items"):return false
 var original:=Sites.Period.get_plan(str(old.id))
 if original.is_empty() or str(old.id).get_slice("@",0)!="house":return false
 var n:int=original.items.size()
 if old.items.size()!=n+paid:return false
 var base:=old.duplicate()
 base.items=old.items.slice(0,n)
 if not same_saved_value(base,original):return false
 extras.assign(old.items.slice(n))
 return true

static func parcel_clear(building:Dictionary,shape:int,neighbors:Array,id:="house@2")->bool:
 Aside.breathe()
 var polygon:=Sites.parcel(id,shape,Vector2(building.x,building.z),float(building.get("buildingRotationV228",0)))
 for other:Dictionary in neighbors:
  if is_same(other,building) or other.get("virtual",false) or float(other.get("hp",0))<=0:continue
  var yard:=Sites.saved_parcel(other) if other.get("type")=="house" else PackedVector2Array()
  if yard.size()>=3:
   if not Geometry2D.intersect_polygons(polygon,yard).is_empty():return false
   continue
  var size:Variant=Nav.clearance(other)
  if size==null:continue
  var p:=Vector2(other.x,other.z);var half:=Vector2(size.rx,size.rz)+Vector2.ONE*.3
  var rectangle:=PackedVector2Array([p+Vector2(-half.x,-half.y),p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)])
  if not Geometry2D.intersect_polygons(polygon,rectangle).is_empty():return false
 return true

# planAIHouseUpgradesV218: improve an eligible central house when housing
# approaches capacity, using the ordinary costs and a 36-second retry timer.
static func plan(state: Dictionary,city: Dictionary) -> bool:
 Aside.breathe()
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
