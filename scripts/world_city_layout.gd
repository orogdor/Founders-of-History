extends RefCounted

const Steps=preload("res://scripts/early_house_build.gd")
const TownParts=preload("res://scripts/town_parts.gd")
const Economy=preload("res://data/economy.json")
const FortProfile=preload("res://scripts/fortification_profile.gd")
const FortModels=preload("res://scripts/fortification_models.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const PeriodLod=preload("res://scripts/house_period_city_lod.gd")
const StoneDwelling=preload("res://scripts/stone_map_dwelling.gd")
const Styles=preload("res://scripts/house_period_styles.gd")
const CultureVenues=preload("res://scripts/culture_venues.gd")
const PaintedMaterials=preload("res://scripts/painted_building_materials.gd")
const Waterfront=preload("res://scripts/waterfront.gd")

const GreatWorks=preload("res://scripts/great_works.gd")
const SIZES:={"story_circle":7.8,"theater":12.8,"standing_stones":10.2,"great_fountain":8.4,"triumphal_arch":9.4,"hall":10.0,"house":7.0,"lumber":8.4,"quarry":9.0,"well":3.0,"farm":9.0,"barracks":9.2,"archery":9.2,"hunter":8.4,"fisher":9.2,"study":8.6,"pasture":9.0,"mason":8.0,"claypit":7.0,"pottery_kiln":6.0,"watchtower":4.0,"palisade":7.0,"woodgate":6.0,"stonewall":7.0,"stonetower":5.0,"cellar":5.0,"storage":7.0,"warehouse":8.0,"mill":7.0,"bakery":6.0,"coppermine":8.0,"tinmine":8.0,"bronze_foundry":7.0,"forester":7.0,"saw":7.0,"road_depot":7.0}
const MODELS:={"hall":"peamaja","house":"house","lumber":"lumber","forester":"lumber","saw":"lumber","quarry":"quarry","farm":"farm","well":"well","hunter":"hunter","fisher":"fisher","pasture":"pasture","mason":"mason","barracks":"barracks","archery":"archery","claypit":"claypit","pottery_kiln":"pottery_kiln","study":"study","watchtower":"watchtower","palisade":"palisade","woodgate":"woodgate","stonewall":"palisade","stonetower":"watchtower","cellar":"house","storage":"house","warehouse":"house","mill":"farm","bakery":"house","coppermine":"quarry","tinmine":"quarry","bronze_foundry":"pottery_kiln","road_depot":"lumber"}
const CORE:=["hall","house","well","study","cellar","storage","warehouse","market","bakery","mill","scriptorium","inn","granary"]
const SKIP:=["field","road","bridge"]
static var meshes: Dictionary={}

# The stamp changes at a construction boundary only, never per simulation tick.
static func progress_stage(b:Dictionary,age:int)->int:
	if (age>1 and b.type not in FortProfile.WALLS) or b.get("ready",false) or OS.get_cmdline_user_args().has("--classic-homes"):return -1
	var duration:=float(b.get("buildTimeV1757",Economy.data.buildings.get(b.type,{}).get("time",100)))
	return Steps.step(float(b.get("progress",0))/maxf(1.,duration))

static func hidden_on_map(kind: String, age: int) -> bool:
	return kind in SKIP and not (age in [1,2] and kind == "field")

static func stamp(buildings: Array, age := 0) -> String:
	var parts:=PackedStringArray()
	for b in buildings:
		if hidden_on_map(b.type, age) or float(b.get("hp",0))<=0 or b.get("virtual",false):continue
		parts.append("%s:%s:%s:%s:%s" % [b.type,b.get("ready",false),roundi(float(b.x)),roundi(float(b.z)),b.get("buildingRotationV228",b.get("wallAngleV175",0))])
		if (age<=1 or b.type in FortProfile.WALLS) and not b.get("ready",false):parts.append(str(progress_stage(b,age)))
		if b.type in FortProfile.TYPES:parts.append(str([b.get("fortificationEra",age),b.get("fortificationFinish",0),b.get("woodFortTierV1757",1),hash(b.get("houseDesignV354",{}))]))
		if age in [1,2] or b.get("houseDesignV354",{}).has("proportionsV1"):
			if not b.get("houseDesignV354",{}).is_empty():
				parts.append(str(hash(b.houseDesignV354)))
			if b.type=="field":parts.append(str([b.get("width",16),b.get("depth",16)]))
		if b.has("edge"):parts.append(str(roundi(float(b.edge.l)*10.)))
		if b.has("shoreAngle") or b.has("palisadeSpanV167") or b.has("extendedPalisadeV166") or b.has("wallAxis"):
			parts.append(str(hash([b.get("shoreAngle",0),b.get("palisadeSpanV167",0),b.get("cliffEmbedStartV179",0),b.get("cliffEmbedEndV179",0),b.get("extendedPalisadeV166",false),b.get("wallAxis",false)])))
	return "|".join(parts)

static func map_size(kind: String, age: int) -> float:
	if age==2:
		if kind=="field":return 10.0
		if not SIZES.has(kind) and Navigation.FOOTPRINTS.has(kind):
			var extent: Array=Navigation.FOOTPRINTS[kind]
			return clampf(1.5*maxf(extent[0],extent[1]),4.5,14.)
	return float(SIZES.get(kind,6.0))

static func layout(buildings: Array, age := 0) -> Dictionary:
	# Positions, sizes and gaps are those of the detail map.
	# The plan is never spread or squeezed: world_towns.gd enlarges it as a whole.
	var factor:=1.0
	var list:Array=[]
	for b:Dictionary in buildings:
		if hidden_on_map(b.type,age) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var size:=map_size(b.type,age)/4.5*factor
		list.append({"building":b,"x":float(b.x)/4.5*factor,"z":float(b.z)/3.9*factor,"size":size})
	return {"scale":factor,"list":list}

static func has_homes(buildings:Array)->bool:
	return buildings.any(func(b):return b.type=="house" and float(b.get("hp",0))>0 and not b.get("virtual",false))

static func clearances(buildings: Array,origin: Vector2,age:=0,clear_center:=true) -> Array:
	var result: Array=[];var core_radius:=0.0
	var town:=layout(buildings,age)
	for item in town.list:
		var radius:=maxf(2.4,float(item.size)*0.9)
		var plan:Dictionary=item.building.get("houseDesignV354",{})
		if plan.has("proportionsV1"):
			# Include the projected roof corners, at any yaw, in tree clearance.
			radius=maxf(2.4,(Vector2(plan.extentX,plan.extentZ).length()+.6)*town.scale/3.9)
		if age in [1,2] and item.building.type=="field":
			radius*=maxf(float(item.building.get("width",16)),float(item.building.get("depth",16)))/16.0
		result.append({"x":origin.x+float(item.x),"z":origin.y+float(item.z),"r":radius})
		if item.building.type in CORE:core_radius=maxf(core_radius,Vector2(float(item.x),float(item.z)).length()+radius)
	if clear_center and core_radius>0:result.append({"x":origin.x,"z":origin.y,"r":core_radius})
	return result

static func get_mesh(name: String) -> Mesh:
	if meshes.has(name):return meshes[name]
	if name in ["house","hunter","peamaja"]:
		meshes[name]=StoneDwelling.new().dwelling(name,PeriodLod.material(0))
		return meshes[name]
	var path: String="res://assets/world/town_models/"+name+".glb"
	if not ResourceLoader.exists(path):return null
	var source: Node=load(path).instantiate();var found:=find_mesh(source)
	if found==null:source.free();return null
	var mesh: Mesh=found.mesh.duplicate()
	var material:=PaintedMaterials.world_material()
	for surface in mesh.get_surface_count():mesh.surface_set_material(surface,material)
	meshes[name]=mesh;source.free();return mesh

static func find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:return node
	for child in node.get_children():
		var found:=find_mesh(child)
		if found!=null:return found
	return null

static func map_rotation(building: Dictionary, age: int, coast_plan: Dictionary, fortification: bool) -> float:
	var fallback := PI/2 if fortification and building.get("wallAxis",false) else 0.0
	var angle := float(building.get("buildingRotationV228",building.get("wallAngleV175",building.get("shoreAngle",fallback))))
	if age in [1,2] and building.type in ["harbor","fisher"] and building.has("shoreAngle"):
		var plan := coast_plan if not coast_plan.is_empty() else Styles.get_plan(Styles.designer_id(building.type,age))
		angle += Styles.coast_yaw(plan)
	return angle

# Convert the two frontage axes to the map's non-square coordinate system
# after rotation. All plans keep their own origin rather than the AABB centre.
static func metric_pose(design:Dictionary,point:Vector3,angle:float,ready:bool,town_scale:float)->Transform3D:
	var fit:Dictionary=preload("res://data/building_fits.json").data.get(design.id,{"scale":[1,1,1],"offset":[0,0,0]})
	var pivot:=preload("res://scripts/house_plan_collision.gd").origin(design)/preload("res://scripts/house_plan_geometry.gd").PX_PER_M
	var center:=Vector3(pivot.x-float(fit.offset[0])/float(fit.scale[0]),0.,pivot.y-float(fit.offset[2])/float(fit.scale[2]))
	var projection:=Vector3(1./4.5,1./4.2,1./3.9)*.04*town_scale
	var factor:=Vector3(fit.scale[0],float(fit.scale[1])*(1. if ready else .5),fit.scale[2])
	var basis:=Basis(Vector3.UP,angle).scaled_local(factor).scaled(projection)
	return Transform3D(basis,point-basis*center)

static func build(buildings: Array,origin: Vector3,height: Callable,tile:=Vector2i.ZERO,age:=0) -> Node3D:
	var root:=Node3D.new()
	root.name="TownBuildings"
	var town:=layout(buildings,age)
	root.set_meta("layout_factor",town.scale)
	var room:=growth(buildings,age)
	add_fortifications(root,buildings,origin,height,age,float(town.scale),room)
	add_waterfront(root,buildings,origin,height,age,float(town.scale),room)
	var groups: Dictionary={}
	var plans: Dictionary={}
	var kinds: Dictionary={}
	for item in town.list:
		var b: Dictionary=item.building
		# Fields are painted into the ground by world_town_plan.gd at their true size.
		if FortProfile.uses_model(b) or b.type=="field" or b.type in Waterfront.TYPES:continue
		var name: String=MODELS.get(b.type,"house") if age==0 else PeriodLod.category(b.type,age)
		var saved: Dictionary = b.get("houseDesignV354",{})
		if saved.has("proportionsV1"):
			name="metric:"+str(b.type)+":"+str(hash(saved))
			plans[name]=saved
			kinds[name]=b.type
		elif age in [1,2] and (name.begins_with("bronze_") or name.begins_with("iron_")) and Styles.age_of(str(saved.get("id",""))) == age and str(saved.id).get_slice("@",0)==b.type:
			# The full key is only built on map refresh. Identical custom layouts
			# share one batch and are released with the city's map representation.
			name += ":" + JSON.stringify(saved)
			plans[name] = saved
			kinds[name] = str(b.type)
		if b.get("inlandCoast",false):
			if age in [1,2] or saved.has("proportionsV1"):
				var plan:Dictionary=plans.get(name,Styles.get_plan(Styles.designer_id(b.type,age))).duplicate()
				plan.pier=null
				name += "_inland"
				plans[name]=plan
				kinds[name]=str(b.type)
			elif age==0:
				name="hunter" if b.type=="fisher" else "lumber"
			else:
				name="works" if b.type=="harbor" else "home"
		if b.type=="dock":name="shore_pier"
		if b.type in ["story_circle","theater"]:name="culture:"+b.type
		if b.type in GreatWorks.TYPES:name="work:"+b.type
		var stage:=progress_stage(b,age)
		if age<=1 and not OS.get_cmdline_user_args().has("--classic-homes"):
			if b.type=="dock":name="raising:Jetty:"+str(3 if stage<0 else stage)
			elif stage in [0,1,2]:
				var course:="HutLot" if age==0 else "CourtyardLot"
				if b.type in ["field","archery","pasture","quarry","claypit","well","coppermine","tinmine","garden","vegetable_garden","flax_farm","story_circle"]:course="YardLot"
				name="raising:"+course+":"+str(stage)
		if not groups.has(name):groups[name]=[]
		groups[name].append(item)
	for name in groups:
		var mesh: Mesh
		if name.begins_with("raising:"):
			mesh=TownParts.mesh(name.get_slice(":",1),0,false,int(name.get_slice(":",2)))
		elif name.begins_with("work:"):
			mesh=GreatWorks.map_mesh(name.trim_prefix("work:"))
		elif name.begins_with("culture:"):
			mesh=CultureVenues.map_mesh(name.trim_prefix("culture:"),age)
		else:
			mesh=preload("res://scripts/shore_dock.gd").mesh() if name=="shore_pier" else PeriodLod.site_mesh(plans[name],kinds[name],age) if plans.has(name) else get_mesh(name) if age==0 else PeriodLod.mesh(clampi(age,1,6),name)
		if mesh==null:continue
		var bounds:=mesh.get_aabb();var divisor:=maxf(maxf(bounds.size.x,bounds.size.z),0.000001)
		if age==2 and groups[name][0].building.type=="watchtower":divisor=maxf(divisor,bounds.size.y*.66)
		var center:=Vector3(bounds.position.x+bounds.size.x/2.0,bounds.position.y,bounds.position.z+bounds.size.z/2.0)
		if name=="shore_pier" or name.begins_with("raising:Jetty:"):center.y=0.0
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.use_custom_data=true
		# On the Compatibility renderer an explicit white instance color keeps
		# this mesh's painted plaster, earth and timber vertex colors visible.
		batch.use_colors = true
		batch.mesh=mesh;batch.instance_count=groups[name].size()
		var anchors:=PackedVector3Array();var growing:=PackedFloat32Array();var names:=[]
		for i in groups[name].size():
			var item: Dictionary=groups[name][i];var b: Dictionary=item.building
			var ready: bool=b.get("ready",false) or progress_stage(b,age)>=0;var scalar: float=float(item.size)*0.04*(1 if ready else 0.75)/divisor
			var fortification: bool = b.type in ["palisade","stonewall","reinforced_wall","woodgate","gatehouse"]
			var angle := map_rotation(b,age,plans.get(name,{}),fortification)
			var span := 1.0
			if fortification:
				if float(b.get("palisadeSpanV167",0))>0 and b.type in ["palisade","stonewall","reinforced_wall"]:
					span=(float(b.palisadeSpanV167)+float(b.get("cliffEmbedStartV179",0))+float(b.get("cliffEmbedEndV179",0)))/7.0
				elif b.type in ["palisade","woodgate","gatehouse"] and b.get("extendedPalisadeV166",false):
					span=2.0
			var basis:=Basis(Vector3.UP,angle).scaled_local(Vector3(scalar*span,scalar*(1 if ready else 0.5),scalar))
			if age in [1,2] and b.type=="field":
				basis=basis.scaled_local(Vector3(float(b.get("width",16))/16.0,1.0,float(b.get("depth",16))/16.0))
			var point:=Vector3(float(item.x)*0.04,0,float(item.z)*0.04)
			point.y=float(height.call(origin+point))-float(height.call(origin))
			names.append(key_of(b));anchors.append(point);growing.append(-1.7 if fortification else float(room.get(key_of(b),1.0)))
			var placement:=Transform3D(basis,point-basis*center)
			if name.begins_with("metric:"):
				placement=metric_pose(plans[name],point,angle,ready,town.scale)
			batch.set_instance_transform(i,placement)
			if batch.use_colors:
				batch.set_instance_color(i,Color.WHITE)
			var variant:=PaintedMaterials.variant_at(tile,Vector2(b.x,b.z),b.type)
			batch.set_instance_custom_data(i,Color(float(variant)/7.0,0,0,0))
		var visual:=MultiMeshInstance3D.new()
		visual.multimesh=batch
		visual.set_meta("atlas_anchors",anchors);visual.set_meta("atlas_growth",growing);visual.set_meta("atlas_names",names)
		root.add_child(visual)
	return root

## Quays, breakwaters, cranes and lights in their true size and place.
static func add_waterfront(root:Node3D,buildings:Array,origin:Vector3,height:Callable,age:int,factor:float,room:Dictionary)->void:
	var scale:=Vector3(.04*factor/4.5,.04*factor/4.2,.04*factor/3.9)
	var groups:Dictionary={}
	for b:Dictionary in buildings:
		if b.type not in Waterfront.TYPES or not Waterfront.alive(b):continue
		if not groups.has(b.type):groups[b.type]=[]
		groups[b.type].append(b)
	for kind:String in groups:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=preload("res://scripts/waterfront_models.gd").map_mesh(kind,age)
		batch.instance_count=groups[kind].size()
		var anchors:=PackedVector3Array();var growing:=PackedFloat32Array();var names:=[]
		for i in groups[kind].size():
			var b:Dictionary=groups[kind][i]
			var long:=float(b.get("edge",{}).get("l",1.))
			var basis:=Basis.from_scale(scale)*Basis(Vector3.UP,float(b.get("shoreAngle",0.)))*Basis.from_scale(Vector3(long,1. if b.get("ready",false) else .45,1.))
			var point:=Vector3(float(b.x)*scale.x,0,float(b.z)*scale.z)
			point.y=float(height.call(origin+point))-float(height.call(origin))
			batch.set_instance_transform(i,Transform3D(basis,point))
			anchors.append(point);growing.append(-1.25 if kind in Waterfront.LINES else float(room.get(key_of(b),1.)));names.append(key_of(b))
		var visual:=MultiMeshInstance3D.new()
		visual.name="Waterfront_"+kind
		visual.multimesh=batch
		visual.set_meta("atlas_anchors",anchors);visual.set_meta("atlas_growth",growing);visual.set_meta("atlas_names",names)
		root.add_child(visual)

static func add_fortifications(root:Node3D,buildings:Array,origin:Vector3,height:Callable,age:int,factor:float,room:Dictionary) -> void:
	var scale:=Vector3(.04*factor/4.5,.04*factor/4.2,.04*factor/3.9)
	var groups:Dictionary={}
	for b:Dictionary in buildings:
		if not FortProfile.uses_model(b) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var model:=FortModels.create(b,age,buildings,false)
		var basis:=Basis.from_scale(scale)*Basis(Vector3.UP,FortProfile.angle(b))
		if not b.get("ready",false):
			var phase:=progress_stage(b,age)
			if phase>=0 and model.has_meta("town_structure"):TownParts.change(model,phase)
			else:basis=basis.scaled_local(Vector3(1,.5,1))
		var point:=Vector3(float(b.x)*scale.x,0,float(b.z)*scale.z);point.y=float(height.call(origin+point))-float(height.call(origin))
		for visual:MeshInstance3D in model.get_children():
			var key:=visual.mesh.get_instance_id()
			if not groups.has(key):groups[key]={"mesh":visual.mesh,"transforms":[],"anchors":PackedVector3Array(),"growth":PackedFloat32Array(),"names":[]}
			groups[key].transforms.append(Transform3D(basis,point)*visual.transform)
			groups[key].anchors.append(point)
			groups[key].names.append(key_of(b))
			groups[key].growth.append(-1.7 if b.type in FortProfile.WALLS or b.type in ["gatehouse","woodgate"] else -1.9)
		model.free()
	for group:Dictionary in groups.values():
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=group.mesh;batch.instance_count=group.transforms.size()
		for i in group.transforms.size():batch.set_instance_transform(i,group.transforms[i])
		var visual:=MultiMeshInstance3D.new()
		visual.multimesh=batch
		visual.set_meta("atlas_anchors",group.anchors);visual.set_meta("atlas_growth",group.growth);visual.set_meta("atlas_names",group.names)
		root.add_child(visual)

## Room for a building to grow on the zoomed-out map without touching a neighbour.
static func growth(buildings: Array,age: int) -> Dictionary:
	var spots: Array=[]
	for item:Dictionary in layout(buildings,age).list:
		var b:Dictionary=item.building
		if b.type=="field":continue
		var half:=map_size(b.type,age)*.43
		if b.type in FortProfile.WALLS+Waterfront.LINES:half=1.1
		spots.append({"id":key_of(b),"at":Vector2(b.x,b.z),"half":half})
	var out:Dictionary={}
	for one:Dictionary in spots:
		var room:=3.4
		for other:Dictionary in spots:
			if other==one:continue
			room=minf(room,one.at.distance_to(other.at)/(one.half+other.half))
		out[one.id]=maxf(1.0,room)
	return out

static func key_of(b: Dictionary) -> Vector2i:
	return Vector2i(roundi(float(b.x)*10),roundi(float(b.z)*10))

## One building of the enlarged plan. A negative room marks a curtain wall: only
## its height may grow, so the wall stays closed.
static func posed(source: Transform3D,anchor: Vector3,point: Vector3,scale: float,room: float,grow: float,limit: float) -> Transform3D:
	var most:=maxf(1.0,limit)
	var wide:=scale*lerpf(1.0,minf(maxf(room,1.0),most),grow)
	var tall:=scale*lerpf(1.0,minf(absf(room),most),grow)
	var size:=Vector3(wide,tall,wide)
	return Transform3D(source.basis.scaled(size),point+(source.origin-anchor)*size)

## Draws the finished plan `scale` times its true size about `shift` (atlas units).
static func pose(town: Node3D,scale: float,shift: Vector2,grow: float,limit: float,origin: Vector3,height: Callable,wet: Dictionary={}) -> void:
	var base_height:=float(height.call(origin));var move:=Vector3(shift.x*.04,0.0,shift.y*.04)
	for child in town.get_children():
		if not child is MultiMeshInstance3D or not child.has_meta("atlas_anchors"):continue
		var batch:MultiMesh=child.multimesh
		var anchors: PackedVector3Array=child.get_meta("atlas_anchors")
		var room: PackedFloat32Array=child.get_meta("atlas_growth",PackedFloat32Array())
		var names:Array=child.get_meta("atlas_names",[])
		if not child.has_meta("atlas_original"):
			var saved:=[]
			for i in batch.instance_count:saved.append(batch.get_instance_transform(i))
			child.set_meta("atlas_original",saved)
		var original:Array=child.get_meta("atlas_original")
		for i in anchors.size():
			var anchor:=anchors[i];var source: Transform3D=original[i]
			if grow>.35 and i<names.size() and wet.has(names[i]):
				batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.00001),anchor));continue
			var most:=room[i] if i<room.size() else 1.0
			var point:=Vector3(anchor.x*scale,0.0,anchor.z*scale)+move
			point.y=float(height.call(origin+point))-base_height
			batch.set_instance_transform(i,posed(source,anchor,point,scale,most,grow,limit))
