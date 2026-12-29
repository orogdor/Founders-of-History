extends Node3D

const Grid=preload("res://scripts/campaign_grid.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const LocalNav=preload("res://scripts/local_navigation.gd")
const PeriodPath=preload("res://scripts/detail_period_path_materials.gd")
const PeriodRail=preload("res://scripts/detail_period_rail.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
const Junction=preload("res://scripts/detail_road_junction.gd")
const Paving=preload("res://scripts/detail_street_paving.gd")
const WIDTHS:=[0.0,0.78,0.9,1.05,1.575]
const LINE_SPACING:=5.2
const LINE_LENGTH:=2.4
var host: Node
var center:=Vector2i.ZERO
var stamp:Array=[]
var survey_in:=0.
const SURVEY_INTERVAL:=.20
var traffic_routes: Dictionary={}
const LongWalls=preload("res://scripts/harbor_walls.gd")
var port_defense:=LongWalls.new()

func blocks_port_wall(p:Vector2)->bool:
	return port_defense.obstructs(p-Vector2(position.x,position.z))
## Paved streets of the towns in sight, by tile. A world road is cut away below them.
var pavings: Dictionary={}

var rendered_center:=Vector2i.ZERO
var recenter_frames:=0

func recenter(at: Vector2i) -> void:
	center=at
	position=Vector3((rendered_center.x-at.x)*225.0,0,(rendered_center.y-at.y)*195.0)
	stamp.clear()
	recenter_frames=4

func set_paving_exclusion(tile: Vector2i,coverage: Dictionary) -> void:
	if coverage.is_empty() and not pavings.has(tile):return
	if coverage.is_empty():pavings.erase(tile)
	else:pavings[tile]=coverage
	if absi(tile.x-center.x)<=1 and absi(tile.y-center.y)<=1:stamp.clear()

## Number of the paved tile around a point, or 0. A road gets one surface for each of them.
func paved_part(at: Vector2i) -> int:
	return (at.y-center.y+1)*3+at.x-center.x+2 if pavings.has(at) else 0

func paved_at(point: Vector2) -> bool:
	var step:=Vector2i(((point+Vector2(112.5,97.5))/Vector2(225,195)).floor())
	return Paving.contains(pavings.get(center+step,{}),point-Vector2(step)*Vector2(225,195))

func _process(delta: float) -> void:
	if host==null:return
	if recenter_frames>0:recenter_frames-=1;return
	# Explicit changes (routes, visibility, paving, tile handoff) invalidate
	# immediately. Inspect building geometry at most five times a second.
	var revision:=[host.game.get("roadRevision",0),host.game.get("railRevision",0),host.game.get("visionRevision",0),host.reveal_all]
	survey_in-=delta
	if not stamp.is_empty() and survey_in>0. and revision==stamp[0]:return
	survey_in=SURVEY_INTERVAL
	var building_stamp:Array=[]
	for owner:Dictionary in host.game.get("cities",[]):
		for site:Dictionary in preload("res://scripts/district_context.gd").contexts(owner):
			if absi(int(site.c)-center.x)>1 or absi(int(site.r)-center.y)>1:continue
			building_stamp.append([site.c,site.r,owner.team])
			for b:Dictionary in site.economy.buildings:
				if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
				building_stamp.append([b.type,b.x,b.z,b.get("width",0),b.get("depth",0),
					b.get("wallAxis",false),b.get("extendedPalisadeV166",false),b.get("buildingRotationV228",0)])
	var tree_stamps:Array=[]
	var active:Node=host.get("detail_root")
	if active!=null:
		tree_stamps.append(active.rooted_tree_stamp)
		var adjacent:=active.get_node_or_null("NeighborTiles")
		if adjacent!=null:
			for tile in adjacent.get_children():
				var view:=tile.get_node_or_null("Nature")
				if view!=null:tree_stamps.append([tile.get_meta("coords"),view.rooted_tree_stamp])
	var next:=[revision,host.game.ages.duplicate(),building_stamp,tree_stamps]
	if next==stamp:return
	stamp=next;rebuild()

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	rendered_center=center
	position=Vector3.ZERO
	traffic_routes.clear()
	port_defense=LongWalls.new()
	var surfaces: Dictionary = {}
	var road_segments: Dictionary = {}
	var draw_segments := []
	var junctions := {}
	var world_offset := Vector2(center) * Vector2(225, 195)
	var lane_lines:=SurfaceTool.new()
	lane_lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edging:=SurfaceTool.new()
	edging.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_count:=0
	var line_count:=0
	var obstacles_by_tile:Dictionary={}
	var edges:=Roads.visual_network(host.game,host.game.explored[0],host.reveal_all)
	for edge in edges:
		var level:=int(edge.level);var owner: Variant=host.territory_allocation.get("territory",{}).get(str(edge.a.x)+":"+str(edge.a.y))
		if owner==null:owner=host.territory_allocation.get("territory",{}).get(str(edge.b.x)+":"+str(edge.b.y))
		var team:=int(owner.team) if owner is Dictionary else 0
		var age:=clampi(int(host.game.ages[team]),0,6)
		var edge_rise := 0.028 if age < 2 or level < 3 else 0.060
		var route_key:=Roads.road_key({"c":edge.a.x,"r":edge.a.y},{"c":edge.b.x,"r":edge.b.y})
		var traffic: Array=[]
		for dr in range(-1,2):
			for dc in range(-1,2):
				var at:=center+Vector2i(dc,dr)
				if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:continue
				if not host.reveal_all and not host.game.explored[0].has(str(at.x)+":"+str(at.y)):continue
				if absi(at.x-edge.a.x)>2 and absi(at.x-edge.b.x)>2:continue
				if absi(at.y-edge.a.y)>2 and absi(at.y-edge.b.y)>2:continue
				var tile_center:=Grid.center(at.x,at.y);var key:=str(at.x)+":"+str(at.y)
				if not obstacles_by_tile.has(at):obstacles_by_tile[at]=tile_obstacles(at)
				var obstacles:Array=obstacles_by_tile[at]
				var view:=nature_at(at)
				if view!=null:
					var trunks:=trunk_obstacles(view.resources,edge.points,tile_center)
					if not trunks.is_empty():obstacles=obstacles+trunks
				var local_points:=local_road(edge.points,tile_center,obstacles,level)
				var tile_offset := Vector2(dc * 225, dr * 195)
				var group := Vector4i(age, level, PeriodPath.variant_at(at), paved_part(at))
				var tile_segments := []
				var total_distance:=0.0
				for i in range(local_points.size()-1):
					var a: Vector2=local_points[i];var b: Vector2=local_points[i+1]
					var distance_before:=total_distance
					total_distance+=a.distance_to(b)
					var part:=Landscape.clip(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y))
					if part.is_empty():continue
					var a_local := Vector2(part[0].x, part[0].z)
					var b_local := Vector2(part[1].x, part[1].z)
					if a_local.distance_squared_to(b_local) < 0.0001:
						continue
					var direction := (b_local - a_local).normalized()
					var normal := Vector2(-direction.y, direction.x) * 1.19 * float(WIDTHS[level]) * 0.86
					if not clear_segment(a_local, b_local, obstacles, normal.length()):
						continue
					# Nobody lays a road over a mine hill: it ends at the foot on both sides.
					var crest:=(a_local+b_local)*.5
					if view!=null and view.has_method("resource_lift") and view.resource_lift(crest.x,crest.y)>1.2:
						continue
					var draw_start := a_local + tile_offset
					var draw_finish := b_local + tile_offset
					if age > 0:
						traffic.append([draw_start, draw_finish])
					if not road_segments.has(key):
						road_segments[key] = []
					road_segments[key].append([a_local, b_local, normal.length() + 0.22])
					var segment := {
						"a": draw_start, "b": draw_finish, "width": normal.length(),
						"across": normal, "rise": edge_rise, "shoulder": 1.0,
						"group": group, "distance": distance_before + a.distance_to(a_local),
					}
					if edge.get("longWalls",false):
						port_defense.span(a_local,b_local,tile_offset,segment.distance,normal.length(),host.detail_rendered_height,obstacles)
					draw_segments.append(segment)
					tile_segments.append(segment)
				if at == edge.a:
					add_branch(junctions, tile_offset, key, tile_segments, true)
				elif at == edge.b:
					tile_segments.reverse()
					add_branch(junctions, tile_offset, key, tile_segments, false)
		if not traffic.is_empty():
			traffic_routes[route_key]=traffic
	port_defense.install(self)
	# Record connections before Junction.join trims the approach segments.
	# Its new endpoints still touch the centre mesh.
	mark_open_ends(draw_segments)
	for anchor: Vector2 in junctions:
		var junction: Dictionary = junctions[anchor]
		var mouths := Junction.join(anchor, junction.branches)
		if mouths.is_empty():
			continue
		var group: Vector4i = mouths[0].segment.group
		for mouth: Dictionary in mouths:
			var candidate: Vector4i = mouth.segment.group
			if candidate.y > group.y:
				group = candidate
		Junction.fill(surface_for(surfaces, group), anchor, mouths, host.detail_rendered_height, world_offset, 0.045)
		var cover_radius := 0.0
		for mouth: Dictionary in mouths:
			cover_radius = maxf(cover_radius, mouth.segment.width)
		road_segments[junction.tile].append([Vector2.ZERO, Vector2.ZERO, cover_radius * 1.45])
	for segment: Dictionary in draw_segments:
		if segment.get("hidden", false):
			continue
		var group: Vector4i = segment.group
		if group.x == 6 and group.y == 4:
			line_count += mark_lane(lane_lines, segment.a, segment.b, segment.distance)
		if group.x == 2 and group.y >= 3:
			curb_count += roadside_stones(edging, segment.a, segment.b, segment.across * 0.88, segment.distance, segment.fade_start, segment.fade_end)
		PeriodPath.ribbon(surface_for(surfaces, group), segment.a, segment.b, segment.across, host.detail_rendered_height, world_offset, 0.045, segment.shoulder, segment.rise, segment.fade_start, segment.fade_end)
	for surface_id: Vector4i in surfaces:
		var node := MeshInstance3D.new()
		node.mesh = surfaces[surface_id].commit()
		var material:=PeriodPath.finish(surface_id.x,surface_id.y,surface_id.z)
		if surface_id.w>0:
			var tile:=center+Vector2i((surface_id.w-1)%3-1,(surface_id.w-1)/3-1)
			material=material.duplicate() as ShaderMaterial
			material.set_shader_parameter("cut_below_paving",true)
			Paving.attach_mask(material,pavings[tile],Vector2(tile)*Vector2(225,195))
		node.material_override=material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	if curb_count>0:
		var stones:=MeshInstance3D.new()
		stones.name="RomanRoadKerbs"
		edging.index()
		stones.mesh=edging.commit()
		var limestone:=StandardMaterial3D.new()
		limestone.vertex_color_use_as_albedo=true
		limestone.cull_mode=BaseMaterial3D.CULL_DISABLED
		limestone.uv1_triplanar = true
		limestone.uv1_scale = Vector3.ONE * 0.63
		var variant := PeriodPath.variant_at(center)
		limestone.albedo_texture = Painted.texture("period_romanTravertine", variant)
		Painted.apply_height(limestone, "period_romanTravertine", variant)
		limestone.set_meta("painted_depth", 0.031)
		stones.material_override = Painted.relief_material(limestone)
		add_child(stones)
	if line_count>0:
		var lanes:=MeshInstance3D.new()
		lanes.name="ModernRoadMarkings"
		lanes.mesh=lane_lines.commit()
		var finish:=StandardMaterial3D.new()
		finish.albedo_color=Color("c9c8ad")
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.roughness=1.0
		lanes.material_override=finish
		lanes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lanes)
	var rails:=PeriodRail.available_edges(host.game,center,host.reveal_all)
	PeriodRail.build(self,rails,host.detail_rendered_height,PeriodPath.variant_at(center))
	if host.get("detail_root")==null:return
	if host.detail_root.ground_cover!=null:host.detail_root.ground_cover.set_roads(road_segments.get(str(center.x)+":"+str(center.y),[]))
	var neighbors: Node=host.detail_root.get_node_or_null("NeighborTiles")
	if neighbors!=null:
		for tile in neighbors.get_children():
			var at: Vector2i=tile.get_meta("coords",Vector2i(-1,-1));var segments: Array=road_segments.get(str(at.x)+":"+str(at.y),[])
			tile.set_meta("road_segments",segments)
			var nature: Node=tile.get_node_or_null("Nature")
			if nature!=null and nature.ground_cover!=null:nature.ground_cover.set_roads(segments)


