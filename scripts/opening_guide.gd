extends PanelContainer

const ActionArt=preload("res://scripts/ui_action_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")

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
var dismiss: BaseButton
var actions: BoxContainer
var heading_icon: TextureRect
var project_focus: BaseButton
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
	var frame := Ui.sheet(13)
	add_theme_stylebox_override("panel", frame)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	var heading := HBoxContainer.new()
	rows.add_child(heading)
	heading_icon=ActionArt.picture("medallions/map",Vector2(35,35))
	heading.add_child(heading_icon)
	title = make_label(Color("f6dfac"))
	title.add_theme_font_override("font", Ui.title_font())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	project_focus=Ui.round_button("target","Show the district on the detail map",focus_project,34)
	project_focus.hide()
	heading.add_child(project_focus)
	dismiss = Ui.close_button(dismiss_panel)
	dismiss.custom_minimum_size=Vector2(34,34)
	dismiss.tooltip_text = "Hide the opening guide for this game"
	dismiss.accessibility_name=dismiss.tooltip_text
	heading.add_child(dismiss)
	explanation = make_label(Color("eceee6"))
	rows.add_child(explanation)
	project_bar=ProgressBar.new()
	project_bar.custom_minimum_size.y=11
	project_bar.show_percentage=false
	project_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	project_bar.theme=Ui.shared()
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
	button.theme=Ui.shared()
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
		hud.construction.dismiss()
		hide()
		return
	if host.build_placement_mode and host.city_created and host.can_build_on_detail():
		hide()
		show_placement()
		return
	hud.construction.dismiss()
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
	if not host.city_created and not host.game.get("migrationV274",{}).is_empty():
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
	var request:Dictionary=city.get("councilRequest",{})
	if not request.is_empty() and host.game.time-float(city.get("foundedAt",0))<2700.:
		var days=preload("res://scripts/town_days.gd")
		for notice:Dictionary in days.Board.items(host.game):
			if notice.read or not days.active(city,notice,host.game.time):continue
			menu_phase="council"
			set_panel(tr("Town council"),tr(days.PROJECTS[request.key][0]),days.objective(city,host.game.time))
			set_buttons(tr("Review choices"),hud.dock_menu.open_notice_board,tr("Later"),defer_council.bind(notice))
			return
	show_settlement(city)

func defer_council(notice:Dictionary)->void:
	notice.read=true
	hide()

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
	project_focus.tooltip_text="Show the district on the detail map"
	project_focus.accessibility_name=project_focus.tooltip_text
	var plan: Dictionary=Projects.PLANS[id]
	var state:=Projects.progress(id,Projects.survey(city.economy.buildings))
	project_anchor=state.anchor
	var step:=Projects.next_row(state)
	var note: String=plan.brief+" · up to %d m" % plan.radius
	var label := "Town plan"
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
			label="Build · "+Research.translated(str(Economy.DATA.data.buildings[type].name))
			action=start_build.bind(type)
			var cost: Dictionary=host.placement_cost(city,type)
			var stock: Dictionary=city.economy.realms[city.team].resources
			var missing:=BuildFeedback.shortage(stock,cost)
			if not missing.is_empty():
				note+=". Missing "+BuildFeedback.format(missing)+"."
				label="Order material"
				action=request_project_materials.bind(type)
		else:
			note+=". "+issue
			if issue.begins_with("Research"):
				label="Open research"
				action=hud.open_research
		if action!=hud.dock_menu.open_projects: secondary_label="Town plan"
	elif state.queued>0:
		note="The builders are finishing their work. "+str(plan.brief)+"."
	var count: String="%d/%d done" % [state.ready,state.total]
	if state.queued>0: count+="  ·  %d under construction" % state.queued
	set_panel(plan.name,note,count)
	project_bar.max_value=state.total
	project_bar.value=state.ready
	set_buttons(label,action,secondary_label,hud.dock_menu.open_projects)

func request_project_materials(type: String) -> void:
	for i in host.build_select.item_count:
		if host.build_select.get_item_metadata(i)==type:
			hud.dock_menu.choose_building(i)
			return

