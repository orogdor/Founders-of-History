extends SceneTree
## Offline index buffers for the original cut garments. The close mesh and its
## hand-authored seam coordinates remain the original imported resource.
const DIR:="res://assets/people/hc/tailor/"
func _initialize():run.call_deferred()

func run() -> void:
	var scene_paths: Dictionary={}
	var catalogue: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+"catalog.json"))
	for look: Dictionary in catalogue.outfits.values():
		for variants: Array in look.slots.values():
			for item: Dictionary in variants:
				if item.has("file"):scene_paths[item.file]=true
	var result: Dictionary={}
	for path: String in scene_paths:
		var scene:=load(DIR+path) as PackedScene
		if scene==null:continue
		var root_node:=scene.instantiate()
		for part: MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
			var mesh:=part.mesh
			if mesh==null or mesh.get_surface_count()!=1 or mesh.get_blend_shape_count()>0:continue
			var arrays:=mesh.surface_get_arrays(0)
			var original: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			if original.size()<2400:continue
			var builder:=ImporterMesh.new()
			builder.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var neutral: Array=[]
			if part.skin!=null:
				neutral.resize(part.skin.get_bind_count());neutral.fill(Transform3D.IDENTITY)
			builder.generate_lods(60.,25.,neutral)
			var reduction: Dictionary={}
			for level in builder.get_surface_lod_count(0):
				var reduced:=builder.get_surface_lod_indices(0,level)
				if reduced.size()<=original.size()*.32 and not reduction.has(.056):reduction[.056]=reduced
				if reduced.size()<=original.size()*.12:
					reduction[.105]=reduced;break
			if not reduction.is_empty():
				result[path+"|"+str(part.name)]={"indices":hash(original),"points":hash(arrays[Mesh.ARRAY_VERTEX]),"levels":reduction}
		root_node.free()
	var output:=Resource.new();output.set_meta(&"garments",result)
	var args:=OS.get_cmdline_user_args()
	var target:=args[0] if not args.is_empty() else DIR+"fitted/early_distance.res"
	var err:=ResourceSaver.save(output,target,ResourceSaver.FLAG_COMPRESS)
	print("EARLY_DISTANCE pieces=",result.size()," paths=",scene_paths.size()," status=",err);quit(0 if err==OK and not result.is_empty() else 1)
