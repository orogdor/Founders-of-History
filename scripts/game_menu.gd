extends Control

const MenuTheme=preload("res://scripts/ui_theme.gd")
const ActionArt=preload("res://scripts/ui_action_art.gd")

var host: Node
var hud: Control
var seed: LineEdit
var tempo: OptionButton
var difficulty: OptionButton
var world_type:OptionButton
var reveal_button: Button
var world_body: VBoxContainer
var saves_body: VBoxContainer
var menu_status: Label
var menu_scroll: ScrollContainer
var menu_pages: MarginContainer
var menu_card: PanelContainer
var menu_alignment: CenterContainer
var slots: VBoxContainer
var save_button: Button
var load_auto_button: Button
var export_button: Button
var export_dialog: FileDialog
var import_dialog: FileDialog
var options_body: VBoxContainer
var scale_select: OptionButton
var renderer_select: OptionButton
var renderer_apply: Button
var resumed_world := false
var continue_button: Button
var graphics_controls: Dictionary={}
var performance_layer: CanvasLayer
var performance_label: Label
var performance_clock:=0.0
## Real time and frame count since the overlay last updated.
var performance_time:=0.0
var performance_frames:=0
var performance_worst:=0.0
var update_label: Label
const RendererSettings := preload("res://scripts/renderer_settings.gd")
const ResidentMovement := preload("res://scripts/resident_movement.gd")
const SETTINGS_PATH := RendererSettings.SETTINGS_PATH
const Setup = preload("res://scripts/match_setup.gd")
var at_title := true
var heading: Label
var back_button: Button
var create_world_button: Button
var home: GridContainer
var uduoru_tile: Button
var new_tile: Button
var title_tile: Button
var exit_tile: Button
var quit_dialog: ConfirmationDialog
var background_art: TextureRect
var veil: TextureRect
var title_shade: Gradient
var size_choice: OptionButton
var opponents: OptionButton
var banners: Array[OptionButton] = []
var banner_rows: Array[Control] = []
var controls_body: VBoxContainer
var active_page: Control
var world_loading:=false
var world_progress: ProgressBar
var previous_page: Control
var previous_heading: String
var map_preview: TextureRect
var map_preview_status: Label
var preview_seed: String
var preview_thread: Thread
var preview_requested: Array=[]
var preview_running: Array=[]
var preview_completed: Array=[]
var preview_texture: Texture2D
var preview_due_at: int=0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP;visible=false
	var background:=TextureRect.new();background.texture=load("res://assets/ui/ui-art-v304_chronicle.webp")
	background.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
	background_art=background
	veil=TextureRect.new()
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(veil)
	title_shade=Gradient.new()
	title_shade.offsets=PackedFloat32Array([0.0,0.44,1.0])
	var gradient:=GradientTexture1D.new()
	gradient.width=512;gradient.gradient=title_shade;veil.texture=gradient
	menu_alignment=CenterContainer.new()
	menu_alignment.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(menu_alignment)
	menu_card=PanelContainer.new();menu_alignment.add_child(menu_card)
	var outer:=MenuTheme.gilt(22,0,0)
	menu_card.add_theme_stylebox_override("panel",outer)

	menu_pages=MarginContainer.new()
	menu_pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	menu_card.add_child(menu_pages)
	var page_layout:=VBoxContainer.new()
	page_layout.add_theme_constant_override("separation",13)
	menu_pages.add_child(page_layout)
	var page_header:=HBoxContainer.new()
	page_layout.add_child(page_header)
	heading=add_label(page_header,"Main menu",24,Color("f4dfae"))
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if hud.ui_bold!=null:heading.add_theme_font_override("font",preload("res://scripts/ui_theme.gd").title_font())
	back_button=add_button(page_header,"Back",show_home)
	back_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	ActionArt.decorate(back_button,"medallions/return",26)
	var divider:=HSeparator.new();page_layout.add_child(divider)
	var rule:=StyleBoxLine.new();rule.color=Color("77664a");rule.thickness=1
	divider.add_theme_stylebox_override("separator",rule)
	var scroll:=ScrollContainer.new()
	menu_scroll=scroll
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	page_layout.add_child(scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",10)
	scroll.add_child(content)
	world_progress=ProgressBar.new()
	world_progress.indeterminate=true
	world_progress.show_percentage=false
	world_progress.custom_minimum_size.y=7
	world_progress.hide()
	page_layout.add_child(world_progress)
	menu_status=add_label(page_layout,"",12,Color("d9c49a"))
	menu_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_status.hide()
	create_world_button=add_button(page_layout,"Create world",start_new,true)
	icon_for(create_world_button,"v306_play")
	create_world_button.hide()
	home=GridContainer.new();home.columns=1;home.add_theme_constant_override("h_separation",9);home.add_theme_constant_override("v_separation",7);content.add_child(home)
	continue_button=tile("Continue","v306_play",continue_game,true)
	new_tile=tile("New game","v263_cmd_explore",func():show_page(world_body,"New game"))
	uduoru_tile=tile(tr("Uduoru Pass · 25 min"),"v306_card_journal",host.start_uduoru,false,"tech/bridges")
	tile("Saves","v306_card_journal",func():refresh_slots();show_page(saves_body,"Saves"))
	tile("Settings","v306_settings",func():show_page(options_body,"Settings"))
	title_tile=tile("Main menu","v263_bld_hall",func():open_menu(true))
	quit_dialog=ConfirmationDialog.new()
	quit_dialog.title="Quit game"
	quit_dialog.dialog_text="Do you want to close the game?"
	quit_dialog.ok_button_text="Exit"
	quit_dialog.cancel_button_text="Back"
	quit_dialog.confirmed.connect(func():get_tree().quit())
	preload("res://scripts/ui_theme.gd").style_dialog(quit_dialog,"");add_child(quit_dialog)
	exit_tile=tile("Quit game","v303_action_stop",func():quit_dialog.popup_centered())
	world_body=VBoxContainer.new();world_body.add_theme_constant_override("separation",6);content.add_child(world_body);world_body.visible=false
	add_label(world_body,"World type",13,Color("d9e4d8"))
	world_type=OptionButton.new();world_type.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	world_type.fit_to_longest_item=false
	world_type.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for entry in [["Realistic world: plates and climate","tectonic"],["Random 2–4 continents","continents"],["Large continent with coasts","inland"]]:
		var picture: String={"tectonic":"tech/modern_cartography","continents":"tech/ocean_sailing","inland":"tech/regional_roads"}[entry[1]]
		ActionArt.add_choice(world_type,ActionArt.texture(picture),entry[0])
		world_type.set_item_metadata(world_type.item_count-1,entry[1])
	world_body.add_child(world_type)
	size_choice=choice(world_body,"Map size",["Small · 132 × 99","Medium · 176 × 132","Large · 220 × 165"],2)
	add_label(world_body,"World seed",13,Color("d9e4d8"))
	var seed_row:=HBoxContainer.new()
	world_body.add_child(seed_row)
	seed=LineEdit.new()
	seed.max_length=40
	seed.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed)
	add_button(seed_row,"Random",reroll_world_seed)
	add_map_preview()
	opponents=choice(world_body,"Computer opponents",["1","2","3","4","5"],2)
	for team in 6:
		var row:=HBoxContainer.new()
		world_body.add_child(row)
		banner_rows.append(row)
		var label:=add_label(row,("You" if team==0 else "Opponent %d" % team)+" · "+Setup.NATIONS[team],13,Color("e8decb"))
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var picker:=OptionButton.new()
		var color_names:=["Turquoise","Red","Purple","Gold","Blue","Green","Pink","Ivory"]
		for i in Setup.PALETTE.size():
			var swatch:=GradientTexture2D.new()
			swatch.width=24;swatch.height=16
			swatch.gradient=Gradient.new()
			swatch.gradient.colors=PackedColorArray([Color(Setup.PALETTE[i]),Color(Setup.PALETTE[i])])
			picker.add_icon_item(swatch,color_names[i])
		picker.select(team);row.add_child(picker);banners.append(picker)
		picker.item_selected.connect(change_banner.bind(team))
	opponents.item_selected.connect(func(_index):refresh_banners())
	refresh_banners()
	add_label(world_body,"Difficulty",13,Color("d9e4d8"))
	difficulty=OptionButton.new();difficulty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for entry in [["Basic","easy"],["Normal","normal"],["Hard","hard"]]:
		difficulty.add_item(entry[0]);difficulty.set_item_metadata(difficulty.item_count-1,entry[1])
	difficulty.select(1);world_body.add_child(difficulty)
	add_label(world_body,"Game pace",13,Color("d9e4d8"))
	tempo=OptionButton.new();tempo.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in host.tempo_select.item_count:
		tempo.add_item(host.tempo_select.get_item_text(i));tempo.set_item_metadata(i,host.tempo_select.get_item_metadata(i))
	tempo.select(host.tempo_select.selected);world_body.add_child(tempo)
	var note:=add_label(world_body,"You start with a settler and three workers. If possible, the previous save is backed up.",12,Color("adbfaf"));note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	options_body=VBoxContainer.new();content.add_child(options_body);options_body.visible=false
	add_graphics_option("volume","Volume",[["Muted",0],["25%",25],["50%",50],["75%",75],["100%",100]])
	add_label(options_body,"Interface size",13,Color("d9e4d8"))
	scale_select=OptionButton.new();scale_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for percent in [70,80,90,100,110,125,150]:
		scale_select.add_item(str(percent)+"%");scale_select.set_item_metadata(scale_select.item_count-1,percent)
		if absf(float(percent)/100.0-hud.user_ui_scale)<0.001:scale_select.select(scale_select.item_count-1)
	scale_select.item_selected.connect(change_ui_scale);options_body.add_child(scale_select)
	var compact:=CheckButton.new();compact.text="Compact picture menu";compact.button_pressed=hud.compact_hud
	compact.tooltip_text="A smaller picture dock leaves more room for the map. Turning it off restores the large menu cards."
	compact.toggled.connect(hud.set_compact_hud);options_body.add_child(compact)
	add_graphics_option("display","Display mode",[["Window","windowed"],["Fullscreen","fullscreen"],["Borderless fullscreen","borderless"]])
	if RendererSettings.available():
		add_renderer_options()
	add_graphics_option("resolution","Resolution scale",[["50%",50],["70%",70],["75%",75],["85%",85],["100%",100],["125%",125],["150%",150]])
	add_graphics_option("antialias","Anti-aliasing",[["Off",0],["MSAA 2×",2],["MSAA 4×",4]])
	add_graphics_option("fps","FPS limit",[["30 FPS",30],["60 FPS",60],["120 FPS",120],["Unlimited",0]])
	add_graphics_option("shadows","Shadows",[["High",2],["Medium",1],["Off",0]])
	graphics_controls.shadows.tooltip_text="Medium skips shadows of small objects and distant people and uses two shadow cascades. High draws every shadow."
	add_graphics_option("names","Soldier names",[["On",true],["Off",false]])
	add_graphics_option("daylight","Time of day",[["24 h cycle","dynamic"],["Noon","day"],["Evening","evening"],["Night","night"]])
	add_graphics_option("ambient","Ambient light brightness",[["Darker","low"],["Normal","normal"],["Brighter","bright"]])
	if host.SceneLight.rich():
		add_graphics_option("bounce",tr("Bounced light"),[[tr("High"),2],[tr("Medium"),1],[tr("Off"),0]])
		graphics_controls.bounce.tooltip_text=tr("Sunlit ground lights the shade from below. On High, walls and roofs also colour what is near them.")
		add_graphics_option("corners",tr("Corner shading"),[[tr("On"),true],[tr("Off"),false]])
		graphics_controls.corners.tooltip_text=tr("Corners, eaves and the ground under objects are darker.")
		add_graphics_option("shafts",tr("Light shafts"),[[tr("On"),true],[tr("Off"),false]])
		graphics_controls.shafts.tooltip_text=tr("Mist and damp forest air show the light that passes through them.")
		add_graphics_option("lamp_shadows",tr("Fire and lamp shadows"),[[tr("High"),2],[tr("Medium"),1],[tr("Off"),0]])
		graphics_controls.lamp_shadows.tooltip_text=tr("The nearest torches, lamps and fires cast shadows: eight on High, four on Medium.")
	if RendererSettings.on_vulkan():
		add_graphics_option("resident_routes",tr("Resident movement"),[[tr("Automatic"),"auto"],["Vulkan","vulkan"],["CPU","cpu"]])
		add_graphics_option("economy_compute",tr("Economy calculations"),[["Vulkan",true],["CPU",false]])
		graphics_controls.economy_compute.tooltip_text = tr("Calculate work shifts, harvest rates, household needs, forest regrowth, housing sites and trade links in batches.")
		graphics_controls.resident_routes.tooltip_text = tr("Automatic compares CPU and Vulkan travel times for each group size. Failed verification always falls back to CPU.")
	add_graphics_option("performance","Performance overlay",[["Off",false],["On",true]])
	if host.TerrainSurface.available():
		add_graphics_option("terrain3d", "Terrain rendering", [["Normal", false], ["Terrain3D (experimental)", true]])
		graphics_controls.terrain3d.tooltip_text = "Terrain3D prepares the terrain in the background and shows it when it is ready."
	create_performance_overlay()
	load_graphics_settings()
	controls_body=VBoxContainer.new();options_body.add_child(controls_body)
	add_label(controls_body,"Controls",17,Color("e4c384"))
	add_label(controls_body,"Space · pause     G · map view     F · focus",13,Color("d9e4d8"))
	reveal_button=add_button(controls_body,"",toggle_reveal)
	icon_for(reveal_button,"v263_cmd_map")
	var controls:=add_button(controls_body,"Game control panel",open_controls)
	icon_for(controls,"v306_settings")
	saves_body=VBoxContainer.new();content.add_child(saves_body);saves_body.visible=false
	save_button=add_button(saves_body,"Save game",save_game)
	load_auto_button=add_button(saves_body,"Load autosave",load_game)
	slots=VBoxContainer.new();saves_body.add_child(slots)
	export_button=add_button(saves_body,"Export save",open_export)
	add_button(saves_body,"Import save",open_import)
	export_dialog=FileDialog.new();export_dialog.access=FileDialog.ACCESS_FILESYSTEM
	export_dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE;export_dialog.add_filter("*.json ; JSON file")
	export_dialog.current_file="Founders-of-History.json";export_dialog.file_selected.connect(export_game);add_child(export_dialog)
	import_dialog=FileDialog.new();import_dialog.access=FileDialog.ACCESS_FILESYSTEM
	import_dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;import_dialog.add_filter("*.json ; JSON file")
	import_dialog.file_selected.connect(import_game);add_child(import_dialog)
	var updates: Node=get_node_or_null("/root/GameUpdates")
	if updates!=null:
		add_button(options_body,"Check for updates",updates.check)
		update_label=add_label(options_body,updates.status,12,Color("d9e4d8"));update_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		updates.status_changed.connect(func(value):update_label.text=value)
	var theme:=Theme.new();theme.default_font_size=16
	if hud.ui_font!=null:theme.default_font=hud.ui_font
	for type in ["Button","OptionButton"]:
		if hud.ui_bold!=null:theme.set_font("font",type,hud.ui_bold)
		for state in ["normal","hover","pressed"]:
			var tint:=Color(1.7,1.8,1.8) if state=="hover" else Color(1.2,1.25,1.3)
			var box:=MenuTheme.gilt(7,12,7,tint)
			theme.set_stylebox(state,type,box)
		var focus:=StyleBoxFlat.new();focus.draw_center=false;focus.border_color=Color("f0cf89")
		focus.set_border_width_all(2);focus.set_corner_radius_all(5)
		theme.set_stylebox("focus",type,focus)
		theme.set_color("font_color",type,Color("f4e3b7"));theme.set_color("font_hover_color",type,Color.WHITE)
	menu_pages.theme=theme
	get_viewport().size_changed.connect(layout_menu)
	layout_menu()

