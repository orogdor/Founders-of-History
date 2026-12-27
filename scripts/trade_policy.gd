extends RefCounted
const Aside=preload("res://scripts/aside.gd")

# Fractions, not percentages. Legacy marketToll was a multiplier on 5%.
const DEFAULTS := {"independent":.05, "visitor":.05, "resident":.03, "household":.05}
const RATES := [0.,.025,.03,.05,.075,.10,.125,.15,.20]
const DIPLOMACY=preload("res://scripts/diplomacy_rules.gd")

static func rate(city:Dictionary,category:String)->float:
	var initial:float=DEFAULTS[category]
	if category in ["visitor","independent"]:initial=.05*float(city.get("marketToll",1.))
	return clampf(float(city.get("tradeTaxes",{}).get(category,initial)),0.,.25)

static func set_rate(city:Dictionary,category:String,value:float)->void:
	if not DEFAULTS.has(category):return
	if not city.has("tradeTaxes"):city.tradeTaxes={}
	city.tradeTaxes[category]=clampf(value,0.,.25)

static func review(city:Dictionary,flow:float,gold:float)->void:
	var scarce:=gold<40. and flow>35.
	if not city.has("pantryReserve"):city.pantryReserve=3
	if not city.has("treasuryReserve"):city.treasuryReserve=10
	var attract:bool=not scarce and (flow<4. or int(city.id)%2==0 or city.get("rulerOutlook")=="Merchant")
	set_rate(city,"visitor",.125 if scarce else .025 if attract else .075)
	set_rate(city,"independent",.10 if scarce else 0. if attract else .05)
	set_rate(city,"resident",.025 if attract else .05)
	set_rate(city,"household",.025 if float(city.get("wellbeing",{}).get("happiness",75.))<60 else .075 if scarce else .05)

static func connected(state:Dictionary,buyer:Dictionary,seller:Dictionary)->bool:
	if buyer.id==seller.id or buyer.get("tradeDisabled",false) or seller.get("tradeDisabled",false):return false
	if int(seller.team)==int(buyer.team):return true
	if not DIPLOMACY.merchant_access(state,int(buyer.team),seller):return false
	var seen:Dictionary=state.explored[buyer.team] if int(buyer.team)<state.get("explored",[]).size() else {}
	return seen.has("%d:%d"%[seller.c,seller.r])

static func credit(city:Dictionary,category:String,gold:float)->void:
	if gold<=0.:return
	var stock:Dictionary=city.economy.realms[city.team].resources
	stock.gold=float(stock.get("gold",0.))+gold
	if not city.has("tradeIncome"):city.tradeIncome={}
	city.tradeIncome[category]=float(city.tradeIncome.get(category,0.))+gold

# Settlement and delivery are separate events. A paid consignment may still
# be in transit or only partially unloaded. Never infer payment from volume.
static func ledger_entry(city:Dictionary,row:Dictionary)->void:
	if city.get("villageStop",false) or city.is_empty():return
	if not city.has("tradeLedger"):city.tradeLedger=[]
	city.tradeLedger.push_front(row)
	if city.tradeLedger.size()>64:city.tradeLedger.pop_back()

static func sale(state:Dictionary,shipment:int,seller:Dictionary,buyer:Dictionary,key:String,qty:float,price:float,seller_account:="public",buyer_account:="public",freight:=0.,duty:=0.)->void:
	Aside.breathe()
	if qty<=0. or price<=0.:return
	var gross:=qty*price
	var row:={"time":state.get("time",0.),"shipment":shipment,"from":seller.id,"to":buyer.id,
		"key":key,"amount":qty,"unitPrice":price,"gross":gross,"freight":freight,"duty":duty,
		"seller":seller_account,"buyer":buyer_account}
	# A free trader is a counterparty, not a town crediting its treasury.
	for side in ["seller","buyer"]:
		var account:String=row[side]
		var town:=seller if side=="seller" else buyer
		if account=="independent" or town.get("villageStop",false):continue
		if side=="seller" or not is_same(seller,buyer):ledger_entry(town,row.duplicate())
		if not town.has("tradeTotals"):town.tradeTotals={}
		if not town.tradeTotals.has(account):town.tradeTotals[account]={"sales":0.,"purchases":0.,"freightIn":0.,"freightOut":0.}
		var totals:Dictionary=town.tradeTotals[account]
		if side=="seller":
			totals.sales+=gross
			if not state.has("realmSales"):state.realmSales={}
			var country:=str(int(town.get("team",-1)))
			state.realmSales[country]=float(state.realmSales.get(country,0.))+gross
			totals.freightIn+=freight
		else:
			totals.purchases+=gross
			totals.freightOut+=freight

