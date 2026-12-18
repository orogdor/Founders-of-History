extends RefCounted
## Both map views use the same seven pairs of meshes and the shipment's actual load.
const Setup = preload("res://scripts/match_setup.gd")
const Paint = preload("res://scripts/merchant_paint.gdshader")
const Steam = preload("res://scripts/period_vapor.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const River = preload("res://scripts/world_rivers.gd")
const Naval = preload("res://scripts/naval_rules.gd")
const Ports = preload("res://scripts/port_operations.gd")
const SCALE_XZ := Vector2(4.5,3.9)
const SHIP_LENGTH := [5.4,11.8,15.2,17.4,20.8,25.0,31.0]
const ROAD_SCALE := [.38,.289,.27,.273,.227,.221,.187]
const WAKE_WIDTH := [4.1,6.1,7.2,6.7,6.9,5.9,5.6]
static var wake_mesh:PlaneMesh
static var models := {}
static var paints := {}

static func add_wake(vehicle:Node3D,era:int)->void:
	if wake_mesh==null:
		var foam:=ShaderMaterial.new()
		foam.shader=preload("res://scripts/merchant_wake.gdshader")
		foam.render_priority=1
		wake_mesh=PlaneMesh.new()
		wake_mesh.size=Vector2(1.,16.)
		wake_mesh.material=foam
	var wake:=MeshInstance3D.new()
	wake.name="Wake"
	wake.mesh=wake_mesh
	wake.scale.x=WAKE_WIDTH[era]
	wake.position.z=-3.4
	wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.visibility_range_end=120.
	wake.visibility_range_end_margin=12.
	wake.visible=false
	vehicle.add_child(wake)

static func make(sea:bool, era:int, team:int, world:bool) -> Node3D:
	era = clampi(era,0,6)
	var key := ("sea_" if sea else "road_") + str(era)
	if not models.has(key):
		models[key] = load("res://assets/merchant_fleet/"+key+".scn")
	var vehicle:Node3D = models[key].instantiate()
	var tint := Setup.tint(team)
	if not paints.has(tint):
		var paint := ShaderMaterial.new()
		paint.shader = Paint
		paint.set_shader_parameter("heraldry",tint)
		paint.set_shader_parameter("stroke_map",preload("res://assets/painted/wood.webp"))
		paints[tint] = paint
	var axles := []
	for mesh:MeshInstance3D in vehicle.get_children():
		mesh.material_override = paints[tint]
		if mesh.name.begins_with("Axle"):
			axles.append(mesh)
	vehicle.set_meta("axles",axles)
	vehicle.set_meta("model_key",key)
	if sea:
		vehicle.scale = Vector3.ONE*(.121 if world else SHIP_LENGTH[era]*.1)
		if not world:add_wake(vehicle,era)
	elif world:
		vehicle.scale = Vector3.ONE*ROAD_SCALE[era]
	if era==5 and not world:
		Steam.add(vehicle,Vector3(0,2.77,-.63) if sea else Vector3(0,2.94,2.524),Vector2(.94,1.76),"steam",team)
	return vehicle

static func update(vehicle:Node3D, goods:Dictionary, time:float, metres:float, sea:bool, moving:=false) -> void:
	var laden := false
	for good in goods:
		if float(goods[good])>.0001:
			laden = true
			break
	vehicle.get_node("Load").visible = laden
	if sea:
		vehicle.rotation.z = .029*sin(time*1.63)
		vehicle.position.y = vehicle.scale.y*(.03*sin(time*1.32)+(.0 if laden else .036))
		var wake:MeshInstance3D=vehicle.get_node_or_null("Wake")
		if wake!=null:
			wake.visible=moving
			# Keep foam on the surface as the hull rises and rolls.
			wake.rotation.z=-vehicle.rotation.z
			wake.position.y=(.045-vehicle.position.y)/vehicle.scale.y
	elif metres>0.:
		for axle:Node3D in vehicle.get_meta("axles"):
			axle.rotation.x = fposmod(axle.rotation.x+metres/axle.position.y,TAU)

# Sample the same cached channel that draws the river, including upstream trips.
# The result is in atlas coordinates so it can also position the world marker.
static func channel(host:Node,cargo:Dictionary) -> Dictionary:
	if cargo.get("path",[]).is_empty() or not "world_river_graph" in host or host.world_river_graph.is_empty():
		return {}
	var current := Vector2i(int(cargo.c),int(cargo.r))
	var target := Vector2i(int(cargo.path[0].c),int(cargo.path[0].r))
	for tile in [current,target]:
		if tile.x<0 or tile.x>=Grid.COLS or tile.y<0 or tile.y*Grid.COLS+tile.x>=host.grid.size():
			return {}
	var here:Dictionary = host.grid[current.y*Grid.COLS+current.x]
	var there:Dictionary = host.grid[target.y*Grid.COLS+target.x]
	var upstream := false
	var source := here
	if not Naval.flows_to(here,target):
		if Naval.flows_to(there,current):
			upstream = true
			source = there
		else:
			return {}
	var samples := River.sample(host.grid,host.world_height_samples,source,host.world_river_graph,12)
	if samples.size()<2:
		return {}
	var fraction := progress(cargo)
	var offset := (1.-fraction if upstream else fraction)*(samples.size()-1)
	var i := mini(samples.size()-2,floori(offset))
	var a:Dictionary = samples[i]
	var b:Dictionary = samples[i+1]
	var start := Vector2(a.x,a.z)
	var delta := Vector2(b.x,b.z)-start
	return {"point":start+delta*(offset-i),"width":lerpf(a.width,b.width,offset-i),"direction":-delta if upstream else delta}

# Render at a real berth while unloading, including a district's dock.
static func berth(state:Dictionary, cargo:Dictionary, center:Vector2i, era:int, leg:int) -> Dictionary:
	if leg<0 or leg>=cargo.get("legs",[]).size():
		return {}
	era=clampi(era,0,6)
	var destination:Dictionary = cargo.legs[leg].get("stop",{})
	if not destination.get("port",false):
		return {}
	for city:Dictionary in state.get("cities",[]):
		if city.id!=destination.cityId:
			continue
		var dock := Ports.at(city,destination)
		if dock.is_empty() or not dock.has("shoreAngle"):
			return {}
		var yaw := float(dock.shoreAngle)
		var inland := Vector2(sin(yaw),cos(yaw))
		var tile := Vector2(int(destination.c)-center.x,int(destination.r)-center.y)
		var pos := tile*Vector2(225,195) + Vector2(dock.get("x",0.),dock.get("z",0.))
		pos -= inland*(5.6+float(SHIP_LENGTH[era])*.174)
		if dock.get("unloadId",cargo.id)!=cargo.id or cargo.get("portStage","")=="storage":
			var rank:=maxi(1,int(cargo.get("berthRank",1)))
			var spacing:=float(SHIP_LENGTH[era])+2.
			var side:=Vector2(inland.y,-inland.x)
			pos+=side*spacing*ceili(rank*.5)*(1. if rank%2 else -1.)
			pos-=inland*minf(8.,spacing*.45)
		return {"point":pos,"heading":yaw+PI*.5}
	return {}

static func progress(cargo:Dictionary) -> float:
	if cargo.get("blocked",false) or float(cargo.get("restLeft",0.))>0.:
		return 0.
	return clampf(float(cargo.get("travelClock",0.))/maxf(.001,float(cargo.get("travelDuration",1.5))),0.,1.)

static func detail_route(host:Node,cargo:Dictionary,center:Vector2i,era:int) -> Dictionary:
	var origin := Grid.center(center.x,center.y)
	var reach := channel(host,cargo)
	if not reach.is_empty() and is_instance_valid(host.world_vegetation):
		var direction:Vector2 = reach.direction*SCALE_XZ
		return {"point":(reach.point-origin)*SCALE_XZ,"heading":atan2(direction.x,direction.y),
			"water_y":host.world_vegetation.stream_level(reach.point,reach.width)}
	# Enter and leave by the actual pier. The cargo's tile is the town centre,
	# which can be a long way inland, even for an island settlement.
	var leg := int(cargo.get("leg",-1))
	if leg<0 or leg>=cargo.get("legs",[]).size():
		return {}
	var path:Array = cargo.get("path",[])
	var leaving:bool = leg>0 and not path.is_empty() and path.size()==cargo.legs[leg].get("path",[]).size()
	if not leaving and path.size()>1:
		return {}
	var stop := berth(host.game,cargo,center,era,leg-1 if leaving else leg)
	if stop.is_empty():
		return {}
	if not path.is_empty():
		var other:Dictionary = path[0] if leaving else cargo
		var point := (Grid.center(int(other.c),int(other.r))-origin)*SCALE_XZ
		var direction:Vector2 = (point-stop.point)*(1. if leaving else -1.)
		stop.point=stop.point.lerp(point,progress(cargo) if leaving else 1.-progress(cargo))
		stop.heading=atan2(direction.x,direction.y)
	if host.detail_rendered_height(stop.point.x,stop.point.y)<-.05:
		stop.water_y=0.
	elif "detail_root" in host and is_instance_valid(host.detail_root) and is_instance_valid(host.world_vegetation):
		# A river dock can sit above sea level. Project onto its wet channel.
		var nearest := 36.*36.
		var bank:Vector2 = stop.point
		for segment:Array in host.detail_root.river_segments:
			var p := Geometry2D.get_closest_point_to_segment(bank,segment[0],segment[1])
			var d := p.distance_squared_to(bank)
			if d<nearest:
				nearest=d
				stop.point=p
				stop.width=(segment[2]+segment[3])/8.4
		if stop.has("width"):
			stop.water_y=host.world_vegetation.stream_level(origin+stop.point/SCALE_XZ,stop.width)
	return stop
