extends RefCounted
## Detail-map standing positions. Simulation targets stay at the door or workbench.
const DISTANCE := 0.78
var cells := {}
const EMPTY_BUCKET: Array = []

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

func claim(origin: Vector2, key: String, previous: Vector2, nav, neighbors = null) -> Vector2:
	var precise:=nav is LocalNavigation
	var open:bool=nav==null or (nav.standing_space(origin) if precise else nav.is_open(origin.x,origin.y))
	if open and available(origin) and (neighbors == null or neighbors.available(origin)):
		return reserve(origin)
	var start := posmod(key.hash(),24) * TAU / 24.0
	for ring in range(0,7):
		var count := maxi(1,ring*6)
		for index in count:
			var candidate := previous if ring==0 else origin + Vector2.from_angle(start+TAU*index/count)*(DISTANCE*1.04*ring)
			if ring==0 and candidate.is_equal_approx(origin): continue
			if not available(candidate) or (neighbors!=null and not neighbors.available(candidate)): continue
			if nav!=null:
				if not (nav.standing_space(candidate) if precise else nav.is_open(candidate.x,candidate.y)): continue
				if nav.is_open(origin.x,origin.y) and not nav.clear_line({"x":origin.x,"z":origin.y},{"x":candidate.x,"z":candidate.y}): continue
			return reserve(candidate)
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
