extends RefCounted

const Painted = preload("res://scripts/painted_building_materials.gd")
const RoadSurface = preload("res://scripts/detail_road_surface.gdshader")
const FLAT_PROFILE := [Vector2(-1, 0), Vector2(1, 0)]
const RAISED_PROFILE := [
	Vector2(-1, 0), Vector2(-0.78, 1), Vector2(-0.61, 0),
	Vector2(0.61, 0), Vector2(0.78, 1), Vector2(1, 0),
]
# Paint tint, repeats per metre, depth in metres and diffuse reflectance.
const SURFACES := {
	Painted.SOIL: [Color("b09874"), 0.26, 0.047, 0.65],
	"period_cutClay": [Color("9d8460"), 0.31, 0.028, 0.66],
	"period_aegeanGravel": [Color("beaa83"), 0.30, 0.067, 0.63],
	"period_romanBasalt": [Color("bcae94"), 0.24, 0.130, 0.61],
	"period_pavingSetts": [Color("b9ad98"), 0.24, 0.116, 0.64],
	"period_asphalt": [Color("8f918c"), 0.30, 0.032, 0.49],
}
# Material, paint tint, repeats per metre, depth in metres and edge irregularity.
const SHOULDERS := {
	Painted.SOIL: ["period_cutClay", Color("cdb27f"), 0.28, 0.054, 1.0],
	"period_cutClay": [Painted.SOIL, Color("b19870"), 0.31, 0.04, 0.65],
	"period_aegeanGravel": ["period_aegeanSlab", Color("ead19e"), 0.54, 0.100, 0.77],
	"period_romanBasalt": ["period_romanTravertine", Color("e7cfaa"), 0.65, 0.120, 0.42],
	"period_pavingSetts": ["period_medievalMasonry", Color("dcd0ac"), 0.58, 0.104, 0.49],
	"period_asphalt": ["period_boardConcrete", Color("d6d1bf"), 0.48, 0.042, 0.19],
}
# Modelled bed, its verge and the depth of the stones in metres. Asphalt
# keeps the painted map.
const Ground := preload("res://scripts/ground_layers.gd")
const MODELLED := {
	Painted.SOIL: ["earth", "earth", 0.0],
	"period_cutClay": ["earth", "gravel", 0.0],
	"period_aegeanGravel": ["gravel", "earth", 0.0],
	"period_romanBasalt": ["basalt", "gravel", 0.075],
	"period_pavingSetts": ["setts", "gravel", 0.040],
}
static var materials: Dictionary = {}


static func variant_at(tile: Vector2i) -> int:
	return posmod((tile.x * 73) ^ (tile.y * 157) ^ (tile.x * tile.y * 11), Painted.VARIANTS)


static func finish(age: int, rank: int, variant: int, local_path:=false) -> ShaderMaterial:
	var family := local_surface_for(age, rank) if local_path else surface_for(age, rank)
	var wear := traffic_wear(age, rank, local_path, family)
	var key := "%s:%d:%s:%s:%s" % [family, variant,local_path,local_path and rank>=4,wear]
	if materials.has(key):
		return materials[key]
	var surface: Array = SURFACES[family]
	var shoulder: Array = SHOULDERS[family]
	if local_path and rank<4:shoulder=[family,surface[0],surface[1],surface[2],1.0]
	var material := ShaderMaterial.new()
	material.shader = RoadSurface
	material.set_shader_parameter("albedo_map", Painted.texture(family, variant))
	material.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
	material.set_shader_parameter("height_map", Painted.texture(family, variant, true))
	material.set_shader_parameter("shoulder_map", Painted.texture(shoulder[0], variant))
	material.set_shader_parameter("shoulder_height_map", Painted.texture(shoulder[0], variant, true))
	material.set_shader_parameter("surface_color", surface[0])
	material.set_shader_parameter("surface_frequency", surface[1])
	material.set_shader_parameter("relief_metres", surface[2])
	material.set_shader_parameter("surface_reflectance", surface[3])
	material.set_shader_parameter("shoulder_color", shoulder[1])
	material.set_shader_parameter("shoulder_frequency", shoulder[2])
	material.set_shader_parameter("shoulder_relief", shoulder[3])
	material.set_shader_parameter("shoulder_roughness", shoulder[4])
	material.set_shader_parameter("dirt_track",family==Painted.SOIL)
	material.set_shader_parameter("traffic_wear",wear)
	if MODELLED.has(family):
		var bed:Array=MODELLED[family]
		Ground.bind(material)
		material.set_shader_parameter("stone_centres",Ground.CENTRES)
		material.set_shader_parameter("body_layer",float(Ground.LAYERS.find(bed[0])))
		material.set_shader_parameter("rim_layer",float(Ground.LAYERS.find(bed[1])))
		material.set_shader_parameter("stone_depth",bed[2])
	materials[key] = material
	return material


