class_name LaborAllocation
extends RefCounted
const Econ=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Policy=preload("res://scripts/city_policy.gd")
const LandMarket=preload("res://scripts/land_market.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const IMPLEMENTED:=["road_depot","civic_watch_house","story_circle","theater","hunter","fisher","well","lumber","quarry","study","farm","saw","mill","bakery","warehouse","forester","mine","coppermine","tinmine","claypit","gem_mine","oilwell","pottery_kiln","mason","bronze_foundry","cartwright","coal","smelter","smith","scriptorium","library","academy","vegetable_garden","orchard","dairy","spice_garden","coffee_farm","flax_farm","silk_farm","dye_garden","cocoa_farm","rubber_farm","weaver","tailor","tannery","jeweler","silk_weaver","perfumery","chocolatier","electronics_factory","market","merchant_house","trading_post","taberna","pasture","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory","printer","nitrate","powdermill","steelworks","engineworks","refinery","powerplant","autofactory","watermill","windmill","guildhall","master_workshop","armor_workshop","infirmary","inn","railstation","airfield","siegeworkshop","watchtower","stonetower","keep","gatehouse","trade_yard","harbor","dock"]

const FOUNDATION=["well","hunter","fisher","lumber","quarry","saw","house","study","mine","coal","smelter","smith","farm","pasture","forester","bronze_foundry","coppermine","tinmine"]
const HISTORIC_SERVICES=["trading_post","taberna"]

static func priority(b: Dictionary,food_critical: bool,water_critical: bool,shortages: Dictionary,scarce_wood: bool,stock: Dictionary) -> int:
	var type: String=b.type
	if food_critical and type in ["hunter","fisher","bakery","farm","pasture","vegetable_garden","orchard","dairy"]:return 171
	if water_critical and type=="well":return 169
	if type=="road_depot":return 90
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
	var budget:=maxf(0,float(realm.pop)-dependents-int(city.get("sickWorkers",0)))
	var scenario:Dictionary=state.get("uduoru",{})
	if not scenario.is_empty() and int(city.get("id",-2))==int(scenario.city) and int(city.team)==0:
		budget=maxf(0.,budget-float(scenario.get("reserved",0.)))
	if realm.get("needsShortage",realm.get("foodShortage",false) or realm.get("waterShortage",false)):budget=minf(budget,maxf(3,budget*0.75))
	var battle: Variant=state.get("battle")
	if battle is Dictionary and battle.get("civilianCityId")!=null and battle.get("civilianCityId")==city.get("id"):
		for unit in battle.get("squads",[]):
			if unit.get("civilian",false):budget=maxf(0,budget-1)
	var reserve_minutes:=Econ.reserve_hours(city,float(state.get("time",0)))
	var stored_food:=Needs.food_total(stock)
	var food_critical:=stored_food<float(realm.pop)*maxf(2.5,reserve_minutes*Econ.MEAL)
	var water_critical:bool=(not city.get("waterFetchV267",false) or city.get("waterFetchFarV280",false)) and float(stock.get("water",0))<float(realm.pop)*maxf(2.,reserve_minutes*float(realm.get("waterPerPerson",.45)))
	var stores:=Econ.storage_counts(economy.buildings)
	var incoming:Dictionary={}
	var food_cargo:Array=[]
	var used_food:=Econ.food_storage_total(stock)
	var food_cap:=Econ.storage_limit_for_counts(stores,"bread")
	for site:Dictionary in [city]+city.get("districts",{}).values():
		for cargo:Dictionary in site.economy.get("cargo",[]):
			if cargo.get("team",-1)!=city.team:continue
			var key:=str(cargo.key)
			incoming[key]=float(incoming.get(key,0))+float(cargo.amount)
			if key in Econ.DATA.data.food_keys:
				food_cargo.append(cargo)
				used_food+=float(cargo.amount)
	var team:=int(city.team);var is_ai:=team>0;var wait: Variant=state.research[team].get("ageWait")
	var ages:Array=state.get("ages",[])
	var age:=int(ages[team]) if team<ages.size() else 0
	var shortages: Dictionary=wait.get("missing",{}).duplicate(true) if wait is Dictionary else {}
	if is_ai:
		for key:String in city.get("transitionReserve",{}):
			if key not in ["iron","steel","machines"]:continue
			var due:=float(city.transitionReserve[key])-float(stock.get(key,0.))
			if due>0.:shortages[key]=maxf(due,float(shortages.get(key,0.)))
		var arms:=float(city.get("armsBronze",12.))
		if age>=1 and float(stock.get("bronze",0))<arms:shortages.bronze=arms-float(stock.get("bronze",0))
		if age>=2 and float(stock.get("weapons",0))<12:shortages.weapons=12-float(stock.get("weapons",0))
	# Pause surplus processing before the last house worth of raw
	# material disappears. Still allow first batches and research orders.
	var logs:=float(stock.get("wood",0))
	var rock:=float(stock.get("stone",0))
	var timber_reserve:=36. if age>=1 and float(realm.pop)>=10. else 20.
	if is_ai and age==0 and realm.pop>=8 and GrowthBalance.preparing_expedition(state,city):
		timber_reserve=maxf(timber_reserve,preload("res://scripts/settlement_rules.gd").RECRUIT_COST.wood+3.)
	var spare_planks:=6. if logs<20. else 24.
	var reserve_logs:=logs<timber_reserve+4. and float(stock.get("plank",0))>=spare_planks and float(shortages.get("plank",0))<=0.
	var reserve_stone:=float(shortages.get("stone",0))>0. or rock<24. and float(stock.get("cutstone",0))>=14. and float(shortages.get("cutstone",0))<=0.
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
		if b.get("shopClosed",false) and b.has("tenure") and not b.has("workerLimit"):continue
		if b.type == "pasture" and Policy.sheltering(city):continue
		if b.type=="road_depot":
			if age<1 or rock<16. or not preload("res://scripts/world_roads.gd").needs_crew(state,city,b):continue
		var d: Dictionary=Econ.DATA.data.buildings[b.type]
		if b.type=="dock" and not b.get("harborOffice",false):continue
		var need: float=d.get("workers",0)
		var limit: float=b.get("workerLimit",need)
		# Upgrading an office writes the full crew size into workerLimit.
		# A lower custom cap still takes precedence over automatic standby.
		if is_ai and b.type=="dock" and b.get("portStandby",false) and limit>=need:
			limit=minf(limit,1.)
		var output: String=d.get("out","")
		var inputs:Dictionary=d.get("input",{})
		var full:=false
		if output in Econ.DATA.data.food_keys:
			full=not Econ.food_production_allowed(stock,food_cargo,output,float(d.rate),food_cap,inputs)
		elif not output.is_empty():
			full=float(stock.get(output,0))+float(incoming.get(output,0))>=Econ.storage_limit_for_counts(stores,output)
		var idle: bool=b.type in ["study","scriptorium","library","academy","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory"] and state.research[city.team].get("active")==null
		var reserve_coal:bool=b.type=="coal" and logs<timber_reserve+4. and float(stock.get("coal",0))>=12. and float(shortages.get("coal",0))<=0.
		if (b.type in ["saw","master_workshop"] and reserve_logs) or (b.type=="mason" and reserve_stone) or reserve_coal:
			# The public floor does not apply to a family's own raw goods.
			var private_stock:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily","")),{}).get("goods",{})
			if not b.has("tenure") or not Econ.can_afford(private_stock,inputs):continue
		# Match the production job's quote so a household that already has
		# wheat or flour can employ workers without using the city pantry.
		var supplied:=inputs.is_empty() or LandMarket.supply(city,b,inputs,false)
		var want:=0.0 if full or idle or not supplied else maxf(0,minf(need,limit))
		if want<=0:continue
		var job_priority:=priority(b,food_critical,water_critical,shortages,scarce_wood,stock)
		if b.has("expectedMargin"):job_priority+=clampi(roundi(float(b.expectedMargin)*3.),-8,12)
		if is_ai and not food_critical and not water_critical:
			var danger:=Watch.nearby_route(state,city)
			if not danger.is_empty() and b.type in [Watch.HOUSE,"watchtower","stonetower","gatehouse","keep"]:
				job_priority=maxi(job_priority,151 if int(danger.pressure)>4 else 126)
		if is_ai and b.type in FOUNDATION:job_priority+=60
		# A supplied mill or engine works has no guaranteed starter crew.
		# Give the next age's production chain a shift ahead of routine
		# weapons stockpiling, without displacing food, water or builders.
		if is_ai and not food_critical and not water_critical:
			var machines_due:=float(shortages.get("machines",0))>0.
			var steel_due:=machines_due or float(shortages.get("steel",0))>0.
			if output=="machines" and machines_due:job_priority=maxi(job_priority,242)
			elif output=="steel" and steel_due:job_priority=maxi(job_priority,239)
			elif output=="iron" and (steel_due or float(shortages.get("iron",0))>0.):job_priority=maxi(job_priority,236)
		if (b.type=="lumber" and logs<timber_reserve) or (b.type=="quarry" and rock<20.):
			job_priority=maxi(job_priority,220 if is_ai else 115)
		if wait is Dictionary and not food_critical and not water_critical:
			if output in ["stone","wood","plank"] and float(shortages.get(output,0))>0.:job_priority=maxi(job_priority,255 if is_ai else 145)
		if first_home_clay and b.type=="claypit":job_priority=maxi(job_priority,215)
		if masonry and ((b.type=="mason" and float(stock.get("cutstone",0))<24.) or (b.type=="quarry" and float(stock.get("stone",0))<70.)):
			job_priority=maxi(job_priority,222)
		if not food_critical and not water_critical:
			job_priority += Policy.job_bonus(city, b.type)
		elif (food_critical and b.type in Policy.FOOD) or (water_critical and b.type=="well"):
			job_priority += 75
		if str(b.get("status","")).to_lower().contains("accessible raw materials") or str(b.get("status","")).to_lower().contains("deposit is exhausted"):job_priority=9
		entries.append({"b":b,"need":need,"want":want,"priority":job_priority,"order":entries.size(),"builder":false})
	if not is_ai and not city.get("builderManual",false):auto_builders(city,float(realm.pop))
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
		if not e.builder and e.b.get("type","") in ["hunter","fisher","bakery"] and not str(e.b.get("status","")).to_lower().contains("accessible raw materials") and not str(e.b.get("status","")).to_lower().contains("deposit is exhausted"):food_source=true;break
	var jobs: Dictionary=city.get("basicJobs",{"berries":1,"wood":1,"stone":1,"clay":1})
	var berries_first := (food_critical and (not food_source or float(realm.pop)*Econ.MEAL>stored_food)) or Policy.priority(city)=="supplies"
	var wants:Dictionary={}
	for key:String in ["berries","wood","stone"]:
		var space:=food_cap-used_food if key=="berries" else Econ.storage_limit_for_counts(stores,key)-float(stock.get(key,0))-float(incoming.get(key,0))
		wants[key]=maxf(0,float(jobs.get(key,1))) if space>.00001 else 0.
	# A rival with neither a woodcutter nor the timber to build one sends a
	# party out for it. Otherwise a town on treeless ground never starts.
	if is_ai and wants.wood>0. and logs<float(Econ.DATA.data.buildings.lumber.cost.wood) and not economy.buildings.any(func(b):return b.type=="lumber" and not b.get("virtual",false) and float(b.get("hp",0))>0.):
		wants.wood=maxf(wants.wood,minf(3.,budget*.3))
	# Hand-dug clay only starts off a town without a clay pit. Everything
	# else comes first, so it takes no hands from the founding camp.
	wants.clay=0.
	if age>=1 and logs>=20. and float(stock.get("clay",0))+float(incoming.get("clay",0))<16. and not berries_first and not entries.any(func(e):return e.b.get("type","")=="claypit"):
		wants.clay=maxf(0.,float(jobs.get("clay",1)))
	# Rival villages can temporarily send a larger gathering party before
	# dusk. Each extra member still uses available labour and real berries.
	# A player's gathering limits always come directly from the labour panel.
	if is_ai and food_critical and reserve_minutes>0. and wants.berries>0. and float(city.get("world",{}).get("workers",{}).get("basic:berries",{}).get("retry",0.))<=0.:
		wants.berries=maxf(wants.berries,minf(3.,budget*.3))
	var emergency:=minf(wants.berries,minf(1.,budget*.4)) if berries_first else 0.
	wants.berries-=emergency
	var remaining:=budget-emergency
	# Keep some hands gathering until a supplier opens. During a timber
	# shortage they also help loggers replenish the basic house reserve.
	var basic:={"berries":emergency,"wood":0.,"stone":0.,"clay":0.}
	if stored_food>=float(realm.pop)*Econ.MEAL:
		for key:String in ["wood","stone"]:
			if float(stock.get(key,0))>=(32. if key=="wood" else 10.):continue
			var source:="lumber" if key=="wood" else "quarry"
			if (key!="wood" or logs>=20.) and entries.any(func(e):return e.b.get("type","")==source and e.priority>9):continue
			var relief:=minf(wants[key],minf(remaining,budget*.15))
			basic[key]=relief
			wants[key]-=relief
			remaining-=relief
	for e in entries:
		var essential: bool=e.builder or is_same(e.b,training[0] if not training.is_empty() else null) or e.b.get("type","") in FOUNDATION or (masonry and e.b.get("type","")=="mason") or (first_home_clay and e.b.get("type","")=="claypit")
		var portion:=minf(0.5,budget*.12) if e.builder and (food_critical or water_critical) else maxf(0.5,minf(0.8,budget*0.16)) if e.builder else 0.25 if essential else 0.0
		var starter:=portion if is_ai else .25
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
	var total:float=wants.berries+wants.wood+wants.stone+wants.clay
	var fraction:=minf(1.,remaining/total) if total>0. else 0.
	for key:String in wants:basic[key]+=wants[key]*fraction
	city.basicAssigned=basic
	# A third builder can join a backed-up local shift, but only from idle
	# labor after normal jobs and basic gathering have been allocated.
	var spare:=remaining-total*fraction
	var growth_shift:bool=is_ai and age<=1 and not food_critical and not water_critical and not realm.get("needsShortage",false) and not realm.get("waterShortage",false)
	# The first approved town homes should not miss an entire workday
	# while the only other crew is carrying materials to the countryside.
	if not is_ai and age<=1 and not city.get("builderManual",false) and Policy.priority(city) in ["balanced","building"] and not food_critical and not water_critical and spare>=1. and budget>=7.:
		var extra:=opening_crew(city,realm,spare)
		city.buildersAssigned+=extra
		remaining-=extra
	if growth_shift and spare>=1. and is_equal_approx(float(city.buildersAssigned),2.):
		var sites:Array=economy.buildings.filter(func(b):return not b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.)
		if sites.size()>=2 and city.economy.buildings.any(func(b):return b in sites and b.get("starterCoreJobV1",false)):
			city.buildersAssigned+=1.
			remaining-=1.
	realm.employed=budget-remaining+total*fraction
	realm.availableLabor=budget

# A player's crew follows the town's open building sites and population
# until the player sets the number in the labour panel. One crew per ten
# residents, at most one per open site and never more than six.
const AUTO_BUILDER_MAX:=6
static func auto_builders(city:Dictionary,population:float)->float:
	var sites:=0
	for ctx:Dictionary in preload("res://scripts/district_context.gd").contexts(city):
		for b:Dictionary in ctx.economy.buildings:
			if b.get("virtual",false) or b.get("disabled",false) or b.get("workerLimit",1)==0:continue
			if not b.get("ready",false) or (b.get("wallUpgradeV184")!=null and float(b.get("hp",0))>0):sites+=1
	if sites<=0:return float(city.get("builderCount",1))
	var crews:=clampi(mini(sites,1+floori(population/10.)),1,AUTO_BUILDER_MAX)
	city.builderCount=float(crews)
	return city.builderCount


# Only for paid orders. Leave the manual cap, training, food and water alone.
static func opening_crew(city:Dictionary,realm:Dictionary,spare:float)->float:
	var pop:=float(realm.pop)
	if pop>24. or realm.get("needsShortage",false) or realm.get("waterShortage",false) or realm.get("foodShortage",false):return 0.
	var sites:=0
	var urgent:=false
	for ctx:Dictionary in preload("res://scripts/district_context.gd").contexts(city):
		for b:Dictionary in ctx.economy.buildings:
			if b.get("ready",false) or b.get("virtual",false) or b.get("disabled",false) or b.get("workerLimit",1)==0 or float(b.get("hp",0))<=0.:continue
			sites+=1
			if not is_same(ctx,city):continue
			if b.type=="house" and pop+2.>=float(realm.get("housingCapacity",0)):urgent=true
			if b.type=="lumber" and pop<=16. and float(realm.get("resources",{}).get("wood",INF))<40. and not b.has("deliveryRetryAfter"):urgent=true
	if sites==0 or not (urgent or city.has("villageOrderV1")):return 0.
	var cap:=minf(AUTO_BUILDER_MAX,minf(sites+int(urgent),floorf(pop/3.)))
	return minf(floorf(spare),maxf(0.,cap-float(city.buildersAssigned)))
