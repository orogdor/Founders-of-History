class_name DiplomacyRules
extends RefCounted
const Aside=preload("res://scripts/aside.gd")

static func pair(a: int,b: int) -> String:
	return "%d:%d" % [mini(a,b),maxi(a,b)]
static func relation(state: Dictionary,a: int,b: int) -> String:
	if a==b:return "own"
	return str(state.get("relations",{}).get(pair(a,b),{}).get("status","neutral"))
static func peace(state: Dictionary) -> bool:
	return float(state.get("peaceUntilV276",0))>float(state.get("time",0))
static func at_war(state: Dictionary,a: int,b: int) -> bool:
	return a!=b and not peace(state) and relation(state,a,b)=="war"
static func log_conflict(state:Dictionary,entry:Dictionary)->void:
	if not state.has("conflictHistory"):state.conflictHistory=[]
	entry.time=state.time
	state.conflictHistory.push_front(entry)
	preload("res://scripts/world_annals.gd").record(state,entry)
	if state.conflictHistory.size()>96:state.conflictHistory.pop_back()

static func set_relation(state: Dictionary,a: int,b: int,status: String,assist:=false) -> void:
	Aside.breathe()
	if a==b or status not in ["neutral","friendly","war"]:return
	var previous:=relation(state,a,b)
	if previous==status and not terms(state,a,b).is_empty():return
	if status=="war" and not can_declare(state,a,b):return
	if previous!=status and (previous=="war" or status=="war"):
		log_conflict(state,{"kind":"war" if status=="war" else "peace","teams":[a,b]})
	if not state.has("relations"):state.relations={}
	var key:=pair(a,b);var tension: float=float(state.relations.get(key,{}).get("tension",0))
	var old:=terms(state,a,b)
	state.relations[key]={"tension":tension,"status":status,"since":state.time,"embargo":old.get("embargo",false),"truceUntil":old.get("truceUntil",0)}
	var current:Dictionary=state.relations[key]
	for field in ["contactAt","lastOffer","trust","lastExchange","tradePeriods"]:
		if old.has(field):current[field]=old[field]
	if status=="war":
		current.trust=0.
		current.tradePeriods=0
		current.erase("lastExchange")
	if old.get("allied",false):end_relief(state,a,b)
	if previous=="war":
		# A supporting alliance ends its expedition when the protected war ends.
		for helper in state.get("ages",[]).size():
			for defender:int in [a,b]:
				var enemy:=a if defender==b else b
				if int(terms(state,helper,enemy).get("supportFor",-1))==defender:
					set_relation(state,helper,enemy,"neutral")
		state.relations[key].truceUntil=float(state.time)+TRUCE
		state.relations[key].tension=minf(tension,25.)
	if status=="war":
		current.declaredBy=a
		if not assist:
			for ally in state.get("ages",[]).size():
				if ally==a or not terms(state,b,ally).get("allied",false) or at_war(state,a,ally):continue
				if ally==0:
					# A human ruler must opt in even if the treaty predates the attack.
					appeal(state,b,a)
				else:
					call_defence(state,b,ally,a)
	if not state.has("events"):state.events=[]
	var description: String="war" if status=="war" else "friendship" if status=="friendly" else "neutral"
	state.events.append({"time":state.time,"text":TranslationServer.translate("Realms %d / %d · %s") % [a+1,b+1,TranslationServer.translate(description)]})

static func end_relief(state:Dictionary,a:int,b:int)->void:
	for enemy in state.get("ages",[]).size():
		if enemy in [a,b]:continue
		if int(terms(state,a,enemy).get("supportFor",-1))==b:set_relation(state,a,enemy,"neutral")
		if int(terms(state,b,enemy).get("supportFor",-1))==a:set_relation(state,b,enemy,"neutral")

static func realm_name(team:int)->String:
	var names:Array=preload("res://scripts/match_setup.gd").NATIONS
	return TranslationServer.translate(names[team]) if team>=0 and team<names.size() else TranslationServer.translate("Realm %d")%(team+1)

