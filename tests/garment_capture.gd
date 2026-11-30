extends SceneTree
const Humans=preload("res://scripts/human_factory.gd")
func _initialize():run.call_deferred()
func run():
	var target:=OS.get_environment("CAPTURE_DIR")
	var stage:=Node3D.new();root.add_child(stage)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#344450")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d3deed");env.ambient_light_energy=.68
	var sky:=WorldEnvironment.new();sky.environment=env;stage.add_child(sky)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-53,30,0);sun.light_color=Color("#ffdeaa");sun.light_energy=1.25;sun.shadow_enabled=true;stage.add_child(sun)
	var floor_mesh:=PlaneMesh.new();floor_mesh.size=Vector2(70,70)
	var base:=MeshInstance3D.new();base.mesh=floor_mesh
	var clay:=StandardMaterial3D.new();clay.albedo_color=Color("#617360");clay.roughness=1;clay.metallic_specular=.15
	base.material_override=clay;stage.add_child(base)
	var camera:=Camera3D.new();stage.add_child(camera);camera.fov=28
	camera.position=Vector3(0,1.65,5.0);camera.look_at(Vector3(0,.90,0))
	var models: Array=[];var clips:=["walk","harvest","chop"]
	var people:=["man","woman","man"]
	for k in 3:
		var model=Humans.create(people[k],k,"lumber" if k==2 else "",81+k*7)
		model.scale=Vector3.ONE*1.66
		model.position.x=(k-1)*1.29
		model.rotation.y=[-.47,.45,-.56][k]
		if k==2:Humans.equip_job(model,"lumber",k)
		stage.add_child(model);models.append(model)
	for i in 48:
		for k in 3:
			var animator: AnimationPlayer=models[k].get_meta("human_player")
			if animator.current_animation!=clips[k]:animator.play(clips[k])
			animator.seek(fposmod(float(i)/18.0,animator.current_animation_length),true)
			animator.advance(0)
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(target+"/pose_%02d.png" % i)
	print("POSE_RENDER_OK")
	quit()
