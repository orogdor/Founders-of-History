extends RefCounted

# Upgrade an existing landing. The historical "harbor" save identifier
# now denotes the shipyard. Old combined harbors still admit merchant boats.
const Economy=preload("res://scripts/economy_rules.gd")
const OFFICE_COST:={"wood":18.,"plank":8.,"stone":6.}
const BARE_RATE:=.18
const PORTER_RATE:=.26

static func active(b:Dictionary)->bool:
	return b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false) and not b.get("virtual",false)

static func landing(ctx:Dictionary)->Dictionary:
	var dock:Dictionary={}
	for b:Dictionary in ctx.economy.buildings:
		if not active(b):continue
		if b.type=="harbor" and not b.get("shipyardOnly",false) and dock.is_empty():dock=b
		if b.type!="dock":continue
		if dock.get("type","")!="dock" or b.get("harborOffice",false):dock=b
	return dock

static func upgrade(city:Dictionary,dock:Dictionary)->bool:
	if dock.get("type","")!="dock" or dock.get("harborOffice",false) or not active(dock):return false
	var stock:Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,OFFICE_COST):return false
	Economy.spend_resources(stock,OFFICE_COST)
	dock.harborOffice=true
	dock.workerLimit=3
	return true

static func staff(dock:Dictionary)->float:
	return clampf(float(dock.get("assigned",0)),0.,3.) if dock.get("harborOffice",false) and active(dock) else 0.

static func at(city:Dictionary,stop:Dictionary)->Dictionary:
	if city.c==stop.c and city.r==stop.r:return landing(city)
	for district:Dictionary in city.get("districts",{}).values():
		if district.c==stop.c and district.r==stop.r:return landing(district)
	return {}

# A single queue per berth. Progress lives in the shipment so saving and
# loading does not restart a job. Workers and inventory share one clock.
static func allowance(state:Dictionary,cargo:Dictionary,_stop:Dictionary,dock:Dictionary)->float:
	var now:=float(state.time)
	var previous:=float(cargo.get("unloadAt",now))
	cargo.unloadAt=now
	if dock.is_empty():
		cargo.status=TranslationServer.translate("Waiting for a dock")
		return 0.
	if dock.get("unloadId",-1)!=cargo.id:
		if float(dock.get("unloadUntil",0))>now and state.shipments.any(func(c):return c.id==dock.get("unloadId",-1)):
			cargo.status=TranslationServer.translate("Waiting for a berth")
			return 0.
		dock.unloadId=cargo.id
		dock.unloadStart=now
		previous=now
	dock.unloadUntil=now+12.
	cargo.status=TranslationServer.translate("Unloading")
	var rate:=BARE_RATE+staff(dock)*PORTER_RATE
	return maxf(0.,now-previous)*rate

static func release(cargo:Dictionary,dock:Dictionary)->void:
	cargo.erase("unloadAt")
	cargo.erase("transferred")
	if dock.get("unloadId",-1)==cargo.id:
		dock.erase("unloadUntil")
		dock.erase("unloadId")

static func repair(state:Dictionary,ship:Dictionary,dt:float)->void:
	if dt<=0 or ship.hp>=ship.maxHp or not ship.path.is_empty():return
	for city:Dictionary in state.cities:
		if city.team!=ship.team:continue
		var sites:=[city]
		sites.append_array(city.get("districts",{}).values())
		for ctx:Dictionary in sites:
			if absi(int(ctx.c)-int(ship.c))+absi(int(ctx.r)-int(ship.r))>1:continue
			var workers:=staff(landing(ctx))
			if workers<=0:continue
			var stock:Dictionary=city.economy.realms[city.team].resources
			var amount:=minf(ship.maxHp-ship.hp,minf(dt*workers*.15,float(stock.get("wood",0))*5.))
			if amount<=0:continue
			stock.wood=maxf(0,stock.wood-amount*.2)
			ship.hp+=amount
			return
