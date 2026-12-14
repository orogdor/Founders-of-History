extends Node3D

const PeriodPath=preload("res://scripts/detail_period_path_materials.gd")
const Junction=preload("res://scripts/detail_road_junction.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const SettlementGround=preload("res://scripts/settlement_ground.gd")
const Paving=preload("res://scripts/detail_street_paving.gd")
const HALF_WIDTHS := [0.0, 0.60, 0.70, 0.98, 1.43]
const DIRECTIONS:=[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]
var host: Node
var center:=Vector2i.ZERO
var clock:=0.0
var last_change: float=-1
var last_full:=0.0
var last_age:=-1
var last_frontage:=-1
var visible_trails:=PackedInt64Array()
var paved_layout:=PackedInt32Array()
var paved_surface: MeshInstance3D
var paved_age:=-1
var village_nav: LocalNavigation
var village_links: Array=[]
var village_traffic_time:=0.0
var village_traffic_cursor:=0

func city_context() -> Dictionary:
	for city:Dictionary in host.game.get("cities",[]):
		if int(city.c)==center.x and int(city.r)==center.y:return city
		for district:Dictionary in city.get("districts",{}).values():
			if int(district.c)==center.x and int(district.r)==center.y:return district
	return {}

func village_context() -> Dictionary:
	for landmark:Dictionary in host.game.get("landmarks",[]):
		if landmark.get("kind")=="village" and int(landmark.c)==center.x and int(landmark.r)==center.y:return landmark
	return {}

func find_nav() -> Variant:
	if host.detail_root==null:return null
	if not host.detail_inspection and center==host.player:
		if host.city_created and not host.settler_mode:return host.city_nav
		return host.local_nav
	var city:=city_context()
	if not city.is_empty():
		var key:=str(int(city.id))+(":"+str(center.x)+":"+str(center.y) if city.has("districtOf") else "")
		var runtime:Dictionary=host.city_runtimes.get(key,{})
		if runtime.is_empty() and host.has_method("ensure_city_runtime"):runtime=host.ensure_city_runtime(city)
		return runtime.get("nav")
	if village_nav!=null:return village_nav
	var village:=village_context()
	if village.is_empty():return null
	var view:Node=host.detail_root
	var river:RefCounted=host.river_navigation_for(center.x,center.y,view.heights)
	var mask:=Terrain.walkable_mask(view.heights,view.visual_heights,-109,-94,219,189,river)
	if host.cliff_ground!=null:host.cliff_ground.paint_navigation(mask,-109,-94,219,189,Grid.center(center.x,center.y))
	village_nav=Navigation.from_base_mask(-109,-94,219,189,mask)
	village_nav.bind_world({})
	village_nav.trail_time=float(host.elapsed)
	var buildings:=Discoveries.village_layout(village)
	village_nav.rebuild(buildings,view.resources)
	village_links=seed_village_tracks(village_nav,buildings)
	village_traffic_time=village_nav.trail_time
	return village_nav

static func seed_village_tracks(nav:LocalNavigation,buildings:Array)->Array:
	# Landmarks already contain an inhabited village. Its established footways
	# follow doors and walkable terrain; this does not add traffic to new cities.
	var links:=Streets.connections(buildings)
	for link:Dictionary in links:Streets.traveled(nav,link,18.)
	for key in nav.heat:nav.heat[key]=minf(float(nav.heat[key]),26.)
	return links

func maintain_village_tracks(now:float)->void:
	if village_nav==null:return
	village_nav.trail_time=now
	if now-village_traffic_time<7. or village_links.is_empty():return
	village_traffic_time=now
	var budget:=Streets.traffic_budget(village_links.size())
	var traffic:=.55*float(village_links.size())/maxi(1,budget)
	for i in budget:
		Streets.traveled(village_nav,village_links[village_traffic_cursor%village_links.size()],traffic)
		village_traffic_cursor+=1

func _process(delta: float) -> void:
	clock+=delta;last_full+=delta
	# Show saved streets on the first frame, including a paused inspected city.
	if clock<2.0 and last_change>=0:return
	clock=0
	var nav: Variant=find_nav()
	if nav==null:return
	maintain_village_tracks(float(host.elapsed))
	var changed:=float(nav.trail_world.get("trailChanges",0))
	var age:=local_age()
	var frontage:=int(host.detail_root.get_meta("street_frontage_revision",0))
	if changed==last_change and age==last_age and frontage==last_frontage and last_full<10:return
	var can_reuse:=last_change>=0 and last_age==age and last_frontage==frontage and last_full<10.
	last_change=changed;last_age=age;last_frontage=frontage
	rebuild(nav,age,null,can_reuse)

static func level(value: float) -> int:
	return 4 if value>=64 else 3 if value>=30 else 2 if value>=13 else 1 if value>=4 else 0

func local_age() -> int:
	var city:=city_context()
	if not city.is_empty():return clampi(int(host.game.ages[int(city.team)]),0,6)
	var village:=village_context()
	if not village.is_empty():return Discoveries.village_age(host.game,village)
	return 0

func rebuild(nav: RefCounted, age := 0, view: Node = null, can_reuse := false) -> void:
	if view==null:view=host.detail_root
	var offset := Vector2(center) * Vector2(225, 195)
	var height_at: Callable = view.display_height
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
	# Passing workers change raw heat continually, but paths and widths
	# depend on occupied cells and ranks. Do not tear down unchanged
	# meshes and rescan every plant just because heat sorting changed.
	# Above the cap, raw strength selects the visible subset; keep a full
	# rebuild there, on explicit calls and at the regular ten-second check.
	if spots.size()<=4096 and is_instance_valid(host) and view==host.detail_root:
		var layout:=PackedInt64Array([nav.get_instance_id(),nav.revision,view.get_instance_id(),center.x,center.y,
			int(host.game.get("terrainRevision",0)),int(host.game.get("crossingRevision",0))])
		for spot:Dictionary in spots:layout.append((int(spot.index)<<3)|int(spot.rank))
		if can_reuse and layout==visible_trails:return
		visible_trails=layout
	else:
		visible_trails.clear()
	last_full=0.
	for child in get_children():
		if child!=paved_surface:child.queue_free()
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
				"across": across, "rise": 0.0, "shoulder": 1.0 if rank==4 else .52 if rank==2 else .18 if rank==1 else 0.0,
				"rank": rank, "distance": 0.0,
			}
			segments.append(segment)
			add_link(links, spot.index, direction, segment)
			add_link(links, other, -direction, segment)

	var joined_paving:=age>=2
	update_paving(spots,segments,age,variant,offset,height_at,view)
	var surfaces := {}
	var covered := {}
	for index: int in links:
		if links[index].size() < 3:
			continue
		var spot: Dictionary = by_index[index]
		var anchor := Vector2(spot.pos.x, spot.pos.z)
		var branches := []
		for direction: Vector2i in links[index]:
			var branch:=branch_at(links,index,direction)
			if not joined_paving or not branch.segments.any(func(s):return s.rank==4):
				branches.append(branch)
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
		if covered.has(spot.index) or (joined_paving and int(spot.rank)==4):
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
		if not segment.get("hidden", false) and not (joined_paving and int(segment.rank)==4):
			PeriodPath.ribbon(surface_for(surfaces, segment.rank), segment.a, segment.b, segment.across, height_at, offset, 0.02, segment.shoulder)
	# Ground cover used to obscure local footways although world roads cleared
	# it correctly. Keep separate layers so a world-road refresh cannot erase it.
	var cover:Node=view.ground_cover
	var cleared:=[]
	for segment:Dictionary in segments:cleared.append([segment.a,segment.b,float(segment.width)+.12])
	if view.has_meta("street_frontage_revision"):
		SettlementGround.draw(self,view,nav,by_index,offset,age,variant,cleared)
	if cover!=null:
		cover.set_local_trails(cleared)
	for rank in surfaces:
		var node := MeshInstance3D.new()
		node.mesh = surfaces[rank].commit()
		node.material_override = PeriodPath.finish(age, int(rank), variant,true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func update_paving(spots: Array,segments: Array,age: int,variant: int,offset: Vector2,height_at: Callable,view:Node=null) -> void:
	var layout:=PackedInt32Array()
	if age>=2:
		for spot: Dictionary in spots:
			if int(spot.rank)==4:layout.append(int(spot.index))
		for segment: Dictionary in segments:
			if int(segment.rank)==4:
				layout.append(-(int(segment.from)*4+DIRECTIONS.find(Vector2i(Vector2(segment.b)-Vector2(segment.a)))+1))
	layout.sort()
	if layout==paved_layout and age==paved_age:
		return
	paved_layout=layout;paved_age=age
	if is_instance_valid(paved_surface):
		paved_surface.queue_free()
		paved_surface=null
	var coverage:=Paving.coverage(spots,segments) if not layout.is_empty() else {}
	if not coverage.is_empty():
		paved_surface=Paving.build(coverage,age,variant,offset,height_at)
		add_child(paved_surface)
	if view==null:view=host.detail_root
	var roads: Node=view.get_node_or_null("DetailRoads")
	if roads!=null:
		roads.set_paving_exclusion(coverage)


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
