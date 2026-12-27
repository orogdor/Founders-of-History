class_name LocalNavigation
extends RefCounted
const Civic=preload("res://scripts/civic_catalog.gd")
const Theater = preload("res://scripts/theater_layout.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Heap=preload("res://scripts/min_priority_queue.gd")
const DIRS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]
const DIAGONAL_COST := 1.4142135623730951
const MAX_ROAD_BOOST := 1.65
const ROAD_SPEEDS := [1.0, 1.5, MAX_ROAD_BOOST]
const ROAD_MISSING_DATE := 4
var min_x: int
var min_z: int
var width: int
var height: int
var mask: PackedByteArray
var base: PackedByteArray
var site_mask: PackedByteArray
var heat: Dictionary = {}
var heat_last: Dictionary = {}
var paved:Dictionary={}
var public_works:Array=[]
var trail_time := 0.0
var trail_world: Dictionary={}
var access_components:=PackedInt32Array()
var revision:=0
var herd_fences: Dictionary={}
# The path grid stores cell centres. When people step aside at a doorway,
# also check fractional positions against nearby rotated rooms.
const ROOM_BUCKET:=8.
var room_polygons:Dictionary={}

func standing_space(at:Vector2)->bool:
	if not is_open(at.x,at.y):return false
	if room_polygons.is_empty():return true
	var key:=Vector2i((at/ROOM_BUCKET).floor())
	if not room_polygons.has(key):return true
	for room:Dictionary in room_polygons[key]:
		if not room.bounds.has_point(at) or not Geometry2D.is_point_in_polygon(at,room.poly):continue
		var passage:PackedVector2Array=room.passage
		var through:=false
		for i in range(1,passage.size()):
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,passage[i-1],passage[i]))<=.75:
				through=true
				break
		if not through:return false
	return true


func bind_world(world: Dictionary) -> void:
	trail_world=world
	public_works=world.get(Civic.KEY,[])
	if not world.has("heat"):world.heat={}
	if not world.has("heatLast"):world.heatLast={}
	heat=world.heat;heat_last=world.heatLast

func _init(x: int,z: int,w: int,h: int,passable: Callable = Callable()) -> void:
	min_x=x;min_z=z;width=w;height=h
	if not passable.is_valid():
		return
	mask.resize(w*h)
	for j in h:
		Aside.breathe()
		for i in w:
			mask[j*w+i] = 1 if passable.call(i+min_x,j+min_z) else 0
	base=mask.duplicate()

static func from_base_mask(x: int, z: int, width: int, height: int, cells: PackedByteArray) -> LocalNavigation:
	var nav := LocalNavigation.new(x, z, width, height)
	nav.base = cells.duplicate()
	nav.mask = cells
	return nav

func index(x: float,z: float) -> int:
	var xx := floori(x+0.5)-min_x
	var zz := floori(z+0.5)-min_z
	return zz*width+xx if xx>=0 and xx<width and zz>=0 and zz<height else -1

func point(i: int) -> Dictionary:
	return {"x":i%width+min_x,"z":floori(float(i)/width)+min_z}

func is_open(x: float,z: float) -> bool:
	var i := index(x,z)
	return i>=0 and mask[i]==1

func is_site_open(x: float,z: float) -> bool:
	var i := index(x,z)
	return i>=0 and (site_mask[i] if not site_mask.is_empty() else mask[i])==1

func nearest(p: Dictionary,max_radius := 9) -> Variant:
	if is_open(p.x,p.z): return point(index(p.x,p.z))
	for radius in range(1,max_radius+1):
		var best: Variant = null
		var best_distance := INF
		# Visit only the ring at this radius, in the same order as a full
		# row-by-row scan, so ties resolve the same way.
		for dz in range(-radius,radius+1):
			var edge_row:=absi(dz)==radius
			var dx:=-radius
			while dx<=radius:
				var x_step:=1 if edge_row else 2*radius
				if not is_open(p.x+dx,p.z+dz):
					dx+=x_step
					continue
				var candidate := point(index(p.x+dx,p.z+dz))
				var d := sqrt(pow(float(candidate.x)-p.x,2)+pow(float(candidate.z)-p.z,2))
				if d<best_distance:best=candidate;best_distance=d
				dx+=x_step
		if best != null:return best
	return null

# Find a shore point on the same connected ground as the builder.
func nearest_reachable(from: Dictionary,target: Dictionary,max_radius:=80) -> Variant:
	var start: Variant=nearest(from,15)
	if start==null:return null
	label_access_components()
	var start_index:=index(start.x,start.z);var component:=int(access_components[start_index])
	if component==0:return null
	for radius in range(max_radius+1):
		var best: Variant=null;var best_distance:=INF
		for dz in range(-radius,radius+1):
			# Only the ring at this radius, in full-scan order.
			var x_step:=1 if absi(dz)==radius or radius==0 else 2*radius
			var dx:=-radius
			while dx<=radius:
				var n:=index(float(target.x)+dx,float(target.z)+dz)
				dx+=x_step
				if n<0 or mask[n]==0 or int(access_components[n])!=component:continue
				var candidate:=point(n);var distance:=pow(float(candidate.x)-float(target.x),2)+pow(float(candidate.z)-float(target.z),2)
				if distance<best_distance:best_distance=distance;best=candidate
		if best!=null:return best
	return null

func road_strength(i: int) -> float:
	if paved.has(i):return 64.
	var key := str(i)
	var h: float = heat.get(key,0)
	if h==0:return 0.0
	if not heat_last.has(key):heat_last[key]=trail_time;return h
	return decay_road_strength(h, maxf(0,trail_time-float(heat_last[key])))

static func decay_road_strength(h: float, elapsed: float) -> float:
	var rate := 0.0012 if h>=64 else (0.0028 if h>=30 else (0.006 if h>=13 else (0.009 if h>=4 else 0.013)))
	return maxf(0,h-rate*elapsed)

func road_boost(i: int) -> float:
	return ROAD_SPEEDS[road_level(road_strength(i))]

static func road_level(strength: float) -> int:
	return 2 if strength>=64 else (1 if strength>=4 else 0)

func herd_open(x: float,z: float) -> bool:
	return is_open(x,z) and not herd_fences.has(index(x,z))

# Residents share a native path grid for daily commutes. Rebuild walls on
# navigation edits, and sample changing footpaths at walking-time intervals.
var walking_source:LocalNavigation
var walking_grid:AStarGrid2D
var walking_revision:=-1
var walking_mask_hash:=0
var walking_road_time:=-INF
var walking_roads:=PackedInt32Array()
var district_passages:Dictionary={}

## Horizontal runs of blocked cells as (column, row, length). The native search
## jumps over open ground; only blocked cells are visited one by one.
func blocked_runs()->Array[Vector3i]:
	var runs:Array[Vector3i]=[]
	var total:=width*height
	var at:=mask.find(0)
	while at>=0 and at<total:
		var row:=at/width
		var row_end:=(row+1)*width
		var end:=at+1
		while end<row_end and mask[end]==0:end+=1
		runs.append(Vector3i(at-row*width,row,end-at))
		at=mask.find(0,end)
	return runs

