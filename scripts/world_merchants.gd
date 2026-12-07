class_name WorldMerchants
extends RefCounted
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
const ROAD_RANGE:=32
const SEA_RANGE:=72
const ROAD_SHIFT:=8
const SEA_SHIFT:=18
const CAMP_TIME:=360.0
const TOWN_REST:=300.0
const INN_REST:=240.0

# Sea planning must also run when the town's only port is in a district.
# Wholesale values in gold per unit. Common local provisions form the base;
# worked materials and scarce finished wares carry more value in the same cart.
const UNIT_VALUE:={"plank":1.5,"flour":1.25,"bread":1.5,"pottery":2.,"cutstone":2.,"cloth":2.,"cheese":2.,"raw_hide":1.5,"tanned_hide":2.,"wool_cloth":2.5,"copper":2.,"tin":2.,"iron":2.5,"bronze":3.,"steel":3.,"weapons":4.,"carts":4.,"spices":3.,"silk":3.,"silkcloth":4.,"gems":5.,"jewelry":6.,"perfume":5.,"machines":5.,"vehicles":8.,"electronics":6.}

static func load_value(goods:Dictionary)->float:
	var value:=0.
	for key in goods:value+=float(goods[key])*float(UNIT_VALUE.get(key,1.))
	return value

static func has_sea_activity(state: Dictionary) -> bool:
	for city in state.get("cities",[]):
		for building in buildings(city):
			if building.type=="harbor" and building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("disabled",false):return true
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
	return {"bread":maxf(20,pop*2.4),"water":maxf(18,pop*2),"wood":50,"stone":28,"plank":20,"grain":10,"flour":10,"ore":12,"coal":10,"iron":8,"weapons":5,"paper":8,"saltpeter":8,"gunpowder":8,"steel":12,"machines":10,"oil":12,"fuel":10,"vehicles":3,"clay":8,"pottery":5,"cutstone":5,"copper":5,"tin":4,"bronze":5,"carts":2}
