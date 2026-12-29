extends Node3D
const PitFixtures:=preload("res://scripts/pit_fixtures.gd")
const YardWork=preload("res://scripts/yard_work.gd")
const YardSurface=preload("res://scripts/yard_surface.gd")
const EarlyKit=preload("res://scripts/early_house_kit.gd")
const StoneEntry=preload("res://scripts/stone_house_entry.gd")
const HouseholdModels=preload("res://scripts/household_models.gd")
const Furniture=preload("res://scripts/domestic_furniture.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Joinery=preload("res://scripts/envelope_kit.gd")
const Openings=preload("res://scripts/envelope_openings.gd")
const Craft=preload("res://scripts/historical_walls.gd")
var wall_craft:Craft
const HistoricalRoof=preload("res://scripts/historical_roof_mesh.gd")
const Roofs=preload("res://scripts/envelope_roofs.gd")
const Masonry=preload("res://scripts/envelope_masonry.gd")
const Footing=preload("res://scripts/later_footing.gd")
const PlanCollision=preload("res://scripts/house_plan_collision.gd")
const Fence=preload("res://scripts/house_fence.gd")
const Catalog=preload("res://data/house_editor_catalog.json")
const Period=preload("res://scripts/house_period_styles.gd")
const PeriodBatches=preload("res://scripts/house_period_mesh_batches.gd")
const PeriodWorkplaces=preload("res://scripts/house_period_workplaces.gd")
const PeriodProps=preload("res://scripts/house_period_props.gd")
const PeriodVapor=preload("res://scripts/period_vapor.gd")
const PeriodShips=preload("res://scripts/period_ship_visuals.gd")
const IronArchitecture=preload("res://scripts/iron_age_architecture.gd")
const IronSites=preload("res://scripts/iron_age_fixtures.gd")
const IronMaterials=preload("res://scripts/iron_age_materials.gd")
const BronzeSites=preload("res://scripts/bronze_worksite_visuals.gd")
const HomeStructure=preload("res://scripts/bronze_home_structure.gd")
const DomesticYard=preload("res://scripts/house_domestic_yard.gd")
const HomeMaterials=preload("res://scripts/bronze_home_materials.gd")
const PeriodRoofs=preload("res://scripts/house_period_roofs.gd")
const FacadeDetails=preload("res://scripts/house_facade_details.gd")
const WallJoints=preload("res://scripts/house_wall_joints.gd")
const ReedShader=preload("res://scripts/house_reed.gdshader")
const PaintedMaterials=preload("res://scripts/painted_building_materials.gd")
const PALETTE={"clay":"c18b54","weave":"a18353","stone":"a4a292","wood":"986741","bamboo":"9a805d","mudbrick":"c99b63","cutstone":"d3cab2","plank":"b5895a","brick":"b8573c","plaster":"efe7d3","halftimber":"ece2c9","hide":"b58d65","turf":"9a9462","stave":"c09872","minoanRed":"8e2a1d","minoanBlack":"1d1b1b","metal":"697476","cedarTrim":"713e2d","sageTrim":"3b5750","ironTrim":"3f494e","windowGlass":"729099","solarPanel":"284454","aegeanPottery":"a57655","counterInset":"493b30","glowingCoal":"89503c","machineGreen":"5c6354","machineYellow":"b99a53","darkRubber":"323332","labWhite":"a7b6b4","shippingBoard":"ab9575","windowWater":"36565b","rope":"927549","bellBronze":"a88255","paintedBronze":"b58d63","clockFace":"d3c5a7","clockInk":"403b35","landDirt":"504641","planterLeaf":"526743"}
const TEXTURES={"hide":"land-hide","clay":"atlas-clay","weave":"atlas-weave","stone":"proc-stone","wood":"atlas-wood","bamboo":"atlas-wood","mudbrick":"proc-mudbrick","cutstone":"proc-cutstone","plank":"proc-plank","brick":"proc-brick","plaster":"proc-plaster","halftimber":"proc-plaster","cyclopean":"proc-cyclopean","fresco":"proc-fresco","limestone":"proc-limestone","stave":"atlas-wood","turf":"land-earth","prestigePlaster":"proc-plaster","marble":"proc-marble","reticulatum":"proc-reticulatum","romanbrick":"proc-romanbrick","floor":"land-dirt","reed":"atlas-straw","thatch":"atlas-straw","sod":"proc-sod","bark":"proc-bark","shingle":"proc-shingle","tile":"proc-tile","earth":"proc-clayroof","roofplank":"proc-roofplank","paving":"proc-flags"}
static var model_cache:Dictionary={}
static var cache_order:Array[String]=[]
var roof_material:="reed"
var historical_cover:=false
var residential:=false
var roof_vents:Array[Vector2]=[]
var origin:=Vector2(480,312)
var materials:Dictionary={}
var reed_surface: ShaderMaterial
var texture_variant := 0
var earthen_construction := false
var bronze_family := ""
var iron_family := ""
var design_period := 0
var saved_palette := 0

const HomeFinishes=preload("res://scripts/domestic_finishes.gd")
const Ranges=preload("res://scripts/medieval_ranges.gd")
const GardenWalls=preload("res://scripts/domestic_boundaries.gd")
const HeritageTypes=preload("res://scripts/heritage_types.gd")

func material_for(style: String) -> StandardMaterial3D:
 if materials.has(style):return materials[style]
 if HomeFinishes.MAPS.has(style):return HomeFinishes.surface(style,texture_variant)
 if design_period in [1,2] and style=="mudbrick":return HomeFinishes.surface("adobe",texture_variant)
 if design_period==2 and style=="earth":return HomeMaterials.get_finish("earth",texture_variant)
 if not iron_family.is_empty():
  var finish_name:String={"romanStucco":"lime","romanTile":"tile","romanBrick":"brick","romanTravertine":"stone","cutstone":"stone","stone":"stone","marble":"stone"}.get(style,"")
  if not finish_name.is_empty():return IronMaterials.get_finish(finish_name,texture_variant)
  if style=="plank":return IronMaterials.get_finish("boards",texture_variant)
  if style=="wood":return HomeMaterials.get_finish("wood",texture_variant)
 if bronze_family=="fort" and style in ["stone","cutstone","aegeanStone","cyclopean"]:
  return HomeMaterials.get_finish("rubble",texture_variant)
 if not bronze_family.is_empty() and style in ["wood","plank","stave","cedarTrim","rope"]:
  return HomeMaterials.get_finish("wood",texture_variant)
 if earthen_construction and style in ["earth","aegeanPlaster"]:
  var finish_name := "earth" if style=="earth" else "plaster"
  var finish:=HomeMaterials.get_finish(finish_name,texture_variant)
  if style=="aegeanPlaster":
   finish=finish.duplicate()
   finish.vertex_color_use_as_albedo=true
   finish.vertex_color_is_srgb=true
  materials[style]=finish
  return finish
 var material:=StandardMaterial3D.new();material.albedo_color=Color(str(PALETTE.get(style,"ffffff")));material.roughness=1.0;material.cull_mode=BaseMaterial3D.CULL_DISABLED
 if style in ["reed","thatch"]:material.albedo_color=Color("756b5c")
 if style=="glowingCoal":
  material.emission_enabled=true
  material.emission=Color("a34b29")
  material.emission_energy_multiplier=0.44
 if style=="windowWater":
  material.roughness=0.28
 if style=="solarPanel":
  material.roughness=0.31
  material.metallic=0.32
 if style=="windowGlass":
  material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  material.albedo_color=Color(0.24,0.42,0.49,0.53)
  material.roughness=0.24
 var key:=str(TEXTURES.get(style,""))
 if key.begins_with("proc-"):material.albedo_color=Color.WHITE
 if not key.is_empty():material.uv1_scale=Vector3(2,2,1)
 var finish:=Period.saved_surface(style,saved_palette) if saved_palette>0 else Period.detail_material(style,design_period)
 var period_family:=Period.texture_family(finish)
 var painted: String=PaintedMaterials.FINISHES.get(style,"")
 if not period_family.is_empty():
  material.albedo_texture=PaintedMaterials.texture(period_family,texture_variant)
  material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  PaintedMaterials.apply_height(material,period_family,texture_variant)
  material.texture_repeat=true
  material.uv1_scale=Vector3(1.0,1.0,1.0)
  var finish_name:=period_family.trim_prefix("period_")
  if finish_name in ["aegeanStone","aegeanSlab","romanBrick","romanTravertine","romanStucco","medievalMasonry","portBrick","millBrick","sootBrick","boardConcrete"]:
   material.uv1_triplanar=true
   material.uv1_scale=Vector3.ONE*(0.57 if finish_name in ["romanBrick","portBrick","millBrick","sootBrick"] else 0.43)
   material.heightmap_enabled=false
  if finish_name in ["metalTrim","castIron","corrugation","darkCladding"]:
   material.metallic=0.28
   material.roughness=0.72
 elif not painted.is_empty():
  material.albedo_texture=PaintedMaterials.texture(painted,texture_variant)
  material.albedo_color=Color(0.91,0.94,1.0) if painted==PaintedMaterials.REED else material.albedo_color.lerp(Color.WHITE,0.68)
  material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  PaintedMaterials.apply_height(material,painted,texture_variant)
 elif not key.is_empty():
  material.albedo_texture=PaintedMaterials.texture("designer_"+key,texture_variant)
  material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  PaintedMaterials.apply_height(material,"designer_"+key,texture_variant)
 if style in ["reed","thatch"]:material.uv1_scale=Vector3(0.65,1.0,1.0)
 materials[style]=material;return material

func roof_surface_material() -> Material:
 if historical_cover:return HistoricalRoof.Covers.surface(roof_material,texture_variant)
 if has_meta("early_home"):
  if roof_material in ["reed","thatch"]:return EarlyKit.reed(PaintedMaterials.texture(PaintedMaterials.REED,texture_variant),texture_variant)
  if roof_material=="earth":return EarlyKit.earth(Profiles.Finishes.pigment("rammed",texture_variant),texture_variant)
 if residential and Profiles.Finishes.COVERS.has(roof_material):
  return Profiles.Finishes.pigment(Profiles.Finishes.COVERS[roof_material],texture_variant)
 if residential and roof_material in ["corrugation","darkCladding"]:
  return Profiles.material(material_for(roof_material),roof_material,texture_variant)
 if roof_material not in ["reed","thatch"]:return material_for(roof_material)
 if reed_surface==null:
  reed_surface=ShaderMaterial.new();reed_surface.shader=ReedShader
  reed_surface.set_shader_parameter("painted_reed",PaintedMaterials.texture(PaintedMaterials.REED,texture_variant))
  reed_surface.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
 return reed_surface

func local(p: Vector2,height:=0.0) -> Vector3:
 return Vector3((p.x-origin.x)/Plan.PX_PER_M,height,(p.y-origin.y)/Plan.PX_PER_M)

func rebuild(design: Dictionary,variation:=0,for_footprint:=false) -> void:
 for child in get_children():child.free()
 if has_meta("early_home"):remove_meta("early_home")
 var palette:=int(design.get("periodStyle",0))
 var prior_palette:=Period.age_of(str(design.get("id",""))) if palette==0 else 0
 var family:=str(design.get("bronzeFamily",""))
 var iron:=str(design.get("ironFamily",""))
 var household:=HomeStructure.enabled(design) or not family.is_empty()
 if texture_variant!=variation or design_period!=palette or saved_palette!=prior_palette or earthen_construction!=household or family!=bronze_family or iron!=iron_family:
  texture_variant=variation;design_period=palette;saved_palette=prior_palette;materials.clear();reed_surface=null
 earthen_construction=household
 bronze_family=family
 iron_family=iron
 design=Ranges.fitted_stairs(design)
 if HeritageTypes.covers(design):
  raise_heritage(design,variation,for_footprint)
  return
 var courts:=HistoricalRoof.court_rects(design)
 if not courts.is_empty():
  design=design.duplicate(true)
  for wing in design.rooms:wing.erase("heightFactor")
 historical_cover=HistoricalRoof.Schedule.enabled(design)
 roof_material=str(design.get("roofMat","reed"))
 if roof_material=="plank":roof_material="roofplank"
 var geometry:=Plan.plan_geometry(design);origin=PlanCollision.origin(design)
 var definition:Dictionary=Catalog.data.catalog.get(str(design.get("id","")),{});var age:=clampi(int(definition.get("era",0)),0,6);var era:=mini(age,2)
 var lifts:=[0.0,0.67,0.87];var doors:=[1.32,1.45,1.60];var curved_doors:=[1.53,1.50,1.62]
 var lift:float=lifts[era];lift+=(0.88+lift)*(float(design.get("wallScale",100))/100-1.0)
 var height:=0.88+lift
 var l_roof:Dictionary={}
 if design.get("id","")=="house" and design.get("roofForm","gable") in ["gable","hip"] and not design.get("upper") is Dictionary:
  l_roof=Plan.l_roof_footprint(design.get("rooms",[]))
  if not l_roof.is_empty():
   # The common eave sits above the door lintels on both wings.
   height=1.46+lift*0.25
 var boards:=str(design.get("wallStyle",""))
 var facing:=Profiles.facade(design,age,boards)
 if facing!=boards and not Plan.workshop(design):
  design=design.duplicate()
  design.wallStyle=facing
 var stepped:bool=age>0 and design.get("rooms",[]).any(func(r):return float(r.get("heightFactor",1.))<1.)
 var early:=EarlyKit.enabled(design,age)
 if early:set_meta("early_home",height)
 if int(design.get("romanCourtyardVariant",0))==2:IronArchitecture.domestic_details(self,design,height)
 var yard_reservations:Array[Rect2]=[]
 var yard_routes:=DomesticYard.paths(design) if not for_footprint or design.has("luxuryInlay") else []
 if not design.get("upperLevel",false):
  if str(design.get("id","")).get_slice("@",0)=="dock" and design.get("plot") is Array:
   var deck:=MeshInstance3D.new()
   deck.mesh=preload("res://scripts/shore_dock.gd").mesh()
   deck.position.y=-preload("res://scripts/shore_dock.gd").DECK_HEIGHT
   add_child(deck)
  if not for_footprint and design.get("yard") is Array:add_yard(design.yard,design,era,geometry.floors,yard_routes)
  if not for_footprint and str(design.get("id","")).get_slice("@",0)!="dock" and design.get("plot") is Array and not design.get("field") is Dictionary and not design.get("yard") is Array:add_yard(design.plot,design,era,geometry.floors,yard_routes)
  if (not for_footprint or design.has("luxuryInlay")) and (str(design.get("id","")).get_slice("@",0)=="house" or earthen_construction or not iron_family.is_empty() or design.has("historicalPlanV1")) and design.get("yard") is Array:DomesticYard.add_path(self,design,yard_routes)
  if iron_family=="house" and (int(design.get("romanCourtyardVariant",0))!=2 or int(design.siteShape)==1):IronArchitecture.court(self,design,geometry)
 var tiles:bool=age in [2,3,4] and design.get("regionalArchitectureV1",{}).get("climate")=="dry" and not design.get("upperLevel",false) and design.get("id","").get_slice("@",0)=="house"
 for floor in geometry.floors:add_floor(floor,.008,false,tiles)
 if early:
  for child in get_children():child.set_meta("early_stage",0)
 if design.get("field") is Dictionary and design.get("plot") is Array:
  var soil_start:=get_child_count()
  add_field(design.plot,design.field)
  if early:
   for idx in range(soil_start,get_child_count()):
    var patch:=get_child(idx)
    var phase:=0 if patch.name in ["FieldSoil","FieldBorder"] else 1 if patch.name=="FieldFurrows" else 3 if patch.name in ["FieldEars","FieldPlants"] else 2
    patch.set_meta("early_stage",phase)
 var fence_index:=0;var stair:=Fence.wall_stair_plan(design)
 var boundary:=Fence.layout(design)
 var house_walls:=age>0 and str(design.get("id","")).get_slice("@",0)=="house" and boundary.any(func(edge):return GardenWalls.domestic(edge,design))
 if early and not boundary.is_empty():
  preload("res://scripts/town_site.gd").new().boundary(self,design,boundary,stair,variation)
 elif house_walls:GardenWalls.build(self,design,boundary,age)
 var masonry:bool=age==3 and design.has("historicalPlanV1") and not house_walls and not design.get("upperLevel",false) and boundary.any(func(edge):return edge.kind=="stoneLine")
 if masonry:Ranges.garden(self,design,boundary)
 for fence in [] if early else boundary:
  if masonry and fence.kind=="stoneLine":continue
  if house_walls and GardenWalls.domestic(fence,design):continue
  if fence.get("domesticWall",false) or not earthen_construction or fence.kind!="stoneLine":add_fence(fence,fence_index,stair)
  fence_index+=1
 if not stair.is_empty():add_defense_stair(stair)
 if design.get("pier") is Dictionary and not design.get("inlandCoast",false):
  add_pier(design.pier,str(design.get("id","")).get_slice("@",0)=="harbor" and (bronze_family=="dock" or design.get("bronzeStyle",false)))
  if age==4 and str(design.get("id","")).begins_with("harbor"):
   var dock_start:=local(Plan.point(design.pier.a))
   var dock_end:=local(Plan.point(design.pier.b))
   var direction:=(dock_end-dock_start).normalized()
   if direction.length_squared()>0.5:
    var ship:=PeriodShips.visual("transport",1,4,0.20,texture_variant)
    ship.position=dock_end+Vector3(-direction.z,0,direction.x)*2.26+direction*1.55+Vector3.DOWN*0.31
    ship.rotation.y=atan2(direction.x,direction.z)
    add_child(ship)
 var opening_frames: Dictionary={}
 residential=Profiles.residential(design)
 var craft_openings:bool=age in [1,2,3] and design.get("build","wall")=="wall" and not design.get("openSite",false)
 var kit:=Joinery.new() if residential or craft_openings or (early and age==0) else null
 var partition_finish:="romanStucco" if not iron_family.is_empty() else "aegeanPlaster" if earthen_construction and design.get("wallStyle","")=="aegeanPlaster" else "weave"
 var wall_spans := []
 if age in [1,2,3] and not for_footprint and design.get("build","wall")=="wall":
  wall_craft=Craft.new(design,age,texture_variant)
 for wall in geometry.walls:
  var outside:bool=residential and wall.group=="outer"
  var dress:bool=wall_craft!=null and wall.group=="outer"
  var normal:=FacadeDetails.exterior(wall,geometry.floors) if outside or dress or (early and wall.group=="outer") else Vector2.ZERO
  if dress and Profiles.shared(design,normal):dress=false
  var neighbours:=PackedVector2Array()
  var spans:=Plan.split_wall(wall,design,partition_finish)
  if outside or dress:
   for span in spans:
    if span.has("opening"):
     neighbours.append(span.a)
     neighbours.append(span.b)
  for span in spans:
   if wall.group=="outer":span.finish=Profiles.facade(design,age,span.finish,wall)
   span.curved = wall.get("curved", false)
   if dress:
    span.craft_normal=Vector3(normal.x,0,normal.y)
    span.craft_edge=[wall.a,wall.b]
    span.craft_neighbours=neighbours
    span.party_return=Profiles.shared(design,normal.orthogonal()) or Profiles.shared(design,-normal.orthogonal())
   if outside:
    span.outward=Vector3(normal.x,0,normal.y)
    span.flush=Profiles.shared(design,normal) or (age==0 and span.finish=="stone")
    span.edge=[wall.a,wall.b]
    span.neighbours=neighbours
   elif early and wall.group=="outer":
    span.early_normal=Vector3(normal.x,0,normal.y)
   wall_spans.append(span)
 WallJoints.join_walls(wall_spans, wall_thickness)
 for span in wall_spans:
  var top:float=height if span.group=="outer" else 1.23+lift
  if stepped or earthen_construction or not iron_family.is_empty():
   top=HomeStructure.wall_height(span,design.rooms,height)
  elif residential and age>0 and span.group!="outer":
   # Partitions used to pierce the first course of a shallow pitched roof.
   top=height
  if span.group=="outer" and design.get("build","wall")=="open":
   var arcaded:bool=design.get("proportionsV1",{}).get("form")=="assembly"
   if not arcaded and not span.has("opening") and str(design.get("roofForm","gable")) not in ["flat","pediment"]:add_open_posts(span,top,false)
   continue
  span.top=top
  var style:=str(span.get("opening",{}).get("style",""))
  if span.has("opening"):
   var key: int=design.get("openings",[]).find(span.opening)
   if key>=0:
    if not opening_frames.has(key):opening_frames[key]={"opening":span.opening,"points":[],"curved":span.get("curved",false)}
    opening_frames[key].points.append(span.a);opening_frames[key].points.append(span.b)
    opening_frames[key].height=top
    if span.has("early_normal"):opening_frames[key].early_normal=span.early_normal
    if span.has("outward"):
     for attribute in ["edge","neighbours","finish","outward"]:
      opening_frames[key][attribute]=span[attribute]
    elif craft_openings and span.has("craft_normal") and style not in ["shopHatch","tabernaFront","workBay","colonnade","openWorkshop","loadingDoor","timberLintel"]:
     var frame:Dictionary=opening_frames[key]
     frame.outward=span.craft_normal
     frame.neighbours=span.craft_neighbours
     frame.edge=span.craft_edge
     frame.finish=span.finish
  var base:=0.0
  if not l_roof.is_empty() and span.group=="outer" and span.get("type","")!="door" and span.finish!="stone":
   base=0.25
   var footing:Dictionary=span.duplicate()
   footing.finish="stone"
   var before:=get_child_count()
   add_wall(footing,0.0,base)
   if get_child_count()>before:get_child(before).name="StoneHouseFooting"
  if span.get("type","")=="door":
   var door_top:float=curved_doors[era] if span.get("curved",false) else doors[era]
   door_top+=0.10 if style=="arched" else 0.08 if style in ["double","loadingDoor"] else 0.0
   if style=="timberLintel":door_top=minf(1.78,top-0.13)
   if style=="workBay" or (style=="loadingDoor" and span.opening.has("spanPx")):door_top=top-0.16
   if span.opening.has("head"):door_top=minf(top-.12,float(span.opening.head))
   if StoneEntry.exterior(design,span.opening):door_top=StoneEntry.head(style,top)
   if style not in ["openWorkshop","colonnade"]:add_wall(span,door_top,top)
  elif span.get("type","")=="window":
   var win:=window_band(era,style,top,span.has("outward"),span.opening)
   add_wall(span,base,win.x);add_wall(span,win.y,top)
  else:add_wall(span,base,top)
 if wall_craft:
  wall_craft.install(self)
  wall_craft=null
 if design.has("proportionsV1"):preload("res://scripts/structural_bays.gd").build(self,design,geometry,height)
 if has_meta("wall_feet"):remove_meta("wall_feet")
 if not for_footprint and Footing.wanted(design,age):Footing.build(self,design,geometry,age,texture_variant,origin,func(finish):return maxf(.178,Profiles.get_section(finish).foot) if residential else .19)
 if residential:Masonry.build(self,kit,design,wall_spans,age)
 for frame in opening_frames.values():
  add_opening(frame,age,frame.height if stepped or earthen_construction or not iron_family.is_empty() else height,design,kit)
 if age>0:preload("res://scripts/domestic_facades.gd").build(self,design,geometry,age,height,kit)
 if kit!=null:
  kit.install(self,"DomesticFront_Joinery" if age>0 else "EarlyJoinery",variation)
 if not l_roof.is_empty() and design.get("build","wall")!="open":
  add_stone_l_joinery(geometry,opening_frames.values(),height,design)
 if stepped and design.get("build","wall")!="open":HomeStructure.fill_height_changes(self,design,height)
 if earthen_construction:
  HomeStructure.exterior_details(self,design,geometry,height)
  if not bronze_family.is_empty():BronzeSites.entrance(self,design,geometry,height)
 elif not iron_family.is_empty():
  if int(design.get("romanCourtyardVariant",0))!=2 or int(design.siteShape)!=0:
   IronArchitecture.exterior(self,design,geometry,height)
  elif design.get("streetHouse",false):
   IronArchitecture.porch(self,design,geometry,height)
 elif not residential:
  var cornice:=HomeStructure.wall_height if stepped and historical_cover else Callable()
  FacadeDetails.build(self,design,geometry,origin,age,height,cornice)
 if not for_footprint and (age<=3 or str(design.get("id","")).get_slice("@",0)=="house"):
  var first_prop:=get_child_count()
  preload("res://scripts/household_exterior.gd").build(self,design,geometry,age,yard_routes,yard_reservations)
  if early:
   for i in range(first_prop,get_child_count()):get_child(i).set_meta("early_stage",3)
 if age>=4:PeriodProps.porch(self,design,height,geometry)
 if age==3 and design.get("periodOrnament","")=="norse":
  PeriodProps.longhouse_braces(self,design,height,geometry)
 if (iron_family.is_empty() or design.get("build","wall")=="open") and str(design.get("roofForm","")) in ["flat","pediment"] and design.get("build","wall")!="tower":add_classical_features(design,height)
 var upper:Variant=design.get("upper")
 var upper_polys:=[]
 if upper is Dictionary:
  for room in upper.get("rooms",[]):upper_polys.append(Plan.room_polygon(room))
 var eave_openings:=stone_roof_openings(opening_frames.values(),height,design) if design.get("id","")=="house" or (early and age==0) else []
 if not l_roof.is_empty():
  var roof_start:=get_child_count()
  set_roof_vents(l_roof.outline,design,geometry.floors)
  add_l_roof(l_roof,design,height,eave_openings)
  mark_roof_parts(roof_start)
 var open_gable:bool=age>=3 and design.get("roofForm") in ["gable","hip"] and design.get("openings",[]).any(func(o):return o.get("style")=="openWorkshop")
 var roof_rooms:Array=Roofs.rooms(design,age) if residential and not historical_cover else design.get("rooms",[])
 if not courts.is_empty():
  var start:=get_child_count()
  HistoricalRoof.court(self,design,courts,height)
  mark_roof_parts(start)
  roof_rooms=[]
 for room in roof_rooms if l_roof.is_empty() else []:
  var overlap:=false;var lower_poly:=Plan.room_polygon(room)
  for polygon in upper_polys:
   if polygons_overlap(lower_poly,polygon):overlap=true;break
  if not overlap:
   set_roof_vents(lower_poly,design,geometry.floors)
   var roof_start:=get_child_count()
   if historical_cover and HistoricalRoof.build(self,design,room,HomeStructure.room_height(room,height),not for_footprint and age in [1,2,3]):
    mark_roof_parts(roof_start)
    continue
   var support:=Roofs.abutment(room,design,upper_polys,origin,height) if age>0 else {}
   if design.get("plotRoof",false) or open_gable or not support.is_empty() or (room.type=="free" and design.has("historicalPlanV1")):
    Roofs.build(self,lower_poly,HomeStructure.room_height(room,height),design,age,design.get("plotRoof",false),support)
    mark_roof_parts(roof_start)
    continue
   var period_roof:=PeriodRoofs.build(self,room,design,height) if age>=3 else false
   if not iron_family.is_empty() or design.get("renewedTileRoof",false):
    if design.get("build","")=="tower" and design.get("roofForm","")=="battlement":
     IronArchitecture.tower_deck(self,room,height)
     period_roof=true
    else:period_roof=IronArchitecture.tiled_roof(self,room,design,height)
   if not bronze_family.is_empty() and design.get("roofForm","")=="battlement" and design.get("build")=="tower":
    BronzeSites.tower_deck(self,room,design,height)
    period_roof=true
   if (earthen_construction or (residential and age>0) or design.get("regionalArchitectureV1",{}).get("climate")=="dry") and design.get("roofForm","")=="earthenShed":
    HomeStructure.roof(self,room,design,height)
    period_roof=true
   if not period_roof and residential and age>0 and room.type!="round":
    var shape:=str(design.get("roofForm","gable"))
    if shape in ["hip","gable"] or (room.type=="free" and shape in ["norse","roofTerrace","barrelRoof","sawtooth"]):
     period_roof=Roofs.build(self,lower_poly,HomeStructure.room_height(room,height),design,age,false)
   if not period_roof:
    var room_lift:float=HomeStructure.room_height(room,height)-0.88 if earthen_construction or not iron_family.is_empty() else lift
    if (age>=2 or (age==1 and design.has("regionalArchitectureV1"))) and room.type=="rect" and design.get("roofForm","gable") in ["gable","hip"] and roof_material not in ["reed","thatch"]:
     add_later_roof(room,design,room_lift,age)
    else:add_roof(room,design,room_lift,geometry.walls,era,eave_openings)
   mark_roof_parts(roof_start)
 if early:
  EarlyKit.build(self,design,wall_spans,opening_frames.values(),age,variation)
  preload("res://scripts/town_site.gd").new().details(self,design,variation,yard_reservations,yard_routes)
 var towers:=Fence.tower_positions(design)
 for item in design.get("items",[]):
  var first:=get_child_count()
  add_plan_item(design,item,towers,age,height,early)
  if early:
   var stage:=2 if item.type in ["bridgeSpan","well","wellRoof","shaft","quarrySite","claySite","canopy","bronzeCrane","bronzeOutcrop","vegBed","flaxRow","target","tower","kiln"] else 3
   for i in range(first,get_child_count()):get_child(i).set_meta("early_stage",stage)
  if design.get("upperLevel",false) or geometry.floors.is_empty() or not design.get("yard") is Array:continue
  var point:=Plan.point(item.point)
  if geometry.floors.any(func(poly):return Plan.inside(point,poly)):continue
  # A stool, basket or table can be placed indoors or outdoors. All parts
  # of the same piece must move together when the house sits on a slope.
  for i in range(first,get_child_count()):get_child(i).set_meta("yard_anchor",local(point))
 if upper is Dictionary and not upper.get("rooms",[]).is_empty():
  var plan:=upper_plan(design)
  var upper_start:=get_child_count();add_floor_link(design,plan,geometry.floors,height+0.145)
  for index in range(upper_start,get_child_count()):get_child(index).set_meta("house_upper",true)
  var second:Node3D=load("res://scripts/house_plan_model.gd").new();second.name="SecondStorey";second.set_meta("house_upper",true);second.rebuild(plan,texture_variant,for_footprint)
  second.position=Vector3((second.origin.x-origin.x)/Plan.PX_PER_M,height+0.145,(second.origin.y-origin.y)/Plan.PX_PER_M);add_child(second)

## Houses up to the Middle Ages: the drawn rooms, openings, yard and furniture
## stay, and the shell follows a documented house type (heritage_shell.gd).
func raise_heritage(design:Dictionary,variation:int,for_footprint:bool)->void:
 historical_cover=false
 roof_material=str(design.get("roofMat","reed"))
 residential=Profiles.residential(design)
 var geometry:=Plan.plan_geometry(design);origin=PlanCollision.origin(design)
 var age:=HeritageTypes.age_of(design)
 var kit:=mini(Period.age_of(str(design.get("id",""))),2)
 var height:=([.88,1.55,1.75][kit] as float)*float(design.get("wallScale",100))/100.
 var early:=EarlyKit.enabled(design,age)
 set_meta("early_home",height)
 set_meta("heritage_house",true)
 var is_upper:bool=design.get("upperLevel",false)
 var routes:=DomesticYard.paths(design) if not for_footprint else []
 var reservations:Array[Rect2]=[]
 if not is_upper and not for_footprint:
  var ground:Variant=design.get("yard") if design.get("yard") is Array else design.get("plot")
  if ground is Array:add_yard(ground,design,kit,geometry.floors,routes)
  if design.get("yard") is Array:DomesticYard.add_path(self,design,routes)
 for floor in geometry.floors:add_floor(floor,.008,false,age in [2,3] and str(design.id).begins_with("house") and design.get("regionalArchitectureV1",{}).get("climate")=="dry")
 for child in get_children():child.set_meta("early_stage",0)
 heritage_boundary(design,geometry,age,early,variation,is_upper)
 if design.get("pier") is Dictionary and not design.get("inlandCoast",false):
  add_pier(design.pier,str(design.get("id","")).get_slice("@",0)=="harbor" and bronze_family=="dock")
 var shell=preload("res://scripts/heritage_shell.gd").new()
 shell.footprint=for_footprint
 shell.build(self,design,geometry,age,variation,height,origin)
 if not for_footprint and not is_upper:
  var first_prop:=get_child_count()
  preload("res://scripts/household_exterior.gd").build(self,design,geometry,age,routes,reservations)
  for i in range(first_prop,get_child_count()):get_child(i).set_meta("early_stage",3)
 if early and not is_upper:
  var first_detail:=get_child_count()
  preload("res://scripts/town_site.gd").new().details(self,design,variation,reservations,routes)
  for i in range(first_detail,get_child_count()):get_child(i).set_meta("early_stage",3)
 var towers:=Fence.tower_positions(design)
 for item in design.get("items",[]):
  var first:=get_child_count()
  add_plan_item(design,item,towers,age,height,early)
  for i in range(first,get_child_count()):get_child(i).set_meta("early_stage",3)
  if is_upper or geometry.floors.is_empty() or not design.get("yard") is Array:continue
  var point:=Plan.point(item.point)
  if geometry.floors.any(func(poly):return Plan.inside(point,poly)):continue
  for i in range(first,get_child_count()):get_child(i).set_meta("yard_anchor",local(point))
 var upper:Variant=design.get("upper")
 if upper is Dictionary and not upper.get("rooms",[]).is_empty():
  var plan:=upper_plan(design)
  var upper_start:=get_child_count();add_floor_link(design,plan,geometry.floors,height+0.145)
  for index in range(upper_start,get_child_count()):get_child(index).set_meta("house_upper",true)
  var second:Node3D=load("res://scripts/house_plan_model.gd").new();second.name="SecondStorey";second.set_meta("house_upper",true);second.rebuild(plan,texture_variant,for_footprint)
  second.position=Vector3((second.origin.x-origin.x)/Plan.PX_PER_M,height+0.145,(second.origin.y-origin.y)/Plan.PX_PER_M);add_child(second)

func heritage_boundary(design:Dictionary,geometry:Dictionary,age:int,early:bool,variation:int,is_upper:bool)->void:
 var stair:=Fence.wall_stair_plan(design)
 var boundary:=Fence.layout(design)
 if early and not boundary.is_empty():
  preload("res://scripts/town_site.gd").new().boundary(self,design,boundary,stair,variation)
  return
 var house_walls:=str(design.get("id","")).get_slice("@",0)=="house" and age>0 and boundary.any(func(edge):return GardenWalls.domestic(edge,design))
 if house_walls:GardenWalls.build(self,design,boundary,age)
 var masonry:bool=age==3 and design.has("historicalPlanV1") and not house_walls and not is_upper and boundary.any(func(edge):return edge.kind=="stoneLine")
 if masonry:Ranges.garden(self,design,boundary)
 var index:=0
 for fence in boundary:
  if masonry and fence.kind=="stoneLine":continue
  if house_walls and GardenWalls.domestic(fence,design):continue
  add_fence(fence,index,stair)
  index+=1
 if not stair.is_empty():add_defense_stair(stair)

func add_plan_item(design:Dictionary,item:Dictionary,towers:Array,age:int,height:float,early:bool)->void:
 var type:=str(item.type);var tower: Variant=null
 var at:=local(Plan.point(item.point))
 # Orchard trees with branches, fruit and leaves, beds of greens and rows of flax grow the
 # same way in every later age. Keep their per-plant variation.
 if age>=3 and type in ["fruitTree","vegBed","flaxRow"] and IronSites.place(self,type,at,design):return
 if age>0 and PitFixtures.ROOM.has(type):
  var pit:=PitFixtures.create(type,design,age,texture_variant)
  if pit!=null:
   pit.position=at
   if item.get("turnAround",false):pit.rotation.y=PI
   if design.get("openSite",false) and design.get("plot") is Array:pit.set_meta("yard_anchor",at)
   add_child(pit)
   return
 if (type in ["tools","spears","scrolls","target","basket","rack"] or type in YardWork.PIT_PARTS) and age<=3:
  var fitting:=YardWork.fitting(type,str(design.id).get_slice("@",0),age,texture_variant)
  if fitting:
   fitting.position+=at
   if item.get("turnAround",false):fitting.rotation.y=PI
   if design.get("openSite",false) and design.get("plot") is Array:fitting.set_meta("yard_anchor",at)
   add_child(fitting)
   return
 if age in [1,2] and type in ["bronzeBoat","bronzeBoatFrame"] and design.get("inlandCoast",false) and str(design.id).get_slice("@",0)=="harbor":
  preload("res://scripts/quay_works.gd").new().boat_shop(self,at,age,type=="bronzeBoatFrame",texture_variant)
  return
 if early and type=="bronzeBlocks" and age==0:
  var blocks:=MeshInstance3D.new()
  blocks.name="Item_bronzeBlocks"
  blocks.mesh=preload("res://scripts/town_parts.gd").mesh("CutBlocks",texture_variant,true)
  blocks.position=at
  blocks.set_meta("early_parts",true)
  if item.get("turnAround",false):blocks.rotation.y=PI
  add_child(blocks)
  return
 if early and type in ["quarrySite","claySite","bronzeOutcrop"]:
  var art_name:=("Wild" if age==0 else "Cut")+("Clay" if type=="claySite" else "Stone")
  var bank:=preload("res://scripts/town_parts.gd").outcrop(art_name,texture_variant)
  bank.position=at
  if type=="bronzeOutcrop":bank.scale=Vector3.ONE*.73
  if item.get("turnAround",false):bank.rotation.y=PI
  add_child(bank)
  return
 if type in ["tower","stoneTower"] and early:
  var lookout:=MeshInstance3D.new()
  var art:="StoneTower" if type=="stoneTower" else "Village" if age==0 else "TimberTower"
  lookout.name="Item_"+type
  lookout.mesh=preload("res://scripts/town_parts.gd").mesh(art,texture_variant,true)
  lookout.position=at
  lookout.set_meta("early_parts",true)
  lookout.set_meta("early_lookup",[art,texture_variant])
  for mount in towers:
   if mount.point.distance_to(Plan.point(item.point))<.001:lookout.rotation.y=-float(mount.angle);break
  # Only the inset tower in the editor is fitted into a 1.74 x 1.56 socket.
  # The placed standalone model uses FortificationProfile's full dimensions.
  var box:=lookout.mesh.get_aabb()
  lookout.scale=Vector3(1.74/box.size.x,(2.57 if age==0 else 4.24)/box.size.y,1.56/box.size.z)
  if type=="stoneTower":lookout.scale=Vector3(1.63/box.size.x,3.8/box.size.y,1.63/box.size.z)
  add_child(lookout)
  return
 # The medieval bakehouse and pottery share the fired-clay masonry kit.
 # Match the editor footprint without rescaling the shared mesh resource.
 if age==3 and type in ["oven","kiln"]:
  var first_part:=get_child_count()
  if BronzeSites.place(self,type,at,"craft",design):
   for i in range(first_part,get_child_count()):
    get_child(i).scale=Vector3.ONE*(.71 if type=="oven" else .65)
   return
 if (not iron_family.is_empty() or (type=="waterwheel" and design.has("proportionsV1"))) and IronSites.place(self,type,at,design):return
 if not bronze_family.is_empty() and (age>1 or type not in HouseholdModels.TRADE_FURNITURE+HouseholdModels.YARD_FITTINGS+["loom","clothRack"]) and BronzeSites.place(self,type,at,bronze_family,design):return
 var dye:=texture_variant
 if type in ["jar","householdJar"]:
  # Neighbouring vessels are individual pieces even when they share a mesh.
  dye+=floori(at.x*3.7+at.z*2.1)
 var piece:=HouseholdModels.create(type,age,dye) if age<=1 or not type in HouseholdModels.YARD_FITTINGS else null
 if piece!=null:
  if type in Furniture.OUTDOORS:piece.set_meta("yard_fitting",true)
  if item.get("turnAround",false):piece.rotation.y=PI
  piece.position=at
  if type=="hearthStove":
   var outlet:=at+Vector3(0,0,.13 if item.get("turnAround",false) else -.13)
   add_pole(outlet+Vector3.UP*.81,outlet+Vector3.UP*(height-.02),.068,"ironTrim")
  add_child(piece)
  return
 if type=="millSails" and design.has("proportionsV1"):
  var radius:=clampf(height*.68,2.1,4.7)
  var assembly:=Node3D.new()
  assembly.name="MillSails"
  assembly.position=at+Vector3.UP*(height-.17)
  add_child(assembly)
  fixture_box(self,Vector3(.28,.28,1.85),assembly.position+Vector3.FORWARD*.77,"wood")
  fixture_box(assembly,Vector3(.46,.46,.38),Vector3.ZERO,"norseTimber")
  for i in 4:
   var arm:=Node3D.new()
   arm.rotation.z=PI*.18+i*PI*.5
   assembly.add_child(arm)
   fixture_box(arm,Vector3(.14,radius,.14),Vector3(0.,radius*.5,.0),"wood")
   fixture_box(arm,Vector3(radius*.17,radius*.65,.05),Vector3(radius*.09,radius*.645,.0),"linen")
   for j in 6:
    fixture_box(arm,Vector3(radius*.23,.045,.085),Vector3(radius*.09,radius*(.32+j*.13),.04),"wood")
  return
 if type=="airfieldPlane":
  preload("res://scripts/airfield_parking.gd").park(self,at,design,item)
  return
 if PeriodProps.build(self,type,at,height) or PeriodWorkplaces.build(self,type,at) or add_later_fixture(type,at,height):
  return
 if type=="tower":
  if design_period>=4:
   PeriodProps.watchtower(self,local(Plan.point(item.point)),design_period)
   return
  for candidate in towers:
   if candidate.point.distance_to(Plan.point(item.point))<0.001:tower=candidate;break
 var file: String="res://assets/house_items/"+("tower_attached" if tower!=null and tower.attached else type)+".glb"
 if ResourceLoader.exists(file):
  var object:Node3D=load(file).instantiate();object.position=local(Plan.point(item.point));object.name="Item_"+type
  if tower!=null:object.rotation.y=-float(tower.angle)
  elif Plan.turn_shelter(design,item):object.rotation.y=PI
  add_child(object)

# The plan an upper storey is drawn from. Yard walls, gates and yard objects
# belong to the ground floor; an upper storey only draws what it defines.
static func upper_plan(design:Dictionary)->Dictionary:
 var upper:Variant=design.get("upper")
 if not upper is Dictionary or upper.get("rooms",[]).is_empty():return {}
 var plan:Dictionary=design.duplicate(true);plan.erase("upper");plan.merge(upper.duplicate(true),true)
 if HistoricalRoof.Schedule.enabled(plan) and plan.proportionsV1.age==3:
  # Carry the flue through the floor without duplicating hearth furniture.
  plan.groundHearths=design.get("items",[]).filter(func(i):return i.type in ["fire","norseHearth"])
 # Both storeys belong to one house: the upper one follows the type of the ground floor.
 if HeritageTypes.covers(design):plan.shellType=HeritageTypes.default_type(design,HeritageTypes.age_of(design),0)
 plan.plot=null;plan.yard=null;plan.pier=null;plan.openSite=false;plan.upperLevel=true
 plan.fences=upper.get("fences",[]).duplicate(true)
 plan.items=upper.get("items",[]).duplicate(true)
 return plan

func fixture_mesh(parent: Node3D, mesh: Mesh, at: Vector3, style: String) -> MeshInstance3D:
 var part:=MeshInstance3D.new()
 part.mesh=mesh
 part.material_override=material_for(style)
 part.position=at
 parent.add_child(part)
 return part

func fixture_box(parent: Node3D, size: Vector3, at: Vector3, style: String) -> MeshInstance3D:
 var mesh:=BoxMesh.new()
 mesh.size=size
 return fixture_mesh(parent,mesh,at,style)

func add_later_fixture(kind: String, at: Vector3, wall_height: float) -> bool:
 match kind:
  "factoryChimney":
   var stack:=CylinderMesh.new()
   stack.height=wall_height+3.5
   stack.top_radius=0.30
   stack.bottom_radius=0.44
   fixture_mesh(self,stack,at+Vector3.UP*stack.height/2,"boardConcrete" if design_period==6 else "brick")
   var rim:=CylinderMesh.new()
   rim.height=0.16
   rim.top_radius=0.35
   rim.bottom_radius=0.35
   fixture_mesh(self,rim,at+Vector3.UP*stack.height,"metalTrim" if design_period==6 else "cutstone")
   if design_period==6:
    for height_ratio in [0.78,0.91]:
     var marking:=CylinderMesh.new()
     marking.height=0.27
     marking.top_radius=lerpf(0.44,0.30,height_ratio)+0.004
     marking.bottom_radius=marking.top_radius+0.010
     fixture_mesh(self,marking,at+Vector3.UP*(stack.height*height_ratio),"romanRed")
   if design_period>=5:
    PeriodVapor.add(self,at+Vector3.UP*(stack.height+0.06),Vector2(2.2,3.4),"steam" if design_period==6 else "smoke",texture_variant)
  "storageTank":
   var tank:=CylinderMesh.new()
   tank.height=1.45
   tank.top_radius=0.87
   tank.bottom_radius=0.87
   fixture_mesh(self,tank,at+Vector3.UP*0.85,"metal")
   var lid:=SphereMesh.new()
   lid.radius=0.89
   lid.height=0.28
   fixture_mesh(self,lid,at+Vector3.UP*1.58,"metal")
  "oilDerrick":
   for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
    var offset:=Vector3(corner.x,0,corner.y)
    add_pole(at+offset,at+offset*0.34+Vector3.UP*4.8,0.085,"metal")
    add_pole(at+offset*0.82+Vector3.UP*1.4,at-offset*0.45+Vector3.UP*3.9,0.055,"metal")
   fixture_box(self,Vector3(0.9,0.16,0.9),at+Vector3.UP*4.65,"plank")
  "observatoryDome":
   var dome:=SphereMesh.new()
   dome.radius=1.34
   dome.height=1.86
   fixture_mesh(self,dome,at+Vector3.UP*(wall_height+0.23),"metal")
  "millSails":
   var rotor:=Node3D.new()
   rotor.name="MillSails"
   rotor.position=at+Vector3.UP*(wall_height+0.32)
   add_child(rotor)
   for index in 4:
    var arm:=Node3D.new()
    arm.rotation.z=PI*0.25+index*PI*0.5
    rotor.add_child(arm)
    fixture_box(arm,Vector3(0.09,1.46,0.11),Vector3(0,0.72,0),"wood")
    fixture_box(arm,Vector3(0.34,0.87,0.065),Vector3(0.11,1.03,0),"plank")
  _:
   return false
 return true


func add_yard(boundary: Array,design: Dictionary,era: int,floors:Array,routes:Array) -> void:
 if boundary.size()<3:return
 var outline:=PackedVector2Array()
 for p in boundary:
  var pt:=local(Plan.point(p))
  outline.append(Vector2(pt.x,pt.z))
 var period:=int(design.get("periodStyle",0))
 var ornament:=str(design.get("periodOrnament",""))
 var name:=str(design.get("id","")).get_slice("@",0)
 var paving: String=""
 if not iron_family.is_empty() and iron_family in ["civic","scribe","trade"] and not design.get("openSite",false):
  paving="romanTravertine"
 elif period in [1,2] and ornament in ["aegeanCivic","romanCivic"] and not design.get("openSite",false):
  paving="aegeanSlab" if period==1 else "romanMosaic" if name=="house" else "romanTravertine"
 elif period>=4 and ornament in ["dock","factory","modern"] and not design.get("openSite",false) and not design.get("pier") is Dictionary:
  paving="pavingSetts" if period<=5 else "boardConcrete"
 elif era==1 and design.get("bronzePrestige",false) and design.get("build","")!="tower" and (not design.get("openSite",false) or design.get("id","")=="mason@1"):
  paving="paving"
 var paved:=not paving.is_empty()
 var mesh:=YardSurface.surface(outline,paved)
 if mesh==null:return
 if paved:
  mesh.surface_set_material(0,YardSurface.paving(material_for(paving)))
 elif design.has("lotOrigin"):
  mesh.surface_set_material(0,HomeFinishes.ground(design,texture_variant) if era>0 and name=="house" else DomesticYard.soil_material(false))
 else:
  mesh.surface_set_material(0,DomesticYard.work_soil(false) if design.has("historicalPlanV1") else DomesticYard.soil_material(false))
 var node:=MeshInstance3D.new()
 node.name="CourtyardPaving" if paved else "WeatheredYard"
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 node.mesh=mesh
 add_child(node)
 if not paved and Period.age_of(str(design.get("id","")))<=3:
  var verge:=YardSurface.verge(outline,design,floors,origin,texture_variant,routes)
  if verge:add_child(verge)

func classical_bounds(room: Dictionary,design: Dictionary) -> Dictionary:
 var polygon:=Plan.room_polygon(room);var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
 for p in polygon:lo=lo.min(p);hi=hi.max(p)
 var sides: Dictionary={"n":0.0,"s":0.0,"w":0.0,"e":0.0}
 if room.get("type","")=="rect" and design.get("build","wall")=="wall" and design.get("porch","none")!="none" and not design.get("rooms",[]).is_empty() and design.rooms[0]==room:
  if design.porch=="all":sides={"n":1.3,"s":1.3,"w":1.3,"e":1.3}
  else:
   var p:=Vector2((lo.x+hi.x)/2,hi.y)
   for opening in design.get("openings",[]):
    if opening.get("type")=="door" and opening.get("group")=="outer":p=Plan.point(opening.point);break
   var distances={"n":absf(p.y-lo.y),"s":absf(p.y-hi.y),"w":absf(p.x-lo.x),"e":absf(p.x-hi.x)};var closest: String="n"
   for key in ["s","w","e"]:
    if float(distances[key])<float(distances[closest]):closest=key
   sides[closest]=1.3
 var a:=local(lo)-Vector3(float(sides.w),0,float(sides.n));var b:=local(hi)+Vector3(float(sides.e),0,float(sides.s))
 return {"a":a,"b":b,"sides":sides}

func add_classical_features(design: Dictionary,height: float) -> void:
 var base:=str(design.get("base","none"));var style:=str(design.get("columns","post"));var base_height:=0.33 if base=="steps" else 0.18 if base=="plinth" else 0.0
 for room in design.get("rooms",[]):
  var bounds:=classical_bounds(room,design);var a:Vector3=bounds.a;var b:Vector3=bounds.b;var center:Vector3=(a+b)/2;var w:=b.x-a.x;var d:=b.z-a.z
  if base_height>0:
   if room.get("type")=="round":
    for i in (3 if base=="steps" else 1):
     var radius:=w/2+(0.42-0.14*i if base=="steps" else 0.42);var mesh:=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=0.11 if base=="steps" else 0.18;mesh.radial_segments=40
     var node:=MeshInstance3D.new();node.name="HousePlinth";node.mesh=mesh;node.material_override=material_for("marble" if style in ["doric","ionic"] else "cutstone");node.position=Vector3(center.x,0.055+0.11*i if base=="steps" else 0.09,center.z);add_child(node)
   else:
    for i in (3 if base=="steps" else 1):
     var extra:=0.46-0.14*i if base=="steps" else 0.25;var mesh:=BoxMesh.new();mesh.size=Vector3(w+extra*2,0.11 if base=="steps" else 0.18,d+extra*2)
     var node:=MeshInstance3D.new();node.name="HousePlinth";node.mesh=mesh;node.material_override=material_for("marble" if style in ["doric","ionic"] else "cutstone");node.position=Vector3(center.x,0.055+0.11*i if base=="steps" else 0.09,center.z);add_child(node)
  if room.get("type")=="round":continue
  var sides:Dictionary=bounds.sides;var lines:=[{"a":Vector3(a.x,0,a.z),"b":Vector3(b.x,0,a.z),"side":"n"},{"a":Vector3(b.x,0,a.z),"b":Vector3(b.x,0,b.z),"side":"e"},{"a":Vector3(b.x,0,b.z),"b":Vector3(a.x,0,b.z),"side":"s"},{"a":Vector3(a.x,0,b.z),"b":Vector3(a.x,0,a.z),"side":"w"}];var done: Dictionary={}
  for line in lines:
   if design.get("build","wall")!="open" and float(sides[line.side])<=0:continue
   var length:float=line.a.distance_to(line.b);var count:=maxi(1,roundi(length/1.15))
   for i in count+1:
    var point:Vector3=line.a.lerp(line.b,float(i)/count);var key:="%s:%s" % [roundi(point.x*20),roundi(point.z*20)]
    if done.has(key):continue
    done[key]=true;add_classical_column(point,base_height,height-(0.17 if design.get("roofForm")=="flat" else 0),style)
   if design.get("roofForm")=="flat":fence_box(line.a,line.b,height-0.17,0.17,0.3,"wood")

func add_classical_column(point: Vector3,bottom: float,top: float,style: String) -> void:
 if top<=bottom:return
 if style=="minoan":
  var foot:=MeshInstance3D.new();var foot_mesh:=CylinderMesh.new();foot_mesh.top_radius=0.16;foot_mesh.bottom_radius=0.16;foot_mesh.height=0.05;foot_mesh.radial_segments=14;foot.mesh=foot_mesh;foot.name="ColumnBase";foot.material_override=material_for("minoanBlack");foot.position=point+Vector3.UP*(bottom+0.025);add_child(foot)
  var shaft:=MeshInstance3D.new();var shaft_mesh:=CylinderMesh.new();shaft_mesh.top_radius=0.13;shaft_mesh.bottom_radius=0.09;shaft_mesh.height=maxf(0.01,top-bottom-0.25);shaft_mesh.radial_segments=14;shaft.mesh=shaft_mesh;shaft.name="MinoanShaft";shaft.material_override=material_for("minoanRed");shaft.position=point+Vector3.UP*((bottom+0.05+top-0.2)/2);add_child(shaft)
  var capital:=MeshInstance3D.new();var capital_mesh:=BoxMesh.new();capital_mesh.size=Vector3(0.44,0.07,0.44);capital.mesh=capital_mesh;capital.name="ColumnCapital";capital.material_override=material_for("minoanBlack");capital.position=point+Vector3.UP*(top-0.035);add_child(capital);return
 var stone:bool=style in ["doric","ionic","tuscan"];var material: String="marble" if style in ["doric","ionic"] else "plaster" if style=="tuscan" else "wood"
 var radius:=0.13 if stone else 0.075
 if style=="minoan":radius=0.13
 add_column(point+Vector3.UP*bottom,top-bottom,radius,material)
 var foot:=MeshInstance3D.new();var slab:=BoxMesh.new();slab.size=Vector3(0.38 if stone else 0.26,0.10,0.38 if stone else 0.26);foot.mesh=slab;foot.name="ColumnBase";foot.material_override=material_for("cutstone" if not stone else material);foot.position=point+Vector3.UP*(bottom+0.05);add_child(foot)
 if stone or style=="minoan":
  var cap:=MeshInstance3D.new();var block:=BoxMesh.new();block.size=Vector3(0.42,0.07,0.42);cap.mesh=block;cap.name="ColumnCapital";cap.material_override=material_for(material);cap.position=point+Vector3.UP*(top-0.035);add_child(cap)

func add_open_posts(span: Dictionary,height: float,mediterranean: bool) -> void:
 var a:=local(span.a);var b:=local(span.b);var length:=a.distance_to(b)
 if length<0.016:return
 var count:=maxi(1,roundi(length/(1.15 if mediterranean else 1.3)));var stone:bool=str(span.get("finish","")) in ["stone","cutstone","limestone","brick","plaster"]
 for i in count+1:
  var point:=a.lerp(b,float(i)/count)
  add_column(point,height,0.13 if stone else 0.08,"cutstone" if stone else "wood")
 if not mediterranean:add_pole(a+Vector3.UP*(height-0.05),b+Vector3.UP*(height-0.05),0.07,"wood")

func add_pier(pier: Dictionary,harbor: bool) -> void:
 var start:=local(Plan.point(pier.a));var end:=local(Plan.point(pier.b));var delta:=end-start;var length:=delta.length()
 if length<0.04:return
 var direction:=delta/length;var side:=Vector3(direction.z,0,-direction.x);var half_width:=float(pier.get("halfWidth",17))/Plan.PX_PER_M
 for t in [0.10,0.47,0.92]:
  for sign in [-1,1]:
   var point: Vector3=start.lerp(end,t)+side*half_width*0.85*float(sign)
   var height:=0.46 if harbor else 0.35 if t>0.89 else 0.19;var radius:=0.064 if harbor else 0.032 if t>0.89 else 0.026
   add_pole(point+Vector3.DOWN*0.32,point+Vector3.UP*height,radius,"wood")
 for sign in [-1,1]:
  var offset: Vector3=side*half_width*0.73*float(sign)+Vector3.UP*0.093
  add_pole(start+offset,end+offset,0.034,"wood")
 var count:=maxi(1,ceili(length/(0.20 if harbor else 0.118)))
 for i in count:
  var point: Vector3=start.lerp(end,(i+0.5)/count);var variation:float=(fence_noise(i+31)-0.5)*0.028;point+=side*variation*0.14
  fence_box(point-side*(half_width+variation/2),point+side*(half_width+variation/2),0.118,0.05,length/count-0.006,"wood")

# On a low hut a stock sill can meet the lintel. Lower only the visual
# sill of the small opening and keep the original raised reed skirt.
static func window_band(era:int,style:String,top:float,outer:bool,opening:Dictionary={}) -> Vector2:
 if opening.has("sill"):return Plan.fitted_window(opening,top)
 var band:=Plan.window_span(era,style)
 if outer and era==0 and style in ["hole","slit"]:
  band.x=minf(band.x,maxf(.16,top-.32))
 return band

func add_opening(frame: Dictionary,age: int,wall_height: float,design:Dictionary,kit:Joinery) -> void:
 var era:=mini(age,2)
 var domestic:=kit!=null and frame.has("outward")
 var points: Array=frame.points
 if points.size()<2:return

 if not domestic and earthen_construction and frame.opening.get("style","")=="timberLintel":return
 var a: Vector2=points[0];var b: Vector2=points[1];var widest:=0.0
 for p in points:
  for q in points:
   var d: float=p.distance_squared_to(q)
   if d>widest:a=p;b=q;widest=d
 var first:=local(a);var last:=local(b);var width:=first.distance_to(last)
 if width<0.05:return
 var opening: Dictionary=frame.opening;var door: bool=opening.type=="door";var style:=str(opening.get("style",""));var bottom:=0.0;var top:=wall_height
 if door:
  var doors:=[1.32,1.45,1.60];var curved:=[1.53,1.50,1.62];top=float(curved[era] if frame.get("curved",false) else doors[era])+(0.10 if style=="arched" else 0.08 if style in ["double","loadingDoor"] else 0.0)
 else:
  var span:=window_band(era,style,wall_height,domestic,opening)
  bottom=span.x;top=span.y
 if door and opening.has("head"):top=minf(wall_height-.12,float(opening.head))
 var walk_entry:=StoneEntry.exterior(design,opening)
 if walk_entry:top=StoneEntry.head(style,wall_height)
 if top<=bottom:return
 if not door and age==0 and design.get("id","")=="house" and opening.get("group","")=="outer":
  add_stone_window_frame(first,last,bottom,top)
  if kit!=null:
   for end:Vector3 in [first,last]:
    var sign_x:float=-1. if end==first else 1.
    kit.place("LinenLashing",end+(last-first).normalized()*sign_x*.036+Vector3.UP*(bottom+.042),Vector3(.108,.076,.25),Basis((last-first).normalized(),Vector3.UP,(last-first).normalized().cross(Vector3.UP)),Joinery.HARDWARE)
  return
 if age==0 and not domestic and style=="hide" and kit!=null and frame.has("early_normal"):
  var face:=Joinery.Face.new(kit,(first+last)*.5,frame.early_normal)
  for sign_:float in [-1.,1.]:
   face.piece("TiedHide",sign_*width*.445,top*.522,.205,width*.21,top*.88,.12,Joinery.FRAME)
   face.piece("LinenLashing",sign_*(width*.5+.053),top-.11,.104,.153,.086,.211,Joinery.HARDWARE)
  face.piece("OakRail",0,top-.026,.145,width+.18,.053,.077)
  return
 if style=="colonnade":return # built in the structural batch
 if style=="openWorkshop":
  var normal:=FacadeDetails.exterior({"a":a,"b":b},Plan.plan_geometry(design).floors)
  Openings.workshop_frame(self,first,last,Vector3(normal.x,0,normal.y),maxf(wall_height,top+.21) if walk_entry else wall_height,age)
  return
 if style=="workBay" or (style=="loadingDoor" and opening.has("spanPx")):
  top=StoneEntry.head(style,wall_height) if walk_entry else wall_height-0.16
  fence_box(first,last,top-0.08,0.16,0.23,"wood")
  for jamb in [first,last]:
   add_pole(jamb,jamb+Vector3.UP*top,0.079,"wood")
  return
 if domestic and style not in ["tabernaFront","shopHatch"]:
  if style=="timberLintel" and not walk_entry:top=minf(1.78,wall_height-.13)
  if top>bottom+.038:Openings.build(self,kit,design,frame,first,last,age,bottom,top)
  return
 var radius:=0.049 if door else 0.032
 var frame_finish: String="metalTrim" if style=="pictureWindow" else "wood"
 for endpoint in [first,last]:add_pole(endpoint+Vector3.UP*bottom,endpoint+Vector3.UP*top,radius,frame_finish)
 if iron_family.is_empty() or style!="arched":add_pole(first+Vector3.UP*top,last+Vector3.UP*top,radius,frame_finish)
 if style=="tabernaFront":return
 var axis: Vector3=(last-first).normalized();var side:=Vector3(-axis.z,0,axis.x);var leaf_height:=top-bottom-0.04
 if door:
  if style=="loadingDoor":
   var finish: String="metalTrim" if design_period==6 else "castIron"
   fence_box(first-axis*0.04,last+axis*0.04,top-0.094,0.13,0.31,finish)
   for row in 4:
    fence_box(first,last,top-0.11-float(row)*0.049,0.044,0.085,"corrugation")
   return
  if style=="hide":add_pole(first+Vector3.UP*(top-0.09),last+Vector3.UP*(top-0.09),0.055,"hide");return
  if style=="wattle":
   var end:Vector3=first+(axis*cos(1.5)+side*sin(1.5))*width*0.9
   fence_box(first,end,bottom,leaf_height-0.06,0.045,"weave");return
  if style=="double":
   add_open_leaf(first,axis,side,width/2,bottom,top,1.5,true)
   add_open_leaf(last,-axis,-side,width/2,bottom,top,-1.5,true)
  else:add_open_leaf(first,axis,side,width,bottom,top,1.5,true)
  if style=="arched" and not iron_family.is_empty():
   IronArchitecture.door_arch(self,first,last,top)
  elif style=="arched":
   var mid: Vector3=(first+last)/2
   for i in 7:
    var angle:=PI*i/6;var point:Vector3=mid+axis*(-cos(angle)*(width/2+0.06));var stone_y: float=top+sin(angle)*width*0.32
    for sign in [-1,1]:fence_box(point+side*float(sign)*0.1-axis*0.065,point+side*float(sign)*0.1+axis*0.065,stone_y-0.06,0.12,0.06,"cutstone")
  return
 fence_box(first-axis*0.0425,last+axis*0.0425,bottom-0.0405,0.057,0.265,frame_finish)
 if style=="shopHatch":
  # The lower shutter folds out as a counter. The sill stays a solid wall.
  var outward:=FacadeDetails.exterior({"a":a,"b":b},Plan.plan_geometry(design).floors)
  var normal:=Vector3(outward.x,0,outward.y)
  if age in [1,2,3] and kit!=null:
   var hatch:=Joinery.Face.new(kit,(first+last)*.5,normal)
   hatch.piece("HatchCounter",0,bottom-.199,.23,width+.14,.37,.55)
  else:
   fence_box(first+normal*.23-axis*.07,last+normal*.23+axis*.07,bottom-.055,.075,.55,"wood")
   for jamb in [first,last]:
    add_pole(jamb+normal*.11+Vector3.UP*(bottom-.38),jamb+normal*.45+Vector3.UP*(bottom-.065),.035,"wood")
  add_open_leaf(first,-axis,normal,width*.5,bottom,top,.25,false)
  add_open_leaf(last,axis,normal,width*.5,bottom,top,.25,false)
 elif style=="shutter":
  add_open_leaf(first,-axis,-side,width/2,bottom,top,0.45,false)
  add_open_leaf(last,axis,side,width/2,bottom,top,-0.45,false)
 elif style in ["lattice","archwin","tallLattice"]:
  if style=="archwin" and design_period==2:
   var center:=(first+last)/2.0
   var curve:=minf(0.18,width*0.33)
   # Rounded bond of fired bricks stands proud of the wall around the opening.
   for direction in [-1.0,1.0]:
    var offset: Vector3=side*float(direction)*0.108
    for i in 9:
     var left_theta:=PI*float(i)/9
     var right_theta:=PI*float(i+1)/9
     var arch_a:=center+offset+axis*cos(left_theta)*(width/2.0+0.04)+Vector3.UP*(top-0.04+sin(left_theta)*curve)
     var arch_b:=center+offset+axis*cos(right_theta)*(width/2.0+0.04)+Vector3.UP*(top-0.04+sin(right_theta)*curve)
     fascia(arch_a,arch_b,"romanBrick",0.084)
     get_child(get_child_count()-1).name="ArchVoussoir"
  for i in range(1,4):
   var point:=first.lerp(last,float(i)/4);add_pole(point+Vector3.UP*bottom,point+Vector3.UP*top,0.009,"wood")
   var y:=lerpf(bottom,top,float(i)/4);add_pole(first+Vector3.UP*y,last+Vector3.UP*y,0.009,"wood")

# These four pieces line the wall thickness without filling the light opening.
# On curved houses the frame follows the chord of the full aperture.
func add_stone_window_frame(first:Vector3,last:Vector3,sill:float,head:float)->void:
 var axis:=(last-first).normalized()
 var width:=first.distance_to(last)
 var jamb:=minf(.070,width*.20)
 var span_first:=first-axis*(jamb+.022)
 var span_last:=last+axis*(jamb+.022)
 fence_box(span_first,span_last,sill-.067,.070,.305,"wood")
 get_child(get_child_count()-1).name="StoneWindowSill"
 fence_box(span_first,span_last,head-.008,.066,.247,"wood")
 get_child(get_child_count()-1).name="StoneWindowHead"
 for ends:Array in [[first-axis*jamb,first+axis*.006],[last-axis*.006,last+axis*jamb]]:
  fence_box(ends[0],ends[1],sill-.004,head-sill+.014,.211,"wood")
  get_child(get_child_count()-1).name="StoneWindowJamb"

func add_open_leaf(hinge: Vector3,axis: Vector3,side: Vector3,width: float,bottom: float,top: float,angle: float,door: bool) -> void:
 var direction: Vector3=axis*cos(angle)+side*sin(angle);var end: Vector3=hinge+direction*width;var height:=top-bottom-0.04
 var boards:=maxi(2,roundi(width/0.11))
 for i in boards:
  var a:=hinge.lerp(end,float(i)/boards);var b:=hinge.lerp(end,float(i+1)/boards);fence_box(a,b,bottom+0.02,height,0.035,"wood")
 for y in [bottom+0.18,top-0.2]:fence_box(hinge.lerp(end,0.04),hinge.lerp(end,0.96),float(y)-0.03,0.06,0.065,"wood")
 if door:add_pole(hinge.lerp(end,0.05)+Vector3.UP*(bottom+0.25),hinge.lerp(end,0.95)+Vector3.UP*(top-0.25),0.025,"wood")

func fence_box(a: Vector3,b: Vector3,bottom: float,height: float,depth: float,style: String) -> void:
 var diff:=b-a;diff.y=0
 if diff.length()<0.001 or height<=0:return
 var mesh:=BoxMesh.new();mesh.size=Vector3(diff.length(),height,depth)
 var node:=MeshInstance3D.new();node.name="FencePart";node.set_meta("period_static","carpentry");node.mesh=mesh;node.material_override=material_for(style);node.position=(a+b)/2+Vector3.UP*(bottom+height/2);node.rotation.y=-atan2(diff.z,diff.x);add_child(node)

func fence_noise(index: int) -> float:
 var n:=sin(index*79.32+17)*43758.54
 return n-floor(n)

func add_fence(fence: Dictionary,index: int,stair: Dictionary={}) -> void:
 var from:=local(Plan.point(fence.a));var to:=local(Plan.point(fence.b));var delta:=to-from;var length:=delta.length()
 if length<0.04:return
 var axis:=delta/length;var side:=Vector3(-axis.z,0,axis.x);var kind:=str(fence.kind)
 if fence.get("domesticWall",false):
  fence_box(from,to,-.12,1.30,.26,"aegeanPlaster" if design_period==1 else "romanStucco" if design_period==2 else "stone")
  fence_box(from,to,1.18,.10,.32,"aegeanSlab" if design_period==1 else "romanTravertine" if design_period==2 else "cutstone")
  return
 if kind=="gateLine":add_gate(fence);return
 if not iron_family.is_empty() and kind in ["highStone","stoneLine"]:
  IronArchitecture.fortified_edge(self,fence,from,to,stair)
  return
 if kind=="highStone":
  if bronze_family=="fort":
   BronzeSites.fort_wall(self,from,to,fence,stair)
   return
  fence_box(from,to,-0.09,2.21,1.34,"stone");fence_box(from,to,2.145,0.15,1.4,"cutstone")
  if design_period in [1,2,3]:
   var buttresses:=maxi(1,floori(length/2.1))
   for panel in buttresses+1:
    var at:=from.lerp(to,float(panel)/buttresses)
    fence_box(at-axis*0.19,at+axis*0.19,-0.04,2.17,1.55,"stone")
    fence_box(at-axis*0.25,at+axis*0.25,2.11,0.17,1.64,"cutstone")
  for sign in [-1,1]:
   var offset:Vector3=side*sign*0.755
   if not stair.is_empty() and stair.wall==fence and int(stair.side)==sign:
    var center:float=from.distance_to(local(stair.opening))/length;var gap:float=float(stair.landingWidth)/Plan.PX_PER_M*0.45/length
    var lo:=clampf(center-gap,0,1);var hi:=clampf(center+gap,0,1)
    if lo>0.001:fence_box(from+offset,from.lerp(to,lo)+offset,2.22,1.07,0.17,"stone")
    if hi<0.999:fence_box(from.lerp(to,hi)+offset,to+offset,2.22,1.07,0.17,"stone")
   else:fence_box(from+offset,to+offset,2.22,1.07,0.17,"stone")
  return
 if kind=="stoneLine":fence_box(from,to,-0.025,0.675,0.48,"stone");return
 var base:=0.0
 if kind=="rampart":
  var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material_for("sod"));var pts:=[]
  for end in [from,to]:
   for point in [Vector2(-1.25,-0.02),Vector2(-0.42,0.95),Vector2(0.42,0.95),Vector2(1.25,-0.02)]:pts.append(end+side*point.x+Vector3.UP*point.y)
  for pair in [[0,1],[1,2],[2,3]]:
   for vertex in [pair[0],pair[1],pair[1]+4,pair[0],pair[1]+4,pair[0]+4]:surface.set_uv(Vector2(pts[vertex].x,pts[vertex].z));surface.add_vertex(pts[vertex])
  for vertex in [0,1,2,0,2,3,4,6,5,4,7,6]:surface.set_uv(Vector2(pts[vertex].x,pts[vertex].z));surface.add_vertex(pts[vertex])
  surface.generate_normals();var node:=MeshInstance3D.new();node.name="EarthRampart";node.mesh=surface.commit();add_child(node);kind="palisadeLine";base=0.90
 var tall:=kind=="palisadeLine";var count:=maxi(1,ceili(length/(0.175 if tall else 0.82)))
 if fence.get("stoneBase",false):fence_box(from,to,0,0.28,0.40,"stone")
 for i in count+1:
  var t:=float(i)/count;var height:float=(1.50 if fence.get("stoneBase",false) else 1.57)+fence_noise(i+index*31)*0.076 if tall else 0.77+fence_noise(i+index*31)*0.075
  var point:=from.lerp(to,t)+Vector3.UP*base;var radius:=length/count*0.53 if tall else 0.060
  add_column(point-Vector3.UP*0.016,height+0.016,radius,"wood")
  if tall:
   var shape:=CylinderMesh.new();shape.top_radius=0;shape.bottom_radius=radius;shape.height=0.17;shape.radial_segments=7
   var node:=MeshInstance3D.new();node.name="PalisadeTip";node.mesh=shape;node.material_override=material_for("wood");node.position=point+Vector3.UP*(height+0.075);add_child(node)
 for height in ([0.46,1.09] if tall else [0.30,0.63]):
  var offset:Vector3=side*(0.095 if tall else 0.031)+Vector3.UP*(base+float(height));add_pole(from+offset,to+offset,0.046 if tall else 0.037,"wood")

