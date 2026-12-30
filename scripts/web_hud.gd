extends Control

const ActionArt=preload("res://scripts/ui_action_art.gd")
const TownNotices=preload("res://scripts/town_notice_board.gd")
var notice_identity:=0
var notice_last_id:=0
var notice_hint_left:=0.
var notice_cooldown:=0.
var notice_badge:Label
var notice_hint:Button

const UI := "res://assets/ui/"
const ResearchScreen = preload("res://scripts/research_screen.gd")
const DockMenu = preload("res://scripts/dock_menu.gd")
const GameMenu = preload("res://scripts/game_menu.gd")
const DiplomacyScreen = preload("res://scripts/diplomacy_screen.gd")
const CityOverview = preload("res://scripts/city_overview.gd")
const BuildingInspector = preload("res://scripts/building_inspector.gd")
const WorldResourceOverlay = preload("res://scripts/world_resource_overlay.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Campaign = preload("res://scripts/campaign_state.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Trends = preload("res://scripts/stock_trends.gd")
const Nations = preload("res://scripts/match_setup.gd")
var host: Node
var legacy_panel: Control
var minimap: Control
var elements: Dictionary = {}
var labels: Dictionary = {}
var ui_scale := 1.0
var user_ui_scale := 1.0
var compact_hud := true
var status_revision:=-1
var status_clock:=0.0
const SETTINGS_PATH:="user://kuningriigid_godot_settings.cfg"
var last_research_art := ""
var research_screen: Control
var construction: PanelContainer
var dock_menu: Control
var resource_overlay: Control
var map_actions: PopupMenu
var selection_actions: PopupMenu
var game_menu: Control
var diplomacy_screen: AcceptDialog
var city_overview: AcceptDialog
var building_inspector: Control
var stores_panel: PanelContainer
var stores_body: VBoxContainer
var stores_kind: String=""
var stores_clock:=0.0
var stores_values: Dictionary={}
var stores_trends: Dictionary={}
var trend_clock:=0.0
const Overview=preload("res://scripts/realm_overview.gd")
const MarketArt=preload("res://scripts/market_art.gd")
const HEADER_STOCK:=["food","materials","luxury","science"]
var stores_scroll:ScrollContainer
var pinned:=false
var leave_time:=0.
var snapshot:Dictionary={}
var national_rate:=0.
var snapshot_stamp:Array=[]
var stores_signature:Array=[]
var tile_panel: PanelContainer
var tile_title: Label
var tile_resources: HFlowContainer
var tile_hint: Label
var tile_resource_stamp: Array=[]
const TILE_ART={"wood":"ui-art-v263_res_wood","stone":"ui-art-v263_res_stone","water":"ui-art-v263_res_water","grain":"ui-art-v263_res_grain","game":"tech/hunting","fish":"tech/fishing","clay":"ui-art-v263_res_clay","copper":"ui-art-v263_res_copper","tin":"ui-art-v263_res_tin","ore":"ui-art-v263_res_iron","coal":"ui-art-v263_res_coal","oil":"tech/oil_drilling"}
const TILE_LABELS={"wood":"Forest","stone":"Stone","water":"Fresh water","grain":"Fertile land","game":"Game animals","fish":"Fish","clay":"Clay","copper":"Copper ore","tin":"Tin ore","ore":"Iron ore","coal":"Coal","oil":"Oil deposit"}
var resource_details_open:=false
var tile_clock:=0.0
var ui_font: Font
var ui_bold: Font

const OpeningGuide = preload("res://scripts/opening_guide.gd")
var opening_guide: PanelContainer
const ChosenCorner=preload("res://scripts/chosen_corner.gd")
var chosen_corner:ChosenCorner

const Gilt:=preload("res://scripts/gilt_box.gd")

## Base of the six round cards: carved ends, the middle stretches.
class Rail extends Control:
	func _draw()->void:
		var base:=Gilt.kit("dock");var px:=base.get_width()/460.;var k:=size.y/76.
		var end:=150.*k;var middle:=maxf(1.,size.x-end*2.)
		for part:Array in [[0.,150.,0.,end],[150.,160.,end,middle],[310.,150.,end+middle,end]]:
			draw_texture_rect_region(base,Rect2(part[2],0,part[3],size.y),Rect2(part[0]*px,0,part[1]*px,base.get_height()))

func _ready() -> void:
	get_viewport().canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui_font=UiTheme.font()
	ui_bold=UiTheme.bold()
	var hud_theme:=Theme.new();hud_theme.default_font=ui_font;theme=hud_theme
	var settings:=ConfigFile.new()
	if settings.load(SETTINGS_PATH)==OK:
		user_ui_scale=clampf(float(settings.get_value("interface","scale",1.0)),0.7,1.5)
		compact_hud=bool(settings.get_value("interface","compact_hud",true))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_hud()
	resource_overlay=Control.new()
	resource_overlay.set_script(WorldResourceOverlay)
	resource_overlay.host=host
	add_child(resource_overlay);move_child(resource_overlay,0)
	map_actions=PopupMenu.new()
	# Grouped by what the player is after; the numbers are the choices in map_action().
	for group:Array in [
		["Choose",[2,"Choose a settler","settler"],[7,"Choose your army","guard"],[6,"Towns overview","house"]],
		["Order",[4,"Choose the army's target","army"],[8,"Automatic exploration","reroll"]],
		["Open",[3,"Open a town or settler","city"],[5,"Open the chosen tile's detail map","map"],[9,"View the opponent's settlement","relations"],[10,tr("Play as your hero (H)","player_hero"),"walk"]],
		["Show",[0,"Show or hide resources","wood"],[1,"Show or hide unexplored areas","layers"]]]:
		map_actions.add_separator(tr(group[0]))
		for entry:Array in group.slice(1):
			map_actions.add_icon_item(ActionArt.texture(entry[2]),entry[1],entry[0])
			map_actions.set_item_icon_max_width(map_actions.item_count-1,24)
	map_actions.id_pressed.connect(map_action)
	add_child(map_actions)
	selection_actions=PopupMenu.new();selection_actions.id_pressed.connect(context_action);add_child(selection_actions)
	style_menu()
	map_actions.theme=legacy_panel.theme
	selection_actions.theme=legacy_panel.theme
	dock_menu=Control.new()
	dock_menu.set_script(DockMenu)
	dock_menu.host=host;dock_menu.hud=self;dock_menu.theme=legacy_panel.theme
	add_child(dock_menu)
	for key:String in CARD_ORDER:move_child(elements["card_"+key],-1)
	move_child(notice_hint,-1)
	construction=preload("res://scripts/construction_strip.gd").new()
	construction.host=host
	construction.hud=self
	construction.theme=legacy_panel.theme
	add_child(construction)
	building_inspector=BuildingInspector.new();building_inspector.host=host;building_inspector.theme=legacy_panel.theme;add_child(building_inspector)
	research_screen=Control.new()
	research_screen.set_script(ResearchScreen)
	research_screen.host=host
	research_screen.theme=legacy_panel.theme
	add_child(research_screen)
	game_menu=Control.new();game_menu.set_script(GameMenu);game_menu.host=host;game_menu.hud=self;add_child(game_menu)
	diplomacy_screen=AcceptDialog.new();diplomacy_screen.set_script(DiplomacyScreen);diplomacy_screen.host=host;diplomacy_screen.theme=legacy_panel.theme;add_child(diplomacy_screen)
	city_overview=AcceptDialog.new();city_overview.set_script(CityOverview);city_overview.host=host;add_child(city_overview)
	stores_panel=PanelContainer.new();stores_panel.visible=false;stores_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	stores_panel.add_theme_stylebox_override("panel",UiTheme.sheet(16));stores_panel.theme=legacy_panel.theme;add_child(stores_panel)
	stores_scroll=ScrollContainer.new()
	stores_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stores_panel.add_child(stores_scroll)
	stores_body=VBoxContainer.new()
	stores_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stores_scroll.add_child(stores_body)
	tile_panel=PanelContainer.new();tile_panel.visible=false;tile_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	var tile_style:=UiTheme.sheet(12)
	tile_panel.add_theme_stylebox_override("panel",tile_style);tile_panel.theme=legacy_panel.theme;add_child(tile_panel)
	var tile_body:=VBoxContainer.new();tile_body.add_theme_constant_override("separation",5);tile_panel.add_child(tile_body)
	tile_title=UiTheme.heading("",18);tile_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;tile_body.add_child(tile_title)
	tile_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tile_panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	tile_resources=HFlowContainer.new();tile_resources.add_theme_constant_override("h_separation",3);tile_body.add_child(tile_resources)
	tile_hint=Label.new();tile_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;tile_hint.hide();tile_body.add_child(tile_hint)
	opening_guide = OpeningGuide.new()
	opening_guide.host = host
	opening_guide.hud = self
	add_child(opening_guide)
	get_window().size_changed.connect(fit_window)
	fit_window()
	get_viewport().size_changed.connect(layout)
	layout()

func art(name: String) -> Texture2D:
	return load(UI+name+".webp")

func picture(name: String, asset: String) -> TextureRect:
	var node := TextureRect.new()
	node.texture = art(asset)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node);elements[name] = node
	return node

func text_item(name: String, content: String, font_size: int, color := Color("f5dfa3")) -> Label:
	var node := Label.new()
	node.text = content
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_color_override("font_color",color)
	node.set_meta("base_font_size",font_size)
	node.add_theme_font_size_override("font_size",font_size)
	if name in ["world_title","research_name","selection_name"]:node.add_theme_font_override("font",ui_bold)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node);elements[name] = node;labels[name] = node
	return node

const CARD_ERAS:=["stone","bronze","iron"]
const CARD_TITLES:={"cities":"Towns","build":"Build","armies":"Armies","trade":"Trade","diplomacy":"Diplomacy","journal":"Notices"}
var card_era:="stone"

const CITY_PORTRAITS:={"bronze":"res://assets/ui/tech/fortifications.webp","iron":"res://assets/ui/tech/iron_markets.webp"}

func city_portrait_path()->String:
	return CITY_PORTRAITS.get(card_era,UI+"ui-art-v263_cmd_city.webp")

static func card_asset(key:String,era:String)->String:
	return "ui-art-v320_card_%s_%s"%[key,era]

# Command cards follow the player's era so a Stone Age village is not shown
# knights, castles and sailing ships.
func refresh_card_era()->void:
	var ages:Array=host.game.get("ages",[0])
	var era:String=CARD_ERAS[clampi(int(ages[0]) if not ages.is_empty() else 0,0,CARD_ERAS.size()-1)]
	if era==card_era:return
	card_era=era
	for key:String in CARD_TITLES:card_picture(key)

## The painting of a card, cut round for its ring.
func card_picture(key:String)->void:
	var painting:TextureRect=elements["card_"+key].get_node("Painting")
	var cut:=AtlasTexture.new();cut.atlas=art(card_asset(key,card_era));cut.filter_clip=true
	var full:=cut.atlas.get_size()
	cut.region=Rect2(full.x*.076,full.y*.080,full.x*.848,full.x*.848)
	painting.texture=cut
	painting.material.set_shader_parameter("cell",Vector4(cut.region.position.x/full.x,cut.region.position.y/full.y,cut.region.size.x/full.x,cut.region.size.y/full.y))

