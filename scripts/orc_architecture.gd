extends RefCounted
## Orc-only dwellings: portable hide cones, felt roundhouses and clan halls.
## Structural references are documented in docs/ORC_ARCHITECTURE.md.
const Painted=preload("res://scripts/painted_building_materials.gd")
static var prototypes: Dictionary={}
static var palette: Array[Material]=[]
const FELT=0
const PATCH=1
const RED=2
const WOOD=3
const ROPE=4
const DARK=5
const METAL=6
const HIDE=7
const HIDE_PATCH=8

class MeshBuilder:
	extends RefCounted
	var surfaces: Dictionary={}
	func surface(kind: int) -> SurfaceTool:
		if not surfaces.has(kind):
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[kind]=st
		return surfaces[kind]
	func triangle(kind: int,a: Vector3,b: Vector3,c: Vector3,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.ONE) -> void:
		var st:=surface(kind);var normal:=(b-a).cross(c-a).normalized()
		# Godot's front faces use clockwise winding. Keep the outward normal
		# when reversing vertices so double-sided cloth is not lit from below.
		for vertex: Array in [[a,uv_a],[c,uv_c],[b,uv_b]]:
			st.set_normal(normal);st.set_uv(vertex[1]);st.add_vertex(vertex[0])
	func quad(kind: int,a: Vector3,b: Vector3,c: Vector3,d: Vector3,uv_size:=Vector2.ONE) -> void:
		triangle(kind,a,b,c,Vector2.ZERO,Vector2(uv_size.x,0),uv_size)
		triangle(kind,a,c,d,Vector2.ZERO,uv_size,Vector2(0,uv_size.y))
	func primitive(kind: int,mesh: Mesh,transform: Transform3D) -> void:
		surface(kind).append_from(mesh,0,transform)
	func bar(kind: int,a: Vector3,b: Vector3,radius: float,sides:=6) -> void:
		var cylinder:=CylinderMesh.new();cylinder.top_radius=radius*.9;cylinder.bottom_radius=radius;cylinder.height=a.distance_to(b);cylinder.radial_segments=sides;cylinder.rings=1
		primitive(kind,cylinder,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5))
	func box(kind: int,at: Vector3,size: Vector3,yaw:=0.0) -> void:
		var cube:=BoxMesh.new();cube.size=size;primitive(kind,cube,Transform3D(Basis(Vector3.UP,yaw),at))
	func ring(kind: int,radius: Vector2,y: float,thickness: float,segments: int,offset:=Vector3.ZERO,opening_half:=0.0) -> void:
		for i in segments:
			var a:=TAU*i/segments;var b:=TAU*(i+1)/segments
			if opening_half>0 and cos((a+b)*.5)>cos(opening_half):continue
			bar(kind,Vector3(sin(a)*radius.x,y,cos(a)*radius.y)+offset,Vector3(sin(b)*radius.x,y,cos(b)*radius.y)+offset,thickness,5)
	func finish(mats: Array[Material]) -> ArrayMesh:
		var mesh:=ArrayMesh.new()
		for kind: int in surfaces:
			var st: SurfaceTool=surfaces[kind];st.set_material(mats[kind]);st.generate_tangents();st.index();st.commit(mesh)
		return mesh

static func make_palette() -> void:
	if not palette.is_empty():return
	for i in 9:
		if i in [HIDE,HIDE_PATCH]:
			var skin:=ShaderMaterial.new();skin.shader=preload("res://assets/mythic/orc_hide.gdshader")
			skin.set_shader_parameter("hide_grain",Painted.texture("hide",i-HIDE))
			skin.set_shader_parameter("hide_normal",load("res://assets/painted/variants/hide_%d_normal.png"%(i-HIDE)))
			skin.set_shader_parameter("hide_tint",Color("b29b76") if i==HIDE else Color("8f7858"))
			palette.append(skin);continue
		var material:=StandardMaterial3D.new();material.roughness=1;material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.albedo_color=Color(["d9ceb2","b7a281","773e30","66503a","7c6246","352c25","6e7774","d1c5a6","a99b80"][i])
		if i in [FELT,PATCH,RED]:
			# The project's painted cloth cover keeps the shelters in the same
			# visual style as their surroundings; felt lies beneath the cover.
			material.albedo_texture=Painted.texture("linen",i)
			material.normal_texture=load("res://assets/painted/variants/linen_%d_normal.png"%i)
			material.normal_enabled=true;material.normal_scale=.18;material.metallic_specular=.15
			material.uv1_scale=Vector3(1.7,1.7,1.7)
		elif i==WOOD:
			material.albedo_texture=Painted.texture("wood",0);material.uv1_scale=Vector3(1,2,1)
		elif i==METAL:material.metallic=.6;material.roughness=.7
		palette.append(material)

