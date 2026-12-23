extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const SPACING:=7.0
const MAX_SEGMENTS:=10
const MIN_LENGTH:=3.0
const JOINT_OVERLAP:=0.52

static func point(p: Dictionary) -> Vector2:
 return Vector2(float(p.x),float(p.z))

static func as_point(p: Vector2) -> Dictionary:
 return {"x":p.x,"z":p.y}

static func face_interior(wall: Dictionary,hall: Vector2,reverse: bool) -> void:
 Aside.breathe()
 var angle:=Profile.angle(wall)
 var inward:=Vector2(sin(angle),cos(angle))
 var side:=inward.dot(hall-point(wall))
 var points_away:=side < -0.001
 if absf(side)<=0.001:
  points_away=inward.y < -0.001 or (absf(inward.y)<=0.001 and inward.x<0.0)
 if points_away==reverse:return
 wall.wallAngleV175=fposmod(angle+PI,TAU)
 if wall.has("buildingRotationV228"):wall.buildingRotationV228=wall.wallAngleV175
 if wall.has("from") and wall.has("to"):
  var first:Dictionary=wall.from
  wall.from=wall.to
  wall.to=first

# The wall runs along local X and the inhabited side is local +Z.
static func align_planned_structure(b:Dictionary,neighbors:Array) -> void:
 Aside.breathe()
 if b.type not in Profile.TOWERS and b.type not in Profile.GATES:return
 if b.has("buildingRotationV228"):return
 var at:=point(b)
 var hall:Variant=null
 var best:=INF
 var nearby:Array[Vector2]=[]
 var find_tangent:bool=b.type in Profile.TOWERS and not b.has("wallAngleV175")
 for other:Dictionary in neighbors:
  if other.get("virtual",false) or float(other.get("hp",1))<=0 or other.get("team",b.get("team",0))!=b.get("team",0):continue
  if other.type=="hall":hall=point(other)
  if not find_tangent or other.type not in Profile.WALLS:continue
  var ends:=end_points(other)
  var distance:=at.distance_to(Geometry2D.get_closest_point_to_segment(at,ends[0],ends[1]))
  if distance>Profile.tower_radius(b)+1.0:continue
  best=minf(best,distance);nearby.append(Vector2(distance,Profile.angle(other)))
 if find_tangent:
  var normal:=Vector2.ZERO
  var inward:Vector2=hall-at if hall!=null else Vector2.ZERO
  for wall:Vector2 in nearby:
   if wall.x>best+.5:continue
   var side:=Vector2(sin(wall.y),cos(wall.y))
   var guide:=inward if inward.length_squared()>.001 else normal
   normal+=-side if side.dot(guide)<0. else side
  if normal.length_squared()<.001:normal=inward
  if normal.length_squared()>.001:b.wallAngleV175=atan2(normal.x,normal.y)
 if hall!=null:face_interior(b,hall,false)

static func clean(points: Array) -> Array:
 var result:=[]
 for p in points:
  if not p is Dictionary or not p.has("x") or not p.has("z") or not is_finite(float(p.x)) or not is_finite(float(p.z)):continue
  var q:=point(p)
  if result.is_empty() or q.distance_to(result.back())>=0.7:result.append(q)
 return result

static func smooth(points: Array,shape: String="straight") -> Array:
 Aside.breathe()
 var path:=clean(points)
 if path.size()<2:return path
 if shape!="curved":return [path.front(),path.back()]
 for pass_index in 2:
  var next:=[path.front()]
  for i in range(1,path.size()):
   var a:Vector2=path[i-1];var b:Vector2=path[i];next.append(a.lerp(b,0.25));next.append(a.lerp(b,0.75))
  next.append(path.back());path=next
 return path

