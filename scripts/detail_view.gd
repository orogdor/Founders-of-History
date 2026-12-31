extends Node3D
const Aside=preload("res://scripts/aside.gd")
const RockKit:=preload("res://scripts/rock_kit.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const Terrain = preload("res://scripts/detail_terrain.gd")
const RiverCrossing = preload("res://scripts/period_river_crossing.gd")
const Landscape = preload("res://scripts/detail_landscape.gd")
const GroundMaterial = preload("res://scripts/detail_ground_material.gd")
const DetailOcean = preload("res://scripts/detail_ocean.gd")
const Dressing = preload("res://scripts/rampart_dressing.gd")
const GateWatch = preload("res://scripts/gate_watch.gd")
const GroundBlend = preload("res://scripts/house_ground_blend.gd")
const GroundCover = preload("res://scripts/detail_ground_cover.gd")
const FieldTerrain = preload("res://scripts/field_terrain.gd")
const Fauna=preload("res://scripts/atlas_fauna.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const Beasts=preload("res://scripts/beasts.gd")
const WildlifeMotion = preload("res://scripts/wildlife_motion.gd")
const VillageLife = preload("res://scripts/village_life.gd")
const CityLights = preload("res://scripts/detail_lights.gd")
const ContactShades = preload("res://scripts/detail_contact_shades.gd")
const CultureVenues = preload("res://scripts/culture_venues.gd")
const Fortifications = preload("res://scripts/fortification_profile.gd")
const Equipment = preload("res://scripts/human_equipment.gd")
const Motion = preload("res://scripts/human_motion.gd")
const WorkshopMotion = preload("res://scripts/workshop_motion.gd")
const Humans = preload("res://scripts/human_factory.gd")
const Forest = preload("res://scripts/forest_scatter.gd")
const PaintedTrees = preload("res://scripts/painted_tree_models.gd")
const Plantation = preload("res://scripts/plantation.gd")
const ForestFill = preload("res://scripts/detail_forest_fill.gd")
const VisualRiver=preload("res://scripts/visual_river.gd")
const HUMAN = preload("res://assets/people/human_far.glb")
const OAK = preload("res://assets/world/oak_high.glb")
const PINE = preload("res://assets/world/pine_high.glb")
const PALM = preload("res://assets/world/palm_high.glb")
const ROCK = preload("res://assets/world/rock_high.glb")
const HousePlanModel=preload("res://scripts/house_plan_model.gd")
const Period = preload("res://scripts/house_period_styles.gd")
const PeriodVapor=preload("res://scripts/period_vapor.gd")
const HOUSE_DESIGNS = preload("res://data/house_default_designs.json")
const MODEL_FITS = preload("res://data/building_fits.json")
const PaintedMaterials = preload("res://scripts/painted_building_materials.gd")
const BUILD_RULES = preload("res://data/build_rules.json")
const EconomyData=preload("res://data/economy.json")
const EconomyRulesScript=preload("res://scripts/economy_rules.gd")
var heights: Array = []
var visual_heights:=PackedVector4Array()
var resources: Array = []
var world_data: Dictionary = {}
var person: Node3D
const TREE_REFERENCE_HEIGHTS=PaintedTrees.HEIGHTS
const DETAIL_TREE_HEIGHTS := {"oak":11.2,"lime":12.0,"birch":12.4,"maple":11.4,"willow":9.8,"olive":6.4,"fig":15.0,"pine":13.6,"spruce":13.4,"cypress":11.8,"palm":10.8}
const TREE_DETAIL_LEVELS := ["far", "mid", "near", "close"]
## Height on the screen where the next tier begins, and where it ends again.
const TREE_TIERS := [[34.0,29.0],[128.0,112.0],[520.0,455.0]]
const TREE_HIDDEN := 255
const HIDDEN_TREE_TRANSFORM := Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.ZERO)
var tree_transforms: Dictionary={}
var tree_instances: Dictionary={}
var tree_lod_levels: Dictionary={}
var tree_lod_dirty:=true
var tree_lod_timer:=0.0
var tree_lod_camera:=Vector3(INF,INF,INF)
var tree_lod_view_height:=0.0
const Feedback=preload("res://scripts/detail_feedback.gd")
var last_felling: Dictionary={}
var tree_groups: Dictionary={}
var tree_companions: Dictionary={}
var tree_cell:=Vector2i.ZERO
var tree_counts: Dictionary={}
var tree_biome: String="forest"
var tree_river:=false
var tree_mountain:=false
var near_sea:=false
var tree_seed:=0
var river_segments: Array=[]
var ground_cover: Node3D
var village_life: Node3D
const CivicScene=preload("res://scripts/civic_scene.gd")
var commons:CivicScene
var city_lights: Node3D
var visual_period:=0
var tree_temperature:=0.5
var tree_moisture:=0.5
## Bushes and herbs load while the world is being made, so that the first tile opens at once.
const UNDERGROWTH:=["hazel","hawthorn","rose","bilberry","juniper","broom","oleander","sage","saltbush","broadleaf","fern","palmetto","nettle","tea"]
static var nature_assets: Dictionary={}
static var nature_requests: Dictionary={}
var pending_nature: Dictionary={}
var tree_pending:=false
var rooted_tree_stamp:=0
var tree_sync_time:=0.0
var tree_sync_buildings: Array=[]
var landscape_glades:Array=[]
var forest_fill: RefCounted
var forest_task: int=-1
var initial_canopy:=true
var restored_canopy:=false
var primary_trees_shown:=false
var fill_trees: Array=[]
var fill_stamp: String=""
var visible_tree_ids: Array = []
var tree_indices: Dictionary = {}
var visible_animals: Dictionary = {}
var wildlife_motion=WildlifeMotion.new()
var berry_models: Dictionary = {}
var nature_lod_timer:=0.0
const AtlasArt=preload("res://scripts/world_nature_meshes.gd")
var excavations:Dictionary={}
var battlefield:MultiMeshInstance3D
var trace_stamp:=-1
var deposit_models: Dictionary = {}
var fish_models: Dictionary={}
const HabitatFauna=preload("res://scripts/habitat_fauna.gd")
var feeding_birds: Array[Dictionary]=[]
var fish_cell: Dictionary={}
var bank_animal:Node3D
var foraging_seal:Node3D
var people_spacing := preload("res://scripts/person_spacing.gd").new()
var worker_models: Dictionary = {}
var worker_motions: Dictionary = {}
var field_shift_start:Dictionary={}
static var vertex_materials: Dictionary = {}
static var baked_buildings: Dictionary = {}
var vertex_color_surfaces: Dictionary = {}
var building_root: Node3D
const Foundation=preload("res://scripts/house_foundation.gd")
var foundation_surfaces:Dictionary={}
var foundation_sites:Dictionary={}
var stair_surfaces: Dictionary={}
var timber_tower_sites: Dictionary={}
var yard_collision:Dictionary={}
var ramparts:=preload("res://scripts/tower_walkways.gd").new()

func timber_tower_at(point: Vector2,margin:=0.0) -> Dictionary:
	for site: Dictionary in timber_tower_sites.values():
		var model: Node3D=site.model
		if not is_instance_valid(model) or model.is_queued_for_deletion():continue
		var local:=model.transform.affine_inverse()*Vector3(point.x,0.0,point.y)
		var base: Vector2=site.layout.base
		if absf(local.x)<=base.x+margin and absf(local.z)<=base.y+margin:
			return site
	return {}

func register_stair_surfaces(model: Node3D) -> void:
	Foundation.register(model,foundation_surfaces)
	for pattern in ["SecondFloorStair*","DefenseStairTread*"]:
		for node: MeshInstance3D in model.find_children(pattern,"MeshInstance3D",true,false):
			if node.mesh==null:continue
			var pose:=node.global_transform
			var box:=node.mesh.get_aabb()
			var world_box:=pose*box
			var first:=Vector2i((Vector2(world_box.position.x,world_box.position.z)/3.0).floor())
			var last:=Vector2i((Vector2(world_box.end.x,world_box.end.z)/3.0).floor())
			var tread:=[box,pose.affine_inverse(),world_box.end.y]
			for z in range(first.y,last.y+1):
				for x in range(first.x,last.x+1):
					var key:=Vector2i(x,z)
					if not stair_surfaces.has(key):stair_surfaces[key]=[]
					stair_surfaces[key].append(tread)

func step_support(x: float,z: float,body_y: float) -> float:
	var y:=display_height(x,z)
	if commons!=null and commons.ground!=null:y=commons.floor_at(Vector2(x,z),y)
	var key:=Vector2i((Vector2(x,z)/3.0).floor())
	for row:Array in foundation_surfaces.get(key,[]):
		var top:float=row[1]
		if top>y and Geometry2D.is_point_in_polygon(Vector2(x,z),row[0]):y=top
	for tread: Array in stair_surfaces.get(key,[]):
		var height: float=tread[2]
		if height<=y or height>maxf(y,body_y)+0.32:continue
		var p: Vector3=tread[1]*Vector3(x,height,z)
		var box: AABB=tread[0]
		if p.x>=box.position.x and p.x<=box.end.x and p.z>=box.position.z and p.z<=box.end.z:
			y=height
	return y
var period_building_ground: Array[PackedVector2Array] = []
var neighbourhoods: Array[Dictionary]=[]
var street_frontages: Array = []
var street_fields: Array = []
var street_walls: Array = []
var street_center := Vector2.ZERO
var river_crossings: Array[Node] = []
const EarlyBuild=preload("res://scripts/early_house_build.gd")
var construction_models: Array=[]
var field_meshes:Dictionary={}
const WorkshopDrives=preload("res://scripts/workshop_drives.gd")
var workshop_drives:=WorkshopDrives.new()
var workshop_stages: Dictionary={}
var hall_model: Node3D
var builder_person: Node3D
var builder_people: Array[Node3D]=[]
var builder_motions: Array=[]
var builder_keys:Array[String]=[]
var local_estuaries:Array=[]
var trainer_person: Node3D
var trainer_motion=Motion.new()
var person_motion=Motion.new()
var builder_motion=Motion.new()

func build(cells: Array, c: int, r: int, terrain_color: Color, biome: String, seed: int, core_forest: bool, source_world: Dictionary, temperature:=0.5, moisture:=0.5,world_heights:=PackedFloat32Array(),river_graph: Dictionary={}) -> void:
	field_meshes.clear()
	heights = Terrain.tile_heights(cells,c,r)
	world_data = source_world
	tree_biome=biome;tree_temperature=temperature;tree_moisture=moisture;tree_cell=Vector2i(c,r);tree_river=bool(cells[r*Terrain.Grid.COLS+c].get("river",false))
	tree_mountain=bool(cells[r*Terrain.Grid.COLS+c].get("mountain",false));tree_seed=seed
	resources = world_data.resources
	fish_cell=cells[r*Terrain.Grid.COLS+c]
	var instance := MeshInstance3D.new()
	var cache_host:=get_parent()
	if world_heights.size()==cells.size():
		visual_heights=cache_host.detail_visual_for(c,r) if cache_host!=null and cache_host.has_method("detail_visual_for") else VisualRiver.color_heights(cells,world_heights,c,r,seed,river_graph)
	else:visual_heights=PackedVector4Array()
	instance.mesh=cache_host.detail_mesh_for(c,r,heights,visual_heights) if cache_host!=null and cache_host.has_method("detail_mesh_for") else Terrain.build_mesh(heights,Vector2.ZERO,visual_heights)
	instance.name="TileGround"
	GroundMaterial.attach(instance,terrain_color,1.0 if core_forest else 0.0,Vector2i(c,r))
	if cache_host!=null and cache_host.has_method("terrain_color") and cache_host.has_method("is_forest_core"):
		GroundMaterial.blend_neighbours(instance,cache_host,cells,Vector2i(c,r),terrain_color,1.0 if core_forest else 0.0)
	add_child(instance)
	local_estuaries=preload("res://scripts/world_rivers.gd").marine_outlets(cells,world_heights,c,r,river_graph)
	var sea:ShaderMaterial=cache_host.detail_ocean_for(c,r,heights,visual_heights) if cache_host!=null and cache_host.has_method("detail_ocean_for") else DetailOcean.make_material(heights,visual_heights,Grid.center(c,r),local_estuaries)
	DetailOcean.add_surface(self,sea)
	var host:=get_parent()
	river_segments=host.detail_landscape_for(self,c,r,heights,visual_heights) if host!=null and host.has_method("detail_landscape_for") else Landscape.build(self,cells,c,r,heights,seed,world_heights,river_graph,true,visual_heights)
	river_crossings=find_children("BridgeCrossing*","Node3D",true,false)
	ensure_detail_person()
	landscape_glades=preload("res://scripts/landform_layout.gd").glades(cells,c,r,seed)
	landscape_glades.append_array(get_meta("waterfall_lip_glades",[]))
	if host!=null and host.has_method("detail_landscape_for"):landscape_glades.append_array(host.fantasy_sites.glades(Vector2i(c,r)))
	if host!=null and host.has_method("detail_landscape_for"):landscape_glades.append_array(host.mythic_world.glades(Vector2i(c,r)))
	if host!=null and host.has_method("detail_landscape_for"):landscape_glades.append_array(host.world_vegetation.grounds.glades(Vector2i(c,r)))
	near_sea=preload("res://scripts/coastal_habitats.gd").shoreline(Vector2i(c,r),cells)!=null
	add_nature(biome)
	if cells[r*Terrain.Grid.COLS+c].land or near_sea:add_ground_cover(biome)

# Reparenting a live tile must not join its canopy task as though the
# tile were being discarded. The normal exit path still owns cancellation.
var reparenting_tile:=false

func reparent_for_tile(parent: Node) -> void:
	reparenting_tile=true
	reparent(parent,false)
	reparenting_tile=false

func set_tile_focus(focused: bool) -> void:
	if focused and is_instance_valid(village_life):village_life.actor_limit=preload("res://scripts/village_life.gd").CENTRE_LIMIT
	if focused and not initial_canopy:ForestFill.remember(self,main_scene())

## How far the camera is from the edge of this tile, along the ground. A tile does not lose
## its people or its undergrowth at the border, only when it is out of sight.
func camera_gap(camera: Camera3D) -> float:
	var at:=to_local(camera.global_position)
	if at.y>130.0:return INF
	return Vector2(maxf(absf(at.x)-112.5,0.0),maxf(absf(at.z)-97.5,0.0)).length()

func main_scene() -> Node:
	var up:=get_parent()
	while up!=null and not "detail_root" in up:up=up.get_parent()
	return up

func ensure_detail_person() -> void:
	if is_instance_valid(person) and person.has_meta("detail_settler"):return
	if is_instance_valid(person):person.queue_free()
	person = Humans.create("man",0,"settler",1)
	person.scale = Vector3.ONE * 1.66
	person.position = Vector3(0,maxf(0,display_height(0,0)),0)
	add_child(person)
	var bag_path:="res://assets/people/equipment/load_settler.glb"
	if ResourceLoader.exists(bag_path):
		var bag: Node3D=load(bag_path).instantiate();bag.position=Vector3(0,0.91,-0.3)/1.66;bag.scale=Vector3.ONE/1.66;person.add_child(bag)
	person.set_meta("detail_settler",true)

func display_height(x: float,z: float) -> float:
	return Terrain.visual_rendered_height(heights,visual_heights,x,z)+resource_lift(x,z)

# Trees, people and houses stand on a mineral hill, not inside it.
func resource_lift(x: float,z: float) -> float:
	if not is_instance_valid(resource_places):
		if Aside.inside():return 0.0
		resource_places=get_node_or_null("ResourceGrounds")
		if resource_places==null and get_parent()!=null:resource_places=get_parent().get_node_or_null("ResourceGrounds")
		if resource_places==null:return 0.0
	return 0.0 if resource_places.hills.is_empty() else resource_places.lift(x,z)

var resource_places: Node3D

var ruin_plug: Node3D
var ruin_relic: Node3D

func add_ruins(site: Dictionary) -> void:
	var model:=Node3D.new()
	model.name="AncientRuins"
	add_child(model)
	set_meta("ruin_id",str(site.id))
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color("aa9c83")
	stone.albedo_texture=PaintedMaterials.texture("stone",0)
	stone.roughness=0.96
	stone.uv1_triplanar=true
	if site.has("relic") and site.relic!="ruin":
		# The form itself comes from the same world coordinates in both views.
		# Use the original survey stages for marking and collecting the find.
		var part:=get_node_or_null("Landform_"+str(site.relic)+"_0") as MultiMeshInstance3D
		var point:=Vector2.ZERO
		if part!=null:
			var frame:=part.multimesh.get_instance_transform(0)
			set_meta("relic_center",Vector2(frame.origin.x,frame.origin.z))
			var front:=frame.origin+frame.basis.z*.59
			point=Vector2(front.x,front.z)
		else:
			var fallback:=MeshInstance3D.new()
			fallback.mesh=AtlasArt.make(site.relic,0,true)
			fallback.position.y=display_height(0,0)
			fallback.scale=Vector3.ONE*11.0
			model.add_child(fallback)
			point=Vector2(0,6.)
		var stone_marker:=CylinderMesh.new()
		stone_marker.top_radius=.2;stone_marker.bottom_radius=.32;stone_marker.height=.65
		ruin_plug=add_ruin_block(model,stone_marker,stone,point,0.,Vector3.ONE,.1)
		var find:=stone.duplicate() as StandardMaterial3D
		find.albedo_color=Color("f6c157")
		ruin_relic=add_ruin_block(model,stone_marker,find,point,.07,Vector3.ONE,.45)
		update_ruins(site)
		return
	var darker:=stone.duplicate() as StandardMaterial3D
	darker.albedo_color=Color("635b47")
	var shadow:=StandardMaterial3D.new()
	shadow.albedo_color=Color("161711")
	shadow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng:=RandomNumberGenerator.new()
	rng.seed=tree_seed+int(site.c)*29+int(site.r)*113
	var box:=BoxMesh.new()
	for row in 4:
		for i in 12:
			if row==3 and i in [3,4,5,6,7]:continue
			if i in [3,4,5] and row<2:continue
			if row>0 and rng.randf()<0.20:continue
			var x: float=(i-5.5)*1.10+float(row%2)*0.43
			add_ruin_block(model,box,stone,Vector2(x,2.1),float(row)*0.49,Vector3(rng.randf_range(0.94,1.20),0.54,0.82),rng.randf_range(-0.15,0.15))
	for side in [-1,1]:
		for i in 8:
			var at:=Vector2(float(side)*6.0,2.5-float(i)*1.04)
			add_ruin_block(model,box,stone,at,0.0,Vector3(0.79,0.61,1.13),rng.randf_range(-0.12,0.12))
			if i<4 and rng.randf()<0.74:add_ruin_block(model,box,stone,at+Vector2(0,0.3),0.55,Vector3(0.78,0.64,1.12),rng.randf_range(-0.10,0.10))
	for i in 9:
		var scatter:=Vector2(rng.randf_range(-6.0,6.0),rng.randf_range(3.2,7.2))
		add_ruin_block(model,box,darker,scatter,0.0,Vector3(rng.randf_range(0.28,0.84),rng.randf_range(0.25,0.48),rng.randf_range(0.3,0.7)),rng.randf()*TAU)
	var entrance:=Vector2(-1.5,2.72)
	add_ruin_block(model,box,stone,entrance+Vector2(-1.1,0),0.0,Vector3(0.64,2.0,0.9),0.03)
	add_ruin_block(model,box,stone,entrance+Vector2(1.1,0),0.0,Vector3(0.65,2.0,0.94),-0.03)
	add_ruin_block(model,box,stone,entrance,1.87,Vector3(2.94,0.52,1.15),0.02)
	add_ruin_block(model,box,shadow,entrance+Vector2(0,-0.24),0.0,Vector3(1.70,1.90,0.10),0.0)
	ruin_plug=add_ruin_block(model,box,darker,entrance+Vector2(0,0.37),0.0,Vector3(1.69,1.75,0.49),0.0)
	var relic:=CylinderMesh.new()
	relic.top_radius=0.28;relic.bottom_radius=0.36;relic.height=0.56;relic.radial_segments=9
	ruin_relic=add_ruin_block(model,relic,stone,entrance+Vector2(1.26,1.3),0.30,Vector3.ONE,0.6)
	update_ruins(site)

func add_ruin_block(parent: Node3D,mesh: Mesh,material: Material,at: Vector2,above: float,dimensions: Vector3,yaw: float) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=mesh
	piece.material_override=material
	piece.scale=dimensions
	piece.position=Vector3(at.x,display_height(at.x,at.y)+above+dimensions.y*0.5-0.10,at.y)
	piece.rotation.y=yaw
	parent.add_child(piece)
	return piece

func update_ruins(site: Dictionary) -> void:
	if not is_instance_valid(ruin_plug):return
	var stage:=int(site.get("surveyStage",0))
	ruin_plug.visible=stage==0
	ruin_relic.visible=stage>=2 and site.get("ruinResolution")!="recovered"

func make_ground_cover(biome: String,share: float) -> Node3D:
	var cover:=GroundCover.new()
	add_child(cover)
	cover.wetland_footprints=get_meta("wetland_footprints",[])
	cover.glades=landscape_glades;cover.warm=tree_temperature>=Forest.WARM
	cover.camps=(get_meta("camps",[]) as Array).duplicate()
	cover.setup(tree_cell.x,tree_cell.y,biome,heights,river_segments,share,visual_heights,resources,tree_seed,near_sea,local_estuaries)
	return cover

func add_ground_cover(biome: String,share:=1.0) -> void:
	ground_cover=make_ground_cover(biome,share)
	ground_cover.clearance_changed.connect(on_cover_clearance_changed)

# Grow the close-up layer only if the player actually stays in this tile.
# While it scatters, retain the already rendered neighbour layer.
var cover_focus_time:=0.0
var close_cover: Node3D

func refine_active_ground_cover(delta: float) -> void:
	if not is_instance_valid(ground_cover) or ground_cover.fraction>=1.0:return
	var host:=main_scene()
	var camera:=get_viewport().get_camera_3d()
	var near: bool=host!=null and (host.detail_root==self or camera!=null and camera_gap(camera)<(64.0 if is_instance_valid(close_cover) else 50.0))
	if not near or host.battle_view!=null:
		cover_focus_time=0.0
		if is_instance_valid(close_cover):
			close_cover.queue_free()
			close_cover=null
		return
	cover_focus_time+=delta
	if cover_focus_time<0.35:return
	if not is_instance_valid(close_cover):
		close_cover=make_ground_cover(tree_biome,1.0)
		close_cover.hide()
		close_cover.set_roads(ground_cover.road_segments)
		close_cover.set_public_paths(ground_cover.public_paths)
		close_cover.local_trail_index=ground_cover.local_trail_index
		close_cover.trail_layout_stamp=ground_cover.trail_layout_stamp
		close_cover.set_worn_shapes(ground_cover.worn_shapes,ground_cover.known_plots)
		close_cover.set_areas(ground_cover.blockers)
		return
	if close_cover.current<close_cover.jobs.size():return
	close_cover.set_roads(ground_cover.road_segments)
	close_cover.set_public_paths(ground_cover.public_paths)
	close_cover.local_trail_index=ground_cover.local_trail_index
	close_cover.trail_layout_stamp=ground_cover.trail_layout_stamp
	close_cover.set_worn_shapes(ground_cover.worn_shapes,ground_cover.known_plots)
	close_cover.set_areas(ground_cover.blockers)
	ground_cover.hide()
	ground_cover.queue_free()
	ground_cover=close_cover
	close_cover=null
	ground_cover.show()
	ground_cover.clearance_changed.connect(on_cover_clearance_changed)
	on_cover_clearance_changed([])

func on_cover_clearance_changed(_where: Array)->void:
	# Decorative companions and forest fill follow the same live road/plot mask
	# as the ground plants. Resource trees stay owned by the simulation.
	fill_stamp="";tree_pending=true

func add_village_life(host: Node,id: String,team: int,nearby:=false) -> void:
	if commons!=null:
		if ground_cover!=null:ground_cover.set_public_paths([])
		remove_child(commons)
		commons.queue_free()
		commons=null
	if village_life!=null:village_life.queue_free()
	if city_lights!=null:city_lights.queue_free();city_lights=null
	village_life=null
	# All district views share the parent's single roster and show only residents here.
	var local:Variant=preload("res://scripts/district_context.gd").at_city(host.game.get("cities",[]),tree_cell) if id.begins_with("city:") else null
	if local!=null and local.has("world"):
		commons=CivicScene.new()
		commons.name="PublicSpaces"
		add_child(commons)
		commons.setup(host,local,self)
	if not id.begins_with("city:") or (local!=null and local.get("economy",{}).has("realms")):
		village_life=Node3D.new();village_life.set_script(VillageLife);add_child(village_life)
		village_life.setup(host,id,tree_cell,heights,team,nearby,visual_heights)
	if id.begins_with("city:"):
		city_lights=Node3D.new();city_lights.set_script(CityLights);add_child(city_lights)
		city_lights.setup(host,int(id.trim_prefix("city:")),tree_cell,heights,visual_heights,river_segments)


static func first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D: return node
	for child in node.get_children():
		var found := first_mesh(child)
		if found != null: return found
	return null

func apply_vertex_colors(node: Node) -> void:
	if node is MeshInstance3D and node.mesh!=null:
		for surface in node.mesh.get_surface_count():
			var surface_key:=str(node.mesh.get_instance_id())+":"+str(surface)
			if not vertex_color_surfaces.has(surface_key):
				var arrays: Array=node.mesh.surface_get_arrays(surface)
				vertex_color_surfaces[surface_key]=arrays[Mesh.ARRAY_COLOR]!=null and not arrays[Mesh.ARRAY_COLOR].is_empty()
			if not vertex_color_surfaces[surface_key]:continue
			var original: Material=node.get_active_material(surface)
			if not original is BaseMaterial3D:continue
			var key:=original.get_instance_id()
			if not vertex_materials.has(key):
				var corrected: BaseMaterial3D=original.duplicate()
				corrected.vertex_color_use_as_albedo=true
				vertex_materials[key]=corrected
			node.set_surface_override_material(surface,vertex_materials[key])
	for child in node.get_children():apply_vertex_colors(child)

static func designer_id(type: String,age: int) -> String:
	return Period.designer_id(type,age)

# Older saves can contain a custom plan from an earlier age.
static func saved_design_id(type: String, design: Dictionary) -> String:
	var id := str(design.get("id",""))
	var shells:Array={"civic_watch_house":["barracks"],"trading_post":["trading_post","market"],"taberna":["taberna","merchant_house","inn"],"tannery":["tannery","tailor"],"dye_garden":["dye_garden","field"]}.get(type,[type])
	return id if id.get_slice("@",0) in shells and HOUSE_DESIGNS.data.has(id) else ""

static func building_design_id(type: String,age: int,design: Dictionary,tier:=1) -> String:
	var saved := saved_design_id(type,design)
	if not saved.is_empty():
		return saved
	var id := designer_id(type,maxi(int(BUILD_RULES.data.age.get(type,0)),age))
	return "palisade-tier2" if id=="palisade" and tier==2 else id

const Waterfront:=preload("res://scripts/waterfront.gd")
const GreatWorks:=preload("res://scripts/great_works.gd")
const WaterfrontModels:=preload("res://scripts/waterfront_models.gd")

## The landing stage, with the movable fittings a player has set on its deck.
func dock_model(age:int,design:Dictionary,variation:int,ready:=true,for_footprint:=false,reach:=12.)->Node3D:
	var dock:=WaterfrontModels.dock(age,variation,ready,reach)
	if age==0 or reach<11.:return dock
	var deck_plan:=design if design.has("items") else Period.get_plan(Period.designer_id("dock",age))
	if deck_plan.get("items",[]).is_empty():return dock
	var equipment:=deck_plan.duplicate()
	equipment.plot=null
	equipment.lotOrigin={"x":480,"y":310}
	var fittings:=(HousePlanModel.footprint_geometry(equipment,variation,true) if for_footprint else HousePlanModel.from_design(equipment,variation,true))
	fittings.position.y=preload("res://scripts/shore_dock.gd").DECK_HEIGHT
	fittings.set_meta("early_stage",3)
	dock.add_child(fittings)
	return dock

func create_designed_building(type: String,age: int,design: Dictionary={},tier:=1,variation:=0,inland_coast:=false,for_footprint:=false) -> Node3D:
	if type=="civic_watch_house" and not design.has("proportionsV1"):
		var post:=create_designed_building("barracks",age,{},1,variation,inland_coast,for_footprint)
		post.scale=Vector3(0.78,0.86,0.78)
		return post
	if type in GreatWorks.TYPES:return GreatWorks.create(type,age,variation)
	if type in ["story_circle","theater"]:
		var venue:=CultureVenues.create(type,age)
		if type=="story_circle" and age<=1 and not OS.get_cmdline_user_args().has("--classic-homes"):
			preload("res://scripts/town_site.gd").new().court(venue,age,variation)
		# The hall, stage and seats belong to the show. Only the side
		# stalls and other movable fittings come from the plot editor.
		var plan:=design if design.has("items") else Period.get_plan(Period.designer_id(type,age))
		if not plan.get("items",[]).is_empty():
			var equipment:=plan.duplicate()
			equipment.plot=null
			equipment.lotOrigin={"x":480,"y":310}
			var fittings:=(HousePlanModel.footprint_geometry(equipment,variation,true) if for_footprint else HousePlanModel.from_design(equipment,variation,true))
			fittings.position.y=.2
			fittings.set_meta("early_stage",3)
			venue.add_child(fittings)
		return venue
	if type in preload("res://scripts/fortification_profile.gd").TYPES and design.is_empty():
		if type=="watchtower" and age==0 and tier==1 and not OS.get_cmdline_user_args().has("--classic-homes"):tier=3
		return preload("res://scripts/fortification_models.gd").create({"type":type,"woodFortTierV1757":tier,"x":0,"z":0},age)
	if type in Waterfront.TYPES:return WaterfrontModels.create({"type":type},age,variation)
	if type=="dock":return dock_model(age,design,variation,true,for_footprint)
	var id := building_design_id(type,age,design,tier)
	if id.is_empty():
		return null
	var file := "res://assets/buildings/"+id+".glb"
	var raw: Node3D
	var painted := false
	if inland_coast and type in ["fisher","harbor"]:
		var land_plan: Dictionary=(design if saved_design_id(type,design)==id else Period.get_plan(id)).duplicate(true)
		land_plan.inlandCoast=true
		raw=(HousePlanModel.footprint_geometry(land_plan,variation,true) if for_footprint else HousePlanModel.from_design(land_plan,variation,true))
	elif saved_design_id(type, design)==id:
		raw=(HousePlanModel.footprint_geometry(design,variation,true) if for_footprint else HousePlanModel.from_design(design,variation,true))
	# The legacy stock house combines the roof and the old furniture into
	# fixed surfaces. Use the same editable plan even before the first save.
	elif type=="field" or id in ["hunter","house"] or Period.age_of(id)>0 or (HOUSE_DESIGNS.data.has(id) and not OS.get_cmdline_user_args().has("--classic-homes")):
		raw=(HousePlanModel.footprint_geometry(Period.get_plan(id),variation,true) if for_footprint else HousePlanModel.from_design(Period.get_plan(id),variation,true))
	elif ResourceLoader.exists(file):
		raw=instantiate_baked_building(id,file,variation)
		painted=true
	elif HOUSE_DESIGNS.data.has(id):
		raw=(HousePlanModel.footprint_geometry(Period.get_plan(id),variation,true) if for_footprint else HousePlanModel.from_design(Period.get_plan(id),variation,true))
	else:
		return null
	if not painted and not for_footprint:
		PaintedMaterials.apply_stock(raw,variation)
		PaintedMaterials.apply_relief(raw)
	if MODEL_FITS.data.has(id):
		var fit: Dictionary=MODEL_FITS.data[id]
		raw.scale=Vector3(fit.scale[0],fit.scale[1],fit.scale[2])
		raw.position=Vector3(fit.offset[0],fit.offset[1],fit.offset[2])
	var wrapper:=Node3D.new()
	# Generated palisades use the editable plan's length. The baked stock
	# segment has its own seven-metre fit.
	if type=="palisade" and raw is HousePlanModel:
		var plan:=design if saved_design_id(type,design)==id else Period.get_plan(id)
		var fences:Array=plan.get("fences",[])
		if fences.size()==1 and fences[0].kind=="palisadeLine":
			var start:=HousePlanModel.Plan.point(fences[0].a)
			var end:=HousePlanModel.Plan.point(fences[0].b)
			var span:=absf(end.x-start.x)/HousePlanModel.Plan.PX_PER_M*raw.scale.x
			if is_equal_approx(start.y,end.y) and span>0.1:
				wrapper.set_meta("palisade_model_span",span)
	wrapper.set_meta("designer_id",id)
	wrapper.set_meta("material_variant",variation)
	if type in ["fisher","harbor"]:
		var visual_plan:=design if saved_design_id(type,design)==id else Period.get_plan(id)
		wrapper.set_meta("coast_art_yaw",Period.coast_yaw(visual_plan))
	wrapper.add_child(raw)
	return wrapper

## Kiviaja, pronksi- ja rauaaja valmis eluasemetes ja töökodades põleb kolle: katuse harjalt
## tõuseb suits (sama suitsuvarjutaja nagu hilisemate korstnate juures). Lisatakse ainult siis,
## kui mudelil endal suitsu pole. Kaks kolmandikku majadest suitsevad (kõik ei küta korraga).
## Ehitusjärgus hoonel, ehituse eelvaatel ja kaardiikoonil suitsu ei ole.
const HEARTH_TYPES:=["house","hall","hunter","tavern","bakery","baker","smith","blacksmith","pottery_kiln","bronze_foundry","workshop"]
func add_hearth_smoke(wrapper: Node3D,type: String,age: int,variation: int) -> void:
	if age>2 or type not in HEARTH_TYPES:return
	if type=="house" and posmod(variation,3)==2:return
	if not wrapper.find_children("PeriodVapor","",true,false).is_empty():return
	# Suits tuleb kõige kõrgema osa (katuse) keskelt, mitte kogu krundi (hoovi) keskelt.
	var roof:=AABB();var found:=false
	for node in wrapper.find_children("*","MeshInstance3D",true,false):
		var mesh_node:=node as MeshInstance3D
		var to_wrapper:=Transform3D.IDENTITY;var step: Node=mesh_node
		while step!=null and step!=wrapper:
			if step is Node3D:to_wrapper=(step as Node3D).transform*to_wrapper
			step=step.get_parent()
		var part:=to_wrapper*mesh_node.get_aabb()
		if not found or part.end.y>roof.end.y:roof=part;found=true
	if not found or roof.end.y<1.0:return
	var top:=Vector3(roof.get_center().x,roof.end.y,roof.get_center().z)
	PeriodVapor.add(wrapper,top-Vector3(0,.25,0),Vector2(2.3,4.2) if type=="house" else Vector2(2.7,4.8),"hearth",variation)

func instantiate_baked_building(id: String, file: String, variation: int) -> Node3D:
	var key := id + ":" + str(variation)
	if baked_buildings.has(key):
		var cached: PackedScene = baked_buildings[key]
		baked_buildings.erase(key)
		baked_buildings[key]=cached
		return cached.instantiate()
	var raw: Node3D=load(file).instantiate()
	apply_vertex_colors(raw)
	if HOUSE_DESIGNS.data.has(id):
		var facade:=HousePlanModel.new()
		facade.add_facade_to_baked_design(HOUSE_DESIGNS.data[id],variation)
		raw.add_child(facade)
	PaintedMaterials.apply_stock(raw,variation)
	PaintedMaterials.apply_relief(raw)
	# Keep the fitted materials and generated facade with the imported model.
	for child in raw.find_children("*","",true,false):child.owner=raw
	var scene:=PackedScene.new()
	if scene.pack(raw)==OK:
		baked_buildings[key]=scene
		if baked_buildings.size()>32:baked_buildings.erase(baked_buildings.keys()[0])
	return raw

static func clear_baked_buildings() -> void:
	baked_buildings.clear()
	vertex_materials.clear()

# Designed yards follow the rendered terrain instead of clipping into slopes.
# Duplicate the mesh because cached designs can be reused at different sites.
func fit_field(model:Node3D,width:float,depth:float)->void:
	var plan:Node3D=model.get_child(0)
	var rect:Rect2=plan.get_meta("field_bounds",Rect2(-8,-8,16,16))
	var center:=rect.get_center()
	plan.position.x=-center.x*plan.scale.x
	plan.position.z=-center.y*plan.scale.z
	model.scale=Vector3(width/maxf(.1,rect.size.x*plan.scale.x),1.,depth/maxf(.1,rect.size.y*plan.scale.z))

func conform_field(model:Node3D,ready:=true)->void:
	var inverse:=global_transform.affine_inverse()
	var base_y:float=(inverse*model.global_position).y
	var sample:=FieldTerrain.sampler(display_height)
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null:continue
		if node.name in ["FieldPlants","FieldEars"]:
			node.visible=ready
			if not ready:continue
		var pose:=inverse*node.global_transform
		var key:Array=[node.mesh.get_instance_id(),pose,base_y]
		if not field_meshes.has(key):
			if field_meshes.size()>=256:field_meshes.clear()
			field_meshes[key]=FieldTerrain.conform_mesh(node,pose,sample,base_y)
		node.mesh=field_meshes[key]
		if node.name in ["FieldPlants","FieldEars"]:node.visibility_range_begin=84.
	# The stretched plan plants give way to stalks of real size near the camera.
	var old:=model.get_node_or_null("FieldGrain")
	if old!=null:
		model.remove_child(old)
		old.queue_free()
	if ready and model.get_child_count()>0 and model.get_child(0).has_meta("field_crop"):
		var grain:=preload("res://scripts/field_grain.gd").sow(self,model,display_height)
		if grain!=null:
			model.add_child(grain)
			grain.transform=(inverse*model.global_transform).affine_inverse()

## Yards already fitted to the ground of this tile.
var laid_yards:Dictionary={}

func conform_designed_yard(model: Node3D) -> void:
	# The cursor can move the same preview between a slope and a flat
	# site. Start from the original mesh and fittings at every new pose.
	var preview:=model.has_meta("preview_plan")
	var originals:Dictionary=model.get_meta("yard_originals",{})
	for node in originals:
		if originals[node] is Mesh:node.mesh=originals[node]
		else:node.position=originals[node]
	originals.clear()
	if preview:model.set_meta("yard_originals",originals)
	# The enclosing wall, paths and furnishings already sit on the level cap.
	if model.get_meta("terraced_yard",false):return
	if model.get_child_count()>0 and model.has_meta("designer_id"):
		var raw:Node3D=model.get_child(0)
		var pose:=model.transform*raw.transform
		for part in raw.get_children():
			if not part.has_meta("yard_anchor"):continue
			if preview:originals[part]=part.position
			var anchor:Vector3=pose*Vector3(part.get_meta("yard_anchor"))
			part.position.y+=(display_height(anchor.x,anchor.z)+.018-anchor.y)/pose.basis.y.length()
	if str(model.get_meta("designer_id","")).begins_with("house@"):
		for prop: Node3D in model.find_children("HouseholdYard_*","Node3D",true,false):
			if preview:originals[prop]=prop.position
			var at:=to_local(prop.global_position)
			at.y=display_height(at.x,at.z)+0.025
			prop.global_position=to_global(at)
	for candidate in model.find_children("*","MeshInstance3D",true,false):
		if candidate.has_meta("yard_anchor"):continue
		if candidate.has_meta("yard_fitting"):
			if preview:originals[candidate]=candidate.position
			var at:=to_local(candidate.global_position)
			at.y=display_height(at.x,at.z)+0.025
			candidate.global_position=to_global(at)
			continue
		var boundary:=candidate.name.begins_with("DomesticBoundary_") or candidate.name=="YardVerge"
		if candidate.name.begins_with("WorkYard") or candidate.name.begins_with("TownBoundary"):boundary=true
		if not candidate.mesh is ArrayMesh or (not boundary and candidate.name not in ["WeatheredYard","CourtyardPaving","WornEntrancePath"]):continue
		var lift:=0.038 if candidate.name=="WornEntrancePath" else 0.025
		if candidate.name=="CourtyardPaving" and Period.age_of(str(model.get_meta("designer_id","")))==2:
			lift=0.051
		if preview:originals[candidate]=candidate.mesh
		var original:ArrayMesh=candidate.mesh;var adjusted:=ArrayMesh.new()
		var to_detail:Transform3D=global_transform.affine_inverse()*candidate.global_transform;var to_yard:=to_detail.affine_inverse()
		# The same yard on the same ground needs no second measuring.
		var laid:=0 if preview else hash([original.get_instance_id(),Vector3(to_detail.origin).snapped(Vector3.ONE*.002),to_detail.basis,model.position.y,lift,boundary,resource_lift(model.position.x,model.position.z)])
		if laid!=0 and laid_yards.has(laid):
			candidate.mesh=laid_yards[laid][1];continue
		var below:={}
		for surface in original.get_surface_count():
			var arrays:=original.surface_get_arrays(surface);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			# A corner is shared by several triangles; the land below it is asked for once.
			for i in vertices.size():
				var at:Vector3=to_detail*vertices[i];var spot:=Vector2(at.x,at.z)
				var land:Variant=below.get(spot)
				if land==null:land=display_height(at.x,at.z);below[spot]=land
				at.y=land+(at.y-model.position.y if boundary else lift)
				vertices[i]=to_yard*at
			arrays[Mesh.ARRAY_VERTEX]=vertices;adjusted.add_surface_from_arrays(original.surface_get_primitive_type(surface),arrays);adjusted.surface_set_material(surface,original.surface_get_material(surface))
		candidate.mesh=adjusted
		if laid!=0:
			if laid_yards.size()>600:laid_yards.clear()
			# The source is kept with it: a freed mesh could pass its number on to another one.
			laid_yards[laid]=[original,adjusted]

static var deposit_paints:Dictionary={}
static func paint_deposit(deposit:Node3D,kind:String)->void:
	if not deposit_paints.has(kind):
		var paint:=ShaderMaterial.new();paint.shader=preload("res://scripts/deposit_paint.gdshader")
		preload("res://scripts/ground_layers.gd").bind(paint)
		paint.set_shader_parameter("grain_map",preload("res://assets/painted/campaign/stone.webp"))
		paint.set_shader_parameter("earthy",kind=="clay")
		deposit_paints[kind]=paint
	if kind in ["gems","oil"]:return
	for part:MeshInstance3D in deposit.find_children("*","MeshInstance3D",true,false):
		part.material_override=deposit_paints[kind]
	# A clay bank is a digging, not a cushion: wider, flatter and without a rim.
	if kind=="clay":deposit.scale=Vector3(1.7,.62,1.7)

func add_nature(biome: String) -> void:
	var rocks: Array[Transform3D] = []
	for resource in resources:
		if resource.kind=="fish":
			ensure_fish(resource)
			continue
		if resource.kind=="berry":
			ensure_berry(resource)
			continue
		if resource.get("removed",false) or float(resource.get("amount",0))<=0:continue
		if resource.get("depositSite",false):
			var size:=MineralSites.size_of(resource,tree_cell)
			if resource.kind not in ["clay","oil"]:
				var pile:=RockKit.deposit(resource.kind,size,int(resource.id),Vector2(resource.x,resource.z),func(p):return display_height(p.x,p.y))
				add_child(pile);deposit_models[resource.id]=pile
				continue
			var file: String="res://assets/world/deposit_"+str(resource.kind)+".glb"
			if ResourceLoader.exists(file):
				var deposit: Node3D=load(file).instantiate()
				apply_vertex_colors(deposit)
				paint_deposit(deposit,resource.kind)
				deposit.scale*=[.7,1.,1.4][size]
				deposit.position=Vector3(resource.x,display_height(resource.x,resource.z),resource.z)
				add_child(deposit);deposit_models[resource.id]=deposit
				continue
		if resource.kind=="game":
			ensure_animal(resource)
			continue
		if resource.kind not in ["tree","stone","ore","copper","tin","clay","gems","oil"]:continue
		var x: float=resource.x;var z: float=resource.z
		var y:=display_height(x,z)
		var t:=Transform3D(Basis.IDENTITY,Vector3(x,y,z))
		if resource.kind=="tree":
			register_tree(resource)
			last_felling[resource.id]=bool(resource.get("removed",false))
		else:rocks.append(t)
	add_instances(ROCK,rocks)
	if spreading():tree_pending=true
	else:sync_tree_instances(0.0)
	start_forest_fill()

func ensure_fish(resource: Dictionary) -> void:
	var id:=int(resource.id)
	if not fish_models.has(id):
		var path:="res://assets/world/kala_low.glb"
		if not ResourceLoader.exists(path):return
		var fish: Node3D=load(path).instantiate();fish.scale=Vector3.ONE*(0.35/0.990886)
		fish.position=Vector3(float(resource.x),0.18,float(resource.z));add_child(fish);fish_models[id]=fish
		var water_height:=Terrain.visual_sample(visual_heights,resource.x,resource.z).w if visual_heights.size()==289 else display_height(resource.x,resource.z)
		fish.set_meta("fish_water",water_height<0.0)
		if water_height<0.0:
			add_feeding_bird(resource,true)
			if foraging_seal==null and preload("res://scripts/fishery.gd").seal_bank(fish_cell,tree_seed):
				foraging_seal=HabitatFauna.seal(id+tree_seed);foraging_seal.hide();add_child(foraging_seal)
			var resident:=Fishery.bank_resident(fish_cell,tree_seed)
			if bank_animal==null and resident in ["kelpie","mire_turtle","otter"]:
				bank_animal=HabitatFauna.species(resident,id+tree_seed);bank_animal.hide();add_child(bank_animal)
	fish_models[id].visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and fish_models[id].get_meta("fish_water",true)

func refresh_traces(now:float)->void:
	if not fish_cell.has("ecotype"):return
	# A pit grows in discrete stages as the finite deposit is depleted.
	for site:Dictionary in resources:
		if not site.get("depositSite",false) or float(site.get("capacity",0))<=0.:continue
		var depleted:=1.-float(site.amount)/float(site.capacity)
		if depleted<=0.:continue
		if not excavations.has(site.id):
			var rim:=MeshInstance3D.new()
			rim.name="Excavation"
			rim.mesh=AtlasArt.make("dig",0,true)
			rim.position=Vector3(site.x,display_height(site.x,site.z)+.035,site.z)
			rim.rotation.y=site.id*1.44
			add_child(rim);excavations[site.id]=rim
		var size:=5.+floorf(depleted*6.)*1.25
		excavations[site.id].scale=Vector3(size,2.4+depleted*2.,size)
	if not fish_cell.has("battleTime"):return
	var age:=maxf(0.,now-float(fish_cell.battleTime))
	if age>=4320.:
		if is_instance_valid(battlefield):battlefield.hide()
		return
	if not is_instance_valid(battlefield):
		battlefield=MultiMeshInstance3D.new()
		battlefield.name="Battlefield"
		var debris:=MultiMesh.new()
		debris.transform_format=MultiMesh.TRANSFORM_3D
		debris.mesh=AtlasArt.make("battle",0,true)
		debris.instance_count=14
		var rng:=RandomNumberGenerator.new()
		rng.seed=tree_seed+int(fish_cell.battleTime)
		for j in debris.instance_count:
			var p:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(7.,38.)
			var y:=display_height(p.x,p.y)
			var frame:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*(1.6 if y>.12 else .0001))
			debris.set_instance_transform(j,Transform3D(frame,Vector3(p.x,y+.06,p.y)))
		battlefield.multimesh=debris
		add_child(battlefield)
	battlefield.show()
	battlefield.multimesh.visible_instance_count=ceili(14.*(1.-age/4320.))

