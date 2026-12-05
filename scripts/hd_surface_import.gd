@tool
extends EditorScenePostImport
## Binds the matching height data after the HD asset bake. Meshes, UVs and
## normal maps authored in the original GLB retain their import settings.

const Relief=preload("res://scripts/hd_texture_relief.gd")

func _post_import(scene: Node) -> Object:
	var animal:=get_source_file().begins_with("res://assets/livestock/")
	var meshes:=scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:meshes.push_front(scene)
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh==null:continue
		for surface in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(surface) as BaseMaterial3D
			if material==null:continue
			if animal:
				material.vertex_color_use_as_albedo=true
				material.vertex_color_is_srgb=true
			Relief.bind(material)
	return scene
