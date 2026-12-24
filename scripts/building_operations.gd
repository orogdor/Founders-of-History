class_name BuildingOperations
extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Nav=preload("res://scripts/local_navigation.gd")
const Farming=preload("res://scripts/farming.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Fortifications=preload("res://scripts/fortifications.gd")
const Housing=preload("res://scripts/housing_rules.gd")
const FamilyBudget=preload("res://scripts/house_family_budget.gd")
const WALLS:=["palisade","stonewall","reinforced_wall"]
const GATES:=["woodgate","gatehouse"]

static func valid(state: Dictionary,city: Dictionary,building: Dictionary) -> bool:
	if int(city.get("team",-1))!=0 or state.get("battle")!=null or building.is_empty() or building.get("virtual",false) or float(building.get("hp",0))<=0:return false
	for item in city.economy.buildings:
		if is_same(item,building):return true
	return false

const UrbanParcels=preload("res://scripts/urban_building_parcels.gd")

static func overlaps(a: Dictionary,ar: Variant,b: Dictionary,br: Variant) -> bool:
	return ar!=null and br!=null and absf(float(a.x)-float(b.x))<float(ar.rx)+float(br.rx)-0.15 and absf(float(a.z)-float(b.z))<float(ar.rz)+float(br.rz)-0.15

static func rotate(state: Dictionary,city: Dictionary,building: Dictionary,passable: Callable) -> Dictionary:
	Aside.breathe()
	if not valid(state,city,building):return {"error":"Choose a building in your own town."}
	if building.has("retainedLot"):return {"error":"The structure is tied to the boundaries of a family's plot."}
	if building.type in ["bridge","dock","fisher","harbor","quay","breakwater","harborcrane","lighthouse"] or building.has("landEntry") or building.has("accessEntry"):return {"error":"This structure's position depends on the terrain or the shape of the field."}
	if building.get("wallUpgradeV184")!=null:return {"error":"Wait for the wall upgrade to finish."}
	if state.has("units") and not Fortifications.guards(state,city,building).is_empty():return {"error":"First call back the soldiers on the wall."}
	var candidate:=building.duplicate(true);var old: Variant=Nav.clearance(building)
	if building.type=="field":
		var dimensions:=Farming.field_size(building)
		candidate.width=dimensions.width if building.get("freeRotationV243",false) else dimensions.depth
		candidate.depth=dimensions.depth if building.get("freeRotationV243",false) else dimensions.width
		candidate.buildingRotationV228=fposmod(float(building.get("buildingRotationV228",0))+PI/2,TAU)
		var context:=city.duplicate();var economy: Dictionary=city.economy.duplicate();var others: Array=[]
		for other in city.economy.buildings:
			if not is_same(other,building):others.append(other)
		economy.buildings=others;context.economy=economy
		var error:=Farming.validate(context,candidate,passable)
		if not error.is_empty():return {"error":error}
		building.merge(candidate,true);city.world.revision=int(city.world.get("revision",0))+1;return {"ok":true}
	if building.type in WALLS or building.type in GATES:
		candidate.wallAngleV175=float(building.get("wallAngleV175",PI/2 if building.get("wallAxis",false) else 0))+PI/2
		if building.has("buildingRotationV228"):candidate.buildingRotationV228=fposmod(float(building.buildingRotationV228)+PI/2,TAU)
		candidate.wallAxis=0 if building.get("wallAxis",false) else 1
		if building.type in WALLS:
			candidate.navWidth=0;candidate.navDepth=0
			var wall:=Nav.wall_footprint(candidate,0.6);candidate.navWidth=wall.rx;candidate.navDepth=wall.rz
	else:candidate.buildingRotationV228=fposmod(float(building.get("buildingRotationV228",0))+PI/2,TAU)
	if UrbanParcels.solid(building) and not UrbanParcels.change_clear(building,candidate,city.economy.buildings,UrbanParcels.View.Period.campaign_age(state,int(city.team))):
		return {"error":"The rotated building's roof or wall would reach the neighbouring building."}
	var next: Variant=Nav.clearance(candidate)
	if next!=null:
		for other in city.economy.buildings:
			if is_same(other,building) or other.get("virtual",false) or float(other.get("hp",0))<=0:continue
			var footprint: Variant=Nav.clearance(other)
			if overlaps(candidate,next,other,footprint) and not overlaps(building,old,other,footprint):return {"error":"There is not enough room for the rotated building."}
		for x in [-float(next.rx),float(next.rx)]:
			for z in [-float(next.rz),float(next.rz)]:
				if not passable.call(float(building.x)+x,float(building.z)+z):return {"error":"The rotated building would reach unsuitable ground."}
	building.merge(candidate,true);city.world.revision=int(city.world.get("revision",0))+1
	return {"ok":true}

static func remap_index(value: Variant,removed: int,hall: int) -> Variant:
	if not value is int and not value is float:return value
	var index:=int(value)
	return maxi(0,hall) if index==removed else index-1 if index>removed else index

static func household_extension(plan:Dictionary,age:=0)->Dictionary:
	Aside.breathe()
	if plan.get("plotRoof",false) and Housing.upper_storey_allowed(age) and not plan.has("upper"):
		var storey:=preload("res://scripts/plot_house.gd").upper_floor(plan)
		if not storey.is_empty():
			var expanded:=plan.duplicate(true)
			expanded.upper=storey
			var area:=float(plan.get("floorArea",32.))
			return {"design":expanded,"materials":{"wood":ceili(area*.22),"clay":ceili(area*.10)},"label":TranslationServer.translate("Upper-floor bedroom")}
	var props:=preload("res://scripts/city_properties.gd")
	var bed:=props.free_place(plan,"bed")
	if not bed.is_empty():
		var furnished:=plan.duplicate(true);furnished.items.append(bed)
		return {"design":furnished,"materials":{"wood":3},"label":"Extra sleeping place"}
	var geometry:=preload("res://scripts/house_plan_geometry.gd")
	var lot:=preload("res://scripts/house_free_lot.gd")
	var yard:=PackedVector2Array()
	for p:Dictionary in plan.yard:yard.append(geometry.point(p))
	for room:Dictionary in plan.rooms:
		if room.get("type")!="rect" or not room.has("a"):continue
		var box:=lot.bounds(geometry.room_polygon(room))
		for side:Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
			var span:=Vector2(108,124)
			var join:=box.get_center()+box.size*.5*side
			var middle:=join+side*span*.5
			var footprint:=lot.rect_points(Rect2(middle-span*.5,span))
			if not Geometry2D.clip_polygons(lot.rect_points(Rect2(middle-span*.5,span).grow(12.)),yard).is_empty():continue
			if plan.rooms.any(func(other):return not Geometry2D.intersect_polygons(footprint,geometry.room_polygon(other)).is_empty()):continue
			if plan.items.any(func(item):return Geometry2D.is_point_in_polygon(geometry.point(item.point),footprint)):continue
			var design:=plan.duplicate(true)
			design.rooms.append({"type":"rect","a":geometry.dict_point(footprint[0]),"b":geometry.dict_point(footprint[2])})
			var tangent:=side.orthogonal()
			var half_width:=span.dot(tangent.abs())*.5
			design.inner.append({"a":geometry.dict_point(join-tangent*half_width),"b":geometry.dict_point(join+tangent*half_width)})
			design.openings.append({"type":"door","group":"inner","style":"plank","point":geometry.dict_point(join)})
			design.items.append({"type":"bed","point":geometry.dict_point(middle)})
			return {"design":design,"materials":{"wood":6,"clay":4},"label":"New bedchamber"}
	return upper_household_extension(plan,yard,age)

static func upper_household_extension(plan:Dictionary,yard:PackedVector2Array,age:int)->Dictionary:
	Aside.breathe()
	if not Housing.upper_storey_allowed(age) or plan.has("upper") or yard.size()<3:return {}
	var geometry:=preload("res://scripts/house_plan_geometry.gd")
	var lot:=preload("res://scripts/house_free_lot.gd")
	var ground_door:=lot.align_front(plan)
	for room:Dictionary in plan.rooms:
		if room.type!="rect":continue
		var box:=lot.bounds(geometry.room_polygon(room))
		if minf(box.size.x,box.size.y)<89.:continue
		for side:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
			var end:=box.get_center()+box.size*.5*side
			var start:=end+side*128.
			var stairs:=lot.rect_points(Rect2(start,Vector2.ZERO).expand(end).grow(23.))
			if not Geometry2D.clip_polygons(stairs,yard).is_empty():continue
			if Geometry2D.is_point_in_polygon(ground_door,stairs):continue
			if plan.rooms.any(func(other):return not is_same(room,other) and not Geometry2D.intersect_polygons(stairs,geometry.room_polygon(other)).is_empty()):continue
			if plan.items.any(func(item):return Geometry2D.is_point_in_polygon(geometry.point(item.point),stairs)):continue
			var upper_room:Dictionary={"type":"rect","a":geometry.dict_point(box.position),"b":geometry.dict_point(box.end)}
			var upper:Dictionary={"rooms":[upper_room],"inner":[],"openings":[{"type":"door","group":"outer","style":"plank","point":geometry.dict_point(end)}],
				"stairs":{"start":geometry.dict_point(start),"end":geometry.dict_point(end)},"items":[{"type":"bed","point":geometry.dict_point(box.get_center())}],
				"wallStyle":"plank","wallScale":90.,"roofForm":plan.get("roofForm","gable"),"roofMat":plan.get("roofMat","reed"),"roofHeight":plan.get("roofHeight",75.),"build":"wall","base":"none","porch":"none"}
			var design:=plan.duplicate(true);design.upper=upper
			var survey:=upper.duplicate()
			survey.roofMat={"romanTile":"tile","norseShingle":"shingle"}.get(upper.roofMat,upper.roofMat)
			var materials:=preload("res://scripts/house_plan_survey.gd").estimate(survey)
			# Charge for the stair as well as the new room, not for the existing lower floor.
			materials.wood=maxi(1,int(materials.get("wood",0)))+3+int(materials.get("reed",0))
			materials.erase("reed")
			return {"design":design,"materials":materials,"label":TranslationServer.translate("Upper-floor bedroom")}
	return {}

static func house_upgrade_preview(state: Dictionary,city: Dictionary,building: Dictionary,allow_ai:=false) -> Dictionary:
	Aside.breathe()
	var eligible:bool=valid(state,city,building)
	if allow_ai:eligible=not building.is_empty() and not building.get("virtual",false) and float(building.get("hp",0))>0 and building in city.economy.buildings
	if not eligible or building.type!="house" or not building.get("ready",false) or int(building.get("houseUpgradeLevelV218",0))>=1:
		return {"error":"This home cannot be upgraded any further."}
	var parent:=FamilyBudget.parent_of(state,city)
	var private:bool=building.get("tenure","")=="private"
	if private and not Housing.extensions_allowed(parent):
		return {"error":TranslationServer.translate("Private home extensions are paused in this town.")}
	var wallet:Dictionary=parent.get("familyAccounts",{}).get(str(building.get("ownerFamily","")),{}) if private else {}
	if building.get("houseDesignV354",{}).has("lotOrigin"):
		var design:Dictionary=building.houseDesignV354
		var extension:=household_extension(design,int(state.ages[city.team]))
		if extension.is_empty():return {"error":"No extra sleeping place or chamber fits on the plot."}
		var stock:Dictionary=city.economy.realms[city.team].resources
		var materials:Dictionary=extension.materials.duplicate()
		if materials.has("clay") and (stock.get("clay",0)<materials.clay or design.get("wallStyle","") in ["stone","romanTravertine","aegeanStone"]):
			materials.stone=materials.clay;materials.erase("clay")
		if materials.has("wood") and stock.get("wood",0)<materials.wood and stock.get("plank",0)>=materials.wood:
			materials.plank=materials.wood;materials.erase("wood")
		var quote:=FamilyBudget.quote(int(state.ages[city.team]),int(design.siteShape),stock,wallet,materials)
		if private and FamilyBudget.savings(wallet)<quote.fee:return {"error":TranslationServer.translate("The family cannot yet afford this extension.")}
		if not str(quote.finish).is_empty() and not design.has("luxuryInlay"):FamilyBudget.apply_finish(extension.design,quote)
		var shared:=int(building.get("housingUnitsV1",1))>1 and design.get("upper") is Dictionary
		return {"cost":quote.cost,"fee":quote.fee if private else 0.,"design":extension.design,"label":extension.label,"capacityMultiplier":1.25 if shared else 1.5,"capacityGain":1 if shared else 2,"level":1}
	if city.has("districtOf"):
		return {"error":"The home must be on the main hall's tile."}
	if int(state.ages[city.team])<4:
		var plan: Variant=city.get("stoneDefensePlanV166")
		if not plan is Dictionary:plan=city.get("defensePlanV139",{})
		var outline: Array=plan.get("outlineV176",[]) if plan is Dictionary else []
		var inside:=false
		if outline.size()>=3:
			var j:=outline.size()-1
			for i in outline.size():
				var a: Dictionary=outline[i];var b: Dictionary=outline[j]
				if (float(a.z)>float(building.z))!=(float(b.z)>float(building.z)) and float(building.x)<(float(b.x)-float(a.x))*(float(building.z)-float(a.z))/(float(b.z)-float(a.z))+float(a.x):inside=not inside
				j=i
		if not inside:return {"error":"Before the Renaissance only homes inside the old town wall can be upgraded."}
	var cost: Dictionary={}
	for key in Economy.DATA.data.buildings.house.cost:
		var amount:=float(Economy.DATA.data.buildings.house.cost[key])
		if amount>0:cost[key]=ceili(amount*0.5)
	var fee:=FamilyBudget.price(cost) if private else 0.
	if private and FamilyBudget.savings(wallet)<fee:return {"error":TranslationServer.translate("The family cannot yet afford this extension.")}
	return {"cost":cost,"fee":fee,"capacityMultiplier":1.5,"capacityGain":2,"level":1}

static func upgrade_house(state: Dictionary,city: Dictionary,building: Dictionary,allow_ai:=false) -> Dictionary:
	Aside.breathe()
	var plan:=house_upgrade_preview(state,city,building,allow_ai)
	if plan.has("error"):return plan
	var expanded:=building.duplicate();expanded.houseUpgradeLevelV218=1
	if plan.has("design"):expanded.houseDesignV354=plan.design;expanded.shellScale=[1.,1.,1.]
	var age:=UrbanParcels.View.Period.campaign_age(state,int(city.team))
	var plot_error:=house_boundary_error(building,expanded,age)
	if not plot_error.is_empty():return {"error":plot_error}
	if not UrbanParcels.change_clear(building,expanded,city.economy.buildings,age):
		return {"error":"A wider roof does not fit between the neighbouring buildings."}
	var stock: Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,plan.cost):return {"error":"Not enough materials to upgrade the home."}
	Economy.spend_resources(stock,plan.cost);building.houseUpgradeLevelV218=1
	if plan.has("design"):
		building.houseDesignV354=plan.design;building.shellScale=expanded.shellScale
		preload("res://scripts/city_properties.gd").refresh_fittings(building,int(state.ages[city.team]))
	if float(plan.get("fee",0.))>0.:
		FamilyBudget.pay(FamilyBudget.parent_of(state,city),str(building.get("ownerFamily","")),plan.fee,building)
	return {"upgrade":true,"cost":plan.cost,"capacityMultiplier":plan.get("capacityMultiplier",1.5),"capacityGain":plan.get("capacityGain",2)}

