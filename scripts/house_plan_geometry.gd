extends RefCounted
const Aside=preload("res://scripts/aside.gd")
# Plan calculations translated from the original V355 house builder. Coordinates
# remain in the original 960x625 plan space (73 px per metre).
const StoneEntry=preload("res://scripts/stone_house_entry.gd")
const PX_PER_M:=73.0
const ORIGINAL_SHEET:=Rect2(0,0,960,625)

# The original editor uses plan pixels. New briefs are dimensioned in
# fitted world metres, including when a period kit has a non-unit scale.
static func units_per_m(design: Dictionary) -> float:
 if not design.has("proportionsV1"):return PX_PER_M
 var fit:Dictionary=preload("res://data/building_fits.json").data.get(design.get("id",""),{})
 return PX_PER_M/float(fit.get("scale",[1.])[0])

static func point(p: Dictionary) -> Vector2:
 return Vector2(float(p.get("x",0)),float(p.get("y",0)))

static func room_polygon(room: Dictionary) -> PackedVector2Array:
 Aside.breathe()
 var a:=point(room.get("a",{}));var result:=PackedVector2Array()
 match str(room.get("type","")):
  "rect":
   var b:=point(room.get("b",{}));result=PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])
  "round":
   var radius:=float(room.get("r",0))
   for i in 32:result.append(a+Vector2(cos(TAU*i/32.0),sin(TAU*i/32.0))*radius)
  _:
   for p in room.get("points",[]):result.append(point(p))
 return result

static func edges(poly: PackedVector2Array) -> Array:
 var result:=[]
 for i in poly.size():result.append({"a":poly[i],"b":poly[(i+1)%poly.size()]})
 return result

static func l_roof_footprint(rooms: Array) -> Dictionary:
 Aside.breathe()
 if rooms.is_empty():return {}
 var outline:=room_polygon(rooms[0])
 for room in rooms.slice(1):
  if room.type=="round":return {}
  var joined:=Geometry2D.merge_polygons(outline,room_polygon(room))
  if joined.size()!=1:return {}
  outline=joined[0]
 var corners:=PackedVector2Array()
 for i in outline.size():
  var incoming:=(outline[i]-outline[posmod(i-1,outline.size())]).normalized()
  var outgoing:=(outline[(i+1)%outline.size()]-outline[i]).normalized()
  if absf(incoming.cross(outgoing))>0.001:corners.append(outline[i])
 if corners.size()!=6:return {}
 var turns:=PackedFloat32Array()
 var total:=0.0
 for i in corners.size():
  var incoming:=(corners[i]-corners[posmod(i-1,6)]).normalized()
  var outgoing:=(corners[(i+1)%6]-corners[i]).normalized()
  if absf(incoming.dot(outgoing))>0.002:return {}
  var turn:=incoming.cross(outgoing)
  turns.append(turn)
  total+=turn
 var inside_corner:=-1
 for i in turns.size():
  if turns[i]*total>=0.0:continue
  if inside_corner!=-1:return {}
  inside_corner=i
 if inside_corner<0:return {}
 var outer:=corners[(inside_corner+3)%6]
 var horizontal:=corners[(inside_corner+4)%6]-outer
 var vertical:=corners[(inside_corner+2)%6]-outer
 var x_axis:=horizontal.normalized()
 var z_axis:=vertical.normalized()
 var notch:=corners[inside_corner]-outer
 return {"outline":outline,"corner":outer,"x_axis":x_axis,"z_axis":z_axis,
  "size":Vector2(horizontal.length(),vertical.length()),"inset":Vector2(notch.dot(x_axis),notch.dot(z_axis))}

# The threshold is on the wall. The upper landing turns the last part
# of the route through ninety degrees. Old straight stairs have one leg.
static func stair_segments(stairs: Dictionary) -> Array:
 var a:=point(stairs.start)
 var b:=point(stairs.end)
 if not stairs.get("alongWall",false):return [[a,b]]
 var landing:=Vector2(b.x,a.y)
 return [[a,landing],[landing,b]]

