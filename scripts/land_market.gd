extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Economy = preload("res://scripts/economy_rules.gd")
const Budget = preload("res://scripts/house_family_budget.gd")
const Sites = preload("res://scripts/house_site_plans.gd")
const Parcels = preload("res://scripts/urban_building_parcels.gd")

static func eligible(kind: String) -> bool:
	var definition: Dictionary = Economy.DATA.data.buildings.get(kind, {})
	return definition.has("out") or kind in ["house","field","farm","lumber","hunter","quarry","claypit","mine","coppermine","tinmine","gem_mine","oilwell","merchant_house","market","inn","trade_yard","trading_post","taberna","tailor","tannery"]

const STARTER_KINDS:=["house","hunter","fisher","farm","lumber","quarry","claypit","mine","coppermine","tinmine"]

static func should_offer(kind:String,established:int,existing_kind:bool)->bool:
	return eligible(kind) and established>=7 and (existing_kind or kind not in STARTER_KINDS) and kind not in ["field","fisher","harbor"]

static func polygon(lot: Dictionary) -> PackedVector2Array:
	Aside.breathe()
	if lot.has("outline"):
		var drawn:=PackedVector2Array()
		for vertex:Dictionary in lot.outline:
			drawn.append(Vector2(lot.x,lot.z)+Vector2(vertex.x,vertex.y).rotated(-float(lot.angle)))
		return drawn
	var half := Vector2(lot.width, lot.depth) * 0.5
	var corners := PackedVector2Array([-half, Vector2(half.x,-half.y), half, Vector2(-half.x,half.y)])
	if lot.get("clipped", false):
		corners[2] = Vector2(half.x, half.y * .35)
		corners.insert(3, Vector2(half.x * .35, half.y))
	for i in corners.size():
		corners[i] = Vector2(lot.x,lot.z) + corners[i].rotated(-float(lot.angle))
	return corners

static func drawn_home_lot(vertices:PackedVector2Array)->Dictionary:
	Aside.breathe()
	if vertices.size()<3 or vertices.size()>32:return {}
	var points:=vertices.duplicate()
	for i in points.size():
		if not points[i].is_finite() or points[i].distance_to(points[(i+1)%points.size()])<.1:return {}
		for j in range(i+2,points.size()):
			if i==0 and j==points.size()-1:continue
			if Geometry2D.segment_intersects_segment(points[i],points[(i+1)%points.size()],points[j],points[(j+1)%points.size()])!=null:return {}
	if Geometry2D.triangulate_polygon(points).is_empty():return {}
	if Geometry2D.is_polygon_clockwise(points):points.reverse()
	var extent:=Sites.FreeLot.bounds(points)
	if extent.size.x>225. or extent.size.y>195.:return {}
	var centre:=extent.get_center()
	var fit:=-1.
	# A concave title may have its bounding-box centre outside the usable land.
	for z in range(ceili(extent.position.y),floori(extent.end.y)+1,2):
		for x in range(ceili(extent.position.x),floori(extent.end.x)+1,2):
			var probe:=Vector2(x,z)
			if not Geometry2D.is_point_in_polygon(probe,points):continue
			var room:=INF
			for i in points.size():room=minf(room,probe.distance_squared_to(Geometry2D.get_closest_point_to_segment(probe,points[i],points[(i+1)%points.size()])))
			if room>fit:centre=probe;fit=room
	if fit<=0.:return {}
	var outline:Array[Dictionary]=[]
	for vertex:Vector2 in points:
		var offset:=vertex-centre
		outline.append({"x":offset.x,"y":offset.y})
	return {"type":"house","x":centre.x,"z":centre.y,"angle":0.,"width":extent.size.x,"depth":extent.size.y,"outline":outline}

static func footprint(building: Dictionary, age: int) -> PackedVector2Array:
	Aside.breathe()
	if building.type in Parcels.Profile.WALLS and Parcels.Profile.uses_model(building):
		var face:=Parcels.Profile.depth(building)
		return preload("res://scripts/fortress_frontage.gd").rectangle(building,Parcels.Profile.span(building)*.5,-face,face)
	if building.has("retainedLot"):return Sites.saved_parcel(building)
	if building.type == "field":
		return Sites.FreeLot.field_outline(building)
	var boundary := Sites.saved_parcel(building)
	if boundary.size() >= 3:return boundary
	return Parcels.outline(building, age)