func add_gate(gate: Dictionary) -> void:
 var profile:=Fence.gate_profile(gate)
 if float(profile.size)<0.16:return
 var a:=local(Plan.point(gate.a));var b:=local(Plan.point(gate.b));var axis:Vector3=(b-a).normalized();var side:=Vector3(-axis.z,0,axis.x);var center:Vector3=(a+b)/2
 var jamb:=float(profile.jamb);var height:=float(profile.height);var field:=bool(profile.field);var stone:=bool(profile.stone);var depth:=1.04 if stone else 0.22 if field else 0.34
 for sign in [-1,1]:
  var point: Vector3=center+axis*float(sign)*(float(profile.size)*0.5-jamb*0.47);var post_height:=height+0.12 if stone else height+0.20 if field else height+0.38
  fence_box(point-axis*jamb*0.61,point+axis*jamb*0.61,0,post_height,depth,"stone" if stone else "wood")
 if not field:fence_box(a,b,height+0.215,0.17,0.28,"stone" if stone else "wood")
 for i in 2:
  var first:=local(profile.hinges[i]);var last:=local(profile.tips[i]);var length:=first.distance_to(last);var leaf_height:=height*0.82 if field else height-0.12
  if length<0.05:continue
  if not field:
   var count:=maxi(3,ceili(length/0.13))
   for j in count:
    var left:=first.lerp(last,float(j)/count);var right:=first.lerp(last,float(j+1)/count);var h:=leaf_height+(fence_noise(i*37+j)-0.5)*0.046;fence_box(left,right,0.057,h,0.072,"wood")
  else:
   for t in [0.13,0.49,0.86]:add_column(first.lerp(last,t)+Vector3.UP*0.055,leaf_height,0.031,"wood")
  for y in [leaf_height*0.26,leaf_height*0.78]:fence_box(first,last,y-0.04,0.058 if field else 0.081,0.10,"wood")
  add_pole(first.lerp(last,0.04)+Vector3.UP*leaf_height*0.23,first.lerp(last,0.95)+Vector3.UP*leaf_height*0.80,0.04,"wood")

