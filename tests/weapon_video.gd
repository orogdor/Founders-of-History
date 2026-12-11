extends SceneTree
## Relvaliigutuste video (Godot Movie Maker, ühtlane 30 kaadrit sekundis):
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/relvad.avi -s tests/weapon_video.gd -- [perekonnad] [sekundid]
## Iga relvatüüp: rida sõdureid, igaüks kordab oma liigutust (ootepoos, rünnakud 1-3, kaitsed 1-2,
## kaugrelvadel laadimine, pikkadel relvadel kandmine), lõpus relvade kogu ajastute kaupa.
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Moves=preload("res://scripts/combat_moves.gd")
const Humans=preload("res://scripts/human_factory.gd")
const ORDER:=["spear","javelin","pike","polearm","sword","axe","mace","sling","bow","crossbow","gun","lance"]
const SAMPLES:={
	"spear":["bronze_spearman","spear_bronze"],"javelin":["javelinman","javelin"],"pike":["pikeman","pike"],
	"polearm":["halberdier","halberd"],"sword":["infantry","gladius"],"axe":["bronze_axeman","axe_bronze"],
	"mace":["man_at_arms","mace_flanged"],"sling":["slinger","sling"],"bow":["iron_archer","bow_long"],
	"crossbow":["crossbowman","crossbow"],"gun":["musketeer","musket"],"lance":["knight","lance"],
}
const NAMES:={"spear":"Spear","javelin":"Javelin","pike":"Pike","polearm":"Halberd","sword":"Sword","axe":"Axe","mace":"Mace","sling":"Sling","bow":"Bow","crossbow":"Crossbow","gun":"Musket","lance":"Lance (mounted)"}
const WARRIOR_FILES:={"spearman":"spearman_v262","axeman":"axeman_v262","slinger":"slinger_v262","stone_guard":"axeman_v262"}
const FPS:=30.0
const PAUSE:=0.45
var seconds:=6.5
var families: Array=ORDER.duplicate()

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args()
	if a.size()>0 and a[0]!="all":families=Array(a[0].split(","))
	if a.size()>1:seconds=float(a[1])
	call_deferred("run")

func scene_for(kind: String) -> Dictionary:
	if WARRIOR_FILES.has(kind):return {"scene":load("res://assets/soldiers/split/%s.glb" % WARRIOR_FILES[kind]),"scale":1.66}
	var path:="res://assets/soldiers/split/%s.glb" % kind
	if not ResourceLoader.exists(path):
		path="res://assets/soldiers/split/%s.glb" % str(preload("res://data/economy.json").data.troops.get(kind,{}).get("visual",""))
	return {"scene":load(path),"scale":1.0}

func soldier(kind: String,weapon: String,parent: Node3D,seed: int) -> Node3D:
	var info:=scene_for(kind)
	var model: Node3D=(info.scene as PackedScene).instantiate();model.scale=Vector3.ONE*float(info.scale);parent.add_child(model)
	var melee: Array=Arsenal.LOADOUTS[kind].get("melee",[])
	Arsenal.arm(model,kind,melee.find(weapon) if weapon in melee else seed)
	if weapon==Arsenal.LOADOUTS[kind].get("ranged",""):Arsenal.show_mode(model,"ranged")
	if Humans.dress_soldier(model,kind,0,seed,float(info.scale)):Arsenal.attach_near(model,Humans.SOLDIER_DETAIL_DISTANCE)
	model.set_meta("soldier_anim","combat")
	return model

func spacing(family: String,kind: String) -> float:
	if family=="pike":return 3.4
	if family=="lance":return 4.0
	if family in ["spear","javelin","polearm","gun"]:return 2.8
	return 3.2 if Arsenal.LOADOUTS[kind].get("mounted",false) else 2.1

