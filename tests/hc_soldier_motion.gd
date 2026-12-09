extends SceneTree
## Sõdurid liikumises: uus inimene järgib sõduri animatsiooni (kõnd, rünnak, tabamus, odasein,
## kilbimüür, surm) mitu kaadrit järjest.
## Kontrollib igal kaadril, et käsi püsib relvakäe juures ja keha ei vaju kokku.
## Peata: godot --headless --path . -s tests/hc_soldier_motion.gd
## Pildiga: godot --path . --resolution 1600x900 -s tests/hc_soldier_motion.gd -- <kaust>
const View=preload("res://scripts/battle_view.gd")
const Humans=preload("res://scripts/human_factory.gd")
const UNITS:=["spearman","archer","bronze_spearman","bronze_axeman","bronze_archer","infantry","iron_archer","javelinman"]
const FRAMES:=4
const ANIMS:=["walk","attack","hit","brace","shield_wall","death"]
## Nendes seisudes laskub keha teadlikult madalale (põlv maas, kükis, kukub).
const LOW:=["brace","shield_wall","death"]
var out_dir:=""
func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func run() -> void:
	var factory=View.new()
	var world:=Node3D.new();root.add_child(world)
	var cam:=Camera3D.new();cam.fov=30;world.add_child(cam)
	if out_dir!="":
		var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
		e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.6;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.85;env.environment=e;world.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,30,0);sun.light_color=Color("fff1dc");sun.shadow_enabled=true;world.add_child(sun)
		var ground:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(400,40);ground.mesh=pm;ground.position.x=40
		var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.36,0.47,0.27);ground.material_override=gm;world.add_child(ground)
	var worst:=0.0;var rows: Array=[];var bad: Array=[]
	for i in UNITS.size():
		var kind: String=UNITS[i]
		for anim_name in ANIMS:
			var info: Dictionary=factory.soldier_scene(kind,i%2)
			var model: Node3D=info.scene.instantiate();model.scale=Vector3.ONE*float(info.scale);world.add_child(model)
			model.position=Vector3(i*8.0,0,ANIMS.find(anim_name)*12.0);model.rotation.y=0.5
			factory.correct_soldier_materials(model,i%2)
			assert(Humans.dress_soldier(model,kind,i%2,Humans.stable_hash(kind),float(info.scale)),kind+" peab saama uue inimese")
			var ap: AnimationPlayer=factory.animation_player(model)
			# kiviaja sõdalastel pole oma animatsioone (lahingus liigutab neid HumanMotion): leitud mängija on inimese liigutusteek
			if ap==null or not ap.has_animation(anim_name) or (ap.name=="Clips" and anim_name!="walk"):
				model.queue_free();continue
			ap.play(anim_name);ap.speed_scale=0.0;model.set_meta("soldier_anim",anim_name)   # kaadrid seek-iga, mitte reaalajas
			var length:=ap.get_animation(anim_name).length;var row: Array=[]
			var lowest:=9.0
			for f in FRAMES:
				ap.seek(length*(f/float(FRAMES-1) if anim_name=="death" else f/float(FRAMES)),true)
				await process_frame
				Humans.follow_soldier(model)
				await process_frame
				var src: Skeleton3D=model.get_meta("soldier_source");var rig=model.get_meta("soldier_rig")
				var hs:=src.find_bone("hand_R")
				if hs>=0 and model.find_child("SoldierGear",true,false)!=null:
					var a: Vector3=src.global_transform*src.get_bone_global_pose(hs).origin
					var sk: Skeleton3D=rig.skeleton
					var b: Vector3=sk.global_transform*sk.get_bone_global_pose(rig.index["hand_R"]).origin
					var d:=a.distance_to(b);worst=maxf(worst,d)
					if d>=0.3:bad.append("%s %s kaader %d: käsi relvast %.2f m" % [kind,anim_name,f,d])
					var head: Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head")).origin
					lowest=minf(lowest,head.y-model.global_position.y)
					if head.y-model.global_position.y<=0.9 and not anim_name in LOW:bad.append("%s %s kaader %d: keha vajus kokku" % [kind,anim_name,f])
				if out_dir!="":
					var c:=model.global_position;cam.position=c+Vector3(2.4,1.35,3.6);cam.look_at(c+Vector3(0,0.95,0))
					await process_frame;await process_frame
					var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8)
					var w:=img.get_width();var h:=img.get_height()
					var crop:=img.get_region(Rect2i(w/2-int(h*0.3),0,int(h*0.6),h));crop.resize(150,250,Image.INTERPOLATE_LANCZOS)
					row.append(crop)
			if anim_name=="death" and lowest>0.7:bad.append("%s surm: uus inimene ei kukkunud (pea %.2f m)" % [kind,lowest])
			print("LIIGUB ",kind," ",anim_name," ",snappedf(length,0.01)," s, madalaim pea ",snappedf(lowest,0.01)," m")
			if out_dir!="":rows.append(row)
	print("SUURIM KÄE KAUGUS ",snappedf(worst,0.01)," m")
	if out_dir!="" and not rows.is_empty():
		var sheet:=Image.create(150*FRAMES*2,250*ceili(rows.size()/2.0),false,Image.FORMAT_RGBA8)
		for r in rows.size():
			for f in rows[r].size():
				sheet.blit_rect(rows[r][f],Rect2i(0,0,150,250),Vector2i((r%2)*150*FRAMES+f*150,(r/2)*250))
		sheet.save_png(out_dir+"/sodurid_liikumas.png");print("PILT sodurid_liikumas")
	factory.free()
	for b in bad:print("VIGA ",b)
	print("HC_SOLDIER_MOTION_OK" if bad.is_empty() else "HC_SOLDIER_MOTION_VIGU %d" % bad.size());quit(0 if bad.is_empty() else 1)
