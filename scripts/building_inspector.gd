extends PanelContainer

const ActionArt=preload("res://scripts/ui_action_art.gd")
const MineGear=preload("res://scripts/mine_gear.gd")

const BuildFeedback = preload("res://scripts/build_feedback.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Research=preload("res://scripts/research_rules.gd")
const Topics=preload("res://scripts/research_catalog.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const BuildingOperations=preload("res://scripts/building_operations.gd")
const Fortifications=preload("res://scripts/fortifications.gd")
const Housing=preload("res://scripts/housing_rules.gd")
const Ui=preload("res://scripts/ui_theme.gd")
var host: Node
var title_label: Label
var caption: Label
var preview: TextureRect
var medallion: Control
var preview_path:=""
var home_preview:SubViewportContainer
var home_preview_id:Variant=null
var fort_choices:HBoxContainer
var fort_choice_key:Array=[]
var values: Dictionary={}
var topics_row:=HFlowContainer.new()
var topics_stamp:=""
var owner_options:Button
var sale_button:Button
var sale_note:Label
var sale_dialog:ConfirmationDialog
var sale_price:LineEdit
var sale_value:Label
var withdraw_sale:Button
var sale_context:Dictionary={}
var sale_house:Dictionary={}
var sale_tenant:=""
var recipe_row:HFlowContainer
var recipe_signature:Array=[]
var worker_limit: SpinBox
var worker_row: HBoxContainer
var toggle: Button
var rotate: Button
var remove: Button
var station_guard: Button
var release_guard: Button
var wood_upgrade: Button
var stone_upgrade: Button
var repair_wall: Button
var repair_all: Button
var show_opening: Button
var design_button: Button
var armour_button: Button
var tailor_button: Button
var notice_button:Button
var upgrade: Button
var restock_herd: Button
var slipway: HFlowContainer
const PortWorks=preload("res://scripts/port_operations.gd")
var fit_buttons:Dictionary={}
var harbor_panel:=preload("res://scripts/harbor_panel.gd").new()
const Growth=preload("res://scripts/harbor_growth.gd")
var harbor_buttons:Dictionary={}
var office:Button
const Waterfront=preload("res://scripts/waterfront.gd")
var harbor_tools:Dictionary={}
var pit_gear:HFlowContainer
var gear_buttons:Dictionary={}
var pier:Button
var hull_buttons:Dictionary={}
var refit_button:Button
var refit_dialog:ConfirmationDialog
var refit_choices:OptionButton
var refit_terms:Label
var refit_source:Dictionary={}
var confirm_remove: ConfirmationDialog
var refresh_clock:=0.0
var body: VBoxContainer

func _ready() -> void:
	visible=false;mouse_filter=Control.MOUSE_FILTER_STOP
	var panel:=StyleBoxEmpty.new()
	panel.content_margin_left=22;panel.content_margin_right=15;panel.content_margin_top=20;panel.content_margin_bottom=22
	add_theme_stylebox_override("panel",panel)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;add_child(scroll)
	var clear:=MarginContainer.new();clear.size_flags_horizontal=Control.SIZE_EXPAND_FILL;clear.add_theme_constant_override("margin_right",8);scroll.add_child(clear)
	body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);clear.add_child(body)
	var sans:Font=preload("res://scripts/ui_theme.gd").font();body.add_theme_font_override("font",sans)
	var bold:Font=preload("res://scripts/ui_theme.gd").bold()
	# The building's picture in its ring, the name beside it.
	var header:=HBoxContainer.new();header.add_theme_constant_override("separation",12);body.add_child(header)
	medallion=Ui.portrait(null,112);medallion.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;header.add_child(medallion)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;words.add_theme_constant_override("separation",3);header.add_child(words)
	title_label=Ui.heading("",21);title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_constant_override("line_spacing",-2)
	words.add_child(title_label)
	caption=Label.new();caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;caption.add_theme_font_size_override("font_size",14)
	caption.add_theme_color_override("font_color",Ui.TEXT_DIM);caption.add_theme_constant_override("line_spacing",1);words.add_child(caption)
	var close:=Ui.close_button(dismiss);close.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	close.tooltip_text="Close building info"
	close.accessibility_name=close.tooltip_text
	header.add_child(close)
	body.add_child(Ui.divider(12))
	notice_button=Button.new();notice_button.text=tr("Open the notice board");notice_button.visible=false
	notice_button.custom_minimum_size.y=34
	notice_button.pressed.connect(func():dismiss();host.game_hud.open_card("journal"))
	body.add_child(notice_button)
	preview=TextureRect.new();preview.custom_minimum_size.y=112;preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.add_child(preview)
	fort_choices=HBoxContainer.new();fort_choices.visible=false;fort_choices.add_theme_constant_override("separation",6);body.add_child(fort_choices)
	body.add_child(harbor_panel)
	harbor_panel.setup(self)
	body.add_child(topics_row)
	owner_options=Button.new();owner_options.toggle_mode=true;body.add_child(owner_options)
	ActionArt.decorate(owner_options,"medallions/deed",29)
	owner_options.toggled.connect(func(enabled):
		var b:Variant=selected()
		if b is Dictionary and int(host.game.cities[host.active_city_index].team)==0:b.ownerAuto=enabled;refresh())
	sale_button=Button.new();sale_button.pressed.connect(open_house_sale);body.add_child(sale_button)
	ActionArt.decorate(sale_button,"medallions/coins",29)
	sale_note=Label.new();sale_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(sale_note)
	sale_dialog=ConfirmationDialog.new();sale_dialog.title=tr("Offer this house to its tenants")
	sale_dialog.ok_button_text=tr("Make offer");sale_dialog.cancel_button_text=tr("Cancel")
	preload("res://scripts/ui_theme.gd").style_dialog(sale_dialog,"");add_child(sale_dialog)
	var sale_content:=VBoxContainer.new();sale_dialog.add_child(sale_content)
	var terms:=Label.new();terms.text=tr("Set a price in gold. The family buys the house when it can pay and the price is fair to it. Rent ends after the sale.")
	terms.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;terms.custom_minimum_size.x=310;sale_content.add_child(terms)
	sale_price=LineEdit.new();sale_price.placeholder_text=tr("Enter the asking price")
	sale_content.add_child(preload("res://scripts/ui_theme.gd").labelled(tr("Price in gold"),sale_price))
	sale_value=Label.new();sale_value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;sale_value.custom_minimum_size.x=310;sale_content.add_child(sale_value)
	withdraw_sale=sale_dialog.add_button(tr("Withdraw offer"),true,"withdraw")
	sale_dialog.custom_action.connect(func(action:String):
		if action=="withdraw" and is_same(selected(),sale_house):sale_house.erase("houseSaleOffer");sale_dialog.hide();refresh())
	sale_dialog.confirmed.connect(confirm_house_sale)
	recipe_row=HFlowContainer.new();body.add_child(recipe_row)
	var list:=VBoxContainer.new();list.add_theme_constant_override("separation",0);body.add_child(list)
	for pair in [["status","Condition"],["hp","State of repair"],["ring","Wall ring"],["watch","Watch"],["workers","Workers"],["efficiency","Labour in use"],["design_points","Building · yard · furnishings"],["production","Base output / work cycle"],["input","Resources used / cycle"],["cost","Building cost"],["science_base","Town base research"],["science_institutions","Places of learning"],["science_bonus","Discovery bonus"],["science_total","Town research total"],["technology","Discovery"],["progress","Under construction"],["remaining","Material to bring to the site"],["research_activity","Research activity"]]:
		var item:=PanelContainer.new();var line:=StyleBoxFlat.new();line.bg_color=Color.TRANSPARENT;line.border_color=Color(0.84,0.74,0.50,0.17);line.border_width_bottom=1;line.content_margin_top=5;line.content_margin_bottom=5
		item.add_theme_stylebox_override("panel",line);list.add_child(item)
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);item.add_child(row)
		var symbol: String={
			"status":"medallions/accept","hp":"medallions/castle","ring":"wall","watch":"tower","workers":"workers","efficiency":"medallions/tools",
			"design_points":"medallions/design","production":"medallions/grain","input":"wood","cost":"medallions/coins",
			"technology":"medallions/search","progress":"medallions/hammer","remaining":"stone"}.get(pair[0],"medallions/book")
		row.add_child(ActionArt.picture(symbol,Vector2(24,24)))
		var name:=Label.new();name.text=pair[1];name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;name.add_theme_font_size_override("font_size",15);name.add_theme_color_override("font_color",Ui.TEXT_DIM);row.add_child(name)
		var value:=Label.new();value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;value.add_theme_font_size_override("font_size",15);value.add_theme_font_override("font",bold);value.add_theme_color_override("font_color",Color("fff1c7"));row.add_child(value)
		values[pair[0]]={"row":item,"value":value}
	worker_row=HBoxContainer.new();body.add_child(worker_row)
	var worker_title:=Label.new();worker_title.text="Worker limit";worker_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;worker_row.add_child(worker_title)
	worker_limit=SpinBox.new();worker_limit.min_value=0;worker_limit.step=0.01;worker_limit.custom_arrow_step=0.25;worker_limit.custom_minimum_size.x=84
	worker_limit.value_changed.connect(change_workers);worker_row.add_child(worker_limit)
	var actions:=GridContainer.new();actions.columns=2;actions.add_theme_constant_override("h_separation",8);actions.add_theme_constant_override("v_separation",7);body.add_child(actions)
	design_button=Button.new();design_button.text="Design";design_button.pressed.connect(host.open_selected_house_designer);actions.add_child(design_button)
	tailor_button=Button.new();tailor_button.text="Design clothing";tailor_button.tooltip_text="Design the townsfolk's clothes (tailor's house)";tailor_button.pressed.connect(host.open_selected_tailor);actions.add_child(tailor_button)
	armour_button=Button.new()
	armour_button.text=tr("Equipment workshop")
	armour_button.pressed.connect(host.open_armourer)
	actions.add_child(armour_button)
	station_guard=Button.new();station_guard.text="Send to the wall";station_guard.pressed.connect(func():host.change_wall_garrison(false);refresh());actions.add_child(station_guard)
	release_guard=Button.new();release_guard.text="Call down from the wall";release_guard.pressed.connect(func():host.change_wall_garrison(true);refresh());actions.add_child(release_guard)
	wood_upgrade=Button.new();wood_upgrade.pressed.connect(func():host.upgrade_selected_wall("auto");refresh());actions.add_child(wood_upgrade)
	stone_upgrade=Button.new();stone_upgrade.pressed.connect(func():host.upgrade_selected_wall("stone");refresh());actions.add_child(stone_upgrade)
	repair_wall=Button.new();repair_wall.pressed.connect(func():host.repair_selected_wall();refresh());actions.add_child(repair_wall)
	repair_all=Button.new();repair_all.text="Repair all walls";repair_all.pressed.connect(func():host.repair_selected_wall(true);refresh());actions.add_child(repair_all)
	show_opening=Button.new();show_opening.text="Show the opening";show_opening.pressed.connect(func():host.show_next_wall_opening());actions.add_child(show_opening)
	hands_button=Button.new();hands_button.pressed.connect(hire_hands);actions.add_child(hands_button);ActionArt.decorate(hands_button,"medallions/coins",26)
	upgrade=Button.new();upgrade.pressed.connect(upgrade_house);actions.add_child(upgrade)
	restock_herd=Button.new();restock_herd.text="+2 livestock";restock_herd.tooltip_text="Restock the herd · 12 gold, 5 food"
	restock_herd.pressed.connect(func():
		var animal_farm: Variant=selected()
		if animal_farm is Dictionary:
			var restored: bool=preload("res://scripts/mythic_rules.gd").restock(host.current_build_context(),animal_farm)
			host.update_status("Herd restocked." if restored else "Needs 12 gold and 5 food; the herd must have room.");refresh())
	actions.add_child(restock_herd)
	slipway=HFlowContainer.new();body.add_child(slipway)
	for kind:String in NavalRules.SHIPS.data:
		var button:=Button.new()
		var ship:Dictionary=NavalRules.SHIPS.data[kind]
		button.text=tr(ship.name);button.tooltip_text=tr("Build")+" "+tr(ship.name).to_lower()+" · "+BuildFeedback.format(ship.cost)
		button.accessibility_name=button.tooltip_text
		ActionArt.decorate(button,"fleet/"+kind,38)
		button.pressed.connect(order_boat.bind(kind));slipway.add_child(button);hull_buttons[kind]=button
	office=Button.new()
	office.text=tr("Harbor office")
	office.tooltip_text=tr("Unload faster, collect duty and repair ships")+" · "+BuildFeedback.format(preload("res://scripts/port_operations.gd").OFFICE_COST)
	ActionArt.decorate(office,"fleet/office",34)
	office.pressed.connect(open_office)
	slipway.add_child(office)
	for key:String in PortWorks.FITTINGS:
		var part:Dictionary=PortWorks.FITTINGS[key]
		var item:=Button.new()
		item.text=tr(part.name)
		item.tooltip_text=tr(part.effect)+" · "+BuildFeedback.format(part.cost)
		ActionArt.decorate(item,"fleet/"+key,34)
		item.pressed.connect(fit_pier.bind(key))
		slipway.add_child(item)
		fit_buttons[key]=item
	for job:String in Growth.LABELS:
		var action:=Button.new()
		action.text=tr(Growth.LABELS[job])
		var cost:Dictionary=Economy.DATA.data.buildings.dock.cost if job=="expand" else Growth.COST[job]
		action.tooltip_text=BuildFeedback.format(cost)
		if job!="expand":action.tooltip_text+=" · %d s"%int(Growth.DURATION[job])
		if job=="channel":action.tooltip_text+=" · "+tr("Pilot markers reduce berthing time")
		if job=="basin":action.tooltip_text+=" · "+tr("Clear silt and gain 0.8 m of depth")
		if job=="fish":action.tooltip_text+=" · "+tr("Accept fishing boats and unload fish faster")
		if job=="navy":action.tooltip_text+=" · "+tr("50% faster staffed repairs")
		if job=="yard":action.tooltip_text+=" · "+tr("22% faster unloading")
		if job=="mole":action.tooltip_text+=" · "+tr("Less wave damage, more silt")
		ActionArt.decorate(action,"fleet/"+str({"channel":"beacon","basin":"quay","fish":"fishing_boat","navy":"warship","yard":"office","mole":"quay","repair":"slip","dredge":"hoist","expand":"quay"}[job]),32)
		action.pressed.connect(order_harbor_work.bind(job))
		slipway.add_child(action)
		harbor_buttons[job]=action
	pier=Button.new();pier.text="Boat jetty";pier.tooltip_text="Place a separate boat jetty at the waterline"
	ActionArt.decorate(pier,"tech/harbor_cranes",22)
	pier.pressed.connect(func():host.game_hud.dock_menu.choose_building_type("dock"));slipway.add_child(pier)
	for part:Array in [["quay","Draw a quay","Ships lie along a straight quay. Drag it along the water's edge."],["harborcrane","Set up a crane","Faster unloading for every berth within 15 m"],["breakwater","Draw a breakwater","Shelters the berths behind it from waves"],["lighthouse","Build a lighthouse","Watch six tiles of sea and mark the approach"]]:
		var tool_:=Button.new()
		tool_.text=tr(part[1]);tool_.tooltip_text=tr(part[2])+" · "+BuildFeedback.format(Economy.DATA.data.buildings[part[0]].cost)
		ActionArt.decorate(tool_,"fleet/"+str({"quay":"quay","harborcrane":"hoist","breakwater":"quay","lighthouse":"beacon"}[part[0]]),34)
		var kind:String=part[0]
		tool_.pressed.connect(func():host.game_hud.dock_menu.choose_building_type(kind))
		slipway.add_child(tool_)
		harbor_tools[kind]=tool_
	pit_gear=HFlowContainer.new();body.add_child(pit_gear)
	for part:String in MineGear.PARTS:
		var item:=Button.new()
		ActionArt.decorate(item,"fleet/pit_"+part,34)
		item.pressed.connect(fit_pit.bind(part))
		pit_gear.add_child(item)
		gear_buttons[part]=item
	rotate=Button.new();rotate.text="Rotate 90°";rotate.pressed.connect(rotate_building);actions.add_child(rotate)
	remove=Button.new();remove.text="Delete the building";remove.pressed.connect(request_removal);actions.add_child(remove)
	var staff:=Button.new();staff.text="Workers";staff.pressed.connect(func():host.show_basic_labor());actions.add_child(staff)
	toggle=Button.new();toggle.pressed.connect(toggle_building);actions.add_child(toggle)
	for pair in [[design_button,"medallions/design"],[armour_button,"guard"],[station_guard,"guard"],[release_guard,"back"],[wood_upgrade,"wood_wall"],[stone_upgrade,"wall"],[repair_wall,"medallions/hammer"],[repair_all,"medallions/hammer"],[show_opening,"medallions/search"],[upgrade,"house"],[restock_herd,"pasture"],[rotate,"medallions/rotate"],[remove,"medallions/close"],[staff,"workers"],[toggle,"pause"]]:
		var action: Button=pair[0]
		ActionArt.decorate(action,pair[1],20)
		action.custom_minimum_size=Vector2(100,43);action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		action.add_theme_font_size_override("font_size",14)
	refit_button=Button.new();refit_button.text="Rebuild";ActionArt.decorate(refit_button,"medallions/tools",26)
	refit_button.pressed.connect(open_refit);actions.add_child(refit_button)
	for action:Button in actions.get_children():
		action.size_flags_horizontal=Control.SIZE_EXPAND_FILL;action.custom_minimum_size=Vector2(120,42)
		action.clip_text=true;action.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;action.add_theme_font_size_override("font_size",15)
	Ui.make_danger(remove)
	# What can be done comes before the long list of figures.
	body.move_child(actions,list.get_index());body.move_child(worker_row,list.get_index())
	refit_dialog=ConfirmationDialog.new();refit_dialog.title="Rebuild the building";refit_dialog.ok_button_text="Start work";refit_dialog.cancel_button_text="Cancel"
	preload("res://scripts/ui_theme.gd").style_dialog(refit_dialog,"");add_child(refit_dialog)
	var choices:=VBoxContainer.new();choices.add_theme_constant_override("separation",12);refit_dialog.add_child(choices)
	refit_choices=OptionButton.new();choices.add_child(refit_choices);refit_choices.item_selected.connect(update_refit)
	refit_terms=Label.new();refit_terms.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;refit_terms.custom_minimum_size=Vector2(330,70);choices.add_child(refit_terms)
	refit_dialog.confirmed.connect(confirm_refit)
	confirm_remove=ConfirmationDialog.new();confirm_remove.title="Delete the building";confirm_remove.dialog_text="Delete this building? Spent materials are not returned."
	confirm_remove.ok_button_text="Delete";preload("res://scripts/ui_theme.gd").style_dialog(confirm_remove,"");confirm_remove.confirmed.connect(remove_building);add_child(confirm_remove)
	get_viewport().size_changed.connect(layout);layout()
	resized.connect(queue_redraw)

