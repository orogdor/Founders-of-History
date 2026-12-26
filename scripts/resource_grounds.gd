extends RefCounted
## Where the large resource places of the map are: hills full of ore, quarries and
## land where one valuable plant grows in plenty. Both maps ask this one layout, so a
## mine hill seen on the campaign map is the same hill in the detail map.
## Presentation only: it reads deposits, buildings and roads and changes none of them.

const Aside=preload("res://scripts/aside.gd")
const Grid:=preload("res://scripts/campaign_grid.gd")
const Terrain:=preload("res://scripts/world_terrain.gd")
const Atlas:=preload("res://scripts/living_atlas.gd")
const Weather:=preload("res://scripts/local_weather.gd")
const Minerals:=preload("res://scripts/mineral_sites.gd")
const Contexts:=preload("res://scripts/district_context.gd")
const Period:=preload("res://scripts/house_period_styles.gd")
const Campaign:=preload("res://scripts/campaign_state.gd")
const Land:=preload("res://scripts/mine_ground.gd")
const XZ:=Vector2(4.5,3.9) # metres of the detail map in one atlas unit
const HILLS:=["stone","ore","copper","tin","gems","clay","oil"]
## How readily a deposit becomes the landmark of its neighbourhood.
const WEIGHTS:={"ore":3.0,"copper":3.2,"tin":3.4,"gems":1.5,"stone":1.15,"clay":.55,"oil":1.2,
	"fruit":2.0,"spices":1.5,"coffee":1.5,"flax":1.3,"silk":1.5,"dyes":1.6,"cocoa":1.5,"rubber":1.4,"grain":.30}
const FARMS:={"orchard":"fruit","spice_garden":"spices","coffee_farm":"coffee","flax_farm":"flax","silk_farm":"silk","dye_garden":"dyes","cocoa_farm":"cocoa","rubber_farm":"rubber"}
const NAMES:={"stone":"Quarry hills","ore":"Iron mountain","copper":"Copper mountain","tin":"Tin mountain","gems":"Gem mountain","clay":"Clay banks","oil":"Oil seeps",
	"vine":"Vineyards","olive":"Olive groves","apple":"Orchards","nut":"Hazel groves","banana":"Banana groves","cocoa":"Cocoa groves","rubber":"Rubber trees","coffee":"Coffee slopes","tea":"Tea slopes","pepper":"Spice gardens","cane":"Sugar cane","flax":"Flax fields","dyes":"Dye fields","mulberry":"Mulberry groves","wheat":"Wild wheat"}
var host: Node
var stamp: Array=[]
var picks: Dictionary={}
var chosen: Dictionary={}
var places: Dictionary={}
var towns: Dictionary={}
var town_stamp:=-1

func roll(c: int,r: int,salt: int) -> float:
	return float(hash(Vector4i(c,r,int(host.game.seed),salt))&0xffff)/65536.0

func refresh() -> void:
	var now:=[int(host.game.seed),int(host.game.get("terrainRevision",0)),Grid.COLS,Grid.ROWS,"oil_drilling" in host.game.research[0].known]
	if now!=stamp:
		stamp=now;picks.clear();chosen.clear();places.clear();town_stamp=-1
	var tick:=Time.get_ticks_msec()/1500
	if tick==town_stamp:return
	town_stamp=tick;towns.clear()
	for city:Dictionary in host.game.get("cities",[]):
		for context:Dictionary in Contexts.contexts(city):towns[Vector2i(int(context.c),int(context.r))]={"city":city,"context":context}

## The plant that a trade good means in this climate, as in MarketAccess.produce.
func plant_for(good: String,c: int,r: int) -> String:
	var index:=r*Grid.COLS+c;var region:=posmod(c,3)
	match good:
		"fruit":
			var climate:=Weather.climate(host.visual_biome(index),float(host.heat[index]),float(host.moisture[index]))
			# Neighbouring tiles grow the same crop, so a wine country looks like one.
			region=posmod(floori(c/6.0)+floori(r/6.0)*2,3)
			return {"cold":"nut","dry":"olive","monsoon":"banana","wet":"vine"}.get(climate,["olive","vine","apple"][region])
		"spices":return "cane" if region==2 else "pepper"
		"coffee":return "tea" if region==1 else "coffee"
		"silk":return "mulberry"
		"grain":return "wheat"
	return good

