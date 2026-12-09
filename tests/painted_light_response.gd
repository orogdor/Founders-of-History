extends SceneTree
## Run with the real renderer: godot --path . -s tests/painted_light_response.gd
const Surface=preload("res://scripts/painted_surface.gdshader")
const Height=preload("res://assets/painted/variants/reed_0_height.png")
var camera:=Camera3D.new()
var key:=DirectionalLight3D.new()
var material:=ShaderMaterial.new()
var flat_height:ImageTexture

func _initialize()->void:
	run.call_deferred()

func response(distance:float, use_relief:bool)->float:
	camera.position=Vector3(0.,distance,.01)
	camera.look_at(Vector3.ZERO,Vector3.FORWARD)
	material.set_shader_parameter("height_map",Height if use_relief else flat_height)
	var views:Array[Image]=[]
	for side:float in [-1.,1.]:
		key.position=Vector3(side*12.,5.,4.)
		key.look_at(Vector3.ZERO)
		await process_frame
		await RenderingServer.frame_post_draw
		views.append(root.get_texture().get_image())
	var center:=root.size/2
	var total:=0.
	var count:=0
	for y in range(center.y-65,center.y+66,2):
		for x in range(center.x-85,center.x+86,2):
			total+=absf(views[0].get_pixel(x,y).get_luminance()-views[1].get_pixel(x,y).get_luminance())
			count+=1
	return total*255./count

func run()->void:
	if DisplayServer.get_name()=="headless":
		printerr("PAINTED_LIGHT_RESPONSE requires a real renderer")
		quit(3)
		return
	root.size=Vector2i(640,420)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE
	env.environment.ambient_light_energy=.25
	root.add_child(env)
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=10.
	camera.current=true
	root.add_child(key)
	key.light_energy=.94
	var plane:=MeshInstance3D.new()
	var shape:=PlaneMesh.new()
	shape.size=Vector2(9.,9.)
	plane.mesh=shape
	root.add_child(plane)
	var solid:=Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	solid.fill(Color(.48,.48,.48))
	var paint:=ImageTexture.create_from_image(solid)
	solid.fill(Color(.5,.5,.5))
	flat_height=ImageTexture.create_from_image(solid)
	material.shader=Surface
	material.set_shader_parameter("albedo_map",paint)
	material.set_shader_parameter("texture_scale",Vector3(2.,2.,1.))
	material.set_shader_parameter("material_roughness",.94)
	material.set_shader_parameter("depth_m",.027)
	plane.material_override=material
	var near_delta:=await response(22.,true)
	var middle_delta:=await response(41.,true)
	var flat_delta:=await response(41.,false)
	var far_delta:=await response(65.,true)
	print("PAINTED_LIGHT_RESPONSE levels/255 near=",near_delta," middle=",middle_delta," flat=",flat_delta," far=",far_delta)
	quit(0 if near_delta>1.0 and middle_delta>flat_delta+.55 and middle_delta>far_delta+.55 and flat_delta<.5 and far_delta<.5 else 1)
