extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Operations=preload("res://scripts/building_operations.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Discovery=preload("res://scripts/world_discoveries.gd")
const Local=preload("res://scripts/local_navigation.gd")
const DistrictBuilders=preload("res://scripts/district_builders.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const FORTS=["palisade","woodgate","watchtower","stonewall","gatehouse","stonetower","reinforced_wall"]
const TerrainPlan=preload("res://scripts/terrain_defense_plan.gd")
const HistoricUrban=preload("res://scripts/historic_urban.gd")
const WallDraw=preload("res://scripts/wall_draw.gd")
const OuterSurvey=preload("res://scripts/outer_ring_survey.gd")
const Perimeter=preload("res://scripts/ai_perimeter.gd")
const Growth=preload("res://scripts/ai_growth_policy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const HouseSites=preload("res://scripts/house_site_plans.gd")

# The municipal target covers the original enclosure, including its gates.
# Suburban works have their own survey and do not postpone this milestone.
static func stone_curtain_ready(city:Dictionary,physical:Array,feature:=Callable())->bool:
 Aside.breathe()
 if not city.get("perimeterIntegrity",{}).get("closed",false):return false
 var plan:Dictionary=city.get("stoneDefensePlanV166",{})
 if plan.get("slots",[]).is_empty():return false
 var masonry:=physical.filter(func(b):return b.type in ["stonewall","reinforced_wall","gatehouse","stonetower"] and b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false))
 for slot:Dictionary in plan.slots:
  if slot.type not in Perimeter.Profile.TOWERS and not Perimeter.covered(slot,masonry,true):return false
 for b:Dictionary in physical:
  if b.type=="hall" and not b.get("virtual",false):
   masonry.append(b)
   break
 return not Perimeter.breach(plan,masonry,feature)

# Actual breaches get a lower reserve threshold than another curtain or an
# upgrade, but neither may consume the next urgently needed civilian building.
static func nearby_drinking_water(city:Dictionary,realm:Dictionary)->bool:
 return city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false) and not realm.get("waterShortage",false)

# Families feed themselves from their own stores. Keep a public ration for
# the crew and count real household provisions when deciding to start work.
static func food_for_builders(city:Dictionary,realm:Dictionary,per_person:float)->bool:
 Aside.breathe()
 var pop:=float(realm.pop)
 var food:=Needs.food_total(realm.resources)
 var target:=pop*per_person
 if food>=target:return true
 if food<pop*Econ.MEAL:return false
 for wallet:Dictionary in city.get("familyAccounts",{}).values():
  food+=Needs.food_total(wallet.get("goods",{}))
  if food>=target:return true
 return false

# Buy the crew's public ration from actual local sellers, including grain
# when the town has farms but no bread on the market yet.
static func buy_crew_rations(city:Dictionary)->void:
 var realm:Dictionary=city.economy.realms[int(city.team)]
 var sites:=District.all_buildings(city) if city.economy.has("buildings") else []
 preload("res://scripts/land_market.gd").buy_meals(city,sites,float(realm.pop)*.85,15.)

static func budget_error(state:Dictionary,city:Dictionary,cost:Dictionary,repair:=false)->String:
 Aside.breathe()
 var team:=int(city.team);var realm:Dictionary=city.economy.realms[team];var pop:=float(realm.pop);var stock:Dictionary=realm.resources
 if not food_for_builders(city,realm,1.25 if repair else 2.5):return "civilian-food-reserve"
 if not nearby_drinking_water(city,realm) and float(stock.get("water",0))<pop*(1.0 if repair else 1.5):return "civilian-water-reserve"
 var buildings:=District.all_buildings(city);var reserve:Dictionary={"wood":12. if repair else 20.,"stone":8.,"plank":8.}
 var merge_cost=func(price:Dictionary):
  for key in price:reserve[key]=maxf(float(reserve.get(key,0)),float(price[key]))
 var more_beds:=Growth.needs_housing(buildings,pop)
 if repair and not more_beds and buildings.any(func(b):return b.type=="lumber" and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false)):
  reserve.wood=4.
 if pop>=12. and not more_beds and GrowthBalance.preparing_expedition(state,city):
  merge_cost.call(preload("res://scripts/settlement_rules.gd").RECRUIT_COST)
 # Keep enough timber to commission the sawmill feeding a growing town.
 if int(state.ages[team])>=1 and int(realm.pop)>=10 and not buildings.any(func(b):return b.type=="saw" and float(b.get("hp",0))>0 and not b.get("disabled",false)):
  merge_cost.call(Econ.DATA.data.buildings.saw.cost)
 if more_beds:
  merge_cost.call(HouseSites.roman_cost(0,stock) if int(state.ages[team])==2 else Econ.DATA.data.buildings.house.cost)
 var water_source:=false;var food_source:=false
 for b:Dictionary in buildings:
  if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
  if b.type=="well":water_source=true
  if b.type in ["hunter","fisher","farm","pasture","bakery"]:food_source=true
  if not repair and not b.get("ready",false) and (b.type in ["well","hunter","fisher","farm"] or (b.type=="house" and (more_beds or not b.get("streetHome",false)))):return "essential-building-first"
 if not water_source:merge_cost.call(Econ.DATA.data.buildings.well.cost)
 if not food_source:merge_cost.call(Econ.DATA.data.buildings.hunter.cost)
 for key in cost:
  if float(cost[key])>0 and float(stock.get(key,0))-float(cost[key])<float(reserve.get(key,0)):return "civilian-construction-reserve"
 return ""

# Called only after exact footprint, terrain and access validation. Retain
# prerequisites/parent links while bypassing generic house-spacing around
# structures which the actual wall geometry demonstrably clears or joins.
static func placement_economy(city:Dictionary,ctx:Dictionary,slot:Dictionary)->Dictionary:
 Aside.breathe()
 var economy:=District.build_economy(city,ctx)
 for i in economy.buildings.size():
  var neighbor:Dictionary=economy.buildings[i];var joins:=WallDraw.end_join(slot,neighbor)
  if slot.type in ["palisade","stonewall","reinforced_wall"] and neighbor.type in FORTS and not WallDraw.crosses_gate(slot,neighbor):joins=true
  if neighbor.type in ["watchtower","stonetower"] and WallDraw.tower_joins(neighbor,slot):joins=true
  if slot.get("perimeterReroute",false) and slot.type in ["palisade","stonewall","reinforced_wall"] and neighbor.type in ["palisade","stonewall","reinforced_wall"]:
   for p:Vector2 in WallDraw.end_points(slot):
    if WallDraw.wall_point_inside(p,neighbor,.55):joins=true
   for p:Vector2 in WallDraw.end_points(neighbor):
    if WallDraw.wall_point_inside(p,slot,.55):joins=true
  if joins or (neighbor.type not in FORTS and not crosses(slot,neighbor,1.2)):
   var copy:=neighbor.duplicate();copy.virtual=true;economy.buildings[i]=copy
 return economy

static func outer_survey_eligible(state:Dictionary,city:Dictionary)->bool:
 Aside.breathe()
 if int(state.ages[int(city.team)])>=5:return false # Modern growth does not require another medieval enclosure.
 if city.get("outerRingV184") is Dictionary or float(state.time)<float(city.get("nextOuterSurveyV184",0)):return false
 var old:Variant=city.get("stoneDefensePlanV166",city.get("defensePlanV139"))
 if not old is Dictionary or old.get("slots",[]).is_empty() or HistoricUrban.Layout.survey_outline(old).size()<8:return false
 if float(city.economy.realms[int(city.team)].pop)<11:return false
 if city.get("outerRingPreviewOnlyV190",false):return true
 if city.has("perimeterIntegrity") and not city.perimeterIntegrity.get("closed",false):return false
 var demand:=OuterSurvey.suburb_demand(city)
 city.outerRingNeedV204={"outside":demand.count,"cluster":demand.cluster.size(),"required":demand.required}
 if not demand.ready:
  city.outerRingDiagnosticV184={"reason":"waiting-for-gate-neighborhood","outside":demand.count,"cluster":demand.cluster.size(),"required":demand.required,"at":state.time}
  city.nextOuterSurveyV184=float(state.time)+45.
  return false
 var standing:Array=District.physical_buildings(city,city).filter(func(b):return b.type in FORTS and not b.get("disabled",false) and not b.get("outerRingV184",false))
 for slot:Dictionary in old.slots:
  if slot.type not in Perimeter.Profile.TOWERS and not Perimeter.covered(slot,standing,true):return false
 return true

# V191 permits real perpendicular L/T connections to a standing curtain,
# while parallel overlaps remain invalid.
static func allowed_suburb_join(a:Dictionary,b:Dictionary)->bool:
 Aside.breathe()
 if not a.get("outerRingV184",false) or not a.get("drawnWallV175",false) or b.get("type","") not in ["palisade","stonewall","reinforced_wall"]:return false
 var aa:=float(a.get("wallAngleV175",0));var ba:=float(b.get("wallAngleV175",0))
 if absf(cos(aa-ba))>0.94:return false
 var a_end_angle:=float(a.get("wallAngleV175",PI/2 if a.get("wallAxis",false) else 0));var b_end_angle:=float(b.get("wallAngleV175",PI/2 if b.get("wallAxis",false) else 0))
 var aaxis:=Vector2(cos(a_end_angle),-sin(a_end_angle));var baxis:=Vector2(cos(b_end_angle),-sin(b_end_angle))
 var ah:=float(a.get("palisadeSpanV167",7))/2;var bh:=float(b.get("palisadeSpanV167",7))/2
 var ac:=Vector2(a.x,a.z);var bc:=Vector2(b.x,b.z);var a0:=ac-aaxis*ah;var a1:=ac+aaxis*ah;var b0:=bc-baxis*bh;var b1:=bc+baxis*bh
 var r:=a1-a0;var s:=b1-b0;var cross:=r.cross(s)
 if absf(cross)>=5:
  var delta:=b0-a0;var t:=delta.cross(s)/cross;var u:=delta.cross(r)/cross
  if t>=-0.03 and t<=1.03 and u>=-0.03 and u<=1.03:return true
 # The source's attachment projection uses wallAngleV175's zero default.
 var projection_axis:=Vector2(cos(ba),-sin(ba))
 for p in [a0,a1]:
  var delta:Vector2=p-bc;var along:=delta.dot(projection_axis);var across:=absf(delta.cross(projection_axis))
  if absf(along)<=bh+1.1 and across<=1.05 and ac.distance_to(bc)>2.5:return true
 return false

