extends RefCounted

# A traveller's location changes only on arrival. Cash and unsold stock travel
# with the cart and survive a save, an embargo or a full warehouse.
const Taxes=preload("res://scripts/trade_policy.gd")
const Access=preload("res://scripts/market_access.gd")
const Economy=preload("res://data/economy.json")

static func market(w:Variant,city:Dictionary)->bool:
	return w.buildings(city).any(func(b):return b.type in ["market","trade_yard","trading_post"] and Access.open(b))

static func plan(w:Variant,state:Dictionary,path:Callable,cells:Array,dist:PackedInt32Array)->void:
	if state.cities.size()<2 or float(state.time)<float(state.get("nextFreeTrader",0)):return
	state.nextFreeTrader=float(state.time)+45.
	var towns:=[]
	for city:Dictionary in state.cities:
		if not city.get("tradeDisabled",false) and market(w,city):towns.append(city)
	if towns.size()<2:return
	if not state.has("freeTraders"):state.freeTraders=[]
	if not state.has("nextShipment"):state.nextShipment=1
	var traders:Array=state.freeTraders
	if traders.size()<mini(6,ceili(towns.size()/3.)):
		var town:Dictionary=towns[traders.size()]
		traders.append({"id":traders.size(),"at":town.id,"cash":64.,"goods":{}})
	var cursor:=posmod(int(state.get("freeTraderCursor",0)),traders.size())
	state.freeTraderCursor=cursor+1
	var trader:Dictionary=traders[cursor]
	if state.shipments.any(func(c):return c.get("traderId",-1)==trader.id):return
	var here:Dictionary={}
	for town:Dictionary in towns:
		if trader.at==town.id:here=town
	if here.is_empty():
		# A closed market may still have a cart parked there. It can leave
		# to sell its remaining wares elsewhere without buying new goods.
		for city:Dictionary in state.cities:
			if trader.at==city.id and not city.get("tradeDisabled",false):here=city
	if here.is_empty():return
	var stock:Dictionary=w.city_stock(here)
	var reserve:Dictionary=w.demand(state,here)
	var can_buy:=market(w,here)
	var candidates:=[]
	for other:Dictionary in towns:
		if not Taxes.connected(state,here,other):continue
		var need:Dictionary=w.demand(state,other)
		var dest:Dictionary=w.city_stock(other)
		var inbound:Dictionary=w.incoming_goods(state,other)
		var best:Dictionary={}
		for key:String in need:
			if other.get("supplyAgreements",{}).has(key) and not other.supplyAgreements[key].get("automatic",false):continue
			if key not in Access.DATA.data.goods and key not in ["bread","grain","pottery"] and not Access.TRADE_AGE.has(key):continue
			if not Access.cargo_allowed(key,int(state.ages[here.team])):continue
			var carried:=float(trader.goods.get(key,0))
			var surplus:=minf(Taxes.export_limit(here,key),float(stock.get(key,0))-float(reserve.get(key,0))) if can_buy else 0.
			if carried<=0 and (surplus<1 or not trader.goods.is_empty()):continue
			var held:=float(dest.get(key,0))+float(inbound.get(key,0))
			var missing:=float(need[key])-held
			if missing<=0:continue
			var buy:float=0. if carried>0 else w.Exchange.local_price(w,key,stock[key],float(reserve.get(key,0)),here)
			var sell:float=w.Exchange.local_price(w,key,held,need[key],other)
			var qty:=minf(missing,minf(w.Exchange.free_space(w,other,key),Taxes.funds(other)/sell))
			qty=minf(qty,carried) if carried>0 else floorf(minf(12.,minf(qty,minf(surplus,float(trader.cash)/buy))))
			if qty<=0:continue
			var profit:float=qty*(sell-buy-float(w.UNIT_VALUE.get(key,1.))*Taxes.rate(other,"independent"))-.04*w.distance(here,other)
			if profit>float(best.get("profit",0)):best={"town":other,"key":key,"qty":qty,"buy":buy,"sell":sell,"profit":profit}
		if not best.is_empty():candidates.append(best)
	candidates.sort_custom(func(a,b):return a.profit>b.profit)
	# If stranded without a surplus, travel empty to a nearby supply market.
	if candidates.is_empty() and trader.goods.is_empty():
		for town:Dictionary in towns:
			if Taxes.connected(state,here,town) and not w.trade_signals(state,town).offers.is_empty():
				candidates.append({"town":town,"key":"","qty":0.,"buy":0.,"profit":0.})
		candidates.sort_custom(func(a,b):return w.distance(here,a.town)<w.distance(here,b.town))
	# Compare the best few actual routes before committing any goods.
	# Hazard and time affect the decision, never the wallet balance.
	var threats:Dictionary={}
	var deal:Dictionary={}
	var legs:Array=[]
	var best_score:=-INF
	for bid:Dictionary in candidates.slice(0,3):
		var route:Variant=w.merchant_route(state,here,bid.town,int(here.team),path,cells,dist,"independent",float(bid.qty),threats)
		if route==null or route.is_empty():continue
		var terms:Dictionary=w.Exchange.trip_cost(w,state,bid.town,route)
		var score:float=-terms.time-terms.risk*w.RISK_WEIGHT
		if bid.qty>0.:
			var margin:float=bid.profit-terms.risk*bid.qty*bid.sell
			if margin<=0.:continue
			score=margin/terms.time
		if score>best_score:
			best_score=score
			deal=bid
			legs=route
	if deal.is_empty():return
	var to:Dictionary=deal.town
	if deal.buy>0:
		var paid:float=deal.buy*deal.qty
		stock[deal.key]-=deal.qty
		stock.gold=float(stock.get("gold",0))+paid
		trader.cash-=paid
		trader.paidForGoods=paid
		trader.unitCost=deal.buy
		trader.goods[deal.key]=deal.qty
		Taxes.sale(state,state.nextShipment,here,to,deal.key,deal.qty,deal.buy,"public","independent")
		Taxes.record(state,here,int(to.id),deal.key,deal.qty,false)
	var cargo:={"traderId":cursor,"homeCity":-1,"id":state.nextShipment,"merchantV87":true,"team":here.team,
		"from":here.id,"to":to.id,"c":here.c,"r":here.r,"purse":trader.cash,"departureCash":trader.cash,"goods":trader.goods,"fees":[],
		"mode":legs[0].mode,"legs":legs,"leg":0,"path":legs[0].path.duplicate(true),
		"rangeLeft":w.SEA_RANGE if legs[0].mode=="sea" else w.ROAD_RANGE,"travelClock":0.,"shiftSteps":0,
		"startedAt":state.time,"status":TranslationServer.translate("Independent merchant"),"expectedMargin":deal.profit}
	trader.goods={}
	trader.cash=0.
	state.nextShipment+=1
	state.shipments.append(cargo)

