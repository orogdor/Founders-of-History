extends "res://tools/town_gallery.gd"
## Inspect the live runtime assemblies. Use "verify" for the graphical smoke test.
var keys:Array=[]
var current:=0
var build_step:=3
var tint:=1
var roof:=true
var previous:Node3D
var settings:Dictionary
var centre:=Vector3.ZERO
var distance:=1.
var azimuth:=0.
var elevation:=.32
var initial_azimuth:=.0
var zoom:=1.
var overlay:=CanvasLayer.new()
var heading:=Label.new()
var navigation:=Label.new()
var indicators:Array=[]
var roof_nodes:Array=[]
var busy:=false
var large:=false

func box_colour(rgb:String,r:=6)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(rgb)
	style.set_corner_radius_all(r)
	style.content_margin_top=8
	style.content_margin_bottom=8
	style.content_margin_left=15
	style.content_margin_right=15
	return style

func labels()->void:
	root.add_child(overlay)
	overlay.add_child(heading)
	heading.position=Vector2(18,16)
	heading.add_theme_font_size_override("font_size",19)
	heading.add_theme_stylebox_override("normal",box_colour("1b2326ed"))
	heading.add_theme_color_override("font_color",Color("fff2d6"))
	var row:=HBoxContainer.new()
	row.position=Vector2(18,65)
	overlay.add_child(row)
	for part in ["1    Base","2    Frame","3    Structure","4    Finish"]:
		var title:=Label.new()
		title.text=tr(part)
		title.add_theme_font_size_override("font_size",14)
		row.add_child(title)
		indicators.append(title)
	overlay.add_child(navigation)
	navigation.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	navigation.grow_horizontal=Control.GROW_DIRECTION_BOTH
	navigation.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	navigation.add_theme_font_size_override("font_size",15)
	navigation.add_theme_stylebox_override("normal",box_colour("182025df"))
	navigation.add_theme_color_override("font_color",Color("f9efdf"))
	navigation.offset_top=-48
	navigation.offset_bottom=-11
	navigation.offset_left=18
	navigation.offset_right=-18
	navigation.text=tr("← →   Browse      Space   Build      R   Roof      V   Finish      T   Tower      Drag   Orbit      Wheel   Zoom      H   Hide")

func run()->void:
	prepare()
	root.title="Founders of History"
	labels()
	for era in 2:
		for id in Cat.data.catalog:
			if int(Cat.data.catalog[id].get("era",0))==era:keys.append(id)
	var args:=OS.get_cmdline_user_args()
	if args.has("soak"):
		overlay.visible=false
		await sweep(args)
		return
	if args.has("verify"):
		for id in keys:
			current=keys.find(id)
			rebuild()
			for i in 4:
				build_step=i
				update_view()
				assert(settings.stage==i)
			roof=false
			update_view()
			roof=true
			if current%9==0:await process_frame
		print("TOWN_VIEWER ",keys.size()," models, ",keys.size()*4," phases")
		stop()
		return
	for arg in args:
		if keys.has(arg):current=keys.find(arg)
	rebuild()
	if args.has("capture"):
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(args[args.find("capture")+1],.958)
		stop()
		return
	root.window_input.connect(action)
	root.close_requested.connect(stop)

func rebuild(custom:=false)->void:
	if is_instance_valid(previous):previous.free()
	settings.clear()
	roof_nodes.clear()
	zoom=1.
	var key:String=keys[current]
	var age:=Period.age_of(key)
	var plan:=Period.get_plan(key)
	previous=view.create_designed_building(key.get_slice("@",0),age,plan if custom else {},2 if large else 1,tint)
	stage.add_child(previous)
	assert(Steps.supported(previous))
	settings=Steps.prepare(previous,plan)
	Steps.update(settings,1.)
	frame(previous,key)
	var lo:=Vector3.INF
	var hi:=-Vector3.INF
	var parts=previous.find_children("*","MeshInstance3D",true,false)
	if previous is MeshInstance3D:parts.append(previous)
	for piece:MeshInstance3D in parts:
		if not piece.is_visible_in_tree() or piece.mesh==null or piece.name=="TownOverview":continue
		if piece.has_meta("house_roof"):roof_nodes.append(piece)
		var aabb:=piece.global_transform*piece.get_aabb()
		lo=lo.min(aabb.position)
		hi=hi.max(aabb.end)
	if key.get_slice("@",0)=="dock":lo.y=.0
	var mid:Vector3=(lo+hi)*.5
	distance=(camera.position-mid).dot(camera.basis.z)
	centre=camera.position-camera.basis.z*distance
	elevation=asin(camera.basis.z.y)
	azimuth=atan2(camera.basis.z.x,camera.basis.z.z)
	initial_azimuth=azimuth
	update_view()

