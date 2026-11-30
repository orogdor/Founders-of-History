extends Node3D
const Atlas=preload("res://scripts/fantasy_atlas.gd")
const Art=preload("res://scripts/fantasy_landmark_art.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Detail=preload("res://scripts/detail_terrain.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const NAMES={"cave":"Uduoru kosekäik","tower":"Uduoru märgutorn","amber":"Merevaigumets","market":"Rändrahva jõeturg","bones":"Hiiglase kivistunud luustik","marsh":"Virvatulede soo"}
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
var watch_clock:=0.
var warned:Dictionary={}

func bind_world(owner_node:Node) -> void:
	host=owner_node
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not host.game.has("fantasySites"):host.game.fantasySites=Atlas.plan(host)
	rows=host.game.fantasySites
	tiles.clear();warned.clear();visual_stamp.clear();ui_stamp=""
	for site:Dictionary in rows:
		register(site,site,0)
		if site.has("alternate"):register(site,site.alternate,1)
		if site.kind=="cave":
			var upper:=Atlas.tile(site.exit)
			var direction:=Vector2(Atlas.tile(site)-upper).normalized()
			var mouth:=Grid.center(upper.x,upper.y)+direction*15.
			var anchor:=Atlas.site("cave",upper,mouth)
			anchor.yaw=atan2(direction.x,direction.y)
			register(site,anchor,2)
	refresh()

func register(site:Dictionary,anchor:Dictionary,slot:int) -> void:
	var p:=Atlas.tile(anchor)
	if not tiles.has(p):tiles[p]=[]
	var record:={"site":site,"anchor":anchor,"slot":slot}
	tiles[p].append(record)
	add_model(self,record,false,[],PackedVector4Array())

func active(site:Dictionary,slot:int) -> bool:
	if slot==2:return true
	return slot==(floori(float(host.game.get("time",0))/180.)%2 if site.has("alternate") else 0)

func attach_detail(parent:Node3D,p:Vector2i,heights:Array,visual:PackedVector4Array) -> void:
	for record:Dictionary in tiles.get(p,[]):add_model(parent,record,true,heights,visual)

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
		falls.mesh=preload("res://scripts/world_nature_meshes.gd").make("cascade",0,detail)
		var bank:=Vector2(site.spring.x,site.spring.z)
		var local:=(bank-center)*SCALE
		if detail:
			var level:float=host.world_vegetation.stream_level(Vector2(site.level.x,site.level.z),site.level.width)
			falls.transform=Transform3D(Basis.from_scale(Vector3(4.5,3.8,3.9))*Basis(Vector3.UP,yaw).scaled_local(Vector3(7.5,10.5,6.2)),Vector3(local.x,level+.12,local.y))
		else:
			var map:=(bank-Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))*.04
			falls.transform=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(7.5,10.5,6.2)*.04),Vector3(map.x,Terrain.mesh_elevation(host.world_mesh_samples,site.level.x,site.level.z)+.095,map.y))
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
	watch_clock+=clock
	clock=0.
	var hour:float=host.daylight_hour()
	var stamp:=[floori(float(host.game.get("time",0))/180.),hour<6.0 or hour>=18.0,host.game.get("visionRevision",0),host.detail_mode,host.battle_view!=null,host.reveal_all]
	if stamp!=visual_stamp:
		visual_stamp=stamp;refresh()
	refresh_ui()
	if watch_clock>=2.0 and not host.menu_open and not host.paused and not host.simulation_paused:
		watch_clock=0.
		watch_valley()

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
		if active(record.site,record.slot):return record.site
	return {}

func glades(p:Vector2i,overview:=false) -> Array:
	var result:Array=[]
	for record:Dictionary in tiles.get(p,[]):
		var anchor:Dictionary=record.anchor
		var radius:float={"tower":2.4,"market":4.3,"bones":5.2,"amber":4.5,"marsh":4.8}.get(record.site.kind,1.5)
		if overview:
			# Reserve the projected footprint plus the overhang of neighboring tree crowns.
			radius={"tower":8.,"market":14.,"bones":15.5,"amber":14.,"marsh":14.,"cave":8.5}[record.site.kind]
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