func show_migration() -> void:
	menu_phase = "migration"
	var seconds := maxi(0, ceili(float(host.game.migrationV274.until) - float(host.game.time)))
	if not host.migration_active():
		set_panel(tr("Found your first city"), tr("Choose a dry location and confirm it to found your city."), tr("Settled Villages discovered"))
		if host.detail_mode and not host.detail_inspection:
			set_buttons(tr("Found city here"),host.select_city_site,"",Callable())
		else:
			set_buttons(tr("Open settler map"),open_settler_map,"",Callable())
		return
	var tip := tr("Explore the map while Settled Villages is being discovered. Afterwards, choose a dry place for your first city.")
	set_panel(tr("Discover Settled Villages"), tip, tr("Discovery in %d s") % seconds)
	if host.detail_mode and not host.detail_inspection:
		set_buttons("", Callable(), "", Callable())
	else:
		set_buttons("Open the settler's map", open_settler_map, "", Callable())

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
	var stock_line := "Food %.0f · wood %.0f · residents %d" % [CityNeeds.food_total(realm.resources), float(realm.resources.get("wood", 0)), floori(float(realm.pop))]
	var food_ready := operational(food)
	var lumber_ready := operational(lumber)
	var house_ready := operational(house)
	if int(host.game.ages[0])==0 and not (food_ready and lumber_ready and house_ready):
		stock_line="Food, wood and a home · %d/3 done" % (int(food_ready)+int(lumber_ready)+int(house_ready))
	if (food_ready and lumber_ready and house_ready) or int(host.game.ages[0])>0:
		show_village_goals(city,stock_line)
		return
	var suggested := first_food_choice(city)
	var active := food if not food.is_empty() and not food_ready else lumber if not lumber.is_empty() and not lumber_ready else {}
	if not active.is_empty() and not active.get("ready", false):
		set_panel("First settlement", construction_status(active), stock_line)
		set_buttons("Open the building site", inspect_job.bind(active), "Gatherers", host.show_basic_labor)
		return
	if food_ready:
		var output: String = Economy.DATA.data.buildings[food.type].get("out", "")
		var food_name: String = Economy.DATA.data.resource_names.get(output, output)
		var delivery: float = host.labor_delivered_per_minute(realm, float(city.economy.time), output) if not output.is_empty() else 0.0
		var production := "%s finished. In stock %s %.1f." % [Economy.DATA.data.buildings[food.type].name, food_name.to_lower(), float(realm.resources.get(output, 0))]
		if delivery > 0.0:
			production += " Average haul over the last 5 min %.1f per minute." % delivery
		if not str(food.get("status", "")).is_empty():
			production += " " + str(food.status) + "."
		set_panel("First food source", production, stock_line)
		if not house_ready:
			if house.is_empty():
				set_buttons("Build a home", start_build.bind("house"), "", Callable())
			else:
				set_buttons("Open home construction", inspect_job.bind(house), "", Callable())
		else:
			set_buttons("Stock up on wood", start_build.bind("lumber"), "Gatherers", host.show_basic_labor)
		return
	if not food.is_empty() and food.get("disabled", false):
		set_panel("First food source", "Work at the food building is paused. To resume, open the building and assign workers.", stock_line)
		set_buttons("Open the food building", inspect_job.bind(food), "Gatherers", host.show_basic_labor)
		return
	if suggested.is_empty():
		set_panel("First settlement", "Assign gatherers to bring berries and wood. That is enough to start, even without good hunting grounds or fishing spots.", stock_line)
		set_buttons("Open gatherers", host.show_basic_labor, "Stock up on wood" if not lumber_ready else "", start_build.bind("lumber"))
		return
	var research: Dictionary = host.game.research[0]
	var technology: String = Research.DATA.data.build_tech.get(suggested, "")
	var lumber_shortfall := float(BuildFeedback.shortage(realm.resources, BuildFeedback.cost_for("lumber")).get("wood", 0.0))
	if not technology.is_empty() and technology not in research.known:
		show_food_research(suggested, technology, research, stock_line, lumber_ready, lumber_shortfall)
		return
	if lumber_ready:
		set_panel("First settlement", "The lumber camp is working. Add food so the settlement can keep growing.", stock_line)
		set_buttons("Secure food", start_build.bind(suggested), "Gatherers", host.show_basic_labor)
		return
	var food_label: String = Economy.DATA.data.buildings[suggested].name
	var food_shortfall := float(BuildFeedback.shortage(realm.resources, BuildFeedback.cost_for(suggested)).get("wood", 0.0))
	if food_shortfall>0.0 and lumber_shortfall>0.0:
		set_panel("Gather building wood", "At least %d more wood is needed for the next building. Assign gatherers to bring wood and berries." % ceili(minf(food_shortfall,lumber_shortfall)), stock_line)
		set_buttons("Open gatherers", host.show_basic_labor, "", Callable())
		return
	var wood_tip := "%d more wood is needed for the lumber camp." % ceili(lumber_shortfall) if lumber_shortfall>0.0 else "The lumber camp brings wood for the next buildings."
	set_panel("First settlement", "%s secures food. %s" % [food_label,wood_tip], stock_line)
	set_buttons("Secure food", start_build.bind(suggested), "Gatherers" if lumber_shortfall>0.0 else "Stock up on wood", host.show_basic_labor if lumber_shortfall>0.0 else start_build.bind("lumber"))