static func clip_shore(curve: Array,passable: Callable) -> Dictionary:
 Aside.breathe()
 if curve.size()<2:return {"curve":curve}
 var samples:=[curve.front()]
 for i in range(1,curve.size()):
  var a:Vector2=curve[i-1];var b:Vector2=curve[i];var n:=maxi(1,ceili(a.distance_to(b)/0.2))
  for j in range(1,n+1):samples.append(a.lerp(b,float(j)/n))
 var dry:=[];var first:=-1;var last:=-1
 for i in samples.size():
  var p:Vector2=samples[i];var ok:bool=passable.call(p.x,p.y);dry.append(ok)
  if ok:
   if first<0:first=i
   last=i
 if first<0:return {"error":"A wall needs dry land.","curve":[]}
 for i in range(first,last+1):
  if not dry[i]:return {"error":"A wall cannot cross the sea or impassable mountains. End the wall at the edge of the terrain.","curve":[]}
 var result:=samples.slice(first,last+1)
 if first>0:result.push_front(boundary(samples[first],samples[first-1],passable))
 if last+1<samples.size():result.append(boundary(samples[last],samples[last+1],passable))
 return {"curve":result,"terrainEndsV1758":{"start":first>0,"end":last+1<samples.size()}}

static func boundary(land: Vector2,blocked: Vector2,passable: Callable) -> Vector2:
 for i in 8:
  var p:=land.lerp(blocked,0.5)
  if passable.call(p.x,p.y):land=p
  else:blocked=p
 return land

static func plan(points: Array,shape: String="straight",max_segments:=MAX_SEGMENTS,passable: Callable=Callable()) -> Dictionary:
 Aside.breathe()
 var curve:=smooth(points,shape)
 if passable.is_valid():
  var clipped:=clip_shore(curve,passable)
  if clipped.has("error"):clipped.segments=[];return clipped
  curve=clipped.curve
 if curve.size()<2:return {"error":"Drag at least two points for the wall.","segments":[],"curve":curve}
 var length:=0.0
 for i in range(1,curve.size()):length+=curve[i-1].distance_to(curve[i])
 if length<MIN_LENGTH:return {"error":"The wall must be at least 3 metres long.","segments":[],"curve":curve}
 var count:=maxi(1,ceili(length/SPACING))
 if count>max_segments:return {"error":"Wall too long: at most %d sections at a time." % max_segments,"segments":[],"curve":curve,"length":length,"count":count}
 var sampled:=[curve.front()];var interval:=length/count;var target:=interval;var travelled:=0.0
 for i in range(1,curve.size()):
  var a:Vector2=curve[i-1];var b:Vector2=curve[i];var l:=a.distance_to(b)
  if l<0.0000001:continue
  while target<travelled+l-0.0000001:sampled.append(a.lerp(b,(target-travelled)/l));target+=interval
  travelled+=l
 sampled.append(curve.back());var segments:=[]
 for i in range(1,sampled.size()):
  var a:Vector2=sampled[i-1];var b:Vector2=sampled[i];var span:=a.distance_to(b)
  if span<0.1:continue
  segments.append({"x":(a.x+b.x)/2,"z":(a.y+b.y)/2,"wallAngleV175":-atan2(b.y-a.y,b.x-a.x),"palisadeSpanV167":span+JOINT_OVERLAP,"wallAxis":1 if absf(b.y-a.y)>absf(b.x-a.x) else 0,"drawnWallV175":true,"from":as_point(a),"to":as_point(b)})
 if segments.is_empty():return {"error":"The wall has no sections.","segments":[],"curve":curve}
 return {"shape":shape,"curve":curve,"sampled":sampled,"segments":segments,"length":length,"count":segments.size()}

static func terrain_error(wall: Dictionary,passable: Callable,height: Callable=Callable()) -> String:
 Aside.breathe()
 var span:=Profile.span(wall);var half:=span/2.0;var angle:=float(wall.get("wallAngleV175",NAN))
 if not is_finite(span) or span<2.4 or span>8 or not is_finite(angle):return "The wall piece's length or turning angle does not fit."
 if not passable.call(float(wall.x),float(wall.z)):return "The middle of the wall must be on dry, passable land."
 var c:=cos(angle);var s:=sin(angle);var depth:=2.35 if wall.type=="palisade" and int(wall.get("woodFortTierV1757",1))==2 else 1.1
 var levels:=[];var n:=ceili(span/0.2)
 for i in range(n+1):
  var along:float=(float(i)/n-0.5)*span;var end_distance:=half-absf(along)
  for across in [-depth,0.0,depth]:
   var x:float=wall.x+c*along+s*across;var z:float=wall.z-s*along+c*across
   if not passable.call(x,z):
    if end_distance>(0.8 if across==0 else depth+0.8):return "The wall would cross water or impassable mountains."
   elif height.is_valid():levels.append(float(height.call(x,z)))
 if not levels.is_empty() and float(levels.max())-float(levels.min())>1.8:return "The ground is too steep for a wall."
 return ""
