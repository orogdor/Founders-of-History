extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const VARIANTS := 8
const MEADOW := "meadow"
const FOREST := "forest"
const SOIL := "soil"
const REED := "reed"
const WOOD := "wood"
const STONE := "stone"
const PLASTER := "plaster"
const TILE := "tile"
const EARTH := "earth"
const WEAVE := "weave"
const SAND := "sand"
const BARK := "bark"
const FOLIAGE := "foliage"
const WATER := "water"
const ROOT := "res://assets/painted/variants/"
const STOCK_SOURCES = preload("res://data/painted_stock_sources.json")
const WORLD_SHADER = preload("res://scripts/painted_world_building.gdshader")
const RELIEF_SHADER = preload("res://scripts/painted_surface.gdshader")
const DEPTH_METRES := {
	REED: 0.027, WOOD: 0.012, STONE: 0.033, PLASTER: 0.007, TILE: 0.029,
	EARTH: 0.013, WEAVE: 0.028, SAND: 0.005, "brick": 0.021, "linen": 0.004,
}

const FINISHES := {
	"reed": REED, "thatch": REED, "wood": WOOD, "stave": WOOD,
	"stone": STONE, "cyclopean": STONE, "plaster": PLASTER,
	"prestigePlaster": PLASTER, "halftimber": PLASTER, "tile": TILE,
	"weave": WEAVE, "mudbrick": "brick", "earth": EARTH, "bark": BARK,
}

# Stock GLBs share texture families. Match the imported texture's stable ID,
# since the same surface material has a different name in each GLB.
const STOCK_FINISHES := {
	"5eab4ae1": REED, "40e4e7d9": REED, "a1c0e2f1": REED, "07db34ab": REED,
	"465e1fa0": WOOD, "7f58f9d4": WOOD, "a7ee85b4": WOOD, "10263ad7": WOOD,
	"98efe880": STONE, "62d19299": STONE, "a5aa04bc": STONE, "af9e91d4": STONE, "9825e2c4": STONE,
	"995cbde2": PLASTER, "01d22606": PLASTER, "9f2e6892": PLASTER,
	"8317a31e": TILE,
	"ecccb9e5": WEAVE,
}

static var stock_materials: Dictionary = {}
static var textures: Dictionary = {}
static var procedural_materials: Dictionary = {}
static var distant_material: ShaderMaterial


static func variant_at(tile: Vector2i, site: Vector2, kind: String) -> int:
	var cell_x := tile.x * 1800 + roundi(site.x * 8.0)
	var cell_z := tile.y * 1560 + roundi(site.y * 8.0)
	return posmod(hash(Vector3i(cell_x, cell_z, kind.hash())), VARIANTS)


static func texture(family: String, variant: int, height := false) -> Texture2D:
	Aside.breathe()
	var name := "%s_%d%s" % [family, posmod(variant, VARIANTS), "_height" if height else ""]
	if not textures.has(name):
		textures[name] = load(ROOT + name + ".png")
	return textures[name]


static func atlas(family: String) -> Texture2D:
	var name := family + "_atlas"
	if not textures.has(name):
		textures[name] = load(ROOT + name + ".png")
	return textures[name]


static func apply_height(material: BaseMaterial3D, family: String, variant: int) -> void:
	Aside.breathe()
	material.heightmap_texture = texture(family, variant, true)
	material.heightmap_enabled = material.heightmap_texture != null and not material.uv1_triplanar
	material.heightmap_scale = 1.6 if family in [STONE, TILE, REED] else 0.85
	material.heightmap_deep_parallax = false
	material.set_meta("painted_depth", depth_for(family))
	material.set_meta("painted_family", family)
	var pigment:=family.to_lower()
	material.set_meta("painted_roof", "tile" in pigment or "shingle" in pigment or "reed" in pigment or "straw" in pigment)
	material.set_meta("painted_plaster", "plaster" in pigment or "stucco" in pigment or "lime" in pigment)
	if family.begins_with("period_") or family.begins_with("designer_") or family.begins_with("stock_") or family in [WOOD,STONE,PLASTER,REED,TILE,SOIL,WEAVE,EARTH,BARK,"brick","linen","metal"]:
		var name := "%s_%d_normal" % [family,posmod(variant,VARIANTS)]
		if not textures.has(name):
			textures[name]=load(ROOT+name+".png")
		material.normal_texture=textures[name]
		material.normal_enabled=material.normal_texture!=null
		material.normal_scale=0.9 if family in [REED,STONE,TILE] else 0.74
		material.roughness=0.74 if family==TILE else 0.84 if family==WOOD else 0.91
		material.metallic_specular=0.30 if family in [WOOD,TILE] else 0.23


static func depth_for(family: String) -> float:
	if DEPTH_METRES.has(family):
		return float(DEPTH_METRES[family])
	var name := family.to_lower()
	if "plaster" in name or "stucco" in name or "lime" in name:
		return DEPTH_METRES[PLASTER]
	if "brick" in name or "masonry" in name or "stone" in name or "basalt" in name:
		return DEPTH_METRES[STONE]
	if "tile" in name or "shingle" in name:
		return DEPTH_METRES[TILE]
	return 0.012