# x = a single trampled strip under feet; y = paired axle tracks. Use the
# existing local heat/regional road rank, not a random cosmetic classification.
# Do not put cart marks on Stone Age paths or on dressed stone and asphalt.
static func traffic_wear(age: int, rank: int, local_path: bool, family: String) -> Vector2:
	if family not in [Painted.SOIL, "period_cutClay", "period_aegeanGravel"]:
		return Vector2.ZERO
	if age <= 0 or rank < 2 or (local_path and rank < 3):
		return Vector2(clampf(.33 + .20 * rank, .42, .94), 0.)
	var carts := clampf(.20 + .19 * rank, .27, .88)
	return Vector2(.27, carts)


# Grade only the persistent busy lanes. Footways and individual door paths
# retain their dirt, while a main street uses the paving available in its era.
static func local_surface_for(age:int,rank:int)->String:
	if rank<3:return Painted.SOIL
	if age==0:return "period_cutClay"
	if age==1 or rank==3:return "period_aegeanGravel"
	if age==2:return "period_romanBasalt"
	if age<6:return "period_pavingSetts"
	return "period_asphalt"


static func surface_for(age: int, rank: int) -> String:
	if rank < 2:
		return Painted.SOIL
	match age:
		1: return "period_aegeanGravel"
		2: return "period_romanBasalt" if rank >= 4 else "period_aegeanGravel"
		3, 5: return "period_pavingSetts" if rank >= 3 else Painted.SOIL
		4: return "period_pavingSetts"
		6: return "period_asphalt" if rank >= 3 else "period_pavingSetts"
	return Painted.SOIL


static func vertex(mesh: SurfaceTool, point: Vector2, height: float, world_offset: Vector2, edge: float, shoulder: float, directional_wear := 1.0, contact := 1.0, density := 1.0) -> void:
	mesh.set_color(Color(contact, density, 1.0, directional_wear))
	mesh.set_uv(point + world_offset)
	mesh.set_uv2(Vector2(edge, shoulder))
	mesh.set_normal(Vector3.UP)
	mesh.add_vertex(Vector3(point.x, height, point.y))


static func ribbon(mesh: SurfaceTool, start: Vector2, end: Vector2, across: Vector2, height_at: Callable, world_offset: Vector2, lift: float, shoulder := 1.0, edge_rise := 0.0, fade_start:=false, fade_end:=false, density:=Vector2.ONE) -> void:
	# Leave the centre of a one-link trail intact when both ends fade.
	if fade_start and fade_end:
		var middle:=(start+end)*.5
		ribbon(mesh,start,middle,across,height_at,world_offset,lift,shoulder,edge_rise,true,false)
		ribbon(mesh,middle,end,across,height_at,world_offset,lift,shoulder,edge_rise,false,true)
		return
	# Intercity roads can span several metres in one strip. Keep the
	# dissolve local to the end even when those samples are far apart.
	if (fade_start or fade_end) and start.distance_squared_to(end)>2.25:
		var step:=(end-start).normalized()*1.45
		var split:=start+step if fade_start else end-step
		ribbon(mesh,start,split,across,height_at,world_offset,lift,shoulder,edge_rise,fade_start,false)
		ribbon(mesh,split,end,across,height_at,world_offset,lift,shoulder,edge_rise,false,fade_end)
		return
	var profile := RAISED_PROFILE if edge_rise > 0.0 else FLAT_PROFILE
	var size := profile.size()
	var points := PackedVector2Array()
	var heights := PackedFloat32Array()
	for anchor: Vector2 in [start, end]:
		for sample: Vector2 in profile:
			var point := anchor + across * sample.x
			points.append(point)
			heights.append(height_at.call(point.x, point.y) + lift + edge_rise * sample.y)
	for i in size - 1:
		for index in [i, size + i + 1, i + 1, i, size + i, size + i + 1]:
			var terminal:=fade_start if index<size else fade_end
			vertex(mesh, points[index], heights[index], world_offset, profile[index % size].x, shoulder, 1., 0. if terminal else 1., density.x if index<size else density.y)
