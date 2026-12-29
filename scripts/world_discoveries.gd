class_name WorldDiscoveries
extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Grid=preload("res://scripts/campaign_grid.gd")
const MASK:=0xffffffff
const DIRS:=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

static func imul(a: int,b: int) -> int:
	var lo: int=(a&65535)*(b&65535)
	var mid: int=((a>>16)&65535)*(b&65535)+(a&65535)*((b>>16)&65535)
	return (lo+(mid<<16))&MASK

static func location_hash(a: int,b: int,seed: int) -> float:
	var value: int=imul((a+143)*374761393,(b+197)*668265263)^imul(seed,2246822519)
	value=imul(value^(value>>13),1274126177)
	return float((value^(value>>16))&MASK)/4294967296.0

static func text_hash(text: String) -> float:
	var value: int=2166136261
	for i in text.length():value=imul(value^text.unicode_at(i),16777619)
	return float(value)/4294967296.0

static func village_type(landmark: Dictionary) -> String:
	if landmark.get("kind")!="village":return ""
	return "raiders" if text_hash(str(landmark.id)+":kind")<0.42 else "traders"

static func village_layout(landmark: Dictionary) -> Array:
	Aside.breathe()
	var out: Array=[];var id:=str(landmark.id);var h:=text_hash(id)
	var add=func(type: String,x: float,z: float,angle: float):
		out.append({"type":type,"x":floorf(x+0.5),"z":floorf(z+0.5),"hp":1000,"ready":true,"team":-1,"buildingRotationV228":angle})
	add.call("hall",0,0,h*6.28)
	var houses:=6+floori(text_hash(id+"h")*3.0)
	var peaceful:=village_type(landmark)!="raiders"
	var street_village:=text_hash(id+"street")>.5
	var green:Array=[Vector2(-20,-18),Vector2(-5,-24),Vector2(12,-22),Vector2(25,-7),Vector2(21,12),Vector2(4,23),Vector2(-13,19),Vector2(-26,3)]
	for i in houses:
		var angle:=float(i)/houses*TAU+h*1.3
		var x:=cos(angle)*16;var z:=sin(angle)*14
		if peaceful:
			var p:Vector2=Vector2(-15 if i%2==0 else 15,-29+floori(float(i)/2.)*19) if street_village else green[i]
			x=p.x;z=p.y
		add.call("house",x,z,atan2(-x,-z))
		if peaceful and street_village:out.back().buildingRotationV228=PI*.5 if x<0 else -PI*.5
	if village_type(landmark)=="raiders":
		add.call("barracks",0,-24,atan2(0,24));add.call("archery",22,-10,atan2(-22,10))
		for i in 36:
			var angle:=float(i)/36*TAU;var x:=cos(angle)*36;var z:=sin(angle)*36*0.86
			var tx:=-sin(angle)*36;var tz:=cos(angle)*36*0.86;var rotation:=atan2(-tz,tx)
			var kind: String="watchtower" if i in [5,14,23,32] else "woodgate" if i==9 else "palisade"
			out.append({"type":kind,"x":floorf(x*10+0.5)/10,"z":floorf(z*10+0.5)/10,"hp":1000,"ready":true,"team":-1,"wallAngleV175":rotation,"buildingRotationV228":rotation,"wallRingV278":true})
	else:
		# A shared green, street frontage, small service yard and agricultural
		# plots make a village legible without dressing it as a miniature city.
		var economy: Dictionary=landmark.get("villageEconomy",{})
		var profile: Dictionary=VILLAGE_PROFILES.get(economy.get("profile","pastoral"),VILLAGE_PROFILES.pastoral)
		var stage:=int(economy.get("stage",0))
		for row in [["well",0,13],[profile.building,38,12],["farm",-41,13]]:
			add.call(row[0],row[1],row[2],atan2(-float(row[1]),-float(row[2])))
		if stage>=1:add.call("house",0,-53,0.)
		if stage>=2:add.call(str(profile.service),38,-35,0.)
		for p:Vector2 in [Vector2(-46,-22),Vector2(45,42)] if profile.building!="fisher" else [Vector2(-46,-22)]:
			add.call("field",p.x,p.y,0.)
			out.back().width=22.;out.back().depth=16.
	return out

