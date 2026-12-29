extends RefCounted
const Aside=preload("res://scripts/aside.gd")

# Upgrade an existing landing. The historical "harbor" save identifier
# now denotes the shipyard. Old combined harbors still admit merchant boats.
const Economy=preload("res://scripts/economy_rules.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const OFFICE_COST:={"wood":18.,"plank":8.,"stone":6.}
const BARE_RATE:=.18
const PORTER_RATE:=.26

# Dock fittings use the parent treasury even at a district berth.
const FITTINGS:={
	"beacon":{"name":"Harbor beacon","age":2,"cost":{"stone":40.,"wood":14.,"plank":5.},"effect":"Watch the approaches within four tiles"},
	"quay":{"name":"Stone quay","age":2,"cost":{"stone":32.,"plank":8.},"effect":"Reinforced landing · 25% faster unloading"},
	"hoist":{"name":"Cargo hoist","age":1,"cost":{"wood":22.,"plank":12.},"effect":"Lifting tackle · 50% more cargo per porter"},
	"slip":{"name":"Repair shed","age":1,"cost":{"wood":25.,"plank":15.,"stone":8.},"effect":"Double staffed repair speed"}
}

static func fit(city:Dictionary,dock:Dictionary,key:String,age:int)->bool:
	Aside.breathe()
	if not FITTINGS.has(key) or not active(dock) or dock.get("type")!="dock" or not dock.get("harborOffice",false):return false
	var part:Dictionary=FITTINGS[key]
	if age<int(part.age) or dock.get("fittings",{}).has(key):return false
	var stock:Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,part.cost):return false
	Economy.spend_resources(stock,part.cost)
	if not dock.has("fittings"):dock.fittings={}
	dock.fittings[key]=true
	return true

static func repair_rate(dock:Dictionary)->float:
	if dock.get("type","")=="quay":return 0.
	return staff(dock)*(1.5 if dock.get("specialty","")=="navy" else 1.)*(.30 if dock.get("fittings",{}).has("slip") else .15)

## Ships lie at jetties and at the marked stretches of a quay (waterfront.gd).
static func is_berth(b:Dictionary)->bool:
	return b.get("type","")=="dock" or (b.get("type","")=="quay" and b.get("berth",false))

static func active(b:Dictionary)->bool:
	return b.get("ready",false) and b.get("hp",0)>0 and not b.get("disabled",false) and not b.get("virtual",false)

# Depth is an effective local navigation allowance in metres, not terrain height.
static func depth(dock:Dictionary)->float:
	return Channel.water_depth(dock)

static func draft(age:int)->float:
	return [.35,.7,1.1,1.35,1.7,1.95,2.2][clampi(age,0,6)]

static func landing(ctx:Dictionary,for_repairs:=false,required:=0.)->Dictionary:
	Aside.breathe()
	var dock:Dictionary={}
	for b:Dictionary in ctx.economy.buildings:
		if not is_berth(b) and b.get("type","")!="harbor":continue
		if not active(b) or depth(b)<required:continue
		if b.type=="harbor" and not b.get("shipyardOnly",false) and dock.is_empty():dock=b
		if not is_berth(b):continue
		if not is_berth(dock):
			dock=b
			continue
		var candidate:=repair_rate(b) if for_repairs else rate(b)
		var current:=repair_rate(dock) if for_repairs else rate(dock)
		if candidate>current or (candidate==current and b.get("harborOffice",false) and not dock.get("harborOffice",false)):dock=b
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
	if dock.get("type","")=="quay":return float(dock.get("porters",0.)) if active(dock) else 0.
	return clampf(float(dock.get("assigned",0)),0.,3.) if dock.get("harborOffice",false) and active(dock) else 0.

static func context_at(city:Dictionary,stop:Dictionary)->Dictionary:
	if city.c==stop.c and city.r==stop.r:return city
	for district:Dictionary in city.get("districts",{}).values():
		if district.c==stop.c and district.r==stop.r:return district
	return {}

static func berth_id(dock:Dictionary)->String:
	return "%s/%.4f/%.4f"%[dock.get("type","dock"),dock.get("x",0.),dock.get("z",0.)]

# Reading the berth from either map never changes a shipment's allocation.
static func at(city:Dictionary,stop:Dictionary,cargo:Dictionary={})->Dictionary:
	var ctx:=context_at(city,stop)
	if ctx.is_empty():return {}
	if cargo.has("assignedBerth"):
		for b:Dictionary in ctx.economy.buildings:
			if (b.type=="harbor" or is_berth(b)) and active(b) and berth_id(b)==cargo.assignedBerth:return b
	return landing(ctx)

