extends AcceptDialog
## Save the design before ordering. Recruitment quotes and pays the exact same
## pattern; the hero here wears the actual campaign meshes.
signal pattern_selected(spec: Dictionary)
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Clothes=preload("res://scripts/clothing_economy.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const Motion=preload("res://scripts/human_motion.gd")
var kind: String
var issue: String
var grade: String
var team: int
var draft: Dictionary
var preview:=Preview.new()
var controls:=VBoxContainer.new()
var quote:=Label.new()
var surface_picker: OptionButton
var actor: Node3D
var motion:=Motion.new()
var clock:=0.
var tempo:=1.

func open(unit_kind: String,unit_team: int,issue_name: String,quality: String,saved: Dictionary,game_tempo:=1.) -> void:
	tempo=game_tempo
	kind=unit_kind;team=unit_team;issue=issue_name;grade=quality;draft=Rules.clean(kind,saved)
	title=tr("Equipment workshop")
	get_ok_button().text=tr("Use this design")
	add_cancel_button(tr("Cancel"))
	transient=true;exclusive=true
	var columns:=BoxContainer.new()
	columns.add_theme_constant_override("separation",14)
	add_child(columns)
	columns.add_child(preview)
	var side:=ScrollContainer.new()
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	side.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(side)
	side.add_child(controls)
	side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var reflow:=func():
		columns.vertical=size.x<640 and size.y>size.x*.82
		preview.size_flags_stretch_ratio=.82 if columns.vertical else 1.
	size_changed.connect(reflow)
	controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",6)
	var title_line:=Label.new()
	title_line.text=preload("res://scripts/wardrobe_text.gd").label(Clothes.DATA.data.troops.get(kind,{}).get("name",kind))
	title_line.add_theme_font_size_override("font_size",19)
	controls.add_child(title_line)
	var age:=Rules.era_of(kind)
	for field: String in ["head","body"]:
		var options: Array=[["",tr("Unit pattern")]]
		for id: String in (Rules.CAPS[age] if field=="head" else Rules.ARMOUR[age]):
			options.append([id,preload("res://scripts/wardrobe_text.gd").label(Rules.PATTERNS.data.items[id].name)])
		add_picker(field,tr("Headwear") if field=="head" else tr("Body armour"),options)
	for field: String in ["closure","lining"]:
		add_picker(field,tr("Fastening") if field=="closure" else tr("Lining"),Rules.Sewing.choices(field,age))
	var edges: Array=[]
	for id: String in Rules.EDGING:
		if id!="indigo" or age>=2:edges.append([id,tr(Rules.EDGING[id])])
	add_picker("edging",tr("Binding"),edges)
	surface_picker=add_picker("surface",tr("Surface finish"),[])
	refresh_surfaces()
	quote.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(quote)
	actor=Humans.create("man",age,"",380,team)
	actor.scale=Vector3.ONE*1.66
	preview.pivot.add_child(actor)
	actor.set_meta("human_unit",kind)
	actor.set_meta("human_issue",issue);actor.set_meta("human_grade",grade)
	update_preview()
	confirmed.connect(func():pattern_selected.emit(Rules.clean(kind,draft));queue_free())
	canceled.connect(queue_free)
	popup_centered_clamped(Vector2i(850,610),.94)
	reflow.call()

func add_picker(field: String,caption: String,options: Array) -> OptionButton:
	var label:=Label.new();label.text=caption;controls.add_child(label)
	var select:=OptionButton.new()
	select.fit_to_longest_item=false;select.clip_text=true
	select.name=field
	select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for pair: Array in options:
		select.add_item(pair[1])
		select.set_item_metadata(select.item_count-1,pair[0])
		if str(draft.get(field,""))==pair[0]:select.select(select.item_count-1)
	controls.add_child(select)
	select.item_selected.connect(func(i: int):
		var id:=str(select.get_item_metadata(i))
		if id in ["","none"]:draft.erase(field)
		else:draft[field]=id
		if field in ["head","body"]:refresh_surfaces()
		update_preview())
	return select

func refresh_surfaces() -> void:
	var options:=Rules.surface_options(kind,draft)
	surface_picker.clear()
	surface_picker.add_item(tr("Natural surface"))
	surface_picker.set_item_metadata(0,"")
	if draft.has("surface") and draft.surface not in options:draft.erase("surface")
	for id: String in options:
		surface_picker.add_item(tr(Rules.FINISHES[id].name))
		var index:=surface_picker.item_count-1
		surface_picker.set_item_metadata(index,id)
		if draft.get("surface","")==id:surface_picker.select(index)
	surface_picker.disabled=options.is_empty()

func update_preview() -> void:
	actor.set_meta("human_kit",draft)
	Humans.dress(actor,Rules.era_of(kind))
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
