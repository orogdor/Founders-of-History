extends RefCounted
## Trees, shrubs and herbs grown by tools/heritage/build_trees.py. Every tree kind has five
## forms in four distance tiers; shrubs and herbs have two or three forms in one.

const SHADER = preload("res://scripts/painted_tree.gdshader")
const DIRECTORY := "res://assets/heritage/plants/"
## Modelled twigs, see tools/heritage/bake_leaves.py.
const TWIGS := "res://assets/heritage/leaves/"
## Baked metres of trunk, see tools/heritage/bake_bark.py.
const BARKS := "res://assets/heritage/bark/"
## Height of the closest tier in metres.
const HEIGHTS := {"oak":11.5,"lime":12.5,"birch":13.0,"maple":11.5,"willow":9.6,"olive":6.4,"fig":16.0,"pine":14.0,"spruce":14.0,"cypress":11.5,"palm":10.5,"orchard":3.7}
## Kinds that borrow the twigs and the bark of another.
const COUSINS := {"orchard":"lime"}
const TINTS := {"oak":"92a35e","lime":"9dad60","birch":"a5b86c","maple":"98ab5e","willow":"a9b578","olive":"a0a888","fig":"7f9c55","pine":"76906b","spruce":"648266","cypress":"5f7a55","palm":"91a950","orchard":"96ab58",
	"thicket":"8fa35a","heath":"8d9a6c","herbs":"86a052"}
## Low and high colour of the turning leaves, and how many of them turn.
const AUTUMN := {"oak":["7c4e28","a97e3c",.88],"lime":["b08a34","d6b854",.92],"birch":["bf962e","dcbf52",.96],"maple":["a03a24","d5843a",.96],"willow":["a5953f","c6b45c",.80],"orchard":["b0713a","d3a850",.85],"thicket":["9c5a34","c79c42",.70]}
const LEVELS := {"close":0,"near":1,"mid":2,"far":3}
static var kits: Dictionary = {}
static var meshes: Dictionary = {}
static var materials: Dictionary = {}


static func kit(kind: String) -> Resource:
	if not kits.has(kind):
		kits[kind] = load(DIRECTORY + kind + ".res")
	return kits[kind]


## One form of a tree at one distance.
static func mesh_for(kind: String, variant: int, level: String) -> Mesh:
	var mesh: ArrayMesh = kit(kind).get_meta("meshes")[variant * 4 + int(LEVELS[level])]
	if mesh.surface_get_material(0) == null:
		mesh.surface_set_material(0,tree_material(kind))
	return mesh


## The world map asks for the same forms.
static func baked(kind: String, variant: int, level: String) -> Mesh:
	return mesh_for(kind, variant, level)


## A shrub or herb of the undergrowth.
static func plant_mesh(kind: String, variant: int) -> Mesh:
	var forms: Array = kit(kind).get_meta("meshes")
	var mesh: ArrayMesh = forms[posmod(variant, forms.size())]
	if mesh.surface_get_material(0) == null:
		mesh.surface_set_material(0,tree_material(str(kit(kind).get_meta("atlas"))))
	return mesh


## The leaves name the material; shrubs that share a picture share it too.
static func tree_material(kind: String) -> ShaderMaterial:
	if not materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var twig: String = COUSINS.get(kind,kind)
		material.set_shader_parameter("leaves",load(TWIGS + twig + ".webp"))
		material.set_shader_parameter("leaf_shape",load(TWIGS + twig + "_shape.webp"))
		var skin := twig if HEIGHTS.has(twig) else "maple"
		material.set_shader_parameter("bark",load(BARKS + skin + ".webp"))
		material.set_shader_parameter("bark_shape",load(BARKS + skin + "_shape.webp"))
		material.set_shader_parameter("foliage_tint",Color(TINTS[kind]))
		material.set_shader_parameter("moss",.0 if kind in ["olive","cypress","palm","heath"] else .35 if kind in ["birch","pine"] else .8)
		if AUTUMN.has(kind):
			var turn: Array = AUTUMN[kind]
			material.set_shader_parameter("autumn_low",Color(turn[0]))
			material.set_shader_parameter("autumn_high",Color(turn[1]))
			material.set_shader_parameter("turns",turn[2])
			material.set_shader_parameter("sheds",.84)
		materials[kind] = material
	return materials[kind]


## The strewn tufts of the ground cover are the same grass as the close field.
static func grass_mesh(tall: bool) -> Mesh:
	var key := "tall_grass" if tall else "short_grass"
	if meshes.has(key):
		return meshes[key]
	var meadow := preload("res://scripts/near_meadow.gd")
	var mesh: ArrayMesh = meadow.mesh("tall" if tall else "turf").duplicate()
	mesh.surface_set_material(0, meadow.paint(98.0))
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
