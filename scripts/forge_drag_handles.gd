extends Control
## Projects the forge mesh's anchor points onto the equipment preview; the
## controls edit the visual design, never the underlying rig or simulation.
signal tweak_started
signal tweaked(key: String, delta: float)
signal tweak_ended

const TEXTURE_GOLD := Color("f6ce78")
const GRAB := 15.0
var frame_points: Dictionary = {}
var camera: Camera3D
var actor: Node3D
var active := ""

var finger := -1

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(false)
	set_process_input(false)

func set_points(value: Dictionary, view_camera: Camera3D, model: Node3D) -> void:
	camera=view_camera;actor=model
	for key: String in frame_points.keys():
		if key in value:continue
		(frame_points[key].control as Control).free()
		frame_points.erase(key)
	for key: String in value:
		if frame_points.has(key):
			frame_points[key].point=value[key].point
			continue
		var b:=Control.new()
		b.name="ForgeHandle_"+key
		b.size=Vector2.ONE*GRAB*2.
		b.mouse_filter=Control.MOUSE_FILTER_STOP
		b.mouse_default_cursor_shape=Control.CURSOR_DRAG
		b.tooltip_text=str(value[key].title)
		add_child(b)
		b.gui_input.connect(_pick.bind(key))
		b.draw.connect(_paint_handle.bind(b))
		frame_points[key]={"point":value[key].point,"axis":value[key].axis,"control":b}
	set_process(not frame_points.is_empty())
	if not active.is_empty() and not frame_points.has(active):release()
	queue_redraw()

func _paint_handle(b: Control) -> void:
	var pressed:=b.name=="ForgeHandle_"+active
	var rect:=Rect2(Vector2(8,8),Vector2(14,14)) if pressed else Rect2(Vector2(10,10),Vector2(10,10))
	b.draw_rect(rect.grow(2),Color("182129e6"))
	b.draw_rect(rect,TEXTURE_GOLD if pressed else Color("473d2a"))
	b.draw_rect(rect,TEXTURE_GOLD,false,1.8,true)

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(camera) or not is_instance_valid(actor):
		release()
		return
	var view:=camera.get_viewport().get_visible_rect().size
	if view.x<=0 or view.y<=0 or size.x<=30. or size.y<=30.:
		for entry: Dictionary in frame_points.values():(entry.control as Control).hide()
		return
	var factor:=size/view
	var occupied: Array[Vector2]=[]
	var usable:=Rect2(Vector2.ONE*15.,size-Vector2.ONE*30.)
	for entry: Dictionary in frame_points.values():
		var b: Control=entry.control
		var pos:=actor.to_global(entry.point)
		var behind:=camera.is_position_behind(pos)
		var screen:=camera.unproject_position(pos)*factor
		b.visible=not behind and usable.has_point(screen)
		if not b.visible:continue
		var tip:=screen
		# Nearby features (e.g. eye width and height) otherwise cover each
		# other. Move only the hit target and draw a leader to the exact point.
		if occupied.any(func(p):return p.distance_squared_to(tip)<GRAB*GRAB*4.):
			for shift: Vector2 in [Vector2(34,-24),Vector2(-34,-24),Vector2(37,23),Vector2(-37,23),Vector2(0,-39),Vector2(0,39),Vector2(52,0),Vector2(-52,0)]:
				var candidate:=screen+shift
				if usable.has_point(candidate) and not occupied.any(func(p):return p.distance_squared_to(candidate)<GRAB*GRAB*4.):
					tip=candidate
					break
		occupied.append(tip)
		b.position=tip-Vector2.ONE*GRAB
		entry.screen=screen
		entry.tip=tip
	queue_redraw()

func _draw() -> void:
	for entry: Dictionary in frame_points.values():
		if not (entry.control as Control).visible or not entry.has("screen"):continue
		var a: Vector2=entry.screen
		var b: Vector2=entry.tip
		if a.distance_squared_to(b)<6.:continue
		draw_line(a,b,Color("d4b377"),1.15,true)
		draw_circle(a,2.4,TEXTURE_GOLD,true,-1.,true)

func _pick(event: InputEvent,key: String) -> void:
	if not active.is_empty():return
	if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		finger=-1
	elif event is InputEventScreenTouch and event.pressed:
		finger=event.index
	else:return
	accept_event()
	active=key
	(frame_points[active].control as Control).queue_redraw()
	set_process_input(true)
	tweak_started.emit()

func _input(event: InputEvent) -> void:
	if active.is_empty():return
	if event is InputEventScreenTouch and finger>=0 and (event.index!=finger and event.pressed or event.index==finger and event.canceled):
		release()
		get_viewport().set_input_as_handled()
		return
	var motion:=Vector2.ZERO
	if event is InputEventMouseMotion and finger<0 and event.device!=InputEvent.DEVICE_ID_EMULATION:
		motion=event.relative
	elif event is InputEventScreenDrag and event.index==finger:
		motion=event.relative
	elif (event is InputEventMouseButton and finger<0 and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed) or (event is InputEventScreenTouch and event.index==finger and not event.pressed):
		release();get_viewport().set_input_as_handled();return
	else:return
	var axis: Vector2=frame_points[active].axis
	var scale:=2.8/maxf(.75,size.x/420.)
	tweaked.emit(active,motion.dot(axis)*scale)
	get_viewport().set_input_as_handled()

func release() -> void:
	if active.is_empty():return
	var previous:=active
	active=""
	finger=-1
	set_process_input(false)
	if frame_points.has(previous) and is_instance_valid(frame_points[previous].control):(frame_points[previous].control as Control).queue_redraw()
	tweak_ended.emit()
