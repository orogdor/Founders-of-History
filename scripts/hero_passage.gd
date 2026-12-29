extends RefCounted

## Shared by the first-person character and autonomous heroes. The ticket
## owns the walking legs. Only Naval.tick_fleet moves a ship. No camera,
## callbacks, resource references or parallel copies of the world in a save.
const Naval=preload("res://scripts/naval_rules.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Frontier=preload("res://scripts/frontier_control.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Movement=preload("res://scripts/world_movement.gd")
const SPEED:=4.5
const WAIT_SECONDS:=180.
const BOARD_SECONDS:=4.
const CHECK_SECONDS:=4.

static func _tile(p:Dictionary)->Vector2i:
	return Vector2i(int(p.get("c",-1)),int(p.get("r",-1)))

static func _point(p:Vector2i)->Dictionary:
	return {"c":p.x,"r":p.y}

static func _at(hero:Dictionary)->Vector2i:
	return _tile(hero.get("location",hero))

static func _purse(hero:Dictionary)->Dictionary:
	return hero.get("rpg",hero)

static func _inside(grid:Array,p:Vector2i)->bool:
	return p.x>=0 and p.x<Grid.COLS and p.y>=0 and p.y<Grid.ROWS and p.y*Grid.COLS+p.x<grid.size()

static func _land(grid:Array,p:Vector2i)->bool:
	if not _inside(grid,p):return false
	var cell:Dictionary=grid[p.y*Grid.COLS+p.x]
	return Geography.traversable(cell)

static func _place(state:Dictionary,hero:Dictionary,p:Vector2i,dock:Dictionary={})->void:
	if hero.has("location"):
		hero.location=_point(p)
		var entry:Dictionary=dock.get("landEntry",dock.get("accessEntry",{}))
		if entry.has("x") and entry.has("z"):
			hero.location.x=entry.x
			hero.location.z=entry.z
		if not state.get("explored",[]).is_empty():Campaign.reveal(state,0,p.x,p.y)
	else:
		hero.c=p.x
		hero.r=p.y

static func _town(state:Dictionary,id:int)->Dictionary:
	for city:Dictionary in state.get("cities",[]):
		if int(city.id)==id:return city
	return {}

static func _ship(state:Dictionary,id:int)->Dictionary:
	if id>=0:
		for ship:Dictionary in state.get("ships",[]):
			if int(ship.id)==id:return ship
	return {}

static func _access(state:Dictionary,city:Dictionary,team:int)->bool:
	return not city.is_empty() and not city.get("besieged",false) and Diplomacy.merchant_access(state,team,city)

static func _chart(state:Dictionary,team:int)->Array:
	if team<0 or team>=state.get("ages",[]).size() or team>=state.get("research",[]).size():return []
	var age:=int(state.ages[team])
	var known:Array=state.research[team].known
	if age<1 or "shipbuilding" not in known:return []
	# Keep the per-cell permission checks independent of tech-tree size.
	var permissions:=["shipbuilding"]
	if "navigation" in known:permissions.append("navigation")
	if age>=3 and "ocean_sailing" in known:permissions.append("ocean_sailing")
	return permissions

static func _serviceable(ship:Dictionary,team:int)->bool:
	return not ship.is_empty() and ship.kind=="transport" and int(ship.team)==team and float(ship.hp)>0. and int(Naval.SHIPS.data.transport.capacity)>0

static func _free(state:Dictionary,ship:Dictionary,team:int)->bool:
	if not _serviceable(ship,team) or ship.get("cargo")!=null or not ship.get("path",[]).is_empty():return false
	if ship.has("passageId") or ship.has("defencePassage") or ship.get("autoSurvey",false) or ship.get("autoScout",false):return false
	for army:Dictionary in state.get("armies",[]):
		if int(army.team)==team and int(army.get("boardingShip",-1))==int(ship.id):return false
	return true

static func _pier(ctx:Dictionary,draft:float)->Dictionary:
	if ctx.get("economy",{}).get("buildings",[]).is_empty():return {}
	var dock:=Ports.landing(ctx,false,draft)
	if dock.has("unloadId"):
		# Freight already in service owns that berth. A second free quay
		# can still serve a passenger without displacing the cargo.
		for b:Dictionary in ctx.economy.buildings:
			if Ports.is_berth(b) and Ports.active(b) and Ports.depth(b)>=draft and not b.has("unloadId"):return b
	if not dock.is_empty():return dock
	# A tidal berth may accept a reservation while the tide is out.
	for b:Dictionary in ctx.economy.get("buildings",[]):
		if Ports.is_berth(b) and Ports.active(b) and Channel.high_water(b)>=draft:return b
	return {}

static func _dock(state:Dictionary,t:Dictionary,source:bool)->Dictionary:
	var town:=_town(state,int(t.fromId if source else t.toId))
	if not _access(state,town,int(t.team)):return {}
	var at:Dictionary=t.origin if source else t.destination
	if Frontier.blocked(state,int(t.team),at):return {}
	var draft:=Ports.draft(Naval.fleet_era(state,int(t.team)))
	var ctx:=Ports.context_at(town,at)
	var buildings:Array=ctx.get("economy",{}).get("buildings",[])
	# The index is only a hint. Test readiness and depth again even when
	# reusing a berth, and permit a replacement after demolition or silting.
	var key:="fromBerth" if source else "toBerth"
	var index:=int(t.get(key,-1))
	if index>=0 and index<buildings.size():
		var b:Dictionary=buildings[index]
		if Ports.is_berth(b) and Ports.active(b) and not b.has("unloadId") and Ports.depth(b)>=draft:return b
	var dock:=_pier(ctx,draft)
	if t.has("phase") and not dock.is_empty():t[key]=buildings.find(dock)
	return dock

# A traveller already on the dock's world tile may still be at the town
# hall. Allow time to reach the dry end of the pier, even on a one-tile trip.
static func _approach(hero:Dictionary,dock:Dictionary)->float:
	var loc:Dictionary=hero.get("location",{})
	var entry:Dictionary=dock.get("landEntry",dock.get("accessEntry",{}))
	if not (loc.has("x") and loc.has("z") and entry.has("x") and entry.has("z")):return 0.
	return Vector2(loc.x,loc.z).distance_to(Vector2(entry.x,entry.z))/SPEED

static func _charted(state:Dictionary,hero:Dictionary,city:Dictionary,at:Vector2i)->bool:
	if not hero.has("location") or int(city.team)==0:return true
	var explored:Array=state.get("explored",[])
	return not explored.is_empty() and explored[0].has("%d:%d"%[at.x,at.y])

static func _closed(state:Dictionary,team:int)->Dictionary:
	var closed:={}
	for city:Dictionary in state.get("cities",[]):
		if _access(state,city,team):continue
		for ctx:Dictionary in Naval.District.contexts(city):closed[_tile(ctx)]=true
	return closed

static func _walking(state:Dictionary,grid:Array,pathfinder:Callable,start:Vector2i,goal:Vector2i,team:int,closed:Dictionary)->Dictionary:
	var path:Array=[]
	var duration:=0.
	if start!=goal:
		var open:=func(cell:Dictionary,p:Vector2i)->bool:
			return Geography.traversable(cell) and not closed.has(p) and not Frontier.blocked(state,team,_point(p))
		var steps:Variant=pathfinder.call(_point(start),_point(goal),team) if pathfinder.is_valid() else Grid.find_path(grid,start,goal,open)
		if not steps is Array:return {}
		# Cached merchant paths can predate an embargo or a military checkpoint.
		# Try the open roads around a new obstruction before ruling out a town.
		for step:Variant in steps:
			var p:Vector2i=step if step is Vector2i else _tile(step)
			if not _inside(grid,p):return {}
			if not open.call(grid[p.y*Grid.COLS+p.x],p):
				steps=Grid.find_path(grid,start,goal,open)
				break
		if not steps is Array:return {}
		for step:Variant in steps:
			var p:Vector2i=step if step is Vector2i else _tile(step)
			if not _land(grid,p) or (start-p).length_squared()!=1:return {}
			path.append(_point(p))
			duration+=Movement.duration(start,p,SPEED)
			start=p
		if start!=goal:return {}
	return {"path":path,"time":duration}

static func _seconds(path:Array,grid:Array)->float:
	var seconds:=0.
	for step:Dictionary in path:
		seconds+=Naval.step_duration({"kind":"transport","path":[step]},grid)
	return seconds

# A port can face two separate basins. Try all adjacent navigable mouths,
# using the same connected reaches and coastal limits as the fleet.
static func _mouths(grid:Array,depths:PackedInt32Array,known:Array,at:Vector2i)->Array:
	var mouths:=[]
	for d:Vector2i in Grid.DIRECTIONS:
		if Naval.sea_allowed(grid,depths,known,at+d):mouths.append(at+d)
	if mouths.is_empty():
		for d:Vector2i in Naval.SEA_NEIGHBORS:
			if Naval.sea_allowed(grid,depths,known,at+d):mouths.append(at+d)
	return mouths

static func _fare(course:Array)->int:
	# One berth fee at each end and a distance charge per four sea tiles.
	return 2+ceili(float(course.size())/4.)

static func _options(state:Dictionary,hero:Dictionary,goal:Dictionary,team:int,grid:Array,depths:PackedInt32Array,pathfinder:Callable,only:int)->Array:
	var found:=[]
	if hero.has("passage") or int(hero.get("party",-1))>=0 or grid.size()!=Grid.COLS*Grid.ROWS:return found
	var start:=_at(hero)
	var target:=_tile(goal)
	if start==target or not _land(grid,start) or not _land(grid,target):return found
	var known:=_chart(state,team)
	if known.is_empty():return found
	var draft:=Ports.draft(Naval.fleet_era(state,team))
	var ports:=[]
	for city:Dictionary in state.get("cities",[]):
		if not _access(state,city,team):continue
		for ctx:Dictionary in Naval.District.contexts(city):
			var at:=_tile(ctx)
			if not _land(grid,at) or not _charted(state,hero,city,at) or Frontier.blocked(state,team,ctx):continue
			var dock:=_pier(ctx,draft)
			if dock.is_empty():continue
			ports.append({"id":city.id,"name":city.get("name",""),"at":at,"dock":dock})
	if ports.size()<2:return found
	if depths.size()!=grid.size():depths=Naval.sea_distances(grid)
	var fleet:=[]
	for ship:Dictionary in state.get("ships",[]):
		if only>=0 and int(ship.id)!=only:continue
		if _free(state,ship,team) and Naval.sea_allowed(grid,depths,known,_tile(ship)):fleet.append(ship)
	if only>=0 and fleet.is_empty():return found
	var closed:=_closed(state,team)
	var departures:=[]
	var arrivals:=[]
	for port:Dictionary in ports:
		port.mouths=_mouths(grid,depths,known,port.at)
		if port.mouths.is_empty():continue
		port.approach=_walking(state,grid,pathfinder,start,port.at,team,closed)
		if not port.approach.is_empty():
			if start==port.at:port.approach.time=_approach(hero,port.dock)
			departures.append(port)
		port.onward=_walking(state,grid,pathfinder,port.at,target,team,closed)
		if not port.onward.is_empty():arrivals.append(port)
	if arrivals.is_empty() or departures.is_empty():return found
	var targets:={}
	for dest:Dictionary in arrivals:
		for water:Vector2i in dest.mouths:targets[water]=true
	for ship:Dictionary in fleet:targets[_tile(ship)]=true
	var now:=float(state.get("time",0.))
	for origin:Dictionary in departures:
		var best:={}
		for water:Vector2i in origin.mouths:
			var courses:=Naval.sea_routes(grid,depths,known,water,targets)
			var pickups:=[]
			for ship:Dictionary in fleet:
				if not courses.has(_tile(ship)):continue
				# Channel links are symmetric. Reverse this branch of the search,
				# excluding the ship's current tile and including the pickup.
				var path:Array=courses[_tile(ship)].duplicate()
				if not path.is_empty():
					path.pop_back()
					path.reverse()
					path.append(_point(water))
				pickups.append({"ship":ship.id,"shipStart":_point(_tile(ship)),"pickup":path,"time":_seconds(path,grid)})
			for dest:Dictionary in arrivals:
				if origin.at==dest.at:continue
				var crossing:=[]
				var strait:bool=dest.mouths.has(water)
				if not strait:
					for end:Vector2i in dest.mouths:
						if not courses.has(end):continue
						if crossing.is_empty() or courses[end].size()<crossing.size():crossing=courses[end]
					if crossing.is_empty():continue
				# Opposite banks can share one navigable water tile. The ferry
				# crosses it in one ship step without inventing a second tile.
				var sea_time:=_seconds([_point(water)] if strait else crossing,grid)
				var wait:=BOARD_SECONDS+Ports.mooring_seconds(origin.dock)+Ports.mooring_seconds(dest.dock)
				wait+=maxf(0.,Channel.wait_seconds(origin.dock,draft,now))
				var quote:={"fromId":origin.id,"toId":dest.id,"fromName":origin.name,"toName":dest.name,
					"start":_point(start),"goal":_point(target),"origin":_point(origin.at),"destination":_point(dest.at),
					"water":_point(water),"team":team,"kind":"transport","fare":_fare(crossing),"ship":-1,
					"walk":origin.approach.path,"sea":crossing,"land":dest.onward.path,"pickup":[],
					"eta":origin.approach.time+wait+sea_time+dest.onward.time}
				if not best.has(dest.at):best[dest.at]={}
				var choices:Dictionary=best[dest.at]
				if only<0 and (not choices.has(-1) or float(choices[-1].eta)>float(quote.eta)):choices[-1]=quote
				for pickup:Dictionary in pickups:
					var estimate:float=quote.eta+maxf(0.,pickup.time-origin.approach.time)
					if choices.has(pickup.ship) and float(choices[pickup.ship].eta)<=estimate:continue
					var choice:=quote.duplicate()
					choice.ship=pickup.ship
					choice.shipStart=pickup.shipStart
					choice.pickup=pickup.pickup
					choice.eta=estimate
					choices[pickup.ship]=choice
		for choices:Dictionary in best.values():
			if choices.size()>1:choices.erase(-1)
			found.append_array(choices.values())
	found.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if (a.ship<0)!=(b.ship<0):return b.ship<0
		return a.eta<b.eta)
	return found