static func snap_ends(points: Array,buildings: Array,range_:=4.0) -> Array:
 Aside.breathe()
 if points.size()<2:return points.duplicate(true)
 var result:=points.duplicate(true)
 for i in [0,result.size()-1]:
  var p:=point(result[i]);var other:=point(result[result.size()-1 if i==0 else 0]);var best:Variant=null;var best_score:=INF
  for building in buildings:
   if float(building.get("hp",0))<=0 or building.get("virtual",false) or building.type not in Profile.TYPES:continue
   if building.type in Profile.WALLS:
    for target: Vector2 in end_points(building):
     var d:=p.distance_to(target);var score:=d+target.distance_to(other)*.0001
     if d<=range_ and score<best_score:best_score=score;best=target
    continue
   var angle:=float(building.get("buildingRotationV228",building.get("wallAngleV175",PI/2 if building.get("wallAxis",false) else 0)));var c:=cos(angle);var s:=sin(angle)
   var dx:float=p.x-building.x;var dz:float=p.y-building.z;var x:=dx*c-dz*s;var z:=dx*s+dz*c
   var gate:bool=building.type in ["woodgate","gatehouse"];var half:=7.0 if gate and building.get("extendedPalisadeV166",false) else 3.5 if gate else Profile.tower_radius(building)-.1
   var candidates:=[Vector2(-half,0),Vector2(half,0)] if gate else [Vector2(-half,clampf(z,-half,half)),Vector2(half,clampf(z,-half,half)),Vector2(clampf(x,-half,half),-half),Vector2(clampf(x,-half,half),half)]
   var inside:=absf(x)<=half and absf(z)<=(2.0 if gate else half);var limit:=maxf(range_,half+0.5) if inside else range_
   for q in candidates:
    var target:=Vector2(building.x+q.x*c+q.y*s,building.z-q.x*s+q.y*c);var d:=p.distance_to(target);var score:=d+target.distance_to(other)*0.0001
    if d<=limit and score<best_score:best_score=score;best=target
  if best!=null:result[i]=as_point(best)
 return result

static func crosses_gate(wall: Dictionary,gate: Dictionary,clearance:=2.25) -> bool:
 if gate.is_empty() or gate.get("type","") not in ["woodgate","gatehouse"] or float(gate.get("hp",0))<=0:return false
 var span:=Profile.span(wall);var angle:=Profile.angle(wall);var samples:=maxi(12,ceili(span*5))
 for i in range(samples+1):
  var v:float=(float(i)/samples-0.5)*span;var x:float=wall.x+cos(angle)*v;var z:float=wall.z-sin(angle)*v
  var local:=Profile.local_point(Vector2(x,z),gate)
  if absf(local.x)<clearance and absf(local.y)<clearance:return true
 return false
static func wall_point_inside(p: Vector2,wall: Dictionary,pad:=0.0) -> bool:
 var angle:=Profile.angle(wall);var span:=Profile.span(wall);var depth:=Profile.depth(wall)
 var dx:=p.x-float(wall.x);var dz:=p.y-float(wall.z);var c:=cos(angle);var s:=sin(angle)
 return absf(dx*c-dz*s)<=span/2+pad and absf(dx*s+dz*c)<=depth+pad

