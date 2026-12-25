extends AcceptDialog
## Editing is free. Only confirmation writes a local pattern; recruitment
## quotes and pays it later. The mannequin wears the actual campaign meshes.
signal pattern_selected(spec: Dictionary)
signal design_book_selected(spec: Array[Dictionary])
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Clothes=preload("res://scripts/clothing_economy.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const Precise=preload("res://scripts/equipment_precision.gd")
const DesignBook=preload("res://scripts/equipment_design_book.gd")
const Handles=preload("res://scripts/forge_drag_handles.gd")
const AlternateView=preload("res://scripts/forge_side_view.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Armorial=preload("res://scripts/armorial_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Text=preload("res://scripts/wardrobe_text.gd")
const AGES:=["Stone Age","Bronze Age","Iron Age","Middle Ages","Renaissance","Industrial Age","Modern Age"]
const CAPTIONS:={"crest":"Head ornament","armour_mark":"Armour emblem","shield":"Shield shape","shield_mark":"Shield emblem","sword":"Sword inlay","legs":"Leg guards"}
const ART_NAMES:={"sun":"Sun","wing":"Wing","ridge":"Ridge","knot":"Knot","round":"Round","oval":"Oval","kite":"Kite","heater":"Heater","plain":"Plain","wraps":"Leg wraps","hide":"Leather gaiters","greaves":"Greaves","padded":"Padded gaiters"}
const ROLL_HINTS:={
	"head":"Generate headwear and its ornament",
	"body":"Generate armour and its emblem",
	"shield":"Generate a shield with its own emblem",
	"sword":"Generate a sword inlay",
	"legs":"Generate leg guards",
}
const ICONS:={
	"none":"M8 16 H24",
	"linked":"M13 11 L16 8 C24 0 32 10 25 17 L20 22 M12 10 L7 15 C0 22 9 32 16 24 L19 21 M10 22 L22 10",
	"sun":"M16 3 L19 10 L25 7 L22 13 L29 16 L22 19 L25 25 L19 22 L16 29 L13 22 L7 25 L10 19 L3 16 L10 13 L7 7 L13 10 Z M13 16 A3 3 0 1 0 19 16 A3 3 0 1 0 13 16",
	"wing":"M5 26 Q8 11 28 5 L26 11 L17 15 L24 14 L21 19 L13 21 L17 22 Q12 27 5 26 Z",
	"ridge":"M5 24 L9 10 L16 4 L23 10 L27 24 L16 20 Z M16 4 V20 M10 11 L12 21 M22 11 L20 21",
	"knot":"M16 3 L24 11 L16 19 L8 11 Z M16 13 L24 21 L16 29 L8 21 Z M3 16 L11 8 M3 16 L11 24 M29 16 L21 8 M29 16 L21 24",
	"round":"M4 16 A12 12 0 1 0 28 16 A12 12 0 1 0 4 16 M12 16 A4 4 0 1 0 20 16 A4 4 0 1 0 12 16",
	"oval":"M7 16 A9 13 0 1 0 25 16 A9 13 0 1 0 7 16 M13 16 A3 3 0 1 0 19 16 A3 3 0 1 0 13 16",
	"kite":"M16 29 Q6 18 6 12 A10 9 0 0 1 26 12 Q26 18 16 29 Z M16 9 L19 13 L16 17 L13 13 Z",
	"heater":"M5 5 H27 L26 15 Q24 24 16 28 Q8 24 6 15 Z M10 14 L16 10 L22 14 M16 10 V21",
	"wraps":"M8 5 H24 L21 27 H11 Z M9 10 L22 17 M23 10 L10 17 M10 17 L21 24 M22 17 L11 24",
	"hide":"M8 4 L24 7 L21 22 L27 26 V28 H10 V22 Z M9 11 L23 13 M10 18 L21 20 M14 6 L15 24",
	"greaves":"M16 3 L25 8 L22 23 L16 29 L10 23 L7 8 Z M16 3 V29 M8 10 L16 14 L24 10",
	"padded":"M7 6 L16 3 L25 6 L23 15 L22 26 L10 28 L9 15 Z M8 10 L16 13 L24 10 M9 16 L16 19 L23 16 M10 22 L16 24 L22 22",
	"roll":"M6 4 H26 Q28 4 28 6 V26 Q28 28 26 28 H6 Q4 28 4 26 V6 Q4 4 6 4 Z M10 9 V11 M22 9 V11 M16 15 V17 M10 21 V23 M22 21 V23",
	"undo":"M12 5 L4 13 L12 21 M5 13 H19 Q28 13 28 20 Q28 27 19 27 H14",
	"reset":"M9 10 A10 10 0 1 1 6 20 M4 4 V12 H13",
	"inspect":"M5 13 A8 8 0 1 0 21 13 A8 8 0 1 0 5 13 M19 19 L28 28 M9 13 H17 M13 9 V17",
	"fit":"M4 12 V4 H12 M20 4 H28 V12 M28 20 V28 H20 M12 28 H4 V20 M13 16 A3 3 0 1 0 19 16 A3 3 0 1 0 13 16",
}
static var icons: Dictionary={}
var kind: String
var issue: String
var grade: String
var team: int
var draft: Dictionary
var preview:=Preview.new()
var controls:=VBoxContainer.new()
var quote:=Label.new()
var actor: Node3D
var motion:=Motion.new()
var clock:=0.
var tempo:=1.
var rng:=RandomNumberGenerator.new()
var undo_stack: Array[Dictionary]=[]
var undo_button:=Button.new()
var reset_button:=Button.new()
var keep_cuts:=CheckBox.new()
var roll_options:=BoxContainer.new()
var piece_buttons: Dictionary={}
var grids: Array[GridContainer]=[]
var pickers: Dictionary={}
var style_rows: Dictionary={}
var style_titles: Dictionary={}
var precision:=Precise.new()
var designs:=DesignBook.new()
var handles:=Handles.new()
var forge_angles:=GridContainer.new()
var forge_before: Dictionary={}
var forge_active:=false
var forge_dirty:=false
var forge_timer:=0.
var drag_value:=0.
var drag_key:=""
var rendered_props: Array=[]
var prior_camera: Dictionary={}
var prior_window: Vector2i=Vector2i.ZERO
var comparison_a: Dictionary={}
var viewing_a:=false
var last_forge_target:=""
var walk_preview:=Button.new()
var other_angle:=Button.new()
var inset:=AlternateView.new()
var forge_walking:=false
var ordinary_details:Array[Control]=[]


static func icon(id: String) -> Texture2D:
	if icons.has(id):return icons[id]
	var image:=Image.new()
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 32 32"><path d="%s" stroke="#f4d893" fill="none" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/></svg>'%ICONS[id]
	if image.load_svg_from_string(svg)!=OK:return null
	image.resize(24,24,Image.INTERPOLATE_LANCZOS)
	icons[id]=ImageTexture.create_from_image(image)
	return icons[id]

func open(unit_kind: String,unit_team: int,issue_name: String,quality: String,saved: Dictionary,game_tempo:=1.,saved_designs: Array=[]) -> void:
	tempo=game_tempo
	kind=unit_kind;team=unit_team;issue=issue_name;grade=quality;draft=Rules.clean(kind,saved)
	var age:=Rules.era_of(kind)
	rng.randomize()
	title=tr("Equipment workshop")
	Ui.style_dialog(self,tr("Use this design"))
	add_cancel_button(tr("Cancel"))
	transient=true;exclusive=true
	# Responsive layout owns the window size. A two-column minimum from the
	# previous frame must not prevent a rotation back to portrait.
	wrap_controls=false
	var columns:=BoxContainer.new()
	columns.add_theme_constant_override("separation",14)
	add_child(columns)
	var stage:=add_stage(columns)
	var side:=preload("res://scripts/house_touch_scroll.gd").new()
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	side.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	side.follow_focus=true
	side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_child(side)
	side.add_child(controls)
	controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",6)
	var title_line:=Label.new()
	title_line.text=Text.label(Clothes.DATA.data.troops.get(kind,{}).get("name",kind))+"  ·  "+Text.label(AGES[age])
	title_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title_line.add_theme_font_override("font",Ui.title_font())
	title_line.add_theme_font_size_override("font_size",21)
	title_line.add_theme_color_override("font_color",Ui.TEXT_TITLE)
	controls.add_child(title_line)
	add_generator()
	var cuts:=grid()
	for field: String in ["head","body"]:
		var options: Array=[["",tr("Unit pattern")]]
		for id: String in (Rules.CAPS[age] if field=="head" else Rules.ARMOUR[age]):
			options.append([id,Text.label(Rules.PATTERNS.data.items[id].name)])
		add_picker(cuts,field,tr("Headwear") if field=="head" else tr("Body armour"),options)
	add_picker(cuts,"helmet_front",tr("Helmet opening"),[])
	precision.build()
	controls.add_child(precision)
	designs.build(kind,saved_designs)
	designs.apply_design.connect(func(value: Dictionary,_piece: String):replace(value))
	controls.add_child(designs)
	precision.target_changed.connect(forge_focus)
	precision.selection_changed.connect(forge_choose)
	precision.adjustment_started.connect(forge_begin)
	precision.adjustment_changed.connect(forge_adjust)
	precision.adjustment_ended.connect(forge_end)
	precision.restore_part.connect(forge_restore_part)
	precision.randomize_part.connect(forge_randomize_part)
	precision.toggle_preview_light.connect(preview.set_equipment_light)
	precision.pin_comparison.connect(func():
		comparison_a=draft.duplicate(true);viewing_a=false
		precision.comparison_toggle.text=tr("Show A")
		draw_design())
	precision.view_comparison.connect(func(enable: bool):
		viewing_a=enable
		draw_design())
	handles.tweak_started.connect(forge_begin)
	handles.tweaked.connect(forge_drag)
	handles.tweak_ended.connect(forge_end)
	var first_details:=controls.get_child_count()
	heading(tr("Details · appearance only"))
	var art:=grid()
	for field: String in Rules.STYLE_FIELDS:
		var options:=Rules.style_options(kind,field,{"head":Rules.CAPS[age][0]})
		if not options.is_empty():add_styles(art,field,options)
	heading(tr("Materials and finish"))
	var details:=grid()
	add_picker(details,"surface",tr("Surface finish"),[])
	var edges: Array=[]
	for id: String in Rules.EDGING:
		if id!="indigo" or age>=2:edges.append([id,tr(Rules.EDGING[id])])
	add_picker(details,"edging",tr("Binding"),edges)
	for field: String in ["closure","lining"]:
		add_picker(details,field,tr("Fastening") if field=="closure" else tr("Lining"),Rules.Sewing.choices(field,age))
	for i: int in range(first_details,controls.get_child_count()):
		ordinary_details.append(controls.get_child(i) as Control)
	var bill:=PanelContainer.new()
	bill.add_theme_stylebox_override("panel",Ui.card_box())
	controls.add_child(bill)
	quote.name="Quote"
	quote.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	quote.add_theme_font_size_override("font_size",Ui.SMALL_FONT_SIZE+1)
	bill.add_child(quote)
	var reflow:=func():
		columns.vertical=size.x<640 and size.y>size.x*.82
		stage.size_flags_stretch_ratio=.78 if columns.vertical else .92
	size_changed.connect(reflow)
	side.resized.connect(func():pack_controls(side.size.x>=498))
	actor=Humans.create("man",age,"",380,team,kind,issue,grade,draft)
	actor.name="WorkshopFigure"
	actor.scale=Vector3.ONE*1.66
	preview.pivot.add_child(actor)
	actor.set_meta("human_unit",kind)
	actor.set_meta("human_issue",issue);actor.set_meta("human_grade",grade)
	update_preview()
	confirmed.connect(func():
		pattern_selected.emit(Rules.clean(kind,draft))
		design_book_selected.emit(DesignBook.scrub(designs.saved))
		queue_free())
	canceled.connect(queue_free)
	popup()
	fit_screen()
	get_tree().root.size_changed.connect(fit_screen)
	reflow.call()

func pack_controls(wide: bool) -> void:
	undo_button.text=tr("Undo") if wide else ""
	reset_button.text=tr("Reset") if wide else ""
	roll_options.vertical=not wide
	for section: GridContainer in grids:section.columns=2 if wide else 1

func fit_screen() -> void:
	var screen:=Vector2i(get_tree().root.get_visible_rect().size)
	var bar:=get_theme_constant("title_height","Window")
	var editing:=precision.body.visible
	var height:=826 if screen.x<656 and screen.y>screen.x else (840 if editing else 670)
	var target:=Vector2i(mini(1280 if editing else 1050,screen.x-16),mini(height,screen.y-bar-16))
	size=target
	position=Vector2i(maxi(0,(screen.x-size.x)/2),bar+maxi(0,(screen.y-bar-size.y)/2))

func add_stage(columns: BoxContainer) -> Control:
	var stage:=Control.new()
	stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_child(stage)
	stage.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.set_equipment_stage()
	stage.add_child(handles)
	handles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(forge_angles)
	forge_angles.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT,Control.PRESET_MODE_MINSIZE,8)
	forge_angles.columns=5
	forge_angles.add_theme_constant_override("h_separation",4)
	forge_angles.add_theme_constant_override("v_separation",4)
	forge_angles.hide()
	var front_angle:=forge_angle("ForgeFront",tr("Front view"),0.)
	var side_angle:=forge_angle("ForgeSide",tr("Side view"),1.40)
	forge_angles.add_child(front_angle)
	forge_angles.add_child(side_angle)
	var map_view:=Button.new()
	map_view.name="ForgeMapView"
	map_view.text=tr("Full view")
	map_view.tooltip_text=tr("See the whole outfit from a higher angle.")
	map_view.custom_minimum_size.y=Ui.TOUCH_MIN
	map_view.pressed.connect(func():
		forge_map=true
		preview.distance=4.95
		preview.forge_height=1.04
		preview.pivot.rotation.y=.55
		preview.forge_pitch=1.26
		preview.frame()
		handles.set_points({},preview.camera,actor)
		forge_side_view(true))
	forge_angles.add_child(map_view)
	walk_preview.name="ForgeWalkPreview"
	walk_preview.text=tr("Walk preview")
	walk_preview.tooltip_text=tr("See how your design moves. Return to still preview to drag points.")
	walk_preview.toggle_mode=true
	walk_preview.custom_minimum_size.y=Ui.TOUCH_MIN
	walk_preview.toggled.connect(forge_walk)
	forge_angles.add_child(walk_preview)
	other_angle.name="ForgeOtherAngle"
	other_angle.toggle_mode=true
	other_angle.text=tr("Other angle")
	other_angle.tooltip_text=tr("Show a small alternate angle when the preview is wide enough.")
	other_angle.custom_minimum_size.y=Ui.TOUCH_MIN
	other_angle.toggled.connect(func(enabled: bool):
		inset.requested=enabled
		forge_side_view(true))
	forge_angles.add_child(other_angle)
	var layout_preview_bar:=func():
		# A landscape phone has less room in the left pane than a phone
		# in portrait. Two short rows keep controls inside either stage.
		var narrow:=stage.size.x<425.
		var wrapped:=stage.size.x<335.
		forge_angles.columns=2 if wrapped else 5
		forge_angles.offset_top=-((Ui.TOUCH_MIN+4)*(2 if wrapped else 1)+9)
		forge_angles.offset_bottom=-8.
		forge_angles.offset_left=8.
		front_angle.text=tr("Front") if narrow else tr("Front view")
		side_angle.text=tr("Side") if narrow else tr("Side view")
		map_view.text=tr("Full") if narrow else tr("Full view")
	stage.resized.connect(layout_preview_bar)
	layout_preview_bar.call_deferred()
	inset.install(stage,preview.display_world.get_world_3d())
	var home_distance:=preview.distance
	var home_turn:=preview.pivot.rotation.y
	var tools:=HBoxContainer.new()
	tools.position=Vector2(8,8)
	stage.add_child(tools)
	var inspect:=camera_button(tools,"Inspect","inspect",tr("Inspect the head and chest. Drag to turn."))
	inspect.pressed.connect(func():
		if precision.toggle.button_pressed:precision.toggle.button_pressed=false
		preview.equipment_legs=false
		preview.distance=2.24
		preview.frame())
	var legs:=camera_button(tools,"InspectLegs","greaves",tr("Inspect the leg guards. Drag to turn."))
	legs.pressed.connect(func():
		if precision.toggle.button_pressed:precision.toggle.button_pressed=false
		preview.equipment_legs=true
		preview.distance=1.84
		preview.frame())
	var fit:=camera_button(stage,"FitFigure","fit",tr("Show the full figure and reset rotation"))
	fit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,8)
	fit.pressed.connect(func():
		if precision.toggle.button_pressed:precision.toggle.button_pressed=false
		preview.equipment_legs=false
		preview.distance=home_distance
		preview.pivot.rotation.y=home_turn
		preview.frame())
	return stage

