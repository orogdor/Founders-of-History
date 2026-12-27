extends "res://tests/living_realms.gd"

const Society=preload("res://scripts/town_society.gd")
const Property=preload("res://scripts/city_properties.gd")
const Clothes=preload("res://scripts/tailor_outfits.gd")

func family_status()->void:
	var city:=town(1,0)
	var people:=[{"id":1,"familyId":1},{"id":2,"familyId":2},{"id":3,"familyId":3},{"id":4,"familyId":4},{"id":5,"familyId":4,"adultAt":9999.}]
	city.familyAccounts={"1":{"gold":4.,"townCredit":100.},"2":{"gold":20.},"3":{"gold":100.,"holdings":1},"4":{"gold":90.,"holdings":2}}
	Family.census(city,people,0)
	check(city.householdClasses["Landed elite"]==0 and city.householdClasses.Prosperous==2,"A second holding does not confer an early title")
	Family.census(city,people,3)
	check(city.householdClasses=={"Poor":1,"Modest":1,"Prosperous":1,"Landed elite":1} and people[4].means==people[3].means,"Credit cannot buy status and children count with their household")
	check(city.familyAccounts["4"].nobleHouse and Society.social_class({"gold":42.,"debt":20.},1)=="Modest","Debt reduces spending power")
	var poor:=Clothes.villager_design({"sex":"male","pick":5},2,5,"",null,"Poor")
	var rich:=Clothes.villager_design({"sex":"male","pick":5},2,5,"",null,"Landed elite")
	check(poor.pieces!=rich.pieces,"Wealth changes cloth treatment within the same outfit")
	var assets:={"gold":90.,"housingDebt":10.,"privateMaterials":{"gems":2.},"nobleHouse":true}
	var shop:={"type":"smith","ownerFamily":"4","tenure":"private"}
	var freight:={"privateFamily":"4","to":city.id}
	city.familyAccounts={"4":assets}
	city.economy.buildings.append(shop)
	city.exchange={"family":"4"}
	var heirs:=[{"id":9,"familyId":5,"parents":[4]},{"id":6,"familyId":6,"formerFamily":"4"},{"id":7,"familyId":7,"parents":[4]}]
	Family.succession(city,heirs,[freight])
	heirs.reverse()
	Family.succession(city,heirs,[freight])
	var estate:Dictionary=city.familyAccounts["7"]
	check(shop.ownerFamily=="7" and freight.privateFamily=="7" and city.exchange.family=="7" and estate.materialInTransit,"Oldest direct descendant inherits shop, cargo and exchange")
	check(estate.nobleHouse and estate.privateMaterials.gems==2. and estate.gold==90. and estate.housingDebt==10. and estate.lastEstate.properties==1 and city.inheritances==1,"Inheritance transfers the title, goods and debts just once")

func meals()->void:
	var city:=town(1,0)
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	realm.pop=4
	stock.meat=2.
	stock.vegetables=2.
	city.reviewEra=0
	city.localQuotes={"vegetables":4.,"meat":2.}
	city.familyAccounts={"1":{"gold":1.},"2":{"gold":80.}}
	city.economy.buildings[0].residentFamilies=["1","2"]
	var market:={"type":"market","hp":10.,"ready":true,"assigned":1.}
	city.economy.buildings.append(market)
	var before:=float(stock.bread+stock.meat+stock.vegetables)
	check(Economy.consume_households(city,realm,city.economy.buildings,true),"Families share access to the ordinary ration")
	check(is_equal_approx(before-stock.bread-stock.meat-stock.vegetables,4.*Economy.MEAL),"A side dish replaces food instead of consuming a second meal")
	check(is_equal_approx(stock.gold+city.familyAccounts["2"].gold,155.) and is_equal_approx(city.familyAccounts["2"].lastDish.cost,.12),"The market charges the quoted price exactly once")
	check(city.familyAccounts["1"].gold==1. and city.familyAccounts["2"].lastDish.food=="meat","Families keep necessities and respect period diets")
	market.disabled=true
	var balance:=float(stock.gold)
	Economy.consume_households(city,realm,city.economy.buildings,true)
	check(stock.gold==balance,"No market purchase while closed")
	market.disabled=false
	city.economy.buildings[0].foodHeld=2.
	Economy.consume_households(city,realm,city.economy.buildings,true)
	check(stock.gold==balance,"Meals already carried home are never billed twice")

