extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const DATA=preload("res://data/city_needs.json")
const ECONOMY=preload("res://data/economy.json")
const Taxes=preload("res://scripts/trade_policy.gd")
const WINDOW:=150.
# Small-scale alternatives precede dedicated industrial facilities.
const EARLY_WORKS:={"mead":"trading_post","cheese":"pasture","wine":"trading_post"}
const CATEGORIES:=["food","fabric","luxury"]
const CEREALS:=["bread","grain","flour"]
const Fine=preload("res://scripts/fine_goods.gd")
const EXTRAS:=["pottery","jewelry","perfume","electronics","painted_pottery","fine_garments","spiced_wine"]
const LINES:={
	"wine":["grapes","market",2.], "mead":["honey","inn",2.],
	"cheese":["milk","dairy",2.], "olive_oil":["olives","mill",2.],
	"cotton_cloth":["cotton","weaver",2.], "sugar":["cane","mill",2.],
	"cacao_drink":["cocoa","inn",2.],"jewelry":["amber","jeweler",2.]
}

# Raw materials outside the household catalogue follow their first
# producer. Power is consumed where it is generated, never carted.
const TRADE_AGE:={"saltpeter":3,"gunpowder":3,"paper":4,"steel":5,"machines":5,"oil":5,"fuel":5,"vehicles":5}
const BUILD_AGE=preload("res://data/build_rules.json")

static func cargo_allowed(key:String,age:int)->bool:
	if key in ["gold","power"]:return false
	if TRADE_AGE.has(key):return int(TRADE_AGE[key])<=age
	return int(DATA.data.goods.get(key,{}).get("age",0))<=age

# Everyone planning a delivery sees the same inbound public stock.
# Private commissions, a return cart and an empty buying trip do not
# reserve space in the town's public store.
static func incoming_goods(state:Dictionary,city:Dictionary)->Dictionary:
	var result:Dictionary={}
	for cart:Dictionary in state.get("villageWagons",[]):
		if int(cart.to)!=int(city.id):continue
		for key:String in cart.get("goods",{}):result[key]=float(result.get(key,0))+float(cart.goods[key])
	for cargo:Dictionary in state.get("shipments",[]):
		if cargo.has("privateFamily") or cargo.get("to",-1)!=city.id:continue
		if cargo.has("exchangeCity") and (cargo.get("returning",false) or not cargo.get("sell",false)):continue
		for key:String in cargo.get("goods",{}):result[key]=float(result.get(key,0))+float(cargo.goods[key])
	return result

# One market-minute snapshot for both prices and order planning. A
# workshop's output is still made by normal worker production, never
# granted by counting a building. Close a shop and its orders lapse.
static func review_businesses(city:Dictionary,shops:Dictionary,products:Dictionary,age:int)->void:
	var specialties:Dictionary={}
	var inputs:Dictionary={}
	for site:String in shops:
		var recipe:Dictionary=ECONOMY.data.buildings.get(site,{})
		if products.has(site) and eligible(products[site],age):specialties[products[site]]=site
		var output:=str(recipe.get("out",""))
		if output.is_empty() or not cargo_allowed(output,age):continue
		if int(BUILD_AGE.data.age.get(site,0))>=3:specialties[output]=site
		for good:String in recipe.get("input",{}):
			if not cargo_allowed(good,age):continue
			inputs[good]=float(inputs.get(good,0))+float(shops[site])*float(recipe.input[good])*3.
	for product:String in LINES:
		if not eligible(product,age) or city.get("pausedLines",{}).get(product,false):continue
		for site:String in works(product):
			if not shops.has(site):continue
			var raw:String=LINES[product][0]
			inputs[raw]=float(inputs.get(raw,0))+float(shops[site])*float(LINES[product][2])*3.
			specialties[product]=site
	for product:String in Fine.LUXURIES:
		if city.get("pausedLines",{}).get(product,false):continue
		var fine:=Fine.recipe(product,age)
		if fine.is_empty():continue
		for site:String in fine.works:
			if not shops.has(site):continue
			specialties[product]=site
			for good:String in fine.inputs:
				inputs[good]=maxf(float(inputs.get(good,0)),Fine.RESERVE+float(fine.inputs[good])*3.)
	city.marketSpecialties=specialties
	city.marketInputs=inputs