func _process(delta: float) -> void:
	if fish_cell.has("ecotype") and (fish_cell.has("battleTime") or world_data.has("workers")):
		var host:=get_parent()
		if host!=null and host.get("detail_root")==self:
			var stamp:=floori(host.elapsed/15.)
			if stamp!=trace_stamp:
				trace_stamp=stamp;refresh_traces(host.elapsed)
	refine_active_ground_cover(delta)
	GroundMaterial.poll()
	process_forest_fill()
	var created:=0
	for key in pending_nature.keys():
		var item: Dictionary=pending_nature[key]
		ensure_animal(item.resource)
		if not pending_nature.has(key):created+=1
		if created>=4:break
	if tree_pending:
		if spreading():
			tree_pending=false
			refresh_resources(resources,tree_sync_time,tree_sync_buildings,true)
		else:sync_tree_instances(tree_sync_time,tree_sync_buildings)
	go_round()
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	tree_lod_timer+=delta
	# Publish the full canopy in one upload. A seamless border crossing has
	# no loading overlay: show the living timber even if an altered district
	# needs a new decorative layout. Neighbour tiles stay on the worker path.
	if initial_canopy and forest_fill==null and (restored_canopy or round_due.is_empty()):
		initial_canopy=false
		tree_lod_timer=0.0
		update_tree_lods(camera)
		if not restored_canopy:ForestFill.remember(self,main_scene())
	elif initial_canopy and not primary_trees_shown and not tree_indices.is_empty():
		var host:=main_scene()
		if host!=null and host.detail_root==self and host.get("detail_loading_initial")==false:
			primary_trees_shown=true
			var plots:Array=tree_sync_buildings if round_due.is_empty() else round_due[2]
			var now:=tree_sync_time if round_due.is_empty() else float(round_due[1])
			grow_tree_lists(now,plots)
			var obstacles:=companion_ground(plots)
			for resource:Dictionary in resources:sync_tree(resource,now,obstacles)
			update_tree_lods(camera)
	elif not initial_canopy and tree_lod_timer>=0.25:
		tree_lod_timer=0.0
		update_tree_lods(camera)
	nature_lod_timer+=delta
	if nature_lod_timer<0.2:return
	nature_lod_timer=0.0
	for bush in berry_models.values():update_nature_lod(bush,camera)
	for animal in visible_animals.values():update_nature_lod(animal,camera)
	if is_instance_valid(village_life):
		var host:=main_scene()
		var full: bool=village_life.actor_limit>2
		village_life.actor_limit=preload("res://scripts/village_life.gd").CENTRE_LIMIT if host!=null and host.detail_root==self or camera_gap(camera)<(92.0 if full else 70.0) else 2

