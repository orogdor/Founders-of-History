extends Node3D

signal chunk_step

const Aside=preload("res://scripts/aside.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Scatter=preload("res://scripts/forest_scatter.gd")
const PaintedTrees=preload("res://scripts/painted_tree_models.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Town=preload("res://scripts/world_city_layout.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Landforms=preload("res://scripts/landform_layout.gd")
const Art=preload("res://scripts/world_nature_meshes.gd")
const LocalTerrain=preload("res://scripts/detail_terrain.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const DetailLandscape=preload("res://scripts/detail_landscape.gd")
const Visual=preload("res://scripts/visual_elevation.gd")
var layout:=Landforms.new()
const GroundView=preload("res://scripts/resource_ground_view.gd")
var grounds:=preload("res://scripts/resource_grounds.gd").new()
var route_mask:=preload("res://scripts/woodland_road_mask.gd").new()
const CHUNK:=8
const SCALE:=0.04
const MAX_CHUNKS:=96
const TREE_KINDS:=["oak","lime","birch","maple","willow","olive","fig","pine","spruce","cypress","palm"]
const TREE_HEIGHTS:={"oak":2.4244623,"lime":2.3191163,"birch":2.5285895,"maple":2.36,"willow":2.12,"olive":1.46,"fig":2.95,"pine":2.95,"spruce":2.95,"cypress":2.62,"palm":2.6344731}
## Three of the five forms are enough here and keep the number of batches down.
const FORMS:=3
const SLIM:=["pine","spruce","cypress"]
const REFERENCE_HEIGHTS=PaintedTrees.HEIGHTS
const TINTS:=["ffffff","f3f7e6","e6efd6","fff4de","e2ead9","f7f1d4"]
var host: Node
var chunks: Dictionary={}
var chunk_vision: Dictionary={}
var wanted: Dictionary={}
var pending: Array=[]
var seed_value: int=-1
var camera_stamp: String=""
var clock:=0.0
var meshes: Dictionary={}
var river_graph: Dictionary={}
var river_buckets: Dictionary={}
var river_samples: Dictionary={}
var town_buckets: Dictionary={}
var towns_dirty:=true
var building_chunk:=false
var building_key: String=""
var build_serial:=0
var lod_stamp: String=""

func _ready() -> void:
	grounds.host=host # the detail map and WorldLife ask before the first chunk is drawn
	for kind in TREE_KINDS:
		for variant in FORMS:
			var key: String=kind+":"+str(variant)
			meshes[key]=PaintedTrees.baked(kind,variant,"mid")
			meshes[key+":far"]=PaintedTrees.baked(kind,variant,"far")
	for kind in Art.Forms.KINDS:
		meshes[kind+"/0"]=Art.make(kind)
	for kind in Art.KINDS:
		for variant in 3:
			meshes["%s/%d" % [kind,variant]]=Art.make(kind,variant)
	for kind in ["cactus","rock","shrub"]:
		var model: Node=load("res://assets/world/atlas_"+kind+".glb").instantiate()
		var item:=first_mesh(model)
		if item!=null:
			meshes[kind]=item.mesh.duplicate()
			var material:=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.roughness=0.95;material.cull_mode=BaseMaterial3D.CULL_DISABLED
			for surface in meshes[kind].get_surface_count():meshes[kind].surface_set_material(surface,material)
		model.free()

	# The old field stones were dark, smooth lumps on this map.
	meshes["rock"]=GroundView.Art.mesh("boulder",0,true,true)
	for variant in 3:meshes["rock/%d"%variant]=GroundView.Art.mesh("boulder",variant,true,true)

func first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:return node
	for child in node.get_children():
		var found:=first_mesh(child)
		if found!=null:return found
	return null

func _process(delta: float) -> void:
	if host==null or host.game.is_empty():return
	grounds.host=host
	if building_chunk:chunk_step.emit()
	visible=not host.detail_mode
	if not visible:return
	var current_seed:=int(host.game.seed)
	if seed_value!=current_seed:
		reset_chunks();seed_value=current_seed
	update_bands()
	clock+=delta
	if clock>=0.35:
		clock=0.0;update_wanted();update_tree_lods()
	if not building_chunk and not pending.is_empty():
		var key: String=pending.pop_front()
		if wanted.has(key) and not chunks.has(key):
			building_chunk=true;building_key=key
			build_chunk(key,build_serial)

func reset_chunks() -> void:
	layout.reset()
	route_mask.tiles.clear();route_mask.stamp=Vector3i(-1,-1,-1)
	build_serial+=1
	if building_chunk:chunk_step.emit()
	building_chunk=false;building_key=""
	for node in chunks.values():node.queue_free()
	chunks.clear();chunk_vision.clear();wanted.clear();pending.clear();camera_stamp="";lod_stamp=""
	river_graph.clear();river_buckets.clear();river_samples.clear();town_buckets.clear();towns_dirty=true

# Trees under an enlarged town plan are separate batches, hidden while it covers them.
var band_zoom:=-1.0
var map_materials: Dictionary={}
var pond_material: ShaderMaterial
var tree_growth:=1.0

func map_material(kind: String) -> ShaderMaterial:
	if not map_materials.has(kind):
		map_materials[kind]=PaintedTrees.tree_material(kind).duplicate()
		map_materials[kind].set_shader_parameter("map_growth",tree_growth)
		map_materials[kind].set_shader_parameter("sheds",0.) # a wood must not leave the map in winter
	return map_materials[kind]

static func growth_at(zoom: float) -> float:
	return 1.0+.85*smoothstep(9.0,46.0,zoom)+.75*smoothstep(46.0,130.0,zoom)

# Larger trees stand further apart, so the wood keeps its density and its outline.
func thin(node: MultiMeshInstance3D) -> void:
	if not node.get_meta("grows",false):return
	var count:=node.multimesh.instance_count
	node.multimesh.visible_instance_count=mini(count,ceili(count/pow(tree_growth,1.45)))

# Reeds and shrubs are specks from afar and leave the map before they turn into noise.
func show_batch(node: Node3D) -> void:
	if not node.has_meta("town_band"):return
	node.visible=host.world_towns.band_visible(int(node.get_meta("town_band")),host.zoom) and host.zoom<=float(node.get_meta("last_zoom",INF))

func update_bands() -> void:
	if is_equal_approx(band_zoom,host.zoom):return
	band_zoom=host.zoom
	var wanted_growth:=snappedf(growth_at(band_zoom),.02)
	if not is_equal_approx(wanted_growth,tree_growth):
		tree_growth=wanted_growth
		GroundView.Art.grow(1.0+(tree_growth-1.0)*.62)
		for material:ShaderMaterial in map_materials.values():material.set_shader_parameter("map_growth",tree_growth)
		for root in chunks.values():
			if not is_instance_valid(root):continue
			for node in root.get_children():
				if node is MultiMeshInstance3D:thin(node)
	for root in chunks.values():
		if not is_instance_valid(root):continue
		for node in root.get_children():show_batch(node)

func invalidate_towns(positions: Array=[]) -> void:
	build_serial+=1
	if building_chunk:chunk_step.emit()
	building_chunk=false;building_key=""
	towns_dirty=true;camera_stamp="";grounds.town_stamp=-1
	for key in chunks.keys():
		var parts:=str(key).split(":");var chunk_c:=int(parts[0]);var chunk_r:=int(parts[1]);var affected:=positions.is_empty()
		for tile in positions:
			if tile.x>=chunk_c*CHUNK-2 and tile.x<(chunk_c+1)*CHUNK+2 and tile.y>=chunk_r*CHUNK-2 and tile.y<(chunk_r+1)*CHUNK+2:affected=true;break
		if affected:chunks[key].queue_free();chunks.erase(key);chunk_vision.erase(key)
	pending.clear()

func ensure_towns() -> void:
	if not towns_dirty:return
	towns_dirty=false;town_buckets.clear()
	for city in host.game.get("cities",[]):
		var age := Period.campaign_age(host.game,int(city.team))
		if int(city.team)==0 or Campaign.visible_now(host.game,0,city):
			add_town_clearances(city.economy.buildings,Grid.center(int(city.c),int(city.r)),age)
		# A village can occupy just one edge of a forest tile. Do not clear
		# the land between its houses and the unoccupied centre of the tile.
		for district:Dictionary in city.get("districts",{}).values():
			if int(city.team)!=0 and not Campaign.visible_now(host.game,0,district):continue
			if Town.has_homes(district.economy.buildings):
				add_town_clearances(district.economy.buildings,Grid.center(int(district.c),int(district.r)),age,false)
	for landmark in host.game.get("landmarks",[]):
		if landmark.kind!="village" or landmark.get("destroyedV276",false):continue
		var key:=str(int(landmark.c))+":"+str(int(landmark.r))
		if not host.reveal_all and not host.game.explored[0].has(key):continue
		add_town_clearances(Discoveries.village_layout(landmark),Grid.center(int(landmark.c),int(landmark.r)))

func add_town_clearances(buildings: Array,origin: Vector2,age:=0,clear_center:=true) -> void:
	for spot in Town.clearances(buildings,origin,age,clear_center):
		var min_c:=floori((float(spot.x)-float(spot.r)-Grid.ORIGIN_X)/50.0)
		var max_c:=floori((float(spot.x)+float(spot.r)-Grid.ORIGIN_X)/50.0)
		var min_r:=floori((float(spot.z)-float(spot.r)-Grid.ORIGIN_Z)/50.0)
		var max_r:=floori((float(spot.z)+float(spot.r)-Grid.ORIGIN_Z)/50.0)
		for r in range(min_r,max_r+1):
			for c in range(min_c,max_c+1):
				var key:=str(c)+":"+str(r)
				if not town_buckets.has(key):town_buckets[key]=[]
				town_buckets[key].append(spot)

func near_town(p: Vector2) -> bool:
	var c:=floori((p.x-Grid.ORIGIN_X)/50.0);var r:=floori((p.y-Grid.ORIGIN_Z)/50.0)
	for spot in town_buckets.get(str(c)+":"+str(r),[]):
		if p.distance_squared_to(Vector2(float(spot.x),float(spot.z)))<pow(float(spot.r),2):return true
	return false

func river_segments(c: int,r: int) -> Array:
	var key: String=str(c)+":"+str(r)
	if river_buckets.has(key):return river_buckets[key]
	if river_graph.is_empty():river_graph=Rivers.prepare(host.grid,seed_value)
	var segments: Array=[]
	for dr in range(-2,3):
		for dc in range(-2,3):
			Aside.breathe()
			var x:=c+dc;var z:=r+dr
			if x<0 or x>=Grid.COLS or z<0 or z>=Grid.ROWS:continue
			var cell: Dictionary=host.grid[z*Grid.COLS+x]
			if not cell.get("riverTo") is Dictionary:continue
			var source_key:=str(x)+":"+str(z)
			if not river_samples.has(source_key):river_samples[source_key]=Rivers.sample(host.grid,host.world_height_samples,cell,river_graph,8)
			var points: Array=river_samples[source_key]
			for i in range(points.size()-1):segments.append([points[i],points[i+1]])
	river_buckets[key]=segments
	return segments

func near_river(point: Vector2,c: int,r: int,margin: float) -> bool:
	for segment in river_segments(c,r):
		var a: Dictionary=segment[0];var b: Dictionary=segment[1]
		var start:=Vector2(float(a.x),float(a.z));var end:=Vector2(float(b.x),float(b.z));var edge:=end-start
		var t:=clampf((point-start).dot(edge)/maxf(edge.length_squared(),0.000001),0.0,1.0)
		var width:=lerpf(float(a.width),float(b.width),t)
		if point.distance_squared_to(start+edge*t)<pow(width+margin,2):return true
	return false

func update_wanted() -> void:
	var road_changes:=route_mask.refresh(host.game,host.reveal_all)
	if not road_changes.is_empty():
		# An unrelated settlement keeps all its already-built meshes.
		var dirty:Dictionary={}
		for at:Vector2i in road_changes:dirty["%d:%d"%[floori(float(at.x)/CHUNK),floori(float(at.y)/CHUNK)]]=true
		for key:String in dirty:
			if chunks.has(key):chunks[key].queue_free();chunks.erase(key);chunk_vision.erase(key)
		if dirty.has(building_key):
			build_serial+=1;chunk_step.emit();building_chunk=false;building_key=""
		camera_stamp="";lod_stamp=""
	var center_c:=floori(host.camera_target.x/host.CELL_SIZE+Grid.COLS/2.0)
	var center_r:=floori(host.camera_target.z/host.CELL_SIZE+Grid.ROWS/2.0)
	var aspect:=get_viewport().get_visible_rect().size.x/maxf(1.0,get_viewport().get_visible_rect().size.y)
	var half_c:=ceili(host.zoom*aspect/(host.CELL_SIZE*2.0))+CHUNK
	var half_r:=ceili(host.zoom/(host.CELL_SIZE*2.0))+CHUNK
	var min_c:=clampi(floori(float(center_c-half_c)/CHUNK),0,ceili(float(Grid.COLS)/CHUNK)-1)
	var max_c:=clampi(floori(float(center_c+half_c)/CHUNK),0,ceili(float(Grid.COLS)/CHUNK)-1)
	var min_r:=clampi(floori(float(center_r-half_r)/CHUNK),0,ceili(float(Grid.ROWS)/CHUNK)-1)
	var max_r:=clampi(floori(float(center_r+half_r)/CHUNK),0,ceili(float(Grid.ROWS)/CHUNK)-1)
	var stamp: String="%s:%s:%s:%s:%s:%s:%s:%s" % [min_c,max_c,min_r,max_r,center_c/CHUNK,center_r/CHUNK,host.game.get("visionRevision",0),host.reveal_all]
	if stamp==camera_stamp:return
	camera_stamp=stamp
	var candidates: Dictionary={}
	if host.reveal_all:
		for r in range(min_r,max_r+1):
			for c in range(min_c,max_c+1):candidates["%d:%d" % [c,r]]=Vector2i(c,r)
	else:
		for key in host.game.explored[0]:
			var parts:=str(key).split(":")
			if parts.size()!=2:continue
			var c:=floori(float(int(parts[0]))/CHUNK);var r:=floori(float(int(parts[1]))/CHUNK)
			if c>=min_c and c<=max_c and r>=min_r and r<=max_r:candidates["%d:%d" % [c,r]]=Vector2i(c,r)
	var keys:=candidates.keys()
	keys.sort_custom(func(a,b):
		var pa: Vector2i=candidates[a];var pb: Vector2i=candidates[b]
		return Vector2(pa*CHUNK).distance_squared_to(Vector2(center_c,center_r))<Vector2(pb*CHUNK).distance_squared_to(Vector2(center_c,center_r)))
	wanted.clear()
	for i in mini(MAX_CHUNKS,keys.size()):wanted[keys[i]]=true
	for key in chunks.keys():
		if not wanted.has(key):chunks[key].queue_free();chunks.erase(key);chunk_vision.erase(key)
		elif chunk_vision.get(key,"")!=visibility_stamp(key):chunks[key].queue_free();chunks.erase(key);chunk_vision.erase(key)
	pending.clear()
	for key in keys:
		if wanted.has(key) and not chunks.has(key) and key!=building_key:pending.append(key)

func visibility_stamp(key: String) -> String:
	if host.reveal_all:return "all"
	var parts:=key.split(":");var chunk_c:=int(parts[0]);var chunk_r:=int(parts[1]);var found:=PackedStringArray()
	for r in range(chunk_r*CHUNK,mini((chunk_r+1)*CHUNK,Grid.ROWS)):
		for c in range(chunk_c*CHUNK,mini((chunk_c+1)*CHUNK,Grid.COLS)):
			if host.game.explored[0].has(str(c)+":"+str(r)):found.append(str((r-chunk_r*CHUNK)*CHUNK+c-chunk_c*CHUNK))
	return ",".join(found)

func tree_lod(node: MultiMeshInstance3D,center: Vector3) -> void:
	var key: String=node.get_meta("tree_key","")
	if not meshes.has(key+":far"):return
	var height:=float(node.get_meta("tree_height",0.0))*tree_growth;var distance:=maxf(0.001,host.camera.position.distance_to(center))
	var pixels:=height*get_viewport().get_visible_rect().size.y*get_window().content_scale_factor/(2.0*tan(deg_to_rad(host.camera.fov/2.0))*distance)
	var previous: String=node.get_meta("tree_lod","far")
	var level: String="near" if pixels>(74.0 if previous=="near" else 86.0) else "mid" if pixels>(19.0 if previous=="mid" else 23.0) else "far"
	if level=="near" and not meshes.has(key+":near"):
		var parts:=key.split(":")
		meshes[key+":near"]=PaintedTrees.baked(parts[0],int(parts[1]),"near")
	var wanted_mesh: Mesh=meshes[key+":far"] if level=="far" else meshes[key+":near"] if level=="near" else meshes[key]
	# The far palm is four crossed leaves and reads as litter; the middle one is as cheap.
	if key.begins_with("palm") and level=="far":level="mid";wanted_mesh=meshes[key]
	if node.multimesh.mesh!=wanted_mesh:node.multimesh.mesh=wanted_mesh
	node.set_meta("tree_lod",level)

func update_tree_lods() -> void:
	if host.camera==null:return
	var p: Vector3=host.camera.position
	var stamp: String="%d:%d:%d:%d:%d" % [roundi(p.x*4),roundi(p.y*4),roundi(p.z*4),roundi(host.camera.fov*10),chunks.size()]
	if stamp==lod_stamp:return
	lod_stamp=stamp
	for root in chunks.values():
		if not is_instance_valid(root):continue
		var center: Vector3=root.get_meta("chunk_center",Vector3.ZERO)
		for node in root.get_children():
			if node is MultiMeshInstance3D:tree_lod(node,center)

func build_chunk(key: String,serial: int) -> void:
	ensure_towns()
	var initial_vision:=visibility_stamp(key);var started:=Time.get_ticks_usec()
	var parts:=key.split(":");var chunk_c:=int(parts[0]);var chunk_r:=int(parts[1])
	var sets: Dictionary={}
	for mesh_id in meshes:
		if not str(mesh_id).ends_with(":far") and not str(mesh_id).ends_with(":near"):sets[mesh_id]=[]
	var spacing:=5.0;var landmarks:=[]
	for r in range(chunk_r*CHUNK,mini((chunk_r+1)*CHUNK,Grid.ROWS)):
		for c in range(chunk_c*CHUNK,mini((chunk_c+1)*CHUNK,Grid.COLS)):
			# The work of a chunk is spread over frames by time: a tile with a river and
			# groves takes many times longer than a bare one.
			if Time.get_ticks_usec()-started>2500:
				await chunk_step
				started=Time.get_ticks_usec()
				if serial!=build_serial:return
				if not wanted.has(key) or host.detail_mode:
					building_chunk=false;building_key="";camera_stamp="";return
			if not host.reveal_all and not host.game.explored[0].has(str(c)+":"+str(r)):continue
			var index:=r*Grid.COLS+c;var cell: Dictionary=host.grid[index]
			if not cell.land:
				if cell.get("ecotype")=="reef":add_landscape(sets,c,r)
				continue
			var center:=Grid.center(c,r)
			add_landscape(sets,c,r)
			var clearings:=Landforms.glades(host.grid,c,r,seed_value)
			clearings.append_array(cascade_vistas(c,r))
			clearings.append_array(host.fantasy_sites.glades(Vector2i(c,r),true))
			if host.get("mythic_world")!=null:clearings.append_array(host.mythic_world.glades(Vector2i(c,r),true))
			var places:=grounds.for_tile(c,r)
			landmarks.append_array(places)
			clearings.append_array(grounds.glades(Vector2i(c,r),true))
			var biome: String=host.visual_biome(index)
			add_groves(sets,biome,c,r,index,clearings)
			if cell.get("river",false):add_riverside(sets,biome,c,r,index,clearings)
			if cell.mountain:continue
			var probability:=Scatter.probability(biome,spacing,0.60)
			if probability<=0:continue
			var forest: bool=biome in ["forest","jungle","taiga"]
			var min_x:=center.x-25;var min_z:=center.y-25
			add_small_nature(sets,biome,cell,center,clearings)
			var gx0:=floori(min_x/spacing);var gx1:=floori((min_x+50)/spacing)
			var gz0:=floori(min_z/spacing);var gz1:=floori((min_z+50)/spacing)
			for gz in range(gz0,gz1+1):
				for gx in range(gx0,gx1+1):
					var p:=Scatter.candidate(gx,gz,spacing,seed_value)
					if Landforms.in_glade(p,clearings):continue
					if p.x<min_x or p.x>=min_x+50 or p.y<min_z or p.y>=min_z+50:continue
					if Scatter.random_value(gx,gz,seed_value,33)>probability:continue
					var ground_height:=Terrain.height_at(host.world_height_samples,p.x,p.y)
					if ground_height<3 or ground_height>45 or Scatter.random_value(gx,gz,seed_value,34)>Scatter.tree_keep(p.x,p.y,forest,seed_value) or near_river(p,c,r,3.2) or near_town(p) or route_mask.near(p):continue
					var close_start:=false
					for start in host.starts:
						if p.distance_to(Grid.center(int(start.c),int(start.r)))<8:close_start=true;break
					if close_start:continue
					var k:=Scatter.random_value(gx,gz,seed_value,35)
					var choice:=Scatter.random_value(gx,gz,seed_value,36)
					var tree_kind:=Scatter.kind(biome,float(host.heat[index]),float(host.moisture[index]),choice)
					if biome in ["desert","mesa"]:
						var oasis:=false
						for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
							var x: int=c+d.x;var z: int=r+d.y
							if x>=0 and x<Grid.COLS and z>=0 and z<Grid.ROWS and host.grid[z*Grid.COLS+x].get("river",false):oasis=true;break
						tree_kind="palm" if oasis and choice<0.75 else "cactus"
					if tree_kind.is_empty():continue
					var variant_noise:=sin(p.x*12.9898+p.y*78.233)*43758.5453
					var variant:=floori((variant_noise-floorf(variant_noise))*(FORMS-.001))
					var mesh_key:=tree_kind if tree_kind=="cactus" else tree_kind+":"+str(variant)
					if not meshes.has(mesh_key):continue
					var size: float=(3.8+k*4.2)*0.45*(1.2 if forest else 1.0)/(1.25 if tree_kind=="cactus" else 1.7 if tree_kind in SLIM else 1.6 if tree_kind=="birch" else 1.45)*SCALE
					var position:=Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y),(p.y-Grid.WORLD_CENTER_Z)*SCALE)
					if position.y<=Terrain.OCEAN_Y:continue
					var model_scale: float=size if tree_kind=="cactus" else size*float(TREE_HEIGHTS[tree_kind])/float(REFERENCE_HEIGHTS[tree_kind])
					if tree_kind!="cactus":model_scale*=Scatter.cohort_scale(Scatter.stand_at(p,seed_value),Scatter.random_value(gx,gz,seed_value,89))
					var rotation:=Basis(Vector3.UP,k*6.28).scaled(Vector3.ONE*model_scale)
					var tint:=Color(TINTS[floori(Scatter.random_value(gx,gz,seed_value,37)*TINTS.size())%TINTS.size()])
					if tree_kind=="cactus":tint=Color(tint.r*2.2,tint.g*2.4,tint.b*2.0)
					sets[mesh_key].append({"transform":Transform3D(rotation,position),"color":tint})
			if not forest:continue
			# The original adds a second, larger stand on forest-biome tiles.
			var stand_spacing:=14.0
			for gz in range(floori(min_z/stand_spacing),floori((min_z+50)/stand_spacing)+1):
				for gx in range(floori(min_x/stand_spacing),floori((min_x+50)/stand_spacing)+1):
					var p:=Scatter.candidate(gx,gz,stand_spacing,seed_value,71)
					if Landforms.in_glade(p,clearings):continue
					if p.x<min_x or p.x>=min_x+50 or p.y<min_z or p.y>=min_z+50:continue
					if Scatter.random_value(gx,gz,seed_value,73)>Scatter.tree_keep(p.x,p.y,true,seed_value):continue
					if Terrain.height_at(host.world_height_samples,p.x,p.y)<2.5 or near_river(p,c,r,5.0) or near_town(p) or route_mask.near(p):continue
					var tree_kind:=Scatter.kind(biome,float(host.heat[index]),float(host.moisture[index]),Geography.noise(p.x*0.13,p.y*0.17,seed_value))
					if tree_kind.is_empty():continue
					var variant_noise:=sin(p.x*12.9898+p.y*78.233)*43758.5453
					var variant:=floori((variant_noise-floorf(variant_noise))*(FORMS-.001));var mesh_key:=tree_kind+":"+str(variant)
					if not meshes.has(mesh_key):continue
					var size: float=(5.6 if tree_kind in SLIM else 5.2 if tree_kind=="birch" else 4.6)*(0.65+Scatter.random_value(gx,gz,seed_value,74)*0.5)*SCALE
					var model_scale: float=size*float(TREE_HEIGHTS[tree_kind])/float(REFERENCE_HEIGHTS[tree_kind])
					var position:=Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y),(p.y-Grid.WORLD_CENTER_Z)*SCALE)
					if position.y<=Terrain.OCEAN_Y:continue
					var rotation:=Basis(Vector3.UP,Geography.noise(p.x*0.13,p.y*0.17,seed_value)*TAU).scaled(Vector3.ONE*model_scale)
					sets[mesh_key].append({"transform":Transform3D(rotation,position),"color":Color.WHITE})
	if initial_vision!=visibility_stamp(key):
		building_chunk=false;building_key="";camera_stamp="";return
	var root:=Node3D.new();add_child(root);chunks[key]=root;chunk_vision[key]=initial_vision
	var center:=Vector3((chunk_c*CHUNK+CHUNK/2.0-Grid.COLS/2.0)*host.CELL_SIZE,0,(chunk_r*CHUNK+CHUNK/2.0-Grid.ROWS/2.0)*host.CELL_SIZE)
	center.y=host.world_marker_height(center);root.set_meta("chunk_center",center)
	GroundView.add_world(root,host,landmarks)
	for tree_kind in sets:
		var all: Array=sets[tree_kind]
		if all.is_empty():continue
		var bands: Dictionary={0:all}
		if host.world_towns!=null and (":" in tree_kind or tree_kind in ["shrub","cactus","rock"]):
			bands={}
			for item in all:
				var at: Vector3=item.transform.origin
				var band:int=host.world_towns.tree_band(Vector2(at.x/SCALE+Grid.WORLD_CENTER_X,at.z/SCALE+Grid.WORLD_CENTER_Z))
				if not bands.has(band):bands[band]=[]
				bands[band].append(item)
		var grows:bool=":" in tree_kind
		var mixer:=RandomNumberGenerator.new();mixer.seed=hash(key+tree_kind)
		for band:int in bands:
			var instances: Array=bands[band]
			if grows:
				for i in range(instances.size()-1,0,-1):
					var other:=mixer.randi_range(0,i);var held:Variant=instances[i];instances[i]=instances[other];instances[other]=held
			var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_colors=true
			multi.mesh=meshes[tree_kind];multi.instance_count=instances.size()
			var max_height:=0.0;var unit_height:=multi.mesh.get_aabb().size.y
			for i in instances.size():
				multi.set_instance_transform(i,instances[i].transform);multi.set_instance_color(i,instances[i].color)
				if tree_kind=="caldera/0":Art.Forms.plume(root,instances[i].transform,instances[i].vent)
				max_height=maxf(max_height,instances[i].transform.basis.get_scale().y*unit_height)
			var node:=MultiMeshInstance3D.new();node.multimesh=multi
			root.add_child(node);node.set_meta("tree_key",tree_kind);node.set_meta("tree_height",max_height);tree_lod(node,center)
			if grows:
				node.material_override=map_material(str(tree_kind).get_slice(":",0))
				node.set_meta("grows",true);thin(node)
			node.set_meta("town_band",band)
			var family:=str(tree_kind).get_slice("/",0)
			if family=="pool":
				if pond_material==null:pond_material=Art.finish("pool").duplicate();pond_material.set_shader_parameter("open_light",1.0)
				node.material_override=pond_material
			# The nearest view of this map is about 21.
			if family in ["reeds","meadow","pool"]:node.set_meta("last_zoom",27.0)
			elif family=="shrub":node.set_meta("last_zoom",42.0)
			elif family in ["rock","talus"]:node.set_meta("last_zoom",46.0)
			elif grows:node.set_meta("last_zoom",92.0) # beyond this the painted woodland floor shows a wood
			show_batch(node)
	building_chunk=false;building_key=""