static func demand(state: Dictionary,city: Dictionary) -> Dictionary:
	var need:=reserves(city)
	var age:=int(state.ages[city.team]);var pop:=float(city.economy.realms[city.team].pop)
	for key in Needs.DATA.data.goods:
		var definition: Dictionary=Needs.DATA.data.goods[key]
		if int(definition.get("age",0))>age:continue
		need[key]=maxf(4,pop*1.2) if definition.get("food",false) else maxf(2,pop*0.3) if definition.get("luxury",false) else 4
	if age>=1:need.pottery=maxf(3,pop*0.3)
	for b in buildings(city):
		if not b.get("ready",false) or b.get("disabled",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var input: Dictionary=Economy.DATA.data.buildings.get(b.type,{}).get("input",{})
		for key in input:need[key]=maxf(float(need.get(key,0)),float(input[key])*(12 if b.type in ["steelworks","engineworks","powerplant","refinery"] else 4))
	if Policy.priority(city)=="supplies":
		need.bread=maxf(float(need.bread),pop*3.6)
		need.water=maxf(float(need.water),pop*2.7)
	var requests: Array=[city.get("aiImportRequestsV128",{}),city.get("importRequests",{})]
	if int(city.team)>0 and preload("res://scripts/ai_growth_policy.gd").needs_masonry(state,city):requests.append(preload("res://scripts/ai_growth_policy.gd").MASONRY_STOCK)
	for request in requests:
		for key in request:need[key]=maxf(float(need.get(key,0)),float(request[key]))
	return need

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
static func unit_quote(key:String,held:float,target:float,surplus:float,reserve:float)->float:
	var shortage:=clampf(1.-held/maxf(1.,target),0.,1.)
	var abundance:=clampf(surplus/maxf(8.,reserve),0.,2.)
	var factor:=1.+0.40*shortage-0.16*abundance
	return snappedf(float(UNIT_VALUE.get(key,1.))*factor,0.01)

static func import_quote(state:Dictionary,buyer:Dictionary,seller:Dictionary,key:String)->float:
	var target:=float(demand(state,buyer).get(key,0))
	var reserve:=float(demand(state,seller).get(key,0))
	return unit_quote(key,float(city_stock(buyer).get(key,0)),target,float(city_stock(seller).get(key,0))-reserve,reserve)

static func request_import(state: Dictionary,city: Dictionary,source: Dictionary,key: String) -> bool:
	if city.id==source.id or city.get("tradeDisabled",false) or source.get("tradeDisabled",false):return false
	if not Diplomacy.merchant_access(state,int(city.team),source):return false
	var available := floori(float(city_stock(source).get(key,0))-float(demand(state,source).get(key,0)))
	if key=="gold" or not Economy.DATA.data.resource_names.has(key) or available<1:return false
	var stock := city_stock(city)
	var held := float(stock.get(key,0))
	var room := floori(Economy.storage_limit(buildings(city),key)-storage_used(stock,key))
	var amount := mini(12,mini(available,room))
	if city.team!=source.team:amount=mini(amount,floori(float(stock.get("gold",0))/import_quote(state,city,source,key)))
	if amount<1:return false
	city.preferredImport={"key":key,"source":source.id,"target":held+amount,"until":float(state.time)+300.}
	return true

static func active_order(state: Dictionary,city: Dictionary) -> Dictionary:
	var order: Dictionary=city.get("preferredImport",{})
	if order.is_empty() or float(state.time)>=float(order.until):return {}
	return order
static func storage_used(stock: Dictionary,key: String) -> float:
	if key not in Economy.DATA.data.food_keys:return float(stock.get(key,0))
	var total:=0.0
	for food in Economy.DATA.data.food_keys:total+=float(stock.get(food,0))
	return total
static func merchant_route(state: Dictionary,from: Dictionary,to: Dictionary,team: int,find_path: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array()) -> Variant:
	var stops: Array=[]
	for endpoint:Dictionary in [from,to]:
		if endpoint.get("villageStop",false) or endpoint.get("temporaryStop",false):
			stops.append({"id":"city:"+str(int(endpoint.id)),"cityId":endpoint.id,"team":endpoint.team,"c":endpoint.c,"r":endpoint.r,"port":false})
	for city in state.cities:
		if city.get("tradeDisabled",false) or not Diplomacy.merchant_access(state,team,city):continue
		stops.append({"id":"city:"+str(int(city.id)),"cityId":city.id,"team":city.team,"c":city.c,"r":city.r,"port":false,"tariff":float(city.get("marketToll",1.))})
		if not cells.is_empty() and distances.size()==cells.size():
			var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
			for context in contexts:
				var harbor:=false
				for b in context.economy.buildings:
					if b.type=="harbor" and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false):harbor=true;break
				if not harbor:continue
				var exit: Variant=Naval.harbor_exit(cells,distances,state.research[team].known,Vector2i(int(context.c),int(context.r)))
				if exit!=null:stops.append({"id":"port:%d:%d:%d" % [int(city.id),int(context.c),int(context.r)],"cityId":city.id,"team":city.team,"c":context.c,"r":context.r,"port":true,"exit":exit})
	var first:="city:"+str(int(from.id));var target:="city:"+str(int(to.id));var start: Dictionary={}
	for stop in stops:
		if stop.id==first:start=stop;break
	if start.is_empty():return null
	var best: Dictionary={};best[first]=0.0;var previous: Dictionary={};var queue: Array=[start]
	while not queue.is_empty():
		queue.sort_custom(func(a,b):return float(best[a.id])<float(best[b.id]))
		var current: Dictionary=queue.pop_front()
		if current.id==target:break
		for next in stops:
			if next.id==current.id:continue
			var path: Variant=null;var mode: String="road"
			if distance(current,next)<=ROAD_RANGE:
				path=find_path.call(current,next,team)
				if path!=null and path.size()>ROAD_RANGE:path=null
			if current.port and next.port and distance(current.exit,next.exit)<=SEA_RANGE and not cells.is_empty():
				var sea: Variant=Naval.sea_path(cells,distances,state.research[team].known,Vector2i(int(current.exit.c),int(current.exit.r)),Vector2i(int(next.exit.c),int(next.exit.r)))
				if sea!=null and sea.size()+2<=SEA_RANGE and (path==null or (sea.size()+2)*1.5+floori(float(sea.size()+1)/SEA_SHIFT)*CAMP_TIME<path.size()*3.+floori(float(maxi(0,path.size()-1))/ROAD_SHIFT)*CAMP_TIME):
					path=[current.exit];path.append_array(sea);path.append({"c":next.c,"r":next.r});mode="sea"
			if path==null:continue
			var cursor: Dictionary=current;var travel:=0.0
			for step in path:
				travel+=1.5 if mode=="sea" else Movement.duration(Vector2i(int(cursor.c),int(cursor.r)),Vector2i(int(step.c),int(step.r)),3.0,Roads.road_boost(state,cursor,step,float(state.time)))
				cursor=step
			var shift:=SEA_SHIFT if mode=="sea" else ROAD_SHIFT
			var camps:=floori(float(maxi(0,path.size()-1))/shift)
			var cost:=float(best[current.id])+travel+camps*CAMP_TIME+(TOWN_REST+float(next.get("tariff",1.))*35. if next.id!=target and not path.is_empty() else 0.0)
			if cost>=float(best.get(next.id,INF)):continue
			best[next.id]=cost;previous[next.id]={"from":current,"leg":{"stop":next,"mode":mode,"path":path}}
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
	var lodging:=.35 if rest and cargo.has("exchangeCity") and not cargo.has("barterGood") else 0.
	var due:=maxf(lodging,minf(3.0,value*.05))*clampf(float(city.get("marketToll",1.)),0.,3.)
	var gold:=minf(float(cargo.get("purse",0)),due) if rest or cargo.has("privateFamily") else 0.0
	if gold>0:
		cargo.purse-=gold
		stock.gold=float(stock.get("gold",0))+gold
	var share:=(due-gold)/value if value>0.0 else 0.0
	for key in cargo.goods:
		var fee:=float(cargo.goods[key])*share
		var free:=maxf(0.0,Economy.storage_limit(buildings(city),key)-storage_used(stock,key))
		fee=minf(fee,free)
		if fee<=0:continue
		cargo.goods[key]=float(cargo.goods[key])-fee
		stock[key]=float(stock.get(key,0))+fee
		paid[key]=fee
	if not cargo.has("fees"):cargo.fees=[]
	cargo.fees.append({"city":city.id,"time":state.time,"goods":paid,"gold":gold,"rest":rest})
	if rest:
		var ledger: Dictionary=city.get("caravanIncome",{"stops":0,"gold":0.0,"goods":{}})
		ledger.stops=int(ledger.stops)+1
		ledger.gold=float(ledger.gold)+gold
		for key in paid:ledger.goods[key]=float(ledger.goods.get(key,0))+float(paid[key])
		city.caravanIncome=ledger