static func mark_open_ends(segments:Array)->void:
	var counts:={}
	for segment:Dictionary in segments:
		for p:Vector2 in [segment.a, segment.b]:
			counts[p]=int(counts.get(p,0))+1
	for segment:Dictionary in segments:
		var historic:bool=segment.group.x<=3
		segment.fade_start=historic and counts[segment.a]==1 and not tile_seam(segment.a)
		segment.fade_end=historic and counts[segment.b]==1 and not tile_seam(segment.b)


static func tile_seam(point:Vector2)->bool:
	# The other half can be in a neighbouring chunk that is not loaded.
	var half:=Landscape.HALF
	var distance:=(point+half).posmodv(half*2.)
	return minf(distance.x,2.*half.x-distance.x)<.01 or minf(distance.y,2.*half.y-distance.y)<.01


func add_branch(junctions: Dictionary, anchor: Vector2, tile: String, segments: Array, forward: bool) -> void:
	if segments.is_empty():
		return
	var first: Dictionary = segments[0]
	var start: Vector2 = first.a if forward else first.b
	var finish: Vector2 = first.b if forward else first.a
	if not start.is_equal_approx(anchor):
		return
	if not junctions.has(anchor):
		junctions[anchor] = {"tile": tile, "branches": []}
	junctions[anchor].branches.append({"direction": (finish - start).normalized(), "segments": segments, "forward": forward})


