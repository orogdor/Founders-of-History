extends Node3D
const Atlas=preload("res://scripts/fantasy_atlas.gd")
const Art=preload("res://scripts/fantasy_landmark_art.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Detail=preload("res://scripts/detail_terrain.gd")
const Layout=preload("res://scripts/landform_layout.gd")
const Nature=preload("res://scripts/world_nature_meshes.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const NAMES={"amber":"Amber forest","market":"River market of the wandering folk","bones":"A giant's petrified skeleton","marsh":"Will-o'-the-wisp marsh"}
const SCALE:=Vector2(4.5,3.9)
const OVERVIEW_SCALE:=.024
var host:Node
var rows:Array=[]
var tiles:Dictionary={}
var clock:=0.
var panel:PanelContainer
var title:Label
var note:Label
var buttons:HFlowContainer
var ui_stamp:=""
var visual_stamp:Array=[]

# Resolve stable landmark coordinates before either atlas or detail terrain
# gets refined, including conversion of the retired cave in older saves.
func prepare_layout(owner_node:Node) -> void:
	host=owner_node
	if not host.game.has("fantasySites"):host.game.fantasySites=Atlas.plan(host)
	rows=host.game.fantasySites
	for i in range(rows.size()-1,-1,-1):
		if not rows[i] is Dictionary:
			rows.remove_at(i)
			continue
		var site:Dictionary=rows[i]
		var kind:String=site.get("kind","")
		var has_spring:bool=site.get("spring") is Dictionary and site.get("level") is Dictionary
		if kind=="cave" and has_spring:
			var spring:=Atlas.site("waterfall",Atlas.tile(site),Vector2(site.x,site.z))
			for key in ["id","spring","level"]:spring[key]=site[key]
			spring.yaw=float(site.get("yaw",0.))
			rows[i]=spring
		elif kind in ["tower","cave"]:
			rows.remove_at(i)

func bind_world(owner_node:Node) -> void:
	prepare_layout(owner_node)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	tiles.clear();visual_stamp.clear();ui_stamp=""
	for site:Dictionary in rows:
		register(site,site,0)
		if site.has("alternate"):register(site,site.alternate,1)
	refresh()

func register(site:Dictionary,anchor:Dictionary,slot:int) -> void:
	var p:=Atlas.tile(anchor)
	if not tiles.has(p):tiles[p]=[]
	var record:={"site":site,"anchor":anchor,"slot":slot}
	tiles[p].append(record)
	add_model(self,record,false,[],PackedVector4Array())

func active(site:Dictionary,slot:int) -> bool:
	return slot==(floori(float(host.game.get("time",0))/180.)%2 if site.has("alternate") else 0)

func attach_detail(parent:Node3D,p:Vector2i,heights:Array,visual:PackedVector4Array) -> void:
	for record:Dictionary in tiles.get(p,[]):add_model(parent,record,true,heights,visual)

## Models of the places on this tile, made before the tile comes into sight.
func prepare(p:Vector2i)->void:
	for record:Dictionary in tiles.get(p,[]):Art.models(record.site.kind,true)

func add_model(parent:Node3D,record:Dictionary,detail:bool,heights:Array,visual:PackedVector4Array) -> void:
	var site:Dictionary=record.site
	var anchor:Dictionary=record.anchor
	var tile:=Atlas.tile(anchor)
	var at:=Vector2(anchor.x,anchor.z)
	var root:=Node3D.new()
	root.name="Fantasy_"+str(site.kind)
	root.set_meta("fantasy_id",site.id)
	root.set_meta("record",record)
	root.set_meta("overview",not detail)
	parent.add_child(root)
	root.add_to_group("fantasy_landmark_instances")
	var yaw:=float(anchor.get("yaw",0))
	var center:=Grid.center(tile.x,tile.y)
	for piece:Dictionary in Art.models(site.kind,detail):
		var mesh:=MeshInstance3D.new()
		mesh.mesh=piece.mesh
		var offset:=Vector2(piece.offset).rotated(-yaw)
		var coord:=at+offset/SCALE
		var boat:bool=piece.layer=="boat" and anchor.has("boat")
		if boat:coord=Vector2(anchor.boat.x,anchor.boat.z)
		var local:=(coord-center)*SCALE
		if detail:
			mesh.position=Vector3(local.x,Detail.visual_rendered_height(heights,visual,local.x,local.y),local.y)
			if site.has("level") and record.slot==0:
				mesh.position.y=host.world_vegetation.stream_level(Vector2(site.level.x,site.level.z),site.level.width)+.25
			elif boat:mesh.position.y=host.world_vegetation.stream_level(coord,anchor.boat.width)+.2
		else:
			var map:=((coord if boat else at)-Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))*.04+offset*OVERVIEW_SCALE
			var ground:=map/.04+Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z)
			mesh.position=Vector3(map.x,Terrain.mesh_elevation(host.world_mesh_samples,ground.x,ground.y)+.018,map.y)
			mesh.scale=Vector3.ONE*OVERVIEW_SCALE
		mesh.rotation.y=yaw
		root.add_child(mesh)
		if piece.layer in ["fire","wisps"]:
			mesh.set_meta("effect",piece.layer)
			if detail and (piece.layer=="fire" or int(piece.offset.length())%2==0):
				var lamp:=OmniLight3D.new()
				lamp.light_color=Color("94ffbf") if piece.layer=="wisps" else Color("ff9a42")
				lamp.omni_range=7.0 if piece.layer=="wisps" else 14.0
				lamp.light_energy=.75 if piece.layer=="wisps" else 1.4
				lamp.position.y=2.7 if piece.layer=="wisps" else 16.
				mesh.add_child(lamp)
	if record.slot==0 and site.has("spring"):
		var falls:=MeshInstance3D.new()
		falls.mesh=Nature.make("cascade",0,detail)
		var bank:=Vector2(site.spring.x,site.spring.z)
		var local:=(bank-center)*SCALE
		var size:=Layout.VALLEY_SPRING_SIZE
		if detail:
			var level:float=host.world_vegetation.stream_level(Vector2(site.level.x,site.level.z),site.level.width)
			falls.transform=Transform3D(Basis.from_scale(Vector3(4.5,3.8,3.9))*Basis(Vector3.UP,yaw).scaled_local(size),Vector3(local.x,level+.12,local.y))
			var ground_at:=func(point:Vector3)->float:
				var atlas:=center+Vector2(point.x,point.z)/SCALE
				return host.world_vegetation.detail_ground_at(atlas,center,heights,visual,false)
			var feeder:=MeshInstance3D.new()
			feeder.name="ValleySpringHeadwater"
			feeder.mesh=Nature.spring_stream(falls.transform,ground_at,Landscape.river_material())
			root.add_child(feeder)
		else:
			var map:=(bank-Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))*.04
			falls.transform=Transform3D(Basis(Vector3.UP,yaw).scaled_local(size*.04),Vector3(map.x,Terrain.mesh_elevation(host.world_mesh_samples,site.level.x,site.level.z)+.095,map.y))
		root.add_child(falls)
	refresh_model(root)

