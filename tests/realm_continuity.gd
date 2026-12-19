extends "res://tests/living_realms.gd"
## Connected campaigns. Reuse the same towns and path fixtures as living_realms.

const Rural=preload("res://scripts/ai_rural.gd")
const Crews=preload("res://scripts/district_builders.gd")
const RoadNetwork=preload("res://scripts/world_roads.gd")

func site(kind:String)->Dictionary:
	return {"type":kind,"team":1,"ready":true,"assigned":1.,"hp":100.,"x":1.,"z":1.}

func village_services()->void:
	var s:=world()
	var c:Dictionary=s.cities[1]
	var stock:Dictionary=c.economy.realms[1].resources
	stock.stone=21.
	var hamlet:={"c":5,"r":5,"economy":{"buildings":[site("house"),site("farm"),site("house")]}}
	c.districts["5:5"]=hamlet
	check(Rural.village_kind(c,hamlet).is_empty(),"Unplanted farmstead cannot support families")
	check(Rural.county_capacity(hamlet)==2,"Housing leaves room for crops and a village service")
	var buildings:Array=hamlet.economy.buildings
	buildings.append(site("field"))
	check(Rural.village_kind(c,hamlet)=="Farming village","Planted farmstead becomes a village")
	hamlet.team=0
	hamlet.villageWork=true
	check(not Rural.public_field(hamlet,0),"Player controls every field on player land")
	hamlet.team=1
	check(Rural.public_field(hamlet,0) and not Rural.public_field(hamlet,1),"Only the first district field is publicly commissioned")
	buildings[3].ready=false
	buildings[3].materialsTotal=3.
	check(Rural.committed_site(hamlet,buildings[1]) and Rural.village_kind(c,hamlet).is_empty(),"A paid field allows home planning before harvest, not a phantom village")
	buildings[3].ready=true
	buildings[3].hp=0.
	buildings.append(site("well"))
	check(Rural.village_kind(c,hamlet).is_empty(),"A well alone does not replace a lost harvest")
	buildings[3].hp=100.
	check(Rural.county_capacity(hamlet)==0,"Three working sites still respect the county limit")
	buildings.pop_back()
	check("road_depot" not in Rural.service_choices(hamlet,stock,30.,0),"No Bronze road workshop in Stone Age")
	check("road_depot" in Rural.service_choices(hamlet,stock,30.,1),"Road workshop available for planning after Stone Age")
	c.villagePlan=true
	var far:={"c":7,"r":5}
	check(Rural.defer_distant(c,far,"fisher",0),"Finish nearby hamlets before distant fisheries")
	c.economy.realms[1].foodShortage=true
	check(not Rural.defer_distant(c,far,"fisher",0),"A food crisis overrides the development plan")
	c.economy.realms[1].foodShortage=false
	buildings.append(site("road_depot"))
	check(RoadNetwork.maintain(s,c)==0 and stock.stone==21.,"Roads need a real trail")
	var next:={"c":6,"r":5}
	s.research=[{},{},{}]
	var workshop:Dictionary=buildings.back()
	LaborAllocation.allocate(s,c)
	check(workshop.assigned==0.,"Release the worker when no route needs maintenance")
	RoadNetwork.record_step(s,hamlet,next,"caravan",s.time)
	LaborAllocation.allocate(s,c)
	check(workshop.assigned>=.5,"Assign a worker to the district where the actual road is located")
	s.time+=180.
	check(RoadNetwork.maintain(s,c)==1 and stock.stone==20. and RoadNetwork.road_boost(s,hamlet,next,s.time)>1.,"One stone turns a used path into a road")
	check(RoadNetwork.maintain(s,c)==0 and stock.stone==20.,"Do not bill twice")
	s.time+=180.
	buildings.back().assigned=0.
	check(RoadNetwork.maintain(s,c)==0,"No road work without staff")
	var pending:=site("hunter")
	pending.ready=false
	pending.materialsTotal=23.
	hamlet.villageWork=true
	check(Rural.committed_site(hamlet,pending) and not Rural.active_site(hamlet,pending),"A paid project permits surveying but does not count as a working village")
	pending.deliveryRetryAfter=500.
	check(not Rural.committed_site(hamlet,pending),"Do not commit to blocked sites")
	var workers:=[{"materialLoad":12.,"job":"5:5:1"},{"materialLoad":0.,"c":3,"r":5},{"materialLoad":0.,"c":6,"r":5}]
	var choices:=[0,0,0]
	var jobs:=[{"ctx":hamlet,"index":1,"building":{"materialsRemaining":12.}},{"ctx":far,"index":1,"building":{"materialsRemaining":12.}}]
	Crews.route_spare_crews(c,jobs,workers,choices,{"5:5:1":0.,"7:5:1":12.})
	check(choices==[0,1,0] and workers[1].job=="7:5:1" and workers[0].materialLoad==12.,"Send the nearest idle worker for a different load")