## A round card of the dock: painting, carved ring, name on parchment.
func dock_card(key:String,description:String,action:Callable)->TextureButton:
	var card:=TextureButton.new();card.name="Card_"+key
	card.tooltip_text=description;card.accessibility_name=description
	card.pressed.connect(action);add_child(card);elements["card_"+key]=card
	var painting:=TextureRect.new();painting.name="Painting";painting.mouse_filter=Control.MOUSE_FILTER_IGNORE
	painting.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;painting.stretch_mode=TextureRect.STRETCH_SCALE;painting.material=circular_texture(.5);card.add_child(painting)
	var ring:=TextureRect.new();ring.name="Ring";ring.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ring.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;ring.stretch_mode=TextureRect.STRETCH_SCALE;ring.texture=Gilt.kit("ring");card.add_child(ring)
	var name_:=UiTheme.tag("");name_.name="Name";card.add_child(name_)
	card.mouse_entered.connect(light_card.bind(card,true));card.mouse_exited.connect(light_card.bind(card,false))
	card.focus_entered.connect(light_card.bind(card,true));card.focus_exited.connect(light_card.bind(card,false))
	card_picture(key)
	return card

func light_card(card:Control,on:bool)->void:
	var chosen:bool=card.get_meta("chosen",false)
	card.get_node("Ring").texture=Gilt.kit("ring_lit" if on or chosen else "ring")
	card.get_node("Painting").self_modulate=Color(1.16,1.13,1.06) if on or chosen else Color(.80,.82,.86) if card.has_meta("tab") else Color.WHITE

const CARD_ORDER:=["cities","build","armies","trade","diplomacy","journal"]
var cards_shown:=true
## The six round cards stand on their base at the foot of the screen; while a page is open
## they are its tabs and ride on its upper edge.
func place_cards(glide:=false)->void:
	var viewport:=get_viewport_rect().size;var narrow:=viewport.x<720.0
	var tabs:=dock_menu!=null and dock_menu.visible
	var from:=354.0*minf(ui_scale,minf(viewport.x/1560.0,viewport.y/850.0))*(.74 if compact_hud or narrow else 1.) if not narrow else 8.0
	var room:=(selection_edge(viewport)-10.0 if not narrow else viewport.x-8.0)-from
	var step:=minf(room/6.0,142.0*clampf(viewport.y/1080.0*sqrt(user_ui_scale),.6,1.5)*(1. if compact_hud or narrow else 1.18))
	var ring:=minf(step*.90,154.0) if not narrow else minf(step*1.02,66.0)
	var start:=from+(room-step*6.0)*.5;var line:=viewport.y-ring*.62-(4.0 if not narrow else 6.0)
	# The row stands in the middle of the screen wherever both corners leave it the room.
	var least:=from+ring*.42;var most:=from+room-step*6.0-ring*.42
	if least<most:start=clampf((viewport.x-step*6.0)*.5,least,most)
	var rail:Control=elements.dock_background
	rail.position=Vector2(start-ring*.42,viewport.y-ring*.56);rail.size=Vector2(step*6.0+ring*.84,ring*.58)
	rail.visible=cards_shown and not tabs
	var here:=""
	if tabs:
		var page:Rect2=dock_menu.get_rect()
		ring=DockMenu.TAB_RING if not narrow else 50.0
		step=(page.size.x-(110.0 if not narrow else 48.0))/6.0;start=page.position.x+(24.0 if not narrow else 6.0);line=page.position.y+8.0
		here=DockMenu.PARENTS.get(dock_menu.kind,dock_menu.kind)
	for i in 6:
		var key:String=CARD_ORDER[i]
		var card:Control=elements["card_"+key]
		card.visible=tabs or cards_shown
		card.set_meta("chosen",key==here)
		if tabs:card.set_meta("tab",true)
		elif card.has_meta("tab"):card.remove_meta("tab")
		var big:=ring*(1.12 if key==here and tabs else 1.0)
		var target:=Vector2(start+step*(i+.5)-big*.5,line-big*.5)
		card.size=Vector2(big,big*1.16)
		if glide and card.visible:
			var move:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			move.tween_property(card,"position",target,.18)
		else:card.position=target
		var inner:=big*.79
		card.get_node("Painting").position=Vector2.ONE*(big-inner)*.5;card.get_node("Painting").size=Vector2.ONE*inner
		card.get_node("Ring").position=Vector2.ZERO;card.get_node("Ring").size=Vector2.ONE*big
		var name_:Control=card.get_node("Name")
		var high:=ring*.262 if not tabs else 23.0
		name_.size=Vector2(minf(ring*1.14,step-2.0) if not tabs else minf(step-4.0,132.0),high);name_.position=Vector2((big-name_.size.x)*.5,big*.78)
		name_.letters=clampi(roundi(high*.48),9,20);name_.text=tr({"cities":"Towns","build":"Build","armies":"Armies","trade":"Market" if narrow else "Trade","diplomacy":"Relations" if narrow else "Diplomacy","journal":"Notices"}[key],"menu");name_.queue_redraw()
		light_card(card,false)

func round_sign(name:String,sign_:String)->void:
	var button:TextureButton=elements[name]
	button.texture_normal=Gilt.kit("round_"+sign_);button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED

func kit_picture(name:String,piece:String)->TextureRect:
	var node:=TextureRect.new();node.texture=Gilt.kit(piece)
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;node.stretch_mode=TextureRect.STRETCH_SCALE
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(node);elements[name]=node
	return node

func image_button(name: String, asset: String, description: String, action: Callable, enabled := true) -> TextureButton:
	var node := TextureButton.new()
	node.texture_normal = art(asset)
	node.ignore_texture_size = true
	node.stretch_mode = TextureButton.STRETCH_SCALE
	node.tooltip_text = description
	node.accessibility_name=description
	node.texture_focused=preload("res://assets/ui/hud_focus.svg")
	node.mouse_entered.connect(func():
		if not node.disabled:node.set_meta("rest_tint",node.self_modulate);node.self_modulate=Color(1.13,1.10,1.02,1))
	node.mouse_exited.connect(func():
		if not node.disabled:node.self_modulate=node.get_meta("rest_tint",Color.WHITE))
	node.disabled = not enabled
	if enabled:node.pressed.connect(action)
	else:node.modulate=Color(0.58,0.58,0.58,1);node.tooltip_text += " · not available yet"
	add_child(node);elements[name] = node
	return node

func style_menu() -> void:
	legacy_panel.add_theme_stylebox_override("panel",UiTheme.sheet(14))
	# Kõik menüüd ja paneelid kasutavad ühist teemat (ui_theme.gd).
	legacy_panel.theme=UiTheme.shared()

func hotspot(name: String, description: String, action: Callable) -> void:
	var node:=Button.new()
	node.flat=true
	node.focus_mode=Control.FOCUS_ALL
	node.tooltip_text=description
	node.accessibility_name=description
	node.pressed.connect(action)
	add_child(node);elements[name]=node

func circular_texture(radius: float) -> ShaderMaterial:
	var shader:=Shader.new()
	shader.code="shader_type canvas_item; uniform float radius; uniform float bottom=1.; uniform vec4 cell=vec4(0.,0.,1.,1.); void fragment(){vec2 p=(UV-cell.xy)/cell.zw; if (p.y>bottom || distance(p,vec2(0.5))>radius) discard; }"
	var material:=ShaderMaterial.new()
	material.shader=shader;material.set_shader_parameter("radius",radius)
	return material

# Atlas regions and the original standalone paintings use different UVs.
# Keep the circular clip in button space for both.
func research_portrait(button:TextureButton,id:String)->void:
	var portrait:=ResearchScreen.Catalog.art(id)
	var cell:=Vector4(0,0,1,1)
	if portrait is AtlasTexture:
		var texture_size:Vector2=portrait.atlas.get_size()
		var origin:Vector2=portrait.region.position/texture_size
		var extent:Vector2=portrait.region.size/texture_size
		cell=Vector4(origin.x,origin.y,extent.x,extent.y)
	button.texture_normal=portrait if portrait!=null else art("ui-art-v263_cmd_research") if button==elements.research_icon else null
	button.material.set_shader_parameter("cell",cell)

