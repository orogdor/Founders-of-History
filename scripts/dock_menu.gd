extends Control

const CivicTool=preload("res://scripts/civic_tool.gd")
const Heroes=preload("res://scripts/roaming_heroes.gd")
const TownNotices=preload("res://scripts/town_notice_board.gd")
var journal_board:=true

const UiTheme = preload("res://scripts/ui_theme.gd")
const ActionArt=preload("res://scripts/ui_action_art.gd")

const Economy=preload("res://scripts/economy_rules.gd")
const Projects = preload("res://scripts/neighbourhood_projects.gd")
const BuildFeedback = preload("res://scripts/build_feedback.gd")
const CityRules=preload("res://scripts/city_build_rules.gd")
const Research=preload("res://scripts/research_rules.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Availability=preload("res://scripts/era_availability.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const CityOverview=preload("res://scripts/city_overview.gd")
const BUILD_ORDER=preload("res://data/build_catalog_order.json")
const UI:="res://assets/ui/"
const CATEGORIES:=[["all","All"],["housing","Homes"],["food","Food"],["resources","Production"],["harbor","Harbour"],["military","Defence"],["science","Science"],["services","Infrastructure"]]
const CATEGORY_TYPES:={
	"housing":"house well warehouse cellar market",
	"food":"hunter fisher farm field pasture mill bakery watermill windmill",
	"resources":"lumber forester saw quarry mason claypit pottery_kiln mine coal smelter smith coppermine tinmine bronze_foundry steelworks oilwell refinery nitrate powdermill engineworks master_workshop tailor tannery weaver flax_farm dye_garden",
	"military":"barracks archery crossbow_range stable armorer armor_workshop palisade watchtower stonewall stonetower reinforced_wall gatehouse castle keep siegeworkshop",
	"harbor":"dock quay harborcrane breakwater lighthouse harbor",
	"science":"library school public_school high_school study scriptorium academy university printer observatory monastery chapel polytechnic laboratory",
	"services":"standing_stones great_fountain triumphal_arch story_circle theater bridge road_depot cartwright guildhall merchant_house trade_yard trading_post taberna inn infirmary railstation powerplant autofactory airfield"
}
var host: Node
var hud: Control
var kind: String=""
var back: Button
var tall_back: Button
var tall_surface: Panel
var tall_title: Label
## Room for the page itself. The scroller can be pinned wider for a moment by the page it is replacing.
var room:=Vector2.ZERO
var close: TextureButton
## The pages of the dock, always in the same order, and the page each sub-page belongs to.
const PAGES:=[["cities","Towns","cmd_city"],["build","Build","cmd_build"],["armies","Armies","cmd_army"],["trade","Trade","res_gold"],["diplomacy","Diplomacy","medallions/deed"],["journal","Notices","medallions/book"]]
const PARENTS:={"city":"cities","labor":"cities","market":"trade","village_trade":"trade","ruins":""}
## Size of the round cards while they are the tabs of a page: web_hud.gd place_cards().
const TAB_RING:=78.0
var scroller: ScrollContainer
var row: HBoxContainer
var search: LineEdit
var card_size:=Vector2(150,225)
var refreshing:=false
var last_stamp: String=""
var refresh_clock:=0.0
var selected_village_id: String=""
var selected_ruins_id: String=""
var build_category: String="all"
var project_cards: Dictionary={}
var build_card_entries: Array[Dictionary] = []
var build_catalogue_stamp: Array = []
var build_filters: Control
var category_bar: HBoxContainer
var base_position:=Vector2.ZERO
var base_dimensions:=Vector2.ZERO
var diplomacy_feedback: String=""
var diplomacy_feedback_team: int=-1
var page_previous: TextureButton
var page_next: TextureButton
var page_tween: Tween
var market_panel:Control
var embedded_overview: AcceptDialog
var overview_title: Label
var overview_resources: HBoxContainer
var overview_research: Button
var overview_city_id: int=-1
var journal_filter: String="all"
const SEARCH_FROM:=5
const JOURNAL_KINDS:=[["all","All",""],["city","Towns","ui-art-v263_cmd_city"],["research","Research","ui-art-v263_cmd_research"],["war","War and threats","ui-art-v306_card_armies"],["trade","Trade and relations","ui-art-v306_card_trade"]]

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	visible=false
	back=Button.new();back.hide();add_child(back)
	tall_back=Button.new();tall_back.pressed.connect(leave_page)
	tall_back.hide()
	add_child(tall_back)
	tall_surface=Panel.new()
	tall_surface.hide()
	tall_surface.mouse_filter=Control.MOUSE_FILTER_STOP
	tall_surface.add_theme_stylebox_override("panel",UiTheme.sheet())
	add_child(tall_surface)
	tall_back.move_to_front()
	tall_title=Label.new();tall_title.visible=false;tall_title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tall_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	tall_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	tall_title.add_theme_font_override("font",UiTheme.title_font());tall_title.add_theme_color_override("font_color",Color("f3d997"));add_child(tall_title)
	close=UiTheme.close_button(close_menu);close.hide();add_child(close)
	scroller=ScrollContainer.new()
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroller.follow_focus=true
	add_child(scroller)
	row=HBoxContainer.new();row.add_theme_constant_override("separation",6)
	scroller.add_child(row)
	page_previous=UiTheme.round_button("back","Previous choices",page_cards.bind(-1),46);page_previous.hide();add_child(page_previous)
	page_next=UiTheme.round_button("next","Next choices",page_cards.bind(1),46);page_next.hide();add_child(page_next)
	var bar:=scroller.get_h_scroll_bar()
	bar.changed.connect(update_paging);bar.value_changed.connect(func(_value):update_paging())
	scroller.resized.connect(update_paging)

func update_paging() -> void:
	if page_previous==null or page_next==null:return
	var bar:=scroller.get_h_scroll_bar()
	var overflow:=bar.max_value-bar.page>2.0
	var show: bool=visible and kind not in ["city","market","labor","journal"] and overflow
	page_previous.visible=show;page_next.visible=show
	if not show:return
	page_previous.disabled=bar.value<=2.0
	page_next.disabled=bar.value+bar.page>=bar.max_value-2.0
	for button:TextureButton in [page_previous,page_next]:button.modulate=Color(.6,.6,.65,.55) if button.disabled else Color.WHITE

func page_cards(direction: int) -> void:
	var bar:=scroller.get_h_scroll_bar()
	var distance:=maxf(scroller.size.x*0.8,card_size.x*0.8)
	if kind=="build" and not build_card_entries.is_empty():
		var stride: float=build_card_entries[0].card.size.x+row.get_theme_constant("separation")
		distance=maxf(1,roundf(scroller.size.x/stride))*stride
	var target:=clampf(float(scroller.scroll_horizontal)+direction*distance,0,maxf(0,bar.max_value-bar.page))
	if page_tween!=null and page_tween.is_valid():page_tween.kill()
	page_tween=create_tween();page_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page_tween.tween_property(scroller,"scroll_horizontal",roundi(target),0.25)

func set_geometry(pos: Vector2,dimensions: Vector2,card: Vector2) -> void:
	base_position=pos;base_dimensions=dimensions;card_size=card
	var narrow:=dimensions.x<600.0
	var tall:=visible
	var root_page:=kind not in PARENTS
	# The round tabs ride on the upper edge; below them the filters or the name of the
	# sub-page, then the content.
	var top:=58.0 if root_page and kind!="build" else 124.0 if kind=="build" and not narrow else 146.0 if kind=="build" else 100.0
	var body:=218.0 if kind in ["cities","armies"] else 238.0 if kind in ["build","ruins"] else 400.0 if kind in ["city","market","labor"] else 272.0 if kind in ["diplomacy","trade"] else 330.0
	var height:=minf(maxf(card.y,top+body+22.0),maxf(card.y,pos.y+card.y-124.0))
	position=pos-Vector2(0,height-card.y);size=Vector2(dimensions.x,height)
	tall_surface.visible=tall;tall_surface.size=size
	close.visible=tall
	close.position=Vector2(size.x-58,14);close.size=Vector2(40,40)
	tall_back.visible=tall and not root_page
	tall_back.text="‹ "+tr("Back");tall_back.position=Vector2(24,60);tall_back.size=Vector2(96,34);tall_back.add_theme_font_size_override("font_size",15)
	tall_title.visible=tall and not root_page
	tall_title.text={"market":tr("City market"),"city":tr("Town overview"),"labor":tr("Labour"),"ruins":tr("Ruins"),"village_trade":tr("Village trade")}.get(kind,"")
	tall_title.position=Vector2(136,60);tall_title.size=Vector2(maxf(0,size.x-210),34)
	tall_title.add_theme_font_size_override("font_size",21)
	if tall and hud!=null and hud.dock_menu==self:hud.place_cards(true)
	scroller.position=Vector2(24,top)
	var gutter:=22.0
	# Keep content minimum heights from forcing the dock beyond the viewport.
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	# The outgoing row of trade cards can be wider than a phone. Disabling
	# scrolling before the row is replaced would pin the new market to that
	# old minimum width. Let wrapping content negotiate its actual width.
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if kind in ["journal","city","labor"] else ScrollContainer.SCROLL_MODE_AUTO
	row.size_flags_vertical=Control.SIZE_SHRINK_BEGIN if kind in ["build","cities","armies"] else Control.SIZE_FILL
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL if kind in ["journal","city","market","labor"] else Control.SIZE_FILL
	room=Vector2(maxf(0,size.x-scroller.position.x-gutter),maxf(0,size.y-scroller.position.y-gutter))
	scroller.size=room
	row.add_theme_constant_override("separation",12)
	var paging_size:=Vector2(46,46);var middle:=scroller.position.y+(scroller.size.y-paging_size.y)*.5
	page_previous.position=Vector2(-10,middle);page_next.position=Vector2(size.x-paging_size.x+10,middle)
	for button:TextureButton in [page_previous,page_next]:button.size=paging_size
	update_paging()
	if visible:rebuild()

func open_menu(mode: String) -> void:
	if not host.city_created and mode not in ["armies","cities","diplomacy","journal","trade","ruins","village_trade"]:
		host.update_status("Found a town first.");return
	if mode=="build":
		if host.detail_inspection and host.detail_district.is_empty():host.update_status("Open your town to build.");return
		if host.settler_mode:host.update_status("First choose a town.");return
	if host.build_placement_mode or host.town_tool!=null:host.cancel_build_placement()
	var returning_to_build:=mode=="build" and is_instance_valid(build_filters)
	if mode!=kind and not returning_to_build:
		if search!=null:search.text=""
		scroller.scroll_horizontal=0
		scroller.scroll_vertical=0
	if mode=="diplomacy" and kind!="diplomacy":diplomacy_feedback="";diplomacy_feedback_team=-1
	kind=mode;visible=true;last_stamp=""
	hud.set_main_cards_visible(false)
	hud.legacy_panel.visible=false
	set_geometry(base_position,base_dimensions,card_size)
	hud.place_cards(true)

## One step up: a sub-page returns to the page it was opened from.
func leave_page() -> void:
	var parent:String=PARENTS.get(kind,"")
	if parent.is_empty():close_menu()
	else:open_menu(parent)

func close_menu() -> void:
	release_labor()
	visible=false;kind="";host.cancel_build_placement()
	update_paging()
	hud.set_main_cards_visible(true)
	hud.place_cards(true)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and not host.build_placement_mode and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		close_menu();get_viewport().set_input_as_handled()
func _process(delta: float) -> void:
	if not visible:return
	if (not host.city_created and kind not in ["armies","cities","diplomacy","journal","trade","ruins","village_trade"]) or (kind=="build" and (host.settler_mode or (host.detail_inspection and host.detail_district.is_empty()))):
		close_menu();return
	refresh_clock+=delta
	if refresh_clock<1.0:return
	refresh_clock=0
	var city: Dictionary=host.game.cities[host.active_city_index] if host.city_created else {}
	if kind == "build":
		var context: Dictionary = host.current_build_context()
		if not context.is_empty():
			if catalogue_stamp(context) != build_catalogue_stamp:
				rebuild()
			else:
				refresh_build_cards(context)
		return
	if kind=="market" and not city.is_empty() and is_instance_valid(market_panel):
		market_panel.refresh(host,city)
		return
	if kind=="labor" and not city.is_empty():
		host.refresh_basic_labor();return
	if kind=="city" and not city.is_empty() and is_instance_valid(embedded_overview):
		if int(city.id)!=overview_city_id:rebuild()
		else:refresh_city_overview(city)
		return
	var stock: Dictionary=city.economy.realms[0].resources if not city.is_empty() else {}
	var stamp:=str(city.get("id",-1))+":"+str(stock)+":"+str(host.game.research[0].known)+":"+str(host.game.research[0].active)+":"+str(host.game.ages[0])+":"+str(host.game.armies.size())+":"+str(host.game.settlers)+":"+str(host.game.get("visionRevision",0))
	if kind=="diplomacy":stamp+=str(floori(host.game.time/60.))+str(host.game.get("relations",{}))+str(host.game.cities.map(func(c):return [c.team,c.economy.realms[c.team].pop]))
	elif kind=="journal":
		if journal_board:
			var entries:=TownNotices.items(host.game)
			stamp="board:"+str(floori(host.game.time/30.))+":"+str(entries[0].id if not entries.is_empty() else 0)+":"+str(TownNotices.unread(host.game))
		else:
			var logs:=0
			for c in host.game.cities:
				if int(c.team)==0:logs+=c.economy.realms[0].get("log",[]).size()
			stamp="journal:"+str(host.game.get("events",[]).size())+":"+str(logs)+":"+str(host.game.get("events",[]).back() if not host.game.get("events",[]).is_empty() else "")
	elif kind=="ruins":
		var site:=Discoveries.find_site(host.game,selected_ruins_id)
		stamp+=str(site)+str(float(host.game.time)>=float(site.get("surveyReadyAt",0)))+str(not site.is_empty() and Discoveries.party_at(host.game,site))
	elif kind=="village_trade":stamp+=str(Discoveries.find_site(host.game,selected_village_id).get("villageEconomy",{}))
	elif kind=="trade":stamp+=str(floori(float(host.game.time)/Discoveries.DAY))
	if stamp!=last_stamp:
		last_stamp=stamp
		if search==null or not search.has_focus():rebuild()

func clear_row() -> void:
	release_labor()
	for child in row.get_children():row.remove_child(child);child.queue_free()
	if is_instance_valid(build_filters):
		remove_child(build_filters)
		build_filters.queue_free()
		build_filters=null
	search=null;category_bar=null
	build_card_entries.clear()
	project_cards.clear()
	build_catalogue_stamp.clear()
	market_panel=null;embedded_overview=null;overview_title=null;overview_resources=null;overview_research=null;overview_city_id=-1

func rebuild() -> void:
	if refreshing or not visible:return
	refreshing=true
	var scroll_x:=scroller.scroll_horizontal
	var scroll_y:=scroller.scroll_vertical
	var filter: String=search.text if search!=null else ""
	var retain_search_focus := search != null and search.has_focus()
	var caret := search.caret_column if retain_search_focus else 0
	clear_row()
	match kind:
		"cities":populate_cities(filter)
		"city":populate_city_overview()
		"labor":populate_labor()
		"build":populate_buildings(filter)
		"armies":populate_armies(filter)
		"market":
			market_panel=preload("res://scripts/trade_panel.gd").new()
			market_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			row.add_child(market_panel)
			market_panel.refresh(host,host.game.cities[host.active_city_index])
		"trade":populate_villages()
		"village_trade":populate_village_offers()
		"ruins":populate_ruins()
		"diplomacy":populate_diplomacy()
		"journal":populate_journal()
	if retain_search_focus and search != null:
		search.grab_focus()
		search.caret_column = mini(caret, search.text.length())
	scroller.set_deferred("size",room)
	scroller.set_deferred("scroll_horizontal",scroll_x)
	scroller.set_deferred("scroll_vertical",scroll_y)
	call_deferred("update_paging")
	refreshing=false

func release_labor() -> void:
	if is_instance_valid(host.labor_scroll) and host.labor_scroll.get_parent()!=host.labor_dialog:
		host.labor_scroll.reparent(host.labor_dialog)

func populate_labor() -> void:
	var holder:=Control.new();holder.custom_minimum_size=Vector2(maxf(180,room.x-2),room.y);row.add_child(holder)
	host.labor_scroll.reparent(holder);host.labor_scroll.custom_minimum_size=Vector2.ZERO
	host.labor_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.labor_structure_stamp="";host.refresh_basic_labor()

func building_category(type: String) -> String:
	for category in CATEGORY_TYPES:
		if type in str(CATEGORY_TYPES[category]).split(" "):return category
	return "services"

func available_buildings(city: Dictionary) -> Array:
	var indices: Dictionary={};var result: Array=[]
	for i in host.build_select.item_count:indices[str(host.build_select.get_item_metadata(i))]=i
	var team:=int(city.team);var known: Array=host.game.research[team].known;var age:=int(host.game.ages[team])
	for type in BUILD_ORDER.data:
		if type=="hall" or not indices.has(type):continue
		if int(CityRules.DATA.data.age.get(type,9))>age:continue
		var tech: String=Research.DATA.data.build_tech.get(type,"")
		if not tech.is_empty() and tech not in known:continue
		if Availability.building_successor(host.game,team,type)!=null:continue
		result.append(indices[type])
	return result

func rebuild_categories(available: Array) -> void:
	for child in category_bar.get_children():category_bar.remove_child(child);child.queue_free()
	var counts: Dictionary={"all":available.size(),"commons":CivicTool.C.KINDS.size()}
	for i in available:
		var category:=building_category(str(host.build_select.get_item_metadata(i)))
		counts[category]=int(counts.get(category,0))+1
	var pictures := {"all":"hammer","commons":"design","housing":"parcel","food":"grain","resources":"tools",
		"harbor":"harbor","military":"castle","science":"book","services":"bridge","plans":"map"}
	var compact := size.x<600
	for entry in CATEGORIES.slice(0,1)+[["commons","Town life"]]+CATEGORIES.slice(1)+[["plans","Town plan"]]:
		var id: String=entry[0]
		var count:=int(counts.get(id,0))
		if count==0 and id!="plans":continue
		var text: String=tr(entry[1])
		var hide_title:bool=compact or (size.x<790 and counts.size()>=7)
		var button:=ActionArt.medal(pictures[id],"" if hide_title else text,select_build_category.bind(id),build_category==id)
		if id=="commons":
			button.name="TownLife"
			button.icon=ActionArt.coin(ActionArt.texture("tech/village_council"))
		button.tooltip_text=text+(" · "+str(count) if count else "")
		button.accessibility_name=button.tooltip_text
		button.add_theme_font_size_override("font_size",12 if size.x<760 else 14)
		button.custom_minimum_size.x=58
		category_bar.add_child(button)

func select_build_category(id: String) -> void:
	build_category=id
	if is_instance_valid(search):search.text=""
	scroller.scroll_horizontal=0
	rebuild()

func make_card(title: String,art_name: String,subtitle: String,action: Callable,enabled:=true,catalogue_size:=Vector2.ZERO) -> Button:
	var catalogue:=catalogue_size!=Vector2.ZERO
	var dimensions:=catalogue_size if catalogue else card_size
	var button:=Button.new();button.flat=true;button.custom_minimum_size=dimensions;button.size=dimensions
	button.tooltip_text=title+(" · "+subtitle if not subtitle.is_empty() else "")
	button.disabled=not enabled
	if enabled:button.pressed.connect(action)
	var image:=TextureRect.new()
	var path:=UI+"ui-art-v263_"+art_name+".webp"
	if art_name.begins_with("tech/"):path=UI+art_name+".webp"
	if art_name.begins_with("res://"):path=art_name
	if ResourceLoader.exists(path):image.texture=load(path)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.anchor_left=0.065;image.anchor_right=0.935;image.anchor_top=0.05;image.anchor_bottom=0.69
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(image)
	var frame:=TextureRect.new();frame.name="Frame";frame.texture=UiTheme.Gilt.kit("deed")
	frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;frame.stretch_mode=TextureRect.STRETCH_SCALE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);frame.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(frame)
	var label:=Label.new();label.text=title
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.clip_text=true
	label.add_theme_color_override("font_color",Color("24170d"));label.add_theme_font_size_override("font_size",clampi(roundi(dimensions.x*0.099),11,16) if catalogue else maxi(8,roundi(dimensions.x*0.12)));label.add_theme_font_override("font",hud.ui_bold)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.anchor_left=0.09;label.anchor_right=0.91;label.anchor_top=0.65 if catalogue else 0.70;label.anchor_bottom=0.80 if catalogue else 0.86 if not subtitle.is_empty() else 0.93
	if catalogue:
		var font_size:=label.get_theme_font_size("font_size")
		while font_size>10 and hud.ui_bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>dimensions.x*.81:
			font_size-=1
		label.add_theme_font_size_override("font_size",font_size)
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(label)
	if not subtitle.is_empty():
		var detail:=Label.new();detail.text=subtitle;detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.clip_text=true;detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		detail.add_theme_color_override("font_color",Color("3d2815"));detail.add_theme_font_size_override("font_size",maxi(11 if catalogue else 7,roundi(dimensions.x*0.08)))
		detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);detail.anchor_left=0.09;detail.anchor_right=0.91;detail.anchor_top=0.84;detail.anchor_bottom=0.97;button.add_child(detail)
	if not enabled:button.modulate=Color(0.6,0.6,0.6,1)
	if catalogue:
		button.accessibility_name=title
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		button.mouse_entered.connect(func():
			if not button.disabled:frame.texture=UiTheme.Gilt.kit("deed_lit");image.self_modulate=Color(1.12,1.10,1.05))
		button.mouse_exited.connect(func():frame.texture=UiTheme.Gilt.kit("deed");image.self_modulate=Color.WHITE)
	return button

