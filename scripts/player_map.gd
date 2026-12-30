extends RefCounted
## A named map marker, never an army entry. The player's character grants
## sight only on their own tile; charting an adjacent tile does not expose
## the people inside it. The game already handles fog for recently seen land.
const Campaign=preload("res://scripts/campaign_state.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Arms=preload("res://scripts/player_arms.gd")
const Travel=preload("res://scripts/player_travel.gd")
const Motion=preload("res://scripts/human_motion.gd")

static func reveal(host:Node,at:Vector2i)->void:
	var old:=int(host.game.get("visionRevision",0))
	Campaign.reveal(host.game,0,at.x,at.y,1)
	if int(host.game.get("visionRevision",0))!=old:host.refresh_fog()

static func show(host:Node,visible:Dictionary)->void:
	var record:Variant=host.game.get("playerHero")
	if not record is Dictionary or record.get("calling","")=="" or float(record.get("hp",0.))<=0.:return
	var loc:Variant=record.get("location")
	if not loc is Dictionary or not loc.has("c") or not loc.has("r"):return
	var tile:=Journey.tile_of(loc)
	if tile.x<0 or tile.y<0 or tile.x>=Journey.Grid.COLS or tile.y>=Journey.Grid.ROWS:return
	if not host.game.explored[0].has("%d:%d"%[tile.x,tile.y]):return
	var stamp:=str([host.game.seed,record.get("name",""),record.get("age",0),record.get("gear",{})])
	visible.player=true
	var icon:Node3D=host.hero_markers.get("player")
	if is_instance_valid(icon) and icon.get_meta("look","")!=stamp:
		icon.queue_free()
		icon=null
	if not is_instance_valid(icon):
		# Save data may have only been migrated on the first hero visit.
		# Build the display from a copy, never grant items on a map refresh.
		var sample:Dictionary=record.duplicate(true)
		var age:=clampi(int(sample.get("age",0)),0,6)
		Journey.Kit.ensure(sample,age)
		icon=Node3D.new()
		icon.name="PlayerHero"
		var actor:=Arms.third_person(sample,Journey.Kit.stats(sample),age)
		actor.scale=Vector3.ONE*.45
		icon.add_child(actor)
		icon.set_meta("look",stamp)
		var title:=Label3D.new()
		title.name="Name"
		title.position.y=.92
		title.no_depth_test=true
		title.fixed_size=true
		title.pixel_size=.00068
		title.font_size=29
		title.modulate=Color("fbe5a0")
		title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		icon.add_child(title)
		host.raid_root.add_child(icon)
		host.hero_markers.player=icon
		icon.set_meta("motion",Motion.new())
		icon.get_meta("motion").apply(actor,.75,false)
	var title:Label3D=icon.get_node("Name")
	title.text="%s  ·  %d"%[record.get("name",""),int(record.get("level",1))]
	if record.has("passage"):title.text+="\n"+Travel.status(record)
	# Keep the name above the ferry but avoid drawing a second figure on water.
	icon.get_child(0).visible=record.get("passage",{}).get("phase","") not in ["sail","rescue"]
	var place:Vector3=host.cell_position(tile)+Vector3(1.,0.,1.)
	# Keep the marker outside the town emblem in its home square.
	if not Journey.at_tile(host.game,tile).is_empty():place+=town_offset(host.game,tile)
	else:place+=Vector3(clampf(float(loc.get("x",0.))/112.5,-1.,1.),0.,clampf(float(loc.get("z",0.))/97.5,-1.,1.))*.83
	var route:=Travel.steps(record)
	var yaw:=float(loc.get("yaw",0.))+PI
	if not route.is_empty():
		var next:=Journey.tile_of(route[0])
		var duration:=Travel.Passage.Movement.duration(tile,next,Travel.Passage.SPEED)
		var heading:Vector3=host.cell_position(next)-host.cell_position(tile)
		yaw=atan2(heading.x,heading.z)
		place=place.lerp(host.cell_position(next)+Vector3(1.,0.,1.)+town_offset(host.game,next),clampf(float(record.passage.progress)/maxf(.01,duration),0.,1.))
		icon.get_meta("motion").apply(icon.get_child(0),host.elapsed,true)
		icon.set_meta("walking",true)
	elif icon.get_meta("walking",false):
		icon.set_meta("walking",false)
		icon.get_meta("motion").apply(icon.get_child(0),.75,false)
	if record.get("passage",{}).get("phase")=="sail":
		var vessel:Node3D=host.ship_markers.get(str(int(record.passage.ship)))
		if is_instance_valid(vessel):place=vessel.position
	place.y=host.world_marker_height(place)
	icon.position=place
	icon.rotation.y=yaw

	host.campaign_pick.mark(icon,host.selected_entity=="player_hero")

static func town_offset(state:Dictionary,tile:Vector2i)->Vector3:
	return Vector3.ZERO if Journey.at_tile(state,tile).is_empty() else Vector3(-.69,0.,.66)

static func ready(p:Dictionary)->bool:
	return p.get("calling","")!="" and float(p.get("hp",0))>0. and p.get("location",{}).has("c") and p.location.has("r")

static func stop(host:Node)->void:
	host.detail_unit_order=false
	var p:Dictionary=host.game.get("playerHero",{})
	p.erase("localWalk")
	if p.has("passage"):Travel.show_ticket(host)

static func select(host:Node)->void:
	host.campaign_pick.clear()
	host.selected_entity="player_hero"
	host.army_command_mode=false
	host.ship_command_mode=false
	host.settler_command_mode=false
	host.detail_unit_order=false
	host.selected_building_index=-1
	host.update_selected_building()
	host.update_army_markers()
	if not host.detail_mode and is_instance_valid(host.hero_markers.get("player")):
		host.campaign_pick.mark(host.hero_markers.player,true)
	host.update_status(Journey.t("Hero selected · Right-click to move or choose a town."),false)

static func pick(host:Node,screen:Vector2)->bool:
	var p:Dictionary=host.game.get("playerHero",{})
	if not ready(p):return false
	var icon:Node3D
	if host.detail_mode:
		icon=host.detail_root.get_node_or_null("LocalHero")
	else:icon=host.hero_markers.get("player")
	if not is_instance_valid(icon) or not icon.is_visible_in_tree():return false
	if host.camera.is_position_behind(icon.global_position):return false
	var a:Vector2=host.camera.unproject_position(icon.global_position)
	var b:Vector2=host.camera.unproject_position(icon.global_position+Vector3.UP*(2.1 if host.detail_mode else .94))
	# A fixed-size label remains selectable when the figure is distant.
	var name_radius:=clampf(4.5*str(p.get("name","")).length(),16.,64.)
	if Geometry2D.get_closest_point_to_segment(screen,a,b).distance_to(screen)>14. and not Rect2(b-Vector2(name_radius,10.),Vector2(name_radius*2.,20.)).has_point(screen):return false
	select(host)
	if p.has("passage"):Travel.show_ticket(host)
	return true

static func towns(host:Node,button:Button)->void:
	var p:Dictionary=host.game.get("playerHero",{})
	if not ready(p):return
	select(host)
	if p.has("passage"):
		Travel.show_ticket(host)
		return
	var menu:=PopupMenu.new()
	menu.theme=preload("res://scripts/ui_theme.gd").shared()
	var targets:Array=[]
	for city:Dictionary in host.game.cities:
		if int(city.team)!=0:continue
		var tile:=Journey.tile_of(city)
		menu.add_item(str(city.name))
		menu.set_item_disabled(targets.size(),tile==Journey.tile_of(p.location) or city.get("besieged",false))
		targets.append({"id":city.id,"tile":tile})
	if targets.is_empty():
		menu.free()
		return
	button.add_child(menu)
	menu.index_pressed.connect(func(i:int):
		if not is_same(host.game.get("playerHero"),p):return
		for city:Dictionary in host.game.cities:
			if int(city.team)==0 and city.id==targets[i].id and Journey.tile_of(city)==targets[i].tile:
				order(host,targets[i].tile)
				return)
	menu.popup_hide.connect(menu.queue_free)
	var corner:=button.get_screen_position()
	var height:=mini(300,targets.size()*30+36)
	menu.max_size=Vector2i(0,300)
	# Keep the left-hand performance readout clear when the list opens.
	var x_offset:=button.size.x+8. if button.get_global_rect().end.x<button.get_viewport_rect().size.x*.5 else 0.
	menu.position=Vector2i(corner+Vector2(x_offset,-height if corner.y>height else button.size.y))
	menu.popup()

static func order(host:Node,tile:Vector2i)->void:
	var p:Dictionary=host.game.get("playerHero",{})
	if not ready(p):return
	if p.has("passage"):
		Travel.show_ticket(host)
		return
	var fail:=Journey.t("No accessible route to this destination.")
	if tile.x<0 or tile.y<0 or tile.x>=Journey.Grid.COLS or tile.y>=Journey.Grid.ROWS:
		host.update_status(fail,false)
		return
	var owned:bool=host.game.cities.any(func(city):return int(city.team)==0 and Journey.tile_of(city)==tile)
	if tile==Journey.tile_of(p.location) or (not owned and not host.game.explored[0].has("%d:%d"%[tile.x,tile.y])):
		host.update_status(fail,false)
		return
	var dst:={"c":tile.x,"r":tile.y}
	var options:=Travel.routes(host,p,dst)
	if options.is_empty():
		host.update_status(fail,false)
		return
	var quote:Dictionary=options.front()
	var title:=str(Journey.at_tile(host.game,tile).get("name","%d, %d"%[tile.x,tile.y]))
	if quote.kind=="foot":
		book(host,p,quote,title)
		return
	var dialog:=ConfirmationDialog.new()
	dialog.title=Journey.t("Journey")+" · "+title
	dialog.dialog_text=Journey.t("Fare  ·  %d gold")%quote.fare+"\n"+Journey.t("About %d min %02d s")%[floori(quote.eta/60.),int(quote.eta)%60]
	dialog.confirmed.connect(func():
		if not is_same(host.game.get("playerHero"),p) or not ready(p):return
		for option:Dictionary in Travel.routes(host,p,dst):
			if ["kind","ship","fromId","toId","origin","destination","fare"].all(func(k):return quote.get(k)==option.get(k)):
				book(host,p,option,title)
				return
		host.update_status(fail,false))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:dialog.queue_free())
	host.game_hud.add_child(dialog)
	dialog.popup_centered(Vector2i(415,165))

