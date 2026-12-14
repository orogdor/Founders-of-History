extends SceneTree

const Merchants = preload("res://scripts/world_merchants.gd")
const Shoppers = preload("res://scripts/market_households.gd")
const Sites = preload("res://scripts/house_site_plans.gd")
const Rules = preload("res://scripts/city_build_rules.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func town(id: int, wood: int) -> Dictionary:
	return {"id":id,"team":0,"c":id,"r":0,"world":{"workers":{}},
		"economy":{"realms":[{"resources":{"wood":wood},"pop":3}],"buildings":[]}}

func foreign_order() -> void:
	var buyer := town(1,80)
	var seller := town(2,120)
	buyer.economy.realms[0].resources.gold=16.
	seller.team=1
	seller.economy.realms.append({"pop":3,"resources":{"wood":120.,"gold":3.}})
	var state := {"cities":[buyer,seller],"ages":[0,0],"research":[{"known":[]},{"known":[]}],"time":10.}
	check(not Merchants.request_import(state,buyer,seller,"wood"),"Neutral trade requires permission")
	state.relations={"0:1":{"status":"friendly"}}
	check(Merchants.request_import(state,buyer,seller,"wood"),"Friendly city accepts a wood order above ordinary stock target")
	var stock := Merchants.city_stock(buyer)
	var seller_stock := Merchants.city_stock(seller)
	check(stock.wood==80 and stock.gold==16,"Requesting goods reserves an intent without adding goods")
	var path := func(_a,b,_team):return [{"c":b.c,"r":b.r}]
	var quoted:=Merchants.import_quote(state,buyer,seller,"wood")
	check(Merchants.plan(state,path)==1,"The requested shipment enters the normal trade planner")
	check(stock.wood==80 and is_equal_approx(stock.gold,16.-12.*quoted) and is_equal_approx(seller_stock.gold,3.+12.*quoted),"The order pays the source and still has to travel")
	for cargo: Dictionary in state.shipments.duplicate():
		Merchants.advance(state,cargo,120.,func(_team,_point):return true)
		Merchants.receive(state,cargo)
	check(stock.wood>80. and is_equal_approx(stock.wood+seller_stock.wood,200.),"Delivery and trade fees conserve purchased wood")
	check(buyer.get("lastTradeDelivery",{}).get("key","")=="wood","The opening records only a delivered shipment")

func _initialize() -> void:
	foreign_order()
	var source := town(1,160)
	var a := town(2,0)
	var b := town(3,0)
	var shop := {"type":"merchant_house","ready":true,"hp":100,"team":0,"assigned":1,"x":10,"z":0}
	var home := {"type":"house","ready":true,"hp":100,"team":0,"x":0,"z":0}
	source.economy.buildings.append(home)
	var state := {"cities":[source,a,b],"ages":[1],"research":[{"known":["iron_markets"]}],"time":0}
	var cell := {"mountain":false}
	check(not Rules.urban_rule(state,source,cell,"merchant_house",false).is_empty(),"Bronze Age unlock")
	state.ages[0]=2
	check(Rules.urban_rule(state,source,cell,"merchant_house",false).is_empty(),"Iron Age unlock")
	var destination := func(_start,stop,_team):return [{"c":stop.c,"r":stop.r}]
	check(Merchants.plan(state,destination)==1,"Ordinary export limit")
	source.districts={"west":{"economy":{"buildings":[shop]}}}
	shop.assigned=0
	check(Merchants.plan(state,destination)==0,"Unstaffed district shop dispatched goods")
	shop.assigned=1
	shop.disabled=true
	check(Merchants.plan(state,destination)==0,"Closed shop dispatched goods")
	shop.disabled=false
	check(Merchants.plan(state,destination)==1,"Staffed district shop did not dispatch")
	var extra: Dictionary=state.shipments.back()
	check(extra.get("merchantHouseExport",false) and extra.goods.wood>0,"Missing physical cargo")
	check(Merchants.plan(state,destination)==0,"Duplicated export slot")
	shop.disabled=true
	for cargo in state.shipments.duplicate():
		Merchants.advance(state,cargo,500,func(_team,_point):return true)
		Merchants.receive(state,cargo)
	check(state.shipments.is_empty(),"Shipments failed to arrive")
	var delivered: float=Merchants.city_stock(a).wood+Merchants.city_stock(b).wood
	check(delivered>0 and is_equal_approx(delivered+Merchants.city_stock(source).wood,160),"Export did not conserve stock")
	source.erase("districts")
	source.economy.realms[0].pop=7 # Four communal beds and three residents in this house.
	source.economy.buildings.append(shop)
	shop.disabled=false
	var stock := Merchants.city_stock(source)
	stock.bread=3
	stock.water=2
	var shoppers:=Shoppers.new()
	var nav:=LocalNavigation.new(-24,-24,49,49,func(_x,_z):return true)
	var local:=func(_tile):return source
	var get_nav:=func(_city,_person):return nav
	var buyer: Dictionary = {}
	for i in 200:
		shoppers.tick(state,source,0.2,local,get_nav,destination)
		if not source.world.workers.is_empty():buyer=source.world.workers.values()[0]
		if buyer.get("action")=="trade":break
	check(buyer.get("action")=="trade" and stock.bread==3 and stock.water==2,"Handover did not precede the purchase")
	shop.disabled=true
	shoppers.tick(state,source,0.2,local,get_nav,destination)
	check(not buyer.has("marketHandover") and stock.bread==3 and stock.water==2,"Closed shop completed a pending purchase")
	shop.disabled=false
	for i in 200:
		shoppers.tick(state,source,0.2,local,get_nav,destination)
		if stock.water==0:break
	check(is_equal_approx(stock.bread,1.2) and stock.water==0,"Household did not collect from shop")
	shop.disabled=true
	for i in 200:
		shoppers.tick(state,source,0.2,local,get_nav,destination)
		if home.has("foodHeld"):break
	check(is_equal_approx(home.get("foodHeld",0),1.8) and home.get("waterHeld",0)==2,"Goods lost when shop closed mid-trip")
	var former: Dictionary=Sites.Period.Defaults.data.merchant_house.duplicate(true)
	former.id="house@2"
	var edited := former.duplicate(true)
	edited.roofHeight=77
	home.houseDesignV354=JSON.parse_string(JSON.stringify(former))
	var custom := {"type":"house","houseDesignV354":edited}
	source.economy.buildings.append(custom)
	Sites.update_stock_houses(source)
	check(home.houseDesignV354.openings[0].style=="plank" and home.houseDesignV354.get("streetHouse",false) and not home.houseDesignV354.has("upper"),"Old preset home was not converted")
	check(custom.houseDesignV354.openings[0].style=="tabernaFront","Overwrote edited home")
	if failures==0:print("MERCHANT_HOUSE_OK unlock, dispatch limits, cargo conservation, household delivery and old saves")
	quit(1 if failures else 0)
