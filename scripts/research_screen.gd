extends Control
## The tree is a view of the national research state. It has no simulation
## clock of its own. Only explicit player actions change the active or queued work.
const Catalog=preload("res://scripts/research_catalog.gd")
const Research=Catalog.Rules
const Path=Catalog.Path
const Layout=preload("res://scripts/research_layout.gd")
const GraphView=preload("res://scripts/research_map.gd")
const Era=preload("res://scripts/era_economy.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const DATA=Research.DATA
const GOLD:="f2c779"
const INK:="0b1c28"
const LIGHT:="f8edd3"
const SOFT:="a8c8cc"
var host:Node
var catalog:=Catalog.new()
var age:=0
var branch:=""
var selected:=""
var elements:Dictionary={}
var age_buttons:Array[Button]=[]
var queue_buttons:Array[Button]=[]
var card_buttons:Dictionary={}
var card_states:Dictionary={}
var card_progress:Dictionary={}
var graph:Dictionary={}
var graph_space:=Control.new()
var cards:=GraphView.new()
var scroll:=preload("res://scripts/house_touch_scroll.gd").new()
var tabs:=ScrollContainer.new()
var search:=LineEdit.new()
var filter:=OptionButton.new()
var detail:=RichTextLabel.new()
var heading_font:Font=preload("res://scripts/ui_theme.gd").title_font()
var bold:Font=preload("res://scripts/ui_theme.gd").bold()
var zoom_level:=1.
var update_clock:=0.
var last_state:=""
var graph_locale:=""
var card_values:Dictionary={}
var portrait:=false
var compact:=false
var notice:=""
var choosing:=false
var previous_mouse:=Input.MOUSE_MODE_VISIBLE
var previous_parent:Node
var previous_slot:=0
var route:Array=[]
var last_contents:=""
var focus_goal:=""
var focus_ids:Array=[]
var built:=false
var filter_keys:=["","ready","timeline"]+Catalog.BRANCHES.keys()

static func box(fill:String,edge:String="",width:=1,radius:=5,padding:=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(fill)
	if not edge.is_empty():
		s.border_color=Color(edge)
		s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	return s

func lettering(parent:Control,caption:String,pt:int,colour:String,weight:=false)->Label:
	var label:=Label.new()
	label.text=caption
	label.clip_text=true
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",pt)
	if weight:label.add_theme_font_override("font",bold)
	label.add_theme_color_override("font_color",Color(colour))
	parent.add_child(label)
	return label

func picture(parent:Control,texture:Texture2D=null)->TextureRect:
	var rect:=TextureRect.new()
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.texture=texture
	parent.add_child(rect)
	return rect

func panel(key:String,style:StyleBox)->void:
	var item:=Panel.new()
	item.add_theme_stylebox_override("panel",style)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(item)
	elements[key]=item

## fill keeps its meaning: "d7ad64" is the next step, "77582e" the chosen one, "122631" shut.
func style_button(b:Button,fill:="193745",_edge:="",_colour:=LIGHT,pt:=13)->void:
	b.clip_text=true
	b.expand_icon=true
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",pt)
	var gilt:=fill in ["d7ad64","77582e"]
	b.add_theme_stylebox_override("normal",Ui.button_plate("primary" if fill=="d7ad64" else "pressed" if gilt else "disabled" if fill=="122631" else "normal",8,3))
	b.add_theme_stylebox_override("hover",Ui.button_plate("primary_hover" if gilt else "hover",8,3))
	b.add_theme_stylebox_override("pressed",Ui.button_plate("pressed",8,3))
	b.add_theme_stylebox_override("disabled",Ui.button_plate("disabled",8,3))
	var ink:=Color("2a1805")
	b.add_theme_color_override("font_color",ink if gilt else Color("8fa0aa") if fill=="122631" else Color(LIGHT))
	b.add_theme_color_override("font_hover_color",ink if gilt else Color(LIGHT))
	b.add_theme_color_override("font_focus_color",ink if gilt else Color(LIGHT))
	b.add_theme_color_override("font_pressed_color",ink)
	b.add_theme_color_override("font_disabled_color",Color("82959c"))

## Round place in the queue with the picture of its discovery.
func seat(b:Button)->void:
	for state:Array in [["normal","medal"],["hover","medal_hover"],["pressed","medal_hover"],["disabled","medal"]]:
		b.add_theme_stylebox_override(state[0],Ui.Gilt.make(state[1],32.,3.,0,0))
	b.add_theme_font_override("font",bold)
	var face:=picture(b);face.name="Face"
	b.resized.connect(func():
		var inner:=b.size*.70
		face.position=(b.size-inner)*.5;face.size=inner)

func button(key:String,caption:String,action:Callable)->Button:
	var b:=Button.new()
	b.text=caption
	style_button(b)
	b.pressed.connect(action)
	add_child(b)
	elements[key]=b
	return b

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	visible=false
	# The whole screen is one window: enamel in the great frame, its name on parchment.
	panel("back",box("0a1b29"))
	panel("frame",Ui.window_box(0))
	var sunk:=Ui.field();sunk.ground_tint=Color(.62,.64,.68)
	panel("map",sunk)
	panel("aside",Ui.card())
	elements.crest=Ui.portrait(preload("res://assets/ui/ui-art-v263_cmd_research.webp"),76)
	add_child(elements.crest)
	elements.heading=Ui.banner(tr("Technology tree"),24)
	add_child(elements.heading)
	elements.summary=lettering(self,"",13,LIGHT)
	elements.online=lettering(self,"",12,SOFT)
	elements.online.mouse_filter=Control.MOUSE_FILTER_PASS
	elements.summary.mouse_filter=Control.MOUSE_FILTER_PASS
	var meter:=ProgressBar.new()
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	meter.show_percentage=false
	meter.step=.01
	meter.max_value=1.
	meter.add_theme_stylebox_override("background",Ui.gauge())
	meter.add_theme_stylebox_override("fill",Ui.gauge("gold"))
	add_child(meter)
	elements.meter=meter
	elements.estimate=lettering(self,"",13,GOLD,true)
	elements.estimate.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	elements.queue_hint=lettering(self,tr("DISCOVERY RATE"),11,GOLD,true)
	for i in 5:
		var b:=button("slot"+str(i),"",queue_slot_pressed.bind(i))
		seat(b)
		queue_buttons.append(b)
	button("pause","",toggle_research)
	button("auto","",toggle_auto)
	elements.auto.tooltip_text=tr("When the queue is empty, continue with the recommended topic")
	elements.close=Ui.close_button(close_screen);add_child(elements.close)
	elements.close.tooltip_text=tr("Close technology tree")
	tabs.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	tabs.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(tabs)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	tabs.add_child(row)
	for i in 7:
		var b:=Button.new()
		b.pressed.connect(choose_age.bind(i))
		row.add_child(b)
		age_buttons.append(b)
	add_child(search)
	search.add_theme_constant_override("minimum_character_width",2)
	search.clear_button_enabled=true
	search.placeholder_text=tr("Find a technology, building or good")
	search.add_theme_font_size_override("font_size",13)
	search.text_changed.connect(query_changed)
	add_child(filter)
	for key:String in filter_keys:
		filter.add_item(tr("All branches") if key.is_empty() else tr("Ready now") if key=="ready" else tr("All eras") if key=="timeline" else tr(Catalog.BRANCHES[key]))
	for rank in range(1,6):
		filter_keys.append("rank"+str(rank))
		filter.add_item(tr("Importance %d/5")%rank)
	filter.fit_to_longest_item=false
	filter.clip_text=true
	filter.add_theme_font_size_override("font_size",13)
	filter.item_selected.connect(branch_changed)
	elements.count=lettering(self,"",12,SOFT)
	button("focus",tr("Path"),toggle_focus).tooltip_text=tr("Show this topic with the steps needed to reach it.")
	for sign_:Array in [["minus",tr("Zoom out"),-.1],["plus",tr("Zoom in"),.1]]:
		elements[sign_[0]]=Ui.round_button(sign_[0],sign_[1],zoom.bind(sign_[2]),0.);add_child(elements[sign_[0]])
	scroll.follow_focus=true
	scroll.get_h_scroll_bar().value_changed.connect(func(_value:float):cards.queue_redraw())
	add_child(scroll)
	graph_space.mouse_filter=Control.MOUSE_FILTER_PASS
	scroll.add_child(graph_space)
	graph_space.add_child(cards)
	cards.mouse_filter=Control.MOUSE_FILTER_PASS
	elements.empty=lettering(self,tr("No results. Try another branch or search term."),14,SOFT)
	elements.empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	elements.empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	elements.art=Ui.portrait(preload("res://assets/ui/ui-art-v263_cmd_research.webp"),110)
	add_child(elements.art)
	elements.kind=lettering(self,"",11,GOLD,true)
	elements.title=lettering(self,"",19,GOLD)
	elements.title.add_theme_font_override("font",heading_font)
	elements.title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	elements.title.max_lines_visible=2
	elements.state=lettering(self,"",13,SOFT)
	elements.state.mouse_filter=Control.MOUSE_FILTER_PASS
	detail.bbcode_enabled=true
	detail.selection_enabled=true
	detail.add_theme_color_override("default_color",Color(LIGHT))
	detail.add_theme_font_size_override("normal_font_size",14)
	detail.add_theme_font_size_override("bold_font_size",14)
	detail.add_theme_font_override("bold_font",bold)
	detail.add_theme_constant_override("line_separation",3)
	detail.meta_clicked.connect(func(id):select_technology(str(id)))
	add_child(detail)
	button("start",tr("Research"),start_selected)
	button("queue",tr("Queue"),queue_selected)
	button("route","",enqueue_route)
	style_button(elements.route,"d7ad64","ffda84","15212b")
	built=true
	resized.connect(func():
		layout()
		if visible:scroll_to_selection.call_deferred())
	layout()


func place(node:Control,x:float,y:float,w:float,h:float)->void:
	if node is Label:node.update_minimum_size()
	node.position=Vector2(roundf(x),roundf(y))
	node.size=Vector2(maxf(1,roundf(w)),maxf(1,roundf(h)))

func layout()->void:
	if not built:return
	var w:=size.x
	var h:=size.y
	portrait=w<660 and h>w*.85
	compact=h<570 or w<825 or portrait
	var rim:=6. if compact else 16.
	var gutter:=6. if compact else 14.
	var left:=rim+gutter
	var right:=w-left
	var span:=right-left
	var top:=left
	var edge:StyleBox=elements.frame.get_theme_stylebox("panel")
	edge.size=.5 if compact else 1.;edge.out=0.;edge.ground_in=3. if compact else 7.
	place(elements.frame,0,0,w,h)
	place(elements.back,0,0,w,h)
	var q:=34. if compact else 56.
	var qx:=left if portrait else right-5*(q+5)-q-187.
	var qy:=top+(40. if portrait else 0.)
	elements.crest.visible=not compact
	if not compact:place(elements.crest,left+2,top-8,76,76)
	var tx:=left+(0. if compact else 88.)
	var tw:float=(right-q-6 if portrait else qx-10)-tx
	# With room for it the name of the window hangs in the middle of the upper edge.
	var band:float=elements.heading.custom_minimum_size.x
	var room:=qx-(tx+360.)
	elements.heading.visible=not compact and room>band+20.
	if elements.heading.visible:
		var hx:=clampf((w-band)*.5,tx+370.,qx-band-10.)
		place(elements.heading,hx,5,band,elements.heading.custom_minimum_size.y);tw=hx-tx-12.
	place(elements.summary,tx,top+(4 if compact else 10),tw,24)
	elements.summary.add_theme_font_size_override("font_size",12 if compact else 17)
	elements.online.visible=not compact and w>=1090 and (not elements.heading.visible or qx-170.>elements.heading.position.x+band)
	elements.queue_hint.visible=elements.online.visible
	if elements.online.visible:
		place(elements.queue_hint,qx-163,top+8,153,19)
		place(elements.online,qx-163,top+27,153,24)
		if not elements.heading.visible:elements.summary.size.x-=165
	place(elements.meter,tx,top+40,minf(elements.summary.size.x,440.),12)
	elements.meter.visible=not compact and usable() and host.game.research[0].active!=null
	var slot:=minf(q,floorf((span-202.)/5.)) if portrait else q
	for i in 5:place(queue_buttons[i],qx+i*(slot+5.),qy,slot,slot)
	place(elements.pause,qx+5*(slot+5),qy,80,q)
	var auto_x:=qx+5*(slot+5)+85
	elements.auto.visible=true
	place(elements.auto,auto_x,qy,92,q)
	place(elements.close,right-q,top,q,q)
	var ty:=qy+q+(4 if compact else 13)
	var th:=32. if compact else 38.
	place(tabs,left,ty,span,th)
	style_tabs(span,th)
	var y:=ty+th+gutter
	var below:=h-left-y
	var sw:=span if portrait else clampf(span*.316,237.,408.)
	var mw:=span if portrait else span-sw-gutter
	var mh:=floorf(below*.51) if portrait else below
	var sx:=left if portrait else left+mw+gutter
	var sy:float=y+mh+gutter if portrait else y
	var sh:=h-left-sy
	var toolbar:=33. if compact else 38.
	var badge:=sw>330 and not compact
	var focus_w:=88. if mw>585 else 45. if mw<320 else 58.
	var picker:=minf(minf(188.,floorf(mw*.34)),mw-88-focus_w-66)
	var field:=minf(360.,mw-picker-88-focus_w)
	filter.add_theme_font_size_override("font_size",11 if picker<132. else 13)
	search.placeholder_text=tr("Search") if field<222. else tr("Find a technology, building or good")
	place(search,left,y,field,toolbar)
	place(filter,left+field+6,y,picker,toolbar)
	elements.count.visible=mw-field-picker-focus_w>219.
	place(elements.focus,left+mw-76-focus_w,y,focus_w,toolbar)
	elements.focus.add_theme_font_size_override("font_size",12 if compact else 13)
	place(elements.count,left+field+picker+20,y,mw-field-picker-98-focus_w,toolbar)
	place(elements.minus,left+mw-70,y,32,toolbar)
	place(elements.plus,left+mw-34,y,34,toolbar)
	var map_y:=y+toolbar+gutter
	place(elements.map,left,map_y,mw,mh-toolbar-gutter)
	place(scroll,left+1,map_y+1,mw-2,mh-toolbar-gutter-2)
	place(elements.empty,left+10,map_y+3,mw-20,mh-toolbar-gutter-6)
	place(elements.aside,sx,sy,sw,sh)
	var gap:=8. if compact else 15.
	var art_size:=59. if compact else 112. if badge else 84.
	place(elements.art,sx+gap,sy+gap,art_size,art_size)
	fit_portrait(elements.art,art_size)
	var ax:=sx+2*gap+art_size
	var aw:=sw-3*gap-art_size
	elements.kind.visible=not compact
	place(elements.kind,ax,sy+gap,aw,19)
	var title_size:=14 if compact else 18 if badge else 15
	elements.title.add_theme_font_size_override("font_size",title_size)
	elements.title.add_theme_constant_override("line_spacing",0)
	place(elements.title,ax,sy+gap+(0 if compact else 20),aw,38 if compact else art_size-40)
	elements.state.add_theme_font_size_override("font_size",11 if compact else 12)
	place(elements.state,ax,sy+gap+art_size-19,aw,19)
	place(elements.estimate,ax,sy+gap,aw,19)
	var action_h:=34. if compact else 41.
	var x:=sx+gap
	var width:=sw-2*gap
	var action_y:=h-left-gap-action_h
	place(elements.route,x,action_y,width,action_h)
	place(elements.start,x,action_y,width,action_h)
	place(elements.queue,x,action_y,width,action_h)
	for b:Button in [elements.start,elements.queue,elements.route]:
		b.add_theme_font_size_override("font_size",11 if compact else 14)
	var content_y:=sy+art_size+2*gap
	place(detail,x,content_y,width,action_y-content_y-gap)
	for font:String in ["normal_font_size","bold_font_size"]:detail.add_theme_font_size_override(font,12 if compact else 14)
	if visible and usable():refresh()

func fit_portrait(node:Control,size_:float)->void:
	var inner:=size_*.79
	node.custom_minimum_size=Vector2.ONE*size_;node.size=node.custom_minimum_size
	for child:Control in node.get_children():
		if child.name=="Ring":child.size=Vector2.ONE*size_
		else:child.position=Vector2.ONE*(size_-inner)*.5;child.size=Vector2.ONE*inner

func show_portrait(node:Control,texture:Texture2D)->void:
	var face:TextureRect=node.get_node("Painting")
	if texture==null:face.texture=null;return
	var cut:=Ui.square(texture)
	if face.has_meta("shown") and face.get_meta("shown")==texture:return
	face.set_meta("shown",texture);face.texture=cut;face.material=Ui.round_material(cut)

func style_tabs(span:float,th:float)->void:
	var tab_width:=floorf((span-24)/7.)
	for i in 7:
		var b:=age_buttons[i]
		var mini_tabs:=tab_width<105.
		b.custom_minimum_size=Vector2(tab_width,th)
		b.text=["I","II","III","IV","V","VI","VII"][i] if mini_tabs else tr(Catalog.AGE_NAMES[i])
		b.tooltip_text=tr(Catalog.AGE_NAMES[i])+(" · "+tr("Preview only") if i>Research.MAX_AGE else "")
		style_button(b,"77582e" if i==age else "153445" if i<=Research.MAX_AGE else "122631",GOLD if i==age else "3b535e",LIGHT if i<=Research.MAX_AGE or i==age else "8aa2ac",12 if tab_width<133 else 14)

func usable()->bool:
	return is_instance_valid(host) and not host.game.get("research",[]).is_empty()

func open_screen()->void:
	if visible or not usable():return
	focus_goal=""
	age=clampi(int(host.game.ages[0]),0,6)
	branch=""
	search.clear()
	filter.select(0)
	selected=""
	scroll.scroll_vertical=0
	scroll.scroll_horizontal=0
	notice=""
	zoom_level=.76 if size.x<400 and size.y<740 else .83 if size.x<900 else 1.
	visible=true
	layout()
	scroll_to_selection.call_deferred()

func ask_next(completed:String,suggestion:String,walker:Node=null)->void:
	if choosing or not usable():return
	choosing=true
	if is_instance_valid(walker) and walker.active:
		if is_instance_valid(walker.hero) and walker.hero.live:walker.hero.reset_input()
		previous_mouse=Input.mouse_mode
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		previous_parent=get_parent()
		previous_slot=get_index()
		reparent(walker.overlay,false)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if visible:hide()
	open_screen()
	if not suggestion.is_empty():
		age=int(DATA.data.techs[suggestion].age)
		selected=suggestion
	notice=tr("Completed %s. Choose your next discovery.")%Catalog.title(completed)
	refresh()
	scroll_to_selection.call_deferred()

func close_screen()->void:
	if choosing:
		choosing=false
		if is_instance_valid(previous_parent):
			reparent(previous_parent,false)
			previous_parent.move_child(self,previous_slot)
			previous_parent=null
			Input.mouse_mode=previous_mouse
		if host.simulation_paused:host.toggle_simulation_pause()
	visible=false
	search.release_focus()

func _unhandled_key_input(event:InputEvent)->void:
	if visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		if not search.text.is_empty():
			search.clear()
			query_changed("")
		else:close_screen()
		get_viewport().set_input_as_handled()

func toggle_focus()->void:
	if selected.is_empty():return
	if not focus_goal.is_empty():
		focus_goal=""
		age=int(DATA.data.techs[selected].age)
		branch=""
		filter.select(0)
		search.clear()
	else:
		focus_goal=selected
		focus_ids=route.duplicate()
		if focus_goal not in focus_ids:focus_ids.append(focus_goal)
		var t:Dictionary=DATA.data.techs[selected]
		for key:String in Path.parents(selected)+t.get("oneOf",[]):
			if key not in focus_ids:focus_ids.append(key)
		if focus_ids.size()==1:focus_ids.append_array(catalog.children[selected])
		branch=""
		filter.select(0)
		search.clear()
	notice=""
	layout()
	scroll_to_selection.call_deferred()

func choose_age(index:int)->void:
	if branch=="timeline" and search.text.is_empty():
		for band:Dictionary in graph.bands:
			if band.age!=index:continue
			select_technology(DATA.data.era_ids[index] if index>0 else str(graph.ids[0]))
			scroll.scroll_horizontal=maxi(0,roundi((band.start-Layout.MARGIN_X)*zoom_level))
			return
	focus_goal=""
	age=index
	branch=""
	search.clear()
	filter.select(0)
	selected=""
	notice=""
	layout()
	scroll.scroll_vertical=0
	scroll.scroll_horizontal=0

func query_changed(_value:String)->void:
	focus_goal=""
	notice=""
	refresh()
	scroll.scroll_vertical=0
	scroll.scroll_horizontal=0
	scroll_to_selection.call_deferred()

func branch_changed(index:int)->void:
	branch=filter_keys[index]
	query_changed(search.text)

# Catch the wheel before a card or ScrollContainer consumes it. Outside
# the map the mouse wheel must still scroll the detail panel normally.
func _input(event:InputEvent)->void:
	if not visible or not event is InputEventMouseButton or not event.pressed:return
	if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return
	if not scroll.get_global_rect().has_point(event.position):return
	var direction:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
	if event.ctrl_pressed:
		zoom(-.1*direction)
	elif event.shift_pressed and scroll.get_v_scroll_bar().max_value>scroll.size.y:
		scroll.scroll_vertical+=direction*roundi(Layout.NODE_H*zoom_level*.5)
	elif scroll.get_h_scroll_bar().max_value>scroll.size.x:
		var amount:=absf(event.factor) if not is_zero_approx(event.factor) else 1.
		var step:=maxi(1,roundi((Layout.NODE_W+Layout.COL_GAP)*zoom_level*.52*amount))
		scroll.scroll_horizontal+=direction*step
	else:return
	get_viewport().set_input_as_handled()

func zoom(delta:float)->void:
	zoom_level=clampf(zoom_level+delta,.66,1.3)
	refresh()
	scroll_to_selection.call_deferred()


func stamp(r:Dictionary)->String:
	return str([r.known,r.active,r.queue,r.paused,r.get("autoContinue",false),host.city_created,host.game.ages[0],host.game.get("tempo","normal"),TranslationServer.get_locale()])

func refresh()->void:
	if not visible or not usable():return
	var r:Dictionary=host.game.research[0]
	last_state=stamp(r)
	var ids:=catalog.filter_ids(age,branch,search.text,r) if focus_goal.is_empty() else focus_ids
	elements.focus.disabled=ids.is_empty()
	elements.focus.text=(tr("Steps") if elements.focus.size.x<80. else tr("Path")) if focus_goal.is_empty() else tr("Back")
	style_button(elements.focus,"193745" if focus_goal.is_empty() else "77582e",GOLD if not focus_goal.is_empty() else "556659",LIGHT,12 if compact else 13)
	if selected not in ids:
		selected=""
		for key:String in ids:
			if key==r.active:
				selected=key
				break
			if selected.is_empty() and Research.tech_block(r,key).is_empty():selected=key
		if selected.is_empty() and not ids.is_empty():selected=ids[0]
	var fit:float=(scroll.size.y-18)/zoom_level
	var rows:=clampi(floori((fit-Layout.TOP_GAP-Layout.BOTTOM_GAP+Layout.ROW_GAP)/(Layout.NODE_H+Layout.ROW_GAP)),1,7)
	# Queue changes or a completed discovery change the styles, but
	# usually keep the same hundreds of cards, rows and connections.
	var reuse:bool=graph.get("rows",0)==rows and graph.get("ids",[])==ids and graph_locale==TranslationServer.get_locale()
	if not reuse:
		graph=Layout.layout(DATA.data.techs,ids,Catalog.AGE_NAMES,DATA.data.era_ids,rows)
		graph_locale=TranslationServer.get_locale()
	cards.graph=graph
	cards.completed_by_age.clear()
	for band:Dictionary in graph.bands:
		cards.completed_by_age[band.age]=Research.age_count(r.known,band.age)
	cards.custom_minimum_size=Vector2(graph.width,graph.height)
	cards.size=cards.custom_minimum_size
	cards.scale=Vector2.ONE*zoom_level
	graph_space.custom_minimum_size=cards.size*zoom_level
	graph_space.size=graph_space.custom_minimum_size
	# Recompute the container minimum even when replacing a scrolled age
	# with the timeline and jumping to another age within the same frame.
	scroll.update_minimum_size()
	scroll.queue_sort()
	cards.viewport_scroll=scroll
	cards.position=Vector2(maxf(0.,(scroll.size.x-16.-graph_space.size.x)*.5),maxf(0.,(scroll.size.y-16.-graph_space.size.y)*.5))
	card_values.clear()
	if not reuse:
		for b:Node in cards.get_children():
			cards.remove_child(b)
			b.queue_free()
		card_buttons.clear()
		card_states.clear()
		card_progress.clear()
		for id:String in ids:add_card(id)
	elements.empty.visible=ids.is_empty()
	var done:=0
	for id:String in ids:
		if id in r.known:done+=1
	elements.count.text=tr("%d/%d done  ·  Zoom %d%%")%[done,ids.size(),roundi(zoom_level*100)]
	elements.pause.text=tr("Resume") if r.paused else tr("Pause")
	elements.auto.text=tr("Auto: on") if r.get("autoContinue",false) else tr("Auto: off")
	elements.pause.disabled=r.active==null and r.queue.is_empty() and not r.paused
	var jobs:Array=[r.active]+r.queue
	for i in 5:
		var b:=queue_buttons[i]
		var key:=str(jobs[i]) if i<jobs.size() and jobs[i]!=null else ""
		var face:TextureRect=b.get_node("Face");face.texture=Ui.square(Catalog.art(key)) if not key.is_empty() else null
		face.material=Ui.round_material(face.texture) if face.texture!=null else null
		b.text=str(i) if key.is_empty() and i>0 else "+" if key.is_empty() else ""
		b.disabled=key.is_empty()
		var help:=tr("Current research") if i==0 else tr("Remove from queue and drop any dependent steps")
		b.tooltip_text=Catalog.title(key)+" · "+help if not key.is_empty() else tr("Free research slot")
		b.accessibility_name=b.tooltip_text
		b.add_theme_stylebox_override("normal",Ui.Gilt.make("medal_on" if i==0 and not key.is_empty() else "medal",32.,3.,0,0))
	refresh_selection()
	update_live(r)

# Draw the five markers directly to avoid five extra controls per card.
const BRANCH_INKS:={"era":"e6b353","learning":"8bbdef","industry":"d49164","cloth":"db91ab","trade":"66c6be","security":"ca796d","town":"c7ad79","food":"99bf73"}

static func draw_importance(button:Button,center:float,rank:int,branch:String)->void:
	var ink:=Color(BRANCH_INKS[branch])
	var c:=Vector2(center,33.)
	var radius:=minf(center-5.,29.)
	button.draw_circle(c,radius,Color("091b27"),true,-1.,true)
	var outer:=radius*1.24
	button.draw_texture_rect(Ui.Gilt.kit("ring"),Rect2(c-Vector2.ONE*outer,Vector2.ONE*outer*2.),false)
	button.draw_arc(c,outer*.94,PI*.18,PI*.82,18,ink,2.2,true)
	for slot in 5:
		var p:=Vector2(center+(slot-2)*10.,71.)
		var shape:=PackedVector2Array([p+Vector2(-3.5,0),p+Vector2(0,-3.5),p+Vector2(3.5,0),p+Vector2(0,3.5)])
		button.draw_colored_polygon(shape,Color(GOLD) if slot<rank else Color("506572"))

# Share the portrait mask even when browsing all seven ages.
var portrait_mask:ShaderMaterial
func seal_mask()->ShaderMaterial:
	if portrait_mask==null:
		var shader:=Shader.new()
		shader.code="shader_type canvas_item; void fragment(){ COLOR.a *= 1.0 - smoothstep(.47, .5, distance(UV,vec2(.5))); }"
		portrait_mask=ShaderMaterial.new()
		portrait_mask.shader=shader
	return portrait_mask

func add_card(id:String)->void:
	var at:Dictionary=graph.positions[id]
	var b:=Button.new()
	b.pressed.connect(select_technology.bind(id))
	b.tooltip_text=Catalog.title(id)
	b.accessibility_name=b.tooltip_text
	cards.add_child(b)
	card_buttons[id]=b
	place(b,at.x,at.y,Layout.NODE_W,Layout.NODE_H)
	# Long translated compounds need a little more room than the
	# usual caption. Avoid breaking the last letter onto its own line.
	var left:=80.
	var pt:=12
	var full:=b.tooltip_text
	for word:String in full.split(" "):
		if bold.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>119:
			left=65.
			pt=11
			break
	if bold.get_multiline_string_size(full,HORIZONTAL_ALIGNMENT_LEFT,199.-left,pt).y>51.:
		left=65.
		pt=11
	var art:=picture(b,Catalog.art(id))
	art.material=Ui.round_material(art.texture) if art.texture is AtlasTexture else seal_mask()
	var icon_size:=minf(left-15.,54.)*.96
	place(art,(left-icon_size)*.5,33.-icon_size*.5,icon_size,icon_size)
	b.draw.connect(draw_importance.bind(b,left*.5,int(DATA.data.techs[id].importance),str(DATA.data.techs[id].branch)))
	b.accessibility_name=full+" · "+Catalog.importance(id)
	var title:=lettering(b,full,pt,LIGHT,true)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible=3
	title.add_theme_constant_override("line_spacing",-1)
	place(title,left,5,199.-left,51)
	var state:=lettering(b,"",11,SOFT)
	place(state,left,57,199.-left,21)
	card_states[id]=state
	var bar:=ProgressBar.new()
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.show_percentage=false
	bar.step=.01
	bar.add_theme_stylebox_override("background",Ui.gauge())
	bar.add_theme_stylebox_override("fill",Ui.gauge("gold"))
	b.add_child(bar)
	place(bar,left,78,196.-left,7)
	card_progress[id]=bar

func select_technology(id:String)->void:
	if not DATA.data.techs.has(id) or not usable():return
	selected=id
	notice=""
	if not card_buttons.has(id):
		focus_goal=""
		age=int(DATA.data.techs[id].age)
		branch=""
		filter.select(0)
		search.clear()
		layout()
	else:
		refresh_selection()
		update_live(host.game.research[0])
	scroll_to_selection.call_deferred()

func scroll_to_selection()->void:
	# The scroll bars still have the previous graph's limits until the
	# container has sorted its children, especially on an all-age path.
	if not is_inside_tree():return
	await get_tree().process_frame
	if not visible or not card_buttons.has(selected):return
	var b:Button=card_buttons[selected]
	var p:=cards.position+b.position*zoom_level
	var end:=p+b.size*zoom_level
	if scroll.scroll_vertical>p.y or end.y+12>scroll.scroll_vertical+scroll.size.y:
		scroll.scroll_vertical=maxi(0,roundi((p.y+end.y-scroll.size.y)*.5))
	if scroll.scroll_horizontal>p.x or end.x+12>scroll.scroll_horizontal+scroll.size.x:
		scroll.scroll_horizontal=maxi(0,roundi((p.x+end.x-scroll.size.x)*.5))

func status(id:String,r:Dictionary)->String:
	if id in r.known:return tr("Completed")
	if id==r.active:return tr("Paused") if r.paused else tr("Researching")
	if id in r.queue:return tr("Queued #%d")%(r.queue.find(id)+1)
	if int(DATA.data.techs[id].age)>Research.MAX_AGE:return tr("Preview only")
	if not Research.tech_block(r,id).is_empty():return tr("Prerequisites")
	return tr("Ready")

## Known discoveries lie on green enamel, open ones on blue, shut ones on dark ground.
static var looks:={}
static func card_look(state:String,lit:bool)->StyleBox:
	var key:=state+str(lit)
	if not looks.has(key):
		var made:=Ui.card("lit" if lit else "normal",0,0)
		made.ground_tint={"known":Color(1.15,1.72,1.18),"active":Color(3.1,2.0,1.15),"ready":Color(1.55,1.62,1.62),"shut":Color(.80,.80,.82)}[state]
		if not lit:made.tint={"known":Color(.86,1.,.80),"active":Color(1.3,1.2,1.),"ready":Color.WHITE,"shut":Color(.55,.56,.6)}[state]
		looks[key]=made
	return looks[key]

func refresh_selection()->void:
	var r:Dictionary=host.game.research[0]
	cards.selected=selected
	cards.highlighted.clear()
	route=Path.route(host.game,0,selected) if not selected.is_empty() else []
	# Only trace prerequisites. Extra choices for breadth are suggestions.
	for i in range(route.size()-1,-1,-1):
		var key:String=route[i]
		if key!=selected and not cards.highlighted.has(key):continue
		cards.highlighted[key]=true
		for parent:String in Path.parents(key)+DATA.data.techs[key].get("oneOf",[]):
			if parent in route:cards.highlighted[parent]=true
	cards.queue_redraw()
	for id:String in card_buttons:
		var known:bool=id in r.known
		var active:bool=id==r.active
		var ready:=Research.tech_block(r,id).is_empty()
		var done_or_ready:bool=known or ready or active
		var ink:="known" if known else "active" if active else "ready" if ready else "shut"
		var b:Button=card_buttons[id]
		var chosen:=id==selected
		var lit:bool=chosen or cards.highlighted.has(id)
		b.add_theme_stylebox_override("normal",card_look(ink,lit))
		b.add_theme_stylebox_override("hover",card_look("active",true))
		b.add_theme_stylebox_override("pressed",card_look("active",true))
		b.get_child(0).modulate=Color.WHITE if done_or_ready or chosen else Color("98abb9")
		card_states[id].add_theme_color_override("font_color",Color(GOLD if chosen or active or id in r.queue else "84ddae" if known else SOFT))
	for field:String in ["art","title","kind","state","start","queue","route"]:elements[field].visible=not selected.is_empty() and (field!="kind" or not compact)
	detail.scroll_to_line(0)
	if selected.is_empty():
		last_contents=""
		detail.clear()
		return
	var t:Dictionary=DATA.data.techs[selected]
	# Searching and following a path can both cross age boundaries.
	if age!=int(t.age):
		age=int(t.age)
		style_tabs(tabs.size.x,tabs.size.y)
	elements.title.text=Catalog.title(selected)
	elements.title.tooltip_text=elements.title.text
	show_portrait(elements.art,Catalog.art(selected))
	elements.kind.text=tr(Catalog.BRANCHES[t.branch]).to_upper()
	elements.kind.add_theme_color_override("font_color",Color(BRANCH_INKS[t.branch]))
	var unavailable:bool=not host.city_created or selected==r.active or selected in r.known
	elements.start.disabled=unavailable or not Research.tech_block(r,selected).is_empty()
	elements.start.text=tr("Switch") if r.active!=null and selected!=r.active else tr("Research")
	elements.start.tooltip_text=tr("Keep earned points. Switching removes queued topics whose requirements no longer hold.")
	elements.queue.disabled=unavailable or selected in r.queue or r.queue.size()>=4 or not Research.tech_block(Research.projected_state(r,Path.projected(r)),selected).is_empty()
	set_actions(r,unavailable)
	refresh_detail(r)


# Present just the decisions that differ here. Enqueuing the first
# available topic in an empty queue is identical to starting it.
func set_actions(r:Dictionary,unavailable:bool)->void:
	var start:Button=elements.start
	var queue:Button=elements.queue
	var plan:Button=elements.route
	var can_queue:bool=not queue.disabled and (r.active!=null or r.paused or not r.queue.is_empty())
	var fill:=mini(Path.slots(r),route.size())
	plan.disabled=unavailable or fill==0 or route.size()<=1
	plan.visible=start.disabled and not can_queue
	queue.visible=can_queue
	start.visible=not start.disabled
	var width:float=plan.size.x
	var bw:=floorf((width-6)*.5) if start.visible and can_queue else width
	start.size.x=bw
	queue.size.x=bw
	queue.position.x=plan.position.x+width-bw
	queue.text=tr("Add") if bw<120. else tr("Queue")
	var primary:Button=plan if plan.visible else queue if can_queue else start
	for b:Button in [plan,start,queue]:
		if b==primary:style_button(b,"d7ad64","ffda84","15212b",12 if compact else 14)
		else:style_button(b,"193745","556659",LIGHT,12 if compact else 14)
	if not plan.disabled:
		plan.text=tr("Plan next %d steps")%fill if fill>1 else tr("Plan next step")
	elif not route.is_empty() and Path.slots(r)==0:plan.text=tr("Queue full")
	elif not host.city_created:plan.text=tr("Found a city first")
	else:plan.text=status(selected,r)
	plan.tooltip_text=tr("Fill free research slots with prerequisites, in order.") if not plan.disabled else ""


func link(id:String,r:Dictionary)->String:
	var colour:="82d9af" if id in r.known else GOLD if id==r.active or id in r.queue else "a0d4ef"
	return "[url=%s][color=#%s]%s%s[/color][/url]"%[id,colour,"✓ " if id in r.known else "",Catalog.title(id)]

func block(label:String,values:Array,separator:="\n")->String:
	if values.is_empty():return ""
	return "[color=#e8bc78][b]"+label+"[/b][/color]\n"+separator.join(values)+"\n\n"

func portrait_marker(kind:String)->String:
	return "\u001f"+kind+"\u001f  "

func market_detail()->String:
	if catalog.market_goods[selected].is_empty():return ""
	var goods:=[]
	for key:String in catalog.market_goods[selected]:goods.append(Catalog.good(key))
	var lines:=[]
	for product:String in catalog.recipes[selected]:lines.append(Catalog.recipe_line(product))
	return block(tr("Market goods from this age"),goods," · ")+block(tr("Processing"),lines)+tr("Local supply depends on climate, staffed workplaces and trade.")+"\n\n"

func point_lines(r:Dictionary)->Array:
	var lines:=[tr("Each resident contributes 0.5 points per minute.")]
	var national:=Research.knowledge_multiplier(r.known)
	if national>1.:lines.append(tr("National discoveries ×%s")%String.num(national,2))
	for town:Dictionary in host.game.cities:
		if int(town.team)!=0 or town.get("districtOf")!=null:continue
		var info:=Research.city_science(town,r.known)
		var factors:=PackedStringArray([Research.point_text(info.population), Research.point_text(Research.POINTS_PER_RESIDENT)])
		var buildings:=PackedStringArray()
		for source:Dictionary in info.sources:
			var factor:=Research.point_text(source.factor)
			buildings.append(Catalog.name_of(source.kind)+" ×"+factor)
			factors.append(factor)
		if national>1.:factors.append(Research.point_text(national))
		var city_name:=str(town.get("name",tr("City"))).replace("\u001f","")
		lines.append("%s · %s = %.1f"%[city_name," × ".join(factors),info.total])
		if not buildings.is_empty():lines.append("   "+" · ".join(buildings))
	return lines

func refresh_detail(r:Dictionary)->void:
	var t:Dictionary=DATA.data.techs[selected]
	var contents:=""
	if not notice.is_empty():contents+=notice+"\n\n"
	if int(t.age)>Research.MAX_AGE:contents+=tr("This era is available for preview only.")+"\n\n"
	var merchandise:=market_detail()
	var query:=search.text.strip_edges().to_lower()
	if not query.is_empty() and merchandise.to_lower().contains(query):
		contents+=merchandise
		merchandise=""
	contents+="[color=#e8bc78]"+Catalog.importance(selected)+"[/color]\n"
	contents+="[color=#aec8ca]"+Catalog.price_breakdown(t,host.game)+"[/color]\n\n"
	var notes:=catalog.effects(selected,host.game.get("strategyPacingV125",false))
	contents+=block(tr("Effects"),notes)
	if route.size()>1:
		var step:=link(route[0],r)+"  ·  "+tr("%d steps")%route.size()
		var rate:=Research.science_rate(host.game,0)
		if rate>0.:
			step+="\n"+tr("Path at current rate · %s")%research_clock(60.*Path.remaining(host.game,r,route)/rate)
		contents+=block(tr("Next step"),[step])
	var goal_age:=int(t.age)-int(selected in DATA.data.era_ids)
	var target:=int(DATA.data.ageGoals[goal_age])
	var done:=Research.age_count(r.known,goal_age)
	var goal:=[tr("Discoveries in %s · %d/%d")%[tr(Catalog.AGE_NAMES[goal_age]),done,target]]
	if done>=target or (selected in DATA.data.era_ids and selected in r.known):goal.append(tr("Age goal reached"))
	elif selected in r.get("legacyGates",[]):goal.append(tr("Previous research plan retained"))
	else:
		goal.append(tr("Choose any %d discoveries from this age. The transition itself does not count.")%target)
		if selected in DATA.data.era_ids:goal.append(tr("The path suggests one possible selection. You can choose other topics."))
	if selected in DATA.data.era_ids:contents+=block(tr("Age goal"),goal)
	var costs:=[]
	if Era.DATA.data.era_materials.has(selected):
		var missing:=Era.age_deficit(host.game,0,selected) if selected not in r.known else {}
		for key:String in Era.DATA.data.era_materials[selected]:
			var resource:=tr("Food equivalent") if key=="bread" else Catalog.good(key)
			var line:="%s  %s"%[resource,String.num(Era.DATA.data.era_materials[selected][key],1)]
			if missing.has(key):line+="  [color=#ffad85]"+tr("%.1f short")%(ceilf(float(missing[key])*10.)/10.)+"[/color]"
			costs.append(line)
		contents+=block(tr("Era payment"),costs)
		if not missing.is_empty():
			var hints:=[]
			if missing.has("stone"):hints.append(tr("Check quarry workers and the route to a stone deposit."))
			if missing.has("wood") or missing.has("plank"):hints.append(tr("Staff a lumber camp and supply your sawmill with logs."))
			if missing.has("bread"):hints.append(tr("Other edible stocks also count. Keep a reserve for meals."))
			hints.append(tr("Buy from local families or order supplies from a trading partner. All your cities contribute."))
			contents+=block(tr("Finding supplies"),hints)
	var required:=[]
	for id:String in Path.parents(selected):required.append(link(id,r))
	contents+=block(tr("Needs all"),required,"  ·  ")
	var optional:=[]
	for id:String in t.get("oneOf",[]):optional.append(link(id,r))
	contents+=block(tr("Needs one"),optional,"  /  ")
	if selected=="stone_tools":
		var initial:=[]
		for kind:String in catalog.initial:initial.append(portrait_marker(kind)+catalog.building_line(kind,selected,host.game))
		contents+=block(tr("Available from the start"),initial)
	var buildings:=[]
	for kind:String in catalog.buildings[selected]:
		var description:=catalog.building_line(kind,selected,host.game)
		var entry:=portrait_marker(kind)+description
		if not query.is_empty() and description.to_lower().contains(query):buildings.push_front(entry)
		else:buildings.append(entry)
	contents+=block(tr("Buildings"),buildings)
	if t.branch=="learning":
		var lines:=point_lines(r)
		lines.append(tr("Only the strongest building of each kind of education counts in a city."))
		contents+=block(tr("Discovery points per minute"),lines.map(func(line):return line.replace("[","[lb]")))
	var improved:=[]
	for kind:String in Catalog.affected(selected):
		var item:=portrait_marker(kind)+Catalog.name_of(kind)
		var age_id:=int(Catalog.Build.data.age[kind])
		var access:String=DATA.data.build_tech.get(kind,"")
		if access.is_empty():access=DATA.data.era_ids[age_id]
		if not access.is_empty() and access!=selected:item+="  ·  "+link(access,r)
		improved.append(item)
	contents+=block(tr("Benefits these buildings"),improved)
	var units:=[]
	for kind:String in catalog.units[selected]:
		units.append(catalog.unit_line(kind,selected))
	contents+=block(tr("Units"),units)
	var discovery:=catalog.boost(selected,r)
	if not discovery.is_empty():contents+=block(tr("Research boost · 35%"),[discovery])
	if route.size()>1:
		var plan:=[]
		for id:String in route.slice(0,5):plan.append(link(id,r))
		if route.size()>5:plan.append(tr("%d more steps")%(route.size()-5))
		contents+=block(tr("Path · %.1f points left")%Path.remaining(host.game,r,route),plan," → ")
	var leads:=[]
	for id:String in catalog.children[selected]:
		if selected in DATA.data.era_ids and selected not in DATA.data.techs[id].requires:continue
		leads.append(link(id,r))
	contents+=block(tr("Leads to"),leads,"  ·  ")
	if selected not in DATA.data.era_ids:contents+=block(tr("Age goal"),goal)
	if selected in DATA.data.era_ids:
		var walls:=[]
		for style:String in Catalog.Period.wall_choices(int(t.age)):walls.append(Catalog.wall_name(style))
		contents+=block(tr("Wall finishes"),walls," · ")
	contents+=merchandise
	var previous:=detail.get_v_scroll_bar().value
	if last_contents!=contents:
		last_contents=contents
		detail.clear()
		var chunks:=contents.split("\u001f")
		for i in chunks.size():
			if i%2==0:detail.append_text(chunks[i])
			else:
				var art:=Catalog.Portraits.get_image(chunks[i])
				if art!=null:
					var pixels:=31 if compact else 43
					detail.add_image(art,pixels,pixels)
		detail.get_v_scroll_bar().set_deferred("value",previous)

static func research_clock(seconds:float)->String:
	var n:=ceili(seconds)
	return "%02d:%02d"%[n/60,n%60]

func update_live(r:Dictionary)->void:
	var rate:=Research.science_rate(host.game,0)
	var current:=tr("Choose a topic")
	var science:=tr("%.1f points/min")%rate
	if r.active!=null:
		var remaining:=Path.remaining(host.game,r,[r.active])
		var eta:=research_clock(60.*remaining/rate) if rate>0. else tr("Waiting")
		if r.get("ageWait") is Dictionary and r.ageWait.get("id")==r.active:
			var gaps:=Era.age_deficit(host.game,0,r.active)
			var amounts:=PackedStringArray()
			for key:String in gaps:
				amounts.append("%s ×%d"%[tr("Food equivalent") if key=="bread" else Catalog.good(key),ceili(gaps[key])])
			if not amounts.is_empty():eta=tr("Missing %s")%", ".join(amounts)
		current=Catalog.title(r.active)+"  ·  "+(tr("Paused") if r.paused else eta)
	elif r.paused:current=tr("Paused")
	elif not r.queue.is_empty():current=tr("Queued")+" · "+Catalog.title(r.queue[0])
	elements.meter.visible=not compact and r.active!=null
	if r.active!=null:show_portrait(elements.crest,Catalog.art(r.active))
	if r.active!=null:
		var cost:=Research.research_cost(host.game,DATA.data.techs[r.active])
		elements.meter.value=minf(1.,float(r.progress.get(r.active,0.))/cost)
		current+="  ·  %d%%"%floori(elements.meter.value*100.)
	elements.estimate.visible=false
	elements.online.text=science
	if choosing:current=tr("Paused · Choose your next discovery")
	elements.summary.text=current+("  ·  "+science if not elements.online.visible else "")
	var breakdown:=tr("%.1f discovery points per minute")%rate+"\n"+"\n".join(point_lines(r))
	elements.online.tooltip_text=breakdown
	elements.summary.tooltip_text=current+"\n"+breakdown
	for id:String in card_states:
		var cost:=Research.research_cost(host.game,DATA.data.techs[id])
		var progress:=cost if id in r.known else minf(cost,float(r.progress.get(id,0)))
		if id!=selected and card_values.get(id,-1.)==progress:continue
		card_values[id]=progress
		card_progress[id].max_value=cost
		card_progress[id].value=progress
		card_progress[id].visible=progress>0. and id not in r.known
		var text:=status(id,r)
		if text==tr("Prerequisites"):text=tr("Locked")
		if id in r.known:text="✓ "+text
		elif id==r.active:
			var eta:=research_clock(60.*(cost-progress)/rate) if rate>0. else tr("Waiting")
			if r.paused:eta=tr("Paused")
			if r.get("ageWait") is Dictionary:eta=tr("Waiting")
			text="%d%% · %s"%[floori(progress*100./cost),eta]
		else:text+=" · "+Research.point_text(cost,1)
		card_buttons[id].tooltip_text=Catalog.title(id)+"\n"+Catalog.importance(id)+"\n"+tr("%.1f / %.1f discovery points")%[progress,cost]
		card_states[id].text=text
		if id==selected:
			elements.state.text=status(id,r)+"  ·  "+Research.point_text(progress,1)+" / "+Research.point_text(cost,1)
			elements.state.tooltip_text=tr("%.1f / %.1f discovery points")%[progress,cost]
			if rate>0. and progress<cost:
				var estimate:=research_clock(60.*(cost-progress)/rate)
				elements.state.tooltip_text+="\n"+tr("At the current rate · %s")%estimate
				if not compact and int(DATA.data.techs[id].age)<=Research.MAX_AGE and elements.kind.size.x>150.:
					elements.estimate.visible=true
					elements.estimate.text=tr("Time · %s")%estimate
					elements.estimate.tooltip_text=tr("Research time")
					elements.kind.size.x=elements.title.size.x-95.
				else:elements.kind.size.x=elements.title.size.x
			else:elements.kind.size.x=elements.title.size.x
	if not selected.is_empty() and (route.size()>1 or Era.DATA.data.era_materials.has(selected) or DATA.data.techs[selected].branch=="learning"):refresh_detail(r)

func _process(delta:float)->void:
	if not visible or not usable():return
	update_clock+=delta
	if update_clock<.5:return
	update_clock=0.
	var r:Dictionary=host.game.research[0]
	if last_state!=stamp(r):
		notice=""
		refresh()
	else:update_live(r)

func notify_host()->void:
	host.refresh_research_options()
	host.update_research_status()
	if choosing and host.game.research[0].active==null and not host.game.research[0].queue.is_empty():
		var r:Dictionary=host.game.research[0]
		Research.start_research(host.game,0,r.queue.front())
	if choosing and host.game.research[0].active!=null:
		close_screen()
		return
	refresh()

func start_selected()->void:
	if selected.is_empty() or elements.start.disabled:return
	var result:=Research.start_research(host.game,0,selected)
	notice=result.get("error","")
	notify_host()

func queue_selected()->void:
	if selected.is_empty() or elements.queue.disabled:return
	var result:=Research.queue_research(host.game,0,selected)
	notice=result.get("error","")
	notify_host()

func enqueue_route()->void:
	if selected.is_empty() or elements.route.disabled:return
	var result:=Path.enqueue(host.game,0,selected)
	notice=tr("Planned %d steps. Still to plan %d.")%[result.added.size(),result.get("left",0)]
	notify_host()

func queue_slot_pressed(index:int)->void:
	var r:Dictionary=host.game.research[0]
	if index==0:
		if r.active!=null:select_technology(r.active)
		return
	if index-1>=r.queue.size():return
	var before:int=r.queue.size()
	r.queue.remove_at(index-1)
	Research.prune_queue(r)
	notice=tr("Removed %d queued topics.")%(before-r.queue.size())
	notify_host()

func toggle_auto()->void:
	if not host.city_created:return
	var r:Dictionary=host.game.research[0]
	r.autoContinue=not r.get("autoContinue",false)
	if choosing and r.autoContinue:
		r.paused=false
		close_screen()
		return
	refresh()

func toggle_research()->void:
	if not host.city_created:return
	host.toggle_research_pause()
	refresh()
