class_name DetailForestFill
extends RefCounted

# The V346 detail forest uses a single jittered lattice. Extra trees belong to
# their nearest resource tree, so felling that resource also clears the canopy.
const Forest=preload("res://scripts/forest_scatter.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const HALF_X:=112.5
const HALF_Z:=97.5
const BIN_SIZE:=16.0

# A trip two tiles out to sea retires the original shore from the 3x3 scene.
# Keep a few finished natural woods on the host. This holds only value data,
# never live game dictionaries, meshes or nodes from the previous scene.
const RECENT_LIMIT:=4
const RECENT:=&"_recent_detail_woods"

static func landscape_key(view:Node,host:Node)->Array:
	if view.tree_indices.is_empty() or not view.get_meta("camps",[]).is_empty():return []
	var context:=str(view.get_meta("detail_context",""))
	if context.begins_with("city:"):
		# Surveying a tile inside your borders gives it a virtual hall. The
		# model is still woodland, until a physical structure is built there.
		var district:Variant=preload("res://scripts/district_context.gd").at_city(host.game.get("cities",[]),view.tree_cell)
		if district==null or not district.has("districtOf"):return []
		for building:Dictionary in district.economy.buildings:
			if not building.get("virtual",false):return []
	elif context!="landscape":return []
	for building:Dictionary in view.tree_sync_buildings:
		if not building.get("virtual",false):return []
	var trees:=[]
	for resource:Dictionary in view.resources:
		if resource.kind!="tree":continue
		# Sapling transforms depend on the simulation clock.
		if resource.has("plantedAt") or resource.has("matureAt"):return []
		var cleared:=bool(resource.get("cleared",false))
		trees.append([resource.id,resource.x,resource.z,resource.get("removed",false),
			cleared,not cleared and float(resource.get("amount",0))>0.])
	return [view.tree_seed,view.tree_biome,view.tree_temperature,view.tree_moisture,view.tree_river,
		host.game.get("terrainRevision",0),host.game.get("roadRevision",0),
		hash([view.heights,view.visual_heights,view.river_segments,view.landscape_glades,
			view.get_meta("wetland_footprints",[]),view.tree_companions,view.tree_indices,trees])]

static func remember(view:Node,host:Node)->void:
	if host==null or host.detail_root!=view or view.tree_transforms.is_empty():return
	var key:=landscape_key(view,host)
	if key.is_empty():return
	var recent:Dictionary=host.get_meta(RECENT,{})
	recent.erase(view.tree_cell)
	if recent.size()>=RECENT_LIMIT:recent.erase(recent.keys()[0])
	var fill:=[]
	for entry:Dictionary in view.fill_trees:
		var saved:=entry.duplicate()
		saved.owner=entry.owner.id
		fill.append(saved)
	recent[view.tree_cell]={"key":key,"fill":fill,"counts":view.tree_counts.duplicate(),
		"transforms":view.tree_transforms.duplicate(true),"rooted":view.rooted_tree_stamp}
	host.set_meta(RECENT,recent)

static func restore(view:Node,host:Node)->bool:
	if host==null or not host.has_meta(RECENT):return false
	var recent:Dictionary=host.get_meta(RECENT)
	if not recent.has(view.tree_cell):return false
	var saved:Dictionary=recent[view.tree_cell]
	if saved.key!=landscape_key(view,host):return false
	var owners:={}
	for resource:Dictionary in view.resources:
		if resource.kind=="tree":owners[resource.id]=resource
	for entry:Dictionary in saved.fill:
		var live:=entry.duplicate()
		live.owner=owners[entry.owner]
		view.fill_trees.append(live)
	view.tree_counts=saved.counts.duplicate()
	view.tree_transforms=saved.transforms.duplicate(true)
	view.rooted_tree_stamp=saved.rooted
	return true

var bins: Dictionary={}
var rows: Array=[]
var heights: Array=[]
var visual_heights:=PackedVector4Array()
var river_segments: Array=[]
var origin:=Vector2.ZERO
var spacing:=5.0
var seed:=0
var woodland:=false
var radius:=36.0
var separation_sq:=12.96
var spread:=3
var min_gx:=0
var max_gx:=0
var max_gz:=0
var gx:=0
var gz:=0
var done:=false

func setup(cell: Vector2i,world_seed: int,forest: bool,resources: Array,terrain_heights: Array,rivers: Array,visual:=PackedVector4Array()) -> void:
	woodland=forest
	seed=world_seed;heights=terrain_heights;visual_heights=visual;river_segments=rivers
	spacing=5.0 if forest else 7.0;radius=36.0 if forest else 24.0
	separation_sq=pow(3.6 if forest else 4.6,2);spread=ceili(radius/BIN_SIZE)
	origin=Vector2(cell.x*225.0,cell.y*195.0)
	for resource in resources:
		# Cleared shore slots start with a placeholder amount, zeroed on the
		# first economy tick. Neither is a forest anchor. Real stumps still
		# reserve their surroundings until the felled tree grows back.
		if resource.get("kind","")!="tree" or resource.get("cleared",false):continue
		note(float(resource.x),float(resource.z),resource)
		if forest:
			var value:=sin(float(resource.id)*127.1+cell.x*19.7+cell.y*83.1)*43758.5453
			var angle:=(value-floorf(value))*TAU
			var x:=float(resource.x)+cos(angle)*4.2;var z:=float(resource.z)+sin(angle)*4.2
			if absf(x)<=HALF_X-3 and absf(z)<=HALF_Z-3 and absf(z)>=18:note(x,z,resource)
	if bins.is_empty():done=true;return
	min_gx=floori((origin.x-HALF_X)/spacing);max_gx=floori((origin.x+HALF_X)/spacing)
	gx=min_gx;gz=floori((origin.y-HALF_Z)/spacing);max_gz=floori((origin.y+HALF_Z)/spacing)

func note(x: float,z: float,owner: Variant=null) -> void:
	var key:=Vector2i(floori(x/BIN_SIZE),floori(z/BIN_SIZE))
	if not bins.has(key):bins[key]=[]
	bins[key].append({"x":x,"z":z,"owner":owner})

func step(limit: int=48) -> void:
	if done:return
	for unused in limit:
		if gz>max_gz:done=true;return
		var cell_x:=gx;var cell_z:=gz
		gx+=1
		if gx>max_gx:gx=min_gx;gz+=1
		# Keep lattice coordinates in double precision before subtracting the
		# tile origin; Vector2 would round away metres at distant map tiles.
		var x: float=(float(cell_x)+0.12+0.76*Forest.random_value(cell_x,cell_z,seed,346))*spacing-float(origin.x)
		var z: float=(float(cell_z)+0.12+0.76*Forest.random_value(cell_x,cell_z,seed,347))*spacing-float(origin.y)
		if x < -HALF_X or x >= HALF_X or z < -HALF_Z or z >= HALF_Z:continue
		var canopy:=Forest.canopy(origin.x+x,origin.y+z,seed)
		var density:=smoothstep(0.28,0.57,canopy) if woodland else smoothstep(0.42,0.70,canopy)
		if Forest.random_value(cell_x,cell_z,seed,351)>density:continue
		var cx:=floori(x/BIN_SIZE);var cz:=floori(z/BIN_SIZE)
		var owner: Variant=null;var closest:=radius*radius;var blocked:=false
		for j in range(-spread,spread+1):
			if blocked:break
			for i in range(-spread,spread+1):
				for other in bins.get(Vector2i(cx+i,cz+j),[]):
					var distance:=pow(float(other.x)-x,2)+pow(float(other.z)-z,2)
					if distance<separation_sq:blocked=true;break
					if other.owner!=null and distance<closest:owner=other.owner;closest=distance
				if blocked:break
		if blocked or owner==null:continue
		var y:=Terrain.visual_rendered_height(heights,visual_heights,x,z)
		if y<0.5 or Landscape.near_water(Vector2(x,z),river_segments,1.55,2.0):continue
		var id:=floori(Forest.random_value(cell_x,cell_z,seed,348)*1000000.0)
		var scale:=Forest.cohort_scale(canopy,Forest.random_value(cell_x,cell_z,seed,349))
		rows.append({"x":x,"y":y,"z":z,"id":id,"owner":owner,"scale":scale})
		note(x,z)
