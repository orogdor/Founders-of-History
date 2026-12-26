extends RefCounted
## What grows in a yard: fruit trees with real leaves, vegetables in rows, bean poles,
## flower borders and planted jars. One cached mesh for each kind, so a street of gardens
## costs a few draw calls.
const Aside=preload("res://scripts/aside.gd")
const Trees=preload("res://scripts/painted_tree_models.gd")
## species of the crown, tint of the leaves, size against the wild tree, fruit
const FRUIT:={"apple":["orchard","96ab58",.66,"c23a22"],"plum":["orchard","7f9654",.62,"5a2c58"],"olive":["olive","a0a888",.43,"4a4a34"]}
const EARTH:=Color("6b4c34")
static var barks:={}
var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray()
var r:=RandomNumberGenerator.new()

static func make(kind:String,wet:Material)->ArrayMesh:
	var k=load("res://scripts/garden_plants.gd").new()
	k.r.seed=hash(kind)
	if FRUIT.has(kind):return k.tree(kind,wet)
	match kind:
		"kitchen":k.kitchen()
		"beans":k.beans()
		"border":k.border()
		"vine":k.arbour()
		"urn":k.jar(Vector3.ZERO,1.3,Color("a85a38"),0)
		"jars":
			k.jar(Vector3.ZERO,1.3,Color("a85a38"),0)
			k.jar(Vector3(.45,0,.37),1.04,Color("b98a5c"),1)
		_:return null
	return k.commit(ArrayMesh.new(),wet)

func commit(mesh:ArrayMesh,mat:Material)->ArrayMesh:
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c
	if mesh.get_surface_count()==0:
		# From the town view a bed keeps simpler versions of itself.
		var raw:=ArrayMesh.new();raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var tool:=SurfaceTool.new();tool.create_from(raw,0);tool.index()
		mesh=preload("res://scripts/heritage_fittings.gd").lighter(tool.commit())
	else:mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	return mesh

func tri(a:Vector3,b:Vector3,d:Vector3,tone:Color,up:Vector3,up2:=Vector3.ZERO,up3:=Vector3.ZERO)->void:
	if (b-a).cross(d-a).dot(up)>0.:
		var p:=b;b=d;d=p
		p=up2;up2=up3;up3=p
	v.append(a);v.append(b);v.append(d)
	n.append(up);n.append(up2 if up2!=Vector3.ZERO else up);n.append(up3 if up3!=Vector3.ZERO else up)
	c.append(tone);c.append(tone);c.append(tone)

func tint(tone:Color,spread:=.12)->Color:
	return tone*r.randf_range(1.-spread,1.+spread)

## A leaf that rises from its root and bends over; cupped along the midrib.
func leaf(root:Vector3,dir:Vector3,long:float,wide:float,rise:float,fall:float,tone:Color,cup:=.18,parts:=3)->void:
	Aside.breathe()
	var side:=dir.cross(Vector3.UP).normalized()
	var last:=root;var last_w:=wide*.18
	for i in parts:
		var t:=(i+1.)/parts
		var p:=root+dir*long*t+Vector3.UP*(rise*t-fall*t*t)
		var w:=wide*sin(PI*minf(1.,t*.80+.14)) if i<parts-1 else .004
		var along:=(p-last).normalized()
		var up:=side.cross(along).normalized()
		if up.y<0.:up=-up
		for s:float in [1.,-1.]:
			var a:=last+side*s*last_w+up*last_w*cup;var b:=p+side*s*w+up*w*cup
			var face_n:=(up-side*s*.45).normalized()
			var shade:=tone if s>0. else tone.darkened(.08)
			tri(last,a,b,shade.darkened(.10*(1.-t)),up,face_n,face_n)
			tri(last,b,p,shade,up,face_n,up)
		last=p;last_w=w

