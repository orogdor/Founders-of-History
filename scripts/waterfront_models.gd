extends RefCounted
## Scene nodes for the buildings of waterfront.gd and for the landing stage itself.
const Rules=preload("res://scripts/waterfront.gd")
const Kit=preload("res://scripts/harbor_kit.gd")
const TOP:=.48

## `staged` keeps the parts apart so that builders can add them one after another.
static func create(b:Dictionary,age:int,seed_:int,buildings:Array=[])->Node3D:
	var root:=Node3D.new()
	var staged:bool=not b.get("ready",true)
	if staged:root.set_meta("early_court",true)
	root.set_meta("waterfront",b.type)
	var kit:=Kit.new(age,seed_)
	if staged:kit.stage=0
	match b.type:
		"quay":quay(kit,root,b,buildings)
		"breakwater":breakwater(kit,root,b,buildings)
		"harborcrane":crane(kit,root)
		"lighthouse":light(kit,root,age)
	return root

static func neighbour(b:Dictionary,t:float,buildings:Array)->Dictionary:
	if not b.has("x"):return {}
	var p:=Rules.at(b,t,0.)
	for other:Dictionary in buildings:
		if is_same(other,b) or other.get("type","")!=b.type or not Rules.alive(other) or not other.has("edge"):continue
		if minf(Rules.at(other,0.,0.).distance_to(p),Rules.at(other,1.,0.).distance_to(p))<.6:return other
	return {}

static func quay(kit:Kit,root:Node3D,b:Dictionary,buildings:Array)->void:
	var e:Dictionary=b.get("edge",{"l":Rules.SECTION,"a":0.,"b":0.})
	var half:=float(e.l)*.5
	var open:=[true,true]
	for k in 2:
		var other:=neighbour(b,float(k),buildings)
		open[k]=other.is_empty() or (b.get("ready",true) and not other.get("ready",false))
	kit.quay(Vector2(-half,0),Vector2(half,0),Vector2(e.a,1.),Vector2(e.b,1.),open[0],open[1],b.get("berth",false))
	kit.install(root,"Quay")

static func breakwater(kit:Kit,root:Node3D,b:Dictionary,buildings:Array)->void:
	var e:Dictionary=b.get("edge",{"l":Rules.SECTION,"a":0.,"b":0.,"r":0})
	var half:=float(e.l)*.5
	var turned:=int(e.get("r",0))==1
	var from:=1. if turned else 0.
	var foot:=neighbour(b,from,buildings).is_empty()
	var head:=neighbour(b,1.-from,buildings).is_empty()
	kit.mole(Vector2(-half,0),Vector2(half,0),Vector2(e.b if turned else e.a,1.),Vector2(e.a if turned else e.b,1.),foot,head)
	if not turned:
		kit.install(root,"Breakwater")
		return
	# Only the reversed section needs a temporary parent for its parts.
	var arm:=Node3D.new()
	kit.install(arm,"Breakwater")
	for part:Node in arm.get_children():
		arm.remove_child(part)
		part.transform=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*part.transform
		root.add_child(part)
	arm.free()

static func crane(kit:Kit,root:Node3D)->void:
	var staged:=kit.stage>=0
	if staged:
		kit.stack(Vector3(.2,0,1.4),Vector3.RIGHT,2.4)
		kit.cut(1)
	var hoist:=kit.crane(root)
	hoist.rotation.y=PI*.5
	if staged:hoist.set_meta("early_stage",2)
	kit.tackle(hoist)

static func light(kit:Kit,root:Node3D,age:int)->void:
	if kit.stage>=0:kit.bands=PackedFloat32Array([.8,4.6,8.4])
	var high:=kit.lighthouse()
	kit.install(root,"Light")
	if kit.stage>=0:
		scaffold(root,age,3.1,8.)
		return
	root.add_child(flame(high,age))

## Poles and stagings round a tower while its walls rise.
static func scaffold(root:Node3D,age:int,wide:float,high:float)->void:
	var kit:=Kit.new(age,77)
	for i in 8:
		var u:=TAU*(i+.5)/8.;var v:=TAU*(i+1.5)/8.
		var a:=Vector3(cos(u)*wide,0,sin(u)*wide);var c:=Vector3(cos(v)*wide,0,sin(v)*wide)
		kit.m.pole(a-Vector3.UP*.4,a+Vector3.UP*high,.065,.05,"timber",kit.tint(kit.wood),7)
		for k in 3:
			var y:=2.1+k*2.4
			kit.m.pole(a+Vector3.UP*y,c+Vector3.UP*y,.05,.05,"timber",kit.tint(kit.wood),6)
			if (i+k)%3:kit.boards(a*.93+Vector3.UP*(y+.08),c*.93+Vector3.UP*(y+.08),a.normalized(),.55,.4)
	var node:=Node3D.new();node.name="Scaffold"
	kit.install(node,"Scaffold")
	root.add_child(node)