const Trade=preload("res://scripts/world_merchants.gd")

func crisis_supplies()->void:
	var s:=world()
	var source:Dictionary=s.cities[1]
	var dest:=town(4,1)
	s.cities=[source,dest]
	s.shipments=[]
	var goods:Dictionary=source.economy.realms[1].resources
	goods.bread=18.
	goods.berries=6.
	var silo:Dictionary=dest.economy.realms[1].resources
	silo.bread=0.
	check(Trade.relief_needed(dest,{"bread":12.})==0.,"Committed food is already on the way")
	source.pantryReserve=7
	var package:=Trade.relief_load(s,source,dest,12.,40.,{})
	check(package=={"bread":3},"Food for the donor's seven-minute reserve stays home")
	source.pantryReserve=5
	source.supplyAgreements={"bread":{"source":4,"target":18.,"key":"bread"}}
	check(Trade.relief_load(s,source,dest,12.,40.,{"3/berries":4.})=={"berries":2},"No use of contracted or reserved goods")
	source.erase("supplyAgreements")
	source.besieged=true
	check(Trade.relief_load(s,source,dest,12.,40.,{}).is_empty(),"Besieged towns keep their stores")
	source.besieged=false
	check(Trade.plan(s,path)>0,"Domestic shipment leaves home")
	var deliveries:Array=s.shipments.filter(func(load):return load.get("relief",false))
	check(deliveries.size()==1,"A real cart carries the famine relief")
	if not deliveries.is_empty():
		var cargo:Dictionary=deliveries.front()
		var net:=9.-float(cargo.fees[0].goods.bread)
		check(is_equal_approx(goods.bread,18.-net) and silo.bread==0. and is_equal_approx(cargo.goods.bread,net) and cargo.purchaseGold==0.,"Dispatch pays the usual entry duty without crediting the destination")
		Trade.advance(s,cargo,600.,func(_t,_c):return true)
		Trade.receive(s,cargo)
		Trade.receive(s,cargo)
		check(is_equal_approx(silo.bread,net) and is_equal_approx(dest.reliefMeals,net) and is_equal_approx(goods.bread+silo.bread,18.),"Food credited once at unloading")
	var player:=town(5,0)
	player.economy.realms[0].resources.bread=0.
	check(Trade.relief_needed(player,{})==0.,"The ruler retains control of aid orders")
	var wallet:={"goods":{"wood":5.},"gold":0.}
	player.familyAccounts={"3":wallet}
	Market.review_prices(player,[])
	var initial:=Market.unit_price(player,"wood")
	Market.buy(player,"wood",2.)
	Market.review_prices(player,[])
	var recent:=Market.recent_purchases(player,"wood")
	check(recent.quantity==2. and is_equal_approx(recent.gold,2.*initial),"Local purchase totals use the paid price")
	check(Market.unit_price(player,"wood")>initial and player.localQuoteChange.wood>0.,"Real turnover influences subsequent demand")
	for i in 4:Market.review_prices(player,[])
	check(Market.recent_purchases(player,"wood").quantity==0. and player.marketHistory.size()==4,"Bounded demand history includes the active period")

