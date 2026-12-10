extends Control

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
const CATEGORIES:=[["all","Kõik"],["housing","Elamud"],["food","Toit"],["resources","Tootmine"],["military","Kaitse"],["science","Teadus"],["services","Taristu"]]
const CATEGORY_TYPES:={
	"housing":"house well warehouse cellar market",
	"food":"hunter fisher farm field pasture mill bakery watermill windmill",
	"resources":"lumber forester saw quarry mason claypit pottery_kiln mine coal smelter smith coppermine tinmine bronze_foundry steelworks oilwell refinery nitrate powdermill engineworks master_workshop tailor tannery weaver flax_farm dye_garden",
	"military":"barracks archery crossbow_range stable armorer armor_workshop palisade watchtower stonewall stonetower reinforced_wall gatehouse castle keep siegeworkshop harbor",
	"science":"library school public_school high_school study scriptorium academy university printer observatory monastery chapel polytechnic laboratory",
	"services":"story_circle theater dock bridge road_depot cartwright guildhall merchant_house trade_yard trading_post taberna inn infirmary railstation powerplant autofactory airfield"
}
var host: Node
var hud: Control
var kind: String=""
var back: Button
var tall_back: Button
var tall_surface: Panel
var tall_title: Label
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
var build_filters: VBoxContainer
var category_bar: VBoxContainer
var base_position:=Vector2.ZERO
var base_dimensions:=Vector2.ZERO
var diplomacy_feedback: String=""
var diplomacy_feedback_team: int=-1
var page_previous: Button
var page_next: Button
var page_tween: Tween
var embedded_overview: AcceptDialog
var overview_title: Label
var overview_resources: HBoxContainer
var overview_research: Button
var overview_city_id: int=-1
var journal_filter: String="all"
const SEARCH_FROM:=5
const JOURNAL_KINDS:=[["all","Kõik",""],["city","Linnad","ui-art-v263_cmd_city"],["research","Uurimine","ui-art-v263_cmd_research"],["war","Sõda ja ohud","ui-art-v306_card_armies"],["trade","Kaubandus ja suhted","ui-art-v306_card_trade"]]

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	visible=false
	back=make_card("Tagasi","cmd_map","",func():close_menu())
	add_child(back)
	tall_back=Button.new();tall_back.text="Tagasi";ActionArt.decorate(tall_back,"back",19);tall_back.visible=false;tall_back.pressed.connect(close_menu);add_child(tall_back)
	var tall_style:=StyleBoxFlat.new();tall_style.bg_color=Color("182f40");tall_style.border_color=Color("b38e4c");tall_style.set_border_width_all(1);tall_style.set_corner_radius_all(10)
	var tall_hover:=tall_style.duplicate();tall_hover.bg_color=Color("294457")
	tall_back.add_theme_stylebox_override("normal",tall_style);tall_back.add_theme_stylebox_override("hover",tall_hover);tall_back.add_theme_stylebox_override("pressed",tall_hover)
	tall_back.add_theme_color_override("font_color",Color("f3d997"));tall_back.add_theme_font_override("font",hud.ui_bold)
	tall_surface=Panel.new();tall_surface.visible=false;tall_surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var background:=StyleBoxFlat.new();background.bg_color=Color(0.063,0.133,0.208,0.96);background.border_color=Color("b38e4c");background.set_border_width_all(1);background.set_corner_radius_all(10)
	tall_surface.add_theme_stylebox_override("panel",background);add_child(tall_surface)
	tall_back.move_to_front()
	tall_title=Label.new();tall_title.visible=false;tall_title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tall_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	tall_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;tall_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	tall_title.add_theme_font_override("font",hud.ui_bold);tall_title.add_theme_color_override("font_color",Color("f3d997"));add_child(tall_title)
	scroller=ScrollContainer.new()
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroller.follow_focus=true
	add_child(scroller)
	row=HBoxContainer.new();row.add_theme_constant_override("separation",6)
	scroller.add_child(row)
	page_previous=make_page_button("‹","Eelmised valikud",-1);add_child(page_previous)
	page_next=make_page_button("›","Järgmised valikud",1);add_child(page_next)
	var bar:=scroller.get_h_scroll_bar()
	bar.changed.connect(update_paging);bar.value_changed.connect(func(_value):update_paging())
	scroller.resized.connect(update_paging)

func make_page_button(label: String,tooltip: String,direction: int) -> Button:
	var button:=Button.new();button.text=label;button.tooltip_text=tooltip;button.focus_mode=Control.FOCUS_ALL
	button.visible=false;button.pressed.connect(page_cards.bind(direction))
	var normal:=StyleBoxFlat.new();normal.bg_color=Color("183043");normal.border_color=Color("be9854");normal.set_border_width_all(2);normal.set_corner_radius_all(8)
	var hover:=normal.duplicate();hover.bg_color=Color("365267");hover.border_color=Color("f3d997")
	var disabled:=normal.duplicate();disabled.bg_color=Color(0.09,0.15,0.2,0.32);disabled.border_color=Color(0.75,0.60,0.33,0.30)
	button.add_theme_stylebox_override("normal",normal);button.add_theme_stylebox_override("hover",hover);button.add_theme_stylebox_override("pressed",hover);button.add_theme_stylebox_override("disabled",disabled)
	button.add_theme_color_override("font_color",Color("f3d997"));button.add_theme_color_override("font_disabled_color",Color(0.95,0.85,0.59,0.30))
	if hud!=null and hud.ui_bold!=null:button.add_theme_font_override("font",hud.ui_bold)
	return button

func update_paging() -> void:
	if page_previous==null or page_next==null:return
	var bar:=scroller.get_h_scroll_bar()
	var overflow:=bar.max_value-bar.page>2.0
	var show: bool=visible and kind not in ["city","labor","journal"] and overflow
	page_previous.visible=show;page_next.visible=show
	if not show:return
	page_previous.disabled=bar.value<=2.0
	page_next.disabled=bar.value+bar.page>=bar.max_value-2.0

func page_cards(direction: int) -> void:
	var bar:=scroller.get_h_scroll_bar()
	var distance:=maxf(scroller.size.x*0.8,card_size.x*0.8)
	var target:=clampf(float(scroller.scroll_horizontal)+direction*distance,0,maxf(0,bar.max_value-bar.page))
	if page_tween!=null and page_tween.is_valid():page_tween.kill()
	page_tween=create_tween();page_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page_tween.tween_property(scroller,"scroll_horizontal",roundi(target),0.25)

