extends Control
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Rules=preload("res://scripts/mythic_rules.gd")
const AGES:=["Stone Age","Bronze Age","Iron Age","Medieval","Renaissance","Industrial era","Early modern"]
const ICON_PATHS:={
	"book":"M8 7 Q15 4 22 8 Q29 4 36 7 V34 Q29 31 22 35 Q15 31 8 34 Z M22 8 V35",
	"close":"M12 12 L32 32 M32 12 L12 32",
	"sword":"M12 34 L32 9 L36 7 L36 13 L16 36 M11 25 L23 35 M8 37 L13 32",
	"gift":"M7 17 H37 V25 H7 Z M10 25 V37 H34 V25 M22 17 V37 M22 17 C9 16 11 5 17 9 L22 17 C35 16 33 5 27 9 Z",
	"loot":"M8 18 Q8 10 16 10 H29 Q36 10 36 18 V34 H8 Z M8 21 H36 M19 18 H25 V25 H19 Z",
	"eye":"M5 22 Q22 3 39 22 Q22 41 5 22 Z M27 22 A5 5 0 1 1 17 22 A5 5 0 1 1 27 22",
	"shield":"M22 6 L35 11 V23 Q33 33 22 39 Q11 33 9 23 V11 Z M16 22 L20 27 L29 17",
	"paw":"M13 25 Q22 15 31 25 Q38 39 27 36 Q22 32 17 36 Q6 39 13 25 Z M10 12 A3 5 0 1 0 10 22 A3 5 0 1 0 10 12 M19 6 A3 5 0 1 0 19 16 A3 5 0 1 0 19 6 M29 7 A3 5 0 1 0 29 17 A3 5 0 1 0 29 7 M36 15 A3 5 0 1 0 36 25 A3 5 0 1 0 36 15",
	"heal":"M17 7 H27 V17 H37 V27 H27 V37 H17 V27 H7 V17 H17 Z",
	"clock":"M37 22 A15 15 0 1 1 7 22 A15 15 0 1 1 37 22 M22 11 V22 L30 27",
	"home":"M6 22 L22 8 L38 22 M11 19 V36 H33 V19 M19 36 V26 H25 V36",
	"warning":"M22 6 L40 37 H4 Z M22 16 V25 M22 30 V32"
}
static var icons: Dictionary={}
var host: Node
var world: Node
var launcher: Button
var shade: ColorRect
var catalog: PanelContainer
var cards: GridContainer
var inspector: PanelContainer
var portrait: TextureRect
var name_label: Label
var state_label: Label
var stats: HBoxContainer
var hp_bar: ProgressBar
var hint: Label
var action_row: HBoxContainer
var selected_id:=-1
var timer:=0.0
var cards_stamp:=""
var detail_stamp:=""
var show_rules:=false
var inspector_scroll: ScrollContainer
var observer:=preload("res://scripts/mythic_village_observer.gd").new()

static func icon(kind: String) -> Texture2D:
	if icons.has(kind):return icons[kind]
	var image:=Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44" viewBox="0 0 44 44"><path d="'+str(ICON_PATHS.get(kind,ICON_PATHS.book))+'" fill="none" stroke="#e8cb89" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>')
	icons[kind]=ImageTexture.create_from_image(image);return icons[kind]

static func style(background: Color,border: Color=Color("726344"),padding:=14.0) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new();box.bg_color=background;box.border_color=border;box.set_border_width_all(1);box.set_corner_radius_all(10)
	box.content_margin_left=padding;box.content_margin_right=padding;box.content_margin_top=padding;box.content_margin_bottom=padding
	box.shadow_color=Color(0,0,0,.35);box.shadow_size=8;return box