static func tower_site(type: String,at: Vector2,buildings: Array,team: int) -> Dictionary:
 Aside.breathe()
 if type not in ["watchtower","stonetower"]:return {}
 var nearest: Dictionary={}
 var best:=2.8
 for wall in buildings:
  if wall.type not in ["palisade","stonewall","reinforced_wall"] or wall.get("team",-1)!=team or wall.get("virtual",false) or float(wall.get("hp",0))<=0:continue
  var ends:=end_points(wall)
  var p:=Geometry2D.get_closest_point_to_segment(at,ends[0],ends[1])
  var distance:=at.distance_to(p)
  if distance>=best:continue
  var axis:Vector2=ends[1]-ends[0]
  nearest={"point":p,"angle":-axis.angle()};best=distance
 return nearest

# Snap the gate jamb to the free end of a compatible curtain. The normal
# still points along the crossing, including when the curtain runs diagonally.
static func gate_site(type:String,at:Vector2,buildings:Array,team:int) -> Dictionary:
 Aside.breathe()
 if type not in Profile.GATES:return {}
 var best:=2.8
 var snap_site:Dictionary={}
 var tips:Array[Dictionary]=[]
 for wall:Dictionary in buildings:
  if wall.type not in Profile.WALLS or wall.get("virtual",false) or int(wall.get("team",-1))!=team or float(wall.get("hp",0))<=0:continue
  var ends:=end_points(wall)
  for i in 2:
   if at.distance_to(ends[i])>6.6:continue
   tips.append({"point":ends[i],"wall":wall})
   var along:Vector2=ends[1-i].direction_to(ends[i])
   var center:Vector2=ends[i]+along*3.5
   var distance:=at.distance_to(center)
   if distance>=best:continue
   best=distance;snap_site={"point":center,"angle":-along.angle()}
 # On bends the two wall tangents differ. Set both jambs on the actual ends.
 best=2.8
 for i in tips.size():
  var a:Vector2=tips[i].point
  for j in range(i+1,tips.size()):
   if is_same(tips[i].wall,tips[j].wall):continue
   var b:Vector2=tips[j].point
   if absf(a.distance_to(b)-7.)>1.35:continue
   var center:Vector2=(a+b)*.5;var distance:=at.distance_to(center)
   if distance>=best:continue
   var yaw:=-(b-a).angle()
   var gate:Dictionary={"type":type,"team":team,"x":center.x,"z":center.y,"wallAngleV175":yaw}
   if not gate_joins_flank(gate,tips[i].wall) or not gate_joins_flank(gate,tips[j].wall):continue
   best=distance;snap_site={"point":center,"angle":yaw}
 return snap_site

static func gate_joins_flank(gate:Dictionary,wall:Dictionary) -> bool:
 Aside.breathe()
 if gate.type not in Profile.GATES or wall.type not in Profile.WALLS or gate.get("team",-1)!=wall.get("team",-2):return false
 var ends:=end_points(wall)
 var half:=Profile.span(gate)*.5
 for i in 2:
  var tip:=Profile.local_point(ends[i],gate);var far:=Profile.local_point(ends[1-i],gate)
  if absf(absf(tip.x)-half)>.85 or absf(tip.y)>.85:continue
  var run:float=(far.x-tip.x)*signf(tip.x)
  if run>0. and absf(far.y-tip.y)<=run*.70:return true
 return false

static func shares_wall(tower: Dictionary,wall: Dictionary) -> bool:
 return tower.get("type","") in ["watchtower","stonetower"] and tower.get("team",-1)==wall.get("team",-2) and tower_joins(tower,wall)

static func tower_joins(tower: Dictionary,wall: Dictionary) -> bool:
 return tower_intersects_wall(tower,wall,Vector2.ONE*Profile.tower_radius(tower))

static func tower_intersects_wall(tower:Dictionary,wall:Dictionary,half:Vector2) -> bool:
 if wall.get("type","") not in Profile.WALLS:return false
 var angle:=Profile.angle(wall);var ta:=Profile.angle(tower)
 var u:=Vector2(cos(angle),-sin(angle));var v:=Vector2(sin(angle),cos(angle));var tu:=Vector2(cos(ta),-sin(ta));var tv:=Vector2(sin(ta),cos(ta))
 var delta:=point(tower)-point(wall)
 for axis:Vector2 in [u,v,tu,tv]:
  var radius:=Profile.span(wall)*.5*absf(axis.dot(u))+Profile.depth(wall)*absf(axis.dot(v))+half.x*absf(axis.dot(tu))+half.y*absf(axis.dot(tv))
  if absf(delta.dot(axis))>radius:return false
 return true