func set_geometry(pos: Vector2,dimensions: Vector2,card: Vector2) -> void:
	base_position=pos;base_dimensions=dimensions;card_size=card
	var tall: bool=visible and kind in ["build","diplomacy","trade","journal","city","labor"]
	var desired_height:=264.0 if kind=="diplomacy" else 280.0 if kind=="build" else 440.0 if kind in ["city","labor"] else 380.0
	var height:=minf(maxf(card.y,desired_height),maxf(card.y,pos.y+card.y-82.0)) if tall else card.y
	position=pos-Vector2(0,height-card.y);size=Vector2(dimensions.x,height)
	back.visible=not tall;tall_back.visible=tall
	back.position=Vector2(0,height-card.y);back.custom_minimum_size=card_size;back.size=card_size
	tall_back.position=Vector2(12,9);tall_back.size=Vector2(95,32)
	tall_back.add_theme_font_size_override("font_size",13)
	tall_surface.visible=tall;tall_surface.size=size
	tall_title.visible=tall;tall_title.text={"build":"Ehitised","diplomacy":"Diplomaatia","trade":"Kaubandus","journal":"Päevik","city":"Linna ülevaade","labor":"Tööjõud"}.get(kind,"")
	tall_title.position=Vector2(106,9);tall_title.size=Vector2(maxf(0,size.x-212),32)
	tall_title.add_theme_font_size_override("font_size",17)
	scroller.position=Vector2(12,49) if tall else Vector2(card.x+6,0)
	if kind=="build":scroller.position.x+=clampf(dimensions.x*0.23,102.0,148.0)+10.0
	var gutter:=12.0 if tall else 0.0
	# Keep content minimum heights from forcing the dock beyond the viewport.
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if kind in ["journal","city","labor"] else ScrollContainer.SCROLL_MODE_AUTO
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL if kind in ["journal","city","labor"] else Control.SIZE_FILL
	scroller.size=Vector2(maxf(0,size.x-scroller.position.x-gutter),maxf(0,size.y-scroller.position.y-gutter))
	row.add_theme_constant_override("separation",12 if tall else 6)
	var paging_size:=Vector2(38,32) if tall else Vector2(maxf(24.0,card.x*0.28),maxf(34.0,card.y*0.32))
	page_previous.position=Vector2(size.x-96,9) if tall else Vector2(scroller.position.x+4,(height-paging_size.y)*0.5)
	page_next.position=Vector2(size.x-50,9) if tall else Vector2(size.x-paging_size.x-4,(height-paging_size.y)*0.5)
	page_previous.size=paging_size;page_next.size=paging_size
	var font_size:=22 if tall else maxi(15,roundi(card.x*0.24));page_previous.add_theme_font_size_override("font_size",font_size);page_next.add_theme_font_size_override("font_size",font_size)
	update_paging()
	if visible:rebuild()

func open_menu(mode: String) -> void:
	if not host.city_created and mode not in ["armies","cities","diplomacy","journal","trade","ruins","village_trade"]:
		host.update_status("Raja esmalt linn.");return
	if mode=="build":
		if host.detail_inspection and host.detail_district.is_empty():host.update_status("Ava ehitamiseks oma linn.");return
		if host.settler_mode:host.update_status("Vali esmalt linn.");return
	if mode!=kind and search!=null:search.text=""
	if mode=="diplomacy" and kind!="diplomacy":diplomacy_feedback="";diplomacy_feedback_team=-1
	kind=mode;visible=true;last_stamp=""
	hud.set_main_cards_visible(false)
	hud.legacy_panel.visible=false
	set_geometry(base_position,base_dimensions,card_size)

func close_menu() -> void:
	release_labor()
	visible=false;kind="";host.cancel_build_placement()
	update_paging()
	hud.set_main_cards_visible(true)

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
	if kind=="labor" and not city.is_empty():
		host.refresh_basic_labor();return
	if kind=="city" and not city.is_empty() and is_instance_valid(embedded_overview):
		if int(city.id)!=overview_city_id:rebuild()
		else:refresh_city_overview(city)
		return
	var stock: Dictionary=city.economy.realms[0].resources if not city.is_empty() else {}
	var stamp:=str(city.get("id",-1))+":"+str(stock)+":"+str(host.game.research[0].known)+":"+str(host.game.research[0].active)+":"+str(host.game.ages[0])+":"+str(host.game.armies.size())+":"+str(host.game.settlers)+":"+str(host.game.get("visionRevision",0))
	if kind=="diplomacy":stamp+=str(host.game.get("relations",{}))+str(host.game.cities.map(func(c):return [c.team,c.economy.realms[c.team].pop]))
	elif kind=="journal":
		# Päevik ehitatakse uuesti ainult uute sündmuste korral, et kerimine ei hüppaks.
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
	embedded_overview=null;overview_title=null;overview_resources=null;overview_research=null;overview_city_id=-1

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
		"trade":populate_villages()
		"village_trade":populate_village_offers()
		"ruins":populate_ruins()
		"diplomacy":populate_diplomacy()
		"journal":populate_journal()
	if retain_search_focus and search != null:
		search.grab_focus()
		search.caret_column = mini(caret, search.text.length())
	scroller.set_deferred("scroll_horizontal",scroll_x)
	scroller.set_deferred("scroll_vertical",scroll_y)
	call_deferred("update_paging")
	refreshing=false

func release_labor() -> void:
	if is_instance_valid(host.labor_scroll) and host.labor_scroll.get_parent()!=host.labor_dialog:
		host.labor_scroll.reparent(host.labor_dialog)

func populate_labor() -> void:
	var holder:=Control.new();holder.custom_minimum_size=Vector2(maxf(180,scroller.size.x-2),scroller.size.y);row.add_child(holder)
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
	var counts: Dictionary={"all":available.size()}
	for i in available:
		var category:=building_category(str(host.build_select.get_item_metadata(i)))
		counts[category]=int(counts.get(category,0))+1
	for entry in CATEGORIES:
		var id: String=entry[0];var count:=int(counts.get(id,0))
		if count==0:continue
		var button:=Button.new();button.text=str(entry[1])+" "+str(count)
		ActionArt.decorate(button,{"all":"build","housing":"house","food":"food","resources":"wood","military":"wall","science":"research","services":"services"}[id],19)
		button.toggle_mode=true;button.button_pressed=build_category==id
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y=24.0
		button.add_theme_font_size_override("font_size",13)
		button.pressed.connect(select_build_category.bind(id));category_bar.add_child(button)

