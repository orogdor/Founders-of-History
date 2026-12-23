extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Compute=preload("res://scripts/economy_compute.gd")
const Terrain=preload("res://scripts/terrain_defense_plan.gd")
const Projects=preload("res://scripts/neighbourhood_projects.gd")
const Streets=preload("res://scripts/town_streets.gd")
const CIVIC=["market","library","school","public_school","high_school","study","scriptorium","warehouse","cellar","guildhall","chapel","temple","townhall","inn","keep","well","barracks","archery"]
const Layout=preload("res://scripts/historic_city_layout.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const CRAFT=Layout.CRAFT
const INDUSTRIAL=["pottery_kiln","bronze_foundry","smelter","coal","powdermill","steelworks","engineworks"]
const RURAL=["farm","pasture","field","hunter","lumber","quarry","forester","fisher"]
const COMPACT=["house","study","market","well","warehouse","cellar"]
static func hash_(a:float,b:float,seed:float=0)->float:
 var t:=sin(a*127.1+b*311.7+seed*74.7)*43758.5453;return t-floor(t)
static func snap(v:float)->float:return floor(v*2+0.5)/2
static func ancient_street(x:float,z:float,seed:int)->Dictionary:
 var angle:=atan2(z,x);var radius:=sqrt(x*x+z*z);var phase:=hash_(seed,5)*TAU
 var bend:=0.13*sin(radius*0.013+phase)+0.05*sin(radius*0.029-phase)
 var theta:=fposmod(angle-bend+phase,TAU);var nearest:=INF
 for i in 4:
  var diff:=absf(atan2(sin(theta-i*TAU/4),cos(theta-i*TAU/4)));nearest=minf(nearest,diff*radius)
 var ring_index:float=floor((radius-72)/85+0.5);var ring:float=72+85*ring_index+4*sin(angle*4+phase+ring_index*0.7);var dist:=absf(radius-ring)
 return {"road":nearest<(4.2 if radius<70 else 5.5) or dist<4.5,"artery":nearest,"ring":dist,"radius":radius}
static func compact_score(type:String,p:Vector2,homes:Array)->float:
 Aside.breathe()
 var radius:=p.length()
 if type=="house":
  var score:=absf(radius-31)*0.39+maxf(0,radius-58)*3.15+maxf(0,23-radius)*0.68
  if not homes.is_empty():
   var nearest:=INF
   for h in homes:nearest=minf(nearest,p.distance_to(Vector2(h.x,h.z)))
   score+=maxf(0,nearest-19)*0.29+maxf(0,8.2-nearest)*2.2+absf(nearest-14)*0.07
  return score
 var desired:=32.0 if type=="market" else 27.0 if type in ["warehouse","cellar"] else 23.0
 return absf(radius-desired)*0.34+maxf(0,radius-55)*1.4
static func stone_score(type:String,p:Vector2,seed:int)->float:
 var radius:=p.length()
 if type in ["hall","study","market","well","warehouse","cellar"]:return absf(radius-26)*0.23
 if type=="house":return absf(radius-42)*0.25+maxf(0,radius-72)*2.7
 if type in ["farm","field","pasture","hunter","lumber","quarry","forester","fisher"]:
  var farm:=type in ["farm","field","pasture"];var farm_angle:=fposmod(absf(floor(seed*0.61803398875)),4)*PI/2-PI
  var align:= (1-cos(atan2(p.y,p.x)-farm_angle))*6 if farm else 0.0
  return absf(radius-(94 if farm else 88))*0.22+maxf(0,74-radius)*3.5+align
 return absf(radius-75)*0.24+maxf(0,48-radius)*0.8 if type in INDUSTRIAL else absf(radius-26)*0.23
static func frontage_score(p:Vector2,index:Dictionary)->float:
 Aside.breathe()
 if index.is_empty():return 0
 var origin:=Vector2i(floori(p.x/12),floori(p.y/12));var nearest:=INF
 for dz in range(-3,4):
  for dx in range(-3,4):
   for cell in index.get(origin+Vector2i(dx,dz),[]):nearest=minf(nearest,p.distance_to(cell))
 if nearest>27:return minf(16.,maxf(0.,nearest-17.)*.35) if nearest<INF else 8.
 if nearest<5.5:return 8.
 var closeness:float=(nearest-5.5)/1.5 if nearest<7 else maxf(0,(27-nearest)/14) if nearest>13 else 1.0
 return -8.*clampf(closeness,0,1)
# Survey buildable rows on either side of established lanes. Each street
# keeps front doors facing it, and parallel rows can share a rear courtyard.
static func street_slots(streets:Dictionary)->Array[Vector2]:
 Aside.breathe()
 var cells:Dictionary={}
 for bucket:Array in streets.values():
  for point:Vector2 in bucket:cells[Vector2i(point.round())]=true
 var candidates:Dictionary={}
 for cell:Vector2i in cells:
  for axis:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1),Vector2i(1,-1)]:
   if not cells.has(cell-axis) or not cells.has(cell+axis):continue
   var along:=Vector2(axis).normalized()
   if posmod(roundi(Vector2(cell).dot(along)),6)!=0:continue
   var normal:=along.orthogonal()
   for side in [-1,1]:
    for setback in [7.0,10.5,15.]:
     var point:Vector2=Vector2(cell)+normal*side*setback
     candidates[(point*2.).round()*.5]=true
 var result:Array[Vector2]=[]
 result.assign(candidates.keys())
 return result