# Claims can change. Identify the side attacked from the declaration, including
# campaigns saved before the declaration field was added.
static func defending(state:Dictionary,defender:int,enemy:int)->bool:
	if not at_war(state,defender,enemy):return false
	var conflict:=terms(state,defender,enemy)
	if conflict.has("supportFor"):return false
	if conflict.has("declaredBy"):return int(conflict.declaredBy)==enemy
	for item:Dictionary in state.get("conflictHistory",[]):
		if item.kind!="war" or item.teams.size()!=2:continue
		if pair(int(item.teams[0]),int(item.teams[1]))==pair(defender,enemy):
			return int(item.teams[0])==enemy
	return int(conflict.get("aggressor",-1))==enemy

static func appeal(state:Dictionary,ally:int,enemy:int)->void:
	var city:=capital(state,0)
	if city.is_empty() or not city.has("id") or not city.has("name"):return
	var message:=TranslationServer.translate("%s requests help against %s. Open Diplomacy to decide whether to enter the war.")%[realm_name(ally),realm_name(enemy)]
	var board=load("res://scripts/town_notice_board.gd")
	board.post(state,"defence:%d:%d:%d"%[ally,enemy,int(state.time)],"raid",city,message)

static func defence_block(state:Dictionary,defender:int,helper:int,enemy:int)->String:
	if helper in [defender,enemy] or not terms(state,defender,helper).get("allied",false) or not defending(state,defender,enemy):
		return TranslationServer.translate("A current defensive alliance and an attack on the protected realm are required.")
	if capital(state,defender).is_empty() or capital(state,helper).is_empty() or capital(state,enemy).is_empty():
		return TranslationServer.translate("A realm has lost its last town.")
	if at_war(state,helper,enemy):return TranslationServer.translate("Already fighting this enemy.")
	if not can_declare(state,helper,enemy):return TranslationServer.translate("A truce or alliance prevents intervention.")
	return ""

static func call_defence(state:Dictionary,defender:int,helper:int,enemy:int)->String:
	var error:=defence_block(state,defender,helper,enemy)
	if not error.is_empty():return error
	# Do not call the helpers' allies, or allow the call to become a war of conquest.
	set_relation(state,enemy,helper,"war",true)
	var support:=terms(state,helper,enemy)
	support.supportFor=defender
	support.contactAt=state.time
	state.events.append({"time":state.time,"text":TranslationServer.translate("%s joined the defence of %s against %s.")%[realm_name(helper),realm_name(defender),realm_name(enemy)]})
	return ""

static func change_player_relation(state: Dictionary,team: int,status: String) -> Dictionary:
	if team<1 or team>=state.get("ages",[0,0,0,0]).size() or status not in ["neutral","friendly","war"]:return {"error":"Invalid diplomatic order"}
	if status=="friendly" and at_war(state,0,team):return {"error":TranslationServer.translate("Agree on peace first.")}
	if status=="war" and not can_declare(state,0,team):return {"error":TranslationServer.translate("A truce or alliance prevents war.")}
	set_relation(state,0,team,status);return {"ok":true}
static func merchant_access(state: Dictionary,team: int,city: Dictionary) -> bool:
	return team==int(city.team) or (relation(state,team,int(city.team))=="friendly" and not terms(state,team,int(city.team)).get("embargo",false) and not city.get("blockedMerchants",{}).get(str(team),false))
static func block_merchants(state: Dictionary,city: Dictionary,team: int,blocked: bool) -> void:
	if not city.has("blockedMerchants"):city.blockedMerchants={}
	city.blockedMerchants[str(team)]=blocked
	if not blocked:return
	if not state.has("relations"):state.relations={}
	var key:=pair(int(city.team),team)
	if not state.relations.has(key):state.relations[key]={"status":"neutral","tension":0}
	var rel: Dictionary=state.relations[key]
	rel.tension=minf(100,float(rel.get("tension",0))+15)