static func create_landmarks(cells: Array,seed: int,starts: Array) -> Array:
	Aside.breathe()
	var candidates: Array=[]
	for cell in cells:
		if not cell.land or cell.mountain or cell.get("river",false) or float(cell.h)<=4 or float(cell.h)>=30:continue
		var near:=false
		for start in starts:
			if Vector2(float(cell.c)-float(start.c),float(cell.r)-float(start.r)).length()<5:near=true;break
		if near:continue
		candidates.append({"cell":cell,"hash":location_hash(int(cell.c),int(cell.r),seed),"order":candidates.size()})
	candidates.sort_custom(func(a,b):return int(a.order)<int(b.order) if float(a.hash)==float(b.hash) else float(a.hash)<float(b.hash))
	var result: Array=[];var village:=0;var ruins:=0
	for candidate in candidates:
		var cell: Dictionary=candidate.cell
		var kind: String="village" if village<19 and (village<=ruins or ruins>=24) else "ruins"
		if (village if kind=="village" else ruins)>=(19 if kind=="village" else 24):continue
		var near:=false
		for found in result:
			if Vector2(float(found.c)-float(cell.c),float(found.r)-float(cell.r)).length()<10:near=true;break
		if near:continue
		if kind=="village":village+=1
		else:ruins+=1
		var number:=village if kind=="village" else ruins
		var reward: Dictionary=({"gold":30,"bread":12} if number%3==0 else {"wood":22,"bread":25}) if kind=="village" else ({"gold":55,"stone":15} if number%3==0 else {"science":35})
		result.append({"id":kind+"-"+str(number),"kind":kind,"c":int(cell.c),"r":int(cell.r),"claimedBy":null,"reward":reward})
		if village>=19 and ruins>=24:break
	return result

static func army_has_scout(state: Dictionary,army: Dictionary) -> bool:
	for unit in state.get("units",[]):
		if int(unit.team)==int(army.team) and float(unit.get("hp",0))>0 and not ArmyExperience.is_garrisoned(unit) and int(unit.get("armyId",0))==int(army.get("id",0)) and unit.kind=="scout":return true
	return false

static func frontier(c: int,r: int,seen: Dictionary) -> bool:
	for dr in range(-2,3):
		for dc in range(-2,3):
			if absi(dc)+absi(dr)>3:continue
			var x:=c+dc;var y:=r+dr
			if x>=0 and x<Grid.COLS and y>=0 and y<Grid.ROWS and not seen.has(str(x)+":"+str(y)):return true
	return false

# Hold an auto-scout through shoring, then give the player time to decide.
# Never choose a relic outcome for them or keep a scout circling an open site.
const SURVEY_GRACE:=90.
static func awaiting_survey(state:Dictionary,army:Dictionary)->bool:
	for site:Dictionary in state.get("landmarks",[]):
		if site.get("kind")!="ruins" or site.get("claimedBy")!=null or distance(army,site)!=0:continue
		if int(site.get("surveyStage",0))<1:return false
		var ready:=float(site.get("surveyReadyAt",0.))
		if float(state.time)<ready:return true
		if float(state.time)>=ready+SURVEY_GRACE:return false
		if not site.get("surveyNotified",false):
			site.surveyNotified=true
			var own:Dictionary={}
			for city:Dictionary in state.get("cities",[]):
				if int(city.team)==0 and (own.is_empty() or distance(city,site)<distance(own,site)):own=city
			if not own.is_empty():
				var note:=TranslationServer.translate("Survey ready at %d, %d. Open the ruins to examine the find. The explorer will move on shortly.")%[int(site.c)+1,int(site.r)+1]
				preload("res://scripts/town_notice_board.gd").post(state,"survey:"+str(site.id),"discovery",own,note,site)
		return true
	return false

