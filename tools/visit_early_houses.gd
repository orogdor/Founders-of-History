extends "res://tools/early_village.gd"
## Side-by-side with the regular launcher, no save or terrain simulation needed.
## godot --path . --script tools/visit_early_houses.gd
const Build=preload("res://scripts/early_house_build.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
var age:=0
var step:=3
var shape:=-1
var tint:=1
var yaw:=.35
var elevation:=.29
var zoom:=1.
var roof:=true
var factory:=View.new()
var house:Node3D
var structure:Dictionary
var controls:Label

func run()->void:
	setup()
	root.size=Vector2i(1280,720)
	root.title=tr("Founders of History • Early houses")
	controls=Label.new()
	root.add_child(controls)
	controls.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	controls.grow_horizontal=Control.GROW_DIRECTION_BOTH
	controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_size_override("font_size",18)
	controls.add_theme_color_override("font_color",Color("fff3dc"))
	controls.add_theme_constant_override("outline_size",6)
	controls.add_theme_color_override("font_outline_color",Color("231812cd"))
	controls.offset_top=-47
	root.window_input.connect(action)
	rebuild_preview()
	if OS.get_cmdline_user_args().has("verify"):
		for i in 2:
			age=i
			for j in [-1,0,1,2]:
				shape=j
				rebuild_preview()
				for n in 4:
					step=n
					refresh()
					assert(structure.stage==n)
				roof=false
				refresh()
				roof=true
			await process_frame
		print("HOUSE_SHOWROOM_OK")
		stop()

func rebuild_preview()->void:
	if is_instance_valid(house):house.free()
	var key:="house" if age==0 else "house@1"
	var plan:=Period.get_plan(key) if shape<0 else Sites.design(key,shape,posmod(tint+1,4))
	house=factory.create_designed_building("house",age,plan,1,tint)
	stage.add_child(house)
	structure=Build.prepare(house,plan)
	refresh()

func refresh()->void:
	Build.update(structure,[.12,.4,.7,.95][step])
	for obj in house.get_child(0).get_children():
		if obj.has_meta("house_roof"):obj.visible=step>=2 and roof
	var title:=tr("Stone Age") if age==0 else tr("Bronze Age")
	var phase:String=[tr("Foundation"),tr("Frame"),tr("Walls and roof"),tr("Furnished")][step]
	controls.text=title+"   ·   "+phase+"      /      "+tr("1–2  Age      Space  Stage      V  Style      Tab  Plan      R  Roof      Drag  Orbit      Wheel  Zoom")
	orbit()

func orbit()->void:
	var target:=Vector3(0,1.63 if age==0 else 1.28,0)
	var direction:=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
	camera.position=target+direction*(11.7 if age==0 else 14.1)*zoom
	camera.look_at(target)

func stop()->void:
	factory.free()
	Model.clear_cache()
	stage.free()
	quit()

func action(e:InputEvent)->void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw-=e.relative.x*.008
		elevation=clampf(elevation+e.relative.y*.006,-.07,1.46)
		orbit()
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom=clampf(zoom*(.92 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.09),.24,2.1)
		orbit()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1,KEY_2:
				age=0 if e.keycode==KEY_1 else 1
				rebuild_preview()
			KEY_TAB:
				shape=(shape+2)%4-1
				rebuild_preview()
			KEY_SPACE:
				step=(step+1)%4
				refresh()
			KEY_V:
				tint=(tint+1)%8
				rebuild_preview()
			KEY_R:
				roof=not roof
				refresh()
			KEY_ESCAPE:stop()