func show_village_goals(city: Dictionary, stock_line: String) -> void:
	var needs:=CityNeeds.calculate(city,int(host.game.ages[0]))
	var danger:=Mythic.incoming_warning(host.game,city)
	if danger.is_empty():danger=Raids.warning(host.game,city)
	if not danger.is_empty():
		set_panel("Settlement defence",danger,stock_line)
		set_buttons("Town overview",hud.open_city_overview,"Troops",hud.open_card.bind("armies"))
		return
	if float(needs.food_minutes)<3. or (float(needs.water_minutes)<2. and not needs.waterFetch) or float(needs.housing)<1.:
		if float(needs.food_minutes)>=2. and float(needs.housing)>=1. and CityNeeds.needs_well(needs):
			show_water_goal(city,needs,stock_line)
			return
		set_panel("Secure the village's stores",CityNeeds.next_improvement(needs,int(host.game.ages[0]),host.game.research[0].known) if float(needs.food_minutes)<2. or float(needs.housing)<1. or (float(needs.water_minutes)<2. and not needs.waterFetch) else "Gather food for at least three minutes.",stock_line)
		set_buttons("Town overview",hud.open_city_overview,"Gatherers",host.show_basic_labor)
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
		var tip: String="The goods are on the way. Check the caravan's status." if incoming else "Send an explorer to look for a merchant village. In a village you find you can trade supplies, or later order goods from a friendly neighbour."
		set_panel("First trade",tip,stock_line)
		set_buttons("Open trade",hud.open_card.bind("trade"),"Prepare the defence" if not defended else "Diplomacy",queue_defense_research if not defended else hud.diplomacy_screen.open_screen)
	else:
		show_defense_goal(city,stock_line)

# A well can only be built after its discovery. Offer the step that is
# actually possible now instead of a building the player cannot place yet.
func show_water_goal(city: Dictionary, needs: Dictionary, stock_line: String) -> void:
	var research: Dictionary=host.game.research[0]
	var heading := "Secure the village's stores"
	if "water" not in research.known:
		var tech: Dictionary=Research.DATA.data.techs.water
		if research.active=="water":
			var target:=maxf(1.0,Research.research_cost(host.game,tech))
			var percent:=roundi(100.0*clampf(float(research.progress.get("water",0.0))/target,0.0,1.0))
			set_panel(heading,"Your scholars are studying wells. %d%% researched." % percent,stock_line)
			set_buttons("Open research",hud.open_research,"Gatherers",host.show_basic_labor)
		elif "water" in research.queue:
			set_panel(heading,"Wells and water is in the research queue. Build a well when it is finished.",stock_line)
			set_buttons("Open research",hud.open_research,"Gatherers",host.show_basic_labor)
		else:
			set_panel(heading,CityNeeds.next_improvement(needs,int(host.game.ages[0]),research.known),stock_line)
			set_buttons("Research wells",queue_water_research,"Gatherers",host.show_basic_labor)
		return
	var well:=find_building(city,["well"])
	if not well.is_empty() and not well.get("ready",false):
		set_panel(heading,construction_status(well),stock_line)
		set_buttons("Open the building site",inspect_job.bind(well),"Gatherers",host.show_basic_labor)
		return
	set_panel(heading,CityNeeds.next_improvement(needs,int(host.game.ages[0]),research.known),stock_line)
	set_buttons("Build a well",start_build.bind("well"),"Town overview",hud.open_city_overview)

