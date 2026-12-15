extends SceneTree
## Testimäng: uus maailm, ränne, esimene linn, mõni minut mänguaega, siis linna detailkaart
## kivi-, pronksi- ja rauaajas. Kontrollib, et kõik töölised on HumanCreatori inimesed,
## et nende liigutused mängivad ja et lukus ajastuid ei saa uurida.
## Peata: godot --headless --path . -s tests/hc_playtest.gd
## Piltidega: godot --path . --resolution 1600x900 -s tests/hc_playtest.gd -- <väljundkaust>
const Humans=preload("res://scripts/human_factory.gd")
const Research=preload("res://scripts/research_rules.gd")

var out_dir:=""
var problems: Array=[]

func _initialize():
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:out_dir=args[0]
	call_deferred("run")

func note(text: String) -> void:
	problems.append(text);print("PROBLEEM ",text)

func run():
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text="20261129"
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i)
	menu.difficulty.select(1);menu.start_new()
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		assert(Time.get_ticks_msec()-started<240000,"Maailma loomine võttis liiga kaua")
		await process_frame
	menu.close_menu();scene.set_process(false);scene.paused=false
	print("MAAILM_VALMIS ",(Time.get_ticks_msec()-started)/1000.0," s")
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
	assert(mine>=0,"Mängijal peab rände lõpus olema linn")
	print("LINNAD ",scene.game.cities.size())
	# mõni minut mänguaega (majandus, AI, uuringud)
	for s in 480:
		scene._process(0.5)
		if s%30==0:await process_frame
	print("MANGUAEG ",snappedf(float(scene.game.time),1)," s, ajastud ",scene.game.ages)
	check_locks(scene)
	scene.switch_city(scene.city_select.selected if scene.city_select.item_count>0 else 0)
	scene.active_city_index=mine;var city: Dictionary=scene.game.cities[mine]
	scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	assert(scene.detail_mode and is_instance_valid(scene.detail_root),"Detailkaart ei avanenud")
	for f in 240:
		scene._process(1.0/30.0);await process_frame
		if not scene.detail_root.tree_pending and f>60:break
	for era in [0,1,2]:
		scene.game.ages[0]=era
		for f in 90:
			scene._process(1.0/30.0);await process_frame
		check_workers(scene,era)
		if out_dir!="":await shots(scene,era)
	print("PROBLEEME ",problems.size())
	for p in problems:print("  - ",p)
	print("HC_PLAYTEST_OK" if problems.is_empty() else "HC_PLAYTEST_PROBLEEMID")
	quit()

func check_locks(scene) -> void:
	var techs: Dictionary=Research.DATA.data.techs
	for team in scene.game.research.size():
		if int(scene.game.ages[team])>Research.MAX_AGE:note("tiim %d jõudis lukus ajastusse %d" % [team,scene.game.ages[team]])
		for id in scene.game.research[team].known:
			if int(techs[id].age)>Research.MAX_AGE:note("tiim %d uuris lukus teema %s" % [team,id])

func check_workers(scene,era: int) -> void:
	var detail=scene.detail_root;var real:=0;var total:=0;var clips:={};var still:=0
	for key in detail.worker_models:
		var model: Node3D=detail.worker_models[key]
		if not model.visible:continue
		total+=1
		if not Humans.is_real(model):continue
		real+=1
		if not model.has_meta("human_hc"):note("tööline %s pole HumanCreatori inimene" % key)
		if int(model.get_meta("human_era",-1))!=era:note("tööline %s riided vale ajastu (%s, peab %d)" % [key,model.get_meta("human_era",-1),era])
		var player: AnimationPlayer=model.get_meta("human_player") if model.has_meta("human_player") else null
		if player==null:
			note("töölisel %s pole liigutusi" % key);continue
		var clip:=str(player.current_animation)
		if clip=="":still+=1
		clips[clip]=int(clips.get(clip,0))+1
		var skel:=Humans.Rig.find_skeleton(model)
		var head:=skel.find_bone("Head");var foot:=skel.find_bone("foot_l")
		var hy:=(skel.global_transform*skel.get_bone_global_pose(head)).origin.y-(skel.global_transform*skel.get_bone_global_pose(foot)).origin.y
		var expect:=skel.global_transform.basis.get_scale().y*1.4
		if hy<0.35*expect and clip not in ["sit","sit_idle","crouch","kneel","dig","harvest","gather"]:note("tööline %s (%s) on kokku vajunud: pea %.2f üle jala" % [key,clip,hy])
	print("AJASTU ",era," töölisi ",total," uusi ",real," liigutused ",clips)
	# kõik teised inimesed detailkaardil (elanikud, rändajad, ehitajad)
	var others:={};var n_other:=0
	for node in detail.find_children("*","Node3D",true,false):
		if not node.has_meta("human_hc") or node in detail.worker_models.values():continue
		n_other+=1
		var pl: AnimationPlayer=node.get_meta("human_player") if node.has_meta("human_player") else null
		var c:=str(pl.current_animation) if pl!=null else "(liigutuseta)"
		if not node.is_visible_in_tree():c="(peidus)"
		elif c=="" and not node.has_meta("human_unit"):note("nähtav inimene %s (%s) seisab ilma liigutuseta" % [node.name,node.get_parent().name])
		others[c]=int(others.get(c,0))+1
		if not node.has_meta("human_unit") and int(node.get_meta("human_era",-1))!=era and node.is_visible_in_tree():note("inimene %s riided vale ajastu" % node.name)
	print("AJASTU ",era," teisi inimesi ",n_other," liigutused ",others)
	if total==0:note("ajastus %d pole ühtegi nähtavat töölist" % era)
	if real<total:note("ajastus %d on %d vana töölist" % [era,total-real])
	if still>0:note("ajastus %d seisab %d töölist ilma liigutuseta" % [era,still])

func shots(scene,era: int) -> void:
	var detail=scene.detail_root;var targets: Array=[]
	for key in detail.worker_models:
		var model: Node3D=detail.worker_models[key]
		if model.visible:targets.append(model)
	var hall: Dictionary=scene.game.cities[scene.active_city_index].economy.buildings[0]
	scene.camera_target=Vector3(hall.x,0,hall.z);scene.zoom=110.0;scene.update_camera()
	for f in 6:
		scene._process(1.0/30.0);await process_frame
	save("%s/mang_%d_linn.png" % [out_dir,era])
	var cam:=Camera3D.new();cam.fov=35;root.add_child(cam);cam.current=true
	for i in mini(3,targets.size()):
		var t: Node3D=targets[i]
		for k in 3:
			for f in 6:
				scene._process(1.0/30.0);await process_frame
			var p:=t.global_position;var dir:=Vector3(sin(0.6+k*0.9),0,cos(0.6+k*0.9))
			cam.global_position=p+dir*4.5+Vector3(0,3.2,0);cam.look_at(p+Vector3(0,1.4,0))
			await process_frame
			save("%s/mang_%d_toolised%d_%d.png" % [out_dir,era,i,k])
	cam.queue_free()

func save(path: String) -> void:
	root.get_texture().get_image().save_png(path);print("PILT ",path)
