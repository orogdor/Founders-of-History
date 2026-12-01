class_name CoastalPlacement
extends RefCounted

static func river(type: String,p: Vector2,surface: Callable,detail: Callable,nearest: Callable) -> Dictionary:
 var river: Dictionary=nearest.call(p.x,p.y)
 var distance:=float(river.get("distance",INF));var width:=float(river.get("width",0.0))
 if type=="dock" and absf(distance-width)*4.2>6.0:return {"error":"Vali paadisilla jaoks kaldajoon."}
 if distance>=width+6.0:return {"error":"Vali mererand või jõekallas."}
 if type=="harbor" and width<6.0:return {"error":"Sadam vajab laevatatavat (laia) jõge."}
 var left:=float(nearest.call(p.x-0.25*4.5,p.y).distance);var right:=float(nearest.call(p.x+0.25*4.5,p.y).distance)
 var back:=float(nearest.call(p.x,p.y-0.25*3.9).distance);var front:=float(nearest.call(p.x,p.y+0.25*3.9).distance)
 if not is_finite(left) or not is_finite(right) or not is_finite(back) or not is_finite(front):return {"error":"Vali jõekallas, mitte jõe keskkoht."}
 var gradient:=Vector2(right-left,front-back)
 if gradient.length()<0.0001:return {"error":"Vali jõekallas, mitte jõe keskkoht."}
 var inland_world:=gradient.normalized();var shift:=width-distance if type=="dock" else width+1.4-distance
 var q:=p+Vector2(inland_world.x*shift*4.5,inland_world.y*shift*3.9)
 var inland:=Vector2(inland_world.x*4.5,inland_world.y*3.9).normalized()
 if absf(q.x)>106.5 or absf(q.y)>91.5:return {"error":"Kogu hoone peab mahtuma sellele detailkaardile."}
 if type=="dock":
  var tip:=q-inland*5.0
  var wet: Dictionary=nearest.call(tip.x,tip.y)
  if float(wet.distance)>=float(wet.width):return {"error":"Paadisilla ots peab ulatuma vette."}
 var dry:=q+inland*6.0;var entry:=q+inland*11.5
 if float(surface.call(dry.x,dry.y))<=0.15 or float(surface.call(entry.x,entry.y))<=0.15 or float(detail.call(entry.x,entry.y))<=0.2:return {"error":"Kaldal puudub kuiv ligipääs."}
 # The current detail river follows the sampled ground rather than carving the
 # original river bed. Keep the hut above that visible surface until the bed
 # and its water level have been fully ported.
 var base_y:=maxf(0.22,float(detail.call(q.x,q.y))+0.22)
 return {"p":{"x":q.x,"z":q.y},"shoreAngle":atan2(inland.x,inland.y),"landEntry":{"x":entry.x,"z":entry.y},"baseY":base_y,"riverBankV276":true}

# The source samples the continuous surface around the shoreline. Surface,
# detail height and navigable sea are supplied by the active world tile.
static func sea(type: String,p: Vector2,surface: Callable,detail: Callable,ocean: Callable) -> Dictionary:
 var dx: float=surface.call(p.x+2,p.y)-surface.call(p.x-2,p.y)
 var dz: float=surface.call(p.x,p.y+2)-surface.call(p.x,p.y-2)
 var length:=sqrt(dx*dx+dz*dz)
 if length<0.001:return {"error":"Vali paadisillale kaldajoon, kus maa kohtub veega."}
 var inland:=Vector2(dx/length,dz/length);var side:=Vector2(inland.y,-inland.x)
 var low:=p-inland*6;var high:=p+inland*6
 if float(surface.call(low.x,low.y))>=0 or float(surface.call(high.x,high.y))<=0.15:return {"error":"Vali rannajoon, mitte sisemaa või avameri."}
 var lo:=-6.0;var hi:=6.0
 for i in 12:
  var mid:=(lo+hi)/2;var q:=p+inland*mid
  if float(surface.call(q.x,q.y))>0:hi=mid
  else:lo=mid
 var q:=p+inland*((lo+hi)/2);var depth:=8.0 if type=="harbor" else 6.0
 if absf(q.x)>106.5 or absf(q.y)>91.5:return {"error":"Kogu rannahoone peab mahtuma sellele detailkaardile."}
 for u in [-2,0,2]:
  var land: Vector2=q+inland*7.5+side*float(u);var water: Vector2=q-inland*7.5+side*float(u)
  if float(surface.call(land.x,land.y))<=0.15 or float(surface.call(water.x,water.y))>=0 or not bool(ocean.call(water.x,water.y)):return {"error":"Hoone maaosa peab jääma kuivale ja kai merre."}
 var entry:=q+inland*maxf(11.5,depth+4)
 if float(detail.call(entry.x,entry.y))<=0.2 or float(surface.call(entry.x,entry.y))<=0.15:return {"error":"Hoone maapoolsele sissepääsule puudub kuiv ligipääs."}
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
 return Rect2(from,to-from).grow(32.01)

static func inland(type: String,p: Vector2,surface: Callable,detail: Callable,ocean: Callable,nearest: Callable,angle: float, sea_possible := true) -> Dictionary:
 var half:=Vector2(5.3,8.3) if type=="harbor" else Vector2(4.9,4.6)
 var low:=INF
 var high:=-INF
 for x in [-1,0,1]:
  for z in [-1,0,1]:
   var q:=p+Vector2(float(x)*half.x,float(z)*half.y).rotated(-angle)
   var river: Dictionary=nearest.call(q.x,q.y)
   var h:=float(detail.call(q.x,q.y))
   if absf(q.x)>112.5 or absf(q.y)>97.5 or h<=0.2 or float(surface.call(q.x,q.y))<=0.15 or float(river.distance)<=float(river.width):
    return {"error":"Kogu hoone peab mahtuma kuivale kaldamaale."}
   low=minf(low,h)
   high=maxf(high,h)
 if high-low>1.8:return {"error":"Kaldamaa on hoone jaoks liiga järsk."}
 var bank: Dictionary=nearest.call(p.x,p.y)
 var near_water:=false
 if type=="fisher":
  near_water=(float(bank.distance)-float(bank.width))*4.2<=32.0
 if not near_water and sea_possible:
  for direction in 16:
   var ray:=Vector2.RIGHT.rotated(TAU*direction/16.0)
   for distance in [12.0,22.0,32.0]:
    var q:=p+ray*float(distance)
    if float(surface.call(q.x,q.y))<0.0 and bool(ocean.call(q.x,q.y)):
     near_water=true
     break
   if near_water:break
 if not near_water:return {"error":"Vali koht kuni 32 m merest." if type=="harbor" else "Vali koht kuni 32 m merest või jõest."}
 return {"p":{"x":p.x,"z":p.y},"inlandCoast":true}
