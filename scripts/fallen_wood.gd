extends RefCounted
## Fallen trunks and stumps. They carry the bark of the standing trees, moss from below
## and a cut or broken end with year rings. Appearance only.
const Trees := preload("res://scripts/painted_tree_models.gd")
const Wild := preload("res://scripts/wild_flora.gd")
const BARKS := ["oak", "pine", "birch"]
static var meshes: Dictionary = {}
static var end_paint: ShaderMaterial


class Hull:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	## A stem along a line of points; shape(ring, angle) scales its radius. Returns the
	## outline of both ends.
	func stem(line: Array, radii: Array, sides: int, shape: Callable, light: float) -> Array:
		var first := v.size()
		var run := 0.
		var wide := 0.
		for radius: float in radii: wide = maxf(wide, radius)
		var round_ := maxf(.25, TAU * wide)
		var ends := [PackedVector3Array(), PackedVector3Array()]
		var x := Vector3.ZERO
		for k in line.size():
			var way: Vector3 = (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			if k == 0: x = way.cross(Vector3(.31, .05, .95) if absf(way.y) > .5 else Vector3.UP).normalized()
			else: run += line[k].distance_to(line[k - 1])
			x = (x - way * x.dot(way)).normalized()
			var y := way.cross(x)
			for s in sides + 1:
				var a := TAU * (s % sides) / sides
				var out := x * cos(a) + y * sin(a)
				var radius: float = radii[k] * float(shape.call(k, a))
				var p: Vector3 = line[k] + out * radius
				v.append(p)
				n.append(out)
				var side := x * -sin(a) + y * cos(a)
				t.append_array([side.x, side.y, side.z, 1.])
				uv.append(Vector2(float(s) / sides * maxf(1., roundf(round_)), -run))
				c.append(Color(light, .5, 0., 0.))
				if s < sides and k == 0: ends[0].append(p)
				if s < sides and k == line.size() - 1: ends[1].append(p)
		for k in line.size() - 1:
			for s in sides:
				var a := first + k * (sides + 1) + s
				var b := a + sides + 1
				ix.append_array([a, b, a + 1, a + 1, b, b + 1])
		# Smooth normals from the real surface, so that roots and burrs take the light.
		for k in line.size():
			for s in sides + 1:
				var i := first + k * (sides + 1) + s
				var before := first + k * (sides + 1) + posmod(s - 1, sides)
				var after := first + k * (sides + 1) + (s + 1) % sides
				var up := first + mini(k + 1, line.size() - 1) * (sides + 1) + s
				var down := first + maxi(k - 1, 0) * (sides + 1) + s
				var real := (v[after] - v[before]).cross(v[up] - v[down]).normalized()
				if real.dot(n[i]) < 0.: real = -real
				if real != Vector3.ZERO: n[i] = real
		return ends

	func commit(to: ArrayMesh, paint: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TANGENT] = t
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = ix
		to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		to.surface_set_material(to.get_surface_count() - 1, paint)


## Year rings between the bark and the heart; "torn" lifts splinters out of a broken end.
static func face_of(bed: Wild.Bed, rim: PackedVector3Array, out: Vector3, torn: float, r: RandomNumberGenerator, fresh: bool) -> void:
	var middle := Vector3.ZERO
	for p in rim: middle += p / rim.size()
	var many := rim.size()
	const RINGS := 7
	var pale := Color("b99a6c") if fresh else Color("8f7d60")
	var deep := Color("8a6540") if fresh else Color("5f4e3a")
	var heart := bed.point(middle + out * torn * r.randf_range(-.4, .5) - out * .004, out, deep.darkened(.25), 0.)
	var before := -1
	var crack := r.randi() % many
	for j in RINGS:
		var t := float(j + 1) / RINGS
		var first := bed.v.size()
		for k in many:
			var p := middle.lerp(rim[k], t * (1.0 if j < RINGS - 1 else .995))
			if torn > 0. and j < RINGS - 1: p += out * torn * r.randf_range(-.8, 1.) * (1. - .4 * t)
			var tone := deep.lerp(pale, smoothstep(.15, .8, t)).darkened(.20 * (j % 2) + (.45 if k == crack and j < RINGS - 1 else 0.))
			if j == RINGS - 1: tone = Color("4a3b2d")
			bed.point(p, out if torn <= 0. else (out + Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5) * .8).normalized(), tone.lightened(r.randf_range(-.03, .03)), 0.)
		for k in many:
			var a := first + k
			var b := first + (k + 1) % many
			if before < 0: bed.face(heart, a, b)
			else:
				var q := before + k
				var w := before + (k + 1) % many
				bed.face(q, a, w)
				bed.face(w, a, b)
		before = first


