extends Node3D
## Draws the places of resource_grounds.gd: one batch per mesh on the campaign map,
## fitted to the ground of its tile in the detail map.

const Grounds:=preload("res://scripts/resource_grounds.gd")
const Art:=preload("res://scripts/resource_art.gd")
const Terrain:=preload("res://scripts/world_terrain.gd")
const LocalTerrain:=preload("res://scripts/detail_terrain.gd")
const Grid:=preload("res://scripts/campaign_grid.gd")
const SCALE:=.04
const Carpet:=preload("res://scripts/resource_carpet.gdshader")
const NEAR:=62.0

## The campaign map shows fewer, larger plants.
static func stretch(kind: String) -> float:
	return 2.8 if kind in Grounds.TREES else 4.1

static var carpets: Dictionary={}

# ----------------------------------------------------------------- campaign map

static func works_scale(place: Dictionary) -> float:
	return clampf(float(place.radius)*4.2/34.0,.55,1.35)

## Local yard of a mine: where the rock face meets the level ground.
static func yard(place: Dictionary) -> float:
	return .62 if place.good=="stone" else .44 if place.good in ["clay","oil"] else .30

static func add_world(root: Node3D,host: Node,list: Array) -> void:
	if list.is_empty():return
	var batches:={};var cover:={}
	var samples:Variant=host.world_mesh_samples
	var spot:=func(p: Vector2)->Vector3:
		return Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,Terrain.mesh_elevation(samples,p.x,p.y),(p.y-Grid.WORLD_CENTER_Z)*SCALE)
	for place:Dictionary in list:
		var band:int=host.world_towns.tree_band(place.at) if host.world_towns!=null else 0
		if place.hill:
			var at:Vector3=spot.call(place.at);var low:=at.y;var size:=float(place.radius)*SCALE
			for i in 6:low=minf(low,spot.call(place.at+Vector2.from_angle(TAU*i/6.0)*place.radius*.55).y)
			at.y=lerpf(low,at.y,.5)
			var turn:=Basis(Vector3.UP,place.yaw)
			put(batches,[place.good+("_cut" if place.worked else "_wild"),place.variant,band,""],Transform3D(turn.scaled_local(Vector3(size,float(place.height)*SCALE,size)),at))
			if place.worked:
				var front:Vector2=Vector2(sin(place.yaw),cos(place.yaw))*yard(place)*place.radius
				var feet:Vector3=spot.call(place.at+front);feet.y=lerpf(feet.y,at.y,.5)
				put(batches,["%s_works_%d"%[place.good,place.age],0,band,""],Transform3D(turn.scaled(Vector3.ONE*works_scale(place)*SCALE/4.2*2.0),feet))
		else:
			for item:Array in Grounds.plants(place,stretch(place.kind)):
				var size:float=item[3]*SCALE/4.2*stretch(place.kind)*1.06
				put(batches,[place.kind,item[2],band,""],Transform3D(Basis(Vector3.UP,item[1]).scaled(Vector3.ONE*size),spot.call(item[0])))
			if place.worked:put(batches,[place.kind,place.age,band,"farm"],Transform3D(Basis(Vector3.UP,place.yaw).scaled(Vector3.ONE*SCALE/4.2*2.5),spot.call(Grounds.farm_spot(place))))
			if not cover.has(band):cover[band]=[]
			cover[band].append(place)
	for key:Array in batches:
		var mesh:=Art.farmstead(key[0],key[1],true,true) if key[3]=="farm" else Art.mesh(key[0],key[1],not key[0].ends_with("_cut") and not key[0].ends_with("_wild"),true)
		var node:=batch(mesh,batches[key]);root.add_child(node)
		node.set_meta("town_band",key[2]);node.set_meta("last_zoom",170.0 if "_" in str(key[0]) else 120.0)
		host.world_vegetation.show_batch(node)
	for band:int in cover:
		var node:=MeshInstance3D.new();node.name="ResourceSoil"
		node.mesh=carpet(cover[band],func(p):return spot.call(p)+Vector3.UP*.011,Vector2.ONE*SCALE,10,true)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node);node.set_meta("town_band",band);node.set_meta("last_zoom",170.0)
		host.world_vegetation.show_batch(node)

static func put(batches: Dictionary,key: Array,frame: Transform3D) -> void:
	if not batches.has(key):batches[key]=[]
	batches[key].append(frame)

static func batch(mesh: Mesh,frames: Array) -> MultiMeshInstance3D:
	var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=mesh;multi.instance_count=frames.size()
	for i in frames.size():multi.set_instance_transform(i,frames[i])
	var node:=MultiMeshInstance3D.new();node.multimesh=multi;node.name="ResourceGround"
	return node

