extends RefCounted
## The pointer on the campaign map: which tile lies under it, what it is worth and
## how long a march there takes. It only reads the campaign and gives no orders.

const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Movement=preload("res://scripts/world_movement.gd")
const Naval=preload("res://scripts/naval_rules.gd")
const LivingAtlas=preload("res://scripts/living_atlas.gd")
const Setup=preload("res://scripts/match_setup.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const UiTheme=preload("res://scripts/ui_theme.gd")
const REACH:=60
const BIOMES:={"sea":"Sea","mountain":"Mountains","snow_mountain":"Snowy mountains","mesa":"Mesa","snow":"Snowfield","taiga":"Taiga","tundra":"Tundra","desert":"Desert","jungle":"Rainforest","forest":"Forest","steppe":"Steppe","lush_river":"River meadow","grassland":"Grassland"}

var host: Node
var tile:=Vector2i(-1,-1)
var rest:=0.0
var pointer:=Vector2.ZERO
var lines: Array=[]
var route: Array=[]
var route_key:=""
var route_seconds:=-1.0
var blocked:=false
var panel: StyleBoxFlat
var grid_strength:=-1.0
var town:=-1

func ordering() -> bool:
	return host.army_command_mode or host.ship_command_mode or host.settler_command_mode

func mover() -> Variant:
	if host.selected_entity=="army":return host.selected_army()
	if host.selected_entity=="ship":return host.selected_ship()
	if host.selected_entity=="settler" and not host.settler.is_empty():return host.settler
	return null

## A chosen army, ship or band shows its way after a short rest of the pointer;
## the order mode shows it at once.
func aiming() -> bool:
	return ordering() or rest>.16 and mover() is Dictionary and (host.selected_entity!="settler" or host.settler_mode or not host.city_created)

func tick(delta: float,view: Control) -> void:
	var at:=view.get_local_mouse_position()
	var over_map:bool=not host.detail_mode and host.battle_view==null and not host.menu_open and not host.dragging and view.get_viewport().gui_get_hovered_control()==null and Rect2(Vector2.ZERO,view.size).has_point(at)
	if at.distance_to(pointer)>2.5:rest=0.0;pointer=at
	else:rest+=delta
	var next:=Vector2i(-1,-1);var below:=-1
	if over_map:
		var spot:Variant=host.map_point(at)
		if spot!=null:
			next=host.tile_of(spot)
			if not ordering():below=host.world_towns.town_at(Vector2(spot.x*25.0+Grid.WORLD_CENTER_X,spot.z*25.0+Grid.WORLD_CENTER_Z),true)
	if below!=town:town=below;lines.clear()
	if next!=tile:
		tile=next;lines.clear()
		if not ordering():route.clear();route_key="";route_seconds=-1.0;blocked=false
	if tile.x<0:route.clear();route_key="";lines.clear()
	elif aiming():plan_route()
	if tile.x>=0 and rest>.32 and lines.is_empty():describe()
	mark_ground()

func known(at: Vector2i) -> bool:
	return host.reveal_all or host.game.explored[0].has("%d:%d"%[at.x,at.y])

func mark_ground() -> void:
	if not is_instance_valid(host.terrain) or host.terrain.mesh==null:return
	var ground:=host.terrain.get_surface_override_material(0) as ShaderMaterial
	if ground==null:return
	var strength:=.55 if ordering() else .16
	if is_equal_approx(strength,grid_strength) and ground.has_meta("grid_lines"):return
	grid_strength=strength;ground.set_meta("grid_lines",true)
	ground.set_shader_parameter("tile_grid",strength)

## Outlines lie over the trees and follow the ground.
func outline(view: Control,at: Vector2i,color: Color,width: float,fill: float) -> void:
	var points:=PackedVector2Array();var corners:=[Vector2(-.47,-.47),Vector2(.47,-.47),Vector2(.47,.47),Vector2(-.47,.47)]
	for i in 4:
		for part in 5:
			var p:Vector2=corners[i].lerp(corners[(i+1)%4],part/5.0)
			var spot:Vector3=view.route_world_point(at.x+p.x,at.y+p.y)
			if host.camera.is_position_behind(spot):return
			points.append(host.camera.unproject_position(spot))
	if fill>0.0 and not Geometry2D.triangulate_polygon(points).is_empty():view.draw_colored_polygon(points,Color(color,fill))
	points.append(points[0])
	view.draw_polyline(points,Color(0,0,0,.40*color.a),width+2.0,true)
	view.draw_polyline(points,color,width,true)

func draw_tiles(view: Control) -> void:
	var u:=clampf(view.size.y/900.0,.8,1.6)
	if float(host.zoom)>150.0:return
	if host.selected.x>=0 and not host.town_covers(host.selected):outline(view,host.selected,Color("ffd27a"),2.2*u,.08)
	if tile.x>=0 and town<0 and tile!=host.selected and known(tile):
		var order:=ordering()
		outline(view,tile,Color("ff9d7c") if order and blocked else Color("b9f2c0") if order else Color(1,.96,.84,.72),1.6*u,.10 if order else .0)

func plan_route() -> void:
	var who:Variant=mover()
	if not who is Dictionary:return
	var from:=Vector2i(int(who.c),int(who.r));var key:String=str(from)+str(tile)+str(host.selected_entity)
	if key==route_key:return
	route_key=key;route.clear();route_seconds=-1.0;blocked=false
	if from==tile:return
	if maxi(absi(tile.x-from.x),absi(tile.y-from.y))>REACH:return
	var path:Variant=null
	if host.selected_entity=="ship":
		if not known(tile) or host.grid[tile.y*Grid.COLS+tile.x].land:return
		path=Naval.sea_path(host.grid,host.ensure_sea_distances(),host.game.research[int(who.team)].known,from,tile)
	else:path=Grid.find_path(host.grid,from,tile,Geography.traversable_cell)
	if path==null:blocked=true;return
	for step in path:route.append(Vector2i(int(step.c),int(step.r)) if step is Dictionary else step)
	if host.selected_entity=="ship":return
	var speed:=3.0*(7.5 if host.migration_active() else 1.0)
	if host.selected_entity=="army":speed*=ArmyExperience.travel_multiplier(host.game,who)
	route_seconds=0.0;var last:=from
	for step:Vector2i in route:
		route_seconds+=Movement.duration(last,step,speed,host.route_speed({"c":last.x,"r":last.y},{"c":step.x,"r":step.y}));last=step

static func clock(seconds: float) -> String:
	var whole:=maxi(0,roundi(seconds))
	return "%d:%02d"%[floori(whole/60.0),whole%60]

func describe() -> void:
	lines=[]
	if town>=0:
		for city in host.game.cities:
			if int(city.id)!=town:continue
			var realm:Dictionary=city.economy.realms[int(city.team)]
			lines.append([str(city.name),UiTheme.TEXT_TITLE])
			if int(city.team)!=0:
				var relation:=str(Diplomacy.relation(host.game,0,int(city.team)))
				lines.append([host.tr(Setup.NATIONS[clampi(int(city.team),0,5)])+" · "+host.tr({"friendly":"Friendship","neutral":"Neutral","war":"War"}.get(relation,relation)),UiTheme.BAD if relation=="war" else UiTheme.GOOD if relation=="friendly" else UiTheme.TEXT])
				lines.append([host.tr("%d residents")%floori(float(realm.pop)),UiTheme.TEXT])
				break
			lines.append([host.tr("%d residents · homes for %d")%[floori(float(realm.pop)),floori(float(realm.get("housingCapacity",0)))],UiTheme.TEXT])
			if realm.get("foodShortage",false):lines.append([host.tr("Food is running out"),UiTheme.BAD])
			elif float(realm.pop)+1.0>float(realm.get("housingCapacity",INF)):lines.append([host.tr("No free homes: the town cannot grow"),UiTheme.WARN])
			else:lines.append([host.tr("Next resident: %d%%")%roundi(100.0*clampf(float(realm.get("growthProgress",0))/maxf(.01,float(realm.get("growthNeed",1))),0,1)),UiTheme.GOOD])
			lines.append([host.tr("Double-click: open the town"),UiTheme.TEXT_DIM])
		return
	if not known(tile):lines=[[host.tr("Unexplored"),UiTheme.TEXT_TITLE]];return
	var index:=tile.y*Grid.COLS+tile.x;var cell:Dictionary=host.grid[index]
	var name:String=host.tr(str(BIOMES.get(host.visual_biome(index),"Land")))
	if cell.get("river",false):name=host.tr("River")+" · "+name
	if cell.has("ecotype") and cell.has("region"):name=LivingAtlas.place(cell)+" · "+name
	lines.append([name,UiTheme.TEXT_TITLE])
	var owner:Variant=host.territory_allocation.get("national",{}).get("%d:%d"%[tile.x,tile.y])
	if owner is Dictionary:
		lines.append([host.tr(Setup.NATIONS[clampi(int(owner.team),0,5)])+(" · "+str(owner.name) if owner.has("name") else ""),Setup.tint(int(owner.team)).lightened(.35)])
	if cell.land:host.city_cell_data({"c":tile.x,"r":tile.y})
	var goods:=PackedStringArray()
	for kind in cell.get("deposits",{}):
		if not cell.deposits[kind] or (kind=="oil" and "oil_drilling" not in host.game.research[0].known):continue
		var word:String=host.tr(str(Economy.DATA.data.resource_names.get(kind,kind)));goods.append(word.left(1).to_upper()+word.substr(1))
	goods.sort()
	if not goods.is_empty():lines.append([", ".join(goods),UiTheme.TEXT])
	var landmark:String=host.world_vegetation.grounds.title(tile) if cell.land else ""
	if not landmark.is_empty():lines.append([landmark,UiTheme.GOOD])
	var pace:=LivingAtlas.travel(cell,host.elapsed)
	if cell.land and pace<.99:lines.append([host.tr("Slow ground · travel %d%%")%roundi(pace*100),UiTheme.WARN])
	if cell.get("mountain",false):lines.append([host.tr("Impassable without a pass"),UiTheme.WARN])

func draw(view: Control) -> void:
	if tile.x<0:return
	var shown:=[]
	if aiming():
		if blocked:shown.append([host.tr("No route"),UiTheme.BAD])
		elif route_seconds>=0:shown.append([host.tr("%d tiles · arrives in %s")%[route.size(),clock(route_seconds)],UiTheme.GOOD])
		elif not route.is_empty():shown.append([host.tr("%d tiles")%route.size(),UiTheme.GOOD])
	if rest>.32:shown.append_array(lines)
	if shown.is_empty():return
	var u:=clampf(view.size.y/900.0,.8,1.6);var font:Font=host.game_hud.ui_font;var bold:Font=host.game_hud.ui_bold
	var size:=roundi(13*u);var width:=0.0;var step:=18.0*u
	for i in shown.size():width=maxf(width,(bold if i==0 else font).get_string_size(shown[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
	# Towards the middle of the screen, where no panel of the interface covers it.
	var box:=Rect2(pointer+Vector2(20,18)*u,Vector2(width+20*u,step*shown.size()+11*u))
	if pointer.x>view.size.x*.6:box.position.x=pointer.x-box.size.x-14*u
	if pointer.y>view.size.y*.5:box.position.y=pointer.y-box.size.y-12*u
	if panel==null:
		panel=StyleBoxFlat.new();panel.bg_color=Color(UiTheme.NAVY_DARK,.94);panel.border_color=UiTheme.GOLD
		panel.set_border_width_all(1);panel.set_corner_radius_all(6);panel.shadow_color=Color(0,0,0,.4);panel.shadow_size=5
	view.draw_style_box(panel,box)
	for i in shown.size():
		view.draw_string(bold if i==0 else font,box.position+Vector2(10*u,step*(i+1)-1*u),shown[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,size,shown[i][1])

## The planned march, before the order is given.
func draw_route(view: Control) -> void:
	if not aiming() or route.is_empty():return
	var who:Variant=mover()
	if not who is Dictionary:return
	var points:=PackedVector2Array();var bends:=PackedVector2Array([Vector2(float(who.c),float(who.r))])
	# Corners are cut, so the way reads as a march and not as a staircase.
	for i in route.size():
		var here:=Vector2(route[i])
		if i==route.size()-1:bends.append(here);break
		bends.append(here.lerp(bends[bends.size()-1] if i==0 else Vector2(route[i-1]),.3));bends.append(here.lerp(Vector2(route[i+1]),.3))
	var last:=bends[0]
	for i in range(1,bends.size()):
		var step:=bends[i]
		for part in 3:
			var at:=last.lerp(step,float(part)/3.0);var spot:Vector3=view.route_world_point(at.x,at.y)
			if not host.camera.is_position_behind(spot):points.append(host.camera.unproject_position(spot))
		last=step
	if points.size()<2:return
	var u:=clampf(view.size.y/900.0,.8,1.6)
	var strong:=1.0 if ordering() else .62
	view.draw_polyline(points,Color(0,0,0,.45*strong),6.0*u,true)
	view.draw_polyline(points,Color("b9f2c0",strong),3.0*u,true)
