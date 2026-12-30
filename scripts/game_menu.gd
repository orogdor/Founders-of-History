extends Control

const MenuTheme=preload("res://scripts/ui_theme.gd")
const ActionArt=preload("res://scripts/ui_action_art.gd")
const ChoiceRow=preload("res://scripts/choice_row.gd")
const Shield=preload("res://scripts/realm_shield.gd")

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
var content: VBoxContainer
var footer: HBoxContainer
var logo: TextureRect
var version_label: Label
var home_margin: MarginContainer
var world_columns: GridContainer
var settings_tabs: HBoxContainer
var settings_pages: Array[Control]=[]
var settings_target: VBoxContainer
var quick_tile: Button
var saves_tile: Button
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
var heading: Control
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
var world_progress: Control
var previous_page: Control
var previous_heading: String
var map_preview: TextureRect
var map_preview_status: Label
var map_panel: PanelContainer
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
	theme=MenuTheme.shared()
	build_frame()
	build_home()
	build_new_game()
	build_settings()
	build_saves()
	get_viewport().size_changed.connect(layout_menu)
	layout_menu()

## Painting, veil, the name of the game, the window with its parchment and the row below it.
func build_frame() -> void:
	background_art=TextureRect.new();background_art.texture=load("res://assets/ui/kingdom_dawn.webp")
	background_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;background_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	background_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background_art)
	veil=TextureRect.new()
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(veil)
	title_shade=Gradient.new()
	title_shade.offsets=PackedFloat32Array([0.0,0.44,1.0])
	var gradient:=GradientTexture1D.new()
	gradient.width=512;gradient.gradient=title_shade;veil.texture=gradient
	logo=TextureRect.new();logo.texture=MenuTheme.Gilt.kit("logo")
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE;logo.accessibility_name="Founders of History";add_child(logo)
	menu_card=PanelContainer.new();add_child(menu_card)
	menu_card.add_theme_stylebox_override("panel",MenuTheme.window_box(0))
	menu_pages=MarginContainer.new()
	menu_card.add_child(menu_pages)
	var page_layout:=VBoxContainer.new()
	page_layout.add_theme_constant_override("separation",12)
	menu_pages.add_child(page_layout)
	menu_scroll=ScrollContainer.new()
	menu_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.follow_focus=true
	page_layout.add_child(menu_scroll)
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",10)
	menu_scroll.add_child(content)
	world_progress=Shuttle.new()
	world_progress.custom_minimum_size.y=18
	world_progress.hide()
	page_layout.add_child(world_progress)
	footer=HBoxContainer.new();footer.add_theme_constant_override("separation",12)
	page_layout.add_child(footer)
	back_button=add_button(footer,"Back",show_home)
	back_button.custom_minimum_size=Vector2(132,46);back_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	menu_status=add_label(footer,"",15,MenuTheme.TEXT_DIM)
	menu_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL;menu_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	menu_status.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	create_world_button=add_button(footer,"Create world",start_new,true)
	create_world_button.custom_minimum_size=Vector2(230,52);create_world_button.add_theme_font_size_override("font_size",19)
	create_world_button.size_flags_horizontal=Control.SIZE_SHRINK_END;create_world_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon_for(create_world_button,"v306_play")
	create_world_button.hide()
	heading=MenuTheme.banner("",25);add_child(heading)
	version_label=add_label(self,"",13,Color(.90,.88,.80,.62))
	version_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	version_label.add_theme_color_override("font_shadow_color",Color(0,0,0,.7));version_label.add_theme_constant_override("shadow_offset_y",1)

func build_home() -> void:
	home=GridContainer.new();home.columns=1
	home.add_theme_constant_override("h_separation",14);home.add_theme_constant_override("v_separation",12)
	home_margin=MarginContainer.new();home_margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:home_margin.add_theme_constant_override("margin_"+side,10)
	home_margin.add_child(home);content.add_child(home_margin)
	continue_button=tile("Continue","tech/settlement",continue_game,true)
	new_tile=tile("New game","tech/modern_cartography",func():show_page(world_body,"New game"))
	uduoru_tile=tile(tr("Uduoru Pass · 25 min"),"tech/bridges",host.start_uduoru)
	quick_tile=tile("Save game","tech/writing",save_game)
	saves_tile=tile("Saves","tech/literacy",func():refresh_slots();show_page(saves_body,"Saves"))
	tile("Settings","tech/mechanics",func():show_page(options_body,"Settings"))
	title_tile=tile("Main menu","tech/castle_building",func():open_menu(true))
	quit_dialog=ConfirmationDialog.new()
	quit_dialog.title="Quit game"
	quit_dialog.dialog_text="Do you want to close the game?"
	quit_dialog.ok_button_text="Exit"
	quit_dialog.cancel_button_text="Back"
	quit_dialog.confirmed.connect(func():get_tree().quit())
	MenuTheme.style_dialog(quit_dialog,"");add_child(quit_dialog)
	exit_tile=tile("Quit game","tech/city_fortifications",func():quit_dialog.popup_centered())

