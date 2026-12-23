extends RefCounted

const Navigation = preload("res://scripts/local_navigation.gd")
const Frontage = preload("res://scripts/fortress_frontage.gd")
const Fort = preload("res://scripts/fortification_profile.gd")
const Farming = preload("res://scripts/farming.gd")
const Queue = preload("res://scripts/min_priority_queue.gd")
const ROAD_RANGE := 16
const APPROACH_RANGE := 9
const GRID_SIDE := ROAD_RANGE * 2 + 1
const DIRECT_COST := 1.0
const OUTLINE := Color("172723")
const ENTRANCE := Color("ffe6a4")
const LINK := Color("8af5df")
const WARNING := Color("ffa28b")
const LOT := Color("e8c67a")
const SITE := Color("f1ffd2")

static var guide_material: StandardMaterial3D

static func doorway(candidate: Dictionary, yaw: float) -> Dictionary:
	var kind := str(candidate.type)
	var centre := Vector2(float(candidate.x),float(candidate.z))
	var direction := Vector2(sin(yaw),cos(yaw))
	var entry := Navigation.door(candidate)
	var door := Vector2(float(entry.x),float(entry.z))
	if kind in Fort.TOWERS and not candidate.has("seaFooting"):
		# Navigation reserves working space around the tower; the actual public
		# threshold follows the model's approach corridor, even when attached.
		door = centre + direction * Frontage.doorway_depth(candidate)
	if centre.distance_squared_to(door)>.01 and (candidate.has("accessEntry") or candidate.has("landEntry")):
		direction = centre.direction_to(door)
	return {"door":door,"front":direction}

static func candidate_mask(nav: LocalNavigation, candidate: Dictionary) -> PackedByteArray:
	var planned: Dictionary = candidate.get("houseDesignV354",{})
	if candidate.type not in Fort.TYPES and not (planned.get("streetLineV1",false) or planned.get("plotRoof",false) or planned.get("denseRow",false)):
		return PackedByteArray()
	# Exact build mask for gates, attached towers and custom-room plans. Never
	# modify the real graph or the trace/traffic dictionaries shared by workers.
	var probe := Navigation.new(nav.min_x,nav.min_z,nav.width,nav.height)
	probe.base = nav.mask
	probe.rebuild([candidate],[])
	return probe.mask

static func nearby_fields(door: Vector2, fields: Array) -> Array:
	var result: Array=[]
	for field: Dictionary in fields:
		var size:=Farming.field_size(field)
		var extents:=Vector2(float(size.width),float(size.depth))*.5
		if door.distance_to(Vector2(field.x,field.z))<=extents.length()+ROAD_RANGE*sqrt(2.0)+1.0:
			result.append(field)
	return result

static func inside_field(point: Vector2i, fields: Array) -> bool:
	for field: Dictionary in fields:
		if Farming.field_contains(field,{"x":point.x,"z":point.y},0.0):return true
	return false

static func read_road(nav: LocalNavigation,index: int) -> bool:
	# LocalNavigation.road_strength can initialize missing timestamps in old
	# saves. Taking a preview must not write them back.
	var key := str(index)
	var strength := float(nav.heat.get(key,0.0))
	if strength<4.0:return false
	return Navigation.road_level(Navigation.decay_road_strength(strength,maxf(0.0,nav.trail_time-float(nav.heat_last.get(key,nav.trail_time)))))>0

static func grid_point(point: Vector2) -> Vector2i:
	# LocalNavigation.index rounds halves toward positive infinity.
	return Vector2i(floori(point.x+.5),floori(point.y+.5))

static func cell_position(cell: int, origin: Vector2i) -> Vector2:
	return Vector2(origin+Vector2i(cell%GRID_SIDE,cell/GRID_SIDE))

