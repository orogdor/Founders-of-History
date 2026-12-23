extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
static func valid(building: Dictionary) -> bool:
 return building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("virtual",false) and building.get("type","") not in ["bridge","field","stonewall","palisade","reinforced_wall","watchtower","stonetower"]
static func distance(a: Dictionary,b: Dictionary) -> float:
 return Vector2(float(a.x)-float(b.x),float(a.z)-float(b.z)).length()
static func add_link(links: Array,seen: Dictionary,sites: Array,a: int,b: int,kind: String) -> void:
 if a<0 or b<0 or a==b:return
 var key:=str(mini(a,b))+":"+str(maxi(a,b))
 if seen.has(key):return
 seen[key]=true;links.append({"from":sites[a],"to":sites[b],"kind":kind,"fromIndex":a,"toIndex":b})
static func component(groups:Array,index:int)->int:
 while int(groups[index])!=index:index=int(groups[index])
 return index

static func network_distance(links:Array,sites:Array,start:int,goal:int)->float:
 Aside.breathe()
 var distances:Dictionary={start:0.};var queue:Array=[start]
 while not queue.is_empty():
  var at:int=queue.pop_front()
  for link:Dictionary in links:
   var other:int=int(link.toIndex) if int(link.fromIndex)==at else int(link.fromIndex) if int(link.toIndex)==at else -1
   if other<0:continue
   var value:float=float(distances[at])+distance(Navigation.door(sites[at]),Navigation.door(sites[other]))
   if value<float(distances.get(other,INF)):distances[other]=value;queue.append(other)
 return float(distances.get(goal,INF))

# A loop survey checks many pairs against one street graph.
# Keep the original edge visitation order and exact doorstep distances.
static func remember_network_link(adj:Array,doors:Array,link:Dictionary)->void:
 var a:=int(link.fromIndex);var b:=int(link.toIndex)
 var cost:=distance(doors[a],doors[b])
 adj[a].append([b,cost])
 adj[b].append([a,cost])

static func network_adjacency(links:Array,doors:Array)->Array:
 var adj:Array=[]
 for i in doors.size():adj.append([])
 for link:Dictionary in links:remember_network_link(adj,doors,link)
 return adj

static func network_distance_indexed(adj:Array,start:int,goal:int)->float:
 Aside.breathe()
 var distances:=PackedFloat64Array()
 distances.resize(adj.size())
 distances.fill(INF)
 distances[start]=0.
 var queue:Array[int]=[start]
 var head:=0
 while head<queue.size():
  var at:int=queue[head];head+=1
  for edge:Array in adj[at]:
   var other:int=edge[0]
   var value:float=distances[at]+float(edge[1])
   if value<distances[other]:distances[other]=value;queue.append(other)
 return distances[goal]

static func crosses_link(links:Array,points:Array,a:int,b:int)->bool:
 for link:Dictionary in links:
  if a in [int(link.fromIndex),int(link.toIndex)] or b in [int(link.fromIndex),int(link.toIndex)]:continue
  if Geometry2D.segment_intersects_segment(points[a],points[b],points[int(link.fromIndex)],points[int(link.toIndex)])!=null:return true
 return false

static func same_frontage(a:Dictionary,b:Dictionary)->bool:
 var left:Dictionary=a.get("streetAddress",{})
 var right:Dictionary=b.get("streetAddress",{})
 return not left.is_empty() and left.get("lane","") == right.get("lane") and absf(float(left.station)-float(right.station))<26. and Vector2(left.x,left.z).distance_squared_to(Vector2(right.x,right.z))<784.