# A business lot is centred on the advertised parcel, not necessarily
# on the building. For every yard vertex v the possible anchor points
# lie in (title - v). Intersect these regions and use the smallest move.
# The normal survey still checks the whole polygon, terrain and access.
static func workyard_origin(lot:Dictionary,design:Dictionary,at:Vector2)->Vector2:
	Aside.breathe()
	if not design.has("historicalPlanV1") or lot.has("outline") or lot.has("streetAddress"):return at
	var yard:=Sites.saved_parcel({"x":0.,"z":0.,"buildingRotationV228":lot.angle,"houseDesignV354":design})
	if yard.size()<3:return at
	var title:=polygon(lot)
	var centered:=true
	for v in yard:
		if not Geometry2D.is_point_in_polygon(at+v,title):
			centered=false
			break
	if centered:return at
	# Rectangles and the corner-cut offers are convex. Hand-drawn and
	# street-aligned titles have their own frontage and fitting rules.
	var anchors:=title
	for v in yard:
		var shifted:=PackedVector2Array()
		for q in title:shifted.append(q-v)
		var overlap:=Geometry2D.intersect_polygons(anchors,shifted)
		if overlap.size()!=1 or overlap[0].size()<3:return at
		anchors=overlap[0]
	var closest:=anchors[0]
	var center:=Vector2.ZERO
	for i in anchors.size():
		var q:=Geometry2D.get_closest_point_to_segment(at,anchors[i],anchors[(i+1)%anchors.size()])
		if q.distance_squared_to(at)<closest.distance_squared_to(at):closest=q
		center+=anchors[i]
	return closest.move_toward(center/float(anchors.size()),.04)

# Clip the movable title before advertising it. A hand-drawn title is
# already a deliberate boundary and must never be silently changed.
static func fit_home_offer(lot:Dictionary,neighbors:Array,offers:Array,age:int,nav:LocalNavigation,ground:Callable)->Dictionary:
	Aside.breathe()
	if lot.type!="house" or lot.has("outline"):return lot
	var center:=Vector2(lot.x,lot.z)
	var initial:=polygon(lot)
	var box:=Sites.FreeLot.bounds(initial)
	var result:=initial
	var core:=Sites.FreeLot.rect_points(Rect2(center-Vector2.ONE*.2,Vector2.ONE*.4))
	var blockers:Array[PackedVector2Array]=[]
	const Fort=preload("res://scripts/fortress_frontage.gd")
	for b:Dictionary in neighbors:
		if b.get("virtual",false) or float(b.get("hp",0))<=0.:continue
		if Fort.has_passage(b):blockers.append(Fort.passage(b))
		blockers.append(footprint(b,age))
	for other:Dictionary in offers:blockers.append(polygon(other))
	for obstacle:PackedVector2Array in blockers:
		if obstacle.size()<3 or not box.intersects(Sites.FreeLot.bounds(obstacle)):continue
		# A narrow survey tolerance keeps shared edges clear after save/load.
		for grown in Geometry2D.offset_polygon(obstacle,.025,Geometry2D.JOIN_MITER):
			result=Sites.FreeLot.subtract(result,grown,core)
			if result.is_empty():return {}
	# Subtract contiguous strips of public road or impassable terrain, not
	# the coarse building mask. Neighbouring lots have exact edges above.
	var last:=ceili(box.end.x+.5)+1
	for z in range(floori(box.position.y-.5),ceili(box.end.y+.5)+1):
		var start:=last
		for x in range(floori(box.position.x-.5),last+1):
			var cell:=nav.index(x,z)
			if x<last and (cell<0 or nav.road_strength(cell)>=4. or not ground.call(x,z)):
				start=mini(start,x)
			elif start<last:
				var strip:=Rect2(start-.55,z-.55,x-start+.1,1.1)
				result=Sites.FreeLot.subtract(result,Sites.FreeLot.rect_points(strip),core)
				if result.is_empty():return {}
				start=last
	if result!=initial:result=Sites.FreeLot.soften(result,core)
	if result.size()<3 or Sites.FreeLot.area(result)<30. or not nav.preserves_tower_paths(result,neighbors):return {}
	# Shift the house anchor into the wider part when a neighbour or road
	# cuts close to the cursor. Keep the plot in its original world position.
	var inset:=Geometry2D.offset_polygon(result,-3.0,Geometry2D.JOIN_MITER)
	if inset.is_empty():return {}
	if not inset.any(func(piece):return Geometry2D.is_point_in_polygon(center,piece)):
		# Use the largest inscribed region, not a narrow tip of a concave lot.
		var pick:=drawn_home_lot(result)
		if pick.is_empty():return {}
		center=Vector2(pick.x,pick.z)
	var fitted:=lot.duplicate()
	fitted.x=center.x
	fitted.z=center.y
	fitted.outline=[]
	for vertex in result:
		var local:Vector2=(vertex-center).rotated(float(lot.angle))
		fitted.outline.append({"x":local.x,"y":local.y})
	return fitted