# Record actual goods movement, not quotes or a manually assigned city role.
static func record(state:Dictionary,city:Dictionary,other:int,key:String,amount:float,incoming:bool,cargo:Dictionary={})->void:
	Aside.breathe()
	if amount<=0 or city.get("villageStop",false):return
	# The first unload records contact for this journey. Keep the mark
	# with the cart across save/load and partial deliveries in later periods.
	if incoming and cargo.get("contactAtTown")!=city.get("id",-1):
		DIPLOMACY.delivery(state,city,other)
		if not cargo.is_empty():cargo.contactAtTown=city.get("id",-1)
	city.lastFreight={"at":float(state.time),"key":key,"amount":amount,"incoming":incoming}
	if not city.has("tradeHistory"):city.tradeHistory=[]
	var history:Array=city.tradeHistory
	var slot:=floori(float(state.time)/120.)
	for row:Dictionary in history:
		if int(row.slot)==slot and int(row.partner)==other and row.key==key and row.incoming==incoming:
			row.amount+=amount
			return
	history.push_front({"slot":slot,"partner":other,"key":key,"amount":amount,"incoming":incoming})
	if history.size()>48:history.pop_back()

static func hub(state:Dictionary,city:Dictionary)->bool:
	Aside.breathe()
	# Repeated imports of one resource and exports of an unrelated resource
	# indicate an ordinary producer, not a redistribution stop. Match onward
	# movements to prior arrivals of that same good from another partner.
	var periods:Dictionary={}
	var arrivals:Dictionary={}
	var now:=floori(float(state.time)/120.)
	var rows:Array=city.get("tradeHistory",[])
	for row:Dictionary in rows:
		if not row.incoming or now-int(row.slot)>7 or int(row.slot)>now:continue
		if not arrivals.has(row.key):arrivals[row.key]=[]
		arrivals[row.key].append(row)
	for row:Dictionary in rows:
		if row.incoming or int(row.slot)>now:continue
		for earlier:Dictionary in arrivals.get(row.key,[]):
			if int(earlier.partner)==int(row.partner) or int(earlier.slot)>int(row.slot):continue
			periods[int(row.slot)]=true
			if periods.size()>=3:return true
			break
	return false

# Player-set floors constrain automatic commerce, not household meals,
# manual construction or the gifts and purchases made by the player.
static func funds(city:Dictionary)->float:
	var amount:=float(city.economy.realms[city.team].resources.get("gold",0))
	return maxf(0.,amount-maxf(0.,float(city.get("treasuryReserve",0))))

static func spare_meals(city:Dictionary)->float:
	var minutes:=float(city.get("pantryReserve",0))
	if minutes<=0:return INF
	var realm:Dictionary=city.economy.realms[city.team]
	var meals:=0.
	var nutrition:Dictionary=preload("res://data/economy.json").data.food_nutrition
	for key:String in nutrition:
		meals+=maxf(0.,float(realm.resources.get(key,0)))*float(nutrition[key])
	return maxf(0.,meals-float(realm.pop)*preload("res://scripts/food_rations.gd").PER_RESIDENT_MINUTE*minutes)

static func export_limit(city:Dictionary,key:String)->float:
	if city.get("villageStop",false):return INF
	var nutrition:=float(preload("res://data/economy.json").data.food_nutrition.get(key,0))
	return spare_meals(city)/nutrition if nutrition>0. else INF

static func bulk(buildings:Array)->bool:
	for b:Dictionary in buildings:
		if b.type=="trade_yard" and b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false) and not b.get("virtual",false) and b.get("assigned",0)>=.25:return true
	return false
