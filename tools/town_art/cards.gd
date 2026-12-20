extends SceneTree
# Render the actual meshes onto small dioramas for the construction menu.
var stage:=Node3D.new()
var paint:=StandardMaterial3D.new()
var camera:=Camera3D.new()
var era:int
var item:Node3D

func _initialize()->void:
	run.call_deferred()

func add(key:String,pos:=Vector3.ZERO,yaw:=0.)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=load("res://assets/town_life/%s_%d.res"%[key,era])
	m.material_override=paint
	item.add_child(m)
	m.position=pos
	m.rotation.y=yaw
	return m

func tint(color:String)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	return mat

func disc(r:float,height:float,color:String)->void:
	var disk:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r*.94
	mesh.radial_segments=24
	mesh.height=height
	disk.mesh=mesh
	disk.position.y=-height*.5
	disk.material_override=tint(color)
	item.add_child(disk)

func draw(key:String)->void:
	item=Node3D.new()
	stage.add_child(item)
	var extent:=3.05
	var target:=.35
	var pitch:=.57
	if key=="road":
		var rand:=RandomNumberGenerator.new()
		rand.seed=171
		for i in 6:
			for j in 4:
				var p:=MeshInstance3D.new()
				var mesh:=BoxMesh.new()
				mesh.size=Vector3(.32,.08,.42)
				p.mesh=mesh
				p.material_override=tint(["b19769","b48659","c5945c","c4a172"][rand.randi_range(0,3)] if era<2 else ["afa28a","aba188","c5b7a3","aa9678"][rand.randi_range(0,3)])
				item.add_child(p)
				p.position=Vector3((i-2.5)*.331+.133*(j%2)-.075,.008,(j-1.5)*.43)
				p.rotation.y=rand.randf_range(-.04,.04)
		target=.05
		pitch=.95
	else:
		var obj:=add(key)
		var bounds:=obj.mesh.get_aabb()
		target=bounds.get_center().y
		extent=maxf(bounds.size.x, bounds.size.y*1.24)*1.46
		match key:
			"square":
				for k in 5:
					var a:=k*TAU/6.+PI/3.
					add("seat",Vector3(sin(a)*3.1,0.,cos(a)*3.1),a+PI)
				extent=9.35
				pitch=.72
				target=.63
			"lamp":pitch=.19;obj.scale=Vector3(1.47,1.,1.47);extent*=.968
			"game":extent=2.86;pitch=.92
			"music":extent=3.76
			"play":extent=4.28;pitch=1.
			"seat","stone","timber","garden":extent=3.06
			"board":pitch=.27;extent=3.6
			_:pass
	disc((extent*.223 if key=="lamp" else extent*.442),extent*.07,"83683f" if key=="square" else "616837")
	camera.size=extent
	var focus:=Vector3(0.,target,0.)
	camera.position=focus+Vector3(.48*cos(pitch),sin(pitch),.877*cos(pitch))*13.
	camera.look_at(focus)
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.resize(180,164,Image.INTERPOLATE_LANCZOS)
	var path:=OS.get_environment("OUT").path_join("%s_%d.webp"%[key,era])
	if image.save_webp(path,true,.91)!=OK:push_error(path)
	item.free()


func run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.transparent_bg=true
	root.msaa_3d=Viewport.MSAA_4X
	root.add_child(stage)
	paint.vertex_color_use_as_albedo=true
	paint.roughness=.91
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy=.49
	env.ambient_light_color=Color("f7f4ff")
	camera.environment=env
	stage.add_child(camera)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,-34,0)
	sun.light_energy=.73
	sun.light_color=Color("ffeed0")
	sun.shadow_enabled=true
	stage.add_child(sun)
	for i in 7:
		era=i
		for key in ["square","seat","lamp","game","play","music","garden","timber","stone","road"]:
			await draw(key)
	quit()
