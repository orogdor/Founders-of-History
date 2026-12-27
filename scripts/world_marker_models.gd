class_name WorldMarkerModels
extends RefCounted

const HUMAN=preload("res://assets/people/human_far.glb")
const WARRIORS=[preload("res://assets/people/spearman_v262.glb"),preload("res://assets/people/axeman_v262.glb"),preload("res://assets/people/slinger_v262.glb")]
const Motion=preload("res://scripts/human_motion.gd")
const Dog=preload("res://scripts/scout_dog.gd")
const Fits=preload("res://data/building_fits.json")
const PeriodFreight=preload("res://scripts/period_freight_visuals.gd")
const PeriodShips=preload("res://scripts/period_ship_visuals.gd")
const PeriodLod=preload("res://scripts/house_period_city_lod.gd")
const PaintedMaterials=preload("res://scripts/painted_building_materials.gd")
static var materials: Dictionary={}
static var vertex_surfaces: Dictionary={}
static var village_glow_texture: ImageTexture

static func add_hero(parent: Node3D, outfit: Dictionary, age: int,seed_value: int) -> void:
	var factory=preload("res://scripts/human_factory.gd")
	var body: Node3D=factory.create("man",age,"",seed_value,0,str(outfit.kind),str(outfit.issue),str(outfit.grade),outfit.kit)
	body.name="HeroActor"
	factory.own_clips(body)
	body.scale=Vector3.ONE*.415
	parent.add_child(body)
	# The class weapon of the hero's tier is carried on the map.
	hold_weapon(body,str(outfit.get("weapon","")),int(outfit.get("weaponTier",1)),outfit.kit)
	var motion:=Motion.new()
	parent.set_meta("world_people",[{"node":body,"motion":motion}])

## Seats a weapon in the hand of a fitted human; bows go in the left hand.
static func hold_weapon(body: Node3D,id: String,tier: int,kit: Dictionary) -> bool:
	var Arsenal=preload("res://scripts/weapon_arsenal.gd")
	var Rig=preload("res://scripts/human_rig.gd")
	var skeleton:=Rig.find_skeleton(body)
	var rig: Variant=Rig.of(skeleton)
	if not Arsenal.WEAPONS.has(id) or rig==null:return false
	var hand:=Arsenal.hand_of(id,"ranged" if Arsenal.family(id) in ["bow","crossbow","gun"] else "melee")
	var bone_name: String=rig.bone_name("hand_"+hand)
	if skeleton.find_bone(bone_name)<0:return false
	var attachment:=BoneAttachment3D.new();attachment.name="MasterWeapon";attachment.bone_name=bone_name;skeleton.add_child(attachment)
	# The same grip as a dressed soldier's, so that every weapon movement fits the hero as well.
	var mi: MeshInstance3D=Arsenal.near_mesh(rig,id,hand,str(kit.get("sword","")));attachment.add_child(mi)
	attachment.set_meta("tool_style","w_"+Arsenal.family(id));body.set_meta("held_weapon",attachment)
	Arsenal.apply_tier(mi,tier)
	return true