## [good, score]: the deposit that could make this tile a landmark.
func pick(c: int,r: int) -> Array:
	var index:=r*Grid.COLS+c
	if picks.has(index):return picks[index]
	var cell:Dictionary=host.grid[index];var best:="";var top:=0.0
	if cell.land and not cell.get("ecotype","") in ["volcano","glacier","oasis","marsh","delta","falls","canyon"] and not cell.has("relic"):
		host.city_cell_data({"c":c,"r":r})
		for good:String in WEIGHTS:
			if not cell.get("deposits",{}).get(good,false) or good=="oil" and not stamp[4]:continue
			if cell.get("mountain",false) and not good in HILLS:continue
			var score:=pow(maxf(.0001,roll(c,r,good.hash()%9973)),1.0/float(WEIGHTS[good]))
			if score>top:top=score;best=good
	picks[index]=[best,top]
	return picks[index]

## Only a tile that is much the richest of its neighbourhood gets a landmark.
func natural(c: int,r: int) -> String:
	var index:=r*Grid.COLS+c
	if chosen.has(index):return chosen[index]
	var own:=pick(c,r);var good:String=own[0]
	if good!="" and not good in HILLS and roll(c,r,8)<.42:good=""
	if good!="":
		for dr in range(-1,2):
			for dc in range(-1,2):
				if dc==0 and dr==0 or c+dc<0 or r+dr<0 or c+dc>=Grid.COLS or r+dr>=Grid.ROWS:continue
				if float(pick(c+dc,r+dr)[1])>float(own[1]):good="";break
			if good=="":break
	chosen[index]=good
	return good

func for_tile(c: int,r: int) -> Array:
	refresh();host.world_vegetation.ensure_towns()
	var tile:=Vector2i(c,r);var town:Dictionary=towns.get(tile,{});var found:=[]
	var sites:=worksites(town,tile)
	var key:=str(sites)+":"+str(town.context.economy.buildings.size() if not town.is_empty() else 0)
	var held:Dictionary=places.get(tile,{})
	if held.get("key","")==key and held.roads==host.world_vegetation.route_mask.stamp:return held.list
	var taken:=[]
	for site:Dictionary in sites:
		var place:=beside(site,town,tile,held,found)
		if place.is_empty():continue
		found.append(place);taken.append(place.good)
		if found.size()>=3:break
	var good:=natural(c,r)
	if good!="" and not good in taken and found.size()<2:
		var place:=wild(good,tile,town,held,found)
		if not place.is_empty():found.append(place)
	places[tile]={"key":key,"roads":host.world_vegetation.route_mask.stamp,"list":found}
	if places.size()>6000:places.erase(places.keys()[0])
	return found

## Working mines and plantations of a town that the player can see.
func worksites(town: Dictionary,_tile: Vector2i) -> Array:
	var list:=[]
	if town.is_empty():return list
	if int(town.city.team)!=0 and not host.reveal_all and not Campaign.visible_now(host.game,0,town.context):return list
	var age:=Period.campaign_age(host.game,int(town.city.team))
	for b:Dictionary in town.context.economy.buildings:
		var good:String=Minerals.TYPES.get(b.type,FARMS.get(b.type,""))
		if good=="" or not b.get("ready",false) or b.get("virtual",false) or float(b.get("hp",0))<=0.0:continue
		list.append({"good":good,"x":float(b.x),"z":float(b.z),"age":clampi(age,0,4),"era":clampi(age,0,6),"gear":b.get("mineGear",{}).duplicate(),"team":int(town.city.team)})
	return list

func made(good: String,tile: Vector2i,at: Vector2,radius: float,yaw: float,worked: bool,age: int) -> Dictionary:
	var kind:=good if good in HILLS else plant_for(good,tile.x,tile.y)
	var place:={"good":good,"kind":kind,"hill":good in HILLS,"at":at,"radius":radius,"yaw":yaw,"worked":worked,"age":age,
		"variant":posmod(hash(Vector3i(tile.x,tile.y,good.hash()%997)),3),"tile":tile}
	if place.hill:place.size=size_of(good,tile)
	return place

