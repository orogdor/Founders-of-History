extends RefCounted
const ShoreRepair=preload("res://scripts/shore_repair.gd")
const Aside=preload("res://scripts/aside.gd")
## A harbor is a group of real buildings on one shoreline. State lives on
## the primary pier and individual berths, never in the current camera view.
const Economy=preload("res://scripts/economy_rules.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Road=preload("res://scripts/harbor_road.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const Waterfront=preload("res://scripts/waterfront.gd")
const WINDOW:=300.
const COST:={
	"channel":{"wood":6.,"plank":3.},
	"basin":{"plank":10.,"stone":22.,"wood":8.},
	"fish":{"wood":9.,"plank":5.},
	"navy":{"wood":18.,"plank":15.,"stone":10.},
	"yard":{"wood":14.,"plank":8.,"stone":6.},
	"mole":{"stone":48.,"wood":8.},
	"dredge":{"wood":4.,"plank":2.},
	"repair":{"wood":8.,"stone":4.}
}
const DURATION:={"channel":50.,"basin":120.,"fish":45.,"navy":90.,"yard":75.,"mole":150.,"dredge":60.,"repair":45.}
const LABELS:={"channel":"Mark fairway","basin":"Deepen turning basin","fish":"Build fish landing","navy":"Build naval station","yard":"Build cargo yard","mole":"Build breakwater","dredge":"Dredge channel","repair":"Restore pilings","expand":"Add adjacent berth"}
const LIMITS:=[1,2,4,7,14]
const BASE:=[1,1,2,4,8]

static func tier(pop:int)->int:
	return 4 if pop>=180 else 3 if pop>=100 else 2 if pop>=60 else 1 if pop>=25 else 0

static func docks(ctx:Dictionary)->Array:
	var result:=[]
	for b:Dictionary in ctx.economy.buildings:
		if b.type=="dock" and float(b.get("hp",0))>0 and not b.get("virtual",false):result.append(b)
	return result

static func target(pop:int,age:int,traffic:int)->int:
	if age<1:return 1
	var level:=tier(pop)
	return mini(4 if age==1 else 14,mini(LIMITS[mini(level+1,4)],BASE[level]+traffic))

static func candidates(anchor:Dictionary,age:int)->Array:
	Aside.breathe()
	var points:=[]
	var start:=Vector2(anchor.x,anchor.z)
	var yaw:=float(anchor.shoreAngle)
	var step:=maxf(19.,1.24*preload("res://scripts/merchant_models.gd").SHIP_LENGTH[clampi(age,0,6)])
	for distance in [step,step+5.,step+11.,step*2.]:
		for offset in [0.,5.,-5.,10.,-10.]:
			for side in [-1,1]:
				var p:=start+Vector2(distance*side,offset).rotated(-yaw)
				if absf(p.x)<107. and absf(p.y)<92.:points.append(p)
	return points

# Continue around a curved bay when the tangent to the old pier runs out
# to sea. Candidate points still go through the full placement checks.
static func add_contour(points:Array,anchor:Dictionary,coast:Array)->void:
	Aside.breathe()
	var base:=Vector2(anchor.x,anchor.z)
	var nearby:=[]
	for p:Vector2 in coast:
		var d:=p.distance_squared_to(base)
		if d<17.*17. or d>68.*68.:continue
		if points.any(func(q:Vector2):return p.distance_squared_to(q)<2.25):continue
		nearby.append(p)
	nearby.sort_custom(func(a:Vector2,b:Vector2):return a.distance_squared_to(base)<b.distance_squared_to(base))
	points.append_array(nearby.slice(0,16))

static func fits(group:Array,anchor:Dictionary,coast:Dictionary,age:int)->bool:
	Aside.breathe()
	if not coast.has("shoreAngle") or anchor.get("riverBankV276",false)!=coast.get("riverBankV276",false):return false
	if cos(float(coast.shoreAngle)-float(anchor.shoreAngle))<.58:return false
	var p:=Vector2(coast.p.x,coast.p.z)
	var bow:=p-Vector2(0,9).rotated(-float(coast.shoreAngle))
	var gap:=maxf(18.,1.2*preload("res://scripts/merchant_models.gd").SHIP_LENGTH[clampi(age,0,6)])
	for b:Dictionary in group:
		var center:=Vector2(b.x,b.z)
		if p.distance_to(center)<gap or bow.distance_to(center-Vector2(0,9).rotated(-float(b.get("shoreAngle",0))))<gap:return false
		if b.has("moleSide"):
			var local:=(p-center).rotated(float(b.shoreAngle))
			if local.x*float(b.moleSide)>0 and absf(local.x)<36.:return false
	return true

static func yard_space(ctx:Dictionary,dock:Dictionary)->bool:
	var center:=Vector2(dock.x,dock.z)+Vector2(-6.1,2.5).rotated(-float(dock.get("shoreAngle",0)))
	if absf(center.x)>108. or absf(center.y)>93.:return false
	for other:Dictionary in ctx.economy.buildings:
		if is_same(dock,other) or not other.get("hp",0)>0 or other.get("virtual",false):continue
		if center.distance_to(Vector2(other.x,other.z))<9.:return false
	return true

static func start(city:Dictionary,b:Dictionary,task:String,side:=0,ctx:Dictionary={})->bool:
	Aside.breathe()
	if not COST.has(task) or not Ports.active(b) or b.has("portJob"):return false
	if b.type!="dock" and not (Ports.is_berth(b) and task in ["dredge","repair"]):return false
	if task in ["channel","basin"] and (not b.get("harborOffice",false) or not b.has("approach") or b.get("riverBankV276",false)):return false
	if task=="channel" and b.get("marked",false):return false
	if task=="basin" and (not b.get("marked",false) or not b.get("cargoYard",false) or b.get("basin",false)):return false
	if task in ["fish","navy"] and (not b.get("cargoYard",false) or b.has("specialty")):return false
	if task=="navy" and not b.get("fittings",{}).has("slip"):return false
	if task=="yard" and not yard_space(city if ctx.is_empty() else ctx,b):return false
	if task=="yard" and (b.get("cargoYard",false) or not b.get("harborOffice",false)):return false
	if task=="mole" and (not b.get("cargoYard",false) or b.has("moleSide") or absi(side)!=1 or b.get("riverBankV276",false)):return false
	if task=="dredge" and float(b.get("silt",0))<.1:return false
	if task=="repair" and maxf(b.get("wear",0),b.get("scour",0))<.1:return false
	var stock:Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,COST[task]):return false
	Economy.spend_resources(stock,COST[task])
	b.portJob={"task":task,"done":0.,"side":side}
	return true

