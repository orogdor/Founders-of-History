extends SceneTree

const Humans = preload("res://scripts/human_factory.gd")
const Paint = preload("res://scripts/character_paint.gd")
const Markers = preload("res://scripts/world_marker_models.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for body in ["man","woman","boy","girl"]:
		for age in 3:
			var human := Humans.create(body,age,"lumber",91)
			var painted_clothes := 0
			var painted_skin := false
			for node in human.find_children("*","MeshInstance3D",true,false):
				for surface in node.mesh.get_surface_count():
					var mat: Material = node.get_active_material(surface)
					if mat is ShaderMaterial and mat.shader == Paint.CLOTH_SHADER:
						painted_clothes += 1
					if mat is BaseMaterial3D and mat.albedo_texture in Paint.SKIN.values():
						painted_skin = true
			human.free()
			if painted_clothes < 2 or not painted_skin:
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