func workshop_training()->void:
	var c:=town(1,1)
	var smith:=site("smith")
	smith.assigned=2.
	smith.tenure="private"
	smith.ownerFamily="4"
	c.familyAccounts={"4":{"gold":.65},"5":{"gold":0.},"6":{"gold":0.}}
	var master:={"id":5,"givenName":"Anne","familyId":5,"job":[2,1],"jobKind":"smith","practice":{"smith":30}}
	var novice:={"id":6,"givenName":"Jaan","familyId":6,"job":[2,1],"jobKind":"smith"}
	var sites:={Vector2i(2,1):smith}
	var people:=[novice,master]
	check(Family.teachers(people,sites,[]).is_empty(),"Teaching requires the apprenticeship discovery")
	var mentors:=Family.teachers(people,sites,["apprenticeship"])
	var bills:={}
	for p:Dictionary in people:Family.work(p,c,p.job,sites,false,mentors,bills)
	Family.pay_workers(c,bills)
	check(novice.practice.smith==2 and novice.mentorName=="Anne" and master.practice.smith==31,"A master teaches a novice at the same forge")
	check(is_equal_approx(master.wage,.425) and is_equal_approx(novice.wage,.225),"A cash shortage affects both workers proportionately")
	check(is_equal_approx(c.unfundedWages,.65) and is_zero_approx(c.familyAccounts["4"].gold) and is_equal_approx(c.wagesPaid,.65),"The same wage money is spent once")
	check(c.lessonsGiven==1 and is_equal_approx(c.payReliability,.875),"A lesson and a half-paid payroll change the town record")
	var trained:=novice.duplicate(true)
	trained.practice.smith=6
	Family.work(trained,c,trained.job,sites,false,mentors,{})
	check(trained.profession=="Artisan" and not trained.has("mentorName") and c.trainedArtisans==1,"Completing an apprenticeship removes the novice indicator")
	Family.work(trained,c,trained.job,sites,false,mentors,{})
	check(c.trainedArtisans==1,"A completed apprenticeship is recorded once")
	var hiring:={"craftOpenings":{"smith":2.},"payReliability":1.}
	check(Realm.skill_match([master,trained],hiring)==8.,"The craft match is capped for the whole family")
	hiring.payReliability=.5
	check(Realm.skill_match([master],hiring)==4.,"Unreliable wages make a vacancy less attractive")
	hiring.craftOpenings={"weaver":2.}
	check(Realm.skill_match([master],hiring)==0.,"Smithing skill does not fill a weaving vacancy")
	smith.shopClosed=true
	Family.work(novice,c,novice.job,sites,false,mentors)
	check(novice.wage==0. and novice.practice.smith==2 and not novice.has("mentorName"),"A suspended shop cannot teach or pay staff")
	var open:={"jobs":[[1,1],[9,9]],"jobKinds":["builder","smith"]}
	var taken:={}
	var others:=Family.match_crafts(people,open,taken)
	check(others.size()==1 and others[0].id==6 and master.job==[9,9] and taken.has(1),"Prior experience fills a matching opening first")

func resettlement()->void:
	var s:=world()
	var source:Dictionary=s.cities[0]
	source.appeal=10.
	source.besieged=true
	var closed:=town(8,0)
	closed.appeal=98.
	var next:=town(6,0)
	var last:=town(7,0)
	s.cities=[source,closed,next,last]
	var life:=Realm.Residents.prepare(source,s.time,1)
	for p:Dictionary in life.people:
		p.familyId=p.id
		p.partnerId=-1
		p.adultAt=-1.
		p.practice={"weaver":32}
		p.renowned=true
		source.familyAccounts[str(p.id)]={"gold":8.}
	var route:=func(a,b,team):return null if b.id==8 else path(a,b,team)
	Realm.migrate(s,source,route)
	check(next.get("incomingPeople",0)==1 and not closed.has("incomingPeople"),"An unreachable town does not block a second choice")
	next.besieged=true
	last.besieged=true
	Realm.journeys(s,1.,passable,route)
	check(next.incomingPeople==0 and s.migrants.size()==1 and not s.migrants[0].reserved,"A siege releases the abandoned reservation")
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(s))
	loaded.time+=65.
	loaded.cities[3].besieged=false
	Realm.journeys(loaded,1.,passable,route)
	var dest:Dictionary=loaded.cities[3]
	check(dest.incomingPeople==1 and loaded.cities[2].incomingPeople==0,"A new destination reserves a bed once after reload")
	for i in 12:Realm.journeys(loaded,90.,passable,route)
	check(loaded.migrants.is_empty() and dest.economy.realms[0].pop==11 and dest.incomingPeople==0,"No duplicated residents after diversion")
	var arrived:Dictionary=dest.residentLife.people.back()
	check(arrived.practice.weaver==32 and arrived.renowned and dest.familyAccounts[str(int(arrived.familyId))].gold==8.,"Savings and craft reputation survive migration")

