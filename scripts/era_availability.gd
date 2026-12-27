class_name EraAvailability
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const ECON=preload("res://data/economy.json")
const RULES=preload("res://data/build_rules.json")
const RESEARCH=preload("res://data/research.json")
const BUILDING_SUCCESSORS={"study":["scriptorium"],"scriptorium":["school"],"school":["public_school"],"academy":["university"],"university":["polytechnic"],"watchtower":["stonetower"],"archery":["crossbow_range"],"palisade":["stonewall"]}
# Slings remain a local alternative until the Iron Age archers arrive.
const UNIT_SUCCESSORS={"slinger":["iron_archer"],"spearman":["bronze_spearman"],"axeman":["bronze_axeman"],"archer":["bronze_archer"],"bronze_spearman":["infantry"],"bronze_axeman":["infantry"],"bronze_archer":["iron_archer"],"bronze_cavalry":["cavalry"],"chariot":["cavalry"],"infantry":["man_at_arms"],"cavalry":["knight","heavy_cavalry"],"iron_archer":["crossbowman"],"javelinman":["crossbowman"],"crossbowman":["arquebusier","musketeer"],"man_at_arms":["pikeman"],"halberdier":["pikeman"],"knight":["cuirassier"],"heavy_cavalry":["cuirassier"],"arquebusier":["line_infantry","rifleman"],"musketeer":["line_infantry","rifleman"],"pikeman":["line_infantry"],"cuirassier":["dragoon"],"line_infantry":["modern_infantry"],"rifleman":["modern_infantry"],"dragoon":["motorized"],"bronze_catapult":["catapult"],"catapult":["field_cannon"],"field_cannon":["industrial_artillery"],"battering_ram":["field_cannon"],"siege_tower":["field_cannon"]}

static func successor(graph: Dictionary,id: String,unlocked: Callable) -> Variant:
 Aside.breathe()
 var seen: Dictionary={};seen[id]=true
 var queue: Array=graph.get(id,[]).duplicate();var found: Variant=null
 while not queue.is_empty():
  var next: String=queue.pop_front()
  if seen.has(next):continue
  seen[next]=true
  if unlocked.call(next):found=next
  queue.append_array(graph.get(next,[]))
 return found

static func building_successor(state: Dictionary,team: int,id: String) -> Variant:
 if id in ["watchtower","palisade"]:return null
 var age:=int(state.ages[team]);var known: Array=state.research[team].known
 return successor(BUILDING_SUCCESSORS,id,func(next):
  var tech: String=RESEARCH.data.build_tech.get(next,"")
  return int(RULES.data.age.get(next,99))<=age and (tech.is_empty() or tech in known))

## The research tree can split an older, broader requirement into a more
## specific discovery (e.g. firearms instead of gunpowder). Other troops
## declare their discovery directly on the unit. An era milestone is already
## enforced by age, including saves made before milestone IDs were stored.
static func unit_discovery(kind:String)->String:
 var troop:Dictionary=ECON.data.troops.get(kind,{})
 var tech:String=RESEARCH.data.unit_tech.get(kind,troop.get("tech",""))
 var age:=int(troop.get("age",0))
 if age>0 and age<RESEARCH.data.era_ids.size() and tech==RESEARCH.data.era_ids[age]:return ""
 return tech

## The newer unit that replaces `id`. Without `town` this is the research
## successor. With `town` ({"buildings": Array, "resources": Dictionary}) a
## successor replaces the older unit there only once that town can field it,
## so a town entering a new age keeps its older troops until it can train the
## new ones.
static func unit_successor(state: Dictionary,team: int,id: String,town: Dictionary={}) -> Variant:
 var age:=int(state.ages[team]);var known: Array=state.research[team].known
 return successor(UNIT_SUCCESSORS,id,func(next):
  if not ECON.data.troops.has(next):return false
  var tech:=unit_discovery(next)
  if int(ECON.data.troops[next].get("age",0))>age or not (tech.is_empty() or tech in known):return false
  return town.is_empty() or fieldable(team,next,town))

## A town can field a unit when its training buildings stand and every
## material it costs is in stock or made by a ready building of the town.
## Food is left out: any food pays the bread share of a troop cost.
static func fieldable(team: int,kind: String,town: Dictionary) -> bool:
 Aside.breathe()
 var d: Dictionary=ECON.data.troops.get(kind,{})
 if d.is_empty():return false
 var buildings: Array=town.get("buildings",[]);var stock: Dictionary=town.get("resources",{})
 for required: String in d.get("requires",[]):
  if not _has_ready(buildings,team,func(type):return supplies_building(type,required)):return false
 var cost: Dictionary=d.get("cost",{})
 for resource: String in cost:
  if resource=="bread" or float(stock.get(resource,0.0))>=float(cost[resource]):continue
  if not _has_ready(buildings,team,func(type):return str(ECON.data.buildings.get(type,{}).get("out",""))==resource):return false
 return true

static func _has_ready(buildings: Array,team: int,matches: Callable) -> bool:
 for b: Dictionary in buildings:
  if int(b.get("team",-1))==team and b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("disabled",false) and matches.call(str(b.get("type",""))):return true
 return false

static func supplies_building(candidate: String,required: String) -> bool:
 # Advanced institutions can supply the old teaching service without
 # making ordinary schools obsolete in the build menu.
 if required in ["study","scriptorium"] and candidate in ["academy","university","polytechnic","laboratory"]:return true
 return candidate==required or successor(BUILDING_SUCCESSORS,required,func(next):return next==candidate)!=null
