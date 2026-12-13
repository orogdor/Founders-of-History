extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Water=preload("res://scripts/mythic_water.gd")
const FOUR=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
const BIG_FOREST:=8

static func forest(cell:Dictionary)->bool:
	return cell.get("land",false) and not cell.get("mountain",false) and not cell.get("river",false) and str(cell.get("biome",cell.get("visualBiome",""))) in ["forest","taiga","jungle","woodland"]

# Large relative to the generated map, rather than a fixed discharge that
# would only work on one terrain generator or map size.
static func prepare(grid:Array)->Dictionary:
	var flows:Array[float]=[]
	var seen:Dictionary={}
	var woodland:Dictionary={}
	for i in grid.size():
		var cell:Dictionary=grid[i]
		var flow:=float(cell.get("riverFlow",0))
		if cell.get("river",false) and flow>0.:flows.append(flow)
		if seen.has(i) or not forest(cell):continue
		var queue:Array[int]=[i];seen[i]=true;var cursor:=0
		while cursor<queue.size():
			var current:=queue[cursor];cursor+=1
			var point:=Vector2i(current%Grid.COLS,floori(float(current)/Grid.COLS))
			for offset:Vector2i in FOUR:
				var p:=point+offset
				if not Water.valid(grid,p):continue
				var next:=p.y*Grid.COLS+p.x
				if seen.has(next) or not forest(grid[next]):continue
				seen[next]=true;queue.append(next)
		if queue.size()<BIG_FOREST:continue
		for member:int in queue:woodland[Vector2i(member%Grid.COLS,floori(float(member)/Grid.COLS))]=true
	flows.sort()
	return {"woodland":woodland,"river_min":flows[clampi(floori(flows.size()*.65),0,maxi(0,flows.size()-1))] if not flows.is_empty() else INF}

static func at(grid:Array,index:Dictionary,point:Vector2i,source:Dictionary)->String:
	if source.is_empty():return ""
	if source.kind=="river":
		var river:=Water.at(grid,Vector2i(int(source.c),int(source.r)))
		var flow:=float(river.get("riverFlow",0))
		if flow>0. and flow>=float(index.get("river_min",INF)):return "major_river"
	var woods:Dictionary=index.get("woodland",{})
	var here:=woods.has(point)
	for offset:Vector2i in FOUR:
		if woods.has(point+offset)!=here:return "forest_edge"
	return str(source.kind)

static func preferred(kind:String)->bool:
	return kind in ["major_river","forest_edge"]
