extends SceneTree
## Contact sheet of baked clips: one row per clip, moments from left to right.
##   godot --path . -s tools/human_moves/sheet.gd -- OUT.png who[:tool[:tool2]] columns clip[@tool] clip …
## A clip name may be followed by @tool (equipment file) or @seat, @log, @table to add a prop.
const F:=preload("res://scripts/human_factory.gd")
const Equipment:=preload("res://scripts/human_equipment.gd")
const Arsenal:=preload("res://scripts/weapon_arsenal.gd")
const TILE:=Vector2i(230,300)

func _init() -> void:go.call_deferred()

func go() -> void:
	var args:=OS.get_cmdline_user_args()
	var who:=args[1];var columns:=int(args[2]);var names:=args.slice(3)
	root.size=Vector2i(TILE.x*columns,TILE.y)
	var world:=Node3D.new();root.add_child(world)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("8fa3b0")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=0.55;world.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,35,0);sun.shadow_enabled=true;world.add_child(sun)
	var floor_:=MeshInstance3D.new();floor_.mesh=PlaneMesh.new();(floor_.mesh as PlaneMesh).size=Vector2(200,200)
	var gm:=StandardMaterial3D.new();gm.albedo_color=Color("7d8a63");floor_.material_override=gm;world.add_child(floor_)
	var library: AnimationLibrary=load("res://assets/people/hc/animations/moves_%s.res"%who)
	var body: String={"man":"man","woman":"woman","child":"boy"}[who]
	var people: Array=[]
	var gap:=2.0;var era:=int(OS.get_environment("ERA")) if OS.get_environment("ERA")!="" else 1
	var angle:=float(OS.get_environment("ANGLE")) if OS.get_environment("ANGLE")!="" else 55.0
	for i in columns:
		var p:=F.create(body,era,"",40);p.scale=Vector3.ONE*1.66*(1.6 if who=="child" else 1.0);world.add_child(p);p.position.x=i*gap;p.rotation_degrees.y=angle
		var player:=AnimationPlayer.new();p.get_node("Body").add_child(player);player.add_animation_library("",library)
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		people.append({"node":p,"player":player,"prop":null,"extra":null})
	var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.35
	var middle:=(columns-1)*gap*0.5
	camera.position=Vector3(middle,1.9,12);camera.look_at(Vector3(middle,1.0,0));camera.current=true
	gap=camera.size*float(TILE.x)/TILE.y
	for i in columns:people[i].node.position.x=(i-(columns-1)*0.5)*gap+middle
	var sheet:=Image.create(TILE.x*columns,TILE.y*names.size(),false,Image.FORMAT_RGB8)
	var layer:=CanvasLayer.new();root.add_child(layer);var label:=Label.new();layer.add_child(label);label.position=Vector2(6,2);label.add_theme_color_override("font_color",Color.BLACK)
	for r in names.size():
		var parts:=names[r].split("@");var name:=parts[0]
		label.text=names[r]
		for q in people:
			for k in ["prop","extra"]:
				if is_instance_valid(q[k]):q[k].free()
			q.node.get_node("Body").find_children("*","BoneAttachment3D",true,false)
			for n in range(1,parts.size()):
				var kind:=parts[n]
				if kind in ["seat","log","table"]:
					var m:=MeshInstance3D.new();var b:=BoxMesh.new()
					b.size={"seat":Vector3(0.42,0.44,0.40),"log":Vector3(0.9,0.36,0.3),"table":Vector3(0.8,0.05,0.5)}[kind];m.mesh=b;q.node.add_child(m);m.scale=Vector3.ONE/1.66
					m.position=Vector3(0,0.22 if kind=="seat" else 0.18 if kind=="log" else 0.78,-0.03 if kind!="table" else 0.62)/1.66;q.extra=m
				elif Arsenal.WEAPONS.has(kind):
					var rig: Variant=F.Rig.of(F.Rig.find_skeleton(q.node))
					var id:=kind;var hand:=Arsenal.hand_of(id,"melee")
					var hold:=BoneAttachment3D.new();hold.bone_name=rig.bone_name("hand_"+hand);rig.skeleton.add_child(hold)
					hold.add_child(Arsenal.near_mesh(rig,id,hand,""));q.prop=hold
				else:
					q.node.set_meta("human_player",q.player)
					var hand:="hand_L" if kind.begins_with("load") else "hand_R"
					q.prop=Equipment.attach(q.node,hand,kind,Vector3(0,-0.06,0.055) if kind.begins_with("load") else Vector3.ZERO)
			if not library.has_animation(name):push_error("missing "+name);continue
			q.player.play(name)
		if library.has_animation(name):
			for i in columns:
				var clip:=library.get_animation(name)
				var t:=clip.length*i/(columns if clip.loop_mode!=Animation.LOOP_NONE else maxi(1,columns-1))
				people[i].player.seek(minf(t,clip.length-0.0005),true)
		for f in 3:await process_frame
		var shot:=root.get_texture().get_image();shot.convert(Image.FORMAT_RGB8);shot.resize(TILE.x*columns,TILE.y)
		sheet.blit_rect(shot,Rect2i(0,0,TILE.x*columns,TILE.y),Vector2i(0,r*TILE.y))
	sheet.save_png(args[0]);quit()