func blade(root:Vector3,dir:Vector3,long:float,wide:float,high:float,tone:Color)->void:
	Aside.breathe()
	var side:=dir.cross(Vector3.UP).normalized()*wide
	var a:=root;var up:=(Vector3.UP+dir*.5).normalized()
	for i in 3:
		var t:=(i+1)/3.
		var b:=root+dir*long*t*t+Vector3.UP*high*(t-.22*t*t*t)
		var w0:=1.-(i/3.)*.55;var w1:=0. if i==2 else 1.-t*.55
		tri(a-side*w0,a+side*w0,b+side*w1,tone.lightened(.05*i),up)
		if w1>0.:tri(a-side*w0,b+side*w1,b-side*w1,tone.lightened(.05*i),up)
		a=b

func bloom(at:Vector3,out:Vector3,size:float,petals:int,tone:Color,heart:Color)->void:
	var x:=out.cross(Vector3.UP if absf(out.y)<.95 else Vector3.RIGHT).normalized();var y:=x.cross(out)
	for i in petals:
		var a:=TAU*i/petals;var ray:=x*cos(a)+y*sin(a);var side:=out.cross(ray)
		var shade:=tone.darkened(.10*(i%2))
		tri(at+ray*size*.12,at+ray*size*.68+side*size*.36+out*size*.22,at+ray*size+out*size*.14,shade,out)
		tri(at+ray*size*.12,at+ray*size+out*size*.14,at+ray*size*.68-side*size*.36+out*size*.22,shade,out)
	for i in 5:
		var a:=TAU*i/5.;var b:=TAU*(i+1)/5.
		tri(at+out*size*.17,at+(x*cos(a)+y*sin(a))*size*.24+out*size*.08,at+(x*cos(b)+y*sin(b))*size*.24+out*size*.08,heart,out)

func rod(a:Vector3,b:Vector3,ra:float,rb:float,tone:Color,sides:=6)->void:
	Aside.breathe()
	var axis:=(b-a).normalized()
	var x:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized();var y:=axis.cross(x)
	for i in sides:
		var p:=x*cos(TAU*i/sides)+y*sin(TAU*i/sides);var q:=x*cos(TAU*(i+1)/sides)+y*sin(TAU*(i+1)/sides)
		tri(a+p*ra,b+p*rb,b+q*rb,tone,p,p,q);tri(a+p*ra,b+q*rb,a+q*ra,tone,p,q,q)
		if rb>.004:tri(b,b+q*rb,b+p*rb,tone.lightened(.12),axis)

func ball(at:Vector3,size:Vector3,tone:Color,sides:=7,rows:=4)->void:
	Aside.breathe()
	for j in rows:
		for i in sides:
			var q:=[]
			for e:Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var a:=TAU*e.x/sides;var b:=PI*e.y/rows
				q.append(Vector3(sin(b)*cos(a),cos(b),sin(b)*sin(a)))
			if j>0:tri(at+q[0]*size,at+q[1]*size,at+q[2]*size,tone,q[0],q[1],q[2])
			if j<rows-1:tri(at+q[0]*size,at+q[2]*size,at+q[3]*size,tone,q[0],q[2],q[3])

# --------------------------------------------------------------------- trees
func tree(kind:String,wet:Material)->ArrayMesh:
	var form:Array=FRUIT[kind]
	var wild:=Trees.mesh_for(form[0],2 if kind=="plum" else 1,"near") as ArrayMesh
	var arrays:=wild.surface_get_arrays(0)
	var at:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var paint:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var size:float=form[2]
	var leaves:=PackedVector3Array()
	for i in at.size():
		var leafy:=paint[i].a>.5
		# Pruned to its bed: a little narrower than in the open orchard, with a shallow root.
		var p:=at[i]*Vector3(size,size*1.18,size)
		p.y=maxf(p.y,-.12)
		at[i]=p
		if leafy:leaves.append(p)
	arrays[Mesh.ARRAY_VERTEX]=at
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not barks.has(kind):
		var mat:=Trees.tree_material(form[0]).duplicate() as ShaderMaterial
		mat.set_shader_parameter("foliage_tint",Color(form[1]))
		barks[kind]=mat
	result.surface_set_material(0,barks[kind])
	var mid:=Vector3.ZERO
	for p in leaves:mid+=p
	mid/=maxf(1.,leaves.size())
	for i in (46 if kind!="olive" else 30):
		var p:=leaves[r.randi()%leaves.size()]
		p=mid+(p-mid)*r.randf_range(.86,1.0)+Vector3.DOWN*.05
		var wide:=.038 if kind=="apple" else .034 if kind=="plum" else .024
		ball(p,Vector3(wide,wide*(1.05 if kind!="plum" else 1.25),wide),tint(Color(form[3]).lerp(Color("c9a43c"),r.randf()*.35 if kind=="apple" else 0.),.14),6,4)
	return commit(result,wet)

