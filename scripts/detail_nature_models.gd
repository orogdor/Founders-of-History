extends RefCounted

const ROCK_SHADER = preload("res://scripts/detail_rock.gdshader")
const Ground = preload("res://scripts/detail_ground_material.gd")
const NaturalSizes := {
	"stone": Vector3(0.63, 0.29, 0.54),
	"boulder": Vector3(1.72, 1.15, 1.32),
	"ledge": Vector3(2.68, 1.48, 1.64),
}
static var rocks: Dictionary = {}
static var rock_paint: ShaderMaterial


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
