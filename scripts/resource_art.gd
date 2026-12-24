extends RefCounted
## Meshes of the large resource places: mineral hills, their mines, and plants that
## grow in plenty. Hills use a unit radius; everything else is in metres.
## Local +Z is the working side, where the quarry face or the mine mouth stands.
const SHADER:=preload("res://scripts/resource_ground.gdshader")
const GRAIN:=preload("res://assets/painted/nature/limestone.png")
enum {ROCK,WOOD,LEAF,CRYSTAL,CLOTH,WATER,LAMP}
const MINERALS:=["stone","ore","copper","tin","gems","clay","oil"]
const AUTUMN:=["vine","apple","nut","mulberry"]
const PLANTS:=["vine","olive","apple","nut","banana","cocoa","rubber","coffee","tea","pepper","cane","flax","dyes","mulberry","wheat"]
const TIMBER:=Color("8a6540")
const DARK_TIMBER:=Color("5d432c")
const IRON:=Color("4b4e52")
const VOID:=Color("0d0b0a")
static var library: Dictionary={}
static var finishes: Dictionary={}

static func material(turns: bool,overview: bool) -> ShaderMaterial:
	var key:="%s:%s"%[turns,overview]
	if not finishes.has(key):
		var paint:=ShaderMaterial.new();paint.shader=SHADER
		paint.set_shader_parameter("grain_map",GRAIN)
		paint.set_shader_parameter("overview",overview)
		paint.set_shader_parameter("leaf_map",preload("res://assets/painted/nature/undergrowth.png"))
		paint.set_shader_parameter("veins",PackedVector3Array(MINERALS.map(func(k):
			var ink:=Color(ROCKS[k][3]).srgb_to_linear()
			return Vector3(ink.r,ink.g,ink.b))))
		paint.set_shader_parameter("turns",1.0 if turns else 0.0)
		finishes[key]=paint
	return finishes[key]

static func grow(amount: float) -> void:
	for key:String in finishes:
		if key.ends_with("true"):finishes[key].set_shader_parameter("map_growth",amount)

static func mesh(name: String,variant: int,far: bool,overview: bool) -> ArrayMesh:
	var key:="%s:%d:%s:%s"%[name,variant,far,overview]
	if library.has(key):return library[key]
	var kit:=Kit.new()
	var kind:=name.get_slice("_",0);var part:=name.get_slice("_",1)
	if kind in MINERALS:
		if part=="works":works(kit,kind,int(name.get_slice("_",2)),far)
		else:hill(kit,kind,variant,part=="cut",far)
	elif kind=="boulder":
		# Weathered field stones of the campaign map, two or three together.
		kit.blob(Vector3(0,.34,0),Vector3(.60,.52,.50),Color("a29a8a"),ROCK,0,4,8,variant,.24)
		kit.blob(Vector3(.52,.16,.24),Vector3(.30,.26,.28),Color("8d8577"),ROCK,0,3,7,variant+3,.22)
		if variant!=1:kit.blob(Vector3(-.50,.12,.34),Vector3(.22,.19,.24),Color("b0a797"),ROCK,0,3,6,variant+5,.22)
	else:plant(kit,kind,variant,far,overview)
	var made:=kit.finish(material(kind in AUTUMN,overview))
	library[key]=made
	return made

