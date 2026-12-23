extends RefCounted
const Aside=preload("res://scripts/aside.gd")

## Lechaion-inspired public works. A corridor connects a mainland port to
## its own town. It never claims land, creates a district or creates a tax stop.
const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const District=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Ports=preload("res://scripts/port_operations.gd")
const SECTION_SECONDS:=[0.,32.,62.]
const COST:=[{},{"wood":2.,"stone":5.},{"plank":3.,"stone":16.}]
const TITLES:=["","Build harbor road","Fortify harbor road"]
const MAX_SECTIONS:=24

static func price(stage:int,sections:int)->Dictionary:
	var cost:Dictionary={}
	for k:String in COST[stage]:cost[k]=float(COST[stage][k])*sections
	return cost

static func hub(ctx:Dictionary)->Dictionary:
	var best:Dictionary={}
	for site:Dictionary in ctx.economy.buildings:
		if site.type!="dock" or not Ports.active(site) or not site.get("cargoYard",false) or not site.get("harborOffice",false):continue
		if best.is_empty() or Ports.staff(site)>Ports.staff(best):best=site
	return best

static func controlled(host,city:Dictionary,step:Dictionary)->bool:
	var p:=Vector2i(step.c,step.r)
	if not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(p):return false
	var index:=p.y*Grid.COLS+p.x
	if index>=host.grid.size() or not Geography.traversable_cell(host.grid[index],p):return false
	var owner:Dictionary=host.territory_allocation.get("territory",{}).get(District.key(p),{})
	if not owner.is_empty():return int(owner.get("id",-1))==int(city.id) and int(owner.get("team",city.team))==int(city.team)
	return District.existing(city,p)!=null

static func usable(host,city:Dictionary,ctx:Dictionary,path:Array)->bool:
	if path.is_empty() or path.size()>MAX_SECTIONS:return false
	if not controlled(host,city,ctx):return false
	var prev:Dictionary=ctx
	for step:Dictionary in path:
		if absi(int(step.c)-int(prev.c))+absi(int(step.r)-int(prev.r))!=1 or not controlled(host,city,step):return false
		prev=step
	return int(prev.c)==int(city.c) and int(prev.r)==int(city.r)

static func quote(host,city:Dictionary,ctx:Dictionary)->Dictionary:
	Aside.breathe()
	if city.team!=ctx.team or not is_same(District.existing(city,Vector2i(ctx.c,ctx.r)),ctx):return {}
	if city.c==ctx.c and city.r==ctx.r:return {}
	var link:Dictionary=ctx.get("harborRoad",{})
	var stage:=int(link.get("stage",0))+1
	if stage>2 or link.has("work") or int(host.game.ages[city.team])<stage:return {}
	if hub(ctx).is_empty() or city.get("besieged",false):return {}
	var path:Variant=link.get("path")
	if path==null:path=host.district_land_path(ctx,city,int(city.team),city)
	if not path is Array or not usable(host,city,ctx,path):return {}
	return {"stage":stage,"path":path,"price":price(stage,path.size()),"seconds":SECTION_SECONDS[stage]*path.size()}

static func order(host,city:Dictionary,ctx:Dictionary,stage:int)->bool:
	Aside.breathe()
	var plan:=quote(host,city,ctx)
	if plan.is_empty() or plan.stage!=stage:return false
	var stock:Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,plan.price):return false
	Economy.spend_resources(stock,plan.price)
	if not ctx.has("harborRoad"):
		ctx.harborRoad={"path":plan.path.duplicate(true),"stage":0}
	var link:Dictionary=ctx.harborRoad
	link.work=0.
	link.last=host.game.time
	return true

# A new berth one tile along a busy shore also needs a feeder road.
# Count the neighboring port only for initial access, never to justify
# a garrison at an unused site or to inflate its landing statistics.
static func nearby_demand(city:Dictionary,ctx:Dictionary)->bool:
	Aside.breathe()
	for other:Dictionary in [city]+city.get("districts",{}).values():
		if is_same(ctx,other) or ctx.team!=other.team:continue
		if maxi(absi(int(ctx.c-other.c)),absi(int(ctx.r-other.r)))>1:continue
		var calls:=0
		for b:Dictionary in other.economy.buildings:
			if b.type!="dock" or b.get("riverBankV276",false) or not Ports.active(b):continue
			calls+=int(b.get("portCalls",0))
		if calls>=4:return true
	return false