func surface_for(surfaces: Dictionary, group: Vector4i) -> SurfaceTool:
	if not surfaces.has(group):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[group] = surface
	return surfaces[group]


func traffic_pose(start: Dictionary,finish: Dictionary,at: Vector2) -> Dictionary:
	var key:=Roads.road_key(start,finish)
	at-=Vector2(position.x,position.z)
	var forward:=Vector2((float(finish.c)-float(start.c))*225.0,(float(finish.r)-float(start.r))*195.0)
	var nearest:=400.0
	var result: Dictionary={}
	for segment in traffic_routes.get(key,[]):
		var first: Vector2=segment[0]
		var second: Vector2=segment[1]
		var point:=Geometry2D.get_closest_point_to_segment(at,first,second)
		var distance:=point.distance_squared_to(at)
		if distance>=nearest:
			continue
		var tangent:=second-first
		if tangent.dot(forward)<0.0:
			tangent=-tangent
		nearest=distance
		result={"point":point+Vector2(position.x,position.z),"heading":atan2(tangent.x,tangent.y)}
	return result

func mark_lane(surface: SurfaceTool,a: Vector2,b: Vector2,from: float) -> int:
	var distance:=a.distance_to(b)
	if distance<0.001:
		return 0
	var direction:=(b-a)/distance
	var side:=Vector2(-direction.y,direction.x)*0.043
	var end:=from+distance
	var count:=0
	for dash in range(floori(from/LINE_SPACING),ceili(end/LINE_SPACING)):
		var start_line:=float(dash)*LINE_SPACING
		var p:=a+direction*(maxf(from,start_line)-from)
		var q:=a+direction*(minf(end,start_line+LINE_LENGTH)-from)
		if (q-p).dot(direction)<0.003:
			continue
		for v in [p-side,p+side,q+side,p-side,q+side,q-side]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(v.x,host.detail_rendered_height(v.x,v.y)+0.062,v.y))
		count+=1
	return count

