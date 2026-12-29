extends Control

const Grid = preload("res://scripts/campaign_grid.gd")
const Roads = preload("res://scripts/world_roads.gd")
var host: Node
var circular := false
## The chart is drawn by a shader from four small pictures with one pixel for a tile.
var chart: ColorRect
var veil := PackedByteArray()
var veiled := -1
var base_seed = null
var drawn := false
var fog_stamp := ""
var refresh_clock := 0.0
var last_drawing: Array = []
## Nähtav ala ruutudes. Minikaart suumib avastatud alale, et väike
## alguspiirkond poleks tühjal kaardil vaid üks täpp.
var view := Rect2(0,0,1,1)
const MIN_VIEW_CELLS := 28.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	chart = ColorRect.new();chart.show_behind_parent=true;chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new();ink.shader=preload("res://scripts/world_minimap.gdshader");chart.material=ink
	add_child(chart);chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);chart.hide()
	tooltip_text = "Click to move the world map view"

func _process(delta: float) -> void:
	if host == null or host.game.is_empty() or host.grid.size() != Grid.COLS*Grid.ROWS: return
	refresh_clock += delta
	if refresh_clock >= 0.75 or not drawn:
		refresh_clock = 0.0
		refresh_map()
	# Road levels can decay continuously. Without roads, Godot can retain the
	# drawing commands until a visible marker, the atlas or camera changes.
	var roads: bool = not host.game.get("worldRoads",{}).is_empty() or not host.game.get("railEdges",{}).is_empty()
	if roads:
		last_drawing.clear()
		queue_redraw()
		return
	var markers := PackedInt32Array()
	for landmark in host.game.get("landmarks",[]):
		markers.append(int(landmark.c)); markers.append(int(landmark.r))
		markers.append(1 if landmark.get("claimedBy")!=null else 2 if landmark.kind=="village" else 3)
	markers.append(-1)
	for city in host.game.get("cities",[]):
		markers.append(int(city.c)); markers.append(int(city.r)); markers.append(int(city.team))
	markers.append(-1)
	for person in host.game.get("settlers",[]):
		if int(person.team)==0 and person.get("embarked")==null:
			markers.append(int(person.c)); markers.append(int(person.r))
	var drawing := [fog_stamp, markers, host.game.get("visionRevision",0), host.reveal_all, host.selected,
		host.detail_mode, host.camera_target, host.zoom, host.camera.fov, size, get_viewport_rect().size,
		Grid.COLS, Grid.ROWS, circular, view, preload("res://scripts/match_setup.gd").colors.duplicate()]
	if drawing != last_drawing:
		last_drawing = drawing
		queue_redraw()

func refresh_map() -> void:
	var seed = host.game.get("seed",0);var sheet: ShaderMaterial = chart.material
	if base_seed != seed:
		base_seed = seed;veiled=-1;fog_stamp = ""
		draw_world(sheet)
	var stamp: String = str(seed)+":"+str(host.game.get("visionRevision",0))+":"+str(host.reveal_all)+":"+host.territory_stamp+":"+str(preload("res://scripts/match_setup.gd").colors)
	if stamp == fog_stamp: return
	fog_stamp = stamp;drawn = true
	view = explored_view()
	draw_veil(sheet)
	var setup := preload("res://scripts/match_setup.gd")
	var realm := Image.create_empty(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8)
	var owned: Dictionary=host.territory_allocation.get("national",{})
	var urban: Dictionary=host.territory_allocation.get("urban",{})
	for key in owned:
		if not host.reveal_all and not host.game.explored[0].has(key):continue
		var city: Dictionary=owned[key]
		var county: bool=not urban.get(str(int(city.id)),{}).has(key)
		var parts:=str(key).split(":")
		realm.set_pixel(int(parts[0]),int(parts[1]),Color(setup.tint(int(city.team)),.6 if county else 1.0))
	sheet.set_shader_parameter("realm",ImageTexture.create_from_image(realm))
	sheet.set_shader_parameter("view",Vector4(view.position.x,view.position.y,view.size.x,view.size.y))
	sheet.set_shader_parameter("cells",Vector2(Grid.COLS,Grid.ROWS));sheet.set_shader_parameter("glass",circular)
	chart.show()