## A small builder: flat faces, vertex colours and one surface.
class Kit:
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var frame:=Transform3D.IDENTITY
	func tri(a: Vector3,b: Vector3,c: Vector3,ink: Color,role:=0,sway:=0.0,na:=Vector3.ZERO,nb:=Vector3.ZERO,nc:=Vector3.ZERO) -> void:
		a=frame*a;b=frame*b;c=frame*c
		var flat:=(b-a).cross(c-a)
		if flat.length_squared()<1e-14:return
		flat=flat.normalized();var tone:=ink.srgb_to_linear();var uv:=Vector2(role,sway)
		vertices.append(a);vertices.append(c);vertices.append(b)
		normals.append(flat if na==Vector3.ZERO else (frame.basis*na).normalized());normals.append(flat if nc==Vector3.ZERO else (frame.basis*nc).normalized());normals.append(flat if nb==Vector3.ZERO else (frame.basis*nb).normalized())
		for i in 3:colors.append(tone);uvs.append(uv)
	## Rock with its own colour at every corner; `index` picks the vein in the shader.
	func rock(p: Array,n: Array,inks: Array,veins: Array,turf: Array,index: int) -> void:
		for k in [0,2,1]:
			vertices.append(p[k]);normals.append(n[k]);uvs.append(Vector2(0,index+turf[k]*.95))
			var tone:Color=inks[k].srgb_to_linear();tone.a=veins[k];colors.append(tone)
	func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: Color,role:=0,sway:=0.0) -> void:
		tri(a,b,c,ink,role,sway);tri(a,c,d,ink,role,sway)
	func box(at: Vector3,size: Vector3,ink: Color,role:=1,turn:=Basis.IDENTITY) -> void:
		var h:=size*.5;var p:=[]
		for i in 8:p.append(at+turn*Vector3(h.x if i&1 else -h.x,h.y if i&2 else -h.y,h.z if i&4 else -h.z))
		for f in [[4,5,7,6],[1,0,2,3],[5,1,3,7],[0,4,6,2],[6,7,3,2],[0,1,5,4]]:quad(p[f[0]],p[f[1]],p[f[2]],p[f[3]],ink.darkened(.10) if f[0]==0 else ink,role)
	func beam(a: Vector3,b: Vector3,thick: float,ink: Color,role:=1) -> void:
		var axis:=b-a;var length:=axis.length()
		if length<.0001:return
		var y:=axis/length;var x:=y.cross(Vector3.BACK if absf(y.z)<.9 else Vector3.RIGHT).normalized()
		box((a+b)*.5,Vector3(thick,length,thick),ink,role,Basis(x,y,x.cross(y)))
	func pole(a: Vector3,b: Vector3,ra: float,rb: float,ink: Color,sides:=6,role:=1,sway:=0.0) -> void:
		var y:=(b-a).normalized();var x:=y.cross(Vector3.BACK if absf(y.z)<.9 else Vector3.RIGHT).normalized();var z:=x.cross(y)
		for i in sides:
			var t:=TAU*i/sides;var u:=TAU*(i+1)/sides
			var d:=x*cos(t)+z*sin(t);var e:=x*cos(u)+z*sin(u)
			tri(a+d*ra,b+d*rb,b+e*rb,ink,role,sway);tri(a+d*ra,b+e*rb,a+e*ra,ink,role,sway)
			tri(b,b+e*rb,b+d*rb,ink,role,sway)
	## A soft lump for crowns, fruit and heaps: normals point outward.
	func blob(at: Vector3,size: Vector3,ink: Color,role:=2,sway:=0.0,rings:=3,sides:=7,seed:=0,rough:=.16) -> void:
		var grid:=[]
		for j in rings+1:
			var row:=[];var lat:=PI*(float(j)/rings-.5)
			for i in sides:
				var lon:=TAU*(i+.5*(j%2))/sides
				var n:=Vector3(cos(lat)*cos(lon),sin(lat),cos(lat)*sin(lon))
				var bump:=1.0+rough*sin(float(i)*2.7+float(j)*1.9+seed*1.3)
				row.append([at+n*size*bump,n])
			grid.append(row)
		for j in rings:
			for i in sides:
				var k:=(i+1)%sides
				var a:Array=grid[j][i];var b:Array=grid[j+1][i];var c:Array=grid[j+1][k];var d:Array=grid[j][k]
				var tone:=ink.darkened(.20*(1.0-float(j)/rings))
				tri(a[0],b[0],c[0],tone,role,sway,a[1],b[1],c[1]);tri(a[0],c[0],d[0],tone,role,sway,a[1],c[1],d[1])
	## Leaves seen from both sides.
	func leaf(a: Vector3,b: Vector3,c: Vector3,ink: Color,sway: float) -> void:
		var lift:=Vector3.UP*.6+(b-a).cross(c-a).normalized()*.6
		tri(a,b,c,ink,2,sway,lift,lift,lift);tri(a,c,b,ink.darkened(.10),2,sway,lift,lift,lift)
	func finish(paint: Material) -> ArrayMesh:
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_TEX_UV]=uvs
		var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(0,paint)
		return result

# ---------------------------------------------------------------- mineral hills

const SKIRT:=.42
## [shade, body, light, vein]
const ROCKS:={
	"stone":["7f796d","a49c8b","bdb5a3","cfc6b0"],
	"ore":["6b5c51","95816f","b8a691","a36a4c"],
	"copper":["625a4f","8c7d6a","ad9d86","47937f"],
	"tin":["6c7074","8d9296","aab0b3","c8cdd0"],
	"gems":["6a6670","8d8893","aba6b0","8b78a6"],
	"clay":["82604d","a3785f","b8937a","cdb395"],
	"oil":["33302b","4f4a40","6d6655","17130f"]}
const CRYSTALS:=["9a74c4","7fb4c6","c08aa6"]

## Height of a hill above its ground, for everything that stands on it.
static var fields: Dictionary={}
static func rise(kind: String,variant: int,cut: bool,x: float,z: float) -> float:
	if absf(x)>=1.1 or absf(z)>=1.1:return 0.0
	var key:="%s:%d:%s"%[kind,variant,cut]
	if not fields.has(key):
		var noise:=hill_noise(kind,variant);var values:=PackedFloat32Array();values.resize(57*57)
		for j in 57:
			for i in 57:values[j*57+i]=maxf(0.0,profile(kind,noise,(i/28.0-1.0)*1.1,(j/28.0-1.0)*1.1,cut))
		fields[key]=values
	var field:PackedFloat32Array=fields[key]
	var u:=(x/1.1+1.0)*28.0;var v:=(z/1.1+1.0)*28.0;var i:=mini(55,floori(u));var j:=mini(55,floori(v))
	return lerpf(lerpf(field[j*57+i],field[j*57+i+1],u-i),lerpf(field[j*57+57+i],field[j*57+58+i],u-i),v-j)

static func hill_noise(kind: String,variant: int) -> FastNoiseLite:
	var noise:=FastNoiseLite.new();noise.seed=771+variant*37+kind.hash()%991;noise.frequency=.9
	noise.fractal_octaves=2
	return noise

