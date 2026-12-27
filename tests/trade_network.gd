extends SceneTree
const W=preload("res://scripts/world_merchants.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Access=preload("res://scripts/market_access.gd")
const Policy=preload("res://scripts/trade_policy.gd")
const Fish=preload("res://scripts/fishery.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func building(kind:String)->Dictionary:
	return {"type":kind,"team":0,"hp":100.,"assigned":1.,"ready":true,"x":1.,"z":1.}

func town(id:int)->Dictionary:
	var economy:=W.Economy.initial_state(id,"inland",1)
	economy.buildings=[building("hall"),building("market"),building("warehouse"),building("cellar")]
	economy.realms[0].pop=4
	economy.realms[0].resources={"gold":120.,"water":50.,"bread":50.}
	return {"id":id,"team":0,"name":"Market %d"%id,"c":id,"r":4,"economy":economy,"world":{"resources":[],"workers":{}}}

func game()->Dictionary:
	return {"cities":[town(1),town(2),town(3)],"time":0.,"ages":[2],"research":[{"known":["shipbuilding"]}],"landmarks":[],"shipments":[],"nextShipment":1}

func street(_a:Dictionary,b:Dictionary,_team:int)->Array:
	return [{"c":b.c,"r":b.r}]

func settle(state:Dictionary)->void:
	for cargo in state.shipments.duplicate():
		W.advance(state,cargo,600.,func(_t,_c):return true)
		W.receive(state,cargo)

func households()->void:
	var city:=town(1)
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	stock.grapes=7.
	stock.amber=12.
	var works:Array=city.economy.buildings
	Access.produce(city,2,60.,works,300.)
	check(stock.grapes==5 and stock.wine==1,"Winemaking consumes actual grapes")
	city.pausedLines={"wine":true}
	Access.produce(city,2,60.,works,300.)
	check(stock.grapes==5 and stock.wine==1,"Raw stock is retained when processing is paused")
	check(W.Needs.calculate(city,2).foods.is_empty(),"Unsold stock does not imply access")
	stock.cloth=2.
	stock.wool_cloth=2.
	stock.tanned_hide=2.
	stock.grain=8.
	stock.flour=8.
	var before:=W.Needs.food_total(stock)
	var served:=Access.meal(stock,1.,realm,true)
	check(is_equal_approx(served,1.) and is_equal_approx(before-W.Needs.food_total(stock),1.),"One meal only")
	Access.tick(city,2,60.,{"market":true})
	var needs:=W.Needs.calculate(city,2)
	check(needs.foods.size()==2 and "cereal" in needs.foods,"Three cereal grades count once")
	check(needs.fabrics.size()==3 and needs.extra==1,"Third Iron Age clothing material gives a bonus")
	check(needs.luxuries==["wine"] and stock.amber==12.,"Unprocessed amber does not satisfy a need")
	check(not Access.eligible("cheese",0) and Access.eligible("wine",0) and Access.DATA.data.needs[0].luxury==0,"Early wine remains optional")
	var normal:=float(needs.happiness_target)
	Policy.set_rate(city,"household",.20)
	check(W.Needs.calculate(city,2).happiness_target<normal,"Household pressure affects happiness")
	Access.tick(city,2,Access.WINDOW+1.,{"market":false})
	check(W.Needs.calculate(city,2).luxuries.is_empty() and W.Needs.calculate(city,2).foods.is_empty(),"Access expires without destroying stock")
	check(W.unit_quote("wine",1.,2.,4.,2.)>W.unit_quote("grapes",1.,2.,4.,2.),"Processed goods have a separate price")
	check(Fish.catch_factor(0,{})<Fish.catch_factor(1,{}) and Fish.catch_factor(3,{})>Fish.catch_factor(2,{}) and Fish.catch_factor(4,{})>Fish.catch_factor(3,{}),"Era fishing yields")
	check(Fish.catch_factor(2,{"land":true,"riverWidth":3.})<Fish.catch_factor(2,{"land":true,"riverWidth":7.}),"Shore fishing remains possible")

func visits()->void:
	var state:=game()
	var city:Dictionary=state.cities[0]
	var stock:=W.city_stock(city)
	var cargo:={"homeCity":2,"to":2,"goods":{"wood":20.},"purse":8.}
	Policy.set_rate(city,"visitor",.10)
	Policy.set_rate(city,"independent",.20)
	W.pay_visit(state,cargo,city)
	W.pay_visit(state,cargo,city,true)
	check(cargo.goods.wood==18. and stock.wood==2. and cargo.purse==8. and cargo.fees.size()==1,"Only one entry duty per visit")
	W.pay_visit(state,cargo,state.cities[1])
	check(cargo.fees.size()==1,"No home duty")
	var free:={"traderId":0,"homeCity":-1,"to":1,"goods":{"wood":20.},"purse":8.}
	W.pay_visit(state,free,city)
	check(free.purse==4. and free.goods.wood==20. and stock.gold==124.,"Independent duty collected in gold")
	check(not W.lodging(city),"A market is not lodging")
	var inn:=building("inn")
	city.economy.buildings.append(inn)
	check(W.lodging(city),"Staffed inn permits lodging")
	inn.assigned=0.
	check(not W.lodging(city),"Unstaffed inn cannot host")
	for i in 3:
		state.time=i*120.
		Policy.record(state,city,2,"wood",6.,true)
		Policy.record(state,city,3,"wood",4.,false)
		check(Policy.hub(state,city)==(i==2),"Hub needs sustained exchanges")
	state.time+=1200.
	check(not Policy.hub(state,city),"Hub status fades without traffic")

func waystations()->void:
	var state:=game()
	state.cities.append(town(4))
	var source:Dictionary=state.cities[0]
	var near:Dictionary=state.cities[1]
	var far:Dictionary=state.cities[2]
	var dest:Dictionary=state.cities[3]
	source.c=0;dest.c=40;near.c=20;near.r=3;far.c=20;far.r=5
	var inn:=building("inn")
	far.economy.buildings.append(inn)
	var searches:=[]
	var track:=func(a:Dictionary,b:Dictionary,team:int)->Array:
		searches.append([a.id,b.id])
		return street(a,b,team)
	var legs:Array=W.merchant_route(state,source,dest,0,track)
	check(not searches.any(func(edge):return edge[1]=="city:1"),"No path searches back to the origin")
	check(legs.size()==2 and legs[0].stop.cityId==far.id,"Route prefers a staffed inn to camping")
	var fast:=W.Exchange.trip_cost(W,state,dest,legs)
	var section:=W.Movement.duration(Vector2i(0,4),Vector2i(20,5))
	check(is_equal_approx(fast.time,2.*section+W.INN_REST),"Estimate uses real world distance and road speed")
	inn.assigned=0.
	Policy.set_rate(near,"visitor",0.)
	Policy.set_rate(far,"visitor",.2)
	Policy.set_rate(near,"independent",.2)
	Policy.set_rate(far,"independent",0.)
	legs=W.merchant_route(state,source,dest,0,street)
	check(legs[0].stop.cityId==near.id,"Visiting merchant compares visitor tariffs")
	var slow:=W.Exchange.trip_cost(W,state,dest,legs)
	check(is_equal_approx(slow.time-fast.time,W.CAMP_TIME-W.INN_REST),"Trade estimate includes actual lodging time")
	legs=W.merchant_route(state,source,dest,0,street,[],PackedInt32Array(),"independent")
	check(legs[0].stop.cityId==far.id,"Independent merchant compares own tariffs")
	var path:=[{"c":2,"r":4},{"c":1,"r":4},{"c":0,"r":4}]
	var stop:={"cityId":source.id,"c":source.c,"r":source.r,"port":false}
	var ferry:={"team":0,"to":dest.id,"c":3,"r":4,"goods":{"wood":100.},"mode":"road","legs":[{"stop":stop,"path":path,"mode":"road"}],"leg":0,"path":path.duplicate(),"rangeLeft":32,"travelClock":0.}
	W.pay_visit(state,ferry,source)
	W.advance(state,ferry,260.,func(_t,_c):return true)
	W.pay_visit(state,ferry,source)
	check(ferry.path.is_empty() and ferry.fees.size()==1 and source.tradeIncomeGoods.visitor.wood==5.,"District port and city gate share one duty and receipt")
	stop.cityId=near.id
	ferry.path=[{"c":1,"r":4}]
	W.advance(state,ferry,90.,func(_t,_c):return true)
	stop.cityId=source.id
	ferry.path=[{"c":0,"r":4}]
	W.advance(state,ferry,90.,func(_t,_c):return true)
	W.pay_visit(state,ferry,source)
	check(ferry.fees.size()==2,"A later visit after departure is taxable again")
	var pier:={"cityId":near.id,"c":19,"r":4,"port":true}
	var home:=W.Exchange.reverse_route(source,[{"stop":pier,"mode":"road","path":[]},{"stop":stop,"mode":"sea","path":path}])
	check(home[0].stop.get("port",false) and home[0].stop.cityId==near.id,"Homeward shipments still require unloading at a port")

func hub_routes()->void:
	var state:=game()
	var city:Dictionary=state.cities[0]
	for slot in 3:
		state.time=slot*120.
		Policy.record(state,city,2,"wood",10.,true)
		Policy.record(state,city,3,"fish",2.,false)
		Policy.record(state,city,2,"wood",1.,false)
	check(not Policy.hub(state,city),"Unrelated goods and returns to the supplier do not count as redistribution")
	Policy.record(state,city,3,"wood",3.,false)
	check(not Policy.hub(state,city),"An isolated onward sale does not establish a hub")

func contracts()->void:
	var state:=game()
	var buyer:Dictionary=state.cities[0]
	var supplier:Dictionary=state.cities[1]
	var stock:=W.city_stock(supplier)
	stock.grapes=40.
	stock.wood=220.
	check(W.agree(state,buyer,supplier,"wood",72.),"Standing supply agreement")
	check(W.request_import(state,buyer,supplier,"grapes"),"One-off order alongside agreement")
	W.plan(state,street)
	settle(state)
	check(W.city_stock(buyer).get("grapes",0)>0,"One-off order actually arrives")
	for i in 6:
		W.plan(state,street)
		settle(state)
	check(W.city_stock(buyer).get("wood",0)>50.,"Standing order overrides ordinary target")
	check(buyer.has("supplyAgreements") and W.active_order(state,buyer).is_empty(),"Only standing agreement remains")
	state=game()
	W.city_stock(state.cities[0]).grapes=36.
	W.FreeTrade.plan(W,state,street,[],PackedInt32Array())
	check(state.shipments.size()==1 and state.shipments[0].has("traderId"),"Independent traveller buys surplus")
	var source:Dictionary=state.cities[0]
	var sale:Dictionary=source.tradeLedger[0]
	check(sale.buyer=="independent" and is_equal_approx(sale.gross,sale.amount*sale.unitPrice) and is_equal_approx(source.tradeTotals.public.sales,sale.gross),"Independent purchase books the actual seller receipt")
	check(not state.cities[1].has("tradeTotals"),"No purchase booked at the destination before delivery")
	state=JSON.parse_string(JSON.stringify(state))
	settle(state)
	var destination:Dictionary=state.cities[int(state.freeTraders[0].at)-1]
	var visitor:Dictionary=state.freeTraders[0]
	check(is_equal_approx(visitor.netCash,visitor.cash-64.) and visitor.profit>=visitor.netCash,"Realized income includes fees and excludes unsold stock at cost")
	check(destination.tradeTotals.public.purchases>0. and is_equal_approx(destination.tradeTotals.public.purchases,120.+float(destination.tradeIncome.get("independent",0.))-W.city_stock(destination).gold),"Unloaded purchases and entry duty reconcile with the treasury")
	check(state.shipments.is_empty() and state.freeTraders[0].at!=1 and state.freeTraders[0].cash>64.,"Independent profit and destination survive reload")

func pending_deliveries()->void:
	var state:=game()
	var buyer:Dictionary=state.cities[0]
	var supplier:Dictionary=state.cities[1]
	W.city_stock(supplier).grapes=60.
	state.shipments=[{"from":2,"to":1,"goods":{"fish":246.}},{"from":2,"to":1,"goods":{"grapes":5.},"privateFamily":"23"}]
	var terms:=W.offer(state,buyer,supplier,"grapes")
	check(terms.quantity==4 and terms.price==0.,"Other food already on the road uses the shared cellar. Private loads do not")
	state.shipments[0].goods.fish=250.
	check(not W.request_import(state,buyer,supplier,"grapes"),"No new purchase when the whole cellar is reserved")
	state.shipments=[]
	check(not W.request_import(state,buyer,supplier,"grapes",0),"Cannot schedule an empty order")
	check(W.request_import(state,buyer,supplier,"grapes",3) and buyer.preferredImport.quantity==3,"A small order respects the requested maximum")
	var small:Dictionary=JSON.parse_string(JSON.stringify(state))
	W.plan(small,street)
	var small_load:Dictionary=small.shipments[0]
	check(is_equal_approx(small_load.goods.grapes+small_load.fees[0].goods.grapes,3.),"A small order survives reload and dispatch, including duty")
	buyer.erase("preferredImport")
	check(W.request_import(state,buyer,supplier,"grapes"),"Single order initially quotes twelve")
	var protected:=float(W.demand(state,supplier).grapes)
	W.city_stock(supplier).grapes=protected+3.
	W.plan(state,street)
	check(buyer.get("preferredImport",{}).get("quantity",0)==9.,"Partial dispatch leaves nine on order")
	settle(state)
	W.city_stock(supplier).grapes=protected+30.
	W.city_stock(buyer).grapes=0.
	W.plan(state,street)
	var shipped:=float(W.incoming_goods(state,buyer).get("grapes",0))
	var duty:=float(state.shipments[0].fees[0].goods.grapes)
	check(is_equal_approx(duty,.45) and is_equal_approx(shipped,8.55),"The second shipment pays the supplier's entry duty once")
	check(not buyer.has("preferredImport") and is_equal_approx(shipped+duty,9.),"One-off order never grows when residents eat the first delivery")

func freight()->void:
	var state:=game()
	var town_a:Dictionary=state.cities[0]
	var dock:=building("dock")
	town_a.economy.buildings.append(dock)
	var stock:=W.city_stock(town_a)
	var stop:={"port":true,"cityId":1,"c":1,"r":4}
	var cargo:={"id":1,"team":0,"to":1,"from":2,"homeCity":1,"goods":{"stone":12.},"path":[],"leg":0,
		"legs":[{"mode":"sea","stop":stop},{"mode":"road","stop":stop,"path":[]}],"mode":"sea"}
	state.shipments.append(cargo)
	W.receive(state,cargo)
	check(not stock.has("stone"),"Cargo does not instantly appear")
	state.time=3.
	W.receive(state,cargo)
	var first:=float(stock.stone)
	check(first>0 and first<1 and is_equal_approx(first+cargo.goods.stone,12.),"Bare dock unloads slowly")
	stock.wood=100.
	stock.plank=50.
	stock.stone+=20.
	check(Ports.upgrade(town_a,dock) and not Ports.upgrade(town_a,dock),"One paid harbor office per dock")
	dock.assigned=2.
	state.time+=3.
	W.receive(state,cargo)
	check(float(stock.stone)-14.-first>first,"Workers increase throughput")
	var ship:={"c":1,"r":5,"hp":50.,"maxHp":80.,"team":0,"path":[]}
	Ports.repair(state,ship,10.)
	check(ship.hp>50 and stock.wood<82.,"Staffed repairs spend wood")
	state=JSON.parse_string(JSON.stringify(state,"",true,true))
	state.time+=50.
	W.receive(state,state.shipments[0])
	check(state.shipments.is_empty() and is_equal_approx(W.city_stock(state.cities[0]).stone,26.),"Unloading resumes after save without a duplicate")
	var grid:Array=[]
	for i in W.Grid.COLS*W.Grid.ROWS:grid.append({"land":true})
	var depths:=PackedInt32Array()
	depths.resize(grid.size())
	for i in range(1,7):grid[W.Grid.COLS+i]={"land":true,"river":true,"riverWidth":7.}
	check(W.Naval.sea_path(grid,depths,["shipbuilding"],Vector2i(1,1),Vector2i(6,1))!=null,"Boat path along navigable river")
	grid[W.Grid.COLS+3].riverWidth=2.
	check(W.Naval.sea_path(grid,depths,["shipbuilding"],Vector2i(1,1),Vector2i(6,1))==null,"Shallow sections break navigation")

func berth_queue()->void:
	var state:=game()
	var dock:=building("dock")
	var port:Dictionary=state.cities[0]
	port.economy.buildings.append(dock)
	var stop:={"port":true,"cityId":1,"c":1,"r":4}
	var stock:=W.city_stock(port)
	var first:={"id":21,"team":0,"to":1,"from":2,"homeCity":1,"goods":{"stone":12.},"path":[],"leg":0,
		"legs":[{"mode":"sea","stop":stop}],"mode":"sea"}
	var second:=first.duplicate(true)
	second.id=8
	second.goods={"wood":1.}
	var third:=first.duplicate(true)
	third.id=4
	third.goods={"clay":2.}
	state.shipments=[third,second,first]
	W.receive(state,first)
	state.time=1.
	W.receive(state,second)
	state.time=2.
	W.receive(state,third)
	check(second.berthRank==1 and third.berthRank==2,"Distinct places behind the current vessel")
	check(is_equal_approx(second.berthWait,12./Ports.rate(dock)) and is_equal_approx(third.berthWait,13./Ports.rate(dock)),"Queue forecast includes only earlier loads")
	dock.harborOffice=true
	W.receive(state,third)
	check(is_equal_approx(third.berthWait,13./Ports.rate(dock)),"Staffed office updates live wait time")
	dock.harborOffice=false
	state.time=3.
	W.receive(state,first)
	var moved:float=stock.stone
	stock.stone=W.Economy.storage_limit(W.buildings(port),"stone")
	W.receive(state,first)
	check(first.portStage=="storage" and not dock.has("unloadId"),"Storage backlog frees the berth")
	W.receive(state,third)
	check(third.portStage=="queue","No cutting in front of an earlier arrival")
	check(is_equal_approx(third.berthWait,1./Ports.rate(dock)),"Storage backlog does not extend predicted wait")
	W.receive(state,second)
	check(dock.unloadId==8 and not stock.has("wood"),"No work credited for waiting time")
	check(not second.has("berthWait") and dock.unloadKind=="wood","Forecast cleared and porter load updated")
	state=JSON.parse_string(JSON.stringify(state))
	third=state.shipments[0]
	second=state.shipments[1]
	first=state.shipments[2]
	port=state.cities[0]
	dock=Ports.at(port,stop)
	stock=W.city_stock(port)
	stock.stone=moved
	state.time=10.
	W.receive(state,second)
	W.receive(state,first)
	W.receive(state,third)
	check(dock.unloadId==4 and first.portStage=="queue" and stock.wood==1.,"Queue survives reload")
	state.time=31.
	W.receive(state,first)
	check(dock.unloadId==4 and first.portStage=="queue","Long time step preserves the current berth")
	W.receive(state,third)
	W.receive(state,first)
	check(dock.unloadId==21 and first.unloadBatch==12. and stock.clay==2.,"Resume partial delivery")
	state.time=110.
	W.receive(state,first)
	check(state.shipments.is_empty() and is_equal_approx(stock.stone,12.),"All three deliveries conserved")


func protected_stocks()->void:
	var state:=game()
	var source:Dictionary=state.cities[0]
	var buyer:Dictionary=state.cities[1]
	var stock:=W.city_stock(source)
	stock.bread=0.
	stock.grapes=24.
	stock.grain=20.
	source.pantryReserve=30
	check(Policy.spare_meals(source)==0.,"Pantry floor uses nutritional equivalents")
	check(not W.request_import(state,buyer,source,"grapes"),"Do not offer protected grapes")
	Access.produce(source,2,60.,source.economy.buildings,300.)
	check(stock.grapes==24.,"Processing respects emergency stores")
	source.pantryReserve=8
	W.plan(state,street)
	check(W.Needs.food_total(stock)>=8.*.3*4.,"Combined exports never break the reserve")
	buyer.treasuryReserve=100.
	check(Policy.funds(buyer)==20.,"Treasury reserve limits purchases")
	var tenement:=building("house")
	tenement.housingUnitsV1=2
	tenement.houseDesignV354={"upper":{}}
	tenement.houseUpgradeLevelV218=1
	buyer.economy.buildings.append(tenement)
	check(W.Economy.housing_capacity(buyer.economy.buildings)==W.Needs.household_snapshot(buyer).capacity,"Wellbeing and housing share multi-family capacity")
	check(preload("res://scripts/era_economy.gd").edible_supply(stock)==W.Needs.food_total(stock),"Era and wellbeing food values agree")

func relief()->void:
	var city:=town(1)
	var stock:=W.city_stock(city)
	stock.bread=0.
	city.familyAccounts={"1":{"goods":{"grain":100.},"gold":0.}}
	var seller:Dictionary=city.familyAccounts["1"]
	var market:=preload("res://scripts/land_market.gd")
	check(W.Needs.calculate(city,2).food_minutes==0.,"Private business stock does not feed the whole town automatically")
	check(market.replenish(city,city.economy.buildings)==0.,"Player must opt in")
	city.localFoodOrders=true
	city.treasuryReserve=119.
	var served:=market.replenish(city,city.economy.buildings)
	check(served>0. and stock.gold>=119. and is_equal_approx(stock.gold+seller.gold,120.),"Food relief pays the producer and respects the gold floor")
	check(is_equal_approx(seller.goods.grain+stock.grain,100.),"Food relief conserves all grain")
	city.treasuryReserve=0.
	market.replenish(city,city.economy.buildings)
	check(is_equal_approx(W.Needs.calculate(city,2).food_minutes,2.),"Stop buying at the relief target")
	stock.grain=0.
	city.economy.buildings[1].assigned=0.
	check(market.replenish(city,city.economy.buildings)==0.,"No remote purchases through a closed market")
	var band:={"landed":true,"path":[],"c":1,"r":4}
	var at:=preload("res://scripts/settlement_rules.gd").hall_site(band,Vector2.ZERO,[],func(x,z):return x>=27 and z<=-15,[])
	check(at.is_finite() and at.x>=31 and at.y<=-19,"Settlement can use the far side of the legal area")
	var settlement:=preload("res://scripts/settlement_rules.gd")
	check(not settlement.site_rule(band,Vector2.ZERO,[],false,false,func(x,z):return x!=0 or z!=6,[]).is_empty(),"Do not found a hall with its loading door on a cliff")
	check(not settlement.site_rule(band,Vector2.ZERO,[],false,false,func(x,z):return x!=-3 or z!=2,[]).is_empty(),"Uneven terrain between the old sample points blocks settlement")

func home_crafts()->void:
	var city:=town(1)
	var market:=preload("res://scripts/land_market.gd")
	var realm:Dictionary=city.economy.realms[0]
	var stock:=W.city_stock(city)
	var buildings:Array=city.economy.buildings
	var home:=building("house")
	home.ownerFamily="8"
	buildings.append(home)
	var family:={"gold":8.}
	city.familyAccounts={"8":family}
	stock.flax=6.;stock.raw_wool=6.;stock.raw_hide=6.;stock.wood=13.
	realm.pop=6.
	check(market.home_crafts(city,buildings,1)=="","Household commissions require player consent")
	city.homeCraftOrders=true
	check(market.home_crafts(city,buildings,0)=="","No Stone Age clothing requirement or automatic craft")
	city.treasuryReserve=120.
	check(market.home_crafts(city,buildings,1)=="","Respect the city's gold reserve")
	city.treasuryReserve=10.
	realm.pop=4.
	check(market.home_crafts(city,buildings,1)=="","An empty investment property does not produce cloth")
	realm.pop=6.
	buildings[1].assigned=0.
	check(market.home_crafts(city,buildings,1)=="","Cottage goods require staffed market access")
	buildings[1].assigned=1.
	check(market.home_crafts(city,buildings,1)=="cloth" and stock.flax==4. and stock.cloth==1.,"Paid household weaving consumes real flax")
	check(W.Needs.calculate(city,1).fabrics.is_empty(),"Producing stock does not confer access")
	check(market.home_crafts(city,buildings,1)=="wool_cloth" and stock.raw_wool==4.,"Rotate orders among available materials")
	check(market.home_crafts(city,buildings,1)=="tanned_hide" and stock.raw_hide==4. and stock.wood==12.,"Tanning also needs firewood")
	check(family.gold==11. and stock.gold==117.,"Piecework transfers money to an occupied household")
	Access.tick(city,1,2.,W.Needs.household_snapshot(city))
	check(W.Needs.calculate(city,1).fabrics.size()==3,"Clothing materials count only after market distribution")

func urban_production()->void:
	var city:=town(1)
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	realm.pop=100.
	city.pantryReserve=3.
	stock.grapes=2.
	Access.produce(city,2,60.,city.economy.buildings,300.)
	check(stock.grapes==2. and stock.get("wine",0)==0.,"Winery never cuts into meal reserves")
	stock.bread=182.
	Access.produce(city,2,60.,city.economy.buildings,300.)
	check(stock.grapes==0. and stock.wine==1.,"A large town can process a small grape harvest when fed")
	Access.tick(city,2,4.,W.Needs.household_snapshot(city))
	check("wine" in W.Needs.calculate(city,2).luxuries and stock.wine<1.,"Wine is served at an open market")

func planner_food()->void:
	var city:=town(1)
	var stock:=W.city_stock(city)
	var stores:=preload("res://scripts/land_market.gd")
	stock.bread=0.
	city.economy.realms[0].pop=100.
	city.economy.buildings=[building("hall")]
	var farmer:={"gold":0.,"goods":{"vegetables":200.,"wood":200.}}
	city.familyAccounts={"farm":farmer}
	var supplied:=stores.buy_meals(city,city.economy.buildings,180.,15.)
	check(is_equal_approx(supplied,100.) and stock.vegetables==100. and farmer.goods.vegetables==100.,"Direct purchases include vegetables and obey food storage")
	check(stores.buy_for_planner(city,"wood",20.)==5. and stock.gold==15.,"Planner keeps wage money available")
	stock.vegetables=0.;stock.gold=150.;city.treasuryReserve=148.
	check(stores.buy_meals(city,city.economy.buildings,180.,15.)==2. and stock.gold==148.,"Direct purchases respect a higher treasury reserve")
	stock.gold=150.;city.treasuryReserve=0.;farmer.goods.vegetables=2.
	var sold:=stores.buy_meals(city,city.economy.buildings,180.,15.)
	check(is_equal_approx(sold,1.4) and is_equal_approx(farmer.goods.vegetables,.6),"Keep two meals for the seller")

func regions()->void:
	var city:=town(1)
	var stock:=W.city_stock(city)
	var works:Array=city.economy.buildings
	works.append(building("farm"))
	works.append(building("pasture"))
	works.append(building("forester"))
	works.append(building("trading_post"))
	Access.produce(city,1,120.,works,300.,"cold")
	check(stock.has("nuts") and not stock.has("bananas"),"Cold regions harvest nuts")
	check(stock.get("mead",0)>0 and stock.get("cheese",0)>0,"Bronze makers use accessible workshops")
	Access.produce(city,1,120.,works,300.,"monsoon")
	check(stock.get("bananas",0)>0,"Tropical bananas are regional")
	var state:=game()
	state.ages.append(1)
	city.team=1
	city.economy.realms.append(city.economy.realms[0])
	city.economy.realms[1].pop=25.
	stock.wood=50.
	stock.plank=12.
	stock.stone=10.
	var dock:=building("dock")
	works.append(dock)
	W.review_trade(state,city,works)
	check(dock.get("harborOffice",false) and stock.wood==32.,"AI invests in a staffed dock")
	check(city.tradeTaxes.size()==4 and city.tradeTaxes.independent<.05,"A quiet AI town attracts travelling merchants")

func empty_delivery()->void:
	var state:=game()
	var cargo:={"team":0,"id":1,"from":2,"to":1,"visitPaid":true,"leg":0,"path":[],"goods":{"meat":0.0,"wood":0.00000001},"legs":[{"mode":"road","stop":{"cityId":1},"path":[]}]}
	state.shipments.append(cargo)
	W.receive(state,cargo)
	check(state.shipments.is_empty(),"An empty cart after duties must leave the queue")
	cargo.goods={"stone":2.0,"meat":0.0}
	var stock:Dictionary=state.cities[0].economy.realms[0].resources
	stock.stone=100000.
	state.shipments.append(cargo)
	W.receive(state,cargo)
	check(state.shipments.size()==1 and cargo.goods=={"stone":2.0},"Only real goods wait at a full store")
	stock.stone=0.
	W.receive(state,cargo)
	check(state.shipments.is_empty() and stock.stone==2.,"Remaining cargo unloads once")

func city_prices()->void:
	var market:=preload("res://scripts/land_market.gd")
	var state:=game()
	var buyer:Dictionary=state.cities[0]
	var seller:Dictionary=state.cities[1]
	var stock:=W.city_stock(buyer)
	stock.wood=0.
	W.city_stock(seller).wood=160.
	var initial:=W.import_quote(state,buyer,seller,"wood")
	for i in 5:market.review_prices(buyer,[])
	var high:=W.import_quote(state,buyer,seller,"wood")
	check(high>initial and W.Prices.trend(buyer,"wood")>.08,"Persistent shortages increase local bids and cross-town prices within a cap")
	for i in 5:market.review_prices(seller,[])
	check(W.import_quote(state,buyer,seller,"wood")<high and W.Prices.trend(seller,"wood")<0.,"A supplier with a persistent surplus offers a discount")
	stock.wood=20.
	market.review_prices(buyer,[])
	check(W.Prices.trend(buyer,"wood")==0.,"Restocking clears past scarcity")
	var stocked:=market.unit_price(buyer,"wood")
	buyer.supplyAgreements={"wood":{"source":2,"key":"wood","target":90.}}
	market.review_prices(buyer,[])
	check(market.unit_price(buyer,"wood")>stocked,"Standing orders affect local bids")
	stock.wood=0.
	var peace:=W.import_quote(state,buyer,seller,"wood")
	state.raidsV276=[{"to":buyer.id}]
	W.Prices.review(state)
	check(W.import_quote(state,buyer,seller,"wood")>peace and not seller.has("marketPressure"),"A raid raises prices for scarce supplies in its own town")
	state.raidsV276=[]
	state.relations={"0:1":{"status":"war"}}
	W.Prices.review(state)
	check(W.Prices.premium(buyer,"weapons")>W.Prices.premium(buyer,"wood") and W.Prices.premium(buyer,"wine")==0.,"War increases demand for arms without raising luxury prices")
	state.peaceUntilV276=20.
	W.Prices.review(state)
	check(is_equal_approx(peace,W.import_quote(state,buyer,seller,"wood")),"A truce removes the wartime premium")
	state.shipments=[{"to":buyer.id,"goods":{"wood":30.}}]
	check(W.import_quote(state,buyer,seller,"wood")<peace,"Inbound public cargo lowers the next dispatch quote")

func dangerous_roads()->void:
	var state:=game()
	var home:Dictionary=state.cities[0]
	var unsafe:Dictionary=state.cities[1]
	var safe:Dictionary=state.cities[2]
	home.c=3
	unsafe.c=2
	safe.c=4
	state.raidsV276=[{"to":unsafe.id}]
	W.city_stock(home).grapes=36.
	W.FreeTrade.plan(W,state,street,[],PackedInt32Array())
	check(state.shipments.size()==1 and state.shipments[0].to==safe.id,"A travelling merchant chooses the safer of equally profitable markets")
	var through:Array=W.merchant_route(state,home,unsafe,0,street)
	var warning:=W.Exchange.trip_cost(W,state,unsafe,through)
	check(warning.risk>0. and warning.time==through[0].travelSeconds,"A raid affects risk without charging extra travel time")
	state.raidsV276=[]
	var open:Array=W.merchant_route(state,home,unsafe,0,street)
	check(open[0].risk==0.,"A new dispatch forgets a concluded raid")
	state.cartTheftsV1={"incidents":[{"cart":"2","owner":{"team":0},"at":0.,"c":2,"r":4}]}
	check(not W.Exchange.hazards(state,0).is_empty() and W.Exchange.hazards(state,1).is_empty(),"Road theft is remembered by the affected merchants")
	state.time=901.
	check(W.Exchange.hazards(state,0).is_empty(),"Old incidents no longer block a safer route")
	state.cities.append(town(4))
	var enemy:Dictionary=state.cities.back()
	enemy.team=1
	enemy.c=2
	state.relations={"0:1":{"status":"war"}}
	state.explored=[{}]
	check(W.Exchange.hazards(state,0).is_empty(),"A hidden enemy town is not revealed through route selection")
	state.explored=[{"2:4":true}]
	check(W.Exchange.hazards(state,0).has(Vector2i(2,4)),"Known enemy towns influence route choice")

func merchant_investment()->void:
	var market:=preload("res://scripts/land_market.gd")
	var city:=town(1)
	city.familyAccounts={"10":{"gold":100.},"11":{"gold":80.}}
	city.exchange={"family":"11","debt":8.,"ledger":{"margin":20.,"wages":6.}}
	city.economy.buildings[1].ownerFamily="11"
	var count:int=city.economy.buildings.size()
	check(market.candidate(city,"inn",24.)=="11" and market.investment_funds(city)==60.,"A profitable merchant bids using liquid funds beyond debts and a cart float")
	check(city.economy.buildings.size()==count and not city.has("landOffers") and city.familyAccounts["11"].gold==80.,"Bidding creates no land or buildings and spends nothing")
	check(market.candidate(city,"house",24.)=="10","Merchant preference does not apply to a home")
	city.familyAccounts["11"].housingDebt=59.
	check(market.candidate(city,"inn",24.)=="10","Debt takes priority over merchant expansion")
	city.familyAccounts["11"].housingDebt=0.
	var business:=building("inn")
	business.tenure="private"
	business.ready=false
	var stock:=W.city_stock(city)
	var treasury:float=stock.gold
	market.Budget.pay(city,"11",24.,business)
	market.record_investment(city,business,"11",24.)
	market.record_investment(city,business,"11",24.)
	check(city.familyAccounts["11"].gold==56. and stock.gold==treasury+24. and city.exchange.ledger.invested==24. and city.exchange.ledger.businesses==1,"Actual funded business has one owner, one payment and one investment entry")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(city))
	check(saved.exchange.ledger.invested==24. and market.investment_funds(saved)==36.,"Merchant investment and remaining funds survive reload")

func _initialize()->void:
	city_prices()
	dangerous_roads()
	merchant_investment()
	empty_delivery()
	households()
	visits()
	waystations()
	hub_routes()
	planner_food()
	urban_production()
	home_crafts()
	contracts()
	pending_deliveries()
	freight()
	berth_queue()
	protected_stocks()
	relief()
	regions()
	print("TRADE_NETWORK %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
