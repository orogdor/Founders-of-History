class_name AIResearch
extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const CivicWatch=preload("res://scripts/civic_watch.gd")
const StoneDefense=preload("res://scripts/ai_stone_defenses.gd")
const Research=preload("res://scripts/research_rules.gd")
const DATA=preload("res://data/ai_research.json")
const REFORMS=[
 ["village_council","grain_storage"],["trade_roads","field_channels","bronze_survey"],
 ["military_supply","regional_roads","crop_rotation_v125","iron_markets"],
 ["water_machinery","medieval_hospitals","sanitation","guild_accounts","town_charters","garrison_system"],
 ["merchant_banking","harbor_cranes","agricultural_science","cannon_supply","modern_cartography"],
 ["factory_logistics","steel_standards","rail_freight","public_utilities"],["power_grid","automated_supply"]]
const GATES=["bronze","iron","civics","renaissance","industrialization","modernity"]
const PERSONALITIES=[
 ["hunting","warfare","agriculture","woodworking","archery"],
 ["stone_tools","agriculture","woodworking","pottery","stone_crafts"],
 ["fishing","settlement","pottery","storage","animal_husbandry"]]

static func find_goal(research: Dictionary,id: String,seen: Dictionary) -> Variant:
	Aside.breathe()
	var techs: Dictionary=Research.DATA.data.techs
	if id in research.known or not techs.has(id) or seen.has(id):return null
	seen[id]=true
	var tech: Dictionary=techs[id];var age:=int(tech.age)
	if age>0:
		var gate: String=Research.DATA.data.era_ids[age]
		if gate!=id and gate not in research.known:
			var found: Variant=find_goal(research,gate,seen)
			if found!=null:return found
	for parent in tech.requires:
		if parent not in research.known:
			var found: Variant=find_goal(research,str(parent),seen)
			if found!=null:return found
	if tech.has("oneOf"):
		var any:=false
		for parent in tech.oneOf:
			if parent in research.known:any=true;break
		if not any:
			for parent in tech.oneOf:
				var found: Variant=find_goal(research,str(parent),seen)
				if found!=null:return found
	if Research.missing_topics(research,id,research.known)>0:
		var topic:=Research.next_topic(research,age-1,research.known)
		if not topic.is_empty():return find_goal(research,topic,seen)
	return id if Research.tech_block(research,id).is_empty() else null

static func next_for_goals(research: Dictionary,goals: Array) -> Variant:
	for goal in goals:
		var found: Variant=find_goal(research,str(goal),{})
		if found!=null:return found
	return null

static func expanded_order(original: Array) -> Array:
	Aside.breathe()
	var result: Array=[]
	for id in original:
		var gate:=GATES.find(id)
		if gate>=0:
			for reform in REFORMS[gate]:
				if reform not in result:result.append(reform)
		if id not in result:result.append(id)
	for reform in REFORMS[6]:
		if reform not in result:result.append(reform)
	return result

# Give the builders time to finish a large town's first masonry enclosure.
# An isolated or besieged town must not indefinitely suspend national research.
static func finishing_bronze_curtains(state:Dictionary,team:int,bronze_start:float)->bool:
	Aside.breathe()
	if team==0 or int(state.ages[team])!=1:return false
	var now:=float(state.time)
	var normal_end:=bronze_start+60.*60.
	for city:Dictionary in state.cities:
		if int(city.team)!=team or not StoneDefense.Growth.bronze_town(state,city) or city.get("bronzeStoneCurtain",false):continue
		var first_survey:=maxf(normal_end,float(city.get("bronzeMasonryStartedAt",0.)))
		var last_work:=maxf(first_survey,float(city.get("bronzeMasonryProgressAt",0.)))
		if now-last_work<2.*1440.:return true
	return false