func actions(site:Dictionary) -> Dictionary:
	match site.kind:
		"cave":return {"travel":"Läbi salakäik","guard":"Valva sissepääsu"}
		"tower":return {} if site.get("lit",false) else {"light":"Taasta ja süüta"}
		"amber":return {"gather":"Kogu merevaiku"}
		"market":return {"sell":"Müü 1 merevaik · 8 kulda","ford":"Osta koolme asukoht · 2 kulda"}
		"marsh":return {"travel":"Kasuta soorada" if site.get("guided",false) else "Palka teejuht · 2 kulda"}
	return {}

func hint(site:Dictionary) -> String:
	match site.kind:
		"tower":return "Märgutuli põleb." if site.get("lit",false) else "Pronksiajast · 12 puitu ja 8 kivi"
		"amber":return "Järgmine korje %d s pärast"%ceili(site.harvest+180.-float(host.game.time)) if site.has("harvest") and float(host.game.time)<site.harvest+180. else "Vaiku saab jõeturul vahetada."
		"bones":return "Ribide varjus tabanud lask teeb 35% vähem kahju."
		"market":return "Laager liigub iga kolme mänguminuti järel."
		"marsh":return "Virvatuled süttivad hämaras."
		"cave":return "Käik ühendab oru ja nõlva. Valvama saab jääda vägi."
	return ""

func refresh_ui() -> void:
	if panel==null:return
	var site:=current()
	panel.visible=not site.is_empty() and not host.menu_open and not host.paused and host.game_hud.get_parent().visible
	if not panel.visible:ui_stamp="";return
	var actor:=visit_party(site)
	var available:=actions(site)
	var msg:=hint(site)
	if actor.is_empty() and not available.is_empty():msg+=" Too asunik või vägi siia kõrvale."
	if not actor.is_empty() and not available.is_empty():
		msg+=" · %s %d"%["Vägi" if host.game.armies.has(actor) else "Asunik",int(actor.get("id",0))]
	var width:=minf(548.,host.get_viewport().get_visible_rect().size.x-18.)
	var stamp:=str(site.id)+msg+str(available)+str(width)
	if stamp==ui_stamp:return
	ui_stamp=stamp;title.text=NAMES[site.kind];note.text=msg
	for button in buttons.get_children():buttons.remove_child(button);button.queue_free()
	for id:String in available:
		var b:=Button.new();b.text=available[id];b.disabled=actor.is_empty()
		b.pressed.connect(perform.bind(site,id));buttons.add_child(b)
	panel.offset_left=-width*.5;panel.offset_right=width*.5
	panel.offset_bottom=panel.offset_top+panel.get_combined_minimum_size().y

func perform(site:Dictionary,id:String) -> void:
	if site!=current() or host.menu_open or host.paused:return
	var message:=act(site,id)
	host.update_status(message);refresh();ui_stamp="";refresh_ui()