static func allowed_suburb_corner(a:Dictionary,b:Dictionary,neighbors:Array)->bool:
 if not a.get("outerRingV184",false) or not a.get("drawnWallV175",false) or b.get("type","") not in ["palisade","stonewall","reinforced_wall"]:return false
 var b_ends:=WallDraw.end_points(b)
 for other in neighbors:
  if is_same(other,b) or not allowed_suburb_join(a,other):continue
  for p in WallDraw.end_points(other):
   for q in b_ends:
    if p.distance_to(q)<=1.7:return true
 return false

# Economy's generic eight-metre footprint has no orientation. For adjoining
# fortifications, use the built segments and tower faces in their true positions.
static func clear_outer_join(slot:Dictionary,neighbor:Dictionary)->bool:
 Aside.breathe()
 if neighbor.type not in FORTS:return not crosses(slot,neighbor,1.2)
 var a:=WallDraw.end_points(slot);var b:=WallDraw.end_points(neighbor)
 var start:Vector2=a[0];var end:Vector2=a[1]
 var center:=Vector2(neighbor.x,neighbor.z)
 if neighbor.type in ["watchtower","stonetower"]:
  var radius:=WallDraw.Profile.tower_radius(neighbor)
  if center.distance_to(Geometry2D.get_closest_point_to_segment(center,start,end))>radius+1.:return true
  return minf(center.distance_to(start),center.distance_to(end))<=radius+1. and maxf(center.distance_to(start),center.distance_to(end))>=radius
 if slot.type in ["woodgate","gatehouse"] or neighbor.type in ["woodgate","gatehouse"]:
  return not WallDraw.crosses_gate(slot,neighbor) and not WallDraw.crosses_gate(neighbor,slot)
 var direction:=(end-start).normalized();var other:Vector2=(b[1]-b[0]).normalized()
 if absf(direction.dot(other))>.94:
  var lateral:=absf((center-(start+end)*.5).cross(direction))
  if lateral>2.6:return true
  var left:=float((b[0]-start).dot(direction));var right:=float((b[1]-start).dot(direction))
  var overlap:=minf(start.distance_to(end),maxf(left,right))-maxf(0.,minf(left,right))
  return overlap<=1.5
 var hit:Variant=Geometry2D.segment_intersects_segment(start,end,b[0],b[1])
 return hit==null or minf(start.distance_to(hit),end.distance_to(hit))<2. or minf(b[0].distance_to(hit),b[1].distance_to(hit))<2.

# Preview and construction use exactly the same geometry and joining rules.
static func suburb_site(city:Dictionary,ctx:Dictionary,slot:Dictionary,passable:Callable,commission:=false)->Dictionary:
 Aside.breathe()
 var economy:=District.build_economy(city,ctx)
 for i in economy.buildings.size():
  var neighbor:Dictionary=economy.buildings[i]
  if neighbor.get("virtual",false):continue
  if WallDraw.crosses_gate(slot,neighbor) or (slot.type in ["woodgate","gatehouse"] and neighbor.type in FORTS and WallDraw.crosses_gate(neighbor,slot)):
   return {"error":"gate-opening-blocked"}
  var clear_neighbor:=clear_outer_join(slot,neighbor)
  if not clear_neighbor:return {"error":"fortification-overlap"}
  var copy:Dictionary=neighbor.duplicate();copy.virtual=true;economy.buildings[i]=copy
 var team:=int(city.team);var at:=Vector2(slot.x,slot.z)
 if commission:return Econ.place_building(economy,team,slot.type,at,passable,Callable(),true)
 return Econ.build_rule(economy,team,slot.type,at,passable,Callable(),true,{"wood":0})

# Resume a surveyed outer curtain saved by the source game. Planning a new
# curtain requires the separate terrain and suburb survey from V184.
static func continue_outer_ring(state:Dictionary,city:Dictionary,context_for:Callable,runtime_for:Callable,rule:Callable,global_terrain:Callable=Callable())->bool:
 Aside.breathe()
 var plan:Variant=city.get("outerRingV184")
 var old:Variant=city.get("stoneDefensePlanV166",city.get("defensePlanV139"))
 if not plan is Dictionary or not plan.get("slots") is Array or plan.slots.is_empty() or not old is Dictionary or old.get("slots",[]).is_empty():return false
 var all:=District.all_buildings(city);var live:=[];var waiting:=0;var fort_waiting:=0
 for ctx in District.contexts(city):
  for building in ctx.economy.buildings:
   if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
   if not building.get("ready",false):
    waiting+=1
    if building.type in FORTS:fort_waiting+=1
   if building.type in FORTS and not building.get("outerRingV184",false):
    var b:Dictionary=building.duplicate();b.x=float(b.x)+(int(ctx.c)-int(city.c))*225.0;b.z=float(b.z)+(int(ctx.r)-int(city.r))*195.0;live.append(b)
 if not city.get("outerRingPreviewOnlyV190",false):
  var missing:=0;var constructing:=0
  for slot in old.slots:
   if slot.type not in Perimeter.Profile.TOWERS and not Perimeter.covered(slot,live,true):missing+=1
  for b in live:
   if not b.get("ready",false) and b.type not in Perimeter.Profile.TOWERS:constructing+=1
  if missing>0 or constructing>0:
   city.outerRingDiagnosticV184={"reason":"old-wall-first","missing":missing,"constructing":constructing,"at":state.time};return false
  var outline:Array=HistoricUrban.Layout.outline(old)
  if outline.size()>=3:
   for slot in plan.slots:
    var p:=Vector2(slot.x,slot.z)
    if TerrainPlan.inside(p,outline) and HistoricUrban.distance_to_curtain(p,outline)>3.5:
     city.outerRingDiagnosticV184={"reason":"invalid-interior-outer-wall","at":state.time};return false
 var index:=int(plan.get("nextIndex",0));var unfinished:=false;var inner_building:=false
 for b in all:
  if float(b.get("hp",0))<=0 or b.get("ready",false) or b.type not in FORTS:continue
  if b.get("outerRingV184",false):unfinished=true
  else:inner_building=true
 var pending:bool=index<plan.slots.size() or unfinished
 if inner_building or fort_waiting>=2:
  if pending:city.outerRingDiagnosticV184={"reason":"inner-wall-building" if inner_building else "construction-backlog","index":index,"total":plan.slots.size(),"at":state.time}
  return pending
 var team:=int(city.team);var realm:Dictionary=city.economy.realms[team];var stock:Dictionary=realm.resources
 if float(realm.pop)<11 or waiting>3 or float(stock.get("wood",0))<14 or (not nearby_drinking_water(city,realm) and float(stock.get("water",0))<float(realm.pop)*1.1):
  if pending:city.outerRingDiagnosticV184={"reason":"saving-for-outer-ring","index":index,"total":plan.slots.size(),"at":state.time}
  return pending
 if index>=plan.slots.size():
  city.outerRingDiagnosticV184={"reason":"finishing" if unfinished else "complete","total":plan.slots.size(),"at":state.time};return unfinished
 var slot:Dictionary=plan.slots[index];var type:=str(slot.get("type",""))
 if type not in FORTS:return false
 var cost:Dictionary=Econ.DATA.data.buildings[type].cost
 var budget:=budget_error(state,city,cost)
 if not budget.is_empty():city.outerRingDiagnosticV184={"reason":budget,"index":index,"at":state.time};return pending
 if not Econ.can_afford(stock,cost) or (float(stock.get("wood",0))-float(cost.get("wood",0))<12 or (float(cost.get("stone",0))>0 and float(stock.get("stone",0))-float(cost.get("stone",0))<18) or (float(cost.get("plank",0))>0 and float(stock.get("plank",0))-float(cost.get("plank",0))<8)):return true
 var dc:=floori((float(slot.x)+112.5)/225.0);var dr:=floori((float(slot.z)+97.5)/195.0)
 var ctx:Variant=context_for.call(city,Vector2i(int(city.c)+dc,int(city.r)+dr))
 if not ctx is Dictionary:return true
 var nav:LocalNavigation=runtime_for.call(ctx).nav;var local:Dictionary=slot.duplicate(true);local.x=float(slot.x)-dc*225.0;local.z=float(slot.z)-dr*195.0;local.outerRingV184=true;local.team=team;local.hp=350
 var terrain:Callable=Callable()
 if global_terrain.is_valid():terrain=func(x,z):return global_terrain.call(city,x+dc*225.0,z+dr*195.0)
 if not str(rule.call(ctx,type)).is_empty() or blocked(local,ctx.economy.buildings,nav,terrain) or deposit_blocked(local,ctx.world):
  city.outerRingDiagnosticV184={"reason":"site-blocked","index":index,"at":state.time};return int(state.ages[team])<4
 var passable=func(x,z,_team):return terrain.call(x,z) if terrain.is_valid() else terrain_open(nav,x,z)
 if not survey_delivery(city,ctx,local,nav,runtime_for):return false
 var result:=suburb_site(city,ctx,local,passable,true)
 if result.has("error"):
  city.outerRingDiagnosticV184={"reason":result.error,"index":index,"at":state.time};return int(state.ages[team])<4
 var building:Dictionary=result.building
 for key in ["woodFortTierV1757","accessEntry","wallAxis","wallAngleV175","palisadeSpanV167","extendedPalisadeV166","drawnWallV175","cliffEmbedStartV179","cliffEmbedEndV179"]:
  if local.has(key):building[key]=local[key]
 building.fortificationEra=int(state.ages[team]);building.outerRingV184=true;building.plannedDefense=true
 if building.type=="watchtower" and building.fortificationEra==0 and not building.has("woodFortTierV1757") and not OS.get_cmdline_user_args().has("--classic-homes"):building.woodFortTierV1757=3
 if building.type in Perimeter.Profile.TOWERS or building.type in Perimeter.Profile.GATES:
  WallDraw.align_planned_structure(building,District.physical_buildings(city,ctx))
 ctx.economy.buildings.append(building);Builder.clear_footprint(ctx.world,building);nav.rebuild(ctx.economy.buildings,ctx.world.resources)
 plan.nextIndex=index+1;city.outerRingDiagnosticV184={"reason":"building","index":index+1,"total":plan.slots.size(),"at":state.time};return true