func roadside_stones(surface:SurfaceTool,a:Vector2,b:Vector2,normal:Vector2,route_distance:float,fade_start:=false,fade_end:=false) -> int:
	var length:=a.distance_to(b)
	if length<.12:return 0
	var along:=(b-a)/length
	var width:=.16
	var n:=normal.normalized()
	var stones:=0
	const STEP:=.93
	for side:float in [-1.,1.]:
		var stagger:=.28 if side<0. else 0.
		var start_index:=floori((route_distance+stagger)/STEP)
		var stop_index:=ceili((route_distance+length+stagger)/STEP)
		for index in range(start_index,stop_index):
			var start:=maxf(0.,index*STEP+.028-stagger-route_distance)
			var finish:=minf(length,(index+1)*STEP-.028-stagger-route_distance)
			if fade_start:start=maxf(start,.61)
			if fade_end:finish=minf(finish,length-.61)
			if finish-start<.10:continue
			var back:=a+along*start+normal*(side*.90)
			var front:=a+along*finish+normal*(side*.90)
			if paved_at(back) or paved_at(back.lerp(front,0.5)) or paved_at(front):
				continue
			var y_back:float=host.detail_rendered_height(back.x,back.y)+.16
			var y_front:float=host.detail_rendered_height(front.x,front.y)+.16
			var tint:=Color("a59e8e").darkened(.045*posmod(index,4))
			var cross:=n*(side*width*.5)
			var p:=Vector3(back.x-cross.x,y_back,back.y-cross.y)
			var q:=Vector3(back.x+cross.x,y_back,back.y+cross.y)
			var r:=Vector3(front.x+cross.x,y_front,front.y+cross.y)
			var s:=Vector3(front.x-cross.x,y_front,front.y-cross.y)
			var top := [p, q, r, p, r, s] if side < 0.0 else [p, r, q, p, s, r]
			for point in top:
				surface.set_normal(Vector3.UP)
				surface.set_color(tint)
				surface.add_vertex(point)
			var lower_q := q - Vector3.UP * 0.15
			var lower_r := r - Vector3.UP * 0.15
			var facing := [q, lower_q, r, r, lower_q, lower_r] if side < 0.0 else [q, r, lower_q, r, lower_r, lower_q]
			for point in facing:
				surface.set_normal(Vector3(n.x*side,0,n.y*side))
				surface.set_color(tint.darkened(.15))
				surface.add_vertex(point)
			stones+=1
	return stones