func polygons_overlap(a: PackedVector2Array,b: PackedVector2Array) -> bool:
 if a.size()<3 or b.size()<3:return false
 for p in a:
  if Plan.inside(p,b):return true
 for p in b:
  if Plan.inside(p,a):return true
 for x in Plan.edges(a):
  for y in Plan.edges(b):
   if not Plan.crosses(x.a,x.b,y.a,y.b).is_empty() and not Plan.crosses(y.a,y.b,x.a,x.b).is_empty():return true
 return false

# A field is an open plot rather than a roofed building. Its selected crop
# and edge are part of the saved design and must also appear in the preview.
func add_field(plot: Array,field: Dictionary) -> void:
 if plot.size()<3:return
 var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
 for point in plot:
  var p:=local(Plan.point(point));low=low.min(Vector2(p.x,p.z));high=high.max(Vector2(p.x,p.z))
 var size:=high-low
 if size.x<0.1 or size.y<0.1:return
 set_meta("field_bounds",Rect2(low,size))
 var center:=(low+high)/2;var margin:=minf(0.6 if field.get("edge","")=="ditch" else 0.44 if field.get("edge","")=="rail" else 0.4,minf(size.x,size.y)*0.2)
 var soil:=MeshInstance3D.new();var base:=BoxMesh.new();base.size=Vector3(size.x-2*margin,0.045,size.y-2*margin);soil.mesh=base;soil.material_override=DomesticYard.tilled_soil(0);soil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;soil.position=Vector3(center.x,0,center.y);soil.name="FieldSoil";add_child(soil)
 var crop:=str(field.get("crop","barley"))
 set_meta("field_crop",crop)
 var inner:=size-Vector2.ONE*margin*2;var broad:=crop=="beans";var lanes:=2 if broad else 3
 var rows:=clampi(roundi(inner.y/(0.44 if broad else 0.53)),1,32);var pitch:=inner.y/rows
 add_field_furrows(center,inner,rows)
 if crop!="fallow":
  var colors={"barley":"c3a15c","wheat":"cbaa59","rye":"b2aa69","beans":"779948"}
  var crop_material:=ShaderMaterial.new();crop_material.shader=preload("res://scripts/wind_crop.gdshader");crop_material.set_shader_parameter("crop_tint",Color(str(colors.get(crop,"b79b55"))))
  var leaf_colors={"barley":"918447","wheat":"8f7c42","rye":"73794a","beans":"51723d"}
  var leaf_material:=ShaderMaterial.new();leaf_material.shader=preload("res://scripts/wind_crop.gdshader");leaf_material.set_shader_parameter("crop_tint",Color(str(leaf_colors.get(crop,"78814c"))))
  var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(leaf_material)
  var heads:=SurfaceTool.new();heads.begin(Mesh.PRIMITIVE_TRIANGLES);heads.set_material(crop_material)
  var columns:=clampi(roundi(inner.x/(0.26 if broad else 0.19)),1,maxi(1,floori(1140.0/(rows*lanes))))
  var heights={"barley":0.46,"wheat":0.55,"rye":0.63,"beans":0.27}
  for row in rows:
   for lane in lanes:
    for col in columns:
     var k:=73+row*307+col*23+lane*887
     if fence_noise(k+18)<0.054:continue
     var x:=((col+0.5+(fence_noise(k)-0.5)*0.68+(lane-(lanes-1)/2.0)*0.21)/columns-0.5)*inner.x
     var lateral:float=(lane-(lanes-1)/2.0)*(0.22 if broad else 0.15)+(fence_noise(k+3)-0.5)*0.14
     var shift:=pitch*(0.051*sin(x*4.3+row*0.85)+0.032*sin(x*8.8-row))
     var z:float=(row+0.5)*pitch-inner.y/2+lateral*pitch+shift
     var height:float=float(heights.get(crop,0.46))*(0.74+fence_noise(k+5)*0.46)
     var root:=Vector3(center.x+x,0.06,center.y+z);var tip:=root+Vector3((fence_noise(k+6)-0.5)*0.09,height,(fence_noise(k+7)-0.5)*0.12)
     var angle:=fence_noise(k+16)*TAU;var direction:=Vector3(cos(angle),0,sin(angle));var perpendicular:=Vector3(-direction.z,0,direction.x)
     if broad:
      for j in 5:
       var theta:=j*TAU/5+angle;var axis:=Vector3(cos(theta),0,sin(theta));var sideways:=Vector3(-axis.z,0,axis.x)
       var end:=root+axis*height*0.62+Vector3.UP*height*0.58;var middle:=root.lerp(end,0.6)+Vector3.UP*height*0.37
       add_field_quad(surface,root,middle-sideways*height*0.22,end,middle+sideways*height*0.22)
     else:
      for vertex:Vector3 in [root-direction*0.006,root+direction*0.006,tip]:add_crop_vertex(surface,vertex)
      for sign_ in [-1.0,1.0]:
       var stem:=root.lerp(tip,0.36 if sign_>0 else 0.62);var bend:Vector3=stem+direction*sign_*0.054+Vector3.UP*0.055
       add_field_quad(surface,stem,bend-perpendicular*0.013,bend+direction*sign_*0.079-Vector3.UP*0.023,bend+perpendicular*0.013)
      var length:=0.151 if crop=="wheat" else 0.124;var half:=0.016 if crop=="rye" else 0.022;var awn:=0.081 if crop=="barley" else 0.053 if crop=="rye" else 0.022
      for axis in [direction,perpendicular]:
       var bottom:Vector3=tip-axis*0.014-Vector3.UP*length*0.60;var peak:Vector3=tip+axis*0.012+Vector3.UP*length*0.32
       add_field_quad(heads,bottom,tip+axis*half-Vector3.UP*length*0.30,tip+axis*0.011+Vector3.UP*length*0.34,tip-axis*half-Vector3.UP*length*0.25)
       for vertex:Vector3 in [peak-axis*0.009,peak+axis*0.009,peak+axis*0.023+Vector3.UP*awn]:add_crop_vertex(heads,vertex)
  surface.generate_normals();var plants:=MeshInstance3D.new();plants.name="FieldPlants";plants.mesh=surface.commit();add_child(plants)
  if not broad:heads.generate_normals();var ears:=MeshInstance3D.new();ears.name="FieldEars";ears.mesh=heads.commit();add_child(ears)
 var corners:=[Vector3(low.x,0,low.y),Vector3(high.x,0,low.y),Vector3(high.x,0,high.y),Vector3(low.x,0,high.y)]
 var edge:=str(field.get("edge","ridge"))
 add_field_margin(low,high,margin,edge)
 for i in 4:
  var a:Vector3=corners[i];var b:Vector3=corners[(i+1)%4]
  if edge=="rail":
   if i==2 and a.distance_to(b)>2.5:
    var gap:=0.54/a.distance_to(b);add_field_rail(a,a.lerp(b,0.5-gap));add_field_rail(a.lerp(b,0.5+gap),b)
   else:add_field_rail(a,b)
  elif edge=="stones":
   var count:=floori(a.distance_to(b)/0.31);var stone_mesh:=SphereMesh.new();stone_mesh.radius=0.06;stone_mesh.height=0.07;stone_mesh.radial_segments=7;stone_mesh.rings=4
   for j in count:
    var n:=j+i*31
    if fence_noise(n+9)<0.19:continue
    var t:float=(j+0.5+(fence_noise(n)-0.5)*0.60)/count
    var point:Vector3=a.lerp(b,t);var inward:=Vector3(center.x-point.x,0,center.y-point.z).normalized();point+=inward*margin*0.4;point.y=0.04
    var stone:=MeshInstance3D.new();stone.name="FieldStone";stone.mesh=stone_mesh;stone.material_override=material_for("stone");stone.position=point;add_child(stone)

