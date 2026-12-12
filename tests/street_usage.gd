extends SceneTree
## Kuidas linnarahvas tänavaid kasutab: salvestusest avatakse mängija linn ja minut mänguaega
## mõõdetakse, kui suur osa kõndimisest on tallatud tänaval (maanteel) ja kui palju elanikke on
## linnaruudul vs. kui paljud on vaates näha.
## godot --headless --path . -s tests/street_usage.gd -- <salvestus.json> [sekundid]
var problems:=0

func _initialize() -> void:call_deferred("run")

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	if a.is_empty():
		printerr("Usage: godot --headless -s tests/street_usage.gd -- <save.json> [seconds]")
		quit(2)
		return
	var seconds:=float(a[1]) if a.size()>1 else 60.0
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.load_partial(a[0])
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>400000:
			push_error("Street usage test timed out while loading the save")
			quit(1)
			return
		await process_frame
	if scene.game.is_empty():
		push_error("Street usage test could not load "+a[0])
		quit(1)
		return
	for f in 20:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false);scene.paused=false
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	if mine<0:
		push_error("The save has no player city to measure")
		quit(1)
		return
	var city: Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	for f in 120:
		scene._process(1.0/30.0)
		if f%10==0:await process_frame
	var runtime: Dictionary=scene.ensure_city_runtime(city)
	var nav=runtime.nav
	var on:=0;var off:=0;var worker_on:=0;var worker_off:=0;var shown_max:=0;var present_max:=0
	var frames:=int(seconds*30.0)
	for f in frames:
		scene._process(1.0/30.0)
		if f%15!=0:continue
		for person: Dictionary in city.get("residentLife",{}).get("people",[]):
			if str(person.get("activity",""))!="walk":continue
			var k: int=nav.index(float(person.x),float(person.z))
			if k<0:continue
			if nav.road_level(nav.road_strength(k))>=1:on+=1
			else:off+=1
		for worker: Dictionary in city.get("world",{}).get("workers",{}).values():
			if not worker.get("moving",false):continue
			var k: int=nav.index(float(worker.x),float(worker.z))
			if k<0:continue
			if nav.road_level(nav.road_strength(k))>=1:worker_on+=1
			else:worker_off+=1
		var present:=0
		for person: Dictionary in city.get("residentLife",{}).get("people",[]):
			if absf(float(person.x))<112.5 and absf(float(person.z))<97.5:present+=1
		present_max=maxi(present_max,present)
		for child in scene.detail_root.get_children():
			if child.has_method("refresh_people") and "actors" in child:shown_max=maxi(shown_max,(child.actors as Array).size())
		if f%300==0:await process_frame
	var heat_cells:=0
	for key in nav.heat:
		if nav.road_level(nav.road_strength(int(key)))>=1:heat_cells+=1
	print("ELANIKUD kõndimas tänaval %d, tänavast väljas %d (%.0f %% tänaval)" % [on,off,100.0*on/maxi(1,on+off)])
	print("TÖÖLISED liikumas tänaval %d, väljas %d (%.0f %% tänaval)" % [worker_on,worker_off,100.0*worker_on/maxi(1,worker_on+worker_off)])
	print("TÄNAVARAKKE (tallatud, tase>=1) %d" % heat_cells)
	print("ELANIKKE ruudul kuni %d, vaates näha kuni %d" % [present_max,shown_max])
	# hoonete uksed vs. lähim tallatud tänav
	var streets: Array=[]
	for key in nav.heat:
		if nav.road_level(nav.road_strength(int(key)))>=1:
			var p: Dictionary=nav.point(int(key));streets.append(Vector2(float(p.x),float(p.z)))
	var far: Array=[]
	var total:=0
	for b: Dictionary in city.economy.buildings:
		if not b.get("ready",false) or b.get("virtual",false) or str(b.type) in ["field","pasture","stonewall","palisade","bridge"]:continue
		var door: Dictionary=nav.door(b);var d:=INF
		for q: Vector2 in streets:d=minf(d,q.distance_to(Vector2(float(door.x),float(door.z))))
		total+=1
		if d>5.0:far.append("%s %.0f m" % [b.type,d])
	print("HOONEID %d, uksest tänavani üle 5 m: %d %s" % [total,far.size(),far])
	print("STREET_USAGE_DONE")
	quit(0)