func walk_route(from:Dictionary,to:Dictionary)->Variant:
	# Workers keep independent movement cursors but can query their tile's shared graph.
	if walking_source!=null and mask==walking_source.mask:
		walking_source.trail_time=maxf(walking_source.trail_time,trail_time)
		return walking_source.walk_route(from,to)
	var a:Variant=nearest(from)
	var b:Variant=nearest(to)
	if a==null or b==null:return null
	if a==b:return [b]
	if not reachable(a,b):return null
	# Navigation revisions also count edits that leave the walkable cells
	# unchanged. Rebuild the native grid only when the cells differ; footpath
	# weights keep their own 30 s refresh.
	if walking_grid!=null and walking_revision!=revision and hash(mask)==walking_mask_hash:
		walking_revision=revision
	if walking_grid==null or walking_revision!=revision:
		walking_mask_hash=hash(mask)
		walking_grid=AStarGrid2D.new()
		walking_grid.region=Rect2i(min_x,min_z,width,height)
		walking_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		walking_grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		walking_grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		walking_grid.update()
		walking_grid.fill_weight_scale_region(walking_grid.region,MAX_ROAD_BOOST)
		for run:Vector3i in blocked_runs():
			walking_grid.fill_solid_region(Rect2i(min_x+run.x,min_z+run.y,run.z,1),true)
		walking_revision=revision
		walking_roads.clear()
		walking_road_time=-INF
	if trail_time-walking_road_time>=30.:
		for cell in walking_roads:
			walking_grid.set_point_weight_scale(Vector2i(min_x+cell%width,min_z+floori(float(cell)/width)),MAX_ROAD_BOOST)
		walking_roads.clear()
		var cells:=mask.size()
		for key in heat:
			var cell:=int(key)
			if cell<0 or cell>=cells or mask[cell]==0:continue
			# Same value as road_strength(cell), without converting the key back.
			var name:String=key if key is String else str(cell)
			var h:float=heat.get(name,0)
			if h==0:continue
			var strength:=h
			if not heat_last.has(name):heat_last[name]=trail_time
			else:strength=decay_road_strength(h,maxf(0,trail_time-float(heat_last[name])))
			var level:=road_level(strength)
			if level==0:continue
			walking_grid.set_point_weight_scale(Vector2i(min_x+cell%width,min_z+cell/width),MAX_ROAD_BOOST/ROAD_SPEEDS[level])
			walking_roads.append(cell)
		for cell:int in paved:
			walking_grid.set_point_weight_scale(Vector2i(min_x+cell%width,min_z+cell/width),1.)
			walking_roads.append(cell)
		walking_road_time=trail_time
	var result:Array=[]
	for cell:Vector2i in walking_grid.get_id_path(Vector2i(a.x,a.z),Vector2i(b.x,b.z)):
		result.append({"x":cell.x,"z":cell.y})
	return result if not result.is_empty() else null

## Native route grids, one per road mode (0 plain, 1 prefer roads, 2 avoid roads).
## Costs equal route_scan(): a step costs 1 or sqrt(2) times the road factor of the
## cell entered. Weights are divided by the fastest road factor so the octile
## estimate stays a lower bound and the native search returns an optimal route.
const ROUTE_ROAD_REFRESH:=2.0
var route_grids:Dictionary={}

func route_grid(mode:int)->Dictionary:
	var entry:Dictionary=route_grids.get(mode,{})
	var mask_key:=hash(mask)
	var fence_key:=hash(herd_fences) if mode==2 else 0
	if entry.is_empty() or int(entry.mask)!=mask_key or int(entry.fence)!=fence_key:
		var grid:=AStarGrid2D.new()
		grid.region=Rect2i(0,0,width,height)
		grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
		for run:Vector3i in blocked_runs():
			grid.fill_solid_region(Rect2i(run.x,run.y,run.z,1),true)
		if mode==2:
			for key in herd_fences:
				var cell:=int(key)
				if cell>=0 and cell<mask.size():grid.set_point_solid(Vector2i(cell%width,floori(float(cell)/width)),true)
		entry={"grid":grid,"mask":mask_key,"fence":fence_key,"roadsAt":-INF,"heatSize":-1,"roads":PackedInt32Array(),"undated":{},"scale":1.0}
		route_grids[mode]=entry
	if mode>0 and (absf(trail_time-float(entry.roadsAt))>=ROUTE_ROAD_REFRESH or (int(entry.heatSize)==0)!=heat.is_empty()):
		var grid:AStarGrid2D=entry.grid
		var levels:={};var undated:={};var fastest:=0
		for key in heat:
			var cell:=int(key)
			if cell<0 or cell>=mask.size() or mask[cell]==0:continue
			var strength:=float(heat[key])
			if strength<=0:continue
			var missing:=not heat_last.has(key)
			if not missing and strength>=4.0:
				strength=decay_road_strength(strength,maxf(0,trail_time-float(heat_last[key])))
			var level:=road_level(strength)
			if missing:undated[cell]=true
			if level==0:continue
			levels[cell]=level
			fastest=maxi(fastest,level)
		for cell:int in paved:
			levels[cell]=2
			fastest=2
		var inverse:Array=[1.0,3.8,8.0] if mode==2 else [1.0,1.0/ROAD_SPEEDS[1],1.0/ROAD_SPEEDS[2]]
		var scale:float=1.0 if mode==2 else 1.0/float(inverse[fastest])
		if not is_equal_approx(scale,float(entry.scale)):
			grid.fill_weight_scale_region(grid.region,scale)
		else:
			for cell in entry.roads:grid.set_point_weight_scale(Vector2i(cell%width,floori(float(cell)/width)),scale)
		var roads:=PackedInt32Array()
		for cell:int in levels:
			grid.set_point_weight_scale(Vector2i(cell%width,floori(float(cell)/width)),float(inverse[int(levels[cell])])*scale)
			roads.append(cell)
		entry.roads=roads;entry.undated=undated;entry.scale=scale
		entry.roadsAt=trail_time;entry.heatSize=heat.size()
	return entry

func route(from: Dictionary,to: Dictionary,prefer_roads := true,avoid_roads:=false) -> Variant:
	if walking_source!=null and is_same(walking_source.heat,heat) and mask==walking_source.mask and (not avoid_roads or walking_source.herd_fences==herd_fences):
		walking_source.trail_time=maxf(walking_source.trail_time,trail_time)
		return walking_source.route(from,to,prefer_roads,avoid_roads)
	var a: Variant = nearest(from)
	var b: Variant = nearest(to)
	if a==null or b==null:return null
	var start := index(a.x,a.z)
	var goal := index(b.x,b.z)
	if start==goal:return [b]
	label_access_components()
	if access_components[start] != access_components[goal]:
		return null
	var use_roads := (prefer_roads or avoid_roads) and (not heat.is_empty() or not paved.is_empty())
	var mode:=0 if not use_roads else (2 if avoid_roads else 1)
	var entry:=route_grid(mode)
	var cells:Array[Vector2i]=(entry.grid as AStarGrid2D).get_id_path(Vector2i(start%width,floori(float(start)/width)),Vector2i(goal%width,floori(float(goal)/width)))
	if cells.is_empty():return null
	var out: Array = [a]
	var undated:Dictionary=entry.undated
	for i in range(1,cells.size()):
		var cell:=cells[i].y*width+cells[i].x
		out.append(point(cell))
		if undated.has(cell):heat_last[str(cell)]=trail_time
	return out

