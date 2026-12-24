extends SceneTree
## Turns the output of build_rocks.py into one resource for the game:
##   godot --headless --path . -s tools/heritage/pack_rocks.gd -- <folder with rocks.json>
func _initialize()->void:
	var from:String=OS.get_cmdline_user_args()[0]
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(from+"/rocks.json"))
	var kit:=Resource.new();var meshes:={}
	for group:String in data:
		meshes[group]=[]
		for part:Dictionary in data[group]:
			var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray()
			for i in range(0,part.p.size(),3):
				v.append(Vector3(part.p[i],part.p[i+1],part.p[i+2]));n.append(Vector3(part.n[i],part.n[i+1],part.n[i+2]).normalized())
			for i in range(0,part.c.size(),2):c.append(Color(part.c[i],part.c[i+1],0.,1.))
			var a:=[];a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_COLOR]=c;a[Mesh.ARRAY_INDEX]=PackedInt32Array(part.i)
			var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			meshes[group].append(mesh)
	kit.set_meta("meshes",meshes)
	var heaps:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(from+"/heaps.json"));var rest:={}
	for key:String in heaps:
		var flat:=PackedFloat32Array()
		for row:Array in heaps[key]:flat.append_array(PackedFloat32Array(row))
		rest[key]=flat
	kit.set_meta("heaps",rest)
	var to:="res://assets/heritage/rock/rocks.res"
	print("ROCKS ",ResourceSaver.save(kit,to,ResourceSaver.FLAG_COMPRESS)," ",FileAccess.get_file_as_bytes(to).size()/1024," kB")
	quit()
