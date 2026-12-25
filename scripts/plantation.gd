extends RefCounted
## Plants of the large vineyards, groves and fields as a walker meets them: the grown trees
## and bushes of build_trees.py with their fruit. The campaign map and the far view of the
## ground crops keep the simple shapes of resource_art.gd.
const Trees := preload("res://scripts/painted_tree_models.gd")
const Wild := preload("res://scripts/wild_flora.gd")
## The bush that people gather from; it is not part of a plantation.
const WILD_BERRY := "berry"
const GROVES := ["olive", "apple", "nut", "mulberry", "cocoa", "rubber", "vine", "banana"]
const CROPS := ["tea", "coffee", "pepper", "cane", "flax", "dyes", "wheat"]
const POST := Color("7d5f3e")
static var library: Dictionary = {}
static var paints: Dictionary = {}


static func has(kind: String, far: bool) -> bool:
	return kind in GROVES or kind in CROPS and not far


static func mesh(kind: String, variant: int, far: bool) -> ArrayMesh:
	var key := "%s:%d:%s" % [kind, posmod(variant, 3), far]
	if library.has(key): return library[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash("grove" + key)
	var bed := Wild.Bed.new()
	var made := ArrayMesh.new()
	var form := posmod(variant, 3)
	var tier := "mid" if far else "near"
	match kind:
		"olive":
			var tree := crown(made, Trees.mesh_for("olive", form + 1, tier), Vector3.ONE * .62)
			if not far: hang(bed, tree, 54, Vector3(.013, .018, .013), ["39402c", "4c5530", "6a6b38"], r)
		"apple":
			var tree := crown(made, Trees.mesh_for("orchard", form, tier), Vector3.ONE * 1.02)
			if not far: hang(bed, tree, 38, Vector3(.040, .037, .040), ["b03222", "c24a2c", "c8963c"], r)
		"mulberry":
			var tree := crown(made, Trees.mesh_for("orchard", form + 2, tier), Vector3(1.06, 1.12, 1.06))
			if not far: hang(bed, tree, 60, Vector3(.012, .021, .012), ["efe8d6", "d9b9c4", "5b2b4a"], r)
		"nut":
			var tree := crown(made, Trees.mesh_for("orchard", form, "mid") if far else Trees.plant_mesh("hazel", form), Vector3.ONE * (.95 if far else 1.45))
			if not far: hang(bed, tree, 34, Vector3(.016, .018, .016), ["a7794a", "8fa05a", "b98d58"], r)
		"berry":
			# Red fruit all over a leafy bush, so that a gatherer finds it from afar.
			var tree := crown(made, Trees.plant_mesh("tea" if far else "hazel", form), Vector3(1.0, 1.25, 1.0) if far else Vector3(.60, .50, .60))
			hang(bed, tree, 22 if far else 70, Vector3.ONE * (.034 if far else .019), ["b3202c", "c8342e", "8f1a34"], r)
		"cocoa":
			crown(made, Trees.plant_mesh("cocoa", form), Vector3.ONE)
			if not far:
				# Pods grow straight out of the stems.
				for k in 13:
					var a := k * 2.39996
					var at := Vector3(cos(a), 0, sin(a)) * r.randf_range(.18, .42) + Vector3.UP * r.randf_range(.75, 1.95)
					fruit(bed, at, Vector3(.045, .105, .045), Color(["c97a35", "b5532c", "c9a13c"][k % 3]))
		"rubber":
			crown(made, Trees.mesh_for("fig", form, tier), Vector3(.40, .50, .40))
			if not far:
				# The tapped trunk with its cup.
				for k in 4: Wild.strip(bed, [Vector3(-.13, .95 + k * .10, .232), Vector3(.13, 1.05 + k * .10, .232)], .010, Color("efe9da"), INF, r, false, Vector3.UP)
				Wild.turned(bed, Vector3(.0, .74, .29), Vector3.UP, [[0., .045], [.10, .062], [.10, .050], [.03, .0]], ["a55a38", "b8683f", "f2ede0", "f2ede0"], 8, r, 0.)
		"vine":
			crown(made, Trees.plant_mesh("trellis", form), Vector3.ONE)
			for x: float in [-1.8, 1.8]: post(bed, Vector3(x, -.1, 0), Vector3(x + r.randf_range(-.03, .03), 1.86, 0), .042, r)
			if not far:
				for y: float in [.78, 1.26, 1.70]: Wild.strip(bed, Wild.bow(Vector3(-1.8, y, 0), Vector3(1.8, y, 0), -.02, 4), .004, Color("6b6050"), INF, r, false, Vector3.UP)
				for k in 3:
					var x := -1.2 + k * 1.2
					Wild.turned(bed, Vector3(x, 0, 0), Vector3(.10, 1, .02).normalized(), [[-.05, .046], [.35, .032], [.80, .028], [1.28, .017]], ["4a382a", "5b4633", "5f4a36", "6a5440"], 6, r, .25)
				for k in 15:
					var at := Vector3(lerpf(-1.65, 1.65, (k + r.randf()) / 15.), r.randf_range(.86, 1.22), (1. if k % 2 else -1.) * r.randf_range(.10, .24))
					grapes(bed, at, r)
		"banana": banana(bed, form, far, r)
		"tea": crown(made, Trees.plant_mesh("tea", form), Vector3.ONE)
		"coffee":
			var tree := crown(made, Trees.plant_mesh("coffee", form), Vector3.ONE)
			Wild.turned(bed, Vector3.ZERO, Vector3(.05, 1, .03).normalized(), [[-.05, .030], [.5, .020], [1.25, .009]], ["57432f", "6a5440", "6f7a42"], 5, r, .1)
			hang(bed, tree, 22, Vector3(.017, .017, .017), ["a8262a", "c23a2a", "7f9a3c"], r)
		"pepper":
			crown(made, Trees.plant_mesh("coffee", form), Vector3(.52, 1.45, .52))
			post(bed, Vector3(0, -.1, 0), Vector3(.02, 2.75, 0), .045, r)
			for k in 12:
				var a := k * 2.39996
				var at := Vector3(cos(a), 0, sin(a)) * .34 + Vector3.UP * r.randf_range(.7, 2.3)
				Wild.strip(bed, [at, at - Vector3.UP * .11], .009, Color("a8432e") if k % 3 else Color("7f8f3c"), INF, r)
		"cane": cane(bed, r)
		"wheat": wheat(bed, r)
		"flax": herbs(bed, r, 22, .60, .84, Color("6f8c48"), Color("6f86d2"), .026)
		"dyes":
			# Madder, woad and indigo stand in strips; the strip is the variant.
			var look: Array = [[Color("6d8a42"), Color("b3503c"), .034, .62], [Color("7d9444"), Color("dcbc3a"), .038, .86], [Color("5f8048"), Color("5c5fae"), .032, .70]][form]
			herbs(bed, r, 20, look[3] * .72, look[3], look[0], look[1], look[2])
	if not bed.v.is_empty():
		var rest := bed.finish()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rest.surface_get_arrays(0))
		made.surface_set_material(made.get_surface_count() - 1, paint(kind))
	library[key] = made
	return made