# Rectangular fallback from stoneVillageWallPlan in stone-village-defenses-v166.
static func wall_plan(buildings: Array,seed: int,options: Dictionary={}) -> Dictionary:
 Aside.breathe()
 var hall:Dictionary={"x":0,"z":0};var xs:Array=[];var zs:Array=[]
 for b in buildings:
  if float(b.get("hp",0))<=0 or b.get("virtual",false):continue
  if b.type=="hall":hall=b;break
 for b in buildings:
  if b.type=="house" and float(b.get("hp",0))>0 and not b.get("virtual",false):xs.append(absf(float(b.x)-float(hall.x)));zs.append(absf(float(b.z)-float(hall.z)))
 xs.sort();zs.sort()
 var rx:=ceili(clampf((float(xs[floori((xs.size()-1)*0.90)]) if not xs.is_empty() else 25.0)+14+float(options.get("extraX",0)),42,70)/14.0)*14
 var rz:=ceili(clampf((float(zs[floori((zs.size()-1)*0.90)]) if not zs.is_empty() else 25.0)+14+float(options.get("extraZ",0)),42,70)/14.0)*14
 var origin:=Vector2(float(hall.x)+float(options.get("dx",0)),float(hall.z)+float(options.get("dz",0)));var slots:=[]
 var push=func(type,x,z,axis):slots.append({"type":type,"x":floor((x+origin.x)*2+0.5)/2,"z":floor((z+origin.y)*2+0.5)/2,"wallAxis":axis})
 for z in [-rz,rz]:push.call("woodgate",0,z,0)
 for x in [-rx,rx]:
  for z in [-rz,rz]:push.call("watchtower",x,z,0)
 for z in [-rz,rz]:
  for side in [-1,1]:
   var distance:=float(rx)-7;var parts:=maxi(1,ceili(distance/35.0))
   for i in parts:
    var a:=7+distance*i/parts;var b:=7+distance*(i+1)/parts
    push.call("palisade",side*(a+b)/2,z,0);slots.back().palisadeSpanV167=b-a
 for x in [-rx,rx]:
  var parts:=maxi(2,ceili(2.0*rz/42.0))
  for i in parts:
   var a:float=-rz+2.0*rz*i/parts;var b:float=-rz+2.0*rz*(i+1)/parts
   push.call("palisade",x,(a+b)/2,1);slots.back().palisadeSpanV167=b-a
 for slot in slots:
  if slot.type=="woodgate":slot.extendedPalisadeV166=true
 return {"version":167,"slots":slots,"gateOpenings":2,"rx":rx,"rz":rz,"shape":"rectangular-wooden-palisade","nextIndex":0,"constructed":0,"blocked":0,"seed":seed}

# Unbuilt long spans in rectangular surveys use the same paid sections as drawn walls.
# Close the hall and the built-up core before surveying the expensive
# outer circuit. A dry compact option still uses normal placement, payment,
# material delivery, builders and physical breach checks.
static func capital_inner_plan(city:Dictionary,nav:LocalNavigation,ground:Callable=Callable())->Dictionary:
 Aside.breathe()
 var buildings:Array=city.economy.buildings
 var hall:Dictionary={}
 for b:Dictionary in buildings:
  if b.type=="hall" and not b.get("virtual",false):hall=b;break
 if hall.is_empty():return {}
 var center:=Vector2(float(hall.x),float(hall.z))
 var passable:Callable=Callable()
 if ground.is_valid():passable=func(x,z):return ground.call(city,x,z)
 for radius:float in [16.0,20.0,24.0,28.0,32.0,36.0,40.0]:
  var slots:Array=[]
  for edge:float in [-radius,radius]:
   slots.append({"type":"woodgate","x":center.x,"z":center.y+edge,"wallAngleV175":0.0})
   for side:int in [-1,1]:
    slots.append({"type":"palisade","x":center.x+float(side)*(radius+3.5)*0.5,"z":center.y+edge,"wallAngleV175":0.0,"palisadeSpanV167":radius-3.5})
    slots.append({"type":"palisade","x":center.x+edge,"z":center.y+float(side)*radius*0.5,"wallAngleV175":PI/2.0,"palisadeSpanV167":radius})
  if slots.any(func(slot):return blocked(slot,buildings,nav,passable) or deposit_blocked(slot,city.world)):continue
  var corners:Array=[]
  for point:Vector2 in [Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(radius,radius),Vector2(-radius,radius)]:
   corners.append({"x":center.x+point.x,"z":center.y+point.y})
  return {"version":177,"slots":slots,"outlineV176":corners,"shape":"compact-capital-palisade","civicCapitalInnerV2":true,"gateOpenings":2,"nextIndex":0,"constructed":0}
 return {}

static func divide_rectangular_curtains(plan:Dictionary,buildings:Array)->void:
 Aside.breathe()
 if plan.get("civicCapitalInnerV2",false):return
 if plan.get("shape","")!="rectangular-wooden-palisade" or plan.get("standardWallSpans",false):return
 plan.outlineV176=HistoricUrban.Layout.outline(plan)
 var sections: Array=[]
 for slot:Dictionary in plan.slots:
  if slot.type not in Perimeter.Profile.WALLS or Perimeter.Profile.span(slot)<=8. or Perimeter.covered(slot,buildings):
   sections.append(slot);continue
  var ends:=WallDraw.end_points(slot)
  var divided:=WallDraw.plan([WallDraw.as_point(ends[0]),WallDraw.as_point(ends[1])],"straight",128)
  for section:Dictionary in divided.segments:
   section.type=slot.type;section.plannedDefense=true
   sections.append(section)
 plan.slots=sections
 plan.standardWallSpans=true

static func initial_material(age:int,rule:Callable)->String:
 if age>=5:return ""
 # A gatehouse requires a completed stone wall: do not make that circular
 # prerequisite force every new masonry town to begin with timber.
 if age>=1 and str(rule.call("stonewall")).is_empty():
  if age>=4 and str(rule.call("reinforced_wall")).is_empty():return "reinforced_wall"
  return "stonewall"
 if str(rule.call("woodgate")).is_empty() and str(rule.call("palisade")).is_empty():return "palisade"
 return ""

static func initial_plan(plan:Dictionary,wall:String,age:int)->Dictionary:
 Aside.breathe()
 var result:=plan.duplicate(true);result.fortificationEra=age;result.localCurtainRepairs=true
 divide_rectangular_curtains(result,[])
 for slot:Dictionary in result.get("slots",[]):
  if slot.type in ["palisade","stonewall","reinforced_wall"]:slot.type=wall
  elif slot.type in ["woodgate","gatehouse"]:slot.type="woodgate" if wall=="palisade" else "gatehouse"
  elif slot.type in ["watchtower","stonetower"]:slot.type="watchtower" if wall=="palisade" else "stonetower"
  if age==0 and slot.type=="watchtower" and not slot.has("woodFortTierV1757") and not OS.get_cmdline_user_args().has("--classic-homes"):
   slot.woodFortTierV1757=3
  slot.fortificationEra=age
 result.slots=result.slots.filter(func(slot):return slot.type not in Perimeter.Profile.TOWERS)+result.slots.filter(func(slot):return slot.type in Perimeter.Profile.TOWERS)
 return result

static func eligibility(age: int,pop: float,houses: int,services: int,waiting: int,stock: Dictionary,near_water:=false) -> Dictionary:
 var food:=0.0
 for key in ["bread","meat","fish","grain","berries","vegetables"]:food+=float(stock.get(key,0))
 var reason: Variant="modern-era" if age>=5 else "population" if pop<5 else "housing" if houses<2 else "services" if services<1 else "construction-backlog" if waiting>3 else "timber-reserve" if float(stock.get("wood",0))<12 else "water" if not near_water and float(stock.get("water",0))<pop else "food" if food<pop*1.4 else null
 return {"ok":reason==null,"reason":reason}

static func threat(state: Dictionary,team: int,city: Dictionary) -> bool:
 for landmark in state.get("landmarks",[]):
  if landmark.get("kind")=="village" and not landmark.get("destroyedV276",false) and landmark.get("raiderV280",true)!=false and Discovery.village_type(landmark)=="raiders" and absi(int(landmark.c)-int(city.c))+absi(int(landmark.r)-int(city.r))<=26:return true
 for army in state.get("armies",[]):
  if int(army.team)==team or army.get("hiddenInBandV274",false) or absi(int(army.c)-int(city.c))+absi(int(army.r)-int(city.r))>10:continue
  for unit in state.get("units",[]):
   if int(unit.team)==int(army.team) and float(unit.get("hp",0))>0 and unit.kind!="scout":return true
 return float(state.get("peaceUntilV276",0))<=float(state.get("time",0)) and float(city.economy.realms[team].pop)>=12

static func footprint(slot: Dictionary) -> Dictionary:
 var part:Dictionary=slot.duplicate();part.hp=350
 if part.type=="woodgate" and part.get("extendedPalisadeV166",false):part.navWidth=7.2;part.navDepth=1.1
 return Local.clearance(part)

static func deposit_blocked(slot:Dictionary,world:Dictionary)->bool:
 var bounds:=footprint(slot)
 for resource in world.get("resources",[]):
  if resource.get("removed",false) or resource.get("kind","") in ["tree","berry","game","fish"]:continue
  if absf(float(resource.x)-float(slot.x))<float(bounds.rx)+4 and absf(float(resource.z)-float(slot.z))<float(bounds.rz)+4:return true
 return false