## The fire of an open beacon, or the lamp behind glass.
static func flame(high:float,age:int)->Node3D:
	var node:=Node3D.new();node.name="Fire"
	node.position.y=high
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("ffb849");paint.emission_enabled=true
	paint.emission=Color("ff7a22") if age<4 else Color("ffdc8a")
	paint.emission_energy_multiplier=2.6
	if age<4:
		for i in 5:
			var cone:=CylinderMesh.new()
			cone.radial_segments=6;cone.rings=0
			cone.top_radius=.015;cone.bottom_radius=.20-.02*i;cone.height=.95-.11*i
			cone.material=paint
			var tongue:=MeshInstance3D.new();tongue.mesh=cone
			tongue.position=Vector3(cos(i*2.4)*.05*i,cone.height*.45,sin(i*2.4)*.05*i)
			tongue.rotation=Vector3(sin(i*1.7)*.12*i,0,cos(i*2.1)*.12*i)
			tongue.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(tongue)
	else:
		var lamp:=SphereMesh.new();lamp.radius=.24;lamp.height=.6;lamp.radial_segments=10;lamp.rings=5;lamp.material=paint
		var bulb:=MeshInstance3D.new();bulb.mesh=lamp
		bulb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(bulb)
	return node

# ------------------------------------------------------------------ landing stage
## `reach`: a jetty that runs out from a quay only needs its outer part.
static func dock(age:int,seed_:int,ready:bool,reach:=12.)->Node3D:
	var root:=Node3D.new()
	root.set_meta("waterfront","dock")
	var kit:=Kit.new(age,seed_)
	if not ready:
		root.set_meta("early_court",true)
		kit.stage=0
	kit.landing(reach)
	kit.install(root,"Landing")
	return root

## Metres of a jetty in front of the quay which it leaves, 12 on an open shore.
static func jetty_reach(b:Dictionary,buildings:Array)->float:
	for q:Dictionary in buildings:
		if q.get("type","")!="quay" or not q.has("edge") or not q.get("ready",false) or not Rules.alive(q):continue
		var p:=Rules.to_local(q,Rules.centre(b))
		if absf(p.x)>float(q.edge.l)*.5+.5 or absf(p.y)>5.:continue
		# Distance from the seaward head to the front of the quay.
		return clampf(6.-Rules.FRONT-p.y+.25,2.2,12.)
	return 12.

## Height of the plankway `t` (0…1) of its way inland over ground of height `floor_`,
## both measured from the base of the stage.
static func way_level(t:float,floor_:float)->float:
	return maxf(floor_+.07,lerpf(TOP,floor_+.05,smoothstep(0.,1.,t)))

## Boards over the wet sand between the stage and the first dry ground.
static func add_approach(model:Node3D,b:Dictionary,age:int,ground:Callable)->void:
	if not b.has("landEntry") or not b.has("shoreAngle") or b.get("onQuay",false):return
	var yaw:=float(b.shoreAngle)
	var from:=Vector2(b.x,b.z)
	var to:=(Vector2(b.landEntry.x,b.landEntry.z)-from).rotated(yaw)
	if to.y<7. or to.length()>70.:return
	var kit:=Kit.new(age,int(absf(from.x*31.+from.y*17.)))
	var base:=model.position.y
	kit.approach(PackedVector2Array([Vector2(0,5.95),Vector2(to.x*.25,lerpf(5.95,to.y,.4)),to]),func(p:Vector2)->float:
		var world:=from+p.rotated(-yaw)
		return float(ground.call(world.x,world.y))-base)
	kit.install(model,"Approach")
	for node:Node in model.get_children():
		if str(node.name).begins_with("Approach"):node.set_meta("early_stage",3)

# ------------------------------------------------------------------ campaign map
static var map_meshes:Dictionary={}

