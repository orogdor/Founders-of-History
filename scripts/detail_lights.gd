extends Node3D

const Terrain=preload("res://scripts/detail_terrain.gd")
const LocalNav=preload("res://scripts/local_navigation.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const PlanCollision=preload("res://scripts/house_plan_collision.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Fits=preload("res://data/building_fits.json")
const Rules=preload("res://data/build_rules.json")
const Districts=preload("res://scripts/district_context.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Culture = preload("res://scripts/city_culture.gd")
const SceneLight = preload("res://scripts/scene_light.gd")
const NIGHT_TINTS:=["ffab50","ffba75","ffce8c","ef9e5c","ffd099","f6d6ac","d1e6f7"]
const DOORS:={"house":[3.5,[1.25]],"hall":[4.5,[-2.05,2.05]],"market":[3.4,[-1.9,1.9]],"theater":[4.1,[-1.8,1.8]],"tavern":[3.1,[-1.55,1.55]],"barracks":[3.8,[-1.8,1.8]],"warehouse":[3.2,[-1.7,1.7]],"farm":[3.4,[1.45]],"lumber":[3.2,[1.45]],"quarry":[3.4,[1.45]],"mason":[3.1,[1.35]],"pottery_kiln":[3.0,[1.25]],"workshop":[3.2,[1.5]],"watchtower":[3.0,[1.35]],"stonetower":[3.1,[1.5]],"woodgate":[1.4,[-2.35,2.35]],"gatehouse":[1.5,[-2.55,2.55]],"harbor":[3.1,[1.3]],"port":[3.1,[1.4]],"library":[3.2,[-1.5,1.5]],"school":[3.1,[1.4]],"study":[3.0,[1.3]],"blacksmith":[3.0,[1.4]],"baker":[3.0,[1.3]],"mill":[3.0,[1.4]]}
var host: Node
var city_id:=0
var tile:=Vector2i.ZERO
var heights: Array=[]
var visual_heights:=PackedVector4Array()
var rivers: Array=[]
var stamp: String=""
var lights: Array=[]
var update_clock:=0.0
var was_dark:=false
var fixtures: Array[Dictionary]=[]
var windows: Array[Dictionary]=[]
var occupied: Dictionary={}
var performing_doors: Dictionary={}
var window_material: StandardMaterial3D
# Reuse a short camera-local pool instead of adding a renderer light for each
# house. Only the closest hearth may cast a shadow in the walk-through.
const MAX_INTERIOR_LIGHTS:=4
## Real lamps in one town. Every other fixture still draws its flame and its pool on the ground.
const MAX_LAMPS:=12
const INTERIOR_LIGHT_DISTANCE:=26.0
var interior_sources:Array[Dictionary]=[]
var interior_pool:Array[OmniLight3D]=[]
var interior_clock:=0.22
static var glow_texture: ImageTexture

static func glow() -> ImageTexture:
	if glow_texture!=null:return glow_texture
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d:=Vector2((x+0.5)/32.0-1.0,(y+0.5)/32.0-1.0).length()
			var a:=pow(clampf(1.0-d,0,1),2.2)
			img.set_pixel(x,y,Color(1.0,1.0,1.0,a))
	glow_texture=ImageTexture.create_from_image(img)
	return glow_texture

static func fixture(age: int) -> String:
	return "electric" if age>=6 else "gas" if age==5 else "lantern" if age==4 else "stone_torch" if age==0 else "torch"

# Choose a solid pier beside the actual front door. A fixed side offset
# could put the lamp inside a folded leaf or directly against a window.
static func domestic_lamp(plan:Dictionary,edge:Dictionary,point:Vector2,axis:Vector2,scale:float,age:int) -> float:
	var preferred := 1.16 if age>=4 else .95
	var spans := Plan.split_wall(edge,plan)
	var safe := []
	var blocked := []
	for span in spans:
		var a:float=(span.a-point).dot(axis)*scale
		var b:float=(span.b-point).dot(axis)*scale
		var extent:=Vector2(minf(a,b),maxf(a,b))
		if span.has("opening"):
			var pad := .27 if span.type=="door" else .23
			blocked.append(extent+Vector2(-pad,pad))
		else:safe.append(extent)
	for length:float in [preferred,preferred+.29,preferred+.51,preferred-.125]:
		for side:float in [1.,-1.]:
			var x:=side*length
			if blocked.any(func(r:Vector2):return x>=r.x and x<=r.y):continue
			if safe.any(func(r:Vector2):return x>=r.x+.075 and x<=r.y-.075):return x
	return preferred

static func period_entry(building: Dictionary, age: int) -> Dictionary:
	var type:=str(building.type)
	var id:=Period.designer_id(type,maxi(age,int(Rules.data.age.get(type,0))))
	var design: Dictionary=building.get("houseDesignV354",{})
	var saved_id:=str(design.get("id",""))
	if saved_id.get_slice("@",0)==type and Fits.data.has(saved_id):
		id=saved_id
	else:
		design=Period.get_plan(id)
	if design.is_empty() or not Fits.data.has(id):
		return {}
	var geometry:=Plan.plan_geometry(design)
	for opening in design.get("openings",[]):
		if opening.get("type","")!="door" or opening.get("group","")!="outer":
			continue
		var point:=Plan.point(opening.point)
		var nearby:=Plan.nearest_wall(point,geometry.walls,20.0)
		if nearby.is_empty() or nearby.edge.group!="outer":
			continue
		var fit: Dictionary=Fits.data[id]
		var normal:=Facade.exterior(nearby.edge,geometry.floors)
		var direction:=Vector2(-normal.y,normal.x)
		var local_point: Vector2=(nearby.point-PlanCollision.origin(design))/Plan.PX_PER_M
		local_point=local_point*Vector2(fit.scale[0],fit.scale[2])+Vector2(fit.offset[0],fit.offset[2])
		if type=="house" and int(building.get("houseUpgradeLevelV218",0))>=1 and not building.get("houseDesignV354",{}).has("lotOrigin"):local_point*=Vector2(1.12,1.10)
		var entry:={"point":local_point,"normal":normal,"axis":direction,"angle":atan2(normal.x,normal.y),"coastYaw":Period.coast_yaw(design) if building.has("shoreAngle") else 0.0}
		if type=="house" and age>0:
			var scale:float=(direction*Vector2(fit.scale[0],fit.scale[2])).length()/Plan.PX_PER_M
			entry.lamp=domestic_lamp(design,nearby.edge,nearby.point,direction,scale,age)
		return entry
	return {}

static func valid_site(sites: Array, point:Vector2) -> bool:
	for site in sites:
		if point.distance_squared_to(Vector2(site.x,site.z))<1.0:
			return false
	return true

static func locations(buildings: Array,use_clearance:=false,age:=0,allowed:=Callable()) -> Array:
	var ranked: Array=[]
	for i in buildings.size():ranked.append({"building":buildings[i],"index":i})
	ranked.sort_custom(func(a,b):
		var pa:=priority(str(a.building.get("type","")));var pb:=priority(str(b.building.get("type","")))
		return pa<pb if pa!=pb else int(a.index)<int(b.index))
	var sites: Array=[]
	for entry in ranked:
		var b: Dictionary=entry.building
		if b.get("virtual",false) or float(b.get("hp",0))<=0 or not b.get("ready",true) or not b.has("x") or not b.has("z"):continue
		var angle:=float(b.get("buildingRotationV228",b.get("wallAngleV175",PI/2 if b.get("wallAxis",false) else 0)))
		if age>0:
			var entryway:=period_entry(b,age)
			if not entryway.is_empty():
				angle+=float(entryway.get("coastYaw",0.0))
				var positions: Array=[-1.0,1.0] if b.type in ["hall","barracks","gatehouse","market","theater","harbor","warehouse"] else [1.0]
				for side in positions:
					var local_point: Vector2=entryway.point+entryway.normal*(0.83 if age>=4 else 0.52)+entryway.axis*float(side)*float(entryway.get("lamp",1.16 if age>=4 else .95))
					var point:=Vector2(float(b.x),float(b.z))+local_point.rotated(-angle)
					if (allowed.is_valid() and not allowed.call(point)) or not valid_site(sites,point):continue
					sites.append({"x":point.x,"z":point.y,"kind":b.type,"doorX":b.x,"doorZ":b.z,"angle":angle+float(entryway.angle),"building":b})
					if sites.size()>=22:return sites
				continue
		if not DOORS.has(b.type):continue
		var door: Array=DOORS[b.type]
		var bounds: Variant=LocalNav.clearance(b) if use_clearance else null
		for dx in door[1]:
			var dz: float=maxf(float(door[0]),float(bounds.rz)+0.6) if bounds!=null else float(door[0])
			var lx: float=signf(float(dx))*minf(maxf(0.9,absf(float(dx))),maxf(0.9,float(bounds.rx)*0.6)) if bounds!=null else float(dx)
			var x:=float(b.x)+lx*cos(angle)+dz*sin(angle);var z:=float(b.z)-lx*sin(angle)+dz*cos(angle)
			if allowed.is_valid() and not allowed.call(Vector2(x,z)):continue
			var too_close:=false
			for site in sites:
				if Vector2(x,z).distance_to(Vector2(site.x,site.z))<1.0:too_close=true;break
			if too_close:continue
			sites.append({"x":x,"z":z,"kind":b.type,"doorX":b.x,"doorZ":b.z,"angle":angle,"building":b})
			if sites.size()>=22:return sites
	return sites

static func priority(kind: String) -> int:
	return -1 if kind in ["market","theater"] else 0 if kind in ["woodgate","gatehouse","hall","market","tavern","inn"] else 1 if kind=="house" else 2

func setup(owner: Node,id: int,at: Vector2i,tile_heights: Array,visual:=PackedVector4Array(),river_segments: Array=[]) -> void:
	host=owner;city_id=id;tile=at;heights=tile_heights;visual_heights=visual;rivers=river_segments

func context(state: Dictionary) -> Dictionary:
	for parent: Dictionary in state.get("cities",[]):
		if int(parent.id)!=city_id:continue
		var local: Variant=Districts.existing(parent,tile)
		if local!=null and (int(local.team)==0 or Campaign.visible_now(state,0,local)):return local
		break
	return {}

func dry_site(point: Vector2) -> bool:
	return Terrain.contains_local(point) and Terrain.visual_rendered_height(heights,visual_heights,point.x,point.y)>0.05 and not Landscape.near_water(point,rivers,0.65)

func _process(delta: float) -> void:
	if host==null:return
	var clock:=float(host.game.get("time",0.0))
	var native_host:=host.has_method("daylight_hour")
	var hour: float=host.daylight_hour() if native_host else fposmod(8.0+clock/60.0,24.0)
	var override_time: bool=native_host and host.graphics_daylight!="dynamic"
	var flicker_time: float=host.elapsed if native_host else clock
	var elevation:=sin((hour-6.0)*PI/12.0)
	var power:=1.0-smoothstep(-0.15,0.12,elevation)
	update_clock+=delta
	var dark:=power>0.0
	if update_clock>=0.65 or stamp.is_empty() or dark!=was_dark:
		was_dark=dark
		update_clock=0.0
		var city:=context(host.game)
		if city.is_empty():
			if not stamp.is_empty():clear_fixtures();stamp=""
			return
		var age:=int(host.game.ages[int(city.team)])
		var detail: Node=get_parent()
		var layout_version:=int(detail.get_meta("street_frontage_revision",0)) if detail.has_method("placed_design") else hash(city.economy.buildings)
		var next:=str(age)+":"+str(layout_version)
		if next!=stamp:
			stamp=next
			rebuild(city.economy.buildings,age)
		if dark or not interior_sources.is_empty():refresh_activity(city,hour,clock,override_time)
		for fixture in fixtures:fixture.activity=activity_at(fixture.building) if dark else 0.0
		for window in windows:window.activity=activity_at(window.building) if dark else 0.0
		for hearth in interior_sources:hearth.activity=activity_at(hearth.building)
	for fixture in fixtures:
		var power_at_door:=power*float(fixture.activity)
		var flame: Node3D=fixture.flame
		flame.visible=power_at_door>0.08
		var pool: MeshInstance3D=fixture.pool
		pool.visible=flame.visible
		if pool.visible:
			var mat: StandardMaterial3D=pool.material_override
			var color:=mat.albedo_color
			# The painted glow has no shadows in it. Where the real flame draws them, it only
			# softens the edge of the light.
			var painted:=.60 if SceneLight.rich() and fixture.light!=null else 1.
			color.a=power_at_door*float(fixture.strength)*painted
			mat.albedo_color=color
		var light: OmniLight3D=fixture.light
		if light!=null:
			light.visible=flame.visible
			var fire:bool=fixture.fire
			var wave:=.045*sin(flicker_time*6.2+float(fixture.phase))+.026*sin(flicker_time*10.47-float(fixture.phase)*.7) if fire else 0.
			light.light_energy=power_at_door*(float(fixture.key_energy)+wave)*SceneLight.flame_gain()
	if window_material!=null:window_material.emission_energy_multiplier=power*1.48
	for window in windows:
		var node: Node3D=window.node
		node.visible=power*float(window.activity)>0.18
	update_interiors(delta,power,flicker_time)

func entry_key(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x),roundi(point.y))

func refresh_activity(city: Dictionary,hour: float,clock: float,override_time: bool) -> void:
	occupied.clear()
	performing_doors.clear()
	var parent: Dictionary=city
	for candidate: Dictionary in host.game.get("cities",[]):
		if int(candidate.id)==city_id:
			parent=candidate
			break
	var life: Dictionary=parent.get("residentLife",{})
	if life.get("homes",[]).is_empty():return
	var offset:=Vector2((tile.x-int(parent.c))*225.0,(tile.y-int(parent.r))*195.0)
	# Active light belongs to the selected, staffed venue, not every door
	# of the same kind. Keep the existing 22-fixture / dynamic-light budgets.
	for value: Dictionary in life.get("cultureGuestsV1",{}).values():
		var center := Residents.Attendance.pos(value.center) - offset
		performing_doors[Vector3i(roundi(center.x),roundi(center.y),1 if value.act=="fair" else 2)]=true
	var now:=floorf((clock+480.0)/1440.0)*1440.0+hour*60.0-480.0 if override_time else clock
	for person: Dictionary in life.get("people",[]):
		var duty:=Residents.routine(person,life,now)
		var goal: Vector2=duty.goal
		var here:=Vector2(float(person.get("x",goal.x)),float(person.get("z",goal.y)))
		if not override_time and here.distance_squared_to(goal)>20.25:continue
		var strength:=1.0 if duty.activity in ["eat","family","work","chat"] else 0.43 if duty.activity=="sleep" else 0.0
		if strength<=0.0:continue
		# Leisure residents stand around the entrance, while households and jobs
		# have exact door coordinates.
		if duty.activity=="chat":
			var id:=int(person.id)
			goal-=Vector2(id%3-1,1+id%2)
		var key:=entry_key(goal-offset)
		occupied[key]=maxf(float(occupied.get(key,0)),strength)

func activity_at(building: Dictionary) -> float:
	if building.get("disabled",false):return 0.0
	var kind:=str(building.type)
	if kind in ["woodgate","gatehouse","hall"]:return 1.0
	if kind in ["market","theater"] and Culture.staffed(building):
		var spot:=Vector3i(roundi(building.x),roundi(building.z),1 if kind=="market" else 2)
		if performing_doors.has(spot):return 1.0
	var door:=LocalNav.door(building)
	var local_activity:=float(occupied.get(entry_key(Vector2(door.x,door.z)),0))
	if kind in ["market","theater","merchant_house","tavern","inn"] and float(building.get("assigned",0))>0.0:
		return maxf(local_activity,0.56)
	return local_activity

func clear_fixtures() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	lights.clear()
	fixtures.clear()
	windows.clear()
	interior_sources.clear()
	interior_pool.clear()
	interior_clock=0.22

func ground_pool(center: Vector2,radius: float,to_local: Transform3D) -> ArrayMesh:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS:=10
	var points:=PackedVector3Array()
	var dry:=PackedByteArray()
	for z in STEPS+1:
		for x in STEPS+1:
			var point:=center+(Vector2(x,z)/STEPS-Vector2.ONE*0.5)*radius*2.0
			var height:=Terrain.visual_rendered_height(heights,visual_heights,point.x,point.y)
			points.append(Vector3(point.x,height+0.105,point.y))
			dry.append(int(Terrain.contains_local(point) and height>0.05 and not Landscape.near_water(point,rivers,0.65)))
	for z in STEPS:
		for x in STEPS:
			var first:=z*(STEPS+1)+x
			var lower:=first+STEPS+1
			for triangle in [[first,first+1,lower],[lower,first+1,lower+1]]:
				if dry[triangle[0]]==0 or dry[triangle[1]]==0 or dry[triangle[2]]==0:continue
				for vertex: int in triangle:
					var point:=points[vertex]
					mesh.set_uv((Vector2(point.x,point.z)-center)/(radius*2.0)+Vector2.ONE*0.5)
					mesh.add_vertex(to_local*point)
	return mesh.commit()

# Prefer the drawn hearth, never outdoor fire or a lamp on the window plane.
static func stone_hearth(plan:Dictionary, geometry:Dictionary)->Vector2:
	for item:Dictionary in plan.get("items",[]):
		if item.get("type","") not in ["fire","norseHearth"]:continue
		var point:=Plan.point(item.point)
		for floor:PackedVector2Array in geometry.floors:
			if Plan.inside(point,floor):return point
	return Vector2.INF

func add_stone_interior(building:Dictionary,raw:Node3D,plan:Dictionary,geometry:Dictionary,tint:Color)->void:
	var hearth:=stone_hearth(plan,geometry)
	if not hearth.is_finite():return
	var at:Vector2=(hearth-PlanCollision.origin(plan))/Plan.PX_PER_M
	var size:=minf(absf(raw.global_basis.x.length()),absf(raw.global_basis.z.length()))
	# Stone furnishings are near the floor. Range scales with the actual
	# house fit, but never reaches another house or floods the street.
	interior_sources.append({"building":building,
		"at":raw.to_global(Vector3(at.x,.60,at.y)),
		"range":clampf(4.0*size,2.4,5.75),
		"tint":tint.lerp(Color("ffcf98"),.28),
		"activity":0.0,
		"phase":fposmod(at.x*14.73+at.y*8.15,TAU)})

func interior_lamp(index:int)->OmniLight3D:
	if index<interior_pool.size():return interior_pool[index]
	var lamp:=OmniLight3D.new()
	lamp.name="StoneAgeInteriorHearth"
	lamp.omni_attenuation=1.48
	lamp.light_specular=.18
	SceneLight.flame(lamp)
	lamp.visible=false
	add_child(lamp,true)
	interior_pool.append(lamp)
	return lamp

func update_interiors(delta:float,night:float,time:float)->void:
	if interior_sources.is_empty():return
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	interior_clock+=delta
	if interior_clock>=.22:
		interior_clock=0.
		var nearest:Array[Dictionary]=[]
		var view:=camera.global_position
		var point:=Vector2(view.x,view.z)
		for hearth:Dictionary in interior_sources:
			var at:Vector3=hearth.at
			var distance:=point.distance_squared_to(Vector2(at.x,at.z))
			if distance>INTERIOR_LIGHT_DISTANCE*INTERIOR_LIGHT_DISTANCE or hearth.building.get("disabled",false):continue
			# Idle hearths give a dim ember at night; active ones illuminate.
			var strength:=maxf(float(hearth.activity),.23*night)
			if strength<.10:continue
			var where:=nearest.size()
			for i in nearest.size():
				if distance<float(nearest[i].distance):
					where=i
					break
			if where>=MAX_INTERIOR_LIGHTS:continue
			nearest.insert(where,{"hearth":hearth,"distance":distance})
			if nearest.size()>MAX_INTERIOR_LIGHTS:nearest.pop_back()
		for i in maxi(nearest.size(),interior_pool.size()):
			if i>=nearest.size():
				interior_pool[i].visible=false
				continue
			var lamp:=interior_lamp(i)
			var hearth:Dictionary=nearest[i].hearth
			lamp.global_position=hearth.at
			lamp.omni_range=float(hearth.range)
			lamp.light_color=hearth.tint
			if not SceneLight.rich():lamp.shadow_enabled=i==0 and float(nearest[i].distance)<100. and absf(view.y-Vector3(hearth.at).y)<4.0
			lamp.set_meta("hearth",hearth)
			lamp.visible=true
	for lamp in interior_pool:
		if not lamp.visible:continue
		var hearth:Dictionary=lamp.get_meta("hearth",{})
		if hearth.is_empty():continue
		var power:=maxf(float(hearth.activity),.23*night)*lerpf(.30,.86,night)
		var phase:=float(hearth.phase)
		var flicker:=1.+.082*sin(time*6.05+phase)+.045*sin(time*11.7-phase*.4)
		lamp.light_energy=power*flicker

func add_windows(buildings: Array,tint: Color) -> void:
	var detail: Node=get_parent()
	if not detail.has_method("placed_design"):return
	window_material=StandardMaterial3D.new()
	window_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	window_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	window_material.albedo_color=tint.darkened(0.10)
	window_material.emission_enabled=true
	window_material.emission=tint
	for i in buildings.size():
		var b: Dictionary=buildings[i]
		if not b.get("ready",false) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		if b.type not in ["house","hall","market","merchant_house","tavern","inn","barracks","warehouse","baker","bakery","smith","library","study","workshop"]:continue
		var model: Node3D=detail.hall_model if b.type=="hall" else detail.building_root.get_node_or_null("Building_"+str(i)) if is_instance_valid(detail.building_root) else null
		if model==null or model.get_child_count()==0:continue
		var plan: Dictionary=detail.placed_design(model,b.get("houseDesignV354",{}))
		if plan.is_empty():continue
		var raw: Node3D=model.get_child(0)
		var geometry:=Plan.plan_geometry(plan)
		var origin:=PlanCollision.origin(plan)
		var era:=Period.age_of(str(plan.get("id","")))
		# Unglazed openings are real gaps, not opaque glowing panes.
		if era==0:
			add_stone_interior(b,raw,plan,geometry,tint)
			continue
		var group:=Node3D.new()
		add_child(group)
		group.global_transform=raw.global_transform
		group.hide()
		for opening: Dictionary in plan.get("openings",[]):
			if opening.get("type","")!="window" or opening.get("group","")!="outer":continue
			var wall:=Plan.nearest_wall(Plan.point(opening.point),geometry.walls,2.1)
			if wall.is_empty() or wall.edge.group!="outer":continue
			var normal:=Facade.exterior(wall.edge,geometry.floors)
			var point: Vector2=(wall.point-origin)/Plan.PX_PER_M+normal*0.022
			var span:=Plan.window_span(era,str(opening.get("style","")))
			var pane:=QuadMesh.new()
			pane.size=Vector2(Plan.opening_width(opening,wall.edge)/Plan.PX_PER_M*0.78,(span.y-span.x)*0.72)
			var visual:=MeshInstance3D.new()
			visual.mesh=pane
			visual.material_override=window_material
			visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.position=Vector3(point.x,(span.x+span.y)*0.5,point.y)
			visual.rotation.y=atan2(normal.x,normal.y)
			group.add_child(visual)
		if group.get_child_count()>0:windows.append({"node":group,"building":b})
		else:group.queue_free()

func rebuild(buildings: Array,age: int) -> void:
	clear_fixtures()
	var kind:=fixture(age);var path: String="res://assets/world/city_lights/"+kind+".glb"
	if not ResourceLoader.exists(path):return
	var sites:=locations(buildings,true,age,dry_site)
	var scene: PackedScene=load(path)
	var lamp_tint:=Color(NIGHT_TINTS[clampi(age,0,6)])
	var lit_venues:Dictionary={}
	add_windows(buildings,lamp_tint)
	for i in sites.size():
		var site: Dictionary=sites[i];var root:=Node3D.new();root.position=Vector3(site.x,Terrain.visual_rendered_height(heights,visual_heights,site.x,site.z)+0.035,site.z);root.rotation.y=float(site.angle);add_child(root)
		var stand:=scene.instantiate();root.add_child(stand);SceneLight.post(stand)
		var pos: Vector3={"stone_torch":Vector3(0.04,1.36,0),"torch":Vector3(0,2,0),"lantern":Vector3(0.46,2.2,0),"gas":Vector3(0,3.45,0),"electric":Vector3(1.45,6.05,0)}[kind]
		var flame:=Node3D.new();flame.position=pos;root.add_child(flame)
		var halo:=Sprite3D.new();halo.texture=glow();halo.pixel_size=(0.8 if kind=="stone_torch" else 1.5)/64.0
		halo.billboard=BaseMaterial3D.BILLBOARD_ENABLED;halo.shaded=false;halo.modulate=Color(1.0,0.83,0.59,0.8) if kind not in ["gas","electric"] else Color(1.0,0.95,0.82,0.8)
		halo.position.y=0.25;flame.add_child(halo)
		var pool:=MeshInstance3D.new()
		var lamp_origin:=root.transform*Vector3(pos.x,0,0)
		var important: bool=site.kind in ["hall","gatehouse","woodgate","market","theater","tavern","inn"]
		pool.mesh=ground_pool(Vector2(lamp_origin.x,lamp_origin.z),6.4 if important else 4.8,root.transform.affine_inverse())
		pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pool_material:=StandardMaterial3D.new()
		pool_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		pool_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		pool_material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		pool_material.albedo_texture=glow()
		pool_material.albedo_color=Color(lamp_tint.r,lamp_tint.g*0.71,lamp_tint.b*0.53,0.0)
		pool.material_override=pool_material
		root.add_child(pool)
		if kind in ["gas","electric"]:
			var bulb:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=0.12 if kind=="gas" else 0.18;sphere.height=sphere.radius*2;bulb.mesh=sphere
			var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=lamp_tint;material.emission_enabled=true;material.emission=lamp_tint;material.emission_energy_multiplier=2.0;bulb.material_override=material;flame.add_child(bulb)
		else:
			var scale_factor:=0.62 if kind=="stone_torch" else 0.22 if kind=="lantern" else 1.4
			var material:=ShaderMaterial.new();material.shader=load("res://scripts/city_fire.gdshader")
			for part in 3:
				var mesh:=MeshInstance3D.new();var plane:=QuadMesh.new();plane.size=Vector2(0.5,1)*scale_factor;mesh.mesh=plane;mesh.position.y=0.5*scale_factor;mesh.rotation.y=part*PI/3;mesh.material_override=material;flame.add_child(mesh)
		var light: OmniLight3D=null
		var at_venue:bool=site.kind in ["market","theater"]
		var venue_key:=Vector2(float(site.doorX),float(site.doorZ))
		# A pair of lanterns shares one actual light; reserve the other
		# real lights for another public venue and the rest of the city.
		# Forward+ sorts lights by screen region, so there every fixture is a real light.
		var many:=SceneLight.rich()
		if (many or important or i<MAX_LAMPS-2) and (many or lights.size()<MAX_LAMPS) and (not at_venue or not lit_venues.has(venue_key)):
			if at_venue:lit_venues[venue_key]=true
			light=OmniLight3D.new()
			light.position=pos
			light.light_color=lamp_tint
			light.omni_range=12.0 if kind=="stone_torch" else 17.0 if kind in ["electric","gas"] else 14.5
			light.omni_attenuation=1.45
			SceneLight.flame(light)
			root.add_child(light)
			lights.append(light)
		fixtures.append({"building":site.building,"flame":flame,"pool":pool,"light":light,"phase":i,"strength":0.62 if important else 0.46,
			"fire":kind not in ["electric","gas"], "key_energy":2.3 if important else 1.7})