## Ground and sea once for every world, with the light falling on the slopes from the north-west.
func draw_world(sheet: ShaderMaterial) -> void:
	var colors := PackedColorArray();colors.resize(Grid.COLS*Grid.ROWS)
	var water := Image.create_empty(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGB8)
	var setup := preload("res://scripts/match_setup.gd");var modern: bool=host.game.get("landscapeVersion",0)>=2
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var index: int = r*Grid.COLS+c
			var cell: Dictionary=host.grid[index]
			if not cell.land:
				water.set_pixel(c,r,setup.ocean_color(cell.h,host.latitudes[index]) if modern else setup.polar_water(Color("2a697b"),r,Grid.ROWS));continue
			water.set_pixel(c,r,setup.ocean_color(-.6,host.latitudes[index]) if modern else Color("3a7f8c"))
			var color: Color=host.terrain_color(index).lightened(.07)
			if cell.get("river",false):color=color.lerp(Color("3f86a3"),.72)
			var before: Dictionary=host.grid[index-1 if c>0 else index];var above: Dictionary=host.grid[index-Grid.COLS if r>0 else index]
			var slope := clampf((float(cell.h)-float(before.h if before.land else 0.0)+float(cell.h)-float(above.h if above.land else 0.0))*.035,-.28,.28)
			colors[index]=color.lightened(slope) if slope>0.0 else color.darkened(-slope)
	var ground: Image=host.biome_picture(colors);ground.convert(Image.FORMAT_RGBA8)
	for r in Grid.ROWS:
		for c in Grid.COLS:
			if not host.grid[r*Grid.COLS+c].land:
				var pixel := ground.get_pixel(c,r);pixel.a=0.0;ground.set_pixel(c,r,pixel)
	sheet.set_shader_parameter("land",ImageTexture.create_from_image(ground))
	sheet.set_shader_parameter("water",ImageTexture.create_from_image(water))

## Tiles are only ever added to the explored ones, so new tiles alone are entered.
func draw_veil(sheet: ShaderMaterial) -> void:
	var explored: Dictionary = host.game.explored[0]
	var count: int = -2 if host.reveal_all else explored.size()
	if count==veiled and veil.size()==Grid.COLS*Grid.ROWS:return
	if host.reveal_all or veiled<0 or count<veiled or veil.size()!=Grid.COLS*Grid.ROWS:
		veil.resize(Grid.COLS*Grid.ROWS);veil.fill(255 if host.reveal_all else 0);veiled=0
	if not host.reveal_all:
		var keys := explored.keys()
		for i in range(veiled,keys.size()):
			var parts := str(keys[i]).split(":")
			if parts.size()==2:
				var at := int(parts[1])*Grid.COLS+int(parts[0])
				if at>=0 and at<veil.size():veil[at]=255
	veiled=count
	sheet.set_shader_parameter("veil",ImageTexture.create_from_image(Image.create_from_data(Grid.COLS,Grid.ROWS,false,Image.FORMAT_L8,veil)))

func explored_view() -> Rect2:
	var full := Rect2(0,0,Grid.COLS,Grid.ROWS)
	if host.reveal_all or host.game.explored.is_empty(): return full
	var low := Vector2(INF,INF); var high := Vector2(-INF,-INF)
	for key in host.game.explored[0]:
		var parts := str(key).split(":")
		if parts.size() != 2: continue
		var cell := Vector2(int(parts[0]),int(parts[1]))
		low = low.min(cell); high = high.max(cell)
	for city in host.game.get("cities",[]):
		if int(city.team) == 0:
			low = low.min(Vector2(city.c,city.r)); high = high.max(Vector2(city.c,city.r))
	if low.x == INF: return full
	var center := (low+high+Vector2.ONE)*0.5
	var side := clampf(maxf(high.x-low.x,high.y-low.y)+1.0+8.0,MIN_VIEW_CELLS,maxf(Grid.COLS,Grid.ROWS))
	var extent := Vector2(side,side*float(Grid.ROWS)/float(Grid.COLS)) if Grid.COLS >= Grid.ROWS else Vector2(side*float(Grid.COLS)/float(Grid.ROWS),side)
	extent = extent.max(Vector2(side,side)).min(full.size)
	var origin := (center-extent*0.5).clamp(Vector2.ZERO,full.size-extent)
	return Rect2(origin,extent)