func layout_menu() -> void:
	var viewport:=get_viewport_rect().size
	var wide:=at_title and viewport.x>=960
	menu_alignment.anchor_left=0.52 if wide else 0.0
	var width:=minf(400.0 if at_title else 440.0,viewport.x-24.0)
	if wide:width=minf(width,viewport.x*0.48-36.0)
	var page_height:=584.0 if at_title else 310.0
	if active_page!=null:page_height=700.0
	if world_loading:page_height=170.0
	var height:=minf(viewport.y-28.0,page_height)
	menu_card.custom_minimum_size=Vector2(width,height);menu_card.size=menu_card.custom_minimum_size
	var edge:=28 if width>=350.0 else 16
	menu_pages.add_theme_constant_override("margin_left",edge)
	menu_pages.add_theme_constant_override("margin_right",edge)
	menu_pages.add_theme_constant_override("margin_top",34 if viewport.y>=560 else 18)
	menu_pages.add_theme_constant_override("margin_bottom",20 if viewport.y>=560 else 12)
	home.columns=1 if at_title or width<340 else 2
	var title:=at_title and active_page==null and not world_loading
	heading.add_theme_font_size_override("font_size",clampi(int(width/8.4),25,48) if title else 25)
	if title:heading.text="Founders\nof History"
	title_shade.colors=PackedColorArray([Color(0.025,0.045,0.060,0.04),Color(0.025,0.045,0.060,0.12),Color(0.025,0.045,0.060,0.78)]) if wide else PackedColorArray([Color(0.025,0.045,0.060,0.40),Color(0.025,0.045,0.060,0.42),Color(0.025,0.045,0.060,0.56)])

