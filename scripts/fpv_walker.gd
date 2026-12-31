extends Node

const GreatWorks=preload("res://scripts/great_works.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Human=preload("res://assets/people/human_far.glb")
const Motion=preload("res://scripts/human_motion.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Districts=preload("res://scripts/district_context.gd")
const Fort=preload("res://scripts/fortification_profile.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const HouseCollision=preload("res://scripts/house_collision.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const BORDER_SLACK:=6.0
var host: Node
var hero:Node
var training_dummy:Node3D
var hero_passage:=""
var survey_controls:Control
var active:=false
var placing:=false
var placed:=false
const Raids=preload("res://scripts/world_raids.gd")
var notice: Label
var alarm: Label
var notice_revision:=-1
var notice_age:=99.0
var alarm_clock:=0.0
var switching:=false
var tile:=Vector2i.ZERO
var pos:=Vector3.ZERO
var velocity:=Vector3.ZERO
var yaw:=0.54
var pitch:=-0.08
var vertical_speed:=0.0
var airborne:=false
var moving:=false
var bob:=0.0
var model: Node3D
var motion:=Motion.new()
var overlay: CanvasLayer
var bar: Control
var hint: Label
var names_button: Button
var saved_camera: Dictionary={}
var touch_move_id:=-1
var touch_look_id:=-1
var touch_origin:=Vector2.ZERO
var touch_movement:=Vector2.ZERO
var touch_look_last:=Vector2.ZERO
var touch_stick:Panel
var touch_knob:Panel
var tower_ladder_button: Button
var ladder_route:=PackedVector3Array()
var ladder_tower: Node3D
var ladder_index:=0
var bridge_root_id:=0
var bridge_nodes:Dictionary={}
var water_tile:=Vector2i(-1,-1)
var water_root_id:=0
var water_revisions:=Vector2i(-1,-1)
var water_navigation:RefCounted

const Crossing=preload("res://scripts/period_river_crossing.gd")

func _ready() -> void:
	model=Human.instantiate();preload("res://scripts/character_paint.gd").paint_marker(model);model.name="FirstPersonWalker";model.scale=Vector3.ONE*1.66;model.visible=false;add_child(model)
	overlay=CanvasLayer.new();overlay.layer=20;add_child(overlay)
	bar=Control.new();bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bar.mouse_filter=Control.MOUSE_FILTER_IGNORE;bar.visible=false;bar.theme=Ui.shared();overlay.add_child(bar)
	# Survey cameras used by the terrain fixtures still enter at an exact
	# coordinate via place_at(). The playable mode has no placement cursor.
	survey_controls=Control.new()
	survey_controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	survey_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_child(survey_controls)
	names_button=Button.new()
	names_button.pressed.connect(func():
		host.game_hud.game_menu.set_graphics_value("names",not host.graphics_soldier_names)
		names_button.text=tr("Names on") if host.graphics_soldier_names else tr("Names off"))
	survey_controls.add_child(names_button)
	tower_ladder_button=Button.new()
	tower_ladder_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tower_ladder_button.offset_left=-91
	tower_ladder_button.offset_right=91
	tower_ladder_button.offset_top=-92
	tower_ladder_button.offset_bottom=-50
	tower_ladder_button.focus_mode=Control.FOCUS_NONE
	tower_ladder_button.hide()
	tower_ladder_button.pressed.connect(use_tower_ladder)
	bar.add_child(tower_ladder_button)
	hint=Label.new();hint.position=Vector2(260,84);hint.visible=false;hint.theme=Ui.shared();hint.add_theme_stylebox_override("normal",Ui.tip());overlay.add_child(hint)
	notice=notice_label(58,Color("f6e6bf"))
	alarm=notice_label(104,Color("ffb09a"))
	touch_stick=Panel.new();touch_stick.size=Vector2(110,110);touch_stick.mouse_filter=Control.MOUSE_FILTER_IGNORE;touch_stick.visible=false
	var ring:=StyleBoxFlat.new();ring.bg_color=Color(0.08,0.12,0.12,0.32);ring.border_color=Color(1,1,1,0.45);ring.set_border_width_all(2);ring.set_corner_radius_all(55);touch_stick.add_theme_stylebox_override("panel",ring);bar.add_child(touch_stick)
	touch_knob=Panel.new();touch_knob.size=Vector2(38,38);touch_knob.position=Vector2(36,36);touch_knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var knob_style:=StyleBoxFlat.new();knob_style.bg_color=Color(1,1,1,0.5);knob_style.set_corner_radius_all(19);touch_knob.add_theme_stylebox_override("panel",knob_style);touch_stick.add_child(touch_knob)

func notice_label(top: float,color: Color) -> Label:
	var label:=Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.anchor_left=.24;label.anchor_right=.76;label.offset_top=top
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color(0.05,0.07,0.09,0.92))
	label.add_theme_constant_override("outline_size",7)
	label.hide();bar.add_child(label)
	return label

## The HUD is hidden on foot, so news and an approaching raid are shown here.
func refresh_notices(dt: float) -> void:
	var revision:=int(host.status.get_meta("revision",0))
	if revision!=notice_revision:
		notice_revision=revision;notice_age=0.0
		notice.text=tr(str(host.status.get_meta("message","")))
	else:notice_age+=dt
	# Hero mode draws a single line of news under the compass. The
	# survey view keeps the original labels and wrapping.
	var on_foot:bool=hero!=null and hero.live
	notice.visible=not on_foot and notice_age<8.0 and not notice.text.is_empty()
	alarm_clock-=dt
	if alarm_clock>0.0:return
	alarm_clock=0.5
	var danger:=""
	if host.city_created and not host.game.get("cities",[]).is_empty():
		for city: Dictionary in host.game.cities:
			if int(city.team)!=0:continue
			var seconds:=Raids.arrival(host.game,city)
			if seconds>=0:
				danger=tr("Raiders reach %s in %d s. Press Esc to return to the town.")%[str(city.get("name","")),seconds];break
	alarm.text=danger
	alarm.visible=not on_foot and not danger.is_empty()

func start() -> void:
	if active:
		exit_walking()
		return
	if host.game.is_empty():
		# Editor terrain and control fixtures do not own a campaign.
		if placed and host.detail_mode and tile==current_tile():enter()
		else:placing=true
		return
	if hero==null:
		hero=preload("res://scripts/player_session.gd").new()
		add_child(hero)
		hero.setup(self)
	hero.open()

func holds_clock()->bool:
	return active and hero!=null and hero.live and hero.book.visible

func reset_campaign()->void:
	if hero!=null:hero.forget()
	elif active:exit_walking()
	cancel_placing()
	placed=false
	model.hide()

func current_tile() -> Vector2i:
	return host.selected if host.detail_inspection else host.player

func cancel_placing() -> void:
	placing=false;hint.visible=false

func place_at(x: float,z: float) -> bool:
	if blocked(x,z):host.update_status("The character cannot be placed in water or inside a building.");return false
	pos=Vector3(x,ground_height(x,z),z);tile=current_tile();placed=true;cancel_placing();yaw=0.54;pitch=-0.08;host.zoom=45.0;enter();return true

func enter() -> void:
	if not placed:return
	notice_revision=int(host.status.get_meta("revision",0));notice_age=99.0;alarm_clock=0.0
	active=true;velocity=Vector3.ZERO;vertical_speed=0;airborne=false;model.visible=false;bar.visible=true
	survey_controls.visible=hero==null or not hero.live
	if names_button!=null:names_button.text=tr("Names on") if host.graphics_soldier_names else tr("Names off")
	if is_instance_valid(host.game_hud):get_viewport().gui_release_focus()
	saved_camera={"fov":host.camera.fov,"near":host.camera.near,"far":host.camera.far}
	host.camera.fov=68.0;host.camera.near=0.05;host.camera.far=2400.0
	if is_instance_valid(host.game_hud):host.game_hud.visible=false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED);apply_camera()

func exit_walking() -> void:
	if not active:return
	if not ladder_route.is_empty():
		pos=ladder_route[0] if ladder_index<2 else ladder_route[-1]
		clear_tower_ladder()
	if hero!=null:hero.close()
	active=false;velocity=Vector3.ZERO;bar.visible=false;Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	touch_move_id=-1;touch_look_id=-1;touch_movement=Vector2.ZERO;touch_stick.visible=false
	if not saved_camera.is_empty():host.camera.fov=saved_camera.fov;host.camera.near=saved_camera.near;host.camera.far=saved_camera.far;saved_camera={}
	if is_instance_valid(host.game_hud):host.game_hud.visible=true
	host.camera_target=Vector3(pos.x,0,pos.z);host.zoom=minf(host.zoom,70.0);sync_model();host.update_camera()

func sync_model() -> void:
	model.position=pos
	model.rotation.y=yaw+PI
	# A tactical encounter owns a separate scene at the same local origin.
	model.visible=placed and not active and host.detail_mode and host.battle_view==null and is_instance_valid(host.detail_root) and tile==current_tile()

# The menu handles keys before _unhandled_input and a focused control can consume Esc.
func _input(event:InputEvent)->void:
	if not (active or placing):return
	if is_instance_valid(host.game_hud) and is_instance_valid(host.game_hud.get("research_screen")) and host.game_hud.research_screen.visible:return
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if holds_clock():hero.dismiss_book()
		elif active:exit_walking()
		else:cancel_placing()
		return
	if not active or hero==null or not hero.live:return
	if event is InputEventKey:
		if holds_clock() and get_viewport().gui_get_focus_owner() is LineEdit:return
		if event.pressed and not event.echo:hero.key(event.keycode)
		if not holds_clock() or event.keycode in [KEY_I,KEY_C,KEY_K,KEY_J,KEY_T,KEY_F1,KEY_TAB,KEY_P]:
			get_viewport().set_input_as_handled()
	elif not holds_clock() and event is InputEventMouseButton:
		hero.mouse(event.button_index,event.pressed)
		get_viewport().set_input_as_handled()

func handle_input(event:InputEvent)->bool:
	if not active:return false
	if hero!=null and hero.live:
		if not holds_clock() and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			var slow:=.65 if hero.aiming else 1.
			yaw-=event.screen_relative.x*.0024*slow
			pitch=clampf(pitch-event.screen_relative.y*.0022*slow,-1.35,1.2)
			apply_camera()
		return true
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x<get_viewport().get_visible_rect().size.x*0.5 and touch_move_id<0:
				touch_move_id=event.index;touch_origin=event.position;touch_movement=Vector2.ZERO;touch_stick.position=touch_origin-Vector2(55,55);touch_knob.position=Vector2(36,36);touch_stick.visible=true
			elif touch_look_id<0:touch_look_id=event.index;touch_look_last=event.position
		else:
			if event.index==touch_move_id:touch_move_id=-1;touch_movement=Vector2.ZERO;touch_stick.visible=false
			if event.index==touch_look_id:touch_look_id=-1
		return true
	if event is InputEventScreenDrag:
		if event.index==touch_move_id:
			var delta:Vector2=event.position-touch_origin
			delta.x=clampf(delta.x,-50,50);delta.y=clampf(delta.y,-50,50)
			touch_movement=Vector2(delta.x,-delta.y)/50.0;touch_knob.position=Vector2(36,36)+delta
		elif event.index==touch_look_id:
			var delta:Vector2=event.position-touch_look_last;touch_look_last=event.position
			yaw-=delta.x*0.006;pitch=clampf(pitch-delta.y*0.005,-1.35,1.2);apply_camera()
		return true
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode==KEY_TAB:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED);return true
			if event.keycode==KEY_E:
				use_tower_ladder()
				return true
			if event.keycode==KEY_SPACE and not airborne and ladder_route.is_empty():vertical_speed=1.66*3.1;airborne=true
		return true
	if event is InputEventMouseMotion:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:yaw-=event.screen_relative.x*0.0024;pitch=clampf(pitch-event.screen_relative.y*0.0022,-1.35,1.2);apply_camera()
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return true
	return false

