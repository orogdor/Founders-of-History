extends RefCounted
## One indexed mesh and one shared material per decorated storey. UVs are
## physical metres along the piece. UV2 selects the grain and patina.
const PAINT=preload("res://scripts/wall_craft.gdshader")
const HEIGHT=preload("res://assets/domestic/walls/craft_height.webp")
enum { LIME, STONE, WOOD, ENDWOOD, IRON, MORTAR }
enum { BODY, EDGE, PEG }
# Per-face dry roughness travels in the unused vertex alpha. All finishes
# still share one opaque material. UV2.x bit 3 marks an interior lining.
const INTERIOR := 8
const STONE_ROUGHNESS := {
	"marble":.41, "limestone":.62, "romanTravertine":.61, "cutstone":.64,
	"aegeanSlab":.65, "reticulatum":.71, "romanBrick":.73, "romanbrick":.73,
	"brick":.76, "mudbrick":.91, "turf":.96
}
const LIME_ROUGHNESS := {
	"romanStucco":.66, "romanRed":.68, "romanMosaic":.63, "prestigePlaster":.65,
	"fresco":.68, "clay":.93, "weave":.94
}
const WOOD_ROUGHNESS := {"norsePaint":.55, "bamboo":.53, "plank":.61, "stave":.65}
var interior:=false
var dry:=PackedFloat32Array([.85,.81,.68,.75,.45,.92])

func select_finish(style:String) -> void:
	interior=false
	dry[LIME]=LIME_ROUGHNESS.get(style,.85)
	dry[STONE]=STONE_ROUGHNESS.get(style,.81)
	dry[WOOD]=WOOD_ROUGHNESS.get(style,.68)

static var shared:ShaderMaterial
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var pigment:=PackedColorArray()
var uv:=PackedVector2Array()
var family:=PackedVector2Array()
var indices:=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
var count:=0
var seed_tone:=0.
var max_lift:=0.
var solid_faces:=0
var upper:=false

static func material() -> ShaderMaterial:
	if not shared:
		shared=ShaderMaterial.new()
		shared.shader=PAINT
		shared.set_shader_parameter("craft_height",HEIGHT)
		shared.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		shared.resource_name="Masonry, plaster and hewn wood"
	return shared

# Lists describe a convex face in either order. The expected direction
# makes the same construction usable on both clockwise and reversed walls.
func face(vertices:PackedVector3Array,coords:PackedVector2Array,out:Vector3,tint:Color,kind:int,level:=BODY) -> void:
	var start:=points.size()
	var n:=(vertices[2]-vertices[0]).cross(vertices[1]-vertices[0])
	if n.length_squared()<1.e-14:return
	n=n.normalized()
	var reverse:=n.dot(out)<0.
	if reverse:n=-n
	var channels:=Vector2(float(kind+(INTERIOR if interior else 0)),seed_tone+(2. if upper else 0.))
	tint.a=dry[kind]
	points.append_array(vertices)
	uv.append_array(coords)
	for i in vertices.size():
		normals.append(n)
		pigment.append(tint)
		family.append(channels)
	var group:PackedInt32Array=indices[level]
	for i in range(2,vertices.size()):
		group.append(start)
		group.append(start+(i if reverse else i-1))
		group.append(start+(i-1 if reverse else i))
	if level==BODY:solid_faces+=vertices.size()-2

func install(parent:Node3D,gable:=false,label:="") -> void:
	if points.is_empty():return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=family
	arrays[Mesh.ARRAY_COLOR]=pigment
	var detailed:=PackedInt32Array()
	var lods:={}
	detailed.append_array(indices[BODY])
	if not indices[EDGE].is_empty() and not detailed.is_empty():
		lods[.042]=detailed.duplicate()
	detailed.append_array(indices[EDGE])
	if not indices[PEG].is_empty() and not detailed.is_empty():
		lods[.015]=detailed.duplicate()
	detailed.append_array(indices[PEG])
	arrays[Mesh.ARRAY_INDEX]=detailed
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.surface_set_material(0,material())
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	if label!="":
		node.name=label
		parent.add_child(node)
		return
	node.name="RoofGableEnds" if gable else "WallCraft"
	node.set_meta("wall_gable" if gable else "wall_sculpt",count)
	node.set_meta("wall_depth",max_lift)
	node.set_meta("wall_lod_faces",solid_faces)
	parent.add_child(node)
