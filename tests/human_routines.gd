extends SceneTree
## Inimeste käitumiskiht (scripts/human_motion.gd + Clips.ROUTINES): töörütmid, üleminekud,
## kiiruse järgi kõnnak, sujuv pööramine ja see, et sama töö tegijad ei liigu ühes taktis.
## Peata: godot --headless --path . -s tests/human_routines.gd
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Clips=preload("res://scripts/human_clips.gd")
const Rig=preload("res://scripts/human_rig.gd")
const FPS:=30.0
var bad: Array=[]

func _initialize() -> void:
	call_deferred("run")

func person(world: Node3D,body: String,seed: int) -> Node3D:
	var p:=Humans.create(body,0,"",seed);p.scale=Vector3.ONE*1.66;world.add_child(p)
	assert(p.has_meta("human_player"),"inimesel peab olema liigutusteek")
	return p

## Jooksutab tegevust `seconds` sekundit ja tagastab klipid ajalises järjekorras [[klipp, kestus], ...].
func run_action(p: Node3D,m: HumanMotion,action: String,seconds: float,start:=0.0,moving:=false,speed:=0.0) -> Array:
	var used: Array=[]
	for f in int(seconds*FPS):
		var t:=start+f/FPS
		m.apply(p,t,moving,action,1.0,speed/FPS if moving else -1.0)
		if used.is_empty() or used[-1][0]!=m.current_clip:used.append([m.current_clip,0.0])
		used[-1][1]+=1.0/FPS
	return used

func check(ok: bool,text: String) -> void:
	if not ok:bad.append(text)

