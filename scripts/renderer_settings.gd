extends RefCounted

const SETTINGS_PATH := "user://kuningriigid_godot_settings.cfg"
## Forward+ on Vulkan: bounced light, corner shade, light shafts and flame shadows.
const VULKAN := "vulkan"
## The lighter Vulkan renderer without them, for slower graphics cards.
const VULKAN_BASIC := "vulkan_basic"
const OPENGL := "opengl"
const DEFAULT_RENDERER := VULKAN
const ATTEMPT := "--founders-vulkan-start"
const FORCE_OPENGL := "--founders-opengl"
const FALLBACK_NOTICE := "Starting Vulkan failed. The game uses OpenGL."
const BASIC_NOTICE := "Vulkan with advanced lighting did not start. The game uses basic Vulkan."

static func available() -> bool:
	return OS.get_name() in ["Windows", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] and DisplayServer.get_name() != "headless" and not EngineDebugger.is_active()

static func active() -> String:
	var driver := RenderingServer.get_current_rendering_driver_name()
	if driver.begins_with("opengl"):
		return OPENGL
	return VULKAN_BASIC if driver == VULKAN and RenderingServer.get_current_rendering_method() == "mobile" else driver

static func on_vulkan() -> bool:
	return active() in [VULKAN, VULKAN_BASIC]

static func startup(tree: SceneTree) -> bool:
	if not available():
		return false
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var args := OS.get_cmdline_user_args()
	var attempt := args.has(ATTEMPT)
	if config.get_value("graphics", "vulkan_starting", false):
		if attempt and on_vulkan():
			show_kept_notice(tree, config)
			return false
		# One step down at a time: a card that cannot run Forward+ may still run the
		# lighter Vulkan renderer, which needs less processor time than OpenGL.
		if config.get_value("graphics", "renderer", DEFAULT_RENDERER) == VULKAN and not args.has(FORCE_OPENGL):
			config.set_value("graphics", "renderer_notice", BASIC_NOTICE)
			config.save(SETTINGS_PATH)
			if restart(tree, VULKAN_BASIC) == OK:
				return true
		config.load(SETTINGS_PATH)
		if config.has_section_key("graphics", "renderer_notice"):
			config.erase_section_key("graphics", "renderer_notice")
		config.set_value("graphics", "renderer", OPENGL)
		config.erase_section_key("graphics", "vulkan_starting")
		config.save(SETTINGS_PATH)
		tree.set_meta("renderer_notice", FALLBACK_NOTICE)
		return false
	if args.has(FORCE_OPENGL) or on_vulkan():
		return false
	# Vulkan is the default: it handles many draw calls with less processor time.
	# A failed Vulkan start is caught above and falls back to OpenGL for good.
	var wanted: String = config.get_value("graphics", "renderer", DEFAULT_RENDERER)
	if wanted in [VULKAN, VULKAN_BASIC]:
		if restart(tree, wanted) == OK:
			return true
		tree.set_meta("renderer_notice", "The Vulkan restart could not be prepared.")
	return false

static func show_kept_notice(tree: SceneTree, config: ConfigFile) -> void:
	if not config.has_section_key("graphics", "renderer_notice"):
		return
	tree.set_meta("renderer_notice", str(config.get_value("graphics", "renderer_notice")))
	config.erase_section_key("graphics", "renderer_notice")
	config.save(SETTINGS_PATH)

static func confirm_startup() -> void:
	if not OS.get_cmdline_user_args().has(ATTEMPT) or not on_vulkan():
		return
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK and config.has_section_key("graphics", "vulkan_starting"):
		config.erase_section_key("graphics", "vulkan_starting")
		config.save(SETTINGS_PATH)

static func restart(tree: SceneTree, renderer: String) -> Error:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("graphics", "renderer", renderer)
	if renderer != OPENGL:
		config.set_value("graphics", "vulkan_starting", true)
	elif config.has_section_key("graphics", "vulkan_starting"):
		config.erase_section_key("graphics", "vulkan_starting")
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		return error
	OS.set_restart_on_exit(true, restart_arguments(renderer))
	tree.quit()
	return OK

static func restart_arguments(renderer: String) -> PackedStringArray:
	var args := PackedStringArray()
	# Godot omits --path and the engine's renderer flags in get_cmdline_args().
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(OS.get_cmdline_args())
	var user_args := OS.get_cmdline_user_args()
	for marker in [ATTEMPT, FORCE_OPENGL]:
		var index := user_args.find(marker)
		if index >= 0:
			user_args.remove_at(index)
	if renderer != OPENGL:
		args.append_array(["--rendering-method", "forward_plus" if renderer == VULKAN else "mobile", "--rendering-driver", "vulkan"])
		user_args.append(ATTEMPT)
	else:
		args.append_array(["--rendering-method", "gl_compatibility"])
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	return args
