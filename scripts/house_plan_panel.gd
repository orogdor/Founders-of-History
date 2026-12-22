extends Control

const ActionArt=preload("res://scripts/ui_action_art.gd")
const Canvas=preload("res://scripts/house_plan_canvas.gd")
const Preview=preload("res://scripts/house_plan_preview.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const HeritageTypes=preload("res://scripts/heritage_types.gd")
const Defaults=preload("res://data/house_default_designs.json")
const Catalog=preload("res://data/house_editor_catalog.json")
const Geometry=preload("res://scripts/house_plan_geometry.gd")
const Survey=preload("res://scripts/house_plan_survey.gd")
const EconomyData=preload("res://data/economy.json")
const ITEM_LABELS={"fire":"Hearth","bed":"Bed","basket":"Basket","bench":"Bench","table":"Table","shelf":"Shelf","jar":"Clay pot","post":"Wooden post","periodMeal":"Eating place","periodHearthKit":"Hearth gear","periodGarden":"Water vessels","periodSeat":"Low bench","periodPantry":"Food shelf","periodDrying":"Drying rack","periodCargo":"Goods stock","net":"Fishing net","rack":"Rack","fish":"Fish","logs":"Logs","barrel":"Barrel","grain":"Grain","hay":"Hay","hide":"Leather","loom":"Loom","well":"Well","anvil":"Anvil","kiln":"Oven","oven":"Bread oven","forge":"Smithy","furnace":"Smelting furnace","bookshelf":"Bookshelf","chest":"Chest","tower":"Watchtower","boat":"Boat"}
const WALL_LABELS={"clay":"Clay","weave":"Wattle","stone":"Stone","wood":"Wood","bamboo":"Bamboo","turf":"Turf mound","mudbrick":"Mud brick","cutstone":"Cut stone","plank":"Boarding","cyclopean":"Wall of large stones","fresco":"Fresco","limestone":"Limestone","stave":"Upright log","prestigePlaster":"Decorated plaster","brick":"Brick","plaster":"Plaster","halftimber":"Half-timbering","marble":"Marble","reticulatum":"Opus reticulatum","romanbrick":"Roman brick"}
const WALL_TEXTURES={"clay":"atlas-clay","weave":"atlas-weave","stone":"atlas-stone","wood":"atlas-wood","turf":"proc-sod","mudbrick":"proc-mudbrick","cutstone":"proc-cutstone","plank":"proc-plank","cyclopean":"proc-cyclopean","fresco":"proc-fresco","limestone":"proc-limestone","brick":"proc-brick","plaster":"proc-plaster","marble":"proc-marble","reticulatum":"proc-reticulatum","romanbrick":"proc-romanbrick"}
const TOOL_GROUPS={"build-wall":"outer","build-open":"outer","plot":"area","pier":"area","yard":"outer","rail":"fence","palisadeLine":"fence","stoneLine":"fence","highStone":"fence","rampart":"fence","gateLine":"fence","rect":"outer","round":"outer","line":"outer","partition":"inner","paintWall":"inner","door":"door","window":"window","item":"items","move":"items","erase":"items"}
const TOOL_IMAGES={"catalogue-back":"back","build-wall":"build-wall","build-open":"build-open","plot":"plot","yard":"yard","rail":"rail","palisadeLine":"palisadeLine","stoneLine":"stoneLine","highStone":"highStone","rampart":"rampart","gateLine":"gateLine","rect":"rect","round":"round","line":"line","partition":"partition","paintWall":"paintWall","door":"door-hide","window":"window-hole","item":"basket","move":"move","erase":"erase"}
signal accepted(design: Dictionary)
signal cancelled
signal reset_requested
var canvas: Control
var preview: SubViewportContainer
var status: Label
var title_label: Label
var reset_button: Button
var walk_button: Button
var tool_buttons: Dictionary={}
var category_buttons: Dictionary={}
var selected_category:="outer"
var pier_available:=false
const ERA_NAMES := ["Stone Age","Bronze Age","Iron Age","Medieval","Renaissance","Industrial Age","Modern Age"]
const ERA_NUMBERS := ["I","II","III","IV","V","VI","VII"]
const ERA_ART := [
 "res://assets/house_designer/era-stone.webp","res://assets/house_designer/era-bronze.webp","res://assets/house_designer/era-iron.webp",
 "res://assets/ui/tech/medieval_crafts.webp","res://assets/ui/tech/navigation.webp","res://assets/ui/tech/industrialization.webp","res://assets/ui/tech/modernity.webp",
]
const HOUSE_DESCRIPTIONS := [
 "Round house with a hearth and a sleeping bench along the wall.",
 "Plastered family home with a low storeroom and a walled stone yard.",
 "Roman home with an atrium and a stone mosaic.",
 "Longhouse with sleeping platforms, a hearth and a loom.",
 "19th-century home with board cladding and a veranda.",
 "Brick workers' housing with stoves and chimneys.",
 "Home with concrete, a timber facade and panoramic windows.",
]
var era:=0
var item_choices: OptionButton
var style_choices: OptionButton
var wall_choices: OptionButton
var build_choices: OptionButton
var base_choices: OptionButton
var porch_choices: OptionButton
var column_choices: OptionButton
var field_options: HBoxContainer
var field_edge_choices: OptionButton
var field_crop_choices: OptionButton
var roof_choices: OptionButton
var roof_form_choices: OptionButton
var height_choices: HSlider
var wall_height_choices: HSlider
var snap_button:CheckButton
var measurements: Label
var estimate_label: Label
var controls_panel: HFlowContainer
var options_panel: HFlowContainer
var card_scroll: ScrollContainer
var card_row: HBoxContainer
var card_previous: Button
var card_next: Button
var tool_cards_row: HBoxContainer
var choice_cards: Array[Button]=[]
var dock_panel: PanelContainer
var ledger: PanelContainer
var ledger_text: Label
var stage_ref: Control
var overview_button: Button
var mobile_ledger_open:=false
var building_name:=""
var mini_frame: PanelContainer
var mini_preview: SubViewportContainer
var mini_plan: Control
var mini_title_label: Label
var roof_overlay: PanelContainer
var preview_roof_height: HSlider
var preview_wall_height: HSlider
var preview_roof_label: Label
var preview_wall_label: Label
var floor_background: Panel
var more_actions: HFlowContainer
var more_actions_button: Button
var walk_pad: GridContainer
var walk_pad_buttons: Dictionary={}
var layout_ref: VBoxContainer
var header_brand: Label
var resource_strip: HBoxContainer
var resource_widgets: Dictionary={}
var category_scroll: ScrollContainer
var toolbar_ref: HBoxContainer
var catalogue_title: Label
var catalogue_kind_scroll: ScrollContainer
var catalogue_kind_row: HBoxContainer
var catalogue_open:=false
var catalogue_filter:=""
var catalogue_buttons: Dictionary={}
var embedded_id:=""
var embedded_name:=""
var design_drafts: Dictionary={}
var last_of_era: Dictionary={}
var mode_move: Button
var mode_erase: Button
var option_groups: Dictionary={}
var save_button: Button
var installation_check:Callable
var close_button: Button
var era_images: Array[TextureRect]=[]
var era_labels: Array[Label]=[]
var footer_spacer: Control
var map_overlay: Control
var selection_overlay: Control
var portrait_view: TextureRect
var portrait_title: Label
var map_face_button: Button
var view_tools: HBoxContainer
var era_bar: HBoxContainer
var era_buttons: Array[Button]=[]
var floor_bar_ref: HBoxContainer
var floor_controls: Array[Button]=[]
var floor_add_button: Button
var floor_copy_button: Button
var floor_remove_button: Button
var ledger_body: VBoxContainer
var ledger_header_button: Button
var ledger_portrait: TextureRect
var ledger_name: Label
var ledger_kind: Label
var ledger_toggle_mark: Label
var ledger_description: Label
var ledger_expanded:=true
var ledger_small_mode:=false
var view_caption: Label
var web_map_buttons: Array[Button]=[]
var web_selection_buttons: Array[Button]=[]

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
 var background:=ColorRect.new();background.color=Color("101820");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 var root_theme:=Theme.new();var serif:=SystemFont.new();serif.font_names=PackedStringArray(["Georgia","DejaVu Serif","serif"]);root_theme.default_font=serif;root_theme.default_font_size=14;theme=root_theme
 var layout:=VBoxContainer.new();layout_ref=layout;layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(layout)
 var header:=PanelContainer.new();header.custom_minimum_size.y=50;var header_style:=StyleBoxTexture.new();header_style.texture=load("res://assets/house_designer/web-header-art.webp");header_style.content_margin_left=5;header_style.content_margin_right=8;header_style.content_margin_top=3;header_style.content_margin_bottom=7;header.add_theme_stylebox_override("panel",header_style);layout.add_child(header)
 var top:=HFlowContainer.new();top.add_theme_constant_override("h_separation",4);header.add_child(top)
 var actions:=HFlowContainer.new();more_actions=actions;actions.add_theme_constant_override("h_separation",4);actions.visible=false;layout.add_child(actions)
 var brand_group:=HBoxContainer.new();brand_group.add_theme_constant_override("separation",5);top.add_child(brand_group)
 var shield:=TextureRect.new();shield.texture=preload("res://assets/ui/founders_shield.tres");shield.custom_minimum_size=Vector2(32,32);shield.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;shield.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;brand_group.add_child(shield)
 header_brand=Label.new();header_brand.text="Founders of History";header_brand.add_theme_color_override("font_color",Color("f0d79d"));header_brand.mouse_filter=Control.MOUSE_FILTER_IGNORE;brand_group.add_child(header_brand)
 title_label=Label.new();title_label.add_theme_color_override("font_color",Color("f0d79d"));title_label.add_theme_font_size_override("font_size",18);title_label.mouse_filter=Control.MOUSE_FILTER_IGNORE;var title_center:=CenterContainer.new();title_center.mouse_filter=Control.MOUSE_FILTER_IGNORE;header.add_child(title_center);title_center.add_child(title_label)
 measurements=Label.new();top.add_child(measurements)
 estimate_label=Label.new();estimate_label.tooltip_text="Designer's material estimate";estimate_label.visible=false;top.add_child(estimate_label)
 resource_strip=HBoxContainer.new();resource_strip.add_theme_constant_override("separation",4);top.add_child(resource_strip);top.move_child(resource_strip,1)
 for key in ["wood","stone","clay","reed","plank","cutstone","bronze","iron"]:
  var row:=HBoxContainer.new();row.add_theme_constant_override("separation",2);resource_strip.add_child(row)
  var icon:=TextureRect.new();icon.texture=load("res://assets/house_designer/icon-"+key+".webp");icon.custom_minimum_size=Vector2(22,22);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;row.add_child(icon)
  var count:=Label.new();count.add_theme_font_size_override("font_size",13);count.add_theme_color_override("font_color",Color("f6e7c3"));row.add_child(count);resource_widgets[key]={"row":row,"icon":icon,"label":count}
 overview_button=make_button(actions,"Overview",func():mobile_ledger_open=not mobile_ledger_open;update_stage_layout())
 make_button(actions,"Plan / 3D",func():toggle_preview())
 walk_button=make_button(actions,"Walk",func():toggle_walk())
 make_button(actions,"+",func():zoom_view(1.25))
 make_button(actions,"−",func():zoom_view(0.8))
 make_button(actions,"Whole plan",func():reset_view())
 make_button(actions,"Roof on / off",toggle_roof)
 var floor_one:=make_button(actions,"1st floor",func():select_floor(0))
 var floor_two:=make_button(actions,"2nd floor",func():select_floor(1))
 var floor_add:=make_button(actions,"Add floor 2",func():
  if canvas.add_floor():select_floor(1);status.text="Draw the walls of the second floor."
  else:status.text="A second floor cannot be added right now.")
 floor_one.toggle_mode=true;floor_two.toggle_mode=true;floor_controls=[floor_one,floor_two];floor_add_button=floor_add
 floor_copy_button=make_button(actions,"Copy walls",func():canvas.copy_floor_walls())
 floor_remove_button=make_button(actions,"Remove floor",func():canvas.remove_floor())
 make_button(actions,"Undo",func():restore_history(false))
 make_button(actions,"Redo",func():restore_history(true))
 snap_button=CheckButton.new();snap_button.text="Grid";snap_button.button_pressed=true;snap_button.toggled.connect(func(v):canvas.snap_on=v);actions.add_child(snap_button)
 reset_button=make_button(actions,"Restore original",func():reset_requested.emit();queue_free())
 make_button(actions,"Restore the sample",func():reset_design())
 var top_spacer:=Control.new();top_spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(top_spacer)
 more_actions_button=make_button(top,"☰",func():actions.visible=not actions.visible)
 more_actions_button.custom_minimum_size.x=42
 more_actions_button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
 save_button=make_button(top,"Save",save_current_design)
 close_button=make_button(top,"Close",func():cancelled.emit();queue_free())
 var stage:=Control.new();stage_ref=stage;stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stage.size_flags_vertical=Control.SIZE_EXPAND_FILL;layout.add_child(stage)
 canvas=Canvas.new();canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);stage.add_child(canvas)
 preview=Preview.new();preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);preview.visible=false;stage.add_child(preview)
 floor_background=Panel.new();floor_background.mouse_filter=Control.MOUSE_FILTER_IGNORE;var floor_style:=StyleBoxFlat.new();floor_style.bg_color=Color("102237ef");floor_style.border_color=Color("9e8158");floor_style.set_border_width_all(1);floor_style.set_corner_radius_all(8);floor_background.add_theme_stylebox_override("panel",floor_style);stage.add_child(floor_background)
 var floor_bar:=HBoxContainer.new();floor_bar_ref=floor_bar;floor_bar.set_anchors_preset(Control.PRESET_CENTER_TOP);floor_bar.offset_left=-145;floor_bar.offset_right=145;floor_bar.offset_top=12;floor_bar.offset_bottom=52;stage.add_child(floor_bar)
 floor_bar.alignment=BoxContainer.ALIGNMENT_CENTER
 for button in [floor_one,floor_two,floor_add,floor_copy_button,floor_remove_button]:button.reparent(floor_bar);style_floor_button(button)
 ledger=PanelContainer.new();ledger.position=Vector2(12,12);ledger.custom_minimum_size=Vector2(190,0);stage.add_child(ledger)
 var ledger_style:=StyleBoxFlat.new();ledger_style.bg_color=Color("102337");ledger_style.border_color=Color("a18452");ledger_style.set_border_width_all(1);ledger_style.set_corner_radius_all(7)
 ledger_style.content_margin_left=12;ledger_style.content_margin_right=12;ledger_style.content_margin_top=10;ledger_style.content_margin_bottom=10
 ledger.add_theme_stylebox_override("panel",ledger_style)
 var ledger_content:=VBoxContainer.new();ledger.add_child(ledger_content)
 ledger_header_button=Button.new();ledger_header_button.flat=true;ledger_header_button.pressed.connect(func():ledger_expanded=not ledger_expanded;refresh_ledger());ledger_content.add_child(ledger_header_button)
 var ledger_head:=HBoxContainer.new();ledger_head.mouse_filter=Control.MOUSE_FILTER_IGNORE;ledger_header_button.add_child(ledger_head);ledger_head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 ledger_portrait=TextureRect.new();ledger_portrait.custom_minimum_size=Vector2(42,42);ledger_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;ledger_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;ledger_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE;ledger_head.add_child(ledger_portrait)
 var ledger_titles:=VBoxContainer.new();ledger_titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ledger_titles.mouse_filter=Control.MOUSE_FILTER_IGNORE;ledger_head.add_child(ledger_titles)
 ledger_name=Label.new();ledger_name.add_theme_color_override("font_color",Color("f0d18a"));ledger_name.add_theme_font_size_override("font_size",16);ledger_titles.add_child(ledger_name)
 ledger_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 ledger_kind=Label.new();ledger_kind.add_theme_color_override("font_color",Color("bfa676"));ledger_kind.add_theme_font_size_override("font_size",11);ledger_titles.add_child(ledger_kind)
 ledger_toggle_mark=Label.new();ledger_toggle_mark.add_theme_color_override("font_color",Color("f0d18a"));ledger_toggle_mark.mouse_filter=Control.MOUSE_FILTER_IGNORE;ledger_head.add_child(ledger_toggle_mark)
 ledger_header_button.custom_minimum_size.y=46
 ledger_body=VBoxContainer.new();ledger_body.size_flags_vertical=Control.SIZE_EXPAND_FILL;ledger_content.add_child(ledger_body)
 ledger_description=Label.new();ledger_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ledger_description.add_theme_color_override("font_color",Color("e2d3b0"));ledger_description.add_theme_font_size_override("font_size",12);ledger_body.add_child(ledger_description)
 var ledger_scroll:=ScrollContainer.new();ledger_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;ledger_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;ledger_body.add_child(ledger_scroll)
 ledger_text=Label.new();ledger_text.add_theme_font_size_override("font_size",12);ledger_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ledger_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ledger_text.mouse_filter=Control.MOUSE_FILTER_IGNORE;ledger_scroll.add_child(ledger_text)
 mini_frame=PanelContainer.new();mini_frame.set_anchors_preset(Control.PRESET_TOP_RIGHT);mini_frame.offset_left=-235;mini_frame.offset_right=-12;mini_frame.offset_top=12;mini_frame.offset_bottom=220;mini_frame.add_theme_stylebox_override("panel",editor_panel_style());stage.add_child(mini_frame)
 var mini_box:=VBoxContainer.new();mini_frame.add_child(mini_box)
 var mini_title:=Label.new();mini_title_label=mini_title;mini_title.text="3D preview";mini_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;mini_box.add_child(mini_title)
 mini_preview=Preview.new();mini_preview.size_flags_vertical=Control.SIZE_EXPAND_FILL;mini_box.add_child(mini_preview)
 mini_plan=load("res://scripts/house_plan_minimap.gd").new();mini_plan.size_flags_vertical=Control.SIZE_EXPAND_FILL;mini_plan.visible=false;mini_box.add_child(mini_plan)
 walk_pad=GridContainer.new();walk_pad.columns=3;walk_pad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);walk_pad.offset_left=-170;walk_pad.offset_right=-12;walk_pad.offset_top=-120;walk_pad.offset_bottom=-12;walk_pad.visible=false;stage.add_child(walk_pad)
 for entry in [["",Vector2.ZERO],["▲",Vector2(0,1)],["",Vector2.ZERO],["◀",Vector2(-1,0)],["▼",Vector2(0,-1)],["▶",Vector2(1,0)]]:
  if entry[0]=="":var spacer:=Control.new();spacer.custom_minimum_size=Vector2(48,48);walk_pad.add_child(spacer);continue
  var button:=Button.new();button.text=entry[0];button.custom_minimum_size=Vector2(48,48);walk_pad.add_child(button);walk_pad_buttons[entry[0]]=button
  var direction:Vector2=entry[1]
  button.button_down.connect(func():
   if preview.walking:preview.walk_pad_input+=direction)
  button.button_up.connect(func():
   if preview.walking:preview.walk_pad_input-=direction)
 preview.walking_changed.connect(func(active):
  walk_pad.visible=active
  update_roof_overlay())
 roof_overlay=PanelContainer.new();roof_overlay.set_anchors_preset(Control.PRESET_TOP_RIGHT);roof_overlay.offset_left=-225;roof_overlay.offset_right=-12;roof_overlay.offset_top=225;roof_overlay.offset_bottom=330;var roof_style:=StyleBoxFlat.new();roof_style.bg_color=Color("102337ef");roof_style.border_color=Color("927449");roof_style.set_border_width_all(1);roof_style.set_corner_radius_all(5);roof_style.content_margin_left=11;roof_style.content_margin_right=11;roof_style.content_margin_top=6;roof_style.content_margin_bottom=6;roof_overlay.add_theme_stylebox_override("panel",roof_style);roof_overlay.visible=false;stage.add_child(roof_overlay)
 var height_box:=VBoxContainer.new();roof_overlay.add_child(height_box)
 var roof_label_3d:=Label.new();preview_roof_label=roof_label_3d;roof_label_3d.text="Roof height";height_box.add_child(roof_label_3d)
 preview_roof_height=HSlider.new();preview_roof_height.min_value=60;preview_roof_height.max_value=150;preview_roof_height.step=5;preview_roof_height.modulate=Color("e6c27c");preview_roof_height.value_changed.connect(func(v):height_choices.value=v);height_box.add_child(preview_roof_height)
 var wall_label_3d:=Label.new();preview_wall_label=wall_label_3d;wall_label_3d.text="Wall height";height_box.add_child(wall_label_3d)
 preview_wall_height=HSlider.new();preview_wall_height.min_value=80;preview_wall_height.max_value=160;preview_wall_height.step=5;preview_wall_height.modulate=Color("e6c27c");preview_wall_height.value_changed.connect(func(v):wall_height_choices.value=v);height_box.add_child(preview_wall_height)
 stage.resized.connect(update_stage_layout)
 canvas.changed.connect(func(value):
  update_measurements(canvas.current_plan())
  preview.set_active_floor(canvas.active_floor)
  sync_floor_controls()
  sync_options_from_plan()
  mini_preview.show_design(value);mini_plan.show_design(canvas.current_plan())
  if preview.visible:preview.show_design(value))
 var dock_center:=CenterContainer.new();layout.add_child(dock_center)
 var dock:=PanelContainer.new();dock_panel=dock;dock.custom_minimum_size.x=710;var dock_style:=editor_panel_style();dock_style.content_margin_left=10;dock_style.content_margin_right=10;dock.add_theme_stylebox_override("panel",dock_style);dock_center.add_child(dock)
 var dock_contents:=VBoxContainer.new();dock.add_child(dock_contents)
 status=Label.new();status.text="Choose a tool and draw on the plan.";status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.add_theme_font_size_override("font_size",12);var hint_style:=StyleBoxFlat.new();hint_style.bg_color=Color("102337");hint_style.border_color=Color("927449");hint_style.set_border_width_all(1);hint_style.set_corner_radius_all(4);status.add_theme_stylebox_override("normal",hint_style);stage_ref.add_child(status);status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);status.offset_left=-250;status.offset_right=250;status.offset_top=-34;status.offset_bottom=-6
 canvas.message.connect(func(text):status.text=text)
 var toolbar:=HBoxContainer.new();toolbar_ref=toolbar;toolbar.add_theme_constant_override("separation",3);dock_contents.add_child(toolbar)
 category_scroll=preload("res://scripts/house_touch_scroll.gd").new();category_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;category_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;category_scroll.custom_minimum_size.y=35;category_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;toolbar.add_child(category_scroll)
 var categories:=HBoxContainer.new();categories.add_theme_constant_override("separation",3);category_scroll.add_child(categories)
 for category in [["area","Building area"],["fence","Fences"],["outer","Outer walls"],["inner","Inner walls"],["door","Doors"],["window","Windows"],["style","House type"],["settings","Roof"],["facade","Facade"],["items","Furnishings"]]:
  var tab=make_button(categories,category[1],select_category.bind(category[0]));tab.toggle_mode=true;category_buttons[category[0]]=tab
 mode_move=make_button(toolbar,"",func():select_mode("move"));mode_move.tooltip_text="Move items";mode_move.toggle_mode=true;mode_move.icon=load("res://assets/house_designer/web_cards/move.png");mode_move.expand_icon=true;mode_move.custom_minimum_size=Vector2(34,34)
 mode_erase=make_button(toolbar,"",func():select_mode("erase"));mode_erase.tooltip_text="Delete";mode_erase.toggle_mode=true;mode_erase.icon=load("res://assets/house_designer/web_cards/erase.png");mode_erase.expand_icon=true;mode_erase.custom_minimum_size=Vector2(34,34)
 catalogue_title=Label.new();catalogue_title.visible=false;catalogue_title.add_theme_color_override("font_color",Color("f0d18a"));dock_contents.add_child(catalogue_title)
 catalogue_kind_scroll=preload("res://scripts/house_touch_scroll.gd").new();catalogue_kind_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;catalogue_kind_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;catalogue_kind_scroll.custom_minimum_size.y=30;catalogue_kind_scroll.visible=false;dock_contents.add_child(catalogue_kind_scroll)
 catalogue_kind_row=HBoxContainer.new();catalogue_kind_scroll.add_child(catalogue_kind_row)
 card_row=HBoxContainer.new();dock_contents.add_child(card_row)
 card_previous=make_button(card_row,"‹",func():card_scroll.scroll_horizontal=maxi(0,card_scroll.scroll_horizontal-200));card_previous.custom_minimum_size=Vector2(23,90)
 card_scroll=preload("res://scripts/house_touch_scroll.gd").new();card_scroll.custom_minimum_size.y=136;card_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;card_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;card_row.add_child(card_scroll)
 card_next=make_button(card_row,"›",func():card_scroll.scroll_horizontal+=200);card_next.custom_minimum_size=Vector2(23,90)
 var tools:=HBoxContainer.new();tool_cards_row=tools;card_scroll.add_child(tools)
 for entry in [["build-wall","Walled building"],["build-open","Open hall"],["plot","Building area"],["pier","Pier"],["rect","Rectangle"],["round","Round"],["line","Free-standing wall"],["yard","Yard"],["rail","Fence"],["palisadeLine","Palisade"],["stoneLine","Stone fence"],["highStone","High stone wall"],["rampart","Earth bank"],["gateLine","Gate"],["partition","Inner wall"],["paintWall","Wall material"],["door","Door"],["window","Window"],["item","Item"],["move","Move"],["erase","Delete"]]:
  var button=make_tool_card(tools,entry[0],entry[1]);tool_buttons[entry[0]]=button
 controls_panel=HFlowContainer.new();dock_contents.add_child(controls_panel)
 style_choices=OptionButton.new();style_choices.custom_minimum_size.x=135;style_choices.item_selected.connect(func(i):
  if canvas.tool=="paintWall":canvas.wall_brush=str(style_choices.get_item_metadata(i))
  else:canvas.style=str(style_choices.get_item_metadata(i)))
 controls_panel.add_child(style_choices)
 item_choices=OptionButton.new();item_choices.custom_minimum_size.x=160;item_choices.item_selected.connect(func(i):canvas.item_type=item_choices.get_item_metadata(i);select_tool("item"));controls_panel.add_child(item_choices)
 options_panel=HFlowContainer.new();dock_contents.add_child(options_panel)
 var options:=options_panel
 var build_label:=Label.new();build_label.text="Structure type";options.add_child(build_label)
 build_choices=OptionButton.new();build_choices.item_selected.connect(func(i):set_design_value("build",build_choices.get_item_metadata(i)));options.add_child(build_choices)
 var wall_label:=Label.new();wall_label.text="Wall";options.add_child(wall_label)
 wall_choices=OptionButton.new();wall_choices.item_selected.connect(func(i):set_design_value("wallStyle",wall_choices.get_item_metadata(i)));options.add_child(wall_choices)
 var form_label:=Label.new();form_label.text="Roof shape";options.add_child(form_label)
 roof_form_choices=OptionButton.new();roof_form_choices.item_selected.connect(func(i):set_design_value("roofForm",roof_form_choices.get_item_metadata(i)));options.add_child(roof_form_choices)
 var roof_label:=Label.new();roof_label.text="Roof membrane";options.add_child(roof_label)
 roof_choices=OptionButton.new();roof_choices.item_selected.connect(func(i):set_design_value("roofMat",roof_choices.get_item_metadata(i)));options.add_child(roof_choices)
 var base_label:=Label.new();base_label.text="Base";options.add_child(base_label)
 base_choices=OptionButton.new();base_choices.item_selected.connect(func(i):set_design_value("base",base_choices.get_item_metadata(i)));options.add_child(base_choices)
 var porch_label:=Label.new();porch_label.text="Canopy";options.add_child(porch_label)
 porch_choices=OptionButton.new();porch_choices.item_selected.connect(func(i):set_design_value("porch",porch_choices.get_item_metadata(i)));options.add_child(porch_choices)
 var column_label:=Label.new();column_label.text="Columns";options.add_child(column_label)
 column_choices=OptionButton.new();column_choices.item_selected.connect(func(i):set_design_value("columns",column_choices.get_item_metadata(i)));options.add_child(column_choices)
 field_options=HBoxContainer.new();options.add_child(field_options)
 var field_edge_label:=Label.new();field_edge_label.text="Field edge";field_options.add_child(field_edge_label)
 field_edge_choices=OptionButton.new();field_edge_choices.item_selected.connect(func(i):set_field_value("edge",field_edge_choices.get_item_metadata(i)));field_options.add_child(field_edge_choices)
 var field_crop_label:=Label.new();field_crop_label.text="Grain";field_options.add_child(field_crop_label)
 field_crop_choices=OptionButton.new();field_crop_choices.item_selected.connect(func(i):set_field_value("crop",field_crop_choices.get_item_metadata(i)));field_options.add_child(field_crop_choices)
 var rise_label:=Label.new();rise_label.text="Roof height";options.add_child(rise_label)
 height_choices=HSlider.new();height_choices.min_value=60;height_choices.max_value=150;height_choices.step=5;height_choices.custom_minimum_size.x=100;height_choices.value_changed.connect(func(v):set_design_value("roofHeight",v));options.add_child(height_choices)
 var wall_height_label:=Label.new();wall_height_label.text="Wall height";options.add_child(wall_height_label)
 wall_height_choices=HSlider.new();wall_height_choices.min_value=80;wall_height_choices.max_value=160;wall_height_choices.step=5;wall_height_choices.custom_minimum_size.x=100;wall_height_choices.value_changed.connect(func(v):set_design_value("wallScale",v));options.add_child(wall_height_choices)
 option_groups["roof"]=[form_label,roof_form_choices,roof_label,roof_choices,rise_label,height_choices,wall_height_label,wall_height_choices]
 option_groups["facade"]=[build_label,build_choices,wall_label,wall_choices,base_label,base_choices,porch_label,porch_choices,column_label,column_choices]
 select_category("outer");select_tool("rect")
 setup_web_hud();call_deferred("update_stage_layout")

