extends SceneTree
## Ilusamaks tegemise osade kontroll ilma pildita (godot --headless --path . -s tests/beauty_details.gd):
## sademed (vihm/lumi/kuiv kliima), kuldne tund ja ajastu värvid, kolde suits ainult
## valmis varajastel hoonetel, laagrilõkke valgus, lahingu tolm/nooled/tagasilöök,
## olendite lõdvestatud käed ja kaugete inimeste harvem uuendus. Kõik on ainult välimus.
const DetailView=preload("res://scripts/detail_view.gd")
const Weather=preload("res://scripts/local_weather.gd")
const Precipitation=preload("res://scripts/weather_precipitation.gd")
const LightLook=preload("res://scripts/landscape_lighting.gd")
const MythicEffects=preload("res://scripts/mythic_effects.gd")
const BattleEffects=preload("res://scripts/battle_effects.gd")
const MythicWorld=preload("res://scripts/mythic_world.gd")
const HumanMotion=preload("res://scripts/human_motion.gd")
var bad: Array=[]

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,text: String) -> void:
	if not ok:bad.append(text);print("VIGA ",text)

func run() -> void:
	weather()
	lighting()
	hearth()
	campfire()
	battle()
	await arms()
	await far_people()
	DetailView.HousePlanModel.clear_cache()
	print("BEAUTY_DETAILS checks failures=",bad.size())
	if bad.is_empty():print("BEAUTY_DETAILS_OK")
	quit(1 if not bad.is_empty() else 0)

func weather() -> void:
	check(Weather.wanted(1.0,"desert")==0.0,"kõrbes ei saja")
	check(Weather.wanted(1.0,"sea")==0.0,"merevaates ei saja")
	check(Weather.wanted(0.2,"forest")==0.0,"selge ilmaga ei saja")
	check(Weather.wanted(0.95,"forest")>0.99,"tugeva pilvisusega sajab")
	var p:=Precipitation.new();root.add_child(p)
	var cam:=Camera3D.new();root.add_child(cam);cam.position=Vector3(0,30,30)
	var winter:Dictionary={}
	for sec in range(12960,17280,30):
		winter=Weather.sample(72,Vector2i(12,5),sec,"taiga",.28,.82)
		if winter.amount>.99:break
	p.apply_sample(winter,cam,true)
	check(p.snow==1.0 and p.amount>0.99,"taigas sajab talvel lund")
	check(p.visible,"sademed paistavad detailvaates")
	p.apply_sample(winter,cam,false)
	check(not p.visible and p.amount==0.,"maailmakaardil sademeid ei joonistata")
	p.apply_sample(winter,cam,true)
	check(p.amount==winter.amount and p.material.get_shader_parameter("clock")==winter.clock,"pausil taastub sama sadu")
	var desert:=Weather.sample(72,Vector2i(45,76),winter.clock,"desert",.89,.1)
	p.apply_sample(desert,cam,true)
	check(p.amount==0. and not p.visible,"pausil teise kohta minnes ei järgne sadu kaamerale")
	p.free();cam.free()

func lighting() -> void:
	check(LightLook.golden(0.15)>0.9,"madal päike annab kuldse tunni")
	check(LightLook.golden(0.7)==0.0 and LightLook.golden(-0.05)==0.0,"keskpäeval ja öösel kuldset tundi pole")
	var stone=LightLook.era_grade(0);var iron=LightLook.era_grade(2)
	check(stone is GradientTexture1D and iron is GradientTexture1D,"ajastu värviskaala on tekstuur")
	check(stone!=iron,"kiviaeg ja rauaaeg on eri tooniga")
	check(LightLook.era_grade(0)==stone,"ajastu värviskaala on vahemälus")
	var warm: Color=LightLook.ambient_color(0.5,0.15);var noon: Color=LightLook.ambient_color(0.5,1.0)
	check(warm.r-warm.b>noon.r-noon.b,"kuldse tunni hajuvalgus on soojem")

func hearth() -> void:
	var view: Node3D=DetailView.new()
	var hut: Node3D=view.create_designed_building("house",0,{},1,0)
	check(hut!=null,"kiviaja maja mudel")
	if hut!=null:
		check(hut.find_children("PeriodVapor","",true,false).is_empty(),"tehase mudelil (eelvaade, ikoon) suitsu pole")
		view.add_hearth_smoke(hut,"house",0,0)
		var smoke:=hut.find_children("PeriodVapor","",true,false)
		check(smoke.size()==1,"valmis kiviaja maja suitseb")
		if smoke.size()==1:check((smoke[0] as Node3D).position.y>1.5,"suits tõuseb katuse kohalt")
		view.add_hearth_smoke(hut,"house",0,0)
		check(hut.find_children("PeriodVapor","",true,false).size()==1,"suitsu ei lisata topelt")
		hut.free()
	var cold: Node3D=view.create_designed_building("house",0,{},1,2)
	if cold!=null:
		view.add_hearth_smoke(cold,"house",0,2)
		check(cold.find_children("PeriodVapor","",true,false).is_empty(),"iga kolmas maja ei küta")
		cold.free()
	var late: Node3D=view.create_designed_building("house",4,{},1,0)
	if late!=null:
		var own:=late.find_children("PeriodVapor","",true,false).size()
		view.add_hearth_smoke(late,"house",4,0)
		check(late.find_children("PeriodVapor","",true,false).size()==own,"hilisemal ajastul kolde suitsu juurde ei tule")
		late.free()
	view.free()

