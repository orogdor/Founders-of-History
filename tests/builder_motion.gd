extends SceneTree
## Ehitajate liikumine detailkaardil: mängija linnas 3 ehitusplatsi, ehitajad toovad materjali ja ehitavad.
## Mõõdab: hüpped (teleport), "liigub" aga seisab, liigub ilma kõnnita, kõnnib paigal, ehitajad üksteise sees,
## ehitaja hoone sees.
## Peata: godot --headless --path . -s tests/builder_motion.gd
## Piltidega: godot --path . --resolution 1600x900 -s tests/builder_motion.gd -- <kaust>
const Humans=preload("res://scripts/human_factory.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var out_dir:=""

func _initialize():
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func run():
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text="20261203"
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i)
	menu.difficulty.select(1);menu.start_new()
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		assert(Time.get_ticks_msec()-started<240000,"Maailma loomine võttis liiga kaua")
		await process_frame
	menu.close_menu();scene.set_process(false);scene.paused=false
	var steps:=0
	while float(scene.game.time)<121.0 and steps<1200:
		scene._process(0.25);steps+=1
		if steps%40==0:await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	assert(mine>=0)
	var city: Dictionary=scene.game.cities[mine]
	var res: Dictionary=city.economy.realms[0].resources
	for k in res.keys():res[k]=maxf(float(res[k]),900.0)
	var placed:=[]
	for type in ["house","lumber","house","gatherer"]:
		if scene.place_ai_building(city,scene.ensure_city_runtime(city),type,city):placed.append(type)
	print("PLATSID ",placed);city.builderCount=3.0
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	for f in 240:
		scene._process(1.0/30.0);await process_frame
		if not scene.detail_root.tree_pending and f>60:break
	var detail=scene.detail_root
	var last:={};var stats:={"facing_bad":0,"frames":0,"jumps":0,"stuck":0,"slide":0,"treadmill":0,"overlap":0,"inside":0,"speed_sum":0.0,"speed_n":0}
	var statuses:={};var clips:={};var shot:=0
	for f in (1800 if out_dir=="" else 700):
		scene._process(1.0/30.0);await process_frame
		var agents: Array=city.get("builderAgents",[])
		var spots: Array=[]
		for i in mini(agents.size(),detail.builder_people.size()):
			var w: Dictionary=agents[i];var p: Node3D=detail.builder_people[i]
			if not p.visible:continue
			statuses[str(w.get("status",""))]=int(statuses.get(str(w.get("status","")),0))+1
			var pos:=Vector2(p.position.x,p.position.z)
			var pl: AnimationPlayer=p.get_meta("human_player") if p.has_meta("human_player") else null
			var clip:=str(pl.current_animation) if pl!=null else ""
			clips[clip]=int(clips.get(clip,0))+1
			if last.has(i):
				var step: float=pos.distance_to(last[i])
				if step>1.2:stats.jumps+=1;print("HÜPE ehitaja ",i," ",snappedf(step,0.01)," ",w.get("status",""))
				if bool(w.get("moving",false)):
					stats.speed_sum+=step*30.0;stats.speed_n+=1
					if step<0.001:stats.stuck+=1
					if clip in ["idle","fix_kneel","interact",""]:stats.slide+=1
				elif step>0.02:stats.slide+=1
				if not bool(w.get("moving",false)) and step<0.001 and clip.begins_with("walk"):stats.treadmill+=1
			last[i]=pos
			if bool(w.get("working",false)):
				var site: Dictionary=w.get("buildSite",{})
				if not site.is_empty():
					var to:=Vector2(float(site.x),float(site.z))-pos
					if absf(angle_difference(p.rotation.y,atan2(to.x,to.y)))>0.6:stats.facing_bad+=1
				else:stats.facing_bad+=1
			for s in spots:
				if s.distance_to(pos)<0.45:stats.overlap+=1
			spots.append(pos)
			for b in city.economy.buildings:
				if b.get("virtual",false) or not b.get("ready",false) or b.type in ["field","road","wall","palisade"]:continue
				var c: Variant=Nav.clearance(b)
				if c!=null and absf(pos.x-float(b.x))<float(c.rx)*0.8 and absf(pos.y-float(b.z))<float(c.rz)*0.8:stats.inside+=1
	# (inside: valmis hoone sees; facing_bad: ehitab, aga selg platsi poole)
		stats.frames+=1
		if out_dir!="" and f>=400 and f%100==0 and shot<6:
			for i in detail.builder_people.size():
				var p: Node3D=detail.builder_people[i]
				if p.visible and bool(city.builderAgents[i].get("working",false)):
					var cam:=Camera3D.new();cam.fov=40;root.add_child(cam);cam.current=true
					var site: Dictionary=city.builderAgents[i].get("buildSite",{})
					var focus:=Vector3(float(site.x),0,float(site.z)) if not site.is_empty() else p.global_position
					cam.global_position=focus+Vector3(7,8,10);cam.look_at(focus+Vector3(0,1.0,0))
					await process_frame;await process_frame
					root.get_texture().get_image().save_png("%s/ehitaja_%d.png" % [out_dir,shot]);shot+=1;cam.queue_free()
					break
	var speed:=float(stats.speed_sum)/maxf(1,float(stats.speed_n))
	print("STAATUSED ",statuses)
	print("KLIPID ",clips)
	print("MÕÕDUD ",stats," keskmine kiirus ",snappedf(speed,0.01)," m/s")
	var done:=0
	for b in city.economy.buildings:
		if b.get("ready",false):done+=1
	print("VALMIS HOONEID ",done," / ",city.economy.buildings.size())
	print("BUILDER_MOTION_DONE")
	quit()
