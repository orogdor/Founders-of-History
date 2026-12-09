extends SceneTree
# Run with Godot's editor binary against an imported Cosmo Tree Gen v1.1.1 checkout:
# godot --headless --path /path/to/cosmo_tree_gen --script /path/to/bake.gd -- /tmp/cosmo-original
# From the game repo, ground the bark after simplification and before installing the six libraries:
# godot --headless --path . -s tools/cosmo/ground_trunks.gd -- /tmp/cosmo-grounded /tmp/cosmo-original
# Copy the six grounded species .res files, but keep the authored game branchlet textures.

const PRESETS := {
	"oak": "addons/cosmo_tree_gen/presets/ash", "lime": "demo/extra_presets/laurel",
	"birch": "addons/cosmo_tree_gen/presets/ash", "pine": "demo/extra_presets/pine",
	"spruce": "demo/extra_presets/spruce", "palm": "demo/extra_presets/tree_fern",
}
const HEIGHTS := {"oak":16.76573,"lime":20.28008,"birch":18.25661,"pine":18.16921,"spruce":18.09630,"palm":13.54984}

func _initialize() -> void:
	var destination := OS.get_cmdline_user_args()[0]
	for kind: String in PRESETS:
		var library := MeshLibrary.new()
		for variant in 5:
			var tree := CosmoTreeGen.new()
			tree.auto_generate = false
			tree.apply_preset(load("res://%s.tres" % PRESETS[kind]))
			tree.noise_seed = 241 + variant * 7919 + kind.unicode_at(0)
			configure(tree,kind)
			if variant==0:
				var texture := tree.foliage_material.get_shader_parameter("albedo_texture") as Texture2D
				var file := texture.resource_path.get_file().get_basename()+".res"
				if not save_texture(texture.resource_path,destination.path_join(file)):
					tree.free()
					quit(1)
					return
			tree.generate_lod = true
			tree.lod_trunk_share = 0.18
			ProjectSettings.set_setting("cosmo_tree_gen/generator/lod1_ratio",0.24)
			ProjectSettings.set_setting("cosmo_tree_gen/generator/lod2_ratio",0.058)
			tree.generate()
			for lod in 3:
				var src := tree.get_meshes(lod)[0].mesh as ArrayMesh
				var mesh := pack_mesh(src,HEIGHTS[kind])
				var id := variant * 3 + lod
				library.create_item(id)
				library.set_item_mesh(id,mesh)
				print(kind," ",variant," ",lod," tris ",mesh.surface_get_array_index_len(0)/3)
			tree.free()
		if ResourceSaver.save(library,destination.path_join(kind+".res"),ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit()

func configure(tree: CosmoTreeGen, kind: String) -> void:
	tree.trunk_params.quality = 1
	tree.trunk_params.roots = null
	tree.foliage_params.leaf_double = false
	if kind in ["oak","birch"]:
		tree.branch_levels.resize(2)
		tree.branch_levels[0].count = 7 if kind=="oak" else 6
		tree.branch_levels[0].start = 0.28 if kind=="oak" else 0.40
		tree.branch_levels[0].length = 0.54 if kind=="oak" else 0.32
		tree.branch_levels[0].segments = 3
		tree.branch_levels[1].count = 3
		tree.trunk_params.radius_bottom = 0.28 if kind=="oak" else 0.12
		tree.foliage_params.leaf_count = 5
		tree.foliage_params.leaf_size = 1.31 if kind=="oak" else 1.04
	elif kind=="lime":
		tree.branch_levels[0].count = 7
		tree.branch_levels[1].count = 3
		tree.foliage_params.leaf_count = 5
		tree.foliage_params.leaf_size = 0.94
	elif kind in ["pine","spruce"]:
		tree.branch_levels[0].count = 29 if kind=="pine" else 35
		tree.branch_levels[0].segments = 2
		tree.foliage_params.leaf_count = 7
		tree.foliage_params.leaf_size *= 1.25
	else:
		tree.trunk_params.height = 4.8
		tree.foliage_params.leaf_count = 23
		tree.foliage_params.leaf_size = 2.45

# Keep Cosmo's card UVs and canopy normals. Alpha distinguishes leaf cards from
# bark so both parts can use one surface and one instanced draw per group.
func pack_mesh(source: ArrayMesh, height: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bounds := source.get_aabb()
	var scale_factor := height / bounds.size.y
	for surface in source.get_surface_count():
		var a := source.surface_get_arrays(surface)
		var leaf := source.surface_get_name(surface)=="foliage"
		var offset := vertices.size()
		for i in a[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			vertices.append((p - Vector3.UP*bounds.position.y)*scale_factor)
			normals.append(a[Mesh.ARRAY_NORMAL][i])
			uvs.append(a[Mesh.ARRAY_TEX_UV][i])
			var ao: float = a[Mesh.ARRAY_COLOR][i].r if leaf else 1.0
			colors.append(Color(ao,ao,ao,1.0 if leaf else 0.0))
		for i in a[Mesh.ARRAY_INDEX]:
			indices.append(offset+i)
	var result := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return result
func save_texture(source: String, destination: String) -> bool:
	var image := Image.load_from_file(ProjectSettings.globalize_path(source))
	if image==null:return false
	image.convert(Image.FORMAT_RGBA8)
	var scale_factor := 256.0 / maxi(image.get_width(),image.get_height())
	image.resize(maxi(1,roundi(image.get_width()*scale_factor)),maxi(1,roundi(image.get_height()*scale_factor)),Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ResourceSaver.save(ImageTexture.create_from_image(image),destination,ResourceSaver.FLAG_COMPRESS)==OK
