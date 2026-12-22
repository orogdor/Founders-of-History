extends RefCounted
## The animals of the game (assets/beasts, made by tools/beasts): coat colours, fur near the camera
## and the choice of movement. All callers use make() and then animal_motion.gd pose().
const PATH:="res://assets/beasts/%s.scn"
const FUR_DISTANCE:=11.
static var scenes: Dictionary={}
static var shells: Dictionary={}
static var coats: Dictionary={}

static func has(kind: String) -> bool:return ResourceLoader.exists(PATH%kind)

static func make(kind: String,seed: int=0) -> Node3D:
	if not scenes.has(kind):scenes[kind]=load(PATH%kind)
	var animal: Node3D=(scenes[kind] as PackedScene).instantiate()
	add_fur(animal,kind)
	return animal

## Fur or wool as thin layers over the coat; built once per species, drawn only close to the camera.
static func add_fur(animal: Node3D,kind: String) -> void:
	var count:=int(animal.get_meta("shells",0))
	if count<=0:return
	var skeleton: Skeleton3D=animal.get_node("Skeleton3D");var near: MeshInstance3D=skeleton.get_node("Near")
	if not shells.has(kind):shells[kind]=layered(near.mesh as ArrayMesh,count)
	var fur:=MeshInstance3D.new();fur.name="Fur";fur.mesh=shells[kind];fur.skin=near.skin
	fur.visibility_range_end=FUR_DISTANCE;fur.visibility_range_end_margin=1.;fur.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(fur);fur.skeleton=NodePath("..")

static func layered(mesh: ArrayMesh,count: int) -> ArrayMesh:
	var a: Array=mesh.surface_get_arrays(0)
	var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var index: PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var keep:=PackedInt32Array();var map:=PackedInt32Array();map.resize(uv.size());map.fill(-1);var used:=PackedInt32Array()
	for t in range(0,index.size(),3):
		var ok:=true
		for k in 3:
			var q:=uv[index[t+k]]
			if q.x>.5:ok=false
		if not ok or maxf(uv[index[t]].y,maxf(uv[index[t+1]].y,uv[index[t+2]].y))<.06:continue
		for k in 3:
			var i:=index[t+k]
			if map[i]<0:map[i]=used.size();used.append(i)
			keep.append(map[i])
	var out: Array=[];out.resize(Mesh.ARRAY_MAX)
	var strides:={Mesh.ARRAY_TANGENT:4,Mesh.ARRAY_CUSTOM0:3,Mesh.ARRAY_BONES:4,Mesh.ARRAY_WEIGHTS:4}
	for s in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TANGENT,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		var source=a[s];var one=source.duplicate();one.clear();var width:=int(strides.get(s,1))
		for i in used:
			for k in width:one.append(source[i*width+k])
		var all=one.duplicate()
		for l in count-1:all.append_array(one)
		out[s]=all
	var high:=PackedVector2Array();var faces:=PackedInt32Array()
	for l in count:
		for i in used.size():high.append(Vector2(float(l+1)/count,0))
		for i in keep:faces.append(i+l*used.size())
	out[Mesh.ARRAY_TEX_UV2]=high;out[Mesh.ARRAY_INDEX]=faces
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	result.surface_set_material(0,mesh.surface_get_material(0))
	return result
