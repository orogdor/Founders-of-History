extends SceneTree
## Pictures of baked animals. godot --path . -s tools/beasts/view.gd -- OUT.jpg [angle=..] [lod=near] [zoom=1] [at=head] species[:clip[:time]] …
const Beasts:=preload("res://scripts/beasts.gd")
func _init() -> void:go.call_deferred()
func go() -> void:
	var args:=OS.get_cmdline_user_args();var o:={"angle":"50","lod":"near","zoom":"1","at":"","cols":"3","w":"640","h":"480","rise":"14"};var list: Array=[]
	for a in args.slice(1):
		if a.contains("="):o[a.get_slice("=",0)]=a.get_slice("=",1)
		else:list.append(a)
	var size:=Vector2i(int(o.w),int(o.h));root.size=size;root.msaa_3d=Viewport.MSAA_4X
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();env.environment=Environment.new();var e:=env.environment
	e.background_mode=Environment.BG_COLOR;e.background_color=Color("93a8b5");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("cfdbe6");e.ambient_light_energy=.42
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;e.tonemap_white=4.;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,38,0);sun.light_energy=1.3;sun.light_color=Color("fff0d8");sun.shadow_enabled=true;sun.directional_shadow_max_distance=20;w.add_child(sun)
	var ground:=MeshInstance3D.new();ground.mesh=PlaneMesh.new();(ground.mesh as PlaneMesh).size=Vector2(80,80);var g:=StandardMaterial3D.new();g.albedo_color=Color("5e6b45");g.roughness=1.;ground.material_override=g;w.add_child(ground)
	var cam:=Camera3D.new();w.add_child(cam);cam.fov=24;cam.current=true
	var cols:=mini(int(o.cols),list.size());var rows:=ceili(float(list.size())/cols)
	var out:=Image.create(size.x*cols,size.y*rows,false,Image.FORMAT_RGB8)
	for i in list.size():
		var p: PackedStringArray=str(list[i]).split(":")
		var n: Node3D=Beasts.make(p[0],i);w.add_child(n)
		for m in n.find_children("*","MeshInstance3D",true,false):
			m.visibility_range_begin=0;m.visibility_range_end=0;m.visible=str(m.name).to_lower()==o.lod or (str(m.name)=="Fur" and o.lod=="near")
		var player: AnimationPlayer=n.get_node("AnimationPlayer")
		if p.size()>1 and player.has_animation(p[1]):
			player.play(p[1]);player.seek((float(p[2]) if p.size()>2 else 0.)*player.current_animation_length,true);player.pause()
		var sk: Skeleton3D=n.get_node("Skeleton3D")
		var top:=0.;var lo:=INF;var hi:=-INF
		for b in sk.get_bone_count():
			var at:=sk.get_bone_global_rest(b).origin;top=maxf(top,at.y);lo=minf(lo,at.z);hi=maxf(hi,at.z)
		var c:=Vector3(0,top*.50,(lo+hi)*.5);var s:=maxf(top*1.5,(hi-lo)*1.25)*1.18
		if o.at!="":
			c=sk.get_bone_global_pose(sk.find_bone(o.at)).origin;s*=.42
			if o.at=="head":c+=Vector3(0,-.05*top,.08*top)
		s/=float(o.zoom)
		var a:=deg_to_rad(float(o.angle));var r:=deg_to_rad(float(o.rise));var d:=s/(2.*tan(deg_to_rad(cam.fov*.5)))
		cam.position=c+Vector3(sin(a)*cos(r),sin(r),cos(a)*cos(r))*d;cam.look_at(c)
		for q in 4:await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image();im.convert(Image.FORMAT_RGB8);out.blit_rect(im,Rect2i(Vector2i.ZERO,size),Vector2i((i%cols)*size.x,(i/cols)*size.y));n.free()
	out.save_jpg(args[0],.92);quit()
