class_name BridgeRules
extends RefCounted
const Econ=preload("res://scripts/economy_rules.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Builders=preload("res://scripts/district_builders.gd")
const District=preload("res://scripts/district_context.gd")
const Research=preload("res://scripts/research_rules.gd")
const Limits=preload("res://data/build_rules.json")

static func preview(city: Dictionary,cell: Dictionary,angle: Variant=null) -> Dictionary:
 if not cell.get("river",false):return {"error":"A bridge can only be built on a river tile."}
 if cell.get("bridge",false):return {"error":"There is already a bridge on this tile."}
 if angle!=null:
  var a:=fposmod(float(angle),PI)
  if minf(a,PI-a)>PI/12:return {"error":"The bridge must reach both river banks."}
 var pending:=0
 for b in city.economy.buildings:
  if float(b.get("hp",0))<=0:continue
  if b.get("type","")=="bridge":
   return {"error":"There is already a bridge on this tile." if b.get("ready",false) else "This tile's bridge is already in the build queue."}
  if not b.get("ready",false):pending+=1
 if pending>=12:return {"error":"The town's shared build queue already holds 12 buildings."}
 if not Econ.can_afford(city.economy.realms[city.team].resources,Econ.DATA.data.buildings.bridge.cost):return {"error":"There are not enough materials for the bridge."}
 return {"point":Vector2.ZERO}

static func place(city: Dictionary,cell: Dictionary,angle: Variant=null) -> Dictionary:
 var check:=preview(city,cell,angle)
 if check.has("error"):return check
 var cost:Dictionary=Econ.DATA.data.buildings.bridge.cost
 Econ.spend_resources(city.economy.realms[city.team].resources,cost)
 var total:=0.
 for material in cost:
  if material!="gold":total+=float(cost[material])
 var building={"type":"bridge","x":0.0,"z":0.0,"team":city.team,"hp":350,"progress":0.0,"ready":false,
  "materialsRemaining":total,"materialsTotal":total,"constructionReservation":cost.duplicate()}
 if angle!=null:building.buildingRotationV228=float(angle);building.freeRotationV243=true
 city.economy.buildings.append(building)
 return {"building":building}

static func restore(cells: Array,cities: Array) -> int:
 var count:=0
 for city in cities:
  var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
  for context in contexts:
   var c:=int(context.c);var r:=int(context.r)
   if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:continue
   var cell: Dictionary=cells[r*Grid.COLS+c]
   for building in context.get("economy",{}).get("buildings",[]):
    if building.get("type","")=="bridge" and building.get("ready",false) and float(building.get("hp",0))>0 and not cell.get("bridge",false):cell.bridge=true;count+=1;break
 return count

# Public works compete with homes for labour and stock. Keep supplies for
# essential buildings and for any technology already being saved for.
static func material_target(parent:Dictionary,key:String,cost:float)->float:
 var reserve:=float(parent.get("transitionReserve",{}).get(key,0.))
 return cost+maxf(reserve,float({"wood":25.,"stone":15.}.get(key,0.)))

static func can_invest(state:Dictionary,parent:Dictionary,kind:String)->bool:
 var team:=int(parent.team)
 if int(state.ages[team])<int(Limits.data.age[kind]):return false
 var tech:String=Research.DATA.data.build_tech.get(kind,"")
 if not tech.is_empty() and not tech in state.research[team].known:return false
 var realm:Dictionary=parent.economy.realms[team]
 var stock:Dictionary=realm.resources
 var cost:Dictionary=Econ.DATA.data.buildings[kind].cost
 if not Econ.can_afford(stock,cost):return false
 if Econ.Needs.food_total(stock)-float(cost.get("bread",0))<float(realm.pop)*Econ.MEAL*4.:return false
 for key:String in cost:
  if key!="bread" and float(stock.get(key,0))<material_target(parent,key,cost[key]):return false
 return true

# Survey owned open fords on actual routes within the county. New detail
# worlds are generated only for a shortlisted crossing, never for the scan.
static func ford_sites(host,parent:Dictionary)->Array:
 var sites:=[]
 var territory:Dictionary=host.territory_allocation.get("territory",{})
 var centre:=Vector2i(parent.c,parent.r)
 for y in range(maxi(0,centre.y-3),mini(Grid.ROWS,centre.y+4)):
  for x in range(maxi(0,centre.x-3),mini(Grid.COLS,centre.x+4)):
   var at:=Vector2i(x,y)
   var cell:Dictionary=host.grid[y*Grid.COLS+x]
   if not cell.get("ford",false) or not cell.get("river",false) or cell.get("bridge",false) or cell.get("floodedFord",false):continue
   if not cell.get("land",false) or cell.get("mountain",false):continue
   if territory.get(District.key(at),{}).get("id")!=parent.id:continue
   var point:={"c":x,"r":y}
   var traffic:=Roads.traffic(host.game,point,float(host.game.time))
   if traffic.use<12. or (traffic.links<2 and traffic.freight==0):continue
   var score:float=traffic.use+80.*traffic.freight+20.*traffic.links-centre.distance_squared_to(at)
   sites.append({"at":at,"cell":cell,"point":point,"score":score})
 sites.sort_custom(func(a,b):return a.score>b.score)
 return sites

static func queue_crossing(host,parent:Dictionary,site:Dictionary)->bool:
 if host.district_land_path(parent,site.point,int(parent.team),parent)==null:return false
 var ctx:Variant=host.district_context_at(parent,site.at,true)
 if ctx==null or not host.city_build_error(ctx,"bridge").is_empty() or preview(ctx,site.cell).has("error"):return false
 var nav:LocalNavigation=host.ensure_city_runtime(ctx).nav
 # Survey both banks. A route on the atlas alone does not ensure a cart
 # can cross the detail-tile borders or reach the end of the bridge.
 for side:float in [3.65,-3.65]:
  var entry:Variant=nav.nearest({"x":0.,"z":side},12)
  if entry==null:continue
  if not Builders.can_supply_site(parent,ctx,nav,entry,host.ensure_city_runtime,host.district_land_path.bind(parent),func(tile):return host.district_context_at(parent,tile,true)):continue
  var order:=place(ctx,site.cell)
  if order.has("error"):return false
  order.building.accessEntry=entry
  return true
 return false

# Prefer inns and trading posts where caravans actually pass through
# populated districts. A road depot also serves military and builder routes.
static func plan_infrastructure(host,parent:Dictionary)->bool:
 var team:=int(parent.team)
 if team<=0 or parent.get("besieged",false) or int(host.game.ages[team])<1:return false
 var now:=float(host.game.time)
 if now<float(parent.get("roadSurveyAt",0)):return false
 parent.roadSurveyAt=now+120.
 parent.erase("bridgeSupply")
 var realm:Dictionary=parent.economy.realms[team]
 if float(realm.pop)<12. or realm.get("foodShortage",false) or realm.get("waterShortage",false) or realm.get("needsShortage",false):return false
 if host.game.get("worldRoads",{}).is_empty():return false
 if can_invest(host.game,parent,"bridge"):
  for site:Dictionary in ford_sites(host,parent).slice(0,2):
   if queue_crossing(host,parent,site):return true
 elif int(host.game.ages[team])>=int(Limits.data.age.bridge) and Research.DATA.data.build_tech.bridge in host.game.research[team].known:
  # Ask the normal paid markets for one crossing, only until the next survey.
  # Pending work, foreign territory and disconnected banks create no demand.
  for site:Dictionary in ford_sites(host,parent).slice(0,2):
   var district:Variant=District.existing(parent,site.at)
   if district!=null and district.economy.buildings.any(func(b):return b.type=="bridge" and float(b.hp)>0.):continue
   if host.district_land_path(parent,site.point,team,parent)==null:continue
   var target:={}
   for key:String in Econ.DATA.data.buildings.bridge.cost:
    var amount:=material_target(parent,key,Econ.DATA.data.buildings.bridge.cost[key])
    if float(realm.resources.get(key,0))<amount:target[key]=amount
   if not target.is_empty():
    parent.bridgeSupply=target
    parent.bridgeSupplyUntil=parent.roadSurveyAt
   break
 var options:=[]
 for ctx:Dictionary in parent.get("districts",{}).values():
  var key:=District.key(Vector2i(ctx.c,ctx.r))
  if host.territory_allocation.territory.get(key,{}).get("id")!=parent.id:continue
  var traffic:=Roads.traffic(host.game,ctx,now)
  if traffic.use<25.:continue
  var present:={}
  for b:Dictionary in ctx.economy.buildings:
   if not b.get("virtual",false) and float(b.get("hp",0))>0:present[b.type]=true
  if not present.has("house"):continue
  if traffic.freight>0 and not present.has("hotel") and not present.has("inn"):
   if present.has("trading_post") or present.has("market"):
    if int(host.game.ages[team])>=3:
     options.append({"ctx":ctx,"kind":"inn","score":traffic.use+200.})
    elif int(host.game.ages[team])==2 and not present.has("taberna"):
     options.append({"ctx":ctx,"kind":"taberna","score":traffic.use+200.})
   else:
    options.append({"ctx":ctx,"kind":"trading_post","score":traffic.use+100.})
  if not present.has("road_depot") and traffic.links>=2:
   options.append({"ctx":ctx,"kind":"road_depot","score":traffic.use})
 options.sort_custom(func(a,b):return a.score>b.score)
 for option:Dictionary in options:
  var ctx:Dictionary=option.ctx
  if not can_invest(host.game,parent,option.kind) or not host.city_build_error(ctx,option.kind).is_empty():continue
  if host.district_land_path(parent,ctx,team,parent)==null:continue
  return host.place_ai_building(ctx,host.ensure_city_runtime(ctx),option.kind,parent,false,16)
 return false
