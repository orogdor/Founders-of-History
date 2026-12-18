extends SceneTree

const Realm=preload("res://scripts/realm_life.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Market=preload("res://scripts/land_market.gd")
const Family=preload("res://scripts/household_life.gd")
const Patrols=preload("res://scripts/road_patrols.gd")
const Fish=preload("res://scripts/fishery.gd")
var failures:=0
var checks:=0

func check(result:bool,label:String)->void:
	checks+=1
	if not result:
		failures+=1
		push_error(label)

func town(id:int,team:int)->Dictionary:
	var c:={"name":"Test %d"%id,"team":team,"id":id,"c":id,"r":5,"world":{"resources":[]},"economy":Economy.initial_state(4,"inland",3),"districts":{},"familyAccounts":{},"vacancies":3,"appeal":64.}
	c.economy.buildings=[{"type":"hall","x":0.,"z":0.,"hp":100.,"ready":true,"team":team}]
	var realm:Dictionary=c.economy.realms[team]
	realm.resources={"gold":75.,"bread":50.,"wood":10.,"water":12.}
	realm.pop=10.
	realm.housingCapacity=15.
	return c

func world()->Dictionary:
	return {"time":1200.,"seed":3,"ages":[1,1,1],"cities":[town(1,0),town(3,1),town(5,2)],"units":[],"armies":[],"explored":[{},{},{}],"relations":{}}

func path(a:Dictionary,b:Dictionary,_team:int)->Array:
	var result:=[]
	var step:=1 if b.c>a.c else -1
	for c in range(a.c+step,b.c+step,step):result.append({"c":c,"r":5})
	return result

func passable(_p:Dictionary)->bool:return true

func treaties()->void:
	var s:=world()
	check(Diplomacy.outlook(s,1)!=Diplomacy.outlook(s,2),"Different ruler priorities")
	Diplomacy.set_relation(s,0,1,"friendly")
	check(Diplomacy.negotiate(s,0,1,"alliance")=="","Friendly realms may ally")
	check(Diplomacy.change_player_relation(s,1,"war").has("error"),"Cannot attack ally")
	Diplomacy.set_relation(s,2,0,"war")
	check(Diplomacy.at_war(s,2,1),"An ally responds to an attack")
	check(not Diplomacy.at_war(s,0,1),"No recursive call to arms")
	check(Diplomacy.negotiate(s,0,2,"tribute")=="","Tribute peace")
	check(s.cities[0].economy.realms[0].resources.gold==60 and s.cities[2].economy.realms[2].resources.gold==90,"Treasury transfer")
	check(not Diplomacy.can_declare(s,0,2),"Peace has a duration")
	s.time+=1201.
	check(Diplomacy.can_declare(s,2,0),"Truce expires")
	Diplomacy.negotiate(s,0,1,"embargo")
	check(not Diplomacy.merchant_access(s,1,s.cities[0]) and not Diplomacy.merchant_access(s,0,s.cities[1]),"Both directions of embargo")
	Diplomacy.negotiate(s,0,1,"embargo")
	check(Diplomacy.merchant_access(s,1,s.cities[0]),"Lift embargo")

func economy()->void:
	var c:=town(1,0)
	var stock:Dictionary=c.economy.realms[0].resources
	var shop:={"type":"smith","hp":100.,"ready":true,"tenure":"private","ownerFamily":"1","assigned":1.}
	stock.merge({"iron":0.,"weapons":30.,"plank":0.})
	c.familyAccounts={"1":{"gold":20.,"goods":{"wood":2.}},"2":{"gold":1.}}
	for i in 3:Market.review_prices(c,[shop])
	check(shop.shopClosed and shop.expectedMargin<0.,"Surplus and costly metal suspend the smithy")
	var costly:=Market.unit_price(c,"iron")
	stock.iron=50.
	stock.weapons=0.
	Market.review_prices(c,[shop])
	check(not shop.shopClosed and shop.expectedMargin>0. and Market.unit_price(c,"iron")<costly,"Demand and input prices restart the shop")
	var quote:=Market.unit_price(c,"wood")
	Market.buy(c,"wood",2)
	check(is_equal_approx(stock.gold,75.-2.*quote) and is_equal_approx(c.familyAccounts["1"].gold,20.+2.*quote),"Same price paid and received")
	var worker:={"id":2,"familyId":2,"jobKind":"smith"}
	var doors:={Vector2i.ZERO:shop}
	for i in 8:Family.work(worker,c,[0,0],doors,false)
	check(worker.profession=="Artisan" and shop.skillBonus>0.,"Apprentice learns at a staffed forge")
	check(is_equal_approx(c.familyAccounts["1"].gold+c.familyAccounts["2"].gold,21.+2.*quote),"Private wages are transfers")
	c.economy.buildings.append(shop)
	c.familyAccounts["1"].goods.iron=4.
	c.familyAccounts["1"].debt=2.
	worker.parents=[1]
	Family.succession(c,[worker])
	Family.succession(c,[worker])
	check(c.familyAccounts.size()==1 and shop.ownerFamily=="2" and c.familyAccounts["2"].goods.iron==4 and c.familyAccounts["2"].debt==2,"A single inheritance including liabilities")

func logistics()->void:
	var s:=world()
	s.armies=[{"team":0,"c":3,"r":5,"path":[]}]
	for i in 3:s.units.append({"team":0,"kind":"slinger","hp":10.})
	var stock:Dictionary=s.cities[0].economy.realms[0].resources
	Supply.review(s,path)
	check(s.supplyWagons.size()==1 and is_equal_approx(stock.bread+s.supplyWagons[0].cargo,50.),"Conserve provisions at dispatch")
	check(s.units[0].supplyPenalty>0.,"Hungry units lose morale")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	Supply.advance(saved,76.,path,passable)
	check(saved.supplyWagons[0].c==2 and not saved.units[0].has("extraFood"),"Save restores a moving wagon")
	Supply.advance(saved,76.,path,passable)
	check(saved.supplyWagons.is_empty() and is_equal_approx(saved.units[0].rations*3.+saved.cities[0].economy.realms[0].resources.bread,50.),"Delivery transfers food once")
	Diplomacy.set_relation(saved,0,1,"war")
	Supply.review(saved,path)
	check(saved.cities[1].besieged and saved.units[0].supplyPenalty==0,"A supplied force maintains a siege")
	s.armies.append({"team":1,"c":2,"r":5})
	s.units.append({"team":1,"kind":"slinger","hp":10.})
	Diplomacy.set_relation(s,0,1,"war")
	Supply.advance(s,76.,path,passable)
	Supply.advance(s,1.,path,passable)
	check(s.supplyWagons.is_empty() and s.units.back().rations>0.,"The enemy takes a wagon on its tile")
	s.armies[0].c=7
	var cart:={"c":2,"r":5,"to":1,"team":0,"goods":{"wood":8.}}
	Patrols.passage(s,cart)
	Patrols.passage(s,cart)
	check(cart.goods.wood==6. and s.armies[1].spoils.wood==2.,"A shipment cannot be looted twice")
	stock.bread=3.
	check(Supply.provisions(s.cities[0],5.)==0.,"Civilian reserve comes first")

func migration()->void:
	var s:=world()
	var source:Dictionary=s.cities[0]
	var destination:=town(2,0)
	s.cities.append(destination)
	source.appeal=25.
	source.besieged=true
	var life:=Realm.Residents.prepare(source,s.time,1)
	for person:Dictionary in life.people:
		person.familyId=person.id
		person.partnerId=-1
		person.adultAt=-1.
		source.familyAccounts[str(person.id)]={"gold":4.}
	Realm.migrate(s,source,path)
	check(s.get("migrants",[]).size()==1 and source.economy.realms[0].pop==9 and destination.economy.realms[0].pop==10,"A refugee walks instead of teleporting")
	Realm.journeys(s,90.,passable,path)
	check(s.migrants.is_empty() and destination.economy.realms[0].pop==11 and destination.familyAccounts.values().front().gold==4.,"Arrival preserves population and property")
	Realm.Residents.prepare(destination,s.time+90.,1)
	check(destination.residentLife.people.size()==11,"Rebuilding the census does not add a second migrant")
	source.exposure=true
	Realm.review(s,source)
	check(source.illness>0. and source.warWeariness>0.,"Disease and siege pressure")
	source.besieged=false
	for i in 12:Realm.review(s,source)
	check(source.illness==0. and source.warWeariness==0.,"Recovery after relief")
	var fish:={"fishStocks":{"2:3":{"amount":43.,"caughtAt":70.,"returnAfter":70.}},"time":100.}
	check(Fish.stock(fish,{"c":2,"r":3})==43.,"Legacy fishing stocks survive loading")

func succession_route()->void:
	var s:=world()
	var source:Dictionary=s.cities[0]
	var target:=town(2,0)
	s.cities.append(target)
	source.appeal=10.
	source.besieged=true
	var life:=Realm.Residents.prepare(source,s.time,1)
	for i in life.people.size():
		var person:Dictionary=life.people[i]
		person.familyId=0 if i<=2 else i
		person.partnerId=1-i if i<2 else -1
		person.adultAt=2400. if i==2 else -1.
		person.parents=[0,1] if i==2 else []
	source.familyAccounts["0"]={"gold":23.}
	Realm.migrate(s,source,path)
	check(source.economy.realms[0].pop==7 and target.incomingPeople==3,"A family travels together and reserves beds")
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(s))
	Realm.journeys(loaded,90.,passable,path)
	target=loaded.cities.back()
	var family:Array=target.residentLife.people.slice(-3)
	check(target.incomingPeople==0 and target.economy.realms[0].pop==13,"Three arrivals after save and reload")
	check(family[0].partnerId==family[1].id and family[2].parents==[family[0].id,family[1].id] and family[2].adultAt==2400.,"Marriage, parentage and childhood survive a change of town")
	check(target.familyAccounts[str(int(family[0].id))].gold==23.,"One wallet for the group")

