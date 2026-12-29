class_name NavalRules
extends RefCounted
const Grid=preload("res://scripts/campaign_grid.gd")
const SEA_NEIGHBORS: Array[Vector2i]=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]

# Size of each navigable basin. No diagonal connections across headlands.
# Cached by the world alongside the distance field, never stored in a save.
static func basin_sizes(cells:Array)->PackedInt32Array:
 var sizes:=PackedInt32Array()
 sizes.resize(cells.size())
 for index in cells.size():
  if cells[index].land or sizes[index]!=0:continue
  var queue:=PackedInt32Array([index])
  sizes[index]=-1
  var cursor:=0
  while cursor<queue.size():
   var at:=queue[cursor]
   cursor+=1
   var origin:=Vector2i(at%Grid.COLS,floori(float(at)/Grid.COLS))
   for delta:Vector2i in Grid.DIRECTIONS:
    var p:=origin+delta
    if p.x<0 or p.x>=Grid.COLS or p.y<0 or p.y>=Grid.ROWS:continue
    var next:=p.y*Grid.COLS+p.x
    if next>=cells.size() or sizes[next]!=0 or cells[next].land:continue
    sizes[next]=-1
    queue.append(next)
  for member in queue:sizes[member]=queue.size()
 return sizes

static func basin_at(sizes:PackedInt32Array,tile:Vector2i)->int:
 var biggest:=0
 for delta:Vector2i in Grid.DIRECTIONS:
  var p:=tile+delta
  if p.x<0 or p.x>=Grid.COLS or p.y<0 or p.y>=Grid.ROWS:continue
  var index:=p.y*Grid.COLS+p.x
  if index<sizes.size():biggest=maxi(biggest,sizes[index])
 return biggest

static func sea_distances(cells: Array) -> PackedInt32Array:
 var result:=PackedInt32Array();result.resize(cells.size());result.fill(65535)
 var queue:=PackedInt32Array()
 for i in cells.size():
  if cells[i].land:result[i]=0;queue.append(i)
 var cursor:=0
 while cursor<queue.size():
  var index:=queue[cursor];cursor+=1
  var c:=index%Grid.COLS;var r:=floori(float(index)/Grid.COLS)
  for d in SEA_NEIGHBORS:
   var x:=c+d.x;var z:=r+d.y
   if x<0 or x>=Grid.COLS or z<0 or z>=Grid.ROWS:continue
   var neighbor:=z*Grid.COLS+x
   if result[neighbor]<=result[index]+1:continue
   result[neighbor]=result[index]+1;queue.append(neighbor)
 return result

static func sea_allowed(cells: Array,distances: PackedInt32Array,known: Array,p: Vector2i,merchant:=false) -> bool:
 if p.x<0 or p.x>=Grid.COLS or p.y<0 or p.y>=Grid.ROWS:return false
 var index:=p.y*Grid.COLS+p.x
 # Early merchant dugouts are restricted to navigable rivers between docks.
 if cells[index].land:
  return ("shipbuilding" in known or (merchant and "fishing" in known)) and cells[index].get("river",false) and float(cells[index].get("riverWidth",0))>=6.
 if "shipbuilding" not in known:return false
 return "ocean_sailing" in known or distances[index]<=(2 if "navigation" in known else 1)

static func flows_to(source:Dictionary,tile:Vector2i) -> bool:
 var to:Variant=source.get("riverTo")
 return to is Dictionary and int(to.c)==tile.x and int(to.r)==tile.y

# Two neighbouring river tiles can belong to distinct catchments. Sail
# between them only through an actual reach. Older maps may lack drainage.
static func channel_link(a:Dictionary,b:Dictionary,here:Vector2i,there:Vector2i) -> bool:
 if not a.land and not b.land:return true
 if not a.has("riverTo") and not b.has("riverTo"):return true
 return flows_to(a,there) or flows_to(b,here)

