extends SceneTree
var scene
var shot_dir:=OS.get_environment("CAPTURE_DIR")
func _initialize():run.call_deferred()
func must(value: bool,why: String):
	if not value:push_error(why);quit(1)
	return value
func shot(label: String):
	if shot_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shot_dir+"/"+label+".png")
func portrait(label: String,model: Node3D):
	if DisplayServer.get_name()=="headless":return
	var close_cam:=Camera3D.new()
	scene.add_child(close_cam)
	close_cam.current=true;close_cam.fov=44
	var subject:=model.global_position+Vector3.UP*1.35
	var angle:=model.rotation.y+0.8
	scene.game_hud.hide()
	for i in 3:
		var bearing:=angle+i*2.05
		close_cam.global_position=subject+Vector3(sin(bearing)*4.9,1.1,cos(bearing)*4.9)
		close_cam.look_at(subject,Vector3.UP)
		await process_frame
		await shot(label if i==0 else label+str(i))
	close_cam.queue_free();scene.camera.current=true;scene.game_hud.show()

func run():
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.paused=true
	if not scene.reveal_all:scene.toggle_fog()
	scene.game.time=120;scene.elapsed=120
	scene.end_migration()
	if not must(scene.city_created,"Migration must produce the starting settlement"):return
	if scene.detail_mode:scene.toggle_detail()
	await process_frame
	await shot("world")
	scene.toggle_detail()
	var city: Dictionary=scene.game.cities[scene.active_city_index]
	var view=scene.detail_root
	var hall: Dictionary=city.economy.buildings[0]
	scene.zoom=40;scene.update_camera()
	for i in 130:
		await process_frame
		if i>25 and not scene.detail_loading_overlay.visible:break
	await shot("detail")
	var nav=scene.ensure_city_runtime(city).nav
	var prod=scene.ensure_city_runtime(city).production
	var walker: Dictionary=nav.nearest({"x":hall.x+9,"z":hall.z+8},50)
	var target: Dictionary=nav.nearest({"x":walker.x+8,"z":walker.z},20)
	var walknav=nav.clone_for_agent()
	var route=walknav.route(walker,target)
	if not must(route!=null and not route.is_empty(),"Empty route for turn test"):return
	var first: Dictionary=route[0]
	for wp in route:
		if Vector2(wp.x-walker.x,wp.z-walker.z).length()>0.01:first=wp;break
	walker.heading=atan2(first.x-walker.x,first.z-walker.z)+PI
	var before:=Vector2(walker.x,walker.z);var facing: float=walker.heading
	walknav.move(walker,target,0.05,3.0,false,true)
	if not must(before==Vector2(walker.x,walker.z) and not is_equal_approx(facing,walker.heading),"First tick must turn in place"):return
	for i in 60:
		if walknav.move(walker,target,0.1,3.0,false,true):break
	if not must(Vector2(target.x-walker.x,target.z-walker.z).length()<0.18,"Ordered route must finish"):return
	scene.change_basic_labor(3.0,"wood")
	if not must(view.get_node_or_null("OrderPulse")!=null,"Accepted worker assignment should have immediate feedback"):return
	city.economy.realms[0].resources.wood=10.0
	var initial:=10.0
	var fell:=false;var carry:=false;var hits:=0;var delivered:=false;var located:=false;var saw_work:=false
	var job="basic:wood"
	for i in 900:
		var now:=120.0+i/30.0
		city.economy.time=now
		prod.delivery_points.clear()
		var change: bool=prod.tick_basic(city,nav,{"wood":float(city.basicAssigned.wood)},1.0/30.0,scene.game)
		var worker: Dictionary=city.world.workers.get(job,{})
		if worker.has("resourceId") and not located:
			for tree in city.world.resources:
				if tree.kind=="tree" and tree.id==worker.resourceId:
					tree.amount=3.0
					located=true
					break
		if worker.get("phase","")=="work" and not saw_work:
			saw_work=true;worker.work=5.80
			scene.camera_target=Vector3(worker.x,0,worker.z)
			scene.zoom=16;scene.update_camera()
		view.update_workers(city,now)
		if view.worker_motions.has(job) and view.worker_motions[job].impact:
			hits+=1
			if hits==1:await portrait("chop",view.worker_models[job])
		var model=view.worker_models.get(job)
		if worker.get("phase","")=="return" and model!=null and model.has_meta("job_load") and model.get_meta("job_load").visible and not carry:
			carry=true
			view.sync_removed_resources(city.world.resources,now,city.economy.buildings)
			fell=view.get_node_or_null("FallingTree")!=null
			for f in 12:await process_frame
			await portrait("carry",model)
		if change and not prod.delivery_points.is_empty() and city.economy.realms[0].resources.wood>initial:
			delivered=true;view.play_deliveries(prod.delivery_points);break
		if i%12==0:await process_frame
	print("VILLAGE_CYCLE ",JSON.stringify({"work":saw_work,"hits":hits,"felled":fell,"load_visible":carry,"delivered":delivered,"stock":city.economy.realms[0].resources.wood}))
	if not must(hits>0 and fell and carry and delivered and is_equal_approx(city.economy.realms[0].resources.wood,13.0),"Incomplete worker cycle"):return
	var base: Vector2i=scene.player
	scene.zoom=48
	for i in 45:
		scene.camera_target=Vector3(64+i,0,0);scene.update_camera()
		await process_frame
	scene.camera_target.x=113;scene.follow_detail_camera()
	if not must(scene.detail_mode and scene.selected==base+Vector2i.RIGHT,"Must cross detail tile boundary"):return
	await process_frame
	await shot("edge")
	print("TERRAIN_PLAYTEST_OK")
	quit()
