extends "res://tests/living_realms.gd"

const Society=preload("res://scripts/town_society.gd")
const Daily=preload("res://scripts/daily_town.gd")
const Art=preload("res://scripts/civic_art.gd")
const Life=preload("res://scripts/civic_life.gd")
const Residents=preload("res://scripts/settlement_residents.gd")

func workplace(kind:String)->Dictionary:
	return {"type":kind,"x":5.,"z":8.,"ready":true,"assigned":2.,"hp":100.,"team":0}

func visits()->void:
	var base:={"activity":"idle","goal":Vector2.ZERO}
	var venues:={"guildhall":"guild_meeting","university":"lecture","printer":"broadsheet","observatory":"star_chart",
		"polytechnic":"technical_class","railstation":"timetable","laboratory":"lab_demo","airfield":"flight_manifest"}
	for key:String in venues:
		var age:=int(Daily.Rules.data.age[key])
		var site:=workplace(key)
		var worker:={"id":0,"jobKind":"steelworks" if key=="polytechnic" else "airfield" if key=="airfield" else "unemployed","job":[5.,9.]}
		var life:={"people":[worker],"square":[0,0]}
		Daily.collect(life,{},[site],age-1)
		check(not life.places.has(key),"No early visit to "+key)
		site.assigned=0.
		Daily.collect(life,{},[site],age)
		check(not life.places.has(key),"Staff are required at "+key)
		site.assigned=2.
		Daily.collect(life,{},[site],age)
		var now:=680. if key=="observatory" else 350.
		var routine:Dictionary={"activity":"work"} if key=="airfield" else base
		var visit:=Daily.plan(worker,life,now,routine,Vector2.ZERO)
		check(visit.activity==venues[key] and visit.has("civicCenter"),"Period visit to "+key)
		check(Life.LABELS.has(visit.activity) and Art.STUDY_PROPS.has(visit.activity),"Visitor label and held object for "+key)
		var saved:Dictionary=JSON.parse_string(JSON.stringify(life))
		var restored:=Daily.plan(saved.people[0],saved,now,routine,Vector2.ZERO)
		check(visit.goal.is_equal_approx(restored.goal),"Saved visit to "+key)
		worker.adultAt=9999.
		check(Daily.plan(worker,life,now,base,Vector2.ZERO)==base,"Children stay on their own schedule")
		worker.adultAt=-1.
		check(Daily.plan(worker,life,now,{"activity":"panic"},Vector2.ZERO).activity=="panic","Threats take priority")
	var roster:={"square":[0,0],"people":[]}
	for i in 12:roster.people.append({"id":i+12})
	Daily.collect(roster,{},[workplace("printer")],4)
	var goals:={}
	for person:Dictionary in roster.people:
		var result:=Daily.plan(person,roster,350.,base,Vector2.ZERO)
		if result.activity!="broadsheet":continue
		check(not goals.has(result.goal),"No visitors standing on top of each other")
		goals[result.goal]=true
	check(goals.size()==6,"Limit a single doorway to six visitors")
	roster.raining=true
	check(Daily.plan(roster.people[0],roster,350.,base,Vector2.ZERO).activity=="shelter","Shelter in rain")
	var school:=town(1,0)
	school.economy.buildings.append(workplace("high_school"))
	var learning:=Residents.prepare(school,0.,5)
	check(not learning.secondarySchool.is_empty(),"Secondary school serves the city")
	var pupil:={"id":0,"phase":0.,"adultAt":1440.,"jobKind":"child"}
	check(Residents.routine(pupil,learning,350.).activity=="learn","Afternoon secondary class")
	check(Residents.routine(pupil,learning,450.).activity=="play","Afternoon class ends")
	pupil.adultAt=12000.
	check(Residents.routine(pupil,learning,350.).activity=="play","Young children do not attend secondary school")
	var evening:=Residents.Shifts.offset("powerplant",1)
	var roster_hours:={"workPhases":{"powerplant":[0.,evening]}}
	check(evening==480. and Residents.Shifts.available(roster_hours,"powerplant",1440.,1440.)==480.,"Two plant shifts retain the same daily production hours")
	var station_worker:={"id":2,"jobKind":"railstation","job":[3.,7.]}
	Daily.collect(roster,{},[workplace("railstation")],5)
	roster.raining=false
	var shift:=Daily.plan(station_worker,roster,350.,{"activity":"work"},Vector2.ZERO)
	check(shift.activity=="rail_parcel" and shift.face==Vector2(3,7),"Porter keeps the assigned station")