static func intersects_offers(city: Dictionary, boundary: PackedVector2Array, except: Dictionary = {}) -> bool:
	for lot: Dictionary in city.get("landOffers", []):
		if not is_same(lot, except) and not Geometry2D.intersect_polygons(boundary, polygon(lot)).is_empty():return true
	return false

# The exchange belongs to an existing household. Invest out of liquid
# savings after setting aside borrowed money and a working cart's float.
# This never creates an offer. The regular tenant still has to win and
# pay for a real, permitted lot, including when it lies in a district.
const TRADING_SITES:=["market","trading_post","merchant_house","trade_yard"]
const Prices=preload("res://scripts/market_prices.gd")

static func investment_funds(city:Dictionary)->float:
	var book:Dictionary=city.get("exchange",{})
	var wallet:Dictionary=city.get("familyAccounts",{}).get(str(book.get("family","")),{})
	var ledger:Dictionary=book.get("ledger",{})
	if wallet.is_empty() or city.get("tradeDisabled",false):return 0.
	if float(ledger.get("margin",0))<=float(ledger.get("wages",0)):return 0.
	var cash:=preload("res://scripts/town_society.gd").disposable(wallet)
	return maxf(0.,cash-float(book.get("debt",0))-12.)

static func investment_target(city:Dictionary,kind:String)->bool:
	if kind in ["house","field"] or not eligible(kind):return false
	if city.has("reviewEra") and int(Economy.Access.BUILD_AGE.data.age.get(kind,0))>int(city.reviewEra):return false
	if kind in TRADING_SITES or kind in ["inn","taberna"]:return true
	var spec:Dictionary=Economy.DATA.data.buildings.get(kind,{})
	var key:=str(spec.get("out",""))
	if key.is_empty() or key=="power":return false
	var export_order:Dictionary=city.get("exchange",{}).get("wanted",{}).get(key,{})
	var price:=unit_price(city,key)
	var inputs:=basket(city,spec.get("input",{}))+.1*float(spec.get("workers",1))
	var local_sale:=price*(1.-float(city.get("goodsTax",{}).get(key,.1)))
	if local_sale*float(spec.get("rate",1))<=inputs:return false
	return price>float(Prices.UNIT_VALUE.get(key,1.)) or float(city.get("marketInputs",{}).get(key,0))>float(city.economy.realms[city.team].resources.get(key,0)) or (float(export_order.get("qty",0))>=2. and float(export_order.get("price",0))>price)

# Called only after placement and payment, never when previewing a bid.
static func record_investment(city:Dictionary,building:Dictionary,family:String,fee:float)->void:
	var book:Dictionary=city.get("exchange",{})
	if family.is_empty() or family!=str(book.get("family","")) or fee<=0.:return
	if str(building.get("ownerFamily",""))!=family or building.get("tenure")!="private":return
	if building.type in ["house","field"] or not eligible(building.type):return
	if building.has("merchantInvestment"):return
	building.merchantInvestment=fee
	var ledger:Dictionary=book.ledger
	ledger.invested=float(ledger.get("invested",0))+fee
	ledger.businesses=int(ledger.get("businesses",0))+1

static func candidate(city: Dictionary, kind: String, fee: float) -> String:
	Aside.breathe()
	var titles := {}
	var merchant:=str(city.get("exchange",{}).get("family",""))
	var active:=false
	for ctx: Dictionary in [city] + city.get("districts", {}).values():
		for b: Dictionary in ctx.economy.buildings:
			if not merchant.is_empty() and b.type in TRADING_SITES and str(b.get("ownerFamily",""))==merchant and Economy.Access.open(b):active=true
			if b.type == kind and b.get("hp",0) > 0 and b.has("ownerFamily"):
				var owner := str(b.ownerFamily)
				titles[owner] = int(titles.get(owner,0)) + 1
	var residents := {}
	for person: Dictionary in city.get("residentLife",{}).get("people",[]):
		residents[str(int(person.get("familyId",person.id)))]=true
	var investing:=active and fee>0. and investment_funds(city)>=fee and investment_target(city,kind)
	var best := ""
	var best_score := -INF
	for family: String in city.get("familyAccounts", {}):
		if not residents.is_empty() and not residents.has(family):continue
		var cash := Budget.savings(city.familyAccounts[family])
		if cash < fee and (kind != "house" or titles.has(family)):continue
		var score := minf(cash,fee*2) - int(titles.get(family,0)) * (fee*3+1)
		if investing and family==merchant:score+=fee*1.1
		if score > best_score:
			best_score = score
			best = family
	return best

