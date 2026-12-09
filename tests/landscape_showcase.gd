extends SceneTree
## Deterministic matched native camera views of the shipped game scene.
## godot --path . -s tests/landscape_showcase.gd -- OUT [coast|river|atlas|rocks|arch|meadow|benchmark|all] [--animate] [--shadows] [--afternoon]
const Grid=preload("res://scripts/campaign_grid.gd")
const Coast=preload("res://scripts/coastal_habitats.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const SEED:=12345
const COAST_TILE:=Vector2i(82,112)
const RIVER_TILE:=Vector2i(89,140)
const SCALE:=Vector2(4.5,3.9)
var host:Node
var out:=""
var notes:Dictionary={}
var shadowed:=false

func _initialize()->void:
	run.call_deferred()

func fail(reason:String)->void:
	printerr("LANDSCAPE_CAPTURE_FAIL ",reason)
	quit(1)

func world(dir:Vector2,value_y:=0.)->Vector3:
	return Vector3(dir.x,value_y,dir.y)

func local(p:Vector2,tile:Vector2i)->Vector2:
	return (p-Grid.center(tile.x,tile.y))*SCALE

func expose(tile:Vector2i)->void:
	for r in range(maxi(0,tile.y-5),mini(Grid.ROWS,tile.y+6)):
		for c in range(maxi(0,tile.x-5),mini(Grid.COLS,tile.x+6)):
			host.game.explored[0]["%d:%d"%[c,r]]=true
	host.game.visionRevision=int(host.game.get("visionRevision",0))+1
	host.refresh_visibility()
	host.refresh_fog()

func settle_detail()->void:
	if host.detail_root.ground_cover!=null:
		var cover:Node=host.detail_root.ground_cover
		while cover.current<cover.jobs.size():cover._process(0.)
		var counts:Dictionary={}
		for j:Dictionary in cover.jobs:
			counts[j.name]=int(counts.get(j.name,0))+int(j.count)
		notes["cover_"+str(host.selected)]=counts
	for i in 12:await process_frame
	var neighbors:Node=host.detail_root.get_node_or_null("NeighborTiles")
	if neighbors!=null:
		for tile:Node in neighbors.get_children():
			var n:=tile.get_node_or_null("Nature")
			if n==null or n.ground_cover==null:continue
			var cover:Node=n.ground_cover
			while cover.current<cover.jobs.size():cover._process(0.)

func detail(tile:Vector2i,target:Vector2,zoom:float)->bool:
	if host.detail_mode:host.toggle_detail()
	expose(tile)
	host.selected=tile
	host.open_selected_tile()
	if not host.detail_mode:
		fail("Could not open "+str(tile))
		return false
	host.zoom=zoom
	host.camera_target=world(target)
	host.map_change_time=0.
	host.update_daylight()
	host.update_camera()
	await settle_detail()
	return true

func shot(name:String,when:=121.0,with_shadow:=false)->void:
	RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.84,.54,.79,when))
	host.sunlight.shadow_enabled=(with_shadow or shadowed) and sin((host.daylight_hour()-6.)*PI/12.)>.07
	RenderingServer.render_loop_enabled=true
	if DisplayServer.get_name()!="headless":
		var start:=Time.get_ticks_msec()
		for i in 2:await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image==null or image.is_empty() or image.save_png(out.path_join(name+".png"))!=OK:
			fail("Invalid image "+name)
			return
		print("LANDSCAPE_SHOT ",name," ",image.get_size()," ",Time.get_ticks_msec()-start,"ms")
	RenderingServer.render_loop_enabled=false

