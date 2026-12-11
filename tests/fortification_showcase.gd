extends SceneTree
## Tornide ja väravate proovipildid (kivi- ja pronksiaeg; puit ja kivi) koos müürilõikude ja inimesega.
## godot --path . --resolution 1600x900 -s tests/fortification_showcase.gd -- <kaust> [stseenid komadega] [kaugus] [far]
## Lisa "far" lõppu, et näha kauget (lihtsustatud) mudelit.
## Ilma kaustata (headless) kontrollib, et iga mudel tekib, on mõistliku suurusega ja ei ole tühi.
const Fort=preload("res://scripts/fortification_models.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Humans=preload("res://scripts/human_factory.gd")
var problems:=0

## stseen: [nimi, ajastu, [[hoone, x, z, pöörd], ...], vaatesuund (rad), kaugus, vaatepunkti kõrgus]
func scenes() -> Array:
	var pal:={"type":"palisade","woodFortTierV1757":1,"hp":100}
	var pal_high:={"type":"palisade","woodFortTierV1757":2,"hp":100}
	var stone:={"type":"stonewall","hp":100}
	return [
		["Kiviaeg: vahitorn ja palktara",0,[[{"type":"watchtower","woodFortTierV1757":1},0,0,0.0],[pal,-7.85,0,0.0],[pal,7.85,0,0.0]],0.55,24.0,3.5],
		["Kiviaeg: väike vahitorn",0,[[{"type":"watchtower","woodFortTierV1757":3},0,0,0.0],[{"type":"palisade","woodFortTierV1757":3},-4.7,0,0.0]],0.6,15.0,2.0],
		["Kiviaeg: palkvärav",0,[[{"type":"woodgate","woodFortTierV1757":1},0,0,0.0],[pal,-7.0,0,0.0],[pal,7.0,0,0.0]],0.45,22.0,3.0],
		["Kiviaeg: kõrge palkvärav",0,[[{"type":"woodgate","woodFortTierV1757":2},0,0,0.0],[pal_high,-7.0,0,0.0],[pal_high,7.0,0,0.0]],0.45,24.0,4.0],
		["Kiviaeg: kivitorn",0,[[{"type":"stonetower"},0,0,0.0],[stone,-7.85,0,0.0],[stone,7.85,0,0.0]],0.55,26.0,4.0],
		["Kiviaeg: kivivärav",0,[[{"type":"gatehouse"},0,0,0.0],[stone,-7.0,0,0.0],[stone,7.0,0,0.0]],0.45,24.0,3.5],
		["Pronksiaeg: kivitorn",1,[[{"type":"stonetower"},0,0,0.0],[stone,-7.85,0,0.0],[stone,7.85,0,0.0]],0.55,26.0,4.0],
		["Pronksiaeg: väike kivitorn",1,[[{"type":"stonetower","bronzeWall":true},0,0,0.0],[stone,-6.0,0,0.0],[stone,6.0,0,0.0]],0.55,20.0,3.5],
		["Pronksiaeg: kivivärav",1,[[{"type":"gatehouse"},0,0,0.0],[stone,-7.0,0,0.0],[stone,7.0,0,0.0]],0.45,24.0,3.5],
		["Pronksiaeg: palkvärav",1,[[{"type":"woodgate","woodFortTierV1757":1},0,0,0.0],[pal,-7.0,0,0.0],[pal,7.0,0,0.0]],0.45,22.0,3.0],
		["Kiviaeg: palkvärav väljast",0,[[{"type":"woodgate","woodFortTierV1757":1},0,0,0.0],[pal,-7.0,0,0.0],[pal,7.0,0,0.0]],PI+0.45,20.0,3.0],
		["Kiviaeg: kivivärav väljast",0,[[{"type":"gatehouse"},0,0,0.0],[stone,-7.0,0,0.0],[stone,7.0,0,0.0]],PI+0.45,22.0,3.5],
		["Pronksiaeg: kivivärav väljast",1,[[{"type":"gatehouse"},0,0,0.0],[stone,-7.0,0,0.0],[stone,7.0,0,0.0]],PI+0.45,22.0,3.5],
		["Pronksiaeg: palkvärav väljast",1,[[{"type":"woodgate","woodFortTierV1757":1},0,0,0.0],[pal,-7.0,0,0.0],[pal,7.0,0,0.0]],PI+0.45,20.0,3.0],
		["Pronksiaeg: vahitorn ja palktara",1,[[{"type":"watchtower","woodFortTierV1757":1},0,0,0.0],[pal,-7.85,0,0.0],[pal,7.85,0,0.0]],0.55,24.0,3.5],
		["Pronksiaeg: väike vahitorn",1,[[{"type":"watchtower","woodFortTierV1757":3},0,0,0.0],[{"type":"palisade","woodFortTierV1757":3},-4.7,0,0.0]],0.6,12.0,2.0],
		["Rooma aeg: vahitorn",2,[[{"type":"watchtower","woodFortTierV1757":1},0,0,0.0],[pal,-7.85,0,0.0],[pal,7.85,0,0.0]],0.55,24.0,3.5],
		["Kiviaeg: väike vahitorn tagant",0,[[{"type":"watchtower","woodFortTierV1757":3},0,0,0.0],[{"type":"palisade","woodFortTierV1757":3},-4.7,0,0.0]],PI+0.9,12.0,2.0],
	]

func _initialize() -> void:call_deferred("run")

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0] if not args.is_empty() else ""
	var only:=(args[1] as String).split(",") if args.size()>1 and args[1]!="" else PackedStringArray()
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();var sm:=ProceduralSkyMaterial.new()
	sm.sky_top_color=Color("6f95c4");sm.sky_horizon_color=Color("c9d6dd");sm.ground_horizon_color=Color("b8b49c");sky.sky_material=sm
	e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_energy=0.75;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.95
	env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38,38,0);sun.light_color=Color("fff0d8");sun.light_energy=1.15;sun.shadow_enabled=true;w.add_child(sun)
	var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(300,300);g.mesh=pm
	var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.36,0.43,0.25);gm.roughness=1.0;g.material_override=gm;w.add_child(g)
	var path:=MeshInstance3D.new();var pp:=PlaneMesh.new();pp.size=Vector2(3.2,40);path.mesh=pp;path.position=Vector3(0,0.01,8)
	var pmat:=StandardMaterial3D.new();pmat.albedo_color=Color(0.47,0.40,0.29);pmat.roughness=1.0;path.material_override=pmat;w.add_child(path)
	var cam:=Camera3D.new();cam.fov=38;w.add_child(cam)
	var ui:=CanvasLayer.new();w.add_child(ui);var label:=Label.new();label.position=Vector2(26,18);label.add_theme_font_size_override("font_size",38)
	label.add_theme_color_override("font_outline_color",Color.BLACK);label.add_theme_constant_override("outline_size",10);ui.add_child(label)
	var tiles: Array=[]
	for scene in scenes():
		if not only.is_empty() and not str(scene[0]) in only and not str(scenes().find(scene)) in only:continue
		var nodes: Array=[]
		for item in scene[2]:
			var b: Dictionary=(item[0] as Dictionary).duplicate()
			b.merge({"x":float(item[1]),"z":float(item[2]),"hp":100,"fortificationEra":int(scene[1])},false)
			var model: Node3D=Fort.create(b,int(scene[1]),[],not args.has("far"))
			model.position=Vector3(float(item[1]),0,float(item[2]));model.rotation.y=float(item[3])
			w.add_child(model);nodes.append(model)
			var aabb:=AABB();var first:=true
			for mi: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				var box:=mi.get_aabb()
				if first:aabb=box;first=false
				else:aabb=aabb.merge(box)
			if first or aabb.size.length()<1.0:fail("%s: %s on tühi" % [scene[0],b.type])
			elif aabb.size.y>20.0 or aabb.size.x>30.0:fail("%s: %s liiga suur %s" % [scene[0],b.type,aabb.size])
		var person:=Humans.create("man",int(scene[1]),"",3);person.scale=Vector3.ONE*1.66
		person.position=Vector3(1.2,0,5.2) if cos(float(scene[3]))>0.0 else Vector3(-0.8,0,-4.6)
		person.rotation.y=0.0 if cos(float(scene[3]))>0.0 else PI
		w.add_child(person);nodes.append(person)
		var yaw:=float(scene[3]);var dist:=float(scene[4])*(float(args[2]) if args.size()>2 else 1.0)
		cam.position=Vector3(sin(yaw)*dist,dist*0.36+1.5,cos(yaw)*dist);cam.look_at(Vector3(0,float(scene[5]),0),Vector3.UP)
		label.text=str(scene[0])
		if out!="":
			for f in 4:await process_frame
			var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS);tiles.append(img)
			print("PILT ",scene[0])
		for n in nodes:n.free()
	if out!="" and not tiles.is_empty():
		var sheet:=Image.create(1600,450*ceili(tiles.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in tiles.size():sheet.blit_rect(tiles[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out.path_join("kindlustused.png"))
	print("FORTIFICATION_SHOWCASE_OK" if problems==0 else "FORTIFICATION_SHOWCASE_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)