## A deposit is small, middling or large: 0, 1 or 2. The stock of the deposit decides
## where it is known; otherwise the tile does, the same way on both maps.
func size_of(good: String,tile: Vector2i) -> int:
	for resource:Dictionary in towns.get(tile,{}).get("context",{}).get("world",{}).get("resources",[]):
		if resource.kind==good and resource.get("depositSite",false) and resource.has("capacity"):return Minerals.size_of(resource,tile)
	return Minerals.tile_size(good,tile)

## The largest hill or field that fits beside a mine or a farm, its working side
## turned to the building.
func beside(site: Dictionary,town: Dictionary,tile: Vector2i,held: Dictionary,found: Array) -> Dictionary:
	var center:=Grid.center(tile.x,tile.y);var spot:=center+Vector2(site.x,site.z)/XZ
	for old:Dictionary in held.get("list",[]):
		if old.good==site.good and old.worked and old.get("spot",Vector2.INF)==spot and fits(old.at,old.radius,tile,town,old.hill,spot):
			old.age=site.age;old.era=site.get("era",site.age);old.gear=site.get("gear",{});return old
	var radii:Array=[14.0,12.0,10.0,8.4,7.0,5.6,4.6]
	if site.good in HILLS:
		var size:=size_of(site.good,tile);radii=[]
		for step in range(size,-1,-1):radii.append(Land.reach(site.good,step)/4.2)
	var outward:=Vector2(site.x,site.z).angle() if Vector2(site.x,site.z).length()>1.0 else roll(tile.x,tile.y,3)*TAU
	for radius:float in radii:
		for step in 16:
			var turn:=outward+(1.0 if step%2 else -1.0)*ceilf(step/2.0)*PI/8.0
			var gap:=radius+1.5 if not site.good in HILLS else Land.stand_off(site.good,nearest_size(site.good,radius))/4.2
			var at:=spot+Vector2.from_angle(turn)*gap
			if clashes(at,radius,found) or not fits(at,radius,tile,town,site.good in HILLS,spot):continue
			var toward:=(spot-at).normalized()
			var place:=made(site.good,tile,at,radius,atan2(toward.x,toward.y),true,site.age)
			place.spot=spot;place.team=site.team
			if place.hill:place.size=nearest_size(site.good,radius)
			place.era=site.get("era",site.age);place.gear=site.get("gear",{})
			return place
	return {}

static func nearest_size(good: String,radius: float) -> int:
	for size in 3:
		if absf(Land.reach(good,size)/4.2-radius)<.1:return size
	return 0

static func clashes(at: Vector2,radius: float,found: Array) -> bool:
	for other:Dictionary in found:
		if at.distance_to(other.at)<(radius+other.radius)*.92:return true
	return false

func wild(good: String,tile: Vector2i,town: Dictionary,held: Dictionary,found: Array) -> Dictionary:
	for old:Dictionary in held.get("list",[]):
		if old.good==good and not old.worked and fits(old.at,old.radius,tile,town,old.hill):return old
	var center:=Grid.center(tile.x,tile.y);var phase:=roll(tile.x,tile.y,1)*TAU
	var sizes:=[13.0,10.5,8.0] if not town.is_empty() else [24.0,20.0,16.0,13.0,10.0]
	if good in HILLS:
		sizes=[]
		# A landmark is never one of the small ones.
		for step in range(maxi(1,size_of(good,tile)),0,-1):sizes.append(Land.reach(good,step)/4.2)
	for radius:float in sizes:
		for step in 9:
			var room:=8.0 if town.is_empty() else 32.0-radius*.6
			var off:=Vector2.ZERO if step==0 else Vector2.from_angle(phase+step*2.39996)*room*(.55+.45*float(step%3))
			var at:=center+Vector2(clampf(off.x,-room,room),clampf(off.y,-room,room))
			if not town.is_empty() and off.length()<9.0:continue
			if not fits(at,radius,tile,town,good in HILLS):continue
			if clashes(at,radius,found):continue
			var place:=made(good,tile,at,radius,yaw_at(at,phase),false,0)
			if place.hill:place.size=nearest_size(good,radius)
			return place
	return {}

