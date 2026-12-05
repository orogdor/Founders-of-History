extends RefCounted

const SHADER = preload("res://scripts/painted_tree.gdshader")
const Painted = preload("res://scripts/painted_building_materials.gd")
const HEIGHTS := {"oak":16.76573,"lime":20.28008,"birch":18.25661,"pine":18.16921,"spruce":18.09630,"palm":13.54984}
const DIRECTORY := "res://assets/cosmo-trees/"
const CARDS := {"oak":"01","lime":"04","birch":"01","pine":"07","spruce":"06","palm":"05"}
const TINTS := {"oak":"92a35e","lime":"9dad60","birch":"a5b86c","pine":"76906b","spruce":"648266","palm":"91a950"}
const LEVELS := {"near":0,"mid":1,"far":2}
static var meshes: Dictionary = {}
static var libraries: Dictionary = {}
static var materials: Dictionary = {}


static func mesh_for(kind: String, variant: int, level: String) -> Mesh:
	if not libraries.has(kind):
		libraries[kind] = load(DIRECTORY + kind + ".res")
	var library: MeshLibrary = libraries[kind]
	var mesh := library.get_item_mesh(variant * 3 + int(LEVELS[level])) as ArrayMesh
	if mesh.surface_get_material(0) == null:
		mesh.surface_set_material(0,tree_material(kind))
	return mesh


static func tree_material(kind: String) -> ShaderMaterial:
	if not materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var sheet:=DIRECTORY+"branchlet_"+String(CARDS[kind])
		material.set_shader_parameter("leaves",load(sheet+".res"))
		if ResourceLoader.exists(sheet+"_height.res"):
			material.set_shader_parameter("leaf_height",load(sheet+"_height.res"))
			material.set_shader_parameter("has_leaf_height",true)
		material.set_shader_parameter("bark_color",Painted.atlas(Painted.BARK))
		material.set_shader_parameter("foliage_tint",Color(TINTS[kind]))
		material.set_shader_parameter("bark_tint",Color("d4c8ad" if kind=="birch" else "796046"))
		materials[kind] = material
	return materials[kind]


static func grass_mesh(tall: bool) -> Mesh:
	var key := "tall_grass" if tall else "short_grass"
	if meshes.has(key):
		return meshes[key]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass_material := ShaderMaterial.new()
	grass_material.shader = preload("res://scripts/painted_grass_blades.gdshader")
	builder.set_material(grass_material)
	for index in (7 if tall else 9):
		var angle := 2.39996 * index
		var ray := Vector3(cos(angle),0,sin(angle))
		var side := ray.cross(Vector3.UP)
		var growth := 0.69 + 0.30 * sin(index*8.71+1.1)
		var height := (0.43 if tall else 0.28) * growth
		var width := (0.019 if tall else 0.024) * (0.65 + 0.27*cos(index*5.1))
		var start := ray * (0.026 + 0.009 * (index%3))
		var middle := start + ray*height*0.31 + Vector3.UP*height*0.57
		var tip := start + ray*height*0.78 + Vector3.UP*height
		var color := Color("71834b").lerp(Color("a2aa69"),0.5+0.5*sin(index*2.9))
		var a := start-side*width*0.51
		var b := start+side*width*0.51
		var c := middle-side*width
		var d := middle+side*width
		var facing := (Vector3.UP-ray*0.42).normalized()
		quad(builder,a,b,c,d,facing,color,true)
		triangle(builder,c,d,tip,facing,color.lightened(0.08))
		quad(builder,a,b,c,d,-facing,color.darkened(0.12),true)
		triangle(builder,c,d,tip,-facing,color)
	var mesh := builder.commit()
	meshes[key] = mesh
	return mesh


static func quad(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,normal: Vector3,tint: Color,leaf: bool) -> void:
	tint.a=1.0 if leaf else 0.0
	triangle(out,a,b,c,normal,tint)
	triangle(out,c,b,d,normal,tint)


static func triangle(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,normal: Vector3,tint: Color) -> void:
	var face := (c-a).cross(b-a)
	if face.length_squared()<0.0000001:return
	var positions := [a,b,c] if face.dot(normal)>=0.0 else [a,c,b]
	for position in positions:
		out.set_normal(normal)
		out.set_color(tint)
		out.add_vertex(position)