func style_floor_button(button: Button) -> void:
 style_web_button(button)
 for key in ["normal","hover","pressed","hover_pressed","disabled"]:
  var box=button.get_theme_stylebox(key)
  if box is StyleBoxFlat:box.set_corner_radius_all(5);box.content_margin_left=5;box.content_margin_right=5
 if button==floor_add_button:
  button.add_theme_stylebox_override("normal",button.get_theme_stylebox("pressed"));button.add_theme_color_override("font_color",Color("2b180c"))
 button.add_theme_font_size_override("font_size",12)

# A second full footer row leaves no drawing area at phone landscape
# heights. Share one row between the two previews and the scrolling cards.
func short_landscape() -> bool:
 return size.x>=560 and size.y<655 and size.x>size.y

func update_card_dimensions(narrow: bool) -> void:
 if card_scroll==null:return
 var short:=short_landscape() or (size.x<560 and size.y<760)
 card_scroll.custom_minimum_size.y=100 if short else 132 if narrow else 136
 var cards:Array=[];cards.append_array(tool_buttons.values());cards.append_array(choice_cards)
 for card in cards:
  if not is_instance_valid(card):continue
  card.custom_minimum_size=Vector2(101,100) if short else Vector2(88,120) if narrow else Vector2(100,128)
  if card.has_meta("card_caption"):
   var caption:Label=card.get_meta("card_caption")
   caption.offset_top=-32 if short else -37
   caption.add_theme_constant_override("line_spacing",-3 if short else -1)
   caption.add_theme_font_size_override("font_size",10 if short else 11)
  if card.has_meta("card_picture"):
   var picture:TextureRect=card.get_meta("card_picture");picture.offset_bottom=58 if short else 61 if narrow else 82

