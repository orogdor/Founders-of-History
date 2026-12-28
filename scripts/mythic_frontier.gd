extends RefCounted
## Regional effects of living camps. Simulation time only, no dependency on a map view.
const Water=preload("res://scripts/mythic_water.gd")
const Tribes=preload("res://scripts/mythic_tribes.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const District=preload("res://scripts/district_context.gd")

# Trial values for the still-open human/clan diplomacy design.
const PARLEY_TIME:=480.
const TRADE_INTERVAL:=180.
const PACT_TIME:=600.
const METAL:=2
const TIMBER:=6
const WATCH_MEALS:=4
const WATCH_TIME:=180.
const WATCH_INTERVAL:=300.
const SHOCK_TIME:=180.

static func distance_squared(a:Dictionary,b:Dictionary)->int:
	var x:=int(a.c)-int(b.c)
	var y:=int(a.r)-int(b.r)
	return x*x+y*y

static func living(site:Dictionary)->bool:
	if site.get("cleared",false):return false
	for member:Dictionary in site.get("members",[]):
		if float(member.hp)>0.:return true
	return false

static func terms(site:Dictionary,team:int)->Dictionary:
	return site.get("safeConduct",{}).get(str(team),{})

static func standing(site:Dictionary,team:int,now:float)->int:
	if site.kind!="orc" or not site.get("settled",false) or not living(site):return 0
	if int(site.get("angerTeam",-1))==team or Tribes.nature_level(site,team)>=Tribes.nature_limit(site):return 0
	var deal:=terms(site,team)
	if float(deal.get("until",0.))<=now:return 0
	return 2 if deal.get("pact",false) else 1

static func end_deal(site:Dictionary,team:int,now:float)->bool:
	var ongoing:=float(terms(site,team).get("until",0.))>now
	site.get("safeConduct",{}).erase(str(team))
	return ongoing

static func honour(site:Dictionary,team:int,now:float)->bool:
	var pact:=standing(site,team,now)>0
	if not site.has("safeConduct"):site.safeConduct={}
	site.safeConduct[str(team)]={"pact":pact,"until":now+(PACT_TIME if pact else PARLEY_TIME)}
	return pact

static func nearest_town(state:Dictionary,site:Dictionary,team:int)->Dictionary:
	var best:Dictionary={}
	var d:=101
	for city:Dictionary in state.get("cities",[]):
		if int(city.team)!=team or city.get("districtOf")!=null or city.get("besieged",false) or city.get("tradeDisabled",false):continue
		var distance:=distance_squared(city,site)
		if distance>=d:continue
		d=distance
		best=city
	return best

static func stocks(city:Dictionary)->Dictionary:
	var team:=int(city.get("team",0))
	var realms:Array=city.get("economy",{}).get("realms",[])
	return realms[team].get("resources",{}) if team>=0 and team<realms.size() else {}

# Caller verifies physical presence. Use a single quote for the atlas, AI and payment.
static func quote(state:Dictionary,site:Dictionary,team:int,now:float)->Dictionary:
	if site.kind!="orc" or not site.get("settled",false) or not living(site) or team<0 or team>=state.get("ages",[]).size() or int(state.ages[team])<1:
		return {"error":TranslationServer.translate("Trade with settled orc clans begins in the Bronze Age.")}
	if Water.dry(site) or float(site.get("campStores",{}).get("wood",0.))<TIMBER+4:
		return {"error":TranslationServer.translate("The clan must replenish its water and timber first.")}
	if float(site.get("combatUntil",0.))>now or int(site.get("angerTeam",-1))==team:
		return {"error":TranslationServer.translate("The clan refuses to trade during hostilities.")}
	if Tribes.nature_level(site,team)>0.:
		return {"error":TranslationServer.translate("Rest the local forests and hunting grounds before trading.")}
	var wait:=ceili(float(site.get("nextHumanTrade",0.))-now)
	if wait>0:return {"error":TranslationServer.translate("The clan will trade again in %d s.")%wait}
	var city:=nearest_town(state,site,team)
	if city.is_empty():
		return {"error":TranslationServer.translate("Trade requires an open town within 10 tiles.")}
	var stock:=stocks(city)
	var metal:="bronze" if float(stock.get("bronze",0.))>=METAL else "iron"
	if float(stock.get(metal,0.))<METAL:
		return {"error":TranslationServer.translate("%s needs 2 bronze or 2 iron.")%city.name}
	var reserved:Dictionary=Economy.Access.incoming_goods(state,city)
	if float(stock.get("wood",0.))+float(reserved.get("wood",0.))+TIMBER>Economy.storage_limit(District.all_buildings(city),"wood"):
		return {"error":TranslationServer.translate("%s needs space for 6 wood.")%city.name}
	var offer:=TranslationServer.translate("%s · %d bronze for %d wood") if metal=="bronze" else TranslationServer.translate("%s · %d iron for %d wood")
	return {"stock":stock,"metal":metal,"text":offer%[city.name,METAL,TIMBER]}

static func barter(state:Dictionary,site:Dictionary,team:int,now:float)->Dictionary:
	var deal:=quote(state,site,team,now)
	if deal.has("error"):return deal
	deal.stock[deal.metal]-=METAL
	deal.stock.wood=float(deal.stock.get("wood",0.))+TIMBER
	site.campStores.wood-=TIMBER
	# Imported ingots stay with the clan and are recoverable as loot.
	site.loot[deal.metal]=float(site.loot.get(deal.metal,0.))+METAL
	site.nextHumanTrade=now+TRADE_INTERVAL
	var warning:=str(site.get("warnedArmy","")).split(":")
	if site.phase=="alert" and warning.size()>=2 and int(warning[-2])==team:
		site.phase="idle"
		site.erase("warnedArmy")
		site.erase("warningUntil")
		site.erase("parleyUntil")
	var pact:=honour(site,team,now)
	var result:=TranslationServer.translate("The clan will guard nearby roads and stores for 10 minutes.") if pact else TranslationServer.translate("Safe passage for 8 minutes. Trade again before it ends to secure a patrol.")
	return {"ok":true,"text":deal.text+" · "+result}

# A living goblin village remembers who stopped its last raid. An envoy
# can spend that leverage once. It does not pacify unrelated teams or camps.
const TRUCE_SECONDS:=900.
const TRUCE_MEALS:=6
static func truce(site:Dictionary,team:int,now:float)->bool:
	return site.kind=="goblin" and float(site.get("truceUntil",{}).get(str(team),0.))>now

static func repelled(site:Dictionary,city:Dictionary,raid:Dictionary,now:float,source:String)->void:
	var team:=int(city.team)
	if not site.has("repulses"):site.repulses={}
	if raid.has("frontierRecorded"):return
	raid.frontierRecorded=true
	site.repulses[str(team)]={"raid":str(raid.get("id","")),"time":now,"city":int(city.id)}
	var result:=TranslationServer.translate("%s protected %s. The stores are safe.")%[source,city.name]
	if team==0 and site.get("discovered",false) and living(site):
		result+=" "+TranslationServer.translate("Bring a settler or army to %d, %d. Offer 6 food for 15 minutes of peace in the creature atlas.")%[int(site.c)+1,int(site.r)+1]
	raid.frontierOutcome=result

static func truce_quote(state:Dictionary,site:Dictionary,team:int,now:float)->Dictionary:
	if site.kind!="goblin" or not living(site) or not site.get("repulses",{}).has(str(team)):return {}
	if truce(site,team,now):return {}
	if float(site.get("combatUntil",0.))>now or int(site.get("angerTeam",-1))==team:
		return {"error":TranslationServer.translate("The goblins will not bargain during hostilities.")}
	for raid:Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if int(raid.site)==int(site.id) and int(raid.get("team",-1))==team and raid.phase!="returning":
			return {"error":TranslationServer.translate("The goblins will negotiate after this raid.")}
	var city:=nearest_town(state,site,team)
	if city.is_empty():return {"error":TranslationServer.translate("A truce needs an open town within 10 tiles.")}
	var stock:=stocks(city)
	if not Economy.can_afford(stock,{"bread":TRUCE_MEALS}):
		return {"error":TranslationServer.translate("%s needs 6 food for a truce.")%city.name}
	return {"stock":stock,"text":TranslationServer.translate("%s pays 6 food. No raids from this village for 15 minutes.")%city.name}

static func buy_truce(state:Dictionary,site:Dictionary,team:int,now:float)->Dictionary:
	var deal:=truce_quote(state,site,team,now)
	if deal.is_empty():return {"error":TranslationServer.translate("Repel a raid from this village first.")}
	if deal.has("error"):return deal
	Economy.spend_resources(deal.stock,{"bread":TRUCE_MEALS})
	site.repulses.erase(str(team))
	if not site.has("truceUntil"):site.truceUntil={}
	site.truceUntil[str(team)]=now+TRUCE_SECONDS
	if not site.has("campStores"):site.campStores={"wood":0.,"food":0.}
	site.campStores.food=float(site.campStores.get("food",0.))+TRUCE_MEALS
	if str(site.get("warnedArmy","")).begins_with(str(team)+":"):
		site.erase("warnedArmy")
		site.erase("warningUntil")
		if site.phase=="alert":site.phase="idle"
	return {"ok":true,"text":TranslationServer.translate("Truce agreed. This goblin village will leave your people and wagons alone for 15 minutes.")}

static func watching(city:Dictionary,now:float)->bool:
	return float(city.get("villageWatchUntil",0.))>now and int(city.get("villageWatchTeam",-1))==int(city.team)

static func call_watch(city:Dictionary,now:float)->bool:
	if now<float(city.get("villageWatchReady",0.)):return false
	var stock:=stocks(city)
	if not Economy.can_afford(stock,{"bread":WATCH_MEALS}):return false
	Economy.spend_resources(stock,{"bread":WATCH_MEALS})
	city.villageWatchTeam=int(city.team)
	city.villageWatchUntil=now+WATCH_TIME
	city.villageWatchReady=now+WATCH_INTERVAL
	return true

static func loss(city:Dictionary,context:Dictionary,raid:Dictionary,now:float)->void:
	var record:={"id":str(raid.get("id","")),"kind":raid.kind,"until":now+SHOCK_TIME,"team":int(city.team),"c":context.c,"r":context.r}
	city.creatureLoss=record
	if context.has("village") and not is_same(context,city):context.creatureLoss=record.duplicate()

static func disrupted(place:Dictionary,team:int,now:float)->bool:
	var loss_:Dictionary=place.get("creatureLoss",{})
	return int(loss_.get("team",-1))==team and float(loss_.get("until",0.))>now

static func recover(place:Dictionary,raid:Dictionary)->void:
	if place.get("creatureLoss",{}).get("id") == raid.get("id",""):place.erase("creatureLoss")

# Compact, serialisable tile -> site indices. Only topology depends on revision.
# HP, diplomacy, patrols, and expired offerings are always read live.
static func index_passes(data:Dictionary,grid:Array)->void:
	var revision:=int(data.get("revision",0))
	if int(data.get("passRevision",-1))==revision and int(data.get("passCount",-1))==data.sites.size():return
	data.passRevision=revision
	data.passCount=data.sites.size()
	var tiles:={}
	for i in data.sites.size():
		var site:Dictionary=data.sites[i]
		if site.kind not in ["troll","bog_beast","orc","forest_spirit","stone_golem"]:continue
		if site.kind=="orc" and not site.get("settled",false):continue
		var radius:=3 if site.kind=="orc" else 2
		for x in range(-radius,radius+1):
			for y in range(-radius,radius+1):
				if x*x+y*y>radius*radius:continue
				var p:=Vector2i(int(site.c)+x,int(site.r)+y)
				if site.kind=="bog_beast":
					var cell:=Water.at(grid,p)
					if not cell.get("river",false) and not Water.wet_bank(cell):continue
				var key:="%d:%d"%[p.x,p.y]
				if not tiles.has(key):tiles[key]=[]
				tiles[key].append(i)
	data.passTiles=tiles

static func local_sites(state:Dictionary,at:Dictionary)->Array:
	var data:Dictionary=state.get("mythicWorld",{})
	var keys:Array=data.get("passTiles",{}).get("%d:%d"%[int(at.c),int(at.r)],[])
	var result:=[]
	for i in keys:
		if int(i)<data.sites.size():result.append(data.sites[int(i)])
	return result

# Only workplaces within the offended guardian's reach are affected.
# Overlapping guardians cannot stop production altogether.
static func work_factor(state:Dictionary,place:Dictionary,kind:String)->float:
	var logging:=kind=="lumber"
	var hunting:=kind=="hunter"
	if not logging and not hunting and kind not in ["mine","quarry","coppermine","tinmine","gem_mine"]:return 1.
	if not place.has("c") or not place.has("r"):return 1.
	var now:=float(state.get("time",0.))
	var team:=int(place.team)
	var rate:=1.
	for site:Dictionary in local_sites(state,place):
		if not living(site) or float(site.get("pacifiedUntil",0.))>now:continue
		if site.kind=="orc" and (logging or hunting) and Tribes.nature_level(site,team)>=Tribes.nature_limit(site):
			rate=minf(rate,.8)
		if int(site.get("angerTeam",-1))!=team or distance_squared(place,site)>2:continue
		if (logging and site.kind=="forest_spirit") or (not logging and not hunting and site.kind=="stone_golem"):rate=minf(rate,.65)
	return rate

static func patrol(state:Dictionary,at:Dictionary,team:int,now:float)->bool:
	for site:Dictionary in local_sites(state,at):
		if standing(site,team,now)==2:return true
	return false

static func escorted(state:Dictionary,at:Dictionary,team:int)->bool:
	for army:Dictionary in state.get("armies",[]):
		if int(army.team)!=team or army.get("embarked")!=null or army.get("hiddenInBandV274",false) or distance_squared(army,at)>1:continue
		for unit:Dictionary in state.get("units",[]):
			if int(unit.get("team",-1))==team and int(unit.get("armyId",0))==int(army.get("id",0)) and unit.get("garrison")==null and float(unit.get("hp",0))>0.:return true
	return false

# Only actual, moving public freight can prompt help. An individual merchant's
# private quest and any external trading accounts keep their own rules.
static func public_leg(cart:Dictionary,now:float)->bool:
	if cart.get("mode","road")!="road" or cart.get("path",[]).is_empty():return false
	if cart.has("privateFamily") or cart.has("exchangeCity") or cart.has("traderId") or cart.get("blocked",false):return false
	if float(cart.get("restLeft",0.))>0. or float(cart.get("retry",0.))>now:return false
	if cart.has("goods"):return cart.goods.values().any(func(amount):return float(amount)>0.)
	return float(cart.get("cargo",0.))>0.

static func hero_on_watch(state:Dictionary,at:Dictionary,team:int,now:float)->bool:
	for hero:Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
		var job:Dictionary=hero.get("patrol",{})
		if int(job.get("passTeam",-1))!=team or float(job.get("until",0.))<=now:continue
		if hero.get("phase","")=="roam" and distance_squared(hero,at)==0 and distance_squared(job,at)==0:return true
	return false

# Apply only to land freight entering the affected tile. Overlap takes the
# strongest penalty, never a stack. Returning by another route remains possible.
static func road_factor(state:Dictionary,at:Dictionary,team:int,now:float,planning:=false)->float:
	if now<float(state.get("peaceUntilV276",1200.)):return 1.
	var speed:=1.
	for site:Dictionary in local_sites(state,at):
		if not living(site) or float(site.get("pacifiedUntil",0.))>now:continue
		# A route planner must not use hazards in unexplored territory.
		if planning and team>=0 and team<state.get("explored",[]).size() and not state.explored[team].has("%d:%d"%[int(site.c),int(site.r)]):continue
		match site.kind:
			"orc":
				if standing(site,team,now)==2:return 1.
				if Tribes.nature_level(site,team)>=Tribes.nature_limit(site):speed=minf(speed,.7)
			"troll":
				var hour:=fposmod(8.+now/60.,24.)
				speed=minf(speed,.55 if hour>=18. or hour<6. else .8)
			"bog_beast":speed=minf(speed,.6)
	if speed<1. and (escorted(state,at,team) or hero_on_watch(state,at,team,now)):return 1.
	return speed