## Left the world itself, right the rules and the rivals.
func build_new_game() -> void:
	world_body=VBoxContainer.new();content.add_child(world_body);world_body.visible=false
	world_columns=GridContainer.new();world_columns.columns=2
	world_columns.add_theme_constant_override("h_separation",26);world_columns.add_theme_constant_override("v_separation",16)
	world_body.add_child(world_columns)
	var land:=column(world_columns,1.12);var rules:=column(world_columns,1.)
	add_map_preview(land)
	var seed_row:=HBoxContainer.new();seed_row.add_theme_constant_override("separation",8)
	field_label(land,"World seed")
	land.add_child(seed_row)
	seed=LineEdit.new()
	seed.max_length=40;seed.custom_minimum_size.y=42
	seed.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed)
	add_button(seed_row,"Random",reroll_world_seed).custom_minimum_size=Vector2(132,42)
	field_label(land,"World type")
	world_type=OptionButton.new()
	var paintings:=[]
	for entry in [["Realistic world: plates and climate","tectonic"],["Random 2–4 continents","continents"],["Large continent with coasts","inland"]]:
		paintings.append(ActionArt.texture({"tectonic":"tech/modern_cartography","continents":"tech/ocean_sailing","inland":"tech/regional_roads"}[entry[1]]))
		world_type.add_item(entry[0])
		world_type.set_item_metadata(world_type.item_count-1,entry[1])
	world_type.select(0)
	land.add_child(ChoiceRow.of(world_type,148,14,paintings))
	size_choice=choice(rules,"Map size",["Small · 132 × 99","Medium · 176 × 132","Large · 220 × 165"],2)
	field_label(rules,"Difficulty")
	difficulty=OptionButton.new()
	for entry in [["Basic","easy"],["Normal","normal"],["Hard","hard"]]:
		difficulty.add_item(entry[0]);difficulty.set_item_metadata(difficulty.item_count-1,entry[1])
	difficulty.select(1);rules.add_child(ChoiceRow.of(difficulty))
	field_label(rules,"Game pace")
	tempo=OptionButton.new()
	for i in host.tempo_select.item_count:
		tempo.add_item(host.tempo_select.get_item_text(i));tempo.set_item_metadata(i,host.tempo_select.get_item_metadata(i))
	tempo.select(host.tempo_select.selected);rules.add_child(ChoiceRow.of(tempo))
	opponents=choice(rules,"Computer opponents",["1","2","3","4","5"],2)
	var board:=PanelContainer.new();board.add_theme_stylebox_override("panel",MenuTheme.card("normal",14,8))
	board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rules.add_child(board)
	var nations:=VBoxContainer.new();nations.add_theme_constant_override("separation",3);board.add_child(nations)
	var color_names:=["Turquoise","Red","Purple","Gold","Blue","Green","Pink","Ivory"]
	for team in 6:
		var row:=HBoxContainer.new();row.custom_minimum_size.y=43;row.add_theme_constant_override("separation",8)
		nations.add_child(row)
		banner_rows.append(row)
		var picker:=OptionButton.new()
		for i in Setup.PALETTE.size():picker.add_item(color_names[i])
		picker.select(team);picker.hide();banners.append(picker)
		picker.item_selected.connect(change_banner.bind(team))
		var flag:=Shield.of(team,Vector2(36,42));flag.picker=picker;row.add_child(flag)
		var label:=add_label(row,tr("You") if team==0 else tr("Opponent %d")%team,15,MenuTheme.TEXT_DIM)
		label.custom_minimum_size.x=108;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.size_flags_vertical=Control.SIZE_FILL
		var nation:=add_label(row,Setup.NATIONS[team],17,MenuTheme.TEXT_TITLE)
		nation.size_flags_horizontal=Control.SIZE_EXPAND_FILL;nation.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;nation.size_flags_vertical=Control.SIZE_FILL
		nation.clip_text=true
		var dyes:=Swatches.new();dyes.picker=picker;dyes.names=color_names;row.add_child(dyes)
		row.add_child(picker)
	var rest:=Control.new();rest.size_flags_vertical=Control.SIZE_EXPAND_FILL;nations.add_child(rest)
	var note:=add_label(nations,"You start with a settler and three workers. If possible, the previous save is backed up.",14,MenuTheme.TEXT_DIM)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	opponents.item_selected.connect(func(_index):refresh_banners())
	refresh_banners()