func add_label(parent: Node,text: String,font_size: int,color: Color) -> Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color);parent.add_child(label);return label

func add_button(parent: Node,text: String,action: Callable,primary:=false) -> Button:
	var button:=Button.new();button.text=text;button.custom_minimum_size.y=45;button.pressed.connect(action);parent.add_child(button)
	if text.begins_with("Save") or text.begins_with("Export"):
		ActionArt.decorate(button,"save",27)
	elif text.begins_with("Load") or text.begins_with("Import"):
		ActionArt.decorate(button,"load",27)
	elif text=="Random":ActionArt.decorate(button,"reroll",22)
	elif text=="Back":ActionArt.decorate(button,"back",20)
	if primary:
		var gold:=StyleBoxFlat.new();gold.bg_color=Color("d7b571");gold.border_color=Color("f7df9c");gold.set_border_width_all(1);gold.set_corner_radius_all(5)
		gold.content_margin_left=15;gold.content_margin_right=15
		gold.content_margin_top=8;gold.content_margin_bottom=8
		var gold_hover:=gold.duplicate();gold_hover.bg_color=Color("e6c789")
		button.add_theme_stylebox_override("normal",gold)
		for state in ["hover","pressed","hover_pressed"]:button.add_theme_stylebox_override(state,gold_hover)
		for state in ["font_color","font_hover_color","font_hover_pressed_color","font_pressed_color","font_focus_color"]:
			button.add_theme_color_override(state,Color("21180c"))
	return button

