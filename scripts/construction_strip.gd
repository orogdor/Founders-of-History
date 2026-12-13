extends PanelContainer

# Non-modal controls for the existing placement state. Never reserve stock,
# create a building or publish an offer just because a button was selected.
const Art = preload("res://scripts/ui_action_art.gd")
const UI = preload("res://scripts/ui_theme.gd")
const Sites = preload("res://scripts/house_site_plans.gd")
const Feedback = preload("res://scripts/build_feedback.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Market = preload("res://scripts/land_market.gd")

var host: Node
var hud: Control
var kind: String
var layout_key: Array = []
var lower_hud_hidden := false
var price_key: Array = []
var hint: Label
var costs: HBoxContainer
var actions: HBoxContainer
var options: HBoxContainer
var order: Button
var narrow := false
var small := false

func _ready() -> void:
	hide()
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",UI.gilt(15,16,15))

func dismiss() -> void:
	if not visible and (not lower_hud_hidden or host.build_placement_mode):return
	hide()
	lower_hud_hidden=host.build_placement_mode
	hud.set_main_cards_visible(not hud.dock_menu.visible and not host.build_placement_mode)
	layout_key.clear()

func present(type: String, city: Dictionary, cost: Dictionary, missing: Dictionary, message: String) -> void:
	var dock: Control=hud.dock_menu
	var viewport:=get_viewport_rect().size
	var draft: Dictionary=host.offer_draft
	var plan: String=host.house_designer_id(type,city)
	var recipe:=Sites.recipe(city.economy.realms[city.team].resources) if type=="house" else -1
	var signature := [type,plan,host.house_mode,recipe,draft.is_empty(),draft.get("clipped",false),
		host.drawing_custom_plot(),viewport,dock.base_position,dock.base_dimensions]
	if layout_key!=signature:
		layout_key=signature
		kind=type
		lower_hud_hidden=true
		hud.set_main_cards_visible(false)
		rebuild(city,plan,recipe,viewport)
		show()
	var price := [cost,missing]
	if price!=price_key:
		price_key=price
		show_price(cost,missing)
	if host.drawing_custom_plot():
		message=tr("Mark corners on the map • %d selected") % host.custom_plot_vertices.size()
	elif not draft.is_empty():
		message=tr("Place the plot on the map • The family builds and pays taxes")
	if hint.text!=message:
		hint.text=message
		hint.tooltip_text=message

func rebuild(city: Dictionary, plan: String, recipe: int, viewport: Vector2) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	price_key.clear()
	var dock: Control=hud.dock_menu
	var width: float=dock.base_dimensions.x
	var bottom: float=dock.base_position.y+dock.base_dimensions.y
	if width<555 or viewport.x<720:
		width=viewport.x-12
		bottom=viewport.y-7
	narrow=width<710
	small=width<540 or viewport.y<480
	var height:=146.0 if small else clampf(viewport.y*.235,168,202)
	var content:=HBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	add_child(content)
	var title: String=Economy.DATA.data.buildings[kind].name
	if not narrow:
		var portrait: Button=dock.make_card(title,dock.building_art(kind,city),"",Callable(),false,Vector2((height-30)*.73,height-30))
		portrait.modulate=Color.WHITE
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		portrait.focus_mode=Control.FOCUS_NONE
		var label: Label=portrait.get_child(2)
		label.anchor_bottom=.94
		content.add_child(portrait)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	content.add_child(column)
	actions=HBoxContainer.new()
	actions.add_theme_constant_override("separation",3)
	actions.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(actions)
	var offer: bool=not host.offer_draft.is_empty()
	add_action("return",tr("Buildings"),dock.open_menu.bind("build"))
	var build:=add_action("hammer",tr("Build"),choose_mode.bind(false),not offer)
	build.tooltip_text=tr("Use your materials and collect rent and taxes.") if Market.eligible(kind) else tr("Use your own materials.")
	if Market.eligible(kind):
		var parcel:=add_action("parcel",tr("Offer plot"),choose_mode.bind(true),offer)
		parcel.tooltip_text=tr("The family builds at its own expense and pays taxes.")
	if not offer and not plan.is_empty():
		add_action("design",tr("Design"),host.open_type_house_designer.bind(kind,host.build_select.selected),kind=="house" and host.house_mode==Sites.MANUAL)
	if not host.drawing_custom_plot():
		add_action("rotate",tr("Rotate"),rotate)
	order=add_action("coins",tr("Order"),order_materials)
	order.hide()
	add_action("close",tr("Cancel"),host.cancel_build_placement)
	options=HBoxContainer.new()
	options.add_theme_constant_override("separation",4)
	options.custom_minimum_size.y=39 if small else 48
	column.add_child(options)
	if offer:plot_options()
	elif kind=="house":house_options(plan,recipe)
	else:options.hide()
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",10)
	column.add_child(line)
	if narrow:
		var name_label:=Label.new()
		name_label.text=title
		name_label.add_theme_font_override("font",hud.ui_bold)
		name_label.add_theme_font_size_override("font_size",13)
		name_label.add_theme_color_override("font_color",Color("ffde89"))
		line.add_child(name_label)
	costs=HBoxContainer.new()
	costs.add_theme_constant_override("separation",3)
	line.add_child(costs)
	hint=Label.new()
	hint.clip_text=true
	hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.add_theme_font_size_override("font_size",13 if narrow else 14)
	hint.add_theme_color_override("font_color",Color("e9d8b8"))
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(hint)
	size=Vector2(width,height)
	position=Vector2((viewport.x-width)*.5 if width!=dock.base_dimensions.x else dock.base_position.x,bottom-height)

func add_action(id: String, caption: String, action: Callable, selected:=false) -> Button:
	var button:=Art.medal(id,caption,action,selected)
	button.name=id
	button.add_theme_constant_override("icon_max_width",58)
	if small:
		button.add_theme_font_size_override("font_size",11)
		button.clip_text=true
		if get_viewport_rect().size.x<450:button.text=""
	actions.add_child(button)
	return button

func choose_mode(offer: bool) -> void:
	if offer==(not host.offer_draft.is_empty()):return
	reset_preview({"type":kind,"width":28.0,"depth":28.0,"clipped":false,"drawOutline":false} if offer else {})
	host.update_status(tr("Place the plot on the map • The family builds and pays taxes") if offer else tr("Use your materials and collect rent and taxes."))

func reset_preview(draft: Dictionary) -> void:
	host.cancel_build_placement()
	host.build_angle=null
	host.offer_draft=draft
	host.build_placement_mode=true

func rotate() -> void:
	var screen: Vector2=host.preview_cursor
	if screen==Vector2.ZERO:screen=get_viewport_rect().size*.5
	host.rotate_build_preview(screen,15)

func house_options(plan: String, recipe: int) -> void:
	var names:=Sites.ROMAN_NAMES if plan=="house@2" else Sites.MODES
	var automatic:=Art.medal("map",tr("Auto") if not small else "",choose_plan.bind(0),host.house_mode==0,false)
	automatic.accessibility_name=names[0]
	automatic.tooltip_text=names[0]
	options.add_child(automatic)
	for shape in 3:
		var button:=plan_button(names[shape+1],choose_plan.bind(shape+1),host.house_mode==shape+1)
		button.tooltip_text+=" • %.1f m²" % Sites.area(Array(Sites.footprint(shape,plan)))
		var preview:=Sites.CardPreview.new()
		preview.shape=shape
		preview.plan_id=plan
		preview.material_index=recipe
		preview.floor_polygons=Sites.preview_floors(plan,shape)
		preview.floor_outline=Sites.footprint(shape,plan)
		preview.yard=Sites.boundary(shape,plan)
		inset_picture(button,preview)

func plan_button(caption: String, action: Callable, selected: bool) -> Button:
	var button:=Button.new()
	button.text=caption if not small else ""
	button.accessibility_name=caption
	button.tooltip_text=caption
	button.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_font_size_override("font_size",13)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if selected:
		var active:=UI.box(Color("594728"),Color("ffdc83"),2,5)
		for state in ["normal","hover","pressed"]:
			button.add_theme_stylebox_override(state,active)
	button.pressed.connect(action)
	options.add_child(button)
	return button

func inset_picture(button: Button, picture: Control) -> void:
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not button.text.is_empty():picture.anchor_right=.49
	picture.offset_left=7
	picture.offset_right=-6
	picture.offset_top=5
	picture.offset_bottom=-5

func choose_plan(mode: int) -> void:
	host.house_mode=mode
	host.manual_house_ready=false
	reset_preview({})
	host.update_status(host.house_mode_name(host.current_build_context()))

class ParcelSketch extends Control:
	var clipped: bool
	func _draw() -> void:
		var points:=Market.polygon({"x":0,"z":0,"angle":0,"width":28,"depth":28,"clipped":clipped})
		for i in points.size():points[i]=size*(points[i]/32+Vector2(.5,.5))
		draw_colored_polygon(points,Color("688152"))
		points.append(points[0])
		draw_polyline(points,Color("ffdf91"),1.8,true)

func plot_options() -> void:
	var draft: Dictionary=host.offer_draft
	if host.drawing_custom_plot():
		options.add_child(Art.medal("return",tr("Undo"),undo_corner,false,false))
		options.add_child(Art.medal("accept",tr("List plot"),host.finish_custom_plot,false,false))
	else:
		add_dimension("width",tr("Width"))
		add_dimension("depth",tr("Depth"))
	for clipped in [false,true]:
		var caption:=tr("Cut corner") if clipped else tr("Rectangle")
		var button:=plan_button(caption,plot_shape.bind(clipped,false),not draft.drawOutline and clipped==draft.clipped)
		if narrow or hud.dock_menu.base_dimensions.x<870:button.text=""
		var picture:=ParcelSketch.new()
		picture.clipped=clipped
		inset_picture(button,picture)
	if kind=="house":
		var custom:=Art.medal("design",tr("Draw"),plot_shape.bind(false,true),draft.drawOutline,false)
		if small:custom.text=""
		options.add_child(custom)

func add_dimension(key: String, caption: String) -> void:
	var group:=HBoxContainer.new()
	group.add_theme_constant_override("separation",1)
	group.tooltip_text=caption
	options.add_child(group)
	var value:=Label.new()
	var prefix:="↔ " if key=="width" else "↕ "
	value.text=prefix+str(int(host.offer_draft[key]))+" m"
	value.add_theme_font_size_override("font_size",12 if small else 14)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for step in [-2,2]:
		if step>0:group.add_child(value)
		var adjust:=Button.new()
		adjust.text="−" if step<0 else "+"
		adjust.tooltip_text=caption+" "+adjust.text
		adjust.custom_minimum_size.x=29 if small else 38
		if small:adjust.add_theme_font_size_override("font_size",12)
		adjust.pressed.connect(func():
			var dimension:=clampi(int(host.offer_draft[key])+step,12,60)
			host.offer_draft[key]=dimension
			value.text=prefix+str(dimension)+" m"
			host.clear_building_preview())
		group.add_child(adjust)

func plot_shape(clipped: bool, custom: bool) -> void:
	if custom and host.drawing_custom_plot():return
	var draft: Dictionary=host.offer_draft.duplicate()
	draft.clipped=clipped
	draft.drawOutline=custom
	reset_preview(draft)
	if custom:host.update_status(tr("Click the plot corners. Enter to list the plot, Backspace to undo, Esc to cancel."))

func undo_corner() -> void:
	if not host.custom_plot_vertices.is_empty():
		host.custom_plot_vertices.resize(host.custom_plot_vertices.size()-1)
		host.draw_custom_plot()

# Show what can actually be paid, not just a red total. Deriving it from the
# shortage also respects alternate foods counted towards a meal requirement.
static func stock_caption(need: float, shortfall: float) -> String:
	var target:=str(ceili(need)) if is_equal_approx(need,roundf(need)) else "%.1f" % need
	if shortfall<=0.:return target
	var stock:=maxf(0.,need-shortfall)
	var shown:=str(floori(stock)) if is_equal_approx(stock,floorf(stock)) else "%.1f" % (floorf(stock*10.+.000001)/10.)
	return shown+"/"+target

func show_price(cost: Dictionary, missing: Dictionary) -> void:
	for child in costs.get_children():
		costs.remove_child(child)
		child.queue_free()
	order.visible=not missing.is_empty()
	order.tooltip_text=tr("Order missing materials") + " • " + Feedback.format(missing)
	order.accessibility_name=order.tooltip_text
	costs.tooltip_text=Feedback.cost_line(cost)
	for key in cost:
		costs.add_child(Art.picture(Art.good(key),Vector2(22,22)))
		var amount:=Label.new()
		amount.text=stock_caption(float(cost[key]),float(missing.get(key,0.)))
		if missing.has(key):
			amount.tooltip_text=tr("Available / required")+" · "+Feedback.format({key:missing[key]})+" "+tr("missing")
			amount.accessibility_name=amount.tooltip_text
			amount.mouse_filter=Control.MOUSE_FILTER_PASS
		amount.add_theme_font_size_override("font_size",11 if small and amount.text.length()>4 else 13)
		amount.add_theme_color_override("font_color",Color("ff8c69") if missing.has(key) else Color("ffdf98"))
		costs.add_child(amount)

func order_materials() -> void:
	if not host.offer_draft.is_empty() or price_key.is_empty():return
	var city: Dictionary=host.current_build_context()
	var cost: Dictionary=price_key[0]
	var missing:=Feedback.shortage(city.economy.realms[city.team].resources,cost)
	if missing.is_empty():return
	if not city.has("importRequests"):city.importRequests={}
	# Traders interpret the request as a target stock level, not a delivery count.
	for key in missing:
		city.importRequests[key]=maxf(city.importRequests.get(key,0),cost[key])
	host.update_status(tr("Materials requested. A trader needs an open route and a supplier."))