func build_hud() -> void:
	var header:=Panel.new();header.mouse_filter=Control.MOUSE_FILTER_STOP
	header.add_theme_stylebox_override("panel",UiTheme.bar());add_child(header);elements.header=header
	var shield:=TextureRect.new()
	shield.texture=preload("res://assets/ui/founders_shield.tres")
	shield.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shield.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shield.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shield);elements["brand_shield"]=shield
	var brand:=text_item("brand_name","Founders of History",17)
	brand.add_theme_font_override("font",UiTheme.title_font())
	brand.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	brand.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var stock_bar:=Panel.new();stock_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stock_bar.add_theme_stylebox_override("panel",UiTheme.card("normal",8,5))
	add_child(stock_bar);elements.narrow_stock_bar=stock_bar
	for key:String in ["gold","population"]+HEADER_STOCK:
		var asset:String={"food":"ui-art-v263_res_food","materials":"tech/masonry","luxury":"tech/commerce","science":"tech/writing"}.get(key,"ui-art-v263_res_"+key)
		var icon:=picture(key+"_icon",asset)
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if key in ["materials","luxury","science"]:icon.material=circular_texture(.5)
		var value:=text_item(key+"_value","0",17,Color("fff1cb"))
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		value.add_theme_font_override("font",ui_bold)
		value.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if key not in HEADER_STOCK:continue
		var caption:=text_item(key+"_caption",tr(Overview.NAMES[key]),12,Color("eac979"))
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if key in ["food","materials"]:
			make_stock_preview(key)
	text_item("world_title","World map",26)
	text_item("clock","08:00",16)
	var weather:=preload("res://scripts/weather_badge.gd").new()
	weather.pressed.connect(func():host.update_status(weather.tooltip_text,false))
	add_child(weather)
	elements.weather=weather
	var status_back:=Panel.new();status_back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_back.add_theme_stylebox_override("panel",UiTheme.tip());add_child(status_back);elements.status_back=status_back
	var hint:=text_item("status_line","",15)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.max_lines_visible=2;hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.world_title.hide()
	hotspot("world_toggle","",func():if host.detail_mode:host.toggle_detail())
	hotspot("town_toggle","",func():if not host.detail_mode:host.toggle_detail())
	for key:String in ["world_toggle","town_toggle"]:
		var tab:Button=elements[key];tab.flat=false;tab.theme=UiTheme.shared()
		tab.add_theme_font_override("font",UiTheme.title_font())
		ActionArt.decorate(tab,"map" if key=="world_toggle" else "city",26)
	for key:String in HEADER_STOCK:
		hotspot(key+"_button","",open_stores.bind(key))
		var button:Button=elements[key+"_button"]
		button.mouse_entered.connect(hover_stores.bind(key))
		button.add_theme_stylebox_override("hover",UiTheme.box(Color("f3c87b18"),Color("c89c5344"),1,4,0,0))
	hotspot("gold_button",tr("Treasury"),open_stores.bind("materials"))
	hotspot("population_button",tr("Towns"),func():stores_panel.hide();dock_menu.open_menu("cities"))
	image_button("pause","ui-art-v306_pause","Pause the game",func():host.toggle_simulation_pause())
	image_button("settings","ui-art-v306_settings","Menu and game settings",toggle_menu)
	kit_picture("research_frame","research_pennant")
	var research_icon:=image_button("research_icon","ui-art-v263_cmd_research","Research",open_research)
	research_icon.material=circular_texture(0.482)
	research_icon.material.set_shader_parameter("bottom",.745)
	var research_name:=text_item("research_name","Choose research",15,Color("24170c"))
	research_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	research_name.max_lines_visible=2
	research_name.clip_text=true
	research_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	research_name.add_theme_constant_override("line_spacing",-1)
	var eta:=text_item("research_eta","",13,Color("ffeaad"))
	eta.add_theme_font_override("font",ui_bold)
	eta.clip_text=true
	var progress:=ProgressBar.new()
	progress.show_percentage=false;progress.min_value=0;progress.max_value=100
	progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background",UiTheme.gauge())
	progress.add_theme_stylebox_override("fill",UiTheme.gauge("gold"))
	add_child(progress);elements["research_progress"]=progress
	var queue_mask:=circular_texture(0.43)
	for i in 4:
		var slot:=image_button("research_queue_"+str(i),"ui-art-v263_cmd_research","Research queue %d: free slot" % (i+1),open_research)
		slot.material=queue_mask.duplicate()
		var plus:=Label.new();plus.text="+";plus.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;plus.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);plus.mouse_filter=Control.MOUSE_FILTER_IGNORE
		plus.add_theme_color_override("font_color",Color("f5d790"));plus.add_theme_color_override("font_shadow_color",Color.BLACK);plus.add_theme_constant_override("shadow_offset_y",1)
		plus.set_meta("base_font_size",25);plus.add_theme_font_size_override("font_size",25);slot.add_child(plus);elements["research_queue_plus_"+str(i)]=plus
	image_button("research_all","ui-art-v291_research_city","All discoveries",open_research)
	var rail:=Rail.new();rail.mouse_filter=Control.MOUSE_FILTER_IGNORE;rail.resized.connect(rail.queue_redraw);add_child(rail);elements.dock_background=rail
	kit_picture("map_frame","map_corner")
	minimap.get_parent().remove_child(minimap)
	add_child(minimap);elements["minimap"]=minimap
	minimap.circular=true
	kit_picture("map_ring","map_ring")
	image_button("zoom_in","ui-art-v303_map_zoom_in","Enlarge",func():change_zoom(1.0/1.15))
	image_button("zoom_out","ui-art-v303_map_zoom_out","Reduce",func():change_zoom(1.15))
	image_button("center","ui-art-v303_map_center","Focus on the selection",func():host.focus_selected_entity())
	image_button("layers","ui-art-v303_map_layers","Map actions",show_map_actions)
	image_button("resource_layer","ui-art-v291_map_show","Show or hide deposits",toggle_resource_layer)
	image_button("map_switch","ui-art-v263_cmd_map","Switch map view",func():host.toggle_detail())
	for sign_:Array in [["zoom_in","plus"],["zoom_out","minus"],["center","target"],["layers","list"],["resource_layer","eye"]]:round_sign(sign_[0],sign_[1])
	var walk:=Button.new();walk.text=tr("Hero","player_hero");walk.tooltip_text=tr("Play as your hero (H). Start at the capital or resume your journey.","player_hero");walk.pressed.connect(func():host.fpv_walker.start());walk.theme=UiTheme.shared()
	walk.add_theme_font_size_override("font_size",15)
	add_child(walk);elements.walk=walk;ActionArt.decorate(walk,"walk",20)
	var towns:=Button.new()
	towns.text=tr("Send to town","player_hero")
	towns.theme=UiTheme.shared()
	towns.add_theme_font_size_override("font_size",14)
	towns.pressed.connect(func():host.PlayerMap.towns(host,towns))
	add_child(towns)
	elements.hero_towns=towns
	ActionArt.decorate(towns,"city",20)
	var wall_shape:=Button.new();wall_shape.tooltip_text="Straight or curved wall (C)";wall_shape.pressed.connect(host.toggle_wall_shape);wall_shape.theme=UiTheme.shared();wall_shape.add_theme_font_size_override("font_size",15);add_child(wall_shape);elements.wall_shape=wall_shape;ActionArt.decorate(wall_shape,"wall",20)
	var wall_tier:=Button.new();wall_tier.tooltip_text="Timber rampart height: small, low, tall (T)";wall_tier.pressed.connect(host.toggle_wall_tier);wall_tier.theme=UiTheme.shared();wall_tier.add_theme_font_size_override("font_size",15);add_child(wall_tier);elements.wall_tier=wall_tier;ActionArt.decorate(wall_tier,"wood_wall",20)
	for item in [["cities","Towns","card_cities"],["build","Building","card_build"],["armies","Armies","card_armies"],["trade","Trade","card_trade"],["diplomacy","Diplomacy","card_diplomacy"],["journal","Notice board and journal","card_journal"]]:
		dock_card(item[0],item[1],open_card.bind(item[0]))
	var notice_card:Control=elements.card_journal
	notice_badge=Label.new();notice_badge.name="NoticeUnread";notice_badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;notice_badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;notice_badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	notice_badge.add_theme_stylebox_override("normal",UiTheme.box(Color("9c3426"),Color("ffd98a"),2,13,6,0));notice_badge.add_theme_font_size_override("font_size",13);notice_badge.add_theme_font_override("font",ui_bold);notice_badge.add_theme_color_override("font_color",Color("fff3d4"))
	notice_card.add_child(notice_badge)
	notice_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT);notice_badge.offset_left=-42;notice_badge.offset_top=4;notice_badge.offset_right=-8;notice_badge.offset_bottom=30;notice_badge.hide()
	notice_hint=Button.new();notice_hint.name="NoticeHint";notice_hint.text=tr("New notice · open the board");notice_hint.add_theme_font_size_override("font_size",13)
	notice_hint.theme=UiTheme.shared();notice_hint.pressed.connect(func():open_card("journal"));add_child(notice_hint);notice_hint.hide()
	chosen_corner=ChosenCorner.new();chosen_corner.name="ChosenCorner";add_child(chosen_corner);elements.selection_frame=chosen_corner
	chosen_corner.spot.tooltip_text="Focus on the selection";chosen_corner.spot.accessibility_name=chosen_corner.spot.tooltip_text
	chosen_corner.spot.pressed.connect(func():host.focus_selected_entity())
	image_button("selection_info","ui-art-v303_map_layers","Orders for the selected unit",show_selection_actions)
	image_button("selection_menu","ui-art-v306_settings","Menu and game settings",toggle_menu)
	text_item("selection_name","Settler",20).hide()
	for i in 4:
		var order:Button=chosen_corner.orders[i]
		order.pressed.connect(context_action.bind(i));elements["action_"+str(i)]=order

## The two halves of the switch are as plain as the bar they lie on.
static func bar_tab(state:String,here:bool) -> StyleBox:
	if here:return UiTheme.plate(Color("6b5327"),Color("8a6c33"),Color("f6d794"),6,8,3,.10)
	if state=="hover":return UiTheme.plate(Color("38566a"),Color("223d4f"),Color("e6c07a"),6,8,3,.24)
	return UiTheme.plate(Color("284253"),Color("182c3a"),Color("a5844a"),6,8,3)

func place(name: String, x: float, y: float, w: float, h: float, fit := 1.0) -> void:
	var node: Control = elements[name]
	node.position=Vector2(x,y)*ui_scale*fit
	node.size=Vector2(w,h)*ui_scale*fit

## Panels, letters and buttons are drawn for a 1080-line screen. On a larger one everything
## grows together and stays sharp; the 3D picture always uses every pixel of the window.
func fit_window() -> void:
	var window:=get_window()
	var factor:=snappedf(clampf(minf(window.size.x/1920.0,window.size.y/1080.0),1.0,3.0),.01)
	if not is_equal_approx(window.content_scale_factor,factor):window.content_scale_factor=factor

func layout() -> void:
	if elements.is_empty():return
	var viewport := get_viewport_rect().size
	ui_scale=minf(viewport.x/1672.0,viewport.y/941.0)*user_ui_scale
	var right:=viewport.x/ui_scale
	place("header",0,0,right,54)
	place("brand_shield",10,4,42,47)
	place("brand_name",58,4,right*.105,24)
	var header_font_scale:=minf(ui_scale,viewport.x/1672.0)
	place("world_title",right*0.396,2,right*0.211,45)
	place("world_toggle",right*.660,7,right*.080,40)
	place("town_toggle",right*.743,7,right*.080,40)
	var badge_x:=right*.834
	place("weather",badge_x,6,40,42)
	place("clock",badge_x+44.,7,right*.935-badge_x-46.,40)
	place("status_line",right*0.31,65,right*0.38,40)
	place("status_back",right*.30-9,60,right*.40+18,50)
	status_fitted=[]
	place("wall_shape",216,68,112,36)
	place("wall_tier",334,68,112,36)
	place("pause",right-104,5,46,44)
	place("settings",right-54,6,42,42)
	for label in labels.values():
		label.add_theme_font_size_override("font_size",maxi(9,roundi(float(label.get_meta("base_font_size"))*ui_scale)))
	var brand: Label=labels["brand_name"]
	brand.add_theme_font_size_override("font_size",maxi(8,floori(17*header_font_scale)))
	var narrow:=viewport.x<900. or ui_scale<.51
	layout_categories(viewport,narrow)
	elements.narrow_stock_bar.visible=narrow
	labels.brand_name.visible=not narrow
	if narrow:layout_narrow_header(viewport)
	layout_research_badge(viewport,narrow)
	layout_bottom(viewport)
	if opening_guide!=null:opening_guide.relayout(viewport,ui_scale)
	if is_instance_valid(host.mythic_world.ui):host.mythic_world.ui.relayout()
	if stores_panel!=null and stores_panel.visible:position_stores()
	if tile_panel!=null:
		var tile_width:=minf(viewport.x-16.0,clampf(340.0*ui_scale,224.0,400.0))
		tile_resources.custom_minimum_size.x=tile_width-24.0
		tile_hint.custom_minimum_size.x=tile_width-24.0
		tile_panel.custom_minimum_size=Vector2(tile_width,0)
		tile_panel.offset_left=-tile_width-8.0
		tile_panel.offset_right=-8.0
		tile_panel.offset_top=60.0*ui_scale
		tile_panel.offset_bottom=tile_panel.offset_top

## The plaque below the top bar is as wide as its message, and two lines high at most.
var status_fitted:=[]
func fit_status() -> void:
	var viewport:=get_viewport_rect().size
	if viewport.x<900. or ui_scale<.51:status_fitted=[];return
	var label:Label=labels.status_line
	var size_:=label.get_theme_font_size("font_size");var words:=tr(label.text)
	var stamp:=[words,size_,viewport]
	if stamp==status_fitted:return
	status_fitted=stamp
	var face:=label.get_theme_font("font");var most:=viewport.x*.40
	var wide:=0.
	for line:String in words.split("\n"):wide=maxf(wide,face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x)
	var one:=wide<=most and not "\n" in words
	var room:=Vector2(maxf(wide+4.,120.) if one else most,size_*(1.55 if one else 2.95))
	var pad:=Vector2(26,9)
	# A wrapping label remembers its former height, so one line is kept from wrapping.
	label.autowrap_mode=TextServer.AUTOWRAP_OFF if one else TextServer.AUTOWRAP_WORD_SMART
	elements.status_back.size=room+pad*2.
	elements.status_back.position=Vector2((viewport.x-room.x)*.5-pad.x,62.*ui_scale).round()
	label.position=elements.status_back.position+pad;label.size=room

