extends SceneTree

const Junction = preload("res://scripts/detail_road_junction.gd")


func _initialize() -> void:
	for degree in [3, 4]:
		var branches := []
		for i in degree:
			var direction := [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN][i] as Vector2
			var width := 1.45 if direction.x != 0.0 else 0.80
			branches.append(branch(direction, width, 5))
		var mouths := Junction.join(Vector2.ZERO, branches)
		assert(mouths.size() == degree)
		for mouth: Dictionary in mouths:
			assert(not mouth.covered.is_empty() and mouth.covered[0].hidden)
			assert(mouth.segment.a == mouth.point)
			assert(mouth.segment.b.distance_to(mouth.point) > 0.0)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		Junction.fill(surface, Vector2.ZERO, mouths, func(x, z): return x * 0.01 + z * 0.02, Vector2.ZERO, 0.045)
		var arrays := surface.commit().surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tex: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert(points.size() == tex.size() and points.size() > 90)
		for i in range(0, points.size(), 3):
			assert((points[i + 1] - points[i]).cross(points[i + 2] - points[i]).y < 0.0)
			if absf(points[i].x) + absf(points[i].z) < 0.0001:
				assert(tex[i].x == 0.0 and is_equal_approx(points[i].y, 0.045))
		for mouth: Dictionary in mouths:
			var edge: Vector2 = mouth.point + mouth.across
			assert(points.has(Vector3(edge.x, edge.x * 0.01 + edge.y * 0.02 + 0.045, edge.y)))

	var short := branch(Vector2.UP, 1.4, 1)
	var east := branch(Vector2.RIGHT, 1.4, 5)
	var west := branch(Vector2.LEFT, 1.4, 5)
	assert(Junction.join(Vector2.ZERO, [east, west]).is_empty())
	assert(Junction.join(Vector2.ZERO, [east, short, west]).is_empty())
	assert(not east.segments[0].has("hidden") and east.segments[0].a == Vector2.ZERO)
	print("DETAIL_ROAD_JUNCTION_OK")
	quit()


func branch(direction: Vector2, width: float, steps: int) -> Dictionary:
	var segments := []
	for i in steps:
		segments.append({
			"a": direction * i, "b": direction * (i + 1), "distance": float(i),
			"width": width, "rise": 0.06, "shoulder": 1.0,
		})
	return {"direction": direction, "segments": segments, "forward": true}
