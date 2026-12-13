extends SceneTree
## Synthetic touch integration at phone and desktop sizes; not device QA.
const Workshop=preload("res://scripts/equipment_workshop.gd")
var accepted: Array[Dictionary]=[]
var failures:=0
func _initialize():run.call_deferred()
func check(ok: bool,caption: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",caption)
func click(d: Workshop,button: Button) -> void:
	var p:=button.get_global_rect().get_center()+Vector2(d.position)
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=p
		event.pressed=pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame
func swipe(p:Vector2,step:Vector2) -> void:
	var down:=InputEventScreenTouch.new();down.index=0;down.position=p;down.pressed=true;Input.parse_input_event(down);await process_frame
	for i in range(1,7):
		var next:=p+step*i
		var drag:=InputEventScreenDrag.new();drag.index=0;drag.position=next;drag.relative=step;drag.screen_relative=step;Input.parse_input_event(drag);await process_frame
	var up:=InputEventScreenTouch.new();up.index=0;up.position=p+step*6;up.pressed=false;Input.parse_input_event(up);await process_frame
func run() -> void:
	root.gui_embed_subwindows=true
	TranslationServer.set_locale("et")
	for size: Vector2i in [Vector2i(1280,720),Vector2i(320,568),Vector2i(568,320)]:
		root.size=size
		for i in 3:await process_frame
		var d:=Workshop.new()
		root.add_child(d)
		d.pattern_selected.connect(func(pattern):accepted.append(pattern))
		d.open("infantry",0,"standard","standard",{})
		for i in 5:await process_frame
		var old_yaw:=d.preview.pivot.rotation.y
		await swipe(d.preview.get_global_rect().get_center()+Vector2(d.position),Vector2(12,0))
		check(not is_equal_approx(old_yaw,d.preview.pivot.rotation.y),"Swipe rotates the figure")
		var start:=d.preview.distance
		await click(d,d.find_child("Inspect",true,false))
		check(d.preview.distance<start,"Inspect button")
		await click(d,d.find_child("FitFigure",true,false))
		check(is_equal_approx(d.preview.distance,start),"Fit button")
		var scroll:=d.controls.get_parent() as ScrollContainer
		if size.x<600:
			var area:=scroll.get_global_rect()
			await swipe(Vector2(area.end.x-40,area.end.y-18)+Vector2(d.position),Vector2(0,-18))
			check(scroll.scroll_vertical>0,"Swipe scrolls the controls")
			for i in 12:await process_frame
		scroll.ensure_control_visible(d.keep_cuts)
		scroll.scroll_vertical=0
		await process_frame
		await click(d,d.keep_cuts)
		check(d.keep_cuts.button_pressed,"Toggle cosmetics")
		await click(d,d.find_child("Generate",true,false))
		check(d.draft.has("armour_mark") and not d.draft.has("body"),"Free cosmetic generation")
		var button:=d.find_child("shield_mark_sun",true,false) as Button
		scroll.ensure_control_visible(button)
		await process_frame
		await click(d,button)
		check(d.draft.get("shield_mark","")=="sun" and button.button_pressed,"Override shield ornament")
		scroll.ensure_control_visible(d.undo_button)
		await process_frame
		await click(d,d.undo_button)
		check(d.draft.has("armour_mark") and not d.draft.has("shield_mark"),"Undo")
		await click(d,d.reset_button)
		check(d.draft.is_empty(),"Reset")
		await click(d,d.undo_button)
		check(d.draft.has("armour_mark"),"Undo reset")
		var expected:=d.draft.duplicate()
		await click(d,d.get_ok_button())
		await process_frame
		check(accepted==[expected],"Confirmation")
		print("Pointer events at ",size,": ",accepted)
		accepted.clear()
		if is_instance_valid(d):d.queue_free()
		await process_frame
	print("TOUCH failures=",failures)
	quit(0 if failures==0 else 1)
