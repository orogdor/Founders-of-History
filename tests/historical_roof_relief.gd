extends SceneTree
## Rendered A/B regression. Run with a real display driver at 800x450 or above.
## Optional FOH_ROOF_PROOF points to an existing directory for image pairs.
const Covers=preload("res://scripts/historical_roof_materials.gd")
const SAMPLES=["romanTile","tile","norseShingle","slate","reed","shingle","roofplank","earth","palm_mat"]
var output:=OS.get_environment("FOH_ROOF_PROOF")
var failures:=0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		print("HISTORICAL_ROOF_RELIEF skipped, needs a rendering device")
		quit()
		return
	run.call_deferred()

func take(label:String) -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if not output.is_empty() and not label.is_empty():
		if image.save_jpg(output.path_join(label+".jpg"),.929)!=OK:
			failures+=1
	return image

func run() -> void:
	var world:=Node3D.new()
	root.add_child(world)
	var camera:=Camera3D.new()
	world.add_child(camera)
	camera.fov=30.
	camera.current=true
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("2a2519")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("d4d8eb")
	environment.ambient_light_energy=.61
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure=.63
	camera.environment=environment
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-33,74,0)
	sun.light_color=Color("ffe7b5")
	sun.light_energy=.77
	world.add_child(sun)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(12.,12.)
	var tile:=MeshInstance3D.new()
	world.add_child(tile)
	tile.mesh=plane
	for cover:String in SAMPLES:
		# Only change the depth on a private copy. Cached game materials
		# must never depend on whether this test has run.
		var source:=Covers.screen(1) if cover=="palm_mat" else Covers.surface(cover,1)
		var mat:ShaderMaterial=source.duplicate()
		tile.material_override=mat
		var scale:Vector2=plane.size/Covers.SIZE.get(cover,Vector2(.95,.95))
		mat.set_shader_parameter("texture_scale",Vector3(scale.x,scale.y,1.))
		var d:=2.3 if cover=="romanTile" else 1.68
		camera.position=Vector3(d*.53,d*.76,d*.93)
		camera.look_at(Vector3.ZERO)
		var relief:=await take(cover)
		var repeat:=await take("")
		mat.set_shader_parameter("depth_m",0.)
		var flat:=await take(cover+"-flat")
		var delta:float=relief.compute_image_metrics(flat,false).mean
		var noise:float=relief.compute_image_metrics(repeat,false).mean
		print("ROOF ",cover," mean difference ",delta," repeat noise ",noise)
		if not is_finite(delta) or delta<maxf(.1,noise*3.):
			push_error("No measurable height response for "+cover)
			failures+=1
	print("HISTORICAL_ROOF_RELIEF ",SAMPLES.size()," materials, ",failures," failures")
	world.free()
	quit(1 if failures else 0)
