extends SceneTree
## Render item cards in the same orientation as the house preview. Run in
## Godot with the graphical renderer after importing the atelier collections.
const Models=preload("res://scripts/household_models.gd")
const SIZE:=512
const ICON_SIZE:=176
const CARD_FOLDER:="res://assets/house_designer/web_cards"
var stage:=SubViewport.new()
var camera:=Camera3D.new()

func _initialize() -> void:
	run.call_deferred()

func setup() -> void:
	stage.size=Vector2i(SIZE,SIZE)
	stage.transparent_bg=true
	stage.msaa_3d=Viewport.MSAA_4X
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f6ddcb")
	env.ambient_light_energy=.55
	world.environment=env
	stage.add_child(world)
	for data in [[Vector3(-49,-27,0),"fff5e3",.825,true],[Vector3(-35,124,0),"c5dafa",.3,false]]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=data[0]
		light.light_color=Color(data[1])
		light.light_energy=data[2]
		light.shadow_enabled=data[3]
		light.directional_shadow_max_distance=12.
		stage.add_child(light)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	stage.add_child(camera)

func capture(kind:String,age:int,path:String) -> bool:
	var obj:=Models.create(kind,age,0)
	if not obj:
		return false
	stage.add_child(obj)
	var box:=obj.get_aabb()
	var focus:=box.get_center()
	camera.position=focus+Vector3(3.55,5.1 if box.size.y>.24 else 8.6,8.35)
	camera.look_at(focus)
	camera.size=4.
	camera.force_update_transform()
	var span:=0.
	for i in 8:
		var delta:Vector2=(camera.unproject_position(box.get_endpoint(i))-Vector2.ONE*SIZE*.5).abs()
		span=maxf(span,maxf(delta.x,delta.y))
	camera.size=4.*span/(SIZE*.465)
	await process_frame
	await RenderingServer.frame_post_draw
	var art:=stage.get_texture().get_image()
	obj.free()
	art.resize(ICON_SIZE,ICON_SIZE,Image.INTERPOLATE_LANCZOS)
	art.fix_alpha_edges()
	return art.get_used_rect().has_area() and art.save_png(path)==OK

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var dir:=args[0] if not args.is_empty() else ProjectSettings.globalize_path(CARD_FOLDER)
	DirAccess.make_dir_recursive_absolute(dir)
	setup()
	var written:Dictionary={}
	for group:Array in Models.LIBRARIES.values():
		for kind:String in group:
			if args.has("yards") and not kind in Models.YARD_FITTINGS:continue
			if args.has("trades") and not kind in Models.TRADE_FURNITURE:continue
			for age in 7:
				var name_key:=Models.card_key(kind,age)
				if written.has(name_key):
					continue
				var ok:bool=await capture(kind,age,dir.path_join(name_key+".png"))
				if not ok:
					push_error("Cannot bake card "+name_key)
					quit(1)
					return
				written[name_key]=true
	stage.free()
	await process_frame
	print("FURNITURE_CARDS ",written.size())
	quit()
