extends Control
## City-scoped decision view. Inspecting a future branch never spends points.
const Rules = preload("res://scripts/faith_rules.gd")
const Art = preload("res://scripts/faith_art.gd")
const Ui = preload("res://scripts/ui_theme.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Scroll = preload("res://scripts/house_touch_scroll.gd")
const Place = preload("res://scripts/faith_places.gd")
const TIERS := ["I", "II", "III", "IV", "V"]
const ERAS := ["Stone Age", "Bronze Age", "Iron Age"]

var hud: Control
var city: Dictionary = {}
var nodes: Dictionary = {}
var data: Dictionary = {}
var choices: Dictionary = {}
var selected := ""
var confirming := false
var clock := 0.
var age := 0
var compact := false
var show_tree := false
var stamp := ""
var frame := PanelContainer.new()
var column := VBoxContainer.new()
var title := Label.new()
var balance := Label.new()
var meter := ProgressBar.new()
var tabs := GridContainer.new()
var split := HBoxContainer.new()
var graph := Scroll.new()
var map := Control.new()
var pane := Scroll.new()
var body := VBoxContainer.new()
var switcher := Button.new()
var boxes: Dictionary = {}
var ends := 0
var lane_width := 146.
var lane_height := 44.

func active_city() -> Dictionary:
	var host: Node=hud.host
	if not host.city_created or host.game.is_empty() or host.active_city_index<0 or host.active_city_index>=host.game.cities.size():
		return {}
	var current: Dictionary=host.game.cities[host.active_city_index]
	return current if int(current.get("team",-1))==0 else {}

func refresh_badge() -> void:
	var local := active_city()
	var value: Label=hud.labels.faith_value
	var target: Button=hud.elements.faith_button
	target.disabled=local.is_empty() or hud.host.settler_mode or hud.host.battle_view!=null
	var ready:=false
	if local.is_empty():
		value.text="–"
		target.tooltip_text=tr("Found a city to choose a faith.")
	else:
		var snapshot:=Rules.state(local,int(hud.host.game.ages[0]))
		value.text=str(floori(snapshot.points))
		target.tooltip_text="%s · %s\n%s" % [local.name,tr("Faith"),balance_text(snapshot)]
		if snapshot.complete:
			target.tooltip_text+="\n"+tr("Tradition established")
		else:
			var next:=Rules.options(local,int(hud.host.game.ages[0]))
			if not next.is_empty():
				ready=next[0].available
				target.tooltip_text+="\n"+(tr("A choice is ready.") if ready else str(next[0].reason))
		target.tooltip_text+="\n"+tr("Open faith tree")
	value.add_theme_color_override("font_color",Ui.GOOD if ready else Ui.TEXT_TITLE)
	target.accessibility_name=target.tooltip_text
	hud.elements.faith_icon.self_modulate=Color(1.3,1.3,1.15) if ready else Color.WHITE

func balance_text(snapshot: Dictionary) -> String:
	return tr("%.1f / %d Faith   ·   +%.2f/min") % [snapshot.points,int(snapshot.limit),snapshot.rate]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()
	var dim:=ColorRect.new()
	dim.color=Color("050f19ca")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	frame.add_theme_stylebox_override("panel",Ui.gilt(16,22,22))
	add_child(frame)
	frame.add_child(column)
	column.add_theme_constant_override("separation",8)
	var line:=HBoxContainer.new()
	column.add_child(line)
	line.add_child(image("faith",35))
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.add_theme_font_override("font",Ui.bold())
	title.add_theme_color_override("font_color",Ui.TEXT_TITLE)
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_child(title)
	switcher.pressed.connect(toggle_view)
	style_button(switcher)
	line.add_child(switcher)
	var close:=Button.new()
	close.text="×"
	close.tooltip_text=tr("Close")
	close.accessibility_name=close.tooltip_text
	close.pressed.connect(close_screen)
	style_button(close)
	close.add_theme_font_size_override("font_size",22)
	close.custom_minimum_size.x=43
	close.size_flags_horizontal=SIZE_SHRINK_END
	line.add_child(close)
	var track:=HBoxContainer.new()
	column.add_child(track)
	balance.add_theme_font_size_override("font_size",14)
	balance.add_theme_color_override("font_color",Ui.TEXT_TITLE)
	track.add_child(balance)
	meter.size_flags_horizontal=SIZE_EXPAND_FILL
	meter.size_flags_vertical=SIZE_SHRINK_CENTER
	meter.custom_minimum_size.y=8
	meter.show_percentage=false
	meter.add_theme_stylebox_override("background",Ui.box(Ui.NAVY_DARK,Ui.GOLD_DIM,1,4,0,0))
	meter.add_theme_stylebox_override("fill",Ui.box(Ui.GOLD_BRIGHT,Ui.GOLD,1,4,0,0))
	track.add_child(meter)
	column.add_child(tabs)
	tabs.add_theme_constant_override("h_separation",7)
	column.add_child(split)
	split.add_theme_constant_override("separation",12)
	split.size_flags_vertical=SIZE_EXPAND_FILL
	graph.size_flags_horizontal=SIZE_EXPAND_FILL
	graph.follow_focus=true
	graph.add_theme_stylebox_override("panel",Ui.box(Color("081923"),Color("374c51"),1,6,3,3))
	split.add_child(graph)
	graph.add_child(map)
	map.draw.connect(draw_links)
	pane.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	pane.follow_focus=true
	split.add_child(pane)
	body.size_flags_horizontal=SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	pane.add_child(body)
	resized.connect(on_resize)

func image(id: String, extent: int) -> TextureRect:
	var img:=TextureRect.new()
	img.texture=Art.icon(id)
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size=Vector2(extent,extent)
	img.mouse_filter=MOUSE_FILTER_IGNORE
	return img

func style_button(btn: Button, active:=false, base:=Ui.NAVY_LIGHT) -> void:
	btn.custom_minimum_size.y=38
	btn.size_flags_horizontal=SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal",Ui.box(base,Ui.GOLD_BRIGHT if active else Ui.GOLD_DIM,2 if active else 1,5,7,3))
	btn.add_theme_stylebox_override("hover",Ui.box(Color("30505e"),Ui.GOLD_BRIGHT,1,5,7,3))
	btn.add_theme_stylebox_override("pressed",Ui.box(Color("4a412f"),Ui.GOLD_BRIGHT,2,5,7,3))
	btn.add_theme_stylebox_override("disabled",Ui.box(Ui.NAVY_DARK,Color("3a4950"),1,5,7,3))
	btn.add_theme_font_size_override("font_size",14)
	btn.add_theme_color_override("font_color",Ui.TEXT_TITLE if active else Ui.TEXT)
	btn.add_theme_color_override("font_disabled_color",Ui.TEXT_DIM)
	btn.add_theme_constant_override("icon_max_width",28)
	btn.add_theme_constant_override("h_separation",6)

func on_resize() -> void:
	if not visible:return
	var dims:=Vector2(minf(size.x-12.,1370.),minf(size.y-12.,860.))
	compact=dims.x<930.
	frame.position=(size-dims)*.5
	title.add_theme_font_size_override("font_size",15 if dims.x<570 else 23)
	switcher.visible=compact
	switcher.size_flags_horizontal=SIZE_SHRINK_CENTER
	title.text=tr("Faith")+" · "+str(city.name)
	title.tooltip_text=str(city.name)
	tabs.columns=2 if dims.x<580. and data.path.is_empty() else 4 if data.path.is_empty() else 1
	pane.custom_minimum_size.x=0. if compact else clampf(dims.x*.315,305.,385.)
	pane.size_flags_horizontal=SIZE_EXPAND_FILL if compact else SIZE_FILL
	var room:=dims.x-pane.custom_minimum_size.x-84.
	lane_width=maxf(148.,floorf(room/5.))
	lane_height=clampf(floorf((dims.y-203.)/13.),42.,52.)
	update_visibility()
	# Drop the desktop inspector minimum before resizing down to a phone width.
	frame.size=dims
	if frame.size.x>dims.x:frame.set_deferred("size",dims)
	build_map()

func update_visibility() -> void:
	graph.visible=not compact or show_tree
	pane.visible=not compact or not show_tree
	switcher.text=tr("Details") if show_tree else tr("Tree")

func toggle_view() -> void:
	show_tree=not show_tree
	update_visibility()
	if show_tree:center.call_deferred()

func open_screen() -> void:
	city=active_city()
	if city.is_empty():return
	nodes=Rules.catalog()
	selected=""
	confirming=false
	show_tree=false
	clock=0.
	show()
	move_to_front()
	reset()
	on_resize()
	center.call_deferred()

func close_screen() -> void:
	hide()
	city={}
	confirming=false
	refresh_badge()

func _input(event: InputEvent) -> void:
	if not visible:return
	if event.is_action_pressed("ui_cancel"):
		if confirming:
			confirming=false
			details()
		elif compact and show_tree:
			toggle_view()
		else:close_screen()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:return
	if not is_same(city,active_city()) or hud.host.menu_open or hud.host.battle_view!=null:
		close_screen()
		return
	clock+=delta
	if clock<.5:return
	clock=0.
	var old_path: Array=data.path
	update_state()
	if old_path!=data.path:
		reset()
		on_resize()
	elif stamp!=detail_stamp():
		details(true)

func update_state() -> void:
	age=int(hud.host.game.ages[0])
	data=Rules.state(city,age)
	choices.clear()
	for option: Dictionary in Rules.options(city,age):
		choices[option.id]=option
	balance.text=balance_text(data)
	meter.max_value=maxf(1.,data.limit)
	meter.value=data.points
	meter.tooltip_text=balance.text+"\n"+(tr("Tradition established") if choices.is_empty() else tr("Next choice: %d Faith") % int(choices.values()[0].cost))

func detail_stamp() -> String:
	var readiness: Array=[]
	for option: Dictionary in choices.values():readiness.append(option.reason)
	return str([age,data.breakdown,data.complete,readiness])

func reset() -> void:
	update_state()
	selected=str(data.path.back()) if choices.is_empty() else str(choices.keys()[0])
	confirming=false
	rebuild_tabs()
	details()
	refresh_badge()

func clear(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func rebuild_tabs() -> void:
	clear(tabs)
	var root: String=nodes[selected].path[0]
	for id: String in Rules.ROOTS:
		if not data.path.is_empty() and id!=root:continue
		var tab:=Button.new()
		tab.name="FaithRoot_"+id
		tab.text=nodes[id].name
		tab.icon=Art.icon(id)
		tab.clip_text=true
		tab.tooltip_text=nodes[id].description
		tab.pressed.connect(inspect.bind(id))
		style_button(tab,root==id,Color(Art.COLORS[id]) if root==id else Ui.NAVY_LIGHT)
		tabs.add_child(tab)

func inspect(id: String) -> void:
	if not visible or not nodes.has(id):return
	selected=id
	confirming=false
	if compact and show_tree:toggle_view()
	rebuild_tabs()
	build_map()
	details()
	center.call_deferred()

func build_map() -> void:
	clear(map)
	boxes.clear()
	ends=0
	if selected.is_empty():return
	var root: String=nodes[selected].path[0]
	layout_node(root,0)
	map.custom_minimum_size=Vector2(5*lane_width+6.,maxf(2,ends)*lane_height+38.)
	for tier in 5:
		var header:=Label.new()
		header.text=TIERS[tier]+" · "+tr(ERAS[Rules.AGES[tier]])
		header.add_theme_font_size_override("font_size",12)
		header.add_theme_color_override("font_color",Ui.GOLD_BRIGHT)
		header.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		header.clip_text=true
		header.size=Vector2(lane_width-5,25)
		header.position=Vector2(lane_width*tier,4.)
		map.add_child(header)
	map.queue_redraw()

func layout_node(id: String, depth: int) -> float:
	var child_y: Array[float]=[]
	var entry: Dictionary=nodes[id]
	for next: String in entry.children:
		if depth+1<data.path.size() and data.path[depth+1]!=next:continue
		child_y.append(layout_node(next,depth+1))
	var y: float=31.+(ends+.5)*lane_height
	if child_y.is_empty():ends+=1
	else:y=(child_y.front()+child_y.back())*.5
	var rect:=Rect2(Vector2(5.+depth*lane_width,y-lane_height*.5+2.),Vector2(lane_width-19.,lane_height-4.))
	boxes[id]=rect
	var btn:=Button.new()
	btn.name="FaithNode_"+id
	var learned: bool=id in data.path
	var bg:=Color("275545") if learned else Color("4c402b") if choices.has(id) else Color("162b37")
	style_button(btn,selected==id,bg)
	btn.custom_minimum_size.y=0
	btn.pressed.connect(inspect.bind(id))
	btn.tooltip_text="%s · %d\n%s" % [entry.name,entry.cost,entry.description]
	btn.accessibility_name=btn.tooltip_text
	btn.position=rect.position
	btn.size=rect.size
	var text:=Label.new()
	text.text=("✓ " if learned else "✦ " if entry.hero else "")+str(entry.name)
	text.mouse_filter=MOUSE_FILTER_IGNORE
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible=2
	text.clip_text=true
	text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_theme_font_size_override("font_size",12)
	text.add_theme_constant_override("line_spacing",0)
	text.add_theme_color_override("font_color",Ui.GOLD_BRIGHT if selected==id or entry.hero else Ui.TEXT if learned or choices.has(id) else Ui.TEXT_DIM)
	text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	btn.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left=3.
	text.offset_right=-3.
	map.add_child(btn)
	return y

func draw_links() -> void:
	for id: String in boxes:
		var parent: String=nodes[id].parent
		if not boxes.has(parent):continue
		var rect: Rect2=boxes[id]
		var from_rect: Rect2=boxes[parent]
		var a:=Vector2(from_rect.end.x,from_rect.get_center().y)
		var b:=Vector2(rect.position.x,rect.get_center().y)
		var mid: float=(a.x+b.x)*.5
		var active: bool=id in nodes[selected].path
		map.draw_polyline(PackedVector2Array([a,Vector2(mid,a.y),Vector2(mid,b.y),b]),Ui.GOLD_BRIGHT if active else Color("55616a"),2. if active else 1.)

func center() -> void:
	if visible and boxes.has(selected) and graph.visible:
		var p: Vector2=boxes[selected].get_center()
		graph.scroll_horizontal=maxi(0,roundi(p.x-graph.size.x*.5))
		graph.scroll_vertical=maxi(0,roundi(p.y-graph.size.y*.5))

func heading(text: String) -> void:
	var label:=copy(text,Ui.GOLD_BRIGHT,17)
	label.add_theme_font_override("font",Ui.bold())

func copy(text: String, tint:=Ui.TEXT, px:=14) -> Label:
	var label:=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	body.add_child(label)
	return label

func action(text: String, handler: Callable, highlight:=false) -> Button:
	var btn:=Button.new()
	btn.text=text
	btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	style_button(btn,highlight,Color("285247") if highlight else Ui.NAVY_LIGHT)
	btn.pressed.connect(handler)
	body.add_child(btn)
	return btn

func details(keep_scroll:=false) -> void:
	var scroll:=pane.scroll_vertical if keep_scroll else 0
	clear(body)
	stamp=detail_stamp()
	var entry: Dictionary=nodes[selected]
	heading(entry.name)
	copy(tr("%s  ·  %d Faith") % [tr(ERAS[entry.min_age]),entry.cost],Ui.TEXT_DIM,13)
	copy(entry.description)
	if entry.hero:copy(tr("Magic belongs to heroes, not ordinary soldiers."),Ui.GOLD_BRIGHT,13)
	if data.complete:
		copy(tr("Tradition established"),Ui.GOOD)
	elif selected in data.path:
		copy(tr("Already chosen here."),Ui.GOOD)
	elif not choices.has(selected):
		copy(tr("Preview only. Choose %s first.") % nodes[entry.parent].name,Ui.WARN)
	else:
		var option: Dictionary=choices[selected]
		if not option.available:copy(option.reason,Ui.WARN)
		else:
			copy(tr("Choosing this closes the other paths at this fork for this city."),Ui.WARN,13)
			if confirming:
				action(tr("Confirm: %s") % entry.name,commit.bind(selected),true).name="FaithConfirm"
				action(tr("Cancel"),cancel)
			else:
				action(tr("Choose for %s") % city.name,confirm,true).name="FaithChoose"
	if not data.complete and not confirming and (not data.path.is_empty() or not choices.has(selected)):
		body.add_child(HSeparator.new())
		heading(tr("Current choices"))
		for id: String in choices:
			var btn:=action(choices[id].name,inspect.bind(id),selected==id)
			btn.name="Choice_"+id
			btn.tooltip_text=choices[id].description
			if id in Rules.ROOTS:btn.icon=Art.icon(id)
	if data.path.is_empty() and choices.has(selected) and not confirming:
		body.add_child(HSeparator.new())
		heading(tr("One city, one tradition"))
		copy(tr("Compare the four paths above. Select a name to preview later choices."),Ui.TEXT_DIM,13)
		copy(tr("✦  Hero magic ends this path early."),Ui.GOLD_BRIGHT,13)
	if not data.path.is_empty():
		body.add_child(HSeparator.new())
		heading(tr("City benefits"))
		var path: Array[String]=[]
		for id in data.path:path.append(nodes[id].name)
		copy("  ›  ".join(path),Ui.TEXT_DIM,13)
		copy(Rules.bonus_text(city,age),Ui.GOOD)
	body.add_child(HSeparator.new())
	heading(tr("Sources of faith"))
	for pair in [["community","Community"],["homes","Occupied homes"],["festival","Festivals"]]:
		var gain: float=data.breakdown.get(pair[0],0.)
		if gain>0.:copy("%s   +%.2f/min" % [tr(pair[1]),gain],Ui.TEXT_DIM,13)
	if not data.complete and data.points>=data.limit:copy(tr("Storage full. Choose a tradition to spend Faith."),Ui.WARN,13)
	for kind: String in Place.TYPES:
		var def: Dictionary=Economy.DATA.data.buildings[kind]
		var active: bool=data.breakdown[kind]>0
		var title_text: String=tr(def.name)+"   +%.2f/min" % Rules.SOURCES[kind]
		if active:title_text="✓ "+title_text
		var btn:=action(title_text,construct.bind(kind))
		btn.name="Build_"+kind
		btn.icon=Art.icon(kind)
		var era:=Place.TYPES.find(kind)
		var reason: String=tr("Active") if active else tr("Requires: %s") % tr(ERAS[era]) if era>age else hud.host.city_build_error(hud.host.current_build_context(),kind)
		btn.disabled=not reason.is_empty()
		var quote:=preload("res://scripts/build_feedback.gd").cost_line(def.cost)
		btn.tooltip_text=tr(def.service)+"\n"+quote+"\n"+(reason if not reason.is_empty() else tr("Choose a building site"))
		btn.accessibility_name=tr(def.name)+" · "+btn.tooltip_text
		if active:btn.add_theme_color_override("font_disabled_color",Ui.GOOD)
		elif not reason.is_empty():copy(reason,Ui.TEXT_DIM,12)
	pane.set_deferred("scroll_vertical",scroll)

func confirm() -> void:
	confirming=true
	details()

func cancel() -> void:
	confirming=false
	details()

func commit(id: String) -> void:
	if not visible or not confirming or id!=selected or not is_same(city,active_city()):return
	if not Rules.choose(city,int(hud.host.game.ages[0]),id):
		confirming=false
		update_state()
		details()
		return
	reset()
	on_resize()
	center.call_deferred()

func construct(kind: String) -> void:
	if not visible or not is_same(city,active_city()):return
	close_screen()
	hud.dock_menu.choose_building_type(kind)