static func mooring_seconds(dock:Dictionary)->float:
	if not dock.has("approach"):return 0.
	return .6 if dock.get("basin",false) else 1.2 if dock.get("marked",false) or dock.get("lit",false) else 2.4

static func port_key(stop:Dictionary)->String:
	return "%d:%d:%d"%[stop.cityId,stop.c,stop.r]

# A ship already unloading never moves. An offshore queue may be redirected
# only to a completely free pier. Oldest arrival first, then stable ship ID.
static func free_berth(state:Dictionary,choices:Array,cargo:Dictionary,original:Dictionary)->Dictionary:
	Aside.breathe()
	if choices.size()<2 or not original.has("unloadId"):return original
	var taken:={}
	for other:Dictionary in state.get("shipments",[]):
		if other.id==cargo.id or other.get("blocked",false) or other.get("portKey","")!=cargo.get("portKey",""):continue
		if other.get("portStage","") not in ["working","queue"]:continue
		if other.portStage=="queue":
			if other.portArrival<cargo.portArrival or (other.portArrival==cargo.portArrival and other.id<cargo.id):return original
		taken[other.get("assignedBerth","")]=true
	var best:=INF
	var selected:=original
	for b:Dictionary in choices:
		var key:=berth_id(b)
		if taken.has(key) or b.has("unloadId"):continue
		var seconds:=remaining_units(cargo)/cargo_rate(b,cargo)+mooring_seconds(b)
		if seconds<best:
			best=seconds
			selected=b
	cargo.assignedBerth=berth_id(selected)
	return selected

# If demolished, resume without duplicating loads.
static func assign_berth(state:Dictionary,city:Dictionary,stop:Dictionary,cargo:Dictionary)->Dictionary:
	Aside.breathe()
	var ctx:=context_at(city,stop)
	if ctx.is_empty():return {}
	var team:=int(cargo.get("team",city.get("team",0)))
	var ages:Array=state.get("ages",[])
	var required:=draft(int(ages[team]) if team>=0 and team<ages.size() else 0)
	var preferred:=landing(ctx,false,required)
	var owner:=int(cargo.id)
	var choices:=[]
	var queued:Dictionary={}
	for b:Dictionary in ctx.economy.buildings:
		if not active(b):
			if b.get("unloadId",-1)==owner:vacate(b)
			continue
		if not is_berth(b) and not (b.type=="harbor" and not b.get("shipyardOnly",false)):continue
		# Finish a call already alongside, even if a storm silts up the entrance.
		if depth(b)<required and b.get("unloadId",-1)!=owner:continue
		if (not cargo.has("assignedBerth") and b.get("unloadId",-1)==owner) or cargo.get("assignedBerth","")==berth_id(b):
			cargo.assignedBerth=berth_id(b)
			if cargo.get("portStage","")!="queue" or not cargo.has("portArrival"):return b
			queued=b
		if is_berth(b):choices.append(b)
	if not queued.is_empty():return free_berth(state,choices,cargo,queued)
	if cargo.has("assignedBerth"):
		cargo.erase("assignedBerth")
		cargo.erase("portArrival")
		cargo.erase("unloadAt")
		cargo.erase("mooredAt")
	if preferred.is_empty():
		cargo.shallowWait=Channel.waiting_for_tide(ctx,required)
		return {}
	cargo.erase("shallowWait")
	if choices.size()<2:
		cargo.assignedBerth=berth_id(preferred)
		return preferred
	var queue:={}
	var port:=port_key(stop)
	for other:Dictionary in state.get("shipments",[]):
		if other.id==owner or other.get("portKey","")!=port or other.get("blocked",false):continue
		if other.get("portStage","") not in ["working","queue"]:continue
		var key:String=other.get("assignedBerth",berth_id(preferred))
		queue[key]=float(queue.get(key,0))+remaining_units(other)
	var best:=INF
	for berth:Dictionary in choices:
		var wait:=(float(queue.get(berth_id(berth),0.))+remaining_units(cargo))/cargo_rate(berth,cargo)+mooring_seconds(berth)
		if wait<best:
			preferred=berth
			best=wait
	cargo.assignedBerth=berth_id(preferred)
	return preferred

# Queue state belongs to the shipment, so a save or a different iteration
# order cannot let a later arrival jump the queue. Never accrue work in line.
static func load_size(cargo:Dictionary)->float:
	return goods_size(cargo.get("goods",{}))

static func goods_size(goods:Dictionary)->float:
	var amount:=0.
	for key:String in goods:amount+=maxf(0.,float(goods[key]))
	return amount