static func connections(buildings: Array,previous:Array=[]) -> Array:
 Aside.breathe()
 var sites:=[]
 for building in buildings:
  if valid(building):sites.append(building)
 if sites.size()<2:return []
 var links:=[];var seen:Dictionary={};var groups:=[];var points:=[];var doors:=[];var edges:=[];var degree:=[]
 for i in sites.size():
  var door:=Navigation.door(sites[i]);doors.append(door);points.append(Vector2(door.x,door.z));groups.append(i);degree.append(0)
 # Anchor each occupied row to its street before adding crossroads and
 # paths to public buildings. Both ends of the street remain independently accessible.
 var lanes:Dictionary={}
 for i in sites.size():
  if not sites[i].get("streetHome",false) or not sites[i].has("streetAddress"):continue
  var lane:String=sites[i].streetAddress.lane
  if not lanes.has(lane):lanes[lane]=[]
  lanes[lane].append(i)
 for row:Array in lanes.values():
  row.sort_custom(func(a,b):return sites[a].streetAddress.station<sites[b].streetAddress.station)
  for n in row.size():
   var a:int=row[n]
   var left:Dictionary=sites[a]
   var yaw:=float(left.get("buildingRotationV228",0.))
   for j in range(n+1,row.size()):
    var b:int=row[j]
    var right:Dictionary=sites[b]
    if float(right.streetAddress.station)-float(left.streetAddress.station)>14.:break
    if absf(angle_difference(yaw,float(right.get("buildingRotationV228",0.))))>.20:continue
    var delta:=Vector2(right.x-left.x,right.z-left.z).rotated(yaw)
    if absf(delta.y)>1.5 or absf(delta.x)>13. or absf(delta.x)<5.:continue
    add_link(links,seen,sites,a,b,"frontage")
    groups[component(groups,a)]=component(groups,b)
    degree[a]+=1;degree[b]+=1
    break
 # Keep the existing street tree as the town grows. A new house should add a
 # branch, not replace several established lanes with fresh diagonals.
 for old:Dictionary in previous:
  if old.get("kind","") in ["short-loop","market-approach"]:continue
  var a:=sites.find(old.from);var b:=sites.find(old.to)
  if a<0 or b<0 or component(groups,a)==component(groups,b):continue
  groups[component(groups,a)]=component(groups,b)
  add_link(links,seen,sites,a,b,"frontage" if same_frontage(sites[a],sites[b]) else "street");degree[a]+=1;degree[b]+=1
  if old.has("route"):links.back().route=old.route;links.back().navRevision=old.get("navRevision",-1)
 for i in sites.size():
  for j in range(i+1,sites.size()):
   var span:float=points[i].distance_to(points[j])
   var cost:float=span*.60 if same_frontage(sites[i],sites[j]) else span
   edges.append({"a":i,"b":j,"distance":span,"cost":cost})
 edges.sort_custom(func(a,b):
  if a.cost!=b.cost:return a.cost<b.cost
  if a.a!=b.a:return a.a<b.a
  return a.b<b.b)
 # Minimum spanning connections supply every front door without the old
 # cardinal + two-neighbours + two-hubs triangle mesh.
 for edge:Dictionary in edges:
  var a:=int(edge.a);var b:=int(edge.b)
  if component(groups,a)==component(groups,b):continue
  groups[component(groups,a)]=component(groups,b)
  add_link(links,seen,sites,a,b,"frontage" if same_frontage(sites[a],sites[b]) else "street");degree[a]+=1;degree[b]+=1
 # Rare small block closures are useful when they remove a large detour.
 # They may not cross another road or turn every doorstep into a junction.
 var loops:=0;var loop_limit:=mini(3,floori(float(sites.size())/12.));var adjacency:Array=[]
 for edge:Dictionary in edges:
  if loops>=loop_limit:break
  if float(edge.distance)>22.:continue
  var a:=int(edge.a);var b:=int(edge.b)
  if degree[a]>=3 or degree[b]>=3 or seen.has(str(a)+":"+str(b)):continue
  if adjacency.is_empty():adjacency=network_adjacency(links,doors)
  if network_distance_indexed(adjacency,a,b)<float(edge.distance)*2.8 or crosses_link(links,points,a,b):continue
  add_link(links,seen,sites,a,b,"short-loop");degree[a]+=1;degree[b]+=1;loops+=1
  remember_network_link(adjacency,doors,links.back())
 var market:=sites.find_custom(func(site):return site.type=="market")
 if market>=0:
  var approaches:Array=[]
  for i in sites.size():
   if sites[i].type in ["woodgate","gatehouse"]:
    var span:float=points[market].distance_to(points[i])
    if span<=104.0:approaches.append({"gate":i,"distance":span})
  approaches.sort_custom(func(a,b):return a.distance<b.distance)
  for approach:Dictionary in approaches.slice(0,2):
   var gate:=int(approach.gate)
   var existing:=links.find_custom(func(link):
    return [int(link.fromIndex),int(link.toIndex)].has(market) and [int(link.fromIndex),int(link.toIndex)].has(gate))
   if existing>=0:links[existing].kind="market-approach"
   else:add_link(links,seen,sites,market,gate,"market-approach")
 # A freight link runs to the land entrance, never the offshore berth.
 for i in sites.size():
  if sites[i].type!="dock":continue
  var closest:=-1
  var best:=INF
  for j in sites.size():
   if sites[j].type not in ["woodgate","gatehouse"]:continue
   var d:float=points[i].distance_to(points[j])
   if d<best:closest=j;best=d
  if closest<0:closest=market
  if closest<0:continue
  var found:=links.find_custom(func(l):return [l.fromIndex,l.toIndex].has(i) and [l.fromIndex,l.toIndex].has(closest))
  if found>=0:links[found].kind="quay-road"
  else:add_link(links,seen,sites,i,closest,"quay-road")
 # Neighbours working and trading around an established yard use its existing routes more often.
 var projects:=preload("res://scripts/neighbourhood_projects.gd")
 var local_sites:=projects.survey(sites)
 for project: Dictionary in projects.completed_groups(local_sites):
  for link: Dictionary in links:
   if project.members.has(link.from) and project.members.has(link.to):link.neighbourhood=true
 return links