func nature_at(at:Vector2i)->Node:
	var active:Node=host.get("detail_root")
	if active==null:return null
	if at==center:return active
	var neighbors:=active.get_node_or_null("NeighborTiles")
	if neighbors!=null:
		for tile in neighbors.get_children():
			if tile.get_meta("coords",Vector2i(-1,-1))==at:
				return tile.get_node_or_null("Nature")
	return null

# Bending around standing resources is a rendering/traffic fit, never a
# resource move. Only nearby roots are passed to the existing road fitter.
static func trunk_obstacles(resources:Array,points:Array,tile_center:Vector2)->Array:
	var result:Array=[]
	if points.size()<2:return result
	var line:=PackedVector2Array()
	for p:Vector2 in points:line.append((p-tile_center)*Vector2(4.5,3.9))
	for tree:Dictionary in resources:
		if tree.get("kind")!="tree" or tree.get("removed",false) or float(tree.get("amount",0))<=0.:continue
		var p:=Vector2(tree.x,tree.z)
		# Don't move link endpoints or the shared center of a junction.
		if p.length_squared()<9. or p.distance_squared_to(line[0])<16. or p.distance_squared_to(line[-1])<16.:continue
		for i in range(1,line.size()):
			var a:=line[i-1];var b:=line[i]
			if p.x<minf(a.x,b.x)-5. or p.x>maxf(a.x,b.x)+5. or p.y<minf(a.y,b.y)-5. or p.y>maxf(a.y,b.y)+5.:continue
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b))<25.:
				result.append([p.x,p.y,.32,.32,true])
				break
	return result

