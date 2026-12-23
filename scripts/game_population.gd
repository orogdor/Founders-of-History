extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Wild game on a detail tile lives as herds that breed, are taken by wolves
## and are hunted by people. A hunted-out herd only returns while enough of
## its species is left nearby; an overhunted species leaves the tile for a
## while and comes back later from the wider land. Every value is saved in
## the tile's own resources; there is no global random number generator.

## Breeding per second at low density (hares faster than deer).
const Fauna=preload("res://scripts/atlas_fauna.gd")
const GROWTH:={"deer":1.0/300.0,"hare":1.0/150.0,"bear":1./540.,"moose":1./380.,"elephant":1./840.,"wolf":1./450.,"polar bear":1./660.,"fox":1./225.,"boar":1./195.,"lizard":1./140.,"bison":1./405.,"walrus":1./565.,"tiger":1./540.}
## A hunted-out herd refills only while the rest of its species on the tile
## holds at least this share of the tile's room for it.
const REFUGE:=.15
## A returning herd starts with this share of its room.
const FOUNDERS:=.25
## Seconds before a hunted-out herd is tried again.
const RETURN_DELAY:=90.0
## Seconds before a thin population is tried again.
const THIN_DELAY:=300.0
## Seconds before a species that left the tile wanders back in.
const ABSENT_DELAY:=1800.0
## Share of a herd a nearby wolf pack takes per second at full density.
const PREDATION:=1.0/1500.0

static func species(resource: Dictionary) -> String:
	return str(resource.get("species","deer"))

static func growth(resource: Dictionary) -> float:
	return float(GROWTH.get(species(resource),GROWTH.deer))

static func room(resource: Dictionary) -> float:
	if not resource.has("capacity"):resource.capacity=float(resource.get("amount",96.0)) if float(resource.get("amount",0.0))>0 else 96.0
	return maxf(1.0,float(resource.capacity))

## Living amount and total room of each species on the tile.
static func census(world: Dictionary) -> Dictionary:
	var result:={}
	for resource: Dictionary in world.get("resources",[]):
		if resource.get("kind","")!="game" or resource.get("cleared",false):continue
		var key:=species(resource)
		if not result.has(key):result[key]={"living":0.0,"room":0.0}
		result[key].room=float(result[key].room)+room(resource)
		if not resource.get("removed",false):result[key].living=float(result[key].living)+maxf(0.0,float(resource.get("amount",0.0)))
	return result

## Breeds, feeds wolves and decides returns. `wolves` is the number of living
## wolf packs within reach of the tile. Returns true if a herd appeared or
## vanished (the tile's resource revision changes).
static func tick(world: Dictionary,now: float,dt: float,wolves:=0,season_clock:=-1.) -> bool:
	Aside.breathe()
	if dt<=0.0:return false
	var changed:=false
	var counts:=census(world)
	var pressure:=float(wolves)
	var forage:=0.
	var season:=posmod(floori((now if season_clock<0. else season_clock)/4320.),4)
	var breeding:=1.
	if world.has("habitat"):
		breeding=[1.28,1.05,.94,.68][season]
		for key in counts:
			if key in Fauna.PREDATORS:pressure+=.38*counts[key].living/counts[key].room
			else:forage+=float(counts[key].living)/96.
	for resource: Dictionary in world.get("resources",[]):
		if resource.get("kind","")!="game" or resource.get("cleared",false):continue
		var cap:=room(resource)
		if not resource.get("removed",false):
			var amount:=float(resource.get("amount",0.0))
			var predator:=world.has("habitat") and species(resource) in Fauna.PREDATORS
			var risk:=maxf(0.,1.-forage)*.43 if predator else pressure
			if amount>=cap and risk<=0:continue
			var food:=minf(1.,forage) if predator else 1.
			var change:=growth(resource)*breeding*food*amount*(1.0-amount/cap)-PREDATION*risk*amount*(amount/cap)
			amount=clampf(amount+change*dt,0.0,cap)
			if amount<.5:
				resource.removed=true;resource.amount=0.0;resource.respawnAt=now+RETURN_DELAY
				changed=true
			else:resource.amount=amount
			continue
		if not resource.has("respawnAt") or float(resource.respawnAt)>now:continue
		var count: Dictionary=counts.get(species(resource),{"living":0.0,"room":cap})
		var living:=float(count.living)
		if living>=REFUGE*float(count.room) or (living<=0.0 and resource.get("absentV1",false)):
			resource.removed=false;resource.amount=FOUNDERS*cap
			resource.erase("respawnAt");resource.erase("absentV1")
			changed=true
		elif living>0.0:
			resource.respawnAt=now+THIN_DELAY;resource.erase("absentV1")
		else:
			# The last of the species left. It wanders back in after a while.
			resource.respawnAt=now+ABSENT_DELAY;resource.absentV1=true
	if changed:world.revision=int(world.get("revision",0))+1
	return changed