func icon_for(button: Button,key: String) -> void:
	button.icon=load("res://assets/ui/ui-art-"+key+".webp")
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",34)
	button.accessibility_name=button.text

# Fade an illustration into the free space at the end of each title action.
# Measure the caption so that translated text and the two-column pause menu fit.
class MenuPicture extends Control:
	var painting: Texture2D
	func _draw() -> void:
		var button:=get_parent() as Button
		var text_width:=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x
		var width:=minf(size.x*.53,size.x-text_width-66)
		if width<36:return
		var height:=size.y-10
		var origin:=Vector2(size.x-width-6,5)
		var dy:=minf(.5,height*.5*painting.get_width()/(width*painting.get_height()))
		var clear:=Color(1,1,1,0)
		var ink:=Color(1,1,1,.48 if button.disabled else 1.0)
		var corners:=PackedVector2Array([origin,origin+Vector2(width,0),origin+Vector2(width,height),origin+Vector2(0,height)])
		var uv:=PackedVector2Array([Vector2(0,.5-dy),Vector2(1,.5-dy),Vector2(1,.5+dy),Vector2(0,.5+dy)])
		draw_polygon(corners,PackedColorArray([clear,ink,ink,clear]),uv,painting)

func tile(caption: String,key: String,action: Callable,primary:=false,art: String="") -> Button:
	var button:=add_button(home,caption,action,primary)
	button.tooltip_text=caption
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size=Vector2(0,51)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("h_separation",13)
	var paintings:={"v306_play":"tech/settlement","v263_cmd_explore":"tech/modern_cartography",
		"v306_card_journal":"tech/writing","v306_settings":"tech/mechanics",
		"v263_bld_hall":"buildings/house","v303_action_stop":"tech/city_fortifications"}
	var emblem:={"v263_cmd_explore":"map","v306_card_journal":"book",
		"v263_bld_hall":"castle","v303_action_stop":"close"}
	if not art.is_empty():ActionArt.decorate(button,"medallions/bridge",36)
	elif emblem.has(key):ActionArt.decorate(button,"medallions/"+emblem[key],36)
	else:icon_for(button,key)
	var scene:=MenuPicture.new()
	scene.painting=ActionArt.texture(paintings[key] if art.is_empty() else art)
	scene.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return button