static func profile(kind: String,noise: FastNoiseLite,x: float,z: float,cut: bool) -> float:
	var r:=Vector2(x,z).length();var turn:=atan2(z,x)
	var rim:=.88+.10*noise.get_noise_2d(cos(turn)*1.6+7.0,sin(turn)*1.6)*1.8
	var e:=1.0-r/maxf(.55,rim)
	if kind in ["clay","oil"]:
		# A shallow basin with a raised, broken bank.
		var bank:=exp(-pow((r-rim*.66)/.19,2.0))*smoothstep(0.0,.30,e)*(.55+.5*noise.get_noise_2d(x*2.2,z*2.2))
		var floor_:=(.11+.13*noise.get_noise_2d(x*3.4,z*3.4))*smoothstep(.18,.40,e)
		if z>0.0:bank*=1.0-.92*(1.0-smoothstep(.16,.40,absf(x)))
		return bank+floor_-SKIRT*smoothstep(0.0,.25,-e)
	var h:=0.0
	if e>0.0:
		var body:=pow(e,.72 if kind=="stone" else .92)
		var ridge:=1.0-absf(noise.get_noise_2d(x*1.35,z*1.35))*2.3
		var small:=noise.get_noise_2d(x*4.1+3.0,z*4.1)
		h=body*(.46+.62*ridge)*smoothstep(0.0,.52,e)+.06*small*smoothstep(.05,.4,e)
		# Bedding: ledges of one height run round the whole hill.
		var steps:=5.0 if kind=="stone" else 6.5
		var layer:=h*steps;var part:=layer-floorf(layer)
		h=lerpf(h,(floorf(layer)+smoothstep(.62,1.0,part))/steps,(.62 if kind=="stone" else .46)*smoothstep(.12,.4,h))
	if cut:
		if kind=="stone":
			var d:=Vector2(x/.74,(z-.74)/.92).length()
			if d<1.0:h=minf(h,floorf(maxf(0.0,d-.24)*6.6)/6.6*1.05)
		else:
			# A level yard in front of the mine mouth, and a sheer face behind it.
			var edge:=.285+.035*noise.get_noise_2d(x*5.5+60.0,7.0);var half:=.40+.05*noise.get_noise_2d(9.0,z*6.0)
			if absf(x)<half and z>edge:h=minf(h,0.0)
			elif absf(x)<half+.12 and z>edge:h=minf(h,h*(absf(x)-half)/.12)
			elif z>edge-.10 and absf(x)<half+.12:
				# The face steps back in broken ledges.
				var into:=clampf((edge-z)/.10,0.0,1.0)*4.0+.55*noise.get_noise_2d(x*4.0+20.0,z*5.0)
				var ledge:=(floorf(into)+smoothstep(.30,.78,into-floorf(into)))/4.0
				h=minf(h,h*clampf(ledge,.0,1.0)) if absf(x)<half else h*lerpf(clampf(ledge,0.0,1.0),1.0,(absf(x)-half)/.12)
	return h-SKIRT*smoothstep(0.0,.22,-e)

static func hill(kit: Kit,kind: String,variant: int,cut: bool,far: bool) -> void:
	var noise:=hill_noise(kind,variant)
	var n:=26 if far else 64;var span:=1.16
	var inks:Array=ROCKS[kind].map(func(c):return Color(c))
	var points:=[];var step:=2.0*span/n
	for j in n+1:
		var row:=[]
		for i in n+1:
			var x:=-span+i*step;var z:=-span+j*step
			if not far and i>0 and i<n and j>0 and j<n:
				x+=noise.get_noise_2d(i*3.7,j*2.9)*step*.7;z+=noise.get_noise_2d(i*2.3+40.0,j*3.1)*step*.7
			row.append(Vector3(x,profile(kind,noise,x,z,cut),z))
		points.append(row)
	var up:=[];var paint:=[];var vein:=[];var green:=[]
	for j in n+1:
		var row:=[];var tones:=[];var ores:=[];var grassy:=[]
		for i in n+1:
			var at:Vector3=points[j][i]
			var dx:Vector3=points[j][mini(n,i+1)]-points[j][maxi(0,i-1)];var dz:Vector3=points[mini(n,j+1)][i]-points[maxi(0,j-1)][i]
			var normal:=dz.cross(dx).normalized();row.append(normal)
			var steep:=1.0-normal.y;var grain:=noise.get_noise_2d(at.x*4.0+11.0,at.z*4.0+at.y*3.0)
			var ink:Color=inks[1].lerp(inks[0],clampf(steep*.9-.25+grain*.5,0.0,.7)).lerp(inks[2],clampf(.36-steep+at.y*.32+grain*.4,0.0,.7))
			var fresh:=cut and kind=="stone" and Vector2(at.x/.74,(at.z-.74)/.92).length()<1.0
			if fresh:ink=inks[2].lerp(Color("d2c9b4"),.4+grain*.4).lerp(inks[1],smoothstep(.25,.8,steep)*.4)
			if kind=="oil":ink=ink.lerp(inks[3],(1.0-smoothstep(.06,.16,at.y))*.8)
			# Moss holds the flat ledges; towards the foot the shader opens the rock.
			var turf:=1.0-smoothstep(.0,.17,at.y+grain*.06)
			if not fresh:ink=ink.lerp(Color("7d8255"),(1.0-smoothstep(.08,.34,steep))*.55)
			if fresh or kind in ["clay","oil"] and Vector2(at.x,at.z).length()<.62:turf=0.0
			var yard:=cut and absf(at.x)<.46 and at.z>.24 and at.y<.12
			if yard:turf=smoothstep(.62,.95,Vector2(at.x,at.z).length());ink=ink.lerp(Color("8b7355"),.6)
			grassy.append(clampf(turf,0.0,1.0))
			tones.append(ink);ores.append(0.0 if yard or fresh else smoothstep(.14,.45,steep))
		up.append(row);paint.append(tones);vein.append(ores);green.append(grassy)
	var index:=MINERALS.find(kind)
	for j in n:
		for i in n:
			var a:=Vector2i(i,j+1);var b:=Vector2i(i+1,j+1);var c:=Vector2i(i+1,j);var d:=Vector2i(i,j)
			for t:Array in ([[a,b,c],[a,c,d]] if (i+j)%2==0 else [[a,b,d],[b,c,d]]):
				var p:=t.map(func(k):return points[k.y][k.x])
				if maxf(p[0].y,maxf(p[1].y,p[2].y))<-SKIRT*.93:continue
				var flat:Vector3=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
				kit.rock(p,t.map(func(k):return (up[k.y][k.x]*.62+flat*.38).normalized()),t.map(func(k):return paint[k.y][k.x]),t.map(func(k):return vein[k.y][k.x]),t.map(func(k):return green[k.y][k.x]),index)
	if kind=="gems":crystals(kit,noise,variant,cut,far)
	if kind in ["clay","oil"]:
		var ink:=Color("8f8270") if kind=="clay" else Color("0b0a0c")
		# A level sheet over the uneven floor: water stands only in the hollows.
		var ring:=10 if far else 28;var bands:=2 if far else 6
		var at:=func(i: int,k: int):return Vector3(cos(TAU*i/ring)*.44*k/bands,.116,sin(TAU*i/ring)*.44*k/bands)
		for i in ring:
			for k in bands:
				kit.tri(at.call(i,k),at.call(i+1,k+1),at.call(i,k+1),ink,WATER)
				if k>0:kit.tri(at.call(i,k),at.call(i+1,k),at.call(i+1,k+1),ink,WATER)

