extends RefCounted
## Stateless geography. Only discoveries and human changes belong in a save.
const Grid=preload("res://scripts/campaign_grid.gd")
const Geo=preload("res://scripts/world_geography.gd")
const Water=preload("res://scripts/mythic_water.gd")
const Weather=preload("res://scripts/local_weather.gd")
const DIRS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const ROOTS:=["Ael","Ber","Car","Dal","Eld","Far","Gar","Hel","Is","Kel","Lor","Mar","Nor","Or","Pel","Rav","Sel","Tor","Ul","Val","Wen","Yar"]
const ENDS:=["ada","ane","ard","avel","den","en","eria","eth","ia","ion","is","lan","mere","ora","os","und","wyn","yr"]
const NAMES:={"delta":"Delta","marsh":"Marshes","volcano":"Caldera","pass":"Pass","oasis":"Oasis","glacier":"Glacier","canyon":"Gorge","fjord":"Fjord","reef":"Reef","lake":"Lake","river":"River","highland":"Range","forest":"Woods","steppe":"Steppe","desert":"Sands","jungle":"Rainforest","polar":"Ice Fields","plain":"Plains","coast":"Coast","falls":"Falls"}
const SITES:={"paintings":"Painted cave","barrow":"Burial mound","circle":"Standing stones","grove":"Sacred grove","adit":"Abandoned mine","ruin":"Fallen sanctuary","wreck":"Stranded wreck","spring":"Hot springs","elder":"Ancient tree","spire":"Stone needles"}
const TRADE:=["fruit","spices","coffee","flax","gems","silk","dyes","cocoa","rubber"]

static func biome(land:bool,mountain:bool,river:bool,h:float,lat:float,wet:float,temperature:float)->String:
	if not land:return "sea"
	var dry:=clampf(1.08-wet*.92,0.,1.)
	if mountain:
		if lat>.72 or h>36:return "snow_mountain"
		return "mesa" if dry>.68 and temperature>.45 else "mountain"
	if lat>.86:return "snow"
	if lat>.73:return "taiga" if wet>.42 else "tundra"
	if river and temperature>.45 and wet>.68 and h<18:return "lush_river"
	if temperature>.72 and dry>.7:return "desert"
	if temperature>.67 and wet>.66:return "jungle"
	if wet>.66:return "forest"
	return "steppe" if dry>.56 else "grassland"

static func name_for(c:int,r:int,seed_value:int)->String:
	return ROOTS[posmod(hash(Vector3i(c,r,seed_value)),ROOTS.size())]+ENDS[posmod(hash(Vector3i(r,seed_value,c+77)),ENDS.size())]

