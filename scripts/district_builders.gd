extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const ResearchEffects=preload("res://scripts/research_effects.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Commutes=preload("res://scripts/resident_commutes.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Bonuses=preload("res://scripts/production_bonuses.gd")
const Roads=preload("res://scripts/world_roads.gd")
const District=preload("res://scripts/district_context.gd")
const Operations=preload("res://scripts/building_operations.gd")

# Working seconds a surplus builder keeps a loaded cart before unloading it.
const LAID_OFF_RETURN:=30.

# Builders remain owned by the parent city. They travel to the chosen depot
# and construction site across real detail-tile edges, like builders.js.
# A virtual district hall is only an accounting anchor. For an adjacent
# district, survey the same continuous edge lane used by travel() before
# reserving materials. More distant sites still use the multi-tile planner.
static func can_supply_site(parent:Dictionary,ctx:Dictionary,nav:LocalNavigation,entry:Dictionary,runtime_for:Callable,path_for:Callable=Callable(),land_at:Callable=Callable())->bool:
 Aside.breathe()
 if float(ctx.get("noDeliveryUntil",0))>float(parent.economy.get("time",0)):return false
 var buildings:Array=ctx.economy.buildings
 if is_same(ctx,parent):return nav.can_supply_home(entry,buildings)
 var direction:=Vector2i(int(ctx.c)-int(parent.c),int(ctx.r)-int(parent.r))
 var near:bool=absi(direction.x)+absi(direction.y)==1
 if not near and (not path_for.is_valid() or not nav.can_supply_home(entry,buildings)):return nav.can_supply_home(entry,buildings)
 var goal:Variant=nav.nearest(entry)
 if goal==null:return false
 for store:Dictionary in buildings:
  if store.type!="warehouse" or store.get("virtual",false) or not store.get("ready",false) or float(store.get("hp",0))<=0:continue
  if nav.loading_bay(store,goal)!=null:return true
 if not near:return passable_route(parent,ctx,nav,entry,runtime_for,path_for,land_at)
 var home:LocalNavigation=runtime_for.call(parent).nav
 for depot:Dictionary in parent.economy.buildings:
  if depot.type not in ["hall","warehouse"] or depot.get("virtual",false) or not depot.get("ready",false) or float(depot.get("hp",0))<=0:continue
  var start:Variant=home.nearest(Nav.door(depot))
  if start!=null and Commutes.crossing(home,nav,start,direction,goal).has("exit"):return true
 return false

# A river can cut a tile in two although the world route leads across it.
# Follow the whole route over the borders before any material is sent out.
static func passable_route(parent:Dictionary,ctx:Dictionary,nav:LocalNavigation,entry:Dictionary,runtime_for:Callable,path_for:Callable,land_at:Callable)->bool:
 Aside.breathe()
 var goal:Variant=nav.nearest(entry)
 var path:Variant=path_for.call(parent,ctx,int(parent.team))
 if goal==null or path==null or path.is_empty():return false
 var home:LocalNavigation=runtime_for.call(parent).nav
 for depot:Dictionary in parent.economy.buildings:
  if depot.type not in ["hall","warehouse"] or depot.get("virtual",false) or not depot.get("ready",false) or float(depot.get("hp",0))<=0:continue
  var from_nav:=home;var at:Variant=home.nearest(Nav.door(depot))
  var tile:=Vector2i(int(parent.c),int(parent.r));var open:=at!=null
  for i in path.size():
   if not open:break
   var next:=Vector2i(int(path[i].c),int(path[i].r));var last:bool=i==path.size()-1
   var land:Variant=ctx if last else land_at.call(next) if land_at.is_valid() else District.existing(parent,next)
   if land==null:return false
   var to_nav:LocalNavigation=nav if last else runtime_for.call(land).nav
   var passage:=Commutes.crossing(from_nav,to_nav,at,next-tile,goal if last else {})
   open=passage.has("exit")
   if open:from_nav=to_nav;at=passage.entry;tile=next
  if open:return true
 return false

# A world cell may be split by a river. Try the two short routes around
# a blocked seam using real county rights, land routes and door components.
# Keep the intermediate tiles until passed; otherwise the next tick turns back.
static func around_seam(worker:Dictionary,next:Dictionary,endpoint:Dictionary,nav:LocalNavigation,dest_nav:LocalNavigation,context_at:Callable,nav_for:Callable,path_for:Callable)->Array:
 var start:=Vector2i(worker.c,worker.r)
 var end:=Vector2i(next.c,next.r)
 var step:=end-start
 if absi(step.x)+absi(step.y)!=1:return []
 for side:Vector2i in [Vector2i(-step.y,step.x),Vector2i(step.y,-step.x)]:
  var from:=start
  var previous:=nav
  var at:=worker
  var route:=[]
  for tile:Vector2i in [start+side,end+side,end]:
   var dest:={"c":tile.x,"r":tile.y}
   var walk:Variant=path_for.call({"c":from.x,"r":from.y},dest,int(worker.team))
   if not walk is Array or walk.size()!=1 or int(walk[0].c)!=tile.x or int(walk[0].r)!=tile.y:break
   var target_nav:=dest_nav
   if tile!=end:
    var area:Variant=context_at.call(tile)
    if area==null:break
    target_nav=nav_for.call(area,worker)
   var gate:=Commutes.crossing(previous,target_nav,at,tile-from,endpoint if tile==end else {})
   if not gate.has("exit"):break
   route.append(dest)
   from=tile
   previous=target_nav
   at=gate.entry
  if route.size()==3:return route
 return []

static func travel(state: Dictionary,worker: Dictionary,target: Dictionary,dt: float,context_at: Callable,nav_for: Callable,path_for: Callable,goal:Dictionary={},depot:Dictionary={},village_run:=false) -> bool:
 Aside.breathe()
 if int(worker.c)==int(target.c) and int(worker.r)==int(target.r):
  worker.erase("cartDetourV1")
  return true
 var path:Variant=path_for.call(worker,target,int(worker.team))
 if path==null or path.is_empty():worker.status="No road to the building site";return false
 var destination:=str(int(target.c),":",int(target.r),":",int(state.get("crossingRevision",0)),":",int(state.get("terrainRevision",0)))
 var detour:Dictionary=worker.get("cartDetourV1",{})
 if not detour.is_empty():
  if detour.destination!=destination or detour.route.is_empty():
   worker.erase("cartDetourV1")
  else:
   var step:Variant=path_for.call(worker,detour.route[0],int(worker.team))
   if step is Array and step.size()==1:path=step
   else:worker.erase("cartDetourV1")
 var next:Dictionary=path[0];var dc:=int(next.c)-int(worker.c);var dr:=int(next.r)-int(worker.r)
 var ctx:Variant=context_at.call(Vector2i(int(worker.c),int(worker.r)))
 if ctx==null:worker.status="Waiting for a way through";return false
 var dest:Variant=context_at.call(Vector2i(int(next.c),int(next.r)))
 if dest==null:worker.status="Waiting for a way through";return false
 var nav:LocalNavigation=nav_for.call(ctx,worker);var dest_nav:LocalNavigation=nav_for.call(dest,worker)
 var last:=int(next.c)==int(target.c) and int(next.r)==int(target.r)
 var endpoint:Dictionary=goal if last else {}
 var stamp:="%d:%d:%d:%d:%d:%d:%d:%d:%d:%d"%[int(worker.c),int(worker.r),dc,dr,nav.get_instance_id(),nav.revision,dest_nav.get_instance_id(),dest_nav.revision,roundi(endpoint.get("x",-9999)),roundi(endpoint.get("z",-9999))]
 var passage:Dictionary=worker.get("districtCrossing",{})
 if passage.get("stamp","")!=stamp:
  passage=Commutes.crossing(nav,dest_nav,worker,Vector2i(dc,dr),endpoint)
  if not passage.has("exit") and last and not depot.is_empty():
   for face:Vector2i in dest_nav.loading_faces(depot):
    passage=Commutes.crossing(nav,dest_nav,worker,Vector2i(dc,dr),{"x":face.x,"z":face.y})
    if passage.has("exit"):break
  # The crossing dictionary is shared by workers of the same component.
  worker.districtCrossing=passage.duplicate()
  worker.districtCrossing.stamp=stamp
 if not passage.has("exit"):
  worker.status="Waiting for a way through"
  if worker.erase("cartDetourV1"):return false
  var now:=float(state.get("time",0))
  if now>=float(worker.get("nextCartSurveyV1",0)):
   worker.nextCartSurveyV1=now+45.
   var route:=around_seam(worker,next,endpoint,nav,dest_nav,context_at,nav_for,path_for)
   if not route.is_empty():
    worker.cartDetourV1={"destination":destination,"route":route}
    worker.erase("deliveryWait")
    worker.status="Moving to the next area"
  return false
 worker.status="Moving to the next area"
 # A used road helps the same cart on later deliveries. Terrain and
 # local obstruction checks still determine the actual crossing.
 var speed:=(5. if village_run else 3.)*Roads.road_boost(state,worker,next,float(state.get("time",0)))
 var arrived:=nav.move(worker,passage.exit,dt,speed,true)
 # The world route says the tiles connect. If the local grid cannot reach
 # the chosen border exit, the crew must not stand there for the rest of
 # the game: after a short stall it crosses at that exit anyway.
 if not arrived and not worker.get("moving",false):
  worker.crossingStall=float(worker.get("crossingStall",0))+dt
  arrived=float(worker.crossingStall)>=CROSSING_STALL_LIMIT
 elif worker.get("moving",false):worker.erase("crossingStall")
 if arrived:
  var from:Dictionary={"c":worker.c,"r":worker.r};worker.c=int(next.c);worker.r=int(next.r)
  worker.x=passage.entry.x;worker.z=passage.entry.z;worker.erase("districtCrossing");worker.erase("crossingStall")
  if worker.has("cartDetourV1"):
   worker.cartDetourV1.route.pop_front()
   if worker.cartDetourV1.route.is_empty():worker.erase("cartDetourV1")
  Roads.record_step(state,from,worker,"builder",float(state.get("time",0)))
 return false

const CROSSING_STALL_LIMIT:=8.0

static func attach(parent: Dictionary,worker: Dictionary,context_at: Callable) -> void:
 var id:=str(worker.workerKey)
 for ctx in District.contexts(parent):
  if int(ctx.c)!=int(worker.c) or int(ctx.r)!=int(worker.r):ctx.world.get("workers",{}).erase(id)
 var current:Variant=context_at.call(Vector2i(int(worker.c),int(worker.r)))
 if current!=null:
  if not current.world.has("workers"):current.world.workers={}
  current.world.workers[id]=worker

const HIGH_WATER_WAIT:="High water · waiting for the ford to open"

# A builder already beyond the ford may unload or finish the building there.
# Further loads require an actual hall or warehouse on that side.
static func can_work_on_bank(parent:Dictionary,worker:Dictionary,task:Dictionary,key:String,flood_wait:Callable,path_for:Callable)->bool:
 Aside.breathe()
 var position:Dictionary=worker if worker.has("c") and worker.has("r") else parent
 var ctx:Dictionary=task.ctx
 if flood_wait.call(position,ctx) or (path_for.is_valid() and not depot_route(position,ctx,int(parent.team),path_for)):return false
 if float(worker.get("materialLoad",0))>0.:return str(worker.get("materialJob",""))==key
 if float(task.building.get("materialsRemaining",0))<=0.:return true
 for district:Dictionary in District.contexts(parent):
  if not district.has("economy") or flood_wait.call(district,ctx):continue
  if path_for.is_valid() and not depot_route(district,ctx,int(parent.team),path_for):continue
  for b:Dictionary in district.economy.buildings:
   if b.type in ["hall","warehouse"] and b.get("ready",false) and not b.get("virtual",false) and float(b.get("hp",0))>0:return true
 return false

# Two active crews must not both receive fresh off-tile jobs. A cart
# already loaded for an old assignment finishes; the rule applies next trip.
static func keep_local_shift(parent:Dictionary,jobs:Array,workers:Array,choices:Array)->Array:
 Aside.breathe()
 for worker:Dictionary in workers:worker.erase("starterHomeReserveV1")
 if choices.size()<2:return choices
 var distant:Array[int]=[]
 for i in choices.size():
  if int(choices[i])<0:continue
  var ctx:Dictionary=jobs[int(choices[i])].get("ctx",parent)
  if int(ctx.c)!=int(parent.c) or int(ctx.r)!=int(parent.r):distant.append(i)
 if distant.size()<choices.size():return choices
 var pick:=-1
 for i in distant:
  if float(workers[i].get("materialLoad",0))>0.0:continue
  if pick<0 or (int(workers[i].get("c",parent.c))==int(parent.c) and int(workers[i].get("r",parent.r))==int(parent.r)):pick=i
 if pick<0:return choices
 var local:=-1
 for j in jobs.size():
  var task:Dictionary=jobs[j];var ctx:Dictionary=task.get("ctx",parent)
  if int(ctx.c)!=int(parent.c) or int(ctx.r)!=int(parent.r):continue
  if local<0:local=j
  if task.get("building",{}).get("starterCoreJobV1",false):local=j;break
 # A player's crews all go out when the home tile has nothing to build.
 if local<0 and int(parent.team)<=0:return choices
 choices[pick]=local
 if local>=0:
  var target:Dictionary=jobs[local]
  workers[pick].job=BuilderSim.site_key(target.get("ctx",parent),int(target.index),target.has("owner"))
 else:
  workers[pick].erase("job")
  workers[pick].starterHomeReserveV1=true
 return choices

# A second crew waiting for the same cart can serve an uncovered site.
# Only consider unflooded jobs, after reserving the local shift. Workers
# carrying paid materials keep their exact destination.
static func route_spare_crews(parent:Dictionary,jobs:Array,workers:Array,choices:Array,available:Dictionary)->void:
 Aside.breathe()
 if jobs.size()<2 or choices.is_empty():return
 var covered:={}
 var idle:=[]
 var keys:=[]
 for task:Dictionary in jobs:
  keys.append(BuilderSim.site_key(task.ctx,int(task.index),task.has("owner")))
 for i in choices.size():
  var index:=int(choices[i])
  if index<0:continue
  var w:Dictionary=workers[i]
  var b:Dictionary=jobs[index].building
  if float(w.get("materialLoad",0))>0. or w.get("recallLoad",false) or w.has("returnForMasonry"):continue
  if float(b.get("materialsRemaining",0))>0. and float(available.get(keys[index],0))<=0.:
   idle.append(i)
  else:covered[index]=true
 if idle.is_empty():return
 for j in jobs.size():
  # A site with all its materials on the spot needs hands, not a cart.
  if covered.has(j) or (float(available.get(keys[j],0))<=0. and float(jobs[j].building.get("materialsRemaining",0))>0.):continue
  var best:=-1
  var distance:=INF
  for i:int in idle:
   var worker:Dictionary=workers[i]
   var offset:=Vector2(float(worker.get("c",parent.c))-parent.c,float(worker.get("r",parent.r))-parent.r)
   if offset.length_squared()<distance:
    best=i
    distance=offset.length_squared()
  if best<0:break
  idle.erase(best)
  choices[best]=j
  workers[best].job=keys[j]

static func schedule(parent:Dictionary,jobs:Array,workers:Array,count:int,flood_wait:Callable,path_for:Callable=Callable(),unladen:Dictionary={})->Array:
 Aside.breathe()
 if not flood_wait.is_valid() or jobs.is_empty():
  var choices:=keep_local_shift(parent,jobs,workers,BuilderSim.assign_sites(parent,jobs,workers,count))
  if not unladen.is_empty():route_spare_crews(parent,jobs,workers,choices,unladen)
  return choices
 var open:Array=[];var indices:Array[int]=[];var delayed:Dictionary={};var tiles:Dictionary={};var bank_workers:Dictionary={}
 for j in jobs.size():
  var task:Dictionary=jobs[j];var ctx:Dictionary=task.ctx
  var cell:=Vector2i(int(ctx.c),int(ctx.r))
  if not tiles.has(cell):tiles[cell]=not is_same(parent,ctx) and flood_wait.call(parent,ctx)
  if tiles[cell]:
   var key:=BuilderSim.site_key(ctx,int(task.index),task.has("owner"));delayed[key]=true
   var reached:=false
   for loaded in [true,false]:
    if reached and not loaded:break
    for i in mini(count,workers.size()):
     if bank_workers.has(i) or (float(workers[i].get("materialLoad",0))>0.)!=loaded:continue
     if not can_work_on_bank(parent,workers[i],task,key,flood_wait,path_for):continue
     bank_workers[i]=j;workers[i].job=key;reached=true
     if not loaded:break
   if reached:
    if task.building.erase("floodDelayed") and task.building.get("status","")==HIGH_WATER_WAIT:task.building.status="Under construction"
   else:
    task.building.floodDelayed=true;task.building.status=HIGH_WATER_WAIT
  else:
   if task.building.erase("floodDelayed") and task.building.get("status","")==HIGH_WATER_WAIT:task.building.status="Waiting for a builder"
   open.append(task);indices.append(j)
 if delayed.is_empty():
  parent.erase("hadFloodedWork")
  var choices:=keep_local_shift(parent,jobs,workers,BuilderSim.assign_sites(parent,jobs,workers,count))
  if not unladen.is_empty():route_spare_crews(parent,jobs,workers,choices,unladen)
  return choices
 parent.hadFloodedWork=true
 var result:Array=[];result.resize(mini(count,workers.size()));result.fill(-1)
 var available:Array=[];var slots:Array[int]=[]
 for i in result.size():
  var worker:Dictionary=workers[i]
  if bank_workers.has(i):result[i]=bank_workers[i];continue
  if float(worker.get("materialLoad",0))>0. and delayed.has(str(worker.get("materialJob",""))):continue
  available.append(worker);slots.append(i)
 var chosen:=BuilderSim.assign_sites(parent,open,available,available.size())
 for i in chosen.size():result[slots[i]]=indices[chosen[i]]
 # A long flood can strand the whole shift en route to an outlying job.
 # Recall just one cart on the town's side, using the normal return trip.
 # A crew on the far bank keeps its load and can finish work there.
 if not result.is_empty() and result.all(func(index):return index<0) and open.any(func(task):return is_same(task.ctx,parent)):
  for i in result.size():
   var worker:Dictionary=workers[i]
   if worker.get("recallLoad",false):break
   if not worker.has("c") or not worker.has("r") or float(worker.get("materialLoad",0))<=0.:continue
   if flood_wait.call(worker,parent) or not path_for.is_valid() or not depot_route(worker,parent,int(parent.team),path_for):continue
   worker.recallLoad=true
   break
 result=keep_local_shift(parent,jobs,workers,result)
 if delayed.is_empty() and not unladen.is_empty():route_spare_crews(parent,jobs,workers,result,unladen)
 return result

# When a distant crossing closes, keep a local shift working on the town's
# paid curtain. The waiting workers retain their carts and their assignments.
static func local_masonry_shift(parent:Dictionary,jobs:Array,count:int)->void:
 Aside.breathe()
 var workers:Array=parent.builderAgents
 if count<=0 or not parent.get("masonrySupplyWork",false):return
 var sites:Dictionary={}
 for job:Dictionary in jobs:
  var ctx:Dictionary=job.ctx
  if int(ctx.c)!=int(parent.c) or int(ctx.r)!=int(parent.r):continue
  var b:Dictionary=job.building
  if b.type=="mason" or b.type in BuilderSim.FortProfileTypes.TYPES and not job.get("owner",b).get("outerRingV184",false):
   sites[BuilderSim.site_key(ctx,int(job.index),job.has("owner"))]=true
 if sites.is_empty():return
 for i in range(count,workers.size()):
  var local:Dictionary=workers[i]
  if int(local.c)!=int(parent.c) or int(local.r)!=int(parent.r):continue
  if not sites.has(str(local.get("job",""))) and (float(local.get("materialLoad",0))>0. or local.get("job")!=null):continue
  for j in count:
   var waiting:Dictionary=workers[j]
   if int(waiting.c)==int(parent.c) and int(waiting.r)==int(parent.r):continue
   if waiting.get("status","") not in ["Waiting for a way through","No road to the building site",HIGH_WATER_WAIT]:continue
   if local.get("job")==null:local.job=sites.keys()[0]
   workers[j]=local
   workers[i]=waiting
   break

 # A cart still in the home district can return its reserved load to the
 # issuing depot and take a local job while the crossing remains closed.
 var local_crews:=0
 for i in mini(count,workers.size()):
  if workers[i].has("returnForMasonry") or sites.has(str(workers[i].get("job",""))):local_crews+=1
 for i in mini(count,workers.size()):
  if local_crews>=mini(2,count):break
  var w:Dictionary=workers[i]
  var depot:Variant=w.get("materialDepot")
  if not depot is Dictionary or w.has("returnForMasonry") or float(w.get("materialLoad",0))<=0.:continue
  if int(w.c)!=int(parent.c) or int(w.r)!=int(parent.r) or int(depot.c)!=int(parent.c) or int(depot.r)!=int(parent.r):continue
  if w.get("status","") not in ["Waiting for a way through","No road to the building site"]:continue
  if sites.has(str(w.get("job",""))):continue
  w.returnForMasonry=sites.keys()[local_crews%sites.size()]
  local_crews+=1

static func return_masonry_cart(parent:Dictionary,w:Dictionary,dt:float,nav_for:Callable)->bool:
 Aside.breathe()
 if not w.has("returnForMasonry"):return false
 var depot:Variant=w.get("materialDepot")
 var index:=int(depot.get("index",-1)) if depot is Dictionary else -1
 if index<0 or index>=parent.economy.buildings.size() or int(w.c)!=int(parent.c) or int(w.r)!=int(parent.r):
  w.erase("returnForMasonry");return false
 var source:Dictionary=parent.economy.buildings[index]
 if source.type not in ["hall","warehouse"] or not source.get("ready",false) or source.get("hp",0)<=0.:
  w.erase("returnForMasonry");return false
 w.status="Taking building materials back to the store"
 var nav:LocalNavigation=nav_for.call(parent,w)
 if nav.move(w,Nav.door(source),dt,3.,true):
  # Pickup leaves materialsRemaining on the original paid job until delivery.
  # Returning the cart therefore changes neither its order nor the treasury.
  w.materialLoad=0.;w.carried=0.;w.materialDepot=null;w.materialJob=null
  w.job=w.returnForMasonry;w.erase("returnForMasonry")
 return true

# A rival does not keep materials tied up for ever at a site that no cart can
# reach. After several failed trips the order is dropped and refunded.
const DELIVERY_ATTEMPTS:=3
static func hopeless_site(parent:Dictionary)->Dictionary:
 Aside.breathe()
 if int(parent.team)<=0:return {}
 for ctx:Dictionary in District.contexts(parent):
  for b:Dictionary in ctx.economy.buildings:
   if int(b.get("deliveryFailures",0))>=DELIVERY_ATTEMPTS and not b.get("ready",false) and not b.get("floodDelayed",false) and float(b.get("progress",0))<=0.:return {"ctx":ctx,"building":b}
 return {}

# A remote site can become unreachable after a border or street changes.
# Keep the order and all reserved materials. Return the load even when the
# last site is blocked, otherwise it gets reassigned on every single tick.
static func defer_blocked(parent:Dictionary,jobs:Array,now:float,dt:float)->Array:
 Aside.breathe()
 if jobs.is_empty():return jobs
 var deferred:Dictionary={}
 for worker:Dictionary in parent.builderAgents:
  if worker.get("recallLoad",false):continue
  if worker.get("status","") not in ["Waiting for a way through","No road to the building site","No reachable store"]:
   worker.erase("deliveryWait")
   continue
  worker.deliveryWait=float(worker.get("deliveryWait",0))+dt
  if worker.deliveryWait<12.:continue
  var key:=str(worker.get("materialJob" if float(worker.get("materialLoad",0))>0 else "job",""))
  for task:Dictionary in jobs:
   if BuilderSim.site_key(task.ctx,int(task.index),task.has("owner"))!=key:continue
   if is_same(task.ctx,parent) and worker.status!="No reachable store":continue
   task.building.deliveryRetryAfter=now+300.
   task.building.deliveryFailures=int(task.building.get("deliveryFailures",0))+1
   worker.erase("deliveryWait")
   if float(worker.get("materialLoad",0))>0.:worker.recallLoad=true
   else:worker.job=null
   break
 var available:=[]
 for task:Dictionary in jobs:
  var b:Dictionary=task.building
  if float(b.get("deliveryRetryAfter",0))>now:
   deferred[BuilderSim.site_key(task.ctx,int(task.index),task.has("owner"))]=true
   continue
  b.erase("deliveryRetryAfter")
  available.append(task)
 if deferred.is_empty():return jobs
 # Do not silently switch a second loaded carrier to a different site.
 for worker:Dictionary in parent.builderAgents:
  if float(worker.get("materialLoad",0))>0. and deferred.has(str(worker.get("materialJob",""))):worker.recallLoad=true
 return available

# A gang that is short of hands keeps the crews already out on a long way, the
# loaded ones first. Otherwise a shrinking gang would turn back every long trip.
static func keep_far_crews(parent:Dictionary,workers:Array,count:int)->void:
 Aside.breathe()
 if count<=0 or count>=workers.size():return
 var value:=func(w:Dictionary)->int:
  if w.has("returnForMasonry") or w.get("working",false):return 3
  if w.get("recallLoad",false):return 0
  var home:bool=int(w.get("c",parent.c))==int(parent.c) and int(w.get("r",parent.r))==int(parent.r)
  if float(w.get("materialLoad",0))>0.:return 1 if home else 2
  return 0 if home or w.get("job")==null else 1
 for i in range(count,workers.size()):
  var worth:int=value.call(workers[i])
  if worth==0 or int(workers[i].get("c",parent.c))==int(parent.c) and int(workers[i].get("r",parent.r))==int(parent.r):continue
  var spare:=-1
  for j in count:
   if value.call(workers[j])<worth and (spare<0 or value.call(workers[j])<value.call(workers[spare])):spare=j
  if spare<0:continue
  var crew:Dictionary=workers[i];workers[i]=workers[spare];workers[spare]=crew

# Past the town's own tile the way home is as long as the way on. A crew that
# is let go there still unloads at the site it was sent to.
static func deliver_on(state:Dictionary,parent:Dictionary,jobs:Array,worker:Dictionary,dt:float,context_at:Callable,nav_for:Callable,path_for:Callable)->bool:
 Aside.breathe()
 if int(worker.c)==int(parent.c) and int(worker.r)==int(parent.r):return false
 for task:Dictionary in jobs:
  if BuilderSim.site_key(task.ctx,int(task.index),task.has("owner"))!=str(worker.get("materialJob","")):continue
  var job:Dictionary=task.building
  if job.get("floodDelayed",false) or float(job.get("materialsRemaining",0))<=0. or task.has("owner") and not task.owner.has("wallUpgradeV184"):return false
  worker.status="Taking material to the building site"
  if not travel(state,worker,task.ctx,dt,context_at,nav_for,path_for,Nav.door(job)):return true
  var nav:LocalNavigation=nav_for.call(task.ctx,worker)
  if nav.move(worker,Nav.door(job),dt,3.,true):
   job.materialsRemaining=maxf(0.,float(job.materialsRemaining)-float(worker.materialLoad))
   worker.materialLoad=0.;worker.carried=0.;worker.erase("laidOffWait")
  return true
 return false

static func return_load(state:Dictionary,parent:Dictionary,hall:Dictionary,worker:Dictionary,dt:float,context_at:Callable,nav_for:Callable,path_for:Callable)->void:
 Aside.breathe()
 worker.status=TranslationServer.translate("Returning a blocked delivery")
 if not travel(state,worker,parent,dt,context_at,nav_for,path_for,Nav.door(hall),hall):return
 var nav:LocalNavigation=nav_for.call(parent,worker)
 var bay:Variant=nav.loading_bay(hall,worker)
 if bay==null or not nav.move(worker,bay,dt,3.,true):return
 # Like masonry returns, the load has not yet reduced materialsRemaining.
 worker.materialLoad=0.;worker.carried=0.;worker.materialDepot=null;worker.materialJob=null;worker.job=null
 worker.erase("recallLoad")
 worker.erase("deliveryWait")
 worker.erase("laidOffWait")

static func tick(state: Dictionary,parent: Dictionary,dt: float,context_at: Callable,nav_for: Callable,path_for: Callable,flood_wait:Callable=Callable()) -> Dictionary:
 Aside.breathe()
 dt=Shifts.construction_time(parent,float(state.get("time",0)),dt)
 if dt<=0:return {}
 var contexts:=District.contexts(parent);var jobs:=[]
 for ctx in contexts:
  for i in ctx.economy.buildings.size():
   var building:Dictionary=ctx.economy.buildings[i]
   if not building.get("ready",false):building.assigned=0.0;building.efficiency=0.0;building.workThisTick=0.0
   if building.get("wallUpgradeV184") is Dictionary and not building.get("virtual",false) and float(building.get("hp",0))>0:
    var upgrade:Dictionary=building.wallUpgradeV184;upgrade.assigned=0.0;upgrade.efficiency=0.0;upgrade.workThisTick=0.0
    jobs.append({"ctx":ctx,"building":upgrade,"owner":building,"index":i})
   elif not building.get("ready",false) and not building.get("virtual",false) and not building.get("disabled",false) and float(building.get("hp",0))>0 and float(building.get("workerLimit",1))!=0:jobs.append({"ctx":ctx,"building":building,"index":i})
 if not parent.has("builderAgents"):parent.builderAgents=[]
 var assigned:=maxf(0.0,float(parent.get("buildersAssigned",0)));var count:=ceili(assigned)
 var hall:Dictionary={}
 for b in parent.economy.buildings:
  if b.type=="hall" and not b.get("virtual",false) and b.get("ready",false):hall=b;break
 if hall.is_empty():count=0
 while parent.builderAgents.size()<count:
  var i:int=parent.builderAgents.size();var probe:Dictionary={"workerKey":"builder:%s:%s" % [parent.id,i]};var nav:Variant=nav_for.call(parent,probe);var initial:Variant=nav.nearest(Nav.door(hall))
  if initial==null:break
  parent.builderAgents.append({"x":initial.x,"z":initial.z,"c":parent.c,"r":parent.r,"team":parent.team,"kind":"builder","workerKey":probe.workerKey,"working":false,"moving":false,"visible":true})
 if float(state.get("time",0))>=float(parent.get("nextLocalCrewCheck",0)) and parent.get("masonrySupplyWork",false):
  parent.nextLocalCrewCheck=float(state.get("time",0))+30.
  local_masonry_shift(parent,jobs,count)
 var completed:=[]
 keep_far_crews(parent,parent.builderAgents,count)
 jobs=defer_blocked(parent,jobs,float(state.get("time",0)),dt)
 var available:=BuilderSim.unladen_materials(parent,jobs,parent.builderAgents,parent.builderAgents.size())
 var assignments:=schedule(parent,jobs,parent.builderAgents,count,flood_wait,path_for,available)
 for i in parent.builderAgents.size():
  var worker:Dictionary=parent.builderAgents[i];worker.team=parent.team;worker.moving=false;worker.working=false;worker.action=null;worker.visible=true
  var share:=clampf(assigned-i,0,1) if i<count else 0.
  if share>0:worker.erase("laidOffWait")
  if worker.get("recallLoad",false):
   if not hall.is_empty():return_load(state,parent,hall,worker,dt,context_at,nav_for,path_for)
   else:worker.status="Waiting to resume hauling"
   attach(parent,worker,context_at)
   continue
  if share<=0 or jobs.is_empty():
   if jobs.is_empty():worker.materialLoad=0.0;worker.carried=0.0
   elif float(worker.get("materialLoad",0))>0.:
    if deliver_on(state,parent,jobs,worker,dt,context_at,nav_for,path_for):
     attach(parent,worker,context_at);continue
    # A short gap in the allocation keeps the load. A builder who is not
    # needed any more takes it back so the material can be used elsewhere.
    worker.laidOffWait=float(worker.get("laidOffWait",0))+dt
    if worker.laidOffWait<LAID_OFF_RETURN or hall.is_empty():worker.status="Waiting to resume hauling"
    else:
     return_load(state,parent,hall,worker,dt,context_at,nav_for,path_for)
     worker.status="Returning unused materials"
    attach(parent,worker,context_at);continue
   if hall.is_empty():worker.visible=false;attach(parent,worker,context_at);continue
   if not jobs.is_empty() and worker.get("job")!=null and (int(worker.c)!=int(parent.c) or int(worker.r)!=int(parent.r)):
    worker.laidOffWait=float(worker.get("laidOffWait",0))+dt
    if worker.laidOffWait<LAID_OFF_RETURN:worker.status="Waiting for the next building job";attach(parent,worker,context_at);continue
    worker.job=null
   worker.status="Returning to the town centre"
   if travel(state,worker,parent,dt,context_at,nav_for,path_for,Nav.door(hall),hall):
    var idle_nav:Variant=nav_for.call(parent,worker)
    var idle_bay:Variant=idle_nav.loading_bay(hall,worker)
    if idle_bay!=null and idle_nav.move(worker,idle_bay,dt,3.0,true):worker.status="Waiting for the next building job";worker.visible=i<count
   attach(parent,worker,context_at);continue
  if return_masonry_cart(parent,worker,dt,nav_for):
   attach(parent,worker,context_at);continue
  if int(assignments[i])<0:
   if worker.get("starterHomeReserveV1",false):
    worker.status="Returning to the local building shift"
    if travel(state,worker,parent,dt,context_at,nav_for,path_for,Nav.door(hall),hall):
     var local_nav:LocalNavigation=nav_for.call(parent,worker)
     var idle:Variant=local_nav.loading_bay(hall,worker)
     if idle!=null:local_nav.move(worker,idle,dt,3.0,true)
   else:worker.status=HIGH_WATER_WAIT
   attach(parent,worker,context_at);continue
  var task:Dictionary=jobs[assignments[i]];var ctx:Dictionary=task.ctx;var job:Dictionary=task.building
  if job.get("ready",false) or (task.has("owner") and not task.owner.has("wallUpgradeV184")):continue
  # Dedicated supply runs move faster between districts. Local movement,
  # cargo limits, road bonuses and actual construction labour stay unchanged.
  var village_run:bool=maxi(absi(ctx.c-parent.c),absi(ctx.r-parent.r))>=2 and (job.type=="house" or ctx.get("villageWork",false))
  job.assigned=float(job.assigned)+share;job.efficiency=float(job.efficiency)+share
  attach(parent,worker,context_at)
  if float(job.get("materialsRemaining",0))>0:
   if worker.get("materialJob")!=worker.job:worker.materialJob=worker.job;worker.materialLoad=0.0;worker.carried=0.0;worker.materialDepot=null
   if float(worker.get("materialLoad",0))<=0:
    if float(available[worker.job])<=0.:
     worker.status=TranslationServer.translate("Materials in transit")
     continue
    var depot:Variant=find_depot(contexts,ctx,worker,path_for,int(state.get("crossingRevision",0)),int(state.get("terrainRevision",0)),nav_for,job)
    if depot==null:worker.status="No reachable store";continue
    worker.status="Going to the material store"
    if not travel(state,worker,depot.ctx,dt,context_at,nav_for,path_for,Nav.door(depot.building),depot.building,village_run):attach(parent,worker,context_at);continue
    var nav:Variant=nav_for.call(depot.ctx,worker)
    var bay:Variant=nav.loading_bay(depot.building,worker)
    if bay!=null and nav.move(worker,bay,dt,3.0,true):
     # Consolidate small consignments on inter-district hauls. Materials
     # remain reserved for this exact job until the cart arrives.
     BuilderSim.load_cart(worker,worker.job,available,36. if not is_same(depot.ctx,ctx) else 24.)
    continue
   worker.status="Taking material to the building site"
   if not travel(state,worker,ctx,dt,context_at,nav_for,path_for,Nav.door(job),{},village_run):attach(parent,worker,context_at);continue
   var nav:Variant=nav_for.call(ctx,worker)
   if nav.move(worker,Nav.door(job),dt,3.0,true):
    BuilderSim.record_masonry_work(parent,job,task.get("owner",{}),float(state.get("time",0)))
    job.materialsRemaining=maxf(0,float(job.materialsRemaining)-float(worker.materialLoad));worker.materialLoad=0.0;worker.carried=0.0
   continue
  if not travel(state,worker,ctx,dt,context_at,nav_for,path_for,Nav.door(job),{},village_run):attach(parent,worker,context_at);continue
  var nav:Variant=nav_for.call(ctx,worker)
  if not nav.move(worker,BuilderSim.work_spot(job,worker,nav),dt,3.0,true):worker.status="Going to the building site";continue
  worker.status="Building";worker.working=true;worker.action="build";worker.builderArrived=true
  worker.heading=atan2(float(job.x)-float(worker.x),float(job.z)-float(worker.z))
  var age:=clampi(int(state.ages[parent.team]),0,6);var strength:float=[1.0,1.2,1.4,1.7,1.95,2.25,2.6][age]
  var rate:=Shifts.RECIPE_RATE if parent.get("residentLife",{}).has("workPhases") else 1.
  var work:=dt*share*rate*Bonuses.national(state,int(parent.team))*strength*preload("res://scripts/extra_hands.gd").speed(job)
  work*=ResearchEffects.building_rate(state.research[parent.team].known,job)
  if work>0.:BuilderSim.record_masonry_work(parent,job,task.get("owner",{}),float(state.get("time",0)))
  job.workThisTick=float(job.workThisTick)+work;job.progress=float(job.get("progress",0))+work
  if task.has("owner"):
   if job.progress+0.00000001>=float(job.total):
    Operations.finish_wall_upgrade(task.owner);ctx.world.revision=int(ctx.world.get("revision",0))+1;completed.append(task)
  else:
   var definition:Dictionary=Econ.DATA.data.buildings[job.type]
   if job.progress+0.00000001>=float(job.get("buildTimeV1757",definition.time))*Econ.tempo_factor(state):
    job.ready=true;job.status="Finished";parent.economy.realms[parent.team].log.append({"time":floori(parent.economy.time),"text":"Finished: "+str(definition.name)});completed.append(task)
  attach(parent,worker,context_at)
 return {"district_completed":completed} if not completed.is_empty() else {}

static func depot_route(origin:Dictionary,destination:Dictionary,team:int,path_for:Callable)->bool:
 return (int(origin.c)==int(destination.c) and int(origin.r)==int(destination.r)) or path_for.call(origin,destination,team)!=null

static func local_depot_access(ctx:Dictionary,depot:Dictionary,target:Dictionary,job:Dictionary,worker:Dictionary,nav_for:Callable)->bool:
 Aside.breathe()
 if not nav_for.is_valid():return true
 var at_worker:bool=int(worker.c)==int(ctx.c) and int(worker.r)==int(ctx.r)
 var at_site:bool=not job.is_empty() and int(target.c)==int(ctx.c) and int(target.r)==int(ctx.r)
 if not at_worker and not at_site:return true
 var nav:LocalNavigation=nav_for.call(ctx,worker)
 var entrance:Variant=nav.loading_bay(depot,worker if at_worker else Nav.door(job))
 if entrance==null:return false
 if at_worker:
  var start:Variant=nav.nearest(worker)
  if start==null or not nav.reachable(start,entrance):return false
 if at_site:
  var end:Variant=nav.nearest(Nav.door(job))
  if end==null or not nav.reachable(entrance,end):return false
 return true

static func find_depot(contexts: Array,target: Dictionary,worker: Dictionary,path_for: Callable,crossing:=0,terrain:=0,nav_for:=Callable(),job:Dictionary={}) -> Variant:
 Aside.breathe()
 var saved:Variant=worker.get("materialDepot")
 if saved is Dictionary:
  for ctx in contexts:
   if int(ctx.c)!=int(saved.get("c",-1)) or int(ctx.r)!=int(saved.get("r",-1)):continue
   var index:=int(saved.get("index",-1))
   if index<0 or index>=ctx.economy.buildings.size():break
   var candidate:Dictionary=ctx.economy.buildings[index]
   if not candidate.get("virtual",false) and candidate.get("ready",false) and float(candidate.get("hp",0))>0 and candidate.type in ["hall","warehouse"]:
    if not local_depot_access(ctx,candidate,target,job,worker,nav_for):break
    if int(saved.get("crossing",-1))==crossing and int(saved.get("terrain",-1))==terrain:return {"ctx":ctx,"building":candidate}
    if depot_route(worker,ctx,int(worker.team),path_for) and depot_route(ctx,target,int(worker.team),path_for):
     saved.crossing=crossing;saved.terrain=terrain;return {"ctx":ctx,"building":candidate}
   break
 var best:Variant=null;var score:=INF
 for ctx in contexts:
  if not depot_route(worker,ctx,int(worker.team),path_for) or not depot_route(ctx,target,int(worker.team),path_for):continue
  for building in ctx.economy.buildings:
   if building.get("virtual",false) or not building.get("ready",false) or float(building.get("hp",0))<=0 or building.type not in ["hall","warehouse"]:continue
   if not local_depot_access(ctx,building,target,job,worker,nav_for):continue
   var d:float=(absf(float(ctx.c)-float(worker.c))+absf(float(ctx.r)-float(worker.r))+absf(float(ctx.c)-float(target.c))+absf(float(ctx.r)-float(target.r)))*2
   if d<score or (d==score and building.type=="warehouse" and best!=null and best.building.type!="warehouse"):score=d;best={"ctx":ctx,"building":building}
 if best!=null:worker.materialDepot={"c":best.ctx.c,"r":best.ctx.r,"index":best.ctx.economy.buildings.find(best.building),"crossing":crossing,"terrain":terrain}
 return best
