extends SceneTree
const Days=preload("res://scripts/town_days.gd")
const Daily=preload("res://scripts/daily_town.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Science=preload("res://scripts/research_rules.gd")
const Sound=preload("res://scripts/street_sounds.gd")
const Activity=preload("res://scripts/atlas_activity.gd")
const Quests=preload("res://scripts/hero_quests.gd")
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(what)

func house(kind:String,x:float=0.)->Dictionary:
	return {"type":kind,"x":x,"z":0.,"ready":true,"hp":100.,"assigned":2.}

func fixture()->Dictionary:
	var realm:={"pop":16,"resources":{"gold":90.,"water":20.,"bread":21.,"wood":36.,"grain":18.},"housingCapacity":20}
	var city:={"id":3,"team":0,"c":2,"r":3,"name":"Suvela","foundedAt":0.,"wellbeing":{"happiness":68.},
		"world":{"resources":[],"publicWorksV1":[]},"economy":{"realms":[realm,realm.duplicate(true)],"buildings":[house("hall"),house("farm",12.),house("well",6.),house("house",-8.)]}}
	return {"seed":6,"time":240.,"ages":[0,1],"research":[{"known":[]}],"explored":[{}],"cities":[city]}

func ledger()->void:
	var g:=fixture()
	var c:Dictionary=g.cities[0]
	var r:=Days.realm(c)
	var before:=Science.science_rate(g,0)
	Days.tick(g)
	check(c.councilRequest.key=="commons" and c.townDays.kind=="farm","first council and farm")
	var notice:Dictionary=Days.Board.items(g)[0]
	var count:=Days.Board.items(g).size()
	for i in 12:Days.tick(g)
	check(Days.Board.items(g).size()==count,"paused clock cannot repeat event")
	check(not Days.choose(g,c,notice,"clinic"),"reject forged action")
	r.resources.wood=1
	check(not Days.choose(g,c,notice,"craft") and r.resources.wood==1,"cannot overdraft")
	r.resources.wood=7
	check(Days.choose(g,c,notice,"craft") and r.resources.wood==1,"pay once")
	check(not Days.choose(g,c,notice,"craft") and r.resources.wood==1,"reject duplicate")
	check(is_equal_approx(Science.science_rate(g,0),before*1.1),"actual research bonus")
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(g))
	loaded.time=600.
	Days.tick(loaded)
	c=loaded.cities[0]
	check(not c.has("townPolicy") and c.councilTrust==1 and c.councilPast.size()==1,"outcome survives save")
	check(is_equal_approx(Science.science_rate(loaded,0),before),"bonus removed")
	loaded.time=640.
	Days.tick(loaded)
	check(c.councilTrust==1,"cannot repeat glory")
	g=fixture()
	Days.tick(g)
	c=g.cities[0]
	notice=Days.Board.items(g)[0]
	c.team=1
	check(not Days.choose(g,c,notice,"craft"),"capture invalidates decision")
	g.time=260.
	Days.tick(g)
	check(not c.has("councilRequest"),"stale request cleaned")
	g=fixture()
	Days.tick(g)
	c=g.cities[0]
	g.time=540.
	check(not Days.choose(g,c,Days.Board.items(g)[0],"craft"),"deadline exclusive")
	Days.tick(g)
	check(not c.has("councilRequest") and not c.has("townPolicy"),"ignoring is safe")
	g=fixture()
	g.cities[0].team=1
	Days.tick(g)
	check(g.cities[0].has("townPolicy") and Days.Board.items(g).is_empty(),"rival pays privately")

func choices()->void:
	for key:String in Days.PROJECTS:
		for choice:String in Days.PROJECTS[key].slice(1):
			var g:=fixture()
			var c:Dictionary=g.cities[0]
			c.illness=6.
			c.sickWorkers=1
			if key=="smoke":c.brushFire={"until":500.}
			Days.offer(g,c,key)
			check(Days.choose(g,c,Days.Board.items(g)[0],choice),key+" / "+choice)
			g.time=600.
			Days.tick(g)
			check(not c.has("townPolicy") and c.councilPast.size()==1,"project ends "+choice)
			if choice=="oven":check(Days.realm(c).resources.grain==12 and Days.realm(c).resources.bread==26,"grain is consumed")
			if choice=="clinic":check(c.illness==2. and c.sickWorkers==0,"treatment")
			if choice=="bucket":check(not c.has("brushFire"),"fire crew")
	var g:=fixture()
	var c:Dictionary=g.cities[0]
	Days.offer(g,c,"fairday")
	Days.choose(g,c,Days.Board.items(g)[0],"fair")
	c.tradeIncome={"household":99.}
	g.time=600.
	Days.tick(g)
	check(not c.councilPast[0].success,"unrelated household levy is not a delivery")
	check(Days.milestone(g,c,c.townDays)=="second_chance","failed project unlocks alternative")
	g=fixture()
	c=g.cities[0]
	Days.offer(g,c,"fairday")
	Days.choose(g,c,Days.Board.items(g)[0],"fair")
	c.villageTrips=1
	g.time=600.
	Days.tick(g)
	check(c.councilPast[0].success and Days.milestone(g,c,c.townDays)!="returning","one delivery cannot serve twice")
	c.villageTrips=2
	check(Days.milestone(g,c,Days.profile(c,0,601.))=="returning","later cart opens follow-up")