# Render heights are compressed near sea level. Convert the shallowest
# valid approach sounding into gameplay depth once, then track sediment.
static func survey(b:Dictionary,visual:PackedVector4Array)->void:
	Aside.breathe()
	if b.get("riverBankV276",false):
		b.channelDepth=2.4
		b.exposure=.5
		return
	if visual.size()!=289 or not b.has("shoreAngle"):return
	var origin:=Vector2(b.x,b.z)
	var shoal:=INF
	var wet:=0
	var samples:=0
	for x in [-2.,0.,2.]:
		for z in [7.5,10.,14.,21.,28.]:
			var p:=origin+Vector2(x,-z).rotated(-float(b.shoreAngle))
			if not DetailTerrain.contains_local(p):continue
			var h:=DetailTerrain.visual_sample(visual,p.x,p.y).z
			if z<=10.:shoal=minf(shoal,maxf(0.,-h))
			if h<0.:wet+=1
			samples+=1
	b.channelDepth=clampf(2.45+shoal*2.5,2.45,4.) if is_finite(shoal) else 3.2
	b.exposure=.45+.55*float(wet)/samples if samples else 1.

static func advance(b:Dictionary,dt:float,weather:Dictionary)->void:
	Aside.breathe()
	var river:bool=b.get("riverBankV276",false)
	var storm:=smoothstep(.64,.97,float(weather.get("amount",0)))
	var ice:=float(weather.get("cover",0))
	var exposed:=float(b.get("exposure",1.))*(.34 if b.has("moleSide") else 1.)*(1.-.72*float(b.get("shelter",0.)))
	var masonry:=.52 if b.get("fittings",{}).has("quay") or b.get("type","")=="quay" else 1.
	var hours:=dt/3600.
	b.silt=minf(4.,float(b.get("silt",0))+hours*(.24 if river else .09)*(1.+storm*2.)*(1.4 if b.has("moleSide") else 1.))
	b.scour=minf(1.,float(b.get("scour",0))+hours*(.055+.29*storm)*exposed*masonry)
	b.wear=minf(1.,float(b.get("wear",0))+hours*(.04+.16*ice+.12*storm*exposed+(.11 if b.has("unloadId") else 0.))*masonry)
	if not b.has("portJob"):return
	var job:Dictionary=b.portJob
	job.done+=dt
	if job.done<DURATION[job.task]:return
	match job.task:
		"channel":b.marked=true
		"basin":
			b.basin=true
			b.silt=0.
		"fish","navy":b.specialty=job.task
		"yard":b.cargoYard=true
		"mole":b.moleSide=job.side
		"dredge":b.silt=0.
		"repair":
			b.wear=0.
			b.scour=0.
	b.erase("portJob")

