extends SceneTree
const Econ=preload("res://scripts/economy_rules.gd")
const Def=preload("res://scripts/ai_stone_defenses.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Security=preload("res://scripts/wall_security.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Expand=preload("res://scripts/ai_settlement.gd")
var failures:=0
func _initialize()->void:
	run.call_deferred()
func building(type:String,x:float,z:float)->Dictionary:
	return {"type":type,"team":1,"x":x,"z":z,"ready":true,"hp":100.0}
func city(id:int,x:int,pop:int)->Dictionary:
	var realm:=Econ.realm();realm.pop=float(pop)
	realm.resources={"wood":220.0,"stone":160.0,"gold":80.0,"bread":130.0,"plank":40.0,"water":100.0,"fish":40.0}
	var home:=building("hall",0,0)
	var buildings=[home,building("well",18,16),building("lumber",-22,12),building("hunter",-20,-15),building("house",10,8),building("house",11,-8)]
	return {"id":id,"team":1,"name":"Capital check","c":x,"r":8,"foundedAt":0.0,"economy":{"realms":[{},realm],"time":1440.0,"buildings":buildings,"cargo":[]},"world":{"resources":[],"workers":{},"revision":0}}
func state(t:float,capital:Dictionary,alt:Array=[])->Dictionary:
	return {"time":t,"ages":[0,0],"seed":4242,"research":[{"known":[]},{"known":["fortifications","settlement","woodworking","water","hunting"]}],"cities":[capital]+alt,"landmarks":[],"units":[],"armies":[],"settlers":[],"nextSettler":1,"peaceUntilV276":9000.0}
func runtime(town:Dictionary)->Dictionary:
	var n:LocalNavigation=Nav.new(-60,-60,121,121,func(_x,_y):return true)
	n.rebuild(town.economy.buildings,[])
	return {"nav":n}
func rule(kind:String)->String:
	return "Not Stone Age" if kind in ["stonewall","stonetower","gatehouse"] else ""
func plan(town:Dictionary)->Dictionary:
	return Def.wall_plan(town.economy.buildings,4242)
func orders(town:Dictionary)->Array:
	return town.economy.buildings.filter(func(b):return not b.get("ready",false)).map(func(b):return b.type)
func check(ok:bool,label:String,info="")->void:
	print(("PASS " if ok else "FAIL ")+label+" "+str(info))
	if not ok:failures+=1

func run()->void:
	check(float(Econ.DATA.data.buildings.palisade.time)==6.0 and float(Econ.DATA.data.buildings.woodgate.time)==8.0,"Shared recipe shortens wood construction")
	check(int(Econ.DATA.data.buildings.stonewall.cost.stone)==10 and int(Econ.DATA.data.buildings.stonewall.time)==15,"Stone wall recipe unchanged")
	scenario("wall_only",false,220.0)
	scenario("wall_and_settler",true,220.0)
	scenario("tight_timber_and_settler",true,85.0)
	scenario("very_short_timber_and_settler",true,75.0)
	print("WALL_DEADLINE_DONE failures=",failures)
	quit(0 if failures==0 else 1)
func scenario(label:String,settler:bool,wood:float)->void:
	var town:=city(1,8,14)
	town.economy.realms[1].resources.wood=wood
	var st:=state(1440.0,town)
	var rt:=runtime(town)
	var jobs:Dictionary={}
	var cache:Dictionary={}
	var start:=-1
	var colonist:=false
	var complete:=0
	var closure:=-1
	var last:Dictionary={}
	for sec:int in range(1440,1921,3):
		st.time=float(sec);town.economy.time=sec
		rt.nav.trail_time=sec
		Def.update_builders(st,town)
		Def.tick(st,town,rt,rule,func():return plan(town))
		if start<0 and not orders(town).is_empty():start=sec
		if sec==1440 and settler:colonist=Expand.recruit(st,town).has("settler")
		Labor.allocate(st,town)
		var event:=Builder.tick(st,town,rt.nav,3.0,jobs)
		if event.has("completed_all"):
			complete+=event.completed_all.size()
			Properties.apply_civic_enclosure(town,Security.protected_zones(town,cache))
			if closure<0 and town.get("civicWallClosedV2",false):closure=sec
		if sec%120==0 or closure==sec:
			last={"sec":sec,"queued":orders(town),"completed":complete,"closed":town.get("civicWallClosedV2",false),"diagnostic":town.get("aiStoneDefenseStatusV166",{}).get("reason","unknown"),"wood":town.economy.realms[1].resources.wood}
			print("PROGRESS ",label," ",JSON.stringify(last))
		if closure>=0:break
	var data:Dictionary={"first":start,"settler":colonist,"closed_at":closure,"complete":complete,"last":last,"plan_slots":town.get("stoneDefensePlanV166",{}).get("slots",[]).size()}
	print("WALL_DEADLINE ",label," ",JSON.stringify(data))
	check(start==1440 and int(data.plan_slots)==10,"AI uses a ten-part core ring when the site fits")
	check(not settler or colonist,"Wall construction allows settler recruitment")
	if wood>=85.0:
		check(closure>1440 and closure<=1920,"Funded core ring is physically closed before minute 32")
		var actual_cost:float=wood-float(town.economy.realms[1].resources.wood)-(45.0 if colonist else 0.0)
		check(is_equal_approx(actual_cost,18.0),"Eight palisade sections and two gates cost 18 timber",actual_cost)
	else:
		check(closure<0 and int(town.economy.realms[1].resources.wood)>=20,"Tight reserves do not consume the last civilian timber")
