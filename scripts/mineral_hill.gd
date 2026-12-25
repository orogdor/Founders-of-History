extends RefCounted
## The rise of the ground under the rock of a mineral, and the floor of a working yard.
## It carries the paint of the land around it, so its foot cannot be told from the meadow.
const Land:=preload("res://scripts/mine_ground.gd")
const Rock:=preload("res://scripts/rock_kit.gd")
const Ground:=preload("res://scripts/detail_ground_material.gd")
const SHADER:=preload("res://scripts/mineral_hill.gdshader")
const Grid:=preload("res://scripts/campaign_grid.gd")
const Aside:=preload("res://scripts/aside.gd")
const STEP:=.55
static var finishes:={}
## Hills that are already sculpted, by place and tile. The worker of aside.gd makes them
## before the tile comes into sight.
static var shapes:={}

static func shape(tile:Vector2i,place:Dictionary,at:Vector2,base:float,ground:Callable,inside:Callable)->ArrayMesh:
	var key:=hash([tile,place.good,int(place.size),int(place.variant),place.worked,place.yaw,at,base])
	if not shapes.has(key):
		var made:=build(place,at,base,ground,inside)
		if shapes.size()>30:shapes.clear()
		shapes[key]=made
	return shapes[key]

static func material(good:String,color:Color,forest:float)->ShaderMaterial:
	var key:="%s:%s:%s"%[good,color.to_html(),forest]
	if finishes.has(key):return finishes[key]
	var paint:=Ground.make_material(color,forest).duplicate() as ShaderMaterial
	paint.shader=SHADER
	paint.set_shader_parameter("rock_face",Rock.FACE)
	for i in 2:paint.set_shader_parameter(["rock_dark","rock_light"][i],Color(Rock.LOOK[good][i]))
	paint.set_shader_parameter("dust",{"stone":.55,"clay":.85,"oil":.0}.get(good,.16))
	finishes[key]=paint
	return paint

## `ground` gives the land below a point of the tile, `inside` whether the tile owns it.
static func build(place:Dictionary,at:Vector2,base:float,ground:Callable,inside:Callable)->ArrayMesh:
	var good:String=place.good;var size:=int(place.size);var variant:=int(place.variant);var worked:bool=place.worked
	var span:=maxf(Land.reach(good,size),Land.yard_z(good,size)+Land.yard_radius(good,size)*1.75)*1.32
	var n:=ceili(span*2./STEP);var step:=span*2./n
	var high:=PackedFloat32Array();high.resize((n+3)*(n+3));var floor_:=PackedFloat32Array();floor_.resize((n+3)*(n+3))
	for j in n+3:
		Aside.breathe()
		for i in n+3:
			var x:=-span+(i-1)*step;var z:=-span+(j-1)*step;var k:=j*(n+3)+i
			var open:=Land.yard(good,size,variant,x,z) if worked else 0.
			floor_[k]=open
			# The edge dips under the meadow; a trodden yard lies a hand above it.
			var h:=Land.rise(good,size,variant,worked,x,z)
			high[k]=maxf(h,.07*smoothstep(0.,.3,open)) if h>.02 or open>.02 else -.06
	var turn:=Basis(Vector3.UP,place.yaw)
	var used:=PackedInt32Array();used.resize((n+1)*(n+1));used.fill(-1)
	var v:=PackedVector3Array();var nn:=PackedVector3Array();var c:=PackedColorArray()
	var uv:=PackedVector2Array();var uv2:=PackedVector2Array();var index:=PackedInt32Array()
	for j in n:
		for i in n:
			if i%24==0:Aside.breathe()
			var top:=-1.
			for q:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:top=maxf(top,high[(j+1+q.y)*(n+3)+i+1+q.x])
			var middle:=turn*Vector3(-span+(i+.5)*step,0,-span+(j+.5)*step)
			if top<=-.05 or not inside.call(at+Vector2(middle.x,middle.z)):continue
			for q:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var slot:=(j+q.y)*(n+1)+i+q.x
				if used[slot]<0:
					used[slot]=v.size()
					var k:=(j+1+q.y)*(n+3)+i+1+q.x
					var p:=turn*Vector3(-span+(i+q.x)*step,0,-span+(j+q.y)*step);var here:=at+Vector2(p.x,p.z)
					var level:float=ground.call(here)
					var slope:=Vector2(ground.call(here+Vector2(.6,0))-ground.call(here-Vector2(.6,0)),ground.call(here+Vector2(0,.6))-ground.call(here-Vector2(0,.6)))/1.2
					var lean:=turn*Vector3((high[k+1]-high[k-1])/(2.*step),0,(high[k+n+3]-high[k-n-3])/(2.*step))
					p.y=level+high[k]-base
					v.append(p);nn.append(Vector3(-lean.x-slope.x,1.,-lean.z-slope.y).normalized())
					c.append(Color(0.,0.,floor_[k],1.));uv.append(here);uv2.append(Vector2(level,0.))
				index.append(used[slot])
	if index.is_empty():return null
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=nn;arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2;arrays[Mesh.ARRAY_INDEX]=index
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func node(host:Node,tile:Vector2i,place:Dictionary,at:Vector2,base:float,ground:Callable,inside:Callable)->MeshInstance3D:
	var mesh:=shape(tile,place,at,base,ground,inside)
	if mesh==null:return null
	var made:=MeshInstance3D.new()
	made.mesh=mesh
	made.position=Vector3(at.x,base,at.y)
	var index:=tile.y*Grid.COLS+tile.x
	var color:Color=host.terrain_color(index);var forest:=1. if host.is_forest_core(index) else 0.
	made.material_override=material(place.good,color,forest)
	made.set_instance_shader_parameter("painted_world_origin",Vector2(tile)*Vector2(225,195))
	Ground.blend_neighbours(made,host,host.grid,tile,color,forest)
	return made
