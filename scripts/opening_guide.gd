extends PanelContainer

const ActionArt=preload("res://scripts/ui_action_art.gd")

const Uduoru=preload("res://scripts/uduoru_opening.gd")
const Projects = preload("res://scripts/neighbourhood_projects.gd")
const BuildFeedback = preload("res://scripts/build_feedback.gd")
const CityNeeds = preload("res://scripts/city_needs.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Research = preload("res://scripts/research_rules.gd")
const District = preload("res://scripts/district_context.gd")
const Mythic = preload("res://scripts/mythic_rules.gd")
const Raids = preload("res://scripts/world_raids.gd")
const FOOD_BUILDINGS := ["hunter", "fisher", "farm", "pasture", "vegetable_garden", "orchard"]
const FIRST_FOOD_CHOICES := ["hunter", "fisher"]

var host: Node3D
var hud: Control
var rows: VBoxContainer
var title: Label
var explanation: Label
var stocks: Label
var primary: Button
var secondary: Button
var dismiss: Button
var actions: BoxContainer
var project_focus: Button
var project_anchor: Dictionary={}
var project_bar: ProgressBar
var preview_project_key: Array=[]
var preview_project_tip := ""
var preview_tip_time := 0
var layout_width := 280.0
var menu_phase := ""
var refresh_elapsed := 0.0
var primary_action: Callable
var secondary_action: Callable

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("152735ee")
	frame.border_color = Color("ad884b")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(7)
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	frame.content_margin_top = 9
	frame.content_margin_bottom = 10
	add_theme_stylebox_override("panel", frame)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	var heading := HBoxContainer.new()
	rows.add_child(heading)
	title = make_label(Color("f6dfac"))
	title.add_theme_font_override("font", hud.ui_bold)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	project_focus=Button.new()
	project_focus.custom_minimum_size=Vector2(32,30)
	project_focus.tooltip_text="Näita kvartalit detailkaardil"
	ActionArt.decorate(project_focus,"focus",20)
	project_focus.pressed.connect(focus_project)
	project_focus.hide()
	heading.add_child(project_focus)
	dismiss = Button.new()
	dismiss.text = "×"
	dismiss.tooltip_text = "Peida algusjuhis selleks mänguks"
	dismiss.accessibility_name=dismiss.tooltip_text
	dismiss.pressed.connect(dismiss_panel)
	heading.add_child(dismiss)
	explanation = make_label(Color("eceee6"))
	rows.add_child(explanation)
	project_bar=ProgressBar.new()
	project_bar.custom_minimum_size.y=6
	project_bar.show_percentage=false
	project_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("82a982")
	fill.set_corner_radius_all(3)
	project_bar.add_theme_stylebox_override("fill",fill)
	project_bar.hide()
	rows.add_child(project_bar)
	stocks = make_label(Color("f5d992"))
	rows.add_child(stocks)
	actions = BoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	rows.add_child(actions)
	primary = make_button()
	primary.pressed.connect(func():if primary_action.is_valid():primary_action.call())
	actions.add_child(primary)
	secondary = make_button()
	secondary.pressed.connect(func():if secondary_action.is_valid():secondary_action.call())
	actions.add_child(secondary)

func make_label(color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	return label

func make_button() -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 31.0
	button.add_theme_color_override("font_color", Color("f6dfac"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("294051")
	style.border_color = Color("957a50")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 6
	style.content_margin_right = 6
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = Color("36566d")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button

func relayout(viewport: Vector2, scale: float) -> void:
	layout_width = minf(350.0 * maxf(0.86, scale), viewport.x * (0.62 if viewport.x<720.0 else 0.43))
	rows.custom_minimum_size.x = layout_width - 24.0
	actions.vertical = layout_width < (340.0 if menu_phase=="uduoru" else 260.0)
	position = Vector2(viewport.x - layout_width - 12.0, 113.0 if viewport.x<720.0 else maxf(56.0, 68.0 * scale))
	size = Vector2(layout_width, 0.0)
	var body_size := clampi(roundi(16.0 * scale), 13, 21)
	for label in [explanation, stocks, primary, secondary]:
		label.add_theme_font_size_override("font_size", body_size)
	title.add_theme_font_size_override("font_size", body_size + 2)

func _process(delta: float) -> void:
	if host.game.is_empty() or host.menu_open or host.battle_view != null or is_instance_valid(host.house_designer_layer) or (is_instance_valid(host.fpv_walker) and host.fpv_walker.active) or hud.research_screen.visible or hud.diplomacy_screen.visible or hud.stores_panel.visible or hud.city_overview.visible:
		hide()
		return
	if host.build_placement_mode and host.city_created and host.can_build_on_detail():
		show_placement()
		return
	if hud.tile_panel.visible or hud.dock_menu.visible or hud.building_inspector.visible:
		hide()
		return
	refresh_elapsed += delta
	var refresh_interval:=0.8 if menu_phase=="project" else 0.2
	if refresh_elapsed < refresh_interval and visible and menu_phase != "placement":
		return
	refresh_elapsed = 0.0
	if host.game.has("uduoru") and not host.game.uduoru.get("dismissed",false) and not host.detail_inspection:
		show_uduoru()
		return
	var city: Dictionary = host.current_build_context()
	var tracked := str(city.get("trackedNeighbourhood",""))
	if Projects.PLANS.has(tracked) and int(city.team)==0 and (not host.detail_inspection or host.can_build_on_detail()):
		show_project(city,tracked)
		return
	if host.game.get("openingGuideDismissed",false):
		hide()
		return
	if host.migration_active() and not host.city_created:
		show_migration()
		return
	if city.is_empty() or city.has("districtOf") or int(city.team) != 0 or float(host.game.time) - float(city.get("foundedAt", -3600.0)) >= 3600.0:
		hide()
		return
	var first_city: Variant = null
	for candidate in host.game.cities:
		if int(candidate.team) == 0:
			first_city = candidate
			break
	if first_city == null or int(first_city.id) != int(city.id):
		hide()
		return
	show_settlement(city)

func focus_project() -> void:
	if menu_phase=="uduoru":
		focus_uduoru_village()
		return
	if project_anchor.is_empty():return
	if not host.detail_mode:host.toggle_detail()
	if host.can_build_on_detail():
		host.camera_target=Vector3(project_anchor.x,0.0,project_anchor.z)
		host.zoom=46.0
		host.map_change_time=0.0
		host.update_camera()

func dismiss_panel() -> void:
	if menu_phase=="uduoru":
		host.game.uduoru.dismissed=true
	elif menu_phase=="project":
		host.current_build_context().erase("trackedNeighbourhood")
	else:
		host.game.openingGuideDismissed=true
	hide()

func show_project(city: Dictionary, id: String) -> void:
	menu_phase="project"
	project_focus.tooltip_text="Näita kvartalit detailkaardil"
	project_focus.accessibility_name=project_focus.tooltip_text
	var plan: Dictionary=Projects.PLANS[id]
	var state:=Projects.progress(id,Projects.survey(city.economy.buildings))
	project_anchor=state.anchor
	var step:=Projects.next_row(state)
	var note: String=plan.brief+" · kuni %d m" % plan.radius
	var label := "Linnaplaan"
	var action: Callable=hud.dock_menu.open_projects
	var secondary_label := ""
	if state.complete:
		note=plan.reward
	elif step>=0:
		var options: Array=plan.rows[step]
		var type:=str(options[0])
		for candidate: String in options:
			if host.city_build_error(city,candidate).is_empty():
				type=candidate
				break
		var issue: String=host.city_build_error(city,type)
		if issue.is_empty():
			label="Ehita · "+str(Economy.DATA.data.buildings[type].name)
			action=start_build.bind(type)
			var cost: Dictionary=host.placement_cost(city,type)
			var stock: Dictionary=city.economy.realms[city.team].resources
			var missing:=BuildFeedback.shortage(stock,cost)
			if not missing.is_empty():
				note+=". Puudu "+BuildFeedback.format(missing)+"."
				label="Telli materjal"
				action=request_project_materials.bind(type)
		else:
			note+=". "+issue
			if issue.begins_with("Uuri"):
				label="Ava uurimused"
				action=hud.open_research
		if action!=hud.dock_menu.open_projects: secondary_label="Linnaplaan"
	elif state.queued>0:
		note="Ehitajad lõpetavad tööd. "+str(plan.brief)+"."
	var count: String="%d/%d valmis" % [state.ready,state.total]
	if state.queued>0: count+="  ·  %d ehitusel" % state.queued
	set_panel(plan.name,note,count)
	project_bar.max_value=state.total
	project_bar.value=state.ready
	set_buttons(label,action,secondary_label,hud.dock_menu.open_projects)

func request_project_materials(type: String) -> void:
	for i in host.build_select.item_count:
		if host.build_select.get_item_metadata(i)==type:
			hud.dock_menu.choose_building(i,true)
			return

func show_migration() -> void:
	menu_phase = "migration"
	var chosen: bool = host.settler.has("chosenSiteV274")
	var seconds := maxi(0, ceili(float(host.game.migrationV274.until) - float(host.game.time)))
	var tip := "Linnakoht on valitud. Asula rajatakse rahvasterände lõpus." if chosen else "Leia kuiv linnakoht, mille lähedal on vett, metsa ja kivi."
	set_panel("Raja esimene asula", tip, "Rahvasterännet jäänud %d s" % seconds)
	if host.detail_mode and not host.detail_inspection:
		set_buttons("Kinnita linnakoht", host.select_city_site, "", Callable())
	else:
		set_buttons("Ava asuniku kaart", open_settler_map, "", Callable())

func open_settler_map() -> void:
	if host.detail_inspection:
		host.toggle_detail()
	if not host.detail_mode:
		host.toggle_detail()

func show_settlement(city: Dictionary) -> void:
	menu_phase = "settlement"
	var realm: Dictionary = city.economy.realms[0]
	var food := find_building(city, FOOD_BUILDINGS)
	var lumber := find_building(city, ["lumber"])
	var house := find_building(city, ["house"])
	var stock_line := "Toit %.0f · puit %.0f · elanikke %d" % [CityNeeds.food_total(realm.resources), float(realm.resources.get("wood", 0)), floori(float(realm.pop))]
	var food_ready := operational(food)
	var lumber_ready := operational(lumber)
	var house_ready := operational(house)
	if int(host.game.ages[0])==0 and not (food_ready and lumber_ready and house_ready):
		stock_line="Toit, puit ja kodu · %d/3 valmis" % (int(food_ready)+int(lumber_ready)+int(house_ready))
	if (food_ready and lumber_ready and house_ready) or int(host.game.ages[0])>0:
		show_village_goals(city,stock_line)
		return
	var suggested := first_food_choice(city)
	var active := food if not food.is_empty() and not food_ready else lumber if not lumber.is_empty() and not lumber_ready else {}
	if not active.is_empty() and not active.get("ready", false):
		set_panel("Esimene asula", construction_status(active), stock_line)
		set_buttons("Ava ehitusplats", inspect_job.bind(active), "Korjajad", host.show_basic_labor)
		return
	if food_ready:
		var output: String = Economy.DATA.data.buildings[food.type].get("out", "")
		var food_name: String = Economy.DATA.data.resource_names.get(output, output)
		var delivery: float = host.labor_delivered_per_minute(realm, float(city.economy.time), output) if not output.is_empty() else 0.0
		var production := "%s valmis. Laos %s %.1f." % [Economy.DATA.data.buildings[food.type].name, food_name.to_lower(), float(realm.resources.get(output, 0))]
		if delivery > 0.0:
			production += " Viimase 5 min keskmine vedu %.1f minutis." % delivery
		if not str(food.get("status", "")).is_empty():
			production += " " + str(food.status) + "."
		set_panel("Esimene toiduallikas", production, stock_line)
		if not house_ready:
			if house.is_empty():
				set_buttons("Ehita elamu", start_build.bind("house"), "", Callable())
			else:
				set_buttons("Ava elamu ehitus", inspect_job.bind(house), "", Callable())
		else:
			set_buttons("Varu puitu", start_build.bind("lumber"), "Korjajad", host.show_basic_labor)
		return
	if not food.is_empty() and food.get("disabled", false):
		set_panel("Esimene toiduallikas", "Toiduhoone töö on peatatud. Jätkamiseks ava hoone ja määra töötajad.", stock_line)
		set_buttons("Ava toiduhoone", inspect_job.bind(food), "Korjajad", host.show_basic_labor)
		return
	if suggested.is_empty():
		set_panel("Esimene asula", "Määra korjajad marju ja puitu tooma. Sellest piisab alustamiseks ka sobiva jahimaa või püügikoha puudumisel.", stock_line)
		set_buttons("Ava korjajad", host.show_basic_labor, "Varu puitu" if not lumber_ready else "", start_build.bind("lumber"))
		return
	var research: Dictionary = host.game.research[0]
	var technology: String = Research.DATA.data.build_tech.get(suggested, "")
	var lumber_shortfall := float(BuildFeedback.shortage(realm.resources, BuildFeedback.cost_for("lumber")).get("wood", 0.0))
	if not technology.is_empty() and technology not in research.known:
		show_food_research(suggested, technology, research, stock_line, lumber_ready, lumber_shortfall)
		return
	if lumber_ready:
		set_panel("Esimene asula", "Metsamaja töötab. Lisa toit, et asula kasv saaks jätkuda.", stock_line)
		set_buttons("Kindlusta toit", start_build.bind(suggested), "Korjajad", host.show_basic_labor)
		return
	var food_label: String = Economy.DATA.data.buildings[suggested].name
	var food_shortfall := float(BuildFeedback.shortage(realm.resources, BuildFeedback.cost_for(suggested)).get("wood", 0.0))
	if food_shortfall>0.0 and lumber_shortfall>0.0:
		set_panel("Kogu ehituspuitu", "Järgmise hoone jaoks on puudu vähemalt %d puitu. Määra korjajad puitu ja marju tooma." % ceili(minf(food_shortfall,lumber_shortfall)), stock_line)
		set_buttons("Ava korjajad", host.show_basic_labor, "", Callable())
		return
	var wood_tip := "Metsamaja jaoks on puudu %d puitu." % ceili(lumber_shortfall) if lumber_shortfall>0.0 else "Metsamaja toob järgnevateks ehitusteks puitu."
	set_panel("Esimene asula", "%s kindlustab toidu. %s" % [food_label,wood_tip], stock_line)
	set_buttons("Kindlusta toit", start_build.bind(suggested), "Korjajad" if lumber_shortfall>0.0 else "Varu puitu", host.show_basic_labor if lumber_shortfall>0.0 else start_build.bind("lumber"))

func show_village_goals(city: Dictionary, stock_line: String) -> void:
	var needs:=CityNeeds.calculate(city,int(host.game.ages[0]))
	var danger:=Mythic.incoming_warning(host.game,city)
	if danger.is_empty():danger=Raids.warning(host.game,city)
	if not danger.is_empty():
		set_panel("Asula kaitse",danger,stock_line)
		set_buttons("Linna ülevaade",hud.open_city_overview,"Väed",hud.open_card.bind("armies"))
		return
	if float(needs.food_minutes)<3. or (float(needs.water_minutes)<2. and not needs.waterFetch) or float(needs.housing)<1.:
		set_panel("Kindlusta küla varud",CityNeeds.next_improvement(needs,int(host.game.ages[0])) if float(needs.food_minutes)<2. or float(needs.housing)<1. or (float(needs.water_minutes)<2. and not needs.waterFetch) else "Kogu toitu vähemalt kolmeks minutiks.",stock_line)
		set_buttons("Linna ülevaade",hud.open_city_overview,"Korjajad",host.show_basic_labor)
		return
	var last: Dictionary=city.get("lastTradeDelivery",{})
	var forts:=find_building(city,["watchtower","stonetower","keep","gatehouse"])
	var arrived:=not last.is_empty() or city.has("lastVillageTrade")
	var defended:=operational(forts) and float(forts.get("assigned",0))>=.75
	if arrived and defended:
		hide()
		return
	var scout_first: bool=not arrived and (defended or float(host.game.time)<float(host.game.get("peaceUntilV276",1200.))-300.)
	if not defended and not scout_first:
		show_defense_goal(city,stock_line)
		return
	if not arrived:
		var incoming: bool=host.game.get("shipments",[]).any(func(cargo):return int(cargo.get("to",-1))==int(city.id))
		var tip: String="Kaup on teel. Vaata kaubavooru seisu." if incoming else "Saada avastaja kaupmeeste küla otsima. Leitud külas saad varusid vahetada või hiljem sõbralikult naabrilt kaupa tellida."
		set_panel("Esimene kaubavahetus",tip,stock_line)
		set_buttons("Ava kaubandus",hud.open_card.bind("trade"),"Valmista kaitse ette" if not defended else "Diplomaatia",queue_defense_research if not defended else hud.diplomacy_screen.open_screen)
	else:
		show_defense_goal(city,stock_line)

func show_defense_goal(city: Dictionary, stock_line: String) -> void:
	var tower:=find_building(city,["watchtower","stonetower","keep","gatehouse"])
	if not tower.is_empty():
		if operational(tower):
			set_panel("Mehita valvetorn","Vali linna ülevaates kaitseprioriteet, et suunata töötajad valvesse.",stock_line)
			set_buttons("Linna ülevaade",hud.open_city_overview,"Väed",hud.open_card.bind("armies"))
		else:
			set_panel("Valmista kaitse ette",construction_status(tower),stock_line)
			set_buttons("Ava ehitusplats",inspect_job.bind(tower),"Linna ülevaade",hud.open_city_overview)
		return
	var research: Dictionary=host.game.research[0]
	if "fortifications" not in research.known and "masonry" not in research.known:
		set_panel("Kaitse küla","Uuri kaitserajatisi. Valvetorn vajab ehitusmaterjali ja valvurit.",stock_line)
		set_buttons("Kaitse uurimisse",queue_defense_research,"Väed",hud.open_card.bind("armies"))
		return
	var type: String="watchtower" if int(host.game.ages[0])==0 else "stonetower"
	var issue: String=host.city_build_error(city,type)
	var quarry:=find_building(city,["quarry"])
	if not issue.is_empty() and not operational(quarry) and host.city_build_error(city,"quarry").is_empty():
		set_panel("Kaitse küla","Tornile on vaja kivimurdu. Hoia seni vägi asulas.",stock_line)
		set_buttons("Ehita kivimurd",start_build.bind("quarry"),"Väed",hud.open_card.bind("armies"))
		return
	set_panel("Kaitse küla","Mehitatud torn hoiab ründajaid eemal. Vali koht linna või sissetuleva tee lähedal.",stock_line)
	set_buttons("Ehita valvetorn" if issue.is_empty() else "Ava ehitusmenüü",start_build.bind(type) if issue.is_empty() else hud.open_card.bind("build"),"Väed",hud.open_card.bind("armies"))

func queue_defense_research() -> void:
	var research: Dictionary=host.game.research[0]
	for tech in ["stone_tools","fortifications"]:
		if tech in research.known or research.active==tech or tech in research.queue:continue
		queue_food_research(tech)
	hud.open_research()

func find_building(city: Dictionary, types: Array) -> Dictionary:
	var first: Dictionary={}
	for building in District.all_buildings(city):
		if building.type in types and not building.get("virtual", false) and float(building.get("hp", 0.0)) > 0.0:
			if operational(building):return building
			if first.is_empty():first=building
	return first

func operational(building: Dictionary) -> bool:
	return building.get("ready", false) and not building.get("disabled", false)

func first_food_choice(city: Dictionary) -> String:
	var cell: Dictionary = host.city_cell_data(city)
	var nearby_game: bool = city.world.resources.any(func(resource):return resource.kind == "game" and not resource.get("removed", false))
	for type in FIRST_FOOD_CHOICES:
		if type == "hunter" and (not nearby_game or not cell.get("deposits", {}).get("game", false)):
			continue
		if type == "fisher" and not (cell.get("river", false) or host.is_coast(int(city.c), int(city.r)) or host.city_has_river(city)):
			continue
		if host.city_build_error(city, type).is_empty():
			return type
		var technology: String = Research.DATA.data.build_tech.get(type, "")
		if not technology.is_empty() and Research.tech_block(host.game.research[0], technology).is_empty():
			return type
	return ""

func show_food_research(building: String, technology: String, research: Dictionary, stock_line: String, lumber_ready: bool, lumber_shortfall: float) -> void:
	var tech: Dictionary = Research.DATA.data.techs[technology]
	var name: String = Economy.DATA.data.buildings[building].name
	var description := "%s avab hoone %s. Korjajad saavad seni marju tuua." % [tech.name, name.to_lower()]
	var action_text := "Uuri jahti" if technology == "hunting" else "Uuri kalapüüki"
	var action := queue_food_research.bind(technology)
	if research.active == technology:
		var target := maxf(1.0, Research.research_cost(host.game, tech))
		var percent := roundi(100.0 * clampf(float(research.progress.get(technology, 0.0)) / target, 0.0, 1.0))
		description = "%s avab hoone %s. Uuritud %d%%." % [tech.name, name.to_lower(), percent]
		action_text = "Jätka uurimist" if research.paused else "Korjajad"
		action = host.toggle_research_pause if research.paused else host.show_basic_labor
	elif technology in research.queue:
		description = "%s on uurimisjärjekorras. Korjajad saavad seni marju tuua." % tech.name
		action_text = "Ava uurimused"
		action = hud.open_research
	var wood_action := "Varu puitu" if not lumber_ready else ""
	var collect := start_build.bind("lumber")
	if not lumber_ready:
		if lumber_shortfall>0.0:
			description += " Metsamaja jaoks on veel vaja %d puitu." % ceili(lumber_shortfall)
			wood_action = "Ava korjajad" if action_text!="Korjajad" else ""
			collect = host.show_basic_labor
		else:
			description += " Metsamaja saab vahepeal valmis ehitada."
	set_panel("Esimene toiduallikas", description, stock_line)
	set_buttons(action_text, action, wood_action, collect)

func queue_food_research(technology: String) -> void:
	var result := Research.queue_research(host.game, 0, technology)
	if result.has("error"):
		host.update_status(str(result.error))
		return
	host.refresh_research_options()
	host.update_research_status()
	host.update_status("Uurimisteema: " + str(Research.DATA.data.techs[technology].name))

func construction_status(building: Dictionary) -> String:
	var name: String = Economy.DATA.data.buildings[building.type].name
	if building.get("disabled", false):
		return "%s. Ehitus on peatatud." % name
	var remaining := float(building.get("materialsRemaining", 0.0))
	if remaining > 0.0:
		return "%s. Ehitusplatsile on veel viia %.0f ühikut materjali." % [name, remaining]
	var duration := float(building.get("buildTimeV1757", Economy.DATA.data.buildings[building.type].time)) * Economy.tempo_factor(host.game)
	return "%s. Ehitusest on valmis %d%%." % [name, roundi(clampf(float(building.get("progress", 0.0)) / maxf(1.0, duration), 0.0, 1.0) * 100.0)]

func start_build(type: String) -> void:
	hud.dock_menu.choose_building_type(type)

func inspect_job(building: Dictionary) -> void:
	if not host.detail_mode:
		host.toggle_detail()
	if not host.can_build_on_detail():
		return
	var index: int = host.current_build_context().economy.buildings.find(building)
	if index >= 0:
		host.select_building_index(index)
		host.camera_target = Vector3(building.x, 0.0, building.z)
		host.update_camera()
		hud.building_inspector.show_selected()

func show_placement() -> void:
	menu_phase = "placement"
	var type: String = host.build_select.get_item_metadata(host.build_select.selected)
	var city: Dictionary = host.current_build_context()
	var wall: bool = host.wall_drawing_active()
	var segments := maxi(1, int(host.wall_preview_segments))
	var preview_house: Dictionary=host.preview_site_cache.get("check",{}).get("house",{}) if type=="house" else {}
	var cost: Dictionary = host.wall_cost(type, segments) if wall else host.placement_cost(city,type,int(preview_house.get("shape",-1)))
	var stock: Dictionary = city.economy.realms[city.team].resources
	var missing := BuildFeedback.shortage(stock, cost)
	host.refresh_preview_materials(missing.is_empty())
	var title_text: String = Economy.DATA.data.buildings[type].name
	var hint: String = host.building_preview_error
	if not missing.is_empty() and (hint.is_empty() or hint.begins_with("Puudu:")):
		hint = "Ehitusmaterjale ei jätku."
	if hint.is_empty():
		if wall:
			hint = "Klõpsa ühe lõigu jaoks või lohista pikem müür."
		elif type == "field":
			hint = "Lohista põllu ala kaardile."
		elif is_instance_valid(host.building_preview):
			var site:Dictionary=host.preview_site_cache.get("check",{})
			if site.has("streetConnected"):
				hint="Sissepääs on rajaga ühendatud." if site.streetConnected else "Sissepääs on vaba. Läheduses pole veel sissekäidud rada."
			else:hint="Sobiv koht. Klõpsa ehitamiseks või vajuta Esc tühistamiseks."
		else:
			hint = "Vali kaardil ehituskoht. Esc tühistab."
	var price := ("Hind %d lõigule · " % segments if wall else "Hind · ") + BuildFeedback.cost_line(cost)
	if not missing.is_empty():
		price += "\nPuudu · " + BuildFeedback.format(missing)
	if type=="house":
		title_text += " · " + host.house_mode_name(city)
		if host.house_mode==0 and host.house_designer_id(type,city)=="house@2" and preview_house.has("shape"):
			title_text += " · " + str(host.HouseSites.ROMAN_NAMES[int(preview_house.shape)+1])
		if host.house_mode==host.HouseSites.MANUAL and not host.manual_house_ready:
			hint="Klõpsa krundil, et avada majaplaani joonistamine."
		set_buttons("‹ Eelmine",host.cycle_house_mode.bind(-1),"Järgmine ›",host.cycle_house_mode.bind(1))
	else:set_buttons("", Callable(), "", Callable())
	var tracked:=str(city.get("trackedNeighbourhood",""))
	if Projects.PLANS.has(tracked) and is_instance_valid(host.building_preview) and host.building_preview_error.is_empty() and missing.is_empty():
		var at:=Vector2(host.building_preview.position.x,host.building_preview.position.z)
		var key: Array=[city.id,city.c,city.r,tracked,type,at]
		var now:=Time.get_ticks_msec()
		if key!=preview_project_key or now>=preview_tip_time:
			preview_project_key=key
			preview_tip_time=now+800
			preview_project_tip=Projects.placement_hint(tracked,type,at,Projects.survey(city.economy.buildings))
		if not preview_project_tip.is_empty(): price+="\n"+preview_project_tip
	set_panel(title_text, hint, price, false)

func set_panel(heading: String, description: String, summary: String, close := true) -> void:
	if title.text != heading:title.text = heading
	if explanation.text != description:explanation.text = description
	if stocks.text != summary:stocks.text = summary
	project_focus.visible = menu_phase=="project" and not project_anchor.is_empty()
	project_bar.visible = menu_phase=="project"
	dismiss.tooltip_text="Lõpeta selle sihi jälgimine" if menu_phase=="project" else "Peida algusjuhis selleks mänguks"
	dismiss.accessibility_name=dismiss.tooltip_text
	dismiss.visible = close
	show()

const GUIDE_ART:={
	"Ava asuniku kaart":"map","Kinnita linnakoht":"settler","Ava ehitusplats":"build",
	"Ehita elamu":"house","Ava elamu ehitus":"house","Varu puitu":"wood",
	"Korjajad":"workers","Ava korjajad":"workers","Ava toiduhoone":"food","Kindlusta toit":"food",
	"Uuri jahti":"research","Linna ülevaade":"city","Väed":"army","Ava kaubandus":"trade",
	"Diplomaatia":"relations","Valmista kaitse ette":"wall","Kaitse uurimisse":"research",
	"Ehita kivimurd":"stone","Ehita valvetorn":"tower","‹ Eelmine":"back","Järgmine ›":"house"
}

func guide_art(label: String) -> String:
	if label=="Linnaplaan":return "map"
	if label=="Ava uurimused":return "research"
	return str(GUIDE_ART.get(label,"build"))

func set_buttons(a: String, action_a: Callable, b: String, action_b: Callable) -> void:
	actions.vertical=layout_width < (340.0 if menu_phase=="uduoru" else 260.0)
	primary_action = action_a
	secondary_action = action_b
	primary.visible = not a.is_empty()
	secondary.visible = not b.is_empty()
	for entry in [[primary,a],[secondary,b]]:
		var button: Button=entry[0]
		var label: String=entry[1]
		if button.text==label:continue
		button.text=label
		button.tooltip_text=label
		ActionArt.decorate(button,guide_art(label),19)
	actions.visible = primary.visible or secondary.visible
	size = Vector2(layout_width, 0.0)

func show_uduoru()->void:
	var s:Dictionary=host.game.uduoru
	var town:=Uduoru.city_for(host.game)
	if town.is_empty():
		hide()
		return
	menu_phase="uduoru"
	var now:=floori(float(s.time))
	var time:="%d:%02d" % [now/60,now%60]
	var stats:=tr("%s / 25:00 · %d delivered · %d lost") % [time,int(s.arrived),int(s.lost)]
	var stock:Dictionary=town.economy.realms[0].resources
	stats+="\n"+tr("Imported: %d wood / %d food · Pantry: %d food") % [roundi(float(s.wood)),roundi(float(s.food)),roundi(CityNeeds.food_total(stock))]
	if s.plan=="":
		set_panel(tr("Uduoru Pass"),
			tr("The cliff shelters Uduoru. Goblin patrols threaten the road and town stores. Take two workers off their jobs to escort caravans, or spend 18 wood and 8 stone on a watchtower. Keep Uduoru supplied for 25 minutes."),
			stats,false)
		set_buttons(tr("Escort caravans"),host.choose_uduoru.bind("trade"),tr("Build watchtower"),host.choose_uduoru.bind("watch"))
	elif s.complete:
		var close:=tr("Opening complete. Store raids: %d; stopped by the watch: %d. Continue in the same city.") % [int(s.get("stockRaids",0)),int(s.get("stockSaved",0))]
		set_panel(tr("Uduoru · Opening review"),close,stats)
		set_buttons(tr("Return to the pass"),Uduoru.focus.bind(host),"",Callable())
	else:
		var note:=""
		match str(s.event):
			"trade_order":note=tr("The first caravan leaves in 30 seconds. Two escorts leave their city jobs while each caravan is on the road.")
			"tower_order","tower_wait":
				var tower:=Uduoru.tower_for(town)
				note=tr("The builders are preparing the pass. Traders will wait for a staffed watchtower.")
				if not tower.is_empty() and float(tower.get("materialsRemaining",0.))>0.:
					note+=" "+tr("Materials still to carry: %d.") % ceili(float(tower.materialsRemaining))
			"staff_tower":note=tr("The tower is ready, but the caravan waits for one guard. Use the defense labor priority to assign one.")
			"moving":
				var hold:=int(s.get("reserved",0))
				var arrival:=maxi(0,ceili(float(s.trip.end)-float(s.time)))
				note=tr("Caravan reaches the market in %d s. Workers away: %d.") % [arrival,hold]
				if int(s.trip.number)%3==0:
					note+=" "+tr("Goblin patrol at the pass. This trip needs two escorts or an occupied watchtower.")
			"safe_delivery":note=tr("The goblin patrol turned back. The cargo arrived intact.")
			"ambush":note=tr("A goblin patrol took the cargo. The trader escaped, but the next trip must wait.")
			"stock_raid":note=tr("A patrol slipped past the unguarded pass and took up to 12 wood and 8 food from town.")
			"town_safe":note=tr("The watch saw off a patrol before it could reach the town stores.")
			"delivered":note=tr("The cargo is in the city stores. Next departure in %d s.") % maxi(0,ceili(float(s.next)-float(s.time)))
			"market_closed":note=tr("The market cannot unload goods. Reopen or rebuild it to resume deliveries.")
		var title_:=tr("Uduoru · Trade first") if s.plan=="trade" else tr("Uduoru · Watch first")
		set_panel(title_,note,stats,false)
		if s.plan=="trade":
			var toggle:=tr("Use 2 escorts next trip") if int(s.escort)==0 else tr("No escort next trip")
			set_buttons(toggle,toggle_uduoru_escort,tr("Show pass"),Uduoru.focus.bind(host))
		else:
			set_buttons(tr("Show pass"),Uduoru.focus.bind(host),"",Callable())
	if int(s.get("village",{}).get("id",-1))>=0:
		project_focus.show()
		project_focus.tooltip_text=tr("Show goblin village")
		project_focus.accessibility_name=project_focus.tooltip_text

func toggle_uduoru_escort()->void:
	var s:Dictionary=host.game.get("uduoru",{})
	if s.is_empty() or s.plan!="trade" or s.complete:return
	s.escort=2 if int(s.escort)==0 else 0
	show_uduoru()

func focus_uduoru_village()->void:
	var target:Dictionary=host.game.get("uduoru",{}).get("village",{})
	if target.is_empty():return
	if host.detail_mode:host.toggle_detail()
	host.selected=Vector2i(target.c,target.r)
	host.open_selected_tile()
