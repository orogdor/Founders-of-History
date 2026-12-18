extends RefCounted

const Relations=preload("res://scripts/diplomacy_rules.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const District=preload("res://scripts/district_context.gd")
const Move=preload("res://scripts/world_movement.gd")
const Culture=preload("res://scripts/city_culture.gd")
const Economy=preload("res://scripts/economy_rules.gd")

static func tick(state:Dictionary,dt:float,path:Callable,passable:Callable)->void:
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
	var realm:Dictionary=city.economy.realms[city.team]
	var now:=float(state.time)
	city.reviewTime=now
	city.reviewEra=int(state.ages[city.team])
	var sites:Array=District.all_buildings(city)
	var care:=false
	var well:=false
	var walls:=0
	var jobs:=0.
	for b:Dictionary in sites:
		if b.get("disabled",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		if b.type in ["stonewall","palisade","reinforced_wall","gatehouse","keep","stonetower"]:walls+=1
		if b.get("shopClosed",false):continue
		jobs+=maxf(0.,float(Economy.DATA.data.buildings.get(b.type,{}).get("workers",0))-float(b.get("assigned",0)))
		if float(b.get("assigned",0))<=0:continue
		if b.type=="infirmary":care=true
		if b.type=="well":well=true
	city.vacancies=jobs
	var siege:bool=city.get("besieged",false)
	city.warWeariness=clampf(float(city.get("warWeariness",0))+(3. if siege else -1.),0.,24.)
	var risk:=0.
	if realm.get("waterShortage",false):risk+=3.
	if realm.get("housingShortage",false):risk+=1.
	if siege:
		risk+=1. if well else 3.
		city.warWeariness=maxf(0.,city.warWeariness-minf(1.5,walls*.25))
	# Exposure is consumed once. Sanitation and staffed care shorten outbreaks.
	if city.erase("exposure"):risk+=4.
	city.illness=clampf(float(city.get("illness",0))+risk-1.-(3. if care else 0.),0.,18.)
	var sick:=int(city.get("sickWorkers",0))
	city.sickWorkers=floori(float(realm.pop)*float(city.illness)/65.)
	if sick==0 and city.sickWorkers>0:Supply.record(city,now,TranslationServer.translate("Fever has spread. Staff an infirmary and secure clean water."))
	if sick>0 and city.sickWorkers==0:Supply.record(city,now,TranslationServer.translate("Residents have recovered from the fever."))
	if city.get("besieged",false) and not city.get("siegeLast",false):Supply.record(city,now,TranslationServer.translate("Enemy troops surround the town. Keep the wells staffed."))
	city.siegeLast=siege
	var safe:bool=not siege and city.sickWorkers==0 and not realm.get("needsShortage",false)
	var happiness:=float(city.get("wellbeing",{}).get("happiness",60))
	city.appeal=happiness+minf(12.,jobs*2.)-city.warWeariness-(25. if not safe else 0.)
	if int(city.team)>0:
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

static func migrate(state:Dictionary,source:Dictionary,path:Callable)->void:
	if float(source.get("nextDeparture",0))>float(state.time):return
	var realm:Dictionary=source.economy.realms[source.team]
	if realm.pop<9:return
	var refugee:bool=source.get("besieged",false) or float(source.get("displacedUntil",0))>float(state.time)
	var pressure:bool=refugee or realm.get("needsShortage",false) or realm.get("housingShortage",false)
	var best:=float(source.appeal)+(-20. if refugee else 0. if pressure else 14.)
	var destination:Dictionary={}
	for town:Dictionary in state.cities:
		if town.team!=source.team or town.id==source.id or town.get("besieged",false):continue
		var other:Dictionary=town.economy.realms[town.team]
		if other.get("needsShortage",false) or float(other.get("housingCapacity",0))<=other.pop+int(town.get("incomingPeople",0)):continue
		if not pressure and town.vacancies<1.:continue
		var score:=float(town.appeal)-Supply.distance(source,town)
		if score>best:
			best=score
			destination=town
	if destination.is_empty():return
	var life:=Residents.prepare(source,state.time,state.ages[source.team])
	var members:={}
	for p:Dictionary in life.people:
		if not members.has(int(p.familyId)):members[int(p.familyId)]=[]
		members[int(p.familyId)].append(p)
	var receiving:Dictionary=destination.economy.realms[destination.team]
	var beds:=floori(float(receiving.housingCapacity)-float(receiving.pop))-int(destination.get("incomingPeople",0))
	var owners:={}
	for b:Dictionary in District.all_buildings(source):
		if b.has("ownerFamily") and b.get("tenure")!="rented":owners[str(b.ownerFamily)]=true
	owners[str(source.get("exchange",{}).get("family",""))]=true
	for person:Dictionary in life.people:
		var id:=str(int(person.familyId))
		var group:Array=members[int(person.familyId)]
		if group.size()>beds or realm.pop-group.size()<6 or owners.has(id) or Residents.Families.child(person,state.time):continue
		if not pressure and group.any(func(member):return not member.get("job",[]).is_empty()):continue
		if not pressure and group.size()>ceili(destination.vacancies):continue
		var wallet:Dictionary=source.get("familyAccounts",{}).get(id,{})
		if wallet.get("materialInTransit",false) or float(wallet.get("debt",0))+float(wallet.get("housingDebt",0))>0:continue
		var route:Variant=path.call(source,destination,source.team)
		if not route is Array or route.is_empty():return
		if not state.has("migrants"):state.migrants=[]
		state.nextMigrant=int(state.get("nextMigrant",0))+1
		state.migrants.append({"id":state.nextMigrant,"c":source.c,"r":source.r,"team":source.team,"from":source.id,"to":destination.id,"path":route,"person":person,"household":group,"wallet":wallet,"refugee":refugee})
		destination.incomingPeople=int(destination.get("incomingPeople",0))+group.size()
		source.get("familyAccounts",{}).erase(id)
		for member:Dictionary in group:life.people.erase(member)
		life.layoutAt=-1.
		realm.pop-=group.size()
		source.economy.pop=realm.pop
		source.nextDeparture=float(state.time)+(180. if refugee else 600.)
		Supply.record(source,state.time,TranslationServer.translate("%s fled to %s.")%[person.givenName,destination.name] if refugee else TranslationServer.translate("%s left for work in %s.")%[person.givenName,destination.name])
		return

static func journeys(state:Dictionary,dt:float,passable:Callable,path:Callable)->void:
	for traveller:Dictionary in state.get("migrants",[]).duplicate():
		var group:Array=traveller.get("household",[traveller.person])
		var target:Dictionary={}
		for town:Dictionary in state.cities:
			if town.id==traveller.to:target=town
		if target.is_empty() or target.team!=traveller.team or (not traveller.path.is_empty() and not passable.call(traveller.path[0])):
			if float(traveller.get("retry",0))>float(state.time):continue
			traveller.retry=float(state.time)+60.
			var refuge:=Relations.capital(state,traveller.team)
			if refuge.is_empty():continue
			var route:Variant=path.call(traveller,refuge,traveller.team)
			if not route is Array:continue
			if not target.is_empty():target.incomingPeople=maxi(0,int(target.get("incomingPeople",0))-group.size())
			target=refuge
			target.incomingPeople=int(target.get("incomingPeople",0))+group.size()
			traveller.to=target.id
			traveller.path=route
		Move.advance_settler(traveller,dt,false,Callable(),Callable(),passable)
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
				"adultAt":member.get("adultAt",-1.),"practice":member.get("practice",{}),
				"phase":member.phase,"activity":"home","at":state.time,
				"x":life.square[0],"z":life.square[1],"origin":traveller.from}
			for parent in member.get("parents",[]):
				if remap.has(int(parent)):newcomer.parents.append(remap[int(parent)])
			life.people.append(newcomer)
		life.layoutAt=-1.
		target.economy.realms[target.team].pop+=group.size()
		target.economy.pop=target.economy.realms[target.team].pop
		if not target.has("familyAccounts"):target.familyAccounts={}
		if not traveller.wallet.is_empty():target.familyAccounts[str(id)]=traveller.wallet
		target.incomingPeople=maxi(0,int(target.get("incomingPeople",0))-group.size())
		Supply.record(target,state.time,TranslationServer.translate("%s arrived and found shelter.")%person.givenName)
		state.migrants.erase(traveller)
