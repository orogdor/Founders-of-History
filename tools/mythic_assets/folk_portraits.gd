extends SceneTree
## xvfb-run godot --rendering-method gl_compatibility --path . -s tools/mythic_assets/folk_portraits.gd
## Portraits of the orcs, goblins and trolls, one of every rank, in the format of render_portraits.gd.
const Folk:=preload("res://scripts/folk.gd")
const Gear:=preload("res://scripts/mythic_equipment.gd")
const RANKS:=["chief","shaman","warrior","hunter","hand"]
const FRAME:={"orc":[1.62,1.72],"goblin":[.90,1.02],"troll":[2.45,2.75]}
func _initialize() -> void:run.call_deferred()
func run() -> void:
	root.size=Vector2i(640,720);root.msaa_3d=Viewport.MSAA_4X
	var stage:=Node3D.new();root.add_child(stage);var world:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("1b2b36");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("cfdbe0");e.ambient_light_energy=.62;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=.98;world.environment=e;stage.add_child(world)
	for l: Array in [[Vector3(-34,38,0),1.5,"#fff0d8"],[Vector3(-14,-128,0),1.15,"#9fc4dc"],[Vector3(-8,-30,0),.30,"#dfe8ec"]]:var light:=DirectionalLight3D.new();light.rotation_degrees=l[0];light.light_energy=l[1];light.light_color=Color(l[2]);light.shadow_enabled=l[1]>1.4;stage.add_child(light)
	var camera:=Camera3D.new();stage.add_child(camera);camera.current=true;camera.fov=17.
	for kind: String in ["orc","goblin","troll"]:
		for i in 5:
			var age:=2 if kind=="orc" and i!=4 else 1 if kind!="troll" else 0;var seed_:=i*3+1;var model:=Folk.make(kind,RANKS[i],age,seed_,i);stage.add_child(model);model.scale=Vector3.ONE;model.rotation.y=.32
			Gear.equip(model,age,false,RANKS[i],seed_);var player: AnimationPlayer=model.get_meta("player");var clip:="w_%s_stand"%model.get_meta("arms","axe")
			if i==1:clip="stand_spear"
			if i==4:clip="alert"
			player.play(clip if player.has_animation(clip) else "alert");player.seek(.45,true);player.pause()
			for m: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):m.visibility_range_begin=0.;m.visible=m.visibility_range_end>0. or not m.has_meta("lite")
			var f: Array=FRAME[kind];camera.position=Vector3(0,f[0]+.18*f[1],f[1]*.5/tan(deg_to_rad(8.5)));camera.look_at(Vector3(0,f[0],0))
			for k in 4:await process_frame
			await RenderingServer.frame_post_draw
			var photo:=root.get_texture().get_image();photo.convert(Image.FORMAT_RGBA8);photo.resize(320,360,Image.INTERPOLATE_LANCZOS);photo.save_png("res://assets/mythic/portraits/%s_%d.png"%[kind,i+1]);model.free()
	print("PORTRAITS_OK");quit()