func run() -> void:
	var w:=Node3D.new();root.add_child(w)
	var cam:=Camera3D.new();cam.fov=30;w.add_child(cam);cam.current=true
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.75;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.95;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,32,0);sun.shadow_enabled=true;w.add_child(sun)
	var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(400,400);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.40,0.46,0.30);g.material_override=gm;w.add_child(g)
	var ui:=CanvasLayer.new();w.add_child(ui)
	var title:=Label.new();title.position=Vector2(28,18);title.add_theme_font_size_override("font_size",40)
	title.add_theme_color_override("font_outline_color",Color.BLACK);title.add_theme_constant_override("outline_size",10);ui.add_child(title)
	var sub:=Label.new();sub.position=Vector2(30,72);sub.add_theme_font_size_override("font_size",22)
	sub.add_theme_color_override("font_outline_color",Color.BLACK);sub.add_theme_constant_override("outline_size",7);ui.add_child(sub)
	for family in families:
		var kind: String=SAMPLES[family][0];var weapon: String=SAMPLES[family][1]
		var mounted: bool=Arsenal.LOADOUTS[kind].get("mounted",false)
		var poses: Array=[["ready",0,"Ready"],["attack",1,"Attack 1"],["attack",2,"Attack 2"],["attack",3,"Attack 3"],["guard",1,"Guard 1"],["guard",2,"Guard 2"]]
		if Moves.FAMILIES[family].has("reload"):poses.append(["reload",1,"Reload"])
		if Moves.CARRY.has(family):poses.append(["carry",0,"Carry"])
		var row:=Node3D.new();w.add_child(row)
		var actors: Array=[]
		var step:=spacing(family,kind)
		# pikad relvad: kaks rida (rünnakud ees, kaitsed jm taga), et sõdurid oleksid suuremad
		var rows:=2 if step*poses.size()>16.0 else 1
		var per_row:=int(ceil(poses.size()/float(rows)))
		for i in poses.size():
			var m:=soldier(kind,weapon,row,i*7+3)
			var r:=i/per_row;var c:=i%per_row;var count:=mini(per_row,poses.size()-r*per_row)
			m.position=Vector3((c-(count-1)*0.5)*step+(step*0.5 if r==1 else 0.0),0,2.2 if rows==2 and r==0 else -2.8 if rows==2 else 0.0);m.rotation.y=deg_to_rad(62)
			var tag:=Label3D.new();tag.text=poses[i][2];tag.font_size=64;tag.pixel_size=0.0045;tag.outline_size=14
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.position=m.position+Vector3(0,-0.05,1.0);tag.no_depth_test=true;row.add_child(tag)
			var name:=Moves.ready_clip(family) if poses[i][0]=="ready" else Moves.carry_clip(family) if poses[i][0]=="carry" else Moves.clip(family,poses[i][0],poses[i][1])
			var player: AnimationPlayer=m.get_meta("arsenal_player")
			player.play(name);player.speed_scale=0.0
			actors.append({"model":m,"player":player,"clip":name,"loop":poses[i][0] in ["ready","carry"],"action":poses[i][0],"number":poses[i][1],"length":player.get_animation(name).length})
		var wide:=step*float(per_row)
		var distance:=minf(wide*1.45,30.0)
		title.text="%s — %s" % [NAMES[family],Arsenal.WEAPONS[weapon].name]
		sub.text="%s · %s" % [["Stone Age","Bronze Age","Iron Age","Middle Ages","Early modern","Industrial"][int(Arsenal.WEAPONS[weapon].get("era",0))],kind.capitalize()]
		var frames:=int(seconds*FPS)
		for f in frames:
			var t:=f/FPS
			# aeglane sõit piki rida
			var drift:=lerpf(-0.06,0.06,float(f)/frames)*wide
			var height:=(2.4 if mounted else 1.75)+(1.6 if rows==2 else 0.0)
			cam.position=Vector3(drift,height,distance);cam.look_at(Vector3(drift*0.85,1.5 if mounted else 1.0,-0.3 if rows==2 else 0.0))
			for actor in actors:pose(actor,family,t)
			await process_frame
		row.queue_free();await process_frame
	await gallery(w,cam,title,sub)
	quit()

