extends RefCounted
## Assemble the imported components directly into one mesh per storey. The
## painter, editor and in-game model all use the same local metre coordinates.
const LIBRARY = preload("res://assets/domestic/shell/joinery.glb")
const PAINT = preload("res://scripts/envelope_joinery.gdshader")
const SWATCHES = preload("res://assets/domestic/shell/joinery.png")
const WOOD := ["fff6dd","d6b493","fae5c4","dacabe","e3bc9c","fee5c3","f8ecdc","e8d3c7"]
const LACQUER := ["eff3e3","e2d490","f0b996","bee0cd","dda391","e2e8fc","e5f3d9","aecacd"]

enum { MASS, FRAME, HARDWARE }
static var sources := {}
static var materials := {}
var layers := [[],[],[]]
var count := 0

static func load_parts() -> void:
	if not sources.is_empty():return
	var library := LIBRARY.instantiate()
	for part:MeshInstance3D in library.find_children("*","MeshInstance3D",true,false):
		sources[str(part.name)] = part.mesh
	library.free()

static func material(variation:int) -> ShaderMaterial:
	var index := posmod(variation,WOOD.size())
	if not materials.has(index):
		var finish := ShaderMaterial.new()
		finish.shader = PAINT
		finish.set_shader_parameter("joinery",SWATCHES)
		finish.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		finish.set_shader_parameter("timber_tone",Color(WOOD[index]))
		finish.set_shader_parameter("paint_tone",Color(LACQUER[index]))
		materials[index] = finish
	return materials[index]

func place(part:String, center:Vector3, size:Vector3, axes:Basis, level:=MASS) -> void:
	if minf(size.x,minf(size.y,size.z)) < .0005:return
	var basis := Basis(axes.x*size.x,axes.y*size.y,axes.z*size.z)
	layers[level].append([part,Transform3D(basis,center)])
	count += 1

func install(parent:Node3D, label:String, variant:int) -> MeshInstance3D:
	if count==0:return null
	load_parts()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var limits := []
	var length := 0
	for level:Array in layers:
		for item:Array in level:
			var source:Mesh = sources[item[0]]
			surface.append_from(source,0,item[1])
			length += source.surface_get_array_index_len(0)
		limits.append(length)
	var arrays := surface.commit_to_arrays()
	arrays[Mesh.ARRAY_TANGENT] = null
	# All parts are indexed. Keep silhouettes, then drop the hardware and
	# finally the smaller battens without duplicating any vertex positions.
	var indices:PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lods := {}
	if indices.size()==length:
		if limits[FRAME] > 0 and limits[FRAME] < length:
			lods[.013] = indices.slice(0,limits[FRAME])
		if limits[MASS] > 0 and limits[MASS] < limits[FRAME]:
			lods[.041] = indices.slice(0,limits[MASS])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.surface_set_material(0,material(variant))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.name = label
	if limits[MASS]==0:
		node.visibility_range_end = 48.
		node.visibility_range_end_margin = 4.
	parent.add_child(node)
	return node

# Positive x runs to the right as seen from the street, z out of the wall.
class Face:
	var parts:RefCounted
	var origin:Vector3
	var basis:Basis

	func _init(kit:RefCounted, at:Vector3, outward:Vector3) -> void:
		parts = kit
		origin = at
		basis = Basis(Vector3.UP.cross(outward),Vector3.UP,outward)

	func piece(name:String,x:float,y:float,z:float,w:float,h:float,d:float,level:=MASS,turn:=0.) -> void:
		var frame := basis if turn==0. else basis*Basis(Vector3.BACK,turn)
		parts.place(name,origin+basis*Vector3(x,y,z),Vector3(w,h,d),frame,level)

	func rail(name:String,a:Vector2,b:Vector2,z:float,h:float,d:float,level:=FRAME) -> void:
		var middle := (a+b)*.5
		piece(name,middle.x,middle.y,z,a.distance_to(b),h,d,level,(b-a).angle())