## A thin cover of tilled or flowering soil that follows the ground.
static func carpet(list: Array,spot: Callable,scale: Vector2,steps: int,overview: bool,only:=Rect2()) -> ArrayMesh:
	var vertices:=PackedVector3Array();var colors:=PackedColorArray();var normals:=PackedVector3Array();var uvs:=PackedVector2Array();var indices:=PackedInt32Array()
	for place:Dictionary in list:
		var frame_x:=Vector2(cos(place.yaw),-sin(place.yaw));var frame_y:=Vector2(sin(place.yaw),cos(place.yaw))
		var first:=vertices.size();var n:=steps*2+1
		for j in n:
			for i in n:
				var u:=float(i-steps)/steps*1.06;var v:=float(j-steps)/steps*1.06
				var p:Vector2=place.at+(frame_x*u+frame_y*v)*place.radius
				vertices.append(spot.call(p));normals.append(Vector3.UP)
				var ink:Color=Grounds.soil(place,u,v,p).srgb_to_linear();colors.append(ink)
				# Across the rows, in metres.
				uvs.append(Vector2(u,v)*place.radius*4.2/float(Grounds.SPACING[place.kind].y)/(stretch(place.kind) if overview else 1.0) if place.worked else Vector2(0,.5))
		for j in n-1:
			for i in n-1:
				var a:=first+j*n+i
				if maxf(maxf(colors[a].a,colors[a+1].a),maxf(colors[a+n].a,colors[a+n+1].a))<.01:continue
				if only.has_area():
					var p:Vector2=place.at+(frame_x*((i+.5-steps)/steps)+frame_y*((j+.5-steps)/steps))*1.06*place.radius
					if not only.has_point(p):continue
				indices.append_array(PackedInt32Array([a,a+1,a+n,a+1,a+n+1,a+n]))
	var mesh:=ArrayMesh.new()
	if indices.is_empty():return mesh
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not carpets.has(overview):
		var paint:=ShaderMaterial.new();paint.shader=Carpet;paint.set_shader_parameter("grain_map",Art.GRAIN);paint.set_shader_parameter("overview",overview)
		carpets[overview]=paint
	mesh.surface_set_material(0,carpets[overview])
	return mesh

# ------------------------------------------------------------------- detail map

var host: Node
var tile: Vector2i
var heights: Array=[]
var visual:=PackedVector4Array()
var shown:=0
var hills: Array=[]
var clock:=0.0

func setup(from: Node,at: Vector2i,tile_heights: Array,tile_visual: PackedVector4Array) -> void:
	host=from;tile=at;heights=tile_heights;visual=tile_visual;name="ResourceGrounds"
	redraw()

func ground(p: Vector2) -> float:
	if absf(p.x)<=112.5 and absf(p.y)<=97.5:return LocalTerrain.visual_rendered_height(heights,visual,p.x,p.y)
	var center:=Grid.center(tile.x,tile.y)
	return host.world_vegetation.detail_ground_at(center+p/Grounds.XZ,center,heights,visual,false)

static func inside(p: Vector2) -> bool:
	return p.x>=-112.5 and p.x<112.5 and p.y>=-97.5 and p.y<97.5

## How far the hills of this tile raise what stands at this point.
func lift(x: float,z: float) -> float:
	var most:=0.0
	for item:Array in hills:
		var place:Dictionary=item[0];var rel:Vector2=(Vector2(x,z)-item[1])/Grounds.XZ/float(place.radius)
		if rel.length_squared()>1.25:continue
		var u:=rel.x*cos(place.yaw)-rel.y*sin(place.yaw);var v:=rel.x*sin(place.yaw)+rel.y*cos(place.yaw)
		most=maxf(most,Art.rise(place.good,place.variant,place.worked,u,v)*float(place.height)*3.8)
	return most

func _process(delta: float) -> void:
	clock+=delta
	if clock<2.0:return
	clock=0.0
	if is_instance_valid(host) and signature(host.world_vegetation.grounds.over(tile))!=shown:redraw()

static func signature(list: Array) -> int:
	return hash(list.map(func(p):return [p.good,p.at,p.radius,p.worked,p.age]))

func redraw() -> void:
	for child in get_children():child.queue_free()
	var list:Array=host.world_vegetation.grounds.over(tile)
	shown=signature(list);hills.clear()
	var center:=Grid.center(tile.x,tile.y)
	for place:Dictionary in list:
		var at:Vector2=(place.at-center)*Grounds.XZ
		if place.hill:hills.append([place,at]);hill(place,at)
		else:field(place,at,center)