func update_nature_lod(root: Node3D,camera: Camera3D) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree():return
	var was_near:=bool(root.get_meta("nature_near",false))
	var near:=camera.global_position.distance_to(root.global_position)<(44.0 if was_near else 40.0)
	if root.has_meta("nature_near") and near==was_near:return
	root.set_meta("nature_near",near)
	set_nature_lod(root,near)

func set_nature_lod(root: Node3D,near: bool) -> void:
	var high:=root.get_node_or_null("NatureHigh");var low:=root.get_node_or_null("NatureLow")
	if high!=null:high.visible=near or low==null
	if low!=null:low.visible=not near

static func request_nature_assets() -> void:
	var paths:=UNDERGROWTH.map(func(kind: String)->String:return PaintedTrees.DIRECTORY+kind+".res")
	for atlas in ["thicket","heath","herbs"]:paths.append_array([PaintedTrees.TWIGS+atlas+".webp",PaintedTrees.TWIGS+atlas+"_shape.webp"])
	for path: String in paths:
		if not nature_requests.has(path):nature_requests[path]=ResourceLoader.load_threaded_request(path)

static func poll_nature_assets() -> void:
	if nature_assets.size()>=nature_requests.size():return
	for path: String in nature_requests:
		if nature_assets.has(path):continue
		if int(nature_requests[path])!=OK:nature_assets[path]=null
		elif ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:nature_assets[path]=ResourceLoader.load_threaded_get(path)

static func finish_asset_requests() -> void:
	for path: String in nature_requests:
		if not nature_assets.has(path) and int(nature_requests[path])==OK:nature_assets[path]=ResourceLoader.load_threaded_get(path)

func nature_hidden(resource: Dictionary) -> bool:
	if resource.get("kind","")=="berry":
		var position_2d:=Vector2(resource.x,resource.z)
		for polygon in period_building_ground:
			if Geometry2D.is_point_in_polygon(position_2d,polygon):return true
	return tree_mountain or display_height(resource.x,resource.z)<=0.0 or Landscape.near_water(Vector2(resource.x,resource.z),river_segments,1.55)

func placed_design(model: Node3D,saved_plan: Dictionary) -> Dictionary:
	var id:=str(model.get_meta("designer_id",""))
	if id.is_empty():return {}
	return saved_plan if saved_plan.get("id","")==id else Period.get_plan(id)

## Floors keep their ground bare, a fenced yard keeps a thin sward between its paths.
func note_worn_ground(model:Node3D,design:Dictionary,shapes:Array)->bool:
	if design.is_empty() or model.get_child_count()==0 or not model.get_child(0) is Node3D:return false
	var origin:=HousePlanModel.PlanCollision.origin(design)
	var placement:Transform3D=model.transform*(model.get_child(0) as Node3D).transform
	var found:=false
	var outlines:=[]
	for floor_ in HousePlanModel.Plan.plan_geometry(design).floors:outlines.append([floor_,0.,.38])
	if design.get("yard") is Array:
		var yard:=PackedVector2Array()
		for vertex in design.yard:yard.append(HousePlanModel.Plan.point(vertex))
		outlines.append([yard,.20,0.])
	for entry:Array in outlines:
		var shape:=PackedVector2Array()
		for vertex:Vector2 in entry[0]:
			var offset:Vector2=(vertex-origin)/HousePlanModel.Plan.PX_PER_M
			var at:=placement*Vector3(offset.x,0,offset.y)
			shape.append(Vector2(at.x,at.z))
		if shape.size()<3:continue
		if entry[2]>0.:
			var grown:=Geometry2D.offset_polygon(shape,entry[2])
			if not grown.is_empty():shape=grown[0]
		var box:=Rect2(shape[0],Vector2.ZERO)
		for p in shape:box=box.expand(p)
		shapes.append({"box":box,"shape":shape,"left":entry[1]})
		found=true
	return found

func add_period_building_ground(model: Node3D, design: Dictionary) -> void:
	var id:=str(model.get_meta("designer_id",""))
	if Period.age_of(id) not in [1,2] or design.is_empty():return
	var outlines: Array = HousePlanModel.Plan.plan_geometry(design).floors
	if design.get("yard") is Array:
		var yard:=PackedVector2Array()
		for vertex in design.yard:yard.append(HousePlanModel.Plan.point(vertex))
		outlines.append(yard)
	var origin_2d:=HousePlanModel.PlanCollision.origin(design)
	var placement:Transform3D=model.transform*model.get_child(0).transform
	for outline in outlines:
		var world_outline:=PackedVector2Array()
		for vertex: Vector2 in outline:
			var offset:Vector2=(vertex-origin_2d)/HousePlanModel.Plan.PX_PER_M
			var location:=placement*Vector3(offset.x,0,offset.y)
			world_outline.append(Vector2(location.x,location.z))
		if world_outline.size()>=3:period_building_ground.append(world_outline)

func ensure_berry(resource: Dictionary) -> void:
	if berry_models.has(resource.id):return
	var bush:=Node3D.new();bush.position=Vector3(resource.x,display_height(resource.x,resource.z),resource.z);add_child(bush)
	var roll:=Forest.random_value(float(resource.id),5.0,0,41)
	for detail in ["low","high"]:
		var model:=MeshInstance3D.new();model.name="NatureHigh" if detail=="high" else "NatureLow"
		model.mesh=Plantation.mesh("berry",int(resource.id),detail=="low")
		model.basis=Basis(Vector3.UP,float(resource.id)*1.7).scaled(Vector3.ONE*lerpf(.92,1.16,roll))
		bush.add_child(model)
	berry_models[resource.id]=bush
	set_nature_lod(bush,false)
	bush.visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not nature_hidden(resource)

func ensure_animal(resource: Dictionary) -> void:
	if visible_animals.has(resource.id):return
	if HabitatFauna.is_hare(resource):
		var hare:=HabitatFauna.hare(int(resource.id)+tree_seed)
		hare.position=Vector3(resource.x,display_height(resource.x,resource.z),resource.z)
		add_child(hare);visible_animals[resource.id]=hare
		hare.visible=not resource.get("removed",false) and resource.amount>0 and not nature_hidden(resource)
		add_feeding_bird(resource,false)
		return
	if resource.get("species") in Fauna.BODY:
		var actor:=Fauna.model(resource.species,int(resource.id))
		actor.position=Vector3(resource.x,display_height(resource.x,resource.z),resource.z)
		actor.visible=not resource.get("removed",false) and resource.amount>0 and not nature_hidden(resource)
		add_child(actor);visible_animals[resource.id]=actor
		return
	# Older games name no species: these are deer, every third one a stag.
	var animal:=Beasts.make("deer" if posmod(int(resource.id),3)==0 else "hind",int(resource.id))
	animal.position=Vector3(resource.x,display_height(resource.x,resource.z),resource.z)
	animal.rotation.y=float(resource.id)*1.618;add_child(animal);visible_animals[resource.id]=animal
	animal.visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not nature_hidden(resource)

