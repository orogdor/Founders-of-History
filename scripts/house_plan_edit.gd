extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Furniture=preload("res://scripts/domestic_furniture.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Catalog=preload("res://data/house_editor_catalog.json")
# Both the ledger and all drawing tools read the same catalogue. Rooms are
# measured in fitted metres, even if a particular kit uses a scaled shell.
static func room_limit(era: int) -> float:
 var ages: Array=Catalog.data.ERAS
 return float(ages[clampi(era,0,ages.size()-1)].limit)

static func sheet_for(design: Dictionary,era:=-1) -> Rect2:
 var definition: Dictionary=Catalog.data.catalog.get(design.get("id",""),{})
 if era<0:era=int(definition.get("era",0))
 var sheet:=Plan.ORIGINAL_SHEET
 # A new room up to the era limit fits in either orientation, with a
 # margin for doors, tools and the roof. Existing plan pixels never move.
 if era>=3:
  var side:=room_limit(era)*Plan.units_per_m(design)+180.
  var center:=sheet.get_center()
  if definition.get("coast",false) or definition.get("base","")=="fisher":
   center.y=625.-side*.5
  sheet=sheet.merge(Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side))
 if design.has("proportionsV1") or era>=3:
  var extents:=sheet
  for floor_ in [design,design.get("upper")]:
   if not floor_ is Dictionary:continue
   for room in floor_.get("rooms",[]):
    for pt in Plan.room_polygon(room):extents=extents.expand(pt)
   for key in ["yard","plot"]:
    if floor_.get(key) is Array:
     for pt in floor_[key]:extents=extents.expand(Plan.point(pt))
   for pt in Plan.pier_outline(floor_.get("pier")):extents=extents.expand(pt)
  if extents!=sheet:sheet=extents.grow(60.)
 return sheet

static func candidate(design: Dictionary,tool: String,start: Vector2,end: Vector2,era: int,sheet:=Rect2()) -> Dictionary:
 if not sheet.has_area():sheet=sheet_for(design,era)
 return Plan.candidate(tool,start,end,room_limit(era),Plan.units_per_m(design),sheet)

# The editor keeps the same dictionaries and field names as the original game.
static func snap(design: Dictionary,tool: String,p: Vector2,snap_on:=true,sheet:=Rect2()) -> Vector2:
 Aside.breathe()
 if tool=="partition":
  var hit:=Plan.nearest_wall(p,Plan.plan_geometry(design).walls,16.0)
  if not hit.is_empty():return hit.point
 if tool=="line":
  var best:=p;var radius:=19.0
  for run in design.get("wallRuns",[]):
   if run.is_empty():continue
   for end in [run.front(),run.back()]:
    var q:=Plan.point(end);var d:=p.distance_to(q)
    if d<radius:best=q;radius=d
  if radius<19.0:return best
 return Plan.grid(p,snap_on,tool=="pier",sheet if sheet.has_area() else sheet_for(design))

static func in_floor(p: Vector2,floors: Array) -> bool:
 for floor in floors:
  if Plan.inside(p,floor) or not Plan.nearest_wall(p,Plan.edges(floor),0.11).is_empty():return true
 return false

