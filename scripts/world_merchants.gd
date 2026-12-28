class_name WorldMerchants
extends RefCounted
const Rail=preload("res://scripts/rail_investment.gd")
const Health=preload("res://scripts/town_health.gd")
const Compute=preload("res://scripts/economy_compute.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Taxes=preload("res://scripts/trade_policy.gd")
const FreeTrade=preload("res://scripts/free_traders.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Movement=preload("res://scripts/world_movement.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Production=preload("res://scripts/lumber_production.gd")
const Naval=preload("res://scripts/naval_rules.gd")
const Exchange=preload("res://scripts/merchant_exchange.gd")
const Policy=preload("res://scripts/city_policy.gd")
const SINGLE_LOAD:=12
const ROAD_RANGE:=32
const SEA_RANGE:=72
const ROAD_SHIFT:=8
const SEA_SHIFT:=18
const CAMP_TIME:=360.0
const RISK_WEIGHT:=4.*CAMP_TIME
const TOWN_REST:=300.0
const INN_REST:=240.0

# Sea planning must also run when the town's only port is in a district.
# Wholesale values in gold per unit. Common local provisions form the base;
# worked materials and scarce finished wares carry more value in the same cart.
const Prices=preload("res://scripts/market_prices.gd")
const UNIT_VALUE=Prices.UNIT_VALUE

static func load_value(goods:Dictionary)->float:
	var value:=0.
	for key in goods:value+=float(goods[key])*float(UNIT_VALUE.get(key,1.))
	return value

static func has_sea_activity(state: Dictionary) -> bool:
	for city in state.get("cities",[]):
		for building in buildings(city):
			if building.type in ["dock","quay","harbor"] and building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("disabled",false):return true
	for cargo in state.get("shipments",[]):
		if cargo.get("mode","")=="sea":return true
	return false

static func city_stock(city: Dictionary) -> Dictionary:
	return city.economy.realms[city.team].resources
static func distance(a: Dictionary,b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))
static func buildings(city: Dictionary) -> Array:
	var result: Array=city.economy.buildings.duplicate()
	for district in city.get("districts",{}).values():result.append_array(district.get("economy",{}).get("buildings",[]))
	return result
static func reserves(city: Dictionary) -> Dictionary:
	var pop:=float(city.economy.realms[city.team].get("pop",3));if pop==0:pop=3
	return {"bread":maxf(20,pop*Economy.MEAL*4.),"water":maxf(18,pop*2),"wood":50,"stone":28,"plank":20,"grain":10,"flour":10,"ore":12,"coal":10,"iron":8,"weapons":5,"paper":8,"saltpeter":8,"gunpowder":8,"steel":12,"machines":10,"oil":12,"fuel":10,"vehicles":3,"clay":8,"pottery":5,"cutstone":5,"copper":5,"tin":4,"bronze":5,"carts":2}
static func demand(state: Dictionary,city: Dictionary) -> Dictionary:
	var need:=reserves(city)
	var age:=int(state.ages[city.team]);var pop:=float(city.economy.realms[city.team].pop)
	for key in Needs.DATA.data.goods:
		var definition: Dictionary=Needs.DATA.data.goods[key]
		if int(definition.get("age",0))>age:continue
		need[key]=maxf(4,pop*Economy.MEAL*2.) if definition.get("food",false) else maxf(2,pop*0.3) if definition.get("luxury",false) else 4
	# A cellar is shared by all foods. Leave room for harvests, staples
	# and explicit orders when the local market unlocks new varieties.
	var basket:=0.
	for key:String in Needs.DATA.data.goods:
		if key in Economy.DATA.data.food_keys:basket+=float(need.get(key,0))
	var sites:=buildings(city)
	var limit:=Economy.storage_limit(sites,"bread")*.4
	if basket>limit:
		for key:String in Needs.DATA.data.goods:
			if key in Economy.DATA.data.food_keys and need.has(key):need[key]=maxf(1.,floorf(need[key]*limit/basket))
	if age>=1:need.pottery=maxf(3,pop*0.3)
	for b in sites:
		if not b.get("ready",false) or b.get("disabled",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var input: Dictionary=Economy.DATA.data.buildings.get(b.type,{}).get("input",{})
		for key in input:need[key]=maxf(float(need.get(key,0)),float(input[key])*(12 if b.type in ["steelworks","engineworks","powerplant","refinery"] else 4))
	if Policy.priority(city)=="supplies":
		need.bread=maxf(float(need.bread),pop*Economy.MEAL*6.)
		need.water=maxf(float(need.water),pop*2.7)
	# Protect an outstanding era payment against automatic exports. Only
	# the AI creates additional orders. Player purchases remain voluntary.
	var team:=int(city.team)
	if team<state.get("research",[]).size():
		var wait:Variant=state.research[team].get("ageWait")
		if wait is Dictionary:
			var costs:Dictionary=preload("res://data/era_economy.json").data.era_materials.get(str(wait.id),{})
			for key:String in costs:
				var target:=float(costs[key])
				if team==0:target=minf(target,float(city_stock(city).get(key,0)))
				need[key]=maxf(float(need.get(key,0)),target)
	var requests: Array=[city.get("aiImportRequestsV128",{}),city.get("importRequests",{}),city.get("marketInputs",{})]
	if team>0:
		requests.append(city.get("transitionReserve",{}))
		requests.append(Rail.active(state,city).get("target",{}))
	if team>0 and float(state.get("time",0.))<float(city.get("bridgeSupplyUntil",0.)) and not city.get("besieged",false):
		requests.append(city.get("bridgeSupply",{}))
	if team>0 and city.has("navalSupply"):requests.append(city.navalSupply)
	if int(city.team)>0 and preload("res://scripts/ai_growth_policy.gd").needs_masonry(state,city):requests.append(preload("res://scripts/ai_growth_policy.gd").MASONRY_STOCK)
	# Metal goes to the towns that train the soldiers, from any town or friend with some to spare.
	if team>0 and team<state.get("ages",[]).size():requests.append(preload("res://scripts/ai_growth_policy.gd").arms_metal(city,int(state.ages[team])))
	for request in requests:
		for key in request:need[key]=maxf(float(need.get(key,0)),float(request[key]))
	# Do not immediately export a reserve that the player just contracted.
	for agreement:Dictionary in city.get("supplyAgreements",{}).values():
		if agreement.get("automatic",false):continue
		need[agreement.key]=maxf(float(agreement.target),float(need.get(agreement.key,0)))
	for key:String in need.keys():
		if not Needs.Access.cargo_allowed(key,age):need.erase(key)
	return need

# Buy the local order from real households at the normal price. A
# producer can also buy up to one saleable batch for its partner above
# local demand. Only the normal caravan can carry this surplus away.
static func rail_orders(state:Dictionary,city:Dictionary,requests:Dictionary)->void:
	var plan:=Rail.active(state,city)
	if plan.is_empty():return
	for key:String in plan.target:
		requests[key]=maxf(float(requests.get(key,0)),float(plan.target[key]))
	for peer:Dictionary in state.cities:
		if peer.id!=plan.peer:continue
		var other:=Rail.active(state,peer)
		if other.is_empty() or other.peer!=city.id:return
		var held:=demand(state,city)
		var incoming:=incoming_goods(state,peer)
		for key:String in other.target:
			if key not in ["iron","steel","machines","plank","stone"]:continue
			var missing:=float(other.target[key])-float(city_stock(peer).get(key,0))-float(incoming.get(key,0))
			# Road tolls can leave a fraction outstanding. Caravans load
			# whole units, so a supplier needs a saleable final unit.
			if missing>.0001:
				requests[key]=maxf(float(requests.get(key,0)),float(held.get(key,0))+minf(20.,ceilf(missing)))
		return

static func trade_signals(state: Dictionary,city: Dictionary) -> Dictionary:
	var stock := city_stock(city)
	var need := demand(state,city)
	var offers := []
	var requests := []
	for key in need:
		if key=="gold" or not Economy.DATA.data.resource_names.has(key):continue
		var target := float(need[key])
		var difference := float(stock.get(key,0))-target
		if difference>=4:
			offers.append({"key":key,"amount":floori(difference)})
		elif difference<=-4:
			requests.append({"key":key,"amount":ceili(-difference)})
	var largest_first := func(a: Dictionary,b: Dictionary):return a.amount>b.amount if a.amount!=b.amount else a.key<b.key
	offers.sort_custom(largest_first)
	requests.sort_custom(largest_first)
	return {"offers":offers,"requests":requests}

# Scarcity at the buyer and stock above the seller's own reserve set the dispatch price.
static func unit_quote(key:String,held:float,target:float,surplus:float,reserve:float,buyer:Dictionary={},seller:Dictionary={})->float:
	var shortage:=clampf(1.-held/maxf(1.,target),0.,1.)
	var abundance:=clampf(surplus/maxf(8.,reserve),0.,2.)
	var premium:=Prices.premium(buyer,key)+maxf(0.,Prices.trend(buyer,key))
	var discount:=minf(0.,Prices.trend(seller,key))*minf(1.,abundance)
	var regional:=Prices.regional(buyer,key,1.-shortage)+Prices.regional(seller,key,1.+abundance)
	var factor:=1.+(.40+premium)*shortage-.16*abundance+discount+regional
	return snappedf(float(UNIT_VALUE.get(key,1.))*factor,0.01)

static func import_quote(state:Dictionary,buyer:Dictionary,seller:Dictionary,key:String)->float:
	var target:=float(demand(state,buyer).get(key,0))
	var reserve:=float(demand(state,seller).get(key,0))
	var held:=float(city_stock(buyer).get(key,0))+float(incoming_goods(state,buyer).get(key,0))
	var surplus:=minf(Taxes.export_limit(seller,key),float(city_stock(seller).get(key,0))-reserve)
	return unit_quote(key,held,target,surplus,reserve,buyer,seller)

static func incoming_goods(state:Dictionary,city:Dictionary)->Dictionary:
	return Needs.Access.incoming_goods(state,city)

# Quote and accept against the same available stock, storage, and funds.
# Other shipments already travelling to this town also need space.
static func offer(state:Dictionary,city:Dictionary,source:Dictionary,key:String)->Dictionary:
	if not Needs.Access.cargo_allowed(key,int(state.ages[city.team])) or not Economy.DATA.data.resource_names.has(key):return {}
	if city.id==source.id or city.get("tradeDisabled",false) or source.get("tradeDisabled",false):return {}
	if state.has("explored") and not Taxes.connected(state,city,source):return {}
	if not Diplomacy.merchant_access(state,int(city.team),source):return {}
	var available:=floori(minf(Taxes.export_limit(source,key),float(city_stock(source).get(key,0))-float(demand(state,source).get(key,0))))
	if available<1:return {}
	var stock:=city_stock(city)
	var inbound:=incoming_goods(state,city)
	var room:=floori(Economy.storage_limit(buildings(city),key)-storage_used(stock,key)-storage_used(inbound,key))
	var price:=import_quote(state,city,source,key) if city.team!=source.team else 0.
	var amount:=mini(SINGLE_LOAD,mini(available,maxi(0,room)))
	if price>0:amount=mini(amount,floori(Taxes.funds(city)/price))
	return {"available":available,"quantity":amount,"price":price,"room":room,"inbound":float(inbound.get(key,0))}

static func request_import(state: Dictionary,city: Dictionary,source: Dictionary,key: String,requested:=SINGLE_LOAD) -> bool:
	if requested<1 or not active_order(state,city).is_empty():return false
	var terms:=offer(state,city,source,key)
	var quantity:=mini(requested,int(terms.get("quantity",0)))
	if quantity<1:return false
	var held:=float(city_stock(city).get(key,0))
	city.preferredImport={"key":key,"source":source.id,"target":held+terms.inbound+quantity,"quantity":quantity,"until":float(state.time)+300.}
	return true

static func agree(state:Dictionary,city:Dictionary,source:Dictionary,key:String,target:float)->bool:
	if not Taxes.connected(state,city,source) or not Needs.Access.cargo_allowed(key,int(state.ages[city.team])) or not Economy.DATA.data.resource_names.has(key):return false
	if target<1. or target>Economy.storage_limit(buildings(city),key):return false
	if not city.has("supplyAgreements"):city.supplyAgreements={}
	city.supplyAgreements[key]={"source":source.id,"target":target,"key":key}
	return true

static func priority_order(state:Dictionary,city:Dictionary,inbound:Dictionary)->Dictionary:
	var stock:=city_stock(city)
	var order:=active_order(state,city)
	if not order.is_empty():
		if float(stock.get(order.key,0))+float(inbound.get(order.key,0))+0.0001<float(order.target):return order
		city.erase("preferredImport")
	var best:Dictionary={}
	var ratio:=1.
	for deal:Dictionary in city.get("supplyAgreements",{}).values():
		var coverage:float=(float(stock.get(deal.key,0))+float(inbound.get(deal.key,0)))/maxf(1.,deal.target)
		if coverage>=ratio:continue
		for source:Dictionary in state.cities:
			if source.id==deal.source and Taxes.connected(state,city,source) and float(city_stock(source).get(deal.key,0))>float(demand(state,source).get(deal.key,0)):
				best=deal
				ratio=coverage
				break
	return best

static func active_order(state: Dictionary,city: Dictionary) -> Dictionary:
	var order: Dictionary=city.get("preferredImport",{})
	if order.is_empty() or float(state.time)>=float(order.until):return {}
	return order
static func storage_used(stock: Dictionary,key: String) -> float:
	if key not in Economy.DATA.data.food_keys:return float(stock.get(key,0))
	var total:=0.0
	for food in Economy.DATA.data.food_keys:total+=float(stock.get(food,0))
	return total
# Price the directed links together. Terrain, diplomacy and real path lengths
# still decide which of these links can be used by the caravan.
static func stop_matrix(stops:Array)->PackedInt32Array:
	var count:=stops.size()
	if count<2 or count*count>Compute.LIMIT or not Compute.available():return PackedInt32Array()
	var data:=PackedInt32Array()
	for stop:Dictionary in stops:
		var port:Dictionary=stop.get("exit",{})
		var fee:=roundi(stop.tariff*10000.)
		if absf(fee/10000.-stop.tariff)>1e-10:return PackedInt32Array()
		data.append_array(PackedInt32Array([stop.c,stop.r,port.get("c",0),port.get("r",0),int(stop.port),stop.restSeconds,fee]))
	return Compute.run(Compute.ROUTES,data,count*count,count)

static func merchant_route(state: Dictionary,from: Dictionary,to: Dictionary,team: int,find_path: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array(),category:="visitor",load_units:=0.,threats:Dictionary={}) -> Variant:
	var stops: Array=[]
	var rates:={}
	var capacities:={}
	var docking:={}
	for endpoint:Dictionary in [from,to]:
		if endpoint.get("villageStop",false) or endpoint.get("temporaryStop",false):
			stops.append({"id":"city:"+str(int(endpoint.id)),"cityId":endpoint.id,"team":endpoint.team,"c":endpoint.c,"r":endpoint.r,"port":false,"restSeconds":CAMP_TIME,"tariff":0.})
	for city in state.cities:
		if city.get("tradeDisabled",false) or not Diplomacy.merchant_access(state,team,city):continue
		var rest:=INN_REST if Roads.rest_stop(city,city) else CAMP_TIME
		var tariff:=Taxes.rate(city,category)*20.
		stops.append({"id":"city:"+str(int(city.id)),"cityId":city.id,"team":city.team,"c":city.c,"r":city.r,"port":false,"restSeconds":rest,"tariff":tariff})
		if not cells.is_empty() and distances.size()==cells.size():
			var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
			for context in contexts:
				var ages:Array=state.get("ages",[])
				var required:=Ports.draft(int(ages[team]) if team>=0 and team<ages.size() else 0)
				var dock:=Ports.landing(context,false,required)
				if dock.is_empty():continue
				var exit: Variant=Naval.harbor_exit(cells,distances,state.research[team].known,Vector2i(int(context.c),int(context.r)),true)
				if exit==null:continue
				var port_id:="port:%d:%d:%d"%[int(city.id),int(context.c),int(context.r)]
				rates[port_id]=Ports.rate(dock)
				docking[port_id]=Ports.mooring_seconds(dock)
				var capacity:=0.
				for berth:Dictionary in context.economy.buildings:
					if Ports.is_berth(berth) and Ports.active(berth) and Ports.depth(berth)>=required:capacity+=Ports.rate(berth)
				capacities[port_id]=maxf(rates[port_id],capacity)
				var dock_rest:=INN_REST if Roads.rest_stop(city,context) else CAMP_TIME
				stops.append({"id":port_id,"cityId":city.id,"team":city.team,"c":context.c,"r":context.r,"port":true,"exit":exit,"restSeconds":dock_rest,"tariff":tariff if dock.get("harborOffice",false) else 0.})
	var first:="city:"+str(int(from.id));var target:="city:"+str(int(to.id));var start: Dictionary={}
	for stop in stops:
		if stop.id==first:start=stop;break
	if start.is_empty():return null
	if not threats.has(team):threats[team]=Exchange.hazards(state,team)
	var areas:Dictionary=threats[team]
	var work:=Ports.backlog(state) if not rates.is_empty() else {}
	var elapsed:={}
	elapsed[first]=0.
	var links:=stop_matrix(stops)
	var row_by_id:={}
	if not links.is_empty():
		for i in stops.size():row_by_id[stops[i].id]=i*stops.size()
	var best: Dictionary={};best[first]=0.0;var previous: Dictionary={};var queue: Array=[start]
	while not queue.is_empty():
		queue.sort_custom(func(a,b):return float(best[a.id])<float(best[b.id]))
		var current: Dictionary=queue.pop_front()
		if current.id==target:break
		for col in stops.size():
			var next:Dictionary=stops[col]
			# A town and its satellite piers can produce many return links.
			# Travel, fees and handling are nonnegative, so a link back to a
			# cheaper stop cannot improve its route. Skip both path searches.
			if float(best.get(next.id,INF))<=float(best[current.id]):continue
			var edge_index:=-1 if links.is_empty() else 4*(int(row_by_id[current.id])+col)
			var path: Variant=null;var mode: String="road"
			if (distance(current,next) if edge_index<0 else links[edge_index])<=ROAD_RANGE:
				path=find_path.call(current,next,team)
				if path!=null and path.size()>ROAD_RANGE:path=null
			var road_time:=0.
			var risk:=0.
			var handling:=0.
			if path!=null:
				var cursor:Dictionary=current
				for step:Dictionary in path:
					var cell:=Vector2i(int(step.c),int(step.r))
					road_time+=Movement.duration(Vector2i(int(cursor.c),int(cursor.r)),cell,3.,Roads.freight_boost(state,cursor,step,float(state.time),team,true))
					if not areas.is_empty():
						var danger:=float(areas.get(cell,0.))
						if danger>0.:
							var escort:Dictionary=state.get("portRoads",{}).get(Roads.road_key(cursor,step),{})
							if escort.get("secure",false) and int(escort.get("team",-1))==team:danger*=.5
							risk=minf(.25,risk+danger)
					cursor=step
			if current.port and next.port and (distance(current.exit,next.exit) if edge_index<0 else links[edge_index+1])<=SEA_RANGE and not cells.is_empty():
				var sea: Variant=Naval.sea_path(cells,distances,state.research[team].known,Vector2i(int(current.exit.c),int(current.exit.r)),Vector2i(int(next.exit.c),int(next.exit.r)),true)
				if sea!=null and sea.size()+2<=SEA_RANGE:
					var sailing:float=(sea.size()+2)*1.5+floori(float(sea.size()+1)/SEA_SHIFT)*CAMP_TIME
					var rate:float=rates[next.id]
					# Dockhands keep working while this shipment is en route.
					var wait:=maxf(0.,float(work.get(next.id,0.))/float(capacities[next.id])-float(elapsed[current.id])-sailing)
					var service:=wait+load_units/rate+float(docking[next.id])
					# Road ambushes do not threaten a ship at sea.
					# Compare risks without changing real travel time.
					var sea_risk:=float(areas.get(Vector2i(next.c,next.r),0.))
					if path==null or sailing+service+sea_risk*RISK_WEIGHT<road_time+risk*RISK_WEIGHT+floori(float(maxi(0,path.size()-1))/ROAD_SHIFT)*CAMP_TIME:
						path=[current.exit];path.append_array(sea);path.append({"c":next.c,"r":next.r})
						mode="sea"
						risk=sea_risk
						handling=service
			if path==null:continue
			var travel:float=path.size()*1.5 if mode=="sea" else road_time
			var shift:=SEA_SHIFT if mode=="sea" else ROAD_SHIFT
			var camps:=floori(float(maxi(0,path.size()-1))/shift)
			var stop_cost:=float(next.restSeconds)+float(next.tariff)*35. if edge_index<0 else links[edge_index+2]/10000.
			var duration:=travel+camps*CAMP_TIME+handling
			var resting:bool=next.cityId!=to.id and not path.is_empty()
			var cost:=float(best[current.id])+duration+risk*RISK_WEIGHT+(stop_cost if resting else 0.0)
			if cost>=float(best.get(next.id,INF)):continue
			elapsed[next.id]=float(elapsed[current.id])+duration+(float(next.restSeconds) if resting else 0.)
			best[next.id]=cost
			var leg:={"stop":next,"mode":mode,"path":path,"travelSeconds":travel,"risk":risk}
			if mode=="sea":
				leg.handlingSeconds=handling
				leg.secondsPerUnit=1./float(rates[next.id])
			previous[next.id]={"from":current,"leg":leg}
			var queued:=false
			for item in queue:
				if item.id==next.id:queued=true;break
			if not queued:queue.append(next)
	if not best.has(target):return null
	var legs: Array=[];var current_id:=target
	while current_id!=first:
		if not previous.has(current_id):return null
		var edge: Dictionary=previous[current_id];legs.push_front(edge.leg);current_id=edge.from.id
	return legs if not legs.is_empty() else null

static func pay_visit(state: Dictionary,cargo: Dictionary,city: Dictionary,rest:=false) -> void:
	var stock:=city_stock(city)
	var paid: Dictionary={}
	var value:=load_value(cargo.goods)
	var home:int=int(cargo.get("homeCity",cargo.get("exchangeCity",cargo.to)))
	if int(city.id)==home:return
	if city.get("villageStop",false):return
	if int(cargo.get("lastDutyCity",-1))==int(city.id):return
	cargo.lastDutyCity=city.id
	var category:="independent" if cargo.has("traderId") else "visitor"
	var due:=value*Taxes.rate(city,category)
	var gold:=minf(float(cargo.get("purse",0)),due) if rest or cargo.has("privateFamily") or cargo.has("traderId") else 0.0
	if gold>0:
		cargo.purse-=gold
		Taxes.credit(city,category,gold)
	var share:=(due-gold)/value if value>0.0 else 0.0
	for key in cargo.goods:
		var fee:=float(cargo.goods[key])*share
		var free:=maxf(0.0,Economy.storage_limit(buildings(city),key)-storage_used(stock,key))
		fee=minf(fee,free)
		if fee<=0:continue
		cargo.goods[key]=float(cargo.goods[key])-fee
		stock[key]=float(stock.get(key,0))+fee
		paid[key]=fee
		if not city.has("tradeIncomeGoods"):city.tradeIncomeGoods={}
		if not city.tradeIncomeGoods.has(category):city.tradeIncomeGoods[category]={}
		var receipts:Dictionary=city.tradeIncomeGoods[category]
		receipts[key]=float(receipts.get(key,0))+fee
	if not cargo.has("fees"):cargo.fees=[]
	var fee_row:={"category":category,"city":city.id,"time":state.time,"goods":paid,"gold":gold,"rest":rest,"shipment":cargo.get("id",-1)}
	cargo.fees.append(fee_row)
	if gold>0. or not paid.is_empty():Taxes.ledger_entry(city,fee_row.duplicate(true))
	if rest:
		var ledger: Dictionary=city.get("caravanIncome",{"stops":0,"gold":0.0,"goods":{}})
		ledger.stops=int(ledger.stops)+1
		ledger.gold=float(ledger.gold)+gold
		for key in paid:ledger.goods[key]=float(ledger.goods.get(key,0))+float(paid[key])
		city.caravanIncome=ledger

static func lodging(city:Dictionary)->bool:
	for b:Dictionary in buildings(city):
		if b.type in ["taberna","inn","hotel"] and Needs.Access.open(b):return true
	return false

static func rest_city(state: Dictionary,cargo: Dictionary) -> Dictionary:
	for city: Dictionary in state.cities:
		if not Roads.rest_stop(city,cargo):continue
		if not city.get("tradeDisabled",false) and Diplomacy.merchant_access(state,int(cargo.team),city):
			return city
	return {}

static func begin_rest(state: Dictionary,cargo: Dictionary,city: Dictionary) -> void:
	var duration:=CAMP_TIME
	cargo.status="Resting at anchor" if cargo.mode=="sea" else "Resting in a roadside camp"
	if not city.is_empty() and Roads.rest_stop(city,cargo):
		duration=INN_REST
		cargo.status="Rest stop · "+str(city.get("name","linn"))
		pay_visit(state,cargo,city,true)
	cargo.restLeft=duration
	cargo.shiftSteps=0
	cargo.travelClock=0.0
	cargo.travelDuration=0.0

# Ordinary dispatches are limited per trading partner. Each staffed shop adds
# one export slot shared by all partners of its city, including its districts.
static func staffed_shops(city: Dictionary) -> int:
	var count := 0
	for shop in buildings(city):
		if shop.type=="merchant_house" and shop.get("ready",false) and float(shop.get("hp",0))>0 and not shop.get("disabled",false) and not shop.get("virtual",false) and float(shop.get("assigned",0))>0.01:
			count += 1
	return count

# A private commission buys only exportable stock. Payment and freight leave the
# family's purse when the cart sets out. The purchased load stays in transit.
static func family_shipment(state:Dictionary,to:Dictionary,towns:Array,path:Callable,cells:Array,distances:PackedInt32Array,reserved:Dictionary,threats:Dictionary={})->bool:
	var accounts:Dictionary=to.get("familyAccounts",{})
	if not accounts.values().any(func(w):return w.has("materialOrder")):return false
	if state.shipments.any(func(c):return c.has("privateFamily") and c.to==to.id):return false
	var properties:=buildings(to)
	if not properties.any(func(b):return b.type in ["market","trading_post","merchant_house","harbor"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0):return false
	for family:String in accounts:
		var wallet:Dictionary=accounts[family]
		var good:=str(wallet.get("materialOrder",""))
		if good not in ["bronze","gems"]:continue
		if not properties.any(func(b):return str(b.get("ownerFamily",""))==family and b.get("ownerAuto",true) and b.get("houseDesignV354",{}).has("lotOrigin") and not b.houseDesignV354.has("luxuryInlay") and float(b.get("hp",0))>0):
			wallet.erase("materialOrder");continue
		var quantity:=ceilf(2.-float(wallet.get("privateMaterials",{}).get(good,0))-float(city_stock(to).get(good,0)))
		if quantity<=0.:continue
		var candidates:Array=towns.duplicate()
		candidates.sort_custom(func(a,b):return distance(a,to)<distance(b,to))
		for src:Dictionary in candidates:
			if src.id==to.id or not Diplomacy.merchant_access(state,int(to.team),src):continue
			var pile:=city_stock(src)
			var keep:=float(demand(state,src).get(good,0))
			var surplus:=float(pile.get(good,0))-keep-float(reserved.get("%d/%s"%[src.id,good],0))
			if surplus<quantity:continue
			var route:Variant=merchant_route(state,src,to,int(to.team),path,cells,distances,"visitor",quantity,threats)
			if route==null or route.is_empty():continue
			var steps:=0
			for leg:Dictionary in route:steps+=leg.path.size()
			var value:=quantity*unit_quote(good,0.,quantity,surplus,keep,to,src)
			var freight:=1.+steps*.12
			var purse:=ceilf((route.size()+ceilf(float(steps)/ROAD_SHIFT)+2.)*1.6)
			if float(wallet.get("gold",0))<value+freight+purse+4.:continue
			wallet.gold-=value+freight+purse;wallet.materialInTransit=true
			pile[good]-=quantity;pile.gold=float(pile.get("gold",0))+value+freight
			var cargo:Dictionary={"id":state.nextShipment,"merchantV87":true,"privateFamily":family,"homeCity":to.id,"team":to.team,"from":src.id,"to":to.id,"c":src.c,"r":src.r,"goods":{good:quantity},"purse":purse,"fees":[],"mode":route[0].mode,"leg":0,"legs":route,"path":route[0].path.duplicate(true),"rangeLeft":SEA_RANGE if route[0].mode=="sea" else ROAD_RANGE,"startedAt":state.time,"travelClock":0.,"shiftSteps":0,"status":"The family's material order"}
			Taxes.sale(state,cargo.id,src,to,good,quantity,value/quantity,"public","family",freight)
			pay_visit(state,cargo,src)
			state.nextShipment+=1;state.shipments.append(cargo)
			return true
	return false

static func mark_supply(cargo:Dictionary,purpose:String)->void:
	if purpose.is_empty():return
	cargo.domesticSupply=purpose
	match purpose:
		"relief":
			cargo.relief=true
			cargo.status=TranslationServer.translate("Emergency food shipment")
		"depot":cargo.status=TranslationServer.translate("Provisions for the garrison")
		"water":cargo.status=TranslationServer.translate("Water from another town")
		_:cargo.status=TranslationServer.translate("Building supplies from another town")

# Towns with a training ground can ask other towns in the same realm
# for a recruiting reserve. Other towns only request emergency meals.
static func domestic_orders(city:Dictionary)->bool:
	return int(city.team)>0 or city.get("domesticOrders",false)

static func depot_reserve(city:Dictionary,sites:Array,age:int)->float:
	if age<1 or not domestic_orders(city):return 0.
	for b:Dictionary in sites:
		if b.type in ["barracks","archery","stable","siegeworkshop","crossbow_range"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0:
			return preload("res://scripts/ai_military.gd").recruitment_food(city.economy.realms[city.team].pop,age)
	return 0.

# Only expedite goods already permitted by the era and normal market
# targets. The same wagon can also fill lower-priority ordinary orders.
static func urgent_material(city:Dictionary,need:Dictionary,inbound:Dictionary)->String:
	if not domestic_orders(city) or city.get("besieged",false):return ""
	var stock:=city_stock(city)
	for key:String in ["water","wood","stone"]:
		if not need.has(key) or city.get("supplyAgreements",{}).has(key):continue
		if key=="water" and city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false) and not city.economy.realms[city.team].get("waterShortage",false):continue
		var critical:=minf(float(need[key])*.4,{"water":6.,"wood":16.,"stone":8.}[key])
		if float(stock.get(key,0))+float(inbound.get(key,0))<critical:return key
	return ""

# Use the ordinary caravan pipeline for domestic famine relief. A town
# can share several staple foods without accumulating a full reserve of
# each variety first. The same goods cannot be promised a second time.
static func relief_needed(city:Dictionary,inbound:Dictionary)->float:
	if not domestic_orders(city) or city.get("besieged",false):return 0.
	var realm:Dictionary=city.economy.realms[city.team]
	var meals:=maxf(1.,float(realm.pop))*Economy.MEAL
	var stores:=Needs.food_total(realm.resources)+float(city.get("wellbeingHouseholds",{}).get("food",0))
	if stores>=meals*1.5 and not realm.get("foodShortage",false):return 0.
	return maxf(0.,meals*4.-stores-Needs.food_total(inbound))

static func relief_load(state:Dictionary,source:Dictionary,dest:Dictionary,missing:float,space:float,reserved:Dictionary,keep:float=0.)->Dictionary:
	if missing<=0. or space<1. or source.team!=dest.team or source.id==dest.id or source.get("besieged",false):return {}
	var realm:Dictionary=source.economy.realms[source.team]
	if realm.get("needsShortage",false) or realm.get("foodShortage",false):return {}
	var stock:Dictionary=realm.resources
	var spare:=preload("res://scripts/campaign_supply.gd").surplus(source,state.time,5.)
	spare=minf(spare,Needs.food_total(stock)-keep)
	if spare<.5:return {}
	var locked:Dictionary={}
	if int(source.team)<state.get("research",[]).size():
		var wait:Variant=state.research[source.team].get("ageWait")
		if wait is Dictionary:locked=preload("res://data/era_economy.json").data.era_materials.get(str(wait.id),{})
	var goods:={}
	for good:String in Economy.DATA.data.food_keys:
		if missing<=.00001 or space<1. or spare<.5:break
		if not stock.has(good) or (dest.get("supplyAgreements",{}).has(good) and not dest.supplyAgreements[good].get("automatic",false)):continue
		var value:=float(Economy.DATA.data.food_nutrition.get(good,0))
		if value<.7:continue
		var floor_amount:=maxf(float(source.get("supplyAgreements",{}).get(good,{}).get("target",0)),float(locked.get(good,0)))
		floor_amount=maxf(floor_amount,float(source.get("importRequests",{}).get(good,0)))
		var free:=float(stock[good])-floor_amount-float(reserved.get("%d/%s"%[source.id,good],0))
		var qty:=floori(minf(minf(ceilf(missing/value),spare/value),minf(space,free)))
		if qty<1:continue
		goods[good]=qty
		space-=qty
		spare-=qty*value
		missing-=qty*value
	return goods

# Review one recurring shortage at a time. An automatic agreement is
# a preference, never a monopoly. Manual contracts retain their terms.
static func renew_supply(state:Dictionary,town:Dictionary,towns:Array,targets:Dictionary)->void:
	if int(town.team)<=0 or float(state.time)<float(town.get("reviewSupplyAt",0)):return
	town.reviewSupplyAt=float(state.time)+120.
	var deals:Dictionary=town.get("supplyAgreements",{})
	for key in deals.keys():
		if deals[key].get("automatic",false):deals.erase(key)
	if not active_order(state,town).is_empty():return
	var inbound:=incoming_goods(state,town)
	var stock:=city_stock(town)
	var best:Dictionary={}
	var score:=0.
	var goods:=["bread","wood","stone","plank","iron","bronze","grain","fish","meat","copper","tin","clay"]
	var rail:Dictionary=Rail.active(state,town).get("target",{})
	for orders:Dictionary in [town.get("transitionReserve",{}),town.get("marketInputs",{}),rail]:
		for good:String in orders:
			if good not in goods:goods.append(good)
	for key:String in goods:
		if deals.has(key):continue
		var goal:=float(targets[town.id].get(key,0))
		var gap:=goal-float(stock.get(key,0))-float(inbound.get(key,0))
		if gap<maxf(2.,goal*.25):continue
		for source:Dictionary in towns:
			if not Taxes.connected(state,town,source):continue
			var spare:=float(city_stock(source).get(key,0))-float(targets[source.id].get(key,0))
			if spare<2.:continue
			var price:=0. if town.team==source.team else import_quote(state,town,source,key)
			if price>0. and Taxes.funds(town)<price*2.:continue
			var priority:=2. if town.get("transitionReserve",{}).has(key) else 1.5 if rail.has(key) else 1.25 if town.get("marketInputs",{}).has(key) else 1.
			var value:=priority*minf(gap,spare)/goal/(1.+distance(town,source)*.035+price*.2)
			if value>score:
				score=value
				best={"key":key,"source":source.id,"target":goal,"automatic":true}
	if not best.is_empty():
		deals[best.key]=best
		town.supplyAgreements=deals

static func plan(state: Dictionary,find_path: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array(),express:=Callable()) -> int:
	if not state.has("shipments"):state.shipments=[]
	if not state.has("nextShipment"):state.nextShipment=0
	if state.cities.size()<2:return 0
	var towns: Array=[];var count:=0
	var threats:Dictionary={}
	var shop_slots := {}
	var reserved:Dictionary={}
	for cargo:Dictionary in state.shipments:
		if cargo.has("exchangeCity") and cargo.has("key") and not cargo.get("sell",false) and not cargo.get("returning",false):
			var slot:="%d/%s"%[cargo.to,cargo.key];reserved[slot]=float(reserved.get(slot,0))+float(cargo.qty)
	for city in state.cities:
		if not city.get("tradeDisabled",false):towns.append(city)
	# Buildings and reserve targets do not change during this dispatch pass.
	# Compute them once per city, even with many partners and many goods.
	var targets:Dictionary={}
	var limits:Dictionary={}
	var bulk:Dictionary={}
	var depots:Dictionary={}
	var queues:=[[],[],[],[],[]]
	var expected_goods:={}
	for town:Dictionary in towns:
		var sites:=buildings(town)
		targets[town.id]=demand(state,town)
		limits[town.id]=Economy.storage_counts(sites)
		bulk[town.id]=Taxes.bulk(sites)
		depots[town.id]=depot_reserve(town,sites,int(state.ages[town.team]))
		var expected:=incoming_goods(state,town)
		expected_goods[town.id]=expected
		if not active_order(state,town).is_empty():queues[0].append(town)
		elif relief_needed(town,expected)>0.:queues[1].append(town)
		elif Needs.food_total(city_stock(town))+Needs.food_total(expected)<depots[town.id]:queues[2].append(town)
		elif not urgent_material(town,targets[town.id],expected).is_empty():queues[3].append(town)
		else:queues[4].append(town)
	# Keep the original order within each priority. Each destination is
	# visited just once and only receives new wagons during its own turn.
	var destinations:=[]
	for queue:Array in queues:destinations.append_array(queue)
	for destination in destinations:
		renew_supply(state,destination,towns,targets)
		var arriving:=0
		for cargo in state.shipments:
			if cargo.to==destination.id and (not cargo.has("exchangeCity") or (cargo.get("sell",false) and not cargo.get("returning",false))):arriving+=1
		if arriving>=2:continue
		var dst:=city_stock(destination);var need:Dictionary=targets[destination.id];var inbound:Dictionary=expected_goods[destination.id]
		var order:=priority_order(state,destination,inbound)
		var rail:=Rail.active(state,destination)
		var free_order:bool=order.is_empty() or order.get("automatic",false)
		var famine:=relief_needed(destination,inbound) if free_order else 0.
		var relief:=famine
		var material:=""
		if free_order and not destination.get("besieged",false):
			var buffer:float=depots[destination.id]
			var meals_in_store:=Needs.food_total(dst)+Needs.food_total(inbound)
			if famine<=0. and meals_in_store<buffer:
				relief=buffer+maxf(4.,buffer*.15)-meals_in_store
			if relief<=0.:material=urgent_material(destination,need,inbound)
		if relief<=0. and material.is_empty() and family_shipment(state,destination,towns,find_path,cells,distances,reserved,threats):count+=1;continue
		var ranked: Array=[];var index:=0
		for key in need:
			if float(need[key])<=0.:continue
			ranked.append({"key":key,"order":index,"ratio":(float(dst.get(key,0))+float(inbound.get(key,0)))/float(need[key])})
			index+=1
		ranked.sort_custom(func(a,b):return int(a.order)<int(b.order) if float(a.ratio)==float(b.ratio) else float(a.ratio)<float(b.ratio))
		var sources: Array=[];index=0
		for town in towns:
			var preferred: bool = not order.is_empty() and town.id==order.source and (not free_order or (relief<=0. and material.is_empty()))
			var distance_cost:=distance(town,destination)
			if relief>0.:
				var supply:=Needs.food_total(city_stock(town))
				var minimum:=float(town.economy.realms[town.team].pop)*Economy.MEAL*5.
				if town.team!=destination.team or supply<=maxf(minimum,depots[town.id]) or town.get("besieged",false):distance_cost+=1000
			elif not material.is_empty():
				var available:=float(city_stock(town).get(material,0))-float(targets[town.id].get(material,0))-float(reserved.get("%d/%s"%[town.id,material],0))
				if town.team!=destination.team or available<1. or town.get("besieged",false):distance_cost+=1000
			sources.append({"city":town,"order":index,"dist":-1 if preferred else distance_cost})
			index+=1
		sources.sort_custom(func(a,b):return int(a.order)<int(b.order) if a.dist==b.dist else int(a.dist)<int(b.dist))
		var dispatched:=false
		for entry in sources:
			var from: Dictionary=entry.city
			if state.has("explored") and not Taxes.connected(state,destination,from):continue
			if from.id==destination.id or not Diplomacy.merchant_access(state,int(destination.team),from):continue
			var ordinary_busy := false
			var shops_busy := 0
			for cargo in state.shipments:
				if cargo.from!=from.id:continue
				if cargo.get("merchantHouseExport",false):shops_busy+=1
				elif cargo.team==destination.team:ordinary_busy=true
			if ordinary_busy:
				if not shop_slots.has(from.id):shop_slots[from.id]=staffed_shops(from)
				if shops_busy>=int(shop_slots[from.id]):continue
			var src:=city_stock(from);var reserve:Dictionary=targets[from.id];var goods: Dictionary={}
			var room:=64. if bulk[from.id] and bulk[destination.id] else 40.
			var fast:Dictionary={}
			if not ordinary_busy and from.team==destination.team and express.is_valid():
				fast=express.call(from,destination)
				if not fast.is_empty():room=90. if fast.mode=="rail" else 75.
			var meals:=Taxes.spare_meals(from)
			if depots[from.id]>0.:meals=minf(meals,maxf(0.,Needs.food_total(src)-float(depots[from.id])))
			var prices:Dictionary={}
			var cost:=0.0
			var budget:=INF if from.team==destination.team else Taxes.funds(destination)
			var requests := ranked
			if not material.is_empty() and from.team==destination.team:
				requests=[{"key":material}]
				requests.append_array(ranked.filter(func(row):return row.key!=material))
			elif not order.is_empty() and from.id==order.source:
				requests=[{"key":order.key}]
				requests.append_array(ranked.filter(func(row):return row.key!=order.key))
			var once:=active_order(state,destination)
			if relief>0.:
				var free_food:=Economy.storage_limit_for_counts(limits[destination.id],"bread")-Economy.food_storage_total(dst)-Economy.food_storage_total(inbound)
				goods=relief_load(state,from,destination,relief,minf(room,free_food),reserved,depots[from.id])
			var sending_aid:=not goods.is_empty()
			if sending_aid:requests=[]
			for rank in requests:
				var key: String=rank.key
				if not need.has(key) and not Needs.Access.cargo_allowed(key,int(state.ages[destination.team])):continue
				var goal:=float(need.get(key,0))
				var agreement:Dictionary=destination.get("supplyAgreements",{}).get(key,{})
				if not once.is_empty() and key==once.key:
					if from.id!=once.source:continue
					goal=float(once.target)
				elif not agreement.is_empty() and not agreement.get("automatic",false):
					if from.id!=agreement.source or not Taxes.connected(state,destination,from):continue
					goal=float(agreement.target)
				var wanted:=goal-float(dst.get(key,0))-float(inbound.get(key,0))
				if not once.is_empty() and key==once.key:wanted=minf(wanted,float(once.get("quantity",wanted)))
				var surplus:=float(src.get(key,0))-float(reserve.get(key,0))-float(reserved.get("%d/%s"%[from.id,key],0))
				if key=="fuel":surplus-=float(fast.get("flightFuel",0.))
				var occupying := float(inbound.get(key,0))
				if key in Economy.DATA.data.food_keys:occupying=Economy.food_storage_total(inbound)
				var nutrition:=float(Economy.DATA.data.food_nutrition.get(key,0))
				if nutrition>0.:surplus=minf(surplus,meals/nutrition)
				var free:=Economy.storage_limit_for_counts(limits[destination.id],key)-storage_used(dst,key)-occupying
				for other in goods:
					if other==key or (key in Economy.DATA.data.food_keys and other in Economy.DATA.data.food_keys):free-=float(goods[other])
				var unit_price:=unit_quote(key,float(dst.get(key,0))+float(inbound.get(key,0)),float(need.get(key,0)),surplus,float(reserve.get(key,0)),destination,from)
				var quantity:=floori(minf(minf(wanted,surplus),minf(room,minf(budget/unit_price,free))))
				var finish_rail:bool=not rail.is_empty() and from.id==rail.peer and once.is_empty() and float(rail.target.get(key,0))>float(dst.get(key,0))+float(inbound.get(key,0))+.0001
				if (not agreement.is_empty() or finish_rail) and wanted>.0001 and quantity==0 and surplus>=1 and room>=1 and free>=1 and budget>=unit_price:quantity=1
				if quantity<1:continue
				goods[key]=quantity;room-=quantity;budget-=quantity*unit_price
				meals-=quantity*nutrition
				prices[key]=unit_price;cost+=quantity*unit_price
			if goods.is_empty():continue
			var purpose:=""
			if sending_aid:purpose="relief" if famine>0. else "depot"
			elif not material.is_empty() and from.team==destination.team and goods.has(material):purpose=material
			var legs:Variant=null
			if fast.is_empty():
				legs=merchant_route(state,from,destination,int(destination.team),find_path,cells,distances,"visitor",Ports.load_size({"goods":goods}),threats)
				if legs==null:continue
			elif fast.mode=="air":
				# A quote costs nothing. Commit the flight and goods together.
				src.fuel-=fast.flightFuel
			if from.team!=destination.team:dst.gold=float(dst.get("gold",0))-cost;src.gold=float(src.get("gold",0))+cost
			for key in goods:
				src[key]=float(src.get(key,0))-float(goods[key])
				Taxes.record(state,from,int(destination.id),key,goods[key],false)
				if from.team!=destination.team:
					Taxes.sale(state,state.nextShipment,from,destination,key,goods[key],prices[key])
			if not once.is_empty() and once.source==from.id and goods.has(once.key):
				var outstanding:=float(once.get("quantity",0))-float(goods[once.key])
				if outstanding>.0001:once.quantity=outstanding
				else:destination.erase("preferredImport")
			if not fast.is_empty():
				fast.merge({"id":state.nextShipment,"from":from.id,"to":destination.id,"team":from.team,"c":from.c,"r":from.r,"goods":goods,"startedAt":state.time,"wagon":false,"roadCrew":false})
				mark_supply(fast,purpose)
				state.nextShipment=int(state.nextShipment)+1
				state.shipments.append(fast)
				count+=1
				dispatched=true
				break
			var cargo={"id":state.nextShipment,"merchantV87":true,"homeCity":destination.id,"team":destination.team,"from":from.id,"to":destination.id,"c":from.c,"r":from.r,"goods":goods,"unitPrices":prices,"purchaseGold":cost if from.team!=destination.team else 0.0,"legs":legs,"leg":0,"path":legs[0].path.duplicate(true),"mode":legs[0].mode,"rangeLeft":SEA_RANGE if legs[0].mode=="sea" else ROAD_RANGE,"startedAt":state.time,"travelClock":0,"fees":[],"status":"On the way"}
			var steps:=0
			for leg: Dictionary in legs:steps+=leg.path.size()
			cargo.purse=minf(floorf(Taxes.funds(destination)),2.0*(legs.size()-1+floori(float(steps)/ROAD_SHIFT))) if steps>=ROAD_SHIFT or legs.size()>1 else 0.0
			if cargo.purse>0:dst.gold-=cargo.purse
			cargo.shiftSteps=0
			mark_supply(cargo,purpose)
			if ordinary_busy:cargo.merchantHouseExport=true
			state.nextShipment=int(state.nextShipment)+1;pay_visit(state,cargo,from);state.shipments.append(cargo);count+=1
			dispatched=true
			break
		# A blocked emergency route must not suspend unrelated private freight.
		if (relief>0. or not material.is_empty()) and not dispatched and family_shipment(state,destination,towns,find_path,cells,distances,reserved,threats):count+=1
	return count

static func advance(state: Dictionary,cargo: Dictionary,dt: float,can_traverse: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array()) -> void:
	Health.depart(state,cargo)
	var index:=int(cargo.leg);var legs: Array=cargo.legs
	var leg: Dictionary=legs[index] if index>=0 and index<legs.size() else {}
	var city: Dictionary={}
	if not leg.is_empty():
		for candidate in state.cities:
			if candidate.id==leg.stop.cityId:city=candidate;break
	if city.is_empty() and cargo.has("exchangeCity") and not leg.is_empty():city=Exchange.endpoint(state,int(leg.stop.cityId),int(cargo.team))
	if leg.is_empty() or city.is_empty() or not Diplomacy.merchant_access(state,int(cargo.team),city) or city.get("tradeDisabled",false) or Diplomacy.at_war(state,int(cargo.team),int(city.team)):
		cargo.status="Waiting: no permission to stop";cargo.blocked=true;return
	cargo.blocked=false
	var remaining:=maxf(0.0,dt)
	var limit:=SEA_SHIFT if cargo.mode=="sea" else ROAD_SHIFT
	if not cargo.has("shiftSteps"):
		cargo.shiftSteps=clampi((SEA_RANGE if cargo.mode=="sea" else ROAD_RANGE)-int(cargo.rangeLeft),0,limit)
	while remaining>0.0:
		var rest:=float(cargo.get("restLeft",0.0))
		if rest>0.0:
			var used:=minf(rest,remaining)
			cargo.restLeft=rest-used;remaining-=used
			if cargo.restLeft>0 or remaining<=0:return
		cargo.status="On the way"
		if cargo.path.is_empty():return
		if int(cargo.shiftSteps)>=limit:
			begin_rest(state,cargo,rest_city(state,cargo));continue
		var next: Dictionary=cargo.path[0]
		if city.get("besieged",false) or preload("res://scripts/frontier_control.gd").blocked(state,int(cargo.team),next):
			cargo.status="Trade route blockaded"
			cargo.blocked=true
			return
		if int(next.c)==int(cargo.c) and int(next.r)==int(cargo.r):
			cargo.path.pop_front();continue
		var length:=1.5 if cargo.mode=="sea" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(next.c),int(next.r)),3.0,Roads.freight_boost(state,cargo,next,float(state.time),int(cargo.team)))
		Movement.rescale_travel(cargo,length)
		var moving:=minf(remaining,maxf(0.0,length-float(cargo.travelClock)))
		remaining-=moving;cargo.travelClock+=moving
		if float(cargo.travelClock)<length:return
		var valid: bool=false
		if cargo.mode=="sea" and not cells.is_empty():
			var at:=Vector2i(int(next.c),int(next.r))
			if at.x>=0 and at.x<Grid.COLS and at.y>=0 and at.y<Grid.ROWS and at.y*Grid.COLS+at.x<cells.size():
				var cell: Dictionary=cells[at.y*Grid.COLS+at.x]
				valid=(cell.land and int(next.c)==int(leg.stop.c) and int(next.r)==int(leg.stop.r)) or Naval.sea_allowed(cells,distances,state.research[int(cargo.team)].known,at,true)
		else:valid=bool(can_traverse.call(cargo.team,next))
		if not valid or int(cargo.rangeLeft)<=0:
			cargo.blocked=true;cargo.status="Waiting: the route is closed";return
		cargo.travelClock=float(cargo.travelClock)-length
		# A transfer from a district pier to its own town is still one visit.
		if int(cargo.get("lastDutyCity",-1))>=0 and int(leg.stop.cityId)!=int(cargo.lastDutyCity):
			for previous:Dictionary in state.cities:
				if previous.id==cargo.lastDutyCity and (int(next.c)!=int(previous.c) or int(next.r)!=int(previous.r)):
					cargo.erase("lastDutyCity")
					break
		var from: Dictionary={"c":cargo.c,"r":cargo.r}
		var step: Dictionary=cargo.path.pop_front();cargo.c=step.c;cargo.r=step.r
		if cargo.mode=="road":
			Roads.record_step(state,from,cargo,"caravan",float(state.time))
			preload("res://scripts/road_patrols.gd").passage(state,cargo,from)
		cargo.rangeLeft=int(cargo.rangeLeft)-1
		cargo.shiftSteps=int(cargo.shiftSteps)+1
		if not cargo.path.is_empty() and int(cargo.shiftSteps)>=ceili(limit*.5):
			var town:=rest_city(state,cargo)
			if not town.is_empty() or int(cargo.shiftSteps)>=limit:begin_rest(state,cargo,town)

static func can_store_shipment(city:Dictionary,cargo:Dictionary)->bool:
	var stock:=city_stock(city)
	var counts:=Economy.storage_counts(buildings(city))
	for key:String in cargo.goods:
		if cargo.goods[key]>0. and storage_used(stock,key)<Economy.storage_limit_for_counts(counts,key)-.000001:
			return true
	return cargo.goods.is_empty()

static func receive(state: Dictionary,cargo: Dictionary) -> void:
	if not state.shipments.has(cargo) or cargo.get("blocked",false) or float(cargo.get("restLeft",0))>0 or not cargo.path.is_empty():return
	var index:=int(cargo.leg);var legs: Array=cargo.legs
	if index<0 or index>=legs.size():return
	var leg: Dictionary=legs[index];var city: Dictionary={}
	for candidate in state.cities:
		if candidate.id==leg.stop.cityId:city=candidate;break
	if city.is_empty() and cargo.has("exchangeCity"):city=Exchange.endpoint(state,int(leg.stop.cityId),int(cargo.team))
	if city.is_empty() or not Diplomacy.merchant_access(state,int(cargo.team),city):return
	var counted_transfer:=false
	var unloading:bool=leg.mode=="sea" and leg.stop.get("port",false)
	var dock:Dictionary={}
	var allowance:=INF
	if unloading:
		dock=Ports.assign_berth(state,city,leg.stop,cargo)
		# Sea routes end with a zero-length hand-off to the parent town.
		# Ordinary deliveries go straight into stock in individual loads.
		var final:bool=int(city.id)==int(cargo.to) and (index+1==legs.size() or (index+2==legs.size() and legs[index+1].path.is_empty()))
		var direct:=final and not (cargo.has("exchangeCity") or cargo.has("privateFamily") or cargo.has("traderId"))
		if direct and not dock.is_empty() and not can_store_shipment(city,cargo):
			Ports.defer_unloading(cargo,dock,"storage")
			cargo.holdingFor=Ports.port_key(leg.stop)
			return
		allowance=Ports.allowance(state,cargo,leg.stop,dock)
		if allowance<=0.:return
		if final and not dock.get("harborOffice",false):cargo.lastDutyCity=city.id
		if not direct:
			var size:=Ports.load_size(cargo)
			Ports.record_landing(dock,cargo,minf(allowance,size-float(cargo.get("transferred",0))))
			cargo.transferred=float(cargo.get("transferred",0))+allowance
			if cargo.transferred<size:return
			Ports.release(cargo,dock)
			counted_transfer=true
		if final:index=legs.size()-1
		elif dock.get("harborOffice",false):pay_visit(state,cargo,city)
	if index+1<legs.size():
		if not leg.stop.get("port",false) and not leg.path.is_empty() and not Roads.rest_stop(city,cargo):
			pay_visit(state,cargo,city)
		# A port and its parent town can share the same tile. Changing mode at
		# the same stop never creates a second night's lodging.
		if int(cargo.get("shiftSteps",1))>0 and not legs[index+1].path.is_empty():begin_rest(state,cargo,city)
		cargo.leg=index+1;var next: Dictionary=legs[cargo.leg]
		cargo.path=next.path.duplicate(true);cargo.mode=next.mode;cargo.rangeLeft=SEA_RANGE if next.mode=="sea" else ROAD_RANGE;cargo.travelClock=0;cargo.visitPaid=false;return
	Health.arrive(state,cargo,city)
	if cargo.has("traderId"):
		FreeTrade.arrive(WorldMerchants,state,cargo,city)
		return
	if cargo.has("exchangeCity"):
		Exchange.arrive(WorldMerchants,state,cargo,city)
		return
	if int(city.team)!=int(cargo.team):cargo.status="Waiting: the destination town changed owner";return
	if not cargo.get("visitPaid",false):pay_visit(state,cargo,city);cargo.visitPaid=true
	if cargo.has("privateFamily"):
		var wallet:Dictionary=city.get("familyAccounts",{}).get(str(cargo.privateFamily),{})
		if not wallet.is_empty():
			wallet.erase("materialInTransit")
			if not wallet.has("privateMaterials"):wallet.privateMaterials={}
			for good:String in cargo.goods:wallet.privateMaterials[good]=float(wallet.privateMaterials.get(good,0))+float(cargo.goods[good])
			wallet.gold+=float(cargo.get("purse",0))
			state.shipments.erase(cargo)
			return
	var stock:=city_stock(city)
	if float(cargo.get("purse",0))>0:
		stock.gold=float(stock.get("gold",0))+float(cargo.purse);cargo.purse=0.0
	for key in cargo.goods.keys():
		# Visit duties and provisions can consume the last item before unloading.
		if float(cargo.goods[key])<=0.0000001:
			cargo.goods.erase(key)
			continue
		var amount:=minf(allowance,minf(float(cargo.goods[key]),maxf(0,Economy.storage_limit(buildings(city),key)-storage_used(stock,key))))
		allowance-=amount
		if amount<=0.:continue
		if unloading and not counted_transfer:Ports.record_landing(dock,cargo,amount)
		stock[key]=float(stock.get(key,0))+amount;cargo.goods[key]=float(cargo.goods[key])-amount
		Production.record_delivery(city.economy.realms[city.team],float(state.time),key,amount)
		if amount>0.:
			Taxes.record(state,city,int(cargo.from),key,amount,true,cargo)
			city.lastTradeDelivery={"key":key,"amount":amount,"from":cargo.from,"at":state.time}
			if cargo.has("domesticSupply"):
				if not cargo.get("deliveryCounted",false):
					cargo.deliveryCounted=true
					city.domesticArrivals=int(city.get("domesticArrivals",0))+1
				city.lastDomesticDelivery=city.lastTradeDelivery
			if cargo.get("relief",false):
				var delivered:=amount*float(Economy.DATA.data.food_nutrition.get(key,0))
				city.reliefMeals=float(city.get("reliefMeals",0))+delivered
				if not cargo.get("reliefNoted",false):
					cargo.reliefNoted=true
					preload("res://scripts/campaign_supply.gd").record(city,state.time,TranslationServer.translate("Emergency food has arrived from another town."))
		if float(cargo.goods[key])<=0.0000001:cargo.goods.erase(key)
	if unloading and not cargo.goods.is_empty():
		if allowance>.00001:
			Ports.defer_unloading(cargo,dock,"storage")
			cargo.holdingFor=Ports.port_key(leg.stop)
		return
	if unloading:Ports.release(cargo,dock)
	if cargo.goods.is_empty():state.shipments.erase(cargo)
	else:cargo.status="Waiting for free storage"

# Includes public markets that have no resident merchant family.
static func review_trade(state:Dictionary,city:Dictionary,sites:Array)->void:
	if int(city.team)==0 or int(state.ages[city.team])<1:return
	var stock:=city_stock(city)
	if float(state.time)>=float(city.get("nextTollReview",0)):
		var flow:=0.
		var period:=floori(float(state.time)/120.)
		for row:Dictionary in city.get("tradeHistory",[]):
			if period-int(row.slot)<7:flow+=float(row.amount)
		Taxes.review(city,flow,float(stock.get("gold",0)))
		city.nextTollReview=float(state.time)+900.
	if city.economy.realms[city.team].pop<14 or float(stock.get("wood",0))<45.:return
	for site:Dictionary in sites:
		if site.type=="dock" and not site.get("harborOffice",false) and Ports.upgrade(city,site):return

static func tick(state: Dictionary,dt: float,find_path: Callable,can_traverse: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array(),after_trade: Callable=Callable(),before_receive: Callable=Callable(),receive_other: Callable=Callable(),freight_router:=Callable()) -> void:
	if not state.has("shipments"):state.shipments=[]
	state.tradeClock=float(state.get("tradeClock",0))+dt
	if state.tradeClock>=15:
		state.tradeClock=fmod(float(state.tradeClock),15.0)
		Prices.review(state)
		Exchange.tick(WorldMerchants,state,find_path,cells,distances)
		FreeTrade.plan(WorldMerchants,state,find_path,cells,distances)
		var express:Callable=freight_router.call(state,can_traverse) if freight_router.is_valid() else Callable()
		plan(state,find_path,cells,distances,express)
		if after_trade.is_valid():after_trade.call()
	for cargo in state.shipments:
		if cargo.get("merchantV87",false):
			if cargo.get("blocked",false) and cargo.mode=="road" and float(state.time)>=float(cargo.get("rerouteAfter",0)):
				cargo.rerouteAfter=float(state.time)+60.
				var destination:=Exchange.endpoint(state,int(cargo.to),int(cargo.team))
				var refused:bool=destination.is_empty() or destination.get("tradeDisabled",false) or not Diplomacy.merchant_access(state,int(cargo.team),destination)
				var going_home:bool=refused and cargo.has("exchangeCity") and not cargo.get("returning",false)
				if going_home:destination=Exchange.endpoint(state,int(cargo.exchangeCity),int(cargo.team))
				if not destination.is_empty() and not destination.get("tradeDisabled",false) and Diplomacy.merchant_access(state,int(cargo.team),destination):
					var here:Dictionary={"id":-2000000-int(cargo.id),"c":cargo.c,"r":cargo.r,"team":cargo.team,"temporaryStop":true}
					var detour:Variant=merchant_route(state,here,destination,int(cargo.team),find_path,cells,distances,"independent" if cargo.has("traderId") else "visitor",Ports.load_size(cargo))
					if detour!=null and not detour.is_empty():
						if going_home:
							cargo.to=destination.id;cargo.returning=true;cargo.status="Heading home"
						cargo.legs=detour;cargo.leg=0;cargo.mode=detour[0].mode;cargo.path=detour[0].path.duplicate(true);cargo.travelClock=0.
						if int(cargo.rangeLeft)<detour[0].path.size():
							begin_rest(state,cargo,rest_city(state,cargo))
							cargo.rangeLeft=ROAD_RANGE
						if not cargo.get("returning",false) and cargo.has("returnRoute"):
							# The booked return itinerary still starts at the trading partner.
							cargo.status="Found a new route"
			advance(state,cargo,dt,can_traverse,cells,distances)
	if before_receive.is_valid():before_receive.call()
	state.merchantReceiveClock=float(state.get("merchantReceiveClock",0))+dt
	if state.merchantReceiveClock>=3:
		state.merchantReceiveClock=fmod(float(state.merchantReceiveClock),3.0)
		for cargo in state.shipments.duplicate():
			if cargo.get("merchantV87",false):receive(state,cargo)
			elif receive_other.is_valid():receive_other.call(cargo)
