extends Control

const GAME_SCENE := "res://main.tscn"
const COVER := preload("res://assets/ui/ui-art-v304_chronicle.webp")
const RendererSettings := preload("res://scripts/renderer_settings.gd")

var status: Label
var progress_bar: ProgressBar
var retry: Button
var loading_progress: Array = []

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
	retry.text = "Proovi uuesti"
	retry.pressed.connect(load_game)
	layout.add_child(retry)
	start_boot.call_deferred()

func start_boot() -> void:
	if not RendererSettings.startup(get_tree()):
		load_game()

func load_game() -> void:
	retry.hide()
	progress_bar.show()
	progress_bar.indeterminate = false
	progress_bar.value = 0
	status.text = "Mäng laadib…"
	var result := ResourceLoader.load_threaded_request(GAME_SCENE, "PackedScene")
	if result != OK:
		show_error(result)
	else:
		set_process(true)

func _process(_delta: float) -> void:
	var loading := ResourceLoader.load_threaded_get_status(GAME_SCENE, loading_progress)
	if loading == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not loading_progress.is_empty():progress_bar.value = float(loading_progress[0]) * 100.0
		return
	if loading != ResourceLoader.THREAD_LOAD_LOADED:
		show_error(ERR_CANT_OPEN)
		return
	set_process(false)
	var scene := ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene
	if scene == null:
		show_error(ERR_INVALID_DATA)
		return
	progress_bar.indeterminate = true
	status.text = "Maailmakaarti laaditakse…"
	await get_tree().process_frame
	await get_tree().process_frame
	var result := get_tree().change_scene_to_packed(scene)
	if result != OK:show_error(result)

func show_error(error: Error) -> void:
	set_process(false)
	push_error("Mängu põhivaadet ei saanud avada: " + error_string(error))
	status.text = "Mängu laadimine ebaõnnestus."
	progress_bar.hide()
	retry.show()
