extends RefCounted

const SHADER = preload("res://scripts/painted_tree.gdshader")
const Painted = preload("res://scripts/painted_building_materials.gd")
const HEIGHTS := {"oak":16.76573,"lime":20.28008,"birch":18.25661,"pine":18.16921,"spruce":18.09630,"palm":13.54984}
const DIRECTORY := "res://assets/cosmo-trees/"
## Modelled twigs, see tools/heritage/bake_leaves.py.
const TWIGS := "res://assets/heritage/leaves/"
const TINTS := {"oak":"92a35e","lime":"9dad60","birch":"a5b86c","pine":"76906b","spruce":"648266","palm":"91a950"}
const LEVELS := {"near":0,"mid":1,"far":2}
static var meshes: Dictionary = {}
static var libraries: Dictionary = {}
static var materials: Dictionary = {}


## The stored crown, used as it is on the world map.
static func baked(kind: String, variant: int, level: String) -> Mesh:
	if not libraries.has(kind):
		libraries[kind] = load(DIRECTORY + kind + ".res")
	var library: MeshLibrary = libraries[kind]
	var mesh := library.get_item_mesh(variant * 3 + int(LEVELS[level])) as ArrayMesh
	if mesh.surface_get_material(0) == null:
		mesh.surface_set_material(0,tree_material(kind))
	return mesh


## The detail map fills the same crown with more and smaller twigs.
static func mesh_for(kind: String, variant: int, level: String) -> Mesh:
	var key := "%s:%d:%s" % [kind,variant,level]
	if not meshes.has(key):
		var mesh := baked(kind, variant, level) as ArrayMesh
		# A palm has one whorl of fronds; more of them would hang in the air.
		if level != "far" and kind != "palm":
			mesh = fuller(mesh, 1 if level == "mid" else 3, variant)
			mesh.surface_set_material(0,tree_material(kind))
		meshes[key] = mesh
	return meshes[key]


## Add smaller twigs beside every leaf card of the stored crown. The trunk,
## the outline of the crown and the far picture stay as they were baked.
static func fuller(source: ArrayMesh, extra: int, seed_: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if c.size() != v.size() or uv.size() != v.size():
		return source
	# Cards are islands of the index list.
	var root := PackedInt32Array()
	root.resize(v.size())
	for i in v.size(): root[i] = i
	for t in range(0, ix.size(), 3):
		if c[ix[t]].a <= .5: continue
		for k in 2:
			var a := ix[t]
			var b := ix[t + 1 + k]
			while root[a] != a: a = root[a]
			while root[b] != b: b = root[b]
			if a != b: root[maxi(a, b)] = mini(a, b)
	var cards := {}
	for i in v.size():
		if c[i].a <= .5: continue
		var a := i
		while root[a] != a: a = root[a]
		if not cards.has(a): cards[a] = [PackedInt32Array(), PackedInt32Array()]
		cards[a][0].append(i)
	for t in range(0, ix.size(), 3):
		if c[ix[t]].a <= .5: continue
		var a := ix[t]
		while root[a] != a: a = root[a]
		cards[a][1].append_array([ix[t], ix[t + 1], ix[t + 2]])
	var random := RandomNumberGenerator.new()
	random.seed = 7411 + seed_ * 131
	for card: Array in cards.values():
		var points: PackedInt32Array = card[0]
		var low := points[0]
		var high := points[0]
		for i in points:
			if uv[i].y > uv[low].y: low = i
			if uv[i].y < uv[high].y: high = i
		var stem := v[low]
		var way := v[high] - stem
		if way.length_squared() < .0001: continue
		for copy in extra:
			var turn := Basis(way.normalized(), random.randf_range(.6, 2.5) * (1 if copy % 2 == 0 else -1))
			turn = Basis(Vector3.UP, random.randf_range(-.7, .7)) * turn
			var size := random.randf_range(.58, .86)
			var foot := stem + way * random.randf_range(.02, .55)
			var base := v.size()
			var place := {}
			for i in points:
				place[i] = v.size()
				v.append(foot + turn * (v[i] - stem) * size)
				n.append((turn * n[i]).lerp(n[i], .5).normalized())
				uv.append(Vector2(1. - uv[i].x, uv[i].y) if copy % 2 == 0 else uv[i])
				var tone := c[i]
				tone.r = clampf(tone.r * random.randf_range(.82, 1.12), 0., 1.)
				c.append(tone)
			for i: int in card[1]: ix.append(place[i])
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = v
	made[Mesh.ARRAY_NORMAL] = n
	made[Mesh.ARRAY_TEX_UV] = uv
	made[Mesh.ARRAY_COLOR] = c
	made[Mesh.ARRAY_INDEX] = ix
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	return result


static func tree_material(kind: String) -> ShaderMaterial:
	if not materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("leaves",load(TWIGS + kind + ".webp"))
		material.set_shader_parameter("leaf_shape",load(TWIGS + kind + "_shape.webp"))
		material.set_shader_parameter("bark_color",Painted.atlas(Painted.BARK))
		material.set_shader_parameter("foliage_tint",Color(TINTS[kind]))
		material.set_shader_parameter("bark_tint",Color("d4c8ad" if kind=="birch" else "796046"))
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
