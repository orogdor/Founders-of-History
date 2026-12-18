extends RefCounted

const Grid = preload("res://scripts/campaign_grid.gd")
const Terrain = preload("res://scripts/world_terrain.gd")
const Rivers = preload("res://scripts/world_rivers.gd")
const Layout = preload("res://scripts/landform_layout.gd")
const STEP := 10.0
const BIN := 32.0
var by_tile: Dictionary = {}
var channels: Dictionary = {}
var crossings: Dictionary = {}
var sensitive_sources: Dictionary = {}

func rebuild(host: Node) -> void:
	by_tile.clear()
	channels.clear()
	crossings.clear()
	sensitive_sources.clear()
	for source: Dictionary in host.world_river_graph.sources:
		var points := Rivers.sample(host.grid,host.world_height_samples,source,host.world_river_graph)
		for j in range(1,points.size()):
			var a := Vector2(points[j-1].x,points[j-1].z)
			var b := Vector2(points[j].x,points[j].z)
			if a.distance_squared_to(b)<0.001:continue
			var width := maxf(points[j-1].width,points[j].width)
			var segment := {"a":a,"b":b,"width":width,"source":Rivers.index_of(source)}
			var bounds := Rect2(a,Vector2.ZERO).expand(b).grow(width+16.0)
			var lo := bin_at(bounds.position)
			var hi := bin_at(bounds.end)
			for z in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var key := Vector2i(x,z)
					if not channels.has(key):channels[key]=[]
					channels[key].append(segment)
	var occupied: Dictionary = {}
	var heights: PackedFloat32Array = host.world_height_samples
	var spacing := 8
	if host.game.get("landscapeVersion",0)>0:
		spacing = 5 if host.game.get("type")=="tectonic" else 6
	for z in range(1,Grid.ROWS-1,spacing):
		for x in range(1,Grid.COLS-1,spacing):
			var best := Vector2i(-1,-1)
			var score := 3.2
			for r in range(z,mini(z+spacing,Grid.ROWS-1),2):
				for c in range(x,mini(x+spacing,Grid.COLS-1),2):
					var cell: Dictionary = host.grid[r*Grid.COLS+c]
					if occupied.has(Vector2i(c,r)) or not cell.land or cell.h<16.0:continue
					var relief := downhill(heights,Grid.center(c,r)).length()
					if relief>score:
						score=relief
						best=Vector2i(c,r)
			if best.x>=0:build_belt(host,best,occupied)
	for id: int in crossings:
		var cell: Dictionary = host.grid[id]
		var banks: Array = []
		Layout.add_gorge(banks,Rivers.sample(host.grid,heights,cell,host.world_river_graph),id,crossings[id].relief)
		store_dry_runs(host,banks)

func bin_at(p: Vector2) -> Vector2i:
	return Vector2i((p/BIN).floor())

func clearance(p: Vector2) -> float:
	var nearest := INF
	for segment: Dictionary in channels.get(bin_at(p),[]):
		var foot := Geometry2D.get_closest_point_to_segment(p,segment.a,segment.b)
		nearest=minf(nearest,p.distance_to(foot)-segment.width)
	return nearest

func open_span(span: Dictionary, width: float) -> bool:
	# Margin includes the foot of the mesh plus half the interval between samples.
	var margin := width*1.14+Vector2(span.a).distance_to(span.b)*0.25
	return clearance(span.at)>margin and clearance(span.a)>margin and clearance(span.b)>margin

func downhill(heights: PackedFloat32Array,p: Vector2) -> Vector2:
	# A broad baseline follows the hillside across small cuts in the riverbed.
	return Vector2(Terrain.height_at(heights,p.x-38,p.y)-Terrain.height_at(heights,p.x+38,p.y),
		Terrain.height_at(heights,p.x,p.y-38)-Terrain.height_at(heights,p.x,p.y+38))

func trace(host: Node,start: Vector2,front: Vector2,side: float,occupied: Dictionary) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var p := start
	var direction := front.orthogonal()*side
	var heights: PackedFloat32Array = host.world_height_samples
	for step in 30:
		var slope := downhill(heights,p)
		if slope.length()<1.25 or slope.normalized().dot(front)<0.35:break
		direction=direction.lerp(slope.normalized().orthogonal()*side,0.42).normalized()
		p+=direction*STEP
		var owner: Variant = Grid.cell_at(p.x,p.y)
		if owner==null or occupied.has(owner) or not host.grid[owner.y*Grid.COLS+owner.x].land:break
		if Terrain.height_at(heights,p.x,p.y)<6.0:break
		points.append(p)
	return points

