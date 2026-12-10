extends RefCounted
## Engine-native descendants of the approved sod and footprint-scale stilt
## prototypes. Static primitive geometry is baked per model, not instantiated
## as hundreds of per-plank render nodes every time the detail map streams.
const Paint=preload("res://scripts/painted_building_materials.gd")
const Orc=preload("res://scripts/orc_architecture.gd")
const Plan=preload("res://scripts/mythic_village_plan.gd")
static var templates: Dictionary={}
var mats: Dictionary={}
var rng:=RandomNumberGenerator.new()

func mat(family: String, tint: String) -> Material:
	var key := family+tint
	if not mats.has(key):
		var m:=StandardMaterial3D.new();m.albedo_color=Color(tint);m.roughness=.92
		m.albedo_texture=Paint.texture(family,0)
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		mats[key]=m
	return mats[key]

func solid(tint: String) -> StandardMaterial3D:
	if not mats.has(tint):
		var m:=StandardMaterial3D.new();m.albedo_color=Color(tint);m.roughness=.9;m.cull_mode=BaseMaterial3D.CULL_DISABLED
		mats[tint]=m
	return mats[tint]

func mesh(parent: Node3D, shape: Mesh, p: Vector3, material: Material) -> MeshInstance3D:
	var i:=MeshInstance3D.new();i.mesh=shape;i.position=p;i.material_override=material;parent.add_child(i)
	return i

func block(parent: Node3D,p: Vector3,size: Vector3,m: Material,rot:=0.0) -> MeshInstance3D:
	var b:=BoxMesh.new();b.size=size;var i:=mesh(parent,b,p,m);i.rotation.y=rot;return i

func rod(parent: Node3D,a: Vector3,b: Vector3,r: float,m: Material) -> void:
	var c:=CylinderMesh.new();c.height=a.distance_to(b);c.top_radius=r*.87;c.bottom_radius=r;c.radial_segments=7
	var i:=mesh(parent,c,(a+b)*.5,m);i.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func patch(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, m: Material) -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts:=[a,b,c,a,c,d];var uv:=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]
	for j in 6:st.set_uv(uv[j]);st.add_vertex(pts[j])
	# Match the indexed primitive meshes before merging this panel by material.
	st.generate_normals();st.index()
	mesh(parent,st.commit(),Vector3.ZERO,m)

func node(parent: Node3D,p: Vector3,yaw:=0.0) -> Node3D:
	var n:=Node3D.new();n.position=p;n.rotation.y=yaw;parent.add_child(n);return n

func clay(parent: Node3D,p: Vector3,v: int) -> void:
	var vase:=CylinderMesh.new();vase.height=.46;vase.bottom_radius=.21;vase.top_radius=.28;vase.radial_segments=10
	mesh(parent,vase,p+Vector3.UP*.23,mat("earth",["c5a27e","b28060","8b745c"][v%3]))
	var lid:=CylinderMesh.new();lid.height=.09;lid.bottom_radius=.29;lid.top_radius=.24;lid.radial_segments=10
	mesh(parent,lid,p+Vector3.UP*.48,mat("wood","967856"))

func door(p:Node3D,x:float,z:float,y:float,h:float,w:float)->void:
	var wood:=mat("wood","957555")
	block(p,Vector3(x,y+h/2,z-.065),Vector3(w,h,.09),solid("161713"))
	rod(p,Vector3(x-w/2,y,z),Vector3(x-w/2+.065,y+h,z),.105,wood)
	rod(p,Vector3(x+w/2,y,z),Vector3(x+w/2-.06,y+h,z),.105,wood)
	rod(p,Vector3(x-w/2-.04,y+h,z),Vector3(x+w/2+.06,y+h+.035,z),.12,wood)
	block(p,Vector3(x,y+.06,z+.16),Vector3(w+.24,.12,.43),wood)