func add_card(title: String,art_name: String,subtitle: String,action: Callable,enabled:=true) -> void:
	row.add_child(make_card(title,art_name,subtitle,action,enabled))

## A town, a settler, an army or a ship: portrait, name, facts and its own orders.
const TILE:=Vector2(318,204)
func tile(title: String,picture: String,facts: String,action: Callable,orders:=[],chosen:=false,enabled:=true) -> Button:
	var card:=Button.new();card.custom_minimum_size=TILE;card.focus_mode=Control.FOCUS_NONE
	card.tooltip_text=title;card.accessibility_name=title+". "+facts;card.disabled=not enabled
	if enabled:card.pressed.connect(action)
	UiTheme.card_button(card,chosen)
	var column:=VBoxContainer.new();column.mouse_filter=Control.MOUSE_FILTER_IGNORE;column.add_theme_constant_override("separation",8)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,14);card.add_child(column)
	var upper:=HBoxContainer.new();upper.mouse_filter=Control.MOUSE_FILTER_IGNORE;upper.add_theme_constant_override("separation",12);upper.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(upper)
	var face:=UiTheme.portrait(load(picture) if ResourceLoader.exists(picture) else ActionArt.texture("city"),108,chosen)
	face.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;upper.add_child(face)
	if not enabled:face.modulate=Color(.6,.6,.6)
	var words:=VBoxContainer.new();words.mouse_filter=Control.MOUSE_FILTER_IGNORE;words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;words.add_theme_constant_override("separation",3);upper.add_child(words)
	var name_label:=Label.new();name_label.text=title;name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;name_label.max_lines_visible=2;name_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_override("font",UiTheme.title_font());name_label.add_theme_font_size_override("font_size",17);name_label.add_theme_color_override("font_color",UiTheme.TEXT_TITLE);words.add_child(name_label)
	var body:=Label.new();body.text=facts;body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.max_lines_visible=4;body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("font_size",14);words.add_child(body)
	if not orders.is_empty():
		var bar:=HBoxContainer.new();bar.mouse_filter=Control.MOUSE_FILTER_IGNORE;bar.add_theme_constant_override("separation",6);column.add_child(bar)
		for order:Array in orders:
			var button:=Button.new();button.text=order[0];button.clip_text=true;button.custom_minimum_size.y=32;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			button.tooltip_text=order[0];button.add_theme_font_size_override("font_size",14);button.pressed.connect(order[1]);bar.add_child(button)
			if order.size()>2 and order[2]:UiTheme.make_primary(button)
	return card

