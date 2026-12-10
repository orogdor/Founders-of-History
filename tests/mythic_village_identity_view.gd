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
# Take a short, isolated sample of the actual actor/view update. Begin at a
# naturally scheduled water shift, step the view until one trip is complete.
# No production times, water stores, member counts or map geometry are edited.
func watch_runner(site:Dictionary,survey:Trails,items:Dictionary) -> void:
	var worker:Node3D;var shift:=0.
	for tt in range(0,1440,6):
		Life.update_duties(site,float(tt),h.game.mythicWorld.raids)
		for i in site.members.size():
			if site.members[i].get("duty","")!="fetch":continue
			worker=items.get("actor:%d:%d:%d"%[int(site.id),i,int(site.age)])
			if worker!=null:break
		if worker!=null:shift=float(tt);break
	check(worker!=null,"No scheduled water collector entered scene")
	if worker==null:return
	var path:PackedVector2Array=survey.paths.bank
	var collected:=false;var returned:=false;var previous:=Vector2.ZERO;var steps:=0
	var water:float=site.waterStore
	# Stop immediately on first complete trip. This is not a campaign playthrough.
	for i in 900:
		h.game.time=shift+i*.5
		h.mythic_world.update_models(false,.5)
		var at:=Vector2(worker.position.x,worker.position.z)
		if i>0 and at.distance_squared_to(previous)>.0001:
			check(survey.path_clear(previous,at),"Collector stepped outside dry path at "+str(at))
			steps+=1
		previous=at
		if at.distance_to(path[-1])<.45 and worker.get_meta("clip","")=="scoop":collected=true
		if collected and at.distance_to(path[0])<.45:returned=true;break
	check(collected and returned and steps>2,"Water trip never reached bank and returned: "+str(site.kind))
	check(is_equal_approx(site.waterStore,water),"Watching the collection granted water twice")
	print("VILLAGE_TRIP ",site.kind," scooped=",collected," returned=",returned," walking_steps=",steps)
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
		if DisplayServer.get_name()=="headless":watch_runner(site,survey,items)
		got[site.kind]=true
		var aim:=survey.base+Vector2(survey.layout.fire)
		h.zoom=47. if site.kind=="orc" else 34.;h.map_change_time=0.;h.camera_target=Vector3(aim.x,0,aim.y);h.update_camera()
		if out!="" and DisplayServer.get_name()!="headless":
			for i in 12:await process_frame
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			check(im!=null and not im.is_empty() and im.save_png(out.path_join("village_"+str(site.kind)+".png"))==OK,"PNG save failed")
		if out!="" and DisplayServer.get_name()!="headless":
			var water:Vector2=path[-1]
			var mid:=path[maxi(0,path.size()-2)].lerp(water,.76)
			h.zoom=26.;h.map_change_time=0.;h.camera_target=Vector3(mid.x,0,mid.y);h.update_camera()
			for i in 6:await process_frame
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			check(im!=null and not im.is_empty() and im.save_png(out.path_join("bank_"+str(site.kind)+".png"))==OK,"Bank PNG save failed")
		if got.size()==2:break
	check(got.size()==2,"Did not see two grounded riverside settlements: "+str(sample_rows))
	print("VILLAGE_GAME_CHECK got=",got," failures=",failures)
	quit(1 if failures else 0)
