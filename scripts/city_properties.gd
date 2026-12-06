extends RefCounted

const Budget=preload("res://scripts/house_family_budget.gd")
const Fittings=preload("res://scripts/property_fittings.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Edit=preload("res://scripts/house_plan_edit.gd")
const District=preload("res://scripts/district_context.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const COSTS:={"bed":{"wood":2},"table":{"wood":3},"shelf":{"wood":2},"bench":{"wood":2},"fence":{"wood":2},"vegBed":{"wood":1,"water":2},"periodYardBench":{"wood":3},"bronzeQuenchTrough":{"wood":3,"water":2},"anvil":{"iron":2},"workbench":{"wood":4},"tools":{"stone":2,"wood":1},"rack":{"wood":2}}
const COMMONS:=["hall","field","bridge","dock","palisade","stonewall","reinforced_wall","watchtower","stonetower","gatehouse","keep"]

static func actual_plan(b:Dictionary,age:int)->Dictionary:
	var plan:Dictionary=b.get("houseDesignV354",{})
	if plan.has("items"):return plan
	var shell:=str(b.get("shellType",b.type))
	if shell=="house":return preload("res://scripts/house_site_plans.gd").base_for_house(b,age)
	var id:=Period.designer_id("tailor" if shell=="tannery" else shell,age)
	return Period.get_plan(id)

static func refresh_fittings(b:Dictionary,age:int)->void:
	var plan:=actual_plan(b,age)
	var items:=Fittings.inventory(plan)
	b.fixtureComfort=Fittings.comfort(items)
	b.hasSleepingPlace=Fittings.has_any(items,Fittings.SLEEP) if plan.has("items") else true
	b.fixtureOutput=Fittings.output_factor(b.type,items) if plan.has("items") else 1.
	b.fixtureAge=age
	b.fixtureKind=b.type

static func installation_cost(before:Dictionary,after:Dictionary)->Dictionary:
	var previous:=Fittings.inventory(before)
	var current:=Fittings.inventory(after)
	var total:Dictionary={}
	for kind:String in current:
		var more:=maxi(0,int(current[kind])-int(previous.get(kind,0)))
		if more==0:continue
		var materials:Dictionary=COSTS.get(kind,{"stone":3,"clay":2} if kind in Fittings.FIREBOX else {"wood":1})
		for good:String in materials:total[good]=float(total.get(good,0))+float(materials[good])*more
	return total

static func next_item(b:Dictionary,age:int)->String:
	var plan:=actual_plan(b,age)
	if not plan.has("id") or not plan.has("items"):return ""
	var items:=Fittings.inventory(plan)
	var options:Array=[]
	if b.type=="house" or b.type in Fittings.REST:
		if b.type=="house":options.append(["bed",Fittings.SLEEP])
		options.append_array([["table",Fittings.TABLE],["shelf",Fittings.SHELF],["bench",Fittings.SEAT]])
		if plan.get("yard",[]).size()>=3:
			options.append_array([["periodYardBench",["periodYardBench"]],["fence",["fence"]],["vegBed",Fittings.GARDEN]])
	elif b.type=="smith":
		if not Fittings.has_any(items,Fittings.FIREBOX):return ""
		options=[["bronzeQuenchTrough",Fittings.QUENCH],["anvil",["anvil"]],["workbench",Fittings.BENCH]]
	elif not str(Economy.DATA.data.buildings.get(b.type,{}).get("out","")).is_empty():
		options=[["workbench",Fittings.BENCH],["tools",Fittings.TOOLS],["rack",Fittings.STORAGE]]
	for pair:Array in options:
		if not Fittings.has_any(items,pair[1]):return pair[0]
	return ""

static func free_place(plan:Dictionary,item:String)->Dictionary:
	var yard:=item in ["periodYardBench","vegBed"]
	var floors:=Plan.plan_geometry(plan).floors as Array
	var areas:=floors.duplicate()
	if yard:
		var boundary:=PackedVector2Array()
		for v:Dictionary in plan.get("yard",[]):boundary.append(Plan.point(v))
		areas=[boundary]
	var dims:Array=Edit.Catalog.data.itemSizes.get(item,[20,20])
	var size:=Vector2(float(dims[0]),float(dims[1]))
	for poly:PackedVector2Array in areas:
		if poly.size()<3:continue
		var bounds:=Rect2(poly[0],Vector2.ZERO)
		for v:Vector2 in poly:bounds=bounds.expand(v)
		for x in range(ceili(bounds.position.x+size.x*.5),floori(bounds.end.x),24):
			for y in range(ceili(bounds.position.y+size.y*.5),floori(bounds.end.y),24):
				var at:=Vector2(x,y)
				var rect:=Rect2(at-size*.5,size).grow(3.)
				var blocked:=false
				for opening:Dictionary in plan.get("openings",[]):
					if opening.get("type","")=="door" and rect.grow(26.).has_point(Plan.point(opening.point)):blocked=true;break
				if blocked:continue
				for other:Dictionary in plan.items:
					var dim:Array=Edit.Catalog.data.itemSizes.get(other.type,[20,20])
					var other_size:=Vector2(float(dim[0]),float(dim[1]))
					if rect.intersects(Rect2(Plan.point(other.point)-other_size*.5,other_size)):
						blocked=true;break
				if blocked:continue
				if yard and plan.has("lotOrigin"):
					var corners:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
					if not Geometry2D.clip_polygons(PackedVector2Array(corners),poly).is_empty():continue
					if floors.any(func(floor_poly):return not Geometry2D.intersect_polygons(PackedVector2Array(corners),floor_poly).is_empty()):continue
					var gate:=Plan.point(plan.lotGate)
					var door:=preload("res://scripts/house_free_lot.gd").align_front(plan)
					if Geometry2D.get_closest_point_to_segment(at,door,gate).distance_to(at)<size.length()*.5+18.:continue
				if yard and floors.any(func(floor_poly):return Geometry2D.is_point_in_polygon(at,floor_poly)):continue
				var zone:=Edit.item_zone(plan,item,at)
				if (yard and zone in ["yard","site"]) or (not yard and zone=="house"):
					return {"type":item,"point":Plan.dict_point(at)}
	return {}

static func yard_fence(plan:Dictionary)->Dictionary:
	var boundary:Array=plan.get("yard",[])
	if boundary.size()<3:return {}
	# Leave the entire entrance-facing side open for visitors and deliveries.
	var door:=Vector2.ZERO
	for opening:Dictionary in plan.get("openings",[]):
		if opening.get("type")=="door" and opening.get("group","")!="inner":
			door=Plan.point(opening.point);break
	var nearest:=INF;var entry:=0
	for i in boundary.size():
		var a:=Plan.point(boundary[i]);var b:=Plan.point(boundary[(i+1)%boundary.size()])
		var target:=Plan.point(plan.lotGate) if plan.has("lotGate") else door
		var d:=Geometry2D.get_closest_point_to_segment(target,a,b).distance_squared_to(target)
		if d<nearest:nearest=d;entry=i
	var next:=plan.duplicate(true)
	next.fences=[]
	for i in boundary.size():
		var a:=Plan.point(boundary[i]);var b:=Plan.point(boundary[(i+1)%boundary.size()])
		if plan.has("lotGate"):
			var gate:=Plan.point(plan.lotGate)
			var axis:=a.direction_to(b)
			var nearest_gate:=Geometry2D.get_closest_point_to_segment(gate,a,b)
			if nearest_gate.distance_to(gate)<52.:
				var half_gap:=sqrt(maxf(0.,52.*52.-gate.distance_squared_to(nearest_gate)))
				var along:=(nearest_gate-a).dot(axis)
				if along-half_gap>20.:next.fences.append({"kind":"rail","a":boundary[i],"b":Plan.dict_point(a+axis*(along-half_gap))})
				if a.distance_to(b)-along-half_gap>20.:next.fences.append({"kind":"rail","a":Plan.dict_point(a+axis*(along+half_gap)),"b":boundary[(i+1)%boundary.size()]})
				continue
		elif i==entry:continue
		if a.distance_to(b)>20.:next.fences.append({"kind":"rail","a":boundary[i],"b":boundary[(i+1)%boundary.size()]})
	return next if not next.fences.is_empty() else {}

static func invest(city:Dictionary,b:Dictionary,age:int)->String:
	var wallet:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily",-1)),{})
	var item:=next_item(b,age)
	if b.get("ownerAuto",true) and b.get("houseDesignV354",{}).has("lotOrigin") and (item.is_empty() or Fittings.has_any(Fittings.inventory(b.houseDesignV354),Fittings.SLEEP)):
		var finish:=Budget.finish_court(city,b,age)
		if finish=="valmis":return ""
		if item.is_empty() and not finish.is_empty():return finish
	if item.is_empty():return "Sobiv sisustus on olemas."
	var stock:Dictionary=city.economy.realms[city.team].resources
	if float(wallet.get("gold",0))<4.:return "Pere kogub raha ja materjale."
	var plan:=actual_plan(b,age)
	var next:Dictionary={}
	if item=="fence":next=yard_fence(plan)
	else:
		var fixture:=free_place(plan,item)
		if not fixture.is_empty():
			next=plan.duplicate(true);next.items.append(fixture)
	if next.is_empty():return "Vaba ruumi napib. Muuda maja plaani."
	var cost:Dictionary=installation_cost(plan,next)
	if item=="fence" and plan.has("lotOrigin"):
		var length:=0.
		for edge:Dictionary in next.fences:length+=Plan.point(edge.a).distance_to(Plan.point(edge.b))/Plan.PX_PER_M
		var stone:={"stone":ceili(length*1.2),"cutstone":2}
		if Budget.savings(wallet)>=38. and Economy.can_afford(stock,stone) and Budget.savings(wallet)>=4.+Budget.price(stone):
			for edge:Dictionary in next.fences:edge.kind="stoneLine"
			cost=stone
		else:cost={"wood":maxi(2,ceili(length*.66))}
	var fee:=4.+Budget.price(cost)
	if float(wallet.get("gold",0))<fee:return "Pere kogub sisustuseks raha."
	if not Economy.can_afford(stock,cost):return "Linna laos napib sisustuse materjale."
	Economy.spend_resources(stock,cost)
	wallet.gold-=fee
	stock.gold=float(stock.get("gold",0))+fee
	b.houseDesignV354=next
	b.ownerInvestments=int(b.get("ownerInvestments",0))+1
	refresh_fittings(b,age)
	city.erase("wellbeingHouseholds")
	return ""

static func tick(state:Dictionary,city:Dictionary)->void:
	var now:=float(state.time)
	if now<float(city.get("nextPropertyReview",0.)):return
	var first:=not city.has("nextPropertyReview")
	city.nextPropertyReview=now+60.
	var life:=Residents.prepare(city,now)
	var adults:Dictionary={}
	var representatives:Dictionary={}
	var residents_at:Dictionary={}
	var workers_at:Dictionary={}
	if not city.has("familyAccounts"):city.familyAccounts={}
	var stock:Dictionary=city.economy.realms[city.team].resources
	for person:Dictionary in life.people:
		if Residents.Families.child(person,now):continue
		var family:=str(int(person.get("familyId",person.id)))
		if not adults.has(family):adults[family]=str(person.get("givenName","Elanik"));representatives[family]=int(person.id)
		if not city.familyAccounts.has(family):city.familyAccounts[family]={"gold":0.}
		if person.get("home",[]).size()==2:residents_at[Vector2i(person.home[0],person.home[1])]=family
		var job:=Residents.job_for(person,life)
		if job.size()>=2:workers_at[Vector2i(job[0],job[1])]=family
		if first or job.size()<2:continue
		var pay:=minf(.55,maxf(0.,float(stock.get("gold",0))-15.))
		stock.gold=float(stock.get("gold",0))-pay
		city.familyAccounts[family].gold+=pay
		Budget.repayment(city.familyAccounts[family],pay,stock)
	var families:=adults.keys()
	var age:=int(state.ages[city.team])
	var bought:=false
	for ctx:Dictionary in District.contexts(city):
		var offset:=Vector2i((int(ctx.c)-int(city.c))*225,(int(ctx.r)-int(city.r))*195)
		for b:Dictionary in ctx.economy.buildings:
			if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
			if b.get("fixtureAge",-1)!=age or b.get("fixtureKind","")!=b.type:refresh_fittings(b,age)
			if b.type in COMMONS or families.is_empty():continue
			var door:=Nav.door(b)
			var pos:=Vector2i(roundi(door.x),roundi(door.z))+offset
			var owner:=str(b.get("ownerFamily",""))
			if not adults.has(owner):
				var preferred:Dictionary=residents_at if b.type=="house" else workers_at
				owner=str(preferred.get(pos,families[posmod(hash(pos),families.size())]))
				b.ownerFamily=owner
			b.ownerName=adults[owner];b.ownerPerson=representatives[owner]
			if b.has("unclaimedHousingCost"):
				Budget.pay(city,owner,b.unclaimedHousingCost,b);b.erase("unclaimedHousingCost")
			if not bought and not first and b.get("ownerAuto",true) and now>=float(b.get("nextInvestment",0)) and float(city.familyAccounts[owner].gold)>=7:
				b.nextInvestment=now+240.
				if invest(city,b,age).is_empty():
					bought=true;ctx.propertyRevision=int(ctx.get("propertyRevision",0))+1
