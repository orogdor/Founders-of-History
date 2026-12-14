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