## Settings by subject. The rows keep their choices in view; long lists stay drop-downs.
func build_settings() -> void:
	options_body=VBoxContainer.new();options_body.add_theme_constant_override("separation",12);content.add_child(options_body);options_body.visible=false
	settings_tabs=HBoxContainer.new();settings_tabs.add_theme_constant_override("separation",6);options_body.add_child(settings_tabs)
	settings_page("Interface","tech/writing")
	var compact:=CheckButton.new();compact.button_pressed=hud.compact_hud
	compact.toggled.connect(hud.set_compact_hud)
	scale_select=OptionButton.new()
	for percent in [70,80,90,100,110,125,150]:
		scale_select.add_item(str(percent)+"%");scale_select.set_item_metadata(scale_select.item_count-1,percent)
		if absf(float(percent)/100.0-hud.user_ui_scale)<0.001:scale_select.select(scale_select.item_count-1)
	scale_select.item_selected.connect(change_ui_scale);setting_row("Interface size",ChoiceRow.of(scale_select))
	setting_row("Compact picture menu",compact,"A smaller picture dock leaves more room for the map. Turning it off restores the large menu cards.")
	add_graphics_option("names","Soldier names",[["On",true],["Off",false]])
	add_graphics_option("volume","Volume",[["Muted",0],["25%",25],["50%",50],["75%",75],["100%",100]])
	settings_page("Picture","tech/mechanics")
	add_graphics_option("display","Display mode",[["Window","windowed"],["Fullscreen","fullscreen"],["Borderless fullscreen","borderless"]])
	if RendererSettings.available():
		add_renderer_options()
	add_graphics_option("resolution","Resolution scale",[["50%",50],["70%",70],["75%",75],["85%",85],["100%",100],["125%",125],["150%",150]])
	add_graphics_option("antialias","Anti-aliasing",[["Off",0],["MSAA 2×",2],["MSAA 4×",4]])
	add_graphics_option("fps","FPS limit",[["30 FPS",30],["60 FPS",60],["120 FPS",120],["Unlimited",0]])
	add_graphics_option("performance","Performance overlay",[["Off",false],["On",true]])
	settings_page("Light","tech/astronomy")
	add_graphics_option("shadows","Shadows",[["High",2],["Medium",1],["Off",0]])
	graphics_controls.shadows.tooltip_text="Medium skips shadows of small objects and distant people and uses two shadow cascades. High draws every shadow."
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
	var calculations:=RendererSettings.on_vulkan()
	if calculations or host.TerrainSurface.available():settings_page("Advanced","tech/computing")
	if calculations:
		add_graphics_option("resident_routes",tr("Resident movement"),[[tr("Automatic"),"auto"],["Vulkan","vulkan"],["CPU","cpu"]])
		add_graphics_option("economy_compute",tr("Economy calculations"),[["Vulkan",true],["CPU",false]])
		graphics_controls.economy_compute.tooltip_text = tr("Calculate work shifts, harvest rates, household needs, forest regrowth, housing sites and trade links in batches.")
		graphics_controls.resident_routes.tooltip_text = tr("Automatic compares CPU and Vulkan travel times for each group size. Failed verification always falls back to CPU.")
	if host.TerrainSurface.available():
		add_graphics_option("terrain3d", "Terrain rendering", [["Normal", false], ["Terrain3D (experimental)", true]])
		graphics_controls.terrain3d.tooltip_text = "Terrain3D prepares the terrain in the background and shows it when it is ready."
	create_performance_overlay()
	load_graphics_settings()
	settings_page("Help","tech/public_education")
	var keys:=GridContainer.new();keys.columns=2;keys.add_theme_constant_override("h_separation",26);keys.add_theme_constant_override("v_separation",8);settings_target.add_child(keys)
	for entry:Array in [["Space","Pause or continue"],["G","World map or town"],["F","Show the chosen one"],["Enter","Open the chosen tile"],
		["W A S D","Move over the map"],["Mouse wheel","Zoom"],["Right click","Send the chosen army, settler or ship"],["X","Stop the chosen army, settler or ship"],
		["Ctrl + wheel","Turn a building before placing it"],["V","Cancel the command"],["Esc","Close the window or open this menu"]]:
		var line:=HBoxContainer.new();line.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_theme_constant_override("separation",14);keys.add_child(line)
		var key:=add_label(line,entry[0],15,MenuTheme.TEXT_TITLE);key.add_theme_font_override("font",MenuTheme.bold())
		key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;key.custom_minimum_size=Vector2(132,38);key.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal",MenuTheme.button_plate("normal",10,2))
		var what:=add_label(line,entry[1],16,MenuTheme.TEXT);what.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		what.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;what.size_flags_vertical=Control.SIZE_FILL;what.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls_body=VBoxContainer.new();controls_body.add_theme_constant_override("separation",8);settings_target.add_child(controls_body)
	reveal_button=add_button(controls_body,"",toggle_reveal)
	icon_for(reveal_button,"v263_cmd_map")
	var controls:=add_button(controls_body,"Game control panel",open_controls)
	icon_for(controls,"v306_settings")
	var updates: Node=get_node_or_null("/root/GameUpdates")
	if updates!=null:
		var look:=Button.new();look.text="Check for updates";look.custom_minimum_size=Vector2(230,40);look.pressed.connect(updates.check)
		look.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var row:=setting_row(updates.status,look);update_label=row.get_child(0)
		updates.status_changed.connect(func(value):update_label.text=value)
	show_settings(0)

