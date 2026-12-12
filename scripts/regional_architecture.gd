extends RefCounted

const Economy = preload("res://scripts/economy_rules.gd")
const Styles = preload("res://scripts/house_period_styles.gd")

const EXTERIOR_SITES := ["field","pasture","dye_garden","orchard","vegetable_garden","flax_farm","bridge","dock","harbor","fisher","palisade","woodgate","gatehouse","watchtower","stonetower","stonewall","reinforced_wall","keep"]
const WORKS := ["bakery","smith","smelter","pottery_kiln","bronze_foundry","powdermill","steelworks","engineworks","refinery","powerplant","watermill","windmill","coal"]
const MONUMENTS := ["hall","academy","chapel","monastery","library","school","university","observatory","market","guildhall"]
const Homes = preload("res://scripts/envelope_profiles.gd")
const GOODS := ["stone","clay","wood","plank"]

static func climate(biome:String,temperature:float,moisture:float)->String:
	if biome in ["snow","snow_mountain","taiga","tundra"] or temperature<.28:return "cold"
	if biome in ["desert","mesa"] or (temperature>.58 and moisture<.31):return "dry"
	if biome=="jungle" or (temperature>.66 and moisture>.66):return "monsoon"
	if biome=="lush_river" or moisture>.75:return "wet"
	return "temperate"

static func applies(kind:String,age:int,plan:Dictionary)->bool:
	return age>0 and Styles.age_of(str(plan.get("id","")))>0 and kind not in EXTERIOR_SITES and not plan.get("rooms",[]).is_empty() and not plan.get("openSite",false) and plan.get("build","wall")=="wall"

static func preference(zone:String,kind:String)->Array:
	if kind in WORKS or kind in MONUMENTS:
		return ["clay","stone","wood","plank"] if zone=="dry" else ["stone","clay","wood","plank"]
	match zone:
		"dry":return ["clay","stone","wood","plank"]
		"cold","monsoon":return ["wood","plank","stone","clay"]
		"wet":return ["stone","wood","plank","clay"]
	return ["stone","clay","wood","plank"]

static func wall_finish(good:String,age:int)->String:
	match good:
		"clay":
			return ["","mudbrick","mudbrick","medievalLime","portBrick","millBrick","portBrick"][age]
		"stone":
			return ["","aegeanStone","romanTravertine","medievalMasonry","limestone","stone","boardConcrete"][age]
		"plank":
			return "plank" if age<=2 else "norseTimber" if age==3 else "navalPlank"
	return "wood" if age<=2 else "norseTimber" if age==3 else "lappedPine"

static func affordable(cost:Dictionary,stock:Dictionary,max_fee:float,unit_prices:Dictionary)->bool:
	if not Economy.can_afford(stock,cost):return false
	var fee:=0.
	for item:String in cost:fee+=float(cost[item])*float(unit_prices.get(item,1.))
	return fee<=max_fee+.001

# Change the material for a limited part of the shell. Preserve the rest
# of the bill, including doors, tools, stairways and special facilities.
static func quote(kind:String,age:int,plan:Dictionary,base:Dictionary,stock:Dictionary,zone:String,max_fee:=INF,unit_prices:Dictionary={})->Dictionary:
	if not applies(kind,age,plan):return {"design":plan,"cost":base}
	var source:=""
	var amount:=0.
	for good:String in GOODS:
		if kind in WORKS and good=="stone":continue
		if float(base.get(good,0))>amount:
			source=good
			amount=float(base[good])
	if source.is_empty():return {"design":plan,"cost":base}
	if zone=="temperate" and Economy.can_afford(stock,base):
		if kind=="house" and age>=3 and plan.has("familyFinish") and affordable(base,stock,max_fee,unit_prices):
			var offer:=plan.duplicate(true)
			Homes.stock_cover(offer,mini(age,Styles.age_of(str(plan.id))))
			return {"design":offer,"cost":base}
		return {"design":plan,"cost":base}
	var portion:=maxf(1.,floorf(amount*.42))
	for good:String in preference(zone,kind):
		if kind in WORKS and good not in ["clay","stone"]:continue
		var cost:=base.duplicate()
		if good!=source:
			cost[source]=float(cost[source])-portion
			if cost[source]<=0.:cost.erase(source)
			cost[good]=float(cost.get(good,0))+portion
		if not affordable(cost,stock,max_fee,unit_prices):continue
		return {"design":adapt(kind,age,plan,zone,good),"cost":cost}
	# A small rubble-built house needs no clay wall. It still pays for a
	# timber frame and doors and uses the same modest residential footprint.
	# Apply only to the base starter bill, not to an upgraded or fenced home.
	if kind=="house" and age==2 and int(plan.get("siteShape",-1))==0 and base.size() in [2,3] and is_equal_approx(float(base.get("clay",0)),5.) and is_equal_approx(float(base.get("wood",0))+float(base.get("plank",0)),7.):
		if base.keys().all(func(key):return key in ["wood","plank","clay"]):
			var cost:={"stone":9.}
			var timber:=minf(3.,floorf(float(stock.get("wood",0))))
			if timber>0.:cost.wood=timber
			if timber<3.:cost.plank=3.-timber
			if affordable(cost,stock,max_fee,unit_prices):return {"design":adapt(kind,age,plan,zone,"stone"),"cost":cost}
	return {"design":plan,"cost":base}