static func house_boundary_error(before:Dictionary,after:Dictionary,age:int)->String:
	var Sites:=preload("res://scripts/house_site_plans.gd")
	var boundary:=Sites.saved_parcel(before)
	if boundary.size()<3:return ""
	var old_outside:=0.
	var new_outside:=0.
	for piece:PackedVector2Array in Geometry2D.clip_polygons(UrbanParcels.outline(before,age),boundary):old_outside+=Sites.FreeLot.area(piece)
	for piece:PackedVector2Array in Geometry2D.clip_polygons(UrbanParcels.outline(after,age),boundary):new_outside+=Sites.FreeLot.area(piece)
	return TranslationServer.translate("The extension would cross the plot boundary.") if new_outside>old_outside+.03 else ""

static func home_redesign_error(state:Dictionary,city:Dictionary,building:Dictionary,before:Dictionary,after:Dictionary)->String:
	Aside.breathe()
	if building.type!="house":return ""
	var age:=UrbanParcels.View.Period.campaign_age(state,int(city.team))
	if not before.has("upper") and after.has("upper") and not Housing.upper_storey_allowed(age):
		return TranslationServer.translate("This era does not yet support an upper floor.")
	var storey_error:=preload("res://scripts/storey_materials.gd").editor_error(after)
	if not storey_error.is_empty():return storey_error
	if building.get("tenure","")=="private" and Housing.structural_change(before,after) and not Housing.extensions_allowed(FamilyBudget.parent_of(state,city)):
		return TranslationServer.translate("Private home extensions are paused in this town.")
	if before.has("lotOrigin"):
		for key:String in ["lotOrigin","lotGate","yard"]:
			if before.get(key)!=after.get(key):return TranslationServer.translate("Keep the existing plot boundary and gate.")
		var FreeLot:=preload("res://scripts/house_free_lot.gd")
		if not FreeLot.align_front(before).is_equal_approx(FreeLot.align_front(after)):
			return TranslationServer.translate("Keep the original entrance from the street.")
	if Housing.structural_change(before,after):
		var proposed:=building.duplicate();proposed.houseDesignV354=after
		var error:=house_boundary_error(building,proposed,age)
		if not error.is_empty():return error
		if not UrbanParcels.change_clear(building,proposed,city.economy.buildings,age):
			return TranslationServer.translate("The changed house would overlap a neighbouring building.")
	return ""

