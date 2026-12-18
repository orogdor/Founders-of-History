extends RefCounted

const Raids=preload("res://scripts/world_raids.gd")
const Armies=preload("res://scripts/army_management.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")

static func near(a:Dictionary,b:Dictionary)->bool:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))<=1

static func passage(state:Dictionary,cart:Dictionary)->void:
	if Diplomacy.peace(state) or cart.has("roadLoss") or cart.get("goods",{}).is_empty():return
	if cart.has("traderId") or cart.has("exchangeCity"):return
	var enemy:Dictionary={}
	for army:Dictionary in state.get("armies",[]):
		if not near(army,cart) or army.get("embarked")!=null or Armies.units(state,army).is_empty():continue
		if army.team==cart.team:return
		if Diplomacy.at_war(state,army.team,cart.team):enemy=army
	var camp:Dictionary={}
	if enemy.is_empty():
		for site:Dictionary in state.get("landmarks",[]):
			if near(site,cart) and Raids.is_raider(site):
				camp=site
				break
		if camp.is_empty():return
		for hero:Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
			if hero.get("phase")=="roam" and near(hero,cart):
				hero.safePassages=int(hero.get("safePassages",0))+1
				return
	var town:Dictionary={}
	for city:Dictionary in state.get("cities",[]):
		if city.id==cart.get("to"):town=city
	if town.is_empty():return
	for key:String in cart.goods:
		var stolen:=minf(2.,float(cart.goods[key])*.25)
		if stolen<=0.:continue
		var recipient:=camp
		if not enemy.is_empty():recipient=enemy
		if not recipient.has("spoils"):recipient.spoils={}
		recipient.spoils[key]=float(recipient.spoils.get(key,0))+stolen
		cart.goods[key]-=stolen
		cart.roadLoss={key:stolen}
		town.lastAmbush={"c":cart.c,"r":cart.r,"time":state.time,"bandits":enemy.is_empty(),"good":key,"amount":stolen}
		break

# A free hero may choose a patrol after higher-priority requests and rescues.
static func route(state:Dictionary,hero:Dictionary,pathfinder:Callable)->Array:
	for city:Dictionary in state.cities:
		var loss:Dictionary=city.get("lastAmbush",{})
		if not loss.get("bandits",false) or float(state.time)-float(loss.time)>480. or loss.has("patrol"):continue
		if absi(hero.c-loss.c)+absi(hero.r-loss.r)>6:continue
		var path:Variant=pathfinder.call(hero,loss,int(city.team))
		if path is Array and not path.is_empty():
			loss.patrol=hero.id
			return path
	return []