static func works(product:String)->Array:
	var sites:=[LINES[product][1]]
	if EARLY_WORKS.has(product):sites.append(EARLY_WORKS[product])
	if product=="sugar":sites.append_array(["watermill","windmill"])
	if product=="cacao_drink":sites.append("taberna")
	return sites

static func eligible(key:String,age:int)->bool:
	return key=="cereal" or key=="pottery" or int(DATA.data.goods.get(key,{}).get("age",99))<=age

static func choices(category:String,age:int)->Array:
	var list:Array=DATA.data[{"food":"food_varieties","fabric":"fabrics","luxury":"luxuries"}[category]]
	return list.filter(func(key):return eligible(key,age))

static func record(realm:Dictionary,key:String)->void:
	if not realm.has("accessSeconds"):realm.accessSeconds={}
	realm.accessSeconds["cereal" if key in CEREALS else key]=WINDOW

static func available(realm:Dictionary,category:String,age:int)->Array:
	var access:Dictionary=realm.get("accessSeconds",{})
	return choices(category,age).filter(func(key):return float(access.get(key,0))>0.)

# Divide an actual meal among accessible foods. Leftovers still use the
# standard food routine, so variety never consumes a second meal.
static func meal(stock:Dictionary,amount:float,realm:Dictionary,market:bool)->float:
	Aside.breathe()
	if amount<=0.:return 0.
	var keys:Array=[]
	var cereal:=""
	for key:String in ECONOMY.data.food_keys:
		if float(stock.get(key,0))<=.00001:continue
		if key in CEREALS:
			if cereal=="" or stock[key]>stock[cereal]:cereal=key
		elif key in DATA.data.food_varieties:keys.append(key)
	if cereal!="":keys.append(cereal)
	if keys.is_empty():return 0.
	if not market:
		keys.sort_custom(func(a,b):return stock[a]>stock[b])
		keys.resize(1)
	var share:=amount/keys.size()
	var served:=0.
	for key:String in keys:
		var factor:float=ECONOMY.data.food_nutrition[key]
		var taken:=minf(float(stock[key]),share/factor)
		stock[key]-=taken
		served+=taken*factor
		if taken*factor>=share*.25:record(realm,key)
	return served

static func open(b:Dictionary)->bool:
	return b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false) and not b.get("virtual",false) and float(b.get("assigned",0))>=.25

static func tick(city:Dictionary,age:int,dt:float,snapshot:Dictionary)->void:
	Aside.breathe()
	var realm:Dictionary=city.economy.realms[city.team]
	var access:Dictionary=realm.get("accessSeconds",{})
	for key in access.keys():
		access[key]-=dt
		if access[key]<=0.:access.erase(key)
	if not snapshot.get("market",false) or realm.pop<=0:return
	var stock:Dictionary=realm.resources
	var serving:=float(realm.pop)*.02*dt/60.
	for group in [DATA.data.luxuries,DATA.data.fabrics,EXTRAS]:
		for key:String in group:
			if not eligible(key,age) or float(stock.get(key,0))<serving:continue
			stock[key]-=serving
			record(realm,key)

