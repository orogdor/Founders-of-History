class_name ModernFreight
extends RefCounted
const Econ=preload("res://scripts/economy_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Movement=preload("res://scripts/world_movement.gd")
const KEYS=["bread","water","wood","stone","plank","grain","flour","ore","coal","iron","weapons","paper","saltpeter","gunpowder","steel","machines","oil","fuel","vehicles","clay","pottery","cutstone","copper","tin","bronze","carts"]

const Grid=preload("res://scripts/campaign_grid.gd")
const RAIL_SPAN:=45

static func ready(city: Dictionary,type: String) -> bool:
 if city.get("besieged",false) or city.get("tradeDisabled",false) or not city.get("economy",{}).has("buildings"):return false
 for b:Dictionary in Merchants.buildings(city):
  if b.get("type","")!=type or int(b.get("team",city.team))!=int(city.team):continue
  if b.get("virtual",false) or b.get("disabled",false) or b.get("shopClosed",false):continue
  if b.get("ready",false) and float(b.get("hp",0))>0:return true
 return false

static func link_key(a: Dictionary,b: Dictionary) -> String:
 return str(mini(int(a.id),int(b.id)))+":"+str(maxi(int(a.id),int(b.id)))

# Quote construction before spending anything. The AI passes true only for
# terminals that have not yet been ordered. An existing order is already paid.
static func rail_shares(a:Dictionary,b:Dictionary,length:int,order_a:=false,order_b:=false)->Array:
 if length<=0 or length>RAIL_SPAN or a.id==b.id or int(a.team)!=int(b.team):return []
 var cost:={"steel":maxi(5,ceili(length*.85)),"machines":maxi(2,ceili(length/8.))}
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

static func rail_itinerary(previous:Dictionary,start:int,dest:int)->Variant:
 if start==dest or not previous.has(dest):return null
 var legs:=[]
 while dest!=start:
  var leg:Dictionary=previous[dest]
  legs.push_front(leg)
  dest=int(leg.from)
 var path:=[]
 for leg:Dictionary in legs:
  var tiles:Array=leg.tiles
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
 return 6+ceili((absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r)))/8.0)
static func duration(a: Dictionary,b: Dictionary) -> float:
 return 7.0+Vector2(float(a.c)-float(b.c),float(a.r)-float(b.r)).length()*0.32
static func air_available(state: Dictionary,a: Dictionary,b: Dictionary) -> bool:
 if int(a.team)!=int(b.team) or not ready(a,"airfield") or not ready(b,"airfield"):return false
 if "aviation" not in state.research[int(a.team)].known:return false
 return float(Merchants.city_stock(a).get("fuel",0))>=air_cost(a,b)+6
static func food(stock: Dictionary) -> float:
 var total:=0.0
 for key in Econ.DATA.data.food_keys:total+=float(stock.get(key,0))
 return total
static func suggest(from: Dictionary,to: Dictionary,inbound: Array,max_load: float) -> Dictionary:
 if int(from.team)!=int(to.team) or from.get("tradeDisabled",false) or to.get("tradeDisabled",false):return {}
 var src:=Merchants.city_stock(from);var dst:=Merchants.city_stock(to);var need:=Merchants.reserves(to);var keep:=Merchants.reserves(from);var incoming: Dictionary={}
 for cargo in inbound:
  if int(cargo.to)!=int(to.id) or int(cargo.team)!=int(to.team):continue
  for key in cargo.goods:incoming[key]=float(incoming.get(key,0))+float(cargo.goods[key])
 var inbound_food:=food(incoming);var food_room:=maxf(0,Econ.storage_limit(Merchants.buildings(to),"bread")-food(dst)-inbound_food)
 var ranked: Array=[]
 for i in KEYS.size():
  var key: String=KEYS[i];var shortage:=float(need[key])-food(dst)-inbound_food if key=="bread" else float(need[key])-float(dst.get(key,0))-float(incoming.get(key,0))
  ranked.append({"key":key,"order":i,"ratio":maxf(0,shortage)/float(need[key])})
 ranked.sort_custom(func(a,b):return int(a.order)<int(b.order) if a.ratio==b.ratio else a.ratio>b.ratio)
 var result: Dictionary={};var room:=max_load
 for entry in ranked:
  if room<=0:break
  var key: String=entry.key
  var requested:=float(need[key])-food(dst)-inbound_food if key=="bread" else float(need[key])-float(dst.get(key,0))-float(incoming.get(key,0))
  if requested<=0:continue
  var minimum:=maxf(float(keep.bread),float(from.economy.realms[from.team].get("pop",3))*2.6) if key=="bread" else float(keep[key])
  var surplus:=float(src.get(key,0))-minimum
  var free:=maxf(0,Econ.storage_limit(Merchants.buildings(to),key)-Merchants.storage_used(dst,key)-float(incoming.get(key,0)))
  if key in Econ.DATA.data.food_keys:free=minf(free,food_room)
  var quantity:=floori(maxf(0,minf(requested,minf(surplus,minf(free,minf(room,26))))))
  if quantity<2:continue
  result[key]=quantity;room-=quantity
  if key in Econ.DATA.data.food_keys:food_room-=quantity
 return result