static func relief_material(source: BaseMaterial3D,roof:=false) -> ShaderMaterial:
	Aside.breathe()
	var owner_id := source.get_instance_id()
	# The same sheet metal can be used on a facade, a roof and a machine.
	# Cache a separate weather-enabled shader for explicitly marked roofs.
	var roof_only:=roof and not bool(source.get_meta("painted_roof",false))
	var owner_key:=&"painted_roof_owner" if roof_only else &"painted_relief_owner"
	var cache_key:=&"painted_roof_material" if roof_only else &"painted_relief_material"
	if source.get_meta(owner_key, 0) == owner_id:
		return source.get_meta(cache_key) as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = RELIEF_SHADER
	material.set_shader_parameter("surface_fields", preload("res://assets/domestic/shell/surface_fields.png"))
	# Variants carry a family even when the file has a palette suffix.
	# Envelope materials use their unsuffixed names directly.
	var pattern := source.albedo_texture.resource_path.get_file().get_basename() if source.albedo_texture else ""
	var family := str(source.get_meta("painted_family", pattern))
	if family in ["boarding", "split", "shakes", "clapboard", "combed_reed", "palm_mat", WOOD, REED, BARK,
		"period_lappedPine", "period_modernCedar", "period_navalPlank", "period_norseShingle", "period_norseTimber",
		"designer_atlas-wood", "designer_proc-bark", "designer_proc-plank", "designer_proc-roofplank", "designer_proc-shingle"]:
		material.set_shader_parameter("detail_grain", 1)
	elif family in ["adobe", "rammed", EARTH, PLASTER, "period_dampClay", "designer_land-earth", "designer_proc-mudbrick"] or source.get_meta("painted_plaster", false):
		material.set_shader_parameter("detail_grain", 2)
	if family == WOOD: material.set_shader_parameter("bleached_wood", 0.44)
	material.set_shader_parameter("tint", source.albedo_color)
	material.set_shader_parameter("albedo_map", source.albedo_texture)
	material.set_shader_parameter("height_map", source.heightmap_texture)
	material.set_shader_parameter("use_vertex_tint", source.vertex_color_use_as_albedo)
	material.set_shader_parameter("texture_scale", source.uv1_scale)
	material.set_shader_parameter("texture_offset", source.uv1_offset)
	material.set_shader_parameter("triplanar", source.uv1_triplanar)
	material.set_shader_parameter("material_roughness", source.roughness)
	if source.has_meta("envelope_metal"):material.set_shader_parameter("material_metallic",source.metallic)
	material.set_shader_parameter("depth_m", source.get_meta("painted_depth"))
	material.set_shader_parameter("roof_pigment",roof or bool(source.get_meta("painted_roof",false)))
	material.set_shader_parameter("weathered_plaster",source.get_meta("painted_plaster",false))
	source.set_meta(owner_key, owner_id)
	source.set_meta(cache_key, material)
	return material


static func apply_relief(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for slot in node.mesh.get_surface_count():
			var source := node.get_active_material(slot) as BaseMaterial3D
			if source == null or not source.has_meta("painted_depth") or source.heightmap_texture == null or source.albedo_texture == null:
				continue
			if source.emission_enabled or (source.metallic > 0.15 and not source.has_meta("envelope_metal")) or source.roughness < 0.68 or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var roof:=bool(node.get_meta("house_roof",false))
			var shader:=relief_material(source,roof)
			if roof and node.material_override!=null:
				# Mesh-level overrides win over per-surface overrides. The terrace
				# deck is a box with a mesh override, unlike the rafter surfaces.
				node.material_override=shader
				break
			node.set_surface_override_material(slot,shader)
	for child in node.get_children():
		apply_relief(child)


static func apply_stock(node: Node, variant := 0) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			var source := node.get_active_material(surface) as BaseMaterial3D
			if source == null or source.albedo_texture == null:
				continue
			var filename := source.albedo_texture.resource_path.get_file().get_basename()
			var name := filename.trim_suffix("_crop")
			var asset_id := name.get_slice("_", name.get_slice_count("_") - 1).left(8)
			var painted: String = STOCK_FINISHES.get(asset_id, "")
			var stock_key := asset_id + ("_crop" if filename.ends_with("_crop") else "")
			if painted.is_empty() and STOCK_SOURCES.data.has(stock_key):
				painted = "stock_" + stock_key
			if painted.is_empty() or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if not stock_materials.has(source):
				stock_materials[source] = {}
			var choices: Dictionary = stock_materials[source]
			if not choices.has(variant):
				var material := source.duplicate() as BaseMaterial3D
				material.albedo_texture = texture(painted, variant)
				if painted == REED:
					var reed_tint := Color(0.91, 0.94, 1.0)
					material.albedo_color = source.albedo_color.lerp(reed_tint, 0.48) if asset_id == "07db34ab" else reed_tint
				elif not painted.begins_with("stock_"):
					material.albedo_color = source.albedo_color.lerp(Color.WHITE, 0.32 if painted == WOOD else 0.60)
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				apply_height(material, painted, variant)
				choices[variant] = material
			node.set_surface_override_material(surface, choices[variant])
	for child in node.get_children():
		apply_stock(child, variant)


static func town_material(shader: Shader, variant: int) -> ShaderMaterial:
	if not procedural_materials.has(variant):
		var material := ShaderMaterial.new()
		material.shader = shader
		for family in [WOOD, STONE, PLASTER, REED, TILE]:
			material.set_shader_parameter("painted_" + family, texture(family, variant))
		procedural_materials[variant] = material
	return procedural_materials[variant]


static func world_material() -> ShaderMaterial:
	if distant_material == null:
		distant_material = ShaderMaterial.new()
		distant_material.shader = WORLD_SHADER
		distant_material.set_shader_parameter("painted_grain", atlas(REED))
	return distant_material


static func add_water_texture(material: ShaderMaterial) -> void:
	material.set_shader_parameter("painted_water", texture(WATER, 3))
