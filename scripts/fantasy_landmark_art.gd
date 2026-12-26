extends RefCounted

const Paint=preload("res://scripts/world_nature_meshes.gd")
static var catalog:Dictionary={}
static var paints:Dictionary={}
var brush:SurfaceTool
var pieces:Array=[]
var origin:=Vector2.ZERO
const Aside=preload("res://scripts/aside.gd")
var layer:="stone"
var rng:=RandomNumberGenerator.new()

static func models(kind:String,detail:bool) -> Array:
	var key:=kind+str(detail)
	if not catalog.has(key):
		var painter=new()
		painter.rng.seed=kind.hash()
		painter.draw(kind,detail)
		catalog[key]=painter.pieces
	return catalog[key]

func begin(at:=Vector2.ZERO,group:="stone") -> void:
	finish()
	origin=at
	layer=group
	brush=SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> void:
	if brush==null:return
	var mesh:=brush.commit()
	if not paints.has(layer):
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://scripts/fantasy_paint.gdshader")
		# Atlas order: masonry, amber leaves, weave, fossil, slate, bark, peat, water.
		var swatch:int={"leaves":1,"linen":2,"ivory":3,"slate":4,"wood":5,"boat":5,"peat":6,"water":7}.get(layer,0)
		paint.set_shader_parameter("pigment",preload("res://assets/painted/landmarks/uduorg.webp"))
		paint.set_shader_parameter("swatch",float(swatch))
		paint.set_shader_parameter("frequency",[.15,.28,.19,.14,.12,.19,.11,.095][swatch])
		paint.set_shader_parameter("color_mix",[.72,.60,.09,.45,.69,.52,.45,.72][swatch])
		paint.set_shader_parameter("relief",[.46,.12,.09,.32,.50,.29,.26,.06][swatch])
		paint.set_shader_parameter("glow_mode",int({"rune":1,"fire":2,"wisps":3}.get(layer,0)))
		paints[layer]=paint
	mesh.surface_set_material(0,paints[layer])
	pieces.append({"offset":origin,"mesh":mesh,"layer":layer})
	brush=null

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color) -> void:
	Paint.face(brush,a,b,c,color)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color) -> void:
	Aside.breathe()
	tri(a,b,c,color)
	tri(a,c,d,color)

func limb(a:Vector3,b:Vector3,r0:float,r1:float,color:Color,sides:=7) -> void:
	var direction:=(b-a).normalized()
	var u:=direction.cross(Vector3.FORWARD if absf(direction.z)<.87 else Vector3.UP).normalized()
	var v:=direction.cross(u)
	for i in sides:
		var s:=TAU*i/sides
		var t:=TAU*(i+1)/sides
		var p:=u*cos(s)+v*sin(s)
		var q:=u*cos(t)+v*sin(t)
		var tint:=color.darkened(.05+.065*cos(s+.4))
		quad(a+p*r0,a+q*r0,b+q*r1,b+p*r1,tint)
		tri(b,b+p*r1,b+q*r1,tint)

func stone(p:Vector3,size:Vector3,color:Color) -> void:
	var rings:Array=[]
	var phase:=rng.randf()*TAU
	for j in 4:
		var row:Array[Vector3]=[]
		var height:float=[-.87,-.40,.43,.84][j]
		var radius:float=[.46,1.,.88,.47][j]
		for i in 8:
			var a:=phase+TAU*i/8.0+.12*(j%2)
			row.append(p+size*Vector3(cos(a)*radius*rng.randf_range(.85,1.08),height+rng.randf_range(-.10,.10),sin(a)*radius))
		rings.append(row)
		if j>0:
			for i in 8:
				var k:=(i+1)%8
				quad(row[i],row[k],rings[j-1][k],rings[j-1][i],color.darkened(.07*(3-j)+rng.randf_range(0,.1)))
	for i in 8:tri(rings[3][(i+1)%8],rings[3][i],p+Vector3.UP*size.y,color.lightened(.07))

