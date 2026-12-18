extends Control

const Grid = preload("res://scripts/campaign_grid.gd")
const Roads = preload("res://scripts/world_roads.gd")
const Geography = preload("res://scripts/world_geography.gd")
var host: Node
var circular := false
var map_texture: ImageTexture
var base_image: Image
var base_seed = null
var fog_stamp := ""
var refresh_clock := 0.0
var last_drawing: Array = []
## Nähtav ala ruutudes. Minikaart suumib avastatud alale, et väike
## alguspiirkond poleks tühjal kaardil vaid üks täpp.
var view := Rect2(0,0,1,1)
const MIN_VIEW_CELLS := 28.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tooltip_text = "Click to move the world map view"

func _process(delta: float) -> void:
	if host == null or host.game.is_empty() or host.grid.size() != Grid.COLS*Grid.ROWS: return
	refresh_clock += delta
	if refresh_clock >= 0.75 or map_texture == null:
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
	var drawing := [map_texture, markers, host.game.get("visionRevision",0), host.reveal_all, host.selected,
		host.detail_mode, host.camera_target, host.zoom, host.camera.fov, size, get_viewport_rect().size,
		Grid.COLS, Grid.ROWS, circular, view, preload("res://scripts/match_setup.gd").colors.duplicate()]
	if drawing != last_drawing:
		last_drawing = drawing
		queue_redraw()

func refresh_map() -> void:
	var seed = host.game.get("seed",0)
	if base_image == null or base_seed != seed:
		base_seed = seed
		base_image = Image.create(Grid.COLS*2,Grid.ROWS*2,false,Image.FORMAT_RGBA8)
		for r in Grid.ROWS:
			for c in Grid.COLS:
				var index: int = r*Grid.COLS+c
				var cell: Dictionary=host.grid[index]
				var color:=Color("2a697b") if not cell.land else Color("7ba5ad" if cell.get("bridge",false) else "d49859" if cell.get("floodedFord",false) and not cell.get("bridge",false) else "6ea4be" if cell.get("ford",false) else "5490ad") if cell.get("river",false) else Color("65804f") if cell.get("biome","")=="forest" else Color("b0ac91") if cell.get("biome","")=="hills" else Color("a6b577")
				if host.game.get("landscapeVersion",0)>0:
					if not cell.land:
						if host.game.get("landscapeVersion",0)>=2:
							color=preload("res://scripts/match_setup.gd").ocean_color(cell.h,host.latitudes[index])
						else:
							color=preload("res://scripts/match_setup.gd").polar_water(color,r,Grid.ROWS)
					elif not cell.get("river",false):
						var biome: String=host.visual_biome(index)
						if biome in ["desert","snow","snow_mountain","mountain","mesa"]:
							color=Color("dfded5") if biome.begins_with("snow") else host.terrain_color(index)
				base_image.fill_rect(Rect2i(c*2,r*2,2,2),color)
				if not cell.land and cell.get("deposits",{}).get("fish",false) and Geography.noise(c*17,r*19,int(seed))>0.80:
					base_image.set_pixel(c*2+1,r*2+1,Color("8dd3ce") if int(cell.get("fishDepth",0))<=2 else Color("c0c6e4"))
		fog_stamp = ""
	var stamp: String = str(seed)+":"+str(host.game.get("visionRevision",0))+":"+str(host.reveal_all)+":"+host.territory_stamp
	if stamp == fog_stamp and map_texture != null: return
	fog_stamp = stamp
	view = explored_view()
	var image: Image = Image.create_from_data(Grid.COLS*2,Grid.ROWS*2,false,Image.FORMAT_RGBA8,base_image.get_data())
	if not host.reveal_all:
		var explored: Dictionary = host.game.explored[0]
		for r in Grid.ROWS:
			for c in Grid.COLS:
				if not explored.has(str(c)+":"+str(r)):
					image.fill_rect(Rect2i(c*2,r*2,2,2),Color("c9b68f"))
					if Geography.noise(c*9+4,r*7+8,int(seed))>=0.985:
						var ink:=Color("c9b68f").lerp(Color("614d2a"),0.25)
						var cell: Dictionary=host.grid[r*Grid.COLS+c]
						if not cell.land:
							image.set_pixel(c*2,r*2+1,ink);image.set_pixel(c*2+1,r*2+1,ink)
						elif cell.mountain:
							image.set_pixel(c*2,r*2+1,ink);image.set_pixel(c*2+1,r*2,ink)
						else:image.set_pixel(c*2+1,r*2+1,ink)
	var owned: Dictionary=host.territory_allocation.get("national",{})
	var urban: Dictionary=host.territory_allocation.get("urban",{})
	for key in owned:
		if not host.reveal_all and not host.game.explored[0].has(key):continue
		var city: Dictionary=owned[key];var team:=int(city.team)
		var county: bool=not urban.get(str(int(city.id)),{}).has(key)

		var parts:=str(key).split(":")
		image.fill_rect(Rect2i(int(parts[0])*2,int(parts[1])*2,2,2),preload("res://scripts/match_setup.gd").tint(team).lightened(0.22 if county else 0.0))
	map_texture = ImageTexture.create_from_image(image)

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

