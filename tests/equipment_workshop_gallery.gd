extends SceneTree
## Screenshots of the real workshop with original Godot meshes. Run with a
## display and -- <output directory> [portrait] [close]; no game data is saved.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Cases := [
	["bronze_axeman",0,{"head":"mil_bronze_helmet","body":"mil_bronze_cuirass","surface":"burnished","crest":"ridge","armour_mark":"sun","shield":"round","sword":"sun","shield_mark":"sun"}],
	["infantry",1,{"head":"mil_negau_bronze","body":"mil_mail_shirt","surface":"darkened","crest":"sun","armour_mark":"knot","shield":"oval","sword":"knot","shield_mark":"knot"}],
	["man_at_arms",2,{"head":"mil_great_helm","body":"mil_plate_cuirass","surface":"burnished","crest":"wing","armour_mark":"wing","shield":"heater","sword":"wing","shield_mark":"wing"}],
	["man_at_arms",1,{}],
]

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Pass an output folder and run with a display.")
		quit(2)
		return
	var dir := args[0]
	var portrait := "portrait" in args
	root.gui_embed_subwindows = true
	TranslationServer.set_locale("et")
	if portrait:root.size = Vector2i(390,844)
	var background := ColorRect.new()
	background.color = Color("192324")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Array in Cases:
		var dialog := Workshop.new()
		dialog.popup_window = false
		root.add_child(dialog)
		dialog.open(item[0],item[1],"standard","standard",item[2])
		var sample := str(item[0])
		if item[2].is_empty():
			dialog.rng.seed = 42064
			var generate := dialog.find_child("Generate", true, false) as Button
			generate.pressed.emit()
			sample += "-generated"
		if not portrait:
			dialog.size = Vector2i(1232,800)
			dialog.position = (root.size - dialog.size) / 2
		for i in 4:
			await process_frame
		dialog.preview.pivot.rotation.y = .20
		if "close" in args:
			var inspect := dialog.find_child("Inspect", true, false) as Button
			inspect.pressed.emit()
			sample += "-close"
		await create_timer(.30).timeout
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		var filename := dir.path_join(sample + ( "-portrait" if portrait else "") + ".png")
		if shot.save_png(filename) != OK:
			printerr("Could not save ", filename)
			quit(1)
			return
		print("EQUIPMENT_GALLERY ", filename, " ", shot.get_size(), " ", dialog.draft)
		dialog.queue_free()
		await process_frame
	quit(0)