static func block_density(at:Vector2,sites:Array[Vector2])->float:
 var nearby:=0.
 for site:Vector2 in sites:
  var distance:=at.distance_to(site)
  if distance<23.:nearby+=1.-distance/24.
 return nearby

static func courtyard_score(p:Vector2,homes:Array)->float:
 var companions:=0;var ideal:=0
 for h in homes:
  var d:=p.distance_to(Vector2(h.x,h.z))
  if d>=10.5 and d<=20:
   companions+=1
   if d>=12 and d<=17:ideal+=1
 return courtyard_bonus(companions,ideal)

static func courtyard_bonus(companions:int,ideal:int)->float:
 if companions==0:return 0
 return -minf(1.6,(0.8 if ideal>0 else 0.45)+mini(2,companions-1)*0.35)

# Candidate coordinates here are relative to the parent hall, including districts.
static func rank_courtyards(candidates:Array,homes:Array)->void:
 Aside.breathe()
 if homes.is_empty():return
 var counts:=PackedInt32Array()
 if Compute.available() and candidates.size()*homes.size()>=256:
  var pairs:=PackedInt32Array()
  for p:Dictionary in candidates:
   pairs.append(roundi(p.globalX*1000.))
   pairs.append(roundi(p.globalZ*1000.))
  for h:Dictionary in homes:
   pairs.append(roundi(h.x*1000.))
   pairs.append(roundi(h.z*1000.))
  counts=Compute.run(Compute.COURTYARDS,pairs,candidates.size(),homes.size())
 for i in candidates.size():
  var p:Dictionary=candidates[i]
  var bonus:=courtyard_score(Vector2(p.globalX,p.globalZ),homes) if counts.is_empty() or counts[4*i+2]!=0 else courtyard_bonus(counts[4*i],counts[4*i+1])
  p.priority+=bonus*3.

