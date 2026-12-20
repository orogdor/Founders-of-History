extends RefCounted
## Roof schedules for the surveyed plans. Climate can replace a cover without
## moving a bearing, changing the plot, or changing the material bill here.
const Fits = preload("res://data/building_fits.json")
const TIMBER := ["wood","plank","norseTimber","stave","halftimber","aegeanRed","bamboo"]
const EARTH := ["mudbrick","clay","aegeanPlaster"]
const HEAT := ["bakery","bronze_foundry","pottery_kiln","smelter","smith","armor_workshop","powdermill"]
const SHEDS := ["pasture","saw","harbor","lumber","road_depot","siegeworkshop","stable","dairy","cartwright"]
const PITS := ["mine","tinmine","coppermine","gem_mine","coal","nitrate"]
const FINE := ["hall","guildhall","keep","chapel","monastery","scriptorium","library","university","academy","infirmary","school","merchant_house"]
const SOUTH := ["bagas","florence","seville","venice","limoux","st-antonin","montpazier"]
const COVERINGS := ["earth","reed","thatch","roofplank","plank","shingle","norseShingle","romanTile","tile","slate"]

static func surveyed(p:Dictionary) -> bool:
	return p.has("historicalPlanV1") and int(p.get("proportionsV1",{}).get("age",0)) in [1,2,3]

static func enabled(p:Dictionary) -> bool:
	return surveyed(p) and p.get("roofForm") in ["gable","hip","pediment","earthenShed"] and p.get("roofMat") in COVERINGS

static func zone_of(p:Dictionary) -> String:
	return str(p.get("roofClimate",p.get("regionalArchitectureV1",{}).get("climate","source")))

static func scale_of(p:Dictionary) -> float:
	return float(Fits.data.get(p.id,{}).get("scale",[1.])[0])

static func choose(p:Dictionary,zone:String) -> bool:
	if not surveyed(p) or p.has("courtRoof"):return false
	var age:=int(p.proportionsV1.age)
	var kind:=str(p.proportionsV1.kind)
	var wall:=str(p.wallStyle)
	var timber:=wall in TIMBER
	var arid:=zone=="dry" or (zone=="source" and age==1)
	var adobe:bool=wall in EARTH and (not p.get("upper") is Dictionary or p.upper.get("wallStyle",wall) in EARTH)
	var open:bool=p.get("build")=="open"
	var form:="gable"
	var cover:String
	match age:
		1:
			# Nile mud over close poles / Aegean terraces. Freestanding
			# sheds and unprotected timber walls need shedding eaves.
			if arid and adobe and not open and kind not in SHEDS+PITS+["mason","hunter"]:
				cover="earth"
			elif timber or kind in HEAT+["harbor","lumber","saw","cartwright"] or (kind in FINE and zone=="cold"):
				cover="roofplank"
			else:
				cover="reed"
				if kind in ["hunter","fisher","farm","pasture","forester"]:form="hip"
		2:
			# A provincial timber hut is not a miniature tiled civic hall.
			if arid and adobe and kind not in FINE+HEAT and not open:
				cover="earth"
			elif kind in ["hunter","forester","pasture","fisher","coal","tinmine"] or (kind=="farm" and zone!="dry"):
				cover="reed"
				form="hip"
			elif (timber or kind in ["saw","lumber","siegeworkshop","road_depot"]) and kind not in HEAT:
				cover="roofplank"
			else:
				cover="romanTile"
				if kind in ["hall","library"]:form="pediment"
				elif kind in ["market","weaver","jeweler","mill","trade_yard"]:form="hip"
		3:
			var south:bool=p.historicalPlanV1 in SOUTH and zone in ["source","temperate"]
			if kind in ["chapel","library","keep","monastery","infirmary","university","guildhall","academy"]:
				cover="slate"
			elif kind in HEAT or south or (arid and not timber) or kind in ["weaver","trade_yard","tailor","jeweler","taberna","merchant_house","inn","market"]:
				cover="tile"
			elif kind in ["hunter","pasture","fisher","dairy"] or (kind=="farm" and zone!="cold"):
				cover="reed"
			elif timber or kind in PITS+SHEDS+["windmill","forester","tannery","civic_watch_house"]:
				cover="norseShingle" if timber and zone!="dry" else "shingle"
			else:
				cover="slate"
			if kind in ["hall","keep","trading_post","watermill","windmill","jeweler","dairy","hunter","silk_farm"]:form="hip"
	if cover=="earth":
		form="earthenShed"
	elif zone=="monsoon" and kind not in ["chapel","warehouse","harbor"] and form!="pediment":
		form="hip"
	if form=="hip" and (p.get("denseRow",false) or p.get("partyFrontage",false) or not is_zero_approx(p.get("partyWallSide",0.))):
		form="gable"
	if zone=="source":p.erase("roofClimate")
	else:p.roofClimate=zone
	p.roofForm=form
	p.roofMat=cover
	# 100% in the editor is the pitch of this construction, not a metre.
	p.roofHeight=100.
	if cover!="romanTile":p.erase("renewedTileRoof")
	if p.get("upper") is Dictionary:
		for key in ["roofMat","roofHeight","roofForm"]:p.upper[key]=p[key]
	return true

static func angle(p:Dictionary) -> float:
	var age:=int(p.proportionsV1.age)
	var kind:=str(p.proportionsV1.kind)
	var zone:=zone_of(p)
	var deg:=40.
	if p.roofForm=="earthenShed":return 1.65
	match p.roofMat:
		"reed","thatch":deg=47. if age<3 else 50.
		"roofplank","plank":deg=36. if age==1 else 39.
		"romanTile":deg=19. if p.roofForm=="pediment" else 23.
		"slate":deg=52. if kind in ["chapel","library","keep","university"] else 45.
		"tile":deg=31. if zone=="dry" or (p.historicalPlanV1 in SOUTH and zone in ["source","temperate"]) else 45.
		"shingle","norseShingle":deg=48. if kind in ["house","windmill","forester"] else 42.
	if zone=="cold":deg+=6.
	elif zone in ["wet","monsoon"]:deg+=3.
	elif zone=="dry" and p.roofMat not in ["tile","reed","thatch"]:deg-=3.
	# Kiln-fired pan tiles are heavy and rely on gravity to stay put.
	var limit:=31. if p.roofMat=="romanTile" else 60.
	return clampf(rad_to_deg(atan(tan(deg_to_rad(deg))*float(p.get("roofHeight",100.))*.01)),12.,limit)

static func overhang(p:Dictionary) -> float:
	var zone:=zone_of(p)
	var canopy:=.37
	match p.roofMat:
		"earth":canopy=.105
		"reed","thatch":canopy=.52
		"romanTile":canopy=.32
		"slate":canopy=.275
	if p.get("build")=="open":canopy+=.10
	if zone=="monsoon":canopy+=.22
	elif zone=="wet":canopy+=.095
	return canopy/scale_of(p)
