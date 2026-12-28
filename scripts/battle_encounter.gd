class_name BattleEncounter
extends RefCounted
const HeroCampaign=preload("res://scripts/hero_campaign.gd")
const State=preload("res://scripts/battle_state.gd")
const Tactics=preload("res://scripts/battle_tactics.gd")
const Contact=preload("res://scripts/battle_contact.gd")
const Siege=preload("res://scripts/battle_siege.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Experience=preload("res://scripts/army_experience.gd")
const Grid=preload("res://scripts/campaign_grid.gd")

static func army_has_units(state: Dictionary,army: Dictionary) -> bool:
 for unit in state.get("units",[]):
  if int(unit.team)==int(army.team) and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not Experience.is_garrisoned(unit):return true
 return false

# Tactical targeting compares team IDs. Give a relief column and the
# defenders one battle side, retaining the owner for losses, XP and retreat.
static func joint_defence(state:Dictionary,battle:Dictionary,city:Variant)->void:
 var present:={}
 for squad:Dictionary in battle.squads:present[int(squad.team)]=true
 if city is Dictionary:present[int(city.team)]=true
 if present.size()<3:return
 var sides:={}
 for helper:int in present:
  for enemy:int in present:
   var defender:=int(Diplomacy.terms(state,helper,enemy).get("supportFor",-1))
   if not present.has(defender) or not Diplomacy.at_war(state,defender,enemy) or not Diplomacy.terms(state,defender,helper).get("allied",false):continue
   # Only combine forces defending against the same attacker.
   if city is Dictionary and int(city.team) not in [helper,defender]:continue
   var key:=str(defender)
   if not sides.has(key):sides[key]=[defender]
   sides[key].append(helper)
 for members:Array in sides.values():
  var lead:int=0 if 0 in members else int(members[0])
  if not battle.has("alliedSides"):battle.alliedSides={}
  for team:int in members:battle.alliedSides[str(team)]=lead
  for squad:Dictionary in battle.squads:
   if int(squad.team) in members and int(squad.team)!=lead:
    squad.ownerTeam=squad.team
    squad.team=lead

static func encounter(state: Dictionary,cells: Array,navigation_factory: Callable=Callable(),skip: Variant=null) -> Variant:
 if state.get("battle")!=null or state.get("winner")!=null:return null
 for army in state.armies:
  if army.get("embarked")!=null or float(army.get("retreatUntil",0))>float(state.time) or not army_has_units(state,army):continue
  var foes: Array=[]
  for rival in state.armies:
   if rival.get("embarked")!=null or float(rival.get("retreatUntil",0))>float(state.time) or not Diplomacy.at_war(state,int(rival.team),int(army.team)) or int(rival.c)!=int(army.c) or int(rival.r)!=int(army.r) or not army_has_units(state,rival):continue
   foes.append(rival)
  var city: Variant=null
  for candidate in state.get("cities",[]):
   if int(candidate.c)==int(army.c) and int(candidate.r)==int(army.r):city=candidate;break
  var hostile_city: bool=city!=null and Diplomacy.at_war(state,int(city.team),int(army.team))
  if foes.is_empty() and not hostile_city:continue
  if city!=null and not hostile_city:continue
  var c:=int(army.c);var r:=int(army.r)
  if skip is Dictionary and int(skip.c)==c and int(skip.r)==r:continue
  if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:continue
  var present: Array=[]
  for candidate in state.armies:
   if candidate.get("embarked")!=null or int(candidate.c)!=c or int(candidate.r)!=r or not army_has_units(state,candidate):continue
   if int(candidate.team)==int(army.team) or Diplomacy.at_war(state,int(candidate.team),int(army.team)):present.append(candidate)
   elif city==null and Diplomacy.terms(state,candidate.team,army.team).get("allied",false):
    for foe:Dictionary in foes:
     if int(Diplomacy.terms(state,candidate.team,foe.team).get("supportFor",-1))==army.team or int(Diplomacy.terms(state,army.team,foe.team).get("supportFor",-1))==candidate.team:
      present.append(candidate)
      break
  var sources: Dictionary={}
  for i in state.units.size():
   var unit: Dictionary=state.units[i]
   if Experience.is_garrisoned(unit):continue
   for candidate in present:
    if int(candidate.team)==int(unit.team) and int(candidate.get("id",0))==int(unit.get("armyId",0)):sources[i]=true;break
  var battle:=State.create(cells[r*Grid.COLS+c],state.units,state);var selected: Array=[]
  for squad in battle.squads:
   if sources.has(int(squad.source)):selected.append(squad)
  battle.squads=selected
  var heroes_joined:=HeroCampaign.add_squads(state,battle,present,battle.cell,func(u:Dictionary,source:int)->Dictionary:
   var hero_squad: Dictionary=State.create(battle.cell,[u]).squads[0]
   hero_squad.source=source
   return hero_squad)
  joint_defence(state,battle,city)
  Tactics.deploy(battle);battle.attackerTeam=army.team
  if hostile_city:
   var hall: Dictionary={}
   for building in city.economy.buildings:
    if building.type=="hall":hall=building;break
   if hall.is_empty():continue
   battle.fortress={"team":city.team,"cityId":city.id,"x":hall.x,"z":hall.z,"hp":city.get("hp",600),"maxHp":600,"cool":0}
   Siege.mobilize(battle,city);Siege.fortify(battle,city,state)
   # The siege adds city-owned militia and wall crews after formation deployment.
   if battle.get("alliedSides",{}).has(str(int(city.team))):
    var side:int=battle.alliedSides[str(int(city.team))]
    battle.fortress.team=side
    for section:Dictionary in battle.get("siegeSections",[]):section.team=side
    for squad:Dictionary in battle.squads:
     if int(squad.team)==int(city.team) and int(squad.team)!=side:
      squad.ownerTeam=squad.team
      squad.team=side
  if not take_field(battle,navigation_factory):return null
  army.path=[]
  for foe in foes:foe.path=[]
  if heroes_joined:HeroCampaign.identify_battle(state,battle)
  state.battle=battle
  return battle
 return null

# Put every squad and man on open ground. False means there is no room.
static func take_field(battle:Dictionary,navigation_factory:Callable)->bool:
 var nav: Variant=navigation_factory.call(battle) if navigation_factory.is_valid() else null
 if nav!=null:
  for squad in battle.squads:
   if squad.get("guardPost",false):continue
   var point: Variant=nav.nearest(squad,80)
   if point!=null:squad.x=point.x;squad.z=point.z
 var initial: Array=battle.squads.duplicate(true)
 if not State.initialize_men(battle,Callable(nav,"is_open") if nav!=null else Callable()):
  if nav==null:return false
  battle.squads=initial
  for squad in battle.squads:
   if squad.get("guardPost",false):continue
   var point: Variant=find_deployment(nav,battle,squad)
   if point==null:return false
   squad.x=point.x;squad.z=point.z
  if not State.initialize_men(battle,Callable(nav,"is_open")):return false
 return true

static func find_deployment(nav: Variant,battle: Dictionary,squad: Dictionary) -> Variant:
 var radius:=Contact.soldier_radius(squad);var best: Variant=null;var best_distance:=INF
 for z in range(-285,286,6):
  for x in range(-330,331,6):
   var point: Dictionary={"x":x,"z":z,"radius":radius}
   if not Contact.deployment_allowed(squad,point,battle) or not nav.is_open(x,z):continue
   var distance:=pow(float(squad.x)-x,2)+pow(float(squad.z)-z,2)
   if distance<best_distance:best=point;best_distance=distance
 return {"x":best.x,"z":best.z} if best!=null else null
