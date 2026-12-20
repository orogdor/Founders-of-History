extends Window
## Quiet optional journal. The caller supplies only the stories known to the player.

signal jump_to(c: int, r: int)
signal aid_requested(id: int)
signal dismissed

const UI = preload("res://scripts/ui_theme.gd")
const Medals = preload("res://scripts/ui_action_art.gd")

# Only the entrance in a town square uses the civic header. The journal and
# the notice feed still have their original entry points and actions.
var board_town := ""

const NIGHT := Color("#121f28")
const PANEL := Color("#192b35")
const CARD := Color("#203642")
const PARCHMENT := Color("#f6e8cd")
const TEXT := Color("#e2e8e4")
const MUTED := Color("#a5bcbc")
const GOLD := Color("#edc27a")
const GREEN := Color("#a1d1b3")
const RED := Color("#e8a395")
const STATUSES := {
	"posted": "Waiting for the hero",
	"track": "Following tracks",
	"work": "Working on the commission",
	"return": "On the way back",
	"done": "Commission fulfilled",
	"failed": "Commission interrupted",
}

var _items: Array[Dictionary] = []
var _city_id := -1
var _show_finished := false
var _open := false
var _root: VBoxContainer
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _active: Button
var _finished: Button
var _counts: Label

func _ready() -> void:
	title = tr("Hero stories") if board_town.is_empty() else tr("Hero notice board")
	min_size = Vector2i(320, 340)
	size = Vector2i(620, 670)
	exclusive = false
	close_requested.connect(_dismiss)
	window_input.connect(_window_input)
	_build()

func open(quests: Array, city_id: int = -1) -> void:
	# Supports both add_child(window); window.open(...) and pre-tree setup.
	_city_id = city_id
	_items = _copy_rows(quests)
	_show_finished = _count(false) == 0 and _count(true) > 0
	if not is_node_ready():
		await ready
	_render()
	_open = true
	var bounds := get_parent().get_viewport().get_visible_rect().size
	var rows_per_tab := maxi(_count(false), _count(true))
	var height := 363.0 if rows_per_tab == 0 else 512.0 if rows_per_tab == 1 else 700.0
	var target := Vector2i(int(clampf(bounds.x - 26.0, 320.0, 660.0)), int(clampf(bounds.y - 72.0, 340.0, height)))
	popup_centered(target)

func refresh(quests: Array) -> void:
	_items = _copy_rows(quests)
	if not is_node_ready() or _rows == null:
		return
	var saved := _scroll.scroll_vertical
	_render()
	_scroll.set_deferred("scroll_vertical", saved)

func _copy_rows(source: Array) -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for row in source:
		if row is Dictionary:
			copy.append(row.duplicate(true))
	return copy

func _count(finished: bool) -> int:
	var total := 0
	for row in _items:
		if _city_id != -1 and int(row.get("city", -1)) != _city_id:
			continue
		if _is_finished(row) == finished:
			total += 1
	return total

func _is_finished(row: Dictionary) -> bool:
	return str(row.get("status", "posted")) in ["done", "failed"]

func _build() -> void:
	var pale := PanelContainer.new()
	pale.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pale.add_theme_stylebox_override("panel", UI.gilt(16., 21., 19.))
	add_child(pale)

	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 10)
	pale.add_child(_root)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 13)
	_root.add_child(heading)
	heading.add_child(Medals.picture("journal", Vector2(63, 63)))
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(copy)
	var headline := _label(title if board_town.is_empty() else board_town, 23, GOLD)
	headline.add_theme_font_override("font", UI.bold())
	copy.add_child(headline)
	copy.add_child(_label(tr("Residents give heroes tasks. Heroes choose which ones to take."), 14, TEXT))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_root.add_child(tabs)
	_active = _button("In progress")
	_active.toggle_mode = true
	_active.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active.pressed.connect(_switch.bind(false))
	tabs.add_child(_active)
	_finished = _button("Finished")
	_finished.toggle_mode = true
	_finished.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_finished.pressed.connect(_switch.bind(true))
	tabs.add_child(_finished)

	_counts = _label("", 13, MUTED)
	_root.add_child(_counts)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_root.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	_scroll.add_child(_rows)

	var close := _button(tr("Close"))
	close.pressed.connect(_dismiss)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_root.add_child(close)

func _switch(show_finished: bool) -> void:
	_show_finished = show_finished
	_render()
	_scroll.set_deferred("scroll_vertical", 0)

func _render() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var active_count := _count(false)
	var finished_count := _count(true)
	_active.text = tr("In progress (%d)") % active_count
	_finished.text = tr("Finished (%d)") % finished_count
	_active.set_pressed_no_signal(not _show_finished)
	_finished.set_pressed_no_signal(_show_finished)
	_counts.visible = board_town.is_empty()
	_counts.text = board_town if not board_town.is_empty() else tr("Stories of this settlement") if _city_id != -1 else tr("Known stories")

	var shown: Array[Dictionary] = []
	for row in _items:
		if _city_id != -1 and int(row.get("city", -1)) != _city_id:
			continue
		if _is_finished(row) == _show_finished:
			shown.append(row)
	shown.sort_custom(_order)
	if shown.is_empty():
		var empty := "No finished stories yet." if _show_finished else "There are no known calls for help or unfinished stories at the moment."
		var entry := PanelContainer.new()
		entry.add_theme_stylebox_override("panel", _box(PANEL, CARD, 1, 13))
		_rows.add_child(entry)
		entry.add_child(_label(tr(empty), 15, MUTED))
	else:
		for row in shown:
			_build_card(row)

