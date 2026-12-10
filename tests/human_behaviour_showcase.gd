extends SceneTree
## Proovipilt inimeste käitumiskihist: iga rida on üks inimene, veerud on hetked ajas
## (töörütmi vaheldumine, maas istumine, pööre käänakus, harjutamine).
## godot --path . --resolution 1600x900 -s tests/human_behaviour_showcase.gd -- <väljundkaust>
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const FPS:=30.0
## [nimi, keha, tegevus, töö, ajad sekundites]
const ROWS:=[
	["ehitab","man","build","builder",[1.0,6.0,11.0,16.0,21.0,26.0]],
	["raiub","woman","chop","lumber",[1.0,3.5,6.0,8.5,11.0,13.5]],
	["istub maha","woman","sit","",[0.25,0.6,0.95,3.0,9.0,14.0]],
	["sööb maas","man","eat","",[0.3,0.8,1.3,2.6,3.4,9.0]],
	["harjutab","man","train","",[1.0,3.0,5.0,7.0,9.0,11.0]],
	["räägib","man","talk","",[1.0,4.0,7.0,10.0,13.0,16.0]],
	["kõnnib käänakus","woman","turn","",[0.3,0.6,0.9,1.2,1.5,1.8]],
]
var out_dir:=""
var only:=""

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:out_dir=args[0]
	if args.size()>1:only=args[1]   # ainult read, mille nimes see tekst on
	call_deferred("run")

func run() -> void:
	var world:=Node3D.new();root.add_child(world)
	setup_scene(world)
	var camera: Camera3D=world.get_node("Camera");var label: Label=world.get_node("Ui/Label")
	var tw:=300;var th:=420;var cols:=6
	var rows: Array=ROWS.filter(func(x):return only.is_empty() or str(x[0]).contains(only))
	var sheet:=Image.create(tw*cols,th*rows.size(),false,Image.FORMAT_RGBA8)
	for r in rows.size():
		var spec: Array=rows[r]
		var person:=Humans.create(str(spec[1]),0,str(spec[3]),300+r);person.scale=Vector3.ONE*1.66
		person.position=Vector3(r*14.0,0,0);world.add_child(person)
		if str(spec[3])!="":Humans.equip_job(person,str(spec[3]),0)
		var motion:=Motion.new();var clock:=0.0;var col:=0
		var turning:=str(spec[2])=="turn"
		var heading:=0.0
		if not turning and str(spec[2]) in ["sit","eat"]:
			for f in 20:motion.apply(person,clock,true,"",1.0,1.6/FPS);clock+=1.0/FPS
			clock=0.0;motion.last_time=null;motion.turn_time=null
		var times: Array=spec[4]
		var start:=clock
		for f in int(float(times[-1])*FPS)+1:
			var t:=f/FPS
			if turning:
				# kõnnib ringjoonel: suund muutub pidevalt
				heading=t*1.6
				person.rotation.y=heading
				person.position+=Vector3(sin(heading),0,cos(heading))*(2.2/FPS)
				motion.apply(person,start+t,true,"",1.0,2.2/FPS)
			else:motion.apply(person,start+t,false,str(spec[2]),1.0)
			if col<times.size() and t>=float(times[col])-0.001:
				var p:=person.global_position
				camera.position=p+Vector3(2.6,1.45,2.6);camera.look_at(p+Vector3(0,0.8,0))
				label.text="%s  %.1f s" % [spec[0],t]
				await process_frame;await process_frame
				var shot:=root.get_texture().get_image();shot.convert(Image.FORMAT_RGBA8)
				var w:=shot.get_width();var h:=shot.get_height()
				var crop:=shot.get_region(Rect2i(w/2-int(h*0.36),0,int(h*0.72),h));crop.resize(tw,th,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(crop,Rect2i(0,0,tw,th),Vector2i(col*tw,r*th))
				print("KAADER ",spec[0]," ",snappedf(t,0.1)," ",motion.current_clip)
				col+=1
	var path:="%s/kaitumine.png" % out_dir;sheet.save_png(path);print("PILT ",path)
	print("BEHAVIOUR_SHOWCASE_OK")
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
