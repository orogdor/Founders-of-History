extends SceneTree
## Small evidence shot set from real rendered editor. All gear is game art.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Scenes := [
	{"file":"Rauaaeg-needitud-kiiver-ja-soomusruu","kind":"infantry","stage":"chest","view":"shell","angle":.21,
	"gear":{"head":"mil_iron_riveted_helm","helmet_front":"cheeks","body":"mil_mail_shirt",
		"forge_helmet":{"crown":"dome","height":52,"width":55,"ornament":"ridge","size":37},
		"armour_forge":{"chest_style":"lamellar","chest_width":52,"chest_curve":55,"left_width":46,"left_count":2,"hem_count":2,"hem_length":45,"cloth_tint":"forest","edge_tint":"natural","polish":31}}},
	{"file":"Kiivri-silmaavade-tappisreziim","kind":"man_at_arms","stage":"helmet","view":"face","angle":.0,
	"gear":{"head":"mil_great_helm","helmet_front":"oval_eyes","body":"mil_plate_cuirass",
		"forge_helmet":{"crown":"bascinet","height":54,"sweep":61,"opening":56,"v_opening":52,"eye_level":56,"tilt":54,"spacing":52,"grille":"dots","metal_tone":"natural","polish":40},
		"armour_forge":{"chest_style":"ribbed","left_count":2,"chest_curve":61,"polish":31,"cloth_tint":"charcoal"}}},
	{"file":"Kiivri-hari-ja-mytoloogilised-sarved","kind":"man_at_arms","stage":"helmet","view":"art","angle":.34,
	"gear":{"head":"mil_spangenhelm","helmet_front":"spectacles","body":"mil_mail_hauberk",
		"forge_helmet":{"crown":"segmented","height":54,"ornament":"brush","sides":"ram","side_layout":"pair","size":47,"angle":53,"ornament_shift":45,"ornament_finish":"dyed","polish":41},
		"armour_forge":{"chest_style":"lamellar","left_width":44,"left_count":2,"hem_length":46,"cloth_tint":"navy","polish":30}}},
	{"file":"Ruu-olakute-tappisreziim","kind":"man_at_arms","stage":"shoulders","view":"shell","angle":.12,
	"gear":{"head":"mil_kettle_hat","helmet_front":"open","body":"mil_plate_cuirass","armour_mark":"knot",
		"forge_helmet":{"crown":"brim","height":46,"width":51,"polish":28},
		"armour_forge":{"chest_style":"banded","chest_width":51,"chest_curve":49,"left_width":67,"left_height":55,"left_angle":47,"left_count":4,"left_shape":"leaf","right_width":34,"right_count":2,"right_shape":"square","hem_shape":"scalloped","hem_length":64,"hem_count":3,"polish":34,"cloth_tint":"forest","mirror":false}}},
]
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func run() -> void:
	root.gui_embed_subwindows=true
	root.size=Vector2i(1536,960)
	TranslationServer.set_locale("et")
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	var out:=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var bg:=ColorRect.new();bg.color=Color("192426");root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Dictionary in Scenes:
		var dialog:=Workshop.new()
		dialog.popup_window=false
		root.add_child(dialog)
		dialog.open(item.kind,0,"standard","standard",item.gear)
		dialog.precision.helmet_tab=item.view
		dialog.precision.toggle.button_pressed=true
		dialog.precision.switch(item.stage)
		dialog.preview.pivot.rotation.y=float(item.angle)
		dialog.preview.distance=1.88 if item.stage=="helmet" else 2.62
		dialog.preview.forge_height=1.67 if item.stage=="helmet" else 1.25
		dialog.preview.frame()
		(dialog.preview.get_child(0) as SubViewport).msaa_3d=Viewport.MSAA_DISABLED
		for i in 2:await process_frame
		if dialog.other_angle.visible:
			dialog.other_angle.button_pressed=item.stage=="helmet" and item.view=="face"
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if shot.save_png(out.path_join(item.file+".png"))!=OK:
			printerr("Capture failed: ",item.file);quit(3);return
		print("CAPTURE ",item.file)
		dialog.queue_free()
		await process_frame
	print("PRECISION_CAPTURE_OK")
	quit()
