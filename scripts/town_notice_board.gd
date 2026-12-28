extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Catalog=preload("res://scripts/mythic_catalog.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const KEEP:=36
const SUPPLY_WAIT:=90.

static func data(state:Dictionary)->Dictionary:
	if not state.has("townNoticeBoardV1"):state.townNoticeBoardV1={"items":[],"next":1,"seen":{},"pressures":{}}
	return state.townNoticeBoardV1

static func post(state:Dictionary,key:String,kind:String,city:Dictionary,message:String,where:Dictionary={})->void:
	Aside.breathe()
	if city.is_empty() or int(city.get("team",-1))!=0:return
	var board:=data(state)
	if board.seen.has(key):return
	var id:=int(board.next)
	board.next=id+1
	board.seen[key]=id
	board.items.push_front({"id":id,"kind":kind,"city":int(city.id),"city_name":str(city.name),"c":int(where.get("c",city.c)),"r":int(where.get("r",city.r)),"time":float(state.get("time",0)),"text":message,"read":false})
	if where.has("envoy"):
		board.items[0].envoy=int(where.envoy)
		board.items[0].until=float(where.until)
	if where.has("raid_id"):board.items[0].raid_id=str(where.raid_id)
	if where.has("hero_id"):
		board.items[0].hero_id=int(where.hero_id)
		board.items[0].hero_raid=str(where.hero_raid)
	if board.items.size()>KEEP:board.items.pop_back()
	for old in board.seen.keys():
		if int(board.seen[old])<id-128:board.seen.erase(old)

static func items(state:Dictionary)->Array:
	return state.get("townNoticeBoardV1",{}).get("items",[])

static func unread(state:Dictionary)->int:
	var count:=0
	for entry:Dictionary in items(state):
		if not entry.get("read",false):count+=1
	return count

static func mark_read(state:Dictionary,id:=-1)->void:
	for entry:Dictionary in items(state):
		if id<0 or int(entry.id)==id:entry.read=true

static func city_for(state:Dictionary,id:int)->Dictionary:
	for city:Dictionary in state.get("cities",[]):
		if int(city.id)==id and int(city.team)==0:return city
	return {}

static func world_message(state:Dictionary,event:Dictionary)->void:
	if not event.has("notice_id"):return
	var city:=city_for(state,int(event.get("city",-1)))
	post(state,str(event.notice_id),str(event.get("notice_kind","raid")),city,str(event.text),event)

static func scarcity(city:Dictionary,kind:String)->bool:
	var realm:Dictionary=city.economy.realms[0]
	match kind:
		"food":return bool(realm.get("foodShortage",false))
		"water":return bool(realm.get("waterShortage",false)) or preload("res://scripts/water_supply.gd").stage(city)>0
		"housing":
			var capacity:=float(realm.get("housingCapacity",0))
			if city.economy.get("buildings",[]).any(func(b):return b.type=="house" and not b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false) and not b.has("deliveryRetryAfter")):return false
			return capacity>0. and float(realm.pop)>=capacity and not realm.get("foodShortage",false) and not realm.get("waterShortage",false)
	return false

# Retain the report after the envoy leaves, but do not keep an expired
# offer in the unread count. A subsequent visit has a different deadline.
static func live_offer(state:Dictionary,entry:Dictionary)->bool:
	var team:=int(entry.get("envoy",-1))
	if team<=0 or Diplomacy.proposal(state,0,team).is_empty():return false
	return float(Diplomacy.terms(state,0,team).proposal.until)==float(entry.get("until",0))

static func envoys(state:Dictionary,capital:Dictionary)->void:
	Aside.breathe()
	for entry:Dictionary in items(state):
		if not entry.read and entry.kind=="treaty" and not live_offer(state,entry):entry.read=true
	for team in range(1,state.get("ages",[]).size()):
		var kind:=Diplomacy.proposal(state,0,team)
		if kind.is_empty():continue
		var town:=Diplomacy.capital(state,team)
		if town.is_empty():continue
		var deadline:=float(Diplomacy.terms(state,0,team).proposal.until)
		var message:=Diplomacy.envoy_message(team,kind)
		post(state,"treaty:%d:%d"%[team,deadline],"treaty",capital,message,{"envoy":team,"until":deadline})