# A continuous skin with elliptical sections. The section normal follows the
# curve so chipped ribs, tusks and flames keep their silhouette from the side.
func sweep(path:Array[Vector3],radii:Array[float],color:Color,sides:=8,depth:=1.0) -> void:
	var previous:Array[Vector3]=[]
	var reference:=Vector3.BACK
	for i in path.size():
		var tangent:=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(tangent.dot(reference))>.92:reference=Vector3.RIGHT
		var side:=tangent.cross(reference).normalized()
		var back:=side.cross(tangent)
		var ring:Array[Vector3]=[]
		for k in sides:
			var a:=TAU*k/sides
			ring.append(path[i]+(side*cos(a)+back*sin(a)*depth)*radii[i])
		if i>0:
			for k in sides:
				var n:=(k+1)%sides
				quad(previous[k],previous[n],ring[n],ring[k],color)
		if i==0 or i==path.size()-1:
			for k in sides:tri(path[i],ring[k],ring[(k+1)%sides],color)
		previous=ring

func leaf_spray(start:Vector3,ray:Vector3,length:float,color:Color) -> void:
	var across:=ray.cross(Vector3.UP).normalized()
	for k in 4:
		var t:=float(k)/4.
		var joint:=start+ray*t*length+Vector3.UP*sin(t*PI)*.35
		for side:float in [-1,1]:
			var end:=joint+(ray*.72+across*side*.68)*length*(.32-.12*t)-Vector3.UP*.15
			var w:=(end-joint).cross(Vector3.UP).normalized()*length*.076
			var ridge:=joint.lerp(end,.48)+Vector3.UP*.12
			var left:=ridge-w-Vector3.UP*.10
			var right:=ridge+w-Vector3.UP*.10
			quad(joint,left,end,ridge,color)
			quad(joint,ridge,end,right,color.lightened(.075))

func canopy_edge(side:float,u:float,v:float,height:float,width:float) -> Vector3:
	# Two suspended hems around a ridge with a shallow catenary between poles.
	return Vector3(side*width*u,lerpf(height,2.4,u)-.52*sin(PI*u)-.48*sin(PI*v),v*8.-4.)

func pool_patch(rx:float,rz:float,phase:float,inner:bool) -> void:
	var previous:=Vector3.ZERO
	var color:=Color("40827e") if inner else Color("857c4e")
	var height:=.25 if inner else .12
	var count:=22
	for i in count+1:
		var a:=i*TAU/count
		var radius:=1.+.14*sin(3.*a+phase)+.10*cos(5.*a-phase)
		var edge:=Vector3(cos(a)*rx*radius,height,sin(a)*rz*radius)
		if i>0:
			tri(Vector3(0,height+.035,0),edge,previous,color)
			if not inner:
				quad(previous,edge,edge*1.09-Vector3.UP*.25,previous*1.09-Vector3.UP*.25,Color("696b42"))
		previous=edge

