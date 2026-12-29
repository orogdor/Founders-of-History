class_name CityNeeds
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const DATA:=preload("res://data/city_needs.json")
const ECONOMY:=preload("res://data/economy.json")
const Rations=preload("res://scripts/food_rations.gd")
const Access=preload("res://scripts/market_access.gd")
const Taxes=preload("res://scripts/trade_policy.gd")
const Clothing=preload("res://scripts/clothing_economy.gd")

const Civic=preload("res://scripts/civic_catalog.gd")
const AMENITIES:={"square":1.5,"play":1.,"music":.75,"game":.75,"garden":.5,"seat":.25,"lamp":.25}
const VISITS:={"square_chat":"square","fire_chat":"square","show_goods":"square",
	"play_table":"game","garden_visit":"garden","relax":"seat","hoop_toss":"play",
	"skittles":"play","ball_kick":"play","cheer":"play","clap":"music",
	"drum":"music","lyre":"music","dulcimer":"music","psaltery":"music","piano":"music"}

# Count each amenity once across the entire town. Sample the shared simulation
# instead of rendered actors. A quarter of residents participating earns +1.
static func town_life(city:Dictionary, now:float)->float:
	Aside.breathe()
	var present:Dictionary={}
	var points:=0.
	var sites:Array=city.get("districts",{}).values()
	sites.append(city)
	for site:Dictionary in sites:
		for item:Dictionary in Civic.entries(site):
			if not AMENITIES.has(item.kind) or present.has(item.kind) or not Civic.ready(item,now):continue
			present[item.kind]=true
			points+=AMENITIES[item.kind]
	if points==0.:return 0.
	var people:Array=city.get("residentLife",{}).get("people",[])
	var visitors:=0
	for person:Dictionary in people:
		var action:String=person.get("activity","")
		var venue:String=VISITS.get(action,"")
		if present.has(venue) or (action=="relax" and present.has("square")):
			visitors+=1
	return points+minf(1.,4.*visitors/maxi(1,people.size()))

static func food_total(stock: Dictionary) -> float:
	var total:=0.0
	for key in ECONOMY.data.food_nutrition:total+=maxf(0,float(stock.get(key,0)))*float(ECONOMY.data.food_nutrition[key])
	return total

static func family_meals(city:Dictionary)->float:
	var amount:=0.
	for wallet:Dictionary in city.get("familyAccounts",{}).values():
		amount+=food_total(wallet.get("goods",{}))
	return amount

# Each occupied home draws on its owner's goods, then on its own deliveries.
# A shop's stock cannot feed the whole town. If one family owns several homes,
# the last partial minute of provisions follows consume_households' order.
static func food_demand(city:Dictionary,homes:Array)->Array:
	var accounts:Dictionary=city.get("familyAccounts",{})
	var rates:={}
	for home:Dictionary in homes:
		var owner:=str(home.building.get("ownerFamily",""))
		if accounts.has(owner):
			rates[owner]=float(rates.get(owner,0.))+float(home.occupants)*Rations.PER_RESIDENT_MINUTE
	var whole:={}
	var partial:={}
	for owner:String in rates:
		var meals:=food_total(accounts[owner].get("goods",{}))
		whole[owner]=floorf(meals/rates[owner])
		partial[owner]=meals-whole[owner]*rates[owner]
	var demand:=[]
	var immediate:=0.
	for home:Dictionary in homes:
		var rate:=float(home.occupants)*Rations.PER_RESIDENT_MINUTE
		var owner:=str(home.building.get("ownerFamily",""))
		var meals:=maxf(0.,float(home.building.get("foodHeld",0.)))
		if rates.has(owner):
			var last:=minf(rate,partial[owner])
			partial[owner]-=last
			meals+=whole[owner]*rate+last
		if meals>0.:demand.append([meals/rate,rate])
		else:immediate+=rate
	demand.sort_custom(func(a,b):return a[0]<b[0])
	if immediate>0.:demand.push_front([0.,immediate])
	return demand

# As each pantry runs out, its household starts drawing from public stores.
# The first unmet meal ends the estimate, even if another home has a surplus.
static func minutes_to_shortage(public_meals:float,household:Dictionary)->float:
	var rate:=0.
	var previous:=0.
	for row:Array in household.foodDemand:
		var time:=float(row[0])
		var used:=(time-previous)*rate
		if used>public_meals:return previous+public_meals/rate
		public_meals-=used
		previous=time
		rate+=float(row[1])
	return previous+public_meals/rate if rate>0. else 0.

