extends SceneTree
## Rätsepa (rõivadisaineri) riided: standardriietus ajastu kaupa ja üks kujundatud riietus.
## Käivita: godot --path . --resolution 1600x900 -s tests/tailor_showcase.gd -- <pilt.png> <ajastu 0-2> [lähivaade 0/1]
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
var out:=""
func _initialize():
	out=OS.get_cmdline_user_args()[0];call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args();var era:=int(args[1]);var near:=args.size()>2 and args[2]=="1"
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();var sm:=ProceduralSkyMaterial.new();sky.sky_material=sm;e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.55;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.8;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,28,0);sun.light_color=Color("fff1dc");sun.shadow_enabled=true;w.add_child(sun)
	var cam:=Camera3D.new();cam.fov=30;w.add_child(cam)
	if near:cam.position=Vector3(0.4,1.6,3.2);cam.look_at(Vector3(-0.45,1.1,0))
	else:cam.position=Vector3(0,1.5,7.5);cam.look_at(Vector3(0,0.95,0))
	var bodies:=["man","woman","man","woman","boy","girl"];var ms:=[]
	for i in bodies.size():
		var p:=Humans.create(bodies[i],era,"",11+i*7);p.scale=Vector3.ONE*1.66;p.position=Vector3((i-2.5)*0.95,0,0);w.add_child(p);ms.append([p,Motion.new()])
	for f in 12:
		for m in ms:m[1].apply(m[0],1.0+f*0.05,false,"")
		await process_frame
	var img:=root.get_texture().get_image();img.save_png(out)
	var n:=0
	for m in ms:
		for c in m[0].find_children("Tailor_*","MeshInstance3D",true,false):n+=1
	assert(n>0,"Rätsepa riided puuduvad")
	print("TAILOR_SHOWCASE_OK ",out," tükke ",n)
	quit()
