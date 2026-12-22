extends RefCounted

const ROCK_SHADER = preload("res://scripts/detail_rock.gdshader")
const LEAF_SHADER = preload("res://scripts/detail_foliage.gdshader")
const Ground = preload("res://scripts/detail_ground_material.gd")
const Relief = preload("res://scripts/hd_texture_relief.gd")
const NaturalSizes := {
	"stone": Vector3(0.63, 0.29, 0.54),
	"boulder": Vector3(1.72, 1.15, 1.32),
	"ledge": Vector3(2.68, 1.48, 1.64),
}
static var rocks: Dictionary = {}
static var shrubs: Dictionary = {}
static var rock_paint: ShaderMaterial
static var leaf_paint: Texture2D


static func rock_mesh(kind: String, variant: int) -> Mesh:
	var key := "%s:%d" % [kind, variant]
	if rocks.has(key):
		return rocks[key]
	if rock_paint == null:
		rock_paint = ShaderMaterial.new()
		rock_paint.shader = ROCK_SHADER
		preload("res://scripts/ground_layers.gd").bind(rock_paint)
		rock_paint.set_shader_parameter("limestone", load(Ground.NATURE_ART + "limestone.png"))
		rock_paint.set_shader_parameter("moss", load(Ground.NATURE_ART + "wild_grass.png"))
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_material(rock_paint)
	var random := RandomNumberGenerator.new()
	random.seed = 98341 + variant * 9187 + kind.hash()
	var size: Vector3 = NaturalSizes[kind]
	fracture(out, Vector3.ZERO, size, random)
	if kind == "ledge":
		fracture(out, Vector3(size.x * 0.64, -0.10, size.z * 0.43), size * Vector3(0.66, 0.63, 0.76), random)
		fracture(out, Vector3(-size.x * 0.73, -0.09, -size.z * 0.26), size * Vector3(0.62, 0.77, 0.64), random)
	var mesh := out.commit()
	mesh = preload("res://scripts/weathered_rock.gd").carve(mesh)
	rocks[key] = mesh
	return mesh


static func foliage(original: StandardMaterial3D, level: String, species: String) -> ShaderMaterial:
	if leaf_paint == null:
		leaf_paint = load(Ground.NATURE_ART + "undergrowth.png")
	var material := ShaderMaterial.new()
	material.shader = LEAF_SHADER
	material.set_shader_parameter("cutout_leaves", original.albedo_texture)
	Relief.bind_shader(material,original.albedo_texture,&"leaf_height")
	material.set_shader_parameter("cutoff", 0.36 if level == "near" else 0.29)
	material.set_shader_parameter("leaf_paint", leaf_paint)
	var species_tint: Color = {
		"oak": Color("eddfbd"), "lime": Color("f1ebba"), "birch": Color("f1edb2"),
		"spruce": Color("cae0d4"), "pine": Color("dae4c8"), "palm": Color("dceba9"),
	}.get(species, Color.WHITE)
	material.set_shader_parameter("species_tint", species_tint)
	return material


static func shrub_mesh(variant: int) -> Mesh:
	if shrubs.has(variant):
		return shrubs[variant]
	# Hazel, birch and oak scrub from the same modelled twigs as the crowns.
	var trees := preload("res://scripts/painted_tree_models.gd")
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(trees.tree_material(["lime", "birch", "oak"][variant % 3]))
	var random := RandomNumberGenerator.new()
	random.seed = 20681 + variant * 2439
	for branch in 17:
		var yaw := TAU * float(branch) * 0.382 + random.randf_range(-0.2, 0.2)
		var lean := lerpf(0.12, 1.12, sqrt(float(branch) / 16.0)) + random.randf_range(-0.1, 0.1)
		var way := Vector3(cos(yaw) * sin(lean), cos(lean), sin(yaw) * sin(lean))
		var length := random.randf_range(0.58, 0.86) * (1.08 - 0.22 * lean)
		var foot := Vector3(cos(yaw), 0, sin(yaw)) * random.randf_range(0.0, 0.16) + Vector3.UP * random.randf_range(-0.05, 0.10)
		twig_card(builder, foot, way, length, random)
	var mesh := builder.commit()
	shrubs[variant] = mesh
	return mesh


## One drooping card with a twig on it: two folded strips of three spans.
static func twig_card(out: SurfaceTool, foot: Vector3, way: Vector3, length: float, random: RandomNumberGenerator) -> void:
	var across := way.cross(Vector3.UP).normalized().rotated(way, random.randf_range(-0.7, 0.7)) * length * 0.33
	var fold := way.cross(across).normalized() * length * 0.07
	if fold.y < 0.0: fold = -fold
	var rows := []
	for k in 4:
		var t := k / 3.0
		var at := foot + way * length * t + Vector3.DOWN * length * 0.20 * t * t
		rows.append([at - across - fold, at, at + across - fold])
	for k in 3:
		for side in 2:
			for corner: Vector2i in [Vector2i(k, side), Vector2i(k + 1, side), Vector2i(k, side + 1), Vector2i(k, side + 1), Vector2i(k + 1, side), Vector2i(k + 1, side + 1)]:
				var p: Vector3 = rows[corner.x][corner.y]
				out.set_color(Color(clampf(0.35 + p.length() * 0.8, 0.4, 1.0), 1, 1, 1))
				out.set_normal((p.normalized() * 0.6 + Vector3.UP * 0.7).normalized())
				out.set_uv(Vector2(corner.y * 0.5, 1.0 - corner.x / 3.0))
				out.add_vertex(p)


static func fracture(out: SurfaceTool, origin: Vector3, size: Vector3, random: RandomNumberGenerator) -> void:
	var count := random.randi_range(6, 8)
	var rotation := random.randf_range(-0.25, 0.25)
	var rim := PackedVector3Array()
	for edge in count:
		var angle := TAU * (float(edge) + random.randf_range(-0.14, 0.14)) / count + rotation
		rim.append(Vector3(cos(angle), random.randf_range(-0.19, 0.19), sin(angle)) * random.randf_range(0.76, 1.1))
	var tiers := [Vector2(-0.26, 0.88), Vector2(0.18, 1.0), Vector2(0.65, 0.81), Vector2(1.0, 0.53)]
	var rows: Array[PackedVector3Array] = []
	var shear := random.randf_range(-0.32, 0.27)
	for tier: Vector2 in tiers:
		var row := PackedVector3Array()
		for point in rim:
			var xy := Vector3(point.x * tier.y + tier.x * shear, tier.x + point.y * 0.62, point.z * tier.y - tier.x * shear * 0.45)
			row.append(origin + xy * size)
		rows.append(row)
	for level in range(rows.size() - 1):
		for edge in count:
			var next := (edge + 1) % count
			var a := rows[level][edge]
			var b := rows[level][next]
			var c := rows[level + 1][edge]
			var d := rows[level + 1][next]
			var facing := ((a + b + c + d) / 4.0 - origin) * Vector3(1.0, 0.11, 1.0)
			add_face(out, a, b, c, facing)
			add_face(out, c, b, d, facing)
	var cap := origin + Vector3(shear * size.x, size.y * 0.97, -shear * size.z * 0.46)
	for edge in count:
		add_face(out, rows.back()[edge], rows.back()[(edge + 1) % count], cap, Vector3.UP)


static func add_face(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var reverse := normal.dot(facing) < 0.0
	if reverse:
		normal = -normal
	for vertex: Vector3 in ([a, c, b] if reverse else [a, b, c]):
		out.set_normal(normal)
		out.add_vertex(vertex)
