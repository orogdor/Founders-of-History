extends RefCounted

const Paint=preload("res://scripts/world_nature_meshes.gd")
static var catalog:Dictionary={}
static var paints:Dictionary={}
var brush:SurfaceTool
var pieces:Array=[]
var origin:=Vector2.ZERO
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
		var textures:Dictionary={"stone":preload("res://assets/painted/nature/limestone.png"),"linen":preload("res://assets/painted/linen.webp"),"wood":preload("res://assets/painted/bark.webp"),"boat":preload("res://assets/painted/wood.webp")}
		paint.set_shader_parameter("pigment",textures.get(layer,textures.stone))
		paint.set_shader_parameter("glow_mode",int({"rune":1,"fire":2,"wisps":3}.get(layer,0)))
		paints[layer]=paint
	mesh.surface_set_material(0,paints[layer])
	pieces.append({"offset":origin,"mesh":mesh,"layer":layer})
	brush=null

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color) -> void:
	Paint.face(brush,a,b,c,color)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color) -> void:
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

func masonry(angle:float,extent:float,h:float,high:float,tone:Color) -> void:
	var a:=Vector3(cos(angle),0,sin(angle))
	var b:=Vector3(cos(angle+extent),0,sin(angle+extent))
	var y:=Vector3.UP*h+Vector3(h*.075,0,0)
	var up:=Vector3(.075,1,0)*high
	var r:=4.6-.055*h
	quad(y+a*r+up,y+b*r+up,y+b*r,y+a*r,tone)
	quad(y+b*(r-1.0)+up,y+a*(r-1.0)+up,y+a*(r-1.0),y+b*(r-1.0),tone.darkened(.28))
	quad(y+a*(r-1.0)+up,y+b*(r-1.0)+up,y+b*r+up,y+a*r+up,tone.lightened(.12))
	quad(y+a*r,y+a*r+up,y+a*(r-1.0)+up,y+a*(r-1.0),tone.darkened(.16))

