extends RefCounted
## Removable visual work groups. The actual workstations and jobs remain in
## the plan. Sizes are in metres, independent of the plot or house footprint.
const Kit=preload("res://scripts/envelope_kit.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const POTTERY=["CoarsePots","SlipPots","Amphorae","GlazedPots"]
const DIMENSIONS={
	"ChoppingBlock":Vector3(.74,.75,.53), "CarversBench":Vector3(1.17,.87,.52),
	"SmithStump":Vector3(.74,.79,.64), "SaddleMill":Vector3(.86,.30,.48),
	"RotaryMill":Vector3(.83,.46,.54), "CatchRack":Vector3(1.38,1.14,.47),
	"WeightedWarp":Vector3(1.36,1.29,.49), "HarvestSheaves":Vector3(1.15,1.13,.37),
	"Pots":Vector3(.67,.46,.47), "WrightsWheel":Vector3(1.05,1.04,.5),
	"StretchingHide":Vector3(1.37,1.37,.59), "OreTrough":Vector3(1.04,.74,.62),
	"BeamScales":Vector3(1.09,1.42,.51), "Cask":Vector3(1.02,.82,.71),
	"StrawButt":Vector3(.79,1.28,.82), "TrainingPost":Vector3(.64,1.36,.52),
	"WellYoke":Vector3(.95,.44,.47), "SchoolBench":Vector3(1.14,.45,.37),
	"HarvestBasket":Vector3(.64,.59,.63)
}

static func choice(kind:String,age:int,seed_value:int)->String:
	if age<0 or age>3:return ""
	var quern:="RotaryMill" if age>=2 else "SaddleMill"
	match kind:
		"house","courtyard_house","bronze_noble_house","merchant_house":
			var choices:=["Pots",quern,"ChoppingBlock"]
			if age>0:choices.append("WeightedWarp")
			return choices[posmod(seed_value,choices.size())]
		"mason","master_workshop","jeweler":return "CarversBench"
		"cartwright","siegeworkshop":return "WrightsWheel" if age>0 else "CarversBench"
		"market","trading_post","trade_yard","guildhall":return "BeamScales" if age>=1 else "Pots"
		"archery","crossbow_range":return "StrawButt" if age>=1 else "ChoppingBlock"
		"tannery":return "StretchingHide"
		"mine","claypit","quarry","gem_mine","coal","coppermine","tinmine","nitrate":return "OreTrough"
		"inn","taberna","cellar","dairy","road_depot":return "Cask" if age>=2 else "Pots"
		"smith","bronze_foundry","armor_workshop","smelter":return "SmithStump" if age>0 else "CarversBench"
		"lumber","forester","hunter","saw","stable":return "ChoppingBlock"
		"weaver","tailor","silk_weaver","flax_farm","dye_garden":return "WeightedWarp" if age>0 else "Pots"
		"fisher":return "CatchRack"
		"farm","pasture":return "HarvestSheaves" if age>0 else quern
		"bakery","mill","watermill","windmill":return quern
		"well":return "WellYoke"
		"vegetable_garden","orchard","silk_farm":return "HarvestBasket"
		"civic_watch_house","barracks":return "TrainingPost"
		"study","library","scriptorium","academy","school","university","chapel","monastery":return "SchoolBench" if age>0 else "Pots"
		"pottery_kiln","warehouse","perfumery","hall","infirmary":return "Pots"
	return ""

static func group(kind:String,age:int,design:Dictionary,variant:int)->MeshInstance3D:
	var title:=choice(kind,age,variant)
	if title=="":return null
	var part:=title
	if title in ["ChoppingBlock","CarversBench","SmithStump","WrightsWheel","OreTrough","TrainingPost"]:part+=str(age)
	if title=="Pots":part=POTTERY[age]
	if title=="Cask":part="TapCask" if age==3 else "WickerCask"
	Kit.load_parts()
	var item:=MeshInstance3D.new()
	item.name="YardWork_"+part
	item.set_meta("blender_furniture",part)
	item.mesh=Kit.sources[part]
	item.material_override=Kit.material(variant)
	item.scale=DIMENSIONS[title]*(Plan.units_per_m(design)/Plan.PX_PER_M)
	item.position.y=item.scale.y*.50
	item.visibility_range_end=24. if OS.has_feature("mobile") else 38.
	item.visibility_range_end_margin=3.
	item.set_meta("early_stage",3)
	return item

# Replace existing editor fixtures without creating extra furniture or
# changing their reserved space, orientation, or navigation.
const GardenTrades=["farm","pasture","field","vegetable_garden","orchard","dye_garden","flax_farm","silk_farm"]
const MINERALS={
	"coppermine":"Copperstone","tinmine":"Cassiterite","gem_mine":"GemGravel",
	"mine":"Ironstone","nitrate":"Saltpetre","coal":"PitCoal"
}
const PIT_PARTS=["shaft","quarrySite","bronzeOutcrop","claySite","ore","coalPile"]
const Catalogue=preload("res://data/house_editor_catalog.json")
static func fitting(type:String,kind:String,age:int,variant:int)->MeshInstance3D:
	if age<0 or age>3:return null
	if type in PIT_PARTS and age!=3:return null
	var part:String
	var height:float
	match type:
		"shaft":
			part="PitWindlass"
			height=2.07
		"quarrySite","claySite","bronzeOutcrop":
			part="ClayBank" if type=="claySite" else "SplitLedge"
			height=1.68 if type=="quarrySite" else 1.24
		"ore","coalPile":
			part="PitCoal" if type=="coalPile" else MINERALS.get(kind,"Ironstone")
			height=.43 if type=="coalPile" else .38
		"basket":
			if kind not in ["vegetable_garden","orchard","dye_garden","flax_farm","silk_farm"]:return null
			part="HarvestBasket"
			height=.34
		"rack":
			if kind!="fisher":return null
			part="CatchRack"
			height=1.04
		"tools":
			if kind=="study":
				part="TabletSet"+str(age)
				height=.39
			elif kind in GardenTrades:
				part="GardenTools"+str(age)
				height=.56
			else:
				part="HandTools"+str(age)
				height=.48
		"spears":
			part="SpearRest"+str(age)
			height=1.19 if age==0 else 1.53
		"scrolls":
			if age<1:return null
			part="ScrollChest"+str(age)
			height=.38
		"target":
			# Retain the existing bronze and classical woven targets.
			if age in [1,2]:return null
			part="StrawButt"
			height=1.19
		_:return null
	Kit.load_parts()
	var seat:Array=Catalogue.data.itemSizes[type]
	var item:=MeshInstance3D.new()
	item.name="Item_"+type
	# Movable tools arrive with other furnishings. The fixed range
	# target is installed with the posts during the framing stage.
	if type not in ["target","shaft","quarrySite","claySite","bronzeOutcrop"]:item.set_meta("blender_furniture",part)
	item.mesh=Kit.sources[part]
	item.material_override=Kit.material(variant)
	item.scale=Vector3(float(seat[0])/Plan.PX_PER_M,height,float(seat[1])/Plan.PX_PER_M)
	item.position.y=height*.5
	if type not in ["spears","target"] and type not in PIT_PARTS:
		item.visibility_range_end=30. if OS.has_feature("mobile") else 47.
		item.visibility_range_end_margin=3.
	return item
