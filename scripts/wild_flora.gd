extends RefCounted
## Flowers, mushrooms, fallen leaves and shore plants at their natural size. One mesh is a
## small colony, so that a walker meets groups and not single plants. Appearance only.
const PAINT := preload("res://scripts/wild_flora.gdshader")
## Petals: number, length, width, how far they close (radians), radius of the heart, two
## petal colours, heart colour. Stems: number, lowest and highest, heads on each. Metres.
const FLOWERS := {
	"ox_eye": {"petals": 16, "long": .0185, "wide": .0062, "cup": -.06, "core": .0088, "ink": ["f4f0e6", "e9e4d6"], "heart": "d9a21c", "stems": 9, "high": [.26, .54], "heads": 1, "leaves": 3},
	"buttercup": {"petals": 5, "long": .0125, "wide": .0125, "cup": .50, "core": .0042, "ink": ["ecc41c", "f3d638"], "heart": "a99326", "stems": 9, "high": [.20, .44], "heads": 3, "leaves": 4},
	"bellflower": {"bell": .017, "ink": ["8068ba", "9a82cc"], "heart": "e6dcc2", "stems": 7, "high": [.24, .50], "heads": 4, "leaves": 3},
	"poppy": {"petals": 4, "long": .034, "wide": .042, "cup": .62, "core": .0085, "ink": ["b1291b", "c93c26"], "heart": "201b1d", "stems": 8, "high": [.28, .56], "heads": 1, "leaves": 4},
	"cornflower": {"petals": 9, "long": .019, "wide": .0098, "cup": .42, "core": .0070, "ink": ["3f62bd", "5b7dd0"], "heart": "553887", "stems": 9, "high": [.30, .60], "heads": 2, "leaves": 3},
	"clover": {"ball": .0125, "ink": ["b65a80", "d08aa8"], "heart": "e2b9c6", "stems": 13, "high": [.10, .24], "heads": 1, "leaves": 2, "trefoil": true},
	"anemone": {"petals": 6, "long": .0165, "wide": .0100, "cup": .22, "core": .0042, "ink": ["f3f0ee", "e7dfe5"], "heart": "c6b246", "stems": 17, "high": [.08, .17], "heads": 1, "leaves": 3, "whorl": true},
	"hepatica": {"petals": 7, "long": .0125, "wide": .0076, "cup": .15, "core": .0038, "ink": ["5862bd", "7a80d2"], "heart": "e5e2da", "stems": 15, "high": [.06, .12], "heads": 1, "leaves": 3, "whorl": true},
	"cowslip": {"bell": .0105, "ink": ["e3bd2e", "efd052"], "heart": "d8842a", "stems": 6, "high": [.13, .24], "heads": 7, "leaves": 3, "rosette": true},
	"campion": {"petals": 5, "long": .0140, "wide": .0120, "cup": .10, "core": .0034, "ink": ["c4568a", "d97fa8"], "heart": "efd3de", "stems": 7, "high": [.28, .52], "heads": 3, "leaves": 4},
	"parsley": {"umbel": .055, "ink": ["efeee4", "e2e4d4"], "heart": "c9cfa8", "stems": 5, "high": [.62, 1.02], "heads": 3, "leaves": 5},
}
## What blooms where. The place in the list is the hue the far meadow shows there.
const MEADOW := ["ox_eye", "buttercup", "bellflower", "clover", "cornflower", "poppy"]
const WOODLAND := ["anemone", "cowslip", "hepatica", "campion", "bellflower", "anemone"]
const FUNGI := ["bolete", "amanita", "chanterelle"]
const SHORE := ["marram", "sea_thrift", "alpine_bloom"]
const TYPES := ["bolete", "amanita", "chanterelle", "marram", "sea_thrift", "alpine_bloom", "heather", "leaf_litter"]
static var meshes: Dictionary = {}
static var paints: Dictionary = {}


## Vertex colours are linear; alpha is the way up the plant, which the wind follows.
class Bed:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func point(p: Vector3, normal: Vector3, ink: Color, sway: float) -> int:
		v.append(p)
		n.append(normal.normalized())
		var tone := ink.srgb_to_linear()
		tone.a = clampf(sway, 0., 1.)
		c.append(tone)
		return v.size() - 1

	func face(a: int, b: int, d: int) -> void:
		ix.append_array([a, b, d])

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


