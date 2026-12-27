extends RefCounted

# The same airframe is used in transit and at the hangar. The gear and full
# propeller discs lie within the wing, tail and nose bounds in plan view.
const Vehicles=preload("res://scripts/freight_vehicles.gd")
const Edit=preload("res://scripts/house_plan_edit.gd")
const Plan=Edit.Plan
const MAX_SCALE:=2.14

static func footprint(at:Vector2,scale:float,heading:float)->Rect2:
 var box:=Vehicles.mesh_for("plane").get_aabb()
 var bounds:=Rect2(at,Vector2.ZERO)
 for n in 8:
  var p:=box.get_endpoint(n).rotated(Vector3.UP,heading)
  bounds=bounds.expand(at+Vector2(p.x,p.z)*(.48*scale*Plan.PX_PER_M))
 return bounds

static func polygon(rect:Rect2)->PackedVector2Array:
 return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

static func fits(plan:Dictionary,item:Dictionary,rect:Rect2,floors:Array,grounds:Array)->bool:
 var outline:=polygon(rect)
 for boundary:PackedVector2Array in grounds:
  if not Geometry2D.clip_polygons(outline,boundary).is_empty():return false
 for room:PackedVector2Array in floors:
  if Geometry2D.intersect_polygons(outline,room).is_empty():continue
  if not Geometry2D.clip_polygons(outline,room).is_empty():return false
 for wall in plan.get("inner",[])+plan.get("fences",[]):
  if Edit.crosses_rect(Plan.point(wall.a),Plan.point(wall.b),rect):return false
 for cut in plan.get("openings",[]):
  if cut.type=="door" and rect.grow(27.).has_point(Plan.point(cut.point)):return false
 for prop:Dictionary in plan.get("items",[]):
  if is_same(prop,item):continue
  var dims:Array=Edit.Catalog.data.itemSizes.get(prop.type,[64.,64.])
  var size:=Vector2(dims[0],dims[1])
  if rect.intersects(Rect2(Plan.point(prop.point)-size*.5,size)):return false
 return true

static func park(parent:Node3D,at:Vector3,plan:Dictionary,item:Dictionary)->Node3D:
 var heading:=0. if item.get("parkNoseFront",false) else -PI*.5
 var centre:=Plan.point(item.point)
 var floors:=[]
 var grounds:=[]
 for area in ["yard","plot"]:
  if not plan.get(area) is Array or plan[area].size()<3:continue
  var shape:=PackedVector2Array()
  for p in plan[area]:shape.append(Plan.point(p))
  grounds.append(shape)
 for room in plan.get("rooms",[]):floors.append(Plan.room_polygon(room))
 # Catalogue yards and existing edited plots can be substantially smaller
 # than the new hangars. Leave the saved anchor and all other fittings intact.
 for size:float in [MAX_SCALE,1.8,1.45,1.18,.97,.82]:
  if not fits(plan,item,footprint(centre,size,heading).grow(6.),floors,grounds):continue
  var rig:=Node3D.new()
  rig.name="ParkedAircraft"
  rig.position=at
  rig.rotation.y=heading
  rig.scale=Vector3.ONE*size
  parent.add_child(rig)
  Vehicles.assemble(rig,"air",6,true)
  return rig
 return null