func add_field_quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
 for point:Vector3 in [a,b,c,a,c,d]:add_crop_vertex(surface,point)

func add_crop_vertex(surface: SurfaceTool,point: Vector3) -> void:
 # The original height survives conformance to hills.
 surface.set_uv(Vector2(0,point.y))
 surface.add_vertex(point)

func add_field_rail(a: Vector3,b: Vector3) -> void:
 var rings:=maxi(1,ceili(a.distance_to(b)/.17))
 add_pole(a+Vector3.UP*0.3,b+Vector3.UP*0.3,0.035,"wood")
 var rail:MeshInstance3D=get_child(get_child_count()-1)
 rail.name="FieldRail";rail.set_meta("field_rail",true);rail.mesh.rings=rings
 add_pole(a+Vector3.UP*0.6,b+Vector3.UP*0.6,0.035,"wood")
 get_child(get_child_count()-1).mesh.rings=rings
 var posts:=maxi(1,ceili(a.distance_to(b)/0.8))
 for j in posts+1:add_column(a.lerp(b,float(j)/posts),0.75,0.05,"wood")

func add_field_margin(low: Vector2,high: Vector2,margin: float,edge: String) -> void:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 surface.set_material(DomesticYard.tilled_soil(1))
 var ditch:=edge=="ditch";var ridge:=edge=="ridge"
 # The turned earth ends in a low bank that runs out into the grass, never in a line.
 var far:=-.14 if edge=="rail" else -.62          # the bank stays inside a fence
 var sections:=[Vector2(far,-.052),Vector2(lerpf(far,.24,.55),-.046),Vector2(.24,.020 if ditch else .024 if ridge else -.022),Vector2(.52,-.046 if ditch else .054 if ridge else -.012),Vector2(.76,-.030 if ditch else .036 if ridge else .004),Vector2(1.06,.020)]
 var outer:=[Vector2(low.x,low.y),Vector2(high.x,low.y),Vector2(high.x,high.y),Vector2(low.x,high.y)]
 var inner:=[low+Vector2(margin,margin),Vector2(high.x-margin,low.y+margin),high-Vector2(margin,margin),Vector2(low.x+margin,high.y-margin)]
 for side in 4:
  var a:Vector2=outer[side];var b:Vector2=outer[(side+1)%4];var ia:Vector2=inner[side];var ib:Vector2=inner[(side+1)%4]
  var length:=a.distance_to(b);var steps:=maxi(2,ceili(length/0.15))
  var cross=func(t:float,f:float,h:float) -> Vector3:
   var wobble:float=(sin(t*length*2.3+side*1.7)*0.30+sin(t*length*5.9+side)*0.16)*sin(PI*t)*clampf(1-f,0,1)
   var p:=a.lerp(b,t).lerp(ia.lerp(ib,t),f+wobble)
   return Vector3(p.x,h+0.010*sin(t*length*6.3+side)*sin(PI*t)*sin(f*PI),p.y)
  for j in steps:
   var t0:=float(j)/steps;var t1:=float(j+1)/steps
   for k in range(1,sections.size()):
    var first:Vector2=sections[k-1];var last:Vector2=sections[k]
    var tint:=.32 if ditch and (k==3 or k==4) else .03+fence_noise(side*331+j*11+k)*.12
    var color:=Color("f9f1e4").lerp(Color("81705d"),tint)
    var points:=[cross.call(t0,first.x,first.y),cross.call(t1,first.x,first.y),cross.call(t1,last.x,last.y),cross.call(t0,last.x,last.y)]
    for index in [0,1,2,0,2,3]:
     var p:Vector3=points[index]
     var way:float=first.x if index in [0,1] else last.x
     var damp:=.24*(1.-absf(way-.62)/.34) if ditch and absf(way-.62)<.34 else 0.
     var paint:=Color(color.r,color.r,color.r+damp,smoothstep(far,.45,way))
     surface.set_color(paint);surface.set_uv(Vector2(p.x,p.z)*0.48);surface.add_vertex(p)
 surface.generate_normals();var border:=MeshInstance3D.new();border.name="FieldBorder";border.mesh=surface.commit();border.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(border)