# ---------------------------------------------------------------------- beds
## Dug earth drawn up in ridges inside a low edging.
func plot(length:float,width:float,ridges:int,woven:bool)->void:
	var nx:=18;var nz:=ridges*4
	var shape:=func(i:int,j:int)->Vector3:
		var x:=length*(float(i)/nx-.5);var z:=width*(float(j)/nz-.5)
		var h:=.075+.045*cos(TAU*ridges*(z/width+.5)+PI)+.012*sin(i*2.7+j*1.9)+.01*sin(i*5.1-j*3.3)
		if j==0 or j==nz or i==0 or i==nx:h=-.05
		return Vector3(x,h,z)
	for i in nx:
		for j in nz:
			var p:Vector3=shape.call(i,j);var q:Vector3=shape.call(i,j+1);var s:Vector3=shape.call(i+1,j+1);var t:Vector3=shape.call(i+1,j)
			var up:=(q-p).cross(t-p).normalized()
			var tone:=EARTH*(.80+.24*clampf(p.y/.12,0.,1.)+r.randf()*.10)
			tri(p,q,s,tone,up);tri(p,s,t,tone.darkened(.03),up)
	var corners:=[Vector3(-length*.5,0,-width*.5),Vector3(length*.5,0,-width*.5),Vector3(length*.5,0,width*.5),Vector3(-length*.5,0,width*.5)]
	for e in 4:
		var a:Vector3=corners[e];var b:Vector3=corners[(e+1)%4]
		var long:=a.distance_to(b);var axis:=a.direction_to(b);var out:=Vector3(axis.z,0,-axis.x)
		if woven:
			var m:=maxi(2,roundi(long/.24))
			for i in m+1:
				var p:=a.lerp(b,float(i)/m)
				rod(p-Vector3.UP*.05,p+Vector3.UP*r.randf_range(.20,.26),.016,.012,tint(Color("7d6248")),5)
				if i==m:break
				var q:=a.lerp(b,float(i+1)/m)
				for k in 5:
					var s:=.017 if (i+k)%2==0 else -.017
					rod(p+out*s+Vector3.UP*(.025+k*.034),q-out*s+Vector3.UP*(.025+k*.034),.015,.015,tint(Color("96785a").darkened(.05*(k%3))),4)
		else:
			var x:=0.
			while x<long:
				var wide:=r.randf_range(.10,.21)
				ball(a+axis*(x+wide*.5)+Vector3.UP*.02,Vector3(wide*.56,r.randf_range(.055,.095),wide*.56).lerp(Vector3.ONE*.07,.3),tint(Color("857c6b"),.16),7,4)
				x+=wide*.93

func cabbage(at:Vector3,size:float)->void:
	var tone:=tint(Color("6f9a72"),.08)
	for ring in 3:
		var count:=[7,6,5][ring] as int
		for i in count:
			var a:=TAU*(i+ring*.5)/count+r.randf()*.3
			leaf(at,Vector3(cos(a),0,sin(a)),size*[.27,.19,.10][ring],size*[.105,.09,.07][ring],size*[.13,.20,.21][ring],size*[.07,.05,-.02][ring],tone.lightened(.10*ring+r.randf()*.05),.35)
	ball(at+Vector3.UP*size*.13,Vector3(.075,.07,.075)*size,tone.lightened(.26),7,4)

func lettuce(at:Vector3,size:float)->void:
	for i in 13:
		var a:=i*2.4
		leaf(at,Vector3(cos(a),0,sin(a)),size*(.20-.009*i),size*.07,size*(.07+.013*i),size*.05,tint(Color("93b04c") if i<8 else Color("b3c765"),.08),.25)

