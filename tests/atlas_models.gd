extends SceneTree
## Verify the baked geometry and the two gameplay entry points without a graphics driver.
const Fauna = preload("res://scripts/atlas_fauna.gd")
const Forms = preload("res://scripts/atlas_forms.gd")
const Art = preload("res://scripts/world_nature_meshes.gd")
var failures := 0
var checks := 0
var paths := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func inspect(mesh: Mesh, label: String) -> int:
	if mesh == null or mesh.get_surface_count() != 1:
		check(false, label + " must have one render surface")
		return 0
	check(mesh.resource_path.begins_with("res://assets/living_atlas/"), label + " baked mesh")
	paths[mesh.resource_path] = true
	var box := mesh.get_aabb()
	check(box.is_finite() and box.has_volume(), label + " bounds")
	var arr := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	check(indices.size() > 0 and indices.size()%3 == 0, label + " indexed triangles")
	check(normals.size() == pos.size() and colors.size() == pos.size(), label + " normals and paint")
	var shades := {}
	for i in pos.size():
		if not pos[i].is_finite() or not normals[i].is_finite() or normals[i].length_squared() < .9:
			check(false, label + " invalid geometry")
			break
		if shades.size() < 12:
			shades[colors[i].to_rgba32()] = true
	check(shades.size() >= 5, label + " paint variation")
	for index in indices:
		if index < 0 or index >= pos.size():
			check(false, label + " invalid vertex index")
			break
	return indices.size()/3

func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var animals := 0
	var sites := 0
	var distant := 0
	for kind: String in Fauna.BODY:
		var whole := Fauna.model(kind, 2)
		check(whole.has_meta("strides") or whole.has_node("Painted"), kind + " can move")
		Fauna.pose(whole, "run", 1.0, .45)
		Fauna.pose(whole, "death", 1.1, .45)
		whole.free()
		var actor := Fauna.painted(kind, 2)
		var other := Fauna.painted(kind, 3)
		animals += inspect(actor.mesh, kind)
		var box := actor.mesh.get_aabb()
		check(absf(box.position.y) < .01, kind + " foot height")
		check(box.end.x > .4 and box.position.x < -.3, kind + " starts facing +X")
		check(actor.mesh == other.mesh, kind + " mesh shared")
		check(actor.material_override != other.material_override, kind + " independent animation")
		actor.free()
		other.free()
	for kind: String in Forms.KINDS:
		var near_mesh := Art.make(kind,0,true)
		var far_mesh := Art.make(kind,0,false)
		var near_count := inspect(near_mesh,kind)
		var far_count := inspect(far_mesh,kind + " distant")
		sites += near_count
		distant += far_count
		check(near_mesh == Art.make(kind,0,true), kind + " reused by other districts")
		check(near_mesh != far_mesh and far_count < near_count, kind + " simplified world mesh")
		check(near_mesh.surface_get_material(0) is ShaderMaterial, kind + " detail shader")
	check(paths.size() == Fauna.BODY.size()+Forms.KINDS.size()*2, "distinct resources")
	print("ATLAS_MODELS ", paths.size(), " meshes, triangles ", [animals,sites,distant],
			" in ", Time.get_ticks_msec()-started, "ms, ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