func build_saves() -> void:
	saves_body=VBoxContainer.new();saves_body.add_theme_constant_override("separation",10);content.add_child(saves_body);saves_body.visible=false
	var now:=HBoxContainer.new();now.add_theme_constant_override("separation",10);saves_body.add_child(now)
	save_button=add_button(now,"Save game",save_game,true)
	load_auto_button=add_button(now,"Load autosave",load_game)
	for button:Button in [save_button,load_auto_button]:
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.custom_minimum_size.y=54
	# The rows end before their frames do, so that the last button keeps clear of the edge.
	var shelf:=MarginContainer.new();shelf.add_theme_constant_override("margin_right",14);saves_body.add_child(shelf)
	slots=VBoxContainer.new();slots.add_theme_constant_override("separation",10);shelf.add_child(slots)
	saves_body.add_child(MenuTheme.divider())
	var carry:=HBoxContainer.new();carry.add_theme_constant_override("separation",10);saves_body.add_child(carry)
	export_button=add_button(carry,"Export save",open_export)
	for button:Button in [export_button,add_button(carry,"Import save",open_import)]:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	export_dialog=FileDialog.new();export_dialog.access=FileDialog.ACCESS_FILESYSTEM
	export_dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE;export_dialog.add_filter("*.json ; JSON file")
	export_dialog.current_file="Founders-of-History.json";export_dialog.file_selected.connect(export_game);add_child(export_dialog)
	import_dialog=FileDialog.new();import_dialog.access=FileDialog.ACCESS_FILESYSTEM
	import_dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;import_dialog.add_filter("*.json ; JSON file")
	import_dialog.file_selected.connect(import_game);add_child(import_dialog)
	for dialog:FileDialog in [export_dialog,import_dialog]:MenuTheme.style_dialog(dialog,"")