func select_build_category(id: String) -> void:
	build_category=id
	if id=="plans" and is_instance_valid(search):search.text=""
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
	image.anchor_left=0.065;image.anchor_right=0.935;image.anchor_top=0.05;image.anchor_bottom=0.60 if catalogue else 0.69
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(image)
	var frame:=TextureRect.new();frame.texture=load(UI+"ui-art-v310_card_frame.webp")
	frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;frame.stretch_mode=TextureRect.STRETCH_SCALE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);frame.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(frame)
	var label:=Label.new();label.text=title
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.clip_text=true
	label.add_theme_color_override("font_color",Color("24170d"));label.add_theme_font_size_override("font_size",maxi(13 if catalogue else 8,roundi(dimensions.x*0.12)));label.add_theme_font_override("font",hud.ui_bold)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.anchor_left=0.09;label.anchor_right=0.91;label.anchor_top=0.64 if catalogue else 0.70;label.anchor_bottom=0.80 if catalogue else 0.86 if not subtitle.is_empty() else 0.93
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(label)
	if not subtitle.is_empty():
		var detail:=Label.new();detail.text=subtitle;detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.clip_text=true;detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		detail.add_theme_color_override("font_color",Color("3d2815"));detail.add_theme_font_size_override("font_size",maxi(11 if catalogue else 7,roundi(dimensions.x*0.08)))
		detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);detail.anchor_left=0.09;detail.anchor_right=0.91;detail.anchor_top=0.84;detail.anchor_bottom=0.97;button.add_child(detail)
	if not enabled:button.modulate=Color(0.6,0.6,0.6,1)
	return button

func add_card(title: String,art_name: String,subtitle: String,action: Callable,enabled:=true) -> void:
	row.add_child(make_card(title,art_name,subtitle,action,enabled))

func add_search_card(filter: String) -> void:
	var holder:=Control.new();holder.custom_minimum_size=card_size
	var illustration:=TextureRect.new();illustration.texture=load(UI+"ui-art-v263_cmd_explore.webp")
	illustration.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;illustration.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	illustration.anchor_left=0.065;illustration.anchor_right=0.935;illustration.anchor_top=0.05;illustration.anchor_bottom=0.69
	illustration.mouse_filter=Control.MOUSE_FILTER_IGNORE;holder.add_child(illustration)
	var border:=TextureRect.new();border.texture=load(UI+"ui-art-v310_card_frame.webp");border.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;border.stretch_mode=TextureRect.STRETCH_SCALE
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);border.mouse_filter=Control.MOUSE_FILTER_IGNORE;holder.add_child(border)
	search=LineEdit.new();search.placeholder_text="Otsi…";search.text=filter;search.text_changed.connect(search_changed)
	search.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);search.anchor_left=0.09;search.anchor_right=0.91;search.anchor_top=0.75;search.anchor_bottom=0.92
	search.add_theme_font_size_override("font_size",maxi(8,roundi(card_size.x*0.10)));holder.add_child(search);row.add_child(holder)

func populate_cities(filter: String) -> void:
	host.refresh_city_options();host.refresh_settler_options()
	# Otsing on kasulik alles siis, kui valikuid on palju.
	var own_settlers: int=host.game.settlers.filter(func(p):return int(p.team)==0).size()
	if not filter.is_empty() or host.city_select.item_count+own_settlers>SEARCH_FROM:add_search_card(filter)
	if host.city_created and (filter.strip_edges().is_empty() or "värba asunik".contains(filter.strip_edges().to_lower())):
		var reason:String=host.recruitment_reason()
		var city_name:=str(host.game.cities[host.active_city_index].name)
		var card:=make_card("Värba asunik","unit_settler","45 puitu · 20 kivi\n15 toitu",func():
			if host.recruit_new_settler():close_menu())
		var title:=card.get_child(2) as Label
		title.anchor_top=.68
		title.anchor_bottom=.81
		title.autowrap_mode=TextServer.AUTOWRAP_OFF
		title.add_theme_font_size_override("font_size",maxi(9,roundi(card_size.x*.10)))
		var price:=card.get_child(3) as Label
		price.anchor_top=.80
		price.anchor_bottom=.95
		price.add_theme_font_size_override("font_size",maxi(8,roundi(card_size.x*.067)))
		card.tooltip_text=city_name+" · "+(reason+" " if not reason.is_empty() else "")+host.Settlement.RECRUIT_TERMS
		row.add_child(card)
	for i in host.city_select.item_count:
		var id:=int(host.city_select.get_item_metadata(i))
		var city: Dictionary={}
		for candidate in host.game.cities:
			if int(candidate.id)==id:city=candidate;break
		if city.is_empty():continue
		if not filter.strip_edges().is_empty() and not str(city.name).to_lower().contains(filter.strip_edges().to_lower()):continue
		var subtitle: String="%d elanikku · %d:%d" % [floori(float(city.economy.realms[0].pop)),int(city.c)+1,int(city.r)+1]
		var card:=make_card(str(city.name),"cmd_city",subtitle,choose_city.bind(i));row.add_child(card)
		var caption:=card.get_child(2) as Label
		if caption!=null:caption.anchor_bottom=0.86
		var enter:=Button.new();enter.flat=true;enter.text="Ava linn →";enter.add_theme_font_size_override("font_size",maxi(7,roundi(card_size.x*0.08)))
		enter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);enter.anchor_left=0.08;enter.anchor_right=0.92;enter.anchor_top=0.87;enter.anchor_bottom=0.98
		enter.pressed.connect(enter_city.bind(i));card.add_child(enter)
	for person in host.game.settlers:
		if int(person.team)!=0:continue
		if not filter.strip_edges().is_empty() and not ("asunik "+str(int(person.id)+1)).contains(filter.strip_edges().to_lower()):continue
		var subtitle: String="Asunik · %d:%d" % [int(person.c)+1,int(person.r)+1]
		add_card("Asunik %d" % (int(person.id)+1),"unit_settler",subtitle,choose_settler.bind(int(person.id)))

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
		var town_count:=0;var population:=0
		for city in host.game.cities:
			if int(city.team)==team:town_count+=1;population+=floori(float(city.economy.realms[team].pop))
		var current:=Diplomacy.relation(host.game,0,team)
		var panel:=PanelContainer.new();panel.custom_minimum_size.x=clampf(card_size.x*2.12,180,280)
		var style:=StyleBoxFlat.new();style.bg_color=Color("182f40");style.border_color=Color("b38e4c");style.set_border_width_all(1);style.set_corner_radius_all(7)
		style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=12;style.content_margin_bottom=12;panel.add_theme_stylebox_override("panel",style)
		var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);panel.add_child(column);row.add_child(panel)
		var header:=HBoxContainer.new();column.add_child(header)
		var banner:=TextureRect.new();banner.texture=preload("res://scripts/mythic_ui.gd").icon("shield");banner.modulate=preload("res://scripts/match_setup.gd").tint(team);banner.custom_minimum_size=Vector2(38,38);banner.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;header.add_child(banner)
		var name:=Label.new();name.text=names[team];name.add_theme_font_override("font",hud.ui_bold);name.add_theme_color_override("font_color",Color("f3d997"));name.add_theme_font_size_override("font_size",19);header.add_child(name)
		var divider:=HSeparator.new();column.add_child(divider)
		var counters:=HBoxContainer.new();counters.add_theme_constant_override("separation",10);column.add_child(counters)
		for data: Array in [["res_population",population,"Elanikke"],["bld_house",town_count,"Linnu"]]:
			var icon:=TextureRect.new();icon.texture=load(UI+"ui-art-v263_"+str(data[0])+".webp");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(26,26);icon.tooltip_text=data[2];counters.add_child(icon)
			var count:=Label.new();count.text=str(data[1]);count.tooltip_text=data[2];counters.add_child(count)
		var relation:=Label.new();relation.text={"friendly":"Sõprus","neutral":"Neutraalne","war":"Sõda"}.get(current,current);relation.modulate=Color("df9a81") if current=="war" else Color("c4ceaf");column.add_child(relation)
		if team==diplomacy_feedback_team and not diplomacy_feedback.is_empty():
			var message:=Label.new();message.text=diplomacy_feedback;message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(message)
		var choices:=HBoxContainer.new();choices.add_theme_constant_override("separation",5);column.add_child(choices)
		for entry in [["friendly","Sõprus","gift"],["neutral","Neutraalne","shield"],["war","Sõda","sword"]]:
			var button:=Button.new();button.text=entry[1];button.disabled=current==entry[0];button.tooltip_text="Praegune suhe" if button.disabled else "Muuda suhet: "+str(entry[1])
			button.icon=preload("res://scripts/mythic_ui.gd").icon(entry[2]);button.expand_icon=true;button.add_theme_constant_override("icon_max_width",27);button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size=Vector2(76,62);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.add_theme_font_size_override("font_size",11)
			button.pressed.connect(change_relation.bind(team,entry[0]));choices.add_child(button)

