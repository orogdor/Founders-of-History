extends SceneTree
const R=preload("res://scripts/settlement_residents.gd")
const C=R.Leisure.C
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize()->void:
	var market:={"type":"market","x":26.,"z":0.,"ready":true,"hp":100.,"assigned":1.}
	var city:={"id":5,"name":"Alev","c":3,"r":2,"team":0,
		"economy":{"realms":[{"pop":28,"resources":{}}],"buildings":[market,
			{"type":"hall","x":0.,"z":0.,"ready":true,"hp":120.}]},
		"world":{"resources":[],"publicWorksV1":[]}}
	for k in ["square","play","game","music","garden","seat"]:
		var item:=C.create(k,Vector2(city.world.publicWorksV1.size()*5,18),.41)
		item.readyAt=60.
		city.world.publicWorksV1.append(item)
	var life:=R.prepare(city,50.,0)
	check(life.commons.square.is_empty() and life.layoutAt==60.,"Closed during construction")
	for i in life.people.size():
		life.people[i].adultAt=50000. if i<4 else -1.
		life.people[i].phase=0.
	var seen:={}
	for age in 7:
		life=R.prepare(city,72.+age,age)
		var present:={}
		var activities:={}
		for p:Dictionary in life.people:
			var plan:=R.routine(p,life,110.)
			if not p.job.is_empty():check(plan.activity=="work","Respect work shifts")
			if not plan.has("civicCenter"):continue
			check(not present.has(plan.goal),"A place can have only one visitor")
			present[plan.goal]=true
			activities[plan.activity]=true
			seen[plan.activity]=true
		for activity in ["shopping","cheer","play_table",C.MELODY[age],"clap","relax","garden_visit","fire_chat" if age==0 else "square_chat","hoop_toss" if age<3 else "skittles" if age<6 else "ball_kick"]:
			check(activities.has(activity),"Missing action %s era %s"%[activity,age])
		check(activities.has("show_goods")==(age>0),"Morning stall from the Bronze Age")
		check(not life.people.any(func(p):return R.routine(p,life,376.).activity=="show_goods"),"Close the morning stall at noon")
		check(R.routine(life.people[0],life,900.).activity=="sleep","Children sleep at night")
		var saved:Dictionary=JSON.parse_string(JSON.stringify(life))
		check(R.routine(saved.people[0],saved,110.).goal.is_equal_approx(R.routine(life.people[0],life,110.).goal),"Serializable goals")
		var leader:Dictionary=life.people.filter(func(p):return not R.Families.child(p,110.) and p.publicIndex==0)[0]
		check(R.routine(leader,life,410.).activity=="play_table","After lunch game")
		check(R.routine(leader,life,425.).activity==C.MELODY[age],"Afternoon music before the market")
	for day in 24:
		var t:=110.+day*1440.
		var first:={}
		for p:Dictionary in life.people:
			if R.Families.child(p,t):continue
			var seat:=R.Leisure.priority(p,life.commons,t,false)
			if seat<8:first[seat]=p
		check(first.size()==8 and first.has(0),"Rotate visible adults every day")
		check(first[0].job.is_empty(),"Workers do not displace free neighbours")
	life.school=[4,5]
	check(R.routine(life.people[0],life,110.).activity=="learn","School has priority")
	check(R.routine(life.people[0],life,380.).activity=="ball_kick","Play after school")
	life.people[0].until=415.
	check(R.routine(life.people[0],life,385.).activity=="panic","Flee threats immediately")
	# A town where every adult has a day job must have customers, too.
	var roster:={"layoutAt":3000.,"people":[],"square":[0,0],"homes":[[0,0]]}
	for i in 12:
		roster.people.append({"id":i,"job":[0,18] if i>2 else [151,85],"jobKind":"quarry","phase":0.,"adultAt":-1.})
	R.Leisure.collect(roster,city,[market],80.,1)
	for minute in [390,420,452,480,555,1020,1050,1080]:
		var jobs:={}
		var occupied:={}
		for p:Dictionary in roster.people:
			var r:=R.routine(p,roster,minute-480.+1440.)
			jobs[r.activity]=int(jobs.get(r.activity,0))+1
			if r.has("civicCenter"):
				check(not occupied.has(r.goal),"One customer per spot")
				occupied[r.goal]=true
				if r.activity in ["shopping","show_goods"]:check(int(p.id)>2,"The nearest workers have time to reach the market")
		if minute in [420,452,1020,1050]:
			check(jobs.get("shopping",0)==4 and jobs.get("show_goods",0)==1,"Stall and market before and after the shift")
		elif minute in [390,1080]:check(jobs.get("eat",0)==12,"Meals still have priority")
		else:check(jobs.get("work",0)==12,"Market cannot take workers from their shifts")
	roster.supplied=false
	check(roster.people.all(func(p):return R.routine(p,roster,1410.).activity=="hungry"),"Food shortage takes priority")
	check(C.market_hours(540.) and not C.market_hours(600.) and not C.market_hours(240.),"Stall follows actual market hours")
	market.disabled=true
	city.world.publicWorksV1.clear()
	city.publicRevision=1
	life=R.prepare(city,80.,6)
	check(not life.has("commons"),"Removal and market closure release reservations")
	life.school=[]
	var child:Dictionary=life.people[1]
	var a:=R.routine(child,life,482.)
	var b:=R.routine(child,life,486.)
	var peer:=R.routine(life.people[2],life,482.)
	check(a.get("chasing",false) and a.goal!=b.goal and a.nextPlayTurn==484.,"Tag works without a court")
	check(a.goal!=peer.goal and b.goal==peer.goal,"Children follow each other around the hall")
	check(not R.routine(child,life,517.).has("chasing"),"Catch breath between rounds")
	life.school=[4,5]
	check(R.routine(child,life,122.).activity=="learn","Do not run away from class")
	print("CIVIC LIFE checks=",checks," actions=",seen.keys()," failures=",failures)
	quit(1 if failures>0 else 0)