static func has(kind: String) -> bool:
	return kind in TYPES or kind.begins_with("flower_") and FLOWERS.has(kind.trim_prefix("flower_"))


## light: fewer stems and simpler heads, for colonies strewn over a whole tile.
static func mesh_for(kind: String, light := false) -> ArrayMesh:
	var key := kind + (":light" if light and kind.begins_with("flower_") else "")
	if not meshes.has(key):
		var bed := Bed.new()
		var r := RandomNumberGenerator.new()
		r.seed = hash("wild" + kind)
		if kind.begins_with("flower_"): flowers(bed, simple(FLOWERS[kind.trim_prefix("flower_")]) if light else FLOWERS[kind.trim_prefix("flower_")], r)
		else:
			match kind:
				"leaf_litter": litter(bed, r)
				"marram": marram(bed, r)
				"sea_thrift": thrift(bed, r)
				"alpine_bloom": alpine(bed, r)
				"heather": heather(bed, r)
				_: fungi(bed, kind, r)
		meshes[key] = bed.finish()
		meshes[key].surface_set_material(0, paint(kind))
	return meshes[key]


static func simple(spec: Dictionary) -> Dictionary:
	var out := spec.duplicate()
	out.stems = ceili(int(spec.stems) * .62)
	out.heads = mini(int(spec.heads), 2 if not spec.has("rosette") else 4)
	out.leaves = 1
	out.plain = true
	if int(spec.get("petals", 0)) > 9:
		out.petals = 8
		out.wide = float(spec.wide) * 1.9
	return out


## reach: colonies close to the camera sink into the turf at the edge of their field.
static func paint(kind: String, reach := 0.) -> ShaderMaterial:
	var family := "litter" if kind == "leaf_litter" else "fungi" if kind in FUNGI else "shore" if kind in SHORE + ["heather"] else "flower"
	var key := "%s:%.0f" % [family, reach]
	if not paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = PAINT
		m.set_shader_parameter("sway", {"litter": 0., "fungi": 0., "shore": .16, "flower": .11}[family])
		m.set_shader_parameter("glow", {"litter": .10, "fungi": .06, "shore": .16, "flower": .34}[family])
		m.set_shader_parameter("wilts", .35 if family == "shore" else 1.)
		m.set_shader_parameter("turns", 1. if family == "litter" else 0.)
		m.set_shader_parameter("reach", reach)
		paints[key] = m
	return paints[key]


# ------------------------------------------------------------------ parts
static func side_of(way: Vector3, r: RandomNumberGenerator) -> Vector3:
	return way.cross(Vector3(cos(r.randf() * TAU), .21, sin(r.randf() * TAU))).normalized()


## A stem or a narrow leaf: a strip with a line of points, wide in the middle for leaves.
static func strip(bed: Bed, line: Array, wide: float, ink: Color, top: float, r: RandomNumberGenerator, leaf := false, across := Vector3.ZERO) -> void:
	var way: Vector3 = line[-1] - line[0]
	var side := across.normalized() if across != Vector3.ZERO else side_of(way, r)
	var out := way.cross(side).normalized()
	if out.y < 0.: out = -out
	var last := -1
	for k in line.size():
		var t := float(k) / (line.size() - 1)
		var w := wide * (sin(PI * (.16 + .80 * t)) if leaf else 1. - .45 * t)
		var p: Vector3 = line[k]
		var tone := ink.darkened(.34 * (1. - t))
		var sway := clampf(p.y / top, 0., 1.)
		var first := bed.point(p - side * w, out - side * .6, tone, sway)
		if leaf and k == line.size() - 1:
			bed.face(last, first, last + 1)
			break
		bed.point(p + side * w, out + side * .6, tone.lightened(.04), sway)
		if last >= 0:
			bed.face(last, first, last + 1)
			bed.face(last + 1, first, first + 1)
		last = first


static func bow(foot: Vector3, tip: Vector3, lift: float, parts: int) -> Array:
	var line := []
	for k in parts + 1:
		var t := float(k) / parts
		line.append(foot.lerp(tip, t) + Vector3.UP * lift * 4. * t * (1. - t))
	return line


