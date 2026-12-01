class_name WorldTerritory
extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/world_terrain.gd")

static func smooth(x: float) -> float:
	var t:=clampf(x,0,1)
	return t*t*(3.0-2.0*t)

static func field(cells: Dictionary,x: float,z: float) -> float:
	var u:=x-0.5;var v:=z-0.5;var c:=floori(u);var r:=floori(v)
	var a:=smooth(u-c);var b:=smooth(v-r)
	var q00:=1.0 if cells.has(str(c)+":"+str(r)) else 0.0
	var q10:=1.0 if cells.has(str(c+1)+":"+str(r)) else 0.0
	var q01:=1.0 if cells.has(str(c)+":"+str(r+1)) else 0.0
	var q11:=1.0 if cells.has(str(c+1)+":"+str(r+1)) else 0.0
	return lerpf(lerpf(q00,q10,a),lerpf(q01,q11,a),b)

static func point(heights: PackedFloat32Array,x: float,z: float,lift: float,mesh_samples: Variant=null) -> Vector3:
	var world_x: float=Grid.ORIGIN_X+x*50.0
	var world_z: float=Grid.ORIGIN_Z+z*50.0
	var height:=Terrain.mesh_elevation(mesh_samples,world_x,world_z) if mesh_samples!=null else Terrain.elevation(heights,world_x,world_z)
	return Vector3((x-Grid.COLS/2.0)*2.0,height+lift,(z-Grid.ROWS/2.0)*2.0)

static func fill(parent: Node3D,cells: Dictionary,heights: PackedFloat32Array,color: Color,opacity: float,mesh_samples: Variant=null) -> void:
	if cells.is_empty():return
	var occupied:Dictionary={}
	var lo:=Vector2i(Grid.COLS,Grid.ROWS);var hi:=Vector2i.ZERO
	for key in cells:
		var pair:=str(key).split(":")
		var tile:=Vector2i(int(pair[0]),int(pair[1]))
		occupied[tile]=true
		lo=lo.min(tile);hi=hi.max(tile)
	# Align the fill with the actual terrain triangles and share vertices at
	# triangle edges. The interpolated ownership field still softens the coast.
	var divisions:=Terrain.SUBDIVISIONS
	var origin:=lo-Vector2i.ONE
	var extent:=(hi-lo+Vector2i(3,3))*divisions+Vector2i.ONE
	var values:=PackedFloat32Array();values.resize(extent.x*extent.y)
	var vertex_ids:=PackedInt32Array();vertex_ids.resize(values.size());vertex_ids.fill(-1)
	var positions:=PackedVector3Array();var colors:=PackedColorArray();var indices:=PackedInt32Array()
	for iz in extent.y:
		var z:=origin.y+float(iz)/divisions-0.5
		var r:=floori(z);var v:=smooth(z-r)
		for ix in extent.x:
			var x:=origin.x+float(ix)/divisions-0.5
			var c:=floori(x);var u:=smooth(x-c)
			var north:=lerpf(float(occupied.has(Vector2i(c,r))),float(occupied.has(Vector2i(c+1,r))),u)
			var south:=lerpf(float(occupied.has(Vector2i(c,r+1))),float(occupied.has(Vector2i(c+1,r+1))),u)
			values[iz*extent.x+ix]=lerpf(north,south,v)
	for iz in extent.y-1:
		for ix in extent.x-1:
			var a:=iz*extent.x+ix;var b:=a+1;var c:=a+extent.x;var d:=c+1
			if maxf(maxf(values[a],values[b]),maxf(values[c],values[d]))<0.42:continue
			for sample:int in [a,c,b,b,c,d]:
				if vertex_ids[sample]<0:
					vertex_ids[sample]=positions.size()
					var x:=origin.x+float(sample%extent.x)/divisions
					var z:=origin.y+float(floori(float(sample)/extent.x))/divisions
					positions.append(point(heights,x,z,0.055,mesh_samples))
					colors.append(Color(1,1,1,smooth((values[sample]-0.40)/0.20)))
				indices.append(vertex_ids[sample])
	if indices.is_empty():return
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
	var geometry:=ArrayMesh.new();geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mesh:=MeshInstance3D.new();mesh.mesh=geometry
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.albedo_color.a=opacity
	mat.vertex_color_use_as_albedo=true;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material_override=mat;parent.add_child(mesh)