func change_relation(team: int,status: String) -> void:
	var result:=Diplomacy.change_player_relation(host.game,team,status)
	diplomacy_feedback=str(result.get("error",""))
	diplomacy_feedback_team=team
	rebuild()

static func journal_kind(event: Dictionary) -> String:
	if event.has("creature"):return "war"
	var text:=str(event.get("text","")).to_lower()
	for word in ["avastus","uuri","tehnoloog","ajastu","teadus","leiutis"]:
		if text.contains(word):return "research"
	for word in ["sõda","vägi","väge","lahing","rünna","rüüst","piira","tabatud","vallut","röövl","kaitse","hukkus","langes","vaenla"]:
		if text.contains(word):return "war"
	for word in ["kaup","laev","turg","riigid","sõprus","rahu","liit","diplomaat","kaupme","vahetus"]:
		if text.contains(word):return "trade"
	if event.has("city") or text.contains("valmis") or text.contains("rajatud") or text.contains("elanik") or text.contains("linn"):return "city"
	return "other"

func populate_journal() -> void:
	var events: Array=host.game.get("events",[]).duplicate(true)
	for city in host.game.cities:
		if int(city.team)!=0:continue
		for event in city.economy.realms[0].get("log",[]):events.append({"time":float(event.get("time",0))+float(city.get("foundedAt",0)),"text":str(city.name)+" · "+str(event.get("text","")),"city":int(city.id),"c":int(city.c),"r":int(city.r)})
	events.sort_custom(func(a,b):return float(a.get("time",0))>float(b.get("time",0)))
	var feed:=VBoxContainer.new();feed.size_flags_horizontal=Control.SIZE_EXPAND_FILL;feed.add_theme_constant_override("separation",7);row.add_child(feed)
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
		var empty:=Label.new();empty.text="Sündmusi veel pole." if events.is_empty() else "Selles rühmas sündmusi pole.";empty.add_theme_color_override("font_color",Color("c8bb9d"));feed.add_child(empty);return
	var kind_names: Dictionary={}
	for entry in JOURNAL_KINDS:kind_names[entry[0]]=entry[1]
	for i in mini(60,shown.size()):
		var event: Dictionary=shown[i]
		var category:=journal_kind(event)
		var item:=Button.new();item.custom_minimum_size.y=68;item.alignment=HORIZONTAL_ALIGNMENT_LEFT;feed.add_child(item)
		var box:=StyleBoxFlat.new();box.bg_color=Color("192e3e");box.border_color=Color("5f563f");box.set_border_width_all(1);box.set_corner_radius_all(5)
		var hover:=box.duplicate();hover.bg_color=Color("294355");hover.border_color=Color("b89a5c")
		item.add_theme_stylebox_override("normal",box);item.add_theme_stylebox_override("hover",hover);item.add_theme_stylebox_override("pressed",hover);item.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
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
		var time:=Label.new();time.text="Käik %d · %s"%[floori(float(event.get("time",0))/60)+1,kind_names.get(category,"Muu")];time.add_theme_font_size_override("font_size",13);time.modulate=Color("c8ad74");time.mouse_filter=Control.MOUSE_FILTER_IGNORE;text_column.add_child(time)
		var message:=Label.new();message.text=str(event.get("text",""));message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;message.add_theme_font_size_override("font_size",15);message.mouse_filter=Control.MOUSE_FILTER_IGNORE;text_column.add_child(message)
		message.resized.connect(func():item.custom_minimum_size.y=maxf(68,message.size.y+38))
		if event.has("c") and event.has("r"):
			item.tooltip_text="Näita kaardil";item.pressed.connect(focus_event.bind(event))
			var go:=Label.new();go.text="›";go.add_theme_font_size_override("font_size",26);go.add_theme_color_override("font_color",Color("c9a25a"));go.mouse_filter=Control.MOUSE_FILTER_IGNORE;go.size_flags_vertical=Control.SIZE_SHRINK_CENTER;content.add_child(go)
		else:item.focus_mode=Control.FOCUS_NONE

func focus_event(event: Dictionary) -> void:
	close_menu()
	if host.detail_mode:host.toggle_detail()
	host.selected=Vector2i(int(event.c),int(event.r));host.camera_target=host.cell_position(host.selected);host.zoom=30;host.update_camera()
	if event.has("creature"):host.mythic_world.select_tile(host.selected)

func populate_city_overview() -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	var body:=VBoxContainer.new();body.custom_minimum_size=Vector2(maxf(220,scroller.size.x-4),scroller.size.y)
	body.add_theme_constant_override("separation",3);row.add_child(body)
	overview_title=Label.new();overview_title.add_theme_font_override("font",hud.ui_bold)
	overview_title.add_theme_font_size_override("font_size",maxi(12,roundi(card_size.x*0.16)));overview_title.clip_text=true;body.add_child(overview_title)
	overview_resources=HBoxContainer.new();overview_resources.add_theme_constant_override("separation",7);body.add_child(overview_resources)
	overview_research=Button.new();overview_research.alignment=HORIZONTAL_ALIGNMENT_LEFT;overview_research.icon=preload("res://scripts/mythic_ui.gd").icon("book");overview_research.expand_icon=true;overview_research.add_theme_constant_override("icon_max_width",22)
	overview_research.pressed.connect(hud.open_research);body.add_child(overview_research)
	var dialog:=CityOverview.new();dialog.host=host;body.add_child(dialog)
	var statistics: Control=dialog.scroll.get_child(0)
	statistics.reparent(body);statistics.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	dialog.grid.columns=3
	embedded_overview=dialog;overview_city_id=int(city.id)
	refresh_city_overview(city)