func add_instances(scene: PackedScene, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	if transforms.is_empty(): return null
	var source := scene.instantiate()
	var mesh_node := first_mesh(source)
	if mesh_node == null: source.free(); return null
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh_node.mesh
	multi.instance_count = transforms.size()
	for i in transforms.size(): multi.set_instance_transform(i,transforms[i])
	var result := MultiMeshInstance3D.new()
	result.multimesh = multi
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	result.material_override = material
	add_child(result)
	source.free()
	return result



var made_hall:={}
func make_hall(request:Dictionary,age: int,design: Dictionary,x: float,z: float) -> void:
	if not is_same(request,made_hall):return
	var model:=create_designed_building("hall",age,design,1,PaintedMaterials.variant_at(tree_cell,Vector2(x,z),"hall"))
	if is_same(request,made_hall):request.model=model
	elif model!=null:model.free()

## True when the hall has been built beside the picture, or need not be waited for.
func hall_is_made(age: int,design: Dictionary,x: float,z: float) -> bool:
	if not spreading() or hurry:return true
	if made_hall.is_empty():
		made_hall={"asked":Time.get_ticks_msec(),"dropped":main_scene().aside.dropped}
		main_scene().aside.submit_look(make_hall.bind(made_hall,age,design,x,z),[self])
		return false
	return made_hall.has("model") or main_scene().aside.dropped!=int(made_hall.dropped) or Time.get_ticks_msec()-int(made_hall.asked)>4000

func place_hall(x: float, z: float,age:=0,rotation:=0.0,design: Dictionary={}) -> void:
	visual_period=clampi(age,0,6)
	set_meta("live_hall_stamp",hall_stamp({"x":x,"z":z,"buildingRotationV228":rotation,"houseDesignV354":design},age))
	if ground_cover!=null:ground_cover.clear_area(x,z,7.0,6.5)
	for resource in resources:
		if resource.kind != "tree": continue
		if absf(resource.x-x) < 6.1 and absf(resource.z-z) < 5.5:
			resource.removed = true
			resource.cleared = true
			resource.amount = 0
			hide_tree(resource.id)
	if hall_model!=null:hall_model.queue_free()
	hall_model=made_hall.get("model")
	if hall_model==null:hall_model=create_designed_building("hall",age,design,1,PaintedMaterials.variant_at(tree_cell,Vector2(x,z),"hall"))
	made_hall={}
	if hall_model==null:return
	hall_model.position = Vector3(x,display_height(x,z),z)
	hall_model.rotation.y=rotation
	Foundation.fit(hall_model,placed_design(hall_model,design),display_height)
	add_child(hall_model);conform_designed_yard(hall_model)
	add_hearth_smoke(hall_model,"hall",age,PaintedMaterials.variant_at(tree_cell,Vector2(x,z),"hall"))
	person.visible = false


func construction_tempo() -> float:
	var node:Node=get_parent()
	while node!=null:
		if node.has_method("current_build_context"):return EconomyRulesScript.tempo_factor(node.game)
		node=node.get_parent()
	return 1.0

func configure_wall_transform(model: Node3D,b: Dictionary) -> void:
	if not model.get_meta("fortification_model",false) and b.type in ["palisade","stonewall","reinforced_wall"] and float(b.get("palisadeSpanV167",0))>0:
		var start_embed:=float(b.get("cliffEmbedStartV179",0));var end_embed:=float(b.get("cliffEmbedEndV179",0));var shift:float=(end_embed-start_embed)/2.0;var angle:=float(b.get("wallAngleV175",0))
		model.scale.x=(float(b.palisadeSpanV167)+start_embed+end_embed)/float(model.get_meta("palisade_model_span",7.0));model.position.x+=cos(angle)*shift;model.position.z-=sin(angle)*shift
	elif not model.get_meta("fortification_model",false) and b.get("extendedPalisadeV166",false) and b.type in ["woodgate","gatehouse"]:model.scale.x=2.0
	var default_angle:=PI/2 if b.get("wallAxis",false) and b.type in ["palisade","stonewall","reinforced_wall","woodgate","gatehouse"] else 0.0
	model.rotation.y=float(b.get("buildingRotationV228",b.get("wallAngleV175",b.get("shoreAngle",default_angle))))
	if b.has("shoreAngle"):
		model.rotation.y+=float(model.get_meta("coast_art_yaw",0.0))

func add_street_frontage(model: Node3D,building: Dictionary) -> void:
	var paths := model.find_children("WornEntrancePath*","MeshInstance3D",true,false)
	for path: Node3D in paths:
		if not path.has_meta("street_exit"):
			continue
		var point := to_local(path.to_global(path.get_meta("street_exit")))
		var door := Vector2(point.x,point.z)
		var heading := Vector2(building.x,building.z).direction_to(door)
		var entry:=LocalNavigation.door(building)
		street_frontages.append({"point":door,"public_entry":Vector2(entry.x,entry.z),"kind":building.type,"direction":heading,"join":true})
		return
	if building.type in preload("res://scripts/settlement_ground.gd").APRONS:
		var entry:=LocalNavigation.door(building)
		var door:=Vector2(entry.x,entry.z)
		var heading:=Vector2(building.x,building.z).direction_to(door)
		street_frontages.append({"point":door,"public_entry":door,"kind":building.type,"direction":heading,"join":true})


# Furnish occupied homes according to the work carried out by their residents.
func household_trades(city:Dictionary,owner_node:Node)->Dictionary:
	var trades:Dictionary={}
	var life:Dictionary=city.get("residentLife",{})
	var offset:=Vector2i.ZERO
	if city.has("districtOf") and owner_node!=null and "game" in owner_node:
		for parent:Dictionary in owner_node.game.get("cities",[]):
			if parent.id!=city.districtOf:continue
			life=parent.get("residentLife",{})
			offset=Vector2i((int(city.c)-int(parent.c))*225,(int(city.r)-int(parent.r))*195)
			break
	for person:Dictionary in life.get("people",[]):
		var prop:=str(preload("res://scripts/household_exterior.gd").TRADE_PROPS.get(str(person.get("jobKind","")),""))
		if prop.is_empty() or person.get("home",[]).size()!=2:continue
		var door:=Vector2i(person.home[0],person.home[1])-offset
		if not trades.has(door):trades[door]=prop
	return trades

var trade_stacks:Node3D
var stack_signature:=[ ]

func show_warehouse_load(site:Dictionary,goods:Dictionary)->void:
	var grain:=minf(4.,ceilf(float(goods.get("grain",0))/4.))
	var mixed:=0.
	for key:String in goods:
		if key!="grain":mixed+=float(goods[key])
	var crates:=mini(4,ceili(mixed/5.))
	var stamp:=[site.get("x",0),site.get("z",0),site.get("buildingRotationV228",0),site.type if not site.is_empty() else "",int(grain),crates]
	if stamp==stack_signature:return
	stack_signature=stamp
	if is_instance_valid(trade_stacks):trade_stacks.queue_free()
	trade_stacks=null
	if site.is_empty() or (grain<=0. and crates==0):return
	trade_stacks=Node3D.new();trade_stacks.name="MerchantWarehouseLoad";add_child(trade_stacks)
	var d:=LocalNavigation.door(site)
	var entry:=Vector2(d.x,d.z)
	var outward:=Vector2(site.x,site.z).direction_to(entry)
	var side:=outward.orthogonal()
	for i in int(grain)+crates:
		var at:=entry+side*(2.3+float(i%4)*1.15)+outward*(1.45+float(i/4)*1.05)
		var model:Node3D=(preload("res://assets/house_items/grain.glb") if i<int(grain) else preload("res://assets/house_items/crate.glb")).instantiate()
		var bounds:=preload("res://scripts/household_exterior.gd").furniture_bounds(model,Transform3D.IDENTITY)
		var scale_factor:=.86/maxf(.1,maxf(bounds.size.x,bounds.size.y))
		model.scale*=scale_factor
		model.position=Vector3(at.x,display_height(at.x,at.y),at.y)
		trade_stacks.add_child(model)

func track_construction(model:Node3D,b:Dictionary,design:Dictionary)->void:
	var duration := float(b.get("buildTimeV1757",EconomyData.data.buildings.get(b.type,{}).get("time",100)))*construction_tempo()
	var base_scale:=model.scale.y
	var ratio:=clampf(float(b.get("progress",0))/maxf(1.0,duration),0,1)
	var state:=EarlyBuild.prepare(model,design)
	if not state.is_empty():
		EarlyBuild.update(state,ratio)
	else:
		model.scale.y*=0.15+0.85*ratio
	construction_models.append({"model":model,"building":b,"duration":duration,"base_scale":base_scale,"early":state})

## What the houses of a tile look like. A tile keeps the stamp of what it shows, whoever
## asked for it, so that crossing its border never builds the same houses again.
static func building_stamp(buildings: Array,age: int) -> int:
	var data: Array=[clampi(age,0,6)]
	for b:Dictionary in buildings:
		data.append([b.get("type",""),b.get("x",0),b.get("z",0),b.get("ready",false),float(b.get("hp",0))>0,b.get("virtual",false),b.get("disabled",false),b.get("buildingRotationV228",0),b.get("shoreAngle",0),b.get("width",0),b.get("depth",0),b.get("baseY"),b.get("shellType",""),b.get("shellScale",[]),b.get("houseUpgradeLevelV218",0),b.get("woodFortTierV1757",0),b.get("fortificationFinish",0),b.get("fortificationEra",0),b.get("palisadeSpanV167",7),b.get("wallAngleV175",0),b.get("wallStair",false),b.get("fittings",{}),b.get("edge",{}),b.get("retainedLot",[]),b.get("houseDesignV354",{})])
	return hash(data)

static func hall_stamp(hall: Dictionary,age: int) -> int:
	return hash([float(hall.get("x",0)),float(hall.get("z",0)),float(hall.get("buildingRotationV228",0)),clampi(age,0,6),hall.get("houseDesignV354",{})])

## Brings the houses up to date, and only if something has changed. True when it had to.
## A town that comes into sight is raised a few houses in each frame and shown when it is
## whole. `arrivals` holds what still has to be done; a step may run again until it returns
## true.
signal go_on
var arrivals:Array[Callable]=[]
var raising:=false
var pace:=0

func arrive_more(budget:=4000) -> void:
	pace=Time.get_ticks_usec()+budget
	while not arrivals.is_empty():
		if arrivals[0].call():arrivals.pop_front()
		if Time.get_ticks_usec()>pace:return

func finish_arrival() -> void:
	hurry=true
	while not arrivals.is_empty():arrive_more(1000000000)
	finish_raising()

func finish_raising() -> void:
	pace=Time.get_ticks_usec()+1000000000
	hurry=true
	while raising:go_on.emit()
	hurry=false

## Houses whose shape does not depend on their neighbours are built beside the picture.
var hurry:=false
static func made_beside(b: Dictionary) -> bool:
	return b.type not in ["hall","bridge","dock"] and not b.type in Waterfront.TYPES+GreatWorks.TYPES and not preload("res://scripts/fortification_profile.gd").uses_model(b)

# A tile may be retired halfway through arrival. Models still waiting for a
# parent (also those superseded by a kept house) are owned by this batch.
var pending_houses:={}
func release_house_batch()->void:
	var batch:=pending_houses
	pending_houses={}
	for model in batch.values():
		if is_instance_valid(model):model.free()
	batch.clear()

func make_house(made: Dictionary,index: int,b: Dictionary,plan: Dictionary,age: int) -> void:
	if not is_same(made,pending_houses) or made.has(index):return
	var shell:String=b.get("shellType",b.type)
	var model:=create_designed_building(shell,age,plan,int(b.get("woodFortTierV1757",1)),PaintedMaterials.variant_at(tree_cell,Vector2(b.x,b.z),shell),b.get("inlandCoast",false))
	# The town was finished in haste, or the house no longer stands: nobody waits for it.
	if not is_same(made,pending_houses) or made.has(index):
		if model!=null:model.free()
	else:made[index]=model

## One step of `arrivals`: raise the houses, a few at a time.
func raise_town(city: Dictionary,age: int,started: Dictionary) -> bool:
	if not started.has("begun"):
		started.begun=true
		sync_buildings(city,age,true)
	elif raising:go_on.emit()
	return not raising

func refresh_buildings(city: Dictionary,age: int) -> bool:
	if raising or not arrivals.is_empty():return false
	if int(get_meta("live_city_stamp",-1))==building_stamp(city.economy.buildings,age):return false
	for hall:Dictionary in city.economy.buildings:
		if hall.get("type","")!="hall" or hall.get("virtual",false):continue
		if int(get_meta("live_hall_stamp",-1))!=hall_stamp(hall,age):
			place_hall(hall.x,hall.z,age,float(hall.get("buildingRotationV228",0)),hall.get("houseDesignV354",{}))
		break
	sync_buildings(city,age)
	return true

## Finished houses are kept when a tile is brought up to date, unless the plot of one within
## this many metres has changed: a new hut must not build the whole town again.
const KEEP_CLEAR:=30.0
var kept_houses:Dictionary={}
var built_ground:=0
var known_plots:Dictionary={}

## Walls stand in one row with their neighbours, also those of the next tile, and so do the
## works of a harbour. They stay as long as nothing in the row has changed.
var wall_stamp:=0
var port_stamp:=0
var walls_stand:=false
var port_stands:=false
var wall_parts:Array=[]
var wall_foot:Array=[]
const PASSING:=["hp","progress","workThisTick","status","workers","builders","total","log","stock","damage","lastHit","lastLandedAt","lastLandedKind","unloadUntil","unloadStart"]

static func row_stamp(buildings: Array,kinds: Array,age: int) -> int:
	var rows:=[age]
	for b:Dictionary in buildings:
		if b.get("type","") not in kinds:continue
		var look:=b.duplicate();look.up=float(b.get("hp",0))>0
		for key:String in PASSING:look.erase(key)
		rows.append(look)
	return hash(rows)

func can_keep(b: Dictionary) -> bool:
	if not b.get("ready",false) or b.type in ["hall","bridge"]:return false
	if b.type=="dock" or b.type in Waterfront.TYPES:return port_stands
	return walls_stand or b.type not in Fortifications.TYPES

## What the neighbours of a house see of it: its place and its plot, finished or not.
static func plot_key(b: Dictionary) -> int:
	return hash([b.get("type",""),b.get("shellType",""),float(b.get("x",0)),float(b.get("z",0)),b.get("virtual",false),float(b.get("hp",0))>0,float(b.get("buildingRotationV228",0)),float(b.get("wallAngleV175",0)),b.get("shoreAngle",0),b.get("width",0),b.get("depth",0),b.get("woodFortTierV1757",0),b.get("palisadeSpanV167",7),b.get("houseDesignV354",{}),b.get("retainedLot",[])])

func house_key(b: Dictionary,plan: Dictionary,age: int) -> int:
	var x:=float(b.get("x",0));var z:=float(b.get("z",0))
	var land:=[display_height(x,z),display_height(x+9.,z),display_height(x-9.,z),display_height(x,z+9.),display_height(x,z-9.)]
	return hash([plot_key(b),b.get("ready",false),b.get("disabled",false),b.get("wallAxis",false),b.get("shellScale",[]),b.get("houseUpgradeLevelV218",0),b.get("fortificationFinish",0),b.get("inlandCoast",false),b.get("baseY"),land,plan,age])

func sync_buildings(city: Dictionary,age:=0,slowly:=false) -> void:
	if raising:finish_raising()
	var beside:=slowly and spreading();var made:={}
	if slowly:
		# The town goes on living meanwhile; this pass keeps to the houses it began with.
		raising=true
		city=city.duplicate();city.economy=city.economy.duplicate();city.economy.buildings=city.economy.buildings.duplicate()
	set_meta("live_city_stamp",building_stamp(city.economy.buildings,age))
	var ground:=hash([heights,visual_heights,resource_places.shown if is_instance_valid(resource_places) and "shown" in resource_places else 0])
	if ground!=built_ground:
		# On other ground every wall, yard and terrace has to be fitted again.
		built_ground=ground;wall_stamp=0;port_stamp=0
		kept_houses.clear();house_traces.clear();laid_yards.clear();set_meta("wall_foot",{})
	preload("res://scripts/tailor_outfits.gd").set_city(city)
	var fort_neighbors:Array=city.economy.buildings;var owner_node:Node=get_parent()
	while owner_node!=null:
		if owner_node.has_method("fortification_neighbors"):
			fort_neighbors=owner_node.fortification_neighbors(city);break
		owner_node=owner_node.get_parent()
	visual_period=clampi(age,0,6)
	var had_period_buildings:=not period_building_ground.is_empty()
	period_building_ground.clear()
	stair_surfaces.clear()
	foundation_surfaces.clear()
	foundation_sites.clear()
	for site:Dictionary in city.economy.buildings:
		if site.get("virtual",false) or float(site.get("hp",0))<=0:continue
		var title:=site
		if not site.has("retainedLot") and site.get("houseDesignV354",{}).is_empty():
			var id:=building_design_id(site.get("shellType",site.type),age,{})
			if not HOUSE_DESIGNS.data.get(id,{}).get("yard") is Array:continue
			title=site.merged({"houseDesignV354":Period.get_plan(id)},true)
		var parcel:=preload("res://scripts/house_site_plans.gd").saved_parcel(title)
		Foundation.index_yard(foundation_sites,Vector2(site.x,site.z),parcel)
	timber_tower_sites.clear()
	street_frontages.clear()
	var projects:=preload("res://scripts/neighbourhood_projects.gd")
	neighbourhoods=projects.completed_groups(projects.survey(city.economy.buildings))
	street_fields.clear()
	street_walls.clear()
	street_center=Vector2.ZERO
	set_meta("street_frontage_revision",int(get_meta("street_frontage_revision",0))+1)
	for crossing in river_crossings:
		if crossing.get_meta("crossing_tile",Vector2i(-1,-1))==tree_cell:
			RiverCrossing.set_period(crossing,age)
	var former:=building_root
	building_root=Node3D.new();building_root.visible=not slowly
	construction_models.clear()
	workshop_drives.clear()
	add_child(building_root)
	var trades:=household_trades(city,owner_node) if age>0 else {}
	var cover_areas: Array=[]
	var worn_shapes:=[]
	var worn_plots:={}
	var foot:=GroundBlend.new(self,age)
	var shade_at:=PackedVector3Array();var shade_tint:=PackedColorArray()
	var fort_models:Dictionary={}
	var yard_walls:=preload("res://scripts/shared_yard_walls.gd").effective(city.economy.buildings)
	yard_collision.clear()
	for i:int in yard_walls:
		var home:Dictionary=city.economy.buildings[i]
		var shape:Dictionary=preload("res://scripts/shared_yard_walls.gd").resolved_plan(home.houseDesignV354,yard_walls[i])
		yard_collision[Vector2(home.x,home.z)]=home.merged({"houseDesignV354":shape},true)
	var plans:Array=[];var keys:=PackedInt64Array();var known:={};var plots:={};var traces:={};var changes:=PackedVector2Array()
	for building_index in city.economy.buildings.size():
		if slowly and Time.get_ticks_usec()>pace:await go_on
		var b: Dictionary=city.economy.buildings[building_index]
		var plan:Dictionary=b.get("houseDesignV354",{})
		if yard_walls.has(building_index):plan=yard_collision[Vector2(b.x,b.z)].houseDesignV354
		if b.get("shellType",b.type)=="house" and age>0 and b.get("ready",false):
			var id:=building_design_id("house",age,plan)
			if Period.age_of(id)>0:
				plan=(plan if saved_design_id("house",plan)==id else Period.get_plan(id)).duplicate()
				var door:=LocalNavigation.door(b)
				plan.yardTrade=trades.get(Vector2i(roundi(door.x),roundi(door.z)),"")
				plan.yardProsperous=int(b.get("houseUpgradeLevelV218",0))>0 or (age==2 and int(plan.get("siteShape",-1))==2)
		var key:=house_key(b,plan,age)
		plans.append(plan);keys.append(key);known[key]=null
		plots[plot_key(b)]=Vector2(b.get("x",0),b.get("z",0))
	for key:int in plots:
		if not known_plots.has(key):changes.append(plots[key])
	for key:int in known_plots:
		if not plots.has(key):changes.append(known_plots[key])
	known_plots=plots
	var wall_row:=row_stamp(fort_neighbors,Fortifications.TYPES,age)
	var dropped:=0
	if beside:
		pending_houses=made
		var host:=main_scene();dropped=host.aside.dropped
		for building_index in city.economy.buildings.size():
			var b: Dictionary=city.economy.buildings[building_index]
			if b.get("virtual",false) or float(b.get("hp",0))<=0 or not made_beside(b):continue
			host.aside.submit_look(make_house.bind(made,building_index,b,plans[building_index],age),[self])
	walls_stand=wall_row==wall_stamp and former!=null
	wall_stamp=wall_row
	var port_row:=row_stamp(city.economy.buildings,Waterfront.TYPES+["dock"],age)
	port_stands=port_row==port_stamp and former!=null
	port_stamp=port_row
	for building_index in city.economy.buildings.size():
		if slowly and Time.get_ticks_usec()>pace:await go_on
		var b: Dictionary=city.economy.buildings[building_index]
		if not b.get("virtual",false) and float(b.get("hp",0))>0:
			var clearance: Variant=LocalNavigation.clearance(b)
			var rx: float=(float(clearance.rx) if clearance!=null else 3.6)+0.5
			var rz: float=(float(clearance.rz) if clearance!=null else 3.5)+0.5
			var area:Dictionary={"x":float(b.x),"z":float(b.z),"rx":rx,"rz":rz}
			if b.type=="field":
				area.rx=maxf(.1,float(b.get("width",16))*.5-.25)
				area.rz=maxf(.1,float(b.get("depth",16))*.5-.25)
				area.yaw=float(b.get("buildingRotationV228",0.))
			elif b.type=="quay" and b.has("edge"):
				# Nothing grows through the deck and its ramp.
				var middle:=Waterfront.at(b,.5,(Waterfront.BACK+Waterfront.RAMP-Waterfront.FRONT)*.5)
				area={"x":middle.x,"z":middle.y,"rx":float(b.edge.l)*.5+.4,"rz":(Waterfront.FRONT+Waterfront.BACK+Waterfront.RAMP)*.5,"yaw":float(b.shoreAngle)}
			elif b.type=="dock" and b.has("landEntry") and b.has("shoreAngle"):
				var end:=Vector2(b.landEntry.x,b.landEntry.z);var from:=Vector2(b.x,b.z)
				var way:=(end+from)*.5
				cover_areas.append({"x":way.x,"z":way.y,"rx":1.5,"rz":end.distance_to(from)*.5,"yaw":atan2(end.x-from.x,end.y-from.y)})
			cover_areas.append(area)
		if b.type=="hall" and is_instance_valid(hall_model) and not b.get("virtual",false) and float(b.get("hp",0))>0:
			street_center=Vector2(b.x,b.z)
			var hall_design:=placed_design(hall_model,b.get("houseDesignV354",{}))
			# The hall predates the building pass. Adjust its stairs to the current neighbours.
			if hall_model.get_meta("terraced_yard",false):
				hall_model.position.y=display_height(b.x,b.z)
				Foundation.fit(hall_model,hall_design,display_height,foundation_sites)
			if EarlyBuild.supported(hall_model):
				var shell:=hall_model.get_child(0)
				var completed:bool=b.get("ready",true)
				for vapor in hall_model.find_children("PeriodVapor","",true,false):vapor.visible=completed
				if not completed:
					track_construction(hall_model,b,hall_design)
				elif shell.has_meta("raising_job"):
					var finished:Dictionary=shell.get_meta("raising_job")
					EarlyBuild.update(finished,1.)
					if is_instance_valid(finished.frame):finished.frame.free()
					shell.remove_meta("raising_job")
			var trace:=trace_house(hall_model,b,hall_design)
			period_building_ground.append_array(trace[0]);worn_shapes.append_array(trace[1])
			if trace[2]:worn_plots[Vector2(b.x,b.z)]=true
			shade_at.append_array(trace[3]);shade_tint.append_array(trace[4])
			register_stair_surfaces(hall_model)
			foot.add(hall_model,b,hall_design)
		if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type=="hall":continue
		if b.type=="bridge" and b.get("ready",false):
			for crossing in river_crossings:
				if crossing.get_meta("crossing_tile",Vector2i(-1,-1))==tree_cell:
					add_bridge_fittings(crossing,b.get("houseDesignV354",{}),age,building_index)
			continue
		var plan:Dictionary=plans[building_index]
		var model:=keep_house(b,keys[building_index],changes)
		var kept:=model!=null
		var ready_made:Node3D=null
		if beside and not kept and made_beside(b):
			var asked:=Time.get_ticks_msec()
			while not made.has(building_index) and not hurry and main_scene().aside.dropped==dropped:
				if Time.get_ticks_msec()-asked>4000:dropped=-1;break
				await go_on
			ready_made=made.get(building_index);made[building_index]=null
		if not kept:
			clear_area(b.x,b.z,LocalNavigation.clearance(b))
			var y := display_height(b.x,b.z)
			var shell:String=b.get("shellType",b.type)
			var variation:=PaintedMaterials.variant_at(tree_cell,Vector2(b.x,b.z),shell)
			if preload("res://scripts/fortification_profile.gd").uses_model(b):
				model=preload("res://scripts/fortification_models.gd").create(b,age,fort_neighbors)
			elif b.type in Waterfront.TYPES:
				model=WaterfrontModels.create(b,age,variation,city.economy.buildings)
			elif b.type in GreatWorks.TYPES:
				model=GreatWorks.create(b.type,age,variation,b.get("ready",false))
			elif b.type=="dock":
				model=dock_model(age,plan,variation,b.get("ready",false),false,WaterfrontModels.jetty_reach(b,city.economy.buildings))
			elif ready_made!=null:model=ready_made
			else:
				model=create_designed_building(shell,age,plan,int(b.get("woodFortTierV1757",1)),variation,b.get("inlandCoast",false))
			if model==null:
				continue
			if b.type=="field":
				fit_field(model,float(b.get("width",16)),float(b.get("depth",16)))
			elif b.get("shellScale") is Array and b.shellScale.size()==3:
				model.scale*=Vector3(b.shellScale[0],b.shellScale[1],b.shellScale[2])
			elif b.type=="house" and int(b.get("houseUpgradeLevelV218",0))>=1:
				model.scale*=Vector3(1.,1.42,1.) if b.get("houseDesignV354",{}).has("lotOrigin") else Vector3(1.12,1.42,1.10)
			if b.has("baseY"):
				y=y+float(b.baseY)-Terrain.detail_height(heights,b.x,b.z) if b.get("riverBankV276",false) else float(b.baseY)
			model.position=Vector3(b.x,y,b.z)
			configure_wall_transform(model,b)
		model.name="Building_"+str(building_index)
		building_root.add_child(model)
		known[keys[building_index]]=model
		if not kept and b.get("ready",false) and b.type in Fortifications.TYPES:walls_stand=false
		if b.type=="dock" and not kept:WaterfrontModels.add_approach(model,b,age,display_height)
		var design:=placed_design(model,plan) if b.type not in ["field","bridge","dock"]+Waterfront.TYPES+GreatWorks.TYPES else {}
		if not kept and not b.has("baseY"):Foundation.fit(model,design,display_height,foundation_sites)
		var trace:Array=house_traces.get(keys[building_index],[]) if kept else []
		if trace.is_empty():trace=trace_house(model,b,design)
		traces[keys[building_index]]=trace
		period_building_ground.append_array(trace[0]);worn_shapes.append_array(trace[1])
		if trace[2]:worn_plots[Vector2(b.x,b.z)]=true
		shade_at.append_array(trace[3]);shade_tint.append_array(trace[4])
		foot.add(model,b,design)
		model.set_meta("building_index",building_index)
		var ready: bool=b.get("ready",false)
		if ready and not kept:
			if b.type in ["story_circle","theater"]:CultureVenues.attach_court_ground(model,b.type,age,display_height)
			if not b.get("disabled",false):
				var shell:=str(b.get("shellType",b.type))
				add_hearth_smoke(model,shell,age,PaintedMaterials.variant_at(tree_cell,Vector2(b.x,b.z),shell))
		if ready:
			if not b.get("disabled",false) and preload("res://scripts/fortification_profile.gd").uses_model(b):fort_models[building_index]=model
			register_stair_surfaces(model)
			var profile=preload("res://scripts/fortification_profile.gd")
			if b.type=="watchtower" and profile.uses_model(b):
				var small: bool=profile.small_tower(b)
				timber_tower_sites[Vector2(b.x,b.z)]={"model":model,"layout":profile.timber_tower_layout(small),"floor":profile.floor_height(b,age),"small":small}
		if ready and b.type in Fortifications.WALLS:
			street_walls.append(b)
		if b.type=="field" and not kept:
			conform_field(model,ready or EarlyBuild.supported(model))
		if not ready and (EarlyBuild.supported(model) or (not b.has("shellType") and b.type!="field")):
			# The terrace is already built. It stays level through both the
			# staged construction sequence and the scaled legacy shell.
			var footing:=model.get_node_or_null("HouseFoundation") as Node3D
			if footing!=null:
				Foundation.register(model,foundation_surfaces)
				footing.reparent(building_root)
			track_construction(model,b,design)
		if b.type=="field":
			street_fields.append(b)
		else:
			if not kept:conform_designed_yard(model)
			if ready:add_street_frontage(model,b)
		if ready and b.type in WorkshopDrives.KINDS:
			workshop_drives.register(model,b.type,building_index)

	if beside:release_house_batch()
	if slowly:await go_on
	kept_houses=known;house_traces=traces
	var sea:=get_node_or_null("SeaSurface") as MeshInstance3D
	if sea!=null:
		var local_pools:=Waterfront.pools(city.economy.buildings)
		var parent:=get_parent()
		if parent!=null and parent.has_method("refresh_harbor_pools"):
			parent.refresh_harbor_pools(tree_cell,sea.material_override,local_pools)
		else:DetailOcean.dredge(sea.material_override,local_pools)
	if not walls_stand:
		ramparts.rebuild(city.economy.buildings,fort_models,age,display_height)
		patrol_revision=-1
	if slowly:await go_on
	if not shade_at.is_empty():ContactShades.install(building_root,shade_at,shade_tint)
	if is_instance_valid(resource_places) and "yards" in resource_places:
		resource_places.clear_yards()
		cover_areas.append_array(resource_places.yards)
	if ground_cover!=null:
		ground_cover.set_worn_shapes(worn_shapes,worn_plots)
		ground_cover.set_areas(cover_areas)
	if slowly:await go_on
	if walls_stand:
		for part:Variant in wall_parts:
			if is_instance_valid(part) and part.get_parent()!=null:part.reparent(building_root,false)
	else:wall_foot=foot.apart(dress_ramparts.bind(city,age,fort_models,foot))
	if slowly:await go_on
	foot.merge(wall_foot)
	foot.install(building_root)
	building_root.show()
	if former!=null:former.queue_free()
	if had_period_buildings or not period_building_ground.is_empty():
		for resource in resources:
			if resource.kind=="berry" and berry_models.has(resource.id):
				berry_models[resource.id].visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not nature_hidden(resource)
	if visual_period>0:
		tree_sync_buildings=city.economy.buildings
		tree_pending=true
	raising=false

## What a house leaves on the ground around it: its floors, its bare plot and the shade at
## the foot of its walls. Measured once as long as the house stands.
var house_traces:Dictionary={}
func trace_house(model: Node3D,b: Dictionary,design: Dictionary) -> Array:
	var floors:=period_building_ground;period_building_ground=[]
	add_period_building_ground(model,design)
	var ground:=period_building_ground;period_building_ground=floors
	var bare:=[]
	var worn: bool=b.type not in Fortifications.WALLS and note_worn_ground(model,design,bare)
	var dark:=SurfaceTool.new();dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	if ContactShades.add_building(dark,self,model,b,design)<1:return [ground,bare,worn,PackedVector3Array(),PackedColorArray()]
	var arrays:=dark.commit_to_arrays()
	return [ground,bare,worn,arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_COLOR]]

