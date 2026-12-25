extends SceneTree
## Orkide, goblinite ja trollide liikumise ja pilgu loomulikkus (scripts/mythic_villager_motion.gd).
## godot --headless --path . -s tests/mythic_villager_motion.gd
## Kontrollib: igaühel oma tempo; paigalt kiirendamine ja sihtkoha ees pidurdamine; kaks vastastikku
## kõndijat ei lähe teineteisest läbi; kohale jõudes seisatatakse ja istumast tõustakse viivitusega;
## lõkke ääres vaatavad kuulajad rääkijat ja rääkija kuulajaid; kõndija heidab pilgu möödujale;
## ork pöörab pead õiges suunas (pärast animatsiooni).
const VillagerMotion=preload("res://scripts/mythic_villager_motion.gd")
const MythicWorld=preload("res://scripts/mythic_world.gd")
var problems:=0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,text: String) -> void:
	if not ok:problems+=1;print("PROBLEEM ",text)

func run() -> void:
	# tempo
	var paces: Array=[]
	for m in 8:paces.append(VillagerMotion.pace(7,m))
	print("TEMPOD ",paces.map(func(v):return snappedf(v,0.01)))
	check(paces.min()>=0.88 and paces.max()<=1.12,"tempo väljaspool ±12 %")
	check(paces.max()-paces.min()>0.08,"tempod liiga ühesugused")
	# kiirendus ja pidurdus
	var walker:=Node3D.new();root.add_child(walker)
	var here:=Vector2.ZERO;var goal:=Vector2(10,0);var speeds: Array=[]
	for i in 360:
		here=VillagerMotion.move(walker,here,goal,goal,1.5,1.0/30.0,[])
		speeds.append(float(walker.get_meta("walk_speed")))
	print("KIIRUS 0,1 s %.2f · 1 s %.2f · lõpus %.2f m/s, asukoht %.2f" % [speeds[2],speeds[29],speeds[-1],here.x])
	check(speeds[2]<0.4,"ei kiirenda paigalt (hüppab kohe täiskiirusele)")
	check(absf(speeds[29]-1.5)<0.05,"ei jõua sekundiga täiskiiruseni")
	check(here.distance_to(goal)<0.45 and speeds[-1]<0.6,"ei pidurda sihtkoha ees")
	# kaks vastastikku kõndijat
	var a:=Node3D.new();var b:=Node3D.new();root.add_child(a);root.add_child(b)
	var pa:=Vector2(-6,0.1);var pb:=Vector2(6,-0.1);var closest:=99.0
	for i in 300:
		var na:=VillagerMotion.move(a,pa,Vector2(6,0.1),Vector2(6,0.1),1.4,1.0/30.0,[pb])
		var nb:=VillagerMotion.move(b,pb,Vector2(-6,-0.1),Vector2(-6,-0.1),1.4,1.0/30.0,[pa])
		pa=na;pb=nb;closest=minf(closest,pa.distance_to(pb))
	print("VASTASTIKKU lähim vahe %.2f m" % closest)
	check(closest>0.6,"kõndijad lähevad teineteisest läbi")
	# seisatamine ja tõusmine
	var v:=Node3D.new();root.add_child(v)
	check(VillagerMotion.pause_state(v,true,"carry",10.0,2)=="","kõndimine peab algama kohe (pole istunud)")
	var settle:=VillagerMotion.pause_state(v,false,"chop",11.0,2)
	check(settle=="settle","kohale jõudes ei seisata")
	check(VillagerMotion.pause_state(v,false,"chop",13.5,2)=="","seisatamine ei lõpe")
	VillagerMotion.pause_state(v,false,"sit",20.0,2);VillagerMotion.pause_state(v,false,"sit",30.0,2)
	check(VillagerMotion.pause_state(v,true,"carry",31.0,2)=="rise","istumast ei tõusta enne minekut")
	check(VillagerMotion.pause_state(v,true,"carry",31.8,2)=="","tõusmine ei lõpe")
	# pilk lõkke ääres
	var circle:=[{"member":0,"head":Vector3(0,1.8,2)},{"member":1,"head":Vector3(2,1.8,0)},{"member":2,"head":Vector3(-2,1.8,0)}]
	var speakers: Dictionary={}
	for t in range(0,60,3):
		var now:=float(t)
		var speaker:=-1
		for m in 3:
			var look: Variant=VillagerMotion.look_target(m,"sit","",false,now,7,circle[m].head-Vector3.UP*1.8,0.0,1.8,circle,{})
			check(look is Vector3,"istuja ei vaata kedagi")
			if look is Vector3 and (look as Vector3).distance_to(circle[m].head)<0.01:check(false,"istuja vaatab iseennast")
		# kuulajad vaatavad sama inimest (rääkijat)
		var l1: Vector3=VillagerMotion.look_target(1,"sit","",false,now,7,Vector3(2,0,0),0.0,1.8,circle,{})
		var l2: Vector3=VillagerMotion.look_target(2,"sit","",false,now,7,Vector3(-2,0,0),0.0,1.8,circle,{})
		for c in circle:
			if c.head.distance_to(l1)<0.01 or c.head.distance_to(l2)<0.01:speaker=int(c.member)
		speakers[speaker]=true
	print("RÄÄKIJAD minuti jooksul ",speakers.keys())
	check(speakers.size()>=2,"rääkija ei vahetu")
	# kõndija pilk möödujale
	var glanced:=false
	for t in 40:
		var look: Variant=VillagerMotion.look_target(0,"carry","",true,t*0.25,7,Vector3.ZERO,0.0,1.8,[],{1:Vector3(1.5,1.8,1.0),0:Vector3(0,1.8,0)})
		if look is Vector3:glanced=true
	check(glanced,"kõndija ei heida pilku möödujale")
	# ork pöörab pead
	var mw:=MythicWorld.new()
	var orc: Node3D=mw.instantiate_creature("orc",0);root.add_child(orc)
	var player: AnimationPlayer=orc.get_meta("player")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skeleton: Skeleton3D=orc.find_child("Skeleton3D",true,false)
	var head:=preload("res://scripts/folk.gd").bone(skeleton,"head")
	player.advance(0.1)
	var before:=(skeleton.global_transform.basis*skeleton.get_bone_global_pose(head).basis).orthonormalized()
	for i in 40:
		player.advance(1.0/30.0)
		VillagerMotion.turn_head(orc,orc.global_position+Vector3(4,2.0,2),2.0,1.0/30.0)   # vasakul ees (+X)
	var after:=(skeleton.global_transform.basis*skeleton.get_bone_global_pose(head).basis).orthonormalized()
	var turned:=(after*before.inverse())*Vector3.BACK
	print("ORGI PEA pööre ette-suuna järgi ",turned.snapped(Vector3.ONE*0.01)," kaela nurk %.2f rad" % float(orc.get_meta("head_yaw")))
	check(turned.x>0.25,"ork ei pööra pead vaatesihi poole")
	check(float(orc.get_meta("head_yaw"))<=VillagerMotion.HEAD_LIMIT+0.001,"pea pöörab üle piiri")
	mw.free()
	print("MYTHIC_VILLAGER_MOTION_OK" if problems==0 else "MYTHIC_VILLAGER_MOTION_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)