## Open flower: separate petals around a raised heart.
static func corolla(bed: Bed, at: Vector3, up: Vector3, spec: Dictionary, ink: Color, turn: float, top: float, size: float) -> void:
	var x := up.cross(Vector3(.31, .2, .93)).normalized()
	var z := x.cross(up)
	var core := float(spec.core) * size
	var long := float(spec.long) * size
	var wide := float(spec.wide) * size * .5
	var many := int(spec.petals)
	var sway := clampf(at.y / top, 0., 1.)
	for k in many:
		var a := turn + TAU * k / many
		var out := x * cos(a) + z * sin(a)
		var side := x * -sin(a) + z * cos(a)
		var close := float(spec.cup) + .10 * sin(k * 5.1 + turn)
		var rise := out * cos(close) + up * sin(close)
		var lie := (up * cos(close) - out * sin(close)).normalized()
		var tone := ink.darkened(.05 * (k % 3))
		var root := bed.point(at + out * core * .7, lie, tone.darkened(.22), sway)
		var left := bed.point(at + out * core * .7 + rise * long * .62 - side * wide, lie - side * .3, tone, sway)
		var right := bed.point(at + out * core * .7 + rise * long * .62 + side * wide, lie + side * .3, tone, sway)
		bed.face(root, left, right)
		if many <= 7:
			# Broad petals end round.
			var bend := (rise * .92 - up * .25 * sin(close + .3)).normalized()
			var far := at + out * core * .7 + rise * long * .62 + bend * long * .38
			var p := bed.point(far - side * wide * .52, lie, tone.lightened(.05), sway)
			var q := bed.point(far + side * wide * .52, lie, tone.lightened(.05), sway)
			bed.face(left, p, right)
			bed.face(right, p, q)
		else:
			var end := bed.point(at + out * core * .7 + rise * long - up * long * .06, lie, tone.lightened(.05), sway)
			bed.face(left, end, right)
	button(bed, at, up, core, core * .62, Color(spec.heart), sway, 5 if spec.has("plain") else 7)


static func button(bed: Bed, at: Vector3, up: Vector3, wide: float, high: float, ink: Color, sway: float, sides := 7) -> void:
	var x := up.cross(Vector3(.31, .2, .93)).normalized()
	var z := x.cross(up)
	var peak := bed.point(at + up * high, up, ink.lightened(.10), sway)
	var first := bed.v.size()
	for k in sides:
		var out := x * cos(TAU * k / sides) + z * sin(TAU * k / sides)
		bed.point(at + out * wide + up * high * .10, out + up * .5, ink.darkened(.20), sway)
	for k in sides: bed.face(peak, first + k, first + (k + 1) % sides)


static func bell(bed: Bed, at: Vector3, down: Vector3, size: float, ink: Color, heart: Color, top: float) -> void:
	var x := down.cross(Vector3(.31, .2, .93)).normalized()
	var z := x.cross(down)
	var sway := clampf(at.y / top, 0., 1.)
	var rows := [[0., .30, ink.darkened(.18)], [.62, .54, ink], [1.10, .92, ink.lightened(.08)]]
	var first := bed.v.size()
	for row: Array in rows:
		for k in 5:
			var a := TAU * k / 5.
			var out := x * cos(a) + z * sin(a)
			bed.point(at + down * size * float(row[0]) + out * size * float(row[1]), out - down * .2, row[2], sway)
	for j in 2:
		for k in 5:
			var a := first + j * 5 + k
			var b := first + j * 5 + (k + 1) % 5
			bed.face(a, a + 5, b)
			bed.face(b, a + 5, b + 5)
	button(bed, at + down * size * .55, down, size * .16, size * .5, heart, sway)


