extends Node3D

const PeriodPath=preload("res://scripts/detail_period_path_materials.gd")
const Junction=preload("res://scripts/detail_road_junction.gd")
const HALF_WIDTHS := [0.0, 0.60, 0.70, 0.81, 1.22]
const DIRECTIONS:=[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]
var host: Node
var center:=Vector2i.ZERO
var clock:=0.0
var last_change: float=-1
var last_full:=0.0
var last_age:=-1

func find_nav() -> Variant:
	if host.detail_root==null:return null
	if not host.detail_inspection and center==host.player:
		if host.city_created and not host.settler_mode:return host.city_nav
		return host.local_nav
	for city in host.game.get("cities",[]):
		if int(city.c)==center.x and int(city.r)==center.y:
			var runtime: Dictionary=host.city_runtimes.get(str(int(city.id)),{})
			return runtime.get("nav")
	return null

func _process(delta: float) -> void:
	clock+=delta;last_full+=delta
	if clock<2.0:return
	clock=0
	var nav: Variant=find_nav()
	if nav==null:return
	var changed:=float(nav.trail_world.get("trailChanges",0))
	var age:=local_age()
	if changed==last_change and age==last_age and last_full<10:return
	last_change=changed;last_full=0;last_age=age;rebuild(nav,age)

static func level(value: float) -> int:
	return 4 if value>=64 else 3 if value>=30 else 2 if value>=13 else 1 if value>=4 else 0

func local_age() -> int:
	for city in host.game.get("cities",[]):
		if int(city.c)==center.x and int(city.r)==center.y:
			return clampi(int(host.game.ages[int(city.team)]),0,6)
	return 0

func rebuild(nav: RefCounted, age := 0) -> void:
	for child in get_children():
		child.queue_free()
	var offset := Vector2(center) * Vector2(225, 195)
	var height_at: Callable = host.detail_root.display_height
	var variant := PeriodPath.variant_at(center)
	var spots := []
	for key in nav.heat:
		var index := int(key)
		if index < 0 or index >= nav.mask.size() or nav.mask[index] == 0:
			continue
		var strength: float = nav.road_strength(index)
		var rank := level(strength)
		if rank > 0:
			spots.append({"index": index, "strength": strength, "rank": rank, "pos": nav.point(index)})
	spots.sort_custom(func(a, b): return a.strength > b.strength)
	if spots.size() > 4096:
		spots.resize(4096)
	var by_index := {}
	var links := {}
	var segments := []
	for spot in spots:
		by_index[spot.index] = spot
	for spot in spots:
		var pos: Dictionary = spot.pos
		var start := Vector2(pos.x, pos.z)
		for direction: Vector2i in DIRECTIONS:
			var other: int = nav.index(pos.x + direction.x, pos.z + direction.y)
			if not by_index.has(other):
				continue
			var target: Dictionary = by_index[other]
			var rank := mini(spot.rank, target.rank)
			if not nav.clear_line(pos, target.pos):
				continue
			if direction.x != 0 and direction.y != 0 and has_bend(nav, by_index, pos, target.pos, direction, rank):
				continue
			var finish := Vector2(target.pos.x, target.pos.z)
			var across := Vector2(-direction.y, direction.x).normalized() * float(HALF_WIDTHS[rank])
			var segment := {
				"a": start, "b": finish, "from": spot.index, "to": other, "width": across.length(),
				"across": across, "rise": 0.0, "shoulder": 0.45 if rank == 1 else 1.0,
				"rank": rank, "distance": 0.0,
			}
			segments.append(segment)
			add_link(links, spot.index, direction, segment)
			add_link(links, other, -direction, segment)

	var surfaces := {}
	var covered := {}
	for index: int in links:
		if links[index].size() < 3:
			continue
		var spot: Dictionary = by_index[index]
		var anchor := Vector2(spot.pos.x, spot.pos.z)
		var branches := []
		for direction: Vector2i in links[index]:
			branches.append(branch_at(links, index, direction))
		var mouths := Junction.join(anchor, branches)
		if mouths.is_empty():
			continue
		covered[index] = true
		var rank := 1
		for mouth: Dictionary in mouths:
			rank = maxi(rank, mouth.segment.rank)
			for segment: Dictionary in mouth.covered:
				covered[segment.to if mouth.forward else segment.from] = true
		Junction.fill(surface_for(surfaces, rank), anchor, mouths, height_at, offset, 0.02)
	for spot in spots:
		if covered.has(spot.index):
			continue
		var point := Vector2(spot.pos.x, spot.pos.z)
		var radius: float = HALF_WIDTHS[spot.rank] * 0.84
		var height: float = height_at.call(point.x, point.y)
		var flat := true
		for d in [Vector2(radius, 0), Vector2(-radius, 0), Vector2(0, radius), Vector2(0, -radius)]:
			if absf(height_at.call(point.x + d.x, point.y + d.y) - height) > 0.045:
				flat = false
				break
		if flat:
			draw_disc(surface_for(surfaces, spot.rank), point, radius, height + 0.018, offset)
	for segment: Dictionary in segments:
		if not segment.get("hidden", false):
			PeriodPath.ribbon(surface_for(surfaces, segment.rank), segment.a, segment.b, segment.across, height_at, offset, 0.02, segment.shoulder)
	for rank in surfaces:
		var node := MeshInstance3D.new()
		node.mesh = surfaces[rank].commit()
		node.material_override = PeriodPath.finish(age, int(rank), variant)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func has_bend(nav: RefCounted, spots: Dictionary, start: Dictionary, finish: Dictionary, direction: Vector2i, rank: int) -> bool:
	for waypoint in [Vector2i(start.x + direction.x, start.z), Vector2i(start.x, start.z + direction.y)]:
		var middle: Dictionary = spots.get(nav.index(waypoint.x, waypoint.y), {})
		if not middle.is_empty() and middle.rank >= rank and nav.clear_line(start, middle.pos) and nav.clear_line(middle.pos, finish):
			return true
	return false


func add_link(links: Dictionary, index: int, direction: Vector2i, segment: Dictionary) -> void:
	if not links.has(index):
		links[index] = {}
	links[index][direction] = segment


func branch_at(links: Dictionary, index: int, direction: Vector2i) -> Dictionary:
	var segments := []
	var at := index
	var forward: bool = links[index][direction].from == index
	for step in 5:
		var segment: Dictionary = links[at].get(direction, {})
		if segment.is_empty():
			break
		segments.append(segment)
		at = segment.to if forward else segment.from
		if links[at].size() != 2:
			break
	return {"segments": segments, "direction": Vector2(direction).normalized(), "forward": forward}


func surface_for(surfaces: Dictionary, rank: int) -> SurfaceTool:
	if not surfaces.has(rank):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[rank] = surface
	return surfaces[rank]


func draw_disc(surface: SurfaceTool, point: Vector2, radius: float, height: float, offset: Vector2) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		PeriodPath.vertex(surface, point, height, offset, 0.0, 0.0)
		PeriodPath.vertex(surface, point + Vector2(cos(a), sin(a)) * radius, height, offset, 1.0, 0.0)
		PeriodPath.vertex(surface, point + Vector2(cos(b), sin(b)) * radius, height, offset, 1.0, 0.0)
