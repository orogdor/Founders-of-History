extends SceneTree
const Econ=preload("res://scripts/economy_rules.gd")
const Era=preload("res://scripts/era_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Bonuses=preload("res://scripts/production_bonuses.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Production=preload("res://scripts/lumber_production.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:run.call_deferred()
func home(upgraded:=false)->Dictionary:return {"type":"house","x":10.,"z":0.,"team":0,"ready":true,"hp":350.,"houseUpgradeLevelV218":1 if upgraded else 0}
func town(pop:=10.)->Dictionary:
	var economy:=Econ.initial_state(4,"continents",1);economy.realms[0].pop=pop
	economy.buildings=[{"type":"hall","x":0.,"z":0.,"team":0,"ready":true,"hp":1200.},home(true),home()]
	for key in economy.realms[0].resources:economy.realms[0].resources[key]=0.
	economy.realms[0].resources.bread=200.;economy.realms[0].resources.water=200.
	return {"id":0,"team":0,"c":0,"r":0,"economy":economy,"world":{"resources":[]}}
func labor_priorities() -> void:
	var city:=town(3.)
	var realm: Dictionary=city.economy.realms[0]
	realm.resources.bread=50.
	var tower:={"type":"watchtower","ready":true,"hp":350.}
	var hunter:={"type":"hunter","ready":true,"hp":350.}
	var pasture:={"type":"pasture","ready":true,"hp":350.,"assigned":1.}
	var site:={"type":"house","ready":false,"hp":350.}
	city.economy.buildings.append_array([tower,hunter,pasture,site])
	city.builderCount=3.
	var state:={"ages":[0],"research":[{}]}
	city.laborPriority="building"
	Labor.allocate(state,city)
	var first_builders:=float(city.buildersAssigned)
	var first_guards:=float(tower.assigned)
	city.laborPriority="defense"
	Labor.allocate(state,city)
	check(float(tower.assigned)>first_guards and float(city.buildersAssigned)<first_builders,"Defense uses existing workers at the expense of construction")
	realm.resources.bread=0.
	Labor.allocate(state,city)
	check(float(hunter.assigned)>float(tower.assigned),"Defense cannot override emergency food priority")
	city.shelterHerds=true
	Labor.allocate(state,city)
	check(pasture.assigned==0. and pasture.efficiency==0. and realm.employed<=realm.pop,"Sheltering releases pasture workers without creating labor")
	check(Needs.next_improvement(Needs.calculate(city,0),0).begins_with("Kindlusta toit"),"Needs show a food action ahead of luxury advice")
func provisions_and_construction()->void:
	var city:=town(10.)
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	var state:={"ages":[1],"time":9.*60.,"research":[{}]}
	city.residentLife={"workPhases":{}}
	check(Econ.reserve_hours(city,0.)==4. and Econ.reserve_hours(city,9.*60.)==16. and Econ.reserve_hours(city,23.*60.)==2.,"Reserve builds during the shift and shrinks toward morning")
	stock.bread=32.
	realm.growthProgress=20.
	Econ.demographics_turn(city,city.economy,city.economy.buildings,true,1,1.,.45,state.time)
	check(realm.pop==10 and not realm.foodShortage and realm.growthProgress>0,"A small reserve feeds residents before inviting newcomers at night")
	stock.bread=100.
	Econ.demographics_turn(city,city.economy,city.economy.buildings,true,1,1.,.45,0.)
	check(realm.pop==11,"Saved growth resumes with a new shift")
	var planner=preload("res://scripts/ai_build_planning.gd")
	check(not planner.needs_cellar(city),"Eleven residents now fit the original overnight reserve")
	realm.pop=22.
	check(planner.needs_cellar(city),"The first store cannot cover a mixed harvest overnight")
	city.economy.buildings.append({"type":"cellar","ready":true,"hp":100.})
	check(not planner.needs_cellar(city),"Enough food storage avoids unnecessary duplicate cellars")
	realm.pop=70.
	check(planner.needs_cellar(city),"A growing town can require another cellar")
	realm.pop=10.
	city.economy.buildings.pop_back()
	var saw:={"type":"saw","ready":true,"hp":100.}
	var mason:={"type":"mason","ready":true,"hp":100.}
	var farm:={"type":"farm","ready":true,"hp":100.}
	city.economy.buildings.append_array([saw,mason,farm])
	stock.merge({"wood":22.,"stone":18.,"cutstone":20.,"plank":24.,"bread":0.,"grain":70.},true)
	Labor.allocate(state,city)
	check(saw.assigned==0 and mason.assigned==0,"Avoid converting construction reserves into surplus processed stock")
	check(farm.assigned==0,"Do not staff a grain batch beyond the raw stock share")
	stock.grain=40.
	stock.wood=55.
	stock.stone=40.
	Labor.allocate(state,city)
	check(saw.assigned>0. and mason.assigned>0. and farm.assigned>0.,"Raw supplies and storage room release processors")
	city.districts={"1:0":{"economy":{"buildings":[],"cargo":[{"key":"grain","amount":30.,"team":0},{"key":"wood","amount":185.,"team":0}]}}}
	Labor.allocate(state,city)
	check(farm.assigned==0 and city.basicAssigned.wood==0,"Count incoming material and grain from other districts once")
	stock.grain=0.
	stock.wood=0.
	state.research[0].ageWait={"missing":{"plank":12.}}
	city.basicJobs={"wood":.25,"berries":0.,"stone":0.}
	Labor.allocate(state,city)
	check(city.basicAssigned.wood<=.25 and city.basicAssigned.berries==0. and realm.employed<=realm.availableLabor,"Respect disabled gathering and labour limits during shortages")
	stock.wood=12.
	Labor.allocate(state,city)
	check(saw.assigned>0.,"Missing research materials take priority over surplus limits")

func gathered_food()->void:
	var city:=town(3.)
	var store:Dictionary=city.economy.realms[0].resources
	store.bread=98.
	var door:=Navigation.door(city.economy.buildings[0])
	var worker:={"phase":"return","carried":12.,"x":door.x,"z":door.z}
	city.world.workers={"basic:berries":worker}
	var nav:=Navigation.new(-30,-30,61,61,func(_x,_z):return true)
	var production:=Production.new()
	var state:={"ages":[0],"research":[{"known":[]}],"time":0.,"seed":4}
	production.tick_basic(city,nav,{"berries":2.},2.,state)
	check(store.berries==2. and worker.carried==10. and worker.phase=="return","Overflow remains with the returning gathering party")
	store.bread-=10.
	production.tick_basic(city,nav,{"berries":2.},2.,state)
	check(store.berries==12. and worker.carried==0. and worker.phase=="seek","A later delivery unloads the remainder once")

func settlement_reserve()->void:
	var origin:=town(12.)
	var stock:Dictionary=origin.economy.realms[0].resources
	var expansion:={"time":1800.,"cities":[origin],"ages":[1],"research":[{"known":["settlement"]}],"settlers":[],"nextSettler":2}
	var ai:=preload("res://scripts/ai_settlement.gd")
	var growth:=preload("res://scripts/residential_growth.gd")
	check(not growth.defer_extra_homes(origin),"The reserve policy never delays player-issued plots")
	var rival:=town(6.)
	rival.economy.realms.append(rival.economy.realms[0])
	rival.team=1
	check(growth.defer_extra_homes(rival),"Reserve wood and stone before building extra homes")
	rival.economy.realms[1].pop=14.
	check(not growth.defer_extra_homes(rival),"A shortage of beds takes priority over the reserve")
	var planner:=preload("res://scripts/ai_build_planning.gd")
	var yard:={"type":"lumber","ready":true,"hp":100.,"assigned":2.}
	rival.economy.buildings.append(yard)
	var phase:={"ages":[0,1]}
	rival.economy.realms[1].resources.wood=38.
	check(planner.reserves_needed_foundation(phase,rival,"saw",[]),"An operating lumber yard replenishes the house reserve before the next workshop")
	check(not planner.reserves_needed_foundation(phase,rival,"hunter",[]) and not planner.reserves_needed_foundation(phase,rival,"cellar",[]),"Immediate food and storage orders remain available")
	yard.timberExhausted=true
	check(not planner.reserves_needed_foundation(phase,rival,"saw",[]),"Do not wait for a timber supply which cannot arrive")
	stock.wood=45.
	stock.stone=20.
	check(ai.recruit(expansion,origin).is_empty() and stock.wood==45. and stock.stone==20.,"Do not send away the town's last building supplies")
	stock.wood=65.
	stock.stone=24.
	check(ai.recruit(expansion,origin).has("settler") and stock.wood==20. and stock.stone==4.,"Sending settlers leaves enough timber and stone for a basic house")

func run()->void:
	gathered_food()
	settlement_reserve()
	provisions_and_construction()
	labor_priorities()
	var city:=town();var realm:Dictionary=city.economy.realms[0];var homes:Array=city.economy.buildings
	check(Econ.house_capacity(home())==4 and Econ.house_capacity(home(true))==6,"Family homes have whole-person capacity")
	check(Econ.housing_capacity(homes)==14,"Town capacity counts upgraded homes correctly")
	var occupancy:=Econ.household_occupancy(homes,10)
	check(occupancy.size()==2 and occupancy[1].occupants==6,"Only occupied homes receive household jobs")
	check(Econ.consume_households(city,realm,homes,true),"Upgraded-home inhabitants can all be supplied")
	check(is_equal_approx(realm.resources.bread,197.) and is_equal_approx(realm.resources.water,195.5),"All ten people consume meals and water including upgraded rooms")
	city=town(18);realm=city.economy.realms[0];homes=city.economy.buildings
	check(Econ.household_occupancy(homes,18).back().kind=="unhoused","Overcapacity residents are tracked as unhoused")
	Econ.consume_households(city,realm,homes,true)
	check(is_equal_approx(realm.resources.bread,194.6),"Residents above housing capacity do not eat for free")
	city=town(6);realm=city.economy.realms[0];homes=city.economy.buildings
	homes[1].foodHeld=1.;homes[1].waterHeld=.5
	Econ.consume_households(city,realm,homes,true)
	check(is_equal_approx(realm.resources.bread,198.8) and is_equal_approx(homes[1].foodHeld,.4),"Pantry meals are used once before shared stocks")
	city=town(10);realm=city.economy.realms[0];homes=city.economy.buildings;realm.resources.bread=0.
	Econ.demographics_turn(city,city.economy,homes,true,2)
	check(realm.foodShortage and realm.needsShortage and not realm.housingShortage,"Food shortage is not mislabeled as missing homes")
	check(realm.pop==10 and realm.growthProgress==0,"Hungry towns do not grow")
	var overcrowded:=town(18);overcrowded.economy.realms[0].resources.bread=0.
	for minute in 3:Econ.demographics_turn(overcrowded,overcrowded.economy,overcrowded.economy.buildings,true,2)
	check(overcrowded.economy.realms[0].pop==17,"A shortage loses one resident gradually, never snaps population to reduced housing")
	for small_population in [0.,1.,2.,3.]:
		var settlers:=town(small_population);settlers.economy.realms[0].resources.bread=0.
		for minute in 9:Econ.demographics_turn(settlers,settlers.economy,settlers.economy.buildings,true,2)
		check(settlers.economy.realms[0].pop<=small_population,"Starvation cannot create inhabitants in a small founding settlement")
	var plain:=Econ.storage_limit(homes,"water");homes.append({"type":"well","ready":true,"hp":350.})
	check(Econ.storage_limit(homes,"water")==plain+80,"Water storage grows with real wells")
	check(is_equal_approx(Econ.worker_efficiency(.2,2)*10,Econ.worker_efficiency(2,2)),"Splitting labor across underfilled workshops creates no free production")
	check(Needs.food_total({"coffee":10.,"spices":10.})<2.,"Coffee and spices cannot replace staple food")
	check(is_equal_approx(Era.edible_supply({"grain":5.,"coffee":10.}),Needs.food_total({"grain":5.,"coffee":10.})),"Era costs use the same meal equivalence as households")
	var reform_state:Dictionary={"strategyPacingV125":true,"research":[{"known":["grain_storage"]}]}
	check(Bonuses.reform(reform_state,0,"bakery")>1. and Bonuses.reform(reform_state,0,"lumber")==1.,"Food reforms boost actual food producers but not unrelated output")
	city=town(8);realm=city.economy.realms[0];homes=city.economy.buildings;city.team=1;city.economy.realms.append(realm);realm.resources.bread=0;realm.resources.water=0
	for b in homes:b.team=1
	homes.append({"type":"hunter","team":1,"ready":true,"hp":350.,"x":20.,"z":0.})
	homes.append({"type":"well","team":1,"ready":true,"hp":350.,"x":20.,"z":10.})
	homes.append({"type":"house","team":1,"ready":false,"hp":350.,"x":30.,"z":10.});city.builderCount=6
	var state:Dictionary={"ages":[0,0],"research":[{},{}]};Labor.allocate(state,city)
	check(homes[3].assigned==2. and homes[4].assigned==1.,"Hungry AI staffs food and water before excess builders")
	var total:=float(city.buildersAssigned)+float(city.basicAssigned.berries)+float(city.basicAssigned.wood)+float(city.basicAssigned.stone)
	for b:Dictionary in homes:total+=float(b.get("assigned",0))
	check(total<=8.0001,"Labor allocation never exceeds inhabitants")
	var legacy:=town(8);legacy.economy.buildings[1].assigned=7.;legacy.economy.buildings[1].efficiency=1.
	legacy.economy.buildings.append({"type":"stonewall","team":0,"ready":true,"hp":350.,"x":30.,"z":20.,"assigned":12.,"efficiency":1.})
	legacy.economy.buildings.append({"type":"watchtower","team":0,"ready":true,"hp":350.,"x":40.,"z":20.,"assigned":10.,"efficiency":1.})
	Labor.allocate(state,legacy)
	check(legacy.economy.buildings[1].assigned==0. and legacy.economy.buildings[1].efficiency==0.,"Completed legacy houses discard stale construction labor")
	check(legacy.economy.buildings[3].assigned==0. and legacy.economy.buildings[3].efficiency==0.,"Completed legacy curtains cannot create phantom permanent jobs")
	check(legacy.economy.buildings[4].assigned==1.,"A working garrison tower retains its real staffed job")
	var mixed:Dictionary={"grain":60.,"coffee":30.}
	check(Econ.food_storage_total(mixed)==90. and Needs.food_total(mixed)<45.,"Storage volume and meal nutrition remain distinct for mixed foods")
	check(not Econ.food_production_allowed(mixed,[],"bread",11.,100.),"Low-calorie stored goods still consume physical food-store capacity")
	var delivery:=town(3);delivery.economy.buildings=delivery.economy.buildings.slice(0,1);delivery.economy.realms[0].resources=mixed.duplicate();delivery.economy.cargo=[]
	var door:=Navigation.door(delivery.economy.buildings[0]);delivery.economy.cargo.append({"x":door.x,"z":door.z,"key":"bread","amount":15.,"parent":0,"team":0})
	var nav:=Navigation.new(-30,-30,61,61,func(_x,_z):return true)
	var production:=Production.new();production.tick({"ages":[0],"research":[{"known":[]}],"time":0.,"seed":4},delivery,nav,2.,[])
	check(delivery.economy.realms[0].resources.bread==10. and delivery.economy.cargo.size()==1 and delivery.economy.cargo[0].amount==5.,"Actual unloading fills only free physical space and retains undelivered food cargo")
	check(Econ.food_storage_total(delivery.economy.realms[0].resources)==100.,"Mixed-food unloading cannot overfill the town store")
	delivery.economy.buildings.append({"type":"hunter","team":0,"ready":true,"hp":350.,"x":20.,"z":20.})
	Labor.allocate(state,delivery)
	check(delivery.economy.buildings[1].assigned==0.,"Labor releases food producers when mixed physical food storage is full")
	for type in Econ.DATA.data.buildings:
		var d:Dictionary=Econ.DATA.data.buildings[type]
		check(float(d.get("time",0))>=0 and float(d.get("workers",0))>=0,"Nonnegative building labor: "+type)
		for key in d.cost:check(Econ.DATA.data.resource_names.has(key) and float(d.cost[key])>=0,"Valid price resource: "+type+" "+key)
		if d.has("out"):check(float(d.get("cycle",0))>0 and float(d.get("rate",0))>0 and Econ.DATA.data.resource_names.has(d.out),"Valid production recipe: "+type)
	print("ECONOMY_BALANCE ",checks," checks, ",failures," failures");quit(1 if failures else 0)
