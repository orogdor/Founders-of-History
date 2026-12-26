extends SceneTree
## Army pay and hired companies, extra hands, great works, the stages of a water
## shortage, the kinds of bandit raids and the bandit camp.
const Pay=preload("res://scripts/army_pay.gd")
const Hire=preload("res://scripts/mercenaries.gd")
const Hands=preload("res://scripts/extra_hands.gd")
const Works=preload("res://scripts/great_works.gd")
const Water=preload("res://scripts/water_supply.gd")
const Kinds=preload("res://scripts/raid_kinds.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(label)

func town(gold:float,pop:=30.)->Dictionary:
	return {"id":1,"name":"Alevila","c":5,"r":5,"team":0,"world":{"resources":[],"workers":{}},"foundedAt":0.,
		"economy":{"time":0.,"buildings":[{"type":"hall","x":0.,"z":0.,"hp":900.,"ready":true},{"type":"market","x":20.,"z":0.,"hp":300.,"ready":true}],
		"realms":[{"pop":pop,"resources":{"gold":gold,"bread":100.,"wood":60.,"stone":60.},"log":[]}]}}

func world(home:Dictionary,age:=1)->Dictionary:
	return {"seed":4,"time":7200.,"tempo":"normal","ages":[age],"research":[{"known":[]}],"cities":[home],"units":[],"armies":[],"landmarks":[],"raidsV276":[],"explored":[{}]}

func _initialize()->void:
	pay();labour();works();water();raids();camp()
	print("GOLD_WATER_BANDITS checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)

func pay()->void:
	var home:=town(200.);var state:=world(home)
	for kind:String in ["axeman","bronze_axeman","bronze_axeman"]:state.units.append({"kind":kind,"team":0,"armyId":1,"cityId":1,"hp":50.,"grade":"standard"})
	state.armies.append({"id":1,"team":0,"c":5,"r":5,"path":[]})
	check(is_equal_approx(Pay.bill(state,0),Pay.PAY[1]*2.),"Stone Age warriors serve free, Bronze Age soldiers are paid")
	Pay.tick(state,60.)
	check(is_equal_approx(float(home.economy.realms[0].resources.gold),200.-Pay.PAY[1]*2.),"Pay comes out of the town treasury")
	check(Pay.unpaid(state,0)==0.,"A paid army has no complaint")
	home.economy.realms[0].resources.gold=0.
	var pop:=float(home.economy.realms[0].pop)
	for i in 7:Pay.tick(state,60.)
	check(state.units.all(func(u):return u.hp>0.),"Soldiers are patient for some minutes")
	for i in 2:Pay.tick(state,60.)
	check(state.units.filter(func(u):return u.hp<=0.).size()==1 and state.units.size()==3,"Then one unit goes home and the list keeps its order")
	check(float(home.economy.realms[0].pop)==pop+1.,"The soldier becomes a resident again")
	home.economy.realms[0].resources.gold=500.
	for i in 6:Pay.tick(state,60.)
	check(Pay.unpaid(state,0)==0.,"Regular pay restores order")
	var before:=float(home.economy.realms[0].resources.gold)
	var deal:=Hire.offer(state,home)
	check(deal==Hire.offer(state,home),"Asking twice does not change the offer")
	var made:=Hire.hire(state,home)
	check(not made.has("error") and state.units.filter(func(u):return u.get("mercenary",false)).size()==Hire.UNITS,"A company joins at once")
	check(is_equal_approx(before-float(home.economy.realms[0].resources.gold),float(deal.price)) and float(home.economy.realms[0].pop)==pop+1.,"It costs gold and no residents")
	check(Hire.hire(state,home).has("error"),"Only one company per visit")
	home.economy.realms[0].resources.gold=0.
	for i in 3:Pay.tick(state,60.)
	check(state.units.filter(func(u):return u.get("mercenary",false) and u.hp>0.).size()<Hire.UNITS,"Hired men leave soon without pay")
	state.ages[0]=0
	check(Hire.hire(state,home).has("error"),"No companies in the Stone Age")

func labour()->void:
	var home:=town(100.);var state:=world(home)
	var site:={"type":"warehouse","hp":100.,"ready":false,"progress":0.}
	var cost:=Hands.price(state,0,site)
	check(cost>0 and Hands.speed(site)==1.,"Work has a price")
	check(not Hands.hire(state,home,site).has("error") and Hands.speed(site)==3.,"Paid hands triple the pace")
	check(is_equal_approx(float(home.economy.realms[0].resources.gold),100.-cost),"The price is paid once")
	check(Hands.hire(state,home,site).has("error"),"Nobody pays twice for one site")
	var economy:Dictionary=home.economy
	economy.realms[0].resources={"gold":500.,"stone":200.,"wood":200.}
	economy.realms[0].team=0
	for b:Dictionary in economy.buildings:b.team=0;b.parent=0
	var made:=Economy.place_building(economy,0,"standing_stones",Vector2(-30,30),func(_x,_z,_t):return true,Callable(),true)
	check(made.has("building"),"The stones can be ordered: "+str(made.get("error","")))
	if made.has("building"):
		check(float(made.building.materialsTotal)==94.,"Gold is not carted to the site")
		check(float(economy.realms[0].resources.gold)==360.,"But it is spent")

func works()->void:
	var home:=town(0.)
	check(Works.happiness(home)==0.,"No work, no pride")
	home.economy.buildings.append({"type":"great_fountain","hp":100.,"ready":true})
	home.economy.buildings.append({"type":"great_fountain","hp":100.,"ready":true})
	check(Works.happiness(home)==3.,"A second fountain adds nothing")
	var state:=world(home,2);state.research[0].known=["lined_wells"]
	check("only one" in Rules.urban_rule(state,home,{"mountain":false,"deposits":{}},"great_fountain",false),"Each town raises one fountain")
	for kind:String in Works.TYPES:
		check(Economy.DATA.data.buildings.has(kind) and float(Economy.DATA.data.buildings[kind].cost.gold)>=90.,"Great works cost gold: "+kind)
		var model:=Works.create(kind,2,3)
		check(model.get_child_count()>0,"Model of "+kind)
		model.free()
		model=Works.create(kind,2,3,false)
		check(model.get_children().any(func(n):return n.has_meta("early_stage")),"It rises in stages: "+kind)
		model.free()
	check(Works.solid("triumphal_arch",Vector2(2.6,0)) and not Works.solid("triumphal_arch",Vector2(0,0)),"One can walk through the arch")

func water()->void:
	var home:=town(0.,90.);var realm:Dictionary=home.economy.realms[0]
	home.waterFetchV267=true
	var wells:=[{"type":"well","hp":50.,"ready":true}]
	Water.review(home,realm,wells,false,60.)
	check(int(home.waterServed)==52 and Water.stage(home)==0,"One dry minute is no crisis")
	var seen:=[]
	for i in 16:
		Water.review(home,realm,wells,false,60.);seen.append(Water.stage(home))
	check(seen.has(1) and seen.has(2) and seen.has(3) and seen.back()==4,"The shortage grows stage by stage")
	check(Water.discontent(home)>Water.DISCONTENT[2] and Water.growth(home)<1.,"Each stage weighs more")
	var gone:=0
	for i in 10:gone+=int(Water.leaves(home))
	check(gone==2,"In the last stage a family leaves every five minutes")
	check(Water.wells_wanted(home)==2 and "52 of 90" in Water.message(home),"The town says how many wells it lacks")
	var night:=float(home.waterStrain)
	Water.review(home,realm,wells,false,1300.)
	check(float(home.waterStrain)==night,"Nights change nothing")
	for i in 3:wells.append({"type":"well","hp":50.,"ready":true})
	for i in 20:Water.review(home,realm,wells,false,60.)
	check(Water.stage(home)==0,"New wells end the shortage")

func camp_site()->Dictionary:
	for i in 200:
		var site:={"id":"village-%d"%i,"kind":"village","c":12,"r":5}
		if Discoveries.village_type(site)=="raiders":return site
	return {}

func raids()->void:
	var home:=town(300.,40.);var state:=world(home)
	home.economy.buildings.append({"type":"pasture","hp":100.,"ready":true,"mythicHerd":8})
	home.economy.realms[0].resources.meat=20.
	var camp:=camp_site();state.landmarks.append(camp)
	check(Kinds.choose(state,camp,home,150.)=="plunder","A young town meets plain robbers first")
	home.raidsSeen=2
	var last:="";var kinds:={}
	for i in 40:
		state.time=7200.+i*420.
		var chosen:=Kinds.choose(state,camp,home,150.)
		check(chosen!=last,"The same band never comes twice in a row")
		home.lastRaidKind=chosen;last=chosen;kinds[chosen]=true
	check(kinds.size()==4,"All four kinds come sooner or later")
	var raid:={"id":"r1","from":camp.id,"to":1,"start":state.time,"eta":150,"pressure":10,"fc":12,"fr":5}
	Kinds.shape(state,raid,camp,home,"ransom")
	check(int(raid.ransom)>=20 and int(raid.ransom)<=105 and int(raid.eta)>150,"A demand stays within the town's means and leaves time")
	state.raidsV276=[raid]
	var made:=Kinds.pay(state,"r1")
	check(int(made.get("paid",0))==int(raid.ransom) and state.raidsV276.is_empty() and int(camp.boldness)==1,"Paying sends them home but makes them bolder")
	check(Kinds.pay(state,"r1").has("error"),"Nobody pays twice")
	raid={"id":"r2","from":camp.id,"to":1,"start":state.time,"eta":150,"pressure":10,"fc":12,"fr":5}
	Kinds.shape(state,raid,camp,home,"cattle")
	var wood:=float(home.economy.realms[0].resources.wood)
	Raids.settle(state,raid,home,home,{"full":false,"some":false,"strength":0,"pressure":7})
	check(int(home.economy.buildings.back().mythicHerd)<8 and float(home.economy.realms[0].resources.wood)==wood,"Cattle thieves take animals and leave the timber")
	check(float(camp.booty.get("meat",0))>0. and float(camp.booty.gold)>0.,"The camp keeps what it took")

func camp()->void:
	var home:=town(0.,40.);var state:=world(home)
	var site:=camp_site();site.booty={"gold":50.,"wood":10.};state.landmarks.append(site)
	check(Kinds.attackers(state).is_empty(),"No army, no assault")
	state.armies.append({"id":3,"team":0,"c":12,"r":5,"path":[]})
	state.units.append({"kind":"bronze_axeman","team":0,"armyId":3,"hp":50.})
	check(not Kinds.attackers(state).is_empty(),"An army in the camp attacks")
	state.raidsV276=[{"id":"x","from":site.id,"to":1}]
	Kinds.settle_camp(state,site,false)
	check(Kinds.attackers(state).is_empty() and Kinds.alive(site),"After a defeat both sides rest")
	state.time+=400.
	var news:=Kinds.settle_camp(state,site,true)
	check(news.size()==1 and not Kinds.alive(site) and state.raidsV276.is_empty(),"A burned camp sends nobody")
	check(float(home.economy.realms[0].resources.gold)>=70. and float(home.economy.realms[0].resources.wood)==70.,"The booty comes home")
	state.time+=Kinds.CAMP_PEACE-10.
	check(Kinds.return_camps(state).is_empty(),"The peace lasts")
	state.time+=20.
	check(Kinds.return_camps(state).size()==1 and Kinds.alive(site),"Outlaws return after a while")
