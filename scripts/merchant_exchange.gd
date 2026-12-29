extends RefCounted
const ResearchEffects=preload("res://scripts/research_effects.gd")
## A trading family owns its stock, outstanding advances and the cargo in transit.
## WorldMerchants supplies the same movement, rest, access and sea rules as public freight.
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Relations=preload("res://scripts/diplomacy_rules.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Taxes=preload("res://scripts/trade_policy.gd")
const MERCHANDISE:=["grapes","wine","milk","mead","honey","olives","olive_oil","pepper","ginger","cinnamon","cloves","tea","cotton","cotton_cloth","sugar","amber","silkcloth","tanned_hide","cocoa","chocolate","cacao_drink","nuts","bananas","dates","grain","fish","wood","stone","plank","flour","bread","clay","pottery","copper","tin","bronze","ore","coal","iron","weapons","cloth","wool_cloth","cheese","gems","jewelry","spices","carts",
	"silk","cane","dyes","coffee","perfume","rubber","electronics","spiced_wine","fine_garments",
	"paper","saltpeter","gunpowder","steel","machines","oil","fuel","vehicles"]
const EXCHANGE_SITES:=["market","trading_post","merchant_house","trade_yard"]
const VILLAGE_BASE:=Discoveries.VILLAGE_BASE

static func village_id(site:Dictionary)->int:
	return Discoveries.village_id(site)

static func village_node(site:Dictionary,team:int)->Dictionary:
	if not site.has("villageEconomy") or site.get("destroyedV276",false):return {}
	var owner:int=team if site.get("claimedBy")==null else int(site.claimedBy)
	return {"id":village_id(site),"name":site.get("name","Trading village"),"team":owner,"c":site.c,"r":site.r,"villageStop":true,"village":site}

static func endpoint(state:Dictionary,id:int,team:int)->Dictionary:
	if id<=-VILLAGE_BASE:
		for site:Dictionary in state.get("landmarks",[]):
			if site.get("kind")=="village" and village_id(site)==id:return village_node(site,team)
	else:
		for city:Dictionary in state.cities:
			if int(city.id)==id:return city
	return {}

static func stock(w:Variant,city:Dictionary)->Dictionary:
	return city.village.villageEconomy.stock if city.get("villageStop",false) else w.city_stock(city)

static func need(w:Variant,state:Dictionary,city:Dictionary)->Dictionary:
	if not city.get("villageStop",false):return w.demand(state,city)
	var economy:Dictionary=city.village.villageEconomy
	var result:Dictionary={"bread":36.,"grain":8.,"fish":8.,"wood":8.,"stone":6.}
	for key in Discoveries.VILLAGE_PROFILES[economy.profile].uses:
		result[key]=float(Discoveries.VILLAGE_PROFILES[economy.profile].uses[key])*4.
	if int(economy.get("stage",0))>=2 and int(state.ages[city.team])>=5 and Discoveries.industrial_fair(city.village,Discoveries.village_age(state,city.village)):
		result.merge(Discoveries.FAIR_CAP)
	return result

# A retail village must still afford staples. The same limit is applied
# to the merchant's local bid, the trip quote and the cash on arrival.
static func fair_order(city:Dictionary,stockpile:Dictionary,key:String,qty:float,price:float)->float:
	if not city.get("villageStop",false) or key not in Discoveries.FAIR_CAP:return qty
	var cash:=maxf(0.,float(stockpile.get("gold",0.))-16.)
	return floorf(minf(qty,cash/price))

static func distribute_sale(w:Variant,city:Dictionary,key:String,gross:float)->void:
	if city.get("villageStop",false) or gross<=0.:return
	for b:Dictionary in w.buildings(city):
		if not b.get("ready",false) or b.get("disabled",false) or not b.has("ownerFamily"):continue
		if str(Economy.DATA.data.buildings.get(b.type,{}).get("out",""))!=key:continue
		var account:Dictionary=city.get("familyAccounts",{}).get(str(b.ownerFamily),{})
		if account.is_empty():continue
		var earnings:=gross*.25
		w.city_stock(city).gold-=earnings;account.gold+=earnings
		break

static func free_space(w:Variant,city:Dictionary,key:String)->float:
	if city.get("villageStop",false):return maxf(0.,120.-float(stock(w,city).get(key,0)))
	return maxf(0.,Economy.storage_limit(w.buildings(city),key)-w.storage_used(stock(w,city),key))

static func local_price(_w:Variant,key:String,held:float,target:float,city:Dictionary={})->float:
	return preload("res://scripts/market_prices.gd").quote(key,held,target,city)

static func report(hub:Dictionary,service:String,amount:float)->void:
	var ledger:Dictionary=hub.exchange.ledger
	ledger[service]=float(ledger.get(service,0))+amount

static func owner(hub:Dictionary)->Dictionary:
	return hub.get("familyAccounts",{}).get(str(hub.exchange.family),{})

static func establish(w:Variant,hub:Dictionary,age:int,known:Array=[])->bool:
	var merchant:Dictionary={}
	var capacity:=0.
	for b:Dictionary in w.buildings(hub):
		if not b.get("ready",false) or b.get("disabled",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		if b.type=="warehouse":capacity+=24.*float(b.get("fixtureOutput",1.))
		if b.type=="trade_yard" and float(b.get("assigned",0))>=.25:capacity+=48.*float(b.get("fixtureOutput",1.))
		if b.type=="merchant_house":capacity+=24.*float(b.get("fixtureOutput",1.))
		if b.type in EXCHANGE_SITES and b.has("ownerFamily") and float(b.get("assigned",0))>=.25:
			if merchant.is_empty() or b.type=="merchant_house":merchant=b
	if age==0:return true
	if merchant.is_empty():return false
	if hub.has("exchange"):
		var former:=str(hub.exchange.family)
		var people:Array=hub.get("residentLife",{}).get("people",[])
		var estate:=owner(hub)
		var departed:=not people.is_empty() and not people.any(func(p):return str(int(p.get("familyId",p.id)))==former)
		if former!=str(merchant.ownerFamily) and (estate.is_empty() or departed):
			var heir:Dictionary=hub.get("familyAccounts",{}).get(str(merchant.ownerFamily),{})
			if not heir.is_empty():
				if not estate.is_empty():
					heir.gold+=estate.gold
					estate.gold=0.
				hub.exchange.family=str(merchant.ownerFamily)
		# A caravan may have come home after the family left. Keep the
		# books dormant until the post has an actual trading household.
		var payee:=owner(hub)
		if payee.is_empty():return false
		if hub.exchange.has("unclaimedGold"):
			payee.gold+=hub.exchange.unclaimedGold
			hub.exchange.erase("unclaimedGold")
	if not hub.has("exchange"):
		var family:=str(merchant.ownerFamily)
		var wallet:Dictionary=hub.get("familyAccounts",{}).get(family,{})
		if wallet.is_empty():return false
		var treasury:Dictionary=w.city_stock(hub)
		var advance:=minf(18.,maxf(0.,Taxes.funds(hub)-25.))
		if advance+float(wallet.gold)<4. and age>0:return false
		treasury.gold=float(treasury.get("gold",0))-advance;wallet.gold+=advance
		hub.exchange={"family":family,"debt":advance,"stock":{},"basis":{},"ledger":{}}
	hub.exchange.capacity=8.+capacity+ResearchEffects.storage(known)
	return true

static func partners(w:Variant,state:Dictionary,hub:Dictionary,age:int)->Array:
	var towns:Array=state.cities.duplicate()
	for site:Dictionary in state.get("landmarks",[]):
		if not site.has("villageEconomy") or site.get("destroyedV276",false):continue
		var known:Dictionary=state.get("explored",[])[hub.team] if int(hub.team)<state.get("explored",[]).size() else {}
		if site.get("claimedBy")==null and not known.has("%d:%d"%[int(site.c),int(site.r)]):continue
		towns.append(village_node(site,int(hub.team)))
	var result:=[]
	for city:Dictionary in towns:
		if not city.get("villageStop",false) and state.has("explored") and not Taxes.connected(state,hub,city):continue
		if int(city.id)==int(hub.id) or city.get("tradeDisabled",false) or not Relations.merchant_access(state,int(hub.team),city):continue
		var dist:int=w.distance(hub,city)
		if dist>(10 if age==0 else 60):continue
		result.append({"city":city,"distance":dist,"need":need(w,state,city),"stock":stock(w,city),"pending":w.incoming_goods(state,city)})
	result.sort_custom(func(a,b):return a.distance<b.distance)
	return result.slice(0,12)

static func warehouse_space(book:Dictionary)->float:
	var used:=0.
	for qty in book.stock.values():used+=float(qty)
	return maxf(0.,float(book.capacity)-used)

static func local_market(w:Variant,state:Dictionary,hub:Dictionary,wanted:Dictionary)->void:
	var storage:Dictionary=hub.exchange
	var household:=owner(hub)
	var local:Dictionary=w.city_stock(hub)
	var needs:Dictionary=w.demand(state,hub)
	for key:String in MERCHANDISE:
		if not Economy.Access.cargo_allowed(key,int(state.ages[hub.team])):continue
		var held:=float(local.get(key,0))
		var goal:=float(needs.get(key,0))
		var price:=local_price(w,key,held,goal,hub)
		var stored:=float(storage.stock.get(key,0))
		if stored>0. and goal>held:
			var qty:=floorf(minf(stored,minf(goal-held,minf(free_space(w,hub,key),Taxes.funds(hub)/price))))
			var unit_cost:=float(storage.basis.get(key,0))/stored
			if qty>=1. and price>unit_cost:
				var cost:=take_wares(storage,key,qty)
				var revenue:=qty*price
				var sales_tax:=revenue*Taxes.rate(hub,"resident")
				local[key]=held+qty;local.gold-=revenue;household.gold+=revenue-sales_tax
				Taxes.credit(hub,"resident",sales_tax)
				Taxes.sale(state,-1,hub,hub,key,qty,price,"merchant","public",0.,sales_tax)
				report(hub,"sales",revenue);report(hub,"margin",revenue-sales_tax-cost);report(hub,"traded",qty)
			continue
		var bid:Dictionary=wanted.get(key,{})
		if bid.is_empty() or float(bid.price)<price*1.22:continue
		var count:=floorf(minf(minf(Taxes.export_limit(hub,key),held-maxf(3.,goal)),minf(warehouse_space(storage),minf(float(bid.qty)-stored,(float(household.gold)-3.)/price))))
		if count<2.:continue
		var paid:=price*count
		local[key]-=count;local.gold+=paid;household.gold-=paid
		distribute_sale(w,hub,key,paid)
		Taxes.sale(state,-1,hub,hub,key,count,price,"public","merchant")
		if not storage.has("storedSince"):storage.storedSince={}
		if stored<1.:storage.storedSince[key]=state.time
		storage.stock[key]=stored+count;storage.basis[key]=float(storage.basis.get(key,0))+paid
		report(hub,"purchases",paid)

static func options(w:Variant,state:Dictionary,hub:Dictionary,markets:Array)->Array:
	var book:Dictionary=hub.exchange
	var offers:=[]
	var destinations:Dictionary={}
	var age:=int(state.ages[hub.team])
	for market:Dictionary in markets:
		for key:String in MERCHANDISE:
			if not Economy.Access.cargo_allowed(key,age):continue
			if age==0 and key not in ["wood","stone","grain","fish","bread","clay"]:continue
			var target:=float(market.need.get(key,0))
			var held:=float(market.stock.get(key,0))+float(market.get("pending",{}).get(key,0))
			if target-held<2.:continue
			var price:=local_price(w,key,held,target,market.city)
			var demand:=floorf(minf(fair_order(market.city,market.stock,key,target-held,price),float(market.stock.get("gold",0))/price))
			if demand<2.:continue
			if not destinations.has(key):destinations[key]=[]
			destinations[key].append({"qty":demand,"price":price,"id":market.city.id})
			var stored:=float(book.stock.get(key,0))
			if stored<1.:continue
			var qty:=floorf(minf(20.,minf(demand,stored)))
			var basis:=float(book.basis.get(key,0))/stored
			var margin:=qty*(price-basis)
			if qty>=1. and margin>0:offers.append({"sell":true,"key":key,"qty":qty,"price":price,"market":market,"margin":margin})
	var wallet:=owner(hub)
	var room:=warehouse_space(book)
	for market:Dictionary in markets:
		for key:String in destinations:
			var target:=float(market.need.get(key,0))
			var held:=float(market.stock.get(key,0))
			var price:=local_price(w,key,held,target,market.city)
			var supply:=minf(held-maxf(3.,target),minf(room,20.))
			if supply<2.:continue
			supply=minf(supply,Taxes.export_limit(market.city,key))
			var funds:=maxf(0.,float(wallet.get("gold",0))-(.55+float(market.distance)*.14))
			var landed:=price*(1.+Taxes.rate(market.city,"visitor"))
			for dest:Dictionary in destinations[key]:
				if int(dest.id)==int(market.city.id):continue
				var qty:=floorf(minf(supply,minf(funds/landed,float(dest.qty)-float(book.stock.get(key,0)))))
				var margin:=qty*(float(dest.price)-price)
				if qty>=2. and margin>0.:
					offers.append({"sell":false,"key":key,"qty":qty,"price":price,"market":market,"margin":margin})
	for offer:Dictionary in offers:
		var distance:=float(offer.market.distance)
		offer.score=(float(offer.margin)-(1.+distance*.06))/(2.+distance)
		# Prefer realizing sales over filling the store with expensive stock.
		if offer.sell:offer.score*=1.4
		if offer.score>0. and offer.market.city.get("townPolicy","")=="fair":offer.score*=1.25
	offers.sort_custom(func(a,b):return a.score>b.score)
	return offers

# One sparse map per team per dispatch. Keep it outside game state so
# roads, discoveries and truces can change between dispatches or saves.
static func mark_area(areas:Dictionary,tile:Vector2i,weight:float)->void:
	areas[tile]=maxf(weight,float(areas.get(tile,0.)))
	for offset:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		areas[tile+offset]=maxf(weight*.5,float(areas.get(tile+offset,0.)))

static func hazards(state:Dictionary,team:int)->Dictionary:
	var areas:Dictionary={}
	var seen:Dictionary=state.explored[team] if team>=0 and team<state.get("explored",[]).size() else {}
	for site:Dictionary in state.get("landmarks",[]):
		if site.get("kind")!="village" or site.get("destroyedV276",false) or not site.get("raiderV280",true) or site.get("claimedBy")!=null:continue
		if state.has("explored") and not seen.has("%d:%d"%[site.c,site.r]):continue
		if Discoveries.village_type(site)=="raiders":mark_area(areas,Vector2i(site.c,site.r),.025)
	var targets:Dictionary={}
	for raid:Dictionary in state.get("raidsV276",[]):targets[raid.to]=raid
	for city:Dictionary in state.cities:
		if int(city.team)!=team and state.has("explored") and not seen.has("%d:%d"%[city.c,city.r]):continue
		if city.get("besieged",false) or Relations.at_war(state,team,int(city.team)):
			mark_area(areas,Vector2i(city.c,city.r),.19)
		var ambush:Dictionary=city.get("lastAmbush",{})
		if int(city.team)==team and not ambush.is_empty() and float(state.time)-float(ambush.time)<900.:
			mark_area(areas,Vector2i(ambush.c,ambush.r),.15 if not ambush.has("patrol") else .05)
		if targets.has(city.id):
			var raid:Dictionary=targets[city.id]
			mark_area(areas,Vector2i(raid.get("target_c",city.c),raid.get("target_r",city.r)),.16)
	for theft:Dictionary in state.get("cartTheftsV1",{}).get("incidents",[]):
		if theft.get("cart","")=="" or int(theft.owner.team)!=team:continue
		var recency:=1.-clampf((float(state.time)-float(theft.at))/900.,0.,1.)
		if recency>0.:mark_area(areas,Vector2i(theft.c,theft.r),.14*recency)
	return areas

# This is a risk allowance in the planner, never a second tax or
# simulated loss. Actual thefts are handled by CartThefts.
static func trip_cost(w:Variant,_state:Dictionary,remote:Dictionary,legs:Array)->Dictionary:
	var time:=0.;var charge:=0.;var exposure:=0.
	for leg:Dictionary in legs:
		var n:int=leg.path.size()
		exposure+=float(leg.get("risk",0.))
		var shift:int=w.SEA_SHIFT if leg.mode=="sea" else w.ROAD_SHIFT
		time+=float(leg.get("handlingSeconds",0.))
		time+=float(leg.get("travelSeconds",n*(1.5 if leg.mode=="sea" else 75.)))+floori(float(maxi(0,n-1))/shift)*w.CAMP_TIME
		if n>0 and int(leg.stop.cityId)!=int(remote.id):time+=float(leg.stop.get("restSeconds",w.TOWN_REST))
		charge+=n*(.025 if leg.mode=="sea" else .07)
	var toll:=Taxes.rate(remote,"visitor")
	return {"time":maxf(3.,time),"wage":.25+charge,"tariff":toll,"risk":minf(.25,exposure)}

static func reverse_route(hub:Dictionary,legs:Array)->Array:
	var reversed:=[]
	for i in range(legs.size()-1,-1,-1):
		var source:Dictionary=hub if i==0 else legs[i-1].stop
		var path:Array=legs[i].path.duplicate()
		if not path.is_empty():path.pop_back();path.reverse();path.append({"c":source.c,"r":source.r})
		var stop:Dictionary={"cityId":hub.id,"c":hub.c,"r":hub.r,"port":false} if i==0 else source.duplicate(true)
		reversed.append({"stop":stop,"mode":legs[i].mode,"path":path,"risk":legs[i].get("risk",0.)})
	return reversed

static func take_wares(book:Dictionary,key:String,amount:float)->float:
	var count:=float(book.stock.get(key,0))
	var cost:=float(book.basis.get(key,0))*amount/maxf(count,.00001)
	book.stock[key]=maxf(0.,count-amount)
	book.basis[key]=maxf(0.,float(book.basis.get(key,0))-cost)
	return cost

static func send(w:Variant,state:Dictionary,hub:Dictionary,markets:Array,path:Callable,cells:Array,dist:PackedInt32Array)->void:
	var best:Dictionary={}
	var routes:Dictionary={}
	var terms_by_town:Dictionary={}
	var threats:Dictionary={}
	var purchases:Dictionary={}
	var sales:Array=[]
	for offer:Dictionary in options(w,state,hub,markets):
		if offer.score<=0.:break
		var remote:Dictionary=offer.market.city
		if not routes.has(remote.id):
			if routes.size()>=3:continue
			routes[remote.id]=w.merchant_route(state,hub,remote,int(hub.team),path,cells,dist,"visitor",0.,threats)
		var legs:Variant=routes[remote.id]
		if legs==null or legs.is_empty():continue
		if not terms_by_town.has(remote.id):terms_by_town[remote.id]=trip_cost(w,state,remote,legs)
		var terms:Dictionary=terms_by_town[remote.id]
		var wallet:=owner(hub)
		var cargo_price:float=offer.qty*offer.price
		var purchase_charge:=cargo_price*float(terms.tariff)
		var fee:float=terms.wage*2.
		var cost:=fee+(float(terms.tariff)+float(terms.risk))*cargo_price
		var return_gain:=0.
		if offer.sell:
			for good:String in hub.exchange.wanted:
				var wanted:Dictionary=hub.exchange.wanted[good]
				var held:=float(offer.market.stock.get(good,0))
				var reserve:=float(offer.market.need.get(good,0))
				var back_price:=local_price(w,good,held,reserve,remote)
				var qty:=maxf(0.,minf(held-maxf(3.,reserve),minf(warehouse_space(hub.exchange)+float(offer.qty),minf(float(wanted.qty),cargo_price/back_price))))
				return_gain=maxf(return_gain,qty*(float(wanted.price)-back_price))
		var score:float=(offer.margin-cost+return_gain)/(2.*terms.time)
		if score<=0. or fee+(0. if offer.sell else cargo_price+purchase_charge)>float(wallet.gold):continue
		var trip:Dictionary={"offer":offer,"score":score,"legs":legs,"wages":fee}
		if offer.sell:sales.append(trip)
		else:
			purchases[offer.key]=true
			if score>float(best.get("score",0)):best=trip
	for trip:Dictionary in sales:
		var offer:Dictionary=trip.offer
		# A depot can combine several small, profitable local pickups into one export.
		var goal:=minf(12.,float(hub.exchange.wanted.get(offer.key,{}).get("qty",0)))
		var since:=float(hub.exchange.get("storedSince",{}).get(offer.key,state.time))
		if float(hub.exchange.capacity)>=32. and purchases.has(offer.key) and float(offer.qty)<goal and float(state.time)-since<1800.:
			trip.score*=.05
		if float(trip.score)>float(best.get("score",0)):best=trip
	if best.is_empty():
		hub.exchange.status="No profitable round trip was found."
		return
	var choice:Dictionary=best.offer
	var remote:Dictionary=choice.market.city
	var legs:Array=best.legs
	var wallet:=owner(hub)
	hub.exchange.status=("Selling trip" if choice.sell else "Buying trip")+" · "+str(Economy.DATA.data.resource_names.get(choice.key,choice.key))+" · "+str(remote.name)
	var budget:=0. if choice.sell else float(choice.qty)*float(choice.price)*(1.+Taxes.rate(remote,"visitor"))
	var cash:=float(best.wages)
	var purse:=minf(2.,maxf(0.,float(wallet.gold)-cash-budget))
	wallet.gold-=cash+budget+purse
	var wage_paid:=false
	for family in hub.familyAccounts:
		if str(family)!=str(hub.exchange.family):
			hub.familyAccounts[family].gold+=cash;wage_paid=true;break
	if not wage_paid:w.city_stock(hub).gold+=cash
	report(hub,"wages",cash)
	Taxes.ledger_entry(hub,{"time":state.time,"shipment":state.nextShipment,"wages":cash,"from":hub.id,"to":remote.id})
	var cargo:Dictionary={"id":state.nextShipment,"merchantV87":true,"exchangeCity":hub.id,"team":hub.team,"from":hub.id,"to":remote.id,"c":hub.c,"r":hub.r,"goods":{},"purse":purse,"fees":[],"mode":legs[0].mode,"leg":0,"legs":legs,"path":legs[0].path.duplicate(true),"rangeLeft":w.SEA_RANGE if legs[0].mode=="sea" else w.ROAD_RANGE,"shiftSteps":0,"travelClock":0.,"startedAt":state.time,"status":"On the way","returnRoute":reverse_route(hub,legs),"sell":choice.sell,"key":choice.key,"qty":choice.qty,"cash":budget,"basis":0.}
	if choice.sell:
		cargo.basis=take_wares(hub.exchange,choice.key,choice.qty);cargo.goods[choice.key]=choice.qty
	state.nextShipment=int(state.nextShipment)+1
	state.shipments.append(cargo)

static func arrive(w:Variant,state:Dictionary,cargo:Dictionary,city:Dictionary)->void:
	var hub:=endpoint(state,int(cargo.exchangeCity),int(cargo.team))
	if hub.is_empty():return
	if cargo.has("barterGood"):
		settle_barter(w,state,hub,cargo,city)
		return
	if cargo.get("returning",false):
		var returned:=float(cargo.cash)+float(cargo.get("purse",0))
		if returned>0:
			var payee:=owner(hub)
			if payee.is_empty():hub.exchange.unclaimedGold=float(hub.exchange.get("unclaimedGold",0))+returned
			else:payee.gold+=returned
		if cargo.get("sell",false) and cargo.get("backload",false):report(hub,"returnLoads",1.)
		for key:String in cargo.goods:
			if not hub.exchange.has("storedSince"):hub.exchange.storedSince={}
			if float(hub.exchange.stock.get(key,0))<1. and float(cargo.goods[key])>0.:hub.exchange.storedSince[key]=state.time
			hub.exchange.stock[key]=float(hub.exchange.stock.get(key,0))+float(cargo.goods[key])
			hub.exchange.basis[key]=float(hub.exchange.basis.get(key,0))+float(cargo.basis)
		state.shipments.erase(cargo)
		return
	var stockpile:=stock(w,city)
	var needs:=need(w,state,city)
	var key:String=cargo.key
	var held:=float(stockpile.get(key,0))
	var goal:=float(needs.get(key,0))
	var price:=local_price(w,key,held,goal,city)
	if cargo.sell:
		var held_cargo:=float(cargo.goods.get(key,0))
		var qty:=maxf(0.,minf(held_cargo,minf(goal-held,minf((float(stockpile.get("gold",0)) if city.get("villageStop",false) else Taxes.funds(city))/price,free_space(w,city,key)))))
		qty=fair_order(city,stockpile,key,qty,price)
		var revenue:=qty*price
		var duty:=0. if int(cargo.get("lastDutyCity",-1))==city.id else revenue*Taxes.rate(city,"visitor")
		stockpile.gold=float(stockpile.get("gold",0))-revenue+duty;stockpile[key]=held+qty
		cargo.goods[key]=held_cargo-qty
		var sold_cost:=float(cargo.basis)*qty/maxf(held_cargo,.00001)
		cargo.basis-=sold_cost;cargo.cash+=revenue-duty
		if qty>0:
			Taxes.sale(state,cargo.get("id",-1),hub,city,key,qty,price,"merchant","public",0.,duty)
			Taxes.record(state,city,int(hub.id),key,qty,true,cargo)
			Taxes.record(state,hub,int(city.id),key,qty,false)
			hub.lastTradeDelivery={"key":key,"amount":qty,"from":city.id,"at":state.time}
			if not city.get("villageStop",false):city.lastTradeDelivery={"key":key,"amount":qty,"from":hub.id,"at":state.time}
			report(hub,"sales",revenue);report(hub,"traded",qty);report(hub,"margin",revenue-duty-sold_cost)
			city.exchangeDuties=float(city.get("exchangeDuties",0))+duty if not city.get("villageStop",false) else 0.
			var repay:=minf(float(hub.exchange.debt),maxf(0.,revenue-duty-sold_cost)*.25)
			hub.exchange.debt-=repay;cargo.cash-=repay;w.city_stock(hub).gold+=repay
		# Buy a return load from this market only when another buyer needs it.
	var targets:Dictionary=hub.exchange.get("wanted",{})
	var best_key:="";var best_gain:=0.;var quantity:=0.;var buy_price:=0.
	for good:String in ([key] if not cargo.sell else targets.keys()):
		if cargo.sell and not cargo.goods.is_empty() and float(cargo.goods.get(key,0))>.001:break
		var wanted:float=targets.get(good,{}).get("qty",0.) if cargo.sell else float(cargo.qty)
		var max_price:float=targets.get(good,{}).get("price",0.)
		var available:=float(stockpile.get(good,0))
		var reserve:=float(needs.get(good,0))
		var unit:=local_price(w,good,available,reserve,city)
		var landed:=unit*(1.+Taxes.rate(city,"visitor"))
		var count:=floorf(minf(minf(minf(Taxes.export_limit(city,good),available-maxf(3.,reserve)),float(cargo.cash)/landed),minf(wanted,warehouse_space(hub.exchange))))
		var gain:=count*(max_price-unit)
		if count>=1 and gain>best_gain:best_gain=gain;best_key=good;quantity=count;buy_price=unit
	if not best_key.is_empty():
		hub.exchange.lastCargo=best_key
		var goods_price:=quantity*buy_price
		var duty:=0. if cargo.sell or int(cargo.get("lastDutyCity",-1))==city.id else goods_price*Taxes.rate(city,"visitor")
		var payment:=goods_price+duty
		stockpile[best_key]-=quantity;stockpile.gold=float(stockpile.get("gold",0))+payment
		distribute_sale(w,city,best_key,goods_price)
		if not city.get("villageStop",false):city.exchangeDuties=float(city.get("exchangeDuties",0))+duty
		if cargo.sell:cargo.goods.clear();cargo.basis=0.;cargo.backload=true
		cargo.goods[best_key]=quantity;cargo.basis+=payment;cargo.cash-=payment
		Taxes.sale(state,cargo.get("id",-1),city,hub,best_key,quantity,buy_price,"public","merchant",0.,duty)
		report(hub,"purchases",payment)
	if city.get("villageStop",false) and (not best_key.is_empty() or (cargo.sell and held<float(stockpile.get(key,0)))):
		var village:Dictionary=city.village.villageEconomy
		var day:=floori(float(state.time)/Discoveries.DAY)
		if int(village.get("lastTradeDay",-1))!=day:village.tradeDays=int(village.get("tradeDays",0))+1;village.lastTradeDay=day
	homeward(w,cargo,city,hub)

static func homeward(w:Variant,cargo:Dictionary,city:Dictionary,hub:Dictionary)->void:
	cargo.returning=true;cargo.from=city.id;cargo.to=hub.id;cargo.leg=0;cargo.legs=cargo.returnRoute
	cargo.path=cargo.legs[0].path.duplicate(true);cargo.mode=cargo.legs[0].mode
	cargo.rangeLeft=w.SEA_RANGE if cargo.mode=="sea" else w.ROAD_RANGE
	cargo.restLeft=w.TOWN_REST;cargo.shiftSteps=0;cargo.status="Loading the return cargo";cargo.travelClock=0.

static func barter(w:Variant,state:Dictionary,hub:Dictionary,markets:Array,path:Callable,cells:Array,dist:PackedInt32Array)->void:
	var home:Dictionary=w.city_stock(hub)
	var reserve:Dictionary=w.demand(state,hub)
	var staples:=["wood","stone","fish","grain","bread","clay"]
	for market:Dictionary in markets:
		if market.distance>6:continue
		for give:String in staples:
			var offered:=minf(minf(6.,Taxes.export_limit(hub,give)),minf(float(home.get(give,0))-float(reserve.get(give,4)),float(market.need.get(give,0))-float(market.stock.get(give,0))))
			if offered<2.:continue
			for take:String in staples:
				if give==take:continue
				var quantity:=floorf(minf(offered,minf(float(reserve.get(take,0))-float(home.get(take,0)),float(market.stock.get(take,0))-float(market.need.get(take,4)))))
				if quantity<2.:continue
				var legs:Variant=w.merchant_route(state,hub,market.city,int(hub.team),path,cells,dist)
				if legs==null or legs.is_empty():continue
				home[give]-=quantity
				state.shipments.append({"id":state.nextShipment,"merchantV87":true,"exchangeCity":hub.id,"barterGood":give,"wantedGood":take,"team":hub.team,"from":hub.id,"to":market.city.id,"c":hub.c,"r":hub.r,"goods":{give:quantity},"purse":0.,"fees":[],"mode":legs[0].mode,"leg":0,"legs":legs,"path":legs[0].path.duplicate(true),"rangeLeft":w.ROAD_RANGE,"shiftSteps":0,"travelClock":0.,"startedAt":state.time,"status":"Trading trip","returnRoute":reverse_route(hub,legs)})
				state.nextShipment=int(state.nextShipment)+1
				return

static func settle_barter(w:Variant,state:Dictionary,hub:Dictionary,cargo:Dictionary,city:Dictionary)->void:
	var local:=stock(w,city)
	if cargo.get("returning",false):
		for key:String in cargo.goods.keys():
			var placed:=minf(float(cargo.goods[key]),free_space(w,city,key))
			local[key]=float(local.get(key,0))+placed;cargo.goods[key]-=placed
			if float(cargo.goods[key])<.00001:cargo.goods.erase(key)
		if cargo.goods.is_empty():state.shipments.erase(cargo)
		else:cargo.status="Waiting for free storage"
		return
	var target:=need(w,state,city)
	var give:String=cargo.barterGood;var take:String=cargo.wantedGood
	var qty:=maxf(0.,minf(free_space(w,city,give),minf(float(cargo.goods.get(give,0)),minf(float(target.get(give,0))-float(local.get(give,0)),float(local.get(take,0))-float(target.get(take,4))))))
	qty=minf(qty,Taxes.export_limit(city,take))
	if qty>0.:
		local[give]=float(local.get(give,0))+qty;local[take]-=qty
		cargo.goods[give]-=qty;cargo.goods[take]=qty
		hub.barterVolume=float(hub.get("barterVolume",0))+qty
	homeward(w,cargo,city,hub)

static func tick(w:Variant,state:Dictionary,path:Callable,cells:Array,dist:PackedInt32Array)->void:
	if state.cities.is_empty():return
	if not state.has("nextShipment"):state.nextShipment=0
	# Rotate decisions across towns. Moving shipments keep their normal simulation ticks.
	var index:=posmod(int(state.get("exchangeCursor",0)),state.cities.size())
	state.exchangeCursor=index+1
	var hub:Dictionary=state.cities[index]
	if hub.get("tradeDisabled",false):return
	var age:=int(state.ages[hub.team])
	var research:Array=state.get("research",[])
	var known:Array=research[hub.team].known if int(hub.team)<research.size() else []
	if not establish(w,hub,age,known):return
	if state.shipments.any(func(c):return c.get("exchangeCity",-1)==hub.id):return
	if int(hub.team)>0 and age>0 and float(state.time)>=float(hub.get("nextTollReview",0)):
		var volume:=float(hub.exchange.ledger.get("traded",0))
		var flow:=volume-float(hub.get("lastTollVolume",0))
		Taxes.review(hub,flow,float(w.city_stock(hub).get("gold",0)))
		hub.lastTollVolume=volume;hub.nextTollReview=float(state.time)+900.
	var markets:=partners(w,state,hub,age)
	if age==0:
		if float(state.time)>=float(hub.get("nextFair",0.)):
			hub.nextFair=float(state.time)+360.
			barter(w,state,hub,markets,path,cells,dist)
		return
	var wanted:Dictionary={}
	for market:Dictionary in markets:
		for key:String in MERCHANDISE:
			if not Economy.Access.cargo_allowed(key,age):continue
			var target:=float(market.need.get(key,0))
			var held:=float(market.stock.get(key,0))+float(market.get("pending",{}).get(key,0))
			if target-held<2.:continue
			var price:=local_price(w,key,held,target,market.city)
			var qty:=fair_order(market.city,market.stock,key,target-held,price)
			if qty>=2. and price>float(wanted.get(key,{}).get("price",0)):wanted[key]={"qty":qty,"price":price}
	hub.exchange.wanted=wanted
	local_market(w,state,hub,wanted)
	send(w,state,hub,markets,path,cells,dist)