static func sea_path(cells: Array,distances: PackedInt32Array,known: Array,start: Vector2i,goal: Vector2i,merchant:=false) -> Variant:
 if merchant and not sea_allowed(cells,distances,known,start,true):return null
 if not sea_allowed(cells,distances,known,goal,merchant):return null
 return sea_routes(cells,distances,known,start,{goal:true},merchant).get(goal)

# The passenger desk checks several ships and landing places. It is the
# same channel search as a fleet order, performed once per departure point.
static func sea_routes(cells:Array,distances:PackedInt32Array,known:Array,start:Vector2i,goals:Dictionary,merchant:=false)->Dictionary:
 var routes:={}
 if goals.is_empty():return routes
 if start.x<0 or start.y<0 or start.x>=Grid.COLS or start.y>=Grid.ROWS:return routes
 var first:=start.y*Grid.COLS+start.x
 if first>=cells.size():return routes
 var queue:=PackedInt32Array([first])
 var previous:=PackedInt32Array()
 previous.resize(cells.size())
 previous.fill(-2)
 previous[first]=-1
 var cursor:=0
 while cursor<queue.size():
  var index:=queue[cursor];cursor+=1
  var here:=Vector2i(index%Grid.COLS,floori(float(index)/Grid.COLS))
  if goals.has(here):
   var path: Array=[]
   var back:=index
   while back!=first:
    path.append({"c":back%Grid.COLS,"r":floori(float(back)/Grid.COLS)})
    back=previous[back]
   path.reverse()
   routes[here]=path
   if routes.size()==goals.size():break
  for d:Vector2i in Grid.DIRECTIONS:
   var p:=here+d
   if p.x<0 or p.x>=Grid.COLS or p.y<0 or p.y>=Grid.ROWS:continue
   var next:=p.y*Grid.COLS+p.x
   if next>=previous.size() or previous[next]!=-2:continue
   if not sea_allowed(cells,distances,known,p,merchant):
    previous[next]=-3
    continue
   if not channel_link(cells[index],cells[next],here,p):continue
   previous[next]=index;queue.append(next)
 return routes

# A river landing must connect to another navigable reach. The detail
# placement check still verifies that the pier has dry access and wet piles.
static func river_landing(cells:Array,at:Vector2i)->bool:
 if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:return false
 var cell:Dictionary=cells[at.y*Grid.COLS+at.x]
 if not cell.land or not cell.get("river",false) or float(cell.get("riverWidth",0))<6.:return false
 for step:Vector2i in Grid.DIRECTIONS:
  var next:=at+step
  if next.x<0 or next.y<0 or next.x>=Grid.COLS or next.y>=Grid.ROWS:continue
  var other:Dictionary=cells[next.y*Grid.COLS+next.x]
  if not other.land or not other.get("river",false) or float(other.get("riverWidth",0))<6.:continue
  if channel_link(cell,other,at,next):return true
 return false

static func harbor_exit(cells: Array,distances: PackedInt32Array,known: Array,at: Vector2i,merchant:=false) -> Variant:
 if merchant and river_landing(cells,at) and sea_allowed(cells,distances,known,at,true):
  return {"c":at.x,"r":at.y}
 for delta in SEA_NEIGHBORS:
  var p:=at+delta
  if sea_allowed(cells,distances,known,p,merchant):return {"c":p.x,"r":p.y}
 return null

static func near(a: Dictionary,b: Dictionary) -> bool:
 return maxi(absi(int(a.c)-int(b.c)),absi(int(a.r)-int(b.r)))<=1

static func embark_settler(state: Dictionary,ship: Dictionary,requested:Variant=null) -> String:
 if ship.get("kind","")!="transport" or ship.get("cargo")!=null or ship.has("passageId"):return "An empty transport ship is needed."
 if not ship.get("path",[]).is_empty():return "Stop the ship before loading."
 var settler: Variant=null
 for candidate in state.get("settlers",[]):
  if requested!=null and not is_same(candidate,requested):continue
  if candidate.team==ship.team and candidate.get("embarked")==null and near(candidate,ship) and candidate.get("path",[]).is_empty():settler=candidate;break
 if settler==null:return "The settler must stand on the shore next to the ship."
 settler.embarked=ship.id;settler.landed=false;settler.path=[];settler.localTarget=null
 ship.cargo={"kind":"settler","id":settler.id}
 return ""