# Direct deliveries leave the shipment in small batches. Transshipment
# keeps the manifest intact and records the units already moved separately.
static func remaining_fraction(cargo:Dictionary,goods:Dictionary)->float:
	var mass:=goods_size(goods)
	var batch:=float(cargo.get("unloadBatch",mass))
	if batch<=0.:return 0.
	return clampf((mass-float(cargo.get("transferred",0.)))/batch,0.,1.)

static func remaining_units(cargo:Dictionary)->float:
	return maxf(0.,load_size(cargo)-float(cargo.get("transferred",0.)))

static func cargo_rate(dock:Dictionary,cargo:Dictionary)->float:
	var fish_only:bool=cargo.get("goods",{}).size()==1 and cargo.get("goods",{}).has("fish")
	return rate(dock)*(1.5 if fish_only and dock.get("specialty","")=="fish" else 1.)

static func rate(dock:Dictionary)->float:
	var kit:Dictionary=dock.get("fittings",{})
	var condition:=1.-.48*clampf(maxf(dock.get("wear",0),dock.get("scour",0)),0.,1.)
	var lifting:bool=kit.has("hoist") or dock.get("craneNear",false)
	if dock.get("type","")=="quay":
		# Carts drive up to the ship; a crane works even before porters arrive.
		return condition*1.25*(BARE_RATE*(2.2 if lifting else 1.4)+staff(dock)*PORTER_RATE*(1.5 if lifting else 1.))
	return condition*(1.22 if dock.get("cargoYard",false) else 1.)*(BARE_RATE+staff(dock)*PORTER_RATE*(1.5 if lifting else 1.))*(1.25 if kit.has("quay") or dock.get("onQuay",false) else 1.)

# Count work still on the quay only once per route search. Ships awaiting
# storage or a replacement dock cannot occupy the berth.
static func backlog(state:Dictionary)->Dictionary:
	var work:={}
	for cargo:Dictionary in state.get("shipments",[]):
		if cargo.get("portStage","") not in ["working","queue"] or cargo.get("blocked",false):continue
		var key:String="port:"+cargo.portKey
		work[key]=float(work.get(key,0.))+remaining_units(cargo)
	return work

# Measure real hand-offs. A full warehouse may interrupt the same call
# repeatedly, so keep its accounting stamp on the shipment across saves.
static func record_landing(dock:Dictionary,cargo:Dictionary,amount:float)->void:
	Aside.breathe()
	if amount<=0.:return
	var leg:=int(cargo.get("leg",0))
	if int(cargo.get("countedBerthLeg",-1))!=leg:
		dock.portCalls=int(dock.get("portCalls",0))+1
		cargo.countedBerthLeg=leg
		# A visible road dispatch follows the first real hand-off. The cart
		# is a view of this event, never a second shipment or stock change.
		if cargo.has("unloadAt"):
			dock.lastLandedAt=float(cargo.unloadAt)
			dock.lastLandedKind=str(dock.get("unloadKind",""))
	dock.landedUnits=float(dock.get("landedUnits",0))+amount

static func vacate(dock:Dictionary)->void:
	for field in ["unloadUntil","unloadKind","unloadId","unloadStart"]:dock.erase(field)

# A destroyed or rerouted ship can vanish between handling ticks. Only the
# matching working visit keeps a reservation beyond the visual timer.
static func expire(state:Dictionary,dock:Dictionary)->void:
	if not dock.has("unloadId") or float(dock.get("unloadUntil",0.))>float(state.time):return
	for other:Dictionary in state.get("shipments",[]):
		if other.id!=dock.unloadId or other.get("blocked",false):continue
		if other.get("portStage","")=="working" and other.get("assignedBerth",berth_id(dock))==berth_id(dock):return
	vacate(dock)

static func release(cargo:Dictionary,dock:Dictionary)->void:
	if dock.get("unloadId",-1)==cargo.id:
		cargo.lastPier=berth_id(dock)
		vacate(dock)
	for field in ["assignedBerth","unloadAt","transferred","portKey","portArrival","portStage","berthRank","berthWait","unloadBatch","unloadRate","mooredAt","holdingFor","shallowWait"]:
		cargo.erase(field)

static func defer_unloading(cargo:Dictionary,dock:Dictionary,reason:String)->void:
	var transferred:=float(cargo.get("transferred",0.))
	var batch:=float(cargo.get("unloadBatch",load_size(cargo)))
	release(cargo,dock)
	cargo.transferred=transferred
	cargo.unloadBatch=batch
	cargo.portStage=reason
	cargo.status=TranslationServer.translate("Waiting for free storage") if reason=="storage" else TranslationServer.translate("Waiting for a dock")