static func closest(p: Vector2,a: Vector2,b: Vector2) -> Vector2:
 var d:=b-a;var t:float=clampf((p-a).dot(d)/(d.length_squared() if d.length_squared()!=0 else 1.0),0,1)
 return a.lerp(b,t)

static func inside(p: Vector2,poly: PackedVector2Array) -> bool:
 var result:=false
 for edge in edges(poly):
  var a:Vector2=edge.a;var b:Vector2=edge.b
  if (a.y>p.y)!=(b.y>p.y) and p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x:result=not result
 return result

static func crosses(a: Vector2,b: Vector2,c: Vector2,d: Vector2) -> Array:
 var u:=b-a;var v:=d-c;var denominator:=u.cross(v)
 if absf(denominator)<0.0000001:return []
 var t:float=(c-a).cross(v)/denominator;var k:float=(c-a).cross(u)/denominator
 return [t] if t>0.000001 and t<0.999999 and k>=-0.000001 and k<=1.000001 else []

static func perimeter(polygons: Array) -> Array:
 Aside.breathe()
 var result:=[]
 for index in polygons.size():
  var polygon:PackedVector2Array=polygons[index]
  for edge in edges(polygon):
   var a:Vector2=edge.a;var b:Vector2=edge.b;var length:=a.distance_to(b)
   if length<0.01:continue
   var normal:=Vector2(b.y-a.y,a.x-b.x)/length*0.35;var stops:Array=[0.0,1.0]
   for j in polygons.size():
    if j==index:continue
    for side in edges(polygons[j]):
     stops.append_array(crosses(a,b,side.a,side.b))
     for p in [side.a,side.b]:
      if closest(p,a,b).distance_to(p)<0.01:stops.append(a.distance_to(p)/length)
   stops.sort()
   for i in range(1,stops.size()):
    if stops[i]-stops[i-1]<0.00001:continue
    var mid:=a.lerp(b,(stops[i-1]+stops[i])/2);var left:=mid+normal;var right:=mid-normal;var duplicate:=false
    for j in index:
     if inside(left,polygons[j])!=inside(right,polygons[j]):duplicate=true;break
    if duplicate:continue
    var fill_left:=false;var fill_right:=false
    for other in polygons:
     fill_left=fill_left or inside(left,other);fill_right=fill_right or inside(right,other)
    if fill_left!=fill_right:result.append({"a":a.lerp(b,stops[i-1]),"b":a.lerp(b,stops[i])})
 return result

# Green's theorem on the exterior edges. The existing perimeter solver
# removes shared and buried runs and keeps the boundary of courtyard holes.
static func covered_area(floors:Array)->float:
 Aside.breathe()
 var twice:=0.
 for edge:Dictionary in perimeter(floors):
  var a:Vector2=edge.a
  var b:Vector2=edge.b
  var probe:Vector2=(a+b)*.5+a.direction_to(b).orthogonal()*.25
  var right:=false
  for polygon:PackedVector2Array in floors:
   if Geometry2D.is_point_in_polygon(probe,polygon):
    right=true
    break
  twice+=a.cross(b)*(-1. if right else 1.)
 return absf(twice)*.5

static func plan_geometry(design: Dictionary) -> Dictionary:
 Aside.breathe()
 var floors:=[]
 for room in design.get("rooms",[]):floors.append(room_polygon(room))
 var walls:=perimeter(floors)
 for run in design.get("wallRuns",[]):
  if shelter_shape(run):
   var poly:=PackedVector2Array()
   for p in run:poly.append(point(p))
   floors.append(poly)
 var curved:=[]
 for room in design.get("rooms",[]):
  if room.get("type","")=="round":curved.append_array(edges(room_polygon(room)))
 for wall in walls:
  wall.group="outer";wall.curved=false
  for side in curved:
   if closest(wall.a,side.a,side.b).distance_to(wall.a)<0.01 and closest(wall.b,side.a,side.b).distance_to(wall.b)<0.01:wall.curved=true;break
 for run in design.get("wallRuns",[]):
  for i in range(1,run.size()):walls.append({"a":point(run[i-1]),"b":point(run[i]),"group":"outer"})
 for wall in design.get("inner",[]):walls.append({"a":point(wall.a),"b":point(wall.b),"group":"inner"})
 return {"floors":floors,"walls":walls}