static func pressure(root:Dictionary,group:Array,dt:float)->void:
	Aside.breathe()
	var busy:=0
	for b:Dictionary in group:
		if b.has("unloadId"):busy+=1
		root.waits=int(root.get("waits",0))+int(b.get("newWaits",0))
		b.erase("newWaits")
	root.observed=float(root.get("observed",0))+dt
	root.occupied=float(root.get("occupied",0))+dt*busy/group.size()
	if root.observed<WINDOW:return
	root.lastUtilization=root.occupied/root.observed
	root.hotWindows=int(root.get("hotWindows",0))+1 if root.lastUtilization>.75 and root.waits>=2 else 0
	if root.hotWindows>=2:
		root.trafficBonus=mini(13,int(root.get("trafficBonus",0))+1)
		root.hotWindows=0
	root.observed=0.
	root.occupied=0.
	root.waits=0

# Idle secondary landings need one watchkeeper. Call the regular crew
# back for scheduled deliveries, repair work and actual traffic. This is
# a staffing request only. Labor.allocate still owns the worker budget.
static func schedule_crew(state:Dictionary,city:Dictionary,ctx:Dictionary,dock:Dictionary,total:int)->void:
	Aside.breathe()
	if city.team==0 or total<2 or not dock.get("harborOffice",false) or not dock.get("overflowQuay",false):
		dock.erase("portStandby")
		return
	var now:=float(state.time)
	if not dock.has("portWatchFrom"):dock.portWatchFrom=now
	var active:bool=dock.has("unloadId") or dock.has("portJob") or dock.get("specialty","")=="navy"
	if ctx.get("harborRoad",{}).has("work"):active=true
	if active:dock.portWatchFrom=now
	if now-maxf(float(dock.portWatchFrom),float(dock.get("lastLandedAt",0.)))<900.:
		dock.erase("portStandby")
		return
	for cargo:Dictionary in state.get("shipments",[]):
		var legs:Array=cargo.get("legs",[])
		for i in range(maxi(0,int(cargo.get("leg",0))),legs.size()):
			var stop:Dictionary=legs[i].get("stop",{})
			if not stop.get("port",false) or stop.get("cityId",-1)!=city.id:continue
			if stop.get("c",-1)==ctx.c and stop.get("r",-1)==ctx.r:
				dock.portWatchFrom=now
				dock.erase("portStandby")
				return
	for ship:Dictionary in state.get("ships",[]):
		if ship.c==ctx.c and ship.r==ctx.r and ship.team==city.team:
			dock.portWatchFrom=now
			dock.erase("portStandby")
			return
	dock.portStandby=true

## Berths along a quay share the porters, the cranes and the light of the harbour.
static func tend_quays(host,ctx:Dictionary,group:Array,age:int,now:float,dt:float)->void:
	Waterfront.refresh(ctx,age)
	var berths:=Waterfront.berths(ctx)
	if berths.is_empty():return
	if group.is_empty():Channel.refresh(host,ctx,Waterfront.obstacles(ctx))
	var weather:Dictionary=host.weather_at(Vector2i(ctx.c,ctx.r))
	for b:Dictionary in berths:
		if b.has("unloadId"):Ports.expire(host.game,b)
		if not b.has("channelDepth"):survey(b,host.detail_visual_for(int(ctx.c),int(ctx.r)))
		b.tide=Channel.tide(now)
		advance(b,dt,weather)