## Reference search kept for tests: the original GDScript A*.
func route_scan(from: Dictionary,to: Dictionary,prefer_roads := true,avoid_roads:=false) -> Variant:
	var a: Variant = nearest(from)
	var b: Variant = nearest(to)
	if a==null or b==null:return null
	var start := index(a.x,a.z)
	var goal := index(b.x,b.z)
	if start==goal:return [b]
	label_access_components()
	if access_components[start] != access_components[goal]:
		return null
	var use_roads := (prefer_roads or avoid_roads) and (not heat.is_empty() or not paved.is_empty())
	var road_cells := PackedByteArray()
	var fastest := 0
	if use_roads:
		road_cells.resize(mask.size())
		for key in heat:
			var cell := int(key)
			if cell<0 or cell>=mask.size() or mask[cell]==0:continue
			var strength := float(heat[key])
			if strength<=0:continue
			var undated := not heat_last.has(key)
			if not undated and strength>=4.0:
				strength = decay_road_strength(strength,maxf(0,trail_time-float(heat_last[key])))
			var level := road_level(strength)
			# Old maps can have traffic before timestamps were saved. Start the
			# decay only if the search reaches that cell, as road_boost would.
			road_cells[cell] = level | (ROAD_MISSING_DATE if undated else 0)
			fastest = maxi(fastest,level)
		for cell:int in paved:
			road_cells[cell]=2
			fastest=2
	var inverse_speed := [1.0,3.8,8.0] if avoid_roads else [1.0, 1.0 / ROAD_SPEEDS[1], 1.0 / ROAD_SPEEDS[2]]
	var heuristic_scale: float = 1.0 if avoid_roads else inverse_speed[fastest]
	var goal_x := goal % width
	var goal_z := floori(float(goal) / width)
	var costs := PackedFloat32Array();costs.resize(mask.size());costs.fill(INF)
	var previous := PackedInt32Array();previous.resize(mask.size());previous.fill(-1)
	var closed := PackedByteArray();closed.resize(mask.size());closed.fill(0)
	var heap := Heap.new();costs[start]=0;heap.push(0,start)
	while heap.size()>0:
		Aside.breathe()
		var k: int = heap.pop()
		if closed[k]!=0:continue
		if k==goal:
			var out: Array = []
			var v := k
			while v!=start:
				out.append(point(v));v=previous[v]
			out.append(a);out.reverse();return out
		closed[k]=1
		var x := k%width;var z := floori(float(k)/width)
		var current_cost := float(costs[k])
		for direction: Vector2i in DIRS:
			var xx := x + direction.x
			var zz := z + direction.y
			if xx < 0 or xx >= width or zz < 0 or zz >= height:continue
			var next := zz * width + xx
			var diagonal := direction.x != 0 and direction.y != 0
			if mask[next] == 0 or closed[next] != 0 or (diagonal and (mask[z * width + xx] == 0 or mask[zz * width + x] == 0)):continue
			if avoid_roads and (herd_fences.has(next) or (diagonal and (herd_fences.has(z*width+xx) or herd_fences.has(zz*width+x)))):continue
			var step := DIAGONAL_COST if diagonal else 1.0
			if use_roads:
				var flags := int(road_cells[next])
				if flags != 0:
					var level := flags & 3
					if flags & ROAD_MISSING_DATE:
						heat_last[str(next)] = trail_time
						road_cells[next] = level
					step *= inverse_speed[level]
			var score := current_cost + step
			if score < costs[next]:
				costs[next] = score
				previous[next] = k
				var dx := absi(xx - goal_x)
				var dz := absi(zz - goal_z)
				# A diagonal grid cannot beat octile distance, discounted by the fastest road.
				var lower_bound := maxi(dx, dz) + (DIAGONAL_COST - 1.0) * mini(dx, dz)
				heap.push(score + lower_bound * heuristic_scale, next)
	return null


const Aside=preload("res://scripts/aside.gd")
const FortProfile=preload("res://scripts/fortification_profile.gd")
const FencePlans=preload("res://scripts/house_fence.gd")
const FenceGeometry=preload("res://scripts/house_plan_geometry.gd")
const FenceCollision=preload("res://scripts/house_plan_collision.gd")

const FOOTPRINTS := {"story_circle":[4.1,4.1],"theater":[6.7,7.8],"hall":[5.6,5.0],"house":[4,3.6],"merchant_house":[4,3.6],"lumber":[4.8,5],"quarry":[4.6,5],"hunter":[4.6,5],"fisher":[4.9,4.6],"dock":[2.0,6.0],"quay":[4.0,3.4],"breakwater":[4.0,2.2],"harborcrane":[1.6,1.6],"lighthouse":[2.7,2.7],"standing_stones":[5.3,5.3],"great_fountain":[4.3,4.3],"triumphal_arch":[5.1,2.5],"farm":[4.8,5],"well":[3.2,3.2],"barracks":[5,5],"study":[5,5],"warehouse":[5.6,5],"cellar":[5,4.4],"market":[11,10.2],"archery":[5,5],"forester":[4.8,5],"claypit":[4.7,4.4],"pottery_kiln":[4.7,4.6],"pasture":[4.8,4.8],"mason":[4.8,5],"saw":[5,5],"mill":[4.8,5],"bakery":[5,5],"mine":[5,6],"coal":[5,6],"smelter":[5,6],"smith":[5,6],"stable":[5,6],"steelworks":[5.4,5.3],"engineworks":[5.4,5.3],"polytechnic":[5.4,5.3],"railstation":[5.6,6],"printer":[5.5,5.3],"powdermill":[5.5,5.3],"inn":[6,5],"trade_yard":[5,6],"siegeworkshop":[5,6],"watermill":[6,5],"harbor":[5.3,8.3],"cartwright":[5,6],"coppermine":[5,6],"tinmine":[5,6],"bronze_foundry":[5.3,6],"road_depot":[5.2,5],"keep":[5.7,5.3],"gatehouse":[5.4,5.1],"woodgate":[3.5,2.1],"guildhall":[5.3,5],"chapel":[5.3,5.1],"monastery":[5.4,5.1],"watchtower":[4.7,4.6],"stonetower":[5.2,5.0]}

static func clearance(building: Dictionary) -> Variant:
	if building.is_empty() or building.type in ["bridge","field"]:return null
	if building.get("bronzeWall",false) and building.type=="stonetower":return {"rx":2.4,"rz":2.4}
	if building.type in FortProfile.GATES and FortProfile.uses_model(building):
		var yaw:=FortProfile.angle(building)
		var half:=FortProfile.span(building)*.5
		var jamb_depth:=2.5 if building.type=="gatehouse" else 1.55
		var c:=absf(cos(yaw));var s:=absf(sin(yaw))
		return {"rx":half*c+jamb_depth*s,"rz":half*s+jamb_depth*c}
	if building.get("bronzeWall",false) and building.type=="gatehouse":
		var angle: Variant=building.get("buildingRotationV228")
		if angle!=null:
			var c:=absf(cos(float(angle)));var s:=absf(sin(float(angle)))
			return {"rx":3.5*c+2.2*s,"rz":3.5*s+2.2*c}
		return {"rx":2.2 if building.get("wallAxis",false) else 3.5,"rz":3.5 if building.get("wallAxis",false) else 2.2}
	if building.type in FortProfile.WALLS:return wall_footprint(building,0.6)
	if (building.type=="watchtower" or building.has("towerRadius")) and FortProfile.uses_model(building):
		var radius:=FortProfile.tower_radius(building)+.35
		var yaw:=FortProfile.angle(building)
		var extent:=radius*(absf(cos(yaw))+absf(sin(yaw)))
		return {"rx":extent,"rz":extent}
	if building.has("edge"):
		# A section of quay or breakwater, at whatever angle it was drawn.
		var half:=float(building.edge.l)*.5
		var deep:=3.4 if building.type=="quay" else 2.2
		var yaw:=float(building.shoreAngle)
		var c:=absf(cos(yaw));var s:=absf(sin(yaw))
		return {"rx":c*half+s*deep,"rz":s*half+c*deep}
	var footprint: Array = FOOTPRINTS.get(building.get("shellType",building.type),[5.0,5.0])
	var rx := maxf(footprint[0],float(building.get("navWidth",0)))
	var rz := maxf(footprint[1],float(building.get("navDepth",0)))
	var metric:Dictionary=building.get("houseDesignV354",{})
	if metric.has("proportionsV1"):
		rx=float(metric.extentX)+.22
		rz=float(metric.extentZ)+.22
	var angle: Variant = building.get("buildingRotationV228",building.get("shoreAngle"))
	if angle!=null:
		var c := absf(cos(float(angle)));var s := absf(sin(float(angle)))
		return {"rx":c*rx+s*rz,"rz":s*rx+c*rz}
	return {"rx":rx,"rz":rz}

static func wall_footprint(wall: Dictionary,pad:=0.0) -> Dictionary:
	var angle:=FortProfile.angle(wall)
	var half:=FortProfile.span(wall)/2+pad
	var thin: float=(2.35 if wall.type=="palisade" and int(wall.get("woodFortTierV1757",0))==2 else 1.1)+pad
	return {"rx":absf(cos(angle))*half+absf(sin(angle))*thin,"rz":absf(sin(angle))*half+absf(cos(angle))*thin}