func pier_height(x: float,z: float) -> Variant:
	var dc:=floori((x+112.5)/225.0);var dr:=floori((z+97.5)/195.0);var at:=current_tile()+Vector2i(dc,dr);var best: Variant=null
	for parent in host.game.get("cities",[]):
		var contexts: Array=[parent];contexts.append_array(parent.get("districts",{}).values())
		for city in contexts:
			var tile:=Vector2i(city.c,city.r)
			var offset:=Vector2(tile-current_tile())*Vector2(225.,195.)
			# A curved breakwater can cross the seam into an open sea tile.
			if absf(x-offset.x)>146. or absf(z-offset.y)>131.:continue
			if tile!=current_tile() and int(city.get("team",0))!=0 and not Campaign.visible_now(host.game,0,city):continue
			for building in city.economy.buildings:
				if building.get("type","") not in ["fisher","harbor","dock","quay","breakwater"] or not building.get("ready",false) or float(building.get("hp",0))<=0:continue
				if tile!=at and not building.has("moleSide") and building.type!="breakwater":continue
				var bx:=float(building.x)+offset.x;var bz:=float(building.z)+offset.y
				if absf(x-bx)>35 or absf(z-bz)>35:continue
				var surface:Variant=HouseCollision.pier_surface(host.detail_root,building,Period.campaign_age(host.game,int(city.team)),x,z,offset)
				if surface==null:continue
				var base:float=host.detail_rendered_height(bx,bz)
				if building.has("baseY"):
					if building.get("riverBankV276",false):
						var heights: Array=host.detail_root.heights if dc==0 and dr==0 else host.detail_pick_heights.get(str(at.x)+":"+str(at.y),[])
						if not heights.is_empty():base+=float(building.baseY)-Terrain.detail_height(heights,float(building.x),float(building.z))
					else:base=float(building.baseY)
				var height:=base+float(surface)
				if best==null or height>float(best):best=height
	return best

