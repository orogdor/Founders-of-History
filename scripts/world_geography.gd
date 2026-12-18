class_name WorldGeography
extends RefCounted
const Heap = preload("res://scripts/min_priority_queue.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const STEPS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

static func noise(c: float, r: float, seed: int) -> float:
	var n := sin(c*127.1+r*311.7+seed*0.017)*43758.5453
	return n-floor(n)

static func drainage(cells: Array, seed: int, starts: Array, natural := true, river_width := true, expanded := false, rainfall := PackedFloat32Array()) -> Dictionary:
	var n := cells.size()
	var visited := PackedByteArray(); visited.resize(n); visited.fill(0)
	var down := PackedInt32Array(); down.resize(n); down.fill(-1)
	var accumulation := PackedFloat64Array(); accumulation.resize(n); accumulation.fill(1.0)
	# Use local runoff as the headwater contribution. A large upstream
	# catchment can still carry water through an otherwise dry basin.
	if not rainfall.is_empty():
		for i in n:
			var runoff := .10+smoothstep(.26,.86,rainfall[i])
			if cells[i].mountain: runoff += .18
			accumulation[i] = runoff
	var filled := PackedFloat64Array(); filled.resize(n)
	var order: Array[int] = []
	var heap := Heap.new()
	for i in n:
		var p: Dictionary = cells[i]
		if not p.land or p.c == 0 or p.r == 0 or p.c == Grid.COLS-1 or p.r == Grid.ROWS-1:
			visited[i] = 1
			filled[i] = p.h
			heap.push(filled[i],i)
	while heap.size() > 0:
		var i: int = heap.pop()
		order.append(i)
		var p: Dictionary = cells[i]
		for direction in STEPS:
			var c: int = p.c + direction.x
			var r: int = p.r + direction.y
			if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
			var j: int = r*Grid.COLS+c
			if visited[j] != 0: continue
			visited[j] = 1
			down[j] = i
			# On filled depressions uniform steps give long Manhattan
			# canals. A tiny positive local cost breaks ties without cycles.
			var step := .00001
			if not rainfall.is_empty() and cells[j].h<=filled[i]:
				step *= .12+pow(noise(c,r,seed),2.)*4.
			filled[j] = maxf(cells[j].h,filled[i]+step)
			heap.push(filled[j],j)
	for k in range(order.size()-1,-1,-1):
		var i: int = order[k]
		if down[i] >= 0: accumulation[down[i]] += accumulation[i]
	var has_sea := false
	for cell in cells:
		if not cell.land: has_sea = true; break
	var threshold := (37 if natural else 24) if has_sea else 100
	if not expanded and not rainfall.is_empty() and has_sea:
		# A single broad inland shield has much larger drainage basins.
		threshold = 55
	if expanded:
		# Extend connected tributaries down the original flow graph. Choose
		# the catchment threshold nearest 1.5 times the old river coverage.
		var flows := PackedInt32Array()
		flows.resize(threshold+1)
		for i in n:
			if cells[i].land and down[i]>=0 and (river_width or cells[i].h>=1.5):
				flows[mini(threshold,int(accumulation[i]))] += 1
		var reached := flows[threshold]
		# Extra lowland lakes intercept some upstream catchments on the
		# tectonic map before they reach the original stream threshold.
		var target := reached*(1.72 if river_width else 1.52)
		while threshold>3 and reached<target:
			var extra := flows[threshold-1]
			if reached+extra-target > target-reached: break
			reached += extra
			threshold -= 1
	var rivers := 0
	for i in n:
		var cell: Dictionary = cells[i]
		var d := down[i]
		if not cell.land or d < 0 or accumulation[i] < threshold or (cell.h < 1.5 and not river_width): continue
		var near_start := false
		for start in starts:
			if abs(start.c-cell.c)+abs(start.r-cell.r) < 2: near_start = true; break
		if near_start: continue
		var to: Dictionary = cells[d]
		cell.river = true
		cell.riverTo = {"c":to.c,"r":to.r}
		cell.riverFlow = floori(accumulation[i]+0.5)
		cell.riverWidth = clampf(1.7+sqrt(accumulation[i])*0.31,2.2,9) if natural else clampf(2.2+sqrt(accumulation[i])*0.38,2.3,10)
		if river_width:
			cell.riverWidth = clampf(1.3+pow(maxf(0,accumulation[i]-threshold),0.62)*0.4,1.3,16)
			cell.riverNavigable = cell.riverWidth >= 6
		if natural:
			cell.riverClass = "major" if accumulation[i]>440 else ("river" if accumulation[i]>135 else "stream")
			cell.riverSource = accumulation[i] < threshold*1.7
			cell.tributaryFlow = floori(accumulation[i]+0.5)
		cell.riverDir = "h" if to.c != cell.c else "v"
		var regular := false
		if natural:
			regular = accumulation[i]<250 and floori(accumulation[i]+noise(cell.c*7,cell.r*17,seed)*29+0.5)%13 == 0
		else:
			regular = floori(accumulation[i]+noise(cell.c*7,cell.r*17,seed)*19+0.5)%7 == 0
		var close := false
		for start in starts:
			if abs(start.c-cell.c)+abs(start.r-cell.r) <= 3: close = true; break
		cell.ford = not cell.mountain and (cell.get("ford",false) or regular or close)
		rivers += 1
	return {"riverCells": rivers, "totalCells": n, "drainageDown": down, "accumulation": accumulation}

static func traversable(cell: Dictionary) -> bool:
	return cell.land and not cell.mountain and (not cell.get("river",false) or (cell.get("ford",false) and not cell.get("floodedFord",false)) or cell.get("bridge",false))

static func components(cells: Array) -> Dictionary:
	# A passable horizontal run is connected; vertical links exist only
	# where successive runs overlap. Preserve row-major component IDs.
	var flags:=PackedInt32Array();flags.resize(cells.size());flags.fill(-1)
	var sizes:Array[int]=[]
	var parents:=PackedInt32Array([0])
	var runs:Array[Vector3i]=[]
	var prior_first:=0;var prior_end:=0
	var open:=PackedByteArray();open.resize(cells.size())
	for i in cells.size():open[i]=1 if traversable(cells[i]) else 0
	for r in mini(Grid.ROWS,ceili(float(cells.size())/Grid.COLS)):
		var offset:=r*Grid.COLS
		var row:=open.slice(offset,mini(offset+Grid.COLS,open.size()))
		var prev:=prior_first
		var x:=0
		while x<row.size():
			if row[x]==0:x+=1;continue
			var end:=row.find(0,x)
			if end<0:end=row.size()
			var id:=parents.size();parents.append(id)
			while prev<prior_end and runs[prev].y<=offset-Grid.COLS+x:prev+=1
			var i:=prev
			while i<prior_end and runs[i].x<offset-Grid.COLS+end:
				var p:=runs[i].z
				while parents[p]!=p:
					parents[p]=parents[parents[p]]
					p=parents[p]
				var joined:=mini(parents[id],p)
				parents[p]=joined
				parents[parents[id]]=joined
				parents[id]=joined
				i+=1
			runs.append(Vector3i(offset+x,offset+end,id))
			x=end
		prior_first=prior_end
		prior_end=runs.size()
	var labels:=PackedInt32Array();labels.resize(parents.size())
	for run in runs:
		var id:=run.z
		if parents[id]==id:
			labels[id]=sizes.size();sizes.append(0)
		else:labels[id]=labels[parents[id]]
		var component:=labels[id]
		sizes[component]+=run.y-run.x
		for i in range(run.x,run.y):flags[i]=component
	return {"flags":flags,"sizes":sizes}

static func open_starting_passages(cells: Array, starts: Array, min_region := 120, join_small := false) -> Array:
	var waypoints: Array = []
	for start in starts:
		var comp := components(cells)
		var flags: PackedInt32Array = comp.flags
		var sizes: Array = comp.sizes
		var at: int = int(start.r)*Grid.COLS+int(start.c)
		if at < 0 or at >= cells.size() or not cells[at].land: continue
		if flags[at] >= 0 and sizes[flags[at]] >= min_region: continue
		var heap := Heap.new()
		var distance := PackedFloat64Array(); distance.resize(cells.size()); distance.fill(INF)
		var parent := PackedInt32Array(); parent.resize(cells.size()); parent.fill(-1)
		distance[at] = 0.0; heap.push(0,at)
		# On a rugged island several small valleys may together offer
		# enough room even if no single one reaches the normal threshold.
		var exits: Array[int] = []
		var connected := {}
		var room := 0
		while heap.size() > 0:
			var cost: float = heap.keys[0]
			var i: int = heap.pop()
			if cost > distance[i]+0.0000001: continue
			var region := flags[i]
			if region>=0 and not connected.has(region):
				if sizes[region]>=min_region:
					exits.assign([i])
					break
				if join_small:
					connected[region] = true
					room += sizes[region]
					if i!=at: exits.append(i)
					if room>=min_region: break
			var c := i%Grid.COLS
			var r := floori(float(i)/Grid.COLS)
			for direction in STEPS:
				var x: int = c+direction.x
				var y: int = r+direction.y
				if x < 0 or y < 0 or x >= Grid.COLS or y >= Grid.ROWS: continue
				var j := y*Grid.COLS+x
				var p: Dictionary = cells[j]
				if not p.land: continue
				var weight := 3.6 if p.mountain else (2.2 if p.get("river",false) and not p.get("ford",false) and not p.get("bridge",false) else 1.0)
				var d := cost+weight
				if d < distance[j]: distance[j] = d; parent[j] = i; heap.push(d,j)
		for target in exits:
			var opened := 0
			var length := 0
			var k := target
			while k != at and k >= 0:
				var p: Dictionary = cells[k]
				if p.mountain: p.mountain = false; p.h = minf(26,p.h); p.biome = "plains"; opened += 1
				if p.get("river",false) and not p.get("ford",false) and not p.get("bridge",false): p.ford = true; opened += 1
				length += 1
				k = parent[k]
			waypoints.append({"from":start.duplicate(),"to":{"c":target%Grid.COLS,"r":floori(float(target)/Grid.COLS)},"length":length,"opened":opened})
	return waypoints

static func wiggle(c: int, r: int) -> float:
	var n := sin(c*12.9898+r*78.233)*43758.5453
	return n-floor(n)

static func lake_outlets(cells: Array, seed: int, starts: Array, min_size := 10, chance := 0.6) -> int:
	var n := cells.size()
	var comp := PackedInt32Array(); comp.resize(n); comp.fill(-1)
	var sizes: Array[int] = []
	var edges: Array[bool] = []
	for i in n:
		if cells[i].land or comp[i] >= 0: continue
		var id := sizes.size()
		var size := 0
		var touches := false
		var stack: Array[int] = [i]
		comp[i] = id
		while not stack.is_empty():
			var j: int = stack.pop_back()
			size += 1
			var p: Dictionary = cells[j]
			if p.c == 0 or p.r == 0 or p.c == Grid.COLS-1 or p.r == Grid.ROWS-1: touches = true
			for direction in STEPS:
				var c: int = p.c+direction.x
				var r: int = p.r+direction.y
				if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
				var k := r*Grid.COLS+c
				if comp[k] < 0 and not cells[k].land: comp[k] = id; stack.append(k)
		sizes.append(size); edges.append(touches)
	var outlets := 0
	for id in sizes.size():
		if edges[id] or sizes[id] > 600 or sizes[id] < min_size: continue
		var any := comp.find(id)
		var p0: Dictionary = cells[any]
		if noise(p0.c*3+11,p0.r*5+7,seed) > chance: continue
		var distance := PackedFloat64Array(); distance.resize(n); distance.fill(INF)
		var previous := PackedInt32Array(); previous.resize(n); previous.fill(-1)
		var heap := Heap.new()
		for i in n:
			if comp[i] != id: continue
			for direction in STEPS:
				var c: int = cells[i].c+direction.x
				var r: int = cells[i].r+direction.y
				if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
				var k := r*Grid.COLS+c
				if cells[k].land and not cells[k].mountain and distance[k] > cells[k].h:
					distance[k] = cells[k].h; previous[k] = i; heap.push(distance[k],k)
		var end := -1
		while heap.size() > 0:
			var d: float = heap.keys[0]
			var i: int = heap.pop()
			if d > distance[i]: continue
			var reached := -1
			for direction in STEPS:
				var c: int = cells[i].c+direction.x
				var r: int = cells[i].r+direction.y
				if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
				var k := r*Grid.COLS+c
				if not cells[k].land and comp[k] != id and (edges[comp[k]] or sizes[comp[k]] > 600): reached = k; break
			if reached >= 0: end = i; previous[reached] = i; break
			if d > 4000: break
			for direction in STEPS:
				var c: int = cells[i].c+direction.x
				var r: int = cells[i].r+direction.y
				if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
				var k := r*Grid.COLS+c
				if not cells[k].land or cells[k].mountain: continue
				var next := d+1+maxf(0,cells[k].h)*0.6+wiggle(cells[k].c,cells[k].r)*4
				if next < distance[k]: distance[k] = next; previous[k] = i; heap.push(next,k)
		if end < 0: continue
		var path: Array[int] = []
		var i := end
		while i >= 0 and cells[i].land:
			path.append(i)
			i = previous[i]
		path.reverse()
		if path.size() < 2 or path.size() > 90: continue
		var sea_index := -1
		for k in n:
			if previous[k] == end and not cells[k].land and comp[k] != id: sea_index = k; break
		if sea_index < 0: continue
		var width := minf(16,7+sizes[id]*0.08)
		for k in path.size():
			var cell: Dictionary = cells[path[k]]
			var to: Dictionary = cells[path[k+1]] if k < path.size()-1 else cells[sea_index]
			var near := false
			for start in starts:
				if abs(start.c-cell.c)+abs(start.r-cell.r) < 2: near = true; break
			if near: continue
			cell.river = true
			cell.riverTo = {"c":to.c,"r":to.r}
			cell.riverDir = "h" if to.c != cell.c else "v"
			cell.riverWidth = minf(16,maxf(cell.get("riverWidth",0),width+k*0.04))
			cell.riverNavigable = true
			cell.riverClass = "major"
			cell.lakeOutletV275 = true
			cell.riverFlow = maxf(cell.get("riverFlow",0),sizes[id]*12)
			cell.ford = not cell.mountain and cell.get("ford",false) and k%9 == 4
		outlets += 1
	return outlets

static func traversable_cell(cell: Dictionary, _position: Vector2i) -> bool:
	return traversable(cell)

# Each season lasts three game days. The last two days of spring carry snowmelt.
static func high_water(time: float) -> bool:
	var day:=posmod(floori(time/1440.0),12)
	return day==1 or day==2

static func set_ford_floods(cells: Array,active: bool) -> bool:
	var changed:=false
	for cell: Dictionary in cells:
		if not cell.get("ford",false):continue
		var state: bool=active and not cell.get("bridge",false)
		if state==bool(cell.get("floodedFord",false)):continue
		cell.floodedFord=state
		changed=true
	return changed

static func ford_detour(cells: Array,tile: Vector2i) -> int:
	# Compare the two opposing dry banks with and without a direct crossing.
	var bank_pairs: Array=[]
	for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
		var a: Vector2i=tile-axis;var b: Vector2i=tile+axis
		if a.x<0 or a.y<0 or a.x>=Grid.COLS or a.y>=Grid.ROWS or b.x<0 or b.y<0 or b.x>=Grid.COLS or b.y>=Grid.ROWS:continue
		var left: Dictionary=cells[a.y*Grid.COLS+a.x];var right: Dictionary=cells[b.y*Grid.COLS+b.x]
		if left.get("river",false) or right.get("river",false) or not traversable(left) or not traversable(right):continue
		bank_pairs.append([a,b])
	if bank_pairs.is_empty():return 0
	var best:=2147483647
	for pair: Array in bank_pairs:
		var route: Variant=Grid.find_path(cells,pair[0],pair[1],func(cell,p):
			return p!=tile and traversable(cell) and (not cell.get("ford",false) or cell.get("bridge",false)))
		if route!=null:best=mini(best,route.size()-2)
	return -1 if best==2147483647 else maxi(0,best)
