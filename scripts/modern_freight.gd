class_name ModernFreight
extends RefCounted
const Econ=preload("res://scripts/economy_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Movement=preload("res://scripts/world_movement.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const RAIL_SPAN:=45
const Motion=preload("res://scripts/freight_motion.gd")
const CLOCK_EPSILON:=.0000001

# The construction planner and the dispatch graph must agree on what
# constitutes a usable endpoint. A shuttered site does not hide a second
# working or already-ordered terminal elsewhere in the same county.
static func terminal_status(city:Dictionary,type:String)->String:
 if city.get("besieged",false) or city.get("tradeDisabled",false) or not city.get("economy",{}).has("buildings"):return "closed"
 var status:=""
 for b:Dictionary in Merchants.buildings(city):
  if b.get("type","")!=type or b.get("virtual",false) or float(b.get("hp",0))<=0.:continue
  if int(b.get("team",city.team))!=int(city.team) or b.get("disabled",false) or b.get("shopClosed",false):
   if status.is_empty():status="closed"
   continue
  if b.get("ready",false):return "ready"
  status="ordered"
 return status

static func ready(city: Dictionary,type: String) -> bool:
 return terminal_status(city,type)=="ready"

static func link_key(a: Dictionary,b: Dictionary) -> String:
 return str(mini(int(a.id),int(b.id)))+":"+str(maxi(int(a.id),int(b.id)))

# Quote construction before spending anything. The AI passes true only for
# terminals that have not yet been ordered. An existing order is already paid.
static func track_cost(length:int)->Dictionary:
 return {"steel":maxi(5,ceili(length*.85)),"machines":maxi(2,ceili(length/8.))}

static func rail_shares(a:Dictionary,b:Dictionary,length:int,order_a:=false,order_b:=false)->Array:
 if length<=0 or length>RAIL_SPAN or a.id==b.id or int(a.team)!=int(b.team):return []
 var cost:=track_cost(length)
 var free:=[{},{}]
 var station:Dictionary=Econ.DATA.data.buildings.railstation.cost
 for i in 2:
  var town:Dictionary=a if i==0 else b
  var stock:Dictionary=town.economy.realms[int(town.team)].resources
  var order:bool=order_a if i==0 else order_b
  if order:
   # The other town can cover track, but cannot commission this terminal.
   for item:String in station:
    var reserved:=maxf(0.,float(town.get("transitionReserve",{}).get(item,0.)))
    if float(stock.get(item,0.))<reserved+float(station[item]):return []
  for key:String in cost:
   var held:=maxf(0.,float(town.get("transitionReserve",{}).get(key,0.)))
   if order:held+=float(station.get(key,0.))
   free[i][key]=maxi(0,floori(float(stock.get(key,0.))-held))
 # Preserve a solvent original payer. A solvent partner can stand in for
 # it. When neither can fund the whole line, split each material by stock.
 var first:={}
 var second:={}
 var sole:=-1
 for i in 2:
  if free[i].steel>=cost.steel and free[i].machines>=cost.machines:
   sole=i
   break
 for key:String in cost:
  var need:=int(cost[key])
  if int(free[0][key])+int(free[1][key])<need:return []
  var left:=need if sole==0 else 0
  if sole<0:left=clampi(ceili(float(need)*.5),maxi(0,need-int(free[1][key])),mini(need,int(free[0][key])))
  first[key]=left
  second[key]=need-left
 return [first,second]

static func rail_point(point:Variant)->bool:
 if not point is Dictionary:return false
 if typeof(point.get("c")) not in [TYPE_INT,TYPE_FLOAT] or typeof(point.get("r")) not in [TYPE_INT,TYPE_FLOAT]:return false
 return point.c>=0 and point.c<Grid.COLS and point.r>=0 and point.r<Grid.ROWS and int(point.c)==point.c and int(point.r)==point.r

# Validate the actual stored alignment, including both terminals. A bridge
# loss or a flooded ford need only close the links passing through that tile.
static func usable_track(a:Dictionary,b:Dictionary,tiles:Variant,can_traverse:Callable=Callable())->bool:
 if not tiles is Array or tiles.size()<2 or tiles.size()>RAIL_SPAN+1:return false
 if not rail_point(a) or not rail_point(b):return false
 var dx:=0
 var dy:=0
 for i in tiles.size():
  var p:Variant=tiles[i]
  if not rail_point(p):return false
  if i==0:
   if p.c!=a.c or p.r!=a.r:return false
  elif absi(int(p.c)-dx)+absi(int(p.r)-dy)!=1:return false
  if can_traverse.is_valid() and not can_traverse.call(int(a.team),p):return false
  dx=int(p.c)
  dy=int(p.r)
 return dx==int(b.c) and dy==int(b.r)

static func build_rails(state: Dictionary,find_path: Callable) -> int:
 if not state.has("railLinks"):state.railLinks={}
 if not state.has("railEdges"):state.railEdges={}
 var cities: Array=[];var built:=0
 for city in state.cities:
  if ready(city,"railstation"):cities.append(city)
 for i in cities.size():
  for j in range(i+1,cities.size()):
   var a: Dictionary=cities[i];var b: Dictionary=cities[j];var key:=link_key(a,b);var team:=int(a.team)
   if team!=int(b.team) or state.railLinks.has(key) or "railways" not in state.research[team].known:continue
   var path:Variant=find_path.call(a,b,team)
   if not path is Array or path.is_empty() or path.size()>RAIL_SPAN:continue
   var tiles: Array=[{"c":a.c,"r":a.r}]
   var valid:=true
   for p in path:
    if not rail_point(p):
     valid=false
     break
    tiles.append({"c":p.c,"r":p.r})
   if not valid or not usable_track(a,b,tiles):continue
   var shares:=rail_shares(a,b,path.size())
   if shares.is_empty():continue
   for index in 2:
    var payer:Dictionary=a if index==0 else b
    var stock:Dictionary=payer.economy.realms[team].resources
    for resource:String in shares[index]:
     if shares[index][resource]>0:stock[resource]-=shares[index][resource]
   state.railLinks[key]={"from":a.id,"to":b.id,"team":team,"tiles":tiles}
   for n in range(1,tiles.size()):state.railEdges[Roads.road_key(tiles[n-1],tiles[n])]=team
   state.railRevision=int(state.get("railRevision",0))+1;built+=1
 return built

# Build from operational stations and stored links. railEdges is for drawing
# and cannot express either a transfer or ownership of overlapping alignments.
static func rail_network(state:Dictionary,team:int,can_traverse:Callable)->Dictionary:
 var graph:={}
 var links:Variant=state.get("railLinks",{})
 if not can_traverse.is_valid() or not links is Dictionary or links.is_empty():return graph
 var stations:={}
 for city:Dictionary in state.get("cities",[]):
  if int(city.get("team",-1))!=team or typeof(city.get("id")) not in [TYPE_INT,TYPE_FLOAT]:continue
  var id:=int(city.id)
  if city.id!=id or not rail_point(city) or not ready(city,"railstation"):continue
  stations[id]=city
  graph[id]=[]
 for key in links:
  if typeof(key)!=TYPE_STRING:continue
  var link:Variant=links[key]
  if not link is Dictionary or link.get("team")!=team:continue
  if typeof(link.get("from")) not in [TYPE_FLOAT,TYPE_INT] or typeof(link.get("to")) not in [TYPE_FLOAT,TYPE_INT]:continue
  var start:=int(link.from)
  var end:=int(link.to)
  if link.from!=start or link.to!=end or start==end or not stations.has(start) or not stations.has(end):continue
  var a:Dictionary=stations[start]
  var b:Dictionary=stations[end]
  if key!=link_key(a,b) or not usable_track(a,b,link.get("tiles"),can_traverse):continue
  graph[start].append({"from":start,"to":end,"tiles":link.tiles,"backward":false})
  graph[end].append({"from":end,"to":start,"tiles":link.tiles,"backward":true})
 return graph

# Travel takes one second per tile. Minimize total tiles, including transfers.
# Keep references only for this dispatch pass, never in the save.
static func rail_tree(graph:Dictionary,start:int)->Dictionary:
 var previous:={}
 if not graph.has(start):return previous
 var costs:={}
 var pending:={}
 pending[start]=true
 costs[start]=0
 while not pending.is_empty():
  var current:int=pending.keys()[0]
  for id:int in pending:
   if costs[id]<costs[current] or (costs[id]==costs[current] and id<current):current=id
  pending.erase(current)
  for leg:Dictionary in graph[current]:
   var dest:=int(leg.to)
   var total:int=int(costs[current])+leg.tiles.size()-1
   if costs.has(dest) and int(costs[dest])<=total:continue
   costs[dest]=total
   previous[dest]=leg
   pending[dest]=true
 return previous

static func rail_itinerary(previous:Dictionary,start:int,dest:int,stops:Array=[])->Variant:
 if start==dest or not previous.has(dest):return null
 var legs:=[]
 while dest!=start:
  var leg:Dictionary=previous[dest]
  legs.push_front(leg)
  dest=int(leg.from)
 var path:=[]
 for leg:Dictionary in legs:
  var tiles:Array=leg.tiles
  stops.append({"from":int(leg.from),"to":int(leg.to),"left":tiles.size()-1})
  for step in range(1,tiles.size()):
   var point:Dictionary=tiles[tiles.size()-1-step if leg.backward else step]
   path.append({"c":int(point.c),"r":int(point.r)})
 return path

static func rail_route(state: Dictionary,from: Dictionary,to: Dictionary,can_traverse: Callable) -> Variant:
 if not from.has("id") or not to.has("id") or not from.has("team") or not to.has("team"):return null
 if int(from.team)!=int(to.team) or from.id==to.id:return null
 var network:=rail_network(state,int(from.team),can_traverse)
 var tree:=rail_tree(network,int(from.id))
 return rail_itinerary(tree,int(from.id),int(to.id))
static func air_cost(a: Dictionary,b: Dictionary) -> int:
 return 6+ceili((absf(float(a.c)-float(b.c))+absf(float(a.r)-float(b.r)))/8.0)
static func duration(a: Dictionary,b: Dictionary) -> float:
 return 7.0+Vector2(float(a.c)-float(b.c),float(a.r)-float(b.r)).length()*0.32
static func air_available(state: Dictionary,a: Dictionary,b: Dictionary) -> bool:
 if int(a.team)!=int(b.team) or not ready(a,"airfield") or not ready(b,"airfield"):return false
 var team:=int(a.team)
 if int(state.ages[team])<6 or "aviation" not in state.research[team].known:return false
 var reserve:=maxf(6.,float(a.get("transitionReserve",{}).get("fuel",0.)))
 return float(Merchants.city_stock(a).get("fuel",0))>=air_cost(a,b)+reserve

# Ask for transport before a cart takes the source's dispatch slot. The
# public market makes a single load, including its orders and famine relief.
# Only this 15-second planning pass retains references to the graph.
static func router(state:Dictionary,can_traverse:Callable)->Callable:
 if not state.get("ages",[]).any(func(age):return int(age)>=5):return Callable()
 return quote.bind(state,can_traverse,{},{})

static func quote(from:Dictionary,to:Dictionary,state:Dictionary,can_traverse:Callable,networks:Dictionary,trees:Dictionary)->Dictionary:
 var team:=int(from.team)
 if team!=int(to.team) or int(state.ages[team])<5:return {}
 if not state.get("railLinks",{}).is_empty() and "railways" in state.research[team].known:
  if not networks.has(team):networks[team]=rail_network(state,team,can_traverse)
  var graph:Dictionary=networks[team]
  var source:=int(from.id)
  var token:=Vector2i(team,source)
  if graph.has(source) and graph.has(int(to.id)):
   if not trees.has(token):trees[token]=rail_tree(graph,source)
   var stops:=[]
   var path:Variant=rail_itinerary(trees[token],source,int(to.id),stops)
   if path!=null:
    return {"mode":"rail","path":path,"railStops":stops,"travelDuration":1.,"travelClock":0.}
 if air_available(state,from,to):
  var flight:={"mode":"air","path":[],"flightFuel":air_cost(from,to)}
  start_flight(flight,from,to)
  return flight
 return {}

# Isolated logistics simulations with no ordinary road or maritime service
# use the same market planner, reserve ledger and dispatch procedure.
static func plan(state:Dictionary,can_traverse:Callable)->int:
 var no_road:=func(_from,_to,_team):return null
 return Merchants.plan(state,no_road,[],PackedInt32Array(),router(state,can_traverse))

static func city_by_id(state: Dictionary,id: int) -> Dictionary:
 for city in state.cities:
  if int(city.id)==id:return city
 return {}
static func same_tile(a:Dictionary,b:Dictionary)->bool:
 return a.c==b.c and a.r==b.r

static func domestic(city:Dictionary,team:int)->bool:
 return not city.is_empty() and int(city.team)==team and not city.get("besieged",false) and not city.get("tradeDisabled",false)

static func start_flight(cargo:Dictionary,origin:Dictionary,target:Dictionary)->void:
 var from:=Motion.climb(cargo)
 var rotor:=Motion.rotor(cargo)
 cargo.flightClimbStart=from
 cargo.flightRotorStart=rotor
 cargo.flightOrigin={"c":origin.c,"r":origin.r}
 cargo.flightTarget={"c":target.c,"r":target.r}
 cargo.flightPosition=cargo.flightOrigin.duplicate()
 cargo.flightHeading=atan2(float(target.c)-float(origin.c),float(target.r)-float(origin.r))
 cargo.flightDuration=duration(origin,target)
 cargo.flightLeft=cargo.flightDuration
 cargo.blocked=false

# A train follows the recorded links, including after loading an old direct
# shipment. Detect a closed interchange before departing for it or entering it.
static func valid_rail_step(state:Dictionary,cargo:Dictionary,next:Dictionary)->bool:
 if absi(int(cargo.c)-int(next.c))+absi(int(cargo.r)-int(next.r))!=1:return false
 if not cargo.has("railStops"):
  cargo.railStops=[{"from":cargo.from,"to":cargo.to,"left":cargo.path.size()}]
 if cargo.railStops.is_empty():return false
 var leg:Dictionary=cargo.railStops[0]
 var start:=int(leg.from)
 var end:=int(leg.to)
 var key:="%d:%d"%[mini(start,end),maxi(start,end)]
 var link:Variant=state.get("railLinks",{}).get(key)
 if not link is Dictionary or link.get("team")!=cargo.team or not link.get("tiles") is Array:return false
 var path:Array=link.tiles
 var left:=int(leg.left)
 if left<=0 or path.size()<=left:return false
 var forward:bool=link.get("from")==start and link.get("to")==end
 if not forward and (link.get("from")!=end or link.get("to")!=start):return false
 var index:int=path.size()-1-left if forward else left
 var step:=index+1 if forward else index-1
 if not rail_point(path[index]) or not rail_point(path[step]) or not same_tile(path[index],cargo) or not same_tile(path[step],next):return false
 if left==path.size()-1:
  var departure:=city_by_id(state,start)
  if not domestic(departure,int(cargo.team)) or not same_tile(departure,cargo) or not ready(departure,"railstation"):return false
 if left==path.size()-1 or left==1:
  var arrival:=city_by_id(state,end)
  if not domestic(arrival,int(cargo.team)) or not ready(arrival,"railstation"):return false
  if left==1 and not same_tile(arrival,next):return false
 return true

static func record_train(cargo:Dictionary,previous:Dictionary)->void:
 if not cargo.has("railTrail"):cargo.railTrail=[]
 cargo.railTrail.append(previous)
 if cargo.railTrail.size()>3:cargo.railTrail.pop_front()
 cargo.railHeading=atan2(float(cargo.c-previous.c),float(cargo.r-previous.r))
 cargo.railSteps=int(cargo.get("railSteps",0))+1
 cargo.railMetres=float(cargo.get("railMetres",0.))+(Movement.DETAIL_TILE_X if previous.c!=cargo.c else Movement.DETAIL_TILE_Z)
 cargo.railStops[0].left-=1
 if cargo.railStops[0].left<=0:cargo.railStops.pop_front()

static func advance(state: Dictionary,cargo: Dictionary,dt: float,can_traverse: Callable) -> void:
 if cargo.mode=="air":
  if cargo.get("blocked",false):return
  cargo.flightLeft=maxf(0,float(cargo.get("flightLeft",cargo.get("flightDuration",0)))-dt)
  if cargo.flightLeft<CLOCK_EPSILON or float(cargo.get("flightDuration",0.))<=0.:cargo.flightLeft=0.
  if not cargo.has("flightOrigin"):
   var source:=city_by_id(state,int(cargo.from))
   if source.is_empty():source=cargo
   cargo.flightOrigin={"c":source.c,"r":source.r}
  if not cargo.has("flightTarget"):
   var end:=city_by_id(state,int(cargo.to))
   if end.is_empty():cargo.blocked=true;return
   cargo.flightTarget={"c":end.c,"r":end.r}
  var a:Dictionary=cargo.flightOrigin
  var b:Dictionary=cargo.flightTarget
  var t:=Motion.progress(cargo)
  var c:=lerpf(float(a.c),float(b.c),t);var r:=lerpf(float(a.r),float(b.r),t)
  cargo.flightPosition={"c":c,"r":r};cargo.flightHeading=atan2(float(b.c)-float(a.c),float(b.r)-float(a.r));cargo.c=roundi(c);cargo.r=roundi(r)
  return
 if cargo.get("blocked",false) or cargo.path.is_empty():return
 var first: Dictionary=cargo.path[0]
 var first_duration:=1.0 if cargo.mode=="rail" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(first.c),int(first.r)),3.0,Roads.freight_boost(state,cargo,first,float(state.time),int(cargo.team)))
 Movement.rescale_travel(cargo,first_duration)
 cargo.travelClock=float(cargo.get("travelClock",0))+dt
 # A train spends exactly one second per tile. Catch up across terminals
 # even on long simulation steps and validate every intervening edge.
 var steps:=mini(cargo.path.size(),1+floori(float(cargo.travelClock))) if cargo.mode=="rail" else 6
 for guard in steps:
  if cargo.path.is_empty():break
  var next: Dictionary=cargo.path[0]
  var step_duration:=1.0 if cargo.mode=="rail" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(next.c),int(next.r)),3.0,Roads.freight_boost(state,cargo,next,float(state.time),int(cargo.team)))
  cargo.travelDuration=step_duration
  if float(cargo.travelClock)+CLOCK_EPSILON<step_duration:break
  if not can_traverse.call(int(cargo.team),next) or (cargo.mode=="rail" and not valid_rail_step(state,cargo,next)):
   cargo.path=[];cargo.travelClock=0.;cargo.blocked=true
   break
  cargo.travelClock=maxf(0.,float(cargo.travelClock)-step_duration)
  var previous={"c":cargo.c,"r":cargo.r};cargo.c=next.c;cargo.r=next.r;cargo.path.pop_front()
  if cargo.mode=="road":Roads.record_step(state,previous,cargo,"caravan",float(state.time))
  else:record_train(cargo,previous)
 if cargo.path.is_empty():cargo.travelClock=0;cargo.travelDuration=0