static func ball(bed: Bed, at: Vector3, size: float, low: Color, high: Color, top: float) -> void:
	var sway := clampf(at.y / top, 0., 1.)
	var peak := bed.point(at + Vector3.UP * size * 1.05, Vector3.UP, high, sway)
	var first := bed.v.size()
	for j in 3:
		var tilt := [.75, 0., -.8][j] as float
		for k in 7:
			var a := TAU * (k + .5 * (j % 2)) / 7.
			var out := Vector3(cos(a) * cos(tilt), sin(tilt), sin(a) * cos(tilt))
			# The florets stand out of the outline.
			bed.point(at + out * size * (1.10 if k % 2 == 0 else .92), out, low.lerp(high, .5 + .5 * sin(tilt)), sway)
	for k in 7: bed.face(peak, first + k, first + (k + 1) % 7)
	for j in 2:
		for k in 7:
			var a := first + j * 7 + k
			var b := first + j * 7 + (k + 1) % 7
			bed.face(a, a + 7, b)
			bed.face(b, a + 7, b + 7)


static func leaflet(bed: Bed, foot: Vector3, way: Vector3, up: Vector3, long: float, wide: float, ink: Color, top: float) -> void:
	var side := way.cross(up).normalized()
	var sway := clampf(foot.y / top, 0., 1.)
	var a := bed.point(foot, up, ink.darkened(.25), sway)
	var b := bed.point(foot + way * long * .55 - side * wide * .5 + up * wide * .10, up - side * .4, ink, sway)
	var d := bed.point(foot + way * long * .55 + side * wide * .5 + up * wide * .10, up + side * .4, ink.lightened(.05), sway)
	var e := bed.point(foot + way * long - up * long * .10, up, ink, sway)
	bed.face(a, b, d)
	bed.face(b, e, d)


# ---------------------------------------------------------------- flowers
static func flowers(bed: Bed, spec: Dictionary, r: RandomNumberGenerator) -> void:
	var stems := int(spec.stems)
	var top := float(spec.high[1])
	var spread := .15 + .021 * stems
	for s in stems:
		var a := s * 2.39996 + r.randf_range(-.4, .4)
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * spread * sqrt((s + .35) / stems) * r.randf_range(.75, 1.15) - Vector3.UP * .02
		var high := lerpf(float(spec.high[0]), top, pow(r.randf(), .8))
		var lean := (out * r.randf_range(-.02, .20) + Vector3(r.randf_range(-.08, .08), 0, r.randf_range(-.08, .08))) * high
		var tip := foot + Vector3.UP * high + lean
		var green := Color("64803a").lerp(Color("8a9a4e"), r.randf())
		strip(bed, bow(foot, tip, 0., 2), .0017 if high < .3 else .0024, green, top, r)
		var turn := r.randf() * TAU
		var ink := Color(spec.ink[0]).lerp(Color(spec.ink[1]), r.randf())
		var heads := int(spec.heads)
		for h in heads:
			var b := turn + h * 2.39996
			var arm := Vector3(cos(b), 0, sin(b))
			var at := tip
			if spec.has("bell"):
				if spec.has("rosette"): at = tip + arm * r.randf_range(.010, .022) - Vector3.UP * r.randf_range(0., .010)
				else:
					var up_there := 1. - .15 * h
					var from := foot.lerp(tip, up_there)
					at = from + arm * .020 + Vector3.UP * .006
					if h > 0: strip(bed, [from, at], .0011, green, top, r)
				bell(bed, at, (arm * .55 - Vector3.UP * r.randf_range(.25, .9)).normalized(), float(spec.bell) * r.randf_range(.8, 1.1), ink, Color(spec.heart), top)
				continue
			if h > 0:
				var from := foot.lerp(tip, .60 + .10 * (h % 2))
				at = from + arm * high * r.randf_range(.10, .22) + Vector3.UP * high * r.randf_range(.14, .34)
				strip(bed, [from, at], .0015, green, top, r)
			if spec.has("ball"):
				ball(bed, at + Vector3.UP * float(spec.ball) * .6, float(spec.ball) * r.randf_range(.75, 1.1), ink, Color(spec.heart), top)
			elif spec.has("umbel"):
				var wide := float(spec.umbel) * (1. if h == 0 else .72) * r.randf_range(.8, 1.15)
				for u in 9:
					var q := Vector3(cos(u * 2.39996), 0, sin(u * 2.39996)) * sqrt((u + .2) / 9.) * wide
					var disc := at + q + Vector3.UP * wide * (.62 - .9 * q.length_squared() / (wide * wide) * .35)
					strip(bed, [at, disc], .0009, green, top, r)
					button(bed, disc, (Vector3.UP + q * 6.).normalized(), wide * .22, wide * .05, ink, 1., 5)
			else:
				var nod := (Vector3.UP + arm * r.randf_range(.1, .55) + lean * 1.5).normalized()
				corolla(bed, at, nod, spec, ink, r.randf() * TAU, top, r.randf_range(.80, 1.12))
		foliage(bed, spec, foot, tip, high, green, turn, top, r)


