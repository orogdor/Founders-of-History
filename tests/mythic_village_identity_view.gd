extends SceneTree
# Selects a real generated village through the same atlas control as the
# player. No props, terrain, water sources or village roles are staged.
# -- [output-dir] [seed]; writes PNGs only with a rendering display.
const Grid=preload("res://scripts/campaign_grid.gd")
const Life=preload("res://scripts/mythic_village_life.gd")
const Trails=preload("res://scripts/mythic_village_trails.gd")
var h:Node
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,why:String)->void:
	if not ok:failures+=1;push_error(why)
# Evidence frames can use an elevated three-quarter camera to keep foreground
# crowns out of the picture. No in-game mesh, material or tree is removed.
func photo(survey:Trails,aim:Vector2,span:float,positions:Array,filename:String) -> void:
	var target:=Vector3(aim.x,survey.altitude(aim)+1.2,aim.y)
	var trees:Array[Vector3]=[]
	for q:Vector2 in survey.trees:
		if q.distance_squared_to(aim)<pow(span+18.,2.):trees.append(Vector3(q.x,survey.altitude(q)+7.,q.y))
	if "tree_transforms" in h.detail_root:
		for group:Array in h.detail_root.tree_transforms.values():
			for pose:Transform3D in group:
				if pose.basis.get_scale().y<.08:continue
				var q:=pose.origin
				if Vector2(q.x,q.z).distance_squared_to(aim)<pow(span+18.,2.):trees.append(q+Vector3.UP*7.)
	var best:=INF;var eye:=Vector3.ZERO
	var bank_photo:=filename.get_file().begins_with("bank_")
	var water_dir:=Vector2.ZERO
	if bank_photo:water_dir=Vector2(survey.paths.bank[-1]).direction_to(survey.bank_wet)
	for i in 12:
		var az:=.44+TAU*i/12.;var angle:=deg_to_rad(37. if bank_photo else 52.)
		var dir:=Vector3(cos(az)*cos(angle),sin(angle),sin(az)*cos(angle))
		var pt:=target+dir*span/(2.*tan(deg_to_rad(h.camera.fov/2.)))
		var cost:=float(mini(i,12-i))*.018
		if bank_photo:
			var ideal:=(-water_dir+water_dir.orthogonal()*.95).normalized()
			cost+=(1.-Vector2(cos(az),sin(az)).dot(ideal))*2.4
		for point:Vector2 in positions:
			var start:=Vector3(point.x,survey.altitude(point)+1.3,point.y)
			for crown:Vector3 in trees:
				var q:=Geometry3D.get_closest_point_to_segment(crown,start,pt)
				var d:=q.distance_to(crown)
				if d<4.2:cost+=4.2-d
		if cost<best:eye=pt;best=cost
	h.zoom=span;h.map_change_time=0.;h.camera_target=Vector3(aim.x,0,aim.y);h.update_camera()
	h.camera.position=eye;h.camera.look_at(target,Vector3.UP)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im!=null and not im.is_empty() and im.save_png(filename)==OK,"PNG save failed")