static func interest(city: Dictionary, kind: String) -> float:
	Aside.breathe()
	var realm: Dictionary = city.economy.realms[city.team]
	var definition: Dictionary = Economy.DATA.data.buildings[kind]
	var good := str(definition.get("out", "grain" if kind == "field" else ""))
	var competing := 0
	for ctx: Dictionary in [city] + city.get("districts", {}).values():
		for b: Dictionary in ctx.economy.buildings:
			if b.type == kind and b.get("hp",0)>0:competing += 1
	var demand := (float(realm.pop)+4.) / (4.+4.*competing)
	var rate := float(city.get("goodsTax",{}).get(good,.1))
	var supply := float(realm.resources.get(good,0))+available(city,good)
	var revenue := demand * (1.-rate) / (1.+supply/80.)
	revenue*=unit_price(city,good)
	var expenses := basket(city,definition.get("input",{})) / maxf(1.,float(definition.get("rate",1)))
	var margin := revenue - .12*expenses
	if kind not in ["house","field"] and investment_funds(city)>0. and investment_target(city,kind):
		margin+=.45/(1.+competing)
	var happiness := float(city.get("wellbeing",{}).get("happiness",50))
	var reputation := clampf(float(city.get("barterVolume",0))/100.+float(city.get("occupiedLots",0))*.08,0.,1.)
	return clampf(margin-.15,0.,2.) * (.25+happiness/100.) * (.7+reputation) * (1.+.025*(float(city.get("averageDesignQuality",5.))-5.))

static func deliver(city: Dictionary, family: String, good: String, amount: float) -> float:
	if family.is_empty() or not city.get("familyAccounts",{}).has(family):return amount
	var tax := amount * clampf(float(city.get("goodsTax",{}).get(good,.1)),0.,1.)
	var wallet: Dictionary = city.familyAccounts[family]
	if not wallet.has("goods"):wallet.goods = {}
	wallet.goods[good] = float(wallet.goods.get(good,0)) + amount-tax
	return tax

static func available(city: Dictionary, good: String) -> float:
	var total := 0.
	for wallet: Dictionary in city.get("familyAccounts",{}).values():
		total += float(wallet.get("goods",{}).get(good,0))
	return total

# Household piecework is a small bridge to specialist production. One
# paid household can supply at most one unit per market minute. Industrial
# workshops can still supply larger towns and generate exportable stock.
const HOME_CRAFTS:={"cloth":"flax","wool_cloth":"raw_wool","tanned_hide":"raw_hide"}

static func home_crafts(city:Dictionary,sites:Array,age:int)->String:
	Aside.breathe()
	if age<1 or not city.get("homeCraftOrders",int(city.team)>0):return ""
	if not sites.any(func(b):return b.type in ["market","trading_post"] and Economy.Access.open(b)):return ""
	var policy:=preload("res://scripts/trade_policy.gd")
	if policy.funds(city)<1.:return ""
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var accounts:Dictionary=city.get("familyAccounts",{})
	if accounts.is_empty():return ""
	var products:=HOME_CRAFTS.keys()
	var start:=int(city.get("nextHomeCraft",0))
	for step in products.size():
		var index:=posmod(start+step,products.size())
		var key:String=products[index]
		var raw:String=HOME_CRAFTS[key]
		if not Economy.Access.eligible(key,age) or float(stock.get(key,0))>1. or float(stock.get(raw,0))<4.:continue
		if key=="tanned_hide" and float(stock.get("wood",0))<13.:continue
		var households:=Economy.household_occupancy(sites,float(realm.pop))
		for offset in households.size():
			var slot:=posmod(int(city.get("nextCraftFamily",0))+offset,households.size())
			var home:Dictionary=households[slot]
			var family:=str(home.building.get("ownerFamily",""))
			if home.kind!="house" or family.is_empty() or not accounts.has(family):continue
			stock[raw]-=2.
			if key=="tanned_hide":stock.wood-=1.
			stock[key]=float(stock.get(key,0))+1.
			stock.gold-=1.
			accounts[family].gold=float(accounts[family].get("gold",0))+1.
			city.nextHomeCraft=(index+1)%products.size()
			city.nextCraftFamily=(slot+1)%households.size()
			return key
		return ""
	return ""

# When enabled, buy only uncommitted food and leave two meals per
# resident with each producer. Purchases move both real stock and gold.
static func replenish(city:Dictionary,buildings:Array)->float:
	if not city.get("localFoodOrders",int(city.team)>0):return 0.
	if not buildings.any(func(b):return b.type in ["market","trading_post"] and Economy.Access.open(b)):return 0.
	var realm:Dictionary=city.economy.realms[city.team]
	var target:=maxf(2.,float(city.get("pantryReserve",0)))*Economy.MEAL*float(realm.pop)
	return buy_meals(city,buildings,target)