func hut(p: Node3D, mode: int, n: int, hall:=false) -> void:
	var wood:=mat("wood","977857");var dark:=mat("wood","755945")
	var w:=2.25 if mode!=3 else 2.45;var z:=1.52 if mode!=3 else 1.8
	var floor_y:=1.45 if mode==1 else 0.1
	var wall_top:=floor_y+(1.62 if mode==0 else 1.94)
	var peak:=wall_top+(1.02 if mode==0 else 1.45 if mode==1 else 1.40)
	var ridge:=.77 if mode==3 else -.29 if mode==2 else 0.
	if mode==1:
		for a in [-1,1]:
			for b in [-1,1]:
				var stake:=Vector3(a*(w-.2),floor_y,b*(z-.12))
				rod(p,Vector3(stake.x+a*.12,-1.15,stake.z),stake+Vector3.UP*.42,.16,dark)
				if b==1:rod(p,Vector3(stake.x,-.3,stake.z),Vector3(-stake.x,floor_y-.1,stake.z),.082,dark)
		for j in 14:
			block(p,Vector3(-w+j*.343,floor_y,.06),Vector3(.32,.19,3.54+rng.randf_range(-.08,.16)),wood)
		for j in 5:
			block(p,Vector3(.12,floor_y-(j+1)*.25,z+.47+j*.33),Vector3(1.47,.15,.37),wood)
		for s in [-.74,.94]:
			rod(p,Vector3(s,floor_y+.4,z+.28),Vector3(s,.55,z+2.25),.085,dark)
			rod(p,Vector3(s,.0,z+2.22),Vector3(s,.56,z+2.22),.08,dark)
	if mode==0:
		block(p,Vector3(0,floor_y+.56,-.11),Vector3(w*1.95,1.14,3.02),mat("earth","8b7459"))
		for j in 9:
			if j in [3,4,5]:continue
			stone(p,Vector3(-w+.23+j*.5,.34,z+.03),Vector3(.33,.31,.33),j+4)
	for j in 19:
		var x: float = -w+j*(w/9.)
		if absf(x-.10)<.70:continue
		var h:=wall_top-floor_y+rng.randf_range(-.065,.08)
		block(p,Vector3(x,floor_y+h/2,z),Vector3(.25,h,.19),mat("weave","906c49") if mode==1 else wood if j%3!=0 else dark,rng.randf_range(-.07,.07))
		block(p,Vector3(x,floor_y+h/2,-z),Vector3(.26,h,.19),wood)
	for side in [-1,1]:
		var x: float = side*w
		block(p,Vector3(x,(wall_top+floor_y)/2,0),Vector3(.2,wall_top-floor_y,3.09),mat("weave","916d4b") if mode==1 else dark)
		for zz in [-z,z]:
			rod(p,Vector3(x,floor_y-.04,zz),Vector3(x+.08,wall_top+.12,zz),.11,wood)
		rod(p,Vector3(x,floor_y+.22,z),Vector3(x,wall_top-.12,-z),.075,wood)
	door(p,.10,z+.17,floor_y,1.38,1.25)
	if hall:banner(p,Vector3(-w-.1,floor_y,z+.28),false)
	var roof_k: String =["meadow","reed","wood","weave"][mode]
	var palette: Array = [["81794d","6b7943","75874f"],["bd9956","a78046","c9a469"],["80664c","957355","6a5746"],["df815c","bd9d53","7c9992","cbab7c"]][mode]
	var outset:=w+.3
	var front:=z+(.72 if mode==3 else .46)
	for side in [-1,1]:
		for j in 13:
			var zz: float = -front+j*2.*front/13.;var end: float = zz+2.*front/13.+.038
			var x: float = outset*side
			var eave:=wall_top+rng.randf_range(-.08,.035)
			var roof:=mat(roof_k,palette[(j+n*2+int(side+1))%palette.size()])
			if mode==0:
				var span:float=x*.58
				var middle:=lerpf(peak,eave,.31)
				patch(p,Vector3(x,eave,zz),Vector3(span,middle,zz+.025),Vector3(span,middle,end+.025),Vector3(x,eave,end),roof)
				patch(p,Vector3(span,middle,zz+.025),Vector3(ridge,peak+.03,zz+.05),Vector3(ridge,peak+.03,end+.035),Vector3(span,middle,end+.025),roof)
			else:
				patch(p,Vector3(x,eave,zz),Vector3(ridge,peak+.03,zz+.05),Vector3(ridge,peak+.03,end+.035),Vector3(x,eave,end),roof)
			if (mode!=0 and j%3==0) or mode==2:
				rod(p,Vector3(ridge,peak+.04,zz+.035),Vector3(x,eave+.025,zz),.042 if mode==0 else .058,dark)
		patch(p,Vector3(ridge,wall_top,front-.32),Vector3(ridge,wall_top,front-.28),Vector3(side*w,wall_top,front-.31),Vector3(ridge,peak-.045,front-.31),wood)
		rod(p,Vector3(side*outset,wall_top,front),Vector3(ridge,peak+.09,front+.02),.109 if mode<3 else .077,dark)
		rod(p,Vector3(side*outset,wall_top,-front),Vector3(side*outset,wall_top,front+.02),.09,dark)
	rod(p,Vector3(ridge,peak+.055,-front-.13),Vector3(ridge,peak+.055,front+.24),.135,dark)
	if mode==0:
		for side in [-1,1]:
			for j in 4:
				var pos:=Vector3(side*(w-.22),.09,-1.05+float(j)*.83)
				stone(p,pos,Vector3(.65,.38,.53),j+n+2)
		for j in 14:
			var xx:=rng.randf_range(-2,2);var zz:=rng.randf_range(-1.85,1.85)
			var turf:=SphereMesh.new();turf.radius=.29;turf.height=.15;turf.radial_segments=6;turf.rings=3
			mesh(p,turf,Vector3(xx,lerpf(peak,wall_top,pow(absf(xx)/outset,1.52))+.06,zz),mat("meadow",palette[j%3]))
		stone(p,Vector3(-.84,peak-.14,-.84),Vector3(.35,.50,.31),n)
	elif mode==2:
		var color: String =["8c5245","576d66","a17c43"][n%3]
		patch(p,Vector3(-2.01,wall_top-.15,z+.14),Vector3(-1.33,wall_top-.15,z+.14),Vector3(-1.35,wall_top-.98,z+.19),Vector3(-2.07,wall_top-.91,z+.19),mat("weave",color))
		block(p,Vector3(1.57,floor_y+.89,z+.08),Vector3(.68,.58,.13),solid("2e2a1c"))
		block(p,Vector3(1.57,floor_y+.59,z+.21),Vector3(.78,.12,.35),wood)
	elif mode==3:
		if n!=2:
			for x in [-2.27,-.82]:
				rod(p,Vector3(x,.02,z+1.62),Vector3(x-.16,floor_y+1.45,z+1.62),.087,dark)
			rod(p,Vector3(-2.51,floor_y+1.47,z+1.63),Vector3(-.91,floor_y+1.45,z+1.62),.065,wood)
			patch(p,Vector3(-2.34,wall_top+.06,z+.05),Vector3(-.65,wall_top-.03,z+.24),Vector3(-.91,floor_y+1.45,z+1.63),Vector3(-2.57,floor_y+1.47,z+1.73),mat("weave",palette[(n+1)%palette.size()]))
		for j in 4:
			var xx:=float(j)*.42-1.6
			patch(p,Vector3(xx,wall_top,z+.51),Vector3(xx+.29,wall_top,z+.51),Vector3(xx+.22,wall_top-.49,z+.57),Vector3(xx-.06,wall_top-.57,z+.56),mat("weave",palette[(j+n)%palette.size()]))
	clay(p,Vector3(1.65,floor_y,z+.39),n)
	clay(p,Vector3(1.90,floor_y,z+.71),n+1)

