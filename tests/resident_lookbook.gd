extends SceneTree
## Render the real, rigged residents. Pass an output directory, then optionally
## a climate, a first and last era, a seed offset and a turn in degrees.
const People = preload("res://scripts/human_factory.gd")
const Motion = preload("res://scripts/human_motion.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")
const HC = preload("res://scripts/hc_body.gd")
const CLIMATES := ["mild","cold","hot","wet"]
const JOBS := ["","farm","merchant","tailor","fisher","","builder","inn","weaver","orchard"]
const SEEDS := [82,14,43,117,49,135,13,721,90,67]
var stage := Node3D.new()
var camera := Camera3D.new()
var folder: String

func _initialize() -> void:
	run.call_deferred()

func light_node(angle: Vector3, color: Color, energy: float, shadow := false) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angle
	sun.light_energy = energy
	sun.light_color = color
	sun.shadow_enabled = shadow
	sun.directional_shadow_max_distance = 15.
	sun.shadow_normal_bias = .55
	stage.add_child(sun)

func setup() -> void:
	root.add_child(stage)
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("23323a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cedce4")
	env.ambient_light_energy = .66
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .82
	sky.environment = env
	stage.add_child(sky)
	var ground := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(30,25)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = """shader_type spatial;
		render_mode specular_disabled;
		void fragment() {
			float d = smoothstep(.015,.22,abs(UV.y-.5));
			ALBEDO=mix(vec3(.26,.253,.205),vec3(.11,.155,.17),d);
		}"""
	mesh.material = paint
	ground.mesh = mesh
	ground.position.y = -.012
	stage.add_child(ground)
	light_node(Vector3(-37,33,0),Color("ffebce"),.78,true)
	light_node(Vector3(-27,-145,0),Color("ffdfaa"),.57)
	light_node(Vector3(-15,-50,0),Color("cedfff"),.20)
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.current = true
	root.msaa_3d = Viewport.MSAA_4X

func shot(path: String, at: Vector3, width: float, angle: float) -> void:
	camera.size = width
	camera.position = at + Vector3(0,sin(angle),cos(angle))*5.
	camera.look_at(at,Vector3.UP)
	for frame in 2:await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(folder.path_join(path+".png")) != OK:
		push_error("Could not save " + path)
		quit(1)
	print("SHOT ",path)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		printerr("Use a renderer and -- <directory> [mild|cold|hot|wet|portraits|all] [first] [last] [offset] [yaw]")
		quit(2)
		return
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var mode := args[1] if args.size()>1 else "all"
	var first := int(args[2]) if args.size()>2 else 0
	var last := int(args[3]) if args.size()>3 else 6
	var offset := int(args[4]) if args.size()>4 else 0
	var yaw := deg_to_rad(float(args[5])) if args.size()>5 else 0.
	setup()
	for weather in (CLIMATES if mode=="all" else [mode]):
		Tailor.climate = "mild" if mode=="portraits" else weather
		for era in range(first,last+1):
			for row in (1 if mode=="portraits" else 2):
				var group := Node3D.new()
				stage.add_child(group)
				for i in 5:
					var idx := row*5+i
					var body := "man" if idx%2==0 else "woman"
					var person := People.create(body,era,JOBS[idx],SEEDS[idx]+offset)
					person.scale = Vector3.ONE*People.CALLER_SCALE
					person.position.x = (i-2)*.94
					person.rotation.y = yaw+(.11 if idx%2==0 else -.11)
					group.add_child(person)
					Motion.new().apply(person,1.+i*.12,false,"")
				await process_frame
				if mode=="portraits":
					for i in group.get_child_count():
						var skel := HC.find_skeleton(group.get_child(i))
						var bone := skel.find_bone("head")
						if bone<0:bone=skel.find_bone("Head")
						var point := skel.to_global(skel.get_bone_global_pose(bone).origin)
						await shot("head_%d_%d"%[era,i],point+Vector3.UP*.045,.65,.065)
				else:
					await shot("%s_%d_%d"%[weather,era,row],Vector3(0,.965,0),4.8,.086)
				group.queue_free()
				await process_frame
	stage.queue_free()
	for i in 5:await process_frame
	print("LOOKBOOK_OK")
	quit()
