extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Demand gates shared by ordinary town construction and rural expansion.
const Economy=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const EDUCATION=["study","scriptorium","library","school","academy","university","monastery","observatory","public_school","high_school","polytechnic","laboratory"]
const BASIC=["well","hunter","fisher","farm","lumber","quarry","claypit","saw","mill","bakery","forester","warehouse","cellar","market"]
const LOCAL_SUPPLY=["dock","harbor","barracks","archery","tinmine","coppermine","bronze_foundry","tannery","weaver","tailor","flax_farm","trading_post","vegetable_garden","orchard","pasture","dairy","inn","trade_yard"]
const CIVIC=["inn","trade_yard","guildhall","chapel","infirmary","road_depot"]
const MILITARY=["barracks","archery","stable","crossbow_range","siegeworkshop","armor_workshop"]

const MASONRY_TOWN_POPULATION:=24

static func bronze_town(state:Dictionary,city:Dictionary)->bool:
	var team:=int(city.team)
	return team<state.get("ages",[]).size() and int(state.ages[team])==1 and float(city.economy.realms[team].pop)>=MASONRY_TOWN_POPULATION

const MASONRY_STOCK:={"stone":44.,"cutstone":14.}

# Large towns founded after Bronze still need their first curtain. Keep the
# research deadline Bronze-only, and retire the priority before modern forts.
static func masonry_town(state:Dictionary,city:Dictionary)->bool:
	var team:=int(city.team)
	return team<state.get("ages",[]).size() and int(state.ages[team]) in [1,2,3] and float(city.economy.realms[team].pop)>=MASONRY_TOWN_POPULATION

static func needs_masonry(state:Dictionary,city:Dictionary)->bool:
	return masonry_town(state,city) and not city.get("bronzeStoneCurtain",false)

static func housing_buffer(pop:float)->float:
	return clampf(pop*.1,2.,4.)

static func needs_housing(buildings:Array,pop:float)->bool:
	return Economy.housing_capacity(buildings)<pop+housing_buffer(pop)

# Families can leave shared quarters once they can afford their own home.
# Keep the number of offers tied to both population and household demand.
static func independent_home(city:Dictionary)->bool:
	Aside.breathe()
	var accounts:Dictionary=city.get("familyAccounts",{})
	var realm:Dictionary=city.economy.realms[int(city.team)]
	var pop:=float(realm.pop)
	if pop<10. or accounts.size()<4:return false
	var owners:Dictionary={}
	var houses:=0
	for b:Dictionary in city.economy.buildings:
		if b.type!="house" or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		houses+=1
		if b.has("ownerFamily"):owners[str(b.ownerFamily)]=true
	# Let the last solvent family leave shared quarters too. A larger
	# town can support smaller households, but never build past actual demand.
	var target:=mini(accounts.size(),floori(pop/(2.5 if pop>=24. else 3.5)))
	if houses>=target:return false
	for family in accounts:
		if not owners.has(str(family)) and float(accounts[family].get("gold",0))-float(accounts[family].get("housingDebt",0))>=18.:return true
	return false

static func minimum_population(type:String)->float:
	if type in ["well","hunter","fisher","farm","lumber","quarry","claypit","house"]:return 0.
	if type in ["saw","mill","bakery","forester","market","warehouse","cellar"]:return 6.
	if type in EDUCATION:return 6. if type in ["study","scriptorium","library"] else 18.
	if type in MILITARY:return 10. if type=="barracks" else 16. if type=="archery" else 26.
	if type in CIVIC:return 14. if type in ["infirmary","road_depot"] else 22.
	if type in ["railstation","airfield","autofactory","laboratory","polytechnic"]:return 38.
	return 10.