func regions()->void:
	var city:=town(1,1)
	city.countyResources={"wood":8,"oil":100,"copper":5,"gems":100}
	var cell:={"deposits":{"wood":true,"oil":true}}
	check(AISettlement.regional_role(city,cell,[],0,false)=="timber","Oil cannot define a Stone Age capital")
	check(AISettlement.regional_role(city,cell,["copper"],1,false)=="industry","Bronze Age demand for copper")
	check(AISettlement.regional_role(city,cell,[],1,false,{"timber":1})=="industry","A second viable industry complements existing exports")
	check(AISettlement.regional_role(city,cell,[],5,false)=="energy","Oil deposits matter in the industrial era")
	var s:=world()
	s.explored[0]["3:5"]=true
	Diplomacy.set_relation(s,0,1,"war")
	check(Diplomacy.claim(s,0,s.cities[1]),"Stake a claim only on a known enemy town")
	s.cities.append(town(4,1))
	s.cities[1].team=0
	Diplomacy.review_realms(s)
	check(not Diplomacy.at_war(s,0,1) and not Diplomacy.can_declare(s,0,1),"Capturing the objective ends the war")
	Diplomacy.set_relation(s,0,1,"friendly")
	check(not Diplomacy.can_declare(s,0,1),"Changing trade status cannot erase a truce")