func add_tile(title: String,art_name: String,facts: String,action: Callable,orders:=[],chosen:=false,enabled:=true) -> void:
	row.add_child(tile(title,art_name if art_name.begins_with("res://") else UI+"ui-art-v263_"+art_name+".webp",facts,action,orders,chosen,enabled))

func add_search_card(filter: String) -> void:
	var box:=PanelContainer.new();box.custom_minimum_size=Vector2(190,TILE.y);box.add_theme_stylebox_override("panel",UiTheme.card_box())
	var column:=VBoxContainer.new();column.alignment=BoxContainer.ALIGNMENT_CENTER;box.add_child(column)
	column.add_child(ActionArt.picture("medallions/search",Vector2(54,54)))
	search=LineEdit.new();search.placeholder_text=tr("Search…");search.text=filter;search.clear_button_enabled=true;search.text_changed.connect(search_changed);column.add_child(search)
	row.add_child(box)

func populate_cities(filter: String) -> void:
	host.refresh_city_options();host.refresh_settler_options()
	# Otsing on kasulik alles siis, kui valikuid on palju.
	var own_settlers: int=host.game.settlers.filter(func(p):return int(p.team)==0).size()
	if not filter.is_empty() or host.city_select.item_count+own_settlers>SEARCH_FROM:add_search_card(filter)
	if host.city_created and (filter.strip_edges().is_empty() or "recruit a settler".contains(filter.strip_edges().to_lower())):
		var reason:String=host.recruitment_reason()
		var city_name:=str(host.game.cities[host.active_city_index].name)
		var facts:=tr("45 wood · 20 stone · 15 food")+"\n"+(reason if not reason.is_empty() else tr("Founds your next town."))
		var recruit:=func():
			if host.recruit_new_settler():close_menu()
		var card:=tile(tr("Recruit a settler"),UI+"ui-art-v263_unit_settler.webp",facts,recruit,[] if not reason.is_empty() else [[tr("Recruit in %s")%city_name,recruit,true]])
		card.tooltip_text=city_name+" · "+(reason+" " if not reason.is_empty() else "")+host.Settlement.RECRUIT_TERMS
		row.add_child(card)
	for i in host.city_select.item_count:
		var id:=int(host.city_select.get_item_metadata(i))
		var city: Dictionary={};var index:=-1
		for at in host.game.cities.size():
			if int(host.game.cities[at].id)==id:city=host.game.cities[at];index=at;break
		if city.is_empty():continue
		if not filter.strip_edges().is_empty() and not str(city.name).to_lower().contains(filter.strip_edges().to_lower()):continue
		add_tile(str(city.name),hud.city_picture(city),"\n".join(hud.city_facts(city)),choose_city.bind(i),[[tr("Open town"),enter_city.bind(i),true],[tr("Overview"),overview_of.bind(i)]],index==host.active_city_index)
	for person in host.game.settlers:
		if int(person.team)!=0:continue
		if not filter.strip_edges().is_empty() and not ("settler "+str(int(person.id)+1)).contains(filter.strip_edges().to_lower()):continue
		add_tile(tr("Settler %d")%(int(person.id)+1),"unit_settler","\n".join(hud.settler_facts(person)),choose_settler.bind(int(person.id)),[[tr("Select"),choose_settler.bind(int(person.id))]],host.selected_entity=="settler" and host.settler==person)

func overview_of(index: int) -> void:
	choose_city(index);close_menu();hud.open_city_overview()

func choose_settler(id: int) -> void:
	if host.city_created:
		for i in host.settler_select.item_count:
			if int(host.settler_select.get_item_metadata(i))==id:host.settler_select.select(i);host.select_owned_settler();break
	else:
		for person in host.game.settlers:
			if int(person.team)==0 and int(person.id)==id:host.settler=person;host.select_player_settler();break
	close_menu()

func choose_city(index: int) -> void:
	host.city_select.select(index);host.switch_city(index);host.focus_selected_entity()

func enter_city(index: int) -> void:
	choose_city(index);close_menu()
	if not host.detail_mode:host.toggle_detail()

func populate_diplomacy() -> void:
	var names: Array=preload("res://scripts/match_setup.gd").NATIONS
	for team in range(1,host.game.ages.size()):
		var town_count:=0;var population:=0;var regions:=PackedStringArray()
		for city in host.game.cities:
			if int(city.team)!=team:continue
			town_count+=1;population+=floori(float(city.economy.realms[team].pop))
			if host.game.has("ecologyVersion") and host.game.explored[0].has("%d:%d"%[city.c,city.r]):
				var region:=preload("res://scripts/living_atlas.gd").place(host.grid[int(city.r)*preload("res://scripts/campaign_grid.gd").COLS+int(city.c)])
				if not region.is_empty() and not regions.has(region):regions.append(region)
		var current:=Diplomacy.relation(host.game,0,team)
		var panel:=PanelContainer.new();panel.custom_minimum_size.x=clampf(card_size.x*2.12,180,280)
		var style:=UiTheme.card_box();panel.add_theme_stylebox_override("panel",style)
		var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);panel.add_child(column);row.add_child(panel)
		var header:=HBoxContainer.new();column.add_child(header)
		header.add_child(preload("res://scripts/realm_shield.gd").of(team,Vector2(46,54)))
		var name:=Label.new();name.text=names[team];name.add_theme_font_override("font",UiTheme.title_font());name.add_theme_color_override("font_color",Color("f3d997"));name.add_theme_font_size_override("font_size",19);header.add_child(name)
		var divider:=HSeparator.new();column.add_child(divider)
		var counters:=HBoxContainer.new();counters.add_theme_constant_override("separation",10);column.add_child(counters)
		for data: Array in [["res_population",population,"Residents"],["bld_house",town_count,"Towns"]]:
			var icon:=TextureRect.new();icon.texture=load(UI+"ui-art-v263_"+str(data[0])+".webp");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(26,26);icon.tooltip_text=data[2];counters.add_child(icon)
			var count:=Label.new();count.text=str(data[1]);count.tooltip_text=data[2];counters.add_child(count)
		var relation:=Label.new();relation.text={"friendly":"Friendship","neutral":"Neutral","war":"War"}.get(current,current);relation.modulate=Color("df9a81") if current=="war" else Color("c4ceaf");column.add_child(relation)
		var pact:=Diplomacy.terms(host.game,0,team)
		var proposal:=Diplomacy.proposal(host.game,0,team)
		var details:=Button.new()
		details.text=tr("Treaties · Trust %d · Tension %d")%[pact.get("trust",0),pact.get("tension",0)]
		if not proposal.is_empty():
			var title:=tr("Alliance offer") if proposal=="alliance" else tr("Trade offer")
			details.text=tr("%s · %d min")%[title,ceili((float(pact.proposal.until)-host.game.time)/60.)]
			details.modulate=Color("ffdb88")
		if pact.get("allied",false):relation.text+=" · "+tr("Defensive alliance")
		if pact.get("embargo",false):relation.text+=" · "+tr("Trade embargo")
		details.add_theme_font_size_override("font_size",13)
		details.tooltip_text=tr("Open diplomacy to review treaties and war aims.")
		if not regions.is_empty():details.tooltip_text+="\n"+tr("Known regions")+" · "+", ".join(regions)
		details.pressed.connect(open_treaties.bind(team))
		column.add_child(details)
		if team==diplomacy_feedback_team and not diplomacy_feedback.is_empty():
			var message:=Label.new();message.text=diplomacy_feedback;message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(message)
		var choices:=HBoxContainer.new();choices.add_theme_constant_override("separation",5);column.add_child(choices)
		for entry in [["friendly","Friendship","gift"],["neutral","Neutral","shield"],["war","War","sword"]]:
			var button:=Button.new();button.text=tr("Peace") if current=="war" and entry[0]=="neutral" else tr(entry[1]);button.disabled=current==entry[0];button.tooltip_text="Current relation" if button.disabled else "Change relation: "+str(entry[1])
			if entry[0]=="war" and not Diplomacy.can_declare(host.game,0,team):
				button.disabled=true
				button.tooltip_text=tr("Peace, a truce or an alliance prevents war.")
			if entry[0]=="friendly" and (current=="war" or proposal=="friendly"):
				button.disabled=true
				button.tooltip_text=tr("Review the proposal above.") if proposal=="friendly" else tr("Agree on peace first.")
			button.icon=preload("res://scripts/mythic_ui.gd").icon(entry[2]);button.expand_icon=true;button.add_theme_constant_override("icon_max_width",27);button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size=Vector2(76,62);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.add_theme_font_size_override("font_size",11)
			button.pressed.connect(change_relation.bind(team,entry[0]));choices.add_child(button)

