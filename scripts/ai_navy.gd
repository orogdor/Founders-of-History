class_name AINavy
extends RefCounted
const Ports=preload("res://scripts/port_operations.gd")
const Settlement=preload("res://scripts/settlement_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Naval=preload("res://scripts/naval_rules.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Explore=preload("res://scripts/naval_exploration.gd")
const Armies=preload("res://scripts/army_management.gd")
const Discovery=preload("res://scripts/world_discoveries.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Campaign=preload("res://scripts/campaign_state.gd")

static func assign_fishing_ground(state:Dictionary,ship:Dictionary,cells:Array,distances:PackedInt32Array)->void:
 if ship.has("fishingTrip") or not ship.path.is_empty():return
 var home:=Vector2i(ship.homeBerth.c,ship.homeBerth.r)
 var start:=Vector2i(ship.c,ship.r)
 var known:Array=state.research[int(ship.team)].known
 for radius in range(1,4):
  for dz in range(-radius,radius+1):
   for dx in range(-radius,radius+1):
    if maxi(absi(dx),absi(dz))!=radius:continue
    var target:=home+Vector2i(dx,dz)
    if not Naval.sea_allowed(cells,distances,known,target):continue
    var cell:Dictionary=cells[target.y*Grid.COLS+target.x]
    if not cell.get("deposits",{}).get("fish",false) or Fishery.stock(state,cell)<12:continue
    var path:Variant=Naval.sea_path(cells,distances,known,start,target)
    if path==null:continue
    ship.path=path;ship.fishingTrip={"c":target.x,"r":target.y,"returning":false,"work":0.0};return

# Retreat only to a staffed berth reachable by this vessel. A search that
# finds no repair service is throttled so an isolated fleet can keep sailing.
static func seek_repairs(state:Dictionary,ship:Dictionary,cells:Array,distances:PackedInt32Array)->bool:
 var maximum:=float(ship.get("maxHp",ship.hp))
 if maximum<=0 or ship.hp>=maximum-.01:
  ship.erase("refitting")
  return false
 if not ship.get("refitting",false) and float(ship.hp)>.42*maximum:return false
 if ship.get("refitting",false) and not ship.path.is_empty():return true
 if float(ship.get("repairCheck",0))>float(state.time):return false
 var known:Array=state.research[int(ship.team)].known
 var best:Variant=null
 for city:Dictionary in state.cities:
  if city.team!=ship.team or float(city.economy.realms[city.team].resources.get("wood",0))<1.:continue
  for ctx:Dictionary in District.contexts(city):
   if Ports.repair_rate(Ports.landing(ctx,true))<=0.:continue
   if Naval.near(ctx,ship):
    ship.path=[]
    ship.refitting=true
    return true
   var exit:Variant=Naval.harbor_exit(cells,distances,known,Vector2i(ctx.c,ctx.r))
   if exit==null:continue
   var route:Variant=Naval.sea_path(cells,distances,known,Vector2i(ship.c,ship.r),Vector2i(exit.c,exit.r))
   if route is Array and (best==null or route.size()<best.size()):best=route
 if best is Array:
  ship.path=best
  ship.refitting=true
  ship.clock=0.
  return true
 ship.erase("refitting")
 ship.repairCheck=float(state.time)+60.
 return false

# Use current coastal sightings, never the positions of ships hidden by fog.
# Take short legs so a moving convoy or a new sighting can change the order.
static func guard_coast(state:Dictionary,ship:Dictionary,cells:Array,distances:PackedInt32Array)->void:
 if not ship.path.is_empty() or ship.kind not in ["warship","ram_galley"]:return
 var now:=float(state.time)
 if now<float(ship.get("nextWatch",0)):return
 ship.nextWatch=now+5.
 var team:=int(ship.team)
 var start:=Vector2i(ship.c,ship.r)
 var known:Array=state.research[team].known
 var goals:=[]
 for other:Dictionary in state.ships:
  if float(other.get("hp",0))<=0.:continue
  var escort:=int(other.team)==team
  if escort:
   if other.kind!="transport" or not other.get("cargo") is Dictionary:continue
  else:
   if not Diplomacy.at_war(state,team,int(other.team)) or not Campaign.visible_now(state,team,other):continue
   if Naval.near(ship,other):return
  var at:=Vector2i(other.c,other.r)
  goals.append({"at":at,"score":start.distance_squared_to(at)+(100000 if escort else 0)})
 goals.sort_custom(func(a,b):return a.score<b.score)
 var home:Dictionary=ship.get("homeBerth",{})
 if not home.is_empty():
  var exit:Variant=Naval.harbor_exit(cells,distances,known,Vector2i(home.c,home.r))
  if exit!=null:goals.append({"at":Vector2i(exit.c,exit.r)})
 for goal in goals:
  var route:Variant=Naval.sea_path(cells,distances,known,start,goal.at)
  if route==null:continue
  # Leave a one-tile buffer for the convoy, but sail into the home berth.
  if goal.has("score") and not route.is_empty():route.pop_back()
  ship.path=route.slice(0,4)
  ship.clock=0.
  return

static func plan(state: Dictionary,team: int,cells: Array,distances: PackedInt32Array,can_traverse: Callable=Callable(),find_path: Callable=Callable(),territory: Dictionary={},prepare_cell: Callable=Callable(),site_ok: Callable=Callable()) -> void:
 var ships: Array=state.get("ships",[]);var owned: Array=[];var towns: Array=[]
 for ship in ships:
  if int(ship.team)==team and float(ship.hp)>0:owned.append(ship)
 for city in state.cities:
  if int(city.team)==team:towns.append(city)
 var scout_boat:=false
 # An overseas war needs a fleet: one ship carries only six squads.
 var wanted_transports:=fleet_size(state,team,find_path)
 if towns.size()>1 and preload("res://scripts/realm_strategy.gd").focus(state,team)=="sea":wanted_transports+=1
 var transports:=0;var transport:=false;var warship:=false;var fishing_towns:={}
 var building_scout:=false
 for city in towns:
  for job in city.get("training",[]):
   if not job.get("ship",false) or job.get("blocked",false):continue
   if job.kind=="dispatch":building_scout=true
   if job.kind=="transport":transports+=1
   if job.kind in ["warship","ram_galley"]:warship=true
 for ship in owned:
  if ship.kind=="fishing_boat":
   fishing_towns[Vector2i(ship.homeCity.c,ship.homeCity.r)]=true
   assign_fishing_ground(state,ship,cells,distances)
  if ship.kind=="transport":transports+=1
  if ship.kind in ["warship","ram_galley"]:warship=true
  if ship.kind=="dispatch":
   scout_boat=true
   if seek_repairs(state,ship,cells,distances):continue
   if ship.path.is_empty() and float(ship.get("nextSurvey",0))<=float(state.get("time",0)):
    var course:Variant=Explore.sea_path_to_unknown(state,ship,cells,distances)
    if course is Array and not course.is_empty():ship.path=course
    else:ship.nextSurvey=float(state.get("time",0))+90.
 transport=transports>=wanted_transports
 for city in towns:
  var harbor:=false;var fisher:=false;var queued:=false
  var has_yard:=false
  var has_dock:=false
  if team>0:city.erase("navalSupply")
  for b in District.all_buildings(city):
   if b.type=="harbor" and float(b.get("hp",0))>0:has_yard=true
   if b.type=="dock" and float(b.get("hp",0))>0:has_dock=true
   if not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
   if b.type=="harbor":harbor=true
   if b.type=="dock" and team>0:
    var stock:Dictionary=city.economy.realms[team].resources
    if float(stock.get("wood",0))>=80. and float(stock.get("plank",0))>=38.:
     if not b.get("harborOffice",false):Ports.upgrade(city,b)
     elif scout_boat:
      for fitting:String in ["hoist","beacon","quay","slip"]:
       if Ports.fit(city,b,fitting,int(state.ages[team])):break
   if b.type=="fisher":fisher=true
  # Set a stock target for ordinary merchants. Never grant resources or
  # override an existing order. Clear it once a yard has been paid for.
  if team>0 and has_dock and not has_yard:
   city.navalSupply=Naval.Economy.DATA.data.buildings.harbor.cost.duplicate()
  for job in city.get("training",[]):
   if job.get("ship",false):queued=true;break
  if queued or "shipbuilding" not in state.research[team].known:continue
  var kind: String=("dispatch" if not scout_boat and not building_scout else "transport" if not transport else "warship" if not warship else "") if harbor else ""
  if kind=="warship" and "iron" in state.research[team].known and "navigation" in state.research[team].known:
   var stores:Dictionary=city.economy.realms[team].resources
   # A small escort can protect convoys while the fleet is short of timber.
   if Naval.Economy.can_afford(stores,Naval.SHIPS.data.ram_galley.cost):
    if float(stores.get("iron",0))>=12. or not Naval.Economy.can_afford(stores,Naval.SHIPS.data.warship.cost):kind="ram_galley"
  if kind.is_empty() and fisher and not fishing_towns.has(Vector2i(city.c,city.r)):kind="fishing_boat"
  if kind.is_empty():continue
  var result:=Naval.queue_ship(state,city,kind,"standard",cells,distances)
  if result.has("queued"):
   if kind=="dispatch":building_scout=true
   elif kind=="transport":transports+=1;transport=transports>=wanted_transports
   elif kind in ["warship","ram_galley"]:warship=true
  elif team>0 and harbor and kind!="fishing_boat":
   city.navalSupply=Naval.SHIPS.data[kind].cost.duplicate()
 for ship in owned:
  if ship.kind not in ["warship","ram_galley"] or seek_repairs(state,ship,cells,distances) or not ship.get("path",[]).is_empty():continue
  guard_coast(state,ship,cells,distances)

 # Exploration uses the original navy's real scout, transport and sea paths.
 if not can_traverse.is_valid() or not find_path.is_valid():return
 var enemy_known:=not overseas_enemies(state,team,find_path).is_empty()
 var aid:=island_request(state,team,find_path)
 for ship in owned:
  if ship.kind!="transport" or ship.has("passageId"):continue
  if ship.has("defencePassage"):
   follow_relief(state,ship,cells,distances,can_traverse,find_path)
   continue
  var combat:Variant=null;var combat_count:=0
  var spare:=embarkable(state,team) if enemy_known else 0
  for army in state.armies:
   if not enemy_known or not sails(state,army,team):continue
   var count:=Armies.units(state,army).size()
   if count>int(Naval.SHIPS.data.transport.capacity):shipload(state,army);break
  for army in state.armies:
   if not enemy_known or not sails(state,army,team):continue
   var count:=Armies.units(state,army).size()
   if count<2 or count>int(Naval.SHIPS.data.transport.capacity) or count>spare:continue
   # Men already on the quay board first, and no two ships wait for one company.
   if int(army.get("boardingShip",-1)) not in [-1,int(ship.get("id",-2))] and ships.any(func(s):return int(s.get("id",-3))==int(army.boardingShip) and s.get("cargo")==null and float(s.hp)>0. and int(s.team)==team):continue
   var score:=count+(100 if Naval.near(army,ship) and army.get("path",[]).is_empty() else 0)
   if score>combat_count:combat=army;combat_count=score
  var cargo: Variant=ship.get("cargo")
  if cargo is Dictionary and cargo.get("kind")=="settler":
   var person: Variant=null
   for candidate in state.settlers:
    if candidate.id==cargo.id:person=candidate;break
   if person==null:continue
   if ship.get("path",[]).is_empty() and ship.get("landing") is Dictionary:
    var destination: Dictionary=ship.landing.duplicate()
    var error:=Naval.disembark_settler(state,ship,destination,cells,func(_team,p):return can_traverse.call(p),func(t,p,r):Campaign.reveal(state,t,int(p.c),int(p.r),r))
    var returning:bool=ship.get("resettlingAtHome",false)
    ship.erase("resettlingAtHome")
    if error.is_empty():
     if returning:
      person.erase("aiSettlementGoal")
      person.seaRestUntil=float(state.time)+300.
     else:
      person.aiSettlementGoal=destination
      person.erase("isolatedSince")
     person.aiSeaNeeded=false
     person.nextLandSurvey=0.
     ship.erase("colonialRetryAt")
    else:
     # A blocked beach is no longer a valid destination. Keep the passenger aboard.
     ship.landing=null
     ship.erase("colonialRetryAt")
     person.erase("aiSettlementGoal")
     reject_shore(person,"%d:%d"%[destination.c,destination.r])
   elif ship.get("path",[]).is_empty():colonial_voyage(state,ship,person,cells,distances,territory,prepare_cell,site_ok)
   continue
  if cargo==null:
   var waiting: Variant=null
   for person in state.settlers:
    if int(person.team)==team and person.get("embarked")==null and person.get("aiSeaNeeded",false) and float(person.get("seaRestUntil",0.))<=float(state.time) and person.get("path",[]).is_empty():waiting=person;break
   if waiting!=null:
    if Naval.near(ship,waiting):
     if Naval.embark_settler(state,ship,waiting).is_empty():colonial_voyage(state,ship,waiting,cells,distances,territory,prepare_cell,site_ok);continue
    elif ship.get("path",[]).is_empty():
     var ordered:=false
     for dr in range(-1,2):
      for dc in range(-1,2):
       var water:=Vector2i(int(waiting.c)+dc,int(waiting.r)+dr)
       if not Naval.sea_allowed(cells,distances,state.research[team].known,water):continue
       var route: Variant=Naval.sea_path(cells,distances,state.research[team].known,Vector2i(int(ship.c),int(ship.r)),water)
       if route is Array:ship.path=route;ordered=true;break
      if ordered:break
    if not ship.get("path",[]).is_empty():continue
  var passenger: Variant=Naval.cargo_army(state,ship)
  if passenger!=null:
   if invasion(state,ship,passenger,cells,distances,can_traverse,find_path):continue
   if Discovery.army_has_scout(state,passenger):Explore.continue_scout(state,ship,passenger,cells,distances,can_traverse,find_path,territory)
   continue
  if ship.get("cargo")!=null:continue
  if not aid.is_empty() and send_relief(state,ship,aid,cells,distances,can_traverse,find_path):
   aid={}
   continue
  if enemy_known:
   if combat==null or float(state.time)<float(state.get("aiPeaceUntil",0)) or not ship.get("path",[]).is_empty():continue
   if not Naval.near(combat,ship):
    var best:Variant=null
    for town in towns:
     for ctx in District.contexts(town):
      var ready:=false
      for building in ctx.economy.buildings:
       if building.type=="harbor" and building.get("ready",false) and not building.get("disabled",false) and float(building.get("hp",0))>0:ready=true;break
      if not ready:continue
      var water:Variant=Naval.harbor_exit(cells,distances,state.research[team].known,Vector2i(int(ctx.c),int(ctx.r)))
      if water==null:continue
      var route:Variant=Naval.sea_path(cells,distances,state.research[team].known,Vector2i(int(ship.c),int(ship.r)),Vector2i(int(water.c),int(water.r)))
      if route is Array and (best==null or route.size()<best.size()):best=route
    if best is Array and not best.is_empty():ship.path=best;continue
   combat.boardingShip=int(ship.get("id",-2))
   if Naval.near(combat,ship):
    Naval.embark_army(state,ship,int(combat.get("id",0)),cells);continue
   # A company on its way to the ship keeps walking.
   if not combat.get("path",[]).is_empty() and Naval.near(combat.path.back(),ship):continue
   var ordered:=false
   for dr in range(-1,2):
    for dc in range(-1,2):
     var shore={"c":int(ship.c)+dc,"r":int(ship.r)+dr}
     if not can_traverse.call(shore):continue
     var route:Variant=find_path.call(combat,shore,team)
     if route is Array:combat.path=route;ordered=true;break
    if ordered:break
   continue
  var scout: Variant=null
  for army in state.armies:
   if int(army.team)==team and Discovery.army_has_scout(state,army) and Armies.units(state,army).size()<=int(Naval.SHIPS.data.transport.capacity):scout=army;break
  if scout!=null and ship.get("path",[]).is_empty():
   if Naval.near(scout,ship) and scout.get("embarked")==null:
    if Naval.embark_army(state,ship,int(scout.get("id",0)),cells).is_empty():
     Explore.continue_scout(state,ship,scout,cells,distances,can_traverse,find_path,territory);continue
   elif scout.get("embarked")==null and scout.get("path",[]).is_empty():
    var ordered:=false
    for dr in range(-1,2):
     for dc in range(-1,2):
      var coast={"c":int(ship.c)+dc,"r":int(ship.r)+dr}
      if not can_traverse.call(coast):continue
      var path: Variant=find_path.call(scout,coast,team)
      if path is Array:scout.path=path;ordered=true;break
     if ordered:break
  if ship.get("path",[]).is_empty():
   var path: Variant=Explore.sea_path_to_unknown(state,ship,cells,distances)
   if path is Array and not path.is_empty():ship.path=path

# Never re-survey a rejected beach on the next retry.
static func reject_shore(person:Dictionary,key:String)->void:
 var rejected:Array=person.get("aiRejectedSites",[])
 if key not in rejected:rejected.append(key)
 person.aiRejectedSites=rejected

static func set_voyage(ship:Dictionary,previous:PackedInt32Array,landing:Dictionary,at:int,returning:bool)->void:
 var path: Array=[]
 while previous[at]>=0:
  path.append({"c":at%Grid.COLS,"r":floori(float(at)/Grid.COLS)})
  at=previous[at]
 path.reverse()
 ship.path=path
 ship.landing=landing
 ship.targetKind="colonization"
 ship.targetCity=null
 ship.colonistVoyageV125=true
 ship.resettlingAtHome=returning

# Search outwards from navigable water. Counting shore candidates before
# checking their sea connection can repeatedly choose the same inland lake.
static func colonial_voyage(state: Dictionary,ship: Dictionary,settler: Dictionary,cells: Array,distances: PackedInt32Array,territory: Dictionary,prepare_cell: Callable,site_ok: Callable) -> bool:
 var team:=int(ship.team)
 var now:=float(state.time)
 var known:Array=state.research[team].known
 if not ship.get("path",[]).is_empty() or "shipbuilding" not in known or float(ship.get("colonialRetryAt",0))>now:return false
 var own:Array=state.cities.filter(func(c):return int(c.team)==team)
 if own.is_empty():return false
 var start:=int(ship.r)*Grid.COLS+int(ship.c)
 if start<0 or start>=cells.size():return false
 ship.colonialRetryAt=now+90.
 var occupied:=preload("res://scripts/ai_settlement.gd").other_destinations(state,settler)
 var excluded:Dictionary={}
 for key in settler.get("aiRejectedSites",[]):excluded[key]=true
 for site in state.get("landmarks",[]):
  if site.get("kind")=="village" and not site.get("destroyedV276",false):excluded["%d:%d"%[site.c,site.r]]=true
 var previous:=PackedInt32Array()
 previous.resize(cells.size())
 previous.fill(-2)
 previous[start]=-1
 var queue:Array[int]=[start]
 var head:=0
 var choices:Array=[]
 var seen:={}
 var fallback:={}
 var home_score:=INF
 var layer:=0
 var boundary:=1
 # Limit expensive terrain preparation and detailed hall surveys to the
 # nearest connected beaches. Subsequent scans skip failed sites.
 while head<queue.size() and choices.size()<32:
  if head==boundary:
   layer+=1
   boundary=queue.size()
  var index:=queue[head]
  head+=1
  var p:=Vector2i(index%Grid.COLS,floori(float(index)/Grid.COLS))
  for dir in Grid.DIRECTIONS:
   var next:Vector2i=p+dir
   if next.x<0 or next.y<0 or next.x>=Grid.COLS or next.y>=Grid.ROWS:continue
   var ni:=next.y*Grid.COLS+next.x
   if ni>=cells.size():continue
   var cell:Dictionary=cells[ni]
   if previous[ni]==-2 and Naval.sea_allowed(cells,distances,known,next) and Naval.channel_link(cells[index],cell,p,next):
    previous[ni]=index
    queue.append(ni)
   if seen.has(ni) or not cell.land or cell.get("mountain",false):continue
   seen[ni]=true
   var key:="%d:%d"%[next.x,next.y]
   var shore:={"c":next.x,"r":next.y}
   if territory.has(key):
    var owner:Variant=territory[key]
    if owner is Dictionary and int(owner.get("team",-1))==team:
     var score:=float(layer)+2.*Vector2i(int(owner.get("c",next.x)),int(owner.get("r",next.y))).distance_to(next)
     if score<home_score:
      fallback={"shore":shore,"water":index}
      home_score=score
    continue
   if excluded.has(key) or not Settlement.spaced(next.x,next.y,state.cities) or not Settlement.spaced(next.x,next.y,occupied):continue
   if prepare_cell.is_valid():prepare_cell.call(cell)
   var deposits:Dictionary=cell.get("deposits",{})
   var score:=layer-(6 if deposits.get("wood",false) else 0)-(4 if deposits.get("ore",false) else 0)
   choices.append({"shore":shore,"water":index,"key":key,"score":score,"order":choices.size()})
 choices.sort_custom(func(a,b):return a.order<b.order if a.score==b.score else a.score<b.score)
 for i in mini(8,choices.size()):
  var candidate:Dictionary=choices[i]
  if site_ok.is_valid() and not site_ok.call(settler,candidate.shore):
   reject_shore(settler,candidate.key)
   continue
  settler.aiSettlementGoal=candidate.shore
  settler.erase("isolatedSince")
  set_voyage(ship,previous,candidate.shore,candidate.water,false)
  return true
 if not settler.has("isolatedSince"):settler.isolatedSince=now
 if choices.size()<=8 and now-float(settler.isolatedSince)>=90. and not fallback.is_empty():
  set_voyage(ship,previous,fallback.shore,fallback.water,true)
  return true
 return false

# Original landingRoute: find land connected to the target, then the nearest
# navigable water beside a shore within eight tiles of that target.
static func landing_route(state: Dictionary,ship: Dictionary,target: Dictionary,cells: Array,distances: PackedInt32Array,can_traverse: Callable) -> Variant:
 if not can_traverse.call(target):return null
 var count:=Grid.COLS*Grid.ROWS;var target_index:=int(target.r)*Grid.COLS+int(target.c);var start:=int(ship.r)*Grid.COLS+int(ship.c)
 if target_index<0 or target_index>=count or start<0 or start>=count:return null
 var reached:=PackedByteArray();reached.resize(count);var land:Array[int]=[target_index];reached[target_index]=1;var head:=0
 while head<land.size():
  var idx:=land[head];head+=1;var p:=Vector2i(idx%Grid.COLS,floori(float(idx)/Grid.COLS))
  for d in Grid.DIRECTIONS:
   var next:Vector2i=p+d
   if next.x<0 or next.y<0 or next.x>=Grid.COLS or next.y>=Grid.ROWS:continue
   var ni:int=next.y*Grid.COLS+next.x
   if reached[ni]!=0 or not can_traverse.call({"c":next.x,"r":next.y}):continue
   reached[ni]=1;land.append(ni)
 var previous:=PackedInt32Array();previous.resize(count);previous.fill(-2);previous[start]=-1
 var steps:=PackedInt32Array();steps.resize(count);var water:Array[int]=[start];head=0;var best:Variant=null
 while head<water.size():
  var idx:=water[head];head+=1;var c:=idx%Grid.COLS;var r:=floori(float(idx)/Grid.COLS);var dist:=int(steps[idx])
  if best!=null and dist>int(best.score):break
  for dr in range(-1,2):
   for dc in range(-1,2):
    if dr==0 and dc==0:continue
    var x:=c+dc;var z:=r+dr
    if x<0 or z<0 or x>=Grid.COLS or z>=Grid.ROWS or reached[z*Grid.COLS+x]==0:continue
    if absi(x-int(target.c))>8 or absi(z-int(target.r))>8:continue
    var score:=dist+absi(x-int(target.c))+absi(z-int(target.r))
    if best==null or score<int(best.score):best={"at":idx,"shore":{"c":x,"r":z},"score":score}
  for d in Grid.DIRECTIONS:
   var p:=Vector2i(c+d.x,r+d.y)
   if p.x<0 or p.y<0 or p.x>=Grid.COLS or p.y>=Grid.ROWS:continue
   var ni:=p.y*Grid.COLS+p.x
   if previous[ni]!=-2 or not Naval.sea_allowed(cells,distances,state.research[int(ship.team)].known,p):continue
   if not Naval.channel_link(cells[idx],cells[ni],Vector2i(c,r),p):continue
   previous[ni]=idx;steps[ni]=dist+1;water.append(ni)
 if best==null:return null
 var path:=[];var at:int=best.at
 while at!=start:path.append({"c":at%Grid.COLS,"r":floori(float(at)/Grid.COLS)});at=previous[at]
 path.reverse();return {"shore":best.shore,"water":{"c":int(best.at)%Grid.COLS,"r":floori(float(best.at)/Grid.COLS)},"path":path,"score":best.score}

# Aid is for the ally's threatened town. Never infer the enemy's position
# from a treaty, or turn a call for help into an overseas conquest.
static func island_request(state:Dictionary,team:int,find_path:Callable)->Dictionary:
 if team<=0 or not find_path.is_valid():return {}
 for enemy in state.ages.size():
  if team==enemy:continue
  var pact:=Diplomacy.terms(state,team,enemy)
  var ally:=int(pact.get("supportFor",-1))
  if ally<0 or not Diplomacy.at_war(state,ally,enemy) or not Diplomacy.terms(state,team,ally).get("allied",false):continue
  if state.armies.any(func(a):return a.team==team and a.get("reliefEnemy")==enemy):continue
  if state.ships.any(func(v):return v.team==team and v.get("hp",0)>0 and v.get("defencePassage",{}).get("enemy")==enemy):continue
  var target:=Diplomacy.capital(state,ally)
  var claim:=int(Diplomacy.terms(state,ally,enemy).get("claim",-1))
  for city:Dictionary in state.cities:
   if city.team==ally and city.id==claim:target=city;break
  if target.is_empty() or state.cities.any(func(c):return c.team==team and find_path.call(c,target,team) is Array):continue
  return {"enemy":enemy,"ally":ally,"town":target}
 return {}

# Use a company waiting on shore and a real idle transport. Respect the
# normal home guard allowance, hull capacity, sea technology and provisions.
static func send_relief(state:Dictionary,ship:Dictionary,request:Dictionary,cells:Array,distances:PackedInt32Array,can_traverse:Callable,find_path:Callable)->bool:
 if ship.kind!="transport" or ship.has("passageId") or ship.get("cargo")!=null or not ship.path.is_empty() or state.get("battle")!=null:return false
 if float(state.time)<float(ship.get("nextReliefSurvey",0)):return false
 var team:=int(ship.team)
 var spare:=embarkable(state,team)
 if spare<2:return false
 var target:Dictionary=request.town
 var capacity:=int(Naval.SHIPS.data.transport.capacity)
 for army:Dictionary in state.armies:
  if not sails(state,army,team) or not army.get("path",[]).is_empty() or not Naval.near(army,ship):continue
  if army.get("hungry",0)>0 or float(army.get("retreatUntil",0))>float(state.time):continue
  var size:=Armies.units(state,army).size()
  if size<2 or mini(size,capacity)>spare:continue
  ship.nextReliefSurvey=state.time+60.
  var leg:Variant=landing_route(state,ship,target,cells,distances,can_traverse)
  if leg==null:return false
  var road:Variant=find_path.call(leg.shore,target,team)
  if not road is Array:return false
  var strategy=preload("res://scripts/ai_strategy.gd")
  var steps:=int(road.size())+ceili(float(leg.path.size())*Naval.step_duration(ship,cells)/60.)
  if strategy.packed(state,[army],steps)<.85:
   strategy.order_rations([army],steps)
   continue
  var company:=army
  if size>capacity:
   shipload(state,army)
   company=state.armies.back()
  if not Naval.embark_army(state,ship,int(company.get("id",0)),cells).is_empty():return false
  company.erase("marchMinutes")
  ship.defencePassage={"town":target.id,"ally":request.ally,"enemy":request.enemy}
  ship.path=leg.path
  ship.landing=leg.shore
  ship.clock=0.
  ship.targetKind="defence"
  return true
 return false

static func follow_relief(state:Dictionary,ship:Dictionary,cells:Array,distances:PackedInt32Array,can_traverse:Callable,find_path:Callable)->void:
 var army:Variant=Naval.cargo_army(state,ship)
 if army==null:
  ship.erase("defencePassage")
  return
 var mission:Dictionary=ship.defencePassage
 var team:=int(ship.team)
 var target:Dictionary={}
 for town:Dictionary in state.cities:
  if town.id==mission.town and town.team==mission.ally:target=town;break
 var pact:=Diplomacy.terms(state,team,mission.enemy)
 var live:bool=not target.is_empty() and pact.get("supportFor")==mission.ally and Diplomacy.at_war(state,mission.ally,mission.enemy) and Diplomacy.terms(state,team,mission.ally).get("allied",false)
 if not live and not mission.get("returning",false):
  var route:Variant=landing_route(state,ship,ship.boardingLand,cells,distances,can_traverse)
  if route==null:return
  mission.returning=true
  ship.path=route.path
  ship.landing=route.shore
 if not ship.path.is_empty():return
 var landing:Dictionary=ship.landing
 var error:=Naval.disembark_army(state,ship,landing,cells,func(_team,p):return can_traverse.call(p),func(t,p,r):Campaign.reveal(state,t,int(p.c),int(p.r),r))
 if not error.is_empty():return
 ship.erase("defencePassage")
 var road:Variant=find_path.call(army,ship.boardingLand if mission.get("returning",false) else target,team)
 if not road is Array:return
 army.path=road
 if not live or mission.get("returning",false):return
 army.reliefEnemy=mission.enemy
 army.reliefFor=mission.ally
 army.reliefTown=target.id
 army.reliefName=target.name

# Known enemies whose towns cannot be reached on foot from any own town.
static func overseas_enemies(state:Dictionary,team:int,find_path:Callable)->Array:
 var result:Array=[]
 for enemy in state.cities+state.settlers:
  if int(enemy.team)==team or not Diplomacy.at_war(state,int(enemy.team),team) or not state.explored[team].has(str(int(enemy.c))+":"+str(int(enemy.r))):continue
  if Diplomacy.terms(state,team,enemy.team).has("supportFor"):continue
  var by_land:=false
  for town in state.cities:
   if int(town.team)==team and find_path.is_valid() and find_path.call(town,enemy,team) is Array:by_land=true;break
  if not by_land:result.append(enemy)
 return result

# Detach exactly as many squads as one ship holds, so that no hull sails
# half empty.
static func shipload(state:Dictionary,army:Dictionary)->void:
 var room:=int(Naval.SHIPS.data.transport.capacity)
 var people:=Armies.units(state,army)
 if not state.has("nextArmyId"):state.nextArmyId=1
 var id:=int(state.nextArmyId);state.nextArmyId=id+1
 for i in room:people[people.size()-1-i].armyId=id
 state.armies.append({"team":army.team,"id":id,"c":army.c,"r":army.r,"path":[],"stance":"defend","xp":army.get("xp",0),"level":army.get("level",1)})

static func fleet_size(state:Dictionary,team:int,find_path:Callable)->int:
 if team<=0 or not find_path.is_valid() or overseas_enemies(state,team,find_path).is_empty():return 1
 return clampi(ceili(embarkable(state,team)/float(Naval.SHIPS.data.transport.capacity)),1,3)

static func sails(state:Dictionary,army:Dictionary,team:int)->bool:
 return int(army.team)==team and army.get("embarked")==null and not army.has("strike") and not army.has("landedFor") and not army.has("homeGuard") and not army.has("reliefFor") and not Discovery.army_has_scout(state,army)

# Squads that may leave home. A quarter of the army always stays behind.
static func embarkable(state:Dictionary,team:int)->int:
 var all:=0;var away:=0
 for army in state.armies:
  if int(army.team)!=team or Discovery.army_has_scout(state,army):continue
  var count:=Armies.units(state,army).size()
  all+=count
  if army.get("embarked")!=null or army.has("strike") or army.has("landedFor") or army.has("reliefFor"):away+=count
 return maxi(0,floori(all*.75)-away)

# A loaded ship waits for the rest of the fleet, but not for ever.
static func fleet_waits(state:Dictionary,ship:Dictionary)->bool:
 if not ship.has("loadedAt"):ship.loadedAt=state.time
 # Once the first ship has sailed, the other loaded ones follow at once.
 for other in state.ships:
  if not is_same(other,ship) and int(other.team)==int(ship.team) and other.kind=="transport" and float(other.get("hp",0))>0. and other.get("landing") is Dictionary and other.get("targetKind")=="city":return false
 var left:=embarkable(state,int(ship.team))
 if float(state.time)-float(ship.loadedAt)>=600. or left<2:return false
 # Enough men for another ship: one is being built or on its way back.
 if left>=4:return true
 for other in state.ships:
  if is_same(other,ship) or int(other.team)!=int(ship.team) or other.kind!="transport" or float(other.get("hp",0))<=0.:continue
  if other.get("cargo")==null:return true
 return false

static func invasion(state: Dictionary,ship: Dictionary,army: Dictionary,cells: Array,distances: PackedInt32Array,can_traverse: Callable,find_path: Callable) -> bool:
 if not ship.get("path",[]).is_empty():return false
 if ship.get("landing") is Dictionary:
  var landing:Dictionary=ship.landing.duplicate();var objective:Variant=null
  var targets:Array=state.get("settlers",[]) if ship.get("targetKind")=="settler" else state.get("cities",[])
  for target in targets:
   if target.get("id")==ship.get("targetCity"):objective=target;break
  var error:=Naval.disembark_army(state,ship,landing,cells,func(_team,p):return can_traverse.call(p),func(t,p,r):Campaign.reveal(state,t,int(p.c),int(p.r),r))
  if not error.is_empty():return false
  ship.erase("loadedAt")
  if objective is Dictionary and int(objective.team)!=int(army.team):
   if objective.has("economy"):
    army.landedFor=objective.id
    army.landedAt=state.time
   else:
    var route:Variant=find_path.call(army,objective,int(army.team));army.path=route if route is Array else []
  return true
 var best:Variant=null
 for target in state.get("cities",[])+state.get("settlers",[]):
  if not Diplomacy.at_war(state,int(target.team),int(ship.team)) or not state.explored[int(ship.team)].has(str(int(target.c))+":"+str(int(target.r))):continue
  if Diplomacy.terms(state,ship.team,target.team).has("supportFor"):continue
  var route:Variant=landing_route(state,ship,target,cells,distances,can_traverse)
  if route!=null and (best==null or int(route.score)<int(best.route.score)):best={"target":target,"route":route,"kind":"city" if target in state.cities else "settler"}
 if best==null:return false
 if best.kind=="city" and not Discovery.army_has_scout(state,army) and fleet_waits(state,ship):return true
 ship.path=best.route.path;ship.landing=best.route.shore;ship.targetCity=best.target.id;ship.targetKind=best.kind
 return true