func leek(at:Vector3,size:float)->void:
	rod(at,at+Vector3.UP*.10*size,.018,.016,Color("d8dcc0"),6)
	for i in 7:
		var a:=PI*(i%2)+r.randf_range(-.4,.4)
		blade(at+Vector3.UP*.08*size,Vector3(cos(a),0,sin(a)),size*r.randf_range(.10,.26),.017,size*r.randf_range(.30,.46),tint(Color("587f5c")))

func carrot(at:Vector3,size:float)->void:
	for i in 9:
		var a:=i*2.4+r.randf()*.4;var dir:=Vector3(cos(a),0,sin(a))
		var tip:=at+dir*size*r.randf_range(.10,.19)+Vector3.UP*size*r.randf_range(.18,.30)
		var tone:=tint(Color("6d9440"))
		blade(at,dir,.13*size,.006,.24*size,tone.darkened(.1))
		for j in 5:
			var p:=at.lerp(tip,.35+.15*j)+Vector3.UP*.02
			var side:=dir.rotated(Vector3.UP,1.1 if j%2 else -1.1)
			leaf(p,(side+dir*.4).normalized(),size*.075,size*.018,size*.03,size*.02,tone,.1,2)

func kitchen()->void:
	plot(2.85,1.18,3,true)
	for i in 6:cabbage(Vector3(-1.16+i*.465,.105,-.39+r.randf_range(-.02,.02)),r.randf_range(.78,1.0))
	for i in 15:leek(Vector3(-1.28+i*.183,.105,r.randf_range(-.03,.03)),r.randf_range(.8,1.05))
	for i in 4:lettuce(Vector3(-1.2+i*.30,.105,.39),r.randf_range(.85,1.1))
	for i in 8:carrot(Vector3(-.02+i*.18,.105,.39+r.randf_range(-.025,.025)),r.randf_range(.9,1.15))

func beans()->void:
	plot(2.85,1.18,2,true)
	for i in 5:
		var x:=float(i)*.62-1.24
		for s:float in [-1.,1.]:
			var foot:=Vector3(x+r.randf_range(-.03,.03),.05,.30*s)
			var top:=Vector3(x+r.randf_range(-.04,.04),1.62,-.045*s)
			rod(foot,top,.019,.013,tint(Color("8a6f50")),6)
			var turn:=r.randf()*TAU
			for j in 26:
				var t:=.04+.92*j/26.
				var p:=foot.lerp(top,t)
				var a:=turn+j*1.9;var dir:=Vector3(cos(a),0,sin(a))
				leaf(p+dir*.02,dir,r.randf_range(.11,.17)*(1.15-.4*t),.055*(1.2-.4*t),.05,.07,tint(Color("5f8a3a").lerp(Color("86a84c"),t*.6)),.2)
				if j%6==3:bloom(p+dir*.10+Vector3.UP*.03,dir,.030,4,Color("d9583c") if i%2 else Color("efe4d2"),Color("e8c25a"))
				if j%7==5:rod(p+dir*.07,p+dir*.09+Vector3.DOWN*.13,.007,.004,Color("7fa04a"),5)
	rod(Vector3(-1.36,1.60,0),Vector3(1.36,1.62,0),.020,.016,Color("8a6f50"),6)
	for i in 7:lettuce(Vector3(-1.2+i*.4,.10,0.),r.randf_range(.7,.95))

func stem(at:Vector3,high:float,lean:Vector3,tone:Color,leaves:int,long:float)->Vector3:
	var top:=at+Vector3.UP*high+lean
	rod(at,top,.009,.005,tone.darkened(.12),4)
	for i in leaves:
		var t:=(i+.4)/leaves*.86
		var a:=i*2.4+at.x*7.
		leaf(at.lerp(top,t),Vector3(cos(a),0,sin(a)),long*(1.15-t*.6),long*.24,long*.35,long*.45,tint(tone),.15)
	return top

