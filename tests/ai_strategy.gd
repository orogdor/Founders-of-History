extends SceneTree
## Rivals weigh strength before a war, prepare and feed a campaign, guard their towns,
## break off hopeless attacks and put idle gold and metal to use.
const Military=preload("res://scripts/ai_military.gd")
const Strategy=preload("res://scripts/ai_strategy.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Planner=preload("res://scripts/ai_build_planning.gd")
const Econ=preload("res://scripts/economy_rules.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func town(id:int,team:int,c:int,r:int,pop:=20.)->Dictionary:
	var economy:=Econ.initial_state(7,"continents",2)
	economy.buildings=[{"type":"hall","x":0,"z":0,"team":team,"hp":1200,"ready":true}]
	economy.realms[team].pop=pop
	return {"id":id,"team":team,"c":c,"r":r,"name":"Town %d"%id,"economy":economy,"world":{"resources":[]},"districts":{},"foundedAt":0.}

func add(city:Dictionary,type:String,more:={})->Dictionary:
	var b:={"type":type,"x":9.,"z":9.,"team":city.team,"hp":300.,"ready":true}.merged(more)
	city.economy.buildings.append(b)
	return b

func squads(state:Dictionary,team:int,army:int,count:int,kind:="axeman",more:={})->void:
	var full:=float(Econ.DATA.data.troops[kind].hp)
	for i in count:state.units.append({"team":team,"armyId":army,"kind":kind,"hp":full,"maxHp":full}.merged(more))

func army(state:Dictionary,team:int,id:int,c:int,count:int,kind:="axeman",more:={})->Dictionary:
	var a:={"team":team,"id":id,"c":c,"r":10,"path":[]}
	state.armies.append(a);squads(state,team,id,count,kind,more)
	return a

func world(distance:int)->Dictionary:
	return {"seed":7,"time":7300.,"peaceUntilV276":0.,"ages":[1,1],"rulers":{"1":"Conqueror"},"research":[{"known":[]},{"known":["warfare","bronze"]}],
		"cities":[town(1,0,10,10),town(2,1,10+distance,10,40.)],"settlers":[],"units":[],"armies":[],"ships":[],"landmarks":[],"explored":[{},{"10:10":1}],"events":[],"nextArmyId":50}

func line(from:Dictionary,to:Dictionary,_team:int)->Variant:
	var path:=[]
	var c:=int(from.c)
	while c!=int(to.c):
		c+=signi(int(to.c)-c)
		path.append({"c":c,"r":int(to.r)})
	return path

func nowhere(_from:Dictionary,_to:Dictionary,_team:int)->Variant:
	return null

func test_worth()->void:
	var spear:=Strategy.worth({"kind":"spearman","hp":250.})
	check(is_equal_approx(spear,1.),"A Stone Age spearman is the measure")
	check(Strategy.worth({"kind":"bronze_axeman","hp":310.})>spear*1.3 and Strategy.worth({"kind":"scout","hp":110.})==0.,"Bronze counts for more and scouts for nothing")
	check(Strategy.worth({"kind":"axeman","hp":780.,"maxHp":780.,"experienceMultiplier":2.78})>Strategy.worth({"kind":"axeman","hp":280.})*4.,"Veterans are worth several recruits")
	var state:=world(30)
	var bare:=Strategy.town_worth(state,state.cities[0])
	state.cities[0].perimeterIntegrity={"closed":true}
	add(state.cities[0],"stonetower")
	check(Strategy.town_worth(state,state.cities[0])>bare*1.2,"Walls and towers make a town harder to take")

func test_seasoning()->void:
	var state:=world(40)
	var host:=army(state,1,1,50,6)
	Raids.settle(state,{"id":"x","from":"camp","to":2,"age":1,"pressure":8,"fc":60,"fr":10},state.cities[1],state.cities[1],{"full":true,"some":true,"military":6,"civic":0,"strength":9.})
	check(float(host.get("xp",0))>500. and int(host.level)>=3,"A rival's soldiers learn from beating bandits")

func test_campaign()->void:
	var state:=world(60)
	var home:Dictionary=state.cities[1]
	home.economy.realms[1].resources.bread=900.
	var host:=army(state,1,1,70,14,"axeman",{"rations":1.})
	Military.plan_war(state,1,line)
	check(state.get("aiCampaign",{}).has("1") and not Diplomacy.at_war(state,0,1),"A distant war is prepared before it is declared")
	Military.plan_war(state,1,line)
	check(host.has("marchMinutes") and not Diplomacy.at_war(state,0,1),"The army waits until its food is packed")
	Supply.review(state,line)
	var need:=Strategy.rations_needed(60)
	check(Strategy.packed(state,[host],60)>=.85,"The town's stores fill the packs for a march of sixty tiles")
	Military.plan_war(state,1,line)
	var out:Array=state.armies.filter(func(a):return a.has("strike"))
	check(Diplomacy.at_war(state,0,1) and out.size()==1 and out[0].path.size()==60,"War is declared on the day the army marches")
	if out.is_empty():return
	var marcher:Dictionary=out[0]
	for minute in roundi(60*1.25):
		if minute%5==4:
			for i in 4:
				if not marcher.path.is_empty():
					var step:Dictionary=marcher.path.pop_front();marcher.c=step.c
		state.time+=60.
		Supply.review(state,nowhere)
	check(int(marcher.get("hungry",0))==0 and int(marcher.c)<=12,"It is still fed at the enemy's gates")
	check(Diplomacy.campaigning(state,0,1) or marcher.path.is_empty(),"A marching army keeps the war alive")
	var weak:=world(60)
	army(weak,1,1,70,6)
	army(weak,0,2,10,9,"bronze_axeman")
	Military.plan_war(weak,1,line)
	check(weak.get("aiCampaign",{}).is_empty() and not Diplomacy.at_war(weak,0,1),"No war is started against a stronger town")

func test_strike_and_defence()->void:
	var state:=world(40)
	Diplomacy.set_relation(state,0,1,"war")
	var strike:=army(state,1,1,30,6)
	strike.strike=1;strike.path=line(strike,state.cities[0],1)
	army(state,0,2,10,14,"bronze_axeman")
	Strategy.review_strikes(state,1,line)
	check(not strike.has("strike") and int(strike.path.back().c)==50 and Strategy.avoided(state,1,state.cities[0]),"A hopeless attack turns back and the town is left alone for a while")
	var alarm:=world(40)
	Diplomacy.set_relation(alarm,0,1,"war")
	for c in range(30,60):alarm.explored[1]["%d:10"%c]=1
	army(alarm,0,2,40,10)
	var helper:=army(alarm,1,3,62,8)
	var free:=Strategy.defend(alarm,1,[helper],line)
	check(free.is_empty() and helper.get("homeGuard")==2 and int(helper.path.back().c)==50,"The nearest army is called to a threatened town")
	alarm.armies.remove_at(0)
	Strategy.defend(alarm,1,[],line)
	check(not helper.has("homeGuard"),"It is released once the danger has passed")

func test_arms()->void:
	var state:=world(40)
	var city:Dictionary=state.cities[1]
	add(city,"barracks")
	var shop:=add(city,"bronze_foundry",{"tenure":"rented","ownerFamily":"9","shopClosed":true,"lossReviews":3})
	city.familyAccounts={"9":{"gold":2.,"goods":{"bronze":9.}}}
	var stock:Dictionary=city.economy.realms[1].resources
	stock.gold=400.;stock.bread=300.;stock.bronze=0.;stock.wood=100.
	army(state,1,1,50,5)
	Strategy.order_arms(state,city)
	check(not shop.shopClosed and float(stock.bronze)>=8.9 and float(stock.gold)<400.,"The town pays its founder to reopen and buys his bronze")
	check(float(city.armsBronze)>12.,"Old squads raise the order")
	check(Strategy.modernize(state,city,Military.choices(state,1,city)) and city.training[0].has("upgradeSource"),"Stone axes are exchanged for bronze")
	check(float(city.economy.realms[1].pop)==40.,"Re-equipping takes no residents")
	add(city,"market")
	stock.gold=100.
	check(not Strategy.hire(state,city),"A poor realm hires nobody")
	stock.gold=900.
	check(Strategy.hire(state,city) and state.units.any(func(u):return u.get("mercenary",false)),"A rich one hires the company in town")

func test_saw()->void:
	var state:=world(40)
	var city:Dictionary=state.cities[1]
	add(city,"lumber")
	check(Planner.vital_work(state,city,city.economy.buildings,5)=="saw","The largest town plans a saw ahead of the next age")
	state.cities.append(town(3,1,60,10,55.))
	check(Planner.vital_work(state,city,city.economy.buildings,5)=="","A smaller town leaves it to the largest")

func test_wagon()->void:
	var state:=world(12)
	var host:=army(state,1,1,30,10,"axeman",{"rations":0.})
	host.shortageReviews=5
	state.supplyWagons=[{"id":1,"from":2,"army":1,"team":1,"manifest":{},"cargo":2.,"c":22,"r":10,"path":[{"c":23,"r":10}],"departed":state.time}]
	Supply.review(state,line)
	check(not host.path.is_empty() and int(host.path.back().c)==22,"A starving army goes home instead of waiting for two loaves")

func regional_growth()->void:
	var s:=world(10)
	var centre:Dictionary=s.cities[1]
	var supplier:=town(3,1,25,10,15)
	s.cities.append(supplier)
	s.shipments=[]
	var rural=preload("res://scripts/ai_rural.gd")
	var market:=town(4,1,22,10)
	for i in 3:add(market,"house")
	add(market,"quarry")
	check(not rural.market_town(market),"Homes alone cannot unlock an urban charter")
	add(market,"trading_post")
	check(rural.market_town(market) and rural.village_kind(centre,market)=="Market town","Working market and industry promote the village")
	check(rural.county_capacity(market)==2,"Market towns may support five non-residential sites")
	var enemy:Dictionary=s.cities[0]
	add(enemy,"harbor")
	var visible:=Military.strategic_value(s,1,centre,enemy)
	s.explored[1].clear()
	check(visible>0. and Military.strategic_value(s,1,centre,enemy)==0.,"Hidden port is not a military objective")
	s.ages.append(1)
	s.relations={}
	s.relations[Diplomacy.pair(1,2)]={"status":"friendly","allied":true}
	s.relations[Diplomacy.pair(1,0)]={"status":"war"}
	s.relations[Diplomacy.pair(2,0)]={"status":"war","aggressor":2,"claim":enemy.id}
	check(Diplomacy.common_front(s,1,enemy),"Allies can concentrate on an existing claim")
	s.relations[Diplomacy.pair(2,0)].status="neutral"
	check(not Diplomacy.common_front(s,1,enemy),"A separate peace ends coordination")
	s.research[1].active="iron"
	supplier.economy.realms[1].resources={"wood":100.,"stone":22.}
	centre.economy.realms[1].resources={"wood":1.,"stone":10.,"gold":80.}
	var treasury=preload("res://scripts/ai_treasury.gd")
	var missing:Dictionary=treasury.prepare_transition(s,1,[centre,supplier])
	check(missing.stone==18. and centre.transitionReserve.stone==28. and supplier.transitionReserve.stone==22.,"One national reservation shared across two towns")
	check(Planner.reserves_needed_foundation(s,centre,"inn",[],{"stone":5.}),"Luxury project cannot consume the transition reserve")
	s.research[1].active=null
	treasury.prepare_transition(s,1,[centre,supplier])
	check(not centre.has("transitionReserve"),"Reserves released after changing plans")
	var w=preload("res://scripts/world_merchants.gd")
	w.renew_supply(s,centre,[centre,supplier],{2:{"wood":40.},3:{"wood":30.}})
	check(centre.get("supplyAgreements",{}).get("wood",{}).get("source")==3,"Nearby surplus earns a supply agreement")
	s.time+=121.
	supplier.economy.realms[1].resources.wood=2.
	w.renew_supply(s,centre,[centre,supplier],{2:{"wood":40.},3:{"wood":30.}})
	check(centre.supplyAgreements.is_empty(),"An exhausted supplier is released")
	var local=preload("res://scripts/detail_travellers.gd")
	var lane:=PackedVector2Array([Vector2.ZERO,Vector2(27,0),Vector2(27,27)])
	check(local.freight_pose(lane,1.).load<1. and local.freight_pose(lane,6.).moving,"Load first, then travel")
	check(local.freight_pose(lane,15.).z>0. and local.freight_pose(lane,24.).load<1. and local.freight_pose(lane,27.).is_empty(),"Follow the street, unload, then despawn")

func _initialize()->void:
	regional_growth()
	test_worth()
	test_seasoning()
	test_campaign()
	test_strike_and_defence()
	test_arms()
	test_saw()
	test_wagon()
	print("AI_STRATEGY checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