func layout_narrow_header(viewport: Vector2) -> void:
	var w:=viewport.x
	var pixels:=1.0/ui_scale
	place("header",0,-7,w,58,pixels)
	place("brand_shield",6,4,34,34,pixels)
	place("weather",w-124,3,38,38,pixels)
	labels.world_title.add_theme_font_size_override("font_size",clampi(floori(w*.029),9,14))
	place("pause",w-84,3,38,38,pixels)
	place("settings",w-42,3,38,38,pixels)
	place("narrow_stock_bar",6,43,w-12,31,pixels)
	place("world_title",w*.34,3,w*.32,39,pixels)
	place("world_toggle",w*.30,3,w*.19,36,pixels)
	place("town_toggle",w*.50,3,w*.19,36,pixels)
	place("clock",46,5,60,34,pixels)
	labels.clock.add_theme_font_size_override("font_size",11)
	place("status_back",6,79,w-12,29,pixels)
	place("status_line",11,79,w-22,29,pixels)
	labels.status_line.add_theme_font_size_override("font_size",11)
	place("walk",w-117,112,107,32,pixels)
	place("hero_towns",w-249,112,128,32,pixels)
	place("wall_shape",w-117,147,107,32,pixels)
	place("wall_tier",w-117,182,107,32,pixels)

func layout_research_badge(viewport:Vector2,narrow:bool)->void:
	var fit:=clampf(viewport.y/1080.*sqrt(user_ui_scale),.63,1.04) if compact_hud else minf(ui_scale,1.2)
	if narrow:fit=clampf(minf(viewport.x/850.,viewport.y/940.),.43,.6)
	var origin:=Vector2(7,112 if narrow else 54*ui_scale)
	var frame:TextureRect=elements.research_frame
	frame.position=origin
	frame.size=Vector2(230,358)*fit
	for spec in [["research_icon",Vector2(36,19),Vector2(154,154)],["research_name",Vector2(39,130),Vector2(148,37)],["research_progress",Vector2(54,262),Vector2(122,10)],["research_all",Vector2(184.6,180),Vector2(40,40)],["research_eta",Vector2(44,271),Vector2(142,24)]]:
		var node:Control=elements[spec[0]]
		node.position=origin+spec[1]*fit
		node.size=spec[2]*fit
	labels.research_eta.add_theme_font_size_override("font_size",maxi(9,roundi(fit*15)))
	fit_discovery_title()
	for i in 4:
		var slot:Control=elements["research_queue_"+str(i)]
		slot.position=origin+(Vector2([25.2,64.8,114.8,164.8][i],[199.8,228.9,236.5,228.9][i])-Vector2(20,20))*fit
		slot.size=Vector2(40,40)*fit
		elements["research_queue_plus_"+str(i)].add_theme_font_size_override("font_size",maxi(12,roundi(26*fit)))

func fit_discovery_title()->void:
	var title:Label=labels.research_name
	var fit:float=elements.research_frame.size.x/230.
	var pt:=maxi(9,roundi(15.*fit))
	while pt>9 and ui_bold.get_multiline_string_size(title.text,HORIZONTAL_ALIGNMENT_CENTER,146.*fit,pt).y>35.*fit:pt-=1
	title.add_theme_font_size_override("font_size",pt)
	title.size=Vector2(148,37)*fit
	title.position=elements.research_frame.position+Vector2(39,130)*fit

const MAP_BUTTONS:={"zoom_in":Vector2(144.3,53.8),"zoom_out":Vector2(204.6,64.6),"center":Vector2(259.6,97.6),"layers":Vector2(293.4,152.5),"resource_layer":Vector2(298.4,214.5)}
## Where the seventh ring of the map corner stands on the screen: the catalogue of creatures.
var spare_ring:=Rect2()

## One size for both lower corners.
func corner_fit(viewport: Vector2) -> float:
	return minf(ui_scale,minf(viewport.x/1560.0,viewport.y/850.0))*(.74 if compact_hud or viewport.x<720.0 else 1.)

func layout_bottom(viewport: Vector2) -> void:
	var narrow:=viewport.x<720.0
	var fit:=corner_fit(viewport)
	var ratio:=fit/ui_scale
	var foot:=viewport.y/fit
	if narrow:foot-=76.0/fit
	var top:=foot-378.
	place("map_frame",0,top,346,378,ratio);place("map_ring",0,top,346,378,ratio)
	place("minimap",30.3,top+91.3,231.4,231.4,ratio)
	for key:String in MAP_BUTTONS:place(key,MAP_BUTTONS[key].x-27.8,top+MAP_BUTTONS[key].y-27.8,55.6,55.6,ratio)
	place("map_switch",67.3-31,top+70.3-31,62,62,ratio)
	spare_ring=Rect2(Vector2(298.4-27.8,top+276.5-27.8)*fit,Vector2(55.6,55.6)*fit)
	if not narrow:
		place("walk",14,top-52,150,42,ratio)
		place("hero_towns",166,top-52,167,42,ratio)
	place_selection(viewport)
	# Six round cards between the map and the chosen unit.
	var from:=354.0*fit if not narrow else 8.0
	var room:=(selection_edge(viewport)-10.0 if not narrow else viewport.x-8.0)-from
	if narrow:
		var bottom_px:=viewport.y-76.0
		var pixels:=1.0/ui_scale
		var tools_y:=maxf(52.0,bottom_px-123.0)
		for i in 6:place(["map_switch","zoom_in","zoom_out","center","layers","resource_layer"][i],6.0+34.0*i,tools_y,32,32,pixels)
		place("map_frame",4,bottom_px-88,89,87,pixels);place("map_ring",4,bottom_px-88,89,87,pixels)
		place("minimap",11,bottom_px-66,61,59,pixels)
	if dock_menu!=null:
		var wide:=clampf(150.0*user_ui_scale,132.0,180.0)
		var high:=minf(wide*1.5,viewport.y*.34)
		var bottom:=viewport.y-96.0 if narrow else viewport.y-10.0
		dock_menu.set_geometry(Vector2(from,bottom-high),Vector2(room,high),Vector2(wide,high))
	place_cards()

## The words in the disc need a certain size even on a small screen.
func selection_fit(viewport: Vector2) -> float:return maxf(corner_fit(viewport),.66)
func selection_edge(viewport: Vector2) -> float:return viewport.x-(ChosenCorner.FRAME.x+ChosenCorner.REACH+3.0)*selection_fit(viewport)
## Windows along the right side end above it.
func selection_top(viewport: Vector2) -> float:return viewport.y-(ChosenCorner.FRAME.y*selection_fit(viewport)+8.0 if viewport.x>=720.0 else 134.0)

## Who is chosen, how it is doing and what it can be told to do: the twin of the map corner.
func place_selection(viewport: Vector2) -> void:
	chosen_corner.relayout(viewport,selection_fit(viewport),viewport.x<720.0)
	for key in ["selection_info","selection_menu"]:elements[key].hide()

## The two map views are one switch: the lit half is where you are.
var shown_view:=-1
func mark_view() -> void:
	var now:=(1 if host.detail_mode else 0)+2*(hash(TranslationServer.get_locale())&0xffff)
	if now==shown_view:return
	shown_view=now
	for key:String in ["world_toggle","town_toggle"]:
		var tab:Button=elements[key];var here:bool=(key=="town_toggle")==host.detail_mode
		tab.text=tr("World") if key=="world_toggle" else tr("Town")
		tab.tooltip_text=tr("World map") if key=="world_toggle" else tr("Detail map");tab.accessibility_name=tab.tooltip_text
		for style:String in ["normal","hover","pressed"]:tab.add_theme_stylebox_override(style,bar_tab(style,here))
		for tint:String in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:tab.add_theme_color_override(tint,Color("fff0c4") if here else Color("bfb59b"))

func city_picture(_city: Dictionary) -> String:return city_portrait_path()

func facts_where(at: Dictionary) -> String:return tr("Tile %d · %d")%[int(at.c)+1,int(at.r)+1]

func city_facts(city: Dictionary) -> Array:
	var realm:Dictionary=city.economy.realms[int(city.team)];var pop:=floori(float(realm.pop))
	var lines:=[tr("%d residents · %d homes")%[pop,floori(Economy.housing_capacity(preload("res://scripts/district_context.gd").all_buildings(city)))]]
	var food:=preload("res://scripts/city_needs.gd").food_total(realm.resources);var rate:Variant=Trends.per_minute(int(city.id),"food")
	lines.append(tr("Food %s")%Overview.number(food)+("" if rate==null or absf(float(rate))<.05 else " (%s)"%Trends.label(rate)))
	var works:=0
	for b:Dictionary in city.economy.buildings:
		if not b.get("ready",true):works+=1
	lines.append(tr("%d under construction")%works if works>0 else tr("Nothing under construction"))
	return lines

func settler_facts(person: Dictionary) -> Array:
	var left:int=person.get("path",[]).size()
	return [facts_where(person),tr("On the way · %d tiles left")%left if left>0 else tr("Ready for orders")]

func army_facts(army: Dictionary) -> Array:
	var count:=0;var health:=0.0;var full:=0.0
	for unit:Dictionary in preload("res://scripts/army_management.gd").units(host.game,army):
		if float(unit.get("hp",0))<=0:continue
		count+=1;health+=float(unit.hp);full+=float(Economy.DATA.data.troops.get(unit.kind,{}).get("hp",unit.hp))
	var left:int=army.get("path",[]).size()
	return [tr("Units %d · health %d%%")%[count,roundi(100.0*minf(1.0,health/maxf(1.0,full)))],facts_where(army),tr("Exploring on its own") if army.get("autoExplore",false) else tr("On the way · %d tiles left")%left if left>0 else tr("Ready for orders")]

func ship_facts(ship: Dictionary) -> Array:
	var left:int=ship.get("path",[]).size()
	var work:=tr("On the way · %d tiles left")%left if left>0 else tr("Moored")
	if ship.has("fishingTrip"):work=tr("Returning with catch") if ship.fishingTrip.get("returning",false) else tr("Fishing")
	elif ship.get("autoSurvey",false):work=tr("Coastal guard") if ship.kind in ["warship","ram_galley"] else tr("Automatic fishing") if ship.kind=="fishing_boat" else tr("Exploring")
	elif ship.has("passageId"):work=tr("Hero aboard","player_hero") if ship.get("cargo")!=null else tr("Reserved for a hero","player_hero")
	elif ship.get("cargo") is Dictionary:work=tr("Troops aboard") if ship.cargo.kind=="army" else tr("Settler aboard")
	return [work,tr("%.0f HP")%float(ship.hp)]