func force(s:Dictionary,team:int,id:int,x:int,count:int,meals:float)->Dictionary:
	var army:={"id":id,"team":team,"c":x,"r":5,"path":[]}
	s.armies.append(army)
	for j in count:s.units.append({"team":team,"armyId":id,"kind":"slinger","hp":10.,"rations":meals})
	return army

func garrison_contracts()->void:
	var s:=world()
	var city:Dictionary=s.cities[0]
	var stock:Dictionary=city.economy.realms[0].resources
	stock.bread=9.
	city.familyAccounts={"4":{"goods":{"grain":10.},"gold":0.}}
	var seller:Dictionary=city.familyAccounts["4"]
	var army:=force(s,0,1,1,3,0.)
	Supply.review(s,path)
	check(seller.gold==0. and army.hungry==3 and stock.bread==9.,"No forced purchases for the player")
	city.armyFoodOrders=true
	city.residentLife={"people":[{"familyId":4},{"familyId":4}]}
	Supply.review(s,path)
	check(is_equal_approx(city.armyMealsBought,5.2) and is_equal_approx(seller.goods.grain*.7,1.8),"Keep three rounds for both sellers and convert grain into rations")
	check(is_equal_approx(seller.gold,city.armyFoodSpent) and is_equal_approx(stock.gold+seller.gold,75.) and is_equal_approx(stock.bread,9.),"Payment reaches the growers without touching the public pantry")
	check(army.hungry==0 and is_equal_approx(s.units[0].rations*3.+.9,5.2),"No duplicated meals at the garrison")
	seller.goods.grain=90.
	stock.gold=18.
	city.wagesPaid=17.
	city.unfundedWages=1.
	check(Supply.purchase_rations(city,s.time,8.)==0. and stock.gold==18.,"Leave wages in the treasury")
	stock.gold=50.
	stock.bread=1.
	check(Supply.purchase_rations(city,s.time,8.)==0.,"Do not outbid families in a famine")
	s=world()
	city=s.cities[1]
	stock=city.economy.realms[1].resources
	stock.bread=10.
	city.familyAccounts={"5":{"goods":{"grain":30.},"gold":0.}}
	seller=city.familyAccounts["5"]
	army=force(s,1,1,5,4,0.)
	Supply.review(s,path)
	var wagon:=Supply.incoming(s,army)
	check(not wagon.is_empty() and is_equal_approx(wagon.cargo,8.4) and is_equal_approx(wagon.manifest.bread,1.) and is_equal_approx(wagon.manifest.grain*.7,7.4),"A real cart combines public and purchased rations")
	check(is_equal_approx(seller.gold+stock.gold,75.) and is_equal_approx(seller.goods.grain+wagon.manifest.grain,30.),"The loaded purchase balances both ledgers")
	s.units.clear()
	s.armies.clear()
	Supply.advance(s,1.,path,passable)
	check(s.supplyWagons.is_empty() and is_equal_approx(stock.grain+seller.goods.grain,30.) and is_equal_approx(stock.bread,10.),"An unused purchased manifest comes back to the paying town")