func queue_water_research() -> void:
	for tech in ["settlement","water"]:
		var research: Dictionary=host.game.research[0]
		if tech in research.known or research.active==tech or tech in research.queue:continue
		queue_food_research(tech)

func show_defense_goal(city: Dictionary, stock_line: String) -> void:
	var tower:=find_building(city,["watchtower","stonetower","keep","gatehouse"])
	if not tower.is_empty():
		if operational(tower):
			set_panel("Man the watchtower","Choose a defence priority in the town overview to send workers to guard duty.",stock_line)
			set_buttons("Town overview",hud.open_city_overview,"Troops",hud.open_card.bind("armies"))
		else:
			set_panel("Prepare the defence",construction_status(tower),stock_line)
			set_buttons("Open the building site",inspect_job.bind(tower),"Town overview",hud.open_city_overview)
		return
	var research: Dictionary=host.game.research[0]
	if "fortifications" not in research.known and "masonry" not in research.known:
		set_panel("Defend the village","Research defences. A watchtower needs building material and a guard.",stock_line)
		set_buttons("Research defence",queue_defense_research,"Troops",hud.open_card.bind("armies"))
		return
	var type: String="watchtower" if int(host.game.ages[0])==0 else "stonetower"
	var issue: String=host.city_build_error(city,type)
	var quarry:=find_building(city,["quarry"])
	if not issue.is_empty() and not operational(quarry) and host.city_build_error(city,"quarry").is_empty():
		set_panel("Defend the village","A tower needs a quarry. Keep the army in the settlement until then.",stock_line)
		set_buttons("Build a quarry",start_build.bind("quarry"),"Troops",hud.open_card.bind("armies"))
		return
	set_panel("Defend the village","A manned tower keeps attackers away. Choose a spot near the town or an incoming road.",stock_line)
	set_buttons("Build a watchtower" if issue.is_empty() else "Open the build menu",start_build.bind(type) if issue.is_empty() else hud.open_card.bind("build"),"Troops",hud.open_card.bind("armies"))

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
	var description := "%s unlocks the %s building. Gatherers can bring berries until then." % [tech.name, name.to_lower()]
	var action_text := "Research hunting" if technology == "hunting" else "Research fishing"
	var action := queue_food_research.bind(technology)
	if research.active == technology:
		var target := maxf(1.0, Research.research_cost(host.game, tech))
		var percent := roundi(100.0 * clampf(float(research.progress.get(technology, 0.0)) / target, 0.0, 1.0))
		description = "%s unlocks the %s building. %d%% researched." % [tech.name, name.to_lower(), percent]
		action_text = "Continue exploring" if research.paused else "Gatherers"
		action = host.toggle_research_pause if research.paused else host.show_basic_labor
	elif technology in research.queue:
		description = "%s is in the research queue. Gatherers can bring berries until then." % tech.name
		action_text = "Open research"
		action = hud.open_research
	var wood_action := "Stock up on wood" if not lumber_ready else ""
	var collect := start_build.bind("lumber")
	if not lumber_ready:
		if lumber_shortfall>0.0:
			description += " %d more wood is still needed for the lumber camp." % ceili(lumber_shortfall)
			wood_action = "Open gatherers" if action_text!="Gatherers" else ""
			collect = host.show_basic_labor
		else:
			description += " The lumber camp can be finished in the meantime."
	set_panel("First food source", description, stock_line)
	set_buttons(action_text, action, wood_action, collect)

func queue_food_research(technology: String) -> void:
	var result := Research.queue_research(host.game, 0, technology)
	if result.has("error"):
		host.update_status(str(result.error))
		return
	host.refresh_research_options()
	host.update_research_status()
	host.update_status("Research topic: " + str(Research.DATA.data.techs[technology].name))