static func foliage(bed: Bed, spec: Dictionary, foot: Vector3, tip: Vector3, high: float, green: Color, turn: float, top: float, r: RandomNumberGenerator) -> void:
	for l in int(spec.leaves):
		var b := turn + l * 2.39996 + 1.1
		var arm := Vector3(cos(b), 0, sin(b))
		if spec.has("trefoil"):
			var at := foot + arm * r.randf_range(.02, .05) + Vector3.UP * high * r.randf_range(.35, .75)
			strip(bed, [foot, at], .0011, green, top, r)
			for k in 3:
				var way := arm.rotated(Vector3.UP, k * TAU / 3.)
				leaflet(bed, at, way, (Vector3.UP + way * .15).normalized(), .019, .015, green.darkened(.10), top)
		elif spec.has("whorl"):
			# Three cut leaves in a ring below the flower.
			var at := foot.lerp(tip, .68)
			for k in 3:
				var way := (arm.rotated(Vector3.UP, (k - 1) * .5) + Vector3.UP * .12).normalized()
				leaflet(bed, at, way, Vector3.UP, .030 - .006 * absf(k - 1), .011, green.darkened(.12), top)
		elif spec.has("rosette"):
			strip(bed, bow(foot, foot + arm * .085 + Vector3.UP * .035, .016, 3), .016, green.darkened(.08), top, r, true, arm.cross(Vector3.UP))
		else:
			var from := foot.lerp(tip, .06 + .60 * float(l) / maxi(1, int(spec.leaves)))
			var long := (.10 - .015 * l) * (.6 + high)
			strip(bed, bow(from, from + arm * long + Vector3.UP * long * .55, long * .16, 2), .0040 + .010 * long, green.darkened(.06), top, r, true, arm.cross(Vector3.UP).rotated(arm, r.randf_range(-.5, .5)))


# -------------------------------------------------------------- mushrooms
static func fungi(bed: Bed, kind: String, r: RandomNumberGenerator) -> void:
	var many := 9 if kind == "chanterelle" else 4 if kind == "bolete" else 5
	for k in many:
		var a := k * 2.39996 + r.randf()
		var foot := Vector3(cos(a), 0, sin(a)) * (.03 + .045 * sqrt(float(k)) * r.randf_range(.7, 1.3))
		var young := pow(r.randf(), 1.4)
		var lean := Vector3(r.randf_range(-.12, .12), 1, r.randf_range(-.12, .12)).normalized()
		if kind == "chanterelle":
			var high := lerpf(.055, .025, young)
			turned(bed, foot, lean, [[-.01, .005], [high * .45, .0065], [high * .82, .016 + .012 * (1. - young)], [high, .026 - .008 * young], [high * .96, .020], [high * .74, .0]], ["c98a24", "d99a2c", "e0a434", "e8b142", "d79c30", "b57f22"], 9, r, .22)
			continue
		var cap := lerpf(.058, .026, young) * (1.05 if kind == "bolete" else 1.)
		var high := lerpf(.125, .062, young) * (.86 if kind == "bolete" else 1.)
		var stem := .017 if kind == "bolete" else .0085
		stem *= lerpf(1., .72, young)
		var pale := "d8cbb0" if kind == "bolete" else "ece7da"
		turned(bed, foot, lean, [[-.01, stem * 1.45], [high * .22, stem * 1.30], [high * .92, stem * .86]], [Color(pale).darkened(.22).to_html(false), pale, pale], 8, r, .0)
		# Under the cap, its rim and the dome.
		var flat := lerpf(.42, .86, young)
		var tones := ["6d4526", "7f5430", "8c6038"] if kind == "bolete" else ["9f2414", "b52a18", "c3341f"]
		turned(bed, foot, lean, [[high * .90, stem * .80], [high * .86, cap * .92], [high * .90, cap], [high * .90 + cap * flat * .52, cap * .86], [high * .90 + cap * flat * .90, cap * .48], [high * .90 + cap * flat, .0]],
			["cdbf98" if kind == "bolete" else "e8e2d2", "bba97e" if kind == "bolete" else "dcd5c4", tones[0], tones[1], tones[2], tones[2]], 12, r, .04)
		if kind == "amanita":
			for w in 13:
				var t := sqrt((w + .4) / 13.) * .92
				var b := w * 2.39996
				var x := lean.cross(Vector3(.31, .2, .93)).normalized()
				var out := x * cos(b) + x.cross(lean) * sin(b)
				var lift := cap * flat * (1. - pow(t, 2.6) * .92)
				var at := foot + lean * (high * .90 + lift + .0006) + out * cap * t
				button(bed, at, (lean + out * t * 1.1).normalized(), cap * r.randf_range(.05, .10), .0016, Color("f1ede0"), 0.)