# Both callers first request the tile landscape, which warms the 3x3 source
# cache including falls on the far side of the current streamed tile edge.
func cascade_vistas(c:int,r:int)->Array[Vector3]:
	var glades:Array[Vector3]=[]
	for y in range(maxi(0,r-1),mini(Grid.ROWS,r+2)):
		for x in range(maxi(0,c-1),mini(Grid.COLS,c+2)):
			if not host.grid[y*Grid.COLS+x].get("river",false):continue
			for item:Dictionary in layout.sources.get(Vector2i(x,y),[]):
				if item.kind=="cascade":glades.append_array(Scatter.lip_glades(item))
	return glades

## Open country is not empty: copses stand where the detail map has its trees, on the
## same stand field, with grass between them. Mountains carry conifers up to the tree line.
const GROVES:={"grassland":[.55,1.0],"lush_river":[.50,1.0],"steppe":[.585,.85],"tundra":[.60,.7],"mountain":[.50,.9],"snow_mountain":[.56,.8],"mesa":[.64,.5]}
func add_groves(sets: Dictionary,biome: String,c: int,r: int,index: int,glades: Array) -> void:
	biome=biome.trim_prefix("coastal_")
	if not GROVES.has(biome):return
	var from:float=GROVES[biome][0];var center:=Grid.center(c,r);const STEP:=9.0
	for gz in range(floori((center.y-25)/STEP),floori((center.y+25)/STEP)+1):
		for gx in range(floori((center.x-25)/STEP),floori((center.x+25)/STEP)+1):
			var p:=Scatter.candidate(gx,gz,STEP,seed_value,811)
			if p.x<center.x-25 or p.x>=center.x+25 or p.y<center.y-25 or p.y>=center.y+25:continue
			# Wooded and open stretches take turns over several tiles.
			var region:=smoothstep(.30,.60,Scatter.value(p.x/92.0+31.7,p.y/92.0+12.9)*.7+Scatter.value(p.x/37.0+3.1,p.y/37.0+44.2)*.3)
			var share:=smoothstep(from-.06*region,from+.13-.06*region,Scatter.stand_at(p,seed_value))*float(GROVES[biome][1])*region
			var roll:=Scatter.random_value(gx,gz,seed_value,813)
			if roll>share:
				# A bush or a single tree breaks the open grass.
				if roll<.95:continue
				share=0.0
			if Landforms.in_glade(p,glades) or near_town(p) or near_river(p,c,r,4.5):continue
			plant_stand(sets,"mountain" if biome=="snow_mountain" else biome,p,1+roundi(share*(4.0+7.0*Scatter.random_value(gx,gz,seed_value,814))),2.1,index,gx*31+gz*17)

