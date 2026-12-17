extends RefCounted
## Wild game on a detail tile lives as herds that breed, are taken by wolves
## and are hunted by people. A hunted-out herd only returns while enough of
## its species is left nearby; an overhunted species leaves the tile for a
## while and comes back later from the wider land. Every value is saved in
## the tile's own resources; there is no global random number generator.

## Breeding per second at low density (hares faster than deer).
const GROWTH:={"deer":1.0/300.0,"hare":1.0/150.0}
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
static func tick(world: Dictionary,now: float,dt: float,wolves:=0) -> bool:
	if dt<=0.0:return false
	var changed:=false
	var counts:=census(world)
	for resource: Dictionary in world.get("resources",[]):
		if resource.get("kind","")!="game" or resource.get("cleared",false):continue
		var cap:=room(resource)
		if not resource.get("removed",false):
			var amount:=float(resource.get("amount",0.0))
			if amount>=cap and wolves<=0:continue
			var change:=growth(resource)*amount*(1.0-amount/cap)-PREDATION*float(wolves)*amount*(amount/cap)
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