static func button(symbol: String,label: String,tooltip: String,action: Callable) -> Button:
	var b:=Button.new();b.icon=icon(symbol);b.text=label;b.tooltip_text=tooltip;b.expand_icon=true;b.add_theme_constant_override("icon_max_width",27)
	b.custom_minimum_size=Vector2(48,46);b.pressed.connect(action)
	b.add_theme_stylebox_override("normal",style(Color("1c3344"),Color("887044"),8))
	b.add_theme_stylebox_override("hover",style(Color("30485a"),Color("cfb570"),8))
	b.add_theme_stylebox_override("pressed",style(Color("122431"),Color("e9cf87"),8))
	b.add_theme_stylebox_override("focus",style(Color(0,0,0,0),Color("f5dc9c"),8))
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
	var font:=SystemFont.new();font.font_names=PackedStringArray(["Georgia","Times New Roman","serif"])
	theme=Theme.new();theme.default_font=font;theme.default_font_size=15;theme.set_color("font_color","Label",Color("e4e6d9"));theme.set_color("font_color","Button",Color("e9dfc5"))
	launcher=preload("res://scripts/ui_action_art.gd").medal("book","",toggle_catalog)
	launcher.tooltip_text="Creature atlas · B"
	add_child(launcher)
	shade=ColorRect.new();shade.color=Color(0.015,.025,.02,.72);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.visible=false;add_child(shade)
	shade.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:catalog.hide();shade.hide())
	catalog=PanelContainer.new();catalog.add_theme_stylebox_override("panel",preload("res://scripts/ui_theme.gd").gilt(20,22,22));catalog.visible=false;add_child(catalog)
	var body:=VBoxContainer.new();body.add_theme_constant_override("separation",16);catalog.add_child(body)
	var header:=HBoxContainer.new();body.add_child(header)
	var title:=Label.new();title.text="Atlas of the wild world";title.add_theme_font_size_override("font_size",27);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	header.add_child(button("close","","Close · Esc",toggle_catalog))
	var subtitle:=Label.new();subtitle.text="Encounters, nests and their guardians";subtitle.modulate=Color("a9b5a4");body.add_child(subtitle)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(scroll)
	cards=GridContainer.new();cards.columns=4;cards.add_theme_constant_override("h_separation",12);cards.add_theme_constant_override("v_separation",12);cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(cards)
	inspector=PanelContainer.new();inspector.visible=false;inspector.add_theme_stylebox_override("panel",style(Color("132837"),Color("9f8c5c"),16));add_child(inspector)
	inspector_scroll=ScrollContainer.new();inspector_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;inspector.add_child(inspector_scroll)
	var info:=VBoxContainer.new();info.size_flags_horizontal=Control.SIZE_EXPAND_FILL;info.add_theme_constant_override("separation",10);inspector_scroll.add_child(info)
	var row:=HBoxContainer.new();info.add_child(row)
	name_label=Label.new();name_label.add_theme_font_size_override("font_size",20);name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;row.add_child(name_label)
	row.add_child(button("close","","Close",func():inspector.hide();selected_id=-1))
	portrait=TextureRect.new();portrait.custom_minimum_size=Vector2(0,165);portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;info.add_child(portrait)
	state_label=Label.new();state_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;state_label.add_theme_color_override("font_color",Color("c7bc8c"));info.add_child(state_label)
	observer.row=HBoxContainer.new()
	observer.row.hide()
	info.add_child(observer.row)
	observer.watch=button("eye",tr("Watch village life"),tr("Follow a resident on the detail map"),func():
		observer.choose(host,world,Rules.site_by_id(host.game,selected_id)))
	observer.watch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	observer.watch.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	observer.row.add_child(observer.watch)
	observer.leave=button("close","",tr("Stop watching"),func():observer.stop(host))
	observer.row.add_child(observer.leave)
	hp_bar=ProgressBar.new();hp_bar.custom_minimum_size.y=7;hp_bar.show_percentage=false
	hp_bar.add_theme_stylebox_override("background",style(Color("0e1712"),Color("0e1712"),0));hp_bar.add_theme_stylebox_override("fill",style(Color("8ca562"),Color("8ca562"),0));info.add_child(hp_bar)
	stats=HBoxContainer.new();stats.alignment=BoxContainer.ALIGNMENT_CENTER;stats.add_theme_constant_override("separation",17);info.add_child(stats)
	action_row=HBoxContainer.new();action_row.alignment=BoxContainer.ALIGNMENT_CENTER;action_row.add_theme_constant_override("separation",8);info.add_child(action_row)
	var explain:=button("book","","Behaviour and ways to defend",func():show_rules=not show_rules;hint.visible=show_rules;relayout())
	explain.custom_minimum_size.y=38;info.add_child(explain)
	hint=Label.new();hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hint.visible=false;hint.add_theme_color_override("font_color",Color("b8c0af"));hint.add_theme_font_size_override("font_size",13);info.add_child(hint)
	get_viewport().size_changed.connect(relayout);relayout()