func camera_button(parent: Control,id: String,glyph: String,caption: String) -> Button:
	var button:=Button.new()
	button.name=id
	button.icon=icon(glyph)
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size=Vector2(Ui.TOUCH_MIN,Ui.TOUCH_MIN)
	button.tooltip_text=caption
	button.accessibility_name=caption
	for state:String in ["normal","hover","pressed"]:button.add_theme_stylebox_override(state,Ui.button_plate("normal" if state=="normal" else "hover",3,3))
	parent.add_child(button)
	return button

func add_generator() -> void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	controls.add_child(row)
	var generate:=Button.new()
	generate.name="Generate";generate.text=tr("Generate kit");generate.icon=icon("roll")
	generate.tooltip_text=tr("Try a new set. Materials are only spent when recruiting.")
	generate.pressed.connect(func():replace(Rules.generate(kind,rng.randi(),draft,keep_cuts.button_pressed)))
	generate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Ui.make_primary(generate);generate.add_theme_color_override("icon_normal_color",Color("2a1805"));generate.add_theme_color_override("icon_hover_color",Color("2a1805"))
	undo_button.name="Undo";undo_button.icon=icon("undo")
	undo_button.tooltip_text=tr("Undo");undo_button.accessibility_name=tr("Undo")
	undo_button.pressed.connect(func():
		if not undo_stack.is_empty():
			draft=undo_stack.pop_back()
			leave_comparison()
			update_preview())
	reset_button.name="Reset";reset_button.icon=icon("reset")
	reset_button.accessibility_name=tr("Reset")
	reset_button.tooltip_text=tr("Restore the standard unit design")
	reset_button.pressed.connect(func():replace({}))
	for button: Button in [generate,undo_button,reset_button]:
		button.custom_minimum_size.y=Ui.TOUCH_MIN+2
		row.add_child(button)
	keep_cuts.name="DecorateOnly"
	keep_cuts.text=tr("Keep cuts and materials")
	keep_cuts.tooltip_text=tr("Generate only visual details. Material costs and fitting time stay the same.")
	keep_cuts.custom_minimum_size.y=Ui.TOUCH_MIN
	keep_cuts.toggled.connect(func(_pressed):refresh_head_roll())
	controls.add_child(roll_options)
	roll_options.add_child(keep_cuts)
	var hint:=Label.new()
	hint.text=tr("Roll one item with its die.")
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size",Ui.SMALL_FONT_SIZE)
	hint.add_theme_color_override("font_color",Ui.TEXT_DIM)
	roll_options.add_child(hint)

