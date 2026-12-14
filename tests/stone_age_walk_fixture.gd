extends SceneTree

var checks:=0
var failures:=0
const WIDTH:=.12

class TestNavigation extends RefCounted:
 func passable(_x:float,_z:float)->bool:return true
class TestCliffs extends RefCounted:
 func blocks(_p:Vector2)->bool:return false
class TestHost extends Node3D:
 var camera:Camera3D
 var camera_target:=Vector3.ZERO
 var detail_root:Node3D
 var game_hud:Control
 var selected:=Vector2i(1,1)
 var player:=Vector2i(1,1)
 var battle_view:Node3D
 var detail_mode:=true
 var detail_inspection:=false
 var mythic_world:Node
 var cliff_ground=TestCliffs.new()
 var detail_pick_heights:Dictionary={}
 var game={"ages":[0],"cities":[{"c":1,"r":1,"team":0,"economy":{"buildings":[]}}]}
 var zoom:=45.
 var nav=TestNavigation.new()
 var reveal_all:=true
 var graphics_soldier_names:=false
 var grid:Array=[]
 func detail_rendered_height(x:float,z:float)->float:return x*.007+z*.012+.13
 func river_navigation_for(_x:int,_z:int,_heights:Array)->RefCounted:return nav
 func update_camera()->void:pass
 func update_status(_text:String)->void:pass

func _initialize()->void:run.call_deferred()
func expect(b:bool,what:String)->void:
 checks+=1
 if not b:failures+=1;printerr("FAIL ",what)

func walk(walker:Node,direction:Vector2,frames:int,run_fast:=false)->void:
 walker.yaw=atan2(-direction.x,-direction.y)
 for frame in frames:walker.step(1./60.,Vector2(0.,1.),run_fast)

func trace(shape:Node3D,origin:Vector3,target:Vector3)->String:
 for mesh_node:MeshInstance3D in shape.find_children("*","MeshInstance3D",true,false):
  if mesh_node.mesh==null or mesh_node.name.begins_with("HouseFloor") or mesh_node.get_meta("yard_fitting",false):continue
  var pose:=mesh_node.global_transform.affine_inverse()
  var a:=pose*origin;var b:=pose*target
  if mesh_node.get_aabb().intersects_segment(a,b)==null:continue
  for s in mesh_node.mesh.get_surface_count():
   var arrays:=mesh_node.mesh.surface_get_arrays(s)
   var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices=arrays[Mesh.ARRAY_INDEX]
   var count:int=indices.size() if indices!=null and not indices.is_empty() else positions.size()
   if count%3!=0:continue
   for n in range(0,count,3):
    var i:int=indices[n] if indices!=null and not indices.is_empty() else n
    var j:int=indices[n+1] if indices!=null and not indices.is_empty() else n+1
    var k:int=indices[n+2] if indices!=null and not indices.is_empty() else n+2
    if Geometry3D.segment_intersects_triangle(a,b,positions[i],positions[j],positions[k])!=null:return str(mesh_node.name)
 return ""

func dict_pt(v:Vector2)->Dictionary:
 return {"x":v.x,"y":v.y}

func rectangle(a:Vector2,b:Vector2)->Dictionary:
 return {"type":"rect","a":dict_pt(a),"b":dict_pt(b)}

func custom(stock:Dictionary,rooms:Array,at:Vector2,style:String)->Dictionary:
 var d:=stock.duplicate(true)
 d.rooms=rooms;d.openings=[{"type":"door","group":"outer","point":dict_pt(at),"style":style}]
 d.items=[];d.yard=null
 return d

