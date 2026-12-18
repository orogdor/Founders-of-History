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
	return Ocean.add_surface(rig,Ocean.make_material([],values,Grid.center(tile.x,tile.y)))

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
			# As in VisualRiver, Z is the incised bed and W is the pre-river
			# marine mask. This inland bend has no ocean over its channel.
			values.append(Vector4(bed,0.,bed,3.8))
	check(Ocean.height_field([],values).is_empty(),"Inland river incorrectly submerged by the sea mask")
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

# Render the exact same wet patch as one tile, then as two neighbours that
# meet in the middle of the picture. Their sample vertices coincide because
# half a tile is an integer eight quads. A deliberately incorrect atlas
# origin is the positive control: a blank or static pass must never pass.
func seam_check(axis:Vector2i)->void:
	var depth:=PackedVector4Array();depth.resize(17*17);depth.fill(Vector4(-2.,0.,-2.,-2.))
	var anchor:=Grid.center(76,68)
	var middle:=Ocean.add_surface(rig,Ocean.make_material([],depth,anchor))
	var atlas_step:=Vector2(axis)*50.
	var step:=Vector2(axis)*Ocean.TILE_SIZE
	var pair:=Node3D.new();rig.add_child(pair)
	var offset:=Vector3(step.x,0.,step.y)*.5
	Ocean.add_surface(pair,Ocean.make_material([],depth,anchor-atlas_step*.5),-offset)
	var far_material:=Ocean.make_material([],depth,anchor+atlas_step*.5)
	Ocean.add_surface(pair,far_material,offset)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=51.
	camera.position=Vector3(0.,63.,30.);camera.look_at(Vector3.ZERO);wind(13.)
	pair.hide();var whole:=await capture("")
	pair.show();middle.hide();var joined:=await capture("")
	far_material.set_shader_parameter("atlas_origin",anchor+atlas_step*.5+Vector2(3.1,-1.7))
	var wrong:=await capture("")
	var center:=camera.unproject_position(Vector3.ZERO)
	var actual:=sample_delta(whole,joined,center,113)
	var control:=sample_delta(whole,wrong,center,113)
	print("SEA_TILE_JOIN ",axis," actual=",actual," shifted_control=",control)
	check(actual<.30 and control>maxf(.65,actual*6.),"Two actual wet meshes must match a single continuous swatch")
	middle.hide();pair.hide();middle.queue_free();pair.queue_free()

func horizon_row(im:Image,x:int)->int:
	# The fixture sky is magenta. A time-dependent pigment change inside
	# the sea cannot change this first water-covered silhouette pixel.
	for y in range(im.get_height()):
		var c:=im.get_pixel(x,y)
		if c.r<.62 and c.g>.05:return y
	return -1

func silhouette_check()->void:
	var depth:=PackedVector4Array();depth.resize(17*17);depth.fill(Vector4(-2.,0.,-2.,-2.))
	var sea:=Ocean.add_surface(rig,Ocean.make_material([],depth,Grid.center(76,68)))
	var env:=rig.get_node("WaterProbeEnvironment") as WorldEnvironment
	env.environment.background_color=Color("#ff00df")
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=4.5
	camera.position=Vector3(0.,2.8,170.);camera.look_at(Vector3(0.,0.,10.))
	wind(7.);var a:=await capture("")
	wind(11.);var b:=await capture("")
	var total:=0.;var count:=0
	for x in range(a.get_width()/5,a.get_width()*4/5,7):
		var h1:=horizon_row(a,x);var h2:=horizon_row(b,x)
		if h1>=0 and h2>=0:
			total+=abs(h1-h2);count+=1
	var delta:=total/maxf(1.,count)
	print("SEA_SWELL_SILHOUETTE mean_pixels=",delta," columns=",count)
	check(count>8 and delta>1.,"Frozen-field snapshots must show physical wave displacement, not just moving pigment")
	sea.hide();sea.queue_free()

func run()->void:
	var argv:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or argv.is_empty():quit(2);return
	folder=argv[0];legacy="--allow-legacy" in argv
	root.add_child(rig)
	var env:=WorldEnvironment.new();env.name="WaterProbeEnvironment";env.environment=Environment.new()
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
	var dry_grid:=PackedVector4Array();dry_grid.resize(17*17);dry_grid.fill(Vector4(3.,0.,3.,3.))
	check(Ocean.make_material([],dry_grid)==null,"Dry tiles must not submit an ocean plane")
	check(Ocean.surface_mesh()==sea.mesh and Ocean.surface_mesh().subdivide_width==15,"Wet tiles must share the swell mesh")
	var wet_at:=camera.unproject_position(Vector3(-34.,0.,0.))
	var dry_at:=camera.unproject_position(Vector3(38.,3.,1.))
	wind(7.);var first:=await capture("sea")
	sea.hide();var exposed:=await capture("")
	sea.show();wind(12.);var later:=await capture("")
	wind(7.);rig.position=Vector3(61.,0.,-37.);var recentered:=await capture("")
	rig.position=Vector3.ZERO
	# With time held steady, turning the regional wind slightly must not
	# rotate the wave field around the (kilometres-distant) world origin.
	RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.812,.584,.79,7.))
	var turned:=await capture("")
	var turn:=sample_delta(first,turned,wet_at,96)
	if not legacy:check(turn<.75,"Turning wind must not move existing swell crests")
	var ink:=sample_delta(first,exposed,wet_at,64)
	var leakage:=sample_delta(first,exposed,dry_at,57)
	var motion:=sample_delta(first,later,wet_at,96)
	var shift:=sample_delta(first,recentered,wet_at,96)
	print("SEA_MATERIAL wet_delta=",ink," dry_delta=",leakage," time_delta=",motion," recenter_delta=",shift," wind_turn=",turn)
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
	await seam_check(Vector2i.RIGHT)
	await seam_check(Vector2i.DOWN)
	await silhouette_check()
	print("WATER_MATERIAL_VIEWS ",failures," failures")
	quit(0 if failures==0 else 1)
