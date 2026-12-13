extends SceneTree
const S:=Vector2(4.5,3.9)
var Grid:Script
var Terrain:Script
var Rivers:Script
var Visual:Script
var Vol:Script
var World:Script
var Meshes:Script
var Ocean:Script
var Land:Script
var Mater:Script
var Coast:Script
var Viewer:Script
var Covers:Script
var colors:=[Color("#64814a"),Color("#727b49"),Color("#66834b")]
var checks:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func expect(b:bool,what:String)->void:
 checks+=1
 if not b:failed+=1;printerr("FAIL ",what)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()<3 or not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 Grid=load("res://scripts/campaign_grid.gd")
 World=load("res://scripts/world_terrain.gd")
 Rivers=load("res://scripts/world_rivers.gd")
 Vol=load("res://scripts/natural_estuary.gd")
 Visual=load("res://scripts/visual_elevation.gd")
 Meshes=load("res://scripts/visual_river.gd")
 Land=load("res://scripts/detail_landscape.gd")
 Ocean=load("res://scripts/detail_ocean.gd")
 Terrain=load("res://scripts/detail_terrain.gd")
 Mater=load("res://scripts/detail_ground_material.gd")
 Coast=load("res://scripts/coastal_habitats.gd")
 Covers=load("res://scripts/detail_ground_cover.gd")
 if [Grid,World,Rivers,Vol,Visual,Meshes,Land,Ocean,Terrain,Mater,Coast].any(func(x):return x==null or not x.can_instantiate()):
  quit(6);return
 var draws:=DisplayServer.get_name()!="headless"
 if draws:
  Mater.request_assets();Mater.finish_requests()
 var size:=Vector2i(132,99)
 var Setup:=load("res://scripts/match_setup.gd")
 var Continent:=load("res://scripts/continent_world.gd")
 var Geography:=load("res://scripts/world_geography.gd")
 var seeds:Array=[4242,1189,1517,7313,92011,360053]
 if args[2]!="all":seeds=[int(args[2])]
 var picks:Dictionary={}
 for seed:int in seeds:
  Grid.set_size(size)
  var started:=Time.get_ticks_msec()
  var world:Dictionary=Continent.new(seed).generate()
  Setup.resize_world(world,size)
  var cells:Array=[]
  for i in world.heights.size():
   var height:float=world.heights[i]
   var cell:=Vector2i(i%size.x,int(float(i)/size.x))
   var pos:Vector2=Grid.center(cell.x,cell.y)
   cells.append({"c":cell.x,"r":cell.y,"h":height,"land":height>=1.,"mountain":height>30.,"legacyBiomeV250":true,"biome":"hills" if height>30. else "forest" if height>=1. else "sea","x":pos.x,"z":pos.y})
  Geography.drainage(cells,seed,[],true,false)
  Geography.lake_outlets(cells,seed,[])
  var h:PackedFloat32Array=World.samples(cells)
  var g:Dictionary=Rivers.prepare(cells,seed)
  var counts:=[0,0,0];var total:=0
  var missed:=0;var overlaps:=0;var fallback:=0;var dry_exit:=0;var shore_deviation:=0.
  var selection:Dictionary={}
  for source:Dictionary in g.sources:
   var target:Dictionary=Rivers.cell_at(cells,source.riverTo)
   if target.is_empty() or bool(target.land):continue
   total+=1
   var opts:Array=Rivers.marine_outlets(cells,h,source.c,source.r,g,0)
   if opts.size()>4:overlaps+=1
   var matching:Dictionary={}
   for q:Dictionary in opts:
    if int(q.id)==Rivers.index_of(source):
     matching=q;break
   if matching.is_empty():
    missed+=1
    var m:Vector2=Rivers.mouth(cells,h,source,target)
    var toward:Vector2=Grid.center(target.c,target.r)
    print("ESTUARY_ATLAS_NO_VISIBLE_MOUTH ",source.c,",",source.r," -> ",target.c,",",target.r," end=",m," endpoint_height=",Visual.base(h,m.x,m.y,seed)," target_height=",Visual.base(h,toward.x,toward.y,seed))
    continue
   var station:Vector2=matching.origin
   var axis:Vector2=matching.axis
   var kind:int=matching.shape
   counts[kind]+=1
   var here:float=Visual.base(h,station.x,station.y,seed)
   shore_deviation+=absf(here-.70)
   if absf(here-.70)>.16:
    fallback+=1
    print("ESTUARY_ATLAS_DROWNED source=",[source.c,source.r]," height=",here)
   var sea:Vector2=station+axis*minf(24.,float(matching.length)*.48)
   if float(Visual.base(h,sea.x,sea.y,seed))>.85:dry_exit+=1
   if (float(matching.width)>5.0 and float(matching.width)<11.) and float(matching.slope)<.43 and absf(here-.70)<.20:
    if not selection.has(kind) or float(selection[kind].meta.width)<float(matching.width):
     selection[kind]={"meta":matching,"tile":Vector2i(source.c,source.r)}
   expect(absf(axis.length()-1.)<.003,"unit downstream tangent across procedural coastal network")
  expect(total>5 and missed==0,"all terminal rivers found on procedural continents")
  print("ESTUARY_ATLAS seed=",seed," total=",total," classes=",counts," missing=",missed," measure_fallback=",fallback," dry_forward=",dry_exit," overlaps=",overlaps," mean_coast_offset=",snappedf(shore_deviation/float(maxi(total,1)),.0001)," elapsed_ms=",Time.get_ticks_msec()-started)
  print("ESTUARY_ATLAS candidates seed=",seed," ",selection)
  if draws:
   for raw in selection:
    var kind:int=raw
    var e:Dictionary=selection[raw]
    await draw(cells,h,seed,g,e.tile,e.meta,args[1]+"/atlas-"+str(seed)+"-"+str(kind),kind,false)
 print("ESTUARY_ATLAS checks=",checks," failures=",failed)
 quit(0 if failed==0 else 1)

