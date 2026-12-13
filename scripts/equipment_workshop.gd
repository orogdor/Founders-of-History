extends AcceptDialog
## Editing is free. Only confirmation writes a local pattern; recruitment
## quotes and pays it later. The mannequin wears the actual campaign meshes.
signal pattern_selected(spec: Dictionary)
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Clothes=preload("res://scripts/clothing_economy.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Armorial=preload("res://scripts/armorial_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Text=preload("res://scripts/wardrobe_text.gd")
const AGES:=["Kiviaeg","Pronksiaeg","Rauaaeg","Middle Ages","Renaissance","Industrial Age","Modern Age"]
const CAPTIONS:={"crest":"Head ornament","armour_mark":"Armour emblem","shield":"Shield shape","shield_mark":"Shield emblem","sword":"Sword inlay"}
const ART_NAMES:={"sun":"Sun","wing":"Wing","ridge":"Ridge","knot":"Knot","round":"Round","oval":"Oval","kite":"Kite","heater":"Heater"}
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
var grids: Array[GridContainer]=[]
var pickers: Dictionary={}
var style_rows: Dictionary={}
var style_titles: Dictionary={}

static func icon(id: String) -> Texture2D:
	if icons.has(id):return icons[id]
	var image:=Image.new()
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 32 32"><path d="%s" stroke="#f4d893" fill="none" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/></svg>'%ICONS[id]
	if image.load_svg_from_string(svg)!=OK:return null
	image.resize(24,24,Image.INTERPOLATE_LANCZOS)
	icons[id]=ImageTexture.create_from_image(image)
	return icons[id]

func open(unit_kind: String,unit_team: int,issue_name: String,quality: String,saved: Dictionary,game_tempo:=1.) -> void:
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
	var side:=ScrollContainer.new()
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
	title_line.add_theme_font_override("font",Ui.bold())
	title_line.add_theme_font_size_override("font_size",19)
	title_line.add_theme_color_override("font_color",Ui.TEXT_TITLE)
	controls.add_child(title_line)
	add_generator()
	var cuts:=grid()
	for field: String in ["head","body"]:
		var options: Array=[["",tr("Unit pattern")]]
		for id: String in (Rules.CAPS[age] if field=="head" else Rules.ARMOUR[age]):
			options.append([id,Text.label(Rules.PATTERNS.data.items[id].name)])
		add_picker(cuts,field,tr("Headwear") if field=="head" else tr("Body armour"),options)
	heading(tr("Heraldry · appearance only"))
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
	side.resized.connect(func():pack_controls(side.size.x>=454))
	actor=Humans.create("man",age,"",380,team,kind,issue,grade,draft)
	actor.scale=Vector3.ONE*1.66
	preview.pivot.add_child(actor)
	actor.set_meta("human_unit",kind)
	actor.set_meta("human_issue",issue);actor.set_meta("human_grade",grade)
	update_preview()
	confirmed.connect(func():pattern_selected.emit(Rules.clean(kind,draft));queue_free())
	canceled.connect(queue_free)
	popup()
	fit_screen()
	get_tree().root.size_changed.connect(fit_screen)
	reflow.call()

func pack_controls(wide: bool) -> void:
	undo_button.text=tr("Undo") if wide else ""
	reset_button.text=tr("Reset") if wide else ""
	for section: GridContainer in grids:section.columns=2 if wide else 1

func fit_screen() -> void:
	var screen:=Vector2i(get_tree().root.get_visible_rect().size)
	var bar:=get_theme_constant("title_height","Window")
	var height:=826 if screen.x<656 and screen.y>screen.x else 670
	var target:=Vector2i(mini(1050,screen.x-16),mini(height,screen.y-bar-16))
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
	var home_distance:=preview.distance
	var home_turn:=preview.pivot.rotation.y
	var tools:=HBoxContainer.new()
	tools.position=Vector2(8,8)
	stage.add_child(tools)
	var inspect:=camera_button(tools,"Inspect","inspect",tr("Inspect the head and chest. Drag to turn."))
	inspect.pressed.connect(func():
		preview.distance=2.24
		preview.frame())
	var fit:=camera_button(tools,"FitFigure","fit",tr("Show the full figure and reset rotation"))
	fit.pressed.connect(func():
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
	button.add_theme_stylebox_override("normal",Ui.box(Color("102433b3"),Color("baa66d80"),1,6,3,3))
	button.add_theme_stylebox_override("hover",Ui.box(Color("284656"),Ui.GOLD,1,6,3,3))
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
	generate.add_theme_stylebox_override("normal",Ui.box(Color("34473d"),Ui.GOLD))
	generate.add_theme_stylebox_override("hover",Ui.box(Color("455d50"),Ui.GOLD_BRIGHT))
	undo_button.name="Undo";undo_button.icon=icon("undo")
	undo_button.tooltip_text=tr("Undo");undo_button.accessibility_name=tr("Undo")
	undo_button.pressed.connect(func():
		if not undo_stack.is_empty():
			draft=undo_stack.pop_back()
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
	keep_cuts.tooltip_text=tr("Generate only the heraldry. Material costs and fitting time stay the same.")
	keep_cuts.custom_minimum_size.y=Ui.TOUCH_MIN
	controls.add_child(keep_cuts)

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
	label.add_theme_font_size_override("font_size",Ui.SMALL_FONT_SIZE)
	label.add_theme_font_override("font",Ui.bold())
	label.add_theme_color_override("font_color",Ui.GOLD_BRIGHT)
	row.add_child(label)
	var rule:=HSeparator.new();rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(rule)
	controls.add_child(row)

func add_picker(parent: Control,field: String,caption: String,options: Array) -> void:
	var select:=OptionButton.new()
	select.fit_to_longest_item=false;select.clip_text=true
	select.name=field
	select.accessibility_name=caption
	select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	select.custom_minimum_size.y=Ui.TOUCH_MIN
	pickers[field]=select
	parent.add_child(Ui.labelled(caption,select))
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
		button.icon=icon(id if not id.is_empty() else ("linked" if field=="shield_mark" else "none"))
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size=Vector2(36,38)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.set_meta("style",id)
		button.tooltip_text=tr(CAPTIONS[field])+": "+art_name(field,id)
		button.accessibility_name=button.tooltip_text
		button.add_theme_stylebox_override("normal",Ui.box(Color("142e3f"),Color("665837"),1,5,3,3))
		button.add_theme_stylebox_override("hover",Ui.box(Color("284656"),Ui.GOLD,1,5,3,3))
		var chosen:=Ui.box(Color("594628"),Ui.GOLD_BRIGHT,2,5,3,3)
		button.add_theme_stylebox_override("pressed",chosen)
		button.add_theme_stylebox_override("hover_pressed",chosen)
		button.pressed.connect(choose.bind(field,id))
		row.add_child(button)

func art_name(field: String,id: String) -> String:
	if not id.is_empty():return tr(ART_NAMES[id])
	if field=="shield_mark":return tr("Match armour")
	if field=="shield":return tr("Standard shape")
	return tr("Plain")

func choose(field: String,id: String) -> void:
	var next:=draft.duplicate()
	if id in ["","none"]:next.erase(field)
	else:next[field]=id
	replace(Rules.clean(kind,next))

func replace(next: Dictionary) -> void:
	if next==draft:return
	if undo_stack.size()>=16:undo_stack.pop_front()
	undo_stack.append(draft.duplicate())
	draft=next
	update_preview()

func refresh_controls() -> void:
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
		var title_line: Label=style_titles[field]
		title_line.text=tr(CAPTIONS[field])+"  ·  "+art_name(field,value)
		title_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		for button: Button in row.get_children():
			button.button_pressed=button.get_meta("style")==value

func update_preview() -> void:
	refresh_controls()
	actor.set_meta("human_kit",draft)
	Humans.dress(actor,Rules.era_of(kind))
	Armorial.preview(actor,kind,team,draft)
	var cost:=Rules.pattern_cost(kind,draft)
	var issue_cost:=Rules.surcharge(Rules.era_of(kind),issue)
	for key: String in issue_cost:
		cost[key]=float(cost.get(key,0))+float(issue_cost[key])
	quote.text=tr("Additional workshop materials: %s")%Clothes.cost_text(cost) if not cost.is_empty() else tr("Included in the unit price")
	var seconds:=Rules.fitting_time(kind,issue,draft)*tempo
	if seconds>0:quote.text+="\n"+tr("Workshop time at full staffing: %.0f s")%seconds

func _process(delta: float) -> void:
	if is_instance_valid(actor) and visible:
		clock+=delta
		motion.apply(actor,clock,false,"")
		Armorial.pose(actor)
