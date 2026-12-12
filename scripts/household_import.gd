@tool
extends EditorScenePostImport
## Fold the two low-detail meshes into native Godot index buffers at import
## time. Each piece still takes one node and one surface in a saved town.
const LEVELS:={"Street":.010,"Distant":.028}

func _post_import(scene:Node) -> Object:
	var proxies:Array[MeshInstance3D]=[]
	for part:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		var base:=str(part.name)
		if base.ends_with("Street") or base.ends_with("Distant"):
			continue
		var main:=part.mesh.surface_get_arrays(0)
		var lods:Dictionary={}
		var previous:int=main[Mesh.ARRAY_INDEX].size()
		for suffix:String in LEVELS:
			var proxy:=part.get_parent().get_node_or_null(base+suffix) as MeshInstance3D
			if not proxy:
				push_error("Missing distance model "+base+suffix)
				continue
			var data:=proxy.mesh.surface_get_arrays(0)
			proxies.append(proxy)
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			if indices.is_empty() or indices.size()>=previous:
				continue
			previous=indices.size()
			var offset:int=main[Mesh.ARRAY_VERTEX].size()
			for i in indices.size():
				indices[i]+=offset
			for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
				main[i].append_array(data[i])
			lods[LEVELS[suffix]]=indices
		if lods.is_empty():
			continue
		# The paint shader has no normal map or tangent-space calculations.
		main[Mesh.ARRAY_TANGENT]=null
		var mesh:=ArrayMesh.new()
		mesh.resource_name=base
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,main,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		part.mesh=mesh
	for proxy in proxies:
		proxy.free()
	return scene