func people()->void:
	for kind:String in ["fisher","mine","trading_post","barracks","farm","theater","library"]:
		var c:Dictionary=fixture().cities[0]
		c.economy.buildings=[house(kind)]
		c.tradeIncome={"resident":4.}
		check(Days.profile(c,3,200.).kind==Days.KIND[kind],"identity "+kind)
		c.economy.buildings[0].hp=0
		check(Days.profile(c,3,200.).kind=="hearth","ruins no longer count")
	for age in 7:
		var g:=fixture()
		var c:Dictionary=g.cities[0]
		g.ages[0]=age
		var life:=Residents.prepare(c,240.,age)
		Days.tick(g)
		var person:Dictionary=life.people[0]
		person.visitIndex=12
		var trip:=Daily.neighbours(person,life,240.,0,720.)
		check(trip.get("activity","")==Daily.ERA_ACTS[age],"era "+str(age))
		var frozen:Dictionary=JSON.parse_string(JSON.stringify(life))
		check(Daily.neighbours(frozen.people[0],frozen,240.,0,720.).get("activity","")==trip.get("activity","?"),"saved route")
		for busy:String in ["sleep","panic","learn","work"]:
			check(Daily.plan(person,life,240.,{"activity":busy,"goal":Vector2.ZERO},Vector2.ZERO).activity==busy,"preserve "+busy)
		life.raining=true
		check(Daily.plan(person,life,240.,{"activity":"idle","goal":Vector2.ZERO},Vector2.ZERO).activity=="shelter","rain")
	var g:=fixture()
	var c:Dictionary=g.cities[0]
	var dock:=house("dock",24.)
	dock.lastLandedAt=220.
	c.economy.buildings.append(dock)
	var life:=Residents.prepare(c,240.,0)
	Days.tick(g)
	check(c.councilRequest.key=="harbour","real cargo arrival")
	var used:={}
	for i in 6:
		var trip:=Daily.neighbours({"id":12+i},life,240.,0,720.)
		check(trip.get("activity","") in ["count_goods","quay_trade"] and not used.has(trip.goal),"free landing slots")
		used[trip.goal]=true
	var goals:={}
	for t:int in [40,420,710,1050,1620,2000,2620]:goals[Days.objective(c,t)]=true
	check(goals.size()==7 and Days.objective(c,2701.)=="","seven opening chapters")

func visual_audio()->void:
	for name:String in Sound.INTERVAL:
		var wav:=Sound.sample(name)
		check(wav!=null and wav.get_length()>1. and wav.mix_rate==16000 and wav.data.decode_s16(0)==0 and wav.data.decode_s16(wav.data.size()-2)==0,"PCM "+name)
	for kind:String in Activity.TYPES:
		var mesh:=Activity.mesh(kind)
		check(mesh!=null and mesh.get_surface_count()>0,"world mesh "+kind)
	var g:=fixture()
	check(not Activity.seen(g,{"team":1,"c":60,"r":65},false),"fog")
	check(Activity.seen(g,{"c":2,"r":3},false),"visible incident")
	var roofs:=[["rain_soft",Vector2(2,0)],["rain_hard",Vector2(6,0)]]
	var list:=[["birds",Vector2.ZERO],["drill",Vector2(3,0)],["fire",Vector2(80,0)]]
	check(Sound.candidates(list,roofs,Vector2.ZERO,.8,false,false)[0][0]=="rain_soft","reed roof")
	check(Sound.candidates(list,roofs,Vector2(7,0),.8,false,false)[0][0]=="rain_hard","tile roof")
	check(Sound.candidates(list,roofs,Vector2.ZERO,0.,true,false).is_empty(),"quiet night")
	check(Sound.candidates(list,roofs,Vector2.ZERO,0.,true,true)[0][0]=="drill","actual danger")
	var ruin:=Quests.Catalog.get_quest("ruin_blade")
	var reachable:=func(_a,b,_t):return [b]
	var valid:=func(_a):return true
	check(Quests.choose_sites(g,g.cities[0],ruin,[],0,reachable,valid).is_empty(),"no invented ruin")
	g.landmarks=[{"kind":"ruins","c":3,"r":3}]
	check(Quests.choose_sites(g,g.cities[0],ruin,[],0,reachable,valid).size()==1,"recorded ruin")
	var one_way:=func(_a,b,_t):return [b] if b.c==3 else []
	check(Quests.choose_sites(g,g.cities[0],ruin,[],0,one_way,valid).is_empty(),"no one-way landmarks")
	check(not Quests.applicable(g,g.cities[0],ruin),"no wandering heroes in Stone Age")

func _initialize()->void:
	ledger()
	choices()
	people()
	visual_audio()
	print("LIVING TOWNS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