static func crystals(kit: Kit,noise: FastNoiseLite,variant: int,cut: bool,far: bool) -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=93+variant*17
	for group in 9:
		var turn:=TAU*group/9.0+rng.randf()*.5;var r:=rng.randf_range(.20,.66)
		var x:=cos(turn)*r;var z:=sin(turn)*r
		if cut and absf(x)<.42 and z>.20:continue
		var ink:=Color(CRYSTALS[(group+variant)%3])
		var foot:=Vector3(x,profile("gems",noise,x,z,cut)-.03,z)
		for i in (2 if far else 5):
			var lean:=Vector3(rng.randf_range(-.6,.6),1.25,rng.randf_range(-.6,.6)).normalized()
			var size:=rng.randf_range(.09,.18)*(1.25 if i==0 else .75)
			var at:=foot+Vector3(rng.randf_range(-.06,.06),0,rng.randf_range(-.06,.06))
			var neck:=at+lean*size*.72;var tip:=at+lean*size
			var w:=size*.20
			var side:=lean.cross(Vector3.BACK).normalized();var other:=lean.cross(side)
			for k in 6:
				var a:=side*cos(TAU*k/6)+other*sin(TAU*k/6);var b:=side*cos(TAU*(k+1)/6)+other*sin(TAU*(k+1)/6)
				var tone:=ink.lightened(.10*(k%3))
				kit.quad(at+a*w*.8,neck+a*w,neck+b*w,at+b*w*.8,tone,CRYSTAL)
				kit.tri(neck+a*w,tip,neck+b*w,tone.lightened(.12),CRYSTAL)

# ------------------------------------------------------------------- mine works

## Works stand on the level yard. Metres; z=0 is the rock face, +z leads away from it.
## `age` 0–1: pits, ladders and baskets; 2–3: timbered adit and windlass; 4+: rails and engine house.
static func works(kit: Kit,kind: String,age: int,far: bool) -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=61+age*7+kind.hash()%97
	var spoil:=Color(ROCKS[kind][1]).lerp(Color("8b7355"),.3)
	var ore:=Color(ROCKS[kind][3])
	if kind in ["ore","copper","tin","gems"]:
		portal(kit,age)
		if age>=1:rails(kit,age,ore,far)
		heap(kit,Vector3(-7.4,0,5.0),Vector3(3.6,2.2,3.2),spoil,rng,far)
		heap(kit,Vector3(-9.6,0,9.6),Vector3(2.6,1.5,2.4),spoil.darkened(.1),rng,far)
		heap(kit,Vector3(6.4,0,9.2),Vector3(2.0,1.35,1.9),ore,rng,far,CRYSTAL if kind=="gems" else ROCK)
		headframe(kit,Vector3(7.2,0,3.0),age)
		if age>=2:shed(kit,Vector3(-3.4,0,12.6),Vector3(5.4,2.7,3.8),age)
	elif kind=="stone":
		crane(kit,Vector3(5.6,0,2.2),age)
		for i in 9:
			var at:=Vector3(-6.0+(i%3)*1.9,.55+floorf(i/6.0)*1.05,6.0+floorf((i%6)/3.0)*1.5)
			kit.box(at,Vector3(1.7,1.0,1.2),Color("d8cfba").darkened(rng.randf()*.14),ROCK,Basis(Vector3.UP,rng.randf_range(-.09,.09)))
		heap(kit,Vector3(8.6,0,8.0),Vector3(2.7,1.4,2.3),Color("a99f8b"),rng,far)
		sledge(kit,Vector3(.6,0,8.6),Color("d8cfba"),age)
		if age>=1:scaffold(kit,Vector3(-3.0,0,-1.6),far)
		if age>=2:shed(kit,Vector3(-9.8,0,3.4),Vector3(4.6,2.6,3.4),age)
	elif kind=="clay":
		for i in 3:
			for j in 4:kit.box(Vector3(5.0+i*1.1,.32+.42*(j%2),3.4+j*.8),Vector3(.9,.36,.62),Color("b9683f").lightened(.06*(i%2)),ROCK)
		kit.pole(Vector3(-6.0,0,4.6),Vector3(-6.0,2.3,4.6),1.9,1.0,Color("a5603c"),9,ROCK)
		kit.pole(Vector3(-6.0,2.2,4.6),Vector3(-6.0,3.4,4.6),.55,.42,Color("6e4129"),8,ROCK)
		kit.box(Vector3(-6.0,.6,6.3),Vector3(.9,1.0,.5),VOID,LAMP)
		sledge(kit,Vector3(1.0,0,7.0),Color("b9683f"),age)
		shed(kit,Vector3(-1.6,0,11.0),Vector3(5.0,2.3,3.2),age)
	else:
		derrick(kit,Vector3(4.6,0,3.4))
		for i in 6:kit.pole(Vector3(-5.0+(i%3)*1.1,0,5.4+floorf(i/3.0)*1.1),Vector3(-5.0+(i%3)*1.1,1.15,5.4+floorf(i/3.0)*1.1),.44,.44,Color("5a4030"),8,WOOD)