## Trees and bushes follow the water on both banks.
func add_riverside(sets: Dictionary,biome: String,c: int,r: int,index: int,glades: Array) -> void:
	biome=biome.trim_prefix("coastal_")
	if biome in ["snow","snow_mountain","mesa"]:return
	var center:=Grid.center(c,r);var tile:=Rect2(center-Vector2.ONE*25.0,Vector2.ONE*50.0)
	var chance:=.30 if biome in ["desert","tundra","mountain"] else .62
	var number:=0
	for segment:Array in river_segments(c,r):
		var a:=Vector2(float(segment[0].x),float(segment[0].z));var b:=Vector2(float(segment[1].x),float(segment[1].z))
		if a.distance_to(b)<.01 or not (tile.has_point(a) or tile.has_point(b)):continue
		var side:=(b-a).normalized().orthogonal()
		for t in maxi(1,roundi(a.distance_to(b)/6.5)):
			for s:float in [-1.0,1.0]:
				number+=1
				var key:=roundi(a.x*3.0+t*7.0+s);var other:=roundi(a.y*3.0)
				if Scatter.random_value(key,other,seed_value,821)>chance:continue
				var width:=maxf(float(segment[0].width),float(segment[1].width))
				var p:=a.lerp(b,(t+Scatter.random_value(key,other,seed_value,822))/maxf(1.0,roundf(a.distance_to(b)/6.5)))+side*s*(width+2.4+5.0*pow(Scatter.random_value(key,other,seed_value,823),1.6))
				if not tile.has_point(p) or Landforms.in_glade(p,glades) or near_town(p) or near_river(p,c,r,1.6):continue
				plant_stand(sets,"oasis" if biome=="desert" else "tundra" if biome=="tundra" else "mountain" if biome=="mountain" else "lush_river",p,1+floori(Scatter.random_value(key,other,seed_value,824)*3.0),1.7,index,key*13+other)