func reset() -> void:
	observer.stop(host)
	selected_id=-1;cards_stamp="";detail_stamp=""
	if inspector:inspector.hide()
	if catalog:catalog.hide();shade.hide()

func _input(event: InputEvent) -> void:
	if host.menu_open or is_instance_valid(host.house_designer_layer) or host.battle_view!=null:return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE and (catalog.visible or inspector.visible):
			catalog.hide();shade.hide();inspector.hide();selected_id=-1;get_viewport().set_input_as_handled()
		elif event.keycode==KEY_B and not get_viewport().gui_get_focus_owner() is LineEdit and not (is_instance_valid(host.fpv_walker) and host.fpv_walker.active):
			toggle_catalog();get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var walking: bool=is_instance_valid(host.fpv_walker) and host.fpv_walker.active
	launcher.visible=not host.game_hud.dock_menu.visible and not host.build_placement_mode and not host.menu_open and not host.paused and not walking and host.battle_view==null and not is_instance_valid(host.house_designer_layer) and not host.game_hud.research_screen.visible and not host.game_hud.building_inspector.visible
	if host.menu_open or walking or host.battle_view!=null:catalog.hide();shade.hide();inspector.hide()
	if host.game_hud and (host.game_hud.dock_menu.visible or host.game_hud.research_screen.visible or host.game_hud.building_inspector.visible):
		catalog.hide();shade.hide();inspector.hide()
	observer.update(host,world,selected_id,delta)
	timer+=delta
	if timer<.5:return
	timer=0
	if catalog.visible:refresh_cards()
	if inspector.visible:refresh_site()

func relayout() -> void:
	var viewport:=get_viewport_rect().size
	var anchor: Control=host.game_hud.elements.get("resource_layer")
	var compact: bool=viewport.x<720.0
	var side:=34.0 if compact else maxf(34.0,anchor.size.x)
	launcher.position=anchor.position+(Vector2(anchor.size.x+4.0,0.0) if compact else Vector2(0.0,anchor.size.y+4.0))
	launcher.custom_minimum_size=Vector2(side,side)
	launcher.size=launcher.custom_minimum_size
	launcher.accessibility_name="Creature atlas"
	var width:=minf(940,viewport.x-30);var height:=minf(690,viewport.y-80)
	catalog.position=Vector2((viewport.x-width)*.5,(viewport.y-height)*.5);catalog.size=Vector2(width,height)
	cards.columns=4 if width>=800 else 3 if width>=600 else 2
	var panel_width:=minf(340,viewport.x-24)
	var panel_height:=minf(520.0 if show_rules else 438.0,maxf(260,viewport.y-230))
	inspector.position=Vector2(viewport.x-panel_width-14,116);inspector.size=Vector2(panel_width,panel_height)
	if hint:hint.custom_minimum_size.x=panel_width-34

func portrait_texture(kind: String,variant:=0) -> Texture2D:
	var path:="res://assets/mythic/portraits/%s_%d.png"%[kind,posmod(variant,5)+1]
	if ResourceLoader.exists(path):return load(path)
	path="res://assets/mythic/portraits/%s_1.png"%kind
	return load(path) if ResourceLoader.exists(path) else null

func toggle_catalog() -> void:
	if not catalog.visible:close_other_panels()
	catalog.visible=not catalog.visible;shade.visible=catalog.visible
	if catalog.visible:inspector.hide();refresh_cards();relayout()

