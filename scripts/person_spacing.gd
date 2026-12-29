extends RefCounted
## Detail-map standing positions. Simulation targets stay at the door or workbench.
const DISTANCE := 0.78
var cells := {}
const EMPTY_BUCKET: Array = []

## Reserve a short approach to each actual entrance for passing traffic.
## This index belongs to the view. Doors remain open in the navigation
## grid and the economy still delivers to the same doorstep.
const Proportions=preload("res://scripts/building_proportions.gd")
const DOOR_BUCKET:=6.
var entrances:Dictionary={}
var door_buildings:Array=[]
var door_count:=-1
var door_revision:=-1
var door_grid:=0

func bind_doors(buildings:Array,nav:Variant)->void:
	var revision:=int(nav.revision) if nav is LocalNavigation else -1
	var grid:=int(nav.get_instance_id()) if nav is LocalNavigation else 0
	if door_count==buildings.size() and door_revision==revision and door_grid==grid and is_same(door_buildings,buildings):return
	door_count=buildings.size()
	door_buildings=buildings
	door_revision=revision
	door_grid=grid
	entrances.clear()
	for building:Dictionary in buildings:
		# Completion may leave the collision mask and revision unchanged.
		# Include the planned entrance from the start of construction.
		if not building.has("type") or not building.has("x") or not building.has("z"):continue
		var plan:Dictionary=building.get("houseDesignV354",{})
		var angle:=-float(building.get("buildingRotationV228",building.get("shoreAngle",0.)))
		var indexed:=false
		if plan.has("id") and not plan.get("rooms",[]).is_empty():
			var scale:=LocalNavigation.drawn_scale(building)
			var fit:Array=Proportions.Fits.data.get(plan.id,{}).get("scale",[1.,1.,1.])
			var stretch:=Vector2(fit[0],fit[2])*scale
			var source:=building
			if LocalNavigation.drawn_rooms(building,plan):
				plan=plan.merged({"modelOrigin":LocalNavigation.FenceGeometry.dict_point(LocalNavigation.FenceCollision.origin(plan))},true)
				source=building.merged({"houseDesignV354":plan},true)
			for cut:Dictionary in plan.get("openings",[]):
				if cut.get("group")!="outer" or cut.get("type")!="door" or not cut.has("point"):continue
				var step:=Proportions.approach(source,cut,scale)
				var at:=Vector2(step.x,step.z)
				var local:=Proportions.local_point(plan,LocalNavigation.FenceGeometry.point(cut.point))*scale
				var threshold:=Vector2(building.x,building.z)+local.rotated(angle)
				var front:=threshold.direction_to(at)
				if front.is_zero_approx():continue
				# Convert the opening span along the wall, including stretched
				# shells. A wide loading door needs more room than a cottage.
				var span:=float(cut.get("spanPx",70.))/LocalNavigation.FenceGeometry.PX_PER_M
				if stretch.x>0. and stretch.y>0.:
					span/=(front.orthogonal().rotated(-angle)/stretch).length()
				index_door(at,front,clampf(span*.5+.46,1.15,2.4))
				indexed=true
		# Older saves without a floor plan still have a service doorstep.
		if (not indexed and building.get("type") in ["hall","house","warehouse","fisher"]) or building.has("accessEntry") or building.has("landEntry"):
			var step:=LocalNavigation.door(building)
			index_door(Vector2(step.x,step.z),Vector2.DOWN.rotated(angle),1.15)

func index_door(at:Vector2,front:Vector2,width:float)->void:
	var entry:={"at":at,"front":front,"side":front.orthogonal(),"width":width}
	var low:=Vector2i(((at-Vector2.ONE*3.)/DOOR_BUCKET).floor())
	var high:=Vector2i(((at+Vector2.ONE*3.)/DOOR_BUCKET).floor())
	for row in range(low.y,high.y+1):
		for col in range(low.x,high.x+1):
			var cell:=Vector2i(col,row)
			if not entrances.has(cell):entrances[cell]=[]
			entrances[cell].append(entry)

func doorway(at:Vector2)->Dictionary:
	for entry:Dictionary in entrances.get(Vector2i((at/DOOR_BUCKET).floor()),EMPTY_BUCKET):
		var offset:Vector2=at-entry.at
		var depth:=offset.dot(entry.front)
		if depth>=-1.6 and depth<=1.2 and absf(offset.dot(entry.side))<entry.width:return entry
	return {}