static func book(host:Node,p:Dictionary,quote:Dictionary,title:String)->void:
	if not Travel.Passage.book(host.game,p,quote):
		host.update_status(Journey.t("This route is no longer available. Check the fare and ports."),false)
		return
	p.erase("localWalk")
	host.fpv_walker.placed=false
	host.fpv_walker.model.hide()
	p.passage.title=title
	var line:=Travel.status(p)
	Journey.note(p,float(host.game.time),line)
	host.update_status(line,false)
	if host.detail_mode:host.toggle_detail()

static func local_order(host:Node,point:Vector2)->void:
	var p:Dictionary=host.game.get("playerHero",{})
	if not ready(p) or p.has("passage"):return
	var tile:Vector2i=host.selected if host.detail_inspection else host.player
	var delta:=Vector2i(((point+Vector2(112.5,97.5))/Vector2(225.,195.)).floor())
	if delta!=Vector2i.ZERO or tile!=Journey.tile_of(p.location):
		order(host,tile+delta)
		return
	var nav:Variant=host.detail_unit_nav(tile,-1)
	if nav==null:return
	var goal:Variant=nav.nearest({"x":point.x,"z":point.y},6)
	if goal==null or not p.location.has("x") or nav.route(p.location,goal)==null:
		host.update_status(Journey.t("No accessible route to this destination."),false)
		return
	host.fpv_walker.placed=false
	host.fpv_walker.model.hide()
	p.localWalk=goal
	nav.cached_goal=""
	host.detail_root.Feedback.order(host.detail_root,Vector2(goal.x,goal.z))

