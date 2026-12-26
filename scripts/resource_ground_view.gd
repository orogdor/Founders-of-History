extends Node3D
## Draws the places of resource_grounds.gd: one batch per mesh on the campaign map,
## fitted to the ground of its tile in the detail map.

const Aside:=preload("res://scripts/aside.gd")
const Grounds:=preload("res://scripts/resource_grounds.gd")
const Plantation:=preload("res://scripts/plantation.gd")
const Art:=preload("res://scripts/resource_art.gd")
const MineralHill:=preload("res://scripts/mineral_hill.gd")
const MineWorks:=preload("res://scripts/mine_works.gd")
const Land:=preload("res://scripts/mine_ground.gd")
const Rock:=preload("res://scripts/rock_kit.gd")
const MapHill:=preload("res://scripts/mine_map.gd")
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

static func add_world(root: Node3D,host: Node,list: Array) -> void:
	if list.is_empty():return
	var batches:={};var cover:={};var kits:={}
	var samples:Variant=host.world_mesh_samples
	var spot:=func(p: Vector2)->Vector3:
		return Vector3((p.x-Grid.WORLD_CENTER_X)*SCALE,Terrain.mesh_elevation(samples,p.x,p.y),(p.y-Grid.WORLD_CENTER_Z)*SCALE)
	for place:Dictionary in list:
		var band:int=host.world_towns.tree_band(place.at) if host.world_towns!=null else 0
		if place.hill:
			MapHill.collect(kits,place,band,spot)
			if place.worked:
				put(batches,["%s_works_%d"%[place.good,place.age],0,band,""],Transform3D(Basis(Vector3.UP,place.yaw).scaled(Vector3.ONE*[1.05,1.35,1.75][int(place.size)]*SCALE/4.2*2.0),spot.call(MapHill.yard(place))))
		else:
			for item:Array in Grounds.plants(place,stretch(place.kind)):
				var size:float=item[3]*SCALE/4.2*stretch(place.kind)*1.06
				put(batches,[place.kind,item[2],band,""],Transform3D(Basis(Vector3.UP,item[1]).scaled(Vector3.ONE*size),spot.call(item[0])))
			if place.worked:put(batches,[place.kind,place.age,band,"farm"],Transform3D(Basis(Vector3.UP,place.yaw).scaled(Vector3.ONE*SCALE/4.2*2.5),spot.call(Grounds.farm_spot(place))))
			if not cover.has(band):cover[band]=[]
			cover[band].append(place)
	MapHill.install(root,host,kits)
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
	Aside.breathe()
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
		var n:=steps*2+1
		var spots:=PackedVector2Array();var inks:=PackedColorArray();var ways:=PackedVector2Array()
		for j in n:
			Aside.breathe()
			for i in n:
				var u:=float(i-steps)/steps*1.06;var v:=float(j-steps)/steps*1.06
				var p:Vector2=place.at+(frame_x*u+frame_y*v)*place.radius
				spots.append(p);inks.append(Grounds.soil(place,u,v,p).srgb_to_linear())
				# Across the rows, in metres.
				ways.append(Vector2(u,v)*place.radius*4.2/float(Grounds.SPACING[place.kind].y)/(stretch(place.kind) if overview else 1.0) if place.worked else Vector2(0,.5))
		# The height of the ground is slow to read; ask only where soil is drawn.
		var at:=PackedInt32Array();at.resize(n*n);at.fill(-1)
		for j in n-1:
			for i in n-1:
				if i%16==0:Aside.breathe()
				var a:=j*n+i
				if maxf(maxf(inks[a].a,inks[a+1].a),maxf(inks[a+n].a,inks[a+n+1].a))<.01:continue
				if only.has_area():
					var p:Vector2=place.at+(frame_x*((i+.5-steps)/steps)+frame_y*((j+.5-steps)/steps))*1.06*place.radius
					if not only.has_point(p):continue
				for k:int in [a,a+1,a+n,a+n+1]:
					if at[k]>=0:continue
					at[k]=vertices.size()
					vertices.append(spot.call(spots[k]));normals.append(Vector3.UP);colors.append(inks[k]);uvs.append(ways[k])
				indices.append_array(PackedInt32Array([at[a],at[a+1],at[a+n],at[a+1],at[a+n+1],at[a+n]]))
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

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:preload("res://scripts/aside.gd").going(self)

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
		var place:Dictionary=item[0];var rel:Vector2=(Vector2(x,z)-item[1]).rotated(place.yaw)
		if rel.length()>Land.reach(place.good,int(place.size))*1.4:continue
		most=maxf(most,Land.rise(place.good,int(place.size),int(place.variant),place.worked,rel.x,rel.y))
	return most

