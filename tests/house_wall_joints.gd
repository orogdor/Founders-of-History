extends SceneTree

const House = preload("res://scripts/house_plan_model.gd")
const Joints = preload("res://scripts/house_wall_joints.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")


func _initialize() -> void:
	var room := {"type": "rect", "a": {"x": 335, "y": 199}, "b": {"x": 627, "y": 491}}
	var plan := {"id": "house", "rooms": [room], "wallStyle": "stone", "roofMat": "reed"}
	var model := House.new()
	model.rebuild(plan)
	var footprint := Plan.room_polygon(room)
	var centre := model.local((footprint[0] + footprint[2]) / 2.0)
	for i in footprint.size():
		var edge := model.local(footprint[i], 0.46)
		var direction := (edge - Vector3(centre.x, edge.y, centre.z)).normalized()
		var shift := Vector3(signf(direction.x), 0, signf(direction.z)) * 0.095
		var inset := Vector3(-signf(direction.x), 0, signf(direction.z)) * 0.012
		for side in [-1.0, 1.0]:
			var bias: Vector3 = inset * side
			var expected := edge + shift + bias - direction * (0.012 * sqrt(2.0))
			var hit := first_wall_hit(model, edge + direction + bias, edge - direction + bias)
			assert(hit.distance_to(expected) < 0.001, "A rectangular corner has a recessed wall seam")
	model.free()

	var a := {"group": "outer", "a": Vector2.ZERO, "b": Vector2(131, 0), "finish": "stone"}
	var b := {"group": "outer", "a": Vector2.ZERO, "b": Vector2(0, 168), "finish": "wood"}
	Joints.join_walls([a, b], func(edge): return 0.22 if edge.finish == "stone" else 0.10)
	assert(a.miter.is_equal_approx(Vector2(0.05, 0)))
	assert(b.miter.is_equal_approx(Vector2(-0.11, 0)))
	a.erase("miter")
	b.erase("miter")
	b.opening = {"type": "door"}
	Joints.join_walls([a, b], func(_edge): return 0.22)
	assert(not a.has("miter") and not b.has("miter"), "A doorway must keep its original reveal")
	b.erase("opening")
	b.curved = true
	Joints.join_walls([a, b], func(_edge): return 0.22)
	assert(not a.has("miter") and not b.has("miter"), "Round walls must keep their original profile")
	House.clear_cache()
	print("HOUSE_WALL_JOINTS_OK")
	quit()


func first_wall_hit(model: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var best := Vector3.INF
	var distance := INF
	for wall in model.get_children():
		if wall.get_meta("period_static", "") != "wall":
			continue
		var faces: PackedVector3Array = wall.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, wall.transform * faces[i], wall.transform * faces[i + 1], wall.transform * faces[i + 2])
			if hit is Vector3 and from.distance_squared_to(hit) < distance:
				distance = from.distance_squared_to(hit)
				best = hit
	return best
