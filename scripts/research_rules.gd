class_name ResearchRules
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const ResearchEffects=preload("res://scripts/research_effects.gd")

const DATA := preload("res://data/research.json")
# Every authored era is playable. Future concepts have no research gate yet.
const MAX_AGE := 6

# The legacy catalogue mixes Estonian and English names. Isolate old
# Estonian-to-English keys from the rest of the game's UI.
static func translated(value:String)->String:
	if TranslationServer.get_locale().begins_with("et"):return TranslationServer.translate(value)
	var result:=TranslationServer.translate(value,"Research")
	return TranslationServer.translate(value) if result==value else result

static func new_research() -> Dictionary:
	return {"pointScale":2, "known": [], "active": null, "progress": {}, "completed": [], "queue": [], "paused": false, "boosted": [], "rate": 0.0}

# An age needs breadth as well as its named prerequisites. The entry
# discovery belongs to the transition, never to the new age's tally.
static var age_topics:Array=[]
static func _static_init()->void:
	for age in DATA.data.era_ids.size():age_topics.append([])
	for id:String in DATA.data.techs:
		if id not in DATA.data.era_ids:age_topics[int(DATA.data.techs[id].age)].append(id)

static func age_count(known:Array,age:int)->int:
	var count:=0
	for key:String in age_topics[age]:
		if key in known:count+=1
	return count

static func missing_topics(r:Dictionary,id:String,known:Array)->int:
	var age:=DATA.data.era_ids.find(id)-1
	if age<0 or id in r.get("legacyGates",[]):return 0
	return maxi(0,int(DATA.data.ageGoals[age])-age_count(known,age))

# Used by both the AI and the optional path button. A player can instead
# choose any legal set of topics. Prefer partial discoveries, then impact.
# When the only remaining topics depend on an older skipped branch,
# return a target for the caller to resolve through its prerequisite planner.
static func next_topic(r:Dictionary,age:int,known:Array)->String:
	Aside.breathe()
	var choice:=""
	var blocked:=""
	var best:=-INF
	for key:String in age_topics[age]:
		if key in known:continue
		var t:Dictionary=DATA.data.techs[key]
		if blocked.is_empty():blocked=key
		if not t.requires.all(func(parent):return parent in known):continue
		if t.has("oneOf") and not t.oneOf.any(func(parent):return parent in known):continue
		var fraction:=float(r.get("progress",{}).get(key,0.))/base_cost(t)
		var score:=float(t.importance)+fraction*6.
		if score>best:
			choice=key
			best=score
	return choice if not choice.is_empty() else blocked

static func projected_state(r:Dictionary,planned:Array)->Dictionary:
	return {"known":planned,"legacyGates":r.get("legacyGates",[])}

static func tech_block(research: Dictionary, id: String) -> String:
	Aside.breathe()
	var techs: Dictionary = DATA.data.techs
	if not techs.has(id):
		return "Unknown technology."
	if id in research.known:
		return "Already researched."
	if research.get("v118LegacyActive") == id:
		return ""
	var tech: Dictionary = techs[id]
	var age: int = tech.age
	if age > MAX_AGE:
		return "Locked: " + DATA.data.era_names[age] + " is not open in the game yet."
	if age > 0 and DATA.data.era_ids[age] != id and DATA.data.era_ids[age] not in research.known:
		return "Needs the era: " + DATA.data.era_names[age]
	var missing: Array[String] = []
	for parent in tech.requires:
		if parent not in research.known:
			missing.append(translated(techs[parent].name))
	if not missing.is_empty():
		return "Requires: " + ", ".join(missing)
	if tech.has("oneOf"):
		var has_one := false
		var names: Array[String] = []
		for parent in tech.oneOf:
			has_one = has_one or parent in research.known
			names.append(translated(techs[parent].name))
		if not has_one:
			return "Requires one of: " + " or ".join(names)
	var left:=missing_topics(research,id,research.known)
	if left>0:return TranslationServer.translate("More discoveries needed in the preceding age · %d")%left
	return ""

