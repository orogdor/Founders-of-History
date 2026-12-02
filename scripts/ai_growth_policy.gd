extends RefCounted
## Demand gates shared by ordinary town construction and rural expansion.
const Economy=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const EDUCATION=["study","scriptorium","library","school","academy","university","monastery","observatory","public_school","high_school","polytechnic","laboratory"]
const BASIC=["well","hunter","fisher","farm","lumber","quarry","claypit","saw","mill","bakery","forester","warehouse","cellar","market"]
const CIVIC=["inn","trade_yard","guildhall","chapel","infirmary","road_depot"]
const MILITARY=["barracks","archery","stable","crossbow_range","siegeworkshop","armor_workshop"]

static func housing_buffer(pop:float)->float:
	return clampf(pop*.1,2.,4.)

static func needs_housing(buildings:Array,pop:float)->bool:
	return Economy.housing_capacity(buildings)<pop+housing_buffer(pop)

static func minimum_population(type:String)->float:
	if type in ["well","hunter","fisher","farm","lumber","quarry","claypit","house"]:return 0.
	if type in ["saw","mill","bakery","forester","market","warehouse","cellar"]:return 6.
	if type in EDUCATION:return 6. if type in ["study","scriptorium","library"] else 18.
	if type in MILITARY:return 10. if type=="barracks" else 16. if type=="archery" else 26.
	if type in CIVIC:return 14. if type in ["infirmary","road_depot"] else 22.
	if type in ["railstation","airfield","autofactory","laboratory","polytechnic"]:return 38.
	return 10.

static func workload(buildings:Array,stock:Dictionary)->float:
	var jobs:=0.
	for b:Dictionary in buildings:
		if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
		var data:Dictionary=Economy.DATA.data.buildings.get(b.type,{})
		var wanted:=minf(float(data.get("workers",0)),float(b.get("workerLimit",data.get("workers",0))))
		if wanted<=0:continue
		var output:=str(data.get("out",""))
		var stored:=Economy.food_storage_total(stock) if output in Economy.DATA.data.food_keys else float(stock.get(output,0))
		if b.get("ready",false) and not output.is_empty() and stored>=Economy.storage_limit(buildings,output)*.9:continue
		# Older educational buildings remain useful occasionally, but are not
		# all full-time employers while their replacement is operating.
		jobs+=wanted*.5 if b.type in EDUCATION else wanted
	return jobs

static func can_develop(type:String,city:Dictionary,foundation:Array=[],priority:=0.)->bool:
	var buildings:Array=city.economy.buildings;var realm:Dictionary=city.economy.realms[int(city.team)];var pop:=float(realm.pop);var stock:Dictionary=realm.resources
	if type=="house":return needs_housing(buildings,pop)
	if type in foundation:return true
	if pop<minimum_population(type):return false
	var food:=Needs.food_total(stock);var water:=float(stock.get("water",0))
	# A shortage may justify its actual production chain; it cannot justify
	# a parade of staffed prestige buildings while basic supply is failing.
	if (food<pop*2. or water<pop*1.3) and type not in BASIC:return false
	if type in EDUCATION:
		var existing:=0
		for b:Dictionary in buildings:
			if b.type in EDUCATION and float(b.get("hp",0))>0 and not b.get("disabled",false):existing+=1
		if existing>=1+floori(maxf(0,pop-24.)/24.):return false
	if type in BASIC or priority>=200.:return true
	var need:=float(Economy.DATA.data.buildings.get(type,{}).get("workers",0))
	return workload(buildings,stock)+need<=maxf(8.,pop*1.25)

static func source_staffed(type:String,buildings:Array)->bool:
	var required:=float(Economy.DATA.data.buildings.get(type,{}).get("workers",0))
	for b:Dictionary in buildings:
		if b.type==type and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false):
			var status:=str(b.get("status",""))
			if "pole ligipääsetavat" in status or "maardla puudub" in status or "ammend" in status:continue
			if float(b.get("assigned",required))<required*.65:return false
	return true