static func unused_construction_materials(building: Dictionary) -> Dictionary:
	Aside.breathe()
	if building.get("ready", false):
		return {}
	var total := float(building.get("materialsTotal", 0.0))
	var remaining := float(building.get("materialsRemaining", 0.0))
	if total <= 0.0 or remaining <= 0.0:
		return {}
	var cost: Dictionary = building.get("constructionReservation", {})
	if cost.is_empty():
		# Older ordinary construction deducted the catalogue cost up front. Custom
		# fortifications and meal costs cannot be reconstructed from their total.
		if building.type in Fortifications.WALL_TYPES or building.get("virtual", false):
			return {}
		cost = Economy.DATA.data.buildings.get(building.type, {}).get("cost", {})
		var known_total := 0.0
		for value in cost.values():known_total += float(value)
		if cost.has("bread") or not is_equal_approx(total, known_total):
			return {}
	var refund := {}
	var fraction := clampf(remaining / total, 0.0, 1.0)
	for key in cost:
		if float(cost[key]) > 0.0:refund[key] = float(cost[key]) * fraction
	return refund

static func remove(state: Dictionary,city: Dictionary,building: Dictionary,ai_replacement:=false,guards_stay:=false) -> Dictionary:
	Aside.breathe()
	var eligible:=valid(state,city,building)
	if ai_replacement:eligible=int(city.team)>0 and state.get("battle")==null and not building.get("virtual",false) and float(building.get("hp",0))>0 and building in city.economy.buildings
	if not eligible or building.type=="hall":return {"error":"The main hall cannot be deleted."}
	# guards_stay: an identical wall remains on this spot and keeps the garrison.
	if not guards_stay and state.has("units") and not Fortifications.guards(state,city,building).is_empty():return {"error":"First call back the soldiers on the wall."}
	if building.type=="bridge":return {"error":"Deleting a bridge is not supported at the moment."}
	var buildings: Array=city.economy.buildings;var removed: int=-1
	for i in buildings.size():
		if is_same(buildings[i],building):removed=i;break
	if removed<0:return {"error":"Choose a building in your own town."}
	var refund := unused_construction_materials(building)
	buildings.remove_at(removed)
	if not refund.is_empty():
		var stock: Dictionary = city.economy.realms[city.team].resources
		for key in refund:stock[key] = float(stock.get(key, 0.0)) + float(refund[key])
		if building.has("housingPurchase"):
			var budget:=preload("res://scripts/house_family_budget.gd")
			var wallet:Dictionary=budget.parent_of(state,city).get("familyAccounts",{}).get(str(building.get("ownerFamily","")),{})
			if not wallet.is_empty():
				var unused:=clampf(float(building.get("materialsRemaining",0.))/maxf(1.,float(building.get("materialsTotal",1.))),0.,1.)
				var value:=float(building.housingPurchase)*unused
				var debt:=minf(float(wallet.get("housingDebt",0)),value)
				wallet.housingDebt=float(wallet.get("housingDebt",0))-debt
				var refund_cash:=minf(value-debt,maxf(0.,float(stock.get("gold",0))))
				wallet.gold+=refund_cash;stock.gold-=refund_cash
				wallet.townCredit=float(wallet.get("townCredit",0))+value-debt-refund_cash
	var hall: int=-1
	for i in buildings.size():
		if buildings[i].type=="hall" and int(buildings[i].team)==int(city.team):hall=i;break
	for other in buildings:
		if other.get("parent")!=null:other.parent=remap_index(other.parent,removed,hall)
	for cargo in city.economy.get("cargo",[]):
		if cargo.get("parent")!=null:cargo.parent=remap_index(cargo.parent,removed,hall)
	var parent:Dictionary=city
	if city.has("districtOf"):
		for candidate in state.get("cities",[]):
			if int(candidate.get("id",-1))==int(city.districtOf):parent=candidate;break
	for agent in parent.get("builderAgents",[]):
		agent.job=null;agent.materialJob=null;agent.materialDepot=null
	# This port indexes workplace agents by building index; preserve their
	# identity when later buildings shift left in the array.
	var workers: Dictionary=city.world.get("workers",{});var remapped: Dictionary={}
	for key in workers:
		var value: Dictionary=workers[key];var text:=str(key);var prefix:="";var suffix:="";var part:=text
		if text.begins_with("job:"):prefix="job:";part=text.trim_prefix(prefix)
		elif text.begins_with("farm:"):
			var pieces:=text.split(":")
			if pieces.size()==3:prefix="farm:";part=pieces[1];suffix=":"+pieces[2]
		if part.is_valid_int():
			var old:=int(part)
			if old==removed:continue
			if old>removed:part=str(old-1)
			if value.has("building"):value.building=remap_index(value.building,removed,hall)
		remapped[prefix+part+suffix]=value
	city.world.workers=remapped
	city.world.revision=int(city.world.get("revision",0))+1
	return {"ok":true,"refund":refund}