static func end_points(wall: Dictionary) -> Array:
 var angle:=float(wall.get("buildingRotationV228",wall.get("wallAngleV175",PI/2 if wall.get("wallAxis",false) else 0)))
 var half:=float(wall.get("palisadeSpanV167",14 if wall.get("extendedPalisadeV166",false) else 7))/2
 return [Vector2(float(wall.x)-cos(angle)*half,float(wall.z)+sin(angle)*half),Vector2(float(wall.x)+cos(angle)*half,float(wall.z)-sin(angle)*half)]

static func end_join(first: Dictionary,second: Dictionary) -> bool:
 Aside.breathe()
 if first.get("type","") in Profile.WALLS and second.get("type","") in Profile.WALLS and point(first).distance_to(point(second))<1.0:return false
 var a:=first;var b:=second;var gates:=["woodgate","gatehouse"];var towers:=["watchtower","stonetower"]
 if a.get("type","") in towers and b.get("drawnWallV175",false):a=second;b=first
 if a.get("drawnWallV175",false) and b.get("type","") in towers:
  var radius:=Profile.tower_radius(b);var inner:=radius-.65
  var ends:=end_points(a);var angle:=Profile.angle(b);var c:=cos(angle);var s:=sin(angle)
  for i in 2:
   var p:Vector2=ends[i]-Vector2(float(b.x),float(b.z));var o:Vector2=ends[1-i]-Vector2(float(b.x),float(b.z))
   var q:=Vector2(p.x*c-p.y*s,p.x*s+p.y*c);var other:=Vector2(o.x*c-o.y*s,o.x*s+o.y*c);var distance:=maxf(absf(q.x),absf(q.y))
   if distance<radius-1.15 or distance>radius+1.15 or maxf(absf(other.x),absf(other.y))<inner:continue
   var blocked:=false
   for j in range(1,20):
    var sample:=q.lerp(other,float(j)/20)
    if maxf(absf(sample.x),absf(sample.y))<inner:blocked=true;break
   if not blocked:return true
  return false
 if a.get("type","") in gates and b.get("drawnWallV175",false):a=second;b=first
 if a.get("type","") not in Profile.WALLS or b.get("type","") not in Profile.WALLS+gates:return false
 var angle:=float(b.get("buildingRotationV228",b.get("wallAngleV175",PI/2 if b.get("wallAxis",false) else 0)));var dx:=float(a.x)-float(b.x);var dz:=float(a.z)-float(b.z)
 if absf(dx*cos(angle)-dz*sin(angle))<float(b.get("palisadeSpanV167",7))/2-0.8 and absf(dx*sin(angle)+dz*cos(angle))<0.4:return false
 for p in end_points(a):
  for q in end_points(b):
   if p.distance_to(q)<=0.8:return true
 return false