var sheet_style:=Ui.sheet()
func _draw() -> void:
	draw_style_box(sheet_style,Rect2(Vector2.ZERO,size))

const Hands=preload("res://scripts/extra_hands.gd")
var hands_button:Button
func layout() -> void:
	var viewport:=get_viewport_rect().size
	var scale: float=host.game_hud.ui_scale if host!=null and host.game_hud!=null else 1.0
	var width:=minf(430.0,maxf(180.0,viewport.x-28.0))
	var top:=76.0*scale;var content_height:=body.get_combined_minimum_size().y+46.0 if body!=null else 380.0
	# It ends above the corner of the chosen thing, which stays in reach.
	var room: float=(host.game_hud.selection_top(viewport) if host!=null and host.game_hud!=null else viewport.y-160.0)-top
	var height:=minf(content_height,minf(690.0,maxf(140.0,room)))
	position=Vector2(viewport.x-width-14.0,top);size=Vector2(width,height)

func selected() -> Variant:
	if host==null or not host.city_created or not host.detail_mode or not host.can_build_on_detail() or host.settler_mode:return null
	if host.active_city_index<0 or host.active_city_index>=host.game.cities.size():return null
	var buildings: Array=host.current_build_context().economy.buildings
	return buildings[host.selected_building_index] if host.selected_building_index>=0 and host.selected_building_index<buildings.size() else null