# One snapshot per city simulation tick, not once per producing building.
# Pantry quantities are already meal equivalents, unlike raw grain/flour.
static func household_snapshot(city:Dictionary)->Dictionary:
	Aside.breathe()
	var result:Dictionary={"food":0.,"water":0.,"services":0,"capacity":4.}
	var services:Dictionary={}
	var home_comfort:=0.
	var occupied:=0.
	var recreation:=0.
	var market:=false
	var pop:=maxf(1.,float(city.economy.realms[city.team].get("pop",0)))
	var remaining:=maxf(0.,pop-4.)
	var buildings:Array=city.economy.buildings.duplicate()
	for district:Dictionary in city.get("districts",{}).values():buildings.append_array(district.get("economy",{}).get("buildings",[]))
	for b:Dictionary in buildings:
		if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		if b.type=="house":
			result.food+=maxf(0,float(b.get("foodHeld",0)));result.water+=maxf(0,float(b.get("waterHeld",0)))
			if not preload("res://scripts/property_fittings.gd").sleeping(b):continue
			var beds:=preload("res://scripts/property_fittings.gd").house_capacity(b)
			var guests:=minf(remaining,beds)
			occupied+=guests;remaining-=guests;home_comfort+=guests*float(b.get("fixtureComfort",0))*(0.8+0.02*float(b.get("designQuality",10)))
			result.capacity+=beds
		if not b.get("disabled",false) and float(b.get("assigned",0))>=.25 and b.type in ["inn","taberna","chapel","monastery","infirmary","market","trading_post","merchant_house"]:services[b.type]=true
		if b.get("disabled",false) or float(b.get("assigned",0))<.25:continue
		if b.type in ["market","trading_post","merchant_house"]:market=true
		if b.type in preload("res://scripts/property_fittings.gd").REST:recreation=maxf(recreation,float(b.get("fixtureComfort",0))/preload("res://scripts/property_fittings.gd").COMFORT_LEVELS)
	result.foodDemand=food_demand(city,Rations.household_occupancy(buildings,pop))
	result.market=market
	result.furnishings=home_comfort/(preload("res://scripts/property_fittings.gd").COMFORT_LEVELS*maxf(1.,occupied))
	result.recreation=recreation
	result.services=mini(3,services.size())
	return result

static func calculate(city: Dictionary,age: int) -> Dictionary:
	Aside.breathe()
	var realm: Dictionary=city.economy.realms[city.team]
	var stock: Dictionary=realm.resources
	var threshold:=maxf(0.5,float(realm.get("pop",3))*0.1)
	var need: Dictionary=DATA.data.needs[clampi(age,0,6)]
	var foods:=Access.available(realm,"food",age)
	var fabrics:=Access.available(realm,"fabric",age)
	var luxuries:=Access.available(realm,"luxury",age)
	var missing:=maxi(0,int(need.food)-foods.size())+maxi(0,int(need.fabric)-fabrics.size())+maxi(0,int(need.luxury)-luxuries.size())
	var extra:=maxi(0,foods.size()-int(need.food))+maxi(0,fabrics.size()-int(need.fabric))+maxi(0,luxuries.size()-int(need.luxury))
	var water_fetch: bool=city.get("waterFetchV267",false)
	var far: bool=city.get("waterFetchFarV280",false)
	var household:Dictionary=city.get("wellbeingHouseholds",{})
	if not household.has("foodDemand"):household=household_snapshot(city)
	var pop:=maxf(1.,float(realm.get("pop",3)))
	var food_minutes:=minutes_to_shortage(food_total(stock),household)
	var water_minutes:=(maxf(0,float(stock.get("water",0)))+float(household.water))/(pop*float(realm.get("waterPerPerson",.45)))
	var food_security:=clampf(food_minutes/2.,0,1)
	var water_security:=maxf(clampf(water_minutes/2.,0,1),(.65 if far else .85) if water_fetch else 0.)
	var housing:=clampf(float(household.capacity)/pop,0,1)
	var employment:=clampf(float(realm.get("employed",pop))/pop,0,1)
	var diet:=minf(1.,float(foods.size())/maxf(1,float(need.food)))
	var comfort:=1. if int(need.luxury)==0 else minf(1.,float(luxuries.size())/float(need.luxury))
	var textile:=1. if int(need.fabric)==0 else minf(1.,float(fabrics.size())/float(need.fabric))
	var clothing:=Clothing.summary(city,pop)
	var extras:=0.
	for key in Access.EXTRAS:
		if realm.get("accessSeconds",{}).has(key):extras+=1.
	var local_luxury:=minf(4.,extras*1.5)+(1. if age==2 and fabrics.size()>2 else 0.)
	var pressure:=(Taxes.rate(city,"household")-Taxes.DEFAULTS.household)*85.
	var leisure:=float(city.get("townLifeScore",0.)) if city.has("townLifeScore") else town_life(city,city.get("reviewTime",0.))
	var target:=clampf(leisure+26*food_security+18*water_security+14*housing+13*diet+8*comfort+4*textile+6*employment-pressure+8*float(household.get("furnishings",0))+4*float(household.get("recreation",0))+local_luxury+float(household.services)+float(clothing.happiness)+float(city.get("wallProtection",{}).get("happiness",0)),0,100)
	target=clampf(target-float(city.get("warWeariness",0))-float(city.get("illness",0))-preload("res://scripts/water_supply.gd").discontent(city)+preload("res://scripts/great_works.gd").happiness(city)+(5. if float(city.get("celebrationUntil",0))>float(city.get("reviewTime",0)) else 0.),0.,100.)
	var together:=5. if city.get("townPolicy","") in ["supper","festival"] else 0.
	if city.has("brushFire") and city.get("townPolicy","")!="shelter":target-=5.
	target=clampf(target+together+clampf(float(city.get("councilTrust",0)),0.,4.),0.,100.)
	if missing>0:target=minf(target,89.-minf(10.,missing*2.)-maxf(0.,pressure))
	# Luxury never cancels hunger, thirst or lack of a home.
	if food_minutes<.25 or realm.get("foodShortage",false):target=minf(target,40.)
	if (water_minutes<.25 and not water_fetch) or realm.get("waterShortage",false):target=minf(target,35.)
	if housing<.75:target=minf(target,55.)
	var happiness:=clampf(float(city.get("wellbeing",{}).get("happiness",target)),0,100)
	var productivity:=clampf(.62+happiness*.005,0.62,1.12)*((.85 if far else .95) if water_fetch else 1.)
	return {"town_life":leisure,"need":need,"foods":foods,"fabrics":fabrics,"luxuries":luxuries,"threshold":threshold,"missing":missing,"extra":extra,"waterFetch":water_fetch,"waterFar":far,"productivity":productivity,"happiness":happiness,"happiness_target":target,"happiness_growth":clampf(.5+happiness*.0075,.5,1.25),"food_minutes":food_minutes,"water_minutes":water_minutes,"housing":housing,"employment":employment,"diet":diet,"comfort":comfort,"clothing":clothing}

