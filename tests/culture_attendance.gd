extends SceneTree
# Short simulation integration test: the same roster, event commands, lighting
# and movement as the game, rather than a synthetic ring of crowd meshes.
const R=preload("res://scripts/settlement_residents.gd")
const C=preload("res://scripts/city_culture.gd")
const LightSetup=preload("res://scripts/detail_lights.gd")
const E=preload("res://scripts/economy_rules.gd")
const View=preload("res://scripts/village_life.gd")
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func building(kind:String,x:float,z:float,staff:=0.)->Dictionary:
	return {"type":kind,"team":0,"x":x,"z":z,"hp":100.,"ready":true,"assigned":staff,"efficiency":staff}
func make_city()->Dictionary:
	var e:=E.initial_state(3141,"tectonic",1)
	e.buildings=[building("hall",0.,0.),building("house",-20.,8.),building("house",-11.,-12.),building("market",-15.,24.,1.),building("theater",16.,16.,1.),building("farm",15.,-14.,1.)]
	e.realms[0].pop=18.;e.realms[0].resources={"bread":110.,"gold":80.}
	return {"team":0,"id":1,"name":"Ukuvere","c":3,"r":4,"foundedAt":0.,"economy":e}
func _initialize()->void:
	var city:=make_city()
	var bs:Array=city.economy.buildings
	var nav:=R.Navigation.new(-45,-42,91,88,func(_x,_z):return true)
	nav.rebuild(bs,[])
	var runtime:={"nav":nav}
	var state:={"cities":[city],"landmarks":[],"raidsV276":[],"units":[],"time":330.}
	var sim:=R.new()
	var life:=R.prepare(city,330.)
	for person:Dictionary in life.people:person.phase=0
	var ids:=PackedInt32Array()
	for person:Dictionary in life.people:ids.append(int(person.id))
	var prior:=life.duplicate(true)
	var bstock:Dictionary=city.economy.realms[0].resources
	check(not life.has("cultureGuestsV1"),"A city with no event does not acquire a crowd")
	C.remember(city,"founding",0.)
	check(not C.host_fair(city,bs,2,330.,{}).has("error"),"Real market fair command succeeds")
	check(C.perform(city,bs,"founding")=="","Real theater performance succeeds")
	check(is_equal_approx(bstock.bread,108.) and is_equal_approx(bstock.gold,76.),"Only the existing event fee is charged")
	sim.update_site(state,city,330.,true,runtime)
	var guests:Dictionary=life.get("cultureGuestsV1",{})
	check(guests.size()==10,"Audience is bounded to five at each real venue")
	var positions:Dictionary={};var acts:Dictionary={}
	for i in life.people.size():
		var person:Dictionary=life.people[i]
		var normal:=R.baseline_routine(person,life,330.)
		var plan:=R.routine(person,life,330.)
		check(int(person.id)==ids[i] and person.job==prior.people[i].job and person.home==prior.people[i].home,"Same person, household and job %d"%i)
		if normal.activity=="work":check(plan.activity=="work","Staff and essential worker remain on duty")
		if plan.activity not in ["fair","performance"]:continue
		check(not positions.has(plan.goal),"Each visitor has their own standing place")
		positions[plan.goal]=true;acts[plan.activity]=int(acts.get(plan.activity,0))+1
	check(acts.get("fair")==5 and acts.get("performance")==5,"Both simultaneous events receive residents")
	var active_id:=int(guests.keys()[0])
	var scheduled_person:Dictionary=life.people[active_id]
	var interrupt:=scheduled_person.duplicate(true);interrupt.until=360.
	check(R.routine(interrupt,life,340.).activity=="panic","Sheltering overrides a current event")
	interrupt=scheduled_person.duplicate(true);interrupt.phase=510.
	check(R.routine(interrupt,life,340.).activity=="sleep","An event cannot wake a sleeper")
	var restore:Dictionary=JSON.parse_string(JSON.stringify(state))
	var restored:Dictionary=restore.cities[0]
	check(restored.residentLife.cultureGuestsV1.size()==10,"Existing guests survive a save/load")
	var loaded_plan:=R.routine(restored.residentLife.people[active_id],restored.residentLife,330.)
	check(loaded_plan.goal==R.routine(scheduled_person,life,330.).goal,"Save restores the same seat and identity")
	for t in range(332,392,2):
		C.tick(city,bs,2.,float(t),Callable(),Callable(),0)
		sim.update_site(state,city,float(t),true,runtime)
	var seated:=0
	for person:Dictionary in life.people:
		if person.activity in ["fair","performance"]:
			var plan:=R.routine(person,life,390.)
			var target:Variant=nav.nearest({"x":plan.goal.x,"z":plan.goal.y})
			if target!=null and Vector2(person.x,person.z).distance_to(Vector2(target.x,target.z))<.01 and nav.is_open(person.x,person.z):seated+=1
	check(seated==10,"All ten walked from their homes to separate event positions")
	var teller:Dictionary=life.get("cultureStorytellerV1",{})
	check(not teller.is_empty(),"A real on-duty theatre employee can tell the story")
	if not teller.is_empty():
		var person:Dictionary=life.people[int(teller.index)]
		var focus:Variant=R.Attendance.audience_focus(person,life,390.)
		check(focus is Vector2 and focus.distance_to(Vector2(16.,18.5))<2.5,"The real storyteller faces the audience who actually arrived")
		check(R.routine(person,life,390.).activity=="work","Storytelling leaves the existing shift and workplace unchanged")
		check(R.Attendance.audience_focus(life.people[int(guests.keys()[0])],life,390.)==null,"A spectator cannot become a second storyteller")
	var real_guests:Dictionary=life.cultureGuestsV1.duplicate(true)
	var outcome:=R.routine(life.people[int(real_guests.keys()[0])],life,390.)
	check(outcome.has("face"),"Visitors carry real venue orientation")
	# Healthy building only: city-wide timer alone may not create attendees.
	bs[4].disabled=true
	sim.update_site(state,city,392.,true,runtime)
	check(life.get("cultureGuestsV1",{}).values().all(func(g):return g.act!="performance"),"Closing a theatre disperses that audience")
	check(not life.has("cultureStorytellerV1"),"A shut theatre has no performing employee")
	var any_return:=false
	for key:String in real_guests:
		if real_guests[key].act=="performance" and life.get("cultureReturnV1",{}).has(key):
			var person:Dictionary=life.people[int(key)]
			var plan:=R.routine(person,life,392.)
			if plan.goal==R.home_for(person,life) and plan.activity=="family":any_return=true
	check(any_return,"A released spectator heads for their own house")
	bs[4].disabled=false
	for t in range(394,638,2):
		C.tick(city,bs,2.,float(t),Callable(),Callable(),0)
		sim.update_site(state,city,float(t),true,runtime)
	check(not life.has("cultureGuestsV1"),"Crowd disappears at the actual event end")
	for person:Dictionary in life.people:
		check(person.activity not in ["fair","performance"],"No lingering phantom spectator")
	check(life.people.size()==ids.size() and bstock.gold==76. and bstock.bread==108.,"Attendance never produces people or consumes more stock")
	var outside:=building("theater",-82.,11.,1.)
	outside.buildingRotationV228=PI*.5
	var expansion:={"c":4,"r":4,"economy":{"buildings":[outside]}}
	city.districts={"4:4":expansion}
	bs[4].assigned=.25
	var venues:=R.Attendance.venues(city,{"showLeft":44.},700.)
	var entry:=R.Navigation.door(outside)
	check(venues.has("performance") and R.Attendance.pos(venues.performance.door).is_equal_approx(Vector2(225.+entry.x,entry.z)),"A staffed district theatre uses the rotated real door; inadequate staffing is skipped")
	var district_nav:=R.Navigation.new(-110,-90,221,181,func(_x,_z):return true)
	district_nav.rebuild([outside],[])
	for i in R.Attendance.CAP_PER_VENUE:
		var g:=R.Attendance.guest("performance",venues.performance,i)
		var spot:=R.Attendance.pos(g.goal)-Vector2(225,0)
		var local:=(spot-Vector2(outside.x,outside.z)).rotated(outside.buildingRotationV228)
		var bench:=R.Attendance.Layout.seat(i)
		check(local.distance_to(Vector2(bench.x,bench.z))<.001,"Rotated district seat lies on its bench")
		var cell:=district_nav.index(roundi(spot.x),roundi(spot.y))
		check(district_nav.is_open(spot.x,spot.y) and district_nav.site_mask[cell]==0 and district_nav.walk_route(entry,{"x":spot.x,"z":spot.y})!=null,"Interior seat is reachable and reserved against construction")
	var lamps:=LightSetup.locations(bs,true,2)
	check(lamps.filter(func(s):return s.kind=="theater").size()>=1 and lamps.size()<=22,"Theater and market use existing bounded entrance fixtures")
	check(View.ACTIONS.fair=="talk" and View.ACTIONS.performance=="bench","The view has social and seated spectator poses")
	print("CULTURE_ATTENDANCE checks=",checks," failures=",failures," arrived=",seated," crowd split=",acts)
	quit(1 if failures>0 else 0)
