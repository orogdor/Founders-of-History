extends SceneTree

const Economy=preload("res://scripts/economy_rules.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Fittings=preload("res://scripts/property_fittings.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Trade=preload("res://scripts/world_merchants.gd")
const Exchange=preload("res://scripts/merchant_exchange.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
var errors:=0
var checks:=0

func check(value:bool,label:String)->void:
	checks+=1
	if not value:errors+=1;push_error(label)

func building(kind:String,x:int)->Dictionary:
	return {"type":kind,"x":x,"z":0,"ready":true,"hp":350,"team":0,"assigned":1.}

func town(id:int,c:int)->Dictionary:
	var econ:=Economy.initial_state(id,"inland",1)
	econ.buildings=[building("hall",0),building("house",12),building("market",-10)]
	econ.realms[0].pop=7
	return {"id":id,"name":"Linn "+str(id),"team":0,"c":c,"r":3,"economy":econ,"world":{"resources":[],"workers":{}}}

func road(a:Dictionary,b:Dictionary,_team:int)->Array:
	var steps:=[]
	var at:=Vector2i(a.c,a.r)
	while at!=Vector2i(b.c,b.r):
		if at.x!=int(b.c):at.x+=signi(int(b.c)-at.x)
		else:at.y+=signi(int(b.r)-at.y)
		steps.append({"c":at.x,"r":at.y})
	return steps

func total_cash(state:Dictionary)->float:
	var cash:=0.
	for city:Dictionary in state.cities:
		cash+=float(Trade.city_stock(city).gold)
		for wallet:Dictionary in city.get("familyAccounts",{}).values():cash+=float(wallet.gold)
	for site:Dictionary in state.landmarks:cash+=float(site.villageEconomy.stock.gold)
	for cargo:Dictionary in state.shipments:cash+=float(cargo.get("cash",0))+float(cargo.get("purse",0))
	return cash

func travel(state:Dictionary)->void:
	for frame in 300:
		if state.shipments.is_empty():return
		state.time+=20.
		for cargo:Dictionary in state.shipments.duplicate():
			Trade.advance(state,cargo,20.,func(_team,_cell):return true)
			Trade.receive(state,cargo)
	check(false,"Caravan never returned")

func stocked_towns(towns:Array)->Dictionary:
	var state:Dictionary={"cities":towns,"landmarks":[],"ages":[2],"research":[{"known":[]}],"time":120.,"shipments":[],"nextShipment":1}
	for city:Dictionary in towns:
		var pile:=Trade.city_stock(city)
		pile.clear();pile.merge(Trade.demand(state,city));pile.gold=90.
	Properties.tick(state,towns[0])
	return state

func competing_towns()->void:
	var hub:=town(1,4);var east:=town(2,6);var west:=town(3,2)
	var original:=stocked_towns([hub,east,west])
	Exchange.establish(Trade,hub,2)
	hub.exchange.stock.grain=12.;hub.exchange.basis.grain=6.
	for city:Dictionary in [east,west]:
		Trade.city_stock(city).grain=0.;city.importRequests={"grain":20.}
	for cheap:int in [2,3]:
		var state:Dictionary=original.duplicate(true)
		for city:Dictionary in state.cities:city.marketToll=0. if city.id==cheap else 2.5
		Exchange.tick(Trade,state,road,[],PackedInt32Array())
		check(not state.shipments.is_empty() and int(state.shipments[0].to)==cheap,"At equal distance a lower toll attracts the actual shipment")
		if state.shipments.is_empty():continue
		var before:=total_cash(state)
		var loaded:Dictionary=JSON.parse_string(JSON.stringify(state))
		travel(loaded)
		check(is_equal_approx(total_cash(loaded),before) and is_equal_approx(float(Trade.city_stock(loaded.cities[cheap-1]).grain),12.),"A saved active shipment delivers once without losing money")

func depot_consolidation()->void:
	var hub:=town(1,5);var buyer:=town(2,10)
	hub.economy.buildings.append(building("warehouse",29))
	var state:=stocked_towns([hub,buyer])
	buyer.importRequests={"grain":20.};Trade.city_stock(buyer).grain=0.
	for p:Vector2i in [Vector2i(4,3),Vector2i(5,2),Vector2i(5,4)]:
		state.landmarks.append({"kind":"village","id":"farm-%d-%d"%[p.x,p.y],"claimedBy":0,"c":p.x,"r":p.y,"villageEconomy":{"profile":"pastoral","stock":{"grain":12.,"bread":36.,"fish":8.,"wood":16.,"stone":16.,"gold":15.},"tradeDays":0}})
	var sources:Dictionary={};var export_size:=0.
	for step in 4:
		state.exchangeCursor=0;Exchange.tick(Trade,state,road,[],PackedInt32Array())
		if state.shipments.is_empty():continue
		var cargo:Dictionary=state.shipments[0]
		if cargo.sell:export_size=float(cargo.goods.grain)
		else:sources[cargo.to]=true
		travel(state)
	check(sources.size()==3 and is_equal_approx(export_size,12.) and is_equal_approx(float(Trade.city_stock(buyer).grain),12.),"Three small farms consolidate into one twelve-unit export")
	print("DEPOT suppliers=",sources.size()," export=",export_size)

func historical_service_jobs()->void:
	var city:=town(20,3)
	var state:={"ages":[2],"research":[{}],"time":900.}
	var tavern:=building("taberna",-15)
	var exchange:=building("trading_post",18)
	city.economy.buildings=[city.economy.buildings[0],tavern,exchange]
	Properties.ensure_fittings(tavern,2)
	Properties.ensure_fittings(exchange,2)
	Labor.allocate(state,city)
	var open:=Needs.household_snapshot(city)
	check(tavern.assigned==2. and exchange.assigned==1.,"The Bronze exchange and Iron tavern can both hire workers")
	check(open.market and open.services==2 and open.recreation>0.,"Staffed businesses provide exchange and recreation to residents")
	tavern.workerLimit=0.
	exchange.disabled=true
	Labor.allocate(state,city)
	var closed:=Needs.household_snapshot(city)
	check(tavern.assigned==0. and exchange.assigned==0. and not closed.market and closed.recreation==0.,
		"Trade and recreation stop when their workplaces close")
	tavern.workerLimit=2.
	exchange.disabled=false
	var water:=building("well",-8)
	var hunter:=building("hunter",8)
	city.economy.buildings.append_array([hunter,water])
	var realm:Dictionary=city.economy.realms[0]
	realm.pop=3.
	realm.resources.bread=0.
	realm.resources.water=0.
	Labor.allocate(state,city)
	check(water.assigned>0. and hunter.assigned>0. and tavern.assigned==0. and exchange.assigned==0.,
		"A short-handed town assigns food and water first (well %s, hunter %s, tavern %s, exchange %s)"%[water.assigned,hunter.assigned,tavern.assigned,exchange.assigned])
	var mill:=building("mill",22)
	mill.tenure="private"
	mill.ownerFamily="flour-maker"
	city.economy.buildings=[city.economy.buildings[0],mill]
	realm.pop=7.
	realm.resources.grain=0.
	city.familyAccounts={"flour-maker":{"gold":0.,"goods":{"grain":5.}}}
	Labor.allocate(state,city)
	check(mill.assigned==2. and city.familyAccounts["flour-maker"].goods.grain==5. and realm.resources.grain==0.,
		"A mill can staff from the operator's grain without spending it or using public stock at allocation")
	city.familyAccounts["flour-maker"].goods.grain=0.
	Labor.allocate(state,city)
	check(mill.assigned==0.,"A mill with no funds or stocks waits for a new delivery")

func run()->void:
	var hub:=town(1,4);var buyer:=town(2,8)
	var village:Dictionary={"id":"village-test","kind":"village","team":0,"claimedBy":0,"c":2,"r":3,"villageEconomy":{"profile":"pastoral","stock":{"grain":55.,"bread":36.,"wood":22.,"stone":16.,"gold":15.},"tradeDays":0}}
	var state:Dictionary={"cities":[hub,buyer],"landmarks":[village],"ages":[2],"research":[{"known":[]}],"time":120.,"shipments":[],"nextShipment":1}
	for b:Dictionary in [hub,buyer]:
		var stock:Dictionary=Trade.city_stock(b)
		stock.merge(Trade.demand(state,b),true);stock.gold=90.
	Properties.tick(state,hub)
	var house:Dictionary=hub.economy.buildings[1]
	check(house.has("ownerFamily") and hub.familyAccounts.has(str(house.ownerFamily)),"Occupied buildings have funded family accounts")
	var saved:=JSON.stringify(hub)
	var reload:Dictionary=JSON.parse_string(saved)
	check(reload.economy.buildings[1].ownerFamily==house.ownerFamily,"Property title survives save/load")
	var original:=Properties.actual_plan(house,2).duplicate(true)
	var empty:=original.duplicate(true);empty.items=[];empty.erase("upper");empty.fences=[]
	house.houseDesignV354=empty
	Properties.refresh_fittings(house,2)
	check(Economy.house_capacity(house)==0.,"A custom house without a sleeping place supplies no beds")
	house.houseDesignV354=original;Properties.refresh_fittings(house,2)
	var smith:=building("smith",30)
	var fixture:Dictionary={"id":"smith","items":[{"type":"forge"}]}
	smith.houseDesignV354=fixture
	Properties.refresh_fittings(smith,2);var furnace:float=smith.fixtureOutput
	fixture.items.append({"type":"bronzeQuenchTrough"});Properties.refresh_fittings(smith,2);var trough:float=smith.fixtureOutput
	fixture.items.append({"type":"anvil"});Properties.refresh_fittings(smith,2)
	check(0<furnace and furnace<trough and trough<float(smith.fixtureOutput),"Furnace, trough and anvil progressively improve this smith")
	var family:Dictionary=hub.familyAccounts[house.ownerFamily]
	family.gold=35.
	house.houseDesignV354=empty
	Properties.refresh_fittings(house,2)
	var stock:Dictionary=Trade.city_stock(hub)
	var gold:float=stock.gold+family.gold
	check(Properties.invest(hub,house,2).is_empty(),"Family buys a bed which fits its own floor")
	check(Economy.house_capacity(house)>0 and is_equal_approx(gold,stock.gold+family.gold),"Bed reopens the home and payment is conserved")
	var before:=Needs.calculate(hub,2)
	for i in 3:Properties.invest(hub,house,2)
	hub.erase("wellbeingHouseholds")
	var after:=Needs.calculate(hub,2)
	check(float(after.happiness_target)>float(before.happiness_target),"Furnishing a populated home increases happiness")
	check(house.houseDesignV354.items.size()>=3,"Installed items persist in the editable floor plan")
	family.gold=100.;stock.wood=80.;stock.water=60.
	for i in 3:Properties.invest(hub,house,2)
	var features:=Fittings.inventory(house.houseDesignV354)
	check(features.has("periodYardBench") and features.has("fence") and features.has("vegBed"),"A family furnishes its own courtyard, buys fencing and plants a garden")
	var border:Array=house.houseDesignV354.yard
	check(house.houseDesignV354.fences.size()==border.size()-1,"The new fence leaves the entrance-facing side open")
	var test_city:=town(11,2);var town_state:=stocked_towns([test_city])
	test_city.economy.buildings[1].ownerAuto=false
	var locked_plan:=Properties.actual_plan(test_city.economy.buildings[1],2).duplicate(true)
	for wallet:Dictionary in test_city.familyAccounts.values():wallet.gold=100.
	town_state.time+=180.;Properties.tick(town_state,test_city)
	check(locked_plan==Properties.actual_plan(test_city.economy.buildings[1],2),"Manual building mode preserves the player's house")
	test_city.countyResources={"ore":2,"wood":1,"grain":2}
	preload("res://scripts/ai_settlement.gd").specialize(town_state,test_city,["ore","grain"],{"deposits":{}},false)
	check(test_city.foundingSurvey.purpose=="ore" and "grain" in test_city.resourceSpecialization,"Site survey considers multiple resources beyond the centre tile")
	var city_stock:Dictionary=Trade.city_stock(buyer)
	city_stock.grain=0;buyer.importRequests={"grain":25.}
	var funds:=total_cash(state)
	for i in 4:
		state.exchangeCursor=0
		Exchange.tick(Trade,state,road,[],PackedInt32Array())
		if state.shipments.is_empty():continue
		var cargo:Dictionary=state.shipments[0]
		if i==0:
			check(cargo.to==Exchange.village_id(village),"Merchant goes to the actual village supplier")
			Trade.advance(state,cargo,100.,func(_t,_p):return false)
			check(cargo.blocked,"A closed crossing stops a caravan and retains its load")
		travel(state)
	check(city_stock.grain>0 and village.villageEconomy.stock.grain<55,"Warehouse purchases reach the final buyer")
	check(float(hub.exchange.ledger.get("sales",0))>0 and float(hub.exchange.ledger.get("margin",0))>0,"Realized margin on resold cargo")
	check(is_equal_approx(total_cash(state),funds),"Town treasuries, trade float and family cash balance")
	print("MARKET sales=",hub.exchange.ledger," village=",village.villageEconomy.stock.grain," buyer=",city_stock.grain)
	state.ages[0]=0
	state.exchangeCursor=0
	stock.wood=70.;stock.grain=0.;village.villageEconomy.stock.wood=0.;village.villageEconomy.stock.grain=30.
	Exchange.tick(Trade,state,road,[],PackedInt32Array())
	check(not state.shipments.is_empty() and state.shipments[0].has("barterGood"),"A Stone Age fair dispatches a goods-for-goods trip")
	travel(state)
	check(hub.get("barterVolume",0)>0 and stock.grain>0,"Bartered goods return to their owner")
	competing_towns()
	depot_consolidation()
	historical_service_jobs()
	print("PROPERTY_EXCHANGE ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _initialize()->void:
	run.call_deferred()
