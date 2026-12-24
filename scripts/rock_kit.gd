extends RefCounted
## Stones, crags and squared blocks of broken rock, and the heaps they fall into.
## Models and resting places come from tools/heritage/build_rocks.py.
const STORE:=preload("res://assets/heritage/rock/rocks.res")
const SHADER:=preload("res://scripts/broken_rock.gdshader")
const FACE:=preload("res://assets/heritage/rock/rock_face.webp")
const SHAPE:=preload("res://assets/heritage/rock/rock_shape.webp")
const NEAR:=46.
## [dark, light, mineral, crusts, veins, shine, moss]
const LOOK:={
	"stone":["6b6457","bcb199","c4b48f",.10,.0,.0,.55],
	"ore":["54453b","a08a75","80452c",.68,.0,.15,.35],
	"copper":["565044","a39680","4f9a86",.62,.35,.25,.40],
	"tin":["54595b","9ba09f","d9dcd6",.10,.95,.45,.35],
	"gems":["5a575b","a5a0a6","d8cfe4",.12,.85,.60,.35],
	"clay":["6b4c3a","a98567","c49a78",.40,.0,.0,.15],
	"oil":["3a352e","776c5a","17130f",.85,.0,.75,.30]}
static var paints:={}

static func mesh(group:String,index:int)->ArrayMesh:
	var list:Array=STORE.get_meta("meshes")[group]
	return list[posmod(index,list.size())]

static func paint(good:String,metres:=1.)->ShaderMaterial:
	var key:="%s:%s"%[good,metres]
	if paints.has(key):return paints[key]
	var look:Array=LOOK[good];var p:=ShaderMaterial.new();p.shader=SHADER
	p.set_shader_parameter("rock_face",FACE);p.set_shader_parameter("rock_shape",SHAPE)
	p.set_shader_parameter("stone_dark",Color(look[0]));p.set_shader_parameter("stone_light",Color(look[1]));p.set_shader_parameter("ore_tint",Color(look[2]))
	for i in 4:p.set_shader_parameter(["ore_patch","ore_vein","ore_shine","moss"][i],look[3+i])
	p.set_shader_parameter("metres",metres)
	paints[key]=p
	return p

## Rows of heaps.json: kind of stone, place, turn, size.
static func heap(kind:String,size:int,variant:int)->Array:
	var flat:PackedFloat32Array=STORE.get_meta("heaps")["%s_%d_%d"%[kind,size,posmod(variant,2)]]
	var list:=[]
	for i in range(0,flat.size(),9):
		list.append([int(flat[i]),Transform3D(Basis(Quaternion(flat[i+4],flat[i+5],flat[i+6],flat[i+7]).normalized()).scaled(Vector3.ONE*flat[i+8]),Vector3(flat[i+1],flat[i+2],flat[i+3]))])
	return list

## Collects single pieces: [group, index, pose, height of the ground, fresh].
var pieces:=[]
func add(group:String,index:int,pose:Transform3D,ground:=0.,fresh:=0.)->void:pieces.append([group,index,pose,ground,fresh])

func add_heap(kind:String,size:int,variant:int,at:Transform3D,ground:Callable,fresh:=0.)->void:
	var level:float=at.origin.y
	for row:Array in heap(kind,size,variant):
		var pose:Transform3D=at*row[1]
		# Each stone follows the slope below it.
		var under:float=ground.call(Vector2(pose.origin.x,pose.origin.z)) if ground.is_valid() else level
		pose.origin.y+=under-level
		add("stones",row[0],pose,under,fresh)

## One batch for each model, and lighter models in the distance.
## `metres` tells how large a metre is drawn: 1, or less on the campaign map, where only
## the light models are used.
func install(parent:Node3D,good:String,label:="Rock",near:=NEAR,last:=0.,metres:=1.)->void:
	var overview:=metres<1.
	var groups:={}
	for piece:Array in pieces:
		var key:=[piece[0],posmod(piece[1],STORE.get_meta("meshes")[piece[0]].size())]
		if not groups.has(key):groups[key]=[]
		groups[key].append(piece)
	for key:Array in groups:
		for far:bool in [false,true]:
			var light:bool=STORE.get_meta("meshes").has(key[0]+"_far")
			if far and not light or overview and light and not far:continue
			var many:=MultiMesh.new();many.transform_format=MultiMesh.TRANSFORM_3D;many.use_custom_data=true
			many.mesh=mesh(key[0]+("_far" if far else ""),key[1]);many.instance_count=groups[key].size()
			for i in many.instance_count:
				var piece:Array=groups[key][i];var o:Vector3=piece[2].origin
				many.set_instance_transform(i,piece[2])
				many.set_instance_custom_data(i,Color(fposmod(sin(o.x*12.9+o.z*78.2)*43.7,1.),fposmod(o.x*.73+o.z*1.37,1.),piece[3],piece[4]))
			var node:=MultiMeshInstance3D.new();node.name="%s_%s%d%s"%[label,key[0],key[1],"_far" if far else ""]
			node.multimesh=many;node.material_override=paint(good,metres)
			if overview:node.visibility_range_end=last
			elif far:node.visibility_range_begin=near;node.visibility_range_begin_margin=3.;node.visibility_range_end=last
			elif light:node.visibility_range_end=near;node.visibility_range_end_margin=3.
			else:node.visibility_range_end=last
			parent.add_child(node)
	pieces.clear()

## A deposit as it lies in the land, in one of three sizes. `ground` gives the height of
## the land; the node stands at the height below its middle.
static func deposit(good:String,size:int,variant:int,at:Vector2,ground:Callable)->Node3D:
	var node:=Node3D.new();node.name="Deposit_"+good
	var level:float=ground.call(at);node.position=Vector3(at.x,level,at.y)
	node.set_meta("size",size)
	var kit=load("res://scripts/rock_kit.gd").new()
	var turn:=Transform3D(Basis(Vector3.UP,variant*1.7),Vector3(at.x,level,at.y))
	kit.add_heap("deposit",size,variant,turn,ground)
	# Larger deposits break out of the ground as standing rock.
	for i in size:
		var side:=Basis(Vector3.UP,variant*2.3+i*2.6);var p:Vector3=turn.origin+side*Vector3(0,0,.35*size+i*1.5)
		var s:float=[.0,.62,.98][size]*(1.-.28*i);var land:float=ground.call(Vector2(p.x,p.z))
		kit.add("crags",[3,0,2,1][(variant+i)%4],Transform3D(side.scaled(Vector3.ONE*s),Vector3(p.x,land-.10*s,p.z)),land)
	var home:=Transform3D(Basis.IDENTITY,-node.position)
	for piece:Array in kit.pieces:piece[2]=home*piece[2]
	kit.install(node,good,"Deposit")
	return node
