extends RefCounted
## One watershed sample, shared by atlas water, detail banks and the rendered bed.
## Components are rough/fast reach, silty/backwater reach and open gravel ford.
## The first two depend on stable geography. Flood state is sampled separately:
## it may change on a loaded map without regenerating the river spline.

static func character(cell: Dictionary, downstream: Dictionary, has_lake: bool) -> Vector2:
	if not cell.get("land", false): return Vector2.ZERO # The estuary grades into sand.
	var height := float(cell.get("h", 0.0))
	var gradient := maxf(0.0, height - float(downstream.get("h", height)))
	var distance := Vector2(float(cell.get("c",0))-float(downstream.get("c",0)), float(cell.get("r",0))-float(downstream.get("r",0))).length()
	gradient /= maxf(distance, 1.0)
	var width := float(cell.get("riverWidth", 3.0))
	var rapid := smoothstep(0.85, 5.2, gradient) * smoothstep(2.0, 10.0, height)
	var backwater := (1.0 - smoothstep(.5, 2.7, gradient)) * (1.0 - smoothstep(8.0, 27.0, height))
	backwater *= lerpf(.5, 1., smoothstep(2.2, 8.5, width))
	if has_lake: return Vector2(0., maxf(backwater, .83))
	return Vector2(rapid, backwater * (1. - rapid))

static func open_ford(cell: Dictionary) -> bool:
	return cell.get("ford", false) and not cell.get("floodedFord", false) and not cell.get("bridge", false)

static func crossing_strength(at: Vector2, center: Vector2, tangent: Vector2, width: float) -> float:
	var offset := at - center
	if absf(offset.dot(tangent.orthogonal())) > width + 1.5: return 0.
	return 1. - smoothstep(5.5, 10.5, absf(offset.dot(tangent)))

# A river pebble bar is a light interruption in the bank, not a row of icons.
# Colors are pigment in the linear renderer's working space, not UI labels.
static func bank_color(sample: Vector3) -> Color:
	var sand := Color(.48,.40,.265)
	var shale := Color(.292,.307,.277)
	var peat := Color(.236,.252,.148)
	var gravel := Color(.59,.53,.398)
	return sand.lerp(shale, sample.x).lerp(peat, sample.y).lerp(gravel, sample.z * .9)