func draw_circle_clipped_line(a: Vector2,b: Vector2,color: Color) -> void:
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
	if start<=finish:draw_line(a.lerp(b,start),a.lerp(b,finish),color,1.0)
func _draw() -> void:
	if map_texture == null or host == null: return
	if circular:
		var points:=PackedVector2Array();var uvs:=PackedVector2Array();var colors:=PackedColorArray()
		for i in 64:
			var angle:=TAU*float(i)/64.0
			var uv:=Vector2(0.5+0.5*cos(angle),0.5+0.5*sin(angle))
			points.append(uv*size);uvs.append((view.position+uv*view.size)/Vector2(Grid.COLS,Grid.ROWS));colors.append(Color.WHITE)
		draw_polygon(points,colors,uvs,map_texture)
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color("151d1d"),true)
		draw_texture_rect_region(map_texture,Rect2(Vector2.ZERO,size),Rect2(view.position*2.0,view.size*2.0))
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
		if not circular or (p/size-Vector2(0.5,0.5)).length()<=0.49:draw_circle(p,2.2,color)
	for city in host.game.get("cities",[]):
		var key: String = str(int(city.c))+":"+str(int(city.r))
		if int(city.team)!=0 and not host.reveal_all and not host.game.explored[0].has(key): continue
		var p := to_map(float(city.c),float(city.r))
		if not circular or (p/size-Vector2(0.5,0.5)).length()<=0.49:draw_circle(p,3.0,preload("res://scripts/match_setup.gd").tint(int(city.team)))
	for person in host.game.get("settlers",[]):
		if int(person.team)!=0 or person.get("embarked")!=null: continue
		var p := to_map(float(person.c),float(person.r))
		if not circular or (p/size-Vector2(0.5,0.5)).length()<=0.49:draw_circle(p,2.0,Color("ffe875"))
	if host.selected.x>=0 and host.selected.y>=0:
		var chosen:=to_map(float(host.selected.x),float(host.selected.y))
		if not circular or (chosen/size-Vector2(0.5,0.5)).length()<=0.48:draw_rect(Rect2(chosen-Vector2(2,2),Vector2(4,4)),Color("f4d488"),false,1.0)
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
				for edge in [[a,b],[b,c],[c,d],[d,a]]:draw_circle_clipped_line(edge[0],edge[1],Color("d9eee1"))
			else:draw_rect(view_rect,Color("d9eee1"),false,1.0)
	if not circular:draw_rect(Rect2(Vector2.ZERO,size),Color("ddd4a2"),false,2.0)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	if circular and (event.position/size-Vector2(0.5,0.5)).length()>0.5:return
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
