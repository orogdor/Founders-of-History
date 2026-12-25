extends SceneTree
## Turns the output of build_trees.py into one mesh resource for each plant:
##   godot --headless --path . -s tools/heritage/pack_trees.gd -- <work folder>
const TO:="res://assets/heritage/plants/"

func _initialize()->void:
	var from:String=OS.get_cmdline_user_args()[0]
	var index:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(from+"/plants.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	var total:=0
	for name:String in index:
		var row:Dictionary=index[name]
		var file:=FileAccess.open(from+"/"+name+".bin",FileAccess.READ)
		var meshes:Array[ArrayMesh]=[]
		for part:Array in row.parts:
			var many:=int(part[0]);var a:=[];a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=file.get_buffer(many*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=file.get_buffer(many*12).to_vector3_array()
			a[Mesh.ARRAY_TANGENT]=file.get_buffer(many*16).to_float32_array()
			a[Mesh.ARRAY_TEX_UV]=file.get_buffer(many*8).to_vector2_array()
			a[Mesh.ARRAY_COLOR]=file.get_buffer(many*16).to_color_array()
			a[Mesh.ARRAY_INDEX]=file.get_buffer(int(part[1])*4).to_int32_array()
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},0)
			meshes.append(mesh)
		var kit:=Resource.new()
		kit.set_meta("meshes",meshes)
		kit.set_meta("atlas",str(row.get("atlas",name)))
		var to:=TO+name+".res"
		var error:=ResourceSaver.save(kit,to,ResourceSaver.FLAG_COMPRESS)
		var size:=FileAccess.get_file_as_bytes(to).size()
		total+=size
		print("PLANT ",name," ",meshes.size()," meshes ",size/1024," kB ",error_string(error))
	print("PLANTS ",total/1024," kB")
	quit()