func act(site:Dictionary,id:String) -> String:
	var actor:=visit_party(site)
	if actor.is_empty():return "Siia peab saabuma sinu asunik või vägi."
	if not actions(site).has(id):return "See tegevus pole saadaval."
	var stock:=storage(actor)
	match id:
		"gather":
			if site.has("harvest") and float(host.game.time)<float(site.harvest)+180.:return "Vaik pole veel taastunud."
			stock.amber=int(stock.get("amber",0))+2;site.harvest=float(host.game.time)
			return "Korjasid 2 merevaiku."
		"sell":
			if float(stock.get("amber",0))<1:return "Müügiks on vaja merevaiku."
			stock.amber-=1;stock.gold=float(stock.get("gold",0))+8
			return "Müüsid merevaigu 8 kulla eest."
		"ford":
			if float(stock.get("gold",0))<2:return "Teejuhile on vaja 2 kulda."
			var ford:Dictionary={}
			var nearest:=INF
			for cell:Dictionary in host.world_river_graph.sources:
				if not cell.get("ford",false) or host.game.explored[0].has("%d:%d"%[cell.c,cell.r]):continue
				var d:=Atlas.tile(cell).distance_squared_to(Atlas.tile(where(site)))
				if d<nearest:nearest=d;ford=cell
			if ford.is_empty():return "Kaupmehel pole sulle uut koolmekohta näidata."
			stock.gold-=2;Campaign.reveal(host.game,0,ford.c,ford.r,1);host.refresh_fog()
			return "Koolmekoht on kaardil, ruudul %d:%d."%[int(ford.c)+1,int(ford.r)+1]
		"light":
			if int(host.game.ages[0])<1:return "Torni saab taastada pronksiajast."
			if float(stock.get("wood",0))<12 or float(stock.get("stone",0))<8:return "Taastamiseks on vaja 12 puitu ja 8 kivi."
			stock.wood-=12;stock.stone-=8;site.lit=true
			Campaign.reveal(host.game,0,int(site.c),int(site.r),3);host.refresh_fog()
			return "Märgutuli põleb. Kaks taastatud torni hoiatavad läheneva vaenlase eest."
		"guard":
			if not host.game.armies.has(actor):return "Valvamiseks too kohale vägi ja vali see."
			actor.stance="hold";actor.autoExplore=false;site.guard=int(actor.id)
			return "Vägi valvab kosekäiku, kuni ta siit lahkub."
		"travel":
			if site.kind=="marsh" and not site.get("guided",false):
				if float(stock.get("gold",0))<2:return "Sootee leidmiseks vajab teejuht 2 kulda."
				stock.gold-=2;site.guided=true
			var target:Dictionary=site.entry if Atlas.tile(actor)==Atlas.tile(site.exit) else site.exit
			var step:=target.duplicate()
			step["fantasyPassage"]=true
			actor.path=[step];actor.travelClock=0.;actor.travelDuration=0.;actor.localTarget=null;actor.landed=false
			if host.game.armies.has(actor):
				actor.stance="move";actor.autoExplore=false
			Campaign.reveal(host.game,0,int(target.c),int(target.r),1);host.refresh_fog()
			if host.detail_mode:host.toggle_detail()
			return "Teekond algas. Siht on ruut %d:%d."%[int(target.c)+1,int(target.r)+1]
	return ""

func watch_valley() -> void:
	var lit:Array=[]
	var guard:Dictionary={}
	for site:Dictionary in rows:
		if site.get("lit",false):lit.append(site)
		if site.has("guard"):
			for army:Dictionary in host.game.armies:
				if int(army.team)==0 and int(army.id)==int(site.guard) and army.get("embarked")==null and Atlas.tile(army).distance_squared_to(Atlas.tile(site))<=1 and host.army_has_units(army):guard=site;break
	var threats:Dictionary={}
	if lit.size()>=2 or not guard.is_empty():
		for army:Dictionary in host.game.armies:
			if int(army.team)==0 or not Diplomacy.at_war(host.game,0,int(army.team)) or army.get("embarked")!=null:continue
			var p:=Atlas.tile(army)
			var nearby:=not guard.is_empty() and Atlas.tile(guard).distance_squared_to(p)<=2
			for tower:Dictionary in lit:
				if lit.size()>=2 and Atlas.tile(tower).distance_squared_to(p)<=25:nearby=true
			if not nearby or not host.army_has_units(army):continue
			var key:="%s:%s"%[army.team,army.id];threats[key]=true
			if not warned.has(key):
				Campaign.reveal(host.game,0,p.x,p.y,1);host.refresh_fog()
				host.update_status("Uduoru valve nägi vaenlase väge ruudul %d:%d."%[p.x+1,p.y+1])
	warned=threats

func set_battle_cover(battle:Dictionary) -> void:
	battle.erase("ribShelter")
	for site:Dictionary in rows:
		if site.kind!="bones":continue
		var offset:=Atlas.tile(site)-Atlas.tile(battle.cell)
		if absi(offset.x)>2 or absi(offset.y)>2:continue
		var local:=(Vector2(site.x,site.z)-Grid.center(site.c,site.r))*SCALE
		battle.ribShelter={"x":local.x+offset.x*225.0,"z":local.y+offset.y*195.0}
		break
