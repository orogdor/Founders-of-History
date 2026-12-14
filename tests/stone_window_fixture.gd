extends SceneTree

var checks:=0
var failures:=0
func _initialize()->void:begin.call_deferred()

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)

func roof_blocks(model:Node3D,a:Vector3,b:Vector3)->bool:
 for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not node.get_meta("house_roof",false) or node.mesh==null:continue
  var box:=node.get_aabb()
  var alpha:=node.to_local(model.to_global(a))
  var beta:=node.to_local(model.to_global(b))
  if not box.intersects_segment(alpha,beta):continue
  for surface in node.mesh.get_surface_count():
   var arrays:Array=node.mesh.surface_get_arrays(surface)
   var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var count:=indices.size() if not indices.is_empty() else points.size()
   for i in range(0,count-2,3):
    var x:=points[indices[i] if not indices.is_empty() else i]
    var y:=points[indices[i+1] if not indices.is_empty() else i+1]
    var z:=points[indices[i+2] if not indices.is_empty() else i+2]
    var hit=Geometry3D.segment_intersects_triangle(alpha,beta,x,y,z)
    if hit!=null:
     print("ROOF_HIT ", node.name, " ", model.to_local(node.to_global(hit)), " ray ", a," ",b)
     return true
 return false

func begin()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()<2 or not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 var ext:=GDExtensionManager.load_extension("res://addons/terrain_3d/terrain.gdextension")
 if ext!=OK and not ClassDB.class_exists("Terrain3D"):quit(6);return
 var Period:=load("res://scripts/house_period_styles.gd")
 var Plan:=load("res://scripts/house_plan_geometry.gd")
 var Model:=load("res://scripts/house_plan_model.gd")
 var View:=load("res://scripts/detail_view.gd")
 var Lights:=load("res://scripts/detail_lights.gd")
 if [Period,Plan,Model,View,Lights].any(func(script):return script==null or not script.can_instantiate()):quit(7);return
 var phase: String=args[1]
 var after:=phase=="after"
 var stock:Dictionary=Period.get_plan("house").duplicate(true)
 var roundish:=stock.duplicate(true)
 roundish.openings.append({"type":"window","group":"outer","point":{"x":311,"y":310},"style":"hole"})
 roundish.openings.append({"type":"window","group":"outer","point":{"x":649,"y":310},"style":"slit"})
 var rect:=stock.duplicate(true)
 rect.rooms=[{"type":"rect","a":{"x":300,"y":170},"b":{"x":665,"y":475}}]
 rect.openings=[{"type":"door","group":"outer","point":{"x":520,"y":475},"style":"hide"},{"type":"window","group":"outer","point":{"x":300,"y":300},"style":"hole"}]
 var ell:=rect.duplicate(true)
 ell.rooms.append({"type":"rect","a":{"x":660,"y":170},"b":{"x":800,"y":320}})
 ell.openings.append({"type":"window","group":"outer","point":{"x":800,"y":236},"style":"slit"})
 var detail:Node3D=View.new()
 root.add_child(detail)
 var shell_root:=Node3D.new();detail.add_child(shell_root);detail.building_root=shell_root
 var buildings:Array=[]
 for id in 4:
  var plan:Dictionary=[roundish,stock,rect,ell][id]
  var wrapper:Node3D=detail.create_designed_building("house",0,plan,1,1)
  check(wrapper!=null,"native detail renderer returns a valid Stone Age house wrapper")
  wrapper.name="Building_"+str(id);wrapper.position=Vector3(id*12.,0.,0.);shell_root.add_child(wrapper)
  var raw:Node3D=wrapper.get_child(0)
  if after:
   var window_count:int=[2,0,1,2][id]
   check(raw.find_children("StoneWindowHead*","MeshInstance3D",true,false).size()==window_count,"one header per real aperture for variant "+str(id))
   check(raw.find_children("StoneWindowSill*","MeshInstance3D",true,false).size()==window_count,"one sill per real aperture for variant "+str(id))
   check(raw.find_children("StoneWindowJamb*","MeshInstance3D",true,false).size()==window_count*2,"two fitted jambs per real aperture for variant "+str(id))
   var plan_origin:Vector2=Model.PlanCollision.origin(plan)
   var geo:Dictionary=Plan.plan_geometry(plan)
   var fac:=load("res://scripts/house_facade_details.gd")
   for opening:Dictionary in plan.openings:
    if opening.type!="window":continue
    var hit:Dictionary=Plan.nearest_wall(Plan.point(opening.point),geo.walls,2.1)
    if hit.is_empty():continue
    var normal:Vector2=fac.exterior(hit.edge,geo.floors)
    var tangent:=normal.orthogonal()
    var c:Vector2=(Vector2(hit.point)-plan_origin)/Plan.PX_PER_M
    var band:Vector2=Plan.window_span(0,opening.style)
    for margin in [-.054,.0,.054]:
     var ray_center:=c+tangent*float(margin)
     var a:=ray_center+normal*.62
     var b:=ray_center-normal*.35
     check(not roof_blocks(raw,Vector3(a.x,band.y-.08,a.y),Vector3(b.x,band.y-.08,b.y)),"real roof mesh leaves aperture clear near its head for variant "+str(id))
  buildings.append({"type":"house","ready":true,"hp":100,"houseDesignV354":plan})
 var light_layer:Node3D=Lights.new();detail.add_child(light_layer)
 light_layer.add_windows(buildings,Color("ffab50"))
 var camera:=Camera3D.new();root.add_child(camera);camera.current=true
 var selected:Node3D=shell_root.get_child(0).get_child(0)
 # model fit derives the camera transform
 camera.position=selected.to_global(Vector3(-3.02,1.03,0.12))
 camera.look_at(selected.to_global(Vector3(1.0,0.84,-.03)))
 camera.fov=52.
 if after:
  check(light_layer.windows.is_empty(),"no opaque emissive panel at any Stone Age aperture")
  check(light_layer.interior_sources.size()==4,"one interior source per real hearth, including windowless stock")
  for hearth:Dictionary in light_layer.interior_sources:hearth.activity=1.0
  light_layer.update_interiors(.23,1.0,12.)
  check(light_layer.interior_pool.size()<=4,"camera-local interior light budget")
  var lamp:OmniLight3D=light_layer.interior_pool[0]
  check(is_instance_valid(lamp) and lamp.visible and lamp.light_energy>.6,"an active hearth is physically lighting the room")
  check(lamp.omni_range<5.8,"the light does not flood the whole street")
  check(lamp.global_position.distance_to(selected.to_global(Vector3((471.-480.)/Plan.PX_PER_M,.60,1./Plan.PX_PER_M)))<.10,"light sits over the plan hearth, inside the wall")
  camera.position=Vector3(-100.,5.,0.)
  light_layer.update_interiors(.23,1.0,12.)
  check(not lamp.visible,"moving away releases the local light")
  camera.position=selected.to_global(Vector3(-3.02,1.03,.12))
  camera.look_at(selected.to_global(Vector3(1.0,.84,-.03)))
  light_layer.update_interiors(.23,1.0,12.)
  var fake:=[{"start":Vector2.ZERO,"axis":Vector2.RIGHT,"length":.4,"height":1.39,"window":true}]
  check(is_equal_approx(Model.stone_window_roof_lift(Vector3(.2,.8,.42),fake),1.39),"roof rises above the projecting header")
  check(is_equal_approx(Model.stone_window_roof_lift(Vector3(2.,.8,.42),fake),.8),"roof away from window retains its original eave")
 else:
  check(light_layer.windows.size()==3,"baseline reproduces three houses with opaque window panels")
  for window:Dictionary in light_layer.windows:window.node.show()

 if DisplayServer.get_name()!="headless" and args.size()>2:
  var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#16262c")
  env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#aab2d3");env.ambient_light_energy=.42
  var world:=WorldEnvironment.new();world.environment=env;root.add_child(world)
  var floor:=MeshInstance3D.new();var ground:=PlaneMesh.new();ground.size=Vector2(45,28);floor.mesh=ground;floor.position.y=-.065
  var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#3b4533");floor.material_override=mat;root.add_child(floor)
  var moon:=DirectionalLight3D.new();moon.light_color=Color("#bac8ed");moon.light_energy=.24
  moon.rotation_degrees=Vector3(-27,-24,0);moon.shadow_enabled=true;root.add_child(moon)
  for i in 12:await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(args[2]+"/"+phase+"-aken.png")==OK,"window screenshot produced")
  camera.position=selected.to_global(Vector3(-.25,1.35,.72))
  camera.look_at(selected.to_global(Vector3(-.25,.25,-.24)))
  for i in 3:await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(args[2]+"/"+phase+"-seest.png")==OK,"physical interior screenshot produced")
 print("STONE_WINDOW_FIXTURE phase=",phase," checks=",checks," failures=",failures)
 Model.clear_cache()
 quit(0 if failures==0 else 1)