static func tick(state: Dictionary,dt: float) -> void:
	Aside.breathe()
	state.diplomacyClock=float(state.get("diplomacyClock",0))+dt
	if state.diplomacyClock<60:return
	state.diplomacyClock=fmod(state.diplomacyClock,60.0)
	for key in state.get("relations",{}).keys():
		var rel: Dictionary=state.relations[key]
		if rel.status=="war":continue
		var parts:=str(key).split(":");var a:=int(parts[0]);var b:=int(parts[1]);var blocked:=bool(rel.get("embargo",false))
		for city in state.cities:
			if (int(city.team)==a and city.get("blockedMerchants",{}).get(str(b),false)) or (int(city.team)==b and city.get("blockedMerchants",{}).get(str(a),false)):blocked=true;break
		rel.tension=clampf(float(rel.get("tension",0))+(5 if blocked else -2),0,100)
		if blocked:
			var n:=sin(float(state.get("seed",1))*12.9+float(state.time)*78.2+a*23+b)*43758.54
			if n-floor(n)<float(rel.tension)/100.0*0.2:set_relation(state,a,b,"war")

# Persist the temperament on first use so a later seed change cannot rewrite history.
const OUTLOOKS := ["Merchant","Conqueror","Builder","Scholar","Defender"]
const TRUCE := 600.
# Review idle wars after an hour. Active marches have a longer hard limit.
const WAR_LENGTH := 3600.
const TRIBUTE := 15.

## An army on the march is not called home by the calendar, only by a long stalemate.
static func campaigning(state:Dictionary,a:int,b:int)->bool:
	var pact:=terms(state,a,b)
	var defender:=int(pact.get("supportFor",-1))
	var enemy:=int(pact.get("declaredBy",-1))
	var supporting:=defender>=0 and enemy in [a,b] and at_war(state,defender,enemy)
	for army:Dictionary in state.get("armies",[]):
		if int(army.team) not in [a,b] or army.get("path",[]).is_empty():continue
		# The contested city belongs to a third realm in a defensive pact.
		if supporting and int(army.get("reliefFor",-1))==defender and int(army.get("reliefEnemy",-1))==enemy:return true
		if not army.has("strike"):continue
		for city:Dictionary in state.cities:
			if city.id!=army.strike:continue
			if int(city.team) in [a,b] and int(city.team)!=int(army.team):return true
			if supporting and int(army.team)==enemy and int(city.team)==defender:return true
	return false

static func beaten(state:Dictionary,side:int,other:int,since:float)->bool:
	for entry:Dictionary in state.get("conflictHistory",[]):
		if float(entry.get("time",0))<since:break
		if entry.kind not in ["battle","siege"] or side not in entry.teams.map(func(t):return int(t)) or entry.get("winner")==null or int(entry.winner)!=other:continue
		var Strategy=load("res://scripts/ai_strategy.gd")
		return Strategy.realm_worth(state,side)<Strategy.realm_worth(state,other)*.6
	return false

## Two friendly realms that fear the same conqueror close ranks sooner.
static func shared_threat(state:Dictionary,a:int,b:int)->bool:
	for other:int in range(1,state.get("ages",[]).size()):
		if other==a or other==b:continue
		if relation(state,a,other)=="war" or relation(state,b,other)=="war":return true
	return false

static func outlook(state:Dictionary,team:int)->String:
	if team<=0:return "Player"
	if not state.has("rulers"):state.rulers={}
	var id:=str(team)
	if not state.rulers.has(id):
		state.rulers[id]=temperament(int(state.get("seed",0)),team,state.get("ages",[]).size()-1)
	return str(state.rulers[id])

# Peaceful rulers all befriend each other and no war could ever begin. A world
# with several rivals therefore always has one conqueror among them.
static func temperament(world_seed:int,team:int,rivals:int)->String:
	if rivals>=2:
		var warlike:=false
		for other in range(1,rivals+1):
			if OUTLOOKS[posmod(world_seed+other*3,OUTLOOKS.size())]=="Conqueror":warlike=true
		if not warlike and team==1+posmod(world_seed/OUTLOOKS.size(),rivals):return "Conqueror"
	return OUTLOOKS[posmod(world_seed+team*3,OUTLOOKS.size())]