## A solid of revolution: rows of [height, radius] with a colour for each.
static func turned(bed: Bed, foot: Vector3, up: Vector3, rows: Array, inks: Array, sides: int, r: RandomNumberGenerator, waves: float) -> void:
	var x := up.cross(Vector3(.31, .2, .93)).normalized()
	var z := x.cross(up)
	var first := bed.v.size()
	var phase := r.randf() * TAU
	for j in rows.size():
		var before: Array = rows[maxi(0, j - 1)]
		var after: Array = rows[mini(rows.size() - 1, j + 1)]
		var slope := Vector2(float(after[1]) - float(before[1]), float(after[0]) - float(before[0])).normalized()
		for k in sides:
			var a := TAU * k / sides
			var out := x * cos(a) + z * sin(a)
			var wave := 1. + waves * sin(a * 3. + phase) * .6 + waves * .5 * sin(a * 5. - phase)
			bed.point(foot + up * float(rows[j][0]) * (1. + waves * .25 * sin(a * 2. + phase)) + out * float(rows[j][1]) * wave, out * slope.y - up * slope.x, Color(inks[j]).darkened(.05 * (k % 2)), 0.)
	for j in rows.size() - 1:
		for k in sides:
			var a := first + j * sides + k
			var b := first + j * sides + (k + 1) % sides
			bed.face(a, a + sides, b)
			bed.face(b, a + sides, b + sides)