func run() -> void:
	var world:=Node3D.new();root.add_child(world)
	var cam:=Camera3D.new();world.add_child(cam);cam.position=Vector3(0,2,6)
	# 1. Töörütmid: iga tegevus kasutab mitut klippi ja ainult olemasolevaid.
	var summary: Array=[]
	for action in Clips.ROUTINES:
		if action=="carry":continue
		var p:=person(world,"man",500+summary.size());var m:=Motion.new()
		var player: AnimationPlayer=p.get_meta("human_player")
		var used:=run_action(p,m,action,75.0,10.0)
		var names: Dictionary={}
		for u in used:
			names[u[0]]=true
			check(player.has_animation(u[0]),"%s: klippi %s pole" % [action,u[0]])
		var wanted: Dictionary={}
		for step in Clips.ROUTINES[action]:
			var c:=str(step[0]) if str(step[0])!="" else "idle"
			if player.has_animation(c):wanted[c]=true
		check(names.size()>=mini(2,wanted.size()),"%s: töörütm ei vaheldu (%s)" % [action,names.keys()])
		# liiga lühikesed vilksatused näevad välja nagu tõmblus
		for i in range(1,used.size()-1):
			check(float(used[i][1])>=0.2,"%s: klipp %s kestis ainult %.2f s" % [action,used[i][0],used[i][1]])
		summary.append("%s=%d" % [action,names.size()])
		p.free()
	print("TÖÖRÜTMID ",", ".join(summary))
	# 2. Kaks sama töö tegijat ei ole ühes taktis.
	var a:=person(world,"man",11);var b:=person(world,"woman",12)
	var ma:=Motion.new();var mb:=Motion.new();mb.phase=0.4
	var same:=0;var frames:=0
	for f in int(40*FPS):
		var t:=5.0+f/FPS
		ma.apply(a,t,false,"chop");mb.apply(b,t,false,"chop")
		var pa: AnimationPlayer=a.get_meta("human_player");var pb: AnimationPlayer=b.get_meta("human_player")
		frames+=1
		if ma.current_clip==mb.current_clip and absf(pa.current_animation_position-pb.current_animation_position)<0.05:same+=1
	check(same<frames*0.25,"kaks raiujat liiguvad ühes taktis (%d/%d kaadrit)" % [same,frames])
	print("ÜHES TAKTIS ",same,"/",frames)
	a.free();b.free()
	# 3. Istuma laskumine ja püsti tõusmine.
	var s:=person(world,"woman",21);var ms:=Motion.new()
	run_action(s,ms,"",2.0,1.0,true,1.6)
	var sit:=run_action(s,ms,"sit",6.0,3.0)
	check(sit[0][0]=="activity_sit_ground_down","istuma minnes peab esmalt maha laskuma, oli %s" % sit[0][0])
	check(sit.size()>1 and str(sit[1][0]).begins_with("activity_sit_"),"pärast laskumist peab tulema maas istumine, oli %s" % [sit])
	# maas istuja puus on madalal (mitte õhus nähtamatul toolil)
	var srig=Rig.of(Rig.find_skeleton(s))
	var hips:=(Rig.find_skeleton(s).global_transform*Rig.find_skeleton(s).get_bone_global_pose(srig.index["hips"]).origin).y-s.global_position.y
	check(hips<0.45,"istuja puus on liiga kõrgel (%.2f m)" % hips)
	print("ISTUJA PUUS %.2f m" % hips)
	var meal:=run_action(s,ms,"eat",4.0,9.0)
	check(not str(meal[0][0]).ends_with("_down") and not str(meal[0][0]).ends_with("_up"),"istumiselt söömisele ei tohi uuesti maha istuda ega tõusta, oli %s" % meal[0][0])
	var up:=run_action(s,ms,"talk",3.0,13.0)
	check(up[0][0]=="activity_sit_ground_up","istumisest rääkima peab esmalt tõusma, oli %s" % up[0][0])
	print("ISTUMINE ",sit.map(func(u):return u[0])," -> ",up.map(func(u):return u[0]))
	s.free()
	# 4. Kõnnak kiiruse järgi.
	var g:=person(world,"man",31);var mg:=Motion.new()
	var gait: Dictionary={}
	for speed in [1.8,4.4,6.2]:
		var used:=run_action(g,mg,"",3.0,20.0+speed*10.0,true,speed)
		gait[speed]=used[-1][0]
	check(gait[1.8]=="walk" and gait[4.4]=="jog" and gait[6.2]=="sprint","kõnnak ei vasta kiirusele: %s" % gait)
	print("KÕNNAK ",gait)
	# 5. Sujuv pööramine: suund muutub järk-järgult ja jõuab kohale ka siis, kui kutsuja seab selle ainult korra.
	var r:=person(world,"man",41);var mr:=Motion.new()
	r.rotation.y=0.0;mr.apply(r,50.0,true,"",1.0,0.06)
	r.rotation.y=PI*0.5
	mr.apply(r,50.0+1.0/FPS,true,"",1.0,0.06)
	var first:=r.rotation.y
	check(first>0.01 and first<PI*0.5-0.2,"pööre peab algama sujuvalt (esimene samm %.2f)" % first)
	for f in int(1.2*FPS):mr.apply(r,50.0+(f+2)/FPS,true,"",1.0,0.06)
	check(absf(r.rotation.y-PI*0.5)<0.03,"pööre ei jõudnud kohale (%.2f)" % r.rotation.y)
	# vastassuunda (üle ±PI piiri) pöörates lühemat teed
	r.rotation.y=PI-0.1
	for f in int(1.5*FPS):mr.apply(r,60.0+f/FPS,true,"",1.0,0.06)
	r.rotation.y=-PI+0.1
	mr.apply(r,62.0,true,"",1.0,0.06)
	var step:=wrapf(r.rotation.y-(PI-0.1),-PI,PI)
	check(absf(step)<0.25,"üle ±PI pöörates peab minema lühemat teed (samm %.2f)" % step)
	print("PÖÖRE esimene samm %.2f rad" % first)
	r.free()
	# 6. Paus: aeg seisab -> klipp ega suund ei muutu.
	var q:=person(world,"woman",51);var mq:=Motion.new()
	run_action(q,mq,"build",4.0,70.0)
	var qp: AnimationPlayer=q.get_meta("human_player");var at:=qp.current_animation_position;var clip:=mq.current_clip
	var paused_at:=70.0+(int(4.0*FPS)-1)/FPS   # viimase kaadri aeg: edasi aeg ei liigu
	for f in 30:mq.apply(q,paused_at,false,"build")
	check(is_equal_approx(qp.current_animation_position,at) and clip==mq.current_clip,"pausi ajal liigutus jätkus")
	q.free()
	# 7. Puusalöök (heli) tuleb ainult raiumise klipi ajal.
	var c:=person(world,"man",61);var mc:=Motion.new();var hits:=0;var during_rest:=0
	for f in int(30*FPS):
		mc.apply(c,80.0+f/FPS,false,"chop")
		if mc.impact:
			hits+=1
			if mc.current_clip!="chop":during_rest+=1
	check(hits>10 and during_rest==0,"raiumise löögid: %d, puhkehetkel %d" % [hits,during_rest])
	print("LÖÖKE 30 s jooksul ",hits)
	c.free()
	# 8. Pilk: pea pöörab sujuvalt vestluskaaslase poole, aga mitte üle õla selja taha.
	var h:=person(world,"woman",71);var mh:=Motion.new()
	h.rotation.y=0.0;h.position=Vector3(40,0,0)
	var rig=Rig.of(Rig.find_skeleton(h));var hsk:=Rig.find_skeleton(h)
	mh.look_point=h.global_position+Vector3(3.0,1.6,1.0)   # paremal-ees
	for f in int(2.0*FPS):mh.apply(h,90.0+f/FPS,false,"talk")
	var side_yaw:=mh.head_yaw
	check(side_yaw>0.4 and side_yaw<=Motion.HEAD_LIMIT,"pea peab pöörama vestluskaaslase poole (%.2f)" % side_yaw)
	mh.look_point=h.global_position+Vector3(0.2,1.6,-3.0)   # selja taga
	for f in int(2.0*FPS):mh.apply(h,92.0+f/FPS,false,"talk")
	check(absf(mh.head_yaw)<0.1,"selja taha ei tohi pead väänata (%.2f)" % mh.head_yaw)
	print("PILK kaaslase poole %.2f rad, selja taha %.2f rad" % [side_yaw,mh.head_yaw])
	h.free()
	for x in bad:print("VIGA ",x)
	print("HUMAN_ROUTINES_OK" if bad.is_empty() else "HUMAN_ROUTINES_VIGU %d" % bad.size())
	quit(0 if bad.is_empty() else 1)