# Keep foundation, door and plot coordinates unchanged. Only the envelope
# changes, so cached routes, plot clearance and existing fittings stay valid.
static func adapt(kind:String,age:int,plan:Dictionary,zone:String,good:String)->Dictionary:
	var result:=plan.duplicate(true)
	age=mini(age,Styles.age_of(str(plan.get("id",""))))
	if age<=0:return result
	result.regionalArchitectureV1={"climate":zone,"wallGood":good}
	result.wallStyle=wall_finish(good,age)
	if Homes.residential(result):
		if good=="clay" and zone=="dry" and age==3:result.wallStyle="mudbrick"
		if good=="wood" and zone=="monsoon" and age==3:result.wallStyle="stave"
		if good in ["wood","plank"] and age==6:result.wallStyle="modernCedar" if good=="wood" else "darkCladding"
	if result.get("upper") is Dictionary:
		result.upper.wallStyle=result.wallStyle
	# Brick bins are an alternate regional storage fitting within the same
	# authored bays. Keep pithoi where the builder has no clay for this recipe.
	if kind=="warehouse" and age==1 and zone=="dry" and good=="clay":
		for fitting:Dictionary in result.get("items",[]):
			if fitting.type=="storagePithos":fitting.type="egyptianGrainBin"
	if kind in MONUMENTS or kind in WORKS:return result
	if result.get("roofForm","") in ["battlement","pediment","sawtooth","industrial","barrelRoof","dome","none"] or result.has("courtRoof"):
		return result
	if Homes.residential(result):
		dwelling_cover(result,age,zone,good)
		if result.get("upper") is Dictionary:
			# A separately specified upper roof overrides inherited keys in
			# upper_plan. Renew both together, including on a second refit.
			for key in ["roofMat","roofForm","roofHeight"]:
				if result.has(key):result.upper[key]=result[key]
		return result
	match zone:
		"cold","wet","monsoon":
			# Both a hip and a gable shed water and snow. Keep the existing
			# variation rather than giving every house on the block one silhouette.
			result.roofForm="hip" if zone=="monsoon" or result.get("roofForm")=="hip" else "gable"
			result.roofHeight=clampf(float(result.get("roofHeight",100))*1.28,115.,150.)
			if age in [1,2] and good in ["wood","plank"]:result.roofMat="roofplank"
			if age==1 and good in ["stone","clay"]:result.roofMat="reed"
			if age>=3 and result.get("roofMat","") in ["earth","sod"]:result.roofMat="shingle" if good in ["wood","plank"] else "slate"
		"dry":
			if age<=2 and good in ["clay","stone"] and not result.get("upper") is Dictionary:
				result.roofForm="earthenShed"
				result.roofMat="earth"
				result.roofHeight=55.
	return result

# Visual roof assemblies for the contracted shell. The four shell goods and
# the whole-building bill remain the simulation's unit of purchase. The
# profiles do not mint or charge a second stock of reeds, tiles or metal.
# See docs/house-envelopes.md for precedents and the limits of each analogy.
static func dwelling_cover(plan:Dictionary,age:int,zone:String,good:String) -> void:
	var timber := good in ["wood","plank"]
	var hot := zone=="monsoon"
	var earth := zone=="dry" and not timber and age<=3
	var site := int(plan.get("siteShape",1))
	var wing:bool = site==2 and not plan.get("plotRoof",false)
	if earth:
		plan.roofForm="earthenShed"
		plan.roofMat="earth"
		plan.roofHeight=55.
		return
	if age==6 and zone in ["dry","temperate"]:
		plan.roofForm="roofTerrace"
		plan.roofMat="membrane"
		plan.roofHeight=75.
		return
	# A temperate home keeps its authored regional tradition where a bill
	# was affordable. This path also handles material substitutions.
	if zone=="temperate" and not timber:
		Homes.stock_cover(plan,age)
		return
	if age==3 and zone in ["cold","temperate"] and timber and not plan.get("plotRoof",false):
		plan.roofForm="norse"
	else:
		plan.roofForm="hip" if hot or (wing and zone!="cold") or (age==4 and zone!="cold") else "gable"
	var slope:float = {"cold":128.,"wet":115.,"monsoon":124.,"dry":73.}.get(zone,98.)
	plan.roofHeight=clampf(slope+float(site-1)*3.,60.,144.)
	match age:
		1:
			plan.roofMat="roofplank" if timber and zone!="dry" else "reed"
		2:
			plan.roofMat="roofplank" if timber else "romanTile"
		3:
			plan.roofMat="norseShingle" if timber else "tile" if good=="clay" else "slate"
		4:
			plan.roofMat="shingle" if timber else "tile" if good=="clay" else "slate"
		5:
			plan.roofMat="corrugation" if hot or timber else "tile" if good=="clay" else "slate"
		6:
			plan.roofMat="metalTrim"