func refresh_ledger() -> void:
 if not is_instance_valid(ledger_body):return
 ledger_body.visible=ledger_expanded
 ledger_description.visible=ledger_expanded and not ledger_small_mode
 ledger_toggle_mark.text="−" if ledger_expanded else "+"
 ledger_header_button.tooltip_text="Hide the building overview" if ledger_expanded else "Open the building overview"
 fit_ledger.call_deferred()

func style_web_button(button: Button) -> void:
 var normal:=StyleBoxFlat.new();normal.bg_color=Color("112638");normal.border_color=Color("aa874f");normal.set_border_width_all(1);normal.set_corner_radius_all(18);normal.content_margin_left=9;normal.content_margin_right=9;normal.content_margin_top=3;normal.content_margin_bottom=3
 var hover:StyleBoxFlat=normal.duplicate();hover.bg_color=Color("27445c");hover.border_color=Color("e8c47e")
 var selected:StyleBoxFlat=normal.duplicate();selected.bg_color=Color("e2c995");selected.border_color=Color("f2d39a")
 button.add_theme_stylebox_override("normal",normal);button.add_theme_stylebox_override("hover",hover);button.add_theme_stylebox_override("pressed",selected);button.add_theme_stylebox_override("hover_pressed",selected);button.add_theme_stylebox_override("disabled",normal)
 button.add_theme_color_override("font_color",Color("f0dfb8"));button.add_theme_color_override("font_hover_color",Color("fff1cb"));button.add_theme_color_override("font_pressed_color",Color("2b180c"));button.add_theme_color_override("font_hover_pressed_color",Color("2b180c"));button.add_theme_color_override("font_disabled_color",Color("a99977"))

func web_art(parent: Node,path: String) -> TextureRect:
 var art:=TextureRect.new();art.texture=load(path);art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_SCALE;art.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(art);return art

func web_orb(parent: Node,glyph: String,tip: String,action: Callable,x:float,y:float,diameter:float) -> Button:
 var button:=Button.new();button.text=glyph;button.tooltip_text=tip;button.accessibility_name=tip;button.focus_mode=Control.FOCUS_ALL;button.flat=true;button.add_theme_font_size_override("font_size",18);button.add_theme_color_override("font_color",Color("eacb86"));button.add_theme_color_override("font_hover_color",Color("fff2c4"));button.pressed.connect(action);button.set_meta("web_x",x);button.set_meta("web_y",y);button.set_meta("web_diameter",diameter);parent.add_child(button);return button

func set_web_orb_icon(button: Button,path: String) -> void:
 button.text="";button.icon=load(path);button.expand_icon=true;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER

