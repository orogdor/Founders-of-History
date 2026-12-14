extends SceneTree

const Navigation = preload("res://scripts/local_navigation.gd")
const Detail = preload("res://scripts/detail_terrain.gd")
const River = preload("res://scripts/river_navigation.gd")
const Grid = preload("res://scripts/campaign_grid.gd")

func _initialize() -> void:
	# A fractional point may lie inside the wall even if its nearest grid
	# centre is open. Keep the centre traversable, including covered alleys.
	var street:=Navigation.new(-12,-12,24,24,func(_x,_z):return true)
	var design:={"id":"house@1","streetLineV1":true,"modelOrigin":{"x":0,"y":0},
		"rooms":[{"type":"rect","a":{"x":0,"y":0},"b":{"x":300,"y":300}}]}
	var fit:Dictionary=preload("res://data/building_fits.json").data[design.id]
	var facade:={"type":"house","x":.36-float(fit.offset[0]),"z":-1.-float(fit.offset[2]),"houseDesignV354":design}
	street.rebuild([facade],[])
	var against:=Vector2(.44,0.)
	if not street.is_open(against.x,against.y) or street.standing_space(against):
		fail("A person stepping aside cannot enter a room between navigation cells")
		return
	var spacing:=preload("res://scripts/person_spacing.gd").new()
	spacing.reserve(Vector2.ZERO)
	if not street.standing_space(spacing.claim(Vector2.ZERO,"lumber",against,street)):
		fail("Crowded doorstep offsets must remain outside the room")
		return
	street.rebuild([],[])
	if not street.standing_space(against):
		fail("Removing the house must clear the old standing constraints")
		return
	var gap := Navigation.new(0, 0, 6, 6, func(x, z):return x != 1 or z == 2)
	var path: Variant = gap.route({"x":0, "z":0}, {"x":2, "z":0}, false)
	if path == null or not is_equal_approx(cost(path, gap, false), 6.0):
		fail("The shortest route must go through the gap without diagonally cutting blocked corners")
		return
	var walking:Variant=gap.walk_route({"x":0,"z":0},{"x":2,"z":0})
	if walking==null or not is_equal_approx(cost(walking,gap,false),6.):
		fail("Residents must take the same passable gap")
		return
	var blocked := Navigation.new(0, 0, 6, 6, func(x, _z):return x != 1)
	# First query after terrain/wall changes has not built component labels.
	if blocked.route({"x":0, "z":0}, {"x":2, "z":0}, false) != null:
		fail("Disconnected components produced a route")
		return
	if blocked.access_components.size() != blocked.mask.size():
		fail("Cold disconnected query must reject by component before A*")
		return
	var road := Navigation.new(0, 0, 13, 3, func(_x, _z):return true)
	for x in range(1, 12):
		road.heat[str(road.index(x, 1))] = 80.0
	var from := {"x":0, "z":0}
	var to := {"x":12, "z":0}
	var direct: Array = road.route(from, to, false)
	var faster: Array = road.route(from, to, true)
	var ideal := (10.0 + Navigation.DIAGONAL_COST) / Navigation.MAX_ROAD_BOOST + Navigation.DIAGONAL_COST
	var commuter:Variant=road.walk_route(from,to)
	if commuter==null or not is_equal_approx(cost(commuter,road,true),ideal):
		fail("A commuting resident should take the faster street")
		return
	if not is_equal_approx(cost(direct, road, false), 12.0) or not is_equal_approx(cost(faster, road, true), ideal):
		fail("The route must use the faster road only when road weighting is requested")
		return
	# Old road traces and untouched ground should recover ordinary walking costs.
	for x in range(1, 12):
		var key := str(road.index(x, 1))
		road.heat[key] = 4.1
		road.heat_last[key] = 100.0
	road.trail_time = 150.0
	if not is_equal_approx(cost(road.route(from, to), road, true), 12.0):
		fail("Expired trails must not keep their movement discount")
		return
	var clone := road.clone_for_agent()
	clone.paint(0.0, 0.0, 0.0, 0.0, false)
	if not road.is_open(0, 0) or clone.is_open(0, 0) or clone.heat != road.heat:
		fail("Agent clones must retain independent walkability and shared road data")
		return
	if not walkability_matches_queries():
		fail("Cached walkability diverged from terrain or river point queries")
		return
	var builder := Navigation.new(-10, -10, 21, 21, func(_x, _z):return true)
	var house := {"type":"house", "x":0, "z":0, "ready":false}
	builder.rebuild([house],[])
	var revision := builder.revision
	house.ready=true
	builder.rebuild([house],[])
	if builder.revision!=revision or builder.is_open(0,0):
		fail("Completing the same footprint must preserve the navigation revision")
		return
	builder.rebuild([],[])
	if builder.revision!=revision+1 or not builder.is_open(0,0):
		fail("Removing a footprint must invalidate old routes")
		return
	if not campaign_crossing_refreshes_routes():
		fail("World paths must follow crossing changes and return an independent route")
		return
	print("NAVIGATION_ROUTES_OK")
	quit()