# Keep valid independent choices on a switch or cancellation. Discard
# orphaned dependants rather than leaving a blocked item at the head.
static func prune_queue(research:Dictionary) -> void:
	var planned:Array=research.known.duplicate()
	if research.active!=null:planned.append(research.active)
	var retained:=[]
	for key in research.queue:
		if tech_block(projected_state(research,planned),key).is_empty():
			retained.append(key)
			planned.append(key)
	research.queue=retained

static func start_research(state: Dictionary, team: int, id: String) -> Dictionary:
	Aside.breathe()
	var research: Dictionary = state.research[team]
	var error := tech_block(research, id)
	if error != "":
		return {"error": error}
	var has_city := false
	for city in state.cities:
		if city.team == team:
			has_city = true
			break
	if not has_city:
		return {"error": "First found at least one town. Discoveries apply to the whole realm."}
	research.active = id
	research.paused = false
	research.queue.erase(id)
	prune_queue(research)
	if research.get("ageWait") is Dictionary and research.ageWait.id!=id:research.ageWait=null
	if not research.progress.has(id):
		research.progress[id] = 0.0
	return {"ok": true}

static func buy_research(state: Dictionary,team: int) -> Dictionary:
	Aside.breathe()
	var research: Dictionary=state.research[team];var id: Variant=research.active
	if id==null:return {"error":"No research is in progress."}
	var town: Dictionary={};var highest: float=-INF
	for city in state.cities:
		if int(city.team)!=team or city.get("districtOf")!=null:continue
		var gold:=float(city.economy.realms[team].resources.get("gold",0))
		if gold>highest:highest=gold;town=city
	if town.is_empty() or highest<40:return {"error":"The treasury does not have 40 gold."}
	var stock: Dictionary=town.economy.realms[team].resources
	stock.gold=float(stock.gold)-40;research.progress[id]=float(research.progress.get(id,0))+12
	return {"ok":true,"id":id,"town":town.name}

static func queue_research(state: Dictionary, team: int, id: String) -> Dictionary:
	Aside.breathe()
	var research: Dictionary = state.research[team]
	if id in research.known or research.active == id or id in research.queue:
		return {"error": "This topic is already researched or queued."}
	if research.queue.size() >= 4:
		return {"error": "The queue holds up to four topics."}
	if research.active == null and not research.paused and research.queue.is_empty():
		return start_research(state, team, id)
	var planned: Array = research.known.duplicate()
	if research.active != null:
		planned.append(research.active)
	planned.append_array(research.queue)
	var error := tech_block(projected_state(research,planned), id)
	if error != "":
		return {"error": error}
	research.queue.append(id)
	return {"ok": true}

# One benefit per role, including district buildings and former generations
# of a school. A library complements instruction and remains useful on its own.
const EDUCATION := {
	"study":["teaching",1.25], "scriptorium":["teaching",2.0],
	"school":["teaching",2.0], "public_school":["teaching",2.0],
	"library":["texts",1.5], "academy":["higher",1.25],
	"monastery":["copying",1.2], "chapel":["copying",1.1],
	"university":["higher",1.5], "observatory":["observation",1.2],
	"high_school":["secondary",1.25], "polytechnic":["higher",1.75],
	"laboratory":["experiments",1.5]
}
const KNOWLEDGE_BONUSES := {
	"guided_practice":.10, "apprenticeship":.15, "scholarly_debate":.15,
	"philosophy":.10, "printing":.15, "experimental_science":.15,
	"public_education":.15, "secondary_education":.10, "computing":.20
}
const TEMPO := {"fast":.7,"normal":1.,"epic":1.5}

# points is the neutral depth price (and the price in pointScale 1).
# Keep the five integer prices distinct even in the first column.
static func base_cost(tech:Dictionary)->float:
	var price:=float(tech.points)
	var step:=maxf(1.,floorf(price*.045))
	return price+(int(tech.importance)-3)*step

static func research_cost(state: Dictionary, tech: Dictionary) -> float:
	return base_cost(tech)*float(TEMPO.get(state.get("tempo","normal"),1.))

