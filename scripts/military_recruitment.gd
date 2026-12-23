class_name MilitaryRecruitment
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const District=preload("res://scripts/district_context.gd")
const ECON=preload("res://scripts/economy_rules.gd")
const AVAILABILITY=preload("res://scripts/era_availability.gd")
const RESEARCH=preload("res://data/research.json")
const Issue=preload("res://scripts/wardrobe_issue.gd")
const GRADES={"mobilized":{"name":"Mobilised","cost":0.5,"strength":0.4},"standard":{"name":"Standard","cost":1.0,"strength":1.0},"elite":{"name":"Elite","cost":1.3,"strength":1.4}}

static func troop_cost(definition: Dictionary,grade := "standard",issue := "standard",pattern_cost: Dictionary={}) -> Dictionary:
 var factor: float=GRADES.get(grade,{"cost":1.0}).cost
 var result: Dictionary={}
 for key in definition.get("cost",{}):result[key]=round(float(definition.cost[key])*factor*1000000.0)/1000000.0
 for addition: Dictionary in [Issue.surcharge(int(definition.get("age",0)),issue),pattern_cost]:
  for key in addition:result[key]=float(result.get(key,0))+float(addition[key])
 return result

# This queues land units. Ship construction and completion/training require their
# own systems and are deliberately not dispatched by this function.
static func queue_land_unit(state: Dictionary,city: Dictionary,kind: String,grade := "standard",issue := "standard",kit: Dictionary={}) -> Dictionary:
 Aside.breathe()
 if not Issue.NAMES.has(issue):return {"error":TranslationServer.translate("Unknown equipment issue.")}
 if not GRADES.has(grade):return {"error":"Unknown equipment level."}
 if kind in ["transport","warship"]:return {"error":"Shipbuilding is not unlocked yet."}
 if kind=="militia":return {"error":"Residents defend the town automatically."}
 var team:=int(city.team)
 var shared_economy: Dictionary=city.economy.duplicate();shared_economy.buildings=District.all_buildings(city)
 var replacement: Variant=AVAILABILITY.unit_successor(state,team,kind,{"buildings":shared_economy.buildings,"resources":city.economy.realms[team].resources})
 if kind=="bronze_cavalry" or replacement!=null:
  var name: String=ECON.DATA.data.troops.get(replacement if replacement!=null else "cavalry",{}).get("name",kind)
  return {"error":"Replaced: "+name}
 var tech: String=RESEARCH.data.unit_tech.get(kind,"")
 if kind=="chariot" and "wheel" not in state.research[team].known:return {"error":"Research: "+str(RESEARCH.data.techs.wheel.name)}
 if not tech.is_empty() and tech not in state.research[team].known:return {"error":"Research: "+str(RESEARCH.data.techs[tech].name)}
 var d: Dictionary=ECON.DATA.data.troops.get(kind,{})
 if d.is_empty() or int(d.get("age",0))>int(state.ages[team]):return {"error":"This unit is not unlocked yet."}
 var missing: Array[String]=[]
 for required in d.get("requires",[]):
  if not ECON.ready(shared_economy,team,required):missing.append(ECON.DATA.data.buildings[required].name)
 if not missing.is_empty():return {"error":"First build "+", ".join(missing)}
 if not city.has("training"):city.training=[]
 if city.training.size()>=4:return {"error":"The training queue is full (4)."}
 var pattern:=Issue.clean(kind,kit)
 var cost:=troop_cost(d,grade,issue,Issue.pattern_cost(kind,pattern));var realm: Dictionary=city.economy.realms[team]
 if not ECON.can_afford(realm.resources,cost) or float(realm.pop)<6:return {"error":"Raw materials or residents are short."}
 ECON.spend_resources(realm.resources,cost);realm.pop-=float(d.get("population",1))
 var job={"kind":kind,"grade":grade,"paidCost":cost,"team":team,"total":float(d.time)*ECON.tempo_factor(state),"progress":0,"assigned":0,"efficiency":0}
 var fitting:=Issue.fitting_time(kind,issue,pattern)*ECON.tempo_factor(state)
 if fitting>0.:
  job.equipmentWork=fitting
  job.total+=fitting
 if issue!="standard":job.kitIssue=issue
 if not pattern.is_empty():job.kitPattern=pattern
 city.training.append(job)
 return {"unit":job,"queued":job}

static func queue_retraining(state: Dictionary,city: Dictionary,source: int,kind: String) -> Dictionary:
 Aside.breathe()
 if source<0 or source>=state.units.size():return {"error":"The unit cannot start retraining right now."}
 var old: Dictionary=state.units[source];var team:=int(city.team)
 if int(old.team)!=team or float(old.get("hp",0))<=0 or old.kind in ["scout","militia","stone_guard","transport","warship"] or ArmyExperience.is_garrisoned(old):return {"error":"The unit cannot start retraining right now."}
 for town in state.cities:
  for job in town.get("training",[]):
   if job.get("upgradeSource")!=null and int(job.upgradeSource)==source:return {"error":"The unit cannot start retraining right now."}
 var army: Variant=null
 for candidate in state.armies:
  if int(candidate.team)==team and int(candidate.get("id",0))==int(old.get("armyId",0)):army=candidate;break
 if army==null or int(army.c)!=int(city.c) or int(army.r)!=int(city.r) or not army.get("path",[]).is_empty():return {"error":"The unit must be in the town to retrain."}
 var realm: Dictionary=city.economy.realms[team];var pop: float=realm.pop
 var result:=queue_land_unit(state,city,kind,"standard","standard",city.get("equipmentPatterns",{}).get(kind,{}))
 if result.has("unit"):realm.pop=pop;result.unit.upgradeSource=source;result.unit.populationSpent=0
 return result