static func nearest_wall(p: Vector2,walls: Array,limit:=19.0) -> Dictionary:
 var best:Dictionary={}
 for wall in walls:
  var q:=closest(p,wall.a,wall.b);var distance:=p.distance_to(q)
  if distance<limit and (best.is_empty() or distance<float(best.distance)):best={"edge":wall,"point":q,"distance":distance}
 return best

static func dict_point(p: Vector2) -> Dictionary:
 return {"x":p.x,"y":p.y}

static func grid(p: Vector2,snap:=true,pier:=false,sheet:=ORIGINAL_SHEET) -> Vector2:
 var step:=10.0 if snap else 1.0
 var low:=sheet.position+Vector2(30,40)
 var high:=sheet.end-Vector2(30,15 if pier else 45)
 return Vector2(clampf(floor(p.x/step+0.5)*step,low.x,high.x),clampf(floor(p.y/step+0.5)*step,low.y,high.y))

static func pier_outline(pier: Variant) -> PackedVector2Array:
 if not pier is Dictionary:return PackedVector2Array()
 var a:=point(pier.a);var b:=point(pier.b);var length:=a.distance_to(b)
 if length<=0:return PackedVector2Array()
 var half:=float(pier.get("halfWidth",17));var side:=Vector2((b.y-a.y)*half/length,(a.x-b.x)*half/length)
 return PackedVector2Array([a+side,b+side,b-side,a-side])

static func candidate(tool: String,start: Vector2,end: Vector2,limit_metres: float,scale:=PX_PER_M,sheet:=ORIGINAL_SHEET) -> Dictionary:
 Aside.breathe()
 if tool in ["yard","plot"]:
  return {"type":"rect","a":dict_point(start),"b":dict_point(end)} if absf(start.x-end.x)>=65 and absf(start.y-end.y)>=65 else {}
 var limit:=limit_metres*scale;var delta:=end-start
 if tool=="rect":end=start+Vector2(clampf(delta.x,-limit,limit),clampf(delta.y,-limit,limit))
 elif tool=="line" and delta.length()>limit:end=(start+delta.normalized()*limit).round()
 if tool=="rect":return {"type":"rect","a":dict_point(start),"b":dict_point(end)} if absf(start.x-end.x)>=35 and absf(start.y-end.y)>=35 else {}
 if tool=="round":
  var room:=(start-sheet.position).min(sheet.end-start)-Vector2.ONE*12
  var radius:=minf(start.distance_to(end),minf(minf(room.x,room.y),limit/2))
  return {"type":"round","a":dict_point(start),"r":radius} if radius>=25 else {}
 return {"a":dict_point(start),"b":dict_point(end)} if start.distance_to(end)>=12 else {}

static func opening_hit(design: Dictionary,p: Vector2,type: String) -> Dictionary:
 Aside.breathe()
 var walls:=[]
 for wall in plan_geometry(design).walls:
  if type=="door" or wall.group=="outer":walls.append(wall)
 var hit:=nearest_wall(p,walls,20.0)
 if hit.is_empty():return {}
 var edge:Dictionary=hit.edge;var length:float=edge.a.distance_to(edge.b)
 if length<=0:return {}
 var size:=minf(42.0 if type=="door" else 30.0,length*0.72)
 var t:float=edge.a.distance_to(hit.point)/length;var padding:float=(size/2.0+4.0)/length
 if not edge.get("curved",false):hit.point=edge.a.lerp(edge.b,clampf(t,padding,1.0-padding))
 return hit

const SHELTERS:=["workShelter","stockShelter","longShelter","sideShelter","sideStockShelter"]
const SIDE_SHELTERS:=["sideShelter","sideStockShelter"]