# The city builder can purchase directly, just like a manual purchase
# before the first market opens. Even a large contract cannot empty the
# seller's own pantry or spend money committed to wages.
static func buy_meals(city:Dictionary,buildings:Array,target:float,wages:=0.)->float:
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var missing:=target-CityNeeds.food_total(stock)
	var free:=Economy.storage_limit(buildings,"bread")-Economy.food_storage_total(stock)
	return meal_contract(city,buildings,missing,wages,stock,free,2.)

# Goods pass directly from the seller to the receiving store or ration
# cart. Cereal sacks and ready meals use different nutritional values.
static func meal_contract(city:Dictionary,buildings:Array,missing:float,wages:float,receiver:Dictionary,free:float,keep_minutes:float)->float:
	Aside.breathe()
	if missing<=.00001:return 0.
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var budget:=minf(preload("res://scripts/trade_policy.gd").funds(city),float(stock.get("gold",0))-wages)
	if budget<=0. or free<=0.:return 0.
	var inhabitants:Dictionary={}
	for household:Dictionary in Economy.household_occupancy(buildings,float(realm.pop)):
		var key:=str(household.building.get("ownerFamily",""))
		inhabitants[key]=float(inhabitants.get(key,0))+household.occupants
	var family_sizes:={}
	for person:Dictionary in city.get("residentLife",{}).get("people",[]):
		var id:=str(int(person.get("familyId",-1)))
		family_sizes[id]=int(family_sizes.get(id,0))+1
	var supplied:=0.
	for id in city.get("familyAccounts",{}):
		if missing<=.00001 or budget<=.00001 or free<=.00001:break
		var wallet:Dictionary=city.familyAccounts[id]
		var goods:Dictionary=wallet.get("goods",{})
		var mouths:=maxf(float(family_sizes.get(str(id),1)),float(inhabitants.get(str(id),0)))
		var available:=CityNeeds.food_total(goods)-keep_minutes*Economy.MEAL*mouths
		for good:String in goods:
			if available<=0 or missing<=0 or free<=0:break
			if good not in Economy.Access.CEREALS and good not in Economy.Access.DATA.data.food_varieties:continue
			if float(goods[good])<=0.:continue
			var factor:=float(Economy.DATA.data.food_nutrition[good])
			var price:=unit_price(city,good)
			var qty:=minf(minf(available,missing)/factor,minf(free,minf(float(goods[good]),budget/price)))
			if qty<=.00001:continue
			budget-=qty*price
			wallet.gold+=qty*price
			stock.gold=maxf(0.,stock.gold-qty*price)
			receiver[good]=float(receiver.get(good,0))+qty
			goods[good]-=qty
			record_purchase(city,good,qty,price)
			supplied+=qty*factor
			missing-=qty*factor
			available-=qty*factor
			free-=qty
	return supplied

static func buy_for_planner(city:Dictionary,good:String,wanted:float)->float:
	var gold:=float(city.economy.realms[city.team].resources.get("gold",0))
	var budget:=minf(preload("res://scripts/trade_policy.gd").funds(city),gold-15.)
	if budget<=0:return 0.
	return buy(city,good,minf(wanted,budget/unit_price(city,good)))

static func buy(city: Dictionary, good: String, wanted: float) -> float:
	Aside.breathe()
	var stock: Dictionary = city.economy.realms[city.team].resources
	var price := unit_price(city,good)
	var remaining := minf(wanted, float(stock.get("gold",0))/price)
	var bought := 0.
	for wallet: Dictionary in city.get("familyAccounts",{}).values():
		var quantity := minf(remaining,float(wallet.get("goods",{}).get(good,0)))
		if remaining <= 0:break
		if quantity <= 0:continue
		wallet.goods[good] -= quantity
		wallet.gold += quantity*price
		stock.gold -= quantity*price
		stock[good] = float(stock.get(good,0))+quantity
		bought += quantity
		remaining -= quantity
	record_purchase(city,good,bought,price)
	return bought

# Only completed transfers enter the local ledger. One aggregate per good
# per minute avoids keeping individual purchase events in the save.
static func record_purchase(city:Dictionary,key:String,amount:float,price:float)->void:
	if amount<=0.:return
	if not city.has("marketTurnover"):city.marketTurnover={}
	if not city.marketTurnover.has(key):city.marketTurnover[key]={"quantity":0.,"gold":0.}
	var entry:Dictionary=city.marketTurnover[key]
	entry.quantity+=amount
	entry.gold+=amount*price