# The original round dwelling still uses its hand-drawn plan. Rotating
# its bounding rectangle used to put the front step inside a blocked cell.
static func round_dwelling(plan:Dictionary)->bool:
	return plan.get("id","")=="house" and plan.get("rooms",[]).size()==1 and plan.rooms[0].get("type","")=="round"

# A saved editor plan may have no metric brief. Its actual front wall is
# typically well inside the rotated site box. Use its model origin and fit,
# while keeping the old site reservation for construction clearance.
static func drawn_rooms(b:Dictionary,plan:Dictionary)->bool:
	if plan.has("proportionsV1") or plan.get("rooms",[]).is_empty() or plan.get("openSite",false):return false
	var kind:String=b.get("type","")
	if kind in FortProfile.TYPES or kind in ["keep","story_circle","theater","field","bridge","dock","harbor","quay","breakwater","harborcrane","lighthouse"]:return false
	if b.has("shoreAngle") or plan.get("pier") is Dictionary:return false
	var id:=str(plan.get("id",""))
	var info:Dictionary=FenceCollision.Catalog.data.catalog.get(id,{})
	if int(info.get("era",0))<3 or info.get("coast",false) or info.get("base","")=="fisher":return false
	for cut:Dictionary in plan.get("openings",[]):
		if cut.get("group","")=="outer" and cut.get("type","")=="door":return true
	return false

static func drawn_scale(b:Dictionary)->Vector2:
	if b.type=="house" or b.has("shellScale"):return preload("res://scripts/shared_yard_walls.gd").house_scale(b)
	return Vector2.ONE

# HousePlanCollision also considers upper floors, piers and yard fences
# when centring a plan. Resolve that origin once per distinct design, not
# per walking tick. A saved plan is never modified by looking for a door.
static var drawn_entries:Dictionary={}
static func drawn_entry(building:Dictionary,plan:Dictionary)->Dictionary:
	var scale:=drawn_scale(building)
	var key:=hash([plan,scale])
	var known:Dictionary=drawn_entries.get(key,{})
	if known.is_empty() or known.scale!=scale or known.plan!=plan:
		var source:=plan.merged({"modelOrigin":FenceGeometry.dict_point(FenceCollision.origin(plan))},true)
		var gate:=preload("res://scripts/building_proportions.gd").entry({"x":0.,"z":0.,"houseDesignV354":source},scale)
		if gate.is_empty():return {}
		known={"plan":plan.duplicate(true),"scale":scale,"step":Vector2(gate.x,gate.z)}
		if drawn_entries.size()>=64:drawn_entries.clear()
		drawn_entries[key]=known
	var at:=Vector2(building.x,building.z)+(known.step as Vector2).rotated(-float(building.get("buildingRotationV228",0.)))
	return {"x":at.x,"z":at.y}

static func door(building: Dictionary) -> Dictionary:
	if building.has("landEntry"):return building.landEntry.duplicate()
	if building.has("accessEntry"):return building.accessEntry.duplicate()
	var plan:Dictionary=building.get("houseDesignV354",{})
	if plan.has("proportionsV1") or round_dwelling(plan):
		var gate:=preload("res://scripts/building_proportions.gd").entry(building)
		if not gate.is_empty():return gate
	elif drawn_rooms(building,plan):
		var step:=drawn_entry(building,plan)
		if not step.is_empty():return step
	if building.get("type","") in FortProfile.GATES:return {"x":building.x,"z":building.z}
	var size: Variant = clearance(building)
	if building.has("buildingRotationV228") or (building.type in FortProfile.TOWERS and building.has("wallAngleV175")):
		var angle:=FortProfile.angle(building)
		if building.type in FortProfile.TOWERS and FortProfile.uses_model(building):
			var step:=FortProfile.world_point(Vector2(0,FortProfile.tower_radius(building)+1.5),building)
			return {"x":step.x,"z":step.y}
		var footprint: Array = FOOTPRINTS.get(building.get("shellType",building.type),[5,5])
		var front := maxf(footprint[1],float(building.get("navDepth",0)))+1.15
		return {"x":building.x+sin(angle)*front,"z":building.z+cos(angle)*front}
	return {"x":building.x,"z":building.z+(float(size.rz) if size!=null else 2.5)+1.15}

func paint(x: float,z: float,rx: float,rz: float,circle: bool) -> void:
	if not access_components.is_empty():access_components=PackedInt32Array()
	walking_revision=-1
	for zz in range(floori(z-rz),ceili(z+rz)+1):
		for xx in range(floori(x-rx),ceili(x+rx)+1):
			if circle:
				if sqrt(pow(xx-x,2)+pow(zz-z,2))>rx:continue
			elif absf(xx-x)>rx or absf(zz-z)>rz:continue
			var i := index(xx,zz)
			if i>=0:mask[i]=0

func add_herd_fences(building: Dictionary, shared:Variant=null) -> void:
	var design: Dictionary=building.get("houseDesignV354",{})
	if design.get("fences",[]).is_empty():return
	var origin:=FenceCollision.origin(design)
	var position:=Vector2(building.x,building.z)
	var angle:=-float(building.get("buildingRotationV228",0.0))
	var fit:Dictionary=preload("res://data/building_fits.json").data.get(design.get("id",""),{})
	var scale:=Vector2.ONE/FenceGeometry.PX_PER_M
	if not fit.is_empty():
		var shell_scale:=preload("res://scripts/shared_yard_walls.gd").house_scale(building) if building.type=="house" else Vector2.ONE
		scale*=Vector2(fit.scale[0],fit.scale[2])*shell_scale
		position+=(Vector2(fit.offset[0],fit.offset[2])*shell_scale).rotated(angle)
	if shared!=null:design=design.merged({"fences":shared},true)
	var fences:=FencePlans.layout(design)
	var open_posts:Dictionary={}
	for fence:Dictionary in fences:
		if fence.kind=="gateLine" and fence.get("open",true):
			open_posts[Vector2i(FenceGeometry.point(fence.a).round())]=true
			open_posts[Vector2i(FenceGeometry.point(fence.b).round())]=true
	for fence: Dictionary in fences:
		if fence.kind=="gateLine" and fence.get("open",true):continue
		var private_boundary:bool=fence.get("domesticWall",false) or (building.get("streetHome",false) and design.has("lotOrigin") and fence.kind in ["rail","stoneLine","palisadeLine"])
		var a:=position+((FenceGeometry.point(fence.a)-origin)*scale).rotated(angle)
		var b:=position+((FenceGeometry.point(fence.b)-origin)*scale).rotated(angle)
		var open_start:=open_posts.has(Vector2i(FenceGeometry.point(fence.a).round()))
		var open_end:=open_posts.has(Vector2i(FenceGeometry.point(fence.b).round()))
		var direction:=b-a
		for z in range(floori(minf(a.y,b.y)-1),ceili(maxf(a.y,b.y)+1)+1):
			for x in range(floori(minf(a.x,b.x)-1),ceili(maxf(a.x,b.x)+1)+1):
				var point:=Vector2(x,z)
				var i:=index(x,z)
				if i<0:continue
				var distance:=point.distance_to(Geometry2D.get_closest_point_to_segment(point,a,b))
				if distance<=.74:herd_fences[i]=true
				if private_boundary and distance<=.63:
					# A diagonal opening can fall between four grid cells. Use
					# the actual post radius on the passage side of each jamb.
					var in_opening:bool=(open_start and (point-a).dot(direction)<0.) or (open_end and (point-b).dot(direction)>0.)
					if not in_opening or distance<=.32:mask[i]=0