func refresh_model(node:Node3D) -> void:
	var record:Dictionary=node.get_meta("record")
	var site:Dictionary=record.site
	var p:=Atlas.tile(record.anchor)
	node.visible=active(site,record.slot)
	if node.get_meta("overview"):
		node.visible=node.visible and not host.detail_mode and host.battle_view==null and (host.reveal_all or host.game.explored[0].has("%d:%d"%[p.x,p.y]))
	if not node.visible:return
	var hour:float=host.daylight_hour()
	for child in node.get_children():
		if child.has_meta("effect"):
			child.visible=site.get("lit",false) if child.get_meta("effect")=="fire" else hour<6.0 or hour>=18.0

func refresh() -> void:
	for instance in get_tree().get_nodes_in_group("fantasy_landmark_instances"):
		if is_instance_valid(instance) and not instance.is_queued_for_deletion():refresh_model(instance)

func _process(delta:float) -> void:
	if not is_instance_valid(host) or host.game.is_empty():return
	clock+=delta
	if clock<.4:return
	clock=0.
	var hour:float=host.daylight_hour()
	var stamp:=[floori(float(host.game.get("time",0))/180.),hour<6.0 or hour>=18.0,host.game.get("visionRevision",0),host.detail_mode,host.battle_view!=null,host.reveal_all]
	if stamp!=visual_stamp:
		visual_stamp=stamp;refresh()
	refresh_ui()