func open_treaties(team:int)->void:
	close_menu()
	hud.diplomacy_screen.open_screen(team)

func change_relation(team: int,status: String) -> void:
	var result:=Diplomacy.change_player_relation(host.game,team,status)
	diplomacy_feedback=str(result.get("error",""))
	diplomacy_feedback_team=team
	rebuild()

static func journal_kind(event: Dictionary) -> String:
	if event.has("creature"):return "war"
	var text:=str(event.get("text","")).to_lower()
	for word in ["discover","research","technolog"," era","science","invent"]:
		if text.contains(word):return "research"
	for word in ["war","army","armies","troops","battle","attack","raid","siege","captured","conquer","bandit","defen","killed","fell","enemy"]:
		if text.contains(word):return "war"
	for word in ["goods","ship","market","realms","friendship","peace","alliance","diplomac","merchant","trade","exchange"]:
		if text.contains(word):return "trade"
	if event.has("city") or text.contains("finished") or text.contains("founded") or text.contains("resident") or text.contains("town"):return "city"
	return "other"

func open_notice_board()->void:
	journal_board=true
	open_menu("journal")

func show_journal_page(board:bool)->void:
	journal_board=board
	scroller.scroll_vertical=0
	set_geometry(base_position,base_dimensions,card_size)

func notice_button(title:String,action:Callable)->Button:
	var button:=Button.new()
	button.text=title
	button.custom_minimum_size.y=30
	button.add_theme_font_size_override("font_size",14)
	button.pressed.connect(action)
	return button

func notice_done(id:int)->void:
	TownNotices.mark_read(host.game,id)
	rebuild()

const RaidKinds=preload("res://scripts/raid_kinds.gd")
func pay_ransom(entry:Dictionary)->void:
	var made:=RaidKinds.pay(host.game,str(entry.get("raid_id","")))
	host.update_status(str(made.error) if made.has("error") else tr("The bandits took %d gold and turned back.")%int(made.paid))
	TownNotices.mark_read(host.game,int(entry.id))
	rebuild()

func choose_first_priority(entry:Dictionary,priority:String)->void:
	if TownNotices.set_first_priority(host.game,entry,priority):notice_done(int(entry.id))
	else:rebuild()

func notice_action(entry:Dictionary,mode:String)->void:
	if mode=="explore":
		var scout:Variant=TownNotices.idle_scout(host.game)
		if scout!=null and not host.army_in_battle(scout):
			host.select_army_id(int(scout.get("id",0)))
			if is_same(host.selected_army(),scout):
				host.toggle_auto_explore()
				notice_done(int(entry.id))
				return
		host.update_status(tr("No idle explorer is available."),false)
		return
	if mode=="treaty":
		TownNotices.mark_read(host.game,int(entry.id))
		open_treaties(int(entry.envoy))
		return
	if mode=="map":
		focus_event(entry)
		return
	var town:=TownNotices.city_for(host.game,int(entry.city))
	if town.is_empty():
		host.update_status(tr("This town is no longer yours."),false)
		return
	for i:int in host.city_select.item_count:
		if int(host.city_select.get_item_metadata(i))==int(entry.city):
			host.city_select.select(i)
			host.switch_city(i)
			break
	match mode:
		"expedition":
			TownNotices.mark_read(host.game,int(entry.id))
			open_menu("cities")
		"supply_network":
			TownNotices.mark_read(host.game,int(entry.id))
			open_market("safety")
		"village":
			TownNotices.mark_read(host.game,int(entry.id))
			close_menu()
			hud.city_overview.open_village_plans()
		"overview":
			TownNotices.mark_read(host.game,int(entry.id))
			close_menu()
			hud.open_city_overview()
		"stocks":
			close_menu()
			hud.open_stores("food")
		"city":
			close_menu()
			hud.open_city_overview()
		"market":open_market("orders")
		"build":open_menu("build")
		_:open_menu("city")

func respond_to_hero(entry:Dictionary,answer:String)->void:
	var result := Heroes.respond(host.game,int(entry.hero_id),int(entry.city),str(entry.hero_raid),answer)
	host.update_status(result,false)
	rebuild()

func populate_hero_actions(entry:Dictionary,actions:HFlowContainer,column:VBoxContainer)->void:
	if not entry.has("hero_id"):return
	var hero := Heroes.request_for(host.game,int(entry.hero_id),str(entry.hero_raid))
	if hero.is_empty() or hero.phase!="ask" or str(hero.answer)!="" or float(host.game.time)>=float(hero.deadline):
		var state_label := Label.new()
		state_label.text=tr("Response pending") if not hero.is_empty() and hero.phase=="ask" and hero.answer in ["supplies","contract"] and float(host.game.time)<float(hero.deadline) else tr("Request closed")
		column.add_child(state_label)
		return
	actions.add_child(notice_button(tr("Provide %d bread") % Heroes.FOOD,respond_to_hero.bind(entry,"supplies")))
	actions.add_child(notice_button(tr("Hire for %d gold") % int(hero.quote),respond_to_hero.bind(entry,"contract")))
	actions.add_child(notice_button(tr("Decline"),respond_to_hero.bind(entry,"declined")))

const Days=preload("res://scripts/town_days.gd")

func decide_local(entry:Dictionary,choice:String)->void:
	var city:=TownNotices.city_for(host.game,int(entry.city))
	if not Days.choose(host.game,city,entry,choice):
		host.update_status(tr("The request expired or the town lacks supplies."),false)
	rebuild()

func council_buttons(entry:Dictionary,body:Label,actions:HFlowContainer)->void:
	var city:=TownNotices.city_for(host.game,int(entry.city))
	var choice:=str(entry.get("decision",""))
	if int(city.get("team",-1))!=0 or not Days.active(city,entry,host.game.time):
		body.text+="  ·  "+(tr(Days.CHOICES[choice][0]) if Days.CHOICES.has(choice) else tr("Closed"))
		return
	body.text+="  ·  "+tr("%d min left")%ceili((float(entry.until)-host.game.time)/60.)
	var stock:Dictionary=Days.realm(city).resources
	for key:String in Days.PROJECTS[entry.topic].slice(1):
		var policy:Array=Days.CHOICES[key]
		var caption:=tr("%s · %d %s")%[tr(policy[0]),policy[2],tr(str(policy[1]).capitalize())]
		var button:=notice_button(caption,decide_local.bind(entry,key))
		button.tooltip_text=tr(policy[3])
		button.disabled=float(stock.get(policy[1],0))<float(policy[2])
		actions.add_child(button)
		body.text+="\n"+tr(policy[0])+" · "+tr(policy[3])
	actions.add_child(notice_button(tr("Let it pass"),decide_local.bind(entry,"pass")))

func populate_notice_items(feed:VBoxContainer)->void:
	var entries:=TownNotices.items(host.game)
	if entries.is_empty():
		var empty:=Label.new()
		empty.text=tr("No important notices yet. The journal shows the full history of events.")
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		feed.add_child(empty)
		return
	for entry:Dictionary in entries:
		var frame:=PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var art:=UiTheme.card("normal" if entry.read else "lit",16,11)
		if not entry.read:art.ground_tint=Color(1.35,1.32,1.28)
		frame.add_theme_stylebox_override("panel",art);feed.add_child(frame)
		var column:=VBoxContainer.new();column.add_theme_constant_override("separation",5);frame.add_child(column)
		var heading:=Label.new()
		var turn:=floori(float(entry.time)/60.)+1
		heading.text=("%s · %s %d" if entry.read else "• %s · %s %d")%[entry.city_name,tr("Turn"),turn]
		heading.add_theme_color_override("font_color",Color("f1d794"))
		heading.add_theme_font_size_override("font_size",14)
		column.add_child(heading)
		var body:=Label.new();body.text=entry.text;body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size",15)
		column.add_child(body)
		var actions:=HFlowContainer.new()
		actions.add_theme_constant_override("h_separation",5)
		column.add_child(actions)
		if entry.kind=="council":council_buttons(entry,body,actions)
		elif entry.kind=="treaty":
			if TownNotices.live_offer(host.game,entry):
				var minutes:=ceili((float(entry.until)-host.game.time)/60.)
				actions.add_child(notice_button(tr("Review offer · %d min")%minutes,notice_action.bind(entry,"treaty")))
			else:body.text+=" · "+tr("Offer closed")
		elif entry.kind=="intro":
			var first_home:=TownNotices.city_for(host.game,int(entry.city))
			if not entry.has("decision") and float(host.game.time)<=2700. and not first_home.is_empty() and not first_home.get("besieged",false):
				for priority:String in TownNotices.FIRST_PRIORITIES:
					var policy:Array=TownNotices.Work.PRIORITIES[priority]
					var button:=notice_button(tr(policy[0]),choose_first_priority.bind(entry,priority))
					button.tooltip_text=tr(policy[1])
					actions.add_child(button)
		else:
			actions.add_child(notice_button(tr("Show on map"),notice_action.bind(entry,"map")))
			match str(entry.kind):
				"expedition":
					actions.add_child(notice_button(tr("Prepare a settler"),notice_action.bind(entry,"expedition")))
				"supply_network":
					actions.add_child(notice_button(tr("Supply settings"),notice_action.bind(entry,"supply_network")))
				"explore":
					if TownNotices.idle_scout(host.game)!=null:
						actions.add_child(notice_button(tr("Start exploring"),notice_action.bind(entry,"explore")))
				"discovery":
					for site:Dictionary in host.game.get("landmarks",[]):
						if site.kind!="ruins" or int(site.c)!=int(entry.c) or int(site.r)!=int(entry.r):continue
						var caption:=tr("Examine the ruins") if site.get("claimedBy")==null else tr("Read survey record")
						actions.add_child(notice_button(caption,open_survey.bind(int(entry.id),str(site.id))))
						break
				"village_plan":
					actions.add_child(notice_button(tr("Village plans"),notice_action.bind(entry,"village")))
				"village_trade":
					actions.add_child(notice_button(tr("Stocks"),notice_action.bind(entry,"stocks")))
					actions.add_child(notice_button(tr("Market orders"),notice_action.bind(entry,"market")))
				"hero_request":populate_hero_actions(entry,actions,column)
				"hero_quest_help":actions.add_child(notice_button("See the call for help",func():close_menu();host.open_hero_commissions(int(entry.city))))
				"hero_result":pass
				"ransom":
					var band:=RaidKinds.find(host.game,str(entry.get("raid_id","")))
					if band.has("ransom"):
						var pay:=notice_button(tr("Pay %d gold")%int(band.ransom),pay_ransom.bind(entry))
						pay.disabled=float(TownNotices.city_for(host.game,int(entry.city)).get("economy",{}).get("realms",[{"resources":{}}])[0].resources.get("gold",0))<float(band.ransom)
						pay.tooltip_text=tr("The band turns back, but it will be bolder next time.")
						actions.add_child(pay)
						actions.add_child(notice_button(tr("Refuse and fight"),notice_done.bind(int(entry.id))))
				"army_pay":
					actions.add_child(notice_button(tr("Armies"),func():open_menu("armies")))
					actions.add_child(notice_button(tr("Market, orders and taxes"),notice_action.bind(entry,"market")))
				"fever","siege","payroll","ambush":
					actions.add_child(notice_button(tr("Town overview"),notice_action.bind(entry,"overview")))
					if entry.kind=="siege":actions.add_child(notice_button(tr("Stocks"),notice_action.bind(entry,"stocks")))
				"food":
					actions.add_child(notice_button(tr("Stocks"),notice_action.bind(entry,"stocks")))
					actions.add_child(notice_button(tr("Market orders"),notice_action.bind(entry,"market")))
					actions.add_child(notice_button(tr("Building"),notice_action.bind(entry,"build")))
				"water","housing":
					actions.add_child(notice_button(tr("Building"),notice_action.bind(entry,"build")))
					if entry.kind=="water":actions.add_child(notice_button(tr("Stocks"),notice_action.bind(entry,"stocks")))
				_:
					actions.add_child(notice_button(tr("Town view"),notice_action.bind(entry,"city")))
					actions.add_child(notice_button(tr("Market orders"),notice_action.bind(entry,"market")))
		if not entry.read:actions.add_child(notice_button(tr("Mark as read"),notice_done.bind(int(entry.id))))

