extends SceneTree

const Junction = preload("res://scripts/detail_road_junction.gd")
const Paths = preload("res://scripts/detail_period_path_materials.gd")
const Roads = preload("res://scripts/detail_roads.gd")


func _initialize() -> void:
	var road:=[{"a":Vector2(-112.5,5),"b":Vector2.ZERO,"group":Vector3i(2,3,1)},
		{"a":Vector2.ZERO,"b":Vector2(12.,2.),"group":Vector3i(2,3,1)},
		{"a":Vector2.ZERO,"b":Vector2(7.,97.5),"group":Vector3i(2,3,1)},
		{"a":Vector2(-10.,10.),"b":Vector2(-7.,9.),"group":Vector3i(6,4,0)}]
	Roads.mark_open_ends(road)
	assert(not road[0].fade_start and not road[0].fade_end)
	assert(not road[1].fade_start and road[1].fade_end)
	assert(not road[2].fade_start and not road[2].fade_end)
	assert(not road[3].fade_start and not road[3].fade_end)
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	Paths.ribbon(strip,Vector2.ZERO,Vector2(18,0),Vector2.DOWN,func(x,z):return .1*x-.05*z,Vector2.ZERO,.045,1.,.04,true,true)
	var profile:=strip.commit_to_arrays()
	var solid:=0
	for i in profile[Mesh.ARRAY_VERTEX].size():
		var x:float=profile[Mesh.ARRAY_VERTEX][i].x
		if profile[Mesh.ARRAY_COLOR][i].r<.99:assert(x<.01 or x>17.99)
		else:solid+=1
	assert(solid>0)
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
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		assert(colors.size() == points.size())
		var middle_count := 0
		assert(points.size() == tex.size() and points.size() > 90)
		for i in range(0, points.size(), 3):
			assert((points[i + 1] - points[i]).cross(points[i + 2] - points[i]).y < 0.0)
			if absf(points[i].x) + absf(points[i].z) < 0.0001:
				assert(tex[i].x == 0.0 and is_equal_approx(points[i].y, 0.045))
		for i in points.size():
			var planar := Vector2(points[i].x, points[i].z)
			if planar.length_squared() < .0001:
				middle_count += 1
				assert(colors[i].a == 0.0) # no artificial grass/rut spokes at centre
			for mouth: Dictionary in mouths:
				if planar.is_equal_approx(mouth.point + mouth.across):
					assert(colors[i].a >= .99) # full directionality where ribbons meet
		assert(middle_count >= degree)
		for mouth: Dictionary in mouths:
			var edge: Vector2 = mouth.point + mouth.across
			assert(points.has(Vector3(edge.x, edge.x * 0.01 + edge.y * 0.02 + 0.045, edge.y)))

	var short := branch(Vector2.UP, 1.4, 1)
	var east := branch(Vector2.RIGHT, 1.4, 5)
	var west := branch(Vector2.LEFT, 1.4, 5)
	assert(Junction.join(Vector2.ZERO, [east, west]).is_empty())
	assert(Junction.join(Vector2.ZERO, [east, short, west]).is_empty())
	assert(not east.segments[0].has("hidden") and east.segments[0].a == Vector2.ZERO)
	# Stone Age feet, regional carts, lightly walked streets and paving read differently.
	assert(Paths.traffic_wear(0, 4, false, "soil").y == 0.)
	assert(Paths.traffic_wear(1, 2, true, "soil").y == 0.)
	assert(Paths.traffic_wear(1, 1, false, "soil").y == 0.)
	assert(Paths.traffic_wear(0, 1, true, "soil").x < Paths.traffic_wear(0, 2, true, "soil").x)
	assert(Paths.traffic_wear(1, 3, false, "period_aegeanGravel").y > .5)
	assert(Paths.traffic_wear(6, 4, false, "period_asphalt") == Vector2.ZERO)
	# A live rooted tree may be next to a road built after map generation.
	# Preserve its coordinates and fit the road ribbon around its trunk.
	var corridor: Array=[Vector2(-12,0),Vector2(12,0)]
	var resources: Array=[
		{"id":1,"kind":"tree","x":11.,"z":0.,"amount":40.},
		{"id":2,"kind":"tree","x":-6.,"z":0.,"amount":0.,"removed":true},
		{"id":3,"kind":"tree","x":16.,"z":14.,"amount":40.},
	]
	var unchanged:=resources.duplicate(true)
	var trunks:=Roads.trunk_obstacles(resources,corridor,Vector2.ZERO)
	assert(trunks.size()==1)
	var path:=Roads.local_road(corridor,Vector2.ZERO,trunks,3)
	assert(path.front()==Vector2(-54,0) and path.back()==Vector2(54,0))
	for i in range(1,path.size()):
		assert(Roads.clear_segment(path[i-1],path[i],trunks,.95),"Road ribbon cuts through the tree")
	assert(resources==unchanged)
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
