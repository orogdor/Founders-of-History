extends RefCounted
## Quest giant crayfish, facing +Z. One unit = one metre. The pose methods
## modify visual child nodes only, leaving the actor's world transform alone.

const PALETTES := [
	[Color("#773e29"), Color("#a35734"), Color("#d28a55"), Color("#643831")],
	[Color("#573b36"), Color("#835448"), Color("#bc8463"), Color("#443035")],
	[Color("#534637"), Color("#77604a"), Color("#a78959"), Color("#58443b")],
	[Color("#654039"), Color("#965638"), Color("#c59b67"), Color("#51352d")],
]
const PHASE_RATE := TAU

static func _metal(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=roughness
	return material

static func _palette(seed: int) -> Dictionary:
	var p: Array = PALETTES[posmod(seed,PALETTES.size())]
	var wet := .42 if posmod(seed,3)!=2 else .66
	return {
		"base":_metal(p[0],wet),
		"armor":_metal(p[1],wet),
		"edge":_metal(p[2],.54),
		"joint":_metal(p[3],.72),
		"eye":_metal(Color("#161716"),.24),
		"iris":_metal(Color("#dca66a"),.43),
		"inner":_metal(p[2].lerp(Color("#b18a72"),.44),.76),
	}

static func _pivot(parent: Node3D, at: Vector3, label: String) -> Node3D:
	var node:=Node3D.new()
	node.name=label
	parent.add_child(node)
	node.position=at
	return node

static func _shape(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, label: String) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=mesh
	node.material_override=m
	parent.add_child(node)
	node.position=at
	return node

static func _sphere(parent: Node3D, at: Vector3, size: Vector3, m: Material, label: String, detail:=12) -> MeshInstance3D:
	var body:=SphereMesh.new()
	body.radius=.5
	body.height=1.
	body.radial_segments=detail
	body.rings=5 if detail>10 else 3
	var item:=_shape(parent,body,m,at,label)
	item.scale=size
	return item

static func _tube(parent: Node3D, start: Vector3, end: Vector3, radius_from: float, radius_to: float, m: Material, label: String, sides:=7) -> MeshInstance3D:
	var direction:=end-start
	var body:=CylinderMesh.new()
	body.height=direction.length()
	body.bottom_radius=radius_from
	body.top_radius=radius_to
	body.radial_segments=sides
	body.rings=0
	var item:=_shape(parent,body,m,(start+end)*.5,label)
	item.quaternion=Quaternion(Vector3.UP,direction.normalized())
	return item

static func _batch(group: Node3D) -> void:
	# Batching rigid child meshes per pivot and material keeps moving parts
	# independently articulated without dozens of individual body draw calls.
	var pools: Dictionary={}
	for child in group.get_children():
		if not child is MeshInstance3D:
			if child is Node3D:_batch(child)
			continue
		var m:=child as MeshInstance3D
		if m.mesh==null:continue
		var material: Material=m.material_override
		var bucket: Dictionary=pools.get(material,{"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"indices":PackedInt32Array()})
		var vertices: PackedVector3Array=bucket.vertices
		var normals: PackedVector3Array=bucket.normals
		var indices: PackedInt32Array=bucket.indices
		var normal_xform:=m.transform.basis.inverse().transposed()
		for surface in m.mesh.get_surface_count():
			var source:=m.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array=source[Mesh.ARRAY_VERTEX]
			var directions: PackedVector3Array=source[Mesh.ARRAY_NORMAL]
			var offset:=vertices.size()
			for i in points.size():
				vertices.append(m.transform*points[i])
				normals.append((normal_xform*directions[i]).normalized())
			var order: Variant=source[Mesh.ARRAY_INDEX]
			if order is PackedInt32Array and not order.is_empty():
				for index in order:indices.append(offset+index)
			else:
				for index in points.size():indices.append(offset+index)
		pools[material]={"vertices":vertices,"normals":normals,"indices":indices}
		m.free()
	if pools.is_empty():return
	var display:=ArrayMesh.new()
	for material in pools:
		var positions: Dictionary=pools[material]
		var arrays:Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=positions.vertices
		arrays[Mesh.ARRAY_NORMAL]=positions.normals
		arrays[Mesh.ARRAY_INDEX]=positions.indices
		display.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		display.surface_set_material(display.get_surface_count()-1,material)
	var instance:=MeshInstance3D.new()
	instance.name="BatchedSurface"
	instance.mesh=display
	group.add_child(instance)

static func _cap(parent: Node3D, at: Vector3, size: Vector3, color: Material, label: String) -> MeshInstance3D:
	# Oval shield curved down to its raised rim, open at the back. A real
	# double-sided shell rather than an opaque sphere for the loot prop.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS:=6
	const SIDES:=24
	var vertices:=PackedVector3Array()
	for ring in range(RINGS+1):
		var radius:=float(ring+1)/float(RINGS+1)
		for i in SIDES:
			var angle:=TAU*float(i)/float(SIDES)
			var wide: float=1.-.15*sin(angle)
			var height_curve:=pow(1.-radius*radius,.65)
			var y:=height_curve*size.y+.035*radius
			vertices.append(Vector3(cos(angle)*size.x*radius*wide,y,sin(angle)*size.z*radius))
	for i in SIDES:
		for pt in [Vector3(0,size.y,0),vertices[(i+1)%SIDES],vertices[i]]:
			st.add_vertex(pt)
	for ring in RINGS:
		for i in SIDES:
			var a:=ring*SIDES+i;var b:=ring*SIDES+(i+1)%SIDES
			var c:=a+SIDES;var d:=b+SIDES
			for index in [a,b,c,b,d,c]:
				st.add_vertex(vertices[index])
	st.generate_normals()
	var double_side := color.duplicate() as StandardMaterial3D
	double_side.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _shape(parent,st.commit(),double_side,at,label)

static func _rim_spines(parent: Node3D, at: Vector3, width: float, length: float, m: Dictionary, count:=11) -> void:
	for i in count:
		var angle := TAU*float(i)/count
		var point:=at+Vector3(cos(angle)*width*(1.-.15*sin(angle)),0,sin(angle)*length)
		var spike_dir:=Vector3(cos(angle),.19,sin(angle))
		_tube(parent,point,point+spike_dir*.13,.045,.009,m.edge,"RimTooth",6)

static func _fan(parent: Node3D,m: Dictionary) -> void:
	for k in range(-2,3):
		var vane:=_sphere(parent,Vector3(k*.14,0,-.17),Vector3(.32,.08,.56 if k==0 else .48),m.armor,"Fin",11)
		vane.rotation.y=-k*.21
		var rib:=_sphere(parent,Vector3(k*.15,.041,-.18),Vector3(.055,.014,.39),m.edge,"FinRib",8)
		rib.rotation.y=-k*.21

static func make(seed: int=0)->Node3D:
	var actor:=Node3D.new()
	actor.name="GiantRiverCrayfish"
	var visual:=_pivot(actor,Vector3.ZERO,"BodyRig")
	var m:=_palette(seed)
	# Body silhouette and hard carapace with an overhanging segmented rim.
	_sphere(visual,Vector3(0,.39,.09),Vector3(1.05,.47,1.34),m.joint,"Undercarriage",14)
	_cap(visual,Vector3(0,.49,.11),Vector3(.58,.42,.80),m.armor,"Carapace")
	_rim_spines(visual,Vector3(0,.52,.11),.535,.74,m)
	_sphere(visual,Vector3(0,.54,.73),Vector3(.78,.34,.49),m.base,"HeadArmor",14)
	_tube(visual,Vector3(0,.73,.77),Vector3(0,.66,1.13),.125,.015,m.edge,"Rostrum")
	for sign_value in [-1,1]:
		var sign_f:=float(sign_value)
		for i in range(6):
			var z:=.54-float(i)*.146
			var x:=sign_f*(.41+.037*sin(i*.82))
			var y:=.71+.055*sin(i*.53)
			_sphere(visual,Vector3(x,y,z),Vector3(.115,.047,.155),m.base,"GillRidge",8)
		var eye_base:=Vector3(sign_f*.30,.65,.79)
		var eye_end:=Vector3(sign_f*.48,.78,.95)
		_tube(visual,eye_base,eye_end,.05,.035,m.base,"EyeStalk")
		_sphere(visual,eye_end,Vector3(.16,.15,.15),m.iris,"EyeRim",10)
		_sphere(visual,eye_end+Vector3(sign_f*.025,.005,.046),Vector3(.124,.115,.116),m.eye,"Eye",11)
	var tail:=_pivot(visual,Vector3(0,.48,-.48),"Abdomen")
	for i in range(5):
		var factor:=1.-float(i)*.115
		var z:=-(float(i)*.203)
		_sphere(tail,Vector3(0,-.032,z),Vector3(.98*factor,.41*factor,.35),m.base,"AbdominalJoint",11)
		_cap(tail,Vector3(0,.024,z),Vector3(.49*factor,.21*factor,.25),m.armor,"TailPlate")
		_sphere(tail,Vector3(0,.147*factor,z-.11),Vector3(.80*factor,.105*factor,.065),m.edge,"AbdominalRib",9)
	var tail_fan:=_pivot(tail,Vector3(0,-.057,-1.03),"TailFan")
	_fan(tail_fan,m)
	var legs:Array=[]
	var claws:Array=[]
	var fingers:Array=[]
	var feelers:Array=[]
	for sign_value in [-1,1]:
		var side:=float(sign_value)
		for i in range(4):
			var leg:=_pivot(visual,Vector3(side*.39,.43,.45-float(i)*.255),"Leg")
			var elbow:=Vector3(side*(.33+.045*sin(float(i))),.015,.164-float(i)*.11)
			var knee:=_pivot(leg,elbow,"LegKnee")
			var toe:=Vector3(side*(.36-.018*float(i)),-.404,-.09-float(i)*.028)
			var ankle:=toe*.77+Vector3(0,.03,.025)
			_tube(leg,Vector3.ZERO,elbow,.089,.059,m.base,"LegUpper")
			_sphere(leg,elbow,Vector3(.143,.122,.151),m.joint,"KneeJoint",9)
			_tube(knee,Vector3.ZERO,ankle,.062,.032,m.armor,"LegShin")
			_tube(knee,ankle,toe,.034,.02,m.joint,"LegTip",6)
			legs.append([leg,knee,side,i])
		var claw:=_pivot(visual,Vector3(side*.44,.44,.49),"Claw")
		var elbow:=Vector3(side*.42,.10,.41)
		var palm:=Vector3(side*.57,.12,.82)
		_tube(claw,Vector3.ZERO,elbow,.128,.097,m.base,"ClawUpper")
		_sphere(claw,elbow,Vector3(.245,.224,.252),m.joint,"ClawElbow",11)
		_tube(claw,elbow,palm,.114,.18,m.armor,"ClawForearm")
		var palm_scale:=1.00 if side>0. else .87
		_sphere(claw,palm,Vector3(.45,.32,.56)*palm_scale,m.armor,"ClawPalm",15)
		_sphere(claw,palm+Vector3(0,.142,-.014)*palm_scale,Vector3(.36,.055,.38)*palm_scale,m.edge,"ClawCrown",12)
		var jaw:=_pivot(claw,palm+Vector3(-side*.107,.015,.142)*palm_scale,"MobileClaw")
		for pair in [[claw,palm+Vector3(side*.11,.013,.105)*palm_scale,side],[jaw,Vector3.ZERO,-side]]:
			var host: Node3D=pair[0]
			var from: Vector3=pair[1]
			var direction: float=pair[2]
			var mid:=from+Vector3(direction*.16,0,.235)*palm_scale
			var end:=from+Vector3(direction*.032,-.025,.445)*palm_scale
			_tube(host,from,mid,.137*palm_scale,.086*palm_scale,m.armor,"ClawFinger")
			_tube(host,mid,end,.092*palm_scale,.010,m.edge,"ClawHook")
			for i in range(3):
				var root:=from.lerp(mid,.53+.14*i)
				_tube(host,root,root+Vector3(-direction*.082,-.011,.036),.034,.009,m.inner,"ClawSerration",6)
		claws.append([claw,side])
		fingers.append([jaw,side])
		var feeler:=_pivot(visual,Vector3(side*.21,.59,.9),"Antenna")
		var bend:=Vector3(side*.29,.14,.42)
		var tip:=Vector3(side*.53,.012,.91)
		_tube(feeler,Vector3.ZERO,bend,.042,.022,m.edge,"AntennaMain",6)
		_tube(feeler,bend,tip,.023,.006,m.base,"AntennaTip",6)
		_tube(feeler,Vector3.ZERO,Vector3(side*.13,-.04,.26),.023,.008,m.edge,"Antennule",6)
		feelers.append([feeler,side])
	actor.set_meta("crayfish_rig",{"visual":visual,"tail":tail,"fan":tail_fan,"legs":legs,"claws":claws,"fingers":fingers,"feelers":feelers,"start":float(posmod(seed,17))/17.})
	_batch(visual)
	pose(actor,"idle",0.)
	return actor

static func pose(actor: Node3D, action: String, phase: float)->void:
	var rig: Dictionary=actor.get_meta("crayfish_rig",{})
	if rig.is_empty():return
	var t:=clampf(phase,0.,1.)
	var breathing:=sin((t+float(rig.start))*PHASE_RATE)
	var gait:=action=="walk" or action=="retreat"
	var dead:=smoothstep(0.,1.,t) if action=="fallen" else 0.
	var wind:=sin(smoothstep(0.,.42,t)*PI*.5)*(1.-smoothstep(.42,.52,t)) if action=="attack" else 0.
	var snap:=smoothstep(.42,.55,t)*(1.-smoothstep(.62,1.,t)) if action=="attack" else 0.
	var visual: Node3D=rig.visual
	visual.position=Vector3(sin(t*TAU)*.08 if gait else 0,.013*breathing+.025*absf(sin(t*TAU)) if gait else .013*breathing, .17*snap-.085*wind if action=="attack" else -.1*absf(sin(t*TAU)) if action=="retreat" else 0.)
	visual.rotation=Vector3(.03*breathing-.17*wind+.095*snap+.32*dead,0,.045*sin(t*TAU) if gait else -.62*dead)
	visual.position.y+=.10*dead
	rig.tail.rotation.x=.07*breathing-.21*wind+.14*snap+.47*dead+(.22*absf(sin(t*TAU)) if action=="retreat" else 0.)
	rig.fan.rotation.x=.12*breathing+.22*dead
	for limb: Array in rig.legs:
		var side:=float(limb[2])
		var offset:=float(limb[3])*.20+(0.5 if side>0. else 0.)
		var step_angle: float=(t+offset)*PHASE_RATE
		(limb[0] as Node3D).rotation.y=(.29*sin(step_angle)*side if gait else .028*breathing*side)+.25*wind*side-.25*dead*side
		(limb[0] as Node3D).rotation.z=(-.16*maxf(0.,sin(step_angle))*side if gait else 0.)+.19*dead*side
		(limb[1] as Node3D).rotation.z=.22*maxf(0.,sin(step_angle))*(-side) if gait else -.65*dead*side
	for node: Array in rig.claws:
		var side:=float(node[1])
		(node[0] as Node3D).rotation=Vector3(-.14-.65*wind+.27*snap+.035*breathing+.35*dead,.09*side+.51*side*wind-.25*side*snap-.54*dead*side,.028*breathing*side)
	for node: Array in rig.fingers:
		var side:=float(node[1])
		(node[0] as Node3D).rotation.y=-side*(.21+.53*wind-.17*snap+.06*breathing+.54*dead)
	for node: Array in rig.feelers:
		var side:=float(node[1])
		(node[0] as Node3D).rotation=Vector3(.1*breathing+.4*dead,side*(.15*breathing+.24*wind-.55*dead),0)

static func shell(seed: int=0)->Node3D:
	var loot:=Node3D.new()
	loot.name="CrayfishCarapace"
	var m:=_palette(seed)
	var display:=_pivot(loot,Vector3(0,.065,0),"CarapaceProp")
	display.rotation.z=-.12
	_cap(display,Vector3.ZERO,Vector3(.39,.19,.54),m.armor,"SeparateCarapace")
	_cap(display,Vector3(0,-.018,0),Vector3(.347,.174,.50),m.inner,"InnerCarapace")
	_rim_spines(display,Vector3(0,.03,0),.37,.48,m,8)
	for i in range(4):
		var item:=_sphere(display,Vector3(0,.075+i*.033,-.31+i*.112),Vector3(.53+i*.025,.07,.07),m.edge,"CarapaceRib",10)
		item.rotation.y=.07 if i%2==0 else -.07
	_batch(display)
	return loot
