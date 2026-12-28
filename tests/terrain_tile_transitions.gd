extends SceneTree
var host
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
# Run with a settled campaign save and an output directory after --.
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not FileAccess.file_exists(args[0]):
		printerr("Expected a campaign save and screenshot directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	host.autosave_suspended=true
	host.load_partial(args[0])
	while host.generation_thread!=null or not host.pending_load.is_empty():await process_frame
	host.game_hud.game_menu.close_menu()
	host.set_process(false)
	host.paused=true
	host.reveal_all=true
	var ctl=host.terrain3d_controller
	var cell:Vector2i=host.player
	var coast:=cell
	var sea:=cell
	var best:=INF
	for j in host.grid.size():
		if not host.grid[j].land:continue
		var xy:=Vector2i(j%host.Grid.COLS,j/host.Grid.COLS)
		if xy.distance_to(cell)>=best:continue
		for d in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
			var p:Vector2i=xy+d
			if p.x<2 or p.y<2 or p.x>=host.Grid.COLS-2 or p.y>=host.Grid.ROWS-2:continue
			if not host.grid[p.y*host.Grid.COLS+p.x].land:
				coast=xy;sea=p;best=xy.distance_to(cell)
	print("PAIR ",cell,coast,sea)
	host.game_hud.visible=false
	for enabled in [false,true]:
		ctl.set_enabled(enabled)
		if enabled:await ready_surface(false)
		var captured:=false
		host.selected=coast
		host.open_selected_tile()
		host.zoom=62.;host.camera_target=Vector3.ZERO;host.update_camera()
		if enabled:await ready_surface(true)
		for dest in [sea,coast,sea,coast]:
			var old:Vector2i=host.detail_root.tree_cell
			var delta:Vector2i=dest-old
			host.camera_target=Vector3(delta.x*225.,0,delta.y*195.)
			check(host.transition_detail_tile(dest,delta),"cross")
			var g=host.detail_root.get_node_or_null("TileGround")
			var ocean=host.detail_root.get_node_or_null("SeaSurface")
			print("CROSS ",enabled," ",dest," ",host.detail_root.tree_cell," ground=",g!=null and g.is_visible_in_tree()," sea=",ocean!=null)
			check(host.detail_root.tree_cell==dest and g!=null and g.is_visible_in_tree(),"ground")
			if dest==sea:check(ocean!=null,"missing ocean")
			await process_frame
			if dest==sea and not captured:
				captured=true
				if enabled:
					await ready_surface(true)
					if not ctl.detail.is_empty():
						var native=ctl.detail.surface
						var vertices:PackedVector3Array=g.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
						var deviation:=0.
						for v in vertices:
							if absf(v.x)<100. and absf(v.z)<90.:
								var y:float=native.data.get_height(v)
								deviation=maxf(deviation,absf(y-v.y))
						print("HEIGHT deviation ",deviation)
						check(is_finite(deviation) and deviation<1.0,"sea terrain height")
				for frame in 5:await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(args[1]+"/sea"+str(enabled)+".png")
		host.toggle_detail()
		check(host.terrain.is_visible_in_tree(),"world")
		if enabled:await ready_surface(false)
		host.map_change_time=0.
		host.camera_target=host.cell_position(cell)+Vector3(1,0,1)
		host.zoom=12.
		host.update_camera()
		host.update_city_markers()
		for frame in 4:await process_frame
		var key:=str(int(host.game.cities[host.active_city_index].id))
		var icon=host.city_markers.get(key)
		check(icon!=null and icon.is_visible_in_tree() and icon.has_node("TownBuildings"),"player town")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1]+"/atlas"+str(enabled)+".png")
	ctl.set_enabled(false)
	# Let Terrain3D and pending town meshes leave the render queue before
	# shutting down the scene and the graphics driver.
	for frame in 3:await process_frame
	host.queue_free()
	for frame in 4:await process_frame
	print("RESULT ",errors)
	quit(errors)
func ready_surface(detail:bool):
	var ctl=host.terrain3d_controller
	for i in 200:
		await process_frame
		if not (ctl.detail if detail else ctl.world).is_empty():
			print("READY ",detail," ",i);return
	check(false,"clipmap timed out")