# Take a short, isolated sample of the actual actor/view update. Begin at a
# naturally scheduled water shift, step the view until one trip is complete.
# No production times, water stores, member counts or map geometry are edited.
func watch_runner(site:Dictionary,survey:Trails,items:Dictionary,bank_photo:String="") -> void:
	var worker:Node3D;var shift:=0.
	var path:PackedVector2Array=survey.paths.bank
	var length:=0.
	for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
	# Select the start of a real duty window long enough for this distance:
	# an impending guard shift or sleep is allowed to cancel a shorter trip.
	var budget:=ceili((length*2.+22.)/float(Life.SPEED[site.kind])+12.)
	for tt in range(0,2880,3):
		for i in site.members.size():
			if Life.duty(site,i,tt,Life.watch(site,tt))!="fetch":continue
			var clear:=true
			for dt in range(0,budget,5):
				if Life.duty(site,i,tt+dt,Life.watch(site,tt+dt)) in ["guard","eat","sit","sleep"]:
					clear=false;break
			if not clear:continue
			worker=items.get("actor:%d:%d:%d"%[int(site.id),i,int(site.age)])
			if worker!=null:break
		if worker!=null:shift=float(tt);break
	check(worker!=null,"No scheduled water collector entered scene")
	if worker==null:return
	var collected:=false;var returned:=false;var previous:=Vector2.ZERO;var steps:=0
	var water:float=site.waterStore
	# Stop immediately on first complete trip. This is not a campaign playthrough.
	for i in 900:
		h.game.time=shift+i*.5
		Life.update_duties(site,h.game.time,h.game.mythicWorld.raids)
		h.mythic_world.visual_time+=.5
		h.mythic_world.update_models(false,.5)
		var at:=Vector2(worker.position.x,worker.position.z)
		if i>0 and at.distance_squared_to(previous)>.0001:
			check(survey.path_clear(previous,at),"Collector stepped outside dry path at "+str(at))
			steps+=1
		previous=at
		if not collected and at.distance_to(path[-1])<.45 and worker.get_meta("clip","")=="scoop":
			collected=true
			if bank_photo!="":
				var aim:=at+at.direction_to(survey.bank_wet)*1.5
				await photo(survey,aim,16.,[at,survey.bank_wet],bank_photo)
		if collected and at.distance_to(path[0])<.45 and worker.get_meta("clip","")=="pour":returned=true;break
	check(collected and returned and steps>2,"Water trip never reached bank and returned: "+str(site.kind))
	check(is_equal_approx(site.waterStore,water),"Watching the collection granted water twice")
	print("VILLAGE_TRIP ",site.kind," scooped=",collected," returned=",returned," walking_steps=",steps," shift=",shift)
	h.game.time=121.;Life.update_duties(site,121.,h.game.mythicWorld.raids)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0] if not args.is_empty() else ""
	var seed_value:=int(args[1]) if args.size()>1 else 3141
	if out!="":DirAccess.make_dir_recursive_absolute(out)
	h=load("res://main.tscn").instantiate();root.add_child(h);current_scene=h
	h.autosave_suspended=true;h.set_process(false);h.pending_size=0;h.pending_teams=2
	h.begin_world_generation(seed_value)
	while h.generation_thread!=null:await process_frame
	h.end_migration();h.menu_open=false;h.game_hud.opening_guide.dismiss_panel()
	h.graphics_daylight="day";h.elapsed=121.;h.game.time=121.;h.update_daylight();h.reveal_all=true
	var got:={}
	var sample_rows:=[]
	for site:Dictionary in h.game.mythicWorld.sites:
		if site.kind not in ["orc","goblin"] or got.has(site.kind):continue
		if h.detail_mode:h.toggle_detail()
		var p:=Vector2i(site.c,site.r);h.selected=p
		h.game.explored[0]["%d:%d"%[p.x,p.y]]=true
		var t:=Time.get_ticks_msec()
		h.open_selected_tile()
		check(h.detail_mode,"Player atlas did not open detail")
		var survey:Trails
		var lair:Node3D
		var items:Dictionary={}
		for record:Dictionary in h.mythic_world.detail_tiles:
			if record.tile!=p or not record.get("surveys",{}).has(site.id):continue
			survey=record.surveys[site.id];items=record.items;lair=record.items.get("lair:%d"%int(site.id))
		if survey==null or not survey.valid:
			sample_rows.append([site.kind,p,"no clearing"]);continue
		var dist:=0.
		var path:PackedVector2Array=survey.paths.get("bank",PackedVector2Array())
		for j in range(1,path.size()):
			check(survey.path_clear(path[j-1],path[j]),"Trail crosses obstacle")
			dist+=path[j-1].distance_to(path[j])
		var roles:={}
		for child:Node in lair.get_children():
			var role:=str(child.get_meta("village_role",""))
			if role!="":roles[role]=int(roles.get(role,0))+1
		print("VILLAGE_SITE ",site.kind," seed=",seed_value," tile=",p," origin=",survey.base," bank=",survey.layout.bank_valid," water=",site.waterSource," kind=",survey.bank_kind," paths=",survey.paths.keys()," metres=",snappedf(dist,.1)," roles=",roles," ms=",Time.get_ticks_msec()-t)
		check(lair.find_child("WornVillageWays",false,false)!=null,"No real packed-earth surface")
		for role:String in ["hall","food","materials","craft"]:check(roles.get(role)==1,"Missing "+role)
		check(roles.get("home")==3,"Missing dwellings")
		if not survey.layout.bank_valid:
			sample_rows.append([site.kind,p,"no verified bank"]);continue
		if survey.bank_kind=="lake":
			check(survey.lake_depth(path[-1])<=-.005 and survey.lake_depth(survey.bank_wet)>.0,"Collector must stand dry beside physically visible lake")
			print("LAKE_EVIDENCE dry=",path[-1]," wet=",survey.bank_wet," gap=",path[-1].distance_to(survey.bank_wet)," dry_surface_depth=",survey.lake_depth(path[-1])," wet_surface_depth=",survey.lake_depth(survey.bank_wet))
		got[site.kind]=true
		var aim:=survey.base+Vector2(survey.layout.fire)
		var rendered:=out!="" and DisplayServer.get_name()!="headless"
		if rendered:
			var poi:Array=[aim]
			for plot:Dictionary in survey.layout.plots:poi.append(survey.base+Vector2(plot.at))
			await photo(survey,aim,41. if site.kind=="orc" else 27.,poi,out.path_join("village_"+str(site.kind)+".png"))
		await watch_runner(site,survey,items,out.path_join("bank_"+str(site.kind)+".png") if rendered else "")
		if got.size()==2:break
	check(got.size()==2,"Did not see two grounded riverside settlements: "+str(sample_rows))
	print("VILLAGE_GAME_CHECK got=",got," failures=",failures)
	quit(1 if failures else 0)
