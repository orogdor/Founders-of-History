extends SceneTree
## Relvad ja võitlusliigutused.
##   godot --headless --path . -s tests/weapon_showcase.gd            (kontrollid ilma pildita)
##   godot --path . --resolution 1600x900 -s tests/weapon_showcase.gd -- <kaust> [perekonnad]
## Pildid: relvad_<perekond>.png (ootepoos, 3 rünnakut, 2 kaitset riietatud sõduriga) ja
## relvad_kogu.png (kõik relvad ajastute kaupa).
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Moves=preload("res://scripts/combat_moves.gd")
const Humans=preload("res://scripts/human_factory.gd")
## Perekond -> (väeliik, relv) proovipildiks.
const SAMPLES:={
	"spear":["bronze_spearman","spear_bronze"],"javelin":["javelinman","javelin"],"pike":["pikeman","pike"],
	"polearm":["halberdier","halberd"],"sword":["infantry","gladius"],"axe":["bronze_axeman","axe_bronze"],
	"mace":["man_at_arms","mace_flanged"],"sling":["slinger","sling"],"bow":["iron_archer","bow_long"],
	"crossbow":["crossbowman","crossbow"],"gun":["musketeer","musket"],"lance":["knight","lance"],
}
const WARRIOR_FILES:={"spearman":"spearman_v262","axeman":"axeman_v262","slinger":"slinger_v262","stone_guard":"axeman_v262"}
var out_dir:=""
var bad:=0

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func check(ok: bool,text: String) -> void:
	if not ok:bad+=1;print("VIGA ",text)

func scene_for(kind: String) -> Dictionary:
	if WARRIOR_FILES.has(kind):return {"scene":load("res://assets/soldiers/split/%s.glb" % WARRIOR_FILES[kind]),"scale":1.66}
	var path:="res://assets/soldiers/split/%s.glb" % kind
	if not ResourceLoader.exists(path):
		var visual: String=preload("res://data/economy.json").data.troops.get(kind,{}).get("visual","")
		path="res://assets/soldiers/split/%s.glb" % visual
	return {"scene":load(path),"scale":1.0}

func soldier(kind: String,weapon: String,parent: Node3D,seed: int) -> Node3D:
	var info:=scene_for(kind)
	var model: Node3D=(info.scene as PackedScene).instantiate();model.scale=Vector3.ONE*float(info.scale);parent.add_child(model)
	var tri_before:=triangles(model)
	var seed_for:=seed
	var melee: Array=Arsenal.LOADOUTS[kind].get("melee",[])
	if weapon in melee:seed_for=melee.find(weapon)
	check(Arsenal.arm(model,kind,seed_for),kind+": relvastamine")
	if weapon==Arsenal.LOADOUTS[kind].get("ranged",""):Arsenal.show_mode(model,"ranged")
	check(Arsenal.current(model)==weapon,kind+": relv "+weapon+" (on "+Arsenal.current(model)+")")
	var hidden_nodes:=0
	for name in Arsenal.OLD_WEAPON_NODES:
		for node in model.find_children(name,"MeshInstance3D",true,false):
			if not (node as MeshInstance3D).visible:hidden_nodes+=1
	# kiviaja lingumehel pole eraldi varustusvõrku (ling on kaugkeha osa, lähedal inimene katab)
	if model.find_child("SoldierGear",true,false)!=null:check(triangles(model)<tri_before or hidden_nodes>0,kind+": vana relv eemaldati")
	if Humans.dress_soldier(model,kind,0,seed,float(info.scale)) and OS.get_environment("FOH_SKINNED_NEAR")=="":
		Arsenal.attach_near(model,Humans.SOLDIER_DETAIL_DISTANCE)
	return model