static func local_events(state:Dictionary,city:Dictionary,board:Dictionary)->void:
	Aside.breathe()
	var now:=float(state.time)
	var loss:Dictionary=city.get("lastAmbush",{})
	if not loss.is_empty() and now-float(loss.time)<480.:
		post(state,"ambush:%d:%d"%[city.id,floori(loss.time/480.)],"ambush",city,TranslationServer.translate("A wagon was robbed. Check the road and send an escort."),loss)
	for kind:String in ["fever","siege","payroll"]:
		var key:="%d:%s"%[city.id,kind]
		var active:=int(city.get("sickWorkers",0))>0
		var message:=TranslationServer.translate("Fever is keeping people from work. Check the water supply and boil water in the town overview.")
		if kind=="siege":
			active=city.get("besieged",false)
			message=TranslationServer.translate("The town is under siege. Check its food and water reserves.")
		elif kind=="payroll":
			active=float(city.get("unfundedWages",0))>maxf(1.,float(city.get("wagesPaid",0))*.5)
			message=TranslationServer.translate("Wages have been underfunded for three minutes. Review jobs and the town treasury.")
		if not active:
			board.pressures.erase(key)
			continue
		if not board.pressures.has(key):board.pressures[key]=now
		var since:=float(board.pressures[key])
		if kind=="payroll" and now-since<180.:continue
		post(state,key+":"+str(floori(since)),kind,city,message)

# Only report actual delays to public wagons. The location is the road being
# crossed, never the hidden creature's lair. Keep one warning per affected town.
static func freight_notices(state:Dictionary,board:Dictionary)->void:
	if state.get("mythicWorld",{}).get("passTiles",{}).is_empty():return
	var now:=float(state.time)
	var previous:Dictionary=board.get("slowRoads",{})
	var active:={}
	for group:String in ["villageWagons","supplyWagons","shipments"]:
		for cart:Dictionary in state.get(group,[]):
			if int(cart.get("team",-1))!=0 or not preload("res://scripts/mythic_frontier.gd").public_leg(cart,now):continue
			var step:Dictionary=cart.path[0]
			var rate:=preload("res://scripts/mythic_frontier.gd").road_factor(state,step,0,now)
			if rate>=1.:continue
			var city:=city_for(state,int(cart.get("to",-1)))
			if city.is_empty():city=city_for(state,int(cart.get("from",-1)))
			if city.is_empty() or city.get("besieged",false):continue
			var key:=str(int(city.id))
			if active.has(key):continue
			active[key]=previous.get(key,now)
			if previous.has(key):continue
			var message:=TranslationServer.translate("Wagons are %d%% slower here. Send an escort or check the creature atlas.")%roundi((1.-rate)*100.)
			post(state,"pass:%s:%d"%[key,floori(now/300.)],"ambush",city,message,step)
	if not active.is_empty() or not previous.is_empty():board.slowRoads=active

# Only offer exploration to an idle scout. A late click cannot cancel a march,
# detach a guard, or divert a military formation that has since absorbed it.
static func idle_scout(state:Dictionary)->Variant:
	for army:Dictionary in state.get("armies",[]):
		if int(army.team)!=0 or army.get("autoExplore",false) or army.get("embarked")!=null or army.get("hiddenInBandV274",false):continue
		if not army.get("path",[]).is_empty() or army.has("strike"):continue
		var units:=preload("res://scripts/army_management.gd").units(state,army)
		if units.size()==1 and units[0].kind=="scout":return army
	return null

const Work=preload("res://scripts/city_policy.gd")
const FIRST_PRIORITIES:=["supplies","building","balanced"]

static func set_first_priority(state:Dictionary,entry:Dictionary,priority:String)->bool:
	if priority not in FIRST_PRIORITIES or entry.get("kind")!="intro" or entry.has("decision") or float(state.time)>2700.:return false
	var city:=city_for(state,int(entry.city))
	if city.is_empty() or city.get("besieged",false):return false
	city.laborPriority=priority
	preload("res://scripts/labor_allocation.gd").allocate(state,city)
	entry.decision=priority
	entry.text=TranslationServer.translate("Your first work priority was %s.")%TranslationServer.translate(Work.PRIORITIES[priority][0])
	entry.read=true
	return true