static func tick(host,city:Dictionary)->void:
	Aside.breathe()
	var now:=float(host.game.time)
	var previous:=float(city.get("portSurveyAt",now-10.))
	if now-previous<10.:return
	city.portSurveyAt=now
	var age:=int(host.game.ages[city.team])
	var realm:Dictionary=city.economy.realms[city.team]
	var pop:=int(realm.pop)
	var all:=[city]
	all.append_array(city.get("districts",{}).values())
	var total:=0
	var open_offices:=0
	var sites:=[]
	for ctx:Dictionary in all:
		if ShoreRepair.tend(host,ctx) and host.has_method("show_moved_buildings"):host.show_moved_buildings(ctx)
		var group:=docks(ctx)
		if age>0:tend_quays(host,ctx,group,age,now,now-previous)
		if group.is_empty():continue
		total+=group.size()
		for berth:Dictionary in group:
			if Ports.active(berth) and berth.get("harborOffice",false):open_offices+=1
		sites.append([ctx,group])
	var ordered:=false
	for pair:Array in sites:
		var ctx:Dictionary=pair[0]
		var group:Array=pair[1]
		if age>0:Channel.refresh(host,ctx,group+Waterfront.obstacles(ctx))
		var root:Dictionary=group[0]
		var weather:Dictionary=host.weather_at(Vector2i(ctx.c,ctx.r))
		for dock:Dictionary in group:
			if dock.has("unloadId"):Ports.expire(host.game,dock)
		pressure(root,group,now-previous)
		var goal:=target(pop,age,int(root.get("trafficBonus",0)))
		var pending:=false
		var calls:=0
		for b:Dictionary in group:
			if not Ports.active(b):
				if not b.get("ready",false):pending=true
				continue
			if age==0:continue
			if b.has("overflowQuay"):schedule_crew(host.game,city,ctx,b,open_offices)
			if not b.has("channelDepth") and b.has("shoreAngle"):
				survey(b,host.detail_visual_for(int(ctx.c),int(ctx.r)))
			if not b.get("riverBankV276",false):b.tide=Channel.tide(now)
			advance(b,now-previous,weather)
			calls+=int(b.get("portCalls",0))
			if city.team==0 or ordered or b.has("portJob"):continue
			if float(b.silt)>=.65:ordered=start(city,b,"dredge")
			elif maxf(b.wear,b.scour)>.42:ordered=start(city,b,"repair")
		if city.team==0 or ordered or age<1 or pending or not Ports.active(root):continue
		if now<float(root.get("expandAfter",0.)):continue
		root.expandAfter=now+90.
		if float(realm.resources.get("wood",0))<44. or realm.get("foodShortage",false):continue
		if not root.get("harborOffice",false):continue
		if not root.get("cargoYard",false) and pop>=25 and not root.has("portJob"):
			ordered=start(city,root,"yard",0,ctx)
			if ordered:continue
		if total<goal and (calls>0 or pop>=100) and Ports.staff(root)>=1.:
			ordered=host.expand_harbor(city,ctx,group.back())
			if not ordered and group.size()>1:ordered=host.expand_harbor(city,ctx,root)
			if not ordered and not root.get("riverBankV276",false) and pop>=60 and (pop>=100 or calls>=4):
				ordered=host.extend_harbor(city,ctx)
			if ordered:continue
		if ctx.has("districtOf") and Road.consider(host,city,ctx):
			ordered=true
			continue
		if group.size()>1:
			var fishing:bool=ctx.economy.buildings.any(func(site):return site.type=="fisher" and Ports.active(site))
			var has_fish:bool=group.any(func(site):return site.get("specialty","")=="fish")
			var has_navy:bool=group.any(func(site):return site.get("specialty","")=="navy")
			for berth:Dictionary in group.slice(1):
				if not berth.get("harborOffice",false) or berth.has("specialty") or berth.has("portJob"):continue
				if not berth.get("cargoYard",false):ordered=start(city,berth,"yard",0,ctx)
				elif fishing and not has_fish:ordered=start(city,berth,"fish")
				elif age>=2 and not has_navy and berth.get("fittings",{}).has("slip"):ordered=start(city,berth,"navy")
				if ordered:break
		if ordered:continue
		if pop>=45 and (calls>=2 or (pop>=60 and ctx.has("harborRoad") and Road.nearby_demand(city,ctx))):
			for berth:Dictionary in group:
				if not berth.has("approach") or not berth.get("harborOffice",false) or berth.has("portJob"):continue
				if not berth.get("marked",false):ordered=start(city,berth,"channel")
				elif age>=2 and berth.get("cargoYard",false) and (calls>=4 or Ports.depth(berth)<1.6*Ports.draft(age)):
					if realm.resources.get("stone",0)>60. and realm.resources.get("plank",0)>30.:ordered=start(city,berth,"basin")
				if ordered:break
		if ordered or pop<60 or realm.resources.get("stone",0)<=85.:continue
		# Protect the two exposed ends of a developed harbor, never the channel.
		for edge:Dictionary in group:
			if edge.has("portJob") or edge.has("moleSide") or not edge.get("harborOffice",false):continue
			if not edge.get("cargoYard",false):
				if pop>=100:ordered=start(city,edge,"yard",0,ctx)
			elif group.size()>=2 or pop>=100:
				ordered=start(city,edge,"mole",host.breakwater_side(ctx,edge))
			if ordered:break
