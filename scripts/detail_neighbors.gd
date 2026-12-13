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
const Trails=preload("res://scripts/detail_trails.gd")
const Districts=preload("res://scripts/district_context.gd")
var host_node: Node
var pending: Array=[]
var center_tile:=Vector2i.ZERO
var warmed: Dictionary={}
var last_target:=Vector2.ZERO
var heading:=Vector2.ZERO
var worker: Thread
var active_item: Dictionary={}

func setup(host: Node,center: Vector2i) -> void:
	host_node=host
	center_tile=center
	for dr in range(-1,2):
		for dc in range(-1,2):
			if dc==0 and dr==0:continue
			var c:=center.x+dc;var r:=center.y+dr
			if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:continue
			if not host.reveal_all and not host.game.explored[0].has(str(c)+":"+str(r)):continue
			var index:=r*Grid.COLS+c;var heights:=Terrain.tile_heights(host.grid,c,r)
			var tile:=Node3D.new();tile.position=Vector3(dc*225,0,dr*195);tile.set_meta("coords",Vector2i(c,r));add_child(tile)
			var color_heights: PackedVector4Array=host.detail_visual_for(c,r)
			tile.set_meta("visual_heights",color_heights)
			var ground:=MeshInstance3D.new();ground.mesh=host.detail_mesh_for(c,r,heights,color_heights)
			var ground_color: Color=host.terrain_color(index)
			var ground_forest:=1.0 if host.is_forest_core(index) else 0.0
			GroundMaterial.attach(ground,ground_color,ground_forest,Vector2i(c,r))
			GroundMaterial.blend_neighbours(ground,host,host.grid,Vector2i(c,r),ground_color,ground_forest);tile.add_child(ground)
			DetailOcean.add_surface(tile,host.detail_ocean_for(c,r,heights,color_heights))
			tile.set_meta("river_segments",host.detail_landscape_for(tile,c,r,heights,color_heights))
			if host.grid[index].land or host.grid[index].get("deposits",{}).get("fish",false) or host.game.get("tileWorlds",{}).has("%d:%d" % [c,r]):
				pending.append({"tile":tile,"at":Vector2i(c,r),"heights":heights,"index":index})

func _process(_delta: float) -> void:
	if host_node==null:return
	var target:=Vector2(host_node.camera_target.x,host_node.camera_target.z)
	var motion:=target-last_target
	if motion.length_squared()>0.005:heading=motion.normalized()
	last_target=target
	if is_instance_valid(host_node.detail_root) and get_parent()==host_node.detail_root:prewarm_edge(target)
	if worker!=null:
		if worker.is_alive():return
		var generated: Dictionary=worker.wait_to_finish();worker=null
		if not active_item.is_empty() and is_instance_valid(active_item.tile):
			host_node.keep_detail_preview(active_item.preview_key,generated)
			add_known_nature(host_node,active_item.tile,active_item.at,active_item.heights,int(active_item.index),generated)
		active_item={}
	if pending.is_empty():return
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
		return
	if not is_instance_valid(active_item.tile):active_item={};return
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

# Spread the newly exposed outer strip across frames before a camera crossing.
func prewarm_edge(target: Vector2) -> void:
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
	if not pending.is_empty() or worker!=null:return false
	for tile: Node in get_children():
		var nature:=tile.get_node_or_null("Nature")
		if nature!=null and not nature.initial_trees_ready():return false
	return true