## The house that stands here already, taken out of the former town.
func keep_house(b: Dictionary,key: int,changes: PackedVector2Array) -> Node3D:
	if not can_keep(b):return null
	var model:Variant=kept_houses.get(key)
	if not is_instance_valid(model) or model.is_queued_for_deletion() or model.get_parent()==null:return null
	if b.type not in Fortifications.TYPES+Waterfront.TYPES+["dock"]:
		var here:=Vector2(b.x,b.z)
		for at in changes:
			if at.distance_squared_to(here)<KEEP_CLEAR*KEEP_CLEAR:return null
	kept_houses[key]=null
	model.get_parent().remove_child(model)
	return model

## Colours, gear and earthworks of the walls, and somebody to shut the gates.
func dress_ramparts(city:Dictionary,age:int,models:Dictionary,foot)->void:
	var gear=Dressing.new(self,age,foot)
	var gates:=[]
	for i:int in models:
		var b:Dictionary=city.economy.buildings[i]
		gear.add(models[i],b,city.economy.buildings)
		var leaves:Node=models[i].get_node_or_null("GateLeaves")
		if leaves!=null:gates.append({"leaves":leaves,"at":Vector2(b.x,b.z)})
	var before:=building_root.get_child_count()
	gear.install(building_root)
	if not gates.is_empty():
		var watch:=GateWatch.new()
		building_root.add_child(watch)
		watch.setup(self,city,gates)
		if watch.host!=null:watch.tend(true)
	wall_parts=building_root.get_children().slice(before)

# The river supplies the full-length span. Position edited fittings on its
# actual sloping deck without stretching the objects to the length of the river.
func add_bridge_fittings(crossing:Node3D,plan:Dictionary,age:int,index:int)->void:
	var items:Array=plan.get("items",[])
	if items.is_empty() or not plan.get("plot") is Array:return
	var corners:=PackedVector2Array()
	for corner:Dictionary in plan.plot:corners.append(HousePlanModel.Plan.point(corner))
	if corners.size()<3:return
	var bounds:=Rect2(corners[0],Vector2.ZERO)
	for corner in corners:bounds=bounds.expand(corner)
	if not bounds.has_area():return
	var stretch:=crossing.transform.basis.get_scale().abs()
	var length:=stretch.x*2.55
	var width:=minf(stretch.z,4.8 if age==1 else 5.4)
	for item:Dictionary in items:
		if item.type=="bridgeSpan":continue
		var point:=HousePlanModel.Plan.point(item.point)
		var offset:=(point-bounds.get_center())/bounds.size
		var crown:=maxf(0.,1.-4.*offset.x*offset.x)
		var height:=.7*crown+.1
		if age==1:height=.07*clampf(width/4.3,.25,1.5)+.82*crown
		if age==2:height=.2*clampf(width/4.8,.22,1.25)+1.25*crown
		var equipment:Dictionary={"id":plan.id,"items":[{"type":item.type,"point":{"x":480,"y":310}}],"lotOrigin":{"x":480,"y":310},"periodStyle":age,"openSite":true}
		var model:=HousePlanModel.from_design(equipment,0,true)
		building_root.add_child(model)
		var deck:=crossing.global_transform.orthonormalized()
		model.global_transform=deck*Transform3D(Basis.IDENTITY,Vector3(offset.x*length,height,offset.y*width))
		model.set_meta("building_index",index)

func mesh_hit_distance(node: Node,origin: Vector3,direction: Vector3) -> float:
	# A storey-wide facing spans the courtyard. Keep using the pierced
	# wall cores and their per-piece pick bounds under the facing.
	if node.has_meta("wall_sculpt"):return INF
	var nearest:=INF
	if node is MeshInstance3D and node.is_visible_in_tree() and node.mesh!=null and absf(node.global_transform.basis.determinant())>0.00000001:
		var inverse: Transform3D=node.global_transform.affine_inverse()
		var local_origin: Vector3=inverse*origin;var local_direction: Vector3=inverse.basis*direction
		var broad_hit: Variant=node.get_aabb().intersects_ray(local_origin,local_direction)
		if broad_hit!=null:
			var parts: Array=node.get_meta("period_pick_bounds",[])
			if parts.is_empty():
				nearest=origin.distance_to(node.global_transform*broad_hit)
			for part: Dictionary in parts:
				var part_hit: Variant=part.box.intersects_ray(part.inverse*local_origin,part.inverse.basis*local_direction)
				if part_hit!=null:nearest=minf(nearest,origin.distance_to(node.global_transform*(part.pose*part_hit)))
	for child in node.get_children():nearest=minf(nearest,mesh_hit_distance(child,origin,direction))
	return nearest

func pick_building(camera: Camera3D,screen: Vector2,buildings: Array) -> int:
	var origin:=camera.project_ray_origin(screen);var direction:=camera.project_ray_normal(screen)
	var selected:=-1;var distance:=INF
	if is_instance_valid(hall_model):
		var hall_distance:=mesh_hit_distance(hall_model,origin,direction)
		if is_finite(hall_distance):
			for i in buildings.size():
				if buildings[i].type=="hall" and not buildings[i].get("virtual",false) and float(buildings[i].get("hp",0))>0:selected=i;distance=hall_distance;break
	var bridge_index:=-1
	for i in buildings.size():
		if buildings[i].type=="bridge" and buildings[i].get("ready",false) and float(buildings[i].get("hp",0))>0:bridge_index=i;break
	if bridge_index>=0:
		for crossing in find_children("BridgeCrossing*","",true,false):
			if crossing.get_meta("crossing_tile",Vector2i(-1,-1))!=tree_cell:continue
			var bridge_distance:=mesh_hit_distance(crossing,origin,direction)
			if bridge_distance<distance:selected=bridge_index;distance=bridge_distance
	if is_instance_valid(building_root):
		for child in building_root.get_children():
			var building_index:=int(child.get_meta("building_index",-1))
			if building_index<0 or building_index>=buildings.size():continue
			var hit:=mesh_hit_distance(child,origin,direction)
			if hit<distance:selected=building_index;distance=hit
	return selected

func clear_area(x: float,z: float,size: Variant) -> void:
	var rx := maxf(3.6,size.rx if size!=null else 0)+0.5
	var rz := maxf(3.5,size.rz if size!=null else 0)+0.5
	for resource in resources:
		if resource.kind!="tree":continue
		if absf(resource.x-x)<rx and absf(resource.z-z)<rz:
			resource.removed=true;resource.cleared=true;resource.amount=0
			hide_tree(resource.id)

## Dressing a new figure takes several milliseconds. The live game lets a few appear in
## each frame instead of a whole crew at once.
var newcomers:=1000000

