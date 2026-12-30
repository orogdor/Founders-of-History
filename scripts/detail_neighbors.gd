extends Node3D

const Terrain=preload("res://scripts/detail_terrain.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const GroundMaterial=preload("res://scripts/detail_ground_material.gd")
const DetailOcean=preload("res://scripts/detail_ocean.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Detail=preload("res://scripts/detail_view.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const DetailWorld=preload("res://scripts/detail_world.gd")
const VisualRiver=preload("res://scripts/visual_river.gd")
const Districts=preload("res://scripts/district_context.gd")
const Trails=preload("res://scripts/detail_trails.gd")
var host_node: Node
var pending: Array=[]
var center_tile:=Vector2i.ZERO
var warmed: Dictionary={}
var walked:=Vector2i(-1,-1)
var last_target:=Vector2.ZERO
var heading:=Vector2.ZERO
var worker: Thread
var active_item: Dictionary={}

var pending_ground: Array[Vector2i]=[]
var surface_revision: Array=[]

static func offset(delta: Vector2i) -> Vector3:
	return Vector3(delta.x*225.0,0,delta.y*195.0)

static func revision(host: Node) -> Array:
	return [host.game.seed,host.game.get("terrainRevision",0),Grid.COLS,Grid.ROWS]

## Fords and bridges change a few tiles only; the others keep their ground and their life.
static func crossings(host: Node,at: Vector2i) -> int:
	return int(host.crossing_stamps.get(at,0))

static func explored(host: Node,at: Vector2i) -> bool:
	return at.x>=0 and at.x<Grid.COLS and at.y>=0 and at.y<Grid.ROWS and (host.reveal_all or host.game.explored[0].has("%d:%d" % [at.x,at.y]))

func can_keep_town(host: Node,at: Vector2i,view: Node) -> bool:
	if view.tree_cell!=at:return false
	var old:=str(view.get_meta("detail_context","landscape"))
	var city:Variant=Districts.at_city(host.game.get("cities",[]),at)
	if city!=null and (int(city.team)==0 or Campaign.visible_now(host.game,0,city)):
		return old==context_key(city,null,{})
	if old.begins_with("city:"):return false
	for mark in host.game.get("landmarks",[]):
		if mark.kind=="village" and not mark.get("destroyedV276",false) and Vector2i(mark.c,mark.r)==at:
			return old==context_key(null,mark,{})
	return not old.begins_with("village:")

func tile_at(at: Vector2i) -> Node3D:
	for tile: Node3D in get_children():
		if tile.get_meta("coords",Vector2i(-1,-1))==at:return tile
	return null

func setup(host: Node,center: Vector2i,previous: Node3D=null) -> void:
	host_node=host
	center_tile=center
	surface_revision=revision(host)
	last_target=Vector2(host.camera_target.x,host.camera_target.z)
	var old: Node=previous.get_node_or_null("NeighborTiles") if previous!=null else null
	var reuse: bool=old!=null and old.surface_revision==surface_revision
	if reuse:
		# Keep the in-flight sampler. Closing the old root must not wait on it.
		worker=old.worker;old.worker=null
		active_item=old.active_item;old.active_item={}
	for dr in range(-1,2):
		for dc in range(-1,2):
			if dc==0 and dr==0:continue
			var at:=center+Vector2i(dc,dr)
			if not explored(host,at):continue
			var tile: Node3D=old.tile_at(at) if reuse else null
			if tile!=null and int(tile.get_meta("crossings",0))!=crossings(host,at):tile=null
			if reuse and at==old.center_tile:continue
			if tile!=null:
				var nature: Node=tile.get_node_or_null("Nature")
				if nature!=null and not can_keep_town(host,at,nature):
					pending_ground.append(at)
					continue
				if nature!=null:nature.reparenting_tile=true
				tile.reparent(self,false);tile.position=offset(at-center)
				if nature!=null:nature.reparenting_tile=false
				for item: Dictionary in old.pending:
					if item.tile==tile:pending.append(item);break
			elif previous!=null:pending_ground.append(at)
			else:add_ground(at)
	if reuse:
		# Remove the retired container before moving the old centre; otherwise
		# its remaining children's exit hooks would cancel their live jobs.
		old.hide()
		previous.remove_child(old)
		old.queue_free()
		var former: Vector2i=old.center_tile
		var distance:=former-center
		var adjacent:=distance!=Vector2i.ZERO and absi(distance.x)<=1 and absi(distance.y)<=1 and explored(host,former)
		if adjacent and can_keep_town(host,former,previous) and int(previous.get_meta("crossings",0))==crossings(host,former):
			var tile:=Node3D.new();tile.set_meta("coords",former);tile.set_meta("crossings",crossings(host,former))
			tile.set_meta("visual_heights",previous.visual_heights)
			tile.set_meta("river_segments",previous.river_segments)
			add_child(tile);tile.position=offset(distance)
			previous.reparent_for_tile(tile)
			previous.position=Vector3.ZERO;previous.name="Nature"
			previous.person.hide()
			var hero:=previous.get_node_or_null("LocalHero")
			if hero!=null:hero.hide()
			previous.set_tile_focus(false)
		elif adjacent:
			# A changed town or river crossing cannot reuse the old centre.
			add_ground(former)
	if not active_item.is_empty() and (not is_instance_valid(active_item.tile) or active_item.tile.get_parent()!=self):
		active_item={}

func add_ground(at: Vector2i) -> void:
	if at==center_tile or tile_at(at)!=null:return
	var host:=host_node;var c:=at.x;var r:=at.y
	var index:=r*Grid.COLS+c;var heights:=Terrain.tile_heights(host.grid,c,r)
	var tile:=Node3D.new();tile.position=offset(at-center_tile);tile.set_meta("coords",at);tile.set_meta("crossings",crossings(host,at));add_child(tile)
	var color_heights: PackedVector4Array=host.detail_visual_for(c,r)
	tile.set_meta("visual_heights",color_heights)
	var ground:=MeshInstance3D.new();ground.mesh=host.detail_mesh_for(c,r,heights,color_heights)
	var ground_color: Color=host.terrain_color(index)
	var ground_forest:=1.0 if host.is_forest_core(index) else 0.0
	ground.name="TileGround"
	GroundMaterial.attach(ground,ground_color,ground_forest,Vector2i(c,r))
	GroundMaterial.blend_neighbours(ground,host,host.grid,Vector2i(c,r),ground_color,ground_forest);tile.add_child(ground)
	DetailOcean.add_surface(tile,host.detail_ocean_for(c,r,heights,color_heights))
	tile.set_meta("river_segments",host.detail_landscape_for(tile,c,r,heights,color_heights))
	if host.grid[index].land or host.grid[index].get("deposits",{}).get("fish",false) or host.game.get("tileWorlds",{}).has("%d:%d" % [c,r]):
		pending.append({"tile":tile,"at":at,"heights":heights,"index":index})

func _process(_delta: float) -> void:
	if host_node==null or not is_instance_valid(host_node.detail_root) or get_parent()!=host_node.detail_root:return
	var target:=Vector2(host_node.camera_target.x,host_node.camera_target.z)
	var motion:=target-last_target
	if motion.length_squared()>0.005:heading=motion.normalized()
	last_target=target
	# While the loading notice is up nobody is moving about, so the land around the town
	# arrives as fast as it can. Afterwards each frame takes only one small step.
	var until:=Time.get_ticks_usec()+LOADING_USEC
	while advance(target) and host_node.detail_loading_initial and Time.get_ticks_usec()<until:pass

const LOADING_USEC:=22000

## One step towards a whole neighbourhood. True when the next one can follow at once.
func advance(target: Vector2) -> bool:
	if not pending_ground.is_empty():
		var lead:=target+heading*65.0
		var gap:=func(at: Vector2i) -> float:
			var middle:=offset(at-center_tile)
			return lead.distance_squared_to(Vector2(middle.x,middle.z))
		pending_ground.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:return gap.call(a)<gap.call(b))
		for at: Vector2i in pending_ground.duplicate():
			if not explored(host_node,at):pending_ground.erase(at);continue
			# Land that is still being worked out comes a moment later; the game does not wait.
			if not host_node.prepare_tile(at):continue
			pending_ground.erase(at);add_ground(at)
			return true
	if raise_towns(target):return true
	prewarm_edge(target)
	if worker!=null:
		if worker.is_alive():return false
		var generated: Dictionary=worker.wait_to_finish();worker=null
		if not active_item.is_empty() and is_instance_valid(active_item.tile) and active_item.tile.get_parent()==self and active_item.preview_key==host_node.preview_key(active_item.at.x,active_item.at.y) and active_item.tile.get_meta("coords")==active_item.at:
			host_node.keep_detail_preview(active_item.preview_key,generated)
			add_known_nature(host_node,active_item.tile,active_item.at,active_item.heights,int(active_item.index),generated)
		elif not active_item.is_empty() and is_instance_valid(active_item.tile) and active_item.tile.get_parent()==self:
			# A crossing changed during generation. Discard its old surface and
			# resample instead of leaving a bare tile with no pending nature.
			var at:Vector2i=active_item.at
			remove_child(active_item.tile)
			active_item.tile.queue_free()
			if not pending_ground.has(at):pending_ground.append(at)
		active_item={}
		return true
	if pending.is_empty():return false
	var lead:=target+heading*65.0
	var best:=0
	for i in range(1,pending.size()):
		var candidate: Vector3=pending[i].tile.position
		var current: Vector3=pending[best].tile.position
		if lead.distance_squared_to(Vector2(candidate.x,candidate.z))<lead.distance_squared_to(Vector2(current.x,current.z)):best=i
	active_item=pending.pop_at(best);var at: Vector2i=active_item.at
	active_item.preview_key=host_node.preview_key(at.x,at.y)
	var preview: Dictionary=host_node.detail_world_previews.get(active_item.preview_key,{})
	if add_known_nature(host_node,active_item.tile,at,active_item.heights,active_item.index,preview):
		active_item={}
		return true
	if not is_instance_valid(active_item.tile):active_item={};return true
	var cell: Dictionary=host_node.city_cell_data({"c":at.x,"r":at.y}).duplicate(true)
	# The worker only samples the nearby terrain; snapshot those dictionaries so
	# generation never reads cells while the main thread updates their deposits.
	var cells: Array=host_node.grid.duplicate()
	for r in range(maxi(0,at.y-3),mini(Grid.ROWS,at.y+4)):
		for c in range(maxi(0,at.x-3),mini(Grid.COLS,at.x+4)):cells[r*Grid.COLS+c]=host_node.grid[r*Grid.COLS+c].duplicate(true)
	var biome: String=host_node.visual_biome(active_item.index);var seed:=int(host_node.game.seed)
	worker=Thread.new()
	var error:=worker.start(func():return DetailWorld.create(cells,cell,biome,seed))
	if error!=OK:worker=null;add_known_nature(host_node,active_item.tile,at,active_item.heights,int(active_item.index),DetailWorld.create(cells,cell,biome,seed));active_item={}
	return false

## The towns in sight that are not whole yet, the one ahead of the camera first.
func raise_towns(target: Vector2) -> bool:
	var best:Node=null;var least:=INF
	for tile: Node3D in get_children():
		var nature:Node=tile.get_node_or_null("Nature")
		if nature==null or nature.arrivals.is_empty():continue
		var gap:=(target+heading*65.0).distance_squared_to(Vector2(tile.position.x,tile.position.z))
		if gap<least:least=gap;best=nature
	if best==null:return false
	best.arrive_more()
	return true

## Beside a running game all land one tile further out is made ready, one tile after another
## and the way the camera moves first, so that a crossing finds it finished.
var warming:=Vector2i(-1,-1)
func prewarm_ring(target: Vector2) -> void:
	var lead:=target+heading*150.0
	var next:=center_tile+Vector2i(signi(roundi(target.x)) if absf(target.x)>55 else 0,signi(roundi(target.y)) if absf(target.y)>48 else 0)
	if next!=center_tile and next!=walked and explored(host_node,next):walked=next;host_node.prepare_walk(next)
	if warming.x>=0:
		if not host_node.prepare_tile(warming):return
		warmed[warming]=4;warming=Vector2i(-1,-1)
	var least:=INF
	for dz in range(-2,3):
		for dx in range(-2,3):
			if maxi(absi(dx),absi(dz))<2:continue
			var at:=center_tile+Vector2i(dx,dz)
			if warmed.has(at) or not explored(host_node,at):continue
			var gap:=lead.distance_squared_to(Vector2(dx*225.0,dz*195.0))
			if gap<least:least=gap;warming=at
	if warming.x>=0:host_node.prepare_tile(warming)

# Spread the newly exposed outer strip across frames before a camera crossing.
func prewarm_edge(target: Vector2) -> void:
	if host_node.aside.live():prewarm_ring(target);return
	var direction:=Vector2i(signi(roundi(target.x)) if absf(target.x)>55 else 0,signi(roundi(target.y)) if absf(target.y)>48 else 0)
	if direction==Vector2i.ZERO:return
	var next:=center_tile+direction
	for dz in [0,-1,1]:
		for dx in [0,-1,1]:
			var at:=next+Vector2i(dx,dz)
			if absi(at.x-center_tile.x)<=1 and absi(at.y-center_tile.y)<=1:continue
			if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:continue
			if not host_node.reveal_all and not host_node.game.explored[0].has("%d:%d" % [at.x,at.y]):continue
			var stage:=int(warmed.get(at,0))
			if stage>=4:continue
			var heights:=Terrain.tile_heights(host_node.grid,at.x,at.y)
			var visual: PackedVector4Array=host_node.detail_visual_for(at.x,at.y)
			match stage:
				1:host_node.detail_mesh_for(at.x,at.y,heights,visual)
				2:host_node.detail_ocean_for(at.x,at.y,heights,visual)
				3:host_node.detail_landscape_for(null,at.x,at.y,heights,visual)
			warmed[at]=stage+1
			return

func _exit_tree() -> void:
	if worker!=null:worker.wait_to_finish();worker=null

func initial_trees_ready() -> bool:
	if not pending_ground.is_empty() or not pending.is_empty() or worker!=null:return false
	for tile: Node in get_children():
		var nature:=tile.get_node_or_null("Nature")
		if nature!=null and (not nature.arrivals.is_empty() or not nature.initial_trees_ready()):return false
	return true

func add_known_nature(host: Node,tile: Node3D,at: Vector2i,heights: Array,index: int,temporary: Dictionary={}) -> bool:
	var city: Variant=Districts.at_city(host.game.get("cities",[]),at)
	if city!=null and int(city.team)!=0 and not Campaign.visible_now(host.game,0,city):city=null
	var key:=str(at.x)+":"+str(at.y)
	var village: Variant=null
	if city==null:
		for landmark in host.game.get("landmarks",[]):
			if landmark.kind=="village" and not landmark.get("destroyedV276",false) and int(landmark.c)==at.x and int(landmark.r)==at.y:village=landmark;break
	var world: Dictionary=city.world if city!=null else host.game.get("tileWorlds",{}).get(key,temporary)
	if world.is_empty():return false
	DetailWorld.ensure_sea_fish(world,host.grid[index],int(host.game.seed))
	if city!=null or village!=null:world=world.duplicate(true)
	var buildings: Array=city.economy.buildings if city!=null else Discoveries.village_layout(village) if village!=null else []
	if village!=null:
		for building: Dictionary in buildings:preload("res://scripts/builder_sim.gd").clear_footprint(world,building)
	var nature=Detail.new();nature.name="Nature";nature.heights=heights;nature.visual_heights=tile.get_meta("visual_heights",PackedVector4Array());nature.resources=world.resources;nature.world_data=world
	nature.set_meta("wetland_footprints",tile.get_meta("wetland_footprints",[]))
	nature.fish_cell=host.grid[index]
	nature.local_estuaries=preload("res://scripts/world_rivers.gd").marine_outlets(host.grid,host.world_height_samples,at.x,at.y,host.world_river_graph)
	nature.set_meta("detail_context",context_key(city,village,{}))
	nature.river_segments=tile.get_meta("river_segments",[])
	nature.river_crossings=tile.find_children("BridgeCrossing*","Node3D",true,false)
	nature.tree_biome=host.visual_biome(index);nature.tree_temperature=float(host.heat[index]);nature.tree_moisture=float(host.moisture[index]);nature.tree_cell=at;nature.tree_river=bool(host.grid[index].get("river",false))
	nature.tree_seed=int(host.game.seed);nature.tree_mountain=bool(host.grid[index].get("mountain",false))
	nature.landscape_glades=preload("res://scripts/landform_layout.gd").glades(host.grid,at.x,at.y,int(host.game.seed))
	nature.landscape_glades.append_array(tile.get_meta("waterfall_lip_glades",[]))
	nature.landscape_glades.append_array(host.fantasy_sites.glades(at))
	nature.landscape_glades.append_array(host.mythic_world.glades(at))
	nature.landscape_glades.append_array(host.world_vegetation.grounds.glades(at))
	tile.add_child(nature)
	nature.near_sea=preload("res://scripts/coastal_habitats.gd").shoreline(at,host.grid)!=null
	# Miners felled the trees of their yard here as well as on the tile in the middle.
	var places:Node=tile.get_node_or_null("ResourceGrounds")
	if places!=null and city!=null:places.clear_yards(nature)
	var steps:Array[Callable]=[]
	steps.append(func()->bool:nature.add_nature(nature.tree_biome);return true)
	if host.grid[index].land or nature.near_sea:
		steps.append(func()->bool:
			nature.add_ground_cover(nature.tree_biome,0.12)
			if nature.ground_cover!=null:nature.ground_cover.set_roads(tile.get_meta("road_segments",[]))
			return true)
	steps.append(func()->bool:nature.refresh_resources(world.resources,float(host.game.time),buildings,host.aside.live());return true)
	if city!=null or village!=null:plan_town(host,nature,at,city,village,buildings,steps)
	nature.arrivals=steps
	# Beside a running game the land fills in the next frames.
	if not host.aside.live():nature.finish_arrival()
	return true

func plan_town(host: Node,nature: Node3D,at: Vector2i,city: Variant,village: Variant,buildings: Array,steps: Array[Callable]) -> void:
	nature.person=Node3D.new();nature.add_child(nature.person);nature.person.hide()
	var town:Dictionary=city if city!=null else {"economy":{"buildings":buildings}}
	var age:int=Period.campaign_age(host.game,int(city.team)) if city!=null else Discoveries.village_age(host.game,village)
	var hall: Dictionary=buildings[0]
	if not hall.get("virtual",false):
		steps.append(nature.hall_is_made.bind(age,hall.get("houseDesignV354",{}),hall.x,hall.z))
		steps.append(func()->bool:nature.place_hall(hall.x,hall.z,age,float(hall.get("buildingRotationV228",0)),hall.get("houseDesignV354",{}));return true)
	steps.append(nature.raise_town.bind(town,age,{}))
	var id:="city:"+str(city.id) if city!=null else "landmark:"+str(village.id)
	var team:=int(city.team) if city!=null else int(village.get("claimedBy",-1)) if village.get("claimedBy")!=null else -1
	steps.append(func()->bool:nature.add_village_life(host,id,team,true);return true)
	steps.append(func()->bool:Trails.lay(nature,host,at);return true)

static func context_key(city: Variant,village: Variant,ruin: Dictionary) -> String:
	if city!=null and not city.is_empty():return "city:%s" % city.id
	if village!=null and not village.is_empty():return "village:%s" % village.id
	if not ruin.is_empty():return "ruin:%s" % ruin.id
	return "landscape"
