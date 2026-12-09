extends RefCounted

const Paths = preload("res://scripts/detail_period_path_materials.gd")
const TURN_STEPS := 6


# Every branch contains the draw segments outward from the same point.
# Trimming shares the exact position and cross section with the junction mesh.
static func join(anchor: Vector2, branches: Array) -> Array:
	if branches.size() < 3:
		return []
	var ordered := branches.duplicate()
	ordered.sort_custom(func(a, b): return a.direction.angle() < b.direction.angle())
	var reach := 0.0
	for i in ordered.size():
		var a: Dictionary = ordered[i]
		var b: Dictionary = ordered[(i + 1) % ordered.size()]
		var gap := fposmod(b.direction.angle() - a.direction.angle(), TAU)
		if gap < 0.32:
			return []
		var width := maxf(a.segments[0].width, b.segments[0].width)
		var corner_distance := width / tan(minf(gap, PI * 0.9) * 0.5)
		reach = maxf(reach, maxf(width * 1.35, corner_distance + width * 0.65))
	var mouths := []
	for branch in ordered:
		var mouth := find_mouth(anchor, branch, reach)
		if mouth.is_empty():
			return []
		mouths.append(mouth)
	for mouth: Dictionary in mouths:
		for segment: Dictionary in mouth.covered:
			segment.hidden = true
		var segment: Dictionary = mouth.segment
		if mouth.forward:
			segment.distance += segment.a.distance_to(mouth.point)
			segment.a = mouth.point
		else:
			segment.b = mouth.point
	return mouths


static func find_mouth(anchor: Vector2, branch: Dictionary, reach: float) -> Dictionary:
	var covered := []
	var last := anchor
	var distance := 0.0
	for segment: Dictionary in branch.segments:
		var start: Vector2 = segment.a if branch.forward else segment.b
		var finish: Vector2 = segment.b if branch.forward else segment.a
		if segment.get("hidden", false) or not start.is_equal_approx(last):
			return {}
		var length := start.distance_to(finish)
		if distance + length > reach + 0.0001:
			var direction := (finish - start) / length
			var point := start + direction * maxf(0.0, reach - distance)
			return {
				"direction": direction, "point": point,
				"across": Vector2(-direction.y, direction.x) * float(segment.width),
				"rise": segment.rise, "shoulder": segment.shoulder,
				"segment": segment, "covered": covered, "forward": branch.forward,
			}
		distance += length
		covered.append(segment)
		last = finish
	return {}


static func fill(mesh: SurfaceTool, anchor: Vector2, mouths: Array, height_at: Callable, offset: Vector2, lift: float) -> void:
	var middle := Vector4(anchor.x, anchor.y, 0.0, 0.0)
	# Lane UVs relate to an arm, not to the plaza in the middle. Carry a
	# separate interpolated fade so grass stripes/ruts cannot cross the hub.
	var reach_squared := INF
	for mouth: Dictionary in mouths:
		reach_squared = minf(reach_squared, anchor.distance_squared_to(mouth.point))
	var inv_reach_squared := 1.0 / maxf(.001, reach_squared)
	for i in mouths.size():
		var a: Dictionary = mouths[i]
		var b: Dictionary = mouths[(i + 1) % mouths.size()]
		var cross_section := Paths.RAISED_PROFILE if float(a.rise) > 0.0 else Paths.FLAT_PROFILE
		for j in cross_section.size() - 1:
			var p := at_mouth(a, cross_section[j])
			var q := at_mouth(a, cross_section[j + 1])
			triangle(mesh, middle, p, q, height_at, offset, lift, a.shoulder, anchor, inv_reach_squared)

		var inner := turn(a, b, 0.61)
		var ridge := turn(a, b, 0.78)
		var outer := turn(a, b, 1.0)
		for j in TURN_STEPS:
			var t0 := float(j) / TURN_STEPS
			var t1 := float(j + 1) / TURN_STEPS
			var inside := curve_vertex(inner, t0, 0.61, 0.0)
			var next_inside := curve_vertex(inner, t1, 0.61, 0.0)
			var peak := curve_vertex(ridge, t0, 0.78, lerpf(a.rise, b.rise, t0))
			var next_peak := curve_vertex(ridge, t1, 0.78, lerpf(a.rise, b.rise, t1))
			var edge := curve_vertex(outer, t0, 1.0, 0.0)
			var next_edge := curve_vertex(outer, t1, 1.0, 0.0)
			var shoulder := lerpf(a.shoulder, b.shoulder, (t0 + t1) * 0.5)
			triangle(mesh, middle, inside, next_inside, height_at, offset, lift, shoulder, anchor, inv_reach_squared)
			triangle(mesh, inside, peak, next_peak, height_at, offset, lift, shoulder, anchor, inv_reach_squared)
			triangle(mesh, inside, next_peak, next_inside, height_at, offset, lift, shoulder, anchor, inv_reach_squared)
			triangle(mesh, peak, edge, next_edge, height_at, offset, lift, shoulder, anchor, inv_reach_squared)
			triangle(mesh, peak, next_edge, next_peak, height_at, offset, lift, shoulder, anchor, inv_reach_squared)


static func turn(a: Dictionary, b: Dictionary, fraction: float) -> PackedVector2Array:
	var start: Vector2 = a.point + a.across * fraction
	var finish: Vector2 = b.point - b.across * fraction
	var control := (start + finish) * 0.5
	var intersection: Variant = Geometry2D.line_intersects_line(start, a.direction, finish, b.direction)
	if intersection is Vector2 and (intersection - start).dot(a.direction) < 0.0 and (intersection - finish).dot(b.direction) < 0.0:
		# Long, almost parallel extensions make a rounded corner fold over.
		var limit := start.distance_to(finish) * 0.85
		control += (intersection - control).limit_length(limit)
	return PackedVector2Array([start, control, finish])


static func at_mouth(arm: Dictionary, sample: Vector2) -> Vector4:
	var point: Vector2 = arm.point + arm.across * sample.x
	return Vector4(point.x, point.y, sample.x, float(arm.rise) * sample.y)


static func curve_vertex(curve: PackedVector2Array, t: float, across: float, rise: float) -> Vector4:
	var point := curve[0].lerp(curve[1], t).lerp(curve[1].lerp(curve[2], t), t)
	return Vector4(point.x, point.y, across, rise)


static func triangle(mesh: SurfaceTool, a: Vector4, b: Vector4, c: Vector4, height_at: Callable, offset: Vector2, lift: float, shoulder: float, anchor: Vector2, inv_reach_squared: float) -> void:
	var area := Vector2(b.x - a.x, b.y - a.y).cross(Vector2(c.x - a.x, c.y - a.y))
	if absf(area) < 0.00001:
		return
	for vertex: Vector4 in [a, b, c] if area > 0.0 else [a, c, b]:
		var point := Vector2(vertex.x, vertex.y)
		var wear := smoothstep(.16, .94, point.distance_squared_to(anchor) * inv_reach_squared)
		Paths.vertex(mesh, point, height_at.call(point.x, point.y) + lift + vertex.w, offset, vertex.z, shoulder, wear)