func add_piece_roll(row: HBoxContainer,piece: String) -> void:
	var button:=Button.new()
	button.name="Generate_"+piece
	button.custom_minimum_size=Vector2(36,36)
	button.icon=icon("roll")
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text=tr(ROLL_HINTS[piece])
	button.accessibility_name=button.tooltip_text
	for state:String in ["normal","hover","pressed"]:button.add_theme_stylebox_override(state,Ui.button_plate("primary" if state=="normal" else "primary_hover",3,3))
	button.add_theme_color_override("icon_normal_color",Color("2a1805"));button.add_theme_color_override("icon_hover_color",Color("2a1805"));button.add_theme_color_override("icon_pressed_color",Color("2a1805"))
	button.pressed.connect(func():
		replace(Rules.generate_piece(kind,piece,rng.randi(),draft,keep_cuts.button_pressed)))
	piece_buttons[piece]=button
	row.add_child(button)

func refresh_head_roll() -> void:
	var head: Button=piece_buttons.head
	head.disabled=keep_cuts.button_pressed and Rules.style_options(kind,"crest",draft).is_empty()
	head.tooltip_text=tr("Select headwear first or unlock the cuts.") if head.disabled else tr(ROLL_HINTS.head)

func grid() -> GridContainer:
	var box:=GridContainer.new()
	box.add_theme_constant_override("h_separation",12)
	box.add_theme_constant_override("v_separation",7)
	controls.add_child(box)
	grids.append(box)
	return box