static func terms(state:Dictionary,a:int,b:int)->Dictionary:
	return state.get("relations",{}).get(pair(a,b),{})

static func can_declare(state:Dictionary,a:int,b:int)->bool:
	var pact:=terms(state,a,b)
	return a!=b and not peace(state) and not pact.get("allied",false) and float(pact.get("truceUntil",0))<=float(state.time)

static func capital(state:Dictionary,team:int)->Dictionary:
	for city:Dictionary in state.get("cities",[]):
		if int(city.team)==team:return city
	return {}

static func tribute(state:Dictionary,payer:int,receiver:int,amount:float)->bool:
	Aside.breathe()
	var from_city:=capital(state,payer)
	var target:=capital(state,receiver)
	if amount<=0. or payer==receiver or from_city.is_empty() or target.is_empty():return false
	var funds:Dictionary=from_city.economy.realms[payer].resources
	var treasury:Dictionary=target.economy.realms[receiver].resources
	if float(funds.get("gold",0))<amount:return false
	funds.gold-=amount
	treasury.gold=float(treasury.get("gold",0))+amount
	return true

static func negotiate(state:Dictionary,a:int,b:int,action:String)->String:
	Aside.breathe()
	if a==b or capital(state,a).is_empty() or capital(state,b).is_empty():return TranslationServer.translate("Both realms need a town.")
	var pact:=terms(state,a,b)
	var status:=relation(state,a,b)
	match action:
		"alliance":
			if status!="friendly" or float(pact.get("tension",0))>20. or pact.get("embargo",false):
				return TranslationServer.translate("Open trade and friendly relations are required.")
			pact.allied=true
			pact.erase("proposal")
			for enemy in state.get("ages",[]).size():
				if enemy in [a,b]:continue
				for defender:int in [a,b]:
					var helper:=a if defender==b else b
					if not defending(state,defender,enemy) or at_war(state,helper,enemy):continue
					if helper==0:appeal(state,defender,enemy)
					elif defender!=0:call_defence(state,defender,helper,enemy)
		"embargo":
			if status=="war":return TranslationServer.translate("Trade is already blocked.")
			if pact.is_empty():
				set_relation(state,a,b,status)
				pact=terms(state,a,b)
			pact.embargo=not pact.get("embargo",false)
			if pact.embargo:
				pact.erase("proposal")
				pact.trust=maxf(0.,float(pact.get("trust",0))-20.)
				pact.allied=false
				end_relief(state,a,b)
				pact.tension=minf(100.,float(pact.get("tension",0))+18.)
		"accept","decline":
			var offer:=proposal(state,a,b)
			if a!=0 or offer.is_empty():return TranslationServer.translate("This offer is no longer available.")
			pact.erase("proposal")
			pact.lastOffer=state.time
			if action=="accept":
				if offer=="alliance":return negotiate(state,a,b,"alliance")
				set_relation(state,a,b,"friendly")
		"tribute":
			if status!="war" or not tribute(state,a,b,TRIBUTE):return TranslationServer.translate("Peace requires %d gold in your capital.")%TRIBUTE
			set_relation(state,a,b,"neutral")
			terms(state,a,b).truceUntil=float(state.time)+2.*TRUCE
		_:
			return TranslationServer.translate("Unknown treaty.")
	return ""

# Choose the same visible enemy objective as a partner already at war.
# The ally must still know the town and pass its own strength/route checks.
static func common_front(state:Dictionary,team:int,town:Dictionary)->bool:
	var enemy:=int(town.team)
	if not at_war(state,team,enemy):return false
	for ally in state.get("ages",[]).size():
		if ally in [team,enemy] or not terms(state,team,ally).get("allied",false):continue
		if not at_war(state,ally,enemy):continue
		var goal:=terms(state,ally,enemy)
		if goal.get("aggressor")==ally and goal.get("claim")==town.id:return true
		if state.get("aiCampaign",{}).get(str(ally),{}).get("target")==town.id:return true
	return false