func tile_obstacles(at: Vector2i) -> Array:
	var result: Array=[]
	for owner in host.game.get("cities",[]):
		var city:Variant=preload("res://scripts/district_context.gd").existing(owner,at)
		if city==null:continue
		for building in city.economy.buildings:
			if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
			if building.type in ["woodgate","gatehouse"]:
				var wide:=bool(building.get("extendedPalisadeV166",false));var side:=5.2 if wide else 2.55;var post:=1.6 if wide else 1.35
				var vertical:=bool(building.get("wallAxis",false))
				for sign_value in [-1,1]:result.append([float(building.x)+(0 if vertical else sign_value*side),float(building.z)+(sign_value*side if vertical else 0),0.95 if vertical else post,post if vertical else 0.95])
				continue
			var bounds: Variant=LocalNav.clearance(building)
			if bounds!=null:result.append([float(building.x),float(building.z),float(bounds.rx),float(bounds.rz)])
	return result

static func local_road(points: Array,tile_center: Vector2,obstacles: Array,level: int) -> Array:
	var result: Array=[]
	for i in range(1,points.size()):
		var a: Vector2=points[i-1];var b: Vector2=points[i]
		var steps:=maxi(1,ceili(a.distance_to(b)/0.58))
		for k in range(0 if i==1 else 1,steps+1):
			var p:=a.lerp(b,float(k)/steps)-tile_center
			result.append(Vector2(p.x*4.5,p.y*3.9))
	if obstacles.is_empty():return result
	var margin: float=2.0*1.19*float(WIDTHS[level])*0.8+1.2
	for obstacle:Array in obstacles:
		if obstacle.size()>4 and obstacle[4]:fit_around_trunk(result,Vector2(obstacle[0],obstacle[1]),margin)
	if not obstacles.any(func(item):return item.size()<=4):return result
	for round_index in 8:
		var moved:=false
		for i in range(1,result.size()-1):
			var p: Vector2=result[i]
			for obstacle in obstacles:
				if obstacle.size()>4 and obstacle[4]:continue
				var dx:=p.x-float(obstacle[0]);var dz:=p.y-float(obstacle[1]);var rx:=float(obstacle[2])+margin;var rz:=float(obstacle[3])+margin
				if absf(dx)>=rx or absf(dz)>=rz:continue
				if rx-absf(dx)<rz-absf(dz):p.x=float(obstacle[0])+(1 if dx>=0 else -1)*(rx+0.05)
				else:p.y=float(obstacle[1])+(1 if dz>=0 else -1)*(rz+0.05)
				moved=true
			result[i]=p
		if not moved and round_index>1:break
		for pass_index in 2:
			for i in range(1,result.size()-1):result[i]=result[i]*0.5+(result[i-1]+result[i+1])*0.25
	return result

static func fit_around_trunk(points:Array,trunk:Vector2,margin:float)->void:
	var direction:=Vector2.ZERO
	var nearest:=INF
	var closest:=Vector2.ZERO
	for i in range(1,points.size()):
		var pair:Vector2=points[i]-points[i-1]
		if pair.length_squared()<.0001:continue
		var candidate:=Geometry2D.get_closest_point_to_segment(trunk,points[i-1],points[i])
		var distance:=candidate.distance_squared_to(trunk)
		if distance<nearest:
			direction=pair.normalized();closest=candidate;nearest=distance
	var goal:=margin+.62
	if direction==Vector2.ZERO or nearest>=goal*goal:return
	var side:=direction.orthogonal()
	if (closest-trunk).dot(side)<-.005:side=-side
	# Bending laterally over several metres preserves the path. Pushing
	# samples independently along the path itself can leave a hole instead.
	for i in range(1,points.size()-1):
		var offset:Vector2=points[i]-trunk
		var along:=absf(offset.dot(direction))
		if along>=13.:continue
		var gain:=1.-smoothstep(2.,13.,along)
		points[i]+=side*maxf(0.,goal-offset.dot(side))*gain

static func clear_segment(a: Vector2,b: Vector2,obstacles: Array,margin: float) -> bool:
	if obstacles.is_empty():return true
	var steps:=maxi(1,ceili(a.distance_to(b)/0.75))
	for i in range(steps+1):
		var p:=a.lerp(b,float(i)/steps)
		for obstacle in obstacles:
			if absf(p.x-float(obstacle[0]))<float(obstacle[2])+margin and absf(p.y-float(obstacle[1]))<float(obstacle[3])+margin:return false
	return true
