extends RefCounted
## Small modelled parts, drawn many times near the camera: pegs, studs,
## hinges, stones, loose tiles, straw butts, ivy. Modelled in Blender, see
## tools/heritage/build_fittings.py.
const Materials=preload("res://scripts/heritage_materials.gd")
const FILE:="res://assets/heritage/fittings.glb"
## material, visible distance in metres, belongs to the roof
const PARTS:={
	"peg":["paletimber",26.],"lash":["oldreed",34.],"bracket":["timber",60.],"carving":["timber",38.],
	"nail":["iron",16.],"stud":["iron",26.],"hinge":["iron",36.],"ring":["iron",26.],"latch":["iron",24.],"anchor":["iron",45.],
	"stone_a":["rubble",40.],"stone_b":["rubble",40.],"stone_c":["rubble",40.],"foot":["fieldstone",48.],
	"block_a":["fieldstone",40.],"block_b":["fieldstone",40.],"block_c":["fieldstone",40.],
	"clay_a":["claytile",42.,true],"clay_b":["claytile",42.,true],"shake_a":["shingle",42.,true],"shake_b":["shingle",42.,true],
	"slate_a":["slate",42.,true],"slab_a":["stoneslab",42.,true],"ridge":["claytile",55.,true],"cap":["romantile",55.,true],"antefix":["claytile",42.,true],
	"tuft_a":["thatch",38.,true],"tuft_b":["thatch",38.,true],"sedge_a":["oldreed",38.,true],"sedge_b":["oldreed",38.,true],
	"skull":["paint",400.],
	"ivy_a":["leaf",70.],"ivy_b":["leaf",70.]
}
## The same shape in another covering.
const SHAPE:={"block_a":"stone_a","block_b":"stone_b","block_c":"stone_c","cap":"ridge","sedge_a":"tuft_a","sedge_b":"tuft_b"}
## Middle of one stone on the map and the share of the pattern a modelled one takes: a stone
## that shows the joints of its covering looks like a broken shard.
const BARE:={
	"stone_a":[Vector2(.8855,1.1897),.80],"stone_b":[Vector2(1.6697,.4660),.56],"stone_c":[Vector2(.3125,1.9264),1.],
	"block_a":[Vector2(1.1528,.8830),.92],"block_b":[Vector2(1.4257,.8868),.70],"block_c":[Vector2(.1691,.2930),1.],
	"foot":[Vector2(.1509,.6956),.44]
}
static var meshes:={}
static var source:={}

static func mesh(kind:String)->ArrayMesh:
	if meshes.has(kind):return meshes[kind]
	if source.is_empty():
		var scene:Node=load(FILE).instantiate()
		for node:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):source[str(node.name)]=node.mesh
		scene.free()
	var name:String=PARTS[kind][0]
	var scale:=Materials.density(name)
	var arrays:Array=source[SHAPE.get(kind,kind)].surface_get_arrays(0)
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	if BARE.has(kind):
		var middle:=Rect2(uv[0],Vector2.ZERO)
		for q in uv:middle=middle.expand(q)
		for i in uv.size():uv[i]=(uv[i]-middle.get_center())*float(BARE[kind][1])+Vector2(BARE[kind][0])
	for i in uv.size():uv[i]*=scale
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TANGENT]=null
	var raw:=ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var tool:=SurfaceTool.new()
	tool.create_from(raw,0)
	tool.generate_tangents()
	var result:=lighter(tool.commit())
	result.surface_set_material(0,Materials.surface(name))
	meshes[kind]=result
	return result

## Twice as many pieces reach twice as far, so each keeps simpler versions of itself.
static func lighter(source_:ArrayMesh)->ArrayMesh:
	var work:=ImporterMesh.new()
	work.add_surface(Mesh.PRIMITIVE_TRIANGLES,source_.surface_get_arrays(0))
	work.generate_lods(60.,25.,[])
	var made:=work.get_mesh()
	return made if made!=null and made.get_surface_count()==1 else source_

static func reach(kind:String)->float:
	return maxf(float(PARTS[kind][1]),minf(80.,float(PARTS[kind][1])*2.))

static func install(parent:Node3D,lists:Dictionary,unit:float)->void:
	for kind:String in lists:
		var list:Array=lists[kind]
		var data:=PackedFloat32Array()
		data.resize(list.size()*16)
		var i:=0
		for entry:Array in list:
			var t:Transform3D=entry[0]
			var c:Color=entry[1]
			var b:=t.basis
			var row:=[b.x.x*unit,b.y.x*unit,b.z.x*unit,t.origin.x*unit,b.x.y*unit,b.y.y*unit,b.z.y*unit,t.origin.y*unit,b.x.z*unit,b.y.z*unit,b.z.z*unit,t.origin.z*unit,c.r,c.g,c.b,1.]
			for k in 16:data[i+k]=row[k]
			i+=16
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D
		many.use_colors=true
		many.mesh=mesh(kind)
		many.instance_count=list.size()
		many.buffer=data
		var node:=MultiMeshInstance3D.new()
		node.name="HeritageNear_"+kind.to_pascal_case()
		node.multimesh=many
		node.visibility_range_end=reach(kind)
		node.visibility_range_end_margin=reach(kind)*.08
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind.begins_with("ivy") or kind in ["bracket","skull"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("early_stage",3)
		node.set_meta("wall_sculpt",0)
		if PARTS[kind].size()>2:node.set_meta("house_roof",true)
		parent.add_child(node)
