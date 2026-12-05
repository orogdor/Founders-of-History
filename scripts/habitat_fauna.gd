extends RefCounted

static var finishes:Dictionary={}
static var sphere:SphereMesh

static func is_hare(resource:Dictionary)->bool:
	return resource.get("kind")=="game" and str(resource.get("species","hare" if posmod(int(resource.id),4)==1 else "deer"))=="hare"

static func ellipsoid(parent:Node3D,label:String,p:Vector3,size:Vector3,colour:String,angle:=0.0)->MeshInstance3D:
	if sphere==null:
		sphere=SphereMesh.new();sphere.radial_segments=10;sphere.rings=5
		sphere.radius=.5;sphere.height=1.0
	if not finishes.has(colour):
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color(colour);mat.roughness=.91;finishes[colour]=mat
	var node:=MeshInstance3D.new()
	node.name=label;node.mesh=sphere;node.material_override=finishes[colour]
	node.scale=size;node.rotation.z=angle;node.position=p;parent.add_child(node)
	return node

static func hare()->Node3D:
	var model:=Node3D.new();model.name="Lepus"
	ellipsoid(model,"Haunch",Vector3(-.11,.28,0),Vector3(.66,.42,.32),"796046",-.09)
	ellipsoid(model,"Chest",Vector3(.14,.29,0),Vector3(.34,.36,.27),"98764f",-.22)
	ellipsoid(model,"Muzzle",Vector3(.30,.49,0),Vector3(.34,.23,.22),"a48765",-.08)
	ellipsoid(model,"Scut",Vector3(-.42,.30,0),Vector3(.14,.15,.12),"d1c6aa")
	for side:float in [-1.,1.]:
		ellipsoid(model,"RearFoot",Vector3(-.12,.073,side*.14),Vector3(.33,.12,.085),"907456")
		ellipsoid(model,"ForeFoot",Vector3(.23,.083,side*.089),Vector3(.16,.16,.065),"a98a69",.28)
		ellipsoid(model,"Ear",Vector3(.17,.69,side*.078),Vector3(.094,.37,.065),"634e3f",.30)
		ellipsoid(model,"InnerEar",Vector3(.185,.686,side*.105),Vector3(.059,.25,.023),"c09580",.30)
		ellipsoid(model,"Eye",Vector3(.33,.52,side*.102),Vector3(.041,.045,.020),"282522")
	return model

static func seal()->Node3D:
	var body:=Node3D.new();body.name="Hallhüljes"
	ellipsoid(body,"Back",Vector3(-.06,.03,0),Vector3(1.58,.50,.57),"716f67",.025)
	ellipsoid(body,"Neck",Vector3(.56,.12,0),Vector3(.69,.43,.43),"8a8980",.19)
	ellipsoid(body,"Head",Vector3(.83,.21,0),Vector3(.42,.36,.36),"929187",-.10)
	ellipsoid(body,"Muzzle",Vector3(1.03,.16,0),Vector3(.28,.19,.25),"aba89b")
	for side:float in [-1.,1.]:
		var fore:=ellipsoid(body,"Flipper",Vector3(.14,-.11,side*.30),Vector3(.46,.075,.16),"565850")
		fore.rotation.y=side*.50
		var rear:=ellipsoid(body,"HindFlipper",Vector3(-.86,-.06,side*.11),Vector3(.43,.072,.19),"56574f")
		rear.rotation.y=side*.22
		ellipsoid(body,"Eye",Vector3(.93,.27,side*.161),Vector3(.042,.047,.022),"262921")
		ellipsoid(body,"Nostril",Vector3(1.145,.19,side*.047),Vector3(.04,.022,.027),"42423b")
		for i in 6:
			var x:float=(i-2.5)*.18
			var z:=.283*sqrt(maxf(0.,1.-pow((x+.06)/.79,2)))
			ellipsoid(body,"Spot",Vector3(x,.048+.064*sin(i*2.4),side*z*.96),Vector3(.11,.074,.033),"565951")
	return body

static func swim_seal(body:Node3D,at:Vector2,time:float,stock:float)->void:
	body.visible=stock>=48.
	if not body.visible:return
	var angle:=time*.19
	var dive:=smoothstep(.37,.90,sin(time*.50))
	body.position=Vector3(at.x+2.9*cos(angle),.07-.88*dive+.046*cos(angle*3.),at.y+1.7*sin(angle))
	body.rotation=Vector3(0,atan2(-1.7*cos(angle),-2.9*sin(angle)),-.13*cos(time*.5))

static var wing_shapes:Dictionary={}
static func wing(side:float,sea:bool)->Mesh:
	var key:=Vector2i(int(side),int(sea))
	if wing_shapes.has(key):return wing_shapes[key]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=.9
	st.set_material(mat)
	var root:=Vector3(0,.015,side*.03)
	var wrist:=Vector3(.07,.06,side*.42)
	var tip:=Vector3(-.23,-.045,side*(.78 if sea else .54))
	var back:=Vector3(-.21,-.007,side*.35)
	for tri:Array in [[root,wrist,back],[wrist,tip,back],[root,back,Vector3(-.20,0,side*.04)]]:
		for p:Vector3 in tri:
			st.set_normal(Vector3.UP);st.set_color(Color("464942") if p==tip else Color("c1c3b8" if sea else "967a50"));st.add_vertex(p)
	wing_shapes[key]=st.commit();return wing_shapes[key]

static func bird(sea:bool)->Node3D:
	var body:=Node3D.new()
	ellipsoid(body,"Back",Vector3.ZERO,Vector3(.55,.18,.17),"e1dfcc" if sea else "aa8960")
	ellipsoid(body,"Head",Vector3(.20,.075,0),Vector3(.17,.16,.15),"efecd7" if sea else "816649")
	ellipsoid(body,"Bill",Vector3(.315,.061,0),Vector3(.15,.043,.058),"bc9047")
	ellipsoid(body,"Tail",Vector3(-.26,.002,0),Vector3(.29,.048,.16),"8d9087" if sea else "69583e")
	for sign_:float in [-1.,1.]:
		var part:=MeshInstance3D.new();part.name="Left" if sign_<0 else "Right";part.mesh=wing(sign_,sea);body.add_child(part)
	return body

static func fly(body:Node3D,anchor:Vector3,time:float,index:int,sea:bool,stock:float)->void:
	var occupied:=stock>0.0
	body.visible=occupied
	if not occupied:return
	var angle:=time*(.32 if sea else .49)+index*2.39
	var radius:float=(2.3+float(index%3)*.9) if sea else 2.1
	body.position=anchor+Vector3(cos(angle)*radius,2.0+sin(angle*2.)*.33+index%2,sin(angle)*radius*.72)
	body.rotation.y=atan2(-cos(angle)*.72,-sin(angle))
	body.rotation.z=.09*sin(angle*2.0)
	var flap:=sin(time*(6.1 if sea else 9.6)+index)*(.16 if sea and sin(angle)>.0 else .54)
	body.get_node("Left").rotation.x=flap;body.get_node("Right").rotation.x=-flap
