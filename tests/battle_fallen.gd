extends SceneTree
## Lahinguvaate sõdurite liigutused: tabamus, kilbimüür, langemine (surmaliigutus või kukkumine),
## lamamine ja maasse vajumine. Ainult välimus: lahingu olekut ei muudeta.
## Peata: godot --headless --path . -s tests/battle_fallen.gd
## Pildiga: godot --path . --resolution 1600x900 -s tests/battle_fallen.gd -- <kaust>
const View=preload("res://scripts/battle_view.gd")
const Humans=preload("res://scripts/human_factory.gd")
var out_dir:=""
var bad: Array=[]

class FlatView:
	extends "res://scripts/battle_view.gd"
	func ground(_x: float,_z: float) -> float:return 0.0
	func is_selected(_unit: Dictionary) -> bool:return false

class Host:
	extends Node
	var camera: Camera3D
	var simulation_paused:=false
	var paused:=false
	var menu_open:=false

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func check(ok: bool,text: String) -> void:
	if not ok:bad.append(text)

func squad(source: int,team: int,kind: String,x: float,formation:="") -> Dictionary:
	var men: Array=[]
	for i in 3:men.append({"id":i,"index":i,"x":x+i*1.6,"z":float(team)*4.0,"hp":10.0,"heading":PI if team==1 else 0.0,"moving":false})
	return {"source":source,"team":team,"kind":kind,"men":men,"hp":30.0,"x":x,"z":float(team)*4.0,"formation":formation}

func run() -> void:
	var world:=Node3D.new();root.add_child(world)
	var host:=Host.new();world.add_child(host)
	var cam:=Camera3D.new();cam.fov=40;world.add_child(cam);host.camera=cam
	cam.position=Vector3(3.0,4.5,12.0);cam.look_at(Vector3(3.0,0.6,2.0))
	if out_dir!="":
		var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
		e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.6;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.85;env.environment=e;world.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,30,0);sun.shadow_enabled=true;world.add_child(sun)
		var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(80,80);g.mesh=pm
		var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.36,0.47,0.27);g.material_override=gm;world.add_child(g)
	var view:=FlatView.new();view.host=host
	# infantry: oma animatsioonidega (surm, tabamus, kilbimüür); spearman: kiviaja sõdalane HumanMotioniga
	view.battle={"elapsed":0.0,"squads":[squad(1,0,"infantry",0.0,"shield_wall"),squad(2,1,"spearman",0.0)]}
	world.add_child(view);view.set_process(false)   # ilma kasutajaliideseta: kaadrid juhib proov
	view.sync_models()
	check(view.models.size()==6,"mudeleid peab olema 6, oli %d" % view.models.size())
	var wall:=str(view.animation_state.get("0:0",""))
	check(wall=="shield_wall" or wall.ends_with("_hold_wall@hold"),"kilbimüüris seisja peab kükitama kilbi taha, oli %s" % wall)
	var shots: Array=[]
	await shot(shots,"rivis")
	# Relvaga mudel mängib tõrjeklippi ühel tabamusel kolmest. Sõduri 0:1
	# jaoks käivitab 0,51 s tabamus selle haru, 0,50 s jätab kilbi ette.
	view.battle.elapsed=0.51;view.battle.squads[0].men[1].hp=6.0;view.animation_clock=0.0;view.sync_models()
	var hit:=str(view.animation_state.get("0:1",""))
	check(is_equal_approx(float(view.hit_until.get("0:1",0.)),.89),"haavatu tabamus peab kestma 0,38 s")
	check(hit=="hit" or ("_guard_" in hit and hit.ends_with("@h0.89")),"haavatu peab võpatama, oli %s" % hit)
	# oma animatsioonita sõdur (HumanMotion): tabamus ja odasein
	view.battle.elapsed=0.7;view.battle.squads[1].men[2].hp=5.0;view.animation_clock=0.0;view.sync_models()
	var hurt_model: Node3D=view.models["1:2"]
	check(view.motions.has("1:2"),"kiviaja sõdalasel peab olema HumanMotion")
	# langemine
	view.battle.elapsed=1.0;view.battle.squads[0].men[0].hp=0.0;view.battle.squads[1].men[0].hp=0.0
	var anim_model: Node3D=view.models["0:0"];var proc_model: Node3D=view.models["1:0"]
	view.animation_clock=0.0;view.sync_models()
	check(view.fallen.size()==2,"langenuid peab olema 2, oli %d" % view.fallen.size())
	check(not view.models.has("0:0") and not view.models.has("1:0"),"langenu ei tohi olla elavate seas")
	check(is_instance_valid(anim_model) and is_instance_valid(proc_model),"langenu ei tohi kohe kaduda")
	var player: AnimationPlayer=view.animation_player(anim_model)
	check(player!=null and player.current_animation=="death","animatsiooniga sõdur peab mängima surma, oli %s" % (player.current_animation if player!=null else "puudub"))
	for f in 24:
		view.update_fallen(1.0/30.0);view.follow_soldiers(1.0/30.0)
		if f==8:await shot(shots,"langeb")
		await process_frame
	check(proc_model.rotation.x<-1.2,"HumanMotioniga sõdur peab kukkuma (rotation.x %.2f)" % proc_model.rotation.x)
	await shot(shots,"lamab")
	# paus: lamav sõdur ei vaju
	var y:=proc_model.position.y
	for f in 30:view.update_fallen(0.0)
	check(is_equal_approx(proc_model.position.y,y),"pausi ajal ei tohi langenu vajuda")
	# lamab ~9 s, vajub ~2,5 s ja kaob
	for f in int(10.5*30):view.update_fallen(1.0/30.0)
	check(proc_model.position.y<y-0.1,"langenu peab hakkama maasse vajuma")
	for f in int(2.0*30):view.update_fallen(1.0/30.0)
	await process_frame
	check(view.fallen.is_empty(),"langenud peavad lõpuks kaduma (%d alles)" % view.fallen.size())
	# põgenenu kaob kohe (ei lange)
	view.battle.squads[1].men[1].escaped=true;view.sync_models()
	check(view.fallen.is_empty(),"põgenenu ei tohi langeda")
	if out_dir!="" and not shots.is_empty():
		var w: int=shots[0].get_width();var h: int=shots[0].get_height()
		var sheet:=Image.create(w*shots.size(),h,false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,w,h),Vector2i(i*w,0))
		sheet.save_png(out_dir+"/lahing_langemine.png");print("PILT lahing_langemine")
	for x in bad:print("VIGA ",x)
	print("BATTLE_FALLEN_OK" if bad.is_empty() else "BATTLE_FALLEN_VIGU %d" % bad.size())
	quit(0 if bad.is_empty() else 1)

func shot(shots: Array,_label: String) -> void:
	if out_dir=="":return
	await process_frame;await process_frame
	var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8)
	img.resize(img.get_width()/2,img.get_height()/2,Image.INTERPOLATE_LANCZOS)
	shots.append(img)