func where(site:Dictionary) -> Dictionary:
	return site.alternate if site.has("alternate") and not active(site,0) else site

func visit_party(site:Dictionary) -> Dictionary:
	var p:=Atlas.tile(where(site))
	var groups:Array=["settlers","armies"]
	if host.selected_entity=="army":
		groups.reverse()
		var army:Variant=host.selected_army()
		if army is Dictionary and can_visit(army,p,true):return army
	elif not host.settler.is_empty() and host.game.settlers.has(host.settler) and can_visit(host.settler,p,false):
		return host.settler
	for group:String in groups:
		for actor:Dictionary in host.game.get(group,[]):
			if can_visit(actor,p,group=="armies"):return actor
	return {}

func can_visit(actor:Dictionary,p:Vector2i,army:bool) -> bool:
	if int(actor.team)!=0 or Atlas.tile(actor).distance_squared_to(p)>1:return false
	if actor.get("embarked")!=null or actor.get("hiddenInBandV274",false) or not actor.get("path",[]).is_empty():return false
	return not army or (host.army_has_units(actor) and not host.army_in_battle(actor))

func storage(actor:Dictionary) -> Dictionary:
	if actor.has("cargo") and actor.cargo is Dictionary:return actor.cargo
	var best:=INF
	var closest:Dictionary={}
	for city:Dictionary in host.game.cities:
		if int(city.team)!=0:continue
		var d:=Atlas.tile(city).distance_squared_to(Atlas.tile(actor))
		if d<best:best=d;closest=city
	if not closest.is_empty():return closest.economy.realms[0].resources
	if not actor.has("cargo"):actor.cargo={}
	return actor.cargo

func tile_site(p:Vector2i) -> Dictionary:
	for record:Dictionary in tiles.get(p,[]):
		if record.site.kind!="waterfall" and active(record.site,record.slot):return record.site
	return {}

func glades(p:Vector2i,overview:=false) -> Array:
	var result:Array=[]
	for record:Dictionary in tiles.get(p,[]):
		var anchor:Dictionary=record.anchor
		var radius:float={"market":4.3,"bones":5.2,"amber":4.5,"marsh":4.8}.get(record.site.kind,1.5)
		if overview:
			# Reserve the projected footprint plus the overhang of neighboring tree crowns.
			radius={"market":14.,"bones":15.5,"amber":14.,"marsh":14.,"waterfall":8.5}[record.site.kind]
		result.append(Vector3(anchor.x,radius,anchor.z))
	return result

func current() -> Dictionary:
	if not host.detail_mode or host.battle_view!=null:return {}
	return tile_site(host.selected if host.detail_inspection else host.player)

func install_ui(parent:Node) -> void:
	panel=PanelContainer.new()
	panel.visible=false;parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_top=57
	var box:=VBoxContainer.new();panel.add_child(box)
	title=Label.new();title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;box.add_child(title)
	note=Label.new();note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;box.add_child(note)
	buttons=HFlowContainer.new();buttons.alignment=FlowContainer.ALIGNMENT_CENTER;box.add_child(buttons)
	# Only its buttons take clicks. The map stays usable around the text.
	for part:Control in [panel,box,title,note,buttons]:part.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Wrapped text knows its height only once it has been given a width.
	panel.minimum_size_changed.connect(fit_panel)

func fit_panel() -> void:
	panel.offset_bottom=panel.offset_top+panel.get_combined_minimum_size().y

func actions(site:Dictionary) -> Dictionary:
	match site.kind:
		"amber":return {"gather":"Gather amber"}
		"market":return {"sell":"Sell 1 amber · 8 gold","ford":"Buy the ford's location · 2 gold"}
		"marsh":return {"travel":"Use the marsh path" if site.get("guided",false) else "Hire a guide · 2 gold"}
	return {}

func hint(site:Dictionary) -> String:
	match site.kind:
		"amber":return "Next gathering in %d s"%ceili(site.harvest+180.-float(host.game.time)) if site.has("harvest") and float(host.game.time)<site.harvest+180. else "Resin can be traded at the river market."
		"bones":return "A shot that hits in the cover of the ribs does 35% less damage."
		"market":return "The camp moves every three game minutes."
		"marsh":return "Will-o'-the-wisps light up at dusk."
	return ""