static func rest_city(state: Dictionary,cargo: Dictionary) -> Dictionary:
	for city: Dictionary in state.cities:
		if int(city.c)!=int(cargo.c) or int(city.r)!=int(cargo.r):continue
		if not city.get("tradeDisabled",false) and Diplomacy.merchant_access(state,int(cargo.team),city):
			return city
	return {}

static func begin_rest(state: Dictionary,cargo: Dictionary,city: Dictionary) -> void:
	var duration:=CAMP_TIME
	cargo.status="Puhkab ankrus" if cargo.mode=="sea" else "Puhkab teelaagris"
	if not city.is_empty():
		duration=TOWN_REST
		for building: Dictionary in buildings(city):
			if building.type=="inn" and building.get("ready",false) and not building.get("disabled",false) and float(building.get("hp",1))>0 and float(building.get("assigned",0))>0:
				duration=INN_REST;break
		cargo.status="Puhkepeatus · "+str(city.get("name","linn"))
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
static func family_shipment(state:Dictionary,to:Dictionary,towns:Array,path:Callable,cells:Array,distances:PackedInt32Array,reserved:Dictionary)->bool:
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
			var route:Variant=merchant_route(state,src,to,int(to.team),path,cells,distances)
			if route==null or route.is_empty():continue
			var steps:=0
			for leg:Dictionary in route:steps+=leg.path.size()
			var value:=quantity*unit_quote(good,0.,quantity,surplus,keep)
			var freight:=1.+steps*.12
			var purse:=ceilf((route.size()+ceilf(float(steps)/ROAD_SHIFT)+2.)*1.6)
			if float(wallet.get("gold",0))<value+freight+purse+4.:continue
			wallet.gold-=value+freight+purse;wallet.materialInTransit=true
			pile[good]-=quantity;pile.gold=float(pile.get("gold",0))+value+freight
			var cargo:Dictionary={"id":state.nextShipment,"merchantV87":true,"privateFamily":family,"team":to.team,"from":src.id,"to":to.id,"c":src.c,"r":src.r,"goods":{good:quantity},"purse":purse,"fees":[],"mode":route[0].mode,"leg":0,"legs":route,"path":route[0].path.duplicate(true),"rangeLeft":SEA_RANGE if route[0].mode=="sea" else ROAD_RANGE,"startedAt":state.time,"travelClock":0.,"shiftSteps":0,"status":"Pere materjalitellimus"}
			pay_visit(state,cargo,src)
			state.nextShipment+=1;state.shipments.append(cargo)
			return true
	return false

