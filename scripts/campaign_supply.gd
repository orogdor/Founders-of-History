extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Relations=preload("res://scripts/diplomacy_rules.gd")
const Armies=preload("res://scripts/army_management.gd")
const Move=preload("res://scripts/world_movement.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Economy=preload("res://scripts/economy_rules.gd")

## In the field soldiers hunt, fish and gather, so stores cover only this share of a meal.
const FIELD_SHARE:=.5

static func distance(a:Dictionary,b:Dictionary)->int:
	return maxi(absi(int(a.c)-int(b.c)),absi(int(a.r)-int(b.r)))

static func troops(state:Dictionary,army:Dictionary)->Array:
	return Armies.units(state,army).filter(func(u):return u.kind not in ["scout","transport","warship"])

static func record(city:Dictionary,now:float,message:String)->void:
	if not city.has("chronicle"):city.chronicle=[]
	city.chronicle.push_front({"minute":floori(now/60.),"text":message})
	if city.chronicle.size()>12:city.chronicle.pop_back()

static func surplus(city:Dictionary,now:float=-1.,minimum:float=3.)->float:
	Aside.breathe()
	var realm:Dictionary=city.economy.realms[city.team]
	if realm.get("needsShortage",false) or realm.get("foodShortage",false):return 0.
	var daily:=float(realm.pop)*Economy.MEAL
	var reserve:=daily*maxf(minimum,float(city.get("pantryReserve",3)))
	if now>=0.:
		# Only reduce the additional overnight requirement by meals already
		# delivered to homes. Never draw private food or the public reserve.
		var held:=maxf(0.,float(city.get("wellbeingHouseholds",{}).get("food",0.)))
		reserve=maxf(reserve,daily*Economy.reserve_hours(city,now)-held)
	return maxf(0.,Needs.food_total(realm.resources)-reserve)

static func provisions(city:Dictionary,request:float,manifest:Dictionary={},now:float=-1.)->float:
	Aside.breathe()
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var left:=minf(request,surplus(city,now))
	var total:=0.
	for key:String in Economy.DATA.data.food_keys:
		if left<=.00001:break
		if float(stock.get(key,0))<=0.:continue
		var nutrition:=float(Economy.DATA.data.food_nutrition[key])
		if nutrition<=0.:continue
		var take:=minf(left/nutrition,stock[key])
		stock[key]-=take
		manifest[key]=take
		left-=take*nutrition
		total+=take*nutrition
	return total

# City orders also allow a quartermaster to pay a local producer
# at the loading point. The recipient still needs a real wagon.
static func contract_budget(city:Dictionary)->float:
	if not city.get("armyFoodOrders",int(city.team)>0) or city.get("familyAccounts",{}).is_empty():return 0.
	var realm:Dictionary=city.economy.realms[city.team]
	if realm.get("foodShortage",false) or realm.get("needsShortage",false):return 0.
	if Needs.food_total(realm.resources)<Economy.MEAL*float(realm.pop)*2.:return 0.
	var wages:=maxf(15.,float(city.get("wagesPaid",0))+float(city.get("unfundedWages",0)))
	var reserve:=maxf(wages,float(city.get("treasuryReserve",0)))
	return maxf(0.,float(realm.resources.get("gold",0))-reserve)

static func purchase_rations(city:Dictionary,now:float,missing:float,manifest:Dictionary={},space:=INF)->float:
	Aside.breathe()
	if missing<=.00001:return 0.
	var budget:=contract_budget(city)
	if budget<=.00001:return 0.
	var stock:Dictionary=city.economy.realms[city.team].resources
	var before:=float(stock.get("gold",0))
	var keep:=maxf(3.,maxf(float(city.get("pantryReserve",0)),Economy.reserve_hours(city,now)))
	var sites:=preload("res://scripts/district_context.gd").all_buildings(city)
	var meals:=preload("res://scripts/land_market.gd").meal_contract(city,sites,missing,before-budget,manifest,space,keep)
	city.armyMealsBought=float(city.get("armyMealsBought",0))+meals
	city.armyFoodSpent=float(city.get("armyFoodSpent",0))+(before-float(stock.gold))
	return meals

static func issue(units:Array,amount:float)->void:
	if units.is_empty():return
	for unit:Dictionary in units:unit.rations=float(unit.get("rations",0))+amount/units.size()

static func incoming(state:Dictionary,army:Dictionary)->Dictionary:
	for wagon:Dictionary in state.get("supplyWagons",[]):
		if wagon.team==army.team and wagon.army==army.get("id",0) and not wagon.get("returning",false):return wagon
	return {}

static func wagon_limit(city:Dictionary)->float:
	var limit:=12.
	for b:Dictionary in preload("res://scripts/district_context.gd").all_buildings(city):
		if b.get("disabled",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
		if b.type=="warehouse":limit=maxf(limit,18.)
		if b.type=="cartwright" and float(b.get("assigned",0))>=.5 and not b.get("shopClosed",false):return 30.
	return limit

static func dispatch(state:Dictionary,army:Dictionary,need:float,path:Callable)->void:
	Aside.breathe()
	var team:=int(army.team)
	if int(state.ages[team])<1 or not incoming(state,army).is_empty():return
	var towns:Array=state.cities.filter(func(c):return c.team==team and not c.get("besieged",false) and distance(c,army)<=16 and distance(c,army)>0 and (surplus(c,state.time)>.01 or contract_budget(c)>.01))
	towns.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
	for city:Dictionary in towns:
		var route:Variant=path.call(city,army,team)
		if not route is Array or route.is_empty() or route.size()>20:continue
		var manifest:={}
		var requested:=minf(wagon_limit(city),need)
		var load:=provisions(city,requested,manifest,state.time)
		load+=purchase_rations(city,state.time,requested-load,manifest)
		if load<=0.:continue
		state.nextWagon=int(state.get("nextWagon",0))+1
		state.supplyWagons.append({"id":state.nextWagon,"from":city.id,"army":army.get("id",0),"team":team,"manifest":manifest,"cargo":load,"c":city.c,"r":city.r,"path":route,"departed":state.time})
		record(city,state.time,TranslationServer.translate("Army wagon dispatched with %.1f meals.")%load)
		return

static func intercept(state:Dictionary,cart:Dictionary)->bool:
	Aside.breathe()
	var guards:=0
	var attackers:={}
	for army:Dictionary in state.armies:
		if distance(army,cart)>0 or army.get("embarked")!=null:continue
		if army.team==cart.team:
			guards+=troops(state,army).size()
		elif Relations.at_war(state,army.team,cart.team):
			var team:=int(army.team)
			if not attackers.has(team):attackers[team]=[]
			attackers[team].append_array(troops(state,army))
	var winner:=-1
	var strength:=guards
	for team:int in attackers:
		var count:int=attackers[team].size()
		if count>strength or (count==strength and winner>=0 and team<winner):
			strength=count
			winner=team
	if winner<0:return false
	issue(attackers[winner],cart.cargo)
	for town:Dictionary in state.cities:
		if town.id==cart.from and town.team==cart.team:record(town,state.time,TranslationServer.translate("An enemy seized a supply wagon."))
	return true

# Find a safe unloading point. A full cellar, severed road or captured
# home does not destroy cargo or give it to the new ruler.
static func return_destination(state:Dictionary,cart:Dictionary,path:Callable)->Dictionary:
	Aside.breathe()
	var towns:Array=state.cities.filter(func(c):return c.team==cart.team and not c.get("besieged",false))
	towns.sort_custom(func(a,b):return (-1 if a.id==cart.from else distance(a,cart))<(-1 if b.id==cart.from else distance(b,cart)))
	for town:Dictionary in towns:
		if free_storage(town)<.00001:continue
		var route:Variant=[] if distance(town,cart)==0 else path.call(cart,town,cart.team)
		if not route is Array or (route.is_empty() and distance(town,cart)>0):continue
		cart.path=route
		cart.returnTown=town.id
		return town
	return {}

static func free_storage(city:Dictionary)->float:
	var stock:Dictionary=city.economy.realms[city.team].resources
	var sites:=preload("res://scripts/district_context.gd").all_buildings(city)
	return maxf(0.,Economy.storage_limit(sites,"bread")-Economy.food_storage_total(stock))

static func unload(city:Dictionary,cart:Dictionary)->bool:
	Aside.breathe()
	var free:=free_storage(city)
	var stock:Dictionary=city.economy.realms[city.team].resources
	for key:String in cart.manifest.keys():
		var amount:=minf(free,float(cart.manifest[key]))
		stock[key]=float(stock.get(key,0))+amount
		cart.manifest[key]-=amount
		cart.cargo=maxf(0.,float(cart.cargo)-amount*float(Economy.DATA.data.food_nutrition[key]))
		free-=amount
		if cart.manifest[key]<.00001:cart.manifest.erase(key)
	if cart.manifest.is_empty():return true
	cart.erase("returnTown")
	return false

static func advance(state:Dictionary,dt:float,path:Callable,passable:Callable)->void:
	Aside.breathe()
	if dt<=0.:return
	for cart:Dictionary in state.get("supplyWagons",[]).duplicate():
		if intercept(state,cart):
			state.supplyWagons.erase(cart)
			continue
		var target:Dictionary={}
		if not cart.get("returning",false):
			for army:Dictionary in state.armies:
				if army.team==cart.team and army.get("id",0)==cart.army and army.get("embarked")==null and not troops(state,army).is_empty():
					target=army
					break
			# A legitimate twenty-tile journey may exceed twenty minutes.
			# Turn back on stalled progress or after a prolonged chase.
			if target.is_empty() or float(state.time)-float(cart.get("lastStep",cart.departed))>1200. or float(state.time)-float(cart.departed)>2400.:
				cart.returning=true
				cart.path=[]
				cart.travelClock=0.
				cart.erase("retry")
				target={}
		if cart.get("returning",false):
			for town:Dictionary in state.cities:
				if town.id==cart.get("returnTown") and town.team==cart.team and not town.get("besieged",false):
					target=town
					break
			if target.is_empty() or (not cart.path.is_empty() and not passable.call(cart.path.front())):
				if float(cart.get("retry",0))>float(state.time):continue
				target=return_destination(state,cart,path)
				if target.is_empty():
					cart.retry=float(state.time)+30.
					continue
		if distance(cart,target)>0:
			var blocked:bool=cart.path.is_empty() or not passable.call(cart.path.front())
			var diverted:bool=not blocked and distance(cart.path.back(),target)>1
			if blocked or (diverted and float(cart.get("retry",0))<=float(state.time)):
				if float(cart.get("retry",0))>float(state.time):continue
				cart.retry=float(state.time)+30.
				var route:Variant=path.call(cart,target,cart.team)
				if not route is Array or route.is_empty():continue
				cart.path=route
			# Test every crossed tile, including intermediate tiles when a
			# catch-up step traverses several road segments.
			var step:=func(a,b):
				cart.lastStep=state.time
				Roads.record_step(state,a,b,"caravan",state.time)
				if intercept(state,cart):cart.seized=true
				# A company can step onto the route before its old endpoint.
				# End this movement tick at the first rendezvous, even on fast-forward.
				elif distance(cart,target)==0:cart.path.clear()
			var enter:=func(tile):return not cart.get("seized",false) and passable.call(tile)
			Move.advance_settler(cart,dt,false,func(a,b):return Roads.freight_boost(state,a,b,state.time,int(cart.team)),step,enter)
			if cart.get("seized",false):
				state.supplyWagons.erase(cart)
				continue
		if distance(cart,target)>0:continue
		if cart.get("returning",false):
			if not unload(target,cart):continue
			record(target,state.time,TranslationServer.translate("A returning wagon unloaded its unused supplies."))
		else:
			issue(troops(state,target),cart.cargo)
			target.lastSupplyAt=state.time
			target.lastSupplyMeals=cart.cargo
		state.supplyWagons.erase(cart)

# Collect local requests before distributing supplies. The same share of
# each order is met if several companies draw on one town at once.
static func review(state:Dictionary,path:Callable)->void:
	Aside.breathe()
	if not state.has("supplyWagons"):state.supplyWagons=[]
	var local:={}
	var companies:=[]
	for town:Dictionary in state.cities:
		town.besieged=false
		town.siegeForces=0
		town.provisionsIssued=0.
		town.armyMealsBought=0.
		town.armyFoodSpent=0.
		local[Vector3i(town.c,town.r,town.team)]={"town":town,"orders":[],"demand":0.}
	for army:Dictionary in state.armies:
		if army.get("embarked")!=null:continue
		var units:=troops(state,army)
		if units.is_empty():
			army.erase("hungry")
			army.erase("shortageReviews")
			continue
		var held:=0.
		for u:Dictionary in units:held+=float(u.get("rations",0))
		var town:Dictionary=local.get(Vector3i(army.c,army.r,army.team),{})
		var eaten:=Economy.MEAL*(1. if not town.is_empty() else FIELD_SHARE)
		var daily:=units.size()*Economy.MEAL
		var target:=7.
		var refill:=4.
		# A company at a working depot can pack for the whole night while
		# workers are delivering food. An expedition still takes seven rations per soldier.
		if not town.is_empty() and town.town.get("residentLife",{}).has("workPhases") and fposmod(state.time,Economy.Shifts.DAY)<Economy.SHIFT_LENGTH:
			target=Economy.NIGHT_MEALS+1.
			refill=target-1.
		# A company with a long road ahead packs for all of it while the town can spare it.
		var road:=float(army.get("marchMinutes",0.))
		if not army.get("path",[]).is_empty():road=maxf(road,army.path.size()*1.25+4.)
		if not town.is_empty() and road*FIELD_SHARE>target:
			target=road*FIELD_SHARE
			refill=target-1.
		var company:={"army":army,"units":units,"daily":daily,"held":held,"eaten":eaten,"need":daily*target-held if held<daily*refill else 0.}
		companies.append(company)
		if company.need>0. and not town.is_empty():
			town.orders.append(company)
			town.demand+=company.need
	for depot:Dictionary in local.values():
		if depot.demand<=0.:continue
		var issued:=provisions(depot.town,depot.demand,{},state.time)
		issued+=purchase_rations(depot.town,state.time,depot.demand-issued)
		depot.town.provisionsIssued=issued
		for company:Dictionary in depot.orders:
			var share:=issued*float(company.need)/float(depot.demand)
			company.held+=share
			company.need-=share
	# Apply hunger first, then compute every siege before sending any carts.
	for company:Dictionary in companies:
		var army:Dictionary=company.army
		var units:Array=company.units
		var ration:=float(company.held)/units.size()
		var short:=ration<float(company.eaten)-.00001
		for u:Dictionary in units:
			u.rations=maxf(0.,ration-float(company.eaten))
			u.supplyPenalty=clampf(float(u.get("supplyPenalty",0))+(6. if short else -9.),0.,36.)
		army.hungry=units.size() if short else 0
		army.shortageReviews=int(army.get("shortageReviews",0))+1 if short else 0
		if units.size()<3 or short:continue
		for town:Dictionary in state.cities:
			if distance(army,town)<=1 and Relations.at_war(state,army.team,town.team):
				town.besieged=true
				town.siegeForces+=units.size()
	for company:Dictionary in companies:
		var army:Dictionary=company.army
		var order:=minf(company.need,float(company.daily)*7.-float(company.held))
		if order>.01 and company.held<float(company.daily)*4.:dispatch(state,army,order,path)
		if int(army.team)<=0 or army.shortageReviews<3:continue
		# A company already at a depot should wait for the next shift.
		# Keep a rendezvous with an incoming wagon instead of sending both
		# across the map after a different store every minute.
		var cart:=incoming(state,army)
		# A few loaves on the way are no reason to stand and starve.
		if not cart.is_empty() and float(cart.cargo)<float(company.daily)*(2.5 if cart.path.size()<=3 else 5.):cart={}
		# A town that has nothing left cannot feed a company by letting it wait there.
		var stop:Dictionary=local.get(Vector3i(army.c,army.r,army.team),{})
		var barren:bool=not stop.is_empty() and army.shortageReviews>=5 and surplus(stop.town,state.time)<.5 and state.cities.any(func(c):return c.team==army.team and distance(c,army)>0 and surplus(c,state.time)>company.units.size())
		if (not stop.is_empty() and not barren) or not cart.is_empty():
			if not army.get("path",[]).is_empty():
				army.path=[]
				army.travelClock=0.
				army.travelDuration=0.
			continue
		# An attacker nearer to his goal than to his stores presses on.
		if army.has("strike") and not army.get("path",[]).is_empty() and not state.cities.any(func(c):return c.team==army.team and distance(c,army)<army.path.size()):continue
		var depots:Array=state.cities.filter(func(c):return c.team==army.team and not c.get("besieged",false) and (not barren or distance(c,army)>0 and surplus(c,state.time)>company.units.size()))
		depots.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
		for depot:Dictionary in depots:
			if distance(depot,army)==0:break
			if not army.get("path",[]).is_empty() and distance(army.path.back(),depot)==0:break
			var route:Variant=path.call(army,depot,army.team)
			if route is Array and not route.is_empty():
				army.path=route
				army.travelClock=0.
				break

static func report(state:Dictionary,army:Dictionary)->String:
	Aside.breathe()
	var units:=troops(state,army)
	if units.is_empty():return TranslationServer.translate("No field troops to provision.")
	var held:=0.
	for u:Dictionary in units:held+=float(u.get("rations",0))
	var tip:=TranslationServer.translate("Provisions · %.1f meals (%.1f min) · Hungry units %d")%[held,held/(units.size()*Economy.MEAL*(1. if state.get("cities",[]).any(func(c):return c.team==army.team and distance(c,army)==0) else FIELD_SHARE)),army.get("hungry",0)]
	var cart:=incoming(state,army)
	if not cart.is_empty():
		tip+="\n"+TranslationServer.translate("Supply wagon · %.1f meals · %d tiles remaining")%[cart.cargo,cart.path.size()]
	elif army.has("lastSupplyAt"):
		tip+="\n"+TranslationServer.translate("Last delivery · %.1f meals · %d min ago")%[army.lastSupplyMeals,floori((float(state.time)-float(army.lastSupplyAt))/60.)]
	return tip