func tower_ladder_nearby() -> Dictionary:
	if not active or not ladder_route.is_empty() or airborne or not is_instance_valid(host.detail_root):return {}
	var tower: Dictionary=host.detail_root.timber_tower_at(Vector2(pos.x,pos.z))
	if tower.is_empty() or tower.model.has_meta("tower_storeys"):return {}
	var local: Vector3=tower.model.transform.affine_inverse()*pos
	var ladder: float=tower.layout.ladder_z
	var top: float=tower.floor
	var high:=local.y>=top-0.18
	var anchor:=Vector2(0,float(tower.layout.landing_z) if high else ladder+0.56)
	if absf(local.y-(top if high else 0.0))>0.27 or Vector2(local.x,local.z).distance_to(anchor)>0.84:return {}
	return {"tower":tower,"down":high}

func rampart_transfer()->Dictionary:
	if not active or not ladder_route.is_empty() or airborne or not is_instance_valid(host.detail_root):return {}
	return host.detail_root.ramparts.nearby(pos)

func use_tower_ladder() -> bool:
	var nearby:=tower_ladder_nearby()
	if nearby.is_empty():
		var passage:=rampart_transfer()
		if passage.is_empty():return false
		ladder_route=PackedVector3Array([pos,passage.at])
		ladder_route.append_array(passage.route)
		ladder_tower=passage.model
		ladder_index=1
		velocity=Vector3.ZERO
		vertical_speed=0.
		return true
	var tower: Dictionary=nearby.tower
	var pose: Transform3D=tower.model.transform
	var layout: Dictionary=tower.layout
	var top: float=tower.floor
	var z: float=layout.ladder_z
	var foot:=pose*Vector3(0,0.018,z+0.52)
	var lower:=pose*Vector3(0,0.018,z+0.35)
	var upper:=pose*Vector3(0,top+0.045,z+0.27)
	var landing:=pose*Vector3(0,top+0.045,layout.landing_z)
	ladder_route=PackedVector3Array([pos,landing,upper,lower,foot] if nearby.down else [pos,foot,lower,upper,landing])
	ladder_tower=tower.model
	ladder_index=1
	velocity=Vector3.ZERO
	vertical_speed=0.0
	tower_ladder_button.hide()
	return true