static func frontage_route(nav:LocalNavigation,link:Dictionary,start:Dictionary,end:Dictionary)->Variant:
 Aside.breathe()
 var points: Array=[start]
 for house:Dictionary in [link.from,link.to]:
  var junction:Variant=nav.nearest(house.streetAddress,2)
  if junction==null:return null
  points.append(junction)
 points.append(end)
 var result:Array=[]
 for i in range(1,points.size()):
  if points[i]==points[i-1]:continue
  var leg:Variant=[points[i-1],points[i]] if i==2 and nav.clear_line(points[1],points[2]) else nav.route(points[i-1],points[i],true)
  if leg==null or leg.is_empty():return null
  result.append_array(leg if result.is_empty() else leg.slice(1))
 return result

# Only occupied frontage wears into a street. Its surveyed width and ends
# are saved with the house so growth across a bend never paints a shortcut.
static func wear_frontage(nav:LocalNavigation,building:Dictionary,weight:float)->void:
 Aside.breathe()
 var address:Dictionary=building.get("streetAddress",{})
 if not address.has("from") or not address.has("to"):return
 var a:=Vector2(address.from.x,address.from.z)
 var b:=Vector2(address.to.x,address.to.z)
 var normal:=a.direction_to(b).orthogonal()
 var strips:=clampi(roundi(address.width),1,8)
 for strip in strips:
  var offset:=normal*((strip+.5)/strips-.5)*float(address.width)
  var start:={"x":a.x+offset.x,"z":a.y+offset.y}
  var end:={"x":b.x+offset.x,"z":b.y+offset.y}
  nav.record_traffic(start,end,weight/strips)

static func traveled(nav: LocalNavigation,link: Dictionary,weight: float) -> int:
 Aside.breathe()
 var route: Variant=link.get("route") if int(link.get("navRevision",-1))==nav.revision else null
 if route==null:
  var start: Variant=nav.nearest(Navigation.door(link.from),15);var end: Variant=nav.nearest(Navigation.door(link.to),15)
  if start!=null and end!=null:
   if link.get("kind")=="frontage":route=frontage_route(nav,link,start,end)
   if route==null:route=nav.route(start,end,true)
  link.route=route if route!=null else [];link.navRevision=nav.revision;route=link.route
 if route.size()<2:return 0
 for i in range(1,route.size()):nav.record_traffic(route[i-1],route[i],weight)
 return route.size()
# Grade a usable path before the first traveller arrives. Set a minimum,
# never add virtual trips each time a save is loaded or the graph changes.
static func grade(nav:LocalNavigation,route:Array,strength:float)->void:
 Aside.breathe()
 var changes:=0
 for i in range(1,route.size()):
  var a:=Vector2(route[i-1].x,route[i-1].z)
  var b:=Vector2(route[i].x,route[i].z)
  var count:=maxi(1,ceili(a.distance_to(b)))
  for j in count+1:
   var p:=a.lerp(b,float(j)/count)
   var cell:=nav.index(p.x,p.y)
   if cell<0 or nav.mask[cell]!=1 or nav.road_strength(cell)>=strength:continue
   var key:=str(cell)
   nav.heat[key]=strength
   nav.heat_last[key]=nav.trail_time
   changes+=1
 if changes>0 and not nav.trail_world.is_empty():
  nav.trail_world.trailChanges=float(nav.trail_world.get("trailChanges",0))+changes*strength

