extends SceneTree
## Actual popup entry point, selectors and wearer. Run with a display and
## -- <output-dir> for close-up evidence, or headless for the same UI checks.
const Workshop=preload("res://scripts/equipment_workshop.gd")
const Cases:=[
	["bronze_axeman","mil_bronze_helmet","mil_bronze_cuirass","cheeks"],
	["man_at_arms","mil_spangenhelm","mil_mail_hauberk","nasal"],
	["man_at_arms","mil_spangenhelm","mil_mail_hauberk","spectacles"],
	["man_at_arms","mil_great_helm","mil_plate_cuirass","slit"],
	["man_at_arms","mil_great_helm","mil_plate_cuirass","paired"],
	["man_at_arms","mil_great_helm","mil_plate_cuirass","tapered"],
	["man_at_arms","mil_great_helm","mil_plate_cuirass","oval_eyes"],
]
var failures:=0
var checks:=0

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)

func shoot(path:String) -> void:
	for frame in 4:await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	check(pic.save_png(path)==OK,"Screenshot saved")

func run() -> void:
	root.gui_embed_subwindows=true
	TranslationServer.set_locale("et")
	var display:=DisplayServer.get_name()!="headless"
	var args:=OS.get_cmdline_user_args()
	var render:=display and not args.is_empty()
	var bg:=ColorRect.new()
	bg.color=Color("192324")
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Array in Cases:
		var dialog:=Workshop.new()
		dialog.popup_window=false
		root.add_child(dialog)
		dialog.open(item[0],0,"standard","standard",{"head":item[1],"body":item[2]})
		dialog.size=Vector2i(1260,790)
		dialog.position=(root.size-dialog.size)/2
		await process_frame
		var popup:=dialog.find_child("helmet_front",true,false) as OptionButton
		var index:=-1
		for i in popup.item_count:
			if popup.get_item_metadata(i)==item[3]:index=i
		check(index>=0 and popup.visible,"Valid "+str(item[3])+" in the real dropdown")
		if index<0:
			dialog.queue_free()
			continue
		popup.item_selected.emit(index)
		await process_frame
		var helmet:=dialog.actor.find_child("HelmetFront",true,false) as MeshInstance3D
		check(helmet!=null,"real fitted face")
		if helmet!=null:
			check(helmet.mesh.get_meta("helmet_form")==item[3],"chosen form reaches actual mesh")
			check(helmet.skin!=null and helmet.layers>0,"visible fitted custom shell")
			check(helmet.get_parent().layers==0,"original cannot cover the new opening")
		if render:
			var inspect:=dialog.find_child("Inspect",true,false) as Button
			inspect.pressed.emit()
			dialog.preview.pivot.rotation.y=.22
			await shoot(args[0].path_join(str(item[3])+".png"))
			if str(item[3]) in ["spectacles","tapered"]:
				dialog.preview.pivot.rotation.y=.78
				await shoot(args[0].path_join(str(item[3])+"-side.png"))
		var undo:=dialog.find_child("Undo",true,false) as Button
		undo.pressed.emit()
		await process_frame
		check(dialog.actor.find_child("HelmetFront",true,false)==null,"undo restores original geometry")
		dialog.queue_free()
		await process_frame
	print("HELMET_WORKSHOP checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