func cast_for_shore(at:Vector2i)->Dictionary:
	# Select the middle of the dune beach by its actual shoreline height.
	# Avoid moving the camera with individual props when comparing branches.
	var atlas:Variant=Coast.shoreline(at,host.grid)
	var anchor:=Vector2(8.,13.) if atlas==null else local(atlas,at)
	var best:=INF
	var hit:=anchor
	for j in range(-80,82,3):
		for i in range(-99,101,3):
			var p:=Vector2(i,j)
			if not p.distance_squared_to(anchor)<9000.:continue
			var y:float=host.detail_rendered_height(p.x,p.y)
			var score:=absf(y)*21.+p.distance_to(anchor)*.13
			if score<best:
				best=score
				hit=p
	var sx:float=host.detail_rendered_height(hit.x+5.,hit.y)-host.detail_rendered_height(hit.x-5.,hit.y)
	var sz:float=host.detail_rendered_height(hit.x,hit.y+5.)-host.detail_rendered_height(hit.x,hit.y-5.)
	var inward:=Vector2(sx,sz).normalized()
	if inward.length_squared()<.5:inward=Vector2(0,1)
	return {"at":hit,"in":inward}

func direct_camera(eye:Vector2,eye_height:float,target:Vector2,target_y:float)->void:
	host.camera.position=world(eye,eye_height)
	host.camera.look_at(world(target,target_y),Vector3.UP)

func coast(animate:bool)->void:
	if not await detail(COAST_TILE,Vector2.ZERO,89.):return
	var site:=cast_for_shore(COAST_TILE)
	var focus:Vector2=site.at
	var inside:Vector2=site["in"]
	var along:=inside.orthogonal()
	notes.coast={"tile":[COAST_TILE.x+1,COAST_TILE.y+1],"shoreline":str(focus),"inside":str(inside)}
	var close:=focus+inside*9.+along*25.
	var beach_eye:=focus-inside*39.+along*56.
	direct_camera(beach_eye,26.,close,2.1)
	await shot("02-luiterand")
	var foot:=focus-inside*18.-along*35.
	direct_camera(foot,5.2,focus-inside*6.+along*14.,-.3)
	await shot("03-vesi-madala-vaatega")
	if animate:
		for i in 18:await shot("motion-%02d"%i,121.+float(i)*.13)
func rocky(animate:=false)->void:
	var choices:=[Vector2i(81,106),Vector2i(100,76)]
	for t in choices.size():
		var tile:Vector2i=choices[t]
		var formation:Array=host.world_vegetation.layout.local_features(host,tile.x,tile.y,true)
		var cliff:Dictionary={}
		var crest:=0.
		for row:Dictionary in formation:
			if row.kind!="outcrop" or row.setting!="coast":continue
			var height:=float(row.crest_a+row.crest_b)*.5
			if height>crest:crest=height;cliff=row
		if cliff.is_empty():fail("Reference headland missing "+str(tile));return
		var point:=local(cliff.at,tile)
		var ocean:Vector2=Vector2(cliff.across).normalized()
		var tang:=ocean.orthogonal()
		if not await detail(tile,point,104.):return
		var foot := point+ocean*11.
		var eye:=foot+ocean*79.+tang*58.
		direct_camera(eye,28.5,foot+tang*4.,8.5)
		await shot("07-kaljurand-%d"%t)
		if animate and t==1:
			for i in 30:await shot("shore-motion-%02d"%i,121.+float(i)*.085)
		var close:=point+ocean*52.+tang*19.
		direct_camera(close,13.4,point+ocean*13.-tang*9.,7.4)
		await shot("08-kaljujala-%d"%t)
		notes["headland_"+str(tile)]={"selected":str(point),"crest":crest}

func arch()->void:
	var tile:=Vector2i(142,15)
	var visible:Array=host.world_vegetation.visible_parts(tile.x,tile.y)
	var arches:=visible.filter(func(row):return row.kind=="sea_arch")
	if arches.is_empty():return
	var sea_gate:Dictionary=arches[0]
	var origin:=local(sea_gate.at,tile)
	var front:=(Vector2(sin(float(sea_gate.yaw)),cos(float(sea_gate.yaw)))*SCALE).normalized()
	var along:=front.orthogonal()
	if not await detail(tile,origin,115.):return
	var reach:=float(sea_gate.size.z)*4.1
	var aperture:=origin+front*reach
	var eye:=aperture+along*79.+front*19.
	var height:float=host.detail_rendered_height(origin.x,origin.y)
	direct_camera(eye,maxf(26.,height+9.),aperture,maxf(9.8,height+1.6))
	await shot("11-merevarav")