func heading(caption: String) -> void:
	var row:=HBoxContainer.new()
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",16)
	label.add_theme_font_override("font",Ui.title_font())
	label.add_theme_color_override("font_color",Ui.GOLD_BRIGHT)
	row.add_child(label)
	var rule:=HSeparator.new();rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(rule)
	controls.add_child(row)

func add_picker(parent: Control,field: String,caption: String,options: Array) -> void:
	var select:=OptionButton.new()
	select.fit_to_longest_item=false;select.clip_text=true
	select.action_mode=BaseButton.ACTION_MODE_BUTTON_RELEASE
	select.name=field
	select.accessibility_name=caption
	select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	select.custom_minimum_size.y=Ui.TOUCH_MIN
	pickers[field]=select
	if field in ["head","body"]:
		var row:=HBoxContainer.new()
		parent.add_child(Ui.labelled(caption,row))
		row.add_child(select)
		add_piece_roll(row,field)
	else:parent.add_child(Ui.labelled(caption,select))
	for pair: Array in options:
		select.add_item(pair[1])
		select.set_item_metadata(select.item_count-1,pair[0])
	select.item_selected.connect(func(i: int):
		choose(field,str(select.get_item_metadata(i))))

func add_styles(parent: Control,field: String,options: Array) -> void:
	var row:=HBoxContainer.new()
	row.name=field;row.add_theme_constant_override("separation",4)
	style_rows[field]=row
	var box:=Ui.labelled("",row)
	parent.add_child(box)
	style_titles[field]=box.get_child(0)
	var group:=ButtonGroup.new()
	for id: String in [""]+options:
		var button:=Button.new()
		button.name=field+"_"+("default" if id.is_empty() else id)
		button.toggle_mode=true;button.button_group=group
		var glyph:=id if not id.is_empty() else ("linked" if field=="shield_mark" else "none")
		button.icon=icon("none" if glyph=="plain" else glyph)
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size=Vector2(36,38)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.set_meta("style",id)
		button.tooltip_text=tr(CAPTIONS[field])+": "+art_name(field,id)
		button.accessibility_name=button.tooltip_text
		for state:String in ["normal","hover","pressed","hover_pressed"]:button.add_theme_stylebox_override(state,Ui.button_plate({"normal":"normal","hover":"hover"}.get(state,"pressed"),3,3))
		for tint:String in ["icon_pressed_color","icon_hover_pressed_color"]:button.add_theme_color_override(tint,Color("2a1805"))
		button.pressed.connect(choose.bind(field,id))
		row.add_child(button)
	if field in ["shield","sword","legs"]:add_piece_roll(row,field)

