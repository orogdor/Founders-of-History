@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	for mesh: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(surface) as BaseMaterial3D
			if material:
				material.vertex_color_use_as_albedo=true
				material.vertex_color_is_srgb=true
	return scene