func refresh_cards() -> void:
	if not host.game.has("mythicWorld"):return
	var counts: Dictionary={};var first: Dictionary={}
	for site: Dictionary in host.game.mythicWorld.sites:
		if not world.seen(site):continue
		counts[site.kind]=int(counts.get(site.kind,0))+1
		if not first.has(site.kind):first[site.kind]=site
	var stamp:=str(counts)+str(cards.columns)
	if stamp==cards_stamp:return
	cards_stamp=stamp
	for child in cards.get_children():cards.remove_child(child);child.queue_free()
	for kind: String in Catalog.KINDS:
		var card:=button("","","",func():
			if first.has(kind):show_site(first[kind]);catalog.hide();shade.hide()
			else:show_description(kind))
		card.icon=null;card.custom_minimum_size=Vector2(190 if cards.columns==4 else 160,180);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.tooltip_text=Catalog.entry(kind).hint;cards.add_child(card)
		var contents:=VBoxContainer.new();contents.mouse_filter=Control.MOUSE_FILTER_IGNORE;contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);contents.offset_left=10;contents.offset_right=-10;contents.offset_top=8;contents.offset_bottom=-8;card.add_child(contents)
		var art:=TextureRect.new();art.texture=portrait_texture(kind);art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;art.custom_minimum_size.y=125;art.mouse_filter=Control.MOUSE_FILTER_IGNORE;contents.add_child(art)
		var name:=Label.new();name.text=Catalog.entry(kind).name;name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;contents.add_child(name)
		var count:=Label.new();count.text="%d nests discovered"%int(counts[kind]) if counts.has(kind) else "Undiscovered";count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;count.add_theme_font_size_override("font_size",11);count.modulate=Color("a0b09a");contents.add_child(count)

func show_description(kind: String) -> void:
	observer.stop(host)
	observer.row.hide()
	portrait.custom_minimum_size.y=165
	selected_id=-1;catalog.hide();shade.hide();inspector.show();name_label.text=Catalog.entry(kind).name;portrait.texture=portrait_texture(kind)
	state_label.text="Undiscovered";hint.text=Catalog.entry(kind).hint;hint.visible=true;show_rules=true;hp_bar.hide()
	for node in stats.get_children():stats.remove_child(node);node.queue_free()
	for node in action_row.get_children():action_row.remove_child(node);node.queue_free()
	relayout()

func show_site(site: Dictionary) -> void:
	observer.stop(host)
	close_other_panels()
	selected_id=int(site.id);inspector.show();show_rules=false;hint.hide();detail_stamp="";refresh_site();relayout()

func close_other_panels() -> void:
	if not host.game_hud:return
	var hud: Control=host.game_hud
	if hud.dock_menu.visible:hud.dock_menu.close_menu()
	if hud.research_screen.visible:hud.research_screen.close_screen()
	hud.building_inspector.hide();hud.stores_panel.hide();hud.tile_panel.hide()

func stat(symbol: String,text: String,tooltip: String) -> void:
	var row:=HBoxContainer.new();row.tooltip_text=tooltip;stats.add_child(row)
	var picture:=TextureRect.new();picture.texture=icon(symbol);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.custom_minimum_size=Vector2(24,24);row.add_child(picture)
	var number:=Label.new();number.text=text;row.add_child(number)

func refresh_site() -> void:
	if selected_id<0:return
	var site:=Rules.site_by_id(host.game,selected_id)
	if site.is_empty() or not world.seen(site):inspector.hide();return
	observer.refresh(host,world,site)
	portrait.custom_minimum_size.y=112 if observer.row.visible else 165
	var party:=Rules.nearby_party(host.game,site)
	var stopped: bool=host.paused or host.simulation_paused or host.menu_open
	var can_act:=not party.is_empty() and not stopped
	var can_attack: bool=can_act and host.game.get("armies",[]).has(party)
	var stamp:=str([site.phase,Rules.health(site),site.age,site.settled,site.loot,can_act,can_attack,stopped,site.get("pacifiedUntil",0)>float(host.game.time),site.get("naturePressure",{}),site.get("campStores",{}),site.get("crafts",[]),site.get("waterStore",0),site.get("workshopTools",0)])
	if stamp==detail_stamp:return
	detail_stamp=stamp;name_label.text=tr(Catalog.title(site));portrait.texture=portrait_texture(site.kind,int(site.members[0].variant))
	var peaceful: bool=float(site.get("pacifiedUntil",0))>float(host.game.time)
	state_label.text="Pacified" if peaceful else "Defeated" if not Rules.alive(site) else "The village defends its surroundings" if site.kind=="orc" and site.settled else "Roaming" if site.phase=="migrate" else "On a raid" if site.phase=="away" else "Agitated" if int(site.angerTeam)>=0 else "Guards a treasure" if site.kind=="dragon" else "Peaceful" if site.kind in ["unicorn","forest_spirit","stone_golem"] else "Guards a nest"
	hint.text=Catalog.entry(site.kind).hint
	if site.kind in ["orc","goblin"] and site.has("waterStore"):
		var source: Dictionary=site.get("waterSource",{})
		var water_label: String = {"river":"river","lake":"lake","spring":"allikas"}.get(source.get("kind",""),"puudub")
		hint.text+="