func _process(delta: float) -> void:
	clock+=delta
	if clock<2.0:return
	clock=0.0
	if is_instance_valid(host) and signature(host.world_vegetation.grounds.over(tile))!=shown:redraw();clear_wood()

static func signature(list: Array) -> int:
	return hash(list.map(func(p):return [p.good,p.at,p.radius,p.get("size",0),p.worked,p.get("era",p.age),p.get("gear",{})]))

func redraw() -> void:
	for child in get_children():
		if is_inside_tree():child.queue_free()
		else:child.free()
	var list:Array=host.world_vegetation.grounds.over(tile)
	shown=signature(list);hills.clear();yards.clear();crags.clear()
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
	var good:String=place.good;var size:=int(place.size);var base:=ground(at)
	var body:=MineralHill.node(host,tile,place,at,base,ground,inside)
	if body!=null:body.name="MineralHill";add_child(body)
	var above:=func(p:Vector2)->float:return ground(p)+lift(p.x,p.y)
	var turn:=Transform3D(Basis(Vector3.UP,place.yaw),Vector3(at.x,0,at.y));var kit:=Rock.new()
	for stone:Array in Land.rocks(good,size,int(place.variant),place.worked):
		var pose:Transform3D=turn*stone[2];var here:=Vector2(pose.origin.x,pose.origin.z)
		if not inside(here):continue
		var land:=ground(here);pose.origin.y+=land
		# Soil clings to the foot of a rock: in a yard that is its floor, on a slope the turf.
		if stone[0]=="crags":crags.append(Vector3(here.x,here.y,Land.CRAGS[stone[1]][0]*pose.basis.get_scale().x*.34))
		kit.add(stone[0],stone[1],pose,land+(0. if place.worked and stone[0]!="stones" else lift(here.x,here.y)),stone[3])
	var rocks:=Node3D.new();rocks.name="Rocks";add_child(rocks);kit.install(rocks,good,"Rock",60.0)
	var away:=Vector2(sin(place.yaw),cos(place.yaw));var foot:=at+away*Land.foot(good,size)
	if not place.worked or not inside(foot):return
	# From the rock face to the mine building that the track runs to.
	MineWorks.build(self,place,foot,Land.stand_off(good,size)-Land.foot(good,size)-7.0,above)
	var middle:=at+away*Land.yard_z(good,size);var half:=Land.yard_radius(good,size)
	yards.append({"x":middle.x,"z":middle.y,"rx":half*.92,"rz":half*.92,"yaw":place.yaw})
	yards.append({"x":middle.x+away.x*half*.9,"z":middle.y+away.y*half*.9,"rx":half*.72,"rz":half*.55,"yaw":place.yaw})
	clear_yards()

## A hill or a field that was opened while the tile was in sight has no trees standing in it.
func clear_wood() -> void:
	var view:=get_parent()
	if view!=null and not view.has_method("open_glades"):view=view.get_node_or_null("Nature")
	if view!=null and view.has_method("open_glades"):view.open_glades(host.world_vegetation.grounds.glades(tile))

## Miners fell the trees between the rock face and the end of their yard.
var yards: Array=[]
var crags: Array[Vector3]=[]
## A walking player goes around standing rock, and always gets out of it.
func solid(from: Vector2,to: Vector2) -> bool:
	for rock:Vector3 in crags:
		var middle:=Vector2(rock.x,rock.y)
		if to.distance_to(middle)<rock.z and to.distance_to(middle)<from.distance_to(middle):return true
	return false