static func mesh_for(kind: String, variant := 0) -> ArrayMesh:
	var key := "%s:%d" % [kind, variant]
	if meshes.has(key): return meshes[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash("fallen" + key)
	var hull := Hull.new()
	var bed := Wild.Bed.new()
	if kind == "stump": stump(hull, bed, r, variant)
	else: trunk(hull, bed, r, variant)
	var mesh := ArrayMesh.new()
	var bark: ShaderMaterial = Trees.tree_material(BARKS[variant % BARKS.size()])
	if not meshes.has("bark:" + str(variant % BARKS.size())):
		bark = bark.duplicate()
		bark.set_shader_parameter("moss", 1. if variant % BARKS.size() != 2 else .55)
		meshes["bark:" + str(variant % BARKS.size())] = bark
	hull.commit(mesh, meshes["bark:" + str(variant % BARKS.size())])
	var ends := bed.finish()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ends.surface_get_arrays(0))
	if end_paint == null:
		end_paint = Wild.paint("bolete").duplicate()
		end_paint.set_shader_parameter("wilts", 0.)
		end_paint.set_shader_parameter("glow", 0.)
	mesh.surface_set_material(1, end_paint)
	meshes[key] = mesh
	return mesh


static func trunk(hull: Hull, bed: Wild.Bed, r: RandomNumberGenerator, variant: int) -> void:
	var long := r.randf_range(3.0, 3.7)
	var thick := r.randf_range(.17, .24)
	var phase := r.randf() * TAU
	var line := []
	var radii := []
	const RINGS := 13
	for k in RINGS:
		var t := float(k) / (RINGS - 1)
		var radius := lerpf(thick, thick * .66, t)
		line.append(Vector3((t - .5) * long, radius * .74 + .05 * sin(t * 5. + phase) * t, .16 * sin(t * 3.4 + phase) * long * .12))
		radii.append(radius)
	var burr := func(k: int, a: float) -> float:
		return 1. + .05 * sin(a * 2. + phase + k * .7) + .04 * sin(a * 3. - phase - k * 1.1) + (.16 * maxf(0., sin(a * 4. + phase)) if k == 0 else 0.)
	var ends := hull.stem(line, radii, 14, burr, .95)
	face_of(bed, ends[0], Vector3.LEFT, .055, r, false)
	face_of(bed, ends[1], Vector3.RIGHT, 0. if variant % 2 == 0 else .075, r, variant % 2 == 0)
	# Broken limbs.
	for k in 4:
		var at := 2 + k * 3 - (k % 2)
		var a := phase + k * 2.1
		var up := Vector3(.35, absf(sin(a)) * .9 + .15, cos(a)).normalized()
		var foot: Vector3 = line[at] + up * float(radii[at]) * .72
		var reach := r.randf_range(.10, .46)
		var thin := r.randf_range(.026, .050)
		var stub := hull.stem([foot, foot + up * reach * .55 + Vector3.UP * .01, foot + up * reach], [thin * 1.35, thin, thin * .72], 6, func(_k: int, _a: float) -> float: return 1., .95)
		face_of(bed, stub[1], up, .012, r, false)
	# Bracket fungi on the shaded side.
	for k in 5 if variant % 2 == 0 else 3:
		var i := 3 + k + (k % 2)
		var at: Vector3 = line[i] + Vector3(r.randf_range(-.08, .08), r.randf_range(.02, .10), float(radii[i]) * .94)
		var wide := r.randf_range(.045, .085)
		var first := bed.point(at - Vector3(0, 0, wide * .3), Vector3.UP, Color("7a5a3a"), 0.)
		for j in 7:
			var a := PI * j / 6.
			bed.point(at + Vector3(cos(a) * wide, -.004, sin(a) * wide * .8), Vector3(cos(a) * .3, 1, sin(a) * .3), Color("d3bd92") if j % 2 == 0 else Color("b8925e"), 0.)
		var low := bed.point(at - Vector3(0, wide * .32, wide * .2), Vector3.DOWN, Color("8d7355"), 0.)
		for j in 6:
			bed.face(first, first + 1 + j, first + 2 + j)
			bed.face(low, first + 2 + j, first + 1 + j)


static func stump(hull: Hull, bed: Wild.Bed, r: RandomNumberGenerator, variant: int) -> void:
	var high := r.randf_range(.30, .48)
	var thick := r.randf_range(.23, .31)
	var phase := r.randf() * TAU
	var tilt := Vector3(r.randf_range(-.10, .10), 0, r.randf_range(-.10, .10))
	var rows := [-.14, .0, .07, .16, high * .62, high]
	var line := []
	var radii := []
	for y: float in rows:
		line.append(Vector3(tilt.x * y, y, tilt.z * y))
		radii.append(thick * (1. + .85 * pow(maxf(0., 1. - (y + .14) / .55), 2.2)))
	var roots := func(k: int, a: float) -> float:
		var foot := pow(maxf(0., 1. - float(k) / 4.6), 1.3)
		return 1. + foot * .55 * pow(maxf(0., sin(a * 2.5 + phase)), 1.5) + .045 * sin(a * 3. - phase) + .03 * sin(a * 7. + phase)
	var ends := hull.stem(line, radii, 18, roots, .95)
	var torn := 0. if variant % 3 != 1 else .05
	face_of(bed, ends[1], (Vector3.UP + tilt).normalized(), torn, r, variant % 3 == 0)