func art_name(field: String,id: String) -> String:
	if not id.is_empty():return tr(ART_NAMES[id])
	if field=="shield_mark":return tr("Match armour")
	if field=="shield":return tr("Standard shape")
	if field=="legs":return tr("Unit style")
	return tr("Plain")

func choose(field: String,id: String) -> void:
	var next:=draft.duplicate(true)
	if field=="armour_mark" and draft.get(field,"")!=id:Rules.preserve_shield(kind,next)
	if field=="shield_mark":
		if id.is_empty():next.shield_link=true
		else:next.erase("shield_link")
	if id in ["","none"]:next.erase(field)
	else:next[field]=id
	replace(Rules.clean(kind,next))

func replace(next: Dictionary) -> void:
	if next==draft:return
	leave_comparison()
	if undo_stack.size()>=16:undo_stack.pop_front()
	undo_stack.append(draft.duplicate(true))
	draft=next
	update_preview()

func refresh_controls() -> void:
	refresh_head_roll()
	undo_button.disabled=undo_stack.is_empty()
	reset_button.disabled=draft.is_empty()
	var surface: OptionButton=pickers.surface
	surface.clear()
	surface.add_item(tr("Natural surface"))
	surface.set_item_metadata(0,"")
	for id: String in Rules.surface_options(kind,draft):
		surface.add_item(tr(Rules.FINISHES[id].name))
		surface.set_item_metadata(surface.item_count-1,id)
	surface.disabled=surface.item_count==1
	var front: OptionButton=pickers.helmet_front
	front.clear()
	var fronts:=Rules.helmet_front_options(kind,draft)
	front.add_item(tr("Original helmet front"))
	front.set_item_metadata(0,"")
	for id: String in fronts:
		front.add_item(tr(Rules.HelmetFront.LABELS[id]))
		front.set_item_metadata(front.item_count-1,id)
	front.get_parent().visible=not fronts.is_empty() and not precision.body.visible
	if not fronts.is_empty():
		var cut:=Rules.helmet_pattern(kind,draft)
		var material_code:=str(Rules.PATTERNS.data.items[cut].f.mat)
		var material_label:=str({"bronze":"Bronze","iron":"Iron","steel":"Steel"}.get(material_code,material_code))
		var caption:=tr("Helmet opening")+" · "+tr(material_label)
		(front.get_parent().get_child(0) as Label).text=caption.to_upper()
		front.accessibility_name=caption
	for field: String in pickers:
		var select: OptionButton=pickers[field]
		var current: String=draft.get(field,"none" if field in ["closure","lining"] else "")
		for index in select.item_count:
			if select.get_item_metadata(index)==current:
				select.select(index)
				select.tooltip_text=select.get_item_text(index)
				break
	for field: String in style_rows:
		var row: HBoxContainer=style_rows[field]
		row.get_parent().visible=not Rules.style_options(kind,field,draft).is_empty()
		var value: String=draft.get(field,"")
		if field=="shield_mark" and not draft.get("shield_link",false):
			value=draft.get("shield_mark",draft.get("armour_mark","plain"))
		var title_line: Label=style_titles[field]
		title_line.text=tr(CAPTIONS[field])+"  ·  "+art_name(field,value)
		title_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		for button: Button in row.get_children():
			if button.has_meta("style"):button.button_pressed=button.get_meta("style")==value