func add_field_furrows(center: Vector2,size: Vector2,rows: int) -> void:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 surface.set_material(DomesticYard.tilled_soil(2))
 var pitch:=size.y/rows;var cuts:=clampi(ceili(size.x/0.19),5,48)
 var profile:=[Vector2(-0.5,0),Vector2(-0.32,0.025),Vector2(-0.15,0.058),Vector2(0,0.079),Vector2(0.16,0.061),Vector2(0.34,0.027),Vector2(0.5,0)]
 for row in rows:
  var z_center:float=(row+0.5)*pitch-size.y/2
  var point=func(x:float,t:float,h:float) -> Vector3:
   var shift:=pitch*(0.051*sin(x*4.3+row*0.85)+0.032*sin(x*8.8-row))
   return Vector3(center.x+x,0.009+h*clampf((size.x/2-absf(x))/0.29,0,1),center.y+z_center+t*pitch+(1-2*absf(t))*shift)
  for j in cuts:
   var x0:=size.x*(float(j)/cuts-0.5);var x1:=size.x*(float(j+1)/cuts-0.5)
   for k in range(1,profile.size()):
    var pa:Vector2=profile[k-1];var pb:Vector2=profile[k]
    var tint:float=(1-absf(k-3.5)/3.5)*0.79+fence_noise(73+row*27+j*7+k)*0.13
    var color:=Color("b8a18e").lerp(Color("f9f1e4"),tint)
    var points:=[point.call(x0,pa.x,pa.y),point.call(x0,pb.x,pb.y),point.call(x1,pb.x,pb.y),point.call(x1,pa.x,pa.y)]
    for index in [0,1,2,0,2,3]:
     var p:Vector3=points[index];surface.set_color(color);surface.set_uv(Vector2(p.x,p.z)*0.48);surface.add_vertex(p)
 surface.generate_normals();var furrows:=MeshInstance3D.new();furrows.name="FieldFurrows";furrows.mesh=surface.commit();furrows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(furrows)

func add_floor(poly: PackedVector2Array,height:=0.008,gallery:=false,tiles:=false) -> void:
 if poly.size()<3:return
 var triangles:=Geometry2D.triangulate_polygon(poly)
 if triangles.is_empty():return
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 if tiles:
  surface.set_material(HomeFinishes.surface("terracotta",texture_variant))
 elif earthen_construction:
  surface.set_material(HomeMaterials.get_finish("earth",texture_variant))
 elif not iron_family.is_empty() and iron_family not in ["house","trade","civic","scribe"]:
  surface.set_material(IronMaterials.get_finish("clayFloor",texture_variant))
 else:
  surface.set_material(material_for(Period.ROOM_FLOORS[clampi(design_period,0,6)]))
 for i in triangles:
  var p:=poly[i];surface.set_normal(Vector3.UP);surface.set_uv(p/Plan.PX_PER_M*0.54);surface.add_vertex(local(p,height))
 var node:=MeshInstance3D.new();node.name="HouseFloor";node.mesh=surface.commit();node.set_meta("upper_gallery",gallery);add_child(node)

func wall_width(span: Dictionary) -> float:
 return (0.28 if earthen_construction else 0.19) if span.group == "outer" else 0.115

func wall_thickness(span: Dictionary) -> float:
 if span.has("outward"):
  return .19 if span.flush else Profiles.get_section(span.finish).foot
 return wall_width(span) * (0.37 if span.finish in ["wood", "stave", "bamboo", "weave"] else 1.0)

func add_wall(span: Dictionary,low: float,high: float) -> void:
 if high<=low:return
 var a:=local(span.a);var b:=local(span.b);var delta:=b-a
 if delta.length()<0.016:return
 var style:=str(span.finish);var width:=wall_width(span)
 var box := BoxMesh.new()
 box.size = Vector3(delta.length(), high - low, wall_thickness(span))
 var cut: Vector2 = span.get("miter", Vector2.ZERO)
 var node := MeshInstance3D.new()
 node.name = "HouseWall"
 node.set_meta("period_static", "wall")
 node.material_override = material_for(style)
 node.position = (a + b) / 2 + Vector3.UP * ((low + high) / 2)
 node.rotation.y = -atan2(delta.z, delta.x)
 if earthen_construction and style == "aegeanPlaster":
  node.mesh = HomeStructure.plaster_mesh(box, node.transform, span.group == "outer" and low < 1.0, cut, span.has("craft_normal"))
  if span.has("outward"):
   node.mesh.surface_set_material(0,node.material_override)
   node.material_override=null
  node.transform = Transform3D.IDENTITY
 elif span.has("outward"):
  node.mesh=Profiles.mesh(box,cut,node.transform,span)
  # A mesh surface material allows the near-view relief pass to take
  # precedence. An instance-wide material_override would mask that pass.
  node.mesh.surface_set_material(0,Profiles.material(node.material_override,style,texture_variant))
  node.material_override=null
 else:
  node.mesh = WallJoints.miter_box(box, cut) if not cut.is_zero_approx() else box
 add_child(node)
 if wall_craft and span.has("craft_normal"):
  wall_craft.draw(span,a,b,box.size.z,low,high)
  # This elevation already has both sides and end grain on its logs.
  if style in ["wood","stave","bamboo"]:return
 if style=="wood":
  var rows:=maxi(1,roundi((high-low)/0.19));var row_height:float=(high-low)/rows
  for i in rows:
   var y:=low+(i+0.5)*row_height
   add_pole(a+Vector3.UP*y,b+Vector3.UP*y,row_height*0.53,"wood")
   get_child(get_child_count()-1).name="HouseWallLog"
 elif style in ["stave","bamboo"]:
  var count:=maxi(1,roundi(delta.length()/(0.061 if style=="bamboo" else 0.2)))
  var radius:float=delta.length()/count*0.49
  for i in count:
   var p:=a.lerp(b,(i+0.5)/count)
   add_pole(p+Vector3.UP*low,p+Vector3.UP*high,radius,"bamboo" if style=="bamboo" else "wood")
   get_child(get_child_count()-1).name="HouseWallStave"
 elif style=="weave":add_woven_wall(a,b,low,high,width)
 elif style in ["halftimber","medievalLime"]:
  var side:=Vector3(-delta.z,0,delta.x).normalized();var posts:=maxi(1,roundi(delta.length()))
  for sign_ in [-1.0,1.0]:
   if span.has("craft_normal") and side.dot(span.craft_normal)*sign_>0.:continue
   var offset:Vector3=side*sign_*(width/2+0.012)
   for y in [low+0.03,high-0.03]:add_wall_brace(a+offset+Vector3.UP*y,b+offset+Vector3.UP*y,0.035)
   for i in posts+1:
    var p:=a.lerp(b,float(i)/posts)+offset
    add_wall_brace(p+Vector3.UP*low,p+Vector3.UP*high,0.035)
    if i<posts:
     var q:=a.lerp(b,float(i+1)/posts)+offset
     add_wall_brace((p if i%2==1 else q)+Vector3.UP*(low+0.05),(q if i%2==1 else p)+Vector3.UP*(high-0.05),0.028)

func add_wall_brace(a: Vector3,b: Vector3,radius: float) -> void:
 if a.distance_to(b)<0.001:return
 add_pole(a,b,radius,"wood");get_child(get_child_count()-1).name="HouseWallBrace"