func campfire() -> void:
	var fire: Node3D=MythicEffects.fire(1.0)
	var light:=fire.get_node_or_null("FireLight") as OmniLight3D
	check(light!=null,"laagrilõkkel on valgus")
	if light!=null:check(not light.shadow_enabled,"lõkke valgus ei heida varje (jõudlus)")
	fire.free()

func battle() -> void:
	var fx: Node3D=BattleEffects.new();root.add_child(fx)
	fx.ground=func(_x: float,_z: float) -> float:return 0.0
	fx.arrow_landed("a@1",Vector3(3,0,4),Vector3(1,0,0))
	fx.arrow_landed("a@1",Vector3(3,0,4),Vector3(1,0,0))
	check(fx.arrows.size()==1,"iga nool jääb maha üks kord")
	fx.recoil("s1",Vector3(0,0,1))
	check(fx.recoil_offset("s1").length()<0.05,"tagasilöök algab sujuvalt")
	fx.update(0.12,{},{},Vector3.ZERO)
	check(fx.recoil_offset("s1").z>0.1,"tabatud sõdur nihkub löögist eemale")
	for i in 10:fx.update(0.1,{},{},Vector3.ZERO)
	check(fx.recoil_offset("s1").length()<0.001,"tagasilöök lõpeb")
	for i in 160:fx.update(0.1,{},{},Vector3.ZERO)
	check(fx.arrows.is_empty(),"maha jäänud nooled kaovad aja jooksul")
	fx.clash(Vector3(1,1.3,1))
	check(fx.spark_pool.filter(func(n):return n.visible).size()==2,"tõrjel lööb sädemeid")
	fx.update(0.3,{},{},Vector3.ZERO)
	check(fx.spark_pool.filter(func(n):return n.visible).is_empty(),"sädemed kustuvad kiiresti")
	fx.free()

func arms() -> void:
	var mw: Node=MythicWorld.new()
	for kind in ["orc","goblin","troll"]:
		var model: Node3D=mw.instantiate_creature(kind,0)
		root.add_child(model)
		var player: AnimationPlayer=model.get_meta("player")
		var library:=player.get_animation_library("")
		check(library.has_meta("arms_relaxed"),kind+": käed lõdvestatud")
		var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
		player.play("idle");player.seek(0.0,true)
		await process_frame
		var shoulder:=skeleton.get_bone_global_pose(skeleton.find_bone("arm_upper_L")).origin
		var hand:=skeleton.get_bone_global_pose(skeleton.find_bone("hand_L")).origin
		var rest_hand:=skeleton.get_bone_global_rest(skeleton.find_bone("hand_L")).origin
		var rest_shoulder:=skeleton.get_bone_global_rest(skeleton.find_bone("arm_upper_L")).origin
		var out_now:=absf(hand.x-shoulder.x)/maxf(0.01,shoulder.distance_to(hand))
		var out_rest:=absf(rest_hand.x-rest_shoulder.x)/maxf(0.01,rest_shoulder.distance_to(rest_hand))
		check(out_now<out_rest-0.1,kind+": seistes käsi on keha lähemal kui A-asendis (%.2f < %.2f)"%[out_now,out_rest])
		check(hand.y<shoulder.y,kind+": käsi ripub õlast allpool")
		model.free()
	mw.free()

func far_people() -> void:
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true
	var near:=Node3D.new();root.add_child(near);near.position=Vector3(0,0,-20)
	var far:=Node3D.new();root.add_child(far);far.position=Vector3(0,0,-200)
	await process_frame
	var near_motion=HumanMotion.new();var far_motion=HumanMotion.new()
	var near_skips:=0;var far_skips:=0
	for i in 16:
		if near_motion.skip_far_frame(near):near_skips+=1
		if far_motion.skip_far_frame(far):far_skips+=1
	check(near_skips==0,"lähedal inimene uueneb igal kaadril")
	check(far_skips==12,"kaugel inimene uueneb iga neljanda kaadri järel (%d vahele)"%far_skips)
	HumanMotion.far_lod=false
	check(not far_motion.skip_far_frame(far),"kauguse säästu saab välja lülitada")
	HumanMotion.far_lod=true
	near.free();far.free();cam.free()