# A closed line may have a second connection at the current station. Once
# between stations unload to road transport at the last reachable tile.
static func change_route(state:Dictionary,cargo:Dictionary,dest:Dictionary,find_path:Callable,can_traverse:Callable)->bool:
 var team:=int(cargo.team)
 var path:Variant=null
 var stops:=[]
 if cargo.mode=="rail" and ready(dest,"railstation"):
  for city:Dictionary in state.cities:
   if not same_tile(city,cargo) or not domestic(city,team) or not ready(city,"railstation"):continue
   path=rail_itinerary(rail_tree(rail_network(state,team,can_traverse),int(city.id)),int(city.id),int(dest.id),stops)
   break
 if path==null:
  path=[] if same_tile(cargo,dest) else find_path.call(cargo,dest,team)
  if path==null or (path.is_empty() and not same_tile(cargo,dest)):return false
  cargo.mode="road"
  cargo.erase("railTrail")
  cargo.erase("railStops")
  cargo.erase("railHeading")
 else:cargo.railStops=stops
 cargo.to=dest.id
 cargo.path=path
 cargo.travelClock=0.
 cargo.travelDuration=1. if cargo.mode=="rail" else 0.
 cargo.blocked=false
 cargo.status="Found a new route"
 return true

# Cargo belongs to its sender until delivery. Losing a town must neither
# destroy the shipment nor transfer it silently into the conqueror's stock.
static func divert(state:Dictionary,cargo:Dictionary,find_path:Callable,can_traverse:Callable)->void:
 var team:=int(cargo.team)
 var home:=city_by_id(state,int(cargo.from))
 var alternatives:=[]
 for city:Dictionary in state.cities:
  if not domestic(city,team):continue
  if cargo.mode=="air" and not ready(city,"airfield"):continue
  var distance:=absf(float(city.c-cargo.c))+absf(float(city.r-cargo.r))
  alternatives.append({"city":city,"priority":-1. if city.id==cargo.from else distance})
 alternatives.sort_custom(func(a,b):return a.priority<b.priority)
 for candidate:Dictionary in alternatives:
  var city:Dictionary=candidate.city
  if cargo.mode=="air":
   var here:Dictionary=cargo.get("flightPosition",cargo)
   if not same_tile(here,city):
    # A captured origin can no longer provision a diversion. A friendly
    # alternate may fund its own rescue without spending transition stock.
    var payer:Dictionary=home if domestic(home,team) else city
    var reserve:Dictionary=Merchants.city_stock(payer)
    var held:=maxf(0.,float(payer.get("transitionReserve",{}).get("fuel",0.)))
    var fuel:=air_cost(here,city)
    if float(reserve.get("fuel",0.))<fuel+held:continue
    reserve.fuel-=fuel
    start_flight(cargo,here,city)
   else:cargo.flightLeft=0.;cargo.blocked=false
   cargo.to=city.id
  elif not change_route(state,cargo,city,find_path,can_traverse):continue
  cargo.status="Diverted to a friendly town"
  return
 cargo.blocked=true
 cargo.status="Waiting for a safe route"

