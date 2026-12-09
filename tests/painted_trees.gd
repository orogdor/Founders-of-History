extends SceneTree

const Trees = preload("res://scripts/painted_tree_models.gd")

# A hanging spruce used to pass the overall AABB test: the lowest geometry was
# a needle card while its solid trunk was as much as three metres in the air.
static func trunk_foot(mesh:ArrayMesh)->float:
	var arrays:=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var y:=INF
	for i in positions.size():
		var p:=positions[i]
		if colors[i].a<.5 and p.x*p.x+p.z*p.z<1.6*1.6:y=minf(y,p.y)
	return y


func _initialize() -> void:
	for kind: String in Trees.HEIGHTS:
		var species_shapes: Dictionary = {}
		for variant in 5:
			var near := Trees.mesh_for(kind,variant,"near") as ArrayMesh
			var mid := Trees.mesh_for(kind,variant,"mid") as ArrayMesh
			var far := Trees.mesh_for(kind,variant,"far") as ArrayMesh
			assert(near == Trees.mesh_for(kind,variant,"near"))
			for mesh:ArrayMesh in [near,mid,far]:assert(trunk_foot(mesh)<-.08,"Trunk must close to the ground: %s %d"%[kind,variant])
			var near_count := near.surface_get_array_index_len(0)/3
			var mid_count := mid.surface_get_array_index_len(0)/3
			var far_count := far.surface_get_array_index_len(0)/3
			assert(near.get_surface_count()==1 and mid.get_surface_count()==1 and far.get_surface_count()==1)
			assert(near_count>mid_count and mid_count>far_count)
			assert(near_count<=1400 and mid_count<=380 and far_count<=110)
			assert(absf(near.get_aabb().size.y-Trees.HEIGHTS[kind])<Trees.HEIGHTS[kind]*0.19)
			assert(absf(far.get_aabb().size.y-near.get_aabb().size.y)<Trees.HEIGHTS[kind]*0.16)
			species_shapes[near.get_aabb().size] = true
		assert(species_shapes.size()>1)
	assert(Trees.grass_mesh(false).get_surface_count()==1)
	assert(Trees.grass_mesh(true).get_aabb().size.y>Trees.grass_mesh(false).get_aabb().size.y)
	print("PAINTED_TREES_OK 30 VARIANTS 3 LODS")
	quit()
