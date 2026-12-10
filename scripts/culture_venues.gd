extends RefCounted
const Painted=preload("res://scripts/painted_building_materials.gd")

static func material(color:Color,family:String)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color;m.albedo_texture=Painted.texture(family,0)
	m.uv1_triplanar=true;m.uv1_scale=Vector3.ONE*.32;m.roughness=.92
	return m

static func block(root:Node3D,at:Vector3,size:Vector3,mat:Material,yaw:=0.)->void:
	var part:=MeshInstance3D.new()
	var box:=BoxMesh.new();box.size=size;part.mesh=box;part.material_override=mat
	part.position=at;part.rotation.y=yaw;root.add_child(part)

static func create(kind:String,age:int)->Node3D:
	var root:=Node3D.new()
	var timber:=material(Color("986447"),"wood")
	var dressed:=material(Color("a89578"),"stone")
	var banner:=material(Color("8e4538"),"reed")
	if kind=="story_circle":
		for i in 7:
			var a:=.43+float(i)*.78
			var pos:=Vector3(cos(a)*3.2,.26,sin(a)*3.2)
			block(root,pos,Vector3(1.38,.49,.43),timber,-a+PI*.5)
		for i in 9:
			var a:=float(i)*TAU/9.
			block(root,Vector3(sin(a)*.69,.13,cos(a)*.69),Vector3(.32,.26,.38),dressed,-a)
		block(root,Vector3(0,.047,0),Vector3(1.31,.09,1.31),timber,.2)
		for x:float in [-2.7,2.7]:
			block(root,Vector3(x,.9,-2.8),Vector3(.19,1.8,.19),timber)
		return root
	block(root,Vector3(0,.2,-4.2),Vector3(10.,.4,4.0),dressed)
	block(root,Vector3(0,.47,-4.2),Vector3(9.8,.14,3.8),timber)
	# Two seating wings with a central aisle facing the stage.
	for tier in 3:
		for i in 8:
			var a:float=(float(i)-3.5)*.37
			if i in [3,4]:continue
			var radius:=4.+float(tier)*1.25
			var z:=sin(absf(a)+.21)*radius*.55+1.6+float(tier)*1.35
			var y:=.26+float(tier)*.27
			block(root,Vector3(sin(a)*radius*.91,y*.5,z),Vector3(1.46,y,.79),dressed,-a*.52)
			block(root,Vector3(sin(a)*radius*.91,y+.07,z),Vector3(1.46,.14,.67),timber,-a*.52)
	for x:float in [-4.6,-2.35,2.35,4.6]:
		block(root,Vector3(x,1.87,-5.75),Vector3(.28,2.8,.28),timber)
	block(root,Vector3(0,3.18,-5.75),Vector3(9.7,.28,.35),timber)
	for x:float in [-3.6,3.6]:
		block(root,Vector3(x,2.23,-5.79),Vector3(1.05,1.64,.055),banner)
	if age>=4:
		block(root,Vector3(0,3.43,-4.83),Vector3(10.,.25,2.54),timber)
	return root