## Fruit goes with the snow; posts and stems stay.
static func paint(kind: String) -> ShaderMaterial:
	var family := "stems" if kind in ["vine", "pepper", "banana", "rubber"] else "crop" if kind in CROPS and kind != "coffee" else "fruit"
	if not paints.has(family):
		var m: ShaderMaterial = Wild.paint("bolete").duplicate()
		m.set_shader_parameter("wilts", {"stems": 0., "crop": .8, "fruit": 1.}[family])
		m.set_shader_parameter("sway", {"stems": .05, "crop": .12, "fruit": 0.}[family])
		m.set_shader_parameter("glow", {"stems": .20, "crop": .24, "fruit": .08}[family])
		paints[family] = m
	return paints[family]


static func crown(to: ArrayMesh, source: Mesh, size: Vector3) -> Array:
	var arrays := source.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in at.size(): at[i] *= size
	arrays[Mesh.ARRAY_VERTEX] = at
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	to.surface_set_material(0, source.surface_get_material(0))
	return arrays


## Fruit hangs at the lit outside of the crown.
static func hang(bed: Wild.Bed, tree: Array, count: int, size: Vector3, inks: Array, r: RandomNumberGenerator) -> void:
	var at: PackedVector3Array = tree[Mesh.ARRAY_VERTEX]
	var paint_: PackedColorArray = tree[Mesh.ARRAY_COLOR]
	var tries := 0
	var hung := 0
	while hung < count and tries < count * 12:
		tries += 1
		var i := r.randi() % at.size()
		if paint_[i].a < .5 or paint_[i].r < .55: continue
		hung += 1
		fruit(bed, at[i] * r.randf_range(.90, .99) - Vector3.UP * size.y, size * r.randf_range(.8, 1.12), Color(inks[r.randi() % inks.size()]))