## Health of the structure when whole. A wall that has stood in a siege carries its own.
static func full_health(building:Dictionary)->float:
	if building.has("damageMaxHp") or building.has("maxHp"):return maxf(1.,maxf(float(building.get("maxHp",0)),float(building.get("damageMaxHp",0))))
	return maxf(350.,float(building.get("hp",0)))

static func damage_share(building:Dictionary)->float:
	return clampf(1.-float(building.get("hp",0))/full_health(building),0.,1.)

## Repair of a damaged but standing fortification: the missing share of its materials and
## of its building time, at the same rate as a wall upgrade (three quarters).
static func wall_repair_plan(state:Dictionary,city:Dictionary,building:Dictionary)->Dictionary:
	Aside.breathe()
	var Fort:=preload("res://scripts/fortification_profile.gd")
	if building.is_empty() or building.get("type","") not in Fort.TYPES or not city.economy.buildings.has(building):return {"error":"Choose a wall section of your own town."}
	if not building.get("ready",false) or building.get("disabled",false) or building.get("virtual",false):return {"error":"The wall must be finished and usable."}
	if float(building.get("hp",0))<=0.:return {"error":"This section has fallen. Demolish it and build it again."}
	if building.get("wallUpgradeV184")!=null:return {"error":"Builders are already at work here."}
	var share:=damage_share(building)
	if share<=.005:return {"error":"This structure is not damaged."}
	var definition:Dictionary=Economy.DATA.data.buildings[building.type]
	var span:=maxf(1.,Fort.span(building)/7.) if building.type in WALLS else 1.
	var cost:={}
	for material in definition.cost:
		var amount:=ceili(float(definition.cost[material])*share*.75*span)
		if amount>0:cost[material]=amount
	return {"type":building.type,"tier":int(building.get("woodFortTierV1757",0)),"cost":cost,"total":maxf(3.,ceilf(float(definition.time)*share*.75*span))*Economy.tempo_factor(state),"share":share}