func meadow()->void:
	var tiles:=[Vector2i(90,125),Vector2i(95,123)]
	var focus:=[Vector2(-54.,-11.7),Vector2(-13.5,11.7)]
	for t in tiles.size():
		var target:Vector2=focus[t]
		if await detail(tiles[t],target,79.):
			await shot("06-kunkad-%d"%t)
			var fp:=target+Vector2(49.,37.)
			var ground:float=host.detail_rendered_height(fp.x,fp.y)
			var towards:float=host.detail_rendered_height(target.x,target.y)
			direct_camera(fp,ground+7.5,target,towards+.6)
			await shot("09-nolv-%d"%t)

func lighting()->void:
	var hill:=Vector2i(90,125)
	var focus:=Vector2(-54.,-11.7)
	host.graphics_daylight="day"
	host.elapsed=121.
	if not await detail(hill,focus,76.):return
	await shot("light-day-meadow")
	var eye:=focus+Vector2(35.,27.)
	var target:=eye+Vector2(-9.8,-8.6)
	var y:float=host.detail_rendered_height(eye.x,eye.y)
	var ty:float=host.detail_rendered_height(target.x,target.y)
	direct_camera(eye,y+3.1,target,ty+.52)
	await shot("light-detail-ground")
	host.graphics_daylight="dynamic"
	host.elapsed=495.
	host.update_daylight();host.update_camera()
	await shot("light-slope-afternoon")

	if host.game.cities.is_empty():fail("Lighting fixture has no starting city");return
	var city:Dictionary=host.game.cities[0]
	var tile:=Vector2i(city.c,city.r)
	var houses:Array=city.economy.buildings
	var focus_building:=Vector2.ZERO
	for b:Dictionary in houses:
		if b.type=="hall":
			focus_building=Vector2(b.x,b.z)
			break
	host.graphics_daylight="day"
	host.elapsed=133.
	if not await detail(tile,focus_building,51.):return
	await shot("light-town-day")
	host.graphics_daylight="night"
	host.update_daylight();host.update_camera()
	var city_lights:Node=host.detail_root.city_lights
	if city_lights!=null:city_lights._process(.72)
	await shot("light-town-night")
	if city_lights!=null:
		var active:=0
		for fixture:Dictionary in city_lights.fixtures:
			if fixture.light!=null and fixture.light.visible:active+=1
		notes.light_fixtures={"built":city_lights.fixtures.size(),"active":active,"lights":city_lights.lights.size(),"buildings":houses.size()}
	host.graphics_daylight="day"
	await atlas()

func render_cost(title:String,phase:float)->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var ms:=PackedFloat32Array()
	var draws:=PackedInt32Array()
	var primitives:=PackedInt32Array()
	var prev:=Time.get_ticks_usec()
	for i in 34:
		RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(.84,.54,.79,phase+i*.1))
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		ms.append(float(now-prev)/1000.)
		prev=now
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	ms.sort();draws.sort();primitives.sort()
	RenderingServer.render_loop_enabled=false
	var result:={"frames":ms.size(),"frameP50ms":ms[17],"frameP95ms":ms[32],"drawCallsMedian":draws[17],"primitivesMedian":primitives[17]}
	print("LANDSCAPE_BENCH ",title," ",JSON.stringify(result))
	return result