# Historical town plots: actual roads, seeded bends and compact Stone Age
# neighborhoods. The late suburb/cliff ranking is added separately.
static func plots(tile:Dictionary,parent:Dictionary,type:String,seed:int,stone:bool,street_index:Dictionary={},options:Dictionary={}) -> Array:
 Aside.breathe()
 var dc:=int(tile.c)-int(parent.c);var dr:=int(tile.r)-int(parent.r);var hall:Dictionary={"x":0,"z":0};var homes:=[]
 for b in parent.economy.buildings:
  if b.type=="hall" and not b.get("virtual",false):hall=b;break
 for b:Dictionary in DISTRICTS.physical_buildings(parent,parent):
  if b.type=="house" and float(b.get("hp",0))>0:homes.append({"x":float(b.x)-float(hall.x),"z":float(b.z)-float(hall.z)})
 var def:Variant=parent.get("stoneDefensePlanV166",parent.get("defensePlanV139",parent.get("stoneDefenseReserveV168")))
 var outline:Array=Layout.survey_outline(def) if def is Dictionary else []
 var layout:Dictionary=options.layout if options.has("layout") else Layout.context(parent,int(options.get("age",0 if stone else 1)))
 var phase:=growth_phase(parent,int(options.get("age",0 if stone else 1)),Expansion.outline(parent));var feature:Callable=options.get("feature",Callable())
 var suburb:=outline.size()>=8 and not stone and phase in ["suburb","fortified-suburb"] and (type=="house" or type in CRAFT or type in INDUSTRIAL or (type in CIVIC and not Layout.first_core_service(layout,type)))
 var axis:=Expansion.corridor(parent) if suburb else {}
 var anchor:=suburb_anchor(parent,outline,feature) if suburb and axis.is_empty() else Vector2.ZERO
 # Courtyard houses need their whole parcel, not just the building's small
 # collision box. Wider rows leave usable yards and coherent street fronts.
 var project_targets:=Projects.nearby_projects(type,tile.get("economy",{}).get("buildings",[]))
 var result:=[]
 var civic:bool=options.get("keepInside",false) or Layout.needs_inner(layout,type)
 var infill:bool=options.get("infill",false)
 var bounds_inside:bool=infill or civic
 var grid:=4.5 if infill else 3.5 if civic else 11.0 if type=="market" else (12.0 if stone else 15.0) if type=="house" else 13.2
 var low:=Vector2(-104.5,-89.5);var high:=-low
 if bounds_inside:
  var bounds:=Rect2(layout.inner[0],Vector2.ZERO)
  for v:Vector2 in layout.inner:bounds=bounds.expand(v)
  var offset:=Vector2(dc*225,dr*195)
  low=low.max(bounds.position-offset);high=high.min(bounds.end-offset)
 var defense_boundary:=PackedVector2Array()
 if def is Dictionary and not infill and type in Terrain.CORE:
  for vertex:Dictionary in def.get("outlineV176",[]):defense_boundary.append(Terrain.point(vertex))
 var row:=0;var z:float=low.y
 while z<=high.y:
  var shift:float=(row%2)*grid*0.43;var col:=0;var x:float=low.x+shift
  while x<=high.x:
   var h:=hash_(dc*40+col,dr*40+row,seed);var j:=hash_(dc*13+row,dr*19+col,seed+17)
   var px:=snap(x+(h-0.5)*1.8);var pz:=snap(z+(j-0.5)*1.8)
   if absf(px)<=104.5 and absf(pz)<=89.5:
    var global:=Vector2(dc*225+px-float(hall.x),dr*195+pz-float(hall.z));var street:=ancient_street(global.x,global.y,seed);var allowed:=true
    if infill:
     var parcel:Dictionary={"type":type,"x":px+dc*225.,"z":pz+dr*195.}
     allowed=Layout.fits_inner(layout,parcel)
    if type=="house" and street.radius<(13.5 if infill else 20.):allowed=false
    if street.road and not bounds_inside and type!="market":allowed=false
    if allowed and type in Streets.TRAIL_PROTECTED and Streets.crosses_worn(street_index,Vector2(px,pz),type):allowed=false
    if allowed and type=="house" and stone and not infill:
     for delta in [Vector2(-4.5,-4.1),Vector2(4.5,-4.1),Vector2(-4.5,4.1),Vector2(4.5,4.1)]:
      if ancient_street(global.x+delta.x,global.y+delta.y,seed).road:allowed=false;break
    if allowed:
     var key:float=floor(float(street.radius)/24+0.5);var noise:=hash_(floor(global.x/32),floor(global.y/32),seed+5)
     var base:float=compact_score(type,global,homes) if stone and type in COMPACT else stone_score(type,global,seed) if stone else absf(float(street.radius)-32)*0.13 if type in CIVIC else -float(street.radius)*0.075 if type in RURAL else absf(float(street.radius)-70)*0.12 if type in INDUSTRIAL else absf(float(street.radius)-40)*0.18 if type in CRAFT else float(street.radius)*0.16
     var penalty:float=65.0 if not defense_boundary.is_empty() and not Geometry2D.is_point_in_polygon(Vector2(px+dc*225,pz+dr*195),defense_boundary) else 0.0
     var priority:=penalty+base+absf(float(street.artery)-12)*0.08+(noise-0.5)*3
     if type=="house":
      priority+=hash_(key,row,seed)*0.9
      priority+=frontage_score(Vector2(px,pz),street_index)
      if not homes.is_empty():
       var neighbor:=INF
       for home:Dictionary in homes:neighbor=minf(neighbor,global.distance_to(Vector2(home.x,home.z)))
       if infill and not stone and penalty==0.:
        # Prefer gaps in existing street rows, after access and plot checks.
        priority+=maxf(0.,neighbor-14.)*.95+frontage_score(Vector2(px,pz),street_index)
       else:priority+=maxf(0.,neighbor-23.)*.65
     var physical:=Vector2(px+dc*225,pz+dr*195)
     priority+=Layout.priority(layout,type,physical)+Layout.street_front(layout,type,physical)
     if infill and type!="house":priority+=frontage_score(Vector2(px,pz),street_index)
     if type=="house" and options.get("nearCliff",false):priority+=cliff_score(physical,options.get("mountainAt",feature))
     if suburb:
      if Terrain.inside(physical,outline):priority-=22.
      else:
       var wall_distance:=distance_to_curtain(physical,outline);var anchor_distance:=Expansion.rank(axis,physical) if not axis.is_empty() else physical.distance_to(anchor)
       priority+=8.+minf(120,anchor_distance)*.35+maxf(0,wall_distance-40)*.5 if wall_distance<=90 else 80.
     result.append({"x":px,"z":pz,"priority":priority,"globalX":global.x,"globalZ":global.y})
   x+=grid;col+=1
  z+=grid;row+=1
 if type=="house":rank_courtyards(result,homes)
 if infill:
  var offset:=Vector2(dc*225,dr*195)
  var building_centers:Array[Vector2]=[]
  for b:Dictionary in DISTRICTS.physical_buildings(parent,tile):
   if float(b.get("hp",0))>0 and b.type in CIVIC+CRAFT+["house"]:building_centers.append(Vector2(b.x,b.z))
  for candidate:Dictionary in result:candidate.priority-=block_density(Vector2(candidate.x,candidate.z),building_centers)*2.8
  for p:Vector2 in street_slots(street_index):
   if p.x<low.x or p.x>high.x or p.y<low.y or p.y>high.y:continue
   var physical:=p+offset
   if physical.distance_to(layout.center)<13.:continue
   if not Layout.fits_inner(layout,{"type":type,"x":physical.x,"z":physical.y}) or Streets.crosses_worn(street_index,p,type):continue
   var priority:=Layout.priority(layout,type,physical)+Layout.street_front(layout,type,physical)+frontage_score(p,street_index)
   priority-=block_density(p,building_centers)*2.8+8.
   result.append({"x":p.x,"z":p.y,"priority":priority,"globalX":physical.x,"globalZ":physical.y})
 for candidate:Dictionary in result:
  candidate.priority-=Projects.plot_preference(Vector2(candidate.x,candidate.z),project_targets)
 result.sort_custom(func(a,b):return a.priority<b.priority if a.priority!=b.priority else (a.globalZ<b.globalZ if a.globalZ!=b.globalZ else a.globalX<b.globalX))
 return result.map(func(v):return Vector2(v.x,v.z))