func triangles(model: Node) -> int:
	var n:=0
	for node in model.find_children("SoldierGear","MeshInstance3D",true,false):
		var mesh: Mesh=(node as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arrays: Array=mesh.surface_get_arrays(s)
			n+=(arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arrays[Mesh.ARRAY_INDEX]!=null else 0
	return n

func peak(family: String,action: String,number: int) -> float:
	if action=="carry":return 0.3
	if action=="cheer":return Moves.CHEER_LENGTH*0.5
	if action.begins_with("hold_"):return 0.2
	if action=="tired":return Moves.TIRED_LENGTH*0.45
	if action=="waver":return 0.55
	var keys: Array=Moves.FAMILIES[family][action][number-1]
	if action=="carry":return 0.3
	if action=="reload":return float(keys[1][0])
	return float(keys[mini(1,keys.size()-1)][0]) if action=="attack" else float(keys[0][0])+0.08

func run() -> void:
	var w:=Node3D.new();root.add_child(w)
	var cam:=Camera3D.new();cam.fov=30;w.add_child(cam);cam.current=true
	var rendering:=out_dir!=""
	if rendering:
		var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
		e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.75;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.95;env.environment=e;w.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,32,0);sun.shadow_enabled=true;w.add_child(sun)
		var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(400,400);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.40,0.46,0.30);g.material_override=gm;w.add_child(g)
	# kontroll: igal perekonnal 3 rünnakut ja 2 kaitset ning kõik relvad ehituvad
	for family in Moves.FAMILIES:
		check(Moves.FAMILIES[family].attack.size()>=3 and Moves.FAMILIES[family].guard.size()>=2,family+": 3 rünnakut ja 2 kaitset")
	for id in Arsenal.WEAPONS:
		var mesh:=Arsenal.weapon_mesh(id,true,1.0)
		check(mesh.get_surface_count()>0,id+": võrk")
		check(Moves.FAMILIES.has(Arsenal.family(id)),id+": liigutused olemas")
	for kind in Arsenal.LOADOUTS:
		var kit: Dictionary=Arsenal.LOADOUTS[kind]
		for id in kit.get("melee",[])+[kit.get("ranged","")]:
			if id!="":check(Arsenal.WEAPONS.has(id),kind+": tundmatu relv "+str(id))
	var args:=OS.get_cmdline_user_args()
	var only: Array=args[1].split(",") if args.size()>1 else []
	var samples:=SAMPLES.duplicate(true)
	if args.size()>2:
		for pair in args[2].split(","):   # nt spear=spearman:spear_flint
			var parts:=pair.split("=");var what:=parts[1].split(":")
			samples[parts[0]]=[what[0],what[1]]
	var ui:=CanvasLayer.new();w.add_child(ui)
	var label:=Label.new();label.position=Vector2(24,16);label.add_theme_font_size_override("font_size",34)
	label.add_theme_color_override("font_outline_color",Color.BLACK);label.add_theme_constant_override("outline_size",9);ui.add_child(label)
	for family in samples:
		if not only.is_empty() and not family in only:continue
		var kind: String=samples[family][0];var weapon: String=samples[family][1]
		var row:=Node3D.new();w.add_child(row)
		var poses:=[["",0,"ready"],["attack",1,"attack 1"],["attack",2,"attack 2"],["attack",3,"attack 3"],["guard",1,"guard 1"],["guard",2,"guard 2"]]
		if Moves.FAMILIES[family].has("reload"):poses.append(["reload",1,"reload"])
		if Moves.CARRY.has(family):poses.append(["carry",0,"carry"])
		if OS.get_environment("FOH_WAR_POSES")!="":
			# rivi hoiakud ja võidurõõm (sõjapidamise pildid)
			poses=[["",0,"ready"]]
			for hold in Moves.HOLDS.get(family,{}):poses.append(["hold_"+hold,0,hold])
			poses.append(["cheer",0,"cheer"])
		if OS.get_environment("FOH_MOOD_POSES")!="":
			# sõdurite meeleolu: valvel, väsinud, kõikuv moraal (pilk üle õla)
			poses=[["",0,"ready"],["tired",0,"tired"],["waver",0,"waver"]]
		var models: Array=[]
		for i in poses.size():
			var m:=soldier(kind,weapon,row,i*7+3)
			m.position=Vector3((i-(poses.size()-1)*0.5)*spacing(family,kind),0,0)
			m.rotation.y=deg_to_rad(62)   # küljelt, et relva suund paistaks
			models.append(m)
		await process_frame
		for i in poses.size():
			var m: Node3D=models[i];var player: AnimationPlayer=m.get_meta("arsenal_player")
			var name:=Moves.clip(family,"attack",1) if poses[i][0]=="" else Moves.carry_clip(family) if poses[i][0]=="carry" else Moves.cheer_clip(family) if poses[i][0]=="cheer" else Moves.tired_clip(family) if poses[i][0]=="tired" else Moves.waver_clip(family) if poses[i][0]=="waver" else Moves.hold_clip(family,str(poses[i][0]).trim_prefix("hold_")) if str(poses[i][0]).begins_with("hold_") else Moves.clip(family,poses[i][0],poses[i][1])
			check(player.has_animation(name),family+": klipp "+name)
			check(player.has_animation(Moves.ready_clip(family)),family+": valveloleku klipp")
			if not player.has_animation(name):continue
			var at:=0.0 if poses[i][0]=="" else peak(family,poses[i][0],poses[i][1])
			player.play(name);player.seek(at,true);player.pause()
			if family=="bow" and poses[i][0]=="attack":
				var window: Array=Moves.NOCK_WINDOWS[poses[i][1]];Arsenal.hold(m,"nock",at>=float(window[0]) and at<float(window[1]))
			if Humans.is_dressed_soldier(m):Humans.follow_soldier(m,0.0)
		await process_frame
		for m in models:Arsenal.update_string(m)
		if rendering:
			var mounted: bool=Arsenal.LOADOUTS[kind].get("mounted",false)
			var wide:=spacing(family,kind)*6.0
			# alla 40 m (lähivaate inimene ja relv); kaugemal näidatakse sõduri lihtsat kaugkeha
			cam.position=Vector3(0,2.4 if mounted else 1.7,minf(wide*1.5,34.0));cam.look_at(Vector3(0,1.5 if mounted else 1.0,0))
			label.text="%s — %s (%s): ready · attack 1-3 · guard 1-2%s%s" % [family,Arsenal.WEAPONS[weapon].name,kind," · reload" if Moves.FAMILIES[family].has("reload") else ""," · carry" if Moves.CARRY.has(family) else ""]
			await process_frame;await process_frame;await process_frame
			var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGB8)
			img.save_png("%s/relvad_%s.png" % [out_dir,family]);print("PILT ",family)
		row.queue_free();await process_frame
	if rendering and (only.is_empty() or "kogu" in only):await gallery(w,cam,label)
	print("WEAPON_SHOWCASE checks failures=",bad)
	if bad==0:print("WEAPON_SHOWCASE_OK")
	quit(1 if bad>0 else 0)