static func plan(state: Dictionary,can_traverse: Callable) -> int:
 var towns: Array=[];var sent:=0
 var networks:={}
 var trees:={}
 for city in state.cities:
  if not city.get("tradeDisabled",false):towns.append(city)
 towns.sort_custom(func(a,b):return int(a.id)<int(b.id))
 for to in towns:
  var arriving:=0
  for cargo in state.shipments:
   if int(cargo.to)==int(to.id) and int(cargo.team)==int(to.team):arriving+=1
  if arriving>=2:continue
  var options: Array=[]
  for from in towns:
   if int(from.id)==int(to.id) or int(from.team)!=int(to.team):continue
   var busy:=false
   for cargo in state.shipments:
    if int(cargo.from)==int(from.id):busy=true;break
   if busy:continue
   var team:=int(from.team)
   var source:=int(from.id)
   var token:=Vector2i(team,source)
   if not networks.has(team):networks[team]=rail_network(state,team,can_traverse)
   if not trees.has(token):trees[token]=rail_tree(networks[team],source)
   var route:Variant=rail_itinerary(trees[token],source,int(to.id))
   var mode: String="rail" if route!=null else "air" if air_available(state,from,to) else ""
   if mode.is_empty():continue
   var stock:=Merchants.city_stock(from);var fuel:=air_cost(from,to) if mode=="air" else 0
   if mode=="air":stock.fuel=float(stock.fuel)-fuel
   var goods:=suggest(from,to,state.shipments,90.0 if mode=="rail" else 75.0)
   if mode=="air":stock.fuel=float(stock.fuel)+fuel
   if goods.is_empty():continue
   var total:=0.0
   for amount in goods.values():total+=float(amount)
   var divisor:=duration(from,to)/2.0 if mode=="air" else maxf(1.0,route.size()/3.0)
   options.append({"from":from,"goods":goods,"route":route,"mode":mode,"worth":total/sqrt(divisor)})
  options.sort_custom(func(a,b):return a.worth>b.worth)
  if options.is_empty():continue
  var chosen: Dictionary=options[0];var from: Dictionary=chosen.from;var stock:=Merchants.city_stock(from)
  if chosen.mode=="air":
   var fuel:=air_cost(from,to)
   if float(stock.get("fuel",0))<fuel+6:continue
   stock.fuel=float(stock.fuel)-fuel
  for key in chosen.goods:stock[key]=float(stock.get(key,0))-float(chosen.goods[key])
  var flight:=duration(from,to) if chosen.mode=="air" else 0.0
  state.shipments.append({"id":int(state.get("nextShipment",0)),"team":to.team,"from":from.id,"to":to.id,"c":from.c,"r":from.r,"path":chosen.route if chosen.route!=null else [],"mode":chosen.mode,"wagon":false,"roadCrew":false,"flightDuration":flight,"flightLeft":flight,"goods":chosen.goods,"startedAt":state.time})
  state.nextShipment=int(state.get("nextShipment",0))+1;sent+=1
 return sent

static func city_by_id(state: Dictionary,id: int) -> Dictionary:
 for city in state.cities:
  if int(city.id)==id:return city
 return {}
