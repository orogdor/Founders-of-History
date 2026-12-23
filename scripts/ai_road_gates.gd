extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const District=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Wall=preload("res://scripts/wall_draw.gd")
const TRAFFIC_BUCKET := 16.0
const WALL_TRAFFIC_RADIUS := 12.0

# roadCrossesWallV177: strong traffic must span or approach the wall.
static func road_crosses(wall: Dictionary,roads: Array) -> bool:
 Aside.breathe()
 var angle:=float(wall.get("wallAngleV175",PI/2 if wall.get("wallAxis",false) else 0));var c:=cos(angle);var s:=sin(angle)
 var left:=false;var right:=false;var near_left:=false;var near_right:=false;var far_left:=false;var far_right:=false
 for p in roads:
  if float(p.strength)<13:continue
  var dx:=float(p.x)-float(wall.x);var dz:=float(p.z)-float(wall.z);var along:=dx*c-dz*s;var across:=dx*s+dz*c
  if absf(along)>3.5 or absf(across)<2.5 or absf(across)>11:continue
  if across<0:left=true;near_left=near_left or absf(across)<=5;far_left=far_left or absf(across)>=7
  else:right=true;near_right=near_right or across<=5;far_right=far_right or across>=7
  if (left and right) or (near_left and far_left) or (near_right and far_right):return true
 return false

static func traffic(state: Dictionary,city: Dictionary,runtime_for: Callable,minimum_strength:=4.0) -> Array:
 Aside.breathe()
 var result:=[];var contexts:=District.contexts(city)
 for ctx in contexts:
  var heat: Dictionary=ctx.world.get("heat",{})
  if not heat.values().any(func(strength):return float(strength)>=minimum_strength):continue
  var nav:LocalNavigation=runtime_for.call(ctx).nav;nav.trail_time=float(state.time)
  for key in nav.heat:
   if float(nav.heat[key])<minimum_strength:continue
   var idx:=int(key)
   if idx<0 or idx>=nav.mask.size():continue
   var strength:=nav.road_strength(idx)
   if strength<minimum_strength:continue
   var p:=nav.point(idx)
   result.append({"x":float(p.x)+(int(ctx.c)-int(city.c))*225.0,"z":float(p.z)+(int(ctx.r)-int(city.r))*195.0,"strength":strength})
 var center:=Grid.center(int(city.c),int(city.r))
 for edge in Roads.visual_network(state,{},true):
  var nearby:=false
  for ctx in contexts:
   for endpoint in [edge.a,edge.b]:
    if absi(endpoint.x-int(ctx.c))<=1 and absi(endpoint.y-int(ctx.r))<=1:nearby=true;break
   if nearby:break
  if not nearby:continue
  for i in range(1,edge.points.size()):
   var a:Vector2=edge.points[i-1];var b:Vector2=edge.points[i];var aa:=(a-center)*Vector2(4.5,3.9);var bb:=(b-center)*Vector2(4.5,3.9)
   var n:=maxi(1,ceili(aa.distance_to(bb)/2.0))
   for j in range(n+1):
    var p:=aa.lerp(bb,float(j)/n);result.append({"x":p.x,"z":p.y,"strength":maxi(13,int(edge.level)*25),"worldRoad":true})
 return result

static func traffic_buckets(roads: Array) -> Dictionary:
 var bins := {}
 for road in roads:
  var key := Vector2i(floori(road.x/TRAFFIC_BUCKET),floori(road.z/TRAFFIC_BUCKET))
  if not bins.has(key):bins[key]=[]
  bins[key].append(road)
 return bins

static func nearby_traffic(bins: Dictionary,wall: Dictionary) -> Array:
 var near := []
 var first := Vector2i(floori((wall.x-WALL_TRAFFIC_RADIUS)/TRAFFIC_BUCKET),floori((wall.z-WALL_TRAFFIC_RADIUS)/TRAFFIC_BUCKET))
 var last := Vector2i(floori((wall.x+WALL_TRAFFIC_RADIUS)/TRAFFIC_BUCKET),floori((wall.z+WALL_TRAFFIC_RADIUS)/TRAFFIC_BUCKET))
 for z in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):near.append_array(bins.get(Vector2i(x,z),[]))
 return near