static func repair_wall(state:Dictionary,city:Dictionary,building:Dictionary)->Dictionary:
	Aside.breathe()
	var plan:=wall_repair_plan(state,city,building)
	if plan.has("error"):return plan
	var started:=begin_wall_work(state,city,building,plan)
	if started.has("upgrade"):started.upgrade.repair=true
	else:started.error="Not enough materials for the repair."
	return started

## Everything damaged on this tile, worst first, as far as the store lasts.
static func repair_all_walls(state:Dictionary,city:Dictionary)->Dictionary:
	var list:Array=city.economy.buildings.filter(func(b):return not wall_repair_plan(state,city,b).has("error"))
	list.sort_custom(func(a,b):return damage_share(a)>damage_share(b))
	var begun:=0;var failure:="No standing wall here is damaged."
	for building:Dictionary in list:
		var result:=repair_wall(state,city,building)
		if result.has("error"):failure=result.error
		else:begun+=1
	return {"count":begun,"left":list.size()-begun} if begun>0 else {"error":failure}

# Upgrade costs and times follow wallUpgradeOptionsV184 and wood-fort-levels-v1757.
static func wall_upgrade_plan(state: Dictionary,city: Dictionary,building: Dictionary,target: String,rule: Callable) -> Dictionary:
	Aside.breathe()
	if building.is_empty() or float(building.get("hp",0))<=0 or not building.get("ready",false) or building.get("disabled",false) or building.get("wallUpgradeV184")!=null or not city.economy.buildings.has(building):return {"error":"This structure cannot be upgraded right now."}
	var type:=str(building.type);var tier:=0
	if target=="stone":type=str({"palisade":"stonewall","woodgate":"gatehouse","watchtower":"stonetower","stonewall":"reinforced_wall"}.get(type,""))
	elif type in ["palisade","woodgate"] and int(building.get("woodFortTierV1757",1))!=2:tier=2
	else:return {"error":"No higher wall tier is available."}
	if type.is_empty() or not Economy.DATA.data.buildings.has(type):return {"error":"There is no upgrade for this structure."}
	if type!=building.type:
		var locked:String=rule.call(type)
		if not locked.is_empty():return {"error":locked}
	var definition:Dictionary=Economy.DATA.data.buildings[type]
	var base:Dictionary=definition.cost.duplicate(true);var original:Dictionary={}
	if tier==2:
		original=definition.cost
		if type=="palisade":base.wood=12;base.stone=2
		elif type=="woodgate":base.wood=18;base.stone=4
	var span:=maxf(1.0,preload("res://scripts/fortification_profile.gd").span(building)/7.0) if type in WALLS else 1.0
	var cost:Dictionary={}
	for material in base:
		var amount:=ceili(maxf(0,float(base[material])-float(original.get(material,0)))*0.75*span)
		if amount>0:cost[material]=amount
	var duration:float=24 if tier==2 and type=="palisade" else 29 if tier==2 and type=="woodgate" else float(definition.time)
	return {"type":type,"tier":tier,"cost":cost,"total":maxf(6,ceilf(duration*0.75*span))*Economy.tempo_factor(state)}