func refresh_city_overview(city: Dictionary) -> void:
	if not is_instance_valid(embedded_overview):return
	var team:=int(city.team);var age:=int(host.game.ages[team])
	overview_title.text=str(city.name)+" · "+str(Economy.DATA.data.ages[age].name)
	var cell: Dictionary=host.city_cell_data(city);var resources:=PackedStringArray();var resource_keys:=PackedStringArray()
	for key in cell.get("deposits",{}):
		if cell.deposits[key] and (key!="oil" or "oil_drilling" in host.game.research[team].known):
			resources.append(str(Economy.DATA.data.resource_names.get(key,CityRules.DEPOSIT_NAMES.get(key,key))));resource_keys.append(key)
	if overview_resources.get_meta("stamp","")!=str(resource_keys):
		overview_resources.set_meta("stamp",str(resource_keys))
		for child in overview_resources.get_children():overview_resources.remove_child(child);child.queue_free()
		for i in resource_keys.size():
			var resource: String=resource_keys[i];var path:=UI+"ui-art-v263_res_"+str({"game":"meat","cacao":"food","cocoa":"food","ore":"iron"}.get(resource,resource))+".webp"
			if ResourceLoader.exists(path):
				var icon:=TextureRect.new();icon.texture=load(path);icon.custom_minimum_size=Vector2(29,29);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.tooltip_text=resources[i];overview_resources.add_child(icon)
			else:
				var label:=Label.new();label.text=resources[i];label.add_theme_font_size_override("font_size",11);overview_resources.add_child(label)
	overview_resources.tooltip_text=" · ".join(resources) if not resources.is_empty() else "Maavarad puuduvad"
	var research: Dictionary=host.game.research[team];var active: String=str(research.get("active",""))
	overview_research.text=str(Research.DATA.data.techs[active].name) if Research.DATA.data.techs.has(active) else "Vali uurimus"
	overview_research.tooltip_text="Ava tehnoloogiapuu"
	embedded_overview.refresh()
func toggle_city_trade() -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	city.tradeDisabled=not city.get("tradeDisabled",false)
	host.update_status("Linnadevaheline kaubavedu peatatud." if city.tradeDisabled else "Linnadevaheline kaubavedu lubatud.")
	rebuild()

func toggle_foreign_merchants(team: int) -> void:
	var city: Dictionary=host.game.cities[host.active_city_index]
	var blocked: bool=not city.get("blockedMerchants",{}).get(str(team),false)
	Diplomacy.block_merchants(host.game,city,team,blocked)
	host.update_status("Kaupmehed tõkestatud." if blocked else "Kaupmehed lubatud.")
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
		subtitle += "\nPuudu " + BuildFeedback.format(missing)
		extra = "\nKlõpsa puuduva materjali tellimiseks."
	var card: Button = entry.card
	var detail: Label = entry.detail
	card.disabled = not rule.is_empty()
	var tooltip: String = entry.name + " · " + subtitle + extra
	var service: String = Economy.DATA.data.buildings[entry.type].get("service","")
	if not service.is_empty():tooltip += "\n" + service
	if card.tooltip_text != tooltip:card.tooltip_text = tooltip
	if detail.text != subtitle:detail.text = subtitle
	if entry.has("cost_icons"):
		var icon_stamp:=str(cost)+str(missing)
		if entry.get("cost_stamp","")!=icon_stamp:
			entry.cost_stamp=icon_stamp
			for child in entry.cost_icons.get_children():entry.cost_icons.remove_child(child);child.queue_free()
			for key: String in cost:
				var pair:=HBoxContainer.new();pair.add_theme_constant_override("separation",1);pair.mouse_filter=Control.MOUSE_FILTER_IGNORE;entry.cost_icons.add_child(pair)
				var art_key: String={"bread":"food","plank":"wood","cutstone":"stone","steel":"iron","ore":"iron","bronze":"copper","flour":"grain","pottery":"clay"}.get(key,key)
				var path:=UI+"ui-art-v263_res_"+art_key+".webp"
				if ResourceLoader.exists(path):
					var icon:=TextureRect.new();icon.texture=load(path);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(19,19);icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;pair.add_child(icon)
				else:
					var abbr:=Label.new();abbr.text=str(Economy.DATA.data.resource_names.get(key,key)).substr(0,3);abbr.add_theme_font_size_override("font_size",10);abbr.add_theme_color_override("font_color",Color("3d2815"));pair.add_child(abbr)
				var amount:=Label.new();amount.text=str(ceili(float(cost[key])));amount.add_theme_font_size_override("font_size",12);amount.add_theme_font_override("font",hud.ui_bold)
				amount.add_theme_color_override("font_color",Color("a12d23") if missing.has(key) else Color("2c2417"));pair.add_child(amount)
	if entry.has("mode_label"):
		entry.mode_label.text=host.house_mode_name(city)
		var preview: Control = entry.preview
		preview.visible=host.house_mode!=host.HouseSites.MANUAL
		if preview.visible:
			var material_index: int = host.HouseSites.recipe(city.economy.realms[city.team].resources)
			var plan_id: String=host.house_designer_id("house",city)
			var shape:int=host.house_mode-1
			if host.house_mode==0:
				if plan_id=="house":shape=host.HouseSites.automatic_shapes(plan_id,host.build_position,int(host.game.seed),city.economy.realms[city.team].resources)[0]
				else:
					var parent:Dictionary=host.FamilyBudget.parent_of(host.game,city)
					var wallet:Dictionary=parent.get("familyAccounts",{}).get(host.FamilyBudget.sponsor(parent),{})
					shape=host.FamilyBudget.shapes(int(host.game.ages[city.team]),wallet,city.economy.realms[city.team].resources)[0]
			if preview.shape!=shape or preview.material_index!=material_index or preview.plan_id!=plan_id:
				preview.shape=shape;preview.material_index=material_index
				preview.floor_polygons=host.HouseSites.preview_floors(plan_id,preview.shape)
				preview.plan_id=plan_id;preview.floor_outline=host.HouseSites.footprint(preview.shape,plan_id)
				preview.yard=host.HouseSites.boundary(preview.shape,plan_id);preview.queue_redraw()

