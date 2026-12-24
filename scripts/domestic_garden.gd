extends RefCounted
## Reusable planting groups (garden_plants.gd). These are detail meshes, never
## paid amenities, harvestable crops or additional obstacles on the navigation map.
const Furniture=preload("res://scripts/domestic_furniture.gd")
static var cache:={}
static var foliage:ShaderMaterial

static func outdoor_material()->ShaderMaterial:
	if foliage==null:
		foliage=ShaderMaterial.new()
		foliage.shader=preload("res://scripts/garden_weather.gdshader")
	return foliage

static func mesh_for(kind:String)->MeshInstance3D:
	if kind=="linen":
		var fitting:=Furniture.create("dryingFrame")
		fitting.name="Planting_"+kind
		return fitting
	if not cache.has(kind):
		var mesh:ArrayMesh=preload("res://scripts/garden_plants.gd").make(kind,outdoor_material())
		if mesh==null:return null
		cache[kind]=mesh
	var result:=MeshInstance3D.new()
	result.name="Planting_"+kind
	result.mesh=cache[kind]
	return result