# The imported lean-tos have their high beam at +Z (+X for the side
# variant). Turn the complete frame towards the closest backing wall.
static func turn_shelter(plan:Dictionary,item:Dictionary)->bool:
 Aside.breathe()
 var kind:=str(item.type)
 if kind not in SHELTERS or int(plan.get("periodStyle",0))<1:return false
 var size:Array=preload("res://data/house_editor_catalog.json").data.itemSizes[kind]
 var side:=kind in SIDE_SHELTERS
 var uphill:=Vector2.RIGHT if side else Vector2.DOWN
 var span:=float(size[1 if side else 0])*.5
 var nearest:=float(size[0 if side else 1])*.5+PX_PER_M*.72
 var center:=point(item.point)
 var turn:=false
 for room:Dictionary in plan.get("rooms",[]):
  for edge in edges(room_polygon(room)):
   var a:Vector2=edge.a-center
   var b:Vector2=edge.b-center
   if absf(a.direction_to(b).dot(uphill))>.32:continue
   if minf(a.cross(uphill),b.cross(uphill))>=span or maxf(a.cross(uphill),b.cross(uphill))<=-span:continue
   var offset:=closest(Vector2.ZERO,a,b).dot(uphill)
   if absf(offset)>=nearest:continue
   nearest=absf(offset)
   turn=offset<0.
 return turn

# A full working front is one door span, including for pathfinding and
# the saved drawing. Retain the two corner piers. Narrow historic workBays
# may still be present elsewhere in a workshop.
const WORKSHOPS:=["smith","master_workshop","armor_workshop","siegeworkshop","bronze_foundry","smelter","saw","cartwright","mason","pottery_kiln","weaver","silk_weaver","tailor","tannery","jeweler"]

static func workshop(plan:Dictionary)->bool:
 return str(plan.get("id","")).get_slice("@",0) in WORKSHOPS and int(plan.get("periodStyle",0))>0 and plan.get("build","wall")=="wall" and not plan.get("upperLevel",false)

static func has_workshop_front(plan:Dictionary,edge:Dictionary)->bool:
 for cut in plan.get("openings",[]):
  if cut.get("style")!="openWorkshop":continue
  var p:=point(cut.point)
  if closest(p,edge.a,edge.b).distance_to(p)<=2.:return true
 return false

static func workshop_front(design:Dictionary,edge:Dictionary)->Dictionary:
 Aside.breathe()
 if not workshop(design) or edge.group!="outer" or edge.get("curved",false):return {}
 var a:Vector2=edge.a
 var b:Vector2=edge.b
 if a.distance_to(b)<2.1*PX_PER_M:return {}
 var n:=a.direction_to(b).orthogonal()
 var center:=a.lerp(b,.5)
 for room in design.get("rooms",[]):
  if inside(center+n*.6,room_polygon(room)):
   n=-n
   break
 if absf(n.x)>.65 and (design.get("partyFrontage",false) or design.get("denseRow",false) or n.x*float(design.get("partyWallSide",0))>.65):return {}
 var next:=design.duplicate(true)
 var on_edge:Dictionary={}
 for cut:Dictionary in next.openings:
  if cut.group!="outer":continue
  var p:=point(cut.point)
  if closest(p,a,b).distance_to(p)>2.:
   if cut.get("style")=="openWorkshop":return {}
   continue
  if cut.type!="door" or not on_edge.is_empty():return {}
  on_edge=cut
 if on_edge.get("style")=="openWorkshop":
  on_edge.style="plank"
  return next
 if on_edge.is_empty():
  on_edge={"group":"outer","type":"door"}
  next.openings.append(on_edge)
 on_edge.point=dict_point(center)
 on_edge.style="openWorkshop"
 return next