func setup_web_hud() -> void:
 footer_spacer=Control.new();footer_spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE;layout_ref.add_child(footer_spacer)
 var foot:=TextureRect.new();foot.texture=load("res://assets/house_designer/web-footer-art.webp");foot.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;foot.stretch_mode=TextureRect.STRETCH_SCALE;foot.mouse_filter=Control.MOUSE_FILTER_IGNORE;foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);foot.offset_top=-24;add_child(foot)
 map_overlay=Control.new();map_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(map_overlay);web_art(map_overlay,"res://assets/house_designer/web-map-art.webp")
 mini_frame.reparent(map_overlay);mini_frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new());mini_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
 mini_title_label.reparent(map_overlay);mini_title_label.mouse_filter=Control.MOUSE_FILTER_IGNORE;mini_title_label.add_theme_color_override("font_color",Color("f4d899"));mini_title_label.add_theme_font_size_override("font_size",12)
 var mask:=ShaderMaterial.new();mask.shader=load("res://scripts/house_ui_circle.gdshader");mini_preview.material=mask
 map_face_button=Button.new();map_face_button.flat=true;map_face_button.focus_mode=Control.FOCUS_NONE;map_face_button.tooltip_text="Switch between the plan and the 3D view";map_face_button.pressed.connect(toggle_preview);map_overlay.add_child(map_face_button)
 web_map_buttons.append(web_orb(map_overlay,"◉","Plan / 3D",toggle_preview,0.198,0.165,0.21))
 web_map_buttons.append(web_orb(map_overlay,"+","Zoom in",func():zoom_view(1.25),0.422,0.138,0.136))
 web_map_buttons.append(web_orb(map_overlay,"−","Zoom out",func():zoom_view(0.8),0.61,0.165,0.136))
 web_map_buttons.append(web_orb(map_overlay,"⌖","Whole plan",reset_view,0.77,0.253,0.136))
 web_map_buttons.append(web_orb(map_overlay,"↔","Dimensions",func():canvas.show_dimensions=not canvas.show_dimensions;canvas.queue_redraw(),0.858,0.426,0.136))
 web_map_buttons.append(web_orb(map_overlay,"▦","Grid",func():snap_button.button_pressed=not snap_button.button_pressed,0.858,0.606,0.136))
 for pair in [[0,"eye"],[1,"zoomIn"],[2,"zoomOut"],[3,"center"]]:set_web_orb_icon(web_map_buttons[pair[0]],"res://assets/house_designer/icon-"+pair[1]+".webp")
 selection_overlay=Control.new();selection_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(selection_overlay);web_art(selection_overlay,"res://assets/house_designer/web-selection-art.webp")
 portrait_view=TextureRect.new();portrait_view.texture=mini_preview.viewport.get_texture();portrait_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait_view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;var portrait_mask:=ShaderMaterial.new();portrait_mask.shader=load("res://scripts/house_ui_portrait.gdshader");portrait_view.material=portrait_mask;portrait_view.mouse_filter=Control.MOUSE_FILTER_IGNORE;selection_overlay.add_child(portrait_view)
 portrait_title=Label.new();portrait_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;portrait_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;portrait_title.clip_text=true;portrait_title.add_theme_color_override("font_color",Color("352415"));portrait_title.add_theme_font_size_override("font_size",14);portrait_title.mouse_filter=Control.MOUSE_FILTER_IGNORE;selection_overlay.add_child(portrait_title)
 web_selection_buttons.append(web_orb(selection_overlay,"⚒","Build menu",func():dock_panel.visible=not dock_panel.visible,0.162,0.657,0.163))
 web_selection_buttons.append(web_orb(selection_overlay,"◉","Plan / 3D",toggle_preview,0.164,0.462,0.163))
 web_selection_buttons.append(web_orb(selection_overlay,"↶","Undo",func():restore_history(false),0.255,0.243,0.163))
 web_selection_buttons.append(web_orb(selection_overlay,"↷","Redo",func():restore_history(true),0.424,0.156,0.163))
 web_selection_buttons.append(web_orb(selection_overlay,"▤","Restore the sample",reset_design,0.615,0.135,0.163))
 var buildings:=web_orb(selection_overlay,"⌂","Choose a building",func():show_catalogue(true),0.808,0.144,0.163);web_selection_buttons.append(buildings)
 set_web_orb_icon(web_selection_buttons[0],"res://assets/house_designer/web-build-art.webp")
 set_web_orb_icon(web_selection_buttons[1],"res://assets/house_designer/web-preview-art.webp")
 set_web_orb_icon(web_selection_buttons[4],"res://assets/house_designer/icon-layers.webp")
 set_web_orb_icon(web_selection_buttons[5],"res://assets/house_designer/web-buildings-art.webp")
 era_bar=HBoxContainer.new();era_bar.add_theme_constant_override("separation",2);stage_ref.add_child(era_bar)
 for era_name in ERA_NAMES:
  var button:=Button.new();var era_index:=era_buttons.size();button.custom_minimum_size=Vector2(130,40);button.toggle_mode=true;button.focus_mode=Control.FOCUS_NONE;button.tooltip_text=era_name;style_web_button(button);button.pressed.connect(choose_era.bind(era_index));era_bar.add_child(button);era_buttons.append(button)
  var icon:=TextureRect.new()
  if ResourceLoader.exists(ERA_ART[era_index]):icon.texture=load(ERA_ART[era_index])
  icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;icon.material=mask;icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(icon);icon.position=Vector2(4,4);icon.size=Vector2(32,32);era_images.append(icon)
  var label:=Label.new();label.text=era_name;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(label);label.position=Vector2(37,0);label.size=Vector2(90,40);era_labels.append(label)
 view_caption=Label.new();view_caption.text="PEALTVAADE";view_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;view_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;view_caption.add_theme_color_override("font_color",Color("f1d394"));view_caption.add_theme_font_size_override("font_size",11);var caption_style:=StyleBoxFlat.new();caption_style.bg_color=Color("102337");caption_style.border_color=Color("927449");caption_style.set_border_width_all(1);caption_style.set_corner_radius_all(4);view_caption.add_theme_stylebox_override("normal",caption_style);stage_ref.add_child(view_caption)
 view_tools=HBoxContainer.new();stage_ref.add_child(view_tools)
 for spec in [["↶","Rotate left",func():preview.yaw-=PI/6;preview.update_camera()],["↷","Rotate right",func():preview.yaw+=PI/6;preview.update_camera()],["⌂","Reset the view",reset_view],["♟","Walk",toggle_walk],["▱","Roof on / off",toggle_roof]]:
  var button:=Button.new();button.text=spec[0];button.tooltip_text=spec[1];button.custom_minimum_size=Vector2(39,39);button.add_theme_font_size_override("font_size",18);style_web_button(button);button.pressed.connect(spec[2]);view_tools.add_child(button)
 set_web_orb_icon(view_tools.get_child(2),"res://assets/house_designer/icon-center.webp");set_web_orb_icon(view_tools.get_child(3),"res://assets/house_designer/icon-walk.webp")
 refresh_web_view()

func position_web_orbs(buttons:Array[Button],area:Vector2) -> void:
 for button in buttons:
  var side:float=area.x*float(button.get_meta("web_diameter"));button.position=Vector2(area.x*float(button.get_meta("web_x")),area.y*float(button.get_meta("web_y")))-Vector2.ONE*side/2;button.size=Vector2.ONE*side

func layout_web_hud(narrow: bool) -> void:
 if not is_instance_valid(map_overlay):return
 var width:=size.x;var height:=size.y;var map_width:float=minf(150,maxf(96,width*0.385)) if narrow else minf(413,width*344/1672.0)
 var right_width:float=minf(210,maxf(150,width*0.54)) if narrow else minf(460,width*384/1672.0)
 var short:=short_landscape()
 if short:
  map_width=clampf(width*.17,104,144)
  right_width=clampf(width*.19,114,156)
 elif narrow and width<560 and height<800:
  # On a shorter portrait phone keep enough height for the drawing.
  map_width=minf(map_width,maxf(90.,height*.158))
  right_width=minf(right_width,maxf(98.,height*.175))
 var map_height:=map_width*376/344.0;var right_height:=right_width*386/384.0;var bottom:=7.0 if narrow else width*22/1672.0
 footer_spacer.custom_minimum_size.y=maxf(map_height,right_height)+7 if narrow and not short else 0
 dock_panel.custom_minimum_size.x=minf(710,maxf(240,width-16-(0. if narrow and not short else 2.*maxf(map_width,right_width))))
 map_overlay.size=Vector2(map_width,map_height);map_overlay.position=Vector2(0,height-map_height-bottom)
 selection_overlay.size=Vector2(right_width,right_height);selection_overlay.position=Vector2(width-right_width,height-right_height-bottom)
 mini_frame.position=Vector2(map_width*0.086,map_height*0.254);mini_frame.size=Vector2(map_width*0.694,map_height*0.632)
 map_face_button.position=mini_frame.position;map_face_button.size=mini_frame.size
 mini_title_label.position=Vector2(map_width*0.12,map_height*0.78);mini_title_label.size=Vector2(map_width*0.63,20)
 portrait_view.position=Vector2(right_width*0.29,right_height*0.25);portrait_view.size=Vector2(right_width*0.59,right_height*0.56)
 portrait_title.position=Vector2(right_width*0.33,right_height*0.70);portrait_title.size=Vector2(right_width*0.48,right_height*0.12)
 position_web_orbs(web_map_buttons,map_overlay.size);position_web_orbs(web_selection_buttons,selection_overlay.size)
 var compact:=width<1100 or short
 var button_width:=clampf(floorf((stage_ref.size.x-22.0)/ERA_NAMES.size()),32.0,42.0) if compact else 108.0
 if short:button_width=clampf(floorf((width*.345-16.)/ERA_NAMES.size()),32.,42.)
 var era_width:=button_width*ERA_NAMES.size()+2.0*(ERA_NAMES.size()-1)
 era_bar.position=Vector2(8 if short else (stage_ref.size.x-era_width)/2,8);era_bar.size=Vector2(era_width,40)
 ledger.position=Vector2(12,54 if short else 12)
 for i in era_buttons.size():
  era_buttons[i].custom_minimum_size=Vector2(button_width,40)
  var has_art: bool=era_images[i].texture!=null
  era_labels[i].visible=not compact or not has_art
  era_labels[i].text=ERA_NUMBERS[i] if compact else ERA_NAMES[i]
  var label_start:=37 if i<3 else 34
  era_labels[i].position=Vector2(label_start,0) if has_art and not compact else Vector2.ZERO
  era_labels[i].size=Vector2(button_width-label_start-1,40) if has_art and not compact else Vector2(button_width,40)
  if i>=3:era_labels[i].add_theme_font_size_override("font_size",11)
  if i>=3 and compact:era_images[i].position.x=(button_width-32)/2
  elif i>=3:era_images[i].position.x=3
  era_images[i].modulate=Color.WHITE if i==era else Color(0.72,0.72,0.72)
 update_card_dimensions(narrow)
 for button in [floor_controls[0],floor_controls[1],floor_add_button,floor_copy_button,floor_remove_button]:button.add_theme_font_size_override("font_size",11 if compact else 12);button.custom_minimum_size.y=28 if compact else 32
 var floor_width:=floor_bar_ref.get_combined_minimum_size().x+12
 var portrait:=width<560 and height>width
 var corner:=short or (portrait and floor_width+155.<width)
 var floor_x:=stage_ref.size.x-floor_width-10. if corner else (stage_ref.size.x-floor_width)*.5
 floor_bar_ref.offset_top=12 if short else 57 if portrait else 112 if compact else 129
 floor_bar_ref.offset_bottom=floor_bar_ref.offset_top+32
 floor_bar_ref.offset_left=floor_x-width*.5+6.
 floor_bar_ref.offset_right=floor_bar_ref.offset_left+floor_width-12.
 floor_background.position=Vector2(floor_x,floor_bar_ref.offset_top-4)
 floor_background.size=Vector2(floor_width,40)
 view_caption.visible=not short and (not portrait or corner)
 view_caption.position=Vector2(10 if compact else (stage_ref.size.x-130)/2,52 if compact else 58);view_caption.size=Vector2(130,24)
 roof_overlay.offset_left=-193 if compact else -214;roof_overlay.offset_right=-8 if compact else -14
 roof_overlay.offset_top=54 if short else 155 if compact else 70;roof_overlay.offset_bottom=roof_overlay.offset_top+105
 view_tools.position=Vector2(maxf(0,stage_ref.size.x-223),maxf(0,stage_ref.size.y-50) if compact else 12)
 if short:view_tools.position=Vector2(maxf(0,(stage_ref.size.x-223)*.5),maxf(90,stage_ref.size.y-54))
 var hint_width:=minf(width-2*right_width-20.,500.) if short else minf(500,maxf(200,width-30));status.offset_left=-hint_width/2;status.offset_right=hint_width/2;status.offset_top=-50 if compact else -34
 # Keep the complete editable canvas between controls. Moving the Control
 # also moves touch hit testing and the coordinates used by the ruler.
 canvas.offset_left=era_width+15. if short else 0.
 canvas.offset_right=-clampf(width*.22,130.,207.) if short else 0.
 canvas.offset_top=96. if portrait else 0.
 canvas.offset_bottom=-50. if portrait else 0.
 if short:
  status.offset_right=stage_ref.size.x*.5-10.
  status.offset_left=status.offset_right+canvas.offset_right+14.
  status.offset_top=-minf(65.,maxf(32.,stage_ref.size.y-52.))
  if floor_width>absf(canvas.offset_right) and stage_ref.size.x>era_width+floor_width+124.:
   canvas.offset_right=-floor_width-12.

func refresh_web_view() -> void:
 if not is_instance_valid(view_tools):return
 view_tools.visible=preview.visible and not preview.walking
 view_caption.text=("3D · WITH ROOF" if preview.roof_visible else "3D · WITHOUT ROOF") if preview.visible else "PEALTVAADE"

