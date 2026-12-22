extends SceneTree

const Humans = preload("res://scripts/human_factory.gd")
const Paint = preload("res://scripts/character_paint.gd")
const Markers = preload("res://scripts/world_marker_models.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func run() -> void:
	for body in ["man","woman","boy","girl"]:
		for age in 7:
			var human := Humans.create(body,age,"lumber",91)
			var painted_clothes := 0
			var painted_skin := false
			var painted_eyes := false
			var painted_brows := false
			var cut_with_folds := false
			for node in human.find_children("*","MeshInstance3D",true,false):
				if age==0 and node.name=="BodyCut":
					var arrays: Array=node.mesh.surface_get_arrays(0)
					var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
					var left:=0
					var right:=0
					for vertex in vertices:
						if vertex.y>0.81 and vertex.y<0.95:
							if vertex.x<0:left+=1
							else:right+=1
					if mini(left,right)<12:
						push_error("Stone Age upper leg missing under hem: "+str(body))
						quit(1)
						return
				for surface in node.mesh.get_surface_count():
					var mat: Material = node.get_active_material(surface)
					if mat is ShaderMaterial and (mat.shader == Paint.CLOTH_SHADER or mat.shader == Tailor.SHADER):
						painted_clothes += 1
					if mat is ShaderMaterial and mat.shader == Tailor.SHADER and int(mat.get_shader_parameter("uPlate")) != 0:
						var atlas := mat.get_shader_parameter("stroke_atlas") as TextureLayered
						cut_with_folds = cut_with_folds or (atlas != null and atlas.get_layers() == 32 and atlas.has_mipmaps())
					if mat is ShaderMaterial and mat.shader == Paint.EYE_SHADER:
						painted_eyes = mat.get_shader_parameter("portrait_eye") == Paint.EYE_PAINT
					if mat is ShaderMaterial and mat.shader == Paint.CARD_SHADER and bool(mat.get_shader_parameter("brow")):
						var coords: PackedVector2Array = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV2]
						painted_brows = not coords.is_empty() and mat.get_shader_parameter("locks") is Texture2D
					if mat is ShaderMaterial and mat.shader == Paint.SKIN_SHADER and mat.get_shader_parameter("skin_map") in Paint.SKIN.values():
						painted_skin = true
			human.free()
			if painted_clothes < 2 or not (painted_skin and painted_eyes and painted_brows and cut_with_folds):
				push_error("Missing painted materials on %s in era %d" % [body,age])
				quit(1)
				return

	var group := Node3D.new()
	Markers.add_people(group,"settler")
	Markers.add_people(group,"army")
	var maps := {}
	for node in group.find_children("*","MeshInstance3D",true,false):
		for surface in node.mesh.get_surface_count():
			var mat: Material = node.get_active_material(surface)
			if mat is BaseMaterial3D and mat.albedo_texture != null:
				maps[mat.albedo_texture] = true
	group.free()
	for texture: Texture2D in Paint.MARKERS.values():
		if not maps.has(texture):
			push_error("World marker is missing %s" % texture.resource_path)
			quit(1)
			return
	print("CHARACTER_CLOTHING_OK")
	quit()