# ------------------------------------------------------------ fallen leaves
static func litter(bed: Bed, r: RandomNumberGenerator) -> void:
	var inks := ["6f5231", "866437", "5d4a30", "94763f", "75603c", "a0803f"]
	for i in 62:
		var a := i * 2.39996
		var at := Vector3(cos(a), 0, sin(a)) * sqrt((i + .5) / 62.) * 1.25 * r.randf_range(.8, 1.2) + Vector3.UP * r.randf_range(.012, .030)
		var turn := r.randf() * TAU
		var way := Vector3(cos(turn), r.randf_range(-.22, .22), sin(turn)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var up := side.cross(way).normalized()
		if up.y < 0.: up = -up
		side = side.rotated(way, r.randf_range(-.35, .35))
		var long := r.randf_range(.026, .050)
		var wide := long * r.randf_range(.36, .60)
		var curl := up * wide * r.randf_range(.15, .75)
		var ink := Color(inks[r.randi() % inks.size()]).lightened(r.randf_range(-.05, .08))
		var tone := r.randf()
		var foot := bed.point(at - way * long, up, ink.darkened(.18), tone)
		var left := bed.point(at - side * wide + curl, up + side * .5, ink, tone)
		var rib := bed.point(at + way * long * .1, up, ink.darkened(.10), tone)
		var right := bed.point(at + side * wide + curl, up - side * .5, ink.lightened(.05), tone)
		var tip := bed.point(at + way * long + up * long * r.randf_range(0., .3), up, ink, tone)
		bed.face(foot, left, rib)
		bed.face(foot, rib, right)
		bed.face(left, tip, rib)
		bed.face(rib, tip, right)


# ------------------------------------------------------------- shore, heath
static func marram(bed: Bed, r: RandomNumberGenerator) -> void:
	for i in 58:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .17 * sqrt((i + .5) / 58.) - Vector3.UP * .03
		var long := r.randf_range(.36, .82)
		var bend := r.randf_range(.22, .85)
		var line := []
		for k in 5:
			var t := k / 4.
			line.append(foot + Vector3.UP * long * (t - .42 * bend * t * t * t) + out * long * bend * .62 * t * t)
		strip(bed, line, r.randf_range(.0022, .0034), Color("8d9a68").lerp(Color("c0b27c"), pow(r.randf(), 1.3)), .8, r, true)
		if i % 11 == 0:
			var top := foot + Vector3.UP * r.randf_range(.72, .98) + out * .10
			strip(bed, bow(foot, top, .02, 3), .0016, Color("b5a672"), .8, r)
			strip(bed, bow(top - Vector3.UP * .13, top + Vector3.UP * .02, .0, 3), .0062, Color("cdbd8b"), .8, r, true)


static func thrift(bed: Bed, r: RandomNumberGenerator) -> void:
	for i in 74:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .17 * sqrt((i + .5) / 74.)
		var tip := foot + out * r.randf_range(.02, .06) + Vector3.UP * r.randf_range(.035, .075) * (1.2 - foot.length() * 2.6)
		strip(bed, [foot - Vector3.UP * .01, tip], .0016, Color("5f7a40").lerp(Color("86964f"), r.randf()), .22, r, true)
	for i in 15:
		var a := i * 2.39996 + .4
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .15 * sqrt((i + .3) / 15.)
		var top := foot + out * .03 + Vector3.UP * r.randf_range(.10, .21)
		strip(bed, bow(foot, top, 0., 2), .0013, Color("8c8a58"), .22, r)
		ball(bed, top, r.randf_range(.0095, .0135), Color("c3718f"), Color("e0a3b8"), .22)


static func alpine(bed: Bed, r: RandomNumberGenerator) -> void:
	for i in 60:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .20 * sqrt((i + .5) / 60.) + Vector3.UP * .012 * (1. - i / 60.)
		leaflet(bed, foot, (out + Vector3.UP * r.randf_range(.15, .8)).normalized(), (Vector3.UP - out * .3).normalized(), r.randf_range(.018, .034), .010, Color("5b7a3e").lerp(Color("7f9150"), r.randf()), .1)
	var star := {"petals": 5, "long": .0150, "wide": .0090, "cup": .55, "core": .0036, "heart": "dfe3ef"}
	for i in 13:
		var a := i * 2.39996 + .9
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .17 * sqrt((i + .3) / 13.)
		var top := foot + Vector3.UP * r.randf_range(.030, .068)
		var white := i % 4 == 0
		strip(bed, [foot, top], .0013, Color("6b8244"), .1, r)
		corolla(bed, top, (Vector3.UP + out * .3).normalized(), star, Color("f0eee6") if white else Color("3d4cae").lerp(Color("5a64c4"), r.randf()), r.randf() * TAU, .1, 1.)


static func heather(bed: Bed, r: RandomNumberGenerator) -> void:
	for i in 34:
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .30 * sqrt((i + .5) / 34.) - Vector3.UP * .02
		var high := r.randf_range(.17, .36)
		var tip := foot + Vector3.UP * high + out * high * r.randf_range(.05, .45)
		strip(bed, bow(foot, tip, 0., 2), .0022, Color("5e5a38"), .35, r)
		for k in 11:
			var t := .22 + .78 * k / 11.
			var b := k * 2.39996 + i
			var way := Vector3(cos(b), .55, sin(b)).normalized()
			var at := foot.lerp(tip, t)
			var bloom := t > .48 and i % 5 != 0
			var ink := Color("9a5c94").lerp(Color("bd84ae"), r.randf()) if bloom else Color("56693a").lerp(Color("74814a"), r.randf())
			leaflet(bed, at, way, (Vector3.UP - way * .2).normalized(), .017 if bloom else .021, .012 if bloom else .007, ink, .35)