static func portal(kit: Kit,age: int) -> void:
	var post:=Color("9a917f") if age>=3 else TIMBER
	var role:=ROCK if age>=3 else WOOD
	var thick:=.85 if age>=3 else .55
	kit.box(Vector3(0,1.75,-1.2),Vector3(3.6,3.5,3.4),VOID,WOOD)
	for side:float in [-1.0,1.0]:
		kit.box(Vector3(side*2.1,1.95,.55),Vector3(thick,3.9,thick),post,role)
		kit.beam(Vector3(side*2.1,2.5,.7),Vector3(side*1.15,3.85,.7),.30,post.darkened(.1),role)
	kit.box(Vector3(0,4.15,.55),Vector3(5.5,.72,thick+.1),post.lightened(.06),role)
	for i in 5:kit.box(Vector3(-2.0+i*1.0,4.62,.35),Vector3(.86,.22,1.5),DARK_TIMBER.lightened(.05*(i%2)),WOOD)
	for side:float in [-1.0,1.0]:kit.box(Vector3(side*1.62,3.2,.95),Vector3(.24,.36,.24),Color("ffb347"),LAMP)

static func rails(kit: Kit,age: int,ore: Color,far: bool) -> void:
	var length:=13.0
	for i in (7 if far else 15):kit.box(Vector3(0,.10,.4+i*(1.85 if far else .88)),Vector3(2.0,.14,.30),DARK_TIMBER,WOOD)
	var bar:=IRON if age>=3 else TIMBER
	for side:float in [-.62,.62]:kit.box(Vector3(side,.24,length*.5+.2),Vector3(.13,.15,length),bar,WOOD)
	for item:Array in [[5.2,1.0],[8.0,1.0]]:
		cart(kit,Vector3(0,.3,item[0]),ore)

static func cart(kit: Kit,at: Vector3,load_: Color) -> void:
	kit.box(at+Vector3(0,.72,0),Vector3(1.35,.78,1.9),TIMBER.darkened(.12),WOOD)
	kit.box(at+Vector3(0,.72,0),Vector3(1.42,.14,1.97),IRON,WOOD)
	kit.blob(at+Vector3(0,1.08,0),Vector3(.60,.42,.86),load_,ROCK,0,2,6,3,.2)
	for x:float in [-.62,.62]:
		for z:float in [-.6,.6]:kit.pole(at+Vector3(x-.06,.26,z),at+Vector3(x+.06,.26,z),.29,.29,IRON,7,WOOD)

static func heap(kit: Kit,at: Vector3,size: Vector3,ink: Color,rng: RandomNumberGenerator,far: bool,role:=0) -> void:
	kit.blob(at-Vector3.UP*size.y*.25,size*Vector3(1,1.2,1),ink,ROCK,0,3,7 if far else 10,rng.randi()%9,.10)
	for i in (3 if far else 9):
		var turn:=rng.randf()*TAU;var r:=rng.randf_range(.45,1.12);var s:=rng.randf_range(.25,.62)
		kit.box(at+Vector3(cos(turn)*r*size.x,maxf(.12,size.y*(.92-r*.8)),sin(turn)*r*size.z),Vector3(s,s*.7,s*.85),ink.lightened(rng.randf()*.16),role,Basis(Vector3(rng.randf(),1,rng.randf()).normalized(),rng.randf()*TAU))

## A hand windlass, then a horse-high frame, then an engine headframe.
static func headframe(kit: Kit,at: Vector3,age: int) -> void:
	var h:=[3.0,3.8,6.4,8.0,10.5][clampi(age,0,4)] as float
	var w:=h*.24
	for x:float in [-1.0,1.0]:
		for z:float in [-1.0,1.0]:kit.beam(at+Vector3(x*w,0,z*w),at+Vector3(x*w*.42,h,z*w*.42),.30 if age<4 else .36,TIMBER if age<4 else IRON,WOOD)
	for level in ([.45] if age<2 else [.3,.6]):
		var s:=w*lerpf(1.0,.42,level)
		for side:float in [-1.0,1.0]:
			kit.beam(at+Vector3(-s,h*level,side*s),at+Vector3(s,h*level,side*s),.20,DARK_TIMBER,WOOD)
			kit.beam(at+Vector3(side*s,h*level,-s),at+Vector3(side*s,h*level,s),.20,DARK_TIMBER,WOOD)
	var wheel:=at+Vector3(0,h+.2,0);var r:=.55+h*.06
	kit.beam(wheel-Vector3(w*.8,0,0),wheel+Vector3(w*.8,0,0),.18,IRON,WOOD)
	for i in 10:
		var a:=Vector3(0,cos(TAU*i/10),sin(TAU*i/10))*r;var b:=Vector3(0,cos(TAU*(i+1)/10),sin(TAU*(i+1)/10))*r
		kit.beam(wheel+a,wheel+b,.17,DARK_TIMBER if age<3 else IRON,WOOD)
		if i%2==0:kit.beam(wheel,wheel+a,.10,DARK_TIMBER,WOOD)
	kit.beam(wheel+Vector3(0,0,r),at+Vector3(0,.4,r*.9),.07,Color("c2a878"),CLOTH)
	kit.box(at+Vector3(0,1.0,r*.9),Vector3(.8,.8,.8),DARK_TIMBER,WOOD)

static func crane(kit: Kit,at: Vector3,age: int) -> void:
	var h:=6.0+minf(age,3)*1.1
	for side:float in [-1.0,1.0]:kit.beam(at+Vector3(side*1.7,0,1.2),at+Vector3(0,h,0),.32,TIMBER,WOOD)
	kit.beam(at+Vector3(0,0,-2.2),at+Vector3(0,h,0),.32,TIMBER,WOOD)
	kit.beam(at+Vector3(1.0,h*.48,-.2),at+Vector3(-4.0,h*1.06,2.4),.28,TIMBER.lightened(.06),WOOD)
	var hook:=at+Vector3(-4.0,h*1.06,2.4)
	kit.beam(hook,hook-Vector3.UP*h*.55,.08,Color("c2a878"),CLOTH)
	kit.box(hook-Vector3.UP*(h*.55+.55),Vector3(1.6,1.0,1.1),Color("e0d7c2"),ROCK)
	kit.pole(at+Vector3(-1.0,1.4,.75),at+Vector3(1.0,1.4,.75),.28,.28,DARK_TIMBER,7,WOOD)

