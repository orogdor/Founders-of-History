extends SceneTree
const View=preload("res://scripts/detail_view.gd")
const Patrol=preload("res://scripts/civic_patrol.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const Walkways=preload("res://scripts/tower_walkways.gd")
const Art=preload("res://scripts/civic_art.gd")
var failures:=0
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func building(kind:String,x:float,z:float)->Dictionary:
	return {"type":kind,"team":0,"x":x,"z":z,"ready":true,"hp":100.}

func run()->void:
	var stockade:=building("palisade",22.,-18.)
	stockade.woodFortTierV1757=3
	var wall:=building("stonewall",8.,-18.)
	wall.buildingRotationV228=.22
	wall.palisadeSpanV167=10.
	var post:=building(Watch.HOUSE,-16,10)
	post.assigned=1.
	var gate:=building("gatehouse",0,-18)
	var buildings:=[building("hall",0,0),gate,wall,stockade,post]
	var town:={"c":3,"r":3,"team":0,"id":18,"world":{"resources":[]},"economy":{"buildings":buildings}}
	var nav:=LocalNavigation.new(-36,-36,73,73,func(_x,_y):return true)
	nav.bind_world(town.world)
	nav.rebuild(buildings,[])
	var gates:=Node3D.new()
	var walls:=Node3D.new()
	var fences:=Node3D.new()
	walls.position.y=2.12
	var view:=View.new()
	root.add_child(view)
	view.heights.resize(81)
	view.heights.fill(2.12)
	view.ramparts.rebuild(buildings,{1:gates,2:walls,3:fences},3)
	var patrol:=Patrol.new()
	patrol.plan(town,view.ramparts.patrol_spans)
	check(patrol.decks.size()==1,"Do not walk along a fence without a deck")
	var deck:Dictionary=patrol.decks.front()
	var walked:=false
	var stopped:=false
	var prev:Vector3=Patrol.wall_step(deck,0.).position
	for i in 240:
		var step:=Patrol.wall_step(deck,i*.1)
		walked=walked or step.walking
		stopped=stopped or not step.walking
		check(prev.distance_to(step.position)<.146,"No jumping on wall turn")
		check(absf(step.position.y-2.12-Patrol.Profile.floor_height(wall,3))<.002,"Feet on rampart")
		prev=step.position
	check(walked and stopped,"Alternate walking and watching")
	var history:={}
	for j in 128:
		view.update_civic_patrol(town,town,96.+.18*j,.18,3,nav)
		if j%8==0:
			var a:Dictionary=view.patrol_agents["post:3:3:0"]
			history[Vector2(a.x,a.z).round()]=true
	check(history.size()>3,"The ground patrol really walks")
	check(view.patrol_models.size()==4,"No cloned guards")
	var sentry:Node3D=view.patrol_models["hall:3:3:0"]
	var top:Node3D=view.patrol_models["hall:3:3:1"]
	check(absf(sentry.position.x)>=1. and absf(sentry.position.z-gate.z)<5.,"At the gate beside the open lane")
	check(is_equal_approx(top.position.y,float(deck.height)),"Real wall model drives feet")
	check(not sentry.has_node("NightWatch"),"No light at midday")
	for i in 7:
		view.update_civic_patrol(town,town,860.+i,.1,i,nav)
		var guard:Node3D=view.patrol_models["hall:3:3:0"]
		check(guard.has_node("NightWatch") and guard.get_node("NightWatch").visible,"Portable light era "+str(i))
		check(guard.has_node("DutyStaff"),"Guard equipment follows the hand")
		check(int(guard.get_meta("human_era"))==i,"Uniform follows era")
		var hand:=Art.grip(guard,"hand_L")
		check(guard.get_node("NightWatch").global_position.distance_to(hand.global_position)<.01,"Grip follows animation")
		view.update_civic_patrol(town,town,1500.+i,.1,i,nav)
		check(not guard.get_node("NightWatch").visible,"Put lamp away at dawn")
	wall.hp=0.
	buildings.erase(gate)
	view.ramparts.rebuild(buildings,{},6)
	nav.rebuild(buildings,[])
	view.update_civic_patrol(town,town,1522.,.1,6,nav)
	check(view.patrol_agents["hall:3:3:1"].role=="street","Return to street if wall disappears")
	view.free()
	gates.free()
	walls.free()
	fences.free()
	print("CIVIC PATROL checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
