extends SceneTree

const Market=preload("res://scripts/market_access.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Villages=preload("res://scripts/village_economy.gd")
const Land=preload("res://scripts/land_market.gd")
const District=preload("res://scripts/district_context.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func site(kind:String)->Dictionary:
	return {"type":kind,"team":0,"hp":100.,"ready":true,"assigned":1.,"x":1.,"z":1.}

func town(id:int)->Dictionary:
	var economy:=Merchants.Economy.initial_state(id,"inland",1)
	economy.buildings=[site("hall"),site("market")]
	economy.realms[0].pop=8
	economy.realms[0].resources={"bread":30.,"gold":200.,"water":20.}
	return {"id":id,"team":0,"name":"Town %d"%id,"c":id,"r":4,"world":{"workers":{},"resources":[]},"economy":economy}

func specialities()->void:
	var city:=town(3)
	var stock:=Merchants.city_stock(city)
	var works:Array=city.economy.buildings
	works.append_array([site("orchard"),site("vegetable_garden"),site("inn"),site("chocolatier"),site("electronics_factory")])
	Market.produce(city,2,120.,works,100.,"monsoon")
	check(not stock.has("cloves") and not stock.has("cocoa"),"No late crops in the Iron Age")
	Market.produce(city,3,120.,works,100.,"monsoon")
	check(stock.get("cloves",0)==1. and stock.get("bananas",0)>0. and not stock.has("cocoa"),"Medieval spices preserve the local fruit harvest")
	check(not city.marketSpecialties.has("chocolate"),"Future workshops do not bid early")
	stock.wine=6.
	stock.cloves=5.
	Market.produce(city,3,60.,works,100.,"cold")
	check(stock.get("spiced_wine",0)==1. and stock.wine==4. and stock.cloves==4.,"Medieval inns use real cloves and wine before the mixed spice garden unlocks")
	Market.produce(city,4,240.,works,100.,"monsoon")
	check(stock.get("cacao_drink",0)==1. and stock.get("cocoa",0)==0.,"Renaissance cacao drinks consume real cacao")
	check(city.marketSpecialties.has("cocoa") and city.marketInputs.has("cocoa"),"A town can grow and process the same regional crop")
	city.pausedLines={"cacao_drink":true}
	Market.produce(city,4,240.,works,100.,"monsoon")
	check(stock.cocoa==2. and stock.cacao_drink==1. and not city.marketInputs.has("cocoa"),"A paused line neither consumes nor bids for its ingredient")
	Market.produce(city,5,60.,works,100.,"cold")
	check(city.marketSpecialties.has("chocolate") and not city.marketSpecialties.has("electronics"),"Industrial production follows staffed workplaces")
	check(not city.marketSpecialties.has("cocoa") and float(city.marketInputs.get("cocoa",0))>0.,"Cold chocolate makers depend on imported cacao")
	var bid:=Merchants.Prices.quote("cocoa",0.,6.,city)
	check(bid>Merchants.Prices.quote("cocoa",0.,6.),"Working factories increase bids for missing ingredients")
	check(Merchants.Prices.quote("chocolate",20.,4.,city)<Merchants.Prices.quote("chocolate",20.,4.),"Only an actual local speciality discounts an export surplus")
	works[5].assigned=0.
	Market.produce(city,6,60.,works,100.,"cold")
	check(not city.marketSpecialties.has("chocolate") and city.marketSpecialties.has("electronics"),"An idle factory loses its export advantage")
	check(city.marketInputs.has("rubber") and not city.marketInputs.has("power"),"Electronics require local power and tradable rubber")
	city.reviewEra=3
	check(not Land.investment_target(city,"electronics_factory"),"Merchants cannot prefer a production plant from a future era")

func regional_freight()->void:
	var parent:=town(3)
	var store:=Merchants.city_stock(parent)
	var state:={"cities":[parent],"ages":[3],"time":100.,"villageWagons":[],"shipments":[]}
	parent.economy.buildings.append(site("railstation"))
	var ctx:=District.create(parent,Vector2i(6,4),{"workers":{},"resources":[]},42,100.)
	for key:String in ["orchard","house","house","inn","warehouse","trading_post","house","road_depot"]:
		ctx.economy.buildings.append(site(key))
	Villages.review(parent,100.,3)
	check(ctx.village.kind=="Market town" and ctx.village.stage==0,"Infrastructure alone cannot skip past working deliveries")
	Market.produce(parent,3,120.,District.all_buildings(parent),100.,"monsoon")
	check(ctx.villageStore.get("cloves",0)==1. and not store.has("cloves"),"Village harvests must travel to the city")
	var road:=func(_from,_to,_team,_town):return [{"c":5,"r":4},{"c":4,"r":4},{"c":3,"r":4}]
	Villages.dispatch(state,parent,"6:4",ctx,road)
	check(state.villageWagons.size()==1 and Merchants.incoming_goods(state,parent).get("cloves",0)==1.,"Shop orders account for freight still on the road")
	var cart:Dictionary=JSON.parse_string(JSON.stringify(state.villageWagons[0]))
	Villages.receive(parent,cart,200.)
	Villages.receive(parent,cart,200.)
	check(store.get("cloves",0)==1. and ctx.get("completedCollections",0)==1,"Reloaded delivery credits a single collection at its origin")
	state.villageWagons.clear()
	ctx.completedCollections=8
	var previous:=0.
	for era in range(3,7):
		Villages.review(parent,200.,era)
		check(ctx.village.stage==era-2 and ctx.village.payload>previous,"Freight scales with real service at era %d"%era)
		previous=ctx.village.payload
	ctx.economy.buildings.back().assigned=0.
	Villages.review(parent,210.,6)
	check(ctx.village.stage==3,"An empty road depot loses its bonus")
	store.bread=99.
	store.bananas=0.
	parent.marketInputs={"rubber":8.}
	var goods:={"grain":5.,"meat":5.,"rubber":4.}
	var load:=Villages.load_for(state,parent,goods,8.)
	check(load.get("rubber",0)==4. and Merchants.Economy.food_storage_total(load)==1.,"A mixed wagon respects shared cellar space")
	state.villageWagons=[{"to":parent.id,"goods":load}]
	check(Merchants.Economy.food_storage_total(Villages.load_for(state,parent,goods,8.))==0.,"Two villages cannot reserve the same food storage")

func cargo()->void:
	var buyer:=town(1)
	var source:=town(2)
	var state:={"time":0.,"ages":[3],"research":[{"known":[]}],"cities":[source,buyer],"shipments":[]}
	var stock:=Merchants.city_stock(source)
	stock.machines=32.
	check(not Merchants.demand(state,buyer).has("machines") and Merchants.offer(state,buyer,source,"machines").is_empty(),"No industrial cargo before its era")
	check(not Merchants.agree(state,buyer,source,"machines",12.),"A stale order cannot bypass the era requirement")
	state.ages=[5]
	check(Merchants.offer(state,buyer,source,"machines").get("quantity",0)>0,"The industrial merchant can now quote machine tools")
	var path:=func(_a,b,_team):return [{"c":b.c,"r":b.r}]
	Merchants.FreeTrade.plan(Merchants,state,path,[],PackedInt32Array())
	check(state.shipments.size()==1 and state.shipments[0].goods.has("machines"),"Independent merchants buy a real industrial load")
	state.ages=[6]
	buyer.economy.buildings.append(site("electronics_factory"))
	var wanted:=Merchants.demand(state,buyer)
	check(wanted.has("electronics") and not wanted.has("power"),"The modern trade network never ships electricity")

func local_inputs()->void:
	var city:=town(1)
	var stock:=Merchants.city_stock(city)
	stock.ore=1.
	stock.coal=1.
	city.localQuotes={"ore":2.,"coal":1.5}
	city.familyAccounts={"10":{"gold":12.,"debt":2.,"goods":{"ore":.5}},"11":{"gold":0.,"goods":{"ore":1.}},"12":{"gold":3.,"goods":{"ore":2.,"coal":2.,"bread":10.}}}
	var forge:={"type":"smelter","tenure":"rented","ownerFamily":10}
	var recipe:={"ore":3.,"coal":2.}
	var before:=city.duplicate(true)
	check(Land.supply(city,forge,recipe,false) and city==before,"A paid ore quote does not move household or civic stock")
	check(not Land.supply(city,forge,{"ore":3.,"coal":4.},true) and city==before,"A partially available recipe cannot move cash, settle debt or consume ore")
	check(Land.supply(city,forge,recipe,true),"A smelter can combine its own stock with public and family ore")
	var accounts:Dictionary=city.familyAccounts
	check(stock.ore==0. and stock.coal==0. and Land.available(city,"ore")==1.5 and Land.available(city,"coal")==1.,"One full recipe is consumed")
	check(stock.gold==205.5 and accounts["10"].gold==2. and accounts["11"].gold==2. and accounts["12"].gold==5.5 and not accounts["10"].has("debt"),"The treasury receives repayments and public sales, households are paid for their own goods")
	check(Land.recent_purchases(city,"ore")=={"quantity":1.5,"gold":3.},"Only purchased household stock enters local turnover")
	accounts["10"].gold=0.
	before=city.duplicate(true)
	check(not Land.supply(city,forge,{"ore":1.},true) and city==before,"Only public inputs qualify for stock credit")
	accounts["10"].gold=20.
	stock.bread=0.
	check(not Land.supply(city,forge,{"bread":1.},true) and Land.available(city,"bread")==10.,"Industrial trade never spends household rations")

func _initialize()->void:
	local_inputs()
	specialities()
	regional_freight()
	cargo()
	print("LATE_TRADE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