static func overland(state:Dictionary,hero:Dictionary,goal:Dictionary,team:int,grid:Array,pathfinder:Callable)->Dictionary:
	var start:=_at(hero)
	var target:=_tile(goal)
	if hero.has("passage") or int(hero.get("party",-1))>=0 or start==target:return {}
	if not _land(grid,start) or not _land(grid,target):return {}
	var result:={"kind":"foot","ship":-1,"team":team,"fare":0,"start":_point(start),"goal":_point(target),
		"origin":_point(start),"destination":_point(target),"fromName":"","toName":"","fromId":-1,"toId":-1}
	for city:Dictionary in state.get("cities",[]):
		if _tile(city)==target:
			if not _access(state,city,team) or not _charted(state,hero,city,target):return {}
			result.toId=city.id
			result.toName=city.name
		if _tile(city)==start:
			result.fromId=city.id
			result.fromName=city.name
	var route:=_walking(state,grid,pathfinder,start,target,team,_closed(state,team))
	if route.is_empty():return {}
	result.walk=route.path
	result.eta=route.time
	return result

static func options(state:Dictionary,hero:Dictionary,goal:Dictionary,team:int,grid:Array,distances:PackedInt32Array,pathfinder:Callable)->Array:
	return _options(state,hero,goal,team,grid,distances,pathfinder,-1)