static func apply_opening(design: Dictionary,p: Vector2,type: String,style: String) -> Dictionary:
 Aside.breathe()
 var hit:=opening_hit(design,p,type)
 if hit.is_empty():return {}
 if type=="door" and style=="openWorkshop":return workshop_front(design,hit.edge)
 # Leave room for workshop shutters on either side of a counter.
 var edge:Dictionary=hit.edge
 var wide:=style in ["shopHatch","tallLattice"]
 if wide:
  if edge.get("curved",false) or edge.group!="outer":return {}
  var half:=opening_width({"style":style},edge)*.5+5.
  var length:float=edge.a.distance_to(edge.b)
  if length<2.*half:return {}
  hit.point=edge.a.lerp(edge.b,clampf(edge.a.distance_to(hit.point)/length,half/length,1.-half/length))
 for cut:Dictionary in design.get("openings",[]):
  if not wide and cut.get("style") not in ["shopHatch","tallLattice"]:continue
  var q:=point(cut.point)
  if cut.group!=edge.group or closest(q,edge.a,edge.b).distance_to(q)>2.:continue
  var distance:=q.distance_to(hit.point)
  if distance<29. and cut.type==type:continue
  if distance<(opening_width(cut,edge)+opening_width({"type":type,"style":style},edge))*.5+4.:return {}
 var output:=design.duplicate(true);var openings:Array=output.get("openings",[]);var overlap:=-1
 for i in openings.size():
  if openings[i].get("style")=="openWorkshop" and closest(point(openings[i].point),hit.edge.a,hit.edge.b).distance_to(point(openings[i].point))<=2.:
   if type!="door":return {}
   openings[i].style=style
   return output
  if openings[i].get("group","")==hit.edge.group and point(openings[i].point).distance_to(hit.point)<29:overlap=i;break
 if overlap>=0 and openings[overlap].get("type","")==type:
  if openings[overlap].get("style","")!=style:openings[overlap].style=style
  else:openings.remove_at(overlap)
 else:
  if overlap>=0:openings.remove_at(overlap)
  openings.append({"type":type,"group":hit.edge.group,"point":dict_point(hit.point),"style":style})
 output.openings=openings;return output

static func shelter_shape(run: Array) -> bool:
 if run.size()!=4:return false
 var a:=point(run[0]);var b:=point(run[1]);var c:=point(run[2]);var d:=point(run[3])
 var x:=b-a;var y:=c-b;var z:=d-c;var left:=x.length();var back:=y.length();var right:=z.length()
 return minf(left,minf(back,right))>=35 and minf(left,right)/maxf(left,right)>0.68 and absf(x.dot(y)/(left*back))<0.20 and absf(z.dot(y)/(right*back))<0.20 and x.dot(z)/(left*right)<-0.92

static func opening_width(opening: Dictionary,edge: Dictionary) -> float:
 Aside.breathe()
 if opening.has("spanPx"):return clampf(float(opening.spanPx),0.,maxf(0.,edge.a.distance_to(edge.b)-.32*PX_PER_M))
 if opening.get("style")=="openWorkshop":
  return clampf(edge.a.distance_to(edge.b)-.42*PX_PER_M,0.,6.*PX_PER_M)
 if opening.get("style","")=="workBay":
  var length:float=edge.a.distance_to(edge.b)
  return minf(142.0,length*0.83)
 var widths:Dictionary={"tabernaFront":128.0,"timberLintel":76.0,"hide":40.0,"wattle":40.0,"plank":42.0,"double":64.0,"arched":46.0,"mycenaean":44.0,"greek":42.0,"hole":24.0,"shutter":30.0,"slit":12.0,"lattice":34.0,"tallLattice":44.0,"shopHatch":84.0,"archwin":34.0,"factoryWindow":72.0,"glazed":78.0,"sash":46.0,"loadingDoor":102.0,"pictureWindow":146.0}
 var fallback:=42.0 if opening.get("type","")=="door" else 30.0
 return minf(float(widths.get(opening.get("style",""),fallback)),edge.a.distance_to(edge.b)*0.72)

static func fitted_window(opening:Dictionary,wall_height:float)->Vector2:
 var head:=minf(float(opening.head),wall_height-.12)
 return Vector2(minf(head-.2,float(opening.sill)),head)

static func window_span(era: int,style: String) -> Vector2:
 var span: Vector2=[Vector2(0.73,1.33),Vector2(0.86,1.30),Vector2(0.96,1.45)][clampi(era,0,2)]
 match style:
  "slit": return span+Vector2(-0.12,0.14)
  "hole": return span+Vector2(0.08,-0.08)
  "shopHatch": return Vector2(.88,1.68)
  "tallLattice": return Vector2(.87,1.96)
  "pictureWindow": return Vector2(0.36,1.57)
 return span