func plant_stand(sets: Dictionary,biome: String,middle: Vector2,count: int,gap: float,index: int,key: int) -> void:
	for j in count:
		var p:=middle+Vector2.from_angle(key*.7+j*2.4)*gap*sqrt(float(j))
		if route_mask.near(p):continue
		var y:=Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)
		var high:=Terrain.height_at(host.world_height_samples,p.x,p.y)
		if y<=Terrain.OCEAN_Y+.03 or y>2.3 or high<3.0 or high>58.0 or j>0 and near_town(p):continue
		if absf(Terrain.mesh_elevation(host.world_mesh_samples,p.x+2.0,p.y)-y)+absf(Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y+2.0)-y)>.13:continue
		var roll:=Scatter.random_value(key,j,seed_value,831);var tree:=Scatter.kind(biome,float(host.heat[index]),float(host.moisture[index]),Scatter.random_value(key,j,seed_value,832))
		if tree.is_empty():
			append_small_nature(sets,"shrub",p,(2.2+roll*2.2)*SCALE,roll*TAU,Color("b0a177"));continue
		var size:=(4.6+roll*3.6)*.54/(1.7 if tree in SLIM else 1.6 if tree=="birch" else 1.45)*SCALE*float(TREE_HEIGHTS[tree])/float(REFERENCE_HEIGHTS[tree])
		sets[tree+":"+str(floori(fposmod(roll*7.3,1.)*(FORMS-.001)))].append({"transform":Transform3D(Basis(Vector3.UP,roll*41.0).scaled(Vector3.ONE*size),Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,y,(p.y-Grid.WORLD_CENTER_Z)*SCALE)),
			"color":Color(TINTS[floori(roll*17.0)%TINTS.size()])})
	# A low fringe of bushes ties the stand to the grass.
	if count>2:
		for j in 2:append_small_nature(sets,"shrub",middle+Vector2.from_angle(key*1.3+j*2.9)*gap*(sqrt(float(count))+.6),(1.7+j*.6)*SCALE,key*.9+j,Color("c4cfaa"))