func stone(parent: Node3D,p: Vector3,size: Vector3,variant: int) -> void:
	var shape:=SphereMesh.new();shape.radius=1.;shape.height=2.;shape.radial_segments=7;shape.rings=4
	var i:=mesh(parent,shape,p,mat("stone","a89a7f"));i.scale=size;i.rotation.y=1.7*variant

func banner(p: Node3D,v: Vector3,orc: bool) -> void:
	var wood:=mat("wood","7e6148")
	var cloth:=mat("weave","9f4d43" if orc else "8a624b")
	rod(p,v,v+Vector3(.06,3.8,0),.085,wood)
	rod(p,v+Vector3(-.53,3.66,0),v+Vector3(.52,3.68,0),.065,wood)
	patch(p,v+Vector3(-.48,3.62,.02),v+Vector3(.47,3.63,.02),v+Vector3(.33,2.50,.11),v+Vector3(-.42,2.45,.03),cloth)

func make_store(p: Node3D,food: bool,orc: bool) -> void:
	var wood:=mat("wood","9b8064" if orc else "927459")
	var cover:=mat("weave","ae9b78") if orc else mat("reed","b49a69")
	var roof_y:=2.6 if food else 2.35
	for x in [-1.4,1.4]:
		for z in [-1.1,1.1]:
			var p0:=Vector3(x,0,z)
			rod(p,p0,p0+Vector3(.055,roof_y+z*.26,-.04),.115,wood)
			if food:stone(p,p0+Vector3.UP*.15,Vector3(.24,.17,.24),int(x+z))
	for j in 11:
		var x: float = -1.65+j*.30
		patch(p,Vector3(x,roof_y-.38,-1.36),Vector3(x+.32,roof_y-.38,-1.36),Vector3(x+.32,roof_y+.38,1.38),Vector3(x,roof_y+.38,1.38),cover)
	if food:
		for j in 10:block(p,Vector3(-1.35+j*.30,.61,0),Vector3(.28,.11,2.32),wood)
		for j in 5:clay(p,Vector3(-1.04+(j%3)*1.0,.68,-.34+floori(j/3.)*.8),j)
		for side in [-1,1]:block(p,Vector3(side*1.41,1.0,-.08),Vector3(.1,.65,2.08),mat("weave","9f8868"))
		for j in 3:block(p,Vector3(0,.15+j*.15,1.75-j*.22),Vector3(1.0,.13,.36),wood)
	else:
		for row in 3:
			for j in 6-row:
				rod(p,Vector3(-1.11+j*.42,.22+row*.27,-.88),Vector3(-1.0+j*.42,.22+row*.27,.90),.14,wood)
		for j in 6:stone(p,Vector3(-1.51+(j%3)*.52,.23,-1.5+floori(j/3.)*.16),Vector3(.29,.22,.33),j)

