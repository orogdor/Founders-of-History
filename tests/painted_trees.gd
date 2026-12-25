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
			var close := Trees.mesh_for(kind,variant,"close") as ArrayMesh
			var near := Trees.mesh_for(kind,variant,"near") as ArrayMesh
			var mid := Trees.mesh_for(kind,variant,"mid") as ArrayMesh
			var far := Trees.mesh_for(kind,variant,"far") as ArrayMesh
			assert(near == Trees.mesh_for(kind,variant,"near"))
			for mesh:ArrayMesh in [close,near,mid,far]:assert(trunk_foot(mesh)<-.08,"Trunk must close to the ground: %s %d"%[kind,variant])
			var close_count := close.surface_get_array_index_len(0)/3
			var near_count := near.surface_get_array_index_len(0)/3
			var mid_count := mid.surface_get_array_index_len(0)/3
			var far_count := far.surface_get_array_index_len(0)/3
			assert(near.get_surface_count()==1 and mid.get_surface_count()==1 and far.get_surface_count()==1)
			# Every tier is several times lighter than the one before it.
			assert(close_count>near_count*2 and near_count>mid_count*2 and mid_count>far_count*2)
			assert(close_count<=17000 and near_count<=2600 and mid_count<=440 and far_count<=125,"%s %d: %d %d %d %d"%[kind,variant,close_count,near_count,mid_count,far_count])
			assert(absf(close.get_aabb().end.y-Trees.HEIGHTS[kind])<Trees.HEIGHTS[kind]*0.06,"%s %d stands %.2f m"%[kind,variant,close.get_aabb().end.y])
			# The crown keeps its height and its width from the first tier to the last.
			for mesh:ArrayMesh in [near,mid,far]:
				assert(absf(mesh.get_aabb().end.y-Trees.HEIGHTS[kind])<Trees.HEIGHTS[kind]*0.16,"%s %d top %.2f"%[kind,variant,mesh.get_aabb().end.y])
				var wide:=(mesh.get_aabb().size.x+mesh.get_aabb().size.z)/(close.get_aabb().size.x+close.get_aabb().size.z)
				assert(wide>.66 and wide<1.42,"%s %d is %.2f times as wide"%[kind,variant,wide])
			var leaves:=0;var tones:PackedColorArray=close.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			for tone in tones:leaves+=int(tone.a>.5)
			assert(leaves>tones.size()/3 and leaves<tones.size())
			species_shapes[near.get_aabb().size] = true
		assert(species_shapes.size()>1)
	assert(Trees.grass_mesh(false).get_surface_count()==1)
	assert(Trees.grass_mesh(true).get_aabb().size.y>Trees.grass_mesh(false).get_aabb().size.y)
	# Broadleaves turn in autumn and lose their leaves in winter; the map keeps its woods.
	for kind:String in Trees.HEIGHTS:
		var paint:ShaderMaterial=Trees.tree_material(kind)
		var turns:=float(paint.get_shader_parameter("turns")) if paint.get_shader_parameter("turns")!=null else 0.
		assert((turns>.5)==(kind not in ["olive","fig","pine","spruce","cypress","palm"]),"Wrong autumn of "+kind)
		for part in ["leaves","leaf_shape","bark","bark_shape"]:assert(paint.get_shader_parameter(part)!=null,"Unpainted %s: %s"%[kind,part])
	assert(float(preload("res://scripts/world_vegetation.gd").new().map_material("oak").get_shader_parameter("sheds"))==0.)
	# Undergrowth stands at its natural size.
	for entry:Array in [["hazel",1.8,3.3],["hawthorn",1.6,3.1],["rose",.9,1.9],["bilberry",.2,.6],["juniper",1.4,2.6],["broom",1.,2.],["oleander",1.5,2.8],["sage",.5,1.1],["saltbush",.7,1.4],["broadleaf",1.,2.3],["fern",.3,1.],["palmetto",.6,1.8],["nettle",.6,1.3]]:
		for form in 3:
			var mesh:=Trees.plant_mesh(entry[0],form) as ArrayMesh;var high:=mesh.get_aabb().end.y
			assert(high>entry[1] and high<entry[2],"%s stands %.2f m"%[entry[0],high])
			assert(mesh.surface_get_array_index_len(0)/3<=900 and mesh.surface_get_material(0)!=null)
	print("PAINTED_TREES_OK ",Trees.HEIGHTS.size()*5," TREES 4 TIERS")
	quit()