func _order(a: Dictionary, b: Dictionary) -> bool:
	var a_help := bool(a.get("needsHelp", false)) and not _is_finished(a)
	var b_help := bool(b.get("needsHelp", false)) and not _is_finished(b)
	if a_help != b_help:
		return a_help
	return int(a.get("id", -1)) > int(b.get("id", -1))

func _build_card(row: Dictionary) -> void:
	var status := str(row.get("status", "posted"))
	var needs_help := bool(row.get("needsHelp", false)) and not _is_finished(row)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(CARD, GOLD if needs_help else Color("#385463"), 1, 12))
	_rows.add_child(card)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	card.add_child(info)
	var heading := _label(tr(str(row.get("name", "Untitled story"))), 19, PARCHMENT)
	info.add_child(heading)

	var identity := PackedStringArray()
	var issuer := str(row.get("issuer", "")).strip_edges()
	var town := str(row.get("cityName", "")).strip_edges()
	var hero := str(row.get("heroName", "")).strip_edges()
	if not issuer.is_empty():
		identity.append(tr("Requested by %s") % tr(issuer))
	if not town.is_empty() and board_town.is_empty():
		identity.append(town)
	if not hero.is_empty():
		identity.append(tr("Hero %s") % hero)
	if not identity.is_empty():
		info.add_child(_label(" · ".join(identity), 13, MUTED))

	var badge := tr(str(STATUSES.get(status, "The story is in progress")))
	if needs_help:
		badge += " · " + tr("The hero asks for help")
	var tint := GOLD if needs_help or status == "posted" else GREEN if status == "done" else RED if status == "failed" else MUTED
	info.add_child(_label(badge, 14, tint))

	var summary := str(row.get("summary", "")).strip_edges()
	var stage := str(row.get("stageText", "")).strip_edges()
	var outcome := str(row.get("outcome", "")).strip_edges()
	if not summary.is_empty():
		info.add_child(_label(tr(summary), 14, TEXT))
	if _is_finished(row) and not outcome.is_empty():
		info.add_child(_label(tr(outcome), 14, tint))
	elif not stage.is_empty() and stage != summary:
		info.add_child(_label(tr(stage), 14, TEXT))

	var goal := maxi(0, int(row.get("count", 0)))
	if goal > 1:
		var reached := clampi(int(row.get("progress", 0)), 0, goal)
		info.add_child(_label(tr("Progress %d / %d") % [reached, goal], 13, MUTED))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = goal
		bar.value = reached
		bar.custom_minimum_size = Vector2(0, 7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", _box(NIGHT, NIGHT, 0, 0, 3))
		bar.add_theme_stylebox_override("fill", _box(GREEN if status == "done" else GOLD, NIGHT, 0, 0, 3))
		info.add_child(bar)
	var reward := float(row.get("reward", 0))
	if status == "done" and row.has("paid"):
		info.add_child(_label(tr("Paid %d gold") % int(row.paid), 13, GOLD))
	elif reward > 0.0 and status != "failed":
		info.add_child(_label(tr("Reward of %s gold") % String.num(reward, 1).trim_suffix(".0"), 13, GOLD))

	var c := int(row.get("c", -1))
	var r := int(row.get("r", -1))
	var id := int(row.get("id", -1))
	var can_jump := bool(row.get("visibleLocation", false)) and c >= 0 and r >= 0
	if can_jump or needs_help and id >= 0:
		var actions := FlowContainer.new()
		actions.add_theme_constant_override("h_separation", 8)
		actions.add_theme_constant_override("v_separation", 6)
		info.add_child(actions)
		if can_jump:
			var map_button := _button(tr("See on the map"))
			Medals.decorate(map_button, "map")
			map_button.pressed.connect(_map.bind(c, r))
			actions.add_child(map_button)
		if needs_help and id >= 0:
			var aid := _button(tr("Offer help"))
			Medals.decorate(aid, "workers")
			aid.pressed.connect(_request_aid.bind(id))
			actions.add_child(aid)

func _label(words: String, point: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", point)
	label.add_theme_color_override("font_color", ink)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_pressed_color", PARCHMENT)
	button.add_theme_stylebox_override("normal", _box(Color("#28434e"), Color("#3d626d"), 1, 8))
	button.add_theme_stylebox_override("hover", _box(Color("#345565"), MUTED, 1, 8))
	button.add_theme_stylebox_override("pressed", _box(Color("#39505a"), GOLD, 1, 8))
	button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), PARCHMENT, 2, 0))
	return button

func _box(fill: Color, edge: Color, line: int, pad: int, rounding: int = 7) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(line)
	style.set_corner_radius_all(rounding)
	style.set_content_margin_all(float(pad))
	return style

func _map(c: int, r: int) -> void:
	jump_to.emit(c, r)
	_dismiss()

func _request_aid(id: int) -> void:
	# Re-check current state in case the last update resolved the request.
	for row in _items:
		if int(row.get("id", -1)) == id and bool(row.get("needsHelp", false)) and not _is_finished(row):
			aid_requested.emit(id)
			return

func _window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_dismiss()
		set_input_as_handled()

func _dismiss() -> void:
	if not _open:
		return
	_open = false
	hide()
	dismissed.emit()