func clear_tower_ladder() -> void:
	ladder_route.clear()
	ladder_tower=null
	ladder_index=0

func advance_tower_ladder(delta: float) -> void:
	if not is_instance_valid(ladder_tower) or ladder_tower.is_queued_for_deletion():
		clear_tower_ladder()
		return
	var target:=ladder_route[ladder_index]
	pos=pos.move_toward(target,delta*1.72)
	if pos.is_equal_approx(target):
		ladder_index+=1
		if ladder_index>=ladder_route.size():clear_tower_ladder()
	moving=false
	apply_camera()

func tower_blocks(tower: Dictionary,x: float,z: float) -> bool:
	var local: Vector3=tower.model.transform.affine_inverse()*Vector3(x,pos.y,z)
	var on_deck: bool=local.y>=float(tower.floor)-0.16
	var rim: Vector2=tower.layout.rim
	var base: Vector2=tower.layout.base
	var boundary:=rim if on_deck else base.lerp(rim,clampf(local.y/float(tower.floor),0.0,1.0))
	if absf(local.x)>boundary.x+0.26 or absf(local.z)>boundary.y+0.26:return false
	if absf(local.x)>boundary.x-0.26:
		return not (on_deck and not tower.small and absf(local.z)<0.76)
	if absf(local.z)<boundary.y-0.26:return false
	return on_deck or local.z<0.0 or absf(local.x)>float(tower.layout.door)-0.17