const DISTRICTS=preload("res://scripts/district_context.gd")
const SUBURB_ROOFS=["house","market","warehouse","cellar","study","chapel","library","scriptorium","inn","barracks","archery","smith","saw","mason","farm","fisher","lumber","quarry","pottery_kiln","bronze_foundry","school","academy","guildhall","mill","bakery","stable"]
# The web game only builds housing inside completed fortifications, preferring
# the older enclosure before the newer suburb. The whole footprint must fit.
static func house_fits(outline:Array,p:Vector2)->bool:
 if outline.size()<3:return false
 for delta:Vector2 in [Vector2(-4.5,-4.1),Vector2(4.5,-4.1),Vector2(-4.5,4.1),Vector2(4.5,4.1)]:
  if not Terrain.inside(p+delta,outline):return false
 return true

static func protected_housing_zone(parent:Dictionary,p:Vector2)->int:
 var inner_plan:Variant=parent.get("stoneDefensePlanV166",parent.get("defensePlanV139"))
 if not inner_plan is Dictionary:return -1
 var inner:=Layout.outline(inner_plan)
 if inner.size()<3:return -1
 if house_fits(inner,p):return 0
 var outer:Variant=parent.get("outerRingV184")
 return 1 if outer is Dictionary and house_fits(Layout.outline(outer),p) else 2