func make_workshop(p: Node3D,orc: bool) -> void:
	var wood:=mat("wood","8b7352")
	var cloth:=mat("weave","966451" if orc else "b18e5d")
	var second:=mat("weave","c0a682" if orc else "8b9b76")
	for x in [-1.65,1.65]:
		for z in [-1.31,1.23]:
			var a:=Vector3(x,.05,z)
			rod(p,a,a+Vector3(-.07,2.68 if z<0 else 2.23,.04),.11,wood)
	rod(p,Vector3(-1.8,2.69,-1.33),Vector3(1.8,2.77,-1.33),.10,wood)
	rod(p,Vector3(-1.8,2.23,1.24),Vector3(1.8,2.24,1.24),.10,wood)
	for x in 7:
		var xx: float = -1.87+x*.54
		patch(p,Vector3(xx,2.76,-1.49),Vector3(xx+.57,2.76,-1.49),Vector3(xx+.51,2.18,1.57),Vector3(xx-.06,2.19,1.57),second if x in [1,5] else cloth)
	block(p,Vector3(-.30,.88,-.25),Vector3(2.32,.19,.85),wood)
	for x in [-1.34,.76]:block(p,Vector3(x,.46,-.24),Vector3(.20,.82,.62),wood)
	clay(p,Vector3(.34,.98,-.28),2)
	rod(p,Vector3(-.99,1.,-.37),Vector3(-.15,1.,-.48),.045,wood)
	stone(p,Vector3(-.80,1.10,-.27),Vector3(.22,.11,.14),2)
	for x in [-1.22,-.79,.65]:
		rod(p,Vector3(x,.02,1.26),Vector3(x+.13,.53,1.32),.036,wood)
	clay(p,Vector3(1.25,.04,-.2),1)

# A discarded cart wheel becomes the goblin smith's tool rack. A broken
# spoke, hide lashings and mismatched patches read even at settlement zoom.
func salvage_rack(p: Node3D) -> void:
	var ash:=mat("wood","85745b");var tar:=mat("wood","634e3e")
	var rim:=TorusMesh.new();rim.inner_radius=.67;rim.outer_radius=.83;rim.rings=14;rim.ring_segments=5
	var hub:=Vector3(-1.42,1.40,-1.45)
	var wheel:=mesh(p,rim,hub,tar);wheel.rotation.x=PI*.5
	rod(p,hub+Vector3(0,0,-.18),hub+Vector3(0,0,.2),.15,ash)
	for i in 7:
		var a:=TAU*i/7.
		var dir:=Vector3(cos(a),sin(a),0)
		rod(p,hub+dir*.14,hub+dir*(.41 if i==5 else .72),.053,ash)
	for j in 3:
		var tip:=hub+Vector3(-.48+j*.39,.27 if j%2==0 else .45,.13)
		rod(p,tip,tip+Vector3(.06,-.53,.1),.052,ash)
		var head:=block(p,tip+Vector3(.01,-.53,.11),Vector3(.26,.17,.13),mat("stone","9c9585"))
		head.rotation.z=.33-j*.3
	# Split slats and a cart axle reused as a tool chest, not another hut.
	for j in 4:
		block(p,Vector3(1.34,.14+j*.13,-.73),Vector3(1.05,.11,.73),ash if j%2 else tar,.02*j)

