extends RefCounted

const Plan = preload("res://scripts/house_plan_geometry.gd")
const RIGHT_ANGLE_TOLERANCE := 0.0005


static func point_key(point: Vector2) -> Vector2i:
	return Vector2i((point * 100.0).round())


static func right_angles(edges: Array) -> Dictionary:
	var endpoints := {}
	for edge: Dictionary in edges:
		if edge.group != "outer" or edge.a.distance_squared_to(edge.b) < 0.01:
			continue
		var axis: Vector2 = (edge.b - edge.a).normalized()
		for is_start in [true, false]:
			var key := point_key(edge.a if is_start else edge.b)
			if not endpoints.has(key):
				endpoints[key] = []
			endpoints[key].append({"edge": edge, "axis": axis if is_start else -axis, "start": is_start})
	var corners := {}
	for point in endpoints:
		var arms: Array = endpoints[point]
		if arms.size() == 2 and not arms[0].edge.get("curved", false) and not arms[1].edge.get("curved", false) and absf(arms[0].axis.dot(arms[1].axis)) < RIGHT_ANGLE_TOLERANCE:
			corners[point] = arms
	return corners


static func join_walls(spans: Array, width_for: Callable) -> void:
	for arms in right_angles(spans).values():
		var a: Dictionary = arms[0]
		var b: Dictionary = arms[1]
		if a.edge.has("opening") or b.edge.has("opening"):
			continue
		var half_a: float = width_for.call(a.edge) * 0.5
		var half_b: float = width_for.call(b.edge) * 0.5
		if half_a > b.edge.a.distance_to(b.edge.b) / Plan.PX_PER_M * 0.45 or half_b > a.edge.a.distance_to(a.edge.b) / Plan.PX_PER_M * 0.45:
			continue
		set_wall_end(a, b.axis, half_b)
		set_wall_end(b, a.axis, half_a)


static func set_wall_end(arm: Dictionary, neighbor: Vector2, neighbor_half_width: float) -> void:
	var inward: Vector2 = arm.axis
	var miter: Vector2 = arm.edge.get("miter", Vector2.ZERO)
	var shift := inward.cross(neighbor) * neighbor_half_width
	if arm.start:
		miter.x = shift
	else:
		miter.y = shift
	arm.edge.miter = miter


static func miter_box(box: BoxMesh, cut: Vector2) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, miter_arrays(box, cut))
	return mesh


static func miter_arrays(box: BoxMesh, cut: Vector2) -> Array:
	var arrays := box.get_mesh_arrays()
	if cut.is_zero_approx():return arrays
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var half_depth := box.size.z * 0.5
	for i in points.size():
		var point := points[i]
		var cut_depth := lerpf(cut.x, cut.y, point.x / box.size.x + 0.5) / half_depth
		points[i].x += point.z * cut_depth
		if absf(normals[i].x) > 0.99:
			var normal := Vector3(1.0, 0.0, -cut_depth).normalized() * signf(normals[i].x)
			normals[i] = normal
			var tangent := Vector3(cut_depth * tangents[i * 4 + 2], tangents[i * 4 + 1], tangents[i * 4 + 2]).normalized()
			tangents[i * 4] = tangent.x
			tangents[i * 4 + 1] = tangent.y
			tangents[i * 4 + 2] = tangent.z
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	return arrays


static func band_ends(a: Vector2, b: Vector2, corners: Dictionary) -> Vector2:
	var axis := (b - a).normalized()
	return Vector2(band_end(a, axis, corners), band_end(b, -axis, corners))


static func band_end(point: Vector2, inward: Vector2, corners: Dictionary) -> float:
	for arm in corners.get(point_key(point), []):
		if absf(inward.dot(arm.axis)) < RIGHT_ANGLE_TOLERANCE:
			return inward.cross(arm.axis)
	return 0.0


static func offset_band(a: Vector3, b: Vector3, offset: Vector3, ends: Vector2) -> Array[Vector3]:
	var axis := (b - a).normalized()
	var across := axis.cross(Vector3.UP)
	var shift := offset.dot(across)
	return [a + offset + axis * ends.x * shift, b + offset + axis * ends.y * shift]


static func safe_band_ends(a: Vector3, b: Vector3, offset: Vector3, depth: float, ends: Vector2) -> Vector2:
	var axis := (b - a).normalized()
	var shift := offset.dot(axis.cross(Vector3.UP))
	var end_delta := ends.y - ends.x
	var shortest := a.distance_to(b) + shift * end_delta - absf(end_delta) * depth * 0.5
	return ends if shortest > 0.006 else Vector2.ZERO
