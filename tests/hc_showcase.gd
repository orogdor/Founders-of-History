extends SceneTree
## HumanCreatori inimesed (mees, naine, laps) ühe ajastu riietes.
## Käivita: godot --path . --resolution 1600x900 -s tests/hc_showcase.gd -- <pilt.png> <ajastu 0-6>
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
var out:=""
func _initialize():
	out=OS.get_cmdline_user_args()[0];call_deferred("run")
func run():
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();var sm:=ProceduralSkyMaterial.new();sky.sky_material=sm;e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.55;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.8;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,28,0);sun.light_color=Color("fff1dc");sun.shadow_enabled=true;w.add_child(sun)
	var cam:=Camera3D.new();cam.fov=30;w.add_child(cam);cam.position=Vector3(0,1.5,7.5);cam.look_at(Vector3(0,0.95,0))
	var era:=int(OS.get_cmdline_user_args()[1])
	var bodies:=["man","woman","man","woman","boy","girl"];var ms:=[]
	for i in bodies.size():
		var p:=Humans.create(bodies[i],era,"",11+i*7);p.scale=Vector3.ONE*1.66;p.position=Vector3((i-2.5)*0.95,0,0);w.add_child(p);ms.append([p,Motion.new()])
	for f in 12:
		for m in ms:m[1].apply(m[0],1.0+f*0.05,false,"")
		await process_frame
	var img:=root.get_texture().get_image();img.save_png(out)
	for m in ms:assert(Humans.is_real(m[0]) and m[0].has_meta("human_hc"),"Peab olema HumanCreatori inimene")
	print("HC_SHOWCASE_OK ",out)
	quit()