func layout_menu() -> void:
	var viewport:=get_viewport_rect().size
	var title:=at_title and active_page==null and not world_loading
	var wide:=title and viewport.x>=960
	var crown:=30.0   # half of the parchment stands above the window
	var width:=560.0;var height:=600.0
	if active_page==world_body:width=1240;height=880
	elif active_page==options_body:width=1040;height=780
	elif active_page==saves_body:width=900;height=780
	elif world_loading:width=720;height=128
	elif title:width=446;height=500
	else:width=520;height=470
	width=minf(width,viewport.x-24.0)
	var edge:=34.0 if width>=700.0 else 26.0 if width>=350.0 else 14.0
	menu_pages.add_theme_constant_override("margin_left",int(edge));menu_pages.add_theme_constant_override("margin_right",int(edge))
	menu_pages.add_theme_constant_override("margin_top",22 if title else 44)
	menu_pages.add_theme_constant_override("margin_bottom",34 if world_loading else 22)
	var foot:=0.0
	if footer.visible:
		# A wrapping line measures its height by the width it had before, which may be none,
		# so the foot is measured here by the width that it is about to get.
		var beside:=0.0
		for part:Control in footer.get_children():
			if part==menu_status or not part.visible:continue
			beside+=part.get_combined_minimum_size().x+12.0;foot=maxf(foot,part.get_combined_minimum_size().y)
		var room_:=maxf(90.0,width-edge*2.0-beside);var face:=menu_status.get_theme_font("font");var letters:=menu_status.get_theme_font_size("font_size")
		var long:=face.get_string_size(tr(menu_status.text),HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x>room_
		menu_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
		menu_status.update_minimum_size()
		foot=maxf(foot,face.get_multiline_string_size(tr(menu_status.text),HORIZONTAL_ALIGNMENT_LEFT,room_,letters).y+4.0 if long else face.get_height(letters))
	world_columns.columns=2 if width>=980.0 else 1
	map_panel.custom_minimum_size.y=clampf(viewport.y-90.0-430.0,230.0,436.0)
	home.columns=1
	if active_page==null and not world_loading:height=home_margin.get_combined_minimum_size().y+(22.0 if title else 44.0)+22.0+(foot+12.0 if footer.visible else 0.0)
	elif active_page!=null and height<viewport.y-90.0:
		# Pages are as tall as they need to be, never taller than the screen.
		var needs:float=active_page.get_combined_minimum_size().y
		if active_page==options_body:
			# The window keeps its size while the subjects are turned.
			needs=0.0
			for page:Control in settings_pages:needs=maxf(needs,page.get_combined_minimum_size().y)
			needs+=settings_tabs.get_combined_minimum_size().y+12.0
		needs+=44.0+22.0+foot+14.0
		height=clampf(needs,320.0,viewport.y-90.0)
	var logo_size:=Vector2.ZERO
	var x:=(viewport.x-width)*.5
	logo.visible=title or (world_loading and at_title)
	if logo.visible:
		var room:=viewport.y-height-70.0
		logo_size.y=clampf(room if title else viewport.y*.34,90.0,222.0);logo_size.x=logo_size.y*620.0/300.0
		if wide:x=maxf(28.,viewport.x*.223-width*.5)
		if x+width>viewport.x-24.0:x=viewport.x-24.0-width
	var top:=crown+12.0
	height=minf(height,viewport.y-top-16.0-(logo_size.y+8.0 if title else 0.0))
	var y:=maxf(top,(viewport.y-height)*.5+crown*.5)
	if title:
		y=(viewport.y-height-logo_size.y-8.0)*.5+logo_size.y+8.0
		logo.position=Vector2(clampf(x+width*.5-logo_size.x*.5,8.0,maxf(8.0,viewport.x-logo_size.x-8.0)),y-logo_size.y-8.0)
	elif world_loading:
		y=viewport.y-height-48.0
		logo.position=Vector2((viewport.x-logo_size.x)*.5,viewport.y*.12)
	logo.size=logo_size
	menu_card.position=Vector2(x,y).round();menu_card.custom_minimum_size=Vector2(width,height);menu_card.size=Vector2(width,height)
	heading.visible=not title
	heading.size=Vector2(width,heading.custom_minimum_size.y)
	heading.position=menu_card.position+Vector2(0,-crown)
	# The title keeps the painting bright; everywhere else the window stands before a darker scene.
	title_shade.colors=PackedColorArray([Color(.025,.027,.037,.47),Color(.025,.027,.037,.04),Color(.025,.027,.037,.01)]) if wide else PackedColorArray([Color(.01,.025,.045,.58),Color(.01,.025,.045,.50),Color(.01,.025,.045,.58)]) if not world_loading else PackedColorArray([Color(.01,.025,.045,.16),Color(.01,.025,.045,.10),Color(.01,.025,.045,.16)])
	version_label.visible=at_title and not world_loading
	version_label.text=version_text()
	version_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	version_label.position=Vector2(viewport.x-416,viewport.y-26);version_label.size=Vector2(400,20)

func version_text()->String:
	var updates: Node=get_node_or_null("/root/GameUpdates")
	if updates==null:return ""
	return tr("Version %s")%updates.BASE_VERSION+(" · "+str(updates.installed_revision) if int(updates.installed_revision)>0 else "")

func column(parent:Control,share:float)->VBoxContainer:
	var made:=VBoxContainer.new();made.size_flags_horizontal=Control.SIZE_EXPAND_FILL;made.size_flags_stretch_ratio=share
	made.add_theme_constant_override("separation",7);parent.add_child(made)
	return made

func field_label(parent:Control,text:String)->Label:
	var label:=add_label(parent,text,16,MenuTheme.TEXT_TITLE)
	label.add_theme_font_override("font",MenuTheme.title_font())
	return label

func settings_page(caption:String,art:String)->void:
	settings_target=VBoxContainer.new();settings_target.add_theme_constant_override("separation",0);settings_target.hide()
	options_body.add_child(settings_target);settings_pages.append(settings_target)
	var tab:=Button.new();tab.text=caption;tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tab.custom_minimum_size.y=50
	tab.add_theme_font_override("font",MenuTheme.title_font());tab.add_theme_font_size_override("font_size",18)
	ActionArt.decorate(tab,art,34)
	tab.pressed.connect(show_settings.bind(settings_tabs.get_child_count()));settings_tabs.add_child(tab)

func show_settings(index:int)->void:
	for i in settings_pages.size():
		settings_pages[i].visible=i==index
		MenuTheme.choose(settings_tabs.get_child(i),i==index,10,5)
	menu_scroll.scroll_vertical=0

## One line of the settings: what it is on the left, its choices on the right.
func setting_row(caption:String,control:Control,hint:="")->HBoxContainer:
	var row:=HBoxContainer.new();row.custom_minimum_size.y=54;row.add_theme_constant_override("separation",16)
	settings_target.add_child(row)
	row.draw.connect(func():row.draw_rect(Rect2(0,row.size.y-1,row.size.x,1),Color(.86,.68,.36,.22)))
	var label:=add_label(row,caption,17,MenuTheme.TEXT)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.size_flags_vertical=Control.SIZE_FILL
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.size_flags_stretch_ratio=.62;label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter=Control.MOUSE_FILTER_STOP;label.tooltip_text=hint
	if not hint.is_empty():control.tooltip_text=hint
	control.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if control.size_flags_horizontal!=Control.SIZE_SHRINK_BEGIN and not control is CheckButton:control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		var hold:=HBoxContainer.new();hold.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hold.add_child(control);row.add_child(hold)
		return row
	row.add_child(control)
	return row

## The colours of the banners; the ring lies around the chosen one.
class Swatches extends HBoxContainer:
	var picker:OptionButton
	var names:Array
	var shown:=-1
	func _ready()->void:
		add_theme_constant_override("separation",2)
		for i in Setup.PALETTE.size():
			var dye:=Button.new();dye.flat=true;dye.custom_minimum_size=Vector2(32,36);dye.tooltip_text=names[i];dye.accessibility_name=names[i]
			for state in ["normal","hover","pressed","focus"]:dye.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			dye.draw.connect(paint.bind(dye,i))
			dye.mouse_entered.connect(dye.queue_redraw);dye.mouse_exited.connect(dye.queue_redraw)
			dye.pressed.connect(func():
				if picker.selected!=i:picker.select(i);picker.item_selected.emit(i))
			add_child(dye)
	func paint(dye:Button,i:int)->void:
		var at:=dye.size*.5;var on:=picker.selected==i;var ink:=Color(str(Setup.PALETTE[i]))
		var r:=11.5 if on else 9.5 if dye.is_hovered() else 8.5
		dye.draw_circle(at,r+1.6,Color("120b04"),true,-1.,true)
		dye.draw_circle(at,r,ink,true,-1.,true)
		dye.draw_arc(at,r-2.4,-2.7,-1.1,12,Color(1,1,1,.42),1.6,true)
		if on:
			var ring:Texture2D=MenuTheme.Gilt.kit("ring_lit");var wide:=(r+1.)/.79
			dye.draw_texture_rect(ring,Rect2(at-Vector2.ONE*wide,Vector2.ONE*wide*2.),false)
	func _process(_delta:float)->void:
		if shown!=picker.selected:
			shown=picker.selected
			for dye:Button in get_children():dye.queue_redraw()

## Work of unknown length: a gilt band that runs to and fro.
class Shuttle extends Control:
	func _process(_delta:float)->void:
		if is_visible_in_tree():queue_redraw()
	func _draw()->void:
		MenuTheme.gauge().draw(get_canvas_item(),Rect2(Vector2.ZERO,size))
		var wide:=size.x*.26;var at:=.5-.5*cos(Time.get_ticks_msec()*.0016)
		MenuTheme.gauge("gold").draw(get_canvas_item(),Rect2(at*(size.x-wide),0,wide,size.y))

func add_label(parent: Node,text: String,font_size: int,color: Color) -> Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color);parent.add_child(label);return label