func choice(parent: Control,caption: String,items: Array,selected: int) -> OptionButton:
	add_label(parent,caption,13,Color("d9e4d8"))
	var button:=OptionButton.new()
	for item in items:button.add_item(item)
	button.select(selected);parent.add_child(button)
	return button

func change_banner(index: int,team: int) -> void:
	var previous:int=banners[team].get_meta("previous",team)
	if previous==index:return
	for other in banners.size():
		if other!=team and banners[other].selected==index:
			banners[other].select(previous)
			banners[other].set_meta("previous",previous)
			break
	banners[team].set_meta("previous",index)

func refresh_banners() -> void:
	for team in banner_rows.size():
		banner_rows[team].visible=team<=opponents.selected+1

func show_page(page: Control,title: String) -> void:
	active_page=page
	for item in [world_body,saves_body,options_body]:item.visible=item==page
	home.visible=page==null;back_button.visible=page!=null
	create_world_button.visible=page==world_body
	heading.text=title
	menu_scroll.scroll_vertical=0
	layout_menu()
	if page==world_body:
		if preview_seed.is_empty():preview_seed=str(randi()&0x7fffffff)
		if seed.text.strip_edges().is_empty():seed.text=preview_seed

func show_home() -> void:
	new_tile.visible=at_title
	uduoru_tile.visible=at_title
	exit_tile.visible=at_title
	title_tile.visible=not at_title
	controls_body.visible=not at_title
	background_art.visible=at_title
	continue_button.disabled=host.game.is_empty() and not host.has_autosave()
	show_page(null,"Main menu" if at_title else "Game paused")

func open_menu(title_screen:=false) -> void:
	if world_loading:return
	at_title=title_screen or host.game.is_empty()
	show_home()
	seed.text=host.seed_input.text;tempo.select(host.tempo_select.selected)
	for i in world_type.item_count:
		if world_type.get_item_metadata(i)==host.game.get("type","tectonic"):world_type.select(i);break
	for i in difficulty.item_count:
		if difficulty.get_item_metadata(i)==host.game.get("difficulty","normal"):difficulty.select(i);break
	show_status(("Turn %d" % (floori(float(host.game.get("time",0))/60.0)+1)) if not at_title else "")
	if at_title and get_tree().has_meta("renderer_notice"):
		show_status(str(get_tree().get_meta("renderer_notice")))
	update_reveal();hud.legacy_panel.visible=false;visible=true;host.menu_open=true

func _process(_delta: float) -> void:
	update_map_preview()
	if performance_label!=null and performance_label.visible:
		performance_clock+=_delta
		performance_time+=_delta;performance_frames+=1
		performance_worst=maxf(performance_worst,_delta)
		if performance_clock>=1.0:
			performance_clock=0.0
			performance_label.text=tr("FPS %d · slowest frame %d ms · draw calls %d · triangles %d") % [Engine.get_frames_per_second(),int(performance_worst*1000.0),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
			var viewport_rid:=get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(viewport_rid,true)
			performance_label.text+="\n"+tr("frame %.1f ms · game logic %.1f ms (slowest %.0f ms) · town people %.1f ms · rendering processor %.1f ms · graphics card %.1f ms") % [performance_time*1000.0/maxi(1,performance_frames),float(host.perf_game_usec)/1000.0,float(host.perf_game_worst_usec)/1000.0,float(host.perf_visual_usec)/1000.0,RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)+RenderingServer.get_frame_setup_time_cpu(),RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)]
			var movement = host.resident_simulation.movement
			performance_label.text += "\n" + tr("Resident routes · Vulkan %d · CPU %d") % [movement.gpu_walks, movement.cpu_walks]
			performance_label.text += tr(" · Economy Vulkan batches %d") % host.economy_compute.dispatches
			performance_worst=0.0
			host.perf_game_worst_usec=0.0
			performance_time=0.0;performance_frames=0
