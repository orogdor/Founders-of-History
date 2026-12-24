extends RefCounted
## Blender exports separate structural courses. The finished asset is one draw.
const Finish=preload("res://scripts/tower_finish.gd")
const PeriodWalls=preload("res://scripts/period_walls.gd")
const Source=preload("res://assets/domestic/early/town.glb")
const TimberForts=preload("res://assets/town_life/timber_forts.glb")
const Banks=preload("res://assets/domestic/early/outcrops.glb")
const TownAtlas=preload("res://assets/domestic/early/town.png")
const Paint=preload("res://scripts/town_craft.gdshader")
const Wood=["ffedd4","a59084","e9e9dc"]
const Stones=["fff5e3","ffd1a8","ced7da"]
static var shapes:Dictionary={}
static var materials:Dictionary={}
static var compiled:Dictionary={}

static func init()->void:
	if not shapes.is_empty():return
	# The square towers and the curtain without fixed stairs replace
	# their original stages in both detail and overview.
	for scene:PackedScene in [Source,Banks,TimberForts]:
		var library:=scene.instantiate()
		for node:MeshInstance3D in library.find_children("*","MeshInstance3D",true,false):
			shapes[str(node.name)]=node.mesh
		library.free()

static func material(variant:int)->Material:
	var v:=posmod(variant,3)
	if not materials.has(v):
		var m:=ShaderMaterial.new()
		m.shader=Paint
		m.set_shader_parameter("town",TownAtlas)
		m.set_shader_parameter("masonry",preload("res://assets/heritage/rubble.webp"))
		m.set_shader_parameter("stain",Color(Wood[v]))
		m.set_shader_parameter("wash",Color(Stones[v]))
		materials[v]=m
	return materials[v]

static func outcrop(id:String,variant:int)->MeshInstance3D:
	init()
	var clay:=id.ends_with("Clay")
	var v:=posmod(variant,3)
	var key:="clay" if clay else "stone"+str(v)
	if not materials.has(key):
		var m:=material(v).duplicate() as ShaderMaterial
		m.set_shader_parameter("wash",Color("de966f") if clay else Color(["dcdce0","cedae2","e0d6bf"][v]))
		materials[key]=m
	var bank:=MeshInstance3D.new()
	bank.name=id
	bank.mesh=shapes[id+"0"]
	bank.material_override=materials[key]
	bank.set_meta("early_parts",true)
	bank.visibility_range_end=39.
	bank.visibility_range_end_margin=2.
	var low:=MeshInstance3D.new()
	low.name="TownOverview"
	low.mesh=shapes[id+"Far0"]
	low.material_override=bank.material_override
	low.visibility_range_begin=39.
	low.visibility_range_begin_margin=2.
	bank.add_child(low)
	return bank

static func polygon_set(id:String,phase:int,far:bool)->Array:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(phase+1):
		var part:String=id+("Far" if far else "")+str(i)
		if shapes.has(part):st.append_from(shapes[part],0,Transform3D.IDENTITY)
	return st.commit_to_arrays()

static func mesh(id:String,variant:int,detail:bool,phase:=3)->ArrayMesh:
	init()
	var cache_key:=[id,variant,detail,phase]
	if compiled.has(cache_key):return compiled[cache_key]
	var a:=polygon_set(id,phase,not detail)
	var lods:Dictionary={}
	var result:=ArrayMesh.new()
	var tower:=id in ["Village","TimberTower","StoneTower","HighGate","WoodGate","StoneGate"]
	if detail and id.ends_with("Gate"):a=preload("res://scripts/gate_leaves.gd").without_leaves(a)
	if tower:Finish.early_mesh(a,id not in ["StoneTower","StoneGate"])
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods)
	result.surface_set_material(0,Finish.material(1,id not in ["StoneTower","StoneGate"],variant,detail) if tower else material(variant))
	result.set_meta("blender_town",id)
	compiled[cache_key]=result
	return result

static func create(root:Node3D,id:String,variant:int,detail:bool,at:Vector3,scale:Vector3)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=id
	piece.mesh=mesh(id,variant,detail)
	piece.scale=scale
	piece.position=at
	piece.set_meta("assembly",[id,variant,detail])
	piece.set_meta("early_parts",true)
	root.set_meta("town_structure",true)
	if detail and shapes.has(id+"Far0"):
		var proxy:=MeshInstance3D.new()
		proxy.name="TownOverview"
		proxy.mesh=mesh(id,variant,false)
		proxy.visibility_range_begin=80.
		proxy.add_to_group("town_proxy")
		piece.visibility_range_end=80.
		if id in ["Village","TimberTower","StoneTower","HighGate","WoodGate","StoneGate"]:
			proxy.custom_aabb=piece.mesh.get_aabb()
		else:
			proxy.visibility_range_begin_margin=2.
			piece.visibility_range_end_margin=2.
		piece.add_child(proxy)
	root.add_child(piece,true)
	return piece

static func change(root:Node3D,phase:int)->void:
	for child in root.get_children():
		if child.has_meta("period_wall"):
			PeriodWalls.change(child,phase)
			continue
		if not child.has_meta("assembly"):continue
		var art:Array=child.get_meta("assembly")
		child.mesh=mesh(art[0],art[1],art[2],phase)
		if child.has_node("TownOverview"):child.get_node("TownOverview").mesh=mesh(art[0],art[1],false,phase)
