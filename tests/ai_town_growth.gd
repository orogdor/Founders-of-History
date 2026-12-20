extends SceneTree
const Growth=preload("res://scripts/ai_growth_policy.gd")
const Planner=preload("res://scripts/ai_build_planning.gd")
const Urban=preload("res://scripts/historic_urban.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Settlers=preload("res://scripts/ai_settlement.gd")
const Settlement=preload("res://scripts/settlement_rules.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func building(kind:String,x:=0.,z:=0.)->Dictionary:return {"type":kind,"x":x,"z":z,"hp":350.,"ready":true,"team":0}
func _initialize()->void:run.call_deferred()
func run()->void:
	var families:={"team":1,"economy":{"realms":[{},{"pop":30.}],"buildings":[]},"familyAccounts":{}}
	for i in 12:families.familyAccounts[str(i)]={"gold":25.}
	for i in 11:families.economy.buildings.append(building("house"))
	check(Growth.independent_home(families),"The last funded household can request a plot in a growing town")
	families.economy.buildings.append(building("house"))
	check(not Growth.independent_home(families),"No additional homes when every household has one")
	for age in 6:
		var period:={"ages":[0,age]}
		check(Growth.needs_masonry(period,families)==(age in [1,2,3]),"Enclosure priority in age %d"%age)
		families.bronzeStoneCurtain=true
		check(not Growth.needs_masonry(period,families),"Completed masonry releases construction priority")
		families.erase("bronzeStoneCurtain")
	var town:Dictionary={"id":9,"name":"QA","team":0,"c":3,"r":3,"economy":Economy.initial_state(4,"continents",1),"world":{"resources":[]}}
	var state:Dictionary={"ages":[2],"research":[{"known":[],"active":null}],"time":1800.,"seed":4,"cities":[town],"units":[],"settlers":[],"nextSettler":2}
	for key in town.economy.realms[0].resources:town.economy.realms[0].resources[key]=100.
	town.economy.realms[0].pop=8.
	town.economy.buildings=[building("hall"),building("house",15,0),building("house",30,0),building("house",45,0),building("house",60,0)]
	var capacity:=Economy.housing_capacity(town.economy.buildings)
	check(not Growth.needs_housing(town.economy.buildings,capacity-5.),"Housing demand uses actual capacity and does not request empty houses")
	check(Growth.needs_housing(town.economy.buildings,capacity),"A full town requests new housing")
	check(not Growth.can_develop("house",town),"Existing spare housing prevents the generic development list from adding houses")
	var planner:=Planner.new();planner.choose(state,town,func(type):return "" if type=="house" else "locked")
	check(not planner.candidates.any(func(c):return c.type=="house"),"Real AI choice cannot bypass the spare-capacity gate")
	var crowded:=town.duplicate(true)
	var cash:Dictionary=crowded.economy.realms[0]
	cash.pop=22.;cash.resources.bread=0.;cash.resources.water=0.;cash.foodShortage=true
	var farm:=building("farm");farm.assigned=1.
	crowded.economy.buildings.append(farm)
	var street_rule:=func(type):return "" if type in ["market","trading_post"] else "locked"
	var alternative:Variant=planner.choose(state,crowded,street_rule,["market"])
	check(alternative!=null and alternative.type=="trading_post","A failed square survey permits a smaller public exchange in an established hungry town")
	var queue:=crowded.duplicate(true)
	for i in 4:queue.economy.buildings.append(building("house"))
	var remote:=building("fisher");remote.ready=false
	var local:=building("house");local.ready=false
	queue.economy.buildings.append_array([remote,local,local.duplicate()])
	check(planner.choose(state,queue,street_rule,["market"])==null,"Three local sites still exhaust the municipal queue")
	var blocked:=queue.duplicate(true)
	for site in blocked.economy.buildings:
		if not site.ready:site.deliveryRetryAfter=float(state.get("time",0))+300.
	check(planner.choose(state,blocked,street_rule,["market"])!=null,"An entirely deferred queue leaves room for one accessible project")
	blocked.economy.buildings.back().erase("deliveryRetryAfter")
	check(planner.choose(state,blocked,street_rule,["market"])==null,"An active job closes the emergency slot")
	queue.districts={"6:3":{"c":6,"r":3,"economy":{"buildings":[remote]}}}
	var exception:Variant=planner.choose(state,queue,street_rule,["market"])
	check(exception!=null and exception.type=="trading_post","Remote haul leaves one place for the town's first market")
	queue.economy.buildings.append(building("trading_post"))
	check(planner.choose(state,queue,street_rule)==null,"An established exchange cannot use the first-market exception")
	farm.assigned=0.
	check(planner.choose(state,crowded,street_rule,["market"])==null,"An idle farm cannot unlock emergency market construction")
	farm.assigned=1.;cash.resources.wood=0.
	check(planner.choose(state,crowded,street_rule,["market"])==null,"A fallback market must still be paid for")
	town.economy.realms[0].pop=3.
	check(not Planner.foundation_needs(state,town,func(_type):return "").has("study"),"A three-person hamlet prioritizes livelihoods before its first school")
	var iron_hamlet:=town.duplicate(true);iron_hamlet.economy.buildings=[building("hall")];iron_hamlet.economy.realms[0].resources.clay=0.
	check(Planner.foundation_needs(state,iron_hamlet,func(_type):return "").has("claypit"),"Iron Age founding requests the clay supplier needed by its first house")
	check(Growth.can_develop("claypit",iron_hamlet),"Small founding population cannot block its basic clay supplier")
	check(Rural.useful(state,iron_hamlet).has("claypit"),"A missing local clay deposit requests a rural supplier")
	var startup:=Planner.new();var decision:Variant=startup.choose(state,iron_hamlet,func(type):return "" if type in ["house","claypit"] else "locked")
	check(decision is Dictionary and decision.type=="claypit","Actual Iron Age choice builds the input supplier instead of deadlocking on unavailable clay")
	check(not Growth.can_develop("siegeworkshop",town),"Tiny hamlets do not commission siege workshops")
	town.economy.realms[0].pop=20.
	town.economy.buildings.append(building("study",0,20))
	check(not Growth.can_develop("academy",town),"One school is sufficient for a small town before another education building")
	var educated:=town.duplicate(true);educated.economy.realms[0].pop=12.;educated.economy.buildings.append(building("scriptorium",15,20))
	var learned:=state.duplicate(true);learned.research[0].known=["learning","writing","philosophy"]
	var education_needs:=Planner.foundation_needs(learned,educated,func(_type):return "")
	check(education_needs.has("academy") and Growth.can_develop("academy",educated,education_needs),"Older schools cannot block the next researched era's essential education building in a twelve-person town")
	town.economy.realms[0].resources.bread=0.;town.economy.realms[0].resources.water=0.
	check(not Growth.can_develop("inn",town),"Missing drinking water blocks prestige development")
	check(Growth.can_develop("well",town),"Water shortage never blocks its well remedy")
	var riverside:=town.duplicate(true)
	riverside.waterFetchV267=true
	riverside.economy.realms[0].pop=56.
	check(Growth.can_develop("weaver",riverside),"A reliable nearby well lets a well-fed city develop textiles")
	check(not Growth.can_develop("academy",riverside),"Water collection does not release the prestige building reserve")
	riverside.waterFetchFarV280=true
	check(not Growth.can_develop("weaver",riverside),"A distant spring does not unlock the water exception")
	riverside.waterFetchFarV280=false
	riverside.economy.realms[0].foodShortage=true
	check(not Growth.can_develop("tannery",riverside),"Town remedies actual food shortages first")
	var established:=town.duplicate(true)
	for n in 4:established.economy.buildings.append(building("house"))
	var reserves:Dictionary=established.economy.realms[0].resources
	reserves.wood=36.;reserves.stone=20.
	check(not Planner.reserves_needed_foundation(state,established,"tannery",["mine","coal"]),"Supply jobs can precede additional heavy industry with enough working materials left")
	check(Planner.reserves_needed_foundation(state,established,"tannery",["lumber"]),"Market investments must not exhaust the timber for essential workplaces")
	reserves.wood=0.
	check(not Planner.reserves_needed_foundation(state,established,"tannery",["lumber"],{"clay":10.}),"An unavailable material cannot block a project which uses none of it")
	var full_town:=town.duplicate(true)
	var well_fed:Dictionary=full_town.economy.realms[0]
	well_fed.pop=50.
	well_fed.resources={"bread":90.,"water":50.}
	var bread:Dictionary=Planner.resource_priorities(state,0,full_town).filter(func(n):return n.resource=="bread")[0]
	check(bread.pressure<100,"A three minute reserve leaves room for household industries")
	well_fed.foodShortage=true
	bread=Planner.resource_priorities(state,0,full_town).filter(func(n):return n.resource=="bread")[0]
	check(bread.pressure>250,"An actual shortage restores emergency priority")
	var understaffed:=building("hunter");understaffed.assigned=0.
	check(not Growth.source_staffed("hunter",[understaffed]),"Shortage caused by unstaffed existing production does not request a duplicate")
	understaffed.assigned=10.
	check(Growth.source_staffed("hunter",[understaffed]),"A fully staffed source can expand when supply remains short")
	var exhausted:=understaffed.duplicate();exhausted.assigned=0.;exhausted.status="No accessible raw materials nearby"
	check(Growth.source_staffed("hunter",[understaffed,exhausted]),"An exhausted former worksite cannot veto replacement production")
	var fortified:=town.duplicate(true);fortified.economy.realms[0].pop=12.;fortified.economy.buildings=[building("hall"),building("house",-25,-15),building("house",-25,0),building("house",-25,15),building("well",0,20),building("hunter",20,20)]
	fortified.economy.buildings.append(building("lumber",20,-20))
	for key in fortified.economy.realms[0].resources:fortified.economy.realms[0].resources[key]=100.
	var fort_state:Dictionary={"ages":[0],"time":1000.,"seed":4}
	fortified.economy.realms[0].resources.bread=20.
	for key in Economy.DATA.data.food_keys:
		if key!="bread":fortified.economy.realms[0].resources[key]=0.
	check(not Defense.budget_error(fort_state,fortified,{"wood":3}).is_empty(),"A new curtain waits for a civilian food reserve")
	check(Defense.budget_error(fort_state,fortified,{"wood":3},true).is_empty(),"Repairing a breach has priority over an optional new curtain")
	fortified.familyAccounts={"1":{"goods":{"grain":100.}}}
	check(Defense.budget_error(fort_state,fortified,{"wood":3}).is_empty(),"Stored family provisions support a new curtain when the town can feed its crew")
	fortified.economy.realms[0].resources.bread=0.
	check(Defense.budget_error(fort_state,fortified,{"wood":3})=="civilian-food-reserve","Private stores do not replace the public crew ration")
	var ration_town:Dictionary={"team":1,"economy":{"realms":[{},{"pop":40.,"resources":{"gold":200.,"grain":0.}}]},"familyAccounts":{"farmer":{"gold":0.,"goods":{"grain":200.}}}}
	Defense.buy_crew_rations(ration_town)
	var city_stock:Dictionary=ration_town.economy.realms[1].resources
	var farmer:Dictionary=ration_town.familyAccounts.farmer
	check(city_stock.grain>0. and is_equal_approx(city_stock.grain+farmer.goods.grain,200.) and is_equal_approx(city_stock.gold+farmer.gold,200.) and city_stock.gold>=15.,"Buying the wall crew rations transfers actual grain and payment and retains the wage reserve")

	fortified.erase("familyAccounts")
	fortified.economy.realms[0].resources.bread=4.
	check(not Defense.budget_error(fort_state,fortified,{"wood":3},true).is_empty(),"Even breach repairs cannot ignore starvation")
	fortified.economy.realms[0].resources.bread=20.
	var water_stock:Dictionary=fortified.economy.realms[0].resources
	water_stock.water=0.
	check(Defense.budget_error(fort_state,fortified,{"wood":3},true)=="civilian-water-reserve","An empty store without nearby drinking water delays the wall")
	fortified.waterFetchV267=true
	check(Defense.budget_error(fort_state,fortified,{"wood":3},true).is_empty(),"Families already supplied by a nearby well can work on the wall")
	fortified.waterFetchFarV280=true
	check(Defense.budget_error(fort_state,fortified,{"wood":3},true)=="civilian-water-reserve","Long trips to a spring still take priority")
	water_stock.water=100.
	fortified.erase("waterFetchV267")
	fortified.erase("waterFetchFarV280")
	var nav:=Nav.new(-70,-70,141,141,func(_x,_z):return true);nav.rebuild(fortified.economy.buildings,[])
	var before:int=fortified.economy.buildings.size()
	var curtain:Dictionary={"version":177,"outlineV176":[{"x":-48.,"z":-48.},{"x":48.,"z":-48.},{"x":48.,"z":48.},{"x":-48.,"z":48.}],"slots":[{"type":"palisade","x":48.,"z":0.,"palisadeSpanV167":7.,"wallAngleV175":PI/2}]}
	Defense.tick(fort_state,fortified,{"nav":nav},func(type):return "" if type in ["palisade","woodgate","watchtower"] else "locked",func():return curtain)
	check(fortified.economy.buildings.size()==before and fortified.aiStoneDefenseStatusV166.reason=="civilian-food-reserve","Actual construction tick preserves food-led development instead of starting another curtain")
	fortified.economy.realms[0].resources.bread=100.;fort_state.time+=12.
	Defense.tick(fort_state,fortified,{"nav":nav},func(type):return "" if type in ["palisade","woodgate","watchtower"] else "locked",func():return curtain)
	check(fortified.economy.buildings.size()==before+1 and fortified.economy.realms[0].resources.wood<100.,"Supplied town still commissions and pays for its defense")
	fortified.economy.realms[0].pop=Economy.housing_capacity(fortified.economy.buildings);fortified.economy.realms[0].resources.wood=maxf(12.,float(Economy.DATA.data.buildings.house.cost.wood))+2.
	check(Defense.budget_error(fort_state,fortified,{"wood":3},true)=="civilian-construction-reserve","Wall spending cannot take the timber for a needed house")
	var building_town:=fortified.duplicate(true)
	building_town.economy.realms[0].resources.wood=100.
	building_town.economy.realms[0].resources.cutstone=0.
	var fallback_slot:Dictionary={"type":"stonewall","x":-46.,"z":0.,"wallAngleV175":PI/2,"palisadeSpanV167":7.}
	building_town.stoneDefensePlanV166={"slots":[{"type":"stonetower","x":0.,"z":48.},fallback_slot],"outlineV176":curtain.outlineV176}
	fort_state.ages=[2]
	var previous_wood:float=building_town.economy.realms[0].resources.wood
	var commissioned:=Defense.repair_old(fort_state,building_town,func(_parent,_tile):return building_town,func(_ctx):return {"nav":nav},func(_ctx,kind):return Economy.requirement(building_town.economy,0,kind))
	var fallback:Dictionary=building_town.economy.buildings.back()
	check(commissioned and fallback.type=="palisade" and fallback.x==fallback_slot.x,"An unaffordable tower and masonry do not stall the first curtain")
	check(not fallback.ready and is_equal_approx(previous_wood-building_town.economy.realms[0].resources.wood,float(Economy.DATA.data.buildings.palisade.cost.wood)),"Fallback timber is paid at the ordinary price and needs real construction")
	var growing_town:=building_town.duplicate(true)
	var bronze:={"ages":[1],"time":1000.,"research":[{"known":["stone_fortifications"]}]}
	var bronze_realm:Dictionary=growing_town.economy.realms[0]
	bronze_realm.pop=24
	for material in ["wood","stone","cutstone","water","bread","plank"]:bronze_realm.resources[material]=180.
	growing_town.builderCount=4
	growing_town.perimeterIntegrity={"closed":false}
	growing_town.economy.buildings.append(building("palisade",32.,-34.))
	var funded:Dictionary=growing_town.economy.buildings.back()
	var before_masonry:Dictionary=bronze_realm.resources.duplicate()
	check(Defense.upgrade_old_walls(bronze,growing_town,func(_ctx,_kind):return ""),"A large Bronze town commissions masonry before its timber ring closes")
	check(funded.type=="palisade" and funded.get("wallUpgradeV184",{}).get("targetType")=="stonewall" and before_masonry.stone>bronze_realm.resources.stone,"Converting a curtain spends stone and keeps timber defenses standing during the work")
	var outline:=[]
	for i in 12:var p:=Vector2.from_angle(float(i)*TAU/12.)*95.;outline.append({"x":p.x,"z":p.y})
	town.economy.realms[0].pop=35.;town.economy.buildings=[building("hall")]
	for i in 8:town.economy.buildings.append(building("house",float(i%4)*15.-30.,float(i/4)*15.+20.))
	check(Urban.growth_phase(town,2,outline)=="core","Eight houses do not cause detached suburbs while most of the protected core is empty")
	town.housingSpillAt=100.
	check(Urban.growth_phase(town,2,outline)=="core","An old suburban build does not prevent returning to an underfilled core")
	var district:Dictionary={"c":4,"r":3,"lazy":true}
	check(Urban.context_score(town,town,"suburb",105.)<Urban.context_score(town,district,"suburb",0.),"Core infill is tried before a new detached district even in suburb phase")
	var index:Dictionary={Vector2i.ZERO:[Vector2(0,0),Vector2(0,6)]}
	check(Urban.frontage_score(Vector2(10,6),index)<Urban.frontage_score(Vector2(30,6),index),"Usable street frontage beats an isolated plot")
	var plots:=Urban.plots(town,town,"house",123,false,index,{"age":2})
	check(not plots.is_empty(),"Later-era parcel ranking retains buildable candidates")
	check(not Settlers.policy(3600,2,1,0,6,100.,0.,true).allow,"Six-person hamlet does not repeatedly send founding families")
	check(Settlers.policy(3600,2,1,0,16,100.,0.,true).allow,"A supplied established town may found a nearby settlement")
	check(not Settlers.policy(3600,2,1,1,24,100.,0.,true).allow,"Only one founding expedition is sent at a time")
	state.research[0].known=["settlement"];town.economy.realms[0].pop=16.
	for key in town.economy.realms[0].resources:town.economy.realms[0].resources[key]=100.
	var original:=float(town.economy.realms[0].pop)
	var recruited:=Settlement.recruit_settler(state,town)
	check(recruited.has("settler") and recruited.settler.population==2,"Recruited expedition records its actual founding population")
	if recruited.has("settler"):
		recruited.settler.c=20;recruited.settler.r=20
		var founded:=Settlement.found_city(state,recruited.settler,{"resources":[]})
		check(founded.has("city") and float(founded.city.economy.realms[0].pop)+float(town.economy.realms[0].pop)==original,"Founding conserves people instead of creating a free third settler")
	print("AI_TOWN_GROWTH ",checks," checks, ",failures," failures");quit(1 if failures else 0)