func run()->void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 var Grid=load("res://scripts/campaign_grid.gd")
 var Period=load("res://scripts/house_period_styles.gd")
 var Detail=load("res://scripts/detail_view.gd")
 var Walker=load("res://scripts/fpv_walker.gd")
 var Collision=load("res://scripts/house_collision.gd")
 var Plan=load("res://scripts/house_plan_geometry.gd")
 var PlanCollision=load("res://scripts/house_plan_collision.gd")
 var PlanModel=load("res://scripts/house_plan_model.gd")
 var Facade=load("res://scripts/house_facade_details.gd")
 if [Period,Detail,Walker,Collision,Plan,PlanCollision,PlanModel,Facade,Grid].any(func(r):return r==null or not r.can_instantiate()):
  quit(6);return
 Grid.set_size(Vector2i(12,10))
 var host:=TestHost.new();host.grid.resize(Grid.COLS*Grid.ROWS);host.grid.fill({});root.add_child(host)
 host.camera=Camera3D.new();host.add_child(host.camera);host.camera.current=true
 var detail:Node3D=Detail.new();host.detail_root=detail;host.add_child(detail)
 detail.set_process(false);detail.heights=[];detail.heights.resize(81);detail.heights.fill(2.)
 var main:Node=Walker.new();main.host=host;host.add_child(main)
 var stock:Dictionary=Period.get_plan("house")
 var rect:=rectangle(Vector2(289,180),Vector2(664,410))
 var wing:=rectangle(Vector2(289,410),Vector2(479,553))
 var free:={"type":"free","points":[{"x":290,"y":220},{"x":348,"y":158},{"x":640,"y":182},{"x":691,"y":386},{"x":470,"y":461},{"x":306,"y":412}]}
 var angled:=custom(stock,[free],Vector2(580.5,423.5),"plank");angled.siteShape=1;angled.roofForm="hip"
 var cases:=[
  {"name":"stock round hide","design":stock,"saved":{},"yaw":0.0,"scale":Vector3.ONE},
  {"name":"edited round arched","design":custom(stock,stock.rooms,Vector2(480,479),"arched"),"yaw":.61,"scale":Vector3.ONE},
  {"name":"rect longitudinal plank","design":custom(stock,[rect],Vector2(480,410),"plank"),"yaw":1.09,"scale":Vector3.ONE},
  {"name":"rect gable offset wattle","design":custom(stock,[rect],Vector2(664,271),"wattle"),"yaw":.48,"scale":Vector3(.96,1.,1.02)},
  {"name":"L wing double","design":custom(stock,[rect,wing],Vector2(407,553),"double"),"yaw":-.65,"scale":Vector3.ONE},
  {"name":"free hipped diagonal","design":angled,"yaw":.3,"scale":Vector3.ONE}]
 for q:Dictionary in cases:
  var plan:Dictionary=q.design
  var saved:Dictionary=q.get("saved",plan)
  var model:Node3D=detail.create_designed_building("house",0,saved)
  expect(is_instance_valid(model),q.name+" native model")
  if not is_instance_valid(model):continue
  model.position=Vector3(0,host.detail_rendered_height(0,0),0);model.rotation.y=q.yaw;model.scale=q.scale
  detail.add_child(model)
  var b:Dictionary={"type":"house","x":0.,"z":0.,"ready":true,"hp":100.,"buildingRotationV228":q.yaw,"houseDesignV354":saved}
  if q.scale!=Vector3.ONE:b.shellScale=[q.scale.x,q.scale.y,q.scale.z]
  host.game.cities[0].economy.buildings=[b]
  var geometry:Dictionary=Plan.plan_geometry(plan)
  var p:Vector2=Plan.point(plan.openings[0].point)
  var ls:Dictionary=Plan.nearest_wall(p,geometry.walls)
  expect(not ls.is_empty(),q.name+" opening on physical wall")
  if ls.is_empty():model.free();continue
  var side:Vector2=Facade.exterior(ls.edge,geometry.floors)
  var along:=Vector2(side.y,-side.x)
  var raw:=model.get_child(0) as Node3D
  var origin:Vector2=PlanCollision.origin(plan)
  var offset_plan:Vector2=(Vector2(ls.point)-origin)/Plan.PX_PER_M
  var at:Vector3=raw.to_global(Vector3(offset_plan.x,0.,offset_plan.y))
  var heading:Vector3=raw.global_transform.basis*Vector3(side.x,0,side.y)
  var tangent:Vector3=raw.global_transform.basis*Vector3(along.x,0,along.y)
  var outward:=Vector2(heading.x,heading.z).normalized()
  var cross:=Vector2(tangent.x,tangent.z).normalized()
  var door:=Vector2(at.x,at.z)
  for offset:float in [-WIDTH,0.,WIDTH]:
   var start:=door+outward*1.35+cross*offset
   if main.active:main.exit_walking()
   expect(main.place_at(start.x,start.y),q.name+" place walker")
   walk(main,-outward,53)
   var walked_out:=Vector2(main.pos.x,main.pos.z)
   expect((walked_out-door).dot(outward)<-.68,q.name+" crosses inward, offset "+str(offset)+" position "+str(walked_out-door)+" dir "+str(outward))
   main.velocity=Vector3.ZERO
   walk(main,outward,66)
   expect((Vector2(main.pos.x,main.pos.z)-door).dot(outward)>.65,q.name+" crosses outward, offset "+str(offset))
  var sample_p:=p
  # Pick a definitely solid outer span, not just the nearest corner.
  for wall:Dictionary in geometry.walls:
   if wall.group!="outer":continue
   for span:Dictionary in Plan.split_wall(wall,plan):
    var mid:Vector2=span.a.lerp(span.b,.5)
    if span.get("type","")!="door" and mid.distance_to(p)>80:
     sample_p=mid;break
   if sample_p.distance_to(p)>80:break
  var solid:Vector2=(sample_p-origin)/Plan.PX_PER_M
  var sample_at:Vector3=raw.to_global(Vector3(solid.x,0.,solid.y))
  expect(main.blocked(sample_at.x,sample_at.z),q.name+" wall remains solid at plan "+str(sample_p))
  for lateral:float in [-WIDTH,0.,WIDTH]:
   for height:float in [.19,1.18,1.49,1.67]:
    var center:=at+Vector3(cross.x,height,cross.y)*Vector3(lateral,1.,lateral)
    var direction:=Vector3(outward.x,0.,outward.y)
    var obstruction:=trace(model,center+direction*.75,center-direction*.59)
    expect(obstruction.is_empty(),q.name+" physical opening clear at "+str(height)+"m, "+str(lateral)+" offset: "+obstruction)
  model.free()
 if main.active:main.exit_walking()
 host.free()
 PlanModel.clear_cache()
 await process_frame
 print("STONE_AGE_WALK checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)