static func disembark_settler(state: Dictionary,ship: Dictionary,p: Dictionary,cells: Array,can_traverse: Callable,reveal: Callable=Callable()) -> String:
 var cargo: Variant=ship.get("cargo")
 if cargo==null:return "The ship is empty."
 var c:=int(p.c);var r:=int(p.r)
 var cell: Variant=cells[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else null
 if not ship.get("path",[]).is_empty() or cell==null or not cell.land or cell.get("mountain",false) or not near(ship,p) or not can_traverse.call(ship.team,p):
  return "To land, choose a reachable land tile next to the stopped ship."
 var settler: Variant=null
 if cargo.get("kind","")=="settler":
  for candidate in state.get("settlers",[]):
   if candidate.id==cargo.id:settler=candidate;break
 if settler==null:return "No passenger was found."
 settler.c=c;settler.r=r;settler.path=[];settler.embarked=null;settler.landed=false;settler.x=0;settler.z=0;settler.travelClock=0
 ship.cargo=null;ship.landing=null;ship.targetCity=null;ship.targetKind=null
 if reveal.is_valid():reveal.call(ship.team,p,2)
 return ""

# Movement and settler transport only; ship combat, upgrades and army cargo are
# handled separately when the corresponding game systems are connected.
static func step_duration(ship:Dictionary,cells:Array)->float:
 var base:=float(SHIPS.data.get(ship.get("kind",""),{}).get("seconds",3.))
 if ship.get("path",[]).is_empty():return base
 var tile:Dictionary=ship.path[0]
 var index:=int(tile.r)*Grid.COLS+int(tile.c)
 return base*1.2 if index>=0 and index<cells.size() and cells[index].get("ecotype")=="reef" else base

static func advance_ship_movement(state: Dictionary,ship: Dictionary,cells: Array,distances: PackedInt32Array,dt: float) -> void:
 if float(ship.get("hp",0))<=0:return
 ship.clock=float(ship.get("clock",0))+dt
 ship.cool=maxf(0.0,float(ship.get("cool",0))-dt)
 var known: Array=state.research[int(ship.team)].known
 var steps:=0
 while steps<100:
  if ship.path.is_empty():
   ship.clock=0.;break
  var next: Dictionary=ship.path[0]
  var seconds:=step_duration(ship,cells)
  if ship.clock+1e-8<seconds:break
  ship.clock=maxf(0.,ship.clock-seconds);steps+=1
  if sea_allowed(cells,distances,known,Vector2i(int(next.c),int(next.r))):
   ship.heading=atan2((float(next.c)-float(ship.c))*225.,(float(next.r)-float(ship.r))*195.)
   ship.c=next.c;ship.r=next.r;ship.path.pop_front()
  else:ship.path=[]
 var cargo: Variant=ship.get("cargo")
 if cargo is Dictionary and cargo.get("kind","")=="settler":
  for settler in state.get("settlers",[]):
   if settler.id==cargo.id:settler.c=ship.c;settler.r=ship.r;break

const District=preload("res://scripts/district_context.gd")
const SHIPS=preload("res://data/ships.json")
const Recruitment=preload("res://scripts/military_recruitment.gd")
const Economy=preload("res://scripts/economy_rules.gd")

# Keep the stable hull IDs used in orders, save games, costs and combat.
# Late rigs follow the same technology that raises hull strength in tick_fleet.
static func fleet_era(state:Dictionary,team:int)->int:
 var ages:Array=state.get("ages",[])
 var age:=int(ages[team]) if team>=0 and team<ages.size() else 0
 if age<5:return age
 if team>=state.get("research",[]).size():return 4
 return mini(age,maxi(4,Bonuses.upgrade_level(state,team)))

static func vessel_title(kind:String,age:int)->String:
 if age>=5:
  match kind:
   "dispatch":return TranslationServer.translate("Patrol cutter") if age>=6 else TranslationServer.translate("Steam cutter")
   "warship":return TranslationServer.translate("Corvette") if age>=6 else TranslationServer.translate("Gunboat")
   "ram_galley":return TranslationServer.translate("Frigate") if age>=6 else TranslationServer.translate("Ironclad")
 return TranslationServer.translate(SHIPS.data.get(kind,{}).get("name",kind))

static func queue_ship(state: Dictionary,city: Dictionary,kind: String,grade: String,cells: Array,distances: PackedInt32Array,slip:Dictionary={}) -> Dictionary:
 var definition: Dictionary=SHIPS.data.get(kind,{})
 if definition.is_empty():return {"error":"Unknown ship."}
 if not Recruitment.GRADES.has(grade):return {"error":"Unknown equipment level."}
 var team:=int(city.team);var stock: Dictionary=city.economy.realms[team].resources
 var cost:=Recruitment.troop_cost(definition,grade)
 if "shipbuilding" not in state.research[team].known:return {"error":"Research shipbuilding."}
 if kind=="ram_galley" and ("iron" not in state.research[team].known or "navigation" not in state.research[team].known):return {"error":TranslationServer.translate("Research iron and navigation.")}
 var harbor_context: Variant=null;var yard:Dictionary={};var exit: Variant=null
 for ctx in District.contexts(city):
  if not slip.is_empty() and (int(slip.c)!=int(ctx.c) or int(slip.r)!=int(ctx.r)):continue
  for building in ctx.economy.buildings:
   if not slip.is_empty() and (not is_equal_approx(float(building.x),float(slip.x)) or not is_equal_approx(float(building.z),float(slip.z))):continue
   if building.type!="harbor" and not (kind=="fishing_boat" and building.type=="fisher"):continue
   if not building.get("ready",false) or building.get("disabled",false) or float(building.get("hp",0))<=0:continue
   var candidate: Variant=harbor_exit(cells,distances,state.research[team].known,Vector2i(int(ctx.c),int(ctx.r)))
   if candidate!=null:harbor_context=ctx;yard=building;exit=candidate;break
  if harbor_context!=null:break
 if exit==null:return {"error":"A fishing boat needs a working fisher's hut or harbour by the sea." if kind=="fishing_boat" else "A finished coastal harbour is needed."}
 if not city.has("training"):city.training=[]
 if city.training.size()>=4:return {"error":"The work queue is full."}
 if not Economy.can_afford(stock,cost):return {"error":"There are not enough materials for the ship."}
 Economy.spend_resources(stock,cost)
 var job={"kind":kind,"grade":grade,"paidCost":cost,"ship":true,"team":team,"harbor":{"c":harbor_context.c,"r":harbor_context.r,"type":yard.type,"x":yard.get("x",0),"z":yard.get("z",0)},"total":float(definition.time)*Economy.tempo_factor(state),"progress":0,"assigned":0,"efficiency":0}
 job.hullEra=fleet_era(state,team)
 city.training.append(job);return {"queued":job}

static func finish_ship(state: Dictionary,city: Dictionary,job: Dictionary,cells: Array,distances: PackedInt32Array) -> bool:
 var team:=int(city.team);var exit: Variant=harbor_exit(cells,distances,state.research[team].known,Vector2i(int(job.harbor.c),int(job.harbor.r)))
 if exit==null:job.status="No harbour exit";return false
 if not state.has("ships"):state.ships=[]
 if not state.has("nextShip"):state.nextShip=0
 var grade: String=job.get("grade","standard");var hp: float=SHIPS.data[job.kind].hp*Recruitment.GRADES.get(grade,Recruitment.GRADES.standard).strength
 state.ships.append({"id":state.nextShip,"kind":job.kind,"team":team,"c":exit.c,"r":exit.r,"grade":grade,"homeCity":{"c":city.c,"r":city.r},"homeBerth":job.harbor.duplicate(),"hp":hp,"path":[],"clock":0,"cool":0,"cargo":null})
 state.nextShip=int(state.nextShip)+1;return true

const Army=preload("res://scripts/army_experience.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Bonuses=preload("res://scripts/production_bonuses.gd")

static func cargo_army(state: Dictionary,ship: Dictionary) -> Variant:
 var cargo: Variant=ship.get("cargo")
 if not cargo is Dictionary or cargo.get("kind")!="army":return null
 for army in state.get("armies",[]):
  if int(army.team)==int(ship.team) and int(army.get("id",0))==int(cargo.get("armyId",0)):return army
 return null

# Companions fight as individual squads but are never copied into units.
# Party IDs belong to the player's army namespace and may collide with AI IDs.
static func companions(state:Dictionary,army:Dictionary)->Array:
 var result:=[]
 if int(army.team)!=0:return result
 for hero:Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
  if int(hero.get("party",-1))==int(army.get("id",0)):result.append(hero)
 return result

static func _move_party(state:Dictionary,army:Dictionary,at:Dictionary)->void:
 army.c=at.c;army.r=at.r
 for hero:Dictionary in companions(state,army):
  hero.c=at.c;hero.r=at.r
  if at.get("kind")=="transport":hero.aboardShip=at.id
  else:hero.erase("aboardShip")

static func _castaway(hero:Dictionary)->void:
 hero.erase("aboardShip")
 hero.erase("party")
 hero.path=[];hero.progress=0.
 hero.passage={"phase":"rescue","team":0,"ship":-1,"fare":0,"eta":0.,"fromName":"","toName":""}

# Eliminated realms may remove whole fleets, bypassing normal ship combat.
# Recover the hero at the last real position rather than at the capital.
static func validate_passenger(state:Dictionary,army:Dictionary,hero:Dictionary)->bool:
 for ship:Dictionary in state.get("ships",[]):
  if army.get("embarked")==null:break
  if int(ship.id)!=int(army.embarked) or int(ship.team)!=int(army.team):continue
  if float(ship.get("hp",0.))<=0. or not is_same(cargo_army(state,ship),army):break
  hero.aboardShip=ship.id
  hero.c=ship.c;hero.r=ship.r
  hero.path=[];hero.progress=0.
  return true
 _castaway(hero)
 return false

static func embark_army(state: Dictionary,ship: Dictionary,army_id: int,cells: Array) -> String:
 if ship.get("kind","")!="transport" or ship.get("cargo")!=null or ship.has("passageId"):return "An empty transport ship is needed."
 if not ship.get("path",[]).is_empty():return "Stop the ship before loading."
 var army: Variant=null
 for candidate in state.get("armies",[]):
  if int(candidate.team)==int(ship.team) and int(candidate.get("id",0))==army_id:army=candidate;break
 var units: Array=[]
 if army!=null:
  for unit in state.get("units",[]):
   if int(unit.team)==int(army.team) and float(unit.get("hp",0))>0 and not Army.is_garrisoned(unit) and int(unit.get("armyId",0))==int(army.get("id",0)):units.append(unit)
 var on_land:=false
 if army!=null:
  var c:=int(army.c);var r:=int(army.r)
  on_land=c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS and cells[r*Grid.COLS+c].land
 if army==null or army.get("embarked")!=null or not near(ship,army) or not on_land or not army.get("path",[]).is_empty() or units.is_empty():return "The chosen army must stand on the shore next to the ship."
 var party:=companions(state,army)
 if units.size()+party.size()>int(SHIPS.data.transport.capacity):
  if party.is_empty():return "The ship holds up to 6 squads."
  return TranslationServer.translate("The ship holds six squads including accompanying heroes.","player_hero")
 for hero:Dictionary in party:
  if hero.has("passage") or int(hero.c)!=int(army.c) or int(hero.r)!=int(army.r):
   return TranslationServer.translate("Wait for the accompanying heroes at the shore.","player_hero")
 if state.get("battle")!=null:return "Finish the battle first."
 army.erase("boardingShip")
 army.embarked=ship.id;army.path=[];army.autoExplore=bool(army.get("autoExplore",false))
 ship.cargo={"kind":"army","team":ship.team,"armyId":int(army.get("id",0))};ship.boardingLand={"c":army.c,"r":army.r}
 if not party.is_empty():_move_party(state,army,ship)
 return ""

static func disembark_army(state: Dictionary,ship: Dictionary,p: Dictionary,cells: Array,can_traverse: Callable,reveal: Callable=Callable()) -> String:
 if ship.get("cargo")==null:return "The ship is empty."
 var c:=int(p.c);var r:=int(p.r);var cell: Variant=cells[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else null
 if not ship.get("path",[]).is_empty() or cell==null or not cell.land or cell.get("mountain",false) or not near(ship,p) or not can_traverse.call(ship.team,p):return "To land, choose a reachable land tile next to the stopped ship."
 var army: Variant=cargo_army(state,ship)
 if army==null:return "No passenger was found."
 _move_party(state,army,p);army.path=[];army.embarked=null;army.landed=false;army.x=0;army.z=0;army.travelClock=0
 ship.cargo=null;ship.landing=null;ship.targetCity=null;ship.targetKind=null
 if reveal.is_valid():reveal.call(ship.team,p,2)
 return ""

static func sink(state: Dictionary,ship: Dictionary) -> void:
 var cargo: Variant=ship.get("cargo")
 if cargo is Dictionary and cargo.get("kind")=="army":
  var army: Variant=cargo_army(state,ship)
  if army!=null:
   for unit in state.get("units",[]):
    if int(unit.team)==int(army.team) and float(unit.get("hp",0))>0 and not Army.is_garrisoned(unit) and int(unit.get("armyId",0))==int(army.get("id",0)):unit.hp=0
   _move_party(state,army,ship)
   for hero:Dictionary in companions(state,army):_castaway(hero)
   army.embarked=null;army.path=[]
 elif cargo is Dictionary and cargo.get("kind")=="settler":
  for settler in state.get("settlers",[]).duplicate():
   if settler.id==cargo.id:state.settlers.erase(settler)
 ship.erase("passageId")
 ship.cargo=null;ship.path=[];ship.hp=0

static func return_fishing_boat(state:Dictionary,ship:Dictionary,tile:Vector2i,cells:Array,distances:PackedInt32Array)->String:
 var known:Array=state.research[int(ship.team)].known
 for city:Dictionary in state.get("cities",[]):
  if int(city.team)!=int(ship.team):continue
  for ctx:Dictionary in District.contexts(city):
   if Vector2i(ctx.c,ctx.r)!=tile:continue
   for b:Dictionary in ctx.economy.buildings:
    var fish_pier:bool=b.type=="dock" and b.get("specialty","")=="fish" and preload("res://scripts/port_operations.gd").depth(b)>=.35
    if (b.type not in ["fisher","harbor"] and not fish_pier) or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
    var exit:Variant=harbor_exit(cells,distances,known,tile)
    if exit==null:continue
    var path:Variant=sea_path(cells,distances,known,Vector2i(ship.c,ship.r),Vector2i(exit.c,exit.r))
    if path==null:continue
    ship.homeCity={"c":city.c,"r":city.r};ship.homeBerth={"c":tile.x,"r":tile.y,"type":b.type,"x":b.x,"z":b.z}
    ship.path=path;ship.fishingTrip={"c":exit.c,"r":exit.r,"returning":true,"moor":true};return ""
 return "Choose a coastal town of yours with a working harbour or fisher's hut."

static func fishing_tick(state:Dictionary,ship:Dictionary,cells:Array,distances:PackedInt32Array,dt:float)->void:
 var trip:Dictionary=ship.get("fishingTrip",{})
 if trip.is_empty() or not ship.path.is_empty():return
 var here:=Vector2i(ship.c,ship.r)
 var known:Array=state.research[int(ship.team)].known
 var bank:=Vector2i(trip.c,trip.r)
 var berth:Dictionary=ship.homeBerth
 var exit:Variant=harbor_exit(cells,distances,known,Vector2i(berth.c,berth.r))
 if exit==null:return
 var home:=Vector2i(exit.c,exit.r)
 if trip.get("returning",false):
  if here!=home:return
  for city in state.get("cities",[]):
   if int(city.team)!=int(ship.team) or city.c!=ship.homeCity.c or city.r!=ship.homeCity.r:continue
   var stock:Dictionary=city.economy.realms[int(ship.team)].resources
   var working:=false
   for ctx in District.contexts(city):
    if ctx.c!=berth.c or ctx.r!=berth.r:continue
    for b in ctx.economy.buildings:
     if b.type!=berth.get("type","harbor") or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
     if berth.has("x") and (not is_equal_approx(float(b.get("x",0)),float(berth.x)) or not is_equal_approx(float(b.get("z",0)),float(berth.z))):continue
     working=true;break
   if not working:return
   stock.fish=float(stock.get("fish",0))+float(ship.get("holdFish",0))
   ship.holdFish=0.0
   if trip.get("moor",false):ship.erase("fishingTrip");return
   var next:Variant=sea_path(cells,distances,known,here,bank)
   if next==null:ship.erase("fishingTrip");return
   ship.path=next;trip.returning=false;trip.work=0.0;return
  return
 if here!=bank:return
 trip.work=float(trip.get("work",0.0))+dt
 var age:int=state.ages[ship.team] if state.has("ages") else 1
 if trip.work<(9. if age>=4 else 12. if age>=3 else 22.):return
 var cell:Dictionary=cells[bank.y*Grid.COLS+bank.x]
 var capacity:=float(SHIPS.data.fishing_boat.capacity)
 var wary:=Fishery.bank_resident(cell,int(state.get("seed",0)))=="kelpie" and posmod(floori(float(state.time)/90.0),2)==0
 if wary:capacity*=.5
 var amount:=Fishery.take_catch(state,cell,maxf(0,capacity-float(ship.get("holdFish",0))))
 ship.holdFish=float(ship.get("holdFish",0))+amount
 if ship.holdFish<=0:
  trip.work=0.0;return
 var back:Variant=sea_path(cells,distances,known,here,home)
 if back!=null:ship.path=back;trip.returning=true;trip.work=0.0

static func tick_fleet(state: Dictionary,cells: Array,distances: PackedInt32Array,dt: float) -> void:
 for ship in state.get("ships",[]):
  if float(ship.get("hp",0))<=0:continue
  var level:=Bonuses.upgrade_level(state,int(ship.team));var old:=int(ship.get("upgrade",0))
  var grade: String=ship.get("grade","standard");var strength: float=Recruitment.GRADES.get(grade,Recruitment.GRADES.standard).strength
  var definition: Dictionary=SHIPS.data[ship.kind]
  if level>old:ship.hp=float(ship.hp)+(level-old)*float(definition.hp)*0.15*strength
  ship.upgrade=level;ship.maxHp=float(definition.hp)*strength*(1+level*0.15)
  advance_ship_movement(state,ship,cells,distances,dt)
  preload("res://scripts/port_operations.gd").repair(state,ship,dt)
  if ship.kind=="fishing_boat":
   fishing_tick(state,ship,cells,distances,dt);continue
  var passenger: Variant=cargo_army(state,ship)
  if passenger!=null:_move_party(state,passenger,ship)
  var foe: Dictionary={}
  for enemy in state.ships:
   if Diplomacy.at_war(state,int(enemy.team),int(ship.team)) and float(enemy.get("hp",0))>0 and near(ship,enemy):foe=enemy;break
  if not foe.is_empty() and float(ship.cool)==0:
   foe.hp=maxf(0,float(foe.hp)-float(definition.damage)*strength*(1+level*0.2))
   ship.cool=2;ship.attackAt=state.time;foe.hitAt=state.time
   if float(foe.hp)<=0:sink(state,foe)