static func exploration_path(state: Dictionary,grid: Array,army: Dictionary,passable: Callable) -> Variant:
	Aside.breathe()
	if army.is_empty() or not passable.call({"c":army.c,"r":army.r}):return null
	var seen: Dictionary=state.explored[army.team]
	var sites: Array=[]
	for landmark in state.get("landmarks",[]):
		if village_type(landmark)=="raiders" or int(landmark.get("surveyStage",0))>0:continue
		var distance:=absi(int(army.c)-int(landmark.c))+absi(int(army.r)-int(landmark.r))
		if landmark.get("claimedBy") == null and seen.has(str(int(landmark.c))+":"+str(int(landmark.r))) and distance<=16:
			sites.append({"landmark":landmark,"distance":distance,"order":sites.size()})
	sites.sort_custom(func(a,b):return int(a.order)<int(b.order) if a.distance==b.distance else a.distance<b.distance)
	var start:=Vector2i(int(army.c),int(army.r))
	for site in sites:
		var goal:=Vector2i(int(site.landmark.c),int(site.landmark.r))
		var route: Variant=Grid.find_path(grid,start,goal,func(_cell,p):return passable.call({"c":p.x,"r":p.y}))
		if route!=null and not route.is_empty():
			var result: Array=[]
			for p in route:result.append({"c":p.x,"r":p.y})
			return result
	var total:=Grid.COLS*Grid.ROWS
	var previous:=PackedInt32Array();previous.resize(total);previous.fill(-2)
	var queue:=PackedInt32Array();queue.resize(total)
	var first:=start.y*Grid.COLS+start.x;var head:=0;var tail:=1
	queue[0]=first;previous[first]=-1
	while head<tail:
		var key:=queue[head];head+=1
		var c:=key%Grid.COLS;var r:=floori(float(key)/Grid.COLS)
		if key!=first and frontier(c,r,seen):
			var result: Array=[];var current:=key
			while current!=first:
				result.append({"c":current%Grid.COLS,"r":floori(float(current)/Grid.COLS)})
				current=previous[current]
			result.reverse();return result
		for direction in DIRS:
			var x: int=c+direction.x;var y: int=r+direction.y
			if x<0 or x>=Grid.COLS or y<0 or y>=Grid.ROWS:continue
			var index:=y*Grid.COLS+x
			if previous[index]!=-2 or not passable.call({"c":x,"r":y}):continue
			previous[index]=key;queue[tail]=index;tail+=1
	return null

static func collect(state: Dictionary,team: int,pos: Dictionary) -> Dictionary:
	Aside.breathe()
	var found: Dictionary={}
	for landmark in state.get("landmarks",[]):
		if landmark.get("claimedBy")==null and int(landmark.c)==int(pos.c) and int(landmark.r)==int(pos.r):found=landmark;break
	if found.is_empty() or village_type(found)=="raiders":return {}
	if found.kind=="ruins":
		if team!=0 or int(found.get("surveyStage",0))!=0:return {}
		found.surveyStage=1
		found.surveyReadyAt=float(state.time)+RUIN_SURVEY_TIME
		if found.has("relic"):return announce(state,team,found,"The survey has begun. Return to this map marker to examine the find.")
		return announce(state,team,found,"The ruins' entrance is open. A clue was found under the threshold. You can continue exploring from the ruins' map marker.")
	found.claimedBy=team;found.claimedAt=state.time
	var earned:=award(state,team,pos,found.reward)
	if team==0:complete_link(state,found,earned)
	return announce(state,team,found,TranslationServer.translate("Friendly village discovered! %s")%", ".join(earned))

static func award(state: Dictionary,team: int,pos: Dictionary,reward: Dictionary) -> Array[String]:
	Aside.breathe()
	var earned: Array[String]=[]
	for kind in reward:
		var amount: float=reward[kind]
		if kind=="science":
			var research: Dictionary=state.research[team]
			if research.active!=null:research.progress[research.active]=float(research.progress.get(research.active,0))+amount
			else:research.discoveryInsight=float(research.get("discoveryInsight",0))+amount
			earned.append("+%.0f research" % amount);continue
		var city: Dictionary={};var distance:=2147483647
		for candidate in state.get("cities",[]):
			if int(candidate.team)!=team:continue
			var d:=absi(int(candidate.c)-int(pos.c))+absi(int(candidate.r)-int(pos.r))
			if d<distance:city=candidate;distance=d
		var stock: Dictionary={}
		if not city.is_empty():stock=city.economy.realms[team].resources
		else:
			var person: Dictionary={}
			for candidate in state.get("settlers",[]):
				if int(candidate.team)==team:person=candidate;break
			if not person.is_empty():
				if not person.has("cargo"):person.cargo={}
				stock=person.cargo
			else:
				if not state.has("discoveryBank"):state.discoveryBank={}
				if not state.discoveryBank.has(str(team)):state.discoveryBank[str(team)]={}
				stock=state.discoveryBank[str(team)]
		stock[kind]=float(stock.get(kind,0))+amount
		earned.append("+%.0f %s" % [amount,TranslationServer.translate("food" if kind=="bread" else str(kind))])
	return earned

static func announce(state: Dictionary,team: int,found: Dictionary,message: String) -> Dictionary:
	if found.has("title"):message=str(found.title)+" · "+message
	if team==0:
		if not state.has("events"):state.events=[]
		state.events.append({"time":state.time,"text":message})
		if state.events.size()>40:state.events.pop_front()
	return {"landmark":found,"text":message}

