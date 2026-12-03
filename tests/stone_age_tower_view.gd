extends SceneTree
## Kiviaja ja hilisemate ajastute vahitornid kõrvuti (proovipilt).
## godot --path . --resolution 1600x900 -s tests/stone_age_tower_view.gd -- <pilt.png> [vaatenurk] [ajastu] [kaugus] [palisaadiga 1]
const Fort=preload("res://scripts/fortification_models.gd")
const Humans=preload("res://scripts/human_factory.gd")
func _initialize():call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args();var out:=args[0];var yaw:=float(args[1]) if args.size()>1 else 0.6
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.6;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.85;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,35,0);sun.light_color=Color("fff1dc");sun.shadow_enabled=true;w.add_child(sun)
	var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(200,200);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.33,0.42,0.24);g.material_override=gm;w.add_child(g)
	var xs:=[-9.0,6.0]
	for i in 2:
		var b:={"type":"watchtower","x":0,"z":0,"woodFortTierV1757":[1,3][i],"hp":100,"fortificationEra":int(args[2]) if args.size()>2 else 0}
		var m:=Fort.create(b,0);m.position=Vector3(xs[i],0,0);w.add_child(m)
	if args.size()>4:
		for sx in [-1,1]:
			var pal:={"type":"palisade","x":xs[0]+sx*7.85,"z":0,"woodFortTierV1757":1,"hp":100,"fortificationEra":0}
			var pm2:=Fort.create(pal,0);pm2.position=Vector3(xs[0]+sx*7.85,0,0);w.add_child(pm2)
		var far:=Fort.create({"type":"watchtower","x":0,"z":0,"woodFortTierV1757":1,"hp":100,"fortificationEra":0},0,[],false);far.position=Vector3(xs[0],0,-16);w.add_child(far)
	var p:=Humans.create("man",0,"",3);p.scale=Vector3.ONE*1.66;p.position=Vector3(0,0,4);w.add_child(p)
	var cam:=Camera3D.new();cam.fov=40;w.add_child(cam)
	var dist:=float(args[3]) if args.size()>3 else 30.0;cam.position=Vector3(sin(yaw)*dist,dist*0.42,cos(yaw)*dist);cam.look_at(Vector3(-1,4,0))
	for f in 4:await process_frame
	root.get_texture().get_image().save_png(out);quit()