static func plan(state:Dictionary,hero:Dictionary,goal:Dictionary,team:int,grid:Array,distances:PackedInt32Array,pathfinder:Callable,ship_id:int=-1)->Dictionary:
	var list:=_options(state,hero,goal,team,grid,distances,pathfinder,ship_id)
	return list[0] if not list.is_empty() else {}

# Re-read the actual berth, vessel and purse at confirmation. Routes are
# lists of cardinal steps, never a promise to move straight to an endpoint.
static func _connects(start:Dictionary,path:Array,goal:Dictionary)->bool:
	var p:=_tile(start)
	for step:Variant in path:
		if not step is Dictionary or (p-_tile(step)).length_squared()!=1:return false
		p=_tile(step)
	return p==_tile(goal)

static func _reserve(ship:Dictionary,t:Dictionary,pickup:Array)->void:
	ship.passageId=t.id
	ship.path=pickup.duplicate(true)
	ship.clock=0.
	t.ship=int(ship.id)

static func book(state:Dictionary,hero:Dictionary,quote:Dictionary)->bool:
	if hero.has("passage") or int(hero.get("party",-1))>=0 or quote.is_empty():return false
	for field in ["team","kind","ship","fare","eta","fromId","toId","fromName","toName","start","goal","origin","destination","walk"]:
		if not quote.has(field):return false
	var team:=int(quote.team)
	if hero.has("location") and team!=0:return false
	if _at(hero)!=_tile(quote.start) or not quote.walk is Array:return false
	if quote.kind=="foot":
		if int(quote.fare)!=0 or int(quote.ship)!=-1 or quote.walk.is_empty() or not _connects(quote.start,quote.walk,quote.goal):return false
		if int(quote.toId)>=0 and not _access(state,_town(state,int(quote.toId)),team):return false
		hero.passage=quote.duplicate(true)
		hero.passage.phase="walk"
		hero.passage.progress=0.
		hero.passage.held=0
		hero.passage.ship=-1
		return true
	for field in ["water","sea","land","pickup"]:
		if not quote.has(field):return false
	if _chart(state,team).is_empty() or quote.kind!="transport":return false
	if _tile(quote.origin)==_tile(quote.destination) or not Naval.near(quote.origin,quote.water):return false
	var last:Dictionary=quote.water if quote.sea.is_empty() else quote.sea.back()
	if not Naval.near(last,quote.destination):return false
	if not _connects(quote.start,quote.walk,quote.origin) or not _connects(quote.destination,quote.land,quote.goal):return false
	if not _connects(quote.water,quote.sea,last):return false
	var pier:=_dock(state,quote,true)
	if pier.is_empty() or _dock(state,quote,false).is_empty():return false
	var wallet:=_purse(hero)
	var price:=_fare(quote.sea)
	if int(quote.fare)!=price or int(wallet.get("gold",0))<price:return false
	var ship:=_ship(state,int(quote.ship))
	if int(quote.ship)!=-1:
		if not _free(state,ship,team) or _tile(ship)!=_tile(quote.get("shipStart",{})):return false
		if not _connects(ship,quote.pickup,quote.water):return false
	var t:=quote.duplicate(true)
	state.nextPassage=int(state.get("nextPassage",0))+1
	t.id=state.nextPassage
	t.returning=false
	t.erase("raft")
	t.approach=_approach(hero,pier) if t.walk.is_empty() else 0.
	t.phase="walk" if not t.walk.is_empty() or t.approach>0. else "wait"
	t.held=price
	t.progress=0.
	t.waited=0.
	t.check=0.
	wallet.gold=int(wallet.gold)-price
	if not ship.is_empty():_reserve(ship,t,t.pickup)
	t.erase("pickup")
	t.erase("shipStart")
	hero.passage=t
	if not hero.has("location"):
		hero.path=[]
		hero.progress=0.
	return true