static func claim(state:Dictionary,team:int,town:Dictionary)->bool:
	Aside.breathe()
	if not at_war(state,team,town.team) or state.get("explored",[]).size()<=team:return false
	if not state.explored[team].has("%d:%d"%[town.c,town.r]):return false
	var pact:=terms(state,team,town.team)
	if pact.has("claim"):return false
	pact.claim=town.id
	pact.claimName=town.name
	pact.aggressor=team
	pact.objective={"industry":"Ore deposits","food":"Farmland","port":"Harbour"}.get(town.get("economicRole",""),"Border town")
	return true

# Only an actual delivery from another realm builds trust. Splitting a
# hold into several goods or partial unloads cannot multiply the reward.
static func delivery(state:Dictionary,buyer:Dictionary,source_id:int)->void:
	Aside.breathe()
	if not buyer.has("team") or source_id<0:return
	for source:Dictionary in state.get("cities",[]):
		if source.get("id")!=source_id:continue
		var a:=int(buyer.team)
		var b:=int(source.team)
		if a==b or not merchant_access(state,b,buyer):return
		var pact:=terms(state,a,b)
		if pact.is_empty():return
		var period:=floori(float(state.time)/120.)
		if int(pact.get("lastExchange",-1))==period:return
		pact.lastExchange=period
		pact.tradePeriods=int(pact.get("tradePeriods",0))+1
		pact.trust=minf(100.,float(pact.get("trust",0))+6.)
		pact.tension=maxf(0.,float(pact.get("tension",0))-3.)
		return

static func proposal(state:Dictionary,a:int,b:int)->String:
	var pact:=terms(state,a,b)
	var offer:Dictionary=pact.get("proposal",{})
	if offer.is_empty() or float(offer.until)<=float(state.time) or pact.get("embargo",false) or float(pact.get("tension",0))>20.:return ""
	if offer.action=="friendly" and relation(state,a,b)=="neutral":return "friendly"
	if offer.action=="alliance" and relation(state,a,b)=="friendly" and not pact.get("allied",false):return "alliance"
	return ""

static func envoy_message(team:int,action:String)->String:
	var names:Array=preload("res://scripts/match_setup.gd").NATIONS
	var name:String=TranslationServer.translate(names[team]) if team>=0 and team<names.size() else TranslationServer.translate("Realm %d")%(team+1)
	var text:=TranslationServer.translate("%s offers a defensive alliance.") if action=="alliance" else TranslationServer.translate("%s offers friendship and open trade.")
	return text%name

static func offer_treaty(state:Dictionary,team:int,action:String)->void:
	var pact:=terms(state,0,team)
	if float(state.time)-float(pact.get("lastOffer",-1800.))<1800.:return
	pact.lastOffer=state.time
	pact.proposal={"action":action,"until":float(state.time)+600.}
	if not state.has("events"):state.events=[]
	state.events.append({"time":state.time,"text":envoy_message(team,action)+" "+TranslationServer.translate("Open Diplomacy to reply.")})

static func contacts(state:Dictionary)->Dictionary:
	Aside.breathe()
	# Hearing from a scout or discovering a border town opens diplomatic
	# contact. It does not reveal the capital or bypass trade visibility.
	var known:={}
	for team in state.get("explored",[]).size():
		var explored:Dictionary=state.explored[team]
		for town:Dictionary in state.cities:
			if town.team==team or known.has(pair(team,town.team)):continue
			if outskirts_seen(explored,town):known[pair(team,town.team)]=true
	var occupied:={}
	for u:Dictionary in state.get("units",[]):
		if float(u.get("hp",0))>0. and not u.get("garrison",false):
			occupied[Vector2i(u.team,u.get("armyId",0))]=true
	var seen:={}
	for army:Dictionary in state.get("armies",[]):
		if army.get("embarked")!=null or army.get("hiddenInBandV274",false) or not occupied.has(Vector2i(army.team,army.get("id",0))):continue
		var tile:=Vector2i(army.c,army.r)
		for offset:Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			for other:int in seen.get(tile+offset,[]):
				if other!=army.team:known[pair(other,army.team)]=true
		if not seen.has(tile):seen[tile]=[]
		seen[tile].append(int(army.team))
	# Crews can exchange news at sea or hail a shore patrol. This opens
	# contact only, with no free map knowledge or trade access.
	for ship:Dictionary in state.get("ships",[]):
		if float(ship.get("hp",0))<=0.:continue
		var tile:=Vector2i(ship.c,ship.r)
		for offset:Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			for other:int in seen.get(tile+offset,[]):
				if other!=ship.team:known[pair(other,ship.team)]=true
		if not seen.has(tile):seen[tile]=[]
		seen[tile].append(int(ship.team))
	return known

