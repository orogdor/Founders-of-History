extends RefCounted

static func material(color: String,metal:=false) -> StandardMaterial3D:
	var result:=StandardMaterial3D.new();result.albedo_color=Color(color);result.roughness=.65 if metal else .95;result.metallic=.45 if metal else 0.0
	return result

static func part(parent: Node3D,mesh: Mesh,at: Vector3,mat: Material) -> MeshInstance3D:
	var node:=MeshInstance3D.new();node.mesh=mesh;node.position=at;node.material_override=mat;parent.add_child(node);return node

static func equip(model: Node3D,age: int,ranged: bool) -> void:
	var skeletons:=model.find_children("*","Skeleton3D",true,false)
	if skeletons.is_empty():return
	var skeleton: Skeleton3D=skeletons[0]
	if skeleton.find_bone("hand_R")<0:return
	var hand:=BoneAttachment3D.new();hand.bone_name="hand_R";hand.name="OrcEquipment";skeleton.add_child(hand)
	model.set_meta("orc_gear",hand)
	if ranged:
		var stone:=SphereMesh.new();stone.radius=.10;stone.height=.18;stone.radial_segments=7;stone.rings=4
		part(hand,stone,Vector3(0,.06,0),material("928574"))
		return
	var handle:=CylinderMesh.new();handle.top_radius=.035;handle.bottom_radius=.045;handle.height=.6 if age==0 else .26;handle.radial_segments=7
	part(hand,handle,Vector3(0,.06,0),material("5c4330"))
	if age==0:
		var stone:=SphereMesh.new();stone.radius=.16;stone.height=.28;stone.radial_segments=7;stone.rings=4
		part(hand,stone,Vector3(0,.36,0),material("91846d"));return
	var steel:=material("a69055" if age==1 else "a8b1af",true)
	var guard:=BoxMesh.new();guard.size=Vector3(.28,.055,.07);part(hand,guard,Vector3(0,.21,0),steel)
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points:=[Vector3(-.055,.23,.018),Vector3(.055,.23,.018),Vector3(.045,.76,.018),Vector3(0,.91,0),Vector3(-.045,.76,.018),Vector3(-.055,.23,-.018),Vector3(.055,.23,-.018),Vector3(.045,.76,-.018),Vector3(-.045,.76,-.018)]
	for index in [0,1,2,0,2,4,4,2,3,6,5,8,6,8,7,7,8,3,0,5,6,0,6,1,1,6,7,1,7,2,2,7,3,8,4,3,5,0,4,5,4,8]:surface.add_vertex(points[index])
	surface.generate_normals();part(hand,surface.commit(),Vector3.ZERO,steel)
