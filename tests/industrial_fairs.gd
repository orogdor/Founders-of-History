extends SceneTree
# godot --headless -s tests/industrial_fairs.gd
const W=preload("res://scripts/world_merchants.gd")
const D=W.Exchange.Discoveries
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func town(team:int)->Dictionary:
	var economy:=W.Economy.initial_state(22,"inland",2)
	economy.buildings=[{"type":"hall","hp":100.,"ready":true,"team":team}]
	economy.realms[team].resources={"gold":200.}
	return {"name":"Town","id":team+1,"team":team,"economy":economy,"c":5+team*2,"r":5}

func setup(key:String)->Dictionary:
	var hub:=town(0)
	hub.familyAccounts={"17":{"gold":80.}}
	hub.economy.buildings.append({"type":"warehouse","hp":100.,"ready":true,"team":0})
	hub.economy.buildings.append({"type":"market","hp":100.,"ready":true,"team":0,"assigned":1.,"ownerFamily":"17"})
	hub.economy.buildings.append({"type":"steelworks" if key=="steel" else "engineworks","hp":100.,"ready":true,"team":0,"assigned":2.})
	var village:={"kind":"village","c":6,"r":5,"id":"v"}
	while D.village_type(village)!="traders":village.id+="v"
	var state:={"cities":[hub],"ages":[5,5],"research":[{"known":["industrialization"],"ageWait":{"id":"modernity"}},{"known":[]}],"time":100.,"shipments":[],"landmarks":[village],"explored":[{"6:5":true},{"6:5":true}]}
	D.initialize_villages(state,[])
	village.villageEconomy.stage=2
	village.villageEconomy.stock.gold=90.
	return state

func follow(state:Dictionary)->void:
	var cart:Dictionary=state.shipments[0]
	state.time+=1000.
	W.advance(state,cart,1000.,func(_t,_p):return true)
	W.receive(state,cart)

func dispatch(state:Dictionary)->void:
	W.Exchange.tick(W,state,func(_a,b,_t):return [{"c":b.c,"r":b.r}],[],PackedInt32Array())

func gold(state:Dictionary)->float:
	var hub:Dictionary=state.cities[0]
	return float(W.city_stock(hub).gold)+float(hub.familyAccounts["17"].gold)+float(state.landmarks[0].villageEconomy.stock.gold)

func trade(key:String,lot:float,price:float,reserve:float)->void:
	var state:=setup(key)
	var hub:Dictionary=state.cities[0]
	var village:Dictionary=state.landmarks[0]
	var warehouse:=W.city_stock(hub)
	var purchase:="buy_"+key
	var cap:float=D.FAIR_CAP[key]
	warehouse[key]=reserve
	check(D.trade_with_village(state,village.id,purchase).has("error"),"No industrial goods out of thin air")
	dispatch(state)
	check(state.shipments.is_empty() and warehouse[key]==reserve,"Protect the player's unpaid transition")
	warehouse[key]+=cap
	village.villageEconomy.stage=1
	dispatch(state)
	check(state.shipments.is_empty(),"No resale at an undeveloped village")
	village.villageEconomy.stage=2
	village.villageEconomy.stock.gold=16.
	dispatch(state)
	check(state.shipments.is_empty() and warehouse[key]==reserve+cap,"Do not raid the village's food budget")
	village.villageEconomy.stock.gold=90.
	var initial_gold:=gold(state)
	dispatch(state)
	check(state.shipments.size()==1,"Paid dispatch for "+key)
	if state.shipments.is_empty():return
	check(state.shipments[0].goods.get(key)==cap and warehouse[key]==reserve,"Source pays only from surplus")
	check(village.villageEconomy.stock.get(key,0)==0,"No village inventory before arrival")
	var short:Dictionary=state.duplicate(true)
	var broke:Dictionary=short.landmarks[0].villageEconomy.stock
	broke.gold=16.
	follow(short)
	check(broke.gold==16. and broke.get(key,0)==0. and short.shipments[0].goods[key]==cap,"Recheck village funds at arrival")
	follow(short)
	check(short.cities[0].exchange.stock[key]==cap and short.shipments.is_empty(),"Unsold goods return to the merchant")
	state=JSON.parse_string(JSON.stringify(state))
	village=state.landmarks[0]
	var store:Dictionary=village.villageEconomy.stock
	follow(state)
	check(store.get(key,0)==cap and store.gold>=16. and store.gold<90.,"Village buys a finite delivery after reload")
	follow(state)
	check(state.shipments.is_empty() and is_equal_approx(gold(state),initial_gold),"Round trip conserves money")
	var buyer:=town(1)
	state.cities.append(buyer)
	var stock:=W.city_stock(buyer)
	state.ages[1]=4
	check(D.trade_with_village(state,village.id,purchase,1).has("error"),"Earlier buyer cannot skip ahead")
	state.ages[1]=5
	village.claimedBy=0
	check(D.trade_with_village(state,village.id,purchase,1).has("error"),"Foreign market access requires permission")
	village.erase("claimedBy")
	stock[key]=240.-lot
	state.villageWagons=[{"to":buyer.id,"goods":{key:1.}}]
	check(D.trade_with_village(state,village.id,purchase,1).has("error"),"Room promised to arriving wagons is unavailable")
	state.villageWagons=[]
	stock[key]=0.
	var before:=float(store.gold)
	for i in 2:
		check(D.trade_with_village(state,village.id,purchase,1).has("ok"),"Buy existing stock")
	check(store[key]==0. and stock[key]==cap and store.gold==before+price*2. and stock.gold==200.-price*2.,"Two paid lots change hands once")
	check(D.trade_with_village(state,village.id,purchase,1).has("error"),"A fresh shipment is required")
	check(D.trade_with_village(state,village.id,"sell_machines",1).has("error"),"No instant buyback")

func _initialize()->void:
	var locale:=TranslationServer.get_locale()
	TranslationServer.set_locale("et")
	check(tr("Buy 3 machines")=="Osta 3 masinat" and tr("Buy 6 steel")=="Osta 6 ühikut terast","Estonian purchase captions")
	TranslationServer.set_locale(locale)
	var state:=setup("machines")
	var village:Dictionary=state.landmarks[0]
	state.ages[0]=1
	village.villageEconomy.stock.wood=30.
	check(D.trade_with_village(state,village.id,"buy_wood").has("ok"),"Early timber offer")
	check(not W.Exchange.need(W,state,W.Exchange.village_node(village,0)).has("machines"),"Early village orders are unchanged")
	trade("machines",3.,48.,17.5)
	trade("steel",6.,30.,35.)
	print("INDUSTRIAL_FAIRS ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
