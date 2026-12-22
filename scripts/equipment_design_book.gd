extends VBoxContainer
## Optional local collection of spare visual designs. The active unit keeps
## the single kit the player confirms; reference variants do not train units.
signal apply_design(design: Dictionary, piece: String)

const Rules=preload("res://scripts/wardrobe_issue.gd")
const UI=preload("res://scripts/ui_theme.gd")
const MAX_DESIGNS:=24
const HEAD: Array[String]=["head","helmet_front","forge_helmet","crest"]
const BODY: Array[String]=["body","armour_forge","armour_mark"]

var saved: Array[Dictionary]=[]
var kind:=""
var current: Dictionary={}
var open_button:=Button.new()
var content:=VBoxContainer.new()
var slots:=OptionButton.new()
var name_box:=LineEdit.new()
var partial:=OptionButton.new()
var info:=Label.new()

static func scrub(raw: Variant) -> Array[Dictionary]:
	var valid: Array[Dictionary]=[]
	if not raw is Array:return valid
	for entry: Variant in raw:
		if valid.size()>=MAX_DESIGNS:break
		if not entry is Dictionary or not entry.get("name") is String or not entry.get("kind") is String or not entry.get("kit") is Dictionary:continue
		var caption:=name_text(entry.name)
		if caption.is_empty():continue
		var kit:=Rules.clean(entry.kind,entry.kit)
		if kit.is_empty():continue
		valid.append({"name":caption,"kind":entry.kind,"kit":kit})
	return valid

static func name_text(input: String) -> String:
	return input.strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ").left(32)

static func reuse(from: Dictionary,to: Dictionary,piece: String, kind: String) -> Dictionary:
	var filtered:=Rules.clean(kind,from)
	if piece=="all":return filtered if not filtered.is_empty() else to
	var fields:=HEAD if piece=="head" else BODY
	var slots_: Array=["head","coif"] if piece=="head" else ["torso","armor","outer","armarm"]
	var worn: Dictionary=filtered.get("attire",{}).get("pieces",{})
	var dressed:=slots_.any(func(k):return worn.has(k))
	if not dressed and not fields.any(func(k):return filtered.has(k)):return to
	var result:=to.duplicate(true)
	if dressed:
		var own: Dictionary=result.get("attire",{}).duplicate(true)
		var pieces: Dictionary=own.get("pieces",{})
		for slot: String in slots_:
			pieces.erase(slot)
			if worn.has(slot):pieces[slot]=worn[slot].duplicate()
		own.pieces=pieces;result.attire=own
	if piece=="body":Rules.preserve_shield(kind,result)
	for field: String in fields:
		result.erase(field)
		if filtered.has(field):result[field]=filtered[field]
	return Rules.clean(kind,result)

func build(unit: String,source: Array) -> void:
	name="ForgeDesignBook"
	kind=unit;saved=scrub(source)
	open_button.name="OpenForgeBook";open_button.text=tr("Design library")
	open_button.toggle_mode=true
	open_button.custom_minimum_size.y=UI.TOUCH_MIN
	open_button.toggled.connect(func(value):content.visible=value)
	add_child(open_button)
	content.hide();add_child(content)
	name_box.name="ForgeDesignName";name_box.placeholder_text=tr("Design name")
	name_box.max_length=32;name_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_box.custom_minimum_size.y=UI.TOUCH_MIN
	var row:=HBoxContainer.new()
	row.add_child(name_box)
	var note:=Button.new()
	note.name="ForgeKeepVariant";note.text=tr("Keep variant")
	note.custom_minimum_size.y=UI.TOUCH_MIN
	note.pressed.connect(keep)
	row.add_child(note)
	content.add_child(row)
	slots.name="ForgeVariants"
	slots.fit_to_longest_item=false;slots.clip_text=true
	slots.custom_minimum_size.y=UI.TOUCH_MIN
	content.add_child(slots)
	var picks:=HBoxContainer.new();content.add_child(picks)
	partial.name="ForgeApplyPart";partial.fit_to_longest_item=false;partial.clip_text=true
	partial.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	partial.custom_minimum_size.y=UI.TOUCH_MIN
	for pair: Array in [["all","Whole design"],["head","Helmet only"],["body","Armour only"]]:
		partial.add_item(tr(pair[1]));partial.set_item_metadata(partial.item_count-1,pair[0])
	picks.add_child(partial)
	var load_design:=Button.new()
	load_design.name="ForgeUseVariant";load_design.text=tr("Preview variant");load_design.custom_minimum_size.y=UI.TOUCH_MIN
	load_design.pressed.connect(func():
		if slots.selected<0:return
		var entry: Dictionary=saved[int(slots.get_selected_metadata())]
		var piece:=str(partial.get_selected_metadata())
		var applied:=reuse(entry.kit,current,piece,kind)
		info.text=tr("This part is not available for the selected unit.") if applied==current else tr("Variant in preview · no materials charged.")
		if applied!=current:apply_design.emit(applied,piece))
	picks.add_child(load_design)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.text=tr("Variants are kept when you confirm the workshop.")
	content.add_child(info)
	refresh()

func keep() -> void:
	if current.is_empty():
		info.text=tr("Edit a part before keeping a variant.");return
	if saved.size()>=MAX_DESIGNS:
		info.text=tr("This town's design library is full.");return
	var caption:=name_text(name_box.text)
	if caption.is_empty():caption=tr("Variant %d")%(saved.size()+1)
	saved.append({"name":caption,"kind":kind,"kit":current.duplicate(true)})
	name_box.clear()
	refresh()
	if slots.item_count>0:slots.select(slots.item_count-1)
	info.text=tr("Variant kept. Confirm the workshop to save it.")

func refresh() -> void:
	slots.clear()
	var age:=Rules.era_of(kind)
	for i: int in saved.size():
		if Rules.era_of(saved[i].kind)!=age:continue
		slots.add_item(str(saved[i].name))
		slots.set_item_metadata(slots.item_count-1,i)
	if slots.item_count>0:slots.select(slots.item_count-1)