static func needs_well(needs: Dictionary) -> bool:
	return float(needs.water_minutes)<2. and not needs.waterFetch

static func next_improvement(needs: Dictionary,age: int,known: Variant=null) -> String:
	Aside.breathe()
	if float(needs.food_minutes)<2.:
		return "Secure food. Raise food production or bring goods from another settlement."
	if needs_well(needs):
		if known is Array and "water" not in known:
			return "Secure drinking water. Research Wells and water, then build a well."
		return "Secure drinking water. Choose a reachable spot for a well."
	if float(needs.housing)<1.:
		return "Build homes so every resident has a home."
	if needs.foods.size() < int(needs.need.food):
		return TranslationServer.translate("Supply more kinds of food through the market.")
	if needs.fabrics.size()<int(needs.need.fabric):
		return TranslationServer.translate("Supply the market with different clothing materials.")
	if needs.luxuries.size() < int(needs.need.luxury):
		var available := PackedStringArray()
		for key in DATA.data.luxuries:
			if key in needs.luxuries or (key!="pottery" and int(DATA.data.goods[key].age)>age):continue
			available.append(TranslationServer.translate(ECONOMY.data.resource_names.get(key,key)))
		if not available.is_empty():
			return "Residents want luxury goods. Produce or import, for example, %s." % String(", ").join(available.slice(0,3))
	if float(needs.employment)<.7:
		return "Work is scarce. Check the labour allocation and pause production that has no stock."
	return ""

static func consume_luxuries(city: Dictionary,age: int,dt: float,now:float=-1.) -> void:
	Aside.breathe()
	if dt<=0:return
	var realm: Dictionary=city.economy.realms[city.team]
	if now<0. or now>=float(city.get("nextTownLifeScore",0.)) or city.get("scoreRevision",-1)!=city.get("publicRevision",0):
		city.townLifeScore=town_life(city,now if now>=0. else float(city.get("reviewTime",0.)))
		city.nextTownLifeScore=now+10.
		city.scoreRevision=city.get("publicRevision",0)
	city.wellbeingHouseholds=household_snapshot(city)
	Access.tick(city,age,dt,city.wellbeingHouseholds)
	var needs:=calculate(city,age)
	var old:=float(city.get("wellbeing",{}).get("happiness",needs.happiness_target))
	# A short delivery gap should not instantly turn the entire town unhappy.
	var score:=lerpf(old,float(needs.happiness_target),1.-exp(-dt/120.))
	city.wellbeing={"version":1,"happiness":score,"target":needs.happiness_target,"foodMinutes":needs.food_minutes,"waterMinutes":needs.water_minutes,"diet":needs.diet,"comfort":needs.comfort,"employment":needs.employment}
	realm.happiness=score