func show_selected() -> void:
	if selected()==null:return
	visible=true;refresh();layout();call_deferred("layout")

func dismiss() -> void:
	visible=false;host.selected_building_index=-1
	if host.wall_overlay()!=null:host.wall_overlay().clear()
	if host.selected_entity=="building":host.selected_entity="city"
	host.update_selected_building()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or host.menu_open or host.build_placement_mode or confirm_remove.visible or refit_dialog.visible or sale_dialog.visible:return
	if host.game_hud.research_screen.visible or host.game_hud.dock_menu.visible:return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		dismiss();get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:return
	if selected()==null:
		visible=false
		if host.detail_mode and host.wall_overlay()!=null and not host.build_placement_mode:host.wall_overlay().clear()
		return
	refresh_clock+=delta
	if refresh_clock>=0.5:refresh_clock=0;refresh()

func format_resources(resources: Dictionary) -> String:
	var parts:=PackedStringArray()
	for key in resources:
		if float(resources[key])>0:parts.append("%.0f %s" % [float(resources[key]),str(Economy.DATA.data.resource_names.get(key,key))])
	return " · ".join(parts) if not parts.is_empty() else "—"

func set_value(key: String,text: String,show:=true) -> void:
	# A line that has nothing to say is left out.
	values[key].row.visible=show and text!="—";values[key].value.text=text

func refresh_port_view()->void:
	if host.detail_mode and is_instance_valid(host.detail_root):
		host.detail_root.port_view.update(host.detail_root,host.current_build_context(),float(host.elapsed),int(host.game.ages[0]))

## What a section of the waterfront does at this moment.
func waterfront_note(ctx:Dictionary,b:Dictionary)->String:
	var near:=0;var best:=0.
	for other:Dictionary in ctx.economy.buildings:
		if not PortWorks.is_berth(other) or not PortWorks.active(other):continue
		best=maxf(best,float(other.get("shelter",0.)))
		if b.type=="harborcrane" and Waterfront.centre(other).distance_to(Waterfront.centre(b))<Waterfront.CRANE_REACH:near+=1
	match b.type:
		"quay":return tr("Ships unload alongside.") if b.get("berth",false) else tr("Part of a quay. A ship needs %d m of straight quay without jetties.")%ceili(Waterfront.berth_span(int(host.game.ages[int(b.get("team",0))])))
		"harborcrane":return tr("Lifts cargo at %d berths")%near if near>0 else tr("No berth within 15 m yet")
		"breakwater":return tr("Keeps up to %d%% of the waves from the berths")%roundi(100.*best) if best>0. else tr("No berth lies behind it yet")
	return tr("Watches six tiles of sea. Ships find every berth of this harbour faster.")

func order_harbor_work(job:String)->void:
	var dock:Variant=selected()
	if not dock is Dictionary or not PortWorks.is_berth(dock) or not PortWorks.active(dock):return
	if dock.type!="dock" and job not in ["dredge","repair"]:return
	var city:Dictionary=host.game.cities[host.active_city_index]
	var ctx:Dictionary=host.current_build_context()
	if city.team!=0 or ctx.team!=0 or not ctx.economy.buildings.has(dock) or int(host.game.ages[0])<1:return
	var success:=false
	if job in ["navy","basin"] and host.game.ages[0]<2:return
	if job=="expand":success=host.expand_harbor(city,ctx,dock)
	else:success=Growth.start(city,dock,job,host.breakwater_side(ctx,dock) if job=="mole" else 0,ctx)
	if success:
		refresh_port_view()
		host.update_resources_status()
		host.update_status(tr(Growth.LABELS[job]))
		refresh()
	else:host.update_status(tr("Check materials, shoreline clearance and access."))