static func upgrade_wall(state: Dictionary,city: Dictionary,building: Dictionary,target: String,rule: Callable) -> Dictionary:
	Aside.breathe()
	var plan:=wall_upgrade_plan(state,city,building,target,rule)
	if plan.has("error"):return plan
	return begin_wall_work(state,city,building,plan)

static func begin_wall_work(state:Dictionary,city:Dictionary,building:Dictionary,plan:Dictionary)->Dictionary:
	var stock:Dictionary=city.economy.realms[city.team].resources
	if not Economy.can_afford(stock,plan.cost):return {"error":"Not enough materials for the upgrade."}
	Economy.spend_resources(stock,plan.cost);var materials:=0.0
	for amount in plan.cost.values():materials+=float(amount)
	var upgrade:Dictionary={"targetEra":int(state.get("ages",[])[int(city.team)]) if int(city.team)<state.get("ages",[]).size() else int(building.get("fortificationEra",0)),"type":building.type,"targetType":plan.type,"targetTier":plan.tier,"x":building.x,"z":building.z,"team":building.team,"progress":0,"total":plan.total,"materialsRemaining":materials,"materialsTotal":materials}
	for key in ["wallAxis","wallAngleV175","buildingRotationV228","palisadeSpanV167","navWidth","navDepth","landEntry","accessEntry","woodFortTierV1757"]:
		if building.has(key):upgrade[key]=building[key]
	building.wallUpgradeV184=upgrade;return {"upgrade":upgrade,"cost":plan.cost}