func construction_status(building: Dictionary) -> String:
	var name: String = Economy.DATA.data.buildings[building.type].name
	if building.get("disabled", false):
		return "%s. Construction is paused." % name
	var remaining := float(building.get("materialsRemaining", 0.0))
	if remaining > 0.0:
		return "%s. %.0f more units of material must be taken to the building site." % [name, remaining]
	var duration := float(building.get("buildTimeV1757", Economy.DATA.data.buildings[building.type].time)) * Economy.tempo_factor(host.game)
	return "%s. Construction is %d%% complete." % [name, roundi(clampf(float(building.get("progress", 0.0)) / maxf(1.0, duration), 0.0, 1.0) * 100.0)]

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
	if not host.offer_draft.is_empty():
		hud.construction.present(type,city,{},{},"")
		return
	var wall: bool = host.wall_drawing_active()
	var segments := maxi(1, int(host.wall_preview_segments))
	var preview_house: Dictionary=host.preview_site_cache.get("check",{}).get("house",{}) if type=="house" else {}
	var cost: Dictionary
	if wall:cost=host.wall_cost(type,segments)
	elif preview_house.has("quote"):
		# Same final price as place_city_building, including lot area and upper floors.
		cost=preview_house.quote.cost
	else:cost=host.placement_cost(city,type,int(preview_house.get("shape",-1)))
	var stock: Dictionary = city.economy.realms[city.team].resources
	var missing := BuildFeedback.shortage(stock, cost)
	host.refresh_preview_materials(missing.is_empty())
	var hint: String = host.building_preview_error
	if not missing.is_empty() and (hint.is_empty() or hint.begins_with("Missing:")):
		hint = "Not enough building materials."
	if hint.is_empty():
		if wall:
			hint = "Click for one section or drag a longer wall."
		elif type == "field":
			hint = "Drag the field area on the map."
		elif is_instance_valid(host.building_preview):
			var site:Dictionary=host.preview_site_cache.get("check",{})
			if site.has("streetConnected"):
				hint="The entrance is connected to a path." if site.streetConnected else "The entrance is clear. There is no worn path nearby yet."
			else:hint="Suitable spot. Click to build or press Esc to cancel."
		else:
			hint = "Choose a building spot on the map. Esc cancels."
	if wall:hint=tr("%d segments") % segments+" • "+hint
	if type=="house" and host.house_mode==0 and host.house_designer_id(type,city)=="house@2" and preview_house.has("shape"):
		hint=str(host.HouseSites.ROMAN_NAMES[int(preview_house.shape)+1])+" • "+hint
	var tracked:=str(city.get("trackedNeighbourhood",""))
	if Projects.PLANS.has(tracked) and is_instance_valid(host.building_preview) and host.building_preview_error.is_empty() and missing.is_empty():
		var at:=Vector2(host.building_preview.position.x,host.building_preview.position.z)
		var key: Array=[city.id,city.c,city.r,tracked,type,at]
		var now:=Time.get_ticks_msec()
		if key!=preview_project_key or now>=preview_tip_time:
			preview_project_key=key
			preview_tip_time=now+800
			preview_project_tip=Projects.placement_hint(tracked,type,at,Projects.survey(city.economy.buildings))
		if not preview_project_tip.is_empty():hint=preview_project_tip+" • "+hint
	hud.construction.present(type,city,cost,missing,hint)

func set_panel(heading: String, description: String, summary: String, close := true) -> void:
	if title.text != heading:
		title.text = heading
		var art: String={"project":"map","settlement":"castle","defense":"castle","migration":"map","uduoru":"bridge","food":"grain"}.get(menu_phase,"book")
		heading_icon.texture=ActionArt.texture("medallions/"+art)
	if explanation.text != description:explanation.text = description
	if stocks.text != summary:stocks.text = summary
	project_focus.visible = menu_phase=="project" and not project_anchor.is_empty()
	project_bar.visible = menu_phase=="project"
	dismiss.tooltip_text="Stop following this target" if menu_phase=="project" else "Hide the opening guide for this game"
	dismiss.accessibility_name=dismiss.tooltip_text
	dismiss.visible = close
	show()

const GUIDE_ART:={
	"Open the settler's map":"map","Confirm the town site":"settler","Open the building site":"build",
	"Build a home":"house","Open home construction":"house","Stock up on wood":"wood",
	"Gatherers":"workers","Open gatherers":"workers","Open the food building":"food","Secure food":"food",
	"Research hunting":"research","Town overview":"city","Troops":"army","Open trade":"trade",
	"Diplomacy":"relations","Prepare the defence":"wall","Research defence":"research",
	"Build a quarry":"stone","Build a watchtower":"tower","‹ Previous":"back","Next ›":"house"
}

func guide_art(label: String) -> String:
	if label=="Town plan":return "map"
	if label=="Open research":return "research"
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