## The open side of a hill looks down the slope; rows of plants run across it.
func yaw_at(at: Vector2,fallback: float) -> float:
	var slope:=Vector2(ground(at+Vector2(6,0))-ground(at-Vector2(6,0)),ground(at+Vector2(0,6))-ground(at-Vector2(0,6)))
	return atan2(-slope.x,-slope.y) if slope.length()>.035 else snappedf(fallback,PI/8.0)

func ground(p: Vector2) -> float:
	return Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)

func fits(at: Vector2,radius: float,tile: Vector2i,town: Dictionary,hill: bool,spot:=Vector2.INF) -> bool:
	var nature:Node=host.world_vegetation
	if Grid.cell_at(at.x,at.y)!=tile:return false
	var low:=INF;var high:=-INF;var under:={}
	for ring:float in [0.0,.36,.68,.98]:
		var count:=1 if ring==0.0 else 8 if ring<.5 else 12
		for i in count:
			var p:=at+Vector2.from_angle(TAU*i/count+ring)*radius*ring
			var where:Variant=Grid.cell_at(p.x,p.y)
			if where==null:return false
			var h:=ground(p);low=minf(low,h);high=maxf(high,h);under[where]=true
			if h<=Terrain.OCEAN_Y+.02 or nature.route_mask.near(p):return false
			if spot==Vector2.INF and nature.near_town(p):return false
	if high-low>(1.5 if hill else .8):return false
	# One look at the whole disk: the river lists of a valley are long.
	if nature.near_river(at,tile.x,tile.y,radius+1.2):return false
	for at_tile:Vector2i in under:
		if at_tile!=tile:
			# A neighbouring landmark keeps its own ground.
			if host.grid[at_tile.y*Grid.COLS+at_tile.x].has("relic"):return false
			var other:Dictionary=towns.get(at_tile,{})
			if not other.is_empty() and not clear_of_town(at,radius,other,Grid.center(at_tile.x,at_tile.y),Vector2.INF):return false
			for start in host.starts:
				if int(start.c)==at_tile.x and int(start.r)==at_tile.y and at.distance_to(Grid.center(at_tile.x,at_tile.y))<radius+14.0:return false
		for item:Dictionary in nature.layout.for_tile(host,at_tile.x,at_tile.y):
			if item.kind in ["pool","outcrop","cascade","sea_arch"] and at.distance_to(item.at)<radius+maxf(item.size.x,item.size.z)*.6:return false
		for item:Dictionary in Atlas.features(host.grid[at_tile.y*Grid.COLS+at_tile.x],int(host.game.seed)):
			if at.distance_to(item.at)<radius+float(item.size.x)*.6:return false
		for disk:Vector3 in host.fantasy_sites.glades(at_tile,true):
			if at.distance_to(Vector2(disk.x,disk.z))<radius+disk.y:return false
		if host.get("mythic_world")!=null:
			for disk:Vector3 in host.mythic_world.glades(at_tile,true):
				if at.distance_to(Vector2(disk.x,disk.z))<radius+disk.y:return false
	if town.is_empty():
		for start in host.starts:
			if int(start.c)==tile.x and int(start.r)==tile.y:return false
		return true
	return clear_of_town(at,radius,town,Grid.center(tile.x,tile.y),spot)

func clear_of_town(at: Vector2,radius: float,town: Dictionary,center: Vector2,spot: Vector2) -> bool:
	var local:=(at-center)*XZ;var reach:=radius*4.2
	for b:Dictionary in town.context.economy.buildings:
		if b.get("virtual",false) or float(b.get("hp",0))<=0.0:continue
		var p:=Vector2(b.x,b.z)
		var own:=spot!=Vector2.INF and (center+p/XZ).distance_to(spot)<.1
		var size:=5.0 if own else 9.5
		if b.type=="field":size=Vector2(float(b.get("width",16)),float(b.get("depth",16))).length()*.42
		elif b.type in ["palisade","stonewall","woodgate","gatehouse","road"]:size=4.0
		if p.distance_to(local)<reach+size-(1.5 if own else 0.0):return false
	var world:Dictionary=town.context.get("world",{});var trees:=0
	for resource:Dictionary in world.get("resources",[]):
		if resource.get("removed",false) or float(resource.get("amount",0))<=0.0:continue
		var gap:=local.distance_to(Vector2(resource.x,resource.z))
		if resource.get("depositSite",false):
			if gap<reach+7.0 and not (spot!=Vector2.INF and (center+Vector2(resource.x,resource.z)/XZ).distance_to(spot)<.5):return false
		elif resource.kind=="tree" and gap<reach*.75:trees+=1
	# A wood that people still fell is worth more than the view.
	if trees>10:return false
	var bounds:Rect2i=host.city_navigation_bounds(town.context)
	var walked:=0
	for key in world.get("heat",{}):
		if float(world.heat[key])<8.0:continue
		var id:=int(float(key))
		var p:=Vector2(id%bounds.size.x+bounds.position.x,floori(float(id)/bounds.size.x)+bounds.position.y)
		if p.distance_to(local)<reach*.86:
			walked+=1
			if walked>4:return false
	return true

