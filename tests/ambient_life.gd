extends SceneTree
## Kaardi elu detailvaates (scripts/ambient_life.gd): liblikad, jaaniussid, linnuparv, hüppavad kalad.
## godot --headless --path . -s tests/ambient_life.gd                 (kontroll)
## godot --path . --resolution 1600x900 -s tests/ambient_life.gd -- <kaust>   (pildid)
## Luuakse maailm, avatakse veekogu kõrval olev ruut mängija kaardivaliku kaudu ning kontrollitakse
## suvepäeva, suveööd, talve ja vihma: kes on nähtav, kas kalad hüppavad ainult vees ja
## kas liblikad on kuival maal.
const Terrain=preload("res://scripts/detail_terrain.gd")
var h: Node
var problems:=0
var shots: Array=[]
var out:=""

func _initialize() -> void:
	run.call_deferred()

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

func steps(n: int) -> void:
	for i in n:
		h.update_ambient_life(0.1)
		if i%10==0:await process_frame

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	out=args[0] if not args.is_empty() else ""
	h=load("res://main.tscn").instantiate();root.add_child(h);current_scene=h
	h.autosave_suspended=true;h.set_process(false);h.pending_size=0;h.pending_teams=2
	h.begin_world_generation(3141)
	while h.generation_thread!=null:await process_frame
	h.end_migration();h.menu_open=false;h.game_hud.opening_guide.dismiss_panel()
	h.reveal_all=true
	# ruut, kus on järv või jõgi ja ümberringi kuiva maad (metsa- või rohumaa)
	var pick:=Vector2i(-1,-1)
	for r in range(4,h.Grid.ROWS-4):
		for c in range(4,h.Grid.COLS-4):
			var cell: Dictionary=h.grid[r*h.Grid.COLS+c]
			if cell.get("river",false) and not cell.get("lake",false) and str(h.visual_biome(r*h.Grid.COLS+c)) in ["forest","grassland","plains","meadow","temperate"]:
				pick=Vector2i(c,r);break
		if pick.x>=0:break
	if pick.x<0:fail("veekoguga ruutu ei leitud");finish();return
	h.selected=pick;h.game.explored[0]["%d:%d"%[pick.x,pick.y]]=true
	h.open_selected_tile()
	if not h.detail_mode:fail("detailvaade ei avanenud");finish();return
	var view: Node3D=h.detail_root
	var dry_count:=0
	for gx in range(-100,101,10):
		for gz in range(-90,91,10):
			if Terrain.dry_ground(view.heights,view.visual_heights,gx,gz):dry_count+=1
	print("RUUT ",pick," bioom ",view.tree_biome," kuivi proovipunkte ",dry_count,"/399 visual ",view.visual_heights.size())
	if OS.get_environment("FOH_DEBUG_MAP")!="":
		for gz in range(-90,91,10):
			var line:=""
			for gx in range(-100,101,10):
				var d:=Terrain.dry_ground(view.heights,view.visual_heights,gx,gz);var y: float=view.display_height(gx,gz)
				line+=("#" if d else ("~" if y<-0.45 else "-" if y<-0.2 else "."))
			print("KAART ",line)
	# leia kaamerale koht vee ääres (kalad) ja kuival maal (liblikad)
	var shore:=Vector3.ZERO;var found:=false
	for ring in range(4,90,4):
		for i in 24:
			var p:=Vector2.from_angle(TAU*i/24.0)*ring
			if Terrain.dry_ground(view.heights,view.visual_heights,p.x,p.y) and Terrain.dry_ground(view.heights,view.visual_heights,p.x+3,p.y) :
				var water:=0
				for j in 12:
					var q:=p+Vector2.from_angle(TAU*j/12.0)*20.0
					if not Terrain.dry_ground(view.heights,view.visual_heights,q.x,q.y) and view.display_height(q.x,q.y)<-0.2:water+=1
				if water>=2:shore=Vector3(p.x,0,p.y);found=true;break
		if found:break
	if not found:fail("kalda kohta ei leitud")
	h.camera_target=shore;h.zoom=30;h.update_camera()
	# suvepäev
	h.graphics_daylight="day";h.elapsed=4320.0*1+600.0;h.update_daylight()
	await steps(300)
	var life: Node3D=h.ambient_life
	var st: Dictionary=life.state
	print("SUVEPÄEV ",st," liblikaid ",life.butterflies.multimesh.visible_instance_count," linde ",life.birds.multimesh.visible_instance_count)
	if not (st.butterflies and st.birds and not st.fireflies):fail("suvepäeval peavad olema liblikad ja linnud, mitte jaaniussid")
	if life.butterflies.multimesh.visible_instance_count<8:fail("liblikaid liiga vähe (kuiva maad pole?)")
	for at: Vector3 in life.butterflies.get_meta("anchors",PackedVector3Array()):
		if not Terrain.dry_ground(view.heights,view.visual_heights,at.x,at.z):fail("liblika ankur vees: %s (kaamera %s)" % [at,view.to_local(h.camera_target)]);break
	# kalad: 30 s jooksul vähemalt üks hüpe, ainult vees
	var jumps:=0;var seen: Dictionary={};var fish_shot:=false
	for i in 300:
		h.update_ambient_life(0.1)
		for jump: Dictionary in life.fish:
			var key:=str(jump.at)
			if seen.has(key):continue
			seen[key]=true;jumps+=1
			var at: Vector3=jump.at
			if Terrain.dry_ground(view.heights,view.visual_heights,at.x,at.z):fail("kala hüppas kuival maal")
		if out!="" and not fish_shot and not life.fish.is_empty() and float(life.fish[0].age)>0.3:
			fish_shot=true
			var at: Vector3=life.fish[0].at
			await shot("Kala hüppab",at+Vector3(3.5,1.6,4.0),at+Vector3.UP*0.4,true)
		if i%10==0:await process_frame
	print("KALAHÜPPEID ",jumps)
	if found and jumps==0:fail("kalad ei hüpanud")
	if out!="":
		var b: Vector3=(life.butterflies.get_meta("anchors") as PackedVector3Array)[0]
		await shot("Liblikad",b+Vector3(2.6,1.7,3.0),b+Vector3.UP*0.6)
		var flock: Vector3=(life.birds.material_override as ShaderMaterial).get_shader_parameter("flock_center")
		await shot("Linnuparv",flock+Vector3(26,-6,26),flock)
	# suveöö
	h.graphics_daylight="night";h.update_daylight()
	await steps(40)
	st=life.state
	print("SUVEÖÖ ",st," jaaniusse ",life.fireflies.multimesh.visible_instance_count)
	if not st.fireflies or st.butterflies or st.birds:fail("suveööl peavad olema jaaniussid, mitte liblikad ega linnud")
	if out!="":
		var f: Vector3=(life.fireflies.get_meta("anchors") as PackedVector3Array)[0]
		await shot("Jaaniussid",f+Vector3(5,2.5,6),f+Vector3.UP*0.6)
	# Change the weather without unpausing. Heavy rain should close the
	# same summer wildlife window, even at the same hour on the same tile.
	OS.set_environment("FOH_RAIN","1")
	h.graphics_daylight="day"
	h.update_daylight()
	await steps(3)
	OS.unset_environment("FOH_RAIN")
	if life.state.butterflies or life.state.birds or life.state.fireflies:fail("sajus on putukaid või linnuparv")
	h.update_daylight()
	await steps(3)
	if not life.state.butterflies:fail("kuiv suvepäev ei taastunud")
	# talv: putukaid pole
	h.graphics_daylight="day";h.elapsed=4320.0*3+600.0;h.update_daylight()
	await steps(20)
	st=life.state
	print("TALV ",st)
	if st.butterflies or st.fireflies:fail("talvel on putukaid")
	finish()

func shot(title: String,eye: Vector3,target: Vector3,frozen:=false) -> void:
	h.camera.position=eye;h.camera.look_at(target,Vector3.UP)
	for i in 4:
		h.update_ambient_life(0.0 if frozen else 0.03)
		await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty():return
	img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS);shots.append(img);print("PILT ",title)

func finish() -> void:
	if out!="" and not shots.is_empty():
		var sheet:=Image.create(1600,450*ceili(shots.size()/2.0),false,Image.FORMAT_RGBA8)
		for i in shots.size():sheet.blit_rect(shots[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
		sheet.save_png(out.path_join("kaardi_elu.png"))
	print("AMBIENT_LIFE_OK" if problems==0 else "AMBIENT_LIFE_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)