static func workload(buildings:Array,stock:Dictionary)->float:
	Aside.breathe()
	var jobs:=0.
	var stores:=Economy.storage_counts(buildings)
	for b:Dictionary in buildings:
		if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
		var data:Dictionary=Economy.DATA.data.buildings.get(b.type,{})
		var wanted:=minf(float(data.get("workers",0)),float(b.get("workerLimit",data.get("workers",0))))
		if wanted<=0:continue
		var output:=str(data.get("out",""))
		var stored:=Economy.food_storage_total(stock) if output in Economy.DATA.data.food_keys else float(stock.get(output,0))
		if b.get("ready",false) and not output.is_empty() and stored>=Economy.storage_limit_for_counts(stores,output)*.9:continue
		# Older educational buildings remain useful occasionally, but are not
		# all full-time employers while their replacement is operating.
		jobs+=wanted*.5 if b.type in EDUCATION else wanted
	return jobs

static func can_develop(type:String,city:Dictionary,foundation:Array=[],priority:=0.)->bool:
	Aside.breathe()
	var buildings:Array=city.economy.buildings;var realm:Dictionary=city.economy.realms[int(city.team)];var pop:=float(realm.pop);var stock:Dictionary=realm.resources
	if type=="house":return (priority>=400. and type in foundation) or needs_housing(buildings,pop) or independent_home(city)
	if type in foundation:return true
	if pop<minimum_population(type):return false
	var food:=Needs.food_total(stock);var water:=float(stock.get("water",0))
	# A shortage may justify its actual production chain; it cannot justify
	# a parade of staffed prestige buildings while basic supply is failing.
	if type not in BASIC and (food<pop*2. or water<pop*1.3):
		# Households fetching nearby water have a reliable drinking source,
		# but that does not give industrial recipes free stored water.
		var nearby:bool=city.get("waterFetchV267",false) and not city.get("waterFetchFarV280",false)
		if type not in LOCAL_SUPPLY or (water<pop*1.3 and not nearby) or realm.get("waterShortage",false):return false
		if food<pop*Economy.MEAL or realm.get("foodShortage",false):return false
	if type in EDUCATION:
		var existing:=0
		for b:Dictionary in buildings:
			if b.type in EDUCATION and float(b.get("hp",0))>0 and not b.get("disabled",false):existing+=1
		if existing>=1+floori(maxf(0,pop-24.)/24.):return false
	if type in ["trading_post","taberna","merchant_house","inn"] and pop>=14.:
		var venues:=0
		for b:Dictionary in buildings:
			if b.type in ["trading_post","taberna","merchant_house","inn"] and float(b.get("hp",0))>0:venues+=1
		if venues<floori(pop/12.) and city.get("familyAccounts",{}).size()>=4:return true
	if type in BASIC or priority>=200.:return true
	var need:=float(Economy.DATA.data.buildings.get(type,{}).get("workers",0))
	return workload(buildings,stock)+need<=maxf(8.,pop*1.25)

static func source_staffed(type:String,buildings:Array)->bool:
	var required:=float(Economy.DATA.data.buildings.get(type,{}).get("workers",0))
	for b:Dictionary in buildings:
		if b.type==type and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false):
			var status:=str(b.get("status",""))
			if "accessible raw materials" in status or "deposit is exhausted" in status:continue
			if float(b.get("assigned",required))<required*.65:return false
	return true

# The metal a rival's barracks need for soldiers of its own era.
static func arms_metal(city:Dictionary,age:int)->Dictionary:
	if age<1:return {}
	for b:Dictionary in city.economy.buildings:
		if b.type in ["barracks","archery","crossbow_range","siegeworkshop","armor_workshop"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.:
			if age>=6:return {"steel":24.,"machines":6.,"fuel":12.,"vehicles":2.,"weapons":8.}
			if age==5:return {"steel":18.,"gunpowder":14.,"machines":2.}
			if age==4:return {"iron":19.,"gunpowder":12.,"weapons":6.}
			if age==3:return {"iron":14.,"weapons":9.}
			return {"bronze":12.} if age==1 else {"bronze":6.,"iron":12.}
	return {}
