extends SubViewportContainer
## The tailor and armourer use the same light, scale and rotation controls.
var pivot:=Node3D.new()
var camera:=Camera3D.new()
var dragging:=false
var distance:=3.95

func _ready() -> void:
	stretch=true
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	add_child(view)
	var world:=Node3D.new()
	view.add_child(world)
	var atmosphere:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4a5354")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b8c5cb")
	env.ambient_light_energy=.55
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	atmosphere.environment=env
	world.add_child(atmosphere)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-38,23,0)
	sun.light_energy=.78
	sun.light_color=Color("f1e0cf")
	sun.shadow_enabled=true
	world.add_child(sun)
	var ground:=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=1.1;disc.bottom_radius=1.13;disc.height=.04
	var clay:=StandardMaterial3D.new()
	clay.albedo_color=Color("756854")
	clay.roughness=.92
	disc.material=clay
	ground.mesh=disc;ground.position.y=-.022
	world.add_child(ground)
	world.add_child(pivot);pivot.rotation.y=.18
	camera.fov=31
	world.add_child(camera)
	frame()

func frame() -> void:
	var zoom:=inverse_lerp(1.65,4.0,clampf(distance,1.65,4.0))
	var height:=lerpf(1.51,.94,zoom)
	camera.position=Vector3(0,height+.17,distance)
	camera.look_at(Vector3(0,height,0))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:dragging=event.pressed
	if event is InputEventMouseMotion and dragging or event is InputEventScreenDrag:
		pivot.rotation.y+=event.relative.x*.012
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		distance=clampf(distance+(-.32 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .32),1.65,5.25)
		frame();accept_event()
	if event is InputEventMagnifyGesture and event.factor>0:
		distance=clampf(distance/event.factor,1.65,5.25);frame();accept_event()