static func connect_street(nav: LocalNavigation, candidate: Dictionary, door: Vector2, front: Vector2, fields: Array) -> Dictionary:
	var answer := {"approachable":false,"path":PackedVector2Array(),"distance":0.0}
	if nav==null or nav.mask.is_empty():return answer
	var centre := grid_point(door)
	var origin := centre-Vector2i(ROAD_RANGE,ROAD_RANGE)
	var rect: Variant = Navigation.clearance(candidate)
	var building := Vector2(float(candidate.x),float(candidate.z))
	var exact := candidate_mask(nav,candidate)
	var fields_here := nearby_fields(door,fields)
	var walk := PackedByteArray()
	var public_ground := PackedByteArray()
	var is_road := PackedByteArray()
	walk.resize(GRID_SIDE*GRID_SIDE)
	public_ground.resize(walk.size())
	is_road.resize(walk.size())
	var roads := 0
	# A fresh town can show doorstep access without surveying a larger road
	# grid. On an established tile read the right contiguous mask rows.
	var span:=ROAD_RANGE if not nav.heat.is_empty() else APPROACH_RANGE
	var left:=maxi(ROAD_RANGE-span,nav.min_x-origin.x)
	var right:=mini(ROAD_RANGE+span+1,nav.min_x+nav.width-origin.x)
	var top:=maxi(ROAD_RANGE-span,nav.min_z-origin.y)
	var bottom:=mini(ROAD_RANGE+span+1,nav.min_z+nav.height-origin.y)
	var use_fences:=not nav.herd_fences.is_empty()
	var use_fields:=not fields_here.is_empty()
	var dense_traffic:=nav.heat.size()>walk.size()
	var has_exact:=not exact.is_empty()
	# Sample the same metre grid as workers, with the proposed building on it.
	# Also exclude planted plots, as the street painter does for aprons.
	for z in range(top,bottom):
		var nav_row:=(z+origin.y-nav.min_z)*nav.width+origin.x-nav.min_x
		var grid_row:=z*GRID_SIDE
		var z_world:=z+origin.y
		var footprint_row:=rect!=null and absf(float(z_world)-building.y)<=float(rect.rz)
		for x in range(left,right):
			var n:=nav_row+x
			if nav.mask[n]==0 or (use_fences and nav.herd_fences.has(n)):continue
			var x_world:=x+origin.x
			if use_fields and inside_field(Vector2i(x_world,z_world),fields_here):continue
			var local:=grid_row+x
			public_ground[local]=1
			if has_exact:
				if exact[n]==0:continue
			elif footprint_row and absf(float(x_world)-building.x)<=float(rect.rx):
				continue
			walk[local]=1
			if dense_traffic and read_road(nav,n):
				is_road[local]=1
				roads+=1
	if not dense_traffic:
		for key in nav.heat:
			var n:=int(key)
			if n<0 or n>=nav.mask.size():continue
			var x:=n%nav.width+nav.min_x-origin.x
			var z:=n/nav.width+nav.min_z-origin.y
			if x<left or x>=right or z<top or z>=bottom:continue
			var local:=z*GRID_SIDE+x
			if walk[local]!=0 and read_road(nav,n):
				is_road[local]=1
				roads+=1

	var from := nearest_step(walk,public_ground,origin,door,front)
	if from<0:return answer
	answer.approachable=true
	if roads==0:return answer
	# One small, distance-bounded Dijkstra query to all nearby roads. Diagonal
	# corner rules are identical to the walking grid used by the citizens.
	var costs := PackedFloat32Array();costs.resize(walk.size());costs.fill(INF)
	var prev := PackedInt32Array();prev.resize(walk.size());prev.fill(-1)
	var visited := PackedByteArray();visited.resize(walk.size())
	var queue := Queue.new()
	costs[from]=door.distance_to(cell_position(from,origin))
	queue.push(float(costs[from]),from)
	var goal := -1
	while queue.size()>0:
		var k: int = queue.pop()
		if visited[k]!=0:continue
		visited[k]=1
		var distance := float(costs[k])
		if distance>ROAD_RANGE:break
		if is_road[k]!=0:
			goal=k
			break
		var i:=Vector2i(k%GRID_SIDE,k/GRID_SIDE)
		for step: Vector2i in Navigation.DIRS:
			var p:=i+step
			if p.x<0 or p.x>=GRID_SIDE or p.y<0 or p.y>=GRID_SIDE:continue
			var next:=p.y*GRID_SIDE+p.x
			if visited[next]!=0 or walk[next]==0:continue
			var diagonal:=step.x!=0 and step.y!=0
			if diagonal and (walk[i.y*GRID_SIDE+p.x]==0 or walk[p.y*GRID_SIDE+i.x]==0):continue
			var score:=distance+(Navigation.DIAGONAL_COST if diagonal else DIRECT_COST)
			if score>=float(costs[next]) or score>ROAD_RANGE:continue
			costs[next]=score
			prev[next]=k
			queue.push(score,next)
	if goal<0:return answer
	var found := PackedVector2Array()
	var cursor := goal
	while cursor>=0:
		found.append(cell_position(cursor,origin))
		cursor=prev[cursor]
	found.reverse()
	answer.path=found
	answer.distance=float(costs[goal])
	return answer