func unrest()->void:
	var city:=town(1,0)
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	city.residentLife={"people":[{"familyId":1,"id":1},{"familyId":1,"id":2},{"familyId":3,"id":3}]}
	city.familyAccounts={"1":{"gold":0.},"3":{"gold":10.}}
	Family.census(city,city.residentLife.people,1)
	for i in 12:Society.review(city,i*60.,30.,1.)
	check(Society.stage(city)==0,"Poverty or low happiness in isolation does not trigger a revolt")
	realm.foodShortage=true
	city.unfundedWages=3.
	var stages:=[]
	for i in 10:
		Society.review(city,900.+i*60.,20.,.2)
		if Society.stage(city) not in stages:stages.append(Society.stage(city))
	check(stages==[0,1,2,3] and city.revoltCount==1,"Warnings and tax refusal precede a civic revolt")
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(city))
	check(Society.stage(loaded)==3 and Society.levy_share(loaded)==0.,"Civic revolt survives a reload")
	var gold:=float(stock.gold)
	Economy.demographics_turn(city,city.economy,city.economy.buildings,true)
	Property.collect_dues(city,{"tenure":"private"},city.familyAccounts["3"],stock)
	check(stock.gold==gold and city.familyAccounts["3"].gold==10.,"Revolt suspends ordinary household and property collections")
	check(Society.relieve(city,1600.)==1 and stock.gold==gold-2. and city.familyAccounts["1"].gold==2. and city.familyAccounts["3"].gold==10.,"Only a poor family receives aid once, paid from town gold")
	check(Society.relieve(city,1601.)==0 and stock.gold==gold-2.,"Relief cannot be repeated immediately")
	realm.foodShortage=false
	city.unfundedWages=0.
	for i in 12:Society.review(city,1660.+i*60.,72.,1.)
	check(Society.stage(city)==0 and city.unrest==0. and Society.levy_share(city)==1.,"Recovery restores normal household receipts")
	city.unrest=60.
	gold=stock.gold
	Economy.demographics_turn(city,city.economy,city.economy.buildings,true)
	check(is_equal_approx(stock.gold-gold,5.),"Tax strike halves the default ten-person levy")
	stock.gold=1.
	check(Society.relieve(city,3000.)==0 and stock.gold==1.,"An empty treasury cannot issue relief")

func job_migration()->void:
	var s:=world()
	var source:Dictionary=s.cities[0]
	var target:=town(2,0)
	s.cities.append(target)
	source.appeal=60.
	target.appeal=68.
	target.payReliability=1.
	var life:=Realm.Residents.prepare(source,s.time,1)
	for p:Dictionary in life.people:
		p.familyId=p.id
		p.adultAt=-1.
		p.partnerId=-1
		p.job=[0,0]
		p.jobKind="builder"
		source.familyAccounts[str(p.id)]={"gold":10.}
	life.people[0].practice={"smith":22}
	Realm.migrate(s,source,path)
	check(s.get("migrants",[]).is_empty(),"Employed families need a real offer")
	target.craftOpenings={"smith":1.}
	target.payReliability=.25
	Realm.migrate(s,source,path)
	check(s.get("migrants",[]).is_empty(),"An unreliable workshop does not draw settled workers")
	target.payReliability=1.
	Realm.migrate(s,source,path)
	check(s.get("migrants",[]).size()==1 and source.workDepartures==1 and target.incomingPeople==1,"A trained worker takes an opening in their trade")
	Realm.journeys(s,90.,passable,path)
	var arrival:Dictionary=target.residentLife.people.back()
	check(target.incomingPeople==0 and target.migrantArrivals==1 and arrival.practice.smith==22 and arrival.settledUntil>s.time,"Skill and a new settlement grace period follow the household")
	var with_hamlet:=town(7,0)
	var isolated:=town(8,0)
	with_hamlet.villageAppeal=4.5
	Realm.review(s,with_hamlet)
	Realm.review(s,isolated)
	check(is_equal_approx(with_hamlet.appeal-isolated.appeal,4.5),"Village security and market accessibility influence migration")

func _initialize()->void:
	family_status()
	meals()
	unrest()
	job_migration()
	print("TOWN_SOCIETY %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