static func split_wall(edge: Dictionary,design: Dictionary,inner_finish:="weave") -> Array:
 Aside.breathe()
 var a:Vector2=edge.a;var b:Vector2=edge.b;var direction:=b-a;var length:=direction.length()
 if length<0.000001:return []
 var cuts:=[];var finishes:=[];var stops:Array=[0.0,1.0]
 for opening in design.get("openings",[]):
  if opening.get("group","")!=edge.group:continue
  var p:=point(opening.point);var d:=closest(p,a,b).distance_to(p);var curved:bool=edge.get("curved",false)
  var walk_entry:=StoneEntry.exterior(design,opening)
  var half:=StoneEntry.MIN_WIDTH_PX*.52 if curved and walk_entry else 35.0 if curved and opening.type=="door" else 21.0 if opening.type=="door" else 15.0
  if d>(half if curved else 2.0):continue
  var projection:float=(p-a).dot(direction)/(length*length)
  var width:=opening_width(opening,edge)
  if walk_entry and not curved:width=maxf(width,minf(StoneEntry.MIN_WIDTH_PX,length*.88))
  var reach:float=(sqrt(maxf(0,half*half-d*d*(1.0 if d<2 else 0.25))) if curved else width*.5)/length
  var cut:Dictionary={"from":clampf(projection-reach,0,1),"to":clampf(projection+reach,0,1),"opening":opening,"curved":curved}
  cuts.append(cut);stops.append(cut.from);stops.append(cut.to)
 for choice in design.get("wallFinishes",[]):
  if choice.get("group","")!=edge.group:continue
  var p:=point(choice.a);var q:=point(choice.b)
  if absf(direction.cross(p-a))/length>0.08 or absf(direction.cross(q-a))/length>0.08:continue
  var t1:float=(p-a).dot(direction)/(length*length);var t2:float=(q-a).dot(direction)/(length*length)
  var cut:Dictionary={"from":clampf(minf(t1,t2),0,1),"to":clampf(maxf(t1,t2),0,1),"finish":choice.finish}
  if cut.to-cut.from>0.000001:finishes.append(cut);stops.append(cut.from);stops.append(cut.to)
 stops.sort();var result:=[]
 for i in range(1,stops.size()):
  var start:float=stops[i-1];var end:float=stops[i]
  if end-start<0.0001:continue
  var middle:float=(start+end)/2;var item:Dictionary={"a":a.lerp(b,start),"b":a.lerp(b,end),"group":edge.group,"finish":design.get("wallStyle","") if edge.group=="outer" else inner_finish}
  for cut in cuts:
   if cut.from>middle or cut.to<middle:continue
   if item.has("opening") and not StoneEntry.exterior(design,cut.opening):continue
   item.type=cut.opening.type;item.opening=cut.opening;item.curved=cut.curved
   if StoneEntry.exterior(design,cut.opening):break
  for finish in finishes:
   if finish.from<=middle and finish.to>=middle and not str(finish.finish).is_empty():item.finish=finish.finish
  result.append(item)
 return result

# Low eave first, high wall last, in plan coordinates. Both renderers use the same roof outline.
static func shed_outline(room: Dictionary) -> PackedVector2Array:
 Aside.breathe()
 var rect := Rect2(point(room.a), point(room.b) - point(room.a)).abs()
 var nw := rect.position
 var ne := Vector2(rect.end.x, nw.y)
 var se := rect.end
 var sw := Vector2(nw.x, se.y)
 match room.shedHigh:
  "north": return PackedVector2Array([sw,se,ne,nw])
  "south": return PackedVector2Array([ne,nw,sw,se])
  "west": return PackedVector2Array([se,ne,nw,sw])
  _: return PackedVector2Array([nw,sw,se,ne])

# Paired granary buttresses follow the long side walls, leaving openings clear.
static func granary_supports(plan: Dictionary) -> Array:
 Aside.breathe()
 var result := []
 for edge in plan_geometry(plan).walls:
  if edge.group != "outer" or not is_equal_approx(edge.a.x, edge.b.x):
   continue
  for span in split_wall(edge, plan):
   if span.has("type"): continue
   var length: float = span.a.distance_to(span.b) / PX_PER_M
   if length < 1.25: continue
   var count := maxi(1, roundi(length / 1.15))
   for i in count:
    var p: Vector2 = span.a.lerp(span.b, (i + 0.5) / count)
    result.append(p)
 return result
