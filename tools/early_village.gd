extends SceneTree
## Capture the actual editable house models. Run with a graphical Godot 4.7 editor.
## godot --script tools/early_village.gd -- <output-directory> [prefix]
const Model = preload("res://scripts/house_plan_model.gd")
const Period = preload("res://scripts/house_period_styles.gd")
const View = preload("res://scripts/detail_view.gd")
var camera:Camera3D
var dest:String
var prefix:String
var stage:Node3D
var sun:DirectionalLight3D
var rng:=RandomNumberGenerator.new()
func _initialize()->void:
	run.call_deferred()

func setup()->void:
	stage=Node3D.new()
	root.add_child(stage)
	rng.seed=451
	root.size=Vector2i(1350,856)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d=Viewport.MSAA_2X
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#b0c5d5")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e6ecff")
	env.ambient_light_energy=.355
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.83
	env.tonemap_white=4.
	env.fog_enabled=true
	env.fog_light_color=Color("#d3d5cb")
	env.fog_density=.005
	env.fog_sky_affect=.9
	env.adjustment_enabled=true
	env.adjustment_contrast=1.08
	env.adjustment_saturation=1.12
	camera=Camera3D.new()
	camera.environment=env
	camera.fov=36.
	stage.add_child(camera)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,-48,0)
	sun.light_energy=1.28
	sun.light_color=Color("#ffebc1")
	sun.shadow_enabled=true
	sun.shadow_bias=.027
	sun.shadow_normal_bias=.84
	sun.directional_shadow_max_distance=42.
	stage.add_child(sun)
	var floor_node:=MeshInstance3D.new()
	var surf:=PlaneMesh.new()
	surf.size=Vector2(120,120)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=load("res://assets/ground/grass-color.webp")
	mat.albedo_color=Color(.52,.56,.47)
	mat.uv1_scale=Vector3(24,24,24)
	mat.roughness=1.
	surf.material=mat
	floor_node.mesh=surf
	stage.add_child(floor_node)
	floor_node.position.y=-.018
	for i in 59:
		var tree:Node3D=load("res://assets/sapling-trees/"+["pine_03","oak_02","birch_01","lime_02"][i%4]+"/mid.glb").instantiate()
		stage.add_child(tree)
		tree.rotate_y(rng.randf()*TAU)
		tree.position=Vector3(rng.randf_range(-24,17),-.15,rng.randf_range(-17,-5.5))
		tree.scale*=rng.randf_range(.26,.64)
	# Foliage outside the plot for scale. This never changes the house data.
	var blades:=SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17500:
		var x:=rng.randf_range(-15.,16.)
		var z:=rng.randf_range(-11.,10.)
		if absf(x)<4.4 and z<4.2 and z>-4.3:continue
		if z>0 and absf(x)<.78:continue
		var clump:=Vector3(x,-.026,z)
		var ht:=rng.randf_range(.08,.27)*(.72+.26*cos(1.7*x)*sin(2.4*z))
		var c:=Color("#75762d").lerp(Color("#b4a75d"),rng.randf())
		for j in 3:
			var u:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
			blades.set_color(c.darkened(.49))
			blades.add_vertex(clump-u*.016)
			blades.add_vertex(clump+u*.016)
			blades.set_color(c)
			blades.add_vertex(clump+Vector3.UP*ht+u.cross(Vector3.UP)*ht*.56)
	blades.generate_normals()
	var grass:=MeshInstance3D.new()
	grass.mesh=blades.commit()
	var gm:=StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo=true
	gm.vertex_color_is_srgb=true
	gm.cull_mode=BaseMaterial3D.CULL_DISABLED
	gm.roughness=1.
	grass.material_override=gm
	stage.add_child(grass)

func shot(file:String,eye:Vector3,target:Vector3)->void:
	camera.position=eye
	camera.look_at(target)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=im.save_jpg(dest.path_join(prefix+file+".jpg"),.95)
	print("CAPTURE ",file," ",err," ",im.get_size())

func run()->void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0] if args.size() else OS.get_user_data_dir()
	prefix=args[1] if args.size()>1 else ""
	DirAccess.make_dir_recursive_absolute(dest)
	setup()
	var view:=View.new()
	for age in 2:
		var wrapper:=view.create_designed_building("house",age,{},1,1)
		stage.add_child(wrapper)
		var m:=wrapper.get_child(0) as Node3D
		print("HOUSE ",age," ",m.scale," ",m.position)

		var id:="Kiviaeg" if age==0 else "Pronksiaeg"
		var target:=Vector3(0,1.94 if age==0 else 1.41,0)
		var eye:=Vector3(3.34,4.25,10.7) if age==0 else Vector3(5.6,4.85,11.9)
		if args.has("stages"):
			var build=preload("res://scripts/early_house_build.gd")
			var settings:Dictionary=build.prepare(wrapper,Period.get_plan("house" if age==0 else "house@1"))
			for progress in [.12,.4,.7,.95]:
				build.update(settings,progress)
				await shot(id+"-"+str(roundi(progress*100)),eye+Vector3(1,2,-.4),target)
		else:
			await shot(id,eye,target)
		wrapper.free()
	view.free()
	Model.clear_cache()
	stage.free()
	quit()