func populate_journal() -> void:
	var events: Array=host.game.get("events",[]).duplicate(true)
	for city in host.game.cities:
		if int(city.team)!=0:continue
		for event in city.economy.realms[0].get("log",[]):events.append({"time":float(event.get("time",0))+float(city.get("foundedAt",0)),"text":str(city.name)+" · "+str(event.get("text","")),"city":int(city.id),"c":int(city.c),"r":int(city.r)})
	events.sort_custom(func(a,b):return float(a.get("time",0))>float(b.get("time",0)))
	var feed:=VBoxContainer.new();feed.size_flags_horizontal=Control.SIZE_EXPAND_FILL;feed.custom_minimum_size.x=maxf(200,room.x-14);feed.add_theme_constant_override("separation",7);row.add_child(feed)
	var tabs:=HFlowContainer.new();tabs.add_theme_constant_override("h_separation",6);feed.add_child(tabs)
	var board_tab:=notice_button(tr("Notice board")+" (%d)"%TownNotices.unread(host.game),show_journal_page.bind(true))
	var log_tab:=notice_button(tr("Journal"),show_journal_page.bind(false))
	UiTheme.choose(board_tab if journal_board else log_tab,true)
	tabs.add_child(board_tab);tabs.add_child(log_tab)
	if host.city_created:
		var heroes_tab:=notice_button(tr("Heroes"),func():close_menu();host.open_hero_ledger())
		heroes_tab.name="HeroesTab"
		tabs.add_child(heroes_tab)
		var commissions:=notice_button("Tasks",func():close_menu();host.open_hero_commissions())
		commissions.name="HeroCommissionsTab";tabs.add_child(commissions)
	if journal_board:
		if TownNotices.unread(host.game)>0:tabs.add_child(notice_button(tr("Mark all as read"),notice_done.bind(-1)))
		populate_notice_items(feed)
		return
	# Filtrid: kategooria järgi.
	var chips:=HFlowContainer.new();chips.add_theme_constant_override("h_separation",6);chips.add_theme_constant_override("v_separation",6);feed.add_child(chips)
	var counts: Dictionary={}
	for event in events:
		var k:=journal_kind(event);counts[k]=int(counts.get(k,0))+1
	var group:=ButtonGroup.new()
	for entry in JOURNAL_KINDS:
		var chip:=Button.new();chip.toggle_mode=true;chip.button_group=group;chip.focus_mode=Control.FOCUS_NONE
		var amount:=events.size() if entry[0]=="all" else int(counts.get(entry[0],0))
		chip.text="%s (%d)" % [entry[1],amount];chip.custom_minimum_size.y=34
		chip.add_theme_font_size_override("font_size",13)
		if not str(entry[2]).is_empty():chip.icon=load(UI+entry[2]+".webp");chip.expand_icon=true;chip.add_theme_constant_override("icon_max_width",22)
		chip.button_pressed=journal_filter==entry[0]
		chip.pressed.connect(func():journal_filter=entry[0];rebuild())
		chips.add_child(chip)
	var shown:=events.filter(func(e):return journal_filter=="all" or journal_kind(e)==journal_filter or (journal_filter=="city" and journal_kind(e)=="other"))
	if shown.is_empty():
		var empty:=Label.new();empty.text="No events yet." if events.is_empty() else "No events in this group.";empty.add_theme_color_override("font_color",Color("c8bb9d"));feed.add_child(empty);return
	var kind_names: Dictionary={}
	for entry in JOURNAL_KINDS:kind_names[entry[0]]=entry[1]
	for i in mini(60,shown.size()):
		var event: Dictionary=shown[i]
		var category:=journal_kind(event)
		var item:=Button.new();item.custom_minimum_size.y=68;item.alignment=HORIZONTAL_ALIGNMENT_LEFT;feed.add_child(item)
		UiTheme.card_button(item);item.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		var content:=HBoxContainer.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_theme_constant_override("separation",12)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);content.offset_left=10;content.offset_right=-12;content.offset_top=6;content.offset_bottom=-6;item.add_child(content)
		var picture:=TextureRect.new();picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.custom_minimum_size=Vector2(48,52);picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var picture_path:="res://assets/mythic/portraits/%s_1.png"%str(event.get("creature",""))
		var category_art:=""
		for entry in JOURNAL_KINDS:
			if entry[0]==category:category_art=entry[2]
		if ResourceLoader.exists(picture_path):picture.texture=load(picture_path)
		elif not category_art.is_empty():picture.texture=load(UI+category_art+".webp")
		else:picture.texture=load(UI+"ui-art-v306_card_journal.webp")
		content.add_child(picture)
		var text_column:=VBoxContainer.new();text_column.mouse_filter=Control.MOUSE_FILTER_IGNORE;text_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_child(text_column)
		var time:=Label.new();time.text="Turn %d · %s"%[floori(float(event.get("time",0))/60)+1,kind_names.get(category,"Other")];time.add_theme_font_size_override("font_size",13);time.modulate=Color("c8ad74");time.mouse_filter=Control.MOUSE_FILTER_IGNORE;text_column.add_child(time)
		var message:=Label.new();message.text=str(event.get("text",""));message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;message.add_theme_font_size_override("font_size",15);message.mouse_filter=Control.MOUSE_FILTER_IGNORE;text_column.add_child(message)
		message.resized.connect(func():item.custom_minimum_size.y=maxf(68,message.size.y+38))
		if event.has("c") and event.has("r"):
			item.tooltip_text="Show on map";item.pressed.connect(focus_event.bind(event))
			var go:=Label.new();go.text="›";go.add_theme_font_size_override("font_size",26);go.add_theme_color_override("font_color",Color("c9a25a"));go.mouse_filter=Control.MOUSE_FILTER_IGNORE;go.size_flags_vertical=Control.SIZE_SHRINK_CENTER;content.add_child(go)
		else:item.focus_mode=Control.FOCUS_NONE

func focus_event(event: Dictionary) -> void:
	close_menu()
	if host.detail_mode:host.toggle_detail()
	host.selected=Vector2i(int(event.c),int(event.r));host.camera_target=host.cell_position(host.selected);host.zoom=30;host.update_camera()
	if event.has("creature"):host.mythic_world.select_tile(host.selected)

func populate_city_overview() -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	var body:=VBoxContainer.new();body.custom_minimum_size=Vector2(maxf(220,room.x-14),room.y)
	body.add_theme_constant_override("separation",3);row.add_child(body)
	overview_title=Label.new();overview_title.add_theme_font_override("font",hud.ui_bold)
	overview_title.add_theme_font_size_override("font_size",maxi(12,roundi(card_size.x*0.16)));overview_title.clip_text=true;body.add_child(overview_title)
	overview_resources=HBoxContainer.new();overview_resources.add_theme_constant_override("separation",7);body.add_child(overview_resources)
	overview_research=Button.new();overview_research.alignment=HORIZONTAL_ALIGNMENT_LEFT;ActionArt.decorate(overview_research,"medallions/book",30)
	overview_research.pressed.connect(hud.open_research);body.add_child(overview_research)
	var dialog:=CityOverview.new();dialog.host=host;body.add_child(dialog)
	var statistics: Control=dialog.scroll.get_child(0)
	statistics.reparent(body);statistics.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	dialog.grid.columns=2 if room.x<620 else 3 if room.x<900 else 4
	embedded_overview=dialog;overview_city_id=int(city.id)
	refresh_city_overview(city)

func refresh_city_overview(city: Dictionary) -> void:
	if not is_instance_valid(embedded_overview):return
	var team:=int(city.team);var age:=int(host.game.ages[team])
	overview_title.text=str(city.name)+" · "+tr(CityOverview.Catalog.AGE_NAMES[age])
	var cell: Dictionary=host.city_cell_data(city);var resources:=PackedStringArray();var resource_keys:=PackedStringArray()
	for key in cell.get("deposits",{}):
		if cell.deposits[key] and (key!="oil" or "oil_drilling" in host.game.research[team].known):
			resources.append(tr("Wild game") if key=="game" else Research.translated(str(Economy.DATA.data.resource_names.get(key,CityRules.DEPOSIT_NAMES.get(key,key)))));resource_keys.append(key)
	if overview_resources.get_meta("stamp","")!=str(resource_keys):
		overview_resources.set_meta("stamp",str(resource_keys))
		for child in overview_resources.get_children():overview_resources.remove_child(child);child.queue_free()
		for i in resource_keys.size():
			var resource: String=resource_keys[i];var path:=UI+"ui-art-v263_res_"+str({"game":"meat","cacao":"food","cocoa":"food","ore":"iron"}.get(resource,resource))+".webp"
			if resource=="game":path=UI+"ui-art-v263_bld_hunter.webp"
			if ResourceLoader.exists(path):
				var icon:=TextureRect.new();icon.texture=load(path);icon.custom_minimum_size=Vector2(29,29);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.tooltip_text=resources[i];overview_resources.add_child(icon)
			else:
				var label:=Label.new();label.text=resources[i];label.add_theme_font_size_override("font_size",11);overview_resources.add_child(label)
	overview_resources.tooltip_text=" · ".join(resources) if not resources.is_empty() else "No natural resources"
	var research: Dictionary=host.game.research[team];var active: String=str(research.get("active",""))
	overview_research.text=Research.translated(Research.DATA.data.techs[active].name) if Research.DATA.data.techs.has(active) else tr("Choose a topic")
	overview_research.tooltip_text=tr("Technology tree")
	embedded_overview.refresh()
func toggle_city_trade() -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	city.tradeDisabled=not city.get("tradeDisabled",false)
	host.update_status("Trade between towns paused." if city.tradeDisabled else "Trade between towns allowed.")
	rebuild()

