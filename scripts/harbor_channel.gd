extends RefCounted
const Aside=preload("res://scripts/aside.gd")

## Local soundings for harbor pilots. Coordinates are relative to the deck,
## +Z inland. Use a turning point beyond the curved ends of both moles.
const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const MOUTH:=32.
const TIDE_SECONDS:=720. # two high waters per 1440-second game day
const AMPLITUDE:=.22

static func cell_offset(local:Vector2)->Vector2i:
	return Vector2i(floori((local.x+112.5)/225.),floori((local.y+97.5)/195.))

static func surface(host,ctx:Dictionary,local:Vector2,charts:Dictionary)->float:
	var offset:=cell_offset(local)
	var cell:=Vector2i(ctx.c,ctx.r)+offset
	if not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(cell):return INF
	if not charts.has(cell):charts[cell]=host.detail_visual_for(cell.x,cell.y)
	var p:=local-Vector2(offset)*Vector2(225.,195.)
	var field:PackedVector4Array=charts[cell]
	return Terrain.visual_sample(field,p.x,p.y).z if field.size()==289 else INF

static func sound(host,ctx:Dictionary,local:Vector2,charts:Dictionary)->float:
	return maxf(0.,-surface(host,ctx,local,charts))

# Same curved centreline for the survey, visual mesh and walker.
static func arm(distance:float)->float:
	return 15.5-.64*clampf(distance-16.,0.,5.)

# An arm may reach the next *water* tile, but never claim an adjacent
# district's shore or obstruct an already surveyed navigation lane.
static func mole_fits(host,ctx:Dictionary,dock:Dictionary,side:int)->bool:
	Aside.breathe()
	var charts:={}
	var origin:=Vector2(dock.x,dock.z)
	var at:=Vector2i(ctx.c,ctx.r)
	var yaw:=float(dock.shoreAngle)
	for site:Dictionary in ctx.economy.buildings:
		if is_same(site,dock) or site.get("virtual",false) or float(site.get("hp",0))<=0.:continue
		var delta:=(Vector2(site.x,site.z)-origin).rotated(yaw)
		if delta.x*side>0 and absf(delta.x)<34. and delta.y<10.:return false
	for i in range(-5,22):
		var mid:=origin+Vector2(arm(i)*side,-i).rotated(-yaw)
		for site:Dictionary in ctx.economy.buildings:
			if not site.has("approach") or not site.get("ready",false) or site.get("hp",0)<=0:continue
			var rel:=(mid-Vector2(site.x,site.z)).rotated(float(site.shoreAngle))
			if -rel.y<5. or -rel.y>36.:continue
			if absf(rel.x-float(site.approach.drift)*smoothstep(8.,MOUTH,-rel.y))<6.4:return false
		for edge:float in [-1.6,0.,1.6]:
			var p:=mid+Vector2(edge,0.).rotated(-yaw)
			var cell:=at+cell_offset(p)
			var level:=surface(host,ctx,p,charts)
			if not is_finite(level):return false
			if cell!=at:
				var index:=cell.y*Grid.COLS+cell.x
				if index>=host.grid.size() or host.grid[index].get("land",true) or level>=0.:return false
			elif i>=0 and level>.12:return false
			elif i<0 and level>1.3:return false
	return true

static func blocked(point:Vector2,other:Dictionary,clearance:float)->bool:
	var p:=(point-Vector2(other.x,other.z)).rotated(float(other.get("shoreAngle",0.)))
	if other.has("edge"):
		var deep:=3.4 if other.type=="quay" else 3.
		return absf(p.x)<float(other.edge.l)*.5+clearance*.6 and absf(p.y)<deep+clearance
	if absf(p.x)<1.7+clearance and absf(p.y)<6.+clearance:return true
	if not other.has("moleSide"):return false
	var dx:=p.x*float(other.moleSide)
	if p.y< -23.-clearance or p.y>6.+clearance:return false
	return absf(dx-arm(-p.y))<1.6+clearance

# Probe three columns at the entrance and alternate headings when a reef
# or headland obstructs a straight line. An uncharted old berth stays usable.
static func route(host,ctx:Dictionary,dock:Dictionary,piers:Array)->Dictionary:
	Aside.breathe()
	if not dock.has("shoreAngle") or dock.get("riverBankV276",false):return {}
	var center:=Vector2(dock.x,dock.z)
	var yaw:=float(dock.shoreAngle)
	var charts:={}
	var best:={}
	var score:=-INF
	for drift:float in [0.,-4.,4.,-8.,8.,-13.,13.]:
		var limit:=INF
		for distance in range(9,34,3):
			var x:=drift*smoothstep(8.,MOUTH,float(distance))
			var p:=center+Vector2(x,-distance).rotated(-yaw)
			var clear:=true
			for other:Dictionary in piers:
				if not is_same(other,dock) and blocked(p,other,2.4):clear=false;break
			if not clear:
				limit=0.
				break
			for y:float in [-2.4,0.,2.4]:
				limit=minf(limit,sound(host,ctx,p+Vector2(y,0).rotated(-yaw),charts))
			if limit<=0.:break
		if limit<=0.:continue
		var candidate:=minf(limit,1.)-.015*absf(drift)
		if candidate>score:
			score=candidate
			best={"drift":drift,"sounding":limit}
	return best

