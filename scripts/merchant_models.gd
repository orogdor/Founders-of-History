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
	vehicle.set_meta("wake_width",WAKE_WIDTH[era])
	wake.scale.x=WAKE_WIDTH[era]
	wake.position.z=-3.4
	wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.visibility_range_end=120.
	wake.visibility_range_end_margin=12.
	wake.visible=false
	vehicle.add_child(wake)

static func make(sea:bool, era:int, team:int, world:bool, fleet_kind:="" ) -> Node3D:
	era = clampi(era,0,6)
	var key := ("sea_" if sea else "road_") + str(era)
	if not fleet_kind.is_empty():key=fleet_kind+"_"+str(era)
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
	vehicle.set_meta("overview",world)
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

# A vessel shortens sail on its last approach. Reconstruct the animation from
# the shipment clock so reopening a tile or a save produces the same pose.
static func sail_drive(cargo:Dictionary,moving:bool)->float:
	if not moving:return 0.
	var leg:=int(cargo.get("leg",-1))
	if leg<0 or leg>=cargo.get("legs",[]).size():return 1.
	var left:int=cargo.get("path",[]).size()
	var total:int=cargo.legs[leg].get("path",[]).size()
	var phase:=progress(cargo)
	var raising:=smoothstep(0.,.86,phase) if left==total else 1.
	var lowering:=1.-smoothstep(.10,.99,phase) if left==1 else 1.
	return minf(raising,lowering)