static func add_shape(design: Dictionary,tool: String,start: Vector2,end: Vector2,era: int,sheet:=Rect2()) -> Dictionary:
 Aside.breathe()
 var shape:=candidate(design,tool,start,end,era,sheet)
 if shape.is_empty():return {"error":"The area is too small."}
 var next:=design.duplicate(true)
 var definition:Dictionary=Catalog.data.catalog.get(str(design.get("id","")),{})
 var coastal:=str(definition.get("base",design.get("id","")))=="fisher" or bool(definition.get("coast",false))
 if tool=="pier":
  if not coastal:return {"error":"A pier can only be added to a shore building."}
  var a:=Plan.point(shape.a);var b:=Plan.point(shape.b)
  if a.y>b.y:var tmp:=a;a=b;b=tmp
  var current: Variant=next.get("pier");var default: Variant=definition.get("pier")
  var width:float=float(current.get("halfWidth",17)) if current is Dictionary else float(default.get("halfWidth",17)) if default is Dictionary else 17.0
  var pier={"a":Plan.dict_point(a),"b":Plan.dict_point(b),"halfWidth":width};var outline:=Plan.pier_outline(pier)
  if a.distance_to(b)>196 or outline.size()!=4 or outline[0].y>542 or outline[3].y>542 or outline[1].y<566 or outline[2].y<566:return {"error":"The pier must start on the shore and end in the sea."}
  next.pier=pier;return {"design":next}
 if coastal:
  var points:=Plan.room_polygon(shape) if shape.has("type") else PackedVector2Array([Plan.point(shape.a),Plan.point(shape.b)])
  for p in points:
   if p.y>545:return {"error":"The building and the yard must stay on dry land."}
 if tool in ["yard","plot"]:
  var boundary:=Plan.room_polygon(shape)
  if tool=="yard":
   for floor in Plan.plan_geometry(next).floors:
    for p in floor:
     if not in_floor(p,[boundary]):return {"error":"The yard must surround the whole building."}
  for item in next.items:
   var zone:=item_zone(next,str(item.type),Plan.point(item.point))
   if (tool=="yard" and zone=="yard") or (tool=="plot" and zone=="site"):
    if not in_floor(Plan.point(item.point),[boundary]):return {"error":"The area must hold the items placed in it."}
  var area:=[]
  for p in boundary:area.append(Plan.dict_point(p))
  next[tool]=area;return {"design":next}
 if tool in ["rail","palisadeLine","stoneLine","highStone","rampart","gateLine"]:
  return add_fence(next,tool,Plan.point(shape.a),Plan.point(shape.b))
 if tool in ["rect","round"]:
  next.rooms.append(shape);return {"design":next}
 if tool=="line":return append_wall(next,Plan.point(shape.a),Plan.point(shape.b),era)
 if tool=="partition":
  var a:=Plan.point(shape.a);var b:=Plan.point(shape.b);var samples:=ceili(a.distance_to(b)/6.0);var floors:Array=Plan.plan_geometry(next).floors
  for i in range(samples+1):
   if not in_floor(a.lerp(b,float(i)/samples),floors):return {"error":"An inner wall must stay on the building's floor."}
  next.inner.append(shape);return {"design":next}
 return {"error":"The tool has not been carried over yet."}

static func change_opening(design: Dictionary,p: Vector2,type: String,style: String) -> Dictionary:
 var next:=Plan.apply_opening(design,p,type,style)
 return {"error":"Choose a suitable wall."} if next.is_empty() else {"design":next}

static func append_wall(design: Dictionary,a: Vector2,b: Vector2,era: int) -> Dictionary:
 Aside.breathe()
 var next:=design.duplicate(true);var pending:Array=next.wallRuns;var first:=-1;var last:=-1
 for i in pending.size():
  var run:Array=pending[i]
  if run.is_empty():continue
  if first<0 and (Plan.point(run.front()).distance_to(a)<0.01 or Plan.point(run.back()).distance_to(a)<0.01):first=i
  if last<0 and (Plan.point(run.front()).distance_to(b)<0.01 or Plan.point(run.back()).distance_to(b)<0.01):last=i
 if first<0 and last<0:pending.append([Plan.dict_point(a),Plan.dict_point(b)]);return {"design":next}
 if first>=0 and last==first:
  var run:Array=pending[first].duplicate(true)
  if Plan.point(run.back()).distance_to(a)>=0.01:run.reverse()
  var area:=0.0;var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
  for i in run.size():
   var p:=Plan.point(run[i]);var q:=Plan.point(run[(i+1)%run.size()]);area+=p.cross(q)
   low=low.min(p);high=high.max(p)
  if run.size()<3 or absf(area/2)<900:return {"error":"The building needs more room left inside."}
  if maxf(high.x-low.x,high.y-low.y)>room_limit(era)*Plan.units_per_m(design)+1:return {"error":"The building exceeds the size allowed in this era."}
  for i in run.size():
   for j in range(i+2,run.size()):
    if not Plan.crosses(Plan.point(run[i]),Plan.point(run[(i+1)%run.size()]),Plan.point(run[j]),Plan.point(run[(j+1)%run.size()])).is_empty():return {"error":"Outer walls must not cross."}
  pending.remove_at(first);next.rooms.append({"type":"free","points":run});return {"design":next}
 var left:Array=[Plan.dict_point(a)]
 if first>=0:
  left=pending[first].duplicate(true)
  if Plan.point(left.back()).distance_to(a)>=0.01:left.reverse()
 var right:Array=[Plan.dict_point(b)]
 if last>=0:
  right=pending[last].duplicate(true)
  if Plan.point(right.back()).distance_to(b)>=0.01:right.reverse()
  right.reverse()
 left.append_array(right)
 for i in range(left.size()-1):
  for j in range(i+2,left.size()-1):
   if not Plan.crosses(Plan.point(left[i]),Plan.point(left[i+1]),Plan.point(left[j]),Plan.point(left[j+1])).is_empty():return {"error":"Walls must not cross."}
 var kept:=[]
 for i in pending.size():
  if i!=first and i!=last:kept.append(pending[i])
 kept.append(left);next.wallRuns=kept;return {"design":next}

