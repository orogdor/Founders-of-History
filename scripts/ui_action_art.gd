extends RefCounted

const ROOT:="res://assets/ui/"
const ART:={
	"back":"ui-art-v303_action_move", "map":"ui-art-v263_cmd_map",
	"layers":"ui-art-v303_map_layers", "focus":"ui-art-v303_action_focus",
	"zoom_in":"ui-art-v303_map_zoom_in", "zoom_out":"ui-art-v303_map_zoom_out",
	"walk":"ui-art-v263_unit_scout", "settler":"ui-art-v263_unit_settler",
	"city":"ui-art-v263_cmd_city", "house":"ui-art-v263_bld_house",
	"build":"ui-art-v263_cmd_build", "edit":"tech/stone_tools",
	"workers":"ui-art-v263_unit_worker", "army":"ui-art-v263_cmd_army",
	"guard":"ui-art-v263_unit_spearman", "wall":"ui-art-v263_bld_stonewall",
	"wood_wall":"tech/fortifications", "tower":"ui-art-v263_bld_watchtower",
	"food":"ui-art-v263_res_food", "wood":"ui-art-v263_res_wood",
	"stone":"ui-art-v263_res_stone", "gold":"ui-art-v263_res_gold",
	"pasture":"ui-art-v263_bld_pasture", "trade":"ui-art-v306_card_trade",
	"relations":"ui-art-v306_card_diplomacy", "journal":"tech/writing",
	"research":"ui-art-v263_cmd_research", "services":"tech/road_construction",
	"save":"tech/writing", "load":"tech/storage", "reroll":"ui-art-v263_cmd_explore",
	"pause":"ui-art-v306_pause", "play":"ui-art-v306_play",
	"stop":"ui-art-v303_action_stop", "settings":"ui-art-v306_settings"
}

static var textures: Dictionary={}

const GOODS:={
	"bread":"food","fish":"tech/fishing","grain":"ui-art-v263_res_grain",
	"clay":"ui-art-v263_res_clay","pottery":"tech/pottery","plank":"tech/woodworking",
	"copper":"ui-art-v263_res_copper","tin":"ui-art-v263_res_tin",
	"bronze":"tech/bronze","cutstone":"stone","iron":"ui-art-v263_res_iron",
	"weapons":"army","coal":"ui-art-v263_res_coal","ore":"ui-art-v263_res_iron",
	"machines":"tech/mechanics","paper":"tech/writing","fuel":"tech/petroleum",
	"steel":"tech/steelmaking","water":"ui-art-v263_res_water","flour":"tech/milling",
	"oil":"tech/oil_drilling","cloth":"tech/medieval_crafts","leather":"tech/animal_husbandry",
	"wool":"tech/animal_husbandry","tools":"medallions/tools","power":"tech/electricity"
}

static func texture(key: String) -> Texture2D:
	var id: String=ART.get(key,key)
	if not textures.has(id):
		var path:=ROOT+id+".webp"
		textures[id]=load(path) if ResourceLoader.exists(path) else load(ROOT+ART.trade+".webp")
	return textures[id]

static func decorate(button: Button,key: String,width:=23) -> void:
	var icon:=texture(key)
	if button.icon!=icon:button.icon=icon
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",width)
	if button.tooltip_text.is_empty():button.tooltip_text=button.text
	button.accessibility_name=button.tooltip_text

static func add_choice(button: OptionButton, picture: Texture2D, caption: String) -> void:
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",28)
	button.add_icon_item(picture,caption)
	button.get_popup().set_item_icon_max_width(button.item_count-1,28)

static func unit(kind: String) -> Texture2D:
	if kind=="fishing_boat":return texture("tech/fishing")
	if kind in ["transport","warship"]:return texture("tech/shipbuilding")
	var id: String="ui-art-v263_unit_"+kind
	return texture(id if ResourceLoader.exists(ROOT+id+".webp") else "army")

static func workplace(kind: String) -> String:
	var id:= "ui-art-v263_bld_"+kind
	return id if ResourceLoader.exists(ROOT+id+".webp") else "workers"

static func good(key: String) -> String:
	return str(GOODS.get(key, key if ART.has(key) else "trade"))


# Use the same artwork for pointer, touch and keyboard controls. The hit area
# includes the caption, even on a transparent part of the button.
static func medal(id: String, caption: String, action: Callable, selected := false, stacked := true) -> Button:
	var button := Button.new()
	button.flat = false
	button.icon = texture("medallions/" + id)
	button.expand_icon = true
	button.text = caption
	button.accessibility_name = caption
	button.tooltip_text = caption
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if stacked or caption.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if stacked and not caption.is_empty() else VERTICAL_ALIGNMENT_CENTER
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_constant_override("h_separation", 3)
	button.add_theme_constant_override("v_separation", 1)
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_font_override("font", preload("res://scripts/ui_theme.gd").bold())
	button.add_theme_color_override("font_color", Color("ffe198") if selected else Color("eddebd"))
	button.add_theme_color_override("icon_normal_color", Color.WHITE if selected else Color("e6e2d9"))
	button.add_theme_color_override("icon_hover_color", Color(1.2, 1.15, 1.05))
	# Transparent corners let the gilded surround show through.
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0,0,0,0)
		style.set_corner_radius_all(5)
		style.set_content_margin_all(3)
		if selected or state in ["hover","pressed"]:
			style.bg_color = Color("7a541b80") if selected else Color("6894b334")
			style.border_color = Color("ffcb69") if selected else Color("a58752")
			style.border_width_bottom = 2
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = Color("ffe198")
			style.set_border_width_all(1)
		button.add_theme_stylebox_override(state,style)
	button.pressed.connect(action)
	return button

static func picture(id: String, dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = dimensions
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