## A few coloured faces for the town on the campaign map. Quays and breakwaters are one
## metre long and stretched to the length of their section.
static func map_mesh(kind:String,age:int)->ArrayMesh:
	var key:="%s/%d"%[kind,age]
	if map_meshes.has(key):return map_meshes[key]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone:=Color("cfc6b2");var wood:=Color("8f6d46")
	var deck:Color=[wood,Color("b7955f"),stone,Color("a59d90"),Color("a09484"),Color("c9c0ab"),Color("b8b5ac")][clampi(age,0,6)]
	match kind:
		"quay":
			slab(st,Vector3(0,-.5,-.1),Vector3(1.,1.96,6.7),deck)
			wedge(st,3.25,7.8,.48,-.3,deck.darkened(.16))
			slab(st,Vector3(0,.44,-3.2),Vector3(1.,.12,.5),stone if age>=2 else wood)
		"breakwater":
			for s:float in [-1.,1.]:side_face(st,s,1.1,3.2,.8,-1.2,Color("a49b87") if s>0. else Color("8d8573"))
			slab(st,Vector3(0,.72,0),Vector3(1.,.16,2.1),stone if age>=2 else wood)
		"harborcrane":
			slab(st,Vector3(-.2,1.6,0),Vector3(1.9,3.1,1.7),wood)
			slab(st,Vector3(-.2,3.4,0),Vector3(2.4,.7,2.2),Color("a8553a") if age in [2,4] else Color("6f5a3e"))
			slab(st,Vector3(0,3.5,-1.8),Vector3(.3,.3,2.8),wood)
		"lighthouse":
			drum(st,2.6,2.3,-.6,4.6,stone);drum(st,1.8,1.6,4.6,8.6,stone.lightened(.05))
			drum(st,1.5,1.5,8.6,9.2,Color("8f8674"));drum(st,.9,.9,9.2,10.8,Color("ffd987"));drum(st,1.5,.05,10.8,12.2,Color("8c4a33"))
	st.generate_normals()
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true;paint.vertex_color_is_srgb=true
	paint.roughness=.95
	st.set_material(paint)
	map_meshes[key]=st.commit()
	return map_meshes[key]

static func plane(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color)->void:
	# Godot shows the side from which the corners run clockwise.
	st.set_smooth_group(-1)
	for p:Vector3 in [a,c,b,a,d,c]:
		st.set_color(tone);st.add_vertex(p)

static func slab(st:SurfaceTool,middle:Vector3,size:Vector3,tone:Color)->void:
	var h:=size*.5
	var p:=func(x:float,y:float,z:float)->Vector3:return middle+Vector3(x*h.x,y*h.y,z*h.z)
	plane(st,p.call(-1,1,1),p.call(1,1,1),p.call(1,1,-1),p.call(-1,1,-1),tone.lightened(.06))
	plane(st,p.call(-1,-1,1),p.call(1,-1,1),p.call(1,1,1),p.call(-1,1,1),tone.darkened(.08))
	plane(st,p.call(1,-1,-1),p.call(-1,-1,-1),p.call(-1,1,-1),p.call(1,1,-1),tone.darkened(.12))
	plane(st,p.call(1,-1,1),p.call(1,-1,-1),p.call(1,1,-1),p.call(1,1,1),tone.darkened(.10))
	plane(st,p.call(-1,-1,-1),p.call(-1,-1,1),p.call(-1,1,1),p.call(-1,1,-1),tone.darkened(.10))

static func wedge(st:SurfaceTool,z0:float,z1:float,y0:float,y1:float,tone:Color)->void:
	plane(st,Vector3(-.5,y1,z1),Vector3(.5,y1,z1),Vector3(.5,y0,z0),Vector3(-.5,y0,z0),tone)

static func side_face(st:SurfaceTool,s:float,top:float,foot:float,y0:float,y1:float,tone:Color)->void:
	if s>0.:plane(st,Vector3(-.5,y1,foot),Vector3(.5,y1,foot),Vector3(.5,y0,top),Vector3(-.5,y0,top),tone)
	else:plane(st,Vector3(.5,y1,-foot),Vector3(-.5,y1,-foot),Vector3(-.5,y0,-top),Vector3(.5,y0,-top),tone)

static func drum(st:SurfaceTool,r0:float,r1:float,y0:float,y1:float,tone:Color)->void:
	for i in 10:
		var u:=TAU*i/10.;var v:=TAU*(i+1)/10.
		plane(st,Vector3(cos(v)*r0,y0,sin(v)*r0),Vector3(cos(u)*r0,y0,sin(u)*r0),Vector3(cos(u)*r1,y1,sin(u)*r1),Vector3(cos(v)*r1,y1,sin(v)*r1),tone.darkened(.05+.08*sin(u)))
		st.set_smooth_group(-1)
		for p:Vector3 in [Vector3(0,y1,0),Vector3(cos(u)*r1,y1,sin(u)*r1),Vector3(cos(v)*r1,y1,sin(v)*r1)]:
			st.set_color(tone);st.add_vertex(p)