## Ruudu (c, r) keskpunkt minikaardi pikslites.
func to_map(c: float, r: float) -> Vector2:
	return (Vector2(c+0.5,r+0.5)-view.position)/view.size*size

func draw_circle_clipped_line(a: Vector2,b: Vector2,color: Color,width:=1.0) -> void:
	var p:=a/size-Vector2(0.5,0.5)
	var direction: Vector2=(b-a)/size
	var aa:=direction.length_squared()
	if aa<0.0000001:return
	var bb:=2.0*p.dot(direction)
	var cc:=p.length_squared()-0.25
	var discriminant:=bb*bb-4.0*aa*cc
	if discriminant<0:return
	var root:=sqrt(discriminant)
	var start:=maxf(0.0,(-bb-root)/(2.0*aa))
	var finish:=minf(1.0,(-bb+root)/(2.0*aa))
	if start<=finish:draw_line(a.lerp(b,start),a.lerp(b,finish),color,width)

func _draw() -> void:
	if not drawn or host == null: return
	if host.detail_mode and host.build_placement_mode and is_instance_valid(host.game_hud):
		var overlay=host.game_hud.resource_overlay
		if is_instance_valid(overlay) and not overlay.survey.kind.is_empty():
			overlay.survey.draw_map(self,host.camera_target)
			return
	for edge in host.game.get("worldRoads",{}):
		var parts:=str(edge).split(":")
		if parts.size()!=2:continue
		var a:=int(parts[0]);var b:=int(parts[1])
		var from:={"c":a%Grid.COLS,"r":floori(float(a)/Grid.COLS)};var to:={"c":b%Grid.COLS,"r":floori(float(b)/Grid.COLS)}
		if not host.reveal_all and (not host.game.explored[0].has(str(from.c)+":"+str(from.r)) or not host.game.explored[0].has(str(to.c)+":"+str(to.r))):continue
		var level:=Roads.road_level(Roads.road_strength(host.game,from,to,float(host.game.get("time",0))))
		if level<=0:continue
		var p:=to_map(float(from.c),float(from.r))
		var q:=to_map(float(to.c),float(to.r))
		var color:=Color(["a57941","bc995f","dac18c","eadbc1"][level-1])
		if circular:draw_circle_clipped_line(p,q,color)
		else:draw_line(p,q,color,1.0)
	for edge in host.game.get("railEdges",{}):
		var parts:=str(edge).split(":")
		if parts.size()!=2:continue
		var a:=int(parts[0]);var b:=int(parts[1]);var ac:=a%Grid.COLS;var ar:=floori(float(a)/Grid.COLS);var bc:=b%Grid.COLS;var br:=floori(float(b)/Grid.COLS)
		if not host.reveal_all and (not host.game.explored[0].has(str(ac)+":"+str(ar)) or not host.game.explored[0].has(str(bc)+":"+str(br))):continue
		var p:=to_map(float(ac),float(ar));var q:=to_map(float(bc),float(br))
		if circular:draw_circle_clipped_line(p,q,Color("36424a"))
		else:draw_line(p,q,Color("36424a"),1.0)
	for landmark in host.game.get("landmarks",[]):
		var key:=str(int(landmark.c))+":"+str(int(landmark.r))
		if not host.reveal_all and not host.game.explored[0].has(key):continue
		var p:=to_map(float(landmark.c),float(landmark.r))
		var color:=Color("9e997f") if landmark.get("claimedBy")!=null else Color("ebc16a") if landmark.kind=="village" else Color("c0a4df")
		if circular and (p/size-Vector2(0.5,0.5)).length()>0.48:continue
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-4.2),p+Vector2(4.2,0),p+Vector2(0,4.2),p+Vector2(-4.2,0)]),Color(.09,.06,.03,.8))
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-2.8),p+Vector2(2.8,0),p+Vector2(0,2.8),p+Vector2(-2.8,0)]),color)
	for city in host.game.get("cities",[]):
		var key: String = str(int(city.c))+":"+str(int(city.r))
		if int(city.team)!=0 and not host.reveal_all and not host.game.explored[0].has(key): continue
		var p := to_map(float(city.c),float(city.r))
		if circular and (p/size-Vector2(0.5,0.5)).length()>0.48:continue
		var own:=int(city.team)==0
		draw_circle(p,5.6 if own else 4.8,Color("2b1504"),true,-1.0,true);draw_circle(p,4.6 if own else 3.8,Color("f3c05a") if own else Color("e9dcc0"),true,-1.0,true)
		draw_circle(p,3.0 if own else 2.6,preload("res://scripts/match_setup.gd").tint(int(city.team)).darkened(.12),true,-1.0,true)
	for person in host.game.get("settlers",[]):
		if int(person.team)!=0 or person.get("embarked")!=null: continue
		var p := to_map(float(person.c),float(person.r))
		if not circular or (p/size-Vector2(0.5,0.5)).length()<=0.48:draw_circle(p,3.4,Color("2b1504"),true,-1.0,true);draw_circle(p,2.4,Color("ffe875"),true,-1.0,true)
	if host.selected.x>=0 and host.selected.y>=0:
		var chosen:=to_map(float(host.selected.x),float(host.selected.y))
		if not circular or (chosen/size-Vector2(0.5,0.5)).length()<=0.47:draw_arc(chosen,7.4,0,TAU,24,Color(.12,.06,.01,.7),3.0,true);draw_arc(chosen,7.4,0,TAU,24,Color("ffe6a4"),1.5,true)
	if not host.detail_mode:
		var viewport_size: Vector2 = get_viewport_rect().size
		var center:=to_map((host.camera_target.x/(Grid.COLS*host.CELL_SIZE)+0.5)*Grid.COLS-0.5,(host.camera_target.z/(Grid.ROWS*host.CELL_SIZE)+0.5)*Grid.ROWS-0.5)
		# The web minimap intentionally shows a small rectangular overview,
		# rather than the trapezoid of the perspective camera frustum.
		var source_factor:=0.55/(2.0*tan(deg_to_rad(host.camera.fov/2.0))*Vector3(0.1,0.76,0.7).length())
		var view_area:=Vector2(host.zoom*viewport_size.x/maxf(1.0,viewport_size.y)/(Grid.COLS*host.CELL_SIZE)*Grid.COLS/view.size.x*size.x,host.zoom/(Grid.ROWS*host.CELL_SIZE)*Grid.ROWS/view.size.y*size.y)*source_factor
		var view_rect:=Rect2(center-view_area/2,view_area).intersection(Rect2(Vector2.ZERO,size))
		if view_rect.has_area():
			if circular:
				var a:=view_rect.position;var b:=a+Vector2(view_rect.size.x,0);var c:=view_rect.end;var d:=a+Vector2(0,view_rect.size.y)
				for pass_:Array in [[Color(.05,.07,.09,.55),3.2],[Color("fff4d2"),1.4]]:
					for edge in [[a,b],[b,c],[c,d],[d,a]]:draw_circle_clipped_line(edge[0],edge[1],pass_[0],pass_[1])
			else:draw_rect(view_rect,Color("d9eee1"),false,1.0)
	if not circular:draw_rect(Rect2(Vector2.ZERO,size),Color("ddd4a2"),false,2.0)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	if circular and (event.position/size-Vector2(0.5,0.5)).length()>0.5:return
	if host.detail_mode and host.build_placement_mode and is_instance_valid(host.game_hud):
		var overlay=host.game_hud.resource_overlay
		if is_instance_valid(overlay) and not overlay.survey.kind.is_empty():
			accept_event()
			var mark:Dictionary=overlay.survey.pick(size,event.position)
			if mark.is_empty():return
			var point:Vector2=mark.point
			if mark.tile==overlay.survey.center:
				host.camera_target=Vector3(point.x,0.,point.y)
				host.update_camera()
			else:
				host.focus_build_site({"x":point.x,"z":point.y},false)
			return
	if host.battle_view!=null and host.game.battle.get("result")==null:
		host.update_status("Finish the battle or retreat before moving to the world map.");accept_event();return
	var c := clampi(floori(view.position.x+event.position.x/maxf(size.x,1.0)*view.size.x),0,Grid.COLS-1)
	var r := clampi(floori(view.position.y+event.position.y/maxf(size.y,1.0)*view.size.y),0,Grid.ROWS-1)
	if host.detail_mode: host.toggle_detail()
	host.selected=Vector2i(c,r)
	host.camera_target = host.cell_position(host.selected)+Vector3(host.CELL_SIZE/2,0,host.CELL_SIZE/2)
	host.world_camera_target=host.camera_target
	host.update_camera()
	host.show_tile_info(host.selected)
	accept_event()
