extends SceneTree
## Isolated A/B rendering workload, not simulation FPS.
## Run twice with identical settings, with and without -- --classic-homes.
const View=preload("res://scripts/detail_view.gd")
const Plans=preload("res://scripts/house_period_styles.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Build=preload("res://scripts/early_house_build.gd")
var view:=View.new()
var camera:=Camera3D.new()
var scene:=Node3D.new()
var jobs:=[]
var classic:=false
func _initialize()->void:
	run.call_deferred()

func scene_setup()->void:
	root.add_child(scene)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1280,720)
	root.add_child(camera)
	camera.fov=49
	camera.far=350
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#b2bac4")
	env.ambient_light_energy=.42
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,-48,0)
	sun.light_energy=1.28
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=48.
	root.add_child(sun)
	var plane:=MeshInstance3D.new()
	var pm:=PlaneMesh.new()
	pm.size=Vector2(350,350)
	plane.mesh=pm
	plane.position.y=-.02
	root.add_child(plane)

func layout(count:int)->void:
	var columns:=ceili(sqrt(count))
	for i in count:
		var age:=i%2
		var b:=view.create_designed_building("house",age,{},1,(i/2)%8)
		b.position=Vector3((i%columns-floori(columns*.5))*10,0,-floori(float(i)/columns)*9.)
		scene.add_child(b)
		if count>=50 and i<10:jobs.append({"model":b,"building":{"progress":0.0},"duration":1.0,"base_scale":b.scale.y,"early":Build.prepare(b,Plans.get_plan("house" if age==0 else "house@1"))})
	view.construction_models=jobs
	camera.position=Vector3(4,4,11)
	camera.look_at(Vector3(0,1.3,0))

func run()->void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	classic=OS.get_cmdline_user_args().has("--classic-homes")
	scene_setup()
	for count in [1,50,200]:
		var start:=Time.get_ticks_usec()
		layout(count)
		var init_ms:=float(Time.get_ticks_usec()-start)*.001
		var samples:Array[float]=[]
		var view_calls:int=0
		var tris:int=0
		var prev:=Time.get_ticks_usec()
		for frame in range(-40,300):
			var s:=float(posmod(frame,100))/99.
			var u:float=.5-.5*cos(s*TAU)
			for i in jobs.size():jobs[i].building.progress=fposmod(s+float(i)/10.,1.0)
			view.update_building_animations(s)
			var extent:=sqrt(count)
			camera.position=Vector3(3.2+u*1.65*extent,4.2+u*6.3*extent,10.2+u*1.55*extent)
			camera.look_at(Vector3(0,1.25,-u*(extent-1.)*4.25))
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if frame>=0:samples.append((now-prev)*.001)
			prev=now
			if frame==150:
				view_calls=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				tris=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		samples.sort()
		print("HOUSE_BENCH classic=",classic," count=",count," setup_ms=",snappedf(init_ms,.1)," p50=",samples[149]," p95=",samples[284]," p99=",samples[296]," overview_calls=",view_calls," overview_primitives=",tris)
		jobs.clear()
		for child in scene.get_children():child.free()
		Model.clear_cache()
		await process_frame
	view.free()
	quit()