# A second palette for extended yards. A narrow default lot need not fit a pergola.
static func item_options(plan:Dictionary)->Array:
 var id:=str(plan.get("id",""))
 var choices:Array=Catalog.data.choices.get(id,[])
 if not Catalog.data.yardExtras.has(id) or not plan.get("yard") is Array:return choices
 if plan.has("lotOrigin") or plan.yard!=preload("res://scripts/house_period_styles.gd").get_plan(id).get("yard"):
  return choices+Catalog.data.yardExtras[id]
 return choices

static func item_zone(design: Dictionary,type: String,p: Vector2,geometry:Dictionary={}) -> String:
 Aside.breathe()
 if not Catalog.data.itemSizes.has(type):return ""
 var id:=str(design.id);var definition:Dictionary=Catalog.data.catalog.get(id,{})
 if type=="tower" and str(definition.get("base",id))=="watchtower":return "site"
 # Reserve the performance area and public approach on both court sizes.
 var base:=id.get_slice("@",0)
 if base in ["story_circle","theater"]:
  var clearance:=145. if base=="story_circle" else 248.
  if absf(p.x-480.)-float(Catalog.data.itemSizes[type][0])*.5<clearance:return ""
 var dims:Array=Catalog.data.itemSizes[type];var half:=Vector2(float(dims[0]),float(dims[1]))/2
 var corners:=PackedVector2Array([p-half,Vector2(p.x+half.x,p.y-half.y),p+half,Vector2(p.x-half.x,p.y+half.y)])
 var coast:=str(definition.get("base",id))=="fisher" or bool(definition.get("coast",false))
 if type=="bronzeBoat" and coast:
  for corner in corners:
   if corner.y<550:return ""
  return "water" if p.y<=643 else ""
 if coast:
  for corner in corners:
   if corner.y>545:return ""
 if type=="romanTaberna" and id=="merchant_house":
  for cut in design.get("openings",[]):
   if cut.style=="tabernaFront" and p.distance_to(Plan.point(cut.point))<=26:return "house"
 if type=="bed" and id.get_slice("@",0)!="merchant_house" and definition.get("kind","")!="Homes":
  var bunkhouse:bool=(design.has("bronzeFamily") and id.get_slice("@",0) in ["forester","barracks","bronze_town"]) or (design.has("ironFamily") and id.get_slice("@",0)=="barracks")
  if not bunkhouse and not (id.get_slice("@",0)=="forester" and int(definition.get("era",0))>=1):return ""
 if geometry.is_empty():geometry=Plan.plan_geometry(design)
 # A wheel, sail axle or chimney may straddle its supporting exterior wall.
 if type in ["waterwheel","millSails","workerChimney"]:
  var outer:Array=geometry.walls.filter(func(wall):return wall.group=="outer")
  if not Plan.nearest_wall(p,outer,maxf(half.x,half.y)).is_empty():return "house"
 var enclosed:=[]
 for room in design.get("rooms",[]):enclosed.append(Plan.room_polygon(room))
 var all_floor:=true
 for corner in corners:
  if not in_floor(corner,enclosed if type=="bed" else geometry.floors):all_floor=false;break
 var machine:=type in Catalog.data.machineItems
 if Furniture.known(type) or machine:
  var choices: Array=Catalog.data.choices.get(id,[]) if machine else item_options(design)
  if type not in choices:return ""
  if all_floor!=(machine or type in Furniture.INDOORS):return ""
  var rect:=Rect2(p-half,2.*half)
  for wall in geometry.walls:
   if crosses_rect(wall.a,wall.b,rect):return ""
  for opening in design.get("openings",[]):
   if opening.get("type")!="door":continue
   var clearance:=27.
   if machine:
    var unit:=Plan.units_per_m(design)
    clearance=maxf(.95*unit,.5*float(opening.get("spanPx",0))+.25*unit)
   if rect.grow(clearance).has_point(Plan.point(opening.point)):return ""
  var stairs:Variant=design.get("stairs")
  if stairs==null and design.get("upper") is Dictionary:stairs=design.upper.get("stairs")
  if stairs is Dictionary and stairs.has("start") and stairs.has("end"):
   for leg in Plan.stair_segments(stairs):
    if crosses_rect(leg[0],leg[1],rect.grow(.8*Plan.units_per_m(design) if stairs.get("alongWall",false) else 15.)):return ""
  var passage:Array=design.get("coveredPassage",[])
  if type!="wovenCarpet":
   for i in range(1,passage.size()):
    if crosses_rect(Plan.point(passage[i-1]),Plan.point(passage[i]),rect.grow(34.)):return ""
  if not all_floor:
   # The editor and households use the same path drawn by the yard renderer.
   # Geometry belongs to this one placement search, so route it only once.
   if not geometry.has("entranceRoutes"):geometry.entranceRoutes=preload("res://scripts/house_domestic_yard.gd").paths(design)
   for route in geometry.entranceRoutes:
    if crosses_rect(route.start,route.end,rect.grow(28.)):return ""
   if design.get("lotGate") is Dictionary:
    var gate:=Plan.point(design.lotGate)
    for opening in design.get("openings",[]):
     if opening.get("type")=="door" and opening.get("group")!="inner":
      if crosses_rect(gate,Plan.point(opening.point),rect.grow(21.)):return ""
   for edge in design.get("fences",[]):
    if crosses_rect(Plan.point(edge.a),Plan.point(edge.b),rect):return ""
 if all_floor:return "house"
 if type=="bed":return ""
 for pair in [["plot","site"],["yard","yard"]]:
  var data:Variant=design.get(pair[0])
  if not data is Array or data.size()<3:continue
  var area:=PackedVector2Array()
  for q in data:area.append(Plan.point(q))
  var fits:=true
  for corner in corners:
   if not in_floor(corner,[area]):fits=false;break
  if not fits:continue
  if type in Furniture.OUTDOORS:
   if not Geometry2D.clip_polygons(corners,area).is_empty():continue
   if geometry.floors.any(func(f):return not Geometry2D.intersect_polygons(corners,f).is_empty()):return ""
  if pair[1]=="site":return "site"
  for floor in geometry.floors:
   for corner in corners:
    if in_floor(corner,[floor]):return ""
   for q in floor:
    if in_floor(q,[corners]):return ""
   for a in Plan.edges(corners):
    for b in Plan.edges(floor):
     if not Plan.crosses(a.a,a.b,b.a,b.b).is_empty():return ""
  return "yard"
 return ""

