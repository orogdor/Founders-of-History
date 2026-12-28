class_name WorldRoads
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Access=preload("res://scripts/market_access.gd")
const THRESHOLDS: Array[float]=[12.0,25.0,60.0,120.0]
const SPEEDS: Array[float]=[1.0,1.2,1.35,1.5,1.65]
const OFFSETS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const REVIEW_SECONDS:=180.0
const RECENT_SECONDS:=REVIEW_SECONDS*3.0
const WORK_GAIN:=8.0

# Permanent work on a fully paved trade road, in addition to the crew's
# normal stone bill. A road crossing the border benefits both sides. The
# improvements stay with the segment when it changes owner.
const SURFACING:=[
 {"age":3,"tech":"city_trade","materials":{"cutstone":2.}},
 {"age":4,"tech":"postal_relays","materials":{"cutstone":2.,"plank":2.}},
 {"age":5,"tech":"steam_engine","materials":{"cutstone":2.,"steel":1.,"machines":1.}},
 {"age":6,"tech":"motorway_networks","materials":{"steel":2.,"machines":1.,"fuel":2.}},
]
const ROAD_BONUS:=[0.,.04,.07,.10,.14]
const STORE_MINIMUM:={"cutstone":5.,"plank":20.,"steel":12.,"machines":10.,"fuel":12.}

# Merchants must be on the actual tile of a staffed inn. A district's
# overnight stay is still accounted for by its parent town.
static func rest_stop(city:Dictionary,cargo:Dictionary)->bool:
 if city.get("besieged",false) or city.get("tradeDisabled",false):return false
 var place:Dictionary=city
 if int(city.c)!=int(cargo.c) or int(city.r)!=int(cargo.r):
  place=city.get("districts",{}).get("%d:%d"%[int(cargo.c),int(cargo.r)],{})
 if place.is_empty() or place.get("besieged",false) or place.get("tradeDisabled",false):return false
 if place.get("team",city.get("team"))!=city.get("team"):return false
 for building:Dictionary in place.get("economy",{}).get("buildings",[]):
  if building.type not in ["taberna","inn","hotel"] or building.get("shopClosed",false):continue
  if building.get("team",city.get("team"))==city.get("team") and Access.open(building):return true
 return false

static func road_key(a: Dictionary,b: Dictionary) -> String:
 var x:=int(a.r)*Grid.COLS+int(a.c);var y:=int(b.r)*Grid.COLS+int(b.c)
 return str(mini(x,y))+":"+str(maxi(x,y))

static func road_level(heat: float) -> int:
 return 4 if heat>=120 else (3 if heat>=60 else (2 if heat>=25 else (1 if heat>=12 else 0)))

static func age_traffic(heat: float,elapsed: float) -> float:
 Aside.breathe()
 var h:=clampf(heat,0,150);var time:=maxf(0,elapsed)
 while time>0 and h>0:
  var level:=road_level(h)
  var rate: float=[0.004,0.0035,0.0018,0.0007,0.0002][level]
  var floor_value: float=[0.0,12.0,25.0,60.0,120.0][level]
  if level==0:return maxf(0,h-rate*time)
  var step:=maxf(0,(h-floor_value)/rate)
  if step>=time:h-=rate*time;break
  h=floor_value-0.00001;time-=step
 return 0.0 if h<0.02 else h

static func road_strength(state: Dictionary,a: Dictionary,b: Dictionary,now: float) -> float:
 var edge: Variant=state.get("worldRoads",{}).get(road_key(a,b))
 return age_traffic(float(edge.heat),now-float(edge.last)) if edge!=null else 0.0

static func road_boost(state: Dictionary,a: Dictionary,b: Dictionary,now: float) -> float:
 var key:=road_key(a,b)
 if state.get("portRoads",{}).has(key):return 1.8
 var edge:Dictionary=state.get("worldRoads",{}).get(key,{})
 if edge.is_empty():return SPEEDS[0]
 var level:=road_level(age_traffic(float(edge.heat),now-float(edge.last)))
 if level<4:return SPEEDS[level]
 return SPEEDS[level]+ROAD_BONUS[clampi(int(edge.get("surfaceGrade",0)),0,SURFACING.size())]