## Tiles around a town centre whose fields and roads give it away.
const CONTACT_RADIUS:=2

## A scout meets a realm when he sees the town itself, its outskirts or one
## of its villages and suburbs, not only the single centre tile.
static func outskirts_seen(explored:Dictionary,town:Dictionary)->bool:
	var c:=int(town.c);var r:=int(town.r)
	for dc in range(-CONTACT_RADIUS,CONTACT_RADIUS+1):
		for dr in range(-CONTACT_RADIUS,CONTACT_RADIUS+1):
			if explored.has("%d:%d"%[c+dc,r+dr]):return true
	for key in town.get("districts",{}):
		if explored.has(str(key)):return true
	return false

static func review_realms(state:Dictionary)->void:
	Aside.breathe()
	var capitals:={}
	var encounters:=contacts(state)
	for city:Dictionary in state.get("cities",[]):
		var team:=int(city.team)
		if team>0:city.rulerOutlook=outlook(state,team)
		if not capitals.has(team):capitals[team]=city
	for a:int in capitals:
		for b:int in capitals:
			if a>=b:continue
			var pact:=terms(state,a,b)
			if relation(state,a,b)=="war":
				if pact.has("claim"):
					for city:Dictionary in state.cities:
						if city.id==pact.claim and city.team==pact.aggressor:
							set_relation(state,a,b,"neutral")
							break
					if relation(state,a,b)!="war":continue
				var duration:=float(state.time)-float(pact.get("since",state.time))
				if not pact.has("since"):pact.since=state.time
				if duration>=WAR_LENGTH and a>0 and (duration>=2.5*WAR_LENGTH or not campaigning(state,a,b)):
					set_relation(state,a,b,"neutral")
				elif duration>=480. and a>0:
					for side:int in [a,b]:
						if capitals[side].economy.realms[side].get("needsShortage",false) or beaten(state,side,b if side==a else a,float(pact.since)):
							negotiate(state,side,b if side==a else a,"tribute")
							break
				continue
			if not pact.has("contactAt"):
				if not encounters.has(pair(a,b)) and relation(state,a,b)!="friendly":continue
				if pact.is_empty():
					if not state.has("relations"):state.relations={}
					pact={"status":"neutral","tension":0.,"since":state.time}
					state.relations[pair(a,b)]=pact
				pact.contactAt=state.time
			if pact.has("proposal") and proposal(state,a,b).is_empty():pact.erase("proposal")
			if pact.get("embargo",false) or float(pact.get("tension",0))>10. or float(pact.get("truceUntil",0))>float(state.time):continue
			var types:=[outlook(state,a),outlook(state,b)]
			var friendly:=relation(state,a,b)=="friendly"
			var duration:=float(state.time)-float(pact.contactAt)
			var trust:=float(pact.get("trust",0))
			var open:bool="Merchant" in types or "Defender" in types or duration>=300.
			var partners:=int(pact.get("tradePeriods",0))>=4 and trust>=24.
			if partners:open=true
			if not friendly and open and ("Conqueror" not in types or partners):
				if a==0:offer_treaty(state,b,"friendly")
				else:set_relation(state,a,b,"friendly")
			elif friendly and not pact.get("allied",false) and (shared_threat(state,a,b) or partners or trust>=18. and ("Defender" in types or trust>=36.)) and float(state.time)-float(pact.get("since",0))>=300.:
				if a==0:offer_treaty(state,b,"alliance")
				else:negotiate(state,a,b,"alliance")