static func recent_purchases(city:Dictionary,key:String)->Dictionary:
	var totals:={"quantity":0.,"gold":0.}
	var periods:Array=city.get("marketHistory",[]).duplicate()
	periods.append(city.get("marketTurnover",{}))
	for period:Dictionary in periods:
		var row:Dictionary=period.get(key,{})
		totals.quantity+=float(row.get("quantity",0))
		totals.gold+=float(row.get("gold",0))
	return totals

# A small workshop needs fewer shell materials. Well-funded families can buy
# dressed boards or masonry from the local stock for the finished shell.
static func business_plan(base: Dictionary, stock: Dictionary, wallet: Dictionary, lot: Dictionary, fixed_size:=false) -> Dictionary:
	Aside.breathe()
	var funds:=Budget.savings(wallet)
	var compact := minf(lot.width,lot.depth)<16. or funds<Budget.price(base)*1.5
	var scale := .85 if compact and not fixed_size else 1.
	var cost := base.duplicate()
	for good in ["wood","plank","stone","clay"]:
		if cost.has(good):cost[good]=ceili(float(cost[good])*scale)
	var wall := "wood"
	if cost.has("stone") and funds>=Budget.price(cost)*1.5:wall="stone"
	if cost.has("wood") and funds>=Budget.price(cost)*1.5 and (wall=="wood" or posmod(hash([lot.get("x",0),lot.get("z",0)]),3)==0):
		var boards:=ceili(float(cost.wood)*.5)
		if stock.get("plank",0)>=boards+float(cost.get("plank",0)):
			cost.wood-=boards
			cost.plank=float(cost.get("plank",0))+boards
			wall="plank"
	return {"cost":cost,"scale":[scale,scale,scale],"wall":wall}

# Families choose a funded shell, then keep the period plan's furnishings and
# work areas. The same candidate is used for both surveying and construction.
static func historical_business(plan:Dictionary,kind:String,age:int,base:Dictionary,stock:Dictionary,wallet:Dictionary,lot:Dictionary)->Dictionary:
	Aside.breathe()
	# Keep work clearances and the equipment scale from the period plans.
	var fixed_size:=plan.has("proportionsV1") or (age in [1,2] and kind in ["bakery","pottery_kiln","tannery","taberna"])
	var options:=business_plan(base,stock,wallet,lot,fixed_size)
	if age not in [1,2]:return options
	var source:Dictionary=plan
	var family:=str(source.get("bronzeFamily",source.get("ironFamily","")))
	var built:Dictionary=source.duplicate(true)
	var cost:Dictionary=options.cost
	if not source.get("rooms",[]).is_empty() and family in ["craft","kiln","trade","store","wood","farm","mine","forge"] and not source.get("pier") is Dictionary:
		if options.wall=="stone" and kind not in ["tannery","taberna","bakery"]:
			built.wallStyle="aegeanStone" if age==1 else "romanTravertine"
		elif options.wall=="plank" and family in ["wood","farm","mine"]:
			built.wallStyle="plank" if age==1 else "wood"
		elif age==1 and float(cost.get("clay",0))>0.:
			built.wallStyle="aegeanPlaster"
	if not Economy.can_afford(stock,cost):
		options=business_plan(base,stock,{},lot,fixed_size)
		built=source.duplicate(true)
	options.design=built
	return options

static func family_workyard(plan:Dictionary,kind:String,lot:Dictionary,family:String)->Dictionary:
	Aside.breathe()
	if kind not in ["tannery","bakery","taberna","merchant_house","trading_post","saw","mason","smith","mill","cartwright","weaver","tailor","jeweler","pottery_kiln","bronze_foundry","smelter"] or plan.get("periodStyle",0) not in [1,2]:return {}
	if plan.get("rooms",[]).is_empty() or not plan.get("wallRuns",[]).is_empty() or plan.get("upper") is Dictionary or plan.get("pier") is Dictionary:return {}
	if plan.rooms.any(func(room):return room.get("type","") not in ["rect","round"]):return {}
	if plan.get("mirroredWorkyard",false):return {}
	var center:=preload("res://scripts/house_plan_collision.gd").origin(plan)
	# The parity of the address and household records a stable first
	# preference. An alternative is still available for an irregular plot.
	var mirrored:=preload("res://scripts/period_plan_recipe.gd").mirrored_workyard(plan,center.x)
	if posmod(hash([str(family),roundi(lot.x),roundi(lot.z)]),2)==0:return {"first":mirrored,"second":plan}
	return {"first":plan,"second":mirrored}

