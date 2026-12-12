extends SceneTree
# GPU regression: two adjacent production ground instances must match one
# uninterrupted ground projected over the same metres. A deliberately broken
# origin is the positive control. Run with a real renderer, not --headless:
# godot --rendering-method gl_compatibility -s tests/terrain_paint_seams.gd [-- OUTPUT_DIR]
const Terrain = preload("res://scripts/detail_terrain.gd")
const Ground = preload("res://scripts/detail_ground_material.gd")
const Coast = preload("res://scripts/coastal_habitats.gd")
const TILE = Vector2(225., 195.)
const MAP_ORIGIN = Vector2(73., 78.) * TILE
const MEADOW = Color("#93a26d")
const WOODS = Color("#788250")

var scene := Node3D.new()
var camera := Camera3D.new()
var plane: ArrayMesh
var folder := ""
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func tile(center: Vector2, uv_origin: Vector2, tint: Color, forest: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = Ground.make_material(tint, forest)
	mesh.set_instance_shader_parameter("painted_world_origin", uv_origin)
	mesh.position = Vector3(center.x, 0., center.y)
	scene.add_child(mesh)
	return mesh

func neighbour_color(mesh: MeshInstance3D, left: bool, axis: Vector2i) -> void:
	var here := Color(WOODS.r, WOODS.g, WOODS.b, 1.) if left else Color(MEADOW.r, MEADOW.g, MEADOW.b, 0.)
	var there := Color(MEADOW.r, MEADOW.g, MEADOW.b, 0.) if left else Color(WOODS.r, WOODS.g, WOODS.b, 1.)
	mesh.set_instance_shader_parameter("blend_neighbours", true)
	for key: String in Ground.NEIGHBOURS:
		var step_dir: Vector2i = Ground.NEIGHBOURS[key]
		var side := step_dir.x * axis.x + step_dir.y * axis.y
		mesh.set_instance_shader_parameter(key, there if (side > 0 if left else side < 0) else here)

func shot(label: String) -> Image:
	for frame in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not folder.is_empty(): image.save_png(folder.path_join(label + ".png"))
	return image

# Mean difference in displayed 8-bit RGB levels per channel over the seam crop.
func difference(a: Image, b: Image, axis: Vector2i, positive_side_only := false) -> float:
	var result := 0.
	var count := 0
	var center := a.get_size() / 2
	for along in range(-130, 130, 2):
		for crosswise in range(3 if positive_side_only else -16, 16):
			var xy := center + axis * crosswise + Vector2i(-axis.y, axis.x) * along
			var x := a.get_pixelv(xy)
			var y := b.get_pixelv(xy)
			result += absf(x.r-y.r) + absf(x.g-y.g) + absf(x.b-y.b)
			count += 3
	return result * 255. / count

func measure(axis: Vector2i, prefix: String = "") -> void:
	var half_span := Vector2(axis) * TILE * .5
	var mid := MAP_ORIGIN + half_span
	var single := tile(Vector2.ZERO, mid, MEADOW, 0.)
	var label := prefix + ("east" if axis == Vector2i.RIGHT else "south")
	var reference := await shot(label + "_reference")
	single.hide()
	var left := tile(-half_span, MAP_ORIGIN, MEADOW, 0.)
	var right := tile(half_span, mid + half_span, MEADOW, 0.)
	var matched := await shot(label + "_matched")
	right.set_instance_shader_parameter("painted_world_origin", mid + half_span + Vector2(43., -27.))
	var broken := await shot(label + "_broken")
	var seam_error := difference(reference, matched, axis)
	var broken_error := difference(reference, broken, axis, true)
	print("GROUND_PIXEL_SEAM ",label, " mean_rgb_levels=", snappedf(seam_error,.001), " wrong_origin=",snappedf(broken_error,.001))
	if seam_error > 2. or broken_error <= seam_error + 2.5:
		failures += 1
		push_error("Aligned painted ground must match its continuous reference and the offset control must not.")
	# Test actual different neighbouring biome tints in the production shader:
	# while blending, neither material is allowed to jump at the tile boundary.
	left.material_override = Ground.make_material(WOODS, 1.)
	right.set_instance_shader_parameter("painted_world_origin", mid + half_span)
	neighbour_color(left, true, axis)
	neighbour_color(right, false, axis)
	var cross := await shot(label + "_biomes")
	var center := cross.get_size() / 2
	var seam_delta := 0.
	var ordinary := 0.
	var samples := 0
	for along in range(-135, 135):
		var p := center + Vector2i(-axis.y, axis.x) * along
		for i in range(-6, 6):
			var lo := cross.get_pixelv(p+axis*i)
			var hi := cross.get_pixelv(p+axis*(i+1))
			var d := (absf(lo.r-hi.r)+absf(lo.g-hi.g)+absf(lo.b-hi.b))*85.
			if i == -1: seam_delta += d
			else: ordinary += d / 11.
		samples += 1
	seam_delta /= samples; ordinary /= samples
	print("BIOME_PIXEL_SEAM ",label," center_rgb_levels=",snappedf(seam_delta,.001)," adjacent=",snappedf(ordinary,.001))
	if seam_delta > ordinary * 1.65 + 1.5:
		failures += 1
		push_error("Forest/meadow centre seam is sharper than nearby terrain variation.")
	single.free();left.free();right.free()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A real rendering driver is required for terrain pixel checks.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(640, 480)
	root.add_child(scene)
	current_scene = scene
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#abbaac")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d3d9db")
	env.ambient_light_energy = .66
	var world := WorldEnvironment.new();world.environment = env;scene.add_child(world)
	var sun := DirectionalLight3D.new();sun.rotation_degrees = Vector3(-52.,-28.,0.);sun.light_energy=1.05;scene.add_child(sun)
	var empty := Image.create_empty(1,1,false,Image.FORMAT_R8);empty.fill(Color.BLACK)
	Coast.water_cells = ImageTexture.create_from_image(empty)
	RenderingServer.global_shader_parameter_set("founders_coast_phase", Coast.phase(3141))
	var heights := [];heights.resize(81);heights.fill(9.)
	var visual := PackedVector4Array();visual.resize(289);visual.fill(Vector4(30.,0.,9.,0.))
	plane = Terrain.build_mesh(heights, Vector2.ZERO, visual)
	scene.add_child(camera)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 46.
	camera.position = Vector3(0.,36.,0.)
	camera.look_at(Vector3(0.,9.,0.),Vector3.FORWARD)
	await measure(Vector2i.RIGHT)
	await measure(Vector2i.DOWN)
	RenderingServer.global_shader_parameter_set("founders_snow", 0.65)
	await measure(Vector2i.RIGHT, "snow_")
	await measure(Vector2i.DOWN, "snow_")
	RenderingServer.global_shader_parameter_set("founders_snow", 0.0)
	RenderingServer.global_shader_parameter_set("founders_rain", 1.0)
	await measure(Vector2i.RIGHT, "rain_")
	await measure(Vector2i.DOWN, "rain_")
	RenderingServer.global_shader_parameter_set("founders_rain", 0.0)
	print("GROUND_PIXEL_SEAMS ",failures," failures")
	quit(1 if failures else 0)
