extends SceneTree
## Visual QA from the actual equipment workshop. Runs only with a renderer.
## -s tests/equipment_pieces_gallery.gd -- <output-dir> [portrait]
const Workshop=preload("res://scripts/equipment_workshop.gd")
const Cases:=[
	["spearman",0,{"head":"stone_fur_hood","body":"mil_hide_armor","crest":"ridge","armour_mark":"knot","legs":"wraps"},"early-wraps"],
	["bronze_axeman",0,{"head":"mil_bronze_helmet","body":"mil_bronze_cuirass","surface":"burnished","crest":"ridge","armour_mark":"sun","legs":"greaves","shield":"round","sword":"sun"},"bronze-greaves"],
	["infantry",1,{"head":"mil_negau_bronze","body":"mil_mail_shirt","surface":"darkened","crest":"sun","armour_mark":"knot","legs":"hide","shield":"oval","sword":"knot"},"iron-hide"],
	["man_at_arms",2,{"head":"mil_great_helm","body":"mil_plate_cuirass","surface":"burnished","crest":"wing","armour_mark":"wing","legs":"greaves","shield":"heater","sword":"wing"},"medieval-greaves"],
	["line_infantry",4,{"head":"mil_shako","body":"mil_team_coat","crest":"sun","armour_mark":"wing","legs":"padded"},"industrial-gaiters"],
]
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func shot(path: String) -> bool:
	for frame in 3:await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	var result:=frame.save_png(path)
	print("PIECES_GALLERY ",path," size=",frame.get_size()," result=",result)
	return result==OK

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var portrait := "portrait" in args
	root.gui_embed_subwindows=true
	TranslationServer.set_locale("et")
	if portrait:root.size=Vector2i(390,844)
	var background:=ColorRect.new()
	background.color=Color("192324")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var failed:=false
	for entry: Array in Cases:
		var dialog:=Workshop.new()
		dialog.popup_window=false
		root.add_child(dialog)
		dialog.open(entry[0],entry[1],"standard","standard",entry[2])
		if not portrait:
			dialog.size=Vector2i(1232,800)
			dialog.position=(root.size-dialog.size)/2
		await create_timer(.30).timeout
		var leg_mesh:=dialog.actor.find_child("LegGuards",true,false) as MeshInstance3D
		if leg_mesh==null:
			printerr("No leg guards rendered for ",entry[3])
			failed=true
			continue
		var tag:=str(entry[3])+("-portrait" if portrait else "")
		dialog.preview.pivot.rotation.y=.23
		if not await shot(args[0].path_join(tag+".png")):failed=true
		var camera:=dialog.find_child("InspectLegs",true,false) as Button
		if camera!=null:
			camera.pressed.emit()
			if not await shot(args[0].path_join(tag+"-detail.png")):failed=true
		elif not portrait:
			printerr("No leg inspection button")
			failed=true
		dialog.queue_free()
		await process_frame
	quit(1 if failed else 0)