static func refresh(host,ctx:Dictionary,piers:Array)->void:
	Aside.breathe()
	var signature:=[]
	for dock:Dictionary in piers:
		signature.append([dock.get("x",0),dock.get("z",0),dock.get("shoreAngle",0.),dock.get("moleSide",0),dock.get("ready",false),dock.get("berth",false)])
	var rev:=hash([signature,host.game.get("terrainRevision",0)])
	if ctx.get("chartRevision")==rev:return
	ctx.chartRevision=rev
	for b:Dictionary in piers:
		if b.get("riverBankV276",false) or not b.get("ready",false):continue
		if b.has("edge") and not b.get("berth",false):continue
		var plan:=route(host,ctx,b,piers)
		if plan.is_empty():b.erase("approach")
		else:b.approach=plan

static func tide(time:float)->float:
	return AMPLITUDE*sin(TAU*fposmod(time,TIDE_SECONDS)/TIDE_SECONDS)

static func water_depth(dock:Dictionary)->float:
	var base:=float(dock.get("channelDepth",2.4 if dock.get("riverBankV276",false) else 3.2))
	if dock.has("approach"):base=minf(base,2.45+2.5*float(dock.approach.sounding))
	var head:=0. if dock.get("riverBankV276",false) else float(dock.get("tide",0.))
	var extra:=.8 if dock.get("basin",false) else 0.
	# The front of a quay stands in deeper water than the head of a jetty.
	if dock.get("type","")=="quay":extra+=.6
	return maxf(0.,base+head+extra-float(dock.get("silt",0.)))

static func high_water(dock:Dictionary)->float:
	if not dock.has("tide") or dock.get("riverBankV276",false):return water_depth(dock)
	var test:=dock.duplicate()
	test.tide=AMPLITUDE
	return water_depth(test)

static func waiting_for_tide(ctx:Dictionary,draft:float)->bool:
	for b:Dictionary in ctx.economy.buildings:
		if not (b.type=="dock" or b.get("berth",false)) or not b.get("ready",false) or b.get("disabled",false) or b.get("hp",0)<=0:continue
		if water_depth(b)<draft and high_water(b)>=draft:return true
	return false

static func lane_point(origin:Vector2,yaw:float,drift:float,dist:float)->Vector2:
	return origin+Vector2(drift*smoothstep(8.,MOUTH,dist),-dist).rotated(-yaw)

# A vessel follows the fairway until its stern clears the breakwater, then
# turns out to sea. Distribute waiting ships in offshore rows, never on a quay.
static func maneuver(stop:Dictionary,open_water:Vector2,away:float,leaving:bool)->void:
	Aside.breathe()
	var yaw:float=stop.yaw
	var center:Vector2=stop.origin
	var drift:float=stop.drift
	var distance:float=stop.offshore
	var length:float=stop.get("length",0.)
	var bow_to:bool=stop.get("bowTo",false)
	var turning:=MOUTH+length*.5+2.
	var outer:=lane_point(center,yaw,drift,turning)
	var old:Vector2=stop.point
	var leg:=turning-distance
	var split:=clampf(1.7*leg/maxf(1.,leg+outer.distance_to(open_water)),.16,.60)
	# A bow-to ship backs out until it has cleared the marked channel.
	var astern:=bow_to and leaving
	var heading:float=yaw+(PI if leaving and not astern else 0.)
	if away<split:
		var ratio:=away/split
		var dist:=distance+leg*ratio*ratio*(2.-ratio)
		stop.point=lane_point(center,yaw,drift,dist)
		var derivative:Vector2=(lane_point(center,yaw,drift,dist+.15)-stop.point)*(1. if leaving and not astern else -1.)
		if not derivative.is_zero_approx():heading=atan2(derivative.x,derivative.y)
		var start_turn:=distance if bow_to else maxf(distance,5.+length*.32)
		var end_turn:=start_turn+5. if bow_to else 21.
		stop.heading=lerp_angle(stop.heading,heading,smoothstep(start_turn,end_turn,dist))
	else:
		var ratio:=(away-split)/(1.-split)
		var direction:=(open_water-outer)*(1. if leaving else -1.)
		var control:=outer+Vector2(0,-minf(24.,outer.distance_to(open_water)*.22)).rotated(-yaw)
		stop.point=outer.bezier_interpolate(control,open_water.lerp(control,.33),open_water,ratio)
		if not direction.is_zero_approx():
			stop.heading=lerp_angle(heading,atan2(direction.x,direction.y),smoothstep(0.,.38,ratio))
	if away==0.:stop.point=old

# Seconds to the next rising-water crossing, holding today's silt constant.
# A negative value means that the obstruction requires actual works.
static func wait_seconds(b:Dictionary,draft:float,now:float)->float:
	if water_depth(b)>=draft:return 0.
	if not b.has("tide") or high_water(b)<draft:return -1.
	var needed:=(draft-water_depth(b)+float(b.tide))/AMPLITUDE
	var crossing:=asin(clampf(needed,-1.,1.))*TIDE_SECONDS/TAU
	return fposmod(crossing-now,TIDE_SECONDS)