static func crosses_rect(a:Vector2,b:Vector2,rect:Rect2)->bool:
 if rect.has_point(a) or rect.has_point(b):return true
 var points:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
 for i in 4:
  if Geometry2D.segment_intersects_segment(a,b,points[i],points[(i+1)%4])!=null:return true
 return false

static func fits_items(items:Array,type:String,at:Vector2,skip:=-1)->bool:
 Aside.breathe()
 var size:Array=Catalog.data.itemSizes[type]
 for i in items.size():
  if i==skip:continue
  var other:String=items[i].type
  if not Furniture.known(type) and not Furniture.known(other) and type not in Catalog.data.machineItems and other not in Catalog.data.machineItems:continue
  var dims:Array=Catalog.data.itemSizes.get(other,[20,20])
  var delta:=(at-Plan.point(items[i].point)).abs()
  if delta.x*2<size[0]+dims[0] and delta.y*2<size[1]+dims[1]:return false
 return true

static func place_item(design: Dictionary,type: String,p: Vector2,snap_on:=true) -> Dictionary:
 if not Catalog.data.itemSizes.has(type):return {"error":"Unknown item."}
 var target:=Plan.grid(p,snap_on,false,sheet_for(design));var next:=design.duplicate(true);var items:Array=next.items
 for i in items.size():
  if Plan.point(items[i].point).distance_to(target)<15:items.remove_at(i);return {"design":next}
 if item_zone(next,type,target).is_empty():return {"error":"The item must fit on the floor or in the yard."}
 if not fits_items(items,type,target):return {"error":TranslationServer.translate("Another fixture is in the way.")}
 items.append({"type":type,"point":Plan.dict_point(target)});return {"design":next}