func clear_yards(view: Node=null) -> void:
	if view==null:
		view=get_parent()
		if view!=null and not view.has_method("clear_area"):view=view.get_node_or_null("Nature")
	if view==null or not view.has_method("clear_area") or view.get("tree_cell")!=tile or view.resources.is_empty():return
	for resource:Dictionary in view.resources:
		if resource.kind!="tree" or resource.get("removed",false):continue
		for area:Dictionary in yards:
			var q:=(Vector2(resource.x,resource.z)-Vector2(area.x,area.z)).rotated(area.yaw).abs()
			if q.x>area.rx or q.y>area.rz+1.5:continue
			resource.removed=true;resource.cleared=true;resource.amount=0
			view.hide_tree(resource.id)
			break

## Soil of the fields that are already laid out, by place and tile.
static var tilths:={}
func tilled(place: Dictionary,center: Vector2) -> ArrayMesh:
	var key:=hash([tile,signature([place]),place.yaw])
	if not tilths.has(key):
		var made:=carpet([place],func(p):
			var q:Vector2=(p-center)*Grounds.XZ
			return Vector3(q.x,ground(q)+.07,q.y),Grounds.XZ,30,false,Rect2(center-Vector2.ONE*25.0,Vector2.ONE*50.0))
		if tilths.size()>40:tilths.clear()
		tilths[key]=made
	return tilths[key]

## The long part of the work for a tile that is not in sight yet, on the worker of aside.gd.
static func prepare(main: Node,at: Vector2i,tile_heights: Array,tile_visual: PackedVector4Array) -> void:
	var list:Array=main.world_vegetation.grounds.over(at)
	if list.is_empty() or ready_views.has(at) and ready_views[at].shown==signature(list) and ready_views[at].visual==tile_visual:return
	var made:=new();made.setup(main,at,tile_heights,tile_visual)
	drop_ready(at)
	while ready_views.size()>=24:drop_ready(ready_views.keys()[0])
	ready_views[at]=made

## Finished hills and fields of tiles that are not in sight yet.
static var ready_views:={}
static func drop_ready(at: Vector2i) -> void:
	if not ready_views.has(at):return
	var old:Variant=ready_views[at];ready_views.erase(at)
	if is_instance_valid(old):old.free()
static func forget_ready() -> void:
	for at:Vector2i in ready_views.keys():drop_ready(at)

static func lay(parent: Node3D,main: Node,at: Vector2i,tile_heights: Array,tile_visual: PackedVector4Array) -> void:
	var list:Array=main.world_vegetation.grounds.over(at)
	if ready_views.has(at):
		var made:Node3D=ready_views[at]
		if made.host==main and made.shown==signature(list) and made.visual==tile_visual and made.heights==tile_heights:
			ready_views.erase(at);parent.add_child(made);made.clear_yards();return
		drop_ready(at)
	var places:=new();parent.add_child(places);places.setup(main,at,tile_heights,tile_visual)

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
			var node:=batch(Plantation.mesh(place.kind,key[0],far) if Plantation.has(place.kind,far) else Art.mesh(place.kind,key[0],far,false),frames);node.position=middle
			if far:node.visibility_range_begin=NEAR
			else:node.visibility_range_end=NEAR
			node.visibility_range_begin_margin=6.0;node.visibility_range_end_margin=6.0
			add_child(node)
	if place.worked:
		var spot:Vector2=(Grounds.farm_spot(place)-center)*Grounds.XZ
		var farm:=fitted(Art.farmstead(place.kind,place.age,false,false),Basis(Vector3.UP,place.yaw),spot,ground(spot));
		if farm!=null:farm.name="Farmstead";add_child(farm)
	var soil:=MeshInstance3D.new();soil.name="ResourceSoil"
	soil.mesh=tilled(place,center)
	soil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(soil)
