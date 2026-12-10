extends RefCounted
## Wells do not exist in tribal villages. Mark enclosed lakes once per generated
## geography and choose a spring/river/lake bank reachable on foot, never the sea.
const Grid=preload("res://scripts/campaign_grid.gd")
const Geo=preload("res://scripts/world_geography.gd")
const STEPS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const MAX_LEGACY_BANK_WALK:=3
const MAX_WATER:=16.0
const SUPPLY_INTERVAL:=30.0
const WORK_INTERVAL:=90.0

static func tribe(kind: String) -> bool:
	return kind in ["orc","goblin"]

static func valid(grid: Array,p: Vector2i) -> bool:
	return p.x>=0 and p.x<Grid.COLS and p.y>=0 and p.y<Grid.ROWS and p.y*Grid.COLS+p.x<grid.size()

static func at(grid: Array,p: Vector2i) -> Dictionary:
	return grid[p.y*Grid.COLS+p.x] if valid(grid,p) else {}

static func classify_lakes(grid: Array) -> void:
	if grid.is_empty() or grid[0].has("tribalLake"):return
	for cell: Dictionary in grid:cell.tribalLake=false
	var visited:=PackedByteArray();visited.resize(grid.size())
	for i in grid.size():
		if visited[i] or grid[i].land:continue
		var queue: Array[int]=[i];visited[i]=1;var head:=0;var ocean:=false
		while head<queue.size():
			var q: int=queue[head];head+=1
			var p:=Vector2i(int(grid[q].c),int(grid[q].r))
			if p.x==0 or p.y==0 or p.x==Grid.COLS-1 or p.y==Grid.ROWS-1:ocean=true
			for d: Vector2i in STEPS:
				var n:=p+d
				if not valid(grid,n):continue
				var j:=n.y*Grid.COLS+n.x
				if visited[j] or grid[j].land:continue
				visited[j]=1;queue.append(j)
		# Same threshold as the atlas lake-outlet generator. A large interior
		# sea is not a freshwater lake even if it never touches the map edge.
		if not ocean and queue.size()<=600:
			for j: int in queue:grid[j].tribalLake=true

# Orcs favour woodland margins, not the middle of unbroken forest. This is a
# soft site preference: a dry, reachable drinking-water bank is still mandatory.
static func forest_edge(grid:Array,p:Vector2i) -> bool:
	var tree:=false;var open:=false
	for delta:Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		var cell:=at(grid,p+delta)
		if cell.is_empty() or not Geo.traversable(cell):continue
		if cell.get("biome","") in ["forest","taiga","jungle"]:tree=true
		else:open=true
	return tree and open

static func source_kind(cell: Dictionary) -> String:
	if cell.get("spring",false) and cell.get("land",false):return "spring"
	if cell.get("river",false) and cell.get("land",false):return "river"
	if cell.get("tribalLake",false):return "lake"
	return ""

static func bank(grid: Array,p: Vector2i) -> Dictionary:
	var cell:=at(grid,p)
	if cell.is_empty() or not Geo.traversable(cell):return {}
	var kind:=source_kind(cell)
	if kind!="" and cell.land:return {"c":p.x,"r":p.y,"bankC":p.x,"bankR":p.y,"kind":kind,"walk":0}
	for d: Vector2i in STEPS:
		var q:=p+d;var water:=at(grid,q)
		if water.is_empty() or water.get("mountain",false):continue
		kind=source_kind(water)
		if not kind.is_empty():return {"c":q.x,"r":q.y,"bankC":p.x,"bankR":p.y,"kind":kind,"walk":0}
	return {}

static func nearest(grid: Array,p: Vector2i,limit:=MAX_LEGACY_BANK_WALK) -> Dictionary:
	var cell:=at(grid,p)
	if cell.is_empty() or not Geo.traversable(cell):return {}
	var seen:={p:true}
	var frontier: Array[Vector2i]=[p]
	var first:={p:p}
	for distance in range(limit+1):
		var next: Array[Vector2i]=[]
		for q: Vector2i in frontier:
			var candidate:=bank(grid,q)
			if not candidate.is_empty():
				candidate.walk=distance;candidate.stepC=first[q].x;candidate.stepR=first[q].y
				return candidate
			if distance==limit:continue
			for d: Vector2i in STEPS:
				var n:=q+d
				if seen.has(n):continue
				var c:=at(grid,n)
				if c.is_empty() or not Geo.traversable(c):continue
				seen[n]=true;first[n]=n if q==p else first[q];next.append(n)
		frontier=next
	return {}

static func sync_site(site: Dictionary,grid: Array,move_anchor:=false) -> void:
	if not tribe(str(site.kind)) or grid.is_empty():return
	var p:=Vector2i(int(site.c),int(site.r))
	var source:=nearest(grid,p)
	site.waterSource=source
	site.waterTile=[p.x,p.y]
	# Old saves keep their village, supplies, injuries and discoveries. They
	# receive a water route or a shortage, never a new position on load.
	if not site.has("waterStore"):site.waterStore=8.0
	if not site.has("workshopTools"):site.workshopTools=0.0
	if not site.has("nextWaterAt"):site.nextWaterAt=0.0
	if not site.has("nextWorkAt"):site.nextWorkAt=0.0
	if move_anchor and not source.is_empty() and not at(grid,p).get("river",false):
		var toward:=Vector2(float(source.c)-p.x,float(source.r)-p.y)
		if toward.length_squared()==1.0 and int(source.walk)==0:
			site.x=clampf(float(site.x)*.42+toward.x*65.,-81.,81.)
			site.z=clampf(float(site.z)*.42+toward.y*57.,-67.,67.)
	if not site.has("villageStyle"):
		site.villageStyle=style_for(site,grid)

static func wet_bank(cell: Dictionary) -> bool:
	return cell.get("biome","") in ["marsh","swamp","bog","floodplain"] or float(cell.get("h",20.))<=8.5

static func style_for(site: Dictionary,grid: Array) -> String:
	if site.kind=="orc":return "orc"
	var p:=Vector2i(int(site.c),int(site.r));var cell:=at(grid,p)
	var water: Dictionary=site.get("waterSource",{})
	var wet: bool=not water.is_empty() and int(water.walk)==0 and wet_bank(cell)
	return "stilt" if wet else "sod"

static func supply(site: Dictionary,grid: Array,now: float) -> void:
	if not site.has("waterStore"):return
	var p:=[int(site.c),int(site.r)]
	if site.get("waterTile",[])!=p:
		site.erase("villageStyle")
		sync_site(site,grid)
	if now<float(site.nextWaterAt):return
	site.nextWaterAt=now+SUPPLY_INTERVAL
	var source: Dictionary=site.get("waterSource",{})
	var collect:=0. if source.is_empty() else 5. if int(source.walk)==0 else 3.
	var living:=0
	for person: Dictionary in site.get("members",[]):
		if float(person.get("hp",0.))>0.:living+=1
	var consumed:=ceili(living/2.)
	site.waterStore=clampf(float(site.waterStore)+collect-consumed,0.,MAX_WATER)

static func dry(site: Dictionary) -> bool:
	return site.has("waterStore") and float(site.waterStore)<=0.

static func workshop(site: Dictionary,now: float,busy:=false) -> void:
	if not site.has("workshopTools") or now<float(site.nextWorkAt) or busy or dry(site):return
	site.nextWorkAt=now+WORK_INTERVAL
	var stores: Dictionary=site.get("campStores",{})
	if float(stores.get("wood",0.))<4. or float(site.workshopTools)>=8.:return
	stores.wood-=1.
	site.workshopTools+=1.