static func receive(state: Dictionary,cargo: Dictionary,find_path: Callable,can_traverse: Callable) -> void:
 var city:=city_by_id(state,int(cargo.to))
 if not domestic(city,int(cargo.team)) or (cargo.mode=="air" and not ready(city,"airfield")):
  divert(state,cargo,find_path,can_traverse)
  return
 if cargo.mode=="air":
  if float(cargo.get("flightLeft",0))>0:
   cargo.blocked=false
   return
 elif cargo.get("blocked",false) or (not cargo.path.is_empty() and not can_traverse.call(int(cargo.team),cargo.path[0])):
  if not change_route(state,cargo,city,find_path,can_traverse):
   cargo.blocked=true
   cargo.status="Waiting for a safe route"
   return
 if not cargo.path.is_empty():return
 if not same_tile(cargo,city):
  cargo.blocked=true
  return
 var stock:=Merchants.city_stock(city)
 for key in cargo.goods.keys():
  var free:=maxf(0,Econ.storage_limit(Merchants.buildings(city),key)-Merchants.storage_used(stock,key));var taken:=minf(float(cargo.goods[key]),free)
  stock[key]=float(stock.get(key,0))+taken;cargo.goods[key]=float(cargo.goods[key])-taken
  Merchants.Taxes.record(state,city,int(cargo.from),key,taken,true,cargo)
  if float(cargo.goods[key])<=0.00001:cargo.goods.erase(key)
 if cargo.goods.is_empty():state.shipments.erase(cargo)
 else:cargo.status="Waiting for free storage"
static func tick_rail(state: Dictionary,dt: float,find_path: Callable) -> void:
 state.railClock=float(state.get("railClock",0))+dt
 if float(state.railClock)>=25.0:state.railClock=fmod(float(state.railClock),25.0);build_rails(state,find_path)

static func advance_shipments(state: Dictionary,dt: float,can_traverse: Callable) -> void:
 for cargo in state.shipments:
  if not cargo.get("merchantV87",false):advance(state,cargo,dt,can_traverse)