func update_builder(city: Dictionary,time: float,age:=0,nav=null) -> void:
	var agents: Array=city.get("builderAgents",[])
	# The visible list is filtered by district. When one builder crosses
	# the border, the remaining people keep their rigs and stride phase.
	var visible_agents:Array[Dictionary]=[]
	for index in agents.size():
		var worker:Dictionary=agents[index]
		var count:=visible_agents.size()
		var key:=str(worker.get("workerKey","builder:%d"%index))
		if count>=builder_keys.size() or builder_keys[count]!=key:
			var old:=builder_keys.find(key,count)
			if old>=0:
				builder_people.insert(count,builder_people.pop_at(old))
				builder_motions.insert(count,builder_motions.pop_at(old))
				builder_keys.insert(count,builder_keys.pop_at(old))
			else:
				if newcomers<=0:continue
				newcomers-=1
				var model:Node3D=Humans.resident(Humans.pick_body(key,"builder"),age,"builder",Humans.stable_hash(key),city)
				model.scale=Vector3.ONE*1.66
				add_child(model)
				Humans.equip_job(model,"builder",age)
				var pack:=Equipment.load_for(model,"builder")
				if pack!=null:model.set_meta("job_load",pack)
				builder_people.insert(count,model)
				builder_motions.insert(count,Motion.new())
				builder_keys.insert(count,key)
		visible_agents.append(worker)
	while builder_people.size()>visible_agents.size():
		var retired:Node3D=builder_people.pop_back()
		retired.hide()
		retired.queue_free()
		builder_motions.pop_back()
		smooth_points.erase(builder_keys.pop_back())
	builder_person=null if builder_people.is_empty() else builder_people[0]
	for i in builder_people.size():
		var person: Node3D=builder_people[i]
		var worker: Dictionary=visible_agents[i]
		person.visible=worker.get("visible",true) and not worker.get("offDuty",false)
		if not person.visible:
			smooth_points.erase(builder_keys[i])
			continue
		var shown:=smooth_point(builder_keys[i],Vector2(worker.x,worker.z),time)
		person.position=Vector3(shown.x,display_height(shown.x,shown.y),shown.y)
		# Measure the visible path, including the final sidestep out of
		# the doorway. Otherwise the worker hammers while sliding sideways.
		if nav!=null:
			shown=place_visible_person(person,shown,builder_keys[i],nav,time,not worker.get("moving",false))
		person.rotation.y=float(worker.get("heading",0))
		var action: String="carry" if maxf(float(worker.get("carried",0)),float(worker.get("materialLoad",0)))>0 else (str(worker.get("action","")) if worker.get("working",false) else "")
		Humans.set_era(person,age)
		if person.has_meta("job_tool"):person.get_meta("job_tool").visible=action!="carry" and Humans.tool_visible(person,age)
		if person.has_meta("job_load"):person.get_meta("job_load").visible=action=="carry"
		var motion: HumanMotion=builder_motions[i]
		var distance:=motion.distance_at(shown)
		var walking:=walking_to_stop(motion,time,distance,worker)
		if action=="build" and worker.has("buildSite"):
			var to_site:=Vector2(worker.buildSite.x,worker.buildSite.z)-shown
			if to_site.length_squared()>0.01:
				person.rotation.y=atan2(to_site.x,to_site.y)
			# Finish the approach and turn before starting a hammer stroke.
			if walking or (motion.visual_yaw!=null and absf(angle_difference(float(motion.visual_yaw),person.rotation.y))>0.6):
				action=""
		motion.apply(person,time,walking,action,1.0,distance,step_support)
		if person.visible and motion.impact:Feedback.work_sound(self,person.position,"chop")   # vasar puidul

var shipyard_work=preload("res://scripts/shipyard_work.gd").new()
var port_view=preload("res://scripts/port_view.gd").new()

const CivicWatch=preload("res://scripts/civic_watch.gd")
const CivicPatrol=preload("res://scripts/civic_patrol.gd")
const CivicArt=preload("res://scripts/civic_art.gd")
var patrol_plan:=CivicPatrol.new()
var patrol_revision:=-1
var patrol_public_revision:=-1
var patrol_models:Dictionary={}
var patrol_agents:Dictionary={}
var patrol_motion:Dictionary={}
var patrol_navigators:Dictionary={}

# A customs stop borrows the guard already stationed at this gate.
# It never adds a defender or charges the merchant again.
var wagon_stop:=Vector2.ZERO
var wagon_until:=-1.
func inspect_wagon(point:Vector2,now:float)->void:
	wagon_stop=point
	wagon_until=now+.35

# Adjacent district views take turns. Count the skipped simulation
# time, without teleporting a patrol after a long visibility gap.
var patrol_time:float=-1.
func patrol_delta(now:float,frame_delta:float)->float:
	var span:=now-patrol_time
	var step:=span if patrol_time>=0. and span>=0. and span<=.35 else frame_delta
	patrol_time=now
	return step

func update_civic_patrol(parent:Dictionary,site:Dictionary,now:float,dt:float,age:int,base:LocalNavigation)->void:
	dt=patrol_delta(now,dt)
	if patrol_revision!=base.revision or patrol_public_revision!=int(site.world.get("publicRevision",0)):
		patrol_plan.plan(site,ramparts.patrol_spans)
		patrol_revision=base.revision
		patrol_public_revision=int(site.world.get("publicRevision",0))
		for agent:Dictionary in patrol_agents.values():agent.erase("target")
	var night:=CivicArt.dark(commons.host.daylight_hour() if commons!=null and commons.host!=null else fposmod(now/60.+8.,24.))
	var live:Dictionary={}
	for post:Dictionary in CivicWatch.display_posts(parent,site,now):
		var home_tile:=int(post.c)==int(site.c) and int(post.r)==int(site.r)
		var origin:=Vector2(post.x,post.z) if home_tile else Vector2(float(post.c-site.c),float(post.r-site.r)).normalized()*37.0
		for i:int in int(post.count):
			var key:="%s:%s:%s:%d" % [post.kind,post.c,post.r,i]
			var duty:=patrol_plan.duty(post,i,home_tile)
			if not patrol_models.has(key):
				var start:Variant=base.nearest({"x":origin.x+3*i,"z":origin.y+5},18)
				if start==null:continue
				var model:=CivicPatrol.model(age,int(parent.team),key)
				add_child(model)
				patrol_models[key]=model
				patrol_agents[key]={"x":start.x,"z":start.z}
				var animation:=Motion.new()
				animation.phase=(i+.45)*1.855
				patrol_motion[key]=animation
			var agent:Dictionary=patrol_agents[key]
			var person:Node3D=patrol_models[key]
			if int(person.get_meta("human_era",age))!=age:
				person.queue_free()
				person=CivicPatrol.model(age,int(parent.team),key)
				add_child(person)
				patrol_models[key]=person
				patrol_motion[key]=Motion.new()
			person.visible=true
			live[key]=true
			var moving:=false
			if duty.role=="wall":
				var step:=CivicPatrol.wall_step(duty.span,now)
				person.position=step.position
				person.rotation.y=step.heading
				moving=step.walking
			else:
				if not patrol_navigators.has(key) or int(patrol_navigators[key].revision)!=base.revision:
					patrol_navigators[key]={"revision":base.revision,"nav":base.clone_for_agent()}
				var nav:LocalNavigation=patrol_navigators[key].nav
				nav.trail_time=base.trail_time
				patrol_plan.street_step(agent,nav,duty,now,dt)
				person.position=Vector3(agent.x,step_support(agent.x,agent.z,person.position.y),agent.z)
				person.rotation.y=float(agent.get("heading",0.0))
				moving=agent.get("moving",false)
			agent.role=duty.role
			var motion:HumanMotion=patrol_motion[key]
			var support:=Callable() if duty.role=="wall" else Callable(self,"step_support")
			var at:=Vector2(person.position.x,person.position.z)
			var inspecting:bool=duty.role=="gate" and not moving and now<=wagon_until and at.distance_squared_to(wagon_stop)<64.
			if inspecting:person.rotation.y=atan2(wagon_stop.x-at.x,wagon_stop.y-at.y)
			motion.apply(person,now,moving,"" if moving else ("talk" if inspecting else "watch_scan"),1.,motion.distance_at(at),support)
			CivicArt.carry_light(person,age,night,now,live.size()<=2)
	for key:String in patrol_models:
		if not live.has(key):patrol_models[key].visible=false

func update_trainer(city: Dictionary,time: float,age:=0) -> void:
	shipyard_work.update(self,city,age)
	var worker: Variant=city.get("trainingAgent")
	if not worker is Dictionary or not worker.get("visible",true) or int(worker.get("c",city.c))!=int(city.c) or int(worker.get("r",city.r))!=int(city.r):
		if trainer_person!=null:trainer_person.visible=false
		return
	if trainer_person==null:
		trainer_person=Humans.resident("man",age,"worker",7,city)
		trainer_person.scale=Vector3.ONE*1.66
		add_child(trainer_person)
		Humans.equip_job(trainer_person,"worker",age)
	trainer_person.visible=true
	Humans.set_era(trainer_person,age)
	if trainer_person.has_meta("job_tool"):trainer_person.get_meta("job_tool").visible=Humans.tool_visible(trainer_person,age)
	var at:=smooth_point("trainer",Vector2(worker.x,worker.z),time)
	trainer_person.position=Vector3(at.x,display_height(at.x,at.y),at.y)
	trainer_person.rotation.y=float(worker.get("heading",0))
	var distance:=trainer_motion.distance_at(at)
	trainer_motion.apply(trainer_person,time,walking_to_stop(trainer_motion,time,distance,worker),str(worker.get("action","")) if worker.get("working",false) else "",1.,distance,step_support)
	var fitting:bool=worker.get("working",false) and worker.get("action","")=="sew" and not city.get("training",[]).is_empty()
	if fitting and trainer_person.has_meta("job_tool"):trainer_person.get_meta("job_tool").hide()
	preload("res://scripts/equipment_fitting.gd").show(trainer_person,city.training[0] if fitting else {},fitting)


static func tree_transform(resource: Dictionary,terrain_heights: Array,now: float,visual:=PackedVector4Array()) -> Transform3D:
	if resource.get("removed",false):return Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO)
	var growth:=1.0
	if float(resource.get("matureAt",0))>now:
		var planted: float=resource.get("plantedAt",now)
		growth=clampf((now-planted)/maxf(1,float(resource.matureAt)-planted),0,1)
	var size:=0.22+0.78*growth
	# The original renderer applies a later sapling override independently of
	# the 480-second gameplay maturity timer.
	if resource.has("plantedAt"):size=0.25+0.75*minf(1.0,(now-float(resource.plantedAt))/20.0)
	return Transform3D(Basis().scaled(Vector3.ONE*size),Vector3(resource.x,Terrain.visual_rendered_height(terrain_heights,visual,resource.x,resource.z),resource.z))

func open_glades(list: Array) -> void:
	var added:=list.filter(func(glade):return not glade in landscape_glades)
	if added.is_empty():return
	landscape_glades.append_array(added)
	var kept:Array=[]
	for entry in fill_trees:
		var atlas:=Terrain.Grid.center(tree_cell.x,tree_cell.y)+Vector2(entry.x,entry.z)/Vector2(4.5,3.9)
		if preload("res://scripts/landform_layout.gd").in_glade(atlas,added):set_tree_transform(entry.key,int(entry.index),HIDDEN_TREE_TRANSFORM)
		else:kept.append(entry)
	fill_trees=kept;tree_pending=true
	for id in tree_companions:
		var companion:Dictionary=tree_companions[id];companion.y=display_height(companion.x,companion.z)

func start_forest_fill() -> void:
	if tree_mountain or tree_biome in ["sea","snow","snow_mountain","mesa"]:return
	# The first nature pass skips cleared shore trees. Reserve their hidden
	# slots before the worker adds filler trees, just as sync_resource does.
	# Otherwise the same coast gets different indices depending on timing.
	for item:Dictionary in resources:
		if item.kind=="tree" and not tree_indices.has(item.id):register_tree(item)
	# A validated layout can be drawn on the first frame. The usual resource
	# round still checks current clearances, removals and growth afterwards.
	restored_canopy=ForestFill.restore(self,main_scene())
	if restored_canopy:return
	forest_fill=ForestFill.new()
	forest_fill.setup(tree_cell,tree_seed,tree_biome in ["forest","jungle","taiga"],resources,heights.duplicate(),river_segments.duplicate(true),visual_heights)
	if not forest_fill.done:
		var job: RefCounted=forest_fill
		forest_task=WorkerThreadPool.add_task(func():
			while not job.done:job.step(256)
		,false,"Detail forest canopy")

func process_forest_fill() -> void:
	if forest_fill==null:return
	if forest_task>=0:
		if not WorkerThreadPool.is_task_completed(forest_task):return
		WorkerThreadPool.wait_for_task_completion(forest_task)
		forest_task=-1
	for entry in forest_fill.rows:
		var atlas:=Terrain.Grid.center(tree_cell.x,tree_cell.y)+Vector2(entry.x,entry.z)/Vector2(4.5,3.9)
		if preload("res://scripts/landform_layout.gd").in_glade(atlas,landscape_glades):continue
		var key:=tree_key({"id":entry.id})
		if key.is_empty():continue
		var kind: String=key.split(":")[0]
		var variant_number:=sin(float(entry.x)*12.9898+float(entry.z)*78.233)*43758.5453
		var variant:=mini(4,floori((variant_number-floorf(variant_number))*5.0))
		key=kind+":"+str(variant)
		entry.key=key;entry.index=int(tree_counts.get(key,0));tree_counts[key]=entry.index+1
		fill_trees.append(entry)
	forest_fill=null;fill_stamp="";tree_pending=true

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		Aside.going(self)
		release_house_batch()
		if is_instance_valid(made_hall.get("model")):made_hall.model.free()

func _exit_tree() -> void:
	if reparenting_tile:return
	if forest_task>=0:
		WorkerThreadPool.wait_for_task_completion(forest_task)
		forest_task=-1

func initial_trees_ready() -> bool:
	return not initial_canopy

func tree_key(resource: Dictionary,override_seed: float=-1.0) -> String:
	var seed:=float(resource.id) if override_seed<0 else override_seed
	var n:=sin(seed*127.1+93.7)*43758.5453
	var kind: String="palm" if tree_biome=="desert" and tree_river else Forest.kind(tree_biome,tree_temperature,tree_moisture,n-floorf(n))
	if kind.is_empty():return ""
	var v:=sin(seed*12.9898+seed*0.13*78.233)*43758.5453
	return kind+":"+str(mini(4,floori((v-floorf(v))*5.0)))

func register_tree(resource: Dictionary) -> void:
	if tree_indices.has(resource.id):return
	var key:=tree_key(resource)
	if key.is_empty():return
	var index:=int(tree_counts.get(key,0))
	tree_counts[key]=index+1;tree_groups[resource.id]=key;tree_indices[resource.id]=index;visible_tree_ids.append(resource.id)
	if tree_biome not in ["forest","jungle","taiga"]:return
	var id:=float(resource.id);var n:=sin(id*127.1+tree_cell.x*19.7+tree_cell.y*83.1)*43758.5453;var random:=n-floorf(n)
	var x: float=float(resource.x)+cos(random*TAU)*4.2;var z: float=float(resource.z)+sin(random*TAU)*4.2
	var y:=display_height(x,z);var base:=display_height(resource.x,resource.z)
	if absf(x)>109.5 or absf(z)>94.5 or y<0.5 or absf(y-base)>1.2 or absf(z)<18:return
	var companion_seed:=id+104729.0;var companion_key:=tree_key(resource,companion_seed)
	if companion_key.is_empty():return
	var companion_index:=int(tree_counts.get(companion_key,0));tree_counts[companion_key]=companion_index+1
	tree_companions[resource.id]={"key":companion_key,"index":companion_index,"seed":companion_seed,"x":x,"z":z,"y":y,"scale":0.66+random*0.12}

static func village_tree_mesh(species: String,variant: int,level: String) -> Mesh:
	return PaintedTrees.mesh_for(species,variant,level)

var battle_tree_material:Callable

func ensure_tree_group(key: String) -> void:
	if tree_instances.has(key):return
	var parts:=key.split(":")
	var mesh:=village_tree_mesh(parts[0],int(parts[1]),parts[2])
	var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=mesh
	var node:=MultiMeshInstance3D.new();node.multimesh=multi;add_child(node);tree_instances[key]=node
	if battle_tree_material.is_valid():node.material_override=battle_tree_material.call(mesh.surface_get_material(0))

func update_tree_lods(camera: Camera3D) -> void:
	var view_height:=get_viewport().get_visible_rect().size.y*get_window().content_scale_factor
	if not tree_lod_dirty and tree_lod_camera.is_equal_approx(camera.global_position) and is_equal_approx(tree_lod_view_height,view_height):return
	var refresh:=tree_lod_dirty
	tree_lod_camera=camera.global_position;tree_lod_view_height=view_height;tree_lod_dirty=false
	var pixel_factor:=view_height/(2.0*tan(deg_to_rad(camera.fov*0.5)))
	var camera_position:=camera.global_position
	var to_world:=global_transform
	for key in tree_transforms:
		var source: Array=tree_transforms[key]
		var count:=source.size()
		var reference_height:=float(TREE_REFERENCE_HEIGHTS[key.get_slice(":",0)])
		var states: PackedByteArray=tree_lod_levels.get(key,PackedByteArray())
		var changed:=refresh or states.size()!=count
		states.resize(count)
		var groups: Array = [[], [], [], []]
		for i in count:
			var t: Transform3D=source[i]
			var height:=reference_height*t.basis.get_scale().y
			var previous:=int(states[i])
			var level := TREE_HIDDEN
			if height>=0.001:
				var center:=to_world*(t.origin+Vector3.UP*height*0.5)
				var pixels:=height*pixel_factor/maxf(1.0,camera_position.distance_to(center))
				pixels*=0.94+0.12*fposmod(t.origin.x*0.731+t.origin.z*0.493,1.0)
				level=0
				for tier in 3:
					if pixels>TREE_TIERS[tier][1 if previous<TREE_HIDDEN and previous>tier else 0]:level=tier+1
				groups[level].append(t)
			changed=changed or level!=previous
			states[i]=level
		if not changed:continue
		for level in TREE_DETAIL_LEVELS.size():
			var transforms: Array=groups[level]
			var lod_key: String=str(key)+":"+TREE_DETAIL_LEVELS[level]
			if transforms.is_empty():
				if tree_instances.has(lod_key):tree_instances[lod_key].multimesh.visible_instance_count=0
				continue
			ensure_tree_group(lod_key)
			var mesh: MultiMesh=tree_instances[lod_key].multimesh
			# Retain a little capacity for camera movement and submit only the
			# transforms that belong to this level of detail.
			if mesh.instance_count<transforms.size():
				mesh.instance_count=mini(count,maxi(transforms.size(),16)*2)
			for i in transforms.size():mesh.set_instance_transform(i,transforms[i])
			mesh.visible_instance_count=transforms.size()
		tree_lod_levels[key]=states

func hide_tree(id: Variant) -> void:
	var key: String=tree_groups.get(id,"")
	if tree_transforms.has(key):set_tree_transform(key,int(tree_indices[id]),HIDDEN_TREE_TRANSFORM)
	if tree_companions.has(id):
		var companion: Dictionary=tree_companions[id]
		if tree_transforms.has(companion.key):set_tree_transform(companion.key,int(companion.index),HIDDEN_TREE_TRANSFORM)