# The original footprint test reserves the entire planned wall corridor.
static func crosses(slot: Dictionary,building: Dictionary,pad:=1.0) -> bool:
 Aside.breathe()
 var type:=str(slot.get("type",""));var axis:=bool(slot.get("wallAxis",false));var rect:Dictionary={}
 if type in ["palisade","stonewall","reinforced_wall"] and slot.has("wallAngleV175") and slot.wallAngleV175!=null:rect=Local.wall_footprint(slot,0.0)
 elif type=="palisade":
  var half:=float(slot.get("palisadeSpanV167",14 if slot.get("extendedPalisadeV166",false) else 7))/2.0;rect={"rx":1.5 if axis else half,"rz":half if axis else 1.5}
 elif type in ["stonewall","reinforced_wall"]:rect={"rx":1.5 if axis else 3.5,"rz":3.5 if axis else 1.5}
 elif type=="woodgate":
  var half:=7.2 if slot.get("extendedPalisadeV166",false) else 3.6;rect={"rx":1.5 if axis else half,"rz":half if axis else 1.5}
 elif type=="gatehouse":rect={"rx":5.1 if axis else 5.4,"rz":5.4 if axis else 5.1}
 elif type=="stonetower":rect={"rx":5.2,"rz":5.0}
 elif type=="watchtower":rect={"rx":3.0,"rz":3.0}
 else:return false
 var kind:=str(building.get("type",""));var other:Dictionary={"rx":5.0,"rz":5.0}
 if kind=="field":other={"rx":float(building.get("width",48))/2,"rz":float(building.get("depth",32))/2}
 elif kind=="market":other={"rx":11.0,"rz":10.2}
 elif kind=="hall":other={"rx":5.6,"rz":5.0}
 elif kind=="house":other={"rx":4.0,"rz":3.6}
 elif kind=="well":other={"rx":3.2,"rz":3.2}
 var dx:=float(building.x)-float(slot.x);var dz:=float(building.z)-float(slot.z)
 if absf(dx)>=float(rect.rx)+float(other.rx)+pad or absf(dz)>=float(rect.rz)+float(other.rz)+pad:return false
 if slot.has("wallAngleV175") and slot.wallAngleV175!=null and type in ["palisade","stonewall","reinforced_wall"]:
  var c:=cos(float(slot.wallAngleV175));var sn:=sin(float(slot.wallAngleV175));var half:=float(slot.get("palisadeSpanV167",7))/2
  var thin:=2.35 if type=="palisade" and int(slot.get("woodFortTierV1757",0))==2 else 1.1
  return absf(dx*c-dz*sn)<half+absf(c)*float(other.rx)+absf(sn)*float(other.rz)+pad and absf(dx*sn+dz*c)<thin+absf(sn)*float(other.rx)+absf(c)*float(other.rz)+pad
 return true

static func crosses_ring(building: Dictionary,plan: Variant,pad:=1.0,field:=false) -> bool:
 if not plan is Dictionary:return false
 var checked:Dictionary=building.duplicate()
 if field:checked.type="field"
 for slot in plan.get("slots",[]):
  if crosses(slot,checked,pad):return true
  if field and absf(float(slot.x)-float(building.x))<float(building.get("width",48))/2+6 and absf(float(slot.z)-float(building.z))<float(building.get("depth",32))/2+6:return true
 return false

static func field_score(point: Vector2,farm: Vector2,fields: Array,global_point: Vector2) -> float:
 var cluster:=0.0
 if not fields.is_empty():
  cluster=INF
  for field in fields:cluster=minf(cluster,point.distance_to(Vector2(field.x,field.z)))
 return point.distance_to(farm)+maxf(0,74-global_point.length())*4+minf(80,cluster)*0.55

static func terrain_open(nav: LocalNavigation,x: float,z: float) -> bool:
 var index:=nav.index(x,z)
 return index>=0 and nav.base[index]!=0

# Navigation ends at a district edge. A short curtain may reach the next
# district or embed its end in a real cliff just like a player-drawn wall.
static func repair_blocked(slot:Dictionary,ctx:Dictionary,nav:LocalNavigation,city:Dictionary,ground:Callable)->bool:
 Aside.breathe()
 if not ground.is_valid():return blocked(slot,ctx.economy.buildings,nav)
 var offset:=Vector2((int(ctx.c)-int(city.c))*225.,(int(ctx.r)-int(city.r))*195.)
 var sample:=func(x,z):return ground.call(city,x+offset.x,z+offset.y)
 var passable:=func(x,z):return sample.call(x,z).passable
 if slot.type not in Perimeter.Profile.WALLS or not slot.has("wallAngleV175") or Perimeter.Profile.span(slot)>8.:
  return blocked(slot,ctx.economy.buildings,nav,passable)
 for b:Dictionary in ctx.economy.buildings:
  if b.get("hp",0)>0 and not b.get("virtual",false) and b.type not in FORTS and crosses(slot,b,1.2):return true
 var ends:=WallDraw.end_points(slot)
 for point:Vector2 in [ends[0],ends[1]]:
  var footing:Dictionary=sample.call(point.x,point.y)
  if not footing.passable and footing.kind not in Perimeter.NATURAL_BARRIERS:return true
 return not WallDraw.terrain_error(slot,passable,func(x,z):return sample.call(x,z).height).is_empty()

static func blocked(slot: Dictionary,buildings: Array,nav: LocalNavigation,terrain: Callable=Callable()) -> bool:
 Aside.breathe()
 var extent:Dictionary=footprint(slot)
 for b in buildings:
  if b.get("virtual",false) or b.get("type","") in FORTS or float(b.get("hp",0))<=0:continue
  if crosses(slot,b,1.2):return true
 if slot.get("coastalShoreRepair",false) and slot.type in ["palisade","stonewall","reinforced_wall"]:
  var dry=func(x,z):return terrain.call(x,z) if terrain.is_valid() else terrain_open(nav,x,z)
  return not WallDraw.terrain_error(slot,dry).is_empty()
 var span:=Perimeter.Profile.span(slot);var count:=maxi(1,ceili(span/3.5))
 var angle:=float(slot.get("wallAngleV175",PI/2 if slot.get("wallAxis",false) else 0))
 for i in range(count+1):
  var d:float=(float(i)/count-0.5)*span;var x:float=float(slot.x)+cos(angle)*d;var z:float=float(slot.z)-sin(angle)*d
  if not (terrain.call(x,z) if terrain.is_valid() else terrain_open(nav,x,z)):return true
 return false

# Source fallback surveys the rectangular corridor against real terrain and
# existing structures when a terrain-following plan cannot be placed.
static func survey(city: Dictionary,seed: int,nav: LocalNavigation) -> Dictionary:
 Aside.breathe()
 var buildings:Array=city.economy.buildings;var best:Dictionary={};var best_score:=-INF;var visited:Dictionary={}
 var hall:Dictionary={"x":0,"z":0};var homes:Array=[]
 for building in buildings:
  if building.type=="hall" and float(building.get("hp",0))>0:hall=building;break
 for building in buildings:
  if building.type=="house" and float(building.get("hp",0))>0:homes.append(building)
 homes.sort_custom(func(a,b):return Vector2(a.x,a.z).distance_squared_to(Vector2(hall.x,hall.z))<Vector2(b.x,b.z).distance_squared_to(Vector2(hall.x,hall.z)))
 homes=homes.slice(0,maxi(1,ceili(homes.size()*0.9)))
 for ex in [0,14,28]:
  for ez in [0,14,28]:
   for dx in [0,-7,7,-14,14]:
    for dz in [0,-7,7,-14,14]:
     var candidate:=wall_plan(buildings,seed,{"extraX":ex,"extraZ":ez,"dx":dx,"dz":dz})
     var key:="%s:%s:%s:%s" % [candidate.rx,candidate.rz,candidate.slots[0].x,candidate.slots[0].z]
     if visited.has(key):continue
     visited[key]=true;var core_fits:=true
     for home in homes:
      if absf(float(home.x)-float(hall.x)-dx)>float(candidate.rx)-9 or absf(float(home.z)-float(hall.z)-dz)>float(candidate.rz)-9:core_fits=false;break
     if not core_fits:continue
     var viable:=0;var failed:=0
     for slot in candidate.slots:
      if blocked(slot,buildings,nav):failed+=1
      else:viable+=1
     var score:float=viable*4-failed*100-candidate.slots.size()*1.3-(candidate.rx+candidate.rz)*0.1-(absi(dx)+absi(dz))*0.03
     if score>best_score:best_score=score;best=candidate;best.initialViable=viable;best.initialBlocked=failed
 if best.is_empty():best=wall_plan(buildings,seed)
 best.terrainSurveyV176=true;best.verifiedAtTechV167=true
 return best

# A funded first curtain can delay the Bronze advance, but never forever.
static func age_gate(city: Dictionary,age: int,time: float,limit:=6600.0) -> bool:
 Aside.breathe()
 var plan:Variant=city.get("stoneDefensePlanV166")
 if plan is Dictionary and plan.get("closedRingV177",false):limit=maxf(limit,9000.0)
 if age!=0 or time>=limit or not plan is Dictionary or plan.get("slots",[]).is_empty():return false
 var local:=[]
 for ctx in District.contexts(city):
  for building in ctx.economy.buildings:
   if float(building.get("hp",0))<=0 or building.get("virtual",false):continue
   var shifted:Dictionary=building.duplicate();shifted.x=float(building.x)+(int(ctx.c)-int(city.c))*225.0;shifted.z=float(building.z)+(int(ctx.r)-int(city.r))*195.0;local.append(shifted)
 var ready:=0
 for slot in plan.slots:
  for building in local:
   if building.type==slot.type and building.get("ready",false) and not building.get("disabled",false) and Vector2(building.x,building.z).distance_to(Vector2(slot.x,slot.z))<(1.0 if slot.get("drawnWallV175",false) else 4.5):ready+=1;break
 return ready<plan.slots.size()

# Pay for upgrades from city stock and keep the old defenses standing during work.
## Computer towns mend their damaged walls by the same orders and prices as the player:
## one section at a time, worst first, from what the household does not need.
static func mend_walls(state:Dictionary,city:Dictionary)->bool:
 Aside.breathe()
 var worst:={};var share:=.12
 for ctx in District.contexts(city):
  for building in ctx.economy.buildings:
   if building.type not in FORTS:continue
   if building.get("wallUpgradeV184") is Dictionary and building.wallUpgradeV184.get("repair",false):return true
   if float(building.get("hp",0))<=0. or Operations.damage_share(building)<=share:continue
   if Operations.wall_repair_plan(state,ctx,building).has("error"):continue
   share=Operations.damage_share(building);worst={"ctx":ctx,"building":building}
 if worst.is_empty():return false
 var plan:=Operations.wall_repair_plan(state,worst.ctx,worst.building)
 if not budget_error(state,city,plan.cost,true).is_empty():return false
 return Operations.repair_wall(state,worst.ctx,worst.building).has("upgrade")