static func add_people(parent: Node3D,kind: String,team:=0,upgrade:=0) -> void:
	var positions: Array=[Vector2(-0.21,0.10),Vector2(0.21,0.10),Vector2(-0.11,-0.21),Vector2(0.11,-0.21),Vector2(0,0.36)] if kind=="settler" else [Vector2(-0.10,0),Vector2(0.10,0),Vector2(0,-0.12)] if kind=="army" else [Vector2.ZERO]
	var people: Array=[]
	for i in positions.size():
		var scene: PackedScene=WARRIORS[1] if kind=="hero" else WARRIORS[i] if kind=="army" else WARRIORS[0] if kind=="settler" and i==4 else HUMAN
		var body: Node3D=scene.instantiate()
		if scene!=HUMAN:apply_colors(body)
		preload("res://scripts/character_paint.gd").paint_marker(body)
		body.position=Vector3(positions[i].x,0,positions[i].y)*(3 if kind=="army" and upgrade>0 else 1)
		body.scale=Vector3.ONE*(1.66*(0.38 if kind=="settler" else 0.48 if kind=="caravan" else 0.25 if kind=="hero" else (0.16 if kind=="scout" else 0.1333)*(1 if upgrade==0 else 3)))
		parent.add_child(body)
		var motion:=Motion.new();motion.phase=float(i)*0.71
		people.append({"node":body,"motion":motion})
	if kind=="scout":
		var dog:=Dog.new();dog.name="ScoutDog"
		var dog_scale:=0.16*(1 if upgrade==0 else 3)
		dog.position=Vector3(0.55,0,-0.15)*dog_scale;dog.scale=Vector3.ONE*dog_scale;parent.add_child(dog)
	parent.set_meta("world_people",people)
	if kind=="hero":return
	var pole:=MeshInstance3D.new();var pole_mesh:=BoxMesh.new();pole_mesh.size=Vector3(0.025,0.95,0.025);pole.mesh=pole_mesh
	var wood:=StandardMaterial3D.new();wood.albedo_color=Color("715a3b");pole.material_override=wood
	pole.position=Vector3(-0.30,0.48,-0.2);parent.add_child(pole)
	var flag:=MeshInstance3D.new();var flag_mesh:=BoxMesh.new();flag_mesh.size=Vector3(0.22,0.15,0.015);flag.mesh=flag_mesh
	var tint:=StandardMaterial3D.new();tint.albedo_color=preload("res://scripts/match_setup.gd").tint(team);flag.material_override=tint
	flag.position=Vector3(-0.19,0.85,-0.2);parent.add_child(flag)

static func animate(parent: Node3D,time: float,moving: bool) -> void:
	for person in parent.get_meta("world_people",[]):person.motion.apply(person.node,time,moving)
	var dog=parent.get_node_or_null("ScoutDog")
	if dog!=null:dog.pose(time,moving)

static func apply_colors(node: Node) -> void:
	if node is MeshInstance3D and node.mesh!=null:
		for surface in node.mesh.get_surface_count():
			var key:=str(node.mesh.get_instance_id())+":"+str(surface)
			if not vertex_surfaces.has(key):
				var arrays: Array=node.mesh.surface_get_arrays(surface)
				vertex_surfaces[key]=arrays[Mesh.ARRAY_COLOR]!=null and not arrays[Mesh.ARRAY_COLOR].is_empty()
			if not vertex_surfaces[key]:continue
			var source: Material=node.get_active_material(surface)
			if not source is BaseMaterial3D:continue
			var id:=source.get_instance_id()
			if not materials.has(id):
				var copy: BaseMaterial3D=source.duplicate();copy.vertex_color_use_as_albedo=true;materials[id]=copy
			node.set_surface_override_material(surface,materials[id])
	for child in node.get_children():apply_colors(child)

static func add_building(parent: Node3D,type: String,age: int,position: Vector3,scale_factor: float) -> void:
	if age in [0,1] and type in preload("res://scripts/fortification_profile.gd").TYPES and not OS.get_cmdline_user_args().has("--classic-homes"):
		var structure:=preload("res://scripts/fortification_models.gd").create({"type":type,"x":.0,"z":.0,"woodFortTierV1757":3 if age==0 and type=="watchtower" else 1},age,[],false)
		structure.position=position
		structure.scale=Vector3.ONE*scale_factor
		parent.add_child(structure)
		return
	var id:=type
	for tier in range(clampi(age,0,2),0,-1):
		if Fits.data.has(type+"@"+str(tier)):id=type+"@"+str(tier);break
	if not Fits.data.has(id):return
	var path: String="res://assets/buildings/"+id+".glb"
	if not ResourceLoader.exists(path):return
	var model: Node3D=load(path).instantiate()
	var fit: Dictionary=Fits.data[id]
	var wrapper:=Node3D.new();wrapper.position=position;wrapper.scale=Vector3.ONE*scale_factor
	model.scale=Vector3(fit.scale[0],fit.scale[1],fit.scale[2])
	model.position=Vector3(fit.offset[0],fit.offset[1],fit.offset[2])
	var variant:=PaintedMaterials.variant_at(Vector2i.ZERO,Vector2(position.x,position.z),type)
	apply_colors(model);PaintedMaterials.apply_stock(model,variant);wrapper.add_child(model);parent.add_child(wrapper)