func refresh_ui() -> void:
	if panel==null:return
	var site:=current()
	panel.visible=not site.is_empty() and not host.menu_open and not host.paused and host.game_hud.get_parent().visible
	if not panel.visible:ui_stamp="";return
	var actor:=visit_party(site)
	var available:=actions(site)
	var msg:=hint(site)
	if actor.is_empty() and not available.is_empty():msg+=" Bring a settler or an army next to it."
	if not actor.is_empty() and not available.is_empty():
		msg+=" · %s %d"%["Army" if host.game.armies.has(actor) else "Settler",int(actor.get("id",0))]
	var width:=minf(548.,host.get_viewport().get_visible_rect().size.x-18.)
	var stamp:=str(site.id)+msg+str(available)+str(width)
	if stamp==ui_stamp:return
	ui_stamp=stamp;title.text=NAMES[site.kind];note.text=msg
	for button in buttons.get_children():buttons.remove_child(button);button.queue_free()
	for id:String in available:
		var b:=Button.new();b.text=available[id];b.disabled=actor.is_empty()
		b.pressed.connect(perform.bind(site,id));buttons.add_child(b)
	panel.offset_left=-width*.5;panel.offset_right=width*.5
	fit_panel()

func perform(site:Dictionary,id:String) -> void:
	if site!=current() or host.menu_open or host.paused:return
	var message:=act(site,id)
	host.update_status(message);refresh();ui_stamp="";refresh_ui()

func act(site:Dictionary,id:String) -> String:
	var actor:=visit_party(site)
	if actor.is_empty():return "Your settler or army must arrive here."
	if not actions(site).has(id):return "This action is not available."
	var stock:=storage(actor)
	match id:
		"gather":
			if site.has("harvest") and float(host.game.time)<float(site.harvest)+180.:return "The resin has not recovered yet."
			stock.amber=int(stock.get("amber",0))+2;site.harvest=float(host.game.time)
			return "You gathered 2 amber."
		"sell":
			if float(stock.get("amber",0))<1:return "You need amber to sell."
			stock.amber-=1;stock.gold=float(stock.get("gold",0))+8
			return "You sold amber for 8 gold."
		"ford":
			if float(stock.get("gold",0))<2:return "The guide needs 2 gold."
			var ford:Dictionary={}
			var nearest:=INF
			for cell:Dictionary in host.world_river_graph.sources:
				if not cell.get("ford",false) or host.game.explored[0].has("%d:%d"%[cell.c,cell.r]):continue
				var d:=Atlas.tile(cell).distance_squared_to(Atlas.tile(where(site)))
				if d<nearest:nearest=d;ford=cell
			if ford.is_empty():return "The merchant has no new ford to show you."
			stock.gold-=2;Campaign.reveal(host.game,0,ford.c,ford.r,1);host.refresh_fog()
			return "The ford is on the map, at tile %d:%d."%[int(ford.c)+1,int(ford.r)+1]
		"travel":
			if site.kind=="marsh" and not site.get("guided",false):
				if float(stock.get("gold",0))<2:return "The guide needs 2 gold to find the marsh path."
				stock.gold-=2;site.guided=true
			var target:Dictionary=site.entry if Atlas.tile(actor)==Atlas.tile(site.exit) else site.exit
			var step:=target.duplicate()
			step["fantasyPassage"]=true
			actor.path=[step];actor.travelClock=0.;actor.travelDuration=0.;actor.localTarget=null;actor.landed=false
			if host.game.armies.has(actor):
				actor.stance="move";actor.autoExplore=false
			Campaign.reveal(host.game,0,int(target.c),int(target.r),1);host.refresh_fog()
			if host.detail_mode:host.toggle_detail()
			return "The journey has begun. The destination is tile %d:%d."%[int(target.c)+1,int(target.r)+1]
	return ""

func set_battle_cover(battle:Dictionary) -> void:
	battle.erase("ribShelter")
	for site:Dictionary in rows:
		if site.kind!="bones":continue
		var offset:=Atlas.tile(site)-Atlas.tile(battle.cell)
		if absi(offset.x)>2 or absi(offset.y)>2:continue
		var local:=(Vector2(site.x,site.z)-Grid.center(site.c,site.r))*SCALE
		battle.ribShelter={"x":local.x+offset.x*225.0,"z":local.y+offset.y*195.0}
		break