func draw(kind:String,detail:bool) -> void:
	match kind:
		"tower":
			begin()
			for j in 10:
				for i in 13:
					var a:=TAU*(i+.48*(j%2))/13.0
					if (j<4 and absf(wrapf(a-1.4,-PI,PI))<.56) or (j>6 and sin(a+.8)>.55-.12*(j-7)):continue
					if j==9 and i%3==0:continue
					masonry(a,.47,j*1.35,1.32,Color("85816d").lerp(Color("55684f"),rng.randf()*.65))
			for k in 6:
				var a:=k*TAU/6.
				var at:=Vector3(cos(a)*4.45,0,sin(a)*4.45)
				if k!=1:stone(at+Vector3.UP*.95,Vector3(1.85,1.8,1.5),Color("83917a"))
			limb(Vector3(.5,11,0),Vector3(1,14.4,0),.48,.37,Color("53412d"))
			limb(Vector3(1,14,0),Vector3(1,15,0),.65,2.1,Color("715237"))
			begin(Vector2.ZERO,"linen")
			var flag:=Vector3(1,13.,.6)
			quad(flag,flag+Vector3(3.4,.15,.65),flag+Vector3(3.1,-2.8,.7),flag+Vector3(0,-2.1,0),Color("367580"))
			tri(flag+Vector3(.3,-.4,.1),flag+Vector3(2.4,-.7,.54),flag+Vector3(1.5,-1.7,.37),Color("d4b670"))
			begin(Vector2.ZERO,"fire")
			for i in 6:
				var p:=Vector3(1+cos(i)*1.0,15,sin(i)*.9)
				limb(p,p+Vector3(.4,2.8+.7*sin(i*2),0),.85,.02,Color("ffb644") if i%2 else Color("ff7330"))
		"amber":
			for i in (9 if detail else 5):
				var at:=Vector2(cos(i*2.39),sin(i*2.39))*sqrt(i)*5.8
				begin(at,"wood")
				var h:=rng.randf_range(8.,13.)
				var fork:=Vector3(1.1,h*.52,-.65)
				limb(Vector3.DOWN*.6,fork,1.65,.91,Color("60372c"))
				for k in 5:
					var a:=k*TAU/5.0+.37*i
					var end:=Vector3(cos(a)*3.1,h*(.78+.18*sin(k)),sin(a)*3.1)
					limb(fork,end,.77,.24,Color("744436"))
					var canopy:=end+Vector3.UP*1.4
					stone(canopy,Vector3(3.4,1.8,2.9),Color("87452d").lerp(Color("c28b34"),rng.randf()))
					for leaf in (25 if detail else 8):
						var angle:=rng.randf()*TAU
						var d:=Vector3(cos(angle),rng.randf_range(-.45,.65),sin(angle))
						var base:=canopy+d*rng.randf_range(1.1,3.4)
						var tip:=base+d*rng.randf_range(.8,2.1)+Vector3.DOWN*.3
						var wing:=Vector3(-d.z,.22,d.x)*rng.randf_range(.47,.86)
						var mid:=base.lerp(tip,.5)+Vector3.UP*.35
						var color:=Color("97542c").lerp(Color("ebaf42"),rng.randf())
						tri(base,tip,mid-wing,color)
						tri(base,mid+wing,tip,color.lightened(.08))
				for k in 4:limb(Vector3(0,1.8,0),Vector3(cos(k*1.57)*3.6,.18,sin(k*1.57)*3.6),.85,.11,Color("764930"))
			begin(Vector2(2,7),"wood")
			limb(Vector3(-2,.95,0),Vector3(4,1.4,-5),1.25,1.0,Color("735037"))
			for k in 6:limb(Vector3(-2,1.0,0),Vector3(-3.+cos(k)*2.1,1.8+1.4*sin(k),sin(k)*1.8),.54,.12,Color("614128"))
			begin(Vector2(2,7),"rune")
			for i in 5:stone(Vector3(cos(i)*1.6,.7,sin(i)*1.2),Vector3(.7,1.1,.65),Color("ffae32"))
		"bones":
			for j in (7 if detail else 5):
				begin(Vector2(0,(j-3)*3.7))
				var breadth:=6.4+2.6*sin(PI*(j+1)/9.)
				for side:float in [-1,1]:
					var prev:=Vector3(side*breadth,-.75,0)
					for k in (3 if j in [1,5] and side<0 else 6):
						var a:=PI*.49*(k+1)/6.
						var next:=Vector3(side*(breadth*cos(a)+1.2),sin(a)*breadth*(1.28+.18*sin(j)),-1.7*sin(a)+side*.32*j)
						limb(prev,next,lerpf(1.35,.32,k/6.),lerpf(1.35,.32,(k+1)/6.),Color("c4b994"))
						prev=next
				if detail:stone(Vector3(0,.9,0),Vector3(2.3,1.5,2.5),Color("a99d76"))
			begin(Vector2(1,17))
			stone(Vector3(0,2.2,0),Vector3(4.8,3.1,5.6),Color("c4b994"))
			for side:float in [-1,1]:
				stone(Vector3(side*2.3,3.2,4.3),Vector3(1.35,1.23,.86),Color("52493d"))
				limb(Vector3(side*2.7,2.0,4.9),Vector3(side*3.2,.1,6.1),.68,.11,Color("d7cba8"))
				limb(Vector3(side*3.0,3,-2),Vector3(side*5.2,7,-4),1.2,.09,Color("a69574"))
		"market":
			for i in (4 if detail else 2):
				begin(Vector2((i%2)*12-6,(i/2)*10-5),"linen")
				for side:float in [-1,1]:
					limb(Vector3(0,0,side*3.7),Vector3(0,6.3,side*3.7),.22,.16,Color("593c29"))
					for k in 5:
						var z:float=-4.+k*1.6
						var col:=Color("d99a2e") if (k+i)%3 else Color("963e30")
						var ridge:=Vector3(0,6.1,z)
						var hem:=Vector3(side*4.8,1.35,z)
						if side<0:quad(ridge,hem,hem+Vector3.BACK*1.6,ridge+Vector3.BACK*1.6,col)
						else:quad(ridge+Vector3.BACK*1.6,hem+Vector3.BACK*1.6,hem,ridge,col)
						tri(hem,hem+Vector3.BACK*1.6,hem+Vector3(0,-.7,.8),Color("e4b458"))
					for edge:float in [-4.,4.]:
						limb(Vector3(side*4.8,1.35,edge),Vector3(side*6.2,.12,edge+signf(edge)*.8),.07,.06,Color("b99970"),4)
				quad(Vector3(-3.9,.2,-3.9),Vector3(0,6,-3.9),Vector3(3.9,.2,-3.9),Vector3(0,.2,-3.9),Color("9c632f"))
			begin(Vector2(7,8))
			for j in 5:stone(Vector3(j*.95,.8,0),Vector3(.82,.9,.82),Color("b47340"))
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
			for j in (13 if detail else 5):
				begin(Vector2(cos(j*2.4),sin(j*2.4))*sqrt(j)*5.)
				stone(Vector3.ZERO,Vector3(3.4,.28,2.8),Color("507b71"))
				for k in 5:
					var p:=Vector3(cos(k)*2,.1,sin(k)*1.6)
					var top:=p+Vector3(.38,2.4+.7*sin(k+j),0)
					limb(p,top,.11,.08,Color("81905d"),4)
					limb(top,top+Vector3.UP*.7,.19,.15,Color("994e35"),5)
				if j in [2,7,10]:
					var split:=Vector3(.4,4.6,-.3)
					limb(Vector3.ZERO,split,.50,.31,Color("c5c6a9"))
					limb(split,Vector3(.9,8,.35),.32,.15,Color("c9c4a4"))
					limb(split,Vector3(-1.6,6.9,-.7),.26,.12,Color("b5b69d"))
				if j%2==0:
					begin(origin,"wisps")
					stone(Vector3(0,2.3+.7*sin(j),0),Vector3(.55,.9,.55),Color("8affbd"))
		"cave":
			begin()
			# The arch backs onto the cascade face, with a dark recess below its keystone.
			for i in 9:
				var a:=PI*i/8.
				stone(Vector3(cos(a)*4.1,sin(a)*5.1+.6,0),Vector3(1.6,1.8,2.4),Color("697375"))
			stone(Vector3(0,2.4,-.9),Vector3(3.5,3,.65),Color("172e37"))
			begin(Vector2.ZERO,"rune")
			for i in 5:
				var a:=.28+PI*.78*i/4.
				limb(Vector3(cos(a)*3.8,sin(a)*4.9+.5,1.95),Vector3(cos(a)*3.65,sin(a)*4.9+1.24,2.11),.18,.13,Color("67d1e5"),5)
	finish()