# Detail and its eight explored neighbours share a node registry; rebuild it
# only when the scene changes, never scan the scene tree in the movement loop.
func bridge_height(x:float,z:float) -> Variant:
	if not is_instance_valid(host.detail_root):return null
	var center:=current_tile();var offset:=Vector2i(floori((x+112.5)/225.),floori((z+97.5)/195.))
	var at:=center+offset
	if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:return null
	if not host.grid[at.y*Grid.COLS+at.x].get("bridge",false):return null
	var id:int=host.detail_root.get_instance_id()
	if bridge_root_id!=id:
		bridge_root_id=id;bridge_nodes.clear()
		for node:Node in host.detail_root.find_children("BridgeCrossing*","Node3D",true,false):
			if node.has_meta("crossing_tile"):bridge_nodes[node.get_meta("crossing_tile")]=weakref(node)
	if not bridge_nodes.has(at):return null
	var deck:Node3D=bridge_nodes[at].get_ref()
	if not is_instance_valid(deck):return null
	return Crossing.deck_height(deck,Vector2(x,z)-Vector2(offset)*Vector2(225.,195.))

func ground_height(x: float,z: float) -> float:
	var height:float=host.detail_rendered_height(x,z);var pier: Variant=pier_height(x,z)
	if is_instance_valid(host.detail_root) and Terrain.contains_local(Vector2(x,z)):
		height=maxf(height,host.detail_root.step_support(x,z,pos.y))
		var deck:Variant=host.detail_root.ramparts.support(Vector2(x,z),pos.y)
		if deck!=null:height=maxf(height,float(deck))
		var tower: Dictionary=host.detail_root.timber_tower_at(Vector2(x,z))
		if not tower.is_empty() and not tower.model.has_meta("tower_storeys"):
			var local: Vector3=tower.model.transform.affine_inverse()*Vector3(x,pos.y,z)
			var half: Vector2=tower.layout.rim
			var at:=Vector2(local.x,local.z)
			if local.y>=float(tower.floor)-0.22 and absf(local.x)<=half.x+0.07 and absf(local.z)<=half.y+0.06 and not tower.layout.hatch.has_point(at):
				height=maxf(height,tower.model.position.y+float(tower.floor))
			elif absf(local.x)<tower.layout.base.x-0.07 and absf(local.z)<tower.layout.base.y-0.06:
				height=maxf(height,tower.model.position.y+0.013)
	var bridge:Variant=bridge_height(x,z)
	if bridge!=null:height=maxf(height,float(bridge))
	return maxf(height,float(pier)) if pier!=null else height

# Movement queries multiple axis steps per frame, usually on just one tile.
# Reuse the host's navigation object without rebuilding/re-keying on each step.
func tile_river(at:Vector2i,center:bool)->RefCounted:
	var root_id:int=host.detail_root.get_instance_id()
	var revisions:=Vector2i(int(host.game.get("terrainRevision",0)),int(host.game.get("crossingRevision",0)))
	if root_id==water_root_id and at==water_tile and revisions==water_revisions and water_navigation!=null:return water_navigation
	var heights:Array=host.detail_root.heights if center else host.detail_pick_heights.get("%d:%d"%[at.x,at.y],[])
	if heights.is_empty():heights=Terrain.tile_heights(host.grid,at.x,at.y)
	water_tile=at;water_root_id=root_id;water_revisions=revisions
	water_navigation=host.river_navigation_for(at.x,at.y,heights)
	return water_navigation