var facts_clock:=0.0
var facts_for:=""
func refresh_selection_facts(delta: float) -> void:
	facts_clock+=delta
	var who:String=str(host.selected_entity)+str(host.detail_inspection)+str(host.active_city_index)+labels.selection_name.text+TranslationServer.get_locale()
	if facts_clock<.5 and who==facts_for:return
	facts_clock=0.0;facts_for=who
	var lines:=[]
	match str(host.selected_entity):
		_ when host.detail_inspection and host.detail_district.is_empty() and host.selected_entity not in ["detail_unit","player_hero"]:lines=[facts_where({"c":host.selected.x,"r":host.selected.y}),tr("You are only looking at this tile.")]
		"city":
			if host.city_created:lines=city_facts(host.game.cities[host.active_city_index])
		"army":
			if host.selected_army()!=null:lines=army_facts(host.selected_army())
		"ship":
			if host.selected_ship()!=null:lines=ship_facts(host.selected_ship())
		"building":
			var building:Variant=building_inspector.selected()
			if building!=null:
				var finished:bool=building.get("ready",true);var most:=maxf(1200 if building.type=="hall" else 350,float(building.get("maxHp",building.get("damageMaxHp",0))))
				lines=[tr("In use") if finished else tr("Under construction"),tr("Condition %d%%")%roundi(100.0*minf(1.0,float(building.get("hp",0))/most))]
				var staff:=float(building.get("workerLimit",Economy.DATA.data.buildings.get(building.type,{}).get("workers",0)))
				if staff>0:lines.append(tr("Workers %d / %d")%[roundi(float(building.get("assigned",0))),ceili(staff)])
		"player_hero":
			var p:Dictionary=host.game.playerHero
			lines=[tr("%.0f HP")%float(p.hp),facts_where(p.location)]
			if p.has("passage"):lines.append(host.JourneyUI.status(p))
		"detail_unit":
			var unit:Dictionary=host.game.units[host.detail_unit_source] if host.detail_unit_source>=0 and host.detail_unit_source<host.game.units.size() else {}
			if not unit.is_empty():lines=[tr("%.0f HP")%float(unit.get("hp",0))]
		"merchant":lines=[tr("A merchant on the road.")]
		_:
			if not host.settler.is_empty():lines=settler_facts(host.settler)
	chosen_corner.show_figures(lines)

func toggle_resource_layer() -> void:
	var automatic: bool=host.selected_entity=="settler" and (not host.city_created or host.settler_mode)
	if automatic:resource_details_open=not resource_details_open
	else:
		resource_overlay.toggle_manual();resource_details_open=resource_overlay.manual
	refresh_tile_resources()

func refresh_tile_resources() -> void:
	if tile_panel==null:return
	var position: Vector2i=host.selected if host.selected.x>=0 and host.selected.y>=0 else host.player
	if host.detail_mode and is_instance_valid(host.detail_root):position=host.detail_root.tree_cell
	var key:=str(position.x)+":"+str(position.y)
	var show: bool=resource_overlay.manual or (host.selected_entity=="settler" and (not host.city_created or host.settler_mode))
	tile_panel.visible=resource_details_open and show and host.battle_view==null and (host.reveal_all or host.game.explored[0].has(key))
	if not tile_panel.visible:return
	var cell: Dictionary=host.grid[position.y*host.Grid.COLS+position.x]
	if cell.land:host.city_cell_data({"c":position.x,"r":position.y})
	var deposits:Dictionary=cell.get("deposits",{})
	var oil_known:bool="oil_drilling" in host.game.research[0].known
	var stamp:=[position,hash(deposits),int(host.game.seed),oil_known]
	if tile_resource_stamp==stamp:return
	tile_resource_stamp=stamp
	for node in tile_resources.get_children():
		tile_resources.remove_child(node);node.queue_free()
	tile_hint.hide()
	var shore:Variant=preload("res://scripts/coastal_habitats.gd").shoreline(position,host.grid)
	var place_name:="Tile %d · %d" % [position.x+1,position.y+1]
	if shore is Vector2:
		var coast=preload("res://scripts/coastal_habitats.gd")
		place_name=coast.NAMES[coast.kind(shore,int(host.game.seed))]+" · "+place_name
	tile_title.text=place_name
	for key_id:String in TILE_ART:
		var present:=bool(deposits.get(key_id,false))
		if key_id=="oil" and not oil_known:continue
		if not present and key_id not in ["wood","stone","water","grain","game","fish"]:continue
		var button:=Button.new()
		button.icon=ActionArt.coin(load("res://assets/ui/"+TILE_ART[key_id]+".webp"))
		UiTheme.seat(button,46)
		button.self_modulate=Color.WHITE if present else Color(.55,.55,.55,.78)
		var caption:=str(TILE_LABELS[key_id])+(" · present" if present else " · missing")
		if present and key_id=="game":caption+=". A grey partridge taking flight gives away the hare's position."
		if present and key_id=="fish":
			caption+=". At sea, gulls show a feeding shoal of fish."
			if preload("res://scripts/fishery.gd").seal_bank(cell,int(host.game.seed)):caption+=" Seals are feeding on a rich fishing bank."
		button.tooltip_text=caption;button.accessibility_name=caption
		button.pressed.connect(show_resource_hint.bind(caption))
		tile_resources.add_child(button)

func show_resource_hint(caption:String)->void:
	tile_hint.text=caption;tile_hint.show()

func layout_categories(viewport:Vector2,narrow:bool)->void:
	var w:=viewport.x
	var height:=31. if narrow else 43.*ui_scale
	var y:=43. if narrow else 6.*ui_scale
	for i in HEADER_STOCK.size():
		var key:String=HEADER_STOCK[i]
		var x:float=8.+i*(w-16.)*.25 if narrow else w*[.176,.322,.466,.556][i]
		var span:float=(w-16.)*.25 if narrow else w*[.142,.140,.086,.096][i]
		var icon:=minf(span*.29,height*.86)
		var caption:Label=labels[key+"_caption"]
		var value:Label=labels[key+"_value"]
		var show_label:=height>=28. and span>=82.
		caption.visible=show_label
		var art_node:Control=elements[key+"_icon"]
		art_node.position=Vector2(x,y+(height-icon)*.5)
		art_node.size=Vector2.ONE*icon*.89
		art_node.position+=Vector2.ONE*icon*.055
		var area:=Vector2(x+icon+4.,y+height*.065)
		caption.position=area
		caption.size=Vector2(span-icon-5.,height*.47)
		caption.add_theme_font_size_override("font_size",clampi(floori(height*.31),9,15))
		value.position=area+Vector2(0,height*.37 if show_label else 0.)
		value.size=Vector2(span-icon-4.,height*(.57 if show_label else 1.))
		value.add_theme_font_size_override("font_size",clampi(roundi(height*.42),10,20))
		if key in ["food","materials"]:
			var strip:HBoxContainer=elements[key+"_preview"]
			var tight:=span<153.
			art_node.visible=not tight
			if tight:
				caption.position.x=x+3.
				caption.size.x=span-6.
			strip.position=Vector2(caption.position.x,value.position.y)
			var limit:=2 if key=="materials" else 3 if caption.size.x>=127. else 2 if caption.size.x>=64. else 1
			strip.set_meta("limit",limit)
			var font_size:=clampi(floori(height*.34),9,15)
			for j in strip.get_child_count():
				var entry:=strip.get_child(j)
				entry.visible=j<limit
				entry.get_child(0).custom_minimum_size=Vector2.ONE*float(font_size+1)
				entry.get_child(1).add_theme_font_size_override("font_size",font_size)
			value.hide()
			strip.show()
			if not snapshot.is_empty():refresh_stock_preview(key)
			strip.size=Vector2(caption.size.x,value.size.y)
		var button:Button=elements[key+"_button"]
		button.position=Vector2(x,y)
		button.size=Vector2(span,height)
	for key:String in ["gold","population"]:
		var x:=58.*ui_scale+w*(0. if key=="gold" else .056)
		var dim:=18.*minf(ui_scale,w/1672.)
		for suffix:String in ["_icon","_value","_button"]:elements[key+suffix].visible=not narrow
		elements[key+"_icon"].position=Vector2(x,29.*ui_scale)
		elements[key+"_icon"].size=Vector2.ONE*dim
		labels[key+"_value"].position=Vector2(x+dim+3.,27.*ui_scale)
		labels[key+"_value"].size=Vector2(w*.05-dim,22.*ui_scale)
		labels[key+"_value"].add_theme_font_size_override("font_size",maxi(9,roundi(dim*.79)))
		elements[key+"_button"].position=Vector2(x,27.*ui_scale)
		elements[key+"_button"].size=Vector2(w*.051,23.*ui_scale)

func scope_id()->int:
	if not host.city_created or not host.detail_mode or host.settler_mode:return -1
	if host.detail_inspection:
		var district:Dictionary=host.detail_district
		if district.is_empty():
			# A district of another owned city can be inspected read-only.
			var key:=preload("res://scripts/district_context.gd").key(host.selected)
			for parent:Dictionary in host.game.cities:
				if int(parent.team)==0 and parent.get("districts",{}).has(key):return int(parent.id)
			return -1
		return int(district.get("districtOf",-1)) if int(district.team)==0 else -1
	if host.active_city_index<0 or host.active_city_index>=host.game.cities.size():return -1
	var city:Dictionary=host.game.cities[host.active_city_index]
	return int(city.id) if int(city.team)==0 else -1

func update_snapshot()->void:
	var local_id:=scope_id()
	snapshot=Overview.scope(host.game,local_id,host.settler.get("cargo",{}))
	national_rate=ResearchRules.science_rate(host.game,0) if snapshot.local else snapshot.totals.science
	snapshot_stamp=[local_id,host.game.cities.size(),host.game.get("seed",0),TranslationServer.get_locale()]
	var name:String=str(snapshot.cities[0].name) if snapshot.local else str(Nations.NATIONS[0])
	labels.brand_name.text=name
	labels.brand_name.tooltip_text=name
	labels.population_value.text=Overview.number(snapshot.population)
	labels.gold_value.text=Overview.number(snapshot.stock.get("gold",0.))
	for key:String in HEADER_STOCK:
		var amount:float=snapshot.totals[key]
		var value:=Overview.number(amount,key=="science")
		if key=="science":value+=tr("/min")
		var caption:Label=labels[key+"_caption"]
		caption.text=tr(Overview.NAMES[key])
		if key=="materials" and ui_font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x>caption.size.x:
			caption.text=tr("Materials")
		if key=="science" and labels[key+"_value"].size.x<77.:value=Overview.number(amount,true)
		labels[key+"_value"].text=value
		elements[key+"_button"].accessibility_name=tr(Overview.NAMES[key])+" · "+value
		if key in ["food","materials"]:refresh_stock_preview(key)
	var left:=Trends.minutes_left(snapshot.totals.food,Overview.trend(snapshot,"food"))
	labels.food_value.add_theme_color_override("font_color",UiTheme.BAD if left<3. else Color("fff1cb"))

func refresh_stock_preview(key:String)->void:
	var strip:HBoxContainer=elements[key+"_preview"]
	var goods:=Overview.header_goods(key,snapshot.stock)
	var limit:=int(strip.get_meta("limit",2))
	var available:PackedStringArray=[]
	var tint:=UiTheme.BAD if key=="food" and Trends.minutes_left(snapshot.totals.food,Overview.trend(snapshot,"food"))<3. else Color("fff1cb")
	for i in strip.get_child_count():
		var entry:HBoxContainer=strip.get_child(i)
		entry.visible=i<mini(limit,goods.size())
		if not entry.visible:continue
		var good:String=goods[i]
		var icon:TextureRect=entry.get_child(0)
		if icon.get_meta("good","")!=good:
			icon.texture=stock_icon(good)
			icon.set_meta("good",good)
		var count:Label=entry.get_child(1)
		count.text=Overview.number(float(snapshot.stock.get(good,0.)))
		count.add_theme_color_override("font_color",tint)
		available.append(ResearchScreen.Catalog.good(good)+" "+count.text)
	elements[key+"_button"].accessibility_name=tr(Overview.NAMES[key])+" · "+", ".join(available)