static func _release(state:Dictionary,t:Dictionary)->void:
	var ship:=_ship(state,int(t.get("ship",-1)))
	if ship.is_empty() or ship.get("passageId")!=t.get("id",-1):return
	ship.erase("passageId")
	var cargo:Variant=ship.get("cargo")
	if cargo==null or (cargo.get("kind")=="hero" and cargo.get("id")==t.id):
		ship.cargo=null
		ship.path=[]
		ship.clock=0.

static func _finish(state:Dictionary,hero:Dictionary,success:bool)->String:
	var t:Dictionary=hero.passage
	_release(state,t)
	# Undelivered fares stay in escrow until a safe landing or a refund.
	if int(t.get("held",0))>0:
		var wallet:=_purse(hero)
		wallet.gold=int(wallet.get("gold",0))+int(t.held)
	hero.erase("passage")
	return "arrived" if success else "failed"

static func cancel(state:Dictionary,hero:Dictionary)->bool:
	if hero.get("passage",{}).get("phase","") not in ["walk","wait"]:return false
	_finish(state,hero,false)
	return true

static func _settle(state:Dictionary,t:Dictionary)->void:
	var town:=_town(state,int(t.fromId))
	if not _access(state,town,int(t.team)):town=_town(state,int(t.toId))
	var realms:Array=town.get("economy",{}).get("realms",[])
	var team:=int(town.team)
	if team>=0 and team<realms.size():
		var stock:Dictionary=realms[team].resources
		stock.gold=float(stock.get("gold",0.))+float(t.held)
		t.held=0