func blocked(x: float,z: float) -> bool:
	if is_instance_valid(training_dummy):
		var spot:=Vector2(training_dummy.position.x,training_dummy.position.z)
		var gap:=spot.distance_squared_to(Vector2(x,z))
		if gap<.48 and gap<spot.distance_squared_to(Vector2(pos.x,pos.z)):return true
	if not host.detail_mode or not is_instance_valid(host.detail_root) or absf(x)>335.5 or absf(z)>290.5:return true
	if is_instance_valid(host.mythic_world) and host.mythic_world.blocks_walker(x,z):return true
	var roads:Node=host.detail_root.get_node_or_null("DetailRoads")
	if roads!=null and roads.blocks_port_wall(Vector2(x,z)):return true
	var rocks:Node=host.detail_root.get_node_or_null("ResourceGrounds")
	if rocks!=null and rocks.solid(Vector2(pos.x,pos.z),Vector2(x,z)):return true
	if "port_view" in host.detail_root and host.detail_root.port_view.checkpoint.obstructs(Vector2(x,z)):return true
	var dc:=floori((x+112.5)/225.0);var dr:=floori((z+97.5)/195.0);var at:=current_tile()+Vector2i(dc,dr)
	if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:return true
	if not host.reveal_all and not host.game.explored[0].has(str(at.x)+":"+str(at.y)):return true
	var woods:Node=host.detail_root
	if dc!=0 or dr!=0:
		var around:Node=host.detail_root.get_node_or_null("NeighborTiles")
		var tile_:Node=around.tile_at(at) if around!=null else null
		woods=tile_.get_node_or_null("Nature") if tile_!=null else null
	var shift:=Vector2(dc*225.,dr*195.)
	if woods!=null and woods.has_method("trunk_blocks") and woods.trunk_blocks(Vector2(pos.x,pos.z)-shift,Vector2(x,z)-shift):return true
	var surface:float=host.detail_rendered_height(x,z)
	var nav:=tile_river(at,dc==0 and dr==0)
	var local_p:=Vector2(x-dc*225.,z-dr*195.)
	var dry:bool=nav.passable(local_p.x,local_p.y)
	var cliff:bool=host.cliff_ground.blocks(Grid.center(at.x,at.y)+local_p/Vector2(4.5,3.9))
	var local_detail:bool=dc==0 and dr==0 and is_instance_valid(host.detail_root)
	if local_detail and host.detail_root.ramparts.blocks_tower(Vector2(x,z),pos.y):return true
	var on_walk:bool=local_detail and host.detail_root.ramparts.support(Vector2(x,z),pos.y)!=null
	# Do not step up the vertical rock face by snapping to the heightfield.
	# An actual pier, rampart walkway or bridge deck is still traversable.
	if (not dry or cliff or surface<-.25) and not on_walk and bridge_height(x,z)==null and pier_height(x,z)==null:return true
	if local_detail and not on_walk and host.detail_root.ramparts.blocks_ground(Vector2(x,z)):return true
	# Match the visible settlement in DetailNeighbors. Never probe a
	# concealed enemy building via the six-metre transition margin.
	var city:Variant=Districts.at_city(host.game.get("cities",[]),at)
	if city!=null and (local_detail or int(city.team)==0 or Campaign.visible_now(host.game,0,city)):
		for b in city.economy.buildings:
			if on_walk and b.type in ["stonetower","stonewall","reinforced_wall","palisade","gatehouse","woodgate"]:continue
			if local_detail and b.type in ["palisade","stonewall","reinforced_wall"] and host.detail_root.ramparts.rendered_walls.has(Vector2(b.x,b.z)):continue
			if local_detail and b.type=="house":b=host.detail_root.yard_collision.get(Vector2(b.x,b.z),b)
			if dc==0 and dr==0 and b.type=="watchtower" and is_instance_valid(host.detail_root):
				var tower: Dictionary=host.detail_root.timber_tower_sites.get(Vector2(b.x,b.z),{})
				if not tower.is_empty() and is_instance_valid(tower.model):
					if tower.model.has_meta("tower_storeys"):continue
					if tower_blocks(tower,x,z):return true
					continue
			if local_detail and hero!=null and hero.live and b.type in Fort.GATES and float(b.get("hp",0))>0.:
				if closed_leaf(b,Vector3(x,pos.y,z)):return true
			if b.has("edge"):continue
			if b.type in ["harborcrane","lighthouse"]:
				var away:=Vector2(x-dc*225.,z-dr*195.).distance_to(Vector2(b.x,b.z))
				if float(b.get("hp",0))>0 and away<(1.25 if b.type=="harborcrane" else 2.75):return true
				continue
			if b.type in GreatWorks.TYPES:
				var turned:=Vector2(x-dc*225.-float(b.x),z-dr*195.-float(b.z)).rotated(float(b.get("buildingRotationV228",0.)))
				if float(b.get("hp",0))>0 and GreatWorks.solid(b.type,turned):return true
				continue
			if b.type=="dock":
				var local:=Vector2(x-dc*225.,z-dr*195.)
				if HouseCollision.quay_solid(b,local,Period.campaign_age(host.game,int(city.team))):return true
				continue
			if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type in ["bridge","field","pasture","road"]:continue
			var bounds: Variant=Navigation.clearance(b)
			if bounds!=null:
				var early:float=maxf(float(bounds.rx),float(bounds.rz))*2.0+35.0
				if absf(x-(float(b.x)+dc*225.0))>=early or absf(z-(float(b.z)+dr*195.0))>=early:continue
				var age:=Period.campaign_age(host.game,int(city.team))
				var reach:float=maxf(maxf(float(bounds.rx),float(bounds.rz))*0.82+2.0,HouseCollision.reach(host.detail_root,b,age))
				if absf(x-(float(b.x)+dc*225.0))>=reach or absf(z-(float(b.z)+dr*195.0))>=reach:continue
				var hit:Variant=HouseCollision.hits(host.detail_root,b,Period.campaign_age(host.game,int(city.team)),x,z,Vector2(dc*225.0,dr*195.0))
				if hit==true:return true
				if hit==null and b.type not in ["woodgate","gatehouse"] and absf(x-(float(b.x)+dc*225.0))<float(bounds.rx)*0.82 and absf(z-(float(b.z)+dr*195.0))<float(bounds.rz)*0.82:return true
	return false