static func prepare(data:Dictionary)->void:
	var cells:Array=data.grid
	var seed_value:=int(data.seed)
	Water.classify_lakes(cells)
	for i in cells.size():
		var cell:Dictionary=cells[i]
		var c:=int(cell.c);var r:=int(cell.r)
		var lat:=float(data.lat[i]);var wet:=float(data.moisture[i]);var heat:=float(data.heat[i])
		var h:=float(cell.h);var river:=bool(cell.get("river",false))
		var zone:=biome(cell.land,cell.mountain,river,h,lat,wet,heat)
		var roll:=Geo.noise(c+379,r-503,seed_value)
		var water:=0;var sea:=0;var high:=0;var slopes:=0;var relief:=0.;var shores:=0
		var next:Dictionary={}
		if river and cell.get("riverTo") is Dictionary:
			next=cells[int(cell.riverTo.r)*Grid.COLS+int(cell.riverTo.c)]
		for d:Vector2i in DIRS:
			var x:=c+d.x;var y:=r+d.y
			if x<0 or y<0 or x>=Grid.COLS or y>=Grid.ROWS:continue
			var other:Dictionary=cells[y*Grid.COLS+x]
			if not other.land:
				water+=1
				if not other.tribalLake:
					sea+=1
					if cell.land:cell.coastDirection=d
			else:
				shores|=1<<DIRS.find(d)
				if float(other.h)>7:slopes+=1
				if float(other.h)>h+5:high|=1<<DIRS.find(d)
				relief=maxf(relief,float(other.h)-h)
		var kind:=""
		if not cell.land:
			if cell.tribalLake:kind="lake"
			elif lat>.53 and slopes>=1 and (shores&5==5 or shores&10==10):kind="fjord"
			elif heat>.61 and lat<.46 and water<4 and h> -10. and roll>.56:kind="reef"
			else:continue
		else:
			if sea>0:cell.seashore=true
			if cell.mountain and relief<1. and lat<.74 and roll>.935:kind="volcano"
			elif cell.mountain and (lat>.71 or h>36) and wet>.28:kind="glacier"
			elif cell.mountain:kind="highland"
			elif not next.is_empty() and not next.land and h<12.:kind="delta"
			elif not next.is_empty() and h-float(next.h)>6.:kind="falls"
			elif river and relief>7. and h>5.:kind="canyon"
			elif (high&5==5 or high&10==10) and h>8.:kind="pass"
			elif h<10. and wet>.69 and lat<.73 and ((water and roll>.4) or river or roll>.95):kind="marsh"
			elif river:kind="river"
			elif zone=="desert" and roll>.90:kind="oasis"
			elif zone in ["tundra","taiga","snow"]:kind="polar"
			elif sea:kind="coast"
			elif zone in ["desert","forest","steppe","jungle"]:kind=zone
			else:kind="plain"
			cell.habitat=zone
			# A patch spans several tiles. Local variation keeps its edge irregular.
			var patch:=Geo.noise(floori(c/4.),floori(r/4.),seed_value+113)
			for k in TRADE:cell.deposits.erase(k)
			var hot:=heat>.58 and lat<.55 and wet>.43
			var crops:Array=[]
			if (h>16 or relief>7.) and patch+.41*roll>.78:crops.append("gems")
			if not cell.mountain and lat<.8 and (zone!="desert" or kind=="oasis"):
				crops.append_array(["flax","dyes","fruit"])
				if hot:crops.append_array(["silk","spices","coffee"])
				if hot and wet>.58:crops.append_array(["rubber","cocoa"])
			if not crops.is_empty():
				cell.deposits[crops[floori(fposmod(patch+roll*.17,1.)*crops.size())]]=true
			if river and (relief>3 or h>8) and roll>.63:cell.traceGood="gold"
			elif sea and zone in ["desert","steppe"] and roll>.4:cell.traceGood="salt"
			elif sea and lat>.44 and lat<.82 and roll>.57:cell.traceGood="amber"
			elif kind=="marsh":cell.traceGood="bog iron"
		cell.ecotype=kind
	# Neighbouring reaches share the same name from headwaters to the mouth.
	# Label connected components once, never during rendering.
	var seen:=PackedByteArray();seen.resize(cells.size())
	for i in cells.size():
		var origin:Dictionary=cells[i]
		if seen[i] or not origin.has("ecotype"):continue
		var queue:Array[int]=[i];seen[i]=1;var head:=0
		var region:=name_for(origin.c,origin.r,seed_value)
		var family:=group(origin)
		while head<queue.size():
			var j:=queue[head];head+=1
			var cell:Dictionary=cells[j]
			cell.region=region
			if cell.ecotype=="volcano":
				for delta:Vector2i in DIRS:
					var p:=Vector2i(cell.c,cell.r)+delta
					if Water.valid(cells,p):cells[p.y*Grid.COLS+p.x].vent={"region":region,"ecotype":"volcano"}
			for d:Vector2i in DIRS:
				var x:=int(cell.c)+d.x;var y:=int(cell.r)+d.y
				if x<0 or y<0 or x>=Grid.COLS or y>=Grid.ROWS:continue
				var k:=y*Grid.COLS+x
				if seen[k] or not cells[k].has("ecotype") or group(cells[k])!=family:continue
				seen[k]=1;queue.append(k)

