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
	"weapons":"army","coal":"ui-art-v263_res_coal"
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