# An occupied courtyard has walkable space between its house and street
# gate. The general bounding box would block that space on diagonal plots.
func paint_courtyard_rooms(building:Dictionary,passage_cells:Dictionary,shell_scale:=Vector2.ONE)->void:
	var plan:Dictionary=building.houseDesignV354
	var fit:Dictionary=preload("res://data/building_fits.json").data.get(plan.id,{"scale":[1,1,1],"offset":[0,0,0]})
	var scale:=Vector2(fit.scale[0],fit.scale[2])*shell_scale/FenceGeometry.PX_PER_M
	var offset:=Vector2(fit.offset[0],fit.offset[2])*shell_scale
	var origin:=FenceCollision.origin(plan)
	var position:=Vector2(building.x,building.z)
	var yaw:=-float(building.get("buildingRotationV228",building.get("shoreAngle",0.)))
	var path:=PackedVector2Array()
	for vertex:Dictionary in plan.get("coveredPassage",[]):
		path.append(position+((FenceGeometry.point(vertex)-origin)*scale+offset).rotated(yaw))
	var openings:Dictionary={}
	for i in range(1,path.size()):
		var start:=path[i-1]
		var end:=path[i]
		var steps:=maxi(1,ceili(start.distance_to(end)*2.))
		for j in range(steps+1):
			var at:=start.lerp(end,float(j)/steps)
			for z in range(floori(at.y-.85),ceili(at.y+.85)+1):
				for x in range(floori(at.x-.85),ceili(at.x+.85)+1):
					if at.distance_squared_to(Vector2(x,z))<=.75:openings[index(x,z)]=true
	var rooms:Array=plan.get("rooms",[])
	if rooms.is_empty() and plan.has("proportionsV1") and plan.get("plot") is Array and plan.plot.size()>=3:
		# Follow the plot edges. An axis-aligned rectangle also seals the
		# approach to a turned orchard or archery range.
		rooms=[{"points":plan.plot}]
	for room:Dictionary in rooms:
		var footprint:=FenceGeometry.room_polygon(room)
		if footprint.size()<3:continue
		for i in footprint.size():footprint[i]=position+((footprint[i]-origin)*scale+offset).rotated(yaw)
		for poly:PackedVector2Array in Geometry2D.offset_polygon(footprint,.28):
			var box:=Rect2(poly[0],Vector2.ZERO)
			for vertex:Vector2 in poly:box=box.expand(vertex)
			var room_data:={"bounds":box,"poly":poly,"passage":path}
			for row in range(floori(box.position.y/ROOM_BUCKET),floori(box.end.y/ROOM_BUCKET)+1):
				for col in range(floori(box.position.x/ROOM_BUCKET),floori(box.end.x/ROOM_BUCKET)+1):
					var bucket:=Vector2i(col,row)
					if not room_polygons.has(bucket):room_polygons[bucket]=[]
					room_polygons[bucket].append(room_data)
			for z in range(ceili(box.position.y),floori(box.end.y)+1):
				for x in range(ceili(box.position.x),floori(box.end.x)+1):
					var cell:=index(x,z)
					if cell>=0 and Geometry2D.is_point_in_polygon(Vector2(x,z),poly):
						if openings.has(cell):passage_cells[cell]=true
						else:mask[cell]=0

# Bound only on the authoritative city map. Placement probes and agent
# clones must never edit buildings or reserve land.
var survey_fortifications:Callable
const Frontage=preload("res://scripts/fortress_frontage.gd")

func rebuild(buildings: Array,resources: Array) -> void:
	var courtyard_sites:Array=[]
	var passage_cells:Dictionary={}
	var previous_mask:=mask
	var previous_components:=access_components
	var previous_graph_revision:=walking_revision
	access_components=PackedInt32Array()
	mask=base.duplicate()
	herd_fences.clear()
	room_polygons.clear()
	var shared:=preload("res://scripts/shared_yard_walls.gd").effective(buildings)
	for building_index in buildings.size():
		Aside.breathe()
		var b:Dictionary=buildings[building_index]
		if b.get("virtual",false) or float(b.get("hp",1))<=0:continue
		if b.get("ready",true):add_herd_fences(b,shared.get(building_index))
		if b.type in FortProfile.WALLS:
			var ext:=wall_footprint(b,1.25);var angle:=FortProfile.angle(b);var c:=cos(angle);var s:=sin(angle)
			var half:=FortProfile.span(b)/2+0.55
			var thin: float=(2.35 if b.type=="palisade" and int(b.get("woodFortTierV1757",0))==2 else 1.1)+0.55
			for z in range(floori(float(b.z)-ext.rz),ceili(float(b.z)+ext.rz)+1):
				for x in range(floori(float(b.x)-ext.rx),ceili(float(b.x)+ext.rx)+1):
					var dx:=float(x)-float(b.x);var dz:=float(z)-float(b.z)
					if absf(dx*c-dz*s)<=half and absf(dx*s+dz*c)<=thin:
						var cell_index:=index(x,z)
						if cell_index>=0:mask[cell_index]=0
			continue
		if b.type in ["gatehouse","woodgate"]:
			var wide:=bool(b.get("extendedPalisadeV166",false));var offset:=5.2 if wide else 2.55;var post:=1.6 if wide else 1.35
			if b.has("buildingRotationV228") or b.has("wallAngleV175"):
				var angle:=FortProfile.angle(b);var c:=cos(angle);var s:=sin(angle)
				for z in range(floori(float(b.z)-8),ceili(float(b.z)+8)+1):
					for x in range(floori(float(b.x)-8),ceili(float(b.x)+8)+1):
						var dx:=float(x)-float(b.x);var dz:=float(z)-float(b.z);var along:=dx*c-dz*s;var across:=dx*s+dz*c
						if absf(across)<=0.95 and absf(absf(along)-offset)<=post:
							var cell_index:=index(x,z)
							if cell_index>=0:mask[cell_index]=0
			else:
				for side in [-1,1]:
					if b.get("wallAxis",false):paint(b.x,float(b.z)+side*offset,0.95,post,false)
					else:paint(float(b.x)+side*offset,b.z,post,0.95,false)
			continue
		if b.has("edge"):
			# The deck is walked by script only; its ramp stays open to everybody.
			var extent:Dictionary=clearance(b)
			var long:=float(b.edge.l)*.5+.3
			var deep:=3.5 if b.type=="quay" else 2.4
			for z in range(floori(float(b.z)-extent.rz)-1,ceili(float(b.z)+extent.rz)+2):
				for x in range(floori(float(b.x)-extent.rx)-1,ceili(float(b.x)+extent.rx)+2):
					var cell:=index(x,z)
					if cell<0:continue
					var q:=(Vector2(x,z)-Vector2(b.x,b.z)).rotated(float(b.shoreAngle)).abs()
					if q.x<=long and q.y<=deep:mask[cell]=0
			continue
		if b.type in FortProfile.TOWERS and FortProfile.uses_model(b):
			var half:=FortProfile.tower_radius(b)+.35
			var radius:=ceili(half*sqrt(2.))
			var center:=Vector2i(roundi(b.x),roundi(b.z))
			for z in range(center.y-radius,center.y+radius+1):
				for x in range(center.x-radius,center.x+radius+1):
					var cell:=index(x,z)
					if cell<0:continue
					var p:=FortProfile.local_point(Vector2(x,z),b).abs()
					if maxf(p.x,p.y)<=half:mask[cell]=0
			continue
		if b.type in ["story_circle","theater"] and b.get("ready",true):
			var extent:Dictionary=clearance(b)
			var yaw:=float(b.get("buildingRotationV228",0.))
			var center:=Vector2(b.x,b.z)
			for z in range(floori(b.z-extent.rz),ceili(b.z+extent.rz)+1):
				for x in range(floori(b.x-extent.rx),ceili(b.x+extent.rx)+1):
					var cell:=index(x,z)
					var local:=(Vector2(x,z)-center).rotated(yaw)
					# The small courts open to the paths on three sides; keep the rear scenery solid.
					var solid:=absf(local.x)<=3.2 and local.y<=-1.85 and local.y>=-3.1 if b.type=="story_circle" else Theater.blocked(local)
					if cell>=0 and solid:
						mask[cell]=0
			courtyard_sites.append(b)
			continue
		# A street-line town house blocks its real rooms, not a generic box.
		# The rotated box of a small house reached into neighbouring plots.
		var plan:Dictionary=b.get("houseDesignV354",{})
		var street_plan:bool=(b.type=="house" or plan.get("plotRoof",false)) and plan.get("streetLineV1",false)
		var outdoor_plan:bool=plan.has("proportionsV1") and plan.get("plot") is Array and plan.plot.size()>=3
		if drawn_rooms(b,plan):
			paint_courtyard_rooms(b,passage_cells,drawn_scale(b))
			courtyard_sites.append(b)
			continue
		if outdoor_plan or round_dwelling(plan) or ((plan.has("proportionsV1") or street_plan) and not plan.get("rooms",[]).is_empty()):
			paint_courtyard_rooms(b,passage_cells)
			if b.get("ready",true) and not b.houseDesignV354.get("fences",[]).is_empty():courtyard_sites.append(b)
			continue
		if b.type=="house" and b.get("ready",true) and b.get("houseDesignV354",{}).get("fences",[]).any(func(f):return f.get("domesticWall",false)):
			paint_courtyard_rooms(b,passage_cells)
			courtyard_sites.append(b)
			continue
		var size: Variant = clearance(b)
		if size!=null:paint(b.x,b.z,size.rx,size.rz,false)
	for resource in resources:
		if resource.kind not in ["tree","game","fish","berry"] and not resource.get("removed",false) and float(resource.get("amount",0))>0:
			paint(resource.x,resource.z,3.0,3.0,true)
	# Trees can be cleared for construction. Keep them in the walking mask.
	site_mask=mask.duplicate()
	for cell in passage_cells:site_mask[cell]=0
	# Keep the former building clearance when surveying land for a new site.
	for b:Dictionary in courtyard_sites:
		var extent:Dictionary=clearance(b)
		for z in range(ceili(b.z-extent.rz),floori(b.z+extent.rz)+1):
			for x in range(ceili(b.x-extent.rx),floori(b.x+extent.rx)+1):
				var cell:=index(x,z)
				if cell>=0:site_mask[cell]=0
	for resource in resources:
		if resource.kind=="tree" and not resource.get("removed",false) and float(resource.get("amount",0))>0:
			paint(resource.x,resource.z,1.4,1.4,true)
	# Roads are permanent until removed. Heat remains independent so a
	# demolished street falls back to actual pedestrian wear.
	var old_paved:=paved
	paved={}
	if not trail_world.is_empty():public_works=trail_world.get(Civic.KEY,[])
	for work:Dictionary in public_works:Civic.paint(self,work)
	var roads_changed:=old_paved!=paved
	if roads_changed:
		route_grids.clear()
		walking_road_time=-INF
	var buried:=0
	for key in heat.keys():
		var cell_index:=int(key)
		if cell_index<0 or cell_index>=mask.size() or mask[cell_index]!=1:
			heat.erase(key);heat_last.erase(key);buried+=1
	if buried>0 and not trail_world.is_empty():trail_world.trailChanges=float(trail_world.get("trailChanges",0))+1.0
	# Construction completion often keeps the same collision footprint.
	# Replanning every active worker is only necessary if access changed.
	if roads_changed or mask!=previous_mask:
		revision+=1
		cached_goal="";cached_path.clear()
		access_components=PackedInt32Array()
	else:
		access_components=previous_components
		walking_revision=previous_graph_revision
	if survey_fortifications.is_valid():survey_fortifications.call(self,buildings)

