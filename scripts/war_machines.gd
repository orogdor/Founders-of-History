extends RefCounted
## Chariots, rams, towers, stone-throwers, guns and motor vehicles, built from the same timber, iron, hide
## and cloth as the houses. Every moving part is a node of its own; animate() turns the wheels by the ground
## covered, swings the ram, winds and looses the arm, kicks the gun back and runs the tracks.
## The nose looks along +Z, metres, y=0 is the ground. Crews stand where vehicle_crew.gd LAYOUT says.
const Builder=preload("res://scripts/heritage_mesh.gd")
const Materials=preload("res://scripts/heritage_materials.gd")
const Beasts=preload("res://scripts/beasts.gd")
const Tack=preload("res://scripts/horse_tack.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const KINDS:=["chariot","battering_ram","siege_tower","catapult","bronze_catapult","field_cannon","industrial_artillery","machinegun_team","motorized","tank"]
const OAK:=Color(.96,.85,.70)
const PALE:=Color(1.,.95,.80)
const DARK:=Color(.72,.60,.48)
const IRON:=Color(.30,.30,.31)
const STEEL:=Color(.47,.49,.50)
const BRONZE:=Color(.62,.43,.21)
const ROPE:=Color(.72,.61,.42)
const HIDE:=Color(.74,.60,.46)
const RUBBER:=Color(.085,.085,.09)
const OLIVE:=Color(.42,.45,.30)
static var packed: Dictionary={}
static var movable: Dictionary={}

# ------------------------------------------------------------------ building
class Frame:
	var root: Node3D
	var at: Dictionary={}         # pivot of each part in machine coordinates
	var nodes: Dictionary={}
	var meshes: Array=[]
	func _init(top: Node3D) -> void:root=top;nodes[""]=top;at[""]=Vector3.ZERO
	func part(name: String,pivot:=Vector3.ZERO,parent:="") -> Builder:
		var node:=Node3D.new();node.name=name;(nodes[parent] as Node3D).add_child(node);node.position=pivot-(at[parent] as Vector3)
		nodes[name]=node;at[name]=pivot
		var m:=Builder.new();m.pose=Transform3D(Basis.IDENTITY,-pivot);meshes.append([m,node]);return m
	func finish(moving: Callable) -> int:
		var count:=0
		for pair in meshes:
			count+=(pair[0] as Builder).triangles();(pair[0] as Builder).install(pair[1],1.0)
			for mesh in (pair[1] as Node3D).get_children():
				if mesh is MeshInstance3D and mesh.has_meta("heritage"):
					for s in mesh.mesh.get_surface_count():mesh.mesh.surface_set_material(s,moving.call(mesh.mesh.surface_get_material(s)))
		return count

## The grain of a house follows its place in the world; a machine must carry its own along.
static func moving(source: Material) -> Material:
	if not source is ShaderMaterial:
		if source.resource_name=="heritage_paint":
			if not movable.has("paint"):
				var paint: StandardMaterial3D=source.duplicate();paint.roughness=.62;paint.metallic_specular=.3;movable.paint=paint
			return movable.paint
		return source
	var key:=source.resource_name
	if not movable.has(key):
		var mat: ShaderMaterial=source.duplicate()
		var shader:=Shader.new();shader.code=(source as ShaderMaterial).shader.code.replace("place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;","place = VERTEX;")
		mat.shader=shader;movable[key]=mat
	return movable[key]

static func sideways(m: Builder,at: Vector3,call: Callable) -> void:   # Y of the turned shape points along +X
	var keep:=m.pose;m.pose=keep*Transform3D(Basis(Vector3(0,-1,0),Vector3(1,0,0),Vector3(0,0,1)),at);call.call();m.pose=keep
static func forward(m: Builder,at: Vector3,tilt: float,call: Callable) -> void:   # Y points along +Z, raised by tilt
	var keep:=m.pose;m.pose=keep*Transform3D(Basis(Vector3.RIGHT,PI*.5-tilt),at);call.call();m.pose=keep

static func ring(m: Builder,r: float,inner: float,width: float,mat: String,color: Color,sides: int) -> void:
	m.turned(Vector3.ZERO,[[inner,-width*.5],[r,-width*.5],[r,width*.5],[inner,width*.5],[inner,-width*.5]],mat,color,sides)

static func spoked(m: Builder,r: float,width: float,spokes: int,wood: Color,metal: Color,sides:=28) -> void:
	sideways(m,Vector3.ZERO,func():
		ring(m,r-.012,r*.84,width,"timber",wood,sides);ring(m,r,r-.014,width*1.06,"iron",metal,sides)
		var h:=width*1.9
		m.turned(Vector3.ZERO,[[.0,-h],[r*.11,-h],[r*.13,-h*.6],[r*.19,-h*.35],[r*.20,0.],[r*.19,h*.35],[r*.13,h*.6],[r*.11,h],[.0,h]],"timber",wood.darkened(.1),14)
		for s: float in [-1.,1.]:ring_at(m,r*.145,r*.12,.022,s*h*.62,metal);ring_at(m,r*.20,r*.17,.02,s*h*.34,metal)
		for i in spokes:
			var a:=TAU*i/spokes;var d:=Vector3(cos(a),0,sin(a));m.pole(d*r*.17,d*r*.86,width*.30,width*.22,"timber",wood,7,false)
		m.group="detail"
		for i in spokes:
			var a:=TAU*(i+.5)/spokes;var d:=Vector3(cos(a),0,sin(a));m.pole(d*(r-.004)-Vector3.UP*.0,d*(r+.006),.012,.009,"iron",metal.lightened(.1),6)
		m.group="walls")

static func ring_at(m: Builder,r: float,inner: float,width: float,y: float,color: Color) -> void:
	m.turned(Vector3(0,y,0),[[inner,-width*.5],[r,-width*.5],[r,width*.5],[inner,width*.5]],"iron",color,14)

## Three planks held by battens, an iron tyre and a nave.
static func plank_wheel(m: Builder,r: float,width: float,wood: Color,metal: Color) -> void:
	sideways(m,Vector3.ZERO,func():
		m.turned(Vector3.ZERO,[[.0,-width*.5],[r-.012,-width*.5],[r-.012,width*.5],[.0,width*.5]],"boards",wood,26);ring(m,r,r-.05,width*1.04,"iron",metal,26)
		m.turned(Vector3.ZERO,[[.0,-width*1.1],[r*.20,-width*1.05],[r*.24,-width*.5],[r*.24,width*.5],[r*.20,width*1.05],[.0,width*1.1]],"timber",wood.darkened(.15),12)
		for s: float in [-1.,1.]:
			for x: float in [-.46,.46]:m.beam(Vector3(x*r,s*width*.62,-r*.74),Vector3(x*r,s*width*.62,r*.74),Vector3.RIGHT,r*.17,width*.26,"timber",wood.darkened(.22))
		m.group="detail"
		for s: float in [-1.,1.]:
			for x: float in [-.46,.46]:
				for z: float in [-.6,-.25,.25,.6]:m.pole(Vector3(x*r,s*width*.74,z*r),Vector3(x*r,s*width*.82,z*r),.014,.008,"iron",metal.lightened(.15),6)
		m.group="walls")

static func rope(m: Builder,a: Vector3,b: Vector3,r:=.018,sag:=0.) -> void:
	var last:=a;var steps:=1 if sag==0. else 7
	for i in range(1,steps+1):
		var t:=float(i)/steps;var p:=a.lerp(b,t)-Vector3.UP*sag*4.*t*(1.-t);m.pole(last,p,r,r,"cloth",ROPE,6,false);last=p
static func lashing(m: Builder,at: Vector3,axis: Vector3,r: float,turns:=5,color:=ROPE) -> void:
	for i in turns:
		var c:=at+axis*((i-(turns-1)*.5)*.03);m.pole(c-axis*.014,c+axis*.014,r,r,"cloth",color.darkened(.07*(i%2)),9,false)
static func bolt(m: Builder,at: Vector3,out: Vector3,r:=.018,color:=IRON) -> void:
	m.pole(at,at+out*.014,r,r*.55,"iron",color.lightened(.12),7)

## A plate cut to an outline in the (z,y) plane, from x0 to x1. Corners run clockwise seen from +x … both sides close.
static func plate(m: Builder,outline: Array,x0: float,x1: float,mat: String,color: Color) -> void:
	var n:=outline.size();var area:=0.
	for i in n:area+=float(outline[i][0])*float(outline[(i+1)%n][1])-float(outline[(i+1)%n][0])*float(outline[i][1])
	var pts: Array=outline.duplicate()
	if area>0.:pts.reverse()
	for i in n:
		var a: Array=pts[i];var b: Array=pts[(i+1)%n]
		m.quad(Vector3(x1,a[1],a[0]),Vector3(x0,a[1],a[0]),Vector3(x0,b[1],b[0]),Vector3(x1,b[1],b[0]),mat,color)
	var near:=PackedVector3Array();var uv:=PackedVector2Array();var far:=PackedVector3Array();var uv2:=PackedVector2Array()
	var flat:=PackedVector2Array()
	for p in pts:flat.append(Vector2(p[0],p[1]))
	var cut:=Geometry2D.triangulate_polygon(flat)
	for t in range(0,cut.size(),3):
		var tri: Array=[flat[cut[t]],flat[cut[t+1]],flat[cut[t+2]]]
		if (tri[1]-tri[0]).cross(tri[2]-tri[0])>0.:tri=[tri[0],tri[2],tri[1]]
		m.face(PackedVector3Array([Vector3(x1,tri[0].y,tri[0].x),Vector3(x1,tri[1].y,tri[1].x),Vector3(x1,tri[2].y,tri[2].x)]),PackedVector2Array([tri[0],tri[1],tri[2]]),mat,color)
		m.face(PackedVector3Array([Vector3(x0,tri[0].y,tri[0].x),Vector3(x0,tri[2].y,tri[2].x),Vector3(x0,tri[1].y,tri[1].x)]),PackedVector2Array([tri[0],tri[2],tri[1]]),mat,color)

## The owner's mark: a round field with a pale rim and a star.
static func badge(m: Builder,at: Vector3,out: Vector3,r: float,team: Color) -> void:
	out=out.normalized();var x:=Vector3.UP.cross(out).normalized();var y:=out.cross(x);var pale:=Color(.80,.76,.64)
	for layer in 3:
		var pts:=PackedVector3Array();var uv:=PackedVector2Array();var n:=20 if layer<2 else 10
		for i in n:
			var a:=TAU*i/n+PI*.5;var q: float=r*([1.,.84,.62][layer] if layer<2 or i%2==0 else .26);pts.append(at+(x*cos(a)+y*sin(a))*q+out*(.004+.004*layer));uv.append(Vector2(cos(a),sin(a))*q)
		if layer<2:m.face(pts,uv,"paint",pale if layer==0 else team.darkened(.18))
		else:
			for i in n:m.face(PackedVector3Array([at+out*.012,pts[i],pts[(i+1)%n]]),PackedVector2Array([Vector2.ZERO,uv[i],uv[(i+1)%n]]),"paint",pale)

static func pennant(f: Frame,at: Vector3,team: Color,length:=.75,height:=.34,parent:="") -> void:
	var m:=f.part("Pennant",at,parent)
	for i in 5:
		var a:=float(i)/5.;var b:=float(i+1)/5.;var w:=func(t: float) -> Vector3:return at+Vector3(.05*sin(t*5.)*t,-.03*t*t,-length*t)
		var p: Vector3=w.call(a);var q: Vector3=w.call(b);var ha:=height*.5*(1.-a*.75);var hb:=height*.5*(1.-b*.75)
		for flip in 2:
			if flip==0:m.quad(p-Vector3.UP*ha,q-Vector3.UP*hb,q+Vector3.UP*hb,p+Vector3.UP*ha,"cloth",team)
			else:m.quad(q-Vector3.UP*hb+Vector3.RIGHT*.004,p-Vector3.UP*ha+Vector3.RIGHT*.004,p+Vector3.UP*ha+Vector3.RIGHT*.004,q+Vector3.UP*hb+Vector3.RIGHT*.004,"cloth",team.darkened(.1))

static func dye(team: int) -> Color:
	return preload("res://scripts/wardrobe_issue.gd").pigment(preload("res://scripts/match_setup.gd").tint(team))

# ------------------------------------------------------------------ the machines
static func scene(kind: String,team: int) -> PackedScene:
	var key:="%s:%d"%[kind,team]
	if not packed.has(key):
		var built:=make(kind,team);own(built,built)
		var pack:=PackedScene.new();pack.pack(built);packed[key]=pack;built.free()
	return packed[key]
static func own(node: Node,top: Node) -> void:
	for child in node.get_children():
		child.owner=top;child.scene_file_path="";own(child,top)   # horses carry their harness, so they are kept whole

static func make(kind: String,team:=0) -> Node3D:
	var root:=Node3D.new();root.name=kind.to_pascal_case();root.set_meta("war_machine",kind)
	var f:=Frame.new(root);var colour:=dye(team)
	match kind:
		"chariot":chariot(f,colour)
		"battering_ram":ram(f,colour)
		"siege_tower":tower(f,colour)
		"catapult":mangonel(f,colour)
		"bronze_catapult":thrower(f,colour,true)
		"ballista":thrower(f,colour,false)
		"field_cannon":cannon(f,colour)
		"industrial_artillery":howitzer(f,colour)
		"machinegun_team":machinegun(f,colour)
		"motorized":lorry(f,colour)
		"tank":tank(f,colour)
	root.set_meta("triangles",f.finish(moving))
	return root

static func wheels(f: Frame,list: Array,r: float,build: Callable) -> void:
	var spots: Array=[]
	for i in list.size():
		var m:=f.part("Wheel%d"%i,list[i]);m.pose=Transform3D.IDENTITY;build.call(m,signf((list[i] as Vector3).x))
		spots.append(r)
	f.root.set_meta("wheel_radius",r)

static func chariot(f: Frame,team: Color) -> void:
	var b:=f.part("Body")
	var z0:=-1.62;var z1:=-.62;var y:=.60;var w:=.62
	b.pole(Vector3(-.92,.50,-1.30),Vector3(.92,.50,-1.30),.045,.045,"timber",OAK,10)
	for x: float in [-w,w]:b.beam(Vector3(x,y-.03,z0),Vector3(x,y-.03,z1),Vector3.RIGHT,.06,.08,"timber",OAK)
	for z in [z0,z1]:b.beam(Vector3(-w,y-.03,z),Vector3(w,y-.03,z),Vector3.BACK,.07,.08,"timber",OAK)
	for i in 9:   # floor of woven straps
		var x:=-w+.07+i*(w*2.-.14)/8.;b.beam(Vector3(x,y+.012,z0),Vector3(x,y+.012,z1),Vector3.RIGHT,.118,.014,"hide",HIDE.darkened(.08*(i%2)))
	# bent rail and its posts
	var rail: Array=[Vector3(-w,y+.10,z0+.05),Vector3(-w,y+.62,z0+.22),Vector3(-w,y+.72,z1-.22),Vector3(-w+.12,y+.80,z1-.02),Vector3(0,y+.84,z1+.05),Vector3(w-.12,y+.80,z1-.02),Vector3(w,y+.72,z1-.22),Vector3(w,y+.62,z0+.22),Vector3(w,y+.10,z0+.05)]
	for i in rail.size()-1:b.pole(rail[i],rail[i+1],.024,.024,"timber",PALE,8)
	for p in [rail[1],rail[2],rail[3],rail[5],rail[6],rail[7]]:b.pole(Vector3(p.x,y,p.z),p,.019,.019,"timber",PALE,7);lashing(b,p-Vector3.UP*.03,Vector3.UP,.031,3,HIDE.darkened(.3))
	for i in range(1,rail.size()-2):   # painted hide between the posts, a bronze strip at the top
		var p: Vector3=rail[i];var q: Vector3=rail[i+1];var o:=Vector3(p.x+q.x,0,p.z+q.z-2.*(z0+z1)*.5).normalized()*.012
		var a:=Vector3(p.x,y+.02,p.z);var c:=Vector3(q.x,y+.02,q.z)
		b.quad(c+o,a+o,p+o,q+o,"hide",team.lightened(.08));b.quad(a-o,c-o,q-o,p-o,"hide",HIDE)
		b.group="detail";b.quad(c+o*1.6,a+o*1.6,a.lerp(p,.10)+o*1.6,c.lerp(q,.10)+o*1.6,"iron",BRONZE);b.quad(c.lerp(q,.86)+o*1.6,a.lerp(p,.86)+o*1.6,a.lerp(p,.95)+o*1.6,c.lerp(q,.95)+o*1.6,"iron",BRONZE);b.group="walls"
	# quiver and javelins on the side
	b.pole(Vector3(-w-.07,y+.05,-1.12),Vector3(-w-.10,y+.62,-.96),.055,.07,"hide",HIDE.darkened(.2),10)
	for i in 4:b.pole(Vector3(-w-.08+.02*(i%2),y+.35,-1.03+.015*i),Vector3(-w-.12+.03*(i%2),y+1.02+.04*i,-.84+.01*i),.008,.008,"timber",PALE,5);b.pole(Vector3(-w-.12+.03*(i%2),y+1.02+.04*i,-.84+.01*i),Vector3(-w-.125+.03*(i%2),y+1.12+.04*i,-.81+.01*i),.014,.001,"iron",BRONZE,5)
	# pole and yoke
	var pole: Array=[Vector3(0,.50,-1.30),Vector3(0,.53,-.60),Vector3(0,.86,.20),Vector3(0,1.26,1.10),Vector3(0,1.40,1.78)]
	for i in 4:b.pole(pole[i],pole[i+1],.042-.004*i,.038-.004*i,"timber",OAK,9)
	b.pole(Vector3(-.92,1.46,1.70),Vector3(.92,1.46,1.70),.034,.034,"timber",OAK,9);lashing(b,Vector3(0,1.44,1.70),Vector3.RIGHT,.048,6,HIDE.darkened(.3))
	for x: float in [-.92,.92]:b.pole(Vector3(x,1.46,1.70),Vector3(x*1.05,1.56,1.70),.030,.020,"iron",BRONZE,8)
	wheels(f,[Vector3(.86,.50,-1.30),Vector3(-.86,.50,-1.30)],.50,func(m,_s):spoked(m,.50,.052,6,PALE,BRONZE))
	for x: float in [-.56,.56]:
		var horse:=Beasts.make("horse",2 if x<0 else 5);horse.name="HorseNear" if x<0 else "HorseOff";horse.position=Vector3(x,0,1.22);f.root.add_child(horse)
		Tack.harness(horse,team)
	for x: float in [-.56,.56]:   # reins
		var r:=f.part("Reins%d"%(0 if x<0 else 1),Vector3(x*.3,1.55,-.95))
		for s: float in [-.10,.10]:rope(r,Vector3(x*.16+s*.3,1.62,-.80),Vector3(x+s,1.52,1.62),.008,.05)

static func ram(f: Frame,team: Color) -> void:
	var b:=f.part("Body")
	for x: float in [-.92,.92]:
		b.beam(Vector3(x,.46,-1.75),Vector3(x,.46,1.75),Vector3.RIGHT,.16,.18,"timber",OAK)
		for z: float in [-1.5,0.,1.5]:
			b.beam(Vector3(x,.5,z),Vector3(x*.97,1.86,z),Vector3.BACK,.13,.13,"timber",OAK)
		b.beam(Vector3(x*.97,1.90,-1.85),Vector3(x*.97,1.90,1.85),Vector3.RIGHT,.14,.14,"timber",OAK)
		for z: float in [-1.5,1.5]:b.beam(Vector3(x*.98,1.02,z*.98),Vector3(x*.97,1.80,z*.62),Vector3.BACK,.09,.09,"timber",OAK.darkened(.1))
	for z: float in [-1.62,-.5,.5,1.62]:b.beam(Vector3(-.92,.38,z),Vector3(.92,.38,z),Vector3.BACK,.13,.13,"timber",OAK.darkened(.08))
	for z: float in [-1.5,0.,1.5]:
		b.beam(Vector3(-.92,1.98,z),Vector3(.92,1.98,z),Vector3.BACK,.12,.13,"timber",OAK)
		for s: float in [-1.,1.]:b.beam(Vector3(s*1.06,1.84,z),Vector3(0,2.66,z),Vector3.BACK,.10,.11,"timber",OAK)
	b.beam(Vector3(0,2.62,-1.9),Vector3(0,2.62,1.9),Vector3.RIGHT,.13,.13,"timber",OAK)
	for z: float in [-1.05,1.05]:b.beam(Vector3(-.62,2.22,z),Vector3(.62,2.22,z),Vector3.BACK,.12,.13,"timber",OAK)
	# planked roof under wet hides, team hide along the ridge
	for s: float in [-1.,1.]:
		for i in 12:
			var z:=-1.86+i*.31;var e:=Vector3(s*1.22,1.79,0);var t:=Vector3(0,2.74,0)
			b.beam(Vector3(e.x,e.y,z+.155),Vector3(t.x,t.y,z+.155),Vector3.BACK,.30,.035,"boards",OAK.darkened(.12*(i%3)*.5))
		for i in 4:
			for k in 2:
				var za:=-1.95+i*.98-.03*k;var ya:=1.78+k*.44;var xa:=s*(1.26-k*.55);var yb:=ya+.56;var xb:=xa-s*.68;var up:=.035+.012*((i+k)%2)+.012*k
				var c:=HIDE.darkened(.10*((i*2+k)%3)) if (i+k)%3!=1 else HIDE.lightened(.10)
				var p:=[Vector3(xa,ya+up,za),Vector3(xa,ya+up,za+1.02),Vector3(xb,yb+up,za+1.00),Vector3(xb,yb+up,za+.03)]
				if s>0.:b.quad(p[1],p[0],p[3],p[2],"hide",c)
				else:b.quad(p[0],p[1],p[2],p[3],"hide",c)
				var low:=[p[0]+Vector3(s*.02,-.17,0),p[1]+Vector3(s*.02,-.13,0)]
				if k==0:
					if s>0.:b.quad(low[1],low[0],p[0],p[1],"hide",c.darkened(.12))
					else:b.quad(low[0],low[1],p[1],p[0],"hide",c.darkened(.12))
		for i in 4:
			var za:=-1.95+i*.98;var p:=[Vector3(s*.36,2.58,za),Vector3(s*.36,2.58,za+.99),Vector3(0,2.90,za+.99),Vector3(0,2.90,za)]
			if s>0.:b.quad(p[1],p[0],p[3],p[2],"hide",team)
			else:b.quad(p[0],p[1],p[2],p[3],"hide",team)
	b.group="detail"
	for s: float in [-1.,1.]:
		for i in 13:b.pole(Vector3(s*.34,2.59,-1.9+i*.316),Vector3(s*.35,2.625,-1.9+i*.316),.018,.010,"iron",BRONZE,6)
		for z: float in [-1.5,0.,1.5]:lashing(b,Vector3(s*.90,1.78,z),Vector3.UP,.095,5)
	b.group="walls"
	wheels(f,[Vector3(.72,.40,1.1),Vector3(-.72,.40,1.1),Vector3(.72,.40,-1.1),Vector3(-.72,.40,-1.1)],.40,func(m,_s):plank_wheel(m,.40,.10,DARK,IRON))
	for z: float in [-1.1,1.1]:b.pole(Vector3(-.86,.40,z),Vector3(.86,.40,z),.05,.05,"timber",DARK,8)
	# the beam, hung from the roof
	var r:=f.part("Ram",Vector3(0,2.2,0))
	r.pole(Vector3(0,1.12,-1.7),Vector3(0,1.12,2.05),.15,.17,"bark",Color(.62,.53,.44),12)
	for z: float in [-1.45,-1.05,-.3,.5,1.05,1.75]:r.pole(Vector3(0,1.12,z-.035),Vector3(0,1.12,z+.035),.182,.182,"iron",IRON,14)
	r.pole(Vector3(0,1.12,2.0),Vector3(0,1.12,2.26),.20,.17,"iron",IRON.lightened(.05),12);r.pole(Vector3(0,1.12,2.26),Vector3(0,1.10,2.42),.17,.08,"iron",IRON.lightened(.10),12)
	for s: float in [-1.,1.]:   # curled horns
		var last:=Vector3(s*.10,1.26,2.14)
		for i in 9:
			var a:=.35+i*.52;var p:=Vector3(s*(.17+.014*i),1.13+.17*cos(a)*(1.-i*.05),2.10-.15*sin(a)*(1.-i*.05));r.pole(last,p,.050-.0042*i,.046-.0042*i,"iron",BRONZE.darkened(.15),8,false);last=p
	for z: float in [-1.05,1.05]:
		for s: float in [-1.,1.]:rope(r,Vector3(s*.06,2.2,z),Vector3(s*.16,1.12,z),.020)
		lashing(r,Vector3(0,1.12,z),Vector3.BACK,.190,6)
	for z: float in [-.25,.92]:rope(r,Vector3(-.16,1.17,z),Vector3(-.34,1.10,z-.02),.016)

static func tower(f: Frame,team: Color) -> void:
	var b:=f.part("Body");var levels:=[.55,2.05,3.45,4.75]
	var half:=func(y: float) -> Vector2:return Vector2(lerpf(1.18,.92,(y-.4)/4.4),lerpf(1.12,.90,(y-.4)/4.4))
	var corner:=func(y: float,sx: float,sz: float) -> Vector3:var h: Vector2=half.call(y);return Vector3(h.x*sx,y,h.y*sz)
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:b.beam(corner.call(.30,sx,sz),corner.call(5.75 if sz>0 else 5.55,sx,sz),Vector3.RIGHT,.16,.16,"timber",OAK)
	for i in 4:
		var y: float=levels[i]
		for s: float in [-1.,1.]:
			b.beam(corner.call(y,-1.06,s),corner.call(y,1.06,s),Vector3.UP,.16,.13,"timber",OAK);b.beam(corner.call(y,s,-1.06),corner.call(y,s,1.06),Vector3.UP,.16,.13,"timber",OAK)
		if i<3:   # braces show on the sides and at the back
			for s: float in [-1.,1.]:
				b.beam(corner.call(y+.05,s,-.96),corner.call(levels[i+1]-.05,s,.96),Vector3.UP,.10,.08,"timber",OAK.darkened(.12))
			b.beam(corner.call(y+.05,-.96,-1.),corner.call(levels[i+1]-.05,.0,-1.),Vector3.UP,.09,.07,"timber",OAK.darkened(.12))
		var h: Vector2=half.call(y)
		for k in 8:   # floors
			var z:=-h.y+.05+k*(h.y*2.-.1)/8.;b.beam(Vector3(-h.x,y+.09,z+.13),Vector3(h.x,y+.09,z+.13),Vector3.BACK,.25,.035,"boards",OAK.darkened(.05*(k%3)))
	# front and sides: planks, then raw hides hung like scales against fire
	var skin:=func(sx: float,y0: float,y1: float,mat: String,c: Color,off: float,u0: float,u1: float) -> void:
		# sx 0: front, ±1: sides; u runs along the wall -1..1
		var p:=func(u: float,y: float) -> Vector3:
			var h: Vector2=half.call(y);return Vector3(u*h.x,y,h.y+off) if sx==0. else Vector3(sx*(h.x+off),y,-sx*u*h.y)
		b.quad(p.call(u0,y0),p.call(u1,y0),p.call(u1,y1),p.call(u0,y1),mat,c)
	for i in 10:skin.call(0.,.42,levels[2]-.02,"boards",OAK.darkened(.04*(i%4)),.085,-1.+i*.2,-.985+(i+1)*.2-.02)
	for sx: float in [-1.,1.]:
		for i in 9:skin.call(sx,.42,levels[3]+.7,"boards",OAK.darkened(.04*((i*2)%5)),.085,-1.+i*.222,-1.+(i+1)*.222-.012)
	for row in 6:
		var y:=.62+row*.68
		for sx: float in [0.,-1.,1.]:
			var n:=3
			for i in n:
				if sx==0. and row>=4:continue
				var u:=-1.03+i*.69-(.12 if row%2==1 else 0.);var c:=HIDE.darkened(.09*((row+i*2)%4))
				if (row*3+i)%7==2:c=HIDE.lightened(.14)
				if row==3 and i==1:c=team
				skin.call(sx,y,y+.80,"hide",c,.125-.004*row+.006*(i%2),maxf(-1.05,u),minf(1.05,u+.74))
	b.group="detail"
	for row in 6:
		for i in 7:
			var y:=.62+row*.68+.74;var h: Vector2=half.call(y)
			for sx: float in [-1.,1.]:bolt(b,Vector3(sx*(h.x+.125),y,-h.y+.12+i*(h.y*2.-.24)/6.),Vector3(sx,0,0),.02)
			if row<4:bolt(b,Vector3(-h.x+.12+i*(h.x*2.-.24)/6.,y,h.y+.125),Vector3.BACK,.02)
	b.group="walls"
	# parapet on the fighting top
	var top: Vector2=half.call(4.9)
	for i in 5:
		for s: float in [-1.,1.]:b.box(Vector3(s*(top.x+.09),5.28,-top.y+.18+i*(top.y*2.-.36)/4.),Vector3(.07,.95 if i%2==0 else .60,.40),"boards",OAK.darkened(.05*i))
	for x: float in [-.74,.74]:b.box(Vector3(x,5.20,top.y+.06),Vector3(.36,.80,.07),"boards",OAK)
	for sx: float in [-1.,1.]:   # painted shields on the parapet
		sideways(b,Vector3(sx*(top.x+.15),5.18,.0),func():b.turned(Vector3.ZERO,[[.0,-.02],[.25,-.012],[.27,.0],[.25,.012],[.0,.02]],"paint",team,18);b.turned(Vector3.ZERO,[[.0,-.075],[.05,-.06],[.075,-.015],[.075,.015],[.05,.06],[.0,.075]],"iron",STEEL,12))
	# ladders at the back
	for i in 3:
		var a:=Vector3(-.35+.55*(i%2),levels[i]+.10,-.62);var c:=Vector3(a.x,levels[i+1]+.55,-.80+.10*i)
		for s: float in [-.18,.18]:b.pole(a+Vector3.RIGHT*s,c+Vector3.RIGHT*s,.028,.024,"timber",PALE,7)
		for k in 6:b.pole(a.lerp(c,(k+.5)/6.)-Vector3.RIGHT*.2,a.lerp(c,(k+.5)/6.)+Vector3.RIGHT*.2,.017,.017,"timber",PALE,6)
	b.beam(Vector3(-.95,1.04,-1.30),Vector3(.95,1.04,-1.30),Vector3.UP,.09,.09,"timber",PALE)   # push bar
	for x: float in [-.8,.8]:b.beam(Vector3(x,1.04,-1.32),Vector3(x,.98,-.98),Vector3.UP,.08,.08,"timber",OAK)
	b.pole(Vector3(.80,4.8,-.72),Vector3(.80,7.05,-.74),.035,.024,"timber",PALE,8);b.pole(Vector3(.80,7.05,-.74),Vector3(.80,7.20,-.74),.035,.004,"iron",BRONZE,8)
	pennant(f,Vector3(.80,6.80,-.76),team,1.15,.48)
	wheels(f,[Vector3(1.02,.46,.78),Vector3(-1.02,.46,.78),Vector3(1.02,.46,-.78),Vector3(-1.02,.46,-.78)],.46,func(m,_s):plank_wheel(m,.46,.13,DARK,IRON))
	for z: float in [-.78,.78]:b.pole(Vector3(-1.2,.46,z),Vector3(1.2,.46,z),.06,.06,"timber",DARK,8)
	# the bridge: planks hinged at the third floor
	var hinge:=Vector3(0,levels[2]+.12,(half.call(levels[2]) as Vector2).y+.14)
	var d:=f.part("Bridge",hinge)
	for i in 6:d.beam(hinge+Vector3(-.70+i*.28,0,0),hinge+Vector3(-.70+i*.28,1.62,0),Vector3.RIGHT,.262,.06,"boards",OAK.darkened(.05*(i%3)))
	for y: float in [.18,.85,1.50]:d.beam(hinge+Vector3(-.85,y,.05),hinge+Vector3(.85,y,.05),Vector3.UP,.10,.06,"timber",OAK.darkened(.1))
	for x: float in [-.6,0.,.6]:d.pole(hinge+Vector3(x,1.60,0),hinge+Vector3(x,1.84,-.10),.028,.006,"iron",IRON,7)
	for s: float in [-1.,1.]:
		var c:=f.part("Chain%d"%(0 if s<0 else 1),Vector3(s*.80,levels[3]+.05,1.02));rope(c,Vector3(s*.80,levels[3]+.05,1.02),Vector3(s*.80,levels[3]+.05,2.02),.018)

static func mangonel(f: Frame,team: Color) -> void:
	var b:=f.part("Body")
	for x: float in [-.62,.62]:
		b.beam(Vector3(x,.56,-1.75),Vector3(x,.56,1.35),Vector3.RIGHT,.18,.24,"timber",OAK)
		b.beam(Vector3(x,.66,.52),Vector3(x,2.12,.40),Vector3.BACK,.17,.17,"timber",OAK)
		b.beam(Vector3(x,.72,1.26),Vector3(x,1.86,.50),Vector3.RIGHT,.13,.13,"timber",OAK.darkened(.08));b.beam(Vector3(x,.72,-.52),Vector3(x,1.66,.34),Vector3.RIGHT,.12,.12,"timber",OAK.darkened(.08))
		b.box(Vector3(x*1.17,.60,.02),Vector3(.05,.40,.52),"iron",IRON)   # washer plate of the skein
		sideways(b,Vector3(x*1.24,.62,.02),func():b.turned(Vector3.ZERO,[[.0,-.05],[.17,-.05],[.19,.0],[.17,.05],[.0,.05]],"iron",BRONZE,16))
		for i in 6:
			var a:=TAU*i/6.;bolt(b,Vector3(x*1.24+signf(x)*.05,.62+.13*sin(a),.02+.13*cos(a)),Vector3(signf(x),0,0),.017,BRONZE)
		b.beam(Vector3(x,.72,-1.42),Vector3(x,.98,-1.42),Vector3.BACK,.20,.13,"timber",OAK)
	for z: float in [-1.6,-.75,1.22]:b.beam(Vector3(-.80,.56,z),Vector3(.80,.56,z),Vector3.UP,.18,.16,"timber",OAK.darkened(.05))
	b.beam(Vector3(-.84,2.10,.42),Vector3(.84,2.10,.42),Vector3.UP,.20,.20,"timber",OAK)
	b.pole(Vector3(-.34,2.10,.26),Vector3(.34,2.10,.26),.155,.155,"hide",team,14)   # padded stop
	for x: float in [-.30,-.1,.1,.30]:lashing(b,Vector3(x,2.10,.27),Vector3.RIGHT,.162,2)
	for i in 9:b.pole(Vector3(-.60,.62+.085*cos(i*.7),.02+.085*sin(i*.7)),Vector3(.60,.62+.085*cos(i*.7+1.6),.02+.085*sin(i*.7+1.6)),.034,.034,"cloth",ROPE.darkened(.05*(i%3)),7,false)
	# stones ready on the frame
	for i in 4:stone(b,Vector3(-.34+.30*(i%3),.78+(.20 if i==3 else 0.),1.02+.05*(i%2)),.135)
	b.beam(Vector3(-.60,.68,1.02),Vector3(.60,.68,1.02),Vector3.BACK,.46,.04,"boards",OAK)
	b.group="detail"
	for x: float in [-.62,.62]:
		for z: float in [-1.6,-.75,.52,1.22]:bolt(b,Vector3(x+signf(x)*.09,.56,z),Vector3(signf(x),0,0),.026)
		lashing(b,Vector3(x,1.95,.42),Vector3.UP,.135,5)
	b.group="walls"
	wheels(f,[Vector3(.86,.38,.95),Vector3(-.86,.38,.95),Vector3(.86,.38,-1.15),Vector3(-.86,.38,-1.15)],.38,func(m,_s):plank_wheel(m,.38,.11,DARK,IRON))
	for z: float in [-1.15,.95]:b.pole(Vector3(-.98,.38,z),Vector3(.98,.38,z),.05,.05,"timber",DARK,8)
	# arm: built upright, turned back when cocked
	var p:=Vector3(0,.62,.02);var a:=f.part("Arm",p)
	a.beam(p-Vector3.UP*.16,p+Vector3.UP*1.0,Vector3.RIGHT,.17,.15,"timber",PALE);a.beam(p+Vector3.UP*1.0,p+Vector3.UP*1.74,Vector3.RIGHT,.14,.12,"timber",PALE)
	for y: float in [.32,.72,1.12,1.5]:lashing(a,p+Vector3.UP*y,Vector3.UP,.112,5)
	a.pose=a.pose*Transform3D(Basis(Vector3.RIGHT,PI*.5),p+Vector3(0,1.86,.02));a.turned(Vector3(0,-.06,0),[[.0,.0],[.12,.01],[.21,.07],[.245,.17],[.225,.17],[.19,.09],[.11,.045],[.0,.035]],"iron",IRON.lightened(.06),18);a.pose=Transform3D(Basis.IDENTITY,-p)
	var s:=f.part("Stone",p+Vector3(0,1.86,.17),"Arm");stone(s,p+Vector3(0,1.86,.17),.165)
	windlass(f,Vector3(0,.98,-1.42),.72)
	f.part("Rope",Vector3(0,.98,-1.42)).pole(Vector3(0,.98,-1.42),Vector3(0,.98,-.42),.018,.018,"cloth",ROPE,6,false)

static func windlass(f: Frame,at: Vector3,half: float) -> void:
	var w:=f.part("Winch",at)
	w.pole(at-Vector3.RIGHT*half*.98,at+Vector3.RIGHT*half*.98,.075,.075,"timber",DARK,10)
	for i in 7:w.pole(at+Vector3.RIGHT*(-.15+i*.045),at+Vector3.RIGHT*(-.11+i*.045),.098,.098,"cloth",ROPE.darkened(.06*(i%2)),9,false)
	for s: float in [-1.,1.]:
		for i in 4:
			var d:=Vector3(0,cos(i*PI*.5),sin(i*PI*.5));w.pole(at+Vector3.RIGHT*s*half*.80,at+Vector3.RIGHT*s*half*.80+d*.44,.024,.018,"timber",PALE,7)
		w.pole(at+Vector3.RIGHT*s*(half*.98-.03),at+Vector3.RIGHT*s*half,.092,.092,"iron",IRON,12)

static func stone(m: Builder,at: Vector3,r: float) -> void:
	var rows:=[];for i in 7:var a:=PI*i/6.;rows.append([maxf(0.,sin(a))*r*(1.+.06*sin(i*2.3)),-cos(a)*r])
	m.turned(at,rows,"rubble",Color(.78,.76,.72),12)

## Two arms in sinew springs. The larger one throws stones and rolls; the smaller one shoots bolts from a tower.
static func thrower(f: Frame,team: Color,rolls: bool) -> void:
	var b:=f.part("Body");var metal:=BRONZE if rolls else IRON;var y:=1.30 if rolls else 1.42
	if rolls:
		for x: float in [-.52,.52]:b.beam(Vector3(x,.48,-1.45),Vector3(x,.48,1.10),Vector3.RIGHT,.14,.17,"timber",OAK);b.beam(Vector3(x,.52,.80),Vector3(x*.55,y-.10,.32),Vector3.RIGHT,.12,.12,"timber",OAK);b.beam(Vector3(x,.52,-.55),Vector3(x*.55,y-.16,.20),Vector3.RIGHT,.11,.11,"timber",OAK.darkened(.08))
		for z: float in [-1.30,-.1,.95]:b.beam(Vector3(-.62,.48,z),Vector3(.62,.48,z),Vector3.UP,.14,.13,"timber",OAK.darkened(.05))
		for i in 3:stone(b,Vector3(-.25+.25*i,.66,.95),.095)
		wheels(f,[Vector3(.74,.32,.78),Vector3(-.74,.32,.78),Vector3(.74,.32,-1.02),Vector3(-.74,.32,-1.02)],.32,func(m,_s):plank_wheel(m,.32,.09,DARK,BRONZE))
		for z: float in [-1.02,.78]:b.pole(Vector3(-.84,.32,z),Vector3(.84,.32,z),.045,.045,"timber",DARK,8)
	else:   # three feet and a turning head on a boarded deck
		b.box(Vector3(0,.61,0),Vector3(2.3,.08,2.3),"boards",OAK,0.,true)
		for x: float in [-1.,1.]:b.box(Vector3(x,.32,0),Vector3(.22,.60,2.2),"timber",OAK.darkened(.1))
		b.pole(Vector3(0,.62,.05),Vector3(0,y-.10,.05),.085,.075,"timber",OAK,10)
		for i in 3:
			var a:=TAU*i/3.+PI*.5;b.pole(Vector3(cos(a)*.62,.65,.05+sin(a)*.62),Vector3(0,y-.32,.05),.042,.038,"timber",OAK.darkened(.08),8)
	var t:=f.part("Head",Vector3(0,y,.12));var c:=Vector3(0,y,.12)
	# stock, slider groove and the spring frame
	t.beam(c+Vector3(0,0,-1.42),c+Vector3(0,0,.62),Vector3.RIGHT,.16,.15,"timber",OAK)
	for x: float in [-.055,.055]:t.beam(c+Vector3(x,.095,-1.40),c+Vector3(x,.095,.72),Vector3.RIGHT,.035,.05,"timber",PALE)
	for yy: float in [-.30,.42]:t.beam(c+Vector3(-.62,yy,.34),c+Vector3(.62,yy,.34),Vector3.UP,.09,.24,"timber",OAK)
	for x: float in [-.60,-.24,.24,.60]:t.beam(c+Vector3(x,-.28,.34),c+Vector3(x,.40,.34),Vector3.RIGHT,.07,.22,"timber",OAK.darkened(.05))
	for x: float in [-.42,.42]:
		for i in 7:t.pole(c+Vector3(x+.052*cos(i*.9),-.36,.34+.052*sin(i*.9)),c+Vector3(x+.052*cos(i*.9+1.2),.48,.34+.052*sin(i*.9+1.2)),.021,.021,"cloth",ROPE.lightened(.12-.05*(i%3)),6,false)
		for yy: float in [-.40,.46]:t.turned(c+Vector3(x,yy,.34),[[.0,-.0],[.115,.0],[.125,.03],[.10,.06],[.085,.085],[.0,.085]],"iron",metal,16)
		t.box(c+Vector3(x,.06,.475),Vector3(.30,.56,.025),"iron",metal.darkened(.12))
	t.quad(c+Vector3(-.12,-.20,.47),c+Vector3(.12,-.20,.47),c+Vector3(.12,.34,.47),c+Vector3(-.12,.34,.47),"paint",team)
	t.pole(c+Vector3(-.42,-.02,-1.25),c+Vector3(.42,-.02,-1.25),.045,.045,"timber",DARK,9)
	for s: float in [-1.,1.]:
		var pivot:=c+Vector3(s*.42,.06,.34);var arm:=f.part("ArmL" if s<0 else "ArmR",pivot,"Head")
		arm.pole(pivot-Vector3(s*.10,0,0),pivot+Vector3(s*.74,0,0),.046,.028,"timber",PALE,9);arm.pole(pivot+Vector3(s*.72,0,0),pivot+Vector3(s*.79,0,0),.036,.036,"iron",metal,9);lashing(arm,pivot+Vector3(s*.30,0,0),Vector3.RIGHT,.045,4)
		var w:=f.part("Crank%d"%(0 if s<0 else 1),c+Vector3(s*.42,-.02,-1.25),"Head")
		for i in 4:
			var d:=Vector3(0,cos(i*PI*.5),sin(i*PI*.5));w.pole(c+Vector3(s*.42,-.02,-1.25),c+Vector3(s*.42,-.02,-1.25)+d*.36,.020,.015,"timber",PALE,6)
		f.part("String%d"%(0 if s<0 else 1),c,"Head").pole(c,c+Vector3.BACK,.011,.011,"cloth",ROPE.lightened(.2),6,false)
	var sl:=f.part("Slider",c+Vector3(0,.10,.30),"Head");var at:=c+Vector3(0,.10,.30)
	sl.beam(at+Vector3(0,.0,-.55),at+Vector3(0,.0,.30),Vector3.RIGHT,.07,.05,"timber",PALE);sl.box(at+Vector3(0,.045,-.06),Vector3(.05,.05,.10),"iron",metal)
	if rolls:stone(f.part("Stone",at+Vector3(0,.12,.05),"Slider"),at+Vector3(0,.12,.05),.095)
	else:
		var q:=f.part("Stone",at,"Slider");q.pole(at+Vector3(0,.05,-.05),at+Vector3(0,.05,1.15),.021,.021,"timber",PALE,8);q.pole(at+Vector3(0,.05,1.15),at+Vector3(0,.05,1.42),.045,.002,"iron",STEEL,4)
		for i in 3:var a:=TAU*i/3.+PI*.5;q.quad(at+Vector3(0,.05,-.02),at+Vector3(cos(a)*.08,.05+sin(a)*.08,-.02),at+Vector3(cos(a)*.06,.05+sin(a)*.06,.24),at+Vector3(0,.05,.30),"paint",team);q.quad(at+Vector3(0,.05,.30),at+Vector3(cos(a)*.06,.05+sin(a)*.06,.24),at+Vector3(cos(a)*.08,.05+sin(a)*.08,-.02),at+Vector3(0,.05,-.02),"paint",team)

static func barrel(m: Builder,at: Vector3,tilt: float,rows: Array,color: Color,bore: float) -> void:
	forward(m,at,tilt,func():
		m.turned(Vector3.ZERO,rows,"iron",color,22);var last: Array=rows[-1]
		m.turned(Vector3.ZERO,[[float(last[0]),float(last[1])],[bore,float(last[1])],[bore,float(last[1])-.25],[.0,float(last[1])-.25]],"iron",color.darkened(.75),18))

static func cannon(f: Frame,team: Color) -> void:
	var g:=f.part("Gun",Vector3.ZERO);var paint:=team.lerp(Color(.42,.36,.26),.45)
	for s: float in [-1.,1.]:   # stepped cheeks running back into the trail
		plate(g,[[.36,.62],[.42,.98],[.18,1.06],[-.02,.96],[-.40,.88],[-.92,.62],[-1.95,.12],[-2.02,.0],[-1.72,.0],[-.60,.46]],s*.21-.045,s*.21+.045,"boards",paint)
	for z: float in [-.30,-.90,-1.50]:g.box(Vector3(0,.52-.40*maxf(0.,(-z-.6)/1.2),z),Vector3(.34,.13,.12),"timber",OAK)
	g.box(Vector3(0,.06,-1.92),Vector3(.44,.10,.26),"iron",IRON)
	for s: float in [-1.,1.]:
		g.beam(Vector3(s*.268,.98,.33),Vector3(s*.268,1.075,.05),Vector3.UP,.07,.02,"iron",IRON);sideways(g,Vector3(s*.26,1.04,.17),func():g.turned(Vector3.ZERO,[[.0,-.03],[.085,-.03],[.085,.03],[.0,.03]],"iron",IRON,14))
	g.pole(Vector3(-.80,.66,.20),Vector3(.80,.66,.20),.06,.06,"iron",IRON,10);g.box(Vector3(0,.66,.20),Vector3(1.1,.13,.15),"timber",OAK)
	for s: float in [-1.,1.]:g.box(Vector3(s*.50,.80,.10),Vector3(.30,.18,.46),"boards",paint.darkened(.1))   # shot boxes on the axle
	barrel(g,Vector3(0,1.09,-.62),.05,[[.0,-.16],[.035,-.15],[.055,-.11],[.04,-.07],[.05,-.05],[.13,-.03],[.155,.0],[.155,.05],[.14,.06],[.145,.40],[.155,.41],[.155,.45],[.135,.46],[.125,.95],[.137,.96],[.137,1.0],[.118,1.01],[.10,1.62],[.112,1.63],[.112,1.67],[.10,1.68],[.125,1.80],[.128,1.86],[.115,1.88]],BRONZE.darkened(.06),.062)
	g.pole(Vector3(-.23,1.09,.17),Vector3(.23,1.09,.17),.055,.055,"iron",BRONZE.darkened(.1),12)
	for z: float in [.0,.34]:   # dolphins
		g.pole(Vector3(-.05,1.24,z-.06),Vector3(-.05,1.29,z),.015,.015,"iron",BRONZE,6);g.pole(Vector3(.05,1.24,z-.06),Vector3(.05,1.29,z),.015,.015,"iron",BRONZE,6);g.pole(Vector3(-.05,1.29,z),Vector3(.05,1.29,z),.015,.015,"iron",BRONZE,6)
	g.box(Vector3(0,.92,-.52),Vector3(.18,.07,.30),"timber",PALE)
	g.group="detail"
	for s: float in [-1.,1.]:
		for z: float in [-1.4,-.9,-.5,.0,.30]:bolt(g,Vector3(s*.255,.74+.22*clampf((z+1.0)/1.2,-1.,1.) if z>-.6 else .62+.44*(z+.9),z),Vector3(s,0,0),.024)
	# rammer, sponge and bucket
	g.pole(Vector3(-.29,.60,-1.10),Vector3(-.29,.86,.72),.014,.014,"timber",PALE,7);g.pole(Vector3(-.29,.86,.72),Vector3(-.29,.885,.88),.048,.048,"timber",DARK,10)
	g.pole(Vector3(.29,.60,-1.10),Vector3(.29,.86,.72),.014,.014,"timber",PALE,7);g.pole(Vector3(.29,.86,.72),Vector3(.29,.885,.90),.052,.052,"hide",Color(.85,.80,.70),10)
	g.group="walls"
	g.turned(Vector3(0,.28,.42),[[.0,.0],[.09,.0],[.115,.22],[.105,.22],[.085,.03],[.0,.03]],"timber",DARK,12)
	wheels(f,[Vector3(.70,.66,.20),Vector3(-.70,.66,.20)],.66,func(m,_s):spoked(m,.66,.072,12,paint.lightened(.05),IRON,32))
	pile(f,Vector3(.98,0,-1.75))
	f.part("Muzzle",Vector3(0,1.19,1.30))

static func pile(f: Frame,at: Vector3) -> void:   # shot beside the gun
	var m:=f.part("Shot",at);m.group="detail"
	for i in 9:
		var row:=Vector3((i%3-1)*.135,.066,((i/3)%3-1)*.135) if i<9 else Vector3.ZERO;ball(m,at+row,.066)
	for i in 4:ball(m,at+Vector3((i%2-.5)*.135,.160,((i/2)%2-.5)*.135),.066)
	ball(m,at+Vector3(0,.255,0),.066);m.group="walls"
static func ball(m: Builder,at: Vector3,r: float) -> void:
	var rows:=[];for i in 6:var a:=PI*i/5.;rows.append([maxf(0.,sin(a))*r,-cos(a)*r])
	m.turned(at,rows,"iron",IRON.darkened(.25),10)

static func howitzer(f: Frame,team: Color) -> void:
	var g:=f.part("Gun");var paint:=Color(.35,.40,.38).lerp(team,.22)
	for s: float in [-1.,1.]:plate(g,[[.30,.58],[.30,.86],[-.25,.88],[-1.10,.52],[-2.20,.14],[-2.30,.0],[-2.02,.0],[-.90,.34],[-.10,.56]],s*(.19)-.02,s*.19+.02,"paint",paint)
	for z: float in [-.5,-1.1,-1.7]:g.box(Vector3(0,.50+.26*(z+.5),z),Vector3(.38,.10,.05),"paint",paint.darkened(.1))
	plate(g,[[-2.18,.12],[-2.34,-.10],[-2.40,.0],[-2.24,.20]],-.26,.26,"iron",IRON);g.pole(Vector3(-.80,.64,.10),Vector3(.80,.64,.10),.065,.065,"iron",IRON,12)
	# shield: three plates leaning back, a slot for the barrel
	for q in [[-.78,-.20],[.20,.78]]:
		var a:=Vector3(q[0],.52,.34);var c:=Vector3(q[1],.52,.34);var up:=Vector3(0,.98,-.16);g.quad(a,c,c+up,a+up,"paint",paint);g.quad(c-Vector3.BACK*.012,a-Vector3.BACK*.012,a+up-Vector3.BACK*.012,c+up-Vector3.BACK*.012,"paint",paint.darkened(.15))
		var top:=Vector3(0,.20,-.16);g.quad(a+up,c+up,c+up+top,a+up+top,"paint",paint.lightened(.03));g.quad(c+up-Vector3.BACK*.012,a+up-Vector3.BACK*.012,a+up+top-Vector3.BACK*.012,c+up+top-Vector3.BACK*.012,"paint",paint.darkened(.15))
	g.quad(Vector3(-.20,1.32,.21),Vector3(.20,1.32,.21),Vector3(.20,1.50,.18),Vector3(-.20,1.50,.18),"paint",paint)
	badge(g,Vector3(.49,1.18,.236),Vector3(0,.16,.98),.15,team)
	g.group="detail"
	for x: float in [-.72,-.48,-.26,.26,.48,.72]:
		for y: float in [.58,.95,1.42]:bolt(g,Vector3(x,y,.352-.163*(y-.52)),Vector3.BACK,.016,paint.lightened(.2))
	g.group="walls"
	g.box(Vector3(0,.86,-.02),Vector3(.30,.24,.62),"paint",paint);g.pole(Vector3(.24,1.0,-.42),Vector3(.24,1.0,-.36),.10,.10,"iron",STEEL,14)   # cradle and hand wheel
	g.pole(Vector3(-.23,1.18,-.36),Vector3(-.23,1.26,-.12),.022,.022,"iron",IRON,8);g.pole(Vector3(-.23,1.24,-.14),Vector3(-.23,1.24,.02),.030,.030,"iron",IRON,9)   # sight
	forward(g,Vector3(0,.98,-.30),.10,func():g.turned(Vector3.ZERO,[[.0,.0],[.075,.0],[.075,1.18],[.06,1.20],[.0,1.20]],"iron",STEEL,14))
	var r:=f.part("Barrel",Vector3(0,1.14,-.45),"Gun")
	barrel(r,Vector3(0,1.14,-.45),.10,[[.0,-.20],[.12,-.20],[.13,-.18],[.13,.24],[.105,.26],[.10,.90],[.080,.92],[.068,1.95],[.085,1.97],[.088,2.10],[.075,2.12]],STEEL.darkened(.12),.045)
	r.box(Vector3(0,1.12,-.60),Vector3(.24,.24,.20),"iron",STEEL.darkened(.2));r.pole(Vector3(.13,1.14,-.60),Vector3(.24,1.24,-.62),.014,.014,"iron",STEEL,7);r.pole(Vector3(.24,1.24,-.62),Vector3(.24,1.24,-.62)+Vector3(.03,.03,0),.026,.026,"timber",DARK,8)
	wheels(f,[Vector3(.92,.62,.10),Vector3(-.92,.62,.10)],.62,func(m,_s):spoked(m,.62,.085,12,paint.lightened(.04),IRON,32))
	var c:=f.part("Shot",Vector3(1.0,0,-1.9));c.box(Vector3(1.0,.15,-1.9),Vector3(.62,.30,.40),"boards",OLIVE.lightened(.1));c.group="detail"
	for i in 4:
		var at:=Vector3(.80+i*.135,.30,-1.9);c.turned(at,[[.045,.0],[.045,.18],[.040,.19],[.040,.24],[.022,.33],[.0,.36]],"iron",BRONZE if i%2==0 else STEEL,10)
	c.group="walls";f.part("Muzzle",Vector3(0,1.36,1.70))

static func machinegun(f: Frame,team: Color) -> void:
	var b:=f.part("Body");var paint:=OLIVE.lerp(team,.18)
	for s: float in [-1.,1.]:b.pole(Vector3(0,.60,.05),Vector3(s*.48,.03,.52),.026,.022,"iron",paint,9);b.box(Vector3(s*.48,.02,.54),Vector3(.10,.03,.14),"iron",paint)
	b.pole(Vector3(0,.60,-.02),Vector3(0,.04,-.86),.030,.026,"iron",paint,9);b.box(Vector3(0,.03,-.88),Vector3(.24,.03,.10),"iron",paint);b.pole(Vector3(0,.30,-.42),Vector3(0,.36,-.42),.15,.15,"hide",HIDE.darkened(.2),16)
	b.turned(Vector3(0,.58,0),[[.0,.0],[.075,.0],[.085,.03],[.06,.06],[.05,.12],[.0,.12]],"iron",paint.darkened(.1),14)
	for i in 2:
		var x:=-.40-.0*i;var z:=.10+.34*i;b.box(Vector3(x,.115,z),Vector3(.16,.23,.30),"paint",OLIVE);badge(b,Vector3(x-.081,.125,z),Vector3.LEFT,.06,team)
	var g:=f.part("Gun",Vector3(0,.78,.0));var y:=.80
	forward(g,Vector3(0,y,.12),0.,func():
		g.turned(Vector3.ZERO,[[.0,.0],[.066,.0],[.070,.01],[.070,.55],[.066,.57],[.030,.575],[.024,.70],[.038,.71],[.034,.79],[.0,.79]],"iron",paint.darkened(.12),18)
		for i in 6:g.turned(Vector3(0,.05+i*.09,0),[[.070,.0],[.0745,.008],[.0745,.020],[.070,.028]],"iron",paint,18))
	g.box(Vector3(0,y-.02,-.14),Vector3(.125,.20,.52),"iron",IRON.lightened(.03));g.box(Vector3(0,y+.095,-.16),Vector3(.10,.03,.40),"iron",IRON.lightened(.1));g.pole(Vector3(0,y-.10,.02),Vector3(0,.70,.0),.045,.05,"iron",IRON,10)
	for s: float in [-.075,.075]:g.pole(Vector3(s,y-.10,-.47),Vector3(s,y+.06,-.47),.019,.019,"timber",DARK,9)
	for q: float in [-.10,.06]:g.pole(Vector3(-.075,y+q,-.47),Vector3(.075,y+q,-.47),.010,.010,"iron",IRON,6);g.pole(Vector3(0,y+q,-.40),Vector3(0,y+q,-.47),.010,.010,"iron",IRON,6)
	g.pole(Vector3(0,y+.10,-.08),Vector3(0,y+.20,-.08),.007,.007,"iron",IRON,6);g.quad(Vector3(-.03,y+.16,-.08),Vector3(.03,y+.16,-.08),Vector3(.03,y+.23,-.08),Vector3(-.03,y+.23,-.08),"iron",IRON)
	for s: float in [-1.,1.]:   # small shield
		var a:=Vector3(minf(s*.08,s*.40),.62,.16);var c:=Vector3(maxf(s*.08,s*.40),.62,.16);var up:=Vector3(0,.52,-.05);g.quad(a,c,c+up,a+up,"paint",paint);g.quad(c-Vector3.BACK*.01,a-Vector3.BACK*.01,a+up-Vector3.BACK*.01,c+up-Vector3.BACK*.01,"paint",paint.darkened(.2))
	g.quad(Vector3(-.08,.92,.135),Vector3(.08,.92,.135),Vector3(.08,1.14,.11),Vector3(-.08,1.14,.11),"paint",paint);badge(g,Vector3(.24,.95,.130),Vector3(0,.1,1.),.09,team)
	var t:=f.part("Belt",Vector3(-.06,y,-.06));var last:=Vector3(-.06,y,-.06)   # brass cartridges in cloth
	for i in 15:
		var u:=(i+1)/15.;var p:=Vector3(-.06-.34*u,y+.03*sin(u*PI)-(y-.27)*u*u,-.06+.17*u);var d:=(p-last).normalized()
		t.beam(last,p,Vector3.BACK,.055,.006,"cloth",Color(.62,.57,.42));t.pole((last+p)*.5-Vector3.BACK*.035,(last+p)*.5+Vector3.BACK*.030,.0065,.0065,"iron",BRONZE,6);t.pole((last+p)*.5+Vector3.BACK*.030,(last+p)*.5+Vector3.BACK*.050,.0050,.001,"iron",Color(.60,.36,.22),6);last=p
	f.part("Muzzle",Vector3(0,y,.95))

static func tyre(m: Builder,r: float,width: float,rim: Color,side: float) -> void:
	sideways(m,Vector3.ZERO,func():
		var h:=width*.5
		m.turned(Vector3.ZERO,[[r*.60,-h*.8],[r*.72,-h],[r*.93,-h*.92],[r,-h*.62],[r,h*.62],[r*.93,h*.92],[r*.72,h],[r*.60,h*.8]],"paint",RUBBER,30)
		m.turned(Vector3.ZERO,[[.0,-h*.10],[r*.20,-h*.10],[r*.24,-h*.02],[r*.50,h*.30],[r*.58,-h*.66],[r*.63,-h*.76]] if side<0 else [[r*.63,h*.76],[r*.58,h*.66],[r*.50,-h*.30],[r*.24,h*.02],[r*.20,h*.10],[.0,h*.10]],"paint",rim,22)
		m.turned(Vector3.ZERO,[[r*.62,h*.70*-side],[.0,h*.70*-side]] if side<0 else [[.0,h*.70*-side],[r*.62,h*.70*-side]],"paint",rim.darkened(.3),16)
		m.group="detail"
		for i in 26:
			var a:=TAU*i/26.;var d:=Vector3(cos(a),0,sin(a));for s: float in [-1.,1.]:m.beam(d*(r-.004)+Vector3.UP*s*h*.62,d*(r+.012)+Vector3.UP*s*h*.62,Vector3.UP,h*.52,.055,"paint",RUBBER.lightened(.04))
		for i in 6:var a:=TAU*i/6.;m.pole(Vector3(cos(a)*r*.34,h*.02*side,sin(a)*r*.34),Vector3(cos(a)*r*.34,h*.02*side+.03*side,sin(a)*r*.34),.018,.014,"iron",STEEL,6)
		m.group="walls")

static func lorry(f: Frame,team: Color) -> void:
	var b:=f.part("Body");var paint:=OLIVE.lerp(team,.16);var dark:=paint.darkened(.22)
	for x: float in [-.38,.38]:b.box(Vector3(x,.60,-.10),Vector3(.09,.14,3.9),"paint",dark,0.,true)
	for z: float in [-1.30,1.25]:b.pole(Vector3(-.72,.42,z),Vector3(.72,.42,z),.055,.055,"iron",IRON,10);b.box(Vector3(0,.42,z),Vector3(.26,.24,.26),"iron",IRON,0.,true)
	for x: float in [-.52,.52]:
		for z: float in [-1.30,1.25]:
			for i in 4:b.beam(Vector3(x,.50+.022*i,z-.42+.07*i),Vector3(x,.50+.022*i,z+.42-.07*i),Vector3.RIGHT,.06,.018,"iron",IRON)
	# bonnet, radiator, lamps, wings
	plate(b,[[.72,.66],[1.72,.66],[1.76,1.14],[1.66,1.20],[.72,1.30]],-.40,.40,"paint",paint)
	b.quad(Vector3(-.33,.72,1.775),Vector3(.33,.72,1.775),Vector3(.33,1.12,1.79),Vector3(-.33,1.12,1.79),"paint",Color(.07,.07,.07))
	b.group="detail"
	for i in 9:b.pole(Vector3(-.30+i*.075,.72,1.80),Vector3(-.30+i*.075,1.12,1.81),.011,.011,"iron",STEEL,6)
	for s: float in [-1.,1.]:
		for i in 7:b.quad(Vector3(s*.404,.82,.92+i*.09+(.05 if s>0 else 0.)),Vector3(s*.404,.82,.92+i*.09+(0. if s>0 else .05)),Vector3(s*.404,1.08,.92+i*.09+(0. if s>0 else .05)),Vector3(s*.404,1.08,.92+i*.09+(.05 if s>0 else 0.)),"paint",dark.darkened(.4))
	b.group="walls"
	for s: float in [-1.,1.]:
		b.pole(Vector3(s*.56,1.02,1.62),Vector3(s*.56,1.02,1.78),.075,.115,"paint",paint,16);b.pole(Vector3(s*.56,1.02,1.78),Vector3(s*.56,1.02,1.795),.10,.095,"paint",Color(.93,.90,.78),16);b.pole(Vector3(s*.56,.74,1.66),Vector3(s*.56,.94,1.68),.02,.02,"iron",IRON,7)
		for i in 7:   # rounded wing over the front wheel
			var a:=-.15+i*.50;var e:=a+.50;var c:=Vector3(s*.74,.42,1.25);var p:=func(q: float) -> Vector3:return c+Vector3(0,sin(q)*.56,cos(q)*.56)
			if e>3.35:continue
			var l:=Vector3(-.19,0,0);var r:=Vector3(.19,0,0);b.quad(p.call(a)+l,p.call(a)+r,p.call(e)+r,p.call(e)+l,"paint",paint);b.quad(p.call(a)*1.+r-Vector3.UP*.02,p.call(a)+l-Vector3.UP*.02,p.call(e)+l-Vector3.UP*.02,p.call(e)+r-Vector3.UP*.02,"paint",dark)
		b.box(Vector3(s*.76,.52,.18),Vector3(.34,.05,.92),"boards",dark,0.,true)   # running board
	b.box(Vector3(0,.60,1.90),Vector3(1.55,.14,.08),"iron",IRON,0.,true)
	# cab: open top, windscreen, seats, wheel
	b.box(Vector3(0,.72,-.10),Vector3(1.50,.06,1.68),"boards",dark,0.,true)
	for s: float in [-1.,1.]:plate(b,[[.72,.74],[.72,1.36],[.32,1.30],[.10,1.14],[-.48,1.14],[-.55,1.40],[-.72,1.40],[-.72,.74]],s*.74-.02,s*.74+.02,"paint",paint)
	b.quad(Vector3(-.74,1.05,.72),Vector3(.74,1.05,.72),Vector3(.74,1.36,.72),Vector3(-.74,1.36,.72),"paint",dark);b.quad(Vector3(.74,.75,.70),Vector3(-.74,.75,.70),Vector3(-.74,1.36,.70),Vector3(.74,1.36,.70),"paint",dark)
	for p in [[Vector3(-.70,1.36,.70),Vector3(-.70,2.02,.56)],[Vector3(.70,1.36,.70),Vector3(.70,2.02,.56)],[Vector3(-.70,2.02,.56),Vector3(.70,2.02,.56)],[Vector3(0,1.36,.70),Vector3(0,2.02,.56)]]:b.beam(p[0],p[1],Vector3.RIGHT if absf((p[1]-p[0]).x)<.1 else Vector3.UP,.045,.03,"paint",paint)
	b.box(Vector3(0,1.13,-.30),Vector3(1.36,.16,.50),"hide",HIDE.darkened(.35),0.,true);b.beam(Vector3(-.68,1.50,-.60),Vector3(.68,1.50,-.60),Vector3.UP,.50,.10,"hide",HIDE.darkened(.35));b.box(Vector3(0,.91,-.30),Vector3(1.30,.28,.44),"paint",dark)
	var w:=f.part("Steering",Vector3(-.36,1.72,.18));w.pose=w.pose*Transform3D(Basis(Vector3.RIGHT,-.95),Vector3(-.36,1.72,.18))
	for i in 18:var a:=TAU*i/18.;var c:=TAU*(i+1)/18.;w.pole(Vector3(cos(a),0,sin(a))*.19,Vector3(cos(c),0,sin(c))*.19,.014,.014,"timber",DARK,6,false)
	for i in 3:var a:=TAU*i/3.;w.pole(Vector3.ZERO,Vector3(cos(a),0,sin(a))*.19,.010,.010,"iron",STEEL,6)
	b.pole(Vector3(-.36,1.70,.19),Vector3(-.36,1.10,.68),.018,.018,"iron",IRON,8)
	# load bed with sides, benches, a gun on a post and stowed gear
	b.box(Vector3(0,.80,-1.42),Vector3(1.62,.08,1.38),"boards",OLIVE.lightened(.12),0.,true)
	for s: float in [-1.,1.]:
		for i in 3:b.beam(Vector3(s*.80,.92+i*.17,-2.10),Vector3(s*.80,.92+i*.17,-.76),Vector3.UP,.145,.035,"boards",paint.lightened(.04*i))
		for z: float in [-2.05,-1.42,-.80]:b.beam(Vector3(s*.83,.78,z),Vector3(s*.83,1.36,z),Vector3.BACK,.06,.05,"iron",dark)
		b.beam(Vector3(s*.62,1.10,-2.04),Vector3(s*.62,1.10,-.86),Vector3.RIGHT,.28,.04,"boards",PALE.darkened(.2))
		badge(b,Vector3(s*.822,1.09,-1.08),Vector3(s,0,0),.17,team)
	for i in 3:b.beam(Vector3(-.80,.92+i*.17,-2.12),Vector3(.80,.92+i*.17,-2.12),Vector3.UP,.145,.035,"boards",paint.lightened(.04*i))
	b.pole(Vector3(-.50,1.30,-.78),Vector3(.50,1.30,-.78),.09,.09,"cloth",Color(.55,.52,.38),12)
	b.pole(Vector3(0,.82,-1.30),Vector3(0,1.72,-1.30),.045,.038,"iron",IRON,10)
	var g:=f.part("Gun",Vector3(0,1.78,-1.30));var y:=1.84
	forward(g,Vector3(0,y,-1.14),0.,func():g.turned(Vector3.ZERO,[[.0,.0],[.052,.0],[.055,.01],[.055,.50],[.048,.52],[.020,.525],[.018,.66],[.0,.66]],"iron",IRON.lightened(.04),16))
	g.box(Vector3(0,y-.01,-1.34),Vector3(.11,.17,.42),"iron",IRON);for s: float in [-.09,.09]:g.pole(Vector3(s,y-.09,-1.62),Vector3(s,y+.05,-1.62),.018,.018,"timber",DARK,8);g.pole(Vector3(s,y-.02,-1.55),Vector3(s,y-.02,-1.62),.010,.010,"iron",IRON,6)
	g.box(Vector3(.12,y-.07,-1.34),Vector3(.12,.17,.24),"paint",OLIVE)
	f.part("Muzzle",Vector3(0,y,-.46))
	wheels(f,[Vector3(.74,.42,1.25),Vector3(-.74,.42,1.25),Vector3(.74,.42,-1.30),Vector3(-.74,.42,-1.30)],.42,func(m,s):tyre(m,.42,.20,paint.darkened(.08),s))

static func tank(f: Frame,team: Color) -> void:
	var b:=f.part("Body");var paint:=OLIVE.lerp(team,.14);var dark:=paint.darkened(.25)
	plate(b,[[-1.95,.62],[-1.60,.36],[1.45,.36],[1.95,.72],[1.90,.92],[1.05,1.16],[-1.70,1.16],[-2.02,1.00]],-.62,.62,"paint",paint)
	for s: float in [-1.,1.]:   # sponsons and guards over the tracks
		b.box(Vector3(s*.86,1.06,-.35),Vector3(.46,.18,2.75),"paint",paint,0.,true);b.box(Vector3(s*.88,.955,-.05),Vector3(.52,.03,3.95),"paint",dark,0.,true)
		b.quad(Vector3(s*.88-.26,.955,1.92),Vector3(s*.88+.26,.955,1.92),Vector3(s*.88+.26,.97,1.90),Vector3(s*.88-.26,.97,1.90),"paint",dark)
		badge(b,Vector3(s*1.092,1.06,.70),Vector3(s,0,0),.075,team)
		for z: float in [-.55,.45]:b.box(Vector3(s*.94,1.20,z),Vector3(.24,.12,.62),"paint",paint.darkened(.08))
		b.pole(Vector3(s*.98,1.18,-1.5),Vector3(s*.98,1.18,-.98),.025,.025,"timber",PALE,7)
		b.pole(Vector3(s*.55,1.28,-1.96),Vector3(s*.55,1.14,-1.72),.065,.065,"iron",IRON.darkened(.2),12)
		b.pole(Vector3(s*.80,1.02,1.70),Vector3(s*.80,1.02,1.80),.06,.085,"paint",paint,14);b.pole(Vector3(s*.80,1.02,1.80),Vector3(s*.80,1.02,1.812),.075,.07,"paint",Color(.93,.90,.78),14)
	b.quad(Vector3(-.36,.86,1.945),Vector3(-.02,.86,1.945),Vector3(-.02,1.04,1.50),Vector3(-.36,1.04,1.50),"paint",paint.lightened(.05));b.box(Vector3(-.26,1.10,1.32),Vector3(.34,.14,.16),"paint",dark);b.box(Vector3(-.26,1.11,1.405),Vector3(.20,.035,.01),"paint",Color(.03,.03,.03))
	b.pole(Vector3(.30,.98,1.55),Vector3(.30,1.02,1.72),.085,.07,"paint",paint,12);b.pole(Vector3(.30,1.01,1.70),Vector3(.30,1.03,2.05),.018,.015,"iron",IRON,8)
	b.group="detail"
	for i in 9:b.box(Vector3(0,1.175,-1.62+i*.10),Vector3(.86,.025,.045),"paint",dark)
	for s: float in [-1.,1.]:
		for i in 12:bolt(b,Vector3(s*.625,.86,-1.7+i*.30),Vector3(s,0,0),.018,paint.lightened(.12))
		for i in 7:bolt(b,Vector3(s*.56,.56+.05*i,1.735+.036*i),Vector3(0,.4,.9),.016,paint.lightened(.12))
	b.group="walls"
	# turret with a cast roundness
	var c:=Vector3(0,1.16,.12);var t:=f.part("Turret",c)
	t.turned(c,[[.66,.0],[.68,.04],[.66,.10],[.64,.36],[.55,.46],[.30,.50],[.0,.51]],"paint",paint,28)
	plate(t,[[c.z-.45,1.24],[c.z-1.02,1.30],[c.z-1.02,1.54],[c.z-.40,1.58]],-.40,.40,"paint",paint);t.box(c+Vector3(0,.26,.62),Vector3(.52,.34,.26),"paint",paint.darkened(.06),0.,true)
	t.turned(c+Vector3(-.22,.48,-.12),[[.24,.0],[.24,.14],[.22,.16],[.0,.17]],"paint",dark,18);t.turned(c+Vector3(.28,.47,-.08),[[.18,.0],[.18,.05],[.0,.06]],"paint",dark,16)
	for s: float in [-1.,1.]:
		badge(t,c+Vector3(s*.672,.22,.0),Vector3(s,.05,0),.13,team)
	t.pole(c+Vector3(-.36,.42,-.72),c+Vector3(-.38,1.62,-.80),.008,.004,"iron",IRON,5)
	t.group="detail"
	for i in 24:var a:=TAU*i/24.;bolt(t,c+Vector3(cos(a)*.672,.06,sin(a)*.672),Vector3(cos(a),0,sin(a)),.014,paint.lightened(.12))
	t.group="walls"
	var g:=f.part("Barrel",c+Vector3(0,.26,.70),"Turret");barrel(g,c+Vector3(0,.26,.70),.02,[[.0,.0],[.13,.0],[.13,.16],[.085,.20],[.075,.62],[.058,.64],[.050,1.42],[.072,1.44],[.072,1.60],[.055,1.62]],paint.darkened(.12),.036)
	g.pole(c+Vector3(.20,.22,.70),c+Vector3(.20,.22,.98),.017,.015,"iron",IRON,8);f.part("Muzzle",c+Vector3(0,.30,2.35),"Turret")
	# running gear
	var spots: Array=[]
	for s: float in [-1.,1.]:
		for i in 5:spots.append(Vector3(s*.88,.30,-1.12+i*.56))
	for i in spots.size():
		var m:=f.part("Road%d"%i,spots[i]);m.pose=Transform3D.IDENTITY
		sideways(m,Vector3.ZERO,func():m.turned(Vector3.ZERO,[[.0,-.10],[.05,-.10],[.07,-.05],[.17,-.03],[.20,-.10],[.255,-.10],[.255,.10],[.20,.10],[.17,.03],[.07,.05],[.05,.10],[.0,.10]],"paint",paint,20);ring(m,.262,.235,.19,"paint",RUBBER,20))
	f.root.set_meta("road_radius",.262)
	var ends: Array=[]
	for s: float in [-1.,1.]:
		for z: float in [1.62,-1.66]:ends.append(Vector3(s*.88,.60,z))
	for i in ends.size():
		var m:=f.part("Sprocket%d"%i,ends[i]);m.pose=Transform3D.IDENTITY
		sideways(m,Vector3.ZERO,func():
			for q: float in [-.12,.12]:
				m.turned(Vector3(0,q,0),[[.0,-.015],[.235,-.015],[.235,.015],[.0,.015]],"paint",dark,22)
				for k in 13:var a:=TAU*k/13.;m.beam(Vector3(cos(a)*.22,q,sin(a)*.22),Vector3(cos(a)*.285,q,sin(a)*.285),Vector3.UP,.03,.045,"iron",IRON)
			m.turned(Vector3.ZERO,[[.0,-.17],[.09,-.17],[.10,-.12],[.10,.12],[.09,.17],[.0,.17]],"paint",paint,14))
	f.root.set_meta("sprocket_radius",.27)
	for i in 4:var s:=-1. if i<2 else 1.;b.pole(Vector3(s*.76,.88,-.55+1.05*(i%2)),Vector3(s*1.0,.88,-.55+1.05*(i%2)),.055,.055,"paint",dark,12)
	for s: float in [-1.,1.]:
		var link:=Builder.new();link.box(Vector3(0,.012,0),Vector3(.36,.030,.105),"iron",IRON.lightened(.02),0.,true);link.box(Vector3(0,.036,0),Vector3(.34,.018,.030),"iron",IRON.lightened(.10),0.,true);link.pole(Vector3(-.19,.0,.055),Vector3(.19,.0,.055),.014,.014,"iron",IRON,6);link.box(Vector3(0,-.02,0),Vector3(.05,.05,.05),"iron",IRON,0.,true)
		var hold:=Node3D.new();link.install(hold,1.0);var mesh: Mesh=(hold.get_child(0) as MeshInstance3D).mesh;hold.free()
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;var path:=belt();mm.instance_count=int(path.get_baked_length()/.125)
		var node:=MultiMeshInstance3D.new();node.name="Track%d"%(0 if s<0 else 1);node.multimesh=mm;node.position=Vector3(s*.88,0,0);f.root.add_child(node);lay(node,0.)

static var belt_curve: Curve3D
static func belt() -> Curve3D:
	if belt_curve==null:
		belt_curve=Curve3D.new();belt_curve.up_vector_enabled=false;belt_curve.bake_interval=.03;var pts: Array=[]
		for i in 9:var a:=-PI*.42+PI*.84*i/8.+.12;pts.append(Vector3(0,.60+sin(a)*.285,1.62+cos(a)*.285))
		pts.append_array([Vector3(0,.935,.90),Vector3(0,.915,.0),Vector3(0,.935,-.90)])
		for i in 9:var a:=PI*.5+PI*.90*i/8.;pts.append(Vector3(0,.60+sin(a)*.285,-1.66+cos(a)*.285))
		pts.append_array([Vector3(0,.045,-1.18),Vector3(0,.026,-.9),Vector3(0,.026,1.0),Vector3(0,.045,1.22)])
		for p in pts:belt_curve.add_point(p)
		belt_curve.add_point(pts[0])
	return belt_curve
static func lay(node: MultiMeshInstance3D,shift: float) -> void:
	var curve:=belt();var length:=curve.get_baked_length();var n:=node.multimesh.instance_count;var pitch:=length/n
	for i in n:
		var d:=fposmod(i*pitch-shift,length);var p:=curve.sample_baked(d);var q:=curve.sample_baked(fposmod(d+.05,length));var along:=(q-p).normalized()
		var out:=Vector3.RIGHT.cross(along);node.multimesh.set_instance_transform(i,Transform3D(Basis(out.cross(along),out,along),p))

# ------------------------------------------------------------------ movement
static func part(model: Node3D,name: String) -> Node3D:
	var parts: Dictionary=model.get_meta("machine_parts") if model.has_meta("machine_parts") else {}
	if parts.is_empty():
		for node in model.find_children("*","Node3D",true,false):
			if not parts.has(String(node.name)):parts[String(node.name)]=node
		model.set_meta("machine_parts",parts)
	return parts.get(name)

static func ease_out(t: float) -> float:return 1.-pow(1.-clampf(t,0.,1.),3.)
static func smooth(a: float,b: float,t: float) -> float:return smoothstep(a,b,t)

## clock: seconds of this machine; since: seconds from its last shot or blow (INF when none); metres: ground covered.
static func animate(model: Node3D,clock: float,dt: float,metres: float,state: String,since: float) -> void:
	var kind:=str(model.get_meta("war_machine"));var rolled:=float(model.get_meta("rolled",0.))+maxf(0.,metres);var under_way:=state in ["walk","run","march"]
	if metres>0.:model.set_meta("rolled",rolled)
	var back:=0.
	match kind:
		"chariot":
			for name in ["HorseNear","HorseOff"]:
				var horse:=part(model,name)
				if horse!=null:AnimalMotion.pose(horse,"run" if under_way else "idle",clock,.0 if name=="HorseNear" else .37)
			for i in 2:var r:=part(model,"Reins%d"%i);if r!=null:r.rotation.x=.012*sin(clock*(9. if under_way else 1.7)+i)
			var body:=part(model,"Body");if body!=null:body.rotation.x=.010*sin(clock*11.) if under_way else 0.
		"battering_ram":
			var beam:=part(model,"Ram");var p:=0.
			if since<2.4:   # drawn back at the start, the blow lands .43 s later, then it swings out
				if since<.43:p=lerpf(-.42,.62,pow(since/.43,1.7))
				elif since<.50:p=.62
				elif since<1.0:p=lerpf(.62,-.05,smooth(.50,1.0,since))
				else:p=lerpf(-.05,-.42,smooth(1.35,2.4,since))
			elif under_way:p=.05*sin(clock*2.1)
			else:p=.02*sin(clock*1.3)
			beam.position.z=p;beam.position.y=2.2+.11*p*p
		"siege_tower":
			var bridge:=part(model,"Bridge");var want:=1.48 if state.begins_with("attack") or since<9. else 0.
			var now:=float(model.get_meta("bridge",0.));now=move_toward(now,want,dt*(1.6 if want>now else .7));model.set_meta("bridge",now);bridge.rotation.x=now
			var tip:=bridge.position+Vector3(0,cos(now),sin(now))*1.45
			for i in 2:stretch(part(model,"Chain%d"%i),tip+Vector3(-.80 if i==0 else .80,0,0))
			model.rotation.z=.006*sin(clock*2.3) if under_way else 0.
		"catapult":
			var cocked:=-1.27;var angle:=cocked;var turn:=0.
			if since<6.:
				if since<.15:angle=lerpf(cocked,.03,pow(since/.15,1.6))
				elif since<.9:angle=.03-.16*exp(-(since-.15)*5.)*absf(sin((since-.15)*17.))
				else:
					var pull:=heaves(since);angle=lerpf(.03,cocked,pull);turn=pull*7.
			var arm:=part(model,"Arm");arm.rotation.x=angle
			part(model,"Stone").visible=since>5.3
			part(model,"Winch").rotation.x=-turn
			var ropes:=part(model,"Rope");ropes.visible=since>1.9;stretch(ropes,arm.position+Vector3(0,cos(angle),sin(angle))*1.45)
			back=.05*exp(-since*4.)*sin(since*22.) if since<1. else 0.
		"bronze_catapult","ballista":
			var draw:=1.;var turn:=0.
			if since<6.:
				if since<.08:draw=1.-since/.08
				elif since<2.1:draw=.05*exp(-(since-.08)*7.)*cos(since*60.)
				else:draw=heaves(since);turn=draw*7.
			var slide:=part(model,"Slider");slide.position=Vector3(0,.10,.30-.98*maxf(draw,0.))
			part(model,"Stone").visible=since>5.3
			for i in 2:
				var s:=-1. if i==0 else 1.;var arm:=part(model,"ArmL" if i==0 else "ArmR");var a:=s*lerpf(-.52,.62,draw);arm.rotation.y=a
				var tip:=arm.position+Vector3(s*cos(a),0,-s*sin(a))*.77;var string:=part(model,"String%d"%i);string.position=tip;stretch(string,slide.position+Vector3(0,.0,-.04))
				part(model,"Crank%d"%i).rotation.x=-turn
			part(model,"Head").rotation.x=-.24 if kind=="bronze_catapult" else -.03
		"field_cannon":
			if since<4.:back=-.45*ease_out(since/.22)*(1.-smooth(1.7,3.8,since))
		"industrial_artillery":
			if since<3.:
				part(model,"Barrel").position.z=-.45-.52*ease_out(since/.09)*(1.-smooth(.18,1.25,since));back=-.05*ease_out(since/.10)*(1.-smooth(.3,.9,since))
			else:part(model,"Barrel").position.z=-.45
		"machinegun_team":
			var gun:=part(model,"Gun");var burst:=since<1.3
			gun.position.z=-.012*absf(sin(clock*62.)) if burst else 0.;gun.rotation.y=.05*sin(clock*.7);part(model,"Belt").position.y=.80+(.012*sin(clock*62.) if burst else 0.)
		"motorized":
			var hum:=.004*sin(clock*31.)*(1.6 if under_way else 1.);part(model,"Body").position.y=hum;part(model,"Steering").rotation.y=.18*sin(clock*.9) if under_way else 0.
			var gun:=part(model,"Gun");gun.rotation.y=.16*sin(clock*.43);gun.position.z=-1.30-(.014*absf(sin(clock*62.)) if since<1.3 else 0.)
		"tank":
			var turret:=part(model,"Turret");turret.rotation.y=.0 if since<4. else .10*sin(clock*.31)
			var tube:=part(model,"Barrel");tube.position.z=.70-(.34*ease_out(since/.07)*(1.-smooth(.12,.8,since)) if since<1. else 0.)
			back=-.06*ease_out(since/.12)*(1.-smooth(.2,.9,since)) if since<1. else 0.
			var hum:=.003*sin(clock*37.);part(model,"Body").rotation.x=hum*.8-(.03*exp(-since*5.)*sin(minf(since*16.,PI*4.)) if since<1.2 else 0.)
			var gone:=float(model.get_meta("laid",0.))
			if absf(rolled-gone)>.004:
				model.set_meta("laid",rolled)
				for i in 2:var track:=part(model,"Track%d"%i) as MultiMeshInstance3D;if track!=null:lay(track,rolled)
				for i in 10:part(model,"Road%d"%i).rotation.x=rolled/float(model.get_meta("road_radius"))
				for i in 4:part(model,"Sprocket%d"%i).rotation.x=rolled/float(model.get_meta("sprocket_radius"))
	if model.has_meta("wheel_radius"):
		var turn:=(rolled+back)/float(model.get_meta("wheel_radius"))
		for i in 4:
			var wheel:=part(model,"Wheel%d"%i)
			if wheel==null:break
			wheel.rotation.x=turn
			if kind in ["field_cannon","industrial_artillery","catapult"]:
				if not wheel.has_meta("home"):wheel.set_meta("home",wheel.position.z)
				wheel.position.z=float(wheel.get_meta("home"))+back
	for name in ["Gun"] if kind in ["field_cannon","industrial_artillery"] else ["Body"] if kind in ["catapult"] else []:
		var frame:=part(model,name);frame.position.z=back
		if kind=="field_cannon":frame.rotation.x=.05*exp(-since*7.)*sin(minf(since*20.,PI*3.)) if since<1. else 0.
	var pile_:=part(model,"Shot")
	if pile_!=null:pile_.visible=not under_way   # unloaded only where the gun stands
	var flag:=part(model,"Pennant")
	if flag!=null:flag.rotation=Vector3(.05*sin(clock*2.1),.22*sin(clock*1.3)+.08*sin(clock*5.1),0)

## Three heaves on the handspikes, as the crew's movement has them (crew.gd crew_wind).
static func heaves(since: float) -> float:
	var p:=(since-2.16)/6.
	return clampf((smooth(.0,.10,p)+smooth(.20,.30,p)+smooth(.40,.50,p))/3.,0.,1.)

## Points a rope (made one metre long along +Z) from its own place to another.
static func stretch(node: Node3D,to: Vector3) -> void:
	if node==null:return
	var d:=to-node.position;var long:=d.length()
	if long<.01:return
	d/=long;var side:=d.cross(Vector3.UP if absf(d.y)<.95 else Vector3.RIGHT).normalized();node.basis=Basis(side,d.cross(side),d*long)

## A destroyed machine settles where it stood: the frame drops, a wheel is off, the fire goes out of it.
static func wreck(model: Node3D,age: float,side: float) -> void:
	var t:=ease_out(age/.8);var kind:=str(model.get_meta("war_machine"));var tall:=kind=="siege_tower"
	model.rotation.z=side*t*(.10 if tall else .13);model.rotation.x=.05*t
	var wheel:=part(model,"Wheel0" if side<0 else "Wheel1")
	if wheel!=null:
		var r:=float(model.get_meta("wheel_radius"));wheel.rotation.z=-signf(wheel.position.x)*t*1.32;wheel.position.y=lerpf(r,.10,t);wheel.position.x=signf(wheel.position.x)*(absf(float(wheel.get_meta("off",absf(wheel.position.x))))+.45*t)
		if not wheel.has_meta("off"):wheel.set_meta("off",absf(wheel.position.x)-.45*t)
	for name in ["HorseNear","HorseOff"]:
		var horse:=part(model,name)
		if horse!=null:AnimalMotion.pose(horse,"death",age,0.)