func overnight_supplies()->void:
	var s:=world()
	var city:Dictionary=s.cities[1]
	var stock:Dictionary=city.economy.realms[1].resources
	city.residentLife={"workPhases":{}}
	s.time=Economy.SHIFT_LENGTH
	city.wellbeingHouseholds={"food":4.}
	check(is_equal_approx(Supply.surplus(city,s.time),6.),"Only food above the unfilled overnight need is available")
	stock.bread=44.
	check(Trade.relief_load(s,city,town(4,1),10.,12.,{}).is_empty(),"Keep night provisions when considering relief")
	city.wellbeingHouseholds.food=100.
	check(is_equal_approx(Supply.surplus(city,s.time),35.),"Private pantries cannot be requisitioned")
	city.wellbeingHouseholds.food=0.
	stock.bread=100.
	s.time=0.
	var company:=force(s,1,1,3,2,0.)
	Supply.review(s,path)
	check(s.units[0].rations>=Economy.NIGHT_MEALS*Economy.MEAL-.0001 and is_equal_approx(stock.bread,89.8),"A staffed depot provisions the night shift before the gates close")
	s=world()
	company=force(s,1,1,7,2,0.)
	company.shortageReviews=3
	company.path=path(company,s.cities[0],1)
	Supply.review(s,path)
	check(company.path.is_empty() and not Supply.incoming(s,company).is_empty(),"A hungry AI company stops to meet its incoming wagon")
	Supply.advance(s,600.,path,passable)
	check(s.supplyWagons.is_empty() and is_equal_approx(s.units[0].rations,2.1),"The wagon and soldiers actually meet")
	s=world()
	force(s,0,1,3,1,0.)
	force(s,0,2,3,1,0.)
	force(s,1,3,3,2,0.)
	Diplomacy.set_relation(s,0,1,"war")
	var cart:={"team":0,"c":3,"r":5,"from":1,"cargo":9.}
	check(not Supply.intercept(s,cart),"Two friendly sections protect one load together")
	force(s,1,4,3,1,0.)
	check(Supply.intercept(s,cart) and is_equal_approx(s.units.back().rations,3.),"Enemy sections from one kingdom share the booty")

func first_expedition()->void:
	var s:=world()
	s.ages[1]=0
	s.settlers=[]
	s.nextSettler=10
	s.research=[{},{"known":["settlement"]},{}]
	var c:Dictionary=s.cities[1]
	var realm:Dictionary=c.economy.realms[1]
	realm.resources.merge({"wood":48.,"stone":22.,"bread":50.,"water":20.},true)
	var yard:=site("lumber")
	c.economy.buildings.append(yard)
	yard.timberExhausted=true
	check(GrowthBalance.preparing_expedition(s,c),"First settlement saves for a founding party during peacetime")
	s.time=2500.
	check(not GrowthBalance.preparing_expedition(s,c),"No indefinite halt to fortification work")
	s.time=1200.
	check(AISettlement.recruit(s,c).is_empty(),"Keep a whole house of timber if the local forest ran out")
	yard.timberExhausted=false
	c.besieged=true
	check(AISettlement.recruit(s,c).is_empty(),"Do not launch a new expedition during a siege")
	c.besieged=false
	var result:=AISettlement.recruit(s,c)
	check(result.has("settler") and realm.pop==8 and realm.resources.wood==3 and realm.resources.stone==2,"A productive timber yard supports a first expedition without discounting the cost")