static func dwelling(variant: int,settled: bool,age: int,detail: bool) -> Node3D:
	make_palette();age=clampi(age,0,6);variant=posmod(variant,5)
	var key:="%d:%s:%d:%s"%[variant,settled,age,detail]
	if not prototypes.has(key):
		var builder:=MeshBuilder.new()
		if not settled:hide_tent(builder,variant,detail)
		else:roundhouse(builder,variant,age,detail)
		prototypes[key]=builder.finish(palette)
	var home:=Node3D.new();home.name="OrcHideTent" if not settled else "OrcClanHall" if variant==0 and age>0 else "OrcFeltLodge"
	home.set_meta("ground_home",true);home.set_meta("orc_architecture",true)
	var visual:=MeshInstance3D.new();visual.name="BatchedDwelling";visual.mesh=prototypes[key];home.add_child(visual)
	return home

static func point(angle: float,radius: Vector2,y: float) -> Vector3:
	return Vector3(sin(angle)*radius.x,y,cos(angle)*radius.y)

static func hide_tent(b: MeshBuilder,variant: int,detail: bool) -> void:
	var n:=24 if detail else 12
	var radius:=Vector2(2.65+variant*.08,2.4+variant*.06)
	var height:=4.4+variant*.16;var lean:=Vector3(-.25,0,-.32)
	# A truncated cone leaves a real smoke opening. The entrance is cut only
	# through the bottom of the cover, rather than removing half of the tent.
	for i in n:
		var a:=TAU*(i-.5)/n;var c:=TAU*(i+.5)/n
		var low_a:=point(a,radius,.06);var low_c:=point(c,radius,.06)
		var high_a:=point(a,Vector2(.23,.23),height)+lean;var high_c:=point(c,Vector2(.23,.23),height)+lean
		var upper_a:=low_a.lerp(high_a,.43);var upper_c:=low_c.lerp(high_c,.43)
		var cloth:=HIDE_PATCH if posmod(i+variant,7)==0 else HIDE
		var entrance:=i==0 or (detail and i in [1,n-1])
		if not entrance:
			var stripe_a:=low_a.lerp(high_a,.08);var stripe_c:=low_c.lerp(high_c,.08)
			var stripe_top_a:=low_a.lerp(high_a,.16);var stripe_top_c:=low_c.lerp(high_c,.16)
			b.quad(cloth,low_a,low_c,stripe_c,stripe_a)
			b.quad(RED,stripe_a,stripe_c,stripe_top_c,stripe_top_a)
			b.quad(cloth,stripe_top_a,stripe_top_c,upper_c,upper_a)
		b.quad(cloth,upper_a,upper_c,high_c,high_a,Vector2(.7,1.7))
		if detail and i%3==0:
			b.bar(ROPE,upper_a if entrance else low_a,high_a,.018,4)
	# Poles cross above the cover, with visible ends and lashings.
	for i in (10 if detail else 6):
		var a:=i*TAU/(10 if detail else 6)+.25
		if cos(a)>.9:continue
		var foot:=point(a,radius*.98,.04)
		var top:=lean+Vector3(-sin(a)*.4,height+.9,-cos(a)*.4)
		b.bar(WOOD,foot,top,.06 if detail else .075)
	b.ring(ROPE,Vector2(.28,.28),height+.05,.045,8,lean)
	# Two raised smoke flaps distinguish the roof from a generic cone.
	for side: int in [-1,1]:
		b.triangle(HIDE_PATCH,lean+Vector3(side*.2,height-.1,.18),lean+Vector3(side*1.0,height+.5,.4),lean+Vector3(side*.65,height-.7,.9))
		b.bar(WOOD,Vector3(side*2.7,.1,1.2),lean+Vector3(side*1.0,height+.5,.4),.035)
	# Door roll and short threshold; the opening behind stays genuinely open.
	b.bar(WOOD,Vector3(-.55,1.9,1.42),Vector3(.55,1.9,1.42),.095)
	if detail:
		for i in 8:
			var a:=i*TAU/8+.4;var foot:=point(a,radius,.06);var peg:=point(a,radius+Vector2(.45,.45),.06)
			b.bar(ROPE,foot+Vector3(0,.35,0),peg,.022,4);b.bar(WOOD,peg,peg+Vector3(0,.23,0),.04)
	clan_mark(b,Vector3(0,2.7,lerpf(radius.y,lean.z+.23,2.7/height)+.09),.45,(radius.y-lean.z-.23)/height,RED)