# Convert only old saves. Keep the fraction learned, including partial boosts
# and a completed discovery still awaiting its material payment.
static func restore_progress(state:Dictionary)->void:
	Aside.breathe()
	# Earlier versions could save the final payment's reserve for one
	# treasury period. There is no subsequent milestone to save for.
	for city:Dictionary in state.get("cities",[]):
		var team:=int(city.get("team",-1))
		if team>0 and team<state.get("ages",[]).size() and int(state.ages[team])>=MAX_AGE:
			city.erase("transitionReserve")
	for r:Dictionary in state.research:
		var scale:=int(r.get("pointScale",0))
		if scale>=2:continue
		# Honour an already accepted era project, including a queued one.
		var accepted:Array=r.get("queue",[]).duplicate()
		if r.get("active")!=null:accepted.append(r.active)
		r.legacyGates=accepted.filter(func(key):return key in DATA.data.era_ids)
		for id:String in r.get("progress",{}):
			if not DATA.data.techs.has(id):continue
			var tech:Dictionary=DATA.data.techs[id]
			var old:=float(tech.points)
			if scale==0 and tech.has("turns"):
				old=float(tech.turns)*10.
				if state.get("strategyPacingV125",false):old*=GrowthBalance.knowledge_cost_factor(int(tech.age))
			old*=float(TEMPO.get(state.get("tempo","normal"),1.))
			var fraction:=clampf(float(r.progress[id])/old,0.,1.)
			r.progress[id]=research_cost(state,tech)*fraction
		r.pointScale=2

# Points per resident per active minute, before local and national bonuses.
const POINTS_PER_RESIDENT := 0.5

static func science_population(city: Dictionary) -> float:
	if city.get("districtOf")!=null:return 0.
	var team: int = city.team
	var realms: Array = city.get("economy", {}).get("realms", [])
	return maxf(0.0,float(realms[team].get("pop",0))) if team >= 0 and team < realms.size() else 0.0

static func knowledge_multiplier(known: Array) -> float:
	return 1.+ResearchEffects.earned(known,KNOWLEDGE_BONUSES)

static func point_text(value:float,decimals:=2)->String:
	return str(roundi(value)) if is_equal_approx(value,roundf(value)) else String.num(value,decimals)

static func education_label(kind:String)->String:
	if not EDUCATION.has(kind):return ""
	return TranslationServer.translate("Local discovery points ×%s")%point_text(EDUCATION[kind][1])

static func education(city: Dictionary, building_kinds: Variant = null, known: Array = []) -> Dictionary:
	Aside.breathe()
	var roles:Dictionary={}
	var contexts := [city]
	contexts.append_array(city.get("districts",{}).values())
	for context:Dictionary in contexts:
		for b:Dictionary in context.get("economy",{}).get("buildings",[]):
			if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
			var kind:String=b.get("type","")
			if building_kinds!=null:building_kinds[kind]=true
			if b.get("disabled",false):continue
			if EDUCATION.has(kind):
				var role:String=EDUCATION[kind][0]
				var factor:float=EDUCATION[kind][1]
				if not roles.has(role) or factor>float(roles[role].factor):
					roles[role]={"kind":kind,"factor":factor}
			elif ResearchEffects.venues.has(kind) and not roles.has(kind) and float(b.get("assigned",0.))>=.5:
				var topic:String=ResearchEffects.venues[kind]
				if topic in known:roles[kind]={"kind":kind,"factor":1.+float(DATA.data.techs[topic].venueBonus)}
	var multiplier:=1.
	var sources:=roles.values()
	for entry:Dictionary in sources:multiplier*=float(entry.factor)
	return {"count":sources.size(),"multiplier":multiplier,"sources":sources}

static func local_study(city:Dictionary)->float:
	return 1.1 if city.get("townPolicy","") in ["craft","scout"] else 1.