func fit_pier(key:String)->void:
	var dock:Variant=selected()
	if not dock is Dictionary or host.detail_inspection and host.detail_district.is_empty():return
	var city:Dictionary=host.game.cities[host.active_city_index]
	if int(city.team)!=0 or host.current_build_context().team!=0:return
	if PortWorks.fit(city,dock,key,int(host.game.ages[0])):
		refresh_port_view()
		host.update_status(tr(PortWorks.FITTINGS[key].effect))
		host.update_resources_status()
		refresh()
	else:host.update_status(tr("Check materials, era and dock status."))

func fit_pit(part:String)->void:
	var pit:Variant=selected()
	if not pit is Dictionary or host.detail_inspection and host.detail_district.is_empty():return
	var city:Dictionary=host.game.cities[host.active_city_index]
	if int(city.team)!=0 or host.current_build_context().team!=0:return
	if MineGear.fit(city,pit,part,int(host.game.ages[0]),host.game.research[0].known):
		host.update_status(tr("%s is ready. This mine works %d%% faster.")%[tr(MineGear.title(pit.type,part)),roundi(100.*float(MineGear.PARTS[part].bonus))])
		host.update_resources_status()
		refresh()
	else:host.update_status(tr("Not enough materials")+" · "+BuildFeedback.format(MineGear.PARTS[part].cost))

func open_office()->void:
	var dock:Variant=selected()
	if not dock is Dictionary or host.detail_inspection and host.detail_district.is_empty():return
	var city:Dictionary=host.game.cities[host.active_city_index]
	if int(city.team)!=0 or host.current_build_context().team!=0:return
	if preload("res://scripts/port_operations.gd").upgrade(city,dock):
		refresh_port_view()
		host.update_status(tr("Office ready. Assign dock workers to unload and repair."))
		host.update_resources_status()
		refresh()
	else:host.update_status(tr("Check office materials and dock status."))

func order_boat(kind:String)->void:
	var b:Variant=selected()
	if not b is Dictionary or host.detail_inspection and host.detail_district.is_empty():return
	var ctx:Dictionary=host.current_build_context()
	if int(ctx.team)!=0:return
	var slip:={"c":ctx.c,"r":ctx.r,"x":b.x,"z":b.z}
	var city:Dictionary=host.game.cities[host.active_city_index]
	var result:=NavalRules.queue_ship(host.game,city,kind,"standard",host.grid,host.ensure_sea_distances(),slip)
	host.update_status(str(result.error) if result.has("error") else tr("Added to the shipyard queue · %s")%NavalRules.vessel_title(kind,NavalRules.fleet_era(host.game,int(city.team))))
	host.update_resources_status();host.refresh_training_status();refresh()

func refresh_recipe(definition:Dictionary,stock:Dictionary)->void:
	var inputs:Dictionary=definition.get("input",{})
	var out:=str(definition.get("out",""))
	var missing:Array=[]
	for key:String in inputs:
		if float(stock.get(key,0))<float(inputs[key]):missing.append(key)
	var signature:=[inputs,out,definition.get("rate",0),missing]
	if recipe_signature==signature:return
	recipe_signature=signature
	for child in recipe_row.get_children():recipe_row.remove_child(child);child.queue_free()
	recipe_row.visible=not out.is_empty() or not inputs.is_empty()
	for key:String in inputs:recipe_good(key,float(inputs[key]),key in missing)
	if not out.is_empty():
		if not inputs.is_empty():
			var arrow:=ActionArt.picture("back",Vector2(26,26));arrow.texture=Ui.Gilt.kit("round_next");arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER;recipe_row.add_child(arrow)
		recipe_good(out,float(definition.get("rate",0)),false)

func recipe_good(key:String,amount:float,missing:bool)->void:
	var chip:=Button.new()
	var label:=str(Economy.DATA.data.resource_names.get(key,key))
	chip.icon=preload("res://scripts/stores_view.gd").icon_for(key)
	chip.expand_icon=true
	chip.add_theme_constant_override("icon_max_width",26);chip.add_theme_constant_override("h_separation",6)
	for state:String in ["normal","hover","pressed"]:chip.add_theme_stylebox_override(state,Ui.card("warn" if missing else "lit" if state!="normal" else "normal",8,3))
	chip.add_theme_font_override("font",Ui.bold())
	chip.custom_minimum_size=Vector2(82,36)
	chip.text=String.num(amount,2) if chip.icon!=null else label+" "+String.num(amount,2)
	chip.tooltip_text=label+(" · too little in stock for one cycle" if missing else "")
	chip.accessibility_name=chip.tooltip_text+" "+String.num(amount,2)
	if missing:chip.add_theme_color_override("font_color",Color("ffb796"))
	chip.pressed.connect(func():host.update_status(chip.tooltip_text,false))
	recipe_row.add_child(chip)

func open_topic(id:String)->void:
	host.game_hud.open_research()
	host.game_hud.research_screen.select_technology(id)

func refresh_topics(kind:String,team:int)->void:
	var ids:=Topics.for_building(kind)
	topics_row.visible=team==0 and not ids.is_empty()
	if not topics_row.visible:return
	var r:Dictionary=host.game.research[team]
	var stamp:=kind+TranslationServer.get_locale()
	var complete:=0
	for id:String in ids:
		if id in r.known:complete+=1
		stamp+="g" if id in r.known else "y" if id==r.active or id in r.queue else "b"
	if stamp==topics_stamp:return
	topics_stamp=stamp
	for item:Node in topics_row.get_children():
		topics_row.remove_child(item)
		item.queue_free()
	var label:=Label.new()
	label.text=tr("Research · %d/%d")%[complete,ids.size()]
	label.add_theme_font_size_override("font_size",14)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y=41
	topics_row.add_child(label)
	for id:String in ids:
		var b:=Button.new()
		b.icon=ActionArt.coin(Topics.art(id))
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon=true
		b.custom_minimum_size=Vector2(44,44)
		var sought:bool=id==r.active or id in r.queue
		for state:String in ["normal","hover","pressed"]:
			var frame:=Ui.Gilt.make("medal_on" if sought else "medal_hover",32.,3.,1,1) if sought or state!="normal" else StyleBoxEmpty.new()
			b.add_theme_stylebox_override(state,frame)
		if id not in r.known and not sought:
			b.add_theme_color_override("icon_normal_color",Color(.52,.55,.6))
		b.tooltip_text=Topics.title(id)+" · "+(tr("Completed") if id in r.known else tr("Current research") if id==r.active else tr("Queued") if id in r.queue else tr("Technology tree"))
		b.accessibility_name=b.tooltip_text
		b.pressed.connect(open_topic.bind(id))
		topics_row.add_child(b)

## Day labourers for gold: the work goes three times as fast once the materials are there.
func hire_hands()->void:
	var b:Variant=selected()
	if not b is Dictionary:return
	var made:=Hands.hire(host.game,host.game.cities[host.active_city_index],b)
	host.update_status(str(made.error) if made.has("error") else tr("Extra hands hired for %d gold.")%int(made.paid))
	refresh()

