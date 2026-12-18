extends RefCounted

const Relations=preload("res://scripts/diplomacy_rules.gd")
const Armies=preload("res://scripts/army_management.gd")
const Move=preload("res://scripts/world_movement.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Economy=preload("res://scripts/economy_rules.gd")

static func distance(a:Dictionary,b:Dictionary)->int:
	return maxi(absi(int(a.c)-int(b.c)),absi(int(a.r)-int(b.r)))

static func troops(state:Dictionary,army:Dictionary)->Array:
	return Armies.units(state,army).filter(func(u):return u.kind not in ["scout","transport","warship"])

static func record(city:Dictionary,now:float,message:String)->void:
	if not city.has("chronicle"):city.chronicle=[]
	city.chronicle.push_front({"minute":floori(now/60.),"text":message})
	if city.chronicle.size()>12:city.chronicle.pop_back()

static func provisions(city:Dictionary,request:float,manifest:Dictionary={})->float:
	var realm:Dictionary=city.economy.realms[city.team]
	if realm.get("needsShortage",false):return 0.
	var stock:Dictionary=realm.resources
	var reserve:=float(realm.pop)*Economy.MEAL*maxf(3.,float(city.get("pantryReserve",3)))
	var left:=minf(request,maxf(0.,Needs.food_total(stock)-reserve))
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

static func issue(units:Array,amount:float)->void:
	if units.is_empty():return
	for unit:Dictionary in units:unit.rations=float(unit.get("rations",0))+amount/units.size()

static func dispatch(state:Dictionary,army:Dictionary,units:Array,need:float,path:Callable)->void:
	var team:=int(army.team)
	for wagon:Dictionary in state.supplyWagons:
		if wagon.team==team and wagon.army==army.get("id",0):return
	var towns:Array=state.cities.filter(func(c):return c.team==team and distance(c,army)<=16)
	towns.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
	for city:Dictionary in towns:
		var local:=distance(city,army)==0
		if not local and (int(state.ages[team])<1 or city.get("besieged",false)):continue
		var route:Variant=[] if local else path.call(city,army,team)
		if not local and (not route is Array or route.is_empty() or route.size()>20):continue
		var manifest:={}
		var load:=provisions(city,need if local else minf(12.,need),manifest)
		if load<=0.:continue
		if local:issue(units,load)
		else:
			state.nextWagon=int(state.get("nextWagon",0))+1
			state.supplyWagons.append({"id":state.nextWagon,"from":city.id,"army":army.get("id",0),"team":team,"manifest":manifest,"cargo":load,"c":city.c,"r":city.r,"path":route,"departed":state.time})
			record(city,state.time,TranslationServer.translate("Army wagon dispatched with %.1f meals.")%load)
		return

static func intercept(state:Dictionary,cart:Dictionary)->bool:
	for enemy:Dictionary in state.armies:
		if distance(enemy,cart)>0 or enemy.get("embarked")!=null or not Relations.at_war(state,enemy.team,cart.team):continue
		var raiders:=troops(state,enemy)
		if raiders.is_empty():continue
		for escort:Dictionary in state.armies:
			if escort.team==cart.team and escort.get("embarked")==null and distance(escort,cart)==0 and troops(state,escort).size()>=raiders.size():return false
		issue(raiders,cart.cargo)
		for town:Dictionary in state.cities:
			if town.id==cart.from:record(town,state.time,TranslationServer.translate("An enemy seized a supply wagon."))
		return true
	return false

static func advance(state:Dictionary,dt:float,path:Callable,passable:Callable)->void:
	for cart:Dictionary in state.get("supplyWagons",[]).duplicate():
		var target:Dictionary={}
		for army:Dictionary in state.armies:
			if army.team==cart.team and army.get("id",0)==cart.army and army.get("embarked")==null and not troops(state,army).is_empty():
				target=army
				break
		# A disbanded army, a ship or an abandoned chase sends the wagon home.
		if not cart.get("returning",false) and (target.is_empty() or float(state.time)-float(cart.departed)>1200.):
			cart.returning=true
			cart.path=[]
			cart.travelClock=0.
		if cart.get("returning",false):
			target=Relations.capital(state,cart.team)
			if target.is_empty():
				state.supplyWagons.erase(cart)
				continue
		if intercept(state,cart):
			state.supplyWagons.erase(cart)
			continue
		if distance(cart,target)>0:
			if cart.path.is_empty() or not passable.call(cart.path.front()):
				if float(cart.get("retry",0))>float(state.time):continue
				cart.retry=float(state.time)+30.
				var route:Variant=path.call(cart,target,cart.team)
				if not route is Array:continue
				cart.path=route
			Move.advance_settler(cart,dt,false,func(a,b):return Roads.road_boost(state,a,b,state.time),Callable(),passable)
		if distance(cart,target)>0:continue
		if intercept(state,cart):
			state.supplyWagons.erase(cart)
			continue
		if cart.get("returning",false):
			var stock:Dictionary=target.economy.realms[target.team].resources
			for key:String in cart.manifest:stock[key]=float(stock.get(key,0))+float(cart.manifest[key])
		else:issue(troops(state,target),cart.cargo)
		state.supplyWagons.erase(cart)

static func review(state:Dictionary,path:Callable)->void:
	if not state.has("supplyWagons"):state.supplyWagons=[]
	for town:Dictionary in state.cities:town.besieged=false
	for army:Dictionary in state.armies:
		if army.get("embarked")!=null:continue
		var units:=troops(state,army)
		if units.is_empty():continue
		var held:=0.
		for u:Dictionary in units:held+=float(u.get("rations",0))
		var daily:=units.size()*Economy.MEAL
		if held<daily*4.:dispatch(state,army,units,daily*7.-held,path)
		var hungry:=0
		# Pool the company's supplies, including newly joined units.
		held=0.
		for u:Dictionary in units:held+=float(u.get("rations",0))
		var ration:=held/units.size()
		for u:Dictionary in units:
			var short:=ration<Economy.MEAL-.00001
			u.rations=maxf(0.,ration-Economy.MEAL)
			u.supplyPenalty=clampf(float(u.get("supplyPenalty",0))+(6. if short else -9.),0.,36.)
			if short:hungry+=1
		army.hungry=hungry
		army.shortageReviews=int(army.get("shortageReviews",0))+1 if hungry>0 else 0
		if int(army.team)>0 and army.shortageReviews>=3 and army.get("path",[]).is_empty():
			var depots:Array=state.cities.filter(func(c):return c.team==army.team and not c.get("besieged",false) and not c.economy.realms[c.team].get("needsShortage",false))
			depots.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
			for depot:Dictionary in depots:
				if distance(depot,army)==0:break
				var return_path:Variant=path.call(army,depot,army.team)
				if return_path is Array and not return_path.is_empty():
					army.path=return_path
					break
		if units.size()<3 or hungry*2>units.size():continue
		for town:Dictionary in state.cities:
			if distance(army,town)<=1 and Relations.at_war(state,army.team,town.team):town.besieged=true
