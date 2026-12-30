extends RefCounted
const Materials=preload("res://scripts/painted_building_materials.gd")
const FolkCamp=preload("res://scripts/folk_camp.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
static var meshes: Dictionary={}
static var materials: Dictionary={}

static func material(kind: String,color: Color) -> Material:
	var key:=kind+color.to_html()
	if materials.has(key):return materials[key]
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=1.0
	m.albedo_texture=load("res://assets/painted/nature/limestone.png") if kind=="stone" else Materials.texture(kind,0)
	m.uv1_scale=Vector3(1.4,1.4,1.4);materials[key]=m;return m

static func rock(parent: Node3D,at: Vector3,size: Vector3,variant: int) -> void:
	var key:="rock%d"%posmod(variant,5)
	if not meshes.has(key):
		var sphere:=SphereMesh.new();sphere.radial_segments=9;sphere.rings=5;sphere.radius=1;sphere.height=2
		var arrays:=sphere.get_mesh_arrays();var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():vertices[i]*=1.0+.12*sin(vertices[i].x*13+vertices[i].z*17+variant*3)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);meshes[key]=mesh
	var node:=MeshInstance3D.new();node.mesh=meshes[key];node.material_override=material("stone",Color("a49a80"));node.position=at;node.scale=size;node.rotation.y=variant*1.72;parent.add_child(node)

static func beam(parent: Node3D,a: Vector3,b: Vector3,radius: float) -> void:
	var cylinder:=CylinderMesh.new();cylinder.top_radius=radius*.8;cylinder.bottom_radius=radius;cylinder.height=a.distance_to(b);cylinder.radial_segments=6
	var node:=MeshInstance3D.new();node.mesh=cylinder;node.material_override=material("wood",Color("907457"));parent.add_child(node)
	node.position=(a+b)*.5
	var direction:=(b-a).normalized()
	node.quaternion=Quaternion(Vector3.UP,direction)

static func build(site: Dictionary,detail: bool,plan: Dictionary={},survey: Variant=null) -> Node3D:
	var root:=Node3D.new();root.name="Lair_"+str(site.kind)
	root.set_meta("camp_kind",site.kind)
	var kind: String=site.kind
	if Village.has_life(site):
		# Orcs, goblins and trolls: their own buildings, furniture and work places (folk_camp.gd).
		var place:=Village.layout(site) if plan.is_empty() else plan
		if not detail:root.set_meta("sketch",place)
		elif kind=="troll":FolkCamp.den(root,site)
		else:FolkCamp.build(root,site,place)
		if detail and (kind=="goblin" or not site.get("cleared",false)):FolkCamp.furnish(root,site,place);FolkCamp.adorn(root,site,place,survey)
		return root
	if kind in ["dragon","wolf"]:
		var size:=1.5 if kind=="dragon" else .65 if kind=="wolf" else 1.0
		# Irregular stone arch, a recessed dark interior and a broken rock roof.
		for i in 7:
			var a:=float(i)/6*PI
			rock(root,Vector3(cos(a)*3.1,sin(a)*3.3+1,-2.5)*size,Vector3(1.5,1.8,2.4)*size,i+int(site.id))
		var inside:=MeshInstance3D.new();var opening:=SphereMesh.new();opening.radius=2.5*size;opening.height=5*size;opening.radial_segments=12;opening.rings=6
		inside.mesh=opening;inside.position=Vector3(0,1.6,-4)*size;inside.scale=Vector3(1,.9,.45)
		var dark:=StandardMaterial3D.new();dark.albedo_color=Color("20271c");dark.roughness=1;inside.material_override=dark;root.add_child(inside)
		if kind=="dragon":
			for i in 9:
				var treasure:=MeshInstance3D.new();var nugget:=SphereMesh.new();nugget.radius=.25;nugget.height=.25;nugget.radial_segments=6;nugget.rings=3;treasure.mesh=nugget
				var gold:=StandardMaterial3D.new();gold.albedo_color=Color("cfaa51");gold.metallic=.55;gold.roughness=.45;treasure.material_override=gold
				treasure.position=Vector3(sin(i*2.7)*1.8,.12,cos(i*1.7)*1.3+1);treasure.name="Treasure";root.add_child(treasure)
	elif kind in ["griffin","harpy"]:
		for i in 6:rock(root,Vector3(cos(i*TAU/6)*2,.35,sin(i*TAU/6)*1.8),Vector3(1.7,.6,1.4),i)
		for i in (22 if detail else 10):
			var a:=i*TAU/(22 if detail else 10)
			beam(root,Vector3(cos(a)*2.4,.8,sin(a)*2.4),Vector3(cos(a+.9)*2.5,.9,sin(a+.9)*2.5),.11)
	elif kind=="stone_golem":
		for i in 7:
			var a:=i*TAU/7;rock(root,Vector3(cos(a)*5,1.5,sin(a)*5),Vector3(.65,1.7,.8),i)
	elif kind in ["forest_spirit","unicorn"]:
		for i in 6:rock(root,Vector3(cos(i*TAU/6)*4,.16,sin(i*TAU/6)*4),Vector3(.6,.3,.55),i)
		for i in 12:
			var flower:=MeshInstance3D.new();var bloom:=SphereMesh.new();bloom.radius=.13;bloom.height=.2;bloom.radial_segments=5;bloom.rings=3;flower.mesh=bloom
			var petal:=StandardMaterial3D.new();petal.albedo_color=Color("dbb8dc") if i%2 else Color("ecde9b");flower.material_override=petal
			flower.position=Vector3(sin(i*2.4)*4,.15,cos(i*3.1)*4);root.add_child(flower)
	elif kind=="bog_beast":
		var patch:=MeshInstance3D.new();patch.name="MarshPool";patch.set_meta("terrain_patch",true)
		var wet:=ShaderMaterial.new();wet.shader=preload("res://assets/mythic/marsh_water.gdshader");patch.material_override=wet;root.add_child(patch)
		var reed_material:=StandardMaterial3D.new();reed_material.albedo_color=Color("66764c");reed_material.roughness=1;reed_material.cull_mode=BaseMaterial3D.CULL_DISABLED
		for i in (18 if detail else 8):
			var p:=Vector3(cos(i*2.5)*3.8,0,sin(i*2.5)*3.2);var top:=p+Vector3(.15,1.3+(i%3)*.3,.1)
			beam(root,p,top,.025)
			var tip:=MeshInstance3D.new();var head:=CapsuleMesh.new();head.radius=.07;head.height=.38;tip.mesh=head;tip.material_override=material("wood",Color("72533c"));tip.position=top;root.add_child(tip)
			var leaf:=SurfaceTool.new();leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
			for side in [-1,1]:
				for vertex: Vector3 in [p+Vector3(0,.15,0),p+Vector3(side*.6,.8,.2),p+Vector3(.04,1.1,0)]:leaf.add_vertex(vertex)
			leaf.generate_normals();var blades:=MeshInstance3D.new();blades.mesh=leaf.commit();blades.material_override=reed_material;root.add_child(blades)
	return root
