extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Only the usable plots inside the original curtain count towards expansion.
const Layout=preload("res://scripts/historic_city_layout.gd")
const District=preload("res://scripts/district_context.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const TARGET:=.90
const WORKSHOPS=Layout.CRAFT+Layout.FIRE_WORKS+["tannery","armor_workshop","master_workshop","printer","silk_weaver","perfumery","chocolatier","electronics_factory","siegeworkshop","refinery","trade_yard","inn","stable","dairy","autofactory","laboratory"]
const PRIORITY=["market","warehouse","well","school","study","library","academy","townhall","barracks","guildhall","infirmary","temple","chapel","scriptorium"]
const MOVABLE=["house","saw","weaver","tailor","smith","mason","cartwright","stable","pottery_kiln","jeweler","mill"]
const CELL:=2.
static func regulated(kind:String)->bool:
	return kind=="house" or kind in WORKSHOPS

static func rural(city:Dictionary,ctx:Dictionary)->bool:
	return ctx.get("villageWork",false) or (ctx.has("districtOf") and not ctx.get("urbanExpansionV138",false) and maxi(abs(int(ctx.c-city.c)),abs(int(ctx.r-city.r)))>=2)

static func outline(city:Dictionary)->Array:
	return Layout.outline(city.get("stoneDefensePlanV166",city.get("defensePlanV139",city.get("stoneDefenseReserveV168",{}))))

static func parcel(b:Dictionary)->PackedVector2Array:
	var polygon:=Sites.saved_parcel(b)
	if polygon.size()>=3:return polygon
	var half:=Layout.half_size(b)
	var p:=Vector2(b.x,b.z)
	return PackedVector2Array([p-half,p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)])

# Count the union of occupied parcels once. A vacant cell is buildable only
# when part of a complete site. Exclude the physical curtain. Public approaches are checked separately.
static func occupancy(city:Dictionary,boundary:Array,nav:Variant=null)->float:
	Aside.breathe()
	if boundary.size()<3:return 0.
	var plots:Array=[]
	var stamp:=hash(boundary)
	for ctx:Dictionary in District.contexts(city):
		if rural(city,ctx):continue
		var offset:Vector2=Vector2.ZERO if is_same(ctx,city) else Vector2(ctx.c-city.c,ctx.r-city.r)*Vector2(225,195)
		for b:Dictionary in ctx.economy.buildings:
			if not b.get("ready",false) or b.get("virtual",false) or b.get("hp",0)<=0 or b.type in Layout.Profile.TYPES or b.type in ["field","bridge"]:continue
			var poly:=parcel(b)
			if offset!=Vector2.ZERO:
				for i in poly.size():poly[i]+=offset
			plots.append(poly)
			stamp=hash([stamp,poly])
	var clearances:Array[Rect2]=[]
	# Match the protected mineral buffers used by place_ai_building and
	# the market setback in Economy.build_rule. Trees can still be cleared.
	for resource:Dictionary in city.get("world",{}).get("resources",[]):
		if resource.get("removed",false) or resource.kind in ["tree","berry","game","fish"]:continue
		var r:=10. if resource.get("depositSite",false) else 4.5
		clearances.append(Rect2(Vector2(resource.x,resource.z)-Vector2.ONE*r,Vector2.ONE*2.*r))
	for b:Dictionary in city.economy.buildings:
		if b.type=="market" and b.get("hp",0)>0 and not b.get("virtual",false):
			clearances.append(Rect2(Vector2(b.x,b.z)-Vector2(17.5,16.7),Vector2(35.,33.4)))
	stamp=hash([stamp,clearances,city.get("marketReserve")])
	var memo:Dictionary=city.get("coreSurvey",{})
	# Refresh terrain and worn access strips at most once per two game
	# minutes unless a building, courtyard or boundary changes first.
	if memo.get("stamp")==stamp and (nav==null or (memo.get("ground",false) and absf(nav.trail_time-float(memo.get("at",0)))<120.)):return memo.fill
	var inner:=PackedVector2Array()
	for v in boundary:inner.append(Vector2(v.x,v.z))
	var bounds:=Rect2(inner[0],Vector2.ZERO)
	for v in inner:bounds=bounds.expand(v)
	var step:=maxf(CELL,maxf(bounds.size.x,bounds.size.y)/180.)
	var w:=ceili(bounds.size.x/step)
	var h:=ceili(bounds.size.y/step)
	var origin:=bounds.position+Vector2.ONE*step*.5
	var occupied:=PackedByteArray()
	occupied.resize(w*h)
	for poly:PackedVector2Array in plots:
		var box:=Rect2(poly[0],Vector2.ZERO)
		for v in poly:box=box.expand(v)
		var lo:=Vector2i(((box.position-origin)/step).ceil().max(Vector2.ZERO))
		var hi:=Vector2i(((box.end-origin)/step).floor().min(Vector2(w-1,h-1)))
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				if Geometry2D.is_point_in_polygon(origin+Vector2(x,y)*step,poly):occupied[y*w+x]=1
	var area:=0
	var free:=PackedByteArray()
	free.resize(w*h)
	var run:=PackedInt32Array()
	run.resize(w)
	var regions:=Geometry2D.offset_polygon(inner,-1.1)
	# Estimate remaining capacity using a standard surveyed residential
	# title, including the yard. Small fitted houses are still allowed.
	var lot:Vector2=preload("res://scripts/historical_streets.gd").LOT
	var side:=maxi(2,roundi(minf(lot.x,lot.y)/step))
	var gaps:=[]
	var layout:=Layout.context(city,2) if nav!=null else {}
	var reserve:Variant=city.get("marketReserve")
	for y in h:
		var across:=0
		for x in w:
			var p:=origin+Vector2(x,y)*step
			var inside:=false
			for r in regions:
				if Geometry2D.is_point_in_polygon(p,r):inside=true;break
			var id:=y*w+x
			if inside and occupied[id]:area+=1
			var open:bool=inside and not occupied[id]
			if open and nav!=null:
				var k:int=nav.index(p.x,p.y)
				if k>=0 and (not nav.is_site_open(p.x,p.y) or nav.paved.has(k) or nav.road_strength(k)>=4.):open=false
			run[x]=run[x]+1 if open else 0
			across=across+1 if run[x]>=side else 0
			if across>=side:
				# A patch on the gate apron, tower steps or the public square
				# is not a house plot, even before its path has worn in.
				if nav!=null and layout.inner.size()>=3:
					var centre:=p-Vector2.ONE*(side-1)*step*.5
					if clearances.any(func(box):return box.has_point(centre)):continue
					if reserve is Dictionary and absf(centre.x-reserve.x)<18. and absf(centre.y-reserve.z)<17.:continue
					var home:={"type":"house","x":centre.x,"z":centre.y}
					if not Layout.fits_inner(layout,home) or not Layout.placement_error(layout,home).is_empty():continue
					if gaps.size()<128:gaps.append({"x":centre.x,"z":centre.y})
				for row in side:
					for col in side:free[id-row*w-col]=1
	var vacant:=free.count(1)
	var fill:=float(area)/maxi(1,area+vacant)
	city.coreSurvey={"stamp":stamp,"fill":fill,"ground":nav!=null,"at":nav.trail_time if nav!=null else 0.,"gaps":gaps,"occupied":area*step*step,"vacant":vacant*step*step}
	return fill