# The centre is still a wall. Check bare terrain there and actual walkable lanes on both sides.
static func open_approaches(nav:LocalNavigation,wall:Dictionary)->bool:
 Aside.breathe()
 var normal:=Vector2(sin(Wall.Profile.angle(wall)),cos(Wall.Profile.angle(wall)))
 var center:=Vector2(wall.x,wall.z)
 for side:float in [-1.,1.]:
  var near:=center+normal*side*4.
  var far:=center+normal*side*7.
  if not nav.clear_line({"x":near.x,"z":near.y},{"x":far.x,"z":far.y}):return false
  for step in range(5):
   var p:=center+normal*side*step
   var cell:=nav.index(p.x,p.y)
   if cell<0 or nav.base[cell]==0:return false
 return true

# Fit the gate against the standing curtain. Builders deliver and assemble
# the new gate on the town side before they take down the middle panel.
static func prepare_gate_upgrade(wall:Dictionary,gate:Dictionary,age:int,tempo:float)->Array:
 Aside.breathe()
 var flanks:=gate_flanks(wall)
 var span:=Wall.Profile.span(wall)
 for flank:Dictionary in flanks:flank.hp=float(wall.hp)*float(flank.palisadeSpanV167)/span
 if not flanks.is_empty():
  wall.palisadeSpanV167=7.
  var ends:=Wall.end_points(wall)
  wall.from=Wall.as_point(ends[0]);wall.to=Wall.as_point(ends[1])
  wall.hp=float(wall.hp)*7./span
 gate.targetType=gate.type
 gate.type=wall.type
 gate.targetEra=age
 gate.targetTier=0
 gate.total=float(Economy.DATA.data.buildings[gate.targetType].time)*tempo
 gate.roadGateConversion=true
 wall.wallUpgradeV184=gate
 return flanks

# Keep the paid masonry on either side, with the original material and finish.
static func gate_flanks(wall:Dictionary)->Array:
 Aside.breathe()
 var flanks:Array=[]
 var half:=Wall.Profile.span(wall)*.5
 if half<=4.:return flanks
 var axis:=Vector2(cos(Wall.Profile.angle(wall)),-sin(Wall.Profile.angle(wall)))
 var center:=Vector2(wall.x,wall.z)
 for side:float in [-1.,1.]:
  var start:=center+axis*side*3.5
  var finish:=center+axis*side*half
  var part:=wall.duplicate(true)
  var middle:=start.lerp(finish,.5)
  part.x=middle.x;part.z=middle.y;part.palisadeSpanV167=start.distance_to(finish)
  part.from=Wall.as_point(finish if side<0 else start)
  part.to=Wall.as_point(start if side<0 else finish)
  part.drawnWallV175=true
  flanks.append(part)
 return flanks

