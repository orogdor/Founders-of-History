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
const Aside=preload("res://scripts/aside.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const HALF_WIDTHS := [0.0, 0.60, 0.70, 0.98, 1.43]
const DIRECTIONS:=[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]
var host: Node
var center:=Vector2i.ZERO
var clock:=0.0
var last_change: float=-1
const MAX_SPOTS := 4096
var last_sample_time:=-INF
var last_nav:LocalNavigation
var last_revision:=-1
var last_layout:=PackedByteArray()
var last_age:=-1
var last_frontage:=-1
var paved_layout:=PackedInt32Array()
var paved_surface: MeshInstance3D
var paved_age:=-1
var paved_coverage: Dictionary={}
var village_nav: LocalNavigation
var village_links: Array=[]
var village_traffic_time:=0.0
var village_traffic_cursor:=0
## When the streets are being drawn beside the picture; 0 when they are not.
var drawing:=0
var dropped:=0

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE:Aside.going(self)

static func lay(view: Node,main: Node,tile: Vector2i) -> Node3D:
	var trails:=view.get_node_or_null("DetailTrails") as Node3D
	if trails!=null:return trails
	trails=new();trails.name="DetailTrails";trails.host=main;trails.center=tile
	view.add_child(trails)
	return trails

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

## Streets belong to their own tile and lie there before the camera arrives.
func in_middle() -> bool:
	return is_instance_valid(host.detail_root) and host.detail_root==get_parent()

func out_of_sight() -> bool:
	var city:=city_context()
	return not city.is_empty() and int(city.team)!=0 and not Campaign.visible_now(host.game,0,city)

func clear() -> void:
	for child in get_children():child.queue_free()
	paved_surface=null;paved_layout=PackedInt32Array();paved_age=-1;paved_coverage={}
	last_change=-1;last_nav=null;last_revision=-1;last_layout=PackedByteArray()
	var roads:Node=host.detail_root.get_node_or_null("DetailRoads") if is_instance_valid(host.detail_root) else null
	if roads!=null:roads.set_paving_exclusion(center,{})
	var cover:Node=get_parent().ground_cover
	if is_instance_valid(cover):cover.set_local_trails([])

func find_nav() -> Variant:
	if not is_instance_valid(host.detail_root):return null
	if in_middle() and not host.detail_inspection and center==host.player:
		if host.city_created and not host.settler_mode:return host.city_nav
		return host.local_nav
	var city:=city_context()
	if not city.is_empty():
		var key:=str(int(city.id))+(":"+str(center.x)+":"+str(center.y) if city.has("districtOf") else "")
		var runtime:Dictionary=host.city_runtimes.get(key,{})
		if runtime.is_empty() and in_middle() and host.has_method("ensure_city_runtime"):runtime=host.ensure_city_runtime(city)
		return runtime.get("nav")
	if village_nav!=null:return village_nav
	var village:=village_context()
	if village.is_empty():return null
	var view:Node=get_parent()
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
	clock+=delta
	# Show saved streets on the first frame, including a paused inspected city.
	if in_middle():
		if clock<2.0 and last_change>=0:return
	if drawing!=0:
		if Time.get_ticks_msec()-drawing<4000 and host.aside.dropped==dropped:return
		drawing=0;last_change=-1;last_revision=-1
	if in_middle():pass
	elif clock<(8.0 if last_change>=0 else .5) or not host.detail_mode or host.battle_view!=null or not host.claim_visual_slot():return
	clock=0
	# The houses of a rival town show only while somebody sees it. Its streets go with them.
	if out_of_sight():
		if last_change>=0:clear()
		return
	var nav: LocalNavigation=find_nav()
	if nav==null:return
	var now:=float(host.elapsed)
	maintain_village_tracks(now)
	var changed:=float(nav.trail_world.get("trailChanges",0))
	var age:=local_age()
	var frontage:=int(get_parent().get_meta("street_frontage_revision",0))
	var same_site:=nav==last_nav and nav.revision==last_revision and age==last_age and frontage==last_frontage
	# Unused paths can decay without a footstep. Use simulation time so a
	# paused town never triggers periodic work just because the camera is open.
	if same_site and changed==last_change and now>=last_sample_time and now-last_sample_time<10.:return
	var first:=last_change<0
	last_change=changed
	last_sample_time=now
	var revision:=nav.revision
	if host.get("aside")==null or not host.aside.live() or (first and in_middle() and host.detail_loading_initial):
		var layout:=visible_ranks(nav,now)
		if same_site and layout==last_layout:return
		took(nav,revision,age,frontage,layout)
		rebuild(nav,age,layout)
		return
	# The streets of a busy town change every few seconds. They are drawn beside the
	# picture and exchanged in one go; the old ones lie there until then.
	var view:Node=get_parent();var cover:Node=view.ground_cover
	var uses:=[self,view]
	if is_instance_valid(cover):uses.append(cover)
	view.resource_lift(0.,0.)
	if is_instance_valid(view.resource_places):uses.append(view.resource_places)
	drawing=Time.get_ticks_msec();var ticket:=drawing;dropped=host.aside.dropped
	host.aside.submit_look(func()->void:
		var layout:=visible_ranks(nav,now)
		if same_site and layout==last_layout:
			Aside.later(unchanged.bind(ticket))
			return
		Aside.later(deliver.bind(get_instance_id(),compose(nav,age,layout),ticket,view.get_instance_id(),nav,revision,age,frontage,layout)),uses)

func unchanged(ticket:int)->void:
	if drawing==ticket:drawing=0

# If the tile left the neighbourhood before the handoff, a callback bound to
# its trails would be skipped. The static receiver still owns the whole batch.
static func deliver(target_id:int,made:Dictionary,ticket:int,view_id:int,nav:LocalNavigation,revision:int,age:int,frontage:int,layout:PackedByteArray)->void:
	var target:=instance_from_id(target_id)
	if target==null:
		made.stage.free()
		return
	target.arrive(made,ticket,view_id,nav,revision,age,frontage,layout)

func arrive(made:Dictionary,ticket:int,view_id:int,nav:LocalNavigation,revision:int,age:int,frontage:int,layout:PackedByteArray)->void:
	if drawing!=ticket or get_parent()==null or get_parent().get_instance_id()!=view_id:made.stage.free();return
	drawing=0
	took(nav,revision,age,frontage,layout)
	install(made)

func took(nav:LocalNavigation,revision:int,age:int,frontage:int,layout:PackedByteArray)->void:
	last_nav=nav
	last_revision=revision
	last_age=age
	last_frontage=frontage
	last_layout=layout

# Traffic changes continuously, but a street only changes appearance when
# its rank changes. Sample the save clock even before the first economy tick.
# Reading this view must not alter navigation or date undated legacy cells.
static func visible_ranks(nav:LocalNavigation,now:float)->PackedByteArray:
	var ranks:=PackedByteArray()
	ranks.resize(nav.mask.size())
	var may_overflow:=nav.heat.size()>MAX_SPOTS
	var strength_by_index:={}
	for key in nav.heat:
		var index:=int(key)
		if index<0 or index>=ranks.size() or nav.mask[index]==0 or nav.paved.has(index):continue
		var strength:=Navigation.decay_road_strength(float(nav.heat[key]),maxf(0.,now-float(nav.heat_last.get(key,now))))
		var rank:=level(strength)
		if rank==0:continue
		ranks[index]=rank
		if may_overflow:strength_by_index[index]=strength
	if strength_by_index.size()>MAX_SPOTS:
		# Preserve the busiest paths on very large maps. Break ties by cell
		# so equal traffic never shuffles the edge of the visible network.
		var indices:=strength_by_index.keys()
		indices.sort_custom(func(a,b):
			if strength_by_index[a]==strength_by_index[b]:return a<b
			return strength_by_index[a]>strength_by_index[b])
		for i in range(MAX_SPOTS,indices.size()):ranks[indices[i]]=0
	return ranks

static func level(value: float) -> int:
	return 4 if value>=64 else 3 if value>=30 else 2 if value>=13 else 1 if value>=4 else 0

func local_age() -> int:
	var city:=city_context()
	if not city.is_empty():return clampi(int(host.game.ages[int(city.team)]),0,6)
	var village:=village_context()
	if not village.is_empty():return Discoveries.village_age(host.game,village)
	return 0

func rebuild(nav:LocalNavigation,age:=0,layout:=PackedByteArray())->void:
	if layout.is_empty():layout=visible_ranks(nav,float(host.elapsed))
	install(compose(nav,age,layout))

## Put the finished streets in the place of the old ones.
func install(made:Dictionary)->void:
	for child in get_children():
		if child!=paved_surface:child.queue_free()
	if made.has("paved_layout"):
		paved_layout=made.paved_layout;paved_age=made.paved_age;paved_coverage=made.coverage
		if is_instance_valid(paved_surface):
			paved_surface.queue_free()
			remove_child(paved_surface)
		paved_surface=made.paved
		var roads:Node=host.detail_root.get_node_or_null("DetailRoads") if is_instance_valid(host.detail_root) else null
		if roads!=null:roads.set_paving_exclusion(center,paved_coverage)
	var cover:Node=get_parent().ground_cover
	if cover!=null and made.trail_cover==cover.get_instance_id():cover.lay_trails(made.trail_plan)
	elif cover!=null:cover.set_local_trails(made.cleared)
	for child:Node in made.stage.get_children():
		made.stage.remove_child(child)
		add_child(child)
	made.stage.free()

## Everything a layout of streets needs, on a node of its own that is in no scene yet.
func compose(nav:LocalNavigation,age:int,layout:PackedByteArray)->Dictionary:
	var stage:=Node3D.new();var made:={"stage":stage}
	var offset := Vector2(center) * Vector2(225, 195)
	var view:Node=get_parent()
	var height_at: Callable = view.display_height
	var variant := PeriodPath.variant_at(center)
	# Stable cell order keeps junction clipping, vegetation clearance and
	# mesh submission independent of the order in which people walked.
	var spots:=[]
	for index in layout.size():
		if index%4096==0:Aside.breathe()
		if layout[index]>0:
			spots.append({"index":index,"rank":int(layout[index]),"pos":nav.point(index)})
	var by_index := {}
	var links := {}
	var segments := []
	for spot in spots:
		by_index[spot.index] = spot
	for spot in spots:
		Aside.breathe()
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

	update_paving(made,spots,segments,age,variant,offset,height_at)
	Aside.breathe()
	var overlap:=overlapping_tracks(links,nav.width)
	var surfaces := {}
	var covered := {}
	for index: int in links:
		Aside.breathe()
		if links[index].size() < 3:
			continue
		var spot: Dictionary = by_index[index]
		var anchor := Vector2(spot.pos.x, spot.pos.z)
		var branches := []
		for direction: Vector2i in links[index]:
			var branch:=branch_at(links,index,direction)
			if not branch.segments.any(func(s):return Paving.joined(int(s.rank),age)):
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
		Aside.breathe()
		if covered.has(spot.index) or Paving.joined(int(spot.rank),age):
			continue
		var point := Vector2(spot.pos.x, spot.pos.z)
		var radius: float = HALF_WIDTHS[spot.rank] * 0.84
		# A constant height leaves triangular gaps on slopes. Straight
		# equal-width links already meet edge-to-edge without a patch.
		var exits:Dictionary=links.get(spot.index,{})
		# A fan here would put a full round patch back over a tapered tip.
		# Isolated footprints and actual bends still need their own patch.
		if exits.size()==1:continue
		if exits.size()==2:
			var dir:Vector2i=exits.keys()[0]
			if exits.has(-dir) and exits[dir].rank==spot.rank and exits[-dir].rank==spot.rank:continue
		draw_disc(surface_for(surfaces, spot.rank), point, radius, height_at, offset, overlap.get(spot.index,1.))
	for segment: Dictionary in segments:
		Aside.breathe()
		if not segment.get("hidden", false) and not Paving.joined(int(segment.rank),age):
			# Fade only true dead ends, never bends or trimmed junction mouths.
			var first:bool=links[segment.from].size()==1
			var last:bool=links[segment.to].size()==1
			var density:=Vector2(overlap.get(segment.from,1.),overlap.get(segment.to,1.))
			PeriodPath.ribbon(surface_for(surfaces, segment.rank), segment.a, segment.b, segment.across, height_at, offset, 0.02, segment.shoulder, 0., first, last, density)
	# Ground cover used to obscure local footways although world roads cleared
	# it correctly. Keep separate layers so a world-road refresh cannot erase it.
	var cover:Node=view.ground_cover
	var cleared:=[]
	for segment:Dictionary in segments:cleared.append([segment.a,segment.b,float(segment.width)+.12,int(segment.rank)])
	if "street_frontages" in view:
		SettlementGround.draw(stage,view,nav,by_index,offset,age,variant,cleared)
	made.cleared=cleared;made.trail_cover=0
	if cover!=null:
		made.trail_cover=cover.get_instance_id();made.trail_plan=cover.plan_trails(cleared)
	for rank in surfaces:
		Aside.breathe()
		var node := MeshInstance3D.new()
		node.mesh = surfaces[rank].commit()
		node.material_override = PeriodPath.finish(age, int(rank), variant,true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(node)
	return made


func update_paving(made: Dictionary,spots: Array,segments: Array,age: int,variant: int,offset: Vector2,height_at: Callable) -> void:
	var layout:=PackedInt32Array()
	# Traffic determines the continuous footprint. The period still
	# determines the finish (clay, gravel, basalt, setts or asphalt).
	for spot: Dictionary in spots:
		if Paving.joined(int(spot.rank),age):layout.append(int(spot.index)+(0 if int(spot.rank)==4 else 1<<20))
	for segment: Dictionary in segments:
		if Paving.joined(int(segment.rank),age):
			layout.append(-((0 if int(segment.rank)==4 else 1<<24)+int(segment.from)*4+DIRECTIONS.find(Vector2i(Vector2(segment.b)-Vector2(segment.a)))+1))
	layout.sort()
	if layout==paved_layout and age==paved_age:
		return
	var coverage:=Paving.coverage(spots,segments,age<2) if not layout.is_empty() else {}
	made.paved_layout=layout;made.paved_age=age;made.coverage=coverage
	made.paved=Paving.build(coverage,age,variant,offset,height_at) if not coverage.is_empty() else null
	# All new geometry travels together. A superseded request frees only the
	# stage, while install() moves each of its children into the active scene.
	if made.paved!=null:made.stage.add_child(made.paved)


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


# Parallel footsteps on a broad apron can draw several ribbons and fans
# into the same square metre. Four connected sides identify a walked
# patch. A single lane, a bend and a crossroads do not form such a patch.
static func overlapping_tracks(links:Dictionary,stride:int)->Dictionary:
	var counts:={}
	for i:int in links:
		var exits:Dictionary=links[i]
		if not exits.has(Vector2i.RIGHT) or not exits.has(Vector2i.DOWN):continue
		if exits[Vector2i.RIGHT].rank>2 or exits[Vector2i.DOWN].rank>2:continue
		var east:Dictionary=links[i+1]
		var south:Dictionary=links[i+stride]
		if not east.has(Vector2i.DOWN) or not south.has(Vector2i.RIGHT):continue
		if east[Vector2i.DOWN].rank>2 or south[Vector2i.RIGHT].rank>2:continue
		for corner:int in [i,i+1,i+stride,i+stride+1]:
			counts[corner]=int(counts.get(corner,0))+1
	# Reduce repeated blending especially around the perimeter, keeping
	# the shared centre well trampled. Does not change saved traffic.
	const WEIGHT:=[1.,.16,.27,.39,.62]
	for i:int in counts:counts[i]=WEIGHT[counts[i]]
	return counts

func draw_disc(surface: SurfaceTool, point: Vector2, radius: float, height_at: Callable, offset: Vector2, density:=1.) -> void:
	var height:float=height_at.call(point.x,point.y)+.018
	var a:=point+Vector2.RIGHT*radius
	var ya:float=height_at.call(a.x,a.y)+.018
	for i in 10:
		var b:=point+Vector2.from_angle(TAU*(i+1)/10.)*radius
		var yb:float=height_at.call(b.x,b.y)+.018
		PeriodPath.vertex(surface, point, height, offset, 0.0, 0.0, 0., 1., density)
		PeriodPath.vertex(surface, a, ya, offset, 1.0, 0.0, 0., 1., density)
		PeriodPath.vertex(surface, b, yb, offset, 1.0, 0.0, 0., 1., density)
		a=b
		ya=yb