func make_bucket_cache(p: Node3D) -> void:
	var wood:=mat("wood","83664b")
	for j in 3:
		clay(p,Vector3((j-1)*.52,.07,0.12*float(j%2)),j)
	rod(p,Vector3(-.87,.08,-.32),Vector3(.83,.16,-.35),.095,wood)

func add_orc_flag(p: Node3D) -> void:
	banner(p,Vector3(-2.8,0,.7),true)
	banner(p,Vector3(2.8,0,.7),true)

func collect(parent: Node3D,transform: Transform3D,builders: Dictionary) -> void:
	for child in parent.get_children():
		if not child is Node3D:continue
		var t: Transform3D=transform*child.transform
		if child is MeshInstance3D and child.mesh!=null:
			for i in child.mesh.get_surface_count():
				var material: Material=child.material_override if child.material_override!=null else child.mesh.surface_get_material(i)
				if not builders.has(material):
					var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material);builders[material]=st
				builders[material].append_from(child.mesh,i,t)
		collect(child,t,builders)

func baked(key: String,kind: String,role: String,style: String,variant: int,settled: bool,age: int,detail: bool) -> ArrayMesh:
	if templates.has(key):return templates[key]
	rng.seed=515+variant*13
	var temporary:=Node3D.new()
	match role:
		"home","hall":
			if kind=="orc":
				var dwelling:=Orc.dwelling(0 if role=="hall" else 1+variant%4,settled,maxi(1,age) if role=="hall" and settled else age,detail)
				if role=="hall":
					dwelling.scale=Vector3.ONE*(1.12 if settled else 1.28)
					add_orc_flag(temporary)
				temporary.add_child(dwelling)
			else:
				var p:=node(temporary,Vector3.ZERO)
				if role=="hall":p.scale=Vector3(1.50,1.28,1.23)
				hut(p,1 if style=="stilt" else 0,variant,role=="hall")
		"food","materials":make_store(temporary,role=="food",kind=="orc")
		"craft":
			make_workshop(temporary,kind=="orc")
			if detail and kind=="goblin":salvage_rack(temporary)
		"water":make_bucket_cache(temporary)
	var buckets:={}
	collect(temporary,Transform3D.IDENTITY,buckets)
	var result:=ArrayMesh.new()
	for tool: SurfaceTool in buckets.values():
		tool.index();tool.commit(result)
	temporary.free()
	templates[key]=result
	return result

func add_role(parent: Node3D,site: Dictionary,role: String,position_: Vector2,yaw: float,scl: float,variant: int,detail: bool) -> void:
	var kind:=str(site.kind);var style:=str(site.get("villageStyle","sod"));var age:=int(site.get("age",0));var settled:=bool(site.get("settled",false))
	var key:="%s:%s:%s:%d:%s:%d:%s"%[kind,role,style,variant,settled,age if kind=="orc" else 0,detail]
	var body:=node(parent,Vector3(position_.x,0,position_.y),yaw)
	body.name=role.capitalize();body.scale=Vector3.ONE*scl*(1.14 if kind=="orc" and role in ["food","materials","craft"] else 1.0)
	body.set_meta("village_role",role)
	body.set_meta("ground_home",true)
	mesh(body,baked(key,kind,role,style,variant,settled,age,detail),Vector3.ZERO,null)

func build(parent: Node3D,site: Dictionary,detail: bool,plan: Dictionary={}) -> void:
	if plan.is_empty():plan=Plan.layout(site)
	for i in plan.plots.size():
		var p: Dictionary=plan.plots[i]
		if not detail and p.role not in ["hall","home"]:continue
		add_role(parent,site,p.role,p.at,p.yaw,p.scale,i%3,detail)
	if not detail:return
	if not plan.has("bank_valid") or bool(plan.bank_valid):
		add_role(parent,site,"water",plan.get("cache",plan.water),0.,1.,0,detail)
	# A packed path ring gives the shared square a readable perimeter without
	# painting a flat platform over height-varying detail terrain.
	for i in 12:
		var a:=float(i)*TAU/12.
		var q: Vector2=plan.fire+Vector2(cos(a),sin(a))*float(plan.seat)*1.30
		var body:=node(parent,Vector3(q.x,0,q.y))
		body.set_meta("ground_home",true)
		stone(body,Vector3(0,.05,0),Vector3(.28,.12,.17),i)