func populate_buildings(filter: String) -> void:
	var city: Dictionary=host.current_build_context()
	build_catalogue_stamp = catalogue_stamp(city)
	tall_title.text="Linnaplaan" if build_category=="plans" and filter.strip_edges().is_empty() else "Ehitised"
	var available:=available_buildings(city)
	build_filters=VBoxContainer.new()
	build_filters.position=Vector2(12,scroller.position.y)
	build_filters.size=Vector2(scroller.position.x-22.0,scroller.size.y)
	build_filters.add_theme_constant_override("separation",6)
	add_child(build_filters)
	search=LineEdit.new();search.placeholder_text="Otsi ehitist…";search.text=filter;search.text_changed.connect(search_changed)
	search.custom_minimum_size.y=28
	search.add_theme_font_size_override("font_size",13)
	var search_style:=StyleBoxFlat.new();search_style.bg_color=Color("edce8c");search_style.content_margin_left=3;search_style.content_margin_right=3
	search.add_theme_stylebox_override("normal",search_style);search.add_theme_stylebox_override("focus",search_style)
	search.add_theme_color_override("font_color",Color("24170d"));search.add_theme_color_override("font_placeholder_color",Color("816d49"))
	build_filters.add_child(search)
	var plans := Button.new()
	plans.text = "Linnaplaan"
	plans.toggle_mode = true
	plans.button_pressed = build_category == "plans"
	ActionArt.decorate(plans,"map",19)
	plans.pressed.connect(select_build_category.bind("plans"))
	build_filters.add_child(plans)
	var filters:=ScrollContainer.new();filters.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;filters.size_flags_vertical=Control.SIZE_EXPAND_FILL;filters.follow_focus=true
	category_bar=VBoxContainer.new();category_bar.add_theme_constant_override("separation",2);category_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(category_bar);build_filters.add_child(filters);rebuild_categories(available)
	var dimensions:=Vector2(minf(maxf(118.0,card_size.x),maxf(106.0,scroller.size.x*0.44)),maxf(108.0,minf(210.0,scroller.size.y-16.0)))
	if build_category=="plans" and filter.strip_edges().is_empty():
		populate_projects(city,dimensions)
		return
	var visible_count:=0
	for i in available:
		var type: String=host.build_select.get_item_metadata(i)
		var definition: Dictionary=Economy.DATA.data.buildings[type]
		var category:=building_category(type)
		if build_category not in ["all","plans"] and category!=build_category:continue
		if not filter.strip_edges().is_empty() and not (type+" "+str(definition.name)+" "+category).to_lower().contains(filter.strip_edges().to_lower()):continue
		var cost := BuildFeedback.cost_for(type)
		var designer_id: String=host.house_designer_id(type,city)
		var local_art:="tech/harbor_cranes" if type=="dock" else Period.portrait_path(designer_id)
		if local_art.is_empty():
			local_art="bld_"+type
			if not ResourceLoader.exists(UI+"ui-art-v263_"+local_art+".webp"):
				local_art="tech/"+str(Research.DATA.data.build_tech.get(type,"settlement"))
		var card := make_card(str(definition.name), local_art, BuildFeedback.cost_line(cost), choose_building.bind(i), true, dimensions)
		row.add_child(card)
		var entry := {"card":card, "detail":card.get_child(3), "type":type, "name":str(definition.name), "cost":cost}
		entry.detail.hide()
		var costs:=HFlowContainer.new();costs.alignment=FlowContainer.ALIGNMENT_CENTER;costs.add_theme_constant_override("h_separation",5);costs.add_theme_constant_override("v_separation",0)
		costs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);costs.anchor_left=.09;costs.anchor_right=.91;costs.anchor_top=.80;costs.anchor_bottom=.99;costs.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(costs);entry.cost_icons=costs
		build_card_entries.append(entry)
		refresh_build_card(city, entry)
		if type=="house":
			var preview: Control = host.HouseSites.CardPreview.new()
			preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var art: Control = card.get_child(0)
			art.add_child(preview);preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			entry.preview=preview
			var choices:=HBoxContainer.new()
			choices.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			choices.offset_top=3;choices.offset_left=2;choices.offset_right=-2
			choices.add_theme_constant_override("separation",0)
			choices.mouse_filter=Control.MOUSE_FILTER_IGNORE
			card.add_child(choices)
			for direction in [-1,1]:
				if direction==1:
					var label:=Button.new()
					label.text=host.house_mode_name(city)
					label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
					label.add_theme_font_size_override("font_size",11)
					label.pressed.connect(choose_building.bind(i))
					choices.add_child(label);entry.mode_label=label
				var arrow:=Button.new()
				arrow.text="‹" if direction<0 else "›"
				arrow.custom_minimum_size=Vector2(28,32)
				arrow.tooltip_text="Eelmine majaplaan" if direction<0 else "Järgmine majaplaan"
				arrow.pressed.connect(cycle_house_card.bind(direction))
				choices.add_child(arrow)
			refresh_build_card(city,entry)
		elif not designer_id.is_empty():
			var design:=Button.new();design.tooltip_text="Kujunda uute hoonete plaan";ActionArt.decorate(design,"edit",17);design.set_anchors_preset(Control.PRESET_TOP_RIGHT);design.position=Vector2(-25,2);design.custom_minimum_size=Vector2(23,23);design.pressed.connect(host.open_type_house_designer.bind(type,i));card.add_child(design)
		visible_count+=1
	if visible_count==0:
		var empty:=Label.new();empty.text="Ehitisi ei leitud."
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
		var prefix: String="Valmis" if state.complete else "Sinu siht" if city.get("trackedNeighbourhood","")==id else "Vali siht"
		progress_label.text="%s  ·  %d/%d" % [prefix,state.ready,state.total]
		card.tooltip_text="%s · kuni %d m. %s" % [plan.brief,plan.radius,plan.reward]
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

func cycle_house_card(direction: int) -> void:
	host.cycle_house_mode(direction)
	refresh_build_cards(host.current_build_context())

func search_changed(_value: String) -> void:
	if not refreshing:rebuild()

func choose_building_type(type: String) -> void:
	for index in host.build_select.item_count:
		if host.build_select.get_item_metadata(index) == type:
			choose_building(index, false)
			return