func add_button(parent: Node,text: String,action: Callable,primary:=false) -> Button:
	var button:=Button.new();button.text=text;button.custom_minimum_size.y=44;button.pressed.connect(action);parent.add_child(button)
	button.add_theme_font_override("font",MenuTheme.bold())
	if text.begins_with("Save") or text.begins_with("Export"):
		ActionArt.decorate(button,"save",27)
	elif text.begins_with("Load") or text.begins_with("Import"):
		ActionArt.decorate(button,"load",27)
	elif text=="Random":ActionArt.decorate(button,"reroll",22)
	elif text=="Back":ActionArt.decorate(button,"back",20)
	if primary:MenuTheme.make_primary(button)
	return button

func icon_for(button: Button,key: String) -> void:
	button.icon=load("res://assets/ui/ui-art-"+key+".webp")
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",34)
	button.accessibility_name=button.text

## One entry of the main menu: a round painting in its carved ring, the name in gilt capitals
## and the same painting fading in behind the end of the plate.
class MenuPlate extends Button:
	var painting: Texture2D
	var caption:=""
	var bright:=false
	func _ready()->void:
		custom_minimum_size=Vector2(0,60)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_entered.connect(queue_redraw);mouse_exited.connect(queue_redraw)
	func _draw()->void:
		var item:=get_canvas_item();var dim:=.42 if disabled else 1.
		var face:=MenuTheme.title_font();var name_:=tr(caption)
		var high:=size.y;var ring:=high+17.;var at:=Vector2(high*.5-3.,high*.5)
		var letters:=23
		while letters>13 and face.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x>size.x-high-46.:letters-=1
		var text_end:=high+20.+face.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x
		var room:=minf(size.x*.54,size.x-text_end-14.)
		if painting!=null and room>40.:
			var from:=Vector2(size.x-room-5.,5.);var tall:=high-10.
			var share:=minf(.5,tall*.5*painting.get_width()/(room*painting.get_height()))
			var clear:=Color(1,1,1,0);var ink:=Color(1,1,1,(.92 if is_hovered() else .80)*dim)
			draw_polygon(PackedVector2Array([from,from+Vector2(room,0),from+Vector2(room,tall),from+Vector2(0,tall)]),PackedColorArray([clear,ink,ink,clear]),
				PackedVector2Array([Vector2(0,.46-share*.9),Vector2(1,.46-share*.9),Vector2(1,.46+share*.9),Vector2(0,.46+share*.9)]),painting)
			MenuTheme.Gilt.nine(item,MenuTheme.Gilt.kit("card_frame_lit" if is_hovered() or bright else "card_frame"),Rect2(Vector2.ZERO,size),14.,3.)
		var tint:=Color("2a1805") if bright and not disabled else Color(1.,.96,.84,dim) if is_hovered() else Color(.96,.88,.66,dim)
		if not bright:draw_string(face,Vector2(high+15.,high*.5+letters*.36+1.5),name_,HORIZONTAL_ALIGNMENT_LEFT,-1,letters,Color(0,0,0,.6*dim))
		draw_string(face,Vector2(high+14.,high*.5+letters*.36),name_,HORIZONTAL_ALIGNMENT_LEFT,-1,letters,tint)
		draw_circle(at,ring*.41,Color("0b1826"),true,-1.,true)
		if painting!=null:
			var cut:=minf(painting.get_width(),painting.get_height());var r:=ring*.395
			var points:=PackedVector2Array();var uv:=PackedVector2Array();var colours:=PackedColorArray()
			for i in 40:
				var ray:=Vector2.from_angle(TAU*i/40.);points.append(at+ray*r);colours.append(Color(1,1,1,.55+.45*dim))
				uv.append(Vector2(.5*painting.get_width(),.46*painting.get_height()+ .0)/painting.get_size()+ray*cut*.45/painting.get_size())
			draw_polygon(points,colours,uv,painting)
		draw_texture_rect(MenuTheme.Gilt.kit("ring_lit" if is_hovered() or bright else "ring"),Rect2(at-Vector2.ONE*ring*.5,Vector2.ONE*ring),false,Color(1,1,1,.6+.4*dim))