func field_logistics()->void:
	for reverse in [true,false]:
		var s:=world()
		var home:Dictionary=s.cities[0]
		force(s,0,3,7,3,0.)
		force(s,1,1,1,3,4.)
		if reverse:s.armies.reverse()
		Diplomacy.set_relation(s,0,1,"war")
		Supply.review(s,path)
		check(home.besieged and home.siegeForces==3 and s.supplyWagons.is_empty(),"A besieged town cannot dispatch before the siege is reviewed")
		check(home.economy.realms[0].resources.bread==50.,"No phantom shipment")
	var s:=world()
	var city:Dictionary=s.cities[0]
	var stock:Dictionary=city.economy.realms[0].resources
	stock.bread=10.2
	force(s,0,1,1,1,0.)
	force(s,0,2,1,2,0.)
	Supply.review(s,path)
	check(is_equal_approx(stock.bread,9.) and is_equal_approx(city.provisionsIssued,1.2),"Preserve the civilian food reserve")
	check(is_equal_approx(s.units[0].rations,.1) and is_equal_approx(s.units[2].rations,.1),"Proportional supply across companies")
	s=world()
	city=s.cities[0]
	var army:=force(s,0,1,4,10,0.)
	var yard:=site("cartwright")
	yard.team=0
	city.economy.buildings.append(yard)
	Supply.review(s,path)
	check(s.supplyWagons.size()==1 and is_equal_approx(s.supplyWagons[0].cargo,21.),"Staffed cartwright equips the full company")
	check("21.0" in Supply.report(s,army),"The commander can see the expected delivery")
	s.armies.clear()
	s.units.clear()
	stock=city.economy.realms[0].resources
	var reserve:=town(2,0)
	s.cities.append(reserve)
	stock.bread=99.
	Supply.advance(s,1.,path,passable)
	check(stock.bread==100. and s.supplyWagons.size()==1 and is_equal_approx(s.supplyWagons[0].cargo,20.),"A returned load never overfills a cellar")
	Supply.advance(s,100.,path,passable)
	check(reserve.economy.realms[0].resources.bread==70. and s.supplyWagons.is_empty(),"Remainder unloaded at another friendly depot")
	s=world()
	army=force(s,0,1,5,4,0.)
	Supply.review(s,path)
	force(s,1,2,3,1,0.)
	Diplomacy.set_relation(s,0,1,"war")
	Supply.advance(s,450.,path,passable)
	check(s.supplyWagons.is_empty() and is_equal_approx(s.units.back().rations,8.4) and s.units.front().rations==0.,"Intermediate ambush stops a fast-forwarded wagon")
	s=world()
	army=force(s,0,1,5,4,0.)
	Supply.review(s,path)
	army.c=2
	Supply.advance(s,76.,path,passable)
	check(s.supplyWagons.is_empty() and is_equal_approx(s.units[0].rations,2.1),"A moving army can meet the cart early")
	s=world()
	army=force(s,0,1,5,4,0.)
	Supply.review(s,path)
	# The army moved just one tile towards the depot. The old route
	# still goes through its position and a large time step overshoots it.
	army.c=4
	force(s,1,2,5,6,0.)
	Diplomacy.set_relation(s,0,1,"war")
	Supply.advance(s,450.,path,passable)
	check(s.supplyWagons.is_empty() and is_equal_approx(s.units.front().rations,2.1) and s.units.back().rations==0.,"Stop at the marching company before crossing the next hostile tile")

const Commercial=preload("res://scripts/trade_policy.gd")

