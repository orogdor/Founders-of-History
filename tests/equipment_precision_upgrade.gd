extends SceneTree
## Workshop V2: authored presets, independently editable fittings, writable
## art only, lighting/camera neutral to recipes and no advancement bypass.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")

var checked:=0
var failed:=0
var captures: String
var actual: bool

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checked+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",what)

func settle(n:=3) -> void:
	for i in n:await process_frame

func option(w: Workshop,key: String,id: Variant) -> void:
	var field:=w.find_child("ForgeChoice_"+key,true,false) as OptionButton
	check(field!=null,"selector "+key)
	if field==null:return
	for i: int in field.item_count:
		if field.get_item_metadata(i)==id:
			field.select(i)
			field.item_selected.emit(i)
			await settle()
			return
	check(false,key+" contains "+str(id))

func click(w: Workshop,key: String) -> void:
	var b:=w.find_child(key,true,false) as BaseButton
	check(b!=null,"button "+key)
	if b!=null:b.pressed.emit()
	await settle()

func slider(w: Workshop,key: String,v: int) -> void:
	var field:=w.find_child("ForgeValue_"+key,true,false) as HSlider
	check(field!=null,"slider "+key)
	if field!=null:field.value=v
	await settle()

func pic(name: String) -> void:
	if not actual:return
	await settle(4)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	check(img.save_png(captures.path_join(name+".png"))==OK,"saved rendered "+name)

func setup(kind: String,spec: Dictionary) -> Workshop:
	var w:=Workshop.new()
	w.popup_window=false
	root.add_child(w)
	w.open(kind,0,"standard","standard",spec)
	w.precision.toggle.button_pressed=true
	return w