static func scaffold(kit: Kit,at: Vector3,far: bool) -> void:
	for x in 3:
		for z:float in [0.0,1.4]:kit.beam(at+Vector3(x*2.4,0,z),at+Vector3(x*2.4,6.2,z),.17,TIMBER,WOOD)
	for level in 3:
		kit.box(at+Vector3(2.4,1.8+level*1.9,.7),Vector3(5.4,.14,1.5),TIMBER.lightened(.08),WOOD)
		if far:continue
		for i in 5:kit.beam(at+Vector3(.4+level*1.6,1.8*level+.35*i,1.75),at+Vector3(1.0+level*1.6,1.8*level+.35*i,1.75),.07,DARK_TIMBER,WOOD)

static func sledge(kit: Kit,at: Vector3,load_: Color,age: int) -> void:
	for x:float in [-.6,.6]:kit.beam(at+Vector3(x,.22,-1.6),at+Vector3(x,.22,1.7),.22,TIMBER,WOOD)
	for i in 4:kit.box(at+Vector3(0,.38,-1.2+i*.8),Vector3(1.5,.12,.3),TIMBER.lightened(.1),WOOD)
	kit.box(at+Vector3(0,.95,0),Vector3(1.2,1.0,1.9),load_,ROCK)
	if age>=1:
		for x:float in [-.78,.78]:
			for z:float in [-1.0,1.0]:kit.pole(at+Vector3(x-.07,.34,z),at+Vector3(x+.07,.34,z),.40,.40,DARK_TIMBER,8,WOOD)

static func shed(kit: Kit,at: Vector3,size: Vector3,age: int) -> void:
	var wall:=Color("8d6a48") if age<3 else Color("a98f76")
	var roof:=Color("a8854e") if age<2 else Color("7a4b38") if age<4 else Color("5c5a5a")
	kit.box(at+Vector3(0,size.y*.5,0),size,wall,WOOD)
	kit.box(at+Vector3(size.x*.12,size.y*.36,size.z*.5+.02),Vector3(1.0,size.y*.72,.08),VOID,WOOD)
	var h:=size*.5+Vector3(.45,0,.45);var top:=at+Vector3(0,size.y+size.z*.46,0);var y:=at.y+size.y-.08
	var a:=Vector3(at.x-h.x,y,at.z+h.z);var b:=Vector3(at.x+h.x,y,at.z+h.z);var c:=Vector3(at.x+h.x,y,at.z-h.z);var d:=Vector3(at.x-h.x,y,at.z-h.z)
	var left:=Vector3(at.x-h.x,top.y,at.z);var right:=Vector3(at.x+h.x,top.y,at.z)
	kit.quad(a,b,right,left,roof,WOOD);kit.quad(c,d,left,right,roof.darkened(.08),WOOD)
	kit.tri(b,c,right,wall,WOOD);kit.tri(d,a,left,wall,WOOD);kit.quad(d,c,b,a,roof.darkened(.3),WOOD)
	if age>=4:
		kit.pole(at+Vector3(size.x*.34,size.y*.6,-size.z*.2),at+Vector3(size.x*.34,size.y+4.6,-size.z*.2),.55,.40,Color("8f4f3c"),8,ROCK)

static func derrick(kit: Kit,at: Vector3) -> void:
	var h:=13.0
	for x:float in [-1.0,1.0]:
		for z:float in [-1.0,1.0]:kit.beam(at+Vector3(x*1.9,0,z*1.9),at+Vector3(x*.45,h,z*.45),.26,TIMBER,WOOD)
	for level in 5:
		var t:=(level+.5)/5.0;var s:=lerpf(1.9,.45,t)
		for side:float in [-1.0,1.0]:
			kit.beam(at+Vector3(-s,h*t,side*s),at+Vector3(s,h*t,side*s),.17,DARK_TIMBER,WOOD);kit.beam(at+Vector3(side*s,h*t,-s),at+Vector3(side*s,h*t,s),.17,DARK_TIMBER,WOOD)

# ----------------------------------------------------------------------- plants