const ERA_INPUTS:=["plank","iron","steel","machines"]

# Only the rival treasury sets aside manufactured goods for an imminent
# era. The reserved share is local to this town. A household may still draw
# on its own stores and buy from neighbours without taking the public share.
static func workshop_stock(city:Dictionary,town:Dictionary,key:String)->float:
	var amount:=float(town.get(key,0.))
	if int(city.team)>0 and key in ERA_INPUTS:
		amount-=float(city.get("transitionReserve",{}).get(key,0.))
	return maxf(0.,amount)

# Use the operator's own stock first, buying only the missing inputs.
static func supply(city: Dictionary, building: Dictionary, inputs: Dictionary, commit: bool) -> bool:
	Aside.breathe()
	var town: Dictionary=city.economy.realms[city.team].resources
	if not building.has("tenure"):
		if int(city.team)>0 and city.has("transitionReserve"):
			for good:String in inputs:
				if good in ERA_INPUTS and workshop_stock(city,town,good)<float(inputs[good]):return false
		if not Economy.can_afford(town,inputs):return false
		if commit:Economy.spend_resources(town,inputs)
		return true
	var wallet: Dictionary=city.get("familyAccounts",{}).get(str(building.get("ownerFamily","")),{})
	if wallet.is_empty():return inputs.is_empty()
	var held: Dictionary=wallet.get("goods",{})
	var purchase := {}
	var own := {}
	for good: String in inputs:
		own[good]=minf(float(inputs[good]),float(held.get(good,0)))
		if inputs[good]>own[good]:purchase[good]=inputs[good]-own[good]
	# A mine or charcoal kiln can hold the whole town's supply. If the
	# public store is short, a privately operated workshop can buy the
	# missing industrial inputs directly. Never trade household meals or
	# use municipal credit to pay another household.
	var cash:=float(wallet.get("gold",0))
	var debt:=float(wallet.get("debt",0))
	var repayment:=minf(debt,maxf(0.,cash))
	var available_cash:=cash-repayment
	var orders:Array=[]
	for good:String in purchase.keys():
		if good not in ["ore","coal","iron","steel","plank","copper","tin","oil","rubber","machines"]:continue
		var in_store:=workshop_stock(city,town,good)
		var missing:=float(purchase[good])-in_store
		if missing<=0.:continue
		var price:=unit_price(city,good)
		if missing*price>available_cash:return false
		for seller:Dictionary in city.familyAccounts.values():
			if is_same(seller,wallet):continue
			var units:=minf(missing,float(seller.get("goods",{}).get(good,0)))
			if units<=0.:continue
			orders.append({"seller":seller,"key":good,"units":units,"price":price})
			missing-=units
			available_cash-=units*price
			if missing<=0.:break
		if missing>0.:return false
		if in_store>0.:purchase[good]=in_store
		else:purchase.erase(good)
	if not Economy.can_afford(town,purchase):return false
	var fee:=basket(city,purchase)
	# A tenant that starts with an empty purse would otherwise never earn the
	# money for its first inputs, while the town warehouse holds them. The
	# town lends a limited amount of raw stock against later sales.
	var credit:=maxf(0.,fee-available_cash)
	if credit>0. and debt-repayment+credit>TENANT_CREDIT_LIMIT:return false
	if commit:
		settle_credit(town,wallet)
		for order:Dictionary in orders:
			order.seller.goods[order.key]-=order.units
			order.seller.gold=float(order.seller.get("gold",0))+order.price*order.units
			record_purchase(city,order.key,order.units,order.price)
		for good: String in own:
			if own[good]>0:held[good]-=own[good]
		Economy.spend_resources(town,purchase)
		wallet.gold=maxf(0.,available_cash-(fee-credit))
		if credit>0.:wallet.debt=debt-repayment+credit
		town.gold=float(town.get("gold",0))+fee-credit
	return true

const TENANT_CREDIT_LIMIT:=30.

# Pays back stock the town lent to a tenant as soon as the tenant has gold.
static func settle_credit(town:Dictionary,wallet:Dictionary)->float:
	Aside.breathe()
	var debt:=float(wallet.get("debt",0))
	if debt<=0.:return 0.
	var paid:=minf(debt,maxf(0.,float(wallet.get("gold",0))))
	if paid<=0.:return 0.
	wallet.gold=float(wallet.gold)-paid
	wallet.debt=debt-paid
	if float(wallet.debt)<=.0001:wallet.erase("debt")
	town.gold=float(town.get("gold",0))+paid
	return paid

