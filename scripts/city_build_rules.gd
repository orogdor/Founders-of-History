class_name CityBuildRules
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const Availability = preload("res://scripts/era_availability.gd")
const Research = preload("res://scripts/research_rules.gd")
const DATA := preload("res://data/build_rules.json")
const DEPOSIT_NAMES := {"clay":"clay","copper":"copper ore","tin":"tin ore","wood":"forest","stone":"stone","ore":"iron ore","grain":"fertile farmland","water":"spring","game":"game animals","fish":"fishing spot","oil":"oil field"}
const DEPOSIT_TYPES := {"claypit":"clay","coppermine":"copper","tinmine":"tin","lumber":"wood","quarry":"stone","mine":"ore","oilwell":"oil","well":"water","hunter":"game"}

static func missing_deposit(deposit:String)->String:
	return "This town's tile has no "+str(DEPOSIT_NAMES.get(deposit,Economy.DATA.data.resource_names.get(deposit,deposit)))+"."

static func can_survey(type:String,reason:String)->bool:
	var ores:=preload("res://scripts/mineral_sites.gd").TYPES
	return ores.has(type) and reason==missing_deposit(ores[type])

# City-specific checks for an ordinary urban tile. County rules, obsolescence,
# cross-district prerequisites, bridges and special placement remain separate.
static func urban_rule(state: Dictionary, city: Dictionary, cell: Dictionary, type: String, is_coast: bool, near_river := false, all_buildings: Array=[],options:Dictionary={}) -> String:
	Aside.breathe()
	var definitions: Dictionary = Economy.DATA.data.buildings
	if not definitions.has(type): return "This building cannot be built."
	if type=="civic_watch_house" and city.economy.buildings.any(func(b):return b.type==type and float(b.get("hp",0))>0 and not b.get("virtual",false)):
		return "There is already a watch house on this tile."
	if type in ["standing_stones","great_fountain","triumphal_arch"] and city.economy.buildings.any(func(b):return b.type==type and float(b.get("hp",0))>0):
		return "Each town raises only one of these."
	if cell.mountain: return "Mountains are impassable and cannot be built on."
	var replacement: Variant=Availability.building_successor(state,city.team,type)
	if replacement!=null and not options.get("outerRingV184",false):return "Replaced: "+str(definitions[replacement].name)
	if type=="field":
		var farm_ready:=false
		for building in city.economy.buildings:
			if building.type=="farm" and building.get("ready",false) and not building.get("disabled",false) and float(building.get("hp",0))>0:farm_ready=true;break
		if not farm_ready:return "First build a finished farmstead on the same tile."
	if type == "bridge" and not cell.get("river",false): return "A bridge can only be built on a river tile."
	if type == "bridge" and cell.get("bridge",false): return "There is already a bridge on this tile."
	if type=="harbor" and not is_coast:return "A harbour needs a coastal tile connected to the sea."
	if type in ["quay","breakwater","harborcrane","lighthouse"] and not is_coast:return "This building needs a seashore on the same tile."
	if type in ["dock","fisher"] and not (is_coast or near_river or cell.get("river",false)): return "This building needs the sea or a river nearby."
	if type == "watermill" and not near_river and not cell.get("river",false): return "A watermill needs a river on the same or a neighbouring tile."
	if type == "windmill" and not cell.get("deposits",{}).get("grain",false): return "A windmill needs open fertile land."
	var tech: String = Research.DATA.data.build_tech.get(type,"")
	if not tech.is_empty() and tech not in state.research[city.team].known: return "Research: "+Research.DATA.data.techs[tech].name
	var age: int = DATA.data.age.get(type,9)
	if age > state.ages[city.team]:
		var age_name: String = Economy.DATA.data.ages[age].name if age < Economy.DATA.data.ages.size() else ""
		return "Needs the era: "+age_name
	var deposit: String = DEPOSIT_TYPES.get(type,DATA.data.good_buildings.get(type,{}).get("deposit",""))
	if not deposit.is_empty() and not cell.get("deposits",{}).get(deposit,false):
		return missing_deposit(deposit)
	var economy:Dictionary=city.economy
	if not all_buildings.is_empty():
		economy=economy.duplicate()
		economy.buildings=all_buildings
	# Existing defences may be refaced using imported stone. Keep the
	# mason, research, age and the full material bill for the work.
	var imported:bool=options.get("wallUpgrade",false) and type in ["stonewall","stonetower"]
	return Economy.requirement(economy,city.team,type,imported)
