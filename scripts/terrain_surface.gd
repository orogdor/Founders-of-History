extends RefCounted
## Converts the game's already generated surfaces into Terrain3D height regions.
## The simulation continues to query its authoritative campaign and city terrain.

const GroundLayers=preload("res://scripts/ground_layers.gd")
const TILE_SIZE := Vector2(225.0, 195.0)
const REGION_SIZE := 256
const CAMPAIGN_SHADER = preload("res://scripts/terrain3d_campaign.gdshader")
const PAINTED_SHADER = preload("res://scripts/terrain3d_painted.gdshader")
const CAMPAIGN_PAINT := "res://assets/painted/campaign/"
const DETAIL_PAINT := "res://assets/painted/variants/"
const NATURE_PAINT := "res://assets/painted/nature/"
const Coast=preload("res://scripts/coastal_habitats.gd")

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
	var ground := detail.get_node_or_null("TileGround") as MeshInstance3D
	if not ready_ground(ground):
		return {}
	var meshes := [detail_mesh(ground, Vector2.ZERO)]
	var tiles := {Vector2i.ZERO: lookup_tint(host, at)}
	for row in range(-2, 3):
		for column in range(-2, 3):
			var offset := Vector2i(column, row)
			tiles[offset] = lookup_tint(host, at + offset)
	var neighbor_root := detail.get_node_or_null("NeighborTiles")
	if neighbor_root != null:
		# A former centre keeps its ground inside Nature after reparenting.
		# Never substitute a tree, building or water plane by child index.
		if not neighbor_root.pending_ground.is_empty():
			return {}
		for neighbor in neighbor_root.get_children():
			if not neighbor.has_meta("coords") or neighbor.is_queued_for_deletion():
				continue
			var neighbor_ground := neighbor.get_node_or_null("TileGround") as MeshInstance3D
			if neighbor_ground == null:
				neighbor_ground = neighbor.get_node_or_null("Nature/TileGround") as MeshInstance3D
			if not ready_ground(neighbor_ground):
				return {}
			var relative: Vector2i = neighbor.get_meta("coords") - at
			meshes.append(detail_mesh(neighbor_ground, Vector2(relative) * TILE_SIZE))
	return {"meshes":meshes, "bounds":TILE_SIZE * 1.5 + Vector2.ONE, "spacing":1.0,
		"atlas":Vector2(at) * TILE_SIZE, "campaign":false, "tints":tiles}

static func ready_ground(ground: MeshInstance3D, campaign := false) -> bool:
	if not is_instance_valid(ground) or not ground.mesh is ArrayMesh or ground.mesh.get_surface_count() == 0:
		return false
	var required := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_INDEX
	required |= Mesh.ARRAY_FORMAT_TEX_UV if campaign else Mesh.ARRAY_FORMAT_TEX_UV2
	return ground.mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES and (ground.mesh.surface_get_format(0) & required) == required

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
				var surface_data := uv[a] * wa + uv[b] * wb + uv[c] * wc
				# The original sea floor is clamped at zero. A coarse clipmap
				# triangle can bridge a bay above the ocean plane, so give the
				# submerged samples depth while keeping the shore at its datum.
				if campaign and surface_data.x < 0.72:
					height -= minf(0.16, (0.72 - surface_data.x) * 0.16)
				if height < heightmap.get_pixel(x, z).r:
					continue
				heightmap.set_pixel(x, z, Color(height, 0, 0))
				tint_map.set_pixel(x, z, paint[a] * wa + paint[b] * wb + paint[c] * wc)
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
	if not images.get("height") is Image or images.height.is_empty() or not images.has("origin"):
		return null
	var textures := paint_textures(job.campaign, images)
	if textures.is_empty():
		return null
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
	# The custom shader samples the tint directly. Do not copy its mip chain
	# into a second native region colour array.
	var data: Array[Image] = [images.height, null, null]
	surface.data.import_images(data, Vector3(origin.x, 0, origin.y), 0.0, 1.0)
	if surface.data.get_region_count() == 0 or not apply_paint(surface.material, job, images, textures):
		surface.hide()
		surface.queue_free()
		return null
	return surface

static func paint_textures(campaign: bool, images: Dictionary) -> Dictionary:
	var textures := {"coastal_ground":Coast.GROUND_TEXTURE, "coastal_water_cells":Coast.water_cells}
	for family: String in ["meadow", "forest", "soil"]:
		var path := CAMPAIGN_PAINT + family + ".webp" if campaign else DETAIL_PAINT + family + "_atlas.png"
		textures["painted_" + family] = load(path)
	if campaign:
		textures["painted_stone"] = load(CAMPAIGN_PAINT + "stone.webp")
	else:
		textures["surface_fields"] = preload("res://assets/domestic/shell/surface_fields.png")
		for family: String in ["wild_grass", "limestone", "scree", "ground_micro_height"]:
			textures[family] = load(NATURE_PAINT + family + ".png")
	for key: String in ["tint", "attributes", "normals"]:
		if not images.get(key) is Image or images[key].get_size() != images.height.get_size():
			return {}
		var target := "map_normal" if key == "normals" else "map_" + key
		textures[target] = ImageTexture.create_from_image(images[key])
	for key: String in textures:
		if not textures[key] is Texture2D or not textures[key].get_rid().is_valid():
			push_warning("Missing Terrain3D texture: " + key)
			return {}
	return textures

static func apply_paint(surface: Resource, job: Dictionary, images: Dictionary, textures: Dictionary) -> bool:
	surface.shader_override = CAMPAIGN_SHADER if job.campaign else PAINTED_SHADER
	surface.shader_override_enabled = true
	# The extension adds a checker preview when its built-in texture array is empty.
	surface.show_checkered = false
	surface.set_shader_param("map_pixel_offset", Vector2(images.origin) / float(job.spacing))
	surface.set_shader_param("map_size", Vector2(images.tint.get_size()))
	surface.set_shader_param("atlas_offset", job.atlas)
	for key: String in textures:
		surface.set_shader_param(key, textures[key])
		if surface.get_shader_param(key) == null:
			push_warning("Terrain3D did not bind " + key)
			return false
	if not job.campaign:
		for key:String in GroundLayers.MAPS:surface.set_shader_param(key,GroundLayers.MAPS[key])
	return surface.get_shader_rid().is_valid()