func show_world_loading(message: String) -> void:
	previous_page=active_page
	previous_heading=heading.text
	world_loading=true
	background_art.show()
	hud.legacy_panel.hide()
	show_page(null,message)
	home.hide()
	world_progress.show()
	show_status("")
	visible=true
	host.menu_open=true

func finish_world_loading() -> void:
	if not world_loading:return
	world_loading=false
	world_progress.hide()
	previous_page=null
	close_menu()

func world_load_failed(message: String) -> void:
	if world_loading:
		world_loading=false
		world_progress.hide()
		show_home()
		if previous_page!=null:show_page(previous_page,previous_heading)
		previous_page=null
	if visible:show_status(message)

func show_status(message: String) -> void:
	menu_status.text=message
	menu_status.visible=not message.is_empty()

func continue_game() -> void:
	if world_loading:return
	if host.game.is_empty():load_game()
	else:close_menu()

func close_menu() -> void:
	if world_loading or host.game.is_empty():return
	resumed_world=true
	visible=false;host.menu_open=false

func toggle_reveal() -> void:
	host.toggle_fog();update_reveal()

func update_reveal() -> void:
	reveal_button.text="Whole map · "+("on" if host.reveal_all else "off")

func start_new() -> void:
	if host.generation_thread!=null:show_status("Wait until the world has finished loading.");return
	host.seed_input.text=selected_seed_text()
	host.tempo_select.select(tempo.selected)
	host.pending_size=size_choice.selected
	host.pending_teams=opponents.selected+2
	host.pending_colors=[]
	for banner in banners:host.pending_colors.append(Setup.PALETTE[banner.selected])
	host.pending_difficulty=str(difficulty.get_item_metadata(difficulty.selected))
	host.pending_world_type=str(world_type.get_item_metadata(world_type.selected))
	host.start_generation()

func add_map_preview() -> void:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.y=180
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("122738")
	style.border_color=Color("77664a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_top=6
	style.content_margin_bottom=6
	style.content_margin_left=6
	style.content_margin_right=6
	panel.add_theme_stylebox_override("panel",style)
	world_body.add_child(panel)
	var frame:=Control.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)
	map_preview=TextureRect.new()
	map_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	map_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_preview.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	map_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(map_preview)
	map_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_preview_status=Label.new()
	map_preview_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	map_preview_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	map_preview_status.text="Preparing the map preview…"
	map_preview_status.add_theme_color_override("font_color",Color("d9c49a"))
	frame.add_child(map_preview_status)
	map_preview_status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func selected_seed_text() -> String:
	var typed:=seed.text.strip_edges()
	if not typed.is_empty():return typed
	if preview_seed.is_empty():preview_seed=str(randi()&0x7fffffff)
	seed.placeholder_text=preview_seed
	return preview_seed

func reroll_world_seed() -> void:
	var previous:=selected_seed_text()
	preview_seed=str(randi()&0x7fffffff)
	if preview_seed==previous:preview_seed=str(int(preview_seed)+1)
	seed.text=preview_seed

func update_map_preview() -> void:
	if preview_thread!=null and not preview_thread.is_alive():
		var result: Image=preview_thread.wait_to_finish()
		preview_thread=null
		if result!=null:
			preview_completed=preview_running
			preview_texture=ImageTexture.create_from_image(result)
	if not visible or active_page!=world_body or world_loading:return
	var request: Array=[selected_seed_text(),world_type.get_selected_metadata(),size_choice.selected]
	if request!=preview_requested:
		preview_requested=request
		preview_due_at=Time.get_ticks_msec()+270
		map_preview_status.text="Preparing the map preview…"
	var ready: bool=request==preview_completed and preview_texture!=null
	map_preview.texture=preview_texture if ready else null
	map_preview_status.visible=not ready
	if ready or preview_thread!=null or Time.get_ticks_msec()<preview_due_at:return
	preview_running=request
	preview_thread=Thread.new()
	var result:=preview_thread.start(host.make_map_preview.bind(request[0],request[1],request[2]),Thread.PRIORITY_LOW)
	if result!=OK:
		preview_thread=null
		preview_due_at=Time.get_ticks_msec()+2000
		map_preview_status.text="The preview was not available. Trying again."

func _exit_tree() -> void:
	if preview_thread!=null and preview_thread.is_started():preview_thread.wait_to_finish()

func save_game() -> void:
	show_status("Game saved." if host.save_partial() else "Saving failed.")
	refresh_slots()

func load_game() -> void:
	host.load_partial()

func change_ui_scale(index: int) -> void:
	hud.set_user_ui_scale(float(scale_select.get_item_metadata(index))/100.0)

