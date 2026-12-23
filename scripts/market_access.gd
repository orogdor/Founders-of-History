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

static func works(product:String)->Array:
	var sites:=[LINES[product][1]]
	if EARLY_WORKS.has(product):sites.append(EARLY_WORKS[product])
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
	for b:Dictionary in buildings:
		if open(b):shops[b.type]=int(shops.get(b.type,0))+1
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
	for building:String in products:
		var good:String=products[building]
		if not shops.has(building) or not eligible(good,age):continue
		var add:=minf(24.-float(stock.get(good,0)),float(shops[building])*cycles*(2. if good in ["grapes","milk","honey","olives"] else 1.))
		if good in ECONOMY.data.food_keys:
			var used:=0.
			for food:String in ECONOMY.data.food_keys:used+=float(stock.get(food,0))
			add=minf(add,capacity-used)
		if add>0:stock[good]=float(stock.get(good,0))+add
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