# Suggest founding a second town only when a fully paid expedition can
# depart without taking the bread needed by the remaining residents.
static func expedition_ready(state:Dictionary,city:Dictionary)->bool:
	if state.get("singleCityScenarioV176",false) or state.get("research",[]).is_empty():return false
	if "settlement" not in state.research[0].get("known",[]):return false
	if state.get("settlers",[]).any(func(s):return int(s.team)==0):return false
	var realm:Dictionary=city.economy.realms[0]
	if int(realm.pop)<12 or realm.get("foodShortage",false) or realm.get("waterShortage",false):return false
	var rules=preload("res://scripts/settlement_rules.gd")
	if float(realm.resources.get("bread",0))<float(rules.RECRUIT_COST.bread):return false
	if preload("res://scripts/campaign_supply.gd").surplus(city,state.time,4.)<float(rules.RECRUIT_COST.bread):return false
	return rules.recruit_error(state,city).is_empty()

static func opening(state:Dictionary,city:Dictionary,board:Dictionary)->void:
	# Let the emergency messages take precedence over expansion advice.
	if city.get("besieged",false) or int(city.get("sickWorkers",0))>0 or float(city.get("unfundedWages",0))>0:return
	var realm:Dictionary=city.economy.realms[0]
	var pop:=int(realm.get("pop",0))
	var free:=int(realm.get("housingCapacity",0))-pop
	if pop>=7 and free>0 and free<=2 and not board.get("firstHomeTip",false):
		var pending:bool=city.economy.get("buildings",[]).any(func(b):return b.type=="house" and not b.get("ready",false) and b.get("hp",0)>0)
		if not pending:
			board.firstHomeTip=true
			post(state,"first-home","housing",city,TranslationServer.translate("Room for %d more. Choose a house plot before new families have to wait.")%free)
	if pop>=9 and not city.has("villageOrderV1") and not city.get("besieged",false) and not board.get("firstVillageTip",false):
		board.firstVillageTip=true
		if int(city.get("villageTrips",0))==0 and not city.get("districts",{}).values().any(func(d):return d.has("village")):
			post(state,"first-village","village_plan",city,TranslationServer.translate("Choose a rural workplace and two homes in Village plans. Your builders will carry the materials."))
	if not board.get("firstCartTip",false) and int(city.get("villageTrips",0))>0:
		board.firstCartTip=true
		post(state,"first-cart","village_trade",city,TranslationServer.translate("The first village delivery has arrived. Check your stores before committing the next shipment."))