func add_small_nature(sets: Dictionary,biome: String,cell: Dictionary,center: Vector2,glades:Array=[]) -> void:
	var c:=int(cell.c);var r:=int(cell.r)
	var woods:=biome in ["forest","taiga","jungle"]
	var share:float={"forest":2.8,"jungle":3.9,"taiga":2.4,"grassland":1.8,"lush_river":2.7,"steppe":1.2,"desert":.71,"tundra":.95,"mesa":.38}.get(biome,0.)
	var nuclei:=floori(share)+int(Scatter.random_value(c,r,seed_value,712)<fposmod(share,1.0))
	for i in nuclei:
		var p:=center+Vector2(Scatter.random_value(c+i,r,seed_value,713)-.5,Scatter.random_value(c,r+i,seed_value,714)-.5)*39.
		var height:=Terrain.height_at(host.world_height_samples,p.x,p.y)
		if height<2.5 or height>45 or near_river(p,c,r,2.1) or Landforms.in_glade(p,glades):continue
		var stand:=Scatter.stand_at(p,seed_value)
		# A low shrub fringe in two or three sizes; keep the centre of open meadows free.
		if woods and (stand<.22 or stand>.69):continue
		if not woods and biome not in ["desert","tundra","mesa"] and (stand<.38 or stand>.68):continue
		var k:=Scatter.random_value(c+i,r,seed_value,715)
		var tint:=Color("b0a177") if biome in ["steppe","desert","mesa"] else Color("bcc9a4") if biome=="tundra" else Color("c4cfaa")
		var count:=3 if woods else 2 if k>.5 else 1
		for j in count:
			var offset:=Vector2.from_angle(k*TAU+j*2.39)*j*(1.1+k*.45)
			if not Landforms.in_glade(p+offset,glades):append_small_nature(sets,"shrub",p+offset,(1.8+k*2.0)*pow(.74,j)*SCALE,k*TAU+j,tint)
	var arid:=biome in ["desert","mesa","steppe","tundra"]
	var roll:=Scatter.random_value(c,r,seed_value,726)
	if roll<(0.64 if arid else .80):return
	var gradient:=Vector2(Terrain.height_at(host.world_height_samples,center.x+7,center.y)-Terrain.height_at(host.world_height_samples,center.x-7,center.y),Terrain.height_at(host.world_height_samples,center.x,center.y+7)-Terrain.height_at(host.world_height_samples,center.x,center.y-7))
	var foot:=center-gradient.normalized()*13.0
	if gradient.length()<2.7 and not arid:return
	if Terrain.height_at(host.world_height_samples,foot.x,foot.y)<3.0:return
	for j in (3 if gradient.length()>3.5 else 1):
		var p:=foot+Vector2.from_angle(roll*22.+j*2.4)*j*1.6
		if not Landforms.in_glade(p,glades) and not near_river(p,c,r,1.2):append_small_nature(sets,"rock",p,(4.0+roll*.75)*pow(.65,j)*SCALE,roll*TAU+j,Color("dedac9"))