static func plan(state: Dictionary,find_path: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array()) -> int:
	if not state.has("shipments"):state.shipments=[]
	if not state.has("nextShipment"):state.nextShipment=0
	var towns: Array=[];var count:=0
	var shop_slots := {}
	var reserved:Dictionary={}
	for cargo:Dictionary in state.shipments:
		if cargo.has("exchangeCity") and cargo.has("key") and not cargo.get("sell",false) and not cargo.get("returning",false):
			var slot:="%d/%s"%[cargo.to,cargo.key];reserved[slot]=float(reserved.get(slot,0))+float(cargo.qty)
	for city in state.cities:
		if not city.get("tradeDisabled",false):towns.append(city)
	for destination in towns:
		var arriving:=0
		for cargo in state.shipments:
			if cargo.to==destination.id and (not cargo.has("exchangeCity") or (cargo.get("sell",false) and not cargo.get("returning",false))):arriving+=1
		if arriving>=2:continue
		if family_shipment(state,destination,towns,find_path,cells,distances,reserved):count+=1;continue
		var dst:=city_stock(destination);var need:=demand(state,destination);var inbound: Dictionary={}
		for cargo in state.shipments:
			if cargo.has("privateFamily") or cargo.to!=destination.id or (cargo.has("exchangeCity") and (cargo.get("returning",false) or not cargo.get("sell",false))):continue
			for key in cargo.goods:inbound[key]=float(inbound.get(key,0))+float(cargo.goods[key])
		var order := active_order(state,destination)
		if not order.is_empty():
			var requested := str(order.key)
			if float(dst.get(requested,0))+float(inbound.get(requested,0))>=float(order.target):
				destination.erase("preferredImport")
				order={}
		var ranked: Array=[];var index:=0
		for key in need:
			if float(need[key])<=0.:continue
			ranked.append({"key":key,"order":index,"ratio":(float(dst.get(key,0))+float(inbound.get(key,0)))/float(need[key])})
			index+=1
		ranked.sort_custom(func(a,b):return int(a.order)<int(b.order) if float(a.ratio)==float(b.ratio) else float(a.ratio)<float(b.ratio))
		var sources: Array=[];index=0
		for town in towns:
			var preferred: bool = not order.is_empty() and town.id==order.source
			sources.append({"city":town,"order":index,"dist":-1 if preferred else distance(town,destination)})
			index+=1
		sources.sort_custom(func(a,b):return int(a.order)<int(b.order) if a.dist==b.dist else int(a.dist)<int(b.dist))
		for entry in sources:
			var from: Dictionary=entry.city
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
			var src:=city_stock(from);var reserve:=demand(state,from);var goods: Dictionary={};var room:=40.0
			var prices:Dictionary={}
			var cost:=0.0
			var budget:=INF if from.team==destination.team else float(dst.get("gold",0))
			var requests := ranked
			if not order.is_empty() and from.id==order.source:
				requests=[{"key":order.key}]
				requests.append_array(ranked.filter(func(row):return row.key!=order.key))
			for rank in requests:
				var key: String=rank.key
				var goal:=float(need.get(key,0))
				if not order.is_empty() and from.id==order.source and key==order.key:goal=maxf(goal,float(order.target))
				var wanted:=goal-float(dst.get(key,0))-float(inbound.get(key,0))
				var surplus:=float(src.get(key,0))-float(reserve.get(key,0))-float(reserved.get("%d/%s"%[from.id,key],0))
				var occupying := float(inbound.get(key,0))
				if key in Economy.DATA.data.food_keys:occupying=Economy.food_storage_total(inbound)
				var free:=Economy.storage_limit(buildings(destination),key)-storage_used(dst,key)-occupying
				for other in goods:
					if other==key or (key in Economy.DATA.data.food_keys and other in Economy.DATA.data.food_keys):free-=float(goods[other])
				var unit_price:=unit_quote(key,float(dst.get(key,0))+float(inbound.get(key,0)),float(need.get(key,0)),surplus,float(reserve.get(key,0)))
				var quantity:=floori(minf(minf(wanted,surplus),minf(room,minf(budget/unit_price,free))))
				if quantity<1:continue
				goods[key]=quantity;room-=quantity;budget-=quantity*unit_price
				prices[key]=unit_price;cost+=quantity*unit_price
			if goods.is_empty():continue
			var legs: Variant=merchant_route(state,from,destination,int(destination.team),find_path,cells,distances)
			if legs==null:continue
			if from.team!=destination.team:dst.gold=float(dst.get("gold",0))-cost;src.gold=float(src.get("gold",0))+cost
			for key in goods:src[key]=float(src.get(key,0))-float(goods[key])
			var cargo={"id":state.nextShipment,"merchantV87":true,"team":destination.team,"from":from.id,"to":destination.id,"c":from.c,"r":from.r,"goods":goods,"unitPrices":prices,"purchaseGold":cost if from.team!=destination.team else 0.0,"legs":legs,"leg":0,"path":legs[0].path.duplicate(true),"mode":legs[0].mode,"rangeLeft":SEA_RANGE if legs[0].mode=="sea" else ROAD_RANGE,"startedAt":state.time,"travelClock":0,"fees":[],"status":"Teel"}
			var steps:=0
			for leg: Dictionary in legs:steps+=leg.path.size()
			cargo.purse=minf(floorf(maxf(0.0,float(dst.get("gold",0)))),2.0*(legs.size()-1+floori(float(steps)/ROAD_SHIFT))) if steps>=ROAD_SHIFT or legs.size()>1 else 0.0
			if cargo.purse>0:dst.gold-=cargo.purse
			cargo.shiftSteps=0
			if ordinary_busy:cargo.merchantHouseExport=true
			state.nextShipment=int(state.nextShipment)+1;pay_visit(state,cargo,from);state.shipments.append(cargo);count+=1;break
	return count