static func add_city(parent: Node3D,name: String,team: int,age: int) -> void:
	var path: String="res://assets/world/settlements/settlement_%d_%d.glb" % [clampi(team,0,3),clampi(age,0,6)]
	if age in [1,2]:
		var marker := MeshInstance3D.new()
		marker.name = "CityModel"
		marker.scale = Vector3.ONE * 0.04
		var sites := {"bronze_town":Vector2.ZERO} if age==1 else {"hall":Vector2(-3,-3),"house":Vector2(4,2),"market":Vector2(-4,4)}
		for kind: String in sites:
			var court := MeshInstance3D.new()
			court.mesh = PeriodLod.mesh(age,PeriodLod.category(kind,age))
			var bounds := court.mesh.get_aabb()
			var at: Vector2=sites[kind]
			court.position = Vector3(at.x-bounds.get_center().x,-bounds.position.y,at.y-bounds.get_center().z)
			marker.add_child(court)
		parent.add_child(marker)
	elif ResourceLoader.exists(path):
		var source: Node=load(path).instantiate();var original:=find_mesh(source)
		if original!=null:
			var model:=MeshInstance3D.new();model.name="CityModel";model.mesh=original.mesh
			model.material_override=PaintedMaterials.world_material();model.scale=Vector3.ONE*0.04;parent.add_child(model)
			model.set_instance_shader_parameter("painted_building_variant",float(PaintedMaterials.variant_at(Vector2i(team,age),Vector2.ZERO,name)))
		source.free()
	var label:=Label3D.new();label.name="CityName";label.text=name;label.font_size=28;label.pixel_size=0.008
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.no_depth_test=true
	label.position=Vector3(0,1.3,-0.5);label.visible=false;parent.add_child(label)

static func add_landmark(parent: Node3D,landmark: Dictionary,show_buildings:=true) -> void:
	if landmark.kind=="village" and show_buildings:
		add_building(parent,"hall",0,Vector3.ZERO,0.07)
		add_building(parent,"house",0,Vector3(-0.55,0,-0.35),0.045)
		add_building(parent,"house",0,Vector3(0.50,0,0.32),0.045)
		if WorldDiscoveries.village_type(landmark)=="raiders":add_building(parent,"watchtower",0,Vector3(0.5,0,-0.50),0.045)
	elif landmark.has("relic"):
		var icon:=MeshInstance3D.new()
		icon.mesh=preload("res://scripts/world_nature_meshes.gd").make(landmark.relic)
		icon.scale=Vector3.ONE*.57
		parent.add_child(icon)
	elif landmark.kind!="village":
		var rock:=MeshInstance3D.new()
		var rock_model: Node=load("res://assets/world/rock_low.glb").instantiate()
		var mesh:=find_mesh(rock_model)
		if mesh!=null:rock.mesh=mesh.mesh
		var surface:=StandardMaterial3D.new();surface.vertex_color_use_as_albedo=true;surface.roughness=1.0
		rock.material_override=surface;rock.scale=Vector3.ONE*0.22;parent.add_child(rock);rock_model.free()
	var label:=Label3D.new();label.name="LandmarkName"
	label.text="Bandit village" if WorldDiscoveries.village_type(landmark)=="raiders" else "Merchant village" if landmark.kind=="village" else landmark.get("title","Ancient ruins")
	label.font_size=25;label.pixel_size=0.007;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.no_depth_test=true
	# world_banners.gd draws the readable tag; the node keeps the name for other views.
	label.position=Vector3(0,1.0,-0.4);label.visible=false;parent.add_child(label)
	if landmark.kind=="village":
		if village_glow_texture==null:
			var image:=Image.create(128,128,false,Image.FORMAT_RGBA8)
			for y in 128:
				for x in 128:
					var d:=Vector2(float(x)-63.5,float(y)-63.5).length()/64.0
					var color:=Color(1.0,0.86,0.59,1.0).lerp(Color(1.0,0.67,0.31,0.55),clampf(d/0.35,0,1)) if d<0.35 else Color(1.0,0.67,0.31,0.55).lerp(Color(1.0,0.55,0.16,0),clampf((d-0.35)/0.65,0,1))
					image.set_pixel(x,y,color)
			village_glow_texture=ImageTexture.create_from_image(image)
		var glow:=Sprite3D.new();glow.name="VillageGlow";glow.texture=village_glow_texture;glow.pixel_size=1.36/128.0
		glow.billboard=BaseMaterial3D.BILLBOARD_ENABLED;glow.no_depth_test=true;glow.shaded=false;glow.position.y=0.20;glow.visible=false;parent.add_child(glow)