static func allowance(state:Dictionary,cargo:Dictionary,stop:Dictionary,dock:Dictionary)->float:
	Aside.breathe()
	if dock.is_empty():
		var tide:bool=cargo.get("shallowWait",false)
		defer_unloading(cargo,dock,"missing")
		cargo.holdingFor=port_key(stop)
		if tide:
			cargo.shallowWait=true
			cargo.status=TranslationServer.translate("Waiting for high water")
		return 0.
	cargo.erase("holdingFor")
	var now:=float(state.time)
	var previous:=float(cargo.get("unloadAt",now))
	cargo.unloadAt=now
	if not cargo.has("unloadBatch"):cargo.unloadBatch=load_size(cargo)
	if not cargo.has("portArrival"):
		# A repaired dock may still remember a vessel that left its queue.
		if cargo.get("portStage","")=="missing" and dock.get("unloadId",-1)==cargo.id:
			dock.erase("unloadId")
		cargo.portArrival=now
		cargo.portKey=port_key(stop)
	if dock.get("unloadId",-1)!=cargo.id:
		var ahead:=0
		var units:=0.
		for other:Dictionary in state.shipments:
			if other.id==cargo.id or other.get("blocked",false):continue
			if other.has("assignedBerth") and other.assignedBerth!=cargo.get("assignedBerth",""):continue
			if other.id==dock.get("unloadId",-1):
				# A long simulation tick can exceed the porters' visual timer.
				# Only legacy shipments need that timer to identify the occupant.
				var busy:bool=other.get("portStage","")=="working" and other.get("portKey","")==cargo.portKey
				var legacy:bool=not other.has("portStage") and float(dock.get("unloadUntil",0.))>now
				if not (busy or legacy):continue
			else:
				if other.get("portKey","")!=cargo.portKey or other.get("portStage","")!="queue":continue
				if other.portArrival>cargo.portArrival or (other.portArrival==cargo.portArrival and other.id>cargo.id):continue
			ahead+=1
			units+=remaining_units(other)
		if ahead>0:
			if cargo.get("portStage","")!="queue":dock.newWaits=int(dock.get("newWaits",0))+1
			cargo.berthRank=ahead
			cargo.berthWait=units/cargo_rate(dock,cargo)
			cargo.portStage="queue"
			cargo.status=TranslationServer.translate("Waiting for a berth")
			return 0.
		cargo.erase("berthWait")
		dock.unloadId=cargo.id
		var delay:=mooring_seconds(dock)
		dock.unloadStart=now+delay
		if delay>0.:cargo.mooredAt=now+delay
		if cargo.get("portStage","")=="queue":
			var waited:=maxf(0.,now-float(cargo.portArrival))
			dock.waitTotal=float(dock.get("waitTotal",0))+waited
			dock.waitCalls=int(dock.get("waitCalls",0))+1
			dock.maxWait=maxf(float(dock.get("maxWait",0)),waited)
		# Only save a resource key for the visible load, never a scene or cargo reference.
		var largest:=0.
		dock.unloadKind=""
		for key:String in cargo.goods:
			if float(cargo.goods[key])>largest:
				dock.unloadKind=key
				largest=float(cargo.goods[key])
		previous=now
	dock.unloadUntil=now+12.
	cargo.berthRank=0
	cargo.portStage="working"
	cargo.status=TranslationServer.translate("Mooring") if now<float(cargo.get("mooredAt",now)) else TranslationServer.translate("Unloading")
	cargo.unloadRate=cargo_rate(dock,cargo)
	return maxf(0.,now-maxf(previous,float(cargo.get("mooredAt",previous))))*cargo.unloadRate


static func repair(state:Dictionary,ship:Dictionary,dt:float)->void:
	Aside.breathe()
	if dt<=0 or ship.hp>=ship.maxHp or not ship.path.is_empty():return
	for city:Dictionary in state.cities:
		if city.team!=ship.team:continue
		var sites:=[city]
		sites.append_array(city.get("districts",{}).values())
		for ctx:Dictionary in sites:
			if maxi(absi(int(ctx.c)-int(ship.c)),absi(int(ctx.r)-int(ship.r)))>1:continue
			var workers:=repair_rate(landing(ctx,true))
			if workers<=0:continue
			var stock:Dictionary=city.economy.realms[city.team].resources
			var amount:=minf(ship.maxHp-ship.hp,minf(dt*workers,float(stock.get("wood",0))*5.))
			if amount<=0:continue
			stock.wood=maxf(0,stock.wood-amount*.2)
			ship.hp+=amount
			return
