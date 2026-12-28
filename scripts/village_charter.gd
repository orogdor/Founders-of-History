extends RefCounted

# A player approves one named rural site at a time. Surveying reads map
# deposits only; no districts, reservations, or town spending until approval.
const Rural=preload("res://scripts/ai_rural.gd")
const District=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Catalog=preload("res://scripts/research_catalog.gd")
const TYPES:=["hunter","lumber","quarry","claypit"]

static func allowed(city:Dictionary)->bool:
	return int(city.get("team",-1))==0 and not city.has("districtOf") and not city.get("besieged",false) and float(city.economy.realms[0].pop)>=9.

static func owns(host,city:Dictionary,site:Dictionary)->bool:
	var tile:=Vector2i(site.c,site.r)
	return Rural.rural_tile(city,site) and int(host.territory_allocation.get("territory",{}).get(District.key(tile),{}).get("id",-1))==int(city.id)

static func buildings(ctx:Variant)->Array:
	if ctx==null:return []
	return ctx.economy.buildings.filter(func(b):return not b.get("virtual",false) and float(b.get("hp",0))>0.)

static func proposals(host,city:Dictionary)->Array:
	if not allowed(city) or city.has("villageOrderV1"):return []
	var eligible:=[]
	for ctx:Dictionary in city.get("districts",{}).values():
		if Rural.rural_tile(city,ctx) and Rural.active_village(city,ctx).is_empty():
			eligible.append(Vector2i(ctx.c,ctx.r))
	for x in range(-3,4):
		for z in range(-3,4):
			if maxi(absi(x),absi(z))>=2 and absi(x)+absi(z)<=4:
				var pos:=Vector2i(city.c+x,city.r+z)
				if pos not in eligible:eligible.append(pos)
	# When both sites are equally near, diversify a second hamlet.
	var existing_jobs:={}
	for district:Dictionary in city.get("districts",{}).values():
		if Rural.active_village(city,district).is_empty():continue
		for job:Dictionary in buildings(district):
			if Rural.active_site(district,job):existing_jobs[job.type]=true
	var options:=[]
	for tile:Vector2i in eligible:
		var site:={"c":tile.x,"r":tile.y}
		if not owns(host,city,site):continue
		var cell:Dictionary=host.city_cell_data(site)
		if not cell.land or cell.mountain:continue
		var ctx:Variant=District.existing(city,tile)
		var present:=buildings(ctx)
		if ctx!=null and not ctx.get("landOffers",[]).is_empty():continue
		var homes:=present.filter(func(b):return b.type=="house").size()
		var repair:bool=homes>=2 and ctx!=null and ctx.get("village",{}).has("idleSince") and Rural.recoverable(ctx)
		if homes>=2 and not repair:continue
		var types:=[]
		for b:Dictionary in present:
			if Rural.active_site(ctx,b):types.append(b.type)
		if types.is_empty() and (present.is_empty() or repair):
			for kind:String in TYPES:
				if present.any(func(b):return b.type==kind):continue
				if cell.deposits.get(Rural.SITES[kind],false) and host.city_build_error({"c":tile.x,"r":tile.y,"team":0,"economy":city.economy},kind).is_empty():types.append(kind)
		if types.is_empty():continue
		var route:Variant=host.district_land_path(city,site,0,city)
		if route==null or route.is_empty() or route.size()>7:continue
		for kind:String in types:
			options.append({"c":tile.x,"r":tile.y,"type":kind,"steps":route.size(),"homes":mini(2,homes),"existing":not present.is_empty() and not repair,"repair":repair})
	options.sort_custom(func(a,b):return rank(a)+int(existing_jobs.has(a.type))*6<rank(b)+int(existing_jobs.has(b.type))*6)
	if options.size()<2:return options
	var best:Dictionary=options[0]
	var other:=[]
	for row:Dictionary in options:
		if row.c==best.c and row.r==best.r:continue
		if row.type!=best.type:return [best,row]
		if other.is_empty():other.append(row)
	return [best]+other

static func rank(site:Dictionary)->int:
	return (-100 if site.get("repair",false) else 0 if site.existing else 100)+int(site.steps)*5+TYPES.find(site.type)-int(site.homes)*10

static func base_cost(site:Dictionary)->Dictionary:
	var bill:Dictionary={} if site.existing else Economy.DATA.data.buildings[site.type].cost.duplicate()
	for k in Economy.DATA.data.buildings.house.cost:
		bill[k]=float(bill.get(k,0))+float(Economy.DATA.data.buildings.house.cost[k])*(2-int(site.homes))
	return bill