func refresh() -> void:
	var b: Variant=selected()
	if not b is Dictionary:return
	var city: Dictionary=host.current_build_context()
	var owning_city:Dictionary=host.game.cities[host.active_city_index]
	hands_button.visible=int(owning_city.team)==0 and not b.get("ready",false) and not b.get("virtual",false)
	if hands_button.visible:
		var paid:bool=b.get("extraHands",false)
		var cost:=Hands.price(host.game,0,b)
		hands_button.text=tr("Extra hands at work") if paid else tr("Hire extra hands · %d gold")%cost
		hands_button.disabled=paid or float(owning_city.economy.realms[0].resources.get("gold",0))<cost
		hands_button.tooltip_text=tr("Paid labourers build three times as fast. They start when the materials are on the site.")
	refresh_topics(b.type,int(owning_city.team))
	var sale:Dictionary=b.get("houseSaleOffer",{})
	sale_button.visible=Housing.rental(owning_city,b) and not str(b.get("ownerFamily","")).is_empty()
	sale_button.text=tr("Offer house for sale") if sale.is_empty() else tr("Manage sale offer")
	sale_note.visible=sale_button.visible and not sale.is_empty()
	if sale_note.visible:
		sale_note.text=tr("Offered to the tenant for %s gold")%String.num(float(sale.price),2)
		match str(sale.get("status","")):
			"too_high":sale_note.text+="\n"+tr("The family finds the price too high. It would pay up to %s gold.")%String.num(Housing.highest_offer(float(b.get("houseValueV1",0.))),1)
			"saving":sale_note.text+="\n"+tr("The family is saving for it.")
	var definition: Dictionary=Economy.DATA.data.buildings.get(b.type,{})
	var era:=maxi(int(host.game.ages[city.team]),int(host.CityRules.DATA.data.age.get(b.type,0)))
	preload("res://scripts/city_properties.gd").ensure_fittings(b,int(host.game.ages[city.team]))
	var era_name: String=Economy.DATA.data.ages[clampi(era,0,Economy.DATA.data.ages.size()-1)].name
	var kind_line:=PackedStringArray()
	title_label.text=Research.translated(definition.get("name",b.type))
	if host.FortProfile.small_timber(b):title_label.text=tr("Small timber rampart")
	if host.FortProfile.small_tower(b):title_label.text=tr("Small wooden watchtower")
	# The portrait shows its kind in the age in which this very building was raised.
	var art:=preload("res://scripts/house_period_styles.gd").card_of(b,era)
	if art.is_empty():art="res://assets/ui/ui-art-v263_bld_%s.webp"%str(b.type)
	if b.has("tenure"):
		kind_line.append(tr("Ruler's rental space") if b.tenure=="rented" else tr("Family property"))
	var show_plan:bool=b.type=="house" and not b.get("houseDesignV354",{}).is_empty()
	if show_plan:
		var plan:Dictionary=b.houseDesignV354
		var mode:int=int(b.get("housePlanMode",-1))
		var shape:int=int(plan.get("siteShape",-1))
		var names:Array=host.HouseSites.ROMAN_NAMES if plan.get("id")=="house@2" else host.HouseSites.MODES
		if mode==host.HouseSites.MANUAL:kind_line.append(tr("Build it yourself"))
		elif shape in [0,1,2]:kind_line.append((tr("Automatic")+" · " if mode==0 else "")+tr(str(names[shape+1])))
		if home_preview==null:
			home_preview=preload("res://scripts/house_plan_preview.gd").new()
			home_preview.custom_minimum_size.y=136
			body.add_child(home_preview);body.move_child(home_preview,preview.get_index()+1)
			home_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;home_preview.set_process(false)
		home_preview.show()
		var signature:=hash(plan)
		if signature!=home_preview_id or not preview.get_meta("showing_house",false):
			home_preview_id=signature
			home_preview.show_design(plan)
			# Closer and lower than in the workshop: the house fills the strip.
			home_preview.pitch=.50;home_preview.distance=home_preview.initial_distance*.60;home_preview.update_camera()
			home_preview.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	elif home_preview!=null:home_preview.hide()
	preview.set_meta("showing_house",show_plan)
	if art+str(b.type)!=preview_path:
		preview_path=art+str(b.type)
		var drawn:Texture2D=load(art) if "period_portraits" in art else Topics.Portraits.get_image(str(b.type))
		if drawn==null and ResourceLoader.exists(art):drawn=load(art)
		var face:TextureRect=medallion.get_node("Painting")
		face.texture=Ui.square(drawn);face.material=Ui.round_material(face.texture) if drawn!=null else null
	preview.visible=false
	refresh_fort_choices(b,era)
	var educational: bool=b.type in Research.EDUCATION
	var description: String="Separate field · %s × %s units" % [b.get("width",16),b.get("depth",16)] if b.type=="field" else "Farmstead · "+str(b.get("farming",{}).get("tool","needs its own field")) if b.type=="farm" else "Livestock farm · livestock, meat and water needs" if b.type=="pasture" else "Production building" if not str(definition.get("out","")).is_empty() else Research.education_label(b.type) if educational else "Home · %d places for residents%s" % [int(Economy.house_capacity(b))," · upgraded" if b.get("houseUpgradeLevelV218",0) else ""] if b.type=="house" else "Town hall" if b.type=="hall" else "Town building"
	kind_line.append(era_name);kind_line.append(str(city.name))
	caption.text=" · ".join(kind_line);caption.tooltip_text=description
	var occupied_plan:Dictionary=b.get("houseDesignV354",{})
	var regional:Dictionary=occupied_plan.get("regionalArchitectureV1",{})
	var wall_label:=""
	if not regional.is_empty():
		var wall_key:=str(regional.get("wallGood",""))
		var wall_name:=str({"wood":"Timber","plank":"Boards","stone":"Stone","clay":"Clay"}.get(wall_key,""))
		if not wall_name.is_empty():
			wall_label=TranslationServer.translate(wall_name)
			caption.tooltip_text+=" · "+TranslationServer.translate("Wall material: %s")%wall_label
	if b.type=="house" and int(b.get("housingUnitsV1",1))>1 and b.get("houseDesignV354",{}).get("upper") is Dictionary:
		caption.text+=" · "+TranslationServer.translate("Dwellings")+": "+str(int(b.housingUnitsV1))
	var use:=preload("res://scripts/great_works.gd").note(str(b.type))
	if not use.is_empty():caption.text+="\n"+use
	if b.type=="well":caption.text+="\n"+tr("Serves 30 residents.")
	if b.type in host.FortProfile.TYPES:caption.text=host.FortProfile.ERA_NAMES[era]+" · "+host.FortProfile.finishes(b,era)[posmod(int(b.get("fortificationFinish",0)),3)]
	if b.type=="palisade":caption.text=host.FortProfile.timber_tier_label(int(b.get("woodFortTierV1757",1)))+" timber rampart · "+host.FortProfile.finishes(b,era)[posmod(int(b.get("fortificationFinish",0)),3)]
	var points:Array=b.get("designPoints",[])
	var rated:=int(b.get("designQuality",0))>0 and points.size()==3
	set_value("design_points","%d/3 · %d/2 · %d/5"%points if rated else "",rated)
	if rated:
		caption.text+=" · Building rating %d/10"%int(b.designQuality)
		caption.tooltip_text+=" · Building and entrance %d/3, yard %d/2, furnishings %d/5."%points
	owner_options.visible=b.has("ownerFamily")
	owner_options.disabled=int(city.team)!=0
	if owner_options.visible:
		var parent:Dictionary=host.game.cities[host.active_city_index]
		var wallet:Dictionary=parent.get("familyAccounts",{}).get(str(b.ownerFamily),{})
		caption.text+="\n%s %s · family assets %.1f"%["Tenant" if b.get("tenure","")=="rented" else "Owner",b.ownerName,float(wallet.get("gold",0))]
		if occupied_plan.has("lotArea"):
			var materials:=str(occupied_plan.get("familyFinish","Local material")).split(" · ")
			for i in materials.size():materials[i]=tr(materials[i])
			var finish:=" · ".join(materials)
			if not wall_label.is_empty() and not occupied_plan.has("luxuryInlay"):
				finish=wall_label
				if occupied_plan.get("yardEnclosureV1","")=="walled":finish+=" · "+TranslationServer.translate("Enclosed courtyard")
			caption.text+=" · plot %.0f m² · %s"%[occupied_plan.lotArea,finish]
			if float(wallet.get("housingDebt",0))>.01:caption.text+=" · housing loan %.1f"%wallet.housingDebt
			if wallet.has("materialOrder"):caption.text+=" · ordered "+str(host.Economy.DATA.data.resource_names.get(wallet.materialOrder,wallet.materialOrder))
		if b.type=="house" or b.type in preload("res://scripts/property_fittings.gd").REST:
			caption.text+=" · comforts %d/%d"%[int(b.get("fixtureComfort",0)),int(preload("res://scripts/property_fittings.gd").COMFORT_LEVELS)]
			if b.type=="house" and not b.get("hasSleepingPlace",true):caption.text+=" · no sleeping place"
		elif definition.has("out"):caption.text+=" · equipment effect ×%.2f"%float(b.get("fixtureOutput",1))
		owner_options.set_pressed_no_signal(b.get("ownerAuto",true))
		owner_options.text="The family furnishes it" if owner_options.button_pressed else "I furnish it myself"
		owner_options.tooltip_text="Let the family buy items with its own savings."
		var item:=preload("res://scripts/city_properties.gd").next_item(b,era)
		if not item.is_empty():
			var entry:Array=preload("res://data/house_editor_catalog.json").data.items.get(item,[item])
			owner_options.tooltip_text+="\nNext purchase · %s · %s"%[entry[0],BuildFeedback.format(preload("res://scripts/city_properties.gd").item_cost(item))]
	elif b.get("ready",false):
		caption.text+="\nOwner · town"
	var waterside:bool=b.type in Waterfront.TYPES
	var berth:=PortWorks.is_berth(b)
	slipway.visible=(b.type in ["fisher","harbor","dock"] or waterside) and int(city.team)==0 and b.get("ready",false)
	harbor_panel.visible=slipway.visible and berth
	if waterside and b.get("ready",false):caption.text+="\n"+waterfront_note(city,b)
	pit_gear.visible=b.type in MineGear.TYPES and int(city.team)==0 and b.get("ready",false)
	if pit_gear.visible:
		var fitted:=PackedStringArray()
		for part:String in gear_buttons:
			var item:Button=gear_buttons[part]
			item.visible=MineGear.open(b,part,int(host.game.ages[0]),host.game.research[0].known)
			item.text=tr(MineGear.title(b.type,part))
			item.tooltip_text=tr("%d%% faster work in this mine")%roundi(100.*float(MineGear.PARTS[part].bonus))+" · "+BuildFeedback.format(MineGear.PARTS[part].cost)
			if b.get("mineGear",{}).has(part):fitted.append(tr(MineGear.title(b.type,part)))
		if not fitted.is_empty():caption.text+="\n"+tr("Equipment: %s · work ×%.2f")%[", ".join(fitted),MineGear.bonus(b)]
	if harbor_panel.visible:harbor_panel.refresh(owning_city,city,b)
	if slipway.visible:
		pier.visible=b.type!="dock" and not waterside
		for kind:String in harbor_tools:
			var tech:String=Research.DATA.data.build_tech.get(kind,"")
			harbor_tools[kind].visible=(b.type=="dock" or waterside) and int(host.game.ages[0])>=int(host.CityRules.DATA.data.age.get(kind,9)) and (tech.is_empty() or tech in host.game.research[0].known) and not b.get("riverBankV276",false)
		var can_specialize:bool=b.get("cargoYard",false) and not b.has("specialty")
		var sea_lane:bool=b.has("approach") and b.get("harborOffice",false)
		var jobs:={"channel":sea_lane and not b.get("marked",false),
			"basin":sea_lane and int(host.game.ages[0])>=2 and b.get("cargoYard",false) and b.get("marked",false) and not b.get("basin",false),
			"fish":can_specialize,"navy":can_specialize and int(host.game.ages[0])>=2 and b.get("fittings",{}).has("slip"),"yard":b.get("harborOffice",false) and not b.get("cargoYard",false),
			"mole":b.get("cargoYard",false) and not b.has("moleSide") and not b.get("riverBankV276",false),
			"dredge":b.get("silt",0)>=.1,"repair":maxf(b.get("wear",0),b.get("scour",0))>=.1,"expand":true}
		for job:String in harbor_buttons:
			harbor_buttons[job].visible=(b.type=="dock" or (berth and job in ["dredge","repair"])) and int(host.game.ages[0])>=1 and jobs[job] and not b.has("portJob")
		office.visible=b.type=="dock" and not b.get("harborOffice",false)
		for key:String in fit_buttons:
			fit_buttons[key].visible=b.type=="dock" and b.get("harborOffice",false) and int(host.game.ages[0])>=int(PortWorks.FITTINGS[key].age) and not b.get("fittings",{}).has(key)
		if b.type=="dock":
			caption.text+="\n"+tr("Wear %d%% · Scour %d%%")%[roundi(100.*b.get("wear",0)),roundi(100.*b.get("scour",0))]
			if b.get("cargoYard",false):caption.text+=" · "+tr("Cargo yard")
			if b.has("specialty"):caption.text+=" · "+(tr("Fish landing") if b.specialty=="fish" else tr("Naval station"))
			if b.has("lastUtilization"):caption.text+="\n"+tr("Berth use over 5 min · %d%%")%roundi(100.*b.lastUtilization)
			if b.has("moleSide"):caption.text+=" · "+tr("Breakwater")
			caption.text+="\n"+tr("Ship repair %.2f HP/s")%PortWorks.repair_rate(b)
			if b.has("landedUnits"):
				caption.text+="\n"+tr("Landed %.1f units · %d calls")%[float(b.landedUnits),int(b.get("portCalls",0))]
			if float(b.get("unloadStart",0.))>float(host.game.time) and b.has("unloadId"):
				caption.text+=" · "+tr("Mooring")
			elif float(b.get("unloadUntil",0.))>float(host.game.time):
				caption.text+=" · "+tr("Unloading %s")%str(Economy.DATA.data.resource_names.get(b.get("unloadKind",""),tr("cargo")))
			for key:String in b.get("fittings",{}):
				if PortWorks.FITTINGS.has(key):caption.text+=" · "+tr(PortWorks.FITTINGS[key].name)
			if not b.get("harborOffice",false):caption.text+="\n"+tr("Bare dock · slow unloading")
		var known:bool="shipbuilding" in host.game.research[int(city.team)].known
		var fleet_age:=NavalRules.fleet_era(host.game,int(city.team))
		for kind:String in hull_buttons:
			var button:Button=hull_buttons[kind]
			button.text=NavalRules.vessel_title(kind,fleet_age)
			button.visible=b.type=="harbor" or (b.type=="fisher" and kind=="fishing_boat")
			button.disabled=not known or b.get("disabled",false)
			button.tooltip_text=(tr("Research shipbuilding") if not known else tr("Resume the building's work") if b.get("disabled",false) else tr("Build")+" · "+BuildFeedback.format(NavalRules.SHIPS.data[kind].cost))
			if kind=="ram_galley" and ("iron" not in host.game.research[int(city.team)].known or "navigation" not in host.game.research[int(city.team)].known):
				button.disabled=true
				button.tooltip_text=tr("Research iron and navigation.")
			elif kind=="dispatch":button.tooltip_text+=" · "+tr("Fast coastal survey vessel")
			button.accessibility_name=button.text+" · "+button.tooltip_text
		var parent:Dictionary=host.game.cities[host.active_city_index]
		for job:Dictionary in parent.get("training",[]):
			var site:Dictionary=job.get("harbor",{})
			if job.get("ship",false) and site.get("c",-1)==city.c and site.get("r",-1)==city.r and is_equal_approx(float(site.get("x",b.x)),float(b.x)) and is_equal_approx(float(site.get("z",b.z)),float(b.z)):
				caption.text+=" · "+NavalRules.vessel_title(job.kind,int(job.get("hullEra",fleet_age)))+" %d%%"%roundi(100.*float(job.progress)/maxf(1.0,float(job.total)));break
	restock_herd.visible=b.type=="pasture" and int(city.team)==0 and b.get("ready",false)
	if restock_herd.visible:
		caption.text+=" · Herd %d/6"%int(b.get("mythicHerd",6))
		restock_herd.disabled=int(b.get("mythicHerd",6))>=6
	var ready: bool=b.get("ready",false);var disabled: bool=b.get("disabled",false)
	refit_button.visible=ready and int(city.team)==0 and b.type in host.Refit.SOURCES
	design_button.visible=ready and int(city.team)==0 and not host.house_designer_id(str(b.get("shellType",b.type)),city).is_empty()
	tailor_button.visible=ready and int(city.team)==0 and str(b.type)=="tailor"
	armour_button.visible=ready and int(city.team)==0 and b.type=="armor_workshop"
	set_value("status",("Construction paused" if disabled else "Under construction") if not ready else "Paused" if disabled else str(b.get("tailorStatusV1",b.get("status","Finished")) if b.type=="tailor" and float(b.get("assigned",0))>0 else ("Waiting for workers" if b.type=="tailor" else b.get("status","Finished"))))
	if ready and not disabled and b.has("tenure") and b.has("expectedMargin"):
		var status:=tr("Closed until demand recovers") if b.get("shopClosed",false) else tr(str(b.get("status","Finished")))
		set_value("status",tr("%s · estimated margin %.2f gold per batch")%[status,b.expectedMargin])
	var hp:=maxf(0,float(b.get("hp",0)));var max_hp:=maxf(1200 if b.type=="hall" else 350,maxf(hp,float(b.get("maxHp",b.get("damageMaxHp",0)))))
	if b.type in host.FortProfile.TYPES:max_hp=BuildingOperations.full_health(b)
	set_value("hp","%.0f / %.0f HP" % [hp,max_hp])
	var required: float=definition.get("workers",0);var assigned: float=b.get("assigned",0)
	var limit: float=b.get("workerLimit",required if ready else 1.0)
	set_value("workers","%.2f / %.2f" % [assigned,limit])
	var default_efficiency:=1.0 if assigned>=limit or limit<=0 else assigned/limit
	set_value("efficiency","%d%%" % roundi(clampf(float(b.get("efficiency",default_efficiency))*100,0,100)))
	refresh_recipe(definition,city.economy.realms[city.team].resources)
	var out: String=definition.get("out","")
	set_value("production","%.0f %s" % [float(definition.get("rate",0)),str(Economy.DATA.data.resource_names.get(out,out))] if not out.is_empty() else definition.get("service","—"),not educational)
	set_value("input",format_resources(definition.get("input",{})));set_value("cost",format_resources(definition.get("cost",{})))
	if educational or Research.ResearchEffects.venues.has(b.type):
		var science:=Research.city_science(owning_city,host.game.research[owning_city.team].known)
		set_value("science_base","%.2f / min" % float(science.base));set_value("science_institutions","%d · ×%.2f" % [science.institutions,science.educationMultiplier])
		set_value("science_bonus","×%.2f" % float(science.discoveryMultiplier));set_value("science_total","%.2f / min" % float(science.total))
	else:
		for key in ["science_base","science_institutions","science_bonus","science_total"]:set_value(key,"",false)
	var technology: String=Research.DATA.data.build_tech.get(b.type,"")
	set_value("technology",Topics.title(technology),not technology.is_empty())
	set_value("research_activity","%d%%" % roundi(float(b.get("researchActivity",0))*100),not educational and b.has("researchActivity"))
	var duration:=float(b.get("buildTimeV1757",definition.get("time",0)))*Economy.tempo_factor(host.game)
	var wall_upgrade:Variant=b.get("wallUpgradeV184")
	var wall_active:bool=wall_upgrade is Dictionary
	var work_progress:float=float(wall_upgrade.get("progress",0))/maxf(1.0,float(wall_upgrade.get("total",1))) if wall_active else float(b.get("progress",0))/maxf(1.0,duration)
	var remaining:float=float(wall_upgrade.get("materialsRemaining",0)) if wall_active else float(b.get("materialsRemaining",0))
	set_value("progress","%d%%" % roundi(clampf(work_progress,0,1)*100),not ready or wall_active)
	set_value("remaining","%.0f" % remaining,(not ready or wall_active) and remaining>0)
	var needed: float=(required if b.type in Labor.IMPLEMENTED else 0.0) if ready else 1.0
	worker_row.visible=needed>0 and b.type!="hall"
	notice_button.visible=b.type=="hall" and ready and int(b.get("team",-1))==0
	worker_limit.set_block_signals(true);worker_limit.max_value=needed;worker_limit.set_value_no_signal(0 if disabled else clampf(limit,0,needed));worker_limit.set_block_signals(false)
	toggle.visible=b.type!="hall";toggle.text=("Resume work" if disabled else "Pause work") if ready else ("Resume building" if disabled else "Pause building")
	toggle.tooltip_text=toggle.text
	ActionArt.decorate(toggle,"play" if disabled else "pause",20)
	remove.visible=b.type!="hall";rotate.disabled=b.type in ["bridge","fisher","harbor","dock"]+Waterfront.TYPES
	remove.text = "Stop building" if not ready else "Demolish"
	var unused := BuildingOperations.unused_construction_materials(b)
	remove.tooltip_text = "Returned: " + BuildFeedback.format(unused) if not unused.is_empty() else ""
	var guards:=Fortifications.guards(host.game,city,b) if b.type in Fortifications.WALL_TYPES else []
	station_guard.visible=b.type in Fortifications.WALL_TYPES and ready and not disabled and int(city.team)==0
	release_guard.visible=station_guard.visible and not guards.is_empty()
	if station_guard.visible:
		station_guard.text="♟ On the wall (%d/%d)" % [guards.size(),int(Fortifications.CAPACITY.get(b.type,0))]
		caption.text+="\nSoldiers can be sent to the wall and called back."
	var wood_plan:Dictionary=host.wall_upgrade_options(city,b,"auto")
	wood_upgrade.visible=not wood_plan.has("error")
	if wood_upgrade.visible:wood_upgrade.text="Taller timber structure · "+format_resources(wood_plan.cost)
	var stone_plan:Dictionary=host.wall_upgrade_options(city,b,"stone")
	stone_upgrade.visible=b.type in ["palisade","woodgate","watchtower","stonewall"] and ready and not disabled and int(city.team)==0 and not b.has("wallUpgradeV184")
	stone_upgrade.disabled=stone_plan.has("error")
	stone_upgrade.tooltip_text=str(stone_plan.get("error",""))
	if stone_upgrade.visible:
		var action: String={"palisade":"Upgrade to stone wall","woodgate":"Build stone gatehouse","watchtower":"Upgrade to stone tower","stonewall":"Reinforce wall"}[b.type]
		stone_upgrade.text=tr(action)+" · "+(stone_upgrade.tooltip_text if stone_upgrade.disabled else format_resources(stone_plan.cost))
	refresh_defences(city,b,ready and not disabled)
	var upgrade_plan:=BuildingOperations.house_upgrade_preview(host.game,city,b)
	upgrade.visible=not upgrade_plan.has("error")
	if upgrade.visible:upgrade.text=str(upgrade_plan.get("label","Larger home"))+" · "+format_resources(upgrade_plan.cost)
	if visible:call_deferred("layout")