func toggle_foreign_merchants(team: int) -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	var blocked: bool=not city.get("blockedMerchants",{}).get(str(team),false)
	Diplomacy.block_merchants(host.game,city,team,blocked)
	host.update_status("Merchants blocked." if blocked else "Merchants allowed.")
	rebuild()

func catalogue_stamp(city: Dictionary) -> Array:
	var team := int(city.team)
	return [city.id, city.c, city.r, host.game.ages[team], host.game.research[team].known.duplicate()]

func refresh_build_cards(city: Dictionary) -> void:
	if not project_cards.is_empty():
		refresh_projects(city)
	for entry in build_card_entries:
		refresh_build_card(city, entry)

func refresh_build_card(city: Dictionary, entry: Dictionary) -> void:
	var cost: Dictionary = host.placement_cost(city,"house") if entry.type=="house" else entry.cost
	var rule: String = host.city_build_error(city, entry.type)
	var missing := BuildFeedback.shortage(city.economy.realms[city.team].resources, cost)
	var subtitle := BuildFeedback.cost_line(cost)
	var extra := ""
	if not rule.is_empty():
		subtitle += "\n" + rule
	elif not missing.is_empty():
		subtitle += "\nMissing " + BuildFeedback.format(missing)
		extra = "\n"+tr("Order missing materials from the placement bar.")
	var card: Button = entry.card
	var detail: Label = entry.detail
	var survey:=preload("res://scripts/city_build_rules.gd").can_survey(entry.type,rule)
	if survey:subtitle+="\n"+tr("Locate nearby deposits")
	card.disabled = not rule.is_empty() and not survey
	card.modulate = Color(.62,.60,.57) if card.disabled else Color.WHITE
	entry.rule = rule
	var tooltip: String = entry.name + " · " + subtitle + extra
	if entry.type=="house" and city.has("districtOf") and host.district_is_county(city):
		var finished:=0
		var planned:=0
		for home:Dictionary in city.economy.buildings:
			if home.type!="house" or home.get("virtual",false) or float(home.get("hp",0))<=0.:continue
			if home.get("ready",false):finished+=1
			else:planned+=1
		tooltip+="\n"+tr("A working rural business and two finished homes form a village.")
		tooltip+="\n"+tr("Finished homes: %d · Under construction: %d")%[finished,planned]
		if finished>=2:
			if preload("res://scripts/ai_rural.gd").market_town(city):
				tooltip+="\n"+tr("Market town · five workplace slots. A market, inn and warehouse are permitted.")
			else:
				tooltip+="\n"+tr("Keep a working rural business, finish a trading post and build a third house to form a market town.")
	if Research.EDUCATION.has(entry.type):
		tooltip+="\n"+Research.education_label(entry.type)+"\n"+tr("Only the strongest building of each kind of education counts in a city.")
	var service: String = Economy.DATA.data.buildings[entry.type].get("service","")
	if not service.is_empty():tooltip += "\n" + service
	if card.tooltip_text != tooltip:card.tooltip_text = tooltip
	if detail.text != subtitle:detail.text = subtitle
	if entry.has("cost_icons"):
		var icon_stamp:=str(cost)+str(missing)
		if entry.get("cost_stamp","")!=icon_stamp:
			entry.cost_stamp=icon_stamp
			for child in entry.cost_icons.get_children():entry.cost_icons.remove_child(child);child.queue_free()
			var compact:=cost.size()>2
			var two_rows:=cost.size()>3
			var narrow:=cost.size()==3 and card.size.x<125
			var icon_size:=12 if narrow else 13 if two_rows else 15 if compact else 20
			var font_size:=9 if narrow else 10 if compact else 12
			var rows:=GridContainer.new()
			rows.columns=2 if two_rows else maxi(1,cost.size())
			rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
			rows.add_theme_constant_override("h_separation",1 if narrow else 3 if compact else 5)
			rows.add_theme_constant_override("v_separation",0)
			entry.cost_icons.anchor_top=.775 if two_rows else .80
			entry.cost_icons.add_child(rows)
			for key: String in cost:
				var pair:=HBoxContainer.new()
				pair.add_theme_constant_override("separation",1)
				pair.mouse_filter=Control.MOUSE_FILTER_IGNORE
				rows.add_child(pair)
				pair.add_child(ActionArt.picture(ActionArt.good(key),Vector2(icon_size,icon_size)))
				var amount:=Label.new()
				amount.text=str(ceili(float(cost[key])))
				amount.add_theme_font_size_override("font_size",font_size)
				amount.add_theme_font_override("font",hud.ui_bold)
				amount.add_theme_color_override("font_color",Color("a12d23") if missing.has(key) else Color("2c2417"))
				pair.add_child(amount)

# These are catalogue illustrations. The placement ghost still uses the city's
# actual era, material, footprint and any saved design.
const SCENES := {
	"hall":"village_council","hunter":"hunting","fisher":"fishing","harbor":"shipbuilding",
	"dock":"harbor_cranes","bridge":"bridges","field":"agriculture","pasture":"animal_husbandry",
	"mill":"milling","watermill":"watermills","stable":"horsemanship","library":"learning",
	"school":"literacy","merchant_house":"merchant_banking","trading_post":"commerce",
	"palisade":"fortifications","stonewall":"stone_fortifications","stonetower":"city_fortifications",
	"watchtower":"garrison_system","barracks":"military_supply","claypit":"pottery",
	"guildhall":"guilds","coal":"shaft_timbering","mason":"masonry","weaver":"medieval_crafts"
}

func building_art(type: String, city: Dictionary) -> String:
	var age: int = host.DetailView.Period.campaign_age(host.game,int(city.team))
	var painted := UI+"buildings/"+type+".webp"
	if (age>=3 or type in ["mine","smelter","smith","forester","quarry","lumber","quay","harborcrane","breakwater","lighthouse","standing_stones","great_fountain","triumphal_arch"]) and ResourceLoader.exists(painted):
		return painted
	# A card shows what will stand in the town. Land and water without a house on it says
	# more as a painted scene.
	var portrait := Period.card_path(type,maxi(int(host.DetailView.BUILD_RULES.data.age.get(type,0)),age)) if type not in ["bridge","road"] else ""
	if not portrait.is_empty() and type not in ["field","pasture","dock","coal","bridge"]:return portrait
	if SCENES.has(type):return "tech/"+SCENES[type]
	if not portrait.is_empty():return portrait
	var icon:="bld_"+type
	if ResourceLoader.exists(UI+"ui-art-v263_"+icon+".webp"):return icon
	var tech := "tech/"+str(Research.DATA.data.build_tech.get(type,"settlement"))
	return tech if ResourceLoader.exists(UI+tech+".webp") else "tech/settlement"

func make_build_filters(filter:String,available:Array)->void:
	build_filters=Control.new()
	build_filters.mouse_filter=Control.MOUSE_FILTER_IGNORE
	build_filters.size=Vector2(size.x,scroller.position.y)
	add_child(build_filters)
	search=LineEdit.new()
	search.placeholder_text=tr("Search town life…") if build_category=="commons" else tr("Search structures…")
	search.text=filter
	search.clear_button_enabled=true
	search.text_changed.connect(search_changed)
	search.add_theme_font_size_override("font_size",14)
	var narrow:=size.x<600
	var spyglass:=TextureButton.new()
	spyglass.name="BuildSearch"
	spyglass.ignore_texture_size=true
	spyglass.texture_normal=ActionArt.coin(ActionArt.texture("medallions/search"))
	spyglass.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	spyglass.size=Vector2(29,29)
	spyglass.tooltip_text=search.placeholder_text
	spyglass.accessibility_name=search.placeholder_text
	spyglass.pressed.connect(search.grab_focus)
	build_filters.add_child(spyglass)
	build_filters.add_child(search)
	category_bar=HBoxContainer.new()
	category_bar.add_theme_constant_override("separation",1)
	category_bar.position=Vector2(15,88 if narrow else 52)
	build_filters.add_child(category_bar)
	rebuild_categories(available)
	# Text sets a minimum width of its own. Reserve the entire search button
	# before fitting the category labels, including translated captions.
	var gap:=10.
	var max_bar:=size.x-30. if narrow else size.x-54.-96.-gap-category_bar.position.x
	if category_bar.get_combined_minimum_size().x>max_bar:
		for button:Button in category_bar.get_children():
			button.text=""
			button.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER
			button.custom_minimum_size.x=minf(58.,floorf(max_bar/category_bar.get_child_count())-1.)
	var needed:=category_bar.get_combined_minimum_size().x
	var left:=20. if narrow else maxf(size.x-54.-176.,category_bar.position.x+needed+gap)
	var width:=size.x-70. if narrow else size.x-54.-left
	if width<150.:search.placeholder_text=tr("Search…")
	category_bar.size=Vector2(max_bar if narrow else left-gap-category_bar.position.x,scroller.position.y-category_bar.position.y-4.)
	spyglass.position=Vector2(left,54 if narrow else 72)
	search.position=Vector2(left+33,53 if narrow else 70)
	search.size=Vector2(width,32)