static func _safe_land(state:Dictionary,grid:Array,p:Vector2i,team:int)->bool:
	if not _land(grid,p):return false
	if Frontier.blocked(state,team,_point(p)):return false
	for city:Dictionary in state.get("cities",[]):
		if (_tile(city)==p or city.get("districts",{}).has("%d:%d"%[p.x,p.y])) and not _access(state,city,team):return false
	return true

static func _walk(state:Dictionary,hero:Dictionary,t:Dictionary,grid:Array,dt:float)->String:
	var path:Array=t.walk if t.phase=="walk" else t.land
	t.progress+=dt
	while not path.is_empty():
		var next:=_tile(path[0])
		var duration:=Movement.duration(_at(hero),next,SPEED)
		if float(t.progress)<duration:break
		if (_at(hero)-next).length_squared()!=1 or not _safe_land(state,grid,next,int(t.team)):
			return _finish(state,hero,false)
		t.progress-=duration
		path.pop_front()
		_place(state,hero,next)
	if path.is_empty():
		if t.phase=="land" or t.kind=="foot":return _finish(state,hero,_at(hero)==_tile(t.goal))
		if float(t.progress)<float(t.get("approach",0.)):return "travel"
		var pier:=_dock(state,t,true)
		if pier.is_empty():return _finish(state,hero,false)
		_place(state,hero,_at(hero),pier)
		t.phase="wait"
		t.progress=0.
	return "travel"