func append_small_nature(sets: Dictionary,kind: String,p: Vector2,model_scale: float,rotation: float,tint: Color) -> void:
	# The stored colours are nearly black under the open light of the map.
	var lift:=1.12 if kind=="rock" else 1.9
	tint=Color(tint.r*lift,tint.g*lift,tint.b*lift)
	if not sets.has(kind) or near_town(p) or route_mask.near(p):return
	var position:=Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y),(p.y-Grid.WORLD_CENTER_Z)*SCALE)
	# No bush grows on the snow of the peaks.
	if kind=="shrub" and position.y>2.2:return
	sets[kind].append({"transform":Transform3D(Basis(Vector3.UP,rotation).scaled(Vector3.ONE*model_scale),position),"color":tint})

func visible_parts(c:int,r:int) -> Array:
	ensure_towns()
	var result:Array=[]
	for item:Dictionary in layout.for_tile(host,c,r):
		Aside.breathe()
		var p:Vector2=item.at
		if item.kind=="outcrop" and item.setting in ["terrace","gorge"]:continue
		# Rocks of the old shoreline would stand in the open mouth of a river.
		if Terrain.mouths!=null and item.kind in ["outcrop","sea_arch","rock","talus"] and Terrain.mouths.freshness(p.x,p.y)>.18:continue
		if item.kind=="pool" and occupied_pool(item):continue
		if item.kind in ["rock","talus"]:
			var spread:=maxf(item.size.x,item.size.z)*.74
			if item.get("setting","")!="coast" and near_river(p,c,r,spread*.66):continue
			var occupied:=route_mask.near(p)
			for angle in [0.,PI*.5,PI,PI*1.5]:
				if occupied:break
				var reach:=p+Vector2.from_angle(angle)*spread
				occupied=route_mask.near(reach) or near_town(reach)
			if occupied:continue
		if not near_town(p) and (item.get("setting","")=="coast" or Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)>0.025):
			result.append(item)
	var cell:Dictionary=host.grid[r*Grid.COLS+c]
	for item:Dictionary in Landforms.Atlas.features(cell,int(host.game.seed)):
		var p:Vector2=item.at
		var ground:=Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)
		if item.kind=="coral":
			if ground<Terrain.OCEAN_Y:result.append(item)
			continue
		if ground<=Terrain.OCEAN_Y or near_town(p) or route_mask.near(p):continue
		if near_river(p,c,r,float(item.size.x)*.46):continue
		var occupied:=false
		for i in 6:
			var edge:=p+Vector2.from_angle(TAU*i/6.)*float(item.size.x)*.52
			if near_town(edge) or route_mask.near(edge):
				occupied=true;break
		if not occupied:result.append(item)
	return result