func update_preview() -> void:
	refresh_controls()
	precision.set_design(Rules.helmet_pattern(kind,draft),Rules.body_pattern(kind,draft),draft)
	update_controls_visibility()
	draw_design()

	var cost:=Rules.pattern_cost(kind,draft)
	var issue_cost:=Rules.surcharge(Rules.era_of(kind),issue)
	for key: String in issue_cost:
		cost[key]=float(cost.get(key,0))+float(issue_cost[key])
	quote.text=tr("Additional workshop materials: %s")%Clothes.cost_text(cost) if not cost.is_empty() else tr("Included in the unit price")
	var seconds:=Rules.fitting_time(kind,issue,draft)*tempo
	if seconds>0:quote.text+="\n"+tr("Workshop time at full staffing: %.0f s")%seconds

func draw_design() -> void:
	designs.current=draft
	var visible_kit:=comparison_a if viewing_a else draft
	actor.set_meta("human_kit",visible_kit)
	Humans.dress(actor,Rules.era_of(kind))
	var props: Array=[visible_kit.get("shield",""),visible_kit.get("shield_mark",""),visible_kit.get("shield_link",false),visible_kit.get("armour_mark",""),visible_kit.get("sword","")]
	if props!=rendered_props:
		rendered_props=props
		Armorial.preview(actor,kind,team,visible_kit)
	var skeleton:=preload("res://scripts/human_rig.gd").find_skeleton(actor)
	if skeleton!=null:
		for id: String in ["ArmorialLeft","ArmorialRight","ArmorialCuff"]:
			var part:=skeleton.get_node_or_null(id) as Node3D
			if part!=null:part.visible=not precision.body.visible
	forge_handles()
	forge_side_view(true)

var forge_map := false

func forge_angle(id: String, caption: String, angle: float) -> Button:
	var btn:=Button.new()
	btn.name=id;btn.text=caption
	btn.custom_minimum_size.y=Ui.TOUCH_MIN
	btn.pressed.connect(func():
		if forge_map:
			last_forge_target=""
			forge_focus(precision.target if precision.body.visible else "")
		preview.pivot.rotation.y=angle
		preview.frame())
	return btn

func update_controls_visibility() -> void:
	var advanced:=precision.body.visible
	for row: Control in ordinary_details:row.visible=not advanced
	if pickers.has("helmet_front"):
		(pickers.helmet_front as OptionButton).get_parent().visible=not advanced and not Rules.helmet_front_options(kind,draft).is_empty()
	roll_options.visible=not advanced

func forge_side_view(force:=false) -> void:
	var target: String=precision.target if precision.body.visible else ""
	other_angle.visible=preview.size.x>=495.
	inset.follow(preview.pivot.rotation.y,target,preview.size.x,forge_walking or forge_map,force)

func forge_walk(enabled: bool) -> void:
	forge_map=false
	preview.forge_pitch=.17
	forge_walking=enabled
	if enabled:
		walk_preview.text=tr("Still preview")
		preview.distance=3.45
		preview.forge_height=1.05
		preview.frame()
		handles.set_points({},preview.camera,actor)
		forge_side_view()
	else:
		walk_preview.text=tr("Walk preview")
		last_forge_target=""
		forge_focus(precision.target if precision.body.visible else "")