func campaign_crossing_refreshes_routes() -> bool:
	var host: Node3D=load("res://scripts/main.gd").new()
	host.add_child(host.fantasy_sites)
	host.add_child(host.mythic_world)
	var previous_size:=Vector2i(Grid.COLS,Grid.ROWS)
	Grid.set_size(Vector2i(5,3))
	host.game={"seed":17,"crossingRevision":0}
	for r in Grid.ROWS:
		for c in Grid.COLS:
			host.grid.append({"land":true,"mountain":false,"river":c==2,"bridge":false})
	var start:={"c":1,"r":1}
	var end:={"c":3,"r":1}
	var disconnected: bool=host.merchant_land_path(start,end,0)==null
	host.grid[Grid.COLS+2].bridge=true
	host.game.crossingRevision=1
	var route: Variant=host.merchant_land_path(start,end,0)
	var crosses: bool=route==[{"c":2,"r":1},end]
	if crosses:route[0].r=0
	var independent: bool=host.merchant_land_path(start,end,0)==[{"c":2,"r":1},end]
	host.grid[Grid.COLS+2].bridge=false
	host.game.crossingRevision=2
	var closed: bool=host.merchant_land_path(start,end,0)==null
	Grid.set_size(previous_size)
	host.free()
	return disconnected and crosses and independent and closed

func walkability_matches_queries() -> bool:
	var heights: Array = []
	for z in 9:
		for x in 9:
			heights.append(sin(x * 1.41) + cos(z * 0.92) - 0.2)
	var visual := PackedVector4Array()
	for z in 17:
		for x in 17:
			visual.append(Vector4(0.0, 0.0, sin(x * 1.11) + cos(z * 0.71), 0.0))
	var river := River.new()
	river.setup([[Vector2(-12.0, -89.0), Vector2(17.0, 87.0), 2.0, 6.0]], false)
	var started := Time.get_ticks_usec()
	var reference := Navigation.new(-132, -117, 265, 235, func(x, z):return Detail.visual_sample(visual, x, z).z > 0.05 and river.passable(x, z))
	var original_time := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	var fast := Detail.walkable_mask(heights, visual, -132, -117, 265, 235, river)
	print("NAVIGATION_MASK_POINTS ",fast.size()," direct_us=",original_time," cached_columns_us=",Time.get_ticks_usec()-started)
	return fast == reference.mask

func cost(path: Array, nav: LocalNavigation, roads: bool) -> float:
	var result := 0.0
	for i in range(1, path.size()):
		var step := Vector2(path[i].x - path[i-1].x, path[i].z - path[i-1].z).length()
		result += step / nav.road_boost(nav.index(path[i].x, path[i].z)) if roads else step
	return result

func fail(message: String) -> void:
	push_error(message)
	quit(1)