func run() -> void:
	Tailor.data()
	root.gui_embed_subwindows=true
	root.size=Vector2i(1504,912)
	TranslationServer.set_locale("et")
	var args:=OS.get_cmdline_user_args()
	actual=DisplayServer.get_name()!="headless" and not args.is_empty()
	if actual:
		captures=args[0]
		DirAccess.make_dir_recursive_absolute(captures)
	var bg:=ColorRect.new();bg.color=Color("192426");root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	check("attic_guard" in Profiles.helmet_options("mil_bronze_helmet","history"),"bronze gets a historical model")
	check("nordic" in Profiles.helmet_options("mil_spangenhelm","history"),"earlier Nordic option still available")
	check("vault" in Profiles.helmet_options("mil_great_helm","history"),"historical medieval model shown")
	check("tide" in Profiles.helmet_options("mil_great_helm","myth"),"mythic medieval model shown")
	check("tide" not in Profiles.helmet_options("mil_great_helm","history"),"historical lens filters mythic out")
	check("vault" not in Profiles.helmet_options("mil_bronze_helmet"),"bronze never offers steel visor design")
	check("dawn_wing" not in Profiles.armour_options("mil_hide_armor"),"fantasy template cannot smuggle iron into hide")
	check("forest_path" in Profiles.armour_options("mil_hide_armor"),"simple materials support fitting, too")
	check("town_livery" not in Profiles.armour_options("mil_bronze_cuirass"),"bronze does not offer a studded jack")
	check("dawn_wing" in Profiles.armour_options("mil_plate_cuirass","myth"),"fantasy plates clearly grouped")
	var w:=setup("man_at_arms",{"head":"mil_great_helm","body":"mil_plate_cuirass","forge_helmet":{"crown":"barrel","ornament":"brush","sides":"ram","size":43,"angle":58,"ornament_shift":62},"helmet_front":"oval_eyes"})
	await settle(5)
	var base_price:=Rules.pattern_cost(w.kind,w.draft)
	var old:=w.precision.current()
	check(w.precision.defaults_for("side_size")==int(old.get("size",50)),"legacy single knob still sets side size")
	await option(w,"profile_filter","history")
	var pick:=w.find_child("ForgeChoice_helmet_profile",true,false) as OptionButton
	var historic_count:=pick.item_count if is_instance_valid(pick) else 0
	check(historic_count>1,"historical choices populate in real UI")
	await option(w,"helmet_profile","vault")
	check(w.draft.get("helmet_front")=="bellows" and w.draft.forge_helmet.crown=="sugarloaf","new preset changes two fitted parts")
	await click(w,"ForgeHelmet_shell")
	await option(w,"nape","scales")
	await click(w,"ForgeHelmet_finish")
	await option(w,"brow","laurel")
	await option(w,"trim_tone","aged")
	await slider(w,"wear",61)
	check(w.draft.forge_helmet.get("wear")==61 and w.draft.forge_helmet.get("nape")=="scales","new finish and nape saved independently")
	if actual:await pic("01-Ruutli-kiiver-tootuba")

	await option(w,"profile_filter","myth")
	await option(w,"helmet_profile","tide")
	await click(w,"ForgeHelmet_art")
	var before: Dictionary=w.draft.duplicate(true)
	await slider(w,"side_size",72)
	await slider(w,"side_angle",44)
	await option(w,"crest_dye","brick")
	check(w.draft.forge_helmet.get("crest_dye")=="brick","crest colour assigned independently of side finish")
	check(w.draft.forge_helmet.side_size==72 and w.draft.forge_helmet.side_angle==44 and w.draft.forge_helmet.get("size")==before.forge_helmet.get("size"),"crown and side ornaments do not share sliders")
	check(w.draft.forge_helmet.get("sides")=="fins","crest and side ornaments coexist")
	var flat:=w.draft.duplicate(true)
	var light:=w.find_child("ForgeLighting",true,false) as OptionButton
	for i: int in light.item_count:
		light.select(i);light.item_selected.emit(i)
		await settle()
	check(w.draft==flat and w.preview.key_light.light_color==Color("ffbf87"),"lighting is live preview only")
	await click(w,"ForgeMapView")
	check(w.forge_map and w.preview.forge_pitch>1. and w.draft==flat,"distance and elevated view do not edit the draft")
	await click(w,"ForgeFront")
	check(not w.forge_map and w.preview.distance<3 and w.draft==flat,"front from above restores editing")
	await option(w,"sides","none")
	check(not w.draft.forge_helmet.has("sides") and w.draft.forge_helmet.get("ornament")=="plume","remove just the side fins")
	await option(w,"sides","fins")
	await slider(w,"side_size",53)
	await pic("02-Merekiivri-kaunistused")

	var helmet_frozen: Dictionary=w.draft.get("forge_helmet",{}).duplicate(true)
	await click(w,"ForgeTab_chest")
	await option(w,"profile_filter","history")
	await option(w,"armour_profile","sun_guard")
	check(w.draft.armour_forge.chest_style=="chevron" and w.draft.armour_forge.border_style=="frets","historical template changes profile and trim")
	await option(w,"collar_style","shawl")
	await option(w,"border_style","vine")
	await click(w,"ForgeTab_waist")
	await option(w,"buckle_style","lozenge")
	await option(w,"drape_style","twin")
	await slider(w,"drape_length",65)
	check(w.draft.armour_forge.drape_style=="twin" and w.draft.armour_forge.drape_length==65,"cloth panel shape and length saved")
	await click(w,"ForgeTab_hem")
	await option(w,"hem_shape","rider")
	check(w.draft.armour_forge.collar_style=="shawl" and w.draft.armour_forge.border_style=="vine" and w.draft.armour_forge.buckle_style=="lozenge","independent armor selections persist across tabs")
	check(w.draft.forge_helmet==helmet_frozen,"editing armour leaves helmet untouched")
	var undo: Dictionary=w.draft.duplicate(true)
	await click(w,"ForgeVariation")
	check(w.draft!=undo and w.draft.forge_helmet==helmet_frozen,"vary only active part does not change helmet")
	for key: String in ["chest_style","buckle_style","collar_style","border_style","left_shape","drape_style","drape_length"]:
		check(w.draft.armour_forge[key]==undo.armour_forge[key],"vary hem preserves "+key)
	w.undo_button.pressed.emit()
	await settle()
	check(w.draft==undo,"a single undo restores part variation")
	await click(w,"ForgeResetPart")
	check(w.draft.armour_forge.hem_shape==Rules.ArmourForge.defaults("mil_plate_cuirass").hem_shape and w.draft.armour_forge.buckle_style=="lozenge","reset hem restores just that part")
	await click(w,"ForgeTab_chest")
	await option(w,"profile_filter","myth")
	await option(w,"armour_profile","dawn_wing")
	check(w.draft.armour_forge.left_shape=="gryphon" and w.draft.armour_forge.collar_style=="fan","mythic template has new vanity forms")
	check(w.draft.forge_helmet==helmet_frozen,"new body template preserves helmet design")
	check(Rules.pattern_cost(w.kind,w.draft)==base_price,"new selected shapes do not change resource cost")
	var persisted: Variant=JSON.parse_string(JSON.stringify(w.draft))
	check(Rules.clean(w.kind,persisted)==w.draft,"new fields survive the same save JSON roundtrip")
	await click(w,"ForgeTab_shoulders")
	await pic("03-Koidutiiva-ruu-tootuba")
	await click(w,"ForgeMapView")
	await pic("04-Varustus-uldvaates")
	w.queue_free()
	await settle(3)

	for size: Vector2i in [Vector2i(320,568),Vector2i(380,704),Vector2i(568,320),Vector2i(800,480),Vector2i(1152,800)]:
		root.size=size
		await settle(4)
		var compact:=setup("infantry",{"head":"mil_iron_riveted_helm","body":"mil_mail_shirt"})
		await settle(5)
		var tools: Control=compact.forge_angles
		check(tools.get_rect().end.x<=compact.preview.size.x+1.,"preview buttons fit compact workshop "+str(size))
		check(compact.precision.get_rect().end.x<=compact.controls.size.x+1.,"option controls fit "+str(size))
		compact.queue_free()
		await settle()
	root.size=Vector2i(380,704)
	await settle(3)
	var small:=setup("infantry",{"head":"mil_iron_riveted_helm","body":"mil_mail_shirt"})
	await settle(4)
	await option(small,"helmet_profile","ember_watch")
	check(small.draft.forge_helmet.brow=="rope" and small.draft.helmet_front=="arched","Iron Age template uses actual Iron rows")
	small.replace(Rules.clean(small.kind,{"head":"mil_iron_riveted_helm","helmet_front":"open","forge_helmet":{"ornament":"horns","size":43},"body":"mil_mail_shirt"}))
	await click(small,"ForgeHelmet_art")
	check(small.precision.current().get("sides")=="horns" and small.draft.forge_helmet.get("ornament")=="horns","legacy sides shown without rewriting saved form")
	await option(small,"ornament","plume")
	check(small.draft.forge_helmet.sides=="horns" and small.draft.forge_helmet.ornament=="plume","adding a crest preserves legacy horns")
	await option(small,"sides","none")
	check(not small.draft.forge_helmet.has("sides") and small.draft.forge_helmet.ornament=="plume","remove side pieces without changing separate crest")
	small.queue_free()
	await settle()
	print("PRECISION_V2 checked=",checked," failures=",failed)
	quit(0 if failed==0 else 1)