static func advance(state: Dictionary,cargo: Dictionary,dt: float,can_traverse: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array()) -> void:
	var index:=int(cargo.leg);var legs: Array=cargo.legs
	var leg: Dictionary=legs[index] if index>=0 and index<legs.size() else {}
	var city: Dictionary={}
	if not leg.is_empty():
		for candidate in state.cities:
			if candidate.id==leg.stop.cityId:city=candidate;break
	if city.is_empty() and cargo.has("exchangeCity") and not leg.is_empty():city=Exchange.endpoint(state,int(leg.stop.cityId),int(cargo.team))
	if leg.is_empty() or city.is_empty() or not Diplomacy.merchant_access(state,int(cargo.team),city) or city.get("tradeDisabled",false) or Diplomacy.at_war(state,int(cargo.team),int(city.team)):
		cargo.status="Ootab: peatumisluba puudub";cargo.blocked=true;return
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
		cargo.status="Teel"
		if cargo.path.is_empty():return
		if int(cargo.shiftSteps)>=limit:
			begin_rest(state,cargo,rest_city(state,cargo));continue
		var next: Dictionary=cargo.path[0]
		if int(next.c)==int(cargo.c) and int(next.r)==int(cargo.r):
			cargo.path.pop_front();continue
		var length:=1.5 if cargo.mode=="sea" else Movement.duration(Vector2i(int(cargo.c),int(cargo.r)),Vector2i(int(next.c),int(next.r)),3.0,Roads.road_boost(state,cargo,next,float(state.time)))
		Movement.rescale_travel(cargo,length)
		var moving:=minf(remaining,maxf(0.0,length-float(cargo.travelClock)))
		remaining-=moving;cargo.travelClock+=moving
		if float(cargo.travelClock)<length:return
		var valid: bool=false
		if cargo.mode=="sea" and not cells.is_empty():
			var at:=Vector2i(int(next.c),int(next.r))
			if at.x>=0 and at.x<Grid.COLS and at.y>=0 and at.y<Grid.ROWS and at.y*Grid.COLS+at.x<cells.size():
				var cell: Dictionary=cells[at.y*Grid.COLS+at.x]
				valid=(int(next.c)==int(leg.stop.c) and int(next.r)==int(leg.stop.r)) if cell.land else Naval.sea_allowed(cells,distances,state.research[int(cargo.team)].known,at)
		else:valid=bool(can_traverse.call(cargo.team,next))
		if not valid or int(cargo.rangeLeft)<=0:
			cargo.blocked=true;cargo.status="Ootab: teekond suletud";return
		cargo.travelClock=float(cargo.travelClock)-length
		var from: Dictionary={"c":cargo.c,"r":cargo.r}
		var step: Dictionary=cargo.path.pop_front();cargo.c=step.c;cargo.r=step.r
		if cargo.mode=="road":Roads.record_step(state,from,cargo,"caravan",float(state.time))
		cargo.rangeLeft=int(cargo.rangeLeft)-1
		cargo.shiftSteps=int(cargo.shiftSteps)+1
		if not cargo.path.is_empty() and int(cargo.shiftSteps)>=ceili(limit*.5):
			var town:=rest_city(state,cargo)
			if not town.is_empty() or int(cargo.shiftSteps)>=limit:begin_rest(state,cargo,town)