func benchmark()->void:
	if DisplayServer.get_name()=="headless":fail("Benchmark requires a rendering driver");return
	if not await detail(COAST_TILE,Vector2(-46.,12.),104.):return
	notes.bench_coast=await render_cost("shore",121.)
	if not await detail(Vector2i(88,140),Vector2(-21.,10.),93.):return
	notes.bench_ford=await render_cost("river",121.)

func atlas()->void:
	if host.detail_mode:host.toggle_detail()
	expose(COAST_TILE)
	var p:=Grid.center(COAST_TILE.x,COAST_TILE.y)+Vector2(20,0)
	host.camera_target=world((p-Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))*.04)
	host.zoom=13.0;host.map_change_time=0.;host.update_daylight();host.update_camera()
	host.world_vegetation.seed_value=SEED
	host.world_vegetation.camera_stamp=""
	host.world_vegetation.update_wanted()
	for i in 75:
		await process_frame
		if host.world_vegetation.chunks.size()>0 and not host.world_vegetation.building_chunk and host.world_vegetation.pending.is_empty():break
	await shot("01-maailmakaart")

func river()->void:
	var falls:Array=host.world_vegetation.layout.local_features(host,RIVER_TILE.x,RIVER_TILE.y,true).filter(func(row):return row.kind=="cascade")
	if falls.is_empty():
		fail("Valley seed no longer has the reference waterfall at "+str(RIVER_TILE))
		return
	var fall:Dictionary=falls[0]
	var aim:=local(Vector2(fall.get("stream",fall.at)),RIVER_TILE)
	if not await detail(RIVER_TILE,aim,110.):return
	await shot("04-uduoru")
	var front:Vector2=(Vector2(sin(float(fall.yaw)),cos(float(fall.yaw)))*SCALE).normalized()
	var position_fp:=aim+front*64.+front.orthogonal()*16.
	var y:float=host.detail_rendered_height(position_fp.x,position_fp.y)
	direct_camera(position_fp,y+6.6,aim+front*2.,maxf(y+9.,19.5))
	await shot("10-juga")
	var atlas_tile:=Vector2i(88,140)
	var entry:Dictionary=host.grid[atlas_tile.y*Grid.COLS+atlas_tile.x]
	if not entry.get("ford",false):
		fail("Reference ford missing at "+str(atlas_tile))
		return
	var points:=Rivers.sample(host.grid,host.world_height_samples,entry,host.world_river_graph,12)
	var position:=local(Vector2(points[0].x,points[0].z),atlas_tile)
	if not await detail(atlas_tile,position,76.):return
	await shot("05-koolmekoht")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():fail("Output folder required");return
	out=args[0]
	var mode:=args[1] if args.size()>1 else "all"
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	if DisplayServer.get_name()!="headless":DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	host=load("res://main.tscn").instantiate()
	root.add_child(host);current_scene=host
	shadowed="--shadows" in args
	host.set_process(false);host.autosave_suspended=true;host.graphics_shadows=shadowed
	host.begin_world_generation(SEED)
	while host.generation_thread!=null:await process_frame
	host.game.time=121.;host.end_migration();host.menu_open=false
	host.game_hud.opening_guide.dismiss_panel()
	host.graphics_daylight="dynamic" if "--afternoon" in args else "day"
	host.elapsed=486. if "--afternoon" in args else 121.
	host.update_daylight()
	for node in host.get_children():
		if node is CanvasLayer:node.hide()
	if mode in ["atlas","all"]:await atlas()
	if mode in ["coast","all"]:await coast("--animate" in args)
	if mode in ["river","all"]:await river()
	if mode in ["meadow","all"]:await meadow()
	if mode in ["rocks","all"]:await rocky("--animate" in args)
	if mode in ["arch","all"]:await arch()
	if mode=="benchmark":await benchmark()
	if mode=="lighting":await lighting()
	var file:=FileAccess.open(out.path_join("scenes.json"),FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(notes,"\t"))
	print("LANDSCAPE_CAPTURE ",JSON.stringify(notes))
	quit()
