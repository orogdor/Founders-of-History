extends PanelContainer
## Optional live side angle. Reuse the main viewport's world, never
## instantiate another actor. Only redraw when there is a relevant change.
var wrapper:=SubViewportContainer.new()
var sample:=SubViewport.new()
var camera:=Camera3D.new()
var caption:=Label.new()
var previous_yaw:=100.
var requested:=false
var last_target:=""

func install(parent: Control,world: World3D) -> void:
	name="ForgeSideInset"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",preload("res://scripts/ui_theme.gd").box(Color("172d36ed"),Color("846f42"),1,6,3,3))
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,6)
	offset_left=-152.;offset_right=-6.
	offset_top=57.;offset_bottom=229.
	var column:=VBoxContainer.new()
	column.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(column)
	wrapper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wrapper.size_flags_vertical=Control.SIZE_EXPAND_FILL
	wrapper.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wrapper.stretch=true
	wrapper.custom_minimum_size=Vector2(122,145)
	column.add_child(wrapper)
	wrapper.add_child(sample)
	sample.render_target_update_mode=SubViewport.UPDATE_DISABLED
	sample.world_3d=world
	sample.add_child(camera)
	camera.current=true
	camera.fov=27.
	caption.text=tr("Other angle")
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",12)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(caption)
	hide()

func follow(pivot_angle:float,target:String,width:float,walking:bool,force:=false) -> void:
	var should_show:=requested and not target.is_empty() and width>=495. and not walking
	if not should_show:
		if visible:hide()
		return
	if visible and absf(pivot_angle-previous_yaw)<.055 and target==last_target and not force:return
	show()
	previous_yaw=pivot_angle
	last_target=target
	var head:=target=="helmet"
	var y:=1.65 if head else (1.29 if target in ["chest","shoulders"] else 1.04)
	var orbit:=1.31+pivot_angle
	var radius:=1.33 if head else 1.86
	camera.position=Vector3(sin(orbit)*radius,y+.10,cos(orbit)*radius)
	camera.look_at(Vector3(0,y,0.))
	sample.render_target_update_mode=SubViewport.UPDATE_ONCE