static func growth_phase(parent:Dictionary,age:int,outline:Array,nav:Variant=null)->String:
 Aside.breathe()
 var houses:=0;var upgraded:=0
 for b in parent.economy.buildings:
  if b.type!="house" or float(b.get("hp",0))<=0 or b.get("virtual",false):continue
  if outline.size()>=3 and not Terrain.inside(Vector2(b.x,b.z),outline):continue
  houses+=1
  if int(b.get("houseUpgradeLevelV218",0))>=1:upgraded+=1
 var population:float=parent.economy.realms[int(parent.team)].get("pop",0)
 var phase:="core"
 if age>=1 and outline.size()>=3 and Expansion.occupancy(parent,outline,nav)>=INFILL_DENSITY_TARGET:
  var aim:=mini(3,floori(float(houses)/3));phase="renovate" if upgraded<aim and population<28 else "suburb"
 if phase!="core" and parent.get("outerRingDiagnosticV184",{}).get("reason","")=="complete":phase="fortified-suburb"
 return phase
const Expansion=preload("res://scripts/urban_expansion.gd")
const INFILL_DENSITY_TARGET:=Expansion.TARGET

# Default to physical built coverage. The outer-ring planner estimates
# occupied parcels with room for their existing yards and access lanes.
static func core_density(parent:Dictionary,outline:Array,parcel_margin:=0.)->float:
 Aside.breathe()
 if outline.size()<3:return 0.
 var twice:=0.;var occupied:=0.
 for i in outline.size():twice+=Terrain.point(outline[i]).cross(Terrain.point(outline[(i+1)%outline.size()]))
 for b:Dictionary in DISTRICTS.physical_buildings(parent,parent):
  if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type in ["palisade","stonewall","reinforced_wall","watchtower","stonetower","gatehouse","woodgate","field"]:continue
  if not Terrain.inside(Vector2(b.x,b.z),outline):continue
  var extent:Variant=Nav.clearance(b)
  if extent!=null:occupied+=(float(extent.rx)+parcel_margin)*(float(extent.rz)+parcel_margin)*4.
 return occupied/maxf(1.,absf(twice)*.5)
static func distance_to_curtain(p:Vector2,outline:Array)->float:
 var best:=INF
 for i in outline.size():
  var a:=Terrain.point(outline[i]);var b:=Terrain.point(outline[(i+1)%outline.size()]);var axis:=b-a;var d:=axis.length_squared();var t:=clampf((p-a).dot(axis)/d,0,1) if d>0 else 0.0
  best=minf(best,p.distance_to(a+axis*t))
 return best
