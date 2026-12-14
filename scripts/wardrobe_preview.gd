extends SubViewportContainer
## The tailor and armourer use the same light, scale and rotation controls.
var pivot:=Node3D.new()
var camera:=Camera3D.new()
var dragging:=false
var distance:=3.95
var fingers: Dictionary={}
var equipment_stage := false
var equipment_legs := false
var forge_height := -1.
var forge_pitch := .17
var display_world: Node3D
var display_environment: Environment
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var plinth: MeshInstance3D

func _ready() -> void:
	stretch=true
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	add_child(view)
	var world:=Node3D.new()
	display_world=world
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
	display_environment=env
	world.add_child(atmosphere)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-38,23,0)
	sun.light_energy=.78
	sun.light_color=Color("f1e0cf")
	sun.shadow_enabled=true
	world.add_child(sun)
	key_light=sun
	var ground:=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=1.1;disc.bottom_radius=1.13;disc.height=.04
	var clay:=StandardMaterial3D.new()
	clay.albedo_color=Color("756854")
	clay.roughness=.92
	disc.material=clay
	ground.mesh=disc;ground.position.y=-.022
	world.add_child(ground)
	plinth=ground
	world.add_child(pivot);pivot.rotation.y=.18
	camera.fov=31
	world.add_child(camera)
	if equipment_stage:_apply_equipment_stage()
	frame()

## Keep cloth fitting light unchanged. Metal and carved silhouettes use a
## separate stage with a neutral background and an opposite rim light.
func set_equipment_stage() -> void:
	if equipment_stage:return
	equipment_stage=true
	distance=4.2
	if is_node_ready():
		_apply_equipment_stage()
		frame()

func _apply_equipment_stage() -> void:
	display_environment.background_color=Color("202e32")
	display_environment.ambient_light_color=Color("bec7ca")
	display_environment.ambient_light_energy=.49
	key_light.rotation_degrees=Vector3(-36,-30,0)
	key_light.light_color=Color("ffead5")
	key_light.light_energy=.78
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-28,140,0)
	rim.light_color=Color("b1d6e5")
	rim.light_energy=.48
	display_world.add_child(rim)
	rim_light=rim
	var base:=plinth.mesh as CylinderMesh
	base.top_radius=.93
	base.bottom_radius=.99
	base.height=.10
	plinth.position.y=-.06
	var stage_material:=base.material as StandardMaterial3D
	stage_material.albedo_color=Color("47544d")
	var step:=MeshInstance3D.new()
	var foot:=CylinderMesh.new()
	foot.top_radius=.99
	foot.bottom_radius=1.04
	foot.height=.045
	var shadow_material:=StandardMaterial3D.new()
	shadow_material.albedo_color=Color("30413c")
	shadow_material.roughness=.96
	foot.material=shadow_material
	step.mesh=foot
	step.position.y=-.13
	display_world.add_child(step)

func set_equipment_light(mode: String) -> void:
	if not equipment_stage or not is_instance_valid(rim_light):return
	match mode:
		"day":
			display_environment.background_color=Color("4a5a58")
			display_environment.ambient_light_color=Color("c4d2d7")
			display_environment.ambient_light_energy=.55
			key_light.rotation_degrees=Vector3(-54,-33,0)
			key_light.light_color=Color("fff1d2")
			key_light.light_energy=.87
			rim_light.light_color=Color("b1d6e5");rim_light.light_energy=.25
		"dusk":
			display_environment.background_color=Color("312d38")
			display_environment.ambient_light_color=Color("aeb8d0")
			display_environment.ambient_light_energy=.42
			key_light.rotation_degrees=Vector3(-20,-48,0)
			key_light.light_color=Color("ffbf87")
			key_light.light_energy=.76
			rim_light.light_color=Color("8aaed8");rim_light.light_energy=.57
		_:
			display_environment.background_color=Color("202e32")
			display_environment.ambient_light_color=Color("bec7ca")
			display_environment.ambient_light_energy=.49
			key_light.rotation_degrees=Vector3(-36,-30,0)
			key_light.light_color=Color("ffead5")
			key_light.light_energy=.78
			rim_light.light_color=Color("b1d6e5");rim_light.light_energy=.48

func frame() -> void:
	var zoom:=inverse_lerp(1.65,4.0,clampf(distance,1.65,4.0))
	var height:=lerpf(1.51,1.04 if equipment_stage else .94,zoom)
	if equipment_stage and equipment_legs:height=lerpf(.33,1.04,zoom)
	if forge_height>=0.:height=forge_height
	camera.position=Vector3(0,height+forge_pitch,distance)
	camera.look_at(Vector3(0,height,0))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:fingers[event.index]=event.position
		else:fingers.erase(event.index)
		accept_event()
		return
	if event is InputEventScreenDrag and fingers.has(event.index):
		var points:=fingers.values()
		var old_span:float=points[0].distance_to(points[1]) if points.size()==2 else 0.
		fingers[event.index]=event.position
		if fingers.size()==1:pivot.rotation.y+=event.relative.x*.012
		elif old_span>2.:
			points=fingers.values()
			var span:float=points[0].distance_to(points[1])
			if span>2.:
				distance=clampf(distance*old_span/span,1.65,5.25)
				frame()
		accept_event()
		return
	if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:dragging=event.pressed
	if event is InputEventMouseMotion and dragging:
		pivot.rotation.y+=event.relative.x*.012
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		distance=clampf(distance+(-.32 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .32),1.65,5.25)
		frame();accept_event()
	if event is InputEventMagnifyGesture and event.factor>0:
		distance=clampf(distance/event.factor,1.65,5.25);frame();accept_event()