func make_stock_preview(key:String)->void:
	var strip:=HBoxContainer.new()
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.clip_contents=true
	strip.add_theme_constant_override("separation",3)
	add_child(strip);elements[key+"_preview"]=strip
	for i in 3:
		var entry:=HBoxContainer.new()
		entry.mouse_filter=Control.MOUSE_FILTER_IGNORE
		entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.add_theme_constant_override("separation",2)
		strip.add_child(entry)
		var good_icon:=TextureRect.new()
		good_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		good_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		good_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		entry.add_child(good_icon)
		var count:=Label.new()
		count.mouse_filter=Control.MOUSE_FILTER_IGNORE
		count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		count.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		count.add_theme_font_override("font",ui_bold)
		count.add_theme_color_override("font_color",Color("fff1cb"))
		entry.add_child(count)

var stock_icons:Dictionary={}
func stock_icon(good:String)->Texture2D:
	if stock_icons.has(good):return stock_icons[good]
	var path:=UI+"ui-art-v263_res_"+str({"bread":"food","ore":"iron"}.get(good,good))+".webp"
	stock_icons[good]=load(path) if ResourceLoader.exists(path) else MarketArt.texture(good)
	return stock_icons[good]

func hover_stores(key:String)->void:
	if host.game.is_empty() or stores_panel==null or host.menu_open or research_screen.visible or game_menu.visible:return
	if stores_panel.visible and pinned:return
	show_stores(key,false)

func open_stores(key:String)->void:
	if stores_panel.visible and pinned and stores_kind==key:
		stores_panel.hide()
		return
	show_stores(key,true)

func show_stores(key:String,pin:bool)->void:
	update_snapshot()
	pinned=pin
	leave_time=0.
	if key!=stores_kind or not stores_panel.visible:
		stores_kind=key
		stores_scroll.scroll_vertical=0
		stores_signature=[]
	stores_panel.show()
	stores_panel.move_to_front()
	refresh_stores()
	position_stores()

func position_stores()->void:
	var viewport:=get_viewport_rect().size
	var anchor:Control=elements[stores_kind+"_button"]
	var width:=minf(viewport.x-12.,clampf(380.*sqrt(ui_scale),318.,455.))
	var top:=anchor.position.y+anchor.size.y+4.
	var height:=minf(viewport.y-top-10.,stores_body.get_combined_minimum_size().y+32.)
	stores_scroll.custom_minimum_size.y=maxf(20.,height-32.)
	stores_panel.size=Vector2(width,height)
	stores_panel.position=Vector2(clampf(anchor.position.x-6.,6.,viewport.x-width-6.),top)

func summary_line(text:String,value:String="",icon:Texture2D=null,accent:=false)->Label:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	stores_body.add_child(row)
	if icon!=null:
		var art_node:=TextureRect.new()
		art_node.texture=icon
		art_node.custom_minimum_size=Vector2.ONE*(36. if accent else 24.)
		art_node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art_node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(art_node)
	var title:=Label.new()
	title.text=text
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size",16 if accent else 13)
	title.add_theme_color_override("font_color",Color("f6ce81") if accent else Color("e3eded"))
	row.add_child(title)
	var number:=Label.new()
	number.text=value
	number.add_theme_font_override("font",ui_bold)
	number.add_theme_font_size_override("font_size",16 if accent else 13)
	number.add_theme_color_override("font_color",Color("ffedc5"))
	row.add_child(number)
	return number

func refresh_stores()->void:
	var key:=stores_kind
	var title:String=tr("Settler supplies") if snapshot.settler else str(snapshot.cities[0].name) if snapshot.local else tr("All your towns · %d")%snapshot.cities.size()
	var science:=key=="science"
	var suffix:=tr("/min") if science else ""
	var total_text:=Overview.amount(snapshot.totals[key])+suffix
	var rows:=[]
	if not snapshot.settler:
		if key=="food":
			var food_rate:Variant=Overview.trend(snapshot,"food")
			if food_rate!=null:rows.append([tr("Meals in city stores"),Overview.amount(snapshot.totals.food),null,"food"])
			rows.append([tr("Meals delivered to homes"),Overview.amount(snapshot.pantry)])
			rows.append([tr("Meals owned by families"),Overview.amount(snapshot.family_meals)])
			if snapshot.local:
				rows.append([tr("Until shortage without restocking"),tr("%.1f min")%snapshot.food_minutes])
			rows.append([tr("Water"),Overview.amount(snapshot.stock.get("water",0.)),art("ui-art-v263_res_water"),"water"])
		if key=="luxury":
			rows.append([tr("Luxury foods available to families"),"%d / %d"%[snapshot.access,snapshot.target]])
		if not snapshot.local:
			rows.append([tr("By town"),"",null,"",true])
			for city:Dictionary in snapshot.cities:
				rows.append([city.name,Overview.amount(city.totals[key])+suffix,art("ui-art-v263_cmd_city")])
	if science:
		rows.append([tr("Residents"),Overview.number(snapshot.population),elements.population_icon.texture])
		for city:Dictionary in snapshot.cities:
			if snapshot.settler:break
			if not snapshot.local:rows.append([city.name,"",null,"",true])
			var facts:Dictionary=city.science
			rows.append([tr("Base points"),Overview.amount(facts.base)])
			for source:Dictionary in facts.sources:
				rows.append([ResearchScreen.Catalog.name_of(source.kind),"×"+ResearchRules.point_text(source.factor),ResearchScreen.Catalog.Portraits.get_image(source.kind)])
			rows.append([tr("Research multiplier"),"×"+ResearchRules.point_text(facts.discoveryMultiplier)])
	else:
		rows.append([tr("In storage") if not snapshot.settler else tr("Cargo"),"",null,"",true])
		var absent:=PackedStringArray()
		for good:String in Overview.goods(key):
			var amount:=float(snapshot.stock.get(good,0.))
			if amount<.01:
				absent.append(ResearchScreen.Catalog.good(good))
				continue
			rows.append([ResearchScreen.Catalog.good(good),Overview.amount(amount),stock_icon(good),good])
		if key=="luxury" and snapshot.totals.luxury<.01:rows.append([tr("No luxury goods in storage."),""])
		elif key!="luxury" and not absent.is_empty():rows.append([tr("Out of stock: %s")%", ".join(absent),""])
		if key=="materials":rows.append([tr("Treasury"),Overview.number(snapshot.stock.get("gold",0.)),elements.gold_icon.texture,"gold"])
	var signature:=[title,key,snapshot_stamp,rows.map(func(row):return row[0])]
	if signature!=stores_signature:
		stores_signature=signature
		for child in stores_body.get_children():stores_body.remove_child(child);child.queue_free()
		stores_values.clear()
		stores_trends.clear()
		stores_body.add_theme_constant_override("separation",5)
		stores_body.add_child(UiTheme.header(tr(Overview.NAMES[key]),stores_panel.hide,18))
		stores_values[-1]=summary_line(title,"",elements[key+"_icon"].texture,true)
		for index in rows.size():
			var row:Array=rows[index]
			var label:=summary_line(row[0],"",row[2] if row.size()>2 else null,row.size()>4)
			stores_values[index]=label
			if row.size()>3 and not row[3].is_empty():
				var trend:=Label.new()
				trend.custom_minimum_size.x=65
				trend.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
				trend.add_theme_font_size_override("font_size",11)
				label.get_parent().add_child(trend)
				label.get_parent().move_child(trend,label.get_index())
				stores_trends[index]=trend
		if science:
			stores_body.add_child(ActionArt.medal("research",tr("Technology tree"),open_research,false,false))
		elif host.city_created:
			var goods_button:=Button.new()
			goods_button.text=tr("All supplies") if snapshot.local else tr("Towns")
			goods_button.pressed.connect(func():
				stores_panel.hide()
				if snapshot.local:host.show_resource_details()
				else:dock_menu.open_menu("cities"))
			stores_body.add_child(goods_button)
			var orders:=Button.new();orders.text=tr("Supplies");ActionArt.decorate(orders,"medallions/parcel",24)
			orders.pressed.connect(func():
				stores_panel.hide()
				dock_menu.open_market("orders"))
			stores_body.add_child(orders)
		position_stores.call_deferred()
	stores_values[-1].text=total_text
	for i in rows.size():
		stores_values[i].text=rows[i][1]
		if not stores_trends.has(i):continue
		var rate:Variant=Overview.trend(snapshot,rows[i][3])
		stores_trends[i].text=Trends.label(rate) if rate!=null else ""
		stores_trends[i].add_theme_color_override("font_color",UiTheme.TEXT_DIM if rate==null or absf(float(rate))<.05 else UiTheme.GOOD if rate>0 else UiTheme.BAD)

func set_user_ui_scale(value: float) -> void:
	user_ui_scale=clampf(value,0.7,1.5)
	var settings:=ConfigFile.new();settings.load(SETTINGS_PATH)
	settings.set_value("interface","scale",user_ui_scale);settings.save(SETTINGS_PATH)
	layout()

func set_compact_hud(value: bool) -> void:
	compact_hud=value
	var settings:=ConfigFile.new();settings.load(SETTINGS_PATH)
	settings.set_value("interface","compact_hud",value);settings.save(SETTINGS_PATH)
	layout()

func context_action(index: int) -> void:
	if host.detail_inspection and host.detail_district.is_empty() and host.selected_entity not in ["detail_unit","player_hero"]:
		match index:
			0:host.toggle_detail()
			1:open_research()
			2:dock_menu.open_menu("journal")
			3:dock_menu.open_menu("diplomacy")
		return
	match host.selected_entity:
		"player_hero":
			match index:
				0:host.detail_unit_order=true;host.update_status(tr("Choose a destination for the unit."))
				1:host.PlayerMap.towns(host,elements.hero_towns)
				2:host.PlayerMap.stop(host)
				3:host.focus_selected_entity()
		"detail_unit":
			match index:
				0:host.detail_unit_order=true;host.update_status(tr("Choose a destination for the unit."))
				1:dock_menu.open_menu("armies")
				2:host.stop_detail_unit()
				3:host.focus_selected_entity()
		"building":
			match index:
				0:building_inspector.show_selected()
				1:dock_menu.open_menu("build")
				2:host.show_basic_labor()
				3:host.focus_selected_entity()
		"city":
			match index:
				0:open_city_overview()
				1:dock_menu.open_menu("build")
				2:host.show_training()
				3:host.show_basic_labor()
		"ship":
			match index:
				0:host.begin_ship_order()
				1:
					if host.selected_ship().kind=="transport":host.embark_ship("settler")
					else:host.toggle_sea_survey()
				2:
					if host.selected_ship().kind=="transport":host.embark_ship("army")
					else:host.return_to_berth()
				3:host.stop_selected_ship()
		"merchant":
			match index:
				0:dock_menu.open_menu("trade")
				1:host.toggle_detail()
				2:dock_menu.open_menu("journal")
				3:host.focus_selected_entity()
		"army":
			match index:
				0:host.begin_army_order()
				1:
					if host.selected_army()!=null and WorldDiscoveries.army_has_scout(host.game,host.selected_army()):host.toggle_auto_explore()
					else:dock_menu.open_menu("armies")
				2:host.stop_selected_army()
				3:host.focus_selected_entity()
		_:
			match index:
				0:host.begin_settler_order()
				1:host.choose_town_site()
				2:toggle_resource_layer()
				3:host.stop_selected_settler()

