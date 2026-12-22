extends RefCounted
const Motion=preload("res://scripts/atlas_coat.gdshader")
const HERDS:=["bison","horse","reindeer","antelope","elephant","camel","boar","walrus","moose"]
const PREDATORS:=["wolf","bear","polar bear","tiger","fox","snake"]
const POLAR:=["reindeer","reindeer","hare","wolf","moose","bear"]
const ICE:=["seal","seal","walrus","polar bear","reindeer"]
const WOODS:=["hare","deer","deer","boar","fox","boar","wolf","bear"]
const PLAINS:=["bison","horse","hare","antelope","antelope","wolf"]
const ARID:=["camel","antelope","snake","lizard","camel","lizard"]
const TROPICS:=["elephant","tiger","monkey","boar","monkey","deer"]
# Nose-to-rump scale in metres. The authored coat and silhouette live in the mesh.
const BODY:={
	"wolf":1.25, "bear":1.93, "polar bear":2.5, "fox":.82,
	"reindeer":1.92, "moose":2.65, "boar":1.35, "horse":2.32,
	"bison":2.74, "antelope":1.45, "camel":2.78, "elephant":4.55,
	"tiger":1.91, "monkey":.62, "lizard":.48, "snake":1.18,
	"walrus":2.74, "seal":1.86
}
static var meshes:Dictionary={}

static func choose(cell:Dictionary,mark:int)->String:
	var choices:=WOODS
	match str(cell.habitat):
		"snow","taiga","tundra","snow_mountain":choices=ICE if cell.get("seashore",false) else POLAR
		"steppe":choices=PLAINS
		"jungle":choices=TROPICS
		"grassland":choices=PLAINS if mark%3==0 else WOODS
		"desert","mesa":choices=ARID
	return choices[posmod(mark,choices.size())]

const Beasts=preload("res://scripts/beasts.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")

## Every animal looks along +Z and stands on y=0.
static func model(kind:String,mark:int)->Node3D:
	var file:=kind.replace(" ","_")
	if Beasts.has(file):
		var beast:=Beasts.make(file,mark)
		beast.name=kind.capitalize()
		beast.scale=Vector3.ONE*(.94+.031*posmod(mark,5))
		return beast
	var root:=Node3D.new()
	root.name=kind.capitalize()
	var old:=painted(kind,mark)
	old.name="Painted";old.rotation.y=-PI*.5
	root.add_child(old)
	return root

static func painted(kind:String,mark:int)->MeshInstance3D:
	if not meshes.has(kind):
		meshes[kind]=load("res://assets/living_atlas/"+kind.replace(" ","_")+".res")
	var node:=MeshInstance3D.new()
	node.name=kind.capitalize()
	node.mesh=meshes[kind]
	node.scale=Vector3.ONE*float(BODY[kind])*(.94+.031*posmod(mark,5))
	var mat:=ShaderMaterial.new()
	mat.shader=Motion
	mat.set_shader_parameter("hide_paint",preload("res://assets/painted/hide.webp"))
	mat.set_shader_parameter("gait",1 if kind=="snake" else 2 if kind in ["walrus","seal","lizard"] else 0)
	mat.set_shader_parameter("coat",Vector3.ONE*(.89+.045*posmod(mark,5)))
	node.material_override=mat
	node.extra_cull_margin=node.scale.x*.14
	return node

## clip "lie" and "death" put the animal down.
static func pose(animal:Node3D,clip:String,time:float,phase:float)->void:
	var old:=animal.get_node_or_null("Painted") as MeshInstance3D
	if old==null:
		AnimalMotion.pose(animal,clip,time,phase)
		return
	var down:=clip in ["lie","death"]
	old.rotation.x=PI*.46 if down else 0.
	old.position.y=old.get_aabb().size.z*old.scale.z*.46 if down else 0.
	var mat:ShaderMaterial=old.material_override
	mat.set_shader_parameter("clock",time*(10. if clip=="run" else 6. if clip=="walk" else 1.8)+phase)
	mat.set_shader_parameter("effort",1.3 if clip=="run" else .89 if clip=="walk" else .09)
