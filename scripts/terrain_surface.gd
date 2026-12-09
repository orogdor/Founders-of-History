extends RefCounted
## Converts the game's already generated surfaces into Terrain3D height regions.
## The simulation continues to query its authoritative campaign and city terrain.

const TILE_SIZE := Vector2(225.0, 195.0)
const REGION_SIZE := 256
const PAINTED_SHADER = preload("res://scripts/terrain3d_painted.gdshader")
const CAMPAIGN_PAINT := "res://assets/painted/campaign/"
const DETAIL_PAINT := "res://assets/painted/variants/"
const NATURE_PAINT := "res://assets/painted/nature/"
const Coast=preload("res://scripts/coastal_habitats.gd")
const HIDDEN_WORLD_SURFACE = preload("res://scripts/terrain3d_hidden_surface.gdshader")

static func available() -> bool:
	return OS.get_name() in ["Windows", "Linux"] and DisplayServer.get_name() != "headless" and ClassDB.class_exists("Terrain3D")

static func world_job(mesh: ArrayMesh, grid_size: Vector2i, atlas_center: Vector2) -> Dictionary:
	return {
		"meshes": [{"arrays": mesh.surface_get_arrays(0), "offset": Vector2.ZERO}],
		"bounds": Vector2(grid_size) + Vector2.ONE,
		"spacing": 0.25,
		"atlas": atlas_center,
		"campaign": true,
	}

static func detail_job(detail: Node3D, at: Vector2i, host: Node3D) -> Dictionary:
	var ground := detail.get_child(0) as MeshInstance3D
	var meshes := [detail_mesh(ground, Vector2.ZERO)]
	var tiles := {Vector2i.ZERO: lookup_tint(host, at)}
	for row in range(-2, 3):
		for column in range(-2, 3):
			var offset := Vector2i(column, row)
			tiles[offset] = lookup_tint(host, at + offset)
	var neighbor_root := detail.get_node_or_null("NeighborTiles")
	if neighbor_root != null:
		for neighbor in neighbor_root.get_children():
			if neighbor.has_meta("coords") and neighbor.get_child_count() > 0:
				var neighbor_ground := neighbor.get_child(0) as MeshInstance3D
				if neighbor_ground != null:
					var relative: Vector2i = neighbor.get_meta("coords") - at
					meshes.append(detail_mesh(neighbor_ground, Vector2(relative) * TILE_SIZE))
	return {"meshes":meshes, "bounds":TILE_SIZE * 1.5 + Vector2.ONE, "spacing":1.0,
		"atlas":Vector2(at) * TILE_SIZE, "campaign":false, "tints":tiles}

static func detail_mesh(ground: MeshInstance3D, offset: Vector2) -> Dictionary:
	return {"arrays":ground.mesh.surface_get_arrays(0), "offset":offset, "original":weakref(ground)}

static func lookup_tint(host: Node3D, at: Vector2i) -> Color:
	if at.x < 0 or at.y < 0 or at.x >= host.Grid.COLS or at.y >= host.Grid.ROWS:
		return Color.TRANSPARENT
	var index: int = at.y * host.Grid.COLS + at.x
	if not host.grid[index].land:
		return Color.TRANSPARENT
	var tint: Color = host.terrain_color(index)
	tint.a = float(host.is_forest_core(index))
	return tint

static func rasterize(job: Dictionary) -> Dictionary:
	var spacing: float = job.spacing
	var region_pixels := Vector2(job.bounds) / (spacing * REGION_SIZE)
	var half_size := Vector2i(region_pixels.ceil()) * REGION_SIZE
	var image_size := half_size * 2
	var heightmap := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RF)
	heightmap.fill(Color(-40.0 if job.campaign else -20.0, 0.0, 0.0))
	var tint_map := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RGBA8)
	tint_map.fill(Color("315d70"))
	var attributes := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RGBAH)
	var normals := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RG8)
	normals.fill(Color(0.5, 0.5, 0.0))
	var offset := -Vector2(half_size) * spacing
	for source in job.meshes:
		rasterize_surface(source, job, heightmap, tint_map, attributes, normals, offset)
	tint_map.generate_mipmaps()
	normals.generate_mipmaps()
	return {"height":heightmap, "tint":tint_map, "attributes":attributes, "normals":normals, "origin":offset}