func add_woven_wall(a: Vector3,b: Vector3,low: float,high: float,width: float,end_high:=NAN) -> void:
 if is_nan(end_high):end_high=high
 var length:=a.distance_to(b)
 if length<0.025 or maxf(high,end_high)-low<0.035:return
 var axis:Vector3=(b-a).normalized();var side:=Vector3(-axis.z,0,axis.x)
 var bays:=maxi(1,roundi(length/0.22));var courses:=maxi(1,roundi((maxf(high,end_high)-low)/0.052));var segments:=bays*5;var sides:=5
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material_for("wood"))
 for course in courses:
  var radius:=0.016+fence_noise(course*47+2)*0.008
  var y:=lerpf(low,maxf(high,end_high),(course+0.5)/courses)
  var u0:=0.0;var u1:=1.0
  if y>minf(high,end_high):
   var crossing:=clampf((y-high)/(end_high-high),0,1)
   if end_high>high:u0=crossing
   else:u1=crossing
  if (u1-u0)*length<radius:continue
  var sample=func(step: int,ring: int) -> Vector3:
   var u:=lerpf(u0,u1,float(step)/segments);var theta:=float(ring)/sides*TAU
   var weave:=cos(u*bays*PI+course*PI);var bend:=sin(u*12+fence_noise(course*47)*6)*0.009+sin(u*31+course*47)*0.004
   return a.lerp(b,u)+Vector3.UP*(y+bend+cos(theta)*radius)+side*(weave*(width*0.40+0.012)+sin(theta)*radius)
  for step in segments:
   for ring in sides:
    var points:=[sample.call(step,ring),sample.call(step+1,ring),sample.call(step,ring+1),sample.call(step+1,ring+1)]
    var uv:=[Vector2(float(step)/segments*length*3.2,float(ring)/sides*0.28),Vector2(float(step+1)/segments*length*3.2,float(ring)/sides*0.28),Vector2(float(step)/segments*length*3.2,float(ring+1)/sides*0.28),Vector2(float(step+1)/segments*length*3.2,float(ring+1)/sides*0.28)]
    for index in [3,2,1,2,0,1]:surface.set_uv(uv[index]);surface.add_vertex(points[index])
 surface.generate_normals();var mesh:=MeshInstance3D.new();mesh.name="HouseWovenBranches";mesh.mesh=surface.commit();add_child(mesh)
 for i in bays+1:
  var u:=float(i)/bays;var p:=a.lerp(b,u)
  add_pole(p+Vector3.UP*low,p+Vector3.UP*lerpf(high,end_high,u),width*0.28,"wood")

# The roof surface and reed courses follow the source designer's sampling;
# vents and finer era-specific roof details remain to be ported.
# A convex free-form room can carry a hipped roof with one face per outer wall.
func add_hipped_polygon(room: Dictionary,design: Dictionary,lift: float,eave_openings: Array) -> void:
 var outline:=Plan.room_polygon(room)
 var center:=roof_center(outline)
 var rim:=PackedVector3Array()
 var wall_top:=0.88+lift
 var peak:=local(center,wall_top+float(design.get("roofHeight",100))/100.0)
 if design.get("id","")=="house":
  for p in outline:rim.append(local(center.lerp(p,1.34),wall_top*0.5))
  var profile:=stone_roof_profile(wall_top+0.07,0.16,eave_openings)
  for i in rim.size():
   add_stone_roof_slope([rim[i],rim[(i+1)%rim.size()],peak,peak],profile)
  return
 for p in outline:
  rim.append(local(p+(p-center).normalized()*17.0,wall_top+0.035))
 var cover:=SurfaceTool.new()
 cover.begin(Mesh.PRIMITIVE_TRIANGLES)
 cover.set_material(roof_surface_material())
 for i in rim.size():
  roof_panel(cover,rim[i],rim[(i+1)%rim.size()],peak,peak)
 cover.generate_normals()
 var deck:=MeshInstance3D.new()
 deck.name="RoofDeck";deck.mesh=cover.commit();add_child(deck)

func set_roof_vents(outline: PackedVector2Array,design: Dictionary,floors: Array) -> void:
 roof_vents.clear()
 if outline.is_empty():return
 var bounds:=Rect2(outline[0],Vector2.ZERO)
 for point in outline:bounds=bounds.expand(point)
 bounds=bounds.grow(0.65*Plan.PX_PER_M)
 for item in design.get("items",[])+design.get("groundHearths",[]):
  if item.get("type","") not in ["fire","norseHearth"]:continue
  var fire:=Plan.point(item.point)
  if not bounds.has_point(fire) or (historical_cover and not Plan.inside(fire,outline)):continue
  for floor in floors:
   if not Plan.inside(fire,floor):continue
   var at:=local(fire)
   roof_vents.append(Vector2(at.x,at.z))
   break

func mark_roof_parts(first: int) -> void:
 for index in range(first,get_child_count()):
  var part:=get_child(index)
  if part.get_meta("period_static","")!="eave_wall":part.set_meta("house_roof",true)

func stone_roof_openings(frames: Array,height: float,design:Dictionary) -> Array:
 var openings:=[]
 for frame in frames:
  if frame.opening.get("group","")!="outer" or frame.points.size()<2:continue
  var start:Vector2=frame.points[0]
  var axis:Vector2=(frame.points[1]-start).normalized()
  var low:=0.0
  var high:=0.0
  for point: Vector2 in frame.points:
   var along:float=(point-start).dot(axis)
   low=minf(low,along)
   high=maxf(high,along)
  if high-low<0.01:continue
  var style:=str(frame.opening.get("style",""))
  var head:=Plan.window_span(0,style).y
  if frame.opening.type=="door":
   head=1.32
   if style=="arched":head+=0.10+(high-low)/Plan.PX_PER_M*0.32
   if style in ["double","loadingDoor"]:head+=0.08
   if style=="workBay":head=height-0.16
  var anchor:=local(start+axis*low)
  var walk_entry:bool=StoneEntry.exterior(design,frame.opening) or (has_meta("early_home") and frame.opening.type=="door")
  var is_window:bool=frame.opening.type=="window"
  if walk_entry:head=StoneEntry.head(style,height)
  openings.append({"start":Vector2(anchor.x,anchor.z),"axis":axis,
   "length":(high-low)/Plan.PX_PER_M,"height":head+(.138 if is_window else StoneEntry.ROOF_MARGIN if walk_entry else .055),"walkEntry":walk_entry,"window":is_window})
 return openings

# Lift the actual skirt above the casing, including the projecting exterior
# sill and fringe. The rise follows the window chord, not a room-size notch.
static func stone_window_roof_lift(point:Vector3,openings:Array)->float:
 var result:=point.y
 for opening:Dictionary in openings:
  if not opening.get("window",false):continue
  var offset:=Vector2(point.x,point.z)-Vector2(opening.start)
  var axis:Vector2=opening.axis
  var along:=offset.dot(axis)
  var depth:=absf(offset.cross(axis))
  var past:=maxf(-along,along-float(opening.length))
  var influence:=(1.-smoothstep(.090,.272,past))*(1.-smoothstep(.57,.84,depth))
  result=maxf(result,lerpf(point.y,float(opening.height),influence))
 return result

func stone_roof_profile(shoulder: float,skirt_end: float,openings: Array) -> Callable:
 return func(edge: Vector3,ridge: Vector3,t: float) -> float:
  var eave:=stone_window_roof_lift(edge,openings)
  for opening in openings:
   if opening.get("window",false):continue
   var offset:=Vector2(edge.x,edge.z)-Vector2(opening.start)
   var along:=offset.dot(opening.axis)
   var side:=absf(offset.cross(opening.axis))
   var past_opening:=maxf(-along,along-float(opening.length))
   var blend:float=(1.0-smoothstep(0.035,0.31,past_opening))*(1.0-smoothstep(0.61,0.84,side))
   eave=maxf(eave,lerpf(edge.y,float(opening.height),blend))
  eave=StoneEntry.ceiling(edge,eave,openings)
  var upper_eave:=maxf(shoulder,eave)
  var pitch:=lerpf(eave,upper_eave,pow(t/skirt_end,0.82)) if t<=skirt_end else lerpf(upper_eave,ridge.y,(t-skirt_end)/(1.0-skirt_end))
  var point:=edge.lerp(ridge,t);point.y=pitch
  return StoneEntry.ceiling(point,stone_window_roof_lift(point,openings),openings)

func add_stone_l_joinery(geometry: Dictionary,frames: Array,height: float,design:Dictionary) -> void:
 for arms in WallJoints.right_angles(geometry.walls).values():
  var arm: Dictionary=arms[0]
  var corner:Vector2=arm.edge.a if arm.start else arm.edge.b
  var foot:=local(corner,0.20)
  var top:=foot+Vector3(0.018,height-0.18,-0.012)
  add_pole(foot,top,0.095,"wood")
  get_child(get_child_count()-1).name="StoneHouseCornerPost"
 for frame in frames:
  if frame.opening.get("group","")!="outer" or frame.opening.type!="door" or frame.points.size()<2:continue
  var start:Vector2=frame.points[0]
  var direction:Vector2=(Vector2(frame.points[1])-start).normalized()
  var low:=0.0
  var high:=0.0
  for point: Vector2 in frame.points:
   var along:float=(point-start).dot(direction)
   low=minf(low,along)
   high=maxf(high,along)
  if high-low<0.05*Plan.PX_PER_M:continue
  var edge:={"a":start+low*direction,"b":start+high*direction}
  var outward:=FacadeDetails.exterior(edge,geometry.floors)
  var front:=Vector3(outward.x,0.0,outward.y)*0.07
  var axis:=Vector3(direction.x,0.0,direction.y)
  var left:=local(edge.a)+front-axis*0.045
  var right:=local(edge.b)+front+axis*0.045
  var style:=str(frame.opening.get("style",""))
  var head:=1.38
  if style in ["arched","double","loadingDoor"]:head+=0.08
  if style=="workBay":head=height-0.10
  if StoneEntry.exterior(design,frame.opening):head=StoneEntry.head(style,height)+.075
  for jamb in [left,right]:
   add_column(jamb,head+0.07,0.072,"wood")
   get_child(get_child_count()-1).name="StoneHouseDoorPost"
  if style!="arched":
   add_pole(left-axis*0.045+Vector3.UP*head,right+axis*0.045+Vector3.UP*(head+0.018),0.072,"wood")

func add_l_roof(footprint: Dictionary,design: Dictionary,height: float,eave_openings: Array) -> void:
 var size:Vector2=footprint.size
 var inset:Vector2=footprint.inset
 var hipped: bool=design.get("roofForm","gable")=="hip"
 var overhang_ratio:=minf(0.52,0.70*minf((size.x-inset.x)/inset.x,(size.y-inset.y)/inset.y))
 var overhang:=inset*0.5*overhang_ratio
 var hip_depth:=Vector2(minf(inset.y*0.5,(size.x-inset.x*0.5)*0.7),
  minf(inset.x*0.5,(size.y-inset.y*0.5)*0.7))
 var end_overhang:=hip_depth*overhang_ratio if hipped else Vector2.ONE*0.20*Plan.PX_PER_M
 var rise:=float(design.get("roofHeight",75))/100.0
 var ridge_rise:=0.28+rise*maxf(0.83,(inset.x+inset.y)*0.27/Plan.PX_PER_M)
 var wall_position:=overhang_ratio/(1.0+overhang_ratio)
 # Start the steeper skirt outside the protruding ends of the wall logs.
 var skirt_end:=wall_position*0.64
 var shoulder:=height+0.06
 var eave:=height*0.5
 var peak:=height+0.34+ridge_rise
 var seat:=lerpf(shoulder,peak,(wall_position-skirt_end)/(1.0-skirt_end))
 var base_profile:=stone_roof_profile(shoulder,skirt_end,eave_openings)
 var plan_origin:=local(footprint.corner)
 var x_axis:Vector2=footprint.x_axis
 var z_axis:Vector2=footprint.z_axis
 var profile:=func(edge: Vector3,ridge: Vector3,t: float) -> float:
  var point:=edge.lerp(ridge,t)-plan_origin
  var plane:=Vector2(point.x,point.z)
  var x:=plane.dot(x_axis)*Plan.PX_PER_M
  var z:=plane.dot(z_axis)*Plan.PX_PER_M
  var at_gable:=minf(absf(size.x-x),absf(size.y-z))/Plan.PX_PER_M
  var bend:=1.0 if hipped else smoothstep(0.0,0.38,at_gable)
  var upper_pitch:=clampf((t-skirt_end)/(1.0-skirt_end),0.0,1.0)
  var sway:=sin(plane.x*4.7+plane.y*3.1)
  var surface_height:float=base_profile.call(edge,ridge,t)
  return surface_height+bend*(sin(PI*upper_pitch)*(0.16+sway*0.027)
   +(1.0-smoothstep(0.0,skirt_end,t))*(0.016+sway*0.015))
 var at:=func(x: float,z: float,y: float) -> Vector3:
  return local(footprint.corner+footprint.x_axis*x+footprint.z_axis*z,y)

 var outer_corner:Vector3=at.call(-overhang.x,-overhang.y,eave)
 var horizontal_front:Vector3=at.call(size.x+end_overhang.x,-overhang.y,eave)
 var horizontal_back:Vector3=at.call(size.x+end_overhang.x,inset.y+overhang.y,eave)
 var inside_corner:Vector3=at.call(inset.x+overhang.x,inset.y+overhang.y,eave)
 var vertical_back:Vector3=at.call(inset.x+overhang.x,size.y+end_overhang.y,eave)
 var vertical_front:Vector3=at.call(-overhang.x,size.y+end_overhang.y,eave)
 var joint:Vector3=at.call(inset.x*0.5,inset.y*0.5,peak)
 var ridge_end:=size-hip_depth if hipped else size+end_overhang
 var horizontal_ridge:Vector3=at.call(ridge_end.x,inset.y*0.5,peak)
 var vertical_ridge:Vector3=at.call(inset.x*0.5,ridge_end.y,peak)

 # The four slopes share exact edges at the outer hip, inner valley and ridges.
 var slopes:=[
  [outer_corner,horizontal_front,joint,horizontal_ridge],
  [horizontal_back,inside_corner,horizontal_ridge,joint],
  [inside_corner,vertical_back,joint,vertical_ridge],
  [vertical_front,outer_corner,vertical_ridge,joint]
 ]
 if hipped:
  slopes.append([horizontal_front,horizontal_back,horizontal_ridge,horizontal_ridge])
  slopes.append([vertical_back,vertical_front,vertical_ridge,vertical_ridge])
 var reed_finish: Material
 if roof_material in ["reed","thatch"]:
  reed_finish=PaintedMaterials.relief_material(material_for("reed") as BaseMaterial3D)
 var courses:=clampi(roundi((peak-eave)*3.25),6,9)
 for index in slopes.size():
  add_stone_roof_slope(slopes[index],profile,"RoofDeckL%d"%index,reed_finish,courses)
 if not hipped and design.get("build","wall")!="open":
  var finish:=str(design.get("wallStyle","weave"))
  add_l_roof_gable(at.call(size.x,0.0,height-0.02),at.call(size.x,inset.y,height-0.02),
   at.call(size.x,inset.y*0.5,peak),seat,footprint.x_axis,finish)
  add_l_roof_gable(at.call(inset.x,size.y,height-0.02),at.call(0.0,size.y,height-0.02),
   at.call(inset.x*0.5,size.y,peak),seat,footprint.z_axis,finish)

func add_stone_roof_slope(slope: Array,height_at: Callable,node_name:="RoofDeck",reed_finish: Material=null,courses:=0) -> void:
 var eave_a:Vector3=slope[0]
 var eave_b:Vector3=slope[1]
 var ridge_a:Vector3=slope[2]
 var ridge_b:Vector3=slope[3]
 var reverse:=(eave_b-eave_a).cross(ridge_a-eave_a).y>0.0
 var sample:=func(s: float,t: float) -> Vector3:
  var ordered_s:=1.0-s if reverse else s
  var edge:=eave_a.lerp(eave_b,ordered_s)
  var ridge:=ridge_a.lerp(ridge_b,ordered_s)
  t=minf(t,1.0)
  var point:=edge.lerp(ridge,t)
  point.y=height_at.call(edge,ridge,t)
  return point
 var columns:=clampi(ceili(eave_a.distance_to(eave_b)*8.0),10,44)
 roof_grid(sample,columns,22,reed_finish).name=node_name
 if reed_finish!=null:
  roof_courses(sample,columns,courses,false,0.013,reed_finish)
  return
 var pitch_length:=(eave_a.lerp(eave_b,0.5)-ridge_a.lerp(ridge_b,0.5)).length()
 roof_courses(sample,columns,clampi(roundi(pitch_length*3.0),5,12),false,0.009)

func add_l_roof_gable(a: Vector3,b: Vector3,peak: Vector3,seat: float,direction: Vector2,finish: String) -> void:
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 surface.set_material(material_for("weave" if finish in ["wood","stave"] else finish))
 var outward:=Vector3(direction.x,0.0,direction.y)
 var cap_a:=Vector3(a.x,seat,a.z)
 var cap_b:=Vector3(b.x,seat,b.z)
 var flip:=(b-a).cross(peak-a).dot(outward)>0.0
 var axis:=(b-a).normalized()
 for triangle in [[a,b,cap_a],[cap_a,b,cap_b],[cap_a,cap_b,peak]]:
  if flip:triangle.reverse()
  for point: Vector3 in triangle:
   surface.set_uv(Vector2((point-a).dot(axis),point.y-a.y))
   surface.add_vertex(point)
 surface.generate_normals()
 var gable:=MeshInstance3D.new()
 gable.name="RoofDeckEnd"
 gable.mesh=surface.commit()
 add_child(gable)
 if finish in ["wood","stave","weave"]:
  var mid:=(a+b)*0.5+outward*0.014
  add_pole(mid+Vector3.DOWN*0.075,peak+outward*0.014-Vector3.UP*0.08,0.046,"wood")
  add_pole(a+outward*0.018,b+outward*0.018,0.043,"wood")