func tile(caption: String,art: String,action: Callable,primary:=false) -> Button:
	var button:=MenuPlate.new();button.caption=caption;button.painting=ActionArt.texture(art);button.bright=primary
	button.tooltip_text=caption;button.accessibility_name=caption
	for state:Array in [["normal","primary" if primary else "normal"],["hover","primary_hover" if primary else "hover"],["pressed","primary_hover" if primary else "hover"],["disabled","disabled"]]:
		button.add_theme_stylebox_override(state[0],MenuTheme.button_plate(state[1]))
	button.pressed.connect(action);home.add_child(button)
	return button

func choice(parent: Control,caption: String,items: Array,selected: int) -> OptionButton:
	field_label(parent,caption)
	var button:=OptionButton.new()
	for item in items:button.add_item(item)
	button.select(selected);parent.add_child(ChoiceRow.of(button))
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
	home_margin.visible=page==null;back_button.visible=page!=null
	create_world_button.visible=page==world_body
	heading.text=tr(title)
	menu_scroll.scroll_vertical=0
	show_status("")
	layout_menu()
	if page==world_body:
		if preview_seed.is_empty():preview_seed=str(randi()&0x7fffffff)
		if seed.text.strip_edges().is_empty():seed.text=preview_seed

func show_home() -> void:
	new_tile.visible=at_title
	uduoru_tile.visible=at_title
	exit_tile.visible=at_title
	quick_tile.visible=not at_title
	quick_tile.disabled=host.game.is_empty() or host.paused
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
	layout_menu()

func _process(_delta: float) -> void:
	update_map_preview()
	if performance_label!=null and performance_label.visible:
		performance_clock+=_delta
		performance_time+=_delta;performance_frames+=1
		performance_worst=maxf(performance_worst,_delta)
		if performance_clock>=1.0:
			performance_clock=0.0
			var viewport_rid:=get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(viewport_rid,true)
			var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
			var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)+RenderingServer.get_frame_setup_time_cpu()
			var calls:=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var triangles:=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			performance_label.text="%d FPS   %.1f ms   ↑%.0f\nCPU %.1f   GPU %.1f ms\n%d DC   %.1fk △" % [Engine.get_frames_per_second(),performance_time*1000./maxi(1,performance_frames),performance_worst*1000.,cpu,gpu,calls,triangles/1000.]
			var movement=host.resident_simulation.movement
			performance_label.tooltip_text=tr("Logic %.1f ms · peak %.1f ms · residents %.1f ms")%[host.perf_game_usec/1000.,host.perf_game_worst_usec/1000.,host.perf_visual_usec/1000.]
			performance_label.tooltip_text+="\n"+tr("Resident routes · Vulkan %d · CPU %d") % [movement.gpu_walks,movement.cpu_walks]
			performance_label.tooltip_text+="\n"+tr("Economy Vulkan batches %d")%host.economy_compute.dispatches
			performance_label.reset_size()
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
	home_margin.hide()
	world_progress.show()
	show_status("")
	layout_menu()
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
	footer.visible=not message.is_empty() or back_button.visible or create_world_button.visible
	if active_page==null:layout_menu()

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

