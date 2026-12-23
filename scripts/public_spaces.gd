extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Municipal construction uses the same stock, terrain and entrances in every
## district. Editing it never creates a house, private income or extra citizens.
const C=preload("res://scripts/civic_catalog.gd")
const Districts=preload("res://scripts/district_context.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Prices=preload("res://scripts/build_feedback.gd")
const Lots=preload("res://scripts/land_market.gd")
const Frontage=preload("res://scripts/fortress_frontage.gd")
const KEEP_CLEAR:="Leave room for the street, square or public furniture."
const ACCESS:="Keep a way through for residents, guards and carts."
const OBSTACLE:="Leave the building, plot and entrance clear."
const LIMIT:=36.

static func has_square(parent:Dictionary)->bool:
	for ctx:Dictionary in Districts.contexts(parent):
		for p:Dictionary in C.entries(ctx):
			if p.kind=="square":return true
	return false

static func conflicts(ctx:Dictionary,boundary:PackedVector2Array)->bool:
	if boundary.size()<3 or C.entries(ctx).is_empty():return false
	var bounds:=Rect2(boundary[0],Vector2.ZERO)
	for v in boundary:bounds=bounds.expand(v)
	for p:Dictionary in C.entries(ctx):
		if not bounds.grow(C.half(p).length()+.25).has_point(C.center(p)):continue
		if not Geometry2D.intersect_polygons(boundary,C.polygon(p,.06)).is_empty():return true
	return false

static func picked(ctx:Dictionary,point:Vector2)->Dictionary:
	var list:=C.entries(ctx)
	for i in range(list.size()-1,-1,-1):
		if C.inside(list[i],point,.28):return list[i]
	return {}

static func joins(a:Dictionary,b:Dictionary)->bool:
	Aside.breathe()
	if a.kind=="square" and b.kind=="road":return joins(b,a)
	if a.kind=="road" and b.kind=="square":
		var q:=C.local(a,C.center(b)).abs()
		var dx:=maxf(0.,q.x-a.length*.5)
		var dy:=maxf(0.,q.y-C.half(a).y)
		return dx*dx+dy*dy>=6.15*6.15
	if not (a.kind in C.LINES and b.kind in C.LINES):return false
	# Roads can cross. A continuation may meet an existing fence at its end.
	# Two nearly parallel segments must never double-charge the same stretch.
	if (a.kind=="road")!=(b.kind=="road"):return false
	var mid:=C.local(b,C.center(a))
	var cross:=absf(sin(C.angle(a)-C.angle(b)))
	if cross<.07 and absf(mid.y)<(1.9 if a.kind=="road" else .49):
		return absf(mid.x)>=(a.length+b.length)*.5-.07
	if a.kind=="road":return true
	for signum in [-1,1]:
		var tip:=C.at(a,Vector2(signum*a.length*.5,0))
		if C.inside(b,tip,.12):return true
	return false

static func terrain_error(runtime:Dictionary,p:Dictionary)->String:
	Aside.breathe()
	var nav:LocalNavigation=runtime.nav
	var surface:PackedVector4Array=runtime.get("visual",PackedVector4Array())
	var box:=C.half(p)
	var nx:=maxi(2,ceili(2*box.x))
	var nz:=maxi(2,ceili(2*box.y))
	var high:=-INF
	var low:=INF
	for i in nx+1:
		for j in nz+1:
			var local:=box*Vector2(2.*i/nx-1.,2.*j/nz-1.)
			if p.kind=="square" and local.length()>box.x:continue
			var q:=C.at(p,local)
			var k:=nav.index(q.x,q.y)
			if absf(q.x)>111. or absf(q.y)>96. or k<0 or nav.base[k]==0:return "Choose dry ground inside this district."
			if not surface.is_empty():
				var h:=Terrain.visual_sample(surface,q.x,q.y).z
				if h<=.05:return "Choose dry ground inside this district."
				high=maxf(high,h)
				low=minf(low,h)
	if not p.kind in C.LINES and high-low>(1.05 if p.kind=="square" else .43):
		return "Choose more level ground for this place."
	return ""

# Verify only the components touching the proposed obstacle. No existing
# through route may be cut, even on a remote tile without a physical hall.
static func connected(nav:LocalNavigation,p:Dictionary,ctx:Dictionary)->bool:
	Aside.breathe()
	if p.kind in ["road","seat","lamp","play"]:return true
	var trial:=nav.clone_for_placement_probe()
	trial.site_mask=nav.site_mask.duplicate()
	trial.access_components=PackedInt32Array()
	C.paint(trial,p)
	if trial.mask==nav.mask:return true
	for b:Dictionary in ctx.economy.buildings:
		if b.get("virtual",false) or b.type in Frontage.Profile.WALLS:continue
		var d:=LocalNavigation.door(b)
		if nav.is_open(d.x,d.z) and not trial.is_open(d.x,d.z):return false
	for person in ctx.world.get("workers",{}).values()+ctx.economy.get("cargo",[]):
		if person is Dictionary and person.has("x") and person.has("z") and nav.is_open(person.x,person.z) and not trial.is_open(person.x,person.z):return false
	var bounds:=Rect2(C.center(p),Vector2.ZERO)
	for q in C.polygon(p):bounds=bounds.expand(q)
	bounds=bounds.grow(2.)
	nav.label_access_components()
	trial.label_access_components()
	var mapped:={}
	for z in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
		for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
			var k:=nav.index(x,z)
			if k<0 or trial.mask[k]==0:continue
			var before:=nav.access_components[k]
			var after:=trial.access_components[k]
			if mapped.get(before,after)!=after:return false
			mapped[before]=after
	return true

static func error(parent:Dictionary,ctx:Dictionary,runtime:Dictionary,p:Dictionary,age:int,full:=true)->String:
	Aside.breathe()
	if not p.get("kind","") in C.KINDS or ctx.is_empty() or parent.is_empty() or int(ctx.id)!=int(parent.id) or int(ctx.team)!=int(parent.team):return "Select a district in your town."
	if p.kind=="square" and has_square(parent):return "This town already has a gathering place."
	if p.kind in C.LINES and (p.length<1. or p.length>LIMIT):return "Choose two points 1 to 36 metres apart."
	var stock:Dictionary=parent.economy.realms[int(parent.team)].resources
	var missing:=Prices.shortage(stock,C.cost(p,age))
	if not missing.is_empty():return TranslationServer.translate("Missing %s")%Prices.format(missing)
	var reason:=terrain_error(runtime,p)
	if not reason.is_empty():return reason
	var boundary:=C.polygon(p,.12)
	if Lots.intersects_offers(ctx,boundary):return OBSTACLE
	for other:Dictionary in C.entries(ctx):
		if C.center(other).distance_to(C.center(p))>C.half(p).length()+C.half(other).length()+.32:continue
		if joins(p,other):continue
		if not Geometry2D.intersect_polygons(boundary,C.polygon(other)).is_empty():return KEEP_CLEAR
	var buildings:=Districts.physical_buildings(parent,ctx)
	if p.kind!="road" and Frontage.blocks_passage(boundary,buildings):return ACCESS
	var nav:LocalNavigation=runtime.nav
	var origin:Variant=null
	for b:Dictionary in buildings:
		if b.get("virtual",false) or b.get("hp",1)<=0:continue
		if b.type=="hall" and absf(b.x)<112.5 and absf(b.z)<97.5:origin=nav.nearest(LocalNavigation.door(b))
		if Vector2(b.x,b.z).distance_to(C.center(p))>C.half(p).length()+50.:continue
		var hit:=Geometry2D.intersect_polygons(boundary,Lots.footprint(b,age))
		if hit.is_empty():
			if p.kind!="road" and b.type not in Frontage.Profile.WALLS:
				var door:=LocalNavigation.door(b)
				if C.inside(p,Vector2(door.x,door.z),.68):return ACCESS
			continue
		if p.kind=="road" and b.type in Frontage.Profile.GATES:
			# Permit a street along the open lane, never through a gatepost.
			for overlap:PackedVector2Array in hit:
				for v in overlap:
					var lane:=Frontage.Profile.local_point(v,b)
					if absf(lane.x)>2.05:return ACCESS
			continue
		return OBSTACLE
	for res:Dictionary in ctx.world.get("resources",[]):
		if res.kind in ["tree","game","berry","fish"] or res.get("removed",false):continue
		if C.inside(p,Vector2(res.x,res.z),3.):return OBSTACLE
	if full:
		if origin!=null and p.kind not in C.LINES:
			var approach:Variant=nav.nearest({"x":p.x,"z":p.z},4)
			if approach==null or not nav.reachable(origin,approach):return ACCESS
		if not connected(nav,p,ctx):return ACCESS
	return ""

static func changed(parent:Dictionary,ctx:Dictionary,runtime:Dictionary)->void:
	var world:Dictionary=ctx.world
	world.revision=int(world.get("revision",0))+1
	world.publicRevision=int(world.get("publicRevision",0))+1
	world.trailChanges=float(world.get("trailChanges",0))+1.
	parent.publicRevision=int(parent.get("publicRevision",0))+1
	runtime.nav.bind_world(world)
	runtime.nav.rebuild(ctx.economy.buildings,world.resources)

static func place(parent:Dictionary,ctx:Dictionary,runtime:Dictionary,p:Dictionary,age:int,now:float)->String:
	Aside.breathe()
	var reason:=error(parent,ctx,runtime,p,age)
	if not reason.is_empty():return reason
	var stock:Dictionary=parent.economy.realms[int(parent.team)].resources
	var price:=C.cost(p,age)
	for key in price:stock[key]=float(stock[key])-price[key]
	var record:=p.duplicate()
	record.placedAt=now
	record.readyAt=now+((30. if age==0 else 60.) if p.kind=="square" else 0.)
	if not ctx.world.has(C.KEY):ctx.world[C.KEY]=[]
	ctx.world[C.KEY].append(record)
	for res:Dictionary in ctx.world.resources:
		if res.kind in ["tree","berry"] and C.inside(p,Vector2(res.x,res.z),.7):
			res.cleared=true
			res.removed=true
			res.amount=0.
	changed(parent,ctx,runtime)
	return ""

static func remove(parent:Dictionary,ctx:Dictionary,runtime:Dictionary,p:Dictionary)->bool:
	if p.is_empty() or int(parent.id)!=int(ctx.id) or not C.entries(ctx).has(p):return false
	C.entries(ctx).erase(p)
	changed(parent,ctx,runtime)
	return true

# Join the outer course of a completed square to a busy existing path.
# Inspect a bounded ring instead of scanning the district's whole road map.
static func link_square(city:Dictionary,runtime:Dictionary,age:int,now:float)->bool:
	Aside.breathe()
	var nav:LocalNavigation=runtime.nav
	if nav.heat.is_empty() or not nav.paved.is_empty():return false
	var plaza:Dictionary={}
	for p:Dictionary in C.entries(city):
		if p.kind=="square" and C.ready(p,now):plaza=p
	if plaza.is_empty():return false
	var center:=C.center(plaza)
	var links:=[]
	var reserve:Variant=city.get("marketReserve")
	for i in 32:
		var axis:=Vector2.RIGHT.rotated(TAU*i/32.)
		for radius in range(8,16):
			var q:=(center+axis*radius).round()
			var index:=nav.index(q.x,q.y)
			if index<0 or nav.mask[index]==0:break
			var power:=nav.road_strength(index)
			if power<4.:continue
			if reserve is Dictionary and reserve.has("x") and absf(q.x-reserve.x)<18. and absf(q.y-reserve.z)<17.:break
			var edge:=center+center.direction_to(q)*6.46
			if q.distance_squared_to(edge)>=1.:
				links.append({"a":edge,"b":q,"weight":minf(64.,power)-float(radius-8)*6.})
			break
	links.sort_custom(func(a,b):return a.weight>b.weight)
	for link:Dictionary in links.slice(0,4):
		var road:=C.create("road",link.a,0.,link.b)
		if place(city,city,runtime,road,age,now).is_empty():return true
	return false

# Spend only from the AI's surplus. Player towns must always opt in.
static func improve(city:Dictionary,runtime:Dictionary,age:int,now:float)->bool:
	Aside.breathe()
	if int(city.team)==0 or city.has("districtOf") or now<float(city.get("nextPublicWork",0.)):return false
	city.nextPublicWork=now+178.
	var realm:Dictionary=city.economy.realms[int(city.team)]
	var pop:=int(realm.pop)
	if pop<6 or realm.get("foodShortage",false) or float(realm.resources.get("wood",0))<35. or float(realm.resources.get("stone",0))<28.:return false
	if age>=1 and pop>=24 and int(city.get("publicLinkChecks",0))<3 and C.entries(city).size()>=2 and runtime.nav.paved.is_empty():
		city.publicLinkChecks=int(city.get("publicLinkChecks",0))+1
		if link_square(city,runtime,age,now):return true
	var kind:=""
	var origin:=Vector2.ZERO
	for b:Dictionary in city.economy.buildings:
		if b.type=="hall":origin=Vector2(b.x,b.z)
	for key in ["square","play","game","lamp","music","garden","seat"]:
		if key=="square" and has_square(city):continue
		if not C.entries(city).any(func(item):return item.kind==key):
			kind=key
			break
	var furniture:=C.entries(city).filter(func(p):return p.kind not in C.LINES)
	if kind.is_empty() or furniture.size()>=1+pop/6:return false
	var reserve:Variant=city.get("marketReserve")
	for i in 12:
		var theta:=i*2.39996+float(city.id)*.67+floorf(now/178.)
		var point:=origin+Vector2.DOWN.rotated(theta)*(14.+i*1.25)
		if reserve is Dictionary and reserve.has("x") and absf(point.x-reserve.x)<18. and absf(point.y-reserve.z)<17.:continue
		var p:=C.create(kind,point,-theta)
		if place(city,city,runtime,p,age,now).is_empty():return true
	return false
