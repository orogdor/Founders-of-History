extends SceneTree
## Koletiste elu päris mängus: luuakse maailm, avatakse koletise pesa detailvaade mängija
## kaardivaliku kaudu ja keritakse mänguaega. Kontrollib, et koletis liigub oma plaani järgi
## (hundikari läheb jahile, grifoon sukeldub, draakon tõuseb lendu, ükssarvik rändab),
## saakjänes ilmub ja kaob ning skriptivigu ei teki. Simulatsiooni olekut proov ei muuda.
## godot --headless --path . -s tests/mythic_beast_view.gd            (kontroll)
## godot --path . --resolution 1600x900 -s tests/mythic_beast_view.gd -- <kaust> [seeme]   (pildid)
const BeastLife=preload("res://scripts/mythic_beast_life.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
var h: Node
var problems:=0
var shots: Array=[]

func _initialize() -> void:
	run.call_deferred()

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

## Hetk, mil pesa esimese isendi plaan vastab tingimusele (maastiku kuivuse kontrolliga nagu mängus).
func moment(site: Dictionary,record: Dictionary,test: Callable) -> float:
	var origin:=Vector2(float(site.x),float(site.z))
	var heights: Array=record.heights;var visual: PackedVector4Array=record.visual
	var marsh: bool=str(site.kind)=="bog_beast"
	var open:=func(p: Vector2)->bool:
		var at:=origin+p
		return Terrain.contains_local(at) and (marsh or Terrain.dry_ground(heights,visual,at.x,at.y))
	var t:=float(h.game.time)
	for i in 6000:
		if test.call(BeastLife.plan(site,0,t,open),t):
			# A dragon is alert twice in a cycle: on waking, before it flies, and when it digests. A flight with prey is wanted here.
			var later:=BeastLife.plan(site,0,t+60.,open) if str(site.kind)=="dragon" else {}
			if str(site.kind)!="dragon" or float(later.get("alt",0.))>4. and later.has("prey"):return t
		t+=0.5
	return -1.0

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0] if not args.is_empty() else ""
	var seed_value:=int(args[1]) if args.size()>1 else 3141
	var only:=(args[2] as String).split(",") if args.size()>2 else PackedStringArray()   # nt "dragon"
	h=load("res://main.tscn").instantiate();root.add_child(h);current_scene=h
	h.autosave_suspended=true;h.set_process(false);h.pending_size=0;h.pending_teams=2
	h.begin_world_generation(seed_value)
	while h.generation_thread!=null:await process_frame
	h.end_migration();h.menu_open=false;h.game_hud.opening_guide.dismiss_panel()
	h.graphics_daylight="day";h.elapsed=121.;h.game.time=121.;h.update_daylight();h.reveal_all=true
	var wanted:={"wolf":func(l,_t):return str(l.clip)=="walk" and l.has("prey"),
		"griffin":func(l,_t):return str(l.clip)=="fly" and float(l.get("alt",0))>2.0 and l.has("prey"),
		"harpy":func(l,_t):return str(l.clip)=="fly" and float(l.get("alt",0))>2.0 and l.has("prey"),
		"dragon":func(l,_t):return str(l.clip)=="alert",
		"unicorn":func(l,t):return str(l.clip)=="walk" and BeastLife.hour(t)>9.0,
		"bog_beast":func(l,_t):return str(l.clip)=="walk" and l.has("prey") and float(l.rate)<0.4}
	var tested:={}
	for site: Dictionary in h.game.mythicWorld.sites:
		var kind:=str(site.kind)
		if not wanted.has(kind) or tested.has(kind) or str(site.phase)!="idle":continue
		if not only.is_empty() and not kind in only:continue
		if h.detail_mode:h.toggle_detail()
		var p:=Vector2i(site.c,site.r);h.selected=p
		h.game.explored[0]["%d:%d"%[p.x,p.y]]=true
		h.open_selected_tile()
		if not h.detail_mode:fail("pesa detailvaade ei avanenud: "+kind);continue
		var record: Dictionary={}
		for r: Dictionary in h.mythic_world.detail_tiles:
			if r.tile==p:record=r
		var leader: Node3D=record.get("items",{}).get("actor:%d:0:%d"%[int(site.id),int(site.age)])
		if leader==null:fail("pesa isendit pole vaates: "+kind);continue
		var start:=moment(site,record,wanted[kind])
		if start<0.0:fail("ei leidnud %s tegevust" % kind);continue
		tested[kind]=true
		h.game.time=start
		var from:=leader.position;var farthest:=0.0;var clips:={};var prey_seen:=false;var prey_gone_after:=false;var top:=0.0
		var steps:=560 if kind=="dragon" else 240   # 2 minutit mänguaega (draakonil lend ja jaht: üle 4 minuti)
		for i in steps:
			h.game.time=start+i*0.5
			h.mythic_world.update_models(false,0.5);h.mythic_world.hide_stale_prey()
			farthest=maxf(farthest,Vector2(leader.position.x,leader.position.z).distance_to(Vector2(from.x,from.z)))
			top=maxf(top,leader.position.y-maxf(0.0,h.detail_rendered_height(leader.position.x,leader.position.z)))
			clips[str(leader.get_meta("clip",""))]=true
			var hare: Variant=record.get("prey",{}).get("%d:0:0"%int(site.id))
			if is_instance_valid(hare) and (hare as Node3D).visible:prey_seen=true
			elif prey_seen:prey_gone_after=true
			if out!="" and (i in [20,70,130] if kind!="dragon" else i in [70,240,290,330,400]):
				await snapshot(leader,"%s · %s" % [kind,str(leader.get_meta("clip",""))])
			if i%20==0:await process_frame
		print("KOLETIS %s pesa %s: liikus kuni %.1f m, kõrgeim %.1f m, klipid %s, jänes nähtud %s, kadus %s" % [kind,p,farthest,top,clips.keys(),prey_seen,prey_gone_after])
		if kind in ["wolf","griffin","harpy","dragon","unicorn"] and farthest<6.0:fail(kind+" ei liikunud pesast eemale")
		if kind in ["griffin","harpy","dragon"] and top<4.0:fail(kind+" ei tõusnud lendu")
		if kind in ["wolf","griffin","harpy","bog_beast","dragon"] and not (prey_seen and prey_gone_after):fail(kind+": saakjänest ei näidatud või see ei kadunud")
	if tested.is_empty():fail("maailmas polnud ühtegi kontrollitavat koletise pesa")
	print("KONTROLLITUD ",tested.keys())
	if out!="" and not shots.is_empty():
		var sheet:=Image.create(1600,450*ceili(shots.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out.path_join("koletised_mangus.png"))
	print("MYTHIC_BEAST_VIEW_OK" if problems==0 else "MYTHIC_BEAST_VIEW_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)

func snapshot(model: Node3D,title: String) -> void:
	var at:=model.global_position
	var eye:=at+Vector3(9,7,11)
	h.camera.position=eye;h.camera.look_at(at+Vector3.UP,Vector3.UP)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty():return
	img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS)
	print("PILT ",title);shots.append(img)