static func receive(state: Dictionary,cargo: Dictionary) -> void:
	if not state.shipments.has(cargo) or cargo.get("blocked",false) or float(cargo.get("restLeft",0))>0 or not cargo.path.is_empty():return
	var index:=int(cargo.leg);var legs: Array=cargo.legs
	if index<0 or index>=legs.size():return
	var leg: Dictionary=legs[index];var city: Dictionary={}
	for candidate in state.cities:
		if candidate.id==leg.stop.cityId:city=candidate;break
	if city.is_empty() and cargo.has("exchangeCity"):city=Exchange.endpoint(state,int(leg.stop.cityId),int(cargo.team))
	if city.is_empty() or not Diplomacy.merchant_access(state,int(cargo.team),city):return
	if index+1<legs.size():
		# A port and its parent town can share the same tile. Changing mode at
		# the same stop never creates a second night's lodging.
		if int(cargo.get("shiftSteps",1))>0:begin_rest(state,cargo,city)
		cargo.leg=index+1;var next: Dictionary=legs[cargo.leg]
		cargo.path=next.path.duplicate(true);cargo.mode=next.mode;cargo.rangeLeft=SEA_RANGE if next.mode=="sea" else ROAD_RANGE;cargo.travelClock=0;cargo.visitPaid=false;return
	if cargo.has("exchangeCity"):
		Exchange.arrive(WorldMerchants,state,cargo,city)
		return
	if int(city.team)!=int(cargo.team):cargo.status="Ootab: sihtlinna omanik muutus";return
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
		var amount:=minf(float(cargo.goods[key]),maxf(0,Economy.storage_limit(buildings(city),key)-storage_used(stock,key)))
		stock[key]=float(stock.get(key,0))+amount;cargo.goods[key]=float(cargo.goods[key])-amount
		Production.record_delivery(city.economy.realms[city.team],float(state.time),key,amount)
		if amount>0.:
			city.lastTradeDelivery={"key":key,"amount":amount,"from":cargo.from,"at":state.time}
		if float(cargo.goods[key])<=0.0000001:cargo.goods.erase(key)
	if cargo.goods.is_empty():state.shipments.erase(cargo)
	else:cargo.status="Ootab vaba laoruumi"

static func tick(state: Dictionary,dt: float,find_path: Callable,can_traverse: Callable,cells: Array=[],distances: PackedInt32Array=PackedInt32Array(),after_trade: Callable=Callable(),before_receive: Callable=Callable(),receive_other: Callable=Callable()) -> void:
	if not state.has("shipments"):state.shipments=[]
	state.tradeClock=float(state.get("tradeClock",0))+dt
	if state.tradeClock>=15:
		state.tradeClock=fmod(float(state.tradeClock),15.0)
		Exchange.tick(WorldMerchants,state,find_path,cells,distances)
		plan(state,find_path,cells,distances)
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
					var detour:Variant=merchant_route(state,here,destination,int(cargo.team),find_path,cells,distances)
					if detour!=null and not detour.is_empty():
						if going_home:
							cargo.to=destination.id;cargo.returning=true;cargo.status="Pöördub koju"
						cargo.legs=detour;cargo.leg=0;cargo.mode=detour[0].mode;cargo.path=detour[0].path.duplicate(true);cargo.travelClock=0.
						if int(cargo.rangeLeft)<detour[0].path.size():
							begin_rest(state,cargo,rest_city(state,cargo))
							cargo.rangeLeft=ROAD_RANGE
						if not cargo.get("returning",false) and cargo.has("returnRoute"):
							# The booked return itinerary still starts at the trading partner.
							cargo.status="Leidis uue tee"
			advance(state,cargo,dt,can_traverse,cells,distances)
	if before_receive.is_valid():before_receive.call()
	state.merchantReceiveClock=float(state.get("merchantReceiveClock",0))+dt
	if state.merchantReceiveClock>=3:
		state.merchantReceiveClock=fmod(float(state.merchantReceiveClock),3.0)
		for cargo in state.shipments.duplicate():
			if cargo.get("merchantV87",false):receive(state,cargo)
			elif receive_other.is_valid():receive_other.call(cargo)