func border()->void:
	plot(2.15,.58,1,false)
	for i in 5:
		var at:=Vector3(-.88+i*.44+r.randf_range(-.05,.05),.08,-.13+r.randf_range(-.04,.04))
		var tone:=[Color("cf5a78"),Color("e8d9e4"),Color("8a3f64"),Color("e0a0b0"),Color("d98a4a")][i] as Color
		for k in 2:
			# Mallows at the back carry flowers along the stem.
			var high:=r.randf_range(.72,1.10)
			var foot:=at+Vector3(k*.09-.045,0,k*.05)
			var top:=stem(foot,high,Vector3(r.randf_range(-.07,.07),0,r.randf_range(-.05,.05)),Color("5f8340"),9,.16)
			for j in 8:
				var t:=.48+.06*j;var a:=j*2.1+k
				var dir:=Vector3(cos(a),.25,sin(a)).normalized()
				bloom(foot.lerp(top,t)+dir*.035,dir,.058*(1.3-t*.75),5,tint(tone,.07),Color("e9d27a"))
	for i in 7:
		var at:=Vector3(-.92+i*.31,.09,.12+r.randf_range(-.03,.03))
		if i%2==0:
			for k in 6:
				var a:=k*1.05+r.randf();var dir:=Vector3(cos(a),0,sin(a))
				var top:=stem(at,r.randf_range(.17,.26),dir*.11,Color("6d8f45"),3,.09)
				bloom(top,(Vector3.UP+dir*.5).normalized(),.044,8,tint(Color("eba23a") if i%4==0 else Color("f3ecd8"),.06),Color("8a5a24") if i%4==0 else Color("e8b93e"))
		else:
			for k in 11:
				var a:=k*2.4;var dir:=Vector3(cos(a),0,sin(a));var out:=.02+.010*k
				var foot:=at+dir*out*.4;var top:=foot+dir*out+Vector3.UP*r.randf_range(.24,.34)
				rod(foot,top,.004,.003,Color("7d9068"),3)
				for j in 4:ball(foot.lerp(top,.72+.10*j),Vector3(.012,.017,.012)*(1.2-.15*j),tint(Color("8672b4"),.10),5,3)

## Poles tied into a shady walk, roofed by one old vine.
func arbour()->void:
	var bark:=Color("7a6147");var pole:=Color("8d7453")
	for x:float in [-1.05,1.05]:
		for z:float in [-.62,.62]:rod(Vector3(x,-.05,z),Vector3(x+r.randf_range(-.03,.03),2.02,z),.045,.036,tint(pole),7)
	for z:float in [-.62,.62]:rod(Vector3(-1.32,2.02,z),Vector3(1.32,2.04,z),.036,.030,tint(pole),6)
	for i in 8:rod(Vector3(-1.2+i*.343,2.07,-.88),Vector3(-1.2+i*.343+r.randf_range(-.04,.04),2.08,.88),.022,.017,tint(pole),5)
	for k in 2:
		var x:=-1.05+2.1*k;var z:=.62-1.24*k
		var last:=Vector3(x+.10,-.03,z+.06)
		for i in 9:
			var t:=(i+1)/9.
			var p:=Vector3(x+.10*cos(t*7.),2.06*t,z+.10*sin(t*7.))
			rod(last,p,.040-.018*t,.038-.018*t,bark,6)
			if i>3:
				for j in 5:
					var a:=j*1.4+i;var dir:=Vector3(cos(a),0,sin(a))
					leaf(p,dir,.15,.075,.05,.06,tint(Color("6f9440")),.2)
			last=p
		for i in 5:
			var from:=Vector3(x,2.07,z)
			var to:=Vector3(-x*r.randf_range(.1,1.),2.13,z*r.randf_range(-1.2,1.2))
			rod(from,to,.015,.006,bark,4)
	for i in 330:
		var at:=Vector3(r.randf_range(-1.36,1.36),2.10+r.randf()*.13,r.randf_range(-.96,.96))
		if sin(at.x*3.1+1.)*cos(at.z*4.3)<-.62:continue
		var a:=r.randf()*TAU;var dir:=Vector3(cos(a),0,sin(a))
		leaf(at,dir,r.randf_range(.15,.22),.082,.05,r.randf_range(.04,.14),tint(Color("638a39").lerp(Color("93ab4e"),r.randf()*.7)),.2,2)
	for i in 16:
		var at:=Vector3(r.randf_range(-1.1,1.1),1.98,r.randf_range(-.75,.75))
		for j in 9:ball(at+Vector3(r.randf_range(-.032,.032)*(1.-j*.09),-.022*j,r.randf_range(-.032,.032)*(1.-j*.09)),Vector3.ONE*.024,tint(Color("5a3a6a"),.15),5,3)
	for z:float in [-.94,.94]:
		for i in 12:
			var x:=-1.25+i*.23+r.randf_range(-.06,.06);var last:=Vector3(x,2.08,z)
			for j in 2+r.randi()%3:
				var p:=last+Vector3(r.randf_range(-.04,.04),-.11,r.randf_range(-.02,.03)*signf(z))
				leaf(p,Vector3(r.randf_range(-.6,.6),0,signf(z)).normalized(),.13,.07,.02,.10,tint(Color("769a44")),.2,2)
				last=p

