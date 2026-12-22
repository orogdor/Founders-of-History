extends SceneTree
## Comparison of actual workshop actors on a shared scene, never concept art.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const CASES := [
	{"kind":"bronze_axeman","head":"mil_bronze_helmet","body":"mil_bronze_cuirass","hp":"greek","ap":"clean","name":"A-korintose-pronks"},
	{"kind":"bronze_spearman","head":"mil_bronze_helmet","body":"mil_bronze_cuirass","hp":"crested","ap":"wide","name":"B-harjaga-pronks"},
	{"kind":"infantry","head":"mil_negau_bronze","body":"mil_mail_shirt","hp":"peak","ap":"clean","name":"C-negau-ja-raud"},
	{"kind":"man_at_arms","head":"mil_spangenhelm","body":"mil_mail_hauberk","hp":"nordic","ap":"light","name":"D-pohjala-raud"},
	{"kind":"man_at_arms","head":"mil_spangenhelm","body":"mil_gambeson","hp":"norman","ap":"asym","name":"E-ninakaitse-ja-polster"},
	{"kind":"man_at_arms","head":"mil_kettle_hat","body":"mil_plate_cuirass","hp":"brim","ap":"wide","name":"F-laiaservaline"},
	{"kind":"man_at_arms","head":"mil_great_helm","body":"mil_plate_cuirass","hp":"great","ap":"long","name":"G-suurkiiver-ja-plaatruu"},
	{"kind":"man_at_arms","head":"mil_great_helm","body":"mil_plate_cuirass","hp":"pointed","ap":"long","name":"H-terav-visiir"},
	{"kind":"man_at_arms","head":"mil_great_helm","body":"mil_plate_cuirass","hp":"swept","ap":"asym","name":"I-pikk-kuklakaitse"},
	{"kind":"man_at_arms","head":"mil_great_helm","body":"mil_plate_cuirass","hp":"horned","ap":"wide","name":"J-sarved-ja-hari"},
	{"kind":"man_at_arms","head":"mil_spangenhelm","body":"mil_mail_hauberk","hp":"staghorn","ap":"clean","name":"K-metsavaim"},
	{"kind":"man_at_arms","head":"mil_great_helm","body":"mil_plate_cuirass","hp":"winged","ap":"clean","name":"L-tiibadega"},
]
var fails:=0
var checks:=0
var out:=""
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, m: String) -> void:
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL: ",m)
func shoot(view: SubViewport, name: String) -> void:
	if out.is_empty():return
	for frame in 2:await process_frame
	await RenderingServer.frame_post_draw
	var pic:=view.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	check(pic.save_png(out.path_join(name+".png"))==OK,"saved angles")
func run() -> void:
	root.gui_embed_subwindows=true
	root.size=Vector2i(1536,960)
	TranslationServer.set_locale("et")
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size()>0:
		out=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(out)
	for item: Dictionary in CASES:
		var spec: Dictionary={"head":item.head,"body":item.body}
		if item.hp=="horned":
			spec=Profiles.helmet(spec,item.head,"great")
			spec.forge_helmet.ornament="brush"
		elif item.hp=="staghorn":
			spec=Profiles.helmet(spec,item.head,"nordic")
		elif item.hp=="winged":
			spec=Profiles.helmet(spec,item.head,"pointed")
		spec=Profiles.helmet(spec,item.head,item.hp)
		spec=Profiles.armour(spec,item.body,item.ap)
		var d:=Workshop.new()
		d.popup_window=false
		root.add_child(d)
		d.open(item.kind,0,"standard","standard",spec)
		d.size=Vector2i(1360,820)
		d.position=(root.size-d.size)/2
		await process_frame
		d.precision.toggle.button_pressed=true
		d.precision.switch("chest")
		d.preview.forge_height=1.42
		d.preview.distance=2.55
		d.preview.frame()
		d.handles.hide()
		check(d.actor.find_child("HelmetFront",true,false)!=null,item.name+" has custom head shape")
		check(d.actor.find_child("ArmourForge",true,false)!=null,item.name+" has custom body shape")
		check(d.draft.has("armour_forge") and d.draft.has("forge_helmet"),item.name+" saved")
		var view:=d.preview.get_child(0) as SubViewport
		view.msaa_3d=Viewport.MSAA_DISABLED
		d.preview.pivot.rotation.y=.27
		await shoot(view,item.name+"-eest")
		d.preview.pivot.rotation.y=.95
		await shoot(view,item.name+"-kuljelt")
		d.queue_free()
		await process_frame
	print("PRECISION_GALLERY checks=",checks," failures=",fails)
	quit(1 if fails>0 else 0)