func add_renderer_options() -> void:
	var active := RendererSettings.active()
	var driver_names := {RendererSettings.VULKAN:tr("Vulkan, advanced lighting"), RendererSettings.VULKAN_BASIC:tr("Vulkan, basic lighting"), RendererSettings.OPENGL:"OpenGL", "d3d12":"Direct3D 12"}
	add_label(options_body,"Rendering mode · currently " + str(driver_names.get(active,active)),13,Color("d9e4d8"))
	renderer_select=OptionButton.new()
	renderer_select.tooltip_text=RenderingServer.get_video_adapter_name()
	renderer_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for mode: String in [RendererSettings.VULKAN,RendererSettings.VULKAN_BASIC,RendererSettings.OPENGL]:
		renderer_select.add_item(driver_names[mode])
		renderer_select.set_item_metadata(renderer_select.item_count-1,mode)
		if active == mode:renderer_select.select(renderer_select.item_count-1)
	options_body.add_child(renderer_select)
	renderer_apply=add_button(options_body,"Apply and restart",apply_renderer)
	renderer_apply.visible=renderer_select.get_selected_metadata()!=active
	renderer_select.item_selected.connect(func(index):
		renderer_apply.visible=renderer_select.get_item_metadata(index)!=active)
	RenderingServer.frame_post_draw.connect(RendererSettings.confirm_startup,CONNECT_ONE_SHOT)

func apply_renderer() -> void:
	if host.generation_thread!=null or host.battle_view!=null:
		show_status("Finish loading or the battle before changing the rendering mode.")
		return
	if resumed_world and not host.save_partial():
		show_status("The game could not be saved before the restart.")
		return
	var desired: String=renderer_select.get_selected_metadata()
	if RendererSettings.restart(get_tree(),desired)!=OK:
		show_status("The rendering mode setting could not be saved.")

func add_graphics_option(key: String,label_text: String,choices: Array) -> void:
	add_label(options_body,label_text,13,Color("d9e4d8"))
	var option:=OptionButton.new();option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for choice in choices:
		option.add_item(choice[0]);option.set_item_metadata(option.item_count-1,choice[1])
	option.item_selected.connect(func(_index):apply_graphics_settings(true))
	options_body.add_child(option);graphics_controls[key]=option

func load_graphics_settings() -> void:
	var config:=ConfigFile.new();config.load(SETTINGS_PATH)
	var defaults={"display":"windowed","resolution":100,"antialias":0,"fps":60,"shadows":1,"names":true,"daylight":"dynamic","ambient":"normal","performance":false,"resident_routes":ResidentMovement.DEFAULT_PREFERENCE,"economy_compute":true,"volume":100,"terrain3d":false,"bounce":2,"corners":true,"shafts":true,"lamp_shadows":2}
	for key in defaults:
		if not graphics_controls.has(key):
			continue
		var option:OptionButton=graphics_controls[key];var value:Variant=config.get_value("graphics",key,defaults[key]);var found:=false
		if key=="shadows" and value is bool:value=1 if value else 0   # older settings stored On/Off
		for i in option.item_count:
			if option.get_item_metadata(i)==value:option.select(i);found=true;break
		if not found:
			for i in option.item_count:
				if option.get_item_metadata(i)==defaults[key]:option.select(i);break
	apply_graphics_settings(false)

func apply_graphics_settings(save: bool) -> void:
	var selected={}
	for key in graphics_controls:
		var option:OptionButton=graphics_controls[key];selected[key]=option.get_item_metadata(option.selected)
	AudioServer.set_bus_mute(0,int(selected.volume)==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,float(selected.volume)/100.0)))
	Engine.max_fps=int(selected.fps);host.graphics_shadows=int(selected.shadows)>0;host.set_shadow_quality(int(selected.shadows));host.graphics_soldier_names=bool(selected.names)
	get_viewport().scaling_3d_scale=float(selected.resolution)/100.0
	get_viewport().msaa_3d=Viewport.MSAA_4X if int(selected.antialias)==4 else Viewport.MSAA_2X if int(selected.antialias)==2 else Viewport.MSAA_DISABLED
	var mode:=DisplayServer.WINDOW_MODE_WINDOWED
	if selected.display=="fullscreen":mode=DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	elif selected.display=="borderless":mode=DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode()!=mode:DisplayServer.window_set_mode(mode)
	if host.SceneLight.rich():
		host.SceneLight.bounce=int(selected.get("bounce",2));host.SceneLight.corners=bool(selected.get("corners",true))
		host.SceneLight.shafts=bool(selected.get("shafts",true));host.SceneLight.lamp_level=int(selected.get("lamp_shadows",2))
	host.graphics_daylight=str(selected.daylight);host.graphics_ambient=str(selected.ambient);host.update_daylight()
	host.economy_compute.enabled = selected.get("economy_compute", false)
	host.resident_simulation.movement.preference = selected.get("resident_routes", "cpu")
	if performance_label!=null:performance_label.visible=bool(selected.performance)
	if host.terrain3d_controller != null:
		host.terrain3d_controller.set_enabled(bool(selected.get("terrain3d", false)))
	if save:
		var config:=ConfigFile.new();config.load(SETTINGS_PATH)
		for key in selected:config.set_value("graphics",key,selected[key])
		config.save(SETTINGS_PATH)

func set_graphics_value(key: String,value: Variant) -> void:
	if not graphics_controls.has(key):return
	var option:OptionButton=graphics_controls[key]
	for i in option.item_count:
		if option.get_item_metadata(i)==value:option.select(i);apply_graphics_settings(true);return

