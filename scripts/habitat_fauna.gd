extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const MOTION=preload("res://scripts/coastal_animal.gdshader")
const SIZE:={"hare":.67,"gull":.79,"partridge":.42,"partridge_rest":.32,"heron":1.4,"heron_bank":.65,"otter":1.1,"seal":2.0,"kelpie":2.21,"mire_turtle":3.2}
const NAMES:={"hare":"Hare","gull":"Common gull","partridge":"Grey partridge","heron":"Grey heron","otter":"Otter","seal":"Grey seal","kelpie":"Water horse","mire_turtle":"Marsh turtle"}
const COATS:=[Vector3(1,1,1),Vector3(.92,.90,.86),Vector3(.97,.90,.80),Vector3(.87,.92,.96),Vector3(1.04,1.01,.97)]
static var scenes:Dictionary={}
const Beasts=preload("res://scripts/beasts.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")

static func is_hare(resource:Dictionary)->bool:
	return resource.get("kind")=="game" and str(resource.get("species","hare" if posmod(int(resource.id),4)==1 else "deer"))=="hare"

static func species(kind:String,mark:=0)->Node3D:
	Aside.breathe()
	var variant:=posmod(mark,5)
	var model:=kind+str(variant) if variant>0 and kind in ["kelpie","mire_turtle"] else kind
	if not scenes.has(model):scenes[model]=load("res://assets/coastal_fauna/%s.glb" % model)
	var root:=Node3D.new()
	var visual:Node3D=scenes[model].instantiate()
	root.add_child(visual)
	root.name=NAMES.get(kind,kind)
	root.set_meta("species",kind)
	var mat:=ShaderMaterial.new()
	mat.shader=MOTION
	var gait:=1 if kind in ["heron","gull","partridge"] else 2 if kind in ["otter","seal"] else 3 if kind=="hare" else 4 if kind in ["kelpie","mire_turtle"] else 0
	mat.set_shader_parameter("gait",gait)
	mat.set_shader_parameter("length_m",float(SIZE[kind]))
	mat.set_shader_parameter("coat",COATS[variant])
	root.scale*=1.0+float([0.0,-.06,.08,.04,-.03][variant])
	for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):mesh.material_override=mat
	root.set_meta("motion",mat)
	return root

static func pose(body:Node3D,time:float,effort:=1.0)->void:
	if body.has_meta("strides"):
		AnimalMotion.pose(body,"run" if effort>.8 else "walk" if effort>.4 else "graze",time,0.0)
		return
	var mat:ShaderMaterial=body.get_meta("motion")
	mat.set_shader_parameter("clock",time)
	mat.set_shader_parameter("effort",effort)

static func hare(mark:=0)->Node3D:return Beasts.make("hare",mark)
static func seal(mark:=0)->Node3D:return species("seal",mark)

static func swim_seal(body:Node3D,at:Vector2,time:float,stock:float)->void:
	body.visible=stock>=48.
	if not body.visible:return
	var angle:=time*.19
	var dive:=smoothstep(.37,.90,sin(time*.50))
	body.position=Vector3(at.x+2.9*cos(angle),.11-.88*dive+.046*cos(angle*3.),at.y+1.7*sin(angle))
	body.rotation=Vector3(0,atan2(-1.7*cos(angle),-2.9*sin(angle)),-.13*cos(time*.5))
	pose(body,time*2.2)

static func bird(sea:bool,mark:=0,kind:="")->Node3D:
	var body:=species(kind if not kind.is_empty() else ("gull" if sea else "partridge"),mark)
	if not sea or kind=="heron":
		var rest:=species("heron_bank" if sea else "partridge_rest",mark)
		body.add_child(rest)
		rest.hide()
		body.set_meta("rest",rest)
	return body

static func bird_rest(body:Node3D,on_ground:bool)->void:
	if not body.has_meta("rest"):return
	var rest:Node3D=body.get_meta("rest")
	for child:Node3D in body.get_children():
		child.visible=on_ground if child==rest else not on_ground

static func fly(body:Node3D,anchor:Vector3,time:float,index:int,sea:bool,stock:float)->void:
	body.visible=stock>0.0
	if not body.visible:return
	bird_rest(body,false)
	var angle:=time*(.32 if sea else .49)+index*2.39
	var radius:float=(2.3+float(index%3)*.9) if sea else 2.1
	body.position=anchor+Vector3(cos(angle)*radius,2.0+sin(angle*2.)*.33+index%2,sin(angle)*radius*.72)
	body.rotation=Vector3(0,atan2(-cos(angle)*.72,-sin(angle)),.09*sin(angle*2.0))
	pose(body,time*(5.1 if sea else 9.6)+index,.34 if sea and sin(angle)>.0 else 1.0)

static func at_bank(body:Node3D,anchor:Vector2,time:float,stock:float)->void:
	var kind:String=body.get_meta("species")
	body.visible=stock>0.0
	if not body.visible:return
	var angle:=time*(.16 if kind=="otter" else .067)
	var depth:=.11 if kind=="otter" else -.56 if kind=="mire_turtle" else -.91
	body.position=Vector3(anchor.x+3.6*cos(angle),depth+.09*cos(angle*3.),anchor.y+2.7*sin(angle))
	body.rotation.y=atan2(-2.7*cos(angle),-3.6*sin(angle))
	pose(body,time*(3.0 if kind=="otter" else 1.3))