static func find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:return node
	for child in node.get_children():
		var found:=find_mesh(child)
		if found!=null:return found
	return null

static func ship_box(parent: Node3D,at: Vector3,dimensions: Vector3,color: String) -> void:
	var node:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=dimensions*0.04;node.mesh=mesh
	node.position=at*0.04;var mat:=StandardMaterial3D.new();mat.albedo_color=Color(color);mat.roughness=0.8
	node.material_override=mat;parent.add_child(node)

const FleetModels=preload("res://scripts/merchant_models.gd")
const KEELS={"fishing_boat":14.,"transport":26.,"warship":28.,"dispatch":19.,"ram_galley":32.}

static func animate_ship(parent:Node3D,ship:Dictionary,time:float)->void:
	var model:=parent.get_node_or_null("FleetHull")
	if model!=null:FleetModels.update(model,{},time,0.,true,not ship.get("path",[]).is_empty(),ship)
	else:
		var period:=parent.get_node_or_null("PeriodShip")
		if period!=null:PeriodShips.LateFleet.animate(period,time,ship)

static func add_ship(parent: Node3D,kind: String,team: int,upgrade: int,detail:=false) -> void:
	if kind in KEELS and upgrade<=2:
		var age:=2 if kind=="ram_galley" else maxi(1,upgrade)
		var hull_model:=FleetModels.make(true,age,team,not detail,kind)
		hull_model.name="FleetHull"
		var beam:=.74 if kind in ["dispatch","warship","ram_galley"] else 1.
		hull_model.scale=Vector3(beam,1.,1.)*.004*float(KEELS[kind])
		parent.add_child(hull_model)
		return
	if upgrade>0 or kind=="fishing_boat":
		var variant:=posmod(hash([kind,team,upgrade]),PaintedMaterials.VARIANTS)
		var period:=PeriodShips.visual(kind,team,upgrade,0.04,variant)
		if detail and upgrade>=5 and kind in ["dispatch","warship","ram_galley"]:
			FleetModels.add_wake(period,upgrade)
			if upgrade==5:FleetModels.Steam.add(period,Vector3(0,7.62,-2.74),Vector2(3.1,6.),"steam",team)
		parent.add_child(period)
		return
	var hull:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=8*0.04;cylinder.bottom_radius=5*0.04;cylinder.height=24*0.04;cylinder.radial_segments=8
	hull.mesh=cylinder;hull.rotation.x=PI/2;hull.scale.x=0.75;hull.position.y=4*0.04
	var wood:=StandardMaterial3D.new();wood.albedo_color=Color("765134");wood.roughness=0.8;hull.material_override=wood;parent.add_child(hull)
	ship_box(parent,Vector3(0,7,0),Vector3(12,3,25),"b08a54")
	ship_box(parent,Vector3(0,17,0),Vector3(0.8,25,0.8),"72563c")
	var sail:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(18,17)*0.04;sail.mesh=plane
	sail.rotation.x=PI/2;sail.position=Vector3(0,20*0.04,0)
	var cloth:=StandardMaterial3D.new();cloth.albedo_color=preload("res://scripts/match_setup.gd").tint(team);cloth.cull_mode=BaseMaterial3D.CULL_DISABLED;cloth.roughness=0.9
	sail.material_override=cloth;parent.add_child(sail)
	if kind=="warship":
		for x in [-7,7]:
			for z in [-8,-4,0,4,8]:
				var shield:=MeshInstance3D.new();var shield_mesh:=CylinderMesh.new()
				shield_mesh.top_radius=1.6*0.04;shield_mesh.bottom_radius=1.6*0.04;shield_mesh.height=0.5*0.04;shield_mesh.radial_segments=8
				shield.mesh=shield_mesh;shield.rotation.z=PI/2;shield.position=Vector3(x,8,z)*0.04
				var shield_material:=StandardMaterial3D.new();shield_material.albedo_color=Color("bca373");shield_material.roughness=0.8;shield.material_override=shield_material;parent.add_child(shield)
		ship_box(parent,Vector3(0,7,16),Vector3(1.8,2,10),"9c977f")
	else:
		for x in [-3,3]:
			for z in [-7,6]:ship_box(parent,Vector3(x,10,z),Vector3(4,3,4),"927649")
	if upgrade>=2:
		ship_box(parent,Vector3(0,4,0),Vector3(13,0.8,24),"7f898b")
		ship_box(parent,Vector3(0,15,-8),Vector3(0.6,20,0.6),"72563c")
		var aft:=MeshInstance3D.new();var aft_plane:=PlaneMesh.new();aft_plane.size=Vector2(10,11)*0.04;aft.mesh=aft_plane
		aft.rotation.x=PI/2;aft.position=Vector3(0,17,-8)*0.04
		var aft_cloth:=StandardMaterial3D.new();aft_cloth.albedo_color=Color("d2c49c");aft_cloth.cull_mode=BaseMaterial3D.CULL_DISABLED;aft.material_override=aft_cloth;parent.add_child(aft)
	if upgrade>=3:ship_box(parent,Vector3(0,11,-7),Vector3(8,6,7),"95734b")

