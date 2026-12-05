extends RefCounted

const ROCK_SHADER = preload("res://scripts/detail_rock.gdshader")
const LEAF_SHADER = preload("res://scripts/detail_foliage.gdshader")
const SHRUB_SHADER = preload("res://scripts/detail_understory.gdshader")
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
static var shrub_paint: ShaderMaterial
static var leaf_paint: Texture2D


static func rock_mesh(kind: String, variant: int) -> Mesh:
	var key := "%s:%d" % [kind, variant]
	if rocks.has(key):
		return rocks[key]
	if rock_paint == null:
		rock_paint = ShaderMaterial.new()
		rock_paint.shader = ROCK_SHADER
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
	if shrub_paint == null:
		shrub_paint = ShaderMaterial.new()
		shrub_paint.shader = SHRUB_SHADER
		shrub_paint.set_shader_parameter("leaves", load(Ground.NATURE_ART + "undergrowth.png"))
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(shrub_paint)
	var random := RandomNumberGenerator.new()
	random.seed = 20681 + variant * 2439
	for branch in 9:
		var yaw := TAU * float(branch) / 9.0 + random.randf_range(-0.19, 0.22)
		var direction := Vector3(cos(yaw),0,sin(yaw))
		var spread := random.randf_range(0.52,0.88)
		var height := random.randf_range(0.39,0.76)
		for node in 6:
			var t := (float(node) + 1.0) / 6.0
			var position := direction * (spread*t*t) + Vector3.UP * (0.09+height*t)
			for side: float in [-1.0,1.0]:
				var angle := yaw + side * random.randf_range(0.55,1.15)
				var blade := Vector3(cos(angle),random.randf_range(0.07,0.34),sin(angle)).normalized()
				var size := random.randf_range(0.14,0.24)*(1.05-0.30*t)
				leaf_spray(builder,position,blade,size,t)
	var mesh := builder.commit()
	shrubs[variant] = mesh
	return mesh


static func leaf_spray(out: SurfaceTool, origin: Vector3, direction: Vector3, length: float, tint: float) -> void:
	var width := direction.cross(Vector3.UP).normalized()*length*0.56
	var raised := origin + direction*length*0.51 + Vector3.UP*length*0.13
	var tip := origin + direction*length
	var corners := [origin, raised-width, raised+width, tip]
	var coordinates := [Vector2(0.5,1),Vector2(0,0.52),Vector2(1,0.52),Vector2(0.5,0)]
	for index: int in [0,1,2,2,1,3]:
		out.set_color(Color(tint,tint,tint))
		out.set_normal(Vector3.UP.lerp(direction,0.28).normalized())
		out.set_uv(coordinates[index])
		out.add_vertex(corners[index])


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
