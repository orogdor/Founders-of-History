extends RefCounted

const SETTINGS_PATH := "user://kuningriigid_godot_settings.cfg"
const VULKAN := "vulkan"
const OPENGL := "opengl"
const DEFAULT_RENDERER := VULKAN
const ATTEMPT := "--founders-vulkan-start"
const FORCE_OPENGL := "--founders-opengl"
const FALLBACK_NOTICE := "Starting Vulkan failed. The game uses OpenGL."

static func available() -> bool:
	return OS.get_name() in ["Windows", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] and DisplayServer.get_name() != "headless" and not EngineDebugger.is_active()

static func active() -> String:
	var driver := RenderingServer.get_current_rendering_driver_name()
	return OPENGL if driver.begins_with("opengl") else driver

static func startup(tree: SceneTree) -> bool:
	if not available():
		return false
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var args := OS.get_cmdline_user_args()
	var attempt := args.has(ATTEMPT)
	if config.get_value("graphics", "vulkan_starting", false):
		if attempt and active() == VULKAN:
			return false
		config.set_value("graphics", "renderer", OPENGL)
		config.erase_section_key("graphics", "vulkan_starting")
		config.save(SETTINGS_PATH)
		tree.set_meta("renderer_notice", FALLBACK_NOTICE)
		return false
	if args.has(FORCE_OPENGL) or active() == VULKAN:
		return false
	# Vulkan is the default: it handles many draw calls with less processor time.
	# A failed Vulkan start is caught above and falls back to OpenGL for good.
	if config.get_value("graphics", "renderer", DEFAULT_RENDERER) == VULKAN:
		if restart(tree, VULKAN) == OK:
			return true
		tree.set_meta("renderer_notice", "The Vulkan restart could not be prepared.")
	return false

static func confirm_startup() -> void:
	if not OS.get_cmdline_user_args().has(ATTEMPT) or active() != VULKAN:
		return
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK and config.has_section_key("graphics", "vulkan_starting"):
		config.erase_section_key("graphics", "vulkan_starting")
		config.save(SETTINGS_PATH)

static func restart(tree: SceneTree, renderer: String) -> Error:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("graphics", "renderer", renderer)
	if renderer == VULKAN:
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
	if renderer == VULKAN:
		args.append_array(["--rendering-method", "mobile", "--rendering-driver", "vulkan"])
		user_args.append(ATTEMPT)
	else:
		args.append_array(["--rendering-method", "gl_compatibility"])
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	return args
