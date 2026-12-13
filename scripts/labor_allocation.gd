class_name LaborAllocation
extends RefCounted
const Econ=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Policy=preload("res://scripts/city_policy.gd")
const LandMarket=preload("res://scripts/land_market.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const IMPLEMENTED:=["civic_watch_house","story_circle","theater","hunter","fisher","well","lumber","quarry","study","farm","saw","mill","bakery","warehouse","forester","mine","coppermine","tinmine","claypit","gem_mine","oilwell","pottery_kiln","mason","bronze_foundry","cartwright","coal","smelter","smith","scriptorium","library","academy","vegetable_garden","orchard","dairy","spice_garden","coffee_farm","flax_farm","silk_farm","dye_garden","cocoa_farm","rubber_farm","weaver","tailor","tannery","jeweler","silk_weaver","perfumery","chocolatier","electronics_factory","market","merchant_house","trading_post","taberna","pasture","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory","printer","nitrate","powdermill","steelworks","engineworks","refinery","powerplant","autofactory","watermill","windmill","guildhall","master_workshop","armor_workshop","infirmary","inn","railstation","airfield","siegeworkshop","watchtower","stonetower","keep","gatehouse","trade_yard","harbor","dock"]

const FOUNDATION=["well","hunter","fisher","lumber","quarry","saw","house","study","mine","coal","smelter","smith","farm","pasture","forester","bronze_foundry","coppermine","tinmine"]
const HISTORIC_SERVICES=["trading_post","taberna"]

static func priority(b: Dictionary,food_critical: bool,water_critical: bool,shortages: Dictionary,scarce_wood: bool,stock: Dictionary) -> int:
	var type: String=b.type
	if food_critical and type in ["hunter","fisher","bakery","farm","pasture"]:return 171
	if water_critical and type=="well":return 169
	if type=="mason" and float(stock.get("cutstone",0))<75 and float(stock.get("stone",0))>=4:return 123
	if type=="forester" and (scarce_wood or float(stock.get("wood",0))<70):return 159
	if float(shortages.get("bronze",0))>0:
		if type=="bronze_foundry":return 157
		if type=="coppermine" and float(stock.get("copper",0))<12:return 155
		if type=="tinmine" and float(stock.get("tin",0))<12:return 154
	if float(shortages.get("weapons",0))>0:
		if type=="smith":return 156
		if type=="smelter" and float(stock.get("iron",0))<15:return 153
		if type=="mine" and float(stock.get("ore",0))<15:return 150
		if type=="coal" and float(stock.get("coal",0))<15:return 149
	if float(shortages.get("machines",0))>0:
		if type=="engineworks":return 24 if float(stock.get("steel",0))<3 or float(stock.get("plank",0))<2 else 165
		if type=="steelworks":return 24 if float(stock.get("iron",0))<5 or float(stock.get("coal",0))<3 else 154
		if type=="smelter":return 23 if float(stock.get("ore",0))<3 or float(stock.get("coal",0))<2 else 151
		if type=="mine" and float(stock.get("ore",0))<28:return 149
		if type=="coal" and float(stock.get("coal",0))<25:return 23 if float(stock.get("wood",0))<4 else 149
		if type=="lumber" and float(stock.get("wood",0))<35:return 155
		if type=="saw" and float(stock.get("plank",0))<24:return 151
	if float(shortages.get("steel",0))>0:
		if type=="steelworks":return 24 if float(stock.get("iron",0))<5 or float(stock.get("coal",0))<3 else 161
		if type=="smelter":return 23 if float(stock.get("ore",0))<3 or float(stock.get("coal",0))<2 else 151
		if type=="mine" and float(stock.get("ore",0))<28:return 149
		if type=="coal" and float(stock.get("coal",0))<25:return 23 if float(stock.get("wood",0))<4 else 149
		if type=="lumber" and float(stock.get("wood",0))<35:return 155
	if float(shortages.get("iron",0))>0:
		if type=="smelter":return 24 if float(stock.get("ore",0))<3 or float(stock.get("coal",0))<2 else 151
		if type=="mine" and float(stock.get("ore",0))<28:return 149
		if type=="coal" and float(stock.get("coal",0))<25:return 23 if float(stock.get("wood",0))<4 else 149
		if type=="lumber" and float(stock.get("wood",0))<30:return 153
	if float(shortages.get("gunpowder",0))>0:
		if type=="powdermill":return 23 if float(stock.get("saltpeter",0))<3 or float(stock.get("coal",0))<2 else 153
		if type=="nitrate" and float(stock.get("saltpeter",0))<20:return 24 if float(stock.get("grain",0))<4 or float(stock.get("water",0))<2 else 150
		if type=="coal" and float(stock.get("coal",0))<20:return 23 if float(stock.get("wood",0))<4 else 148
		if type=="farm" and float(stock.get("grain",0))<15:return 143
	if float(shortages.get("plank",0))>0:
		if type=="saw":return 25 if scarce_wood else 154
		if type=="lumber":return 160 if scarce_wood else 108
	if float(shortages.get("bread",0))>0:
		if type in ["hunter","fisher","bakery","farm"]:return 157
		if type=="mill":return 139
	if type in ["hunter","fisher","farm","mill","bakery"]:return 100 if food_critical else 65
	if type=="well":return 95 if water_critical else 68
	if type in ["lumber","quarry"]:return 78
	if type=="civic_watch_house":return 32 if food_critical or water_critical else 120
	if type in ["watchtower","stonetower"]:return 30 if food_critical or water_critical else 74
	if type=="warehouse":return 38
	if type in ["market","merchant_house","trading_post"]:return 42
	if type in ["library","school","public_school","high_school","study","scriptorium","academy","university","observatory","polytechnic","laboratory"]:return 35 if food_critical or water_critical else 61
	if type in ["keep","gatehouse","infirmary"]:return 22 if food_critical else 72
	if type in ["story_circle","theater"]:return 17 if food_critical or water_critical else 58
	if type in ["guildhall","trade_yard","inn","taberna","monastery","chapel","siegeworkshop"]:return 20 if food_critical else 56
	if type=="forester":return 35
	if type=="saw":return 86 if float(stock.get("plank",0))<50 else 65
	if type in ["mine","coal","smelter","smith","printer","nitrate","powdermill","steelworks","engineworks","oilwell","refinery","powerplant","autofactory"]:return 55
	return 28

# The original allocator for the workplaces currently implemented by the port.
# Districts, military mobilization, training, AI priorities and later workplaces
# remain separate work. Fractions are deliberate: a worker represents a team.
static func allocate(state: Dictionary,city: Dictionary) -> void:
	var economy: Dictionary=city.economy
	if not city.get("districts",{}).is_empty():
		economy=city.economy.duplicate()
		var all_buildings:Array=[]
		for b in city.economy.buildings:
			if not b.get("virtual",false):all_buildings.append(b)
		for district in city.districts.values():
			for b in district.economy.buildings:
				if not b.get("virtual",false):all_buildings.append(b)
		economy.buildings=all_buildings
	var realm: Dictionary=economy.realms[city.team]
	var stock: Dictionary=realm.resources
	var dependents:=int(city.get("residentLife",{}).get("children",0))
	var budget:=maxf(0,float(realm.pop)-dependents)
	var scenario:Dictionary=state.get("uduoru",{})
	if not scenario.is_empty() and int(city.get("id",-2))==int(scenario.city) and int(city.team)==0:
		budget=maxf(0.,budget-float(scenario.get("reserved",0.)))
	if realm.get("needsShortage",realm.get("foodShortage",false) or realm.get("waterShortage",false)):budget=minf(budget,maxf(3,budget*0.75))
	var battle: Variant=state.get("battle")
	if battle is Dictionary and battle.get("civilianCityId")!=null and battle.get("civilianCityId")==city.get("id"):
		for unit in battle.get("squads",[]):
			if unit.get("civilian",false):budget=maxf(0,budget-1)
	var reserve_minutes:=0.
	if city.get("residentLife",{}).has("workPhases"):
		var local_hour:=fposmod(8.+float(state.get("time",0))/60.,24.)
		# Provision the next night before the last daytime shift finishes.
		reserve_minutes=clampf(local_hour-7.,0.,10.)+3. if local_hour<17. else fposmod(32.-local_hour,24.)
	var food_critical:=Needs.food_total(stock)<float(realm.pop)*maxf(2.5,reserve_minutes*.6)
	var water_critical: bool=(not city.get("waterFetchV267",false) or city.get("waterFetchFarV280",false)) and float(stock.get("water",0))<float(realm.pop)*maxf(2.,reserve_minutes*.45)
	var team:=int(city.team);var is_ai:=team>0;var wait: Variant=state.research[team].get("ageWait") if is_ai else null
	var ages:Array=state.get("ages",[])
	var age:=int(ages[team]) if team<ages.size() else 0
	var shortages: Dictionary=wait.get("missing",{}).duplicate(true) if wait is Dictionary else {}
	if is_ai:
		if age>=1 and float(stock.get("bronze",0))<12:shortages.bronze=12-float(stock.get("bronze",0))
		if age>=2 and float(stock.get("weapons",0))<12:shortages.weapons=12-float(stock.get("weapons",0))
	# A supplied sawmill can release a worker and leave logs for housing and the
	# unfinished curtain while the lumber crew replenishes the town's timber.
	var timber_reserve:=float(Econ.DATA.data.buildings.house.cost.wood)+2.*float(Econ.DATA.data.buildings.palisade.cost.wood)
	var enclosing:bool=city.get("stoneDefensePlanV166") is Dictionary and not city.get("perimeterIntegrity",{}).get("closed",false)
	# Keep enough logs for the first market and cellar after the wall closes.
	if age>=1 and float(realm.pop)>=10.:
		timber_reserve=maxf(timber_reserve,36.)
	var reserve_logs:bool=is_ai and (enclosing or (age>=1 and float(realm.pop)>=10.)) and float(stock.get("wood",0))<timber_reserve and float(stock.get("plank",0))>=24. and float(shortages.get("plank",0))<=0.
	var scarce_wood:=float(stock.get("wood",0))<(30 if float(shortages.get("plank",0))>0 else 12)
	var masonry:bool=is_ai and preload("res://scripts/ai_growth_policy.gd").needs_masonry(state,city)
	# A new Iron Age settlement cannot start its first home without clay.
	# Give its clay pit a share of labor until the starter materials are ready;
	# otherwise a sawmill can absorb every spare worker indefinitely.
	var first_home_clay:=false
	if is_ai and age==2 and preload("res://scripts/ai_growth_policy.gd").needs_housing(economy.buildings,float(realm.pop)):
		var has_home:bool=economy.buildings.any(func(b):return b.type=="house" and not b.get("virtual",false) and float(b.get("hp",0))>0.)
		var starter:Dictionary=preload("res://scripts/house_site_plans.gd").roman_cost(0,stock)
		first_home_clay=not has_home and float(stock.get("clay",0))<float(starter.get("clay",0))
	var entries: Array=[]
	var pending:=false
	for b in economy.buildings:
		if (not b.get("ready",false) and not b.get("disabled",false) and b.get("workerLimit",1)!=0) or (b.get("wallUpgradeV184")!=null and float(b.get("hp",0))>0):pending=true
		# A finished house or curtain has no workplace. Discard its former
		# construction assignment before filtering producers; otherwise saved
		# builders become phantom permanent jobs in resident/workforce queries.
		if b.get("ready",false) and not b.get("virtual",false):b.assigned=0.0;b.efficiency=0.0
		if b.type not in IMPLEMENTED or not b.get("ready",false):continue
		if b.get("disabled",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		if b.type == "pasture" and Policy.sheltering(city):continue
		var d: Dictionary=Econ.DATA.data.buildings[b.type]
		if b.type=="dock" and not b.get("harborOffice",false):continue
		var need: float=d.get("workers",0)
		var limit: float=b.get("workerLimit",need)
		var output: String=d.get("out","")
		var used: float=Econ.food_storage_total(stock) if output in Econ.DATA.data.food_keys else float(stock.get(output,0))
		var full:=not output.is_empty() and used>=Econ.storage_limit(economy.buildings,output)
		var idle: bool=b.type in ["study","scriptorium","library","academy","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory"] and state.research[city.team].get("active")==null
		if b.type=="saw" and reserve_logs:continue
		if b.type=="mason" and is_ai and age>=1 and float(stock.get("stone",0))<20. and float(stock.get("cutstone",0))>=24. and float(shortages.get("cutstone",0))<=0.:continue
		var inputs:Dictionary=d.get("input",{})
		# Match the production job's quote so a household that already has
		# wheat or flour can employ workers without using the city pantry.
		var supplied:=LandMarket.supply(city,b,inputs,false) if age in [1,2] and b.has("tenure") and not inputs.is_empty() else Econ.can_afford(stock,inputs)
		var want:=0.0 if full or idle or not supplied else maxf(0,minf(need,limit))
		if want<=0:continue
		var job_priority:=priority(b,food_critical,water_critical,shortages,scarce_wood,stock)
		if is_ai and not food_critical and not water_critical:
			var danger:=Watch.nearby_route(state,city)
			if not danger.is_empty() and b.type in [Watch.HOUSE,"watchtower","stonetower","gatehouse","keep"]:
				job_priority=maxi(job_priority,151 if int(danger.pressure)>4 else 126)
		if is_ai and b.type in FOUNDATION:job_priority+=60
		if first_home_clay and b.type=="claypit":job_priority=maxi(job_priority,215)
		if masonry and ((b.type=="mason" and float(stock.get("cutstone",0))<24.) or (b.type=="quarry" and float(stock.get("stone",0))<70.)):
			job_priority=maxi(job_priority,222)
		if not food_critical and not water_critical:
			job_priority += Policy.job_bonus(city, b.type)
		elif (food_critical and b.type in Policy.FOOD) or (water_critical and b.type=="well"):
			job_priority += 75
		if str(b.get("status","")).to_lower().contains("pole ligipääsetavat") or str(b.get("status","")).to_lower().contains("maardla puudub"):job_priority=9
		entries.append({"b":b,"need":need,"want":want,"priority":job_priority,"order":entries.size(),"builder":false})
	var builders: Dictionary={}
	if pending and float(city.get("builderCount",1))>0:
		var count: float=maxf(0.0,float(city.get("builderCount",1)))
		var build_priority := 210 if is_ai and (food_critical or water_critical) else 250 if is_ai else 90
		if not is_ai and Policy.priority(city)=="building":build_priority=155
		if Policy.priority(city)=="supplies" and not is_ai:build_priority=58
		entries.append({"b":builders,"need":count,"want":count,"priority":build_priority,"order":entries.size(),"builder":true})
	var training: Array=city.get("training",[])
	if not training.is_empty():
		var job: Dictionary=training[0]
		if not job.get("blocked",false) and float(job.get("progress",0))<float(job.get("total",0)):
			var want:=maxf(0.0,minf(1.0,float(job.get("workerLimit",1))))
			var training_priority := 151 if Policy.priority(city)=="defense" and not food_critical and not water_critical else 96
			entries.append({"b":job,"need":1.0,"want":want,"priority":training_priority,"order":entries.size(),"builder":false})
	entries.sort_custom(func(a,b):return a.order<b.order if a.priority==b.priority else a.priority>b.priority)
	var food_source:=false
	for e in entries:
		if not e.builder and e.b.get("type","") in ["hunter","fisher","bakery"] and not str(e.b.get("status","")).to_lower().contains("pole ligipääsetavat") and not str(e.b.get("status","")).to_lower().contains("maardla puudub"):food_source=true;break
	var jobs: Dictionary=city.get("basicJobs",{"berries":1,"wood":1,"stone":1})
	var berries_first := (food_critical and (not food_source or float(realm.pop)*.6>Needs.food_total(stock))) or Policy.priority(city)=="supplies"
	var emergency:=minf(1,minf(budget*0.4,maxf(0,float(jobs.get("berries",1))))) if berries_first else 0.0
	var remaining:=budget-emergency
	for e in entries:
		var essential: bool=e.builder or is_same(e.b,training[0] if not training.is_empty() else null) or e.b.get("type","") in FOUNDATION or (masonry and e.b.get("type","")=="mason") or (first_home_clay and e.b.get("type","")=="claypit")
		var portion:=minf(0.5,budget*.12) if e.builder and (food_critical or water_critical) else maxf(0.5,minf(0.8,budget*0.16)) if e.builder else 0.25 if essential else 0.0
		var starter:=portion if is_ai else 0.1 if wait is Dictionary else 0.25
		# A new shop can use spare labor during a shortage, without taking a
		# guaranteed quarter-worker away from essential provisioning.
		if (food_critical or water_critical) and e.b.get("type","") in HISTORIC_SERVICES:starter=0.
		var seed:=minf(float(e.want),minf(starter,remaining))
		e.b.assigned=seed;remaining-=seed
	for e in entries:
		var extra:=minf(e.want-e.b.assigned,remaining)
		e.b.assigned+=extra;remaining-=extra
	for e in entries:e.b.efficiency=Econ.worker_efficiency(float(e.b.assigned),float(e.need))
	city.buildersAssigned=builders.get("assigned",0.0)
	city.basicJobs=jobs
	var wants: Dictionary={"berries":maxf(0,float(jobs.get("berries",1))-emergency),"wood":maxf(0,float(jobs.get("wood",1))),"stone":maxf(0,float(jobs.get("stone",1)))}
	var total: float=wants.berries+wants.wood+wants.stone
	var fraction:=minf(1.0,remaining/total) if total>0 else 0.0
	city.basicAssigned={"berries":emergency+wants.berries*fraction,"wood":wants.wood*fraction,"stone":wants.stone*fraction}
	var basic_workers:=float(city.basicAssigned.berries)+float(city.basicAssigned.wood)+float(city.basicAssigned.stone)-emergency
	# A third builder can join a backed-up local shift, but only from idle
	# labor after normal jobs and basic gathering have been allocated.
	var spare:=remaining-basic_workers
	var growth_shift:bool=is_ai and age<=1 and not food_critical and not water_critical and not realm.get("needsShortage",false) and not realm.get("waterShortage",false)
	if growth_shift and spare>=1. and is_equal_approx(float(city.buildersAssigned),2.):
		var sites:Array=economy.buildings.filter(func(b):return not b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.)
		if sites.size()>=2 and city.economy.buildings.any(func(b):return b in sites and b.get("starterCoreJobV1",false)):
			city.buildersAssigned+=1.
			remaining-=1.
	realm.employed=budget-remaining-emergency+city.basicAssigned.berries+city.basicAssigned.wood+city.basicAssigned.stone
	realm.availableLabor=budget
