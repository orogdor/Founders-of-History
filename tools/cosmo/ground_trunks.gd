extends SceneTree
## Postprocess the compressed Cosmo export without running its editor plugin.
## godot --headless --path . -s tools/cosmo/ground_trunks.gd -- <new-output-dir> [source-dir]
## Never overwrite a source library. Branchlet textures and canopy cards are untouched.
const SPECIES := ["oak","lime","birch","pine","spruce","palm"]

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():push_error("Provide a separate output directory");quit(2);return
	var dst:=ProjectSettings.globalize_path(args[0]).simplify_path()
	var src:=ProjectSettings.globalize_path(args[1] if args.size()>1 else "res://assets/cosmo-trees").simplify_path()
	if src==dst or not dst.is_absolute_path():push_error("Output must be separate and absolute");quit(2);return
	if DirAccess.make_dir_recursive_absolute(dst)!=OK:quit(3);return
	for species:String in SPECIES:
		var lib:=ResourceLoader.load(src.path_join(species+".res"),"MeshLibrary") as MeshLibrary
		if lib==null or lib.has_meta("foh_rooted_version"):push_error("Please use the original Cosmo bake");quit(3);return
		var copy:=MeshLibrary.new()
		for id:int in lib.get_item_list():
			var mesh:=grounded(lib.get_item_mesh(id),species,id)
			copy.create_item(id);copy.set_item_mesh(id,mesh)
		copy.set_meta("foh_rooted_version",1)
		if ResourceSaver.save(copy,dst.path_join(species+".res"),ResourceSaver.FLAG_COMPRESS)!=OK:quit(4);return
	print("TREE_FOOTINGS_BAKED 30 VARIANTS 3 LODS");quit()

static func grounded(mesh:Mesh,species:String,id:int)->ArrayMesh:
	var a:=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	# Some spruce exports start with low needles, several metres below the
	# lowest actual trunk ring. Measure bark only, separately at every LOD.
	var low:=INF
	for i in positions.size():
		var p:=positions[i]
		if colors[i].a<.5 and Vector2(p.x,p.z).length_squared()<2.89:low=minf(low,p.y)
	var radii:Dictionary={}
	for i in positions.size():
		var p:=positions[i];var r:=Vector2(p.x,p.z).length()
		if colors[i].a>.5 or r>1.7:continue
		if p.y<low+.12:radii[Vector2(p.x,p.z).snapped(Vector2(.01,.01))]=r
	var radius:=0.
	for r:float in radii.values():radius+=r
	radius=clampf(radius/maxi(1,radii.size()),.13,1.14)
	for i in positions.size():
		var p:=positions[i]
		if colors[i].a>.5 or Vector2(p.x,p.z).length_squared()>pow(radius*1.56,2):continue
		var t:=1.-smoothstep(low+.07,low+maxf(.74,radius*1.3),p.y)
		p.y-=(low+radius*.65+.12)*t
		p.x*=1.+t*.04;p.z*=1.+t*.04;positions[i]=p
	a[Mesh.ARRAY_VERTEX]=positions
	# Short, asymmetric triangular roots melt beneath the terrain at their
	# ends. They share the original bark surface; distant LODs gain no faces.
	var before:int=a[Mesh.ARRAY_INDEX].size()/3
	if id%3==0 and species!="palm":
		var roots:=mini(4 if species!="birch" else 3,(1400-before)/7)
		for j in roots:
			var angle:=j*TAU/roots+.32*sin(float(id)+j*4.3)+id*.83
			var d:=Vector3(cos(angle),0,sin(angle));var s:=Vector3(-d.z,0,d.x)
			var width:=radius*(.21+.065*sin(id*.37+j));var end:=radius*(1.68+.21*cos(id+j*3.1))
			var bend:=s*radius*.13*sin(j*2.9+id*.53)
			var spine:=d*radius*.72+Vector3.UP*(radius*.59)
			var mid:=d*radius*1.19+bend
			var tip:=d*end+bend*.8-Vector3.UP*(radius*.61)
			var lo:=d*radius*.75-s*width-Vector3.UP*radius*.34;var hi:=lo+2.*s*width
			var ml:=mid-s*width*.76-Vector3.UP*radius*.32;var mh:=ml+2.*s*width*.76
			var ridge:=mid+Vector3.UP*(radius*.16)
			for f:Array in [[spine,lo,ml],[spine,ml,ridge],[spine,ridge,mh],[spine,mh,hi],[ridge,ml,tip],[ridge,tip,mh]]:
				add_face(a,f[0],f[1],f[2],d,s,radius)
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return result

static func add_face(a:Array,p:Vector3,q:Vector3,r:Vector3,d:Vector3,s:Vector3,radius:float)->void:
	var normal:Vector3=(r-p).cross(q-p).normalized()
	if normal.dot(Vector3.UP)<0:
		var swap:=q;q=r;r=swap;normal=-normal
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX];var tangents:Variant=a[Mesh.ARRAY_TANGENT]
	var tangent:=d.slide(normal).normalized()
	for pos:Vector3 in [p,q,r]:
		indices.append(points.size());points.append(pos);normals.append(normal);colors.append(Color(1,1,1,0))
		uv.append(Vector2(.32+pos.dot(s)/radius*.28,.14+pos.dot(d)*.31+pos.y*.34))
		if tangents!=null:tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
	a[Mesh.ARRAY_VERTEX]=points;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=indices;a[Mesh.ARRAY_TANGENT]=tangents