static func advance(state: Dictionary,cargo: Dictionary,dt: float,can_traverse: Callable) -> void:
 if cargo.mode=="air":
  cargo.flightLeft=maxf(0,float(cargo.get("flightLeft",cargo.get("flightDuration",0)))-dt)
  var a:=city_by_id(state,int(cargo.from));var b:=city_by_id(state,int(cargo.to))
  if not a.is_empty() and not b.is_empty():
   var t:=1.0-float(cargo.flightLeft)/maxf(0.01,float(cargo.flightDuration))
   var c:=lerpf(float(a.c),float(b.c),t);var r:=lerpf(float(a.r),float(b.r),t)
   cargo.flightPosition={"c":c,"r":r};cargo.flightHeading=atan2(float(b.c)-float(a.c),float(b.r)-float(a.r));cargo.c=roundi(c);cargo.r=roundi(r)
  return
 if cargo.get("blocked",false) or cargo.path.is_empty():return
 var first: Dictionary=cargo.path[0]
 var first_duration:=1.0 if cargo.mode=="rail" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(first.c),int(first.r)),3.0,Roads.road_boost(state,cargo,first,float(state.time)))
 Movement.rescale_travel(cargo,first_duration)
 cargo.travelClock=float(cargo.get("travelClock",0))+dt
 for guard in 6:
  if cargo.path.is_empty():break
  var next: Dictionary=cargo.path[0]
  var step_duration:=1.0 if cargo.mode=="rail" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(next.c),int(next.r)),3.0,Roads.road_boost(state,cargo,next,float(state.time)))
  cargo.travelDuration=step_duration
  if float(cargo.travelClock)<step_duration:break
  if not can_traverse.call(int(cargo.team),next):cargo.path=[];cargo.travelClock=0;cargo.blocked=true;break
  cargo.travelClock=float(cargo.travelClock)-step_duration
  var previous={"c":cargo.c,"r":cargo.r};cargo.c=next.c;cargo.r=next.r;cargo.path.pop_front()
  if cargo.mode=="road":Roads.record_step(state,previous,cargo,"caravan",float(state.time))
 if cargo.path.is_empty():cargo.travelClock=0;cargo.travelDuration=0
static func receive(state: Dictionary,cargo: Dictionary,find_path: Callable,can_traverse: Callable) -> void:
 if cargo.mode=="air" and float(cargo.get("flightLeft",0))>0:return
 if cargo.mode!="air" and (cargo.get("blocked",false) or (not cargo.path.is_empty() and not can_traverse.call(int(cargo.team),cargo.path[0]))):
  var target:=city_by_id(state,int(cargo.to));var route: Variant=find_path.call(cargo,target,int(cargo.team)) if not target.is_empty() else null
  cargo.blocked=route==null
  if route==null:return
  cargo.path=route;cargo.mode="road"
 if not cargo.path.is_empty():return
 var city:=city_by_id(state,int(cargo.to))
 if city.is_empty() or int(city.team)!=int(cargo.team):state.shipments.erase(cargo);return
 var stock:=Merchants.city_stock(city)
 for key in cargo.goods.keys():
  var free:=maxf(0,Econ.storage_limit(Merchants.buildings(city),key)-Merchants.storage_used(stock,key));var taken:=minf(float(cargo.goods[key]),free)
  stock[key]=float(stock.get(key,0))+taken;cargo.goods[key]=float(cargo.goods[key])-taken
  if float(cargo.goods[key])<=0.00001:cargo.goods.erase(key)
 if cargo.goods.is_empty():state.shipments.erase(cargo)
 else:cargo.status="Waiting for free storage"
static func tick_rail(state: Dictionary,dt: float,find_path: Callable) -> void:
 state.railClock=float(state.get("railClock",0))+dt
 if float(state.railClock)>=25.0:state.railClock=fmod(float(state.railClock),25.0);build_rails(state,find_path)

static func advance_shipments(state: Dictionary,dt: float,can_traverse: Callable) -> void:
 for cargo in state.shipments:
  if not cargo.get("merchantV87",false):advance(state,cargo,dt,can_traverse)