func editor_panel_style() -> StyleBoxTexture:
 var style:=StyleBoxTexture.new();style.texture=load("res://assets/house_designer/editor-panel-art.webp")
 var image_scale:=2.0 if preload("res://scripts/hd_texture_relief.gd").baked() else 1.0
 style.texture_margin_left=45*image_scale;style.texture_margin_right=45*image_scale;style.texture_margin_top=45*image_scale;style.texture_margin_bottom=45*image_scale
 style.content_margin_left=16;style.content_margin_right=16;style.content_margin_top=16;style.content_margin_bottom=16
 return style

func make_button(parent: Node,text: String,action: Callable) -> Button:
 var button:=Button.new();button.text=text;button.custom_minimum_size.y=34;style_web_button(button);button.pressed.connect(action);parent.add_child(button)
 var symbols: Dictionary={
  "Save":"medallions/accept","Close":"medallions/close","☰":"settings","Walk":"walk",
  "Plan / 3D":"medallions/design","Overview":"medallions/book","Whole plan":"focus",
  "Roof on / off":"house","Undo":"medallions/return","Redo":"medallions/rotate"}
 if symbols.has(text):
  if text=="☰":button.text="";button.tooltip_text="More designer tools"
  ActionArt.decorate(button,symbols[text],18)
 return button

func make_tool_card(parent: Node,id: String,title: String) -> Button:
 var button:=Button.new();button.toggle_mode=true;button.custom_minimum_size=Vector2(92,128);button.pressed.connect(select_tool.bind(id));parent.add_child(button)
 var frame:=StyleBoxTexture.new();frame.texture=load("res://assets/house_designer/editor-card-art.webp")
 for state in ["normal","hover","focus"]:button.add_theme_stylebox_override(state,frame)
 var active: StyleBoxTexture=frame.duplicate();active.modulate_color=Color(1.25,1.18,0.75);button.add_theme_stylebox_override("pressed",active)
 var picture:=TextureRect.new();picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(picture);picture.set_anchors_preset(Control.PRESET_TOP_WIDE);picture.offset_left=8;picture.offset_right=-8;picture.offset_top=6;picture.offset_bottom=82
 var icon_key:=preload("res://scripts/household_models.gd").card_key(str(TOOL_IMAGES.get(id,id)),era)
 var icon_path: String="res://assets/house_designer/web_cards/"+icon_key+".png"
 if ResourceLoader.exists(icon_path):picture.texture=load(icon_path)
 button.set_meta("card_picture",picture)
 var label:=Label.new();label.text=title;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.add_theme_font_size_override("font_size",11);label.add_theme_color_override("font_color",Color("352415"));label.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(label);label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);label.offset_left=5;label.offset_right=-5;label.offset_top=-34;label.offset_bottom=-4
 label.max_lines_visible=2
 label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 label.clip_text=true
 button.set_meta("card_caption",label)
 button.tooltip_text=title
 button.accessibility_name=title
 return button

func select_category(id: String) -> void:
 selected_category=id
 if is_instance_valid(status):
  var hints={"style":"Choose a historical house type. The rooms, yard and furnishings stay as drawn.","area":"Drag two opposite corners of the building area.","fence":"Choose a fence and drag a section. A gate can be added to an existing fence.","outer":"Drag a ready-made shape or draw the walls one by one. Three walls make a shelter.","inner":"Draw an inner wall on the building's floor.","door":"Choose a door and tap a suitable wall.","window":"Choose a window and tap an outer wall.","items":"Choose an item and place it in the building or yard.","settings":"Choose the roof shape and covering.","facade":"Choose walls, base, canopy and columns."}
  status.text=str(hints.get(id,"Choose a tool and draw on the plan."))
 for key in category_buttons:category_buttons[key].button_pressed=key==id
 if category_buttons.has(id) and is_instance_valid(category_scroll):category_scroll.call_deferred("ensure_control_visible",category_buttons[id])
 for key in tool_buttons:
  var in_category:bool=id in ["outer","inner"] if key=="paintWall" else TOOL_GROUPS.get(key,"")==id
  tool_buttons[key].visible=in_category and (key!="pier" or pier_available) and (key not in ["highStone","rampart"] or era>=1)
 if card_scroll!=null:
  card_scroll.visible=id not in ["settings","facade","style"] or (not canvas.design.is_empty() and not canvas.current_plan().get("field") is Dictionary)
  card_row.visible=card_scroll.visible;card_scroll.scroll_horizontal=0
 if controls_panel!=null:controls_panel.visible=false
 if item_choices!=null:
  item_choices.visible=id=="items"
  if id=="items" and not canvas.design.is_empty():refresh_furnishings(canvas.current_plan())
 if options_panel!=null:options_panel.visible=id=="settings" and not canvas.design.is_empty() and canvas.current_plan().get("field") is Dictionary
 update_option_visibility()
 rebuild_choice_cards()

func refresh_furnishings(saved:Dictionary)->void:
 item_choices.clear()
 var extras:Array=Catalog.data.yardExtras.get(str(saved.get("id","")),[])
 for kind in preload("res://scripts/house_plan_edit.gd").item_options(saved):
  if kind in extras and preload("res://scripts/city_properties.gd").free_place(saved,kind).is_empty():continue
  if saved.get("upperLevel",false) and kind in preload("res://scripts/domestic_furniture.gd").OUTDOORS:continue
  if Catalog.data.items.has(kind):item_choices.add_item(tr(str(ITEM_LABELS.get(kind,Catalog.data.items[kind][0]))));item_choices.set_item_metadata(item_choices.item_count-1,kind)
 if item_choices.item_count>0:canvas.item_type=item_choices.get_item_metadata(0)

func opening_styles(tool: String) -> Array:
 if tool=="window":
  var windows:Array=Catalog.data.WINDOW_STYLES.duplicate()
  var plan:Dictionary=canvas.current_plan()
  var role:=str(plan.get("id","")).get_slice("@",0)
  if role in ["bakery","jeweler","tailor","weaver","silk_weaver"]:
   windows.append(["shopHatch",tr("Shop window with counter"),3])
   windows.append(["tallLattice",tr("Tall lattice window"),3])
  return windows
 var doors:Array=Catalog.data.DOOR_STYLES.duplicate()
 if canvas.design.get("periodStyle",0)==2:
  doors.append(["workBay","Open work bay",2])
 elif Period.BronzePlans.uses_earthen_building(canvas.design):
  doors.append(["timberLintel","Doorway with a timber lintel",1])
 if Geometry.workshop(canvas.current_plan()):
  doors.append(["openWorkshop",tr("Open workshop front"),1])
 return doors

const HouseCards=preload("res://scripts/envelope_cards.gd")

func rebuild_choice_cards() -> void:
 if tool_cards_row==null or canvas==null:return
 for card in choice_cards:card.queue_free()
 choice_cards.clear()
 var painting:bool=selected_category in ["outer","inner"] and canvas.tool=="paintWall"
 if not painting and selected_category not in ["door","window","items","settings","facade","style"]:return
 if selected_category in ["settings","facade","style"] and (canvas.design.is_empty() or canvas.current_plan().get("field") is Dictionary):return
 var choices:=[]
 if painting:
  choices.append({"key":"paintWall","value":"","field":"brush","title":"Default material"})
  for finish in Period.wall_choices(era):choices.append({"key":"mat-"+str(finish),"value":str(finish),"field":"brush","title":str(WALL_LABELS.get(str(finish),Period.label_for(str(finish))))})
 elif selected_category in ["door","window"]:
  var styles:=opening_styles(selected_category)
  var labels={"hide":"Hide door","wattle":"Wicker door","plank":"Plank door","double":"Double door","arched":"Arched door","mycenaean":"Mycenaean door","greek":"Greek door","hole":"Light opening","shutter":"Shuttered window","slit":"Arrow slit","lattice":"Lattice window","archwin":"Arched window","factoryWindow":"Grid window","glazed":"Wide glass window","sash":"Sash window","loadingDoor":"Lifting goods door"}
  for entry in styles:
   if int(entry[2])<=era:choices.append({"key":selected_category+"-"+str(entry[0]),"value":str(entry[0]),"title":str(labels.get(entry[0],entry[1]))})
 elif selected_category=="style":
  # A house type is chosen for the whole building, never for one floor.
  if not HeritageTypes.covers(canvas.design):return
  var usual:=HeritageTypes.default_type(canvas.design,HeritageTypes.age_of(canvas.design),0)
  for entry in HeritageTypes.choices(HeritageTypes.age_of(canvas.design)):
   choices.append({"key":"type-"+entry[0],"value":entry[0],"field":"houseType","title":entry[1]})
   if entry[0]==usual:choices.push_front(choices.pop_back())
 elif selected_category=="settings":
  for pair in [[roof_form_choices,"roof-","roofForm"],[roof_choices,"rmat-","roofMat"]]:
   var control:OptionButton=pair[0]
   for i in control.item_count:
    var value:=str(control.get_item_metadata(i));choices.append({"key":str(pair[1])+value,"value":value,"field":str(pair[2]),"title":control.get_item_text(i)})
 elif selected_category=="facade":
  for pair in [[wall_choices,"mat-","wallStyle"],[base_choices,"base-","base"],[porch_choices,"porch-","porch"],[column_choices,"col-","columns"]]:
   var control:OptionButton=pair[0]
   for i in control.item_count:
    var value:=str(control.get_item_metadata(i));choices.append({"key":str(pair[1])+value,"value":value,"field":str(pair[2]),"title":control.get_item_text(i)})
 else:
  var names:=ITEM_LABELS
  for i in item_choices.item_count:
   var key:=str(item_choices.get_item_metadata(i));choices.append({"key":key,"value":key,"title":str(names.get(key,item_choices.get_item_text(i)))})
 for choice in choices:
  var key:String=choice.key;var value:String=choice.value;var category:=selected_category;var field:=str(choice.get("field",""))
  var card:=make_tool_card(tool_cards_row,key,str(choice.title));card.pressed.disconnect(select_tool.bind(key))
  if era in [1,2] and category=="items":
   var period_cards:="bronze_cards" if era==1 else "iron_cards"
   var period_card:="res://assets/house_designer/"+period_cards+"/"+key+".png"
   if ResourceLoader.exists(period_card):card.get_meta("card_picture").texture=load(period_card)
  card.pressed.connect(func():
   if field=="brush":
    canvas.wall_brush=value
    for i in style_choices.item_count:
     if style_choices.get_item_metadata(i)==value:style_choices.select(i);break
    for other in choice_cards:other.set_pressed_no_signal(other==card)
    return
   if category in ["settings","facade","style"]:set_design_value(field,value);sync_options_from_plan();return
   select_tool("item" if category=="items" else category)
   if category=="items":
    canvas.item_type=value
    for i in item_choices.item_count:
     if item_choices.get_item_metadata(i)==value:item_choices.select(i);break
   else:
    canvas.style=value
    for i in style_choices.item_count:
     if style_choices.get_item_metadata(i)==value:style_choices.select(i);break
   for other in choice_cards:other.set_pressed_no_signal(other==card))
  if category in ["settings","facade","style"] or field=="brush":
   if field!="brush":card.set_meta("plan_field",field);card.set_meta("plan_value",value)
   var family:=Period.texture_family(value)
   if not family.is_empty() and field in ["wallStyle","brush","roofMat"]:
    card.get_meta("card_picture").texture=load("res://assets/painted/variants/"+family+"_0.png")
   elif field in ["wallStyle","brush"]:
    for extension in ["webp","jpeg"]:
     var texture_path:String="res://assets/house_designer/web_cards/swatch-"+value+"."+str(extension)
     if ResourceLoader.exists(texture_path):card.get_meta("card_picture").texture=load(texture_path);break
  if value in ["openWorkshop","shopHatch","tallLattice"] or HouseCards.Profiles.residential(canvas.design):
   var group:=field if not field.is_empty() else category
   if group in ["wallStyle","roofMat","door","window"]:
    var icon:String={"openWorkshop":"workBay","shopHatch":"shutter","tallLattice":"lattice"}.get(value,value)
    var rendered:=HouseCards.picture(group,icon)
    if rendered!=null:card.get_meta("card_picture").texture=rendered
   elif field=="brush" and HouseCards.Profiles.Finishes.WALLS.has(value):
    card.get_meta("card_picture").texture=HouseCards.Profiles.Finishes.pigment(HouseCards.Profiles.Finishes.WALLS[value],0).albedo_texture
  var shell_picture:=HeritageTypes.card(canvas.design,field,value)
  if shell_picture!=null:card.get_meta("card_picture").texture=shell_picture
  choice_cards.append(card)
 sync_roof_cards();update_card_dimensions(size.x<900)
 if selected_category=="door":tool_buttons.door.visible=false
 elif selected_category=="window":tool_buttons.window.visible=false
 elif selected_category=="items":tool_buttons.item.visible=false