func forge_focus(target: String) -> void:
	if not is_instance_valid(actor):return
	if forge_map:
		forge_map=false
		last_forge_target=""
	preview.forge_pitch=.17
	if forge_walking:
		forge_walking=false
		walk_preview.set_pressed_no_signal(false)
		walk_preview.text=tr("Walk preview")
		last_forge_target=""
	var enabled:=not target.is_empty()
	if enabled and prior_camera.is_empty():
		prior_window=size
		fit_screen()
		prior_camera={"distance":preview.distance,"turn":preview.pivot.rotation.y,"legs":preview.equipment_legs}
	if not enabled and not prior_camera.is_empty():
		leave_comparison()
		preview.distance=float(prior_camera.distance)
		preview.pivot.rotation.y=float(prior_camera.turn)
		preview.equipment_legs=bool(prior_camera.legs)
		prior_camera.clear()
		preview.forge_height=-1.
		var screen:=Vector2i(get_tree().root.get_visible_rect().size)
		if prior_window.x<=screen.x and prior_window.y<=screen.y:size=prior_window
		position=Vector2i(maxi(0,(screen.x-size.x)/2),maxi(0,(screen.y-size.y)/2))
	elif enabled:
		if last_forge_target.is_empty():preview.pivot.rotation.y=0.
		if last_forge_target!=target:
			preview.distance=2.14 if target=="helmet" else 2.64
			preview.equipment_legs=false
			preview.forge_height=1.62 if target=="helmet" else (1.29 if target in ["chest","shoulders"] else 1.04)
		var rig:=preload("res://scripts/human_rig.gd").find_skeleton(actor)
		if rig!=null and rig.has_meta("human_rig"):
			# Freeze an actual relaxed pose, not whichever animation frame
			# happened to run first. A spawn can still be in bind T-pose.
			var pose: Dictionary={"hip_y":.5,"poses":{
				"upperArm_L":Vector3(-.06,0,.11),"upperArm_R":Vector3(-.06,0,-.11),
				"forearm_L":Vector3(-.14,0,0),"forearm_R":Vector3(-.14,0,0),
			}}
			rig.get_meta("human_rig").apply_pose(pose)
			rig.force_update_all_bone_transforms()
	last_forge_target=target
	update_controls_visibility()
	preview.frame()
	forge_angles.visible=enabled
	draw_design()
	if enabled and controls.get_parent() is ScrollContainer:
		# Opening the advanced panel is the only time autofocus should scroll.
		# Adjustments themselves do not reset position or move the controls.
		var side:=controls.get_parent() as ScrollContainer
		if side.scroll_vertical<4:side.ensure_control_visible.call_deferred(precision.toggle)

func forge_handles() -> void:
	var model:=actor.get_node_or_null("Body") as Node3D
	if not precision.body.visible or viewing_a or forge_walking or forge_map or model==null:
		handles.set_points({},preview.camera,actor)
		return
	var current:=precision.current()
	var points: Dictionary={}
	if precision.target=="helmet":
		points=Rules.HelmetFront.handles(precision.cut_helmet,precision.form,current)
		var rig:=preload("res://scripts/human_rig.gd").find_skeleton(model)
		if rig!=null:
			var head:=rig.find_bone("head")
			if head<0:head=rig.find_bone("Head")
			if head>=0:
				var skin_bind:=rig.get_bone_global_rest(head).affine_inverse()
				var helm:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
				if helm!=null and helm.skin!=null:
					for bind: int in helm.skin.get_bind_count():
						if str(helm.skin.get_bind_name(bind)).to_lower()=="head":
							skin_bind=helm.skin.get_bind_pose(bind)
							break
				var bind_to_body:=model.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(head)*skin_bind
				for key: String in points:points[key]=bind_to_body*points[key]
	else:
		points=Rules.ArmourForge.handles(precision.cut_body,current,actor)
	handles.set_points(precision.displayed_handles(points),preview.camera,model)

func forge_choose(key: String,value: Variant) -> void:
	leave_comparison()
	if key in ["helmet_front","armour_mark"]:choose(key,str(value));return
	if key=="helmet_profile":
		replace(Rules.clean(kind,Precise.Profiles.helmet(draft,precision.cut_helmet,str(value))))
		return
	if key=="armour_profile":
		replace(Rules.clean(kind,Precise.Profiles.armour(draft,precision.cut_body,str(value))))
		return
	forge_begin()
	forge_set(key,value)
	forge_end()

func forge_set(key: String,value: Variant) -> void:
	var next:=draft.duplicate(true)
	var group: String="forge_helmet" if precision.target=="helmet" else "armour_forge"
	var shape: Dictionary=next.get(group,{})
	if group=="forge_helmet" and key in ["sides","ornament"] and shape.get("ornament","none") in Rules.HelmetFront.MYTHIC:
		shape.sides=shape.ornament
		shape.erase("ornament")
	shape[key]=value
	next[group]=shape
	if group=="forge_helmet" and not next.has("head") and not precision.cut_helmet.is_empty():
		# Field uniforms can replace the default cap; keep this chosen helmet.
		next.head=precision.cut_helmet
	if group=="armour_forge" and not next.has("body") and not precision.cut_body.is_empty():
		next.body=precision.cut_body
	var sane:=Rules.clean(kind,next)
	if sane==draft:return
	draft=sane
	precision.set_design(Rules.helmet_pattern(kind,draft),Rules.body_pattern(kind,draft),draft)
	forge_dirty=true