static func advance_local(host:Node,p:Dictionary,dt:float)->void:
	if not ready(p) or p.has("passage") or host.fpv_walker.active:
		p.erase("localWalk")
		return
	var nav:Variant=host.detail_unit_nav(Journey.tile_of(p.location),-1)
	if nav==null:return
	var loc:Dictionary=p.location
	var failures:=int(loc.get("pathFailure",0))
	var arrived:bool=nav.move(loc,p.localWalk,dt,3.8)
	loc.yaw=float(loc.get("heading",0.))-PI
	if arrived or int(loc.get("pathFailure",0))!=failures:p.erase("localWalk")

static func detail(host:Node)->void:
	if not host.detail_mode or not is_instance_valid(host.detail_root):return
	var view:Node=host.detail_root
	var icon:Node3D=view.get_node_or_null("LocalHero")
	var p:Dictionary=host.game.get("playerHero",{})
	var tile:Vector2i=host.selected if host.detail_inspection else host.player
	if not ready(p) or Journey.tile_of(p.location)!=tile or p.has("passage") or host.fpv_walker.active or host.battle_view!=null:
		if is_instance_valid(icon):icon.hide()
		return
	var loc:Dictionary=p.location
	if not loc.has("x"):
		var nav:Variant=host.detail_unit_nav(tile,-1)
		if nav==null:return
		var door:=Journey.door(Journey.hall_of(Journey.at_tile(host.game,tile)))
		var foot:Variant=nav.nearest({"x":door.x,"z":door.y},30)
		if foot==null:return
		loc.x=foot.x
		loc.z=foot.z
	var stamp:=hash([p.get("gear",{}),p.get("age",0),p.get("name","")])
	if icon!=null and icon.get_meta("look")!=stamp:
		view.remove_child(icon)
		icon.queue_free()
		icon=null
	if icon==null:
		icon=Node3D.new()
		icon.name="LocalHero"
		var age:=clampi(int(p.get("age",0)),0,6)
		var sample:Dictionary=p.duplicate(true)
		Journey.Kit.ensure(sample,age)
		icon.add_child(Arms.third_person(sample,Journey.Kit.stats(sample),age))
		icon.set_meta("motion",Motion.new())
		icon.set_meta("look",stamp)
		var label:=Label3D.new()
		label.text=p.get("name","")
		label.position.y=2.25
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate=Color("fbe5a0")
		label.fixed_size=true
		label.pixel_size=.00085
		label.font_size=24
		label.no_depth_test=true
		icon.add_child(label)
		view.add_child(icon)
	icon.show()
	icon.position=Vector3(loc.x,host.detail_rendered_height(loc.x,loc.z),loc.z)
	icon.rotation.y=float(loc.get("yaw",0.))+PI
	var actor:Node3D=icon.get_child(0)
	actor.visible=not host.fpv_walker.model.visible
	if actor.visible:icon.get_meta("motion").apply(actor,host.elapsed,p.has("localWalk"))
	host.campaign_pick.mark(icon,host.selected_entity=="player_hero")