## Ring, watch and repairs of a fortification, with the marks on the ground beside it.
func refresh_defences(city:Dictionary,b:Dictionary,usable:bool)->void:
	var fort:bool=b.type in host.FortProfile.TYPES
	var overlay:Node3D=host.wall_overlay()
	set_value("ring","",false);set_value("watch","",false)
	for button:Button in [repair_wall,repair_all,show_opening]:button.visible=false
	if not fort and host.WallReport.reach(b.type)<=0.:
		if overlay!=null:overlay.clear()
		return
	var own:bool=int(city.team)==0
	var report:Dictionary=host.wall_report(city) if own else {"closed":city.get("civicWallClosedV2",false),"openings":[],"unfinished":0,"ruined":0,"damaged":0}
	var gaps:int=report.openings.size()
	var state:=tr("Closed around the town hall") if report.closed else tr("%d openings")%gaps if gaps>1 else tr("One opening") if gaps==1 else tr("Does not surround the town hall")
	if int(report.unfinished)>0:state+=" · "+tr("%d unfinished")%int(report.unfinished)
	if int(report.ruined)>0:state+=" · "+tr("%d fallen")%int(report.ruined)
	set_value("ring",state,fort)
	var reach:float=host.WallReport.reach(b.type)
	var manned:=usable and float(b.get("assigned",0))>=.75
	if reach>0.:set_value("watch",(tr("Manned · guards the road for %d m") if manned else tr("Needs a guard · would guard the road for %d m"))%int(reach))
	if overlay!=null:overlay.show_for(Vector2(b.x,b.z),reach,manned,report.openings if own else [])
	if not own:return
	show_opening.visible=gaps>0
	var plan:Dictionary=BuildingOperations.wall_repair_plan(host.game,city,b)
	repair_wall.visible=not plan.has("error")
	if repair_wall.visible:repair_wall.text=tr("Repair")+" · "+format_resources(plan.cost)
	repair_all.visible=int(report.damaged)>(1 if repair_wall.visible else 0)

