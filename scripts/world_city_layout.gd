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

const SIZES:={"story_circle":7.8,"theater":12.8,"hall":10.0,"house":7.0,"lumber":8.4,"quarry":9.0,"well":3.0,"farm":9.0,"barracks":9.2,"archery":9.2,"hunter":8.4,"fisher":9.2,"study":8.6,"pasture":9.0,"mason":8.0,"claypit":7.0,"pottery_kiln":6.0,"watchtower":4.0,"palisade":7.0,"woodgate":6.0,"stonewall":7.0,"stonetower":5.0,"cellar":5.0,"storage":7.0,"warehouse":8.0,"mill":7.0,"bakery":6.0,"coppermine":8.0,"tinmine":8.0,"bronze_foundry":7.0,"forester":7.0,"saw":7.0,"road_depot":7.0}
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
	# Whole towns share one scale, including the curtain. Clamping individual
	# roofs to the edge of the tile used to stack unrelated houses together.
	var extent:=1.0;var core:=0.0
	for b:Dictionary in buildings:
		if hidden_on_map(b.type,age) or b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var radius:=map_size(b.type,age)*.5
		var plan:Dictionary=b.get("houseDesignV354",{})
		if plan.has("proportionsV1"):radius=Vector2(plan.extentX,plan.extentZ).length()+.6
		var reach:=maxf((absf(b.x)+radius)/4.5,(absf(b.z)+radius)/3.9)
		extent=maxf(extent,reach)
		if b.type in CORE:core=maxf(core,reach)
	var factor:=minf(clampf(24.5/maxf(1.,core),1.,5.),24.5/extent)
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
	add_fortifications(root,buildings,origin,height,age,float(town.scale))
	var groups: Dictionary={}
	var plans: Dictionary={}
	var kinds: Dictionary={}
	for item in town.list:
		var b: Dictionary=item.building
		if FortProfile.uses_model(b):continue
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
		var anchors:=PackedVector3Array()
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
			anchors.append(point)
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
		visual.set_meta("atlas_anchors",anchors)
		root.add_child(visual)
	return root

static func add_fortifications(root:Node3D,buildings:Array,origin:Vector3,height:Callable,age:int,factor:float) -> void:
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
			if not groups.has(key):groups[key]={"mesh":visual.mesh,"transforms":[],"anchors":PackedVector3Array()}
			groups[key].transforms.append(Transform3D(basis,point)*visual.transform)
			groups[key].anchors.append(point)
		model.free()
	for group:Dictionary in groups.values():
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=group.mesh;batch.instance_count=group.transforms.size()
		for i in group.transforms.size():batch.set_instance_transform(i,group.transforms[i])
		var visual:=MultiMeshInstance3D.new()
		visual.multimesh=batch
		visual.set_meta("atlas_anchors",group.anchors)
		root.add_child(visual)

static func fit_to_terrain(town: Node3D,amount: float,origin: Vector3,height: Callable) -> void:
	var previous:=float(town.get_meta("atlas_fit",0.0))
	if is_equal_approx(previous,amount) or (absf(previous-amount)<0.012 and amount>0.0 and amount<1.0):return
	var factor:=float(town.get_meta("layout_factor",1.0))
	if is_equal_approx(factor,1.0):return
	var scale:=lerpf(1.0,1.0/factor,amount)
	var base_height:=float(height.call(origin))
	for child: MultiMeshInstance3D in town.get_children():
		var batch:=child.multimesh
		var anchors: PackedVector3Array=child.get_meta("atlas_anchors")
		var original: Array=child.get_meta("atlas_original",[]) if child.has_meta("atlas_original") else []
		if original.is_empty():
			for i in batch.instance_count:original.append(batch.get_instance_transform(i))
			child.set_meta("atlas_original",original)
		for i in anchors.size():
			var anchor:=anchors[i]
			var source: Transform3D=original[i]
			var point:=Vector3(anchor.x*scale,0.0,anchor.z*scale)
			point.y=lerpf(anchor.y,float(height.call(origin+point))-base_height,amount)
			batch.set_instance_transform(i,Transform3D(source.basis.scaled(Vector3.ONE*scale),point+(source.origin-anchor)*scale))
	town.set_meta("atlas_fit",amount)