## Living wolf packs whose home lies within two map tiles.
static func wolves_near(state: Dictionary,c: int,r: int) -> int:
	var count:=0
	for site: Dictionary in state.get("mythicWorld",{}).get("sites",[]):
		if str(site.get("kind",""))!="wolf" or site.get("cleared",false) or str(site.get("phase",""))=="defeated":continue
		if maxi(absi(int(site.get("homeC",site.c))-c),absi(int(site.get("homeR",site.r))-r))>2:continue
		for member: Dictionary in site.get("members",[]):
			if float(member.get("hp",0.0))>0.0:count+=1;break
	return count

# A migration transfers living stock between already simulated, adjacent
# habitats. Snapshot the surplus to prevent the same herd moving twice.
static func migrate(state:Dictionary,rows:int)->float:
	Aside.breathe()
	var epoch:=floori(float(state.get("time",0))/4320.)
	if int(state.get("lastHerdSeason",0))>=epoch:return 0.
	state.lastHerdSeason=epoch
	var season:=posmod(epoch,4)
	if season!=1 and season!=3:return 0.
	var tiles:Dictionary={}
	for k:String in state.get("tileWorlds",{}):
		var coord:=k.split(":")
		if coord.size()==2:tiles[Vector2i(int(coord[0]),int(coord[1]))]=state.tileWorlds[k]
	for city:Dictionary in state.get("cities",[]):
		for tile:Dictionary in [city]+city.get("districts",{}).values():
			if tile.has("world"):tiles[Vector2i(tile.c,tile.r)]=tile.world
	var stock:Dictionary={}
	for pos:Vector2i in tiles:
		var world:Dictionary=tiles[pos]
		if not world.has("habitat"):continue
		var groups:Dictionary={}
		for site:Dictionary in world.resources:
			if site.kind!="game" or site.get("removed",false) or site.get("cleared",false):continue
			var kind:=species(site)
			if kind not in Fauna.HERDS:continue
			if not groups.has(kind):groups[kind]=[]
			groups[kind].append([site,maxf(0.,site.amount-room(site)*.62)])
		stock[pos]=groups
	var moved:=0.
	for pos:Vector2i in stock:
		var direction:=1 if (pos.y<rows/2)==(season==3) else -1
		var target:Dictionary=stock.get(pos+Vector2i(0,direction),{})
		for kind in stock[pos]:
			if not target.has(kind):continue
			for source in stock[pos][kind]:
				var remaining:=minf(float(source[1]),room(source[0])*.18)
				for dest in target[kind]:
					var amount:=minf(remaining,maxf(0.,room(dest[0])*.85-float(dest[0].amount)))
					if amount<=0.:continue
					dest[0].amount+=amount
					source[0].amount-=amount
					remaining-=amount;moved+=amount
	return moved

# Only surveyed wilderness exists in memory. Keep the queue transient and
# the timestamps in the save. Settled districts have their own production tick.
var pending_tiles:Array=[]
var next_survey:=0.

func tick_surveys(state:Dictionary,now:float,occupied:Callable)->void:
	Aside.breathe()
	var worlds:Dictionary=state.get("tileWorlds",{})
	if pending_tiles.is_empty():
		if now<next_survey:return
		pending_tiles=worlds.keys()
		next_survey=now+30.
	for _n in mini(3,pending_tiles.size()):
		var key:String=pending_tiles.pop_back()
		var world:Dictionary=worlds.get(key,{})
		if not world.has("habitat") or world.get("wildlifeAbsent",false):continue
		var point:=key.split(":")
		if point.size()!=2:continue
		var tile:=Vector2i(int(point[0]),int(point[1]))
		if occupied.call(tile):continue
		var dt:=clampf(now-float(world.get("herdClock",now)),0.,90.)
		world.herdClock=now
		if dt>0.:tick(world,now,dt,wolves_near(state,tile.x,tile.y))