static func group(cell:Dictionary)->String:
	if cell.get("river",false):return "river"
	return "highland" if cell.ecotype in ["highland","glacier","pass","volcano"] else cell.ecotype

static func place(cell:Dictionary)->String:
	return str(cell.region)+" "+TranslationServer.translate(NAMES[cell.ecotype]) if cell.has("region") else ""

static func deposits(cell:Dictionary,base:Dictionary,start:bool,seed_value:int)->void:
	var n:=Geo.noise(int(cell.c)+48,int(cell.r)+137,seed_value)
	var vein:=Geo.noise(floori(float(cell.c)/3.),floori(float(cell.r)/3.),seed_value+99)
	var kind:=str(cell.ecotype)
	if kind in ["marsh","delta","oasis"]:
		base.water=true;base.game=true
		base.grain=kind!="marsh";base.wood=kind!="delta" or start
	if kind=="marsh":base.ore=true
	if cell.habitat in ["snow","tundra","steppe"] and not cell.mountain:
		base.game=start or cell.get("seashore",false) or n>.42
	if cell.get("river",false) or kind=="marsh":base.clay=true
	if cell.get("traceGood")=="gold":base.ore=true
	if cell.get("traceGood") in ["salt","amber"]:base.stone=true
	base.copper=start or (cell.h>12 and vein+.35*n>.58)
	base.tin=start or (cell.h>14 and vein-.4*n<.24)
	if cell.habitat=="desert" and kind!="oasis" and not start:
		base.grain=false;base.game=n>.4

static func bind_sites(game:Dictionary,cells:Array,create:=false)->void:
	var used:Dictionary={}
	for site:Dictionary in game.get("landmarks",[]):
		var i:=int(site.r)*Grid.COLS+int(site.c)
		if i<0 or i>=cells.size():continue
		var cell:Dictionary=cells[i]
		if site.get("destroyedV276",false):
			cell.relic="ruin";continue
		if site.kind!="ruins" or not cell.has("ecotype"):continue
		if create:
			var kinds:=["circle","barrow","ruin"]
			if cell.get("seashore",false):kinds=["wreck"]
			elif cell.h>14 or cell.ecotype in ["pass","canyon"]:kinds=["adit","spire","paintings","spring"]
			elif cell.habitat in ["forest","jungle","taiga","lush_river"]:kinds=["grove","elder"]
			elif cell.h>8:kinds.append_array(["paintings","spire","adit"])
			var options:=kinds.filter(func(k):return not used.has(k))
			if options.is_empty():options=kinds
			site.relic=options[posmod(hash(str(site.id)+str(game.seed)),options.size())]
			used[site.relic]=true
			match site.relic:
				"adit","spire":site.reward={"stone":28,"gold":18}
				"wreck":site.reward={"wood":30,"gold":22}
				"paintings","circle","grove","elder","spring":site.reward={"science":40}
		if site.has("relic"):
			cell.relic=site.relic
			site.title=str(cell.region)+" · "+TranslationServer.translate(SITES[site.relic])

static func vent_offset(cell:Dictionary)->float:
	return float(posmod(hash(cell.region),12600))

static func eruption(cell:Dictionary,now:float)->bool:
	return cell.get("ecotype")=="volcano" and fposmod(now+vent_offset(cell),12600.)<240.

static func apply_weather(cell:Dictionary,w:Dictionary)->Dictionary:
	if not cell.has("ecotype"):return w
	var kind:=str(cell.ecotype)
	var flood:=Geo.high_water(w.clock)
	var event:=""
	var base_harvest:=float(w.harvest)
	if eruption(cell,w.clock) or (cell.has("vent") and eruption(cell.vent,w.clock)):
		event="Volcanic ash";w.harvest*=.72
	elif kind in ["marsh","delta","river"] and flood:
		event="Spring flood";w.harvest*=.86
	elif kind in ["marsh","delta","river"] and int(w.season)==1:
		w.harvest*=1.08
	elif w.zone=="dry" and w.season==1 and kind!="oasis":
		event="Drought";w.harvest*=.79;w.water+=.06
	elif w.temperature<.16 and kind in ["marsh","lake","river","delta","fjord"]:
		event="Surface ice"
	if kind=="oasis":w.water=maxf(.35,w.water-.04)
	if not event.is_empty():w.event=event
	if w.harvest!=base_harvest:w.localYield=w.harvest/base_harvest
	return w

