extends SceneTree
# Run with a graphics driver and Terrain3D installed. A blank, unbound or
# checkerboard ground must not pass even if the native node exists.
const Surface = preload("res://scripts/terrain_surface.gd")
const Coast = preload("res://scripts/coastal_habitats.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func run() -> void:
	if not Surface.available():
		push_error("A windowed renderer with Terrain3D is required.")
		quit(2)
		return
	root.size = Vector2i(480, 320)
	var parent := Node3D.new()
	root.add_child(parent)
	var camera := Camera3D.new()
	parent.add_child(camera)
	camera.position = Vector3(0, 12, 6)
	camera.look_at(Vector3.ZERO)
	var focus := Node3D.new()
	parent.add_child(focus)
	var sun := DirectionalLight3D.new()
	parent.add_child(sun)
	sun.rotation_degrees.x = -65
	var water := Image.create_empty(4, 4, false, Image.FORMAT_R8)
	Coast.water_cells = ImageTexture.create_from_image(water)
	for campaign in [true, false, true]:
		var job := {"campaign":campaign, "spacing":0.25 if campaign else 1.0,
			"atlas":Vector2(4850,3575), "bounds":Vector2(20,20), "meshes":[]}
		var images := Surface.rasterize(job)
		images.height.fill(Color(3,0,0))
		images.tint.fill(Color("#87994e"))
		images.tint.generate_mipmaps()
		images.attributes.fill(Color(25,0,0,0))
		var ground := Surface.display(parent,camera,focus,job,images)
		check(ground != null, "Ground creation failed")
		if ground == null:
			continue
		for point in [Vector3(images.origin.x,0,images.origin.y),Vector3.ZERO]:
			focus.position = point
			camera.position = point + Vector3(0,12,6)
			for i in 5:
				await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var green := 0
		var count := 0
		var low := 1.0
		var high := 0.0
		for x in range(120,360,3):
			for y in range(80,240,3):
				var color := shot.get_pixel(x,y)
				count += 1
				if color.g > color.b + .02:
					green += 1
				low = minf(low,color.g)
				high = maxf(high,color.g)
		print("campaign=",campaign," green=",green,"/",count," range=",high-low)
		check(green > count*.75 and high-low > .025, "No painted grass visible")
		ground.queue_free()
		await process_frame
	check(Surface.display(parent,camera,focus,{"campaign":true},{}) == null,"Invalid images accepted")
	quit(1 if failures else 0)