static func pool_footprint(item:Dictionary)->PackedVector2Array:
	# Match the irregular mesh bank, not merely its centre or a broad tile ban.
	var polygon:=PackedVector2Array()
	for i in 48:
		var bank:=Art.bank(TAU*float(i)/48.,int(item.variant))
		polygon.append(Vector2(bank.x*float(item.size.x),bank.z*float(item.size.z)).rotated(-float(item.yaw))+Vector2(item.at))
	return polygon

static func pool_overlaps(polygon:PackedVector2Array,point:Vector2,radius:float)->bool:
	if Geometry2D.is_point_in_polygon(point,polygon):return true
	for i in polygon.size():
		if Geometry2D.get_closest_point_to_segment(point,polygon[i],polygon[(i+1)%polygon.size()]).distance_squared_to(point)<radius*radius:return true
	return false

static func pool_covers_buildings(polygon:PackedVector2Array,origin:Vector2,buildings:Array)->bool:
	for building:Dictionary in buildings:
		if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
		var size:Variant=Navigation.clearance(building)
		if building.type=="field":size={"rx":float(building.get("width",16))*.5,"rz":float(building.get("depth",16))*.5}
		if size==null:continue
		var center:=origin+Vector2(building.x,building.z)/Landforms.DETAIL_XZ
		var half:=Vector2(float(size.rx)+.5,float(size.rz)+.5)/Landforms.DETAIL_XZ
		var plot:=PackedVector2Array([center-half,center+Vector2(half.x,-half.y),center+half,center+Vector2(-half.x,half.y)])
		if not Geometry2D.intersect_polygons(polygon,plot).is_empty():return true
	return false

func occupied_pool(item:Dictionary)->bool:
	var polygon:=pool_footprint(item)
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for point:Vector2 in polygon:bounds=bounds.expand(point)
	var min_c:=floori((bounds.position.x-Grid.ORIGIN_X)/50.);var max_c:=floori((bounds.end.x-Grid.ORIGIN_X)/50.)
	var min_r:=floori((bounds.position.y-Grid.ORIGIN_Z)/50.);var max_r:=floori((bounds.end.y-Grid.ORIGIN_Z)/50.)
	# These are decorative water overlays, absent from river/coast navigation.
	# Suppress only an overlay that would cover an established settlement lane.
	for city:Dictionary in host.game.get("cities",[]):
		var contexts:Array=[city];contexts.append_array(city.get("districts",{}).values())
		for context:Dictionary in contexts:
			if int(context.c)<min_c or int(context.c)>max_c or int(context.r)<min_r or int(context.r)>max_r:continue
			var origin:=Grid.center(int(context.c),int(context.r))
			if pool_covers_buildings(polygon,origin,context.economy.buildings):return true
			var key:=str(int(context.id))+(":"+str(int(context.c))+":"+str(int(context.r)) if context.has("districtOf") else "")
			var runtime:Dictionary=host.city_runtimes.get(key,{})
			var nav:Variant=runtime.get("nav")
			if nav==null:continue
			Aside.breathe()
			for cell in nav.heat:
				var index:=int(cell)
				if index<0 or index>=nav.mask.size() or nav.mask[index]==0 or nav.road_strength(index)<4.:continue
				var local:Dictionary=nav.point(index);var point:=origin+Vector2(local.x,local.z)/Landforms.DETAIL_XZ
				if bounds.grow(.35).has_point(point) and pool_overlaps(polygon,point,.35):return true
	for village:Dictionary in host.game.get("landmarks",[]):
		if village.get("kind")!="village" or int(village.c)<min_c or int(village.c)>max_c or int(village.r)<min_r or int(village.r)>max_r:continue
		if pool_covers_buildings(polygon,Grid.center(int(village.c),int(village.r)),Discoveries.village_layout(village)):return true
	return false

func add_landscape(sets:Dictionary,c:int,r:int) -> void:
	for item:Dictionary in visible_parts(c,r):
		var p:Vector2=item.at
		var size:Vector3=item.size*SCALE
		var frame:=Basis(Vector3.UP,item.yaw).scaled_local(size)
		var y:=Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)
		if item.kind=="coral":y=Terrain.OCEAN_Y
		elif item.kind=="outcrop":
			var ah:=Terrain.mesh_elevation(host.world_base_mesh_samples,item.a.x,item.a.y)
			var bh:=Terrain.mesh_elevation(host.world_base_mesh_samples,item.b.x,item.b.y)
			var ridge:=ridge_transform(item,Vector2.ONE*SCALE,SCALE,ah,bh)
			frame=ridge.basis;y=ridge.origin.y
		elif item.kind=="sea_arch":
			y=Terrain.mesh_elevation(host.world_base_mesh_samples,p.x,p.y)
		elif item.kind=="cascade":
			var stream:Vector2=item.stream
			y=Terrain.mesh_elevation(host.world_mesh_samples,stream.x,stream.y)+.095
		elif item.kind=="pool":
			var slope:=Vector2(Terrain.mesh_elevation(host.world_mesh_samples,p.x+1,p.y)-Terrain.mesh_elevation(host.world_mesh_samples,p.x-1,p.y),Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y+1)-Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y-1))/(2*SCALE)
			frame.x.y=slope.dot(Vector2(frame.x.x,frame.x.z));frame.z.y=slope.dot(Vector2(frame.z.x,frame.z.z))
			y+=0.012
		var pos:=Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,y,(p.y-Grid.WORLD_CENTER_Z)*SCALE)
		var placement:={"transform":Transform3D(frame,pos),"color":Color.WHITE}
		if item.kind=="caldera":placement.vent=host.grid[r*Grid.COLS+c]
		sets["%s/%d" % [item.kind,item.variant]].append(placement)