static func finish_wall_upgrade(owner: Dictionary) -> void:
	Aside.breathe()
	var upgrade:Dictionary=owner.wallUpgradeV184
	if upgrade.get("repair",false):
		owner.hp=full_health(owner)
		owner.erase("wallUpgradeV184")
		return
	if owner.get("extendedPalisadeV166",false) and not owner.get("palisadeSpanV167",0) and owner.type in WALLS:owner.palisadeSpanV167=14
	if owner.type!=upgrade.targetType:
		if owner.type=="watchtower":
			owner.towerRadius=preload("res://scripts/fortification_profile.gd").tower_radius(owner)
		# A retained wooden plan would hide the new masonry model.
		owner.erase("houseDesignV354")
		owner.erase("wallRulesVersion")
		if not owner.has("damageMaxHp"):owner.damageMaxHp=350.
	owner.type=upgrade.targetType
	preload("res://scripts/battle_siege_rules.gd").prepare_wall(owner)
	if owner.type not in WALLS:owner.erase("wallStair")
	if upgrade.get("roadGateConversion",false):
		owner.erase("extendedPalisadeV166")
		owner.palisadeSpanV167=7.
		owner.wallAngleV175=upgrade.wallAngleV175
		if owner.has("buildingRotationV228"):owner.buildingRotationV228=upgrade.wallAngleV175
		owner.historicPalisadeV166=true
	owner.fortificationEra=int(upgrade.get("targetEra",maxi(1,int(owner.get("fortificationEra",1))) if owner.type in ["stonewall","reinforced_wall","stonetower","gatehouse"] else int(owner.get("fortificationEra",0))))
	if int(upgrade.get("targetTier",0))>0:owner.woodFortTierV1757=upgrade.targetTier
	else:owner.erase("woodFortTierV1757")
	for guard:Dictionary in owner.get("towerGuards",[]):guard.erase("fortificationVisualVersion")
	owner.erase("wallUpgradeV184")