# Quotes are fixed for a market minute so the offer and its purchase agree.
static func unit_price(city:Dictionary,good:String)->float:
	return float(city.get("localQuotes",{}).get(good,Budget.price({good:1.})))

static func basket(city:Dictionary,goods:Dictionary)->float:
	var total:=0.
	for key:String in goods:total+=unit_price(city,key)*float(goods[key])
	return total

static func review_prices(city:Dictionary,sites:Array,rail_orders:Dictionary={})->void:
	Aside.breathe()
	var realm:Dictionary=city.economy.realms[city.team]
	var stock:Dictionary=realm.resources
	var held:Dictionary=stock.duplicate()
	var demand:={"wood":20.,"stone":15.,"bread":maxf(5.,float(realm.pop)*.9)}
	for wallet:Dictionary in city.get("familyAccounts",{}).values():
		for good:String in wallet.get("goods",{}):
			held[good]=float(held.get(good,0))+float(wallet.goods[good])
	for b:Dictionary in sites:
		if not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
		var recipe:Dictionary=Economy.DATA.data.buildings.get(b.type,{}).get("input",{})
		for key:String in recipe:demand[key]=float(demand.get(key,0))+float(recipe[key])*3.
	if not city.has("marketHistory"):city.marketHistory=[]
	city.marketHistory.push_front(city.get("marketTurnover",{}))
	if city.marketHistory.size()>4:city.marketHistory.pop_back()
	city.marketTurnover={}
	var turnover:={}
	for period:Dictionary in city.marketHistory:
		for key:String in period:turnover[key]=float(turnover.get(key,0))+float(period[key].quantity)
	# Count open orders and recent purchases even when the last unit
	# has left the seller's cupboard and the stock key is absent.
	# Do not count the same material twice when an import order is
	# already intended to build up a reserve or fulfil a contract.
	for request:Dictionary in [city.get("marketInputs",{}),city.get("transitionReserve",{}),city.get("importRequests",{}),city.get("aiImportRequestsV128",{}),rail_orders]:
		for key:String in request:demand[key]=maxf(float(demand.get(key,0)),float(request[key]))
	for contract:Dictionary in city.get("supplyAgreements",{}).values():
		demand[contract.key]=maxf(float(demand.get(contract.key,0)),float(contract.target))
	for requests:Dictionary in [demand,turnover]:
		for key:String in requests:
			if not held.has(key):held[key]=0.
	var quotes:={}
	var changes:={}
	var prior:Dictionary=city.get("localQuotes",{})
	var previous_streak:Dictionary=city.get("marketStreak",{})
	city.marketStreak={}
	for key:String in held:
		if key=="gold":continue
		var wanted:=float(demand.get(key,0))
		if key in Economy.DATA.data.food_keys:wanted=maxf(wanted,float(realm.pop)*.6)
		# Purchases indicate demand, but moving goods between two local
		# accounts cannot by itself create a runaway price spiral.
		wanted+=minf(float(turnover.get(key,0))*.5,maxf(2.,wanted*.4))
		demand[key]=wanted
		var streak:=Prices.streak(int(previous_streak.get(key,0)),float(held[key]),wanted)
		if streak!=0:city.marketStreak[key]=streak
		var quote:=Prices.quote(key,held[key],wanted,city)
		if prior.has(key):
			var before:=float(prior[key])
			quote=snappedf(lerpf(before,quote,.8),.01)
			if not is_equal_approx(quote,before):changes[key]=snappedf(quote-before,.01)
		quotes[key]=quote
	city.localQuoteChange=changes
	city.localQuotes=quotes
	city.pausedShops=0
	for b:Dictionary in sites:
		if not b.has("tenure") or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
		var definition:Dictionary=Economy.DATA.data.buildings.get(b.type,{})
		if definition.get("input",{}).is_empty() or not definition.has("out"):continue
		var key:=str(definition.out)
		var tax:=clampf(float(city.get("goodsTax",{}).get(key,.1)),0.,1.)
		var revenue:=unit_price(city,key)*float(definition.rate)*(1.-tax)
		var margin:=revenue-basket(city,definition.input)-.1*float(definition.get("workers",1))
		b.expectedMargin=margin
		# Essential production and explicit player staffing orders take precedence.
		var spare:bool=float(held.get(key,0))>maxf(4.,float(demand.get(key,0)))
		if margin<0. and spare and not b.has("workerLimit") and key not in Economy.DATA.data.food_keys:
			b.lossReviews=mini(3,int(b.get("lossReviews",0))+1)
		else:b.lossReviews=0
		b.shopClosed=b.lossReviews>=3
		if b.shopClosed:city.pausedShops+=1