static func plant(kit: Kit,kind: String,variant: int,far: bool,overview: bool) -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=5+variant*101+kind.hash()%503
	match kind:
		"vine":
			# One span of a trellis, 3.6 m long, heavy with grapes.
			var green:=Color("6f9a35") if overview else Color("5d7a38")
			for x:float in [-1.8,1.8]:kit.box(Vector3(x,.85,0),Vector3(.13,1.7,.13),TIMBER,WOOD)
			if not far:
				for y in [.75,1.25,1.62]:kit.box(Vector3(0,y,0),Vector3(3.6,.035,.035),Color("8c7a5c"),WOOD)
				for x in 3:kit.pole(Vector3(-1.2+x*1.2,0,0),Vector3(-1.1+x*1.2,.95,.04),.075,.05,Color("5b4330"),5,WOOD)
			for i in (3 if far else 6):
				var x:=lerpf(-1.55,1.55,(i+.5)/(3.0 if far else 6.0))
				kit.blob(Vector3(x,1.34+rng.randf()*.16,rng.randf_range(-.08,.08)),Vector3(.75 if far else .44,.50,.40),green.lerp(Color("93b445") if overview else Color("7b8f45"),rng.randf()*.6),LEAF,.02,2 if far else 3,5 if far else 6,i+variant,.22)
			for i in (5 if far else 12):
				var side:=1.0 if i%2 else -1.0
				var at:=Vector3(lerpf(-1.6,1.6,(i+rng.randf())/(5.0 if far else 12.0)),rng.randf_range(.72,1.18) if not far else rng.randf_range(.95,1.5),side*(rng.randf_range(.26,.40) if not far else .46))
				var ink:=Color("7d3fa6").lerp(Color("a0488f"),rng.randf())
				if far:kit.blob(at,Vector3(.27,.36,.22) if overview else Vector3(.19,.27,.16),ink,CLOTH,0,2,5,i,.05)
				else:
					for g in 5:kit.blob(at+Vector3([-.07,.07,0,-.03,.02][g],[.08,.07,0,-.04,-.13][g],[0,.03,.06,-.04,0][g]),Vector3.ONE*.10,ink.lightened(g*.03),CLOTH,0,2,5,g,0)
		"olive","apple","nut","cocoa","mulberry":
			var look:Dictionary={"olive":[Color("8d9c6b"),Color("37402a"),2.0,1.5],"apple":[Color("5f8038"),Color("c0453a"),2.1,1.6],"nut":[Color("6f8b3a"),Color("a8703a"),1.6,1.7],"cocoa":[Color("45682f"),Color("c97a35"),2.0,1.5],"mulberry":[Color("7fa33f"),Color("f3efe2"),1.9,1.6]}
			var row:Array=look[kind];var trunk:float=row[2]*.62
			kit.pole(Vector3.ZERO,Vector3(.12,trunk,0),.22,.14,Color("6d5a45") if kind!="olive" else Color("83786a"),6,WOOD)
			var lumps:=3 if far else 6
			for i in lumps:
				var turn:=TAU*i/lumps+variant;var out:=.0 if i==0 else .85
				var at:=Vector3(cos(turn)*out,trunk+.75+(.65 if i==0 else rng.randf_range(-.1,.35)),sin(turn)*out)
				kit.blob(at,Vector3(1.0,.82,1.0)*(1.15 if i==0 else .86),row[0].lerp(row[0].lightened(.18),rng.randf()),LEAF,.035,2 if far else 3,6 if far else 7,i+variant*3,.20)
			for i in (7 if far else 26):
				var turn:=i*2.4+variant;var y:=rng.randf_range(-.35,.75)
				var r:=sqrt(maxf(.1,1.0-pow((y-.15)*.75,2.0)))*1.62
				var s:=.27 if overview else .15 if far else .115
				kit.blob(Vector3(cos(turn)*r,trunk+.85+y,sin(turn)*r),Vector3(s,s*(1.7 if kind in ["cocoa","mulberry"] else 1.05),s),row[1].lightened(rng.randf()*.12),CLOTH,.03,2,5,i,0)
		"banana":
			kit.pole(Vector3.ZERO,Vector3(.1,2.5,0),.24,.17,Color("8c9a4a"),7,WOOD)
			var leaves:=6 if far else 9
			for i in leaves:
				var turn:=TAU*i/leaves+variant*.7;var out:=Vector3(cos(turn),0,sin(turn));var side:=out.cross(Vector3.UP)
				var base:=Vector3(.1,2.45,0);var mid:=base+out*1.15+Vector3.UP*(.95 if i%2 else .55);var tip:=base+out*2.35+Vector3.UP*(.15 if i%2 else -.35)
				var ink:=Color("7fae3d").lerp(Color("5c9134"),rng.randf())
				kit.leaf(base,mid+side*.40,mid,ink,.05);kit.leaf(base,mid,mid-side*.40,ink.darkened(.07),.05)
				kit.leaf(mid,mid+side*.40,tip,ink,.09);kit.leaf(mid,tip,mid-side*.40,ink.darkened(.07),.09)
			for i in (3 if far else 5):kit.blob(Vector3(.45,2.15-i*.17,.2),Vector3(.27-i*.025,.13,.27-i*.025),Color("f2cf3a"),CLOTH,0,2,7,i,.1)
		"rubber":
			kit.pole(Vector3.ZERO,Vector3(.05,4.2,0),.20,.13,Color("a79f8d"),7,WOOD)
			for i in 3:kit.box(Vector3(.0,1.1+i*.16,.20),Vector3(.30,.05,.05),Color("f7f4ea"),CLOTH,Basis(Vector3.BACK,.5))
			kit.pole(Vector3(.02,.78,.24),Vector3(.02,.98,.24),.10,.14,Color("c96b3e"),6,WOOD)
			for i in (3 if far else 5):
				var turn:=TAU*i/5.0+variant
				kit.blob(Vector3(cos(turn)*.75*(i%4),4.6+.5*(i%3),sin(turn)*.75*(i%4))*Vector3(.5,1,.5),Vector3(1.05,.85,1.05),Color("4f8637").lightened(rng.randf()*.14),LEAF,.05,2 if far else 3,6 if far else 7,i,.2)
		"coffee","tea","pepper":
			var tea:=kind=="tea"
			if kind=="pepper":kit.pole(Vector3.ZERO,Vector3(0,2.7,0),.09,.07,TIMBER,5,WOOD)
			for i in (2 if far else 4):
				var at:=Vector3(rng.randf_range(-.12,.12),.55+i*(.55 if kind=="pepper" else .28),rng.randf_range(-.12,.12))
				kit.blob(at,Vector3(.46,.42,.46) if kind=="pepper" else Vector3(.86,.44,.66) if tea else Vector3(.68-i*.06,.40,.68-i*.06),(Color("8cb63c") if tea else Color("3f7a34")).lightened(rng.randf()*.12),LEAF,.02,2 if far else 3,5 if far else 7,i+variant,.14)
			if not tea:
				var ink:=Color("c8202a") if kind=="coffee" else Color("d8492a")
				for i in (6 if far else 20):
					var turn:=i*2.4;var s:=.20 if overview else .10 if far else .07
					kit.blob(Vector3(cos(turn)*.62,rng.randf_range(.5,1.35) if kind=="coffee" else rng.randf_range(.6,2.3),sin(turn)*.62)*Vector3(1 if kind=="coffee" else .75,1,1 if kind=="coffee" else .75),Vector3.ONE*s,ink,CLOTH,.02,2,5,i,0)
		"cane","wheat","flax":
			var look:Dictionary={"cane":[Color("93a83f"),Color("d9c9b0"),2.9,.06],"wheat":[Color("d9b54a"),Color("e8c65d"),1.05,.022],"flax":[Color("7fa04a"),Color("6f86e0"),.80,.018]}
			var row:Array=look[kind];var count:=(7 if far else 16) if kind=="cane" else (9 if far else 26)
			for i in count:
				var foot:=Vector3(rng.randf_range(-.72,.72),0,rng.randf_range(-.72,.72));var h:float=row[2]*rng.randf_range(.82,1.12)
				var tip:=foot+Vector3(rng.randf_range(-.16,.16)*h,h,rng.randf_range(-.16,.16)*h)
				var w:float=row[3]*(3.0 if far else 1.6);var turn:=rng.randf()*TAU;var side:=Vector3(cos(turn),0,sin(turn))*w
				kit.leaf(foot-side,foot+side,tip,row[0].lightened(rng.randf()*.14),.10)
				if kind=="cane":kit.leaf(foot.lerp(tip,.55),foot.lerp(tip,.62)+Vector3(cos(turn),.25,sin(turn))*.9,tip,row[0].lightened(.1),.13)
				elif kind=="wheat":kit.leaf(tip-side*2.0,tip+side*2.0,tip+Vector3(.05,.24,0),row[1],.12)
				else:
					var s:=.13 if far else .055
					for k in (2 if far else 3):kit.leaf(tip,tip+Vector3(cos(turn+k*2.1),.30,sin(turn+k*2.1))*s,tip+Vector3(cos(turn+k*2.1+1.2),.30,sin(turn+k*2.1+1.2))*s,row[1],.10)
		"dyes":
			# Madder red, woad yellow and indigo in strips: the strip is the variant.
			var ink:=[Color("b04a4a"),Color("d9b84a"),Color("6468b4")][variant%3] as Color
			for i in (5 if far else 11):
				var foot:=Vector3(rng.randf_range(-.6,.6),0,rng.randf_range(-.6,.6));var h:=rng.randf_range(.55,.95)
				var tip:=foot+Vector3(rng.randf_range(-.1,.1),h,rng.randf_range(-.1,.1))
				var side:=Vector3(cos(i*2.4),0,sin(i*2.4))*(.10 if far else .06)
				kit.leaf(foot-side,foot+side,tip,Color("6d9440"),.05)
				kit.blob(tip,Vector3(.24,.20,.24) if far else Vector3(.15,.17,.15),ink.lightened(rng.randf()*.18),CLOTH,.06,2,5,i,.15)