static func city_science(city: Dictionary, known: Array = []) -> Dictionary:
	var population := science_population(city)
	var base := population * POINTS_PER_RESIDENT
	var schools:=education(city,null,known)
	var local:float=base*schools.multiplier*local_study(city)
	var discovery_multiplier := knowledge_multiplier(known)
	return {"population":population,"base":base,"institutions":schools.count,"sources":schools.sources,
		"educationMultiplier":schools.multiplier*local_study(city),"discoveryMultiplier":discovery_multiplier,
		"buildings":local-base,"discoveries":local*(discovery_multiplier-1.),"total":local*discovery_multiplier}

static func science_rate(state: Dictionary, team: int, facts: Variant = null) -> float:
	Aside.breathe()
	var known:Array=state.research[team].get("known",[])
	var total := 0.0
	var kinds: Variant = null
	if facts != null:
		facts.cities = []
		facts.buildings = {}
		kinds = facts.buildings
	for city:Dictionary in state.get("cities",[]):
		if city.team!=team or city.get("districtOf")!=null:continue
		if facts!=null:facts.cities.append(city)
		total+=science_population(city)*float(education(city,kinds,known).multiplier)*local_study(city)
	return total * POINTS_PER_RESIDENT * knowledge_multiplier(known)

const EUREKAS := ["hunting", "fishing", "forestry", "bronze", "settlement", "woodworking", "shipbuilding", "agriculture", "milling", "iron", "smelting", "navigation", "civics", "horsemanship", "printing", "steelmaking", "steam_engine", "electricity", "combustion"]
const BUILDING_DISCOVERIES := {"forestry": ["lumber"], "bronze": ["lumber", "quarry"], "woodworking": ["lumber", "house"], "shipbuilding": ["lumber", "fisher"], "milling": ["farm"], "smelting": ["mine"], "navigation": ["harbor"], "horsemanship": ["pasture", "stable"], "printing": ["university"], "steelmaking": ["smelter"], "steam_engine": ["steelworks"], "electricity": ["engineworks"], "combustion": ["refinery"]}

static func discovery_unlocked(state: Dictionary, team: int, id: String, team_facts: Dictionary = {}) -> bool:
	Aside.breathe()
	# The caller can share this snapshot across discoveries for one team's current tick.
	if not team_facts.has("cities"):
		var team_cities: Array = []
		for city in state.get("cities", []):
			if city.team == team:
				team_cities.append(city)
		team_facts.cities = team_cities
	var cities: Array = team_facts.cities
	if id == "settlement":
		var explored: Array = state.get("explored", [])
		return team < explored.size() and explored[team].size() >= 45
	if id == "civics":
		return cities.size() >= 2
	if BUILDING_DISCOVERIES.has(id):
		if not team_facts.has("buildings"):
			var kinds: Dictionary = {}
			for city in cities:
				var contexts: Array = [city]
				contexts.append_array(city.get("districts", {}).values())
				for ctx in contexts:
					for building in ctx.get("economy", {}).get("buildings", []):
						if not building.get("virtual", false) and building.get("ready", false) and float(building.get("hp", 0)) > 0:
							kinds[building.get("type", "")] = true
			team_facts.buildings = kinds
		for kind in BUILDING_DISCOVERIES[id]:
			if not team_facts.buildings.has(kind):
				return false
		return true
	var resource_kind: String = {"hunting": "game", "fishing": "fish", "agriculture": "berry", "iron": "ore"}.get(id, "")
	if resource_kind == "":
		return false
	for city in cities:
		if id in ["hunting", "fishing"] and city.get("resourceDiscoveries", {}).get(resource_kind, false):
			return true
		for resource in city.get("world", {}).get("resources", []):
			if resource.get("kind") == resource_kind and (id != "agriculture" or not resource.get("removed", false)):
				return true
	return false

