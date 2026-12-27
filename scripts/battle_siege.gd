class_name BattleSiege
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const BLOCKING_FORTIFICATIONS=["palisade","woodgate","stonewall","reinforced_wall","gatehouse","watchtower","stonetower","keep"]
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Districts=preload("res://scripts/district_context.gd")
const Rules=preload("res://scripts/battle_siege_rules.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Walk=preload("res://scripts/wall_walk.gd")
const Layout=preload("res://scripts/tower_layout.gd")
const Frontage=preload("res://scripts/fortress_frontage.gd")
const FortProfile=preload("res://scripts/fortification_profile.gd")
const WALL_SECTIONS=["palisade","woodgate","stonewall","reinforced_wall","gatehouse"]

static func supported(_city: Dictionary) -> bool:
 return true

static func mobilize(battle: Dictionary,city: Dictionary) -> void:
 var realm: Dictionary=city.economy.realms[city.team];var hall: Dictionary={}
 for building in city.economy.buildings:
  if building.type=="hall":hall=building;break
 if hall.is_empty():return
 battle.civilianCityId=city.id
 for i in mini(24,floori(float(realm.pop)/2)):
  battle.squads.append({"source":-1-i,"civilian":true,"team":city.team,"kind":"militia","hp":36,"maxHp":36,"morale":100,"x":float(hall.x)+(i%6-2.5)*2,"z":float(hall.z)+floori(float(i)/6)*2+5,"heading":0,"cool":0,"target":null,"advance":true})

static func attach_sections(battle: Dictionary,city: Dictionary,age:=0) -> void:
 Aside.breathe()
 if not battle.get("fortress") is Dictionary:return
 battle.siegeSections=[]
 for index in city.economy.buildings.size():
  var building: Dictionary=city.economy.buildings[index]
  if building.get("type","") not in WALL_SECTIONS or not building.get("ready",false) or float(building.get("hp",0))<=0 or building.get("disabled",false):continue
  Rules.prepare_wall(building)
  var profile: Dictionary=Rules.PROFILES.get(building.type,{})
  battle.siegeSections.append({"walkable":Frontage.walkable(building),"height":FortProfile.blocking_height(building,age),"index":index,"type":building.type,"x":building.x,"z":building.z,"team":building.team,"wallAxis":building.get("wallAxis",0),"wallAngleV175":FortProfile.angle(building),"palisadeSpanV167":FortProfile.span(building),"hp":building.hp,"maxHp":building.get("damageMaxHp",building.hp),"breached":float(building.hp)<=0})
  if building.type in FortProfile.WALLS:
   var exposed:=Walls.walk_section(building,city.economy.buildings);var section:Dictionary=battle.siegeSections.back()
   section.x=exposed.point.x;section.z=exposed.point.y;section.palisadeSpanV167=exposed.span;section.walkable=section.walkable and exposed.walkable
 battle.siegeProtected=not battle.siegeSections.is_empty()
 battle.keepProtected=false
 for building in city.economy.buildings:
  if building.get("type")=="keep" and building.get("ready",false) and float(building.get("hp",0))>0 and not building.get("disabled",false):battle.keepProtected=true;break
 battle.fortress.keepBonus=180 if battle.keepProtected else 0
 battle.fortress.hp=float(battle.fortress.hp)+battle.fortress.keepBonus
 battle.fortress.maxHp=float(battle.fortress.maxHp)+battle.fortress.keepBonus

static func fortify_unprotected(battle: Dictionary,city: Dictionary) -> void:
 battle.wallWalkEnabled=true;battle.fortress.defenseBonus=0
 battle.siegeSections=[];battle.siegeProtected=false;battle.keepProtected=false
 battle.fortress.keepBonus=0;battle.wallStairs=[];battle.defensePosts=[];battle.towerGarrisonVersion=117

static func guard_kind(state: Dictionary,team: int) -> String:
 Aside.breathe()
 var age:=int(state.get("ages",[])[team]) if team<state.get("ages",[]).size() else 0
 var research: Array=state.get("research",[]);var known: Array=research[team].get("known",[]) if team<research.size() else []
 if age>=6 and "modernity" in known:return "modern_infantry"
 if age>=5 and "rifles" in known:return "rifleman"
 if age>=4 and "firearms" in known:return "musketeer"
 if age>=3 and "crossbows" in known:return "crossbowman"
 if age>=2 and "iron" in known:return "iron_archer"
 if age>=1 and "bronze" in known:return "bronze_archer"
 return "stone_guard" if age==0 else "archer"

static func fortify(battle: Dictionary,city: Dictionary,state: Dictionary) -> void:
 Aside.breathe()
 battle.wallWalkEnabled=true;battle.fortress.defenseBonus=0.0
 for building in city.economy.buildings:
  Rules.prepare_wall(building)
  if not building.get("ready",false) or float(building.get("hp",0))<=0 or building.get("disabled",false):continue
  var type: String=building.type;var weight:=0.0
  if type in ["palisade","stonewall","reinforced_wall","keep"]:weight=220 if type=="reinforced_wall" else 160 if type=="stonewall" else 85
  elif type in ["watchtower","stonetower"]:weight=95 if type=="stonetower" else 55
  battle.fortress.defenseBonus=float(battle.fortress.defenseBonus)+weight*maxf(0.1,float(building.hp)/350)
 var age:=int(state.get("ages",[])[city.team]) if int(city.team)<state.get("ages",[]).size() else 0
 attach_sections(battle,city,age)
 battle.wallStairs=[];battle.defensePosts=[]
 for section in battle.siegeSections:
  if not section.get("walkable",false):continue
  var curtain:Dictionary=city.economy.buildings[section.index]
  if not curtain.get("wallStair",false) or curtain.type not in FortProfile.WALLS:continue
  var flight:=Frontage.stair(curtain)
  battle.wallStairs.append({"x":flight.top.x,"z":flight.top.y,"index":section.index,"groundX":flight.foot.x,"groundZ":flight.foot.y,"height":section.height})
 var tower_kind:=guard_kind(state,int(city.team))
 for index in city.economy.buildings.size():
  var building: Dictionary=city.economy.buildings[index]
  if not building.get("ready",false) or float(building.get("hp",0))<=0 or building.get("disabled",false):continue
  var type:=str(building.type)
  if type in ["palisade","stonewall","reinforced_wall","keep"]:
   var slot:=0
   for source in state.units.size():
    var unit: Dictionary=state.units[source];var post: Variant=unit.get("garrison")
    if int(unit.team)!=int(city.team) or float(unit.hp)<=0 or not post is Dictionary or int(post.get("c",-1))!=int(city.c) or int(post.get("r",-1))!=int(city.r) or float(post.get("x",INF))!=float(building.x) or float(post.get("z",INF))!=float(building.z):continue
    var high: bool=type=="palisade" and int(building.get("woodFortTierV1757",1))==2
    var height:=6.0 if type=="keep" else FortProfile.floor_height(building,age)
    var axis:=bool(building.get("wallAxis",false))
    var platform:Dictionary=building.duplicate()
    if type in FortProfile.WALLS:
     var exposed:=Walls.walk_section(building,city.economy.buildings)
     if exposed.walkable and exposed.span>=3.0:platform.x=exposed.point.x;platform.z=exposed.point.y;platform.palisadeSpanV167=exposed.span
     else:
      for tower:Dictionary in city.economy.buildings:
       if tower.type in FortProfile.TOWERS and tower.get("ready",false) and float(tower.get("hp",0))>0 and Walls.shares_wall(tower,building):platform=tower;break
     height=Layout.for_battle(platform,city.economy.buildings,age).get("top",FortProfile.floor_height(platform,age))
    var guard_count:=int({"palisade":2,"stonewall":3,"reinforced_wall":4,"keep":6}.get(type,2))
    var rank:=Walk.rank_point(platform,slot,guard_count);var guard_point:=Vector2(rank.x,rank.z)
    var squad={"source":source,"team":unit.team,"kind":unit.kind,"grade":unit.get("grade","standard"),"experienceMultiplier":unit.get("experienceMultiplier",1),"wallWalk":not FortProfile.small_timber(platform),"hp":unit.hp,"maxHp":unit.get("maxHp",unit.hp),"morale":unit.get("morale",100),"x":guard_point.x,"z":guard_point.y,"heading":PI/2 if axis else 0,"target":null,"cool":0,"guardPost":true,"wallElevation":height,"wallType":type,"advance":false}
    if unit.has("kitPattern"):squad.kitPattern=unit.kitPattern
    if unit.has("kitIssue"):squad.kitIssue=unit.kitIssue
    if unit.has("menCount"):squad.menCount=unit.menCount
    if unit.get("soldiers") is Array:squad.soldiers=unit.soldiers.duplicate(true)
    battle.squads.append(squad);slot+=1
  if type not in ["watchtower","stonetower"]:continue
  var layout:=Layout.for_battle(building,city.economy.buildings,age)
  var height:float=layout.get("top",FortProfile.floor_height(building,age))
  if float(building.get("assigned",0))>=0.99:
   var post={"x":building.x,"z":building.z,"team":city.team,"buildingIndex":index,"active":true,"individualGuards":true,"damage":12 if type=="stonetower" else 8,"range":31 if type=="stonetower" else 25,"cool":0,"ballista":null}
   var known: Array=state.research[int(city.team)].get("known",[]) if int(city.team)<state.get("research",[]).size() else []
   if age>=2 and "ancient_artillery" in known:post.ballista={"range":50,"damage":24,"reload":6,"cool":0,"height":height+0.65}
   battle.defensePosts.append(post)
  battle.siegeSections.append({"index":index,"type":type,"tower":true,"towerRadius":FortProfile.tower_radius(building),"bronzeWall":building.get("bronzeWall",false),"customTower":not FortProfile.uses_model(building),"woodFortTierV1757":3 if FortProfile.small_tower(building) else 1,"walkable":true,"wallAngleV175":FortProfile.angle(building),"x":building.x,"z":building.z,"height":height,"hp":building.hp,"maxHp":building.get("damageMaxHp",building.hp),"breached":false,"team":city.team})
  if not layout.is_empty():battle.siegeSections.back().towerPaths=Layout.patrol(layout,building,index)
  var entry:=FortProfile.world_point(Vector2(0,Frontage.doorway_depth(building)+1.2),building)
  if building.has("landEntry"):entry=Vector2(building.landEntry.x,building.landEntry.z)
  if battle.siegeSections.any(func(section):return section.get("walkable",false) and section.type in FortProfile.WALLS and Walk.joined(battle.siegeSections.back(),section)):
   battle.wallStairs.append({"x":building.x,"z":building.z,"index":index,"groundX":entry.x,"groundZ":entry.y,"height":height})
  if int(building.get("guardOwner",-1))!=int(city.team):
   building.guardOwner=city.team;building.towerGuards=[]
   for slot in 5:building.towerGuards.append({"slot":slot,"hp":20,"maxHp":20})
  for saved in building.get("towerGuards",[]):
   var slot:=int(saved.slot);var source: int=-100000-int(index)*5-slot
   var spawn:=FortProfile.world_point(Vector2((slot-2)*.8,0),building)
   var visual_version:=2 if FortProfile.small_tower(building) else 1
   if FortProfile.small_tower(building):
    var rank:=Walk.rank_point(building,slot,5);spawn=Vector2(rank.x,rank.z)
   if int(saved.get("fortificationVisualVersion",0))!=visual_version:
    if not saved.get("groundPatrolV1757",false):
     saved.elevation=height
     if visual_version==2:saved.x=spawn.x;saved.z=spawn.y
    saved.fortificationVisualVersion=visual_version
   var old_height:=float(saved.get("watchDeck",FortProfile.floor_height(building,age)))
   if not is_equal_approx(height,old_height) and not saved.get("groundPatrolV1757",false) and absf(float(saved.get("elevation",old_height))-old_height)<.14:
    saved.elevation=height
   saved.watchDeck=height
   var ground_patrol:=bool(saved.get("groundPatrolV1757",false));var x:float=spawn.x if ground_patrol else float(saved.get("x",spawn.x));var z:float=spawn.y if ground_patrol else float(saved.get("z",spawn.y));var elevation:float=height if ground_patrol else float(saved.get("elevation",height))
   var men:=[]
   if float(saved.hp)>0:men.append({"id":str(source)+":0","index":0,"x":x,"z":z,"hp":saved.hp,"maxHp":saved.get("maxHp",20),"radius":0.34,"elevation":elevation,"ammo":saved.get("ammo",40),"arrowLoadVersion":100,"cool":0,"heading":0,"kills":0,"damageDealt":0})
   battle.squads.append({"source":source,"team":city.team,"kind":tower_kind,"grade":"standard","menCount":1,"hp":saved.hp,"maxHp":saved.get("maxHp",20),"morale":100,"x":x,"z":z,"heading":0,"cool":0,"guardPost":true,"wallWalk":true,"wallType":"stonewall","wallElevation":elevation,"towerGuard":true,"homeTower":index,"guardSlot":slot,"combatMode":"auto","men":men})
 battle.towerGarrisonVersion=117

static func persist_tower_guards(city: Dictionary,battle: Dictionary) -> void:
 for unit in battle.get("squads",[]):
  if not unit.get("towerGuard",false):continue
  var index:=int(unit.get("homeTower",-1))
  if index<0 or index>=city.economy.buildings.size():continue
  for saved in city.economy.buildings[index].get("towerGuards",[]):
   if int(saved.slot)!=int(unit.guardSlot):continue
   var men: Array=unit.get("men",[]);var man: Dictionary=men[0] if not men.is_empty() else {}
   saved.hp=man.get("hp",unit.hp);saved.x=man.get("x",unit.x);saved.z=man.get("z",unit.z);saved.elevation=man.get("elevation",unit.wallElevation);saved.ammo=man.get("ammo",40);saved.groundPatrolV1757=bool(unit.get("peacePatrolV1757",false));break

static func occupation(battle: Dictionary,dt: float) -> void:
 Aside.breathe()
 var fortress: Variant=battle.get("fortress")
 if fortress==null or battle.get("result")!=null or float(fortress.hp)<=0:return
 var inside:=0;var resistance:=false
 for unit in battle.squads:
  if float(unit.hp)<=0 or unit.get("retreated",false) or unit.get("routing",false) or unit.get("reserve",false):continue
  var d:=distance(unit,fortress)
  if unit.team==fortress.team:
   if d<22:resistance=true
  elif not unit.get("guardPost",false) and d<12:
   for man in unit.get("men",[]):
    if float(man.hp)>0 and not man.get("escaped",false) and distance(man,fortress)<12:inside+=1;break
 if inside>0 and not resistance:
  fortress.hp=maxf(0,float(fortress.hp)-dt*38*mini(3,inside))
  if battle.get("siegeOccupiedAt")==null:battle.siegeOccupiedAt=battle.elapsed
 else:battle.siegeOccupiedAt=null

static func distance(a: Dictionary,b: Dictionary) -> float:
 var dx:=float(a.x)-float(b.x);var dz:=float(a.z)-float(b.z);return sqrt(dx*dx+dz*dz)

static func transfer_city(state: Dictionary,city: Dictionary,team: int) -> void:
 Aside.breathe()
 var old:=int(city.team);var realm: Dictionary=city.economy.realms[old].duplicate(true)
 for unit in state.units:
  var garrison: Variant=unit.get("garrison")
  if int(unit.team)==old and garrison is Dictionary and int(garrison.get("c",-1))==int(city.c) and int(garrison.get("r",-1))==int(city.r):unit.erase("garrison");unit.hp=0
 city.displacedUntil=float(state.get("time",0))+600.
 city.warWeariness=18.
 city.occupation={"origin":old,"acceptance":0.}
 city.resistance=1.
 city.besieged=false
 city.team=team;city.builderAgents=[];city.trainingAgent=null
 for job in city.get("training",[]):job.team=team
 city.economy.realms[team]=realm
 for context in Districts.contexts(city):
  context.team=team;context.economy.realms[team]=realm
  for building in context.economy.get("buildings",[]):building.team=team
  for cargo in context.economy.get("cargo",[]):cargo.team=team
  context.world.workers={}
 reconcile_victory(state,team)

static func reconcile_victory(state: Dictionary,conqueror: Variant=null) -> Array:
 Aside.breathe()
 var survivors: Array=[]
 for team in state.research.size():
  var alive:=false
  for city in state.cities:
   if int(city.team)==team:alive=true;break
  if not alive:
   for person in state.settlers:
    if int(person.team)==team:alive=true;break
  if alive:survivors.append(team);continue
  for unit in state.units:
   if int(unit.team)==team:unit.hp=0
  for ship in state.get("ships",[]):
   if int(ship.team)==team:ship.hp=0;ship.cargo=null;ship.path=[]
  for army in state.armies:
   if int(army.team)==team:army.path=[];army.embarked=null;army.autoExplore=false
 if 0 not in survivors:
  if state.get("winner")==null:state.winner=conqueror if conqueror!=null else survivors[0] if not survivors.is_empty() else null
 elif survivors.size()==1:state.winner=0
 return survivors

static func capture_settlers(state: Dictionary) -> Array:
 Aside.breathe()
 var captured: Array=[]
 for person in state.settlers.duplicate():
  if person.get("embarked")!=null:continue
  for army in state.armies:
   if army.get("embarked")!=null or int(army.c)!=int(person.c) or int(army.r)!=int(person.r) or not Diplomacy.at_war(state,int(army.team),int(person.team)):continue
   var armed:=false
   for unit in state.units:
    if int(unit.team)==int(army.team) and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not unit.get("garrison",false):armed=true;break
   if not armed:continue
   state.settlers.erase(person);captured.append(person)
   if not state.has("events"):state.events=[]
   state.events.append({"time":state.time,"text":"Settler captured: %d → %d" % [int(person.team),int(army.team)]})
   break
 if not captured.is_empty():reconcile_victory(state)
 return captured