static func upgrade_old_walls(state: Dictionary,city: Dictionary,rule: Callable) -> bool:
 Aside.breathe()
 var team:=int(city.team);var research:Array=state.get("research",[])
 if int(state.ages[team])<1 or team>=research.size() or "stone_fortifications" not in research[team].get("known",[]):return false
 var priority:=Growth.masonry_town(state,city)
 if not priority and city.get("stoneDefensePlanV166") is Dictionary and not city.get("perimeterIntegrity",{}).get("closed",false):return false
 var candidates:=[];var outer:=[];var active:=0;var waiting:=0
 for ctx in District.contexts(city):
  for building in ctx.economy.buildings:
   if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
   if building.get("wallUpgradeV184") is Dictionary:active+=1
   if not building.get("ready",false) and (not priority or not building.get("streetHome",false)):waiting+=1
   if building.get("ready",false) and not building.get("disabled",false) and building.type in ["palisade","woodgate","watchtower"]:
    var order:={"ctx":ctx,"building":building}
    if building.get("outerRingV184",false):outer.append(order)
    else:candidates.append(order)
 # Preserve construction order so crews advance along one stretch.
 candidates.append_array(outer)
 if candidates.is_empty():return false
 var concurrent:=clampi(int(city.get("builderCount",1))-1,2,6) if priority else mini(3,maxi(1,ceili(float(city.get("builderCount",1)))))
 if active>=concurrent or (not priority and waiting>4):return true
 var stock:Dictionary=city.economy.realms[team].resources;var ordered:=0
 var wait_reason:=""
 var budgets:Dictionary={}
 for item in candidates:
  if active>=concurrent:break
  if item.building.get("wallUpgradeV184") is Dictionary:continue
  var ctx:Dictionary=item.ctx
  var check=func(type):return rule.call(ctx,type)
  var plan:=Operations.wall_upgrade_plan(state,ctx,item.building,"stone",check)
  if plan.has("error"):continue
  var cost:Dictionary=plan.cost
  if not budgets.has(cost):budgets[cost]=budget_error(state,city,cost,priority)
  var budget:String=budgets[cost]
  if not budget.is_empty():
   wait_reason=budget
   if priority:continue
   city.aiDefenseDiagnosticV184={"reason":budget,"at":state.time}
   return false
  if not Econ.can_afford(stock,cost) or (not priority and (float(stock.get("wood",0))-float(cost.get("wood",0))<12 or (float(cost.get("stone",0))>0 and float(stock.get("stone",0))-float(cost.get("stone",0))<18) or (float(cost.get("plank",0))>0 and float(stock.get("plank",0))-float(cost.get("plank",0))<8))):
   city.aiDefenseDiagnosticV184={"reason":"saving-for-old-wall-upgrade","type":item.building.type,"active":active,"at":state.time};return true
  var result:=Operations.upgrade_wall(state,ctx,item.building,"stone",check)
  if result.has("upgrade"):
   ordered+=1;active+=1
   budgets.clear()
 if ordered>0 or active>0:
  city.aiDefenseDiagnosticV184={"reason":"upgrading-old-wall","active":active,"ordered":ordered,"at":state.time};return true
 city.aiDefenseDiagnosticV184={"reason":"old-wall-upgrade-site-error" if wait_reason.is_empty() else wait_reason,"at":state.time};return false

static func update_builders(state: Dictionary,city: Dictionary) -> void:
 Aside.breathe()
 var team:=int(city.team);var pop:=float(city.economy.realms[team].pop)
 var research:Array=state.get("research",[]);var known:Array=research[team].get("known",[]) if team<research.size() else []
 city.masonrySupplyWork=Growth.needs_masonry(state,city)
 if city.masonrySupplyWork and not city.has("bronzeMasonryStartedAt"):city.bronzeMasonryStartedAt=state.time
 var builder_nation:=posmod(int(state.get("seed",0))+team*7,3)==1
 var villages:bool=city.get("villagePlan",false) and pop>=9
 if villages or (pop>=8 and "fortifications" in known) or (builder_nation and pop>=6):
  var crews:=3 if pop>=16 and city.get("stoneDefensePlanV166") is Dictionary else 2
  if crews==3 and (not city.get("perimeterIntegrity",{}).get("closed",false) or (Growth.masonry_town(state,city) and not city.get("bronzeStoneCurtain",false))):
   crews=clampi(floori(pop/4.5),3,10)
  if villages:crews=maxi(crews,clampi(floori(pop/3.),3,8))
  city.builderCount=crews

const CivicWatch=preload("res://scripts/civic_watch.gd")
const Raids=preload("res://scripts/world_raids.gd")

# This is a paid route response, separate from the surrounding wall survey.
static func route_tower(state:Dictionary,city:Dictionary,runtime:Dictionary,rule:Callable,runtime_for:Callable,context_rule:Callable,global_terrain:Callable)->bool:
 Aside.breathe()
 var event:=CivicWatch.nearby_route(state,city)
 if event.is_empty() or int(event.pressure)<=4 or int(event.hits)<1:return false
 if float(city.get("civicTowerAtV1",0.0))>float(state.time):return false
 city.civicTowerAtV1=float(state.time)+55.0
 var site:=Raids.raid_site(city,event)
 var team:=int(city.team)
 var age:=int(state.ages[team])
 if Raids.defence(state,site,age,event).full:return false
 var direction:=Vector2(float(event.fc)-float(site.c),float(event.fr)-float(site.r)).normalized()
 if direction==Vector2.ZERO:return false
 var origin:=Vector2.ZERO
 for b:Dictionary in site.economy.buildings:
  if b.type=="hall":
   origin=Vector2(b.x,b.z)
   break
 var approach:=origin+direction*70.0
 for b:Dictionary in site.economy.buildings:
  if b.type not in ["watchtower","stonetower","gatehouse","keep"] or b.get("disabled",false) or float(b.get("hp",0))<=0.0:continue
  var point:=Vector2(b.x,b.z)
  var reach:=25.0 if b.type=="watchtower" else 31.0
  if point.distance_to(Geometry2D.get_closest_point_to_segment(point,origin,approach))<=reach:return false
 var work:Dictionary=runtime if is_same(site,city) else runtime_for.call(site) if runtime_for.is_valid() else {}
 if not work.has("nav"):return false
 var nav:LocalNavigation=work.nav
 var ctx_terrain:Callable=Callable()
 if global_terrain.is_valid():
  var ox:float=(float(site.c)-float(city.c))*225.0
  var oz:float=(float(site.r)-float(city.r))*195.0
  ctx_terrain=func(x,z):return global_terrain.call(city,x+ox,z+oz)
 var passable:=func(x,z,_team):return ctx_terrain.call(x,z) if ctx_terrain.is_valid() else terrain_open(nav,x,z)
 var side:=Vector2(-direction.y,direction.x)
 for kind:String in (["stonetower","watchtower"] if age>=1 else ["watchtower"]):
  var locked:String=str(context_rule.call(site,kind)) if context_rule.is_valid() else str(rule.call(kind))
  if not locked.is_empty() or not budget_error(state,city,Econ.DATA.data.buildings[kind].cost).is_empty():continue
  for depth:float in [29.0,41.0,20.0]:
   for offset:float in [12.0,-12.0,18.0,-18.0]:
    var point:=origin+depth*direction+offset*side
    var slot:Dictionary={"type":kind,"x":point.x,"z":point.y}
    if blocked(slot,site.economy.buildings,nav,ctx_terrain) or deposit_blocked(slot,site.world):continue
    if not nav.preserves_access(slot,site.economy.buildings,site.world.get("workers",{}),site.economy.get("cargo",[])):continue
    if not is_same(city,site) and not runtime_for.is_valid():continue
    if not survey_delivery(city,site,slot,nav,runtime_for):continue
    var build_economy:=placement_economy(city,site,slot)
    var result:=Econ.place_building(build_economy,team,kind,point,passable,Callable(),true)
    if not result.has("building"):continue
    var tower:Dictionary=result.building
    if kind=="watchtower" and int(state.ages[team])==0 and not OS.get_cmdline_user_args().has("--classic-homes"):tower.woodFortTierV1757=3
    tower.civicRaidTowerV1=true
    site.economy.buildings.append(tower)
    Builder.clear_footprint(site.world,tower)
    nav.rebuild(site.economy.buildings,site.world.resources)
    return true
 return false

# A planned timber section stays in the plan after its wall is upgraded to
# masonry. Compare the kind of structure, not the exact material: otherwise
# the same section is ordered, upgraded and ordered again on one spot.
static func slot_occupied(slot:Dictionary,buildings:Array)->bool:
 var family:Array=[slot.type]
 for kinds:Array in [Perimeter.Profile.WALLS,Perimeter.Profile.GATES,Perimeter.Profile.TOWERS]:
  if slot.type in kinds:family=kinds;break
 var reach:=1.0 if slot.get("drawnWallV175",false) else 4.5
 for b:Dictionary in buildings:
  if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type not in family:continue
  if Vector2(b.x,b.z).distance_to(Vector2(slot.x,slot.z))<reach:return true
 return Perimeter.covered(slot,buildings)

# Older saves can hold many copies of one wall section on a single spot.
# Keep the best copy of each; the curtain itself does not change.
static func clear_stacked_walls(state:Dictionary,city:Dictionary,runtime_for:Callable=Callable())->int:
 Aside.breathe()
 var removed:=0
 for ctx:Dictionary in District.contexts(city):
  var kept:Dictionary={}
  var surplus:Array=[]
  for b:Dictionary in ctx.economy.buildings:
   if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type not in Perimeter.Profile.TYPES:continue
   var family:="wall" if b.type in Perimeter.Profile.WALLS else "gate" if b.type in Perimeter.Profile.GATES else "tower"
   var key:=[family,roundi(float(b.x)*10.),roundi(float(b.z)*10.),roundi(fposmod(Perimeter.Profile.angle(b),PI)*50.),roundi(Perimeter.Profile.span(b)*10.)]
   if not kept.has(key):kept[key]=b;continue
   var better:bool=stacked_rank(b)>stacked_rank(kept[key])
   surplus.append([kept[key] if better else b,key])
   if better:kept[key]=b
  for entry:Array in surplus:
   var b:Dictionary=entry[0];var keeper:Dictionary=kept[entry[1]]
   # Soldiers are posted by the exact position, so the kept copy holds them.
   var guards_stay:bool=b.x==keeper.x and b.z==keeper.z and keeper.get("ready",false)
   if not Operations.remove(state,ctx,b,true,guards_stay).has("error"):removed+=1
  if not surplus.is_empty() and runtime_for.is_valid():
   runtime_for.call(ctx).nav.rebuild(ctx.economy.buildings,ctx.world.resources)
 return removed