# A lost ship leaves the passenger at its last position. Find an actual
# continuous path to safe ground. A survivor in a boat cannot cross a ridge.
static func _lifeboat(state:Dictionary,grid:Array,here:Vector2i,team:int)->Array:
	var queue:=[here]
	var previous:={here:here}
	var cursor:=0
	while cursor<queue.size():
		var at:Vector2i=queue[cursor]
		cursor+=1
		for d:Vector2i in Grid.DIRECTIONS:
			var p:=at+d
			if not _inside(grid,p) or previous.has(p):continue
			previous[p]=at
			if not grid[p.y*Grid.COLS+p.x].land:
				queue.append(p)
			elif _safe_land(state,grid,p,team):
				var steps:=[]
				while p!=here:
					steps.append(_point(p))
					p=previous[p]
				steps.reverse()
				return steps
	return []

static func _rescue(state:Dictionary,hero:Dictionary,t:Dictionary,grid:Array,dt:float)->String:
	if t.phase!="rescue":
		_release(state,t)
		t.phase="rescue"
		t.progress=0.
		t.check=0.
	var here:=_at(hero)
	if _safe_land(state,grid,here,int(t.team)):return _finish(state,hero,false)
	if not t.has("raft"):
		t.check=float(t.get("check",0.))-dt
		if t.check>0.:return "travel"
		var steps:=_lifeboat(state,grid,here,int(t.team))
		if steps.is_empty():
			t.check=CHECK_SECONDS
			return "travel"
		t.raft=steps
		t.eta=steps.size()*8.
	t.progress=float(t.get("progress",0.))+dt
	while float(t.progress)>=8. and not t.raft.is_empty():
		t.progress-=8.
		var next:=_tile(t.raft.pop_front())
		if (_at(hero)-next).length_squared()!=1 or not _inside(grid,next) or (grid[next.y*Grid.COLS+next.x].land and not _safe_land(state,grid,next,int(t.team))):
			t.erase("raft")
			return "travel"
		_place(state,hero,next)
	if t.raft.is_empty():return _finish(state,hero,false)
	return "travel"