# Preserve the routes that already connect the hall to building doors, workers
# carrying goods and cargo. The baseline components are reused until rebuild.
func label_access_components() -> void:
	if access_components.size() == mask.size():return
	if walking_source!=null and mask==walking_source.mask:
		walking_source.label_access_components()
		access_components=walking_source.access_components
		return
	# All cells in an open horizontal run are connected. Between consecutive
	# rows, only runs with at least one overlapping column can connect.
	var parents := PackedInt32Array([0])
	var runs: Array[Vector3i] = []
	var previous_start := 0
	var previous_end := 0
	for z in height:
		Aside.breathe()
		var row := mask.slice(z*width,(z+1)*width)
		var previous := previous_start
		var x := 0
		while x < width:
			if row[x] == 0:
				x += 1
				continue
			var end := row.find(0,x)
			if end == -1:end = width
			var id := parents.size()
			parents.append(id)
			while previous < previous_end and runs[previous].y <= (z-1)*width+x:
				previous += 1
			var i := previous
			while i < previous_end and runs[i].x < (z-1)*width+end:
				var root := runs[i].z
				while parents[root] != root:
					parents[root] = parents[parents[root]]
					root = parents[root]
				var joined := mini(parents[id],root)
				parents[root] = joined
				parents[parents[id]] = joined
				parents[id] = joined
				i += 1
			runs.append(Vector3i(z*width+x,z*width+end,id))
			x = end
		previous_start = previous_end
		previous_end = runs.size()
	# Parent IDs always decrease. Resolve and number roots in scan order,
	# preserving the original flood fill's component numbers.
	var labels := PackedInt32Array()
	labels.resize(parents.size())
	access_components.resize(mask.size())
	access_components.fill(0)
	var count := 0
	for run in runs:
		var id := run.z
		if parents[id] == id:
			count += 1
			labels[id] = count
		else:
			labels[id] = labels[parents[id]]
		for x in range(run.x,run.y):
			access_components[x] = labels[id]

func reachable(from: Dictionary,to: Dictionary) -> bool:
	var a:=index(from.x,from.z);var b:=index(to.x,to.z)
	if a<0 or b<0 or mask[a]==0 or mask[b]==0:return false
	label_access_components()
	return access_components[a]!=0 and access_components[a]==access_components[b]

# A courtyard can isolate the front door of an older depot. A cart may
# then unload at another face of that same building. Only the first cell
# outside each solid face is eligible, never a point beyond a fence/river.
func loading_bay(depot:Dictionary,origin:Dictionary)->Variant:
	var start:Variant=nearest(origin)
	if start==null:return null
	# Use the nearest reachable loading door of a double warehouse. A side
	# wall is not a delivery point, even when it happens to be closer.
	var loading:=preload("res://scripts/building_proportions.gd").loading_entries(depot)
	if not loading.is_empty():
		var bay_at:Variant=null
		var distance_sq:=INF
		for point in loading:
			var landing:Variant=nearest(point,0)
			if landing==null:continue
			var d:=Vector2(start.x,start.z).distance_squared_to(Vector2(landing.x,landing.z))
			if d<distance_sq and reachable(start,landing):
				bay_at=landing
				distance_sq=d
		return bay_at
	var front:Variant=nearest(door(depot),0)
	if front!=null and reachable(start,front):return front
	if depot.type not in ["hall","warehouse","cellar"]:return null
	var best:Variant=null
	var distance:=INF
	for at:Vector2i in loading_faces(depot):
		var d:=Vector2(start.x,start.z).distance_squared_to(at)
		if d>=distance:continue
		var bay:={"x":at.x,"z":at.y}
		if reachable(start,bay):
			distance=d
			best=bay
	return best

