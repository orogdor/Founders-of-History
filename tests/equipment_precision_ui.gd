extends SceneTree
## Actual workshop, window hit-tested dragging, and PNGs from the real
## model renderer. Optional command-line output directory enables pictures.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")
const Humans = preload("res://scripts/human_factory.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Art = preload("res://scripts/forge_profiles.gd")
var failures:=0
var checks:=0
var submitted: Array[Dictionary]=[]
var out:=""
var renderer:=false

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool, caption: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",caption)

func settle(n:=3) -> void:
	for i in n:await process_frame

func shot(name: String) -> void:
	if not renderer:return
	await settle(2)
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	check(pic.save_png(out.path_join(name+".png"))==OK,"wrote "+name)

func choose(d: Workshop,key: String,id: Variant) -> void:
	var o:=d.find_child("ForgeChoice_"+key,true,false) as OptionButton
	check(o!=null,"selector exists: "+key)
	if o==null:return
	for i: int in o.item_count:
		if o.get_item_metadata(i)==id:
			o.select(i)
			o.item_selected.emit(i)
			await settle()
			return
	check(false,"selectable option "+str(id)+" in "+key)

func slide(d: Workshop,key: String,value: int) -> void:
	var control:=d.find_child("ForgeValue_"+key,true,false) as HSlider
	check(control!=null,"editable slider: "+key)
	if control!=null:control.value=value
	await settle()

func button(d: Workshop,key: String) -> void:
	var b:=d.find_child(key,true,false) as BaseButton
	check(b!=null,"button exists: "+key)
	if b!=null:b.pressed.emit()
	await settle()

func drag_on_model(d: Workshop,key: String, delta: Vector2, touch:=false) -> void:
	var c:=d.find_child("ForgeHandle_"+key,true,false) as Control
	check(c!=null and c.visible,"visible model handle: "+key)
	if c==null or not c.visible:return
	var p:=c.get_global_rect().get_center()+Vector2(d.position)
	var initial: float=float(d.precision.current().get(key,d.precision.defaults_for(key)))
	var undos:=d.undo_stack.size()
	var start_yaw:=d.preview.pivot.rotation.y
	var old:=d.draft.duplicate(true)
	if touch:
		var down:=InputEventScreenTouch.new()
		down.position=p;down.pressed=true
		Input.parse_input_event(down)
	else:
		var ghost:=InputEventMouseMotion.new()
		ghost.position=p;ghost.global_position=p
		Input.parse_input_event(ghost)
		var down:=InputEventMouseButton.new()
		down.button_index=MOUSE_BUTTON_LEFT;down.position=p;down.global_position=p;down.pressed=true
		Input.parse_input_event(down)
	await settle(2)
	check(d.handles.active==key,"correct handle is captured rather than the nearby ones")
	for i in range(1,5):
		if touch:
			var move:=InputEventScreenDrag.new()
			move.position=p+delta*i;move.relative=delta;move.screen_relative=delta
			Input.parse_input_event(move)
		else:
			var move:=InputEventMouseMotion.new()
			move.position=p+delta*i;move.global_position=move.position
			move.relative=delta;move.button_mask=MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(move)
		await settle(2)
	if touch:
		var up:=InputEventScreenTouch.new()
		up.position=p+delta*4;up.pressed=false
		Input.parse_input_event(up)
	else:
		var up:=InputEventMouseButton.new()
		up.button_index=MOUSE_BUTTON_LEFT;up.position=p+delta*4;up.global_position=up.position;up.pressed=false
		Input.parse_input_event(up)
	await settle(3)
	var updated:=float(d.precision.current().get(key,d.precision.defaults_for(key)))
	check(is_equal_approx(start_yaw,d.preview.pivot.rotation.y),"handle drag does not orbit")
	check(d.draft.get("armour_forge",{})==old.get("armour_forge",{}),"helmet handle leaves the body parameters intact")
	check(absf(updated-initial)>=2.,"handle changes control directly: "+key)
	check(d.undo_stack.size()==mini(16,undos+1),"single undo per direct drag")

func touch_orbit(d: Workshop) -> void:
	var rect:=d.preview.get_global_rect()
	var p:=rect.position+rect.size*Vector2(.23,.72)+Vector2(d.position)
	var initial: Dictionary=d.draft.duplicate(true)
	var yaw:=d.preview.pivot.rotation.y
	var down:=InputEventScreenTouch.new()
	down.position=p;down.pressed=true
	Input.parse_input_event(down)
	await settle(2)
	for i in range(1,4):
		var move:=InputEventScreenDrag.new()
		move.position=p+Vector2(12.,0.)*i;move.relative=Vector2(12.,0.);move.screen_relative=move.relative
		Input.parse_input_event(move)
		await settle(2)
	var up:=InputEventScreenTouch.new()
	up.position=p+Vector2(36.,0.);up.pressed=false
	Input.parse_input_event(up)
	await settle()
	check(not is_equal_approx(yaw,d.preview.pivot.rotation.y),"touch on empty space orbits")
	check(d.draft==initial,"orbit does not change current pattern")

func touch_cancel(d: Workshop,key: String) -> void:
	var c:=d.find_child("ForgeHandle_"+key,true,false) as Control
	if c==null or not c.visible:
		check(false,"touch-cancel handle visible");return
	var p:=c.get_global_rect().get_center()+Vector2(d.position)
	var down:=InputEventScreenTouch.new()
	down.position=p;down.pressed=true
	Input.parse_input_event(down)
	await settle(2)
	check(d.handles.active==key,"touch-cancel starts a handle")
	var cancel:=InputEventScreenTouch.new()
	cancel.position=p+Vector2(-65,75);cancel.pressed=true;cancel.index=1
	Input.parse_input_event(cancel)
	await settle()
	check(d.handles.active.is_empty(),"second touch releases the first handle")
	var current: Dictionary=d.draft.duplicate(true)
	var move:=InputEventScreenDrag.new()
	move.position=p+Vector2(0.,-23.);move.relative=Vector2(0.,-23.);move.screen_relative=move.relative
	Input.parse_input_event(move)
	await settle()
	check(d.draft==current,"stale pointer does not continue changing shape")
	for i in 2:
		var up:=InputEventScreenTouch.new()
		up.position=p;up.index=i;up.pressed=false
		Input.parse_input_event(up)
	await settle()

func armour_mesh(a: Node3D) -> MeshInstance3D:
	return a.find_child("ArmourForge",true,false) as MeshInstance3D

func helmet_mesh(a: Node3D) -> MeshInstance3D:
	return a.find_child("HelmetFront",true,false) as MeshInstance3D

func run() -> void:
	Tailor.data()
	root.gui_embed_subwindows=true
	TranslationServer.set_locale("et")
	renderer=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size()>0
	if renderer:
		out=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1536,960)
	var bg:=ColorRect.new();bg.color=Color("192426");root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var workshop:=Workshop.new()
	workshop.popup_window=false
	root.add_child(workshop)
	workshop.pattern_selected.connect(func(p):submitted.append(p))
	var baseline: Dictionary={"head":"mil_great_helm","body":"mil_plate_cuirass","helmet_front":"oval_eyes"}
	workshop.open("man_at_arms",0,"standard","standard",baseline)
	if renderer:(workshop.preview.get_child(0) as SubViewport).msaa_3d=Viewport.MSAA_DISABLED
	workshop.size=Vector2i(1370,840);workshop.position=(root.size-workshop.size)/2
	await settle()
	check(not workshop.precision.body.visible,"standard workshop still opens collapsed")
	workshop.precision.toggle.button_pressed=true
	await settle()
	check(workshop.preview.forge_height>0. and workshop.forge_angles.visible,"focus and front/side cameras")
	await choose(workshop,"helmet_profile","pointed")
	check(workshop.draft.get("helmet_front")=="beak","starting profile changes actual face")
	await choose(workshop,"crown","sallet")
	var hem0:=helmet_mesh(workshop.actor)
	check(hem0!=null and hem0.skin!=null,"actual skinned model in preview")
	var a: Mesh=hem0.mesh if hem0!=null else null
	await slide(workshop,"height",76)
	check(workshop.draft.get("forge_helmet",{}).get("height",0)==76,"independent helmet height saved")
	var height_edit:=workshop.find_child("ForgeNumber_height",true,false) as SpinBox
	check(height_edit!=null,"exact numerical entry available")
	if height_edit!=null:
		height_edit.value=73
		check(workshop.draft.get("forge_helmet",{}).get("height",0)==73,"typed value updated the same shape")
	var hem1:=helmet_mesh(workshop.actor)
	check(hem1!=null and hem1.mesh!=a,"slider replaces the actual mesh")
	await drag_on_model(workshop,"height",Vector2(0,5))
	await button(workshop,"ForgeHelmet_face")
	await choose(workshop,"helmet_front","hex")
	await slide(workshop,"opening",72)
	await slide(workshop,"v_opening",64)
	await slide(workshop,"spacing",64)
	await slide(workshop,"tilt",62)
	await slide(workshop,"eye_level",54)
	await choose(workshop,"grille","diamond")
	await shot("01-kiivri-naoava")
	await button(workshop,"ForgeHelmet_art")
	await choose(workshop,"ornament","plume")
	await choose(workshop,"sides","horns")
	await choose(workshop,"side_layout","pair")
	await slide(workshop,"size",62)
	await slide(workshop,"ornament_shift",60)
	check(workshop.draft.get("forge_helmet",{}).get("ornament","")=="plume" and workshop.draft.get("forge_helmet",{}).get("sides","")=="horns","crest plus fantasy horns independently retained")
	await shot("02-hari-ja-sarved")
	await button(workshop,"ForgeSide")
	check(is_equal_approx(workshop.preview.pivot.rotation.y,1.4),"side camera")
	await shot("03-kiiver-kuljevaates")
	await button(workshop,"ForgeFront")
	var walk:=workshop.find_child("ForgeWalkPreview",true,false) as Button
	check(walk!=null,"walk preview is available without leaving forge")
	if walk!=null:
		walk.button_pressed=true
		await settle()
		check(workshop.forge_walking and workshop.handles.frame_points.is_empty(),"walk preview suspends drag markers")
		walk.button_pressed=false
		await settle()
		check(not workshop.forge_walking and not workshop.handles.frame_points.is_empty(),"return to still editing restores markers")
	var angle:=workshop.find_child("ForgeOtherAngle",true,false) as Button
	check(angle!=null,"optional alternate angle built")
	if angle!=null and angle.visible:
		angle.button_pressed=true
		await settle()
		check(workshop.inset.visible,"auxiliary viewport shares the live figure")
		angle.button_pressed=false
	await button(workshop,"ForgeTab_chest")
	await choose(workshop,"armour_profile","asym")
	await slide(workshop,"chest_curve",62)
	await choose(workshop,"chest_style","fluted" if "fluted" in Rules.ArmourForge.chest_styles("mil_plate_cuirass") else "ribbed")
	await choose(workshop,"cloth_tint","forest")
	await choose(workshop,"edge_tint","ochre")
	await choose(workshop,"armour_mark","knot")
	await slide(workshop,"badge_x",62)
	var armour:=armour_mesh(workshop.actor)
	check(armour!=null and armour.skin!=null,"actual armour preview replacement")
	await button(workshop,"ForgeTab_shoulders")
	await button(workshop,"ForgeSide_right")
	await slide(workshop,"right_count",2)
	await slide(workshop,"right_width",42)
	await choose(workshop,"right_shape","square")
	await button(workshop,"ForgeSide_left")
	await slide(workshop,"left_width",68)
	await slide(workshop,"left_count",4)
	await choose(workshop,"left_shape","leaf")
	await slide(workshop,"left_angle",51)
	var armour_detail: Dictionary=workshop.draft.get("armour_forge",{})
	check(not armour_detail.get("mirror",true) and int(armour_detail.get("left_width",0))!=int(armour_detail.get("right_width",0)),"different left and right shoulder survives edits")
	await shot("04-ruu-olakud")
	var pinned:=workshop.draft.duplicate(true)
	await button(workshop,"ForgePin")
	await slide(workshop,"left_width",60)
	var compare:=workshop.find_child("ForgeCompare",true,false) as Button
	compare.button_pressed=true
	await settle()
	check(workshop.actor.get_meta("human_kit")==pinned,"comparison shows the previous model without discarding changes")
	check(workshop.draft.armour_forge.left_width==60,"comparison leaves draft intact")
	compare.button_pressed=false
	check(workshop.actor.get_meta("human_kit")==workshop.draft,"return to editing shows current model")
	await button(workshop,"ForgeResetPart")
	check(workshop.draft.armour_forge.mirror and workshop.draft.armour_forge.chest_curve==62,"part reset leaves chest settings intact")
	await button(workshop,"Undo")
	check(not workshop.draft.armour_forge.mirror,"undo restores asymmetric shoulder edits")
	await button(workshop,"ForgeTab_hem")
	await slide(workshop,"hem_count",3)
	await choose(workshop,"hem_shape","tabs")
	await slide(workshop,"hem_length",67)
	await slide(workshop,"hem_overlap",66)
	await shot("05-ruu-allaar")
	await button(workshop,"ForgeTab_waist")
	await slide(workshop,"belt_width",62)
	await slide(workshop,"waist_width",56)
	await button(workshop,"ForgeTab_chest")
	await shot("06-ruu-rind")
	var expected:=workshop.draft.duplicate(true)
	var json: Dictionary=JSON.parse_string(JSON.stringify(expected))
	check(Rules.clean("man_at_arms",json)==expected,"sanitized JSON reopens identically")
	var no_forge:=expected.duplicate(true);no_forge.erase("forge_helmet");no_forge.erase("armour_forge")
	check(Rules.pattern_cost("man_at_arms",expected)==Rules.pattern_cost("man_at_arms",no_forge),"all precision edits cosmetic")
	check(Rules.fitting_time("man_at_arms","standard",expected)==Rules.fitting_time("man_at_arms","standard",no_forge),"no invisible time costs")
	check(not Rules.clean("stone_spearman",expected).has("forge_helmet"),"Stone Age never gains steel kit")
	var earlier:=Rules.clean("bronze_axeman",expected)
	check(earlier.get("head","")!="mil_great_helm" and earlier.get("helmet_front","")!="hex","Bronze cannot order steel face design")
	check(not Rules.clean("man_at_arms",{"forge_helmet":{"height":INF}}).has("forge_helmet"),"malformed shape denied")
	workshop.confirmed.emit()
	await settle()
	check(submitted==[expected],"actual popup confirmation hands off the cosmetic kit")
	var reloaded:=Humans.create("man",3,"",19,0,"man_at_arms","field","standard",Rules.clean("man_at_arms",json))
	root.add_child(reloaded);await settle()
	check(helmet_mesh(reloaded)!=null and armour_mesh(reloaded)!=null,"same visual kit worn by a newly spawned unit after JSON roundtrip")
	reloaded.queue_free()
	await settle()
	var portrait:=Workshop.new()
	root.size=Vector2i(414,820);await settle()
	root.add_child(portrait)
	portrait.open("man_at_arms",0,"standard","standard",baseline)
	await settle()
	portrait.precision.toggle.button_pressed=true
	await settle()
	var hit:=portrait.find_child("ForgeHandle_height",true,false) as Control
	check(hit!=null and hit.visible,"portrait layout still projects handle")
	if hit!=null and hit.visible:
		await drag_on_model(portrait,"height",Vector2(0,-5),true)
		await touch_cancel(portrait,"height")
	await touch_orbit(portrait)
	print("PRECISION_UI checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
