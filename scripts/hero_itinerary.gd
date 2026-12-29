extends RefCounted
## A traveller may take paid passage to a distant commission or supplier.
## The existing commission/recovery keeps ownership of its payload and clock.
const Passage=preload("res://scripts/hero_passage.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Jobs=preload("res://scripts/hero_quests.gd")
const Life=preload("res://scripts/hero_life.gd")

static func dispatch_possible(state:Dictionary,team:int)->bool:
	for ship:Dictionary in state.get("ships",[]):
		if int(ship.team)==team and ship.kind=="transport" and float(ship.hp)>0.:return true
	for city:Dictionary in state.get("cities",[]):
		if int(city.team)!=team:continue
		for job:Dictionary in city.get("training",[]):
			if job.get("ship",false) and job.get("kind")=="transport" and int(job.get("team",-1))==team:return true
	return false

static func book(state:Dictionary,hero:Dictionary,goal:Dictionary,pathfinder:Callable,grid:Array,depths:PackedInt32Array,deadline:float=INF,fee_limit:int=999999)->bool:
	var now:=float(state.time)
	if grid.is_empty() or now<float(hero.get("checkShipAt",0.)) or int(hero.rpg.gold)<=0:return false
	if hero.has("passage") or int(hero.get("party",-1))>=0:return false
	var home:=Jobs.town(state,int(hero.get("home",-1)))
	if home.is_empty():return false
	hero.checkShipAt=now+36.
	if not dispatch_possible(state,int(home.team)):return false
	var quote:=Passage.plan(state,hero,goal,int(home.team),grid,depths,pathfinder)
	if quote.is_empty() or int(quote.fare)>fee_limit:return false
	var waiting:=int(quote.ship)<0
	if waiting and not is_finite(deadline) and hero.phase=="roam":return false
	if now+float(quote.eta)+15.+(Passage.WAIT_SECONDS if waiting else 0.)>=deadline:return false
	if not Passage.book(state,hero,quote):return false
	hero.questGold=int(hero.rpg.gold)
	if hero.phase=="roam":hero.phase="passage"
	return true

static func travel(state:Dictionary,hero:Dictionary,grid:Array,depths:PackedInt32Array,dt:float)->void:
	var status:=Passage.tick(state,hero,grid,depths,dt)
	if status=="travel":return
	hero.questGold=int(hero.rpg.gold)
	if hero.phase=="passage":hero.phase="roam"
	if status=="arrived":
		hero.rpg.voyages=int(hero.rpg.get("voyages",0))+1
		hero.rpg.stopAt=0.
		hero.erase("checkShipAt")
	elif status=="failed":
		# A failed or refunded passage must not immediately reserve a new
		# berth or reset the assignment's existing road-failure timeout.
		hero.checkShipAt=float(state.time)+120.
	# Preserve the original employer and objective. The normal task tick
	# rechecks that both are still valid before the next step or handover.

static func eligible(state:Dictionary,home:Dictionary,city:Dictionary,hero:Dictionary)->bool:
	if city.is_empty() or city.get("besieged",false) or city.has("districtOf"):return false
	if Diplomacy.at_war(state,int(home.team),int(city.team)):return false
	return Diplomacy.merchant_access(state,int(home.team),city) or Life.friend(hero,city)

## Check one distant job at a time. Never spend the last coin on a speculative
## crossing when there is a feasible land route to the same destination.
static func distant_job(state:Dictionary,hero:Dictionary,pathfinder:Callable,grid:Array,depths:PackedInt32Array)->bool:
	var now:=float(state.time)
	if grid.is_empty() or int(hero.rpg.gold)<=0:return false
	if now<float(hero.get("checkJobAt",0.)) or now<float(hero.get("checkShipAt",0.)):return false
	hero.checkJobAt=now+45.
	var home:=Jobs.town(state,int(hero.home))
	if home.is_empty() or not dispatch_possible(state,int(home.team)):return false
	var offered:=[]
	for q:Dictionary in Jobs.rows(state):
		if q.status!="posted" or int(q.age)>int(hero.age) or q.sites.is_empty():continue
		var town:=Jobs.town(state,int(q.city))
		if not eligible(state,home,town,hero) or int(town.team)!=int(q.team):continue
		if Jobs.at(hero,q.sites[0]) or float(q.expires)<now+90.:continue
		offered.append(q)
	if offered.is_empty():return false
	var cursor:=int(hero.get("distantJob",int(hero.id)))
	var q:Dictionary=offered[cursor%offered.size()]
	hero.distantJob=cursor+1
	var goal:Dictionary=q.sites[0]
	if pathfinder.call(hero,goal,int(home.team)) is Array:return false
	if not book(state,hero,goal,pathfinder,grid,depths,float(q.expires),int(q.reward)):return false
	Jobs.start(hero,q,now)
	return true

## Local duties come first. During quiet spells rotate through real supply
## stops instead of circling the capital forever, even on a late-game save.
static func visit(state:Dictionary,hero:Dictionary,pathfinder:Callable,grid:Array,depths:PackedInt32Array)->bool:
	var now:=float(state.time)
	if not hero.has("marketAt"):
		hero.marketAt=now+70.+float(int(hero.id)%7)*7.
		return false
	if now<float(hero.marketAt):return false
	hero.marketAt=now+90.
	var home:=Jobs.town(state,int(hero.home))
	if home.is_empty():return false
	var places:=[]
	for city:Dictionary in state.cities:
		if Jobs.at(hero,city) or not eligible(state,home,city,hero):continue
		if city.get("economy",{}).get("buildings",[]).is_empty():continue
		places.append(city)
	if places.is_empty():return false
	places.sort_custom(func(a,b):return Jobs.distance(hero,a)<Jobs.distance(hero,b))
	var index:=int(hero.get("marketCursor",0))
	hero.marketCursor=index+1
	var destination:Dictionary=places[index%places.size()]
	var path:Variant=pathfinder.call(hero,destination,int(home.team))
	if path is Array:
		if path.is_empty() or path.size()>Life.route_limit(hero,Jobs.MAX_ROUTE):return false
		hero.path=path.duplicate(true)
		hero.progress=0.
		return true
	# Keep a return fare plus a modest budget for supplies.
	return book(state,hero,destination,pathfinder,grid,depths,INF,(int(hero.rpg.gold)-3)/2)