# Advisory only. A player can pay in stages and accept a site sooner.
static func wood_with_home(options:Array)->int:
	if options.is_empty():return 0
	var cheapest:=INF
	for site:Dictionary in options:
		cheapest=minf(cheapest,float(base_cost(site).get("wood",0)))
	return ceili(cheapest+float(Economy.DATA.data.buildings.house.cost.get("wood",0)))

static func goods(bill:Dictionary)->String:
	var result:=PackedStringArray()
	for key in bill:
		if float(bill[key])>0.:result.append("%d %s"%[ceili(bill[key]),Catalog.good(key)])
	return ", ".join(result)

static func approve(host,city:Dictionary,site:Dictionary)->bool:
	if not allowed(city) or city.has("villageOrderV1") or not owns(host,city,site):return false
	var present:=buildings(District.existing(city,Vector2i(site.c,site.r)))
	if site.existing:
		if not present.any(func(b):return b.type==site.type):return false
	elif site.type not in TYPES or (not present.is_empty() and not site.get("repair",false)):return false
	if mini(2,present.filter(func(b):return b.type=="house").size())!=int(site.homes):return false
	city.villageOrderV1=site.duplicate()
	tick(host,city)
	return true

static func tick(host,city:Dictionary)->void:
	var order:Dictionary=city.get("villageOrderV1",{})
	if order.is_empty() or not allowed(city):return
	var now:=float(host.game.time)
	if now<float(order.get("next",0)):return
	order.next=now+20.
	order.erase("missing")
	if not owns(host,city,order):
		city.erase("villageOrderV1")
		return
	var route:Variant=host.district_land_path(city,order,0,city)
	if route==null or route.is_empty():
		order.status="Road blocked"
		return
	var at:=Vector2i(order.c,order.r)
	var ctx:Variant=host.district_context_at(city,at,true)
	if ctx==null or not ctx.has("id") or not ctx.get("landOffers",[]).is_empty():
		order.status="Check the site and outstanding land offers"
		return
	var items:=buildings(ctx)
	var homes:=items.filter(func(b):return b.type=="house").size()
	var work:=items.filter(func(b):return b.type==order.type)
	if not Rural.active_village(city,ctx).is_empty():
		city.erase("villageOrderV1")
		return
	var kind:String=order.type
	if not work.is_empty():
		order.existing=true
		# A paid workplace can share a delivery run with the two
		# approved homes. A stalled or unstaffable one cannot.
		if not Rural.active_site(ctx,work[0]) and not Rural.committed_site(ctx,work[0]):
			order.status="Waiting for a working business"
			return
		if homes>=2 or int(order.get("ordered",0))+int(order.homes)>=2:
			order.status="Waiting for both homes to open"
			return
		kind="house"
	elif order.existing or (not items.is_empty() and not (order.get("repair",false) and homes>=2 and Rural.recoverable(ctx))):
		order.status="Workplace missing or site occupied"
		return
	var err:String=host.city_build_error(ctx,kind)
	if not err.is_empty():
		order.status=err
		return
	var stock:Dictionary=city.economy.realms[0].resources
	var cost:Dictionary=Economy.DATA.data.buildings[kind].cost
	# Do not fund a second rural worksite with the last shelter materials.
	# Already paid construction, replacement jobs and emergency hunting continue.
	var more:bool=kind!="house" and not order.get("repair",false) and city.districts.values().any(func(d):return d.has("village"))
	if more and kind!="hunter" and city.economy.realms[0].get("foodShortage",false):
		order.status="Waiting for food supplies"
		return
	var missing:={}
	for good in cost:
		var target:=float(cost[good])
		if more:target+=float(Economy.DATA.data.buildings.house.cost.get(good,0))
		if float(stock.get(good,0))<target:missing[good]=target-float(stock.get(good,0))
	order.missing=missing
	if not missing.is_empty():
		order.status="Waiting for building materials"
		return
	if not host.place_ai_building(ctx,host.ensure_city_runtime(ctx),kind,city,false,24):
		order.status="Check usable space, route and regional materials"
		return
	ctx.villageWork=true
	if host.has_method("visible_city_detail") and host.visible_city_detail(ctx)!=null:host.refresh_house_context(ctx)
	if kind=="house":order.ordered=int(order.get("ordered",0))+1
	else:order.existing=true
	order.status="Delivering materials"