static func update(vehicle:Node3D, goods:Dictionary, time:float, metres:float, sea:bool, moving:=false, cargo:Dictionary={}) -> void:
	var load_mesh:MeshInstance3D=vehicle.get_node_or_null("Load")
	var body:MeshInstance3D=vehicle.get_node("Body")
	var fraction:=Ports.remaining_fraction(cargo,goods) if load_mesh!=null else 1.
	if load_mesh!=null:load_mesh.visible=fraction>0.
	if sea:
		var drive:=sail_drive(cargo,moving)
		var t:=time+fposmod(float(cargo.get("id",0))*2.39996,TAU)
		var rig:=Vector4(t,drive,fraction,sqrt(drive))
		body.set_instance_shader_parameter("rig",rig)
		if load_mesh!=null:load_mesh.set_instance_shader_parameter("rig",rig)
		var swell:=.42+.58*drive
		vehicle.rotation.z=.031*sin(t*1.63)*swell
		vehicle.rotation.x=.009*sin(t*1.24+.7)*swell
		vehicle.position.y=vehicle.scale.y*(.033*sin(t*1.32)*swell+.065*(1.-fraction))
		var wake:MeshInstance3D=vehicle.get_node_or_null("Wake")
		if wake!=null:
			wake.visible=moving and drive>.01
			wake.set_instance_shader_parameter("voyage",Vector2(t,drive))
			# Keep the entire wake on the surface as the hull rises and rolls.
			var level:=vehicle.basis.inverse()
			wake.basis=level*Basis.from_scale(Vector3(float(vehicle.get_meta("wake_width")),1.,1.)*vehicle.scale)
			wake.position=level*Vector3(0.,.045-vehicle.position.y,-3.4*vehicle.scale.z)
		return
	var axles:Array=vehicle.get_meta("axles")
	if metres>0.:
		for axle:Node3D in axles:
			axle.rotation.x=fposmod(axle.rotation.x+metres/axle.position.y,TAU)
	# Body and load ride on the suspension, with the wheels on their axles.
	if not axles.is_empty() and not vehicle.get_meta("overview",false):
		var angle:float=axles[0].rotation.x
		var amount:=.012 if moving and metres>0. else 0.
		var pitch:=amount*.52*sin(2.*angle+.7)
		var bump:=amount*(sin(3.*angle)+.36*cos(5.*angle))
		for part in [body,load_mesh]:
			part.rotation.x=pitch
			part.position.y=bump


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
		var leaving:=leg<int(cargo.get("leg",leg))
		var active_berth:Dictionary={"assignedBerth":cargo.lastPier} if leaving and cargo.has("lastPier") else cargo
		var dock := Ports.at(city,destination,active_berth)
		if dock.is_empty() or not dock.has("shoreAngle"):
			return {}
		var yaw := float(dock.shoreAngle)
		var inland := Vector2(sin(yaw),cos(yaw))
		var tile := Vector2(int(destination.c)-center.x,int(destination.r)-center.y)
		var pos := tile*Vector2(225,195) + Vector2(dock.get("x",0.),dock.get("z",0.))
		var offshore:=5.6+float(SHIP_LENGTH[era])*.174
		var waiting:bool=not leaving and (cargo.get("portStage","") in ["storage","queue","missing"] or dock.get("unloadId",cargo.id)!=cargo.id)
		if dock.has("approach"):
			var drift:float=dock.approach.drift
			if waiting:
				# Reserve a different anchorage for each waiting hull. The order
				# is stable across save/load and independent of the scene tree.
				var slot:=0
				for other:Dictionary in state.get("shipments",[]):
					if other.id>=cargo.id or other.get("portStage","") not in ["storage","queue","missing"]:continue
					var idx:=int(other.get("leg",-1))
					if idx<0 or idx>=other.get("legs",[]).size():continue
					var dest:Dictionary=other.legs[idx].get("stop",{})
					if dest.get("cityId",-1)==city.id and dest.get("c",-1)==destination.c and dest.get("r",-1)==destination.r:slot+=1
				var side:=Vector2(inland.y,-inland.x)
				var edge:float=dock.get("moleSide",-1)
				var anchor:=Ports.Channel.lane_point(pos,yaw,drift,Ports.Channel.MOUTH+11.+slot*12.)
				# Keep the approach clear for the next arrival.
				anchor+=side*edge*(9.+float(SHIP_LENGTH[era])*.5)
				return {"point":anchor,"heading":yaw+PI*.5}
			var length:float=SHIP_LENGTH[era]
			# Deep modern hulls lie bow-to, as do ships in an older harbor
			# which has outgrown the spacing of its original wooden piers.
			if dock.type=="quay":
				# Always broadside: that is what the long front is for.
				var beside:float=3.4+length*.174-.1
				return {"point":Ports.Channel.lane_point(pos,yaw,drift,beside),"heading":yaw+PI*.5,"origin":pos,"yaw":yaw,
					"drift":drift,"offshore":beside,"bowTo":false,"length":length}
			var bow_to:=length>=24. or absf(drift)>6.
			if not bow_to:
				for neighbor:Dictionary in Ports.context_at(city,destination).economy.buildings:
					if neighbor.type!="dock" or is_same(neighbor,dock) or not Ports.active(neighbor):continue
					var near:=Vector2(neighbor.x-dock.x,neighbor.z-dock.z)
					if near.length()<length+1.:bow_to=true;break
			if bow_to:offshore=6.4+length*.5
			var moored:=Ports.Channel.lane_point(pos,yaw,drift,offshore)
			return {"point":moored,"heading":yaw if bow_to else yaw+PI*.5,"origin":pos,"yaw":yaw,
				"drift":drift,"offshore":offshore,"bowTo":bow_to,"length":length}
		if dock.type=="quay":offshore=3.4+float(SHIP_LENGTH[era])*.174-.1
		pos -= inland*offshore
		if waiting:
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

# Detail movement eases into a berth without extending the economic travel
# clock. At the outer end of the approach the velocity matches open water.
static func approach(stop:Dictionary,point:Vector2,phase:float,leaving:bool)->void:
	var away:=phase if leaving else 1.-phase
	if stop.has("drift"):
		Ports.Channel.maneuver(stop,point,away,leaving)
		return
	var direction:Vector2=(point-stop.point)*(1. if leaving else -1.)
	stop.point=stop.point.lerp(point,away*away*(2.-away))
	if not direction.is_zero_approx():
		stop.heading=lerp_angle(stop.heading,atan2(direction.x,direction.y),smoothstep(0.,.42,away))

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
		approach(stop,point,progress(cargo),leaving)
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