func choose_building(index: int, request_import := true, from_designer := false, financing_chosen := false) -> void:
	var city: Dictionary=host.current_build_context()
	if city.is_empty() or host.settler_mode:
		return
	var type: String=host.build_select.get_item_metadata(index)
	var rule: String = host.city_build_error(city, type)
	if not rule.is_empty():host.update_status(rule);return
	if host.LandMarket.eligible(type) and not from_designer and not financing_chosen:
		choose_tenure(index,type,request_import)
		return
	host.offer_draft={}
	var cost: Dictionary = host.placement_cost(city,type)
	var missing := BuildFeedback.shortage(city.economy.realms[city.team].resources, cost)
	if not missing.is_empty():
		if not request_import:
			host.update_status("Puudu: " + BuildFeedback.format(missing) + ". Määra korjajad materjale varuma.")
			return
		if not city.has("importRequests"):city.importRequests={}
		city.importRequests.merge(cost,true)
		host.update_status("Materjalide tellimus lisatud. Kaupmees vajab ülejäägiga linna ja lubatud peatustega teed.")
		rebuild();return
	if not host.detail_mode:
		host.toggle_detail()
		if not host.can_build_on_detail():return
	if visible:close_menu()
	if type=="house" and not from_designer:
		host.manual_house_ready=false
		if host.house_mode==host.HouseSites.MANUAL:
			host.open_type_house_designer(type,index)
			return
	host.build_select.select(index);host.update_field_controls(index)
	host.clear_building_preview();host.build_angle=null;host.wall_interior_flipped=false;host.build_placement_mode=true
	if type=="house" and host.house_mode==0 and host.house_designer_id(type,city)!="house":
		host.update_status("Klõpsa värava kohta tänava ääres või lohista hoovi sügavust. Ctrl + hiireratas pöörab maja.")
		return
	host.update_status("Vali kuiv koht kuni 32 m merest. Laevu saab ehitada valmis sadama paneelist." if type=="harbor" else "Vali kuiv koht mere või jõe lähedal. Mererannal saab kalurimajas ehitada paadi." if type=="fisher" else "Paiguta paadisild otse veepiirile, et üks ots jääks kaldale." if type=="dock" else "Klõpsa ühe vallilõigu jaoks või lohista pikem vall · C kuju · T tase · R sisekülg." if type in ["palisade","stonewall","reinforced_wall"] else "Klõpsa vallile torni kinnitamiseks või vali vaba ehituskoht." if type in ["watchtower","stonetower"] else "Vali detailkaardil ehituskoht · Ctrl + hiireratas pöörab." if type!="field" else "Lohista detailkaardile põllu ala · Ctrl + hiireratas pöörab.")

func populate_villages() -> void:
	var research: Dictionary=host.game.research[0]
	var topic: String=str(Research.DATA.data.techs.get(str(research.active),{}).get("name","Ühtegi uuringut pole käimas"))
	var treasury:=make_trade_group("Kuningriigi kassa",topic,"cmd_research")
	var gold:=0.0
	for city in host.game.cities:
		if int(city.team)==0 and city.get("districtOf")==null:gold=maxf(gold,float(city.economy.realms[0].resources.get("gold",0)))
	var boost:=Button.new();boost.text="Kiirenda uuringut\n40 kulda → +12 punkti";boost.disabled=research.active==null or gold<40;ActionArt.decorate(boost,"research",22)
	if boost.disabled:boost.tooltip_text="Alusta uuringut." if research.active==null else "Vaja veel %d kulda." % ceili(40-gold)
	boost.pressed.connect(boost_research);treasury.add_child(boost)
	var count:=0
	for landmark in host.game.get("landmarks",[]):
		if Discoveries.village_type(landmark)!="traders":continue
		var discovered: bool=host.game.explored[0].has(str(int(landmark.c))+":"+str(int(landmark.r)))
		if not host.reveal_all and not discovered:continue
		var town:=Discoveries.trade_town(host.game,landmark,0)
		var place: String="Avasta küla" if not discovered else "Linn peab asuma kuni %d ruudu kaugusel" % Discoveries.TRADE_RANGE if town.is_empty() else "Kaupleb linn "+str(town.name)
		var age:=Discoveries.village_age(host.game,landmark)
		var subtitle: String=place+" · ruut %d:%d" % [int(landmark.c)+1,int(landmark.r)+1]
		var group:=make_trade_group(village_title(landmark)+" · "+["Kiviaeg","Pronksiaeg","Rauaaeg","Keskaeg","Renessanss","Tööstusajastu","Moodne ajastu"][age],subtitle+"\n"+village_details(landmark),"res_gold")
		var locate:=Button.new();locate.text="Näita kaardil";ActionArt.decorate(locate,"map",21);locate.pressed.connect(focus_village.bind(str(landmark.id)));group.add_child(locate)
		for offer in Discoveries.village_offers(landmark,age):
			var button:=Button.new();var price: String=""
			if offer.give.has("gold"):price=" (%d kulda)" % int(offer.give.gold)
			elif offer.get.has("gold"):price=" (+%d kulda)" % int(offer.get.gold)
			var missing:=trade_shortfall(town.economy.realms[0].resources,offer.give) if not town.is_empty() else {}
			button.text=str(offer.label)+price
			ActionArt.decorate(button,offer_art(offer),21)
			button.disabled=not discovered or town.is_empty() or not missing.is_empty()
			if button.disabled:button.tooltip_text=place if not discovered or town.is_empty() else "Puudu "+BuildFeedback.format(missing)
			button.pressed.connect(trade_from_group.bind(str(landmark.id),str(offer.id)));group.add_child(button)
		count+=1
	if count==0:
		var empty:=make_trade_group("Külakaubandus","Avasta kaupmeeste küla","cmd_explore");empty.tooltip_text="Saada avastaja maailma uurima. Avastatud külade kaubad ilmuvad siia."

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
	var panel:=PanelContainer.new();panel.custom_minimum_size=Vector2(clampf(card_size.x*2.12,180,280),maxf(0,scroller.size.y-10.0))
	var style:=StyleBoxFlat.new();style.bg_color=Color("182f40");style.border_color=Color("b38e4c");style.set_border_width_all(1);style.set_corner_radius_all(7)
	style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=12;style.content_margin_bottom=12;panel.add_theme_stylebox_override("panel",style)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;panel.add_child(scroll)
	var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",8);scroll.add_child(column);row.add_child(panel)
	var heading:=HBoxContainer.new();column.add_child(heading)
	var illustration:=TextureRect.new();illustration.texture=load(UI+"ui-art-v263_"+icon_name+".webp");illustration.custom_minimum_size=Vector2(42,42);illustration.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;illustration.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;heading.add_child(illustration)
	var label:=Label.new();label.text=title;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(label)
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
	else:host.update_status("Kassa: 40 kulda → uuring kiirenes (+12 punkti), "+str(result.town))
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
		add_card("Kaubandus","res_gold","Vaja linna kuni %d ruudu kaugusel" % Discoveries.TRADE_RANGE,func():pass,false)
		return
	var stock: Dictionary=town.economy.realms[0].resources
	var discovered: bool=host.game.explored[0].has(str(int(landmark.c))+":"+str(int(landmark.r)))
	for offer in Discoveries.village_offers(landmark,Discoveries.village_age(host.game,landmark)):
		var missing:=trade_shortfall(stock,offer.give)
		var note: String="Avasta küla" if not discovered else "Puudu "+BuildFeedback.format(missing) if not missing.is_empty() else "Vaja "+BuildFeedback.format(offer.give)
		add_card(str(offer.label),offer_card_art(offer),note,make_village_trade.bind(str(offer.id)),discovered and missing.is_empty())

func village_title(site: Dictionary) -> String:
	var key: String=site.get("villageEconomy",{}).get("profile","")
	return str(Discoveries.VILLAGE_PROFILES.get(key,{}).get("name","Kaupmeeste küla"))