static func stacked_rank(b:Dictionary)->float:
 var masonry:bool=b.type in ["stonewall","reinforced_wall","gatehouse","stonetower"]
 return (100000. if b.get("ready",false) else 0.)+(10000. if masonry else 0.)+float(b.get("hp",0))

static func tick(state: Dictionary,city: Dictionary,runtime: Dictionary,rule: Callable,natural_plan: Callable=Callable(),context_for: Callable=Callable(),runtime_for: Callable=Callable(),context_rule: Callable=Callable(),global_terrain: Callable=Callable()) -> void:
 Aside.breathe()
 var team:=int(city.team);var age:=int(state.ages[team])
 if not city.get("stackedWallsCleared",false):
  city.stackedWallsCleared=true
  if team>0:clear_stacked_walls(state,city,runtime_for)
 var capital_urgent:bool=CivicWatch.capital_alarm(state,city) and not city.get("civicWallClosedV2",false)
 if not capital_urgent and route_tower(state,city,runtime,rule,runtime_for,context_rule,global_terrain):return
 var existing:Variant=city.get("stoneDefensePlanV166")
 if existing is Dictionary and existing.get("slots",[]).is_empty():existing=null
 if existing is Dictionary and existing.get("civicCapitalInnerV2",false) and city.get("civicWallClosedV2",false):
  city.aiStoneDefenseStatusV166={"reason":"civic-capital-closed","at":state.time}
  return
 # Later-founded towns may start their first curtain. Once planned, the
 # paid repair/upgrade system continues it without rebuilding timber pieces.
 if age>=5 or (age>0 and not capital_urgent and existing is Dictionary and not existing.get("slots",[]).is_empty()):return
 if float(state.time)<float(city.get("nextStoneDefenseCheckV166",0)):return
 city.nextStoneDefenseCheckV166=float(state.time)+9
 var all:=District.all_buildings(city);var realm:Dictionary=city.economy.realms[team];var stock:Dictionary=realm.resources
 if not capital_urgent and not existing is Dictionary and float(realm.pop)<8 and not threat(state,team,city):return
 var houses:=0;var services:=0;var waiting:=0;var defenses_pending:=0
 for b in all:
  if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
  if not b.get("ready",false):
   if not b.get("streetHome",false):waiting+=1
   if b.type in FORTS:defenses_pending+=1
  elif b.type=="house":houses+=1
  elif b.type in ["study","well","market","warehouse","cellar"] or (b.type=="lumber" and nearby_drinking_water(city,realm)):services+=1
 var check:=eligibility(age,maxf(float(realm.pop),5 if existing is Dictionary else 0),houses,services,waiting,stock,nearby_drinking_water(city,realm))
 if not check.ok:city.aiStoneDefenseStatusV166={"reason":check.reason,"at":state.time};return
 var wall:=initial_material(age,rule)
 if wall.is_empty() and not existing is Dictionary:city.aiStoneDefenseStatusV166={"reason":"fortification-research-or-materials","at":state.time};return
 if defenses_pending>=2:city.aiStoneDefenseStatusV166={"reason":"construction-in-progress","at":state.time};return
 var nav:LocalNavigation=runtime.nav
 if age==0 and CivicWatch.is_capital(state,city) and not city.get("civicWallClosedV2",false) and (not existing is Dictionary or not existing.get("civicCapitalInnerV2",false)):
  var invested:bool=District.all_buildings(city).any(func(b):return b.type in FORTS and float(b.get("hp",0))>0.0)
  if not invested:
   var compact:=capital_inner_plan(city,nav,global_terrain)
   if not compact.is_empty():
    existing=initial_plan(compact,"palisade",age)
    city.stoneDefensePlanV166=existing
 if not existing is Dictionary or existing.get("slots",[]).is_empty():
  var reserved:Variant=city.get("stoneDefenseReserveV168");var clear:=true
  if reserved is Dictionary and int(reserved.get("version",0))>=177 and not reserved.get("slots",[]).is_empty():
   for slot in reserved.slots:
    for ctx in District.contexts(city):
     for b in ctx.economy.buildings:
      if float(b.get("hp",0))<=0 or b.get("virtual",false) or b.type in FORTS:continue
      var shifted:Dictionary=b.duplicate();shifted.x=float(b.x)+(int(ctx.c)-int(city.c))*225.0;shifted.z=float(b.z)+(int(ctx.r)-int(city.r))*195.0
      if crosses(slot,shifted,1.2):clear=false;break
     if not clear:break
    if not clear:break
   if clear:existing=reserved.duplicate(true);existing.verifiedAtTechV167=true;existing.nextIndex=0;existing.constructed=0
  if not existing is Dictionary:existing=natural_plan.call() if natural_plan.is_valid() else null
  if not existing is Dictionary:existing=survey(city,int(state.seed)+int(city.id)*19,nav)
  existing=initial_plan(existing,wall,age)
  city.stoneDefensePlanV166=existing
 # Resume the survey on the next city tick. Detailed access checks can visit
 # the entire navigation grid, so inspect at most two planned sites per turn.
 var first_slot:=clampi(int(existing.get("surveyCursor",0)),0,existing.slots.size())
 var end_slot:=mini(first_slot+2,existing.slots.size())
 for slot_index in range(first_slot,end_slot):
  var original_slot:Dictionary=existing.slots[slot_index]
  var dc:=floori((float(original_slot.x)+112.5)/225.0);var dr:=floori((float(original_slot.z)+97.5)/195.0)
  var ctx:Variant=city if dc==0 and dr==0 else (context_for.call(city,Vector2i(int(city.c)+dc,int(city.r)+dr)) if context_for.is_valid() else null)
  if not ctx is Dictionary:continue
  var slot:Dictionary=original_slot.duplicate(true);slot.x=float(slot.x)-dc*225.0;slot.z=float(slot.z)-dr*195.0
  if slot_occupied(slot,ctx.economy.buildings):continue
  var cost:Dictionary=Econ.DATA.data.buildings[slot.type].cost
  # A first capital ring remains new construction after the first gate.
  var repair:bool=not existing.get("civicCapitalInnerV2",false) and int(existing.get("constructed",0))>0
  var budget:=budget_error(state,city,cost,repair)
  if not budget.is_empty():
   city.aiStoneDefenseStatusV166={"reason":budget,"at":state.time}
   # Food and housing hold the whole project. A costly tower may wait while
   # the survey considers an affordable gate or stretch of curtain.
   if budget=="civilian-construction-reserve":continue
   return
  if not Econ.can_afford(stock,cost) or float(stock.get("wood",0))-float(cost.get("wood",0))<7 or float(stock.get("stone",0))-float(cost.get("stone",0))<3:continue
  var locked:String=str(context_rule.call(ctx,slot.type)) if context_rule.is_valid() else str(rule.call(slot.type))
  var terrain:Callable=Callable()
  if global_terrain.is_valid():terrain=func(x,z):return global_terrain.call(city,x+dc*225.0,z+dr*195.0)
  if not locked.is_empty():continue
  var local_runtime:Dictionary=runtime if dc==0 and dr==0 else (runtime_for.call(ctx) if runtime_for.is_valid() else {})
  if not local_runtime.has("nav"):continue
  nav=local_runtime.nav
  if slot.type in Perimeter.Profile.TOWERS:WallDraw.align_planned_structure(slot,District.physical_buildings(city,ctx))
  if blocked(slot,ctx.economy.buildings,nav,terrain):continue
  var bounds:Dictionary=footprint(slot);var blocked_deposit:=false
  for resource in ctx.world.get("resources",[]):
   if resource.get("removed",false) or resource.kind in ["tree","berry","game","fish"]:continue
   if absf(float(resource.x)-float(slot.x))<float(bounds.rx)+4 and absf(float(resource.z)-float(slot.z))<float(bounds.rz)+4:blocked_deposit=true;break
  if blocked_deposit:continue
  if slot.type not in ["woodgate","gatehouse"] and not nav.preserves_access(slot,ctx.economy.buildings,ctx.world.get("workers",{}),ctx.economy.get("cargo",[])):continue
  var at:=Vector2(float(slot.x),float(slot.z));var passable=func(x,z,_team):return terrain.call(x,z) if terrain.is_valid() else terrain_open(nav,x,z)
  var build_economy:=placement_economy(city,ctx,slot)
  if slot.get("wallTowerV179",false):
   for index in build_economy.buildings.size():
    var b:Dictionary=build_economy.buildings[index]
    if b.type in ["palisade","stonewall","reinforced_wall"] and Vector2(b.x,b.z).distance_to(at)<1.0:
     var copy:Dictionary=b.duplicate();copy.virtual=true;build_economy.buildings[index]=copy
  if not survey_delivery(city,ctx,slot,nav,runtime_for):continue
  var result:=Econ.place_building(build_economy,team,slot.type,at,passable,Callable(),true)
  if result.has("error"):continue
  var building:Dictionary=result.building
  for key in ["woodFortTierV1757","accessEntry","wallAxis","wallAngleV175","palisadeSpanV167","extendedPalisadeV166","drawnWallV175","terrainDefenseV176","wallTowerV179","cliffEmbedStartV179","cliffEmbedEndV179"]:
   if slot.has(key):building[key]=slot[key]
  if building.get("extendedPalisadeV166",false):building.navWidth=7.2;building.navDepth=1.1
  building.fortificationEra=age;building.historicPalisadeV166=true;building.plannedDefense=true
  if building.type=="watchtower" and building.fortificationEra==0 and not building.has("woodFortTierV1757") and not OS.get_cmdline_user_args().has("--classic-homes"):building.woodFortTierV1757=3
  if building.type in Perimeter.Profile.TOWERS or building.type in Perimeter.Profile.GATES:
   WallDraw.align_planned_structure(building,District.physical_buildings(city,ctx))
  ctx.economy.buildings.append(building);Builder.clear_footprint(ctx.world,building);nav.rebuild(ctx.economy.buildings,ctx.world.resources)
  existing.erase("surveyCursor")
  existing.constructed=int(existing.get("constructed",0))+1;city.aiStoneDefenseStatusV166={"reason":"built","kind":slot.type,"at":state.time};return
 if end_slot<existing.slots.size():
  existing.surveyCursor=end_slot
  city.nextStoneDefenseCheckV166=state.time
  return
 existing.erase("surveyCursor")
 if city.get("aiStoneDefenseStatusV166",{}).get("at",-1)!=state.time:
  city.aiStoneDefenseStatusV166={"reason":"no-site","at":state.time}