static func fruit(bed: Wild.Bed, at: Vector3, size: Vector3, ink: Color) -> void:
	var top := bed.point(at + Vector3.UP * size.y, Vector3.UP, ink.darkened(.12), 0.)
	var low := bed.point(at - Vector3.UP * size.y, Vector3.DOWN, ink.darkened(.30), 0.)
	var first := bed.v.size()
	for k in 5:
		var out := Vector3(cos(TAU * k / 5.), .12, sin(TAU * k / 5.))
		bed.point(at + out * size, out, ink.lightened(.05 * (k % 2)), 0.)
	for k in 5:
		bed.face(top, first + k, first + (k + 1) % 5)
		bed.face(low, first + (k + 1) % 5, first + k)


static func post(bed: Wild.Bed, from: Vector3, to: Vector3, wide: float, r: RandomNumberGenerator) -> void:
	var high := from.distance_to(to)
	Wild.turned(bed, from, (to - from).normalized(), [[0., wide * 1.1], [high * .5, wide], [high, wide * .92], [high + .02, .0]], [POST.darkened(.3).to_html(false), POST.to_html(false), POST.to_html(false), POST.lightened(.18).to_html(false)], 6, r, .06)


static func grapes(bed: Wild.Bed, at: Vector3, r: RandomNumberGenerator) -> void:
	var ink := Color("4d2f63").lerp(Color("7a3a66"), r.randf())
	for g in 8:
		var row := g / 3
		var a := g * 2.1
		var out := Vector3(cos(a), 0, sin(a)) * (.030 - .010 * row)
		fruit(bed, at + out - Vector3.UP * row * .034, Vector3.ONE * .021, ink.lightened(.04 * (g % 3)))


static func banana(bed: Wild.Bed, form: int, far: bool, r: RandomNumberGenerator) -> void:
	var high := 2.15 + .22 * form
	Wild.turned(bed, Vector3.ZERO, Vector3(.04, 1, .02).normalized(), [[-.05, .20], [.25, .165], [high * .55, .135], [high, .095], [high + .12, .03]], ["6b5a3a", "8a8248", "93934f", "9aa354", "a3b05a"], 6 if far else 9, r, .05)
	var foot := Vector3(.04 * high, high, .02 * high)
	var many := 7 if far else 10
	var parts := 4 if far else 7
	for k in many:
		var a := k * 2.39996 + form
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var young := float(k) / many
		var long := r.randf_range(1.9, 2.5)
		var ink := Color("6f9a3a").lerp(Color("8db14a"), r.randf()).darkened(.10 * (1. - young))
		var way := (out * lerpf(1., .25, young) + Vector3.UP * lerpf(.75, 1.5, young)).normalized()
		var p := foot + out * .05
		var rows := []
		for j in parts + 1:
			var t := float(j) / parts
			var wide := .31 * pow(maxf(0., sin(PI * clampf(.10 + .88 * t, 0., 1.))), .6) * (.18 if j == 0 else 1.)
			var up := side.cross(way).normalized()
			if up.y < 0.: up = -up
			# Wind tears the blade between its veins.
			var ragged := 1. - .16 * float(j % 2)
			var tone := ink.darkened(.12 * float(j % 2))
			var sway := .3 + .7 * t
			rows.append([bed.point(p - side * wide * ragged - up * wide * .34, up - side * .5, tone, sway), bed.point(p, up, ink.lightened(.14), sway), bed.point(p + side * wide * ragged - up * wide * .34, up + side * .5, tone.lightened(.04), sway)])
			if j > 0:
				for q in 2:
					bed.face(rows[j - 1][q], rows[j][q], rows[j - 1][q + 1])
					bed.face(rows[j - 1][q + 1], rows[j][q], rows[j][q + 1])
			p += way * long / parts
			way = (way + Vector3.DOWN * lerpf(.34, .16, young) * (1. + t)).normalized()
	var stalk := foot + Vector3(.17, -.05, .10)
	Wild.strip(bed, Wild.bow(foot, stalk + Vector3(.06, -.62, .03), .14, 4), .017, Color("7f8f42"), INF, r)
	for row in 3 if far else 5:
		for k in 5 if far else 8:
			var a := TAU * k / (5. if far else 8.) + row * .4
			var out := Vector3(cos(a), .35, sin(a)).normalized()
			fruit(bed, stalk + Vector3(.02, -.16 - row * .085, .01) + out * (.085 - row * .009), Vector3(.021, .058, .021), Color("cdb13a").lerp(Color("93a83c"), r.randf() * .7))