# Use the actual animated leaves. An unfinished gate without leaves has
# no physical door. Do not trap someone walking out of a closing doorway.
func closed_leaf(b:Dictionary,next:Vector3)->bool:
	var center:=Vector2(b.x,b.z)
	if Vector2(next.x,next.z).distance_squared_to(center)>4.:return false
	var y:=float(host.detail_rendered_height(center.x,center.y))
	if next.y>y+2.55:return false
	var angle:=-Fort.angle(b)
	var delta:=(next-Vector3(center.x,y,center.y)).rotated(Vector3.UP,angle)
	if absf(delta.x)>1.4 or absf(delta.z)>.44:return false
	var before:=(pos-Vector3(center.x,y,center.y)).rotated(Vector3.UP,angle)
	if absf(before.z)<.44 and absf(delta.z)>=absf(before.z) and before.z*delta.z>=0.:return false
	var root:Node=host.detail_root
	var base:Node=root.building_root if "building_root" in root and is_instance_valid(root.building_root) else root
	var watch:Node=base.get_node_or_null("GateWatch")
	if not is_instance_valid(watch):return false
	for gate:Dictionary in watch.gates:
		if Vector2(gate.at).distance_squared_to(center)<.1 and is_instance_valid(gate.leaves):
			return float(gate.leaves.share)<=.65
	return false

