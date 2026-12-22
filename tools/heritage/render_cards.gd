extends SceneTree
## Pictures of the house types for the designer. Needs a display:
## godot -s tools/heritage/render_cards.gd -- <output folder>
const Model=preload("res://scripts/house_plan_model.gd")
const View=preload("res://scripts/detail_view.gd")
const Prop=preload("res://scripts/building_proportions.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Types=preload("res://scripts/heritage_types.gd")

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var folder:=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(512,448)
	root.msaa_3d=Viewport.MSAA_4X
	var stage:=Node3D.new()
	root.add_child(stage)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#cdbd97")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e6e6f2")
	env.ambient_light_energy=.55
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_white=4.
	var camera:=Camera3D.new()
	camera.environment=env
	camera.fov=24.
	stage.add_child(camera)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-40,-52,0)
	sun.light_energy=1.2
	sun.light_color=Color("#ffefd2")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=140.
	stage.add_child(sun)
	var view:=View.new()
	for name:String in Types.Data.data.types:
		var era:=int(Types.Data.data.types[name].era)
		var kind:="house"
		for role:String in Types.Data.data.buildings[era]:
			if role!="house" and Types.first(Types.Data.data.buildings[era][role].type)==name and Types.Data.data.buildings[era].house.type.find(name)<0:
				kind=role
				break
		var plan:=Prop.fresh(kind,era,0)
		if plan.is_empty():plan=Period.get_plan(Period.designer_id(kind,era))
		plan.houseType=name
		plan.items=[]
		plan.fences=[]
		plan.erase("yard")
		plan.erase("plot")
		var house:=view.create_designed_building(kind,era,plan,1,0)
		stage.add_child(house)
		var box:=AABB()
		for node:MeshInstance3D in house.find_children("Heritage_*","MeshInstance3D",true,false):
			var part:=node.global_transform*node.get_aabb()
			box=part if box.size==Vector3.ZERO else box.merge(part)
		var centre:=box.get_center()
		var way:=Vector3(.62,.52,.95).normalized()
		camera.position=centre+way*box.size.length()*.5/sin(deg_to_rad(12.))*.97
		camera.look_at(centre)
		for i in 2:await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		image.resize(256,224,Image.INTERPOLATE_LANCZOS)
		image.save_webp(folder.path_join(name+".webp"),true,.86)
		house.free()
	view.free()
	Model.clear_cache()
	quit()