func update_option_visibility() -> void:
 if options_panel==null:return
 var field:bool=not canvas.design.is_empty() and canvas.current_plan().get("field") is Dictionary
 for group in option_groups:
  for control in option_groups[group]:control.visible=not field and ((selected_category=="settings" and group=="roof") or (selected_category=="facade" and group=="facade"))
 if field_options!=null:field_options.visible=field and selected_category=="settings"

func sync_roof_cards() -> void:
 if canvas.design.is_empty():return
 var plan:Dictionary=canvas.current_plan()
 for card in choice_cards:
  if card.has_meta("plan_field"):
   var current:=str(plan.get(str(card.get_meta("plan_field")),""))
   if card.get_meta("plan_field")=="houseType":current=HeritageTypes.chosen_type(canvas.design)
   card.set_pressed_no_signal(current==str(card.get_meta("plan_value")))

func save_current_design() -> void:
 if str(canvas.design.get("id",""))!=embedded_id:
  status.text="To save, choose “%s” again." % embedded_name;status.visible=true;return
 if canvas.design.has("proportionsV1"):
  preload("res://scripts/building_proportions.gd").remeasure(canvas.design)
 if installation_check.is_valid():
  var error:String=installation_check.call(canvas.design)
  if not error.is_empty():status.text=error;status.visible=true;return
 accepted.emit(canvas.design.duplicate(true));queue_free()

func project_label(id: String) -> String:
 if id==embedded_id:return embedded_name
 var base:=id.split("@")[0];var entry:Dictionary=EconomyData.data.buildings.get(base,{})
 return str(entry.get("name",Catalog.data.catalog.get(id,{}).get("name",id)))

func choose_era(target: int) -> void:
 if target<0 or target>=ERA_NAMES.size():return
 var id:=str(last_of_era.get(target,""))
 if id.is_empty():
  var preferred:="house" if target==0 else "house@"+str(target)
  if Defaults.data.has(preferred):id=preferred
  else:
   for key in Defaults.data:
    if int(Catalog.data.catalog.get(key,{}).get("era",-1))==target:id=key;break
 if not id.is_empty():select_preview_project(id)
 catalogue_filter="";show_catalogue(true)

func select_preview_project(id: String) -> void:
 if not Defaults.data.has(id) or int(Catalog.data.catalog.get(id,{}).get("era",-1))<0:return
 if preview.walking:preview.stop_walking();walk_button.text="Walk"
 if not canvas.design.is_empty():
  design_drafts[str(canvas.design.id)]={"design":canvas.design.duplicate(true),"history":canvas.history.duplicate(true),"future":canvas.future.duplicate(true),"floor":canvas.active_floor}
 var draft:Dictionary=design_drafts.get(id,{})
 var design:Dictionary=draft.get("design",{})
 catalogue_open=false;open_design(id,project_label(id),design,true)
 if not draft.is_empty():
  canvas.history=draft.history.duplicate(true);canvas.future=draft.future.duplicate(true);canvas.active_floor=int(draft.floor)
  preview.set_active_floor(canvas.active_floor);sync_floor_controls();sync_options_from_plan();mini_plan.show_design(canvas.current_plan());canvas.queue_redraw()
 catalogue_filter="";show_catalogue(false)

func show_catalogue(value: bool) -> void:
 catalogue_open=value;toolbar_ref.visible=not value;catalogue_title.visible=value;catalogue_kind_scroll.visible=value
 if value:
  if preview.walking:preview.stop_walking();walk_button.text="Walk"
  dock_panel.visible=true;card_row.visible=true;card_scroll.visible=true;controls_panel.visible=false;options_panel.visible=false
  for key in tool_buttons:tool_buttons[key].visible=false
  build_catalogue()
 else:
  if preview.visible:dock_panel.visible=false
  else:dock_panel.visible=true
  select_category(selected_category)

func build_catalogue() -> void:
 for card in choice_cards:card.queue_free()
 choice_cards.clear();catalogue_buttons.clear()
 for child in catalogue_kind_row.get_children():child.queue_free()
 var kinds: Array[String]=[]
 for id in Defaults.data:
  var def:Dictionary=Catalog.data.catalog.get(id,{})
  if int(def.get("era",-1))!=era:continue
  var kind:=str(def.get("kind","Other"))
  if kind not in kinds:kinds.append(kind)
 var label_by_kind={"Homes":"Homes","Food":"Food","Industry":"Production","Defence":"Defence","Defense":"Defence","Civic":"Public","Military":"Military","Infrastructure":"Infrastructure","Production and crafts":"Production and crafts","Knowledge and trade":"Science and trade","Food and farming":"Food and farming","Sample towns":"Sample settlements"}
 var all_kinds:Array=[""];all_kinds.append_array(kinds)
 for kind in all_kinds:
  var selected_kind:=str(kind);var chip:=make_button(catalogue_kind_row,"All" if selected_kind.is_empty() else str(label_by_kind.get(selected_kind,selected_kind)),func():catalogue_filter=selected_kind;build_catalogue());chip.toggle_mode=true;chip.set_pressed_no_signal(catalogue_filter==selected_kind);chip.custom_minimum_size.y=28
 catalogue_title.text=ERA_NAMES[era]+" · "+("choose a building or building area" if era==0 else Period.ARTWORK[era])
 var back:=make_tool_card(tool_cards_row,"catalogue-back","← Back");back.pressed.disconnect(select_tool.bind("catalogue-back"));back.pressed.connect(func():show_catalogue(false));choice_cards.append(back)
 for id in Defaults.data:
  var definition:Dictionary=Catalog.data.catalog.get(id,{})
  if int(definition.get("era",-1))!=era or (not catalogue_filter.is_empty() and str(definition.get("kind","Other"))!=catalogue_filter):continue
  var project_id:=str(id);var card:=make_tool_card(tool_cards_row,project_id,project_label(project_id));card.pressed.disconnect(select_tool.bind(project_id));card.pressed.connect(func():select_preview_project(project_id))
  var portrait_path:=project_portrait(project_id)
  if ResourceLoader.exists(portrait_path):card.get_meta("card_picture").texture=load(portrait_path)
  card.set_pressed_no_signal(project_id==str(canvas.design.get("id","")));choice_cards.append(card);catalogue_buttons[project_id]=card
 card_scroll.scroll_horizontal=0;update_card_dimensions(size.x<900)

func project_portrait(id: String) -> String:
 var path:=Period.portrait_path(id)
 if not path.is_empty():return path
 return "res://assets/house_designer/portraits/"+id+".webp"

func open_design(id: String,name: String,current: Dictionary={},from_catalogue:=false) -> bool:
 if not Defaults.data.has(id):return false
 if not from_catalogue:
  embedded_id=id;embedded_name=name;design_drafts.clear();last_of_era.clear()
 reset_button.visible=id==embedded_id and not current.is_empty() and current.get("id","")==id
 building_name=name;title_label.text=name;era=clampi(int(Catalog.data.catalog[id].get("era",0)),0,ERA_NAMES.size()-1);last_of_era[era]=id
 var saved:Dictionary=current if current.get("id","")==id else Period.new_home_plan(id)
 category_buttons.settings.text="Field settings" if saved.get("field") is Dictionary else "Roof"
 category_buttons.facade.visible=not saved.get("field") is Dictionary
 for child in options_panel.get_children():
  if child!=field_options:child.visible=not saved.get("field") is Dictionary
 var definition:Dictionary=Catalog.data.catalog[id]
 var default_category:=default_category_for(saved)
 pier_available=str(definition.get("base",id))=="fisher" or bool(definition.get("coast",false));select_category(default_category)
 canvas.load_design(saved,era)
 mini_preview.show_design(saved);mini_plan.show_design(saved)
 if preview.visible:preview.show_design(saved)
 if is_instance_valid(portrait_title):portrait_title.text=name
 var portrait_path:=project_portrait(id)
 if not ResourceLoader.exists(portrait_path):portrait_path="res://assets/house_designer/portraits/"+str(id).split("@")[0]+".webp"
 if ResourceLoader.exists(portrait_path):
  var portrait_texture:Texture2D=load(portrait_path);portrait_view.texture=portrait_texture;ledger_portrait.texture=portrait_texture
 ledger_name.text=name;ledger_kind.text="HOMES" if str(Catalog.data.catalog[id].get("kind",""))=="Homes" else "STRUCTURE"
 var base_type:=str(id).get_slice("@",0)
 var descriptions={"hall":"Longhouse with a shared room and a hearth.","fisher":"Shore building for catching and drying fish."}
 if base_type=="house":
  ledger_description.text=HOUSE_DESCRIPTIONS[era] if current.is_empty() or era==0 else "Your saved home."
 elif era>0:
  ledger_description.text=""
 else:
  ledger_description.text=str(descriptions.get(base_type,"Design the building, the yard and the furnishings."))
 sync_floor_controls();refresh_ledger()
 for i in era_buttons.size():
  era_buttons[i].set_pressed_no_signal(i==era);era_buttons[i].disabled=false
  era_images[i].modulate=Color.WHITE if i==era else Color(0.72,0.72,0.72)
  era_labels[i].add_theme_color_override("font_color",Color("2b180c" if i==era else "cdb98e"))
 update_measurements(saved)
 build_choices.clear()
 for entry in [["wall","Walled building"],["open","Open hall"]]:build_choices.add_item(entry[1]);build_choices.set_item_metadata(build_choices.item_count-1,entry[0])
 if saved.get("build","wall")=="tower":build_choices.add_item("Tower");build_choices.set_item_metadata(build_choices.item_count-1,"tower")
 for i in build_choices.item_count:
  if build_choices.get_item_metadata(i)==saved.get("build","wall"):build_choices.select(i);break
 wall_choices.clear()
 for style in Period.wall_choices(era):
  add_wall_choice(wall_choices,str(style))
  if style==saved.get("wallStyle",""):wall_choices.select(wall_choices.item_count-1)
 roof_form_choices.clear()
 if Period.BronzePlans.uses_earthen_building(saved) or saved.get("roofForm")=="earthenShed":
  roof_form_choices.add_item("Low beam roof")
  roof_form_choices.set_item_metadata(0,"earthenShed")
 for entry in [["gable","Gable roof",0],["hip","Hipped gable roof",0],["pediment","Pediment",1],["flat","Flat roof",1],["terrace","Low eaves roof",1],["norse","Longhouse roof",3],["sawtooth","Sawtooth roof",5],["roofTerrace","Flat roof with parapet",6],["barrelRoof","Tin vault",5]]:
  if int(entry[2])>era:continue
  roof_form_choices.add_item(entry[1]);roof_form_choices.set_item_metadata(roof_form_choices.item_count-1,entry[0])
  if entry[0]==saved.get("roofForm",""):roof_form_choices.select(roof_form_choices.item_count-1)
 if saved.get("roofForm","") not in ["gable","hip","pediment","flat","terrace","norse","sawtooth","roofTerrace","barrelRoof","earthenShed"]:
  roof_form_choices.add_item(str(saved.get("roofForm","")));roof_form_choices.set_item_metadata(roof_form_choices.item_count-1,saved.get("roofForm",""));roof_form_choices.select(roof_form_choices.item_count-1)
 roof_choices.clear()
 var coverings:Array=Period.ROOFS[era].duplicate()
 # A former period option can still be displayed on a saved drawing.
 var saved_cover:=str(saved.get("roofMat",""))
 if saved_cover in Period.NAMES and saved_cover not in coverings:coverings.append(saved_cover)
 for style in coverings:
  roof_choices.add_item(Period.label_for(style))
  roof_choices.set_item_metadata(roof_choices.item_count-1,style)
  if style==saved.get("roofMat",""):roof_choices.select(roof_choices.item_count-1)
 for entry in [["reed","Reed",0],["bark","Birch bark",0],["sod","Turf mound",0],["plank","Planks",1],["shingle","Shingles",2],["tile","Roof tile",2 if saved_cover!="tile" else 1],["earth","Clay roof",1]]:
  if int(entry[2])>era:continue
  roof_choices.add_item(entry[1]);roof_choices.set_item_metadata(roof_choices.item_count-1,entry[0])
  if entry[0]==saved_cover or (entry[0]=="plank" and saved_cover=="roofplank"):roof_choices.select(roof_choices.item_count-1)
 base_choices.clear()
 for entry in [["none","On the ground",0],["plinth","Plinth",0],["steps","Steps",1]]:
  if int(entry[2])>era:continue
  base_choices.add_item(entry[1]);base_choices.set_item_metadata(base_choices.item_count-1,entry[0])
  if entry[0]==saved.get("base","none"):base_choices.select(base_choices.item_count-1)
 porch_choices.clear()
 for entry in [["none","None"],["front","Front"],["all","All around"]]:
  porch_choices.add_item(entry[1]);porch_choices.set_item_metadata(porch_choices.item_count-1,entry[0])
  if entry[0]==saved.get("porch","none"):porch_choices.select(porch_choices.item_count-1)
 porch_choices.disabled=era<1
 column_choices.clear()
 for entry in [["post","Wooden post",0],["minoan","Minoan column",1],["tuscan","Tuscan column",2],["doric","Doric column",2],["ionic","Ionic column",2]]:
  if int(entry[2])>era:continue
  column_choices.add_item(entry[1]);column_choices.set_item_metadata(column_choices.item_count-1,entry[0])
  if entry[0]==saved.get("columns","post"):column_choices.select(column_choices.item_count-1)
 field_options.visible=saved.get("field") is Dictionary
 field_edge_choices.clear();field_crop_choices.clear()
 for entry in [["ridge","Earth bank",0],["stones","Stone row",0],["rail","Lath fence",1],["ditch","Ditch",2]]:
  if int(entry[2])>era:continue
  field_edge_choices.add_item(entry[1]);field_edge_choices.set_item_metadata(field_edge_choices.item_count-1,entry[0])
 for entry in [["barley","Barley",0],["wheat","Wheat",0],["fallow","Fallow",0],["beans","Field allowed",1],["rye","Rye",2]]:
  if int(entry[2])>era:continue
  field_crop_choices.add_item(entry[1]);field_crop_choices.set_item_metadata(field_crop_choices.item_count-1,entry[0])
 wall_height_choices.max_value=maxf(160.,ceilf(float(saved.get("wallScale",100))*1.2))
 height_choices.set_value_no_signal(float(saved.get("roofHeight",75)));wall_height_choices.set_value_no_signal(float(saved.get("wallScale",100)))
 sync_options_from_plan();update_option_visibility()
 refresh_furnishings(saved)
 rebuild_choice_cards()
 select_tool({"outer":"rect","area":"plot","fence":"rail","items":"item"}[default_category])
 return true

