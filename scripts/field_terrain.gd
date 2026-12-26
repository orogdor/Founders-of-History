extends RefCounted

const Terrain=preload("res://scripts/detail_terrain.gd")
const LIFT:=0.066

static func rectangle(box:Rect2,pose:=Transform3D.IDENTITY)->PackedVector2Array:
	var polygon:=PackedVector2Array()
	for p:Vector2 in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:
		var at:=pose*Vector3(p.x,0.,p.y)
		polygon.append(Vector2(at.x,at.z))
	return polygon

# Split along the exact triangles of the detail terrain. Sampling only the
# corners (even after rotation) can leave a ridge above a huge flat quad.
static func surface(polygon:PackedVector2Array,height_at:Callable,lift:float,to_local:=Transform3D.IDENTITY)->ArrayMesh:
	var area:=Rect2(polygon[0],Vector2.ZERO)
	for point in polygon:area=area.expand(point)
	var size:=Vector2(225.,195.)
	var base:=-size*.5
	var steps:=Terrain.MESH_DIVISIONS
	var cell_size:=size/steps
	var low:=Vector2i(((area.position-base)/cell_size).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(steps-1))
	var high:=Vector2i(((area.end-base)/cell_size).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(steps-1))
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var a:=base+Vector2(x,z)*cell_size
			var b:=a+Vector2(cell_size.x,0.)
			var c:=a+Vector2(0.,cell_size.y)
			var d:=a+cell_size
			for tile:PackedVector2Array in [PackedVector2Array([a,b,c]),PackedVector2Array([b,d,c])]:
				for part:PackedVector2Array in Geometry2D.intersect_polygons(polygon,tile):
					var indices:=Geometry2D.triangulate_polygon(part)
					for i in range(0,indices.size(),3):
						var p:=part[indices[i]]
						var q:=part[indices[i+1]]
						var r:=part[indices[i+2]]
						if (q-p).cross(r-p)<0.:
							var swap:=q;q=r;r=swap
						for corner:Vector2 in [p,q,r]:
							tool.set_uv(corner*.33)
							tool.add_vertex(to_local*Vector3(corner.x,float(height_at.call(corner.x,corner.y))+lift,corner.y))
	tool.generate_normals()
	tool.index()
	return tool.commit()

# Memoize the mesh height at the shared terrain vertices. All of the
# field's planting rows and decorations reuse the same interpolation.
static func sampler(height_at:Callable)->Callable:
	var base:=Vector2(-112.5,-97.5)
	var steps:=Terrain.MESH_DIVISIONS
	var cell_size:=Vector2(225.,195.)/steps
	var corners:Dictionary={}
	var corner=func(index:Vector2i)->float:
		if not corners.has(index):
			var p:=base+Vector2(index)*cell_size
			corners[index]=height_at.call(p.x,p.y)
		return corners[index]
	return func(x:float,z:float)->float:
		var at:=((Vector2(x,z)-base)/cell_size).clamp(Vector2.ZERO,Vector2.ONE*steps)
		var lower:=Vector2i(at.floor()).min(Vector2i.ONE*(steps-1))
		var f:=at-Vector2(lower)
		var a:float=corner.call(lower)
		var b:float=corner.call(lower+Vector2i.RIGHT)
		var c:float=corner.call(lower+Vector2i.DOWN)
		if f.x+f.y<=1.:return a+f.x*(b-a)+f.y*(c-a)
		var d:float=corner.call(lower+Vector2i.ONE)
		return d+(1.-f.x)*(c-d)+(1.-f.y)*(b-d)

static func conform_mesh(node:MeshInstance3D,pose:Transform3D,height_at:Callable,base_y:float)->ArrayMesh:
	var inverse:=pose.affine_inverse()
	var source:=node.mesh
	if node.name=="FieldSoil":
		var bounds:=source.get_aabb()
		var rect:=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		var soil:=surface(rectangle(rect,pose),height_at,LIFT+pose.origin.y-base_y+bounds.end.y*pose.basis.y.length(),inverse)
		if soil.get_surface_count()>0:soil.surface_set_material(0,node.get_active_material(0))
		return soil
	var mesh:=ArrayMesh.new()
	var heights:Dictionary={};var slopes:Dictionary={}
	for i in source.get_surface_count():
		var arrays:=source.surface_get_arrays(i)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var ground_detail:=node.name in ["FieldBorder","FieldFurrows"]
		for j in vertices.size():
			var at:=pose*vertices[j]
			var key:=Vector2(at.x,at.z)
			if not heights.has(key):heights[key]=height_at.call(at.x,at.z)
			# Preserve the height of each blade, rail and furrow above its
			# original ground, even through a rotated and scaled plan.
			at.y+=float(heights[key])-base_y+LIFT
			vertices[j]=inverse*at
			if ground_detail and not uv.is_empty():uv[j]=key*.33
			if ground_detail and not normals.is_empty():
				var n:=pose.basis.inverse().transposed()*normals[j]
				if not slopes.has(key):slopes[key]=Vector2(float(height_at.call(at.x+.2,at.z))-float(height_at.call(at.x-.2,at.z)),float(height_at.call(at.x,at.z+.2))-float(height_at.call(at.x,at.z-.2)))
				var dx:float=slopes[key].x
				var dz:float=slopes[key].y
				n=Vector3(n.x-n.y*dx*2.5,n.y,n.z-n.y*dz*2.5)
				normals[j]=(pose.basis.transposed()*n).normalized()
		arrays[Mesh.ARRAY_VERTEX]=vertices
		if not normals.is_empty():arrays[Mesh.ARRAY_NORMAL]=normals
		if not uv.is_empty():arrays[Mesh.ARRAY_TEX_UV]=uv
		var primitive:int=source.surface_get_primitive_type(i) if source is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		mesh.add_surface_from_arrays(primitive,arrays)
		var material:=node.get_active_material(i)
		if material!=null:mesh.surface_set_material(i,material)
	return mesh
