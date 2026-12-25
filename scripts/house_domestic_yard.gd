extends RefCounted

const Surface = preload("res://scripts/yard_surface.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Fence = preload("res://scripts/house_fence.gd")
const EarthSurface = preload("res://scripts/house_domestic_soil.gdshader")
const EarthTexture = preload("res://assets/bronze_home/earth.webp")
static var soils: Dictionary = {}

static func soil_material(worn: bool) -> ShaderMaterial:
	if not soils.has(worn):
		var finish := ShaderMaterial.new()
		finish.shader = EarthSurface
		preload("res://scripts/ground_layers.gd").bind(finish)
		finish.set_shader_parameter("earth", EarthTexture)
		finish.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		finish.set_shader_parameter("gravel", preload("res://assets/domestic/trampled.png"))
		finish.set_shader_parameter("soil", Color("9c7b55" if worn else "8b6e4b"))
		finish.render_priority = 1 if worn else 0
		soils[worn] = finish
	return soils[worn]

# The earth of a tilled field: the same ground as around it, darker and moister. Its bed, its
# bank and its furrows lie over each other in this order.
static func tilled_soil(layer:=0)->ShaderMaterial:
	var key:="tilled%d"%layer
	if not soils.has(key):
		var finish:=soil_material(false).duplicate() as ShaderMaterial
		finish.set_shader_parameter("soil",Color("94683f"))
		finish.set_shader_parameter("earth_tone",.36)
		finish.render_priority=[-1,0,1][layer]
		soils[key]=finish
	return soils[key]

# Separate palette for a work yard. Cache these two materials across all
# trades so the packed surface, path and winter response stay in sync.
static func work_soil(worn:bool)->ShaderMaterial:
	var key:="path" if worn else "work"
	if not soils.has(key):
		var finish:=soil_material(worn).duplicate() as ShaderMaterial
		finish.set_shader_parameter("soil",Color("a0815c" if worn else "846443"))
		soils[key]=finish
	return soils[key]

# A worn path follows the editable entrance to a gap or gate in the yard.
static func paths(design: Dictionary) -> Array:
	var result := []
	if not design.get("yard") is Array or design.get("upperLevel", false):
		return result
	var yard := PackedVector2Array()
	for vertex in design.yard:
		yard.append(Plan.point(vertex))
	if yard.size() < 3:
		return result
	# Use the plot diagonal. A fixed ray could stop inside a deep courtyard.
	var bounds:=Rect2(yard[0],Vector2.ZERO)
	for pt in yard:bounds=bounds.expand(pt)
	var reach:=bounds.size.length()+1.
	var geometry := Plan.plan_geometry(design)
	var edges := Plan.edges(yard)
	var fences := Fence.layout(design)
	for opening in design.get("openings", []):
		if opening.type != "door" or opening.group != "outer":
			continue
		if opening.get("gallery",false):continue
		var door := Plan.point(opening.point)
		var hit := Plan.nearest_wall(door, geometry.walls)
		if hit.is_empty() or hit.edge.group != "outer":
			continue
		var direction: Vector2 = (hit.edge.b - hit.edge.a).normalized().orthogonal()
		for floor_polygon in geometry.floors:
			if Plan.inside(door + direction * 2.0, floor_polygon):
				direction = -direction
				break
		var border := door
		var shortest := INF
		for edge in edges:
			var meet = Geometry2D.segment_intersects_segment(door, door + direction * reach, edge.a, edge.b)
			if meet is Vector2 and door.distance_to(meet) < shortest:
				shortest = door.distance_to(meet)
				border = meet
		if design.get("lotGate") is Dictionary and door.distance_to(Plan.point(design.lotGate))<shortest+2.0:
			border=Plan.point(design.lotGate)
			shortest=door.distance_to(border)
		if shortest < 12.0 or not is_finite(shortest):
			continue
		var exit_point := yard_exit(door, direction, border, fences)
		var distance := door.distance_to(exit_point)
		if distance <= 12.0:
			continue
		var crosses_house := false
		for i in range(1, ceili(distance/16.0)):
			var sample := door.lerp(exit_point, float(i)/ceili(distance/16.0))
			for floor_polygon in geometry.floors:
				if Plan.inside(sample, floor_polygon):
					crosses_house=true
					break
			if crosses_house:
				break
		if not crosses_house:
			result.append({"start":door,"end":exit_point,"reaches_edge":exit_point.distance_to(border)<=20.0})
	return result

static func add_path(model: Node3D, design: Dictionary, routes:Array) -> void:
	for route: Dictionary in routes:
		var path := add_worn_strip(model, model.local(route.start), model.local(route.end))
		if design.has("historicalPlanV1"):path.material_override=work_soil(true)
		if design.has("yardSurface"):path.material_override=Surface.paving(model.material_for(design.yardSurface))
		if design.has("luxuryInlay"):
			var a:Vector3=model.local(route.start)
			var b:Vector3=model.local(route.end)
			var side:=Vector3(b.z-a.z,0.,a.x-b.x).normalized()*.32
			for i in range(1,ceili(a.distance_to(b)*2.)):
				var p:=a.lerp(b,float(i)/(ceilf(a.distance_to(b)*2.)))+Vector3.UP*.035
				for sign_value:float in [-1.,1.]:
					model.fixture_box(model,Vector3(.11,.035,.11),p+side*sign_value,"bronze" if design.luxuryInlay=="bronze" else "minoanBlue")
		if route.reaches_edge:
			path.set_meta("street_exit",model.local(route.end))

static func yard_exit(door: Vector2, outward: Vector2, border: Vector2, fences: Array) -> Vector2:
	# Prefer a nearby actual opening on the side the door faces. Check both
	# ends because editor-drawn walls may run in either direction.
	var best_distance := INF
	var chosen := border
	for i in fences.size():
		var first: Dictionary = fences[i]
		var a := Plan.point(first.a)
		var b := Plan.point(first.b)
		var parallel := (b - a).normalized()
		var candidates: Array[Vector2] = []
		if first.kind == "gateLine":
			candidates.append((a + b) * 0.5)
		elif absf(parallel.dot(outward)) < 0.35:
			for j in range(i + 1, fences.size()):
				var second: Dictionary = fences[j]
				var c := Plan.point(second.a)
				var d := Plan.point(second.b)
				if second.kind == "gateLine" or absf(parallel.dot((d - c).normalized())) < 0.95:
					continue
				var ends := [a, b, c, d]
				ends.sort_custom(func(left: Vector2, right: Vector2): return parallel.dot(left) < parallel.dot(right))
				var gap: Vector2 = ends[2] - ends[1]
				if gap.length() < 48.0 or gap.length() > 185.0 or absf(gap.cross(parallel)) > 8.0:
					continue
				var mid: Vector2 = (ends[1] + ends[2]) * 0.5
				if Plan.closest(mid, a, b).distance_to(mid) > 20.0 and Plan.closest(mid, c, d).distance_to(mid) > 20.0:
					candidates.append(mid)
		for target in candidates:
			if (target - door).normalized().dot(outward) < 0.48:
				continue
			var distance := target.distance_to(border)
			if distance < best_distance:
				chosen = target + outward * 7.0
				best_distance = distance
	# When a player closes the gap with a wall, wear stops at its base.
	var stop := chosen
	var nearest := door.distance_to(chosen)
	for fence in fences:
		if fence.kind == "gateLine":
			continue
		var meet = Geometry2D.segment_intersects_segment(door, chosen, Plan.point(fence.a), Plan.point(fence.b))
		if meet is Vector2 and door.distance_to(meet) < nearest:
			nearest = door.distance_to(meet)
			stop = meet
	return stop

static func add_worn_strip(model: Node3D, start: Vector3, end: Vector3) -> MeshInstance3D:
	var delta := end - start
	var side := Vector3(-delta.z, 0, delta.x).normalized()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(5, ceili(delta.length() * 6.0))
	var lateral := [-1.0, -0.62, 0.0, 0.62, 1.0]
	for row in range(steps + 1):
		var t := float(row) / steps
		var center := start.lerp(end, t) + side * (minf(0.13, delta.length() * .04) * sin(t * PI * 2.0))
		for col in lateral.size():
			var offset: float = lateral[col]
			var jitter := sin(row * 2.9 + col * 6.57) * sin(PI * t)
			var at := center + side * offset * (0.56 + 0.09 * t + 0.065 * jitter)
			at.y = 0.012
			var color := Color("c5a47c").lerp(Color("ae8f6b"), 0.30 + jitter * 0.15)
			color.a = (1.0 - pow(absf(offset), 2.4)) * 0.85 * smoothstep(0., minf(.48, delta.length() * .35), (1. - t) * delta.length())
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(at.x, at.z) * 0.78)
			surface.set_color(color)
			surface.add_vertex(at)
			if row > 0 and col > 0:
				var k := row * lateral.size() + col
				for index in [k - 6, k - 5, k, k - 6, k, k - 1]:
					surface.add_index(index)
	var path := MeshInstance3D.new()
	path.name = "WornEntrancePath"
	path.mesh = surface.commit()
	path.material_override = soil_material(true)
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(path)
	return path
