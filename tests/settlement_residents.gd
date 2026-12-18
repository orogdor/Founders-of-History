extends SceneTree

const Residents = preload("res://scripts/settlement_residents.gd")
const Raids = preload("res://scripts/world_raids.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func raid_defense() -> void:
	var tower:={"type":"watchtower","x":40.,"z":0.,"ready":true,"hp":100.,"assigned":1.}
	var town:={"id":1,"team":0,"c":6,"r":6,"economy":{"buildings":[tower]}}
	var army:={"id":2,"team":0,"c":6,"r":9}
	var state:={"time":0., "armies":[army],"units":[{"team":0,"kind":"infantry","hp":30,"armyId":2}]}
	check(Raids.defence(state,town,0,{"fc":10,"fr":6}).full,"A staffed tower covers the approach it overlooks")
	check(not Raids.defence(state,town,0,{"fc":2,"fr":6}).full,"A distant tower cannot defend the opposite approach")
	tower.assigned=0.
	var empty:=Raids.defence(state,town,0,{"fc":10,"fr":6})
	check(not empty.full and not empty.some,"Empty towers and remote troops do not prevent capture")
	army.r=6
	check(Raids.defence(state,town,0,{"fc":10,"fr":6}).some,"Troops stationed in town can protect its residents")

func _initialize() -> void:
	raid_defense()
	var sim := Residents.new()
	var site := {"id": 1, "name": "Katse", "c": 1, "r": 0, "team": 0, "economy": {"realms": [{"pop": 2, "resources": {}}], "buildings": [
		{"type": "hall", "x": -40, "z": -30, "hp": 1, "ready": true},
		{"type": "house", "x": -10, "z": -4, "hp": 1, "ready": true},
		{"type": "farm", "x": 10, "z": -4, "hp": 1, "ready": true, "assigned":2.0}]}}
	var village := {"id":"village-1","kind":"village","c":3,"r":2}
	var state := {"time": 0.0, "cities": [site], "landmarks": [village], "units": [], "raidsV276": []}
	sim.tick(state, 2, false)
	check(site.residentLife.people.size()==2 and village.residentLife.people.size()>=12,"Old city and village acquire residents")
	var life: Dictionary = site.residentLife
	var person: Dictionary = life.people[0]
	person.phase=0
	check(Residents.routine(person,life,120).activity=="work","Morning work")
	check(Residents.routine(person,life,570).activity=="chat","Evening leisure")
	check(Residents.routine(person,life,680).activity=="family" and Residents.routine(person,life,680).goal==Residents.home_for(person,life),"Family evening at own home")
	check(Residents.routine(person,life,900).activity=="sleep","Night at home")
	var crossing := {"id":"test","born":0.0,"end":2.0,"origin":Vector2(0,-10),"velocity":Vector2(0,10),"age":0,"men":3}
	var t := Residents.contact(Vector2(-10,0),Vector2(10,0),0,2,crossing)
	check(t>0.7 and t<1,"Crossing between ticks")
	check(Residents.contact(Vector2(-10,9),Vector2(10,9),0,2,crossing)<0,"Crossing at different times")
	person.x=-10.;person.z=0.;person.at=0. # Explicit swept-contact starting point, independent of housing allocation.
	Residents.travel(state,site,person,Vector2(10,0),2,[crossing],"walk")
	check(life.encounters==1 and person.x<0 and person.activity=="panic","Road encounter interrupts travel at contact")
	check(Residents.routine(person,life,2.1).activity=="panic","Encounter changes next decision")
	Residents.travel(state,site,person,Vector2.ZERO,3,[crossing],"walk")
	check(life.encounters==1,"Same raid is counted once")
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(state))
	var restored: Dictionary = loaded.cities[0]
	sim.update_site(loaded,restored,5,false)
	check(restored.residentLife.people[0].id==person.id and restored.residentLife.encounters==1,"JSON round trip resumes same person and encounter")
	life.people[1].phase=0
	state.time=4
	state.raidsV276=[{"id":"arriving","from":"elsewhere","to":1,"start":0,"eta":4,"fc":0,"fr":0,"age":0,"men":3}]
	Raids.tick(state,0,false)
	check(state.raidsV276.is_empty() and Residents.local_tracks(state,site,3,5).size()==1,"Late site update sees raid arrival")
	var hits:=int(life.encounters)
	sim.update_site(state,site,5,true)
	check(life.encounters==hits,"Peace suppresses road encounters")
	site.economy.realms[0].pop=1
	sim.update_site(state,site,6,true)
	site.economy.realms[0].pop=2
	sim.update_site(state,site,7,true)
	check(life.people.size()==2 and life.people[1].id==2,"Population changes preserve surviving IDs")
	# A fast party passes through the city and both endpoints miss the walker.
	var walker: Dictionary = life.people[1]
	# The hall now supplies two watchmen. Disable it for this unguarded trip.
	site.economy.buildings[0].disabled=true
	check(not Raids.defence(state,site,1).some,"No patrol covers the test crossing")
	walker.phase=0
	walker.x=0; walker.z=0; walker.at=119
	site.economy.realms[0].resources.bread=3
	state.time=121
	state.raidsV276=[{"id":"passing","from":"elsewhere","to":1,"start":119.0,"eta":2.0,"fc":1,"fr":-1,"tc":1,"tr":1,"age":1,"men":3}]
	person.at=121
	var before:=int(life.encounters)
	sim.update_site(state,site,121,false)
	check(int(life.encounters)>before and walker.has("until"),"Swept raid changes a background resident's activity")
	check(float(site.economy.realms[0].resources.bread)==2 and int(life.lastEncounter.resident)==int(walker.id),"Unguarded traveler loses one provision")
	sim.update_site(state,site,122,false)
	check(float(site.economy.realms[0].resources.bread)==2,"Raid does not take a second provision from one resident")
	print("RESIDENT_CHECKS failures=",failures)
	quit(1 if failures else 0)