func can_wait(origin:Vector2,point:Vector2,nav:Variant,neighbors:Variant,stay_clear:bool)->bool:
	if stay_clear and not doorway(point).is_empty():return false
	if not available(point) or (neighbors!=null and not neighbors.available(point)):return false
	if nav==null:return true
	if not (nav.standing_space(point) if nav is LocalNavigation else nav.is_open(point.x,point.y)):return false
	return not nav.is_open(origin.x,origin.y) or nav.clear_line({"x":origin.x,"z":origin.y},{"x":point.x,"z":point.y})

func available(point: Vector2) -> bool:
	var cell := Vector2i((point / DISTANCE).floor())
	for z in range(-1,2):
		for x in range(-1,2):
			for other: Vector2 in cells.get(cell+Vector2i(x,z),EMPTY_BUCKET):
				if point.distance_squared_to(other) < DISTANCE*DISTANCE: return false
	return true

func reserve(point: Vector2) -> Vector2:
	var cell := Vector2i((point / DISTANCE).floor())
	if not cells.has(cell): cells[cell] = []
	cells[cell].append(point)
	return point

func claim(origin: Vector2, key: String, previous: Vector2, nav, neighbors = null, stopped:=false) -> Vector2:
	var precise:=nav is LocalNavigation
	var open:bool=nav==null or (nav.standing_space(origin) if precise else nav.is_open(origin.x,origin.y))
	var stay_clear:=stopped and not entrances.is_empty()
	var entry:=doorway(origin) if stay_clear else {}
	if not entry.is_empty():
		# Prefer a free place beside the door to a ring on its centreline.
		# Keep it from frame to frame even as the other side becomes free.
		if previous!=origin and previous.distance_squared_to(origin)<9. and can_wait(origin,previous,nav,neighbors,true):
			return reserve(previous)
		var side:Vector2=entry.side
		if posmod(key.hash(),2)==1:side=-side
		for row in [0.,DISTANCE*1.04,-DISTANCE*1.04]:
			for sign_ in [1.,-1.]:
				var candidate:Vector2=entry.at+side*sign_*(entry.width+.17)+entry.front*row
				if can_wait(origin,candidate,nav,neighbors,true):return reserve(candidate)
	elif open and available(origin) and (neighbors == null or neighbors.available(origin)):
		return reserve(origin)
	var start := posmod(key.hash(),24) * TAU / 24.0
	for ring in range(0,7):
		var count := maxi(1,ring*6)
		for index in count:
			var candidate := previous if ring==0 else origin + Vector2.from_angle(start+TAU*index/count)*(DISTANCE*1.04*ring)
			if ring==0 and candidate.is_equal_approx(origin): continue
			if can_wait(origin,candidate,nav,neighbors,stay_clear):return reserve(candidate)
	if precise and not open:
		var nearest:Variant=nav.nearest({"x":origin.x,"z":origin.y})
		if nearest!=null:return reserve(Vector2(nearest.x,nearest.z))
	return reserve(origin)

## When a side lane ends at a wall, adding the previous lateral offset
## to the next forward step can land inside the wall. Recover from the
## last drawn position instead of teleporting to a free lane across the road.
static func round_corner(previous:Vector2,goal:Vector2,dt:float,nav:Variant)->Vector2:
	var travel:=previous.move_toward(goal,dt*6.5)
	var start:={"x":previous.x,"z":previous.y}
	for candidate:Vector2 in [travel,Vector2(travel.x,previous.y),Vector2(previous.x,travel.y)]:
		if candidate==previous:continue
		if not (nav.standing_space(candidate) if nav is LocalNavigation else nav.is_open(candidate.x,candidate.y)):continue
		if nav.clear_line(start,{"x":candidate.x,"z":candidate.y}):return candidate
	return previous

## Reserve the full gap immediately, but ease only the sideways correction.
## Forward travel stays on the actor's own clock. Never ease through a wall
## or keep an old offset across a long visibility gap or a clock reset.
static func smooth_claim(at:Vector2, desired:Vector2, last_offset:Vector2, dt:float, nav:Variant) -> Vector2:
	if dt<0.0 or dt>.5:return desired
	var target:=desired-at
	if last_offset.is_equal_approx(target):return desired
	var shown:=at+last_offset.move_toward(target,dt*1.8)
	if nav!=null:
		if not (nav.standing_space(shown) if nav is LocalNavigation else nav.is_open(shown.x,shown.y)):return desired
		if nav.is_open(at.x,at.y) and not nav.clear_line({"x":at.x,"z":at.y},{"x":shown.x,"z":shown.y}):return desired
	return shown