func add_map_preview(parent: Control) -> void:
	var panel:=PanelContainer.new();map_panel=panel
	panel.custom_minimum_size.y=436
	var sunk:=MenuTheme.field();sunk.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel",sunk)
	parent.add_child(panel)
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
	map_preview_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	map_preview_status.add_theme_color_override("font_color",MenuTheme.TEXT_DIM)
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
	renderer_select=OptionButton.new()
	renderer_select.tooltip_text=RenderingServer.get_video_adapter_name()
	for mode: String in [RendererSettings.VULKAN,RendererSettings.VULKAN_BASIC,RendererSettings.OPENGL]:
		renderer_select.add_item(driver_names[mode])
		renderer_select.set_item_metadata(renderer_select.item_count-1,mode)
		if active == mode:renderer_select.select(renderer_select.item_count-1)
	setting_row("Rendering mode",ChoiceRow.of(renderer_select,40,14),tr("Now in use: %s")%str(driver_names.get(active,active))+"\n"+RenderingServer.get_video_adapter_name())
	renderer_apply=add_button(settings_target,"Apply and restart",apply_renderer,true)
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
	var option:=OptionButton.new()
	for choice in choices:
		option.add_item(choice[0]);option.set_item_metadata(option.item_count-1,choice[1])
	option.item_selected.connect(func(_index):apply_graphics_settings(true))
	setting_row(label_text,ChoiceRow.of(option,40,14 if choices.size()>4 else 15));graphics_controls[key]=option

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
	var newest:String=host.SAVE_FILE
	if host.has_autosave():
		load_auto_button.tooltip_text=saved_line(host.SaveShelf.read_card(newest),newest)
	var uduoru_path:String=host.UDUORU_SAVE_FILE
	if FileAccess.file_exists(uduoru_path) or FileAccess.file_exists(uduoru_path+".bak"):
		add_button(shelf_row(tr("Uduoru Pass"),saved_line({},uduoru_path),"tech/bridges"),tr("Load"),host.load_partial.bind(uduoru_path))
	for card:Dictionary in host.SaveShelf.previous_games():
		var town:=str(card.town) if not str(card.town).is_empty() else tr("Previous game")
		add_button(shelf_row(town,saved_line(card,str(card.path)),"tech/literacy"),tr("Load"),host.load_partial.bind(str(card.path)))
	for index in range(1,4):
		var path:=slot_path(index)
		var recovered: Dictionary=host.recoverable_save(path)
		var valid:=not recovered.is_empty()
		var caption:=tr("Slot %d")%index
		var note:=""
		if valid:
			var turn:=floori(float(recovered.data.game.time)/60.0)+1
			var town:=str(host.SaveShelf.describe(recovered.data.game).town)
			if not town.is_empty():caption+=" · "+town
			note=(tr("Turn %d (backup)") if recovered.backup else tr("Turn %d")) % turn
			var day:=saved_day(path)
			if not day.is_empty():note+=" · "+day
		else:
			note=tr("Invalid save") if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") else tr("Empty slot")
		var row:=shelf_row(caption,note,"tech/settlement" if valid else "",valid)
		var write:=add_button(row,"Save",save_slot.bind(index))
		var read:=add_button(row,"Load",load_slot.bind(index))
		# Disabled artwork has smaller margins. Keep the columns aligned.
		for button:Button in [write,read]:
			button.custom_minimum_size.x=maxf(118.0,button.get_combined_minimum_size().x);button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		write.disabled=not can_save
		read.disabled=not valid
	for row:Node in slots.get_children():
		if row.get_child_count()==2:row.get_child(1).size_flags_vertical=Control.SIZE_SHRINK_CENTER;row.get_child(1).custom_minimum_size.x=118

## A save on the shelf: its picture in a ring, the town, below it the turn and the day.
func shelf_row(caption: String,note: String,art: String,full:=true) -> HBoxContainer:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);row.custom_minimum_size.y=74;slots.add_child(row)
	var label:=add_label(row,caption+("\n"+note if not note.is_empty() else ""),16,MenuTheme.TEXT if full else MenuTheme.TEXT_DIM)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.size_flags_vertical=Control.SIZE_FILL
	label.clip_text=true;label.add_theme_constant_override("line_spacing",2)
	var inset:=StyleBoxEmpty.new();inset.content_margin_left=92;label.add_theme_stylebox_override("normal",inset)
	var picture:Texture2D=ActionArt.texture(art) if not art.is_empty() else null
	var style:=MenuTheme.card()
	row.draw.connect(func():
		row.draw_style_box(style,Rect2(Vector2.ZERO,row.size+Vector2(14,0)))
		var ring:=row.size.y+4.0;var at:=Vector2(ring*.5+5.0,row.size.y*.5)
		row.draw_circle(at,ring*.40,Color("0b1826"),true,-1.0,true)
		if picture!=null:
			var cut:=minf(picture.get_width(),picture.get_height())
			var points:=PackedVector2Array();var uv:=PackedVector2Array()
			for i in 40:
				var ray:=Vector2.from_angle(TAU*i/40.0);points.append(at+ray*ring*.395)
				uv.append(Vector2(.5,.46)+ray*cut*.45/picture.get_size())
			row.draw_colored_polygon(points,Color.WHITE,uv,picture)
		row.draw_texture_rect(MenuTheme.Gilt.kit("ring"),Rect2(at-Vector2.ONE*ring*.5,Vector2.ONE*ring),false,Color.WHITE if full else Color(1,1,1,.55)))
	return row

static func saved_day(path: String) -> String:
	var stamp:=FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else FileAccess.get_modified_time(path+".bak") if FileAccess.file_exists(path+".bak") else 0
	if stamp<=0:return ""
	var at:=Time.get_datetime_dict_from_unix_time(stamp+int(Time.get_time_zone_from_system().bias)*60)
	return "%02d.%02d.%d %02d:%02d"%[at.day,at.month,at.year,at.hour,at.minute]

func saved_line(card: Dictionary,path: String) -> String:
	var parts:=PackedStringArray()
	if int(card.get("turn",0))>0:parts.append(tr("Turn %d")%int(card.turn))
	var day:=saved_day(path)
	if not day.is_empty():parts.append(day)
	return " · ".join(parts)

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
	performance_label=Label.new();performance_label.text="FPS --";performance_label.visible=false;performance_label.mouse_filter=Control.MOUSE_FILTER_PASS
	performance_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT);performance_label.offset_left=8;performance_label.grow_vertical=Control.GROW_DIRECTION_BOTH
	performance_label.add_theme_font_size_override("font_size",11);performance_label.add_theme_color_override("font_color",Color("d7efdd"))
	performance_label.add_theme_stylebox_override("normal",MenuTheme.card("normal",7,4));performance_layer.add_child(performance_label)
