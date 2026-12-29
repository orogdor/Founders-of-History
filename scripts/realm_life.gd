extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Health=preload("res://scripts/town_health.gd")
const Relations=preload("res://scripts/diplomacy_rules.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const District=preload("res://scripts/district_context.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Move=preload("res://scripts/world_movement.gd")
const Culture=preload("res://scripts/city_culture.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Society=preload("res://scripts/town_society.gd")

static func tick(state:Dictionary,dt:float,path:Callable,passable:Callable)->void:
	Aside.breathe()
	if dt<=0 or state.cities.is_empty():return
	state.realmClock=float(state.get("realmClock",0))+dt
	while state.realmClock>=60.:
		state.realmClock-=60.
		Relations.review_realms(state)
		Supply.review(state,path)
		for town:Dictionary in state.cities:review(state,town)
		for town:Dictionary in state.cities:migrate(state,town,path)
	Supply.advance(state,dt,path,passable)
	journeys(state,dt,passable,path)

static func review(state:Dictionary,city:Dictionary)->void:
	Aside.breathe()
	var realm:Dictionary=city.economy.realms[city.team]
	var now:=float(state.time)
	city.reviewTime=now
	city.reviewEra=int(state.ages[city.team])
	var sites:Array=District.all_buildings(city)
	if sites.any(func(b):return b.type=="road_depot"):
		preload("res://scripts/world_roads.gd").maintain(state,city)
	var care:=false
	var well:=false
	var walls:=0
	var jobs:=0.
	var openings:={}
	for b:Dictionary in sites:
		if b.get("disabled",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		if b.type in ["stonewall","palisade","reinforced_wall","gatehouse","keep","stonetower"]:walls+=1
		if b.get("shopClosed",false):continue
		var capacity:=float(Economy.DATA.data.buildings.get(b.type,{}).get("workers",0))
		var available:=maxf(0.,minf(capacity,float(b.get("workerLimit",capacity)))-float(b.get("assigned",0)))
		jobs+=available
		if available>=.5 and b.type in preload("res://scripts/household_life.gd").Trades:
			openings[b.type]=float(openings.get(b.type,0))+available
		if float(b.get("assigned",0))<=0:continue
		if b.type=="infirmary":care=true
		if b.type=="well":well=true
	city.vacancies=jobs
	city.craftOpenings=openings
	var siege:bool=city.get("besieged",false)
	city.warWeariness=clampf(float(city.get("warWeariness",0))+(3. if siege else -1.),0.,24.)
	var risk:=0.
	if realm.get("waterShortage",false):risk+=3.
	# A short wait for a house should not start a fever. A persistently
	# crowded settlement without a local water source is more exposed.
	var overcrowded:bool=realm.get("housingShortage",false)
	city.crowdedMinutes=int(city.get("crowdedMinutes",0))+1 if overcrowded else 0
	if overcrowded:
		risk+=1.
		if city.crowdedMinutes>=4 and city.get("waterFetchFarV280",false) and not well:risk+=1.
	if siege:
		risk+=1. if well else 3.
		city.warWeariness=maxf(0.,city.warWeariness-minf(1.5,walls*.25))
	# Exposure is consumed once. Sanitation and staffed care shorten outbreaks.
	Health.respond(city,now)
	var precautions:=Health.active(city,now)
	if city.erase("exposure"):risk+=2. if precautions else 4.
	city.illness=clampf(float(city.get("illness",0))+risk-1.-(3. if care else 0.)-(1.5 if precautions else 0.),0.,18.)
	var sick:=int(city.get("sickWorkers",0))
	city.sickWorkers=floori(float(realm.pop)*float(city.illness)/65.)
	if sick==0 and city.sickWorkers>0:Supply.record(city,now,TranslationServer.translate("Fever has spread. Boil water and staff the wells."))
	if sick>0 and city.sickWorkers==0:Supply.record(city,now,TranslationServer.translate("Residents have recovered from the fever."))
	if city.get("besieged",false) and not city.get("siegeLast",false):Supply.record(city,now,TranslationServer.translate("Enemy troops surround the town. Keep the wells staffed."))
	city.siegeLast=siege
	var safe:bool=not siege and city.sickWorkers==0 and not realm.get("needsShortage",false)
	var happiness:=float(city.get("wellbeing",{}).get("happiness",60))
	var reliability:=clampf(float(city.get("payReliability",1.)),0.,1.)
	var notice:=Society.review(city,now,happiness,reliability)
	if not notice.is_empty():Supply.record(city,now,notice)
	var unrest:=Society.stage(city)
	city.appeal=happiness+(10. if city.get("townPolicy","")=="shelter" else 0.)-18.*float(city.get("resistance",0.))+minf(12.,jobs*2.)*reliability-city.warWeariness-(25. if not safe else 0.)-10.*(1.-reliability)-6.*unrest+float(city.get("villageAppeal",0.))
	if int(city.team)>0:
		if unrest>0 and now>=float(city.get("reliefUntil",0.)):
			var relief:=Society.AID*Society.recipients(city).size()
			if relief>0. and float(realm.resources.get("gold",0))-relief>=maxf(30.,float(city.get("treasuryReserve",0)))+float(city.get("wagesPaid",0)):
				var helped:=Society.relieve(city,now)
				if helped>0:Supply.record(city,now,TranslationServer.translate("The council paid relief to %d families.")%helped)
		var border:=false
		for rival:Dictionary in state.cities:
			if city.team==rival.team or Supply.distance(city,rival)>10:continue
			if state.explored[city.team].has("%d:%d"%[rival.c,rival.r]):border=true
		city.frontier=border
		city.redistributes=preload("res://scripts/trade_policy.gd").hub(state,city)
		city.laborPriority="supplies" if realm.get("needsShortage",false) else "defense" if siege or border and city.get("rulerOutlook")=="Defender" else "building" if city.get("rulerOutlook")=="Builder" else "balanced"
	if safe and happiness>=70. and float(realm.resources.get("gold",0))>60. and now>=float(city.get("nextCelebration",900.)):
		var era:=int(state.ages[city.team])
		var tournament:bool=era>=3 and int(city.team)>0 and sites.any(func(b):return b.type=="barracks" and b.get("ready",false) and not b.get("disabled",false) and b.get("hp",0)>0)
		if int(city.team)>0 and Culture.reason_fair(city,sites).is_empty():
			Culture.host_fair(city,sites,era,now,{})
		if float(city.get("cultureV1",{}).get("fairLeft",0))>0.:
			city.nextCelebration=now+1200.
			city.celebrationUntil=now+180.
			if tournament:
				var contenders:Array=state.armies.filter(func(a):return a.team==city.team and Supply.distance(a,city)==0 and not Supply.troops(state,a).is_empty())
				if contenders.is_empty():tournament=false
				else:
					var victor:Dictionary=contenders[posmod(int(city.id)+floori(now/60.),contenders.size())]
					victor.xp=float(victor.get("xp",0))+15.
					preload("res://scripts/army_experience.gd").sync_army_stats(state,victor)
			Supply.record(city,now,TranslationServer.translate("A tournament draws crowds to the market.") if tournament else TranslationServer.translate("The town is celebrating a market fair."))
	for person:Dictionary in city.get("residentLife",{}).get("people",[]):
		var title:=str(person.get("profession",""))
		var renowned:bool=title=="Master" or (title=="Merchant" and person.get("means")=="Prosperous")
		if renowned and not person.get("renowned",false):
			person.renowned=true
			Supply.record(city,now,TranslationServer.translate("%s is now a renowned %s.")%[person.givenName,TranslationServer.translate(title)])

# The right craft at a working shop may outweigh a few extra tiles of
# travel. A family gets this advantage once, not once per relative.
static func skill_match(group:Array,town:Dictionary)->float:
	var openings:Dictionary=town.get("craftOpenings",{})
	if openings.is_empty():return 0.
	var skill:=0
	for person:Dictionary in group:
		for kind:String in person.get("practice",{}):
			if float(openings.get(kind,0))>=.5:skill=maxi(skill,int(person.practice[kind]))
	return minf(8.,float(skill)*.5)*clampf(float(town.get("payReliability",1.)),0.,1.)

# A settled worker changes towns only for a genuine opening in a learned
# trade or a substantial improvement in pay reliability after missed wages.
static func better_work(group:Array,source:Dictionary,town:Dictionary)->bool:
	var reliability:=float(town.get("payReliability",1.))
	if reliability<.75:return false
	for member:Dictionary in group:
		if float(member.get("wageGap",0))>.1 and reliability-float(source.get("payReliability",1.))>=.25:return true
		for craft:String in member.get("practice",{}):
			if craft==member.get("jobKind","") or int(member.practice[craft])<8:continue
			if float(town.get("craftOpenings",{}).get(craft,0))>=.5:return true
	return false

static func migrate(state:Dictionary,source:Dictionary,path:Callable)->void:
	Aside.breathe()
	if float(source.get("nextDeparture",0))>float(state.time):return
	var realm:Dictionary=source.economy.realms[source.team]
	if realm.pop<9:return
	var refugee:bool=source.get("besieged",false) or float(source.get("displacedUntil",0))>float(state.time)
	var pressure:bool=refugee or realm.get("needsShortage",false) or realm.get("housingShortage",false) or Society.stage(source)>=2
	var threshold:=float(source.appeal)+(-20. if refugee else 0. if pressure else 14.)
	var destinations:=[]
	var booked:={}
	for party:Dictionary in state.get("migrants",[]):
		if not party.get("reserved",true):continue
		var target:=int(party.to)
		booked[target]=int(booked.get(target,0))+int(party.get("workers",0))
	for town:Dictionary in state.cities:
		if town.team!=source.team or town.id==source.id or town.get("besieged",false) or Society.stage(town)>=2:continue
		var other:Dictionary=town.economy.realms[town.team]
		if other.get("needsShortage",false) or float(other.get("housingCapacity",0))<=other.pop+int(town.get("incomingPeople",0)):continue
		var available:=float(town.vacancies)-int(booked.get(int(town.id),0))
		if not pressure and available<1.:continue
		var score:=float(town.appeal)-Supply.distance(source,town)
		if score+16.>threshold:
			destinations.append({"town":town,"score":score,"jobs":available,"beds":floori(float(other.housingCapacity)-float(other.pop))-int(town.get("incomingPeople",0))})
	if destinations.is_empty():return
	destinations.sort_custom(func(a,b):return a.score>b.score)
	var life:=Residents.prepare(source,state.time,state.ages[source.team])
	var members:={}
	for p:Dictionary in life.people:
		if not members.has(int(p.familyId)):members[int(p.familyId)]=[]
		members[int(p.familyId)].append(p)
	var owners:={}
	for b:Dictionary in District.all_buildings(source):
		if b.has("ownerFamily") and b.get("tenure")!="rented":owners[str(b.ownerFamily)]=true
	owners[str(source.get("exchange",{}).get("family",""))]=true
	var checked:={}
	for person:Dictionary in life.people:
		var id:=str(int(person.familyId))
		var group:Array=members[int(person.familyId)]
		if checked.has(id) or realm.pop-group.size()<6 or owners.has(id) or Residents.Families.child(person,state.time):continue
		checked[id]=true
		if not pressure and group.any(func(member):return float(member.get("settledUntil",0))>float(state.time)):continue
		var employed:=group.any(func(member):return not member.get("job",[]).is_empty())
		var wallet:Dictionary=source.get("familyAccounts",{}).get(id,{})
		if wallet.get("materialInTransit",false) or float(wallet.get("debt",0))+float(wallet.get("housingDebt",0))>0:continue
		# A more attractive but unreachable destination must not prevent
		# migration to a connected town. Route at most once per candidate.
		var destination:Dictionary={}
		var route:Array=[]
		var adults:=group.filter(func(p):return not Residents.Families.child(p,state.time)).size()
		var best:=threshold
		for choice:Dictionary in destinations:
			if float(choice.score)+16.<=best:break
			if group.size()>choice.beds or (not pressure and adults>floori(choice.jobs)):continue
			var offer:=not pressure and better_work(group,source,choice.town)
			if not pressure and employed and not offer:continue
			var score:=float(choice.score)+skill_match(group,choice.town)+(8. if offer else 0.)
			if score<=best:continue
			if not choice.has("route"):choice.route=path.call(source,choice.town,source.team)
			if not choice.route is Array or choice.route.is_empty():continue
			destination=choice.town
			route=choice.route
			best=score
		if destination.is_empty():continue
		if not state.has("migrants"):state.migrants=[]
		state.nextMigrant=int(state.get("nextMigrant",0))+1
		state.migrants.append({"id":state.nextMigrant,"c":source.c,"r":source.r,"team":source.team,"from":source.id,"to":destination.id,"path":route,"person":person,"household":group,"wallet":wallet,"refugee":refugee,"workers":adults})
		destination.incomingPeople=int(destination.get("incomingPeople",0))+group.size()
		source.get("familyAccounts",{}).erase(id)
		for member:Dictionary in group:life.people.erase(member)
		life.layoutAt=-1.
		realm.pop-=group.size()
		source.economy.pop=realm.pop
		source.nextDeparture=float(state.time)+(180. if refugee else 600.)
		var news:=TranslationServer.translate("%s left for work in %s.")
		if refugee:news=TranslationServer.translate("%s fled to %s.")
		elif pressure:news=TranslationServer.translate("%s left for better living conditions in %s.")
		else:source.workDepartures=int(source.get("workDepartures",0))+group.size()
		Supply.record(source,state.time,news%[person.givenName,destination.name])
		return

# Redirect a household when a siege, loss of housing or change of ruler
# invalidates its booking. Release beds exactly once, even after reloading.
static func find_refuge(state:Dictionary,traveller:Dictionary,old:Dictionary,size:int,path:Callable,passable:Callable)->bool:
	Aside.breathe()
	var reachable:=[]
	for town:Dictionary in state.cities:
		if town.team!=traveller.team or town.get("besieged",false):continue
		var realm:Dictionary=town.economy.realms[town.team]
		if realm.get("needsShortage",false):continue
		var booked:=int(town.get("incomingPeople",0))
		if is_same(town,old) and traveller.get("reserved",true):booked=maxi(0,booked-size)
		if float(realm.get("housingCapacity",0))-float(realm.pop)<booked+size:continue
		reachable.append(town)
	reachable.sort_custom(func(a,b):return Supply.distance(traveller,a)<Supply.distance(traveller,b))
	for town:Dictionary in reachable:
		var arrived:=Supply.distance(traveller,town)==0
		var route:Variant=[] if arrived else path.call(traveller,town,traveller.team)
		if not arrived and (not route is Array or route.is_empty() or not passable.call(route[0])):continue
		if not old.is_empty() and traveller.get("reserved",true):old.incomingPeople=maxi(0,int(old.get("incomingPeople",0))-size)
		town.incomingPeople=int(town.get("incomingPeople",0))+size
		traveller.reserved=true
		traveller.to=town.id
		traveller.path=route
		traveller.travelClock=0.
		traveller.travelDuration=0.
		traveller.erase("retry")
		return true
	return false

static func journeys(state:Dictionary,dt:float,passable:Callable,path:Callable)->void:
	Aside.breathe()
	for traveller:Dictionary in state.get("migrants",[]).duplicate():
		var group:Array=traveller.get("household",[traveller.person])
		var target:Dictionary={}
		for town:Dictionary in state.cities:
			if town.id==traveller.to:target=town
		var unsafe:bool=target.is_empty() or target.team!=traveller.team or target.get("besieged",false)
		if not unsafe:
			var realm:Dictionary=target.economy.realms[target.team]
			unsafe=float(realm.get("housingCapacity",INF))<float(realm.pop)+int(target.get("incomingPeople",0))
		if unsafe and traveller.get("reserved",true):
			if not target.is_empty():target.incomingPeople=maxi(0,int(target.get("incomingPeople",0))-group.size())
			traveller.reserved=false
		var blocked:bool=not traveller.path.is_empty() and not passable.call(traveller.path[0])
		if unsafe or blocked or not traveller.get("reserved",true) or (traveller.path.is_empty() and Supply.distance(traveller,target)!=0):
			if float(traveller.get("retry",0))>float(state.time):continue
			traveller.retry=float(state.time)+60.
			if not find_refuge(state,traveller,target,group.size(),path,passable):continue
			for town:Dictionary in state.cities:
				if town.id==traveller.to:target=town;break
		Move.advance_settler(traveller,dt,false,func(a,b):return Roads.road_boost(state,a,b,state.time),func(a,b):Roads.record_step(state,a,b,"settler",state.time),passable)
		if not traveller.path.is_empty() or Supply.distance(traveller,target)!=0:continue
		var life:=Residents.prepare(target,state.time,state.ages[target.team])
		var person:Dictionary=traveller.person
		# Resident identifiers are local to each town. Rebind relatives as
		# a group so a local stranger cannot become a child's parent.
		var remap:={}
		for member:Dictionary in group:
			remap[int(member.id)]=int(life.nextId)
			life.nextId+=1
		var id:=int(remap[int(person.id)])
		for member:Dictionary in group:
			var newcomer:={"id":remap[int(member.id)],"givenName":member.givenName,"familyId":id,
				"partnerId":remap.get(int(member.get("partnerId",-1)),-1),"parents":[],
				"adultAt":member.get("adultAt",-1.),"practice":member.get("practice",{}),"renowned":member.get("renowned",false),
				"phase":member.phase,"activity":"home","at":state.time,
				"x":life.square[0],"z":life.square[1],"origin":traveller.from,"settledUntil":float(state.time)+1200.}
			if member.has("means"):newcomer.means=member.means
			for parent in member.get("parents",[]):
				if remap.has(int(parent)):newcomer.parents.append(remap[int(parent)])
			life.people.append(newcomer)
		life.layoutAt=-1.
		target.economy.realms[target.team].pop+=group.size()
		target.economy.pop=target.economy.realms[target.team].pop
		if not target.has("familyAccounts"):target.familyAccounts={}
		if not traveller.wallet.is_empty():target.familyAccounts[str(id)]=traveller.wallet
		target.incomingPeople=maxi(0,int(target.get("incomingPeople",0))-group.size())
		target.migrantArrivals=int(target.get("migrantArrivals",0))+group.size()
		Supply.record(target,state.time,TranslationServer.translate("%s arrived and found shelter.")%person.givenName)
		state.migrants.erase(traveller)