static func move_item(design: Dictionary,index: int,p: Vector2,snap_on:=true) -> Dictionary:
 if index<0 or index>=design.get("items",[]).size():return {"error":"The item is missing."}
 var next:=design.duplicate(true);var target:=Plan.grid(p,snap_on,false,sheet_for(design));var type:=str(next.items[index].type)
 if item_zone(next,type,target).is_empty():return {"error":"The item must fit on the floor or in the yard."}
 if not fits_items(next.items,type,target,index):return {"error":TranslationServer.translate("Another fixture is in the way.")}
 next.items[index].point=Plan.dict_point(target);return {"design":next}

static func item_at(design: Dictionary,p: Vector2) -> int:
 var items:Array=design.get("items",[])
 for i in range(items.size()-1,-1,-1):
  var item:Dictionary=items[i];var dims:Array=Catalog.data.itemSizes.get(item.type,[0,0]);var center:=Plan.point(item.point)
  if absf(p.x-center.x)<=float(dims[0])/2+3 and absf(p.y-center.y)<=float(dims[1])/2+3:return i
 return -1

static func add_fence(design: Dictionary,kind: String,a: Vector2,b: Vector2) -> Dictionary:
 Aside.breathe()
 var next:=design.duplicate(true);var anchors:=[]
 for fence in next.get("fences",[]):
  if fence.kind!="gateLine":anchors.append(Plan.point(fence.a));anchors.append(Plan.point(fence.b))
 if kind in ["palisadeLine","stoneLine","highStone","rampart"]:
  for item in next.get("items",[]):
   if item.type=="tower":anchors.append(Plan.point(item.point))
 for p in anchors:
  if a.distance_to(p)<17:a=p;break
 for p in anchors:
  if b.distance_to(p)<17:b=p;break
 if a.distance_to(b)<=11:return {"error":"The wall or fence is too short."}
 next.fences.append({"a":Plan.dict_point(a),"b":Plan.dict_point(b),"kind":kind});return {"design":next}