# A wall has two work faces. A shoreline or a newly closed curtain can
# isolate the default delivery point while the other face still has a road.
static func reachable_work_face(job:Dictionary,nav:LocalNavigation,depots:Array)->Dictionary:
 var door:Variant=nav.nearest(Local.door(job))
 if door!=null and depots.any(func(d):return nav.reachable(d,door)):return {}
 return other_work_face(job,nav,func(p):return depots.any(func(d):return nav.reachable(d,p)))

# A plan can span separate land masses even on a single campaign tile.
# Check before payment. Only walls admit an alternate work face. A gate
# or tower must retain its actual entrance.
static func survey_delivery(city:Dictionary,ctx:Dictionary,slot:Dictionary,nav:LocalNavigation,runtime_for:Callable)->bool:
 var accessible:=func(p):return DistrictBuilders.can_supply_site(city,ctx,nav,p,runtime_for)
 if accessible.call(Local.door(slot)):return true
 if slot.type not in Perimeter.Profile.WALLS:return false
 var face:=other_work_face(slot,nav,accessible)
 if face.is_empty():return false
 slot.accessEntry=face
 return true

static func other_work_face(job:Dictionary,nav:LocalNavigation,accessible:Callable)->Dictionary:
 var half:=Perimeter.Profile.span(job)*.5
 var depth:=Perimeter.Profile.depth(job)+1.4
 for along:float in [0.,half*.55,-half*.55,half,-half]:
  for side:float in [depth,-depth,depth+1.,-depth-1.]:
   var p:=Perimeter.Profile.world_point(Vector2(along,side),job)
   var landing:Variant=nav.nearest({"x":p.x,"z":p.y},1)
   if landing!=null and accessible.call(landing):return landing
 return {}

static func check_work_faces(city:Dictionary,runtime_for:Callable)->void:
 Aside.breathe()
 for ctx:Dictionary in District.contexts(city):
  var jobs:Array=[]
  for b:Dictionary in ctx.economy.buildings:
   if b.type not in Perimeter.Profile.WALLS or b.get("hp",0)<=0 or b.get("disabled",false) or b.get("virtual",false):continue
   if b.get("wallUpgradeV184") is Dictionary:jobs.append(b.wallUpgradeV184)
   elif not b.get("ready",false):jobs.append(b)
  if jobs.is_empty():continue
  var nav:LocalNavigation=runtime_for.call(ctx).nav
  var depots:Array=[]
  for b:Dictionary in ctx.economy.buildings:
   if b.type not in ["hall","warehouse"] or not b.get("ready",false) or b.get("hp",0)<=0 or b.get("virtual",false):continue
   var door:Variant=nav.nearest(Local.door(b))
   if door!=null:depots.append(door)
  if depots.is_empty():continue
  for job:Dictionary in jobs:
   var face:=reachable_work_face(job,nav,depots)
   if not face.is_empty():job.accessEntry=face

static func repair_survey_stamp(state:Dictionary,city:Dictionary,physical:Array)->Array:
 var geometry:=[]
 for b:Dictionary in physical:
  geometry.append([b.type,b.x,b.z,float(b.get("hp",0))>0,b.get("ready",false),b.get("disabled",false),b.get("virtual",false),
   Perimeter.Profile.angle(b),Perimeter.Profile.span(b),Perimeter.Profile.depth(b),Local.clearance(b),
   b.get("width"),b.get("depth"),b.get("from"),b.get("to"),(b.wallUpgradeV184 is Dictionary and b.wallUpgradeV184.get("roadGateConversion",false)) if b.has("wallUpgradeV184") else false])
 return [int(city.team),int(state.ages[int(city.team)]),int(state.get("terrainRevision",0)),int(state.get("crossingRevision",0)),
  hash(city.get("stoneDefensePlanV166",{})),hash(city.get("stoneDefenseReserveV168",{})),hash(geometry)]

static func begin_repair_survey(state:Dictionary,city:Dictionary,plan:Dictionary,physical:Array,rule:Callable)->Dictionary:
 var working:=plan.duplicate(true)
 var reserved:Variant=city.get("stoneDefenseReserveV168")
 if not working.get("localCurtainRepairs",false) and reserved is Dictionary and working.get("reservedV168",false) and working.has("repairRoutes") and not Perimeter.protects_core(working.get("outlineV176",[]),reserved.get("outlineV176",[]),physical):
  var wall:=initial_material(int(state.ages[int(city.team)]),func(kind):return rule.call(city,kind))
  if not wall.is_empty():working=initial_plan(reserved,wall,int(state.ages[int(city.team)]))
 working.localCurtainRepairs=true
 return {"plan":working,"physical":physical.duplicate(true),"stamp":repair_survey_stamp(state,city,physical),"phase":0,"start":float(state.time)}

static func advance_repair_survey(state:Dictionary,city:Dictionary,job:Dictionary,context_for:Callable,runtime_for:Callable,global_terrain:Callable)->int:
 Aside.breathe()
 if not global_terrain.is_valid():return -1
 # Cheap revisions kill jobs early. Verify the full physical/plan stamp
 # once at commit (not on every flood-fill budget slice).
 if int(city.team)!=job.stamp[0] or int(state.ages[int(city.team)])!=job.stamp[1] or int(state.get("terrainRevision",0))!=job.stamp[2] or int(state.get("crossingRevision",0))!=job.stamp[3]:return -1
 var plan:Dictionary=job.plan;var physical:Array=job.physical
 var passable=func(x,z):return global_terrain.call(city,x,z).passable
 var height=func(x,z):return global_terrain.call(city,x,z).height
 var feature=func(x,z):return global_terrain.call(city,x,z).kind
 var wall_site=func(slot:Dictionary):
  var dc:=floori((float(slot.x)+112.5)/225.0);var dr:=floori((float(slot.z)+97.5)/195.0)
  var tile:=Vector2i(int(city.c)+dc,int(city.r)+dr)
  var ctx:Variant=context_for.call(city,tile)
  if not ctx is Dictionary:return false
  var local:=slot.duplicate();local.x-=dc*225.;local.z-=dr*195.
  return not repair_blocked(local,ctx,runtime_for.call(ctx).nav,city,global_terrain)
 match int(job.phase):
  0:job.shore=Perimeter.repair_shore(plan,physical,passable,feature,height,wall_site)
  1:job.coast=Perimeter.recover_coast(plan,physical,feature)
  2:job.routed=Perimeter.reroute(plan,physical,passable,height,crosses)
  3,5:
   if not job.has("scan"):
    job.scan=Perimeter.begin_breach_survey(plan,physical)
   job.scan.advance(feature)
   if not job.scan.done:return 0
   job.integrity=Perimeter.status_with_geometry(plan,physical,feature,job.scan.has_breach)
   job.erase("scan")
  4:
   var fitted:=false
   if int(job.integrity.geometry_gaps)>0 and int(job.integrity.missing)>0:
    fitted=Perimeter.fit_gate_flanks(plan,physical,passable,height,wall_site)
   if not fitted and not Perimeter.adopt_road_gates(plan,physical,job.integrity):job.phase=5
  6:
   if repair_survey_stamp(state,city,District.physical_buildings(city,city))!=job.stamp:return -1
   city.stoneDefensePlanV166=plan
   city.perimeterIntegrity=job.integrity
   city.nextPerimeterRoute=float(job.start)+180.
   if job.get("shore",false):city.coastalShoreRepairedAt=state.time
   if job.get("coast",false):city.coastalPlanRepairedAt=state.time
   if job.get("routed",false):city.perimeterRoutedAt=state.time
   return 1
 job.phase=int(job.phase)+1
 return 0

