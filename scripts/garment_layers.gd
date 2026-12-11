extends RefCounted
## Cut away the hidden faces of an undershirt or other inner layer when dressing.
## Baked indices refer to the source glTF. Godot can reorder its faces on import.
const FOLDER:="res://assets/people/hc/tailor/fitted/"
const CACHE_SIZE:=96
static var books: Dictionary={}
static var source_indices: Dictionary={}
static var trimmed: Dictionary={}

static func book(sex: String) -> Dictionary:
	if not books.has(sex):
		var data:=load(FOLDER+"layers_"+sex+".json") as JSON
		books[sex]=data.data if data!=null else {}
	return books[sex]

static func point_key(x: int,y: int,z: int) -> int:
	return (x+4096)+(y+4096)*8192+(z+4096)*67108864

static func face_indices(id: String,source: Dictionary,vertices: PackedVector3Array,indices: PackedInt32Array) -> PackedInt32Array:
	if not source_indices.has(id):
		var lookup: Dictionary={}
		var keys:=Marshalls.base64_to_raw(source["keys"])
		for offset in range(0,keys.size(),6):
			var key:=point_key(keys.decode_s16(offset),keys.decode_s16(offset+2),keys.decode_s16(offset+4))
			lookup[key]=offset/6
		var faces:=PackedInt32Array()
		faces.resize(indices.size()/3)
		for face in faces.size():
			var i:=face*3
			var center: Vector3=(vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.
			var key:=point_key(roundi(center.x*1000),roundi(center.y*1000),roundi(center.z*1000))
			faces[face]=lookup.get(key,-1)
		source_indices[id]=faces
	return source_indices[id]

static func visible_mesh(mesh: Mesh,sex: String,id: String,cut: String,worn: Array) -> Mesh:
	var source: Dictionary=book(sex).get(id,{})
	if source.is_empty() or mesh.get_surface_count()!=1:return mesh
	var lower:=id+"~"+cut if source.cuts.has(id+"~"+cut) else id
	var masks: Dictionary=source.cuts.get(lower,{})
	var covers:=PackedStringArray()
	for upper: String in worn:
		if masks.has(upper):covers.append(upper)
	if covers.is_empty():return mesh
	# 'worn' arrives sorted. Dye and roles never multiply geometry entries.
	var key:=lower+"|"+",".join(covers)
	if trimmed.has(key):return trimmed[key]
	var hidden:=Marshalls.base64_to_raw(masks[covers[0]])
	for i in range(1,covers.size()):
		var more:=Marshalls.base64_to_raw(masks[covers[i]])
		for byte in hidden.size():hidden[byte]|=more[byte]
	var arrays:=mesh.surface_get_arrays(0)
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var faces:=face_indices(id,source,arrays[Mesh.ARRAY_VERTEX],indices)
	var kept:=PackedInt32Array()
	kept.resize(indices.size())
	var count:=0
	for face in faces.size():
		var at:=faces[face]
		if at>=0 and hidden[at>>3]&(1<<(at&7)):continue
		for j in 3:
			kept[count]=indices[face*3+j]
			count+=1
	kept.resize(count)
	var result: Mesh
	if count==indices.size():result=mesh
	elif count>0:
		var filtered:=ArrayMesh.new()
		for shape in mesh.get_blend_shape_count():
			filtered.add_blend_shape(mesh.get_blend_shape_name(shape))
		filtered.blend_shape_mode=mesh.blend_shape_mode
		arrays[Mesh.ARRAY_INDEX]=kept
		if arrays[Mesh.ARRAY_TANGENT]!=null and arrays[Mesh.ARRAY_TANGENT].is_empty():arrays[Mesh.ARRAY_TANGENT]=null
		filtered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,mesh.surface_get_blend_shape_arrays(0))
		filtered.surface_set_material(0,mesh.surface_get_material(0))
		result=filtered
	if trimmed.size()>=CACHE_SIZE:trimmed.erase(trimmed.keys()[0])
	trimmed[key]=result
	return result