static func suburb_anchor(parent:Dictionary,outline:Array,feature:Callable)->Vector2:
 Aside.breathe()
 var candidates:=[]
 for ctx in DISTRICTS.contexts(parent):
  for b in ctx.economy.get("buildings",[]):
   if float(b.get("hp",0))<=0 or b.get("virtual",false) or b.type not in SUBURB_ROOFS or b.type in ["lumber","quarry","farm","fisher","hunter"]:continue
   var p:=Vector2(float(b.x)+(int(ctx.c)-int(parent.c))*225.0,float(b.z)+(int(ctx.r)-int(parent.r))*195.0)
   if not Terrain.inside(p,outline) and distance_to_curtain(p,outline)<=110:candidates.append(p)
 if not candidates.is_empty():
  var groups:=[];var seen:Dictionary={}
  for i in candidates.size():
   if seen.has(i):continue
   var stack:=[i];var group:=[];seen[i]=true
   while not stack.is_empty():
    var id:int=stack.pop_back();var p:Vector2=candidates[id];group.append(p)
    for j in candidates.size():
     if not seen.has(j) and p.distance_to(candidates[j])<=62:seen[j]=true;stack.append(j)
   groups.append(group)
  groups.sort_custom(func(a,b):return a.size()>b.size())
  var center:=Vector2.ZERO
  for p in groups[0]:center+=p
  return center/groups[0].size()
 var center:=Vector2.ZERO
 for p in outline:center+=Terrain.point(p)
 center/=outline.size()
 var plan:Dictionary=parent.get("stoneDefensePlanV166",parent.get("defensePlanV139",{}))
 var best_gate:=Vector2.ZERO;var gate_score:=-INF
 for gate:Dictionary in plan.get("slots",[]):
  if gate.type not in ["woodgate","gatehouse"]:continue
  var entry:=Vector2(gate.x,gate.z);var forward:=(entry-center).normalized()
  var target:=entry+forward*27.
  if feature.is_valid() and feature.call(target.x,target.y) in ["water","mountain","river"]:continue
  var score:=0.
  for home:Dictionary in parent.economy.buildings:
   if home.type=="house" and float(home.get("hp",0))>0:score+=1./maxf(5.,entry.distance_to(Vector2(home.x,home.z)))
  if score>gate_score:gate_score=score;best_gate=target
 if is_finite(gate_score):return best_gate
 if feature.is_valid():
  var best:=Vector2.ZERO;var score:=-INF
  for i in 16:
   var direction:=Vector2.from_angle(i*PI/8);var p:=center+direction*94;var q:=center+direction*130
   var a:String=feature.call(p.x,p.y);var b:String=feature.call(q.x,q.y)
   var value:float=(16 if a=="water" else 11 if a=="mountain" else 0)+(13 if b=="water" else 9 if b=="mountain" else 0)
   if value>score:score=value;best=center+direction*72
  if score>0:return best
 return center+Vector2(74,0)
static func cliff_score(p:Vector2,feature:Callable)->float:
 Aside.breathe()
 if not feature.is_valid():return 0
 var sides:=0
 for direction in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]:
  for d in [11,16,21,26]:
   var sample:Vector2=p+direction*d
   if feature.call(sample.x,sample.y)!="mountain":continue
   var cross:=Vector2(direction.y,direction.x)*3
   if feature.call(sample.x+cross.x,sample.y+cross.y)=="mountain" or feature.call(sample.x-cross.x,sample.y-cross.y)=="mountain":sides+=1;break
 return -float(sides*39+(35 if sides>=2 else 0)) if sides>0 else 0.0
static func context_score(parent:Dictionary,ctx:Dictionary,phase:String,base:float)->float:
 Aside.breathe()
 var dist:=absi(int(ctx.c)-int(parent.c))+absi(int(ctx.r)-int(parent.r))
 # Always try genuine core infill before creating a detached residential
 # district. The caller still tries other contexts when no core parcel fits.
 if dist==0:return -160. if phase in ["core","renovate"] else -30.
 var blocks:=0
 if not ctx.get("lazy",false):
  for b in ctx.economy.get("buildings",[]):
   if float(b.get("hp",0))>0 and not b.get("virtual",false) and b.type in ["house","market","well","study","school","warehouse","cellar","library","inn","scriptorium"]:blocks+=1
 return maxf(base,15.+18*dist-2.*mini(blocks,8))+(35 if ctx.get("expandV138",false) else 0)