func pose(actor: Dictionary,family: String,t: float) -> void:
	var length: float=actor.length
	var local:=fmod(t,length) if actor.loop else minf(fmod(t,length+PAUSE),length)
	var player: AnimationPlayer=actor.player;var m: Node3D=actor.model
	player.seek(local,true)
	if family=="bow":
		var on:=false
		if actor.action=="attack":var wnd: Array=Moves.NOCK_WINDOWS[actor.number];on=local>=float(wnd[0]) and local<float(wnd[1])
		elif actor.action=="reload":on=local>0.6 and local<length-0.02
		Arsenal.hold(m,"nock",on)
	if family=="javelin" and actor.action=="attack" and Moves.THROW_RELEASE.has(actor.number):
		Arsenal.hold(m,"ranged",local<float(Moves.THROW_RELEASE[actor.number]) or local>=length-0.02)
	if Humans.is_dressed_soldier(m):Humans.follow_soldier(m,1.0/FPS)
	Arsenal.update_string(m)

## Relvade kogu ajastute kaupa, kaamera liigub aeglaselt üle.
func gallery(w: Node3D,cam: Camera3D,title: Label,sub: Label) -> void:
	var holder:=Node3D.new();w.add_child(holder)
	var back:=MeshInstance3D.new();var bp:=QuadMesh.new();bp.size=Vector2(40,20);back.mesh=bp;back.position=Vector3(0,0,-0.6)
	var bm:=StandardMaterial3D.new();bm.albedo_color=Color("3a3f45");back.material_override=bm;holder.add_child(back)
	var names:=["Stone Age","Bronze Age","Iron Age","Middle Ages","Early modern","Industrial"]
	var front:=DirectionalLight3D.new();front.rotation_degrees=Vector3(-25,-20,0);front.light_energy=1.1;holder.add_child(front)
	for era in 6:
		var list: Array=[]
		for id in Arsenal.WEAPONS:
			if int(Arsenal.WEAPONS[id].era)==era and not Arsenal.WEAPONS[id].get("item",false):list.append(id)
		var x0:=-6.6+(era%3)*4.6;var y0:=4.0-(era/3)*4.5
		var head:=Label3D.new();head.text=names[era];head.font_size=72;head.pixel_size=0.004;head.outline_size=12
		head.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;head.position=Vector3(x0,y0+0.05,0.1);holder.add_child(head)
		for i in list.size():
			var mesh:=Arsenal.weapon_mesh(list[i],true,1.0)
			var box:=mesh.get_aabb();var length:=maxf(box.size.x,maxf(box.size.y,box.size.z))
			var bowlike: bool=Arsenal.family(list[i])=="bow"
			var s:=0.42 if bowlike else 3.0/maxf(length,1.6)
			var mi:=MeshInstance3D.new();mi.mesh=mesh;holder.add_child(mi)
			mi.basis=Basis(Vector3(0,0,-1),Vector3(-1,0,0),Vector3(0,1,0)).scaled(Vector3.ONE*s)
			mi.position=Vector3(x0+1.7,y0-0.62-i*0.42,0)-mi.basis*box.get_center()
			var tag:=Label3D.new();tag.text=Arsenal.WEAPONS[list[i]].name+(" *" if Arsenal.WEAPONS[list[i]].get("new",false) else "")
			tag.font_size=48;tag.pixel_size=0.0052;tag.outline_size=10;tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			tag.position=Vector3(x0,y0-0.62-i*0.42+0.19,0.1);holder.add_child(tag)
	title.text="All weapons by era (* new)";sub.text=""
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.rotation=Vector3.ZERO
	var frames:=int(6.0*FPS)
	for f in frames:
		var u:=float(f)/frames;u=u*u*(3.0-2.0*u)
		cam.size=lerpf(10.0,9.7,u)
		cam.position=Vector3(lerpf(0.5,0.4,u),lerpf(0.3,0.25,u),10)
		await process_frame
	holder.queue_free()
