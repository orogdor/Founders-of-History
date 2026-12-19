extends SceneTree
## Orkide ja goblinite küla elu päris mängus (mythic_villager_motion.gd): luuakse maailm, avatakse
## küla mängija kaardivaliku kaudu, keritakse õhtusse (lõkke äärde istumine) ja päeva (tööd, veokäigud).
## Kontrollib: lõkke ääres pööravad istujad pead (vaatavad rääkijat), kõndijad ei lähe üksteisest läbi,
## kõndijatel on eri kiirused ja nad kiirendavad paigalt. Pildid: -- <kaust>.
## godot --headless --path . -s tests/mythic_village_behaviour.gd
const Life=preload("res://scripts/mythic_village_life.gd")
var h: Node
var problems:=0
var shots: Array=[]
var out:=""

func _initialize() -> void:
	run.call_deferred()

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

func actors(site: Dictionary,record: Dictionary) -> Array:
	var list: Array=[]
	for i in site.members.size():
		var m: Variant=record.items.get("actor:%d:%d:%d"%[int(site.id),i,int(site.age)])
		if is_instance_valid(m):list.append([i,m])
	return list

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	out=args[0] if not args.is_empty() else ""
	h=load("res://main.tscn").instantiate();root.add_child(h);current_scene=h
	h.autosave_suspended=true;h.set_process(false);h.pending_size=0;h.pending_teams=2
	h.begin_world_generation(3141)
	while h.generation_thread!=null:await process_frame
	h.end_migration();h.menu_open=false;h.game_hud.opening_guide.dismiss_panel()
	h.graphics_daylight="dynamic";h.reveal_all=true
	var done:={}
	for site: Dictionary in h.game.mythicWorld.sites:
		var kind:=str(site.kind)
		if kind not in ["orc","goblin"] or done.has(kind) or str(site.phase)!="idle":continue
		if h.detail_mode:h.toggle_detail()
		var p:=Vector2i(site.c,site.r);h.selected=p;h.game.explored[0]["%d:%d"%[p.x,p.y]]=true
		h.open_selected_tile()
		if not h.detail_mode:fail("küla ei avanenud");continue
		var record: Dictionary={}
		for r: Dictionary in h.mythic_world.detail_tiles:
			if r.tile==p:record=r
		if record.is_empty() or actors(site,record).size()<3:continue
		done[kind]=true
		# õhtu: orkid istuvad lõkke ääres kell 17-21 (goblinitel söök 17-19)
		var evening:=(19.5 if kind=="orc" else 17.5)
		var t0:=(evening-8.0)*60.0+1440.0
		h.game.time=t0;h.elapsed=t0
		Life.update_duties(site,t0,h.game.mythicWorld.raids)
		var turned:=0;var sitters:=0
		for i in 900:
			h.game.time=t0+i/30.0;h.elapsed=h.game.time
			h.mythic_world.visual_time+=1.0/30.0
			h.mythic_world.update_models(false,1.0/30.0)
			if i%30==0:await process_frame
		for pair in actors(site,record):
			var m: Node3D=pair[1]
			if str(m.get_meta("village_act","")) in ["sit","eat"]:
				sitters+=1
				if absf(float(m.get_meta("head_yaw",0.0)))>0.1:turned+=1
		print("ÕHTU %s: lõkke ääres %d, pead pööranud %d" % [kind,sitters,turned])
		if sitters<2:fail(kind+": õhtul pole kedagi lõkke ääres")
		if sitters>=2 and turned==0:fail(kind+": lõkke ääres ei vaata keegi rääkijat")
		if out!="":await snapshot(site,record,"%s · õhtu lõkke ääres" % kind)
		# päev: tööd ja veokäigud; kõndijate vahe ja kiirused
		var t1:=((10.0 if kind=="orc" else 23.0)-8.0)*60.0+2880.0
		Life.update_duties(site,t1,h.game.mythicWorld.raids)
		var closest:=99.0;var speeds: Dictionary={};var started_slow:=0
		var last_speed: Dictionary={}
		for i in 1800:   # 60 s
			h.game.time=t1+i/30.0;h.elapsed=h.game.time
			h.mythic_world.visual_time+=1.0/30.0
			h.mythic_world.update_models(false,1.0/30.0)
			var walkers: Array=[]
			for pair in actors(site,record):
				var m: Node3D=pair[1]
				var v:=float(m.get_meta("walk_speed",0.0))
				if v>0.3:walkers.append(Vector2(m.position.x,m.position.z));speeds[pair[0]]=maxf(float(speeds.get(pair[0],0.0)),v)
				if float(last_speed.get(pair[0],0.0))==0.0 and v>0.0 and v<0.2:started_slow+=1
				last_speed[pair[0]]=v
			for a in walkers.size():
				for b in range(a+1,walkers.size()):closest=minf(closest,(walkers[a] as Vector2).distance_to(walkers[b]))
			if out!="" and i==900:await snapshot(site,record,"%s · päeval tööl" % kind)
			if i%60==0:await process_frame
		var tops: Array=speeds.values().map(func(v):return snappedf(v,0.01))
		print("PÄEV %s: kõndijate suurimad kiirused %s, lähim vahe kõndides %.2f m, paigalt kiirendusi %d" % [kind,tops,closest,started_slow])
		if closest<0.55:fail(kind+": kõndijad läksid teineteisest läbi")
		if speeds.size()>=2 and (tops.max()-tops.min())<0.04:fail(kind+": kõigil sama kõndimiskiirus")
	if done.is_empty():fail("ühtegi küla ei leitud")
	if out!="" and not shots.is_empty():
		var sheet:=Image.create(1600,450*ceili(shots.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out.path_join("kylade_kaitumine.png"))
	print("MYTHIC_VILLAGE_BEHAVIOUR_OK" if problems==0 else "MYTHIC_VILLAGE_BEHAVIOUR_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)

## Kaamera elanike keskele (lõke või töökohad), kolmveerandvaates.
func snapshot(site: Dictionary,record: Dictionary,title: String) -> void:
	var sum:=Vector3.ZERO;var n:=0
	for pair in actors(site,record):
		var m: Node3D=pair[1]
		if m.visible:sum+=m.global_position;n+=1
	if n==0:return
	var center:=sum/n
	h.camera.position=center+Vector3(7.5,6.0,9.0);h.camera.look_at(center+Vector3.UP*1.0,Vector3.UP)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty():return
	img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(img);print("PILT ",title)
