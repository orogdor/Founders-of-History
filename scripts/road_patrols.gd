extends RefCounted

const Raids=preload("res://scripts/world_raids.gd")
const Armies=preload("res://scripts/army_management.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")

static func near(a:Dictionary,b:Dictionary)->bool:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))<=1

static func passage(state:Dictionary,cart:Dictionary,origin:Dictionary={})->void:
	if Diplomacy.peace(state) or cart.has("roadLoss") or cart.get("goods",{}).is_empty():return
	if cart.has("traderId") or cart.has("exchangeCity"):return
	var enemy:Dictionary={}
	for army:Dictionary in state.get("armies",[]):
		if not near(army,cart) or army.get("embarked")!=null or Armies.units(state,army).is_empty():continue
		if army.team==cart.team:return
		if Diplomacy.at_war(state,army.team,cart.team):enemy=army
	var protection:Dictionary={}
	if not origin.is_empty() and not state.get("portRoads",{}).is_empty():
		protection=state.portRoads.get(preload("res://scripts/world_roads.gd").road_key(origin,cart),{})
	var guarded:bool=protection.get("secure",false) and int(protection.get("team",-1))==int(cart.team)
	var camp:Dictionary={}
	if enemy.is_empty():
		for site:Dictionary in state.get("landmarks",[]):
			if near(site,cart) and Raids.is_raider(site):
				camp=site
				break
		if camp.is_empty():return
		if guarded:
			for port_city:Dictionary in state.get("cities",[]):
				if port_city.id==protection.city:
					port_city.portEscorts=int(port_city.get("portEscorts",0))+1
					break
			return
		for hero:Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
			if hero.get("phase")=="roam" and near(hero,cart):
				if not cart.has("guardedBy"):
					cart.guardedBy=hero.id
					hero.safePassages=int(hero.get("safePassages",0))+1
					if not cart.has("privateFamily"):
						for town:Dictionary in state.cities:
							if town.id!=cart.get("to"):continue
							town.guardedCarts=int(town.get("guardedCarts",0))+1
							if float(state.time)>=float(town.get("nextPatrolNews",0)):
								Supply.record(town,state.time,TranslationServer.translate("%s escorted a wagon past the ambush.")%hero.get("name",TranslationServer.translate("A traveller")))
								town.nextPatrolNews=float(state.time)+300.
				return
	var town:Dictionary={}
	for city:Dictionary in state.get("cities",[]):
		if city.id==cart.get("to"):town=city
	if town.is_empty():return
	for key:String in cart.goods:
		var stolen:=minf(2.,float(cart.goods[key])*.25)
		if guarded:stolen*=.5
		if stolen<=0.:continue
		var recipient:=camp
		if not enemy.is_empty():recipient=enemy
		if not recipient.has("spoils"):recipient.spoils={}
		recipient.spoils[key]=float(recipient.spoils.get(key,0))+stolen
		cart.goods[key]-=stolen
		cart.roadLoss={key:stolen}
		if not cart.has("privateFamily"):
			town.lastAmbush={"c":cart.c,"r":cart.r,"time":state.time,"bandits":enemy.is_empty(),"good":key,"amount":stolen}
		break

# A free hero may choose a patrol after higher-priority requests and rescues.
static func route(state:Dictionary,hero:Dictionary,pathfinder:Callable)->Array:
	var cases:=[]
	for city:Dictionary in state.cities:
		var loss:Dictionary=city.get("lastAmbush",{})
		if not loss.get("bandits",false) or float(state.time)-float(loss.time)>480. or loss.has("patrol"):continue
		var distance:=absi(hero.c-loss.c)+absi(hero.r-loss.r)
		if distance>6:continue
		if not state.get("landmarks",[]).any(func(site):return near(site,loss) and Raids.is_raider(site)):continue
		cases.append({"city":city,"loss":loss,"distance":distance})
	cases.sort_custom(func(a,b):return a.distance<b.distance)
	for choice:Dictionary in cases:
		var loss:Dictionary=choice.loss
		var path:Variant=[] if choice.distance==0 else pathfinder.call(hero,loss,int(choice.city.team))
		if not path is Array or (path.is_empty() and choice.distance!=0):continue
		loss.patrol=hero.id
		hero.patrol={"city":choice.city.id,"time":loss.time,"c":loss.c,"r":loss.r}
		return path
	return []

# Remain physically present for a short watch. Hero requests, private
# rescues and the hero's own needs always get checked before this.
static func watch(state:Dictionary,hero:Dictionary)->bool:
	var assignment:Dictionary=hero.get("patrol",{})
	if assignment.is_empty():return false
	var now:=float(state.time)
	var still_active:bool=state.get("landmarks",[]).any(func(site):return near(site,assignment) and Raids.is_raider(site))
	if not still_active or Diplomacy.peace(state) or now>float(assignment.time)+660. or now>=float(assignment.get("until",INF)):
		hero.erase("patrol")
		return false
	if int(assignment.c)!=int(hero.c) or int(assignment.r)!=int(hero.r):
		# Another job interrupted the route. Release the claim.
		for city:Dictionary in state.cities:
			var loss:Dictionary=city.get("lastAmbush",{})
			if city.id==assignment.city and loss.get("patrol")==hero.id and loss.time==assignment.time:loss.erase("patrol")
		hero.erase("patrol")
		return false
	if not assignment.has("until"):assignment.until=now+180.
	return true