func occupations()->void:
	var city:=town(1,0)
	city.familyAccounts={"0":{"gold":20.}}
	for kind:String in ["silk_weaver","printer","engineworks","electronics_factory","laboratory"]:
		var shop:=workplace(kind)
		var sites:={Vector2i.ZERO:shop}
		var worker:={"id":0,"familyId":0,"jobKind":kind,"job":[0,0]}
		city.reviewEra=int(Daily.Rules.data.age[kind])
		for i in 8:Family.work(worker,city,worker.job,sites,false)
		check(worker.profession==Family.Skills[kind] and shop.skillBonus>0.,"Learn "+kind+" through work")
		var apprentice:={"id":1,"familyId":0,"jobKind":kind,"job":[0,0]}
		worker.practice[kind]=30
		var teachers:=Family.teachers([worker,apprentice],sites,["apprenticeship"])
		check(teachers.has(Vector2i.ZERO),"Qualified worker can mentor at "+kind)
		shop.disabled=true
		Family.work(worker,city,worker.job,sites,false)
		check(worker.wage==0. and worker.profession=="Unemployed" and worker.practice[kind]==30,"No wages or practice at closed "+kind)
	var dynasty:={"holdings":1,"nobleHouse":true,"gold":3.}
	check(Society.social_class(dynasty,4)=="Landed elite" and Society.social_class(dynasty,5)=="Poor","An old title does not guarantee industrial income")
	check(Society.label("Landed elite",6)!=Society.label("Landed elite",3),"Modern owners have their own social title")

func purchases()->void:
	for age in range(3,7):
		var city:=town(1,0)
		var realm:Dictionary=city.economy.realms[0]
		var item:String=["silkcloth","tea","chocolate","electronics"][age-3]
		realm.resources[item]=4.
		city.localQuotes={item:2.}
		city.reviewTime=100.
		city.reviewEra=age-1
		var wallet:={"gold":50.}
		Society.order(city,realm,wallet,.3)
		check(not wallet.has("lastExtra"),"No early purchase of "+item)
		city.reviewEra=age
		Society.order(city,realm,wallet,.3)
		check(wallet.get("lastExtra",{}).get("good")==item and float(realm.get("accessSeconds",{}).get(item,0))>0.,"Actual household use of "+item)
		check(is_equal_approx(float(wallet.gold)+float(realm.resources.gold),125.) and is_equal_approx(float(realm.resources[item]),3.98),"Transfer gold and consume "+item+" once")
		var loaded:Dictionary=JSON.parse_string(JSON.stringify(wallet))
		Society.order(city,realm,loaded,.3)
		check(loaded.gold==wallet.gold,"A reload does not repeat the purchase")
		city.reviewTime=440.
		realm.resources[item]=.4
		Society.order(city,realm,wallet,.3)
		check(realm.resources[item]==.4,"Preserve the market reserve of "+item)

func props()->void:
	for key:String in Art.STUDY_PROPS.values():
		var model:=Art.study_mesh(key)
		check(model.get_surface_count()==1 and model.get_aabb().size.x>.25 and is_same(model,Art.study_mesh(key)),"Cached single-surface prop "+key)
	var root_node:=Node3D.new()
	for age in range(3,7):
		var prop:=Art.vessel(root_node,"cup",age)
		check(prop.mesh!=Art.vessel(root_node,"cup",age-1).mesh,"New drinking vessel by era")
	root_node.free()

func _initialize()->void:
	visits()
	occupations()
	purchases()
	props()
	print("LATE_SOCIETY %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
