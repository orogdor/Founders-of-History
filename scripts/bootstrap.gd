extends Control

const GAME_SCENE := "res://main.tscn"
const COVER := preload("res://assets/ui/ui-art-v304_chronicle.webp")
const RendererSettings := preload("res://scripts/renderer_settings.gd")

var status: Label
var progress_bar: ProgressBar
var retry: Button
# Warm the most expensive dependencies over separate frames. Loading the
# full scene graph with load_threaded_request retains script references in
# Godot 4.7.2. These are cache hints, not a second list of required scripts.
const WARMUP := [
	"naval_rules", "detail_landscape", "human_factory", "detail_view",
	"battle_view", "ai_research", "world_merchants", "web_hud",
	"world_vegetation", "mythic_world", "residential_growth", "house_plan_panel"
]
var cached_scripts: Array[Resource] = []

# The player-facing language is English (design rule). Without this the
# operating system's locale picked partial translations and mixed languages.
const PLAYER_LOCALE := "en"

func _enter_tree() -> void:
	TranslationServer.set_locale(PLAYER_LOCALE)

func _ready() -> void:
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var image := TextureRect.new()
	image.texture = COVER
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(image)
	var shade := ColorRect.new()
	shade.color = Color("091523c7")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var layout := VBoxContainer.new()
	layout.custom_minimum_size.x = 280
	layout.add_theme_constant_override("separation", 14)
	center.add_child(layout)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "serif"])
	var title := Label.new()
	title.text = "Founders of History"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", serif)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("f6dfaa"))
	layout.add_child(title)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("f1e7ce"))
	layout.add_child(status)
	progress_bar = ProgressBar.new()
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size.y = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("c4a265")
	fill.set_corner_radius_all(2)
	progress_bar.add_theme_stylebox_override("fill", fill)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("334758")
	track.set_corner_radius_all(2)
	progress_bar.add_theme_stylebox_override("background", track)
	layout.add_child(progress_bar)
	retry = Button.new()
	retry.text = "Try again"
	retry.pressed.connect(load_game)
	layout.add_child(retry)
	start_boot.call_deferred()

func start_boot() -> void:
	if not RendererSettings.startup(get_tree()):
		load_game()

func load_game() -> void:
	retry.hide()
	progress_bar.show()
	progress_bar.value = 0
	status.text = "Loading the game…"
	cached_scripts.clear()
	set_process(true)

func _process(_delta: float) -> void:
	var step := cached_scripts.size()
	if step < WARMUP.size():
		var path := "res://scripts/%s.gd" % WARMUP[step]
		cached_scripts.append(load(path) if ResourceLoader.exists(path) else null)
		progress_bar.value = (step + 1) * 100.0 / (WARMUP.size() + 1)
		return
	set_process(false)
	var scene := load(GAME_SCENE) as PackedScene
	cached_scripts.clear()
	if scene == null:
		show_error(ERR_INVALID_DATA)
		return
	progress_bar.value = 100
	status.text = "Opening the main menu…"
	await get_tree().process_frame
	await get_tree().process_frame
	var result := get_tree().change_scene_to_packed(scene)
	if result != OK:show_error(result)

func show_error(error: Error) -> void:
	set_process(false)
	push_error("Mängu põhivaadet ei saanud avada: " + error_string(error))
	status.text = "The game could not be loaded."
	progress_bar.hide()
	retry.show()