func add_known_nature(host: Node,tile: Node3D,at: Vector2i,heights: Array,index: int,temporary: Dictionary={}) -> bool:
	var city: Variant=Districts.at_city(host.game.get("cities",[]),at)
	if city!=null and int(city.team)!=0 and not Campaign.visible_now(host.game,0,city):city=null
	var key:=str(at.x)+":"+str(at.y)
	var village: Variant=null
	if city==null:
		for landmark in host.game.get("landmarks",[]):
			if landmark.kind=="village" and int(landmark.c)==at.x and int(landmark.r)==at.y:village=landmark;break
	var world: Dictionary=city.world if city!=null else host.game.get("tileWorlds",{}).get(key,temporary)
	if world.is_empty():return false
	DetailWorld.ensure_sea_fish(world,host.grid[index],int(host.game.seed))
	if city!=null or village!=null:world=world.duplicate(true)
	var nature=Detail.new();nature.name="Nature";nature.heights=heights;nature.visual_heights=tile.get_meta("visual_heights",PackedVector4Array());nature.resources=world.resources;nature.world_data=world
	nature.set_meta("wetland_footprints",tile.get_meta("wetland_footprints",[]))
	nature.river_segments=tile.get_meta("river_segments",[])
	nature.tree_biome=host.visual_biome(index);nature.tree_temperature=float(host.heat[index]);nature.tree_moisture=float(host.moisture[index]);nature.tree_cell=at;nature.tree_river=bool(host.grid[index].get("river",false))
	nature.tree_seed=int(host.game.seed);nature.tree_mountain=bool(host.grid[index].get("mountain",false))
	nature.landscape_glades=preload("res://scripts/landform_layout.gd").glades(host.grid,at.x,at.y,int(host.game.seed))
	nature.landscape_glades.append_array(tile.get_meta("waterfall_lip_glades",[]))
	tile.add_child(nature);nature.add_nature(nature.tree_biome)
	nature.near_sea=preload("res://scripts/coastal_habitats.gd").shoreline(at,host.grid)!=null
	if host.grid[index].land or nature.near_sea:
		nature.add_ground_cover(nature.tree_biome,0.12)
		if nature.ground_cover!=null:nature.ground_cover.set_roads(tile.get_meta("road_segments",[]))
	var buildings: Array=city.economy.buildings if city!=null else Discoveries.village_layout(village) if village!=null else []
	nature.sync_removed_resources(world.resources,float(host.game.time),buildings)
	if city!=null:
		nature.person=Node3D.new();nature.add_child(nature.person)
		var hall: Dictionary=city.economy.buildings[0];var upgrade:=Period.campaign_age(host.game,int(city.team))
		if not hall.get("virtual",false):nature.place_hall(hall.x,hall.z,upgrade,float(hall.get("buildingRotationV228",0)),hall.get("houseDesignV354",{}))
		nature.sync_buildings(city,upgrade)
		if not world.get("heat",{}).is_empty():
			var local:LocalNavigation=host.ensure_city_runtime(city).nav
			draw_saved_trails(nature,at,local,upgrade,float(host.elapsed))
		nature.add_village_life(host,"city:"+str(city.id),int(city.team),true)
	elif village!=null:
		nature.person=Node3D.new();nature.add_child(nature.person)
		var hall: Dictionary=buildings[0];var age:=Discoveries.village_age(host.game,village)
		nature.place_hall(hall.x,hall.z,age,float(hall.buildingRotationV228),hall.get("houseDesignV354",{}));nature.sync_buildings({"economy":{"buildings":buildings}},age)
		nature.add_village_life(host,"landmark:"+str(village.id),int(village.get("claimedBy",-1)) if village.get("claimedBy")!=null else -1,true)
	return true

# A tile crossing demotes the previous town to a neighbouring Nature view.
# Rendering only its houses made every local road disappear at the seam.
# Read its existing traffic once without running a second town simulation.
static func draw_saved_trails(view:Node3D,at:Vector2i,nav:LocalNavigation,age:int,now:float)->void:
	var snapshot:=nav.clone_for_agent()
	snapshot.bind_world(view.world_data)
	snapshot.trail_time=now
	var trails:=Trails.new()
	trails.name="NeighborStreetSnapshot"
	trails.center=at
	trails.process_mode=Node.PROCESS_MODE_DISABLED
	view.add_child(trails)
	trails.rebuild(snapshot,age,view)