static func consider(host,city:Dictionary,ctx:Dictionary)->bool:
	Aside.breathe()
	if city.team==0 or city.get("besieged",false):return false
	var now:=float(host.game.time)
	if now<float(ctx.get("nextHarborRoad",0)):return false
	ctx.nextHarborRoad=now+120.
	var realm:Dictionary=city.economy.realms[city.team]
	if realm.get("foodShortage",false) or realm.pop<45:return false
	var calls:=0
	var working:=0
	for b:Dictionary in ctx.economy.buildings:
		if b.type!="dock" or not Ports.active(b):continue
		calls+=int(b.get("portCalls",0))
		if Ports.staff(b)>0:working+=1
	if working==0:return false
	if calls<2:
		if realm.pop<60 or ctx.has("harborRoad") or not nearby_demand(city,ctx):return false
	var plan:=quote(host,city,ctx)
	if plan.is_empty():return false
	if plan.stage==2:
		var exposed:bool=city.has("lastAmbush") or city.get("atWar",false)
		if not exposed and (working<2 or calls<3 or realm.pop<70):return false
	var reserve:={"wood":32.,"plank":20.,"stone":48.}
	for good:String in plan.price:
		if float(realm.resources.get(good,0))<float(reserve[good])+float(plan.price[good]):return false
	return order(host,city,ctx,plan.stage)

static func advance(link:Dictionary,now:float,working:bool)->void:
	var dt:=maxf(0.,now-float(link.get("last",now)))
	link.last=now
	if not working or not link.has("work"):return
	link.work+=dt
	var stage:=int(link.stage)+1
	if link.work>=SECTION_SECONDS[stage]*link.path.size():
		link.stage=stage
		link.erase("work")

# Rebuild a compact lookup from the live districts. A lost harbor, a washed
# out crossing or a change of borders must not keep granting safe passage.
static func tick(host)->void:
	Aside.breathe()
	var state:Dictionary=host.game
	var now:=float(state.time)
	if now<float(state.get("portRoadCheck",0.)):return
	state.portRoadCheck=now+10.
	var index:={}
	for city:Dictionary in state.cities:
		for ctx:Dictionary in city.get("districts",{}).values():
			if not ctx.has("harborRoad"):continue
			var link:Dictionary=ctx.harborRoad
			var road_open:=usable(host,city,ctx,link.path)
			var staffed:bool=Ports.staff(hub(ctx))>=1. and not city.get("besieged",false)
			link.closed=not road_open
			link.unstaffed=not staffed
			advance(link,now,road_open and staffed)
			if road_open and link.stage>=1:connect_quay(host,ctx,link,now)
			if not road_open:continue
			var prev:Dictionary=ctx
			for i in link.path.size():
				var step:Dictionary=link.path[i]
				var stage:=int(link.stage)
				if link.has("work") and float(link.work)>=SECTION_SECONDS[stage+1]*(i+1):stage+=1
				if stage>0:
					var key:=Roads.road_key(prev,step)
					var old:Dictionary=index.get(key,{})
					var secure:bool=stage==2 and staffed
					if old.is_empty() or stage>old.stage or (secure and not old.secure):
						index[key]={"stage":stage,"team":city.team,"secure":secure,"city":city.id}
				prev=step
	if index!=state.get("portRoads",{}):
		state.portRoads=index
		state.roadRevision=int(state.get("roadRevision",0))+1

# Only the district end needs a new connection. Follow the local navigation
# mask from a real dock entrance to the transfer point, never a road through
# water or a building. The normal road heat cache carries traffic offscreen.
static func connect_quay(host,ctx:Dictionary,link:Dictionary,now:float)->void:
	Aside.breathe()
	var terminal:=hub(ctx)
	if terminal.is_empty() or not terminal.has("landEntry"):return
	if not host.has_method("ensure_city_runtime"):return
	var runtime:Dictionary=host.ensure_city_runtime(ctx)
	var nav:LocalNavigation=runtime.nav
	var rev:=hash([nav.revision,terminal.x,terminal.z])
	if rev==runtime.get("portPathRevision") and now<float(link.get("resurface",0.)):return
	runtime.portPathRevision=rev
	link.resurface=now+600.
	var entrance:Dictionary=terminal.landEntry
	var route:Variant=nav.route(entrance,{"x":0.,"z":0.})
	if route==null or route.size()<2:
		link.erase("access")
		return
	var before:Array=link.get("access",[])
	if before!=route:
		link.access=route
		link.accessRev=int(link.get("accessRev",0))+1
	for point:Dictionary in route:
		var cell:=nav.index(point.x,point.z)
		if cell<0 or nav.road_strength(cell)>68.:continue
		nav.heat[str(cell)]=76.
		nav.heat_last[str(cell)]=nav.trail_time
	ctx.world.trailChanges=float(ctx.world.get("trailChanges",0))+route.size()