static func _claim(state:Dictionary,t:Dictionary,grid:Array,distances:PackedInt32Array,known:Array)->Dictionary:
	var candidate:={}
	var best:=[]
	for ship:Dictionary in state.get("ships",[]):
		if not _free(state,ship,int(t.team)):continue
		if distances.size()!=grid.size():distances=Naval.sea_distances(grid)
		if not Naval.sea_allowed(grid,distances,known,_tile(ship)):continue
		var path:Variant=Naval.sea_path(grid,distances,known,_tile(ship),_tile(t.water))
		if path is Array and (candidate.is_empty() or path.size()<best.size()):
			best=path
			candidate=ship
	if not candidate.is_empty():
		_reserve(candidate,t,best)
		t.eta+=_seconds(best,grid)
	return candidate

static func _available(state:Dictionary,berth:Dictionary,team:int)->bool:
	Ports.expire(state,berth)
	return not berth.has("unloadId") and Ports.depth(berth)>=Ports.draft(Naval.fleet_era(state,team))

static func _wait(state:Dictionary,hero:Dictionary,t:Dictionary,ship:Dictionary,grid:Array,distances:PackedInt32Array,dt:float)->String:
	var known:=_chart(state,int(t.team))
	var berth:=_dock(state,t,true)
	if known.is_empty() or berth.is_empty() or _dock(state,t,false).is_empty() or _at(hero)!=_tile(t.origin):return _finish(state,hero,false)
	if int(t.ship)<0:
		t.check-=dt
		if t.check<=0.:
			t.check=CHECK_SECONDS
			ship=_claim(state,t,grid,distances,known)
		if ship.is_empty():
			t.waited+=dt
			if t.waited>=WAIT_SECONDS:return _finish(state,hero,false)
			return "travel"
	if not ship.get("path",[]).is_empty():
		t.waited=0.
		return "travel"
	if _tile(ship)!=_tile(t.water) or not Naval.near(ship,t.origin) or ship.get("cargo")!=null:return _finish(state,hero,false)
	if not _available(state,berth,int(t.team)):
		t.waited+=dt
		if t.waited>=Channel.TIDE_SECONDS:return _finish(state,hero,false)
		return "travel"
	t.progress+=dt
	if float(t.progress)<BOARD_SECONDS+Ports.mooring_seconds(berth):return "travel"
	if distances.size()!=grid.size():distances=Naval.sea_distances(grid)
	var at:=_tile(ship)
	if not Naval.sea_allowed(grid,distances,known,at):return _finish(state,hero,false)
	for step:Dictionary in t.sea:
		var next:=_tile(step)
		if not Naval.sea_allowed(grid,distances,known,next) or not Naval.channel_link(grid[at.y*Grid.COLS+at.x],grid[next.y*Grid.COLS+next.x],at,next):
			return _finish(state,hero,false)
		at=next
	ship.cargo={"kind":"hero","id":t.id}
	ship.path=t.sea.duplicate(true)
	ship.clock=0.
	if t.sea.is_empty():
		var direction:=_tile(t.destination)-_tile(t.origin)
		ship.heading=atan2(direction.x*Movement.DETAIL_TILE_X,direction.y*Movement.DETAIL_TILE_Z)
		t.progress=-_seconds([t.water],grid)
	else:t.progress=0.
	t.phase="sail"
	t.waited=0.
	_place(state,hero,_tile(ship))
	return "travel"

