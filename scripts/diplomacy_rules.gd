class_name DiplomacyRules
extends RefCounted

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
	if state.conflictHistory.size()>96:state.conflictHistory.pop_back()

static func set_relation(state: Dictionary,a: int,b: int,status: String,assist:=false) -> void:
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
	if previous=="war":
		state.relations[key].truceUntil=float(state.time)+TRUCE
		state.relations[key].tension=minf(tension,25.)
	if status=="war" and not assist:
		for ally in state.get("ages",[]).size():
			if ally!=a and terms(state,b,ally).get("allied",false) and relation(state,a,ally)!="war":
				set_relation(state,a,ally,"war",true)
	if not state.has("events"):state.events=[]
	var description: String="war" if status=="war" else "friendship" if status=="friendly" else "neutral"
	state.events.append({"time":state.time,"text":TranslationServer.translate("Realms %d / %d · %s") % [a+1,b+1,TranslationServer.translate(description)]})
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
const TRIBUTE := 15.

static func outlook(state:Dictionary,team:int)->String:
	if team<=0:return "Player"
	if not state.has("rulers"):state.rulers={}
	var id:=str(team)
	if not state.rulers.has(id):
		state.rulers[id]=OUTLOOKS[posmod(int(state.get("seed",0))+team*3,OUTLOOKS.size())]
	return str(state.rulers[id])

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
	if a==b or capital(state,a).is_empty() or capital(state,b).is_empty():return TranslationServer.translate("Both realms need a town.")
	var pact:=terms(state,a,b)
	var status:=relation(state,a,b)
	match action:
		"alliance":
			if status!="friendly" or float(pact.get("tension",0))>20. or pact.get("embargo",false):
				return TranslationServer.translate("Open trade and friendly relations are required.")
			pact.allied=true
		"embargo":
			if status=="war":return TranslationServer.translate("Trade is already blocked.")
			if pact.is_empty():
				set_relation(state,a,b,status)
				pact=terms(state,a,b)
			pact.embargo=not pact.get("embargo",false)
			if pact.embargo:
				pact.allied=false
				pact.tension=minf(100.,float(pact.get("tension",0))+18.)
		"tribute":
			if status!="war" or not tribute(state,a,b,TRIBUTE):return TranslationServer.translate("Peace requires %d gold in your capital.")%TRIBUTE
			set_relation(state,a,b,"neutral")
			terms(state,a,b).truceUntil=float(state.time)+2.*TRUCE
		_:
			return TranslationServer.translate("Unknown treaty.")
	return ""

static func claim(state:Dictionary,team:int,town:Dictionary)->bool:
	if not at_war(state,team,town.team) or state.get("explored",[]).size()<=team:return false
	if not state.explored[team].has("%d:%d"%[town.c,town.r]):return false
	var pact:=terms(state,team,town.team)
	if pact.has("claim"):return false
	pact.claim=town.id
	pact.claimName=town.name
	pact.aggressor=team
	pact.objective={"industry":"Ore deposits","food":"Farmland","port":"Harbour"}.get(town.get("economicRole",""),"Border town")
	return true

static func review_realms(state:Dictionary)->void:
	var capitals:={}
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
				if duration>=1800. and a>0:
					set_relation(state,a,b,"neutral")
				elif duration>=480. and a>0:
					for side:int in [a,b]:
						if capitals[side].economy.realms[side].get("needsShortage",false):
							negotiate(state,side,b if side==a else a,"tribute")
							break
				continue
			if a==0 or pact.get("embargo",false) or float(pact.get("tension",0))>10.:continue
			if state.get("explored",[]).size()<=b:continue
			if not state.explored[a].has("%d:%d"%[capitals[b].c,capitals[b].r]) or not state.explored[b].has("%d:%d"%[capitals[a].c,capitals[a].r]):continue
			var types:=[outlook(state,a),outlook(state,b)]
			if "Conqueror" in types:continue
			if relation(state,a,b)=="neutral" and ("Merchant" in types or "Defender" in types):
				set_relation(state,a,b,"friendly")
			elif relation(state,a,b)=="friendly" and "Defender" in types and float(state.time)-float(pact.get("since",0))>=300.:
				negotiate(state,a,b,"alliance")