static func visible_spans(wall: Dictionary,buildings: Array) -> Array:
 Aside.breathe()
 var ranges: Array=[Vector2(-Profile.span(wall)*.5-float(wall.get("cliffEmbedStartV179",0)),Profile.span(wall)*.5+float(wall.get("cliffEmbedEndV179",0)))]
 # Butt the last logs into the gatepost when a sampled curve ends a
 # fraction of a metre short. The central traffic lane stays open.
 if wall.type=="palisade":
  var ends:=end_points(wall)
  var axis:Vector2=(ends[1]-ends[0]).normalized()
  for gate:Dictionary in buildings:
   if gate.get("type","")!="woodgate" or gate.get("virtual",false) or not gate.get("ready",false) or float(gate.get("hp",0))<=0 or gate.get("team")!=wall.get("team"):continue
   if point(wall).distance_squared_to(point(gate))>225.:continue
   for side:float in [-1.,1.]:
    var jamb:=Profile.world_point(Vector2(side*Profile.span(gate)*.5,0),gate)
    for i in 2:
     var delta:Vector2=jamb-ends[i]
     if delta.length_squared()>.81:continue
     var reach:=delta.dot(axis)*(-1. if i==0 else 1.)+.10
     if reach<=0.:continue
     if i==0:ranges[0].x=minf(ranges[0].x,-Profile.span(wall)*.5-reach)
     else:ranges[0].y=maxf(ranges[0].y,Profile.span(wall)*.5+reach)
 for tower: Dictionary in buildings:
  if tower.get("type","") not in Profile.TOWERS or not tower.get("ready",false) or float(tower.get("hp",0))<=0 or tower.get("team",-1)!=wall.get("team",-2) or not tower_joins(tower,wall):continue
  # Slab intersection with the actual tower footprint, in tower coordinates.
  var ends:=end_points(wall);var a:=Profile.local_point(ends[0],tower);var d:=Profile.local_point(ends[1],tower)-a
  var enter:=0.0;var leave:=1.0;var intersects:=true
  for axis in 2:
   var extent:=Profile.tower_radius(tower)
   if absf(d[axis])<.00001:
    if absf(a[axis])>extent:intersects=false;break
   else:
    var t1:=(-extent-a[axis])/d[axis];var t2:=(extent-a[axis])/d[axis]
    enter=maxf(enter,minf(t1,t2));leave=minf(leave,maxf(t1,t2))
  if not intersects or leave<=enter:continue
  var cut:=Vector2((enter-.5)*Profile.span(wall),(leave-.5)*Profile.span(wall));var next:=[]
  for interval: Vector2 in ranges:
   if cut.y<=interval.x or cut.x>=interval.y:next.append(interval);continue
   if cut.x>interval.x+.05:next.append(Vector2(interval.x,cut.x))
   if cut.y<interval.y-.05:next.append(Vector2(cut.y,interval.y))
  ranges=next
 return ranges

# Fixed wall projections for checking many candidate parcels in one survey.
static func overlap_axes(wall:Dictionary,pad:=0.0)->Array:
 var a:=Profile.angle(wall);var u:=Vector2(cos(a),-sin(a));var v:=Vector2(sin(a),cos(a))
 var along:=Profile.span(wall)*.5+pad;var across:=Profile.depth(wall)+pad
 var axes:Array[Vector2]=[Vector2.RIGHT,Vector2.DOWN,u,v]
 var radii:=PackedFloat64Array()
 for axis:Vector2 in axes:radii.append(along*absf(axis.dot(u))+across*absf(axis.dot(v)))
 return [point(wall),axes,radii]

static func overlaps_prepared_box(record:Array,at:Vector2,half:Vector2)->bool:
 var offset:Vector2=at-record[0]
 var axes:Array[Vector2]=record[1]
 var radii:PackedFloat64Array=record[2]
 for i in axes.size():
  var axis:=axes[i]
  var radius:=radii[i]+half.x*absf(axis.x)+half.y*absf(axis.y)
  if absf(offset.dot(axis))>=radius:return false
 return true

static func overlaps_box(wall: Dictionary,at: Vector2,half: Vector2,pad:=0.0) -> bool:
 # SAT between a rotated wall rectangle and an existing clearance AABB.
 var a:=Profile.angle(wall);var u:=Vector2(cos(a),-sin(a));var v:=Vector2(sin(a),cos(a))
 var d:=at-point(wall);var along:=Profile.span(wall)*.5+pad;var across:=Profile.depth(wall)+pad
 for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN,u,v]:
  var radius:=along*absf(axis.dot(u))+across*absf(axis.dot(v))+half.x*absf(axis.x)+half.y*absf(axis.y)
  if absf(d.dot(axis))>=radius:return false
 return true

static func walk_section(wall:Dictionary,buildings:Array) -> Dictionary:
 var spans:=visible_spans(wall,buildings)
 if spans.is_empty():return {"point":point(wall),"span":Profile.span(wall),"walkable":false}
 spans.sort_custom(func(a,b):return a.y-a.x>b.y-b.x)
 var interval:Vector2=spans[0]
 return {"point":Profile.world_point(Vector2((interval.x+interval.y)*.5,0),wall),"span":interval.y-interval.x,"walkable":interval.y-interval.x>=.6}