## Picture of the chosen thing, the point of it to look at and how much of its width is shown.
func chosen_picture()->Array:
	const HALF:=Vector2(.5,.5)
	match str(host.selected_entity):
		_ when host.detail_inspection and host.detail_district.is_empty() and host.selected_entity not in ["detail_unit","player_hero"]:return [UI+"ui-art-v263_cmd_map.webp",HALF,1.9]
		"city":
			var age:=clampi(int(host.game.ages[0]) if host.game.has("ages") else 0,0,3)
			return [[UI+"tech/settlement.webp",Vector2(.5,.43),.96],[UI+"tech/fortifications.webp",Vector2(.5,.33),.96],[UI+"tech/iron_markets.webp",Vector2(.5,.36),.94],[UI+"buildings/market.webp",Vector2(.5,.36),.96]][age]
		"building":
			var chosen:Variant=building_inspector.selected()
			if chosen!=null:
				var styles:=preload("res://scripts/house_period_styles.gd")
				var card:=styles.card_of(chosen,styles.campaign_age(host.game,0))
				if not card.is_empty():return [card,Vector2(.5,.53),.92]
				if ResourceLoader.exists(UI+"ui-art-v263_bld_"+str(chosen.type)+".webp"):return [UI+"ui-art-v263_bld_"+str(chosen.type)+".webp",HALF,1.7]
		"player_hero":
			var calling:String=host.game.playerHero.calling
			return [person_picture(preload("res://scripts/player_hud.gd").PORTRAITS.get(calling,"scout")),Vector2(.5,.36),1.12]
		"army":return [person_picture(leader_of(host.selected_army())),Vector2(.5,.36),1.12]
		"detail_unit":
			if host.detail_unit_source>=0 and host.detail_unit_source<host.game.units.size():return [person_picture(str(host.game.units[host.detail_unit_source].kind)),Vector2(.5,.36),1.12]
		"ship":
			var vessel:Variant=host.selected_ship()
			if vessel!=null and ResourceLoader.exists(UI+"fleet/"+str(vessel.kind)+".webp"):return [UI+"fleet/"+str(vessel.kind)+".webp",HALF,.95]
		"merchant":return [UI+"tech/trade_roads.webp",Vector2(.5,.40),.96]
	return [UI+"ui-art-v263_unit_settler.webp",Vector2(.5,.34),1.12]

func person_picture(kind:String)->String:
	var path:=UI+"ui-art-v263_unit_"+kind+".webp"
	return path if ResourceLoader.exists(path) else UI+"ui-art-v263_unit_scout.webp"

## The most numerous kind of an army stands for it.
func leader_of(army:Variant)->String:
	if army==null:return "scout"
	var count:={}
	for unit:Dictionary in preload("res://scripts/army_management.gd").units(host.game,army):
		if float(unit.get("hp",0))>0:count[str(unit.kind)]=int(count.get(str(unit.kind),0))+1
	var best:="scout"
	for kind:String in count:
		if not count.has(best) or int(count[kind])>int(count[best]):best=kind
	return best

var orders_shown:=""
func update_context_actions() -> void:
	var specs: Array=[]
	var selection: String="inspection" if host.detail_inspection and host.detail_district.is_empty() and host.selected_entity not in ["detail_unit","player_hero"] else host.selected_entity
	match selection:
		"inspection":specs=[["ui-art-v263_cmd_map","Switch map",true],["ui-art-v263_cmd_research","Discoveries",true],["ui-art-v263_cmd_city","Events",true],["ui-art-v263_cmd_city","Diplomacy",true]]
		"player_hero":
			var available:bool=not host.game.playerHero.has("passage")
			specs=[["kit/order_move","Move",available],["ui-art-v263_cmd_city",tr("Send to town","player_hero"),available],["kit/order_stop","Stop",true],["kit/order_focus","Focus",true]]
		"detail_unit":specs=[["kit/order_move","Move",true],["ui-art-v263_cmd_army","Armies",true],["kit/order_stop","Stop",true],["kit/order_focus","Focus",true]]
		"building":specs=[["ui-art-v263_cmd_city","Building info",true],["ui-art-v263_cmd_build","Building",true],["ui-art-v263_unit_worker","Workers",true],["kit/order_focus","Focus",true]]
		"city":specs=[["ui-art-v263_cmd_city","Town overview",true],["ui-art-v263_cmd_build","Build",true],["ui-art-v263_cmd_army","Recruit",true],["ui-art-v263_unit_worker","Labour",true]]
		"ship":
			var vessel:Variant=host.selected_ship()
			if vessel==null:return
			var empty:bool=not vessel.has("passageId") and vessel.get("cargo")==null and vessel.path.is_empty()
			specs=[["kit/order_move",tr("Sail or land"),true],["ui-art-v263_unit_settler",tr("Load the settler"),empty],["ui-art-v263_cmd_army",tr("Load the army"),empty],["kit/order_stop",tr("Stop"),true]]
			if vessel.kind!="transport":
				specs[0][1]=tr("Sail")
				var fishes:bool=vessel.kind=="fishing_boat";var guards:bool=vessel.kind in ["warship","ram_galley"]
				if vessel.get("autoSurvey",false):specs[1]=["ui-art-v263_cmd_explore",tr("Stop automatic sailing"),true,"Stop fishing" if fishes else "Stop guarding" if guards else "Stop exploring"]
				else:specs[1]=["ui-art-v263_cmd_explore",tr("Automatic fishing") if fishes else tr("Guard coast and transports") if guards else tr("Explore the coast"),true,"Go fishing" if fishes else "Guard the coast" if guards else "Explore the coast"]
				specs[2]=["ui-art-v263_cmd_city",tr("Return to home berth"),vessel.has("homeBerth"),"Return home"]
			if vessel.has("passageId"):
				for card:Array in specs:card[2]=false
		"merchant":specs=[["ui-art-v263_res_gold","Trade",true],["ui-art-v263_cmd_map","Map",true],["ui-art-v263_cmd_city","Events",true],["kit/order_focus","Focus",true]]
		"army":
			var scout: bool=host.selected_army()!=null and WorldDiscoveries.army_has_scout(host.game,host.selected_army())
			specs=[["kit/order_move","Move",true],["ui-art-v263_cmd_explore" if scout else "ui-art-v263_cmd_army","Stop automatic exploration" if scout and host.selected_army().get("autoExplore",false) else "Automatic exploration" if scout else "Armies",true,"Stop exploring" if scout and host.selected_army().get("autoExplore",false) else "Explore" if scout else "Armies"],["kit/order_stop","Stop",true],["kit/order_focus","Focus",true]]
		_:specs=[["kit/order_move","Move",true],["ui-art-v263_cmd_build","Choose town site",true],["ui-art-v263_res_wood","Resources",true],["kit/order_stop","Stop",true]]
	for i in 4:
		var button: Button=elements["action_"+str(i)]
		var path: String=UI+str(specs[i][0])+".webp"
		if button.icon==null or button.icon.resource_path!=path:button.icon=load(path);button.expand_icon=true
		button.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		# The tag beside the ring has room for a few words; the whole order stands in the hint.
		var brief:=str(specs[i][3]) if specs[i].size()>3 else str(specs[i][1])
		button.text=tr("Build","menu") if brief=="Build" else tr(brief)
		button.tooltip_text=str(specs[i][1])+(" · not available yet" if not specs[i][2] else "")
		button.accessibility_name=button.tooltip_text
		button.disabled=not specs[i][2]
	var now:="|".join([0,1,2,3].map(func(i):return elements["action_%d"%i].text+str(elements["action_%d"%i].disabled)))
	if now!=orders_shown:orders_shown=now;chosen_corner.place_orders()

func show_map_actions() -> void:
	open_action_popup(map_actions,elements.layers)

func open_action_popup(popup: PopupMenu, trigger: Control) -> void:
	popup.reset_size()
	var viewport:=get_viewport_rect().size
	var area:=trigger.get_global_rect()
	var wanted:=Vector2(area.position.x,area.position.y-popup.size.y-4.0)
	popup.position=Vector2i(clampf(wanted.x,4.0,maxf(4.0,viewport.x-popup.size.x-4.0)),maxf(4.0,wanted.y))
	popup.popup()

func show_selection_actions() -> void:
	selection_actions.clear()
	for i in 4:
		var button: Button=elements["action_"+str(i)]
		selection_actions.add_icon_item(button.icon,button.tooltip_text,i)
		selection_actions.set_item_icon_max_width(i,24)
		selection_actions.set_item_disabled(i,button.disabled)
	open_action_popup(selection_actions,elements.selection_info)

func map_action(id: int) -> void:
	match id:
		0:toggle_resource_layer()
		1:host.toggle_fog()
		2:host.select_player_settler()
		3:
			if host.city_created:
				host.switch_city(host.city_select.selected)
				if not host.detail_mode:host.toggle_detail()
			else:
				host.select_player_settler()
				if not host.detail_mode:host.toggle_detail()
		4:host.begin_army_order()
		5:host.open_selected_tile()
		6:dock_menu.open_menu("cities")
		7:
			host.refresh_army_options()
			if host.army_select.item_count>0:host.select_army_for_ui(0)
			else:host.update_status("First recruit warriors.")
		8:host.toggle_auto_explore()
		9:open_visible_rival()
		10:host.fpv_walker.start()

func open_visible_rival() -> void:
	var target: Variant=null
	for city in host.game.cities:
		if int(city.team)!=0 and Campaign.visible_now(host.game,0,city):target=city;break
	if target==null:
		for person in host.game.settlers:
			if int(person.team)!=0 and Campaign.visible_now(host.game,0,person):target=person;break
	if target==null:host.update_status("No opponent has been discovered yet. Send an explorer.");return
	if host.detail_mode:host.toggle_detail()
	host.selected=Vector2i(int(target.c),int(target.r));host.open_selected_tile()

func open_research() -> void:
	legacy_panel.visible=false
	stores_panel.visible=false
	research_screen.open_screen()

func toggle_menu() -> void:
	stores_panel.visible=false
	if game_menu.visible:game_menu.close_menu()
	else:game_menu.open_menu()

func set_main_cards_visible(value: bool) -> void:
	if value==cards_shown and elements.dock_background.visible==(value and not dock_menu.visible):return
	cards_shown=value
	place_cards(true)

func open_card(kind: String) -> void:
	stores_panel.visible=false
	# The lit tab closes its page again.
	if dock_menu.visible and dock_menu.kind==kind:dock_menu.close_menu();return
	if kind=="journal":
		notice_hint_left=0.
		notice_hint.hide()
		dock_menu.open_notice_board()
	else:dock_menu.open_menu(kind)

func open_city_overview() -> void:
	city_overview.open_screen()

func show_journal() -> void:
	stores_panel.visible=false
	dock_menu.open_menu("journal")

