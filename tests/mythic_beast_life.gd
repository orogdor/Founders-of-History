extends SceneTree
## Koletiste elu pesa ümber (scripts/mythic_beast_life.gd).
## godot --headless --path . -s tests/mythic_beast_life.gd            (kontroll)
## godot --path . --resolution 1600x900 -s tests/mythic_beast_life.gd -- <kaust>   (pildid)
## Kontrollib kahe mängupäeva jooksul iga liigi kohta: liikumine on pidev (ei hüppa), kasutatud
## klipid on mudelil olemas, jahid lõpevad vahel saagiga ja vahel ebaõnnestuvad, hundid alustavad
## jahti ainult öösel ning kinnine maastik (vesi) suunab jahi mujale.
const MythicWorld=preload("res://scripts/mythic_world.gd")
const BeastLife=preload("res://scripts/mythic_beast_life.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const HabitatFauna=preload("res://scripts/habitat_fauna.gd")
const STEP:=0.25
const MAX_JUMP:=4.5          # m sammu kohta (18 m/s): kiireim on draakoni ja grifooni lend
var out_dir:=""
var problems:=0

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

func site_for(kind: String) -> Dictionary:
	var members: Array=[]
	for i in mini(int(Catalog.entry(kind).count),8):members.append({"variant":i,"hp":100.0})
	return {"id":7,"kind":kind,"x":0.0,"z":0.0,"members":members,"phase":"idle"}

func run() -> void:
	var anywhere:=func(_p: Vector2)->bool:return true
	var east_only:=func(p: Vector2)->bool:return p.x>-1.0   # lääs on vesi
	var mw:=MythicWorld.new()
	for kind: String in BeastLife.KINDS:
		var site:=site_for(kind)
		var clips: Dictionary={};var worst:=0.0;var caught:=0;var escaped:=0;var day_hunts:=0
		for member in site.members.size():
			var last: Variant=null;var prey_was:=false;var prey_last:=Vector2.ZERO;var hunter_last:=Vector2.ZERO
			var t:=0.0
			while t<2880.0:
				var life:=BeastLife.plan(site,member,t,anywhere)
				clips[str(life.clip)]=true
				var at: Vector2=life.at
				if last!=null:worst=maxf(worst,(last as Vector2).distance_to(at))
				last=at
				if kind=="wolf" and member==0 and str(life.clip)=="run" and life.has("prey"):
					var h:=BeastLife.hour(t)
					if h>=7.0 and h<17.0:day_hunts+=1
				var prey_any: Variant=life.get("prey",{})
				var prey: Dictionary=(prey_any[0] if not (prey_any as Array).is_empty() else {}) if prey_any is Array else prey_any
				var visible: bool=bool(prey.get("visible",false))
				if prey_was and not visible:
					if prey_last.distance_to(hunter_last)<3.0:caught+=1
					else:escaped+=1
				prey_was=visible
				if visible:prey_last=prey.at;hunter_last=at
				t+=STEP
		print("%s: klipid %s, suurim samm %.2f m, saak %d, pääses %d" % [kind,clips.keys(),worst,caught,escaped])
		if worst>MAX_JUMP:fail("%s hüppab %.1f m ühe sammuga" % [kind,worst])
		if kind in ["wolf","griffin","harpy","bog_beast","dragon"] and caught==0:fail(kind+" ei saanud kahe päevaga ühtegi saaki")
		if kind in ["wolf","bog_beast","griffin","harpy","dragon"] and escaped==0:fail(kind+": saak ei pääsenud kordagi (jaht ei tohi alati õnnestuda)")
		if day_hunts>0:fail("hundid alustasid jahti päeval")
		var model:=mw.instantiate_creature(kind,0)
		var player: AnimationPlayer=model.get_meta("player")
		for clip in clips:
			if not player.has_animation(clip):fail("%s: klipp %s puudub" % [kind,clip])
		model.free()
	# vesi läänes: hundi jahitee peab jääma kuivale maale
	var wolf:=site_for("wolf");var wet:=0
	var t2:=0.0
	while t2<1440.0:
		var life:=BeastLife.plan(wolf,0,t2,east_only)
		if not east_only.call(life.at):wet+=1
		t2+=1.0
	if wet>0:fail("hunt läks %d korral vette" % wet)
	if out_dir!="":await render(mw)
	print("MYTHIC_BEAST_LIFE_OK" if problems==0 else "MYTHIC_BEAST_LIFE_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)

## Esimene hetk, mil liigu esimese isendi plaan vastab tingimusele.
func find_time(site: Dictionary,test: Callable,from:=0.0) -> float:
	var anywhere:=func(_p: Vector2)->bool:return true
	var t:=from
	while t<2880.0:
		if test.call(BeastLife.plan(site,0,t,anywhere),t):return t
		t+=0.5
	return -1.0

func render(mw: Node) -> void:
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.7;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.9;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,30,0);sun.shadow_enabled=true;w.add_child(sun)
	var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(600,600);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.36,0.45,0.27);g.material_override=gm;w.add_child(g)
	var cam:=Camera3D.new();cam.fov=40;w.add_child(cam)
	var ui:=CanvasLayer.new();w.add_child(ui);var label:=Label.new();label.position=Vector2(24,16);label.add_theme_font_size_override("font_size",34)
	label.add_theme_color_override("font_outline_color",Color.BLACK);label.add_theme_constant_override("outline_size",10);ui.add_child(label)
	var wolf:=site_for("wolf");var griffin:=site_for("griffin");var dragon:=site_for("dragon");var unicorn:=site_for("unicorn");var bog:=site_for("bog_beast")
	var scenes:=[
		["Hundid hiilivad jahile",wolf,func(l,_t):return str(l.clip)=="walk" and float(l.get("rate",1))<0.5 and l.has("prey")],
		["Ajujaht: jänes põgeneb",wolf,func(l,_t):return str(l.clip)=="run" and l.has("prey") and bool(l.prey.visible) and (l.at as Vector2).distance_to(l.prey.at)<6.0],
		["Kari sööb saaki",wolf,func(l,_t):return str(l.clip)=="feed"],
		["Ulg koopa ees",wolf,func(l,_t):return str(l.clip)=="howl"],
		["Päeval: vahimees ja puhkajad",wolf,func(l,t):return BeastLife.hour(t)>11.0 and BeastLife.hour(t)<14.0 and str(l.clip)=="rest"],
		["Grifoon sukeldub jänesele",griffin,func(l,_t):return str(l.clip)=="dive" and float(l.alt)<9.0],
		["Draakon möirgab aarde juures",dragon,func(l,_t):return str(l.clip)=="breath"],
		["Draakon sukeldub kitsekarjale",dragon,func(l,_t):return str(l.clip)=="dive" and float(l.alt)<6.0],
		["Draakon kannab saaki aarde juurde",dragon,func(l,_t):return str(l.clip)=="fly" and l.has("prey") and l.prey is Array and str(l.prey[0].state)=="carried" and float(l.alt)>6.0],
		["Draakon sööb aarde juures",dragon,func(l,_t):return str(l.clip)=="feed"],
		["Sookoll sööstab joogile tulnud jänesele",bog,func(l,_t):return str(l.clip)=="run" and l.has("prey") and bool(l.prey.visible)],
		["Ükssarvikud rohul",unicorn,func(l,t):return str(l.clip)=="forage" and BeastLife.hour(t)>9.0],
	]
	var tiles: Array=[]
	var anywhere:=func(_p: Vector2)->bool:return true
	var only:=OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size()>1 else ""   # nt "Draakon"
	for scene in scenes:
		if only!="" and not only in str(scene[0]):continue
		var site: Dictionary=scene[1]
		var t:=find_time(site,scene[2])
		if t<0.0:fail("ei leidnud hetke: "+str(scene[0]));continue
		var nodes: Array=[]
		var lo:=Vector3(INF,INF,INF);var hi:=-lo
		var hare_at: Variant=null
		var leader_node: Node3D=null
		for member in site.members.size():
			var life:=BeastLife.plan(site,member,t,anywhere)
			var model: Node3D=mw.instantiate_creature(str(site.kind),member)
			w.add_child(model);nodes.append(model)
			var at: Vector2=life.at;var alt:=float(life.get("alt",0.0))
			model.position=Vector3(at.x,alt,at.y)
			var look: Vector2=life.dir
			if look!=Vector2.ZERO:model.rotation.y=atan2(look.x,look.y)
			mw.set_clip(model,str(life.clip),false)
			var player: AnimationPlayer=model.get_meta("player")
			if player.has_animation(str(life.clip)):
				player.play(str(life.clip),0.0);player.seek(player.get_animation(str(life.clip)).length*(0.45+0.1*member),true);player.speed_scale=0.0
			if str(life.clip)=="breath":
				var flame=model.get_node_or_null("DragonBreath")
				if flame:flame.emitting=true;player.seek(player.get_animation("breath").length*0.5,true)
			# lendajate ja üksikkütide puhul kaadris ainult jahtija ja saak, karjal kogu kari
			if member==0 or str(site.kind) in ["wolf","unicorn"]:
				lo=lo.min(model.position);hi=hi.max(model.position+Vector3.UP*float(Catalog.entry(str(site.kind)).height))
			if member==0 and life.has("prey"):hare_at=life.prey if life.prey is Array else [life.prey]
			if member==0:leader_node=model
		if hare_at!=null:
			for entry: Dictionary in hare_at:
				if not bool(entry.visible):continue
				var goat:=str(entry.get("kind","hare"))=="goat"
				var animal: Node3D=preload("res://assets/livestock/goat.glb").instantiate() if goat else HabitatFauna.hare(3)
				w.add_child(animal);nodes.append(animal)
				var p: Vector2=entry.at;animal.position=Vector3(p.x,0,p.y)
				var state:=str(entry.get("state","graze"))
				if state=="carried":animal.position=leader_node.position-Vector3(0,1.7 if goat else 0.55,0);animal.rotation.y=leader_node.rotation.y
				elif state=="carcass":animal.rotation.z=PI*0.5;animal.position.y=0.35 if goat else 0.15
				var look: Vector2=entry.get("dir",Vector2.ZERO)
				if look!=Vector2.ZERO and state!="carried":animal.rotation.y=atan2(look.x,look.y)
				if goat:preload("res://scripts/animal_motion.gd").pose(animal,"run" if state in ["run","carried"] else "graze",1.3,0.0,true)
				else:HabitatFauna.pose(animal,1.3,1.0 if state=="run" else 0.1)
				if leader_node==null or animal.position.distance_to(leader_node.position)<20.0:lo=lo.min(animal.position);hi=hi.max(animal.position)
		var center:=(lo+hi)*0.5;var span:=maxf(maxf(6.0,(hi-lo).length()),float(Catalog.entry(str(site.kind)).height)*2.6)
		cam.position=center+Vector3(0.55,0.5,1.0).normalized()*span*1.25;cam.look_at(center,Vector3.UP)
		label.text=str(scene[0])
		for f in 12:await process_frame
		var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8);img.resize(800,450,Image.INTERPOLATE_LANCZOS);tiles.append(img)
		print("PILT ",scene[0]," aeg ",t)
		for n in nodes:n.queue_free()
		await process_frame
	var sheet:=Image.create(1600,450*ceili(tiles.size()/2.0),false,Image.FORMAT_RGBA8)
	for i in tiles.size():sheet.blit_rect(tiles[i],Rect2i(0,0,800,450),Vector2i((i%2)*800,(i/2)*450))
	sheet.save_png(out_dir+"/koletised.png")