## Every place that reaches into this tile. A landmark can cover several tiles.
func over(tile: Vector2i) -> Array:
	var list:=[];var center:=Grid.center(tile.x,tile.y)
	for r in range(maxi(0,tile.y-1),mini(Grid.ROWS,tile.y+2)):
		for c in range(maxi(0,tile.x-1),mini(Grid.COLS,tile.x+2)):
			if not host.grid[r*Grid.COLS+c].land:continue
			for place:Dictionary in for_tile(c,r):
				if place.at.distance_to(place.at.clamp(center-Vector2.ONE*25.0,center+Vector2.ONE*25.0))<place.radius*1.05:list.append(place)
	return list

## Name for the tile information, empty where there is no landmark.
func title(tile: Vector2i) -> String:
	for place:Dictionary in for_tile(tile.x,tile.y):
		var name:=TranslationServer.translate(NAMES[place.kind])
		return name+" · "+TranslationServer.translate("worked") if place.worked else str(name)
	return ""

func glades(tile: Vector2i,overview:=false) -> Array[Vector3]:
	var list:Array[Vector3]=[]
	for place:Dictionary in over(tile):list.append(Vector3(place.at.x,place.radius*(2.1 if place.hill and overview else .95 if place.hill else .90 if place.worked else .74),place.at.y))
	return list

# ---------------------------------------------------------------------- planting

## Distance along a row and between rows, in metres.
const SPACING:={"vine":Vector2(3.6,2.9),"olive":Vector2(6.0,6.0),"apple":Vector2(5.6,5.6),"nut":Vector2(5.0,5.2),"banana":Vector2(4.4,4.6),"cocoa":Vector2(5.2,5.2),"rubber":Vector2(5.0,6.2),"mulberry":Vector2(5.6,5.8),
	"coffee":Vector2(2.0,2.7),"tea":Vector2(1.7,2.5),"pepper":Vector2(2.3,3.0),"cane":Vector2(1.7,2.2),"flax":Vector2(1.55,1.75),"dyes":Vector2(1.35,1.6),"wheat":Vector2(1.55,1.75)}

## 1 in the middle, 0 outside: clumps and bays of a natural stand.
static var drift: FastNoiseLite
static func stand(at: Vector2,u: float,v: float,radius: float,salt: int) -> float:
	if drift==null:
		drift=FastNoiseLite.new();drift.seed=411;drift.frequency=.115;drift.fractal_octaves=2
	# Long rather than round, bent to one side.
	var x:=u/radius;var y:=(v/radius+.22*sin(x*2.6+salt))*(1.18+.25*sin(salt*1.7))
	return clampf(1.22-sqrt(x*x+y*y)*1.16+drift.get_noise_2dv(at)*.85,0.0,1.0)

const TREES:=["olive","apple","nut","banana","cocoa","rubber","mulberry"]

static func jitter(i: int,j: int,salt: int) -> float:
	var v:=sin(i*127.1+j*311.7+salt*74.7)*43758.5453
	return v-floorf(v)

## [atlas position, yaw, variant, scale] of every plant. `stretch` thins and enlarges
## them for the campaign map.
## The rows of a field are asked for by every tile it touches.
static var sown:={}
static func plants(place: Dictionary,stretch: float) -> Array:
	var key:=hash([place.kind,place.at,place.yaw,place.radius,place.variant,place.worked,stretch])
	if not sown.has(key):
		if sown.size()>48:sown.clear()
		sown[key]=sow(place,stretch)
	return sown[key]