func build_belt(host: Node,seed_tile: Vector2i,occupied: Dictionary) -> void:
	var start := Grid.center(seed_tile.x,seed_tile.y)
	var heights: PackedFloat32Array = host.world_height_samples
	var front := downhill(heights,start).normalized()
	var points := trace(host,start,front,-1.0,occupied)
	points.reverse()
	points.append(start)
	points.append_array(trace(host,start,front,1.0,occupied))
	if points.size()<(15 if host.game.get("landscapeVersion",0)>0 else 19):return
	var crests: Array[float] = []
	for j in points.size():
		var relief := downhill(heights,points[j]).dot(front)
		var taper := smoothstep(0.0,3.8,mini(j,points.size()-1-j))
		crests.append(lerpf(-1.1,clampf(relief*0.68,3.2,12.5),taper))
	var spans: Array = []
	var salt := seed_tile.y*Grid.COLS+seed_tile.x
	# Reserve and cross rivers using the traced contour. Weathering only
	# reshapes exposed rock on tall, dry slopes.
	var rim: Array[Vector2] = points.duplicate()
	if rim.size()>=30 and crests.max()>9.0:
		weather_upland_rim(host,rim,crests,front,hash(Vector3i(seed_tile.x,seed_tile.y,host.game.seed)))
	Layout.append_bank(spans,rim,crests,front,4.6,salt,"terrace")
	for span: Dictionary in spans:
		span["belt"]=seed_tile
		for segment: Dictionary in channels.get(bin_at(span.at),[]):
			sensitive_sources[segment.source]=true
			var hit: Variant = Geometry2D.segment_intersects_segment(span.a,span.b,segment.a,segment.b)
			if hit==null:continue
			var source: Dictionary = host.grid[segment.source]
			var target := Rivers.cell_at(host.grid,source.riverTo)
			if source.get("ford",false) or source.get("bridge",false) or target.get("ford",false) or target.get("bridge",false):continue
			if not target.get("land",false):continue
			var relief := clampf(downhill(heights,hit).dot(front)*0.77,3.8,12.5)
			crossings[segment.source]={"at":hit,"belt":seed_tile,"relief":relief}
	store_dry_runs(host,spans)
	for p: Vector2 in points:
		var owner: Vector2i = Grid.cell_at(p.x,p.y)
		occupied[owner]=true

# Alternating resistant shelves and soil-filled gullies share one bedrock
# contour. The recesses are asymmetric and independent of tile boundaries.
func weather_upland_rim(host: Node,rim: Array[Vector2],crests: Array[float],front: Vector2,seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var erosion := PackedFloat32Array()
	erosion.resize(rim.size())
	var center := rng.randf_range(3.0,7.0)
	while center<rim.size()-1:
		var left := rng.randf_range(1.7,4.8)
		var right := rng.randf_range(2.2,5.1)
		for j in range(maxi(0,floori(center-left)),mini(rim.size(),ceili(center+right)+1)):
			var distance := (center-j)/left if j<center else (j-center)/right
			erosion[j]=maxf(erosion[j],1.0-smoothstep(0.13,1.0,distance))
		center+=right+rng.randf_range(3.2,8.5)
	for j in range(1,rim.size()-1):
		var p := rim[j]
		var strength := smoothstep(3.5,8.0,crests[j])*smoothstep(14.0,24.0,clearance(p))
		if strength<=0.0:continue
		var exposed := 1.0-erosion[j]
		var new_point := p+front*(lerpf(-9.0,2.4,exposed)+rng.randf_range(-1.3,1.3))*strength
		var tile: Variant = Grid.cell_at(new_point.x,new_point.y)
		if tile==null or not host.grid[tile.y*Grid.COLS+tile.x].land:continue
		rim[j]=new_point
		var crest := lerpf(-2.2,crests[j]*rng.randf_range(.76,1.0),exposed)
		crests[j]=lerpf(crests[j],crest,strength)

func store_span(host: Node,span: Dictionary) -> void:
	var owner: Variant = Grid.cell_at(span.at.x,span.at.y)
	if owner==null or not host.grid[owner.y*Grid.COLS+owner.x].land:return
	if not by_tile.has(owner):by_tile[owner]=[]
	by_tile[owner].append(span)

# Roll the turf and bedrock down at an interrupted rim. A clipped span must
# not leave a full-height rectangular shoulder projecting into the valley.
func store_dry_runs(host: Node,spans: Array) -> void:
	var run: Array = []
	for span: Dictionary in spans:
		if not run.is_empty() and not Vector2(run.back().b).is_equal_approx(span.a):
			store_run(host,run)
			run.clear()
		if open_span(span,span.size.x):
			run.append(span)
		elif not run.is_empty():
			store_run(host,run)
			run.clear()
	store_run(host,run)

func store_run(host: Node,run: Array) -> void:
	for i in run.size():
		var span: Dictionary = run[i]
		var start := smoothstep(0.0,1.65,mini(i,run.size()-i))
		var end := smoothstep(0.0,1.65,mini(i+1,run.size()-i-1))
		span.crest_a=lerpf(-1.1,span.crest_a,start)
		span.crest_b=lerpf(-1.1,span.crest_b,end)
		if maxf(span.crest_a,span.crest_b)>-1.0:store_span(host,span)