func populate_buildings(filter: String) -> void:
	var city: Dictionary=host.current_build_context()
	build_catalogue_stamp = catalogue_stamp(city)
	var available:=available_buildings(city)
	make_build_filters(filter,available)
	var height:=clampf(scroller.size.y-16.0,105,215)
	var gap:=row.get_theme_constant("separation")
	var columns:=maxi(1,roundi((scroller.size.x+gap)/(clampf(height*.735,110,162)+gap)))
	var fit:=floorf((scroller.size.x+gap)/columns)-gap
	var dimensions:=Vector2(clampf(fit,105,168),height)
	if build_category=="commons":
		CivicTool.catalogue(self,city,dimensions,filter.strip_edges())
		return
	if build_category=="plans" and filter.strip_edges().is_empty():
		if city.has("districtOf") and int(city.team)==0 and preload("res://scripts/ai_rural.gd").market_town(city):
			var mother:=preload("res://scripts/house_family_budget.gd").parent_of(host.game,city)
			var why:=preload("res://scripts/market_charter.gd").reason(host.game,mother,city)
			add_card(tr("Grant town charter"),"tech/village_council",tr(why) if not why.is_empty() else tr("45 wood · 20 stone · 15 food · 20 water · 20 gold"),host.charter_market.bind(mother,city),why.is_empty())
		populate_projects(city,dimensions)
		return
	var visible_count:=0
	for i in available:
		var type: String=host.build_select.get_item_metadata(i)
		var definition: Dictionary=Economy.DATA.data.buildings[type]
		var category:=building_category(type)
		if build_category not in ["all","plans"] and category!=build_category:continue
		var building_name:=Research.translated(definition.name)
		if type=="house" and city.has("districtOf") and host.district_is_county(city):building_name=tr("Village house")
		if not filter.strip_edges().is_empty() and not (type+" "+building_name+" "+category).to_lower().contains(filter.strip_edges().to_lower()):continue
		var cost := BuildFeedback.cost_for(type)
		var local_art:=building_art(type,city)
		var card := make_card(building_name, local_art, BuildFeedback.cost_line(cost), choose_building.bind(i), true, dimensions)
		row.add_child(card)
		var entry := {"card":card, "detail":card.get_child(3), "type":type, "name":building_name, "cost":cost}
		entry.detail.hide()
		var costs:=HBoxContainer.new()
		costs.alignment=BoxContainer.ALIGNMENT_CENTER
		costs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		costs.anchor_left=.08
		costs.anchor_right=.92
		costs.anchor_bottom=.94
		costs.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(costs)
		entry.cost_icons=costs
		build_card_entries.append(entry)
		# A greyed card still answers a click: it says what the building is waiting for.
		card.gui_input.connect(func(event:InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and card.disabled:
				host.update_status(entry.get("rule",""),false))
		refresh_build_card(city, entry)
		visible_count+=1
	if visible_count==0:
		var empty:=Label.new();empty.text=tr("No structures found.")
		empty.add_theme_font_size_override("font_size",14);row.add_child(empty)

func populate_projects(city: Dictionary, dimensions: Vector2) -> void:
	var width := clampf((scroller.size.x-32.0)/3.0,136.0,220.0)
	for id: String in Projects.PLANS:
		var plan: Dictionary=Projects.PLANS[id]
		var illustration := UI+"neighbourhoods/"+id+".webp"
		var card:=make_card(plan.name,illustration," ",track_project.bind(id),true,Vector2(width,dimensions.y))
		var heading:=card.get_child(2) as Label
		heading.add_theme_font_size_override("font_size",clampi(roundi(width*0.085),14,19))
		var caption:=card.get_child(3) as Label
		caption.add_theme_font_size_override("font_size",13)
		caption.anchor_top=0.80
		caption.anchor_bottom=0.94
		row.add_child(card)
		project_cards[id]=card
	refresh_projects(city)

func refresh_projects(city: Dictionary) -> void:
	var sites:=Projects.survey(city.economy.buildings)
	for id: String in project_cards:
		var plan: Dictionary=Projects.PLANS[id]
		var state:=Projects.progress(id,sites)
		var card: Button=project_cards[id]
		var progress_label:=card.get_child(3) as Label
		var prefix: String="Finished" if state.complete else "Your target" if city.get("trackedNeighbourhood","")==id else "Choose a target"
		progress_label.text="%s  ·  %d/%d" % [prefix,state.ready,state.total]
		card.tooltip_text="%s · up to %d m. %s" % [plan.brief,plan.radius,plan.reward]
		card.accessibility_name="%s. %s. %s" % [plan.name,progress_label.text,card.tooltip_text]

func track_project(id: String) -> void:
	var city: Dictionary=host.current_build_context()
	if city.is_empty() or int(city.team)!=0: return
	city.trackedNeighbourhood=id
	close_menu()
	hud.opening_guide.refresh_elapsed=1.0

func open_projects() -> void:
	build_category="plans"
	if is_instance_valid(search): search.text=""
	open_menu("build")

func search_changed(_value: String) -> void:
	if not refreshing:rebuild()

func choose_public(key:String)->void:
	var ctx:Dictionary=host.current_build_context()
	if ctx.is_empty() or int(ctx.team)!=0 or host.settler_mode:return
	if not host.detail_mode:host.toggle_detail()
	if not host.can_build_on_detail():return
	close_menu()
	hud.building_inspector.hide()
	host.town_tool=CivicTool.new()
	hud.add_child(host.town_tool)
	host.town_tool.setup(host,key)

func choose_building_type(type: String) -> void:
	for index in host.build_select.item_count:
		if host.build_select.get_item_metadata(index) == type:
			choose_building(index)
			return

func choose_building(index: int) -> void:
	var city: Dictionary=host.current_build_context()
	if city.is_empty() or host.settler_mode:
		return
	var type: String=host.build_select.get_item_metadata(index)
	var rule: String = host.city_build_error(city, type)
	if not rule.is_empty() and not preload("res://scripts/city_build_rules.gd").can_survey(type,rule):host.update_status(rule);return
	if not host.detail_mode:host.toggle_detail()
	if not host.can_build_on_detail():return
	if visible:close_menu()
	else:host.cancel_build_placement()
	hud.building_inspector.hide()
	if type=="house" and host.house_mode==host.HouseSites.MANUAL and not host.manual_house_ready:
		host.house_mode=1
	host.build_select.select(index);host.update_field_controls(index)
	host.clear_building_preview();host.build_angle=null;host.wall_interior_flipped=false;host.build_placement_mode=true
	if preload("res://scripts/mineral_sites.gd").TYPES.has(type):
		host.update_status(tr("Deposits · Green: yours · Yellow: neutral · Red: foreign · Distance from view centre"))
		return
	if type=="house" and host.house_mode==0 and host.house_designer_id(type,city)!="house":
		host.update_status("Click the gate spot by the street or drag the yard depth. Ctrl + mouse wheel rotates the house.")
		return
	host.update_status("Drag along the water's edge: the quay follows the shore in straight runs. A click adds one section." if type=="quay" else "Drag from the shore out into the sea. A breakwater shelters the berths behind it." if type=="breakwater" else "Choose a spot on the edge of a finished quay." if type=="harborcrane" else "Choose dry ground near the sea or the head of a breakwater." if type=="lighthouse" else "Choose a dry spot within 50 m of the sea. Ships can be built from the shipyard panel." if type=="harbor" else "Choose a dry spot near the sea or a river. On a seashore the fisher's hut can build a boat." if type=="fisher" else "Place the boat jetty right at the waterline so one end stays on the bank." if type=="dock" else "Click for one rampart section or drag a longer rampart · C shape · T tier · R inner side." if type in ["palisade","stonewall","reinforced_wall"] else "Click a rampart to attach the tower or choose a free building spot." if type in ["watchtower","stonetower"] else "Choose a building spot on the detail map · Ctrl + mouse wheel rotates." if type!="field" else "Drag the field area on the detail map · Ctrl + mouse wheel rotates.")

func open_market(tab:String)->void:
	open_menu("market")
	if not is_instance_valid(market_panel):rebuild()
	market_panel.switch(tab)

func populate_villages() -> void:
	if host.city_created:
		var city:Dictionary=host.game.cities[host.active_city_index]
		var market:=make_trade_group(str(city.name),tr("Market, orders and taxes"),"cmd_city")
		var links:=GridContainer.new();links.columns=2;links.add_theme_constant_override("h_separation",8);links.add_theme_constant_override("v_separation",8);market.add_child(links)
		for pair in [["needs","grain","Households"],["orders","parcel","Supplies"],["routes","map","Routes"],["tax","coins","Taxes"]]:
			var link:=Button.new();link.text=tr(pair[2]);link.alignment=HORIZONTAL_ALIGNMENT_LEFT;link.size_flags_horizontal=Control.SIZE_EXPAND_FILL;link.custom_minimum_size.y=40;link.pressed.connect(open_market.bind(pair[0]));ActionArt.decorate(link,"medallions/"+pair[1],24)
			links.add_child(link)
	var research: Dictionary=host.game.research[0]
	var topic: String=Research.translated(Research.DATA.data.techs[research.active].name) if research.active!=null else tr("Choose a topic")
	var treasury:=make_trade_group("Kingdom treasury",topic,"cmd_research")
	var gold:=0.0
	for city in host.game.cities:
		if int(city.team)==0 and city.get("districtOf")==null:gold=maxf(gold,float(city.economy.realms[0].resources.get("gold",0)))
	var boost:=Button.new();boost.text="Speed up research\n40 gold → +12 points";boost.disabled=research.active==null or gold<40;ActionArt.decorate(boost,"research",22)
	if boost.disabled:boost.tooltip_text="Start a research." if research.active==null else "%d more gold needed." % ceili(40-gold)
	boost.pressed.connect(boost_research);treasury.add_child(boost)
	var count:=0
	for landmark in host.game.get("landmarks",[]):
		if Discoveries.village_type(landmark)!="traders":continue
		var discovered: bool=host.game.explored[0].has(str(int(landmark.c))+":"+str(int(landmark.r)))
		if not host.reveal_all and not discovered:continue
		var town:=Discoveries.trade_town(host.game,landmark,0)
		var place: String="Discover a village" if not discovered else "The town must be within %d tiles" % Discoveries.TRADE_RANGE if town.is_empty() else "Trading town "+str(town.name)
		var age:=Discoveries.village_age(host.game,landmark)
		var subtitle: String=place+" · tile %d:%d" % [int(landmark.c)+1,int(landmark.r)+1]
		var group:=make_trade_group(village_title(landmark)+" · "+["Stone Age","Bronze Age","Iron Age","Medieval","Renaissance","Industrial Age","Modern Age"][age],subtitle+"\n"+village_details(landmark),"res_gold")
		var locate:=Button.new();locate.text="Show on map";ActionArt.decorate(locate,"map",21);locate.pressed.connect(focus_village.bind(str(landmark.id)));group.add_child(locate)
		for offer in Discoveries.town_offers(host.game,landmark,town,age):
			var button:=Button.new();var price: String=""
			if offer.give.has("gold"):price=tr(" (%d gold)") % int(offer.give.gold)
			elif offer.get.has("gold"):price=tr(" (+%d gold)") % int(offer.get.gold)
			var missing:=trade_shortfall(town.economy.realms[0].resources,offer.give) if not town.is_empty() else {}
			button.text=tr(offer.label)+price
			ActionArt.decorate(button,offer_art(offer),21)
			button.disabled=not discovered or town.is_empty() or not missing.is_empty()
			if button.disabled:button.tooltip_text=place if not discovered or town.is_empty() else "Missing "+BuildFeedback.format(missing)
			button.pressed.connect(trade_from_group.bind(str(landmark.id),str(offer.id)));group.add_child(button)
		count+=1
	if count==0:
		make_trade_group(tr("Village trade"),tr("Send an explorer to survey the world. Goods from discovered merchant villages appear here."),"cmd_explore")

func offer_art(offer: Dictionary) -> String:
	var exchange: Dictionary=offer.get if offer.give.has("gold") else offer.give
	return ActionArt.good(str(exchange.keys()[0]))

func offer_card_art(offer: Dictionary) -> String:
	var texture:=ActionArt.texture(offer_art(offer))
	var file:=texture.resource_path.trim_prefix(UI).trim_suffix(".webp")
	return file.trim_prefix("ui-art-v263_") if file.begins_with("ui-art-v263_") or file.begins_with("tech/") else "res_gold"

func trade_shortfall(stock: Dictionary,cost: Dictionary) -> Dictionary:
	var missing: Dictionary={}
	for key in cost:
		var amount:=float(cost[key])-float(stock.get(key,0))
		if amount>0:missing[key]=amount
	return missing

func make_trade_group(title: String,subtitle: String,icon_name: String) -> VBoxContainer:
	var panel:=PanelContainer.new();panel.custom_minimum_size=Vector2(clampf(card_size.x*2.4,200,336),maxf(0,scroller.size.y-10.0))
	var style:=UiTheme.card_box();panel.add_theme_stylebox_override("panel",style)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;panel.add_child(scroll)
	var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",8);scroll.add_child(column);row.add_child(panel)
	var heading:=HBoxContainer.new();column.add_child(heading)
	heading.add_theme_constant_override("separation",10)
	var painting:String={"cmd_city":"tech/city_trade","cmd_research":"tech/guild_accounts","cmd_explore":"tech/trade_roads","res_gold":"tech/commerce"}.get(icon_name,"tech/city_trade")
	heading.add_child(UiTheme.portrait(ActionArt.texture(painting),66))
	var label:=Label.new();label.text=title;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.add_theme_font_override("font",UiTheme.title_font());label.add_theme_font_size_override("font_size",18);label.add_theme_color_override("font_color",UiTheme.TEXT_TITLE);heading.add_child(label)
	var description:=Label.new();description.text=subtitle;description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(description)
	return column

func focus_village(id: String) -> void:
	for landmark in host.game.get("landmarks",[]):
		if str(landmark.id)!=id:continue
		if host.detail_mode:host.toggle_detail()
		host.selected=Vector2i(int(landmark.c),int(landmark.r));host.camera_target=host.cell_position(host.selected)+Vector3(1,0,1);host.world_camera_target=host.camera_target;host.update_camera();return

func trade_from_group(id: String,offer_id: String) -> void:
	var result:=Discoveries.trade_with_village(host.game,id,offer_id,0)
	if result.has("error"):host.update_status(result.error)
	else:host.update_status(result.text);host.update_resources_status()
	rebuild()

func boost_research() -> void:
	var result:=Research.buy_research(host.game,0)
	if result.has("error"):host.update_status(result.error)
	else:host.update_status("Treasury: 40 gold → research sped up (+12 points), "+str(result.town))
	rebuild()

func open_village(id: String) -> void:
	selected_village_id=id
	open_menu("village_trade")

func populate_village_offers() -> void:
	var landmark: Dictionary={}
	for candidate in host.game.get("landmarks",[]):
		if str(candidate.id)==selected_village_id:landmark=candidate;break
	if landmark.is_empty():return
	make_trade_group(village_title(landmark),village_details(landmark),"res_gold")
	var town:=Discoveries.trade_town(host.game,landmark,0)
	if town.is_empty():
		add_card("Trade","res_gold","Needs a town within %d tiles" % Discoveries.TRADE_RANGE,func():pass,false)
		return
	var stock: Dictionary=town.economy.realms[0].resources
	var discovered: bool=host.game.explored[0].has(str(int(landmark.c))+":"+str(int(landmark.r)))
	for offer in Discoveries.town_offers(host.game,landmark,town,Discoveries.village_age(host.game,landmark)):
		var missing:=trade_shortfall(stock,offer.give)
		var note: String="Discover a village" if not discovered else "Missing "+BuildFeedback.format(missing) if not missing.is_empty() else "Needs "+BuildFeedback.format(offer.give)
		add_card(tr(offer.label),offer_card_art(offer),note,make_village_trade.bind(str(offer.id)),discovered and missing.is_empty())

func village_title(site: Dictionary) -> String:
	var key: String=site.get("villageEconomy",{}).get("profile","")
	return str(Discoveries.VILLAGE_PROFILES.get(key,{}).get("name","Merchant village"))

func village_details(site: Dictionary) -> String:
	var economy: Dictionary=site.get("villageEconomy",{})
	if economy.is_empty():return ""
	var profile: Dictionary=Discoveries.VILLAGE_PROFILES[economy.profile]
	var needs:=Discoveries.village_needs(site)
	var service:=str(Economy.DATA.data.buildings[profile.service].name) if int(economy.stage)>=2 else "New household" if int(economy.stage)>0 else ""
	var food:=float(economy.stock.bread)
	var output: String=BuildFeedback.format(profile.goods)
	var text: String=str(profile.work)+" · "+output+"\nFood stock %d" % floori(food)
	text+="\nNeeds "+(BuildFeedback.format(needs) if not needs.is_empty() else "little at the moment")
	if not service.is_empty():text+="\n"+service
	if int(economy.stage)<2:
		var target:=2*(int(economy.stage)+1)
		var coming:String="New household" if int(economy.stage)==0 else Economy.DATA.data.buildings[profile.service].name
		text+="\n%s · market days %d/%d"%[coming,mini(int(economy.tradeDays),target),target]
		if int(economy.tradeDays)>=target:text+=" · waiting for the day's food and work supplies"
	return text

func open_survey(notice_id:int,site_id:String)->void:
	TownNotices.mark_read(host.game,notice_id)
	open_ruins(site_id)

func open_ruins(id: String) -> void:
	selected_ruins_id=id
	open_menu("ruins")

func populate_ruins() -> void:
	var site:=Discoveries.find_site(host.game,selected_ruins_id)
	if site.is_empty():return
	var stage:=int(site.get("surveyStage",0))
	var party:=Discoveries.party_at(host.game,site)
	var clue: Dictionary=site.get("surveyClue",{})
	var summary:=Discoveries.clue_text(clue) if stage>=2 else "The first clue was found near the open entrance." if stage==1 else "Bring an explorer or settler to the ruins."
	if site.get("claimedBy")!=null:
		summary="Preserved intact." if site.get("ruinResolution")=="preserved" else "The find has been taken away."
		if not clue.is_empty():summary+="\n"+Discoveries.clue_text(clue)
	if site.has("relic") and stage<2:
		summary=tr("Survey in progress") if stage==1 else tr("Bring an explorer or settler to this site.")
	if site.has("recordVerifiedAt"):
		summary+="\n"+tr("The inscription was confirmed. The explorers earned 12 research points.")
	elif site.has("recordFrom"):
		summary+="\n"+tr("Resolve this find to confirm an earlier inscription for 12 research points.")
	elif site.has("recordTarget"):
		var linked:=Discoveries.find_site(host.game,str(site.recordTarget))
		if not linked.is_empty() and linked.get("claimedBy")==null:
			summary+="\n"+tr("Confirm the inscription at %d, %d for 12 more research points.")%[int(linked.c)+1,int(linked.r)+1]
	make_trade_group(site.get("title","Ancient ruins"),summary,"cmd_explore")
	if site.get("claimedBy")!=null:return
	if stage<2:
		var ready:=float(host.game.time)>=float(site.get("surveyReadyAt",0))
		var note: String="Needs an explorer on site" if not party else "The passage is being shored up" if not ready else "Examine the traces left in the chamber" if stage==1 else "Open the entrance"
		add_card("Continue exploring" if stage==1 else "Survey site" if site.has("relic") else "Open the entrance","cmd_explore",note,act_on_ruins.bind("survey"),party and ready)
	else:
		add_card("Take the find to the town","res_gold",BuildFeedback.format(site.reward),act_on_ruins.bind("recover"),party)
		var preserve:=tr("Documentation · +20 research")
		if not Discoveries.linked_site(host.game,site).is_empty():preserve+="\n"+tr("Follow the clue to confirm this record for 12 more research points.")
		add_card(tr("Preserve intact"),"cmd_research",preserve,act_on_ruins.bind("preserve"),party)

func act_on_ruins(action: String) -> void:
	var result: Dictionary=host.act_on_ruins(selected_ruins_id,action)
	if result.has("error"):host.update_status(result.error)
	rebuild()

func make_village_trade(offer_id: String) -> void:
	var result:=Discoveries.trade_with_village(host.game,selected_village_id,offer_id,0)
	if result.has("error"):host.update_status(result.error)
	else:host.update_status(result.text);host.update_resources_status()
	rebuild()
func populate_armies(filter: String) -> void:
	host.refresh_army_options()
	if not filter.is_empty() or host.army_select.item_count>SEARCH_FROM:add_search_card(filter)
	add_tile(tr("Recruit warriors"),"cmd_army",tr("Train warriors, scouts and siege crews in the active town.") if host.city_created else tr("Found a town first."),func():host.show_training(),[[tr("Recruit"),func():host.show_training(),true]] if host.city_created else [],false,host.city_created)
	var Pay:=preload("res://scripts/army_pay.gd")
	var Hire:=preload("res://scripts/mercenaries.gd")
	if host.city_created and int(host.game.ages[0])>=1:
		var home:Dictionary=host.game.cities[host.active_city_index]
		var deal:=Hire.offer(host.game,home)
		var why:=Hire.reason(host.game,home)
		var words:=why if not why.is_empty() else tr("%d × %s · %d gold now, then %.1f gold a minute")%[int(deal.units),tr(str(Economy.DATA.data.troops[deal.kind].name)),int(deal.price),float(deal.pay)]
		var due:=Pay.bill(host.game,0)
		words+="\n"+tr("Army pay: %.1f gold a minute")%due
		var late:=Pay.unpaid(host.game,0)
		if late>=1.:words+=" · "+tr("%d min unpaid")%int(late)
		add_tile(tr("Hired companies"),"res_gold",words,hire_company,[[tr("Hire"),hire_company]] if why.is_empty() else [])
	var current: Variant=host.selected_army()
	for i in host.army_select.item_count:
		if not filter.strip_edges().is_empty() and not str(host.army_select.get_item_text(i)).to_lower().contains(filter.strip_edges().to_lower()):continue
		var army:Dictionary=host.game.armies[int(host.army_select.get_item_metadata(i))]
		var chosen:bool=current!=null and int(current.get("id",0))==int(army.get("id",0))
		var orders:=[[tr("Split"),army_action.bind("split")],[tr("Merge"),army_action.bind("merge")],[tr("Gather"),army_action.bind("rally")]] if chosen else [[tr("Select"),choose_army.bind(i)]]
		add_tile(tr("Army %d")%(int(army.get("id",0))+1),"unit_scout","\n".join(hud.army_facts(army)),choose_army.bind(i),orders,chosen)
	for ship in host.game.get("ships",[]):
		if int(ship.team)!=0 or float(ship.hp)<=0:continue
		var name: String=NavalRules.vessel_title(ship.kind,NavalRules.fleet_era(host.game,int(ship.team)))
		if not filter.strip_edges().is_empty() and not name.to_lower().contains(filter.strip_edges().to_lower()):continue
		add_tile(name,UI+"fleet/"+str(ship.kind)+".webp","\n".join(hud.ship_facts(ship)),choose_ship.bind(int(ship.id)),[[tr("Select"),choose_ship.bind(int(ship.id))]],host.selected_entity=="ship" and host.selected_ship()==ship)

func hire_company()->void:
	var made:=preload("res://scripts/mercenaries.gd").hire(host.game,host.game.cities[host.active_city_index])
	host.update_status(str(made.error) if made.has("error") else tr("A hired company joins you: %d × %s.")%[int(made.deal.units),tr(str(Economy.DATA.data.troops[made.deal.kind].name))])
	host.refresh_army_options();host.update_army_markers()
	rebuild()

func army_action(action: String) -> void:
	match action:
		"split":host.split_selected_army()
		"merge":host.merge_selected_armies()
		"rally":host.rally_selected_armies()
	rebuild()

func choose_army(index: int) -> void:
	host.select_army_for_ui(index)
	close_menu()

func choose_ship(id: int) -> void:
	host.select_ship_by_id(id);close_menu()