func forge_begin() -> void:
	if forge_active:return
	leave_comparison()
	forge_active=true
	forge_before=draft.duplicate(true)
	drag_key=""

func leave_comparison() -> void:
	if not viewing_a:return
	viewing_a=false
	precision.comparison_toggle.set_pressed_no_signal(false)
	precision.comparison_toggle.text=tr("Show A")

func forge_randomize_part() -> void:
	var next:=draft.duplicate(true)
	var group: String="forge_helmet" if precision.target=="helmet" else "armour_forge"
	var shape: Dictionary=next.get(group,{})
	if group=="forge_helmet" and precision.helmet_tab=="art" and shape.get("ornament","none") in Rules.HelmetFront.MYTHIC:
		shape.sides=shape.ornament
		shape.erase("ornament")
	for key: String in precision.select_boxes:
		if key in ["profile_filter","helmet_profile","armour_profile","side_layout","armour_mark"]:continue
		var field: OptionButton=precision.select_boxes[key]
		var list: Array=[]
		for i: int in field.item_count:
			var id: Variant=field.get_item_metadata(i)
			# Randomization doesn't introduce mythical shapes in a design
			# unless the player opted in. Manual edits remain unconstrained.
			if id=="" or key=="sides":continue
			if group=="armour_forge" and id in Rules.ArmourForge.FANTASY and not shape.get("mythic",false):continue
			list.append(id)
		if list.size()<2:continue
		if key=="helmet_front":
			next.helmet_front=Rules.variation(list,precision.form,rng)
		else:
			shape[key]=Rules.variation(list,str(shape.get(key,precision.defaults_for(key))),rng)
	for key: String in precision.sliders:
		var control: HSlider=precision.sliders[key].slider
		var strength:=control.max_value-control.min_value
		var middle:=lerpf(control.min_value,control.max_value,rng.randf_range(.24,.76))
		shape[key]=roundi(middle if strength>=10. else rng.randi_range(roundi(control.min_value),roundi(control.max_value)))
	if group=="forge_helmet" and not precision.cut_helmet.is_empty():next.head=precision.cut_helmet
	if group=="armour_forge" and not precision.cut_body.is_empty():next.body=precision.cut_body
	next[group]=shape
	replace(Rules.clean(kind,next))

func forge_restore_part() -> void:
	var next:=draft.duplicate(true)
	if precision.target=="helmet":
		var d: Dictionary=next.get("forge_helmet",{})
		match precision.helmet_tab:
			"shell":
				for key: String in ["crown","height","width","neck","sweep","nape"]:d.erase(key)
			"face":
				for key: String in ["opening","v_opening","eye_level","bevor","nose_drop","spacing","tilt","rounding","grille"]:d.erase(key)
				next.erase("helmet_front")
			"art":
				for key: String in ["ornament","sides","side_layout","size","angle","ornament_shift","ornament_finish","side_size","side_angle","side_shift","crest_dye"]:d.erase(key)
			"finish":
				for key: String in ["polish","metal_tone","trim_tone","brow","wear"]:d.erase(key)
		if d.is_empty():next.erase("forge_helmet")
		else:next.forge_helmet=d
	else:
		var d: Dictionary=next.get("armour_forge",{})
		if d.is_empty():return
		var defaults:=Rules.ArmourForge.defaults(precision.cut_body)
		var fields: Array=[]
		match precision.target:
			"chest":fields=Precise.CHEST+["chest_style","collar_style","border_style","mythic","cloth_tint","edge_tint","badge_x","badge_y","badge_size"]
			"shoulders":
				fields=["mirror"]
				for side: String in ["left","right"]:
					for item: String in Precise.SHOULDERS+["shape"]:fields.append(side+"_"+item)
			"waist":fields=Precise.WAIST+["buckle_style","drape_style","drape_length"]
			"hem":fields=Precise.HEM+["hem_shape"]
		for field: String in fields:
			if defaults.has(field):d[field]=defaults[field]
		next.armour_forge=d
	replace(Rules.clean(kind,next))

func forge_adjust(key: String,value: int) -> void:
	forge_set(key,value)

func forge_drag(key: String,increment: float) -> void:
	if drag_key!=key:
		drag_key=key
		drag_value=float(precision.current().get(key,precision.defaults_for(key)))
	var field: HSlider=precision.sliders[key].slider
	drag_value=clampf(drag_value+increment,field.min_value,field.max_value)
	forge_set(key,roundi(drag_value))

func forge_end() -> void:
	if not forge_active:return
	forge_active=false
	if forge_before!=draft:
		if undo_stack.size()>=16:undo_stack.pop_front()
		undo_stack.append(forge_before)
	forge_before={}
	forge_dirty=false
	update_preview()

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or not visible:return
	if precision.body.visible:
		forge_side_view()
		if forge_walking:
			clock+=delta
			motion.apply(actor,clock,true,"")
		forge_timer+=delta
		if forge_dirty and forge_timer>=.06:
			forge_timer=0.;forge_dirty=false;draw_design()
	else:
		clock+=delta
		motion.apply(actor,clock,false,"")
		Armorial.pose(actor)