## Furniture of a worked plantation: press house, baskets, a hand cart.
static func farmstead(kind: String,age: int,far: bool,overview: bool) -> ArrayMesh:
	var key:="farm:%s:%d:%s:%s"%[kind,age,far,overview]
	if library.has(key):return library[key]
	var kit:=Kit.new();var rng:=RandomNumberGenerator.new();rng.seed=9
	shed(kit,Vector3(0,0,0),Vector3(6.2,2.8,4.4),mini(age,3))
	var load_:Color={"vine":Color("7d3fa6"),"olive":Color("55602f"),"apple":Color("d8342b"),"nut":Color("a8703a"),"banana":Color("f2cf3a"),"cocoa":Color("e07a24"),"coffee":Color("a3262a"),"tea":Color("6f9a35"),"flax":Color("c9b77a"),"dyes":Color("4a50c8"),"mulberry":Color("f3efe2"),"rubber":Color("f3efe2")}.get(kind,Color("d9b54a"))
	for i in 5:
		var at:=Vector3(-3.0+i*1.05,0,3.5+.3*(i%2))
		kit.pole(at,at+Vector3.UP*.55,.34,.44,Color("a8854e"),8,WOOD);kit.blob(at+Vector3.UP*.56,Vector3(.38,.20,.38),load_,CLOTH,0,2,7,i,.1)
	cart(kit,Vector3(4.6,0,3.2),load_)
	if kind=="vine":
		for i in 4:
			var at:=Vector3(-4.6,.55,-1.4+i*1.0)
			kit.pole(at-Vector3(.55,0,0),at+Vector3(.55,0,0),.45,.45,Color("7c5836"),9,WOOD)
	if kind in ["mulberry","dyes","flax"]:
		# Dyed and raw cloth drying in the wind.
		var inks:=[Color("c33a3f"),Color("efc22e"),Color("4a50c8"),Color("f3efe2")] if kind!="flax" else [Color("e6d9b6"),Color("d8caa2"),Color("f3efe2"),Color("cdbd92")]
		for i in 4:
			var x:=-3.6+i*2.3
			for side:float in [0.0,2.0]:kit.box(Vector3(x+side,1.3,-4.4),Vector3(.12,2.6,.12),TIMBER,WOOD)
			var a:=Vector3(x+.08,2.45,-4.4);var b:=Vector3(x+1.92,2.45,-4.4)
			kit.quad(a-Vector3.UP*1.9,b-Vector3.UP*1.9,b,a,inks[i],CLOTH,.03);kit.quad(a,b,b-Vector3.UP*1.9,a-Vector3.UP*1.9,inks[i],CLOTH,.03)
	library[key]=kit.finish(material(false,overview))
	return library[key]