static func nearest_step(walk: PackedByteArray, public_ground: PackedByteArray, origin: Vector2i, door: Vector2, front: Vector2) -> int:
	# A rotated building may push the worker waypoint outside the conservative
	# footprint. Resolve on that same public side, never by snapping through a
	# wall, a field or a water cell.
	var centre := grid_point(door)-origin
	var centre_cell := centre.y*GRID_SIDE+centre.x
	if walk[centre_cell]!=0:return centre_cell
	var best := -1
	var score := INF
	for dz in range(-APPROACH_RANGE,APPROACH_RANGE+1):
		for dx in range(-APPROACH_RANGE,APPROACH_RANGE+1):
			var pick := centre+Vector2i(dx,dz)
			var k := pick.y*GRID_SIDE+pick.x
			if walk[k]==0:continue
			var offset := Vector2(pick+origin)-door
			var d2:=offset.length_squared()
			if d2>=score or d2>APPROACH_RANGE*APPROACH_RANGE:continue
			if offset.dot(front)<-.52:continue
			if not public_line(public_ground,origin,door,Vector2(pick+origin)):continue
			best=k
			score=d2
			if score<.001:return best
	return best

static func public_line(mask: PackedByteArray, origin: Vector2i, from: Vector2, to: Vector2) -> bool:
	var steps:=maxi(1,ceili(from.distance_to(to)*4.0))
	for j in range(steps+1):
		var p := grid_point(from.lerp(to,float(j)/steps))-origin
		if mask[p.y*GRID_SIDE+p.x]==0:return false
	return true

## Outline of the walls to be built, turned with the preview.
static func footprint(candidate: Dictionary, plan: Dictionary, yaw: float) -> PackedVector2Array:
	var centre := Vector2(float(candidate.x),float(candidate.z))
	var half := Vector2(float(plan.get("extentX",0)),float(plan.get("extentZ",0)))
	var turn := yaw
	if half.x<.4 or half.y<.4:
		var rect: Variant = Navigation.clearance(candidate)
		if rect==null:return PackedVector2Array()
		half=Vector2(float(rect.rx),float(rect.rz))
		turn=0.0
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		out.append(centre+(corner*half).rotated(-turn))
	return out