func add_wall_choice(control: OptionButton,style: String) -> void:
 control.add_theme_constant_override("icon_max_width",24)
 control.get_popup().add_theme_constant_override("icon_max_width",24)
 var label: String=WALL_LABELS.get(style,Period.label_for(style))
 var path: String="res://assets/house_designer/"+str(WALL_TEXTURES.get(style,""))+".webp"
 if WALL_TEXTURES.has(style) and ResourceLoader.exists(path):control.add_icon_item(load(path),label)
 else:control.add_item(label)
 control.set_item_metadata(control.item_count-1,style)

func update_measurements(design: Dictionary) -> void:
 var geometry:Dictionary=Geometry.plan_geometry(design);var polygons: Array=geometry.floors
 var estimate:=Survey.estimate(design);var costs:PackedStringArray=[]
 for entry in [["wood","Wood"],["stone","Stone"],["clay","Clay"],["reed","Reed"],["plank","Planks"],["cutstone","Dressed stone"],["bronze","Bronze"],["iron","Iron"]]:
  var amount:=int(estimate.get(entry[0],0))
  if amount>0 or entry[0] in ["wood","stone","clay","reed"]:costs.append("%s %d" % [entry[1],amount])
 estimate_label.text="Estimate: "+" · ".join(costs)
 for key in resource_widgets:
  var amount:=int(estimate.get(key,0));resource_widgets[key].row.visible=amount>0;resource_widgets[key].label.text=str(amount)
 var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF);var area:=0.0
 for polygon in polygons:
  var points: PackedVector2Array=polygon
  var signed_area:=0.0
  for i in points.size():
   var p: Vector2=points[i];var q: Vector2=points[(i+1)%points.size()]
   low.x=minf(low.x,p.x);low.y=minf(low.y,p.y);high.x=maxf(high.x,p.x);high.y=maxf(high.y,p.y)
   signed_area+=p.x*q.y-q.x*p.y
  area+=absf(signed_area)/2.0
 if design.has("proportionsV1"):area=Geometry.covered_area(polygons)
 var scale: float=Geometry.units_per_m(design)
 measurements.text="Dimensions: —" if polygons.is_empty() else "%.1f × %.1f m · rooms total %.1f m²" % [(high.x-low.x)/scale,(high.y-low.y)/scale,area/(scale*scale)]
 var doors:=0;var windows:=0
 for opening in design.get("openings",[]):
  if opening.get("type")=="door":doors+=1
  elif opening.get("type")=="window":windows+=1
 var outer:=0.0;var inner:=0.0;var fence:=0.0
 for wall in geometry.walls:
  for span in Geometry.split_wall(wall,design):
   if span.get("type","")=="door":continue
   var length:float=span.a.distance_to(span.b)/scale
   if span.group=="outer":outer+=length
   else:inner+=length
 for part in design.get("fences",[]):fence+=Geometry.point(part.a).distance_to(Geometry.point(part.b))/scale
 var site:=0.0
 for key in ["plot","yard"]:
  var polygon:Variant=design.get(key)
  if not polygon is Array or polygon.size()<3:continue
  var signed:=0.0
  for i in polygon.size():
   var a:Vector2=Geometry.point(polygon[i]);var b:Vector2=Geometry.point(polygon[(i+1)%polygon.size()]);signed+=a.cross(b)
  site=maxf(site,absf(signed)/(2*scale*scale))
 var lines:PackedStringArray=[]
 for check in design_checklist(design):lines.append(("✓ " if check[1] else "○ ")+str(check[0]))
 lines.append("")
 if area>0:lines.append("Area: %.1f m²" % (area/(scale*scale)))
 if site>0:lines.append(("Building area: %.0f m²" if design.get("openSite",false) else "Yard: %.0f m²") % site)
 if outer>0:lines.append("Outer walls: %.1f m" % outer)
 if inner>0:lines.append("Inner walls: %.1f m" % inner)
 if fence>0:lines.append("Fences: %.1f m" % fence)
 lines.append("Doors: %d · windows: %d" % [doors,windows]);lines.append("Items: %d" % design.get("items",[]).size());lines.append("Largest room: %.1f m" % float(Catalog.data.ERAS[era].limit))
 ledger_text.text="\n".join(lines)
 fit_ledger.call_deferred()

func fit_ledger() -> void:
 if not is_instance_valid(stage_ref) or not is_instance_valid(ledger_text):return
 if not ledger_expanded:
  ledger.size=Vector2(190 if ledger_small_mode else 230,68);return
 var needed:=ledger_text.get_combined_minimum_size().y+ledger_description.get_combined_minimum_size().y+100
 var available:=stage_ref.size.y-24
 if is_instance_valid(map_overlay):
  available=minf(available,map_overlay.get_global_rect().position.y-ledger.get_global_rect().position.y-8)
 ledger.size=Vector2(190 if ledger_small_mode else 230,minf(460,minf(maxf(126,needed),maxf(126,available))))

func update_stage_layout() -> void:
 if not is_instance_valid(stage_ref) or not is_instance_valid(mini_frame):return
 var width:=size.x;var narrow:=width<900
 overview_button.visible=narrow;ledger.visible=(width>=560 and (not short_landscape() or width>=715)) or mobile_ledger_open;mini_frame.visible=true
 if ledger_small_mode!=(width<900 or short_landscape()):ledger_small_mode=width<900 or short_landscape();ledger_expanded=not ledger_small_mode
 refresh_ledger()
 title_label.visible=not narrow;measurements.visible=width>=1400;estimate_label.visible=false
 var compact:=width<560
 save_button.text="Salv." if compact else "Save";close_button.text="✕" if compact else "Close"
 save_button.tooltip_text="Save the design";close_button.tooltip_text="Close the designer"
 for key in resource_widgets:
  resource_widgets[key].icon.custom_minimum_size=Vector2(16,16) if compact else Vector2(22,22)
  resource_widgets[key].label.add_theme_font_size_override("font_size",11 if compact else 13)
 header_brand.add_theme_font_size_override("font_size",12 if narrow else 15)
 header_brand.visible=not compact
 layout_web_hud(narrow);fit_ledger()

func design_checklist(design: Dictionary) -> Array:
 var rows:Array=[];var items:Array=design.get("items",[]);var openings:Array=design.get("openings",[]);var rooms:Array=design.get("rooms",[])
 var has=func(type):return items.any(func(item):return item.get("type","")==type)
 if design.get("upperLevel",false):
  return [["Second-floor walls",not rooms.is_empty()],["Doorway",openings.any(func(o):return o.get("type","")=="door")],["Window",openings.any(func(o):return o.get("type","")=="window")]]
 if not design.get("openSite",false):
  var structure:=not rooms.is_empty()
  for run in design.get("wallRuns",[]):
   if Geometry.shelter_shape(run):structure=true;break
  rows.append(["Outer walls closed",structure]);rows.append(["Door in an outer wall",openings.any(func(o):return o.get("type","")=="door" and o.get("group","")=="outer")]);rows.append(["Roof in place",structure])
  var definition:Dictionary=Catalog.data.catalog.get(str(design.get("id","")),{})
  # The catalogue tab also includes churches and dairies. Use the actual
  # planned purpose for the sleeping and heating requirements.
  var dwelling:bool=definition.get("kind","")=="Homes"
  if design.has("proportionsV1"):dwelling=design.proportionsV1.kind in preload("res://scripts/building_proportions.gd").DWELLINGS
  if dwelling:
   var house_age:=Period.age_of(str(design.get("id","")))
   if house_age<=3:
    rows.append(["Hearth",has.call("fire") or has.call("norseHearth")])
   elif house_age<6:
    rows.append(["Oven or hearth",has.call("hearthStove") or has.call("fire")])
   else:
    rows.append(["Window",openings.any(func(o):return o.get("type","")=="window")])
   rows.append(["Sleeping place",has.call("bed") or has.call("norseSleepingBench")])
  else:rows.append(["Work equipment (2+)",items.size()>=2])
  var wide_count:=0;var supported:=true
  for room in rooms:
   var polygon:PackedVector2Array=Geometry.room_polygon(room);var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
   for point in polygon:low=low.min(point);high=high.max(point)
   if minf(high.x-low.x,high.y-low.y)<=5*Geometry.units_per_m(design):continue
   wide_count+=1
   var found:=preload("res://scripts/structural_bays.gd").beam_count(design,room)>0
   for item in items:
    if item.get("type","") in ["post","column","pillar"] and Geometry.inside(Geometry.point(item.point),polygon):found=true;break
   if not found:supported=false
  if wide_count>0:rows.append(["Roof supports",supported])
  rows.append(["Yard",design.get("yard")!=null])
 else:
  var id:=str(design.get("id","")).split("@")[0];var fences:Array=design.get("fences",[])
  var wall:=fences.any(func(f):return f.get("kind","") in ["palisadeLine","stoneLine","highStone","rampart"])
  if id=="watchtower":rows.append(["Watchtower",has.call("tower")]);rows.append(["Wall next to the tower",wall])
  elif id in ["palisade","woodgate","stonewall","reinforced_wall"]:
   rows.append(["Palisade or stone wall",wall])
   if id=="woodgate":rows.append(["Gate",fences.any(func(f):return f.get("kind","")=="gateLine")])
   rows.append(["Watchtower",has.call("tower")])
  elif design.get("field") is Dictionary:
   var edges={"ridge":"Earth bank","stones":"Stone row","rail":"Lath fence","ditch":"Ditch"};var crops={"barley":"Barley","wheat":"Wheat","fallow":"Fallow","beans":"Field allowed","rye":"Rye"}
   rows.append(["Field area",design.get("plot")!=null]);rows.append(["Edge: "+str(edges.get(str(design.field.get("edge","")),"—")),true]);rows.append(["Crop: "+str(crops.get(str(design.field.get("crop","")),"—")),true])
  else:rows.append(["Building area",design.get("plot")!=null]);rows.append(["Work equipment",not items.is_empty()])
 return rows