static func sow(place: Dictionary,stretch: float) -> Array:
	var list:=[];var gap:Vector2=SPACING[place.kind]*stretch/4.2
	var frame_x:=Vector2(cos(place.yaw),-sin(place.yaw));var frame_y:=Vector2(sin(place.yaw),cos(place.yaw))
	var radius:float=place.radius;var salt:=int(place.variant)*17+int(place.at.x)
	var columns:=ceili(radius/gap.x);var rows:=ceili(radius/gap.y)
	for j in range(-rows,rows+1):
		Aside.breathe()
		for i in range(-columns,columns+1):
			var u:=i*gap.x;var v:=j*gap.y;var turn:=0.0;var size:=lerpf(.88,1.12,jitter(i,j,salt+2))
			if place.worked:
				# Two or three plots with a lane between them, and room for the farm.
				var half:=Vector2(radius*.94,radius*.80)
				if absf(u)>half.x or absf(v)>half.y or absf(u+radius*.20)<gap.x*.55 and place.kind!="vine" or absf(v-radius*.12)<gap.y*.6:continue
				if place.kind=="vine" and absf(u+radius*.20)<gap.x*.5:continue
				if v>radius*.42 and absf(u-radius*.44)<radius*.34:continue
				if Vector2(u,v).length()>radius*1.02:continue
			else:
				var loose:=.80 if place.kind in TREES else .0 if place.kind=="vine" else .35
				u+=(jitter(i,j,salt)-.5)*gap.x*loose;v+=(jitter(i,j,salt+1)-.5)*gap.y*loose
				var here:=stand(place.at+frame_x*u+frame_y*v,u,v,radius,salt)
				if jitter(i,j,salt+3)>smoothstep(.16,.42,here):continue
				turn=0.0 if place.kind in ["vine","tea"] else jitter(i,j,salt+4)*TAU
			var variant:=posmod(j if place.kind!="dyes" else strip(place,u,v),3)
			list.append([place.at+frame_x*u+frame_y*v,place.yaw+turn,variant,size])
	return list

static func drift_at(at: Vector2) -> float:
	stand(at,0,0,1,0)
	return drift.get_noise_2dv(at)

## Which dye grows here: long beds, slightly curved unless a farmer laid them out.
static func strip(place: Dictionary,u: float,v: float) -> int:
	var radius:float=place.radius
	return floori((v+radius+(0.0 if place.worked else sin(u/radius*2.4+int(place.variant))*radius*.16))/(radius*.36))

static func farm_spot(place: Dictionary) -> Vector2:
	return place.at+Vector2(cos(place.yaw),-sin(place.yaw))*place.radius*.44+Vector2(sin(place.yaw),cos(place.yaw))*place.radius*.66

## Colour of the ground under each crop, and how fully it covers the grass.
const SOIL:={"vine":[Color("a39358"),.42],"olive":[Color("b49c6c"),.5],"apple":[Color("86a04c"),.42],"nut":[Color("7d8f45"),.4],"banana":[Color("7d9440"),.45],"cocoa":[Color("86753f"),.38],"rubber":[Color("86824a"),.34],"mulberry":[Color("8fa24f"),.4],
	"coffee":[Color("a07d50"),.42],"tea":[Color("7f9a45"),.55],"pepper":[Color("a5854f"),.42],"cane":[Color("8f8a45"),.55],"flax":[Color("8b98b4"),.5],"dyes":[Color("8d6a45"),.6],"wheat":[Color("bfa659"),.6]}
const STRIPES:=[Color("9c5a54"),Color("bba552"),Color("6d70a0")]

static func soil(place: Dictionary,u: float,v: float,at: Vector2) -> Color:
	var row:Array=SOIL[place.kind];var ink:Color=row[0]
	if place.kind=="dyes":ink=ink.lerp(STRIPES[posmod(strip(place,u*place.radius,v*place.radius),3)],.62)
	var share:=1.0-smoothstep(.80,1.02,maxf(absf(u)/.98,absf(v)/.86)+drift_at(at)*.22) if place.worked else smoothstep(.12,.62,stand(at,u*place.radius,v*place.radius,place.radius,int(place.variant)*17+int(place.at.x)))
	ink.a=float(row[1])*share*(.85 if place.worked else .52)
	return ink