func step(dt: float,input: Vector2,run: bool,factor:=1.) -> void:
	if not active:return
	dt=minf(dt,0.1)
	if not ladder_route.is_empty():
		advance_tower_ladder(dt)
		return
	if input.length()>1:input=input.normalized()
	var speed:=1.66*(5.6 if run else 2.4)*factor
	var forward:=Vector3(-sin(yaw),0,-cos(yaw));var side:=Vector3(cos(yaw),0,-sin(yaw))
	var want:=forward*input.y*speed+side*input.x*speed
	velocity=velocity.lerp(want,1.0-exp(-dt*(2.0 if airborne else 12.0)))
	var nx:=pos.x+velocity.x*dt;var nz:=pos.z+velocity.z*dt
	if not blocked(nx,pos.z):pos.x=nx
	else:velocity.x=0
	if not blocked(pos.x,nz):pos.z=nz
	else:velocity.z=0
	var ground: float=ground_height(pos.x,pos.z)
	vertical_speed-=1.66*9.5*dt;pos.y+=vertical_speed*dt
	if pos.y<=ground:pos.y=ground;vertical_speed=0;airborne=false
	# The first-person map uses 1.66 world units per metre. Both hands
	# and footfalls follow the actual displacement after collision checks.
	moving=velocity.length_squared()>0.04
	if moving and not airborne:
		var cycle:=1.66*Motion.Clips.stride("jog_armed" if run else "walk")
		bob=fposmod(bob+TAU*2.*velocity.length()*dt/cycle,TAU*2.)
	# The middle of the scene follows a few steps behind the border, so that walking along
	# the border does not switch the tiles back and forth.
	var dc:=1 if pos.x>112.5+BORDER_SLACK else -1 if pos.x< -112.5-BORDER_SLACK else 0
	var dr:=1 if pos.z>97.5+BORDER_SLACK else -1 if pos.z< -97.5-BORDER_SLACK else 0
	# Rebuild a previously unseen neighbourhood as soon as the hero
	# crosses the boundary, before they can enter an invisible building.
	if hero!=null and hero.live and (absf(pos.x)>112.5 or absf(pos.z)>97.5):
		var edge:=Vector2i(signi(int(pos.x)) if absf(pos.x)>112.5 else 0,signi(int(pos.z)) if absf(pos.z)>97.5 else 0)
		var adjacent:=current_tile()+edge
		var town:Variant=Districts.at_city(host.game.get("cities",[]),adjacent)
		if town!=null and int(town.team)!=0 and not Campaign.visible_now(host.game,0,town):
			dc=edge.x
			dr=edge.y
	if dc!=0 or dr!=0:
		var delta:=Vector2i(dc,dr);var next:=current_tile()+delta;switching=true
		if hero!=null and hero.live:
			# Commit the crossed boundary before neighbours query their sight.
			# This branch only runs after the walker traversed dry terrain.
			hero.Journey.save_place(hero.p,next,pos-Vector3(dc*225.,0.,dr*195.),yaw,pitch)
			hero.MapMarker.reveal(host,next)
		var ok: bool=host.transition_detail_tile(next,delta);switching=false
		if ok:pos-=Vector3(dc*225.0,0,dr*195.0);tile=next
		else:pos.x=clampf(pos.x,-112.25,112.25);pos.z=clampf(pos.z,-97.25,97.25)
	apply_camera()

func update(dt: float) -> void:
	if not active:
		if placed:
			sync_model()
			if model.visible:motion.apply(model,host.elapsed,false)
		return
	var input:=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))-int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)))
	input+=touch_movement
	var run:=Input.is_key_pressed(KEY_SHIFT) or touch_movement.length()>.92
	if hero!=null and hero.live:
		hero.update(dt,input,run)
		if not active or holds_clock():return
	else:step(dt,input,run)
	refresh_notices(dt)
	var ladder:=tower_ladder_nearby()
	var passage:=rampart_transfer() if ladder.is_empty() else {}
	var has_passage:=not ladder.is_empty() or not passage.is_empty()
	tower_ladder_button.visible=has_passage and (hero==null or not hero.live)
	if not passage.is_empty():
		var destination:=tr("To the street")
		if passage.label=="torni":destination=tr("To the tower")
		elif passage.label=="vallile":destination=tr("To the wall walk")
		elif passage.label=="upstairs":destination=tr("Up to the lookout")
		elif passage.label=="downstairs":destination=tr("Down to the wall floor")
		tower_ladder_button.text="E · "+destination
	elif not ladder.is_empty():tower_ladder_button.text="E · "+(tr("Climb down") if ladder.down else tr("Climb up"))
	hero_passage=tower_ladder_button.text if has_passage else ""

func apply_camera() -> void:
	if not active:return
	var eye:=1.66*0.90+(sin(bob)*1.66*0.025 if moving and not airborne else 0.0)
	var position:=pos+Vector3(0,eye,0);var direction:=Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
	host.camera.position=position;host.camera.look_at(position+direction,Vector3.UP)

func on_detail_closed() -> void:
	cancel_placing()
	if active and not switching:exit_walking()
	model.visible=false