static func roundhouse(b: MeshBuilder,variant: int,age: int,detail: bool) -> void:
	var hall:=variant==0 and age>0
	var n:=32 if detail else 12
	var radius:=Vector2(3.0+variant*.12,3.0+variant*.08)
	if hall:radius=Vector2(4.0,3.3)
	var wall_height:=2.05+minf(age,3)*.14;var roof_height:=wall_height+1.6+( .25 if hall else 0.0)
	var ring_radius:=Vector2(.48,.48)
	var entrance_half:=PI*2/n if n>=24 else PI/n
	for i in n:
		var a:=TAU*i/n;var c:=TAU*(i+1)/n
		var lower_a:=point(a,radius,.08);var lower_c:=point(c,radius,.08)
		var upper_a:=point(a,radius,wall_height);var upper_c:=point(c,radius,wall_height)
		var entrance:=a<entrance_half or c>TAU-entrance_half
		if not entrance:
			var cloth:=PATCH if posmod(i+variant,9)==0 else FELT
			b.quad(PATCH,lower_a,lower_c,lower_c+Vector3(0,.13,0),lower_a+Vector3(0,.13,0))
			b.quad(RED,lower_a+Vector3(0,.13,0),lower_c+Vector3(0,.13,0),lower_c+Vector3(0,.46,0),lower_a+Vector3(0,.46,0))
			b.quad(cloth,lower_a+Vector3(0,.46,0),lower_c+Vector3(0,.46,0),upper_c,upper_a,Vector2(.7,1.6))
		var eave_a:=point(a,radius+Vector2(.18,.18),wall_height)
		var eave_c:=point(c,radius+Vector2(.18,.18),wall_height)
		var ring_a:=point(a,ring_radius,roof_height);var ring_c:=point(c,ring_radius,roof_height)
		b.quad(PATCH if posmod(i+variant,8)==0 else FELT,eave_a,eave_c,ring_c,ring_a,Vector2(.65,2.0))
		b.quad(DARK,ring_a-Vector3(0,.35,0),ring_c-Vector3(0,.35,0),ring_c,ring_a)
		if detail and i%2==0:
			b.bar(ROPE,eave_a+Vector3(0,.035,0),ring_a+Vector3(0,.035,0),.025,4)
		if detail and not entrance and i%2==0:
			# Lattice is exposed at the foot of the wall, below the felt skirt.
			b.bar(WOOD,lower_a,lower_c+Vector3(0,.65,0),.045)
			b.bar(WOOD,lower_c,lower_a+Vector3(0,.65,0),.045)
	# Roof compression ring, two tension belts and timber foundation.
	b.ring(WOOD,ring_radius,roof_height,.085,n/2)
	b.ring(ROPE,radius+Vector2(.04,.04),wall_height-.18,.055,n)
	b.ring(ROPE,radius+Vector2(.04,.04),.85,.04,n,Vector3.ZERO,entrance_half+.04)
	b.ring(WOOD,radius,.04,.12,n)
	# The dark floor lies inside the open doorway, not over a solid wall.
	var floor_mesh:=CylinderMesh.new();floor_mesh.top_radius=1;floor_mesh.bottom_radius=1;floor_mesh.height=.06;floor_mesh.radial_segments=n
	b.primitive(DARK,floor_mesh,Transform3D(Basis.from_scale(Vector3(radius.x,1,radius.y)),Vector3(0,.02,0)))
	var door_width:=sin(entrance_half)*radius.x
	for side: int in [-1,1]:
		b.bar(WOOD,Vector3(side*door_width,0,radius.y),Vector3(side*door_width,wall_height+.05,radius.y),.1)
	b.bar(WOOD,Vector3(-door_width,wall_height,radius.y),Vector3(door_width,wall_height,radius.y),.12)
	# A short rounded felt vestibule gives later homes a recognisable profile.
	var porch_depth:=1.15 if age==0 else 1.65
	var front:=radius.y+porch_depth
	for side: int in [-1,1]:
		b.bar(WOOD,Vector3(side*.95,0,front),Vector3(side*.95,1.9,front),.085)
		b.quad(PATCH,Vector3(side*.95,1.9,front),Vector3(side*.95,2.35,radius.y-.15),Vector3(0,2.6,radius.y-.15),Vector3(0,2.15,front))
		b.bar(ROPE,Vector3(side*.95,1.9,front),Vector3(side*1.35,.04,front+.35),.022,4)
	b.quad(RED,Vector3(-.95,1.9,front),Vector3(.95,1.9,front),Vector3(.95,1.68,front),Vector3(-.95,1.68,front))
	clan_mark(b,Vector3(0,1.8,front+.015),.15)
	if age>0:
		# Advances improve the same architecture, never swap in a human house.
		for i in (8 if detail else 4):
			var a: float=(i+.5)*TAU/(8 if detail else 4)
			if cos(a)>.8:continue
			var p:=point(a,radius+Vector2(.13,.13),.04)
			b.bar(WOOD,p,p+Vector3(0,wall_height+.1,0),.12)
			if age>=2:
				b.bar(METAL,p+Vector3(0,.3,0),p+Vector3(0,.48,0),.14)
		if detail:drying_rack(b,Vector3(-radius.x-.8,0,-1),variant)
	if hall or age>=3:standard(b,Vector3(radius.x+1.0,0,radius.y-.6),age,detail)

