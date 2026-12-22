extends RefCounted
## The animals of the game (assets/beasts, made by tools/beasts): coat colours, fur near the camera
## and the choice of movement. All callers use make() and then animal_motion.gd pose().
const PATH:="res://assets/beasts/%s.scn"
const FUR_DISTANCE:=11.
static var scenes: Dictionary={}
static var shells: Dictionary={}
static var coats: Dictionary={}
## Coat colours: [multiplier, share of second colour, second colour]. Chosen by the animal's own number.
const PLAIN:=[Vector3(1,1,1),0.0,Vector3(.86,.83,.78)]
const COATS:={
	"horse":[PLAIN,[Vector3(.42,.36,.34),0.0,Vector3.ONE],[Vector3(1.05,.92,.80),0.0,Vector3.ONE],[Vector3(.72,.60,.55),0.0,Vector3.ONE],[Vector3(1.45,1.75,1.90),0.0,Vector3.ONE],[Vector3(.95,.90,.85),.44,Vector3(.80,.77,.72)],[Vector3(1.35,1.45,1.25),0.0,Vector3.ONE]],
	"cow":[PLAIN,[Vector3(1,1,1),.42,Vector3(.82,.79,.73)],[Vector3(.30,.28,.30),.46,Vector3(.84,.82,.78)],[Vector3(1.2,1.25,1.15),0.0,Vector3.ONE],[Vector3(.45,.38,.34),0.0,Vector3.ONE]],
	"ox":[PLAIN,[Vector3(1.35,1.45,1.5),0.0,Vector3.ONE],[Vector3(.55,.48,.45),0.0,Vector3.ONE],[Vector3(1,1,1),.36,Vector3(.82,.79,.73)]],
	"sheep":[PLAIN,PLAIN,[Vector3(.92,.88,.80),0.0,Vector3.ONE],[Vector3(.42,.34,.28),0.0,Vector3.ONE],[Vector3(1,1,1),.30,Vector3(.16,.11,.08)]],
	"ram":[PLAIN,[Vector3(.80,.72,.62),0.0,Vector3.ONE]],
	"goat":[PLAIN,[Vector3(1.9,1.85,1.8),0.0,Vector3.ONE],[Vector3(.45,.42,.42),0.0,Vector3.ONE],[Vector3(1,1,1),.45,Vector3(.80,.77,.72)]],
	"pig":[PLAIN,[Vector3(1,1,1),.40,Vector3(.06,.05,.05)],[Vector3(.72,.50,.38),0.0,Vector3.ONE]],
	"dog":[PLAIN,[Vector3(.42,.40,.42),0.0,Vector3.ONE],[Vector3(1.5,1.55,1.6),0.0,Vector3.ONE],[Vector3(1,1,1),.42,Vector3(.80,.77,.72)],[Vector3(.35,.30,.30),.40,Vector3(.80,.77,.72)]],
	"hen":[PLAIN,[Vector3(2.4,3.4,4.6),0.0,Vector3.ONE],[Vector3(.32,.34,.42),0.0,Vector3.ONE],[Vector3(1.35,1.25,1.0),0.0,Vector3.ONE],[Vector3(1,1,1),.45,Vector3(.78,.74,.68)]],
	"cat":[PLAIN]
}

static func has(kind: String) -> bool:return ResourceLoader.exists(PATH%kind)

static func make(kind: String,seed: int=0) -> Node3D:
	if not scenes.has(kind):scenes[kind]=load(PATH%kind)
	var animal: Node3D=(scenes[kind] as PackedScene).instantiate()
	add_fur(animal,kind)
	dye(animal,kind,seed)
	return animal

## Shared between all animals of one colour, so a herd still draws with few materials.
static func dye(animal: Node3D,kind: String,seed: int) -> void:
	var choices: Array=COATS.get(kind,[PLAIN])
	var look:=posmod(seed*7+seed/5,choices.size());var shade:=posmod(seed,3);var spots:=posmod(seed,5)
	var coat: Array=choices[look]
	var key:="%s:%d:%d:%d"%[kind,look,shade,spots if float(coat[1])>0.0 else 0]
	var skeleton:=animal.get_node("Skeleton3D")
	if not coats.has(key):
		var mat: ShaderMaterial=((skeleton.get_node("Near") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).duplicate()
		mat.set_shader_parameter("tint",(coat[0] as Vector3)*[1.0,.90,1.08][shade]);mat.set_shader_parameter("patches",coat[1]);mat.set_shader_parameter("patch_colour",coat[2]);mat.set_shader_parameter("patch_seed",float(spots)+.3)
		coats[key]=mat
	for mesh in skeleton.get_children():
		if mesh is MeshInstance3D:mesh.material_override=coats[key]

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