func slot_path(index: int) -> String:
	return "user://kuningriigid_godot_slot_%d.json" % index

func refresh_slots() -> void:
	var can_save:bool=not host.game.is_empty() and not host.paused
	save_button.disabled=not can_save
	export_button.disabled=not can_save
	load_auto_button.disabled=not host.has_autosave()
	for child in slots.get_children():slots.remove_child(child);child.queue_free()
	var uduoru_path:String=host.UDUORU_SAVE_FILE
	if FileAccess.file_exists(uduoru_path) or FileAccess.file_exists(uduoru_path+".bak"):
		add_button(slots,tr("Load Uduoru autosave"),host.load_partial.bind(uduoru_path))
	for card:Dictionary in host.SaveShelf.previous_games():
		var town:=str(card.town) if not str(card.town).is_empty() else tr("Previous game")
		add_button(slots,tr("Load %s · Turn %d")%[town,int(card.turn)],host.load_partial.bind(str(card.path)))
	for index in range(1,4):
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",6);slots.add_child(row)
		var path:=slot_path(index)
		var recovered: Dictionary=host.recoverable_save(path)
		var valid:=not recovered.is_empty()
		var caption:="%d. " % index
		if valid:
			var turn:=floori(float(recovered.data.game.time)/60.0)+1
			caption+=(tr("Turn %d (backup)") if recovered.backup else tr("Turn %d")) % turn
		else:
			caption+=tr("Invalid save") if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") else tr("Empty slot")
		var label:=add_label(row,caption,13,Color("dde6dc"));label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var write:=add_button(row,"Save",save_slot.bind(index))
		var read:=add_button(row,"Load",load_slot.bind(index))
		# Disabled artwork has smaller margins. Keep the columns aligned.
		for button:Button in [write,read]:
			button.custom_minimum_size.x=button.get_combined_minimum_size().x
		write.disabled=not can_save
		read.disabled=not valid

func save_slot(index: int) -> void:
	if host.save_partial(false,slot_path(index)):show_status("Saved to slot %d." % index)
	else:show_status("Saving failed.")
	refresh_slots()

func load_slot(index: int) -> void:
	host.load_partial(slot_path(index))

## The updater replaces the whole game folder, so exports start in Documents.
static func saves_folder()->String:
	var documents:=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if documents.is_empty() or not DirAccess.dir_exists_absolute(documents):documents=OS.get_user_data_dir()
	return documents

static func inside_game_folder(path:String)->bool:
	var install:=OS.get_executable_path().get_base_dir().simplify_path().to_lower()
	return (path.simplify_path().to_lower()+"/").begins_with(install+"/")

func open_export()->void:
	var turn:=floori(float(host.game.get("time",0))/60.0)+1
	var town:=str(host.SaveShelf.describe(host.game).town).validate_filename()
	export_dialog.current_file="%s-T%d.json"%[town if not town.is_empty() else "Founders-of-History",turn]
	if inside_game_folder(export_dialog.current_dir):export_dialog.current_dir=saves_folder()
	export_dialog.popup_centered_ratio(0.8)

func open_import()->void:
	if inside_game_folder(import_dialog.current_dir):import_dialog.current_dir=saves_folder()
	import_dialog.popup_centered_ratio(0.8)

func export_game(path: String) -> void:
	if inside_game_folder(path):
		show_status("Choose another folder: the game folder is replaced by every update.")
		return
	show_status("Save exported." if host.save_partial(false,path) else "Export failed.")

func import_game(path: String) -> void:
	var data: Variant=host.normalize_saved_game(host.read_partial_json(path))
	if not host.valid_partial_save(data):
		show_status("The save is unsuitable, the bundled world is missing or a battle is in progress.");return
	host.load_partial(path)

func open_controls() -> void:
	close_menu();hud.legacy_panel.visible=true

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if visible:
			if not world_loading:
				if active_page!=null:show_home()
				else:close_menu()
		elif not host.build_placement_mode and host.generation_thread==null and not hud.legacy_panel.visible and not hud.dock_menu.visible and not hud.research_screen.visible:
			open_menu()
		else:return
		get_viewport().set_input_as_handled()

func create_performance_overlay() -> void:
	performance_layer=CanvasLayer.new();performance_layer.layer=30;host.add_child(performance_layer)
	performance_label=Label.new();performance_label.text="FPS --";performance_label.visible=false;performance_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	performance_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT);performance_label.offset_left=8;performance_label.grow_vertical=Control.GROW_DIRECTION_BOTH
	performance_label.add_theme_font_size_override("font_size",13);performance_label.add_theme_color_override("font_color",Color("d7efdd"))
	var style:=StyleBoxFlat.new();style.bg_color=Color(0.03,0.11,0.09,0.88);style.content_margin_left=8;style.content_margin_right=8;style.content_margin_top=5;style.content_margin_bottom=5;style.set_corner_radius_all(5)
	performance_label.add_theme_stylebox_override("normal",style);performance_layer.add_child(performance_label)