func open_refit()->void:
	var source:Variant=selected()
	if source==null:return
	refit_source=source;refit_choices.clear()
	for type:String in host.Refit.USES:
		if type==source.type or not Economy.DATA.data.buildings.has(type):continue
		if host.Refit.Period.designer_id(type,host.DetailView.Period.campaign_age(host.game,int(host.current_build_context().team))).is_empty():continue
		refit_choices.add_item(Economy.DATA.data.buildings[type].name)
		refit_choices.set_item_metadata(refit_choices.item_count-1,type)
	if refit_choices.item_count==0:return
	var index:=0
	for i in refit_choices.item_count:
		if not host.refit_selected(refit_choices.get_item_metadata(i)).has("error"):index=i;break
	refit_choices.select(index);update_refit(index);refit_dialog.popup_centered(Vector2i(400,215))

func update_refit(index:int)->void:
	if not is_same(selected(),refit_source):refit_dialog.hide();return
	var quote:Dictionary=host.refit_selected(refit_choices.get_item_metadata(index))
	refit_dialog.get_ok_button().disabled=quote.has("error")
	if quote.has("error"):refit_terms.text=quote.error;return
	refit_terms.text=("%s\n%s · %d s" % ["The walls stay. The furnishings are replaced." if quote.reuse else "The new use needs a larger or different space. The building is rebuilt on the same plot.",format_resources(quote.cost),ceili(float(quote.site.buildTimeV1757)*Economy.tempo_factor(host.game))])

