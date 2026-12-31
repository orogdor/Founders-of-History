extends Node3D

const ActionArt=preload("res://scripts/ui_action_art.gd")
const UiTheme=preload("res://scripts/ui_theme.gd")
const Districts=preload("res://scripts/district_context.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Dog=preload("res://scripts/scout_dog.gd")
const Detail=preload("res://scripts/detail_view.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const GroundMaterial=preload("res://scripts/detail_ground_material.gd")
const DetailOcean=preload("res://scripts/detail_ocean.gd")
const State=preload("res://scripts/battle_state.gd")
const Assault=preload("res://scripts/siege_assault.gd")
const WallWalk=preload("res://scripts/wall_walk.gd")
const SiegeVisual=preload("res://scripts/siege_visual.gd")
const Machines=preload("res://scripts/war_machines.gd")
const Crew=preload("res://scripts/vehicle_crew.gd")
const FolkBattle=preload("res://scripts/folk_battle_view.gd")
const Cavalry=preload("res://scripts/cavalry.gd")
const Formations=preload("res://scripts/battle_formations.gd")
const Field=preload("res://scripts/battlefield.gd")
const DATA=preload("res://data/economy.json")
const Humans=preload("res://scripts/human_factory.gd")
const Effects=preload("res://scripts/battle_effects.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Strikes=preload("res://scripts/battle_strikes.gd")
const Moves=preload("res://scripts/combat_moves.gd")
const WARRIOR_FILES={"spearman":"spearman_v262","axeman":"axeman_v262","slinger":"slinger_v262","stone_guard":"axeman_v262"}
const HUMAN=preload("res://assets/people/human_far.glb")
const WARRIORS={"spearman":preload("res://assets/people/spearman_v262.glb"),"axeman":preload("res://assets/people/axeman_v262.glb"),"slinger":preload("res://assets/people/slinger_v262.glb"),"stone_guard":preload("res://assets/people/axeman_v262.glb")}
var host: Node
var battle: Dictionary
var tiles: Dictionary={}
var visual_tiles: Dictionary={}
var tile_rivers: Dictionary={}
var models: Dictionary={}
var motions: Dictionary={}
var animations: Dictionary={}
var animation_state: Dictionary={}
## Langenud sõdurid: surmaliigutus, lamavad hetke ja vajuvad siis maasse (ainult välimus).
var fallen: Dictionary={}
var wilderness:=preload("res://scripts/battle_wildlife.gd").new()
var canopy:=preload("res://scripts/battle_canopy.gd").new()
var soldier_steps: Dictionary={}
# Ground displacement before camera LOD, weapon recoil or saddle motion.
var previous_ground: Dictionary={}
var velocity: Dictionary={}
const RUN_AT:=2.15

# Large engagements resolve in batches. Spread each step across the
# intervening frames, using only the displayed position as the start.
var motion_remaining:=0.

func measure_motion(key:String,man:Dictionary)->Vector2:
 var at:=Vector2(man.x,man.z)
 var previous:Vector2=previous_ground.get(key,at)
 var redeployed:=previous.distance_squared_to(at)>16.
 if motion_remaining>face_dt and not redeployed:
  at=previous.lerp(at,face_dt/motion_remaining)
 previous_ground[key]=at
 velocity[key]=(at-previous)/face_dt if face_dt>0. and not redeployed else Vector2.ZERO
 return at

func ground_speed(key:String)->float:
 var motion:Vector2=velocity.get(key,Vector2.ZERO)
 return motion.length()

var last_hp: Dictionary={}
var hit_until: Dictionary={}
## sõdurid võtme järgi (vastase leidmiseks relvaliigutuste jaoks) ja lahingus olevad pooled
var men_lookup: Dictionary={}
var unit_lookup: Dictionary={}   # sõduri võti -> tema salk (vastase ratsarünnaku äratundmiseks)
var battle_teams: Dictionary={}
const FALLEN_LIE:=9.0
const FALLEN_SINK:=2.5
const FALLEN_MAX:=180
var soldier_scenes: Dictionary={}
var markers: Dictionary={}
var siege_models: Dictionary={}
var ballista_models: Dictionary={}
var ballista_bolts: Dictionary={}
var last_bolt: Dictionary={}   # when each tower engine last shot
var shot_models: Dictionary={}
## Tolm, maasse jäävad nooled ja tabamuse tagasilöök (scripts/battle_effects.gd).
var effects: Node3D
var impact_models: Dictionary={}
var faction_materials: Dictionary={}
var soldier_materials: Dictionary={}
var soldier_color_surfaces: Dictionary={}
const Orders = preload("res://scripts/battle_orders.gd")
const Standards = preload("res://scripts/battle_standards.gd")
const Contact = preload("res://scripts/battle_contact.gd")
const GROUPS = ["all","foot","missile","mounted"]
const GROUP_NAMES = ["All squads","Infantry","Archers and artillery","Cavalry and vehicles"]
var group_filter := ""
var picked_sources:Dictionary={}
var control_groups:Dictionary={}
var group_buttons: Array[Button] = []
var readiness: Label
var standards
var selected_source: int=-1
var layer: CanvasLayer
var panel: PanelContainer
var info: Label
var status: Label
var selection: OptionButton
var craft: HFlowContainer
var formation: OptionButton
var mode: OptionButton
var halt_button: Button
var pause_button: Button
var retreat: Button
var close_button: Button
var animation_clock:=0.0
var shown_yaw: Dictionary={}   # sõduri võti -> nähtav suund (pöörab vastase poole, simulatsiooni suund ei muutu)
var face_dt:=0.0
const FACE_REACH:=4.5          # nii lähedal olevale vastasele pöörab sõdur näo
const FACE_TURN:=7.0           # rad/s
var ui_clock:=0.0
var outer_tiles_pending: Array[Vector2i]=[]
var selection_stamp: String=""
var formation_stamp: String=""

func setup(owner: Node,state: Dictionary) -> void:
 host=owner;battle=state
 effects=Effects.new();effects.ground=ground;add_child(effects)
 build_ground();build_nature();build_border();build_ui();sync_models();refresh_ui()

func build_ground() -> void:
 for dr in range(-1,2):
  for dc in range(-1,2):build_ground_tile(dc,dr)
 outer_tiles_pending.clear()
 for dr in range(-2,3):
  for dc in range(-2,3):
   if absi(dc)==2 or absi(dr)==2:outer_tiles_pending.append(Vector2i(dc,dr))

func build_ground_tile(dc: int,dr: int) -> void:
 var c:=int(battle.cell.c)+dc;var r:=int(battle.cell.r)+dr
 if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:return
 var key:=str(dc)+":"+str(dr);var heights:=Terrain.tile_heights(host.grid,c,r);tiles[key]=heights
 var visual: PackedVector4Array=host.detail_visual_for(c,r);visual_tiles[key]=visual
 var color: Color=host.terrain_color(r*Grid.COLS+c)
 var instance:=MeshInstance3D.new();instance.mesh=host.detail_mesh_for(c,r,heights,visual);instance.position=Vector3(dc*225,0,dr*195)
 var wooded:=1.0 if host.is_forest_core(r*Grid.COLS+c) else 0.0
 GroundMaterial.attach(instance,color,wooded,Vector2i(c,r))
 GroundMaterial.blend_neighbours(instance,host,host.grid,Vector2i(c,r),color,wooded);add_child(instance)
 DetailOcean.add_surface(self,host.detail_ocean_for(c,r,heights,visual),instance.position)
 var landscape:=Node3D.new();landscape.position=Vector3(dc*225,0,dr*195);add_child(landscape)
 tile_rivers[key]=host.detail_landscape_for(landscape,c,r,heights,visual)

func build_nature() -> void:
 for dr in range(-1,2):
  for dc in range(-1,2):build_nature_tile(dc,dr)

func build_nature_tile(dc: int,dr: int) -> void:
 var c:=int(battle.cell.c)+dc;var r:=int(battle.cell.r)+dr
 if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:return
 var key:=str(dc)+":"+str(dr)
 if not tiles.has(key):return
 var world_key:=str(c)+":"+str(r);var city: Variant=Districts.at_city(host.game.cities,Vector2i(c,r))
 var world: Dictionary=city.world if city!=null else host.game.get("tileWorlds",{}).get(world_key,{})
 if world.is_empty():return
 if city!=null:world=world.duplicate(true)
 var index:=r*Grid.COLS+c;var nature=Detail.new();nature.position=Vector3(dc*225,0,dr*195);nature.heights=tiles[key];nature.visual_heights=visual_tiles[key];nature.resources=world.resources;nature.world_data=world
 nature.river_segments=tile_rivers.get(key,[])
 nature.battle_tree_material=canopy.material_for
 nature.tree_biome=host.visual_biome(index);nature.tree_temperature=float(host.heat[index]);nature.tree_moisture=float(host.moisture[index]);nature.tree_cell=Vector2i(c,r);nature.tree_river=bool(host.grid[index].get("river",false))
 nature.tree_seed=int(host.game.seed);nature.tree_mountain=bool(host.grid[index].get("mountain",false))
 add_child(nature);nature.add_nature(nature.tree_biome)
 nature.near_sea=preload("res://scripts/coastal_habitats.gd").shoreline(nature.tree_cell,host.grid)!=null
 if host.grid[index].land or nature.near_sea:nature.add_ground_cover(nature.tree_biome,0.35 if dc==0 and dr==0 else 0.12)
 nature.sync_removed_resources(world.resources,float(host.game.time),city.economy.buildings if city!=null else [])
 wilderness.watch(nature)
 if city!=null:
  nature.person=Node3D.new();nature.add_child(nature.person)
  var hall: Dictionary=city.economy.buildings[0]
  if not hall.get("virtual",false):nature.place_hall(hall.x,hall.z,int(host.game.ages[city.team]))
  nature.sync_buildings(city,int(host.game.ages[city.team]))

func load_outer_tile() -> void:
 if outer_tiles_pending.is_empty():return
 var at:Vector2i=outer_tiles_pending.pop_front();build_ground_tile(at.x,at.y);build_nature_tile(at.x,at.y)

func ground(x: float,z: float) -> float:
 var c:=clampi(floori((x+112.5)/225),-2,2);var r:=clampi(floori((z+97.5)/195),-2,2);var key:=str(c)+":"+str(r)
 var heights: Array=tiles.get(key,[]);var visual:PackedVector4Array=visual_tiles.get(key,PackedVector4Array())
 if heights.is_empty() and host.get("battle_nav")!=null:
  heights=host.battle_nav.heights.get(key,[]);visual=host.battle_nav.visuals.get(key,PackedVector4Array())
 if heights.is_empty():
  c=clampi(c,-1,1);r=clampi(r,-1,1);key=str(c)+":"+str(r);heights=tiles.get(key,[]);visual=visual_tiles.get(key,PackedVector4Array())
 return maxf(0,Terrain.visual_rendered_height(heights,visual,x-c*225,z-r*195)) if not heights.is_empty() else 0.0

func build_border() -> void:
 var red:=StandardMaterial3D.new();red.albedo_color=Color("ff3535");red.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;red.no_depth_test=true
 var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINES,red)
 var corners: Array=[Vector2(-337.5,-292.5),Vector2(337.5,-292.5),Vector2(337.5,292.5),Vector2(-337.5,292.5),Vector2(-337.5,-292.5)]
 for edge in 4:
  for i in 120:
   var a: Vector2=corners[edge].lerp(corners[edge+1],float(i)/120);var b: Vector2=corners[edge].lerp(corners[edge+1],float(i+1)/120)
   mesh.surface_add_vertex(Vector3(a.x,ground(a.x,a.y)+0.7,a.y));mesh.surface_add_vertex(Vector3(b.x,ground(b.x,b.y)+0.7,b.y))
 mesh.surface_end();var line:=MeshInstance3D.new();line.mesh=mesh;add_child(line)

func build_ui() -> void:
 layer=CanvasLayer.new();layer.layer=20;add_child(layer)
 standards=Standards.new();standards.view=self;standards.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(standards);standards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 panel=PanelContainer.new();panel.position=Vector2(12,12);layout_command_panel()
 get_viewport().size_changed.connect(layout_command_panel)
 panel.theme=UiTheme.shared();panel.add_theme_stylebox_override("panel",UiTheme.sheet(15));layer.add_child(panel)
 var body:=VBoxContainer.new();body.add_theme_constant_override("separation",7);panel.add_child(body)
 var title:=UiTheme.heading("Town siege" if battle.get("fortress") is Dictionary else "Battle",23);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;body.add_child(title)
 body.add_child(UiTheme.divider(12))
 info=Label.new();info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(info)
 var groups:=HBoxContainer.new();groups.add_theme_constant_override("separation",4);body.add_child(groups)
 for i in GROUPS.size():
  var button:=Button.new();button.toggle_mode=true;button.text=str(i+1)
  button.tooltip_text=GROUP_NAMES[i]+" ("+str(i+1)+")"
  ActionArt.decorate(button,["tech/warfare","tech/knighthood","tech/archery","tech/horsemanship"][i],46)
  button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.custom_minimum_size.y=84
  button.pressed.connect(select_group.bind(i));groups.add_child(button);group_buttons.append(button)
 readiness=Label.new();readiness.add_theme_font_size_override("font_size",14);readiness.add_theme_color_override("font_color",Color("d8c69c"));body.add_child(readiness)
 selection=OptionButton.new();selection.tooltip_text="Drag with the left button to box-select. Shift adds, double-click selects the same type, Alt-click the whole army. Ctrl + number saves a group. Right-click gives an order, dragging sets the facing. The middle button moves the camera.";selection.item_selected.connect(select_squad);body.add_child(selection)
 var row:=HBoxContainer.new();body.add_child(row)
 formation=OptionButton.new();formation.size_flags_horizontal=Control.SIZE_EXPAND_FILL;formation.item_selected.connect(select_formation);row.add_child(formation)
 mode=OptionButton.new();mode.add_item("Automatic");mode.add_item("Manual");mode.item_selected.connect(select_mode);row.add_child(mode)
 var commands:=HFlowContainer.new();commands.add_theme_constant_override("h_separation",4);body.add_child(commands)
 halt_button=Button.new();halt_button.text="Stop the squad";ActionArt.decorate(halt_button,"stop",23);halt_button.pressed.connect(stop_squad);commands.add_child(halt_button)
 pause_button=Button.new();pause_button.text="Pause the battle";ActionArt.decorate(pause_button,"pause",23);pause_button.pressed.connect(func():host.toggle_simulation_pause();refresh_ui());commands.add_child(pause_button)
 retreat=Button.new();retreat.text="Retreat";retreat.tooltip_text="Withdraw the selected squad's army from battle";ActionArt.decorate(retreat,"back",23);retreat.pressed.connect(withdraw);commands.add_child(retreat)
 for button in [halt_button,pause_button,retreat]:
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  var input_minimum: Vector2=button.get_minimum_size()
  button.custom_minimum_size=Vector2(input_minimum.x,38)
 craft=HFlowContainer.new();craft.add_theme_constant_override("h_separation",4);body.add_child(craft)
 for kind in ["ladder","tower","ram","sap","camp"]:
  var button:=Button.new();button.text=str(Assault.SPECS[kind].name)+" · "+str(Assault.SPECS[kind].wood)+" wood"
  ActionArt.decorate(button,{"ladder":"wood_wall","tower":"tower","ram":"wood","sap":"stone","camp":"settler"}[kind],22)
  button.pressed.connect(func():start_siege_craft(kind));craft.add_child(button)
 var files:=HBoxContainer.new();body.add_child(files)
 var save:=Button.new();save.text="Save";ActionArt.decorate(save,"save",20);save.size_flags_horizontal=Control.SIZE_EXPAND_FILL;save.pressed.connect(func():host.save_partial());files.add_child(save)
 var load_button:=Button.new();load_button.text="Load";ActionArt.decorate(load_button,"load",20);load_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;load_button.pressed.connect(func():host.load_partial());files.add_child(load_button)
 close_button=Button.new();close_button.text="To the world map";ActionArt.decorate(close_button,"map",22);close_button.pressed.connect(func():host.close_battle_view());body.add_child(close_button)
 status=Label.new();status.text="Right-click gives an order. Shift + right-drag sets the front's facing.";status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(status)

func layout_command_panel() -> void:
 panel.custom_minimum_size.x=minf(420.0,get_viewport().get_visible_rect().size.x-24.0)
 panel.reset_size()

func start_siege_craft(kind: String) -> void:
 var unit: Variant=current_squad()
 if unit==null:return
 var result:=Assault.start(battle,unit,kind,host.game,host.battle_nav)
 status.text=str(result.error) if result.has("error") else str(Assault.SPECS[kind].name)+" is under construction."
 refresh_ui()

func current_squad() -> Variant:
 for unit in battle.squads:
  if int(unit.team)==0 and int(unit.source)==selected_source:return unit
 return null

func select_squad(index: int) -> void:
 if index<0:return
 group_filter="";selected_source=int(selection.get_item_metadata(index));formation_stamp="";refresh_ui()

func is_selected(unit: Dictionary) -> bool:
 if not Orders.available(unit):return false
 if group_filter=="picked":return picked_sources.has(int(unit.source))
 return int(unit.source)==selected_source if group_filter.is_empty() else group_filter=="all" or Orders.group_of(unit)==group_filter

func command_units() -> Array:
 var result: Array=[]
 for unit in battle.squads:
  if is_selected(unit) and Orders.can_order(unit):result.append(unit)
 return result

func apply_mouse_selection(matches:Array, additive:bool, toggle_single:=false)->void:
 var ids:Dictionary={}
 if additive:
  for unit in battle.squads:
   if is_selected(unit):ids[int(unit.source)]=true
 for unit in matches:
  if not Orders.available(unit):continue
  var id:=int(unit.source)
  if toggle_single and additive and ids.has(id):ids.erase(id)
  else:ids[id]=true
 picked_sources=ids
 group_filter="picked"
 selected_source=-1 if ids.is_empty() else int(ids.keys()[0])
 if ids.size()==1:group_filter=""
 formation_stamp=""
 refresh_ui();standards.queue_redraw()

func in_screen_box(unit:Dictionary,rect:Rect2)->bool:
 var camera:Camera3D=host.camera
 var base:=Vector3(unit.x,ground(unit.x,unit.z),unit.z)
 if not camera.is_position_behind(base) and rect.has_point(camera.unproject_position(base)):return true
 for man in unit.get("men",[]):
  if float(man.hp)<=0 or man.get("escaped",false):continue
  var at:=Vector3(man.x,base.y+.6,man.z)
  if not camera.is_position_behind(at) and rect.has_point(camera.unproject_position(at)):return true
 return false

func select_box(start:Vector2,finish:Vector2,additive:bool)->void:
 var matches:Array=[]
 var rect:=Rect2(start,finish-start).abs()
 for unit in battle.squads:
  if Orders.available(unit) and in_screen_box(unit,rect):matches.append(unit)
 apply_mouse_selection(matches,additive)

func select_point(unit:Dictionary,additive:bool,same_kind:bool,whole_army:bool)->void:
 if not same_kind and not whole_army:
  apply_mouse_selection([unit],additive,true);return
 var matches:Array=[]
 var visible_area:=get_viewport().get_visible_rect()
 for candidate in battle.squads:
  if not Orders.available(candidate):continue
  if whole_army:
   if squad_army(candidate)==squad_army(unit):matches.append(candidate)
  elif candidate.kind==unit.kind and in_screen_box(candidate,visible_area):matches.append(candidate)
 apply_mouse_selection(matches,additive)

func squad_army(unit:Dictionary)->int:
 var source:=int(unit.source)
 if source>=0 and source<host.game.units.size():return int(host.game.units[source].get("armyId",0))
 return int(unit.get("armyId",0))

func control_group(slot:int,store_selection:bool)->void:
 if store_selection:
  var members:Dictionary={}
  for unit in command_units():members[int(unit.source)]=true
  if members.is_empty():control_groups.erase(slot)
  else:control_groups[slot]=members
  status.text="Group %d · %d squads" % [slot,members.size()]
 elif control_groups.has(slot):
  var matches:Array=[]
  for unit in battle.squads:
   if Orders.available(unit) and control_groups[slot].has(int(unit.source)):matches.append(unit)
  apply_mouse_selection(matches,false)
 elif slot>=1 and slot<=GROUPS.size():select_group(slot-1)

func select_group(index: int) -> void:
 if battle.get("result")!=null or index<0 or index>=GROUPS.size():return
 var next: String=GROUPS[index]
 for unit in battle.squads:
  if Orders.can_order(unit) and (next=="all" or Orders.group_of(unit)==next):
   group_filter=next;selected_source=int(unit.source);formation_stamp="";refresh_ui();return

func show_readiness(units: Array) -> void:
 var men:=0;var morale:=0.0;var ammo:=0;var has_ammo:=false
 for unit in units:
  for man in unit.get("men",[]):
   if float(man.hp)<=0 or man.get("escaped",false):continue
   men+=1;morale+=float(man.get("morale",unit.get("morale",82)))
   if man.get("ammo")!=null:has_ammo=true;ammo+=int(man.ammo)
 readiness.text="Selected %d · Morale %d%%" % [men,roundi(morale/maxi(1,men))] if men>0 else "No troops to command"
 if has_ammo:readiness.text+=" · Ammunition %d" % ammo


func select_formation(index: int) -> void:
 if index<0:return
 var value: String=formation.get_item_metadata(index)
 for unit in command_units():
  if value=="auto":
   unit.formationManual=false
   Orders.release_post(unit)
  else:Formations.set_formation(unit,value,float(battle.elapsed),true)
 refresh_ui()

func select_mode(index: int) -> void:
 for unit in command_units():
  Orders.release_post(unit)
  unit.combatMode="manual" if index==1 else "auto";unit.attackTargetSource=null;unit.target=null;unit.manualOrder=false;unit.anchor={"x":unit.x,"z":unit.z};unit.advance=index==0
  if index==0 and unit.get("formation")=="hold":Formations.set_formation(unit,"line",float(battle.elapsed),false)
  if int(unit.source)>=0 and int(unit.source)<host.game.units.size():host.game.units[int(unit.source)].combatMode=unit.combatMode
 refresh_ui()

func stop_squad() -> void:
 for unit in command_units():
  Orders.release_post(unit)
  unit.target=null;unit.attackTargetSource=null;unit.advance=false;unit.manualOrder=false;Formations.set_formation(unit,"hold",float(battle.elapsed),true)
 status.text="The selected squads hold their position."
 refresh_ui()

func withdraw() -> void:
 var unit=current_squad()
 if unit==null:return
 Field.withdraw(battle,unit);status.text="The army is retreating behind the red line."

func animation_player(node: Node) -> AnimationPlayer:
 if node.has_meta("human_real"):return null
 if node is AnimationPlayer:return node
 for child in node.get_children():
  var player:=animation_player(child)
  if player!=null:return player
 return null

func soldier_scene(kind: String,team: int) -> Dictionary:
 var key:=kind+":"+str(team)
 if soldier_scenes.has(key):return soldier_scenes[key]
 if WARRIORS.has(kind):
  var split_warrior: String="res://assets/soldiers/split/%s.glb" % WARRIOR_FILES[kind]
  soldier_scenes[key]={"scene":load(split_warrior) if ResourceLoader.exists(split_warrior) else WARRIORS[kind],"scale":1.66,"animated":false};return soldier_scenes[key]
 if kind!="scout":
  if kind in Machines.KINDS:
   soldier_scenes[key]={"scene":Machines.scene(kind,team),"scale":1.0,"animated":false};return soldier_scenes[key]
  var path: String="res://assets/soldiers/"+kind+".glb"
  if not ResourceLoader.exists(path):
   var visual: String=DATA.data.troops.get(kind,{}).get("visual","")
   if not visual.is_empty():path="res://assets/soldiers/"+visual+".glb"
  var split: String=path.replace("res://assets/soldiers/","res://assets/soldiers/split/")
  if ResourceLoader.exists(split):path=split
  if ResourceLoader.exists(path):
   soldier_scenes[key]={"scene":load(path),"scale":1.0,"animated":true};return soldier_scenes[key]
 soldier_scenes[key]={"scene":HUMAN,"scale":1.66,"animated":false};return soldier_scenes[key]

func animate_model(key: String,man: Dictionary,unit: Dictionary) -> void:
 var now:=float(battle.elapsed)
 var hp:=float(man.get("hp",0))
 if last_hp.has(key) and hp<float(last_hp[key])-0.01:
  hit_until[key]=now+0.38
  var facing:=float(man.get("heading",0))
  if effects!=null:effects.recoil(key,-Vector3(sin(facing),0,cos(facing)))
 last_hp[key]=hp
 var hurt: bool=float(hit_until.get(key,-1.0))>now
 if unit.has("mythicKind"):
  FolkBattle.animate(models[key],man,now,hurt,host.simulation_paused or host.paused or host.menu_open,battle.get("winnerTeam")==unit.team,ground_speed(key))
  return
 if models[key].has_meta("arsenal") and animate_arms(key,man,unit,hurt):
  var armed_dog=models[key].get_node_or_null("ScoutDog")
  if armed_dog!=null:armed_dog.pose(float(battle.elapsed),man.get("moving",false))
  return
 if animations.has(key):
  var player: AnimationPlayer=animations[key]
  player.speed_scale=0.0 if host.simulation_paused or host.paused or host.menu_open else 1.0
  var bow: Node=models[key].find_child("bowWeapon",true,false);var sword: Node=models[key].find_child("swordWeapon",true,false)
  var sword_drawn: bool=man.get("weapon")=="sword"
  if bow is Node3D and not bow.has_meta("arsenal_hidden"):bow.visible=not sword_drawn
  if sword is Node3D and not sword.has_meta("arsenal_hidden"):sword.visible=sword_drawn
  var attacking: bool=float(battle.elapsed)-float(man.get("attackTime",-100))<0.6
  var name: String="attack_sword" if attacking and man.get("weapon")=="sword" and player.has_animation("attack_sword") else "attack" if attacking and player.has_animation("attack") else "hit" if hurt and player.has_animation("hit") else "walk" if man.get("moving",false) and player.has_animation("walk") else "idle"
  # paigal seisev rivi: odasein laskub põlvele, kilbimüür kükitab kilpide taha
  if name=="idle":
   var stance: String={"spear_wall":"brace","shield_wall":"shield_wall"}.get(str(unit.get("formation","")),"")
   if not stance.is_empty() and player.has_animation(stance):name=stance
  if man.get("dismounted",false) and player.has_animation("dismounted"):
   name="dismounted_attack" if attacking and player.has_animation("dismounted_attack") else "dismounted"
  elif name=="walk" and player.has_animation("run") and ground_speed(key)>=RUN_AT:
   name="run"
  if not player.has_animation(name):return
  var locomotion:=name in ["walk","run"]
  var stride_kind:="run" if locomotion and ground_speed(key)>=RUN_AT else name
  models[key].set_meta("soldier_anim",stride_kind)
  if locomotion and not models[key].has_meta("mount") and face_dt>0.:
   player.speed_scale=clampf(ground_speed(key)*player.get_animation(name).length/(2.7 if name=="run" else 1.6),0.,2.2)
  if animation_state.get(key)!=name:
   animation_state[key]=name
   var animation:=player.get_animation(name)
   if name in ["walk","run","idle","dismounted","brace","shield_wall"]:animation.loop_mode=Animation.LOOP_LINEAR
   elif name=="hit":animation.loop_mode=Animation.LOOP_NONE
   player.play(name,0.08 if name=="hit" else 0.12 if name!="brace" and name!="shield_wall" else 0.3)
 else:
  var training: bool=float(battle.elapsed)-float(man.get("attackTime",-100))<0.4
  var moving: bool=man.get("moving",false)
  # oma animatsioonita sõdur: võpatab tabamusel, odaseinas/kilbimüüris laskub kükki
  var braced: bool=not moving and str(unit.get("formation","")) in ["spear_wall","shield_wall"]
  var action:="train" if training else "hit" if hurt else "brace" if braced else ""
  models[key].set_meta("soldier_anim","attack" if training else "walk" if moving else "idle")
  if not models[key].has_meta("war_machine"):motions[key].apply(models[key],float(battle.elapsed),moving,action)
 var dog=models[key].get_node_or_null("ScoutDog")
 if dog!=null:dog.pose(float(battle.elapsed),man.get("moving",false))

## Remember a choice for the whole attack, even if the enemy changes or a
## hybrid soldier changes weapon mode between two render polls.
func attack_variant(model: Node3D,key: String,family: String,ranged: bool,attack_at: float) -> Dictionary:
 var value: Dictionary=model.get_meta("last_strike_v1",{})
 if value.get("at") == attack_at:return value
 var pool_key:="%s:%s" % [family,ranged]
 var counts: Dictionary=model.get_meta("strike_pools_v1",{})
 var count:=int(counts.get(pool_key,0))
 var number:=Strikes.variant(Moves.attack_pool(family,ranged),count,Humans.stable_hash(key+pool_key))
 counts[pool_key]=(count+1)%3
 model.set_meta("strike_pools_v1",counts)
 value={"at":attack_at,"number":number,"ranged":ranged,"family":family}
 model.set_meta("last_strike_v1",value)
 return value

## Relvaliigutus (weapon_arsenal + combat_moves): rünnak (variant kauguse ja löögi järgi) või
## kaitse, kui vastane lööb lähedalt (või tabamuse korral). false: tavaline liigutus (kõnd, ootamine).
func animate_arms(key: String,man: Dictionary,unit: Dictionary,hurt: bool) -> bool:
 var model: Node3D=models[key]
 var locked_mode:=Strikes.locked(man,float(battle.elapsed),Strikes.HEAVY_DURATION if int(man.get("strikeHeavyV1",0))>0 else Moves.ATTACK_LENGTH)
 Arsenal.show_mode(model,Arsenal.mode_for(str(unit.kind),man.get("strikeWeaponV1") if locked_mode else man.get("weapon")))
 var player: AnimationPlayer=model.get_meta("arsenal_player")
 if not is_instance_valid(player):return false
 player.speed_scale=0.0 if host.simulation_paused or host.paused or host.menu_open else 1.0
 var family:=Arsenal.family(Arsenal.current(model))
 var now:=float(battle.elapsed)
 var foe:=opponent(man,unit)
 var distance:=-1.0 if foe.is_empty() else Vector2(float(man.x),float(man.z)).distance_to(Vector2(float(foe.x),float(foe.z)))
 var clip:="";var stamp:=""
 var since:=now-float(man.get("attackTime",-100))
 var melee_phase:=-1.
 var melee_rate:=1.
 # liikuv ratsanik: hobuse kõnd/galopp jääb mudeli enda klippidest (relvaliigutus ainult paigal)
 if bool((model.get_meta("arsenal") as Dictionary).get("mounted",false)) and man.get("moving",false):
  Arsenal.hold(model,"nock",false)
  return false
 # põgenik: pooled viskavad relva minema; jookseb mudeli enda jooksuga
 if man.get("routing",false) or unit.get("routing",false):
  if not model.has_meta("arsenal_rout_checked"):
   model.set_meta("arsenal_rout_checked",true)
   if posmod(Humans.stable_hash(key+"rout"),2)==0:Arsenal.drop(model,effects)
  Arsenal.hold(model,"nock",false)
  if model.has_meta("arsenal_player_own") and player.is_playing():player.stop()
  return false
 # püssilasu suudmetuli ja suits tulevad klipi päästiku hetkel
 if model.has_meta("muzzle_at") and now>=float(model.get_meta("muzzle_at")):
  model.remove_meta("muzzle_at")
  var shot:=Arsenal.muzzle(model)
  if not shot.is_empty() and effects!=null:effects.muzzle(shot[0],shot[1])
 var nock:=false;var thrown:=false
 var result: Variant=battle.get("result")
 var won: bool=result!=null and ((str(result)=="victory" and int(unit.team)==0) or (str(result)=="defeat" and int(unit.team)!=0))
 var formation:=str(unit.get("formation",""))
 var heavy:=int(man.get("strikeHeavyV1",0)) if unit.has("heroId") and Strikes.locked(man,now,Strikes.HEAVY_DURATION) else 0
 if since>=0.0 and since<(Strikes.HEAVY_DURATION if heavy>0 else Moves.ATTACK_LENGTH):
  stamp=str(man.get("attackTime"))
  var shot_ranged:=bool(man.get("strikeRangedV1",false)) if Strikes.locked(man,now,Strikes.HEAVY_DURATION) else man.get("projectile")!=null or family in RANGED_FAMILIES and distance>=3.4
  var chosen:=attack_variant(model,key,family,shot_ranged,float(man.get("attackTime",-99.)))
  var number:=int(chosen.number)
  family=str(chosen.family)
  shot_ranged=bool(chosen.ranged)
  clip=Moves.clip(family,"power",heavy) if heavy>0 else Moves.clip(family,"attack",number)
  if not shot_ranged and family in ["sword","axe","mace","spear","pike","polearm"] and number in [1,2,3]:
   var weight:=.59 if heavy>0 else .48 if family in ["axe","mace","polearm"] else .33
   var duration:=Strikes.HEAVY_DURATION if heavy>0 else Moves.ATTACK_LENGTH
   var impact:=duration*.53 if heavy>0 else float(Moves.FAMILIES[family].attack[number-1])
   melee_phase=Moves.stroke_time(since,impact,duration,weight)
   var ahead:=minf(since+.016,duration)
   melee_rate=(Moves.stroke_time(ahead,impact,duration,weight)-melee_phase)/maxf(.0001,ahead-since)
  if family=="bow" and shot_ranged and Moves.NOCK_WINDOWS.has(number):nock=since>=float(Moves.NOCK_WINDOWS[number][0]) and since<float(Moves.NOCK_WINDOWS[number][1])
  if family=="javelin" and shot_ranged and Moves.THROW_RELEASE.has(number):thrown=since>=float(Moves.THROW_RELEASE[number])
  if family=="gun" and shot_ranged and Moves.FLASH_AT.has(number) and animation_state.get(key)!=clip+"@"+stamp:model.set_meta("muzzle_at",float(man.attackTime)+float(Moves.FLASH_AT[number]))

 elif Moves.RELOAD_LENGTHS.has(family) and since>=Moves.ATTACK_LENGTH and since<Moves.ATTACK_LENGTH+float(Moves.RELOAD_LENGTHS[family]) and (distance<0.0 or distance>=3.4) and not man.get("moving",false):
  # kaugrelv laetakse pärast lasku uuesti
  stamp=str(man.get("attackTime"))+"r";clip=Moves.clip(family,"reload",1)
 elif not foe.is_empty() and distance>=0.0 and distance<4.5 and now-float(foe.get("attackTime",-100))>=0.0 and now-float(foe.get("attackTime",-100))<Moves.GUARD_LENGTH:
  # vastane lööb lähedalt: kilbi, varre või relvaga tõrje või põige
  stamp="g"+str(foe.get("attackTime"))
  clip=Moves.clip(family,"guard",1+posmod(Humans.stable_hash(key+stamp),2))
 elif hurt and posmod(Humans.stable_hash(key+str(hit_until.get(key,0.0))),3)==0:
  stamp="h"+str(hit_until.get(key,0.0))
  clip=Moves.clip(family,"guard",1+posmod(Humans.stable_hash(stamp+key),2))
 elif won and not man.get("moving",false):
  # võitjad tõstavad relvad
  stamp="cheer";clip=Moves.cheer_clip(family)
 elif result!=null and not man.get("moving",false) and player.has_animation(Moves.tired_clip(family)):
  # kaotanud pool: relvad langevad, pead norgus
  stamp="tired";clip=Moves.tired_clip(family)
 elif not man.get("moving",false) and formation in ["spear_wall","shield_wall"] and (player.has_animation(Moves.hold_clip(family,"brace" if formation=="spear_wall" else "wall")) or player.has_animation(Moves.hold_clip(family,"wall"))):
  # rivi hoiak: odasein põlvel/madalal, kilbimüür kilpide taga
  var hold:="brace" if formation=="spear_wall" and player.has_animation(Moves.hold_clip(family,"brace")) else "wall"
  stamp="hold";clip=Moves.hold_clip(family,hold)
 elif not hurt and not man.get("moving",false) and mood(man)!="" and player.has_animation(Moves.clip_for_mood(family,mood(man))):
  # väsinud või haavatud: relv vajub; kõikuv moraal: piilub üle õla tagasi (enne põgenemist)
  stamp=mood(man);clip=Moves.clip_for_mood(family,stamp)
 elif not hurt and not man.get("moving",false) and charging_at(foe,unit,distance) and (player.has_animation(Moves.hold_clip(family,"brace")) or player.has_animation(Moves.hold_clip(family,"wall"))):
  # vastase ratsavägi kihutab peale: odad ja piigid toetatakse maha, kilbid tõstetakse ette
  var brace:="brace" if player.has_animation(Moves.hold_clip(family,"brace")) else "wall"
  stamp="hold";clip=Moves.hold_clip(family,brace)
 elif not hurt and not foe.is_empty() and distance>=0.0 and not man.get("moving",false) and (distance<4.5 or distance<READY_REACH and (family in RANGED_FAMILIES or now-float(foe.get("attackTime",-100))<6.0 or foe.get("moving",false))):
  # löökide vahel valvel; ka siis, kui vastane läheneb (lähivõitlus) või on laskekaugusel (kaugrelv)
  stamp="ready";clip=Moves.ready_clip(family)
 Arsenal.hold(model,"nock",nock)
 if family=="javelin":Arsenal.hold(model,"ranged",not thrown)
 # pikad relvad kõndides õlal/püsti (jalad mudeli enda kõnnist); joostes ja taganedes tavaline jooks
 if clip.is_empty() and man.get("moving",false) and ground_speed(key)<RUN_AT and not man.get("routing",false) and not unit.get("routing",false) and unit.get("formation")!="charge" and player.has_animation(Moves.carry_clip(family)):
  stamp="carry";clip=Moves.carry_clip(family)
  model.set_meta("soldier_anim","walk")
  if animation_state.get(key)!=clip+"@"+stamp:
   animation_state[key]=clip+"@"+stamp;player.play(clip,0.2);player.seek(Moves.phase_of(Humans.stable_hash(key),player.current_animation_length),false)
  if face_dt>0.:player.speed_scale=clampf(ground_speed(key)*player.current_animation_length/1.6,0.,1.6)
  return true
 if clip.is_empty() or not player.has_animation(clip):
  if model.has_meta("arsenal_player_own") and player.is_playing():player.stop()
  return false
 model.set_meta("soldier_anim","combat")
 var state:=clip+"@"+stamp
 var looping: bool=stamp in LOOPING_STAMPS
 if looping:player.speed_scale*=Moves.tempo_of(Humans.stable_hash(key))
 # Animate from battle time, including on a late LOD switch or a pause.
 if melee_phase>=0.:player.speed_scale*=melee_rate
 if animation_state.get(key)!=state:
  animation_state[key]=state
  # Match the first pose to the elapsed action instead of restarting
  # its wind-up on every late animation poll. Do not fast-forward a blend
  # for cooldown, ranged or mounted clips.
  var foot_melee:=family in ["axe","mace","sword"] and not bool((model.get_meta("arsenal") as Dictionary).get("mounted",false))
  var blend:=0.25 if looping else 0.1
  if foot_melee:
   if stamp=="ready":blend=.16
   elif clip.contains("_attack_") or clip.contains("_guard_"):blend=.075
  player.play(clip,blend)
  # New carriers can appear halfway through an attack. During the
  # initial blend, compensate elapsed time even on sub-40 ms polls.
  # A later LOD switch joins the retimed strike directly.
  if melee_phase>=0.:
   player.seek(minf(since if since<=blend else melee_phase,player.current_animation_length),false)
  elif (foot_melee and clip.contains("_attack_") or clip.contains("_power_")) and since>0.0:
   player.seek(minf(since,.08),false)
  # korduv ootepoos algab igal sõduril eri kohast (rivi ei liigu ühes taktis)
  if looping:player.seek(Moves.phase_of(Humans.stable_hash(key),player.current_animation_length),false)

 if melee_phase>=0. and absf(player.current_animation_position-melee_phase)>.04:
  player.seek(minf(melee_phase,player.current_animation_length),false)
 return true

## Nähtav suund: lähivõitluses pöörab sõdur end oma vastase poole (ka siis, kui rüsinas nihutatakse
## külgsuunas); rivis (odasein, kilbimüür) ja põgenedes jääb simulatsiooni suund. Pööre on sujuv.
## Ainult välimus: simulatsiooni man.heading ei muutu.
func facing(key: String,man: Dictionary,unit: Dictionary) -> float:
 var want:=float(man.get("heading",0))
 var turn_rate:=FACE_TURN
 var motion:Vector2=velocity.get(key,Vector2.ZERO)
 if motion.length_squared()>.16 and (State.Contact.troop_role(unit.kind)=="cavalry" or str(unit.get("formation","")) not in ["spear_wall","shield_wall"]):
  want=atan2(motion.x,motion.y)
  if State.Contact.troop_role(unit.kind)=="cavalry":turn_rate=4.5
 elif not man.get("routing",false) and not unit.get("routing",false):
  var now:=float(battle.get("elapsed",0.0))
  var hero:=unit.has("heroId")
  var length:=Strikes.HEAVY_DURATION if hero and int(man.get("strikeHeavyV1",0))>0 else Moves.ATTACK_LENGTH
  if str(unit.get("formation","")) not in ["spear_wall","shield_wall"] and Strikes.locked(man,now,length):
   want=float(man.get("strikeAimV1",want))
   turn_rate=20.0 if hero else 13.0
  elif str(unit.get("formation","")) not in ["spear_wall","shield_wall"] and not unit.get("manualOrder",false):
   var foe:=opponent(man,unit)
   if not foe.is_empty() and float(foe.get("hp",0.0))>0.0 and not foe.get("escaped",false):
    var dx:=float(foe.x)-float(man.x);var dz:=float(foe.z)-float(man.z)
    var near:=dx*dx+dz*dz
    var reach:=7.0 if hero else FACE_REACH
    if near<reach*reach and near>.0001:want=atan2(dx,dz)
 if not shown_yaw.has(key):shown_yaw[key]=want;return want
 var yaw:=float(shown_yaw[key])
 var turn:=wrapf(want-yaw,-PI,PI)
 yaw=wrapf(yaw+clampf(turn,-turn_rate*face_dt,turn_rate*face_dt),-PI,PI)
 shown_yaw[key]=yaw
 return yaw

const READY_REACH:=16.0       # nii lähedale jõudnud vastase puhul võetakse relv valmis
const RANGED_FAMILIES:=["bow","crossbow","gun","sling","javelin"]
const CHARGE_REACH:=14.0      # ratsarünnakut oodatakse sellest kaugusest
## Kas vastane on ratsanik (või vanker), kes kihutab peale (lähemal kui CHARGE_REACH, kuid veel mitte kokkupõrkes)?
func charging_at(foe: Dictionary,unit: Dictionary,distance: float) -> bool:
 if foe.is_empty() or distance<2.0 or distance>CHARGE_REACH or not foe.get("moving",false):return false
 for team in battle_teams:
  if int(team)==int(unit.team):continue
  var foe_unit: Variant=unit_lookup.get(str(team)+":"+str(foe.get("id")))
  if foe_unit is Dictionary:
   return Contact.troop_role(str(foe_unit.kind))=="cavalry" or str(foe_unit.get("formation",""))=="charge" and str(foe_unit.kind)=="chariot"
 return false

## Sõduri meeleolu simulatsiooni järgi: "tired" (väsimus üle TIRED_AT või elu alla WOUNDED_AT),
## "waver" (moraal alla WAVER_AT, kuid ei põgene), muidu "".
const TIRED_AT:=45.0
const WOUNDED_AT:=0.3
const WAVER_AT:=40.0
const LOOPING_STAMPS:=["ready","hold","cheer","tired","waver"]
func mood(man: Dictionary) -> String:
 if float(man.get("morale",100))<WAVER_AT:return "waver"
 if float(man.get("fatigue",0))>=TIRED_AT or float(man.get("hp",1))<float(man.get("maxHp",1))*WOUNDED_AT:return "tired"
 return ""

## Sõduri vastane (lähim vaenlane, kelle poole ta liigub või keda ründab).
func opponent(man: Dictionary,unit: Dictionary) -> Dictionary:
 var id: Variant=man.get("targetId")
 if id==null:return {}
 for team in battle_teams:
  if int(team)==int(unit.team):continue
  var other: Variant=men_lookup.get(str(team)+":"+str(id))
  if other is Dictionary:return other
 return {}

func correct_soldier_materials(node: Node,team: int) -> void:
 _correct_soldier_materials(node,team)
 preload("res://scripts/character_paint.gd").paint_marker(node)

func _correct_soldier_materials(node: Node,team: int) -> void:
 if node is MeshInstance3D and node.mesh!=null:
  for surface in node.mesh.get_surface_count():
   var mesh_key:=str(node.mesh.get_instance_id())+":"+str(surface)
   if not soldier_color_surfaces.has(mesh_key):
    var arrays: Array=node.mesh.surface_get_arrays(surface)
    soldier_color_surfaces[mesh_key]=arrays[Mesh.ARRAY_COLOR]!=null and not arrays[Mesh.ARRAY_COLOR].is_empty()
   var original: Material=node.get_active_material(surface)
   if not original is BaseMaterial3D:continue
   if original.resource_name=="shield_face":
    var paint_key:="shield:%d"%team
    if not soldier_materials.has(paint_key):
     var cover:=ShaderMaterial.new()
     cover.shader=preload("res://scripts/shield_face.gdshader")
     cover.set_shader_parameter("hide_paint",preload("res://assets/painted/people/leather.webp"))
     var dye:=preload("res://scripts/wardrobe_issue.gd").pigment(preload("res://scripts/match_setup.gd").tint(team))
     cover.set_shader_parameter("tincture",dye.lerp(Color("80765a"),.24))
     soldier_materials[paint_key]=cover
    node.set_surface_override_material(surface,soldier_materials[paint_key])
    continue
   var faction: bool=str(original.resource_name)=="team_color"
   if not faction and (not soldier_color_surfaces[mesh_key] or original.vertex_color_use_as_albedo):continue
   var key:=str(original.get_instance_id())+":"+(str(team) if faction else "base")
   if not soldier_materials.has(key):
    var material: BaseMaterial3D=original.duplicate()
    if soldier_color_surfaces[mesh_key]:material.vertex_color_use_as_albedo=true
    if faction:material.albedo_color=preload("res://scripts/wardrobe_issue.gd").pigment(preload("res://scripts/match_setup.gd").tint(team))
    soldier_materials[key]=material
   node.set_surface_override_material(surface,soldier_materials[key])
 for child in node.get_children():_correct_soldier_materials(child,team)

func add_faction_strip(model: Node3D,team: int) -> void:
 var skeleton:=Motion.find_skeleton(model)
 if skeleton==null or skeleton.find_bone("chest")<0:return
 var attachment:=BoneAttachment3D.new();attachment.bone_name="chest";skeleton.add_child(attachment)
 var ribbon:=MeshInstance3D.new();var shape:=BoxMesh.new();shape.size=Vector3(0.11,0.14,0.012);ribbon.mesh=shape;ribbon.position=Vector3(0.10,-0.09,0.125);ribbon.rotation.z=-0.12
 if not faction_materials.has(team):
  var material:=StandardMaterial3D.new();material.albedo_color=preload("res://scripts/match_setup.gd").tint(team);material.roughness=0.9;faction_materials[team]=material
 ribbon.material_override=faction_materials[team];attachment.add_child(ribbon)

func sync_siege_models() -> void:
 var active: Dictionary={}
 for work in battle.get("siegeWorks",[]):
  if work.get("destroyed",false):continue
  var key:=str(int(work.id));active[key]=true
  if not siege_models.has(key):
   var name: String=str(work.kind)
   if name=="ladder":
    var height:=float(work.get("height",3.8));var heights: Array=[2.4,3.1,3.8,6.4,7.25];var nearest:float=heights[0]
    for value in heights:
     if absf(float(value)-height)<absf(nearest-height):nearest=float(value)
    name="ladder_"+str(nearest)
   elif name=="camp":name="camp_"+str(clampi(int(work.team),0,3))
   var path: String="res://assets/siege/"+name+".glb"
   if not ResourceLoader.exists(path):continue
   var model: Node3D=load(path).instantiate();add_child(model);siege_models[key]=model
  var model: Node3D=siege_models[key];var offset:=0 if work.kind=="camp" else 5 if work.kind=="ladder" else 4
  var x:=float(work.x)-float(work.inwardX)*offset;var z:=float(work.z)-float(work.inwardZ)*offset
  model.position=Vector3(x,ground(x,z),z);model.rotation.y=atan2(float(work.inwardX),float(work.inwardZ))
  model.scale=Vector3(1,(float(work.get("height",3.8))/3.8 if work.kind=="tower" else 1.0)*(0.23+0.77*clampf(float(work.progress)/maxf(1,float(work.duration)),0,1)),1)
 for key in siege_models.keys():
  if not active.has(key):siege_models[key].queue_free();siege_models.erase(key)

func sync_ballistas() -> void:
 var active: Dictionary={}
 for post in battle.get("defensePosts",[]):
  if not post.get("ballista") is Dictionary or not post.get("active",true):continue
  var key:=str(int(post.buildingIndex));active[key]=true
  if not ballista_models.has(key):var model:=SiegeVisual.ballista();add_child(model);ballista_models[key]=model
  var model: Node3D=ballista_models[key];model.position=Vector3(post.x,ground(post.x,post.z)+float(post.ballista.height)-0.65,post.z);model.rotation.y=float(post.ballista.get("heading",0))
  var shot_at:=float(battle.elapsed)-float(last_bolt.get(Vector2i(roundi(float(post.x)*4.0),roundi(float(post.z)*4.0)),-INF));Machines.animate(model,float(battle.elapsed),0.0,0.0,"idle",shot_at)
 for key in ballista_models.keys():
  if not active.has(key):ballista_models[key].queue_free();ballista_models.erase(key)
 var flying: Dictionary={}
 for shot in battle.get("ballistaShots",[]):
  if shot.get("resolved",false):continue
  var key:=str(int(shot.id));flying[key]=true
  last_bolt[Vector2i(roundi(float(shot.x)*4.0),roundi(float(shot.z)*4.0))]=float(shot.startedAt)
  if not ballista_bolts.has(key):var bolt:=SiegeVisual.bolt();add_child(bolt);ballista_bolts[key]=bolt
  var bolt: Node3D=ballista_bolts[key];var t:=clampf((float(battle.elapsed)-float(shot.startedAt))/maxf(0.001,float(shot.landsAt)-float(shot.startedAt)),0,1)
  var x:=lerpf(float(shot.x),float(shot.toX),t);var z:=lerpf(float(shot.z),float(shot.toZ),t)
  bolt.position=Vector3(x,ground(x,z)+lerpf(float(shot.fromY),float(shot.toY),t),z);bolt.rotation.y=atan2(float(shot.toX)-float(shot.x),float(shot.toZ)-float(shot.z))
 for key in ballista_bolts.keys():
  if not flying.has(key):ballista_bolts[key].queue_free();ballista_bolts.erase(key)

func sync_models() -> void:
 var alive_ids: Dictionary={}
 var visible_markers: Dictionary={}
 var dead_ids: Dictionary={}
 for unit in battle.squads:
  if unit.get("reserve",false) or unit.get("retreated",false):continue
  for man in unit.get("men",[]):
   if float(man.hp)<=0 and not man.get("escaped",false):dead_ids[str(int(unit.team))+":"+str(man.id)]=true
   if float(man.hp)<=0 or man.get("escaped",false):continue
   var key: String=str(int(unit.team))+":"+str(man.id);alive_ids[key]=true
   men_lookup[key]=man;unit_lookup[key]=unit;battle_teams[int(unit.team)]=true
   if not models.has(key) and unit.has("mythicKind"):
    var fighter:=FolkBattle.fighter(unit,int(man.index),Humans.stable_hash(key))
    add_child(fighter);models[key]=fighter;animations[key]=fighter.get_meta("player")
   if not models.has(key):
    var model_info:=soldier_scene(str(unit.kind),int(unit.team));var scene: PackedScene=model_info.scene
    var model: Node3D=scene.instantiate();model.scale=Vector3.ONE*float(model_info.scale);add_child(model);models[key]=model
    var design: Dictionary=unit.get("kitPattern",{})
    if unit.has("heroWeapon"):
     design=design.duplicate();design.hero_weapon=str(unit.heroWeapon);design.hero_weapon_tier=int(unit.get("heroWeaponTier",1))
    Arsenal.arm(model,str(unit.kind),Humans.stable_hash(key),design,int(unit.team),unit.has("heroId"))
    correct_soldier_materials(model,int(unit.team))
    if unit.kind=="scout":
     var dog:=Dog.new();dog.name="ScoutDog"
     dog.position=Vector3(0.55,0,-0.15)/float(model_info.scale);dog.scale=Vector3.ONE/float(model_info.scale);model.add_child(dog)
    var dressed:=Humans.dress_soldier(model,str(unit.kind),int(unit.team),Humans.stable_hash(key),float(model_info.scale),str(unit.get("kitIssue","standard")),str(unit.get("grade","standard")),unit.get("kitPattern",{}))
    if dressed:Arsenal.attach_near(model,Humans.SOLDIER_DETAIL_DISTANCE)
    Cavalry.mount(model,str(unit.kind),int(unit.team),Humans.stable_hash(key))
    if unit.has("heroId"):add_hero_nameplate(model,unit)
    if not model_info.animated and not dressed:add_faction_strip(model,int(unit.team))
    var player:=animation_player(model)
    if player!=null and model_info.animated:animations[key]=player
    else:
     var motion:=Motion.new();motion.phase=float(man.get("index",0))*0.17;motions[key]=motion
   var point:=measure_motion(key,man)
   var model: Node3D=models[key]
   model.position=Vector3(point.x,ground(point.x,point.y)+float(man.get("elevation",unit.get("wallElevation",0))),point.y)
   model.rotation.y=facing(key,man,unit)
   if effects!=null:model.position+=effects.recoil_offset(key)
   if model.has_meta("mount"):model.set_meta("battle_speed",ground_speed(key))
   if animation_clock<=0 or unit.has("mythicKind"):animate_model(key,man,unit)
  var id: String=str(int(unit.team))+":"+str(int(unit.source));visible_markers[id]=true
  if not markers.has(id):
   var special: bool=unit.has("heroId")
   var ring:=MeshInstance3D.new();var mesh:=TorusMesh.new()
   mesh.inner_radius=.68 if special else 2.4;mesh.outer_radius=.76 if special else 2.7;ring.mesh=mesh
   var mat:=StandardMaterial3D.new()
   mat.albedo_color=Color("cba664") if special else preload("res://scripts/match_setup.gd").tint(int(unit.team))
   mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ring.material_override=mat;add_child(ring);markers[id]=ring
  markers[id].position=Vector3(unit.x,ground(unit.x,unit.z)+0.15,unit.z)
  markers[id].visible=float(unit.hp)>0
  markers[id].scale=Vector3.ONE*(1.35 if is_selected(unit) else 1.0)
 for key in models.keys():
  if not alive_ids.has(key):
   if dead_ids.has(key):fall(key)
   else:models[key].queue_free()
   models.erase(key);motions.erase(key);animations.erase(key);animation_state.erase(key);last_hp.erase(key);hit_until.erase(key);soldier_steps.erase(key);previous_ground.erase(key);velocity.erase(key);men_lookup.erase(key);unit_lookup.erase(key);shown_yaw.erase(key)
 for key in markers.keys():
  if not visible_markers.has(key):markers[key].visible=false

func add_hero_nameplate(model: Node3D,unit: Dictionary) -> void:
 var badge:=Label3D.new()
 badge.name="HeroNameplate"
 badge.text="✦ %s · %s %d" % [unit.get("heroName","Hero"),tr("Level"),int(unit.get("heroLevel",1))]
 badge.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 badge.font_size=42
 badge.outline_size=9
 badge.modulate=Color("f6dc91")
 badge.pixel_size=.0057
 badge.position=Vector3(0,2.1,0)/maxf(.1,model.scale.y)
 model.add_child(badge)

func sync_projectiles() -> void:
 var shown: Dictionary={}
 var firearms=["musketeer","rifleman","motorized","arquebusier","cuirassier","field_cannon","line_infantry","dragoon","industrial_artillery","modern_infantry","machinegun_team","tank","rocket_team"]
 for unit in battle.squads:
  if unit.get("reserve",false):continue
  for man in unit.get("men",[]):
   var projectile: Variant=man.get("projectile");var shot: Variant=man.get("shot");var at: Variant=man.get("attackTime")
   if shot==null or projectile==null or at==null or unit.get("retreated",false):continue
   var gun: bool=unit.kind in firearms;var duration:=1.1 if projectile=="stone" else 0.24 if unit.kind=="musketeer" else 0.14 if gun else 0.65
   var thrown:bool=projectile=="stone" and unit.get("mythicKind")=="orc"
   var since:=float(battle.elapsed)-float(at)
   var f:float=FolkBattle.stone_progress(since) if thrown else since/duration
   if f>=0.9 and effects!=null and projectile!="stone" and not gun:
    # nool maandus: jääb sihtmärgi lähedale maasse
    var heading:=Vector3(float(shot.toX)-float(shot.x),0,float(shot.toZ)-float(shot.z))
    effects.arrow_landed(str(int(unit.team))+":"+str(man.id)+"@"+str(at),Vector3(float(shot.toX),0,float(shot.toZ)),heading.normalized() if heading.length_squared()>0 else Vector3.FORWARD)
   if f<0 or f>=1:continue
   var key: String=str(int(unit.team))+":"+str(man.id);shown[key]=true
   if thrown:
    if not shot_models.has(key):
     var stone:=FolkBattle.Gear.piece("orc_throw_stone",int(unit.mythicAge))
     if stone==null:continue
     add_child(stone)
     shot_models[key]=stone
    var rock:MeshInstance3D=shot_models[key]
    rock.visible=true
    if rock.get_meta("cast_at",-1.)!=at:
     var hand:Node3D=models[key].get_meta("orc_gear",null) if models.has(key) else null
     var origin:=to_local(hand.global_position) if hand!=null else Vector3(shot.x,ground(shot.x,shot.z)+1.75,shot.z)
     rock.set_meta("origin",origin)
     rock.set_meta("cast_at",at)
    var start:Vector3=rock.get_meta("origin")
    var end:=Vector3(shot.toX,ground(shot.toX,shot.toZ)+1.,shot.toZ)
    rock.position=start.lerp(end,f)+Vector3.UP*sin(PI*f)*minf(start.distance_to(end)*.13,1.3)
    rock.rotation.x=f*TAU
    continue
   if not shot_models.has(key):
    var shape: Mesh
    if projectile=="stone":
     var sphere:=SphereMesh.new();sphere.radius=0.36;sphere.height=0.72;shape=sphere
    else:
     var cylinder:=CylinderMesh.new();cylinder.top_radius=0.025;cylinder.bottom_radius=0.025;cylinder.height=0.5 if gun else 0.8;shape=cylinder
    var model:=MeshInstance3D.new();model.mesh=shape
    var material:=StandardMaterial3D.new();material.albedo_color=Color("ffd680") if gun else Color("e7d9b7");material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;model.material_override=material;add_child(model);shot_models[key]=model
   var model: MeshInstance3D=shot_models[key];model.visible=true
   var x:=lerpf(float(shot.x),float(shot.toX),f);var z:=lerpf(float(shot.z),float(shot.toZ),f)
   var y0:=ground(shot.x,shot.z)+(1.3 if gun else 1.5);var y1:=ground(shot.toX,shot.toZ)+1.0
   model.position=Vector3(x,lerpf(y0,y1,f)+(0 if gun else sin(PI*f)*(8 if projectile=="stone" else 3)),z)
   if projectile!="stone":
    var direction:=Vector3(float(shot.toX)-float(shot.x),y1-y0+(0 if gun else cos(PI*f)*9),float(shot.toZ)-float(shot.z)).normalized()
    if direction.length_squared()>0:model.quaternion=Quaternion(Vector3.UP,direction)
 for key in shot_models:
  if not shown.has(key):shot_models[key].visible=false
 var impact_ids: Dictionary={}
 for hit in battle.get("rockImpacts",[]):
  var key: String=str(hit.id);impact_ids[key]=true
  if not impact_models.has(key):
   var model:=MeshInstance3D.new();var ring:=TorusMesh.new();ring.inner_radius=0.78;ring.outer_radius=1.0;model.mesh=ring
   var material:=StandardMaterial3D.new();material.albedo_color=Color("cfa982") if int(hit.friendlies)>0 else Color("bbb49f");material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;model.material_override=material;add_child(model);impact_models[key]=model
  var model: MeshInstance3D=impact_models[key];var age:=maxf(0,float(battle.elapsed)-float(hit.at));model.position=Vector3(hit.x,ground(hit.x,hit.z)+0.13,hit.z);model.scale=Vector3.ONE*float(hit.radius)*(0.25+0.75*minf(1,age/0.8))
  var material: StandardMaterial3D=model.material_override;material.albedo_color.a=maxf(0,0.65-age*0.55)
 for key in impact_models.keys():
  if not impact_ids.has(key):impact_models[key].queue_free();impact_models.erase(key)

func refresh_ui() -> void:
 var own:=0;var enemy:=0
 for unit in battle.squads:
  if unit.get("reserve",false) or unit.get("retreated",false):continue
  for man in unit.get("men",[]):
   if float(man.hp)>0 and not man.get("escaped",false):
    if int(unit.team)==0:own+=1
    else:enemy+=1
 info.text=("Victory!" if battle.get("result")=="victory" else "The army retreated." if battle.get("result")=="retreat" else "Battle lost." if battle.get("result")!=null else "Your troops %d · Enemy %d · Reserve %d" % [own,enemy,int(battle.get("reserveMen",0))])
 if battle.get("fortress") is Dictionary:
  var fort: Dictionary=battle.fortress
  info.text+=" · Fortress %d / %d" % [ceili(maxf(0,float(fort.hp))),ceili(float(fort.maxHp))]
 var ids:=PackedStringArray()
 for unit in battle.squads:
  if Orders.available(unit):ids.append(str(int(unit.source)))
 var stamp:=",".join(ids)
 if stamp!=selection_stamp:
  selection_stamp=stamp;selection.clear()
  if not str(selected_source) in ids:selected_source=int(ids[0]) if not ids.is_empty() else -1
  for id in ids:
   var source:=int(id)
   for unit in battle.squads:
    if int(unit.team)==0 and int(unit.source)==source:
     var title:=str(DATA.data.troops.get(unit.kind,{}).get("name",unit.kind))+" · "+id
     if unit.has("mythicKind"):
      var label:=tr("Orc stone throwers") if unit.kind=="slinger" else tr("Orc warriors") if unit.mythicKind=="orc" else tr("Trolls")
      title=label+" · "+id
     if unit.has("heroId"):title="%s · %s %d" % [unit.get("heroName","Hero"),tr("Level"),int(unit.get("heroLevel",1))]
     ActionArt.add_choice(selection,Standards.insignia(unit.kind),title);selection.set_item_metadata(selection.item_count-1,source)
     if source==selected_source:selection.select(selection.item_count-1)
     break
 var units:=command_units()
 if not group_filter.is_empty() and (current_squad()==null or not is_selected(current_squad())):
  selected_source=-1 if units.is_empty() else int(units[0].source)
 for i in group_buttons.size():
  var available:=false
  for candidate in battle.squads:
   if Orders.can_order(candidate) and (i==0 or Orders.group_of(candidate)==GROUPS[i]):available=true;break
  group_buttons[i].disabled=not available or battle.get("result")!=null
  group_buttons[i].set_pressed_no_signal(group_filter==GROUPS[i])
 for i in selection.item_count:
  if int(selection.get_item_metadata(i))==selected_source:selection.select(i);break
 if not group_filter.is_empty():
  selection.select(-1)
  selection.text=("Selection" if group_filter=="picked" else GROUP_NAMES[GROUPS.find(group_filter)])+" · %d squads" % units.size()
 show_readiness(units)
 var unit=current_squad();craft.visible=group_filter.is_empty() and battle.get("fortress") is Dictionary and unit!=null and int(unit.team)!=int(battle.fortress.team) and battle.get("result")==null
 if battle.get("result")!=null:
  var losses: Dictionary=battle.get("casualties",{})
  var other_losses:=0
  for team in losses:
   if int(team)!=0:other_losses+=int(losses[team])
  status.text="Fallen · your troops %d · enemy %d" % [int(losses.get("0",0)),other_losses]
 selection.disabled=ids.is_empty() or battle.get("result")!=null
 retreat.disabled=unit==null or not group_filter.is_empty() or battle.get("result")!=null
 halt_button.disabled=units.is_empty() or battle.get("result")!=null
 pause_button.disabled=battle.get("result")!=null
 pause_button.text="Continue the battle" if host.simulation_paused else "Pause the battle"
 pause_button.tooltip_text=pause_button.text
 ActionArt.decorate(pause_button,"play" if host.simulation_paused else "pause",23)
 close_button.visible=battle.get("result")!=null or battle.has("raid")
 mode.disabled=units.is_empty() or battle.get("result")!=null;formation.disabled=mode.disabled
 if unit!=null:
  var mixed:=units.any(func(other):return other.get("combatMode","auto")!=unit.get("combatMode","auto"))
  mode.select(-1 if mixed else 1 if unit.get("combatMode")=="manual" else 0)
  if mixed:mode.text="Different modes"
  var options:=Formations.options(unit)
  for other in units:
   var supported:=Formations.options(other)
   options=options.filter(func(item):return item in supported)
  var form_stamp:=str(selected_source)+":"+str(options)
  if form_stamp!=formation_stamp:
   formation_stamp=form_stamp;formation.clear();formation.add_item("Formation: automatic");formation.set_item_metadata(0,"auto")
   for item in options:formation.add_item(str(Formations.FORMATIONS[item].name));formation.set_item_metadata(formation.item_count-1,item)
  var desired: String=unit.get("formation","line") if unit.get("formationManual",false) else "auto"
  for other in units:
   var other_form: String=other.get("formation","line") if other.get("formationManual",false) else "auto"
   if desired!=other_form:desired="";break
  if desired.is_empty():formation.select(-1);formation.text="Different formations"
  for i in formation.item_count:
   if formation.get_item_metadata(i)==desired:formation.select(i);break

func _process(delta: float) -> void:
 if battle.is_empty():return
 if not outer_tiles_pending.is_empty():load_outer_tile()
 face_dt=0.0 if host.simulation_paused or host.paused or host.menu_open else delta
 animation_clock-=delta;sync_models();sync_siege_models();sync_ballistas();sync_projectiles();follow_soldiers(0.0 if host.simulation_paused or host.paused or host.menu_open else delta)
 motion_remaining=maxf(0.,motion_remaining-face_dt)
 if host.get("camera") is Camera3D:canopy.update(host.camera,models,delta)
 wilderness.update(self,host.get("battle_nav"),face_dt)
 update_fallen(0.0 if host.simulation_paused or host.paused or host.menu_open else delta)
 if effects!=null:
  var cam: Camera3D=host.camera if "camera" in host else get_viewport().get_camera_3d()
  effects.update(0.0 if host.simulation_paused or host.paused or host.menu_open else delta,models,battle,cam.global_position if cam!=null else Vector3.ZERO)
 if animation_clock<=0:animation_clock=0.08
 ui_clock+=delta
 if ui_clock>=0.3:ui_clock=0;refresh_ui()

## Uued inimesed järgivad lähedal olevate sõdurite animatsioone (kaugemal on vana mudel).
func follow_soldiers(dt:=0.0) -> void:
 var camera: Camera3D=host.camera if host!=null and "camera" in host else get_viewport().get_camera_3d()
 if camera==null:return
 var eye:=camera.global_position;var limit:=Humans.SOLDIER_DETAIL_DISTANCE+4.0
 for key in models:
  var model: Node3D=models[key]
  var away:=model.global_position.distance_to(eye)
  if model.visible and away<MACHINE_DISTANCE and (model.has_meta("mount") or model.has_meta("war_machine")) and dt>0.0:
   if away>=limit or not Humans.is_dressed_soldier(model):   # far off only the horse or the machine itself still moves
    if model.has_meta("mount"):Cavalry.update(model,dt)
    else:Crew.animate(model,dt,ground_covered(key,model,dt),false)
    continue
  if Humans.is_dressed_soldier(model) and model.visible and away<limit:
   # Past thirty metres every other frame is enough; half the soldiers take each turn.
   if away>30.0 and dt>0.0:
    var owed:=float(model.get_meta("follow_owed",0.0))+dt
    if (Engine.get_process_frames()+model.get_index())%2==0:model.set_meta("follow_owed",owed);continue
    model.set_meta("follow_owed",0.0);follow_one(key,model,owed);continue
   follow_one(key,model,dt)

const MACHINE_DISTANCE:=170.0
func follow_one(key: Variant,model: Node3D,dt: float) -> void:
 Humans.follow_soldier(model,dt,ground_covered(key,model,dt))
 if model.has_meta("mount"):Cavalry.update(model,dt)
 Arsenal.update_string(model)

## läbitud maa järgi sammud (kõnnil ja jooksul), et jalad ei libiseks
func ground_covered(key: Variant,model: Node3D,dt: float) -> float:
 var here:Vector2=previous_ground.get(key,Vector2(model.global_position.x,model.global_position.z))
 var metres:=-1.0
 if str(model.get_meta("soldier_anim","")) in ["walk","run"] and dt>0.0 and soldier_steps.has(key):
  metres=here.distance_to(soldier_steps[key])
  if metres>4.0:metres=-1.0
 soldier_steps[key]=here
 return metres

func ground_hit(screen: Vector2) -> Variant:
 var ray_origin: Vector3=host.camera.project_ray_origin(screen);var ray_direction: Vector3=host.camera.project_ray_normal(screen)
 var hit: Variant=Plane(Vector3.UP,0).intersects_ray(ray_origin,ray_direction)
 if hit==null:return null
 for i in 3:
  var next: Variant=Plane(Vector3.UP,ground(hit.x,hit.z)).intersects_ray(ray_origin,ray_direction)
  if next==null:break
  hit=next
 return hit

func order_front(from_screen: Vector2,to_screen: Vector2) -> void:
 if battle.get("result")!=null:return
 var start: Variant=ground_hit(from_screen)
 var finish: Variant=ground_hit(to_screen)
 if start==null or finish==null:return
 var direction:=Vector2(finish.x-start.x,finish.z-start.z)
 if direction.length()<0.5:return
 issue_move(Vector2(start.x,start.z),atan2(direction.x,direction.y))

func issue_move(at: Vector2,facing: Variant=null) -> void:
 var units:=command_units()
 if units.is_empty():return
 var center:=Vector2.ZERO
 for unit in units:center+=Vector2(unit.x,unit.z)
 center/=units.size()
 var direction:=at-center
 var heading:=float(facing) if facing!=null else atan2(direction.x,direction.y)
 var points:=Orders.destinations(units,at,heading)
 var count:=0;var wall_message:=""
 for unit in units:
  var dest: Dictionary=points[int(unit.source)]
  var wall: Variant=WallWalk.order(battle,unit,dest,host.battle_nav)
  if wall is Dictionary:
   if wall.has("error"):wall_message=str(wall.error);continue
   Orders.release_post(unit);count+=1;wall_message="Wall order given.";continue
  if Orders.move(unit,dest,facing,host.battle_nav):count+=1
 if units.size()==1 and not wall_message.is_empty():status.text=wall_message
 elif count==0:status.text="There is no way through to the chosen spot."
 elif count<units.size():status.text="The order reached %d of %d squads. The others have no way through." % [count,units.size()]
 else:status.text=("Hold the assigned front" if facing!=null else "Move order")+" · %d squads" % count
 standards.queue_redraw()

func handle_click(screen: Vector2,order: bool,additive:=false,same_kind:=false,whole_army:=false) -> void:
 if battle.get("result")!=null:return
 var hit: Variant=ground_hit(screen)
 if hit==null:return
 var clicked: Variant=standards.pick(screen)
 if clicked==null:
  var pixel_distance:=13.0
  for unit in battle.squads:
   if float(unit.hp)<=0 or unit.get("reserve",false) or unit.get("retreated",false):continue
   if not order and int(unit.team)!=0:continue
   var y:=ground(unit.x,unit.z)+.7
   for man in unit.get("men",[]):
    if float(man.hp)<=0 or man.get("escaped",false):continue
    var at:=Vector3(man.x,y,man.z)
    if host.camera.is_position_behind(at):continue
    var distance:float=host.camera.unproject_position(at).distance_to(screen)
    if distance<pixel_distance:pixel_distance=distance;clicked=unit
 var nearest:=8.0
 if clicked==null:
  for unit in battle.squads:
   if float(unit.hp)<=0 or unit.get("reserve",false) or unit.get("retreated",false):continue
   var distance:=Vector2(float(unit.x)-hit.x,float(unit.z)-hit.z).length()
   if distance<nearest:nearest=distance;clicked=unit
 if not order:
  if clicked!=null and Orders.available(clicked):select_point(clicked,additive,same_kind,whole_army)
  elif not additive:apply_mouse_selection([],false)
  return
 if clicked!=null and int(clicked.team)!=0:
  var units:=command_units()
  if units.is_empty():return
  for unit in units:Orders.attack(unit,clicked,float(battle.elapsed))
  status.text="Attack order · %d squads" % units.size()
 else:issue_move(Vector2(hit.x,hit.z))


## Sõdur langes: mängib surmaliigutuse (või kukub protseduurselt), jääb lamama ja vajub siis maasse.
## Lahingu tulemust see ei mõjuta: mudel on juba simulatsioonist väljas.
func fall(key: String) -> void:
 var model: Node3D=models[key]
 if not is_instance_valid(model):return
 # langenu relv kukub tavaliselt käest maha (lahinguväljale jäävad relvad)
 if model.has_meta("arsenal") and posmod(Humans.stable_hash(key+"fall"),3)!=0:Arsenal.drop(model,effects)
 var entry:={"model":model,"age":0.0,"y":model.position.y,"player":null,"topple":0.0,"side":1.0 if Humans.stable_hash(key)%2==0 else -1.0}
 var player: Variant=animations.get(key)
 if is_instance_valid(player) and player.has_animation("death"):
  var clip: Animation=player.get_animation("death");clip.loop_mode=Animation.LOOP_NONE
  player.speed_scale=1.0;player.play("death",0.1);entry.player=player
  model.set_meta("soldier_anim","death")
 else:
  entry.topple=0.001   # protseduurne kukkumine selili
  model.set_meta("soldier_anim","death")
 fallen[key+"@"+str(model.get_instance_id())]=entry
 if fallen.size()>FALLEN_MAX:
  var oldest: String="";var age:=-1.0
  for k in fallen:
   if float(fallen[k].age)>age:age=float(fallen[k].age);oldest=k
  if is_instance_valid(fallen[oldest].model):fallen[oldest].model.queue_free()
  fallen.erase(oldest)

func update_fallen(dt: float) -> void:
 if fallen.is_empty():return
 var camera: Camera3D=host.camera if host!=null and "camera" in host else get_viewport().get_camera_3d()
 var eye:=camera.global_position if camera!=null else Vector3.ZERO
 for k in fallen.keys():
  var entry: Dictionary=fallen[k]
  var model: Node3D=entry.model
  if not is_instance_valid(model):fallen.erase(k);continue
  entry.age=float(entry.age)+dt
  if entry.player!=null and is_instance_valid(entry.player):entry.player.speed_scale=0.0 if dt<=0.0 else 1.0
  if float(entry.topple)>0.0 and not model.has_meta("war_machine") and not model.has_meta("mount"):
   # kukub ~0,7 s jooksul selili, kerge kõrvalekaldega
   var t:=clampf(float(entry.age)/0.7,0,1);var fall_t:=t*t*(3.0-2.0*t)
   model.rotation.x=-1.45*fall_t;model.rotation.z=0.18*float(entry.side)*fall_t
   entry.topple=maxf(0.001,fall_t)
  if model.has_meta("war_machine"):Machines.wreck(model,float(entry.age),float(entry.side))
  elif model.has_meta("mount"):Cavalry.update(model,dt)
  if Humans.is_dressed_soldier(model) and not model.has_meta("war_machine") and camera!=null and model.global_position.distance_to(eye)<Humans.SOLDIER_DETAIL_DISTANCE+4.0:
   Humans.follow_soldier(model,dt)
  var sink:=clampf((float(entry.age)-FALLEN_LIE)/FALLEN_SINK,0,1)
  if sink>0.0:model.position.y=float(entry.y)-sink*1.1
  if sink>=1.0:model.queue_free();fallen.erase(k)