# Two roof planes share a ridge. Clip both planes against the actual floor
# polygon, including re-entrant corners above rear courts.
func add_roof(room: Dictionary,design: Dictionary,lift: float,walls: Array,era: int,eave_openings: Array) -> void:
 var roof_form:=str(design.get("roofForm","gable"))
 if room.type=="free" and roof_form=="hip" and int(design.get("siteShape",-1))==1:
  add_hipped_polygon(room,design,lift,eave_openings);return
 if roof_form=="terrace":add_terrace_roof(room,design,lift);return
 if roof_form in ["flat","pediment"]:
  add_classical_roof(room,design,lift,roof_form);return
 if roof_form not in ["gable","hip"]:return
 var rise:=float(design.get("roofHeight",75))/100.0;var openings:Array=design.get("openings",[])
 var stone_house: bool=design.get("id","")=="house" or (design.has("historicalPlanV1") and era==0 and design.get("build")=="wall")
 if room.type=="rect":
  var a:=Plan.point(room.a);var b:=Plan.point(room.b);var x0:=minf(a.x,b.x);var x1:=maxf(a.x,b.x);var z0:=minf(a.y,b.y);var z1:=maxf(a.y,b.y)
  var transpose:=z1-z0>x1-x0;var along0:=z0 if transpose else x0;var along1:=z1 if transpose else x1
  var across0:=x0 if transpose else z0;var across1:=x1 if transpose else z1;var width:float=(across1-across0)/Plan.PX_PER_M
  var peak:=1.75+(maxf(2.68,1.27+width*0.72)-1.75)*rise;var center:float=(across0+across1)/2;var inset:=48.0/((across1-across0)/2+48.0)
  for side in [-1,1]:
   var edge:float=across0 if side<0 else across1
   var sample=func(s: float,t: float) -> Vector3:
    t=minf(t,1.012);var u:float=along0-16+(along1-along0+32)*s;var v:float=edge+side*48+(center-edge-side*48)*t
    var pitch:float=peak+pow(absf(s-0.5)*2,3)*0.23;var notch:=0.0
    if lift<=0 or stone_house:
     for opening in openings:
      if opening.get("group","")!="outer" or (stone_house and opening.type=="window"):continue
      var p:=Plan.point(opening.point);var coord:float=p.x if transpose else p.y;var lengthwise:float=p.y if transpose else p.x
      if absf(edge-coord)<3:notch=maxf(notch,maxf(0,1-maxf(0,absf(u-lengthwise)-24)/26))
    var eave:float=0.8 if lift>0 else 0.15+notch*1.34;var shoulder:=1.09+notch*0.59
    if stone_house:eave=lerpf(0.44-0.5*lift,1.49,notch)
    elif has_meta("early_home") and era==0:eave=lerpf(.72,1.51,notch)
    var y:float=eave+(shoulder-eave)*pow(t/inset,0.81) if t<inset else shoulder+(pitch-shoulder)*pow((t-inset)/(1-inset),0.90)
    var at:=local(Vector2(v,u) if transpose else Vector2(u,v),y+lift-0.018)
    at.y=StoneEntry.ceiling(at,stone_window_roof_lift(at,eave_openings),eave_openings)
    return at
   var artisan:=has_meta("early_home") and roof_material in ["reed","thatch"]
   var columns:=clampi(ceili((along1-along0)/10.5),32,74) if artisan else 32
   roof_grid(sample,columns,48)
   roof_courses(sample,columns,clampi(roundi(width*1.7),5,12),false,0.,roof_surface_material() if artisan else null)
   if artisan:
    var work:=EarlyKit.new()
    var extent:float=(along1-along0+32)/Plan.PX_PER_M
    work.gable(sample,extent,side,roof_vents,design)
    work.eave(self,sample,extent,texture_variant)
   for end in [along0,along1]:
    var along_t:float=(end-along0+16)/(along1-along0+32)
    roof_end(sample,along_t,inset,0.88+lift,eave_openings)
 elif room.type=="round":
  var outline:=Plan.room_polygon(room);var center:=Plan.point(room.a);var radius:float=float(room.r)/Plan.PX_PER_M
  var peak:=1.75+(maxf(2.70,2.15+radius*0.92)-1.75)*rise;var seat:=0.27
  var sample=func(s: float,t: float) -> Vector3:
   t=minf(t,0.992);var index:float=s*outline.size();var k:=floori(index);var rim:Vector2=outline[k%outline.size()].lerp(outline[(k+1)%outline.size()],index-k);var clear:=0.0
   if lift<=0 or stone_house:
    for opening in openings:
     if opening.get("group","")!="outer" or (stone_house and opening.type=="window"):continue
     var p:=Plan.point(opening.point);var core:=37.0 if opening.type=="door" else 17.0
     clear=maxf(clear,clampf(1-maxf(0,p.distance_to(rim)-core)/30,0,1))
   var eave:=0.8 if lift>0 else 0.62+clear*0.95;var seat_height:=1.05+clear*0.66
   if stone_house:eave=lerpf(0.44-0.5*lift,1.57,clear)
   var fullness:float=1+(1-t/seat)*maxf(0.15,0.32/maxf(0.40,radius)) if t<=seat else 1-(t-seat)/(1-seat)
   var p:Vector2=center.lerp(rim,fullness)
   var y:float=eave+(seat_height-eave)*pow(t/seat,0.85) if t<=seat else seat_height+(peak-seat_height)*pow((t-seat)/(1-seat),0.90)
   var at:=local(p,y+sin(s*PI*6)*0.011*(1-t)+lift-0.018)
   at.y=StoneEntry.ceiling(at,stone_window_roof_lift(at,eave_openings),eave_openings)
   return at
  if design.get("build","wall")=="wall":
   add_round_eave_wall(outline,sample,seat,design,walls,0.88+lift,era)
  roof_grid(sample,maxi(outline.size()*3,72),38)
  roof_courses(sample,maxi(outline.size()*3,72),clampi(roundi(radius*3.2),6,11),true)
  if has_meta("early_home") and roof_material in ["reed","thatch"]:
   EarlyKit.new().eave(self,sample,radius*TAU*1.14,texture_variant)

# Infill follows the same sampled seat as the reed roof, including its raised
# entrance. Split at the actual plan openings so edited doors and windows stay clear.
func add_round_eave_wall(outline: PackedVector2Array,sample: Callable,seat: float,design: Dictionary,walls: Array,base: float,era: int) -> void:
 var surfaces: Dictionary={}
 for wall in walls:
  if not wall.get("curved",false):continue
  var side:=-1
  for i in outline.size():
   var a:=outline[i];var b:=outline[(i+1)%outline.size()]
   if Plan.closest(wall.a,a,b).distance_to(wall.a)<0.02 and Plan.closest(wall.b,a,b).distance_to(wall.b)<0.02:
    side=i;break
  if side<0:continue
  var start:=outline[side];var edge:=outline[(side+1)%outline.size()]-start
  for span in Plan.split_wall(wall,design):
   var bands: Array=[Vector2(base,INF)]
   var style:=str(span.get("opening",{}).get("style",""))
   if span.get("type","")=="door":
    var lintel:float=[1.53,1.50,1.62][era]
    lintel+=0.10 if style=="arched" else 0.08 if style in ["double","loadingDoor"] else 0.0
    if StoneEntry.exterior(design,span.opening):lintel=StoneEntry.head(style,base)
    bands=[Vector2(maxf(base,lintel),INF)]
   elif span.get("type","")=="window":
    var win:=Plan.window_span(era,style)
    bands=[Vector2(base,win.x),Vector2(maxf(base,win.y),INF)]
   # A woven span uses the same post spacing and bent rods as the wall below.
   # Keep each span whole so a post does not restart at every roof sample.
   var woven:bool=span.finish=="weave"
   var divisions:=1 if woven else maxi(1,ceili(span.a.distance_to(span.b)/7.0))
   for j in divisions:
    var tops: Array[Vector3]=[]
    for step in [j,j+1]:
     var at:Vector2=span.a.lerp(span.b,float(step)/divisions)
     var t:=clampf((at-start).dot(edge)/edge.length_squared(),0,1)
     var top:Vector3=sample.call((side+t)/outline.size(),seat)
     top.y+=0.015
     tops.append(top)
    for band:Vector2 in bands:
     var first:Vector3=tops[0];var last:Vector3=tops[1]
     first.y=clampf(first.y,band.x,maxf(band.x,band.y))
     last.y=clampf(last.y,band.x,maxf(band.x,band.y))
     if maxf(first.y,last.y)<=band.x:continue
     var finish:=str(span.finish)
     if woven:
      var mesh_start:=get_child_count()
      add_woven_wall(local(span.a),local(span.b),band.x,first.y,0.19,last.y)
      for index in range(mesh_start,get_child_count()):
       get_child(index).set_meta("period_static","eave_wall")
     if not surfaces.has(finish):
      var batch:=SurfaceTool.new()
      batch.begin(Mesh.PRIMITIVE_TRIANGLES);batch.set_material(material_for(finish))
      surfaces[finish]=batch
     var surface:SurfaceTool=surfaces[finish]
     var lower_a:=Vector3(first.x,band.x,first.z);var lower_b:=Vector3(last.x,band.x,last.z)
     var axis:=Vector3(edge.x,0,edge.y).normalized()
     for vertex:Vector3 in [lower_a,lower_b,first,lower_b,last,first]:
      surface.set_uv(Vector2(vertex.dot(axis),vertex.y));surface.add_vertex(vertex)
 for surface:SurfaceTool in surfaces.values():
  surface.generate_normals()
  var panel:=MeshInstance3D.new()
  panel.name="RoundEaveWall";panel.set_meta("period_static","eave_wall")
  panel.mesh=surface.commit();add_child(panel)

# Later roofs have a true hip or gable, a closed gable end, and raised
# fascia and ridge trim. Earlier reed roofs retain the curved course mesh.
func add_later_roof(room: Dictionary,design: Dictionary,lift: float,age: int) -> void:
 var a:=Plan.point(room.a)
 var b:=Plan.point(room.b)
 var plan_center:=(a+b)/2.0
 var room_size:=(b-a).abs()/Plan.PX_PER_M
 var long_axis:=Vector3.RIGHT if room_size.x>=room_size.y else Vector3.BACK
 var cross_axis:=Vector3(-long_axis.z,0,long_axis.x)
 var length:=maxf(room_size.x,room_size.y)
 var width:=minf(room_size.x,room_size.y)
 if width<0.12 or length<0.12:return
 var wall_top:=0.88+lift
 var eave:=wall_top+0.034
 var roof_form:=str(design.get("roofForm","gable"))
 var pitch:=float(design.get("roofHeight",75))/100.0
 var roof_slope:float=0.56 if age==1 else 0.41 if age==2 else [0.72,0.60,0.52,0.43][age-3]
 var peak:=wall_top+clampf(width*0.5*pitch*roof_slope,0.34,2.9)
 var overhang:=0.29 if age<=4 else 0.23
 var roof_length:=length/2.0+overhang
 var roof_width:=width/2.0+overhang
 var hip:=roof_form=="hip"
 var ridge_half:=maxf(0.0,roof_length-roof_width) if hip else roof_length
 var center:=local(plan_center)
 var edge_a:=center-long_axis*roof_length-cross_axis*roof_width+Vector3.UP*eave
 var edge_b:=center+long_axis*roof_length-cross_axis*roof_width+Vector3.UP*eave
 var edge_c:=center+long_axis*roof_length+cross_axis*roof_width+Vector3.UP*eave
 var edge_d:=center-long_axis*roof_length+cross_axis*roof_width+Vector3.UP*eave
 var ridge_a:=center-long_axis*ridge_half+Vector3.UP*peak
 var ridge_b:=center+long_axis*ridge_half+Vector3.UP*peak
 var cover:=SurfaceTool.new()
 cover.begin(Mesh.PRIMITIVE_TRIANGLES)
 cover.set_material(roof_surface_material())
 roof_panel(cover,edge_a,edge_b,ridge_a,ridge_b)
 roof_panel(cover,edge_c,edge_d,ridge_b,ridge_a)
 if hip:
  roof_panel(cover,edge_d,edge_a,ridge_a,ridge_a)
  roof_panel(cover,edge_b,edge_c,ridge_b,ridge_b)
 else:
  var end_wall:=SurfaceTool.new()
  end_wall.begin(Mesh.PRIMITIVE_TRIANGLES)
  end_wall.set_material(material_for(str(design.get("wallStyle","plaster"))))
  for sign_ in [-1.0,1.0]:
   var foot: Vector3=center+long_axis*float(sign_)*length/2+Vector3.UP*(wall_top-0.08)
   roof_panel(end_wall,foot-cross_axis*width/2,foot+cross_axis*width/2,foot+Vector3.UP*(peak-wall_top+0.08),foot+Vector3.UP*(peak-wall_top+0.08))
  end_wall.generate_normals()
  var gables:=MeshInstance3D.new()
  gables.name="RoofGableEnds"
  gables.mesh=end_wall.commit()
  add_child(gables)
 cover.generate_normals()
 var deck:=MeshInstance3D.new()
 deck.name="RoofDeck"
 deck.mesh=cover.commit()
 add_child(deck)
 var trim_finish: String="romanTravertine" if age==2 else ["norsePaint","lappedPine","castIron","metalTrim"][age-3]
 for pair in [[edge_a,edge_b],[edge_b,edge_c],[edge_c,edge_d],[edge_d,edge_a]]:
  fascia(pair[0],pair[1],trim_finish,0.12)
 if hip:
  for pair in [[edge_a,ridge_a],[edge_d,ridge_a],[edge_b,ridge_b],[edge_c,ridge_b]]:
   fascia(pair[0],pair[1],roof_material,0.13)
 else:
  for pair in [[edge_a,ridge_a],[edge_d,ridge_a],[edge_b,ridge_b],[edge_c,ridge_b]]:
   fascia(pair[0],pair[1],trim_finish,0.12)
 if ridge_a.distance_to(ridge_b)>0.03:
  fascia(ridge_a+Vector3.UP*0.035,ridge_b+Vector3.UP*0.035,roof_material,0.16)

func roof_panel(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,uv_density:=Vector2(.62,.62)) -> void:
 var along:=(b-a).normalized()
 var across:=c-a-along*(c-a).dot(along)
 if across.length_squared()<0.0001:return
 across=across.normalized()
 var uv:=[]
 for p in [a,b,c,d]:
  uv.append(Vector2((p-a).dot(along),(p-a).dot(across))*uv_density)
 emit_roof_triangle(surface,[a,c,b],[uv[0],uv[2],uv[1]])
 if c.distance_squared_to(d)>0.0001:
  emit_roof_triangle(surface,[c,d,b],[uv[2],uv[3],uv[1]])

func fascia(a: Vector3,b: Vector3,finish: String,depth: float) -> void:
 var direction:=b-a
 if direction.length_squared()<0.0001:return
 var node:=fixture_box(self,Vector3(direction.length(),depth,depth),(a+b)/2,finish)
 node.quaternion=Quaternion(Vector3.RIGHT,direction.normalized())
 node.name="RoofTrim"
 if get_child_count()>1 and get_node_or_null("RoofTrim")!=node:node.set_meta("period_static","trim")



func add_terrace_roof(room: Dictionary,design: Dictionary,lift: float) -> void:
 var floor:=Plan.room_polygon(room)
 if floor.size()<3:return
 var center:=local(roof_center(floor));var expanded:=[];var level:=0.88+0.12+lift;var rise:=float(design.get("roofHeight",75))/100.0
 for point in floor:
  var p:=local(point);var d:=p-center;d.y=0
  if d.length_squared()>0:p+=d.normalized()*0.245
  p.y=level;expanded.append(p)
 if room.type=="rect" and expanded.size()==4:
  var along_ab:bool=expanded[0].distance_to(expanded[1])>=expanded[1].distance_to(expanded[2])
  var left:Vector3=expanded[0] if along_ab else expanded[1];var right:Vector3=expanded[1] if along_ab else expanded[2];var back_right:Vector3=expanded[2] if along_ab else expanded[3];var back_left:Vector3=expanded[3] if along_ab else expanded[0]
  var peak:=level+0.14+rise*0.26;var ridge_a:Vector3=left.lerp(back_left,0.5);var ridge_b:Vector3=right.lerp(back_right,0.5);ridge_a.y=peak;ridge_b.y=peak
  for quad in [[left,right,ridge_b,ridge_a],[ridge_a,ridge_b,back_right,back_left]]:
   var sample=func(s: float,t: float) -> Vector3:return quad[0].lerp(quad[1],s).lerp(quad[3].lerp(quad[2],s),t)
   roof_grid(sample,1,1)
  for tri in [[left,back_left,ridge_a],[back_right,right,ridge_b]]:
   var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material_for("wood"))
   for i in [0,1,2]:surface.set_uv(Vector2(i,tri[i].y));surface.add_vertex(tri[i])
   surface.generate_normals();var node:=MeshInstance3D.new();node.name="RoofDeckGable";node.mesh=surface.commit();add_child(node)
   for endpoint in [tri[0],tri[1]]:add_pole(endpoint,tri[2],0.05,"wood")
  add_pole(ridge_a,ridge_b,0.058,"brick")
 else:
  var triangles:=Geometry2D.triangulate_polygon(floor);var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material_for(roof_material))
  for index in triangles:
   var point:Vector3=expanded[index];point.y+=(point.z-center.z)*(0.018+0.017*rise);surface.set_uv(Vector2(point.x,point.z));surface.add_vertex(point)
  surface.generate_normals();var node:=MeshInstance3D.new();node.name="RoofDeckTerrace";node.mesh=surface.commit();add_child(node)
 for i in expanded.size():
  var a:Vector3=expanded[i];var b:Vector3=expanded[(i+1)%expanded.size()];add_pole(a-Vector3.UP*0.068,b-Vector3.UP*0.068,0.0645,"wood")

func add_classical_roof(room: Dictionary,design: Dictionary,lift: float,form: String) -> void:
 var polygon:=Plan.room_polygon(room)
 if polygon.size()<3:return
 var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
 for point in polygon:lo=lo.min(point);hi=hi.max(point)
 var bounds:=classical_bounds(room,design);var a:Vector3=bounds.a;var b:Vector3=bounds.b;var height:=0.88+lift;var center:Vector3=(a+b)/2;var width:=b.x-a.x;var depth:=b.z-a.z
 if form=="flat":
  if room.type=="round":
   for layer in [[0.18,0.16,"wall"],[0.10,0.05,"roof"]]:
    var mesh:=CylinderMesh.new();mesh.top_radius=width/2+float(layer[0]);mesh.bottom_radius=mesh.top_radius;mesh.height=float(layer[1]);mesh.radial_segments=40
    var node:=MeshInstance3D.new();node.name="RoofDeck";node.mesh=mesh;node.material_override=material_for(roof_material if layer[2]=="roof" else str(design.get("wallStyle","stone")));node.position=Vector3(center.x,height+0.08 if layer[2]=="wall" else height+0.18,center.z);add_child(node)
  else:
   for layer in [[0.36,0.16,height+0.08,"wall"],[0.28,0.05,height+0.18,"roof"],[0.42,0.05,height+0.025,"wall"]]:
    var mesh:=BoxMesh.new();mesh.size=Vector3(width+float(layer[0]),float(layer[1]),depth+float(layer[0]))
    var node:=MeshInstance3D.new();node.name="RoofDeck";node.mesh=mesh;node.material_override=material_for(roof_material if layer[3]=="roof" else str(design.get("wallStyle","stone")));node.position=Vector3(center.x,float(layer[2]),center.z);add_child(node)
  return
 if room.type=="round":
  var radius:=width/2;var mesh:=CylinderMesh.new();mesh.top_radius=0;mesh.bottom_radius=radius+0.42;mesh.height=(radius+0.42)*0.32;mesh.radial_segments=40
  var node:=MeshInstance3D.new();node.name="RoofDeck";node.mesh=mesh;node.material_override=material_for(roof_material);node.position=Vector3(center.x,height+0.14+mesh.height/2,center.z);add_child(node);return
 var along_x:=width>=depth
 if int(design.get("periodStyle",0)) in [1,2,4] and design.get("porch","")=="front":
  var sides: Dictionary=bounds.sides
  along_x=float(sides.w)>0 or float(sides.e)>0
 var u0:=a.x if along_x else a.z;var u1:=b.x if along_x else b.z;var v0:=a.z if along_x else a.x;var v1:=b.z if along_x else b.x;var vc:float=(v0+v1)/2;var ridge:=height+(v1-v0)*0.15
 for sign in [-1,1]:
  var edge:float=v0-0.36 if sign<0 else v1+0.36;var edge_y:=height-0.36*0.3+0.03
  var sample=func(s: float,t: float) -> Vector3:
   var u:=lerpf(u0-0.24,u1+0.24,s);var v:=lerpf(edge,vc,t);var y:=lerpf(edge_y,ridge+0.03,t)
   return Vector3(u,y,v) if along_x else Vector3(v,y,u)
  roof_grid(sample,1,1)
 for u in [u0,u1]:
  var points: Array=[Vector3(u,height,v0),Vector3(u,height,v1),Vector3(u,ridge-0.02,vc)] if along_x else [Vector3(v0,height,u),Vector3(v1,height,u),Vector3(vc,ridge-0.02,u)]
  var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material_for(str(design.get("wallStyle","stone"))))
  for i in [0,1,2]:surface.set_uv(Vector2(0 if i==0 else 1 if i==1 else 0.5,0 if i<2 else 1));surface.add_vertex(points[i])
  surface.generate_normals();var node:=MeshInstance3D.new();node.name="RoofDeckPediment";node.mesh=surface.commit();add_child(node)
  if design_period==1 and design.get("periodOrnament","")=="aegeanCivic":
   var direction:=1.0 if u==u1 else -1.0
   var normal: Vector3=(Vector3.RIGHT if along_x else Vector3.BACK)*direction
   var across:=Vector3.BACK if along_x else Vector3.RIGHT
   var face: Vector3=(points[0]+points[1])/2.0+normal*0.042
   var apex: Vector3=points[2]+normal*0.042
   fascia(face-across*(v1-v0)/2,face+across*(v1-v0)/2,"aegeanBlue",0.10)
   fascia(face-across*(v1-v0)/2,apex,"aegeanRed",0.089)
   fascia(face+across*(v1-v0)/2,apex,"aegeanRed",0.089)
   var disc:=CylinderMesh.new()
   disc.height=0.065
   disc.radial_segments=20
   disc.top_radius=clampf((ridge-height)*0.24,0.105,0.25)
   disc.bottom_radius=disc.top_radius
   var seal:=fixture_mesh(self,disc,face.lerp(apex,0.42),"paintedBronze")
   seal.quaternion=Quaternion(Vector3.UP,normal)
   seal.name="AegeanRoofMedallion"