# Separate freight from ordinary movement and road wear. Quote the same
# hazard-adjusted travel time when choosing a route and when crossing it.
static func freight_boost(state:Dictionary,a:Dictionary,b:Dictionary,now:float,team:int,planning:=false)->float:
 var speed:=road_boost(state,a,b,now)
 if not state.has("mythicWorld"):return speed
 return speed*preload("res://scripts/mythic_frontier.gd").road_factor(state,b,team,now,planning)

static func record_step(state: Dictionary,a: Dictionary,b: Dictionary,kind: String,now: float) -> void:
 if absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))!=1:return
 if not state.has("worldRoads"):state.worldRoads={}
 var key:=road_key(a,b);var edge: Variant=state.worldRoads.get(key)
 var previous:=age_traffic(float(edge.heat),now-float(edge.last)) if edge!=null else 0.0
 var amount:=WORK_GAIN if kind=="roadworks" else (5.5 if kind=="caravan" else (2.5 if kind=="settler" else (3.0 if kind=="builder" else 3.5)))
 var next:=clampf(previous+amount,0,150)
 if edge==null:
  edge={"lastPass":now}
  state.worldRoads[key]=edge
 if kind!="roadworks":edge.lastPass=now
 if kind=="caravan":edge.lastFreight=now
 edge.heat=next
 edge.last=now
 if road_level(previous)!=road_level(next):state.roadRevision=int(state.get("roadRevision",0))+1

# Only recent journeys justify public work. Seasonal decay and the crew's
# own repairs must not keep an abandoned road on the public payroll.
static func traffic(state:Dictionary,point:Dictionary,now:float)->Dictionary:
 var busy:=0.
 var freight:=0
 var links:=0
 for offset:Vector2i in OFFSETS:
  var at:=Vector2i(int(point.c),int(point.r))+offset
  if not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(at):continue
  var other:={"c":at.x,"r":at.y}
  var key:=road_key(point,other)
  var edge:Dictionary=state.get("worldRoads",{}).get(key,{})
  if edge.is_empty() or now-float(edge.get("lastPass",edge.last))>RECENT_SECONDS:continue
  var use:=age_traffic(float(edge.heat),now-float(edge.last))
  if use<=0.:continue
  busy+=use
  links+=1
  if now-float(edge.get("lastFreight",-INF))<=RECENT_SECONDS:freight+=1
 return {"use":busy,"links":links,"freight":freight}

# Calculate once per crew search, outside the hot movement path. Use the
# best affordable local treatment, never downgrade an existing segment.
static func surface_grade(state:Dictionary,city:Dictionary)->int:
 var team:=int(city.team)
 var age:=int(state.ages[team])
 if age<3 or team>=state.get("research",[]).size():return 0
 var known:Variant=state.research[team].get("known",[])
 var stock:Dictionary=city.economy.realms[team].resources
 for i in range(SURFACING.size()-1,-1,-1):
  var course:Dictionary=SURFACING[i]
  if age<int(course.age) or course.tech not in known:continue
  var affordable:=true
  for key:String in course.materials:
   var reserve:=maxf(float(STORE_MINIMUM[key]),float(city.get("transitionReserve",{}).get(key,0)))
   if float(stock.get(key,0))-float(course.materials[key])<reserve:
    affordable=false
    break
  if affordable:return i+1
 return 0