static func guide_mesh(door: Vector2, front: Vector2, route: PackedVector2Array, height_at: Callable, parcel: PackedVector2Array, blocked: bool, blocker: Dictionary = {}, footprint := PackedVector2Array()) -> ArrayMesh:
	if guide_material==null:
		guide_material=StandardMaterial3D.new()
		guide_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		guide_material.cull_mode=BaseMaterial3D.CULL_DISABLED
		guide_material.vertex_color_use_as_albedo=true
		guide_material.disable_fog=true
		# In a dense forest the canopy would hide the site. The same lines are
		# drawn once more over the trees, softly, so the plot is always readable.
		var above:=guide_material.duplicate() as StandardMaterial3D
		above.no_depth_test=true
		above.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		above.albedo_color=Color(1,1,1,.72)
		above.render_priority=20
		guide_material.next_pass=above
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(guide_material)
	for i in footprint.size():
		var a:=footprint[i]
		var b:=footprint[(i+1)%footprint.size()]
		strip(s,a,b,.30,.18,OUTLINE,height_at)
		strip(s,a,b,.17,.21,WARNING if blocked else SITE,height_at)
	for i in parcel.size():
		var a:=parcel[i]
		var b:=parcel[(i+1)%parcel.size()]
		strip(s,a,b,.15,.20,OUTLINE,height_at)
		strip(s,a,b,.075,.23,LOT,height_at)
	if not blocker.is_empty():
		var extent: Vector2=blocker.extent
		var centre: Vector2=blocker.centre
		var corners: Array[Vector2]=[centre+Vector2(-extent.x,-extent.y),centre+Vector2(extent.x,-extent.y),
			centre+Vector2(extent.x,extent.y),centre+Vector2(-extent.x,extent.y)]
		for i in corners.size():
			var a:=corners[i]
			var b:=corners[(i+1)%corners.size()]
			var from:=a.move_toward(b,1.85)
			var to:=b.move_toward(a,1.85)
			strip(s,a,from,.27,.25,OUTLINE,height_at)
			strip(s,a,from,.13,.28,WARNING,height_at)
			strip(s,to,b,.27,.25,OUTLINE,height_at)
			strip(s,to,b,.13,.28,WARNING,height_at)
	for edge in range(route.size()-1):
		var a:=route[edge]
		var b:=route[edge+1]
		var distance:=a.distance_to(b)
		var dash:=a.lerp(b,minf(.77/maxf(distance,.001),.92))
		strip(s,a,dash,.29,.26,OUTLINE,height_at)
		strip(s,a,dash,.16,.29,LINK,height_at)
	if not route.is_empty():
		var finish:=route[route.size()-1]
		for i in 12:
			var a:=finish+Vector2.from_angle(TAU*float(i)/12.0)*.62
			var b:=finish+Vector2.from_angle(TAU*float(i+1)/12.0)*.62
			strip(s,a,b,.22,.28,OUTLINE,height_at)
			strip(s,a,b,.125,.31,LINK,height_at)
	var side := front.orthogonal()
	# A filled chevron points IN to the public door. The neutral outline
	# remains legible over sunlit grass, shadowed cobbles and red ghost tint.
	var nose := door-front*.52
	var tail := door+front*1.65
	var notch := door+front*.87
	poly(s,[nose-front*.20,tail+side*.96,notch,tail-side*.96],.39,OUTLINE,height_at)
	poly(s,[nose,tail+side*.71,notch-front*.13,tail-side*.71],.43,WARNING if blocked else ENTRANCE,height_at)
	return s.commit()

static func strip(s: SurfaceTool,a: Vector2,b: Vector2,half: float,lift: float,color: Color,height_at: Callable) -> void:
	var direction:=a.direction_to(b)
	if direction.is_zero_approx():return
	var side:=direction.orthogonal()*half
	var count:=maxi(1,ceili(a.distance_to(b)/.66))
	for i in count:
		var x:=a.lerp(b,float(i)/count)
		var y:=a.lerp(b,float(i+1)/count)
		poly(s,[x+side,y+side,y-side,x-side],lift,color,height_at)

static func poly(s: SurfaceTool,points: Array[Vector2],lift: float,color: Color,height_at: Callable) -> void:
	for i in range(1,points.size()-1):
		for j: int in [0,i,i+1]:
			var p:=points[j]
			s.set_color(color)
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(p.x,float(height_at.call(p.x,p.y))+lift,p.y))