static func clan_mark(b: MeshBuilder,at: Vector3,size: float,slope:=0.0,ink:=PATCH) -> void:
	# Invented three-stroke clan sign; no borrowed sacred or tribal insignia.
	for i in 3:
		var x:=(i-1)*size*.55
		b.quad(ink,at+Vector3(x-size*.1,-size*.5,size*.5*slope),at+Vector3(x+size*.12,-size*.5,size*.5*slope),at+Vector3(x+size*.35,size*.5,-size*.5*slope),at+Vector3(x+size*.13,size*.5,-size*.5*slope))

static func drying_rack(b: MeshBuilder,at: Vector3,variant: int) -> void:
	for x in [-.6,.6]:
		b.bar(WOOD,at+Vector3(x,0,-.35),at+Vector3(x,1.7,0),.055)
		b.bar(WOOD,at+Vector3(x,0,.35),at+Vector3(x,1.7,0),.055)
	b.bar(WOOD,at+Vector3(-.85,1.6,0),at+Vector3(.85,1.6,0),.06)
	b.quad(PATCH if variant%2 else RED,at+Vector3(-.6,.65,.08),at+Vector3(.6,.55,.08),at+Vector3(.7,1.5,.04),at+Vector3(-.65,1.5,.04))

static func standard(b: MeshBuilder,at: Vector3,age: int,detail: bool) -> void:
	var h:=3.6+minf(age,3)*.2
	b.bar(WOOD,at,at+Vector3(0,h+.25,0),.095)
	b.bar(WOOD,at+Vector3(-.65,h,0),at+Vector3(.65,h,0),.06)
	b.quad(RED,at+Vector3(-.55,h-1.4,.02),at+Vector3(.55,h-1.25,.04),at+Vector3(.55,h,.02),at+Vector3(-.55,h,.02))
	clan_mark(b,at+Vector3(0,h-.65,.05),.6)
	if detail:
		for side: int in [-1,1]:b.bar(ROPE,at+Vector3(side*.55,h,.05),at+Vector3(side*.6,h-1.6,.08),.018,4)