func draw(kind:String,detail:bool) -> void:
	match kind:
		"amber":
			for i in (8 if detail else 4):
				var at:=Vector2(cos(i*2.39),sin(i*2.39))*sqrt(i)*6.7
				var h:=rng.randf_range(9.,15.)
				var fork:=Vector3(.7,h*.46,-.45)
				begin(at,"wood")
				sweep([Vector3.DOWN*.45,Vector3(-.35,2.2,0),fork,Vector3(.25,h*.93,.6)],[1.16,.85,.58,.22],Color("856142"))
				for k in 5:
					var d:=Vector3(cos(k*1.257+i),0,sin(k*1.257+i))
					sweep([Vector3.UP*1.65,d*1.35+Vector3.UP*.48,d*2.9-Vector3.UP*.12],[.50,.4,.06],Color("8b6746"),5)
				var ends:Array[Vector3]=[]
				for k in 9:
					var angle:=k*2.4+i
					var ray:=Vector3(cos(angle),0,sin(angle))
					var end:=ray*(4.4-.26*k)+Vector3.UP*(h*(.60+.050*k))
					var joint:=fork.lerp(end,.53)+ray*.66-Vector3.UP*.27
					sweep([fork+Vector3.UP*(k*.33),joint,end],[.43,.30,.11],Color("896045"),6)
					for side:float in [-1,1]:
						var twig:=end+ray.rotated(Vector3.UP,side*.88)*1.65+Vector3.UP*.82
						limb(joint,twig,.22,.07,Color("a1784e"),5)
						ends.append(twig)
					ends.append(end+Vector3.UP*.7)
				begin(at,"leaves")
				for end:Vector3 in ends:
					var turns:=6 if detail else 3
					for j in turns:
						var a:=j*TAU/turns+rng.randf_range(-.25,.25)
						var ray:=Vector3(cos(a),rng.randf_range(-.38,.55),sin(a)).normalized()
						var tone:=Color("a67539").lerp(Color("e6c45f"),rng.randf())
						leaf_spray(end-ray*.42,ray,rng.randf_range(2.2,3.8),tone)
				if i%3==0:
					begin(at,"rune")
					for j in 3:
						var pos:=Vector3(.65+.16*j,1.5+.9*j,.57)
						sweep([pos,pos+Vector3.DOWN*.45,pos+Vector3.DOWN*.7],[.11,.22,.07],Color("efa236"),6)
			begin(Vector2(2,7),"wood")
			limb(Vector3(-2,.95,0),Vector3(4,1.4,-5),1.1,.85,Color("776448"))
			begin(Vector2(2,7),"rune")
			for i in 4:stone(Vector3(cos(i)*1.6,.7,sin(i)*1.2),Vector3(.44,.67,.40),Color("efa63a"))
		"bones":
			var count:=8 if detail else 5
			for j in count:
				var t:=float(j)/(count-1)
				begin(Vector2(sin(t*4.)*1.1,lerpf(-12.,12.,t)),"ivory")
				var breadth:=3.6+4.0*sin(.25+PI*.85*t)
				for side:float in [-1,1]:
					var path:Array[Vector3]=[]
					var radii:Array[float]=[]
					var chipped:bool=(j%4==1 and side<0) or (j==0 and side>0)
					var steps:=10 if detail else 6
					for k in steps+1:
						var u:=float(k)/steps*(.59 if chipped else 1.)
						var a:=PI*(.02+u*.88)
						path.append(Vector3(side*(1.1+breadth*sin(a)),.42+breadth*(1.-cos(a))*.69+side*.4*sin(a),-.8-u*(2.8-1.65*t)+side*.38))
						radii.append(lerpf(.92,.12,u)+.18*exp(-16.*u))
					sweep(path,radii,Color("c4b998").lerp(Color("a7a48a"),.2+.22*cos(j)),7,.80)
				stone(Vector3(0,.84,0),Vector3(1.7,1.30,1.82),Color("b1a68b"))
				limb(Vector3(0,1.15,.42),Vector3(.16,2.45,-.58),.67,.22,Color("c0b89b"),6)
			begin(Vector2(0,15),"ivory")
			stone(Vector3(0,2.75,-.8),Vector3(3.6,2.4,2.95),Color("bfb697"))
			# Paired brow and cheek bones leave open eye sockets above the jaw.
			for side:float in [-1,1]:
				sweep([Vector3(side*2.7,3.8,-1.),Vector3(side*3.35,4.,1.),Vector3(side*2.35,3.44,2.95),Vector3(side*1.0,2.45,4.6)],[.84,.79,.53,.45],Color("d1c6a5"),8)
				sweep([Vector3(side*2.85,2.2,-1.),Vector3(side*3.45,1.55,1.95),Vector3(side*2.2,2.45,3.1)],[.68,.54,.42],Color("bcae8c"))
				sweep([Vector3(side*2.55,1.7,-1.),Vector3(side*2.2,.7,2.8),Vector3(side*.55,.76,5.25)],[.73,.54,.39],Color("bdaf8e"))
				sweep([Vector3(side*2.4,3.75,-1.7),Vector3(side*3.85,4.85,-2.8),Vector3(side*4.6,6.35,-4.0),Vector3(side*4.4,7.,-5.3)],[.94,.72,.4,.07],Color("a69c7d"),8)
				for j in 4:
					var pos:=Vector3(side*(2.2-j*.34),2.25,2.5+j*.61)
					limb(pos,pos+Vector3(.05,-.65,.18),.26,.04,Color("ddd0a9"),5)
			stone(Vector3(0,2.7,2.32),Vector3(1.05,.82,2.65),Color("c8be9f"))
		"market":
			for i in (4 if detail else 2):
				var at:=Vector2((i%2)*12.-6.+sin(i)*1.3,floori(i/2.)*10.-5.)
				var height:=6.0+.85*cos(i*2.7)
				var width:=4.1+.65*cos(i*1.6)
				var dye:Color=[Color("ac6843"),Color("55827f"),Color("987647"),Color("925654")][i]
				begin(at,"wood")
				for end:float in [-4.,4.]:
					limb(Vector3(0,-.2,end),Vector3(0,height+.5,end),.23,.15,Color("71583f"))
					for side:float in [-1,1]:
						var hem:=Vector3(side*width,2.4,end)
						limb(hem,Vector3(side*(width+1.35),.12,end+signf(end)*.8),.07,.05,Color("bea77c"),4)
				begin(at,"linen")
				for side:float in [-1,1]:
					for row in 5:
						var v:=row/5.
						var next:=(row+1)/5.
						for col in 4:
							var u:=col/4.
							var far:=(col+1)/4.
							quad(canopy_edge(side,u,v,height,width),canopy_edge(side,far,v,height,width),canopy_edge(side,far,next,height,width),canopy_edge(side,u,next,height,width),dye.lightened(.025*(row%2)))
							# Two warp stripes follow the same sag as the cloth.
							if row in [1,3]:
								var stripe:=v+.033
								var lift:=Vector3.UP*.021
								quad(canopy_edge(side,u,v,height,width)+lift,canopy_edge(side,far,v,height,width)+lift,canopy_edge(side,far,stripe,height,width)+lift,canopy_edge(side,u,stripe,height,width)+lift,Color("c5a571"))
						var a:=canopy_edge(side,1.,v,height,width)
						var b:=canopy_edge(side,1.,next,height,width)
						quad(a,b,b-Vector3.UP*.43,a-Vector3.UP*.43,Color("c9ac76"))
						tri(a-Vector3.UP*.43,b-Vector3.UP*.43,(a+b)*.5-Vector3.UP*1.,dye)
				if detail:
					# Dyed front valance with a contrasting woven lozenge.
					var rail:=Vector3(0,height-.13,4.05)
					for side:float in [-1,1]:
						var end:=canopy_edge(side,1.,1.,height,width)+Vector3.BACK*.05
						quad(rail,end,end-Vector3.UP*.58,rail-Vector3.UP*.58,Color("cfb47d"))
						var mid:=rail.lerp(end,.48)-Vector3.UP*.25+Vector3.BACK*.025
						quad(mid-Vector3.RIGHT*.32,mid+Vector3.UP*.17,mid+Vector3.RIGHT*.32,mid-Vector3.UP*.17,dye)
			begin(Vector2(7,8),"wood")
			for j in 5:
				var p:=Vector3((j%3)*1.45,.05,floori(j/3.)*1.35)
				limb(p,p+Vector3.UP*1.32,.56,.67,Color("ae8759"),10)
				limb(p+Vector3.UP*.94,p+Vector3.UP*1.06,.68,.69,Color("705b44"),10)
				stone(p+Vector3.UP*1.36,Vector3(.58,.22,.59),Color("998c59") if j%2 else Color("b76b42"))
			begin(Vector2(-3,6),"wood")
			for side:float in [-1,1]:
				limb(Vector3(side*2.7,0,0),Vector3(side*2.7,1.8,0),.24,.19,Color("584333"))
			limb(Vector3(-3.2,1.9,0),Vector3(3.2,1.9,0),.55,.55,Color("a77b51"))
			for j in 6:stone(Vector3(j*.85-2.2,2.4,.15),Vector3(.4,.42,.4),Color("cea24e"))
			for j in 3:
				begin(Vector2(-8.+j*5,4.0+cos(j)*2),"linen")
				limb(Vector3.UP*.15,Vector3.UP*2.4,1.0,.38,Color("468184") if j%2 else Color("965239"))
				stone(Vector3(0,2.85,0),Vector3(.49,.55,.49),Color("ba8868"))
				stone(Vector3(0,3.18,-.03),Vector3(.65,.28,.62),Color("694936"))
			begin(Vector2(2,13))
			for j in 7:stone(Vector3(cos(j)*1.3,.25,sin(j)*1.3),Vector3(.48,.4,.45),Color("72695c"))
			begin(Vector2(2,13),"rune")
			for j in 4:limb(Vector3(cos(j)*.53,.2,sin(j)*.45),Vector3(cos(j)*.42,1.7+.3*sin(j),sin(j)*.38),.53,.04,Color("ee9631"))
			begin(Vector2.ZERO,"boat")
			for i in 12:
				var t:=float(i)/12.
				var u:=float(i+1)/12.
				var width_a:=sin(t*PI)*1.65+.08
				var width_b:=sin(u*PI)*1.65+.08
				var y0:=.85+1.6*pow(absf(t*2.-1.),3.)
				var y1:=.85+1.6*pow(absf(u*2.-1.),3.)
				for side:float in [-1,1]:
					var a:=Vector3(side*width_a,y0,t*12.-6.)
					var b:=Vector3(side*width_b,y1,u*12.-6.)
					quad(a,b,Vector3(0,-.25,b.z),Vector3(0,-.25,a.z),Color("875238"))
					limb(a,b,.15,.15,Color("338586"),5)
				if i in [3,6,9]:limb(Vector3(-width_a,.75,t*12.-6.),Vector3(width_a,.75,t*12.-6.),.19,.19,Color("b48e5a"))
			limb(Vector3(-2.6,.1,1),Vector3(.9,2.2,-2.5),.13,.1,Color("d4a36a"))

		"marsh":
			var spreads:=[Vector2(0,0),Vector2(-5,-1),Vector2(4,3),Vector2(-7,-6),Vector2(8,5),Vector2(-12,-7),Vector2(13,9)]
			for j in (spreads.size() if detail else 5):
				var at:Vector2=spreads[j]
				var rx:=4.2+1.5*cos(j*2.6)
				var rz:=3.6+1.0*sin(j*2.3)
				begin(at,"peat")
				pool_patch(rx,rz,j,false)
				begin(at,"water")
				pool_patch(rx*.83,rz*.78,j,true)
				begin(at,"wood")
				for k in (13 if detail else 6):
					var a:=.5+.13*k+.48*j
					var p:=Vector3(cos(a)*rx*.94,.08,sin(a)*rz*.87)
					var top:=p+Vector3(.44*sin(k),1.25+1.0*sin(k*2.5+j),.24)
					limb(p,top,.061,.039,Color("8b905d"),4)
					if k%3==0:limb(top,top+Vector3.UP*.46,.12,.09,Color("855537"),5)
					var tip:=p+Vector3(cos(k)*.85,.94+.47*cos(k),sin(k)*.82)
					tri(p,p+Vector3(.22,.6,0),tip,Color("7c915c"))
				if j in [1,5]:
					var split:=Vector3(.8,2.8,-1.7)
					sweep([Vector3(0,-.25,-2.),split,Vector3(-.2,4.9,-1.25),Vector3(.45,6.1,-.9)],[.47,.38,.22,.075],Color("9b9580"))
					limb(split,Vector3(2.15,4.6,-2.),.25,.085,Color("958b74"))
				if j%2==0:
					begin(at,"wisps")
					var p:=Vector3(.8,2.5+.64*cos(j),-.55)
					sweep([p-Vector3.UP*.55,p,p+Vector3(.18,.5,0),p+Vector3(.09,.92,.07)],[.045,.34,.18,.025],Color("95e6bd"),8)
					for k in 3:
						var m:=p+Vector3(.64*cos(k*2.+j),.32*k-.68,.59*sin(k*2.+j))
						stone(m,Vector3(.105,.14,.10),Color("cadfa3"))
	finish()
