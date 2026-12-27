extends RefCounted

# A ruler's temperament affects diplomacy. A country's economic direction also
# depends on its coastline, resources and founding culture. Review at most once
# per season. Never reroll when the player opens a panel or reloads a save.
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const NAMES={"trade":"Commerce","army":"Military","farms":"Agriculture","industry":"Industry","learning":"Scholarship","sea":"Seafaring"}
const PROJECTS={
 "trade":["market","trading_post","merchant_house","cartwright","warehouse","trade_yard","inn","guildhall","printer","railstation","airfield"],
 "army":["barracks","archery","smith","civic_watch_house","smelter","armor_workshop","crossbow_range","siegeworkshop","powdermill","steelworks","autofactory"],
 "farms":["farm","mill","bakery","cellar","vegetable_garden","orchard","dairy","windmill","spice_garden","coffee_farm","cocoa_farm","chocolatier"],
 "industry":["saw","mason","coppermine","tinmine","bronze_foundry","mine","smelter","smith","master_workshop","steelworks","engineworks","oilwell","refinery","powerplant","electronics_factory"],
 "learning":["study","scriptorium","library","school","academy","monastery","university","printer","observatory","public_school","high_school","laboratory","polytechnic"],
 "sea":["dock","harbor","fisher","warehouse","saw","trade_yard","cartwright","railstation","refinery","airfield"]}
const TOPICS={
 "trade":[["storage"],["commerce","trade_roads","standard_weights"],["iron_markets","money_changing"],["city_trade","guild_accounts"],["merchant_banking","marine_risk_tables"],["railways","rail_freight"],["automated_freight","air_freight_terminals"]],
 "army":[["archery"],["stone_fortifications","bronze_crafts"],["military_supply","early_siege_engineering"],["armor_craft","siege_engineering"],["firearms","field_artillery"],["rifles","steelmaking"],["modern_science","aviation"]],
 "farms":[["agriculture"],["field_channels","manure_fertilization"],["crop_rotation_v125","iron_ploughshare"],["heavy_plough","three_field_rotation"],["seed_selection","agricultural_science"],["mechanical_reaper","food_canning"],["precision_farming","food_automation"]],
 "industry":[["stone_tools"],["bronze_crafts","ore_washing"],["smelting","smithing","iron_pickaxes"],["guilds","water_machinery"],["mechanics","chemistry"],["steelmaking","steam_engine"],["electronics","moving_assembly_lines"]],
 "learning":[["learning"],["literacy","apprenticeship","math_measure"],["philosophy","scholarly_debate"],["scholasticism","monasticism"],["printing","astronomy"],["industrial_education","public_education"],["modern_science","computing"]],
 "sea":[["fishing"],["shipbuilding","navigation","sewn_plank_boats"],["harbour_beacons","mortise_joined_hulls"],["ocean_sailing","portolan_charts"],["ocean_cargo_fleets","harbor_cranes"],["steamships","steel_ship_hulls"],["radio_navigation","satellite_navigation"]]}
const RESOURCES={"industry":["ore","coal","tin","copper","stone"],"farms":["grain","water","game"],"trade":["clay","salt","tin","copper"],"army":["ore","coal","wood"],"sea":["wood"],"learning":["clay","wood"]}
const BIAS={"Conqueror":"army","Merchant":"trade","Scholar":"learning","Builder":"industry","Defender":"farms"}

static func focus(state:Dictionary,team:int)->String:
 return str(state.get("realmStrategies",{}).get(str(team),{}).get("focus",""))

static func site_value(key:String,deposits:Dictionary,coast:bool)->float:
 var value:=0.
 if coast:value=29. if key=="sea" else 10. if key=="trade" else 0.
 for resource in RESOURCES.get(key,[]):
  if deposits.get(resource,false):value+=5.
 return value

static func review(state:Dictionary,team:int,coast:bool)->void:
 if team<=0:return
 if not state.has("realmStrategies"):state.realmStrategies={}
 var record:Dictionary=state.realmStrategies.get(str(team),{})
 var now:=float(state.get("time",0.))
 if not record.is_empty() and now<float(record.next) and coast==record.coast:return
 var towns:=[]
 var deposits:={}
 var crisis:=false
 for city:Dictionary in state.cities:
  if int(city.team)!=team:continue
  towns.append(city)
  var realm:Dictionary=city.economy.realms[team]
  if realm.get("foodShortage",false):crisis=true
  for res in city.get("countyResources",{}):
   if city.countyResources[res]:deposits[res]=true
 var preference:String=BIAS.get(Diplomacy.outlook(state,team),"")
 var direction:=""
 var best:=-INF
 for key:String in NAMES:
  if key=="sea" and not coast:continue
  var score:=float(hash([int(state.get("seed",0)),team,key])%43)
  score+=18. if key==preference else 0.
  score+=14. if key==record.get("focus","") else 0.
  score+=minf(20.,site_value(key,deposits,coast)*.6)
  if score>best:
   direction=key
   best=score
 var priority:=direction
 if crisis:priority="farms"
 else:
  for rival in state.ages.size():
   if rival!=team and Diplomacy.at_war(state,team,rival):
    priority="army"
    break
 state.realmStrategies[str(team)]={"focus":direction,"priority":priority,"coast":coast,"next":now+180.}
 for city:Dictionary in towns:city.nationalFocus=priority

# A long frame or an occupied planning slot may span multiple review periods.
# Replacing a half-consumed queue would starve all realms at its tail.
static func schedule(state:Dictionary,queue:Array)->void:
 if not queue.is_empty() or float(state.time)-float(state.get("lastAIResearchPlan",0.))<12.:return
 state.lastAIResearchPlan=state.time
 queue.append_array(range(1,state.ages.size()))