# Where people leave this tile for a town hall standing on another one. "town"
# is that hall in this tile's own coordinates. The sides facing the town come
# first, any other open side is a detour. Null means the ground is enclosed.
func town_exit(origin:Dictionary,town:Vector2)->Variant:
	var start:Variant=nearest(origin)
	if start==null:return null
	label_access_components()
	var component:=access_components[index(start.x,start.z)]
	var half:=Vector2i(mini(112,-min_x),mini(97,-min_z))
	var at:=Vector2(start.x,start.z)
	var best:Variant=null
	var score:=INF
	for side:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var faces:=town.x*side.x>half.x or town.y*side.y>half.y
		var along:=half.y if side.x!=0 else half.x
		for step in range(-along,along+1):
			# The walkable ground ends a few steps short of the tile edge.
			for inset in 8:
				var x:=side.x*(half.x-inset) if side.x!=0 else step
				var z:=side.y*(half.y-inset) if side.y!=0 else step
				var cell:=index(x,z)
				if cell<0 or mask[cell]==0 or access_components[cell]!=component:continue
				var d:=at.distance_to(Vector2(x,z))+town.distance_to(Vector2(x,z))+(0. if faces else 1000.)
				if d<score:
					score=d
					best={"x":x,"z":z}
				break
	return best

func loading_faces(depot:Dictionary)->Array[Vector2i]:
	var faces:Array[Vector2i]=[]
	var loading:=preload("res://scripts/building_proportions.gd").loading_entries(depot)
	if not loading.is_empty():
		for bay in loading:
			if is_open(bay.x,bay.z):faces.append(Vector2i(floori(bay.x+.5),floori(bay.z+.5)))
		return faces
	var size:Variant=clearance(depot)
	if size==null:return faces
	var x:=floori(float(depot.x)+.5)
	var z:=floori(float(depot.z)+.5)
	for at:Vector2i in [Vector2i(floori(depot.x+size.rx)+1,z),Vector2i(ceili(depot.x-size.rx)-1,z),Vector2i(x,floori(depot.z+size.rz)+1),Vector2i(x,ceili(depot.z-size.rz)-1)]:
		if not is_open(at.x,at.y):continue
		faces.append(at)
	return faces

func open_perimeter(rect: Rect2i) -> bool:
	if not rect.has_area():return false
	var low := rect.position - Vector2i(min_x,min_z) - Vector2i.ONE
	var high := rect.end - Vector2i(min_x,min_z)
	if low.x<0 or low.y<0 or high.x>=width or high.y>=height:return false
	for x in range(low.x,high.x+1):
		if mask[low.y*width+x]==0 or mask[high.y*width+x]==0:return false
	for z in range(low.y+1,high.y):
		if mask[z*width+low.x]==0 or mask[z*width+high.x]==0:return false
	return true

# Reserve a public route to the same tower doorstep after a private lot is
# enclosed. A route through the family's gate is not public access.
func preserves_tower_paths(parcel:PackedVector2Array,buildings:Array)->bool:
	if parcel.size()<3:return true
	var entrances:Array=[]
	var source:Variant=null
	for b:Dictionary in buildings:
		if b.get("virtual",false) or b.get("hp",0)<=0:continue
		if b.type in FortProfile.TOWERS:entrances.append(door(b))
		if b.type in FortProfile.WALLS and Frontage.has_passage(b):entrances.append(Frontage.stair_entry(b))
		if b.type=="hall" or (source==null and b.type in FortProfile.GATES):source=door(b)
	if entrances.is_empty() or source==null:return true
	var bounds:=Rect2(parcel[0],Vector2.ZERO)
	for v in parcel:bounds=bounds.expand(v)
	var start:=Vector2i(bounds.position.floor())
	var box:=Rect2i(start,Vector2i(bounds.end.ceil())-start+Vector2i.ONE)
	if open_perimeter(box) and not (entrances+[source]).any(func(p):return box.grow(2).has_point(Vector2i(roundi(p.x),roundi(p.z)))):return true
	var origin:Variant=nearest(source,3)
	if origin==null:return true
	var targets:Array=[]
	for entry:Dictionary in entrances:
		var p:Variant=nearest(entry,2)
		if p!=null and reachable(origin,p):targets.append(p)
	if targets.is_empty():return true
	var cells:=mask.duplicate()
	for z in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var k:=index(x,z)
			if k>=0 and Geometry2D.is_point_in_polygon(Vector2(x,z),parcel):cells[k]=0
	var outside:=from_base_mask(min_x,min_z,width,height,cells)
	for p:Dictionary in targets:
		if not outside.reachable(origin,p):return false
	return true

# An empty ring around a plot does not mean a cart can reach it. Check the
# surveyed gate against the same loading faces that builders actually use.
# Outlying districts without a local hall use the cross-tile delivery system.
func can_supply_home(entry:Dictionary,buildings:Array)->bool:
	var local_hall:=false
	var approach:Variant=nearest(entry)
	for building:Dictionary in buildings:
		if building.type not in ["hall","warehouse"] or building.get("virtual",false):continue
		if not building.get("ready",true) or float(building.get("hp",0))<=0.:continue
		if building.type=="hall":local_hall=true
		if approach!=null and loading_bay(building,approach)!=null:return true
	return not local_hall

func preserves_access(candidate: Dictionary,buildings: Array,workers: Dictionary,cargo: Array) -> bool:
	var bounds: Variant=clearance(candidate)
	if bounds==null:return true
	var hall: Variant=null;var doors: Array=[]
	for building in buildings:
		if building.get("virtual",false) or float(building.get("hp",0))<=0 or clearance(building)==null:continue
		if building.type=="hall":hall=building
		if candidate.type in FortProfile.WALLS and Frontage.cuts_entry(candidate,building):return false
		if candidate.type in FortProfile.TOWERS and Frontage.cuts_entry(building,candidate):return false
		if building.type in FortProfile.WALLS and Frontage.has_passage(building):doors.append(Frontage.stair_entry(building))
		if building.type not in FortProfile.WALLS and not Walls.shares_wall(candidate,building):
			var loading:=preload("res://scripts/building_proportions.gd").loading_entries(building)
			if loading.is_empty():doors.append(door(building))
			else:doors.append_array(loading)
	if hall==null:return true
	var from: Variant=nearest(door(hall))
	if from==null:return false
	var occupants: Array=[]
	for worker in workers.values():
		if worker is Dictionary and float(worker.get("carried",0))>0 and worker.has("x") and worker.has("z"):occupants.append(worker)
	for item in cargo:
		if item is Dictionary and item.has("x") and item.has("z"):occupants.append(item)
	var first := Vector2i(ceili(float(candidate.x)-bounds.rx),ceili(float(candidate.z)-bounds.rz))
	var last := Vector2i(floori(float(candidate.x)+bounds.rx),floori(float(candidate.z)+bounds.rz))
	var footprint := Rect2i(first,last-first+Vector2i.ONE)
	var design:Dictionary=candidate.get("houseDesignV354",{})
	var fitted:bool=round_dwelling(design) or design.has("proportionsV1") or design.get("plotRoof",false) or design.get("denseRow",false)
	if not fitted and not footprint.has_point(Vector2i(from.x,from.z)) and open_perimeter(footprint):
		# A closed ring of open cells can carry every crossing path around
		# the footprint, provided none of the endpoints is inside it.
		var covered := (doors+occupants).any(func(anchor):
			var p: Variant=nearest(anchor)
			return p!=null and footprint.has_point(Vector2i(p.x,p.z)))
		if not covered:return true
	label_access_components()
	var start:=index(from.x,from.z);var baseline:=access_components[start];var targets: Dictionary={}
	var blocked:PackedByteArray
	if fitted or candidate.type in FortProfile.TYPES:
		var probe:=clone_for_placement_probe();probe.base=mask.duplicate();probe.rebuild([candidate],[]);blocked=probe.mask
	else:
		blocked=mask.duplicate()
		var clipped := footprint.intersection(Rect2i(min_x,min_z,width,height))
		for z in range(clipped.position.y,clipped.end.y):
			var row := (z-min_z)*width-min_x
			for x in range(clipped.position.x,clipped.end.x):blocked[row+x]=0
	for bay in preload("res://scripts/building_proportions.gd").loading_entries(candidate):
		var id:=index(bay.x,bay.z)
		if id<0 or blocked[id]==0 or access_components[id]!=baseline:return false
		targets[id]=true
	for anchor in occupants:
		var p: Variant=nearest(anchor)
		if p==null:continue
		var id:=index(p.x,p.z)
		if access_components[id]!=baseline:continue
		if blocked[id]==0:return false
		targets[id]=true
	var shifted_doors: Array[int]=[]
	for entrance in doors:
		var p: Variant=nearest(entrance)
		if p==null:continue
		var id:=index(p.x,p.z)
		if access_components[id]!=baseline:continue
		if blocked[id]==0:shifted_doors.append(id)
		else:targets[id]=true
	if blocked[start]==0 or not shifted_doors.is_empty():
		# A building entrance uses a nearby path tile. A newly covered waypoint
		# can move a short distance, while workers and cargo stay where they are.
		var after:=from_base_mask(min_x,min_z,width,height,blocked)
		after.label_access_components()
		if blocked[start]==0:start=nearby_approach(after,start,baseline,0)
		if start<0:return false
		var new_component:=int(after.access_components[start])
		for entrance in shifted_doors:
			if nearby_approach(after,entrance,baseline,new_component)<0:return false
		for target in targets:
			if after.access_components[target]!=new_component:return false
		return true
	# The positive and negative answers depend only on 4-neighbour
	# connectivity. Label horizontal runs instead of visiting the full
	# neighbourhood cell-by-cell for every candidate plot.
	targets.erase(start)
	if targets.is_empty():return true
	var after:=from_base_mask(min_x,min_z,width,height,blocked)
	after.label_access_components()
	var component:=int(after.access_components[start])
	if component==0:return false
	for target in targets:
		if int(after.access_components[target])!=component:return false
	return true