func draw(cells:Array,h:PackedFloat32Array,seed:int,g:Dictionary,tile:Vector2i,outlet:Dictionary,dir:String,kind:int,motion:bool)->void:
 DirAccess.make_dir_recursive_absolute(dir)
 Coast.update_water_cells(cells)
 var scene:=Node3D.new();root.add_child(scene)
 var center:Vector2=Grid.center(tile.x,tile.y)
 var gl:=Color("#bed0d3")
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=gl
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dbe7fd");env.ambient_light_energy=.34
 var w:=WorldEnvironment.new();w.environment=env;scene.add_child(w)
 var light:=DirectionalLight3D.new();scene.add_child(light);light.rotation_degrees=Vector3(-48,-34,0);light.light_energy=.78
 light.shadow_enabled=true
 for r in range(maxi(0,tile.y-2),mini(Grid.ROWS,tile.y+3)):
  for c in range(maxi(0,tile.x-2),mini(Grid.COLS,tile.x+2)):
   var node:=Node3D.new();scene.add_child(node)
   var at:Vector2=(Grid.center(c,r)-center)*S
   node.position=Vector3(at.x,0,at.y)
   var height:Array=Terrain.tile_heights(cells,c,r)
   var visual:PackedVector4Array=Meshes.color_heights(cells,h,c,r,seed,g)
   var ground:=MeshInstance3D.new();ground.mesh=Terrain.build_mesh(height,Vector2.ZERO,visual,PackedFloat32Array(),Terrain.stand_field(c,r,seed))
   node.add_child(ground)
   Mater.attach(ground,colors[kind],0.47,Vector2i(c,r))
   var outlets:Array=Rivers.marine_outlets(cells,h,c,r,g)
   Ocean.add_surface(node,Ocean.make_material(height,visual,Grid.center(c,r),outlets))
   var segments:Array=Land.build(node,cells,c,r,height,seed,h,g,true,visual)
   var this_cell:Dictionary=cells[r*Grid.COLS+c]
   var shore_tile:bool=Coast.shoreline(Vector2i(c,r),cells)!=null
   if Covers!=null and (this_cell.land or shore_tile) and abs(c-tile.x)<=1 and abs(r-tile.y)<=1:
    var cover:=Node3D.new();cover.set_script(Covers);node.add_child(cover)
    var biome:="hills" if cell_hills(this_cell,kind) else "grassland"
    cover.setup(c,r,biome if this_cell.land else "sea",height,segments,.24,visual,[],seed,shore_tile,outlets)
 var camera:=Camera3D.new();scene.add_child(camera);camera.current=true
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=[213.,248.,300.][kind]
 var axis:Vector2=(Vector2(outlet.axis)*S).normalized()
 var aim_at:Vector2=(Vector2(outlet.origin)-center)*S+axis*[1.0,12.0,22.0][kind]
 var aim:=Vector3(aim_at.x,1.2,aim_at.y)
 camera.position=aim+Vector3(-62.,215.,181.)
 camera.look_at(aim)
 RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.62,.44,.47,13.))
 RenderingServer.global_shader_parameter_set(&"founders_coast_phase",Coast.phase(seed))
 for i in 15:await process_frame
 await RenderingServer.frame_post_draw
 var still:=root.get_texture().get_image()
 expect(still.save_png(dir+"/ylevalt.png")==OK,"native detail screenshot saved")
 if motion:
  for i in 48:
   RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.62,.44,.47,13.+float(i)/18.))
   await process_frame
   await RenderingServer.frame_post_draw
   var shot:=root.get_texture().get_image()
   if shot.save_jpg(dir+"/%04d.jpg"%i,.91)!=OK:failed+=1;break
 else:
  camera.size*=.79
  camera.position=aim+Vector3(-86.,95.,170.)
  camera.look_at(aim)
  for i in 3:await process_frame
  await RenderingServer.frame_post_draw
  var close:=root.get_texture().get_image()
  expect(close.save_png(dir+"/kaldalt.png")==OK,"oblique native screenshot saved")
 scene.queue_free()
 await process_frame

func cell_hills(cell:Dictionary,kind:int)->bool:
 return cell.get("mountain",false) or kind==0
