extends RefCounted
## Staged Blender walls. One surface and one shared mesh per design, used by
## the detail camera, placement ghost, inspector and world-map MultiMeshes.
const DIR:="res://assets/town_life/curtains/"
const SURFACE=preload("res://scripts/period_wall.gdshader")
const RELIEF=preload("res://assets/domestic/walls/craft_height.webp")
const Profile=preload("res://scripts/fortification_profile.gd")
const COURSES=[Vector2.ZERO,Vector2(1.34,.83),Vector2(.48,.24),Vector2(.74,.35),Vector2(.62,.32),Vector2(.29,.14),Vector2.ZERO]
static var materials:Dictionary={}
static var bands:Dictionary={}
static var models:Dictionary={}

static func design(type:String,age:int,tier:int)->String:
	if type=="palisade":
		var family:=0 if age<=1 else 1 if age<=3 else 2
		return "wood%d_%d"%[family,clampi(tier,1,3)]
	return ("rampart" if type=="reinforced_wall" else "curtain")+str(maxi(1,age))

static func material(id:String,finish:int,overview:bool)->ShaderMaterial:
	# Plan decoration supplies eight variants, the shared tower/wall
	# finish has three stains, as in TownParts.material.
	finish=posmod(finish,3)
	var age:=0 if id.begins_with("wood") else int(id.right(1))
	var key:=Vector3i(age,finish,int(overview))
	if materials.has(key):return materials[key]
	var m:=ShaderMaterial.new()
	m.shader=SURFACE
	m.set_shader_parameter("relief",RELIEF)
	m.set_shader_parameter("wood_stain",[Vector3.ONE,Vector3(.58,.52,.52),Vector3(.82,.99,1.23)][finish])
	var wash:Vector3=[Vector3.ONE,Vector3(1.09,.84,.64),Vector3(.85,.96,1.1)][finish]
	if finish==2 and age in [2,3]:wash=Vector3(1.29,1.43,1.55)
	m.set_shader_parameter("stone_wash",wash)
	m.set_shader_parameter("overview",overview)
	m.set_shader_parameter("courses",COURSES[age])
	materials[key]=m
	return m

# A wall-only overview material keeps the town-side bands off tower doors.
static func roman_overview(id:String,finish:int)->ShaderMaterial:
	var key:=[id,finish]
	if not bands.has(key):
		var m:=material(id,finish,true).duplicate() as ShaderMaterial
		m.set_shader_parameter("tile_courses",Vector2((3.8-.15)/3.,2.) if id=="curtain2" else Vector2((5.4-.15)/4.,3.))
		bands[key]=m
	return bands[key]

static func mesh(id:String,finish:int,overview:bool,phase:int)->ArrayMesh:
	# The map batches by mesh and therefore needs the material on the mesh.
	# Nearby buildings share their geometry across all three finishes.
	var variant:=finish if overview else 0
	var key:=[id,variant,overview,phase]
	if models.has(key):return models[key]
	var result:ArrayMesh
	if phase==3:
		if variant==0:
			result=load(DIR+id+("_map" if overview else "")+".res")
		else:
			result=mesh(id,0,overview,3).duplicate()
	else:
		var whole:=mesh(id,variant,overview,3)
		var cut:Vector2=whole.get_meta("phases")[phase]
		var arrays:=whole.surface_get_arrays(0)
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
			arrays[channel]=arrays[channel].slice(0,int(cut.x))
		# Godot adds a four-component tangent stream when importing normals.
		# The relief shader works in view space and needs no authored tangents.
		arrays[Mesh.ARRAY_TANGENT]=null
		arrays[Mesh.ARRAY_INDEX]=arrays[Mesh.ARRAY_INDEX].slice(0,int(cut.y))
		result=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.set_meta("blender_town",id)
	result.surface_set_material(0,material(id,variant,overview))
	models[key]=result
	return result

static func change(piece:MeshInstance3D,phase:int)->void:
	var art:Array=piece.get_meta("period_wall")
	piece.mesh=mesh(art[0],art[1],art[2],phase)
	if piece.has_node("TownOverview"):
		var proxy:MeshInstance3D=piece.get_node("TownOverview")
		proxy.mesh=mesh(art[0],art[1],true,phase)
		# Both ranges must use the exact same centre, including partial spans.
		proxy.custom_aabb=piece.mesh.get_aabb()

static func build(root:Node3D,sections:Array,id:String,finish:int,detail:bool)->void:
	root.set_meta("town_structure",true)
	root.set_meta("period_wall",true)
	for interval:Vector2 in sections:
		var length:=interval.y-interval.x
		if length<.001:continue
		var count:=maxi(1,roundi(length/7.))
		var span:=length/count
		for j in count:
			var piece:=MeshInstance3D.new()
			piece.name=id
			piece.position.x=interval.x+span*(j+.5)
			piece.scale.x=span/7.
			piece.set_meta("period_wall",[id,finish,not detail])
			piece.set_meta("early_parts",true)
			if detail:
				piece.material_override=material(id,finish,false)
				var proxy:=MeshInstance3D.new()
				proxy.name="TownOverview"
				proxy.add_to_group("town_proxy")
				var transition:=20. if OS.has_feature("mobile") else 28.
				# Independent hysteresis leaves both meshes hidden when the
				# camera first appears inside the transition band.
				piece.visibility_range_end=transition
				proxy.visibility_range_begin=transition
				if id in ["curtain2","rampart2"]:proxy.material_override=roman_overview(id,finish)
				piece.add_child(proxy)
			change(piece,3)
			root.add_child(piece,true)