static func goals(state: Dictionary,team: int,coastal: bool) -> Array:
	Aside.breathe()
	var research: Dictionary=state.research[team];var age:=int(state.ages[team])
	var outlook:=preload("res://scripts/diplomacy_rules.gd").outlook(state,team)
	var personality:=0 if outlook in ["Defender","Conqueror"] else 2 if outlook=="Merchant" else 1
	var order: Array=["fire_use"]
	order.append_array(PERSONALITIES[personality])
	# Sisemaa riik ei saa kalurit ehitada: kalapüük ei tohi jahipidamise ette minna,
	# muidu jääb linn toiduta (testimängus nälgisid sisemaa AI-linnad).
	if not coastal and "fishing" in order:
		order.erase("fishing")
		if "hunting" not in order:order.insert(1,"hunting")
		order.append("fishing")
	for entry in DATA.data.productivity:
		if int(entry.age)<=age:order.append(entry.id)
	order.append_array(DATA.data.fixed)
	var urgent: Array=[]
	if age==0:urgent.append_array(["hunting","settlement","woodworking"])
	var strategy:Dictionary=state.get("realmStrategies",{}).get(str(team),{})
	var priorities:Array=preload("res://scripts/realm_strategy.gd").TOPICS.get(strategy.get("priority",""),[])
	if age<priorities.size():urgent.append_array(priorities[age])
	if age>=1:
		var focus:Dictionary={"Defender":["stone_fortifications","archery"],"Merchant":["commerce","trade_roads"],"Scholar":["literacy","apprenticeship"],"Builder":["stone_fortifications","field_channels"],"Conqueror":["warfare","archery"]}
		for topic:String in focus.get(outlook,[]):
			if Research.DATA.data.techs.has(topic):urgent.append(topic)
	# Once the settlement can feed itself, learn to defend the farms
	# while the town is still in the Stone Age.
	if age==0 and team>0 and "warfare" not in research.known and "woodworking" in research.known and "settlement" in research.known:
		for home:Dictionary in state.cities:
			if int(home.team)!=team or not home.has("economy"):continue
			var people:Dictionary=home.economy.realms[team]
			if float(people.get("pop",0))>=11. and not people.get("foodShortage",false):
				urgent.append("warfare")
				break
	if age==1:urgent.append_array(["warfare","copper_tin","copper_smelting","archery"])
	if age==0 and state.cities.any(func(city):return int(city.team)==team and CivicWatch.capital_alarm(state,city) and not city.get("civicWallClosedV2",false)):
		urgent.append("fortifications")
	if coastal and (personality==2 or PERSONALITIES[personality][0] in research.known):urgent.append("fishing")
	if age==0 and ("hunting" in research.known or (coastal and "fishing" in research.known)) and "woodworking" in research.known and "water" in research.known:urgent.append("fortifications")
	if age>=1:urgent.append_array(["stone_fortifications","commerce","literacy","shipbuilding"])
	# Use the new branches when there is a local beneficiary. Do not
	# divert a young settlement from food or its first building materials.
	if "settlement" in research.known and "agriculture" in research.known and "woodworking" in research.known:
		var needs:={}
		for city:Dictionary in state.cities:
			if int(city.team)!=team:continue
			for district:Dictionary in [city]+city.get("districts",{}).values():
				for b:Dictionary in district.get("economy",{}).get("buildings",[]):
					if b.get("virtual",false) or b.get("disabled",false):continue
					needs[b.get("type","")]=true
		var choices:=["frame_joints","guided_practice","apprenticeship","scholarly_debate"]
		if needs.has("tailor"):choices.append("hide_dressing")
		if needs.has("story_circle"):choices.append("shared_stories")
		if age>=1:
			if needs.has("market"):choices.append("warehouse_tallies")
			if needs.has("weaver"):choices.append("loom_weights")
			if needs.has("vegetable_garden"):choices.append("garden_beds")
			if needs.has("mason"):choices.append("fired_bricks")
			if needs.has("house"):choices.append("courtyard_drains")
		if age>=2:choices.append_array(["tenement_frames","market_stalls","stagecraft","dye_baths","orchard_grafting"])
		for id:String in choices:
			if Research.tech_block(research,id).is_empty():urgent.append(id)
	var expanded:=expanded_order(order);urgent.append_array(expanded)
	var result: Array=[]
	var techs: Dictionary=Research.DATA.data.techs
	if age==1:
		if not state.has("ageStartedAtV160"):state.ageStartedAtV160={}
		if not state.ageStartedAtV160.has(str(team)):
			var recorded: float=float(state.time)
			for entry in research.get("completed",[]):
				if entry.get("id","")=="bronze":recorded=float(entry.get("time",state.time));break
			state.ageStartedAtV160[str(team)]=recorded
	var bronze_start: float=float(state.get("ageStartedAtV160",{}).get(str(team),state.time))
	# Prefer useful work on the current enclosure while gaining breadth.
	# There is no minimum time in either age once the goal is satisfied.
	var early_bronze:=age==1 and Research.missing_topics(research,"iron",research.known)>0 and finishing_bronze_curtains(state,team,bronze_start)
	for id in urgent:
		if not techs.has(id):continue
		if early_bronze and int(techs[id].age)>1:continue
		result.append(id)
	return result

static func plan(state: Dictionary,team: int,coastal: bool) -> Variant:
	Aside.breathe()
	var research: Dictionary=state.research[team]
	var capital:Variant=null
	for city in state.cities:
		if int(city.team)==team:capital=city;break
	if capital==null:return null
	if research.active!=null:return research.active
	var id: Variant=next_for_goals(research,goals(state,team,coastal))
	if id!=null and Research.start_research(state,team,id).has("ok"):return id
	var options: Array=[];var techs: Dictionary=Research.DATA.data.techs
	for key in techs:
		if key not in research.known and int(techs[key].age)<=int(state.ages[team]):options.append(key)
	options.sort_custom(func(a,b):
		var left:=Research.research_cost(state,techs[a])-float(research.progress.get(a,0.))
		var right:=Research.research_cost(state,techs[b])-float(research.progress.get(b,0.))
		return left<right)
	for option in options:
		if Research.start_research(state,team,option).has("ok"):return option
	return null
