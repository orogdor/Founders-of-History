extends RefCounted
## Lightweight visible goats for the pasture's actual saved herd count.
static var meshes: Dictionary={}
static var surface: StandardMaterial3D

static func part(tool: SurfaceTool,mesh: PrimitiveMesh,at: Vector3,size: Vector3,color: Color,turn:=Vector3.ZERO) -> void:
	var transform:=Transform3D(Basis.from_euler(turn).scaled(size),at)
	var arrays:=mesh.get_mesh_arrays();var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var normal_matrix:=transform.basis.inverse().transposed()
	for index in indices:
		tool.set_color(color);tool.set_normal((normal_matrix*normals[index]).normalized());tool.add_vertex(transform*vertices[index])

static func goat(variant: int) -> Mesh:
	variant=posmod(variant,3)
	if meshes.has(variant):return meshes[variant]
	if not surface:
		surface=StandardMaterial3D.new();surface.vertex_color_use_as_albedo=true;surface.roughness=.95
	var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oval:=SphereMesh.new();oval.radius=1;oval.height=2;oval.radial_segments=12;oval.rings=6
	var coat: Color=[Color("aa987a"),Color("beb9a8"),Color("806c54")][variant]
	var dark:=Color("473c31")
	part(tool,oval,Vector3(0,.82,0),Vector3(.32,.34,.63),coat)
	part(tool,oval,Vector3(0,1.05,.48),Vector3(.21,.36,.25),coat,Vector3(.24,0,0))
	part(tool,oval,Vector3(0,1.32,.68),Vector3(.17,.21,.29),coat)
	part(tool,oval,Vector3(0,1.22,.91),Vector3(.12,.10,.12),dark)
	for side in [-1,1]:
		part(tool,oval,Vector3(side*.22,1.39,.60),Vector3(.21,.055,.085),coat,Vector3(0,0,side*.18))
		part(tool,oval,Vector3(side*.148,1.37,.78),Vector3(.024,.031,.027),Color("1e211a"))
		for z in [-.42,.42]:
			var leg:=CylinderMesh.new();leg.top_radius=.075;leg.bottom_radius=.05;leg.height=.57;leg.radial_segments=7
			part(tool,leg,Vector3(side*.22,.39,z),Vector3.ONE,coat)
			part(tool,oval,Vector3(side*.22,.085,z+.03),Vector3(.078,.085,.12),dark)
		for segment in 3:
			var horn:=CylinderMesh.new();horn.bottom_radius=.055-segment*.012;horn.top_radius=.043-segment*.012;horn.height=.15;horn.radial_segments=6
			part(tool,horn,Vector3(side*.10,1.52+segment*.11,.57-segment*.07),Vector3.ONE,Color("776751"),Vector3(-.25-segment*.18,0,side*.08))
	part(tool,oval,Vector3(0,1.09,.77),Vector3(.065,.14,.065),coat.darkened(.2),Vector3(-.2,0,0))
	part(tool,oval,Vector3(0,1.02,-.64),Vector3(.055,.18,.07),coat,Vector3(-.6,0,0))
	tool.index();var mesh:=tool.commit();mesh.surface_set_material(0,surface);meshes[variant]=mesh;return mesh

static func build(building: Dictionary) -> Node3D:
	var group:=Node3D.new();group.name="PastureHerd"
	for i in 6:
		var animal:=MeshInstance3D.new();animal.mesh=goat(i);animal.name="Goat%d"%i;animal.scale=Vector3.ONE*.75
		animal.set_meta("herd_index",i);group.add_child(animal)
	return group