static func travel(cell:Dictionary,now:float)->float:
	var kind:=str(cell.get("ecotype",""))
	if kind.is_empty():return 1.
	if cell.has("vent") and eruption(cell.vent,now):return .74
	if kind in ["marsh","delta"] and Geo.high_water(now):return .72
	if kind=="marsh":return .83
	if kind=="pass":return .85 if fposmod(now,Weather.YEAR_SECONDS)>=3.*Weather.SEASON_SECONDS else 1.08
	if kind in ["desert","canyon","reef"]:return .90
	return 1.

# Also used by detail resource generation, so saved trees and decorative
# woodland leave exactly the same opening.
static func features(cell:Dictionary,seed_value:int)->Array:
	var result:Array=[]
	if not cell.has("ecotype"):return result
	var c:=int(cell.c);var r:=int(cell.r)
	var angle:=Geo.noise(c+155,r+445,seed_value)*TAU
	var center:=Grid.center(c,r)
	var axis:=Vector2.from_angle(angle)
	match cell.ecotype:
		"volcano":feature(result,"caldera",center,17.,10.,angle)
		"glacier":
			# Broken ice shows in a few places of a glacier, not on every tile of it.
			if Geo.noise(c-73,r+218,seed_value)>.72:
				for j in 2:feature(result,"serac",center+axis*(j-.5)*8.,6.5-j*1.6,2.4+j*.5,angle+.36*j)
		"oasis":feature(result,"oasis",center+axis*11.,6.,4.,angle)
		"marsh","delta":
			for j in 3:
				feature(result,"bog",center+axis.rotated(2.2*j)*14.,3.+j,2.,angle+j)
		"reef":
			for j in 4:feature(result,"coral",center+axis*(j-1.5)*7.+axis.orthogonal()*sin(j)*4.,5.,1.4,angle+j)
		"highland","pass","canyon":
			if angle>4.:feature(result,"rim",center-axis*11.,3.,3.,angle)
	if cell.has("relic"):
		var position:=center-axis.orthogonal()*11.
		if cell.relic=="wreck" and cell.has("coastDirection"):
			position=center+Vector2(cell.coastDirection)*17.
		feature(result,cell.relic,position,3.7,3.8,angle)
	return result

static func feature(result:Array,kind:String,at:Vector2,width:float,height:float,angle:float)->void:
	result.append({"kind":kind,"at":at,"size":Vector3(width,height,width),"yaw":angle,"variant":0,"setting":"atlas"})

# Deepen narrow cold inlets and steepen their flanks before river routing.
# Preserve the passability class and the coastal starting plateaus.
static func fjord_relief(data:Dictionary)->void:
	var h:PackedFloat32Array=data.heights
	var original:=h.duplicate()
	for r in range(1,Grid.ROWS-1):
		for c in range(1,Grid.COLS-1):
			var i:=r*Grid.COLS+c
			if original[i]>=1. or data.lat[i]<.53:continue
			for axis:int in [1,Grid.COLS]:
				if minf(original[i-axis],original[i+axis])<1. or maxf(original[i-axis],original[i+axis])<7.:continue
				var along:=Grid.COLS if axis==1 else 1
				if original[i-along]>=1. and original[i+along]>=1.:continue
				var safe:=true
				for start:Dictionary in data.coastal_starts:
					if maxi(absi(c-start.c),absi(r-start.r))<=4:
						safe=false;break
				if not safe:break
				h[i]=minf(h[i],-10.)
				for j:int in [i-axis,i+axis]:
					if original[j]<=30.:h[j]=maxf(h[j],minf(29.,original[j]*1.36+6.))
	data.heights=h