static func tick(parent: Dictionary,dt: float,runtime_for: Callable,now: float) -> void:
 Aside.breathe()
 if dt<=0:return
 parent.streetClock=float(parent.get("streetClock",0))+dt
 var contexts: Array=[parent];contexts.append_array(parent.get("districts",{}).values())
 # Every 7 s each tile of the town records its street traffic. The tiles take
 # turns on consecutive town updates so a large town does not stall one frame.
 var cursor:=int(parent.get("streetCursorV1",-1))
 if cursor<0 or cursor>=contexts.size():
  if float(parent.streetClock)<7:return
  parent.streetClock=fmod(float(parent.streetClock),7.0)
  cursor=0
 parent.streetCursorV1=cursor+1 if cursor+1<contexts.size() else -1
 for context in [contexts[cursor]]:
  var buildings: Array=context.economy.get("buildings",[]);var count:=0
  for building in buildings:
   if valid(building):count+=1
  if count<3:continue
  var runtime: Dictionary=runtime_for.call(context);var signature:=""
  for building in buildings:signature+=str(building.type)+":"+str(building.get("x",0))+":"+str(building.get("z",0))+":"+str(building.get("ready",false))+":"+str(building.get("hp",0))+"|"
  var memo: Variant=runtime.get("streetMemo")
  if not memo is Dictionary or memo.get("signature")!=signature or int(memo.get("graphVersion",0))!=7:
   var previous:Array=memo.get("links",[]) if memo is Dictionary and int(memo.get("graphVersion",0))>=2 else []
   var links:=connections(buildings,previous)
   var main:=[]
   var local:=[]
   for link:Dictionary in links:
    if link.kind in ["market-approach","quay-road"]:main.append(link)
    else:local.append(link)
   memo={"signature":signature,"links":main+local,"index":0,"graphVersion":7};runtime.streetMemo=memo
  if memo.links.is_empty():continue
  var nav: LocalNavigation=runtime.nav;nav.trail_time=now
  var traffic:=traffic_weight(memo.links.size(),float(parent.economy.realms[parent.team].get("pop",3)))
  # A growing town must not dilute each street's usage across an ever longer
  # queue. Bound the work while visiting the network roughly every two minutes.
  for i in traffic_budget(memo.links.size()):
   var link: Dictionary=memo.links[int(memo.index)%memo.links.size()];memo.index=int(memo.index)+1
   var usage:=1.85 if link.kind=="market-approach" else 1.40 if link.get("neighbourhood",false) else 1.0
   # Gate traffic follows the actual flow of goods through this town.
   if link.kind=="market-approach":
    var delivery:Dictionary=parent.get("lastTradeDelivery",{})
    var at:=float(delivery.get("at",-INF))
    if now>=at and now-at<180.:usage*=1.45
   if traveled(nav,link,traffic*usage)>0:
    grade(nav,link.route,38. if link.kind in ["market-approach","quay-road"] else 12.)
   wear_frontage(nav,link.from,traffic)
   wear_frontage(nav,link.to,traffic)

static func traffic_budget(link_count:int)->int:
 return mini(link_count,clampi(ceili(float(link_count)/16.),2,8))

static func traffic_weight(link_count:int,population:float)->float:
 # Each visited link represents the trips accumulated since its last sample.
 # Without this normalization, small cities' paths decay before their next visit.
 return clampf(population/20.,.28,1.2)*minf(16.,float(link_count)/maxi(1,traffic_budget(link_count)))


# V173 protects real worn streets while choosing new city plots. Reading this
# index never creates traffic; it applies the original trail decay bands.
const TRAIL_FOOTPRINTS={"house":Vector2(4,3.6),"hall":Vector2(5.6,5),"market":Vector2(11,10.2),"well":Vector2(3.2,3.2),"study":Vector2(5,5),"warehouse":Vector2(5.6,5),"cellar":Vector2(5,4.4)}
const TRAIL_PROTECTED=["house","market","library","school","public_school","high_school","study","scriptorium","warehouse","cellar","guildhall","chapel","temple","townhall","inn","keep","saw","mason","pottery_kiln","bronze_foundry","smith","smelter","barracks","archery"]
static func worn_index(nav: LocalNavigation,now: float,minimum:=4.) -> Dictionary:
 Aside.breathe()
 var index:Dictionary={}
 for key in nav.heat:
  var id:=int(key)
  if id<0 or id>=nav.mask.size() or nav.mask[id]==0:continue
  var h:=float(nav.heat[key]);var elapsed:=maxf(0,now-float(nav.heat_last.get(key,now)))
  if Navigation.decay_road_strength(h,elapsed)<minimum:continue
  var p:Dictionary=nav.point(id);var bucket:=Vector2i(floori(float(p.x)/12),floori(float(p.z)/12))
  if not index.has(bucket):index[bucket]=[]
  index[bucket].append(Vector2(p.x,p.z))
 return index
static func crosses_worn(index: Dictionary,p: Vector2,type: String,pad:=1.3) -> bool:
 var size:Vector2=TRAIL_FOOTPRINTS.get(type,Vector2(5,5));var rx:=size.x+pad;var rz:=size.y+pad
 for z in range(floori((p.y-rz)/12),floori((p.y+rz)/12)+1):
  for x in range(floori((p.x-rx)/12),floori((p.x+rx)/12)+1):
   for cell in index.get(Vector2i(x,z),[]):
    if absf(cell.x-p.x)<rx and absf(cell.y-p.y)<rz:return true
 return false