func update_view()->void:
	var key:String=keys[current]
	var era:=tr("Stone Age") if Period.age_of(key)==0 else tr("Bronze Age")
	var name_text:=tr(str(Cat.data.catalog[key].name))
	if key.get_slice("@",0)=="watchtower":
		name_text+="   ·   "+(tr("Village") if Period.age_of(key)==0 and not large else tr("Full size"))
	heading.text="%02d / %02d     %s    ·    %s"%[current+1,keys.size(),era,name_text]
	for i in indicators.size():
		var ink:=Color("15231d") if build_step==i else Color("f5eddf")
		indicators[i].add_theme_color_override("font_color",ink)
		indicators[i].add_theme_stylebox_override("normal",box_colour("e7c68a" if build_step==i else "1a2828dc",5))
	Steps.update(settings,[.12,.4,.7,.95][build_step])
	for piece in roof_nodes:
		piece.visible=roof and int(piece.get_meta("early_stage",2))<=build_step
	orbit()

func orbit()->void:
	var offset:=Vector3(sin(azimuth)*cos(elevation),sin(elevation),cos(azimuth)*cos(elevation))
	camera.position=centre+offset*distance*zoom
	camera.look_at(centre)
	# Reposition the demonstration treeline behind the orbiting camera's subject.
	for i in trees.size():
		var p:Vector3=coordinates[i]
		var behind:=Vector3(p.x,-.16,p.z*1.25).rotated(Vector3.UP,azimuth)
		if water.visible:trees[i].visible=false
		else:
			trees[i].visible=true
			trees[i].position=Vector3(centre.x,0,centre.z)+behind*maxf(1.13,distance*.078)

func stop()->void:
	if busy:return
	busy=true
	stage.free()
	view.free()
	Model.clear_cache()
	quit()

func action(e:InputEvent)->void:
	if busy:return
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		azimuth-=e.relative.x*.008
		elevation=clampf(elevation+e.relative.y*.008,.055,1.52)
		orbit()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(.21,zoom*.89)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(2.1,zoom/.89)
		orbit()
	if not e is InputEventKey or not e.pressed or e.echo:return
	match e.keycode:
		KEY_ESCAPE:stop();return
		KEY_LEFT,KEY_RIGHT:
			current=posmod(current+(-1 if e.keycode==KEY_LEFT else 1),keys.size())
			large=false
			rebuild()
			return
		KEY_SPACE:build_step=(build_step+1)%4
		KEY_1,KEY_2,KEY_3,KEY_4:build_step=e.keycode-KEY_1
		KEY_H:overlay.visible=not overlay.visible
		KEY_R:roof=not roof
		KEY_T:
			if str(keys[current])=="watchtower":
				large=not large
				rebuild()
				return
		KEY_V:tint=(tint+1)%8;rebuild();return
		KEY_HOME:rebuild();return
	update_view()

# Extended renderer test. Alternate stock construction and reloaded editable plans,
# camera directions and palette, checking for missing meshes after cache evictions.
func sweep(args:PackedStringArray)->void:
	var idx:=args.find("soak")
	var output:=args[idx+1]
	var until:=int(args[idx+2])
	DirAccess.make_dir_recursive_absolute(output)
	var cycle:=0
	var tested:=0
	var captures:=0
	var seed_angle:=.0
	var record:=FileAccess.open(output.path_join("results.csv"),FileAccess.WRITE)
	record.store_line("epoch,cycle,id,variation,saved,stage,objects,memory_bytes,geometry,avg_color,ms")
	var first:=Time.get_ticks_msec()
	while Time.get_unix_time_from_system()<until:
		cycle+=1
		var loaded:=cycle%2==0
		for k in keys.size():
			current=(k*29+cycle*11)%keys.size()
			tint=(current+cycle/2)%8
			roof=true
			build_step=3
			rebuild(loaded)
			azimuth=initial_azimuth+seed_angle
			elevation=clampf(elevation+sin(cycle*1.27)*.178,.18,.94)
			zoom=1.1
			for i in 4:
				build_step=i
				update_view()
				await process_frame
				await RenderingServer.frame_post_draw
				var im:=root.get_texture().get_image()
				var tris:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				if k==0 or k==24 or k==48:
					im.save_jpg(output.path_join("view-%03d-%s-%d.jpg"%[cycle,keys[current],i+1]),.91)
					captures+=1
				im.resize(23,15,Image.INTERPOLATE_BILINEAR)
				var sum:float=0.
				for y in 15:
					for x in 23:sum+=im.get_pixel(x,y).get_luminance()
				var avg:=sum/(23.*15.)
				if im.is_empty() or avg<.006 or avg>.995 or settings.stage!=i:
					push_error("Missing picture "+str([keys[current],i,cycle]))
				record.store_csv_line(PackedStringArray([str(int(Time.get_unix_time_from_system())),str(cycle),keys[current],str(tint),str(loaded),str(i+1),str(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),str(OS.get_static_memory_usage()),str(tris),str(avg),str(Time.get_ticks_msec()-first)]))
				tested+=1
			record.flush()
			if Time.get_unix_time_from_system()>=until:break
		print("PASS ",cycle," pictures=",tested," kept=",captures," elapsed=",(Time.get_ticks_msec()-first)*.001)
		seed_angle=fposmod(seed_angle+2.39996323,TAU)
	record.close()
	print("SOAK_END ",tested," frames ",captures," captures")
	stop()