func border_contacts()->void:
	var s:=world()
	s.rulers={"1":"Merchant","2":"Defender"}
	Diplomacy.review_realms(s)
	check(s.relations.is_empty(),"No diplomatic knowledge from hidden cities")
	# Seeing a town's outskirts or one of its villages counts as meeting it;
	# a tile three steps out does not.
	var outskirts:={"c":40,"r":40,"team":2,"districts":{"46:44":{}}}
	check(not Diplomacy.outskirts_seen({"43:40":true},outskirts),"Three tiles off a town is not yet a meeting")
	check(Diplomacy.outskirts_seen({"42:41":true},outskirts),"A scout who sees a town's fields meets its realm")
	check(Diplomacy.outskirts_seen({"46:44":true},outskirts),"A scout who sees one of its villages meets its realm")
	s.cities.append(town(11,1))
	s.explored[0]["11:5"]=true
	s.explored[2]["11:5"]=true
	Diplomacy.review_realms(s)
	check(Diplomacy.relation(s,1,2)=="friendly" and not s.explored[2].has("3:5"),"A visible border town allows diplomacy without revealing the capital")
	check(Diplomacy.proposal(s,0,1)=="friendly" and Diplomacy.relation(s,0,1)=="neutral","The player must accept first")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	check(Diplomacy.negotiate(saved,0,1,"decline")=="" and Diplomacy.relation(saved,0,1)=="neutral","Declining an offer is peaceful")
	Diplomacy.review_realms(saved)
	check(Diplomacy.proposal(saved,0,1).is_empty(),"No immediate repeat offer")
	check(Diplomacy.negotiate(s,0,1,"accept")=="" and Diplomacy.relation(s,0,1)=="friendly","Player accepts open trade")
	var city:Dictionary=s.cities[0]
	Commercial.record(s,city,3,"grapes",20.,false)
	check(Diplomacy.terms(s,0,1).get("trust",0)==0,"Dispatch alone does not build trust")
	var partial:={"id":5}
	Commercial.record(s,city,3,"grapes",1.,true,partial)
	Commercial.record(s,city,3,"wood",8.,true)
	Commercial.record(s,s.cities[1],1,"iron",2.,true)
	check(Diplomacy.terms(s,0,1).trust==6.,"One credit across both directions and partial unloads")
	s.time+=120.
	Commercial.record(s,city,3,"grapes",2.,true,JSON.parse_string(JSON.stringify(partial)))
	check(Diplomacy.terms(s,0,1).trust==6.,"Splitting one wagon over two periods cannot earn more trust")
	for i in 5:
		s.time+=120.
		Commercial.record(s,city,3,"grapes",6.,true)
	s.time+=1200.
	Diplomacy.review_realms(s)
	check(Diplomacy.proposal(s,0,1)=="alliance","A trusted partner can propose mutual defence")
	saved=JSON.parse_string(JSON.stringify(s))
	saved.time+=601.
	check(not Diplomacy.negotiate(saved,0,1,"accept").is_empty() and not Diplomacy.terms(saved,0,1).get("allied",false),"Expired offers cannot be accepted")
	check(Diplomacy.negotiate(s,0,1,"accept")=="" and Diplomacy.terms(s,0,1).allied,"Alliance accepted exactly once")
	Diplomacy.negotiate(s,0,1,"embargo")
	Commercial.record(s,city,3,"iron",6.,true)
	check(not Diplomacy.terms(s,0,1).allied and Diplomacy.terms(s,0,1).trust==16.,"An embargo ends mutual protection and blocks trade credit")
	s=world()
	var large:=force(s,1,1,20,7,5.)
	var recon:=force(s,1,2,20,1,0.)
	s.units.back().kind="scout"
	for y in range(15):
		for x in range(10,31):s.explored[1]["%d:%d"%[x,y]]=1
	var route:=func(_a,b,_t):return [{"c":b.c,"r":b.r}]
	AIMilitary.scout(s,1,passable,route,func(_a,_b):return false)
	check(not recon.path.is_empty() and large.path.is_empty(),"A scout crosses a fully explored local window without diverting the field army")
	recon.path.clear()
	recon.hungry=1
	AIMilitary.scout(s,1,passable,route,func(_a,_b):return false)
	check(large.path.is_empty() and recon.path.is_empty(),"Starving troops do not wander off to explore")

const Health=preload("res://scripts/town_health.gd")

func outbreaks_and_patrols()->void:
	var s:=world()
	var city:Dictionary=s.cities[0]
	var other:Dictionary=s.cities[1]
	var stock:Dictionary=city.economy.realms[0].resources
	other.illness=6.
	var cargo:={"from":3,"to":1}
	Health.depart(s,cargo)
	other.illness=0.
	var cart:Dictionary=JSON.parse_string(JSON.stringify(cargo))
	Health.arrive(s,cart,city)
	check(city.get("exposure",false),"A long trip preserves the original exposure through reload")
	Realm.review(s,city)
	Health.arrive(s,cart,city)
	check(not city.has("exposure") and city.illness>0. and not city.has("cleanWaterUntil"),"Partial unloading exposes a town once. A player chooses whether to spend")
	check(Health.fund(city,s.time) and stock.water==9 and stock.wood==9,"A town spends real water and firewood")
	check(not Health.fund(city,s.time) and stock.water==9 and stock.wood==9,"No overlapping orders")
	s.time+=60.
	other.illness=7.
	Health.arrive(s,{"from":3,"to":1},city)
	check(not city.has("exposure") and city.preventedExposures==1,"Precautions stop another exposure")
	Realm.review(s,city)
	check(city.illness==.5,"Recovery accelerates while precautions are active")
	other.economy.realms[1].resources.wood=16.
	Health.respond(other,s.time)
	check(Health.active(other,s.time),"AI can afford emergency care after a local outbreak")
	s.time+=310.
	stock.wood=0.
	check(not Health.active(city,s.time) and not Health.fund(city,s.time) and stock.water==9.,"No partial deduction on failed renewal")
	var camp:={"id":"camp","kind":"village","c":2,"r":5}
	s.landmarks=[camp]
	var first:={"team":0,"to":1,"c":2,"r":5,"goods":{"wood":8.}}
	Patrols.passage(s,first)
	var hero:={"id":7,"name":"Eno","phase":"roam","c":4,"r":5}
	var route:=Patrols.route(s,hero,path)
	check(route.size()==2 and hero.has("patrol"),"Investigate a genuine public loss")
	hero.c=2
	s.roamingHeroesV1={"heroes":[hero]}
	check(Patrols.watch(s,hero),"An investigating hero stays to guard the road")
	var second:={"team":0,"to":1,"c":2,"r":5,"goods":{"wood":8.}}
	for i in 3:Patrols.passage(s,second)
	check(second.goods.wood==8. and hero.safePassages==1 and city.guardedCarts==1,"Only one safe passage is credited per cart")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	saved.time+=175.
	check(Patrols.watch(saved,saved.roamingHeroesV1.heroes.front()),"Patrol duration survives save and load")
	saved.time+=10.
	check(not Patrols.watch(saved,saved.roamingHeroesV1.heroes.front()),"Hero returns to roaming when watch ends")
	hero.c=8
	var private_cart:={"team":0,"to":1,"privateFamily":"2","c":2,"r":5,"goods":{"stone":4.}}
	Patrols.passage(s,private_cart)
	check(city.lastAmbush.good=="wood" and private_cart.goods.stone==3.,"Private losses cannot overwrite public alerts")