func roof_grid(sample: Callable,columns: int,rows: int,finish: Material=null) -> MeshInstance3D:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(finish if finish!=null else roof_surface_material())
 for row in rows:
  for col in columns:
   var s0:=float(col)/columns;var s1:=float(col+1)/columns;var t0:=float(row)/rows;var t1:=float(row+1)/rows
   var quad:=[sample.call(s0,t0),sample.call(s1,t0),sample.call(s0,t1),sample.call(s1,t1)]
   var uv:=[Vector2(s0*3.8,t0*2.3),Vector2(s1*3.8,t0*2.3),Vector2(s0*3.8,t1*2.3),Vector2(s1*3.8,t1*2.3)]
   emit_roof_triangle(surface,[quad[3],quad[2],quad[1]],[uv[3],uv[2],uv[1]])
   emit_roof_triangle(surface,[quad[2],quad[0],quad[1]],[uv[2],uv[0],uv[1]])
 surface.generate_normals();var node:=MeshInstance3D.new();node.name="RoofDeck";node.mesh=surface.commit();add_child(node)
 return node

# Each overlapping course is raised at its lower edge, as in the web roof.
func roof_courses(sample: Callable,columns: int,count: int,perimeter: bool,clearance:=0.0,finish: Material=null) -> void:
 if roof_material not in ["reed","thatch"]:return
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(finish if finish!=null else roof_surface_material())
 var course_width:float=sample.call(0.0,0.0).distance_to(sample.call(1.0,0.0)) if finish!=null else 0.0
 for layer in count:
  for row in 3:
   for col in columns:
    var points:Array=[];var uvs:Array=[]
    for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
     var i:int=col+corner.x;var along:=float(row+corner.y)/3.0
     var index:int=i%columns if perimeter else i
     if finish!=null:
      var s:=float(index)/columns
      var across:=s*course_width
      var tuft:=sin(across*19.0+layer*1.14)*0.06+sin(across*6.2-layer*0.9)*0.13
      var end_fade:=smoothstep(0.0,0.12,minf(s,1.0-s))
      var t:=maxf(0.0,(layer+along*1.13+tuft*end_fade*(1.0-along))/count)
      var sheaf:Vector3=sample.call(s,t)
      sheaf.y+=clearance+(0.102+tuft*0.19)*(1.0-along)
      points.append(sheaf)
      uvs.append(Vector2(across*1.20*(1.0-t*0.15),along*0.34+layer*0.293))
      continue
     var point:Vector3=sample.call(float(index)/columns,(layer+along*1.07)/count)
     point.y+=clearance+(1.0-along)*(0.057+(fence_noise(index+layer*383)-0.5)*0.102)
     points.append(point);uvs.append(Vector2(float(i)/columns*(5.2 if perimeter else 2.6),along*0.26+layer*0.231))
    emit_roof_triangle(surface,[points[3],points[2],points[1]],[uvs[3],uvs[2],uvs[1]])
    emit_roof_triangle(surface,[points[2],points[0],points[1]],[uvs[2],uvs[0],uvs[1]])
 surface.generate_normals();var node:=MeshInstance3D.new();node.name="OverlappingReedCourses";node.mesh=surface.commit();add_child(node)
 add_reed_fringe(sample,columns,count,finish!=null)

func add_reed_fringe(sample: Callable,columns: int,count: int,fuller:=false) -> void:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var material:=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.roughness=1.0;material.cull_mode=BaseMaterial3D.CULL_DISABLED;surface.set_material(material)
 var strands:=0;var fringe:=columns*3
 for i in fringe:
  var s:float=(i+fence_noise(i)*0.91)/fringe
  var density:float=0.28+0.25*pow(sin(s*43+sin(s*81)),2)
  if fence_noise(i+17)>density:continue
  var base:Vector3=sample.call(s,0.027/count);var upper:Vector3=sample.call(s,0.34/count)
  var slope:Vector3=(upper-base).normalized();var tip:Vector3=base-slope*(0.018+pow(fence_noise(i+5),2)*(0.087 if fuller else 0.051))
  tip.y-=0.007+fence_noise(i+8)*0.018;base.y+=0.031
  var skip:=false
  for vent in roof_vents:
   if absf((tip.x+base.x)/2-vent.x)<0.32 and absf((tip.z+base.z)/2-vent.y)<0.32:skip=true;break
  if skip:continue
  var direction:=tip-base;var side:=Vector3(direction.z,0,-direction.x).normalized()*(0.0017+fence_noise(i+9)*0.0024)
  var shade:=fence_noise(i+10);var color:=Color.from_hsv(0.083+shade*0.025,0.37,0.28+shade*0.12)
  for vertex in [[base+side,0.84],[base-side,0.91],[tip,1.0]]:
   surface.set_color(color*float(vertex[1]));surface.add_vertex(vertex[0])
  strands+=1
 if strands>0:
  surface.generate_normals();var node:=MeshInstance3D.new();node.name="ReedEaveFringe";node.mesh=surface.commit();add_child(node)

# Clip each roof triangle around the same square smoke vents as the web model.
func emit_roof_triangle(surface: SurfaceTool,points: Array,uvs: Array) -> void:
 var pieces:Array=[[{"point":points[0],"uv":uvs[0]},{"point":points[1],"uv":uvs[1]},{"point":points[2],"uv":uvs[2]}]]
 for vent in roof_vents:
  var next:Array=[]
  for polygon in pieces:
   var remaining:Array=polygon
   for boundary in [[0,vent.x-0.25,1],[0,vent.x+0.25,-1],[1,vent.y-0.25,1],[1,vent.y+0.25,-1]]:
    if remaining.size()<3:break
    var parts:=split_roof_polygon(remaining,int(boundary[0]),float(boundary[1]),float(boundary[2]))
    if parts[1].size()>=3:next.append(parts[1])
    remaining=parts[0]
  pieces=next
 for polygon in pieces:
  for i in range(1,polygon.size()-1):
   for vertex in [polygon[0],polygon[i],polygon[i+1]]:
    surface.set_uv(vertex.uv);surface.add_vertex(vertex.point)

func split_roof_polygon(polygon: Array,axis: int,limit: float,sign_: float) -> Array:
 var inside:Array=[];var outside:Array=[]
 for i in polygon.size():
  var a:Dictionary=polygon[i];var b:Dictionary=polygon[(i+1)%polygon.size()]
  var pa:Vector3=a.point;var pb:Vector3=b.point
  var da:=((pa.x if axis==0 else pa.z)-limit)*sign_;var db:=((pb.x if axis==0 else pb.z)-limit)*sign_
  if da>=0:inside.append(a)
  else:outside.append(a)
  if (da>=0)!=(db>=0):
   var t:=da/(da-db);var crossing={"point":pa.lerp(pb,t),"uv":Vector2(a.uv).lerp(Vector2(b.uv),t)}
   inside.append(crossing);outside.append(crossing)
 return [inside,outside]

func add_facade_to_baked_design(design: Dictionary,variation: int) -> void:
 texture_variant=variation
 origin=PlanCollision.origin(design)
 var age:=clampi(int(Catalog.data.catalog.get(design.get("id",""),{}).get("era",0)),0,2)
 var height: float=[0.88,1.55,1.75][age]*float(design.get("wallScale",100))/100.0
 var cornice:=HomeStructure.wall_height if HistoricalRoof.Schedule.enabled(design) else Callable()
 FacadeDetails.build(self,design,Plan.plan_geometry(design),origin,age,height,cornice)

# Use the same walls, roofs, fixtures and batching as the rendered model,
# without constructing the yard/path decoration ignored by parcel bounds,
# setting visibility ranges or duplicating a prefab for a nonvisual query.
static func footprint_geometry(design:Dictionary,variation:=0,compact:=false)->Node3D:
 var source:Node3D=load("res://scripts/house_plan_model.gd").new()
 source.rebuild(design,variation,true)
 var early_world:=compact and EarlyKit.enabled(design,Period.age_of(str(design.get("id",""))))
 if compact and (early_world or int(design.get("periodStyle",0))>0):
  PeriodBatches.compact(source)
 return source

static func from_design(design: Dictionary,variation:=0,compact:=false) -> Node3D:
 var early_world:=compact and EarlyKit.enabled(design,Period.age_of(str(design.get("id",""))))
 var batch:=compact and (early_world or int(design.get("periodStyle",0))>0)
 var key:=str(variation)+":"+str(batch)+":"+JSON.stringify(design)
 if model_cache.has(key):
  cache_order.erase(key);cache_order.append(key)
  return model_cache[key].duplicate()
 var source:Node3D=load("res://scripts/house_plan_model.gd").new();source.rebuild(design,variation)
 if batch:
  PeriodBatches.compact(source)
  if early_world:EarlyKit.set_ranges(source,design.has("historicalPlanV1"))
  if design.get("plotRoof",false):
   # Small furnishings and joints disappear at overview distance. Keep
   # the roof, facade, yard and stairs visible across the entire tile.
   for node in source.find_children("*","MeshInstance3D",true,false):
    if node.name.begins_with("Item_") or node.get_meta("period_static","") in ["peg","hinge","handle"]:
     node.visibility_range_end=75.
     node.visibility_range_end_margin=5.
   for item in source.find_children("Item_*","Node3D",true,false):
    for mesh in item.find_children("*","MeshInstance3D",true,false):
     mesh.visibility_range_end=75.
     mesh.visibility_range_end_margin=5.
 # A background rebuild may have yielded while the foreground needed the
 # same house. Keep one template and give this caller the unshared model.
 if model_cache.has(key):return source
 model_cache[key]=source;cache_order.append(key)
 while cache_order.size()>24:
  var oldest:String=cache_order.pop_front();model_cache[oldest].free();model_cache.erase(oldest)
 return source.duplicate()

static func clear_cache() -> void:
 for model in model_cache.values():
  if is_instance_valid(model):model.free()
 model_cache.clear();cache_order.clear()

func roof_end(sample: Callable,along: float,inset: float,base: float,entries:Array=[]) -> void:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(roof_surface_material())
 var steps:Array[float]=[]
 for i in range(25):steps.append(float(i)/24.)
 if not entries.is_empty():
  steps.append_array(StoneEntry.gable_cuts(sample.call(along,inset),sample.call(along,1.0),entries))
  steps.sort()
 for i in steps.size()-1:
  var t0:=lerpf(inset,1.0,steps[i]);var t1:=lerpf(inset,1.0,steps[i+1])
  if t1-t0<.00001:continue
  var a:Vector3=sample.call(along,t0);var b:Vector3=sample.call(along,t1)
  var floor:=StoneEntry.end_bottom((a+b)*.5,base,entries)
  var c:=Vector3(a.x,minf(a.y,floor),a.z)
  var d:=Vector3(b.x,minf(b.y,floor),b.z)
  var quad:=[a,b,c,d];var uv:=[Vector2(t0,a.y),Vector2(t1,b.y),Vector2(t0,c.y),Vector2(t1,d.y)]
  for idx in [0,1,2,1,3,2]:surface.set_uv(uv[idx]);surface.add_vertex(quad[idx])
 surface.generate_normals();var node:=MeshInstance3D.new();node.name="RoofDeckEnd";node.mesh=surface.commit();add_child(node)


func roof_center(poly: PackedVector2Array) -> Vector2:
 var center:=Vector2.ZERO
 for p in poly:center+=p
 center/=maxi(1,poly.size())
 if Plan.inside(center,poly):return center
 var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
 for p in poly:low=low.min(p);high=high.max(p)
 var best:Vector2=poly[0];var clearance:=0.0;var x:=low.x
 while x<high.x:
  var y:=low.y
  while y<high.y:
   var p:=Vector2(x,y)
   if Plan.inside(p,poly):
    var d:=INF
    for edge in Plan.edges(poly):d=minf(d,p.distance_to(Plan.closest(p,edge.a,edge.b)))
    if d>clearance:clearance=d;best=p
   y+=12
  x+=12
 return best

func add_floor_link(ground: Dictionary,upper: Dictionary,under: Array,y: float) -> void:
 var solid:Array=[]
 for room in upper.get("rooms",[]):solid.append(Plan.room_polygon(room))
 for gallery in upper.get("gallery",[]):
  var floor:=Plan.room_polygon({"type":"rect","a":gallery.a,"b":gallery.b});solid.append(floor);add_floor(floor,y,true)
 if solid.is_empty():return
 var posts:Dictionary={};var stone:bool=ground.get("courtyardStyle",false) or ground.get("bronzePrestige",false)
 for floor in solid:
  for p in floor:
   var supported:=false
   for base in under:
    if Plan.inside(p,base) or not Plan.nearest_wall(p,Plan.edges(base),0.11).is_empty():supported=true;break
   if supported:continue
   var key:="%s:%s" % [p.x,p.y]
   if posts.has(key):continue
   posts[key]=true;add_column(local(p),y-0.13,0.095,"cutstone" if stone else "wood")
 var front:Dictionary={};var best:=-INF
 for floor in solid:
  for edge in Plan.edges(floor):
   var score:float=edge.a.y+edge.b.y
   if score>best:best=score;front=edge
 var top:Vector2=(front.a+front.b)/2
 for opening in upper.get("openings",[]):
  if opening.type=="door" and opening.group=="outer":top=Plan.point(opening.point);break
 if upper.get("stairs") is Dictionary and upper.stairs.has("end"):top=Plan.point(upper.stairs.end)
 var center:=top+Vector2(0,-10)
 for floor in solid:
  if Plan.inside(top,floor) or not Plan.nearest_wall(top,Plan.edges(floor),0.11).is_empty():center=roof_center(floor);break
 var normal:=top-center
 if normal.length_squared()<0.0001:normal=Vector2(0,1)
 else:normal=normal.normalized()
 var to:=local(top,y);var from:=local(Plan.point(upper.stairs.start)) if upper.get("stairs") is Dictionary and upper.stairs.has("start") else to+Vector3(normal.x,0,normal.y)*y*1.32
 from.y=0;var axis:=to-from;axis.y=0;var length:=axis.length()
 if length<0.2:return
 axis/=length
 if upper.get("stairs") is Dictionary and upper.stairs.get("alongWall",false):
  Ranges.landing(self,ground,from,to,y)
  return
 var risers:=maxi(5,ceili(y/0.18));var tread:=length/risers;var step:=y/risers
 for i in risers:
  var height:float=(i+1)*step;var depth:float=height if stone else minf(0.12,step);var at:=from+axis*((i+0.5)*tread);at.y=height-depth/2
  var block:=BoxMesh.new();block.size=Vector3(0.70,depth,tread+0.024);var node:=MeshInstance3D.new();node.name="SecondFloorStair";node.mesh=block;node.material_override=material_for("cutstone" if stone else "wood");node.position=at;node.rotation.y=atan2(axis.x,axis.z);add_child(node)
 var side:=Vector3(axis.z,0,-axis.x);var rail_from:=from+side*0.33;var rail_to:=to+side*0.33
 for t in [0.0,0.33,0.66,1.0]:add_column(rail_from.lerp(rail_to,t),0.67,0.033,"wood")
 add_pole(rail_from+Vector3.UP*0.67,rail_to+Vector3.UP*0.67,0.041,"wood")

func add_column(base: Vector3,height: float,radius: float,style: String) -> void:
 if height<=0:return
 add_pole(base,base+Vector3.UP*height,radius,style)

func add_pole(a: Vector3,b: Vector3,radius: float,style: String) -> void:
 var direction:=b-a;var length:=direction.length()
 if length<0.001:return
 var mesh:=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=length;mesh.radial_segments=8
 var node:=MeshInstance3D.new();node.name="SecondFloorSupport";node.set_meta("period_static","support");node.mesh=mesh;node.material_override=material_for(style);node.position=(a+b)/2;node.quaternion=Quaternion(Vector3.UP,direction.normalized());add_child(node)



# Original high-stone wall access: stairs climb 2.22 m into a landing.
func add_defense_stair(plan: Dictionary) -> void:
 var from:=local(plan.foot);var to:=local(plan.end);var length:=from.distance_to(to);var steps:=maxi(13,ceili(2.22/0.17));var width:float=plan.width/Plan.PX_PER_M
 for i in steps:
  var h:float=float(i+1)*2.22/steps;var a:=from.lerp(to,float(i)/steps);var b:=from.lerp(to,float(i+1)/steps)
  var before:=get_child_count()
  fence_box(a,b,0,h,width,"cutstone")
  if get_child_count()>before:get_child(before).name="DefenseStairTread"
 var opening:=local(plan.opening);var outside:=local(plan.outside);var normal:Vector2=plan.normal;var wall_edge:=opening+Vector3(normal.x,0,normal.y)*(1.34+0.05)*0.5
 fence_box(wall_edge,outside,0,2.22,float(plan.landingWidth)/Plan.PX_PER_M,"cutstone")