static func erase_at(design: Dictionary,p: Vector2) -> Dictionary:
 Aside.breathe()
 var geometry:=Plan.plan_geometry(design);var next:=design.duplicate(true);var key:="";var index:=-1;var side:=-1
 var spans:=[]
 for wall in geometry.walls:
  for span in Plan.split_wall(wall,design):
   if span.has("opening"):spans.append(span)
 var aperture:=Plan.nearest_wall(p,spans,10)
 if not aperture.is_empty():
  key="openings";index=design.openings.find(aperture.edge.opening)
 if key.is_empty():
  index=item_at(design,p)
  if index>=0:key="items"
 if key.is_empty():
  var hit:=Plan.nearest_wall(p,geometry.walls,13)
  if not hit.is_empty():
   var wall:Dictionary=hit.edge
   if wall.group=="inner":
    for i in design.inner.size():
     if owns_span(wall,Plan.point(design.inner[i].a),Plan.point(design.inner[i].b)):key="inner";index=i;break
   else:
    for i in design.rooms.size():
     var edges:=Plan.edges(Plan.room_polygon(design.rooms[i]))
     for j in edges.size():
      if owns_span(wall,edges[j].a,edges[j].b):key="rooms";index=i;side=-1 if design.rooms[i].type=="round" else j;break
     if not key.is_empty():break
    if key.is_empty():
     for i in design.wallRuns.size():
      var run:Array=design.wallRuns[i]
      for j in range(run.size()-1):
       if owns_span(wall,Plan.point(run[j]),Plan.point(run[j+1])):key="wallRuns";index=i;side=j;break
      if not key.is_empty():break
 if key.is_empty():
  var gates:=[];var all:=[]
  for fence in design.get("fences",[]):
   var edge:Dictionary={"a":Plan.point(fence.a),"b":Plan.point(fence.b),"source":fence}
   all.append(edge)
   if fence.kind=="gateLine":gates.append(edge)
  var hit:=Plan.nearest_wall(p,gates,13)
  if hit.is_empty():hit=Plan.nearest_wall(p,all,13)
  if not hit.is_empty():key="fences";index=design.fences.find(hit.edge.source)
 if key.is_empty() and design.get("pier") is Dictionary:
  var outline:=Plan.pier_outline(design.pier)
  if outline.size()>=3 and Plan.inside(p,outline):key="pier"
 if key.is_empty():
  for name in ["plot","yard"]:
   if design.get(name) is Array:
    var poly:=PackedVector2Array()
    for q in design[name]:poly.append(Plan.point(q))
    if not Plan.nearest_wall(p,Plan.edges(poly),12).is_empty():key=name;break
 if key.is_empty():return {"error":"Choose an element to delete or the edge of the area."}
 if key in ["plot","yard","pier"]:next[key]=null
 else:next[key].remove_at(index)
 if key=="rooms" and side>=0:
  var outline:=Plan.room_polygon(design.rooms[index]);var run:=[]
  for i in range(side+1,outline.size()):run.append(Plan.dict_point(outline[i]))
  for i in range(side+1):run.append(Plan.dict_point(outline[i]))
  next.wallRuns.append(run)
 elif key=="wallRuns":
  var run:Array=design.wallRuns[index]
  var before:=run.slice(0,side+1);var after:=run.slice(side+1)
  if before.size()>1:next.wallRuns.append(before)
  if after.size()>1:next.wallRuns.append(after)
 if key in ["rooms","inner","wallRuns"]:
  var remaining:=Plan.plan_geometry(next);var kept:=[]
  for opening in design.openings:
   var eligible:=[]
   for wall in remaining.walls:
    if wall.group==opening.group:eligible.append(wall)
   if not Plan.nearest_wall(Plan.point(opening.point),eligible,2).is_empty():kept.append(opening)
  next.openings=kept
  var finish_keep:=[]
  for finish in design.get("wallFinishes",[]):
   for wall in remaining.walls:
    if wall.group!=finish.group:continue
    var a:Vector2=wall.a;var b:Vector2=wall.b;var line:=b-a;var length:=line.length()
    if length<0.000001:continue
    var p1:=Plan.point(finish.a);var p2:=Plan.point(finish.b)
    if absf(line.cross(p1-a))/length>0.08 or absf(line.cross(p2-a))/length>0.08:continue
    var t1:float=(p1-a).dot(line)/(length*length);var t2:float=(p2-a).dot(line)/(length*length)
    if clampf(maxf(t1,t2),0,1)-clampf(minf(t1,t2),0,1)>0.000001:finish_keep.append(finish);break
  next.wallFinishes=finish_keep
  if key=="rooms":
   var enclosed:=[]
   for room in next.rooms:enclosed.append(Plan.room_polygon(room))
   var items:=[]
   for item in next.items:
    if item.type!="bed" or in_floor(Plan.point(item.point),enclosed):items.append(item)
   next.items=items
 return {"design":next}

static func owns_span(wall: Dictionary,a: Vector2,b: Vector2) -> bool:
 return Plan.closest(wall.a,a,b).distance_to(wall.a)<0.1 and Plan.closest(wall.b,a,b).distance_to(wall.b)<0.1

static func paint_wall(design: Dictionary,p: Vector2,finish: String) -> Dictionary:
 var hit:=Plan.nearest_wall(p,Plan.plan_geometry(design).walls,19.0)
 if hit.is_empty():return {"error":"Choose the wall whose material you want to change."}
 var edge:Dictionary=hit.edge;var next:=design.duplicate(true);var kept:=[]
 for existing in design.get("wallFinishes",[]):
  var a:=Plan.point(existing.a);var b:=Plan.point(existing.b)
  var same:bool=existing.group==edge.group and ((a.distance_to(edge.a)<0.01 and b.distance_to(edge.b)<0.01) or (a.distance_to(edge.b)<0.01 and b.distance_to(edge.a)<0.01))
  if not same:kept.append(existing)
 kept.append({"a":Plan.dict_point(edge.a),"b":Plan.dict_point(edge.b),"group":edge.group,"finish":finish});next.wallFinishes=kept;return {"design":next}