static func tick(state: Dictionary,city: Dictionary,runtime_for: Callable,rule: Callable) -> bool:
 Aside.breathe()
 if float(state.time)<float(city.get("nextRoadGateV177",0)):return false
 city.nextRoadGateV177=float(state.time)+24
 var contexts:=District.contexts(city);var has_wall:=false
 for ctx in contexts:
  for b in ctx.economy.buildings:
   if b.type in ["palisade","stonewall","reinforced_wall"] and b.get("ready",false) and float(b.get("hp",0))>0:has_wall=true;break
  if has_wall:break
 if not has_wall:return false
 var roads:=traffic_buckets(traffic(state,city,runtime_for,13.0))
 if roads.is_empty():return false
 var gates:=[]
 for ctx in contexts:
  for b in ctx.economy.buildings:
   if (b.type in ["woodgate","gatehouse"] or (b.get("wallUpgradeV184") is Dictionary and b.wallUpgradeV184.get("roadGateConversion",false))) and float(b.get("hp",0))>0:gates.append(Vector2(float(b.x)+(int(ctx.c)-int(city.c))*225.0,float(b.z)+(int(ctx.r)-int(city.r))*195.0))
 for ctx in contexts:
  for wall in ctx.economy.buildings:
   if wall.type not in ["palisade","stonewall","reinforced_wall"] or not wall.get("ready",false) or wall.get("disabled",false) or float(wall.get("hp",0))<=0:continue
   var shifted:Dictionary=wall.duplicate();shifted.x=float(wall.x)+(int(ctx.c)-int(city.c))*225.0;shifted.z=float(wall.z)+(int(ctx.r)-int(city.r))*195.0
   if not road_crosses(shifted,nearby_traffic(roads,shifted)):continue
   var close:=false
   for gate in gates:
    if gate.distance_to(Vector2(shifted.x,shifted.z))<22:close=true;break
   if close:continue
   var guarded:=false
   for unit in state.get("units",[]):
    var g:Variant=unit.get("garrison")
    if g is Dictionary and int(g.get("c",-1))==int(ctx.c) and int(g.get("r",-1))==int(ctx.r) and Vector2(float(g.get("x",INF)),float(g.get("z",INF))).distance_to(Vector2(wall.x,wall.z))<0.1:guarded=true;break
   if guarded or wall.get("wallUpgradeV184") is Dictionary:continue
   var type:="woodgate" if wall.type=="palisade" else "gatehouse"
   if not str(rule.call(ctx,type)).is_empty():continue
   var stock:Dictionary=city.economy.realms[int(city.team)].resources;var cost:Dictionary=Economy.DATA.data.buildings[type].cost
   if not Economy.can_afford(stock,cost) or float(stock.get("wood",0))<float(cost.get("wood",0))+7:continue
   var nav:LocalNavigation=runtime_for.call(ctx).nav
   if not open_approaches(nav,wall):continue
   var hp:float=wall.hp;wall.hp=0
   var economy:=District.build_economy(city,ctx);var passable=func(x,z,_team):var index:=nav.index(x,z);return index>=0 and nav.base[index]!=0
   var result:=Economy.place_building(economy,int(city.team),type,Vector2(wall.x,wall.z),passable,Callable(),true)
   if result.has("error"):wall.hp=hp;continue
   var building:Dictionary=result.building;building.wallAxis=wall.get("wallAxis",false);building.wallAngleV175=Wall.Profile.angle(wall);building.historicPalisadeV166=true;building.plannedDefense=true
   wall.hp=hp
   Wall.align_planned_structure(building,District.physical_buildings(city,ctx))
   for part:Dictionary in prepare_gate_upgrade(wall,building,int(state.ages[int(city.team)]),Economy.tempo_factor(state)):
    ctx.economy.buildings.append(part)
   var slot:Dictionary={"type":type,"x":shifted.x,"z":shifted.z,"wallAxis":building.wallAxis,"wallAngleV175":building.wallAngleV175,"plannedDefense":true}
   for key in ["stoneDefensePlanV166","defensePlanV139"]:
    var plan:Variant=city.get(key)
    if not plan is Dictionary:continue
    for i in plan.get("slots",[]).size():
     var old:Dictionary=plan.slots[i]
     if old.type in Wall.Profile.WALLS and Vector2(old.x,old.z).distance_to(Vector2(shifted.x,shifted.z))<1:
      plan.slots[i]=slot
      var planned_flanks:=gate_flanks(old)
      if planned_flanks.size()==2:
       plan.slots.insert(i+1,planned_flanks[1])
       plan.slots.insert(i,planned_flanks[0])
      if not plan.has("gates"):plan.gates=[]
      plan.gates.append(slot);plan.gateOpenings=plan.gates.size();break
   city.aiRoadGateV177={"at":state.time,"x":slot.x,"z":slot.z,"type":type}
   Builder.clear_footprint(ctx.world,building);nav.rebuild(ctx.economy.buildings,ctx.world.resources)
   return true
 return false