const TRADE_RANGE:=22
const BASE_OFFERS:=[
	{"id":"sell_wood","label":"Sell 20 wood","give":{"wood":20},"get":{"gold":9}},
	{"id":"sell_stone","label":"Sell 20 stone","give":{"stone":20},"get":{"gold":11}},
	{"id":"sell_pottery","label":"Sell 5 clay pots","give":{"pottery":5},"get":{"gold":14}},
	{"id":"buy_food","label":"Buy 25 food","give":{"gold":12},"get":{"bread":25}},
	{"id":"buy_clay","label":"Buy 15 clay","give":{"gold":8},"get":{"clay":15}},
	{"id":"buy_plank","label":"Buy 10 planks","give":{"gold":10},"get":{"plank":10}},
	{"id":"buy_wood","label":"Buy 20 wood","give":{"gold":12},"get":{"wood":20}},
	{"id":"buy_stone","label":"Buy 15 stone","give":{"gold":12},"get":{"stone":15}}
]
const ERA_OFFERS:=[[],
	[{"id":"sell_copper","label":"Sell 10 copper","give":{"copper":10},"get":{"gold":14}},{"id":"buy_tin","label":"Buy 6 tin","give":{"gold":15},"get":{"tin":6}},{"id":"buy_bronze","label":"Buy 5 bronze","give":{"gold":22},"get":{"bronze":5}},{"id":"sell_cutstone","label":"Sell 10 cut stone","give":{"cutstone":10},"get":{"gold":16}}],
	[{"id":"buy_iron","label":"Buy 8 iron","give":{"gold":20},"get":{"iron":8}},{"id":"sell_weapons","label":"Sell 5 weapons","give":{"weapons":5},"get":{"gold":26}},{"id":"buy_coal","label":"Buy 10 coal","give":{"gold":12},"get":{"coal":10}}],
	[{"id":"buy_cloth","label":"Buy 6 cloth","give":{"gold":18},"get":{"cloth":6}},{"id":"sell_grain","label":"Sell 20 grain","give":{"grain":20},"get":{"gold":12}}],
	[{"id":"buy_paper","label":"Buy 8 paper","give":{"gold":20},"get":{"paper":8}},{"id":"buy_spices","label":"Buy 4 spices","give":{"gold":24},"get":{"spices":4}}],
	[{"id":"buy_steel","label":"Buy 6 steel","give":{"gold":30},"get":{"steel":6}},{"id":"buy_machines","label":"Buy 3 machines","give":{"gold":48},"get":{"machines":3}},{"id":"sell_machines","label":"Sell 3 machines","give":{"machines":3},"get":{"gold":40}}],
	[{"id":"buy_fuel","label":"Buy 8 fuel","give":{"gold":28},"get":{"fuel":8}}]
]