static func rasterize_surface(source: Dictionary, job: Dictionary, heightmap: Image, tint_map: Image, attributes: Image, normal_map: Image, origin: Vector2) -> void:
	var arrays: Array = source.arrays
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var campaign: bool = job.campaign
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if campaign else arrays[Mesh.ARRAY_TEX_UV2]
	var offset: Vector2 = source.offset
	var spacing: float = job.spacing
	var image_size := heightmap.get_size()
	var projected := PackedVector2Array()
	var paint := PackedColorArray()
	projected.resize(positions.size())
	paint.resize(positions.size())
	for i in positions.size():
		var vertex := positions[i]
		var position := Vector2(vertex.x, vertex.z) + offset
		projected[i] = (position - origin) / spacing
		paint[i] = colors[i] if campaign else detail_tint(job.tints, position)
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var start := projected[a]
		var ab := projected[b] - start
		var ac := projected[c] - start
		var area := ab.cross(ac)
		if absf(area) < 0.00001:
			continue
		var top_left := Vector2i(start.min(projected[b]).min(projected[c]).ceil()).max(Vector2i.ZERO)
		var bottom_right := Vector2i(start.max(projected[b]).max(projected[c]).floor()).min(image_size - Vector2i.ONE)
		var inverse_area := 1.0 / area
		var cliff_a := uv[a].y if campaign else colors[a].a
		var cliff_b := uv[b].y if campaign else colors[b].a
		var cliff_c := uv[c].y if campaign else colors[c].a
		# RGB of the mesh's vertex colour was unused on detail ground; R holds
		# the shared canopy mask. The map already has a spare alpha channel.
		var stands:=Vector3(.5,.5,.5) if campaign else Vector3(colors[a].r,colors[b].r,colors[c].r)
		var n0 := normals[a]
		var n1 := normals[b]
		var n2 := normals[c]
		for z in range(top_left.y, bottom_right.y + 1):
			for x in range(top_left.x, bottom_right.x + 1):
				var point := Vector2(x, z) - start
				var wb := point.cross(ac) * inverse_area
				var wc := ab.cross(point) * inverse_area
				var wa := 1.0 - wb - wc
				if minf(wa, minf(wb, wc)) < -0.00001:
					continue
				var height := positions[a].y * wa + positions[b].y * wb + positions[c].y * wc
				if height < heightmap.get_pixel(x, z).r:
					continue
				heightmap.set_pixel(x, z, Color(height, 0, 0))
				tint_map.set_pixel(x, z, paint[a] * wa + paint[b] * wb + paint[c] * wc)
				var surface_data := uv[a] * wa + uv[b] * wb + uv[c] * wc
				attributes.set_pixel(x, z, Color(surface_data.x, surface_data.y, cliff_a * wa + cliff_b * wb + cliff_c * wc, stands.x * wa + stands.y * wb + stands.z * wc))
				var normal := (n0 * wa + n1 * wb + n2 * wc).normalized()
				normal_map.set_pixel(x, z, Color(normal.x * 0.5 + 0.5, normal.z * 0.5 + 0.5, 0.0))

static func detail_tint(tints: Dictionary, point: Vector2) -> Color:
	var tile := Vector2i((point / TILE_SIZE + Vector2(0.5, 0.5)).floor())
	var here: Color = tints.get(tile, Color.TRANSPARENT)
	var relative := (point - Vector2(tile) * TILE_SIZE) / TILE_SIZE
	var blend := relative.abs()
	var horizontal := Vector2i(1 if relative.x >= 0.0 else -1, 0)
	var vertical := Vector2i(0, 1 if relative.y >= 0.0 else -1)
	var x: Color = tints.get(tile + horizontal, here)
	var z: Color = tints.get(tile + vertical, here)
	var diagonal: Color = tints.get(tile + horizontal + vertical, here)
	return here.lerp(here if x.is_equal_approx(Color.TRANSPARENT) else x, blend.x).lerp(
		(here if z.is_equal_approx(Color.TRANSPARENT) else z).lerp(here if diagonal.is_equal_approx(Color.TRANSPARENT) else diagonal, blend.x), blend.y)

static func display(parent: Node3D, camera: Camera3D, focus: Node3D, job: Dictionary, images: Dictionary) -> Node3D:
	var surface := ClassDB.instantiate("Terrain3D") as Node3D
	if surface == null:
		return null
	surface.name = "Terrain3DGround"
	surface.free_editor_textures = false
	surface.collision_mode = 0
	surface.vertex_spacing = job.spacing
	surface.mesh_size = 64 if job.campaign else 48
	surface.mesh_lods = 7 if job.campaign else 5
	parent.add_child(surface)
	surface.set_camera(camera)
	surface.set_clipmap_target(focus)
	surface.material.world_background = 0
	var origin: Vector2 = images.origin
	var data: Array[Image] = [images.height, null, images.tint]
	surface.data.import_images(data, Vector3(origin.x, 0, origin.y), 0.0, 1.0)
	if surface.data.get_region_count() == 0:
		surface.queue_free()
		return null
	apply_paint(surface.material, job, images)
	return surface

static func apply_paint(surface: Resource, job: Dictionary, images: Dictionary) -> void:
	surface.show_checkered = false
	surface.shader_override = PAINTED_SHADER
	surface.shader_override_enabled = true
	surface.set_shader_param("map_tint", ImageTexture.create_from_image(images.tint))
	surface.set_shader_param("map_attributes", ImageTexture.create_from_image(images.attributes))
	surface.set_shader_param("map_normal", ImageTexture.create_from_image(images.normals))
	surface.set_shader_param("map_pixel_offset", Vector2(images.origin) / float(job.spacing))
	surface.set_shader_param("map_size", Vector2(images.tint.get_size()))
	surface.set_shader_param("atlas_offset", job.atlas)
	surface.set_shader_param("coastal_ground",Coast.GROUND_TEXTURE)
	surface.set_shader_param("coastal_water_cells",Coast.water_cells)
	surface.set_shader_param("campaign", job.campaign)
	for family: String in ["meadow", "forest", "soil", "sand"]:
		var path := CAMPAIGN_PAINT + family + ".webp" if job.campaign and family != "sand" else DETAIL_PAINT + family + "_atlas.png"
		surface.set_shader_param("painted_" + family, load(path))
	surface.set_shader_param("painted_stone", load(CAMPAIGN_PAINT + "stone.webp"))
	for family: String in ["wild_grass", "limestone", "scree", "ground_micro_height"]:
		surface.set_shader_param(family, load(NATURE_PAINT + family + ".png"))
	# The extension adds a checker preview when its built-in texture array is empty.
	surface.show_checkered = false

static func suppressed_ground() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HIDDEN_WORLD_SURFACE
	return material