Magevesi: %s (%d varus) · tarberiistad: %d."%[water_label,int(site.waterStore),int(site.get("workshopTools",0))]
		if Rules.Water.dry(site):state_label.text="Fresh water ran out"
	if site.kind=="orc" and Rules.Tribes.nature_level(site,0)>=Rules.Tribes.nature_limit(site):
		state_label.text="Guards a larger area because of your actions"
	if site.kind=="goblin":
		var crafts:=Rules.Tribes.craft_status(site)
		if not crafts.is_empty():hint.text+="\nAdapted techniques: "+crafts+"."
	if stopped:hint.text+="\nContinue the game to act."
	elif party.is_empty():hint.text+="\nTo act, bring a settler or an army next to the nest."
	state_label.text=tr(state_label.text)
	portrait.tooltip_text=hint.text;state_label.tooltip_text=hint.text
	var maximum:=0.0;var living:=0
	for member: Dictionary in site.members:maximum+=float(member.maxHp);living+=int(float(member.hp)>0)
	hp_bar.show();hp_bar.max_value=maximum;hp_bar.value=Rules.health(site);hp_bar.tooltip_text="%.0f / %.0f"%[Rules.health(site),maximum]
	for node in stats.get_children():stats.remove_child(node);node.queue_free()
	stat("paw",str(living),"Living creatures")
	stat("home","%d · %d"%[int(site.c)+1,int(site.r)+1],"Nest map tile")
	if site.kind=="orc":stat("sword","×2",AGES[clampi(int(site.age),0,6)]+" · melee ×2, stone throw bow /3")
	if site.kind in ["orc","goblin"] and site.has("campStores"):
		stat("home","%d / %d"%[int(site.campStores.food),int(site.campStores.wood)],"Village stores: food / wood")
	if site.kind=="goblin" and not site.get("crafts",[]).is_empty():
		stat("book",str(site.crafts.size()),Rules.Tribes.craft_status(site))
	for node in action_row.get_children():action_row.remove_child(node);node.queue_free()
	action_row.add_child(button("eye","","Focus on the nest and open the detail map",func():
		if host.detail_mode:host.toggle_detail()
		host.selected=Rules.tile(site);host.open_selected_tile();host.camera_target=Vector3(site.x,0,site.z);host.zoom=40;host.update_camera()))
	if Rules.alive(site):
		if site.kind in ["troll","forest_spirit","bog_beast","stone_golem","unicorn","dragon"]:
			var cost: String="20 wood" if site.kind=="forest_spirit" else "20 stone" if site.kind=="stone_golem" else "20 gold" if site.kind=="dragon" else "10 food"
			var give:=button("gift","","Bring an offering · "+cost,act.bind("offer"));give.disabled=not can_act;action_row.add_child(give)
		var attack:=button("sword","","Attack · may provoke revenge" if can_attack else "To attack, bring an army next to the nest and continue the game",act.bind("attack"));attack.disabled=not can_attack;action_row.add_child(attack)
	if not site.loot.is_empty():
		var take:=button("loot","","Take the spoils · taking a living dragon's treasure angers it",act.bind("loot"));take.disabled=not can_act;action_row.add_child(take)
	relayout()

func act(action: String) -> void:
	if host.paused or host.menu_open or host.simulation_paused:return
	var result:=Rules.act(host.game,selected_id,action)
	host.update_status(str(result.get("error",result.get("text",""))));detail_stamp="";refresh_site()