# The preview tiles and the active tile use the same local origin and batches.
func add_detail_landforms(parent:Node3D,c:int,r:int,heights:Array,visual:PackedVector4Array) -> void:
	var center:=Grid.center(c,r)
	var batches:Dictionary={}
	var shaped_pools:Dictionary={}
	var footprints:Array=[]
	var bed:=PackedVector4Array()
	for item:Dictionary in visible_parts(c,r):
		var p:Vector2=item.at
		var local:Vector2=(p-center)*Landforms.DETAIL_XZ
		var key:="%s/%d" % [item.kind,item.variant]
		var size:Vector3=item.size
		var frame:=Basis.from_scale(Vector3(4.5,1.0,3.9))*Basis(Vector3.UP,item.yaw).scaled_local(size)
		var y:=LocalTerrain.visual_rendered_height(heights,visual,local.x,local.y)
		if bed.is_empty() and item.kind in ["outcrop","sea_arch"]:
			bed=host.detail_visual_for(c,r,true)
		if item.kind=="outcrop":
			var ah:=detail_ground_at(item.a,center,heights,bed)
			var bh:=detail_ground_at(item.b,center,heights,bed)
			var ridge:=ridge_transform(item,Landforms.DETAIL_XZ,3.8,ah,bh)
			frame=ridge.basis;y=ridge.origin.y
		elif item.kind=="talus" or item.kind in Art.Forms.KINDS:
			frame.y.y=size.y*3.8
			if item.kind=="coral":y=0.
		elif item.kind=="sea_arch":
			y=detail_ground_at(p,center,heights,bed)
			frame.y.y=size.y*3.8
		elif item.kind=="cascade":
			frame.y.y=size.y*3.8
			y=stream_level(item.stream,item.water_width)+.12
			if item.get("spring",false):
				var ground_at:=func(point:Vector3) -> float:
					var atlas:=center+Vector2(point.x,point.z)/Landforms.DETAIL_XZ
					return detail_ground_at(atlas,center,heights,visual,false)
				var headwater:=MeshInstance3D.new()
				headwater.name="CascadeHeadwater"
				headwater.mesh=Art.spring_stream(Transform3D(frame,Vector3(local.x,y,local.y)),ground_at,DetailLandscape.river_material())
				parent.add_child(headwater)
		elif item.kind=="pool":
			key+="/%d" % shaped_pools.size()
			shaped_pools[key]=fit_pool(Art.make("pool",item.variant,true),frame,local,y,center,heights,visual)
			frame=Basis.IDENTITY
			y+=.095
			footprints.append({"position":local,"size":Vector2(size.x,size.z),"yaw":item.yaw})
		if not batches.has(key):batches[key]=[]
		batches[key].append(Transform3D(frame,Vector3(local.x,y,local.y)))
		if item.kind=="caldera":Art.Forms.plume(parent,batches[key].back(),host.grid[r*Grid.COLS+c])
	parent.set_meta("wetland_footprints",footprints)
	grounds.host=host
	GroundView.lay(parent,host,Vector2i(c,r),heights,visual)
	parent.set_meta("waterfall_lip_glades",cascade_vistas(c,r))
	for key:String in batches:
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=shaped_pools[key] if shaped_pools.has(key) else GroundView.Art.mesh("boulder",int(key.get_slice("/",1)),false,false) if key.begins_with("rock/") else Art.make(key.get_slice("/",0),int(key.get_slice("/",1)),true)
		multi.instance_count=batches[key].size()
		for i in multi.instance_count:multi.set_instance_transform(i,batches[key][i])
		var node:=MultiMeshInstance3D.new();node.name="Landform_"+key.replace("/","_")
		node.set_meta("landform_key",key.get_slice("/",0)+"/"+key.get_slice("/",1))
		node.multimesh=multi;parent.add_child(node)

func stream_level(p:Vector2,width:float) -> float:
	var bed:=maxf(.86,Visual.smooth_atlas(host.world_height_samples,p.x,p.y)-(2.4+minf(2.1,width*.20)))
	var level:=lerpf(.78,bed,Visual.smooth((Visual.atlas(host.world_height_samples,p.x,p.y)-.30)/3.7))
	return (level-.7)*.30+.01

## Rocks and pools that reach over a border lie on the ground of the next tile as well.
func prepare(c:int,r:int) -> void:
	for item:Dictionary in visible_parts(c,r):
		Aside.breathe()
		if item.kind not in ["outcrop","sea_arch","cascade","pool"]:continue
		var points:=[item.at]
		if item.kind=="outcrop":points.append_array([item.a,item.b])
		var reach:=maxf(float(item.size.x),float(item.size.z))*1.05
		for d:Vector2 in [Vector2(reach,0),Vector2(-reach,0),Vector2(0,reach),Vector2(0,-reach)]:points.append(item.at+d)
		for point:Vector2 in points:
			var tile:Variant=Grid.cell_at(point.x,point.y)
			if tile!=null and (tile.x!=c or tile.y!=r):host.detail_visual_for(tile.x,tile.y);heights_beside(Vector2i(tile))

# Project each ring onto the actual detail terrain, even when its bank enters
# the next streamed tile. UVs retain the pigment and the soft muddy fringe.
func fit_pool(source:ArrayMesh,frame:Basis,local:Vector2,ground:float,center:Vector2,heights:Array,visual:PackedVector4Array) -> ArrayMesh:
	var arrays:=source.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var sampled:Dictionary={}
	var neighbours:Dictionary={}
	for i in vertices.size():
		var vertex:=frame*vertices[i]
		var point:=local+Vector2(vertex.x,vertex.z)
		if not sampled.has(point):
			var value:=LocalTerrain.visual_rendered_height(heights,visual,point.x,point.y)
			if absf(point.x)>112.5 or absf(point.y)>97.5:
				var atlas:=center+point/Landforms.DETAIL_XZ
				var tile:Variant=Grid.cell_at(atlas.x,atlas.y)
				if tile!=null:
					if not neighbours.has(tile):neighbours[tile]=[LocalTerrain.tile_heights(host.grid,tile.x,tile.y),host.detail_visual_for(tile.x,tile.y)]
					var relative:Vector2=(atlas-Grid.center(tile.x,tile.y))*Landforms.DETAIL_XZ
					value=LocalTerrain.visual_rendered_height(neighbours[tile][0],neighbours[tile][1],relative.x,relative.y)
			sampled[point]=value-ground
		vertex.y=sampled[point];vertices[i]=vertex
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh

# Local z=-1 and z=1 map to the two shared crest points. Across is fixed for
# the whole ridge, so both faces and the turf cap meet at every tile boundary.
func ridge_transform(item:Dictionary,xz:Vector2,y_scale:float,ah:float,bh:float) -> Transform3D:
	var across:Vector2=item.across*xz*float(item.size.x)
	var span:Vector2=(item.b-item.a)*xz*.5
	var start_y:=ah+float(item.crest_a)*y_scale
	var end_y:=bh+float(item.crest_b)*y_scale
	var basis:=Basis(Vector3(across.x,0,across.y),Vector3.UP*float(item.size.y)*y_scale,Vector3(span.x,(end_y-start_y)*.5,span.y))
	return Transform3D(basis,Vector3.UP*(start_y+end_y)*.5)

## A field that reaches over a border asks for the same few tiles thousands of times.
var beside:={}
var beside_grid:=0
func heights_beside(tile:Vector2i) -> Array:
	var stamp:=hash([host.game.seed,host.game.get("terrainRevision",0)])
	if stamp!=beside_grid or beside.size()>24:beside.clear();beside_grid=stamp
	if not beside.has(tile):beside[tile]=LocalTerrain.tile_heights(host.grid,tile.x,tile.y)
	return beside[tile]

func detail_ground_at(at:Vector2,center:Vector2,heights:Array,visual:PackedVector4Array,bedrock:=true) -> float:
	var p:Vector2=(at-center)*Landforms.DETAIL_XZ
	if absf(p.x)>112.5 or absf(p.y)>97.5:
		var tile:Variant=Grid.cell_at(at.x,at.y)
		if tile!=null:
			p=(at-Grid.center(tile.x,tile.y))*Landforms.DETAIL_XZ
			heights=heights_beside(tile)
			visual=host.detail_visual_for(tile.x,tile.y,bedrock)
	return LocalTerrain.visual_rendered_height(heights,visual,p.x,p.y)
