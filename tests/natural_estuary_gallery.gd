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
 var requested:int=int(args[2])
 var kinds:=range(3) if requested<0 else [requested]
 for kind in kinds:
  var seed:int=[904,1189,1517][kind]
  var cells:=sample_coast(kind)
  var h:PackedFloat32Array=World.samples(cells)
  var g:Dictionary=Rivers.prepare(cells,seed)
  var tile:=Vector2i(5,4)
  var found:Array=Rivers.marine_outlets(cells,h,tile.x,tile.y,g)
  expect(found.size()==1,"one terminal discharge")
  if found.is_empty():continue
  var outlet:Dictionary=found[0]
  print("ESTUARY gallery source=",tile," seed=",seed," requested=",kind," metadata=",outlet)
  expect(int(outlet.shape)==kind,"terrain and flow select a distinct correct shape")
  var shore:Vector2=outlet.origin
  var direction:Vector2=outlet.axis
  var across:=direction.orthogonal()
  for k in range(-4,12,2):
   var at:=shore+direction*k
   var bed:Vector3=Vol.soil(outlet,at,float(Visual.base(h,at.x,at.y,seed)))
   expect(bed.x<.70,"channel stays open through the real coast")
  var other:Vector2=shore+across*(float(outlet.width)*4.5+17.)
  var original:float=Visual.base(h,other.x,other.y,seed)
  expect(is_equal_approx(Vol.soil(outlet,other,original).x,original),"shoreline out of scope is not modified")
  var dry_ref:Vector2=shore-direction*50.
  var dry_base:float=Visual.base(h,dry_ref.x,dry_ref.y,seed)
  expect(is_equal_approx(Vol.soil(outlet,dry_ref,dry_base).x,dry_base),"does not regrade the inland river")
  var a:PackedVector4Array=Meshes.color_heights(cells,h,4,4,seed,g)
  var b:PackedVector4Array=Meshes.color_heights(cells,h,5,4,seed,g)
  for j in 17:
   expect(a[17*j+16].is_equal_approx(b[17*j]),"streamed tile shore/ground seam horizontal")
  var c:PackedVector4Array=Meshes.color_heights(cells,h,5,3,seed,g)
  for i in 17:
   expect(c[16*17+i].is_equal_approx(b[i]),"streamed tile shore/ground seam vertical")
  if draws:
   await draw(cells,h,seed,g,tile,outlet,args[1]+"/"+str(kind),kind,args.size()>3 and args[3]=="motion")
 print("ESTUARY_GALLERY checks=",checks," failures=",failed)
 quit(0 if failed==0 else 1)

func sample_coast(kind:int)->Array:
 Grid.set_size(Vector2i(12,10))
 var n:int=int(Grid.COLS)
 var cells:Array=[]
 for r in 10:
  for c in 12:
   var coast:=4.57+.38*sin(float(r)*.89)+.17*sin(float(r)*1.71+kind*.71)
   var grade:float=[10.9,4.4,2.38][kind]
   var x:=float(c)-coast
   var undulation:=.53*sin(c*.86+r*.51)
   var h:=x*grade+undulation
   if x>1.3 and kind==0:h+=pow(x-1.3,1.3)*2.5
   var point:Vector2=Grid.center(c,r)
   cells.append({"c":c,"r":r,"x":point.x,"z":point.y,"h":h,"land":h>=1.,"mountain":kind==0 and x>.95,"biome":"forest" if h>=1. else "sea","river":false})
 var chain:Array=[Vector2i(9,6),Vector2i(8,6),Vector2i(7,5),Vector2i(6,4),Vector2i(5,4),Vector2i(4,4)]
 # Synthetic low coast may cross the classification threshold just inland.
 for i in range(chain.size()-1):
  var loc:Vector2i=chain[i];var target:Vector2i=chain[i+1]
  var cell:Dictionary=cells[loc.y*n+loc.x]
  cell.land=true
  if kind==0 and i==chain.size()-2:cell.mountain=true
  cell.river=true;cell.riverWidth=[4.30,6.70,9.20][kind]+float(i)*.36
  cell.riverFlow=[65,110,255][kind]+i*14
  cell.riverTo={"c":target.x,"r":target.y}
 return cells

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
  for i in 90:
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
