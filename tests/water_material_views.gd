extends SceneTree
# Native renderer probe for clipping, motion, and the atlas-space material
# anchor. The geometry is a deliberately controlled seabed and river bend.
const Ocean=preload("res://scripts/detail_ocean.gd")
const Ground=preload("res://scripts/detail_ground_material.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Coast=preload("res://scripts/coastal_habitats.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
var rig:=Node3D.new()
var camera:=Camera3D.new()
var folder:=""
var failures:=0
var legacy:=false

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,reason:String)->void:
	if not ok:
		failures+=1
		printerr("WATER_FAIL ",reason)

func capture(name:String)->Image:
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty():
		check(false,"Renderer did not return pixels")
		quit(2)
		return Image.new()
	if not name.is_empty():im.save_png(folder.path_join(name+".png"))
	return im

func sample_delta(a:Image,b:Image,p:Vector2,radius:int)->float:
	var total:=0.
	var count:=0
	for j in range(-radius,radius+1,2):
		for i in range(-radius,radius+1,2):
			var q:=Vector2i(p)+Vector2i(i,j)
			if not Rect2i(Vector2i.ZERO,a.get_size()).has_point(q):continue
			var x:=a.get_pixelv(q);var y:=b.get_pixelv(q)
			total+=absf(x.r-y.r)+absf(x.g-y.g)+absf(x.b-y.b)
			count+=3
	return 255.*total/maxf(1.,count)

func wind(t:float)->void:
	RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.84,.54,.79,t))

func seabed()->PackedVector4Array:
	var values:=PackedVector4Array()
	for j in 17:
		var z:=float(j)/16.-.5
		for i in 17:
			var x:=float(i)/16.-.5
			var y:=x*18.+1.2*sin(7.*z)+.5*sin(16.*z+x*8.)
			if y<0.:y*=.65
			values.append(Vector4(y,0.,y,y))
	return values

func ground(values:PackedVector4Array,tile:Vector2i,c:Color)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.mesh=Terrain.build_mesh([],Vector2.ZERO,values)
	mesh.material_override=Ground.make_material(c,.10)
	mesh.set_instance_shader_parameter("painted_world_origin",Vector2(tile)*Vector2(225.,195.))
	rig.add_child(mesh)
	return mesh

func ocean(values:PackedVector4Array,tile:Vector2i)->MeshInstance3D:
	var sea:=MeshInstance3D.new()
	var plane:=PlaneMesh.new();plane.size=Vector2(225.,195.)
	sea.mesh=plane
	var material:=Ocean.make_material([],values)
	material.set_shader_parameter("atlas_origin",Grid.center(tile.x,tile.y))
	sea.material_override=material
	rig.add_child(sea)
	return sea

func river_reach(tile:Vector2i)->Node3D:
	var river:=Node3D.new();rig.add_child(river)
	var values:=PackedVector4Array()
	for j in 17:
		var z:float=(float(j)/16.-.5)*195.
		for i in 17:
			var x:float=(float(i)/16.-.5)*225.
			var channel:=14.*sin(z*.038)
			var bank:=absf(x-channel)
			var bed:=lerpf(-1.9,3.8,smoothstep(12.,38.,bank))
			values.append(Vector4(bed,0.,bed,bed))
	var floor_mesh:=ground(values,tile,Color("#819467"))
	floor_mesh.reparent(river,false)
	var segments:Array=[]
	var profile:=Vector2(.94,.07)
	for i in 12:
		var p:=lerpf(-125.,125.,float(i)/12.)
		var n:=lerpf(-125.,125.,float(i+1)/12.)
		var shade:=profile.lerp(Vector2(.04,.77),float(i)/12.)
		var next:=profile.lerp(Vector2(.04,.77),float(i+1)/12.)
		segments.append([Vector2(14.*sin(p*.038),p),Vector2(14.*sin(n*.038),n),20.,20.,{},1.,1.,shade,next])
	Landscape.add_water(river,segments,[],values,{"center":Grid.center(tile.x,tile.y)})
	return river

func run()->void:
	var argv:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or argv.is_empty():quit(2);return
	folder=argv[0];legacy="--allow-legacy" in argv
	root.add_child(rig)
	var env:=WorldEnvironment.new();env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#b2c7cb")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#dee7e1")
	env.environment.ambient_light_energy=.55
	rig.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-49.,-34.,0.);sun.light_energy=1.03;rig.add_child(sun)
	rig.add_child(camera);camera.position=Vector3(10.,103.,107.);camera.look_at(Vector3.ZERO);camera.fov=52.;camera.make_current()
	var tile:=Vector2i(74,76)
	var cells:Array=[];cells.resize(Grid.COLS*Grid.ROWS);cells.fill({"land":true})
	for z in Grid.ROWS:
		for x in tile.x:cells[z*Grid.COLS+x]={"land":false}
	Coast.update_water_cells(cells)
	RenderingServer.global_shader_parameter_set(&"founders_coast_phase",Coast.phase(12345))
	var values:=seabed()
	var terrain:=ground(values,tile,Color("#a1a46e"))
	var sea:=ocean(values,tile)
	var wet_at:=camera.unproject_position(Vector3(-34.,0.,0.))
	var dry_at:=camera.unproject_position(Vector3(38.,3.,1.))
	wind(7.);var first:=await capture("sea")
	sea.hide();var exposed:=await capture("")
	sea.show();wind(12.);var later:=await capture("")
	wind(7.);rig.position=Vector3(61.,0.,-37.);var recentered:=await capture("")
	rig.position=Vector3.ZERO
	var ink:=sample_delta(first,exposed,wet_at,64)
	var leakage:=sample_delta(first,exposed,dry_at,57)
	var motion:=sample_delta(first,later,wet_at,96)
	var shift:=sample_delta(first,recentered,wet_at,96)
	print("SEA_MATERIAL wet_delta=",ink," dry_delta=",leakage," time_delta=",motion," recenter_delta=",shift)
	check(ink>7. and leakage<.30,"Sea must color the submerged region but not cover the dry bank")
	if not legacy:check(motion>.31 and shift<.65,"Water should animate but not slide when world origin moves")
	sea.hide();terrain.hide()
	var river:=river_reach(tile)
	wind(7.);var river_first:=await capture("river")
	wind(13.);var river_later:=await capture("")
	var rapid:=camera.unproject_position(Vector3(0.,-.5,-45.))
	var river_motion:=sample_delta(river_first,river_later,rapid,84)
	print("RIVER_MATERIAL motion_delta=",river_motion)
	if not legacy:check(river_motion>.26,"River current should animate on the actual material")
	river.hide()
	print("WATER_MATERIAL_VIEWS ",failures," failures")
	quit(0 if failures==0 else 1)