func change_zoom(factor: float) -> void:
	if not host.detail_mode:host.zoom_view(1 if factor>1.0 else -1);return
	host.zoom=clampf(host.zoom*factor,21.1,430.5)
	host.update_camera()

func update_notice_reminder(delta:float)->void:
	var amount:=TownNotices.unread(host.game)
	var entries:=TownNotices.items(host.game)
	var latest:=int(entries[0].id) if not entries.is_empty() else 0
	var identity:=int(host.game.get("seed",0))+1
	if identity!=notice_identity or latest<notice_last_id:
		notice_identity=identity;notice_last_id=latest;notice_hint_left=0.;notice_cooldown=0.
		if amount>0 and latest==1:notice_hint_left=7.
	notice_cooldown=maxf(0.,notice_cooldown-delta)
	if latest>notice_last_id:
		notice_last_id=latest
		if amount>0 and notice_cooldown<=0. and not dock_menu.visible:
			notice_hint_left=7.;notice_cooldown=12.
	notice_badge.text=str(amount)
	notice_badge.visible=amount>0
	var card:Control=elements.card_journal
	card.tooltip_text=tr("Notice board and journal")+" · "+tr("Unread: %d")%amount
	notice_hint_left=maxf(0.,notice_hint_left-delta)
	notice_hint.visible=amount>0 and notice_hint_left>0. and card.visible and not game_menu.visible
	if notice_hint.visible:
		notice_hint.size=Vector2(maxf(156.,notice_hint.get_combined_minimum_size().x),30.)
		notice_hint.position=Vector2(clampf(card.position.x+card.size.x-notice_hint.size.x,4.,maxf(4.,size.x-notice_hint.size.x-4.)),maxf(4.,card.position.y-34.))

func _process(delta: float) -> void:
	if host==null or host.game.is_empty() or labels.is_empty():return
	update_notice_reminder(delta)
	refresh_card_era()
	var traveller:Dictionary=host.game.get("playerHero",{})
	var travelling:=traveller.has("passage")
	elements.walk.visible=host.battle_view==null and host.game.get("winner")==null and (host.city_created or host.detail_mode or travelling)
	elements.hero_towns.visible=elements.walk.visible and host.PlayerMap.ready(traveller) and not host.build_placement_mode and not travelling
	elements.walk.text=tr("Journey","player_hero") if travelling else tr("Hero","player_hero")
	elements.walk.disabled=not host.city_created and not travelling
	elements.walk.tooltip_text=tr("Found your first town to play as a hero.","player_hero") if not host.city_created else tr("Play as your hero (H). Start at the capital or resume your journey.","player_hero")
	if travelling:elements.walk.tooltip_text=preload("res://scripts/player_travel.gd").status(traveller)
	elements.wall_shape.visible=host.wall_drawing_active();elements.wall_shape.text="Curved" if host.wall_shape=="curved" else "Straight"
	elements.wall_tier.visible=host.timber_size_active();elements.wall_tier.text=host.timber_size_label()
	elements.wall_tier.tooltip_text="Size (T): small / normal tower" if host.build_select.item_count>0 and host.build_select.get_item_metadata(host.build_select.selected)=="watchtower" else "Height (T): small / low / tall timber rampart"
	tile_clock+=delta
	if tile_clock>=0.4:
		tile_clock=0.0
		refresh_tile_resources()
		host.refresh_active_build_preview()
	trend_clock+=delta
	if trend_clock>=1.0:trend_clock=0.0;Trends.record(host.game)
	stores_clock+=delta
	var stamp_now:=[scope_id(),host.game.cities.size(),host.game.get("seed",0),TranslationServer.get_locale()]
	if stores_clock>=.6 or snapshot_stamp!=stamp_now:
		stores_clock=0.
		update_snapshot()
		if stores_panel.visible:refresh_stores();position_stores()
	if stores_panel.visible:
		var cursor:=get_local_mouse_position()
		var anchor:Control=elements[stores_kind+"_button"]
		if host.menu_open or research_screen.visible or dock_menu.visible or legacy_panel.visible or game_menu.visible or diplomacy_screen.visible or city_overview.visible:
			stores_panel.hide()
		elif not pinned:
			if stores_panel.get_rect().grow(5.).has_point(cursor) or anchor.get_rect().grow(3.).has_point(cursor):leave_time=0.
			else:leave_time+=delta
			if leave_time>.19:stores_panel.hide()
	var revision:=int(host.status.get_meta("revision",0))
	if revision!=status_revision:status_revision=revision;status_clock=0.0
	else:status_clock+=delta
	# Retain the current placement verdict until the ghost changes or closes.
	# Ambient notifications still update the normal timed status behind it.
	var placement_note: String=host.build_preview_note if host.build_placement_mode and host.detail_mode and not host.menu_open else ""
	labels.status_line.text=str(host.status.get_meta("message",host.status.text)) if placement_note.is_empty() else placement_note
	labels.status_line.tooltip_text=host.status.text if placement_note.is_empty() else placement_note
	labels.status_line.modulate=Color.WHITE if placement_note.is_empty() or not host.build_preview_blocked else Color("ffb29c")
	labels.status_line.visible=not placement_note.is_empty() or status_clock<8.0
	elements.status_back.visible=labels.status_line.visible
	if labels.status_line.visible:fit_status()
	var minutes:=int(host.elapsed)
	elements.weather.refresh(host.current_weather,host.daylight_hour())
	if get_viewport_rect().size.x<720 or labels.clock.size.x<80.:
		labels.clock.text="%02d:%02d" % [(8+minutes/60)%24,minutes%60]
	else:
		labels.clock.text="T%d · %02d:%02d" % [1+minutes/60,(8+minutes/60)%24,minutes%60]
	var research: Dictionary=host.game.research[0]
	var active: String=str(research.get("active",""))
	var queue: Array=research.get("queue",[])
	var first_discovery:bool=not host.city_created and not host.game.get("migrationV274",{}).is_empty()
	var stamp: String=("first_village" if first_discovery else active)+":"+str(queue)+TranslationServer.get_locale()
	if stamp!=last_research_art:
		last_research_art=stamp
		labels.research_name.text=tr("Settled Villages") if first_discovery else ResearchScreen.Catalog.title(active) if ResearchRules.DATA.data.techs.has(active) else tr("Choose a topic")
		fit_discovery_title()
		research_portrait(elements.research_icon,active)
		elements.research_icon.tooltip_text=labels.research_name.text
		for i in 4:
			var button: TextureButton=elements["research_queue_"+str(i)]
			var id: String=str(queue[i]) if i<queue.size() else ""
			research_portrait(button,id)
			button.self_modulate=Color(1,1,1,0.65) if id.is_empty() else Color.WHITE
			var plus: Label=elements["research_queue_plus_"+str(i)];plus.visible=id.is_empty()
			button.tooltip_text=tr("Queued #%d")%(i+1)+" · "+ResearchScreen.Catalog.title(id) if not id.is_empty() else tr("Free research slot")+" · "+tr("Choose a topic")
	var progress: ProgressBar=elements.research_progress
	var tech: Dictionary=ResearchRules.DATA.data.techs.get(active,{})
	progress.value=100.0*clampf(float(host.game.time)/maxf(1.0,float(host.game.migrationV274.get("until",120))),0.,1.) if first_discovery else 100.0*float(research.progress.get(active,0))/maxf(1.0,ResearchRules.research_cost(host.game,tech)) if not tech.is_empty() else 0
	var eta:Label=labels.research_eta
	var seconds:=0.
	if first_discovery:seconds=maxf(0.,float(host.game.migrationV274.get("until",120))-float(host.game.time))
	elif not tech.is_empty():
		var rate:=national_rate
		if rate>0.:seconds=maxf(0.,ResearchRules.research_cost(host.game,tech)-float(research.progress.get(active,0.)))*60./rate
	if first_discovery and seconds<=0.:eta.text=tr("Ready to settle")
	elif tech.is_empty() and not first_discovery:eta.text=tr("Technology tree")
	elif not first_discovery and research.get("ageWait") is Dictionary:eta.text=tr("Awaiting materials")
	elif not first_discovery and research.get("paused",false):eta.text=tr("Paused")
	else:eta.text="%d%%  ·  %s"%[floori(progress.value),ResearchScreen.research_clock(seconds)]
	elements.research_icon.tooltip_text=labels.research_name.text+" · "+eta.text
	if host.selected_entity=="player_hero" and not host.PlayerMap.ready(traveller):host.selected_entity="city" if host.city_created else "settler"
	if host.selected_entity=="detail_unit" and not host.detail_selection_valid():host.detail_unit_source=-1;host.selected_entity="city" if host.city_created else "settler"
	if host.selected_entity=="ship" and host.selected_ship()==null:host.selected_entity="city" if host.city_created and not host.settler_mode else "settler"
	if host.selected_entity=="merchant" and host.selected_merchant()==null:host.selected_entity="city" if host.city_created and not host.settler_mode else "settler"
	if host.selected_entity=="army" and host.selected_army()==null:host.selected_entity="city" if host.city_created and not host.settler_mode else "settler"
	if host.selected_entity=="building" and building_inspector.selected()==null:host.selected_entity="city" if host.city_created and not host.settler_mode else "settler"
	var local_selected: bool=host.selected_entity=="detail_unit" and host.detail_unit_source>=0 and host.detail_unit_source<host.game.units.size()
	var city_selected: bool=host.selected_entity=="city" and host.city_created
	var building_selected: bool=host.selected_entity=="building" and building_inspector.selected()!=null
	var building: Variant=building_inspector.selected() if building_selected else null
	var army_selected: bool=host.selected_entity=="army"
	var merchant_selected: bool=host.selected_entity=="merchant"
	var ship_selected: bool=host.selected_entity=="ship"
	var army: Variant=host.selected_army() if army_selected else null
	labels.selection_name.text=str(Economy.DATA.data.troops.get(host.game.units[host.detail_unit_source].kind,{}).get("name",host.game.units[host.detail_unit_source].kind)) if local_selected else "Map tile" if host.detail_inspection and host.detail_district.is_empty() else str(Economy.DATA.data.buildings.get(building.type,{}).get("name",building.type)) if building_selected else str(host.game.cities[host.active_city_index].name) if city_selected else "Army %d" % (int(army.get("id",0))+1) if army_selected else "Merchant" if merchant_selected else NavalRules.vessel_title(host.selected_ship().kind,NavalRules.fleet_era(host.game,int(host.selected_ship().team))) if ship_selected else "Settler"
	if host.selected_entity=="player_hero":labels.selection_name.text=str(traveller.name)
	chosen_corner.show_name(tr(labels.selection_name.text))
	var seen:=chosen_picture();chosen_corner.show_picture(seen[0],seen[1],seen[2])
	update_context_actions()
	var mythic_selected: bool=is_instance_valid(host.mythic_world.ui) and host.mythic_world.ui.inspector.visible
	chosen_corner.visible=not mythic_selected
	refresh_selection_facts(delta)
	mark_view()
	var pause_button: TextureButton=elements.pause
	var pause_art: String="ui-art-v306_play" if host.simulation_paused else "ui-art-v306_pause"
	if pause_button.texture_normal.resource_path != UI+pause_art+".webp":pause_button.texture_normal=art(pause_art)
	pause_button.tooltip_text="Resume the game (Space)" if host.simulation_paused else "Pause the game (Space)"
	pause_button.accessibility_name=pause_button.tooltip_text