static func distance(a: Dictionary,b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func village_age(state: Dictionary,landmark: Dictionary) -> int:
	var best:=2147483647;var nearest: Dictionary={}
	for city in state.get("cities",[]):
		if city.get("districtOf")!=null:continue
		var value:=distance(city,landmark)
		if value<best:best=value;nearest=city
	return clampi(int(state.ages[nearest.team]),0,6) if not nearest.is_empty() else 0

static func trade_offers(age: int) -> Array:
	var offers: Array=BASE_OFFERS.duplicate()
	for era in range(1,clampi(age,0,6)+1):offers=ERA_OFFERS[era].duplicate()+offers
	return offers.slice(0,12)

static func trade_town(state: Dictionary,landmark: Dictionary,team:=0) -> Dictionary:
	var nearest: Dictionary={};var best:=TRADE_RANGE+1
	for city in state.get("cities",[]):
		if int(city.team)!=team or city.get("districtOf")!=null:continue
		var value:=distance(city,landmark)
		if value<best:best=value;nearest=city
	return nearest

const VILLAGE_BASE:=1000000

# A mature fair can hold two retail lots for resale. These are purchase
# targets for travelling merchants, never part of the village's harvest.
const FAIR_CAP:= {"machines":6., "steel":12.}
const FAIR_RETAIL:= ["buy_machines","buy_steel"]

static func industrial_fair(site:Dictionary,age:int)->bool:
	return age>=5 and int(site.get("villageEconomy",{}).get("stage",0))>=2 and not site.get("destroyedV276",false) and village_type(site)=="traders"

# Both purchase menus and the actual transaction recheck the buyer's
# age, access and room, including goods already on the way to its stores.
static func town_offers(state:Dictionary,site:Dictionary,town:Dictionary,age:int)->Array:
	var offers:=village_offers(site,age)
	if not offers.any(func(offer):return offer.id in FAIR_RETAIL):return offers
	var allowed:bool=not town.is_empty() and int(state.ages[town.team])>=5 and not town.get("besieged",false) and not town.get("tradeDisabled",false)
	if allowed and site.get("claimedBy")!=null:
		allowed=preload("res://scripts/diplomacy_rules.gd").merchant_access(state,int(town.team),{"team":site.claimedBy})
	if not allowed:return offers.filter(func(offer):return offer.id not in FAIR_RETAIL)
	var sites:=preload("res://scripts/district_context.gd").all_buildings(town)
	var pending:=EconomyRules.Access.incoming_goods(state,town)
	var stock:Dictionary=town.economy.realms[town.team].resources
	for offer:Dictionary in offers.duplicate():
		if offer.id not in FAIR_RETAIL:continue
		var key:String=offer.get.keys()[0]
		if float(stock.get(key,0))+float(pending.get(key,0))+float(offer.get[key])>EconomyRules.storage_limit(sites,key):offers.erase(offer)
	return offers

static func village_id(site:Dictionary)->int:
	return -VILLAGE_BASE-int(site.r)*Grid.COLS-int(site.c)

static func trade_with_village(state: Dictionary,landmark_id: String,offer_id: String,team:=0) -> Dictionary:
	Aside.breathe()
	var landmark: Dictionary={}
	for candidate in state.get("landmarks",[]):
		if str(candidate.id)==landmark_id:landmark=candidate;break
	if landmark.is_empty() or village_type(landmark)!="traders":return {"error":"This is not a merchant village."}
	if team>=state.explored.size() or not state.explored[team].has(str(int(landmark.c))+":"+str(int(landmark.r))):return {"error":"The village has not been discovered yet."}
	var town:=trade_town(state,landmark,team)
	if town.is_empty():return {"error":"None of your towns is near the village (22 tiles)."}
	var offer: Dictionary={}
	for candidate in town_offers(state,landmark,town,village_age(state,landmark)):
		if candidate.id==offer_id:offer=candidate;break
	if offer.is_empty():return {"error":"This village does not trade these goods at the moment."}
	var stock: Dictionary=town.economy.realms[team].resources
	for key in offer.give:
		if float(stock.get(key,0))<float(offer.give[key]):return {"error":"The town "+str(town.name)+" does not have enough: "+str(key)+"."}
	for key in offer.give:stock[key]=float(stock.get(key,0))-float(offer.give[key])
	for key in offer.get:stock[key]=float(stock.get(key,0))+float(offer.get[key])
	var economy: Dictionary=landmark.get("villageEconomy",{})
	if not economy.is_empty():
		for key in offer.give:
			var delivered: String="bread" if key in ["fish","grain"] else key
			economy.stock[delivered]=float(economy.stock.get(delivered,0))+float(offer.give[key])
		for key in offer.get:economy.stock[key]=float(economy.stock.get(key,0))-float(offer.get[key])
		var day:=floori(float(state.time)/DAY)
		if int(economy.get("lastTradeDay",-1))!=day:
			economy.tradeDays=int(economy.get("tradeDays",0))+1
			economy.lastTradeDay=day
	# Instant village offers exchange one good for gold, without a caravan.
	var buying:bool=offer.give.has("gold")
	var goods:Dictionary=offer.get if buying else offer.give
	var gold:float=offer.give.gold if buying else offer.get.gold
	var village:={"id":village_id(landmark),"villageStop":true}
	if goods.size()==1:
		var good:String=goods.keys()[0]
		var qty:=float(goods[good])
		preload("res://scripts/trade_policy.gd").sale(state,-1,village if buying else town,town if buying else village,good,qty,gold/qty)
	landmark.tradesV276=int(landmark.get("tradesV276",0))+1
	town.lastVillageTrade={"village":landmark_id,"offer":offer_id,"at":state.get("time",0.)}
	return {"ok":true,"town":town.name,"text":TranslationServer.translate(offer.label)+" — "+str(town.name)}

const RUIN_SURVEY_TIME:=36.0
const DAY:=1440.0
const VILLAGE_PROFILES:={
	"fish":{"name":"Fishing village","work":"Fishing","building":"fisher","service":"cellar","food":21,"goods":{"fish":25},"uses":{"wood":5,"pottery":2}},
	"forest":{"name":"Forest village","work":"Forestry and hunting","building":"lumber","service":"pottery_kiln","food":13,"goods":{"wood":22},"uses":{"stone":5,"pottery":2}},
	"pastoral":{"name":"Herding village","work":"Herding","building":"pasture","service":"market","food":16,"goods":{"grain":18},"uses":{"wood":4,"stone":4}}
}
const IMPORTS:=[
	{"id":"sell_food","label":"Sell 15 food","give":{"bread":15},"get":{"gold":8}},
	{"id":"sell_fish","label":"Sell 12 fish","give":{"fish":12},"get":{"gold":7}},
	{"id":"sell_grain","label":"Sell 15 grain","give":{"grain":15},"get":{"gold":8}}
]
const LOCAL_EXPORTS:=[
	{"id":"buy_fish","label":"Buy 15 fish","give":{"gold":9},"get":{"fish":15}},
	{"id":"buy_grain","label":"Buy 15 grain","give":{"gold":9},"get":{"grain":15}},
	{"id":"buy_pottery","label":"Buy 5 clay pots","give":{"gold":16},"get":{"pottery":5}}
]

static func find_site(state: Dictionary,id: String) -> Dictionary:
	for site in state.get("landmarks",[]):
		if str(site.id)==id:return site
	return {}

static func party_at(state: Dictionary,site: Dictionary,team:=0) -> bool:
	for person in state.get("settlers",[]):
		if int(person.team)==team and person.get("embarked")==null and distance(person,site)==0:return true
	for army in state.get("armies",[]):
		if int(army.team)!=team or army.get("embarked")!=null or army.get("hiddenInBandV274",false) or distance(army,site)!=0:continue
		for unit in state.get("units",[]):
			if int(unit.get("armyId",0))==int(army.get("id",0)) and int(unit.team)==team and float(unit.get("hp",0))>0 and not ArmyExperience.is_garrisoned(unit):return true
	return false

static func site_clue(state: Dictionary,grid: Array,site: Dictionary) -> Dictionary:
	Aside.breathe()
	var options: Array=[]
	for kind in ["ruins","water","trade"]:
		var target: Dictionary={}
		var best:=24 if kind=="water" else 60
		var candidates: Array=grid if kind=="water" else state.landmarks
		for candidate in candidates:
			if kind=="water" and (not candidate.get("river",false) or not candidate.get("land",false)):continue
			if kind=="ruins" and (candidate.kind!="ruins" or candidate.get("claimedBy")!=null):continue
			if kind=="trade" and village_type(candidate)!="traders":continue
			var d:=distance(candidate,site)
			if d>0 and d<best:
				best=d;target=candidate
		if not target.is_empty():options.append({"kind":kind,"c":int(target.c),"r":int(target.r),"id":str(target.get("id",""))})
	return options[floori(text_hash(str(site.id)+":survey")*options.size())] if not options.is_empty() else {}

static func clue_text(clue: Dictionary) -> String:
	if clue.is_empty():return TranslationServer.translate("A local inscription describing life in the settlement was found.","player_hero")
	var where:="%d:%d" % [int(clue.c)+1,int(clue.r)+1]
	match str(clue.kind):
		"ruins":return TranslationServer.translate("A mark carved in stone points to other ruins · %s","player_hero")%where
		"water":return TranslationServer.translate("A drawing of an old water system shows the river intake · %s","player_hero")%where
		"trade":return TranslationServer.translate("Trade marks lead to a village that survived the ages · %s","player_hero")%where
	return ""

# A preserved record can be verified at the place it actually named.
# Link by ID, never by object reference, since saves duplicate dictionaries.
static func linked_site(state:Dictionary,site:Dictionary)->Dictionary:
	var clue:Dictionary=site.get("surveyClue",{})
	if clue.get("kind") not in ["trade","ruins"]:return {}
	var other:=find_site(state,str(clue.get("id","")))
	if other.is_empty() or other.get("claimedBy")!=null or other.has("recordFrom"):return {}
	return other

static func complete_link(state:Dictionary,site:Dictionary,earned:Array[String])->void:
	if not site.has("recordFrom") or site.has("recordVerifiedAt"):return
	var original:=find_site(state,str(site.recordFrom))
	if original.get("ruinResolution")!="preserved" or original.get("recordTarget")!=site.id:return
	site.recordVerifiedAt=state.time
	original.recordVerifiedAt=state.time
	earned.append(TranslationServer.translate("Earlier inscription confirmed at this site"))
	earned.append_array(award(state,0,site,{"science":12}))

## The entrance is the same detail-map landmark as the strategy click.
## The marker is supplied only by the active scene, never read from a save.
const ENTRANCE_RADIUS:=10.5
static func adventurer_at(state:Dictionary,site:Dictionary,entrance:Variant)->bool:
	if not entrance is Vector2 or site.get("kind")!="ruins":return false
	var p:Variant=state.get("playerHero")
	if not p is Dictionary or p.get("calling","")=="" or float(p.get("hp",0.))<=0.:return false
	var at:Variant=p.get("location")
	if not at is Dictionary or not at.has("x") or not at.has("z"):return false
	if int(at.get("c",-1))!=int(site.c) or int(at.get("r",-1))!=int(site.r):return false
	return Vector2(float(at.x),float(at.z)).distance_to(entrance)<=ENTRANCE_RADIUS

static func survey(state: Dictionary,grid: Array,site: Dictionary,action: String,entrance:Variant=null) -> Dictionary:
	Aside.breathe()
	if site.get("kind")!="ruins" or site.get("claimedBy")!=null:return {"error":"This site has already been explored."}
	if entrance!=null:
		if not adventurer_at(state,site,entrance):return {"error":"Move closer to the entrance."}
	elif not party_at(state,site):return {"error":"Bring an explorer or settler to the ruins."}
	var stage:=int(site.get("surveyStage",0))
	if stage==0 and action=="survey":return collect(state,0,site)
	if action=="survey" and stage==1:
		if float(state.time)<float(site.surveyReadyAt):return {"error":"The passage still needs shoring up."}
		site.surveyStage=2
		site.surveyClue=site_clue(state,grid,site)
		var follow:=clue_text(site.surveyClue)
		var result:=announce(state,0,site,follow)
		result.clue=site.surveyClue
		return result
	if stage!=2 or action not in ["recover","preserve"]:return {"error":"Examine the find first."}
	site.claimedBy=0
	site.claimedAt=state.time
	site.ruinResolution="preserved" if action=="preserve" else "recovered"
	var reward: Dictionary={"science":20} if action=="preserve" else site.reward
	var earned:=award(state,0,site,reward)
	complete_link(state,site,earned)
	var message:=TranslationServer.translate("The site was preserved intact.") if action=="preserve" else TranslationServer.translate("The find was sent to the home settlement.")
	message+=" "
	if action=="preserve":
		var linked:=linked_site(state,site)
		if not linked.is_empty():
			linked.recordFrom=site.id
			site.recordTarget=linked.id
			message+=TranslationServer.translate("Confirm the inscription at %d, %d for 12 more research points.")%[int(linked.c)+1,int(linked.r)+1]+" "
	return announce(state,0,site,message+", ".join(earned)+".")

static func village_profile(grid: Array,landmark: Dictionary,forest_at:=Callable()) -> String:
	Aside.breathe()
	var c:=int(landmark.c);var r:=int(landmark.r)
	var trees:=0
	var wet:=false
	for dz in range(-1,2):
		for dx in range(-1,2):
			var x:=c+dx;var z:=r+dz
			if x<0 or x>=Grid.COLS or z<0 or z>=Grid.ROWS:continue
			var index:=z*Grid.COLS+x
			if index>=grid.size():continue
			var cell: Dictionary=grid[index]
			wet=wet or not cell.land or bool(cell.get("river",false))
			if cell.get("biome")=="forest" or (forest_at.is_valid() and forest_at.call(index)):trees+=1
	return "fish" if wet else "forest" if trees>=3 else "pastoral"

static func initialize_villages(state: Dictionary,grid: Array,forest_at:=Callable()) -> void:
	Aside.breathe()
	for landmark in state.get("landmarks",[]):
		if village_type(landmark)!="traders":continue
		if not landmark.has("nearbyGoods") and not grid.is_empty():
			var local:Dictionary={}
			for z in range(maxi(0,int(landmark.r)-1),mini(Grid.ROWS,int(landmark.r)+2)):
				for x in range(maxi(0,int(landmark.c)-1),mini(Grid.COLS,int(landmark.c)+2)):
					var index:=z*Grid.COLS+x
					if index>=grid.size():continue
					for good:String in grid[index].get("deposits",{}):
						if grid[index].deposits[good]:local[good]=true
			landmark.nearbyGoods=local.keys()
		if landmark.has("villageEconomy"):continue
		var key:=village_profile(grid,landmark,forest_at)
		var stock: Dictionary={"bread":37,"gold":48,"stone":12,"wood":9,"pottery":2,"clay":15}
		for good in VILLAGE_PROFILES[key].goods:stock[good]=VILLAGE_PROFILES[key].goods[good]
		landmark.villageEconomy={"profile":key,"stock":stock,"stage":0,"tradeDays":0,"day":floori(float(state.time)/DAY)}

static func village_needs(landmark: Dictionary) -> Dictionary:
	Aside.breathe()
	var economy: Dictionary=landmark.get("villageEconomy",{})
	if economy.is_empty():return {}
	var uses: Dictionary=VILLAGE_PROFILES[economy.profile].uses
	var needs: Dictionary={}
	var food:=float(economy.stock.get("bread",0))
	if food<36:needs.bread=ceili(36-food)
	for key in uses:
		var missing:=int(uses[key])*4-int(economy.stock.get(key,0))
		if missing>0:needs[key]=missing
	return needs

static func tick_villages(state: Dictionary) -> bool:
	Aside.breathe()
	var changed:=false
	var day:=floori(float(state.time)/DAY)
	for landmark in state.get("landmarks",[]):
		var economy: Dictionary=landmark.get("villageEconomy",{})
		if economy.is_empty() or int(economy.day)>=day:continue
		var profile: Dictionary=VILLAGE_PROFILES[economy.profile]
		var stock: Dictionary=economy.stock
		for next_day in range(maxi(int(economy.day)+1,day-15),day+1):
			var population:=14+int(economy.stage)*3
			var seasonal_food:=int(profile.food)-(4 if int(next_day/3)%4==3 else 0)
			var balance:=float(stock.bread)+seasonal_food-population
			# Fishing and farming villages can serve their own catch or grain before going hungry.
			for good:String in ["fish","grain"]:
				if balance>=7.:break
				var pantry:=maxf(0.,float(stock.get(good,0)))
				if pantry<=0.:continue
				var value:=float(preload("res://data/economy.json").data.food_nutrition.get(good,0))
				if value<=0.:continue
				var served:=minf(pantry,(7.-balance)/value)
				stock[good]=pantry-served
				balance+=served*value
			stock.bread=clampf(balance,0,100)
			var fed: bool=stock.bread>0
			var supplied:=true
			for key in profile.uses:
				supplied=supplied and float(stock.get(key,0))>=float(profile.uses[key])
				stock[key]=maxf(0,float(stock.get(key,0))-float(profile.uses[key]))
			for good in profile.goods:
				stock[good]=minf(120,float(stock.get(good,0))+float(profile.goods[good])*(1.0 if fed and supplied else 0.45 if fed else 0.2))
			var local:Array=landmark.get("nearbyGoods",[])
			var team:=-1 if landmark.get("claimedBy")==null else int(landmark.claimedBy)
			var age:int=int(state.ages[team]) if team>=0 and team<state.get("ages",[]).size() else 0
			for n in mini(local.size(),2+int(economy.stage)):
				var good:String=local[posmod(next_day+n,local.size())]
				if good=="game":good="meat"
				if good not in ["grain","fish","wood","stone","clay","water","meat","ore","copper","tin"]:continue
				if age<1 and good in ["ore","copper","tin"]:continue
				stock[good]=minf(120.,float(stock.get(good,0))+(3. if fed and supplied else 1.))
			stock.gold=float(stock.gold)+minf(maxf(0.,90.-float(stock.gold)),8. if fed else 3.)
			if int(economy.stage)==2 and fed:
				var service_good: String={"fish":"fish","forest":"pottery","pastoral":"grain"}[economy.profile]
				stock[service_good]=minf(120,float(stock.get(service_good,0))+7)
			var next_stage:=mini(2,floori(float(economy.tradeDays)/2.0))
			if fed and supplied and next_stage>int(economy.stage):
				economy.stage=int(economy.stage)+1;changed=true
		economy.day=day
	return changed

static func village_offers(landmark: Dictionary,age: int) -> Array:
	Aside.breathe()
	var economy: Dictionary=landmark.get("villageEconomy",{})
	if economy.is_empty():return trade_offers(age).filter(func(offer):return offer.id not in FAIR_RETAIL and offer.id!="sell_machines")
	var needs:=village_needs(landmark)
	var candidates:=IMPORTS+LOCAL_EXPORTS+trade_offers(age)
	var offers: Array=[]
	for offer in candidates:
		if offer.id in FAIR_RETAIL and not industrial_fair(landmark,age):continue
		var duplicate:=false
		for existing in offers:
			if existing.id==offer.id:duplicate=true;break
		if duplicate:continue
		var selling: bool=not offer.give.has("gold")
		var goods: Dictionary=offer.give if selling else offer.get
		var key: String=goods.keys()[0]
		if selling and not needs.has("bread" if key in ["fish","grain"] else key):continue
		var available: Dictionary=economy.stock
		var good: String=offer.get.keys()[0]
		var reserve:=16 if good=="bread" else 0
		if float(available.get(good,0))-reserve>=float(offer.get[good]):offers.append(offer)
	return offers