static func arrive(w:Variant,state:Dictionary,cargo:Dictionary,city:Dictionary)->void:
	var trader:Dictionary=state.freeTraders[int(cargo.traderId)]
	# Cash basis includes every toll and lodging charge, even on a trip
	# that ends with unsold stock. Departure cash is captured before travel.
	w.pay_visit(state,cargo,city)
	var stock:Dictionary=w.city_stock(city)
	var need:Dictionary=w.demand(state,city)
	for key:String in cargo.goods.keys():
		var held:=float(stock.get(key,0))
		var goal:=float(need.get(key,0))
		var price:float=w.Exchange.local_price(w,key,held,goal,city)
		var qty:=minf(cargo.goods[key],minf(goal-held,minf(w.Exchange.free_space(w,city,key),Taxes.funds(city)/price)))
		if qty>0:
			stock.gold-=price*qty
			cargo.purse+=price*qty
			stock[key]=held+qty
			cargo.goods[key]-=qty
			Taxes.sale(state,cargo.id,{"id":cargo.from},city,key,qty,price,"independent","public")
			Taxes.record(state,city,int(cargo.from),key,qty,true,cargo)
		if cargo.goods[key]<.000001:cargo.goods.erase(key)
	trader.netCash=float(trader.get("netCash",0))+float(cargo.purse)-float(cargo.get("departureCash",cargo.purse))-float(trader.get("paidForGoods",0))
	# Only one commodity can be carried at once. Unsold inventory is
	# valued at its purchase price, not at a speculative destination quote.
	var inventory:=0.
	for quantity in cargo.goods.values():inventory+=float(quantity)*float(trader.get("unitCost",0))
	trader.profit=trader.netCash+inventory
	trader.paidForGoods=0.
	trader.at=city.id
	trader.cash=cargo.purse
	trader.goods=cargo.goods
	state.shipments.erase(cargo)