func frontier()->void:
	var s:=world()
	s.time=4500.
	s.rulers={"1":"Conqueror","2":"Defender"}
	s.explored[1]["1:5"]=true
	s.explored[1]["5:5"]=true
	s.cities[2].economicRole="industry"
	s.settlers=[]
	s.armies=[{"team":1,"id":2,"c":3,"r":5,"path":[]}]
	for i in 6:s.units.append({"team":1,"armyId":2,"hp":100.,"kind":"slinger"})
	AIMilitary.plan_war(s,1,func(_a,_b,_t):return null)
	check(s.relations.is_empty(),"An unreachable deposit is not a reason to invade")
	AIMilitary.plan_war(s,1,path)
	check(Diplomacy.terms(s,1,2).get("claim")==5,"A conqueror selects a known industrial objective")
	AIMilitary.plan_attack(s,1,path)
	check(not s.armies[0].path.is_empty() and s.armies[0].path.back().c==5,"The army marches towards the claim")
	var squad:={"team":1,"kind":"axeman","x":0.,"z":0.,"hp":100.,"startMen":1,"men":[{"x":0.,"z":0.,"hp":100.,"morale":82.,"fatigue":0.}]}
	var hungry:=squad.duplicate(true)
	hungry.supplyPenalty=30.
	var tactics:=preload("res://scripts/battle_tactics.gd")
	tactics.update_morale({"squads":[squad]},1.)
	tactics.update_morale({"squads":[hungry]},1.)
	check(hungry.morale<squad.morale,"Supply affects actual combat morale")
	var ambush:=world()
	var camp:={"id":"camp","kind":"village","c":2,"r":5}
	while not Patrols.Raids.is_raider(camp):camp.id+="a"
	ambush.landmarks=[camp]
	var cart:={"team":0,"to":1,"c":2,"r":5,"goods":{"wood":8.}}
	Patrols.passage(ambush,cart)
	var hero:={"id":5,"phase":"roam","c":3,"r":5}
	check(Patrols.route(ambush,hero,path).size()==1,"A local hero can investigate a real ambush")
	ambush.roamingHeroesV1={"heroes":[hero]}
	var another:={"team":0,"to":1,"c":2,"r":5,"goods":{"wood":8.}}
	Patrols.passage(ambush,another)
	check(another.goods.wood==8. and hero.safePassages==1,"Nearby hero protects a later wagon")
	var site:=world()
	var guard:Dictionary=site.cities[0]
	guard.besieged=true
	Realm.review(site,guard)
	var pressure:=float(guard.illness)
	guard.illness=0.
	guard.economy.buildings.append({"type":"well","hp":10.,"ready":true,"assigned":1.})
	Realm.review(site,guard)
	check(guard.illness<pressure,"A staffed well mitigates siege disease")

func _initialize()->void:
	frontier()
	regions()
	succession_route()
	treaties()
	economy()
	logistics()
	migration()
	print("LIVING_REALMS %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
