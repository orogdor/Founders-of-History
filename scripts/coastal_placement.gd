class_name CoastalPlacement
extends RefCounted

# Beaches slope gently, so dry ground may lie well behind the water's edge.
# A plankway crosses the wet sand up to the first ground people walk on.
const DRY:=.07
const REACH:=44.
const NEAR_WATER:=52.

static func dry_entry(from:Vector2,inland:Vector2,start:float,surface:Callable)->Vector2:
 var distance:=start
 while distance<=REACH:
  var at:=from+inland*distance
  if absf(at.x)>111. or absf(at.y)>96.:return Vector2.INF
  if float(surface.call(at.x,at.y))>DRY:
   var beyond:=at+inland*2.5
   if absf(beyond.x)>112.5 or absf(beyond.y)>97.5 or float(surface.call(beyond.x,beyond.y))>DRY:return at
  distance+=1.5
 return Vector2.INF

static func river(type: String,p: Vector2,surface: Callable,detail: Callable,nearest: Callable) -> Dictionary:
 var river: Dictionary=nearest.call(p.x,p.y)
 var distance:=float(river.get("distance",INF));var width:=float(river.get("width",0.0))
 if type=="dock" and absf(distance-width)*4.2>6.0:return {"error":"Choose a shoreline for the boat jetty."}
 if distance>=width+6.0:return {"error":"Choose a seashore or riverbank."}
 if type=="harbor" and width<6.0:return {"error":"A harbour needs a navigable (wide) river."}
 var left:=float(nearest.call(p.x-0.25*4.5,p.y).distance);var right:=float(nearest.call(p.x+0.25*4.5,p.y).distance)
 var back:=float(nearest.call(p.x,p.y-0.25*3.9).distance);var front:=float(nearest.call(p.x,p.y+0.25*3.9).distance)
 if not is_finite(left) or not is_finite(right) or not is_finite(back) or not is_finite(front):return {"error":"Choose the riverbank, not the middle of the river."}
 var gradient:=Vector2(right-left,front-back)
 if gradient.length()<0.0001:return {"error":"Choose the riverbank, not the middle of the river."}
 var inland_world:=gradient.normalized();var shift:=width-distance if type=="dock" else width+1.4-distance
 var q:=p+Vector2(inland_world.x*shift*4.5,inland_world.y*shift*3.9)
 var inland:=Vector2(inland_world.x*4.5,inland_world.y*3.9).normalized()
 if absf(q.x)>106.5 or absf(q.y)>91.5:return {"error":"The whole building must fit on this detail map."}
 if type=="dock":
  var tip:=q-inland*5.0
  var wet: Dictionary=nearest.call(tip.x,tip.y)
  if float(wet.distance)>=float(wet.width):return {"error":"The end of the jetty must reach the water."}
 var dry:=q+inland*6.0
 var entry:=dry_entry(q,inland,11.5,surface)
 if float(surface.call(dry.x,dry.y))<=(0. if type=="dock" else .15) or not entry.is_finite():return {"error":"The bank has no dry access."}
 # The current detail river follows the sampled ground rather than carving the
 # original river bed. Keep the hut above that visible surface until the bed
 # and its water level have been fully ported.
 var base_y:=maxf(0.22,float(detail.call(q.x,q.y))+0.22)
 return {"p":{"x":q.x,"z":q.y},"shoreAngle":atan2(inland.x,inland.y),"landEntry":{"x":entry.x,"z":entry.y},"baseY":base_y,"riverBankV276":true}

# The source samples the continuous surface around the shoreline. Surface,
# detail height and navigable sea are supplied by the active world tile.
static func sea(type: String,p: Vector2,surface: Callable,_detail: Callable,ocean: Callable) -> Dictionary:
 var dx: float=surface.call(p.x+2,p.y)-surface.call(p.x-2,p.y)
 var dz: float=surface.call(p.x,p.y+2)-surface.call(p.x,p.y-2)
 var length:=sqrt(dx*dx+dz*dz)
 if length<0.001:return {"error":"Choose a shoreline for the jetty where land meets water."}
 var inland:=Vector2(dx/length,dz/length);var side:=Vector2(inland.y,-inland.x)
 var low:=p-inland*6;var high:=p+inland*6
 # Only a pile-supported jetty can straddle tidal flats. Check the whole
 # shore end after snapping; the plankway reaches for dry ground beyond it.
 var dry_min:=0. if type=="dock" else .15
 if float(surface.call(low.x,low.y))>=0 or float(surface.call(high.x,high.y))<=0.:return {"error":"Choose the shoreline, not inland or open sea."}
 var lo:=-6.0;var hi:=6.0
 for i in 12:
  var mid:=(lo+hi)/2;var q:=p+inland*mid
  if float(surface.call(q.x,q.y))>0:hi=mid
  else:lo=mid
 var q:=p+inland*((lo+hi)/2);var depth:=8.0 if type=="harbor" else 6.0
 if absf(q.x)>106.5 or absf(q.y)>91.5:return {"error":"The whole shore building must fit on this detail map."}
 for u in [-2,0,2]:
  var land: Vector2=q+inland*7.5+side*float(u);var water: Vector2=q-inland*7.5+side*float(u)
  if float(surface.call(land.x,land.y))<=dry_min or float(surface.call(water.x,water.y))>=0 or not bool(ocean.call(water.x,water.y)):return {"error":"The land part of the building must stay dry and the quay must reach the sea."}
 var entry:=dry_entry(q,inland,maxf(11.5,depth+4),surface)
 if not entry.is_finite():return {"error":"The building's landward entrance has no dry access."}
 return {"p":{"x":q.x,"z":q.y},"shoreAngle":atan2(inland.x,inland.y),"landEntry":{"x":entry.x,"z":entry.y},"baseY":0.22}