# Prefer the working quay with the shortest approach. Without a port,
# continue the main market road straight out of its nearest gate.
static func corridor(city:Dictionary)->Dictionary:
	Aside.breathe()
	var plan:Dictionary=city.get("stoneDefensePlanV166",city.get("defensePlanV139",city.get("stoneDefenseReserveV168",{})))
	var market:=Vector2.ZERO
	var docks:Array[Vector2]=[]
	for ctx:Dictionary in District.contexts(city):
		var offset:Vector2=Vector2.ZERO if is_same(ctx,city) else Vector2(ctx.c-city.c,ctx.r-city.r)*Vector2(225,195)
		for b:Dictionary in ctx.economy.buildings:
			if b.get("hp",0)<=0 or b.get("virtual",false):continue
			if b.type=="market":market=Vector2(b.x,b.z)+offset
			if b.type=="dock":
				var entry:Dictionary=b.get("landEntry",b)
				docks.append(Vector2(entry.x,entry.z)+offset)
	var best:={}
	var score:=INF
	for gate:Dictionary in plan.get("slots",[]):
		if gate.type not in Layout.Profile.GATES:continue
		var p:=Vector2(gate.x,gate.z)
		var out:=Vector2.DOWN.rotated(-Layout.Profile.angle(gate))
		if out.dot(p)<0:out=-out
		var end:=p+out*55.
		var dist:=INF
		for dock in docks:
			# A harbour may lie along a curving wall, just behind the
			# tangent at its nearest gate. Bend around the gate apron.
			if (dock-p).dot(out)<-.40*p.distance_to(dock):continue
			if p.distance_to(dock)<dist:
				dist=p.distance_to(dock)
				end=dock
		var rank:=market.distance_to(p)*.25+(dist if is_finite(dist) else 1000.)
		if rank<score:
			score=rank
			best={"gate":p,"end":end,"port":is_finite(dist),"out":out}
	return best

static func rank(axis:Dictionary,p:Vector2)->float:
	if axis.is_empty():return 0.
	var bend:Vector2=axis.gate+axis.out*16.
	var closest:=Geometry2D.get_closest_point_to_segment(p,bend,axis.end)
	return p.distance_to(closest)+p.distance_to(axis.gate)*.16

static func in_suburb(axis:Dictionary,p:Vector2)->bool:
	if axis.is_empty():return true
	var forward:=Vector2(axis.out)
	var gate:=Vector2(axis.gate)
	var offset:=p-gate
	var beside_port:bool=axis.port and p.distance_to(axis.end)<23.
	return (offset.dot(forward)>0. or beside_port) and rank(axis,p)<=42.

# Spread retries across both flanks of the road. The first pass favours
# frontage. Later passes can fit gaps between earlier buildings and the
# shore, even when the land on one side of the road is entirely flooded.
static func gate_plots(axis:Dictionary,pass_index:int)->Array[Vector2]:
	Aside.breathe()
	var result:Array[Vector2]=[]
	var bend:Vector2=axis.gate+axis.out*16.
	var along:Vector2=bend.direction_to(axis.end)
	if along.is_zero_approx():along=axis.out
	for i in 12:
		var n:=pass_index*12+i
		var distance:=18.+11.*(i/3) if pass_index==0 else 7.+fmod(n*17.73,48.)
		var width:=10.+12.*(i%3) if pass_index==0 else 7.+fmod(n*11.37,30.)
		for side in [-width,width]:
			result.append(axis.gate+axis.out*distance+axis.out.orthogonal()*side)
			if axis.port and distance<=bend.distance_to(axis.end):
				result.append(bend+along*distance+along.orthogonal()*side)
	return result