func spacing(family: String,kind: String) -> float:
	if family in ["pike","lance"]:return 4.6
	if family in ["spear","javelin","polearm","gun"]:return 2.9
	return 3.2 if Arsenal.LOADOUTS[kind].get("mounted",false) else 2.1

## Kõik relvad ajastute kaupa (ridades), ots üleval.
func gallery(w: Node3D,cam: Camera3D,label: Label) -> void:
	var holder:=Node3D.new();w.add_child(holder)
	var back:=MeshInstance3D.new();var bp:=QuadMesh.new();bp.size=Vector2(40,20);back.mesh=bp;back.position=Vector3(0,0,-0.6)
	var bm:=StandardMaterial3D.new();bm.albedo_color=Color("3a3f45");back.material_override=bm;holder.add_child(back)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-25,-20,0);light.light_energy=1.1;holder.add_child(light)
	var names:=["Stone Age","Bronze Age","Iron Age","Middle Ages","Early modern","Industrial"]
	var ui:=CanvasLayer.new();holder.add_child(ui)
	for era in 6:
		var list: Array=[]
		for id in Arsenal.WEAPONS:
			if int(Arsenal.WEAPONS[id].era)==era and not Arsenal.WEAPONS[id].get("item",false):list.append(id)
		var col:=era%3;var row:=era/3
		var x0:=-5.4+col*3.75;var y0:=2.85-row*3.2
		var title:=Label.new();title.text=names[era];title.add_theme_font_size_override("font_size",26)
		title.add_theme_color_override("font_outline_color",Color.BLACK);title.add_theme_constant_override("outline_size",7)
		title.position=Vector2(110+col*500,70+row*400);ui.add_child(title)
		for i in list.size():
			var mesh:=Arsenal.weapon_mesh(list[i],true,1.0)
			var box:=mesh.get_aabb();var length:=maxf(box.size.x,maxf(box.size.y,box.size.z))
			var mi:=MeshInstance3D.new();mi.mesh=mesh;holder.add_child(mi)
			var bowlike: bool=Arsenal.family(list[i])=="bow"
			var s:=(0.42 if bowlike else 2.9/maxf(length,1.6))
			# külgvaade: ots paremale, relva "üles" (kirve tera, vibu õlad) ekraanil üles
			mi.basis=Basis(Vector3(0,0,-1),Vector3(-1,0,0),Vector3(0,1,0)).scaled(Vector3.ONE*s)
			var centre:=box.get_center()
			mi.position=Vector3(x0+1.5,y0-0.42-i*0.36,0)-mi.basis*centre
			var tag:=Label.new();tag.text=Arsenal.WEAPONS[list[i]].name+(" *" if Arsenal.WEAPONS[list[i]].get("new",false) else "")
			tag.add_theme_font_size_override("font_size",15);tag.add_theme_color_override("font_outline_color",Color.BLACK);tag.add_theme_constant_override("outline_size",5)
			tag.position=Vector2(110+col*500,138+row*378.9+i*42.6);ui.add_child(tag)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=7.6
	cam.position=Vector3(0,0.0,10);cam.rotation=Vector3.ZERO
	label.text="Weapons by era (* new in this update)"
	await process_frame;await process_frame;await process_frame
	var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGB8)
	img.save_png("%s/relvad_kogu.png" % out_dir);print("PILT kogu")
	holder.queue_free()