# ---------------------------------------------------------------------- jars
func jar(at:Vector3,s:float,clay:Color,plant:int)->void:
	var line:=[[.085,0.],[.12,.02],[.165,.12],[.200,.24],[.212,.33],[.200,.42],[.165,.49],[.140,.525],[.150,.555],[.166,.570],[.162,.585],[.142,.580],[.130,.545],[.0,.535]]
	var sides:=18
	for j in line.size()-1:
		var band:=clay
		if j in [4,5]:band=clay.lerp(Color("e6d3ae"),.62)
		if j==3 or j==6:band=clay.darkened(.28)
		if j==12:band=EARTH
		var d:=Vector2(line[j+1][1]-line[j][1],line[j][0]-line[j+1][0]).normalized()
		var k0:=Vector2(line[j][1]-line[maxi(0,j-1)][1],line[maxi(0,j-1)][0]-line[j][0]).normalized() if j>0 else d
		var k1:=Vector2(line[mini(j+2,line.size()-1)][1]-line[j+1][1],line[j+1][0]-line[mini(j+2,line.size()-1)][0]).normalized() if j<line.size()-2 else d
		var n0:=(d+k0).normalized() if (d+k0).length()>.1 else d;var n1:=(d+k1).normalized() if (d+k1).length()>.1 else d
		for i in sides:
			var a:=TAU*i/sides;var b:=TAU*(i+1)/sides
			var p:=Vector3(cos(a),0,sin(a));var q:=Vector3(cos(b),0,sin(b))
			var tone:=band*(1.+.05*sin(a*2.+j))
			var y0:=Vector3.UP*float(line[j][1])*s;var y1:=Vector3.UP*float(line[j+1][1])*s
			var r0:=float(line[j][0])*s;var r1:=float(line[j+1][0])*s
			var u0:=(p*n0.x+Vector3.UP*n0.y);var u1:=(q*n0.x+Vector3.UP*n0.y);var u2:=(q*n1.x+Vector3.UP*n1.y);var u3:=(p*n1.x+Vector3.UP*n1.y)
			tri(at+p*r0+y0,at+q*r1+y1,at+q*r0+y0,tone,u0,u2,u1)
			tri(at+p*r0+y0,at+p*r1+y1,at+q*r1+y1,tone,u0,u3,u2)
	for side:float in [-1.,1.]:
		var last:=Vector3.ZERO
		for i in 6:
			var t:=i/5.
			var p:=at+Vector3(side*(.155+.085*sin(PI*t)),.53-.20*t,0)*s
			if i>0:rod(last,p,.016*s,.016*s,clay.darkened(.08),6)
			last=p
	var soil:=at+Vector3.UP*.535*s
	if plant==0:
		for i in 9:
			var a:=i*2.4;var dir:=Vector3(cos(a),0,sin(a))
			var top:=stem(soil+dir*.04*s,r.randf_range(.16,.34)*s,dir*r.randf_range(.03,.15)*s,Color("5d8544"),5,.10*s)
			bloom(top,(Vector3.UP+dir*.6).normalized(),.052*s,6,tint(Color("d4553d") if i%3 else Color("f0d9c4"),.07),Color("e9bd4e"))
	else:
		for i in 22:
			var a:=i*2.4;var dir:=Vector3(cos(a),0,sin(a))
			leaf(soil+dir*.03*s,dir,r.randf_range(.12,.22)*s,.035*s,r.randf_range(.12,.36)*s,.12*s,tint(Color("7c9a6a")),.12)