func set_tree_transform(key: String,index: int,transform: Transform3D) -> void:
	var transforms: Array=tree_transforms.get(key,[])
	if index>=transforms.size():
		# Trees that joined during a round get their place in the next one.
		tree_pending=true;return
	if transforms[index]==transform:return
	transforms[index]=transform
	tree_lod_dirty=true;trunks_stale=true

## Radius of a trunk at the height of a walker, for a tree of the size in PaintedTrees.HEIGHTS.
const TRUNKS:={"oak":.42,"lime":.35,"birch":.19,"maple":.34,"willow":.44,"olive":.33,"fig":.64,"pine":.27,"spruce":.25,"cypress":.19,"palm":.22}
var trunks_near: Array[Vector3]=[]
var trunks_from:=Vector2.INF
var trunks_stale:=true
var trunks_time:=0
## A walker goes around standing trees, and always gets away from one.
func trunk_blocks(from: Vector2,to: Vector2) -> bool:
	var now:=Time.get_ticks_msec()
	if trunks_from.distance_squared_to(to)>36.0 or trunks_stale and now-trunks_time>900:
		trunks_stale=false;trunks_time=now;trunks_from=to;trunks_near.clear()
		for key: String in tree_transforms:
			var thick:=float(TRUNKS[key.get_slice(":",0)])
			for t: Transform3D in tree_transforms[key]:
				if absf(t.origin.x-to.x)>14.0 or absf(t.origin.z-to.y)>14.0 or t.basis.y.y<.12:continue
				trunks_near.append(Vector3(t.origin.x,t.origin.z,thick*t.basis.y.y+.16))
	for trunk in trunks_near:
		var middle:=Vector2(trunk.x,trunk.y);var gap:=to.distance_to(middle)
		if gap<trunk.z and gap<from.distance_to(middle):return true
	return false

func sync_tree_instances(now: float,buildings: Array=[]) -> void:
	var resized:=grow_tree_lists(now,buildings)
	var companion_obstacles:=companion_ground(buildings)
	for resource in resources:sync_tree(resource,now,companion_obstacles)
	if not fill_trees.is_empty():sync_forest_fill(buildings,resized)

func grow_tree_lists(now: float,buildings: Array) -> bool:
	tree_sync_time=now;tree_sync_buildings=buildings;tree_pending=false
	var resized:=false
	for key in tree_counts:
		var transforms: Array=tree_transforms.get(key,[])
		var previous_count:=transforms.size()
		var count:=int(tree_counts[key])
		if previous_count==count:continue
		transforms.resize(count)
		for i in range(previous_count,count):transforms[i]=HIDDEN_TREE_TRANSFORM
		tree_transforms[key]=transforms
		resized=true;tree_lod_dirty=true
	return resized

func companion_ground(buildings: Array) -> Array[Vector4]:
	var companion_obstacles: Array[Vector4]=[]
	if not tree_companions.is_empty():
		for building in buildings:
			if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
			var clearance: Variant={"rx":float(building.get("width",16))/2.0,"rz":float(building.get("depth",16))/2.0} if building.type=="field" else LocalNavigation.clearance(building)
			if clearance!=null:companion_obstacles.append(Vector4(building.x,building.z,float(clearance.rx)+5.0,float(clearance.rz)+5.0))
	return companion_obstacles

func sync_tree(resource: Dictionary,now: float,companion_obstacles: Array[Vector4]) -> void:
	if resource.kind!="tree" or not tree_indices.has(resource.id):return
	var key: String=tree_groups[resource.id]
	var kind: String=key.split(":")[0]
	var height:=detail_tree_height(kind,float(resource.id))
	var transform:=tree_transform(resource,heights,now,visual_heights)
	transform.origin.y+=resource_lift(resource.x,resource.z)
	var growth:=transform.basis.get_scale().x
	if tree_mountain or transform.origin.y<0.5 or Landscape.near_water(Vector2(resource.x,resource.z),river_segments,1.55):transform=HIDDEN_TREE_TRANSFORM
	transform.basis=Basis(Vector3.UP,float(resource.id)*0.39)*transform.basis.scaled(Vector3.ONE*(0.9*height/float(TREE_REFERENCE_HEIGHTS[kind])))
	# Prune the *canopy* over public spaces. Keep harvestable trees
	# outside the actual footprint and leave their timber untouched.
	if growth>0. and ground_cover!=null and not ground_cover.public_paths.is_empty():
		var trim:float=ground_cover.canopy_width(Vector2(resource.x,resource.z),height*.35*growth)
		transform.basis=transform.basis.scaled(Vector3(trim,1.,trim))
	set_tree_transform(key,int(tree_indices[resource.id]),transform)
	if not tree_companions.has(resource.id):return
	var companion: Dictionary=tree_companions[resource.id];var companion_key: String=companion.key
	var blocked: bool=tree_mountain or float(companion.y)<0.5 or resource.get("removed",false) or Landscape.near_water(Vector2(companion.x,companion.z),river_segments,1.55)
	if not blocked and ground_cover!=null:
		var p:=Vector2(companion.x,companion.z)
		var crown_species: String=companion_key.get_slice(":",0)
		var crown:=maxf(3.2,detail_tree_height(crown_species,float(companion.seed))*.39*float(companion.scale))
		blocked=ground_cover.blocked(p,1.3) or ground_cover.in_glade(p) or ground_cover.on_road(p,crown)
	if not blocked:
		for obstacle in companion_obstacles:
			if absf(float(companion.x)-obstacle.x)<obstacle.z and absf(float(companion.z)-obstacle.y)<obstacle.w:blocked=true;break
	var companion_transform:=HIDDEN_TREE_TRANSFORM
	if not blocked:
		var companion_kind: String=companion_key.split(":")[0]
		var companion_height:=detail_tree_height(companion_kind,float(companion.seed))
		var size: float=float(companion.scale)*growth*companion_height/float(TREE_REFERENCE_HEIGHTS[companion_kind])
		companion_transform=Transform3D(Basis(Vector3.UP,float(companion.seed)*0.39).scaled(Vector3.ONE*size),Vector3(companion.x,companion.y,companion.z))
	set_tree_transform(companion_key,int(companion.index),companion_transform)

func sync_forest_fill(buildings: Array,force:=false) -> void:
	var footprints:Variant=fill_footprints(buildings,force)
	if footprints==null:return
	for entry in fill_trees:sync_fill_tree(entry,footprints)

## The plots the filling trees keep clear of; null when nothing has changed.
func fill_footprints(buildings: Array,force:=false) -> Variant:
	var footprints: Array=[];var stamp:=str(world_data.get("revision",0))
	var margin:=2.75 if visual_period>0 else 1.5
	for building in buildings:
		if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
		var clearance: Variant={"rx":float(building.get("width",16))/2.0,"rz":float(building.get("depth",16))/2.0} if building.type=="field" else LocalNavigation.clearance(building)
		if clearance==null:continue
		var box: Array=[float(building.x),float(building.z),float(clearance.rx)+margin,float(clearance.rz)+margin]
		footprints.append(box);stamp+=":"+str(box)
	if stamp==fill_stamp and not force:return null
	fill_stamp=stamp
	return footprints

func sync_fill_tree(entry: Dictionary,footprints: Array) -> void:
	var key: String=entry.key
	var owner: Dictionary=entry.owner
	var blocked: bool=owner.get("removed",false) or float(owner.get("amount",0))<=0
	if not blocked and ground_cover!=null:
		var p:=Vector2(entry.x,entry.z)
		var species:=key.get_slice(":",0)
		var crown:=maxf(3.25,detail_tree_height(species,float(entry.id))*.42*float(entry.scale))
		blocked=ground_cover.blocked(p,1.25) or ground_cover.on_road(p,crown)
	if not blocked:
		for box in footprints:
			if absf(float(entry.x)-box[0])<box[2] and absf(float(entry.z)-box[1])<box[3]:blocked=true;break
	var transform:=HIDDEN_TREE_TRANSFORM
	if not blocked:
		var kind: String=key.split(":")[0]
		var height:=detail_tree_height(kind,float(entry.id))
		var scale:=0.9*height*float(entry.scale)/float(TREE_REFERENCE_HEIGHTS[kind])
		transform=Transform3D(Basis(Vector3.UP,float(entry.id)*0.39).scaled(Vector3.ONE*scale),Vector3(entry.x,entry.y,entry.z))
	set_tree_transform(key,int(entry.index),transform)

static func detail_tree_height(kind: String, seed: float) -> float:
	var height_roll := Forest.random_value(seed,17.0,0,78)
	return float(DETAIL_TREE_HEIGHTS[kind])*lerpf(0.67,1.32,height_roll)

func sync_removed_resources(world_resources: Array,now: float=0.0,buildings: Array=[]) -> void:
	round_trip.clear()
	var rooted_signature:=0
	for resource in world_resources:rooted_signature^=sync_resource(resource,buildings)
	rooted_tree_stamp=rooted_signature
	sync_tree_instances(now,buildings)

## Something was felled, picked or has grown. Beside a running game the round over the plants
## is spread over the next frames.
var round_due:Array=[]
func refresh_resources(world_resources: Array,now: float,buildings: Array,spread: bool) -> void:
	if not spread:sync_removed_resources(world_resources,now,buildings);return
	if not round_trip.is_empty():round_trip.again=true
	round_due=[world_resources,now,buildings]

func spreading() -> bool:
	var host:=main_scene()
	return host!=null and host.get("aside")!=null and host.aside.live()

func go_round() -> void:
	if round_due.is_empty():return
	keep_resources(round_due[0],round_due[1],round_due[2],900,true)
	if not round_trip.is_empty():return
	round_due=[]

## The same look over every tree, berry and animal, a little in each frame. A whole round
## takes about a second.
var round_trip:={}
func keep_resources(world_resources: Array,now: float,buildings: Array,budget:=600,at_once:=false) -> void:
	if round_trip.is_empty():round_trip={"index":0,"rooted":0,"tree":-1,"began":now}
	var from:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-from<budget:
		if int(round_trip.tree)<0:
			if int(round_trip.index)<world_resources.size():
				round_trip.rooted=int(round_trip.rooted)^sync_resource(world_resources[int(round_trip.index)],buildings);round_trip.index+=1
				continue
			rooted_tree_stamp=int(round_trip.rooted)
			round_trip.resized=grow_tree_lists(now,buildings);round_trip.obstacles=companion_ground(buildings);round_trip.tree=0
		elif int(round_trip.tree)<resources.size():
			sync_tree(resources[int(round_trip.tree)],now,round_trip.obstacles);round_trip.tree+=1
		elif not at_once and now-float(round_trip.began)<1.0:return
		else:
			if not fill_trees.is_empty():
				if not round_trip.has("plots"):round_trip.plots=fill_footprints(buildings,round_trip.resized);round_trip.fill=0
				if round_trip.plots!=null and int(round_trip.fill)<fill_trees.size():
					sync_fill_tree(fill_trees[int(round_trip.fill)],round_trip.plots);round_trip.fill+=1
					continue
			if round_trip.has("again"):round_trip={"index":0,"rooted":0,"tree":-1,"began":now};return
			round_trip.clear();return

func sync_resource(resource: Dictionary,buildings: Array) -> int:
	var rooted:=0
	if resource.kind=="fish":ensure_fish(resource)
	if resource.kind=="berry":
		ensure_berry(resource)
		if berry_models.has(resource.id):berry_models[resource.id].visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not nature_hidden(resource)
	if resource.get("depositSite",false) and deposit_models.has(resource.id):
		var occupied:=false
		for building in buildings:
			if int(building.get("depositId",-1))==int(resource.id) and float(building.get("hp",0))>0:occupied=true;break
		deposit_models[resource.id].visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not occupied
	if resource.kind=="tree":
		register_tree(resource)
		if not resource.get("removed",false) and float(resource.get("amount",0))>0.:
			rooted=hash(Vector3(float(resource.x),float(resource.id),float(resource.z)))
		var cut: bool=resource.get("removed",false) and float(resource.get("amount",0))<=0 and not resource.get("cleared",false)
		if cut and last_felling.get(resource.id,true)==false and tree_groups.has(resource.id):
			var group: String=tree_groups[resource.id]
			var parts:=group.split(":")
			var height:=detail_tree_height(parts[0],float(resource.id))
			var size:=0.9*height/float(TREE_REFERENCE_HEIGHTS[parts[0]])
			var pos:=Vector3(resource.x,display_height(resource.x,resource.z),resource.z)
			Feedback.fell(self,village_tree_mesh(parts[0],int(parts[1]),"mid"),pos,size,float(resource.id)*0.39)
		last_felling[resource.id]=cut
	if resource.kind=="game":
		ensure_animal(resource)
		if visible_animals.has(resource.id):visible_animals[resource.id].visible=not resource.get("removed",false) and float(resource.get("amount",0))>0 and not nature_hidden(resource)
	return rooted

func animate_settler(actor: Dictionary,time: float) -> void:
	if person!=null and person.visible:
		person.rotation.y=float(actor.get("heading",0))
		var distance:=person_motion.distance_at(Vector2(float(actor.x),float(actor.z)))
		person_motion.apply(person,time,actor.get("localTarget")!=null and (actor.get("moving",false) or distance>0.001),"",1.0,distance)

var track_mesh: MeshInstance3D
var track_stamp: Array=[]
var herd_followers: Dictionary={}
var next_tracks:=0.0
var snow_tracks:=false

func update_hoofprints(time: float) -> void:
	if time<next_tracks:return
	next_tracks=time+1.0
	var marks: Array=[]
	var host:=main_scene()
	var snow:=host!=null and host.has_method("weather_at") and float(host.current_weather.get("cover",0.))>.24
	for resource in resources:
		for mark: Dictionary in resource.get("corridor",{}).get("marks",[]):
			if time-float(mark.at)<=WildlifeMotion.MARK_LIFE:marks.append(mark)
	if marks==track_stamp and snow_tracks==snow:return
	snow_tracks=snow
	track_stamp=marks
	if track_mesh==null:
		if marks.is_empty():return
		track_mesh=MeshInstance3D.new()
		track_mesh.name="Hoofprints";track_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material:=StandardMaterial3D.new()
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		track_mesh.material_override=material
		add_child(track_mesh)
	if marks.is_empty():
		track_mesh.mesh=null;return
	track_mesh.material_override.albedo_color=Color(.37,.49,.59,.78) if snow else Color(.20,.12,.067,.82)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mark: Dictionary in marks:
		var front:=Vector2(sin(float(mark.angle)),cos(float(mark.angle)))
		var side:=Vector2(front.y,-front.x)
		var kind:=str(mark.get("species","deer"))
		if kind=="snake":
			for j in 8:
				var pos:=Vector2(mark.x,mark.z)+front*(j-4)*.16+side*.12*sin(j*1.35)
				for at:Vector2 in [pos-side*.05,pos+side*.05,pos+front*.18]:
					surface.add_vertex(Vector3(at.x,display_height(at.x,at.y)+.025,at.y))
			continue
		var size:=clampf(float(Fauna.BODY.get(kind,1.78))*.56,.41,1.58)
		for foot in [-1,1]:
			var center:=Vector2(mark.x,mark.z)+(side*float(foot)*.27+front*float(foot)*.33)*size
			if kind in Fauna.PREDATORS or kind in ["elephant","monkey","hare","lizard"]:
				for j in 7:
					var v:=Vector2.from_angle(j*TAU/7.)*size*.125
					var w:=v.rotated(TAU/7.)
					for at:Vector2 in [center,center+v,center+w]:
						surface.add_vertex(Vector3(at.x,display_height(at.x,at.y)+.025,at.y))
				continue
			for toe in [-1,1]:
				var p:=center+side*float(toe)*.064*size
				for at: Vector2 in [p-(front*.13+side*.048)*size,p-(front*.13-side*.048)*size,p+front*.16*size]:
					surface.add_vertex(Vector3(at.x,display_height(at.x,at.y)+0.025,at.y))
	surface.generate_normals()
	track_mesh.mesh=surface.commit()

func trail_at(point: Vector2,time: float) -> Dictionary:
	for resource in resources:
		var corridor: Dictionary=resource.get("corridor",{})
		for mark: Dictionary in corridor.get("marks",[]):
			if time-float(mark.at)<=WildlifeMotion.MARK_LIFE and point.distance_to(Vector2(mark.x,mark.z))<1.6:
				return {"species":str(resource.get("species","deer")),"fresh":time-float(mark.at)<36.0,"watering":bool(corridor.get("watering",false))}
	return {}

func update_herd_followers(resource: Dictionary,animal: Node3D,nav: Variant,time: float,clip: String) -> void:
	var moving: bool=not resource.get("corridor",{}).get("route",[]).is_empty()
	var camera:=get_viewport().get_camera_3d()
	var nearby: bool=camera!=null and animal.global_position.distance_to(camera.global_position)<125.0
	var followers: Array=herd_followers.get(resource.id,[])
	var scatter:=0.
	if clip=="death":
		# A hero harvests one member. The two visible followers run clear
		# during its fall, instead of all three falling from the same hit.
		var body:Dictionary=wildlife_motion.animals.get(int(resource.id),{})
		var remaining:=float(body.get("fallUntil",0.))-time
		if remaining>0. and float(body.get("shot",-1.))<0.:
			if followers.is_empty():return
			scatter=maxf(.01,WildlifeMotion.HERO_FALL_SECONDS-remaining)*5.2
			clip="run"
	var kind:=str(resource.get("species","deer"))
	if moving and nearby and followers.is_empty() and (kind=="deer" or kind in Fauna.HERDS):
		for i in 2:
			var calf: Node3D=Beasts.make("hind",int(resource.id)+i+1) if kind=="deer" else Fauna.model(kind,int(resource.id)+i+1)
			calf.scale*=(.80+.14*i) if kind=="deer" else (.64+.16*i)
			add_child(calf);followers.append(calf)
		herd_followers[resource.id]=followers
	var at:=Vector2(animal.position.x,animal.position.z)
	var direction:=Vector2(sin(float(resource.get("corridor",{}).get("heading",0.0))),cos(float(resource.get("corridor",{}).get("heading",0.0))))
	var side:=Vector2(direction.y,-direction.x)
	for i in followers.size():
		var model: Node3D=followers[i]
		var point:=at-direction*(1.8+i*1.6)+side*(1.2 if i==0 else -1.32)
		var heading:=animal.rotation.y
		if scatter>0.:
			if not model.visible:continue
			var escape:=(-direction*.55+side*(.83 if i==0 else -.83)).normalized()
			var turning:=smoothstep(0.,1.1,scatter)
			point+=escape*scatter*turning
			heading=lerp_angle(heading,atan2(escape.x,escape.y),turning)
		model.visible=moving and nearby and animal.visible and (nav==null or nav.herd_open(point.x,point.y))
		if model.visible:
			model.position=Vector3(point.x,display_height(point.x,point.y),point.y)
			model.rotation.y=heading
			Fauna.pose(model,clip,time,float(resource.id)+i*.51)

