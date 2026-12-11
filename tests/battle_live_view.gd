extends SceneTree
## Päris lahinguvaade mängus: uus maailm, mängija linna juurde välilahing (tests/battle_fixture.json,
## väed lähemale nihutatud), lahingu simulatsioon käib ja vaade näitab sõdureid, tabamusi ja langenuid.
## Kontrollib, et langenud jäävad hetkeks maha, vajuvad maasse ja kaovad ning skriptivigu ei teki.
## godot --path . --resolution 1600x900 -s tests/battle_live_view.gd -- <kaust>
## Lähivaade: keskkonnamuutuja FOH_BATTLE_ZOOM (nt 16).
var out_dir:=""
var problems: Array=[]

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func note(text: String) -> void:
	problems.append(text);print("PROBLEEM ",text)

func run() -> void:
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text="4242"
	menu.difficulty.select(1);menu.start_new()
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>300000:note("maailma loomine üle 5 minuti");break
		await process_frame
	menu.close_menu();scene.paused=false;scene.set_process(false)   # kaadreid juhib proov (0,1 s mänguaega)
	print("MAAILM VALMIS ",(Time.get_ticks_msec()-started)/1000," s")
	var fixture: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/battle_fixture.json"))
	var battle: Dictionary=fixture.initial.duplicate(true)
	var at: Vector2i=scene.player
	battle.cell.c=at.x;battle.cell.r=at.y
	# FOH_BATTLE_KINDS="0:infantry=man_at_arms,1:infantry=halberdier": teised väeliigid samas lahingus (relvade pildid)
	var swap: Dictionary={}
	for pair in OS.get_environment("FOH_BATTLE_KINDS").split(",",false):
		var parts:=pair.split("=");if parts.size()==2:swap[parts[0]]=parts[1]
	for unit in battle.squads:
		var swap_key:="%d:%s" % [int(unit.team),str(unit.kind)]
		if swap.has(swap_key):unit.kind=swap[swap_key]
	for unit in battle.squads:
		var shift:=124.0 if int(unit.team)==0 else -124.0
		unit.x=float(unit.x)+shift;unit.deployment.x=float(unit.deployment.x)+shift;unit.anchor.x=float(unit.anchor.x)+shift
		for man in unit.men:man.x=float(man.x)+shift
		unit.combatMode="auto";unit.advance=true;unit.target=null;unit.attackTargetSource=null;unit.manualOrder=false
	scene.game.battle=battle
	scene.restore_field_battle()
	if scene.battle_view==null:
		note("lahinguvaade ei avanenud");finish();return
	var view=scene.battle_view
	var close:=float(OS.get_environment("FOH_BATTLE_ZOOM")) if OS.get_environment("FOH_BATTLE_ZOOM")!="" else 55.0
	var peak_fallen:=0;var shots: Array=[];var seen_hit:=false;var seen_death_anim:=false
	var peak_litter:=0;var peak_smoke:=0;var peak_turned:=0   # vastase poole pööranud sõdurid   # maha kukkunud relvad, püssirohusuits
	var arms_seen: Dictionary={}   # relvaliigutused (weapon_arsenal/combat_moves), mida lahingus mängiti
	var ended_at:=-1   # lahingu lõpu järel veel 3 s: võitjad tõstavad relvad
	for f in 900:   # 90 s lahingut
		scene._process(0.1)
		if f%10==0:await process_frame
		if f%100==0:
			var fat: Array=[];var mor: Array=[]
			for unit in battle.squads:
				for man in unit.men:
					if float(man.hp)>0:fat.append(float(man.get("fatigue",0)));mor.append(float(man.get("morale",100)))
			if not fat.is_empty():print("VÄSIMUS keskm %.0f max %.0f · MORAAL min %.0f · väsinuid %d kõikujaid %d" % [fat.reduce(func(a,b):return a+b,0.0)/fat.size(),fat.max(),mor.min(),fat.filter(func(v):return v>=view.TIRED_AT).size(),mor.filter(func(v):return v<view.WAVER_AT).size()])
		if f%100==0:print("KAADER ",f," lahinguaeg ",snappedf(float(battle.elapsed),0.1)," langenuid ",view.fallen.size()," väed ",battle.squads.map(func(u):return "%d:%s x%.0f hp%.0f %s" % [int(u.team),u.kind,float(u.x),float(u.hp),str(u.get("phase",u.get("state","")))]))
		if battle.get("result")!=null:
			if ended_at<0:ended_at=f
			if f-ended_at>=30:
				if out_dir!="":
					await process_frame;await process_frame
					var img_end:=root.get_texture().get_image();img_end.convert(Image.FORMAT_RGBA8)
					img_end.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(img_end)
				break
		peak_fallen=maxi(peak_fallen,view.fallen.size())
		if view.effects!=null:
			peak_litter=maxi(peak_litter,view.effects.litter.size())
			peak_smoke=maxi(peak_smoke,view.effects.smoke_state.filter(func(st):return float(st[0])>=0.0).size())
		var turned:=0
		for k in view.shown_yaw:
			var man_k: Variant=view.men_lookup.get(k)
			if man_k is Dictionary and absf(wrapf(float(view.shown_yaw[k])-float(man_k.get("heading",0)),-PI,PI))>0.4:turned+=1
		peak_turned=maxi(peak_turned,turned)
		for k in view.animation_state:
			if view.animation_state[k]=="hit":seen_hit=true
			var state: String=str(view.animation_state[k])
			if state.begins_with("arms/"):arms_seen[state.split("@")[0]]=true
		for k in view.fallen:
			var p=view.fallen[k].get("player")
			if p!=null and is_instance_valid(p) and p.current_animation=="death":seen_death_anim=true
		# kaamera jalaväe kokkupõrke keskele
		var sum:=Vector3.ZERO;var n:=0
		for key in view.models:
			var m: Node3D=view.models[key]
			if absf(m.position.x)<14.0:sum+=m.position;n+=1
		if n>0:scene.camera_target=sum/n
		scene.zoom=close;scene.update_camera()
		if out_dir!="" and f in [150,300,450,600]:
			await process_frame;await process_frame
			var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(img)
	var natural_result: Variant=battle.get("result")
	if natural_result==null:
		# lahing ei jõudnud lõpuni: kuulutame võidu, et näha võitjate liigutust (simulatsioon seisab)
		battle["result"]="victory"
		var look: Vector3=scene.camera_target
		for f in 30:
			scene._process(0.1)
			scene.camera_target=look;scene.zoom=close;scene.update_camera()
			if f%10==0:await process_frame
			for k in view.animation_state:
				var state: String=str(view.animation_state[k])
				if state.begins_with("arms/"):arms_seen[state.split("@")[0]]=true
		if out_dir!="":
			await process_frame;await process_frame
			var img_won:=root.get_texture().get_image();img_won.convert(Image.FORMAT_RGBA8)
			img_won.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(img_won)
	print("LAHING aeg %.1f s, tulemus %s, langenuid korraga kuni %d, tabamusi nähtud %s, surmaliigutus %s" % [float(battle.elapsed),str(natural_result),peak_fallen,seen_hit,seen_death_anim])
	var arms_list: Array=arms_seen.keys();arms_list.sort()
	print("RELVALIIGUTUSED ",arms_list.size()," ",arms_list)
	if not arms_list.any(func(c):return "_attack_" in c):note("ühtegi relvarünnakut ei mängitud")
	if not arms_list.any(func(c):return "_guard_" in c):note("ühtegi kaitseliigutust ei mängitud")
	if not arms_list.any(func(c):return c.ends_with("_cheer")):note("võitjad ei tõstnud relvi")
	print("LAHINGUVÄLI maha kukkunud relvi ",peak_litter," suitsupahvakuid ",peak_smoke," vastase poole pööranuid korraga ",peak_turned)
	if peak_fallen>0 and peak_litter==0:note("langenute relvad ei kukkunud maha")
	if peak_fallen==0:note("ükski langenu ei jäänud maha")
	if not seen_death_anim:note("surmaliigutust ei mängitud")
	if out_dir!="" and not shots.is_empty():
		var sheet:=Image.create(1600,450*ceili(shots.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out_dir+"/lahing_mangus.png");print("PILT lahing_mangus")
	finish()

func finish() -> void:
	print("BATTLE_LIVE_VIEW_OK" if problems.is_empty() else "BATTLE_LIVE_VIEW_PROBLEEME %d" % problems.size())
	quit(0 if problems.is_empty() else 1)
