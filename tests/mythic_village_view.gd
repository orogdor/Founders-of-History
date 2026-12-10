extends SceneTree
## Orkide, goblinite ja trollide küla elu: laagrid rekvisiidiga ja elanikud oma tegevustes.
## godot --path . --resolution 1600x900 -s tests/mythic_village_view.gd -- <kaust> [mänguaeg]
## Ilma kaustata kontrollib ainult, et iga elanik saab tegevuse, sihtkoha ja olemasoleva klipi.
## FOH_NIGHT=1 teeb pildid öösel (lõkete valgus).
const Rules=preload("res://scripts/mythic_rules.gd")
const Habitats=preload("res://scripts/mythic_habitats.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const MythicWorld=preload("res://scripts/mythic_world.gd")
var out_dir:=""
class NightClock:
	extends Node
	func daylight_hour() -> float:return 22.5
func _initialize():
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")
func run():
	var w:=Node3D.new();root.add_child(w)
	if out_dir!="":
		var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
		e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.6;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.85;env.environment=e;w.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,35,0);sun.shadow_enabled=true;w.add_child(sun)
		var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(400,400);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.33,0.42,0.24);g.material_override=gm;w.add_child(g)
		if OS.get_environment("FOH_NIGHT")!="":
			sun.light_energy=0.06;sun.light_color=Color("8fa6d6");e.ambient_light_color=Color("1c2638");e.ambient_light_energy=0.35;e.background_mode=Environment.BG_COLOR;e.background_color=Color("0b1220")
			var clock:=NightClock.new();root.add_child(clock);current_scene=clock
	var mw:=MythicWorld.new()
	var problems:=0
	for t in ([240.0,900.0] if out_dir=="" else [float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size()>1 else 240.0]):
		var x:=-40.0
		for kind in ["orc","goblin","troll"]:
			var site:=Rules.new_site(kind,3,Vector2i(5,5),789,1);site.settled=kind=="orc";site.age=1 if kind=="orc" else 0
			var lair:=Habitats.build(site,true);lair.position=Vector3(x,0,0);w.add_child(lair)
			for home in lair.get_children():
				if home is Node3D and home.has_meta("ground_offset"):home.position.y=float(home.get_meta("ground_offset"))
			var acts:={}
			for i in site.members.size():
				var life:=Village.plan(site,i,t)
				var model:=mw.instantiate_creature(kind,int(site.members[i].variant))
				w.add_child(model)
				var p:Vector2=Vector2(x,0)+Vector2(life.goal);var f:Vector2=Vector2(x,0)+Vector2(life.face)
				model.position=Vector3(p.x,0,p.y);model.rotation.y=atan2(f.x-p.x,f.y-p.y)
				var player: AnimationPlayer=model.get_meta("player")
				if not player.has_animation(str(life.clip)):problems+=1;print("PUUDUB KLIPP ",kind," ",life.clip)
				mw.set_clip(model,str(life.clip),false,float(life.rate))
				acts[life.act]=int(acts.get(life.act,0))+1
			print("KÜLA ",kind," aeg ",t," (",Village.period(t),") ",acts)
			x+=40.0
	if out_dir!="":
		var cam:=Camera3D.new();cam.fov=42;w.add_child(cam)
		for f in 30:await process_frame
		var shots:=[[Vector3(-40,15,26),Vector3(-40,0,2)],[Vector3(0,9,18),Vector3(0,1,4)],[Vector3(40,12,22),Vector3(40,1,4)],[Vector3(-34,4,8),Vector3(-40,1,0)],[Vector3(4,3,10),Vector3(0,.8,5)],[Vector3(46,5,14),Vector3(40,2,5)]]
		for i in shots.size():
			cam.position=shots[i][0];cam.look_at(shots[i][1])
			for f in 3:await process_frame
			root.get_texture().get_image().save_png("%s/kyla_%d.png" % [out_dir,i]);print("PILT ",i)
	mw.free()
	print("MYTHIC_VILLAGE_OK" if problems==0 else "MYTHIC_VILLAGE_VIGU %d" % problems);quit()