static func tick_research(state: Dictionary, dt: float) -> Array:
	Aside.breathe()
	var events: Array = []
	for team in state.research.size():
		var research: Dictionary = state.research[team]
		if not research.has("queue"): research.queue = []
		if not research.has("boosted"): research.boosted = []
		var team_facts: Dictionary = {}
		research.rate = science_rate(state, team, null if research.paused else team_facts)
		if not research.paused and research.rate > 0:
			for id in EUREKAS:
				if id in research.known or id in research.boosted or not discovery_unlocked(state, team, id, team_facts):
					continue
				var cost := research_cost(state, DATA.data.techs[id])
				research.progress[id] = minf(cost, float(research.progress.get(id, 0)) + cost * 0.35)
				research.boosted.append(id)
				events.append({"team": team, "id": id, "boost": true})
		if research.paused or research.rate <= 0:
			continue
		if research.active==null and not research.queue.is_empty():prune_queue(research)
		var seconds:=dt
		for step in 24:
			if research.active == null and not research.queue.is_empty() and tech_block(research, research.queue[0]) == "":
				research.active = research.queue.pop_front()
			if research.active == null and research.queue.is_empty() and team == 0 and research.get("autoContinue", false):
				var pick := auto_topic(state, team)
				if pick != "":
					research.active = pick
					research.autoPicked = pick
			var id: Variant = research.active
			if id == null or tech_block(research, id) != "" or seconds <= 0.:
				break
			var total := research_cost(state, DATA.data.techs[id])
			var used := minf(seconds*research.rate/60., maxf(0.0, total - float(research.progress.get(id, 0))))
			research.progress[id] = float(research.progress.get(id, 0)) + used
			seconds=maxf(0.,seconds-used*60./research.rate)
			if research.progress[id] + 0.00000001 < total:
				break
			if EraEconomy.DATA.data.era_techs.has(id):
				var payment := EraEconomy.pay_era_cost(state, team, id)
				if not payment.paid:
					research.ageWait = {"id": id, "missing": payment.missing}
					research.progress[id] = total
					break
			research.ageWait = null
			research.progress[id] = total
			research.known.append(id)
			research.active = null
			if research.get("v118LegacyActive") == id:
				research.v118LegacyActive = null
			var completed_at: float = state.time - seconds
			research.completed.append({"id": id, "time": completed_at})
			if EraEconomy.DATA.data.era_techs.has(id):
				state.ages[team] = maxi(int(state.ages[team]), int(EraEconomy.DATA.data.era_techs[id]))
				if id == "bronze":
					if not state.has("ageStartedAtV160"): state.ageStartedAtV160 = {}
					state.ageStartedAtV160[str(team)] = state.time
			events.append({"team": team, "id": id})
			# A discovery can change the rate for the remaining seconds of this tick.
			if KNOWLEDGE_BONUSES.has(id) or DATA.data.techs[id].has("venue"):
				research.rate=science_rate(state,team)
			# A player's explicit plan has priority even with suggestions off.
			if not research.queue.is_empty():
				prune_queue(research)
			if team==0 and research.queue.is_empty() and not research.get("autoContinue",false):
				if research.known.size()<DATA.data.techs.size():
					events.back().chooseNext=true
				break
			if seconds <= 0.:
				if not research.queue.is_empty() and tech_block(research, research.queue[0]) == "":
					research.active = research.queue.pop_front()
				break
	return events

# With an empty queue the player's scholars carry on with the recommended
# open topic of the current age, then the next era, until the player picks.
static func auto_topic(state:Dictionary,team:int)->String:
	Aside.breathe()
	var research:Dictionary=state.research[team]
	var age:=clampi(int(state.ages[team]),0,age_topics.size()-1)
	var pick:=next_topic(research,age,research.known)
	if pick!="" and tech_block(research,pick)=="":return pick
	var eras:Array=DATA.data.era_ids
	var target:=pick
	if age+1<eras.size():
		var era:=str(eras[age+1])
		if era not in research.known and DATA.data.techs.has(era) and int(DATA.data.techs[era].age)<=MAX_AGE:
			if tech_block(research,era)=="":return era
			target=era
	# All local choices can depend on an older branch the player skipped.
	# Resolve just the next step via the same planner as the tree button.
	# Load only on a stall because the planner itself preloads these rules.
	if not target.is_empty():
		var planner=load("res://scripts/research_path.gd")
		var steps:Array=planner.route(state,team,target)
		if not steps.is_empty() and tech_block(research,steps[0])=="":return steps[0]
	return ""