static func observe(state:Dictionary)->void:
	Aside.breathe()
	var own:Array=state.get("cities",[]).filter(func(city):return int(city.team)==0)
	if own.is_empty():return
	var board:=data(state)
	var time:=float(state.time)
	if not board.get("intro",false):
		board.intro=true
		var message:=TranslationServer.translate("Important notices from your towns appear on the notice board. You can see unread notices on the journal button.")
		if time<=2700.:message=TranslationServer.translate("Choose how the first town assigns its workers. You can change this in the town overview.")
		post(state,"intro","intro",own[0],message)
	if time<float(board.get("next_check",0)):return
	board.next_check=time+5.
	envoys(state,own[0])
	freight_notices(state,board)
	if own.size()>=2 and not board.get("supplyTip",false):
		board.supplyTip=true
		if not own[1].get("domesticOrders",false):
			post(state,"network","supply_network",own[1],TranslationServer.translate("Your towns can send surplus supplies to each other. Set priorities and reserves for each town."))
	elif time<=2700. and own.size()==1 and not board.get("firstExpedition",false) and not own[0].get("besieged",false) and expedition_ready(state,own[0]):
		board.firstExpedition=true
		post(state,"expedition","expedition",own[0],TranslationServer.translate("The first expedition can leave with two residents, 45 wood, 20 stone and 15 food. Review the cost in Cities."))
	if time>=300. and time<=1200. and not board.get("scoutOffered",false) and state.has("units") and idle_scout(state)!=null:
		board.scoutOffered=true
		post(state,"explore","explore",own[0],TranslationServer.translate("An explorer is ready. Send them to survey nearby villages and ruins, or keep them close to home."))
	for city:Dictionary in own:
		if time<=2700.:opening(state,city,board)
		local_events(state,city,board)
	for raid:Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if raid.get("kind")=="harpy" or raid.has("cartTarget") or raid.has("theftId"):continue
		if int(raid.get("team",-1))!=0 or int(raid.get("target",-1))<0:continue
		var town:=city_for(state,int(raid.target))
		if town.is_empty():continue
		var id:=str(raid.get("id",""));var phase:=str(raid.get("phase",""))
		var name:=str(Catalog.entry(str(raid.kind)).name)
		var tile:={"c":raid.get("targetC",town.c),"r":raid.get("targetR",town.r)}
		if phase in ["outbound","strike"]:
			var alert:=TranslationServer.translate("Danger is approaching the town: %s. Check the defences or follow the band on the map.") % name
			if raid.get("villageDepot",false):alert=preload("res://scripts/mythic_rules.gd").warning_for(raid)
			post(state,"mythic:"+id+":warn","raid",town,alert,tile)
		elif phase=="returning":
			var goods:=PackedStringArray()
			for good:String in raid.get("cargo",{}):
				var caption:=str(preload("res://data/economy.json").data.resource_names.get(good,good))
				goods.append("%s %s"%[str(raid.cargo[good]),caption])
			var result:String=TranslationServer.translate("The raid ended; no plundered goods were recorded.") if goods.is_empty() else TranslationServer.translate("Carried off in the raid: %s.") % ", ".join(goods)
			if raid.has("frontierOutcome"):result=str(raid.frontierOutcome)
			post(state,"mythic:"+id+":result","raid_result",town,result,tile)
	for city:Dictionary in own:
		for kind in ["food","water","housing"]:
			var key:="%s:%s"%[city.id,kind]
			if not scarcity(city,kind):
				board.pressures.erase(key)
				continue
			if not board.pressures.has(key):board.pressures[key]=time
			var since:=float(board.pressures[key])
			# The strain itself has already lasted for minutes, and each stage is news.
			var strain:=preload("res://scripts/water_supply.gd").stage(city) if kind=="water" else 0
			if strain==0 and time-since<SUPPLY_WAIT:continue
			var message:String=TranslationServer.translate("Housing is full. See where the next home will fit.")
			if kind=="food":message=TranslationServer.translate("The food shortage continues. Check the town's stocks, order more from the market or favour food production.")
			elif kind=="water":message=preload("res://scripts/water_supply.gd").message(city) if preload("res://scripts/water_supply.gd").stage(city)>0 else TranslationServer.translate("Water is short. Check the water stock and where a well can be built.")
			post(state,key+":"+str(floori(since))+(":%d"%strain if strain>0 else ""),kind,city,message)
	era_wait(state,own[0])

# A finished era discovery can wait silently on its material payment. Tell
# the player once per era which goods are still short and who makes them.
static func era_wait(state:Dictionary,city:Dictionary)->void:
	Aside.breathe()
	var research:Dictionary=state.get("research",[{}])[0]
	var wait:Variant=research.get("ageWait")
	if not wait is Dictionary:return
	var parts:=PackedStringArray()
	var makers:=PackedStringArray()
	var economy:Dictionary=preload("res://data/economy.json").data
	var Rules:=preload("res://scripts/research_rules.gd")
	for good:String in wait.get("missing",{}):
		parts.append("%d %s"%[ceili(float(wait.missing[good])),Rules.translated(str(economy.resource_names.get(good,good)))])
		for kind:String in economy.buildings:
			if str(economy.buildings[kind].get("out",""))==good:
				makers.append(Rules.translated(str(economy.buildings[kind].name)));break
	if parts.is_empty():return
	var era:=Rules.translated(str(Rules.DATA.data.techs.get(str(wait.id),{}).get("name",wait.id)))
	var message:=TranslationServer.translate("%s is discovered, but the new era starts only when the town stock holds: %s.")%[era,", ".join(parts)]
	if not makers.is_empty():message+=" "+TranslationServer.translate("Produced by: %s.")%", ".join(makers)
	post(state,"era-wait:"+str(wait.id),"era",city,message)

