extends RefCounted
const Materials=preload("res://scripts/painted_building_materials.gd")
static var meshes: Dictionary={}
static var materials: Dictionary={}

static func hide_material(variant: int) -> StandardMaterial3D:
	var key:="hide:%d"%posmod(variant,3)
	if materials.has(key):return materials[key]
	var noise:=FastNoiseLite.new();noise.seed=813+variant;noise.frequency=.08;noise.fractal_octaves=3
	var colors:=Gradient.new();colors.set_color(0,Color("776044"));colors.set_color(1,Color("c3a77a"))
	var texture:=NoiseTexture2D.new();texture.width=256;texture.height=256;texture.noise=noise;texture.color_ramp=colors;texture.seamless=true
	var skin:=StandardMaterial3D.new();skin.albedo_texture=texture;skin.roughness=1;skin.cull_mode=BaseMaterial3D.CULL_DISABLED;materials[key]=skin
	return skin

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

static func tent(parent: Node3D,at: Vector3,variant: int,settled: bool,age: int,detail: bool) -> void:
	var home:=Node3D.new();home.position=at;home.rotation.y=variant*1.13;home.set_meta("ground_home",true);parent.add_child(home)
	if settled:
		if age>0 and detail:
			var plan: Dictionary=preload("res://scripts/house_period_styles.gd").get_plan("house@%d"%clampi(age,1,6)).duplicate(true)
			var house:=preload("res://scripts/house_plan_model.gd").from_design(plan,variant,true)
			house.scale=Vector3.ONE;home.add_child(house);Materials.apply_stock(house,variant);Materials.apply_relief(house)
			return
		var mesh: Mesh=preload("res://scripts/stone_map_dwelling.gd").new().dwelling("house",Materials.world_material())
		var hut:=MeshInstance3D.new();hut.mesh=mesh;home.add_child(hut)
		if age>=2:
			for i in 6:rock(home,Vector3(cos(i*TAU/6)*2.1,.3,sin(i*TAU/6)*2.1),Vector3(.65,.4,.55),i)
		return
	var canvas:=SurfaceTool.new();canvas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var peak:=Vector3(.15,3.8,0)
	for i in 10:
		if i in [2,3]:continue # Open entrance, not a painted black square.
		var a:=Vector3(cos(i*TAU/10)*2.8,.12,sin(i*TAU/10)*2.35)
		var b:=Vector3(cos((i+1)*TAU/10)*2.8,.12,sin((i+1)*TAU/10)*2.35)
		for vertex in [[a,Vector2(0,1)],[peak,Vector2(.5,0)],[b,Vector2(1,1)]]:
			canvas.set_uv(vertex[1]);canvas.add_vertex(vertex[0])
		beam(home,a,peak+Vector3(.1,.45,.05),.065)
	canvas.generate_normals()
	var hide:=MeshInstance3D.new();hide.mesh=canvas.commit()
	var skin:=hide_material(variant)
	skin.cull_mode=BaseMaterial3D.CULL_DISABLED;hide.material_override=skin;home.add_child(hide)
	for i in 5:rock(home,Vector3(cos(i*TAU/5)*2.9,.12,sin(i*TAU/5)*2.5),Vector3(.2,.15,.25),i)

static func build(site: Dictionary,detail: bool) -> Node3D:
	var root:=Node3D.new();root.name="Lair_"+str(site.kind)
	var kind: String=site.kind
	if kind=="orc":
		for i in (4 if detail else 3):
			var angle:=i*TAU/4+.4
			var spread:=1.35 if detail and site.get("settled",false) and int(site.get("age",0))>0 else 1.0
			tent(root,Vector3(cos(angle)*10*spread,0,sin(angle)*9*spread),i,site.get("settled",false),int(site.get("age",0)),detail)
		for i in 8:rock(root,Vector3(cos(i*TAU/8)*1.6,.15,sin(i*TAU/8)*1.6),Vector3(.38,.3,.3),i)
		for i in 3:beam(root,Vector3(-1,.3,i*.4-.4),Vector3(1,.3,-i*.4+.4),.15)
		if detail:
			var fire:=preload("res://scripts/mythic_effects.gd").fire(.65);fire.position.y=.35;root.add_child(fire)
	elif kind in ["goblin","dragon","troll","wolf"]:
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