func fitted(source: ArrayMesh,frame: Basis,at: Vector2,base: float,follow:=1.0) -> MeshInstance3D:
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	# Each tile draws the triangles whose middle lies inside it.
	var kept:=PackedInt32Array()
	for i in range(0,points.size(),3):
		var middle:=frame*((points[i]+points[i+1]+points[i+2])/3.0)
		if inside(at+Vector2(middle.x,middle.z)):kept.append(i)
	if kept.is_empty():return null
	if kept.size()*3<points.size():
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
			var from:Variant=arrays[slot];var to:Variant=from.duplicate();to.resize(kept.size()*3)
			for k in kept.size():
				for n in 3:to[k*3+n]=from[kept[k]+n]
			arrays[slot]=to
		points=arrays[Mesh.ARRAY_VERTEX];normals=arrays[Mesh.ARRAY_NORMAL]
	var turned:=frame.inverse().transposed();var seen:={}
	for i in points.size():
		var p:=frame*points[i];var key:=Vector2i(roundi(p.x*4),roundi(p.z*4))
		if not seen.has(key):seen[key]=ground(at+Vector2(p.x,p.z))-base
		p.y+=seen[key]*follow;points[i]=p;normals[i]=(turned*normals[i]).normalized()
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=null;arrays[Mesh.ARRAY_INDEX]=null
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,source.surface_get_material(0))
	var node:=MeshInstance3D.new();node.mesh=mesh;node.position=Vector3(at.x,base,at.y)
	return node

func hill(place: Dictionary,at: Vector2) -> void:
	var radius:=float(place.radius);var base:=ground(at)
	var frame:=Basis.from_scale(Vector3(4.5,1.0,3.9))*Basis(Vector3.UP,place.yaw).scaled_local(Vector3(radius,float(place.height)*3.8,radius))
	var body:=fitted(Art.mesh(place.good+("_cut" if place.worked else "_wild"),place.variant,false,false),frame,at,base)
	if body!=null:body.name="MineralHill";add_child(body)
	if not place.worked:return
	var front:Vector2=Vector2(sin(place.yaw),cos(place.yaw))*yard(place)*radius*Grounds.XZ
	var foot:=at+front;var size:=works_scale(place)*1.25
	if not inside(foot):return
	var works:=fitted(Art.mesh("%s_works_%d"%[place.good,place.age],0,false,false),Basis(Vector3.UP,place.yaw).scaled(Vector3.ONE*size),foot,ground(foot))
	if works!=null:works.name="MineWorks";add_child(works)

func field(place: Dictionary,at: Vector2,center: Vector2) -> void:
	var blocks:={}
	for item:Array in Grounds.plants(place,1.0):
		var p:Vector2=(item[0]-center)*Grounds.XZ
		if not inside(p):continue
		var y:=ground(p)
		if y<.06:continue
		put(blocks,[item[2],floori(p.x/28.0),floori(p.y/28.0)],Transform3D(Basis(Vector3.UP,item[1]).scaled(Vector3.ONE*float(item[3])*1.18),Vector3(p.x,y-.04,p.y)))
	for key:Array in blocks:
		var middle:=Vector3.ZERO
		for frame:Transform3D in blocks[key]:middle+=frame.origin
		middle/=blocks[key].size()
		var frames:Array=blocks[key].map(func(f):return Transform3D(f.basis,f.origin-middle))
		for far:bool in [false,true]:
			var node:=batch(Art.mesh(place.kind,key[0],far,false),frames);node.position=middle
			if far:node.visibility_range_begin=NEAR
			else:node.visibility_range_end=NEAR
			node.visibility_range_begin_margin=6.0;node.visibility_range_end_margin=6.0
			add_child(node)
	if place.worked:
		var spot:Vector2=(Grounds.farm_spot(place)-center)*Grounds.XZ
		var farm:=fitted(Art.farmstead(place.kind,place.age,false,false),Basis(Vector3.UP,place.yaw),spot,ground(spot));
		if farm!=null:farm.name="Farmstead";add_child(farm)
	var soil:=MeshInstance3D.new();soil.name="ResourceSoil"
	soil.mesh=carpet([place],func(p):
		var q:Vector2=(p-center)*Grounds.XZ
		return Vector3(q.x,ground(q)+.07,q.y),Grounds.XZ,30,false,Rect2(center-Vector2.ONE*25.0,Vector2.ONE*50.0))
	soil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(soil)