func nearby_approach(after: LocalNavigation,at: int,old_component: int,new_component: int) -> int:
	var origin:=point(at)
	for radius in [1,2]:
		for dz in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if maxi(absi(dx),absi(dz))!=radius:continue
				var id:=index(origin.x+dx,origin.z+dz)
				if id<0 or access_components[id]!=old_component:continue
				var component:=int(after.access_components[id])
				if component!=0 and (new_component==0 or component==new_component):return id
	return -1

var cached_goal := ""
var cached_path: Array = []
var failed_time := 0.0

func clear_line(a: Dictionary,b: Dictionary) -> bool:
	var distance := sqrt(pow(float(a.x)-b.x,2)+pow(float(a.z)-b.z,2))
	var n := maxi(1,ceili(distance*4))
	var ax: float=a.x;var az: float=a.z;var dx: float=b.x-ax;var dz: float=b.z-az
	for i in range(n+1):
		var xx := floori(ax+dx*i/n+0.5)-min_x
		var zz := floori(az+dz*i/n+0.5)-min_z
		if xx<0 or xx>=width or zz<0 or zz>=height or mask[zz*width+xx]!=1:return false
	return true

func record_traffic(from: Dictionary,to: Dictionary,weight := 1.0) -> void:
	var distance := sqrt(pow(float(from.x)-to.x,2)+pow(float(from.z)-to.z,2))
	if distance<=0:return
	var samples := maxi(1,ceili(distance/0.25))
	var contribution := distance/samples*maxf(0,weight)
	# Samples are a quarter metre apart, so several land in one cell: add them up
	# locally and write each cell once (same arithmetic as one write per sample).
	var fx: float=from.x;var fz: float=from.z;var tx: float=to.x;var tz: float=to.z
	var run_cell:=-1;var run_value:=0.0
	for j in samples:
		var fraction := (j+0.5)/samples
		var k := index(fx+(tx-fx)*fraction,fz+(tz-fz)*fraction)
		if k<0 or mask[k]!=1:continue
		if k!=run_cell:
			if run_cell>=0:
				var done := str(run_cell);heat[done]=run_value;heat_last[done]=trail_time
			run_cell=k;run_value=road_strength(k)
		run_value=minf(125,run_value+contribution)
	if run_cell>=0:
		var last_key := str(run_cell);heat[last_key]=run_value;heat_last[last_key]=trail_time
	if not trail_world.is_empty():trail_world.trailChanges=float(trail_world.get("trailChanges",0))+distance*maxf(0,weight)

func move(agent: Dictionary,target: Dictionary,dt: float,speed := 3.0,citizen := false,turn_first := false) -> bool:
	agent.moving=false
	if target.is_empty() or dt<=0:return false
	if not is_open(agent.x,agent.z):
		var position: Variant = nearest(agent)
		if position==null:return false
		agent.x=position.x;agent.z=position.z;cached_goal="";cached_path.clear()
	var goal: Variant = nearest(target)
	if goal==null:return false
	var key := str(goal.x)+":"+str(goal.z)
	if cached_goal!=key:
		var distance := sqrt(pow(float(agent.x)-goal.x,2)+pow(float(agent.z)-goal.z,2))
		var route_result: Variant
		if citizen:route_result=walk_route(agent,goal)
		elif distance<3 and clear_line(agent,goal):route_result=[goal]
		else:route_result=route(agent,goal)
		cached_path = route_result if route_result!=null else []
		cached_goal=key;failed_time=0.0
	var remaining_distance := sqrt(pow(float(agent.x)-goal.x,2)+pow(float(agent.z)-goal.z,2))
	if cached_path.is_empty() and remaining_distance>0.18:
		failed_time+=dt
		if failed_time>4:cached_goal="";agent.pathFailure=int(agent.get("pathFailure",0))+1
		return false
	var remaining := dt
	while not cached_path.is_empty() and remaining>0 and speed>0:
		var p: Dictionary = cached_path[0]
		var d := sqrt(pow(float(agent.x)-p.x,2)+pow(float(agent.z)-p.z,2))
		if d<0.015:cached_path.pop_front();continue
		var k := index(agent.x,agent.z)
		var boost := road_boost(k) if k>=0 else 1.0
		var facing:=atan2(p.x-agent.x,p.z-agent.z)
		if turn_first:
			var current:=float(agent.get("heading",0.0))
			var turn:=angle_difference(current,facing)
			if absf(turn)>0.12:
				var seconds:=minf(remaining,absf(turn)/5.6)
				agent.heading=rotate_toward(current,facing,seconds*5.6)
				remaining-=seconds
				if remaining<=0.000001:break
		var step := minf(d,speed*remaining*boost)
		var next := {"x":agent.x+(p.x-agent.x)/d*step,"z":agent.z+(p.z-agent.z)/d*step}
		if not clear_line(agent,next):cached_goal="";cached_path.clear();break
		record_traffic(agent,next)
		agent.heading=facing
		agent.x=next.x;agent.z=next.z
		remaining-=step/(speed*boost)
		agent.moving=true
		if step>=d-0.001:cached_path.pop_front()
	return sqrt(pow(float(agent.x)-goal.x,2)+pow(float(agent.z)-goal.z,2))<0.18


# Placement previews may rebuild collision masks and remove the preview's
# blocked trail cells. Neither those edits nor timestamps belong to the live map.
func clone_for_placement_probe(with_road_costs:=false) -> LocalNavigation:
	var probe:=clone_for_agent()
	probe.heat=heat.duplicate() if with_road_costs else {}
	probe.heat_last=heat_last.duplicate() if with_road_costs else {}
	probe.trail_world={}
	probe.walking_source=null
	return probe

func clone_for_agent() -> LocalNavigation:
	# Both masks already describe this tile. Rebuilding an all-open temporary
	# grid here does one callable invocation per cell for every worker clone.
	var copy := LocalNavigation.new(min_x,min_z,width,height)
	copy.base=base.duplicate();copy.mask=mask.duplicate()
	copy.walking_source=walking_source if walking_source!=null else self
	copy.revision=revision
	copy.access_components=access_components
	copy.site_mask=site_mask
	copy.heat=heat;copy.heat_last=heat_last;copy.trail_time=trail_time
	copy.trail_world=trail_world
	copy.public_works=public_works
	copy.paved=paved
	return copy