static func rebuild(parent: Node3D,owned: Dictionary,urban: Dictionary,explored: Dictionary,reveal_all: bool,heights: PackedFloat32Array,mesh_samples: Variant=null) -> void:
	var groups:={}
	var teams:={}
	for key in owned:
		if not reveal_all and not explored.has(key):continue
		var city: Dictionary=owned[key];var team:=int(city.team)
		if not teams.has(team):teams[team]={}
		teams[team][key]=true
		var rural: bool=not urban.get(str(int(city.id)),{}).has(key)
		var name:="%d:%d:%d" % [team,1 if rural else 0,int(city.id)]
		if not groups.has(name):groups[name]={}
		groups[name][key]=true
	# Fog and population revisions often leave the visible territory unchanged.
	# Reuse each city's fill and each team's outline while their tiles match.
	var previous: Dictionary={}
	for layer in parent.get_children():previous[layer.get_meta("territory_key")]=layer
	for name in groups:
		var layer:=changed_layer(parent,previous,name,groups[name])
		if layer==null:continue
		var parts:=str(name).split(":");var team:=int(parts[0]);var rural:=int(parts[1])==1
		fill(layer,groups[name],heights,preload("res://scripts/match_setup.gd").tint(team).darkened(0.18 if rural else 0.0),0.07 if rural else 0.11,mesh_samples)
	for team in teams:
		var layer:=changed_layer(parent,previous,"border:"+str(team),teams[team])
		if layer!=null:border(layer,teams[team],heights,preload("res://scripts/match_setup.gd").tint(team),mesh_samples)
	for layer in previous.values():
		parent.remove_child(layer);layer.queue_free()

static func changed_layer(parent: Node3D,previous: Dictionary,key: String,cells: Dictionary) -> Node3D:
	var layer: Node3D=previous.get(key)
	previous.erase(key)
	if layer!=null:
		if layer.get_meta("cells")==cells:return null
		for mesh in layer.get_children():
			layer.remove_child(mesh);mesh.queue_free()
	else:
		layer=Node3D.new();layer.set_meta("territory_key",key);parent.add_child(layer)
	layer.set_meta("cells",cells)
	return layer

static func contour_edge(points: Array,a: Vector2,b: Vector2,va: float,vb: float) -> void:
	if (va>0.0)==(vb>0.0):return
	points.append(a.lerp(b,va/(va-vb)))

static func line_quad(surface: SurfaceTool,heights: PackedFloat32Array,a: Vector2,b: Vector2,half_width: float,lift: float,mesh_samples: Variant=null) -> void:
	var direction: Vector2=(b-a).normalized();var normal:=Vector2(-direction.y,direction.x)*half_width
	for p in [a-normal,b-normal,a+normal,a+normal,b-normal,b+normal]:
		surface.add_vertex(point(heights,p.x,p.y,lift,mesh_samples))

static func border(parent: Node3D,cells: Dictionary,heights: PackedFloat32Array,color: Color,mesh_samples: Variant=null) -> void:
	if cells.is_empty():return
	# The smoothed field is uniform wherever all four neighboring tile
	# centers agree. March only the intervals which can contain a contour.
	var squares: Dictionary={}
	for key in cells:
		var coords:=str(key).split(":")
		var center:=Vector2i(int(coords[0]),int(coords[1]))
		for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1)]:
			squares[center+offset]=true
	var outer:=SurfaceTool.new();outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner:=SurfaceTool.new();inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments:=0;var step:=0.1
	var values:=PackedFloat64Array();values.resize(121)
	for square: Vector2i in squares:
		var nw:=float(cells.has("%d:%d" % [square.x,square.y]))
		var ne:=float(cells.has("%d:%d" % [square.x+1,square.y]))
		var sw:=float(cells.has("%d:%d" % [square.x,square.y+1]))
		var se:=float(cells.has("%d:%d" % [square.x+1,square.y+1]))
		if nw==ne and nw==sw and nw==se:continue
		for iz in 11:
			var blend:=smooth(iz*step)
			for ix in 11:
				var t:=smooth(ix*step)
				values[iz*11+ix]=lerpf(lerpf(nw,ne,t),lerpf(sw,se,t),blend)-0.5
		for iz in 10:
			var z:=square.y+0.5+iz*step
			if z<0:continue
			for ix in 10:
				var x:=square.x+0.5+ix*step
				if x<0:continue
				var index:=iz*11+ix
				var a:=values[index];var b:=values[index+1];var c:=values[index+12];var d:=values[index+11]
				if (a>0)==(b>0) and (b>0)==(c>0) and (c>0)==(d>0):continue
				var points: Array=[]
				contour_edge(points,Vector2(x,z),Vector2(x+step,z),a,b)
				contour_edge(points,Vector2(x+step,z),Vector2(x+step,z+step),b,c)
				contour_edge(points,Vector2(x+step,z+step),Vector2(x,z+step),c,d)
				contour_edge(points,Vector2(x,z+step),Vector2(x,z),d,a)
				for i in range(0,points.size()-1,2):
					var p: Vector2=points[i];var q: Vector2=points[i+1];var mid: Vector2=(p+q)*0.5
					var wx: float=Grid.ORIGIN_X+mid.x*50;var wz: float=Grid.ORIGIN_Z+mid.y*50
					if Terrain.height_at(heights,wx,wz)<0.6:continue
					var start: Vector2=p.lerp(q,0.2);var end: Vector2=p.lerp(q,0.8)
					line_quad(outer,heights,start,end,0.046,0.13,mesh_samples)
					line_quad(inner,heights,start,end,0.027,0.14,mesh_samples);segments+=1
	if segments==0:return
	for row in [[outer,Color("f2e3b6")],[inner,color]]:
		var node:=MeshInstance3D.new();node.mesh=row[0].commit()
		var mat:=StandardMaterial3D.new();mat.albedo_color=row[1];mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED;node.material_override=mat;parent.add_child(node)