func village_details(site: Dictionary) -> String:
	var economy: Dictionary=site.get("villageEconomy",{})
	if economy.is_empty():return ""
	var profile: Dictionary=Discoveries.VILLAGE_PROFILES[economy.profile]
	var needs:=Discoveries.village_needs(site)
	var service:=str(Economy.DATA.data.buildings[profile.service].name) if int(economy.stage)>=2 else "Uus majapidamine" if int(economy.stage)>0 else ""
	var food:=float(economy.stock.bread)
	var output: String=BuildFeedback.format(profile.goods)
	var text: String=str(profile.work)+" · "+output+"\nToiduvaru %d" % floori(food)
	text+="\nVajab "+(BuildFeedback.format(needs) if not needs.is_empty() else "praegu vähe")
	if not service.is_empty():text+="\n"+service
	if int(economy.stage)<2:
		var target:=2*(int(economy.stage)+1)
		var coming:String="Uus majapidamine" if int(economy.stage)==0 else Economy.DATA.data.buildings[profile.service].name
		text+="\n%s · kaubapäevi %d/%d"%[coming,mini(int(economy.tradeDays),target),target]
		if int(economy.tradeDays)>=target:text+=" · ootab päeva toitu ja töövarusid"
	return text

func open_ruins(id: String) -> void:
	selected_ruins_id=id
	open_menu("ruins")

func populate_ruins() -> void:
	var site:=Discoveries.find_site(host.game,selected_ruins_id)
	if site.is_empty():return
	var stage:=int(site.get("surveyStage",0))
	var party:=Discoveries.party_at(host.game,site)
	var clue: Dictionary=site.get("surveyClue",{})
	var summary:=Discoveries.clue_text(clue) if stage>=2 else "Avatud sissepääsu juurest leiti esimene vihje." if stage==1 else "Too maadeavastaja või asunik varemete juurde."
	if site.get("claimedBy")!=null:
		summary="Tervikuna säilitatud." if site.get("ruinResolution")=="preserved" else "Leid on välja viidud."
		if not clue.is_empty():summary+="\n"+Discoveries.clue_text(clue)
	make_trade_group("Muistsed varemed",summary,"cmd_explore")
	if site.get("claimedBy")!=null:return
	if stage<2:
		var ready:=float(host.game.time)>=float(site.get("surveyReadyAt",0))
		var note: String="Vajab kohapeal uurijat" if not party else "Käiku toestatakse" if not ready else "Uuri kambrisse jäänud jälgi" if stage==1 else "Ava sissepääs"
		add_card("Jätka uurimist" if stage==1 else "Ava sissepääs","cmd_explore",note,act_on_ruins.bind("survey"),party and ready)
	else:
		add_card("Vii leid linna","res_gold",BuildFeedback.format(site.reward),act_on_ruins.bind("recover"),party)
		add_card("Säilita tervikuna","cmd_research","Dokumenteerimine · +20 teadust",act_on_ruins.bind("preserve"),party)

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
	add_card("Värbamine","cmd_army","Väljaõpe",func():host.show_training(),host.city_created)
	var current: Variant=host.selected_army()
	if current!=null:
		add_card("Jaga valitud armee pooleks","cmd_army","",army_action.bind("split"))
		add_card("Ühenda siin olevad armeed","cmd_army","",army_action.bind("merge"))
		add_card("Koonda oma armeed siia","cmd_army","",army_action.bind("rally"))
	for i in host.army_select.item_count:
		if not filter.strip_edges().is_empty() and not str(host.army_select.get_item_text(i)).to_lower().contains(filter.strip_edges().to_lower()):continue
		add_card(host.army_select.get_item_text(i),"unit_scout","Vali väe siht",choose_army.bind(i))
	for ship in host.game.get("ships",[]):
		if int(ship.team)!=0 or float(ship.hp)<=0:continue
		var name: String=NavalRules.SHIPS.data.get(ship.kind,{}).get("name","Laev")
		if not filter.strip_edges().is_empty() and not name.to_lower().contains(filter.strip_edges().to_lower()):continue
		add_card(name,"cmd_map","Vali laev",choose_ship.bind(int(ship.id)))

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


func choose_tenure(index: int, kind_id: String, request_import: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = str(Economy.DATA.data.buildings[kind_id].name)
	dialog.get_ok_button().text = "Ehitan ise"
	dialog.get_cancel_button().text = "Loobu"
	var layout := VBoxContainer.new()
	var explanation := Label.new()
	explanation.text = "Ise ehitades annad materjalid ja saad renti ning makse.\nKrundi pakkumisel ehitab pere oma kulul ja maksab makse."
	layout.add_child(explanation)
	var options := HBoxContainer.new()
	layout.add_child(options)
	var dimensions: Array[SpinBox] = []
	for caption in ["Krundi laius","Krundi sügavus"]:
		var size_input := SpinBox.new()
		size_input.min_value=12
		size_input.max_value=60
		size_input.step=2
		size_input.value=28
		size_input.suffix="m"
		options.add_child(preload("res://scripts/ui_theme.gd").labelled(caption,size_input))
		dimensions.append(size_input)
	var shape := OptionButton.new()
	shape.add_item("Ristkülik")
	shape.add_item("Lõigatud nurgaga")
	if kind_id=="house":shape.add_item(tr("Draw custom plot"))
	shape.item_selected.connect(func(selected:int):
		for dimension:SpinBox in dimensions:dimension.editable=selected!=2)
	options.add_child(preload("res://scripts/ui_theme.gd").labelled("Krundi kuju",shape))
	dialog.add_child(layout)
	dialog.add_button("Paku krunti",true,"offer")
	if not host.house_designer_id(kind_id,host.current_build_context()).is_empty() and kind_id!="field":
		dialog.add_button("Kujundan ise",true,"design")
	dialog.confirmed.connect(func():choose_building(index,request_import,false,true))
	dialog.custom_action.connect(func(action):
		if action=="design":
			dialog.hide()
			host.open_type_house_designer(kind_id,index)
			return
		if action!="offer":return
		if not host.detail_mode:host.toggle_detail()
		if not host.can_build_on_detail():return
		close_menu()
		host.cancel_build_placement()
		host.offer_draft={"type":kind_id,"width":dimensions[0].value,"depth":dimensions[1].value,"clipped":shape.selected==1,"drawOutline":shape.selected==2}
		host.build_select.select(index)
		host.build_angle=null
		host.build_placement_mode=true
		host.update_status(tr("Click the plot corners. Enter to list the plot, Backspace to undo, Esc to cancel.") if shape.selected==2 else "Klõpsa pakutava krundi keskpunkti. Ctrl + hiireratas pöörab krunti.")
		dialog.hide())
	dialog.visibility_changed.connect(func():
		if not dialog.visible:dialog.queue_free())
	host.add_child(dialog)
	dialog.popup_centered()
