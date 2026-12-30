extends Node3D

const ActionArt=preload("res://scripts/ui_action_art.gd")
const UiKit=preload("res://scripts/ui_theme.gd")

const Grid = preload("res://scripts/campaign_grid.gd")
const Movement = preload("res://scripts/world_movement.gd")
const Naval = preload("res://scripts/naval_rules.gd")
const Variety = preload("res://scripts/world_variety.gd")
const WorldGenerator = preload("res://scripts/tectonic_world.gd")
const Coastal = preload("res://scripts/coastal_starts.gd")
const HeroCampaign=preload("res://scripts/hero_campaign.gd")
const HeroQuests=preload("res://scripts/hero_quests.gd")
const HeroQuestWindow=preload("res://scripts/hero_quest_window.gd")
const HeroQuestView=preload("res://scripts/hero_quest_view.gd")
const HeroLedger=preload("res://scripts/hero_ledger.gd")
const PlayerMap=preload("res://scripts/player_map.gd")
const JourneyUI=preload("res://scripts/player_travel.gd")
const Heroes=preload("res://scripts/roaming_heroes.gd")
const CartThefts=preload("res://scripts/cart_thefts.gd")
const HeroLife=preload("res://scripts/hero_life.gd")
const TownNotices=preload("res://scripts/town_notice_board.gd")
const ShorePlacement = preload("res://scripts/coastal_placement.gd")
const Geography = preload("res://scripts/world_geography.gd")
const Campaign = preload("res://scripts/campaign_state.gd")
const DetailView = preload("res://scripts/detail_view.gd")
const DetailNeighbors = preload("res://scripts/detail_neighbors.gd")
const DetailRoads = preload("res://scripts/detail_roads.gd")
const DetailTrails = preload("res://scripts/detail_trails.gd")
const DetailLandscape = preload("res://scripts/detail_landscape.gd")
const DetailGroundMaterial = preload("res://scripts/detail_ground_material.gd")
const DetailOcean = preload("res://scripts/detail_ocean.gd")
const DetailPeriodSky = preload("res://scripts/detail_period_sky.gd")
const LightLook = preload("res://scripts/landscape_lighting.gd")
const SceneLight:=preload("res://scripts/scene_light.gd")
const RiverNavigation = preload("res://scripts/river_navigation.gd")
const BattleEncounter = preload("res://scripts/battle_encounter.gd")
const BattleNavigation = preload("res://scripts/battle_navigation.gd")
const BattleSimulation = preload("res://scripts/battle_simulation.gd")
const BattleResolution = preload("res://scripts/battle_resolution.gd")
const BattleSiege = preload("res://scripts/battle_siege.gd")
const BattleField = preload("res://scripts/battlefield.gd")
const BattleView = preload("res://scripts/battle_view.gd")
const DetailTerrainScript = preload("res://scripts/detail_terrain.gd")
const VisualRiver = preload("res://scripts/visual_river.gd")
const Settlement = preload("res://scripts/settlement_rules.gd")
const Research = preload("res://scripts/research_rules.gd")
const Strategy = preload("res://scripts/realm_strategy.gd")
const AIResearch = preload("res://scripts/ai_research.gd")
const AIBuild = preload("res://scripts/ai_build_planning.gd")
const AIMilitary = preload("res://scripts/ai_military.gd")
const AISettlement = preload("res://scripts/ai_settlement.gd")
const Armies = preload("res://scripts/army_management.gd")
const ArmyRecovery = preload("res://scripts/army_recovery.gd")
const AINavy = preload("res://scripts/ai_navy.gd")
const NavalExploration = preload("res://scripts/naval_exploration.gd")
const AITreasury = preload("res://scripts/ai_treasury.gd")
const Diplomacy = preload("res://scripts/diplomacy_rules.gd")
const Raids = preload("res://scripts/world_raids.gd")
const Merchants = preload("res://scripts/world_merchants.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const LocalNav = preload("res://scripts/local_navigation.gd")
const CityRules = preload("res://scripts/city_build_rules.gd")
const BuildingOperations = preload("res://scripts/building_operations.gd")
const BuildFeedback = preload("res://scripts/build_feedback.gd")
const PlacementGuide = preload("res://scripts/build_placement_guide.gd")
const Builder = preload("res://scripts/builder_sim.gd")
const Lumber = preload("res://scripts/lumber_production.gd")
const DetailWorldScript = preload("res://scripts/detail_world.gd")
const Minerals = preload("res://scripts/mineral_sites.gd")
const Fisheries = preload("res://scripts/fishery.gd")
const Labor = preload("res://scripts/labor_allocation.gd")
const FarmingRules = preload("res://scripts/farming.gd")
const Production = preload("res://scripts/production_bonuses.gd")
const Recruitment = preload("res://scripts/military_recruitment.gd")
const Training = preload("res://scripts/military_training.gd")
const MarketHouseholds = preload("res://scripts/market_households.gd")
const Roads = preload("res://scripts/world_roads.gd")
const ModernFreight = preload("res://scripts/modern_freight.gd")
const PeriodFreight = preload("res://scripts/period_freight_visuals.gd")
const BridgeRules = preload("res://scripts/bridge_rules.gd")
const WorldMinimap = preload("res://scripts/world_minimap.gd")
const WebHud = preload("res://scripts/web_hud.gd")
var world_towns: Node
var world_zoomer:=preload("res://scripts/world_zoom.gd").new()
const WorldVegetation = preload("res://scripts/world_vegetation.gd")
const PaintedMaterials = preload("res://scripts/painted_building_materials.gd")
const Coast = preload("res://scripts/coastal_habitats.gd")
const WORLD_TERRAIN_ATLASES := {
	"meadow": "res://assets/painted/campaign/meadow.webp",
	"forest": "res://assets/painted/campaign/forest.webp",
	"soil": "res://assets/painted/campaign/soil.webp",
	"stone": "res://assets/painted/campaign/stone.webp",
	"sand": PaintedMaterials.ROOT + "sand_atlas.png",
}
const WorldTerrain = preload("res://scripts/world_terrain.gd")
const AtlasGround = preload("res://scripts/atlas_ground.gd")
const Terrain3DController = preload("res://scripts/terrain3d_controller.gd")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const WorldTerritory = preload("res://scripts/world_territory.gd")
const WorldRivers = preload("res://scripts/world_rivers.gd")
const MerchantModels = preload("res://scripts/merchant_models.gd")
const WorldMarkerModels = preload("res://scripts/world_marker_models.gd")
const WorldCityLayout = preload("res://scripts/world_city_layout.gd")
const Discoveries = preload("res://scripts/world_discoveries.gd")
const Culture = preload("res://scripts/city_culture.gd")
const CELL_SIZE := 2.0
var world_height_samples: PackedFloat32Array
var world_base_mesh_samples: Variant
var fantasy_sites:=preload("res://scripts/fantasy_sites.gd").new()
var mythic_world:=preload("res://scripts/mythic_world.gd").new()
const CliffGround = preload("res://scripts/cliff_ground.gd")
var cliff_ground := CliffGround.new()
var world_mesh_samples: Variant
var world_river_graph: Dictionary={}
var river_navigation_cache: Dictionary={}
var bridge_refresh_pending:=false
## Tiles whose fords or bridges have changed since the last refresh, and how often each tile
## of the world has been touched by such a change. Only those tiles are built again.
var changed_crossings: Array[Vector2i]=[]
var crossing_stamps: Dictionary={}
var bridge_changes_cliff:=false
var bridge_access_cache: Dictionary={}
var sea_basins: PackedInt32Array
var failed_shore_surveys:Dictionary={}
var sea_distances: PackedInt32Array
var heights: Variant
var moisture: Variant
var heat: Variant
var latitudes: Variant
var starts: Array
var grid: Array = []
var player := Vector2i.ZERO
var selected := Vector2i(-1, -1)
var camera: Camera3D
var graphics_soldier_names:=true
var graphics_daylight: String="dynamic"
var walk_wood:=0.0
var walk_wood_goal:=0.0
var light_tile:=Vector2i(-9,-9)
var light_ground:=Color("6b7a4c")
var light_ground_goal:=Color("6b7a4c")
var walk_wood_at:=Vector3.INF
var graphics_shadows: bool=true
## 0 off, 1 medium (two cascades, no shadows from small objects or distant people), 2 high.
var graphics_shadow_quality:=1
const SMALL_SHADOW_CASTER:=1.6
var graphics_ambient: String="normal"
var sunlight: DirectionalLight3D
var fill_light: DirectionalLight3D
var world_environment: WorldEnvironment
var period_sky:=DetailPeriodSky.new()
const Weather=preload("res://scripts/local_weather.gd")
var current_weather:Dictionary={}
var weather_cell:=Vector2i(-1,-1)
var weather_view_id:=0
var precipitation: MeshInstance3D
var ambient_life: Node3D   # kaardi elu detailvaates (scripts/ambient_life.gd); ainult välimus
## Kerge serva tumendus detail- ja lahinguvaates (kasutajaliidese all).
var vignette: CanvasLayer
var previous_autumn:=-1.0
var previous_lighting_hour:=-1.0
var seasonal_residents: Array[Node]=[]
var marker: MeshInstance3D
var other_settler_root: Node3D
var other_settler_markers: Dictionary={}
var city_marker_root: Node3D
var city_markers: Dictionary={}
var world_vegetation: Node3D
var territory_visual_stamp := ""
var road_root: Node3D
var road_visual_stamp := ""
var territory_stamp := ""
var territory_allocation: Dictionary={}
var ship_root: Node3D
var ship_markers: Dictionary={}
var merchant_root: Node3D
var merchant_markers: Dictionary={}
var followed_merchant: Dictionary={}
var merchant_focus:=Vector3.ZERO
var merchant_ring:MeshInstance3D
var merchant_path_cache: Dictionary={}
var merchant_land_regions:=PackedInt32Array()
var merchant_route_revision:=Vector2i(-1,-1)
var raid_root: Node3D
var raid_markers: Dictionary={}
var hero_markers: Dictionary={}
var hero_ledger: Window
var hero_commissions: Window
var hero_commission_city:=-1
var next_quest_refresh:=0.0
var landmark_root: Node3D
var landmark_markers: Dictionary={}
var landmark_stamp: String=""
var army_root: Node3D
var army_markers: Dictionary={}
var campaign_pick=preload("res://scripts/campaign_army_selection.gd").new()
var army_select: OptionButton
var army_command_mode:=false
var selected_entity: String="settler"
var selected_merchant_id: int=-1
var selected_ship_id: int=-1
var ship_command_mode:=false
var game_hud: Control
var status: Label
var camera_target := Vector3.ZERO
var zoom := 31.1
var dragging := false
var drag_button := 0
var drag_double_click := false
var drag_origin:=Vector2.ZERO
var drag_moved:=false
var settler_command_mode:=false
var paused := false
var autosave_clock:=0.0
var autosave_pending:=false
var autosave_suspended:=false
var simulation_paused := false
var menu_open := false
var simulation_pause_button: Button
var elapsed := 0.0
const BACKGROUND_CITY_INTERVAL := 0.25
const BACKGROUND_ECONOMY_INTERVAL := 0.5
## Step of towns away from the camera; tests compare results at other steps.
var background_economy_interval := BACKGROUND_ECONOMY_INTERVAL
## The viewed town steps ten times a second; the detail view interpolates people between steps.
const FOCUSED_ECONOMY_STEP := 0.1
var background_city_credit := 0.0
## Resident work units per frame (walking steps, route searches); the rest continue next frame.
const RESIDENT_FRAME_MOVES := 96
const Aside:=preload("res://scripts/aside.gd")
var aside:=Aside.new()
var economy_compute := preload("res://scripts/economy_compute.gd").new()
var resident_simulation := preload("res://scripts/settlement_residents.gd").new()
var background_city_cursor := 0
var city_marker_clock := 0.0
var settler: Dictionary = {}
var game: Dictionary = {}
var terrain: MeshInstance3D
var terrain3d_controller: Node3D
var fog: MeshInstance3D
var fog_image: Image
var fog_texture: ImageTexture
var reveal_all := false
var fog_button: Button
var seed_input: LineEdit
var tempo_select: OptionButton
var pending_tempo := "normal"
var pending_difficulty := "normal"
const Setup = preload("res://scripts/match_setup.gd")
var pending_size := 2
var pending_teams := 4
var pending_colors: Array = Setup.PALETTE.duplicate()
const Uduoru=preload("res://scripts/uduoru_opening.gd")
var pending_uduoru:=false
var pending_world_type := "tectonic"
var world_source_lock:=Mutex.new()
var world_source_key: Array=[]
var world_source_data: Dictionary={}
var generate_button: Button
var generation_thread: Thread
var battle_nav: Variant=null
var battle_sim: Variant=null
var battle_view: Node3D=null
var detail_root: Node3D
var detail_loading_overlay: PanelContainer
var detail_loading_initial:=false
var detail_loading_view_id:=0
var detail_loading_seconds:=0.0
var detail_button: Button
var found_button: Button
var research_row: VBoxContainer
var research_select: OptionButton
var research_label: Label
var resources_label: Label
var resources_button: Button
var resources_dialog: AcceptDialog
var resources_detail: ScrollContainer
var labor_dialog: AcceptDialog
var labor_scroll: ScrollContainer
var labor_summary: Label
var labor_summary_cards: Dictionary={}
var labor_builder_limit: SpinBox
var labor_builder_status: Label
var labor_workplaces: VBoxContainer
var labor_workplace_rows: Array=[]
var labor_training_row: HBoxContainer
var labor_training_limit: SpinBox
var labor_training_status: Label
var labor_structure_stamp: String=""
var basic_job_limits: Dictionary={}
var basic_job_status: Dictionary={}
var research_refresh_clock := 0.0
var city_created := false
var settler_mode := false
var settler_row: HBoxContainer
var settler_select: OptionButton
var settler_choose_button: Button
var settler_select_stamp := ""
var active_city_index := 0
var city_select: OptionButton
var city_row: HBoxContainer
var city_select_stamp := ""
var site_position := Vector2.ZERO
var local_nav: RefCounted
var settler_local_navs: Dictionary={}
var city_nav: RefCounted
var city_river_nav: RefCounted
var lumber_sim: RefCounted
var training_sim: RefCounted
var city_runtimes: Dictionary={}
var prepared_city_terrain: Dictionary = {}
var training_dialog: AcceptDialog
var unit_select: OptionButton
var kit_button: Button
var issue_select: OptionButton
var grade_select: OptionButton
var retrain_select: OptionButton
var training_status: Label
var recruitment_info: Label
var city_heights: Array = []
var build_position := Vector2.ZERO
const Proportions=preload("res://scripts/building_proportions.gd")
const HouseSites = preload("res://scripts/house_site_plans.gd")
const ResidentialGrowth = preload("res://scripts/residential_growth.gd")
const PublicSpaces=preload("res://scripts/public_spaces.gd")
const LandMarket = preload("res://scripts/land_market.gd")
var offer_draft: Dictionary = {}
var custom_plot_vertices:=PackedVector2Array()
var custom_plot_line:MeshInstance3D
var custom_plot_draw_key:Array=[]
var house_mode := 1
var manual_house_ready := false

func house_mode_name(city: Dictionary) -> String:
	return HouseSites.ROMAN_NAMES[house_mode] if house_designer_id("house",city)=="house@2" else HouseSites.MODES[house_mode]

func placement_cost(city: Dictionary,type: String,shape := -1) -> Dictionary:
	if type=="house" and house_mode!=HouseSites.MANUAL and not city.is_empty():
		var stock: Dictionary=city.economy.realms[city.team].resources
		if house_mode==0 and house_designer_id(type,city)!="house":
			var wallet:Dictionary={}
			var age:=int(game.ages[city.team])
			var tier:=shape if shape>=0 else int(FamilyBudget.shapes(age,wallet,stock)[0])
			return FamilyBudget.quote(age,tier,stock,wallet).cost
		if house_designer_id(type,city)=="house@2":
			return HouseSites.roman_cost(shape if shape>=0 else HouseSites.preferred_roman(house_mode,stock),stock)
		if house_designer_id(type,city)=="house@1":
			return FamilyBudget.shell_cost(1,shape if shape>=0 else house_mode-1,stock)
		return HouseSites.RECIPES[HouseSites.recipe(stock)]
	return BuildFeedback.cost_for(type)

func cycle_house_mode(direction: int) -> void:
	house_mode = 1 + posmod(house_mode-1+direction,HouseSites.MODES.size()-1)
	manual_house_ready = false
	clear_building_preview()

var build_angle: Variant=null
var building_preview: Node3D
var building_preview_type := ""
var building_preview_error := ""
var town_tool:PanelContainer
var build_placement_mode := false
var selected_building_index := -1
var selected_building_row: HBoxContainer
var selected_building_label: Label
var selected_building_toggle: Button
var selected_worker_limit: SpinBox
var army_row: HBoxContainer
var build_row: VBoxContainer
var build_select: OptionButton
var build_info: Label
var field_width: SpinBox
var field_depth: SpinBox
const FamilyBudget=preload("res://scripts/house_family_budget.gd")
const RegionalArchitecture=preload("res://scripts/regional_architecture.gd")
var house_gate_anchor:Variant=null
var house_yard_depth:=0.
var field_drag_start: Variant=null
var field_drag_screen: Vector2
var field_preview: MeshInstance3D
var tree_visual_clock:=0.0
var selected_world: Dictionary = {}
var pending_load: Dictionary = {}
var pending_from_backup := false
# Avoid reparsing the last autosave on every write. Trust only exact bytes
# just written by this game, never a path or a timestamp alone.
var last_valid_save_hash := ""
const SaveShelf := preload("res://scripts/save_shelf.gd")
const SAVE_FILE := "user://kuningriigid_godot_partial_v1.json"
const UDUORU_SAVE_FILE := "user://founders_uduoru_autosave.json"
const FortProfile=preload("res://scripts/fortification_profile.gd")
const FortModels=preload("res://scripts/fortification_models.gd")
const WallDraw=preload("res://scripts/wall_draw.gd")
const TownStreets=preload("res://scripts/town_streets.gd")
const UrbanParcels=preload("res://scripts/urban_building_parcels.gd")
const Fortifications=preload("res://scripts/fortifications.gd")
const DistrictContexts=preload("res://scripts/district_context.gd")
const AIStoneDefenses=preload("res://scripts/ai_stone_defenses.gd")
const AIRoadGates=preload("res://scripts/ai_road_gates.gd")
const TerrainDefense=preload("res://scripts/terrain_defense_plan.gd")
const HistoricUrban=preload("res://scripts/historic_urban.gd")
const Expansion=preload("res://scripts/urban_expansion.gd")
const OuterRingSurvey=preload("res://scripts/outer_ring_survey.gd")
const CityLayout=preload("res://scripts/historic_city_layout.gd")
var outer_ring_surveys:Dictionary={}
var outer_survey_debug:Dictionary={}
const AIHousing=preload("res://scripts/ai_housing.gd")
const AIRural=preload("res://scripts/ai_rural.gd")
const WebSave=preload("res://scripts/web_save_import.gd")
const DetailDeployments=preload("res://scripts/detail_deployments.gd")
const DistrictBuilders=preload("res://scripts/district_builders.gd")
var wall_stroke: Array=[]
var wall_shape: String="straight"
var wall_tier:=1
var wall_interior_flipped:=false
# Keep each period's explicit choice. A new Stone Age plot starts with the
# village lookout. Older placements use the tier already in their save.
var watch_sizes:Dictionary={}
var tower_tier:int:
	get:
		var age:=tower_era()
		return int(watch_sizes.get(age,FortProfile.TIMBER_SMALL if age==0 and not OS.get_cmdline_user_args().has("--classic-homes") else 1))
	set(value):
		watch_sizes[tower_era()]=value
var wall_preview: Node3D
var district_agents: Dictionary={}
var detail_unit_navs: Dictionary={}
var detail_unit_source: int=-1
var selected_unit_record:Dictionary={}
var detail_unit_order:=false
var detail_district: Dictionary={}
var house_designer_layer: CanvasLayer
var fpv_walker: Node
var detail_mode := false
var detail_inspection := false
var world_camera_target := Vector3.ZERO
var world_zoom := 31.1
var map_change_time:=0.0
var map_change_start:=1.0
const MAP_CHANGE_DURATION:=0.48
const DETAIL_BEARING:=Vector3(144,234,240)
const ATLAS_BEARING:=Vector3(30,228,210)
var detail_pick_heights: Dictionary={}
var detail_world_previews: Dictionary={}
var detail_visual_cache: Dictionary={}
var detail_landscape_cache: Dictionary={}
var detail_mesh_cache: Dictionary={}
var detail_ocean_cache: Dictionary={}

func _ready() -> void:
	if DisplayServer.get_name()!="headless" or OS.has_environment("FOH_ASIDE"):aside.start(get_tree())
	economy_compute.start()
	get_tree().node_added.connect(limit_small_shadow)
	resident_simulation.frame_move_budget=RESIDENT_FRAME_MOVES
	Grid.set_size(Setup.SIZES[2])
	Setup.set_colors([])
	var settings:=ConfigFile.new()
	if settings.load("user://kuningriigid_godot_settings.cfg")==OK:reveal_all=bool(settings.get_value("interface","reveal_all",false))
	build_environment()
	build_camera()
	terrain3d_controller = Terrain3DController.new()
	terrain3d_controller.host = self
	add_child(terrain3d_controller)
	build_ui()
	fpv_walker=preload("res://scripts/fpv_walker.gd").new();fpv_walker.host=self;add_child(fpv_walker)
	call_deferred("open_initial_menu")

func open_initial_menu() -> void:
	if get_tree().current_scene==self and game.is_empty():
		game_hud.game_menu.open_menu(true)

func has_autosave() -> bool:
	return FileAccess.file_exists(SAVE_FILE) or FileAccess.file_exists(SAVE_FILE+".bak")

func cell_position(p: Vector2i) -> Vector3:
	return Vector3((p.x - Grid.COLS / 2.0) * CELL_SIZE, 0, (p.y - Grid.ROWS / 2.0) * CELL_SIZE)

const LivingAtlas=preload("res://scripts/living_atlas.gd")

func visual_biome(i: int) -> String:
	var cell:Dictionary=grid[i]
	if cell.get("webGeneratedV331",false) and cell.has("visualBiome"):return str(cell.visualBiome)
	if not cell.land:return "sea"
	return LivingAtlas.biome(true,cell.mountain,cell.get("river",false),cell.h,latitudes[i],moisture[i],heat[i])

static func woodland(cell:Dictionary,wet:float,seed_value:int)->bool:
	return not cell.get("mountain",false) and wet+(Geography.noise(int(cell.c)+40,int(cell.r)+60,seed_value)-0.5)*0.12>0.66

func is_forest_core(i:int)->bool:
	var cell:Dictionary=grid[i]
	if cell.get("legacyBiomeV250",false) or cell.get("webGeneratedV331",false):return str(cell.get("biome",""))=="forest"
	return woodland(cell,moisture[i],int(game.seed))

func building_climate(city:Dictionary)->String:
	var index:=int(city.r)*Grid.COLS+int(city.c)
	if index<0 or index>=grid.size() or index>=heat.size() or index>=moisture.size():return "temperate"
	return RegionalArchitecture.climate(visual_biome(index),float(heat[index]),float(moisture[index]))

func terrain_color(i: int) -> Color:
	var palette := {"sea":"315d70","snow_mountain":"8b928a","mesa":"978067","mountain":"737b6c","snow":"dfe2d9","taiga":"53694c","tundra":"8e9780","desert":"b9a573","jungle":"426640","forest":"4b6945","steppe":"8b9561","lush_river":"718f52","grassland":"768d55"}
	var wooded: Dictionary={"grassland":"4c6946","lush_river":"4d7046","steppe":"596f48","desert":"a59a6d","tundra":"78836b","taiga":"475e47","jungle":"375f39"}
	var biome:=visual_biome(i);var cell: Dictionary=grid[i]
	var forest: bool=cell.land and is_forest_core(i)
	return Color(wooded[biome] if forest and wooded.has(biome) else palette[biome])

## Land colour per tile. Water borrows the colour of the shore beside it, so that
## the smooth sampling of the strategic map never bleeds sea into the land.
func biome_picture(colors: PackedColorArray) -> Image:
	var picture:=Image.create(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGB8)
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var i:=r*Grid.COLS+c
			if grid[i].land:picture.set_pixel(c,r,colors[i]);continue
			var sum:=Color(0,0,0);var count:=0
			for dr in range(maxi(0,r-1),mini(Grid.ROWS,r+2)):
				for dc in range(maxi(0,c-1),mini(Grid.COLS,c+2)):
					var near:=dr*Grid.COLS+dc
					if grid[near].land:sum+=colors[near];count+=1
			picture.set_pixel(c,r,Color(sum.r/count,sum.g/count,sum.b/count) if count>0 else Color("6d8450"))
	return picture

func build_world(saved_world: Dictionary = {}) -> void:
	RenderingServer.global_shader_parameter_set(&"founders_coast_phase",Coast.phase(int(game.seed)))
	Coast.update_water_cells(grid,latitudes if game.get("landscapeVersion",0)>=2 else PackedFloat32Array(),heat if game.has("ecologyVersion") else PackedFloat32Array())
	prepared_city_terrain.clear()
	river_navigation_cache.clear()
	detail_pick_heights.clear()
	detail_world_previews.clear();detail_visual_cache.clear()
	clear_detail_landscape_cache()
	detail_mesh_cache.clear();tiles_ready.clear()
	detail_ocean_cache.clear()
	crossing_stamps.clear();changed_crossings.clear()
	clear_territory_layers()
	world_height_samples=WorldTerrain.samples(grid)
	var colors:=PackedColorArray();colors.resize(grid.size())
	for i in colors.size():colors[i]=terrain_color(i)
	world_river_graph=WorldRivers.prepare(grid,int(game.seed),game.get("landscapeVersion",0)>=2)
	WorldTerrain.mouth_seed=int(game.seed)
	WorldTerrain.mouths=preload("res://scripts/river_mouth.gd").survey(grid,world_height_samples,world_river_graph)
	var coast:=WorldTerrain.coast_mask(grid)
	var coarse:=WorldTerrain.build(grid,world_height_samples,colors,false,int(game.seed),coast)
	world_base_mesh_samples=coarse.get_meta("atlas_heights")
	# When loading, the saved campaign becomes active only after terrain
	# construction. Propagate its old spring positions before refinement.
	if saved_world.get("fantasySites") is Array:
		game.fantasySites=saved_world.fantasySites.duplicate(true)
	fantasy_sites.prepare_layout(self)
	cliff_ground.rebuild(self)
	var tiles: Array = saved_city_terrain_jobs(saved_world.get("cities", []))
	var terrain_task := -1
	if not tiles.is_empty():
		# River splines and mouths are memoized. Workers own their caches and only
		# read the atlas and cliff geometry while the main thread builds its mesh.
		var topology := world_river_graph.duplicate()
		topology.erase("sample_cache")
		topology.erase("outlet_cache")
		topology.erase("terminal_tips")
		var sample_tile := prepare_saved_city_tile.bind(tiles, grid, world_height_samples, int(game.seed), topology, cliff_ground)
		terrain_task = WorkerThreadPool.add_group_task(sample_tile, tiles.size(), mini(4, tiles.size()))
	var mesh:=WorldTerrain.refine_coasts(coarse,grid,world_height_samples,colors,int(game.seed),coast,cliff_ground)
	world_mesh_samples=mesh.get_meta("atlas_sampler")
	WorldRivers.add_surface(mesh,grid,world_height_samples,int(game.seed),world_river_graph)
	if terrain_task != -1:
		WorkerThreadPool.wait_for_group_task_completion(terrain_task)
		for tile: Dictionary in tiles:
			if tile.has("mask"):
				prepared_city_terrain[detail_surface_key(tile.cell.x, tile.cell.y, saved_world)] = tile
	var mesh_instance:=MeshInstance3D.new();terrain=mesh_instance;mesh_instance.mesh=mesh
	var ground:=ShaderMaterial.new();ground.shader=load("res://scripts/world_terrain.gdshader")
	ground.set_shader_parameter("coastal_ground",Coast.GROUND_TEXTURE)
	ground.set_shader_parameter("coastal_water_cells",Coast.water_cells)
	ground.set_shader_parameter("world_center",Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))
	for family in WORLD_TERRAIN_ATLASES:
		ground.set_shader_parameter("painted_" + family, load(WORLD_TERRAIN_ATLASES[family]))
	var biomes:=ImageTexture.create_from_image(biome_picture(colors))
	ground.set_shader_parameter("biome_map",biomes)
	AtlasGround.bind(ground,self)
	mesh_instance.set_surface_override_material(0,ground)
	if mesh.get_surface_count()>1:
		var river:=ShaderMaterial.new();river.shader=load("res://scripts/world_river.gdshader")
		river.render_priority=1;PaintedMaterials.add_water_texture(river);river.set_shader_parameter("river_climate",Coast.water_cells)
		mesh_instance.set_surface_override_material(1,river)
	if mesh.get_surface_count()>2:
		var banks:=ShaderMaterial.new();banks.shader=load("res://scripts/world_river_banks.gdshader")
		banks.set_shader_parameter("world_center",Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))
		mesh_instance.set_surface_override_material(2,banks)
	WorldRivers.set_flood_appearance(mesh_instance,Geography.high_water(float(game.get("time",0.0))))
	add_child(mesh_instance)
	var ocean:=MeshInstance3D.new();ocean.mesh=WorldTerrain.build_ocean(mesh)
	var water:=ShaderMaterial.new();water.shader=load("res://scripts/world_ocean.gdshader")
	water.set_shader_parameter("world_center",Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))
	configure_ocean_climate(water)
	PaintedMaterials.add_water_texture(water)
	ocean.material_override=water;mesh_instance.add_child(ocean)
	if is_instance_valid(world_towns):world_towns.refresh_ground()
	if fantasy_sites.get_parent()==null:add_child(fantasy_sites)
	fantasy_sites.bind_world(self)
	if mythic_world.get_parent()==null:add_child(mythic_world)
	mythic_world.bind_world(self)
	if fog!=null:
		if fog_image.get_size()!=Vector2i(Grid.COLS,Grid.ROWS):
			fog.queue_free()
			build_fog()
		else:
			rebuild_fog_mesh()
			update_fog_symbols()

func build_environment() -> void:
	var env := WorldEnvironment.new()
	world_environment=env
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("283741")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("f0f1e0")
	env.environment.ambient_light_energy = 0.85
	env.environment.fog_mode=Environment.FOG_MODE_DEPTH
	env.environment.fog_density=0.36
	env.environment.fog_depth_begin=42.0
	env.environment.fog_depth_end=210.0
	env.environment.fog_sky_affect=0.0
	env.environment.adjustment_brightness=0.89
	env.environment.adjustment_saturation=0.82
	add_child(env)
	vignette=CanvasLayer.new();vignette.name="Vignette";vignette.layer=-1
	var shade:=ColorRect.new();shade.set_anchors_preset(Control.PRESET_FULL_RECT);shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var vignette_material:=ShaderMaterial.new();vignette_material.shader=load("res://scripts/screen_vignette.gdshader");shade.material=vignette_material
	vignette.add_child(shade);vignette.visible=false;add_child(vignette)
	sunlight = DirectionalLight3D.new()
	sunlight.light_color=Color("ffe4be");sunlight.light_energy=0.55
	sunlight.directional_shadow_blend_splits=true
	sunlight.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if graphics_shadow_quality<2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sunlight.position=Vector3(-80,150,90)
	add_child(sunlight);sunlight.look_at(Vector3.ZERO,Vector3.UP)
	fill_light=DirectionalLight3D.new()
	fill_light.light_color=Color("b4d3df");fill_light.light_energy=0.16
	fill_light.position=Vector3(130,90,-120)
	add_child(fill_light);fill_light.look_at(Vector3.ZERO,Vector3.UP)
	update_daylight()

func daylight_hour() -> float:
	return LightLook.visual_hour(elapsed,graphics_daylight)

## Woods, hills and towns of the world map throw shadows as long as they are large enough to
## see; farther out the painted ground carries the relief. The moon casts none.
const WORLD_SHADOW_ZOOM:=46.0
func key_casts_shadow(elevation:float) -> bool:
	return graphics_shadows and elevation>0.07 and (detail_mode or battle_view!=null or zoom<WORLD_SHADOW_ZOOM)

func update_daylight(force:=true) -> void:
	if sunlight==null or fill_light==null or world_environment==null:return
	# Explicit changes of time or view (including a paused game) must
	# refresh the same sample used for clothing, insects, fog and the sky.
	var changed:=sample_precipitation()
	var hour:=daylight_hour()
	if not force and not changed and seasonal_residents.is_empty() and is_equal_approx(previous_lighting_hour,hour):return
	previous_lighting_hour=hour
	if current_weather.is_empty():current_weather=weather_at(player)
	var autumn:=snappedf(current_weather.autumn,.015625)
	if autumn!=previous_autumn:
		RenderingServer.global_shader_parameter_set(&"founders_autumn",autumn)
		previous_autumn=autumn
	if detail_mode and is_instance_valid(detail_root):
		var tailor:=preload("res://scripts/tailor_outfits.gd")
		var climate:=tailor.climate_for(detail_root.tree_biome,detail_root.tree_temperature,detail_root.tree_moisture,elapsed,current_weather)
		if tailor.climate!=climate:
			tailor.climate=climate
			seasonal_residents=get_tree().get_nodes_in_group(&"dressed_residents")
		# Phase seasonal changes across frames when a populated district opens.
		for i in mini(1 if aside.live() else 3,seasonal_residents.size()):
			var actor: Variant=seasonal_residents.pop_back()
			if is_instance_valid(actor) and detail_root.is_ancestor_of(actor) and not actor.has_meta("human_unit"):
				preload("res://scripts/human_factory.gd").dress(actor,int(actor.get_meta("human_era",0)),str(actor.get_meta("human_job","")))

	var cloud:float=current_weather.cloud
	# Diffuse storm light replaces the sharp warm sun. Keep the HUD and atlas clear.
	var wet:=float(precipitation.get("amount")) if is_instance_valid(precipitation) else 0.0
	var angle:=(hour-6.0)*PI/12.0;var elevation:=sin(angle)
	var daylight:=LightLook.daylight(elevation)
	sunlight.shadow_enabled=key_casts_shadow(elevation)
	var direction:=LightLook.direction(angle,elevation)
	sunlight.position=direction*150.0;sunlight.look_at(Vector3.ZERO,Vector3.UP)
	sunlight.light_energy=LightLook.key_energy(elevation,daylight,cloud)*(1.0-.42*wet)
	var flakes:float=wet*current_weather.snow
	var frost:float=current_weather.cover if detail_mode or battle_view!=null else 0.
	if is_instance_valid(precipitation):precipitation.material.set_shader_parameter("daylight",daylight)
	sunlight.light_color=LightLook.key_color(elevation).lerp(Color("c3dbfa"),(.68*wet-.19*flakes)*daylight)
	sunlight.shadow_blur=1.28+.50*cloud+.92*wet
	sunlight.shadow_opacity=1.-.53*wet
	fill_light.light_energy=LightLook.fill_energy(daylight,cloud)
	LightLook.apply_tone(world_environment.environment,detail_mode or battle_view!=null,daylight)
	if fog!=null and fog.material_override!=null:
		var lit:=LightLook.paper_light(daylight,elevation)
		if lit!=fog_light:fog_light=lit;fog.material_override.set_shader_parameter("lit",lit)
	var atmosphere:=world_environment.environment
	var local_scene:bool=detail_mode or battle_view!=null
	var strategy_detail:bool=detail_mode and battle_view==null and not (is_instance_valid(fpv_walker) and fpv_walker.active)
	update_weather_haze(strategy_detail)
	atmosphere.ambient_light_color=LightLook.ambient_color(daylight,elevation).lerp(Color("acc9e8"),maxf(.58*wet,.34*frost)*daylight)
	atmosphere.ambient_light_energy=LightLook.ambient_energy(daylight,cloud,graphics_ambient)*(1.0-.05*wet+.105*frost)
	atmosphere.background_color=Color("111a2b").lerp(Color("617f98"),daylight) if local_scene else FOG_PAPER if not reveal_all else Color("0d2c45")
	var haze:=Color("6f8fa6").lerp(Color("8595a0"),cloud*.42)
	haze=haze.lerp(Color("c79a78"),LightLook.twilight(elevation)*.55*(1.0-wet))
	haze=haze.lerp(Color("647f99"),wet).lerp(Color("b6cadf"),flakes*.78)
	atmosphere.fog_light_color=Color("202e43").lerp(haze,daylight)
	var age: int=detail_root.visual_period if detail_mode and is_instance_valid(detail_root) and battle_view==null else -1
	period_sky.apply(world_environment.environment,age,hour,daylight,elevation,direction,cloud,wet,flakes)

## Kaardi elu detailvaates: liblikad, jaaniussid, linnuparv, hüppavad kalad (scripts/ambient_life.gd).
func update_ambient_life(dt: float) -> void:
	if not detail_mode or not is_instance_valid(detail_root) or battle_view!=null:
		if is_instance_valid(ambient_life):ambient_life.hide()
		return
	if not is_instance_valid(ambient_life) or ambient_life.get_parent()!=detail_root:
		ambient_life=preload("res://scripts/ambient_life.gd").new();ambient_life.name="AmbientLife"
		ambient_life.view=detail_root;detail_root.add_child(ambient_life)
	ambient_life.show()
	var wet:=float(precipitation.get("amount")) if is_instance_valid(precipitation) else 0.0
	ambient_life.step(dt,daylight_hour(),current_weather.season,wet,detail_root.tree_biome,current_weather.temperature,detail_root.to_local(camera_target))

func weather_at(cell:Vector2i)->Dictionary:
	var i:=cell.y*Grid.COLS+cell.x
	var seed_value:=int(game.get("seed",0))
	if cell.x<0 or cell.y<0 or cell.x>=Grid.COLS or cell.y>=Grid.ROWS or i>=grid.size() or heat==null or moisture==null or i>=heat.size() or i>=moisture.size():
		return Weather.sample(seed_value,cell,elapsed,"sea",.5,.5)
	return LivingAtlas.apply_weather(grid[i],Weather.sample(seed_value,cell,elapsed,visual_biome(i),float(heat[i]),float(moisture[i])))

## Weather of the detail view. Near a border it passes gradually into that of the next tile:
## rain, snow and autumn colour must not change over the whole land in one frame. Only the
## picture uses this; the economy reads weather_at() of each tile.
const WEATHER_EDGE:=55.0
const WEATHER_LOOK:=["amount","snow","cover","cloud","autumn","temperature"]
func weather_in_view(cell:Vector2i)->Dictionary:
	var here:=weather_at(cell)
	if camera==null or battle_view!=null:return here
	var at:Vector3=camera.global_position if is_instance_valid(fpv_walker) and fpv_walker.active else camera_target
	var wx:=smoothstep(-WEATHER_EDGE,WEATHER_EDGE,absf(at.x)-112.5);var wz:=smoothstep(-WEATHER_EDGE,WEATHER_EDGE,absf(at.z)-97.5)
	if wx<=0. and wz<=0.:return here
	var side:=Vector2i(1 if at.x>0. else -1,1 if at.z>0. else -1)
	var parts:=[[Vector2i.ZERO,(1.-wx)*(1.-wz)],[Vector2i(side.x,0),wx*(1.-wz)],[Vector2i(0,side.y),(1.-wx)*wz],[side,wx*wz]]
	var mixed:=here.duplicate()
	for key:String in WEATHER_LOOK:mixed[key]=0.
	for part:Array in parts:
		if part[1]<=0.:continue
		var tile:Vector2i=cell+part[0]
		var weather:=here if part[0]==Vector2i.ZERO or tile.x<0 or tile.y<0 or tile.x>=Grid.COLS or tile.y>=Grid.ROWS else weather_at(tile)
		for key:String in WEATHER_LOOK:mixed[key]+=float(weather.get(key,0.))*float(part[1])
	for key:String in WEATHER_LOOK:mixed[key]=snappedf(mixed[key],.004)
	return mixed

func route_speed(a:Dictionary,b:Dictionary)->float:
	var boost:=Roads.road_boost(game,a,b,game.time)
	var i:=int(b.r)*Grid.COLS+int(b.c)
	if i<0 or i>=grid.size():return boost
	return boost*LivingAtlas.travel(grid[i],elapsed)

func update_precipitation()->void:
	update_daylight(false)

func sample_precipitation()->bool:
	var local_view:=(detail_mode and is_instance_valid(detail_root)) or battle_view!=null
	var cell:=player
	if battle_view!=null and game.get("battle") is Dictionary and game.battle.has("cell"):
		cell=Vector2i(int(game.battle.cell.c),int(game.battle.cell.r))
	elif detail_mode and is_instance_valid(detail_root):cell=detail_root.tree_cell
	var weather:=weather_in_view(cell) if local_view else weather_at(cell)
	if local_view and OS.get_environment("FOH_RAIN")=="1":
		# Screenshot tool only. Never change household or production samples.
		weather.merge({"amount":1.,"snow":0.,"cover":0.,"cloud":1.},true)
	var view_id:int=battle_view.get_instance_id() if battle_view!=null else detail_root.get_instance_id() if local_view else 0
	var changed:=weather_view_id!=view_id or weather_cell!=cell or current_weather!=weather
	if weather_view_id!=view_id:seasonal_residents.clear()
	weather_view_id=view_id
	weather_cell=cell
	current_weather=weather
	if local_view and not is_instance_valid(precipitation):
		precipitation=preload("res://scripts/weather_precipitation.gd").new()
		precipitation.name="Precipitation"
		add_child(precipitation)
	if is_instance_valid(precipitation):
		precipitation.apply_sample(weather,get_viewport().get_camera_3d(),local_view)
	var wet:float=weather.amount if local_view else 0.
	var heading:=float(int(game.get("seed",0))%997)*.143+sin(elapsed*.025)*.55
	var strength:=.64+.21*sin(elapsed*.17)+.38*wet
	RenderingServer.global_shader_parameter_set(&"founders_wind",Vector4(cos(heading),sin(heading),strength,elapsed))
	return changed

func build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 43.0
	camera.far = 2000
	add_child(camera)
	camera.current = true

func atlas_bearing() -> Vector3:
	return ATLAS_BEARING.normalized().lerp(DETAIL_BEARING.normalized(),1.0-smoothstep(7.5,23.0,zoom)).normalized()

func update_town_focus() -> void:
	if is_instance_valid(world_towns):world_towns.zoomed(zoom)
	scale_map_figures()
	if road_root!=null:
		for road in road_root.get_children():
			if road is MeshInstance3D and road.is_in_group("atlas_roads"):road.material_override.set_shader_parameter("map_width",road_width_at(zoom))

func start_detail_view(at: Vector2i,default_focus: Vector3) -> void:
	var center:=cell_position(at)+Vector3(1,0,1)
	var delta:=world_camera_target-center
	camera_target=default_focus
	if world_zoom<=8.4 and absf(delta.x)<0.98 and absf(delta.z)<0.98:
		camera_target=Vector3(delta.x*112.5,0.0,delta.z*97.5)
	zoom=191.7
	map_change_time=MAP_CHANGE_DURATION
	map_change_start=1.30 if world_zoom<=11.0 else 1.15

# Zoom and local precipitation may change independently (including on pause).
func update_weather_haze(strategy_detail:bool)->float:
	var env:=world_environment.environment
	var focus:=zoom/(2.*tan(deg_to_rad(camera.fov*.5))) if strategy_detail and camera!=null else 0.
	var wet:float=precipitation.amount if is_instance_valid(precipitation) else 0.
	env.fog_density=(.34 if strategy_detail else .36)+.12*wet
	env.fog_depth_begin=lerpf(maxf(42.,focus*1.21),maxf(8.,focus*.58),wet)
	env.fog_depth_end=lerpf(maxf(210.,focus*1.94),maxf(103.,focus*2.15),wet)
	return focus

## Bounced light, corners, light shafts and flame shadows of the Forward+ renderer. Runs every
## frame: mist, daylight and fading shadows go on while the camera stands still.
func update_scene_light(delta:float)->void:
	if not SceneLight.rich() or world_environment==null or camera==null:return
	var walking:bool=is_instance_valid(fpv_walker) and fpv_walker.active
	var focus:=zoom/(2.*tan(deg_to_rad(camera.fov*.5))) if detail_mode and battle_view==null else 70.
	var view:=SceneLight.WALK if walking else SceneLight.TOWN if detail_mode or battle_view!=null else SceneLight.MAP
	var hour:=daylight_hour();var elevation:=sin((hour-6.0)*PI/12.0)
	if walking and detail_mode and is_instance_valid(detail_root) and walk_wood_at.distance_squared_to(camera.global_position)>9.:
		walk_wood_at=camera.global_position
		walk_wood_goal=SceneLight.woodland(detail_root.tree_transforms,detail_root.to_local(walk_wood_at))
	walk_wood=move_toward(walk_wood,walk_wood_goal,delta*.35) if walking else walk_wood_goal
	var wet:=float(precipitation.amount) if is_instance_valid(precipitation) else 0.0
	var tile:Vector2i=detail_root.tree_cell if detail_mode and is_instance_valid(detail_root) else player
	if tile!=light_tile:
		light_tile=tile;light_ground_goal=terrain_color(clampi(tile.y*Grid.COLS+tile.x,0,grid.size()-1)) if not grid.is_empty() else Color("6b7a4c")
	light_ground=light_ground.lerp(light_ground_goal,1.0-exp(-delta*1.4))
	SceneLight.apply(world_environment.environment,sunlight,view,focus,{"hour":hour,"daylight":LightLook.daylight(elevation),"elevation":elevation,"cloud":float(current_weather.get("cloud",0.)),"wet":wet,"wood":walk_wood if walking else 0.,"ground":light_ground,"snow":float(current_weather.get("cover",0.))})
	SceneLight.share_shadows(get_tree(),camera.global_position if walking else camera_target,view,delta)

func update_camera() -> void:
	var walking: bool = is_instance_valid(fpv_walker) and fpv_walker.active
	if world_environment != null:
		var environment := world_environment.environment
		var local_view := detail_mode or battle_view != null
		environment.fog_enabled = local_view
		# Grade the 3D scene too on the campaign map, not the HUD canvas.
		environment.adjustment_enabled = true
		environment.adjustment_brightness = LightLook.exposure(local_view,graphics_ambient)
		LightLook.apply_tone(environment,local_view,LightLook.daylight(sin((daylight_hour()-6.0)*PI/12.0)))
		# ajastu värvitoon ja sära tule/akende ümber (detail- ja lahinguvaade)
		var period:int=detail_root.visual_period if detail_mode and is_instance_valid(detail_root) else -1
		environment.adjustment_color_correction=LightLook.era_grade(period) if local_view and period>=0 else null
		LightLook.apply_glow(environment,local_view)
		if is_instance_valid(vignette):vignette.visible=local_view and not walking
		# Measure haze from the part of the detail map the strategy camera is looking at.
		# Walking and battles keep their existing near-field atmospheric depth.
		var strategy_detail := detail_mode and battle_view == null and not walking
		var focus_distance:=update_weather_haze(strategy_detail)
		if sunlight!=null:
			sunlight.directional_shadow_max_distance=clampf(focus_distance+29.0,100.0,185.0) if strategy_detail else 100.0 if local_view else clampf(zoom*2.7,40.0,190.0)
	if walking:camera.near=.05;fpv_walker.apply_camera();return
	var blend:=smoothstep(0.0,MAP_CHANGE_DURATION,map_change_time)
	var visual_zoom:=zoom*lerpf(1.0,map_change_start,blend)
	camera.size=visual_zoom
	if sunlight!=null:
		var elevation:=sin((daylight_hour()-6.0)*PI/12.0)
		sunlight.shadow_enabled=key_casts_shadow(elevation)
	camera.near=.05
	if detail_mode:
		var look_target:=camera_target+Vector3(0,maxf(0.0,detail_rendered_height(camera_target.x,camera_target.z)),0)
		camera.position = look_target + DETAIL_BEARING.normalized()*visual_zoom/(2.0*tan(deg_to_rad(camera.fov/2.0)))
		camera.position.y=maxf(camera.position.y,detail_rendered_height(camera.position.x,camera.position.z)+4.0)
		camera.look_at(look_target, Vector3.UP)
	else:
		var height:=visual_zoom/(2.0*tan(deg_to_rad(camera.fov/2.0)))
		camera.position = camera_target + atlas_bearing()*height
		# Nothing stands close to this camera. A distant near plane keeps the sea
		# apart from its bed, which lies less than 0.02 below it.
		camera.near=clampf(height*.12,.05,40.0)
		camera.look_at(camera_target,Vector3.UP)
		update_town_focus()

func build_marker() -> void:
	world_towns=preload("res://scripts/world_towns.gd").new()
	world_towns.host=self
	add_child(world_towns)
	world_vegetation=Node3D.new()
	world_vegetation.set_script(WorldVegetation)
	world_vegetation.host=self
	add_child(world_vegetation)
	var life:=Node3D.new();life.set_script(preload("res://scripts/world_life.gd"));life.name="WorldLife";life.host=self;add_child(life)
	marker = MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=0.55;ring.outer_radius=0.62
	marker.mesh=ring
	WorldMarkerModels.add_people(marker,"settler",0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f4cb64")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = material
	add_child(marker)
	other_settler_root=Node3D.new()
	add_child(other_settler_root)
	city_marker_root=Node3D.new()
	add_child(city_marker_root)
	road_root=Node3D.new()
	add_child(road_root)
	landmark_root=Node3D.new()
	add_child(landmark_root)
	raid_root=Node3D.new();add_child(raid_root)
	merchant_root=Node3D.new();add_child(merchant_root)
	ship_root=Node3D.new();add_child(ship_root)
	army_root=Node3D.new()
	add_child(army_root)
	update_marker()

func refresh_visibility(beside:=false) -> void:
	var previous_revision:=int(game.get("visionRevision",0))
	refresh_city_territory(false,beside)
	for army in game.get("armies",[]):Campaign.reveal(game,int(army.team),int(army.c),int(army.r),2)
	for person in game.get("settlers",[]):
		if person.get("embarked")==null:Campaign.reveal(game,int(person.team),int(person.c),int(person.r),2)
	Campaign.refresh_beacons(game)
	for ship in game.get("ships",[]):
		if float(ship.get("hp",0))>0:Campaign.reveal(game,int(ship.team),int(ship.c),int(ship.r),3 if ship.kind=="dispatch" else 2)
	if int(game.get("visionRevision",0))!=previous_revision:refresh_fog()

## Borders that are being drawn beside the picture; 0 when none are.
var territory_under_way:=0
var territory_ticket:=0

func refresh_city_territory(refresh_fog_after:=true,beside:=false) -> void:
	if territory_under_way!=0:
		if beside:return
		territory_under_way=0;territory_stamp=""
	var parts: Array[String]=[]
	for city in game.cities:
		var realm: Dictionary=city.economy.realms[city.team]
		city.radius=CityTerritory.grown_radius(float(city.get("radius",1)),float(realm.pop))
		var developed: Array[String]=[]
		for key in city.get("districts",{}):
			var district: Dictionary=city.districts[key]
			for building in district.get("economy",{}).get("buildings",[]):
				if not building.get("virtual",false) and float(building.get("hp",0))>0:developed.append(str(key));break
		developed.sort()
		parts.append("%s:%s:%s:%s:%s:%s" % [city.id,city.team,city.c,city.r,city.radius,",".join(developed)])
	var allocation_order:=PackedStringArray()
	for city:Dictionary in CityTerritory.allocation_order(game.cities):allocation_order.append(str(int(city.id)))
	var county_stamp:=str(game.get("seed",0))+"|"+"|".join(parts)+"|order:"+",".join(allocation_order)
	parts.clear()
	var villages: Array = []
	for landmark in game.get("landmarks",[]):
		if landmark.get("kind")=="village" and landmark.get("claimedBy")!=null and not landmark.get("destroyedV276",false):
			villages.append(landmark)
			parts.append("v%d,%d,%d" % [int(landmark.c),int(landmark.r),int(landmark.claimedBy)])
	var stamp:=county_stamp+"|"+"|".join(parts)
	if stamp==territory_stamp:return
	var dry_land:=int(territory_allocation.get("land_count",0))
	if territory_stamp.is_empty() or dry_land==0:
		dry_land=0
		for cell:Dictionary in grid:
			if cell.get("land",false):dry_land+=1
	var recalculate_counties:bool=territory_stamp.is_empty() or territory_allocation.get("county_stamp","")!=county_stamp
	territory_stamp=stamp
	var previous_revision:=int(game.get("visionRevision",0))
	if beside:
		territory_ticket+=1;var ticket:=territory_ticket;territory_under_way=ticket
		aside.submit(func():
			var made:=work_out_territory(county_stamp,villages,recalculate_counties,dry_land)
			Aside.later(func():
				if territory_under_way!=ticket:return
				territory_under_way=0;take_territory(made)
				if int(game.get("visionRevision",0))!=previous_revision:refresh_fog()),true)
		return
	take_territory(work_out_territory(county_stamp,villages,recalculate_counties,dry_land))
	if refresh_fog_after and int(game.get("visionRevision",0))!=previous_revision:refresh_fog()

func take_territory(made:Dictionary) -> void:
	territory_allocation=made.allocation
	if made.has("resources"):
		for town:Dictionary in game.cities:town.countyResources=made.resources.get(int(town.id),{})

func work_out_territory(county_stamp:String,villages:Array,recalculate_counties:bool,dry_land:int) -> Dictionary:
	var cell_at=func(p):
		var c:=int(p.c);var r:=int(p.r)
		return grid[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else null
	var made:={};var allocation:Dictionary=territory_allocation.duplicate()
	if recalculate_counties:
		allocation=CityTerritory.allocate_territory(game.cities,cell_at,func(city):return city.radius)
		allocation.county_stamp=county_stamp
		var goods:={};made.resources=goods
		for tile_key:String in allocation.territory:
			Aside.breathe()
			var owner:Dictionary=allocation.territory[tile_key];var id:=int(owner.id)
			if not goods.has(id):goods[id]={}
			var parts_xy:=tile_key.split(":")
			var c:=int(parts_xy[0]);var r:=int(parts_xy[1])
			var cell:Dictionary=grid[r*Grid.COLS+c]
			for good:String in cell.get("deposits",{}):
				if cell.deposits[good]:goods[id][good]=int(goods[id].get(good,0))+1
			if is_coast(c,r):goods[id].fish=int(goods[id].get("fish",0))+1
	allocation.national=CityTerritory.national_territory(allocation.territory,villages,cell_at)
	allocation.land_count=dry_land
	var controlled:=0
	for key in allocation.national:
		Aside.breathe()
		var city: Dictionary=allocation.national[key]
		var coords:=str(key).split(":")
		var x:=int(coords[0])
		var y:=int(coords[1])
		if grid[y*Grid.COLS+x].land:controlled+=1
		Campaign.reveal(game,int(city.team),x,y,0)
	allocation.controlled_land=controlled
	for city in game.cities:
		Aside.breathe()
		Campaign.reveal(game,int(city.team),int(city.c),int(city.r),maxi(2,int(city.radius)))
	made.allocation=allocation
	return made

func clear_territory_layers() -> void:
	territory_visual_stamp=""

func update_territory_visual() -> void:
	if detail_mode or terrain==null:return
	var stamp: String=territory_stamp+":"+str(game.get("visionRevision",0))+":"+str(reveal_all)+":"+str(terrain.get_instance_id())+":"+str(preload("res://scripts/match_setup.gd").colors)
	if stamp==territory_visual_stamp:return
	territory_visual_stamp=stamp
	var ground:=terrain.get_surface_override_material(0) as ShaderMaterial
	if ground==null:return
	var picture:=WorldTerritory.image(territory_allocation.get("national",{}),game.explored[0],reveal_all,grid)
	AtlasGround.update_layer(ground,"realms",ImageTexture.create_from_image(picture))

# People, wagons and ships stay readable beside the enlarged towns.
func scale_map_figures() -> void:
	var size:=1.0+.55*smoothstep(8.0,24.0,zoom)+1.15*smoothstep(24.0,90.0,zoom)
	for root in [army_root,other_settler_root,raid_root,merchant_root,ship_root]:
		if root==null:continue
		for icon in root.get_children():
			if icon is Node3D and not is_equal_approx(icon.scale.x,size):icon.scale=Vector3.ONE*size
	if marker!=null:marker.scale=Vector3.ONE*size

static func road_width_at(view_zoom: float) -> float:
	return .055*smoothstep(8.0,40.0,view_zoom)+.12*smoothstep(40.0,160.0,view_zoom)

func update_world_roads() -> void:
	if road_root==null:return
	road_root.visible=not detail_mode
	if not road_root.visible:return
	var stamp: String="%s:%s:%s:%s:%s:%s" % [game.get("roadRevision",0),game.get("railRevision",0),game.get("visionRevision",0),reveal_all,game.ages,territory_stamp]
	if stamp==road_visual_stamp:return
	road_visual_stamp=stamp
	for child in road_root.get_children():child.queue_free()
	var surfaces: Dictionary={}
	var long_walls:=preload("res://scripts/harbor_walls.gd").new()
	for edge in Roads.visual_network(game,game.explored[0],reveal_all):
		var a: Vector2i=edge.a;var b: Vector2i=edge.b;var level:=int(edge.level)
		var owner: Variant=territory_allocation.get("territory",{}).get(str(a.x)+":"+str(a.y))
		if owner==null:owner=territory_allocation.get("territory",{}).get(str(b.x)+":"+str(b.y))
		var team:=int(owner.team) if owner is Dictionary else 0
		var age:=clampi(int(game.ages[team]),0,6)
		var surfaces_by_age: Array=[[1,1,1,1],[8,9,9,9],[8,10,10,10],[2,3,4,4],[2,3,4,5],[3,6,6,5],[3,6,7,7]]
		var appearance: int=surfaces_by_age[age][level-1]
		if not surfaces.has(appearance):
			var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[appearance]=surface
		var surface: SurfaceTool=surfaces[appearance]
		var half_width: float=1.1*[0.0,0.78,0.9,1.05,1.575][level]*0.86*0.04
		var road_lift := 0.020 if age in [1,2] else 0.09
		for i in range(edge.points.size()-1):
			var start: Vector2=edge.points[i];var end: Vector2=edge.points[i+1]
			var p:=Vector3((start.x-Grid.WORLD_CENTER_X)*0.04,0,(start.y-Grid.WORLD_CENTER_Z)*0.04)
			var q:=Vector3((end.x-Grid.WORLD_CENTER_X)*0.04,0,(end.y-Grid.WORLD_CENTER_Z)*0.04)
			var direction: Vector3=(q-p).normalized();var normal:=Vector3(-direction.z,0,direction.x)
			if edge.get("longWalls",false):long_walls.map_span(p,q,half_width,world_marker_height)
			var px:=Grid.ORIGIN_X+(p.x+Grid.COLS)*25.0;var pz:=Grid.ORIGIN_Z+(p.z+Grid.ROWS)*25.0
			var qx:=Grid.ORIGIN_X+(q.x+Grid.COLS)*25.0;var qz:=Grid.ORIGIN_Z+(q.z+Grid.ROWS)*25.0
			var edge_p:=0.95+0.055*sin(px*0.19+sin(pz*0.15)*1.3)+0.025*sin(pz*0.39+px*0.22)
			var edge_q:=0.95+0.055*sin(qx*0.19+sin(qz*0.15)*1.3)+0.025*sin(qz*0.39+qx*0.22)
			var left:=p-normal*half_width*edge_p;var right:=p+normal*half_width*edge_p
			var next_left:=q-normal*half_width*edge_q;var next_right:=q+normal*half_width*edge_q
			var corners: Array=[[left,-normal,0.0],[right,normal,1.0],[next_right,normal,1.0],[left,-normal,0.0],[next_right,normal,1.0],[next_left,-normal,0.0]]
			for corner in corners:
				var v: Vector3=corner[0]
				surface.set_normal(corner[1]);surface.set_uv(Vector2(corner[2],0.0))
				v.y=WorldTerrain.mesh_elevation(world_mesh_samples,Grid.ORIGIN_X+(v.x+Grid.COLS)*25.0,Grid.ORIGIN_Z+(v.z+Grid.ROWS)*25.0)+road_lift
				surface.add_vertex(v)
	long_walls.install(road_root)
	var colors: Array=["","716147","7e6b50","817767","8b8170","9a9182","858682","545a5a","947751","a38e6f","8b8580"]
	for appearance in surfaces:
		var node:=MeshInstance3D.new();node.mesh=surfaces[appearance].commit()
		var material:=ShaderMaterial.new();material.shader=preload("res://scripts/world_road.gdshader")
		material.set_shader_parameter("surface",Color(colors[appearance]));material.set_shader_parameter("paved",1.0 if appearance in [3,4,5,6,7,10] else 0.0)
		material.set_shader_parameter("map_width",road_width_at(zoom))
		node.material_override=material;node.add_to_group("atlas_roads");road_root.add_child(node)
	var rails:=SurfaceTool.new();rails.begin(Mesh.PRIMITIVE_LINES);var rail_count:=0
	for edge in game.get("railEdges",{}):
		var parts:=str(edge).split(":")
		if parts.size()!=2:continue
		var a:=int(parts[0]);var b:=int(parts[1]);var ac:=a%Grid.COLS;var ar:=floori(float(a)/Grid.COLS);var bc:=b%Grid.COLS;var br:=floori(float(b)/Grid.COLS)
		if not reveal_all and (not game.explored[0].has(str(ac)+":"+str(ar)) or not game.explored[0].has(str(bc)+":"+str(br))):continue
		var start:=cell_position(Vector2i(ac,ar))+Vector3(1,0,1);var end:=cell_position(Vector2i(bc,br))+Vector3(1,0,1)
		var direction: Vector3=(end-start).normalized();var normal:=Vector3(-direction.z,0,direction.x)*0.096
		for offset in [-1,1]:
			for v in [start+normal*offset,end+normal*offset]:
				var p: Vector3=v;p.y=world_marker_height(p)+0.056;rails.add_vertex(p);rail_count+=1
		for step in range(1,10):
			var middle:=start.lerp(end,float(step)/10.0)
			for v in [middle-normal*1.25,middle+normal*1.25]:
				var p: Vector3=v;p.y=world_marker_height(p)+0.0488;rails.add_vertex(p);rail_count+=1
	if rail_count>0:
		var node:=MeshInstance3D.new();node.mesh=rails.commit();var mat:=StandardMaterial3D.new();mat.albedo_color=Color("36424a");mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;node.material_override=mat;road_root.add_child(node)

func refresh_city_options() -> void:
	if city_select==null:return
	if not city_created or game.cities.is_empty():
		city_row.visible=false;city_select.clear();city_select_stamp="";return
	city_row.visible=game.cities.size()>1 or settler_mode
	var parts: Array[String]=[]
	for city in game.cities:parts.append("%s:%s:%s" % [city.id,city.team,city.get("name","")])
	var stamp: String="|".join(parts)
	if stamp==city_select_stamp and city_select.item_count>0:
		for i in city_select.item_count:
			if int(city_select.get_item_metadata(i))==int(game.cities[active_city_index].id):city_select.select(i);break
		return
	city_select_stamp=stamp;city_select.clear()
	for city in game.cities:
		if int(city.team)!=0:continue
		city_select.add_item(str(city.get("name","Town")))
		city_select.set_item_metadata(city_select.item_count-1,int(city.id))
		if int(city.id)==int(game.cities[active_city_index].id):city_select.select(city_select.item_count-1)

func switch_city(index: int) -> void:
	if not city_created or index<0 or index>=city_select.item_count:return
	var id:=int(city_select.get_item_metadata(index));var next:=-1
	for i in game.cities.size():
		if int(game.cities[i].id)==id and int(game.cities[i].team)==0:next=i;break
	if next<0:return
	if next==active_city_index and not settler_mode and selected_entity!="army":selected_entity="city";waiting_band=-1;return
	if detail_mode:toggle_detail()
	settler_mode=false;selected_entity="city";waiting_band=-1
	army_row.visible=true
	active_city_index=next
	var city: Dictionary=game.cities[active_city_index]
	player=Vector2i(int(city.c),int(city.r));camera_target=cell_position(player);world_camera_target=camera_target
	selected_building_index=-1;army_command_mode=false
	prepare_city_navigation(city);detail_button.text="Open the town's detail map"
	update_camera();update_marker();update_resources_status();refresh_research_options();refresh_city_options();refresh_settler_options()
	update_status("Selected town: "+str(city.name))

func refresh_settler_options() -> void:
	if settler_select==null:return
	settler_row.visible=city_created and not detail_mode
	if not city_created:
		settler_select.clear();settler_select_stamp="";return
	var selected_id: int=int(settler.get("id",-1)) if settler_mode else (int(settler_select.get_item_metadata(settler_select.selected)) if settler_select.selected>=0 and settler_select.item_count>0 else -1)
	var ids: Array[String]=[]
	for candidate in game.settlers:
		if int(candidate.team)==0:ids.append(str(int(candidate.id)))
	var stamp:=",".join(ids)
	settler_select.disabled=ids.is_empty()
	settler_choose_button.disabled=ids.is_empty()
	if ids.is_empty():
		if settler_select_stamp!="none":
			settler_select.clear();settler_select.add_item("No settler");settler_select.set_item_metadata(0,-1);settler_select_stamp="none"
		return
	if stamp==settler_select_stamp and settler_select.item_count>0:
		for i in settler_select.item_count:
			if int(settler_select.get_item_metadata(i))==selected_id:settler_select.select(i);break
		return
	settler_select_stamp=stamp;settler_select.clear()
	for candidate in game.settlers:
		if int(candidate.team)!=0:continue
		settler_select.add_item("Settler %d" % (int(candidate.id)+1))
		settler_select.set_item_metadata(settler_select.item_count-1,int(candidate.id))
		if int(candidate.id)==selected_id:settler_select.select(settler_select.item_count-1)

func recruitment_reason() -> String:
	if not city_created or active_city_index<0 or active_city_index>=game.cities.size():return "Choose your town."
	var city:Dictionary=game.cities[active_city_index]
	if int(city.team)!=0:return "Choose your town."
	return Settlement.recruit_error(game,city)

func recruit_new_settler() -> bool:
	var reason:=recruitment_reason()
	if not reason.is_empty():
		update_status(reason)
		return false
	var result:=Settlement.recruit_settler(game,game.cities[active_city_index])
	if result.has("error"):update_status(result.error);return false
	refresh_settler_options()
	for i in settler_select.item_count:
		if int(settler_select.get_item_metadata(i))==int(result.settler.id):settler_select.select(i);break
	update_resources_status()
	if detail_mode:
		# The player stays in the town; the band waits at its tile on the world map.
		update_status("The settlers are ready. Choose them from Cities when you want to lead them out.")
		return true
	select_owned_settler()
	return true

## Option of the player's own town on this tile, or -1.
func own_city_option(tile: Vector2i) -> int:
	for city:Dictionary in game.cities:
		if int(city.team)!=0 or int(city.c)!=tile.x or int(city.r)!=tile.y:continue
		for option in city_select.item_count:
			if int(city_select.get_item_metadata(option))==int(city.id):return option
	return -1

## A selected band cannot settle here: it is still on the road or the land is taken.
func settler_cannot_camp() -> bool:
	return city_created and settler_mode and not settlement_refusal(settler).is_empty()

## Why this band cannot found a town where it stands, in words for the player; empty when it can.
func settlement_refusal(band: Dictionary) -> String:
	if band.get("embarked")!=null:return tr("The settlers are aboard a ship. Land them first.")
	if not band.path.is_empty():return tr("The settlers are still on the road; %d tiles left.")%band.path.size()
	return settlement_refusal_at(Vector2i(int(band.c),int(band.r)),band)

func settlement_refusal_at(tile: Vector2i,band: Dictionary) -> String:
	var nearest: Dictionary={};var gap:=Settlement.MIN_CITY_DISTANCE
	for city: Dictionary in game.cities:
		var away:=maxi(absi(int(city.c)-tile.x),absi(int(city.r)-tile.y))
		if away<gap:gap=away;nearest=city
	if not nearest.is_empty():
		if gap==0:return tr("%s already stands here. Lead the settlers at least %d tiles away to found another town.")%[nearest.name,Settlement.MIN_CITY_DISTANCE]
		return tr("No town can be founded here: %s is only %d tiles away and there must be at least %d.")%[nearest.name,gap,Settlement.MIN_CITY_DISTANCE]
	refresh_city_territory()
	if settlement_claimed(band,"%d:%d"%[tile.x,tile.y]):return tr("No town can be founded here: the land already belongs to a village or a realm.")
	return ""

## “Choose town site”: on the band's own land this founds the town. Elsewhere the player learns
## why not, and the next click on the map leads the band on. Never opens another town.
func choose_town_site() -> void:
	if detail_mode:select_city_site();return
	var reason:=settlement_refusal(settler) if city_created and settler_mode else ""
	if reason.is_empty():
		toggle_detail()
		if detail_mode and settler_mode:update_status("Choose a town site on the detail map.")
		return
	if settler.path.is_empty() and settler.get("embarked")==null:
		begin_settler_order()
		reason+=" "+tr("Click free land to lead them there; green numbers mark good places.")
	update_status(reason)

## The band that was selected when the player opened a map without it.
var waiting_band:=-1

func set_band_aside() -> void:
	waiting_band=int(settler.id)
	settler_mode=false;selected_entity="city";settler_command_mode=false
	var city: Dictionary=game.cities[active_city_index]
	player=Vector2i(int(city.c),int(city.r))

## After that map closes the band is selected again, unless the player chose something else.
func bring_band_back() -> void:
	var id:=waiting_band;waiting_band=-1
	if id<0 or not city_created or settler_mode or selected_entity not in ["city","building"]:return
	for band: Dictionary in game.settlers:
		if int(band.id)!=id or int(band.team)!=0:continue
		settler=band;settler_mode=true;selected_entity="settler";army_command_mode=false;local_nav=null
		player=Vector2i(int(band.c),int(band.r))
		army_row.visible=false;detail_button.text="Open the settler's detail map"
		refresh_city_options();refresh_settler_options()
		return

func announce_arrival(band: Dictionary,chosen: bool) -> void:
	var reason:=settlement_refusal(band)
	if not reason.is_empty():update_status(tr("The settlers have arrived.")+" "+reason)
	elif chosen:update_status(tr("The settlers have arrived. Press “Choose town site” to found a town here."))
	else:update_status(tr("The settlers have arrived on free land. Choose them from Cities to found a town."))

func select_player_settler() -> void:
	if city_created:
		select_owned_settler()
		return
	if settler.is_empty():update_status("You have no settler.");return
	selected_entity="settler";army_command_mode=false
	if detail_mode:toggle_detail()
	player=Vector2i(int(settler.c),int(settler.r));focus_selected_entity()
	update_status("Settler selected.")
func select_owned_settler() -> void:
	if not city_created or settler_select.selected<0:update_status("You have no settler.");return
	var id:=int(settler_select.get_item_metadata(settler_select.selected));var selected: Variant=null
	for candidate in game.settlers:
		if int(candidate.id)==id and int(candidate.team)==0:selected=candidate;break
	if selected==null:update_status("You have no settler.");return
	if detail_mode:toggle_detail()
	waiting_band=-1
	settler=selected;settler_mode=true;selected_entity="settler";army_command_mode=false;local_nav=null
	player=Vector2i(int(settler.c),int(settler.r));camera_target=cell_position(player);world_camera_target=camera_target
	army_row.visible=false;detail_button.text="Open the settler's detail map"
	refresh_city_options();refresh_settler_options();update_camera();update_marker()
	update_status("Settler selected. Move to free land and press “Choose town site”. Green numbers mark recommended tiles.")

func army_has_units(army: Dictionary) -> bool:
	for unit in game.get("units",[]):
		if int(unit.team)==int(army.team) and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not ArmyExperience.is_garrisoned(unit):return true
	return false

func toggle_auto_explore() -> void:
	var army: Variant=selected_army()
	if army==null or not Discoveries.army_has_scout(game,army):
		update_status("Automatic exploration needs an explorer.")
		return
	army.autoExplore=not bool(army.get("autoExplore",false))
	army.path=[];army.travelClock=0.0;army.travelDuration=0.0;army.waitingForShip=false
	selected_entity="army";army_command_mode=false
	update_status("The explorer now surveys unknown land and find sites on its own." if army.autoExplore else "Automatic exploration stopped.")

func tick_auto_explore(delta: float) -> void:
	game.autoExploreClock=float(game.get("autoExploreClock",0))+delta
	if float(game.autoExploreClock)<1.5:return
	game.autoExploreClock=0.0
	for army in game.armies:
		if int(army.team)!=0 or not army.get("autoExplore",false) or army.get("hiddenInBandV274",false) or army.get("embarked")!=null or not army.get("path",[]).is_empty() or not Discoveries.army_has_scout(game,army):continue
		if Discoveries.awaiting_survey(game,army):continue
		var stamp: String="%s:%s:%s:%s" % [army.c,army.r,game.get("visionRevision",0),game.get("crossingRevision",0)]
		if army.get("waitingForShip",false) and army.get("waitingStamp","")==stamp:continue
		var path: Variant=Discoveries.exploration_path(game,grid,army,func(p):return army_can_traverse(p))
		if path is Array and not path.is_empty():army.path=path;army.stance="move";army.waitingForShip=false
		elif not army.get("waitingForShip",false):
			army.waitingForShip=true;army.waitingStamp=stamp
			update_status("The explorer is waiting for a harbour and a transport ship to explore lands overseas.")
		else:army.waitingStamp=stamp
	var transport_active:=false
	for ship in game.get("ships",[]):
		if int(ship.team)!=0 or float(ship.hp)<=0:continue
		if ship.kind=="transport":transport_active=true
		if not ship.get("autoSurvey",false) or not ship.path.is_empty():continue
		if ship.kind in ["warship","ram_galley"]:
			AINavy.guard_coast(game,ship,grid,ensure_sea_distances())
		elif ship.kind=="fishing_boat":
			if not ship.has("fishingTrip") and float(game.time)>=float(ship.get("nextTrip",0)):
				AINavy.assign_fishing_ground(game,ship,grid,ensure_sea_distances())
				ship.nextTrip=float(game.time)+12.
		else:
			var course:Variant=NavalExploration.sea_path_to_unknown(game,ship,grid,ensure_sea_distances())
			if course is Array and not course.is_empty():ship.path=course
			else:
				ship.autoSurvey=false
				update_status(tr("All reachable waters have been surveyed."))
	if transport_active:
		NavalExploration.tick_player(game,grid,ensure_sea_distances(),army_can_traverse,merchant_land_path,territory_allocation.get("national",{}))

func collect_discovery(team: int,position: Dictionary) -> void:
	var result:=Discoveries.collect(game,team,position)
	if result.has("text"):
		landmark_stamp=""
		if result.landmark.kind=="village":refresh_city_territory()
		if team==0:update_status(result.text,false)
func act_on_ruins(id: String,action: String,on_foot:=false) -> Dictionary:
	var site:=Discoveries.find_site(game,id)
	var entrance:Variant=null
	if on_foot:
		if not is_instance_valid(fpv_walker) or not fpv_walker.active or not is_instance_valid(detail_root) or str(detail_root.get_meta("ruin_id",""))!=id:
			return {"error":"Move closer to the entrance."}
		entrance=detail_root.get_meta("relic_center",Vector2.ZERO)
	var result:=Discoveries.survey(game,grid,site,action,entrance)
	if result.is_empty():return {"error":"The site is not accessible."}
	if result.has("error"):return result
	var clue: Dictionary=result.get("clue",{})
	if not clue.is_empty():
		Campaign.reveal(game,0,int(clue.c),int(clue.r),1)
		if clue.kind=="trade":
			var route: Variant=Grid.find_path(grid,Vector2i(int(site.c),int(site.r)),Vector2i(int(clue.c),int(clue.r)),Geography.traversable_cell)
			if route!=null:
				for point: Vector2i in route:Campaign.reveal(game,0,point.x,point.y,0)
		refresh_fog()
	landmark_stamp=""
	if is_instance_valid(detail_root) and str(detail_root.get_meta("ruin_id",""))==id:detail_root.update_ruins(site)
	update_status(result.text,false)
	update_resources_status()
	return result

var wild_herds:=Lumber.GamePopulation.new()

func settled_herd_tile(tile:Vector2i)->bool:
	return DistrictContexts.at_city(game.cities,tile)!=null

func initialize_living_map() -> void:
	wild_herds=Lumber.GamePopulation.new()
	Discoveries.initialize_villages(game,grid,is_forest_core)
	ford_flood_active=Geography.high_water(float(game.time))
	Geography.set_ford_floods(grid,ford_flood_active)
	ford_detour_cache.clear()
	village_tick_day=-1

var ford_flood_active:=false
var ford_detour_cache: Dictionary={}
var village_tick_day:=-1

func tick_living_map() -> void:
	if game.has("ecologyVersion"):
		Lumber.GamePopulation.migrate(game,Grid.ROWS)
		wild_herds.tick_surveys(game,elapsed,settled_herd_tile)
	var day:=floori(elapsed/Discoveries.DAY)
	if day!=village_tick_day:
		village_tick_day=day
		if Discoveries.tick_villages(game):
			landmark_stamp=""
			refresh_observed_village()
	var flooded:=Geography.high_water(elapsed)
	if flooded==ford_flood_active:return
	ford_flood_active=flooded
	WorldRivers.set_flood_appearance(terrain,flooded)
	if not Geography.set_ford_floods(grid,flooded):return
	game.crossingRevision=int(game.get("crossingRevision",0))+1
	for cell: Dictionary in grid:
		if cell.get("ford",false) and not cell.get("bridge",false):note_crossing(Vector2i(int(cell.c),int(cell.r)))
	ford_detour_cache.clear()
	merchant_path_cache.clear();merchant_land_regions.clear()
	for entity in game.armies+game.settlers:
		if entity.get("embarked")!=null:continue
		refresh_ford_route(entity)
	for shipment: Dictionary in game.get("shipments",[]):
		if shipment.get("mode")=="road":refresh_ford_route(shipment)
	var message: String="The spring high water closed the fords. Bridges and other roads are open." if flooded else "The high water has receded. The fords are open again."
	refresh_after_bridge(message,false)

func refresh_ford_route(entity: Dictionary,check_next:=false) -> bool:
	var path: Array=entity.get("path",[])
	if not ford_flood_active or path.is_empty():return true
	var blocked:=false
	for i in (1 if check_next else path.size()):
		var step: Dictionary=path[i]
		var c:=int(step.c);var r:=int(step.r)
		if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:continue
		var cell: Dictionary=grid[r*Grid.COLS+c]
		if not step.get("fantasyPassage",false) and cell.get("floodedFord",false) and not cell.get("bridge",false):
			blocked=true;break
	if not blocked:return true
	if int(entity.get("fordRouteRevision",-1))!=int(game.get("crossingRevision",0)) or entity.get("fordRouteTarget")!=path.back():
		entity.fordRouteRevision=int(game.get("crossingRevision",0))
		entity.fordRouteTarget=path.back().duplicate()
		var start:=Vector2i(int(entity.c),int(entity.r))
		var goal:=Vector2i(int(path.back().c),int(path.back().r))
		var route: Variant=Grid.find_path(grid,start,goal,Geography.traversable_cell)
		if route!=null and route.size()<=int(entity.get("rangeLeft",2147483647)):
			entity.path=[]
			for step: Vector2i in route:entity.path.append({"c":step.x,"r":step.y})
			entity.travelClock=0.0;entity.travelDuration=0.0
			return true
		if int(entity.team)==0 and check_next:update_status("The ford is under high water. The traveller waits for the water to fall or for a bridge to be finished.")
	return not check_next

func refresh_observed_village() -> void:
	if not detail_mode or not detail_inspection or not is_instance_valid(detail_root):return
	var id: String=detail_root.get_meta("village_id","")
	var site:=Discoveries.find_site(game,id)
	if site.is_empty():return
	detail_root.sync_buildings({"economy":{"buildings":Discoveries.village_layout(site)}},Discoveries.village_age(game,site))

func movement_route_error(tile: Vector2i) -> String:
	var cell: Dictionary=grid[tile.y*Grid.COLS+tile.x]
	return ford_description(tile) if cell.get("floodedFord",false) and not cell.get("bridge",false) else "No land route was found to there."

func ford_description(tile: Vector2i) -> String:
	var cell: Dictionary=grid[tile.y*Grid.COLS+tile.x]
	if not cell.get("ford",false):return ""
	if cell.get("bridge",false):return "Bridge · passable even at high water."
	var title: String="Ford closed · spring high water." if cell.get("floodedFord",false) else "Ford open · closes with the spring high water."
	var key: String="%s:%s" % [tile,game.get("crossingRevision",0)]
	if not ford_detour_cache.has(key):ford_detour_cache[key]=Geography.ford_detour(grid,tile)
	var saving:=int(ford_detour_cache[key])
	if saving<0:return title+" A bridge would connect the two banks."
	if saving>0:return title+" A bridge would save about %d tiles at high water." % saving
	return title

func army_can_traverse(p: Dictionary) -> bool:
	var c:=int(p.c);var r:=int(p.r)
	return c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS and Geography.traversable_cell(grid[r*Grid.COLS+c],Vector2i(c,r))

func refresh_army_options() -> void:
	if army_select==null:return
	var selected_index: int=army_select.get_item_metadata(army_select.selected) if army_select.selected>=0 and army_select.item_count>0 else -1
	army_select.clear()
	for i in game.armies.size():
		var army: Dictionary=game.armies[i]
		if int(army.team)!=0 or army.get("hiddenInBandV274",false) or not army_has_units(army):continue
		var count:=0
		for unit in game.units:
			if int(unit.team)==0 and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not ArmyExperience.is_garrisoned(unit):count+=1
		army_select.add_item("Army %d · %d units" % [int(army.get("id",0))+1,count])
		army_select.set_item_metadata(army_select.item_count-1,i)
		var tip:=preload("res://scripts/campaign_supply.gd").report(game,army)
		if army.has("commander"):tip+="\n"+tr("Commander · %s")%army.commander
		army_select.set_item_tooltip(army_select.item_count-1,tip)
		if i==selected_index:army_select.select(army_select.item_count-1)

func selected_army() -> Variant:
	if army_select==null or army_select.selected<0:return null
	var index:=int(army_select.get_item_metadata(army_select.selected))
	return game.armies[index] if index>=0 and index<game.armies.size() else null

func begin_army_order() -> void:
	if detail_mode or settler_mode:
		update_status("To choose the army's destination, open the town and the world map.")
		return
	var army: Variant=selected_army()
	if army==null:update_status("First choose your army.");return
	if army.get("embarked")!=null:update_status("First land from the ship.");return
	selected_entity="army";army_command_mode=true
	update_status("Choose the army's destination on the world map.")

func order_army(destination: Vector2i) -> void:
	var army: Variant=selected_army()
	if army==null:army_command_mode=false;return
	var count:=0
	var blocked:=0
	for group:Dictionary in game.armies:
		if int(group.team)!=0 or group.get("embarked")!=null or not army_has_units(group):continue
		if campaign_pick.ids.is_empty():
			if not is_same(group,army):continue
		elif not campaign_pick.ids.has(int(group.get("id",0))):continue
		var path:Variant=Grid.find_path(grid,Vector2i(int(group.c),int(group.r)),destination,Geography.traversable_cell)
		if path==null:blocked+=1;continue
		group.path=[]
		for cell in path:group.path.append({"c":cell.x,"r":cell.y})
		group.stance="move";group.autoExplore=false;count+=1
	army_command_mode=false
	update_status(movement_route_error(destination) if count==0 else "Move order · %d armies" % count+(" · %d without a road" % blocked if blocked else ""))

func selected_ship() -> Variant:
	for ship in game.get("ships",[]):
		if int(ship.team)==0 and int(ship.id)==selected_ship_id and float(ship.hp)>0:return ship
	return null

func select_ship_at(tile: Vector2i) -> bool:
	for ship in game.get("ships",[]):
		if int(ship.team)==0 and float(ship.hp)>0 and int(ship.c)==tile.x and int(ship.r)==tile.y:
			select_ship_by_id(int(ship.id));return true
	return false

func select_ship_by_id(id: int) -> void:
	selected_ship_id=id
	if selected_ship()==null:return
	selected_entity="ship";ship_command_mode=false;army_command_mode=false;settler_command_mode=false
	focus_selected_entity();update_status(tr("Selected %s.")%Naval.vessel_title(selected_ship().kind,Naval.fleet_era(game,int(selected_ship().team))))

func reserved_vessel()->bool:
	var ship:Variant=selected_ship()
	if ship==null or not ship.has("passageId"):return false
	ship_command_mode=false
	update_status(tr("This ship is carrying passengers.","player_hero"))
	return true

func begin_ship_order() -> void:
	if reserved_vessel():return
	if selected_ship()==null:update_status("Choose a ship.");return
	if detail_mode:toggle_detail()
	ship_command_mode=true;army_command_mode=false;settler_command_mode=false
	update_status("Choose a sea tile with fish for fishing. The boat brings the catch to its home harbour." if selected_ship().kind=="fishing_boat" else "Choose a sea tile, or neighbouring land to land on.")

func toggle_sea_survey()->void:
	if reserved_vessel():return
	var ship:Variant=selected_ship()
	if ship==null or int(ship.team)!=0:return
	ship.erase("nextWatch")
	ship.autoSurvey=not ship.get("autoSurvey",false)
	ship.path=[]
	ship.clock=0.
	ship.erase("fishingTrip")
	ship_command_mode=false
	update_status(tr("Coastal guard") if ship.autoSurvey and ship.kind in ["warship","ram_galley"] else tr("Automatic fishing") if ship.autoSurvey and ship.kind=="fishing_boat" else tr("Surveying uncharted waters") if ship.autoSurvey else tr("Automatic sailing stopped"))

func return_to_berth()->void:
	if reserved_vessel():return
	var ship:Variant=selected_ship()
	if ship==null or int(ship.team)!=0 or not ship.has("homeBerth"):return
	var tile:=Vector2i(ship.homeBerth.c,ship.homeBerth.r)
	if ship.kind=="fishing_boat":
		var error:=Naval.return_fishing_boat(game,ship,tile,grid,ensure_sea_distances())
		if not error.is_empty():update_status(error);return
	else:
		var known:Array=game.research[0].known
		var exit:Variant=Naval.harbor_exit(grid,ensure_sea_distances(),known,tile)
		if exit==null:update_status(tr("Home berth is unreachable."));return
		var course:Variant=Naval.sea_path(grid,ensure_sea_distances(),known,Vector2i(ship.c,ship.r),Vector2i(exit.c,exit.r))
		if course==null:update_status(tr("Home berth is unreachable."));return
		ship.path=course
	ship.autoSurvey=false
	ship.clock=0.
	ship_command_mode=false
	update_status(tr("Returning to home berth"))

func stop_selected_ship() -> void:
	if reserved_vessel():return
	if detail_inspection:return
	var ship: Variant=selected_ship()
	if ship==null:return
	ship.path=[];ship.clock=0.;ship.autoSurvey=false;ship.erase("fishingTrip");ship_command_mode=false;update_status(tr("The ship stops."))

func embark_ship(kind: String) -> void:
	if reserved_vessel():return
	var ship: Variant=selected_ship()
	if ship==null:return
	var error: String=""
	if kind=="settler":error=Naval.embark_settler(game,ship)
	else:
		var army: Variant=selected_army()
		error=Naval.embark_army(game,ship,int(army.get("id",0)) if army!=null else 0,grid)
	update_marker();update_army_markers();update_other_settler_markers()
	update_status(error if not error.is_empty() else "The passenger is on board.")

func order_ship(destination: Vector2i) -> void:
	if reserved_vessel():return
	var ship: Variant=selected_ship()
	if ship==null:return
	var cell: Dictionary=grid[destination.y*Grid.COLS+destination.x]
	if cell.land and ship.kind=="fishing_boat":
		var error:=Naval.return_fishing_boat(game,ship,destination,grid,ensure_sea_distances())
		if error.is_empty():ship_command_mode=false;ship.autoSurvey=false
		update_status(error if not error.is_empty() else "The fishing boat is returning to harbour.");return
	if cell.land:
		var cargo: Variant=ship.get("cargo")
		var reveal=func(team,p,radius):Campaign.reveal(game,int(team),int(p.c),int(p.r),int(radius))
		var passable=func(_team,p):return army_can_traverse(p)
		var target={"c":destination.x,"r":destination.y}
		var error: String=Naval.disembark_army(game,ship,target,grid,passable,reveal) if cargo is Dictionary and cargo.get("kind")=="army" else Naval.disembark_settler(game,ship,target,grid,passable,reveal)
		if not error.is_empty():update_status(error);return
		if cargo is Dictionary and cargo.get("kind")=="settler" and int(cargo.id)==int(settler.get("id",-1)) and (settler_mode or not city_created):player=destination
		ship_command_mode=false;refresh_fog();refresh_army_options();refresh_settler_options();update_marker();update_status("The passenger landed.");return
	var path: Variant=Naval.sea_path(grid,ensure_sea_distances(),game.research[int(ship.team)].known,Vector2i(int(ship.c),int(ship.r)),destination)
	if path==null:update_status("This sea route cannot be crossed yet. Early ships must keep close to the coast.");return
	ship.path=path;ship.clock=0.;ship.autoSurvey=false;ship.erase("fishingTrip");ship_command_mode=false
	if ship.kind=="fishing_boat" and cell.get("deposits",{}).get("fish",false):
		ship.fishingTrip={"c":destination.x,"r":destination.y,"returning":false,"work":0.0}
		update_status("The fishing trip has started. The boat brings the catch to town and sails back.")
	else:
		ship.erase("fishingTrip");update_status("The ship received a move order.")

func selected_merchant() -> Variant:
	for cargo in game.get("shipments",[]):
		if int(cargo.team)==0 and int(cargo.id)==selected_merchant_id:return cargo
	return null

func select_merchant_at(tile: Vector2i) -> bool:
	for cargo in game.get("shipments",[]):
		if int(cargo.team)==0 and int(cargo.c)==tile.x and int(cargo.r)==tile.y:
			selected_merchant_id=int(cargo.id);selected_entity="merchant";army_command_mode=false;settler_command_mode=false
			var goods:=PackedStringArray()
			for key in cargo.goods:goods.append("%s %.1f" % [Economy.DATA.data.resource_names.get(key,key),float(cargo.goods[key])])
			var description:=str(cargo.get("status","On the way"))
			if cargo.get("merchantV87",false):
				var rest:=float(cargo.get("restLeft",0))
				if rest>0:description+=" · continues in %.1f game minutes" % (rest/60.)
				else:
					var limit:=WorldMerchants.SEA_SHIFT if cargo.get("mode","road")=="sea" else WorldMerchants.ROAD_SHIFT
					description+=" · strength %d tiles" % maxi(0,limit-int(cargo.get("shiftSteps",0)))
			update_status(description+" · "+", ".join(goods));return true
	return false

func select_landmark_at(tile: Vector2i) -> bool:
	if not reveal_all and not game.explored[0].has(str(tile.x)+":"+str(tile.y)):return false
	for landmark in game.get("landmarks",[]):
		if int(landmark.c)!=tile.x or int(landmark.r)!=tile.y:continue
		if landmark.get("destroyedV276",false):continue
		if landmark.kind=="village" and Discoveries.village_type(landmark)=="traders":
			game_hud.dock_menu.open_village(str(landmark.id))
		elif landmark.kind=="village":
			var hoard:=roundi(float(landmark.get("booty",{}).get("gold",0)))
			update_status(tr("Bandit camp · about %d men · %d gold hoarded. Send an army here to destroy it.")%[preload("res://scripts/raid_kinds.gd").garrison(game,landmark)*Raids.MEN_PER_POINT,hoard]+("" if not city_created or merchant_land_path(game.cities[active_city_index],landmark,0)!=null else " "+tr("It lies across the water, so the army needs a ship.")),false)
		else:game_hud.dock_menu.open_ruins(str(landmark.id))
		return true
	return false
func select_army_at(tile: Vector2i) -> bool:
	refresh_army_options()
	for i in army_select.item_count:
		var index:=int(army_select.get_item_metadata(i))
		var army: Dictionary=game.armies[index]
		if int(army.c)==tile.x and int(army.r)==tile.y:
			select_army_for_ui(i)
			return true
	return false
func select_army_for_ui(index: int) -> void:
	if index<0 or index>=army_select.item_count:return
	army_select.select(index)
	campaign_pick.ids.clear();campaign_pick.ids[int(selected_army().get("id",0))]=true
	if detail_mode:toggle_detail()
	if settler_mode:switch_city(city_select.selected)
	selected_entity="army";army_command_mode=false
	focus_selected_entity()
	update_status("Army selected.")

func focus_selected_entity() -> void:
	if selected_entity=="player_hero" and PlayerMap.ready(game.get("playerHero",{})):
		var p:Dictionary=game.playerHero
		var cell:=PlayerMap.Journey.tile_of(p.location)
		if detail_mode and cell!=(selected if detail_inspection else player):
			toggle_detail()
			selected_entity="player_hero"
		if detail_mode:camera_target=Vector3(p.location.get("x",0.),0.,p.location.get("z",0.))
		else:
			camera_target=hero_markers.player.position if is_instance_valid(hero_markers.get("player")) else cell_position(cell)+Vector3(1.,0.,1.)
			world_camera_target=camera_target
			selected=cell
		update_camera()
		return
	if detail_mode:
		if selected_entity=="detail_unit" and detail_root!=null:
			var travellers:Variant=detail_root.get_node_or_null("DetailTravellers")
			var entry:Variant=travellers.entries.get("unit:%d" % detail_unit_source) if travellers!=null else null
			if entry!=null:camera_target=Vector3(entry.root.position.x,0,entry.root.position.z)
		elif detail_inspection and detail_district.is_empty():camera_target=Vector3.ZERO
		elif city_created and not settler_mode:
			var buildings: Array=current_build_context().economy.buildings
			var target: Dictionary=buildings[selected_building_index] if selected_entity=="building" and selected_building_index>=0 and selected_building_index<buildings.size() else buildings[0]
			camera_target=Vector3(target.x,0,target.z)
		else:camera_target=Vector3(float(settler.get("x",0)),0,float(settler.get("z",0)))
		update_camera();return
	var position:=player
	if selected_entity=="army":
		var army: Variant=selected_army()
		if army!=null:position=Vector2i(int(army.c),int(army.r))
	elif selected_entity=="ship":
		var ship: Variant=selected_ship()
		if ship!=null:position=Vector2i(int(ship.c),int(ship.r))
	elif selected_entity=="merchant":
		var cargo: Variant=selected_merchant()
		if cargo!=null:position=Vector2i(int(cargo.c),int(cargo.r))
	camera_target=cell_position(position)+Vector3(CELL_SIZE/2.0,0,CELL_SIZE/2.0);world_camera_target=camera_target
	update_camera()

func begin_settler_order() -> void:
	if detail_inspection or (city_created and not settler_mode):return
	selected_entity="settler";settler_command_mode=true;army_command_mode=false
	update_status("Choose the settler's destination.")

func stop_selected_settler() -> void:
	if detail_inspection or (city_created and not settler_mode):return
	settler.path=[];settler.localTarget=null;settler.travelClock=0.0;settler.travelDuration=0.0;settler_command_mode=false
	update_status("The settler stops.")
func stop_selected_army() -> void:
	if detail_inspection:return
	var army: Variant=selected_army()
	if army==null:return
	army.path=[];army.autoExplore=false;army_command_mode=false
	update_status("The army stops.")

func update_other_settler_markers() -> void:
	if other_settler_root==null:return
	other_settler_root.visible=not detail_mode
	if detail_mode:return
	var active: Dictionary={}
	for person in game.get("settlers",[]):
		if person.get("embarked")!=null:continue
		if int(person.team)!=0 and not Campaign.visible_now(game,0,person):continue
		if int(person.team)==0 and (not city_created or settler_mode) and int(person.id)==int(settler.get("id",-1)):continue
		var id:=str(int(person.id));active[id]=true
		if not other_settler_markers.has(id):
			var icon:=MeshInstance3D.new()
			WorldMarkerModels.add_people(icon,"settler",int(person.team))
			other_settler_root.add_child(icon);other_settler_markers[id]=icon
		var position:=cell_position(Vector2i(int(person.c),int(person.r)))
		if not person.get("path",[]).is_empty() and float(person.get("travelDuration",0))>0:
			var next: Dictionary=person.path[0]
			position=position.lerp(cell_position(Vector2i(int(next.c),int(next.r))),clampf(float(person.get("travelClock",0))/float(person.travelDuration),0,1))
		var icon: MeshInstance3D=other_settler_markers[id]
		icon.position=position+Vector3(1,world_marker_height(position+Vector3(1,0,1)),1)
		WorldMarkerModels.animate(icon,elapsed,not person.get("path",[]).is_empty())
	for id in other_settler_markers.keys():
		if not active.has(id):other_settler_markers[id].queue_free();other_settler_markers.erase(id)

func update_city_markers() -> void:
	if city_marker_root==null:return
	city_marker_root.visible=not game.get("cities",[]).is_empty() and not detail_mode
	if not city_marker_root.visible:return
	var active: Dictionary={};var towns_changed: Array=[]
	for city in game.cities:
		var key:=str(int(city.id));var tile:=str(int(city.c))+":"+str(int(city.r))
		if int(city.team)!=0 and not Campaign.visible_now(game,0,city):continue
		active[key]=true
		var upgrade:=DetailView.Period.campaign_age(game,int(city.team))
		if not city_markers.has(key):
			towns_changed.append(Vector2i(int(city.c),int(city.r)))
			var icon:=MeshInstance3D.new()
			WorldMarkerModels.add_city(icon,str(city.name),int(city.team),upgrade)
			icon.set_meta("age",upgrade);icon.set_meta("team",int(city.team))
			city_marker_root.add_child(icon);city_markers[key]=icon
		var icon: MeshInstance3D=city_markers[key]
		if int(icon.get_meta("age",-1))!=upgrade or int(icon.get_meta("team",-1))!=int(city.team):
			towns_changed.append(Vector2i(int(city.c),int(city.r)))
			for child in icon.get_children():icon.remove_child(child);child.queue_free()
			WorldMarkerModels.add_city(icon,str(city.name),int(city.team),upgrade)
			icon.set_meta("age",upgrade);icon.set_meta("team",int(city.team));icon.set_meta("town_stamp","")
		var city_label:=icon.get_node_or_null("CityName") as Label3D
		if city_label!=null:city_label.text=str(city.name)+" · "+str(floori(float(city.economy.realms[city.team].pop)))
		var city_model:=icon.get_node_or_null("CityModel") as MeshInstance3D
		var city_pos:=cell_position(Vector2i(int(city.c),int(city.r)))+Vector3(1,0,1)
		icon.set_meta("tile",Vector2i(int(city.c),int(city.r)))
		icon.position=city_pos+Vector3(0,world_marker_height(city_pos),0)
		if city_model!=null:
			city_model.visible=upgrade>0 and city.economy.buildings.is_empty()
			city_model.scale=Vector3.ONE*(0.04*(1.0+minf(1.2,float(city.economy.realms[city.team].pop)/40.0)))
		var town_stamp:=tile+":"+str(upgrade)+":"+WorldCityLayout.stamp(city.economy.buildings,upgrade)
		if str(icon.get_meta("town_stamp",""))!=town_stamp:
			towns_changed.append(Vector2i(int(city.c),int(city.r)))
			var old:=icon.get_node_or_null("TownBuildings")
			if old!=null:icon.remove_child(old);old.queue_free()
			var town:=WorldCityLayout.build(city.economy.buildings,city_pos,world_marker_height,Vector2i(int(city.c),int(city.r)),upgrade)
			icon.add_child(town);icon.set_meta("town_stamp",town_stamp)
			world_towns.remember(key,icon,town,city.economy.buildings,city,upgrade,"city",Vector2i(int(city.c),int(city.r)))
	# A scout may see the village without seeing its parent city, or vice versa.
	for city in game.cities:
		for district in city.get("districts",{}).values():
			if int(city.team)!=0 and not Campaign.visible_now(game,0,district):continue
			var first: Variant=null
			for building in district.economy.buildings:
				if not building.get("virtual",false) and float(building.get("hp",0))>0.:first=building;break
			if first==null:continue
			var at:=Vector2i(int(district.c),int(district.r));var key:="region:%d:%d:%d" % [int(city.id),at.x,at.y]
			active[key]=true
			var age:=maxi(DetailView.Period.campaign_age(game,int(city.team)),int(CityRules.DATA.data.age.get(first.type,0)))
			var stamp:=str(at)+"/"+str(city.team)+"/"+str(age)+"/"+WorldCityLayout.stamp(district.economy.buildings,age)
			if not city_markers.has(key):
				var icon:=MeshInstance3D.new();city_marker_root.add_child(icon);city_markers[key]=icon
			var icon:MeshInstance3D=city_markers[key]
			var position:=cell_position(at)+Vector3(1,0,1)
			if str(icon.get_meta("district_stamp",""))!=stamp:
				towns_changed.append(at)
				for child in icon.get_children():icon.remove_child(child);child.queue_free()
				# Workings and hamlets are drawn at the scale of the town beside them.
				icon.position=position+Vector3(0,world_marker_height(position),0)
				var hamlet:=WorldCityLayout.build(district.economy.buildings,position,world_marker_height,at,age)
				icon.add_child(hamlet)
				world_towns.remember(key,icon,hamlet,district.economy.buildings,district,age,"district",at)
				icon.set_meta("district_stamp",stamp)
			icon.position=position+Vector3(0,world_marker_height(position),0);icon.set_meta("tile",at)
	for key in city_markers.keys():
		if not active.has(key):
			towns_changed.append(city_markers[key].get_meta("tile",Vector2i(-100,-100)))
			world_towns.forget(key)
			city_markers[key].queue_free();city_markers.erase(key)
	if not towns_changed.is_empty() and world_vegetation!=null:world_vegetation.invalidate_towns(towns_changed)

func update_landmark_markers() -> void:
	if landmark_root==null:return
	landmark_root.visible=not detail_mode
	if detail_mode:return
	var parts: Array[String]=[]
	for landmark in game.get("landmarks",[]):
		parts.append("%s:%s:%s:%s" % [landmark.id,landmark.get("claimedBy"),[landmark.get("villageEconomy",{}).get("stage",0),landmark.get("villageEconomy",{}).get("profile",""),landmark.c,landmark.r],landmark.get("destroyedV276",false)])
	for city in game.get("cities",[]):parts.append("city:%s:%s:%s:%s" % [city.id,city.team,city.c,city.r])
	var stamp: String=str(game.seed)+":"+str(game.get("visionRevision",0))+":"+str(reveal_all)+":"+str(game.ages)+":"+"|".join(parts)
	if stamp==landmark_stamp:return
	landmark_stamp=stamp
	var active: Dictionary={};var towns_changed: Array=[]
	for landmark in game.get("landmarks",[]):
		var tile:=str(int(landmark.c))+":"+str(int(landmark.r))
		if not reveal_all and not game.explored[0].has(tile):continue
		if landmark.get("destroyedV276",false):
			var cell:Dictionary=grid[int(landmark.r)*Grid.COLS+int(landmark.c)]
			if cell.has("ecotype") and cell.get("relic")!="ruin":
				cell.relic="ruin";towns_changed.append(Vector2i(landmark.c,landmark.r))
			continue
		var key: String=str(landmark.id);active[key]=true
		var age:=Discoveries.village_age(game,landmark) if landmark.kind=="village" else -1
		var stage:=int(landmark.get("villageEconomy",{}).get("stage",0))
		if not landmark_markers.has(key):
			if age>=0:towns_changed.append(Vector2i(int(landmark.c),int(landmark.r)))
			var icon:=Node3D.new()
			WorldMarkerModels.add_landmark(icon,landmark,false);icon.set_meta("age",age);icon.set_meta("village_stage",stage)
			landmark_root.add_child(icon);landmark_markers[key]=icon
		var icon: Node3D=landmark_markers[key]
		icon.set_meta("tile",Vector2i(int(landmark.c),int(landmark.r)))
		var position:=cell_position(Vector2i(int(landmark.c),int(landmark.r)))+Vector3(1,0,1)
		var profile_key:=str(landmark.get("villageEconomy",{}).get("profile",""))+":"+tile
		if int(icon.get_meta("age",-2))!=age or int(icon.get_meta("village_stage",-1))!=stage or icon.get_meta("profile_key",profile_key)!=profile_key:
			towns_changed.append(Vector2i(int(landmark.c),int(landmark.r)))
			for child in icon.get_children():icon.remove_child(child);child.queue_free()
			WorldMarkerModels.add_landmark(icon,landmark,false);icon.set_meta("age",age);icon.set_meta("village_stage",stage)
		icon.set_meta("profile_key",profile_key)
		if age>=0 and icon.get_node_or_null("TownBuildings")==null:
			var homes:Array=Discoveries.village_layout(landmark);var at:=Vector2i(int(landmark.c),int(landmark.r))
			var village:=WorldCityLayout.build(homes,position,world_marker_height,at,age)
			icon.position=position+Vector3(0,world_marker_height(position),0)
			icon.add_child(village)
			world_towns.remember("landmark:"+key,icon,village,homes,{},age,"village",at)
		var label: Label3D=icon.get_node_or_null("LandmarkName")
		if label!=null and Discoveries.village_type(landmark)=="traders":
			var profile: String=landmark.get("villageEconomy",{}).get("profile","")
			label.text=str(Discoveries.VILLAGE_PROFILES.get(profile,{}).get("name","Merchant village"))
		elif label!=null and landmark.get("ruinResolution")=="preserved":label.text="Preserved ruins"
		icon.position=position+Vector3(0,world_marker_height(position),0)
		icon.scale=Vector3.ONE*(0.76 if age<0 and landmark.get("ruinResolution")!="preserved" and landmark.get("claimedBy")!=null else 1.0)
	for key in landmark_markers.keys():
		if not active.has(key):
			towns_changed.append(landmark_markers[key].get_meta("tile",Vector2i(-100,-100)))
			world_towns.forget("landmark:"+key)
			landmark_markers[key].queue_free();landmark_markers.erase(key)
	if not towns_changed.is_empty() and world_vegetation!=null:world_vegetation.invalidate_towns(towns_changed)
	update_landmark_glow()

func update_landmark_glow() -> void:
	var hour:=daylight_hour()
	var elevation:=sin((hour-6.0)*PI/12.0)
	var daylight:=LightLook.daylight(elevation)
	var torch:=clampf((0.4-daylight)/0.36,0,1)
	for key in landmark_markers:
		var icon: Node3D=landmark_markers[key]
		var glow:=icon.get_node_or_null("VillageGlow") as Sprite3D
		if glow==null:continue
		glow.visible=torch>0.02
		var tile: Vector2i=icon.get_meta("tile",Vector2i.ZERO)
		glow.modulate=Color(1.0,0.70,0.36,minf(0.9,torch*0.85*(0.9+0.1*sin(elapsed*3.1+tile.x))))
func culture_buyer(id:String)->Dictionary:
	for village:Dictionary in game.get("landmarks",[]):
		if str(village.id)==id and not village.get("destroyedV276",false) and Discoveries.village_type(village)=="traders":
			return village
	return {}

func culture_fair_buyer(city:Dictionary)->Dictionary:
	var team:=int(city.team)
	var explored:Dictionary=game.explored[team]
	var choices:Array=[]
	for village:Dictionary in game.get("landmarks",[]):
		if Discoveries.village_type(village)!="traders" or village.get("destroyedV276",false):continue
		if not explored.has("%d:%d"%[int(village.c),int(village.r)]):continue
		if float(village.get("villageEconomy",{}).get("stock",{}).get("gold",0.))<Culture.ORDER_PRICE:continue
		var distance:=absi(int(city.c)-int(village.c))+absi(int(city.r)-int(village.r))
		if distance<=16:choices.append({"village":village,"distance":distance})
	choices.sort_custom(func(a,b):return int(a.distance)<int(b.distance))
	for row:Dictionary in choices:
		var path:Variant=merchant_land_path(row.village,city,team)
		if path is Array and path.size()<=25:return row.village
	return {}

func merchant_land_path(from: Dictionary,to: Dictionary,team: int) -> Variant:
	var start := Vector2i(int(from.c),int(from.r))
	var goal := Vector2i(int(to.c),int(to.r))
	var bounds := Rect2i(0,0,Grid.COLS,Grid.ROWS)
	if not bounds.has_point(start) or not bounds.has_point(goal) or grid.size()!=Grid.COLS*Grid.ROWS:return null
	var revision := Vector2i(int(game.get("crossingRevision",0)),int(game.get("terrainRevision",0)))
	if revision!=merchant_route_revision or merchant_land_regions.size()!=grid.size():
		merchant_land_regions=Geography.components(grid).flags
		merchant_route_revision=revision
		merchant_path_cache.clear()
	var source_region:=merchant_land_regions[start.y*Grid.COLS+start.x]
	var goal_region:=merchant_land_regions[goal.y*Grid.COLS+goal.x]
	# A unit can leave an occupied start cell after the ground beneath it changes.
	if goal_region<0 or (source_region>=0 and source_region!=goal_region):return null
	var key: String="%d:%d:%d:%d:%d" % [team,start.x,start.y,goal.x,goal.y]
	if merchant_path_cache.has(key):return merchant_path_cache[key].path.duplicate(true) if merchant_path_cache[key].found else null
	var cells: Variant=Grid.find_path(grid,start,goal,Geography.traversable_cell)
	if cells==null:merchant_path_cache[key]={"found":false};return null
	var path: Array=[]
	for cell in cells:path.append({"c":cell.x,"r":cell.y})
	merchant_path_cache[key]={"found":true,"path":path}
	return path.duplicate(true)

# A caravan can leave home territory. Local workers can instantiate and
# enter only their town's districts, even if a shorter world path exists.
func district_land_path(origin:Dictionary,goal:Dictionary,team:int,parent:Dictionary)->Variant:
	var path:Variant=merchant_land_path(origin,goal,team)
	if path==null or path.is_empty():return path
	var territory:Dictionary=territory_allocation.get("territory",{})
	var can_enter:=func(tile:Vector2i)->bool:
		if DistrictContexts.existing(parent,tile)!=null:return true
		return int(territory.get(DistrictContexts.key(tile),{}).get("id",-1))==int(parent.id)
	if path.all(func(step):return can_enter.call(Vector2i(step.c,step.r))):return path
	# Search only within the local territory. Neither surveying the route nor
	# changing it creates districts or grants access to other towns.
	var cells:Variant=Grid.find_path(grid,Vector2i(origin.c,origin.r),Vector2i(goal.c,goal.r),func(cell,tile):return can_enter.call(tile) and Geography.traversable_cell(cell,tile))
	if cells==null:return null
	var detour:=[]
	for cell in cells:detour.append({"c":cell.x,"r":cell.y})
	return detour

# Only suspend building deliveries when an ordinary land route returns as
# the water recedes. A permanent island needs a separate transport service.
func construction_flood_wait(start_ctx:Dictionary,goal_ctx:Dictionary)->bool:
	if not ford_flood_active:return false
	var start:=Vector2i(int(start_ctx.c),int(start_ctx.r))
	var goal:=Vector2i(int(goal_ctx.c),int(goal_ctx.r))
	if start==goal or not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(start) or not Rect2i(0,0,Grid.COLS,Grid.ROWS).has_point(goal):return false
	if grid.size()!=Grid.COLS*Grid.ROWS:return false
	var revision:=Vector2i(int(game.get("crossingRevision",0)),int(game.get("terrainRevision",0)))
	if revision!=merchant_route_revision or merchant_land_regions.size()!=grid.size():
		merchant_land_path(start_ctx,goal_ctx,int(start_ctx.get("team",0)))
	var a:=start.y*Grid.COLS+start.x;var b:=goal.y*Grid.COLS+goal.x
	if merchant_land_regions[a]>=0 and merchant_land_regions[a]==merchant_land_regions[b]:return false
	if not merchant_path_cache.has("lowWaterRegions"):
		var dry:Array=grid.duplicate()
		for i in dry.size():
			if dry[i].get("floodedFord",false):
				dry[i]=dry[i].duplicate()
				dry[i].floodedFord=false
		merchant_path_cache.lowWaterRegions=Geography.components(dry).flags
	var low_water:PackedInt32Array=merchant_path_cache.lowWaterRegions
	return low_water[a]>=0 and low_water[a]==low_water[b]

func update_ship_markers() -> void:
	if ship_root==null:return
	ship_root.visible=not detail_mode
	if detail_mode:return
	var active: Dictionary={}
	var fleet_ages:Dictionary={}
	for ship in game.get("ships",[]):
		if float(ship.hp)<=0 or (int(ship.team)!=0 and not Campaign.visible_now(game,0,ship)):continue
		var key:=str(int(ship.id));active[key]=true
		var team:=int(ship.team)
		if not fleet_ages.has(team):fleet_ages[team]=Naval.fleet_era(game,team)
		var upgrade:=int(fleet_ages[team])
		if not ship_markers.has(key):
			var icon:=Node3D.new();WorldMarkerModels.add_ship(icon,ship.kind,int(ship.team),upgrade);icon.set_meta("upgrade",upgrade);icon.set_meta("kind",ship.kind);icon.set_meta("team",int(ship.team));ship_root.add_child(icon);ship_markers[key]=icon
		var icon: Node3D=ship_markers[key]
		if int(icon.get_meta("upgrade",0))!=upgrade or str(icon.get_meta("kind",""))!=str(ship.kind) or int(icon.get_meta("team",-1))!=int(ship.team):
			for child in icon.get_children():icon.remove_child(child);child.queue_free()
			WorldMarkerModels.add_ship(icon,ship.kind,int(ship.team),upgrade);icon.set_meta("upgrade",upgrade);icon.set_meta("kind",ship.kind);icon.set_meta("team",int(ship.team))
		var p:=cell_position(Vector2i(int(ship.c),int(ship.r)))+Vector3(1,0.1,1)
		if not ship.path.is_empty():
			var next: Dictionary=ship.path[0]
			var target:=cell_position(Vector2i(int(next.c),int(next.r)))+Vector3(1,0.1,1)
			var direction:=target-p
			if direction.length_squared()>0.001:icon.rotation.y=atan2(direction.x,direction.z)
			p=p.lerp(target,clampf(float(ship.get("clock",0))/Naval.step_duration(ship,grid),0.0,1.0))
		else:icon.rotation.y=float(ship.get("heading",0.))
		WorldMarkerModels.animate_ship(icon,ship,elapsed)
		p.y+=sin(elapsed*1.6+float(ship.id))*0.018
		icon.position=p
	for key in ship_markers.keys():
		if not active.has(key):ship_markers[key].queue_free();ship_markers.erase(key)

func merchant_visible(cargo:Dictionary)->bool:
	return int(cargo.team)==0 or Campaign.visible_now(game,0,cargo)

func follow_merchant(cargo:Dictionary)->void:
	# A route card can outlive the shipment between UI refreshes.
	if battle_view!=null or merchant_root==null:return
	if not game.get("shipments",[]).any(func(item):return is_same(item,cargo)) or not merchant_visible(cargo):return
	if game_hud!=null:game_hud.dock_menu.close_menu()
	if detail_mode:toggle_detail()
	if detail_mode:return
	if int(cargo.team)==0:
		selected_merchant_id=int(cargo.id)
		selected_entity="merchant"
		army_command_mode=false
		settler_command_mode=false
	zoom=minf(zoom,14.)
	world_zoom=zoom
	followed_merchant=cargo
	merchant_focus=camera_target
	update_merchant_markers()
	if camera!=null:update_camera()
	if status!=null:update_status(tr("Following shipment · pan to stop"),false)

func show_merchant_focus(at:Vector3)->void:
	if not is_instance_valid(merchant_ring):
		merchant_ring=MeshInstance3D.new()
		var circle:=TorusMesh.new()
		circle.inner_radius=.74
		circle.outer_radius=.80
		circle.rings=32
		circle.ring_segments=6
		merchant_ring.mesh=circle
		var material:=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color("ffcf66")
		merchant_ring.material_override=material
		merchant_ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		merchant_root.add_child(merchant_ring)
	merchant_ring.visible=true
	merchant_ring.position=at+Vector3.UP*.075
	merchant_ring.scale=Vector3.ONE*(1.+.055*sin(elapsed*3.))

func stop_following_merchant()->void:
	followed_merchant={}
	if is_instance_valid(merchant_ring):merchant_ring.visible=false
	if status!=null and status.get_meta("message","")==tr("Following shipment · pan to stop"):
		update_status(tr("Shipment tracking stopped"),false)

func update_merchant_markers() -> void:
	if merchant_root==null:return
	merchant_root.visible=not detail_mode
	# A manual pan, another focus action or a mode change releases the camera.
	if not followed_merchant.is_empty() and (detail_mode or battle_view!=null or not camera_target.is_equal_approx(merchant_focus)):
		stop_following_merchant()
	if detail_mode:return
	var following:=false
	var active: Dictionary={}
	for cargo in game.get("shipments",[])+game.get("villageWagons",[])+game.get("supplyWagons",[])+game.get("migrants",[]):
		if not merchant_visible(cargo):continue
		var key:=("supply:" if cargo.has("army") else "migrant:" if cargo.has("person") else "")+str(int(cargo.id));active[key]=true
		if not merchant_markers.has(key):
			var icon:=Node3D.new();icon.set_meta("mode","");icon.set_meta("team",-1);merchant_root.add_child(icon);merchant_markers[key]=icon
		var icon: Node3D=merchant_markers[key]
		var mode: String=cargo.get("mode","road")
		var trader:bool=not cargo.has("army") and not cargo.has("person") and mode in ["sea","road"]
		var age:=DetailView.Period.campaign_age(game,int(cargo.team))
		if str(icon.get_meta("mode",""))!=mode or int(icon.get_meta("team",-1))!=int(cargo.team) or int(icon.get_meta("age",-1))!=age:
			for child in icon.get_children():icon.remove_child(child);child.queue_free()
			if cargo.has("person"):WorldMarkerModels.add_people(icon,"caravan",int(cargo.team))
			elif trader:icon.add_child(MerchantModels.make(mode=="sea",age,int(cargo.team),true))
			elif mode=="sea":WorldMarkerModels.add_ship(icon,"transport",int(cargo.team),age)
			elif mode in ["rail","air"]:WorldMarkerModels.add_freight(icon,mode,int(cargo.team),age)
			elif not PeriodFreight.road_vehicle(icon,age,int(cargo.team),0.42,int(cargo.id)%8):
				WorldMarkerModels.add_people(icon,"caravan",int(cargo.team))
			icon.set_meta("mode",mode);icon.set_meta("team",int(cargo.team));icon.set_meta("age",age)
		var position:=cell_position(Vector2i(int(cargo.c),int(cargo.r)))
		if mode=="air" and cargo.get("flightPosition") is Dictionary:
			position=Vector3((float(cargo.flightPosition.c)-Grid.COLS/2.0)*CELL_SIZE,0,(float(cargo.flightPosition.r)-Grid.ROWS/2.0)*CELL_SIZE)
			icon.rotation.y=float(cargo.get("flightHeading",0))
		elif mode=="rail" and cargo.path.is_empty():
			icon.rotation.y=float(cargo.get("railHeading",icon.rotation.y))
		var moving:bool=not cargo.path.is_empty() and float(cargo.get("travelDuration",0))>0
		if trader and (cargo.get("blocked",false) or float(cargo.get("restLeft",0))>0):moving=false
		if moving:
			var next: Dictionary=cargo.path[0]
			var destination:=cell_position(Vector2i(int(next.c),int(next.r)))
			if (trader or age>0) and mode!="air":
				var direction:=destination-position
				if direction.length_squared()>0.01:icon.rotation.y=atan2(direction.x,direction.z)
			position=position.lerp(destination,clampf(float(cargo.get("travelClock",0))/float(cargo.travelDuration),0,1))
		position+=Vector3(1,0,1)
		if trader and mode=="sea":
			var reach:=MerchantModels.channel(self,cargo)
			if not reach.is_empty():
				position.x=(reach.point.x-Grid.WORLD_CENTER_X)*.04
				position.z=(reach.point.y-Grid.WORLD_CENTER_Z)*.04
				icon.rotation.y=atan2(reach.direction.x,reach.direction.y)
		position.y=world_marker_height(position)
		if mode=="air":position.y=maxf(WorldTerrain.OCEAN_Y,position.y)+2.6*PeriodFreight.Vehicles.lift(cargo)
		if trader:
			var model:Node3D=icon.get_child(0)
			if mode=="sea":position.y=maxf(WorldTerrain.OCEAN_Y+.012,position.y)
			var distance:=position.distance_to(icon.position) if moving and model.has_meta("placed") else 0.
			model.set_meta("placed",true)
			MerchantModels.update(model,cargo.get("goods",{}),elapsed,distance/model.scale.x,mode=="sea",moving,cargo)
		elif mode in ["rail","air"]:PeriodFreight.update_freight(icon,mode,cargo,float(CELL_SIZE))
		elif mode!="sea":WorldMarkerModels.animate(icon,elapsed,not cargo.path.is_empty())
		icon.position=position
		icon.set_meta("travelling",moving)
		icon.set_meta("refugees",bool(cargo.get("refugee",false)))
		if is_same(cargo,followed_merchant):
			following=true
			show_merchant_focus(position)
			merchant_focus=Vector3(position.x,0.,position.z)
			if not camera_target.is_equal_approx(merchant_focus):
				camera_target=merchant_focus
				world_camera_target=camera_target
				update_camera()
	if not following and not followed_merchant.is_empty():stop_following_merchant()
	for key in merchant_markers.keys():
		if not active.has(key):merchant_markers[key].queue_free();merchant_markers.erase(key)

func update_raid_markers() -> void:
	update_hero_commission_views()
	if raid_root==null:return
	raid_root.visible=not detail_mode
	if detail_mode:return
	var active: Dictionary={}
	for raid in game.get("raidsV276",[]):
		var p:=Raids.position(game,raid)
		if p.is_empty():continue
		var tile:=str(floori(float(p.c)+0.5))+":"+str(floori(float(p.r)+0.5))
		if not reveal_all and not game.explored[0].has(tile):continue
		var key:=str(raid.id);active[key]=true
		if not raid_markers.has(key):
			var icon:=Node3D.new();WorldMarkerModels.add_people(icon,"army",1);raid_root.add_child(icon);raid_markers[key]=icon
		var world_pos:=Vector3((float(p.c)-Grid.COLS/2.0)*CELL_SIZE+1,0,(float(p.r)-Grid.ROWS/2.0)*CELL_SIZE+1)
		world_pos.y=world_marker_height(world_pos)
		var icon: Node3D=raid_markers[key];icon.position=world_pos;icon.rotation.y=float(p.heading)
		WorldMarkerModels.animate(icon,elapsed,true)
	for key in raid_markers.keys():
		if not active.has(key):raid_markers[key].queue_free();raid_markers.erase(key)

	update_hero_markers()

func open_hero_ledger() -> void:
	if not city_created or active_city_index<0 or active_city_index>=game.cities.size():return
	if is_instance_valid(hero_ledger):hero_ledger.grab_focus();return
	hero_ledger=HeroLedger.new()
	add_child(hero_ledger)
	hero_ledger.open(self,game.cities[active_city_index])

func open_hero_commissions(city_id: int = -1, board_town: String = "") -> void:
	if not city_created:return
	if city_id<0 and active_city_index>=0 and active_city_index<game.cities.size():
		city_id=int(game.cities[active_city_index].id)
	if is_instance_valid(hero_ledger):hero_ledger.hide()
	hero_commission_city=city_id
	if is_instance_valid(hero_commissions):
		hero_commissions.queue_free()
	hero_commissions=HeroQuestWindow.new()
	if not board_town.is_empty():hero_commissions.board_town=board_town
	add_child(hero_commissions)
	hero_commissions.jump_to.connect(focus_hero_commission)
	hero_commissions.aid_requested.connect(give_hero_commission_aid)
	hero_commissions.dismissed.connect(func():if is_instance_valid(hero_ledger):hero_ledger.show())
	hero_commissions.open(HeroQuests.public_rows(game),city_id)

func give_hero_commission_aid(quest_id: int) -> void:
	var q:=HeroQuests.quest(game,quest_id)
	if q.is_empty():return
	update_status(HeroQuests.help(game,quest_id,int(q.city)),false)
	if is_instance_valid(hero_commissions):hero_commissions.refresh(HeroQuests.public_rows(game))

func focus_hero_commission(c: int,r: int) -> void:
	if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS or battle_view!=null:return
	var key:="%d:%d"%[c,r]
	if not reveal_all and not game.explored[0].has(key):
		update_status("This place has not been discovered on your map yet.",false);return
	if detail_mode:toggle_detail()
	selected=Vector2i(c,r)
	camera_target=cell_position(selected)+Vector3(1.,0.,1.)
	zoom=clampf(zoom,10.,22.)
	update_camera()
	if is_instance_valid(hero_commissions):hero_commissions.hide()
	open_selected_tile()

func update_hero_commission_views() -> void:
	if is_instance_valid(hero_commissions) and hero_commissions.visible and elapsed>=next_quest_refresh:
		next_quest_refresh=elapsed+1.6
		hero_commissions.refresh(HeroQuests.public_rows(game))
	if detail_mode and battle_view==null and is_instance_valid(detail_root):
		HeroQuestView.track_detail(detail_root,game,selected if detail_inspection else player,float(game.get("time",0.0)),elapsed,detail_rendered_height)

func update_hero_markers() -> void:
	var visible_heroes: Dictionary={}
	PlayerMap.show(self,visible_heroes)
	for hero: Dictionary in Heroes.heroes(game):
		if JourneyUI.aboard(game,hero):continue
		var tile := Vector2i(int(hero.c),int(hero.r))
		var route:=JourneyUI.steps(hero)
		var moving:bool=not route.is_empty()
		var p := cell_position(tile)
		var heading := 0.0
		if moving:
			var step:Dictionary=route[0]
			var next := cell_position(Vector2i(int(step.c),int(step.r)))
			var direction := next-p
			heading = atan2(direction.x,direction.z)
			p = p.lerp(next,clampf(float(hero.get("passage",hero).progress)/maxf(0.01,Heroes.segment_seconds(hero,step)),0,1))
		var fog_key := "%d:%d" % [roundi(p.x/CELL_SIZE+Grid.COLS/2.0),roundi(p.z/CELL_SIZE+Grid.ROWS/2.0)]
		if not reveal_all and not game.explored[0].has(fog_key):continue
		var key := str(hero.id)
		visible_heroes[key]=true
		var art_stamp:=str([hero.get("rpg",{}).get("look",""),hero.get("age",-1),hero.get("style",""),hero.get("authoredKit",{}),hero.get("carapaceArmourV1",{}),hero.get("fineGearV1",{}),hero.get("armsV1",{}),hero.get("classV1",""),hero.get("armourWeightV1","")])
		if is_instance_valid(hero_markers.get(key)) and hero_markers[key].get_meta("hero_art_stamp","")!=art_stamp:
			hero_markers[key].queue_free()
			hero_markers.erase(key)
		if not is_instance_valid(hero_markers.get(key)):
			var node := Node3D.new()
			node.set_meta("hero_art_stamp",art_stamp)
			WorldMarkerModels.add_hero(node,HeroCampaign.look(game,hero),HeroCampaign.age_for(game,hero),int(hero.id))
			var caption := Label3D.new()
			caption.name="HeroCaption"
			caption.text="%s · %d" % [str(hero.name),int(hero.get("level",1))]
			caption.position.y=0.82
			caption.pixel_size=0.009
			caption.font_size=29
			caption.modulate=Color("f7db97")
			caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			node.add_child(caption)
			raid_root.add_child(node)
			hero_markers[key]=node
		var icon: Node3D=hero_markers[key]
		var label:=icon.find_child("HeroCaption",false,false) as Label3D
		var task:=JourneyUI.status(hero) if hero.has("passage") else hero_task_text(hero)
		if label!=null:
			label.text="%s · %d" % [str(hero.name),int(hero.get("level",1))]+(("\n"+task) if not task.is_empty() else "")
		update_hero_trail(icon,hero,p)
		p+=Vector3(1.4,0,1.4)
		p.y=world_marker_height(p)
		icon.position=p
		var commission:=HeroQuests.quest(game,int(hero.get("questId",-1)))
		icon.rotation.y=float(commission.get("actionHeading",heading)) if not moving and commission.get("status")=="work" else heading
		HeroQuestView.animate(icon,elapsed,moving,commission,float(game.get("time",0.0)))
	for key in hero_markers.keys():
		if not visible_heroes.has(key):
			if is_instance_valid(hero_markers[key]):hero_markers[key].queue_free()
			hero_markers.erase(key)

## A short caption for what a hero is doing on a private chase.
func hero_task_text(hero: Dictionary) -> String:
	match str(hero.get("phase","")):
		"recover":
			var item:=CartThefts.incident(game,int(hero.get("recoverId",-1)))
			match str(item.get("status","")):
				"fleeing":return tr("chasing a thief")
				"hidden":
					var lair:=CartThefts.site_for(game,int(item.get("site",-1)))
					return tr("waiting for the goblins to sleep") if not lair.is_empty() and CartThefts.tile(lair)==Vector2i(int(hero.c),int(hero.r)) else tr("tracking a thief")
				"carried":return tr("returning stolen goods")
		"assist":return tr("coming to help")
	if HeroLife.hungry(hero):return tr("looking for food")
	if hero.get("phase")=="roam" and hero.has("patrol"):
		if hero.patrol.has("until"):return tr("guarding the caravan road")
		return tr("heading to a dangerous pass") if hero.patrol.has("passTeam") else tr("investigating an ambush")
	if not hero.get("path",[]).is_empty() and HeroLife.wants_gear(game,hero):return tr("going to buy master-made gear")
	return ""

## A dotted line from a hero to where a private chase leads.
func update_hero_trail(icon: Node3D,hero: Dictionary,from: Vector3) -> void:
	var trail:=icon.get_node_or_null("TaskTrail") as MeshInstance3D
	var goal: Dictionary={}
	if str(hero.get("phase",""))=="recover":
		goal=CartThefts.target(game,CartThefts.incident(game,int(hero.get("recoverId",-1))))
	elif str(hero.get("phase",""))=="assist":
		var item:=CartThefts.incident(game,int(hero.get("assistIdV1",-1)))
		if not item.is_empty():goal=CartThefts.target(game,item)
	if goal.is_empty():
		if trail!=null:trail.visible=false
		return
	if trail==null:
		trail=MeshInstance3D.new();trail.name="TaskTrail";trail.top_level=true
		var paint:=StandardMaterial3D.new();paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;paint.albedo_color=Color("f7db97")
		trail.material_override=paint;trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		icon.add_child(trail)
	trail.visible=true
	var to:=cell_position(Vector2i(int(goal.c),int(goal.r)))+Vector3(1.4,0,1.4)
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var dashes:=maxi(2,int(from.distance_to(to)/1.2))
	for i in dashes:
		if i%2==1:continue
		for t in [float(i)/dashes,float(i+1)/dashes]:
			var p:=from.lerp(to,t)
			p.y=world_marker_height(p)+.25
			mesh.surface_add_vertex(p)
	mesh.surface_end()
	trail.mesh=mesh

func update_army_markers() -> void:
	if army_root==null:return
	army_root.visible=not detail_mode
	if not army_root.visible:return
	var active: Dictionary={}
	for i in game.armies.size():
		var army: Dictionary=game.armies[i]
		if army.get("embarked")!=null or army.get("hiddenInBandV274",false) or not army_has_units(army):continue
		if int(army.team)!=0 and not Campaign.visible_now(game,0,army):continue
		active[i]=true
		var scout_only:=true
		for unit in game.units:
			if int(unit.team)==int(army.team) and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not ArmyExperience.is_garrisoned(unit) and unit.kind!="scout":scout_only=false;break
		var kind: String="scout" if scout_only else "army"
		var upgrade:=DetailView.Period.campaign_age(game,int(army.team))
		if not army_markers.has(i):
			var icon:=MeshInstance3D.new()
			WorldMarkerModels.add_people(icon,kind,int(army.team),upgrade);icon.set_meta("kind",kind);icon.set_meta("upgrade",upgrade)
			army_root.add_child(icon);army_markers[i]=icon
		var pos:=cell_position(Vector2i(int(army.c),int(army.r)))
		if not army.path.is_empty() and float(army.get("travelDuration",0))>0:
			var next: Dictionary=army.path[0]
			pos=pos.lerp(cell_position(Vector2i(int(next.c),int(next.r))),clampf(float(army.get("travelClock",0))/float(army.travelDuration),0,1))
		elif army.get("scoutDetailPoseV240") is Dictionary:
			var scout_pose:Dictionary=army.scoutDetailPoseV240
			if int(scout_pose.get("c",-1))==int(army.c) and int(scout_pose.get("r",-1))==int(army.r):pos+=Vector3(float(scout_pose.x)*CELL_SIZE/225.0,0,float(scout_pose.z)*CELL_SIZE/195.0)
		var icon: MeshInstance3D=army_markers[i]
		if str(icon.get_meta("kind",""))!=kind or int(icon.get_meta("upgrade",-1))!=upgrade or int(icon.get_meta("team",army.team))!=int(army.team):
			for child in icon.get_children():icon.remove_child(child);child.queue_free()
			WorldMarkerModels.add_people(icon,kind,int(army.team),upgrade);icon.set_meta("kind",kind);icon.set_meta("upgrade",upgrade)
		icon.set_meta("team",army.team)
		var world_pos:=pos+Vector3(CELL_SIZE/2,0,CELL_SIZE/2)
		icon.position=world_pos+Vector3(0,world_marker_height(world_pos),0)
		campaign_pick.mark(icon,selected_entity=="army" and int(army.team)==0 and campaign_pick.ids.has(int(army.get("id",0))))
		if not army.path.is_empty():
			var next: Dictionary=army.path[0]
			var goal:=cell_position(Vector2i(int(next.c),int(next.r)))+Vector3(CELL_SIZE/2,0,CELL_SIZE/2)
			var direction:=goal-world_pos
			if direction.length_squared()>0.0001:icon.rotation.y=atan2(direction.x,direction.z)
		WorldMarkerModels.animate(icon,elapsed,not army.path.is_empty())
	for index in army_markers.keys():
		if not active.has(index):army_markers[index].queue_free();army_markers.erase(index)

func update_marker() -> void:
	marker.visible=not detail_mode and settler.get("embarked")==null and (not city_created or settler_mode)
	var pos := cell_position(player)
	if not settler.path.is_empty() and settler.travelDuration > 0.0:
		var next: Dictionary = settler.path[0]
		var destination := Vector2i(int(next.c), int(next.r))
		pos = pos.lerp(cell_position(destination), clampf(settler.travelClock / settler.travelDuration, 0.0, 1.0))
	var world_pos:=pos+Vector3(CELL_SIZE/2,0,CELL_SIZE/2)
	marker.position=world_pos+Vector3(0,world_marker_height(world_pos)+0.06,0)
	WorldMarkerModels.animate(marker,elapsed,not settler.path.is_empty())

func world_marker_height(position: Vector3) -> float:
	if world_mesh_samples.is_empty():return 0.0
	var x:=position.x/0.04+Grid.WORLD_CENTER_X
	var z:=position.z/0.04+Grid.WORLD_CENTER_Z
	return WorldTerrain.mesh_elevation(world_mesh_samples,x,z)+0.03

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 15
	panel.offset_top = 15
	panel.offset_right = 445
	panel.offset_bottom = -15
	layer.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var minimap := Control.new()
	minimap.set_script(WorldMinimap)
	minimap.host = self
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -250
	minimap.offset_top = -195
	minimap.offset_right = -15
	minimap.offset_bottom = -18
	layer.add_child(minimap)
	var title := Label.new()
	title.text = "KUNINGRIIGID"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "Wheel: zoom · right mouse: move · left: select"
	box.add_child(hint)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 380
	box.add_child(status)
	var seed_row := HBoxContainer.new()
	box.add_child(seed_row)
	seed_input = LineEdit.new()
	seed_input.text = ""
	seed_input.placeholder_text = "World seed"
	seed_input.custom_minimum_size.x = 220
	seed_row.add_child(seed_input)
	generate_button = Button.new()
	generate_button.text = "Create a new world"
	generate_button.pressed.connect(start_generation)
	seed_row.add_child(generate_button)
	var tempo_row:=HBoxContainer.new()
	box.add_child(tempo_row)
	var tempo_label:=Label.new()
	tempo_label.text="Pace of the new world: "
	tempo_row.add_child(tempo_label)
	tempo_select=OptionButton.new()
	for item in [["Fast","fast"],["Normal","normal"],["Epic","epic"]]:
		tempo_select.add_item(item[0])
		tempo_select.set_item_metadata(tempo_select.item_count-1,item[1])
	tempo_select.select(1)
	tempo_row.add_child(tempo_select)
	detail_button = Button.new()
	detail_button.text = "Open the settler's detail map"
	detail_button.pressed.connect(toggle_detail)
	box.add_child(detail_button)
	found_button = Button.new()
	found_button.text = "Choose town site"
	found_button.visible = false
	found_button.pressed.connect(select_city_site)
	box.add_child(found_button)
	var world_actions:=HBoxContainer.new()
	box.add_child(world_actions)
	fog_button = Button.new()
	fog_button.text = "Hide unexplored areas" if reveal_all else "Show the whole map"
	fog_button.pressed.connect(toggle_fog)
	world_actions.add_child(fog_button)
	simulation_pause_button=Button.new()
	simulation_pause_button.text="Pause the game"
	simulation_pause_button.pressed.connect(toggle_simulation_pause)
	world_actions.add_child(simulation_pause_button)
	research_row = VBoxContainer.new()
	research_row.visible = false
	box.add_child(research_row)
	var research_primary:=HBoxContainer.new()
	research_row.add_child(research_primary)
	research_select = OptionButton.new()
	research_select.custom_minimum_size.x = 220
	research_primary.add_child(research_select)
	var research_button := Button.new()
	research_button.text = "Start research"
	research_button.pressed.connect(begin_research)
	research_primary.add_child(research_button)
	var research_actions:=HBoxContainer.new()
	research_row.add_child(research_actions)
	var queue_button := Button.new()
	queue_button.text = "Add to queue"
	queue_button.pressed.connect(queue_selected_research)
	research_actions.add_child(queue_button)
	var pause_research_button := Button.new()
	pause_research_button.text = "Pause / resume"
	pause_research_button.pressed.connect(toggle_research_pause)
	research_actions.add_child(pause_research_button)
	var labor_button:=Button.new()
	labor_button.text="Gatherers"
	labor_button.pressed.connect(show_basic_labor)
	research_actions.add_child(labor_button)
	var military_button:=Button.new()
	military_button.text="Recruitment"
	military_button.pressed.connect(show_training)
	research_actions.add_child(military_button)
	training_dialog=AcceptDialog.new()
	training_dialog.title="Unit training"
	add_child(training_dialog);style_game_dialog(training_dialog)
	var training_box:=VBoxContainer.new()
	training_box.custom_minimum_size=Vector2(500,0);training_box.add_theme_constant_override("separation",9)
	training_dialog.add_child(training_box)
	unit_select=OptionButton.new()
	for kind in Economy.DATA.data.troops:
		var unit: Dictionary=Economy.DATA.data.troops[kind]
		if kind in ["militia","transport","warship"] or not unit.has("time"):continue
		ActionArt.add_choice(unit_select,ActionArt.unit(kind),unit.name)
		unit_select.set_item_metadata(unit_select.item_count-1,kind)
	for kind in Naval.SHIPS.data:
		ActionArt.add_choice(unit_select,ActionArt.unit(kind),Naval.SHIPS.data[kind].name);unit_select.set_item_metadata(unit_select.item_count-1,kind)
	training_box.add_child(unit_select)
	grade_select=OptionButton.new()
	for grade in ["mobilized","standard","elite"]:
		grade_select.add_item(Recruitment.GRADES[grade].name)
		grade_select.set_item_metadata(grade_select.item_count-1,grade)
	grade_select.select(1);training_box.add_child(grade_select)
	issue_select=OptionButton.new()
	issue_select.tooltip_text=tr("Workshop finish for this unit")
	for issue: String in Recruitment.Issue.NAMES:
		issue_select.add_item(Recruitment.Issue.label(issue))
		issue_select.set_item_metadata(issue_select.item_count-1,issue)
	issue_select.item_selected.connect(func(_index):refresh_recruitment_info())
	var outfit_row:=HBoxContainer.new();training_box.add_child(outfit_row)
	issue_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;outfit_row.add_child(issue_select)
	kit_button=Button.new();kit_button.text=tr("Equipment workshop")
	kit_button.pressed.connect(open_kit_workshop);outfit_row.add_child(kit_button)
	recruitment_info=Label.new()
	recruitment_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	training_box.add_child(recruitment_info)
	unit_select.item_selected.connect(func(_index):refresh_recruitment_info())
	grade_select.item_selected.connect(func(_index):refresh_recruitment_info())
	var recruit_button:=Button.new()
	recruit_button.text="Add to training"
	ActionArt.decorate(recruit_button,"army",25)
	UiKit.make_primary(recruit_button);recruit_button.custom_minimum_size.y=46
	recruit_button.pressed.connect(queue_selected_unit)
	training_box.add_child(recruit_button)
	retrain_select=OptionButton.new();retrain_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;training_box.add_child(retrain_select)
	var retrain_button:=Button.new();retrain_button.text="Retrain the selected unit";ActionArt.decorate(retrain_button,"guard",24);retrain_button.pressed.connect(retrain_selected_unit);training_box.add_child(retrain_button)
	training_status=Label.new()
	training_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	training_box.add_child(training_status)
	labor_dialog=AcceptDialog.new()
	labor_dialog.title="Town labour"
	add_child(labor_dialog);style_game_dialog(labor_dialog)
	labor_scroll=ScrollContainer.new();labor_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	labor_scroll.custom_minimum_size=Vector2(620,480);labor_dialog.add_child(labor_scroll)
	var labor_box:=VBoxContainer.new();labor_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;labor_box.add_theme_constant_override("separation",8);labor_scroll.add_child(labor_box)
	var labor_bold:Font=preload("res://scripts/ui_theme.gd").bold()
	var summary_grid:=GridContainer.new();summary_grid.columns=3;summary_grid.add_theme_constant_override("h_separation",6);summary_grid.add_theme_constant_override("v_separation",6);labor_box.add_child(summary_grid)
	for spec in [["workers","Working","tech/woodworking"],["bread","Bread","tech/milling"],["grain","Grain","tech/agriculture"],["wood","Wood","tech/forestry"],["stone","Stone","tech/masonry"],["science","Science","tech/learning"]]:
		var summary_panel:=PanelContainer.new();summary_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		summary_panel.add_theme_stylebox_override("panel",UiKit.card("normal",9,7));summary_grid.add_child(summary_panel)
		var heading:=HBoxContainer.new();heading.add_theme_constant_override("separation",10);summary_panel.add_child(heading)
		var emblem:=UiKit.portrait(ActionArt.texture(spec[2]),54);emblem.size_flags_vertical=Control.SIZE_SHRINK_CENTER;heading.add_child(emblem)
		var column:=VBoxContainer.new();column.add_theme_constant_override("separation",0);column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(column)
		column.add_child(UiKit.heading(spec[1],14))
		var card_value:=Label.new();card_value.add_theme_font_size_override("font_size",18);card_value.add_theme_font_override("font",labor_bold);column.add_child(card_value)
		var card_sub:=Label.new();card_sub.add_theme_font_size_override("font_size",13);card_sub.add_theme_color_override("font_color",UiKit.TEXT_DIM);column.add_child(card_sub)
		labor_summary_cards[spec[0]]={"value":card_value,"sub":card_sub}
	labor_summary=Label.new();labor_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;labor_box.add_child(labor_summary)
	var builder_row:=HBoxContainer.new();labor_box.add_child(builder_row)
	builder_row.add_child(labor_icon("build"))
	var builder_label:=Label.new();builder_label.text="Builders";builder_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;builder_row.add_child(builder_label)
	labor_builder_limit=SpinBox.new();labor_builder_limit.min_value=0;labor_builder_limit.step=0.01;labor_builder_limit.custom_arrow_step=0.25;labor_builder_limit.custom_minimum_size.x=88
	labor_builder_limit.value_changed.connect(change_builder_limit);builder_row.add_child(labor_builder_limit)
	labor_builder_status=Label.new();labor_builder_status.custom_minimum_size.x=85;builder_row.add_child(labor_builder_status)
	labor_box.add_child(UiKit.divider(12));labor_box.add_child(UiKit.heading("Workplaces",18))
	labor_workplaces=VBoxContainer.new();labor_box.add_child(labor_workplaces)
	labor_training_row=HBoxContainer.new();labor_box.add_child(labor_training_row)
	labor_training_row.add_child(labor_icon("army"))
	var training_title:=Label.new();training_title.text="Training";training_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;labor_training_row.add_child(training_title)
	labor_training_limit=SpinBox.new();labor_training_limit.min_value=0;labor_training_limit.max_value=1;labor_training_limit.step=0.01;labor_training_limit.custom_arrow_step=0.25;labor_training_limit.custom_minimum_size.x=88
	labor_training_limit.value_changed.connect(change_training_labor);labor_training_row.add_child(labor_training_limit)
	labor_training_status=Label.new();labor_training_status.custom_minimum_size.x=85;labor_training_row.add_child(labor_training_status)
	labor_box.add_child(UiKit.divider(12));labor_box.add_child(UiKit.heading("Gathering without a workplace",18))
	var explanation:=Label.new();explanation.text="The remaining workers gather slowly. During a food or water shortage vital work comes first.";explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;labor_box.add_child(explanation)
	for key in ["berries","wood","stone","clay"]:
		var row:=HBoxContainer.new()
		labor_box.add_child(row)
		row.add_child(labor_icon("food" if key=="berries" else key))
		var job_title:=Label.new()
		job_title.text={"berries":"Berries","wood":"Wood","stone":"Stone","clay":"Clay"}[key]
		job_title.custom_minimum_size.x=90
		row.add_child(job_title)
		var limit:=SpinBox.new()
		limit.min_value=0;limit.step=0.01;limit.custom_arrow_step=0.25;limit.custom_minimum_size.x=90
		limit.value_changed.connect(change_basic_labor.bind(key))
		row.add_child(limit);basic_job_limits[key]=limit
		var assigned:=Label.new()
		row.add_child(assigned);basic_job_status[key]=assigned
	research_label = Label.new()
	research_label.visible = false
	research_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	research_label.custom_minimum_size.x=380
	box.add_child(research_label)
	var resources_row:=HBoxContainer.new()
	box.add_child(resources_row)
	resources_label = Label.new()
	resources_label.visible = false
	resources_row.add_child(resources_label)
	resources_button=Button.new()
	resources_button.text="Stocks"
	resources_button.visible=false
	resources_button.pressed.connect(show_resource_details)
	resources_row.add_child(resources_button)
	resources_dialog=AcceptDialog.new()
	resources_dialog.title="Town stocks"
	resources_dialog.min_size=Vector2i(360,220)
	add_child(resources_dialog);style_game_dialog(resources_dialog)
	resources_detail=ScrollContainer.new();resources_detail.set_script(preload("res://scripts/stores_view.gd"));resources_detail.host=self
	resources_detail.custom_minimum_size=Vector2(480,380)
	resources_dialog.add_child(resources_detail)
	city_row=HBoxContainer.new()
	city_row.visible=false
	box.add_child(city_row)
	var city_label:=Label.new();city_label.text="Town: ";city_row.add_child(city_label)
	city_select=OptionButton.new();city_select.custom_minimum_size.x=200
	city_select.item_selected.connect(switch_city)
	city_row.add_child(city_select)
	var open_city:=Button.new();open_city.text="Open the town"
	open_city.pressed.connect(func():switch_city(city_select.selected))
	city_row.add_child(open_city)
	settler_row=HBoxContainer.new();settler_row.visible=false;box.add_child(settler_row)
	settler_select=OptionButton.new();settler_select.custom_minimum_size.x=150
	settler_row.add_child(settler_select)
	settler_choose_button=Button.new();settler_choose_button.text="Choose a settler"
	settler_choose_button.pressed.connect(select_owned_settler)
	settler_row.add_child(settler_choose_button)
	var recruit_settler_button:=Button.new();recruit_settler_button.text="Recruit a settler"
	recruit_settler_button.pressed.connect(recruit_new_settler)
	settler_row.add_child(recruit_settler_button)
	army_row=HBoxContainer.new()
	army_row.visible=false
	box.add_child(army_row)
	army_select=OptionButton.new()
	army_select.custom_minimum_size.x=165
	army_row.add_child(army_select)
	var army_move_button:=Button.new()
	army_move_button.text="Choose the army's target"
	army_move_button.pressed.connect(begin_army_order)
	army_row.add_child(army_move_button)
	var army_stop_button:=Button.new()
	army_stop_button.text="Stop the army"
	army_stop_button.pressed.connect(stop_selected_army)
	army_row.add_child(army_stop_button)
	build_row = VBoxContainer.new()
	build_row.visible = false
	box.add_child(build_row)
	var build_primary:=HBoxContainer.new()
	build_row.add_child(build_primary)
	build_select = OptionButton.new()
	build_select.custom_minimum_size.x = 220
	for type in ["story_circle","theater","standing_stones","great_fountain","triumphal_arch","lumber","house","quarry","hunter","fisher","dock","quay","harborcrane","breakwater","lighthouse","well","study","farm","field","saw","mill","bakery","warehouse","cellar","forester","claypit","coppermine","tinmine","mine","gem_mine","pottery_kiln","mason","bronze_foundry","cartwright","road_depot","coal","smelter","smith","scriptorium","library","academy","vegetable_garden","orchard","dairy","spice_garden","coffee_farm","flax_farm","silk_farm","dye_garden","cocoa_farm","rubber_farm","weaver","tailor","tannery","jeweler","silk_weaver","perfumery","chocolatier","electronics_factory","civic_watch_house","barracks","archery","harbor","market","merchant_house","pasture","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory","printer","nitrate","powdermill","steelworks","engineworks","oilwell","refinery","powerplant","autofactory","watermill","windmill","guildhall","master_workshop","armor_workshop","infirmary","trade_yard","trading_post","taberna","inn","railstation","airfield","stable","crossbow_range","siegeworkshop","bridge","palisade","stonewall","reinforced_wall","woodgate","gatehouse","watchtower","stonetower","keep"]:
		var label: String=Economy.DATA.data.buildings[type].name
		build_select.add_item(Research.translated(label))
		build_select.set_item_metadata(build_select.item_count-1,type)
	build_primary.add_child(build_select)
	var build_button := Button.new()
	build_button.text = "Build at the chosen spot"
	build_button.pressed.connect(place_city_building)
	build_primary.add_child(build_button)
	build_info=Label.new()
	build_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	build_info.custom_minimum_size.x=380
	build_row.add_child(build_info)
	field_width=SpinBox.new();field_width.min_value=8;field_width.max_value=64;field_width.step=2;field_width.value=16;field_width.prefix="Width ";field_width.visible=false
	field_depth=SpinBox.new();field_depth.min_value=8;field_depth.max_value=64;field_depth.step=2;field_depth.value=16;field_depth.prefix="Depth ";field_depth.visible=false
	field_width.custom_minimum_size.x=135;field_depth.custom_minimum_size.x=145
	var field_controls:=HBoxContainer.new()
	build_row.add_child(field_controls)
	field_controls.add_child(field_width);field_controls.add_child(field_depth)
	build_select.item_selected.connect(update_field_controls)
	refresh_build_info()
	selected_building_row=HBoxContainer.new()
	selected_building_row.visible=false
	build_row.add_child(selected_building_row)
	selected_building_label=Label.new()
	selected_building_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	selected_building_label.custom_minimum_size.x=220
	selected_building_row.add_child(selected_building_label)
	selected_worker_limit=SpinBox.new()
	selected_worker_limit.prefix="Workers "
	selected_worker_limit.step=1
	selected_worker_limit.custom_minimum_size.x=125
	selected_worker_limit.value_changed.connect(change_selected_worker_limit)
	selected_building_row.add_child(selected_worker_limit)
	selected_building_toggle=Button.new()
	selected_building_toggle.pressed.connect(toggle_selected_building)
	selected_building_row.add_child(selected_building_toggle)
	var save_row := HBoxContainer.new()
	box.add_child(save_row)
	var save_button := Button.new()
	save_button.text = "Save an interim version"
	save_button.pressed.connect(save_partial)
	save_row.add_child(save_button)
	var load_button := Button.new()
	load_button.text = "Load save"
	load_button.pressed.connect(load_partial)
	save_row.add_child(load_button)
	var resize_panel = func():
		panel.offset_bottom = minf(27.0 + box.get_combined_minimum_size().y, get_viewport().get_visible_rect().size.y - 15.0)
	box.minimum_size_changed.connect(resize_panel)
	get_viewport().size_changed.connect(resize_panel)
	resize_panel.call_deferred()
	var hud := Control.new()
	hud.set_script(WebHud)
	game_hud=hud
	hud.host=self;hud.legacy_panel=panel;hud.minimap=minimap
	layer.add_child(hud)
	layer.move_child(panel,layer.get_child_count()-1)
	panel.visible=false
	var loading_layer := CanvasLayer.new()
	loading_layer.layer = 30
	add_child(loading_layer)
	detail_loading_overlay = PanelContainer.new()
	detail_loading_overlay.set_anchors_preset(Control.PRESET_CENTER_TOP)
	detail_loading_overlay.offset_left = -103.0
	detail_loading_overlay.offset_right = 103.0
	detail_loading_overlay.offset_top = 92.0
	detail_loading_overlay.offset_bottom = 120.0
	detail_loading_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_loading_overlay.hide()
	detail_loading_overlay.theme=UiKit.shared()
	detail_loading_overlay.add_theme_stylebox_override("panel", UiKit.tip())
	loading_layer.add_child(detail_loading_overlay)
	var loading_text := Label.new()
	loading_text.text = "The forest is loading…"
	loading_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_loading_overlay.add_child(loading_text)

func toggle_simulation_pause() -> void:
	simulation_paused=not simulation_paused
	simulation_pause_button.text="Resume the game" if simulation_paused else "Pause the game"
	update_status("The game is paused." if simulation_paused else "The game continues.")

func update_status(message: String, record := true) -> void:
	if Aside.inside():Aside.later(update_status.bind(message,record));return
	if record and not game.is_empty():
		if not game.has("events"):game.events=[]
		if game.events.is_empty() or str(game.events.back().get("text",""))!=message:
			game.events.append({"time":float(game.get("time",0)),"text":message})
			if game.events.size()>40:game.events.pop_front()
	var subject: String="Army" if selected_entity=="army" else "Ship" if selected_entity=="ship" else "Merchant" if selected_entity=="merchant" else "Town" if city_created and not settler_mode else "Settler"
	var location:=player
	if selected_entity=="merchant":
		var shipment:Variant=selected_merchant()
		if shipment!=null:location=Vector2i(int(shipment.c),int(shipment.r))
	if selected_entity=="army":
		var army: Variant=selected_army()
		if army!=null:location=Vector2i(int(army.c),int(army.r))
	status.text = "%s: %d, %d  |  %s" % [subject,location.x,location.y,message]
	status.set_meta("message",message);status.set_meta("revision",int(status.get_meta("revision",0))+1)

func _input(event: InputEvent) -> void:
	if battle_view!=null and dragging and event is InputEventMouseButton and not event.pressed and event.button_index==drag_button and get_viewport().gui_get_hovered_control()!=null:
		dragging=false;drag_button=0;ordering_battle_front=false;battle_view.standards.clear_preview()
		get_viewport().set_input_as_handled();return
	# Capture a started stroke even if its release lands over the HUD.
	if wall_stroke.is_empty():return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if get_viewport().gui_get_hovered_control()!=null or menu_open:
			wall_stroke=[];clear_wall_preview();update_status("Wall drawing cancelled.")
		else:finish_wall_stroke(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		update_wall_stroke(event.position) # Let GUI hover tracking follow the drag.
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		wall_stroke=[];clear_wall_preview()

var ordering_battle_front:=false
var battle_double_click:=false

func _unhandled_input(event: InputEvent) -> void:
	if menu_open or generation_thread!=null or is_instance_valid(house_designer_layer):return
	if game_hud!=null and game_hud.research_screen.visible:return
	if is_instance_valid(fpv_walker) and fpv_walker.handle_input(event):get_viewport().set_input_as_handled();return
	if game.is_empty():return
	if battle_view!=null:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_SPACE:toggle_simulation_pause()
			elif event.keycode>=KEY_1 and event.keycode<=KEY_9:battle_view.control_group(event.keycode-KEY_1+1,event.ctrl_pressed)
			elif event.ctrl_pressed and event.keycode==KEY_A:battle_view.select_group(0)
			elif event.keycode==KEY_F:
				var unit: Variant=battle_view.current_squad()
				if unit!=null:camera_target=Vector3(unit.x,0,unit.z);update_camera()
			elif event.keycode==KEY_G and game.battle.get("result")!=null:close_battle_view()
		if event is InputEventMouseButton:
			if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
				if event.pressed:
					dragging=true;drag_button=event.button_index;drag_origin=event.position;drag_moved=false
					ordering_battle_front=drag_button==MOUSE_BUTTON_RIGHT;battle_double_click=event.double_click
				else:
					if drag_button!=event.button_index:return
					dragging=false
					if drag_moved and ordering_battle_front:
						battle_view.standards.clear_preview();battle_view.order_front(drag_origin,event.position)
					elif drag_moved and drag_button==MOUSE_BUTTON_LEFT:
						battle_view.standards.clear_preview();battle_view.select_box(drag_origin,event.position,event.shift_pressed)
					elif not drag_moved and drag_button!=MOUSE_BUTTON_MIDDLE:
						battle_view.handle_click(event.position,drag_button==MOUSE_BUTTON_RIGHT,event.shift_pressed,battle_double_click,event.alt_pressed)
					drag_button=0
			elif event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed:zoom=maxf(18,zoom*0.85);update_camera()
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed:zoom=minf(500,zoom*1.18);update_camera()
		elif event is InputEventMouseMotion and dragging:
			if event.position.distance_to(drag_origin)>6:drag_moved=true
			if drag_moved and ordering_battle_front:battle_view.standards.preview(drag_origin,event.position)
			elif drag_moved and drag_button==MOUSE_BUTTON_LEFT:battle_view.standards.marquee(drag_origin,event.position)
			elif drag_moved:
				var plane:=Plane(Vector3.UP,camera_target.y)
				var old_point: Variant=plane.intersects_ray(camera.project_ray_origin(event.position-event.relative),camera.project_ray_normal(event.position-event.relative))
				var new_point: Variant=plane.intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
				if old_point!=null and new_point!=null:camera_target+=old_point-new_point;update_camera()
		return
	if event is InputEventKey and event.pressed and not event.echo and not menu_open:
		if game_hud!=null and (game_hud.research_screen.visible or game_hud.diplomacy_screen.visible):return
		if is_instance_valid(town_tool) and event.keycode in [KEY_ESCAPE,KEY_R,KEY_ENTER,KEY_KP_ENTER]:
			match event.keycode:
				KEY_ESCAPE:town_tool.right_click()
				KEY_R:town_tool.rotate_item()
				_:town_tool.confirm()
			get_viewport().set_input_as_handled()
			return
		if drawing_custom_plot() and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_BACKSPACE]:
			if event.keycode==KEY_BACKSPACE:
				if not custom_plot_vertices.is_empty():custom_plot_vertices.resize(custom_plot_vertices.size()-1)
				draw_custom_plot()
			else:finish_custom_plot()
			get_viewport().set_input_as_handled()
			return
		if wall_drawing_active() and event.keycode==KEY_C:toggle_wall_shape();get_viewport().set_input_as_handled();return
		if wall_drawing_active() and event.keycode==KEY_R:toggle_wall_interior();get_viewport().set_input_as_handled();return
		if timber_size_active() and event.keycode==KEY_T:toggle_wall_tier();get_viewport().set_input_as_handled();return
		match event.keycode:
			KEY_M:
				if selected_entity in ["player_hero","detail_unit"]:detail_unit_order=true;update_status(tr("Choose a destination for the unit."))
				elif selected_entity=="army":begin_army_order()
				elif selected_entity=="ship":begin_ship_order()
				elif selected_entity=="settler":begin_settler_order()
				else:update_status("First choose a settler or an army.")
			KEY_V:army_command_mode=false;settler_command_mode=false;ship_command_mode=false;detail_unit_order=false;cancel_build_placement()
			KEY_X:
				if selected_entity=="player_hero":PlayerMap.stop(self)
				elif selected_entity=="detail_unit":stop_detail_unit()
				elif selected_entity=="army":stop_selected_army()
				elif selected_entity=="ship":stop_selected_ship()
				elif selected_entity=="settler":stop_selected_settler()
			KEY_H:
				if not get_viewport().gui_get_focus_owner() is LineEdit:
					fpv_walker.start()
					get_viewport().set_input_as_handled()
					return
			KEY_F:focus_selected_entity()
			KEY_G:toggle_detail()
			KEY_ENTER:
				if not detail_mode:open_selected_tile()
			KEY_SPACE:toggle_simulation_pause()
			KEY_EQUAL,KEY_KP_ADD:zoom_view(-1)
			KEY_MINUS,KEY_KP_SUBTRACT:zoom_view(1)
			KEY_HOME:focus_selected_entity()
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and build_placement_mode:
		cancel_build_placement()
		update_status("Building cancelled.")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				dragging=true;drag_button=event.button_index;drag_origin=event.position;drag_moved=false
			else:
				if drag_button!=event.button_index:return
				dragging=false
				if not drag_moved and is_instance_valid(town_tool):town_tool.right_click()
				elif not drag_moved and (selected_entity=="player_hero" or (not detail_mode and selected_entity in ["settler","army","ship"]) or (detail_mode and selected_entity=="detail_unit")):select_destination(event.position,true)
				drag_button=0
		elif event.pressed and event.ctrl_pressed and build_placement_mode and detail_mode and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			rotate_build_preview(event.position,1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not detail_mode:
			var closer:bool=event.button_index==MOUSE_BUTTON_WHEEL_UP
			if closer and world_zoomer.at_ground():enter_tile_below(event.position)
			else:world_zoomer.turn((-1.0 if closer else 1.0)*maxf(.01,event.factor),event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom=maxf(21.1,zoom-3.83*maxf(0.01,event.factor))
			update_camera()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var next:=zoom+3.83*maxf(0.01,event.factor)
			if next>=430.5:toggle_detail()
			else:zoom=next;update_camera()
		elif event.button_index==MOUSE_BUTTON_MIDDLE:
			dragging=event.pressed;drag_button=MOUSE_BUTTON_MIDDLE if event.pressed else 0;drag_origin=event.position;drag_moved=false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and build_placement_mode and can_build_on_detail() and (drawing_custom_plot() or wall_drawing_active() or build_select.get_item_metadata(build_select.selected) in ["field","house"]):
				var start:Variant=detail_point(event.position)
				if start!=null and not DetailTerrainScript.contains_local(Vector2(start.x,start.z)):
					drag_button=0
					focus_build_site(start,event.device==InputEvent.DEVICE_ID_EMULATION)
					get_viewport().set_input_as_handled()
					return
			if drawing_custom_plot():
				if event.pressed:
					var hit:Variant=detail_point(event.position)
					if hit!=null:add_custom_plot_corner(Vector2(roundf(hit.x),roundf(hit.z)))
				get_viewport().set_input_as_handled()
				return
			if event.pressed:campaign_pick.dragging=not detail_mode and not settler_mode and not build_placement_mode and (selected_entity=="army" or event.shift_pressed)
			var field_mode: bool=offer_draft.is_empty() and build_placement_mode and can_build_on_detail() and city_created and not settler_mode and build_select.get_item_metadata(build_select.selected)=="field"
			var wall_mode: bool=wall_drawing_active()
			var lot_mode:bool=offer_draft.is_empty() and build_placement_mode and can_build_on_detail() and city_created and not settler_mode and house_mode==0 and build_select.get_item_metadata(build_select.selected)=="house" and house_designer_id("house",current_build_context())!="house"
			if lot_mode and event.pressed:
				var hit:Variant=detail_point(event.position)
				if hit!=null:
					house_gate_anchor=Vector2(hit.x,hit.z);house_yard_depth=0.;drag_origin=event.position
			elif lot_mode and not event.pressed and house_gate_anchor!=null:
				var yard_site: Variant = house_gate_anchor
				if event.device==InputEvent.DEVICE_ID_EMULATION:
					yard_site=stage_touch_build(event.position,house_gate_anchor,event.position.distance_to(drag_origin)<7.)
				if yard_site!=null:
					build_position=yard_site
					place_city_building()
				house_gate_anchor=null;house_yard_depth=0.;preview_site_cache.clear()
			elif wall_mode and event.pressed:
				var start:Variant=detail_point(event.position);wall_stroke=[];drag_origin=event.position;dragging=false;drag_button=0;drag_moved=false
				if start!=null:wall_stroke.append({"x":float(start.x),"z":float(start.z)});clear_building_preview()
			elif wall_mode and not event.pressed and not wall_stroke.is_empty():finish_wall_stroke(event.position)
			elif field_mode and event.pressed:
				field_drag_start=detail_point(event.position);field_drag_screen=event.position
			elif field_mode and not event.pressed and field_drag_start!=null:
				finish_field_drag(event.position)
			elif event.pressed:
				dragging=true;drag_button=event.button_index;drag_origin=event.position;drag_moved=false;drag_double_click=event.double_click
			elif not drag_moved and not detail_mode and drag_button==event.button_index and not drag_double_click and not (army_command_mode or ship_command_mode or settler_command_mode or build_placement_mode or (selected_entity=="player_hero" and detail_unit_order)) and PlayerMap.pick(self,event.position):
				dragging=false;drag_button=0
			elif not drag_moved and not detail_mode and drag_button==event.button_index and pick_banner(event.position,drag_double_click):
				dragging=false;drag_button=0;drag_double_click=false
			elif drag_button==event.button_index:
				dragging=false
				if campaign_pick.box!=null:campaign_pick.box.hide()
				if campaign_pick.dragging and drag_moved:campaign_pick.pick(self,event.position,event.shift_pressed,true)
				elif not drag_moved and not detail_mode and not settler_mode and not (army_command_mode or ship_command_mode or settler_command_mode) and not (selected_entity=="player_hero" and detail_unit_order) and not drag_double_click and campaign_pick.pick(self,event.position,event.shift_pressed,false):pass
				elif not drag_moved:
					var open_tile: bool=drag_double_click and not detail_mode and not (army_command_mode or settler_command_mode or ship_command_mode or build_placement_mode)
					select_destination(event.position,false,event.device==InputEvent.DEVICE_ID_EMULATION)
					if open_tile:open_selected_tile()
				drag_button=0
				drag_double_click=false
	elif event is InputEventMouseMotion:
		if dragging:
			if event.position.distance_to(drag_origin)>6:drag_moved=true
			if not drag_moved:return
			if campaign_pick.dragging and drag_button==MOUSE_BUTTON_LEFT and not detail_mode:
				campaign_pick.rectangle(self,event.position);return
			var plane:=Plane(Vector3.UP,camera_target.y)
			var old_point: Variant=plane.intersects_ray(camera.project_ray_origin(event.position-event.relative),camera.project_ray_normal(event.position-event.relative))
			var new_point: Variant=plane.intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
			if old_point!=null and new_point!=null:camera_target+=old_point-new_point
			update_camera()
		elif house_gate_anchor!=null:
			var hit:Variant=detail_point(event.position)
			if hit!=null and event.position.distance_to(drag_origin)>5.:
				house_yard_depth=snappedf(clampf(Vector2(hit.x,hit.z).distance_to(house_gate_anchor)-4.,1.8,11.),.5)
			update_building_preview(event.position)
		elif not wall_stroke.is_empty():update_wall_stroke(event.position)
		elif field_drag_start!=null:update_field_preview(event.position)
		elif build_placement_mode and can_build_on_detail():update_building_preview(event.position)

## One step of the zoom keys or buttons: 1 moves away, -1 comes closer.
func zoom_view(away: int) -> void:
	if detail_mode:
		zoom=clampf(zoom+7.67*away,21.1,430.5);update_camera()
	else:world_zoomer.turn(2.0*away,Vector2(-1,-1))

## A click on a town banner chooses the town; a second click opens it.
func pick_banner(at: Vector2,open: bool) -> bool:
	if selected_entity=="player_hero" and detail_unit_order:return false
	if army_command_mode or ship_command_mode or settler_command_mode or settler_mode or game_hud==null or game_hud.resource_overlay==null:return false
	var banner: Dictionary=game_hud.resource_overlay.banners.hit(at)
	if banner.is_empty():return false
	if banner.kind!="city" or not banner.own:
		selected=banner.tile
		if not select_landmark_at(banner.tile):show_tile_info(banner.tile)
	elif not select_town(int(banner.id)):return false
	if open:open_selected_tile()
	return true

## Zooming in past the closest map view continues into the tile, as zooming out of
## a tile already returns to the map. The second turn of the wheel confirms it.
var enter_zoom_at:=-10000
func enter_tile_below(at: Vector2) -> void:
	if army_command_mode or ship_command_mode or settler_command_mode:return
	var now:=Time.get_ticks_msec()
	if now-enter_zoom_at>700:enter_zoom_at=now;return
	if now-enter_zoom_at<90:return
	enter_zoom_at=-10000
	var tile:=tile_at(at)
	if tile.x<0 or not reveal_all and not game.explored[0].has("%d:%d"%[tile.x,tile.y]):return
	selected=tile
	open_selected_tile()

func detail_point(screen: Vector2) -> Variant:
	var origin:=camera.project_ray_origin(screen);var direction:=camera.project_ray_normal(screen)
	var hit: Variant=Plane(Vector3.UP,0).intersects_ray(origin,direction)
	for i in 6:
		if hit==null:break
		var ground:=detail_rendered_height(hit.x,hit.z)
		var next: Variant=Plane(Vector3.UP,ground).intersects_ray(origin,direction)
		if next==null:break
		hit=next
	return null if hit==null else {"x":hit.x,"z":hit.z}

func detail_rendered_height(x: float,z: float) -> float:
	if is_instance_valid(battle_view):return battle_view.ground(x,z)
	if not is_instance_valid(detail_root):return 0.0
	var dc:=floori((x+112.5)/225.0);var dr:=floori((z+97.5)/195.0)
	var tile: Vector2i=(selected if detail_inspection else player)+Vector2i(dc,dr)
	if tile.x<0 or tile.x>=Grid.COLS or tile.y<0 or tile.y>=Grid.ROWS:return 0.0
	var heights: Array=[]
	if dc==0 and dr==0:heights=detail_root.heights
	else:
		var key:=str(tile.x)+":"+str(tile.y)
		if not detail_pick_heights.has(key):detail_pick_heights[key]=DetailTerrainScript.tile_heights(grid,tile.x,tile.y)
		heights=detail_pick_heights[key]
	var visual:=PackedVector4Array()
	if dc==0 and dr==0:visual=detail_root.visual_heights
	else:
		var neighbors:=detail_root.get_node_or_null("NeighborTiles")
		if neighbors!=null:
			for child in neighbors.get_children():
				if child.get_meta("coords",Vector2i(-1,-1))==tile:visual=child.get_meta("visual_heights",PackedVector4Array());break
	var level:=DetailTerrainScript.visual_rendered_height(heights,visual,x-dc*225.0,z-dr*195.0)
	# A walker climbs a mineral hill, and a click lands on its slope.
	if dc==0 and dr==0:return maxf(level,detail_root.display_height(x,z))
	var around:=detail_root.get_node_or_null("NeighborTiles")
	if around!=null:
		for child in around.get_children():
			if child.get_meta("coords",Vector2i(-1,-1))!=tile:continue
			var hills:=child.get_node_or_null("ResourceGrounds")
			if hills!=null:level+=hills.lift(x-dc*225.0,z-dr*195.0)
			break
	return level

var preview_site_cache: Dictionary = {}
var preview_entrance:MeshInstance3D
var preview_entrance_label:Label3D
var build_preview_note := ""
var build_preview_blocked := false
var preview_touch_site: Dictionary = {}
var preview_cursor:=Vector2.ZERO
var preview_has_materials:=true

func clear_building_preview() -> void:
	if is_instance_valid(detail_root) and detail_root.has_node("WallOverlay") and selected_building_index<0:detail_root.get_node("WallOverlay").clear()
	if is_instance_valid(preview_entrance):preview_entrance.queue_free()
	preview_entrance=null
	if is_instance_valid(preview_entrance_label):preview_entrance_label.queue_free()
	preview_entrance_label=null
	build_preview_note="";build_preview_blocked=false
	preview_touch_site.clear()
	preview_site_cache.clear()
	if is_instance_valid(building_preview):building_preview.queue_free()
	building_preview=null;building_preview_type="";building_preview_error=""

func cancel_build_placement() -> void:
	if is_instance_valid(town_tool):town_tool.cancel()
	offer_draft = {}
	custom_plot_vertices=PackedVector2Array()
	custom_plot_draw_key.clear()
	if is_instance_valid(custom_plot_line):custom_plot_line.queue_free()
	custom_plot_line=null
	build_placement_mode=false;field_drag_start=null;house_gate_anchor=null;house_yard_depth=0.;wall_stroke=[];clear_wall_preview()
	wall_interior_flipped=false
	preview_has_materials=true
	if is_instance_valid(field_preview):field_preview.queue_free()
	field_preview=null;clear_building_preview()

func rotate_build_preview(screen: Vector2,direction: int) -> void:
	if not build_placement_mode or not detail_mode or drawing_custom_plot():return
	var initial:=float(building_preview.get_meta("placement_yaw",building_preview.rotation.y)) if is_instance_valid(building_preview) else 0.0
	var current: float=initial if build_angle==null else float(build_angle)
	build_angle=fposmod(current+deg_to_rad(2.0)*direction,TAU)
	if not wall_stroke.is_empty():show_wall_preview(wall_points_rotated(wall_stroke))
	elif field_drag_start!=null:update_field_preview(screen)
	else:update_building_preview(screen)
	if build_preview_note.is_empty():
		update_status("Rotation: %d° · Ctrl + mouse wheel changes the angle." % roundi(rad_to_deg(float(build_angle))))

func tint_building_preview(node: Node,material: Material) -> void:
	if node is MeshInstance3D:node.material_override=material
	for child in node.get_children():tint_building_preview(child,material)

func refresh_preview_materials(affordable: bool) -> void:
	if preview_has_materials==affordable:return
	preview_has_materials=affordable
	preview_site_cache.clear()
	if is_instance_valid(field_preview):update_field_preview(preview_cursor)
	elif not wall_stroke.is_empty():show_wall_preview(wall_points_rotated(wall_stroke))
	elif is_instance_valid(building_preview) or is_instance_valid(wall_preview):update_building_preview(preview_cursor)

func refresh_active_build_preview() -> void:
	if not build_placement_mode or not detail_mode or menu_open or settler_mode or not is_instance_valid(building_preview) or not building_preview.visible or preview_site_cache.is_empty():
		return
	var city:=current_build_context()
	if city.is_empty():return
	var nav: LocalNavigation=ensure_city_runtime(city).nav
	# Do not leave a stale green path over a freshly blocked walk. Trail
	# fading is slower than construction; recheck it on a coarser clock.
	if int(preview_site_cache.get("nav_revision",-1))!=nav.revision or absf(nav.trail_time-float(preview_site_cache.get("trail_time",0.0)))>=5.0 or int(preview_site_cache.get("terrain_revision",-1))!=int(game.get("terrainRevision",0)):
		update_building_preview(preview_cursor)

# The same checks and snapped position are used by both the ghost and placement.
func city_build_error(city: Dictionary, type: String) -> String:
	var county_error := district_county_rule(city, type)
	if not county_error.is_empty():
		return county_error
	var districts := district_buildings(city) if city.has("districtOf") else []
	# A station in the centre can rely on the same county workshops as
	# one on an adjacent urban tile. Ownership and site rules still apply.
	if type in ["railstation","airfield"] and not city.has("districtOf"):
		districts=BridgeRules.Rail.owned_works(city)
	var coast:=is_coast(int(city.c),int(city.r))
	if type=="dock" and not coast:
		for sample in detail_visual_for(int(city.c),int(city.r)):
			if sample.z<0.0 and sample.w<0.0:coast=true;break
	return CityRules.urban_rule(game, city, city_cell_data(city), type, coast, city_has_river(city), districts)

# Reuse the same surveyed title when the ruler finances a rental house.
# A family listing can only be withdrawn after the build succeeds.
func rental_plot_at(city:Dictionary,point:Vector2)->Dictionary:
	if house_mode!=0 or int(game.ages[city.team])<1:return {}
	for lot:Dictionary in city.get("landOffers",[]):
		if lot.type=="house" and lot.get("streetHome",false) and Geometry2D.is_point_in_polygon(point,LandMarket.polygon(lot)):return lot
	var parent:=FamilyBudget.parent_of(game,city)
	var runtime:=ensure_city_runtime(city)
	# Mouse movement can sample the same district many times between
	# simulation ticks. Occupancy, payment and access are verified on click.
	var tick:=[game.time,game.ages[city.team],runtime.nav.revision,city.get("landRevision",0),game.get("terrainRevision",0)]
	if runtime.get("rentalSurveyTick")!=tick or not runtime.has("urbanTitleSurvey"):
		var layout:=CityLayout.context(parent,int(game.ages[city.team]))
		urban_titles(parent,city,runtime,layout)
		runtime.rentalSurveyTick=tick
	var cell:=Vector2i((point/preload("res://scripts/urban_blocks.gd").CELL).floor())
	for lot:Dictionary in runtime.urbanTitleSurvey.index.get(cell,[]):
		if Geometry2D.is_point_in_polygon(point,LandMarket.polygon(lot)):return lot
	return {}

func building_site_check(city: Dictionary,type: String,requested: Vector2, offer: Dictionary = {}, family: String = "", ruler_funded:=false) -> Dictionary:
	var rotation: Variant = build_angle if offer.is_empty() else offer.angle
	var mode_index := house_mode if offer.is_empty() else 0
	var parent_city := FamilyBudget.parent_of(game,city)
	var physical: Array = DistrictContexts.physical_buildings(parent_city,city) if city.has("districtOf") or not parent_city.get("districts",{}).is_empty() else city.economy.buildings

	if not offer.is_empty() and preload("res://scripts/fortress_frontage.gd").blocks_passage(LandMarket.polygon(offer),physical):
		return {"error":"Keep the gate, tower door and wall stairs reachable from the street.","point":requested}
	var attachment:=WallDraw.gate_site(type,requested,physical,int(city.team)) if type in FortProfile.GATES else WallDraw.tower_site(type,requested,physical,int(city.team))
	if not attachment.is_empty():
		requested=attachment.point
		for neighbor:Dictionary in physical:
			if neighbor.type=="hall" and int(neighbor.get("team",-1))==int(city.team):
				var attached:Dictionary={"x":requested.x,"z":requested.y,"wallAngleV175":attachment.angle}
				WallDraw.face_interior(attached,WallDraw.point(neighbor),false)
				attachment.angle=attached.wallAngleV175
				break
		if rotation!=null and cos(float(rotation)-float(attachment.angle))<0.:attachment.angle+=PI
	if city_created and active_city_index>=0 and active_city_index<game.cities.size():
		var parent:Dictionary=parent_city
		var offset:=Vector2((int(city.c)-int(parent.c))*225.0,(int(city.r)-int(parent.r))*195.0)
		if OuterRingSurvey.blocks_future_wall(parent,requested,type,offset):return {"error":"The planned town wall corridor must stay free of buildings.","point":requested}
	var error := city_build_error(city, type)
	if not error.is_empty():return {"error":error,"point":requested}
	if type=="bridge":
		var check:=BridgeRules.preview(city,grid[int(city.r)*Grid.COLS+int(city.c)],rotation)
		if check.has("error"):check.point=Vector2.ZERO;return check
		if bridge_worksite(city)==null:return {"error":"The builder cannot reach the riverbank.","point":Vector2.ZERO}
		return check
	if not DetailTerrainScript.contains_local(requested):
		return {"error":"Open this map tile to build there.","point":requested}
	var runtime:=ensure_city_runtime(city)
	var nav: LocalNavigation=runtime.nav
	var passable:=func(x,z,_team):return build_ground(runtime,x,z)
	for existing in city.economy.buildings:
		if existing.type=="field" and not (type=="house" and mode_index==0 and house_designer_id(type,city)!="house") and float(existing.get("hp",0))>0 and FarmingRules.field_contains(existing,{"x":requested.x,"z":requested.y},17 if type=="market" else 6):
			return {"error":"The building does not fit on the field. Choose a spot beside the field.","point":requested}
	var house_choice: Dictionary = {}
	if type=="house" and mode_index!=HouseSites.MANUAL:
		var id := house_designer_id(type,city)
		var mode := mode_index
		var approaches: Array=[]
		if rotation==null and type=="house":
			var frontage: Dictionary=runtime.get("houseFrontage",{})
			if frontage.is_empty() or float(game.time)-float(frontage.time)>=5.0:
				frontage={"time":float(game.time),"streets":TownStreets.worn_index(nav,float(game.time))}
				runtime.houseFrontage=frontage
			approaches=AIHousing.frontage_yaws(requested,city.economy.buildings,frontage.streets)
		if mode==0 and (id!="house" or not offer.is_empty()):
			var stock:Dictionary=city.economy.realms[city.team].resources
			var parent:=FamilyBudget.parent_of(game,city)
			if not ruler_funded and family.is_empty() and not offer.is_empty():family=FamilyBudget.sponsor(parent)
			var wallet:Dictionary=parent.get("familyAccounts",{}).get(family,{}) if not offer.is_empty() else {}
			if ruler_funded:wallet={"gold":stock.get("gold",0.)}
			var age:=int(game.ages[city.team])
			var custom:=offer.has("outline")
			var angles:Array=AIHousing.frontage_yaws(requested,city.economy.buildings,TownStreets.worn_index(nav,float(game.time))) if custom else [float(rotation)] if rotation!=null else approaches
			if custom and rotation!=null and not is_zero_approx(float(rotation)):angles.push_front(float(rotation))
			var street_home:bool=offer.get("streetHome",false)
			var yard_context:=HouseSites.FreeLot.setting(city,requested,offer)
			if street_home:angles=[float(offer.angle)]
			var prestige_lot:bool=not offer.is_empty() and (minf(offer.width,offer.depth)>=30. or (age in [1,2] and street_home and offer.width>=16. and offer.depth>=8.9))
			var shapes:Array=[0] if age==0 and street_home else FamilyBudget.shapes(age,wallet,stock,prestige_lot,street_home)
			house_choice={}
			# Select the household's structural material before fitting the
			# frontage. Optional upper rooms and enclosure are priced only
			# after a viable plot has been found, as before.
			var shell_quotes:Dictionary={}
			var frontages:Dictionary={}
			var house_climate:=building_climate(city) if age>0 else "temperate"
			if age>0 and (street_home or custom):
				for shape:int in shapes:
					var shell:=FamilyBudget.quote(age,shape,stock,wallet,{},street_home)
					shell_quotes[shape]=shell
					var draft:=HouseSites.design(id,shape,HouseSites.recipe(stock))
					FamilyBudget.apply_finish(draft,shell)
					var budget:=maxf(float(shell.fee),FamilyBudget.savings(wallet))
					frontages[shape]=RegionalArchitecture.quote(type,age,draft,shell.cost,stock,house_climate,budget,FamilyBudget.VALUE).design.wallStyle
			if street_home and age>=1:
				# Town houses stand on the street line of their plot.
				# Join a neighbour already standing on the shared boundary.
				var party:=preload("res://scripts/residential_growth.gd").lean_side(offer,physical,float(offer.get("partyHand",0.)))
				house_choice=HouseSites.fit_automatic(id,requested,angles,nav,physical,runtime.heights,stock,shapes,runtime.visual,float(offer.get("yardDepth",4.)),false,Callable(),Callable(),LandMarket.polygon(offer),false,true,true,party,str(offer.get("urbanZone","residential")),bool(offer.get("denseRow",false)),yard_context,frontages)
				if party!=0. and house_choice.has("error"):
					house_choice=HouseSites.fit_automatic(id,requested,angles,nav,physical,runtime.heights,stock,shapes,runtime.visual,float(offer.get("yardDepth",4.)),false,Callable(),Callable(),LandMarket.polygon(offer),false,true,true,0.,str(offer.get("urbanZone","residential")),bool(offer.get("denseRow",false)),yard_context,frontages)
			if house_choice.is_empty() or house_choice.has("error"):
				house_choice=HouseSites.fit_automatic(id,requested,angles,nav,physical,runtime.heights,stock,shapes,runtime.visual,house_yard_depth if offer.is_empty() else float(offer.get("yardDepth",0.)),offer.is_empty(),Callable(),Callable(),LandMarket.polygon(offer) if custom or street_home else PackedVector2Array(),custom,street_home,false,0.,"residential" if age>0 and custom else "",false,yard_context,frontages)
			if not house_choice.has("error"):
				requested=house_choice.point
				house_choice.family=family
				house_choice.quote=shell_quotes[house_choice.shape] if shell_quotes.has(house_choice.shape) else FamilyBudget.quote(age,house_choice.shape,stock,wallet,{},street_home)
				var area_ratio:=float(house_choice.design.get("denseRowAreaRatio",1.))
				if area_ratio>1.01:
					for good:String in house_choice.quote.cost:
						house_choice.quote.cost[good]=ceilf(float(house_choice.quote.cost[good])*area_ratio)
					house_choice.quote.fee=FamilyBudget.price(house_choice.quote.cost)
				if house_choice.design.get("streetStorey",false):
					# The upper floor needs more timber, boards and wall material.
					var storey:Dictionary=house_choice.quote.cost.duplicate()
					for good:String in house_choice.quote.cost:storey[good]=float(storey[good])+ceilf(float(house_choice.quote.cost[good])*HouseSites.UPPER_SHARE)
					if FamilyBudget.savings(wallet)>=FamilyBudget.price(storey) and Economy.can_afford(stock,storey):
						house_choice.quote.cost=storey
						house_choice.quote.fee=FamilyBudget.price(storey)
						house_choice.quote.label+=" · "+said("upper storey")
					else:
						house_choice.design.erase("upper")
						house_choice.design.erase("streetStorey")
				if street_home and age>=1:
					var multifamily:=preload("res://scripts/multifamily_housing.gd").offer(game,parent,requested,int(house_choice.shape),house_choice.design,house_choice.quote,stock,wallet)
					house_choice.design.yardEnclosureV1="walled" if not multifamily and FamilyBudget.add_courtyard_wall(house_choice.quote,stock,wallet,house_choice.design) else "open"
				FamilyBudget.apply_finish(house_choice.design,house_choice.quote)
				if age>0:
					var regional:=RegionalArchitecture.quote(type,age,house_choice.design,house_choice.quote.cost,stock,house_climate,maxf(float(house_choice.quote.fee),FamilyBudget.savings(wallet)),FamilyBudget.VALUE)
					house_choice.design=regional.design
					house_choice.quote.cost=regional.cost
					house_choice.quote.fee=FamilyBudget.price(regional.cost)
				# Never a masonry storey on a lighter ground floor.
				var settled:=preload("res://scripts/storey_materials.gd").settle(house_choice.design,house_choice.quote,stock,FamilyBudget.savings(wallet),Callable(FamilyBudget,"price"),Callable(Economy,"can_afford"))
				if not settled.is_empty():HouseSites.Sections.fit_cover(house_choice.design,DetailView.Period.age_of(id),house_climate)
		elif mode in [1,2,3] and id!="house" and not Proportions.fresh("house",DetailView.Period.age_of(id)).is_empty():
			var selected_yaws:Array=[float(rotation)] if rotation!=null else approaches
			var chosen_band:int=[0,2,4][mode-1]
			var parcel:=LandMarket.polygon(offer) if not offer.is_empty() else PackedVector2Array()
			house_choice=HouseSites.fit_automatic(id,requested,selected_yaws,nav,physical,runtime.heights,
				city.economy.realms[city.team].resources,[mode-1],runtime.visual,house_yard_depth,false,
				Callable(),Callable(),parcel,true,false,false,0.,"",false,HouseSites.FreeLot.setting(city,requested,offer),{},chosen_band)
			if house_choice.has("design"):
				HouseSites.Sections.fit_cover(house_choice.design,DetailView.Period.age_of(id),building_climate(city))
		else:
			house_choice = HouseSites.choose(id,mode,requested,rotation,int(game.seed),nav,city.economy.buildings,runtime.heights,city.economy.realms[city.team].resources,runtime.visual,approaches)
			# Preset houses use the same roof in the ghost and the finished building.
			if type=="house" and id!="house":
				var material:=HouseSites.recipe(city.economy.realms[city.team].resources)
				house_choice.design=HouseSites.design(id,int(house_choice.shape),material)
				HouseSites.Sections.fit_cover(house_choice.design,DetailView.Period.age_of(id),building_climate(city))
		if house_choice.has("error"):return {"point":requested,"error":house_choice.error,"house":house_choice}
	var target:=requested;var coast: Dictionary={};var deposit_id: int=-1
	if type in ["fisher","harbor","dock"]:
		coast=shore_placement(city,type,target,runtime.heights,float(rotation) if rotation!=null else 0.0)
		if coast.has("error"):return {"error":coast.error,"point":requested}
		target=Vector2(coast.p.x,coast.p.z)
	if type in ["harborcrane","lighthouse"]:
		var chart:Array=harbor_lines().soundings(city)
		coast=HarborBuilder.Rules.site(type,target,chart[0],chart[1],city.economy.buildings)
		if coast.has("error"):return {"error":coast.error,"point":requested}
		if chart[2].call(coast.p.x,coast.p.z) or chart[2].call(coast.landEntry.x,coast.landEntry.z):return {"error":"The shore is too steep here.","point":requested}
		target=Vector2(coast.p.x,coast.p.z)
	if MineralSites.TYPES.has(type):
		var deposit:=MineralSites.placement(city.world,type,{"x":target.x,"z":target.y},city.economy.buildings)
		if deposit.has("error"):return {"error":deposit.error,"point":target}
		target=Vector2(deposit.p.x,deposit.p.z);deposit_id=int(deposit.depositId)
	var shape:=int(house_choice.get("shape",-1))
	var site_age:=int(game.ages[int(city.team)])
	var design:Dictionary={}
	var needs_plan:=type not in FortProfile.TYPES and type not in ["field","bridge","dock","harborcrane","lighthouse","standing_stones","great_fountain","triumphal_arch"]
	if needs_plan:
		design=offer.get("design",{}) if not offer.is_empty() else game.get("houseDesignTemplatesV354",{}).get(type,{})
		if house_choice.has("design"):design=house_choice.design
		elif type=="house" and shape>=0:design=HouseSites.design(house_designer_id(type,city),shape,0)
		if design.is_empty():design=Proportions.fresh(type,site_age)
		if not offer.is_empty() and type not in ["house","harbor","fisher"] and not MineralSites.TYPES.has(type):
			target=LandMarket.workyard_origin(offer,design,target)
	if type in FortProfile.TOWERS and is_coast(int(city.c),int(city.r)):
		var tower:={"type":type,"x":target.x,"z":target.y,"woodFortTierV1757":tower_tier,"wallAngleV175":attachment.get("angle",float(rotation) if rotation!=null else 0.)}
		var ground:=func(x,z):return DetailTerrainScript.visual_rendered_height(runtime.heights,runtime.visual,x,z)
		var allowed:=func(p):return (runtime.river==null or runtime.river.passable(p.x,p.y)) and not cliff_ground.blocks(Grid.center(city.c,city.r)+p/Vector2(4.5,3.9))
		var origin:Variant=null
		for source:Dictionary in city.economy.buildings:
			if source.type=="hall" and not source.get("virtual",false):origin=nav.nearest(LocalNav.door(source),4);break
		coast=SeaDefense.tower(tower,ground,allowed,nav,origin)
		if coast.has("error"):return {"error":coast.error,"point":target}
		if coast.has("seaFooting"):passable=func(x,z,_team):return Vector2(x,z).is_equal_approx(target)
	if not coast.has("seaFooting") and not coast.has("shoreAngle") and not design.has("proportionsV1"):
		var angle:=float(attachment.get("angle",house_choice.get("yaw",float(rotation) if rotation!=null else 0.0)))
		var c:=cos(angle);var s:=sin(angle);var levels: Array=[]
		var xs: Array=[-10.0,0.0,10.0] if type=="market" else [-3.0,0.0,3.0]
		var zs: Array=[-9.0,0.0,9.0] if type=="market" else [-2.8,0.0,2.8]
		if type in FortProfile.TOWERS:
			var radius:=FortProfile.tower_radius({"type":type,"woodFortTierV1757":tower_tier})
			xs=[-radius,0.,radius];zs=xs
		var cultural_site:=type in ["story_circle","theater"]
		if cultural_site:
			xs=[-3.50,0.,3.50] if type=="story_circle" else [-5.20,0.,5.20]
			zs=[-3.20,0.,3.20] if type=="story_circle" else [-5.98,0.,5.0]
		for dx in xs:
			for dz in zs:
				var x: float=target.x+dx*c+dz*s;var z: float=target.y-dx*s+dz*c
				if not DetailTerrainScript.contains_local(Vector2(x,z)):return {"error":"The whole building must fit on the open map tile.","point":target}
				if not passable.call(x,z,city.team):return {"error":"There is water or an impassable strip of bank under the building.","point":target}
				if cultural_site or (dx!=0 and dz!=0):levels.append(DetailTerrainScript.visual_sample(runtime.visual,x,z).z)
		if float(levels.max())-float(levels.min())>(0.75 if cultural_site else 1.8):return {"error":"The ground is too steep for the building.","point":target}
	var candidate: Dictionary={"type":type,"x":target.x,"z":target.y,"team":city.team}
	if type=="watchtower":candidate.woodFortTierV1757=tower_tier
	if not house_choice.is_empty():candidate.buildingRotationV228=house_choice.yaw
	if house_choice.has("gate"):candidate.accessEntry={"x":house_choice.gate.x,"z":house_choice.gate.y}
	if not attachment.is_empty():candidate.buildingRotationV228=attachment.angle
	if coast.has("seaFooting"):candidate.merge(coast,true)
	if coast.has("landEntry"):candidate.landEntry=coast.landEntry
	if attachment.is_empty() and rotation!=null and type not in ["dock","harborcrane","lighthouse"] and not offer.has("outline"):candidate.buildingRotationV228=float(rotation);candidate.freeRotationV243=true
	elif coast.has("shoreAngle"):candidate.shoreAngle=coast.get("shoreAngle",0.0)
	if coast.has("landEntry"):
		var hall: Dictionary={}
		for building in city.economy.buildings:
			if building.type=="hall" and not building.get("virtual",false) and float(building.get("hp",0))>0:hall=building;break
		var to: Variant=nav.nearest(coast.landEntry,3) if hall.is_empty() else nav.nearest_reachable(LocalNav.door(hall),coast.landEntry,3)
		if to==null:return {"error":"The landward end of the jetty needs a passable road.","point":target}
		coast.landEntry=to
		candidate.landEntry=to
	if offer.has("shellScale"):candidate.shellScale=offer.shellScale
	if not DetailView.saved_design_id(type,design).is_empty():
		candidate.houseDesignV354=design
		if design.has("proportionsV1") and coast.is_empty():
			var reason:=site_ground_error(candidate,runtime)
			if not reason.is_empty():return {"error":reason,"point":target,"preview_candidate":candidate}
	var footprint: Variant=LocalNav.clearance(candidate)
	if footprint!=null:
		for other in physical:
			if other.get("virtual",false) or float(other.get("hp",0))<=0:continue
			if WallDraw.shares_wall(candidate,other) or HarborBuilder.Rules.shares(candidate,other):continue
			if type in FortProfile.GATES and not attachment.is_empty() and other.type in FortProfile.WALLS:
				if WallDraw.gate_joins_flank(candidate,other):continue
				if not WallDraw.tower_intersects_wall(candidate,other,Vector2(FortProfile.span(candidate)*.5+.25,2.2)):continue
			if type in FortProfile.TOWERS and other.type in FortProfile.WALLS:
				var unrotated:=candidate.duplicate();unrotated.erase("buildingRotationV228")
				var half:Dictionary=LocalNav.clearance(unrotated)
				if not WallDraw.tower_intersects_wall(candidate,other,Vector2(FortProfile.tower_radius(candidate),half.rz)):continue
			if other.type in FortProfile.WALLS and FortProfile.uses_model(other) and house_choice.has("parcel"):
				if Geometry2D.intersect_polygons(house_choice.parcel,LandMarket.footprint(other,int(game.ages[city.team]))).is_empty():continue
			var existing: Variant=LocalNav.clearance(other)
			if existing==null:continue
			var close_houses: bool=type=="house" and other.type=="house"
			# Separate surveyed titles can abut at any bearing. Exact roof and
			# parcel tests below still apply to both houses.
			if close_houses and offer.get("streetHome",false) and other.get("streetHome",false) and other.has("retainedLot"):continue
			var factor:=0.85 if close_houses else 0.95;var margin:=0.0 if close_houses else 0.3
			if absf(float(other.x)-target.x)<(float(existing.rx)+float(footprint.rx))*factor+margin and absf(float(other.z)-target.y)<(float(existing.rz)+float(footprint.rz))*factor+margin:
				return {"error":"Another structure is too close. Leave room between structures.","point":target,
					"preview_obstacle":{"type":other.type,"centre":Vector2(other.x,other.z),"extent":Vector2(existing.rx,existing.rz)}}
	if type in ["dock","harborcrane","lighthouse"]:passable=func(_x,_z,_team):return true
	if needs_plan and not UrbanParcels.available(candidate,site_age,UrbanParcels.index(physical,site_age)):
		return {"error":"The building's roof or wall would reach the neighbouring building.","point":target,"preview_candidate":candidate}
	if type not in FortProfile.TYPES and preload("res://scripts/fortress_frontage.gd").blocks_passage(LandMarket.footprint(candidate,int(game.ages[city.team])),physical):
		return {"error":"Keep the gate, tower door and wall stairs clear.","point":target}
	if type in FortProfile.TOWERS+FortProfile.GATES:
		var approach:=preload("res://scripts/fortress_frontage.gd").passage(candidate)
		if LandMarket.intersects_offers(city,approach,offer):
			return {"error":"The fortification's entrance would reach a reserved plot.","point":target}
		for other:Dictionary in physical:
			if other.get("hp",0)<=0 or other.get("virtual",false) or other.type in FortProfile.TYPES:continue
			if not Geometry2D.intersect_polygons(approach,LandMarket.footprint(other,int(game.ages[city.team]))).is_empty():
				return {"error":"There is no room for public passage in front of the fortification's entrance.","point":target}
	if type=="house" and house_choice.has("parcel") and not nav.preserves_tower_paths(LandMarket.polygon(offer) if not offer.is_empty() else house_choice.parcel,city.economy.buildings):
		return {"error":"The yard would block access to a tower or wall stairs.","point":target}
	if HouseSites.overlaps_private(candidate,physical):return {"error":"The structure would reach a family's plot.","point":target}
	if not PublicSpaces.C.entries(city).is_empty() and PublicSpaces.conflicts(city,LandMarket.footprint(candidate,int(game.ages[city.team]))):return {"error":said(PublicSpaces.KEEP_CLEAR),"point":target}
	if not city.get("landOffers",[]).is_empty() and LandMarket.intersects_offers(city,LandMarket.footprint(candidate,int(game.ages[city.team])),offer):
		return {"error":"This land is reserved for a plot.","point":target}
	if not offer.is_empty() and not Geometry2D.clip_polygons(LandMarket.footprint(candidate,int(game.ages[city.team])),LandMarket.polygon(offer)).is_empty():
		return {"error":"The building does not fit on the plot.","point":target}
	var site_cost:Dictionary=house_choice.quote.cost if house_choice.has("quote") else offer.get("cost",placement_cost(city,type,shape))
	var missing := BuildFeedback.shortage(city.economy.realms[city.team].resources, site_cost)
	if not missing.is_empty():
		return {"error":"Missing: " + BuildFeedback.format(missing), "point":target, "coast":coast, "deposit_id":deposit_id, "attachment":attachment,"house":house_choice,"preview_candidate":candidate}
	var result:=Economy.build_rule(placement_economy(city),city.team,type,target,passable,func(x,z,t,_team):return city_site_clear(city,x,z,t),true,site_cost,attachment.get("angle"))
	if not result.has("error") and type=="house" and candidate.has("accessEntry") and not nav.can_supply_home(candidate.accessEntry,city.economy.buildings):
		result={"error":said("Builders need a route from the town hall or a warehouse to this plot.")}
	if not result.has("error") and not nav.preserves_access(candidate,city.economy.buildings,city.world.get("workers",{}),city.economy.get("cargo",[])):
		result={"error":"The building would block an entrance or a worker's way back. Leave a passage between the houses."}
	result.house=house_choice;result.point=target;result.coast=coast;result.deposit_id=deposit_id;result.attachment=attachment
	result.preview_candidate=candidate
	if type not in FortProfile.TYPES and not result.has("error"):result.entrance=LocalNav.door(candidate)
	return result

func update_building_preview(screen: Vector2) -> void:
	if not city_created or settler_mode or not is_instance_valid(detail_root) or build_select.item_count==0:return
	preview_cursor=screen
	var type: String=build_select.get_item_metadata(build_select.selected)
	if drawing_custom_plot():
		build_preview_note=""
		var plot_cursor:Variant=detail_point(screen)
		draw_custom_plot(Vector2(roundf(plot_cursor.x),roundf(plot_cursor.z)) if plot_cursor!=null else null)
		return
	if not offer_draft.is_empty():
		build_preview_note=""
		var cursor:Variant=detail_point(screen)
		if cursor!=null:preview_offer(Vector2(roundf(cursor.x),roundf(cursor.z)))
		return
	if type=="field":clear_building_preview();return
	var hit: Variant=detail_point(screen)
	if hit==null:
		if is_instance_valid(building_preview):building_preview.hide()
		if is_instance_valid(preview_entrance):preview_entrance.hide()
		if is_instance_valid(preview_entrance_label):preview_entrance_label.hide()
		build_preview_note=tr("Point at the terrain to preview a site.")
		build_preview_blocked=true
		return
	if wall_drawing_active():
		clear_building_preview()
		show_wall_preview(single_wall_points(Vector2(hit.x,hit.z)))
		return
	var city: Dictionary=current_build_context()
	var requested:=Vector2(hit.x,hit.z)
	if not DetailTerrainScript.contains_local(requested) and house_gate_anchor==null:
		var delta:=Vector2i(((requested+Vector2(112.5,97.5))/Vector2(225.,195.)).floor())
		var reason:=build_tile_error((selected if detail_inspection else player)+delta)
		clear_building_preview()
		build_preview_blocked=not reason.is_empty()
		build_preview_note=reason if build_preview_blocked else tr("Select this tile to preview the building here.")
		return
	if type=="house" and house_mode==0 and house_designer_id(type,city)!="house":requested=house_gate_anchor if house_gate_anchor!=null else Vector2(hit.x,hit.z)
	var material_index := HouseSites.recipe(city.economy.realms[city.team].resources) if type=="house" and house_mode!=HouseSites.MANUAL else -1
	var preferred := HouseSites.preferred_roman(house_mode,city.economy.realms[city.team].resources) if material_index>=0 else -1
	var rental:=rental_plot_at(city,requested) if type=="house" else {}
	if not rental.is_empty():requested=Vector2(rental.x,rental.z)
	var nav: LocalNavigation=ensure_city_runtime(city).nav
	var site_key := [rental.get("outline",[]),city.get("landRevision",0),city.id, city.c, city.r, type, requested, build_angle, tower_tier, house_mode, house_yard_depth, material_index, preferred, nav.revision, int(game.ages[city.team]), int(game.get("terrainRevision",0))]
	var now := Time.get_ticks_msec()
	if preview_site_cache.get("key") != site_key or now >= int(preview_site_cache.get("expires", 0)):
		preview_site_cache = {"key":site_key, "expires":now+180, "nav_revision":nav.revision, "trail_time":nav.trail_time,
			"terrain_revision":int(game.get("terrainRevision",0)), "check":building_site_check(city,type,requested,rental,"",true)}
	var check: Dictionary = preview_site_cache.check
	var house: Dictionary = check.get("house",{})
	var shape := int(house.get("shape",preferred)) if material_index>=0 else -1
	var age := DetailView.Period.campaign_age(game,int(city.team))
	var checked_plan:Dictionary=check.get("preview_candidate",{}).get("houseDesignV354",{})
	var model_key := [type,age,shape,material_index,tower_tier,hash(house.get("design",{})),hash(checked_plan)]
	if not is_instance_valid(building_preview) or building_preview.get_meta("model_key",[])!=model_key:
		if is_instance_valid(building_preview):building_preview.queue_free()
		var design: Dictionary = house.design if house.has("design") else HouseSites.design(house_designer_id(type,city),shape,material_index) if material_index>=0 else game.get("houseDesignTemplatesV354",{}).get(type,{})
		if not checked_plan.is_empty():design=checked_plan
		if design.is_empty():design=Proportions.fresh(type,age)
		if type=="watchtower" and tower_tier==FortProfile.TIMBER_SMALL:design={}
		building_preview=detail_root.create_designed_building(type,age,design,tower_tier if type=="watchtower" else 1,0,type in ["harbor","fisher"])
		if building_preview==null:return
		building_preview_type=type;detail_root.add_child(building_preview)
		building_preview.set_meta("model_key",model_key)
		building_preview.set_meta("preview_plan",detail_root.placed_design(building_preview,design))
	var point: Vector2=check.point
	var coast: Dictionary=check.get("coast",{})
	var ground: float=DetailTerrainScript.detail_height(city_heights,point.x,point.y)
	var elevation: float=detail_root.display_height(point.x,point.y)
	if coast.has("baseY"):elevation=elevation+float(coast.baseY)-ground if coast.get("riverBankV276",false) else float(coast.baseY)
	building_preview.position=Vector3(point.x,elevation+0.12,point.y)
	building_preview.show()
	var placement_yaw:=float(build_angle) if build_angle!=null and type not in ["dock","harborcrane","lighthouse"] else float(coast.get("shoreAngle",0.0))
	if house.has("yaw"):placement_yaw=house.yaw
	if not check.get("attachment",{}).is_empty():placement_yaw=check.attachment.angle
	building_preview.set_meta("placement_yaw",placement_yaw)
	building_preview.rotation.y=placement_yaw+float(building_preview.get_meta("coast_art_yaw",0.0)) if coast.has("shoreAngle") else placement_yaw
	if not coast.has("baseY") and building_preview.has_meta("preview_plan"):
		var footing_pose:=[point,elevation,placement_yaw,game.get("terrainRevision",0)]
		if building_preview.get_meta("footing_pose",[])!=footing_pose:
			building_preview.position.y=elevation
			DetailView.Foundation.fit(building_preview,building_preview.get_meta("preview_plan"),detail_root.display_height,detail_root.foundation_sites)
			detail_root.conform_designed_yard(building_preview)
			var support:=building_preview.get_node_or_null("HouseFoundation") as MeshInstance3D
			if support!=null and building_preview.has_meta("preview_material"):
				support.material_override=building_preview.get_meta("preview_material")
			building_preview.set_meta("footing_pose",footing_pose)
			building_preview.set_meta("footing_level",building_preview.position.y)
		building_preview.position.y=float(building_preview.get_meta("footing_level"))+.12
	var error: String=check.get("error","")
	if error!=building_preview_error or not building_preview.has_meta("preview_material"):
		building_preview_error=error
		var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.albedo_color=Color(0.75,0.3,0.24,0.56) if not error.is_empty() else Color(0.48,0.78,0.36,0.56)
		tint_building_preview(building_preview,material);building_preview.set_meta("preview_material",material)
	update_placement_guide(check,nav,type,point,placement_yaw,error)
	if WallReport.reach(type)>0.:wall_overlay().show_for(point,WallReport.reach(type),false,wall_report(city).openings if type in FortProfile.TYPES else [])
	build_preview_blocked=not error.is_empty()
	if build_preview_blocked:
		build_preview_note=tr(error)
		if check.has("preview_obstacle"):
			var blocked_kind:=str(check.preview_obstacle.type)
			var blocked_name:=str(Economy.DATA.data.buildings.get(blocked_kind,{}).get("name",blocked_kind))
			build_preview_note=tr("Too close to %s. Leave space between the buildings.")%tr(blocked_name)
	elif type=="bridge":
		build_preview_note=tr("Bridge site ready.")
	else:
		var link: Dictionary=check.get("preview_route",{})
		if not link.get("approachable",false):
			build_preview_note=tr("Site ready. No walkable approach to this entrance.")
		elif not link.path.is_empty():
			build_preview_note=tr("Site ready. Walkable connection to street: %d m.")%roundi(float(link.distance))
		else:
			build_preview_note=tr("Site ready. No reachable street within %d m.")%PlacementGuide.ROAD_RANGE
	if not build_preview_blocked:
		var size_note:=""
		if checked_plan.has("proportionsV1"):
			size_note=" · %.1f × %.1f m"%[checked_plan.extentX*2.,checked_plan.extentZ*2.]
			if checked_plan.proportionsV1.has("area"):size_note+=" · %.1f m²"%float(checked_plan.proportionsV1.area)
		build_preview_note = "%s%s · %s"%[tr(str(Economy.DATA.data.buildings[type].name)),size_note,build_preview_note]
		if not preview_touch_site.is_empty():
			build_preview_note += " " + tr("Tap this spot again to build.")
		elif build_angle!=null and type not in ["bridge","dock","harborcrane","lighthouse"] and not house.has("quote"):
			build_preview_note += " " + tr("Rotation: %d°.")%(roundi(fposmod(rad_to_deg(placement_yaw),360.0))%360)
		if house.has("quote"):
			build_preview_note += "\n" + tr("%s · %.0f m² · %s · %.0f gold.")%[HouseSites.ROMAN_NAMES[int(house.shape)+1],float(house.design.lotArea),tr(str(house.quote.label)),float(house.quote.fee)]
	if build_preview_note!=str(status.get_meta("message","")):
		update_status(build_preview_note,false)

func update_placement_guide(check: Dictionary,nav: LocalNavigation,type: String,point: Vector2,yaw: float,error: String) -> void:
	if type=="bridge" or not DetailTerrainScript.contains_local(point):
		if is_instance_valid(preview_entrance):preview_entrance.hide()
		if is_instance_valid(preview_entrance_label):preview_entrance_label.hide()
		return
	var candidate: Dictionary=check.get("preview_candidate",{})
	if candidate.is_empty():
		# Early errors still show the orientation of the proposed ghost.
		candidate={"type":type,"x":point.x,"z":point.y,"buildingRotationV228":yaw}
		if type=="watchtower":candidate.woodFortTierV1757=tower_tier
		var house: Dictionary=check.get("house",{})
		if house.has("gate"):candidate.accessEntry={"x":house.gate.x,"z":house.gate.y}
	var entry := PlacementGuide.doorway(candidate,yaw)
	var door: Vector2=entry.door
	var front: Vector2=entry.front
	if not DetailTerrainScript.contains_local(door):
		if is_instance_valid(preview_entrance):preview_entrance.hide()
		if is_instance_valid(preview_entrance_label):preview_entrance_label.hide()
		return
	var path := PackedVector2Array()
	if error.is_empty():
		if not check.has("preview_route"):
			check.preview_route=PlacementGuide.connect_street(nav,candidate,door,front,detail_root.street_fields)
		path=check.preview_route.path
	if not is_instance_valid(preview_entrance):
		preview_entrance=MeshInstance3D.new()
		preview_entrance.name="BuildingPublicApproach"
		preview_entrance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail_root.add_child(preview_entrance)
	if not is_instance_valid(preview_entrance_label):
		preview_entrance_label=Label3D.new()
		preview_entrance_label.name="BuildingEntranceLabel"
		preview_entrance_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		preview_entrance_label.no_depth_test=true
		preview_entrance_label.render_priority=22
		preview_entrance_label.outline_render_priority=21
		preview_entrance_label.pixel_size=.022
		preview_entrance_label.font_size=42
		preview_entrance_label.outline_size=13
		preview_entrance_label.outline_modulate=PlacementGuide.OUTLINE
		detail_root.add_child(preview_entrance_label)
	var parcel: PackedVector2Array=check.get("house",{}).get("parcel",PackedVector2Array())
	var blocker: Dictionary=check.get("preview_obstacle",{})
	var outline:=PackedVector2Array()
	if type not in FortProfile.TYPES:outline=PlacementGuide.footprint({"type":type,"x":point.x,"z":point.y,"buildingRotationV228":yaw},building_preview.get_meta("preview_plan",{}) if is_instance_valid(building_preview) else {},yaw)
	var stamp: Array=[door,front,path,hash(parcel),not error.is_empty(),hash(blocker),outline]
	if stamp!=preview_entrance.get_meta("stamp",[]):
		preview_entrance.mesh=PlacementGuide.guide_mesh(door,front,path,detail_root.display_height,parcel,not error.is_empty(),blocker,outline)
		preview_entrance.set_meta("stamp",stamp)
		var text_at:=door+front*1.7
		preview_entrance_label.position=Vector3(text_at.x,detail_root.display_height(text_at.x,text_at.y)+1.30,text_at.y)
		preview_entrance_label.text=tr("Gate passage") if type in FortProfile.GATES else tr("Entrance")
		preview_entrance_label.modulate=PlacementGuide.ENTRANCE if error.is_empty() else PlacementGuide.WARNING
	preview_entrance.show();preview_entrance_label.show()

func stage_touch_build(screen: Vector2, at: Vector2, allow_confirm := true) -> Variant:
	# The mouse pointer previews automatically; a finger has no hover. On
	# touch, survey first and keep the exact inspected site for the next tap.
	var city := current_build_context()
	var kind := str(build_select.get_item_metadata(build_select.selected))
	var selection: Array=[city.id,city.c,city.r,kind,build_angle,house_mode,tower_tier]
	var radius:=clampf(zoom*.02,1.8,5.0)
	if allow_confirm and preview_touch_site.get("selection",[])==selection:
		var previous: Vector2=preview_touch_site.point
		if at.distance_to(previous)<=radius:
			house_yard_depth=float(preview_touch_site.depth)
			preview_touch_site.clear()
			return previous
	preview_touch_site={"selection":selection,"point":at,"depth":house_yard_depth}
	update_building_preview(screen)
	return null

func update_field_preview(screen: Vector2) -> void:
	preview_cursor=screen
	var end: Variant=detail_point(screen)
	if end==null or field_drag_start==null or screen.distance_to(field_drag_screen)<4:return
	var area:=FarmingRules.field_rect(field_drag_start,end)
	if field_preview==null:
		field_preview=MeshInstance3D.new()
		field_preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color(0.4,0.82,0.24,0.4);material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.cull_mode=BaseMaterial3D.CULL_DISABLED
		field_preview.material_override=material
		detail_root.add_child(field_preview)
	if build_angle!=null:area.buildingRotationV228=float(build_angle);area.freeRotationV243=true
	var stamp:Array=[area.x,area.z,area.width,area.depth,area.get("buildingRotationV228",0.)]
	if stamp!=field_preview.get_meta("field_stamp",[]):
		var size:=Vector2(maxf(.1,area.width),maxf(.1,area.depth))
		var pose:=Transform3D(Basis(Vector3.UP,float(area.get("buildingRotationV228",0.))),Vector3(area.x,0.,area.z))
		var polygon:=DetailView.FieldTerrain.rectangle(Rect2(-size*.5,size),pose)
		field_preview.mesh=DetailView.FieldTerrain.surface(polygon,detail_root.display_height,.092)
		field_preview.set_meta("field_stamp",stamp)
	var error:=field_site_error(current_build_context(),area)
	var material: StandardMaterial3D=field_preview.material_override
	material.albedo_color=Color(0.75,0.3,0.24,0.48) if not error.is_empty() else Color(0.4,0.82,0.24,0.4)
	if error!=building_preview_error:
		building_preview_error=error
		update_status(error if not error.is_empty() else "Field · suitable spot", false)

func field_site_error(city: Dictionary,field: Dictionary) -> String:
	if city_created and active_city_index>=0 and active_city_index<game.cities.size():
		var parent:Dictionary=game.cities[active_city_index]
		var offset:=Vector2((int(city.c)-int(parent.c))*225.0,(int(city.r)-int(parent.r))*195.0)
		if OuterRingSurvey.blocks_future_wall(parent,Vector2(field.x,field.z),"field",offset):return "The planned town wall corridor must stay free of buildings."
	var rule:=CityRules.urban_rule(game,city,city_cell_data(city),"field",is_coast(int(city.c),int(city.r)),city_has_river(city))
	if not rule.is_empty():return rule
	var field_site:=field.duplicate();field_site.type="field"
	if PublicSpaces.conflicts(city,HouseSites.FreeLot.field_outline(field)):return tr(PublicSpaces.KEEP_CLEAR)
	if LandMarket.intersects_offers(city,HouseSites.FreeLot.field_outline(field)):return "This land is reserved for a plot."
	if HouseSites.overlaps_private(field_site,city.economy.buildings):return "The field would reach a family's plot."
	var error:=FarmingRules.validate(city,field,func(x,z):return build_terrain_passable(x,z,city.team))
	if not error.is_empty():return error
	var check:=Economy.build_rule(city.economy,city.team,"field",Vector2(field.x,field.z),build_terrain_passable,build_site_clear,true)
	if check.has("error"):return str(check.error)
	var heights: Array=[];var x: float=-field.width/2.0;var angle:=float(field.get("buildingRotationV228",0.0))
	while x<=field.width/2.0:
		var z: float=-field.depth/2.0
		while z<=field.depth/2.0:
			heights.append(DetailTerrainScript.detail_height(city_heights,field.x+x*cos(angle)+z*sin(angle),field.z-x*sin(angle)+z*cos(angle)));z+=4
		x+=4
	return "The field's ground is too steep." if float(heights.max())-float(heights.min())>1.8 else ""

func finish_field_drag(screen: Vector2) -> void:
	var end: Variant=detail_point(screen)
	var start: Variant=field_drag_start
	if end!=null and screen.distance_to(field_drag_screen)>=4:update_field_preview(screen)
	field_drag_start=null
	if end==null:
		if field_preview!=null:field_preview.queue_free();field_preview=null
		return
	if screen.distance_to(field_drag_screen)<4:
		if field_preview!=null:field_preview.queue_free();field_preview=null
		build_position=Vector2(roundf(end.x),roundf(end.z))
		if build_placement_mode:
			update_status("Drag the field area on the detail map.")
			return
		if select_building_at(build_position):return
		update_status("Field centre chosen; set the size or drag the area.")
		return
	var area:=FarmingRules.field_rect(start,end)
	if area.width<8 or area.depth<8 or area.width>64 or area.depth>64:
		if field_preview!=null:field_preview.queue_free();field_preview=null
		update_status("The field's sides must be 8–64 units. Drag a smaller rectangle.")
		return
	build_position=Vector2(area.x,area.z);field_width.value=area.width;field_depth.value=area.depth
	if build_placement_mode:place_city_building()
	else:update_status("Field area: %d × %d. Press the build button." % [area.width,area.depth])

## The ground under the pointer on the campaign map, or null off the map.
func map_point(screen: Vector2) -> Variant:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(origin, direction)
	for i in 5:
		if hit==null:return null
		var ground:=WorldTerrain.mesh_elevation(world_mesh_samples,Grid.ORIGIN_X+(hit.x+Grid.COLS)*25.0,Grid.ORIGIN_Z+(hit.z+Grid.ROWS)*25.0)
		var next: Variant=Plane(Vector3.UP,ground).intersects_ray(origin,direction)
		if next==null:break
		hit=next
	return hit

func tile_of(point: Vector3) -> Vector2i:
	var at:=Vector2i(floori(point.x/CELL_SIZE+Grid.COLS/2.0),floori(point.z/CELL_SIZE+Grid.ROWS/2.0))
	return at if at.x>=0 and at.x<Grid.COLS and at.y>=0 and at.y<Grid.ROWS else Vector2i(-1,-1)

func tile_at(screen: Vector2) -> Vector2i:
	if world_mesh_samples.is_empty():return Vector2i(-1,-1)
	var point: Variant=map_point(screen)
	return tile_of(point) if point!=null else Vector2i(-1,-1)

# A town is drawn larger than its tile. Its own streets belong to it.
func town_covers(tile: Vector2i) -> bool:
	for city in game.get("cities",[]):
		if int(city.c)==tile.x and int(city.r)==tile.y:return true
	return false

func select_town(id: int) -> bool:
	for i in city_select.item_count:
		if int(city_select.get_item_metadata(i))!=id:continue
		city_select.select(i);switch_city(i)
		for city in game.cities:
			if int(city.id)==id:
				selected=Vector2i(int(city.c),int(city.r))
				update_status("Selected town: "+str(city.name))
		return true
	return false

func select_destination(screen: Vector2,force_move:=false,touch_preview:=false) -> void:
	if detail_mode:
		select_detail_position(screen,force_move,touch_preview)
		return
	var hero_order:=selected_entity=="player_hero" and (force_move or detail_unit_order)
	if hero_order and game_hud!=null and game_hud.resource_overlay!=null:
		var banner:Dictionary=game_hud.resource_overlay.banners.hit(screen)
		if banner.get("kind") in ["city","village","landmark"]:
			detail_unit_order=false
			PlayerMap.order(self,banner.tile)
			return
	var spot: Variant=map_point(screen)
	if spot==null:return
	var destination := tile_of(spot)
	if destination.x<0:return
	if hero_order:
		detail_unit_order=false
		# Honour an enlarged town's visible streets, without trapping the
		# hero in the origin when its symbol covers a neighbouring square.
		if not town_covers(destination):
			var town_id:int=world_towns.town_at(Vector2(spot.x*25.+Grid.WORLD_CENTER_X,spot.z*25.+Grid.WORLD_CENTER_Z))
			if town_id>=0:
				for city:Dictionary in game.cities:
					if int(city.id)!=town_id or int(city.team)!=0:continue
					var target:=PlayerMap.Journey.tile_of(city)
					if target!=PlayerMap.Journey.tile_of(game.playerHero.location):destination=target
					break
		PlayerMap.order(self,destination)
		return
	selected=destination
	if ship_command_mode or (force_move and selected_entity=="ship"):order_ship(destination);return
	if army_command_mode or (force_move and selected_entity=="army"):order_army(destination);return
	if city_created and not settler_mode:
		var town:=int(world_towns.town_at(Vector2(spot.x*25.0+Grid.WORLD_CENTER_X,spot.z*25.0+Grid.WORLD_CENTER_Z)))
		if town>=0 and select_town(town):return
		if select_landmark_at(destination):return
		for person in game.settlers:
			if int(person.team)==0 and person.get("embarked")==null and int(person.c)==destination.x and int(person.r)==destination.y:
				for i in settler_select.item_count:
					if int(settler_select.get_item_metadata(i))==int(person.id):
						settler_select.select(i);select_owned_settler();return
		if select_ship_at(destination):return
		if select_army_at(destination):return
		if select_merchant_at(destination):return
		show_tile_info(destination);return
	if not settler_command_mode and not force_move:
		if select_ship_at(destination):return
		if select_landmark_at(destination):return
		if destination!=Vector2i(int(settler.c),int(settler.r)) and select_army_at(destination):return
		show_tile_info(destination);return
	var path: Variant = Grid.find_path(grid, player, destination, Geography.traversable_cell)
	if path == null:
		update_status(movement_route_error(destination))
		return
	settler_command_mode=false
	settler.localTarget = null
	local_nav = null
	settler.path.clear()
	for cell in path:
		settler.path.append({"c": cell.x, "r": cell.y})
	settler.travelClock = 0.0
	settler.travelDuration = 0.0
	settler.landed = false
	if not city_created:
		update_status("Journey of %d tiles. Movement during the migration is faster." % path.size());return
	var refusal:=settlement_refusal_at(destination,settler)
	update_status(tr("The settlers set out: %d tiles.")%path.size()+("" if refusal.is_empty() else " "+refusal))


func show_tile_info(tile: Vector2i) -> void:
	if not reveal_all and not game.explored[0].has(str(tile.x)+":"+str(tile.y)):
		update_status("Tile %d:%d · unexplored area." % [tile.x+1,tile.y+1]);return
	if mythic_world.select_tile(tile):return
	var cell: Dictionary=grid[tile.y*Grid.COLS+tile.x]
	if cell.get("ford",false):update_status(ford_description(tile));return
	for ruin: Dictionary in game.get("landmarks",[]):
		var clue: Dictionary=ruin.get("surveyClue",{})
		if clue.get("kind")=="water" and int(clue.c)==tile.x and int(clue.r)==tile.y:
			update_status("Old water intake · a water system found in the ruins.");return
	var landmark:=fantasy_sites.tile_site(tile)
	if not landmark.is_empty():
		update_status("%s · open the tile's detail map."%fantasy_sites.NAMES[landmark.kind]);return
	if cell.land:city_cell_data({"c":tile.x,"r":tile.y})
	var resources:=PackedStringArray()
	for kind in cell.get("deposits",{}):
		if not cell.deposits[kind] or (kind=="oil" and "oil_drilling" not in game.research[0].known):continue
		resources.append(str(Economy.DATA.data.resource_names.get(kind,kind)))
	resources.sort()
	var terrain_name: String="Land" if cell.land else "Sea"
	if cell.get("mountain",false):terrain_name="Mountains"
	elif cell.get("river",false):terrain_name="River"
	var description: String=", ".join(resources) if not resources.is_empty() else "no resources found"
	var resident:=Fishery.bank_resident(cell,int(game.seed))
	var clues:={"kelpie":"Water horse · scares fishing boats away", "mire_turtle":"Marsh turtle · fish stocks recover faster", "heron":"Heron · shoal rich in fish", "otter":"Otter · shoal rich in fish"}
	if clues.has(resident):description+=" · "+str(clues[resident])
	if cell.has("ecotype"):
		terrain_name=LivingAtlas.place(cell)
		if cell.has("traceGood"):description+=" · "+tr(str(cell.traceGood).capitalize())
		var weather:=weather_at(tile)
		if weather.has("event"):terrain_name+=" · "+tr(weather.event)
	update_status("Tile %d:%d · %s · %s" % [tile.x+1,tile.y+1,terrain_name,description])


func migration_active() -> bool:
	var migration: Dictionary=game.get("migrationV274",{})
	return not migration.is_empty() and not migration.get("done",false) and float(game.time)<float(migration.get("until",120))

func follow_migration_band() -> void:
	for army in game.get("armies",[]):
		for band in game.get("settlers",[]):
			if int(band.team)!=int(army.team):continue
			army.c=band.c;army.r=band.r;army.path=[];army.travelClock=0.0;army.travelDuration=0.0
			army.hiddenInBandV274=true
			break

func end_migration() -> void:
	var migration: Dictionary=game.get("migrationV274",{})
	if migration.is_empty() or migration.get("done",false) or float(game.time)<float(migration.get("until",120)):return
	migration.done=true
	if not city_created:
		update_status(tr("Settled Villages discovered. Choose where to found your first city."))
	for band in game.settlers.duplicate():
		if int(band.team)>0:found_other_migration_city(band)
	for army in game.get("armies",[]):army.erase("hiddenInBandV274")
	refresh_city_territory();refresh_city_options();update_city_markers();refresh_army_options()

const MigrationWater=preload("res://scripts/mythic_water.gd")
const MigrationLandscape=preload("res://scripts/migration_landscape.gd")
var migration_landscape_index:Dictionary={}

func migration_freshwater(c:int,r:int)->Dictionary:
	MigrationWater.classify_lakes(grid)
	var point:=Vector2i(c,r)
	var source:=MigrationWater.nearest(grid,point,2)
	if not source.is_empty():source.landscape=MigrationLandscape.at(grid,migration_landscape_index,point,source)
	return source

# Initial bands start by naturally generated freshwater where available.
# Existing campaigns keep their original starting positions.
func freshwater_migration_anchors(origins:Array,expanded:=false,planet:=false)->Array:
	var regions:=Geography.components(grid) if expanded else {}
	MigrationWater.classify_lakes(grid)
	var banks:Array=[]
	for cell:Dictionary in grid:
		if not cell.get("land",false) or cell.get("mountain",false) or cell.get("river",false):continue
		var point:=Vector2i(int(cell.c),int(cell.r))
		if expanded:
			var region: int=regions.flags[point.y*Grid.COLS+point.x]
			if region<0 or regions.sizes[region]<120: continue
		var source:=MigrationWater.bank(grid,point)
		if not source.is_empty():
			var landscape:=MigrationLandscape.at(grid,migration_landscape_index,point,source)
			banks.append({"point":point,"source":source,"landscape":landscape})
	var anchors:Array=[]
	for i in origins.size():
		var origin:Dictionary=origins[i]
		var point:=Vector2i(int(origin.c),int(origin.r))
		var reachable:=ai_settlement_distances(point,36)
		var best:Variant=null
		var best_score:=-INF
		for option:Dictionary in banks:
			var candidate:Vector2i=option.point
			var spaced:=true
			for j in origins.size():
				if i==j:continue
				var other:Dictionary=anchors[j] if j<i else origins[j]
				if maxi(absi(candidate.x-int(other.c)),absi(candidate.y-int(other.r)))<12:
					spaced=false
					break
			if not spaced:continue
			var steps:=float(reachable.get("%d:%d"%[candidate.x,candidate.y],-1))
			var cell_at:Dictionary=grid[candidate.y*Grid.COLS+candidate.x]
			var score:float=120.-steps*2. if steps>=0. else -candidate.distance_to(point)*1.5
			# A preferred river across a strait must not outrank a usable
			# bank in the selected starting valley.
			if planet:
				if steps>=0.:score+=600.
				elif regions.flags[candidate.y*Grid.COLS+candidate.x]==regions.flags[point.y*Grid.COLS+point.x]:score+=300.
			score+=250. if MigrationLandscape.preferred(str(option.landscape)) else 0.
			score+=4. if option.source.kind=="river" else 0.
			score-=maxf(0.,float(cell_at.h)-18.)*.55
			if score<=best_score:continue
			best_score=score;best=candidate
		anchors.append({"c":best.x,"r":best.y} if best is Vector2i else origin.duplicate())
	return anchors

func first_migration_suggestions(band:Dictionary)->Array:
	var cell_at=func(c:int,r:int):return grid[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else null
	var distances:=ai_settlement_distances(Vector2i(int(band.c),int(band.r)),14)
	var eligible:Callable=func(cell:Dictionary):return distances.has("%d:%d"%[cell.c,cell.r]) and not territory_allocation.get("national",{}).has("%d:%d"%[cell.c,cell.r])
	return Settlement.site_suggestions(game,band,cell_at,prepare_suggestion_cell,eligible,migration_freshwater)

func found_other_migration_city(band: Dictionary) -> void:
	for existing in game.cities:
		if int(existing.team)==int(band.team):return
	if band.get("embarked")!=null:return
	var suggestions:=first_migration_suggestions(band)
	var chosen:Dictionary=band.get("chosenSiteV274",{})
	if not chosen.is_empty():
		var own_water:=migration_freshwater(int(chosen.c),int(chosen.r))
		var better_water:Dictionary=suggestions[0].get("freshwater",{}) if not suggestions.is_empty() else {}
		var natural_match:=not MigrationLandscape.preferred(str(better_water.get("landscape",""))) or MigrationLandscape.preferred(str(own_water.get("landscape","")))
		if better_water.is_empty() or (not own_water.is_empty() and natural_match and int(own_water.walk)<=int(better_water.walk)):suggestions.push_front(chosen)
		else:suggestions.append(chosen)
	var result:=found_automatic_site(band,suggestions)
	if not result.has("city"):return
	result.city.reservePendingV168=true
	for army in game.armies:
		if int(army.team)==int(result.city.team):
			army.c=result.city.c
			army.r=result.city.r
			army.path=[]
			army.travelClock=0.0
			break

# A promising world tile can still have a lake, cliff or outcrop under
# its centre. Validate the whole hall before moving the band or camera.
func found_automatic_site(band:Dictionary,suggestions:Array)->Dictionary:
	var candidates:=suggestions.duplicate()
	candidates.append({"c":band.c,"r":band.r})
	var checked:={}
	for choice:Dictionary in candidates:
		var c:=int(choice.c)
		var r:=int(choice.r)
		if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:continue
		var key:="%d:%d"%[c,r]
		if checked.has(key) or not Settlement.spaced(c,r,game.cities):continue
		checked[key]=true
		var cell:Dictionary=grid[r*Grid.COLS+c]
		if not cell.land or cell.get("mountain",false):continue
		var probe:=band.duplicate()
		probe.c=c
		probe.r=r
		probe.landed=true
		probe.path=[]
		probe.localTarget=null
		var heights:=DetailTerrainScript.tile_heights(grid,c,r)
		var visual:=detail_visual_for(c,r)
		var river:=river_navigation_for(c,r,heights)
		var center:=Grid.center(c,r)
		var passable:=func(x,z):return DetailTerrainScript.detail_height(heights,x,z)>.2 and DetailTerrainScript.visual_sample(visual,x,z).z>.05 and river.passable(x,z) and not cliff_ground.blocks(center+Vector2(x/4.5,z/3.9))
		var world:Dictionary=game.get("tileWorlds",{}).get(key,{})
		if world.is_empty():world=DetailWorldScript.create(grid,city_cell_data(probe),visual_biome(r*Grid.COLS+c),int(game.seed))
		var origin:=Vector2(float(choice.get("x",probe.get("x",0))),float(choice.get("z",probe.get("z",0))))
		var spot:=Settlement.hall_site(probe,origin,game.cities,passable,world.resources,int(game.ages[probe.team]))
		if not spot.is_finite():continue
		if not game.has("tileWorlds"):game.tileWorlds={}
		game.tileWorlds[key]=world
		band.merge({"c":c,"r":r,"path":[],"travelClock":0.,"travelDuration":0.,"landed":true,"localTarget":null,"x":spot.x,"z":spot.y},true)
		return Settlement.found_city(game,band,world)
	return {}

func settlement_claimed(band:Dictionary,key:String)->bool:
	if Settlement.claimed_site(band,key,territory_allocation.get("national",{})):return true
	for landmark:Dictionary in game.get("landmarks",[]):
		if landmark.get("kind")=="village" and not landmark.get("destroyedV276",false) and CityTerritory.key_of(landmark)==key:return true
	return false

func migration_suggestions() -> Array:
	var cell_at=func(c: int,r: int):return grid[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else null
	if settler.is_empty() or settler.get("embarked")!=null:return []
	if not city_created:return first_migration_suggestions(settler)
	var reachable:=ai_settlement_distances(Vector2i(settler.c,settler.r),28)
	var eligible:=func(cell:Dictionary):
		var key:="%d:%d"%[cell.c,cell.r]
		return reachable.has(key) and not settlement_claimed(settler,key) and (reveal_all or game.explored[0].has(key))
	return Settlement.site_suggestions(game,settler,cell_at,prepare_suggestion_cell,eligible)

func prepare_suggestion_cell(cell: Dictionary) -> void:
	# Suggestions must use the actual world's geography version, just like
	# candidate selection and the city created from the chosen cell.
	city_cell_data(cell)
func found_suggested_migration_city() -> void:
	if settler.get("embarked")!=null:return
	if detail_mode:toggle_detail()
	var result:=found_automatic_site(settler,migration_suggestions())
	if not result.has("city"):
		update_status(tr("No safe site found. Choose a settlement location."))
		return
	selected_world=result.city.world
	player=Vector2i(result.city.c,result.city.r)
	camera_target=cell_position(player)
	world_camera_target=camera_target
	finish_city_visuals(result.city,true)
	update_camera()

func update_camera_keys(delta: float) -> void:
	if menu_open or camera==null:return
	if game_hud!=null and (game_hud.research_screen.visible):return
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:return
	var x:=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var z:=int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var movement:=Vector2(x,z)
	if movement.is_zero_approx():return
	movement=movement.normalized()*zoom*0.65*delta*(2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var bearing:=DETAIL_BEARING if detail_mode else atlas_bearing()
	var axis:=Vector2(bearing.x,bearing.z)
	axis=axis.normalized()
	camera_target+=Vector3(movement.x*axis.y+movement.y*axis.x,0,-movement.x*axis.x+movement.y*axis.y)
	if not detail_mode:
		camera_target.x=clampf(camera_target.x,-Grid.COLS+1,Grid.COLS-1)
		camera_target.z=clampf(camera_target.z,-Grid.ROWS+1,Grid.ROWS-1)
	update_camera()

# Background cities take turns. The owed time belongs to the city so saves,
# founding a city, and switching views all preserve its simulation clock.
var focused_town:Dictionary={}
func scheduled_cities(delta: float) -> Array:
	var cities: Array=game.cities
	var focused: Dictionary={}
	var tile: Vector2i=selected if detail_inspection else player
	for city in cities:
		city.pendingSimulationSeconds=float(city.get("pendingSimulationSeconds",0.0))+delta
		if detail_mode and focused.is_empty() and DistrictContexts.existing(city,tile)!=null:
			focused=city
	focused_town=focused
	var scheduled: Array=[]
	# The viewed town runs its economy at a fixed step like every other town;
	# the detail view interpolates people between steps every frame.
	if not focused.is_empty() and float(focused.pendingSimulationSeconds)>=FOCUSED_ECONOMY_STEP-0.0001:scheduled.append(focused)
	var count:=cities.size()-(0 if focused.is_empty() else 1)
	if count==0:return scheduled
	background_city_credit=minf(count,background_city_credit+count*delta/background_economy_interval)
	var quota:=floori(background_city_credit)
	# A frame that steps the viewed town leaves a single background town for
	# the next frame, so two town steps rarely share one frame.
	if not scheduled.is_empty() and quota==1:quota=0
	background_city_credit-=quota
	if quota==0:return scheduled
	if aside.busy():
		# The worker has not caught up. The time stays on the towns' own clocks.
		background_city_credit=minf(count,background_city_credit+quota)
		return scheduled
	for i in cities.size():
		background_city_cursor%=cities.size()
		var city: Dictionary=cities[background_city_cursor]
		background_city_cursor=(background_city_cursor+1)%cities.size()
		if is_same(city,focused):continue
		scheduled.append(city)
		quota-=1
		if quota==0:break
	return scheduled

## One economic step of one town. A town that is not on screen takes it beside the picture,
## on the worker of `aside.gd`; there it reaches no node and leaves its views to `Aside.settled`.
func step_town(city:Dictionary,plan:Lumber.Batch,max_step:float) -> void:
	var city_delta:=minf(float(city.pendingSimulationSeconds),max_step)
	city.pendingSimulationSeconds-=city_delta
	var runtime:=ensure_city_runtime(city)
	var nav: LocalNavigation=runtime.nav
	var production: LumberProduction=runtime.production
	production.city_wide_buildings=DistrictContexts.all_buildings(city) if not city.get("districts",{}).is_empty() else []
	var training: MilitaryTraining=runtime.training
	var active: bool=city_created and not settler_mode and not detail_inspection and is_same(city,game.cities[active_city_index])
	var rival: bool=int(city.team)>0
	HarborGrowth.tick(self,city)
	MineGear.consider(game,city,DistrictContexts.contexts(city))
	var upgrade_rule=func(ctx,type):return CityRules.urban_rule(game,ctx,city_cell_data(ctx),type,is_coast(int(ctx.c),int(ctx.r)),city_has_river(ctx),DistrictContexts.all_buildings(city))
	AIRoadGates.tick(game,city,ensure_city_runtime,upgrade_rule)
	AIHousing.refresh_models(game,city,false,refresh_house_context,building_climate)
	if rival and not city.get("reservePendingV168",false):
		AIStoneDefenses.update_builders(game,city)
		tick_ai_field(city,city)
		for district in city.get("districts",{}).values():tick_ai_field(district,city)
		var defense_rule=func(type):return CityRules.urban_rule(game,city,city_cell_data(city),type,is_coast(int(city.c),int(city.r)),city_has_river(city),DistrictContexts.all_buildings(city))
		var defense_context=func(parent,tile):return district_context_at(parent,tile,true)
		var outer_rule=func(ctx,type):return CityRules.urban_rule(game,ctx,city_cell_data(ctx),type,is_coast(int(ctx.c),int(ctx.r)),city_has_river(ctx),DistrictContexts.all_buildings(city),{"outerRingV184":true})
		var defense_terrain_cache:Dictionary={}
		var repaired:=AIStoneDefenses.repair_old(game,city,defense_context,ensure_city_runtime,upgrade_rule,func(parent,x,z):return ai_defense_terrain(parent,x,z,defense_terrain_cache),runtime)
		var survey_key:=str(int(city.id))
		# A complete timber ring can protect the town while the new
		# borough gets its own curtain. Actual breaches still come first.
		var masonry_first:bool=AIStoneDefenses.Growth.needs_masonry(game,city) and not city.get("perimeterIntegrity",{}).get("closed",false)
		if not masonry_first and outer_ring_surveys.has(survey_key):ai_outer_survey_step(city)
		if not masonry_first and not repaired and float(game.time)>=float(city.get("nextOuterRingCheckGodot",0)):
			city.nextOuterRingCheckGodot=float(game.time)+9
			if not AIStoneDefenses.continue_outer_ring(game,city,defense_context,ensure_city_runtime,outer_rule,func(parent,x,z):return ai_defense_terrain(parent,x,z,defense_terrain_cache).passable) and not outer_ring_surveys.has(survey_key):ai_outer_survey_step(city)
		if (masonry_first or not repaired) and float(game.time)>=float(city.get("nextMasonryReview",0)):
			city.nextMasonryReview=float(game.time)+8.
			AIStoneDefenses.mend_walls(game,city)
			AIStoneDefenses.upgrade_old_walls(game,city,fort_upgrade_rule)
		AIStoneDefenses.tick(game,city,runtime,defense_rule,func():return ai_natural_defense(city,runtime),defense_context,ensure_city_runtime,upgrade_rule,func(parent,x,z):return ai_defense_terrain(parent,x,z,defense_terrain_cache).passable)
		tick_ai_build(city,runtime)
		if float(game.time)>=float(city.get("aiMilitaryCheck",0)):
			city.aiMilitaryCheck=float(game.time)+12;AIMilitary.tick(game,city)
	var production_dt:float=plan.towns[city.id].duration
	var basic_dt:=production_dt
	if detail_mode:Aside.settled(show_exchange.bind(city,runtime))
	var revisions:int=int(city.get("propertyRevision",0))
	if float(game.time)>=float(city.get("nextPropertyReview",0.)) and claim_heavy_slot():
		if not runtime.has("wallSecurity"):runtime.wallSecurity={}
		var security_terrain:Dictionary={}
		preload("res://scripts/city_properties.gd").tick(game,city,runtime.wallSecurity,func(x,z):return ai_defense_terrain(city,x,z,security_terrain).kind)
	if float(game.time)>=float(city.get("nextLandReview",0)) and claim_heavy_slot():review_land_offers(city)
	if detail_mode and not Aside.inside() and int(city.get("propertyRevision",0))!=revisions:
		var view:=visible_city_detail(city)
		if view!=null:view.refresh_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	if float(city.get("marketClock",0.))+city_delta>=60.:
		var active_sites:=DistrictContexts.all_buildings(city)
		CityNeeds.Access.produce(city,int(game.ages[city.team]),city_delta,active_sites,Economy.storage_limit(active_sites,"bread"),building_climate(city))
		if int(city.team)>0:Merchants.review_trade(game,city,active_sites)
	else:city.marketClock=float(city.get("marketClock",0.))+city_delta
	CityNeeds.consume_luxuries(city,int(game.ages[city.team]),city_delta,game.time)
	Production.apply_building_upgrades(game,city)
	tick_city_demographics(city,city_delta)
	nav.trail_time=elapsed
	Labor.allocate(game,city)
	RemoteGathering.assign(city,float(game.time),gathering_tiles.bind(city),func(tile):return district_context_at(city,tile,true))
	var build_event:Dictionary
	if city.get("districts",{}).is_empty():build_event=Builder.tick(game,city,nav,production_dt,runtime.builder_navs)
	else:
		var parent:Dictionary=city
		build_event=DistrictBuilders.tick(game,city,production_dt,func(tile):return district_context_at(parent,tile,true),district_nav_for,district_land_path.bind(parent),construction_flood_wait if ford_flood_active or city.get("hadFloodedWork",false) else Callable())
		var hopeless:=DistrictBuilders.hopeless_site(city)
		if not hopeless.is_empty():
			hopeless.building.deliveryFailures=0
			hopeless.ctx.noDeliveryUntil=float(city.economy.get("time",0))+3600.
			retire_civic_site(hopeless.ctx,hopeless.building)
		for finished in build_event.get("district_completed",[]):
			var updated:Dictionary=finished.ctx;ensure_city_runtime(updated).nav.rebuild(updated.economy.buildings,updated.world.resources)
			if finished.building.get("type","")=="bridge" and finished.building.get("ready",false):activate_city_bridge(updated)
		tick_city_districts(city,city_delta,production_dt,basic_dt,plan)
	activate_city_bridge(city)
	city_cell_data(city)
	var previous_vision: int=game.get("visionRevision",0)
	DetailView.WildlifeMotion.tick_corridors(city.world,elapsed,nav,runtime.river)
	production.roster=city.get("residentLife",{})
	var tile_work:=plan.for_tile(city,city,weather_at)
	var changed: bool=production.tick(game,city,nav,production_dt,grid,basic_dt,tile_work.harvest,tile_work)
	city.textileElapsedV1=float(city.get("textileElapsedV1",0))+basic_dt
	if float(city.textileElapsedV1)>=1.:
		var banks:Array=production.city_wide_buildings if not production.city_wide_buildings.is_empty() else city.economy.buildings
		var export_first:=Culture.export_priority(city,banks)
		var culture_event:=Culture.tick(city,banks,float(city.textileElapsedV1),float(game.time),culture_buyer,merchant_land_path,int(game.get("crossingRevision",0))+int(game.get("terrainRevision",0)))
		if not culture_event.is_empty() and int(city.team)==0:
			update_status(said("The fair order was collected and paid for.") if culture_event=="order_done" else said("The fair order expired. No goods were charged."))
		var textile_visual:=Callable()
		runtime.erase("workingTailor")
		var workpiece: Dictionary=runtime.get("tailorWorkpiece",{})
		if detail_mode:
			runtime.tailorWorkpiece=workpiece
			textile_visual=func(building: Dictionary):runtime.workingTailor=building
		var textile_changed:=preload("res://scripts/clothing_economy.gd").tick(city,int(game.ages[city.team]),float(city.textileElapsedV1),banks,not export_first,textile_visual,workpiece,float(game.time),game.research[city.team].known)
		city.textileElapsedV1=0.
		if textile_changed:
			DistrictContexts.restore(city)
			if detail_mode and not Aside.inside() and can_build_on_detail():
				var shown:=current_build_context()
				if int(shown.get("id",-1))==int(city.id):redress_city_people(shown,int(game.ages[city.team]))
	Aside.breathe()
	runtime.market.tick(game,city,city_delta,func(tile):return district_context_at(city,tile,true),district_nav_for,district_land_path.bind(city))
	Aside.breathe()
	TownStreets.tick(city,city_delta,ensure_city_runtime,elapsed)
	Aside.breathe()
	if int(city.team)==0 and int(city.get("townMilestone",0))<2 and elapsed>=float(runtime.get("nextTownMilestone",0.)):
		runtime.nextTownMilestone=elapsed+30.
		var achievement:=preload("res://scripts/city_overview.gd").check_milestone(city,int(game.ages[0]))
		if not achievement.is_empty():update_status(achievement)
	if int(game.get("visionRevision",0))!=previous_vision:refresh_fog()
	if changed and detail_mode and active and not Aside.inside():detail_root.refresh_resources(city.world.resources,elapsed,city.economy.buildings,aside.live())
	var trained: Dictionary=training.tick(game,city,nav,basic_dt,finish_ship_job,func(tile):return district_context_at(city,tile,true),district_nav_for,district_land_path.bind(city))
	if trained.has("completed") and active:update_status("Training finished: "+Research.translated(str(Economy.DATA.data.troops[trained.completed].name)))
	if trained.has("completedShip") and active:update_status(tr("Ship finished · %s")%Naval.vessel_title(trained.completedShip,Naval.fleet_era(game,int(city.team))))
	if detail_mode and active and not Aside.inside():detail_root.play_deliveries(production.delivery_points)
	elif detail_mode:Aside.settled(show_town_step.bind(city,changed,production.delivery_points.duplicate()))
	if rival and elapsed>=float(runtime.get("nextExtraHands",0.)):
		runtime.nextExtraHands=elapsed+120.
		preload("res://scripts/extra_hands.gd").rival(game,city,DistrictContexts.all_buildings(city))
	if city.erase("ruralPlanDue") and rival and not city.get("reservePendingV168",false):
		if not city.has("economicRole") or int(city.get("specialtyEra",-1))!=int(game.ages[city.team]):
			AISettlement.specialize(game,city,city.get("resourceSpecialization",[]),city_cell_data(city),is_coast(city.c,city.r))
		plan_ai_rural(city)
	# A town with districts reports its finished houses with their tiles.
	if active and (build_event.has("completed") or build_event.has("district_completed")):
		if detail_mode and not Aside.inside():detail_root.refresh_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
		update_status("Building finished.")

func step_town_aside(city:Dictionary,max_step:float) -> void:
	if not game.cities.has(city):return
	var plan:=Lumber.Batch.new()
	add_town_to_plan(plan,city,max_step)
	plan.solve()
	step_town(city,plan,max_step)

func add_town_to_plan(plan:Lumber.Batch,town:Dictionary,max_step:float) -> void:
	var step:=minf(float(town.pendingSimulationSeconds),max_step)
	var difficulty: String=game.get("difficulty","normal")
	var duration:=step*(0.8 if difficulty=="easy" else 1.1 if difficulty=="hard" else 1.0) if int(town.team)>0 else step
	plan.add_town(town,game.time,duration,Lumber.PRIMARY_FOOD_WORK_FACTOR,weather_at)

## Towns on screen besides the one the player runs: neighbours, districts and the town of
## another realm. Their economy steps a few times a second; their people move every frame.
var live_views:={}
var live_cursor:=0

func show_town_step(city:Dictionary,changed:bool,points:Array[Vector2]) -> void:
	var view:Node=visible_city_detail(city)
	if view==null:return
	var age:=int(game.ages[int(city.team)])
	live_views[view.get_instance_id()]={"view":view,"site":city,"parent":city}
	view.play_deliveries(points)
	if changed:view.refresh_resources(city.world.resources,elapsed,city.economy.buildings,aside.live())
	view.refresh_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))

func show_district_step(parent:Dictionary,district:Dictionary,changed:bool,points:Array[Vector2]) -> void:
	var view:Node=visible_city_detail(district)
	if view==null:return
	live_views[view.get_instance_id()]={"view":view,"site":district,"parent":parent}
	view.play_deliveries(points)
	if changed:view.refresh_resources(district.world.resources,elapsed,district.economy.buildings,aside.live())
	view.refresh_buildings(district,DetailView.Period.campaign_age(game,int(parent.team)))

func move_visible_people(delta:float) -> void:
	if live_views.is_empty():return
	if not detail_mode or not is_instance_valid(detail_root):live_views.clear();return
	var focus:=detail_root.get_instance_id()
	# The active player town already moved in update_active_city_people.
	# Inspected towns and districts still need their own foreground pass.
	if live_views.has(focus) and (detail_inspection or settler_mode or not city_created):
		var entry:Dictionary=live_views[focus]
		move_people_in(detail_root,entry.parent,entry.site,delta)
	# Count the focus separately. Substituting it for the first key of a
	# rotating list previously skipped one neighbour and drew the focus twice.
	var keys:=live_views.keys()
	var started:=Time.get_ticks_usec()
	var start:=live_cursor%keys.size()
	for i in keys.size():
		var index:=(start+i)%keys.size()
		var key:int=keys[index]
		if key==focus:continue
		var entry:Dictionary=live_views[key]
		if not is_instance_valid(entry.view) or not entry.view.is_inside_tree():
			live_views.erase(key)
			continue
		move_people_in(entry.view,entry.parent,entry.site,delta)
		live_cursor=index+1
		if Time.get_ticks_usec()-started>2500:return

func move_people_in(view:Node,parent:Dictionary,site:Dictionary,delta:float) -> void:
	var age:=int(game.ages[int(parent.team)]);var nav:LocalNavigation=ensure_city_runtime(site).nav
	var shown:=site
	if not is_same(parent,site) or not parent.get("districts",{}).is_empty():
		shown=site.duplicate();shown.builderAgents=[]
		for worker in parent.get("builderAgents",[]):
			if int(worker.c)==int(site.c) and int(worker.r)==int(site.r):shown.builderAgents.append(worker)
		shown.training=parent.get("training",[]);shown.trainingAgent=parent.get("trainingAgent")
	# scheduled_cities also uses the focused interval for an inspected town.
	view.sim_step=FOCUSED_ECONOMY_STEP if view==detail_root or is_same(parent,focused_town) else background_economy_interval
	if aside.live():view.newcomers=1
	view.update_builder(shown,elapsed,age);view.update_trainer(shown,elapsed,age)
	view.update_civic_patrol(parent,site,float(game.time),delta,age,nav)
	view.update_workers(site,elapsed,age,nav);view.update_building_animations(elapsed)

func show_exchange(city:Dictionary,runtime:Dictionary) -> void:
	if detail_mode and elapsed>=float(runtime.get("nextExchangeDisplay",0)):
		runtime.nextExchangeDisplay=elapsed+5.
		var store:Dictionary={};var storage_tile:Dictionary={}
		var rank:=-1
		for ctx:Dictionary in DistrictContexts.contexts(city):
			for b:Dictionary in ctx.economy.buildings:
				var priority:=["market","merchant_house","warehouse","harbor"].find(b.type)
				if priority<=rank or b.get("virtual",false) or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
				rank=priority;store=b;storage_tile=ctx
		for ctx:Dictionary in DistrictContexts.contexts(city):
			var view:=visible_city_detail(ctx)
			if view==null:continue
			var goods:Dictionary=city.get("exchange",{}).get("stock",{}).duplicate()
			if store.get("type")=="warehouse":
				var stock:Dictionary=city.economy.realms[city.team].resources
				for key in ["grain","plank","wood","stone","iron","cloth"]:
					goods[key]=float(goods.get(key,0))+float(stock.get(key,0))*.15
			view.show_warehouse_load(store if is_same(ctx,storage_tile) else {},goods)


## Frame-time breakdown for the performance overlay (microseconds, last second's average).
var perf_game_usec:=0.0
var perf_visual_usec:=0.0
var perf_visual_frame_usec:=0
var perf_game_worst_usec:=0.0

func _process(delta: float) -> void:
	var started:=Time.get_ticks_usec()
	perf_visual_frame_usec=0
	process_game(delta)
	if aside.busy():aside.keep_going()
	var spent:=float(Time.get_ticks_usec()-started)
	perf_game_usec=lerpf(perf_game_usec,spent-perf_visual_frame_usec,0.05)
	perf_game_worst_usec=maxf(perf_game_worst_usec,spent)
	perf_visual_usec=lerpf(perf_visual_usec,float(perf_visual_frame_usec),0.05)

func process_game(delta: float) -> void:
	process_serial+=1
	heavy_job_budget=minf(HEAVY_JOBS_BURST+maxf(0.0,delta)*HEAVY_JOBS_PER_SECOND,heavy_job_budget+maxf(0.0,delta)*HEAVY_JOBS_PER_SECOND)
	DetailView.poll_nature_assets();DetailGroundMaterial.poll()
	if game.has("uduoru") and not menu_open:Uduoru.show_scene(self)
	if is_instance_valid(detail_loading_overlay):
		var view_id:=detail_root.get_instance_id() if detail_mode and is_instance_valid(detail_root) else 0
		if view_id!=detail_loading_view_id:
			detail_loading_view_id=view_id
			detail_loading_initial=view_id!=0
			detail_loading_seconds=0.0
		if detail_mode and detail_loading_initial and is_instance_valid(detail_root):
			var neighbors:=detail_root.get_node_or_null("NeighborTiles")
			var waiting: bool=not detail_root.initial_trees_ready() or (neighbors!=null and not neighbors.initial_trees_ready())
			detail_loading_seconds+=delta
			detail_loading_initial=waiting and detail_loading_seconds<15.0
			# The hero has a compact loading cue of their own. Keep streaming
			# work independent of the visibility of the strategy overlay.
			detail_loading_overlay.visible=detail_loading_initial and not (is_instance_valid(fpv_walker) and fpv_walker.active)
		else:detail_loading_overlay.visible=false
	if map_change_time>0.0 and not menu_open and not detail_loading_initial:
		map_change_time=maxf(0.0,map_change_time-delta)
		update_camera()
	if detail_mode and is_instance_valid(detail_root) and city_created and not settler_mode and can_build_on_detail():
		update_offer_markers(current_build_context())
	world_zoomer.host=self
	world_zoomer.tick(delta)
	if is_instance_valid(building_preview) and (not build_placement_mode or not detail_mode or not city_created or settler_mode):clear_building_preview()
	if not menu_open and is_instance_valid(fpv_walker) and (game_hud==null or not game_hud.research_screen.visible):fpv_walker.update(delta)
	if not is_instance_valid(fpv_walker) or not fpv_walker.active:
		update_camera_keys(delta)
		follow_detail_camera()
	var stopped:bool=settler.is_empty() or (is_instance_valid(fpv_walker) and fpv_walker.holds_clock()) or paused or simulation_paused or menu_open or (game.get("winner")!=null and game.get("battle")==null)
	PlayerMap.detail(self)
	if not stopped:
		elapsed+=delta
		game.time=elapsed
	update_daylight(false)
	update_scene_light(delta)
	update_ambient_life(0. if stopped else delta)
	if stopped:return
	if not aside.live():advance_historic_wall_surveys(delta)
	if game.has("uduoru") and Uduoru.update(game,delta):update_resources_status()
	tick_living_map()
	Diplomacy.tick(game,delta)
	preload("res://scripts/frontier_control.gd").tick(game)
	preload("res://scripts/world_annals.gd").tick(game,territory_allocation.get("national",{}))
	preload("res://scripts/realm_life.gd").tick(game,delta,merchant_land_path,army_can_traverse)
	AITreasury.tick(game,delta)
	DetailDeployments.tick(game,delta,detail_unit_nav)
	var merchant_sea:=Merchants.has_sea_activity(game)
	var merchant_distances: PackedInt32Array=ensure_sea_distances() if merchant_sea else PackedInt32Array()
	var trade_passable=func(_team,p):return army_can_traverse(p)
	preload("res://scripts/village_economy.gd").tick(game,delta,district_land_path,army_can_traverse)
	ModernFreight.tick_rail(game,delta,merchant_land_path)
	Merchants.tick(game,delta,merchant_land_path,trade_passable,grid if merchant_sea else [],merchant_distances,Callable(),func():ModernFreight.advance_shipments(game,delta,trade_passable),func(cargo):ModernFreight.receive(game,cargo,merchant_land_path,trade_passable),ModernFreight.router)
	if not game.get("ships",[]).is_empty():
		var active_embarked: bool=(settler_mode or not city_created) and settler.get("embarked")!=null
		Naval.tick_fleet(game,grid,ensure_sea_distances(),delta)
		if active_embarked and not game.settlers.has(settler):
			if city_created and city_select.item_count>0:
				switch_city(city_select.selected);refresh_settler_options();update_status("The settler died when the ship sank.")
			else:
				paused=true;marker.visible=false;update_status("The settler died when the ship sank.")
		if selected_entity=="ship" and (selected_ship()==null or float(selected_ship().get("hp",0))<=0):
			selected_entity="city" if city_created and not settler_mode else "settler";ship_command_mode=false
	var peace:=Diplomacy.peace(game)
	if not peace:
		for attack:Dictionary in game.get("raidsV276",[]):
			if not attack.get("capital_assault",false) or float(game.time)-float(attack.start)<float(attack.eta):continue
			for capital:Dictionary in game.cities:
				if capital.id!=attack.to:continue
				var terrain_cache:Dictionary={}
				preload("res://scripts/city_properties.gd").refresh_civic_enclosure(game,capital,func(x,z):return ai_defense_terrain(capital,x,z,terrain_cache).kind)
				break
	if game.get("playerHero",{}).has("passage"):JourneyUI.advance(self,delta)
	elif game.get("playerHero",{}).has("localWalk"):PlayerMap.advance_local(self,game.playerHero,delta)
	Heroes.tick(game,delta,peace,merchant_land_path,army_can_traverse,grid,Grid.COLS,sea_distances)
	for message in Raids.tick(game,delta,peace,start_raid_battle):
		TownNotices.world_message(game,message)
		update_status(message.text)
	for message in preload("res://scripts/army_pay.gd").tick(game,delta):
		TownNotices.world_message(game,message)
		update_status(message.text)
	start_camp_assault()
	mythic_world.simulation_step(delta)
	# Execute approved rural orders on the main thread, never from a background town job.
	if float(game.time)>=float(game.get("villagePlanReviewV1",0)):
		game.villagePlanReviewV1=game.time+20.
		for home:Dictionary in game.cities:
			if int(home.team)==0 and home.has("villageOrderV1"):
				preload("res://scripts/village_charter.gd").tick(self,home)
	TownNotices.observe(game)
	preload("res://scripts/town_days.gd").tick(game,self)
	resident_simulation.tick(game,delta,peace,city_runtimes)
	if migration_active():follow_migration_band()
	else:end_migration()
	# Reserve at most one newly founded rival city per frame. Its building
	# planner remains paused until the real corridor has been surveyed.
	for pending_city in game.cities:
		if pending_city.get("reservePendingV168",false):
			initialize_ai_defense_reserve(pending_city);pending_city.erase("reservePendingV168");break
	Roads.decay(game,delta)
	tick_auto_explore(delta)
	game.visionClock=float(game.get("visionClock",0))+delta
	if game.visionClock>=3.0:
		game.visionClock=0.0
		refresh_visibility(aside.live())
	autosave_clock+=delta
	if save_thread!=null:finish_background_save()
	if autosave_clock>=300.0 and not autosave_pending:
		autosave_clock=0.0;autosave_pending=true
		update_status("Autosaving…")
		call_deferred("run_autosave")
	for person in game.settlers:
		if not person.get("landed",false) or person.get("localTarget")==null:continue
		var nav: Variant=ensure_settler_navigation(person)
		if nav==null:continue
		nav.trail_time=elapsed
		var selected_person: bool=int(person.team)==0 and (not city_created or settler_mode) and int(person.id)==int(settler.id)
		if nav.move(person,person.localTarget,delta,3.0,false,true):
			person.localTarget=null
			if selected_person:
				site_position=Vector2(roundf(person.x),roundf(person.z))
				update_status("The settler has arrived. Press the button to choose the town site.")
		if selected_person and detail_mode and not detail_inspection:
			detail_root.person.position=Vector3(person.x,maxf(0,detail_root.display_height(person.x,person.z)),person.z)
	for army in game.armies:
		if army.get("hiddenInBandV274",false):continue
		if army_in_battle(army):army.path=[];continue
		if not refresh_ford_route(army,true):continue
		var steps:=Movement.advance_army(game,army,delta,false,func(_team,p):return army_can_traverse(p),route_speed,func(a,b):Roads.record_step(game,a,b,"army",game.time))
		for step in steps:
			if step.reveal:
				Campaign.reveal(game,int(army.team),step.to.x,step.to.y)
				if int(army.team)==0:refresh_fog()
				collect_discovery(int(army.team),{"c":step.to.x,"r":step.to.y})
	finish_rallies()
	var captured_settlers:=BattleSiege.capture_settlers(game)
	for captured in captured_settlers:
		if int(captured.team)==0 and int(captured.id)==int(settler.get("id",-1)):
			if detail_mode and battle_view==null:toggle_detail()
			if city_created and int(game.cities[active_city_index].team)==0:
				settler_mode=false;selected_entity="city"
				var home: Dictionary=game.cities[active_city_index]
				player=Vector2i(int(home.c),int(home.r));prepare_city_navigation(home)
			else:select_after_city_loss(captured)
			refresh_settler_options();update_status("The settler was captured.")
	tick_field_battle(delta)
	refresh_raid_button()
	# During the migration rival settlers must plan before any city exists.
	if game.cities.is_empty() and float(game.time)-float(game.get("lastAIResearchPlan",0))>=12.0:
		game.lastAIResearchPlan=game.time
		for team in range(1,game.ages.size()):manage_ai_settlers(team)
	if not game.cities.is_empty():
		HarborRoad.tick(self)
		var scheduled:=scheduled_cities(delta)
		var plan:=Lumber.Batch.new()
		var max_step:=maxf(delta,background_economy_interval*2)
		for town:Dictionary in scheduled:
			if not aside.live() or is_same(town,focused_town):add_town_to_plan(plan,town,max_step)
		plan.solve()
		for city:Dictionary in scheduled:
			if aside.live() and not is_same(city,focused_town):aside.submit(step_town_aside.bind(city,max_step),false,city)
			else:step_town(city,plan,max_step)
		if aside.busy() and not aside.walls_due:
			aside.walls_due=true;aside.submit(func():advance_historic_wall_surveys(.05);aside.walls_due=false)
		update_active_city_visuals(delta)
		move_visible_people(delta)
		ArmyRecovery.tick(game,delta)
		# Rival realms plan every 12 s, one realm per frame so the planning burst
		# does not land in a single frame.
		Strategy.schedule(game,ai_plan_queue)
		if not ai_plan_queue.is_empty() and claim_heavy_slot():
			var team:int=ai_plan_queue.pop_front()
			if team<game.ages.size():
				var coastal:=ai_has_coastal_county(team)
				Strategy.review(game,team,coastal)
				review_charters(team)
				AIResearch.plan(game,team,coastal)
				manage_ai_settlers(team)
				var frontier:=GrowthBalance.frontier_pressure(int(game.ages[team]),int(territory_allocation.get("controlled_land",0)),int(territory_allocation.get("land_count",0)))
				for town in game.cities:
					if int(town.team)==team:
						if not town.get("reservePendingV168",false):town.ruralPlanDue=true
						AIHousing.plan(game,town)
						AISettlement.recruit(game,town,frontier)
				RealmNews.tick(game,team)
				AIMilitary.plan_war(game,team,merchant_land_path)
				AIMilitary.scout(game,team,army_can_traverse,merchant_land_path,func(t,p):return Campaign.visible_now(game,t,p))
				AIMilitary.plan_attack(game,team,merchant_land_path)
				if "shipbuilding" in game.research[team].known:AINavy.plan(game,team,grid,ensure_sea_distances(),army_can_traverse,merchant_land_path,territory_allocation.get("national",{}),prepare_ai_settlement_cell,ai_sea_site_ok)
		var previous_age:=DetailView.Period.campaign_age(game,0)
		for research in game.research:
			if research.active!=null and float(research.get("discoveryInsight",0))>0:
				research.progress[research.active]=float(research.progress.get(research.active,0))+float(research.discoveryInsight)
				research.discoveryInsight=0.0
		# Research progress is linear in time; four updates a second are enough.
		research_clock+=delta
		var research_events:Array=[]
		if research_clock>=RESEARCH_STEP:
			research_events=Research.tick_research(game,research_clock)
			research_clock=0.0
		if city_created and DetailView.Period.campaign_age(game,0)!=previous_age and detail_mode and not settler_mode and not detail_inspection:
			var city: Dictionary=game.cities[active_city_index];var hall: Dictionary=city.economy.buildings[0]
			detail_root.place_hall(hall.x,hall.z,DetailView.Period.campaign_age(game,0),float(hall.get("buildingRotationV228",0)),hall.get("houseDesignV354",{}))
			detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,0))
			clear_building_preview()
		if not research_events.is_empty():
			refresh_research_options()
			for event in research_events:
				if int(event.team)!=0:continue
				var name: String=Research.translated(Research.DATA.data.techs[event.id].name)
				update_status(("Discovery bonus: " if event.get("boost",false) else "Researched: ")+name)
				if event.get("chooseNext",false) and city_created and is_instance_valid(game_hud):
					var discovery_queue:Array=game.research[0].queue
					var suggestion:String=Research.auto_topic(game,0) if discovery_queue.is_empty() else discovery_queue[0]
					if not simulation_paused:toggle_simulation_pause()
					game_hud.research_screen.ask_next(event.id,suggestion,fpv_walker)
		research_refresh_clock += delta
		if research_refresh_clock >= 1.0:
			research_refresh_clock = 0
			update_research_status()
			update_resources_status()
			update_selected_building()
			refresh_build_info()
			refresh_army_options()
			refresh_settler_options()
	if detail_mode and detail_root!=null and not detail_inspection and (not city_created or settler_mode):
		detail_root.animate_settler(settler,elapsed)
		update_wild_tile(player,local_nav,delta,[{"x":settler.x,"z":settler.z}])
	elif detail_mode and detail_root!=null and detail_inspection:update_wild_tile(selected,null,delta)
	if detail_mode:move_wild_neighbours()
	for moving in game.settlers:
		# The web game advances settlers before AI orders are issued. Do not
		# consume part of the current frame immediately for a new migration path.
		if moving.has("aiMigrationPathIssuedAt"):
			var just_issued:bool=moving.aiMigrationPathIssuedAt==game.time;moving.erase("aiMigrationPathIssuedAt")
			if just_issued:continue
		if moving.get("embarked")==null and not refresh_ford_route(moving,true):continue
		var events:=Movement.advance_settler(moving,delta,elapsed<120.0,route_speed,func(x,y):Roads.record_step(game,x,y,"settler",game.time),func(next):return next.get("fantasyPassage",false) or army_can_traverse(next))
		if not events.is_empty():
			settler_local_navs.erase(str(int(moving.id)))
			for event in events:
				Campaign.reveal(game,int(moving.team),event.to.x,event.to.y)
				collect_discovery(int(moving.team),{"c":event.to.x,"r":event.to.y})
			if int(moving.team)==0:refresh_fog()
			if int(moving.team)==0 and (not city_created or settler_mode) and int(moving.id)==int(settler.id):
				player=Vector2i(int(moving.c),int(moving.r))
				if moving.path.is_empty() and city_created:announce_arrival(moving,true)
				else:update_status("On the way; %d tiles left." % moving.path.size())
			elif int(moving.team)==0 and city_created and moving.path.is_empty():announce_arrival(moving,false)
	if migration_active():follow_migration_band()
	update_marker()
	update_army_markers()
	update_landmark_markers()
	update_landmark_glow()
	update_raid_markers()
	update_merchant_markers()
	update_ship_markers()
	city_marker_clock+=delta
	if city_marker_clock>=BACKGROUND_CITY_INTERVAL:
		city_marker_clock=fmod(city_marker_clock,BACKGROUND_CITY_INTERVAL)
		update_city_markers()
	update_other_settler_markers()
	update_world_roads()
	update_territory_visual()


func start_generation() -> void:
	if generation_thread!=null:return
	pending_uduoru=false
	if detail_mode:toggle_detail()
	pending_tempo=tempo_select.get_item_metadata(tempo_select.selected)
	var value:=seed_input.text.strip_edges()
	var world_seed:=Campaign.seed_from_text(value) if not value.is_empty() else (randi() & 0x7fffffff)
	begin_world_generation(world_seed)

func start_uduoru() -> void:
	if generation_thread!=null:return
	if detail_mode:toggle_detail()
	pending_uduoru=true
	pending_size=2;pending_teams=2
	pending_colors=Setup.PALETTE.duplicate()
	pending_difficulty="normal";pending_world_type="tectonic"
	pending_tempo=tempo_select.get_item_metadata(0)
	seed_input.text=str(Uduoru.SEED)
	begin_world_generation(Uduoru.SEED)

func choose_uduoru(plan:String) -> bool:
	if not Uduoru.choose(game,plan):return false
	var city:=Uduoru.city_for(game)
	if plan=="watch":
		city.laborPriority="defense"
		var runtime:=ensure_city_runtime(city)
		runtime.nav.rebuild(city.economy.buildings,city.world.resources)
		if detail_mode and player==Uduoru.TILE:
			detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,0))
	if simulation_paused:toggle_simulation_pause()
	update_resources_status()
	return true

func begin_world_generation(world_seed: int,saved_world: Dictionary={}) -> void:
	if is_instance_valid(fpv_walker):fpv_walker.reset_campaign()
	if is_instance_valid(game_hud) and game_hud.has_node("HeroJourney"):game_hud.get_node("HeroJourney").hide()
	aside.forget()
	campaign_pick.clear()
	if generation_thread!=null:return
	paused=true
	generate_button.disabled=true
	var message: String="Creating the world…" if saved_world.is_empty() else "Loading the saved world…"
	update_status(message,false)
	game_hud.game_menu.show_world_loading(message)
	if DisplayServer.get_name()!="headless":
		DetailView.request_nature_assets()
		DetailGroundMaterial.request_assets()
	generation_thread=Thread.new()
	var result:=generation_thread.start(Callable(self,"generate_worker").bind(world_seed,saved_world,pending_world_type,pending_size,pending_teams,pending_uduoru))
	if result!=OK:generation_failed("The world could not start loading. Try again.")

func world_source(value: int,world_type: String,open_sea:=true) -> Dictionary:
	# Both workers use the same seeded fields. Each caller resizes its own copy.
	var key: Array=[value,world_type,open_sea]
	world_source_lock.lock()
	if world_source_key!=key:
		match world_type:
			"inland":world_source_data=preload("res://scripts/legacy_world.gd").new(value).generate()
			"continents":world_source_data=preload("res://scripts/continent_world.gd").new(value,open_sea).generate()
			_:world_source_data=WorldGenerator.new(value).generate()
		world_source_key=key
	var data:=world_source_data.duplicate()
	world_source_lock.unlock()
	return data

func make_map_preview(seed_text: String,world_type: String,size_index: int) -> Image:
	var data:=world_source(Campaign.seed_from_text(seed_text),world_type)
	var size: Vector2i=Setup.SIZES[size_index]
	Setup.resize_world(data,size)
	Variety.apply(data,size)
	return Setup.map_preview(data,size)

func generate_worker(value: int,restored: Dictionary={},world_type:="tectonic", size_index:=2, team_count:=4, scenario:=false) -> void:
	if restored.get("generatedWorldV331") is Dictionary and restored.generatedWorldV331.get("payload") is String:
		var imported:=WebSave.world(restored)
		if imported.has("error"):call_deferred("generation_failed",str(imported.error));return
		call_deferred("finish_generation",imported);return
	if not restored.is_empty():
		world_type=str(restored.get("type","tectonic"))
		size_index=clampi(int(restored.get("mapSizeIndex",2)),0,2)
		team_count=restored.ages.size()
	var dimensions: Vector2i=Setup.SIZES[size_index]
	# Old saves reconstruct geography from their seed. The fixed Uduoru
	# scenario also relies on the original positions of its landmarks.
	var version := Variety.VERSION if restored.is_empty() and not scenario else int(restored.get("landscapeVersion",0))
	var data:=world_source(value,world_type,version>=3)
	Setup.resize_world(data,dimensions)
	if version > 0:
		Variety.apply(data,dimensions,version)
	data.mapSizeIndex=size_index
	if (restored.is_empty() and not scenario) or restored.get("ecologyVersion",0)>=1:data.ecologyVersion=1
	var eligible:=Variety.starting_land(data.heights,dimensions) if data.has("landscapeVersion") else PackedByteArray()
	var spacing:=28.0*dimensions.x/Grid.BASE_COLS
	data.coastal_starts=Coastal.choose(dimensions.x,dimensions.y,data.heights,data.starts,spacing,team_count,eligible)
	if data.coastal_starts.size()!=team_count:
		data.coastal_starts=Coastal.choose(dimensions.x,dimensions.y,data.heights,data.starts,spacing*0.5,team_count,eligible)
	if data.coastal_starts.size()!=team_count:
		call_deferred("generation_failed","No suitable starting sites were found. Try another seed.")
		return
	if dimensions==Vector2i(Grid.COLS,Grid.ROWS):
		finish_geography(data,value,world_type)
	data.world_type=world_type
	call_deferred("finish_generation", data)

static func finish_geography(data: Dictionary,value: int,world_type: String) -> void:
	var planet: bool = data.get("landscapeVersion",0)>=2
	data.heights = preload("res://scripts/legacy_world.gd").plateau(data.heights,data.coastal_starts) if not planet and world_type=="inland" else Coastal.apply_plateaus(data.heights,Grid.COLS,Grid.ROWS,data.coastal_starts)
	if data.has("ecologyVersion"):LivingAtlas.fjord_relief(data)
	data.grid = prepare_geography(data.heights,value,data.coastal_starts,world_type,data.has("landscapeVersion"),data.moisture if planet else PackedFloat32Array())
	if data.has("ecologyVersion"):LivingAtlas.prepare(data)

func finish_generation(data: Dictionary) -> void:
	var enter_uduoru:=pending_uduoru and pending_load.is_empty()
	pending_uduoru=false
	background_city_cursor=0;city_marker_clock=0.0;background_city_credit=0.0
	resident_simulation=new_resident_simulation();urban_title_cache.clear();ResidentialGrowth.Streets.lane_caches.clear();ai_plan_queue.clear()
	generation_thread.wait_to_finish()
	generation_thread = null
	outer_ring_surveys.clear()
	Grid.set_size(Setup.SIZES[int(data.get("mapSizeIndex",2))])
	if not data.has("grid"):finish_geography(data,int(data.seed),str(data.world_type))
	heights = data.heights
	heat = data.heat
	moisture = data.moisture
	latitudes = data.lat
	grid = data.grid
	migration_landscape_index=MigrationLandscape.prepare(grid)
	starts = freshwater_migration_anchors(data.coastal_starts,data.has("landscapeVersion"),data.get("landscapeVersion",0)>=2) if pending_load.is_empty() and not enter_uduoru else data.coastal_starts
	failed_shore_surveys.clear()
	sea_basins=PackedInt32Array()
	sea_distances=PackedInt32Array()
	player = Vector2i(int(starts[0].c), int(starts[0].r))
	selected=player;settler_command_mode=false
	game = Campaign.create_game(int(data.seed),starts,str(data.get("world_type","tectonic")))
	game.tempo=pending_tempo
	game.mapSizeIndex=int(data.get("mapSizeIndex",2))
	if data.has("landscapeVersion"): game.landscapeVersion=data.landscapeVersion
	if data.has("ecologyVersion"):game.ecologyVersion=data.ecologyVersion
	if data.get("landscapeVersion",0)>=2: game.geographyVersion=7
	game.teamColors=pending_colors.duplicate() if pending_load.is_empty() else pending_load.game.get("teamColors",Setup.PALETTE).duplicate()
	Setup.set_colors(game.teamColors)
	game.difficulty=pending_difficulty
	game.seedInputText=seed_input.text.strip_edges()
	game.gameIdV1=SaveShelf.fresh_id()
	Campaign.apply_coastal_starts(game,starts)
	game.migrationV274 = {"until":120}
	game.peaceUntilV276 = 1200
	game.landmarks=Discoveries.create_landmarks(grid,int(game.seed),starts)
	if game.has("ecologyVersion") and pending_load.is_empty():LivingAtlas.bind_sites(game,grid,true)
	initialize_living_map()
	landmark_stamp=""
	if world_vegetation!=null:world_vegetation.reset_chunks()
	if game_hud!=null:game_hud.minimap.base_seed=null;game_hud.minimap.fog_stamp=""
	follow_migration_band()
	settler = game.settlers[0]
	road_visual_stamp=""
	territory_stamp="";territory_visual_stamp="";territory_allocation={}
	city_created = false
	settler_mode=false;selected_entity="settler";settler_select_stamp="";waiting_band=-1
	settler_local_navs.clear()
	if settler_row!=null:settler_row.visible=false
	active_city_index=0;city_select_stamp=""
	if city_row!=null:city_row.visible=false
	city_runtimes.clear();district_agents.clear();detail_unit_navs.clear();merchant_path_cache.clear();merchant_land_regions.clear()
	army_command_mode=false
	if army_row!=null:army_row.visible=false
	autosave_clock=0.0;autosave_pending=false
	simulation_paused=false
	simulation_pause_button.text="Pause the game"
	labor_dialog.hide();resources_dialog.hide();training_dialog.hide()
	selected_world = {}
	site_position = Vector2.ZERO
	research_row.visible = false
	research_label.visible = false
	resources_label.visible = false
	resources_button.visible = false
	build_row.visible = false
	city_nav = null
	city_river_nav = null
	for a in game.settlers: Campaign.reveal(game,int(a.team),int(a.c),int(a.r))
	elapsed=0.0
	if is_instance_valid(terrain):terrain.queue_free()
	if not pending_load.is_empty():BridgeRules.restore(grid,pending_load.game.get("cities",[]))
	build_world(pending_load.get("game",{}))
	if not is_instance_valid(fog):build_fog()
	else:refresh_fog()
	if not is_instance_valid(marker):
		build_marker()
		var layer:=game_hud.get_parent()
		fantasy_sites.install_ui(layer)
		mythic_world.install_ui(layer)
		layer.move_child(game_hud.legacy_panel,layer.get_child_count()-1)
	camera_target = cell_position(player)+Vector3(1,0,1)
	update_camera()
	update_marker()
	paused = false
	generate_button.disabled = false
	if not pending_load.is_empty():
		apply_loaded_game()
	else:
		autosave_suspended=false
		if enter_uduoru and Uduoru.start(self):
			simulation_paused=true
			simulation_pause_button.text="Resume the game"
		elif enter_uduoru:
			update_status(tr("The Uduoru scenario could not find a valid starting site."))
		else:
			update_status("The new world is ready; choose a destination for the settler.")
	ensure_sea_distances()
	game_hud.game_menu.finish_world_loading()

func _exit_tree() -> void:
	aside.close()
	economy_compute.stop()
	if generation_thread != null and generation_thread.is_started():
		generation_thread.wait_to_finish()
	if save_thread!=null:save_thread.wait_to_finish();save_thread=null
	for feature in [fantasy_sites,mythic_world]:
		if feature.get_parent()==null:feature.free()
	clear_detail_landscape_cache()
	DetailView.clear_baked_buildings()
	DetailView.HousePlanModel.clear_cache()
	DetailView.finish_asset_requests()
	DetailGroundMaterial.finish_requests()
	preload("res://scripts/folk.gd").finish_requests()
	preload("res://scripts/gate_leaves.gd").release_templates()



static func prepare_geography(world_heights: PackedFloat32Array, seed_value: int, world_starts: Array,world_type:="tectonic",expanded:=false,rainfall:=PackedFloat32Array()) -> Array:
	var planet := not rainfall.is_empty()
	var cells: Array = []
	for i in world_heights.size():
		var h: float = world_heights[i]
		var c:=i%Grid.COLS;var r:=floori(float(i)/Grid.COLS)
		var cell:Dictionary={"c":c,"r":r,"h":h,"land":h>=1.0,"mountain":h>30.0}
		if planet:
			# Migration indexes forest edges before the first detail tile opens.
			cell.biome="sea" if h<1. else "hills" if cell.mountain else "forest" if woodland(cell,rainfall[i],seed_value) else "plains"
		elif world_type in ["inland","continents"]:
			cell.legacyBiomeV250=true;cell.biome="sea" if h<1 else "hills" if h>30 else "forest" if Geography.noise(c+40,r+60,seed_value)>0.55 else "plains"
		cells.append(cell)
	if not planet and world_type=="inland":preload("res://scripts/legacy_world.gd").legacy_rivers(cells,seed_value,world_starts,expanded)
	else:
		var extend_streams := expanded and world_type!="inland"
		Geography.drainage(cells,seed_value,world_starts,true,planet or world_type!="continents",extend_streams,rainfall)
		Geography.lake_outlets(cells,seed_value,world_starts)
	Geography.open_starting_passages(cells,world_starts,120,expanded)
	var deposit_kinds: Array=[]
	for type in CityRules.DATA.data.good_buildings:
		var deposit: Variant=CityRules.DATA.data.good_buildings[type].get("deposit")
		if deposit!=null and deposit!="grain" and deposit not in deposit_kinds:deposit_kinds.append(deposit)
	var counter:=0
	for cell in cells:
		cell.deposits={}
		if cell.land and not cell.mountain and not deposit_kinds.is_empty():
			cell.deposits[deposit_kinds[counter%deposit_kinds.size()]]=true;counter+=1
	Fisheries.initialize(cells,seed_value)
	return cells


# Only populated detail-to-detail transitions supply a previous view.
# The same tile keeps its existing scene objects when it changes roles.
var previous_detail_tile: Node3D
## The grass around the camera belongs to no single tile; see near_meadow.gd.
const NearMeadow=preload("res://scripts/near_meadow.gd")
var near_meadow: Node3D
## Where the middle of the scene has moved since the map was opened, in metres.
var scene_origin:=Vector2.ZERO

func settle_scene(center: Vector2i,crossing: bool) -> void:
	if crossing and is_instance_valid(near_meadow):
		scene_origin+=Vector2(center-near_meadow.centre_tile)*NearMeadow.TILE
	else:
		if is_instance_valid(near_meadow):near_meadow.queue_free()
		near_meadow=NearMeadow.new(self);add_child(near_meadow)
		scene_origin=Vector2.ZERO
	near_meadow.recentre(center)
	RenderingServer.global_shader_parameter_set(&"founders_origin",scene_origin)
	SceneLight.scene_moved()

## Bodies, clothes and movements are read from the disk while the detail map opens, not when
## the first person comes into sight.
var met_age:=-1
func meet_people() -> void:
	if not aside.live() or met_age==int(game.ages[0]):return
	met_age=int(game.ages[0])
	for body:String in ["man","woman","boy","girl"]:
		for seed_:int in 2:
			var figure:=preload("res://scripts/human_factory.gd").create(body,met_age,"",seed_)
			if figure!=null:figure.free()
	mythic_world.meet_people()

func leave_scene() -> void:
	if is_instance_valid(near_meadow):near_meadow.queue_free()
	near_meadow=null;scene_origin=Vector2.ZERO
	RenderingServer.global_shader_parameter_set(&"founders_origin",scene_origin)

func open_detail_tile_scene(at: Vector2i,world: Dictionary,context: String,empty_survey:=false,show_settler:=false) -> bool:
	var index:=at.y*Grid.COLS+at.x
	var next: Node3D
	if is_instance_valid(previous_detail_tile):
		var old: Node=previous_detail_tile.get_node_or_null("NeighborTiles")
		if old!=null and old.surface_revision==DetailNeighbors.revision(self):
			var shell: Node3D=old.tile_at(at)
			if shell!=null and int(shell.get_meta("crossings",0))==int(crossing_stamps.get(at,0)):
				var nature: Node3D=shell.get_node_or_null("Nature")
				if nature!=null:
					var known: String=nature.get_meta("detail_context","")
					if nature.tree_cell==at and known==context and (known!="landscape" or is_same(nature.world_data,world)) and shell.get_meta("visual_heights",PackedVector4Array()).size()>0:
						next=nature
				if next!=null:
					next.finish_arrival()
					next.reparent_for_tile(self);next.position=Vector3.ZERO
					for child: Node in shell.get_children():child.reparent(next,false)
					next.river_crossings=next.find_children("BridgeCrossing*","Node3D",true,false)
					shell.hide();shell.queue_free()
	detail_root=next if next!=null else DetailView.new()
	detail_root.set_meta("detail_context",context);detail_root.set_meta("crossings",DetailNeighbors.crossings(self,at))
	if next==null:
		add_child(detail_root)
		detail_root.build(grid,at.x,at.y,terrain_color(index),visual_biome(index),int(game.seed),is_forest_core(index),world,float(heat[index]),float(moisture[index]),world_height_samples,world_river_graph)
	else:
		detail_root.world_data=world
		detail_root.resources=world.resources
		if show_settler:detail_root.ensure_detail_person()
		elif not is_instance_valid(detail_root.person):
			detail_root.person=Node3D.new()
			detail_root.add_child(detail_root.person)
		detail_root.set_tile_focus(true)
	return next!=null

func sync_detail_city_scene(city: Dictionary,reused: bool) -> void:
	var age:=DetailView.Period.campaign_age(game,int(city.team))
	if not reused:detail_root.remove_meta("live_city_stamp")
	detail_root.refresh_buildings(city,age)
	detail_root.port_view.update(detail_root,city,elapsed,age)
	var training:Array=city.get("training",[])
	if city.has("districtOf"):
		for parent:Dictionary in game.cities:
			if parent.id==city.districtOf:
				training=parent.get("training",[])
				break
	detail_root.shipyard_work.update(detail_root,{"c":city.c,"r":city.r,"team":city.team,"training":training,"economy":city.economy},age)
	if not reused or detail_root.city_lights==null:
		detail_root.add_village_life(self,"city:"+str(city.id),int(city.team))

func open_selected_tile() -> void:
	rest_aside(selected);live_views.clear()
	if detail_mode or selected.x<0 or selected.y<0:return
	var key:=str(selected.x)+":"+str(selected.y)
	if not reveal_all and not game.explored[0].has(key):update_status("Discover the tile before opening it.");return
	var home:=own_city_option(selected)
	if home>=0:
		switch_city(home);toggle_detail();return
	if not crossing_border:meet_people()
	var refusal:=""
	if settler_cannot_camp():
		# The land opens as it would without the band, which is selected again afterwards.
		if selected==player:refusal=settlement_refusal(settler)
		set_band_aside()
	elif selected==player:toggle_detail();return
	world_camera_target=camera_target;world_zoom=zoom
	var index:=selected.y*Grid.COLS+selected.x
	if not game.has("tileWorlds"):game.tileWorlds={}
	var tile_world: Dictionary={};var observed_city: Dictionary={};var observed_village: Dictionary={};var observed_ruin: Dictionary={}
	detail_district={}
	if city_created and not settler_mode:
		refresh_city_territory()
		var parent:Dictionary=game.cities[active_city_index]
		var owner:Variant=territory_allocation.get("territory",{}).get(key)
		if owner!=null and int(owner.id)==int(parent.id) and int(owner.team)==0:
			var context:Variant=district_context_at(parent,selected,true)
			if context!=null and context.has("districtOf"):detail_district=context;observed_city=context;prepare_city_navigation(context)
	for landmark in game.get("landmarks",[]):
		if int(landmark.c)!=selected.x or int(landmark.r)!=selected.y:continue
		if landmark.get("destroyedV276",false):continue
		if landmark.kind=="village":observed_village=landmark
		elif landmark.kind=="ruins":observed_ruin=landmark
		break
	if observed_city.is_empty():
		var existing: Variant=DistrictContexts.at_city(game.cities,selected)
		if existing!=null and (int(existing.team)==0 or Campaign.visible_now(game,0,existing)):
			observed_city=existing
	if not observed_city.is_empty():tile_world=observed_city.world
	else:
		if not game.tileWorlds.has(key):game.tileWorlds[key]=open_detail_world(city_cell_data({"c":selected.x,"r":selected.y}),index)
		tile_world=game.tileWorlds[key]
	DetailWorldScript.ensure_sea_fish(tile_world,grid[index],int(game.seed))
	if observed_city.is_empty() and (not observed_village.is_empty() or not observed_ruin.is_empty()):
		tile_world=tile_world.duplicate(true)
		for building:Dictionary in Discoveries.village_layout(observed_village) if not observed_village.is_empty() else [{"type":"hall","x":0,"z":0,"navWidth":8,"navDepth":8}]:Builder.clear_footprint(tile_world,building)
	var empty_survey: bool=observed_city.has("districtOf") and observed_city.economy.buildings.size()==1 and observed_city.economy.buildings[0].get("virtual",false)
	var reused:=open_detail_tile_scene(selected,tile_world,DetailNeighbors.context_key(observed_city,observed_village,observed_ruin),empty_survey)
	attach_detail_neighbors(selected)
	detail_root.person.visible=false
	if not reused and observed_city.is_empty() and not observed_ruin.is_empty():detail_root.add_ruins(observed_ruin)
	if not observed_city.is_empty():
		sync_detail_city_scene(observed_city,reused)
		detail_root.refresh_resources(observed_city.world.resources,elapsed,observed_city.economy.buildings,reused and aside.live())
	elif not observed_village.is_empty():
		detail_root.set_meta("village_id",str(observed_village.id))
		if not reused:
			var buildings:=Discoveries.village_layout(observed_village)
			var age:=Discoveries.village_age(game,observed_village)
			var hall: Dictionary=buildings[0]
			detail_root.place_hall(hall.x,hall.z,age,float(hall.buildingRotationV228),hall.get("houseDesignV354",{}))
			detail_root.sync_buildings({"economy":{"buildings":buildings}},age)
			detail_root.add_village_life(self,"landmark:"+str(observed_village.id),int(observed_village.get("claimedBy",-1)) if observed_village.get("claimedBy")!=null else -1)
	terrain.visible=false;fog.visible=false;marker.visible=false
	detail_mode=true;detail_inspection=true;army_command_mode=false;settler_command_mode=false
	if not detail_district.is_empty():selected_entity="city";selected_building_index=-1
	army_row.visible=false;settler_row.visible=false;found_button.visible=false;build_row.visible=not detail_district.is_empty()
	start_detail_view(selected,Vector3.ZERO);detail_button.text="Back to the world map"
	update_camera();update_army_markers();update_city_markers();update_landmark_markers();update_raid_markers();update_merchant_markers();update_ship_markers();update_other_settler_markers();update_world_roads();update_territory_visual()
	if not refusal.is_empty():update_status(refusal)
	elif grid[index].has("ecotype"):show_tile_info(selected)
	else:update_status("Tile %d:%d · detail map." % [selected.x+1,selected.y+1])

## Work beside the picture goes on when a border is crossed. Only a town that comes into
## focus must finish its own step first: from then on the main thread runs it.
func rest_aside(tile:Vector2i) -> void:
	aside.pause()
	for city:Dictionary in game.get("cities",[]):
		if DistrictContexts.existing(city,tile)==null:continue
		if not is_same(city,focused_town):aside.hand_over(city)
		return

## The next tile is being opened; what the worker still has to do can wait.
var crossing_border:=false
func toggle_detail(crossing_to_neighbor:=false) -> void:
	if crossing_to_neighbor or crossing_border:aside.pause()
	else:
		aside.drain()
		if not detail_mode:meet_people()
	live_views.clear()
	if is_instance_valid(town_tool):town_tool.cancel()
	if battle_view!=null:
		if game.battle.get("result")!=null:close_battle_view()
		return
	if not detail_mode:
		detail_inspection=false
		if not city_created and not settler.path.is_empty():
			update_status("Wait for the settler to arrive.")
			return
		if settler_cannot_camp():
			# The map opens where the band is. Its own town opens as a town; on other land
			# the player sees the place and learns why no town can stand there.
			var home:=own_city_option(player)
			if home<0:
				selected=player;open_selected_tile();return
			var band:=int(settler.id)
			switch_city(home);waiting_band=band
		world_camera_target = camera_target
		world_zoom = zoom
		var index := player.y*Grid.COLS+player.x
		var tile_world: Dictionary
		if city_created and not settler_mode:
			tile_world=game.cities[active_city_index].world
		else:
			if not game.has("tileWorlds"):game.tileWorlds={}
			var key:=str(player.x)+":"+str(player.y)
			if not game.tileWorlds.has(key):
				var temp_city={"c":player.x,"r":player.y}
				var cell:=city_cell_data(temp_city)
				game.tileWorlds[key]=open_detail_world(cell,index)
			tile_world=game.tileWorlds[key]
		var city_view: Variant=game.cities[active_city_index] if city_created and not settler_mode else null
		var reused:=open_detail_tile_scene(player,tile_world,DetailNeighbors.context_key(city_view,null,{}),false,city_view==null)
		attach_detail_neighbors(player)
		detail_root.person.visible=city_view==null
		site_position = Vector2(float(settler.get("x",0)),float(settler.get("z",0)))
		terrain.visible = false
		fog.visible = false
		marker.visible = false
		detail_mode = true
		army_command_mode=false
		army_row.visible=false
		if not city_created or settler_mode:settler.landed=true
		if not city_created or settler_mode:prepare_local_navigation()
		found_button.visible = not city_created or settler_mode
		settler_row.visible=false
		if city_created and not settler_mode:
			var city: Dictionary = game.cities[active_city_index]
			prepare_city_navigation(city)
			sync_detail_city_scene(city,reused)
			detail_root.refresh_resources(city.world.resources,elapsed,city.economy.buildings,reused and aside.live())
			build_row.visible = true
		var focus:=Vector3(float(settler.get("x",0)),0,float(settler.get("z",0)))
		if city_created and not settler_mode:
			var hall: Dictionary=game.cities[active_city_index].economy.buildings[0]
			focus=Vector3(hall.x,0,hall.z)
		start_detail_view(player,focus)
		detail_button.text = "Back to the world map"
		update_status("Detail map opened.")
	else:
		if is_instance_valid(fpv_walker):fpv_walker.on_detail_closed()
		cancel_build_placement()
		selected_building_index=-1
		update_selected_building()
		# Adjacent views keep this root and move its meshes to different parents.
		# Restore the originals before any reparent, including a failed crossing.
		terrain3d_controller.release_detail()
		if not crossing_to_neighbor:detail_root.queue_free();leave_scene()
		detail_root = null
		detail_district={}
		if selected_entity=="detail_unit":selected_entity="army" if selected_army()!=null else "city"
		detail_unit_source=-1;detail_unit_order=false
		if not crossing_to_neighbor and city_created and not settler_mode:prepare_city_navigation(game.cities[active_city_index])
		if not crossing_to_neighbor:
			terrain.visible = true
			fog.visible = not reveal_all
			marker.visible = true
		detail_mode = false
		detail_inspection=false
		army_row.visible=city_created and not settler_mode
		settler_row.visible=city_created
		found_button.visible = false
		build_row.visible = false
		camera_target = world_camera_target
		zoom = world_zoom
		map_change_time=0.0 if crossing_to_neighbor else MAP_CHANGE_DURATION
		map_change_start=0.86 if world_zoom<18.0 else 0.94
		if not crossing_to_neighbor:bring_band_back()
		detail_button.text = "Open the town's detail map" if city_created and not settler_mode else "Open the settler's detail map"
		update_status("Choose a destination for the settler." if not city_created or settler_mode else "Choose an army and its destination.")
	if crossing_to_neighbor:return
	update_camera()
	update_marker()
	update_army_markers()
	update_landmark_markers()
	update_raid_markers()
	update_merchant_markers()
	update_city_markers()
	update_other_settler_markers()
	update_world_roads()
	update_territory_visual()


func local_dry(x: float,z: float) -> bool:
	return DetailTerrainScript.detail_height(detail_root.heights,x,z)>0.2 and detail_root.display_height(x,z)>0.05 and river_navigation_for(player.x,player.y,detail_root.heights).passable(x,z) and not cliff_ground.blocks(Grid.center(player.x,player.y)+Vector2(x/4.5,z/3.9))

func select_city_site() -> void:
	if migration_active() and not city_created:
		update_status(tr("Discover Settled Villages before founding your first city."))
		return
	if not detail_mode or detail_inspection or (city_created and not settler_mode): return
	if settler.get("localTarget") != null:
		update_status("Wait for the settler to arrive.")
		return
	site_position = Vector2(roundf(settler.x),roundf(settler.z))
	var occupied:=false
	for city in game.cities:
		if int(city.c)==int(settler.c) and int(city.r)==int(settler.r):occupied=true;break
	refresh_city_territory()
	var tile_key:=str(int(settler.c))+":"+str(int(settler.r))
	var territory_owned:=settlement_claimed(settler,tile_key)
	var error := Settlement.site_rule(settler,site_position,game.cities,occupied,territory_owned,local_dry,detail_root.resources,int(game.ages[settler.team]))
	if error != "" and not occupied and not territory_owned and Settlement.spaced(int(settler.c),int(settler.r),game.cities):
		# Trees, rock or water in the way: the hall takes the nearest level ground of the tile.
		var spot:=Settlement.hall_site(settler,site_position,game.cities,local_dry,detail_root.resources,int(game.ages[settler.team]))
		if spot.is_finite():site_position=spot;error=""
	if error != "":
		update_status(error + " Choose another spot on the detail map with the mouse.")
		return
	settler.x = site_position.x
	settler.z = site_position.y
	selected_world = detail_root.world_data
	var result := Settlement.found_city(game,settler,selected_world)
	if result.has("chosen"):
		update_status(result.message)
	elif result.has("city"):
		finish_city_visuals(result.city)

func finish_selected_city() -> void:
	game.migrationV274.done = true
	var site: Dictionary = settler.chosenSiteV274
	var site_tile:=Vector2i(int(site.c),int(site.r))
	if detail_mode and (detail_inspection or player!=site_tile):toggle_detail()
	settler.c=site_tile.x;settler.r=site_tile.y;settler.path=[];settler.travelClock=0.0;settler.travelDuration=0.0
	settler.landed=true;settler.localTarget=null
	settler.x=site.x;settler.z=site.z;player=site_tile
	var result := Settlement.found_city(game,settler,selected_world)
	if result.has("city"):
		finish_city_visuals(result.city,true)
		if not detail_mode:camera_target=cell_position(player);world_camera_target=camera_target;update_camera()
		for army in game.armies:
			if int(army.team)==int(result.city.team):army.erase("hiddenInBandV274")
		refresh_army_options()

func finish_city_visuals(city: Dictionary,from_migration:=false) -> void:
	settler_local_navs.erase(str(int(settler.get("id",-1))))
	city_created = true
	settler_mode=false;selected_entity="city"
	active_city_index=game.cities.find(city)
	player=Vector2i(int(city.c),int(city.r));selected=player
	refresh_city_territory()
	if not detail_mode:detail_button.text="Open the town's detail map"
	if from_migration:
		for army in game.armies:
			if int(army.team)==int(city.team):army.c=city.c;army.r=city.r;army.path=[];army.travelClock=0.0;break
	army_row.visible=not detail_mode
	refresh_army_options()
	found_button.visible = false
	prepare_city_navigation(city)
	build_row.visible = detail_mode
	refresh_city_options()
	refresh_settler_options()
	research_row.visible = true
	research_label.visible = true
	resources_label.visible = true
	resources_button.visible = true
	refresh_research_options()
	update_research_status()
	if detail_mode:
		var hall: Dictionary = city.economy.buildings[0]
		detail_root.place_hall(hall.x,hall.z,DetailView.Period.campaign_age(game,int(city.team)),float(hall.get("buildingRotationV228",0)),hall.get("houseDesignV354",{}))
		detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
		detail_root.add_village_life(self,"city:"+str(city.id),int(city.team))
		camera_target=Vector3(hall.x,0,hall.z)
		update_camera()
	update_status("Founded " + city.name + ".")


func attach_detail_neighbors(center: Vector2i) -> void:
	var previous:=previous_detail_tile
	previous_detail_tile=null
	settle_scene(center,is_instance_valid(previous))
	var old_neighbors: Node=previous.get_node_or_null("NeighborTiles") if is_instance_valid(previous) else null
	var can_reuse: bool=old_neighbors!=null and old_neighbors.surface_revision==DetailNeighbors.revision(self)
	var roads: Node3D=previous.get_node_or_null("DetailRoads") if can_reuse else null
	if roads!=null:
		roads.reparent(detail_root,false)
		roads.recenter(center)
	else:
		roads=Node3D.new();roads.name="DetailRoads";roads.set_script(DetailRoads);roads.host=self;roads.center=center
		detail_root.add_child(roads)
	var trails:=DetailTrails.lay(detail_root,self,center)
	roads.set_paving_exclusion(center,trails.paved_coverage)
	if can_reuse:
		for node_name: String in ["AmbientLife","LandOffers"]:
			var helper:=previous.get_node_or_null(node_name)
			if helper!=null:
				helper.hide();previous.remove_child(helper);helper.queue_free()
	var travellers: Node3D=previous.get_node_or_null("DetailTravellers") if can_reuse else null
	if travellers!=null:
		travellers.recenter(detail_root,center)
	else:
		travellers=Node3D.new();travellers.name="DetailTravellers";travellers.set_script(preload("res://scripts/detail_travellers.gd"));detail_root.add_child(travellers);travellers.setup(self,center)
	var neighbors:=Node3D.new();neighbors.name="NeighborTiles";neighbors.set_script(DetailNeighbors)
	detail_root.add_child(neighbors);neighbors.setup(self,center,previous)
	if is_instance_valid(previous):
		if previous.get_parent()==self:
			previous.hide();previous.queue_free()
		else:
			# Land offers and highlighted units are owned by the active view only.
			previous.remove_meta("landStamp")

# A neighbouring tile can already be visible in the detail view. Move the
# survey there before starting a drag or confirming a site. Hovering must not
# create districts, reserve goods or change the player's active city.
func build_tile_error(tile:Vector2i)->String:
	var key:=DistrictContexts.key(tile)
	if tile.x<0 or tile.y<0 or tile.x>=Grid.COLS or tile.y>=Grid.ROWS or (not reveal_all and not game.explored[0].has(key)):
		return tr("Explore this tile before building here.")
	var town:Dictionary=game.cities[active_city_index]
	if tile==Vector2i(town.c,town.r):return ""
	var holder:Variant=territory_allocation.get("territory",{}).get(key)
	if holder==null or int(holder.id)!=int(town.id) or int(holder.team)!=0:
		return tr("This tile is outside the selected city's territory.")
	return ""

func focus_build_site(hit:Dictionary,touch:bool)->void:
	var point:=Vector2(hit.x,hit.z)
	var delta:=Vector2i(((point+Vector2(112.5,97.5))/Vector2(225.,195.)).floor())
	var next:Vector2i=(selected if detail_inspection else player)+delta
	refresh_city_territory()
	var reason:=build_tile_error(next)
	if not custom_plot_vertices.is_empty():reason=tr("Finish this plot on the same tile.")
	if not reason.is_empty():
		clear_building_preview()
		build_preview_blocked=true
		build_preview_note=reason
		update_status(reason)
		return
	var before:=camera_target
	camera_target=Vector3(point.x,0.,point.y)
	if not transition_detail_tile(next,delta):
		camera_target=before
		update_camera()
		return
	if not build_placement_mode:return
	var local:=point-Vector2(delta)*Vector2(225.,195.)
	var screen:=camera.unproject_position(Vector3(local.x,detail_rendered_height(local.x,local.y),local.y))
	var kind:String=build_select.get_item_metadata(build_select.selected)
	if touch and offer_draft.is_empty() and not wall_drawing_active() and kind!="field":
		stage_touch_build(screen,local,false)
	else:
		update_building_preview(screen)
	if kind=="field":update_status(tr("Drag to mark a field on this tile."))

func transition_detail_tile(next: Vector2i,delta: Vector2i) -> bool:
	if not detail_mode or battle_view!=null or not is_instance_valid(detail_root):return false
	if next.x<0 or next.x>=Grid.COLS or next.y<0 or next.y>=Grid.ROWS:return false
	if not reveal_all and not game.explored[0].has(str(next.x)+":"+str(next.y)):return false
	# Keep the selected tool across an owned border, never a partial drawing.
	var resume_build:=build_placement_mode and can_build_on_detail() and custom_plot_vertices.is_empty() and field_drag_start==null and house_gate_anchor==null and wall_stroke.is_empty()
	var previous_city:int=active_city_index
	var previous_offer:=offer_draft
	var previous_flip:=wall_interior_flipped
	var old_center: Vector2i=selected if detail_inspection else player
	var previous_target:=camera_target;var previous_zoom:=zoom
	var saved_world_target:=world_camera_target;var saved_world_zoom:=world_zoom
	previous_detail_tile=detail_root
	crossing_border=true
	toggle_detail(true);selected=next;open_selected_tile()
	crossing_border=false
	if not detail_mode:
		selected=old_center;open_selected_tile()
		if detail_mode:camera_target=previous_target;zoom=previous_zoom;update_camera()
		world_camera_target=saved_world_target;world_zoom=saved_world_zoom
		if is_instance_valid(previous_detail_tile):
			previous_detail_tile.queue_free()
			previous_detail_tile=null
		if not detail_mode:
			terrain.show()
			fog.visible=not reveal_all
			marker.show()
		return false
	world_camera_target=saved_world_target;world_zoom=saved_world_zoom
	camera_target=previous_target-Vector3(delta.x*225.0,0,delta.y*195.0)
	if resume_build and active_city_index==previous_city and can_build_on_detail():
		build_placement_mode=true
		offer_draft=previous_offer
		wall_interior_flipped=previous_flip
	# A centre change is not a new-map load or zoom transition.
	map_change_time=0.0
	detail_loading_view_id=detail_root.get_instance_id()
	detail_loading_initial=false
	var neighbors: Node=detail_root.get_node_or_null("NeighborTiles")
	if neighbors!=null:neighbors.last_target=Vector2(camera_target.x,camera_target.z)
	if is_instance_valid(detail_loading_overlay):detail_loading_overlay.hide()
	zoom=previous_zoom;update_camera()
	return true

const BORDER_SLACK:=10.0
func tile_known(tile: Vector2i) -> bool:
	return tile.x>=0 and tile.y>=0 and tile.x<Grid.COLS and tile.y<Grid.ROWS and (reveal_all or game.explored[0].has(str(tile.x)+":"+str(tile.y)))

func follow_detail_camera() -> void:
	if not detail_mode or battle_view!=null or menu_open or not is_instance_valid(detail_root):return
	var base: Vector2i=selected if detail_inspection else player
	# The edge of the known world stops the camera at once.
	var over:=Vector2i(signi(int(camera_target.x/112.5)),signi(int(camera_target.z/97.5)))
	if over==Vector2i.ZERO:return
	var held:=camera_target
	if over.x!=0 and not tile_known(base+Vector2i(over.x,0)):camera_target.x=over.x*112.25;over.x=0
	if over.y!=0 and not tile_known(base+Vector2i(over.x,over.y)):camera_target.z=over.y*97.25;over.y=0
	if camera_target!=held:update_camera()
	# Elsewhere the middle of the scene follows a little behind the border. A camera that
	# rests on the border must not switch the tiles back and forth.
	var dc:=over.x if absf(camera_target.x)>112.5+BORDER_SLACK else 0
	var dr:=over.y if absf(camera_target.z)>97.5+BORDER_SLACK else 0
	if dc==0 and dr==0:return
	if not transition_detail_tile(base+Vector2i(dc,dr),Vector2i(dc,dr)):
		camera_target.x=clampf(camera_target.x,-112.25,112.25)
		camera_target.z=clampf(camera_target.z,-97.25,97.25)
		update_camera()

# Find the live view of a visible neighbouring city without changing selection.
## Translation that also works beside the picture, where a node may not be asked.
static func said(text: String) -> String:
	return str(TranslationServer.translate(text))

func visible_city_detail(city: Dictionary) -> Node:
	if Aside.inside():return null
	if not detail_mode or not is_instance_valid(detail_root):return null
	if int(city.team)!=0 and not Campaign.visible_now(game,0,city):return null
	if (selected if detail_inspection else player)==Vector2i(int(city.c),int(city.r)):return detail_root
	var neighbors: Node=detail_root.get_node_or_null("NeighborTiles")
	if neighbors==null:return null
	for tile in neighbors.get_children():
		if tile.get_meta("coords",Vector2i(-1,-1))==Vector2i(int(city.c),int(city.r)):
			return tile.get_node_or_null("Nature")
	return null

func detail_unit_nav(tile: Vector2i,source: int) -> Variant:
	var context:Variant=DistrictContexts.at_city(game.get("cities",[]),tile);var base:Variant=null
	if context!=null:base=ensure_city_runtime(context).nav
	else:base=ensure_settler_navigation({"id":-10000000-tile.y*Grid.COLS-tile.x,"c":tile.x,"r":tile.y})
	if base==null:return null
	var key:="%d:%d:%d" % [tile.x,tile.y,source]
	if not detail_unit_navs.has(key) or int(detail_unit_navs[key].revision)!=int(base.revision):detail_unit_navs[key]={"revision":base.revision,"nav":base.clone_for_agent()}
	return detail_unit_navs[key].nav

func select_detail_unit(source: int) -> void:
	if source<0 or source>=game.units.size() or int(game.units[source].team)!=0:return
	detail_unit_source=source;detail_unit_order=false;selected_entity="detail_unit"
	var selected_unit:Dictionary=game.units[source]
	selected_unit_record=selected_unit
	var travellers:=detail_root.get_node_or_null("DetailTravellers")
	if travellers!=null:
		for key:String in travellers.entries:
			if key.begins_with("unit:"):campaign_pick.mark(travellers.entries[key].root,key=="unit:%d"%source)
	for i in army_select.item_count:
		var army_index:=int(army_select.get_item_metadata(i))
		if army_index<0 or army_index>=game.armies.size():continue
		var army:Dictionary=game.armies[army_index]
		if int(army.team)==int(selected_unit.team) and int(army.get("id",0))==int(selected_unit.get("armyId",0)):army_select.select(i);break
	selected_building_index=-1
	if game_hud!=null and game_hud.building_inspector!=null:game_hud.building_inspector.visible=false
	update_selected_building();update_status("Selected: "+str(Economy.DATA.data.troops.get(game.units[source].kind,{}).get("name",game.units[source].kind))+" · M or right-click moves.")

func detail_selection_valid()->bool:
	if detail_unit_source<0 or detail_unit_source>=game.units.size():return false
	var unit:Dictionary=game.units[detail_unit_source]
	if not is_same(unit,selected_unit_record) or int(unit.team)!=0 or float(unit.hp)<=0 or ArmyExperience.is_garrisoned(unit):return false
	var tile:Vector2i=selected if detail_inspection else player
	for army:Dictionary in game.armies:
		if int(army.team)==0 and int(army.get("id",0))==int(unit.get("armyId",0)):
			return army.get("embarked")==null and Vector2i(int(army.c),int(army.r))==tile
	return false

func order_detail_unit(point: Vector2) -> void:
	if not detail_selection_valid():return
	var unit:Dictionary=game.units[detail_unit_source];var tile:Vector2i=selected if detail_inspection else player
	var nav:Variant=detail_unit_nav(tile,detail_unit_source)
	if nav==null:update_status("Pathfinding for units is not available on this tile.");return
	var deployment:Dictionary=DetailDeployments.get_deployment(game,tile,detail_unit_source,unit)
	var travellers:Variant=detail_root.get_node_or_null("DetailTravellers");var entry:Variant=travellers.entries.get("unit:%d" % detail_unit_source) if travellers!=null else null
	if unit.kind=="scout" and not deployment.get("scoutDetailActiveV240",false) and entry!=null:
		deployment.x=entry.root.position.x;deployment.z=entry.root.position.z
	var goal:Variant=nav.nearest({"x":point.x,"z":point.y},6)
	if goal==null or nav.route(deployment,goal)==null:update_status("The unit cannot reach this spot.");return
	deployment.target=goal;deployment.manualOrder=true;detail_unit_order=false
	detail_root.Feedback.order(detail_root,Vector2(goal.x,goal.z))
	for army in game.armies:
		if int(army.team)==int(unit.team) and int(army.get("id",0))==int(unit.get("armyId",0)):
			army.path=[];army.autoExplore=false
			if unit.kind=="scout":deployment.scoutDetailActiveV240=true
			break
	update_status("The unit is moving to the chosen spot.")

func stop_detail_unit() -> void:
	if not detail_selection_valid():return
	var tile:Vector2i=selected if detail_inspection else player;var unit:Dictionary=game.units[detail_unit_source]
	var deployment:Dictionary=DetailDeployments.get_deployment(game,tile,detail_unit_source,unit)
	deployment.target=null;deployment.moving=false;detail_unit_order=false;update_status("Unit stopped.")

func select_detail_position(screen: Vector2,force_move:=false,touch_preview:=false) -> void:
	if detail_root == null: return
	if is_instance_valid(town_tool):
		town_tool.tap(screen,touch_preview)
		return
	if not build_placement_mode:
		if not force_move and not detail_unit_order and PlayerMap.pick(self,screen):return
		var local_hit:Variant=detail_point(screen)
		if (force_move or detail_unit_order) and selected_entity=="player_hero" and local_hit!=null:
			detail_unit_order=false
			PlayerMap.local_order(self,Vector2(local_hit.x,local_hit.z))
			return
		var travellers:Variant=detail_root.get_node_or_null("DetailTravellers")
		if local_hit!=null and travellers!=null:
			var point:=Vector2(float(local_hit.x),float(local_hit.z))
			if selected_entity=="detail_unit" and (force_move or detail_unit_order):order_detail_unit(point);return
			var picked:int=travellers.select_near(point,screen)
			if picked>=0:select_detail_unit(picked);return
	if city_created and not settler_mode and can_build_on_detail() and not build_placement_mode:
		if not force_move and is_instance_valid(detail_root.commons) and detail_root.commons.hit_board(camera,screen):
			var board_city:Dictionary=game.cities[active_city_index]
			open_hero_commissions(int(board_city.id),str(board_city.name))
			return
		if not force_move and is_instance_valid(detail_root.village_life) and detail_root.village_life.inspect_at(camera,screen):return
		var buildings: Array=current_build_context().economy.buildings
		var picked: int=detail_root.pick_building(camera,screen,buildings)
		if picked>=0:select_building_index(picked);return
	var hit: Variant = detail_point(screen)
	if hit == null: return
	var delta:=Vector2i(floori((float(hit.x)+112.5)/225.0),floori((float(hit.z)+97.5)/195.0))
	if delta!=Vector2i.ZERO and build_placement_mode and can_build_on_detail():
		focus_build_site(hit,touch_preview)
		return
	if delta!=Vector2i.ZERO and not build_placement_mode:
		var base:=selected if detail_inspection else player
		var next:=base+delta
		if next.x<0 or next.x>=Grid.COLS or next.y<0 or next.y>=Grid.ROWS:return
		if not reveal_all and not game.explored[0].has(str(next.x)+":"+str(next.y)):update_status("Discover the tile before opening it.");return
		var previous:=camera_target;camera_target=Vector3(float(hit.x),camera_target.y,float(hit.z))
		if not transition_detail_tile(next,delta):camera_target=previous;update_camera()
		return
	if not force_move and not build_placement_mode:
		var ruin_id: String=detail_root.get_meta("ruin_id","")
		var relic_center:Vector2=detail_root.get_meta("relic_center",Vector2.ZERO)
		if not ruin_id.is_empty() and Vector2(hit.x,hit.z).distance_to(relic_center)<=Discoveries.ENTRANCE_RADIUS:
			game_hud.dock_menu.open_ruins(ruin_id);return
		var trail: Dictionary=detail_root.trail_at(Vector2(hit.x,hit.z),elapsed)
		if not trail.is_empty():
			var hint:=tr(str(trail.species).capitalize())+" · "+(tr("Fresh tracks") if trail.fresh else tr("Older tracks"))
			if trail.watering:hint+=" · "+tr("Heading towards water")
			update_status(hint,false);return
	if detail_inspection and detail_district.is_empty():update_status("The map tile is open for viewing.");return
	if (not city_created or settler_mode) and local_nav == null: return
	var target := {"x":roundf(hit.x),"z":roundf(hit.z)}
	if city_created and not settler_mode:
		if build_placement_mode and build_select.get_item_metadata(build_select.selected)!="field":
			target={"x":hit.x,"z":hit.z}
		build_position = Vector2(target.x,target.z)
		if build_placement_mode:
			if touch_preview and offer_draft.is_empty() and build_select.get_item_metadata(build_select.selected)!="field":
				var chosen: Variant=stage_touch_build(screen,build_position)
				if chosen==null:return
				build_position=chosen
			place_city_building()
			return
		for lot: Dictionary in current_build_context().get("landOffers",[]):
			if Geometry2D.is_point_in_polygon(build_position,LandMarket.polygon(lot)):
				update_status("%s · %d × %d m · %s"%[Economy.DATA.data.buildings[lot.type].name,lot.width,lot.depth,lot.get("status","The plot is waiting for a buyer")])
				return
		if select_building_at(build_position):return
		for resource in current_build_context().world.resources:
			if resource.get("depositSite",false) and not resource.get("removed",false) and Vector2(resource.x,resource.z).distance_to(build_position)<=6:
				update_status("Deposit: %s · stock %.0f. Choose a suitable mine." % [Economy.DATA.data.resource_names.get(resource.kind,resource.kind),float(resource.amount)])
				return
		update_status("Building spot: %d, %d. Choose a building and press the build button." % [target.x,target.z])
		return
	if local_nav.route(settler,target)==null:
		update_status("The settler cannot find a way to this spot.")
		return
	settler.localTarget = target
	detail_root.Feedback.order(detail_root,Vector2(target.x,target.z))
	update_status("The settler is moving to the chosen spot.")

func select_building_at(point: Vector2) -> bool:
	selected_building_index=-1
	if game_hud!=null and game_hud.building_inspector!=null:game_hud.building_inspector.visible=false
	if selected_entity=="building":selected_entity="city"
	if not city_created or not detail_mode:
		update_selected_building()
		return false
	var buildings: Array=current_build_context().economy.buildings
	for i in range(buildings.size()-1,-1,-1):
		var b: Dictionary=buildings[i]
		if float(b.get("hp",0))<=0 or b.get("virtual",false):continue
		var size: Variant=LocalNav.clearance(b)
		var hit: bool=FarmingRules.field_contains(b,{"x":point.x,"z":point.y}) if b.type=="field" else size!=null and absf(point.x-float(b.x))<=size.rx and absf(point.y-float(b.z))<=size.rz
		if hit:
			select_building_index(i)
			return true
	update_selected_building()
	return false

func select_building_index(index: int) -> void:
	selected_building_index=index;selected_entity="building"
	update_selected_building()
	if game_hud!=null and game_hud.building_inspector!=null:game_hud.building_inspector.show_selected()

func update_selected_building() -> void:
	if selected_building_row==null:return
	if not city_created or not detail_mode or selected_building_index<0 or selected_building_index>=current_build_context().economy.buildings.size():
		selected_building_row.visible=false
		return
	var b: Dictionary=current_build_context().economy.buildings[selected_building_index]
	var d: Dictionary=Economy.DATA.data.buildings.get(b.type,{})
	var label: String=d.get("name",b.type)
	if b.get("ready",false):
		label+=" · "+str(b.get("status","Finished"))+" · labour %.2f / %.0f" % [float(b.get("assigned",0)),float(d.get("workers",0))]
	else:
		label+=" · Construction %.0f%%" % (100.0*float(b.get("progress",0))/maxf(1,float(b.get("buildTimeV1757",d.get("time",1)))*Economy.tempo_factor(game)))
	selected_building_label.text=label
	var needed: float=(float(d.get("workers",0)) if b.type in Labor.IMPLEMENTED else 0.0) if b.get("ready",false) else 1.0
	selected_worker_limit.visible=needed>0 and b.type!="hall"
	selected_worker_limit.set_block_signals(true)
	selected_worker_limit.max_value=needed
	selected_worker_limit.set_value_no_signal(0 if b.get("disabled",false) else float(b.get("workerLimit",needed)))
	selected_worker_limit.set_block_signals(false)
	selected_building_toggle.visible=b.type!="hall"
	if b.get("ready",false):selected_building_toggle.text="Resume work" if b.get("disabled",false) else "Pause work"
	else:selected_building_toggle.text="Resume construction" if b.get("disabled",false) else "Pause construction"
	selected_building_row.visible=true

func change_selected_worker_limit(value: float) -> void:
	if not city_created or not detail_mode or selected_building_index<0 or selected_building_index>=current_build_context().economy.buildings.size():return
	var building: Dictionary=current_build_context().economy.buildings[selected_building_index]
	if building.type=="hall":return
	building.workerLimit=value
	building.disabled=value==0
	Labor.allocate(game,game.cities[active_city_index])
	detail_root.Feedback.order(detail_root,Vector2(building.x,building.z))
	update_selected_building()

func toggle_selected_building() -> void:
	if not city_created or not detail_mode or selected_building_index<0 or selected_building_index>=current_build_context().economy.buildings.size():return
	var b: Dictionary=current_build_context().economy.buildings[selected_building_index]
	if b.type=="hall":return
	if b.get("disabled",false) and float(b.get("workerLimit",1))==0:
		b.workerLimit=float(Economy.DATA.data.buildings[b.type].get("workers",0)) if b.get("ready",false) else 1.0
	b.disabled=not b.get("disabled",false)
	if not b.get("ready",false):b.assigned=0.0;b.efficiency=0.0;b.workThisTick=0.0
	if b.disabled:b.status="Work paused"
	else:b.status="Work continues"
	Labor.allocate(game,game.cities[active_city_index])
	update_selected_building()

func rotate_selected_building() -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city: Dictionary=current_build_context();var buildings: Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var building: Dictionary=buildings[selected_building_index]
	var result:=BuildingOperations.rotate(game,city,building,func(x,z):return build_terrain_passable(x,z,city.team))
	if result.has("error"):update_status(result.error);return
	city_nav.rebuild(buildings,city.world.resources)
	if building.type=="hall":detail_root.place_hall(building.x,building.z,DetailView.Period.campaign_age(game,int(city.team)),float(building.get("buildingRotationV228",0)),building.get("houseDesignV354",{}))
	detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	detail_root.sync_removed_resources(city.world.resources,elapsed,buildings)
	update_selected_building();update_status("Building rotated.")

const Refit=preload("res://scripts/building_refit.gd")

func refit_selected(target:String,apply:=false)->Dictionary:
	if not city_created or not can_build_on_detail() or settler_mode:return {"error":"Choose a building in your own town."}
	var city:=current_build_context();var parent:Dictionary=game.cities[active_city_index]
	var buildings:Array=city.economy.buildings;var idx:=selected_building_index
	if idx<0 or idx>=buildings.size():return {"error":"Choose a building."}
	var source:Dictionary=buildings[idx]
	if not BuildingOperations.valid(game,city,source):return {"error":"Rebuilding is not possible right now."}
	if district_is_county(city):
		var county:=district_county_rule(city,target)
		if not county.is_empty() and not county.contains("up to 3 buildings"):return {"error":county}
	var quote:=refit_building(parent,city,idx,target,apply,city_nav,build_terrain_passable,build_site_clear)
	if not apply or quote.has("error"):return quote
	detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	detail_root.sync_removed_resources(city.world.resources,elapsed,buildings)
	update_selected_building();update_resources_status()
	update_status("The builders are refurnishing the building." if quote.reuse else "The builders are starting the rebuild on the same plot.")
	return quote

func refit_building(parent:Dictionary,city:Dictionary,idx:int,target:String,apply:bool,nav:LocalNavigation,passable:Callable,clear:Callable,layout:Dictionary={})->Dictionary:
	var buildings:Array=city.economy.buildings;var source:Dictionary=buildings[idx]
	var quote:=Refit.quote(source,target,DetailView.Period.campaign_age(game,int(city.team)),city.economy.realms[city.team].resources)
	if quote.has("error"):return quote
	var family:=str(source.get("ownerFamily",""))
	var wallet:Dictionary=parent.get("familyAccounts",{}).get(family,{})
	if source.get("tenure","")=="private":
		var fee:=FamilyBudget.price(quote.cost)
		if FamilyBudget.savings(wallet)<fee:return {"error":"The family is saving money for the rebuild."}
		quote.familyFee=fee
	elif not source.has("tenure") and not wallet.is_empty() and (source.type=="house" or target=="house") and int(game.ages[city.team])>0:
		var stock:Dictionary=city.economy.realms[city.team].resources
		var estimate:=FamilyBudget.quote(int(game.ages[city.team]),int(source.get("houseDesignV354",{}).get("siteShape",1)),stock,wallet,quote.cost)
		if FamilyBudget.savings(wallet)<estimate.fee:return {"error":"The owner family is saving %.0f gold for the rebuild."%estimate.fee}
		quote.cost=estimate.cost;quote.familyFee=estimate.fee
		if quote.site.has("houseDesignV354") and not str(estimate.finish).is_empty() and not quote.site.houseDesignV354.has("luxuryInlay"):
			FamilyBudget.apply_finish(quote.site.houseDesignV354,estimate)
	if source.get("houseDesignV354",{}).has("lotOrigin") or source.has("retainedLot"):
		if not quote.reuse and not Geometry2D.clip_polygons(UrbanParcels.outline(quote.site,int(game.ages[city.team])),HouseSites.saved_parcel(source)).is_empty():
			return {"error":"The rebuilt building would extend beyond the plot."}
		quote.site.retainedLot=[]
		for v in HouseSites.saved_parcel(source):
			quote.site.retainedLot.append(HouseSites.Geometry.dict_point((v-Vector2(source.x,source.z)).rotated(float(quote.site.get("buildingRotationV228",0.)))))
		if quote.reuse and source.has("accessEntry"):quote.site.accessEntry=source.accessEntry
		for key in ["ownerFamily","ownerName","ownerAuto","ownerPerson"]:
			if source.has(key):quote.site[key]=source[key]
	if not layout.is_empty() and not AIStoneDefenses.budget_error(game,parent,quote.cost,true).is_empty():return {"error":"The town is gathering materials for the rebuild."}
	var all_buildings:=DistrictContexts.all_buildings(parent);all_buildings.erase(source)
	if source.type=="house" and Economy.housing_capacity(all_buildings)<ceilf(city.economy.realms[city.team].pop):
		return {"error":"First build a new home for the residents."}
	var error:=CityRules.urban_rule(game,city,city_cell_data(city),target,is_coast(city.c,city.r),city_has_river(city),all_buildings)
	if not error.is_empty():return {"error":error}
	var econ:=DistrictContexts.build_economy(parent,city)
	# Keep local parent and worker indices stable while excluding the old use.
	econ.buildings[idx]={"type":"refit","team":-1,"virtual":true,"ready":false,"hp":0,"x":source.x,"z":source.z}
	var p:=Vector2(source.x,source.z)
	var check:=Economy.build_rule(econ,city.team,target,p,passable,clear,true,quote.cost)
	if check.has("error"):return check
	var site:Dictionary=quote.site
	var half:=CityLayout.half_size(site)
	if not layout.is_empty() and (not CityLayout.fits_inner(layout,site) or not CityLayout.placement_error(layout,site).is_empty()):return {"error":"The plot does not fit in the town centre."}
	if not quote.reuse:
		for dx in [-half.x,0.,half.x]:
			for dz in [-half.y,0.,half.y]:
				if not passable.call(p.x+dx,p.y+dz,city.team) or not clear.call(p.x+dx,p.y+dz,target,city.team):return {"error":"The new building does not fit on this land."}
		var neighbors:=DistrictContexts.physical_buildings(parent,city)
		neighbors.erase(source)
		if not UrbanParcels.available(site,int(game.ages[int(city.team)]),UrbanParcels.index(neighbors,int(game.ages[int(city.team)]))):
			return {"error":"The new building does not fit between the neighbouring buildings."}
		for other:Dictionary in neighbors:
			if float(other.get("hp",0))<=0:continue
			if BuildingOperations.overlaps(site,LocalNav.clearance(site),other,LocalNav.clearance(other)):return {"error":"The new building does not fit between the neighbouring buildings."}
		var others:Array=buildings.duplicate();others.remove_at(idx)
		var probe:LocalNavigation=nav.clone_for_placement_probe();probe.rebuild(others,city.world.resources)
		if not probe.preserves_access(site,others,city.world.get("workers",{}),city.economy.get("cargo",[])):return {"error":"The rebuild would block a passage."}
		probe.rebuild(others+[site],city.world.resources)
		var start:Variant=probe.nearest(LocalNav.door(buildings[0]),5);var end:Variant=probe.nearest(LocalNav.door(site),5)
		if start==null or end==null or not probe.reachable(start,end):return {"error":"No road leads to the new entrance."}
	if not apply:return quote
	var result:=Economy.place_building(econ,city.team,target,p,passable,clear,true,quote.cost)
	if result.has("error"):return result
	var next:Dictionary=result.building
	next.merge(site,true);buildings[idx]=next
	if quote.has("familyFee"):FamilyBudget.pay(parent,family,quote.familyFee,next)
	for worker_key in city.world.get("workers",{}).keys():
		if str(worker_key) in [str(idx),"job:"+str(idx)]:city.world.workers.erase(worker_key)
	Builder.clear_footprint(city.world,next)
	city.world.revision=int(city.world.get("revision",0))+1
	ensure_city_runtime(city).production.synchronize(nav,city.world,buildings)
	Labor.allocate(game,parent)
	quote.building=next
	return quote

func upgrade_selected_house() -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city: Dictionary=current_build_context();var buildings: Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var result:=BuildingOperations.upgrade_house(game,city,buildings[selected_building_index])
	if result.has("error"):update_status(result.error);return
	detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	update_selected_building();update_resources_status();update_status("Home upgraded: 2 more places for residents.")

func remove_selected_building() -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city: Dictionary=current_build_context();var buildings: Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var building: Dictionary=buildings[selected_building_index]
	var result:=BuildingOperations.remove(game,city,building)
	if result.has("error"):update_status(result.error);return
	selected_building_index=-1;selected_entity="city"
	var runtime:=ensure_city_runtime(city)
	runtime.production.synchronize(city_nav,city.world,buildings)
	Labor.allocate(game,game.cities[active_city_index])
	detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	detail_root.sync_removed_resources(city.world.resources,elapsed,buildings)
	update_selected_building();update_resources_status()
	var refund: Dictionary = result.refund
	if not refund.is_empty():
		update_status("Construction cancelled. Returned: " + BuildFeedback.format(refund) + ".")
	else:
		update_status("Building demolished." if building.get("ready", false) else "Construction cancelled.")

func bridge_worksite(city: Dictionary) -> Variant:
	if city_nav==null:return null
	var hall: Dictionary={}
	for building in city.economy.buildings:
		if building.type=="hall" and building.get("ready",false) and float(building.get("hp",0))>0:hall=building;break
	if hall.is_empty():return null
	var key: String="%s:%s:%s:%s:%s:%s" % [city.id,city.c,city.r,city_nav.get_instance_id(),city_nav.revision,game.get("crossingRevision",0)]
	if bridge_access_cache.has(key):return bridge_access_cache[key]
	var result: Variant=city_nav.nearest_reachable(LocalNav.door(hall),{"x":0.0,"z":3.65},80)
	bridge_access_cache[key]=result
	if bridge_access_cache.size()>64:bridge_access_cache.erase(bridge_access_cache.keys()[0])
	return result

func activate_city_bridge(city:Dictionary) -> bool:
	var c:=int(city.c);var r:=int(city.r)
	if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:return false
	var cell:Dictionary=grid[r*Grid.COLS+c]
	if cell.get("bridge",false):return false
	for building in city.economy.buildings:
		if building.get("type","")=="bridge" and building.get("ready",false) and float(building.get("hp",0))>0:
			prepared_city_terrain.clear()
			cell.bridge=true;game.crossingRevision=int(game.get("crossingRevision",0))+1
			note_crossing(Vector2i(c,r))
			for rz in range(r-1,r+2):
				for cx in range(c-1,c+2):
					if cliff_ground.river_sources.has(Vector2i(cx,rz)):bridge_changes_cliff=true
			if not bridge_refresh_pending:bridge_refresh_pending=true;call_deferred("refresh_after_bridge")
			return true
	return false

func refresh_world_rivers() -> void:
	if not is_instance_valid(terrain) or not terrain.mesh is ArrayMesh:return
	var mesh: ArrayMesh=terrain.mesh
	while mesh.get_surface_count()>1:mesh.surface_remove(mesh.get_surface_count()-1)
	WorldRivers.add_surface(mesh,grid,world_height_samples,int(game.seed),world_river_graph)
	if mesh.get_surface_count()>1:
		var river:=ShaderMaterial.new();river.shader=load("res://scripts/world_river.gdshader");river.render_priority=1;PaintedMaterials.add_water_texture(river);river.set_shader_parameter("river_climate",Coast.water_cells);terrain.set_surface_override_material(1,river)
	if mesh.get_surface_count()>2:
		var banks:=ShaderMaterial.new();banks.shader=load("res://scripts/world_river_banks.gdshader")
		banks.set_shader_parameter("world_center",Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z));terrain.set_surface_override_material(2,banks)
	WorldRivers.set_flood_appearance(terrain,ford_flood_active)
	if is_instance_valid(world_towns):world_towns.refresh_ground()

func note_crossing(tile: Vector2i) -> void:
	changed_crossings.append(tile)
	for dr in range(-1,2):
		for dc in range(-1,2):
			var at:=tile+Vector2i(dc,dr)
			crossing_stamps[at]=int(crossing_stamps.get(at,0))+1

static func close_to_any(tile: Vector2i,places: Array[Vector2i],reach: int) -> bool:
	for place in places:
		if maxi(absi(place.x-tile.x),absi(place.y-tile.y))<=reach:return true
	return false

func refresh_after_bridge(message:="The bridge is finished; the river can be crossed.",rebuild_world_rivers:=true) -> void:
	bridge_refresh_pending=false
	var touched:=changed_crossings.duplicate();changed_crossings.clear()
	if generation_thread!=null or game.is_empty():return
	clear_territory_layers()
	if bridge_changes_cliff:
		bridge_changes_cliff=false
		terrain.queue_free()
		build_world()
		if world_vegetation!=null:world_vegetation.reset_chunks()
	elif rebuild_world_rivers:
		world_height_samples=WorldTerrain.samples(grid)
		world_river_graph=WorldRivers.prepare(grid,int(game.seed),game.get("landscapeVersion",0)>=2)
		refresh_world_rivers()
	prepared_city_terrain.clear()
	# Prepared ground is keyed by the stamp of its tile, so that a bridge on the other side of
	# the world leaves the land, the paths and the people in sight as they are.
	for key: String in river_navigation_cache.keys():
		if close_to_any(Vector2i(int(key.get_slice(":",0)),int(key.get_slice(":",1))),touched,1):river_navigation_cache.erase(key)
	detail_pick_heights.clear()
	for city: Dictionary in game.cities:
		var seats: Array[Vector2i]=[Vector2i(int(city.c),int(city.r))]
		for key: String in city_runtimes.keys():
			if key.get_slice(":",0)!=str(int(city.id)):continue
			if key.contains(":"):seats=[Vector2i(int(key.get_slice(":",1)),int(key.get_slice(":",2)))]
			if close_to_any(seats[0],touched,2):city_runtimes.erase(key)
	district_agents.clear();detail_unit_navs.clear();settler_local_navs.clear();merchant_path_cache.clear();merchant_land_regions.clear();bridge_access_cache.clear()
	if city_created and not settler_mode:prepare_city_navigation(game.cities[active_city_index])
	if game_hud!=null and game_hud.minimap!=null:game_hud.minimap.base_seed=null;game_hud.minimap.fog_stamp=""
	if detail_mode and battle_view==null and close_to_any(selected if detail_inspection else player,touched,2):
		var tile: Vector2i=selected if detail_inspection else player
		var focus:=camera_target;var old_zoom:=zoom;var atlas_focus:=world_camera_target;var atlas_zoom:=world_zoom
		toggle_detail();selected=tile
		if tile==player:toggle_detail()
		else:open_selected_tile()
		if detail_mode:camera_target=focus;zoom=old_zoom;update_camera()
		world_camera_target=atlas_focus;world_zoom=atlas_zoom
	update_status(message)

func river_navigation_for(c: int,r: int,tile_heights: Array) -> RefCounted:
	var key:=str(c)+":"+str(r)
	if river_navigation_cache.has(key):return river_navigation_cache[key]
	var nav := sample_city_river(grid, world_height_samples, world_river_graph, int(game.seed), c, r, tile_heights)
	river_navigation_cache[key]=nav
	return nav

static func sample_city_river(cells: Array, samples: PackedFloat32Array, graph: Dictionary, world_seed: int, c: int, r: int, tile_heights: Array) -> RefCounted:
	var segments := DetailLandscape.build(null, cells, c, r, tile_heights, world_seed, samples, graph, false)
	var nav := RiverNavigation.new()
	nav.setup(segments, bool(cells[r * Grid.COLS + c].get("bridge", false)))
	return nav

func preview_key(c: int,r: int) -> String:
	return "%d:%d:%d:%d:%d" % [game.seed,c,r,game.get("terrainRevision",0),crossing_stamps.get(Vector2i(c,r),0)]

func keep_detail_preview(key: String,world: Dictionary) -> void:
	if world.is_empty():return
	detail_world_previews[key]=world
	while detail_world_previews.size()>16:detail_world_previews.erase(detail_world_previews.keys()[0])

func open_detail_world(cell: Dictionary,index: int) -> Dictionary:
	var key:=preview_key(int(cell.c),int(cell.r))
	if detail_world_previews.has(key):
		var ready: Dictionary=detail_world_previews[key]
		detail_world_previews.erase(key)
		return ready
	return DetailWorldScript.create(grid,cell,visual_biome(index),int(game.seed))

static func detail_surface_key(c: int, r: int, state: Dictionary, crossings:=0) -> String:
	return "%d:%d:%d:%d:%d" % [int(state.get("seed",0)), c, r, crossings, int(state.get("terrainRevision", 0))]

func detail_visual_for(c: int,r: int,bedrock:=false) -> PackedVector4Array:
	var key := detail_surface_key(c, r, game, int(crossing_stamps.get(Vector2i(c,r),0)))
	if detail_visual_cache.has(key):
		var cached: Dictionary=detail_visual_cache[key]
		detail_visual_cache.erase(key);detail_visual_cache[key]=cached
		return cached.bed if bedrock else cached.ground
	var tile := sample_detail_visual(grid, world_height_samples, c, r, int(game.seed), world_river_graph, cliff_ground)
	cache_detail_visual(key, tile)
	return tile.bed if bedrock else tile.ground

func cache_detail_visual(key: String, tile: Dictionary) -> void:
	detail_visual_cache[key] = tile
	# About 10 kB a tile. Town planners survey many tiles around each town;
	# sampling one again costs up to tens of milliseconds.
	while detail_visual_cache.size() > 400:
		detail_visual_cache.erase(detail_visual_cache.keys()[0])

static func sample_detail_visual(cells: Array, samples: PackedFloat32Array, c: int, r: int, world_seed: int, graph: Dictionary, cliffs: CliffGround) -> Dictionary:
	var values:=VisualRiver.color_heights(cells,samples,c,r,world_seed,graph)
	var bed:=values.duplicate()
	var beds:Dictionary={Vector2i(c,r):bed}
	var exposure:=PackedFloat32Array();exposure.resize(17*17)
	var origin:=Grid.center(c,r)-Vector2(25,25)
	for j in 17:
		for i in 17:
			var idx:=j*17+i
			var sample:=values[idx]
			var point:=origin+Vector2(i,j)*(50./16.)
			var profile:=cliffs.terrace_sample(point)
			exposure[idx]=profile.z
			if profile.x!=0. or profile.y!=0.:
				var at:=point+Vector2(profile.x,profile.y)
				var tile:Variant=Grid.cell_at(at.x,at.y)
				if tile!=null:
					if not beds.has(tile):beds[tile]=VisualRiver.color_heights(cells,samples,tile.x,tile.y,world_seed,graph)
					var local:Vector2=(at-Grid.center(tile.x,tile.y))*Vector2(4.5,3.9)
					sample.z=DetailTerrainScript.visual_sample(beds[tile],local.x,local.y).z
			sample.z+=3.8*cliffs.lift(point)
			values[idx]=sample
	return {"bed": bed, "ground": values, "face": exposure}

func detail_mesh_for(c: int,r: int,heights: Array,visual: PackedVector4Array) -> ArrayMesh:
	var key := detail_surface_key(c, r, game, int(crossing_stamps.get(Vector2i(c,r),0)))
	if detail_mesh_cache.has(key):
		var cached: ArrayMesh=detail_mesh_cache[key]
		detail_mesh_cache.erase(key);detail_mesh_cache[key]=cached
		return cached
	var face:PackedFloat32Array=detail_visual_cache.get(key,{}).get("face",PackedFloat32Array())
	var stand:=DetailTerrainScript.stand_field(c,r,int(game.seed))
	var mesh:=DetailTerrainScript.build_mesh(heights,Vector2.ZERO,visual,face,stand)
	detail_mesh_cache[key]=mesh
	while detail_mesh_cache.size()>60:detail_mesh_cache.erase(detail_mesh_cache.keys()[0])
	return mesh

func configure_ocean_climate(material: ShaderMaterial) -> void:
	if material != null and game.get("landscapeVersion",0)>0:
		material.set_shader_parameter("polar_axis",Vector2(Grid.WORLD_CENTER_Z,2.0/Grid.WORLD_DEPTH))
		if game.get("landscapeVersion",0)>=2:
			material.set_shader_parameter("planet_depth",true)
			material.set_shader_parameter("shelf_map",Coast.water_cells)

## Deep water along the quays and jetties of a tile, also when it is seen from next door.
func harbor_pools(c: int,r: int) -> Array:
	return HarborBuilder.Rules.pools_for_tile(game.get("cities",[]),Vector2i(c,r))

# A new quay can affect water already visible on the adjacent tile. Update
# shared materials in place, without rebuilding the terrain or streaming ring.
func refresh_harbor_pools(tile:Vector2i,source:ShaderMaterial,local:Array)->void:
	var stamp:=hash(local)
	if source.get_meta("local_dredging",-1)==stamp:return
	source.set_meta("local_dredging",stamp)
	for dz in range(-1,2):
		for dx in range(-1,2):
			var at:=tile+Vector2i(dx,dz)
			var key:=detail_surface_key(at.x,at.y,game,int(crossing_stamps.get(at,0)))
			var material:ShaderMaterial=source if at==tile else detail_ocean_cache.get(key)
			if material!=null:DetailOcean.dredge(material,harbor_pools(at.x,at.y))

func detail_ocean_for(c: int,r: int,heights: Array,visual: PackedVector4Array) -> ShaderMaterial:
	var key := detail_surface_key(c, r, game, int(crossing_stamps.get(Vector2i(c,r),0)))
	if detail_ocean_cache.has(key):
		var cached: ShaderMaterial=detail_ocean_cache[key]
		detail_ocean_cache.erase(key);detail_ocean_cache[key]=cached
		if cached!=null:DetailOcean.dredge(cached,harbor_pools(c,r))
		return cached
	var outlets:=WorldRivers.marine_outlets(grid,world_height_samples,c,r,world_river_graph)
	var material:=DetailOcean.make_material(heights,visual,Grid.center(c,r),outlets)
	configure_ocean_climate(material)
	if material!=null:DetailOcean.dredge(material,harbor_pools(c,r))
	detail_ocean_cache[key]=material
	while detail_ocean_cache.size()>60:detail_ocean_cache.erase(detail_ocean_cache.keys()[0])
	return material

func clear_detail_landscape_cache() -> void:
	for item in detail_landscape_cache.values():
		if is_instance_valid(item.root):item.root.free()
	detail_landscape_cache.clear()

func detail_landscape_for(parent: Node3D,c: int,r: int,heights: Array,visual: PackedVector4Array) -> Array:
	var key := detail_surface_key(c, r, game, int(crossing_stamps.get(Vector2i(c,r),0)))
	var entry: Dictionary
	if detail_landscape_cache.has(key):
		entry=detail_landscape_cache[key]
		detail_landscape_cache.erase(key);detail_landscape_cache[key]=entry
	else:
		var template:=Node3D.new()
		var segments:=DetailLandscape.build(template,grid,c,r,heights,int(game.seed),world_height_samples,world_river_graph,true,visual)
		entry={"root":template,"segments":segments};detail_landscape_cache[key]=entry
		while detail_landscape_cache.size()>40:
			var oldest: Variant=detail_landscape_cache.keys()[0];var item: Dictionary=detail_landscape_cache[oldest]
			if is_instance_valid(item.root):item.root.free()
			detail_landscape_cache.erase(oldest)
	if parent==null:return entry.segments
	if world_vegetation!=null:world_vegetation.add_detail_landforms(parent,c,r,heights,visual)
	fantasy_sites.attach_detail(parent,Vector2i(c,r),heights,visual)
	mythic_world.attach_detail(parent,Vector2i(c,r),heights,visual)
	var copy: Node=entry.root.duplicate()
	if copy!=null:
		parent.add_child(copy)
		for crossing in copy.find_children("BridgeCrossing*","Node3D",true,false):
			var at: Vector2i=crossing.get_meta("crossing_tile",Vector2i(c,r))
			var controller: Dictionary=territory_allocation.get("territory",{}).get(DistrictContexts.key(at),{})
			if not controller.is_empty():
				DetailView.RiverCrossing.set_period(crossing,DetailView.Period.campaign_age(game,int(controller.team)))
	return entry.segments

## Ground, water, banks, mineral hills and fields of a tile that is about to come into sight
## are worked out beside the picture by aside.gd, so that a crossing does not stop the game.
## True when the tile can be set up at once.
const PREPARED_WITHIN:=6000
var tiles_ready:={}
var tiles_dropped:=0
func prepare_tile(at:Vector2i) -> bool:
	if not aside.live():return true
	var key:=preview_key(at.x,at.y)
	if aside.dropped!=tiles_dropped:
		tiles_dropped=aside.dropped
		for known:String in tiles_ready.keys():
			if tiles_ready[known]!=0:tiles_ready.erase(known)
	if tiles_ready.get(key,1)==0:
		# Land that has been out of sight for long may have made room for other land.
		var surface:=detail_surface_key(at.x,at.y,game,int(crossing_stamps.get(at,0)))
		if detail_mesh_cache.has(surface) and detail_ocean_cache.has(surface) and detail_landscape_cache.has(surface):return true
		tiles_ready.erase(key)
	if not tiles_ready.has(key):
		if tiles_ready.size()>400:tiles_ready.clear()
		tiles_ready[key]=Time.get_ticks_msec()
		aside.submit_look(func():
			if key!=preview_key(at.x,at.y) or not tiles_ready.has(key):return
			warm_tile(at)
			if key==preview_key(at.x,at.y) and tiles_ready.has(key):tiles_ready[key]=0,[])
		return false
	var asked:int=tiles_ready[key]
	return asked==0 or Time.get_ticks_msec()-asked>PREPARED_WITHIN

func warm_tile(at:Vector2i) -> void:
	var heights:=DetailTerrainScript.tile_heights(grid,at.x,at.y)
	var visual:=detail_visual_for(at.x,at.y)
	detail_mesh_for(at.x,at.y,heights,visual)
	detail_ocean_for(at.x,at.y,heights,visual)
	detail_landscape_for(null,at.x,at.y,heights,visual)
	if world_vegetation!=null:
		world_vegetation.grounds.host=self
		Aside.breathe()
		preload("res://scripts/resource_ground_view.gd").prepare(self,at,heights,visual)
		Aside.breathe()
		world_vegetation.prepare(at.x,at.y)
	Aside.breathe()
	fantasy_sites.prepare(at)
	Aside.breathe()
	mythic_world.prepare(at,heights,visual)
	var site:Variant=DistrictContexts.at_city(game.get("cities",[]),at)
	if site!=null and not city_runtimes.has(str(int(site.id))+(":%d:%d"%[at.x,at.y] if site.has("districtOf") else "")):
		prepare_town_ground(at,city_navigation_bounds(site),heights,visual)

func prepare_town_ground(at:Vector2i,bounds:Rect2i,heights:Array,visual:PackedVector4Array) -> void:
	var river:=river_navigation_for(at.x,at.y,heights)
	var mask:=DetailTerrainScript.walkable_mask(heights,visual,bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,river)
	cliff_ground.paint_navigation(mask,bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,Grid.center(at.x,at.y))
	Aside.breathe()
	var key:=detail_surface_key(at.x,at.y,game,int(crossing_stamps.get(at,0)))
	if detail_visual_cache.has(key):
		while prepared_city_terrain.size()>40:prepared_city_terrain.erase(prepared_city_terrain.keys()[0])
		prepared_city_terrain[key]={"cell":at,"bounds":bounds,"heights":heights,"visual":detail_visual_cache[key],"river":river,"mask":mask,"cliff_revision":cliff_ground.revision}

## Footways of the wild tile that the camera is about to enter; its animals walk on them.
func prepare_walk(at:Vector2i) -> void:
	if not aside.live() or DistrictContexts.at_city(game.get("cities",[]),at)!=null:return
	var owner:Variant=territory_allocation.get("territory",{}).get(DistrictContexts.key(at))
	if owner!=null and int(owner.team)==0 and city_created and int(owner.id)==int(game.cities[active_city_index].id):
		# Entering land of the active town makes a district of it.
		aside.submit_look(func():
			var heights:=DetailTerrainScript.tile_heights(grid,at.x,at.y)
			prepare_town_ground(at,city_navigation_bounds({"c":at.x,"r":at.y}),heights,detail_visual_for(at.x,at.y)),[])
		return
	if not game.get("tileWorlds",{}).has("%d:%d"%[at.x,at.y]):return
	aside.submit(func():detail_unit_nav(at,-10001),true)

func prepare_local_navigation() -> void:
	local_nav=ensure_settler_navigation(settler)
	if local_nav==null:return
	var initial: Variant = local_nav.nearest(settler,80)
	if initial != null and settler.get("localTarget")==null:
		settler.x=initial.x;settler.z=initial.z
	detail_root.person.position=Vector3(settler.x,maxf(0,detail_root.display_height(settler.x,settler.z)),settler.z)

func ensure_settler_navigation(person: Dictionary) -> Variant:
	var id:=str(int(person.id))
	var c:=int(person.c);var r:=int(person.r)
	if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:return null
	var key:=str(c)+":"+str(r)
	if not game.has("tileWorlds") or not game.tileWorlds.has(key):return null
	var world: Dictionary=game.tileWorlds[key]
	var cached: LocalNavigation=settler_local_navs.get(id)
	var revision:=int(world.get("revision",0))
	if cached!=null and is_same(cached.trail_world,world) and int(cached.get_meta("world_revision",-1))==revision:return cached
	var heights:=DetailTerrainScript.tile_heights(grid,c,r)
	var coast: bool=is_coast(c,r) or bool(grid[r*Grid.COLS+c].mountain)
	var min_x: int=-132 if coast else -109;var min_z: int=-117 if coast else -94
	var w: int=265 if coast else 219;var h: int=235 if coast else 189
	var copy:=heights.duplicate()
	var river:=river_navigation_for(c,r,heights)
	var visual:=detail_visual_for(c,r)
	var nav:=LocalNav.new(min_x,min_z,w,h,func(x,z):return DetailTerrainScript.detail_height(copy,x,z)>0.2 and DetailTerrainScript.visual_sample(visual,x,z).z>0.05 and river.passable(x,z))
	cliff_ground.paint_navigation(nav.base,min_x,min_z,w,h,Grid.center(c,r))
	nav.bind_world(game.tileWorlds[key])
	nav.rebuild([],game.tileWorlds[key].resources)
	nav.set_meta("world_revision",revision)
	settler_local_navs[id]=nav
	return nav

func refresh_research_options() -> void:
	if research_select == null or not city_created: return
	research_select.clear()
	var r: Dictionary = game.research[0]
	var planned: Array=r.known.duplicate()
	if r.active!=null:planned.append(r.active)
	planned.append_array(r.queue)
	for id in Research.DATA.data.techs:
		if Research.tech_block({"known":planned},id) == "":
			research_select.add_item(Research.translated(Research.DATA.data.techs[id].name))
			research_select.set_item_metadata(research_select.item_count-1,id)

func begin_research() -> void:
	if not city_created or research_select.item_count == 0: return
	var id: String = research_select.get_item_metadata(research_select.selected)
	var result := Research.start_research(game,0,id)
	if result.has("error"): update_status(result.error)
	else:refresh_research_options()
	update_research_status()

func queue_selected_research() -> void:
	if not city_created or research_select.item_count==0:return
	var id: String=research_select.get_item_metadata(research_select.selected)
	var result:=Research.queue_research(game,0,id)
	if result.has("error"):update_status(result.error)
	else:update_status("The research was added to the queue.");refresh_research_options()
	update_research_status()

func toggle_research_pause() -> void:
	if not city_created:return
	var r: Dictionary=game.research[0]
	r.paused=not r.paused
	update_status("Research is paused." if r.paused else "Research continues.")
	update_research_status()

func update_research_status() -> void:
	if not city_created: return
	var r: Dictionary = game.research[0]
	if r.active == null:
		research_label.text = "Research: %.1f pts/min · choose a topic" % Research.science_rate(game,0)
	else:
		var tech: Dictionary = Research.DATA.data.techs[r.active]
		var cost := Research.research_cost(game,tech)
		research_label.text = "%s · %.1f / %.1f · %.1f p/min%s" % [Research.translated(tech.name),float(r.progress.get(r.active,0)),cost,Research.science_rate(game,0)," · paused" if r.paused else ""]
	if not r.queue.is_empty():
		var names: Array[String]=[]
		for id in r.queue:names.append(Research.translated(Research.DATA.data.techs[id].name))
		research_label.text+=" · Queue: "+", ".join(names)
	if r.get("ageWait") is Dictionary:
		var missing: Array[String]=[]
		for key in r.ageWait.missing:missing.append("%s %.0f" % [Economy.DATA.data.resource_names.get(key,key),ceili(r.ageWait.missing[key])])
		if not missing.is_empty():research_label.text+=" · Missing: "+", ".join(missing)


## Every frame: moves the people of the viewed town between economy steps.
func update_active_city_visuals(frame_delta: float) -> void:
	var started:=Time.get_ticks_usec()
	update_active_city_people(frame_delta)
	perf_visual_frame_usec+=Time.get_ticks_usec()-started

func update_active_city_people(frame_delta: float) -> void:
	if not detail_mode or not city_created or settler_mode or detail_inspection:return
	if active_city_index<0 or active_city_index>=game.cities.size() or not is_instance_valid(detail_root):return
	var city: Dictionary=game.cities[active_city_index]
	var runtime:=ensure_city_runtime(city)
	var nav: LocalNavigation=runtime.nav
	var age:=int(game.ages[int(city.team)])
	detail_root.sim_step=FOCUSED_ECONOMY_STEP
	if aside.live():detail_root.newcomers=2
	tree_visual_clock+=frame_delta
	if aside.live():detail_root.keep_resources(city.world.resources,elapsed,city.economy.buildings)
	elif tree_visual_clock>=1.0:
		tree_visual_clock=0.0;detail_root.sync_removed_resources(city.world.resources,elapsed,city.economy.buildings)
	var displayed:Dictionary=city
	if not city.get("districts",{}).is_empty():
		displayed=city.duplicate();displayed.builderAgents=[]
		for worker in city.get("builderAgents",[]):
			if int(worker.c)==int(city.c) and int(worker.r)==int(city.r):displayed.builderAgents.append(worker)
	detail_root.update_builder(displayed,elapsed,age)
	detail_root.update_trainer(city,elapsed,age)
	detail_root.update_civic_patrol(city,city,float(game.time),frame_delta,age,nav)
	detail_root.update_workers(city,elapsed,age,nav)
	detail_root.update_wildlife(city,elapsed,frame_delta,nav)
	detail_root.update_building_animations(elapsed)

func set_shadow_quality(quality:int) -> void:
	quality=clampi(quality,0,2)
	var changed:=quality!=graphics_shadow_quality
	graphics_shadow_quality=quality
	HumanMotion.shadow_quality=graphics_shadow_quality
	if changed and is_inside_tree():
		for node in get_tree().root.find_children("*","MeshInstance3D",true,false):
			if quality>=2:
				if node.has_meta("small_shadow_off"):
					(node as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					node.remove_meta("small_shadow_off")
			else:limit_small_shadow(node)
	if sunlight!=null:
		sunlight.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if graphics_shadow_quality<2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS

## Medium shadows: props, tools, hair and eyes smaller than SMALL_SHADOW_CASTER metres
## cast none. Every shadow cascade would draw them again for a few dark pixels.
func limit_small_shadow(node: Node) -> void:
	if graphics_shadow_quality>=2 or not node is MeshInstance3D:return
	var mesh_node:=node as MeshInstance3D
	if mesh_node.mesh==null or mesh_node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:return
	var size:=mesh_node.mesh.get_aabb().size*mesh_node.global_transform.basis.get_scale().abs()
	if size.length()<SMALL_SHADOW_CASTER:
		mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_node.set_meta("small_shadow_off",true)

func new_resident_simulation() -> RefCounted:
	var simulation:RefCounted=preload("res://scripts/settlement_residents.gd").new()
	simulation.frame_move_budget=RESIDENT_FRAME_MOVES
	simulation.movement.preference=resident_simulation.movement.preference
	return simulation

func run_autosave() -> void:
	if autosave_pending:
		save_partial(true,SAVE_FILE,true)
		autosave_pending=false

func save_partial(automatic := false,destination: String=SAVE_FILE,background:=false) -> bool:
	aside.drain()
	if destination==SAVE_FILE and game.has("uduoru"):destination=UDUORU_SAVE_FILE
	if automatic and autosave_suspended:return false
	if paused or game.is_empty():
		update_status("Wait for the world to finish being created.")
		return false
	if save_thread!=null:
		# One writer at a time. A background autosave still running is skipped;
		# a requested save waits for it so files are never written twice at once.
		if background:return false
		finish_background_save(true)
	var saved_army: Variant=selected_army()
	var data := {"schema":1,"source":"2d9ff3999235ba8c95afa57d0cc0a245090ffc9d","game":game,"settler":settler,"selected_world":selected_world,"city_created":city_created,"settler_mode":settler_mode,"selected_entity":selected_entity,"active_army_id":int(saved_army.get("id",0)) if saved_army!=null else -1,"active_merchant_id":selected_merchant_id,"active_ship_id":selected_ship_id,"active_settler_id":int(settler.get("id",-1)),"active_city_id":int(game.cities[active_city_index].id) if city_created else -1,"site_position":[site_position.x,site_position.y]}
	if background:
		# The snapshot is copied on this thread; text conversion and disk work run
		# on a worker so the frame stalls only for the copy.
		data=data.duplicate(true)
		save_thread=Thread.new()
		save_thread.start(write_save_file.bind(data,destination,last_valid_save_hash,automatic),Thread.PRIORITY_LOW)
		return true
	return apply_save_result(write_save_file(data,destination,last_valid_save_hash,automatic))

var save_thread:Thread

func finish_background_save(wait:=false) -> void:
	if save_thread==null or (not wait and save_thread.is_alive()):return
	var result:Dictionary=save_thread.wait_to_finish()
	save_thread=null
	apply_save_result(result)

func apply_save_result(result:Dictionary) -> bool:
	if result.has("hash"):last_valid_save_hash=str(result.hash)
	update_status(str(result.status))
	return bool(result.ok)

## Writes a save without touching the scene, so it can run on a worker thread.
static func write_save_file(data:Dictionary,destination:String,valid_hash:String,automatic:bool) -> Dictionary:
	var temp := destination + ".tmp"
	if destination==SAVE_FILE and not SaveShelf.make_room(destination,data.game):
		return {"ok":false,"status":"The previous game could not be moved aside, so nothing was overwritten."}
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null:
		return {"ok":false,"status":"The save file could not be opened."}
	var serialized := JSON.stringify(data)
	file.store_string(serialized)
	file.flush()
	var file_error := file.get_error()
	file.close()
	if file_error != OK:
		return {"ok":false,"status":"Saving failed."}
	var save_path := ProjectSettings.globalize_path(destination)
	var temp_path := ProjectSettings.globalize_path(temp)
	if FileAccess.file_exists(destination):
		var backup := save_path + ".bak"
		var rotate := not FileAccess.file_exists(backup)
		if not rotate:
			rotate = not valid_hash.is_empty() and FileAccess.get_sha256(destination)==valid_hash
			if not rotate:
				rotate = valid_save_data(normalize_saved_game(read_partial_json(destination)))
		# Never replace a recovery copy with the corrupt primary it rescued.
		# Stage both files so a failed copy cannot truncate the backup.
		if rotate:
			var staged := backup + ".tmp"
			if DirAccess.copy_absolute(save_path,staged)!=OK or DirAccess.rename_absolute(staged,backup)!=OK:
				DirAccess.remove_absolute(staged)
				DirAccess.remove_absolute(temp_path)
				return {"ok":false,"status":"The save could not be backed up."}
	if DirAccess.rename_absolute(temp_path,save_path) != OK:
		return {"ok":false,"status":"Finishing the save failed; the backup was kept."}
	if destination==SAVE_FILE:SaveShelf.write_card(destination,SaveShelf.describe(data.game))
	return {"ok":true,"hash":serialized.sha256_text() if valid_save_data(data) else "","status":"Autosave done." if automatic else "Game saved."}

# The slot list and the loader must agree on which turn can be restored.
func recoverable_save(destination: String) -> Dictionary:
	for path: String in [destination,destination+".bak"]:
		if not FileAccess.file_exists(path):continue
		var data: Variant = normalize_saved_game(read_partial_json(path))
		if valid_partial_save(data):return {"data":data,"backup":path!=destination}
	return {}

func load_partial(destination: String=SAVE_FILE) -> void:
	aside.forget()
	if generation_thread!=null:return
	finish_background_save(true)
	if not FileAccess.file_exists(destination) and not FileAccess.file_exists(destination+".bak"):
		show_world_load_error("No save found.")
		return
	var recovered := recoverable_save(destination)
	if recovered.is_empty():
		show_world_load_error("The save and its backup are damaged or do not fit this version.")
		return
	pending_from_backup = recovered.backup
	var data: Dictionary = recovered.data
	if battle_view!=null:clear_battle_view()
	battle_nav=null;battle_sim=null
	if detail_mode: toggle_detail()
	labor_dialog.hide();resources_dialog.hide();training_dialog.hide()
	pending_load=data
	begin_world_generation(int(data.game.seed),data.game)

func apply_loaded_game() -> void:
	background_city_cursor=0;city_marker_clock=0.0;background_city_credit=0.0
	resident_simulation=new_resident_simulation();urban_title_cache.clear();ResidentialGrowth.Streets.lane_caches.clear();ai_plan_queue.clear()
	var data := pending_load
	pending_load = {}
	autosave_suspended=false
	game = data.game
	Research.restore_progress(game)
	for city in game.get("cities",[]):
		DistrictContexts.restore(city)
		for ctx:Dictionary in DistrictContexts.contexts(city):
			preload("res://scripts/housing_rules.gd").discard_unclaimed(city,ctx)
		HouseSites.update_stock_houses(city)
		for home:Dictionary in DistrictContexts.all_buildings(city):
			if home.type=="house":preload("res://scripts/storey_materials.gd").repair_existing(home)
		AIHousing.refresh_models(game,city,true,Callable(),building_climate)
		var age:=DetailView.Period.campaign_age(game,int(city.team))
		for building:Dictionary in DistrictContexts.all_buildings(city):
			# Saves made while the game still followed the system language.
			if building.get("status","")=="Valmis":building.status="Finished"
			if UrbanParcels.solid(building) and (building.has("houseDesignV354") or building.get("inlandCoast",false)):
				UrbanParcels.local_bounds(building,age)
		for district:Dictionary in DistrictContexts.contexts(city):
			var neighbors:Array=[]
			for fort:Dictionary in district.economy.buildings:
				if not fort.get("plannedDefense",false) or fort.type not in FortProfile.TOWERS+FortProfile.GATES:continue
				if neighbors.is_empty():neighbors=DistrictContexts.physical_buildings(city,district)
				WallDraw.align_planned_structure(fort,neighbors)
	Raids.restore_labels(game)
	district_agents.clear();detail_district={}
	seed_input.text=str(game.get("seedInputText",""))
	for i in tempo_select.item_count:
		if str(tempo_select.get_item_metadata(i))==str(game.get("tempo","normal")):
			tempo_select.select(i);break
	if not game.has("strategyPacingV125"):game.strategyPacingV125=true
	if not game.has("landmarks"):game.landmarks=Discoveries.create_landmarks(grid,int(game.seed),starts)
	if game.has("ecologyVersion"):
		LivingAtlas.bind_sites(game,grid)
		for key in game.get("battleSites",{}):
			var i:=int(key)
			if i>=0 and i<grid.size():grid[i].battleTime=game.battleSites[key]
	initialize_living_map()
	fantasy_sites.bind_world(self)
	mythic_world.bind_world(self)
	landmark_stamp=""
	settler_local_navs.clear()
	active_city_index=0;city_select_stamp=""
	city_runtimes.clear();district_agents.clear();detail_unit_navs.clear();merchant_path_cache.clear();merchant_land_regions.clear()
	road_visual_stamp=""
	territory_stamp="";territory_visual_stamp="";territory_allocation={}
	city_created = data.get("city_created",false)
	settler_mode=city_created and data.get("settler_mode",false)
	selected_entity="city" if city_created and not settler_mode else "settler"
	settler_select_stamp=""
	settler = data.get("settler",{})
	if settler_mode:
		var saved_settler:=int(data.get("active_settler_id",-1))
		for candidate in game.settlers:
			if int(candidate.id)==saved_settler and int(candidate.team)==0:settler=candidate;break
		if settler.is_empty() or not game.settlers.has(settler):settler_mode=false
	if city_created:
		var saved_id:=int(data.get("active_city_id",game.cities[0].id))
		for i in game.cities.size():
			if int(game.cities[i].id)==saved_id:active_city_index=i;break
	if not city_created:
		for a in game.settlers:
			if int(a.team)==0 and int(a.id)==int(data.get("active_settler_id",0)): settler = a; break
	var location: Dictionary = game.cities[active_city_index] if city_created and not settler_mode and not game.cities.is_empty() else settler
	player = Vector2i(int(location.c),int(location.r))
	selected=player;settler_command_mode=false;army_command_mode=false;ship_command_mode=false
	elapsed = float(game.time)
	selected_world = data.get("selected_world",{})
	if not city_created and selected_world.is_empty():
		var tile_key:=str(int(settler.c))+":"+str(int(settler.r))
		selected_world=game.get("tileWorlds",{}).get(tile_key,{})
		if selected_world.is_empty():selected_world=DetailWorldScript.create(grid,city_cell_data(settler),visual_biome(int(settler.r)*Grid.COLS+int(settler.c)),int(game.seed))
	var saved_site: Array = data.get("site_position",[0,0])
	site_position = Vector2(saved_site[0],saved_site[1])
	camera_target = cell_position(player)
	update_marker()
	update_camera()
	refresh_fog()
	if city_created:
		refresh_city_territory()
		refresh_city_options()
		refresh_settler_options()
		settler_row.visible=true
		army_row.visible=not settler_mode
		detail_button.text="Open the settler's detail map" if settler_mode else "Open the town's detail map"
		prepare_city_navigation(game.cities[active_city_index])
		research_row.visible = true
		research_label.visible = true
		resources_label.visible = true
		resources_button.visible = true
		army_row.visible=true
		refresh_army_options()
		refresh_research_options()
		update_research_status()
	refresh_army_options()
	if data.get("selected_entity","")=="army":
		var desired_id:=int(data.get("active_army_id",-1))
		for i in army_select.item_count:
			var army_index:=int(army_select.get_item_metadata(i))
			if int(game.armies[army_index].get("id",0))==desired_id:
				army_select.select(i);selected_entity="army";focus_selected_entity();break
	if data.get("selected_entity","")=="ship":
		selected_ship_id=int(data.get("active_ship_id",-1))
		if selected_ship()!=null:selected_entity="ship";focus_selected_entity()
	if data.get("selected_entity","")=="merchant":
		selected_merchant_id=int(data.get("active_merchant_id",-1))
		if selected_merchant()!=null:selected_entity="merchant";focus_selected_entity()
	update_status("The main save was missing or damaged; the backup was loaded." if pending_from_backup else "Game loaded.")
	pending_from_backup = false
	if game.get("battle") is Dictionary:restore_field_battle()


var fog_light:=Color.WHITE
const FOG_PAPER:=Color("cbb891")
func build_fog() -> void:
	fog_image = Image.create(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8)
	fog_texture = ImageTexture.create_from_image(fog_image)
	fog = MeshInstance3D.new()
	rebuild_fog_mesh()
	var material:=ShaderMaterial.new()
	material.shader=load("res://scripts/world_fog.gdshader")
	material.render_priority=8 # over rivers, roads and trails of undiscovered land
	material.set_shader_parameter("seen_linear",fog_texture)
	material.set_shader_parameter("paper",FOG_PAPER)
	fog.material_override=material
	update_fog_symbols()
	add_child(fog)
	fog.visible=not reveal_all
	refresh_fog()

# One drawing covers a block of tiles, so the old chart stays legible from afar.
const FOG_BLOCK:=5
func update_fog_symbols() -> void:
	var across:=ceili(float(Grid.COLS)/FOG_BLOCK);var down:=ceili(float(Grid.ROWS)/FOG_BLOCK)
	var image:=Image.create(across,down,false,Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	for r in down:
		for c in across:
			var n:=sin((c*13+7)*127.1+(r*17+5)*311.7+float(game.seed)*0.017)*43758.5453
			if n-floor(n)<0.83:continue
			var cell: Dictionary=grid[mini(Grid.ROWS-1,r*FOG_BLOCK+2)*Grid.COLS+mini(Grid.COLS-1,c*FOG_BLOCK+2)]
			var kind:=0.25 if not cell.land else 0.5 if cell.mountain else 0.75
			image.set_pixel(c,r,Color(kind,0,0,1))
	var material: ShaderMaterial=fog.material_override
	material.set_shader_parameter("symbols",ImageTexture.create_from_image(image))
	material.set_shader_parameter("block",float(FOG_BLOCK))

func rebuild_fog_mesh() -> void:
	var arrays: Array=terrain.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uvs:=PackedVector2Array();uvs.resize(vertices.size())
	for i in vertices.size():
		var v:=vertices[i];v.y+=0.15;vertices[i]=v
		uvs[i]=Vector2((v.x+Grid.COLS)/(Grid.COLS*2.0),(v.z+Grid.ROWS)/(Grid.ROWS*2.0))
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=null
	var fog_mesh:=ArrayMesh.new();fog_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	fog.mesh=fog_mesh
func refresh_fog() -> void:
	if Aside.inside():Aside.later(refresh_fog);return
	if fog_image == null or game.is_empty(): return
	fog_image.fill(Color(0.39,0.35,0.27,0.96))
	for key in game.explored[0]:
		var parts := str(key).split(":")
		if parts.size() != 2: continue
		var c := int(parts[0]);var r := int(parts[1])
		if c >= 0 and c < Grid.COLS and r >= 0 and r < Grid.ROWS:
			fog_image.set_pixel(c,r,Color.TRANSPARENT)
	fog_texture.update(fog_image)

func toggle_fog() -> void:
	reveal_all = not reveal_all
	var settings:=ConfigFile.new();settings.load("user://kuningriigid_godot_settings.cfg")
	settings.set_value("interface","reveal_all",reveal_all);settings.save("user://kuningriigid_godot_settings.cfg")
	fog_button.text = "Hide unexplored areas" if reveal_all else "Show the whole map"
	if not is_instance_valid(fog):return
	fog.visible=not reveal_all and not detail_mode
	update_city_markers()
	update_world_roads()
	update_territory_visual()



func nearby_water(city: Dictionary) -> bool:
	for dr in range(-4,5):
		for dc in range(-4,5):
			var c: int = city.c+dc
			var r: int = city.r+dr
			if c < 0 or r < 0 or c >= Grid.COLS or r >= Grid.ROWS: continue
			var cell: Dictionary = grid[r*Grid.COLS+c]
			if cell.get("river",false) or cell.get("lake",false) or cell.get("lakeOutletV275",false): return true
	return false

func tick_city_demographics(city: Dictionary,delta: float) -> void:
	var economy: Dictionary = city.economy
	var before := floori(float(economy.time)/60.0)
	economy.time += delta
	if floori(float(economy.time)/60.0) > before:
		var sites:Array=DistrictContexts.all_buildings(city) if not city.get("districts",{}).is_empty() else economy.buildings
		var rail_orders:={}
		Merchants.rail_orders(game,city,rail_orders)
		LandMarket.review_prices(city,sites,rail_orders)
		city.localFoodBought=LandMarket.replenish(city,sites)
		city.lastHomeCraft=LandMarket.home_crafts(city,sites,int(game.ages[city.team]))
		var weather:=weather_at(Vector2i(city.c,city.r))
		if city.has("residentLife"):city.residentLife.raining=float(weather.amount)*(1.-float(weather.snow))>.23
		if int(city.team)==0 and game.has("ecologyVersion"):
			var event:=str(weather.get("event",""))
			if city.get("localEvent","")!=event:
				city.localEvent=event
				if not event.is_empty():
					var place:=LivingAtlas.place(grid[int(city.r)*Grid.COLS+int(city.c)])
					var summary:=str(city.name)+" · "+place+" · "+tr(event)
					if not game.has("events"):game.events=[]
					game.events.append({"time":game.time,"text":summary,"city":city.id,"c":city.c,"r":city.r})
					if game.events.size()>40:game.events.pop_front()
		Economy.demographics_turn(city,economy,sites,nearby_water(city),int(game.ages[city.team]),Economy.tempo_factor(game),weather.water,float(game.time))
		economy.resources = economy.realms[city.team].resources
		economy.pop = economy.realms[city.team].pop
		economy.tech = economy.realms[city.team].tech

func ensure_sea_distances() -> PackedInt32Array:
	if sea_distances.size()!=grid.size():sea_distances=Naval.sea_distances(grid)
	return sea_distances

func finish_ship_job(state: Dictionary,city: Dictionary,job: Dictionary) -> bool:
	return Naval.finish_ship(state,city,job,grid,ensure_sea_distances())

func show_training() -> void:
	if not city_created:return
	var fleet_age:=Naval.fleet_era(game,int(game.cities[active_city_index].team))
	for i in unit_select.item_count:
		var hull:=str(unit_select.get_item_metadata(i))
		if Naval.SHIPS.data.has(hull):unit_select.set_item_text(i,Naval.vessel_title(hull,fleet_age))
	refresh_training_status()
	refresh_recruitment_info()
	refresh_retraining_options()
	training_dialog.popup_centered(Vector2i(500,430));fit_game_dialog(training_dialog,Vector2i(500,430))

func open_armourer() -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index]
	if int(city.team)!=0:return
	var era:=int(game.ages[city.team])
	var selected_kind:=str(unit_select.get_selected_metadata())
	if not Recruitment.Issue.UNITS.data.units.has(selected_kind) or Recruitment.Issue.era_of(selected_kind)!=era:
		for i in unit_select.item_count:
			var kind:=str(unit_select.get_item_metadata(i))
			if Recruitment.Issue.UNITS.data.units.has(kind) and Recruitment.Issue.era_of(kind)==era:
				unit_select.select(i)
				break
	show_training()
	open_kit_workshop()

func open_kit_workshop() -> void:
	if not city_created or unit_select.selected<0:return
	var kind:=str(unit_select.get_selected_metadata())
	if not Recruitment.Issue.UNITS.data.units.has(kind):return
	var workshop: Window=preload("res://scripts/attire_workshop.gd").new() if Recruitment.Issue.Attire.on(Recruitment.Issue.era_of(kind)) else preload("res://scripts/equipment_workshop.gd").new()
	training_dialog.add_child(workshop)
	var city: Dictionary=game.cities[active_city_index]
	workshop.pattern_selected.connect(func(spec: Dictionary):
		if not city.has("equipmentPatterns"):city.equipmentPatterns={}
		if spec.is_empty():city.equipmentPatterns.erase(kind)
		else:city.equipmentPatterns[kind]=spec
		refresh_recruitment_info())
	workshop.design_book_selected.connect(func(designs: Array[Dictionary]):
		if designs.is_empty():city.erase("equipmentDesignBook")
		else:city.equipmentDesignBook=designs)
	var library: Variant=city.get("equipmentDesignBook",[])
	workshop.open(kind,int(city.team),str(issue_select.get_selected_metadata()),str(grade_select.get_selected_metadata()),city.get("equipmentPatterns",{}).get(kind,{}),Economy.tempo_factor(game),library if library is Array else [])

func refresh_recruitment_info() -> void:
	if not city_created or unit_select.item_count==0:return
	var kind: String=unit_select.get_item_metadata(unit_select.selected)
	var grade: String=grade_select.get_item_metadata(grade_select.selected)
	var definition: Dictionary=Naval.SHIPS.data[kind] if Naval.SHIPS.data.has(kind) else Economy.DATA.data.troops[kind]
	issue_select.visible=not Naval.SHIPS.data.has(kind)
	var issue: String=issue_select.get_selected_metadata() if issue_select.visible else "standard"
	kit_button.visible=issue_select.visible and Recruitment.Issue.UNITS.data.units.has(kind)
	var city: Dictionary=game.cities[active_city_index]
	var kit: Dictionary=city.get("equipmentPatterns",{}).get(kind,{})
	var cost:=Recruitment.troop_cost(definition,grade,issue,Recruitment.Issue.pattern_cost(kind,kit))
	var parts: Array[String]=[]
	for key in cost:parts.append("%s %.1f" % [Economy.DATA.data.resource_names.get(key,key),float(cost[key])])
	var info: String="Cost: "+(", ".join(parts) if not parts.is_empty() else "tasuta")
	var preview_city={"team":city.team,"c":city.c,"r":city.r,"economy":{"realms":city.economy.realms.duplicate(true),"buildings":city.economy.buildings},"training":city.get("training",[]).duplicate(true),"districts":city.get("districts",{})}
	var preview: Dictionary=Naval.queue_ship(game,preview_city,kind,grade,grid,ensure_sea_distances()) if Naval.SHIPS.data.has(kind) else Recruitment.queue_land_unit(game,preview_city,kind,grade,issue,kit)
	if preview.has("error"):info+="\n"+str(preview.error)
	recruitment_info.text=info

func queue_selected_unit() -> void:
	if not city_created or unit_select.item_count==0:return
	var kind: String=unit_select.get_item_metadata(unit_select.selected)
	var grade: String=grade_select.get_item_metadata(grade_select.selected)
	var result: Dictionary=Naval.queue_ship(game,game.cities[active_city_index],kind,grade,grid,ensure_sea_distances()) if Naval.SHIPS.data.has(kind) else Recruitment.queue_land_unit(game,game.cities[active_city_index],kind,grade,str(issue_select.get_selected_metadata()),game.cities[active_city_index].get("equipmentPatterns",{}).get(kind,{}))
	if result.has("error"):
		training_status.text=result.error
		update_status(result.error)
	else:
		update_resources_status();refresh_training_status()

func refresh_retraining_options() -> void:
	if retrain_select==null or not city_created:return
	retrain_select.clear();var city: Dictionary=game.cities[active_city_index]
	for source in game.units.size():
		var unit: Dictionary=game.units[source]
		if int(unit.team)!=0 or float(unit.get("hp",0))<=0 or ArmyExperience.is_garrisoned(unit):continue
		var replacement: Variant=EraAvailability.unit_successor(game,0,unit.kind)
		if replacement==null:continue
		var home:=false
		for army in game.armies:
			if int(army.team)==0 and int(army.get("id",0))==int(unit.get("armyId",0)) and int(army.c)==int(city.c) and int(army.r)==int(city.r) and army.get("path",[]).is_empty():home=true;break
		if not home:continue
		var old_name: String=Economy.DATA.data.troops[unit.kind].name;var new_name: String=Economy.DATA.data.troops[replacement].name
		retrain_select.add_item(old_name+" → "+new_name);retrain_select.set_item_metadata(retrain_select.item_count-1,{"source":source,"kind":replacement})
	if retrain_select.item_count==0:retrain_select.add_item("There are no units in the town to retrain");retrain_select.set_item_metadata(0,null)

func retrain_selected_unit() -> void:
	if retrain_select==null or retrain_select.selected<0:return
	var option: Variant=retrain_select.get_item_metadata(retrain_select.selected)
	if option==null:update_status("There are no units in the town to retrain.");return
	var result:=Recruitment.queue_retraining(game,game.cities[active_city_index],int(option.source),str(option.kind))
	if result.has("error"):training_status.text=result.error;update_status(result.error);return
	update_resources_status();refresh_training_status();refresh_retraining_options();update_status("The unit was added to paid retraining.")

func refresh_training_status() -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index]
	var lines: Array[String]=[]
	for job in city.get("training",[]):
		lines.append("%s%s · %.0f / %.0f" % ["Retraining: " if job.get("upgradeSource")!=null else "",Naval.vessel_title(job.kind,int(job.get("hullEra",Naval.fleet_era(game,int(city.team))))) if job.get("ship",false) else Economy.DATA.data.troops.get(job.kind,{}).get("name",job.kind),float(job.progress),float(job.total)])
		var stage:=Recruitment.Issue.stage(job)
		if not stage.is_empty():lines[-1]+=" · "+stage
	var count:=0
	for unit in game.units:
		if unit.team==city.team and float(unit.get("hp",0))>0:count+=1
	training_status.text="Units: %d\n%s" % [count,"\n".join(lines) if not lines.is_empty() else "The training queue is empty."]

func show_basic_labor() -> void:
	if not city_created:return
	labor_structure_stamp=""
	labor_dialog.hide();game_hud.dock_menu.open_menu("labor")

func labor_icon(key: String) -> TextureRect:
	var icon:=TextureRect.new()
	icon.texture=ActionArt.coin(ActionArt.texture(key))
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(27,27)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return icon

func refresh_basic_labor() -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index]
	var realm: Dictionary=city.economy.realms[city.team]
	var employed:=float(realm.get("employed",0));var population:=float(realm.pop)
	labor_summary_cards.workers.value.text="%.2f / %.0f" % [employed,population];labor_summary_cards.workers.sub.text="Free %.2f" % maxf(0,population-employed)
	for key in ["bread","grain","wood","stone"]:
		labor_summary_cards[key].value.text="%.1f / min" % labor_delivered_per_minute(realm,float(city.economy.time),key)
		labor_summary_cards[key].sub.text="Average of the last 5 min"
	labor_summary_cards.science.value.text="%.1f p / min" % Research.science_rate(game,int(city.team));labor_summary_cards.science.sub.text="Whole realm"
	labor_summary.text="Housing %.1f · Food need %.1f / min · Water need %.1f / min" % [Economy.housing_capacity(city.economy.buildings),population*Economy.MEAL,population*0.45]
	labor_builder_limit.set_block_signals(true);labor_builder_limit.max_value=maxf(3,float(realm.pop))
	labor_builder_limit.set_value_no_signal(float(city.get("builderCount",1)));labor_builder_limit.set_block_signals(false)
	labor_builder_status.text="Working %.2f" % float(city.get("buildersAssigned",0))+("" if city.get("builderManual",false) else " · auto")
	var structures: Array=[]
	for building in city.economy.buildings:
		if building.get("virtual",false) or not building.get("ready",false) or float(building.get("hp",0))<=0 or building.type not in Labor.IMPLEMENTED:continue
		var definition: Dictionary=Economy.DATA.data.buildings.get(building.type,{})
		if float(definition.get("workers",0))<=0:continue
		structures.append(building)
	var stamp:=str(city.id)+":"+str(structures.map(func(b):return [b.type,b.get("x"),b.get("z"),b.get("id")]))
	var changed:=stamp!=labor_structure_stamp or structures.size()!=labor_workplace_rows.size()
	if not changed:
		for i in structures.size():
			if not is_same(structures[i],labor_workplace_rows[i].building):changed=true;break
	if changed:
		labor_structure_stamp=stamp;labor_workplace_rows.clear()
		for child in labor_workplaces.get_children():labor_workplaces.remove_child(child);child.queue_free()
		for building in structures:
			var definition: Dictionary=Economy.DATA.data.buildings[building.type]
			var row:=HBoxContainer.new();labor_workplaces.add_child(row)
			row.add_child(labor_icon(ActionArt.workplace(building.type)))
			var name:=Label.new();name.text=str(definition.name);name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(name)
			var limit:=SpinBox.new();limit.min_value=0;limit.max_value=float(definition.get("workers",0));limit.step=0.01;limit.custom_arrow_step=0.25;limit.custom_minimum_size.x=88
			limit.value_changed.connect(change_workplace_labor.bind(building));row.add_child(limit)
			var status:=Label.new();status.custom_minimum_size.x=85;row.add_child(status)
			labor_workplace_rows.append({"building":building,"limit":limit,"status":status,"name":name})
	for item in labor_workplace_rows:
		var building: Dictionary=item.building;var definition: Dictionary=Economy.DATA.data.buildings[building.type]
		var limit: SpinBox=item.limit;limit.set_block_signals(true)
		limit.set_value_no_signal(0.0 if building.get("disabled",false) else float(building.get("workerLimit",definition.get("workers",0))));limit.set_block_signals(false)
		item.status.text="Working %.2f" % float(building.get("assigned",0));item.name.tooltip_text=str(building.get("status","Waiting"))+" · %d%%" % roundi(float(building.get("efficiency",0))*100)
	var training: Array=city.get("training",[]);labor_training_row.visible=not training.is_empty()
	if not training.is_empty():
		var job: Dictionary=training[0];labor_training_limit.set_block_signals(true);labor_training_limit.set_value_no_signal(float(job.get("workerLimit",1)));labor_training_limit.set_block_signals(false)
		labor_training_status.text="Working %.2f" % float(job.get("assigned",0))
	var jobs: Dictionary=city.get("basicJobs",{"berries":1,"wood":1,"stone":1,"clay":1})
	var assigned: Dictionary=city.get("basicAssigned",{})
	for key in ["berries","wood","stone","clay"]:
		var control: SpinBox=basic_job_limits[key]
		control.set_block_signals(true)
		control.max_value=maxf(3,float(city.economy.realms[city.team].pop))
		control.set_value_no_signal(float(jobs.get(key,1)))
		control.set_block_signals(false)
		var status_label: Label=basic_job_status[key]
		status_label.text="Working %.2f" % float(assigned.get(key,0))

func change_builder_limit(value: float) -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index];city.builderCount=snappedf(value,0.25);city.builderManual=true
	Labor.allocate(game,city);refresh_basic_labor()

func labor_delivered_per_minute(realm: Dictionary,seconds: float,key: String) -> float:
	var end:=floori(seconds/60.0);var total:=0.0
	for minute in realm.get("deliveryHistory",{}):
		var n:=int(minute)
		if n>=end-4 and n<=end:total+=float(realm.deliveryHistory[minute].get(key,0))
	return total/minf(5.0,maxf(1.0,ceilf(seconds/60.0)))

func change_workplace_labor(value: float,building: Dictionary) -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index]
	if not city.economy.buildings.has(building):return
	value=snappedf(value,0.25);building.workerLimit=value;building.disabled=value<=0.0
	Labor.allocate(game,city);refresh_basic_labor()
	if is_instance_valid(game_hud.building_inspector) and game_hud.building_inspector.visible:game_hud.building_inspector.refresh()

func change_training_labor(value: float) -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index];var training: Array=city.get("training",[])
	if training.is_empty():return
	training[0].workerLimit=snappedf(value,0.25);Labor.allocate(game,city);refresh_basic_labor()

func change_basic_labor(value: float,key: String) -> void:
	if not city_created:return
	var city: Dictionary=game.cities[active_city_index]
	if not city.has("basicJobs"):city.basicJobs={"berries":1,"wood":1,"stone":1,"clay":1}
	var limit_value:=snappedf(value,0.25)
	if detail_mode and not detail_inspection and not settler_mode and limit_value!=float(city.basicJobs.get(key,0)):
		var at: Dictionary=city.world.get("workers",{}).get("basic:"+key,city.economy.buildings[0])
		detail_root.Feedback.order(detail_root,Vector2(at.x,at.z))
	city.basicJobs[key]=limit_value
	Labor.allocate(game,city)
	refresh_basic_labor()

func show_resource_details() -> void:
	if not city_created:return
	var viewport_size:=get_viewport().get_visible_rect().size
	resources_detail.custom_minimum_size=Vector2(maxf(220,minf(520,viewport_size.x-80)),maxf(160,minf(420,viewport_size.y-150)))
	resources_dialog.title="Town stocks · "+str(game.cities[active_city_index].name)
	resources_detail.stamp=""
	refresh_resource_details()
	resources_dialog.popup_centered(Vector2i(580,420))
	# Akna kõrgus sisu järgi: vähese varuga linnal pole tühja ala.
	await get_tree().process_frame
	if not is_instance_valid(resources_detail) or not resources_dialog.visible:return
	var content: float=resources_detail.body.get_combined_minimum_size().y+8
	resources_detail.custom_minimum_size.y=clampf(content,120,maxf(160,viewport_size.y-170))
	fit_game_dialog(resources_dialog,Vector2i(580,int(resources_detail.custom_minimum_size.y)+130))

func refresh_resource_details() -> void:
	if not city_created or resources_detail==null:return
	resources_detail.refresh()

func update_resources_status() -> void:
	if not city_created: return
	var realm: Dictionary = game.cities[active_city_index].economy.realms[0]
	var stock: Dictionary = realm.resources
	resources_label.text = "Residents %d · food %.1f · water %.1f · wood %.1f · stone %.1f" % [int(realm.pop),CityNeeds.food_total(stock),float(stock.get("water",0)),float(stock.get("wood",0)),float(stock.get("stone",0))]
	if resources_dialog.visible:refresh_resource_details()
	if labor_dialog.visible or (game_hud.dock_menu.visible and game_hud.dock_menu.kind=="labor"):refresh_basic_labor()
	if training_dialog.visible:
		refresh_training_status()
		refresh_recruitment_info()


func generation_failed(message: String) -> void:
	pending_uduoru=false
	if generation_thread!=null and generation_thread.is_started():generation_thread.wait_to_finish()
	generation_thread=null
	pending_load={}
	paused=false
	generate_button.disabled=false
	show_world_load_error(message)

func show_world_load_error(message: String) -> void:
	update_status(message,false)
	game_hud.game_menu.world_load_failed(message)


func is_coast(c: int,r: int) -> bool:
	for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var x: int = c+d.x;var z: int = r+d.y
		if x>=0 and x<Grid.COLS and z>=0 and z<Grid.ROWS and not grid[z*Grid.COLS+x].land:return true
	return false

var city_cell_cache_frame:=-1
var city_cell_cache:Dictionary={}

func city_cell_data(city: Dictionary) -> Dictionary:
	var c: int=city.c;var r: int=city.r
	var index:=r*Grid.COLS+c
	var cell: Dictionary=grid[index]
	if not cell.land or cell.get("webGeneratedV331",false):return cell
	var frame:=Engine.get_process_frames()
	if frame!=city_cell_cache_frame:
		city_cell_cache.clear()
		city_cell_cache_frame=frame
	var biome:=visual_biome(index)
	var seed_value:=int(game.seed)
	var version:=int(game.get("geographyVersion",7))
	var start:=false
	for p in starts:
		if int(p.c)==c and int(p.r)==r:start=true;break
	var legacy_biome:=str(cell.get("biome","")) if cell.get("legacyBiomeV250",false) else ""
	if not cell.has("detailCoastPort"):
		cell.detailCoastPort=DetailTerrainScript.tile_has_coast(grid,c,r)
	var stamp:=[seed_value,version,cell.get("ecotype",""),start,legacy_biome,cell.get("legacyBiomeV250",false),cell.mountain,cell.h,cell.get("river",false),cell.detailCoastPort,moisture[index],biome]
	var cached:Array=city_cell_cache.get(index,[])
	if not cached.is_empty() and cached[0]==stamp:
		cell.biome=cached[1]
		cell.deposits.merge(cached[2],true)
		return cell
	var n:=Geography.noise(c+181,r+43,seed_value)
	var basic_forest: bool = legacy_biome=="forest" if cell.get("legacyBiomeV250",false) else (not cell.mountain and Geography.noise(c+40,r+60,seed_value)>0.55 if version<7 else woodland(cell,moisture[index],seed_value))
	cell.biome="hills" if cell.mountain else "forest" if basic_forest else "plains"
	var wood:=basic_forest or n>0.35 or start if version<7 else biome in ["forest","jungle","taiga","lush_river","grassland"] or (biome=="steppe" and n>0.35) or start
	var stone: bool = cell.h>16 or n<0.3 or start
	var water: bool = start or cell.detailCoastPort or cell.get("river",false) or Geography.noise(c+19,r+29,seed_value)>0.58
	var game_resource:=start or (wood and Geography.noise(c+731,r+85,seed_value)>0.28)
	var ore: bool=cell.h>16 and Geography.noise(c,r+883,seed_value)>0.35
	var base_deposits={"wood":wood,"stone":stone,"water":water,"game":game_resource,"grain":not cell.mountain and not basic_forest and n>0.24,"ore":ore,"oil":not cell.mountain and Geography.noise(c+615,r+399,seed_value)>0.76,"clay":start or (water and Geography.noise(c+240,r+340,seed_value)>0.28),"copper":start or (ore and Geography.noise(c+370,r+470,seed_value)>0.38),"tin":start or (ore and Geography.noise(c+390,r+490,seed_value)>0.52),"fish":cell.get("river",false)}
	if cell.has("ecotype"):LivingAtlas.deposits(cell,base_deposits,start,seed_value)
	city_cell_cache[index]=[stamp,cell.biome,base_deposits]
	cell.deposits.merge(base_deposits,true)
	return cell

func city_navigation_bounds(city: Dictionary) -> Rect2i:
	# Trail indices use the bounds recorded in the save, including older web saves.
	const INLAND := Rect2i(-109, -94, 219, 189)
	const COAST := Rect2i(-132, -117, 265, 235)
	var saved: Variant = city.get("world", {}).get("navBounds")
	if saved is Dictionary:
		var bounds := Rect2i(int(saved.get("minX", 0)), int(saved.get("minZ", 0)), int(saved.get("w", 0)), int(saved.get("h", 0)))
		if bounds == INLAND or bounds == COAST:
			return bounds
	return COAST if is_coast(int(city.c), int(city.r)) else INLAND

func saved_city_terrain_jobs(cities: Array) -> Array:
	var tiles: Dictionary = {}
	for city: Dictionary in cities:
		for context: Dictionary in DistrictContexts.contexts(city):
			var cell := Vector2i(int(context.c), int(context.r))
			if not tiles.has(cell) and cell.x >= 0 and cell.x < Grid.COLS and cell.y >= 0 and cell.y < Grid.ROWS:
				tiles[cell] = {"cell": cell, "bounds": city_navigation_bounds(context)}
	return tiles.values()

static func prepare_saved_city_tile(index: int, tiles: Array, cells: Array, samples: PackedFloat32Array, world_seed: int, topology: Dictionary, cliffs: CliffGround) -> void:
	var tile: Dictionary = tiles[index]
	var cell: Vector2i = tile.cell
	var bounds: Rect2i = tile.bounds
	var graph := topology.duplicate()
	tile.heights = DetailTerrainScript.tile_heights(cells, cell.x, cell.y)
	tile.visual = sample_detail_visual(cells, samples, cell.x, cell.y, world_seed, graph, cliffs)
	tile.river = sample_city_river(cells, samples, graph, world_seed, cell.x, cell.y, tile.heights)
	tile.mask = DetailTerrainScript.walkable_mask(tile.heights, tile.visual.ground, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, tile.river)
	# The mask belongs only to this job. Cliff geometry is already used
	# read-only by the detail sampler above and stays fixed until join.
	cliffs.paint_navigation(tile.mask,bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,Grid.center(cell.x,cell.y))
	tile.cliff_revision=cliffs.revision

func refresh_house_context(ctx:Dictionary)->void:
	var runtime:=ensure_city_runtime(ctx)
	runtime.nav.rebuild(ctx.economy.buildings,ctx.world.resources)
	var view:=visible_city_detail(ctx)
	if view!=null:view.refresh_buildings(ctx,DetailView.Period.campaign_age(game,int(ctx.team)))

func ensure_city_runtime(city: Dictionary) -> Dictionary:
	Aside.breathe()
	var key:=str(int(city.id))+(":"+str(int(city.c))+":"+str(int(city.r)) if city.has("districtOf") else "")
	var fort_age:=DetailView.Period.campaign_age(game,int(city.team))
	if city_runtimes.has(key) and int(city_runtimes[key].get("fortificationEra",-1))==fort_age:return city_runtimes[key]
	# Only scan the city on creation or an era change, never per agent query.
	for building:Dictionary in city.economy.buildings:
		if building.type in FortProfile.TYPES and not building.has("fortificationEra"):building.fortificationEra=fort_age
		if building.type=="field" and not building.get("fieldCleared",false):
			Builder.clear_footprint(city.world,building);building.fieldCleared=true
	if city_runtimes.has(key):city_runtimes[key].fortificationEra=fort_age;return city_runtimes[key]
	var cell := Vector2i(int(city.c), int(city.r))
	var bounds := city_navigation_bounds(city)
	var surface_key := detail_surface_key(cell.x, cell.y, game, int(crossing_stamps.get(cell,0)))
	var prepared: Dictionary = prepared_city_terrain.get(surface_key, {})
	prepared_city_terrain.erase(surface_key)
	if prepared.get("cliff_revision",-1)!=cliff_ground.revision:prepared={}
	var heights: Array
	var visual: PackedVector4Array
	var river: RefCounted
	var walkable: PackedByteArray
	if not prepared.is_empty():
		heights = prepared.heights
		visual = prepared.visual.ground
		river = prepared.river
		river_navigation_cache["%d:%d" % [cell.x, cell.y]] = river
		cache_detail_visual(surface_key, prepared.visual)
		if prepared.bounds == bounds:
			walkable = prepared.mask
	else:
		heights = DetailTerrainScript.tile_heights(grid, cell.x, cell.y)
		visual = detail_visual_for(cell.x, cell.y)
		river = river_navigation_for(cell.x, cell.y, heights)
	if walkable.is_empty():
		walkable = DetailTerrainScript.walkable_mask(heights, visual, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, river)
		cliff_ground.paint_navigation(walkable,bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,Grid.center(cell.x,cell.y))
	var nav := LocalNav.from_base_mask(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, walkable)
	nav.bind_world(city.world)
	nav.survey_fortifications=preload("res://scripts/curtain_stairs.gd").survey.bind(city)
	nav.rebuild(city.economy.buildings,city.world.resources)
	var production:=Lumber.new()
	for cargo in city.economy.cargo:
		if cargo.has("portCargoId"):production.next_cargo_id=maxi(production.next_cargo_id,int(cargo.portCargoId)+1)
	var runtime={"fortificationEra":fort_age,"heights":heights,"visual":visual,"nav":nav,"river":river,"production":production,"training":Training.new(),"market":MarketHouseholds.new(),"builder_navs":{}}
	city_runtimes[key]=runtime
	return runtime

func prepare_city_navigation(city: Dictionary) -> void:
	var runtime:=ensure_city_runtime(city)
	city_heights=runtime.heights
	city_nav=runtime.nav
	city_river_nav=runtime.river
	lumber_sim=runtime.production
	training_sim=runtime.training

func build_ground(runtime: Dictionary,x: float,z: float) -> bool:
	return DetailTerrainScript.contains_local(Vector2(x,z)) and DetailTerrainScript.dry_ground(runtime.heights,runtime.visual,x,z) and (runtime.river==null or runtime.river.passable(x,z))

func build_terrain_passable(x: float,z: float,_team: int) -> bool:
	var city:=current_build_context()
	return not city.is_empty() and build_ground(ensure_city_runtime(city),x,z)

func placement_economy(city: Dictionary) -> Dictionary:
	return DistrictContexts.build_economy(FamilyBudget.parent_of(game,city),city) if city.has("districtOf") else city.economy

func build_site_clear(x: float,z: float,type: String,_team: int) -> bool:
	return city_site_clear(current_build_context(),x,z,type)

func city_site_clear(city:Dictionary,x:float,z:float,type:String)->bool:
	for resource in city.world.resources:
		if resource.kind in ["tree","berry","game","fish"] or resource.get("removed",false):continue
		if MineralSites.TYPES.get(type,"")==resource.kind and resource.get("depositSite",false):continue
		var distance: float = 10 if resource.get("depositSite",false) else 4.5
		if absf(resource.x-x)<distance and absf(resource.z-z)<distance:return false
	return true

func refresh_build_info() -> void:
	if build_info==null or build_select==null or build_select.item_count==0:return
	var type: String=build_select.get_item_metadata(build_select.selected)
	var cost := placement_cost(current_build_context(),type)
	var text := "Price · " + BuildFeedback.cost_line(cost)
	var city := current_build_context()
	if not city.is_empty():
		var rule := city_build_error(city, type)
		if type=="bridge":text+=" · "+ford_description(Vector2i(int(city.c),int(city.r)))
		if not rule.is_empty():
			text += " · " + rule
		var missing := BuildFeedback.shortage(city.economy.realms[city.team].resources, cost)
		if not missing.is_empty():
			text += " · Missing " + BuildFeedback.format(missing)
	build_info.text = text

func update_field_controls(index: int) -> void:
	refresh_build_info()
	var field_selected: bool=build_select.get_item_metadata(index)=="field"
	field_width.visible=field_selected;field_depth.visible=field_selected
	if not field_selected:
		field_drag_start=null
		if field_preview!=null:field_preview.queue_free();field_preview=null

func place_city_building() -> void:
	if not city_created or settler_mode or not can_build_on_detail() or build_select.item_count==0:return
	var city: Dictionary=current_build_context()
	var type: String=build_select.get_item_metadata(build_select.selected)
	if not offer_draft.is_empty() and offer_draft.type == type:
		if drawing_custom_plot():finish_custom_plot()
		else:publish_offer(city)
		return
	if type=="house" and house_mode==HouseSites.MANUAL and not manual_house_ready:
		open_type_house_designer(type,build_select.selected)
		return
	var house_choice: Dictionary = {}
	var cost := placement_cost(city,type)
	var error := city_build_error(city, type)
	if not error.is_empty():update_status(error);return
	var missing := BuildFeedback.shortage(city.economy.realms[city.team].resources, cost)
	if not missing.is_empty() and not (type=="house" and house_mode==0):update_status("Missing: " + BuildFeedback.format(missing));return
	if type=="bridge":
		var access: Variant=bridge_worksite(city)
		if access==null:update_status("The builder cannot reach the riverbank.");return
		var result:=BridgeRules.place(city,grid[int(city.r)*Grid.COLS+int(city.c)],build_angle)
		if result.has("error"):update_status(result.error);return
		result.building.accessEntry=access
		detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
		build_placement_mode=false;clear_building_preview();update_resources_status();update_status("The bridge is in the build queue.");return
	var target:=build_position
	var rental:=rental_plot_at(city,target) if type=="house" else {}
	if not rental.is_empty():target=Vector2(rental.x,rental.z)
	var field: Dictionary={}
	var attachment: Dictionary={}
	var coast_placement: Dictionary={}
	var deposit_id: int=-1
	var checked_plan:Dictionary={}
	if type=="field":
		field={"x":target.x,"z":target.y,"width":field_width.value,"depth":field_depth.value}
		if build_angle!=null:field.buildingRotationV228=float(build_angle);field.freeRotationV243=true
		var field_error:=field_site_error(city,field)
		if not field_error.is_empty():update_status(field_error);return
	else:
		var check:=building_site_check(city,type,target,rental,"",true)
		if check.has("error"):update_status(check.error);return
		house_choice=check.get("house",{})
		checked_plan=check.get("preview_candidate",{}).get("houseDesignV354",{})
		cost=house_choice.quote.cost if house_choice.has("quote") else placement_cost(city,type,int(house_choice.get("shape",-1)))
		target=check.point;coast_placement=check.coast;deposit_id=check.deposit_id;attachment=check.attachment
	var passable: Callable=build_terrain_passable
	if type in ["dock","harborcrane","lighthouse"]:passable=func(_x,_z,_team):return true
	if type in FortProfile.TOWERS and coast_placement.has("seaFooting"):passable=func(x,z,_team):return Vector2(x,z).is_equal_approx(target)
	var economy:=placement_economy(city)
	var design:Dictionary=game.get("houseDesignTemplatesV354",{}).get(type,{})
	if not checked_plan.is_empty():
		design=checked_plan
	elif type=="house" and not house_choice.is_empty():
		design=house_choice.design if house_choice.has("design") else HouseSites.design(house_designer_id(type,city),house_choice.shape,HouseSites.recipe(city.economy.realms[city.team].resources))
	if type=="watchtower" and tower_tier==FortProfile.TIMBER_SMALL:design={}
	var result:=Economy.place_building(economy,int(city.team),type,target,passable,build_site_clear,true,cost,attachment.get("angle"))
	if result.has("error"):update_status(result.error);return
	if city.has("districtOf"):city.economy.buildings.append(result.building)
	if LandMarket.eligible(type):
		result.building.tenure="rented"
		result.building.ownerAuto=false
	if not rental.is_empty():
		result.building.streetHome=true
		result.building.streetAddress=rental.streetAddress.duplicate()
		result.building.retainedLot=[]
		for vertex in LandMarket.polygon(rental):result.building.retainedLot.append(HouseSites.Geometry.dict_point((vertex-target).rotated(house_choice.yaw)))
		if city.get("landOffers",[]).has(rental):
			city.landOffers.erase(rental)
			city.landRevision=int(city.get("landRevision",0))+1
	if type=="house":
		result.building.housePlanMode=house_mode
		if house_mode==HouseSites.MANUAL:result.building.ownerAuto=false
		if house_choice.has("gate"):
			result.building.accessEntry={"x":house_choice.gate.x,"z":house_choice.gate.y}
	if not DetailView.saved_design_id(type,design).is_empty():result.building.houseDesignV354=design.duplicate(true)
	if type=="harbor":result.building.shipyardOnly=true
	if not coast_placement.is_empty():
		for key in ["shoreAngle","landEntry","baseY","riverBankV276","inlandCoast","seaFooting","pierY"]:
			if coast_placement.has(key):result.building[key]=coast_placement[key]
	if not attachment.is_empty():
		result.building.buildingRotationV228=attachment.angle
	elif build_angle!=null and type not in ["dock","harborcrane","lighthouse"] and rental.is_empty():
		result.building.buildingRotationV228=float(build_angle);result.building.freeRotationV243=true
	elif not house_choice.is_empty():
		result.building.buildingRotationV228=house_choice.yaw;result.building.freeRotationV243=true
	elif not attachment.is_empty():result.building.buildingRotationV228=attachment.angle
	if type=="field":
		result.building.width=field.width;result.building.depth=field.depth
		for resource in city.world.resources:
			if resource.kind in ["tree","berry","game"] and FarmingRules.field_contains(result.building,resource):
				resource.removed=true;resource.amount=0
		city.world.revision=int(city.world.get("revision",0))+1
	if type=="field" and field_preview!=null:field_preview.queue_free();field_preview=null
	if deposit_id>=0:result.building.depositId=deposit_id
	if type=="watchtower":result.building.woodFortTierV1757=tower_tier
	if type in FortProfile.TYPES:result.building.fortificationEra=DetailView.Period.campaign_age(game,int(city.team))
	Builder.clear_footprint(city.world,result.building)
	ensure_city_runtime(city).nav.rebuild(city.economy.buildings,city.world.resources)
	detail_root.sync_buildings(city,DetailView.Period.campaign_age(game,int(city.team)))
	detail_root.sync_removed_resources(city.world.resources,elapsed,city.economy.buildings)
	if type in FortProfile.TOWERS:refresh_neighbor_fortifications(city)
	update_resources_status()
	build_placement_mode=false;clear_building_preview()
	update_status("In build queue: "+Economy.DATA.data.buildings[type].name+". One builder is bringing materials.")



static func finite_save_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func valid_partial_save(data: Variant) -> bool:
	return valid_save_data(data)

static func valid_save_data(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema")!=1 or data.get("source")!="2d9ff3999235ba8c95afa57d0cc0a245090ffc9d":return false
	var saved: Variant=data.get("game")
	if not saved is Dictionary:return false
	if not finite_save_number(saved.get("seed")) or saved.seed<0 or saved.seed>4294967295:return false
	if not finite_save_number(saved.get("time")) or saved.time<0:return false
	# These fields are read into typed variables after the current world
	# has been replaced. Reject damaged snapshots before starting generation.
	if not data.get("selected_world",{}) is Dictionary or not data.get("settler",{}) is Dictionary:return false
	var site:Variant=data.get("site_position",[0,0])
	if not site is Array or site.size()!=2 or not finite_save_number(site[0]) or not finite_save_number(site[1]):return false
	if not finite_save_number(saved.get("mapSizeIndex",2)):return false
	for key in ["settlers","cities","research","ages","explored"]:
		if not saved.get(key) is Array:return false
	var teams:int=saved.ages.size()
	var size_index:=int(saved.get("mapSizeIndex",2))
	if size_index<0 or size_index>=Setup.SIZES.size():return false
	var dims:Vector2i=Setup.SIZES[size_index]
	if teams<2 or teams>6 or saved.research.size()!=teams or saved.explored.size()!=teams:return false
	for i in teams:
		var age:Variant=saved.ages[i]
		if not finite_save_number(age) or age<0 or age>6 or age!=floorf(age):return false
		if not saved.explored[i] is Dictionary:return false
	for r in saved.research:
		if not r is Dictionary or not r.get("known") is Array or not r.get("progress") is Dictionary or not r.get("queue") is Array:return false
	if not data.get("city_created",false) is bool:return false
	var has_city: bool=data.get("city_created",false)
	if has_city:
		if saved.cities.is_empty():return false
		for city in saved.cities:
			if not city is Dictionary or not city.get("economy") is Dictionary or not city.get("world") is Dictionary:return false
			for key in ["id","team","c","r"]:
				if not finite_save_number(city.get(key)):return false
			var team:=int(city.team);var c:=int(city.c);var r:=int(city.r)
			if team<0 or team>=teams or c<0 or c>=dims.x or r<0 or r>=dims.y:return false
			if not city.economy.get("realms") is Array or city.economy.realms.size()<=team or not city.economy.get("buildings") is Array or not city.economy.get("cargo") is Array:return false
			if not city.world.get("resources") is Array or not city.economy.realms[team] is Dictionary:return false
			if not city.economy.realms[team].get("resources") is Dictionary:return false
		if data.get("settler_mode",false):
			var selected_id:=int(data.get("active_settler_id",-1));var selected_found:=false
			for person in saved.settlers:
				if person is Dictionary and int(person.get("id",-1))==selected_id and int(person.get("team",-1))==0 and person.has("c") and person.has("r") and person.get("path") is Array:selected_found=true;break
			if not selected_found:return false
	else:
		var player_found:=false
		for a in saved.settlers:
			if a is Dictionary and int(a.get("team",-1))==0 and a.has("c") and a.has("r") and a.get("path") is Array:player_found=true;break
		if not player_found and (saved.get("winner")==null or not data.get("settler") is Dictionary or not data.settler.has("c") or not data.settler.has("r")):return false
	return true


static func normalize_saved_game(data: Variant) -> Variant:
	return WebSave.wrap(data)

static func read_partial_json(path: String) -> Variant:
	var parser:=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK:return null
	return parser.data

# Each urban detail tile uses the town's resources and prerequisites.
func ai_urban_contexts(city: Dictionary) -> Array:
	var result: Array=[city]
	var urban: Dictionary=territory_allocation.get("urban",{}).get(str(int(city.id)),{})
	for key in urban:
		var bits: PackedStringArray=str(key).split(":")
		if bits.size()!=2:continue
		var c:=int(bits[0]);var r:=int(bits[1])
		if c==int(city.c) and r==int(city.r):continue
		if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:continue
		var cell: Dictionary=grid[r*Grid.COLS+c]
		if not cell.get("land",false) or cell.get("mountain",false):continue
		var occupied:=false
		for other in game.cities:
			if int(other.c)==c and int(other.r)==r:occupied=true;break
		if occupied:continue
		var existing: Variant=DistrictContexts.existing(city,Vector2i(c,r))
		result.append(existing if existing!=null else {"c":c,"r":r,"team":city.team,"economy":city.economy,"lazy":true})
	for key in city.get("districts",{}):
		var ctx:Dictionary=city.districts[key]
		if not ctx.get("urbanExpansionV138",false) or not CityTerritory.urban_expansion_fits(city,urban.keys()):continue
		if not result.any(func(item):return int(item.c)==int(ctx.c) and int(item.r)==int(ctx.r)):result.append(ctx)
	return result

func ai_urban_expansions(city: Dictionary,contexts: Array) -> Array:
	var all:=DistrictContexts.all_buildings(city);var houses:=0;var services:=0
	for b in all:
		if float(b.get("hp",0))<=0:continue
		if b.type=="house":houses+=1
		if b.type in ["market","study","warehouse","cellar","well"] and b.get("ready",false):services+=1
	if houses<22 or services<2:return []
	var urban:Dictionary=territory_allocation.get("urban",{}).get(str(int(city.id)),{});var result:=[]
	for key in territory_allocation.get("territory",{}):
		var owner:Dictionary=territory_allocation.territory[key]
		if int(owner.id)!=int(city.id) or urban.has(key):continue
		var bits:=str(key).split(":")
		if bits.size()!=2:continue
		var c:=int(bits[0]);var r:=int(bits[1]);var cell:Dictionary=grid[r*Grid.COLS+c]
		if not cell.land or cell.get("mountain",false) or not CityTerritory.urban_expansion_fits(city,[key]):continue
		if contexts.any(func(ctx):return int(ctx.c)==c and int(ctx.r)==r):continue
		var dense:=false;var connected:=false
		for delta in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
			var tile:Vector2i=Vector2i(c,r)+delta;var neighbor:Variant=DistrictContexts.existing(city,tile)
			if neighbor==null:continue
			var count:=0;var home_count:=0
			for b in neighbor.economy.buildings:
				if float(b.get("hp",0))<=0 or b.get("virtual",false):continue
				if b.type=="house":home_count+=1
				if b.type in ["house","market","well","warehouse","cellar","library","school","public_school","high_school","study","scriptorium"]:count+=1
			if home_count>=8:dense=true
			if count>=2 and (urban.has(DistrictContexts.key(tile)) or neighbor.get("urbanExpansionV138",false)):connected=true
		if dense and connected:result.append({"c":c,"r":r,"team":city.team,"economy":city.economy,"lazy":true,"expandV138":true})
	return result

# Source urban-infill policy: build the first sixteen houses in the centre,
# then prefer a settled nearby district rather than scattered empty hamlets.
func ai_housing_context_rank(parent: Dictionary,ctx: Dictionary) -> float:
	var dist:=absi(int(ctx.c)-int(parent.c))+absi(int(ctx.r)-int(parent.r))
	var homes:=0;var local_homes:=0;var local_count:=0
	for building in parent.economy.buildings:
		if building.type=="house" and float(building.get("hp",0))>0 and not building.get("virtual",false):homes+=1
	if not ctx.get("lazy",false):
		for building in ctx.economy.buildings:
			if float(building.get("hp",0))<=0 or building.get("virtual",false):continue
			local_count+=1
			if building.type=="house":local_homes+=1
	if dist==0:return -200.0 if homes<16 else (18.0 if local_homes<23 else 105.0)
	if dist>1:
		var connected:=false
		for delta in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
			var neighbor: Variant=DistrictContexts.existing(parent,Vector2i(int(ctx.c)+delta.x,int(ctx.r)+delta.y))
			if neighbor==null:continue
			var count:=0
			for building in neighbor.economy.buildings:
				if building.type=="house" and float(building.get("hp",0))>0 and not building.get("virtual",false):count+=1
			if count>=8:connected=true;break
		if not connected:return 450.0+dist*50.0
	var settlement:=(-55.0+local_homes*1.8) if local_homes>0 else (-8.0 if local_count>0 else 32.0)
	return dist*17.0+settlement+(110.0 if local_homes>=12 else 0.0)+(7.0 if ctx.get("expandV138",false) else 0.0)

# A replacement is built and paid for before its predecessor is retired.
# Coordinates identify sites across saves, where dictionaries lose identity.
# Only after a normal civic survey failed. Preview both sites before paying
# for a move. Keep the old workshop open until the new one is operational.
func make_civic_space(city:Dictionary,runtime:Dictionary,kind:String)->bool:
	if int(city.team)<=0 or kind not in Expansion.PRIORITY or city.has("civicMove") or game.get("battle")!=null:return false
	var age:=int(game.ages[int(city.team)])
	if age<1 or float(game.time)<float(city.get("nextGateMove",0.)):return false
	var layout:=CityLayout.context(city,age)
	if layout.inner.size()<3 or Expansion.occupancy(city,layout.outlines[0],runtime.nav)<Expansion.TARGET:return false
	if int(layout.core_counts.get(kind,0))>0 or Expansion.corridor(city).is_empty():return false
	var all:=DistrictContexts.all_buildings(city)
	var rules:=func(k):return CityRules.urban_rule(game,city,city_cell_data(city),k,is_coast(city.c,city.r),city_has_river(city),all)
	if not rules.call(kind).is_empty():return false
	var candidates:Array=[]
	for b:Dictionary in city.economy.buildings:
		if b.type not in Expansion.MOVABLE or b.has("ownerFamily") or b.has("wallUpgradeV184") or b.has("civicReplacement"):continue
		if b.get("disabled",false) or b.get("virtual",false) or not b.get("ready",false) or b.get("hp",0)<=0:continue
		if not CityLayout.fits_inner(layout,b) or not rules.call(b.type).is_empty():continue
		if b.type=="house" and (int(b.get("houseUpgradeLevelV218",0))>0 or Economy.housing_capacity(all)-Economy.house_capacity(b)<ceilf(city.economy.realms[city.team].pop)):continue
		candidates.append(b)
	if candidates.is_empty():return false
	city.nextGateMove=float(game.time)+90.
	var cursor:=int(city.get("gateMoveCursor",0))
	for i in mini(3,candidates.size()):
		var source:Dictionary=candidates[(cursor+i)%candidates.size()]
		city.gateMoveCursor=cursor+i+1
		var budget:Dictionary=Economy.DATA.data.buildings[kind].cost.duplicate()
		var price:Dictionary=Economy.DATA.data.buildings[source.type].cost
		for good in price:budget[good]=float(budget.get(good,0))+float(price[good])
		if not AIStoneDefenses.budget_error(game,city,budget,true).is_empty():continue
		var point:=Vector2(source.x,source.z)
		var trial:=city.duplicate()
		trial.economy=city.economy.duplicate()
		trial.economy.buildings=city.economy.buildings.duplicate()
		trial.economy.buildings.erase(source)
		var probe:=runtime.duplicate()
		probe.nav=runtime.nav.clone_for_placement_probe(true)
		probe.nav.rebuild(trial.economy.buildings,city.world.resources)
		if not place_ai_building(trial,probe,kind,trial,true,1,-1,true,point):continue
		if not place_ai_building(city,runtime,source.type,city,false,28,2):continue
		register_civic_move(city,city,source)
		city.civicMove.priorityUse=kind
		return true
	return false

func tick_civic_relocation(city:Dictionary,runtime:Dictionary)->bool:
	if int(city.team)<=0 or game.get("battle")!=null:return false
	if city.get("civicMove") is Dictionary:
		var move:Dictionary=city.civicMove
		var old_ctx:Variant=DistrictContexts.existing(city,Vector2i(int(move.c),int(move.r)))
		var source:Dictionary={};var destination:Dictionary={}
		if old_ctx!=null:
			for b:Dictionary in old_ctx.economy.buildings:
				if b.type==move.type and is_equal_approx(b.x,move.x) and is_equal_approx(b.z,move.z) and not b.get("virtual",false):source=b;break
		for b:Dictionary in city.economy.buildings:
			if b.type==move.type and is_equal_approx(b.x,move.toX) and is_equal_approx(b.z,move.toZ) and float(b.get("hp",0))>0:destination=b;break
		if destination.is_empty() or source.is_empty():city.erase("civicMove");return false
		if not destination.get("ready",false):
			destination.civicReplacement=true;return false
		destination.erase("civicReplacement")
		if source.type=="house" and Economy.house_capacity(destination)<Economy.house_capacity(source):
			var homes:=DistrictContexts.all_buildings(city);homes.erase(source)
			if Economy.housing_capacity(homes)<ceilf(city.economy.realms[city.team].pop):return false
		if move.has("priorityUse"):
			var use:=str(move.priorityUse)
			var at:=Vector2(source.x,source.z)
			if not CityRules.urban_rule(game,city,city_cell_data(city),use,is_coast(city.c,city.r),city_has_river(city),DistrictContexts.all_buildings(city)).is_empty():
				city.erase("civicMove")
				return false
			# Check the reserved address again after construction. A changed
			# delivery route or depleted stock must not evict the original site.
			var trial:=city.duplicate()
			trial.economy=city.economy.duplicate()
			trial.economy.buildings=city.economy.buildings.duplicate()
			trial.economy.buildings.erase(source)
			var probe:=runtime.duplicate()
			probe.nav=runtime.nav.clone_for_placement_probe(true)
			probe.nav.rebuild(trial.economy.buildings,city.world.resources)
			if not place_ai_building(trial,probe,use,trial,true,1,-1,true,at):return false
		if not retire_civic_site(old_ctx,source):return false
		city.erase("civicMove");city.aiNextCivicCheck=float(game.time)
		if move.has("priorityUse"):
			var use:=str(move.priorityUse)
			city.get("aiPlacementRetry",{}).erase(use)
			city.aiNextBuildCheck=float(game.time)
			place_ai_building(city,runtime,use,city,false,1,-1,true,Vector2(move.x,move.z))
		return true
	if float(game.time)<float(city.get("aiNextCivicCheck",0)):return false
	city.aiNextCivicCheck=float(game.time)+180.
	if not city.get("stoneDefensePlanV166") is Dictionary and not city.get("defensePlanV139") is Dictionary:return false
	var layout:=CityLayout.context(city,int(game.ages[city.team]))
	if layout.inner.is_empty():return false
	var contexts:=DistrictContexts.contexts(city)
	if not city.has("marketReserve") and repair_overlapping_home(city,runtime,layout):return true
	# A mature suburb may keep a second square inside its own completed wall.
	if layout.market!=null:
		var has_central_market:=false
		var outside:Dictionary={};var outside_ctx:Dictionary={}
		var outer:PackedVector2Array=[]
		if city.get("outerRingDiagnosticV184",{}).get("reason","")=="complete" and city.get("outerRingV184") is Dictionary:
			for vertex:Dictionary in CityLayout.outline(city.outerRingV184):outer.append(Vector2(vertex.x,vertex.z))
		for ctx:Dictionary in contexts:
			for b:Dictionary in ctx.economy.buildings:
				if b.type!="market" or not b.get("ready",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
				var physical:=b.duplicate();physical.x+=(ctx.c-city.c)*225.;physical.z+=(ctx.r-city.r)*195.
				if CityLayout.fits_inner(layout,physical):
					if not b.get("disabled",false):has_central_market=true
				elif outer.is_empty() or not CityLayout.fits_inner({"inner":outer},physical):outside=b;outside_ctx=ctx
		if has_central_market and not outside.is_empty() and retire_civic_site(outside_ctx,outside):return true
	if city.has("marketReserve") and int(layout.core_counts.get("market",0))==0:
		var all:=DistrictContexts.all_buildings(city)
		if not all.any(func(b):return b.type=="market" and float(b.get("hp",0))>0):
			if CityRules.urban_rule(game,city,city_cell_data(city),"market",is_coast(city.c,city.r),city_has_river(city),all).is_empty() and place_ai_building(city,runtime,"market",city):
				city.erase("marketReserve");return true
	for type in CityLayout.CENTRAL:
		if int(layout.core_counts.get(type,0))>0:continue
		for ctx:Dictionary in contexts:
			for b:Dictionary in ctx.economy.buildings:
				if b.type!=type or b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
				var cost:Dictionary=Economy.DATA.data.buildings[type].cost
				var can_relocate:=AIStoneDefenses.budget_error(game,city,cost,true).is_empty()
				if not CityRules.urban_rule(game,city,city_cell_data(city),type,is_coast(city.c,city.r),city_has_river(city),DistrictContexts.all_buildings(city)).is_empty():continue
				if can_relocate and place_ai_building(city,runtime,type,city):
					register_civic_move(city,ctx,b)
					if type=="market":city.erase("marketReserve")
					return true
				if type in Refit.USES and adapt_inner_building(city,runtime,layout,type,ctx,b):return true
				if can_relocate and type=="market" and clear_market_parcel(city,runtime,layout):return true
				break
	return fill_walled_blocks(city,runtime,layout)

func repair_overlapping_home(city:Dictionary,runtime:Dictionary,layout:Dictionary)->bool:
	var age:=int(layout.age)
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	var cost:Dictionary=HouseSites.roman_cost(0,stock) if age==2 else Economy.DATA.data.buildings.house.cost
	if not AIStoneDefenses.budget_error(game,city,cost,true).is_empty():return false
	var neighbors:=DistrictContexts.physical_buildings(city,city)
	var home:=UrbanParcels.obstructed_house(neighbors,age)
	if home.is_empty():return false
	var protected:bool=CityLayout.inside_any(layout,Vector2(home.x,home.z))
	for ctx:Dictionary in DistrictContexts.contexts(city):
		var offset:=Vector2((ctx.c-city.c)*225.,(ctx.r-city.r)*195.)
		for source:Dictionary in ctx.economy.buildings:
			if source.type!="house" or float(source.get("hp",0))<=0 or source.get("virtual",false):continue
			if not Vector2(source.x+offset.x,source.z+offset.y).is_equal_approx(Vector2(home.x,home.z)):continue
			if not place_ai_building(city,runtime,"house",city,false,0,-1,protected,null,source):return false
			register_civic_move(city,ctx,source)
			return true
	return false

func fill_walled_blocks(city:Dictionary,runtime:Dictionary,layout:Dictionary)->bool:
	if layout.market==null or city.has("marketReserve") or int(layout.age)<1:return false
	if Expansion.occupancy(city,layout.outlines[0],runtime.nav)>=Expansion.TARGET:return false
	if not AIStoneDefenses.budget_error(game,city,{},true).is_empty():return false
	var homes:Array=[]
	var workshops:Dictionary={}
	for ctx:Dictionary in DistrictContexts.contexts(city):
		var offset:=Vector2((ctx.c-city.c)*225.,(ctx.r-city.r)*195.)
		for b:Dictionary in ctx.economy.buildings:
			if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0:continue
			if not b.get("ready",false):continue
			var missing_service:bool=b.type in ["well","barracks","archery"] and int(layout.core_counts.get(b.type,0))==0
			if b.type!="house" and b.type not in CityLayout.CRAFT and not missing_service:continue
			var physical:=b.duplicate();physical.x+=offset.x;physical.z+=offset.y
			if CityLayout.fits_inner(layout,physical):continue
			if layout.outlines.size()>1 and CityLayout.inside_any(layout,Vector2(physical.x,physical.z)):continue
			var entry:Dictionary={"site":b,"context":ctx,"distance":Vector2(physical.x,physical.z).distance_squared_to(layout.market)}
			if b.type=="house":
				if int(b.get("houseUpgradeLevelV218",0))==0:homes.append(entry)
			elif not workshops.has(b.type):workshops[b.type]=entry
	homes.sort_custom(func(a,b):return a.distance<b.distance)
	var candidates:=homes.slice(0,1)
	candidates.append_array(workshops.values())
	var age:=int(game.ages[int(city.team)])
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	var all:=DistrictContexts.all_buildings(city)
	var cursor:=int(runtime.get("infillCursor",0))
	for i in candidates.size():
		var index:=(cursor+i)%candidates.size()
		var job:Dictionary=candidates[index]
		var type:String=job.site.type
		var cost:Dictionary=HouseSites.roman_cost(0,stock) if type=="house" and age==2 else Economy.DATA.data.buildings[type].cost
		if not AIStoneDefenses.budget_error(game,city,cost,true).is_empty():continue
		if not CityRules.urban_rule(game,city,city_cell_data(city),type,is_coast(city.c,city.r),city_has_river(city),all).is_empty():continue
		# Survey one building at a time to spread path checks across updates.
		runtime.infillCursor=index+1
		if not place_ai_building(city,runtime,type,city,false,0,-1,true):return false
		runtime.infillCursor=0
		register_civic_move(city,job.context,job.site)
		return true
	return false

func retire_civic_site(ctx:Dictionary,source:Dictionary)->bool:
	if BuildingOperations.remove(game,ctx,source,true).has("error"):return false
	var runtime:=ensure_city_runtime(ctx)
	runtime.production.synchronize(runtime.nav,ctx.world,ctx.economy.buildings)
	return true

func adapt_inner_building(city:Dictionary,runtime:Dictionary,layout:Dictionary,type:String,old_ctx:Dictionary,old:Dictionary)->bool:
	var buildings:Array=city.economy.buildings
	var all:=DistrictContexts.all_buildings(city)
	var passable=func(x,z,_team):
		var key:int=runtime.nav.index(x,z)
		return key>=0 and runtime.nav.base[key]!=0
	var clear=func(x,z,kind,_team):return city_site_clear(city,x,z,kind)
	for i in buildings.size():
		var b:Dictionary=buildings[i]
		var reserved:Variant=city.get("marketReserve")
		if reserved is Dictionary and absf(b.x-reserved.x)<18. and absf(b.z-reserved.z)<17.:continue
		if b.type not in Refit.SOURCES or b.type==type or b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0 or not CityLayout.fits_inner(layout,b):continue
		if b.type!="house" and not all.any(func(other):return not is_same(other,b) and other.type==b.type and other.get("ready",false) and float(other.get("hp",0))>0):continue
		var result:=refit_building(city,city,i,type,true,runtime.nav,passable,clear,layout)
		if result.has("error"):continue
		register_civic_move(city,old_ctx,old,result.building)
		return true
	return false

func register_civic_move(city:Dictionary,source_ctx:Dictionary,source:Dictionary,dest:Dictionary={})->void:
	if dest.is_empty():dest=city.economy.buildings.back()
	dest.civicReplacement=true
	city.civicMove={"type":source.type,"c":source_ctx.c,"r":source_ctx.r,"x":source.x,"z":source.z,"toX":dest.x,"toZ":dest.z}

# Keep each workshop or civic service running until its replacement is ready.
func move_market_neighbor(city:Dictionary,runtime:Dictionary,layout:Dictionary,b:Dictionary)->bool:
	var type:=str(b.type)
	# A working successor already provides this service. Retire the obsolete
	# predecessor only when that successor stands outside the reserved square.
	if CityRules.Availability.building_successor(game,int(city.team),type)!=null and CityLayout.has_protected_successor(layout,type,city.marketReserve,DistrictContexts.physical_buildings(city,city)):
		return retire_civic_site(city,b)
	var price:Dictionary=Economy.DATA.data.buildings[type].cost
	if not AIStoneDefenses.budget_error(game,city,price,true).is_empty():return false
	if not CityRules.urban_rule(game,city,city_cell_data(city),type,is_coast(city.c,city.r),city_has_river(city),DistrictContexts.all_buildings(city)).is_empty():return false
	var inside:bool=type in CityLayout.CORE
	if inside and type in Refit.USES and adapt_inner_building(city,runtime,layout,type,city,b):return true
	var zones:Array=[0,1,2] if type=="house" else [-1]
	for zone:int in zones:
		if place_ai_building(city,runtime,type,city,false,0,zone,inside):
			register_civic_move(city,city,b)
			return true
	return false

func clear_market_parcel(city:Dictionary,runtime:Dictionary,layout:Dictionary)->bool:
	var buildings:Array=city.economy.buildings
	var bounds:=Rect2(layout.inner[0],Vector2.ZERO)
	for vertex:Vector2 in layout.inner:bounds=bounds.expand(vertex)
	var options:Array=[]
	var previous:Variant=city.get("marketReserve")
	for x in range(maxi(-104,ceili(bounds.position.x)),mini(105,ceili(bounds.end.x)),4):
		for z in range(maxi(-89,ceili(bounds.position.y)),mini(90,ceili(bounds.end.y)),4):
			var p:=Vector2(x,z)
			if previous is Dictionary and not p.is_equal_approx(Vector2(previous.x,previous.z)):continue
			var plot:Dictionary={"type":"market","x":p.x,"z":p.y}
			if not civic_parcel_dry(runtime,plot) or not CityLayout.fits_inner(layout,plot) or not CityLayout.placement_error(layout,plot).is_empty():continue
			var blockers:Array=[];var eligible:=true
			for b:Dictionary in buildings:
				if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
				var half:=CityLayout.half_size(b)
				if absf(b.x-p.x)>=12.5+maxf(5.,half.x) or absf(b.z-p.y)>=11.7+maxf(5.,half.y):continue
				if b.type not in CityLayout.RELOCATABLE or not b.get("ready",false) or blockers.size()>=5:eligible=false;break
				blockers.append(b)
			if not eligible or blockers.is_empty():continue
			for resource:Dictionary in city.world.resources:
				if resource.kind in ["tree","berry","game","fish"] or resource.get("removed",false):continue
				var radius:=10. if resource.get("depositSite",false) else 4.5
				if absf(resource.x-p.x)<radius and absf(resource.z-p.y)<radius:eligible=false;break
			if eligible:
				var rank:=CityLayout.street_front(layout,"market",p)+blockers.size()*100.
				for blocker:Dictionary in blockers:
					if blocker.type in CityLayout.CORE:rank+=145.
					elif blocker.type!="house":rank+=12.
				if previous is Dictionary and p.is_equal_approx(Vector2(previous.x,previous.z)):rank-=1500.
				options.append({"p":p,"blockers":blockers,"rank":rank})
	options.sort_custom(func(a,b):return a.rank<b.rank)
	var previous_ids:Array=[];var last_probe:LocalNavigation
	var rejected_groups:Dictionary={}
	for option:Dictionary in options:
		var remaining:Array=buildings.duplicate()
		for neighbor:Dictionary in option.blockers:remaining.erase(neighbor)
		var blocker_ids:Array=option.blockers.map(func(b):return buildings.find(b))
		var group_key:=str(blocker_ids)
		if rejected_groups.has(group_key):continue
		var probe:LocalNavigation
		if blocker_ids!=previous_ids:
			probe=runtime.nav.clone_for_placement_probe(true);probe.rebuild(remaining,city.world.resources)
			last_probe=probe;previous_ids=blocker_ids
		else:probe=last_probe
		var p:Vector2=option.p
		# Use the actual market placement rule on the proposed cleared parcel.
		# This includes the constructed footprint, gate openings and depot route.
		var trial:=city.duplicate();trial.economy=city.economy.duplicate();trial.economy.buildings=remaining
		trial.marketReserve={"x":p.x,"z":p.y}
		var trial_runtime:=runtime.duplicate();trial_runtime.nav=probe
		if not place_ai_building(trial,trial_runtime,"market",trial,true,1,-1,true,p):continue
		city.marketReserve={"x":p.x,"z":p.y}
		for neighbor:Dictionary in option.blockers:
			if move_market_neighbor(city,runtime,layout,neighbor):return true
		rejected_groups[group_key]=true
		if previous is Dictionary:city.marketReserve=previous
		else:city.erase("marketReserve")
	return false

# Adding the collision shape can seal the last path to a previously open door.
func civic_door_reachable(runtime:Dictionary,city:Dictionary,site:Dictionary)->bool:
	var probe:LocalNavigation=runtime.nav.clone_for_placement_probe()
	var neighbors:Array=city.economy.buildings.duplicate();neighbors.append(site)
	probe.rebuild(neighbors,city.world.resources)
	var depot:Variant=probe.nearest(LocalNav.door(neighbors[0]),5)
	var door:=LocalNav.door(site)
	var entry:Variant=probe.nearest(door,3)
	return depot!=null and entry!=null and probe.reachable(depot,entry)

func site_ground_error(site:Dictionary,runtime:Dictionary)->String:
	var centre:=Vector2(site.x,site.z)
	var yaw:=-float(site.get("buildingRotationV228",0.))
	var points:=Proportions.ground_samples(site.houseDesignV354)
	var low:=INF
	var high:=-INF
	for local:Vector2 in points:
		var at:=centre+local.rotated(yaw)
		if not DetailTerrainScript.contains_local(at):return "The whole building must fit on the open map tile."
		if not build_ground(runtime,at.x,at.y):return "There is water or an impassable strip of bank under the building."
		var h:float=DetailTerrainScript.detail_height(runtime.heights,at.x,at.y) if runtime.get("visual",PackedVector4Array()).is_empty() else DetailTerrainScript.visual_sample(runtime.visual,at.x,at.y).z
		low=minf(low,h)
		high=maxf(high,h)
	if high-low<=1.8:return ""
	if high-low<=3.6 and runtime.visual.size()==289:
		var sample:=func(x:float,z:float)->float:return DetailTerrainScript.visual_rendered_height(runtime.heights,runtime.visual,x,z)
		var dry:=func(x:float,z:float)->bool:return build_ground(runtime,x,z)
		if DetailView.Foundation.reachable_terrace(site,sample,dry):return ""
	return "The ground is too steep for the building."

func civic_parcel_dry(runtime:Dictionary,b:Dictionary)->bool:
	var half:=CityLayout.half_size(b)
	for dx in [-half.x,0.,half.x]:
		for dz in [-half.y,0.,half.y]:
			var cell:int=runtime.nav.index(b.x+dx,b.z+dz)
			if cell<0 or runtime.nav.base[cell]==0 or DetailTerrainScript.detail_height(runtime.heights,b.x+dx,b.z+dz)<=.2:return false
	return true

func tick_ai_build(city: Dictionary,runtime: Dictionary) -> void:
	var now:=float(game.time)
	var planning_due:=not runtime.has("plotSurvey") and now>=float(city.get("aiNextBuildCheck",0))
	if now>=float(runtime.get("nextPlannerPurchase",0)) and (planning_due or AIStoneDefenses.Growth.needs_masonry(game,city)):
		runtime.nextPlannerPurchase=now+36.
		buy_planner_supplies(city)
	if runtime.has("plotSurvey"):
		# Each surveyed tile can redraw a street plan; space the steps out.
		if now>=float(runtime.get("nextSurveyStep",0.)) and claim_heavy_slot():
			runtime.nextSurveyStep=now+AI_SURVEY_STEP
			step_plot_survey(city,runtime)
		return
	if not planning_due:return
	city.aiNextBuildCheck=now+36
	PublicSpaces.improve(city,runtime,int(game.ages[int(city.team)]),now)
	if tick_civic_relocation(city,runtime):return
	var excluded: Array=[]
	for type in city.get("aiPlacementRetry",{}):
		if float(city.aiPlacementRetry[type])>float(game.time):excluded.append(type)
	var contexts:=ai_urban_contexts(city)
	var buildings:=DistrictContexts.all_buildings(city)
	# A choose() pass scores many alternatives against the same city and terrain.
	# Share tile facts lazily; retrying after placement gets fresh rule answers.
	var tile_facts:Dictionary={}
	var rule_answers:Dictionary={}
	var rule=func(type):
		if rule_answers.has(type):return rule_answers[type]
		var first_error: String=""
		for ctx in contexts:
			var tile:=Vector2i(int(ctx.c),int(ctx.r))
			if not tile_facts.has(tile):
				tile_facts[tile]=[city_cell_data(ctx),is_coast(tile.x,tile.y),city_has_river(ctx)]
			var facts:Array=tile_facts[tile]
			var error:=CityRules.urban_rule(game,ctx,facts[0],type,facts[1],facts[2],buildings)
			if error.is_empty():
				rule_answers[type]=""
				return ""
			if first_error.is_empty():first_error=error
		rule_answers[type]=first_error
		return first_error
	var plan_city: Dictionary=city.duplicate();plan_city.economy=city.economy.duplicate();plan_city.economy.buildings=buildings
	plan_city._starterLocalBuildings=city.economy.buildings
	if int(game.ages[city.team])>0:plan_city.buildSurveyClimate=building_climate(city)
	var built_types:Dictionary={}
	var offered_types:Dictionary={}
	var established:=0
	for building:Dictionary in buildings:
		if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
		built_types[building.type]=true
		established+=1
	for ctx in DistrictContexts.contexts(city):
		for lot:Dictionary in ctx.get("landOffers",[]):
			offered_types[lot.type]=true
	var planner:=AIBuild.new()
	for attempt in 6:
		rule_answers.clear()
		var decision: Variant=planner.choose(game,plan_city,rule,excluded)
		if plan_city.has("aiImportRequestsV128"):city.aiImportRequestsV128=plan_city.aiImportRequestsV128
		if decision==null:return
		var type: String=decision.type
		var starter_core:bool=decision.get("starter_core",false)
		var offer_only:bool=not starter_core and not decision.get("essential_supply",false) and LandMarket.should_offer(type,established,built_types.has(type))
		if type in ["dock","harbor"]:offer_only=false
		if type=="mason" and not built_types.has(type) and AIStoneDefenses.Growth.masonry_town(game,city):offer_only=false
		if type=="trading_post" and "market" in excluded and not built_types.has("market") and not built_types.has(type) and not offered_types.has(type):
			offer_only=false
		if offer_only and offered_types.has(type):
			excluded.append(type)
			continue
		var ordered:=contexts.duplicate()
		if starter_core:ordered=[city]
		elif type=="house":ordered.append_array(ai_urban_expansions(city,ordered))
		if type=="house":
			var outline:=Expansion.outline(city)
			var phase:=HistoricUrban.growth_phase(city,int(game.ages[int(city.team)]),outline,runtime.nav)
			var scores: Dictionary = {}
			for ctx in ordered:
				var base := 85.0 if ctx.get("expandV138",false) else ai_housing_context_rank(city,ctx)
				scores[Vector2i(ctx.c,ctx.r)] = HistoricUrban.context_score(city,ctx,phase,base)
			ordered.sort_custom(func(a,b):return scores[Vector2i(a.c,a.r)] < scores[Vector2i(b.c,b.r)])
		else:ordered.sort_custom(func(a,b):return pow(float(a.c-city.c),2)+pow(float(a.r-city.r),2)<pow(float(b.c-city.c),2)+pow(float(b.r-city.r),2))
		var zones: Array=[-1]
		if not starter_core and type=="house" and HistoricUrban.protected_housing_zone(city,Vector2.ZERO)>=0:
			var outline:=Expansion.outline(city)
			var phase:=HistoricUrban.growth_phase(city,int(game.ages[int(city.team)]),outline,runtime.nav)
			zones=[0] if int(game.ages[int(city.team)])>=1 and phase=="core" else [0,1,2] if city.get("outerRingV184") is Dictionary else [0,2]
		var inside_trade:bool=type in CityLayout.CRAFT and not CityLayout.context(city,int(game.ages[int(city.team)])).inner.is_empty()
		var sites:Array=[]
		for zone in zones:
			for candidate:Dictionary in ordered:
				var tile:=Vector2i(int(candidate.c),int(candidate.r))
				if zone==0 and not is_same(candidate,city):
					var plan:Dictionary=city.get("stoneDefensePlanV166",city.get("defensePlanV139",{}))
					var center:=Vector2(tile-Vector2i(int(city.c),int(city.r)))*Vector2(225.,195.)
					var overlaps_core:=false
					for vertex:Dictionary in HistoricUrban.Layout.outline(plan):
						if absf(float(vertex.x)-center.x)<=112.5 and absf(float(vertex.z)-center.y)<=97.5:
							overlaps_core=true
							break
					if not overlaps_core:continue
				if inside_trade and is_same(candidate,city):sites.append({"tile":tile,"zone":-1,"inside":true})
				sites.append({"tile":tile,"zone":zone,"expand":candidate.get("expandV138",false)})
		runtime.plotSurvey={"sites":sites,"index":0,"type":type,"offer":offer_only,"starter_core":starter_core}
		step_plot_survey(city,runtime)
		return

func buy_planner_supplies(city:Dictionary)->void:
	var stock: Dictionary=city.economy.realms[int(city.team)].resources
	var pop:=float(city.economy.realms[city.team].pop)
	var hours:=maxf(2.,float(city.get("pantryReserve",3)))
	if int(city.team)>0:hours=maxf(hours,Economy.reserve_hours(city,float(game.time)))
	var meals:=maxf(12.,pop*Economy.MEAL*hours)
	if CityNeeds.food_total(stock)<meals:
		LandMarket.buy_meals(city,DistrictContexts.all_buildings(city),meals,15.)
	var supplies:=48. if pop>=18. and int(game.ages[city.team])>=1 else 35.
	var founding:bool=int(city.team)>0 and int(game.ages[city.team])==0 and pop>=8 and not game.get("singleCityScenarioV176",false) and not city.has("lastSettler") and not game.cities.any(func(t):return t.team==city.team and t.id!=city.id)
	for good in ["wood","stone"]:
		var target:=supplies
		if founding:target=maxf(target,Settlement.RECRUIT_COST[good]+Economy.DATA.data.buildings.house.cost[good])
		if good=="wood" and int(city.team)>0 and int(game.ages[city.team])>=1:
			var prices:Dictionary=Economy.DATA.data.buildings
			target=maxf(target,float(prices.saw.cost.wood)+float(prices.house.cost.wood))
		if float(stock.get(good,0))<target:
			LandMarket.buy_for_planner(city,good,target-float(stock.get(good,0)))
	var active:Variant=game.research[int(city.team)].get("active")
	if active!=null and EraEconomy.DATA.data.era_techs.has(active):
		var deficit:=EraEconomy.age_deficit(game,int(city.team),active)
		for material:String in deficit:
			if material!="bread":LandMarket.buy_for_planner(city,material,float(deficit[material]))
	# The planner already requests missing construction goods from merchants.
	# Fill those orders locally first, while keeping everyday wages available.
	var requests:Dictionary=city.get("aiImportRequestsV128",{}).duplicate()
	if int(city.team)>0 and float(game.time)<float(city.get("bridgeSupplyUntil",0.)) and not city.get("besieged",false):
		for key:String in city.get("bridgeSupply",{}):
			requests[key]=maxf(requests.get(key,0),city.bridgeSupply[key])
	for key:String in city.get("transitionReserve",{}):
		requests[key]=maxf(requests.get(key,0),city.transitionReserve[key])
	if int(city.team)>0 and int(game.ages[city.team])==1 and pop>=12 and Economy.ready(city.economy,int(city.team),"barracks"):
		requests.bronze=maxf(8.,float(requests.get("bronze",0)))
	if int(city.team)>0 and AIStoneDefenses.Growth.needs_masonry(game,city):
		AIStoneDefenses.buy_crew_rations(city)
		for good in AIStoneDefenses.Growth.MASONRY_STOCK:
			requests[good]=maxf(requests.get(good,0),AIStoneDefenses.Growth.MASONRY_STOCK[good])
	Merchants.rail_orders(game,city,requests)
	for material:String in requests:
		var missing:=float(requests[material])-float(stock.get(material,0))
		var budget:=maxf(0.,float(stock.get("gold",0))-15.)/FamilyBudget.price({material:1.})
		if missing>0. and budget>0.:LandMarket.buy_for_planner(city,material,minf(8.,minf(budget,missing)))

func step_plot_survey(city:Dictionary,runtime:Dictionary)->void:
	var survey:Dictionary=runtime.plotSurvey
	var kind:String=survey.type
	var buildings:=DistrictContexts.all_buildings(city)
	var core_bounds:=Rect2()
	var core_layout:=CityLayout.context(city,int(game.ages[int(city.team)])) if kind in CityLayout.CENTRAL else {}
	if not core_layout.is_empty() and CityLayout.needs_inner(core_layout,kind):
		core_bounds=Rect2(core_layout.inner[0],Vector2.ZERO)
		for point:Vector2 in core_layout.inner:core_bounds=core_bounds.expand(point)
	# Expensive site searches are spread over simulation frames. Recheck the
	# current terrain, resources and buildings when each surveyed site comes up.
	while int(survey.index)<survey.sites.size():
		var site:Dictionary=survey.sites[int(survey.index)]
		survey.index+=1
		var cell:Vector2i=site.tile
		var existing:Variant=DistrictContexts.existing(city,cell)
		# A core service must stand inside the old town ring. A new tile that
		# cannot reach that ring would only build a throwaway navigation grid.
		if existing==null and core_bounds.has_area():
			var tile_rect:=Rect2(Vector2((cell.x-int(city.c))*TILE_SPAN.x,(cell.y-int(city.r))*TILE_SPAN.y)-TILE_SPAN*.5,TILE_SPAN)
			if not tile_rect.intersects(core_bounds):continue
		var candidate:Dictionary=existing if existing!=null else {"c":cell.x,"r":cell.y,"team":city.team,"economy":city.economy}
		if AIRural.defer_distant(city,candidate,kind,int(game.ages[city.team])):continue
		var error:=CityRules.urban_rule(game,candidate,city_cell_data(candidate),kind,is_coast(cell.x,cell.y),city_has_river(candidate),buildings)
		if not error.is_empty():continue
		if not is_same(candidate,city) and merchant_land_path(city,candidate,int(city.team))==null:continue
		var context:Variant=existing if existing!=null else district_context_at(city,cell,true)
		if context==null:continue
		var expansion:bool=site.get("expand",false)
		var was_expansion:bool=context.get("urbanExpansionV138",false)
		if expansion:context.urbanExpansionV138=true
		var local_runtime:Dictionary=runtime if is_same(context,city) else ensure_city_runtime(context)
		var cursor_key:="offerSurvey_%s_%d_%s"%[kind,int(site.zone),site.get("inside",false)]
		var tile_key:=[cell,cursor_key]
		if existing==null and bool(survey.offer):
			local_runtime[cursor_key]=runtime.get("surveyOffsets",{}).get(tile_key,0)
		if place_ai_building(context,local_runtime,kind,city,false,0,int(site.zone),site.get("inside",false),null,{},bool(survey.offer)):
			if survey.get("starter_core",false):
				for index in range(context.economy.buildings.size()-1,-1,-1):
					var placed:Dictionary=context.economy.buildings[index]
					if placed.type!=kind or placed.get("ready",false):continue
					placed.starterCoreJobV1=true
					break
			if kind=="house" and int(site.zone)==2:city.housingSpillAt=float(game.time)
			if expansion:territory_stamp=""
			# Keep unrelated failed surveys on cooldown. A newly placed home
			# does not open up space for a market square.
			city.get("aiPlacementRetry",{}).erase(kind)
			city.get("aiPlacementFailures",{}).erase(kind)
			runtime.erase("plotSurvey")
			return
		if expansion and not was_expansion:context.erase("urbanExpansionV138")
		if existing==null:
			if local_runtime.has(cursor_key):
				if not runtime.has("surveyOffsets"):runtime.surveyOffsets={}
				if runtime.surveyOffsets.size()>=256:runtime.surveyOffsets.erase(runtime.surveyOffsets.keys()[0])
				runtime.surveyOffsets[tile_key]=local_runtime[cursor_key]
			# A rejected survey must not register an empty district as an active settlement.
			city.districts.erase(DistrictContexts.key(cell))
			city_runtimes.erase("%d:%d:%d"%[int(city.id),cell.x,cell.y])
		return
	runtime.erase("plotSurvey")
	if make_civic_space(city,runtime,kind):return
	if kind=="market" and not city.has("civicMove") and float(game.time)>=float(city.get("nextMarketSurvey",0.)):
		city.nextMarketSurvey=float(game.time)+180.
		var layout:=CityLayout.context(city,int(game.ages[int(city.team)]))
		if CityLayout.needs_inner(layout,kind) and clear_market_parcel(city,runtime,layout):return
	if not city.has("aiPlacementRetry"):city.aiPlacementRetry={}
	# Each full survey of an unplaceable type costs a navigation build per
	# empty tile. Back off exponentially (36 s → 10 min) until one succeeds.
	if not city.has("aiPlacementFailures"):city.aiPlacementFailures={}
	var failures:=int(city.aiPlacementFailures.get(kind,0))+1
	city.aiPlacementFailures[kind]=failures
	var wait:=minf(AI_PLACEMENT_BACKOFF_MAX,36.*pow(2.,float(mini(failures,8)-1)))
	city.aiPlacementRetry[kind]=float(game.time)+maxf(240. if kind=="market" else 36.,wait)
	city.aiNextBuildCheck=float(game.time)+1.

const AI_PLACEMENT_BACKOFF_MAX:=600.
const AI_SURVEY_STEP:=1.0
const TILE_SPAN:=Vector2(225.,195.)


func starter_civic_layout(parent:Dictionary,runtime:Dictionary)->void:
	if int(parent.team)<=0 or int(game.ages[int(parent.team)])!=0 or parent.has("starterSquareV1"):return
	var hall:Dictionary={}
	for building:Dictionary in parent.economy.buildings:
		if building.type=="hall" and not building.get("virtual",false):hall=building;break
	if hall.is_empty():return
	var center:=Vector2(hall.x,hall.z)
	var seed_value:=hash([int(game.seed),Vector2i(parent.c,parent.r)])
	var direction:=Vector2.from_angle(ResidentialGrowth.Streets.bearing(center,[],seed_value))
	var water:Variant=null
	for b:Dictionary in parent.economy.buildings:
		if b.type not in ["well","fisher","dock"] or not b.get("ready",false) or b.get("virtual",false):continue
		var point:=Vector2(b.x,b.z)
		if point.distance_to(center)>8.0 and (water==null or center.distance_squared_to(point)<center.distance_squared_to(water)):water=point
	if water==null:
		var near_bank:Variant=runtime.get("river")
		if near_bank!=null and not near_bank.buckets.is_empty():
			var segment:Dictionary=near_bank.nearest(center.x,center.y)
			var candidate:Variant=segment.get("point")
			if candidate is Vector2 and center.distance_to(candidate)>8.0:water=candidate
	if water is Vector2:direction=center.direction_to(water)
	if not parent.has("foundingStreet"):
		parent.foundingStreet={"bearing":direction.angle(),"seed":seed_value,"age":0,"compactV1":true}
	else:
		direction=Vector2.from_angle(float(parent.foundingStreet.bearing))
	for across:float in [8.0,-8.0,12.0,-12.0]:
		var place:=center+direction*15.0+direction.orthogonal()*across
		if not [-5.0,0.0,5.0].all(func(dx):return [-4.0,0.0,4.0].all(func(dz):return build_ground(runtime,place.x+dx,place.y+dz))):continue
		var use:bool=parent.economy.buildings.any(func(b):
			if b.type=="hall" or b.get("virtual",false) or float(b.get("hp",0))<=0:return false
			return Rect2(place-Vector2(7.5,6.5),Vector2(15,13)).has_point(Vector2(b.x,b.z))
		)
		if use:continue
		parent.starterSquareV1={"x":place.x,"z":place.y,"width":11.0,"depth":9.0}
		return

var urban_title_cache:Dictionary={}
var ai_plan_queue:Array=[]
var research_clock:=0.0
var process_serial:=0
## Long periodic reviews (AI surveys, property and land reviews, realm plans) take
## turns from a budget that refills with game time, so a slow frame or a big
## step does not change how many run per game minute (same results at any FPS).
const HEAVY_JOBS_PER_SECOND:=24.0
const HEAVY_JOBS_BURST:=1.0
var heavy_job_budget:=HEAVY_JOBS_BURST
## Long jobs for the picture alone (streets of the next tile) take one frame each.
var visual_slot:=-1
func claim_visual_slot()->bool:
	var frame:=Engine.get_process_frames()
	if frame<=visual_slot+1:return false
	visual_slot=frame
	return true

func claim_heavy_slot()->bool:
	if Aside.inside():return true
	if heavy_job_budget<1.0:return false
	heavy_job_budget-=1.0
	return true
const RESEARCH_STEP:=0.25
func urban_titles(parent:Dictionary,city:Dictionary,runtime:Dictionary,layout:Dictionary)->Array:
	var offset:=Vector2(city.c-parent.c,city.r-parent.r)*Vector2(225.,195.)
	var cached:Dictionary=runtime.get("urbanTitleSurvey",{})
	var stamp:=hash([layout.age,layout.center,layout.packedOutlines,layout.slots,layout.market,parent.get("marketReserve"),parent.get("foundingStreet"),game.get("terrainRevision",0),game.get("crossingRevision",0)])
	if cached.get("stamp")==stamp:return cached.titles
	# Surveys of new district tiles get a fresh runtime each time; keep the
	# frontage plan for this parent and offset so a retry does not redraw every street.
	var shared_key:=hash([stamp,int(parent.get("id",-1)),int(parent.c),int(parent.r),int(city.c),int(city.r)])
	if urban_title_cache.has(shared_key):
		runtime.urbanTitleSurvey=urban_title_cache[shared_key]
		return runtime.urbanTitleSurvey.titles
	var terrain_cache:Dictionary={}
	layout=layout.duplicate()
	layout.parcelBlocks=true
	# Lanes of one town are the same for every tile surveyed around it.
	layout.laneCache=ResidentialGrowth.Streets.shared_lane_cache(hash([int(parent.get("id",-1)),int(parent.c),int(parent.r),game.get("terrainRevision",0),game.get("crossingRevision",0),territory_stamp]))
	layout.streetGround=func(point:Vector2):return ai_defense_terrain(parent,point.x,point.y,terrain_cache)
	var seed_value:=hash([int(game.seed),Vector2i(parent.c,parent.r)])
	var founding:Dictionary=parent.get("foundingStreet",{})
	layout.streetBearing=founding.get("bearing",ResidentialGrowth.Streets.bearing(layout.center,layout.gates,seed_value))
	layout.streetSeed=founding.get("seed",seed_value)
	layout.streetEra=founding.get("age",layout.age)
	layout.compactStreets=founding.get("compactV1",founding.is_empty())
	var reserve:Variant=parent.get("marketReserve") if layout.market==null else null
	var titles:=[]
	for outline:PackedVector2Array in layout.packedOutlines:
		var quarter:=layout if outline==layout.inner else layout.merged({"streetEra":layout.age},true)
		for lot:Dictionary in ResidentialGrowth.Streets.frontages(quarter,reserve,outline,offset):
			lot.streetAddress.lane=("core/" if outline==layout.inner else "borough/")+str(lot.streetAddress.lane)
			titles.append(lot)
	var tile_bounds:=ResidentialGrowth.Streets.TILE
	tile_bounds.position+=offset
	var border:=HouseSites.FreeLot.rect_points(tile_bounds)
	for lot:Dictionary in ResidentialGrowth.Streets.frontages(layout,reserve,border,offset):
		if CityLayout.inside_any(layout,Vector2(lot.x,lot.z)+offset):continue
		lot.streetAddress.lane="hamlet/"+str(lot.streetAddress.lane)
		titles.append(lot)
	var index:Dictionary={}
	for lot:Dictionary in titles:
		for cell in preload("res://scripts/urban_blocks.gd").cells(HouseSites.FreeLot.bounds(LandMarket.polygon(lot))):
			if not index.has(cell):index[cell]=[]
			index[cell].append(lot)
	# Do not spend the core survey budget on titles outside the curtain.
	var core_titles:=titles.filter(func(lot):return str(lot.streetAddress.lane).begins_with("core/"))
	runtime.urbanTitleSurvey={"stamp":stamp,"titles":titles,"index":index,"core":core_titles}
	if urban_title_cache.size()>=128:urban_title_cache.erase(urban_title_cache.keys()[0])
	urban_title_cache[shared_key]=runtime.urbanTitleSurvey
	return titles

func place_ai_building(city: Dictionary,runtime: Dictionary,type: String,parent: Dictionary={},preview_only:=false,max_candidates:=0,housing_zone:=-1,keep_inside:=false,fixed_plot:Variant=null,replacing:Dictionary={},offer_only:=false,anchor:Dictionary={}) -> bool:
	if parent.is_empty():parent=city
	var build_economy:=DistrictContexts.build_economy(parent,city)
	var heights: Array=runtime.heights;var nav: LocalNavigation=runtime.nav;var team:=int(city.team);var positions: Array=[]
	var age:=int(game.ages[team])
	var early_frontage:bool=age==0 and team>0 and is_same(city,parent) and type=="house" and fixed_plot==null and replacing.is_empty()
	if early_frontage and not preview_only:starter_civic_layout(parent,runtime)
	var regional_enabled:=age>0 and replacing.is_empty()
	var regional_zone:=building_climate(city) if regional_enabled else "temperate"
	var regional_quotes:Dictionary={}
	var metric_plan:=Proportions.fresh(type,age) if type!="house" else {}
	var ai_frontages:Dictionary={}
	var shops:=["inn","tailor","merchant_house","taberna","weaver","trading_post","jeweler"]
	var civic_frontage:=type in CityLayout.CENTRAL or type in ["barracks","archery","bakery","cartwright","stable"]
	var resources:Dictionary=build_economy.realms[team].resources
	var layout:=CityLayout.context(parent,age)
	var urban:bool=age>=1 and team>0 and layout.inner.size()>=3 and Expansion.regulated(type) and not Expansion.rural(parent,city)
	var offset_world:=Vector2(city.c-parent.c,city.r-parent.r)*Vector2(225,195)
	var core_only:bool=urban and Expansion.occupancy(parent,layout.outlines[0],runtime.nav if is_same(city,parent) else null)<Expansion.TARGET
	if core_only:
		if housing_zone>0:return false
		keep_inside=true
	var approach:=Expansion.corridor(parent) if urban and not core_only and housing_zone!=0 else {}
	var infill:bool=not layout.inner.is_empty() and (housing_zone==0 or (keep_inside and type!="market"))
	var civic:=keep_inside or CityLayout.needs_inner(layout,type)
	# Try the centre first. If its streets are full and the food store
	# cannot last through the night, also consider an outer street title
	# on retry. The ordinary parcel, gate and delivery checks still apply.
	if type=="cellar" and not keep_inside and parent.get("aiPlacementRetry",{}).has(type):
		if AIBuild.needs_cellar(parent,DistrictContexts.all_buildings(parent)):civic=false
	var inside:bool=infill or civic
	var surveyed:bool=inside or parent.get("marketReserve") is Dictionary
	var parcel_check:=Callable()
	if infill:
		var offset:=Vector2((city.c-parent.c)*225.,(city.r-parent.r)*195.)
		parcel_check=func(parcel:PackedVector2Array):
			for i in parcel.size():parcel[i]+=offset
			return CityLayout.contains_parcel(layout.inner,parcel)
	var has_solids:=type not in FortProfile.TYPES and type not in ["field","bridge","dock"]
	var measurement_sources:Variant=[] if has_solids and not preview_only else null
	var neighbors:=DistrictContexts.physical_buildings(parent,city,measurement_sources)
	var solids:Dictionary={}
	if has_solids:
		solids=UrbanParcels.spatial_index(neighbors,age,measurement_sources)
	var coast_type: bool=type in ["fisher","harbor","dock"]
	var sea_bounds := Rect2()
	var shore_river: RefCounted
	var title_by_point:Dictionary={}
	var existing_streets:=TownStreets.worn_index(nav,float(game.time),13. if infill else 4.) if (infill or type in TownStreets.TRAIL_PROTECTED) and fixed_plot==null else {}
	if coast_type:
		sea_bounds = ShorePlacement.sea_search_bounds(detail_visual_for(int(city.c),int(city.r)))
		shore_river = river_navigation_for(int(city.c),int(city.r),heights)
		if not sea_bounds.has_area() and (type == "harbor" or shore_river.buckets.is_empty()):
			return false
	if fixed_plot is Vector2:positions=[fixed_plot]
	elif early_frontage or (age>0 and (type=="house" or type in shops or type=="well" or civic_frontage)):
		var surveyed_titles:=urban_titles(parent,city,runtime,layout)
		var search_gaps:=infill and type=="house" and age>=1
		if search_gaps:surveyed_titles=runtime.urbanTitleSurvey.core
		if type=="house" and city.has("districtOf") and maxi(absi(int(city.c-parent.c)),absi(int(city.r-parent.r)))>1 and not offer_only:
			surveyed_titles=AIRural.village_frontages(surveyed_titles,city)
		var key:="urbanCursor_%s_%d"%[type,housing_zone]
		var frontage_plan:=civic_frontage or type in shops
		var local_box:=UrbanParcels.local_bounds({"type":type},age) if frontage_plan and metric_plan.is_empty() else Rect2()
		var count:=mini(10 if search_gaps else 14,surveyed_titles.size())
		for i in count:
			var lot:Dictionary=surveyed_titles[(int(runtime.get(key,0))+i)%surveyed_titles.size()]
			var at:=Vector2(lot.x,lot.z)
			if frontage_plan:
				if not metric_plan.is_empty():
					var draft:=Proportions.for_title(type,age,lot)
					local_box=Proportions.yard_bounds(draft)
				var inward:Vector2=Vector2.UP.rotated(-float(lot.angle))
				var street:=Vector2(lot.streetAddress.x,lot.streetAddress.z)
				var center:=street+inward*(float(lot.streetAddress.width)*.5+local_box.end.y+.35)
				var shifted:=lot.duplicate()
				shifted.outline=[]
				for vertex in LandMarket.polygon(lot):
					var local:Vector2=(vertex-center).rotated(float(lot.angle))
					shifted.outline.append(HouseSites.Geometry.dict_point(local))
				shifted.x=center.x
				shifted.z=center.y
				lot=shifted
				at=center
			title_by_point[at]=lot
			positions.append(at)
		if count>0:runtime[key]=(int(runtime.get(key,0))+count)%surveyed_titles.size()
		if search_gaps:
			# Fill awkward spaces behind frontage rows. Reuse the ranked survey,
			# but validate each parcel, worn path and door against live buildings.
			var survey:Dictionary=runtime.urbanTitleSurvey
			if not survey.has("gaps"):
				var opts:={"age":age,"layout":layout,"keepInside":true,"infill":true}
				survey.gaps=HistoricUrban.plots(city,parent,type,int(game.seed)+int(parent.id)*31,false,existing_streets,opts)
			var gaps:Array=survey.gaps
			var residual:Array=parent.get("coreSurvey",{}).get("gaps",[])
			if not residual.is_empty() and is_same(city,parent):
				var start:=int(runtime.get("residualCursor",0))
				for j in mini(2,residual.size()):
					var sample:Dictionary=residual[(start+j)%residual.size()]
					positions.append(Vector2(sample.x,sample.z))
				runtime.residualCursor=(start+2)%residual.size()
			var cursor:=int(runtime.get("coreGapCursor",0))
			for j in mini(32,gaps.size()):
				var gap:Vector2=gaps[cursor%gaps.size()]
				cursor+=1
				if title_by_point.has(gap) or neighbors.any(func(b):return Vector2(b.x,b.z).distance_squared_to(gap)<36.):continue
				positions.append(gap)
				if positions.size()>=14:break
			runtime.coreGapCursor=cursor
		if (type in ["barracks","archery"] or (frontage_plan and not metric_plan.is_empty())) and is_same(city,parent):
			# Service halls and parade grounds can span several narrow residential
			# frontage. Survey free civic land with the usual access checks.
			var grounds:=HistoricUrban.plots(city,parent,type,int(game.seed)+int(parent.id)*31,false,existing_streets,{"age":age,"layout":layout})
			for point:Vector2 in grounds.slice(0,48):
				if not title_by_point.has(point):positions.append(point)
		if early_frontage:
			# A difficult shore or a tight valley must not block a needed home.
			var small_fallback:=HistoricUrban.plots(city,parent,type,int(game.seed)+int(parent.id)*31,true,existing_streets,{"age":0,"layout":layout})
			for point:Vector2 in small_fallback:
				if not title_by_point.has(point):positions.append(point)
	elif coast_type:
		if not anchor.is_empty():
			positions=HarborGrowth.candidates(anchor,age)
			if not anchor.get("riverBankV276",false) and sea_bounds.has_area():
				HarborGrowth.add_contour(positions,anchor,ShorePlacement.waterfront_sites(detail_visual_for(int(city.c),int(city.r)),false))
		elif type in ["dock","harbor"] and sea_bounds.has_area():
			positions=ShorePlacement.waterfront_sites(detail_visual_for(int(city.c),int(city.r)),type=="harbor")
		# A shallow tidal flat can have no exact crossing inside the buildable
		# rectangle. Keep the existing survey as a fallback for these and rivers.
		for x in range(-108,109,6) if anchor.is_empty() else []:
			for z in range(-96,97,6):
				var point:=Vector2(x,z)
				if type=="fisher" or sea_bounds.has_point(point) or (type=="dock" and not shore_river.buckets.is_empty()):positions.append(point)
	elif Minerals.TYPES.has(type):
		var site: Variant=Minerals.mineral_site(city.world,type)
		if site==null:return false
		positions.append(Vector2(float(site.x),float(site.z)))
	else:
		var near_cliff:=false
		if type=="house":
			for dr in range(-2,3):
				for dc in range(-2,3):
					var c:=int(parent.c)+dc;var r:=int(parent.r)+dr
					if c>=0 and r>=0 and c<Grid.COLS and r<Grid.ROWS and grid[r*Grid.COLS+c].get("mountain",false):near_cliff=true;break
				if near_cliff:break
		var terrain_cache:Dictionary={}
		var feature=func(x,z):return ai_defense_terrain(parent,x,z,terrain_cache).kind
		var mountain_at=func(x,z):
			var c:=int(parent.c)+floori((x+112.5)/225.)
			var r:=int(parent.r)+floori((z+97.5)/195.)
			return "mountain" if c>=0 and r>=0 and c<Grid.COLS and r<Grid.ROWS and grid[r*Grid.COLS+c].get("mountain",false) else ""
		var options={"age":int(game.ages[team]),"nearCliff":near_cliff,"mountainAt":mountain_at,"feature":feature,"layout":layout,"keepInside":keep_inside,"infill":infill}
		positions=HistoricUrban.plots(city,parent,type,int(game.seed)+int(parent.id)*31,int(game.ages[team])==0,existing_streets,options)
	if not approach.is_empty() and fixed_plot==null:
		var lane_key:="gateSurvey_%s_%d"%[type,housing_zone]
		var attempt:=int(runtime.get(lane_key,0))
		for p in Expansion.gate_plots(approach,attempt):
			positions.append(p-offset_world)
		runtime[lane_key]=(attempt+1)%64
		var ranked:Dictionary={}
		for p:Vector2 in positions:
			var world_p:=p+offset_world
			ranked[p]=-1. if CityLayout.inside_any(layout,world_p) else Expansion.rank(approach,world_p)
		positions.sort_custom(func(a,b):return ranked[a]<ranked[b])
	if offer_only and positions.size()>16:
		var survey_key:="offerSurvey_%s_%d_%s"%[type,housing_zone,keep_inside]
		var start:=int(runtime.get(survey_key,0))%positions.size()
		var end:=mini(start+16,positions.size())
		runtime[survey_key]=end%positions.size()
		positions=positions.slice(start,end)
	var passable=func(x,z,_team):return DetailTerrainScript.detail_height(heights,x,z)>0.2
	var fixed_obstacles: Array[Dictionary] = []
	var target_mineral: String = Minerals.TYPES.get(type, "")
	for resource in city.world.resources:
		if resource.kind in ["tree","berry","game","fish"] or resource.get("removed",false):continue
		var deposit: bool = resource.get("depositSite",false)
		if deposit and target_mineral==resource.kind:continue
		fixed_obstacles.append(resource)
	var clear=func(x,z,_kind,_team):
		for obstacle in fixed_obstacles:
			var radius := 10.0 if obstacle.get("depositSite",false) else 4.5
			if absf(obstacle.x-x)<radius and absf(obstacle.z-z)<radius:return false
		return true
	var depot: Variant=nav.nearest(LocalNav.door(city.economy.buildings[0]),9)
	if depot==null:return false
	var checked:=0
	var reserve:Variant=parent.get("marketReserve")
	var starter_square:Dictionary=parent.get("starterSquareV1",{})
	if fixed_plot==null and reserve is Dictionary and is_same(city,parent) and type=="market":positions.push_front(Vector2(reserve.x,reserve.z))
	for target in positions:
		if age==0 and is_same(city,parent) and not starter_square.is_empty() and type not in ["market","story_circle"] and absf(target.x-float(starter_square.x))<8.5 and absf(target.y-float(starter_square.z))<7.5:continue
		if reserve is Dictionary and is_same(city,parent) and type!="market" and absf(target.x-reserve.x)<18. and absf(target.y-reserve.z)<17.:continue
		if housing_zone>=0 and HistoricUrban.protected_housing_zone(parent,target+Vector2((int(city.c)-int(parent.c))*225.0,(int(city.r)-int(parent.r))*195.0))!=housing_zone:continue
		if urban and housing_zone==2 and Geometry2D.is_point_in_polygon(target+offset_world,layout.inner):continue
		if not approach.is_empty() and not CityLayout.inside_any(layout,target+offset_world) and not Expansion.in_suburb(approach,target+offset_world):continue
		if OuterRingSurvey.blocks_future_wall(parent,target,type,Vector2((int(city.c)-int(parent.c))*225.0,(int(city.r)-int(parent.r))*195.0)):continue
		checked+=1
		if max_candidates>0 and checked>max_candidates:break
		if not coast_type and (absf(target.x)>104 or absf(target.y)>89):continue
		var reserved_market:bool=type=="market" and reserve is Dictionary and is_same(city,parent) and target.is_equal_approx(Vector2(reserve.x,reserve.z))
		if not reserved_market and not existing_streets.is_empty() and TownStreets.crosses_worn(existing_streets,target,type):continue
		var coast_data: Dictionary={}
		var placement_passable: Callable=passable
		if coast_type:
			var sea_possible := sea_bounds.has_point(target)
			if not sea_possible:
				if type == "harbor" or shore_river.buckets.is_empty():continue
				var bank: Dictionary = shore_river.nearest(target.x,target.y)
				if (float(bank.distance)-float(bank.width))*4.2 > 32.0:continue
			coast_data=shore_placement(city,type,target,heights,0.0,sea_possible)
			if coast_data.has("error"):continue
			if not anchor.is_empty() and not HarborGrowth.fits(HarborGrowth.docks(city),anchor,coast_data,age):continue
			target=Vector2(coast_data.p.x,coast_data.p.z)
			if absf(target.x)>112.5 or absf(target.y)>97.5:continue
			if coast_data.has("shoreAngle"):placement_passable=func(_x,_z,_team):return true
		var global_building={"type":type,"x":target.x+(int(city.c)-int(parent.c))*225.0,"z":target.y+(int(city.r)-int(parent.r))*195.0}
		if inside and not CityLayout.fits_inner(layout,global_building):continue
		if inside and not civic_parcel_dry(runtime,{"type":type,"x":target.x,"z":target.y}):continue
		if not CityLayout.placement_error(layout,global_building).is_empty():continue
		var house_choice: Dictionary={}
		var site_cost: Dictionary={}
		if type=="house":
			var stock: Dictionary=build_economy.realms[team].resources
			var id := DetailView.designer_id("house",age)
			var material := HouseSites.recipe(stock)
			var clear_house=func(shape:int,yaw:float,selected_plan:Dictionary={}):
				var proposal:Dictionary={"type":"house","x":target.x,"z":target.y,"buildingRotationV228":yaw,"houseDesignV354":selected_plan if not selected_plan.is_empty() else HouseSites.design(id,shape,material),"houseUpgradeLevelV218":replacing.get("houseUpgradeLevelV218",0)}
				return UrbanParcels.available_in_zones(proposal,age,solids)
			if title_by_point.has(target):
				var lot:Dictionary=title_by_point[target]
				var title:=LandMarket.polygon(lot)
				if LandMarket.intersects_offers(city,title) or PublicSpaces.conflicts(city,title):continue
				var yard_context:=HouseSites.FreeLot.setting(city,target,lot)
				if regional_enabled and regional_zone!="temperate" and ai_frontages.is_empty():
					# Only starter houses use this surveyed AI branch. One quote
					# suffices for all titles searched during a placement attempt.
					var bill:Dictionary=HouseSites.roman_cost(0,stock) if age==2 else AIHousing.bronze_cost(0) if age==1 else Economy.DATA.data.buildings.house.cost
					var draft:=HouseSites.design(id,0,material)
					ai_frontages[0]=RegionalArchitecture.quote("house",age,draft,bill,stock,regional_zone).design.wallStyle
				var party:=ResidentialGrowth.lean_side(lot,neighbors,float(lot.get("partyHand",0.)))
				house_choice=HouseSites.fit_automatic(id,target,[float(lot.angle)],nav,neighbors,heights,stock,[0],runtime.visual,4.,false,parcel_check,Callable(),title,true,false,true,party,str(lot.get("urbanZone","")),bool(lot.get("denseRow",false)),yard_context,ai_frontages)
				if party!=0. and house_choice.has("error"):
					house_choice=HouseSites.fit_automatic(id,target,[float(lot.angle)],nav,neighbors,heights,stock,[0],runtime.visual,4.,false,parcel_check,Callable(),title,true,false,true,0.,str(lot.get("urbanZone","")),bool(lot.get("denseRow",false)),yard_context,ai_frontages)
			else:
				house_choice=AIHousing.choose_site(target,int(game.seed),nav,city.economy.buildings,heights,stock,existing_streets,parcel_check,clear_house,id,"town" if inside else HouseSites.FreeLot.setting(city,target))
			if house_choice.has("error"):continue
			if title_by_point.has(target):
				var surveyed_lot:Dictionary=title_by_point[target]
				var placed_at:Vector2=house_choice.get("point",target)
				if not placed_at.is_equal_approx(target):
					title_by_point.erase(target)
					title_by_point[placed_at]=surveyed_lot
					target=placed_at
			if age==2:site_cost=HouseSites.roman_cost(int(house_choice.shape),stock)
			elif age==1:site_cost=AIHousing.bronze_cost(int(house_choice.shape))
			if not house_choice.has("design"):house_choice.design=HouseSites.design(id,int(house_choice.shape),material)
			if not regional_enabled and age>0:
				HouseSites.Sections.fit_cover(house_choice.design,DetailView.Period.age_of(id),building_climate(city))
			var area_ratio:=float(house_choice.design.get("denseRowAreaRatio",1.))
			if area_ratio>1.01:
				if site_cost.is_empty():site_cost=Economy.DATA.data.buildings[type].cost.duplicate()
				for good:String in site_cost:site_cost[good]=ceilf(float(site_cost[good])*area_ratio)
		var automatic_plan:Dictionary=metric_plan
		if not metric_plan.is_empty() and title_by_point.has(target):
			automatic_plan=Proportions.for_title(type,age,title_by_point[target])
		if regional_enabled:
			var shape_key:Variant=target if title_by_point.has(target) or house_choice.has("gate") else int(house_choice.get("shape",-1))
			if not regional_quotes.has(shape_key):
				var source:Dictionary=house_choice.get("design",automatic_plan if not automatic_plan.is_empty() else DetailView.Period.get_plan(DetailView.designer_id(type,age)))
				if type in shops and title_by_point.has(target) and not source.has("proportionsV1"):
					var fitted:=preload("res://scripts/plot_house.gd").shop(source,title_by_point[target])
					if not fitted.is_empty():source=fitted
				var base:Dictionary=site_cost if not site_cost.is_empty() else Economy.DATA.data.buildings[type].cost
				var offer:=RegionalArchitecture.quote(type,age,source,base,resources,regional_zone)
				# A temperate offer can change only the roof, with no material substitution.
				regional_quotes[shape_key]=offer if not is_same(offer.design,source) or source.get("plotRoof",false) else {}
			var regional:Dictionary=regional_quotes[shape_key]
			if not regional.is_empty():
				automatic_plan=regional.design
				site_cost=regional.cost
		var check:=Economy.build_rule(build_economy,team,type,target,placement_passable,clear,true,site_cost)
		if check.has("error"):continue
		var proposed={"type":type,"x":target.x,"z":target.y}
		if not automatic_plan.is_empty():proposed.houseDesignV354=automatic_plan
		if not replacing.is_empty() and int(replacing.get("houseUpgradeLevelV218",0))>0:
			proposed.houseUpgradeLevelV218=replacing.houseUpgradeLevelV218
		if not house_choice.is_empty():
			proposed.buildingRotationV228=house_choice.yaw
			proposed.houseDesignV354=house_choice.design
			if house_choice.has("gate"):proposed.accessEntry={"x":house_choice.gate.x,"z":house_choice.gate.y}
		elif title_by_point.has(target):
			if not automatic_plan.is_empty():proposed.houseDesignV354=automatic_plan
			proposed.buildingRotationV228=title_by_point[target].angle
		elif inside:
			var door_ok:=false
			var bearing:Vector2=target.direction_to(layout.center-Vector2((city.c-parent.c)*225.,(city.r-parent.r)*195.))
			var face:=roundf(atan2(bearing.x,bearing.y)/(PI/2.))*(PI/2.)
			var angles:Array=[face,face+PI*.5,face-PI*.5,face+PI]
			if infill:
				var street_angle:float=AIHousing.frontage_yaws(target,city.economy.buildings,existing_streets)[0]
				var aligned:=snappedf(street_angle,PI*.5)
				angles=[aligned,aligned+PI*.5,aligned-PI*.5,aligned+PI]
			for angle:float in angles:
				proposed.buildingRotationV228=angle
				if not solids.is_empty() and not UrbanParcels.available_in_zones(proposed,age,solids):continue
				var entrance:Variant=nav.nearest(LocalNav.door(proposed),3)
				if entrance!=null and nav.reachable(depot,entrance) and civic_parcel_dry(runtime,proposed) and civic_door_reachable(runtime,city,proposed):door_ok=true;break
			if not door_ok:continue
		elif type in ["house","barracks","archery"] or type in shops:proposed.buildingRotationV228=AIHousing.frontage_yaws(target,city.economy.buildings,existing_streets)[0]
		if core_only:
			var plot:=LandMarket.polygon(title_by_point[target]) if title_by_point.has(target) else Expansion.parcel(proposed)
			if not CityLayout.contains_parcel(layout.inner,Transform2D(0.,offset_world)*plot):continue
		if coast_data.has("shoreAngle"):proposed.shoreAngle=coast_data.shoreAngle
		if coast_data.get("inlandCoast",false):proposed.inlandCoast=true
		if house_choice.is_empty() and HouseSites.overlaps_private(proposed,neighbors):continue
		if not coast_type and proposed.get("houseDesignV354",{}).has("proportionsV1") and not site_ground_error(proposed,runtime).is_empty():continue
		if title_by_point.has(target) and type!="house":
			var required:=UrbanParcels.outline(proposed,age)
			if automatic_plan.has("proportionsV1"):
				required.append_array(LandMarket.footprint(proposed,age))
				required=Geometry2D.convex_hull(required)
				if required.size()>1 and required[0]==required[-1]:required.resize(required.size()-1)
			var free_title:=func(poly:PackedVector2Array)->bool:
				if LandMarket.intersects_offers(city,poly) or PublicSpaces.conflicts(city,poly):return false
				var box:=HouseSites.FreeLot.bounds(poly)
				for b:Dictionary in neighbors:
					if float(b.get("hp",0))<=0 or b.get("virtual",false):continue
					if not box.grow(40.).has_point(Vector2(b.x,b.z)) and b.type!="field":continue
					if not Geometry2D.intersect_polygons(poly,LandMarket.footprint(b,age)).is_empty():return false
				return true
			var combined:=preload("res://scripts/urban_blocks.gd").assemble(title_by_point[target],required,runtime.urbanTitleSurvey.index,free_title)
			if combined.is_empty():continue
			if core_only and not CityLayout.contains_parcel(layout.inner,Transform2D(0.,offset_world)*LandMarket.polygon(combined)):continue
			title_by_point[target]=combined
			if not civic_door_reachable(runtime,city,proposed):continue
		if not solids.is_empty() and not UrbanParcels.available_in_zones(proposed,age,solids):continue
		var physical:=proposed.duplicate();physical.x=float(proposed.x)+(int(city.c)-int(parent.c))*225.;physical.z=float(proposed.z)+(int(city.r)-int(parent.r))*195.
		if inside and (not CityLayout.fits_inner(layout,physical) or not CityLayout.contains_parcel(layout.inner,UrbanParcels.outline(physical,age,.5))):continue
		if infill and not house_choice.is_empty() and not civic_door_reachable(runtime,city,proposed):continue
		if surveyed:
			var h:=CityLayout.half_size(proposed)
			if type!="market" and reserve is Dictionary and absf(physical.x-reserve.x)<12.5+maxf(5.,h.x) and absf(physical.z-reserve.z)<11.7+maxf(5.,h.y):continue
			var bounds:Variant=LocalNav.clearance(proposed)
			var overlaps:=false
			for other:Dictionary in neighbors:
				if other.type in FortProfile.TYPES or float(other.get("hp",0))<=0 or UrbanParcels.solid(other):continue
				if BuildingOperations.overlaps(proposed,bounds,other,LocalNav.clearance(other)):overlaps=true;break
			if overlaps:continue
		if not CityLayout.placement_error(layout,physical).is_empty():continue
		if coast_data.has("landEntry"):proposed.landEntry=coast_data.landEntry
		if not nav.preserves_access(proposed,city.economy.buildings,city.world.get("workers",{}),city.economy.get("cargo",[])):continue
		var entry: Variant=nav.nearest(LocalNav.door(proposed),9)
		if entry==null or not nav.reachable(depot,entry):continue
		if city.has("districtOf") and not DistrictBuilders.can_supply_site(parent,city,nav,entry,ensure_city_runtime,district_land_path.bind(parent),func(tile):return district_context_at(parent,tile,true)):continue
		if type=="farm" and ai_field_site(city,runtime,proposed,parent)==null:continue
		if type in ["lumber","hunter"]:
			var kind: String="tree" if type=="lumber" else "game";var accessible:=false
			for resource in city.world.resources:
				if resource.kind!=kind or resource.get("removed",false) or float(resource.get("amount",0))<=0:continue
				if Vector2(resource.x,resource.z).distance_to(target)>=55:continue
				var goal: Variant=nav.nearest({"x":float(resource.x)+1.8,"z":resource.z},4)
				if goal!=null and nav.reachable(entry,goal):accessible=true;break
			if not accessible:continue
		# A town's market reserve must not require the seaward half of a
		# district jetty to stand on dry land. Its dry entrance, reachability,
		# collision and supply route have already been checked above.
		var verified_jetty:bool=type=="dock" and coast_data.has("landEntry")
		if reserve is Dictionary and not civic and not verified_jetty and (not civic_parcel_dry(runtime,proposed) or not civic_door_reachable(runtime,city,proposed)):continue
		var proposed_boundary:=LandMarket.footprint(proposed,age)
		if LandMarket.intersects_offers(city,proposed_boundary) or PublicSpaces.conflicts(city,proposed_boundary):continue
		if title_by_point.has(target):
			var title:=LandMarket.polygon(title_by_point[target])
			if not Geometry2D.clip_polygons(LandMarket.footprint(proposed,age),title).is_empty():continue
			if LandMarket.intersects_offers(city,title) or not nav.preserves_tower_paths(title,neighbors):continue
			if neighbors.any(func(b):return float(b.get("hp",0))>0 and not b.get("virtual",false) and not Geometry2D.intersect_polygons(title,LandMarket.footprint(b,age)).is_empty()):continue
		if preview_only:return true
		if offer_only:
			var signature:=posmod(hash([target,int(parent.id)]),8)
			var courtyard:=type=="house" and age>0 and signature==0
			var lot_size:=Vector2(38,32) if courtyard else Vector2(20,21)
			if type=="house":
				var context:=HouseSites.FreeLot.setting(city,target)
				if context!="village":
					lot_size=Vector2(12.,11.) if age==0 or context=="first" else Vector2(16.,13.)
				elif not courtyard:
					lot_size=Vector2(16.+signature%4,17.+signature)
			else:
				var bounds:=UrbanParcels.local_bounds(proposed,age)
				# Reserve working space on each side of the actual, often asymmetric shell.
				var extent:=bounds.position.abs().max(bounds.end.abs())*2.
				var margin:=Vector2(6,7) if type in CityLayout.CRAFT+HistoricUrban.CIVIC else Vector2(8,9)
				lot_size=(extent+margin).ceil().max(Vector2(15,16))
			var lot := {"plannedByCity":true,"type":type,"width":lot_size.x,"depth":lot_size.y,"clipped":signature==1 and not courtyard,"x":target.x,"z":target.y,"angle":float(proposed.get("buildingRotationV228",0.)),"interest":0.}
			if title_by_point.has(target):lot=title_by_point[target].merged({"type":type,"streetHome":type=="house"},true).duplicate(true)
			var boundary := LandMarket.polygon(lot)
			if core_only and not CityLayout.contains_parcel(layout.inner,Transform2D(0.,offset_world)*boundary):continue
			if LandMarket.intersects_offers(city,boundary) or PublicSpaces.conflicts(city,boundary):continue
			var usable := true
			for point in boundary:
				if not build_ground(runtime,point.x,point.y):usable=false;break
			if not usable:continue
			for building: Dictionary in neighbors:
				if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
				if not Geometry2D.intersect_polygons(boundary,LandMarket.footprint(building,age)).is_empty():usable=false;break
			if not usable:continue
			if not city.has("landOffers"):city.landOffers=[]
			city.landOffers.append(lot)
			city.landRevision=int(city.get("landRevision",0))+1
			return true
		var result:=Economy.place_building(build_economy,team,type,target,placement_passable,clear,true,site_cost)
		if result.has("error"):continue
		if LandMarket.eligible(type):
			result.building.tenure="rented"
			result.building.ownerAuto=false
		if title_by_point.has(target):
			var built_lot:Dictionary=title_by_point[target]
			result.building.streetAddress=built_lot.streetAddress.duplicate()
			result.building.streetHome=type=="house"
			result.building.retainedLot=[]
			for vertex:Vector2 in LandMarket.polygon(built_lot):
				result.building.retainedLot.append(HouseSites.Geometry.dict_point((vertex-target).rotated(float(built_lot.angle))))
		if proposed.has("houseUpgradeLevelV218"):result.building.houseUpgradeLevelV218=proposed.houseUpgradeLevelV218
		if not house_choice.is_empty():
			result.building.houseDesignV354=house_choice.design if automatic_plan.is_empty() else automatic_plan
			result.building.housePlanMode=0
			result.building.aiAutoHouse=true
			if proposed.has("accessEntry"):result.building.accessEntry=proposed.accessEntry
		elif not automatic_plan.is_empty():
			result.building.houseDesignV354=automatic_plan
		if proposed.has("buildingRotationV228"):
			result.building.buildingRotationV228=proposed.buildingRotationV228
			result.building.freeRotationV243=true
		city.economy.buildings.append(result.building)
		if coast_type:
				if type=="harbor":result.building.shipyardOnly=true
				for key in ["shoreAngle","landEntry","baseY","riverBankV276","inlandCoast","seaFooting","pierY"]:
					if coast_data.has(key):result.building[key]=coast_data[key]
		if Minerals.TYPES.has(type):
			var deposit:=Minerals.placement(city.world,type,{"x":target.x,"z":target.y},[])
			if deposit.has("depositId"):result.building.depositId=deposit.depositId
		Builder.clear_footprint(city.world,result.building)
		nav.rebuild(city.economy.buildings,city.world.resources)
		return true
	return false

# One 48-by-32 field per finished farm, following the source search cadence.
func tick_ai_field(city: Dictionary,parent: Dictionary) -> void:
	if float(game.time)<float(city.get("nextFieldSearchV127",0)):return
	city.nextFieldSearchV127=float(game.time)+60.
	var farms:=0;var fields:=0;var pending:=0
	for b in city.economy.buildings:
		if b.type=="farm" and b.get("ready",false) and float(b.get("hp",0))>0:farms+=1
		if b.type=="field" and float(b.get("hp",0))>0:fields+=1
	if farms<=fields:return
	for lot: Dictionary in city.get("landOffers",[]):
		if lot.type=="field":return
	var has_city_field:=false
	for b in DistrictContexts.all_buildings(parent):
		if b.type=="field" and float(b.get("hp",0))>0:has_city_field=true
		if not b.get("ready",false) and float(b.get("hp",0))>0:pending+=1
	if pending>=6:return
	var team:=int(city.team)
	if not Economy.can_afford(city.economy.realms[team].resources,Economy.DATA.data.buildings.field.cost):return
	var runtime:=ensure_city_runtime(city)
	var field: Variant=ai_field_site(city,runtime,null,parent)
	if field==null:return
	if PublicSpaces.conflicts(city,HouseSites.FreeLot.field_outline(field)):return
	if has_city_field and not AIRural.public_field(city,fields):
		var lot: Dictionary={"plannedByCity":true,"type":"field","width":field.width,"depth":field.depth,"clipped":false,"x":field.x,"z":field.z,"angle":0.,"interest":0.}
		if LandMarket.intersects_offers(city,LandMarket.polygon(lot)):return
		if not city.has("landOffers"):city.landOffers=[]
		city.landOffers.append(lot)
		city.landRevision=int(city.get("landRevision",0))+1
		return
	var passable=func(x,z,_team):return AIStoneDefenses.terrain_open(runtime.nav,x,z)
	var economy:=DistrictContexts.build_economy(parent,city)
	var result:=Economy.place_building(economy,team,"field",Vector2(field.x,field.z),passable,Callable(),true)
	if result.has("error"):return
	city.economy.buildings.append(result.building)
	result.building.width=field.width;result.building.depth=field.depth
	result.building.tenure="rented";result.building.ownerAuto=false
	for resource in city.world.resources:
		if resource.kind in ["tree","berry","game"] and FarmingRules.field_contains(result.building,resource):resource.removed=true;resource.amount=0
	city.world.revision=int(city.world.get("revision",0))+1
	runtime.nav.rebuild(city.economy.buildings,city.world.resources)

func ai_field_site(city: Dictionary,runtime: Dictionary,farm: Variant=null,parent: Dictionary={}) -> Variant:
	if parent.is_empty():parent=city
	var heights: Array=runtime.heights;var sample: Dictionary=city.duplicate();sample.economy=city.economy.duplicate();sample.economy.buildings=city.economy.buildings.duplicate()
	var home: Dictionary={"x":0,"z":0}
	if farm is Dictionary:
		var proposal: Dictionary=farm.duplicate();proposal.type="farm";proposal.hp=350;sample.economy.buildings.append(proposal);home=proposal
	else:
		for b in city.economy.buildings:
			if b.type=="farm" and b.get("ready",false) and float(b.get("hp",0))>0:home=b;break
	var existing_fields: Array=[];var hall:Dictionary={"x":0,"z":0}
	for building in city.economy.buildings:
		if building.type=="field" and float(building.get("hp",0))>0:existing_fields.append(building)
	for building in parent.economy.buildings:
		if building.type=="hall" and not building.get("virtual",false):hall=building;break
	var layout:=CityLayout.context(parent,int(game.ages[int(city.team)]))
	var points: Array=[];var x: float=-84.5
	while x<=84.5:
		var z: float=-77.5
		while z<=77.5:
			var distance:=Vector2(x-home.x,z-home.z).length()
			if int(game.ages[int(city.team)])==0:
				var global:=Vector2((int(city.c)-int(parent.c))*225.0+x-float(hall.x),(int(city.r)-int(parent.r))*195.0+z-float(hall.z))
				distance=AIStoneDefenses.field_score(Vector2(x,z),Vector2(home.x,home.z),existing_fields,global)
			points.append({"x":x,"z":z,"width":48.0,"depth":32.0,"distance":distance});z+=12
		x+=12
	points.sort_custom(func(a,b):return a.distance<b.distance if a.distance!=b.distance else (a.z<b.z if a.z!=b.z else a.x<b.x))
	var passable=func(px,pz):return AIStoneDefenses.terrain_open(runtime.nav,px,pz)
	# Dry land on the opposite bank may be separated from the farm by an
	# unbridged river. Workers and construction carts need an approach.
	var nav:LocalNavigation=runtime.nav
	var start:Variant=nav.nearest(LocalNav.door(home)) if home.has("type") else null
	if start==null:return null
	for p in points:
		if OuterRingSurvey.blocks_future_wall(parent,Vector2(p.x,p.z),"field",Vector2((int(city.c)-int(parent.c))*225.0,(int(city.r)-int(parent.r))*195.0)):continue
		var global_field:Dictionary=p.duplicate();global_field.x=float(p.x)+(int(city.c)-int(parent.c))*225.0;global_field.z=float(p.z)+(int(city.r)-int(parent.r))*195.0;global_field.type="field"
		if not CityLayout.placement_error(layout,global_field).is_empty():continue
		if HouseSites.overlaps_private(p.merged({"type":"field"}),sample.economy.buildings):continue
		if not FarmingRules.validate(sample,p,passable).is_empty():continue
		var field_entry:Variant=nav.nearest(LocalNav.door(p.merged({"type":"field"})),2)
		if field_entry==null or not nav.reachable(start,field_entry):continue
		var lo:=INF;var hi:=-INF
		for dx in range(-24,25,4):
			for dz in range(-16,17,4):
				var h:=DetailTerrainScript.detail_height(heights,p.x+dx,p.z+dz);lo=minf(lo,h);hi=maxf(hi,h)
		if hi-lo<=1.8:return p
	return null

const HarborRoad=preload("res://scripts/harbor_road.gd")
const HarborGrowth=preload("res://scripts/harbor_growth.gd")

## A jetty has moved to the present shore: draw the open tile again.
func show_moved_buildings(ctx:Dictionary)->void:
	var draw:=func()->void:
		if detail_mode and int(selected.x)==int(ctx.c) and int(selected.y)==int(ctx.r):detail_root.refresh_buildings(ctx,DetailView.Period.campaign_age(game,int(ctx.team)))
	Aside.settled(draw)

func expand_harbor(parent:Dictionary,ctx:Dictionary,dock:Dictionary)->bool:
	var age:=int(game.ages[parent.team])
	if age<1 or parent.team!=ctx.team or not dock.has("shoreAngle"):return false
	var group:=HarborGrowth.docks(ctx)
	if group.is_empty() or not group.has(dock) or group.size()>=(4 if age==1 else 14):return false
	return place_ai_building(ctx,ensure_city_runtime(ctx),"dock",parent,false,0,-1,false,null,{},false,dock)

# Only the AI may extend to a second shore. A player order applies to the
# selected district alone. Survey one connected, owned beach per turn.
func extend_harbor(parent:Dictionary,source:Dictionary)->bool:
	var team:=int(parent.team)
	if team<=0 or team!=source.team or parent.get("besieged",false):return false
	if "shipbuilding" not in game.research[team].known:return false
	var now:=float(game.time)
	if now<float(parent.get("nextCoastExtension",0)):return false
	parent.nextCoastExtension=now+180.
	var all:=DistrictContexts.all_buildings(parent)
	if not Economy.requirement({"buildings":all},team,"dock").is_empty():return false
	var pending:=0
	for b:Dictionary in all:
		if b.get("hp",0)<=0 or b.get("ready",false) or b.get("virtual",false):continue
		if b.type=="dock":return false
		pending+=1
	if pending>=2:return false
	var origin:=Vector2i(source.c,source.r)
	if sea_basins.size()!=grid.size():sea_basins=Naval.basin_sizes(grid)
	var options:=[]
	for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
		var at:=origin+dir
		var place:={"c":at.x,"r":at.y}
		if not HarborRoad.controlled(self,parent,place) or not is_coast(at.x,at.y):continue
		if Naval.basin_at(sea_basins,at)<32:continue
		if float(failed_shore_surveys.get(Vector3i(at.x,at.y,0),0.))>now:continue
		var ctx:Variant=DistrictContexts.existing(parent,at)
		if ctx is Dictionary and not HarborGrowth.docks(ctx).is_empty():continue
		var data:=city_cell_data(place)
		if data.get("mountain",false) or not data.land:continue
		if not CityRules.urban_rule(game,ctx if ctx is Dictionary else parent,data,"dock",true,city_has_river(place),all).is_empty():continue
		var path:Variant=district_land_path(parent,place,team,parent)
		if path==null:continue
		# Prefer a supplied fishing village and a short route to town.
		options.append({"tile":at,"weight":path.size()+dir.length_squared()*2-(3 if ctx is Dictionary else 0)})
	if options.is_empty():return false
	options.sort_custom(func(a,b):return a.weight<b.weight)
	var shore:Vector2i=options[0].tile
	if not place_waterfront(parent,shore,"dock"):return false
	var district:Dictionary=DistrictContexts.existing(parent,shore)
	var landings:=HarborGrowth.docks(district)
	if not landings.is_empty():landings.back().overflowQuay=true
	return true

# Both rural planning and additional port districts use this transaction.
# A failed survey only discards a temporary, untouched world created here.
func place_waterfront(parent:Dictionary,at:Vector2i,type:String)->bool:
	var key:=DistrictContexts.key(at)
	var fresh:bool=DistrictContexts.existing(parent,at)==null
	var had_world:bool=game.get("tileWorlds",{}).has(key)
	var ctx:Variant=district_context_at(parent,at,true)
	if ctx==null:return false
	if place_ai_building(ctx,ensure_city_runtime(ctx),type,parent):
		parent.erase(type+"SurveyAfter")
		return true
	failed_shore_surveys[Vector3i(at.x,at.y,1 if type=="harbor" else 0)]=float(game.time)+900.
	if fresh and ctx.economy.buildings.size()==1 and ctx.economy.buildings[0].get("virtual",false):
		parent.districts.erase(key)
		city_runtimes.erase(str(int(parent.id))+":"+key)
		if not had_world:game.tileWorlds.erase(key)
	return false

func breakwater_side(ctx:Dictionary,dock:Dictionary)->int:
	if not dock.has("shoreAngle") or dock.get("riverBankV276",false):return 0
	for sign_x:int in [-1,1]:
		if HarborGrowth.Channel.mole_fits(self,ctx,dock,sign_x):return sign_x
	return 0

func shore_placement(city: Dictionary,type: String,p: Vector2,heights: Array,angle:=0.0,sea_possible:=true) -> Dictionary:
	var visual:=detail_visual_for(int(city.c),int(city.r))
	var surface=func(x,z):return DetailTerrainScript.visual_sample(visual,x,z).z
	var detail=func(x,z):return DetailTerrainScript.detail_height(heights,x,z)
	var ocean=func(x,z):return DetailTerrainScript.visual_sample(visual,x,z).w<0.0
	var river:=river_navigation_for(int(city.c),int(city.r),heights)
	if type in ["fisher","harbor"]:
		if type=="harbor":
			var sea_exit:=false
			for d:Vector2i in Naval.SEA_NEIGHBORS:
				var tile:=Vector2i(city.c,city.r)+d
				if tile.x>=0 and tile.y>=0 and tile.x<Grid.COLS and tile.y<Grid.ROWS and not grid[tile.y*Grid.COLS+tile.x].land:sea_exit=true;break
			if not sea_exit:return {"error":"A harbour needs a neighbouring sea tile where the ship can be launched."}
		return ShorePlacement.inland(type,p,surface,detail,ocean,river.nearest,angle,sea_possible)
	var sea:=ShorePlacement.sea(type,p,surface,detail,ocean)
	if not sea.has("error"):
		# No jetty at the foot of a cliff: nobody could carry anything up from it.
		for spot:Vector2 in [Vector2(sea.p.x,sea.p.z),(Vector2(sea.p.x,sea.p.z)+Vector2(sea.landEntry.x,sea.landEntry.z))*.5,Vector2(sea.landEntry.x,sea.landEntry.z)]:
			if cliff_ground.blocks(Grid.center(int(city.c),int(city.r))+spot/Vector2(4.5,3.9)):return {"error":"The shore is too steep here."}
		return sea
	var bank:=ShorePlacement.river(type,p,surface,detail,river.nearest)
	return sea if bank.has("error") else bank

func select_army_id(id: int) -> void:
	refresh_army_options()
	for i in army_select.item_count:
		var index:=int(army_select.get_item_metadata(i))
		if int(game.armies[index].get("id",0))==id:army_select.select(i);selected_entity="army";return

func split_selected_army() -> void:
	var army: Variant=selected_army()
	if army==null:update_status("First choose your army.");return
	if army.get("embarked")!=null:update_status("First land from the ship.");return
	var result:=Armies.split(game,army)
	if result.has("error"):update_status(result.error);return
	select_army_id(int(result.army.id));update_army_markers();update_status("New army formed: %d warriors." % int(result.count))

func merge_selected_armies() -> void:
	var result:=Armies.merge(game,selected_army())
	if result.has("error"):update_status(result.error);return
	select_army_id(int(result.army.get("id",0)));update_army_markers();update_status("Armies merged.")

func rally_selected_armies() -> void:
	var army: Variant=selected_army()
	if army==null:update_status("First choose your army.");return
	var result:=Armies.rally(game,army,merchant_land_path)
	if result.has("error"):update_status(result.error);return
	update_status("On the way to merge: %d armies. No access: %d." % [int(result.ordered),int(result.unreachable)])

func finish_rallies() -> void:
	if game.get("battle")!=null:return
	for army in game.armies.duplicate():
		if army.get("rallyTarget")==null or not army.get("path",[]).is_empty():continue
		var target: Variant=null
		for candidate in game.armies:
			if int(candidate.team)==int(army.team) and int(candidate.get("id",0))==int(army.rallyTarget):target=candidate;break
		if target!=null and int(target.c)==int(army.c) and int(target.r)==int(army.r):
			var chosen: Variant=selected_army();var selected_id:=int(chosen.get("id",0)) if chosen!=null else -1
			var was_selected:=selected_id==int(army.get("id",0)) or selected_id==int(target.get("id",0))
			var result:=Armies.merge(game,target)
			if result.has("army") and int(target.team)==0:
				if was_selected:select_army_id(int(result.army.get("id",0)))
				elif selected_id>=0:select_army_id(selected_id)
				else:refresh_army_options()
				update_army_markers();update_status("The armies joined up.")
		army.erase("rallyTarget")

# AI colonists pay the same settlement cost and travel on actual paths.
# The current port evaluates the detailed building site after reaching a tile.
func manage_ai_settlers(team: int) -> void:
	var hazards:Variant=null
	for person in game.settlers.duplicate():
		if int(person.team)!=team or person.get("embarked")!=null:continue
		if person.has("cargo") and hazards==null:hazards=AISettlement.route_hazards(game,team)
		var blocked:Dictionary=hazards if person.has("cargo") else {}
		if not person.get("path",[]).is_empty():
			if blocked.is_empty() or not blocked.has(CityTerritory.key_of(person.path[0])):continue
			person.path.clear()
			person.travelClock=0.
			person.travelDuration=0.
			person.erase("aiSettlementGoal")
		if migration_active() and person.has("chosenSiteV274"):continue
		if not person.get("landed",false):
			if float(person.get("nextLandSurvey",0))>float(game.time):continue
			var goal: Variant=person.get("aiSettlementGoal")
			var destination: Variant=goal if goal is Dictionary and int(goal.c)==int(person.c) and int(goal.r)==int(person.r) else choose_ai_settlement_tile(person,blocked)
			if destination==null:
				person.aiSeaNeeded=game.cities.any(func(c):return int(c.team)==team)
				if person.aiSeaNeeded:
					person.nextLandSurvey=float(game.time)+45.
					if not person.has("isolatedSince"):person.isolatedSince=game.time
				continue
			person.aiSeaNeeded=false
			if int(destination.c)!=int(person.c) or int(destination.r)!=int(person.r):
				var path:Variant=merchant_land_path(person,destination,team)
				if path is Array and not blocked.is_empty() and path.any(func(p):return blocked.has(CityTerritory.key_of(p))):
					var detour:Variant=Grid.find_path(grid,Vector2i(person.c,person.r),Vector2i(destination.c,destination.r),func(cell,at):return not blocked.has(DistrictContexts.key(at)) and Geography.traversable_cell(cell,at))
					path=null if detour==null else detour.map(func(at):return {"c":at.x,"r":at.y})
				if path is Array and not path.is_empty():
					person.erase("isolatedSince")
					person.path=path;person.aiSettlementGoal={"c":destination.c,"r":destination.r}
					if migration_active() and int(game.ages[team])<=2:person.aiMigrationPathIssuedAt=game.time
					continue
				var rejected: Array=person.get("aiRejectedSites",[])
				var key:="%d:%d"%[destination.c,destination.r]
				if key not in rejected:rejected.append(key)
				person.aiRejectedSites=rejected
				person.erase("aiSettlementGoal")
				continue
			person.landed=true;person.localTarget=null;person.erase("aiSettlementGoal")
		if person.get("localTarget")!=null:continue
		var c:=int(person.c);var r:=int(person.r);var key:=str(c)+":"+str(r)
		if settlement_claimed(person,key):
			if not person.has("aiRejectedSites"):person.aiRejectedSites=[]
			if key not in person.aiRejectedSites:person.aiRejectedSites.append(key)
			person.landed=false;continue
		if not game.has("tileWorlds"):game.tileWorlds={}
		if not game.tileWorlds.has(key):game.tileWorlds[key]=DetailWorldScript.create(grid,city_cell_data(person),visual_biome(r*Grid.COLS+c),int(game.seed))
		var world: Dictionary=game.tileWorlds[key];var nav: Variant=ensure_settler_navigation(person)
		if nav==null:person.landed=false;continue
		# A world-map arrival has no detail coordinates on this tile yet.
		# Its nominal centre may be on a cliff. Use the same initial search
		# radius as the player before testing paths to the hall.
		if not nav.is_open(person.x,person.z):
			var initial:Variant=nav.nearest(person,80)
			if initial!=null:
				person.x=initial.x
				person.z=initial.z
		var passable=func(x,z):
			var index: int=nav.index(x,z)
			return index>=0 and nav.base[index]!=0
		var found:=false
		# Rivals settle by the player's rule, on any part of the tile. A route
		# to a blocked spot ends beside it, so the site itself must be open.
		var reachable:=func(at:Vector2):return nav.is_open(at.x,at.y) and nav.reachable(person,{"x":at.x,"z":at.y})
		# World-map arrivals all appear at the middle, so each tile has its own
		# preferred corner of the valley. The same tile always gives the same.
		var wish:=RandomNumberGenerator.new()
		wish.seed=hash([int(game.seed),c,r])
		var origin:=Vector2(wish.randi_range(-40,40),wish.randi_range(-30,30))
		var spot:=Settlement.hall_site(person,origin,game.cities,passable,world.resources,int(game.ages[person.team]),reachable)
		if spot.is_finite():
			found=true
			if Vector2(float(person.x),float(person.z)).distance_to(spot)>=1:
				person.localTarget={"x":spot.x,"z":spot.y}
			elif migration_active():
				person.chosenSiteV274={"c":c,"r":r,"x":spot.x,"z":spot.y}
			else:
				var missing:=AISettlement.missing_resources(game,team,city_cell_data,is_coast)
				var result:=Settlement.found_city(game,person,world)
				if result.has("city"):
					AISettlement.specialize(game,result.city,missing,city_cell_data(result.city),is_coast(c,r));settler_local_navs.erase(str(int(person.id)))
					refresh_city_territory();initialize_ai_defense_reserve(result.city);update_city_markers()
				else:found=false
		if not found and migration_active():
			# The band may be cut off from every good site by water. At the end
			# of migration it can camp elsewhere on this same tile, subject to
			# the same full survey as any automatic founding.
			var alternate:=Settlement.hall_site(person,Vector2(person.x,person.z),game.cities,passable,world.resources,int(game.ages[person.team]))
			if alternate.is_finite():
				person.chosenSiteV274={"c":c,"r":r,"x":alternate.x,"z":alternate.y}
				continue
		if not found:
			if not person.has("aiRejectedSites"):person.aiRejectedSites=[]
			if key not in person.aiRejectedSites:person.aiRejectedSites.append(key)
			person.landed=false;person.aiSeaNeeded=true

func prepare_ai_settlement_cell(cell: Dictionary) -> void:
	# Use the same geography-version-aware deposits as the actual city.
	city_cell_data(cell)

func choose_ai_settlement_tile(person: Dictionary,blocked:Dictionary={}) -> Variant:
	var team:=int(person.team);var own: Array=[]
	for city in game.cities:
		if int(city.team)==team:own.append(city)
	var first_city:=own.is_empty()
	var span:=9 if first_city else 32 if own.size()>=3 else 26
	if not first_city and person.get("aiSeaNeeded",false):span=48
	var direction:=Strategy.focus(game,team)
	var reserved:=AISettlement.other_destinations(game,person)
	var national:Dictionary=territory_allocation.get("national",{})
	var village_tiles:Dictionary={}
	for landmark:Dictionary in game.get("landmarks",[]):
		if landmark.get("kind")=="village" and not landmark.get("destroyedV276",false):village_tiles[CityTerritory.key_of(landmark)]=true
	var compact:bool=own.size()==1 and int(game.ages[team])==0 and float(game.time)>=17.*60.
	var missing:=AISettlement.missing_resources(game,team,city_cell_data,is_coast);var options: Array=[]
	var c0:=int(person.c);var r0:=int(person.r)
	# Avoid surveying deposits on islands unreachable by this land expedition.
	var max_path:=64 if first_city else mini(64,span+16)
	var distances:=ai_settlement_distances(Vector2i(c0,r0),max_path,blocked)
	for r in range(maxi(0,r0-span),mini(Grid.ROWS-1,r0+span)+1):
		for c in range(maxi(0,c0-span),mini(Grid.COLS-1,c0+span)+1):
			var d:=absi(c-c0)+absi(r-r0);var key:=str(c)+":"+str(r);var cell: Dictionary=grid[r*Grid.COLS+c]
			if d>span or not cell.land or cell.mountain or village_tiles.has(key) or key in person.get("aiRejectedSites",[]):continue
			if national.has(key) and (own.size()!=1 or Settlement.claimed_site(person,key,national)):continue
			if not distances.has(key) or not Settlement.spaced(c,r,game.cities) or not Settlement.spaced(c,r,reserved):continue
			var own_dist:=999
			for city in own:own_dist=mini(own_dist,maxi(absi(c-int(city.c)),absi(r-int(city.r))))
			prepare_ai_settlement_cell(cell)
			if first_city and (not cell.deposits.get("wood",false) or not cell.deposits.get("stone",false)):continue
			var score:float=AISettlement.score(cell,missing,is_coast(c,r))*3+(8 if cell.deposits.get("wood",false) else 0)-d*1.5
			score+=Strategy.site_value(direction,cell.deposits,is_coast(c,r))
			# The founding band needs usable supplies on its own tile. Colonies
			# can also supply the capital from neighbouring unclaimed counties.
			var fresh:Dictionary=migration_freshwater(c,r) if first_city and migration_active() else {}
			if not fresh.is_empty():
				score+=900.-float(fresh.walk)*140.
				if MigrationLandscape.preferred(str(fresh.get("landscape",""))):score+=600.
			if not first_city:
				var hinterland:Dictionary={}
				for offset:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
					var n:=Vector2i(c,r)+offset
					if n.x<0 or n.y<0 or n.x>=Grid.COLS or n.y>=Grid.ROWS:continue
					var neighbor:Dictionary=grid[n.y*Grid.COLS+n.x]
					if not neighbor.land or territory_allocation.get("territory",{}).has("%d:%d"%[n.x,n.y]):continue
					prepare_ai_settlement_cell(neighbor)
					for good:String in neighbor.deposits:
						if neighbor.deposits[good]:hinterland[good]=true
				var spacing:=11. if compact else (18. if own.size()==1 else 23.)
				score+=AISettlement.score({"deposits":hinterland},missing,false)*.6+hinterland.size()*2-absf(own_dist-spacing)*7.
				if national.has(key) and not compact:score-=150.
				if compact:score-=float(distances[key])*8.
			options.append({"c":c,"r":r,"score":score,"freshwater":fresh,"order":options.size()})
	options.sort_custom(func(a,b):return a.order<b.order if a.score==b.score else a.score>b.score)
	var best: Variant=null;var best_value:=-INF;var tried:=0;var calls:=0
	for candidate in options:
		if tried>=12 or (first_city and calls>=200):break
		calls+=1;var key:=str(int(candidate.c))+":"+str(int(candidate.r))
		if first_city:
			if ai_sea_site_ok(person,candidate):
				return AISettlement.first_village_site(candidate,func(tile):return ai_first_village_survey(person,candidate,tile))
			continue
		tried+=1;var value: float=candidate.score-int(distances[key])*2.5
		if value>best_value:best_value=value;best=candidate
	return best

func ai_first_village_survey(person: Dictionary,target: Dictionary,tile: Dictionary) -> Variant:
	var c:=int(tile.c);var r:=int(tile.r)
	if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:return null
	var key:=str(c)+":"+str(r);var cell:Dictionary=grid[r*Grid.COLS+c]
	if not cell.land or cell.mountain or territory_allocation.get("national",{}).has(key):return null
	if not Settlement.spaced(c,r,game.cities):return null
	var target_water:Dictionary=target.get("freshwater",{})
	if not target_water.is_empty():
		var alternate_water:=migration_freshwater(c,r)
		if alternate_water.is_empty() or int(alternate_water.walk)>int(target_water.walk):return null
		if MigrationLandscape.preferred(str(target_water.get("landscape",""))) and not MigrationLandscape.preferred(str(alternate_water.get("landscape",""))):return null
	prepare_ai_settlement_cell(cell)
	if not cell.deposits.get("wood",false) or not cell.deposits.get("stone",false):return null
	var path:Variant=merchant_land_path(person,tile,int(person.team))
	if not path is Array or path.size()>64:return null
	var heights:=DetailTerrainScript.tile_heights(grid,c,r);var visual:=detail_visual_for(c,r);var river:=river_navigation_for(c,r,heights)
	var coast:=is_coast(c,r) or bool(cell.mountain)
	# Navigation.passable in the web source is the continuous terrain test,
	# not the grid mask containing trees or other temporary obstacles.
	var passable=func(x,z):return absf(x)<(132.0 if coast else 109.5) and absf(z)<(117.0 if coast else 94.5) and DetailTerrainScript.detail_height(heights,x,z)>0.2 and DetailTerrainScript.visual_sample(visual,x,z).z>0.05 and river.passable(x,z)
	var band:={"c":c,"r":r,"landed":true,"path":[]}
	var spot:=Settlement.hall_site(band,Vector2.ZERO,[],passable,[],int(game.ages[person.team]))
	if not spot.is_finite():return null
	# The web's provisional city has no id, so its natural-plan seed is NaN;
	# the reservation falls back to the rectangular terrain survey.
	var fake={"id":0,"team":int(person.team),"economy":{"buildings":[{"type":"hall","hp":1200,"ready":true,"x":spot.x,"z":spot.y}]}}
	var survey:Variant=AIStoneDefenses.reserve(game,fake,{"nav":null},Callable(),passable)
	if not survey is Dictionary:return null
	return {"cell":tile,"blocked":int(survey.terrainBlockedAtFounding),"water":bool(cell.deposits.get("water",false)),"coast":is_coast(c,r),"distance":absi(c-int(target.c))+absi(r-int(target.r))}

func ai_settlement_distances(start: Vector2i,limit: int,blocked:Dictionary={}) -> Dictionary:
	var queue: Array[Vector2i]=[start];var distances: Dictionary={str(start.x)+":"+str(start.y):0};var head:=0
	while head<queue.size():
		var current: Vector2i=queue[head];head+=1
		var length:=int(distances[str(current.x)+":"+str(current.y)])
		if length>=limit:continue
		for direction in Grid.DIRECTIONS:
			var next: Vector2i=current+direction;var key:=str(next.x)+":"+str(next.y)
			if distances.has(key) or blocked.has(key) or not army_can_traverse({"c":next.x,"r":next.y}):continue
			distances[key]=length+1;queue.append(next)
	return distances

func ai_sea_site_ok(person: Dictionary,tile: Dictionary) -> bool:
	var candidate:=person.duplicate();candidate.c=tile.c;candidate.r=tile.r;candidate.landed=true;candidate.path=[];candidate.localTarget=null;candidate.embarked=null
	var c:=int(tile.c);var r:=int(tile.r);var heights:=DetailTerrainScript.tile_heights(grid,c,r)
	var world:=DetailWorldScript.create(grid,city_cell_data(candidate),visual_biome(r*Grid.COLS+c),int(game.seed))
	var passable=func(x,z):return DetailTerrainScript.detail_height(heights,x,z)>0.2
	return Settlement.hall_site(candidate,Vector2.ZERO,game.cities,passable,world.resources,int(game.ages[candidate.team])).is_finite()

func style_game_dialog(dialog: AcceptDialog) -> void:
	preload("res://scripts/ui_theme.gd").style_dialog(dialog)

func fit_game_dialog(dialog: AcceptDialog,desired: Vector2i) -> void:
	# Wrapped labels first measure at zero width; resize after they have laid out.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(dialog) or not dialog.visible:return
	var viewport_size:=Vector2i(get_viewport().get_visible_rect().size)
	# Pealkirjariba on akna kohal, seega jäta talle ruumi.
	var title:=int(dialog.get_theme_constant("title_height","Window"))
	dialog.size=Vector2i(mini(desired.x,viewport_size.x-20),mini(desired.y,viewport_size.y-title-24))
	dialog.position=Vector2i(maxi(0,(viewport_size.x-dialog.size.x)/2),title+maxi(0,(viewport_size.y-title-dialog.size.y)/2))

func city_has_river(city: Dictionary) -> bool:
	for d in [Vector2i.ZERO,Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var c: int=int(city.c)+d.x;var r: int=int(city.r)+d.y
		if c>=0 and r>=0 and c<Grid.COLS and r<Grid.ROWS and grid[r*Grid.COLS+c].get("river",false):return true
	return false


func create_field_battle_navigation(battle: Dictionary) -> Variant:
	fantasy_sites.set_battle_cover(battle)
	battle_nav=BattleNavigation.new(self,battle)
	return battle_nav

func army_in_battle(army: Dictionary) -> bool:
	var battle: Variant=game.get("battle")
	if not battle is Dictionary or battle.get("result")!=null:return false
	for squad in battle.squads:
		if int(squad.get("ownerTeam",squad.team))==int(army.team) and int(squad.get("armyId",0))==int(army.get("id",0)):return true
	return false

func start_raid_battle(raid:Dictionary,town:Dictionary,site:Dictionary,guard:Dictionary)->bool:
	var battle:Variant=RaidBattle.create(game,grid,create_field_battle_navigation,raid,town,site,guard)
	if battle==null:
		if game.get("battle")==null:battle_nav=null
		return false
	game.battle=battle
	battle_sim=BattleSimulation.new();battle_sim.game_state=game
	return true

# An army that has reached a bandit camp attacks it. The fight runs like the defence
# of a town: beside ordinary life, with a button to watch or lead it.
var camp_watch:=0.
func start_camp_assault()->void:
	if float(game.time)<camp_watch and camp_watch-float(game.time)<=2.:return
	camp_watch=float(game.time)+2.
	if game.get("battle")!=null:return
	var battle:Variant=RaidBattle.assault(game,grid,create_field_battle_navigation)
	if battle==null:
		if game.get("battle")==null:battle_nav=null
		return
	game.battle=battle
	battle_sim=BattleSimulation.new();battle_sim.game_state=game
	update_status("Your army attacks the bandit camp.")

# A raid does not pull the player out of the town. The button opens the
# field, and the same button in the battle panel leads back.
var raid_button:Button
var raid_debt:=0.
func refresh_raid_button()->void:
	var battle:Variant=game.get("battle")
	var shown:bool=battle is Dictionary and battle.has("raid") and battle.get("result")==null and battle_view==null and not menu_open
	if not is_instance_valid(raid_button):
		if not shown:return
		var layer:=CanvasLayer.new();layer.layer=12;add_child(layer)
		raid_button=Button.new();raid_button.text="Watch the battle"
		raid_button.custom_minimum_size=Vector2(230,48)
		raid_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE)
		raid_button.offset_left=-115;raid_button.offset_right=115
		raid_button.offset_top=96;raid_button.offset_bottom=144
		raid_button.theme=UiKit.shared();UiKit.make_danger(raid_button);ActionArt.decorate(raid_button,"tech/warfare",32)
		raid_button.pressed.connect(func():
			if game.get("battle") is Dictionary and game.battle.get("result")==null:open_field_battle_view(game.battle))
		layer.add_child(raid_button)
	raid_button.visible=shown

func tick_field_battle(delta: float) -> void:
	var battle: Variant=game.get("battle")
	if battle==null:
		var failed: Variant=game.get("battleEncounterFailure")
		var skip: Variant=failed if failed is Dictionary and float(failed.until)>float(game.time) else null
		battle_nav=null
		battle=BattleEncounter.encounter(game,grid,Callable(self,"create_field_battle_navigation"),skip)
		if battle==null:
			if battle_nav!=null:
				var cell: Dictionary=battle_nav.battle.cell
				game.battleEncounterFailure={"c":cell.c,"r":cell.r,"until":float(game.time)+60};battle_nav=null
				update_status("No suitable terrain for a battle was found on both sides; move the troops.")
			return
		battle_sim=BattleSimulation.new();battle_sim.game_state=game
		var player_involved:=false
		for unit in battle.squads:
			if int(unit.team)==0:player_involved=true;break
		if player_involved:open_field_battle_view(battle)
		else:update_status("Other realms' armies met in battle.")
	if battle.get("result")==null:
		if battle_nav==null:battle_nav=BattleNavigation.new(self,battle)
		if battle_sim==null:battle_sim=BattleSimulation.new();battle_sim.game_state=game
		var remaining:=minf(delta,0.5);var tech: Array=[]
		# A raid fought in the background advances in fewer, longer steps.
		var great:bool=battle_sim.fighters>BattleSimulation.GREAT_BATTLE
		battle_sim.unwatched=battle_view==null and (battle.has("raid") or great)
		if battle_sim.unwatched:
			raid_debt+=remaining;remaining=0.
		for age in game.ages:tech.append(1 if int(age)>=2 else 0)
		while remaining>0.00000001 and battle.get("result")==null:
			# Hundreds of men move in even beats, so that a slow frame is not made slower.
			if great:
				raid_debt+=remaining
				remaining=0.
				if raid_debt>=.1:
					var beat:=minf(raid_debt,.25);raid_debt=0.
					battle_sim.step(battle,beat,tech,battle_nav)
					if battle_view!=null:battle_view.motion_remaining=beat
				break
			var step:=minf(0.1,remaining);battle_sim.step(battle,step,tech,battle_nav);remaining-=step
		if battle_sim.unwatched and raid_debt>=0.4 and battle.get("result")==null:
			raid_debt=minf(raid_debt-0.4,0.4);battle_sim.step(battle,0.4,tech,battle_nav)
	if battle.has("raid"):RaidBattle.expire(battle,0)
	if battle.get("result")!=null and not battle.get("applied",false):apply_field_battle_result(battle)
	if battle.get("result")!=null and battle_view==null:
		game.battle=null;battle_nav=null;battle_sim=null

func apply_field_battle_result(battle: Dictionary) -> void:
	if game.has("ecologyVersion") and battle.get("cell") is Dictionary:
		var i:=int(battle.cell.r)*Grid.COLS+int(battle.cell.c)
		if i>=0 and i<grid.size():
			if not game.has("battleSites"):game.battleSites={}
			game.battleSites[str(i)]=elapsed
			grid[i].battleTime=elapsed
	BattleResolution.persist_individual_men(game,battle)
	var fortress: Variant=battle.get("fortress")
	if fortress is Dictionary:
		for city in game.cities:
			if int(city.id)!=int(fortress.cityId):continue
			BattleResolution.settle_defenders(battle,city)
			BattleResolution.persist_siege_damage(city,battle)
			city.hp=maxf(0,minf(float(city.get("hp",600)),float(fortress.hp)))
			if float(city.hp)<=0:
				var old_team:=int(city.team)
				var winner: Variant=battle.get("winnerTeam")
				if winner==null:winner=battle.get("attackerTeam")
				if winner!=null:
					BattleSiege.transfer_city(game,city,int(winner));city.hp=300
					city_runtimes.clear();district_agents.clear();detail_unit_navs.clear();territory_stamp="";territory_visual_stamp="";city_select_stamp=""
					if old_team==0:select_after_city_loss(city)
					refresh_city_territory();refresh_city_options();update_city_markers()
					update_status("The town was conquered.")
			break
	BattleField.apply_retreats(game,battle,func(_team,p):return army_can_traverse(p),merchant_land_path)
	var awards:=ArmyExperience.reward_battle_experience(game,battle)
	var hero_awards:=HeroCampaign.settle_battle(game,battle)
	BattleResolution.remember(game,battle);battle.applied=true
	for message in RaidBattle.outcome(game,battle):
		TownNotices.world_message(game,message)
		update_status(message.text)
	refresh_army_options();update_army_markers()
	if not awards.is_empty():update_status("The battle ended and the troops' experience was updated.")
	for reward: Dictionary in hero_awards:
		if reward.get("injured",false):update_status("%s was wounded and is recovering." % reward.name)
		elif reward.get("levelUp",false):update_status("%s gained %d XP and reached level %d." % [reward.name,reward.earned,reward.level])
		else:update_status("%s gained %d XP from the battle." % [reward.name,reward.earned])

func select_after_city_loss(lost: Dictionary) -> void:
	if city_created and int(game.cities[active_city_index].team)==0:return
	for i in game.cities.size():
		if int(game.cities[i].team)!=0:continue
		active_city_index=i;settler_mode=false;selected_entity="city"
		var city: Dictionary=game.cities[i]
		player=Vector2i(int(city.c),int(city.r));prepare_city_navigation(city)
		return
	city_created=false;settler_mode=false;selected_entity="settler"
	research_row.visible=false;research_label.visible=false;resources_label.visible=false;resources_button.visible=false
	detail_button.text="Open the settler's detail map"
	for person in game.settlers:
		if int(person.team)==0:
			settler=person;player=Vector2i(int(person.c),int(person.r));return
	# Keep a map location for the final screen and for loading a completed game.
	settler={"c":lost.c,"r":lost.r,"path":[]};player=Vector2i(int(lost.c),int(lost.r))

func open_field_battle_view(battle: Dictionary) -> void:
	if battle_view!=null:return
	if detail_mode:toggle_detail()
	world_camera_target=camera_target;world_zoom=zoom
	battle_view=Node3D.new();battle_view.set_script(BattleView);add_child(battle_view);battle_view.setup(self,battle)
	terrain.visible=false;fog.visible=false;marker.visible=false;detail_mode=true;detail_inspection=true
	game_hud.visible=false;army_row.visible=false;settler_row.visible=false;found_button.visible=false;build_row.visible=false
	var first: Variant=null
	for unit in battle.squads:
		if int(unit.team)==0 and float(unit.hp)>0:first=unit;break
	camera_target=Vector3(float(first.x),0,float(first.z)) if first!=null else Vector3.ZERO;zoom=90
	# Start in the centre of the unobstructed field beside the order panel.
	var screen:=get_viewport().get_visible_rect().size
	var covered:=minf(screen.x*.48,battle_view.panel.position.x+battle_view.panel.size.x)
	camera_target-=Vector3.UP.cross(DETAIL_BEARING).normalized()*zoom*.5*covered/maxf(1.,screen.y)
	update_camera();update_army_markers();update_city_markers();update_landmark_markers();update_raid_markers();update_merchant_markers();update_ship_markers();update_other_settler_markers();update_world_roads();update_territory_visual()

func clear_battle_view() -> void:
	if battle_view==null:return
	battle_view.queue_free();battle_view=null
	terrain.visible=true;fog.visible=not reveal_all;marker.visible=true;detail_mode=false;detail_inspection=false;game_hud.visible=true
	camera_target=world_camera_target;zoom=world_zoom;update_camera()
	army_row.visible=city_created and not settler_mode;settler_row.visible=city_created
	update_army_markers();update_city_markers();update_landmark_markers();update_raid_markers();update_merchant_markers();update_ship_markers();update_other_settler_markers();update_world_roads();update_territory_visual()

func close_battle_view() -> void:
	var battle: Variant=game.get("battle")
	if battle is Dictionary and battle.get("result")==null:
		if battle.has("raid"):clear_battle_view()
		return
	clear_battle_view();game.battle=null;battle_nav=null;battle_sim=null
	update_status("The battle ended.")

func restore_field_battle() -> void:
	var battle: Dictionary=game.battle
	fantasy_sites.set_battle_cover(battle)
	battle_nav=BattleNavigation.new(self,battle);battle_sim=BattleSimulation.new();battle_sim.game_state=game
	var player_involved:=false
	for unit in battle.get("squads",[]):
		if int(unit.team)==0:player_involved=true;break
	if battle.get("result")!=null and not battle.get("applied",false):apply_field_battle_result(battle)
	if player_involved and not (battle.has("raid") and battle.get("result")==null):open_field_battle_view(battle)
	elif battle.get("result")!=null:game.battle=null;battle_nav=null;battle_sim=null



func house_design_is_default(design: Dictionary) -> bool:
	var id:=str(design.get("id",""))
	var default:=DetailView.Period.get_plan(id)
	return not default.is_empty() and JSON.stringify(default)==JSON.stringify(design)

func house_designer_id(type: String,city: Dictionary) -> String:
	if city.is_empty() or type in ["bridge","road"]:return ""
	var age:=maxi(int(DetailView.BUILD_RULES.data.age.get(type,0)),DetailView.Period.campaign_age(game,int(city.team)))
	return DetailView.designer_id(type,age)

func open_type_house_designer(type: String,index: int) -> void:
	if not city_created or settler_mode or (detail_mode and not can_build_on_detail()):return
	var city:Dictionary=game.cities[active_city_index];var id:=house_designer_id(type,city)
	if id.is_empty():update_status("This structure cannot be designed right now.");return
	var original:Dictionary=game.get("houseDesignTemplatesV354",{}).get(type,{})
	if original.is_empty():original=Proportions.fresh(type,int(game.ages[city.team]))
	var saved_id := DetailView.saved_design_id(type,original)
	var panel:=open_house_design_panel(saved_id if not saved_id.is_empty() else id,str(Economy.DATA.data.buildings[type].name),original)
	if panel==null:return
	if type=="house" and not preload("res://scripts/housing_rules.gd").upper_storey_allowed(int(game.ages[city.team])):
		panel.installation_check=func(proposal):return tr("This era does not yet support an upper floor.") if proposal.has("upper") else ""
	panel.reset_requested.connect(func():
		if game.has("houseDesignTemplatesV354"):game.houseDesignTemplatesV354.erase(type)
		update_status("The original building design was restored.")
	)
	panel.accepted.connect(func(design):
		if not game.has("houseDesignTemplatesV354"):game.houseDesignTemplatesV354={}
		if type!="house" and house_design_is_default(design):game.houseDesignTemplatesV354.erase(type)
		else:game.houseDesignTemplatesV354[type]=design.duplicate(true)
		if can_build_on_detail():
			if type=="house":
				house_mode=HouseSites.MANUAL;manual_house_ready=true
			game_hud.dock_menu.choose_building(index)
			if build_placement_mode:update_status("Design saved. Choose a location for the new building.")
		else:update_status("Design saved. Open the detail map to place the new building.")
	)

func change_wall_garrison(release:=false) -> void:
	var city: Dictionary=current_build_context()
	var index:=selected_building_index
	if index<0 or index>=city.economy.buildings.size():return
	var building: Dictionary=city.economy.buildings[index]
	var result: Dictionary=Fortifications.release(game,city,building) if release else Fortifications.station(game,city,building)
	if result.has("error"):update_status(result.error);return
	refresh_army_options();update_army_markers()
	update_status("A soldier was called down from the wall into the army." if release else "A soldier was assigned to the wall.")

func fort_upgrade_rule(city:Dictionary,type:String)->String:
	var county:=district_county_rule(city,type)
	if not county.is_empty():return county
	return CityRules.urban_rule(game,city,city_cell_data(city),type,is_coast(int(city.c),int(city.r)),city_has_river(city),district_buildings(city),{"wallUpgrade":true})

func wall_upgrade_options(city: Dictionary,building: Dictionary,target: String) -> Dictionary:
	return BuildingOperations.wall_upgrade_plan(game,city,building,target,func(type):return fort_upgrade_rule(city,type))

func upgrade_selected_wall(target: String) -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city:=current_build_context();var buildings:Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var building:Dictionary=buildings[selected_building_index]
	var result:=BuildingOperations.upgrade_wall(game,city,building,target,func(type):return fort_upgrade_rule(city,type))
	if result.has("error"):update_status(result.error);return
	Labor.allocate(game,game.cities[active_city_index]);update_resources_status();update_status("The wall upgrade has started.")

func repair_selected_wall(all:=false) -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city:=current_build_context();var buildings:Array=city.economy.buildings
	if int(city.team)!=0 or selected_building_index<0 or selected_building_index>=buildings.size():return
	var result:=BuildingOperations.repair_all_walls(game,city) if all else BuildingOperations.repair_wall(game,city,buildings[selected_building_index])
	if result.has("error"):update_status(tr(str(result.error)));return
	Labor.allocate(game,game.cities[active_city_index]);update_resources_status()
	if all:update_status(tr("Repairs have started on %d sections.")%int(result.count)+(" "+tr("%d more wait for materials.")%int(result.left) if int(result.left)>0 else ""))
	else:update_status(tr("Builders are repairing this structure."))

# ------------------------------------------------ state of the walls
const WallReport:=preload("res://scripts/wall_report.gd")
var wall_report_cache:Dictionary={}
var wall_opening:=0

func wall_report(city:Dictionary)->Dictionary:
	var stamp:=hash([city.get("id",-1),city.c,city.r,city.get("civicWallClosedV2",false),game.get("terrainRevision",0),city.economy.buildings.filter(func(b):return b.type in FortProfile.TYPES).map(func(b):return [b.type,b.x,b.z,b.get("ready",false),b.get("hp",0),b.get("disabled",false)])])
	if wall_report_cache.get("stamp")!=stamp:
		var ground:={}
		wall_report_cache=WallReport.of(city,func(x,z):return ai_defense_terrain(city,x,z,ground).kind)
		wall_report_cache.stamp=stamp
	return wall_report_cache

func wall_overlay()->Node3D:
	if not is_instance_valid(detail_root):return null
	var node:=detail_root.get_node_or_null("WallOverlay") as Node3D
	if node==null:
		node=preload("res://scripts/wall_overlay.gd").new(detail_root)
		detail_root.add_child(node)
	return node

func show_next_wall_opening()->void:
	if not detail_mode or not city_created:return
	var list:Array=wall_report(current_build_context()).openings
	if list.is_empty():return
	wall_opening=(wall_opening+1)%list.size()
	var at:Vector2=list[wall_opening].at
	camera_target=Vector3(at.x,camera_target.y,at.y)
	update_status(tr("Opening %d of %d in the wall ring.")%[wall_opening+1,list.size()])

func set_fortification_finish(finish: int) -> void:
	var city:=current_build_context()
	if city.is_empty() or int(city.team)!=0 or selected_building_index<0 or selected_building_index>=city.economy.buildings.size():return
	var building:Dictionary=city.economy.buildings[selected_building_index]
	if building.type not in FortProfile.TYPES or not building.get("ready",false):return
	building.fortificationFinish=posmod(finish,3);building.erase("houseDesignV354")
	var age:=DetailView.Period.campaign_age(game,int(city.team));building.fortificationEra=age
	detail_root.sync_buildings(city,age)
	update_status(FortProfile.finishes(building,age)[building.fortificationFinish]+" · appearance saved.")

func open_selected_house_designer() -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	var city:Dictionary=current_build_context();var buildings:Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var building:Dictionary=buildings[selected_building_index]
	if int(city.team)!=0 or not building.get("ready",false):return
	var shell_type:=str(building.get("shellType",building.type))
	var id:=house_designer_id(shell_type,city)
	if id.is_empty():update_status("This structure cannot be designed right now.");return
	var saved: Dictionary=building.get("houseDesignV354",{})
	var saved_id := DetailView.saved_design_id(shell_type,saved)
	var panel:=open_house_design_panel(saved_id if not saved_id.is_empty() else id,str(Economy.DATA.data.buildings[building.type].name),saved)
	if panel==null:return
	var installed:=preload("res://scripts/city_properties.gd").actual_plan(building,DetailView.Period.campaign_age(game,int(city.team)))
	var stock:Dictionary=city.economy.realms[city.team].resources
	panel.installation_check=func(proposal):
		if not buildings.has(building):return "The building is no longer here."
		var home_error:=BuildingOperations.home_redesign_error(game,city,building,installed,proposal)
		if not home_error.is_empty():return home_error
		var needed:=preload("res://scripts/city_properties.gd").installation_cost(installed,proposal)
		if not Economy.can_afford(stock,needed):return "Furnishing materials · "+BuildFeedback.format(needed)
		return ""
	panel.canvas.changed.connect(func(proposal):
		var needed:=preload("res://scripts/city_properties.gd").installation_cost(installed,proposal)
		panel.save_button.tooltip_text="Save · "+BuildFeedback.cost_line(needed))
	panel.reset_requested.connect(func():
		if not buildings.has(building):return
		var restored:=HouseSites.base_for_house(building,DetailView.Period.campaign_age(game,int(city.team)),stock) if shell_type=="house" else DetailView.Period.get_plan(id)
		if installed.has("proportionsV1"):
			# Restore the commissioned dimensions even after changing eras.
			# A fitted house must retain its actual parcel, gate and stairs.
			var brief:Dictionary=installed.proportionsV1
			var original:=Proportions.fresh(brief.kind,int(brief.age),int(brief.get("variant",0)))
			if not original.is_empty() and not installed.has("lotOrigin"):restored=original
		var home_error:=BuildingOperations.home_redesign_error(game,city,building,installed,restored)
		if not home_error.is_empty():update_status(home_error);return
		var cost:=preload("res://scripts/city_properties.gd").installation_cost(installed,restored)
		if not Economy.can_afford(stock,cost):update_status("Needed to restore · "+BuildFeedback.format(cost));return
		Economy.spend_resources(stock,cost)
		if shell_type=="house" or restored.has("proportionsV1"):building.houseDesignV354=restored.duplicate(true)
		else:building.erase("houseDesignV354")
		building.ownerAuto=false
		var age:=DetailView.Period.campaign_age(game,int(city.team))
		preload("res://scripts/city_properties.gd").refresh_fittings(building,age)
		if building.type=="hall":detail_root.place_hall(building.x,building.z,age,float(building.get("buildingRotationV228",0)),building.get("houseDesignV354",{}))
		detail_root.sync_buildings(city,age);update_status("The original building design was restored.")
	)
	panel.accepted.connect(func(design):
		if not buildings.has(building):return
		var home_error:=BuildingOperations.home_redesign_error(game,city,building,installed,design)
		if not home_error.is_empty():update_status(home_error);return
		var cost:=preload("res://scripts/city_properties.gd").installation_cost(installed,design)
		if not Economy.can_afford(stock,cost):return
		Economy.spend_resources(stock,cost)
		if shell_type!="house" and house_design_is_default(design):building.erase("houseDesignV354")
		else:building.houseDesignV354=design.duplicate(true)
		if shell_type=="house":building.housePlanMode=HouseSites.MANUAL
		building.ownerAuto=false
		var age:=DetailView.Period.campaign_age(game,int(city.team))
		preload("res://scripts/city_properties.gd").refresh_fittings(building,age)
		if building.type=="hall":detail_root.place_hall(building.x,building.z,age,float(building.get("buildingRotationV228",0)),building.get("houseDesignV354",{}))
		detail_root.sync_buildings(city,age);update_status("Building design saved.")
	)

## Rätsepa maja kujundab tellimuse; linn saab rõivad alles tootmisest.
func open_selected_tailor() -> void:
	if not city_created or not can_build_on_detail() or settler_mode:return
	if is_instance_valid(house_designer_layer):return
	var city:Dictionary=current_build_context();var buildings:Array=city.economy.buildings
	if selected_building_index<0 or selected_building_index>=buildings.size():return
	var building:Dictionary=buildings[selected_building_index]
	if int(city.team)!=0 or not building.get("ready",false) or str(building.type)!="tailor":return
	var age:=DetailView.Period.campaign_age(game,int(city.team))
	var old_menu:=menu_open;menu_open=true
	house_designer_layer=CanvasLayer.new();house_designer_layer.layer=40;add_child(house_designer_layer)
	var panel:Control=preload("res://scripts/tailor_panel.gd").new();house_designer_layer.add_child(panel)
	var layer:=house_designer_layer
	panel.tree_exited.connect(func():menu_open=old_menu;house_designer_layer=null;layer.queue_free())
	if not panel.open_tailor(age,building.get("tailorOutfits",{}),int(building.get("tailorQualityV1",0))):
		panel.queue_free();update_status("The tailor has no clothes for this era.");return
	panel.accepted.connect(func(designs):
		if not buildings.has(building):return
		var parent:Dictionary=game.cities[active_city_index]
		var legacy:=preload("res://scripts/clothing_economy.gd").legacy_population(parent,DistrictContexts.all_buildings(parent))
		if not legacy.is_empty():parent.clothingV1=legacy
		var saved:Dictionary=building.get("tailorOutfits",{}).duplicate(true);saved.merge(designs,true);building.tailorOutfits=saved
		building.tailorQualityV1=int(panel.quality)
		game.tailorOrderSerialV1=int(game.get("tailorOrderSerialV1",0))+1
		building.tailorOrderV1=game.tailorOrderSerialV1
		building.tailorProgressV1=0.
		update_status("Clothing order saved. Townsfolk receive the new clothes in batches."))

## Paneb detailvaate linlastele uuesti riided selga (nt pärast rätsepa kujundust).
func redress_city_people(city: Dictionary,age: int) -> void:
	preload("res://scripts/tailor_outfits.gd").set_city(city)
	if not is_instance_valid(detail_root):return
	var humans:=preload("res://scripts/human_factory.gd")
	for node in get_tree().get_nodes_in_group(&"dressed_residents"):
		if not detail_root.is_ancestor_of(node) or node.has_meta("human_unit"):continue
		if node.has_meta("wardrobe_town") and not is_same(node.get_meta("wardrobe_town"),city):continue
		humans.dress(node,age,str(node.get_meta("human_job","")))


func open_house_design_panel(id: String,title: String,current: Dictionary) -> Control:
	if is_instance_valid(house_designer_layer):return null
	var old_menu:=menu_open;menu_open=true
	house_designer_layer=CanvasLayer.new();house_designer_layer.layer=40;add_child(house_designer_layer)
	var panel:Control=preload("res://scripts/house_plan_panel.gd").new();house_designer_layer.add_child(panel)
	var layer:=house_designer_layer
	panel.tree_exited.connect(func():menu_open=old_menu;house_designer_layer=null;layer.queue_free())
	if not panel.open_design(id,title,current):panel.queue_free();return null
	return panel


func district_is_county(ctx: Dictionary) -> bool:
	if not ctx.has("districtOf"):return false
	var parent:Dictionary=FamilyBudget.parent_of(game,ctx);var key:=str(ctx.c)+":"+str(ctx.r)
	var urban:Dictionary=territory_allocation.get("urban",{}).get(str(int(parent.id)),{})
	return not urban.has(key) and not (ctx.get("urbanExpansionV138",false) and CityTerritory.urban_expansion_fits(parent,urban.keys()))

func district_county_rule(ctx: Dictionary,type: String) -> String:
	if not district_is_county(ctx):return ""
	var allowed:=["field","farm","pasture","hunter","fisher","lumber","forester","quarry","mine","coal","coppermine","tinmine","claypit","oilwell","well","bridge","harbor","dock","quay","breakwater","harborcrane","lighthouse","road_depot","windmill","watermill","palisade","woodgate","stonewall","reinforced_wall","gatehouse","watchtower","stonetower"]
	for building_type in CityRules.DATA.data.good_buildings:
		if CityRules.DATA.data.good_buildings[building_type].get("deposit")!=null:allowed.append(building_type)
	# Permit a small group of farm / mining homes on a surveyed AI site.
	if type=="house":
		var parent:=FamilyBudget.parent_of(game,ctx)
		if int(ctx.team)==0:return AIRural.village_home_error(parent,ctx)
		if AIRural.settlement_sites(parent,territory_allocation.get("territory",{})).any(func(site):return is_same(site.ctx,ctx)):return ""
	if type=="trading_post" and not AIRural.village_kind(FamilyBudget.parent_of(game,ctx),ctx).is_empty():allowed.append(type)
	if type in ["taberna","inn","market","warehouse"] and AIRural.market_town(ctx):allowed.append(type)
	if type not in allowed:return "In the county only land production and infrastructure buildings can be built. Build homes and town buildings in the town area."
	if type in FortProfile.WALLS or (type in FortProfile.TOWERS and AIRural.market_town(ctx)):return ""
	# Village housing has a separate limit in settlement_sites. Otherwise
	# two cottages can prevent the farm they serve from planting a field.
	if AIRural.county_capacity(ctx)>0:return ""
	if AIRural.market_town(ctx):return tr("A market town can hold five workplaces, including construction sites.")
	return tr("A county tile can hold up to three production or service buildings, including unfinished ones.")

func district_buildings(ctx: Dictionary) -> Array:
	return DistrictContexts.all_buildings(FamilyBudget.parent_of(game,ctx))

func current_build_context() -> Dictionary:
	if not detail_district.is_empty():return detail_district
	return game.cities[active_city_index] if city_created and active_city_index>=0 and active_city_index<game.cities.size() else {}

func can_build_on_detail() -> bool:
	return detail_mode and (not detail_inspection or not detail_district.is_empty())

func district_context_at(parent: Dictionary,tile: Vector2i,create:=false) -> Variant:
	var existing:Variant=DistrictContexts.existing(parent,tile)
	if existing!=null:return existing
	if not create or tile.x<0 or tile.y<0 or tile.x>=Grid.COLS or tile.y>=Grid.ROWS:return null
	var owner:Variant=territory_allocation.get("territory",{}).get(DistrictContexts.key(tile))
	if owner==null or int(owner.id)!=int(parent.id):return null
	var key:=DistrictContexts.key(tile)
	if not game.has("tileWorlds"):game.tileWorlds={}
	if not game.tileWorlds.has(key):
		var cell:=city_cell_data({"c":tile.x,"r":tile.y})
		game.tileWorlds[key]=open_detail_world(cell,tile.y*Grid.COLS+tile.x)
	var world:Dictionary=game.tileWorlds[key]
	return DistrictContexts.create(parent,tile,world,int(game.seed),float(game.time))

# The town's own tiles where the survey shows this good. Berries grow
# anywhere; the rest follows the map's deposits.
func gathering_tiles(good:String,parent:Dictionary)->Array[Vector2i]:
	var result:Array[Vector2i]=[]
	var owners:Dictionary=territory_allocation.get("territory",{})
	for key:String in owners:
		if owners[key]!=null and int(owners[key].id)==int(parent.id):
			var at:=key.split(":")
			var tile:=Vector2i(int(at[0]),int(at[1]))
			var cell:=city_cell_data({"c":tile.x,"r":tile.y})
			if cell.land and (good=="berries" or cell.get("deposits",{}).get(good,false)):result.append(tile)
	return result

func district_nav_for(ctx: Dictionary,worker: Dictionary) -> LocalNavigation:
	var runtime:=ensure_city_runtime(ctx);var base:LocalNavigation=runtime.nav
	var key:="%s:%s:%s:%s" % [ctx.id,ctx.c,ctx.r,worker.get("workerKey","")]
	if not district_agents.has(key) or int(district_agents[key].revision)!=base.revision:district_agents[key]={"revision":base.revision,"nav":base.clone_for_agent()}
	var nav:LocalNavigation=district_agents[key].nav;nav.trail_time=elapsed;return nav

## Animals on the tiles around keep moving too: a deer must not freeze, nor a gull hang in
## the air, because the camera has crossed a border. For the picture only.
const WILD_REACH:=70.0
var wild_turn:=0
func move_wild_neighbours() -> void:
	if battle_view!=null or not is_instance_valid(detail_root):return
	var around:=detail_root.get_node_or_null("NeighborTiles");var eye:=get_viewport().get_camera_3d()
	if around==null or eye==null:return
	var tiles:=around.get_children();var started:=Time.get_ticks_usec()
	for i in tiles.size():
		var tile:Node=tiles[(wild_turn+i)%tiles.size()]
		var view:Node=tile.get_node_or_null("Nature")
		if view==null or not view.arrivals.is_empty() or view.camera_gap(eye)>WILD_REACH:continue
		var at:Vector2i=tile.get_meta("coords",Vector2i(-1,-1))
		var site:Variant=DistrictContexts.at_city(game.get("cities",[]),at) if str(view.get_meta("detail_context","")).begins_with("city:") else null
		var nav:Variant=null
		if site!=null:nav=city_runtimes.get(str(int(site.id))+(":%d:%d"%[at.x,at.y] if site.has("districtOf") else ""),{}).get("nav")
		if nav==null:nav=view.dry_ground()
		var since:=clampf(elapsed-float(view.get_meta("wild_time",elapsed)),0.,.25);view.set_meta("wild_time",elapsed)
		view.update_wildlife(site if site!=null else {},elapsed,since,nav)
		if Time.get_ticks_usec()-started>1500:
			wild_turn=(wild_turn+i+1)%tiles.size();return

func update_wild_tile(tile: Vector2i,nav: Variant,delta: float,people: Array=[]) -> void:
	var city: Variant=DistrictContexts.at_city(game.get("cities",[]),tile)
	var world: Dictionary=detail_root.world_data
	if world.get("wildlifeAbsent",false):
		detail_root.update_fish(elapsed)
		return
	var river:=river_navigation_for(tile.x,tile.y,detail_root.heights)
	if nav==null and not detail_root.visible_animals.is_empty():nav=detail_unit_nav(tile,-10001)
	if nav!=null:DetailView.WildlifeMotion.tick_corridors(world,elapsed,nav,river)
	detail_root.update_wildlife(city if city!=null else {},elapsed,delta,nav,people)

func tick_city_districts(parent: Dictionary,delta: float,production_dt: float,basic_dt: float,plan:Lumber.Batch) -> void:
	var city_buildings:=DistrictContexts.all_buildings(parent)
	for district in parent.get("districts",{}).values():
		DistrictContexts.attach(parent,district);district.economy.time=parent.economy.time
		district.townSide=RemoteGathering.town_side(parent,district)
		district.waterFetchV267=parent.get("waterFetchV267",false);district.waterFetchFarV280=parent.get("waterFetchFarV280",false)
		var view:Variant=null if not detail_mode else true if Aside.inside() else visible_city_detail(district)
		var buildings: Array=district.economy.buildings
		var empty_site: bool=buildings.is_empty() or (buildings.size()==1 and buildings[0].get("type","")=="hall" and buildings[0].get("virtual",false))
		if empty_site and view==null and district.economy.cargo.is_empty() and district.world.get("workers",{}).is_empty() and district.get("basicAssigned",{}).is_empty():
			# Unoccupied survey tiles only need resource regrowth and respawns.
			# Stagger the checks while retaining every elapsed production second.
			var due:=float(district.get("idleResourceSeconds",0.))+production_dt
			district.idleResourceSeconds=due
			var interval:=6.+posmod(int(district.c)*3+int(district.r),5)
			if due>=interval:
				Lumber.tick_resources(game,district.world,buildings,district.economy.time,due,Vector2i(int(district.c),int(district.r)))
				district.idleResourceSeconds=0.
			continue
		var carry:=float(district.get("idleResourceSeconds",0.))
		if carry>0.:
			Lumber.tick_resources(game,district.world,buildings,district.economy.time,carry,Vector2i(int(district.c),int(district.r)))
			district.idleResourceSeconds=0.
		var runtime:=ensure_city_runtime(district);var nav:LocalNavigation=runtime.nav;nav.trail_time=elapsed
		Production.apply_building_upgrades(game,district)
		city_cell_data(district)
		runtime.production.city_wide_buildings=city_buildings
		DetailView.WildlifeMotion.tick_corridors(district.world,elapsed,nav,runtime.river)
		runtime.production.roster=parent.get("residentLife",{})
		var tile_work:=plan.for_tile(parent,district,weather_at)
		var changed:bool=runtime.production.tick(game,district,nav,production_dt,grid,basic_dt,tile_work.harvest,tile_work)
		if detail_mode:Aside.settled(show_district_step.bind(parent,district,changed,runtime.production.delivery_points.duplicate()))



func wall_drawing_active() -> bool:
	return build_placement_mode and can_build_on_detail() and city_created and not settler_mode and build_select.item_count>0 and str(build_select.get_item_metadata(build_select.selected)) in ["palisade","stonewall","reinforced_wall","quay","breakwater"]

const HarborBuilder:=preload("res://scripts/harbor_builder.gd")
const MineGear:=preload("res://scripts/mine_gear.gd")
var harbor_hand:RefCounted

## Quays and breakwaters are drawn with the same drag as the town walls.
func harbor_lines() -> RefCounted:
	if harbor_hand==null:harbor_hand=HarborBuilder.new(self)
	return harbor_hand

func toggle_wall_shape() -> void:
	if harbor_lines().drawing():return
	wall_shape="curved" if wall_shape=="straight" else "straight"
	if not wall_stroke.is_empty():show_wall_preview(wall_points_rotated(wall_stroke))
	update_status("Wall shape: "+("kumer" if wall_shape=="curved" else "sirge")+" · drag on the map.")

func toggle_wall_interior() -> void:
	if harbor_lines().drawing():return
	wall_interior_flipped=not wall_interior_flipped
	if not wall_stroke.is_empty():show_wall_preview(wall_points_rotated(wall_stroke))
	else:update_building_preview(preview_cursor)
	update_status("Rampart's inner side away from the main hall." if wall_interior_flipped else "Rampart's inner side towards the main hall.")

func tower_era()->int:
	if not game.has("ages") or game.ages.is_empty():return 0
	var team:=int(current_build_context().get("team",0)) if game.has("cities") else 0
	return int(game.ages[clampi(team,0,game.ages.size()-1)])

func timber_size_active() -> bool:
	return build_placement_mode and can_build_on_detail() and city_created and not settler_mode and build_select.item_count>0 and str(build_select.get_item_metadata(build_select.selected)) in ["palisade","watchtower"]

func timber_size_label() -> String:
	if build_select.item_count>0 and build_select.get_item_metadata(build_select.selected)=="watchtower":return "Small" if tower_tier==FortProfile.TIMBER_SMALL else "Normal"
	return FortProfile.timber_tier_label(wall_tier)

func toggle_wall_tier() -> void:
	if not timber_size_active():return
	if build_select.get_item_metadata(build_select.selected)=="watchtower":
		tower_tier=2 if tower_tier==FortProfile.TIMBER_SMALL else FortProfile.TIMBER_SMALL
		preview_site_cache.clear();update_building_preview(preview_cursor)
		update_status(timber_size_label()+" wooden watchtower · choose a building spot.");return
	wall_tier=FortProfile.next_timber_tier(wall_tier)
	if not wall_stroke.is_empty():show_wall_preview(wall_points_rotated(wall_stroke))
	update_status(FortProfile.timber_tier_label(wall_tier)+" timber rampart · drag on the map.")

var wall_preview_segments := 0

func clear_wall_preview() -> void:
	wall_preview_segments = 0
	if is_instance_valid(wall_preview):wall_preview.queue_free()
	wall_preview=null

func fortification_neighbors(city:Dictionary) -> Array:
	if not city.has("id"):return city.economy.buildings
	for parent:Dictionary in game.cities:
		if int(parent.id)==int(city.id):return DistrictContexts.physical_buildings(parent,city)
	return city.economy.buildings

func refresh_neighbor_fortifications(city:Dictionary) -> void:
	var parent:Dictionary=game.cities[active_city_index]
	for ctx:Dictionary in DistrictContexts.contexts(parent):
		if is_same(ctx,city):continue
		var view:Node=visible_city_detail(ctx)
		if view!=null:view.sync_buildings(ctx,DetailView.Period.campaign_age(game,int(ctx.team)))

func wall_snap_buildings() -> Array:
	var center:Vector2i=selected if detail_inspection else player;var result:=[]
	for ctx: Dictionary in DistrictContexts.contexts(game.cities[active_city_index]):
		for building: Dictionary in ctx.economy.buildings:
			if building.type not in FortProfile.TYPES:continue
			var copy:=building.duplicate();copy.x=float(copy.x)+(int(ctx.c)-center.x)*225;copy.z=float(copy.z)+(int(ctx.r)-center.y)*195;result.append(copy)
	return result

func wall_points_rotated(points: Array) -> Array:
	# A drag follows the cursor; rotation only affects single-click pieces.
	if harbor_lines().drawing():return points
	return WallDraw.snap_ends(points,wall_snap_buildings())

const RaidBattle=preload("res://scripts/raid_battle.gd")
const RealmNews=preload("res://scripts/realm_news.gd")
const RemoteGathering=preload("res://scripts/remote_gathering.gd")
const SeaDefense=preload("res://scripts/coastal_fortifications.gd")

func wall_terrain_passable(x: float,z: float) -> bool:
	var center:Vector2i=selected if detail_inspection else player
	var dc:=floori((x+112.5)/225.0);var dr:=floori((z+97.5)/195.0);var tile:=center+Vector2i(dc,dr)
	if tile.x<0 or tile.y<0 or tile.x>=Grid.COLS or tile.y>=Grid.ROWS:return false
	var cell:Dictionary=grid[tile.y*Grid.COLS+tile.x]
	if not cell.land or cell.get("mountain",false):return false
	var owner:Variant=territory_allocation.get("territory",{}).get(DistrictContexts.key(tile))
	var parent: Dictionary=game.cities[active_city_index]
	if tile!=Vector2i(int(parent.c),int(parent.r)) and (owner==null or int(owner.id)!=int(parent.id)):return false
	var lx:=x-dc*225.0;var lz:=z-dr*195.0
	if detail_rendered_height(x,z)<=.2:
		if not is_coast(tile.x,tile.y):return false
		var ground:=func(px,pz):
			if floori((px+112.5)/225.)!=dc or floori((pz+97.5)/195.)!=dr:return -INF
			return detail_rendered_height(px,pz)
		if not SeaDefense.shallow(Vector2(x,z),ground):return false
	var heights:Array=detail_root.heights if dc==0 and dr==0 else detail_pick_heights.get(DistrictContexts.key(tile),[])
	if heights.is_empty():heights=DetailTerrainScript.tile_heights(grid,tile.x,tile.y);detail_pick_heights[DistrictContexts.key(tile)]=heights
	var river:=river_navigation_for(tile.x,tile.y,heights)
	return river==null or river.passable(lx,lz)

func single_wall_points(at: Vector2) -> Array:
	if harbor_lines().drawing():return [WallDraw.as_point(at)]
	var angle:=float(build_angle) if build_angle!=null else 0.0
	var half:=Vector2(cos(angle),-sin(angle))*WallDraw.SPACING/2.0
	return WallDraw.snap_ends([WallDraw.as_point(at-half),WallDraw.as_point(at+half)],wall_snap_buildings())

func update_wall_stroke(screen: Vector2) -> void:
	var p:Variant=detail_point(screen)
	if p==null:return
	var last:Dictionary=wall_stroke.back()
	if Vector2(last.x,last.z).distance_to(Vector2(p.x,p.z))<1.5:return
	wall_stroke.append({"x":float(p.x),"z":float(p.z)});show_wall_preview(wall_points_rotated(wall_stroke))

var wall_validation_cache: Dictionary={}

func plan_wall_placement(points: Array) -> Dictionary:
	var result:=WallDraw.plan(points,wall_shape,10,wall_terrain_passable)
	if result.has("error"):return result
	var parent:Dictionary=game.cities[active_city_index]
	var center:Vector2i=selected if detail_inspection else player
	var hall_at:=Vector2((int(parent.c)-center.x)*225.0,(int(parent.r)-center.y)*195.0)
	for building in parent.economy.buildings:
		if building.type=="hall" and float(building.get("hp",0))>0:
			hall_at+=Vector2(float(building.x),float(building.z))
			break
	for wall:Dictionary in result.segments:
		WallDraw.face_interior(wall,hall_at,wall_interior_flipped)
	return result

func show_wall_preview(points: Array) -> void:
	if harbor_lines().drawing():harbor_lines().preview(points);return
	clear_wall_preview()
	if points.size()<2:return
	var result:=plan_wall_placement(points)
	building_preview_error=str(result.get("error",""));wall_preview_segments=result.get("segments",[]).size()
	var type:String=build_select.get_item_metadata(build_select.selected)
	var key:=[points,type,wall_tier,wall_shape,wall_interior_flipped]
	if building_preview_error.is_empty():
		if wall_validation_cache.get("key")!=key or Time.get_ticks_msec()>int(wall_validation_cache.get("until",0)):
			wall_validation_cache={"key":key.duplicate(true),"until":Time.get_ticks_msec()+180,"result":place_wall_segments(type,result.segments,true)}
		building_preview_error=str(wall_validation_cache.result.get("error",""))
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(.85,.2,.16,.55) if not building_preview_error.is_empty() else Color(.45,.83,.5,.5)
	var preview_material:=ShaderMaterial.new()
	preview_material.shader=preload("res://scripts/curtain_preview.gdshader")
	preview_material.set_shader_parameter("tint",material.albedo_color)
	var preview_data:Array=[]
	var preview_nodes:Dictionary={}
	wall_preview=Node3D.new();detail_root.add_child(wall_preview)
	var age:=DetailView.Period.campaign_age(game,int(current_build_context().team))
	for segment:Dictionary in result.get("segments",[]):
		var wall:=segment.duplicate();wall.type=type;wall.woodFortTierV1757=wall_tier;wall.fortificationEra=age
		SeaDefense.wall(wall,detail_rendered_height)
		var model:=FortModels.create(wall,age)
		model.position=Vector3(wall.x,float(wall.get("baseY",detail_rendered_height(wall.x,wall.z)))+.08,wall.z);model.rotation.y=FortProfile.angle(wall)
		if model.has_meta("period_wall"):
			preview_nodes[preview_data.size()]=model
			preview_data.append(wall)
			tint_building_preview(model,preview_material)
		else:tint_building_preview(model,material)
		wall_preview.add_child(model)
	if not preview_nodes.is_empty():
		preload("res://scripts/curtain_joints.gd").solve(preview_data,preview_nodes,age)
	if result.get("segments",[]).is_empty():
		var line:=ImmediateMesh.new();line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,material)
		for p:Dictionary in points:line.surface_add_vertex(Vector3(p.x,detail_rendered_height(p.x,p.z)+.3,p.z))
		line.surface_end();var visual:=MeshInstance3D.new();visual.mesh=line;wall_preview.add_child(visual)
	if not building_preview_error.is_empty():update_status(building_preview_error,false)
	else:
		var size_label:=FortProfile.timber_tier_label(wall_tier)+" · " if type=="palisade" else ""
		update_status(size_label+"%d sections · %s · C shape · T height · R inner side · Esc finish"%[wall_preview_segments,BuildFeedback.cost_line(wall_cost(type,wall_preview_segments))],false)

func finish_wall_stroke(screen: Vector2) -> void:
	var p:Variant=detail_point(screen)
	if p!=null:wall_stroke.append({"x":float(p.x),"z":float(p.z)})
	var points:=wall_points_rotated(wall_stroke)
	if p!=null and drag_origin.distance_to(screen)<5.0 and WallDraw.clean(wall_stroke).size()<=2:
		points=single_wall_points(Vector2(p.x,p.z))
	if harbor_lines().drawing():
		wall_stroke=[]
		harbor_lines().finish(points)
		return
	var result:=plan_wall_placement(points);wall_stroke=[];clear_wall_preview()
	if result.has("error"):update_status(result.error);return
	var type:String=build_select.get_item_metadata(build_select.selected)
	var placement:=place_wall_segments(type,result.segments)
	if placement.has("error"):update_status(placement.error);return
	clear_building_preview();update_resources_status();update_status("Construction started: %d wall sections. Keep dragging · Esc finishes." % result.segments.size())


func wall_cost(type: String, count: int) -> Dictionary:
	var cost: Dictionary = BuildFeedback.cost_for(type).duplicate()
	if type == "palisade" and wall_tier == 2:
		cost.wood = 12
		cost.stone = 2
	for key in cost:cost[key] = float(cost[key]) * count
	return cost

func place_wall_segments(type: String,segments: Array,validate_only:=false) -> Dictionary:
	if segments.is_empty() or type not in ["palisade","stonewall","reinforced_wall"]:return {"error":"Choose the wall sections."}
	var parent:Dictionary=game.cities[active_city_index];var team:=int(parent.team);var all:=DistrictContexts.all_buildings(parent);var pending:=0
	for b in all:
		if not b.get("ready",false) and float(b.get("hp",0))>0:pending+=1
		elif b.get("wallUpgradeV184")!=null:pending+=1
	if pending+segments.size()>12:return {"error":"Not enough places in the build queue: %d free." % maxi(0,12-pending)}
	var definition: Dictionary = Economy.DATA.data.buildings[type]
	var cost := wall_cost(type, 1)
	var total_cost := wall_cost(type, segments.size())
	var missing := BuildFeedback.shortage(parent.economy.realms[team].resources, total_cost)
	if not missing.is_empty():return {"error":"Missing for the wall: " + BuildFeedback.format(missing)}
	var center:Vector2i=selected if detail_inspection else player;var prepared:=[];var additions:Dictionary={}
	for i in segments.size():
		var part:Dictionary=segments[i];var dc:=floori((float(part.x)+112.5)/225.0);var dr:=floori((float(part.z)+97.5)/195.0);var tile:=center+Vector2i(dc,dr)
		var plan_parent:Dictionary=parent
		if validate_only:
			plan_parent=parent.duplicate();plan_parent.districts=parent.get("districts",{}).duplicate()
		var ctx:Variant=district_context_at(plan_parent,tile,true)
		if ctx==null:return {"error":"Section %d lies outside the town area." % (i+1)}
		var rural:=district_county_rule(ctx,type)
		if not rural.is_empty():return {"error":"Section %d: %s" % [i+1,rural]}
		var rule:=CityRules.urban_rule(game,ctx,city_cell_data(ctx),type,is_coast(int(ctx.c),int(ctx.r)),city_has_river(ctx),district_buildings(ctx))
		if not rule.is_empty():return {"error":"Section %d: %s" % [i+1,rule]}
		var world_wall:Dictionary=part.duplicate(true);world_wall.type=type;world_wall.fortificationEra=DetailView.Period.campaign_age(game,team);world_wall.woodFortTierV1757=wall_tier if type=="palisade" else 1
		SeaDefense.wall(world_wall,detail_rendered_height)
		var terrain_error:=WallDraw.terrain_error(world_wall,wall_terrain_passable,func(x,z):return maxf(SeaDefense.PLINTH,detail_rendered_height(x,z)))
		if not terrain_error.is_empty():return {"error":"Section %d: %s" % [i+1,terrain_error]}
		var wall:Dictionary=world_wall.duplicate(true);wall.x=float(part.x)-dc*225.0;wall.z=float(part.z)-dr*195.0;wall.team=team;wall.hp=350;wall.ready=false;wall.progress=0;wall.parent=0;wall.timer=0
		wall.erase("from");wall.erase("to")
		var key:=DistrictContexts.key(tile)
		if not additions.has(key):additions[key]=[]
		var neighbors:Array=fortification_neighbors(ctx)
		for item:Dictionary in prepared:
			var copy:Dictionary=item.wall.duplicate();copy.x=float(copy.x)+(int(item.ctx.c)-int(ctx.c))*225;copy.z=float(copy.z)+(int(item.ctx.r)-int(ctx.r))*195;neighbors.append(copy)
		var footprint:Dictionary=LocalNav.clearance(wall)
		for b in neighbors:
			if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
			if WallDraw.crosses_gate(wall,b):return {"error":"Section %d would block the gate passage." % (i+1)}
			if WallDraw.end_join(wall,b) or (b.type in ["watchtower","stonetower"] and WallDraw.tower_joins(b,wall)):continue
			var other:Variant=LocalNav.clearance(b)
			if other!=null and WallDraw.overlaps_box(wall,Vector2(b.x,b.z),Vector2(other.rx,other.rz)):return {"error":"Section %d would overlap another structure." % (i+1)}
		var preview_nav:LocalNavigation=ensure_city_runtime(ctx).nav.clone_for_placement_probe()
		preview_nav.rebuild(neighbors,ctx.world.resources)
		if wall.has("seaFooting"):
			var shore_nav:=preview_nav.clone_for_placement_probe()
			shore_nav.rebuild(neighbors+[wall],ctx.world.resources)
			var hall:Variant=null
			for source:Dictionary in ctx.economy.buildings:
				if source.type=="hall" and not source.get("virtual",false):hall=LocalNav.door(source);break
			var shore:Variant=shore_nav.nearest(wall,10) if hall==null else shore_nav.nearest_reachable(hall,wall,10)
			if shore==null:return {"error":"Builders need access to the shore beside the wall."}
			wall.landEntry=shore
		if not preview_nav.preserves_access(wall,neighbors,ctx.world.get("workers",{}),ctx.economy.get("cargo",[])):
			return {"error":"Section %d would block a building's or worker's passage." % (i+1)}
		for resource in ctx.world.get("resources",[]):
			if resource.get("removed",false) or resource.kind in ["tree","berry","game","fish"]:continue
			if absf(float(resource.x)-float(wall.x))<float(footprint.rx)+4 and absf(float(resource.z)-float(wall.z))<float(footprint.rz)+4:return {"error":"Section %d would overlap a deposit." % (i+1)}
		additions[key].append(wall);prepared.append({"ctx":ctx,"wall":wall})
	if validate_only:return {"built":prepared.size()}
	for item in prepared:
		var ctx:Dictionary=item.ctx;var wall:Dictionary=item.wall
		Economy.spend_resources(parent.economy.realms[team].resources,cost);var materials:=0.0
		for amount in cost.values():materials+=float(amount)
		wall.materialsRemaining=materials;wall.materialsTotal=materials
		if type=="palisade" and wall_tier==2:wall.buildTimeV1757=24
		ctx.economy.buildings.append(wall);Builder.clear_footprint(ctx.world,wall)
	for key in additions:
		var first:Dictionary={}
		for item in prepared:
			if DistrictContexts.key(Vector2i(int(item.ctx.c),int(item.ctx.r)))==key:first=item.ctx;break
		if first.is_empty():continue
		var runtime:=ensure_city_runtime(first);runtime.nav.rebuild(first.economy.buildings,first.world.resources)
		var view:Node=visible_city_detail(first)
		if view!=null:view.sync_buildings(first,DetailView.Period.campaign_age(game,team));view.sync_removed_resources(first.world.resources,elapsed,first.economy.buildings)
	Labor.allocate(game,parent);return {"built":prepared.size()}

# Consume at most one pending legacy perimeter slice per live frame.
# Cities still receive their regular economy/placement ticks independently.
# One slice per frame at full speed. At a low frame rate the survey would fall
# behind the town clock, and builders would keep working from an outdated plan.
func advance_historic_wall_surveys(delta:float)->void:
	for _slice in clampi(roundi(delta*60.),1,6):advance_one_historic_wall_survey()

func advance_one_historic_wall_survey()->void:
	var chosen:Dictionary={}
	var job:Dictionary={}
	var runtime:Dictionary={}
	for city:Dictionary in game.get("cities",[]):
		var pending:Dictionary=city_runtimes.get(str(int(city.id)),{})
		var candidate:Variant=pending.get("historicWallSurvey")
		if not candidate is Dictionary:continue
		if job.is_empty() or float(candidate.start)<float(job.start):chosen=city;job=candidate;runtime=pending
	if job.is_empty():return
	# The survey runs over many frames. Keep its terrain samples while the job,
	# the terrain and the territory stay the same.
	var terrain_key:=[job.get("start"),int(chosen.id),int(game.get("terrainRevision",0)),int(game.get("crossingRevision",0)),territory_stamp]
	if not is_same(runtime.get("historicWallTerrainJob"),job) or runtime.get("historicWallTerrainKey")!=terrain_key:
		runtime.historicWallTerrainJob=job
		runtime.historicWallTerrainKey=terrain_key
		runtime.historicWallTerrain={}
	var terrain_cache:Dictionary=runtime.historicWallTerrain
	var global_terrain=func(parent,x,z):return ai_defense_terrain(parent,x,z,terrain_cache)
	var context_for=func(parent,tile):return district_context_at(parent,tile,true)
	var result:=AIStoneDefenses.advance_repair_survey(game,chosen,job,context_for,ensure_city_runtime,global_terrain)
	if result==0:return
	runtime.erase("historicWallSurvey")
	runtime.erase("historicWallTerrain");runtime.erase("historicWallTerrainJob");runtime.erase("historicWallTerrainKey")
	runtime.historicWallSurveyResult=result

# The same city-relative plan can span any owned nearby detail tile.
func ai_defense_terrain(city: Dictionary,x: float,z: float,cache: Dictionary) -> Dictionary:
	Aside.breathe()
	var dc:=floori((x+112.5)/225.0);var dr:=floori((z+97.5)/195.0);var c:=int(city.c)+dc;var r:=int(city.r)+dr
	if c<0 or r<0 or c>=Grid.COLS or r>=Grid.ROWS:return {"passable":false,"kind":"edge","height":0.0}
	var key:=Vector2i(c,r);var data:Variant=cache.get(key)
	if data==null:
		var cell:Dictionary=grid[r*Grid.COLS+c];var owner:Variant=territory_allocation.get("territory",{}).get(str(c)+":"+str(r))
		var owned:=dc==0 and dr==0 or (owner is Dictionary and int(owner.id)==int(city.id))
		var heights:Array=DetailTerrainScript.tile_heights(grid,c,r);var river:Variant=river_navigation_for(c,r,heights)
		data={"cell":cell,"owned":owned,"heights":heights,"visual":detail_visual_for(c,r),"river":river};cache[key]=data
	if not data.has("visual"):data.visual=detail_visual_for(c,r)
	var lx:=x-dc*225.0;var lz:=z-dr*195.0
	var coarse_height:=DetailTerrainScript.detail_height(data.heights,lx,lz)
	var visible_height:=DetailTerrainScript.visual_sample(data.visual,lx,lz).z
	var height:float
	if data.has("renderedGrid"):
		height=DetailTerrainScript.rendered_height_on_grid(data.renderedGrid,lx,lz)
	else:
		# Calls sharing a short-lived terrain survey also share triangle corners.
		# Once the survey is busy enough, reuse the exact rendered mesh heights.
		var queries:=int(data.get("renderedQueries",0))+1
		data.renderedQueries=queries
		if queries>=96 and data.visual.size()==17*17:
			data.renderedGrid=DetailTerrainScript.rendered_height_grid(data.visual)
			height=DetailTerrainScript.rendered_height_on_grid(data.renderedGrid,lx,lz)
		else:height=DetailTerrainScript.visual_rendered_height(data.heights,data.visual,lx,lz)
	var point:=Grid.center(c,r)+Vector2(lx/4.5,lz/3.9)
	var kind:="mountain" if data.cell.get("mountain",false) else "water" if coarse_height<=0.2 or visible_height<=0.05 else "cliff" if cliff_ground.blocks(point) else "river" if data.river!=null and not data.river.passable(lx,lz) else ""
	return {"passable":data.owned and kind.is_empty(),"kind":kind,"height":height}

func ai_outer_preview(city:Dictionary,slot:Dictionary,cache:Dictionary)->bool:
	var team:=int(city.team);var dc:=floori((float(slot.x)+112.5)/225.0);var dr:=floori((float(slot.z)+97.5)/195.0)
	var ctx:Variant=district_context_at(city,Vector2i(int(city.c)+dc,int(city.r)+dr),true)
	if not ctx is Dictionary:return outer_preview_reject("territory")
	var type:=str(slot.get("type",""));var local:Dictionary=slot.duplicate(true);local.x=float(slot.x)-dc*225.0;local.z=float(slot.z)-dr*195.0;local.team=team;local.hp=350
	var rule:=CityRules.urban_rule(game,ctx,city_cell_data(ctx),type,is_coast(int(ctx.c),int(ctx.r)),city_has_river(ctx),DistrictContexts.all_buildings(city),{"outerRingV184":true})
	if not rule.is_empty():return outer_preview_reject("rule:"+rule)
	var global_pass=func(x,z):return ai_defense_terrain(city,x,z,cache).passable
	var global_height=func(x,z):return ai_defense_terrain(city,x,z,cache).height
	if type in ["palisade","stonewall","reinforced_wall"] and not WallDraw.terrain_error(slot,global_pass,global_height).is_empty():return outer_preview_reject("terrain")
	var nav:LocalNavigation=ensure_city_runtime(ctx).nav
	var local_pass=func(x,z):return global_pass.call(x+dc*225.0,z+dr*195.0)
	if AIStoneDefenses.blocked(local,ctx.economy.buildings,nav,local_pass) or AIStoneDefenses.deposit_blocked(local,ctx.world):return outer_preview_reject("obstacle")
	var passable=func(x,z,_team):return local_pass.call(x,z)
	var result:=AIStoneDefenses.suburb_site(city,ctx,local,passable)
	return outer_preview_reject("build:"+str(result.error)) if result.has("error") else true

func outer_preview_reject(reason:String)->bool:
	outer_survey_debug[reason]=int(outer_survey_debug.get(reason,0))+1
	return false

func ai_outer_survey_stamp(city:Dictionary)->int:
	var records:=[game.get("terrainRevision",0),game.get("crossingRevision",0),city.get("radius",1)]
	for ctx in DistrictContexts.contexts(city):
		for b:Dictionary in ctx.economy.buildings:
			if b.type not in FortProfile.TYPES or not b.get("ready",false) or float(b.get("hp",0))<=0 or b.get("virtual",false):continue
			records.append([ctx.c,ctx.r,b.x,b.z,FortProfile.angle(b),FortProfile.span(b),b.type in FortProfile.GATES,b.get("disabled",false)])
	return hash(records)

func ai_outer_survey_step(city:Dictionary) -> void:
	var key:=str(int(city.id));var job:Variant=outer_ring_surveys.get(key)
	if job==null:
		if not AIStoneDefenses.outer_survey_eligible(game,city):return
		var cache:Dictionary={};var samples:Dictionary={}
		var sample=func(x,z):
			var p:=Vector2(x,z)
			if not samples.has(p):
				if samples.size()>=200000:samples.clear()
				samples[p]=ai_defense_terrain(city,x,z,cache)
			return samples[p]
		var kind=func(x,z):return sample.call(x,z).kind
		var passable=func(x,z):return sample.call(x,z).passable
		var preview=func(slot):return ai_outer_preview(city,slot,cache)
		var maritime:=false
		for ctx in DistrictContexts.contexts(city):
			if is_coast(int(ctx.c),int(ctx.r)):maritime=true;break
		var survey:=OuterRingSurvey.new()
		if not survey.begin(city,kind,passable,preview,maritime):return
		survey.gate_roads=AIRoadGates.traffic_buckets(AIRoadGates.traffic(game,city,ensure_city_runtime,13.))
		city.nextOuterSurveyV184=float(game.time)+600
		job={"survey":survey,"stamp":ai_outer_survey_stamp(city),"team":int(city.team),"preview":preview,"nextGeometryCheck":float(game.time)+30.}
		outer_ring_surveys[key]=job
	if city.get("outerRingV184") is Dictionary or int(city.team)!=int(job.team):
		outer_ring_surveys.erase(key)
		return
	# Two survey steps per town update. A fixed count rather than a clock, so
	# the survey ends at the same moment on any computer.
	var result:Dictionary=job.survey.advance()
	if not result.done:result=job.survey.advance()
	# The survey spans many frames. Recheck the old wall periodically and
	# always before committing. Ordinary construction can continue meanwhile.
	if result.done or float(game.time)>=float(job.nextGeometryCheck):
		if int(job.stamp)!=ai_outer_survey_stamp(city):
			outer_ring_surveys.erase(key)
			city.nextOuterSurveyV184=float(game.time)+15.
			return
		job.nextGeometryCheck=float(game.time)+30.
	if not result.done:return
	outer_ring_surveys.erase(key)
	if result.plan is Dictionary and result.plan.slots.all(job.preview):
		city.outerRingV184=result.plan;city.outerRingSurveyFailuresV188=0
		city.outerRingDiagnosticV184={"reason":"surveyed","total":result.plan.slots.size(),"at":game.time}
	else:
		city.outerRingSurveyFailuresV188=int(city.get("outerRingSurveyFailuresV188",0))+1
		city.outerRingDiagnosticV184={"reason":"no-viable-outer-site","failures":city.outerRingSurveyFailuresV188,"at":game.time}

func ai_natural_defense(city: Dictionary,runtime: Dictionary,reserve_only:=false) -> Variant:
	var cache:Dictionary={};var center_key:=Vector2i(int(city.c),int(city.r))
	cache[center_key]={"cell":grid[int(city.r)*Grid.COLS+int(city.c)],"owned":true,"heights":runtime.heights,"river":river_navigation_for(int(city.c),int(city.r),runtime.heights)}
	var passable=func(x,z):return ai_defense_terrain(city,x,z,cache).passable
	var feature=func(x,z):return ai_defense_terrain(city,x,z,cache).kind
	var height=func(x,z):return ai_defense_terrain(city,x,z,cache).height
	var buildings:=[]
	for ctx in DistrictContexts.contexts(city):
		for b in ctx.economy.buildings:
			if b.get("virtual",false):continue
			var local:Dictionary=b.duplicate();local.x=float(b.x)+(int(ctx.c)-int(city.c))*225.0;local.z=float(b.z)+(int(ctx.r)-int(city.r))*195.0;buildings.append(local)
	var roads:=AIRoadGates.traffic(game,city,ensure_city_runtime);var seed:=int(game.seed)+int(city.id)*19
	# Survey the occupied quarter before attempting a wider terrain bypass.
	var allowances:Array=[0.] if reserve_only else [0.,4.,8.,16.]
	for extra:float in allowances:
		for variation in [0,37,91,167]:
			var plan:Variant=TerrainDefense.plan(city,buildings,seed+variation,passable,feature,height,AIStoneDefenses.crosses,roads,extra,"palisade",extra<20.)
			if plan is Dictionary:return plan
	return null

# A municipal rental house can be supplied from the town by district
# builders even before local families have a warehouse of their own.
func plan_district_home(parent:Dictionary)->bool:
	var team:=int(parent.team)
	if team<=0 or float(parent.get("nextDistrictHome",0))>float(game.time):return false
	parent.nextDistrictHome=float(game.time)+45.
	var realm:Dictionary=parent.economy.realms[team]
	if realm.get("foodShortage",false) or realm.get("waterShortage",false):return false
	if not parent.get("villagePlan",false) and ResidentialGrowth.defer_extra_homes(parent):return false
	var sites:=AIRural.settlement_sites(parent,territory_allocation.get("territory",{}))
	if sites.is_empty():return false
	for site:Dictionary in sites:
		var ctx:Dictionary=site.ctx
		if float(ctx.get("homeSurveyRetry",0.))>float(game.time):continue
		if not city_build_error(ctx,"house").is_empty():continue
		if district_land_path(parent,ctx,team,parent)==null:continue
		var runtime:=ensure_city_runtime(ctx)
		if place_ai_building(ctx,runtime,"house",parent,false,14):
			ctx.erase("homeSurveyRetry")
			parent.nextDistrictHome=float(game.time)+(18. if parent.get("villagePlan",false) else 60.)
			return true
		# Survey just one street per planning cycle. Allow a different
		# workplace to be considered while this survey is cooling down.
		ctx.homeSurveyRetry=float(game.time)+180.
		return false
	return false

# Establish one productive outpost at a time. The ordinary district
# builders still have to deliver materials and finish both homes.
func plan_village_workplace(parent:Dictionary)->bool:
	var team:=int(parent.team)
	if team<=0 or float(parent.get("nextVillageSurvey",0.))>float(game.time):return false
	parent.nextVillageSurvey=float(game.time)+30.
	var realm:Dictionary=parent.economy.realms[team]
	if realm.pop<9 or realm.get("foodShortage",false) or realm.get("waterShortage",false):return false
	var villages:=0
	var outposts:=0
	var production:={}
	var recover:Array[Vector2i]=[]
	for ctx:Dictionary in parent.get("districts",{}).values():
		if not AIRural.rural_tile(parent,ctx):continue
		if territory_allocation.territory.get(DistrictContexts.key(Vector2i(ctx.c,ctx.r)),{}).get("id")!=parent.id:continue
		var viable:=false
		for b:Dictionary in ctx.economy.buildings:
			if AIRural.active_site(ctx,b) or AIRural.committed_site(ctx,b):
				viable=true
				production[b.type]=int(production.get(b.type,0))+1
		if not viable:
			# Briefly idle workshops should not trigger another paid order.
			if AIRural.recoverable(ctx) and game.time-float(ctx.get("village",{}).get("idleSince",-300.))>=120.:
				recover.append(Vector2i(ctx.c-parent.c,ctx.r-parent.r))
			continue
		if not AIRural.village_kind(parent,ctx).is_empty():villages+=1
		elif float(ctx.get("homeSurveyRetry",0.))<=float(game.time):outposts+=1
	var goal:=AIRural.village_goal(realm.pop,game.ages[team])
	if parent.get("nationalFocus","")=="farms" and realm.pop>=22.:goal+=1
	parent.villageGoal=goal
	parent.villagePlan=villages<goal
	if parent.get("besieged",false):return false
	var recovery_only:=villages+outposts>=goal or outposts>=2
	if recovery_only and recover.is_empty():return false
	var stock:Dictionary=realm.resources
	var types:=["lumber","farm","fisher","quarry","hunter"]
	if int(game.ages[team])>0:types=["coppermine","tinmine","mine"]+types
	var preference:Dictionary={"food":["farm","fisher","hunter"],"timber":["lumber"],"industry":["coppermine","tinmine","mine","quarry"],"port":["fisher","lumber"],"craft":["claypit","lumber"]}
	var rural_focus:String={"farms":"food","industry":"industry","sea":"port"}.get(parent.get("nationalFocus",""),parent.get("economicRole",""))
	var specialty:Array=preference.get(rural_focus,[])
	if "claypit" in specialty:types.append("claypit")
	var priorities:={}
	for kind:String in types:
		var material:String=AIRural.SITES[kind]
		var shortage:=float(parent.get("transitionReserve",{}).get(material,0))>float(stock.get(material,0))
		var first_supply:=kind=="lumber" and not production.has("lumber") and float(stock.get("wood",0))<50.
		priorities[kind]=int(production.get(kind,0))*3-(2 if kind in specialty else 0)-(4 if shortage or first_supply else 0)
	types.sort_custom(func(a,b):return priorities[a]<priorities[b])
	# Short cart routes first, including diagonal sites and modest detours.
	var offsets:Array[Vector2i]=[]
	for x in range(-3,4):
		for y in range(-3,4):
			if maxi(absi(x),absi(y))>=2 and absi(x)+absi(y)<=4:offsets.append(Vector2i(x,y))
	# Once the first two hamlets are secure, reserve a road to a future
	# market centre without relaxing the ordinary settler spacing rule.
	var distant:bool=villages>=2 and not parent.get("districts",{}).values().any(func(v):return v.has("village") and maxi(absi(int(v.c-parent.c)),absi(int(v.r-parent.r)))>=3)
	var rank:=func(offset:Vector2i):return offset.length_squared()-(9 if distant and maxi(absi(offset.x),absi(offset.y))>=3 else 0)
	offsets.sort_custom(func(a,b):return rank.call(a)<rank.call(b))
	# Retain the normal expansion cap. A community that has already
	# paid for its homes may replace a closed business even at that cap.
	var candidates:Array=recover if recovery_only else recover+offsets
	for offset:Vector2i in candidates:
		var at:=Vector2i(parent.c,parent.r)+offset
		if territory_allocation.territory.get(DistrictContexts.key(at),{}).get("id")!=parent.id:continue
		var tile:={"c":at.x,"r":at.y}
		var cell:=city_cell_data(tile)
		if not cell.land or cell.mountain:continue
		var route:Variant=district_land_path(parent,tile,team,parent)
		if route==null or route.size()>absi(offset.x)+absi(offset.y)+2:continue
		for kind:String in types:
			if not cell.deposits.get(AIRural.SITES[kind],false) or not Economy.can_afford(stock,Economy.DATA.data.buildings[kind].cost):continue
			var ctx:Variant=district_context_at(parent,at,true)
			if ctx==null:break
			if offset in recover:
				if ctx.economy.buildings.any(func(b):return b.type==kind and b.hp>0):continue
			elif ctx.economy.buildings.any(func(b):return not b.get("virtual",false) and b.hp>0):break
			if not city_build_error(ctx,kind).is_empty():continue
			if place_ai_building(ctx,ensure_city_runtime(ctx),kind,parent,false,24):
				ctx.villageWork=true
				return true
	return false

func support_village(parent:Dictionary)->bool:
	var team:=int(parent.team)
	if team<=0 or parent.get("besieged",false) or float(game.time)<float(parent.get("serviceReviewAt",0)):return false
	parent.serviceReviewAt=float(game.time)+120.
	var realm:Dictionary=parent.economy.realms[team]
	if float(realm.pop)<20. or realm.get("needsShortage",false):return false
	var stock:Dictionary=realm.resources
	if float(stock.get("wood",0))<45. or CityNeeds.food_total(stock)<float(realm.pop)*Economy.MEAL*4.:return false
	var candidates:Array=parent.get("districts",{}).values()
	var priority:=func(v:Dictionary):
		var village:Dictionary=v.get("village",{})
		if not village.get("guarded",false) and preload("res://scripts/mythic_frontier.gd").disrupted(v,team,game.time):return -1
		if village.get("kind","")=="Market town" and not village.get("guarded",false):return 0
		if not village.is_empty() and maxi(absi(int(v.c-parent.c)),absi(int(v.r-parent.r)))>=3 and not AIRural.has_post(v):return 1
		return 2
	candidates.sort_custom(func(a,b):return priority.call(a)<priority.call(b))
	for ctx:Dictionary in candidates:
		var key:=DistrictContexts.key(Vector2i(ctx.c,ctx.r))
		if territory_allocation.territory.get(key,{}).get("id")!=parent.id or AIRural.active_village(parent,ctx).is_empty():continue
		for kind:String in AIRural.service_choices(ctx,stock,realm.pop,game.ages[team],game.time):
			if not city_build_error(ctx,kind).is_empty():continue
			var cost:Dictionary=Economy.DATA.data.buildings[kind].cost
			if not Economy.can_afford(stock,cost) or float(stock.wood)-float(cost.get("wood",0))<25.:continue
			if district_land_path(parent,ctx,team,parent)==null:continue
			if float(ctx.get("nextServiceSite",0.))>float(game.time):continue
			if place_ai_building(ctx,ensure_city_runtime(ctx),kind,parent,false,16):return true
			ctx.nextServiceSite=float(game.time)+360.
			return false
	return false

func plan_ai_rural(parent: Dictionary) -> void:
	var team:=int(parent.team);var all:=DistrictContexts.all_buildings(parent);var pending:=0
	for b in all:
		if float(b.get("hp",0))>0 and not b.get("ready",false):pending+=1
	if pending<5 and BridgeRules.plan_infrastructure(self,parent):return
	if pending<5 and support_village(parent):return
	if pending<8 and plan_district_home(parent):return
	if pending<6 and plan_village_workplace(parent):return
	# Works in progress elsewhere must not keep a realm from its first copper, tin and iron.
	var metal:=AIRural.missing_metal(game,parent)
	var metal_only:=pending>=2
	if metal_only and (metal.is_empty() or pending>=6):return
	var needed:=AIRural.useful(game,parent)
	var types: Array=["dock","harbor","hunter","well","quarry","lumber","coppermine","tinmine","farm","fisher","claypit","mine","oilwell"]
	for type in CityRules.DATA.data.good_buildings:
		if CityRules.DATA.data.good_buildings[type].get("deposit")!=null:types.append(type)
	if not metal.is_empty():
		types=metal if metal_only else metal+types.filter(func(type):return type not in metal)
		for type:String in metal:needed[type]=true
	var tiles:=[]
	for key in territory_allocation.get("territory",{}):
		var owner:Dictionary=territory_allocation.territory[key]
		if int(owner.id)!=int(parent.id):continue
		var parts:=str(key).split(":")
		if parts.size()!=2:continue
		var c:=int(parts[0]);var r:=int(parts[1])
		if c==int(parent.c) and r==int(parent.r):continue
		var occupied:=false
		for other in game.cities:
			if int(other.c)==c and int(other.r)==r:occupied=true;break
		if not occupied:tiles.append({"c":c,"r":r,"distance":absi(c-int(parent.c))+absi(r-int(parent.r)),"order":tiles.size()})
	tiles.sort_custom(func(a,b):return a.order<b.order if a.distance==b.distance else a.distance<b.distance)
	var stock:Dictionary=parent.economy.realms[team].resources
	var offered:Dictionary={}
	for ctx:Dictionary in DistrictContexts.contexts(parent):
		for lot:Dictionary in ctx.get("landOffers",[]):offered[lot.type]=true
	for type in types:
		if offered.has(type):continue
		if not needed.has(type) or not Economy.DATA.data.buildings.has(type) or not Economy.can_afford(stock,Economy.DATA.data.buildings[type].cost):continue
		var exists:=false
		for b in all:
			if b.type==type and float(b.get("hp",0))>0 and not b.get("disabled",false) and not AIRural.exhausted(parent,b):exists=true;break
		if exists:continue
		var deposit:String="coast" if type in ["dock","harbor"] else AIRural.SITES.get(type,CityRules.DATA.data.good_buildings.get(type,{}).get("deposit",""))
		var center:=city_cell_data(parent);var local_deposit:bool=is_coast(int(parent.c),int(parent.r)) if deposit=="coast" else bool(center.get("deposits",{}).get(deposit,false))
		var waterfront:bool=type in ["dock","harbor"]
		if waterfront and float(parent.get(type+"SurveyAfter",0.))>float(game.time):continue
		var river_only:bool=type=="dock" and "shipbuilding" not in game.research[team].known
		if type=="dock":
			local_deposit=(local_deposit and not river_only) or Naval.river_landing(grid,Vector2i(parent.c,parent.r))
		if local_deposit and CityRules.urban_rule(game,parent,center,type,is_coast(int(parent.c),int(parent.r)),city_has_river(parent),all).is_empty():
			if place_ai_building(parent,ensure_city_runtime(parent),type,parent,true,24):continue
		var opportunities:=tiles
		if waterfront:
			if not Economy.requirement({"buildings":all},team,type).is_empty():continue
			parent[type+"SurveyAfter"]=float(game.time)+90.
			# Test only a bounded number of new district meshes per planning turn.
			# Existing landings / fishing villages already have a supply route.
			var near_water:=[]
			var undeveloped:=[]
			var lake:=[]
			if sea_basins.size()!=grid.size():sea_basins=Naval.basin_sizes(grid)
			for candidate:Dictionary in tiles:
				var at_coast:=Vector2i(candidate.c,candidate.r)
				var retry:=Vector3i(at_coast.x,at_coast.y,1 if type=="harbor" else 0)
				if float(failed_shore_surveys.get(retry,0.))>float(game.time):continue
				if river_only or not is_coast(at_coast.x,at_coast.y):
					if type=="dock" and Naval.river_landing(grid,at_coast):undeveloped.append(candidate)
					continue
				if Naval.basin_at(sea_basins,at_coast)<32:
					lake.append(candidate)
					continue
				var existing:Variant=DistrictContexts.existing(parent,at_coast)
				if existing is Dictionary and existing.economy.buildings.any(func(b):return b.type in ["dock","fisher"] and b.hp>0):
					near_water.append(candidate)
				else:undeveloped.append(candidate)
			opportunities=near_water+undeveloped+lake
			if opportunities.is_empty():continue
			# Failed sites have individual retry times. Always start with the
			# closest supplied shore, even when the candidate set changes.
			parent.erase(type+"SurveyIndex")
		var tested:=0
		for tile in opportunities:
			if waterfront and tested>=2:break
			var cell:=city_cell_data(tile)
			if not cell.land or cell.get("mountain",false):continue
			var coastal:=is_coast(int(tile.c),int(tile.r))
			if deposit=="coast":
				if not coastal and not (type=="dock" and Naval.river_landing(grid,Vector2i(tile.c,tile.r))):continue
			elif not cell.get("deposits",{}).get(deposit,false):continue
			var at:=Vector2i(int(tile.c),int(tile.r))
			var ctx:Variant=DistrictContexts.existing(parent,at)
			var rule_context: Dictionary=ctx if ctx is Dictionary else parent
			if not CityRules.urban_rule(game,rule_context,cell,type,coastal,city_has_river(tile),all).is_empty():continue
			var duplicate:=false;var local_count:=0
			if ctx is Dictionary:
				for b in ctx.economy.buildings:
					if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
					local_count+=1
					if b.type==type:duplicate=true
			if duplicate:continue
			var urban:Dictionary=territory_allocation.get("urban",{}).get(str(int(parent.id)),{})
			if type=="farm" and not urban.has(DistrictContexts.key(at)) and local_count>=2:continue
			# Long supply routes should not tie up the founding crews.
			if AIRural.defer_distant(parent,tile,type,int(game.ages[team])):continue
			if district_land_path(parent,tile,team,parent)==null:continue
			tested+=1
			if waterfront:
				if not place_waterfront(parent,at,type):continue
			else:
				if ctx==null:ctx=district_context_at(parent,at,true)
				if ctx==null:continue
				var offer_only:bool=LandMarket.should_offer(type,all.size(),all.any(func(b):return b.type==type and float(b.get("hp",0))>0))
				if not place_ai_building(ctx,ensure_city_runtime(ctx),type,parent,false,0,-1,false,null,{},offer_only):continue
			pending+=1
			if metal_only:return
			all=DistrictContexts.all_buildings(parent)
			break
		if pending>=2:break

# A town can exploit a coast inside its county even when its center is inland.
func ai_has_coastal_county(team: int) -> bool:
	for city in game.cities:
		if int(city.team)==team and is_coast(int(city.c),int(city.r)):return true
	for key in territory_allocation.get("territory",{}):
		var owner:Dictionary=territory_allocation.territory[key]
		if int(owner.team)!=team:continue
		var parts:=str(key).split(":")
		if parts.size()!=2:continue
		var c:=int(parts[0]);var r:=int(parts[1])
		if c>=0 and r>=0 and c<Grid.COLS and r<Grid.ROWS and grid[r*Grid.COLS+c].land and is_coast(c,r):return true
	return false

func initialize_ai_defense_reserve(city: Dictionary) -> void:
	if int(city.team)<=0 or int(game.ages[int(city.team)])>=5 or city.has("stoneDefenseReserveV168"):return
	var runtime:=ensure_city_runtime(city)
	var result:Variant=AIStoneDefenses.reserve(game,city,runtime,func():return ai_natural_defense(city,runtime,true))
	if result is Dictionary:city.stoneDefenseReserveV168=result

func drawing_custom_plot()->bool:
	return build_placement_mode and can_build_on_detail() and offer_draft.get("drawOutline",false)

func add_custom_plot_corner(at:Vector2)->void:
	if not DetailTerrainScript.contains_local(at):
		update_status(tr("Keep this plot within the open map tile."));return
	if custom_plot_vertices.size()>=32:
		update_status(tr("Finish the plot or undo the last corner."));return
	if custom_plot_vertices.has(at):return
	custom_plot_vertices.append(at)
	draw_custom_plot()

func draw_custom_plot(cursor:Variant=null)->void:
	if not is_instance_valid(detail_root):return
	var key:=[hash(custom_plot_vertices),cursor,zoom]
	if is_instance_valid(custom_plot_line) and key==custom_plot_draw_key:return
	custom_plot_draw_key=key
	if custom_plot_vertices.is_empty():
		if is_instance_valid(custom_plot_line):custom_plot_line.hide()
		return
	var points:=custom_plot_vertices.duplicate()
	if cursor is Vector2 and cursor!=points[-1]:points.append(cursor)
	if points.size()>2:points.append(points[0])
	if not is_instance_valid(custom_plot_line):
		custom_plot_line=MeshInstance3D.new()
		var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color("137a88")
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.no_depth_test=true
		custom_plot_line.material_override=material
		custom_plot_line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail_root.add_child(custom_plot_line)
	var line:=ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var width:=clampf(zoom*.008,.18,.65)
	var quad:=func(a:Vector2,b:Vector2,c:Vector2,d:Vector2):
		for at:Vector2 in [a,b,c,a,c,d]:
			line.surface_add_vertex(Vector3(at.x,detail_rendered_height(at.x,at.y)+.35,at.y))
	for i in range(points.size()-1):
		var from:=points[i];var to:=points[i+1]
		var edge:=to-from;var tangent:=edge.normalized().orthogonal()*width
		var segments:=maxi(1,ceili(edge.length()/3.))
		for j in segments:
			var a:=from.lerp(to,float(j)/segments)
			var b:=from.lerp(to,float(j+1)/segments)
			quad.call(a-tangent,b-tangent,b+tangent,a+tangent)
	for corner:Vector2 in custom_plot_vertices:
		var radius:=width*2.15
		quad.call(corner-Vector2(radius,radius),corner+Vector2(radius,-radius),corner+Vector2(radius,radius),corner+Vector2(-radius,radius))
	line.surface_end();custom_plot_line.mesh=line;custom_plot_line.show()

func finish_custom_plot()->void:
	var lot:=LandMarket.drawn_home_lot(custom_plot_vertices)
	if lot.is_empty():
		update_status(tr("Draw a plot with at least three corners and no crossing sides."));return
	var draft:=offer_draft
	offer_draft=lot;build_position=Vector2(lot.x,lot.z);build_angle=lot.angle
	publish_offer(current_build_context())
	if build_placement_mode:offer_draft=draft

func surveyed_offer(city:Dictionary,lot:Dictionary)->Dictionary:
	if lot.type!="house" or lot.has("outline"):return lot
	var runtime:=ensure_city_runtime(city)
	return LandMarket.fit_home_offer(lot,fortification_neighbors(city),city.get("landOffers",[]),int(game.ages[city.team]),runtime.nav,func(x,z):return build_ground(runtime,x,z))

func preview_offer(at: Vector2) -> void:
	var city:=current_build_context()
	if city.is_empty():return
	var pose := [at,build_angle,city.c,city.r,game.ages[city.team],city.get("landRevision",0),ensure_city_runtime(city).nav.revision,offer_draft.duplicate()]
	if is_instance_valid(building_preview) and building_preview.get_meta("offerPose",[]) == pose:return
	clear_building_preview()
	var lot := offer_draft.merged({"x":at.x,"z":at.y,"angle":float(build_angle) if build_angle!=null else 0.},true)
	var fitted:=surveyed_offer(city,lot)
	if not fitted.is_empty():lot=fitted
	building_preview = MeshInstance3D.new()
	building_preview.mesh = DetailView.FieldTerrain.surface(LandMarket.polygon(lot),detail_root.display_height,.14)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(.9,.72,.24,.46) if not fitted.is_empty() else Color(.92,.24,.14,.5)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	building_preview.material_override = mat
	building_preview.set_meta("offerPose",pose)
	detail_root.add_child(building_preview)

func publish_offer(city: Dictionary) -> void:
	var lot := offer_draft.merged({"x":build_position.x,"z":build_position.y,"angle":float(build_angle) if build_angle!=null else 0.,"interest":0.})
	lot=surveyed_offer(city,lot)
	if lot.is_empty():
		update_status(tr("Leave space for a house and a path to the street."))
		return
	var boundary := LandMarket.polygon(lot)
	var runtime := ensure_city_runtime(city)
	var reason := city_build_error(city,lot.type)
	if MineralSites.TYPES.has(lot.type):
		var deposit := MineralSites.placement(city.world,lot.type,lot,city.economy.buildings)
		if deposit.has("error"):reason=deposit.error
	if LandMarket.intersects_offers(city,boundary):reason="The plots overlap."
	if PublicSpaces.conflicts(city,boundary):reason=tr(PublicSpaces.KEEP_CLEAR)
	if not runtime.nav.preserves_tower_paths(boundary,city.economy.buildings):reason="The plot would block the public road to the tower door."
	if preload("res://scripts/fortress_frontage.gd").blocks_passage(boundary,fortification_neighbors(city)):reason="Keep the gate, tower door and wall stairs clear."
	for point in boundary:
		if not build_ground(runtime,point.x,point.y):reason="The whole plot must fit on dry land."
	for building: Dictionary in fortification_neighbors(city):
		if building.get("virtual",false) or float(building.get("hp",0))<=0:continue
		if not Geometry2D.intersect_polygons(boundary,LandMarket.footprint(building,int(game.ages[city.team]))).is_empty():
			reason="The plot overlaps an existing structure."
			break
	if not reason.is_empty():
		update_status(reason)
		return
	if not city.has("landOffers"):city.landOffers=[]
	city.landOffers.append(lot)
	city.landRevision=int(city.get("landRevision",0))+1
	cancel_build_placement()
	update_status("The plot is on offer. You can see interest in the town overview.")

func review_land_offers(parent: Dictionary) -> void:
	var housing:=preload("res://scripts/housing_rules.gd")
	if float(game.time)<float(parent.get("nextLandReview",0)):return
	housing.withdraw_disabled_auto_plots(parent)
	var last:=float(parent.get("nextLandReview",game.time))-25.
	parent.nextLandReview=float(game.time)+25.
	ResidentialGrowth.build_after_work(self,parent,clampf(float(game.time)-last,0.,30.))
	preload("res://scripts/town_clearance.gd").clear(game,parent,func():
		var cleared_runtime:=ensure_city_runtime(parent)
		cleared_runtime.nav.rebuild(parent.economy.buildings,parent.world.resources))
	if int(parent.team)>0 and int(game.ages[parent.team])>=1:
		var boundary:=Expansion.outline(parent)
		if boundary.size()>=3:Expansion.occupancy(parent,boundary,ensure_city_runtime(parent).nav)
	var defer_extra_homes:=ResidentialGrowth.defer_extra_homes(parent)
	if not defer_extra_homes:ResidentialGrowth.offer(self,parent)
	# Offer eligibility needs the ring shapes, not a census of buildings and suppliers.
	var age:=int(game.ages[int(parent.team)])
	var layout:Dictionary={}
	var core_first:=false
	if age>=1 and int(parent.team)>0:
		layout=CityLayout.context(parent,age,true)
		if layout.inner.size()>=3:
			var outline:Array=Expansion.outline(parent)
			core_first=HistoricUrban.growth_phase(parent,age,outline,ensure_city_runtime(parent).nav)=="core"
	for city: Dictionary in DistrictContexts.contexts(parent):
		for lot: Dictionary in city.get("landOffers",[]).duplicate():
			if defer_extra_homes and lot.type=="house" and lot.get("plannedByCity",false):
				lot.status=said("Waiting for building supplies.")
				continue
			if ResidentialGrowth.defer_outer_offer(lot,city,parent,layout,core_first):
				lot.status=said("Waiting for the town centre to fill.")
				continue
			if not housing.may_settle_offer(parent,lot):
				lot.status=said("Private home construction is paused in this town.")
				continue
			var interest := LandMarket.interest(parent,lot.type)
			lot.interest=minf(2.,float(lot.interest)+interest*(1.2 if lot.get("streetHome",false) else .4))
			if interest<=0. or lot.interest<1.:
				lot.status="Demand is short" if interest<=0. else "Interest %d%%"%roundi(100.*lot.interest)
				continue
			var cost := BuildFeedback.cost_for(lot.type)
			var minimum_fee := FamilyBudget.price(LandMarket.business_plan(cost,parent.economy.realms[parent.team].resources,{},lot).cost)
			if lot.get("streetHome",false):minimum_fee=FamilyBudget.quote(int(game.ages[parent.team]),0,parent.economy.realms[parent.team].resources,{},{},true).fee
			var family := LandMarket.candidate(parent,lot.type,minimum_fee)
			if family.is_empty():
				lot.status="The family is saving start-up capital"
				continue
			var error := settle_offer(parent,city,lot,family,cost)
			if not error.is_empty():
				lot.status=error
				# A town may resurvey its own unsold parcel after repeated failures.
				if lot.get("plannedByCity",false):
					lot.failedReviews=int(lot.get("failedReviews",0))+1
					if lot.failedReviews>=(1 if lot.get("streetHome",false) else 8):
						if lot.get("streetHome",false):ResidentialGrowth.defer_plot(ensure_city_runtime(city),lot,game.time)
						city.landOffers.erase(lot)
						city.landRevision=int(city.get("landRevision",0))+1
				continue
			city.landOffers.erase(lot)
			city.landRevision=int(city.get("landRevision",0))+1
			parent.occupiedLots=int(parent.get("occupiedLots",0))+1
			city.propertyRevision=int(city.get("propertyRevision",0))+1
			return

func settle_offer(parent: Dictionary,city: Dictionary,lot: Dictionary,family: String,cost: Dictionary) -> String:
	var kind := str(lot.type)
	if int(parent.team)==0 and kind!="house" and not city.get("landOffers",[]).any(func(item):return is_same(item,lot)):
		return said("Offer a business plot before a family can build here.")
	if kind=="house" and int(parent.team)==0:
		if not preload("res://scripts/housing_rules.gd").authorized(parent,lot) or not city.get("landOffers",[]).any(func(item):return is_same(item,lot)):
			return said("Offer a home plot before a family can build here.")
	if not preload("res://scripts/housing_rules.gd").may_settle_offer(parent,lot):
		return said("Private home construction is paused in this town.")
	var runtime := ensure_city_runtime(city)
	var at := Vector2(lot.x,lot.z)
	var age := int(game.ages[city.team])
	var wallet: Dictionary=parent.familyAccounts[family]
	var ground := func(x,z,_team):return build_ground(runtime,x,z)
	var clear_site := func(x,z,t,_team):return city_site_clear(city,x,z,t)
	var attrs := {"buildingRotationV228":lot.angle,"freeRotationV243":true,"tenure":"private","ownerAuto":true}
	var rule:=city_build_error(city,kind)
	if not rule.is_empty():return rule
	if kind=="field":
		var fraction:=.65 if lot.clipped else .9
		attrs.width=maxf(8.,floorf(lot.width*fraction))
		attrs.depth=maxf(8.,floorf(lot.depth*fraction))
		var field := attrs.merged({"x":at.x,"z":at.y})
		var levels:Array[float]=[]
		rule=FarmingRules.validate(city,field,func(x,z):
			levels.append(DetailTerrainScript.detail_height(runtime.heights,x,z))
			return ground.call(x,z,city.team))
		if rule.is_empty() and float(levels.max())-float(levels.min())>1.8:rule="The field's ground is too steep."
		if not rule.is_empty():return rule
	else:
		var options_for_plot:Dictionary={}
		var plan:=Proportions.for_title(kind,age,lot) if kind!="house" else {}
		if plan.is_empty():plan=DetailView.Period.get_plan(house_designer_id(kind,city))
		if not plan.is_empty() and kind!="house":
			var options:=LandMarket.historical_business(plan,kind,age,cost,parent.economy.realms[parent.team].resources,wallet,lot)
			cost=options.cost
			if options.has("design"):
				plan=options.design
			else:
				plan=plan.duplicate(true)
				if age==0 or options.wall!="wood":plan.wallStyle=DetailView.Period.detail_material(options.wall,age)
			var regional:=RegionalArchitecture.quote(kind,age,plan,cost,parent.economy.realms[parent.team].resources,building_climate(city),FamilyBudget.savings(wallet),FamilyBudget.VALUE)
			cost=regional.cost
			plan=regional.design
			if lot.has("urbanZone") and not plan.has("proportionsV1"):
				var fitted:=preload("res://scripts/plot_house.gd").shop(plan,lot)
				if not fitted.is_empty():
					plan=fitted
					options.scale=[1.,1.,1.]
			if plan.has("proportionsV1"):options.scale=[1.,1.,1.]
			lot.shellScale=options.scale
			attrs.shellScale=options.scale
			options_for_plot=LandMarket.family_workyard(plan,kind,lot,family)
			lot.design=options_for_plot.get("first",plan)
		lot.cost=cost

		var check:=building_site_check(city,kind,at,lot,family)
		if check.has("error") and not options_for_plot.is_empty():
			lot.design=options_for_plot.second
			check=building_site_check(city,kind,at,lot,family)
		if check.has("error"):return str(check.error)
		at=check.point
		var house:Dictionary=check.house
		if house.has("quote"):
			attrs.houseDesignV354=house.design
			if house.design.get("urbanTenementV1",false):attrs.housingUnitsV1=2
			attrs.buildingRotationV228=house.yaw
			attrs.accessEntry={"x":house.gate.x,"z":house.gate.y}
			if lot.get("streetHome",false):
				attrs.streetHome=true
				if lot.has("streetAddress"):attrs.streetAddress=lot.streetAddress.duplicate()
				if age>=1 and attrs.houseDesignV354.get("yardEnclosureV1","")=="walled":preload("res://scripts/household_courtyards.gd").enclose(attrs.houseDesignV354)
				attrs.buildTimeV1757=25.
			cost=house.quote.cost
		elif not plan.is_empty():attrs.houseDesignV354=lot.get("design",plan)
		if check.deposit_id>=0:attrs.depositId=check.deposit_id
		for key in check.coast:
			if key!="p":attrs[key]=check.coast[key]
	var fee:=FamilyBudget.price(cost)
	if kind!="house" and FamilyBudget.savings(wallet)<fee:return "The family is saving start-up capital"
	var result:=Economy.place_building(placement_economy(city),city.team,kind,at,ground,clear_site,true,cost)
	if result.has("error"):return result.error
	var building:Dictionary=result.building
	if city.has("districtOf"):city.economy.buildings.append(building)
	building.merge(attrs,true)
	building.retainedLot=[]
	for point in LandMarket.polygon(lot):
		building.retainedLot.append(HouseSites.Geometry.dict_point((point-at).rotated(float(attrs.buildingRotationV228))))
	FamilyBudget.pay(parent,family,fee,building)
	LandMarket.record_investment(parent,building,family,fee)
	if kind=="field":
		for resource in city.world.resources:
			if resource.kind in ["tree","berry","game"] and FarmingRules.field_contains(building,resource):
				resource.removed=true
				resource.amount=0
		city.world.revision=int(city.world.get("revision",0))+1
	Builder.clear_footprint(city.world,building)
	runtime.nav.rebuild(city.economy.buildings,city.world.resources)
	var view:=visible_city_detail(city)
	if is_instance_valid(view):
		view.sync_buildings(city,age)
		view.sync_removed_resources(city.world.resources,elapsed,city.economy.buildings)
	return ""

func update_offer_markers(city: Dictionary) -> void:
	var lots: Array=city.get("landOffers",[])
	var revision:=int(city.get("landRevision",0))
	var stamp:=[city.get("id",-1),city.get("c",-1),city.get("r",-1),revision,lots.size()]
	if detail_root.get_meta("landStamp",[])==stamp:return
	detail_root.set_meta("landStamp",stamp)
	var old:=detail_root.get_node_or_null("LandOffers")
	if old!=null:
		detail_root.remove_child(old)
		old.queue_free()
	if lots.is_empty():return
	var layer:=Node3D.new()
	layer.name="LandOffers"
	detail_root.add_child(layer)
	var material:=StandardMaterial3D.new()
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	# A plot for sale is pegged out with a line; a full wash of gold would hide its land.
	material.albedo_color=Color(.80,.62,.32,.045)
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var line:=material.duplicate() as StandardMaterial3D
	line.albedo_color=Color(.62,.50,.31,.72);line.roughness=1.0;line.metallic_specular=0.0
	for lot:Dictionary in lots:
		var marker:=MeshInstance3D.new()
		marker.mesh=DetailView.FieldTerrain.surface(LandMarket.polygon(lot),detail_root.display_height,.13)
		marker.material_override=material
		layer.add_child(marker)
		var ring:PackedVector2Array=LandMarket.polygon(lot)
		for i in ring.size():
			var a:=ring[i];var b:=ring[(i+1)%ring.size()]
			if a.distance_to(b)<.3:continue
			var side:=(b-a).normalized().orthogonal()*.09
			var rope:=MeshInstance3D.new()
			rope.mesh=DetailView.FieldTerrain.surface(PackedVector2Array([a-side,b-side,b+side,a+side]),detail_root.display_height,.16)
			rope.material_override=line;rope.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			marker.add_child(rope)

const Charter=preload("res://scripts/market_charter.gd")

func charter_market(parent:Dictionary,ctx:Dictionary)->bool:
	var error:=Charter.reason(game,parent,ctx)
	if not error.is_empty():
		if parent.team==0:update_status(tr(error))
		return false
	var age:=int(game.ages[parent.team])
	var runtime:=ensure_city_runtime(ctx)
	var passable:=func(x,z):return runtime.nav.is_open(x,z)
	var extent:=Settlement.hall_extent(age)
	var usable:=func(p:Vector2):
		for b in ctx.economy.buildings:
			if b.get("virtual",false) or b.hp<=0.:continue
			var plan:Dictionary=b.get("houseDesignV354",{})
			if absf(p.x-b.x)<extent.x+float(plan.get("extentX",6.))+4. and absf(p.y-b.z)<extent.y+float(plan.get("extentZ",6.))+4.:return false
		return true
	var band:={"c":ctx.c,"r":ctx.r,"landed":true}
	var spot:=Settlement.hall_site(band,Vector2.ZERO,[],passable,ctx.world.get("resources",[]),age,usable)
	var result:=Charter.grant(game,parent,ctx,spot)
	if not result.has("city"):
		if parent.team==0:update_status(tr(result.error))
		return false
	city_runtimes.erase("%d:%d:%d"%[parent.id,ctx.c,ctx.r])
	city_runtimes.erase(str(int(parent.id)))
	refresh_city_territory()
	refresh_city_options()
	update_city_markers()
	if parent.team==0:
		game_hud.dock_menu.close_menu()
		select_town(result.city.id)
		update_status(tr("Charter granted to %s.")%result.city.name)
	else:initialize_ai_defense_reserve(result.city)
	return true

func review_charters(team:int)->void:
	if team<=0 or int(game.ages[team])<2:return
	for city:Dictionary in game.cities.duplicate():
		if city.team!=team or float(city.get("charterReview",0.))>float(game.time):continue
		city.charterReview=float(game.time)+300.
		var realm:Dictionary=city.economy.realms[team]
		if float(game.time)-float(city.get("lastCharter",-1800.))<1800.:continue
		if realm.pop<32 or realm.get("foodShortage",false) or realm.resources.wood<55 or realm.resources.stone<25:continue
		for ctx:Dictionary in city.get("districts",{}).values():
			if ctx.get("village",{}).get("kind","")=="Market town" and charter_market(city,ctx):return