func select_mode(id: String) -> void:
 if canvas.tool==id:
  select_tool({"area":"plot","fence":"rail","outer":"rect","inner":"partition","door":"door","window":"window","items":"item"}.get(selected_category,"rect"))
 else:select_tool(id)

func select_tool(id: String) -> void:
 if id in ["build-wall","build-open"]:
  set_design_value("build","wall" if id=="build-wall" else "open");sync_options_from_plan();return
 var previous_tool:String=canvas.tool
 canvas.tool=id
 if is_instance_valid(mode_move):mode_move.set_pressed_no_signal(id=="move");mode_erase.set_pressed_no_signal(id=="erase")
 if controls_panel!=null:controls_panel.visible=false
 style_choices.clear();style_choices.visible=id in ["door","window","paintWall"]
 if id=="paintWall":
  canvas.wall_brush=str(canvas.current_plan().get("wallStyle",""))
  style_choices.add_item("Default wall material");style_choices.set_item_metadata(0,"")
  for finish in Period.wall_choices(era):
   add_wall_choice(style_choices,str(finish))
   if finish==canvas.wall_brush:style_choices.select(style_choices.item_count-1)
 if id in ["door","window"]:
  var choices:=opening_styles(id)
  canvas.style=(["hole","hole","shutter","shutter","sash","factoryWindow","glazed"][era]) if id=="window" else ["hide","mycenaean","greek","plank","double","double","double"][era]
  if id=="door" and Period.BronzePlans.uses_earthen_building(canvas.design):canvas.style="timberLintel"
  for choice in choices:
   if int(choice[2])>era:continue
   style_choices.add_item(str(choice[1]));style_choices.set_item_metadata(style_choices.item_count-1,choice[0])
   if choice[0]==canvas.style:style_choices.select(style_choices.item_count-1)
 for key in tool_buttons:
  if key not in ["build-wall","build-open"]:tool_buttons[key].button_pressed=key==id
 if selected_category in ["outer","inner"] and (id=="paintWall" or previous_tool=="paintWall"):
  rebuild_choice_cards()
  if id=="paintWall" and not choice_cards.is_empty():card_scroll.call_deferred("ensure_control_visible",choice_cards[0])

func reset_design() -> void:
 var id:String=canvas.design.get("id","")
 if Defaults.data.has(id):
  var previous_floor:int=canvas.active_floor;canvas.active_floor=0;canvas.apply_design(Period.new_home_plan(id).duplicate(true),previous_floor)
  var category:=default_category_for(canvas.design);select_category(category);select_tool({"outer":"rect","area":"plot","fence":"rail","items":"item"}[category])

func default_category_for(design: Dictionary) -> String:
 if not design.get("openSite",false):return "outer"
 var base_id:=str(design.get("id","")).split("@")[0]
 if base_id=="watchtower":return "items"
 return "fence" if base_id in ["palisade","woodgate","stonewall","reinforced_wall"] else "area"

func sync_floor_controls() -> void:
 if canvas.design.is_empty() or floor_controls.is_empty():return
 var has_upper:bool=canvas.design.has("upper")
 floor_controls[0].set_pressed_no_signal(canvas.active_floor==0);floor_controls[1].set_pressed_no_signal(canvas.active_floor==1)
 floor_controls[1].visible=has_upper;floor_add_button.visible=not has_upper
 floor_copy_button.visible=has_upper and canvas.active_floor==1 and not preview.visible and canvas.current_plan().get("rooms",[]).is_empty()
 floor_remove_button.visible=has_upper and canvas.active_floor==1 and not preview.visible
 if is_instance_valid(map_overlay):call_deferred("update_stage_layout")

func select_floor(index: int) -> void:
 if preview.walking:preview.stop_walking();walk_button.text="Walk"
 canvas.select_floor(index)
 sync_floor_controls()
 preview.set_active_floor(canvas.active_floor)
 mini_plan.show_design(canvas.current_plan())
 update_measurements(canvas.current_plan())
 sync_options_from_plan()
 status.text="First floor." if index==0 else "Second floor." if canvas.active_floor==1 else "Add a second floor first."

func toggle_roof() -> void:
 preview.set_roof_visible(not preview.roof_visible);refresh_web_view();update_roof_overlay()

func update_roof_overlay() -> void:
 if not is_instance_valid(roof_overlay) or not is_instance_valid(canvas):return
 roof_overlay.visible=preview.visible and not preview.walking and preview.roof_visible and not canvas.design.get("rooms",[]).is_empty()

func toggle_preview() -> void:
 if preview.walking:preview.stop_walking();walk_button.text="Walk"
 preview.visible=not preview.visible;canvas.visible=not preview.visible;status.visible=not preview.visible
 refresh_web_view();sync_floor_controls()
 dock_panel.visible=not preview.visible
 update_roof_overlay()
 mini_preview.visible=not preview.visible;mini_plan.visible=preview.visible;mini_title_label.text="Plan" if preview.visible else "3D preview"
 if preview.visible:preview.show_design(canvas.design)

func toggle_walk() -> void:
 if preview.walking:
  preview.stop_walking();walk_button.text="Walk";status.text="3D view.";refresh_web_view()
  return
 if not preview.visible:
  preview.visible=true;canvas.visible=false;status.visible=false;dock_panel.visible=false;roof_overlay.visible=false;mini_preview.visible=false;mini_plan.visible=true;mini_title_label.text="Plan";preview.show_design(canvas.design)
 if preview.start_walking(canvas.active_floor,canvas.current_plan()):walk_button.text="Stop walking";status.text="WASD moves, Shift runs, drag with the mouse to look around.";refresh_web_view()

func _input(event: InputEvent) -> void:
 if not is_visible_in_tree() or preview==null or not preview.walking:return
 if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
  toggle_walk()
  get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
 if not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode==KEY_ESCAPE:
  if preview.walking:toggle_walk()
  elif canvas.drag or canvas.panning or canvas.moving_item>=0:
   canvas.drag=false;canvas.panning=false;canvas.moving_item=-1;canvas.queue_redraw();status.text="Action cancelled."
  else:cancelled.emit();queue_free()
 elif event.ctrl_pressed and event.keycode==KEY_Z:
  restore_history(event.shift_pressed)
 elif event.ctrl_pressed and event.keycode==KEY_Y:restore_history(true)
 elif event.keycode==KEY_V:toggle_preview()
 elif event.keycode==KEY_F and preview.visible:toggle_walk()
 elif event.keycode==KEY_R and preview.visible and not preview.walking:toggle_roof()
 elif event.keycode in [KEY_Q,KEY_E] and preview.visible and not preview.walking:
  preview.yaw+=(-PI/6 if event.keycode==KEY_Q else PI/6);preview.update_camera()
 elif event.keycode==KEY_G and not preview.visible:snap_button.button_pressed=not snap_button.button_pressed
 elif event.keycode==KEY_L and not preview.visible:select_tool("move")
 elif event.keycode in [KEY_X,KEY_DELETE,KEY_BACKSPACE] and not preview.visible:select_tool("erase")
 elif event.keycode in [KEY_PLUS,KEY_EQUAL]:zoom_view(1.25)
 elif event.keycode==KEY_MINUS:zoom_view(0.8)
 elif event.keycode==KEY_0:reset_view()
 else:return
 get_viewport().set_input_as_handled()

func restore_history(redo: bool) -> void:
 if (canvas.future if redo else canvas.history).is_empty():return
 if preview.walking:preview.stop_walking();walk_button.text="Walk"
 canvas.drag=false;canvas.panning=false;canvas.moving_item=-1
 if redo:canvas.redo()
 else:canvas.undo()

func zoom_view(factor:float) -> void:
 if preview.visible:
  if not preview.walking:preview.distance=clampf(preview.distance/factor,4,50);preview.update_camera()
 else:canvas.zoom_at(canvas.size/2,factor)

func reset_view() -> void:
 if preview.visible:
  if not preview.walking:preview.distance=preview.initial_distance;preview.yaw=-0.61;preview.pitch=0.7130608329;preview.update_camera()
 else:canvas.view_scale=1.0;canvas.view_offset=Vector2.ZERO;canvas.queue_redraw()

func set_design_value(key: String,value: Variant) -> void:
 if canvas.design.is_empty():return
 if key=="houseType":
  if canvas.design.get(key)==value:return
  var building:Dictionary=canvas.design.duplicate(true);building[key]=value
  # A new type brings its own walls and roof; heights set by hand remain.
  for part in [building,building.get("upper")]:
   if part is Dictionary and part.has("shellChoices"):part.shellChoices=part.shellChoices.filter(func(k):return k not in ["wallStyle","roofForm","roofMat"])
  canvas.apply_design(building)
  return
 var shell:bool=key in HeritageTypes.CHOICES and HeritageTypes.covers(canvas.design)
 var known:Array=canvas.current_plan().get("shellChoices",[])
 if canvas.current_plan().get(key)==value and (not shell or key in known):return
 var next:Dictionary=canvas.current_plan().duplicate(true);next[key]=value
 if shell and key not in known:next.shellChoices=known+[key]
 canvas.commit_plan(next)

func set_field_value(key: String,value: Variant) -> void:
 var next:Dictionary=canvas.current_plan().duplicate(true)
 if not next.get("field") is Dictionary or next.field.get(key)==value:return
 next.field[key]=value;canvas.commit_plan(next)

# Undo, redo, reset and floor switches can all replace the active plan without
# going through an option button. Keep those controls in step with the plan.
func sync_options_from_plan() -> void:
 if canvas.design.is_empty() or build_choices==null:return
 var plan:Dictionary=canvas.current_plan()
 sync_roof_cards()
 update_roof_overlay()
 for key in ["build-wall","build-open"]:
  if tool_buttons.has(key):tool_buttons[key].set_pressed_no_signal(plan.get("build","wall") == ("wall" if key=="build-wall" else "open"))
 for entry in [[build_choices,"build","wall"],[wall_choices,"wallStyle",""],[roof_form_choices,"roofForm","gable"],[roof_choices,"roofMat","reed"],[base_choices,"base","none"],[porch_choices,"porch","none"],[column_choices,"columns","post"]]:
  var control:OptionButton=entry[0];var value:Variant=plan.get(entry[1],entry[2])
  for i in control.item_count:
   if control.get_item_metadata(i)==value:control.select(i);break
 height_choices.set_value_no_signal(float(plan.get("roofHeight",75)))
 var upper_limit:=maxf(160.,ceilf(float(plan.get("wallScale",100))*1.2))
 wall_height_choices.max_value=maxf(wall_height_choices.max_value,upper_limit)
 preview_wall_height.max_value=maxf(preview_wall_height.max_value,upper_limit)
 wall_height_choices.set_value_no_signal(float(plan.get("wallScale",100)))
 preview_roof_height.set_value_no_signal(float(plan.get("roofHeight",75)));preview_wall_height.set_value_no_signal(float(plan.get("wallScale",100)))
 preview_roof_label.text="Roof height   %d%%" % int(plan.get("roofHeight",75));preview_wall_label.text="Wall height   %d%%" % int(plan.get("wallScale",100))
 var field:Variant=plan.get("field");update_option_visibility()
 if field is Dictionary:
  for entry in [[field_edge_choices,"edge"],[field_crop_choices,"crop"]]:
   var control:OptionButton=entry[0]
   for i in control.item_count:
    if control.get_item_metadata(i)==field.get(entry[1]):control.select(i);break
