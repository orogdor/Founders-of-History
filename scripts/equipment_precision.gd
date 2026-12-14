extends VBoxContainer
## Narrow editing surface with details specific to the selected part. For
## large shape changes use a different starting cut; the forge never grants
## a technology, changes combat stats, or alters an unlocked material.
signal target_changed(target: String)
signal selection_changed(key: String, value: Variant)
signal adjustment_started
signal adjustment_changed(key: String, value: int)
signal adjustment_ended
signal restore_part
signal randomize_part
signal toggle_preview_light(mode: String)
signal pin_comparison
signal view_comparison(enabled: bool)

const Helmet = preload("res://scripts/helmet_front.gd")
const Armor = preload("res://scripts/armour_forge.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const Ui = preload("res://scripts/ui_theme.gd")
const TABS:={"helmet":"Helmet geometry", "chest":"Chest geometry","shoulders":"Shoulders","waist":"Belt and waist","hem":"Armour hem"}
const HELMET_KEYS: Array[String] = ["wear","side_size","side_angle","side_shift","height","width","neck","sweep","opening","v_opening","eye_level","bevor","nose_drop","spacing","tilt","rounding","size","angle","ornament_shift","polish"]
const KEYS:={
	"height":"Crown height","width":"Crown width","neck":"Neck guard length","sweep":"Crown sweep",
	"opening":"Eye opening width","v_opening":"Eye opening height","spacing":"Eye spacing",
	"bevor":"Chin coverage","nose_drop":"Nose guard length","eye_level":"Eye opening level","tilt":"Eye opening tilt","rounding":"Eye edge rounding","size":"Ornament size","angle":"Ornament angle","ornament_shift":"Ornament position",
	"chest_width":"Chest width","chest_curve":"Chest curvature","chest_ridge":"Chest ridge","collar":"Collar height",
	"waist_width":"Waist width","belt_width":"Belt width","buckle":"Buckle size","drape_length":"Panel length","hem_length":"Hem length",
	"hem_flare":"Hem flare","hem_curve":"Hem curvature","hem_count":"Hem plate count","hem_overlap":"Hem plate overlap",
	"shoulder_width":"Shoulder width","shoulder_height":"Shoulder height","shoulder_angle":"Shoulder tilt","shoulder_curve":"Shoulder curvature",
	"shoulder_count":"Shoulder plate count","shoulder_overlap":"Shoulder plate overlap",
	"badge_x":"Emblem horizontal position","badge_y":"Emblem height","badge_size":"Emblem size",
	"wear":"Wear and patina","side_size":"Size of side ornaments","side_angle":"Angle of side ornaments","side_shift":"Position of side ornaments",
	"polish":"Surface polish","cloth_tint":"Cloth tone","edge_tint":"Edge tone"
}
const CHEST: Array[String] = ["chest_width","chest_curve","chest_ridge","collar","polish"]
const SHOULDERS: Array[String] = ["width","height","angle","curve","count","overlap"]
const WAIST: Array[String] = ["waist_width","belt_width","buckle"]
const HEM: Array[String] = ["hem_length","hem_flare","hem_curve","hem_count","hem_overlap"]
const GLYPHS:={
	"open":"M6 22 V13 Q6 5 16 4 Q26 5 26 13 V22 M6 13 H26 M12 24 Q16 27 20 24",
	"cheeks":"M5 26 V13 Q5 5 16 4 Q27 5 27 13 V26 L21 23 M5 26 L11 23 M5 13 H27",
	"nasal":"M5 24 V13 Q5 5 16 4 Q27 5 27 13 V24 M5 13 H27 M16 12 V23",
	"spectacles":"M5 15 Q9 10 14 15 Q10 22 5 15 M18 15 Q23 10 27 15 Q22 22 18 15 M13 16 L19 16 M16 15 V24",
	"slit":"M4 13 H28 V18 H4 Z",
	"paired":"M4 13 H14 V18 H4 Z M18 13 H28 V18 H18 Z",
	"tapered":"M4 12 L14 15 V19 L4 17 Z M18 15 L28 12 V17 L18 19 Z",
	"oval_eyes":"M3 16 Q8 10 14 16 Q8 22 3 16 M18 16 Q24 10 29 16 Q24 22 18 16",
	"hex":"M4 16 L7 12 H13 L15 16 L12 20 H7 Z M17 16 L20 12 H26 L29 16 L26 20 H20 Z",
	"beak":"M4 14 V8 H20 L28 16 L20 22 H4 V18 L15 16 Z",
	"lower_mask":"M5 15 L12 17 H20 L27 15 L24 24 L16 28 L8 24 Z",
	"arched":"M4 19 Q5 11 14 14 L12 20 H5 Z M18 14 Q27 11 28 19 L27 20 H20 Z M13 16 H19",
	"aegis":"M5 25 V13 Q5 7 16 6 Q27 7 27 13 V25 L21 27 V19 M5 25 L11 27 V19 M7 14 Q16 10 25 14",
	"bellows":"M5 11 Q16 17 27 11 V22 L20 26 H12 L5 22 Z M8 16 L14 18 M18 18 L24 16 M12 22 H20",
	"corinthian":"M5 9 Q16 4 27 9 L26 25 L19 27 V20 L16 16 L13 20 V27 L6 25 Z M6 13 L14 15 M18 15 L26 13"
}
static var art_cache: Dictionary={}
var shape_buttons: Dictionary={}
var face_grid: GridContainer
const TINTS={"unit":"Unit colours","ochre":"Ochre","forest":"Forest green","navy":"Dark blue","charcoal":"Charcoal","undyed":"Undyed binding","natural":"Natural edging"}
var profile_filter := "all"
var slide_light := "studio"
var target := "helmet"
var shoulder := "left"
var helmet_tab := "shell"
var toggle:=Button.new()
var body:=VBoxContainer.new()
var panel:=VBoxContainer.new()
var select_boxes: Dictionary={}
var sliders: Dictionary={}
var ticks: Dictionary={}
var cut_helmet := ""
var cut_body := ""
var form := ""
var spec: Dictionary={}
var view_key := ""
var moving := ""
var comparison_toggle:=Button.new()
var main_tabs: GridContainer
var helm_tabs: GridContainer
var values_grid: GridContainer
var value_groups: Array[GridContainer]=[]

func build() -> void:
	name="PrecisionEditor"
	add_theme_constant_override("separation",6)
	toggle.name="PrecisionToggle"
	toggle.text=tr("Precision forge")
	toggle.toggle_mode=true
	toggle.button_mask=MOUSE_BUTTON_MASK_LEFT
	toggle.custom_minimum_size.y=Ui.TOUCH_MIN+2
	toggle.add_theme_stylebox_override("normal",Ui.box(Color("34473d"),Ui.GOLD))
	toggle.add_theme_stylebox_override("pressed",Ui.box(Color("594628"),Ui.GOLD_BRIGHT))
	toggle.toggled.connect(func(_value: bool):
		refresh(true)
		target_changed.emit(target if toggle.button_pressed else ""))
	add_child(toggle)
	add_child(body);body.visible=false
	var note:=Label.new()
	note.text=tr("Drag the gold points on the model, or use these controls.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color",Ui.TEXT_DIM)
	body.add_child(note)
	var comparison:=HBoxContainer.new()
	comparison.add_theme_constant_override("separation",4)
	body.add_child(comparison)
	var pin:=Button.new()
	pin.name="ForgePin"
	pin.text=tr("Remember A")
	pin.tooltip_text=tr("Keep this design as a temporary comparison.")
	pin.pressed.connect(func():
		comparison_toggle.disabled=false
		comparison_toggle.set_pressed_no_signal(false)
		pin_comparison.emit())
	comparison_toggle.name="ForgeCompare"
	comparison_toggle.text=tr("Show A")
	comparison_toggle.toggle_mode=true
	comparison_toggle.disabled=true
	comparison_toggle.tooltip_text=tr("Compare with the remembered look without replacing the current design.")
	comparison_toggle.toggled.connect(func(enabled: bool):
		view_comparison.emit(enabled)
		comparison_toggle.text=tr("Return to edit") if enabled else tr("Show A"))
	var revert:=Button.new()
	revert.name="ForgeResetPart"
	revert.text=tr("Reset part")
	revert.tooltip_text=tr("Restore only the part shown in this tab.")
	revert.pressed.connect(func():restore_part.emit())
	for b: Button in [pin,comparison_toggle,revert]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=Ui.TOUCH_MIN
		comparison.add_child(b)
	var variation_row:=HBoxContainer.new()
	var variation:=Button.new()
	variation.name="ForgeVariation"
	variation.text=tr("Vary this part")
	variation.tooltip_text=tr("Try another shape in this tab without changing the rest.")
	variation.custom_minimum_size.y=Ui.TOUCH_MIN
	variation.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	variation.pressed.connect(func():randomize_part.emit())
	variation_row.add_child(variation)
	var lighting:=OptionButton.new()
	lighting.name="ForgeLighting"
	lighting.fit_to_longest_item=false
	lighting.clip_text=true
	lighting.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lighting.custom_minimum_size.y=Ui.TOUCH_MIN
	lighting.accessibility_name=tr("Preview lighting")
	var light_labels: Dictionary={"studio":"Forge light","day":"Daylight","dusk":"Warm dusk"}
	for mode: String in light_labels:
		lighting.add_item(tr(light_labels[mode]))
		lighting.set_item_metadata(lighting.item_count-1,mode)
	lighting.item_selected.connect(func(index: int):
		slide_light=str(lighting.get_item_metadata(index))
		toggle_preview_light.emit(slide_light))
	variation_row.add_child(lighting)
	body.add_child(variation_row)
	var tabs:=GridContainer.new()
	main_tabs=tabs
	tabs.columns=2
	tabs.resized.connect(reflow)
	body.add_child(tabs)
	var group:=ButtonGroup.new()
	for key: String in TABS:
		var b:=Button.new()
		b.name="ForgeTab_"+key
		b.text=tr(TABS[key])
		b.toggle_mode=true;b.button_group=group
		b.custom_minimum_size.y=Ui.TOUCH_MIN
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.pressed.connect(switch.bind(key))
		buttons_map[key]=b
		tabs.add_child(b)
	body.add_child(panel)

var buttons_map: Dictionary={}

func switch(new_target: String) -> void:
	if target==new_target:return
	target=new_target
	refresh(true)
	target_changed.emit(target)

func set_design(helmet: String, torso: String, draft: Dictionary) -> void:
	cut_helmet=helmet;cut_body=torso;spec=draft
	var options:=Helmet.options(cut_helmet)
	form=str(spec.get("helmet_front",options[0] if not options.is_empty() else ""))
	refresh()

func current() -> Dictionary:
	if target=="helmet":
		var helmet: Dictionary=spec.get("forge_helmet",{})
		if helmet.get("ornament","none") not in Helmet.MYTHIC:return helmet
		# Present a legacy one-slot side ornament in the correct V2
		# control without writing or re-saving the user's old draft.
		var projected:=helmet.duplicate(true)
		projected.sides=helmet.ornament
		projected.erase("ornament")
		return projected
	var base:=Armor.defaults(cut_body)
	base.merge(spec.get("armour_forge",{}),true)
	return base

func defaults_for(key: String) -> Variant:
	if target=="helmet":
		if key=="wear":return 25
		if key in ["side_size","side_angle","side_shift"]:
			return current().get({"side_size":"size","side_angle":"angle","side_shift":"ornament_shift"}[key],50)
		if key in ["brow","nape"]:return "plain"
		if key=="crest_dye":return "linked"
		return 50 if key in HELMET_KEYS else ("none" if key in ["ornament","sides"] else ("natural" if key in ["ornament_finish","metal_tone","trim_tone"] else ("pair" if key=="side_layout" else ("bars" if key=="grille" else ""))))
	return Armor.defaults(cut_body).get(key,50)

func refresh(force:=false) -> void:
	var have_helmet:=not Helmet.options(cut_helmet).is_empty()
	var have_body:=Armor.supports(cut_body)
	toggle.visible=have_helmet or have_body
	body.visible=toggle.visible and toggle.button_pressed
	if not body.visible:return
	if target=="helmet" and not have_helmet:target="chest"
	if target!="helmet" and not have_body:target="helmet"
	var data:=current()
	var structural:=str([target,cut_helmet,cut_body,form,data.get("ornament","none"),data.get("sides","none"),data.get("mirror",true),data.get("mythic",false),spec.get("armour_mark",""),data.get("drape_style","none"),shoulder,helmet_tab,profile_filter])
	for key: String in buttons_map:
		var tab: Button=buttons_map[key]
		tab.visible=have_helmet if key=="helmet" else have_body
		tab.set_pressed_no_signal(key==target)
	if force or structural!=view_key:
		view_key=structural
		populate(data)
	for key: String in sliders:
		var v: int=int(data.get(key,defaults_for(key)))
		(sliders[key].slider as HSlider).set_value_no_signal(v)
		(sliders[key].number as SpinBox).set_value_no_signal(v)
	for key: String in select_boxes:
		var o: OptionButton=select_boxes[key]
		var current_value: Variant=data.get(key,defaults_for(key))
		if key=="helmet_front":current_value=form
		if key=="armour_mark":current_value=spec.get("armour_mark","")
		if key.ends_with("_profile"):current_value=""
		if key=="profile_filter":current_value=profile_filter
		for i: int in o.item_count:
			if o.get_item_metadata(i)==current_value:o.select(i);break
	for key: String in ticks:
		(ticks[key] as CheckBox).set_pressed_no_signal(bool(data.get(key,defaults_for(key))))
	for key: String in shape_buttons:
		(shape_buttons[key] as Button).set_pressed_no_signal(key==form)

func reflow() -> void:
	if is_instance_valid(main_tabs):main_tabs.columns=5 if size.x>=522. else 2
	if is_instance_valid(helm_tabs):helm_tabs.columns=4 if size.x>=522. else 2
	for group: GridContainer in value_groups:
		if is_instance_valid(group):group.columns=2 if size.x>=505. else 1
	if is_instance_valid(face_grid):face_grid.columns=6 if size.x>=520. else 4

func populate(data: Dictionary) -> void:
	values_grid=null;helm_tabs=null;face_grid=null
	value_groups.clear()
	shape_buttons.clear()
	for child: Node in panel.get_children():
		panel.remove_child(child);child.queue_free()
	select_boxes.clear();sliders.clear();ticks.clear()
	if target in ["helmet","chest"]:
		add_choice("profile_filter",tr("Template style"),Profiles.PROFILE_FILTERS.keys(),Profiles.PROFILE_FILTERS)
	if target=="helmet":
		add_choice("helmet_profile",tr("Starting silhouette"),[""]+Profiles.helmet_options(cut_helmet,profile_filter),Profiles.labels(Profiles.HELMS),tr("Choose a starting shape"))
		var tabs:=GridContainer.new()
		helm_tabs=tabs
		tabs.columns=4 if size.x>=522. else 2
		panel.add_child(tabs)
		for entry: Array in [["shell","Crown and neck"],["face","Face and eyes"],["art","Ornaments"],["finish","Finish detail"]]:
			var b:=Button.new()
			b.name="ForgeHelmet_"+entry[0]
			b.text=tr(entry[1]);b.toggle_mode=true;b.button_pressed=helmet_tab==entry[0]
			b.clip_text=true
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y=Ui.TOUCH_MIN
			b.pressed.connect(func():
				helmet_tab=entry[0];refresh(true);target_changed.emit(target))
			tabs.add_child(b)
		match helmet_tab:
			"shell":
				add_choice("crown",tr("Crown profile"),[""]+Helmet.crowns(cut_helmet),Helmet.CROWN_LABELS,tr("Unit pattern"))
				add_choice("nape",tr("Neck protection"),Helmet.nape_options(cut_helmet),Helmet.NAPE_LABELS)
				for key: String in ["height","width","neck","sweep"]:add_value(key)
			"face":
				add_choice("helmet_front",tr("Face assembly"),Helmet.options(cut_helmet),Helmet.LABELS)
				add_face_shapes()
				if form in Helmet.EYES:
					for key: String in ["opening","v_opening","eye_level","tilt","rounding"]:add_value(key)
					if form!="slit":add_value("spacing")
				for key: String in Helmet.face_knobs(form):add_value(key)
				var grilles:=Helmet.grille_options(form)
				if not grilles.is_empty():add_choice("grille",tr("Visor decoration"),grilles,Helmet.GRILLE_LABELS)
			"art":
				var units:=Helmet.ornaments(cut_helmet)
				var historic:=units.filter(func(key):return key not in Helmet.MYTHIC)
				var mythic:=units.filter(func(key):return key in Helmet.MYTHIC)
				add_choice("ornament",tr("Crest and decoration"),historic,Helmet.ORNAMENT_LABELS)
				add_choice("sides",tr("Side ornaments · mythic"),["none"]+mythic,Helmet.ORNAMENT_LABELS)
				if data.get("sides","none")!="none":
					add_choice("side_layout",tr("Side ornament placement"),Helmet.SIDE_LABELS.keys(),Helmet.SIDE_LABELS)
					for key: String in ["side_size","side_angle","side_shift"]:add_value(key)
				if data.get("ornament","none")!="none":
					for key: String in ["size","angle","ornament_shift"]:add_value(key)
					var dyes:=Helmet.crest_dye_options(str(data.ornament))
					if not dyes.is_empty():add_choice("crest_dye",tr("Crest colour"),dyes,Helmet.CREST_DYE_LABELS)
				if data.get("ornament","none")!="none" or data.get("sides","none")!="none":
					add_choice("ornament_finish",tr("Ornament finish"),Helmet.FINISH_LABELS.keys(),Helmet.FINISH_LABELS)
			"finish":
				add_choice("metal_tone",tr("Metal tone"),Helmet.TONE_LABELS.keys(),Helmet.TONE_LABELS)
				add_choice("trim_tone",tr("Edge finish"),Helmet.TRIM_LABELS.keys(),Helmet.TRIM_LABELS)
				add_choice("brow",tr("Brow decoration"),Helmet.BROW_LABELS.keys(),Helmet.BROW_LABELS)
				add_value("polish")
				add_value("wear")
		return
	if target=="chest":
		add_choice("armour_profile",tr("Starting silhouette"),[""]+Profiles.armour_options(cut_body,profile_filter),Profiles.labels(Profiles.ARMOURS),tr("Choose a starting shape"))
		add_choice("chest_style",tr("Chest construction"),Armor.chest_styles(cut_body),Armor.CHEST_LABELS)
		add_choice("collar_style",tr("Collar style"),Armor.collar_styles(cut_body),Armor.COLLAR_LABELS)
		add_choice("border_style",tr("Armour border"),Armor.border_styles(cut_body),Armor.BORDER_LABELS)
		for key: String in CHEST:add_value(key)
		var defaults:=Armor.defaults(cut_body)
		if defaults.has("mythic"):add_tick("mythic",tr("Mythic engraving"))
		add_choice("armour_mark",tr("Armour emblem"),["","sun","wing","knot"],{"sun":"Sun","wing":"Wing","knot":"Knot"},tr("Plain"))
		if spec.has("armour_mark") or data.get("mythic",false):
			for key: String in ["badge_x","badge_y","badge_size"]:add_value(key)
		for key: String in ["cloth_tint","edge_tint"]:
			if defaults.has(key):add_choice(key,tr(KEYS[key]),Armor.cloth_options(cut_body) if key=="cloth_tint" else Armor.edge_options(cut_body),TINTS)
	elif target=="shoulders":
		add_tick("mirror",tr("Mirror the shoulders"))
		var row:=HBoxContainer.new()
		panel.add_child(row)
		for key: String in ["left","right"]:
			var b:=Button.new()
			b.name="ForgeSide_"+key
			b.text=tr("Left shoulder") if key=="left" else tr("Right shoulder")
			b.toggle_mode=true;b.button_pressed=key==shoulder
			b.custom_minimum_size.y=Ui.TOUCH_MIN
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.disabled=bool(data.get("mirror",true)) and key=="right"
			b.pressed.connect(func():
				shoulder=key;refresh(true);target_changed.emit(target))
			row.add_child(b)
		var side: String="left" if data.get("mirror",true) else shoulder
		add_choice(side+"_shape",tr("Shoulder contour"),Armor.shoulder_shapes(cut_body),Armor.SHOULDER_LABELS)
		for key: String in SHOULDERS:add_value(side+"_"+key,"shoulder_"+key)
	elif target=="waist":
		add_choice("buckle_style",tr("Buckle shape"),Armor.buckle_styles(cut_body),Armor.BUCKLE_LABELS)
		add_choice("drape_style",tr("Belt front panel"),Armor.drape_styles(cut_body),Armor.DRAPE_LABELS)
		for key: String in WAIST:add_value(key)
		if data.get("drape_style","none")!="none":add_value("drape_length")
	elif target=="hem":
		add_choice("hem_shape",tr("Hem contour"),Armor.hem_shapes(cut_body),Armor.HEM_LABELS)
		for key: String in HEM:add_value(key)

func add_face_shapes() -> void:
	face_grid=GridContainer.new()
	face_grid.columns=6 if size.x>=520. else 4
	face_grid.add_theme_constant_override("h_separation",4)
	face_grid.add_theme_constant_override("v_separation",4)
	panel.add_child(face_grid)
	var group:=ButtonGroup.new()
	for id: String in Helmet.options(cut_helmet):
		if not GLYPHS.has(id):continue
		var b:=Button.new()
		b.name="ForgeFace_"+id
		b.custom_minimum_size=Vector2(42,Ui.TOUCH_MIN)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.icon=art_icon(id)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.toggle_mode=true;b.button_group=group
		b.tooltip_text=tr(Helmet.LABELS.get(id,id));b.accessibility_name=b.tooltip_text
		b.add_theme_stylebox_override("pressed",Ui.box(Color("594628"),Ui.GOLD_BRIGHT))
		b.pressed.connect(func():selection_changed.emit("helmet_front",id))
		shape_buttons[id]=b
		face_grid.add_child(b)

static func art_icon(id: String) -> Texture2D:
	if art_cache.has(id):return art_cache[id]
	var im:=Image.new()
	var template: String='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><path d="%s" stroke="#f4d893" fill="none" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	if im.load_svg_from_string(template%GLYPHS[id])!=OK:return null
	var t:=ImageTexture.create_from_image(im)
	art_cache[id]=t
	return t

func add_choice(key: String,title: String, options: Array,captions: Dictionary, empty: String="") -> void:
	values_grid=null
	var o:=OptionButton.new()
	o.name="ForgeChoice_"+key
	o.fit_to_longest_item=false;o.clip_text=true
	o.custom_minimum_size.y=Ui.TOUCH_MIN
	o.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	o.accessibility_name=title
	for item: String in options:
		o.add_item(empty if item.is_empty() else tr(captions.get(item,item)))
		o.set_item_metadata(o.item_count-1,item)
	o.item_selected.connect(func(i: int):
		if key=="profile_filter":
			profile_filter=str(o.get_item_metadata(i))
			# Keep the picker alive while its native menu hides, then refresh.
			refresh.call_deferred(true)
		else:selection_changed.emit(key,o.get_item_metadata(i)))
	select_boxes[key]=o
	panel.add_child(Ui.labelled(title,o))

func add_tick(key: String,title: String) -> void:
	values_grid=null
	var tick:=CheckBox.new()
	tick.name="ForgeFlag_"+key
	tick.text=title
	tick.custom_minimum_size.y=Ui.TOUCH_MIN
	tick.toggled.connect(func(value: bool):selection_changed.emit(key,value))
	ticks[key]=tick
	panel.add_child(tick)

func add_value(key: String,label: String="") -> void:
	if target!="helmet" and not Armor.ranges(cut_body).has(key):return
	var slider:=HSlider.new()
	slider.name="ForgeValue_"+key
	slider.accessibility_name=tr(KEYS[label if not label.is_empty() else key])
	slider.custom_minimum_size=Vector2(100,Ui.TOUCH_MIN)
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var interval:Array=[0,100,1] if target=="helmet" else Armor.ranges(cut_body)[key]
	slider.min_value=interval[0];slider.max_value=interval[1];slider.step=interval[2]
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	var num:=SpinBox.new()
	num.name="ForgeNumber_"+key
	num.custom_minimum_size.x=60
	num.accessibility_name=slider.accessibility_name
	num.min_value=interval[0];num.max_value=interval[1];num.step=interval[2]
	num.get_line_edit().alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(slider);row.add_child(num)
	if not is_instance_valid(values_grid):
		values_grid=GridContainer.new()
		values_grid.columns=2 if size.x>=505. else 1
		values_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		values_grid.add_theme_constant_override("h_separation",12)
		values_grid.add_theme_constant_override("v_separation",2)
		panel.add_child(values_grid)
		value_groups.append(values_grid)
	var box:=Ui.labelled(slider.accessibility_name,row)
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	values_grid.add_child(box)
	sliders[key]={"slider":slider,"number":num}
	slider.drag_started.connect(func():
		moving=key;adjustment_started.emit())
	slider.drag_ended.connect(func(_changed: bool):
		moving="";adjustment_ended.emit())
	slider.value_changed.connect(func(value: float):
		num.set_value_no_signal(value)
		if moving!=key:adjustment_started.emit()
		adjustment_changed.emit(key,int(value))
		if moving!=key:adjustment_ended.emit())
	num.value_changed.connect(func(value: float):
		slider.set_value_no_signal(value)
		adjustment_started.emit()
		adjustment_changed.emit(key,int(value))
		adjustment_ended.emit())

func displayed_handles(actor_points: Dictionary) -> Dictionary:
	if not body.visible:return {}
	var result: Dictionary={}
	var available: Array=[]
	match target:
		"helmet":available=["height","width","neck","sweep","opening","v_opening","size","ornament_shift","side_size","side_shift"]
		"chest":available=["chest_width","chest_curve"]
		"shoulders":
			var side: String="left" if current().get("mirror",true) else shoulder
			available=[side+"_width",side+"_height"]
		"waist":available=["waist_width","belt_width"]
		"hem":available=["hem_length","hem_flare"]
	for key: String in available:
		if key not in actor_points or key not in sliders:continue
		var axis:=Vector2.RIGHT
		if key.ends_with("height") or key in ["v_opening","size","side_size"]:axis=Vector2.UP
		if key in ["neck","hem_length","belt_width"]:axis=Vector2.DOWN
		if key=="right_width":axis=Vector2.LEFT
		var control: HSlider=sliders[key].slider
		result[key]={"point":actor_points[key],"axis":axis,"title":control.accessibility_name}
	return result
