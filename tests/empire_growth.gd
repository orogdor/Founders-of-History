extends SceneTree

const Founding=preload("res://scripts/settlement_rules.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Economy=preload("res://scripts/economy_rules.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func building(kind:String,ready:=true)->Dictionary:
	return {"type":kind,"ready":ready,"team":1,"hp":100.}

func village_crews()->void:
	var town:={"team":0,"c":0,"r":0,"villagePlan":true}
	var a:={"c":2,"r":0,"economy":{"buildings":[building("hunter")]}}
	var b:={"c":0,"r":2,"villageWork":true}
	check(Rural.village_goal(8,0)==0 and Rural.village_goal(30,0)==5,"Village budget grows with local population")
	check(Rural.village_goal(100,0)==5 and Rural.village_goal(100,1)==7,"Era limits local survey costs")
	check(Rural.village_home_error(town,a).is_empty(),"A player can build beside a working business")
	a.economy.buildings.append_array([building("house"),building("house",false)])
	check(not Rural.village_home_error(town,a).is_empty(),"Unfinished homes reserve their slots")
	a.economy.buildings=[building("farm")]
	check(not Rural.village_home_error(town,a).is_empty(),"An empty farm does not qualify")
	a.economy.buildings.append(building("field"))
	check(Rural.village_home_error(town,a).is_empty(),"Active farm supports homes")
	a.economy.buildings=[building("lumber"),building("house"),building("house")]
	check(not Rural.recoverable(a),"Do not replace an active workplace")
	a.economy.buildings[0].timberExhausted=true
	check(Rural.recoverable(a),"Existing homes qualify for a new trade when timber runs out")
	a.economy.buildings.append(building("hunter",false))
	check(not Rural.recoverable(a),"Do not order two replacements at once")
	town.team=1
	var jobs:=[{"ctx":town,"index":0,"building":building("warehouse",false)},{"ctx":a,"index":0,"building":building("house",false)},{"ctx":b,"index":0,"building":building("lumber",false)}]
	var workers:=[{"materialLoad":5.,"materialJob":"0:0:0"}]
	for i in 5:workers.append({"job":"0:0:0"})
	var assigned:=preload("res://scripts/builder_sim.gd").assign_sites(town,jobs,workers,6)
	check(assigned[0]==0 and 1 in assigned and 2 in assigned,"Village crews preserve loaded town carts and cover two sites")

func _initialize()->void:
	village_crews()
	var city:={"id":7,"team":1,"c":6,"r":7,"economy":Economy.initial_state(4,"continents",2),"training":[],"districts":{},"world":{"resources":[]}}
	var realm:Dictionary=city.economy.realms[1]
	var stock:Dictionary=realm.resources
	realm.pop=16.
	stock.merge({"wood":90.,"stone":55.,"water":0.,"bread":100.},true)
	var state:={"seed":4242,"time":1800.,"ages":[0,0],"cities":[city],"units":[],"armies":[],"settlers":[],"nextSettler":2,"research":[{},{"known":["settlement","hunting","warfare"]}]}
	city.economy.buildings=[building("hall"),building("house"),building("house"),building("house"),building("hunter")]
	check(AISettlement.recruit(state,city).is_empty(),"No safe drinking water")
	city.waterFetchV267=true
	realm.waterShortage=true
	check(AISettlement.recruit(state,city).is_empty(),"Never found a colony during a water shortage")
	realm.waterShortage=false
	var result:=AISettlement.recruit(state,city)
	check(result.has("settler") and stock.wood==45 and stock.stone==35 and realm.pop==14,"Founding pays for materials and transfers residents")
	check(AISettlement.recruit(state,city).is_empty(),"Only one expedition from a town")
	var claims:={"15:7":city,"14:7":city,"16:7":{"id":8,"team":0},"17:7":{"id":-3,"team":1}}
	var settler:Dictionary=result.settler
	check(not Founding.claimed_site(settler,"15:7",claims),"An unused edge of the home county can host a new town")
	check(Founding.claimed_site(settler,"14:7",claims),"Protect the centre")
	check(Founding.claimed_site(settler,"16:7",claims),"Cannot take another country's tile")
	check(Founding.claimed_site(settler,"17:7",claims),"Village claims are protected")
	city.districts["15:7"]={"c":15,"r":7}
	check(Founding.claimed_site(settler,"15:7",claims),"Do not displace a district")
	state.settlers.append({"team":1,"aiSettlementGoal":{"c":22,"r":7}})
	state.settlers.append({"team":0,"aiSettlementGoal":{"c":35,"r":7}})
	var targets:=AISettlement.other_destinations(state,settler)
	check(targets.size()==1 and not Founding.spaced(21,8,targets),"Concurrent expeditions avoid the same site without reading rival plans")
	check(not AISettlement.policy(5000,0,2,0,30,200,0,true).allow,"Two Stone Age centres")
	var camp:={"id":1,"c":15,"r":9,"kind":"orc","members":[{"hp":100}]}
	state.mythicWorld={"sites":[camp]}
	state.explored=[{},{}]
	check(AISettlement.route_hazards(state,1).is_empty(),"Unknown camps do not reveal themselves through pathfinding")
	state.explored[1]["15:9"]=true
	check(AISettlement.route_hazards(state,1).has("14:9"),"An active camp makes its approaches unsafe")
	camp.pacifiedUntil=state.time+600.
	check(AISettlement.route_hazards(state,1).is_empty(),"A truce opens the route again")
	check(GrowthBalance.frontier_pressure(2,333,1000) and not GrowthBalance.frontier_pressure(2,334,1000),"One third of land")
	check(not GrowthBalance.frontier_pressure(1,0,1000),"Bronze Age cannot trigger frontier pressure")
	check(AISettlement.policy(9600,2,5,1,24,100,8400,true,true).allow,"An established Iron Age realm can open a second frontier")
	check(not AISettlement.policy(9600,2,5,1,24,100,8400,true,false).allow,"Normal pace after coverage target")
	check(not AISettlement.policy(9600,2,5,1,24,20,8400,true,true).allow,"Frontier never overrides food reserves")
	city.villagePlan=true
	var village:={"c":8,"r":7,"economy":{"buildings":[building("lumber"),building("house",false)]}}
	city.districts={"8:7":village,"7:7":{"c":7,"r":7,"economy":{"buildings":[building("house",false),building("quarry")]}}}
	var sites:=Rural.settlement_sites(city,{"8:7":city,"7:7":city})
	check(sites.size()==1 and is_same(sites[0].ctx,village),"An unfinished suburb cannot block village work")
	check(Rural.village_kind(city,village).is_empty(),"A planned building is not a village")
	village.economy.buildings[1].ready=true
	village.economy.buildings.append(building("house"))
	check(not Rural.village_kind(city,village).is_empty(),"Two completed houses plus a workplace")
	village.economy.buildings[0].disabled=true
	check(Rural.village_kind(city,village).is_empty(),"Closed workshop cannot count")
	city.districts={}
	state.ages[1]=1
	state.research[1].known.append_array(["bronze","archery"])
	city.economy.buildings.append(building("barracks"))
	stock.bronze=0.
	stock.water=70.
	check(GrowthBalance.army_capacity(2,1)==16,"Two town Bronze Age field army")
	AIMilitary.tick(state,city)
	check(city.training.size()==1 and city.training[0].kind=="axeman" and stock.stone==25 and stock.wood==35 and realm.pop==13,"Before bronze smelting a Bronze Age town still levies Stone Age melee, not only slings")
	check(EraAvailability.unit_successor(state,1,"spearman")=="bronze_spearman" and EraAvailability.unit_successor(state,1,"spearman",{"buildings":city.economy.buildings,"resources":stock})==null,"Bronze spearmen replace wooden ones only once the town can arm them")
	city.training.clear()
	state.time+=120.
	state.armies=[{"id":1,"team":1,"c":6,"r":7,"path":[]}]
	state.units=[{"kind":"slinger","team":1,"armyId":1,"hp":100}]
	stock.bronze=8.
	check(EraAvailability.unit_successor(state,1,"spearman",{"buildings":city.economy.buildings,"resources":stock})=="bronze_spearman","With bronze in store the town arms bronze spearmen instead")
	AIMilitary.tick(state,city)
	check(city.training.size()==1 and city.training[0].get("upgradeSource")==0 and stock.bronze<8. and realm.pop==13,"Refit with bronze without removing another resident")
	city.training.clear()
	state.time+=120.
	stock.bronze=0.
	while state.units.size()<GrowthBalance.army_capacity(1,1):
		state.units.append(state.units[0].duplicate())
	AIMilitary.tick(state,city)
	check(city.training.is_empty() and realm.pop==13,"A full field army should not take more residents")
	stock.bronze=0.
	city.economy.buildings.append(building("bronze_foundry"))
	check(EraAvailability.unit_successor(state,1,"axeman",{"buildings":city.economy.buildings,"resources":stock})=="bronze_axeman","A working bronze foundry is enough to retire stone axes")
	state.ages[1]=2
	state.research[1].known.append_array(["iron","iron_weapons"])
	check(EraAvailability.unit_successor(state,1,"slinger")!=null,"Upgraded archers eventually replace slings")
	print("EMPIRE_GROWTH ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