# The source world markers add the same simple wagon, train and plane shapes to a traveller.
static func add_freight(parent: Node3D,kind: String,team: int,age:=0) -> void:
	if PeriodFreight.freight(parent,kind,age,team):
		return
	add_people(parent,"caravan",team)
	freight_box(parent,Vector3(0,0.5,-1),Vector3(0.95,0.65,1.1),"8d714a")
	for side in [-1,1]:
		var wheel:=MeshInstance3D.new();var mesh:=CylinderMesh.new();mesh.top_radius=0.3;mesh.bottom_radius=0.3;mesh.height=0.1;wheel.mesh=mesh
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("63513a");wheel.material_override=mat;wheel.rotation.z=PI/2;wheel.position=Vector3(side*0.6,0.3,-1)*0.48;wheel.scale=Vector3.ONE*0.48;parent.add_child(wheel)
	if kind=="rail":
		freight_box(parent,Vector3(0,1.2,-1),Vector3(0.9,0.95,2),"697b85")
		freight_box(parent,Vector3(0,1.75,-1.4),Vector3(0.9,0.5,0.75),"c8d6d9")
		freight_box(parent,Vector3(0,1.3,0.4),Vector3(0.75,1.5,1),"54656a")
	elif kind=="air":
		freight_box(parent,Vector3(0,1,0),Vector3(0.65,0.4,2.7),"afbfc1")
		freight_box(parent,Vector3(0,0.9,0),Vector3(3,0.11,0.52),"bfcbd0")
		freight_box(parent,Vector3(0,1.15,-1),Vector3(0.9,0.05,0.45),"748d93")
		freight_box(parent,Vector3(0,1.4,-1.22),Vector3(0.08,0.6,0.35),"95a8ac")

static func freight_box(parent: Node3D,position: Vector3,dimensions: Vector3,color: String) -> void:
	var item:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=dimensions*0.48;item.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(color);item.material_override=mat;item.position=position*0.48;parent.add_child(item)