# Small regional harvests and secondary processing lines. Run once per
# simulation minute, independent of which settlement is on screen.
static func produce(city:Dictionary,age:int,dt:float,buildings:Array,capacity:float,climate:="")->void:
	Aside.breathe()
	city.marketClock=float(city.get("marketClock",0.))+dt
	if city.marketClock<60.:return
	var cycles:=floori(city.marketClock/60.)
	city.marketClock=fmod(city.marketClock,60.)
	var shops:Dictionary={}
	var origins:Dictionary={}
	for b:Dictionary in buildings:
		if not open(b) or b.get("shopClosed",false) or int(BUILD_AGE.data.age.get(b.type,0))>age:continue
		shops[b.type]=int(shops.get(b.type,0))+1
		if age>=3 and b.has("villageSource"):
			if not origins.has(b.type):origins[b.type]=[]
			origins[b.type].append(b.villageSource)
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var belt:=absf(float(city.get("r",0))/maxf(1,preload("res://scripts/campaign_grid.gd").ROWS-1)-.5)
	var region:=posmod(int(city.get("c",0)),3)
	if climate.is_empty():climate="cold" if belt>.30 else ("monsoon" if belt<.12 else "temperate")
	var harvest:={"cold":"nuts","dry":"dates","monsoon":"bananas","wet":"honey","temperate":"grapes"}
	var orchard:={"cold":"nuts","dry":"olives","monsoon":"bananas","wet":"grapes","temperate":["olives","grapes","nuts"][region]}
	var products:Dictionary={"forester":"honey","farm":harvest.get(climate,"grapes"),"orchard":orchard.get(climate,"grapes"),"pasture":"milk"}
	if climate=="cold":products.quarry="amber"
	if climate in ["monsoon","dry","wet"]:
		products.vegetable_garden=["pepper","ginger","cotton"][region]
		products.spice_garden=["cloves","cinnamon","cane"][region]
		products.coffee_farm="tea"
	harvest_region(city,age,stock,products,shops,origins,cycles,capacity,1.)
	if age>=3:
		review_businesses(city,shops,products,age)
		# Before plantation-scale farming, warm gardens can supply the
		# medieval spice trade and Renaissance drinks in small lots.
		if climate in ["wet","monsoon"]:
			var early:={"orchard":["cloves","cinnamon","cane"][region]}
			if age>=4:early.vegetable_garden=["cocoa","tea","coffee"][region]
			harvest_region(city,age,stock,early,shops,origins,cycles,capacity,.5)
			for site:String in early:
				if shops.has(site):city.marketSpecialties[early[site]]=site
	for product:String in LINES:
		var line:Array=LINES[product]
		if not eligible(product,age) or city.get("pausedLines",{}).get(product,false):continue
		var workplaces:=0
		for site:String in works(product):workplaces+=int(shops.get(site,0))
		if workplaces==0:continue
		var material:String=line[0]
		# Reserve actual meals across the basket. Keeping a separate tenth
		# of the whole population in each fruit made a large city's winery
		# permanently idle even with a cellar full of other food.
		var keep:=maxf(0.,float(stock.get(material,0))-Taxes.export_limit(city,material))
		var count:=minf(16.-float(stock.get(product,0)),minf(cycles*float(workplaces),floorf((float(stock.get(material,0))-keep)/line[2])))
		if product in ECONOMY.data.food_keys and material not in ECONOMY.data.food_keys:
			var held:=0.
			for food:String in ECONOMY.data.food_keys:held+=float(stock.get(food,0))
			count=minf(count,capacity-held)
		if count<=0:continue
		stock[material]-=count*float(line[2])
		stock[product]=float(stock.get(product,0))+count
	# Master-made gear and fine household goods from the same workshops.
	Fine.produce(city,age,cycles,shops,stock)


static func harvest_region(city:Dictionary,age:int,stock:Dictionary,harvests:Dictionary,shops:Dictionary,origins:Dictionary,cycles:int,capacity:float,scale:float)->void:
	for building:String in harvests:
		var good:String=harvests[building]
		if not shops.has(building) or not eligible(good,age):continue
		var yield_per_shop:=scale*float(cycles)*(2. if good in ["grapes","milk","honey","olives"] else 1.)
		# Remote harvests occupy village storage and travel in actual
		# freight. Do not copy their output directly into the city as well.
		var local:=int(shops[building])
		for origin:String in origins.get(building,[]):
			var ctx:Dictionary=city.get("districts",{}).get(origin,{})
			if not ctx.has("village"):continue
			local-=1
			if ctx.get("outpost",{}).get("held",false):continue
			var store:Dictionary=ctx.villageStore
			var left:=float(ctx.village.limit)
			for quantity in store.values():left-=float(quantity)
			if left<=0.:continue
			if store.is_empty():ctx.lastCollection=ctx.economy.time
			store[good]=float(store.get(good,0))+minf(left,yield_per_shop)
		var add:=minf(24.-float(stock.get(good,0)),float(local)*yield_per_shop)
		if good in ECONOMY.data.food_keys:
			var used:=0.
			for food:String in ECONOMY.data.food_keys:used+=float(stock.get(food,0))
			add=minf(add,capacity-used)
		if add>0:stock[good]=float(stock.get(good,0))+add