# The house stays at the chosen position. Only the separate pier snaps to the bank.
# Bilinear interpolation cannot create negative sea height when all four
# corners are dry. Include a whole sample interval and the longest search ray.
static func sea_search_bounds(visual: PackedVector4Array) -> Rect2:
 var low := Vector2i(17,17)
 var high := Vector2i(-1,-1)
 for z in 17:
  for x in 17:
   if visual[z*17+x].w <= 0.0001:
    low = low.min(Vector2i(x,z))
    high = high.max(Vector2i(x,z))
 if high.x < 0:return Rect2()
 var spacing := Vector2(225.0,195.0)/16.0
 var from := (Vector2(low)-Vector2.ONE)*spacing-Vector2(112.5,97.5)
 var to := (Vector2(high)+Vector2.ONE)*spacing-Vector2(112.5,97.5)
 return Rect2(from,to-from).grow(NEAR_WATER+.01)

static func inland(type: String,p: Vector2,surface: Callable,_detail: Callable,ocean: Callable,nearest: Callable,angle: float, sea_possible := true) -> Dictionary:
 var half:=Vector2(5.3,8.3) if type=="harbor" else Vector2(4.9,4.6)
 var low:=INF
 var high:=-INF
 for x in [-1,0,1]:
  for z in [-1,0,1]:
   var q:=p+Vector2(float(x)*half.x,float(z)*half.y).rotated(-angle)
   var river: Dictionary=nearest.call(q.x,q.y)
   var h:=float(surface.call(q.x,q.y))
   if absf(q.x)>112.5 or absf(q.y)>97.5 or h<=0.15 or float(river.distance)<=float(river.width):
    return {"error":"The whole building must fit on dry bank."}
   low=minf(low,h)
   high=maxf(high,h)
 if high-low>1.8:return {"error":"The bank is too steep for the building."}
 var bank: Dictionary=nearest.call(p.x,p.y)
 var near_water:=false
 if type=="fisher":
  near_water=(float(bank.distance)-float(bank.width))*4.2<=32.0
 if not near_water and sea_possible:
  for distance in [7.,12.,17.,22.,27.,32.,37.,42.,47.,NEAR_WATER]:
   for direction in 24:
    var ray:=Vector2.RIGHT.rotated(TAU*direction/24.0)
    var q:=p+ray*float(distance)
    if absf(q.x)>112.5 or absf(q.y)>97.5:continue
    if float(surface.call(q.x,q.y))<0.0 and bool(ocean.call(q.x,q.y)):
     near_water=true;break
   if near_water:break
 if not near_water:return {"error":"Choose a spot within 50 m of the sea." if type=="harbor" else "Choose a spot within 50 m of the sea or 30 m of a river."}
 return {"p":{"x":p.x,"z":p.y},"inlandCoast":true}

# Candidate points on the same bilinear shore used by sea(). Each crossing is
# sampled twice between the original 17x17 vertices. Exact clearance, terrain,
# access and building collisions are still checked by the normal placement path.
static func waterfront_sites(visual:PackedVector4Array,shipyard:bool)->Array:
 var result:=[]
 if visual.size()!=289:return result
 var span:=Vector2(225.,195.)
 var seen:={}
 for row in 33:
  for col in 33:
   var i:=mini(col/2,15)
   var j:=mini(row/2,15)
   var idx:=j*17+i
   var u:=col*.5-i
   var v:=row*.5-j
   var a:=visual[idx].z
   var b:=visual[idx+1].z
   var c:=visual[idx+17].z
   var d:=visual[idx+18].z
   var height:=lerpf(lerpf(a,b,u),lerpf(c,d,u),v)
   var slope:=Vector2(lerpf(b-a,d-c,v),lerpf(c-a,d-b,u))*16./span
   if slope.length_squared()<.000001:continue
   var distance:=height/slope.length()
   if absf(distance)>5.5:continue
   var normal:=slope.normalized()
   var p:=(Vector2(col,row)/32.-Vector2(.5,.5))*span-normal*distance
   for offset:float in ([16.,23.,11.,30.,38.,46.] if shipyard else [0.]):
    var site:=p+normal*offset
    if absf(site.x)>106.5 or absf(site.y)>91.5:continue
    var key:=Vector2i((site/2.).round())
    if not seen.has(key):result.append(site);seen[key]=true
 result.sort_custom(func(a:Vector2,b:Vector2):return a.length_squared()<b.length_squared())
 return result
