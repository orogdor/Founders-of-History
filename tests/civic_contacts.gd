extends SceneTree
## Exercise real moving hands and props at game scale in all seven eras.
const Art=preload("res://scripts/civic_art.gd")
const C=Art.C
const Humans=preload("res://scripts/human_factory.gd")
const M=preload("res://scripts/human_motion.gd")
const Scene=preload("res://scripts/civic_scene.gd")
const QuestView=preload("res://scripts/hero_quest_view.gd")
const Heroes=preload("res://scripts/roaming_heroes.gd")
const WindowUI=preload("res://scripts/hero_quest_window.gd")
var failures:=0
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func flat(_x:float,_z:float)->float:
	return 0.

func person(parent:Node3D,age:int,body:String,position:Vector3)->Dictionary:
	var stand:=Node3D.new()
	parent.add_child(stand)
	stand.position=position
	var f:=Humans.create(body,age,"",13+age,0,"")
	stand.add_child(f)
	f.scale=Vector3.ONE*1.66*Humans.size_factor(f)
	f.rotation.y=PI
	return {"root":stand,"figure":f,"motion":M.new(),"planCenter":Vector2.ZERO}

func performance(stage:Node3D,age:int,body:String)->void:
	var name:String=C.MELODY[age]
	var actor:=person(stage,age,body,Vector3(0.,0.,.61 if age>=5 else .55))
	var f:Node3D=actor.figure
	var bounds:=AABB()
	var valid:=true
	for i in 106:
		var t:=12.+i*.052
		actor.motion.apply(f,t,false,name)
		Art.show_action(actor,name,age,Vector2.ZERO)
		if i<34:continue
		var point:=Art.palm_position(Art.grip(f,"hand_L"))
		if age==4:point=actor.beaters[0].to_global(Vector3(0,0,.289))
		bounds=AABB(point,Vector3.ZERO) if i==34 else bounds.expand(point)
		valid=valid and point.is_finite() and point.length_squared()<5.
	print("CONTACT ",name," ",body," ",bounds.position.snapped(Vector3.ONE*.01)," ",bounds.end.snapped(Vector3.ONE*.01))
	check(valid and actor.motion.current_clip=="activity_"+name,"Playing "+name)
	check(bounds.size.y>.046 and bounds.position.y>.76,"Deliberate, bounded hand movement")
	check(bounds.position.y<(1.29 if name=="lyre" else 1.075),"Reach the instrument")
	Art.show_action(actor,"shopping",age,Vector2.ZERO)
	check(not actor.has("beaters") and actor.has("townProp"),"Swap to a market basket")
	Art.show_action(actor,"",age,null)
	check(not actor.has("townProp"),"Drop props when leaving")
	actor.root.free()

func ball_game(stage:Node3D,age:int,scene:Node3D)->void:
	var actor:=person(stage,age,"boy",Vector3(0,0,1.24))
	var name:="hoop_toss" if age<3 else "skittles" if age<6 else "ball_kick"
	var thrown:=false
	var landed:=false
	var knock:=false
	var reset:=false
	var goal:=Vector2(0.,-1.25)
	for i in 171:
		var t:=20.+i*.04
		scene.sync(t,age,11.)
		actor.motion.apply(actor.figure,t,false,name)
		Art.show_action(actor,name,age,goal)
		scene.Games.interact(actor,name,age,goal,scene,t)
		var ball:Node3D=actor.townProp
		if ball.visible:
			var p:=ball.global_position
			thrown=thrown or (absf(p.z)<.55 and p.y>(.68 if age<3 else .11))
			landed=landed or (p.z< -1.2 and p.y<.14)
		if not scene.games.falling.is_empty():knock=true
		elif knock:reset=true
	check(thrown and landed,"Release and landing "+name)
	if name=="skittles":check(knock and reset,"Strike and re-rack skittles")
	actor.root.free()

func reader(stage:Node3D,scene:Node3D)->void:
	var city:Dictionary=scene.city
	var state:={"cities":[city],"ages":[3],"time":440.,"roamingHeroesV1":{"heroes":[],"origins":[]}}
	Heroes.spawn(state,state.roamingHeroesV1)
	var hero:Dictionary=state.roamingHeroesV1.heroes.front()
	var tile:=Vector2i(city.c,city.r)
	var before:=hero.duplicate(true)
	for i in 25:QuestView.track_detail(stage,state,tile,440.,440.+i*.06,flat)
	var node:=stage.get_node("HeroCommissionActors").get_child(0) as Node3D
	check(node!=null and node.get_meta("reading",false) and node.position.distance_to(scene.board.position)<1.2,"Visit board")
	check(node.get_meta("world_people")[0].motion.current_clip=="activity_read_board","Read the notices")
	check(hero==before,"A visual visit does not change a hero")
	hero.path=[[2,1]]
	QuestView.track_detail(stage,state,tile,441.,442.,flat)
	await process_frame
	check(stage.get_node("HeroCommissionActors").get_child_count()==0,"No visitor travelling elsewhere")
	var window:=WindowUI.new()
	TranslationServer.set_locale("et")
	window.board_town=city.name
	root.add_child(window)
	window.open([{"city":city.id,"id":2,"name":"A","status":"posted"},{"city":101,"id":9,"name":"B","status":"posted"}],city.id)
	check(window._rows.get_child_count()==1 and window._count(false)==1 and window._counts.text==city.name,"Board scoped to town")
	check(window.title=="Kangelaste ülesandetahvel","Local board labels")
	for quest:Dictionary in preload("res://scripts/hero_quest_catalog.gd").all():
		for phrase:String in [quest.name,quest.summary,quest.outcome,quest.issuer]+quest.stages:
			check(TranslationServer.translate(phrase)!=phrase,"Estonian board text for "+phrase)
	window.refresh([{"city":city.id,"id":2,"name":"Family heirloom","status":"done","reward":12,"paid":7}])
	window._finished.pressed.emit()
	var labels:=window._rows.find_children("*","Label",true,false)
	check(labels.any(func(l):return l.text=="Maksti 7 kulda"),"Display actual payment for a completed job")
	check(labels.any(func(l):return l.text=="Täidetud"),"Commission status is independent of the research UI")
	window._dismiss()
	window.free()

func run()->void:
	M.far_lod=false
	var stage:=Node3D.new()
	root.add_child(stage)
	var scene:=Scene.new()
	scene.name="PublicSpaces"
	stage.add_child(scene)
	var play:=C.create("play",Vector2.ZERO)
	var square:=C.create("square",Vector2(12.,2.))
	square.readyAt=10.
	scene.city={"team":0,"id":5,"name":"Alev","c":3,"r":2,"world":{"publicWorksV1":[square,play]}}
	scene.terrain=flat
	scene.sync(3.,0,12.)
	check(scene.board==null and scene.next_change==10.,"No board during construction")
	for age in 7:
		scene.sync(18.,age,22.)
		check((scene.board==null)==(age==0),"Only after Stone Age")
		check(scene.light_pool.size()<=4 and scene.light_pool.front().visible,"Bounded lamps after dark")
		performance(stage,age,"man")
		performance(stage,age,"woman")
		ball_game(stage,age,scene)
		await process_frame
	scene.sync(440.,3,10.)
	await reader(stage,scene)
	stage.free()
	await process_frame
	print("CIVIC CONTACTS checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