func sustained_pressure()->void:
	var s:=world()
	var town_home:Dictionary=s.cities[0]
	var realm:Dictionary=town_home.economy.realms[0]
	realm.housingShortage=true
	town_home.waterFetchFarV280=true
	for i in 3:
		s.time+=60.
		Realm.review(s,town_home)
	check(town_home.illness==0.,"Brief crowding alone does not trigger a fever")
	s.time+=60.
	Realm.review(s,town_home)
	check(town_home.illness==1.,"Prolonged crowding and a remote water source create a risk")
	realm.housingShortage=false
	s.time+=60.
	Realm.review(s,town_home)
	check(town_home.illness==0. and town_home.crowdedMinutes==0,"Housing relief breaks the risk cycle")
	var army:=force(s,1,7,3,4,0.)
	army.shortageReviews=2
	army.hungry=4
	check(not AIMilitary.supply_crisis(s,1,9),"A brief supply delay does not prevent recruitment")
	army.shortageReviews=3
	check(AIMilitary.supply_crisis(s,1,9) and not AIMilitary.supply_crisis(s,2,9),"Only the army in prolonged crisis slows new levies")
	s.units.clear()
	Supply.review(s,path)
	check(not AIMilitary.supply_crisis(s,1,9),"An empty detachment cannot freeze future recruitment")

func alerts()->void:
	var s:=world()
	var board=preload("res://scripts/town_notice_board.gd")
	var home:Dictionary=s.cities[0]
	Diplomacy.set_relation(s,0,1,"friendly")
	Diplomacy.offer_treaty(s,1,"alliance")
	home.sickWorkers=1
	s.cities[1].besieged=true
	home.unfundedWages=4.
	board.observe(s)
	var entries:Array=board.items(s)
	check(entries.size()==3 and entries.front().kind=="fever","Only player health and the incoming offer are raised")
	var offer:Dictionary=entries[1]
	check(board.live_offer(s,offer) and offer.text.contains("Finland"),"Offer can be opened from the notice board")
	s.time+=180.
	board.observe(s)
	check(entries.size()==4 and entries.front().kind=="payroll","Prolonged unpaid wages trigger one notice")
	s.time+=430.
	board.observe(s)
	check(not board.live_offer(s,offer) and offer.read and entries.size()==4,"Expired offer leaves the badge without deleting history")

func _initialize()->void:
	sustained_pressure()
	alerts()
	outbreaks_and_patrols()
	border_contacts()
	field_logistics()
	overnight_supplies()
	garrison_contracts()
	first_expedition()
	village_services()
	crisis_supplies()
	workshop_training()
	resettlement()
	print("REALM_CONTINUITY %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