# Repair gaps in the first historic curtain with paid masonry while keeping
# every planned gate available to its original road.
static func repair_old(state: Dictionary,city: Dictionary,context_for: Callable,runtime_for: Callable,rule: Callable,global_terrain:Callable=Callable(),runtime:Variant=null) -> bool:
 Aside.breathe()
 # The main loop processes at most one historic survey slice per frame.
 # Direct callers/tests without a runtime keep the original synchronous path.
 var resumed:=false
 if runtime is Dictionary:
  if runtime.has("historicWallSurvey"):return false
  var result:=int(runtime.get("historicWallSurveyResult",0))
  runtime.erase("historicWallSurveyResult")
  if result<0:
   city.nextPerimeterRoute=float(state.time)
   city.nextOldWallRepairV215=float(state.time)+.25
   return false
  if result>0:
   resumed=true
   city.nextOldWallRepairV215=float(state.time)

 var team:=int(city.team);var plan:Variant=city.get("stoneDefensePlanV166")
 if int(state.ages[team])<1 or not plan is Dictionary or plan.get("slots",[]).is_empty() or float(state.time)<float(city.get("nextOldWallRepairV215",0)):return false
 var priority:=Growth.masonry_town(state,city)
 city.nextOldWallRepairV215=float(state.time)+(8. if priority and not city.get("bronzeStoneCurtain",false) else 16.)
 if priority and float(state.time)>=float(city.get("nextWallDeliverySurvey",0)):
  city.nextWallDeliverySurvey=float(state.time)+60.
  check_work_faces(city,runtime_for)
 var pending:=0
 for ctx in District.contexts(city):
  for b in ctx.economy.buildings:
   if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type not in FORTS:continue
   if not b.get("ready",false):pending+=1
 # Larger towns can staff several neighbouring work sites while keeping a crew for civilian work.
 var parallel_sites:=clampi(floori(float(city.get("buildersAssigned",1))*.75),2,6)
 if pending>=parallel_sites:return false
 var physical:=District.physical_buildings(city,city)
 divide_rectangular_curtains(plan,physical)
 var survey_due:=global_terrain.is_valid() and float(state.time)>=float(city.get("nextPerimeterRoute",0))
 if survey_due and runtime is Dictionary:
  runtime.historicWallSurvey=begin_repair_survey(state,city,plan,physical,rule)
  return false
 if survey_due:
  city.nextPerimeterRoute=float(state.time)+180.
  var reserved:Variant=city.get("stoneDefenseReserveV168")
  if not plan.get("localCurtainRepairs",false) and reserved is Dictionary and plan.get("reservedV168",false) and plan.has("repairRoutes") and not Perimeter.protects_core(plan.get("outlineV176",[]),reserved.get("outlineV176",[]),physical):
   # Older repairs could take a shortcut across a whole unbuilt ring. Restore
   # the founding survey while retaining and reusing the physical structures.
   var wall:=initial_material(int(state.ages[team]),func(kind):return rule.call(city,kind))
   if not wall.is_empty():
    plan=initial_plan(reserved,wall,int(state.ages[team]))
    city.stoneDefensePlanV166=plan
  plan.localCurtainRepairs=true
  var passable=func(x,z):return global_terrain.call(city,x,z).passable
  var height=func(x,z):return global_terrain.call(city,x,z).height
  var feature=func(x,z):return global_terrain.call(city,x,z).kind
  var wall_site=func(slot:Dictionary):
   var dc:=floori((float(slot.x)+112.5)/225.0);var dr:=floori((float(slot.z)+97.5)/195.0)
   var tile:=Vector2i(int(city.c)+dc,int(city.r)+dr)
   var ctx:Variant=context_for.call(city,tile)
   if not ctx is Dictionary:return false
   var local:=slot.duplicate();local.x-=dc*225.;local.z-=dr*195.
   return not repair_blocked(local,ctx,runtime_for.call(ctx).nav,city,global_terrain)
  if Perimeter.repair_shore(plan,physical,passable,feature,height,wall_site):city.coastalShoreRepairedAt=state.time
  if Perimeter.recover_coast(plan,physical,feature):city.coastalPlanRepairedAt=state.time
  if Perimeter.reroute(plan,physical,passable,height,crosses):city.perimeterRoutedAt=state.time
  city.perimeterIntegrity=Perimeter.status(plan,physical,feature)
  var fitted:=false
  if int(city.perimeterIntegrity.geometry_gaps)>0 and int(city.perimeterIntegrity.missing)>0:
   fitted=Perimeter.fit_gate_flanks(plan,physical,passable,height,wall_site)
  if fitted or Perimeter.adopt_road_gates(plan,physical,city.perimeterIntegrity):
   city.perimeterIntegrity=Perimeter.status(plan,physical,feature)
 if priority and (resumed or survey_due or not city.get("bronzeStoneCurtain",false)):
  var finished:=0
  for b:Dictionary in physical:
   if not b.get("outerRingV184",false) and b.type in ["stonewall","gatehouse"] and b.get("ready",false) and b.get("hp",0)>0:finished+=1
  var progressed:=finished>int(city.get("bronzeMasonryBest",0))
  if progressed:
   city.bronzeMasonryBest=finished
   city.bronzeMasonryProgressAt=state.time
  if resumed or survey_due or progressed or not city.has("bronzeStoneCurtain"):
   var terrain_kind:=func(x,z):return global_terrain.call(city,x,z).kind
   city.bronzeStoneCurtain=stone_curtain_ready(city,physical,terrain_kind if global_terrain.is_valid() else Callable())
 var missing: Array=[]
 var towers: Array=[]
 for slot:Dictionary in plan.slots:
  if Perimeter.covered(slot,physical):continue
  if slot.type in Perimeter.Profile.TOWERS:towers.append(slot)
  else:missing.append(slot)
 var budgets:Dictionary={}
 var wait_reason:=""
 for old in (towers if missing.is_empty() else missing):
  var point:=Vector2(old.x,old.z)
  var alternatives:Array=[old.type]
  if old.type in Perimeter.Profile.WALLS:
   if old.type=="reinforced_wall":alternatives=["reinforced_wall","stonewall","palisade"]
   elif old.type=="stonewall":alternatives=["stonewall","palisade"]
   else:alternatives=["palisade","stonewall"]
  elif old.type=="gatehouse":alternatives=["gatehouse","woodgate"]
  elif old.type=="woodgate":alternatives=["woodgate","gatehouse"]
  if priority and team<state.get("research",[]).size() and "stone_fortifications" in state.research[team].known:
   if old.type=="palisade":alternatives=["stonewall","palisade"]
   elif old.type=="woodgate":alternatives=["gatehouse","woodgate"]
   elif old.type=="watchtower":alternatives=["stonetower","watchtower"]
  var dc:=floori((point.x+112.5)/225.0);var dr:=floori((point.y+97.5)/195.0)
  var ctx:Variant=context_for.call(city,Vector2i(int(city.c)+dc,int(city.r)+dr))
  if not ctx is Dictionary:continue
  var nav:LocalNavigation=runtime_for.call(ctx).nav
  var wall_needs_access:=false
  for type in alternatives:
   if not budgets.has(type):budgets[type]=budget_error(state,city,Econ.DATA.data.buildings[type].cost,true)
   if not str(budgets[type]).is_empty():
    wait_reason=budgets[type];continue
   if not str(rule.call(ctx,type)).is_empty():continue
   var slot:Dictionary=old.duplicate(true);slot.type=type;slot.x=point.x-dc*225.0;slot.z=point.y-dr*195.0;slot.plannedDefense=true;slot.oldPerimeterRepairV215=true
   if type in ["palisade","stonewall","reinforced_wall"] and ctx.economy.buildings.any(func(b):return WallDraw.crosses_gate(slot,b)):continue
   if type in Perimeter.Profile.TOWERS:WallDraw.align_planned_structure(slot,District.physical_buildings(city,ctx))
   if repair_blocked(slot,ctx,nav,city,global_terrain):continue
   if not nav.preserves_access(slot,ctx.economy.buildings,ctx.world.get("workers",{}),ctx.economy.get("cargo",[])):
    if type in ["palisade","stonewall","reinforced_wall"] and not wall_needs_access:
     wall_needs_access=true
     alternatives.append("gatehouse")
     alternatives.append("woodgate")
    continue
   if wall_needs_access and type in ["woodgate","gatehouse"]:
    if ctx.economy.buildings.any(func(b):
     return b.type in ["woodgate","gatehouse"] and float(b.get("hp",0))>0 and Vector2(b.x,b.z).distance_to(Vector2(slot.x,slot.z))<8.
    ):continue
   var economy:=placement_economy(city,ctx,slot)
   var passable=func(x,z,_team):return global_terrain.call(city,x+225.*dc,z+195.*dr).passable if global_terrain.is_valid() else terrain_open(nav,x,z)
   if not survey_delivery(city,ctx,slot,nav,runtime_for):continue
   var result:=Econ.place_building(economy,team,type,Vector2(slot.x,slot.z),passable,Callable(),true)
   if result.has("error"):continue
   var building:Dictionary=result.building
   for key in ["woodFortTierV1757","accessEntry","wallAxis","wallAngleV175","palisadeSpanV167","extendedPalisadeV166","drawnWallV175","cliffEmbedStartV179","cliffEmbedEndV179","from","to","perimeterReroute","coastalShoreRepair"]:
    if slot.has(key):building[key]=slot[key]
   building.fortificationEra=int(state.ages[team]);building.historicPerimeterV139=true;building.oldPerimeterRepairV215=true;building.plannedDefense=true
   if building.type=="watchtower" and building.fortificationEra==0 and not building.has("woodFortTierV1757") and not OS.get_cmdline_user_args().has("--classic-homes"):building.woodFortTierV1757=3
   if building.type in Perimeter.Profile.TOWERS or building.type in Perimeter.Profile.GATES:
    WallDraw.align_planned_structure(building,District.physical_buildings(city,ctx))
   ctx.economy.buildings.append(building);Builder.clear_footprint(ctx.world,building);nav.rebuild(ctx.economy.buildings,ctx.world.resources)
   if wall_needs_access and type in ["woodgate","gatehouse"]:
    old.type=type
    if not plan.has("gates"):plan.gates=[]
    plan.gates.append(old.duplicate(true))
    plan.gateOpenings=plan.gates.size()
   city.aiOldPerimeterV215={"reason":"commissioned","type":type,"x":point.x,"z":point.y,"at":state.time,"gateFallback":type=="stonewall" and old.type=="woodgate"}
   return true
 city.aiOldPerimeterV215={"reason":wait_reason if not wait_reason.is_empty() else "no-safe-gap","at":state.time}
 return false

# Founding reserves a corridor for a pre-industrial town curtain. This is a
# plan only: it creates no wall and spends no material.
static func reserve(state: Dictionary,city: Dictionary,runtime: Dictionary,natural_plan: Callable=Callable(),terrain_passable: Callable=Callable()) -> Variant:
 Aside.breathe()
 if int(state.ages[int(city.team)])>=5:return null
 var hall:Variant=null
 for b in city.economy.buildings:
  if b.type=="hall" and float(b.get("hp",0))>0:hall=b;break
 if hall==null:return null
 var natural:Variant=natural_plan.call() if natural_plan.is_valid() else null
 if natural is Dictionary:natural.reservedV168=true;return natural
 var nav:LocalNavigation=runtime.nav;var best:Variant=null;var best_score:=-INF
 for ex in [14,0,28]:
  for ez in [14,0,28]:
   for dx in [0,-7,7]:
    for dz in [0,-7,7]:
     var candidate:=wall_plan([hall],int(state.seed)+int(city.id)*19,{"extraX":ex,"extraZ":ez,"dx":dx,"dz":dz});var bad:=0
     for slot in candidate.slots:
      var half:float=float(slot.get("palisadeSpanV167",14))/2 if slot.type=="palisade" else 7.0 if slot.type=="woodgate" else 2.0
      var count:=ceili(half/3)
      for k in range(-count,count+1):
       var step:=float(k)*half/count;var x:float=float(slot.x)+(0 if slot.wallAxis else step);var z:float=float(slot.z)+(step if slot.wallAxis else 0)
       if not (terrain_passable.call(x,z) if terrain_passable.is_valid() else nav.is_open(x,z)):bad+=1;break
     var score:float= -bad*25-absf(float(candidate.rx)-56)*0.2-absf(float(candidate.rz)-56)*0.2-(absi(dx)+absi(dz))*0.06
     if score>best_score:best_score=score;candidate.reservedV168=true;candidate.terrainBlockedAtFounding=bad;best=candidate
 return best