# A crew may work one link farther along a road to a neighbouring district.
# Bronze crews can build a trunk route. Iron crews can finish a paved road.
static func repair_job(state:Dictionary,city:Dictionary,ctx:Dictionary,now:float,worked:Dictionary={})->Dictionary:
 Aside.breathe()
 var best:={}
 var score:=0.
 var level:=3 if int(state.ages[city.team])==1 else 4
 var available_grade:=-1
 var sources:=[ctx]
 var streets:Dictionary=state.get("worldRoads",{})
 for offset:Vector2i in OFFSETS:
  var at:=Vector2i(int(ctx.c),int(ctx.r))+offset
  var neighbour:Dictionary=city if at==Vector2i(city.c,city.r) else city.get("districts",{}).get("%d:%d"%[at.x,at.y],{})
  if not neighbour.is_empty() and road_strength(state,ctx,neighbour,now)>=THRESHOLDS[0]:sources.append(neighbour)
 for source:Dictionary in sources:
  for offset:Vector2i in OFFSETS:
   var at:=Vector2i(int(source.c),int(source.r))+offset
   if not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(at):continue
   var point:={"c":at.x,"r":at.y}
   var key:=road_key(source,point)
   if worked.has(key) or not streets.has(key) or state.get("portRoads",{}).has(key):continue
   var edge:Dictionary=streets[key]
   if now-float(edge.get("lastPass",edge.last))>RECENT_SECONDS:continue
   var use:=age_traffic(float(edge.heat),now-float(edge.last))
   if use<=0.:continue
   var recent_freight:=now-float(edge.get("lastFreight",-INF))<=RECENT_SECONDS
   var grade:=0
   if road_level(use)>=level:
    if level<4 or not recent_freight:continue
    if available_grade<0:available_grade=surface_grade(state,city)
    if available_grade<=int(edge.get("surfaceGrade",0)):continue
    grade=available_grade
   var priority:=use
   if recent_freight:priority+=75.
   if road_level(use+WORK_GAIN)>road_level(use):priority+=12.
   if priority>score:
    best={"start":source,"end":point,"key":key,"grade":grade}
    score=priority
 return best

static func needs_crew(state:Dictionary,city:Dictionary,workshop:Dictionary)->bool:
 if city.get("besieged",false) or not state.has("worldRoads"):return false
 var now:=float(state.get("time",0))
 for ctx:Dictionary in [city]+city.get("districts",{}).values():
  if ctx.economy.buildings.any(func(b):return is_same(b,workshop)):
   return not repair_job(state,city,ctx,now).is_empty()
 return false

# Road crews improve an existing link beside the workshop. Pick the most
# travelled unfinished road first, without creating paths across open land.
static func maintain(state:Dictionary,city:Dictionary)->int:
 Aside.breathe()
 if int(state.ages[city.team])<1 or city.get("besieged",false):return 0
 var now:=float(state.time)
 if now<float(city.get("roadCrewReview",0.)):return 0
 city.roadCrewReview=now+REVIEW_SECONDS
 var stock:Dictionary=city.economy.realms[city.team].resources
 var repaired:=0
 var worked:={}
 for ctx:Dictionary in [city]+city.get("districts",{}).values():
  if float(stock.get("stone",0))<maxf(16.,1.+float(city.get("transitionReserve",{}).get("stone",0))):break
  for b:Dictionary in ctx.economy.buildings:
   if b.type!="road_depot" or b.get("virtual",false) or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0. or float(b.get("assigned",0))<.5:continue
   var best:=repair_job(state,city,ctx,now,worked)
   if best.is_empty():continue
   stock.stone-=1.
   if best.grade>0:
    var materials:Dictionary=SURFACING[best.grade-1].materials
    for key:String in materials:stock[key]-=materials[key]
    state.worldRoads[best.key].surfaceGrade=best.grade
    state.roadRevision=int(state.get("roadRevision",0))+1
   record_step(state,best.start,best.end,"roadworks",now)
   worked[best.key]=true
   b.lastRoadSegment=best.key
   b.lastRoadRepair=now
   city.roadRepairs=int(city.get("roadRepairs",0))+1
   repaired+=1
   break
 return repaired

static func decay(state: Dictionary,dt: float) -> void:
 Aside.breathe()
 state.roadDecayClock=float(state.get("roadDecayClock",0))+dt
 if state.roadDecayClock<30:return
 state.roadDecayClock=fmod(float(state.roadDecayClock),30.0)
 for key in state.get("worldRoads",{}).keys():
  var edge: Dictionary=state.worldRoads[key]
  if not edge.has("lastPass"):edge.lastPass=edge.last
  var next:=age_traffic(float(edge.heat),float(state.get("time",0))-float(edge.last))
  var changed:=road_level(float(edge.heat))!=road_level(next)
  if next<=0:state.worldRoads.erase(key)
  else:edge.heat=next;edge.last=state.time
  if changed:state.roadRevision=int(state.get("roadRevision",0))+1

