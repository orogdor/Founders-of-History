extends SceneTree
## Proovipilt seltskonnast: viis inimest istub ja sööb ringis (näoga keskele, pilk vaheldub
## seltskonna liikmete vahel) ja kaks vestlejat seisavad teineteise poole (village_life.gd loogika).
## godot --path . --resolution 1600x900 -s tests/human_social_showcase.gd -- <väljundkaust>
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const FPS:=30.0
var out_dir:=""

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:out_dir=args[0]
	call_deferred("run")

func run() -> void:
	var world:=Node3D.new();root.add_child(world)
	setup_scene(world)
	var camera: Camera3D=world.get_node("Camera");var label: Label=world.get_node("Ui/Label")
	var people: Array=[]
	for i in 5:
		var a:=TAU*i/5.0;var p:=Humans.create("man" if i%2==0 else "woman",1,"",900+i);p.scale=Vector3.ONE*1.66
		p.position=Vector3(sin(a)*1.6,0,cos(a)*1.6);world.add_child(p)
		people.append({"node":p,"motion":Motion.new(),"act":"eat" if i%2==0 else "sit","talk":false})
	for i in 2:
		var p:=Humans.create("woman" if i==0 else "man",1,"",950+i);p.scale=Vector3.ONE*1.66
		p.position=Vector3(4.2+i*1.3,0,-1.2+i*0.5);world.add_child(p)
		people.append({"node":p,"motion":Motion.new(),"act":"talk","talk":true})
	var shots: Array=[]
	for f in int(12.0*FPS):
		var t:=f/FPS
		for q in people:
			var me: Vector3=q.node.position;var others: Array=[]
			for o in people:
				if o!=q and o.talk==q.talk:others.append(o.node.position)
			var centre:=Vector3.ZERO
			for o in others:centre+=o
			centre/=maxf(1,others.size())
			var look: Vector3=others[0] if q.talk else others[int(floor(t/3.0+people.find(q)*0.7))%others.size()]
			q.node.rotation.y=atan2(centre.x-me.x,centre.z-me.z)
			q.motion.look_point=look+Vector3(0,1.55 if q.talk else 0.85,0)
			q.motion.apply(q.node,t,false,q.act)
		if t in [4.0,7.0,10.0] or (f>0 and f%int(3.0*FPS)==int(FPS)):
			camera.position=Vector3(2.0,3.4,6.8);camera.look_at(Vector3(1.6,0.6,0))
			label.text="seltskond %.0f s" % t
			await process_frame;await process_frame
			var shot:=root.get_texture().get_image();shot.convert(Image.FORMAT_RGBA8);shot.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(shot)
	if out_dir!="" and not shots.is_empty():
		var sheet:=Image.create(800*2,450*ceili(shots.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out_dir+"/seltskond.png");print("PILT seltskond")
	print("SOCIAL_SHOWCASE_OK")
	quit()

func setup_scene(world: Node3D) -> void:
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();var sm:=ProceduralSkyMaterial.new()
	sm.sky_top_color=Color("6f9bd1");sm.sky_horizon_color=Color("c9d8e6");sky.sky_material=sm;e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.55
	e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.8;env.environment=e;world.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,25,0);sun.light_energy=1.0;sun.light_color=Color("fff1dc");sun.shadow_enabled=true;sun.directional_shadow_max_distance=12;world.add_child(sun)
	var ground:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(600,80);ground.mesh=plane
	var gm:=StandardMaterial3D.new();gm.albedo_texture=load("res://assets/ground/grass-color.webp");gm.uv1_scale=Vector3(28,28,1);gm.albedo_color=Color(0.72,0.78,0.62)
	ground.material_override=gm;world.add_child(ground)
	var camera:=Camera3D.new();camera.name="Camera";camera.fov=40;world.add_child(camera)
	var ui:=CanvasLayer.new();ui.name="Ui";world.add_child(ui)
	var label:=Label.new();label.name="Label";label.position=Vector2(0,30);label.size=Vector2(1600,80);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",44);label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.8));label.add_theme_constant_override("shadow_offset_x",3);label.add_theme_constant_override("shadow_offset_y",3);ui.add_child(label)