func add_feeding_bird(resource:Dictionary,sea:bool)->void:
	if feeding_birds.size()>=5:return
	var kind:="heron" if sea and Fishery.bank_resident(fish_cell,tree_seed)=="heron" else ""
	var bird:=HabitatFauna.bird(sea,int(resource.id)+tree_seed,kind)
	add_child(bird);bird.visible=false
	var entry:={"bird":bird,"resource":resource,"sea":sea,"flush_until":0.0}
	if kind=="heron":
		for radius in range(2,49,3):
			for i in 12:
				var at:=Vector2(resource.x,resource.z)+Vector2.RIGHT.rotated(TAU*i/12.)*radius
				if absf(at.x)>110. or absf(at.y)>95.:continue
				var bed:=display_height(at.x,at.y)
				if bed<-.22 or bed>.10:continue
				entry.wading=Vector3(at.x,bed,at.y);break
			if entry.has("wading"):break
	feeding_birds.append(entry)

var dry_land:RefCounted
func dry_ground() -> RefCounted:
	if dry_land==null:dry_land=WildlifeMotion.DryGround.new(self)
	return dry_land

func update_fish(time: float) -> void:
	var remaining:=96.0
	var host:=main_scene()
	if not fish_models.is_empty() and not fish_cell.is_empty() and host!=null and host.has_method("city_cell_data") and not host.game.is_empty():
		remaining=preload("res://scripts/fishery.gd").stock(host.game,fish_cell)
	var seal_food:Dictionary={}
	for entry:Dictionary in feeding_birds:
		if not entry.sea:continue
		var food:Dictionary=entry.resource
		var feeding:=0.0 if food.get("removed",false) else minf(remaining,food.amount)
		if entry.has("wading") and fposmod(time+float(food.id),45.)<32.:
			var heron:Node3D=entry.bird
			heron.visible=feeding>0.;heron.position=entry.wading;heron.rotation=Vector3(0,.35*sin(time*.3)+float(food.id),-.06*absf(sin(time*.6)))
			HabitatFauna.bird_rest(heron,true)
		else:HabitatFauna.fly(entry.bird,Vector3(food.x,.18,food.z),time,int(food.id)%5,true,feeding)
		var shoal:Variant=fish_models.get(int(food.id))
		if shoal!=null:shoal.visible=feeding>0.0
		if feeding>0. and seal_food.is_empty():seal_food=food
	if foraging_seal!=null:
		if seal_food.is_empty():foraging_seal.hide()
		else:HabitatFauna.swim_seal(foraging_seal,Vector2(seal_food.x,seal_food.z),time,remaining)
	if bank_animal!=null:
		if seal_food.is_empty():bank_animal.hide()
		else:HabitatFauna.at_bank(bank_animal,Vector2(seal_food.x,seal_food.z),time,remaining)
	for id in fish_models:
		var fish: Node3D=fish_models[id]
		if fish.visible:AnimalMotion.pose(fish,"swim",time,float(id)*.73)

## Linna koduloomad (kanad hoovides, koerad ukse ees; scripts/town_animals.gd). Ainult välimus.
var town_animals: Node3D
func update_town_animals(city: Dictionary,time: float,delta: float,nav: Variant,people: Array) -> void:
	var host:=main_scene()
	if city.is_empty() or nav==null or host==null or not "game" in host or not host.has_method("daylight_hour"):return
	if town_animals==null or not is_instance_valid(town_animals):
		town_animals=preload("res://scripts/town_animals.gd").new();town_animals.name="TownAnimals";town_animals.view=self;add_child(town_animals)
	var spots: Array=[]
	for p in people:spots.append(Vector2(float(p.x),float(p.z)))
	for child in get_children():
		if child.has_method("refresh_people") and "actors" in child:
			for actor: Dictionary in child.actors:
				var root: Node3D=actor.root
				if is_instance_valid(root) and root.visible:spots.append(Vector2(root.position.x,root.position.z))
	var camera:=get_viewport().get_camera_3d()
	var eye:=to_local(camera.global_position) if camera!=null else Vector3.ZERO
	var team:=int(city.get("team",0))
	var era:=int(host.game.ages[team]) if team>=0 and team<host.game.get("ages",[]).size() else 0
	town_animals.update(city,time,delta,nav,era,float(host.daylight_hour()),spots,eye)

func update_wildlife(city: Dictionary,time: float,delta: float,nav: Variant,extra_people: Array=[]) -> void:
	update_hoofprints(time)
	update_fish(time)
	var people: Array=extra_people.duplicate();var hunters: Dictionary={}
	for worker in city.get("world",{}).get("workers",{}).values():
		if not worker.get("visible",true) or worker.get("offDuty",false):continue
		var is_hunter: bool=worker.get("kind","")=="hunter" and worker.get("resourceId")!=null
		var target:=int(worker.resourceId) if is_hunter else -1
		people.append({"x":worker.x,"z":worker.z,"hunterOf":target if worker.get("phase","")!="return" else -1})
		if is_hunter:hunters[target]=worker
	for actor in builder_people+[trainer_person]:
		if actor!=null and actor.visible:people.append({"x":actor.position.x,"z":actor.position.z})
	update_town_animals(city,time,delta,nav,people)
	for resource in resources:
		if resource.kind!="game" or not visible_animals.has(resource.id):continue
		var animal: Node3D=visible_animals[resource.id]
		if not animal.visible:
			for follower in herd_followers.get(resource.id,[]):follower.visible=false
			continue
		var state:=wildlife_motion.update(resource,time,minf(0.25,delta),people,hunters,nav)
		var y:=display_height(state.x,state.z)
		animal.position=Vector3(state.x,y,state.z)
		animal.rotation=Vector3(0,float(state.heading),0)
		var clip: String="death" if state.lying else "run" if state.running else "walk" if state.moving else "graze" if state.grazing else "idle"
		if clip=="graze" and fposmod(time*.05+float(resource.id)*.37,1.0)<.22:clip="alert"   # looks up between bites
		Fauna.pose(animal,clip,time,float(resource.id))
		if HabitatFauna.is_hare(resource):continue
		update_herd_followers(resource,animal,nav,time,clip)
	for entry:Dictionary in feeding_birds:
		if entry.sea:continue
		var quarry:Dictionary=entry.resource
		var bird:Node3D=entry.bird
		var hare:Node3D=visible_animals.get(quarry.id)
		bird.visible=hare!=null and hare.visible
		if not bird.visible:continue
		var at:=Vector2(quarry.x,quarry.z)+Vector2(1.6,-1.1)
		if nav!=null and not nav.is_open(at.x,at.y):at=Vector2(quarry.x,quarry.z)
		var ground:=Vector3(at.x,display_height(at.x,at.y)+.13,at.y)
		for p:Dictionary in people:
			if Vector2(p.x,p.z).distance_squared_to(at)<64.0:entry.flush_until=time+5.0;break
		if time<float(entry.flush_until):HabitatFauna.fly(bird,ground,time,int(quarry.id)%5,false,1.0)
		else:
			bird.position=ground;bird.rotation=Vector3(0,float(quarry.id)+.26*sin(time*.8),-.11*absf(sin(time)))
			HabitatFauna.bird_rest(bird,true)

## Economy step length; people are drawn between the last two simulated points.
var sim_step:=0.0
var smooth_points:Dictionary={}

# Economy steps end before the last interpolated step or sidestep on
# screen. Don't plant the feet and swing a tool while still travelling.
static func walking_to_stop(motion:HumanMotion,time:float,distance:float,worker:Dictionary)->bool:
	if worker.get("moving",false):return true
	if motion.turn_time==null:return false
	var dt:=time-float(motion.turn_time)
	if dt==0.:return motion.state_moving
	return dt>0. and dt<=.5 and distance>.16*dt and distance<=maxf(.35,dt*12.)

func smooth_point(key:String,sim:Vector2,time:float)->Vector2:
	if sim_step<=0.0:return sim
	var entry:Array=smooth_points.get(key,[])
	if entry.is_empty() or time<float(entry[2]):
		if smooth_points.size()>4096:smooth_points.clear()
		smooth_points[key]=[sim,sim,time,sim_step];return sim
	if entry[1]!=sim:
		var gap:=time-float(entry[2])
		var shown:Vector2=(entry[0] as Vector2).lerp(entry[1],clampf(gap/float(entry[3]),0.0,1.0))
		if shown.distance_squared_to(sim)>36.0:shown=sim
		# Steps never come exactly on time. The walk to the next point lasts half as long again
		# than the last step did, so nobody arrives early and stands still for a few frames.
		var pace:=clampf(gap*1.55,sim_step*1.3,maxf(sim_step*3.0,.8)) if gap<1.5 else sim_step
		entry[0]=shown;entry[1]=sim;entry[2]=time;entry[3]=lerpf(float(entry[3]),pace,.5) if gap<1.5 else pace
	return (entry[0] as Vector2).lerp(entry[1],clampf((time-float(entry[2]))/float(entry[3]),0.0,1.0))

func play_deliveries(points: Array[Vector2]) -> void:
	for at in points:Feedback.work_sound(self,Vector3(at.x,display_height(at.x,at.y),at.y),"delivery")

func place_visible_person(model: Node3D, at: Vector2, key: String, nav, time: float, stopped:=false) -> Vector2:
	# Keep the reservation stable while moving to it. Only the displayed
	# offset is eased, so a clear doorway never slows ordinary forward steps.
	var offset: Vector2=model.get_meta("standing_offset",Vector2.ZERO)
	var desired:=people_spacing.claim(at,key,at+offset,nav,null,stopped)
	var dt:=time-float(model.get_meta("standing_at",time+1.))
	var shown:=people_spacing.smooth_claim(at,desired,model.get_meta("standing_shown",Vector2.ZERO),dt,nav)
	if nav!=null and dt>=0. and dt<=.5 and model.has_meta("standing_position"):
		var previous:Vector2=model.get_meta("standing_position")
		var gap:=previous.distance_squared_to(shown)
		if gap>maxf(.000001,dt*dt*49.) and gap<36.:
			shown=people_spacing.round_corner(previous,desired,dt,nav)
	model.set_meta("standing_position",shown)
	model.set_meta("standing_at",time)
	model.set_meta("standing_offset",desired-at)
	model.set_meta("standing_shown",shown-at)
	model.position=Vector3(shown.x,step_support(shown.x,shown.y,model.position.y),shown.y)
	return shown

## Work kinds whose workers are drawn in the town view.
const SHOWN_WORKER_KINDS:={"lumber":true,"quarry":true,"hunter":true,"well":true,"fisher":true,"berries":true,"farm":true,"saw":true,"mill":true,"bakery":true,"study":true,"forester":true,"mine":true,"coppermine":true,"tinmine":true,"claypit":true,"gem_mine":true,"oilwell":true,"pottery_kiln":true,"mason":true,"bronze_foundry":true,"cartwright":true,"coal":true,"smelter":true,"smith":true,"scriptorium":true,"library":true,"academy":true,"vegetable_garden":true,"orchard":true,"dairy":true,"spice_garden":true,"coffee_farm":true,"flax_farm":true,"silk_farm":true,"dye_garden":true,"cocoa_farm":true,"rubber_farm":true,"weaver":true,"tailor":true,"jeweler":true,"silk_weaver":true,"perfumery":true,"chocolatier":true,"electronics_factory":true,"market_woman":true,"pasture":true,"school":true,"university":true,"monastery":true,"chapel":true,"observatory":true,"public_school":true,"high_school":true,"polytechnic":true,"laboratory":true,"printer":true,"nitrate":true,"powdermill":true,"steelworks":true,"engineworks":true,"refinery":true,"powerplant":true,"autofactory":true,"watermill":true,"windmill":true,"master_workshop":true,"armor_workshop":true}

func retire_worker(key:Variant)->void:
	worker_models[key].hide()
	worker_models[key].queue_free()
	worker_models.erase(key)
	worker_motions.erase(key)
	smooth_points.erase(str(key))

func update_workers(city: Dictionary,time: float,age:=0,nav=null,crew:Dictionary={}) -> void:
	port_view.update(self,city,time,age,nav)
	people_spacing.cells.clear()
	people_spacing.bind_doors(city.economy.get("buildings",[]),nav)
	if not crew.is_empty():
		update_builder(crew,time,age,nav)
	else:
		# Standalone views may already have populated their builders.
		for i in builder_people.size():
			var person := builder_people[i]
			if person.visible: place_visible_person(person,Vector2(person.position.x,person.position.z),"builder:"+str(i),nav,time,not builder_motions[i].state_moving)
	if trainer_person!=null and trainer_person.visible:
		place_visible_person(trainer_person,Vector2(trainer_person.position.x,trainer_person.position.z),"trainer",nav,time,not trainer_motion.state_moving)
	var workers: Dictionary=city.world.get("workers",{})
	var buildings: Array=city.economy.get("buildings",[])
	WorkshopMotion.clear_stale(self,workshop_stages,workers,buildings)
	if not workshop_drives.mechanisms.is_empty():
		workshop_drives.advance(workers,buildings,time,get_viewport().get_camera_3d() if is_inside_tree() else null)
	for key in field_shift_start.keys():
		if not workers.has(key) or workers[key].get("kind","")!="farm":field_shift_start.erase(key)
	# Do not hide and show every skeleton and all its attachments every
	# frame. Keep the rig for a break, but retire a reassigned job slot.
	for key in workers:
		var worker: Dictionary=workers[key]
		if not SHOWN_WORKER_KINDS.has(worker.get("kind","")):continue
		if worker_models.has(key) and worker_models[key].get_meta("job_kind","")!=worker.kind:
			retire_worker(key)
		if worker.get("offDuty",false) or not worker.get("visible",true):
			field_shift_start.erase(key)
			if worker_models.has(key) and worker_models[key].visible:
				worker_models[key].hide()
				smooth_points.erase(str(key))
			continue
		# A sale can open a field job for just one economy tick before
		# the store fills again. Wait for a sustained assignment before
		# bringing a new crew on screen. Never delay simulation or harvest.
		if worker.kind=="farm" and worker.has("building") and sim_step>0.:
			if not field_shift_start.has(key) or time<float(field_shift_start[key]):
				field_shift_start[key]=time
			if time-float(field_shift_start[key])<minf(.6,sim_step*2.1):continue
		if not worker_models.has(key):
			if newcomers<=0:continue
			newcomers-=1
			var model: Node3D=Humans.resident(Humans.pick_body(str(key),str(worker.kind)),age,str(worker.kind),Humans.stable_hash(str(key)),city)
			model.scale=Vector3.ONE*1.66
			add_child(model)
			worker_models[key]=model
			worker_motions[key]=Motion.new()
			Humans.equip_job(model,str(worker.kind),age)
			var pack:=Equipment.load_for(model,str(worker.kind))
			if pack!=null:model.set_meta("job_load",pack)
			if worker.kind=="fisher":
				var fish_path:="res://assets/world/kala_low.glb"
				if ResourceLoader.exists(fish_path):
					var fish: Node3D=load(fish_path).instantiate();fish.scale=Vector3.ONE*(0.35*0.6/0.990886/1.66)
					fish.position=Vector3(0,1.0,0.4)/1.66;fish.visible=false;model.add_child(fish);model.set_meta("catch",fish)
		var model: Node3D=worker_models[key]
		model.rotation.y=float(worker.get("heading",0))
		model.show()
		var shown:=smooth_point(str(key),Vector2(worker.x,worker.z),time)
		# Fisheries simulate a sea voyage without moving their local
		# worker off the landing. Keep the entrance free during that trip.
		var offshore:bool=worker.kind=="fisher" and worker.has("trip")
		var stopped:bool=offshore or (not worker.get("moving",false) and (worker.kind=="fisher" or not worker.get("working",false)))
		shown=place_visible_person(model,shown,str(key),nav,time,stopped)
		var action: String="carry" if float(worker.get("carried",0))>0 else (str(worker.get("action","")) if worker.get("working",false) else "")
		Humans.set_era(model,age)
		if model.has_meta("job_load"):model.get_meta("job_load").visible=action=="carry" and worker.kind!="fisher"
		if age==0 and worker.kind=="hunter" and worker.get("phase","")=="out" and worker.get("resourceId")!=null:
			for prey in resources:
				if int(prey.id)==int(worker.resourceId) and Vector2(float(prey.x)-float(worker.x),float(prey.z)-float(worker.z)).length()<14:action="stalk";break
		if worker.kind=="farm":AnimalMotion.plough(worker,model,time)
		var motion: HumanMotion=worker_motions[key]
		var distance:=motion.distance_at(shown)
		var walking:=walking_to_stop(motion,time,distance,{} if offshore else worker)
		# Choose the proper grip on the first frame after putting down fish.
		if worker.kind=="fisher" and model.has_meta("job_tool"):
			model.get_meta("job_tool").visible=action!="carry" and Humans.tool_visible(model,age)
		motion.apply(model,time,walking,action,float(worker.get("workRate",1)),distance,step_support)
		var at_bench:=WorkshopMotion.update(self,workshop_stages,model,str(key),worker,buildings,time,nav,display_height,walking)
		if model.has_meta("job_tool"):
			model.get_meta("job_tool").visible=not at_bench and action!="carry" and not (action in ["water","plant"] and worker.kind=="forester") and Humans.tool_visible(model,age)
		# kalur tõstab vahel saagi üles (töörütmi hold_up lõik)
		if model.has_meta("catch"):model.get_meta("catch").visible=action=="carry" or (action=="fishing" and motion.current_clip=="hold_up")
		if model.visible and motion.impact:Feedback.work_sound(self,model.position,"chop" if action=="chop" else "stone")
	var active_cargo: Dictionary={}
	for index in city.economy.cargo.size():
		var cargo:Dictionary=city.economy.cargo[index]
		# Legacy saves can have two identical loads before the next tick
		# allocates persistent ids. Never alias them with a current porter.
		var key:="cargo:"+str(int(cargo.portCargoId)) if cargo.has("portCargoId") else "pending_cargo:"+str(index)
		active_cargo[key]=true
		if not worker_models.has(key):
			if newcomers<=0:continue
			newcomers-=1
			var model: Node3D=Humans.resident(Humans.pick_body(key,"worker"),age,"porter",Humans.stable_hash(key),city)
			model.scale=Vector3.ONE*1.66
			add_child(model)
			worker_models[key]=model;worker_motions[key]=Motion.new()
			# The second hand braces the load. Equipping the generic job
			# here used to put a shovel through the sack on the next draw.
			var pack:=Equipment.load_for(model,str(cargo.get("key","")))
			if pack!=null:model.set_meta("job_load",pack);pack.visible=true
		var model: Node3D=worker_models[key]
		Humans.set_era(model,age)
		model.rotation.y=float(cargo.get("heading",0));model.visible=true
		var walked:=smooth_point(key,Vector2(cargo.x,cargo.z),time)
		walked=place_visible_person(model,walked,key,nav,time,not cargo.get("moving",false))
		var motion:HumanMotion=worker_motions[key]
		var distance:=motion.distance_at(walked)
		motion.apply(model,time,walking_to_stop(motion,time,distance,cargo),"carry",1.0,distance,step_support)
	for key in worker_models.keys():
		if active_cargo.has(key):continue
		if workers.has(key) and SHOWN_WORKER_KINDS.has(workers[key].get("kind","")):continue
		retire_worker(key)


func update_building_animations(time: float) -> void:
	for entry in construction_models:
		if not is_instance_valid(entry.model):continue
		var ratio:=clampf(float(entry.building.get("progress",0))/maxf(1.0,float(entry.duration)),0,1)
		if entry.has("early") and not entry.early.is_empty():
			EarlyBuild.update(entry.early,ratio)
		else:
			entry.model.scale.y=float(entry.base_scale)*(0.15+0.85*ratio)