# The atlas uses connected splines: a road bends gently and follows its
# adjacent road at each junction, while its strategic endpoints stay fixed.
static func visual_network(state: Dictionary,explored: Dictionary,reveal_all: bool) -> Array:
 Aside.breathe()
 var edges: Array=[];var connections: Dictionary={}
 var network:Dictionary=state.get("worldRoads",{}).duplicate()
 for key:String in state.get("portRoads",{}):
  if not network.has(key):network[key]={"heat":0.,"last":state.time}
 for key in network:
  var parts:=str(key).split(":")
  if parts.size()!=2:continue
  var a:=int(parts[0]);var b:=int(parts[1])
  if a<0 or b<0 or a>=Grid.COLS*Grid.ROWS or b>=Grid.COLS*Grid.ROWS:continue
  var ca:=Vector2i(a%Grid.COLS,floori(float(a)/Grid.COLS));var cb:=Vector2i(b%Grid.COLS,floori(float(b)/Grid.COLS))
  if not reveal_all and (not explored.has(str(ca.x)+":"+str(ca.y)) or not explored.has(str(cb.x)+":"+str(cb.y))):continue
  var edge: Dictionary=network[key];var level:=road_level(age_traffic(float(edge.heat),float(state.time)-float(edge.last)))
  var port:Dictionary=state.get("portRoads",{}).get(key,{})
  if not port.is_empty():level=maxi(level,3)
  if level<=0:continue
  edges.append({"a":ca,"b":cb,"level":level,"longWalls":port.get("stage",0)==2})
  if not connections.has(a):connections[a]=[]
  if not connections.has(b):connections[b]=[]
  connections[a].append(cb);connections[b].append(ca)
 for edge in edges:edge.points=visual_spline(edge.a,edge.b,connections,int(state.seed))
 return edges

static func visual_spline(a: Vector2i,b: Vector2i,connections: Dictionary,seed: int) -> Array:
 Aside.breathe()
 var ai:=a.y*Grid.COLS+a.x;var bi:=b.y*Grid.COLS+b.x
 if ai>bi:
  var tmp:=a;a=b;b=tmp;var index:=ai;ai=bi;bi=index
 var start:=Grid.center(a.x,a.y);var end:=Grid.center(b.x,b.y);var diff:=end-start;var length:=diff.length()
 if length<=0:return []
 var side:=Vector2(-diff.y,diff.x)/length
 var offset:=clampf(Geography.noise(a.x*7+b.x,a.y*7+b.y,seed),-1,1)*2.3
 var irregular:=Geography.noise(a.x*17+b.x*3,a.y*11+b.y*7,seed)*1.1
 var m0:=diff;var m1:=diff;var prior: Variant=null;var next: Variant=null;var prior_score:=INF;var next_score:=-INF
 for neighbor in connections.get(ai,[]):
  if neighbor==b:continue
  var p:=Grid.center(neighbor.x,neighbor.y);var score: float=(p-start).dot(diff)
  if score<prior_score:prior_score=score;prior=p
 for neighbor in connections.get(bi,[]):
  if neighbor==a:continue
  var p:=Grid.center(neighbor.x,neighbor.y);var score: float=(p-end).dot(diff)
  if score>next_score:next_score=score;next=p
 if prior is Vector2:m0=(end-prior).normalized()*length
 if next is Vector2:m1=(next-start).normalized()*length
 var points: Array=[]
 for i in 13:
  var t:=float(i)/12.0;var t2:=t*t;var t3:=t2*t
  var p: Vector2=(2*t3-3*t2+1)*start+(t3-2*t2+t)*m0+(-2*t3+3*t2)*end+(t3-t2)*m1
  var fade:=pow(sin(PI*t),2);p+=side*fade*(offset+irregular*sin(TAU*t))
  points.append(p)
 return points