static func cane(bed: Wild.Bed, r: RandomNumberGenerator) -> void:
	for i in 13:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .82 * sqrt((i + .4) / 13.)
		var high := r.randf_range(2.3, 3.1)
		var top := foot + Vector3.UP * high + out * r.randf_range(.05, .35)
		Wild.strip(bed, [foot, top], .017, Color("98a14e").lerp(Color("a88f58"), r.randf()), 3., r)
		for k in 3:
			var from := foot.lerp(top, .52 + .19 * k)
			var ray := out.rotated(Vector3.UP, k * 2.2 + r.randf())
			var long := r.randf_range(.75, 1.15)
			Wild.strip(bed, [from, from + ray * long * .5 + Vector3.UP * long * .42, from + ray * long * .95 + Vector3.UP * long * .12], .042, Color("7f9a44").lerp(Color("a3ae5a"), r.randf()), 3., r, true, ray.cross(Vector3.UP))


static func wheat(bed: Wild.Bed, r: RandomNumberGenerator) -> void:
	for i in 44:
		var clump := Vector3(cos((i / 5) * 2.4), 0, sin((i / 5) * 2.4)) * .76 * sqrt((i / 5 + .4) / 9.)
		var foot := clump + Vector3(r.randf_range(-.16, .16), 0, r.randf_range(-.16, .16))
		var high := r.randf_range(.78, 1.08)
		var nod := Vector3(r.randf_range(-.12, .12), 0, r.randf_range(-.12, .12))
		var neck := foot + Vector3.UP * high + nod * .5
		Wild.strip(bed, [foot, neck], .0072, Color("b09a58").lerp(Color("c6ad66"), r.randf()), 1., r)
		Wild.strip(bed, [neck, neck + Vector3.UP * .05 + nod * .3, neck + Vector3.UP * .09 + nod], .019, Color("cda953").lerp(Color("dcbf6e"), r.randf()), 1., r, true)


static func herbs(bed: Wild.Bed, r: RandomNumberGenerator, stems: int, low: float, high: float, green: Color, ink: Color, size: float) -> void:
	for i in stems:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .72 * sqrt((i + .4) / stems)
		var top := foot + Vector3.UP * r.randf_range(low, high) + out * .08
		Wild.strip(bed, [foot, top], .0062, green, high, r)
		for k in 2:
			var ray := out.rotated(Vector3.UP, k * 2.6 + i)
			var from := foot.lerp(top, .30 + .28 * k)
			Wild.leaflet(bed, from, (ray + Vector3.UP * .8).normalized(), Vector3.UP, .20, .050, green.lightened(.06 * k), high)
		for k in 3:
			var ray := out.rotated(Vector3.UP, k * 2.1 + i)
			Wild.leaflet(bed, top + ray * size * .6 - Vector3.UP * size * k * .9, (ray + Vector3.UP * .35).normalized(), Vector3.UP, size * 2.1, size * 2.0, ink.darkened(.08 * k), high)