static func _sail(state:Dictionary,hero:Dictionary,t:Dictionary,ship:Dictionary,grid:Array,distances:PackedInt32Array,dt:float)->String:
	var cargo:Variant=ship.get("cargo")
	if not cargo is Dictionary or cargo.get("kind")!="hero" or cargo.get("id")!=t.id:
		return _rescue(state,hero,t,grid,dt)
	if _at(hero)!=_tile(ship):_place(state,hero,_tile(ship))
	var returning:bool=t.get("returning",false)
	var pier:=_dock(state,t,returning)
	var land:Dictionary=t.origin if returning else t.destination
	var done:bool=ship.path.is_empty()
	t.waited+=dt if done else 0.
	if pier.is_empty() or (done and not Naval.near(ship,land)) or t.waited>Channel.TIDE_SECONDS:
		# A port has fallen or closed at sea. Return in the same ship if
		# possible, otherwise put off in a lifeboat from the current tile.
		if not returning and not _dock(state,t,true).is_empty():
			if distances.size()!=grid.size():distances=Naval.sea_distances(grid)
			var path:Variant=Naval.sea_path(grid,distances,_chart(state,int(t.team)),_tile(ship),_tile(t.water))
			if path is Array:
				ship.path=path
				ship.clock=0.
				t.returning=true
				t.eta=_seconds(path,grid)
				t.waited=0.
				t.progress=0.
				return "travel"
		return _rescue(state,hero,t,grid,dt)
	if not done or not _available(state,pier,int(t.team)):return "travel"
	t.progress+=dt
	if float(t.progress)<Ports.mooring_seconds(pier):return "travel"
	if not _safe_land(state,grid,_tile(land),int(t.team)):return _rescue(state,hero,t,grid,dt)
	_place(state,hero,_tile(land),pier)
	_release(state,t)
	if returning:return _finish(state,hero,false)
	_settle(state,t)
	if t.land.is_empty():return _finish(state,hero,true)
	t.phase="land"
	t.progress=0.
	return "travel"

static func tick(state:Dictionary,hero:Dictionary,grid:Array,distances:PackedInt32Array,dt:float)->String:
	if not hero.has("passage"):return "idle"
	if dt<=0.:return "travel"
	var t:Dictionary=hero.passage
	if t.phase!="wait" or int(t.ship)>=0:
		t.eta=maxf(0.,float(t.get("eta",0.))-dt)
	if t.phase=="rescue":return _rescue(state,hero,t,grid,dt)
	if t.phase=="land" or t.kind=="foot":return _walk(state,hero,t,grid,dt)
	var ship:=_ship(state,int(t.ship))
	if int(t.ship)>=0 and (not _serviceable(ship,int(t.team)) or ship.get("passageId")!=t.id):
		if t.phase=="sail":
			if not ship.is_empty() and float(ship.hp)<=0.:_place(state,hero,_tile(ship))
			return _rescue(state,hero,t,grid,dt)
		return _finish(state,hero,false)
	match t.phase:
		"walk":return _walk(state,hero,t,grid,dt)
		"wait":return _wait(state,hero,t,ship,grid,distances,dt)
		"sail":return _sail(state,hero,t,ship,grid,distances,dt)
	return _finish(state,hero,false)
