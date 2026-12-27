extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Households=preload("res://scripts/household_life.gd")

const Security=preload("res://scripts/wall_security.gd")
const Budget=preload("res://scripts/house_family_budget.gd")
const Fittings=preload("res://scripts/property_fittings.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Furniture=preload("res://scripts/domestic_furniture.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Edit=preload("res://scripts/house_plan_edit.gd")
const District=preload("res://scripts/district_context.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Housing=preload("res://scripts/housing_rules.gd")
const COSTS:={"bed":{"wood":2},"table":{"wood":3},"shelf":{"wood":2},"bench":{"wood":2},"fence":{"wood":2},"vegBed":{"wood":1,"water":2},"periodYardBench":{"wood":3},"bronzeQuenchTrough":{"wood":3,"water":2},"anvil":{"iron":2},"workbench":{"wood":4},"tools":{"stone":2,"wood":1},"rack":{"wood":2}}
const GRADE_VERSION:=2
const COMMONS:=["hall","field","bridge","dock","quay","breakwater","harborcrane","lighthouse","standing_stones","great_fountain","triumphal_arch","palisade","woodgate","stonewall","reinforced_wall","watchtower","stonetower","gatehouse","keep"]

static func actual_plan(b:Dictionary,age:int)->Dictionary:
	var plan:Dictionary=b.get("houseDesignV354",{})
	if plan.has("items"):return plan
	var shell:=str(b.get("shellType",b.type))
	if shell=="house":return preload("res://scripts/house_site_plans.gd").base_for_house(b,age)
	var id:=Period.designer_id(shell,age)
	return Period.get_plan(id)

static func grade_version(age:int)->int:
	if age>=3:return GRADE_VERSION+2
	return GRADE_VERSION+1 if age in [1,2] else GRADE_VERSION

static func ensure_fittings(b:Dictionary,age:int)->void:
	if b.get("fixtureGradeVersion",0)!=grade_version(age) or b.get("fixtureAge",-1)!=age or b.get("fixtureKind","")!=b.type:
		refresh_fittings(b,age)

static func refresh_fittings(b:Dictionary,age:int)->void:
	Aside.breathe()
	var plan:=actual_plan(b,age)
	var items:=Fittings.inventory(plan)
	b.fixtureComfort=Fittings.comfort(items)
	b.hasSleepingPlace=Fittings.has_any(items,Fittings.SLEEP) if plan.has("items") else true
	var choices:Array=Edit.item_options(plan)
	b.designPoints=Fittings.design_points(b.type,plan,items,choices) if plan.has("items") else [0,0,0]
	b.designQuality=int(b.designPoints[0])+int(b.designPoints[1])+int(b.designPoints[2])
	b.fixtureOutput=0.80+0.04*int(b.designQuality) if b.designQuality>0 else 1.
	if b.type=="smith" and plan.has("items") and not Fittings.has_any(items,Fittings.FIREBOX):
		b.fixtureOutput=0.
	b.erase("unfittedItems")
	b.fixtureGradeVersion=grade_version(age)
	b.fixtureAge=age
	b.fixtureKind=b.type

static func item_cost(kind:String)->Dictionary:
	Aside.breathe()
	if Furniture.known(kind):return preload("res://data/house_editor_costs.json").data.itemCost[kind]
	match kind:
		"airfieldPlane":return {"machines":3,"steel":4,"rubber":1}
		"wheelLoader":return {"machines":2,"steel":2,"rubber":1}
		"substation","factorySwitchboard","labStation":return {"copper":2,"electronics":1}
		"processVessels","storageTank","factoryDrive","factoryLathe":return {"steel":3,"machines":1}
		"factoryChimney","workerChimney":return {"stone":2,"clay":3}
		"storagePithos","clayTablet","tanningVat","marketTholos","romanMill","dyeBed","romanTileStack","egyptianGrainBin":
			return preload("res://data/house_editor_costs.json").data.itemCost[kind]
	return COSTS.get(kind,{"stone":3,"clay":2} if kind in Fittings.FIREBOX else {"wood":1})

static func installation_cost(before:Dictionary,after:Dictionary)->Dictionary:
	Aside.breathe()
	var previous:=Fittings.inventory(before)
	var current:=Fittings.inventory(after)
	var total:Dictionary={}
	for kind:String in current:
		var more:=maxi(0,int(current[kind])-int(previous.get(kind,0)))
		if more==0:continue
		var materials:=item_cost(kind)
		for good:String in materials:total[good]=float(total.get(good,0))+float(materials[good])*more
	return total

static func next_item(b:Dictionary,age:int,stock:Variant=null)->String:
	Aside.breathe()
	var plan:=actual_plan(b,age)
	if not plan.has("id") or not plan.has("items"):return ""
	var items:=Fittings.inventory(plan)
	var choices:Array=Edit.item_options(plan)
	var options:Array=[]
	var custom:bool=age>=1 and (plan.has("lotOrigin") or plan.has("yardSetting"))
	var taste:=hash([b.get("x",0),b.get("z",0),b.get("ownerFamily","")])
	if b.type=="house" or b.type in Fittings.REST:
		if b.type=="house":options.append(["bed",Fittings.SLEEP])
		options.append_array([["table",Fittings.TABLE],["shelf",Fittings.SHELF],["bench",Fittings.SEAT]])
		if plan.get("yard") is Array and plan.yard.size()>=3:
			options.append(["periodYardBench",["periodYardBench","gardenSeat"]])
			if not custom or plan.get("yardEnclosureV1")!="open" and plan.get("yardSetting")!="town":
				options.append(["fence",["fence"]])
			options.append(["vegBed",Fittings.GARDEN])
		if custom:
			# Preserve the original priorities. Change only the style within each use.
			for pair:Array in options:
				var styles:Array=[pair[0]]
				for alt:String in pair[1]:
					if Furniture.known(alt) and alt in choices and suitable(alt,plan,stock):styles.append(alt)
				pair[0]=styles[posmod(hash([taste,pair[0]]),styles.size())]
	elif b.type=="smith":
		if not Fittings.has_any(items,Fittings.FIREBOX):options.append(["forge",Fittings.FIREBOX])
		options.append_array([["bronzeQuenchTrough",Fittings.QUENCH],["anvil",["anvil"]],["workbench",Fittings.BENCH]])
	elif b.type not in ["tannery","dye_garden"] and not str(Economy.DATA.data.buildings.get(b.type,{}).get("out","")).is_empty():
		options=[["workbench",Fittings.BENCH],["tools",Fittings.TOOLS],["rack",Fittings.STORAGE]]
	for pair:Array in options:
		if Fittings.has_any(items,pair[1]):continue
		if pair[0]=="fence" or pair[0] in choices:
			if not pair[0] in b.get("unfittedItems",[]):return pair[0]
		for alternative in choices:
			if alternative in pair[1] and suitable(alternative,plan,stock) and not alternative in b.get("unfittedItems",[]):return alternative
	for group:Array in Fittings.functions_for(b.type,age):
		if Fittings.has_any(items,group):continue
		for option in choices:
			if option in group and suitable(option,plan,stock) and not option in b.get("unfittedItems",[]):return option
	# Different households choose different finishing touches after essentials.
	if not choices.is_empty() and items.size()<12:
		var start:=posmod(hash([b.get("x",0),b.get("z",0),b.get("ownerFamily",""),b.get("unfittedItems",[]).size()]),choices.size())
		for i in choices.size():
			var option:String=choices[(start+i)%choices.size()]
			if not items.has(option) and suitable(option,plan,stock) and not option in b.get("unfittedItems",[]):return option
	return ""

static func suitable(item:String,plan:Dictionary,stock:Variant)->bool:
	if Furniture.known(item) and stock is Dictionary and not Economy.can_afford(stock,item_cost(item)):return false
	if item=="arbor" and plan.get("regionalArchitectureV1",{}).get("climate")=="cold":return false
	if item in Furniture.OUTDOORS and not (plan.get("yard") is Array or plan.get("plot") is Array):return false
	return true

static func partition_crosses(rect:Rect2,wall:Dictionary)->bool:
	var a:=Plan.point(wall.a)
	var b:=Plan.point(wall.b)
	if rect.has_point(a) or rect.has_point(b):return true
	var corners:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
	for edge in 4:
		if Geometry2D.segment_intersects_segment(a,b,corners[edge],corners[(edge+1)%4])!=null:return true
	return false

# Try functional positions before the exhaustive fit check. Keep these in
# room coordinates so rotating or translating the house rotates the layout too.
static func domestic_positions(plan:Dictionary,kind:String,room:Rect2,size:Vector2,anchors:Array[Vector2],outside:bool)->PackedVector2Array:
	Aside.breathe()
	var points:=PackedVector2Array()
	var margin:=size*.5+Vector2.ONE*15.
	var space:=Rect2(room.position+margin,room.size-2.*margin)
	if not space.has_area():return points
	var key:=hash([plan.id,plan.get("lotGate",{}),plan.get("siteShape",0),kind])
	var left:=0. if key%2==0 else 1.
	var far:=0. if (key>>3)%2==0 else 1.
	var positions:=[]
	for center in anchors:
		var step:=size*.5+Vector2(61.,47.)
		for offset:Vector2 in [Vector2(0,step.y),Vector2(0,-step.y),Vector2(step.x,0),Vector2(-step.x,0)]:
			var at:=center+offset
			if space.has_point(at):points.append(at)
	if outside:
		positions=[Vector2(left,.08),Vector2(1.-left,.08),Vector2(.5,.04),Vector2(left,.87),Vector2(1.-left,.87)]
	elif kind=="writingBureau":
		for opening:Dictionary in plan.get("openings",[]):
			if opening.type=="window":points.append(Plan.point(opening.point).clamp(space.position,space.end))
	elif kind in Fittings.TABLE or kind=="wovenCarpet":
		positions=[Vector2(.5,.45),Vector2(.31,.53),Vector2(.7,.44),Vector2(.44,.75),Vector2(.6,.25)]
	elif kind in Fittings.SLEEP:
		positions=[Vector2(left,far),Vector2(1.-left,far),Vector2(left,1.-far),Vector2(1.-left,1.-far)]
	elif kind in Fittings.SEAT:
		positions=[Vector2(.5,far),Vector2(.5,1.-far),Vector2(left,.5),Vector2(1.-left,.5)]
	else:
		positions=[Vector2(1.-left,0),Vector2(left,1),Vector2(1.-left,1),Vector2(left,0),Vector2(.5,0),Vector2(.5,1)]
	for relative:Vector2 in positions:points.append((space.position+relative*space.size).round())
	return points

static func free_place(plan:Dictionary,item:String)->Dictionary:
	Aside.breathe()
	var yard:bool=item in Furniture.OUTDOORS or item in ["periodYardBench","vegBed","fruitTree","periodGarden","well","saplings","logs","stone","stockShelter"] or plan.get("openSite",false)
	var geometry:=Plan.plan_geometry(plan)
	var floors:=geometry.floors as Array
	var areas:=floors.duplicate()
	if yard:
		var boundary:=PackedVector2Array()
		var outline:Variant=plan.get("yard") if plan.get("yard") else plan.get("plot")
		if not outline is Array:return {}
		for v:Dictionary in outline:boundary.append(Plan.point(v))
		areas=[boundary]
	var dims:Array=Edit.Catalog.data.itemSizes.get(item,[20,20])
	var size:=Vector2(float(dims[0]),float(dims[1]))
	# Group seats around tables and supplies beside the workstation.
	var anchors:Array[Vector2]=[]
	var companions:Array=Fittings.TABLE if item in Fittings.SEAT else Fittings.BENCH if item in Fittings.TOOLS+Fittings.STORAGE else []
	var occupied:Array[Rect2]=[]
	for other:Dictionary in plan.items:
		var dim:Array=Edit.Catalog.data.itemSizes.get(other.type,[20,20])
		var other_size:=Vector2(float(dim[0]),float(dim[1]))
		var center:=Plan.point(other.point)
		occupied.append(Rect2(center-other_size*.5,other_size))
		if other.type in companions:anchors.append(center)
	var stairs:Variant=plan.get("stairs")
	if stairs==null and plan.get("upper") is Dictionary:stairs=plan.upper.get("stairs")
	var best:Dictionary={}
	var best_distance:=INF
	var valid:=0
	for poly:PackedVector2Array in areas:
		if poly.size()<3:continue
		var bounds:=Rect2(poly[0],Vector2.ZERO)
		for v:Vector2 in poly:bounds=bounds.expand(v)
		var domestic:bool=plan.id.begins_with("house@") or Furniture.known(item)
		var passage:Array=plan.get("coveredPassage",[])
		var preferred:=domestic_positions(plan,item,bounds,size,anchors,yard) if domestic else PackedVector2Array()
		var start:=(bounds.position+size*.5).ceil()
		var span:=(bounds.end.floor()-start)/24.
		var rows:=maxi(0,ceili(span.y))
		var cols:=maxi(0,ceili(span.x))
		for attempt in preferred.size()+rows*cols:
			var k:=attempt-preferred.size()
			var at:=preferred[attempt] if k<0 else start+Vector2(floorf(float(k)/rows),k%rows)*24.
			var rect:=Rect2(at-size*.5,size).grow(3.)
			if stairs is Dictionary and stairs.has("start") and stairs.has("end"):
				var clear:=rect.grow(.8*Plan.units_per_m(plan) if stairs.get("alongWall",false) else 12.)
				if Plan.stair_segments(stairs).any(func(leg):return Edit.crosses_rect(leg[0],leg[1],clear)):continue
			var blocked:=false
			if domestic and item!="wovenCarpet":
				for i in range(1,passage.size()):
					if Edit.crosses_rect(Plan.point(passage[i-1]),Plan.point(passage[i]),rect.grow(34.)):
						blocked=true
						break
				if blocked:continue
			for opening:Dictionary in plan.get("openings",[]):
				if opening.get("type","")=="door" and rect.grow(26.).has_point(Plan.point(opening.point)):blocked=true;break
			if blocked:continue
			for obstacle:Rect2 in occupied:
				if rect.intersects(obstacle):blocked=true;break
			if not blocked:
				for wall:Dictionary in plan.get("inner",[]):
					if partition_crosses(rect,wall):
						blocked=true;break
			if blocked:continue
			if yard and plan.has("lotOrigin"):
				var corners:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
				if not Geometry2D.clip_polygons(PackedVector2Array(corners),poly).is_empty():continue
				if floors.any(func(floor_poly):return not Geometry2D.intersect_polygons(PackedVector2Array(corners),floor_poly).is_empty()):continue
				if plan.get("lotGate") is Dictionary:
					var gate:=Plan.point(plan.lotGate)
					var door:=preload("res://scripts/house_free_lot.gd").align_front(plan)
					if Geometry2D.get_closest_point_to_segment(at,door,gate).distance_to(at)<size.length()*.5+18.:continue
			if yard and floors.any(func(floor_poly):return Geometry2D.is_point_in_polygon(at,floor_poly)):continue
			var zone:=Edit.item_zone(plan,item,at,geometry)
			if (yard and zone in ["yard","site"]) or (not yard and zone=="house"):
				var fixture:={"type":item,"point":Plan.dict_point(at)}
				if Furniture.known(item) and at.y>bounds.get_center().y:fixture.turnAround=true
				if anchors.is_empty() or attempt<preferred.size():return fixture
				for anchor:Vector2 in anchors:
					var distance:=anchor.distance_squared_to(at)
					if distance<best_distance:
						best=fixture
						best_distance=distance
				valid+=1
				if valid>=12:return best
	return best

static func yard_fence(plan:Dictionary)->Dictionary:
	Aside.breathe()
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

static func invest_courtyard_wall(city:Dictionary,b:Dictionary,age:int)->bool:
	Aside.breathe()
	if age<1 or b.type!="house" or b.get("tenure","")!="private" or int(b.get("housingUnitsV1",1))>1:return false
	var plan:Dictionary=b.get("houseDesignV354",{})
	if plan.get("yardEnclosureV1","")!="open" or not plan.get("fences",[]).is_empty():return false
	var wallet:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily","")),{})
	var stock:Dictionary=city.economy.realms[city.team].resources
	var quote:Dictionary={"cost":{},"fee":0.,"label":""}
	if not Budget.add_courtyard_wall(quote,stock,wallet,plan) or float(wallet.get("gold",0))<float(quote.fee):return false
	var next:=plan.duplicate(true)
	if not preload("res://scripts/household_courtyards.gd").enclose(next):return false
	Economy.spend_resources(stock,quote.cost)
	wallet.gold-=float(quote.fee)
	stock.gold=float(stock.get("gold",0))+float(quote.fee)
	next.yardEnclosureV1="walled"
	b.houseDesignV354=next
	b.ownerInvestments=int(b.get("ownerInvestments",0))+1
	refresh_fittings(b,age)
	city.erase("wellbeingHouseholds")
	return true

static func invest(city:Dictionary,b:Dictionary,age:int)->String:
	Aside.breathe()
	if invest_courtyard_wall(city,b,age):return ""
	var wallet:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily",-1)),{})
	var stock:Dictionary=city.economy.realms[city.team].resources
	var item:=next_item(b,age,stock)
	if b.get("ownerAuto",true) and b.get("houseDesignV354",{}).has("lotOrigin") and (item.is_empty() or Fittings.has_any(Fittings.inventory(b.houseDesignV354),Fittings.SLEEP)):
		var finish:=Budget.finish_court(city,b,age)
		if finish=="valmis":
			refresh_fittings(b,age)
			return ""
		if item.is_empty() and not finish.is_empty():return finish
	if item.is_empty():return "Suitable furnishings are in place."
	if float(wallet.get("gold",0))<4.:return "The family is saving money and materials."
	var plan:=actual_plan(b,age)
	var next:Dictionary={}
	if item=="fence":next=yard_fence(plan)
	else:
		var fixture:=free_place(plan,item)
		if not fixture.is_empty():
			next=plan.duplicate(true);next.items.append(fixture)
		elif plan.get("upper") is Dictionary and not plan.upper.get("rooms",[]).is_empty():
			var upstairs:Dictionary=plan.upper.duplicate()
			upstairs.id=plan.id
			upstairs.items=upstairs.get("items",[])
			fixture=free_place(upstairs,item)
			if not fixture.is_empty():
				next=plan.duplicate(true)
				if not next.upper.has("items"):next.upper.items=[]
				next.upper.items.append(fixture)
	if next.is_empty():
		if not b.has("unfittedItems"):b.unfittedItems=[]
		if item not in b.unfittedItems:b.unfittedItems.append(item)
		return "Free space is short. Change the house plan."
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
	if float(wallet.get("gold",0))<fee:return "The family is saving money for furnishings."
	if not Economy.can_afford(stock,cost):return "The town store is short of furnishing materials."
	Economy.spend_resources(stock,cost)
	wallet.gold-=fee
	stock.gold=float(stock.get("gold",0))+fee
	b.houseDesignV354=next
	b.ownerInvestments=int(b.get("ownerInvestments",0))+1
	refresh_fittings(b,age)
	city.erase("wellbeingHouseholds")
	return ""

static func apply_civic_enclosure(city:Dictionary,zones:Array)->void:
	# A blueprint, an unfinished panel, or an enclosure elsewhere never counts.
	city.civicWallClosedV2=false
	for hall:Dictionary in city.economy.buildings:
		if hall.type=="hall" and hall.get("ready",false) and not hall.get("virtual",false) and not hall.get("disabled",false) and float(hall.get("hp",0))>0.0:
			city.civicWallClosedV2=Security.contains(zones,Vector2(hall.x,hall.z))
			return

static func refresh_civic_enclosure(state:Dictionary,city:Dictionary,feature:Callable)->void:
	var zones:=Security.protected_zones(city,{},feature,Vector2i(int(state.get("terrainRevision",0)),int(state.get("crossingRevision",0))))
	apply_civic_enclosure(city,zones)

static func tick(state:Dictionary,city:Dictionary,wall_cache:Dictionary={},feature:=Callable())->void:
	Aside.breathe()
	var now:=float(state.time)
	if now<float(city.get("nextPropertyReview",0.)):return
	var first:=not city.has("nextPropertyReview")
	city.nextPropertyReview=now+60.
	var life:=Residents.prepare(city,now,int(state.ages[city.team]))
	var zones:=Security.protected_zones(city,wall_cache,feature,Vector2i(int(state.get("terrainRevision",0)),int(state.get("crossingRevision",0))))
	apply_civic_enclosure(city,zones)
	var protected_homes:Dictionary={}
	var adults:Dictionary={}
	var representatives:Dictionary={}
	var residents_at:Dictionary={}
	var families_at:Dictionary={}
	var workers_at:Dictionary={}
	if not city.has("familyAccounts"):city.familyAccounts={}
	var stock:Dictionary=city.economy.realms[city.team].resources
	Households.succession(city,life.people,state.get("shipments",[]))
	var work_sites:=Households.workplaces(city)
	var knowledge:Array=state.research[city.team].get("known",[]) if int(city.team)<state.get("research",[]).size() else []
	var mentors:=Households.teachers(life.people,work_sites,knowledge)
	var payroll:={}
	for person:Dictionary in life.people:
		if Residents.Families.child(person,now):continue
		var family:=str(int(person.get("familyId",person.id)))
		if not adults.has(family):adults[family]=str(person.get("givenName","Resident"));representatives[family]=int(person.id)
		if not city.familyAccounts.has(family):city.familyAccounts[family]={"gold":0.}
		if not city.familyAccounts[family].has("preferredMaterial"):
			city.familyAccounts[family].preferredMaterial=posmod(hash([int(city.get("id",0)),family]),4)
		if person.get("home",[]).size()==2:
			var home:=Vector2i(person.home[0],person.home[1])
			residents_at[home]=family
			if not families_at.has(home):families_at[home]={}
			families_at[home][family]=true
		var job:=Residents.job_for(person,life)
		if job.size()>=2:workers_at[Vector2i(job[0],job[1])]=family
		Households.work(person,city,job,work_sites,first,mentors,payroll)
	Households.pay_workers(city,payroll)
	var families:=adults.keys()
	var age:=int(state.ages[city.team])
	var candidates:Array=[]
	var design_total:=0
	var design_count:=0
	for ctx:Dictionary in District.contexts(city):
		var offset:=Vector2i((int(ctx.c)-int(city.c))*225,(int(ctx.r)-int(city.r))*195)
		for b:Dictionary in ctx.economy.buildings:
			if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
			ensure_fittings(b,age)
			if int(b.designQuality)>0:
				design_total+=int(b.designQuality)
				design_count+=1
			if b.type in ["hall","house"] and not b.get("disabled",false) and Security.contains(zones,Vector2(b.x,b.z)+Vector2(offset)):
				var entry:=Nav.door(b)
				protected_homes[Vector2i(roundi(entry.x),roundi(entry.z))+offset]=4 if b.type=="hall" else -1
			if b.type in ["house","hall"]:
				var front:=Nav.door(b)
				var address:=Vector2i(roundi(front.x),roundi(front.z))+offset
				b.residentFamilies=families_at.get(address,{}).keys()
			if (b.type in COMMONS and not b.has("tenure")) or families.is_empty():continue
			var door:=Nav.door(b)
			var pos:=Vector2i(roundi(door.x),roundi(door.z))+offset
			if Housing.review_sale(city,b,families_at.get(pos,{}),b.type=="house" and Security.contains(zones,Vector2(b.x,b.z)+Vector2(offset))):
				ctx.propertyRevision=int(ctx.get("propertyRevision",0))+1
				b.nextInvestment=maxf(now+60.,float(b.get("nextInvestment",0.)))
				city.erase("wellbeingHouseholds")
			var owner:=str(b.get("ownerFamily",""))
			if b.get("tenure","")=="rented" and b.type=="house":
				if not residents_at.has(pos):
					b.erase("ownerFamily")
					continue
				if not families_at[pos].has(owner):owner=residents_at[pos]
				b.ownerFamily=owner
			if not adults.has(owner):
				# Only documented heirs may take over an empty private dwelling.
				if b.type=="house" and b.get("tenure","")=="private" and not owner.is_empty():continue
				var preferred:Dictionary=residents_at if b.type=="house" else workers_at
				owner=str(preferred.get(pos,families[posmod(hash(pos),families.size())]))
				b.ownerFamily=owner
			b.ownerName=adults[owner];b.ownerPerson=representatives[owner]
			if not first and b.has("tenure") and not b.get("disabled",false):
				var wallet: Dictionary=city.familyAccounts[owner]
				if b.type in ["inn","taberna"] and float(b.get("assigned",0))>0:
					var price:=.2*float(b.get("fixtureOutput",1.))
					for guest: String in adults:
						if guest==owner or float(city.familyAccounts[guest].gold)<price:continue
						city.familyAccounts[guest].gold-=price
						wallet.gold+=price
						break
				if b.type=="house" and int(b.get("housingUnitsV1",1))>1 and b.get("houseDesignV354",{}).get("upper") is Dictionary:
					collect_multi_dues(city,b,owner,families_at.get(pos,{}),stock)
				else:collect_dues(city,b,wallet,stock)
			if b.has("unclaimedHousingCost"):
				if b.type!="house" or b.get("tenure","")!="rented":Budget.pay(city,owner,b.unclaimedHousingCost,b)
				b.erase("unclaimedHousingCost")
			if not first and b.get("ownerAuto",true) and now>=float(b.get("nextInvestment",0)) and float(city.familyAccounts[owner].gold)>=7:
				candidates.append([ctx,b])
	Security.assess(city,life.people,protected_homes,adults,stock,not first and Economy.Society.stage(city)<3)
	Households.census(city,life.people,age)
	city.averageDesignQuality=float(design_total)/design_count if design_count>0 else 5.
	if candidates.is_empty():return
	# Rotate through funded properties, with at most two attempts per review.
	var start:=posmod(int(city.get("investmentCursor",0)),candidates.size())
	for i in mini(2,candidates.size()):
		var pair:Array=candidates[(start+i)%candidates.size()]
		var ctx:Dictionary=pair[0]
		var b:Dictionary=pair[1]
		city.investmentCursor=start+i+1
		b.nextInvestment=now+240.
		var upgraded:=false
		if b.type=="house" and b.get("tenure","")=="private" and Budget.savings(city.familyAccounts[str(b.ownerFamily)])>=38.:
			var renovation:=preload("res://scripts/building_operations.gd").upgrade_house(state,ctx,b,true)
			upgraded=renovation.has("upgrade")
		if upgraded or invest(city,b,age).is_empty():
			ctx.propertyRevision=int(ctx.get("propertyRevision",0))+1
			break

static func collect_dues(city:Dictionary,b:Dictionary,wallet:Dictionary,stock:Dictionary)->void:
	# Preserve a small working balance for food and family purchases.
	var available:=maxf(0.,float(wallet.gold)-1.1)
	var rent:=minf(available,.32) if b.tenure=="rented" else 0.
	var tax:=0. if Economy.Society.stage(city)==3 else minf(available-rent,.08)
	wallet.gold-=rent+tax
	stock.gold=float(stock.get("gold",0))+rent+tax
	city.propertyRent=float(city.get("propertyRent",0))+rent
	city.propertyTax=float(city.get("propertyTax",0))+tax

static func collect_private_tenant(city:Dictionary,tenant:Dictionary,owner:Dictionary,stock:Dictionary)->void:
	var available:=maxf(0.,float(tenant.gold)-1.1)
	var rent:=minf(available,.32)
	var tax:=0. if Economy.Society.stage(city)==3 else minf(available-rent,.08)
	tenant.gold-=rent+tax
	owner.gold=float(owner.get("gold",0))+rent
	stock.gold=float(stock.get("gold",0))+tax
	city.privateRentalIncome=float(city.get("privateRentalIncome",0))+rent
	city.propertyTax=float(city.get("propertyTax",0))+tax

static func collect_multi_dues(city:Dictionary,b:Dictionary,owner:String,residents:Dictionary,stock:Dictionary)->void:
	var accounts:Dictionary=city.get("familyAccounts",{})
	if b.tenure=="private" and accounts.has(owner):collect_dues(city,b,accounts[owner],stock)
	for occupant:String in residents:
		if not accounts.has(occupant):continue
		if b.tenure=="rented":collect_dues(city,b,accounts[occupant],stock)
		elif occupant!=owner and accounts.has(owner):collect_private_tenant(city,accounts[occupant],accounts[owner],stock)