func confirm_refit()->void:
	if not is_same(selected(),refit_source):return
	var quote:Dictionary=host.refit_selected(refit_choices.get_item_metadata(refit_choices.selected),true)
	if quote.has("error"):host.update_status(quote.error)
	refresh()

func change_workers(value: float) -> void:
	host.change_selected_worker_limit(snappedf(value,0.25));refresh()

func toggle_building() -> void:
	host.toggle_selected_building();refresh()

func rotate_building() -> void:
	host.rotate_selected_building();refresh()

func upgrade_house() -> void:
	host.upgrade_selected_house();refresh()

func open_house_sale()->void:
	var b:Variant=selected()
	if not b is Dictionary or not sale_button.visible:return
	sale_house=b;sale_context=host.current_build_context();sale_tenant=str(b.get("ownerFamily",""))
	var offer:Dictionary=b.get("houseSaleOffer",{})
	sale_price.text="" if offer.is_empty() else String.num(float(offer.price),2)
	var value:=float(b.get("houseValueV1",Housing.house_value(b)))
	sale_value.text=tr("The house is worth about %s gold to the family. It pays at most %s gold and keeps %s gold for food.")%[String.num(value,1),String.num(Housing.highest_offer(value),1),String.num(Housing.BUYER_RESERVE,0)]
	withdraw_sale.visible=not offer.is_empty()
	sale_dialog.popup_centered()
	sale_price.grab_focus()

func confirm_house_sale()->void:
	if not is_same(selected(),sale_house) or str(sale_house.get("ownerFamily",""))!=sale_tenant:return
	var parent:Dictionary=host.game.cities[host.active_city_index]
	var price_text:=sale_price.text.strip_edges()
	if not price_text.is_valid_float():
		host.update_status(tr("Enter an asking price in gold."));return
	if Housing.offer_sale(parent,sale_context,sale_house,price_text.to_float()):
		host.update_status(tr("House offered to the current tenant."))
	else:host.update_status(tr("This house cannot be offered to its tenant right now."))
	refresh()

var pending_removal: Variant

func request_removal() -> void:
	var building: Variant = selected()
	if building == null:
		return
	pending_removal = building
	var name: String = Economy.DATA.data.buildings[building.type].name
	var ready: bool = building.get("ready", false)
	var refund := BuildingOperations.unused_construction_materials(building)
	confirm_remove.title = "Demolish the building" if ready else "Cancel construction"
	confirm_remove.ok_button_text = "Demolish" if ready else "Cancel construction"
	confirm_remove.dialog_text = ("Demolish %s?" if ready else "Cancel construction of “%s”?") % name
	if not refund.is_empty():
		confirm_remove.dialog_text += "\nReturned: " + BuildFeedback.format(refund) + "."
	confirm_remove.popup_centered()

func remove_building() -> void:
	if pending_removal != null and is_same(selected(), pending_removal):
		host.remove_selected_building()
		visible = false
	pending_removal = null


func refresh_fort_choices(building:Dictionary,era:int) -> void:
	fort_choices.visible=building.type in host.FortProfile.TYPES
	if not fort_choices.visible:return
	preview.visible=false
	var key:=[building.type,era,building.get("woodFortTierV1757",1),building.get("fortificationFinish",0),not building.get("houseDesignV354",{}).is_empty()]
	if key==fort_choice_key:return
	fort_choice_key=key
	for child in fort_choices.get_children():fort_choices.remove_child(child);child.queue_free()
	var finishes:Array=host.FortProfile.finishes(building,era)
	for i in 3:
		var choice:=Button.new();choice.custom_minimum_size=Vector2(102,88);choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		choice.tooltip_text=finishes[i]+" · same strength and price. Replaces this structure's earlier free design.";choice.toggle_mode=true;choice.button_pressed=i==int(key[3]) and not key[4];choice.disabled=not building.get("ready",false)
		choice.pressed.connect(func():host.set_fortification_finish(i);refresh());fort_choices.add_child(choice)
		var viewport:=SubViewport.new();viewport.size=Vector2i(190,148);viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;choice.add_child(viewport)
		var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("24302c");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("d4dce2");env.environment.ambient_light_energy=.7;viewport.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,-32,0);sun.light_energy=1.1;viewport.add_child(sun)
		var example:=building.duplicate();example.erase("houseDesignV354");example.fortificationFinish=i;example.palisadeSpanV167=7;example.fortificationEra=era
		var model:Node3D=host.FortModels.create(example,era);viewport.add_child(model)
		var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=8.5 if host.FortProfile.small_timber(building) else 10 if host.FortProfile.small_tower(building) else 17 if building.type in host.FortProfile.TOWERS else 11;camera.position=Vector3(12,9,16);viewport.add_child(camera);camera.look_at(Vector3(0,.8 if host.FortProfile.small_timber(building) else 2.6 if host.FortProfile.small_tower(building) else 3.8,0));camera.current=true
		var image:=TextureRect.new();image.texture=viewport.get_texture();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;choice.add_child(image);image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);image.offset_left=4;image.offset_top=4;image.offset_right=-4;image.offset_bottom=-4
