extends RefCounted
## Fences and garden walls of the houses, built from the same materials as the houses:
## woven hurdles, slanted round poles, pales, dry stone with a cope, plastered walls
## under tile or thatch, brick. The line, the height and the gate come from the plan.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Fences=preload("res://scripts/house_fence.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Shell=preload("res://scripts/heritage_shell.gd")
const Materials=preload("res://scripts/heritage_materials.gd")
const WOOD:=[Color("d9c8aa"),Color("c4baa8"),Color("dcc6a0"),Color("cfc8b8")]
const STONE:=[Color("d8d0c0"),Color("c9c4ba"),Color("ddcfb4"),Color("bfb8aa")]
const LEAF:=[Color("4c6a2c"),Color("5d7a34"),Color("3f5a28"),Color("708540")]
var m:=Mesh_.new()
var r:=RandomNumberGenerator.new()
var age:=0
var metre:=1.
var wood:=Color.WHITE
var stone:=Color.WHITE
var posts:={}
var feet:=[]
## Where plaster runs out over the stones of the foot: height from the border, distance out.
const LAP:=[[-.13,.035],[-.015,.037],[.065,.016],[.17,0.]]

static func kind(spec:Dictionary,age:int)->String:
	if spec.timber:
		if spec.body=="osier" or age==0:return "hurdle"
		return "poles" if age<=1 or int(spec.roll)%4==1 else "pales"
	match str(spec.body):
		"fieldstone":return "drystone"
		"adobe":return "mud"
		"limewash":return "plaster"
		"portBrick","millBrick":return "brick"
	return ""

## True when it has drawn every span it was given. Newer styles keep their own fences.
static func build(model:Node3D,design:Dictionary,spans:Array,specs:Array,period:int,variant:int)->bool:
	for spec:Dictionary in specs:
		if kind(spec,period)=="":return false
	var w=load("res://scripts/yard_enclosure.gd").new()
	w.age=period
	w.metre=Shell.scale_of(design)
	w.r.seed=hash([variant,design.get("lotOrigin",{}),design.get("siteShape",0),design.get("id","")])
	w.wood=WOOD[posmod(variant,WOOD.size())]
	w.stone=STONE[posmod(variant*3+int(design.get("siteShape",0)),STONE.size())]
	w.m.group="walls"
	var gaps:=[]
	for edge:Dictionary in spans:
		if edge.kind=="gateLine":gaps.append_array([Plan.point(edge.a),Plan.point(edge.b)])
	for i in spans.size():
		var a:Vector3=model.local(Plan.point(spans[i].a))*w.metre
		var b:Vector3=model.local(Plan.point(spans[i].b))*w.metre
		if a.distance_to(b)<.06:continue
		if spans[i].kind=="gateLine":w.gate(model,spans[i],specs[i],a,b)
		else:
			if not specs[i].timber:
				# Masonry runs through at a corner; only the jambs of a gate are cut square.
				var axis:=a.direction_to(b)*.13
				if not gaps.any(func(p):return p.distance_to(Plan.point(spans[i].a))<6.):a-=axis
				if not gaps.any(func(p):return p.distance_to(Plan.point(spans[i].b))<6.):b+=axis
			w.run(specs[i],a,b)
			var half:float={"drystone":.27,"mud":.245,"plaster":.235,"brick":.215}.get(kind(specs[i],period),0.)
			if half>0.:w.feet.append([Vector2(a.x,a.z)/w.metre,Vector2(b.x,b.z)/w.metre,half/w.metre])
	# Where masonry stands on the ground: see house_ground_blend.gd.
	if not w.feet.is_empty():model.set_meta("fence_feet",w.feet)
	var holder:=Node3D.new()
	w.m.install(holder,1./w.metre)
	for node:Node in holder.get_children():
		holder.remove_child(node)
		node.name="DomesticBoundary_"+str(node.name).trim_prefix("Heritage_")
		node.set_meta("early_stage",2)
		# The fence itself belongs to the parcel; the little roof over a gate and the vines do not.
		if not str(node.name).ends_with("Walls"):node.set_meta("wall_sculpt",0)
		node.remove_meta("heritage")
		model.add_child(node)
	holder.free()
	return true

func run(spec:Dictionary,a:Vector3,b:Vector3)->void:
	var high:=float(spec.height)*metre
	var axis:=a.direction_to(b)
	var out:=Vector3(-axis.z,0,axis.x)
	match kind(spec,age):
		"hurdle":hurdle(a,b,axis,out,minf(high,1.35))
		"poles":poles(a,b,axis,out,minf(high,1.35))
		"pales":pales(a,b,axis,out,minf(high,1.5))
		"drystone":
			body(a,b,out,high,.27,.20,"rubble",stone)
			cope(a,b,axis,out,high)
		"mud":
			body(a,b,out,high,.21,.17,"mudbrick" if int(spec.roll)%2==0 else "mudplaster",Color("dcc7a2"),"fieldstone")
			m.kerb(a+Vector3.UP*(high+.05)-axis*.05,b+Vector3.UP*(high+.05)+axis*.05,out,.20,.60,"oldreed",Color("d3bd8c"),r.randi()%50)
		"plaster":
			body(a,b,out,high,.20,.18,"limewash",Color("e9e0cc") if age!=1 else Color("e6dac0"),"fieldstone")
			if age>=2:tiles(a,b,axis,out,high,"romantile" if age==2 else "claytile")
			else:slabs(a,b,axis,out,high)
		"brick":
			body(a,b,out,high,.18,.18,"brick",Color.WHITE,"fieldstone")
			slabs(a,b,axis,out,high)
	if spec.timber:return
	if age<=4 and a.distance_to(b)>2.5 and r.randf()<.42:creeper(a,b,axis,out*(1. if r.randf()<.5 else -1.),high)

## Both faces, laid by eye: the line sways a little and the top is never quite level.
func body(a:Vector3,b:Vector3,out:Vector3,high:float,foot:float,head:float,mat:String,color:Color,base:="")->void:
	var length:=a.distance_to(b)
	var n:=maxi(1,ceili(length/.75))
	var phase:=r.randf()*TAU
	var last:=[]
	var plinth:=minf(.26,high*.3) if base!="" else 0.
	for k in n+1:
		var t:=float(k)/n
		var free:=0. if k==0 or k==n else 1.
		var p:=a.lerp(b,t)+out*sin(phase+t*length*1.3)*.022*free
		var top:=high+sin(phase*2.+t*length*1.9)*.025*free
		var row:=[p,top,length*t]
		if k>0:
			for side:float in [1.,-1.]:
				var from:Array=last if side>0. else row
				var to:Array=row if side>0. else last
				var u:=Vector2(float(from[2])*side,0.)
				var lift:=Vector3.UP
				var f0:Vector3=from[0]+out*side*foot;var f1:Vector3=to[0]+out*side*foot
				var h0:Vector3=from[0]+out*side*head+lift*float(from[1]);var h1:Vector3=to[0]+out*side*head+lift*float(to[1])
				if plinth>0.:
					# Height above the ground of a corner of the face, `d` in front of it.
					var at_:=func(end:int,y:float,d:float)->Vector3:
						var p0:=f0 if end==0 else f1;var p1:=h0 if end==0 else h1
						return p0.lerp(p1,minf(1.,y/(p1.y-p0.y)))+out*side*d
					var grime:=func(c:Color,y:float)->Color:
						var g:=lerpf(.70,1.,clampf(y/.7,0.,1.))
						return Color(c.r*g,c.g*g,c.b*g)
					var strip:=func(y0:float,d0:float,top_:float,d1:float,covering:String,tint:Color,shaded:bool)->void:
						var y1:=minf(top_,high)
						var shades:=PackedColorArray()
						if shaded:shades=PackedColorArray([grime.call(tint,y0),grime.call(tint,y0),grime.call(tint,y1),grime.call(tint,y1)])
						var along:=float(to[2])-float(from[2])
						m.face(PackedVector3Array([at_.call(0,y0,d0),at_.call(1,y0,d0),at_.call(1,top_,d1),at_.call(0,top_,d1)]),
							PackedVector2Array([Vector2(u.x,-y0),Vector2(u.x+absf(along),-y0),Vector2(u.x+absf(along),-y1),Vector2(u.x,-y1)]),covering,tint,PackedVector3Array(),shades)
					if mat in ["limewash","mudplaster","mudbrick"] and high>plinth+.3:
						m.line=Vector2(plinth,Mesh_.packed(color))
						strip.call(-.12,.035,plinth+LAP[0][0],LAP[0][1],base,stone,true)
						for j in LAP.size()-1:strip.call(plinth+LAP[j][0],LAP[j][1],plinth+LAP[j+1][0],LAP[j+1][1],Materials.seam(base,mat,"fine"),stone,false)
						strip.call(plinth+LAP[-1][0],0.,99.,0.,mat,color,true)
					else:
						strip.call(-.12,.035,plinth,.035,base,stone,true)
						strip.call(plinth,.035,plinth+.012,0.,base,stone.lightened(.05),true)
						strip.call(plinth+.012,0.,99.,0.,mat,color,true)
				else:m.quad(f0-lift*.12,f1-lift*.12,h1,h0,mat,color,u)
			var l0:Vector3=last[0]+Vector3.UP*float(last[1]);var l1:Vector3=p+Vector3.UP*top
			m.quad(l0+out*head,l1+out*head,l1-out*head,l0-out*head,mat,color,Vector2(float(last[2]),.4))
		if k==0 or k==n:
			var s:=-1. if k==0 else 1.
			var w0:Vector3=out*foot*s;var w1:Vector3=out*head*s
			m.quad(p+w0-Vector3.UP*.12,p-w0-Vector3.UP*.12,p-w1+Vector3.UP*top,p+w1+Vector3.UP*top,mat,color,Vector2(.3,0))
		last=row

## Stones set on edge along the top, each with its own size and lean.
func cope(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var x:=0.
	while x<length-.06:
		var wide:=minf(r.randf_range(.16,.34),length-x)
		var tall:=r.randf_range(.13,.25)
		var at:=a+axis*(x+wide*.5)+Vector3.UP*(high+tall*.5-.05)+out*r.randf_range(-.025,.025)
		var lean:=(axis*r.randf_range(-.16,.16)+Vector3.UP).normalized()
		m.beam(at-out*r.randf_range(.19,.27),at+out*r.randf_range(.19,.27),lean,tall,wide*.94,"solid:ashlar",stone*Color(.80,.79,.77)*r.randf_range(.84,1.06))
		x+=wide

func slabs(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var n:=maxi(1,roundi(length/.62))
	for i in n:
		var p:=a+axis*length*float(i)/n+Vector3.UP*(high+.035)
		var q:=a+axis*length*float(i+1)/n+Vector3.UP*(high+.035)
		var lean:=(out+Vector3.UP*r.randf_range(-.03,.03)).normalized()
		m.beam(p+axis*.006,q-axis*.006,lean,.50+r.randf_range(-.02,.03),.085,"ashlar",stone.lightened(.12)*r.randf_range(.9,1.04),true)

## A little roof keeps the rain off the plaster.
func tiles(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float,mat:String)->void:
	var p:=a-axis*.04;var q:=b+axis*.04
	var length:=p.distance_to(q)
	var n:=maxi(1,ceili(length/.8))
	var ridge:=Vector3.UP*(high+.20);var eave:=Vector3.UP*(high+.015)
	for i in n:
		var c:=p.lerp(q,float(i)/n);var d:=p.lerp(q,float(i+1)/n)
		for side:float in [1.,-1.]:
			var e0:=c if side>0. else d;var e1:=d if side>0. else c
			var u:=Vector2(length*float(i if side>0. else i+1)/n*side,0.)
			m.quad(e0+out*side*.33+eave,e1+out*side*.33+eave,e1+ridge,e0+ridge,mat,Color.WHITE,u)
			m.quad(e0+eave-Vector3.UP*.02,e1+eave-Vector3.UP*.02,e1+out*side*.33+eave,e0+out*side*.33+eave,mat,Color(.5,.45,.42),u)
	for end in 2:
		var c:=q if end else p
		var s:=out*(.33 if end else -.33)
		m.face(PackedVector3Array([c+s+eave,c-s+eave,c+ridge]),PackedVector2Array([Vector2(0,0),Vector2(.66,0),Vector2(.33,-.2)]),"limewash",Color("ddd2bb"))
	m.pole(p+ridge,q+ridge,.055,.055,mat,Color(.94,.9,.88),7)

func post(at:Vector3,high:float,thick:float,square:=false)->void:
	var key:=Vector2i((Vector2(at.x,at.z)*12.).round())
	if posts.has(key):return
	posts[key]=true
	var tint:=wood*r.randf_range(.86,1.04)
	if square:
		m.beam(at-Vector3.UP*.12,at+Vector3.UP*high,Vector3.RIGHT,thick,thick,"paletimber",tint)
		m.beam(at+Vector3.UP*high,at+Vector3.UP*(high+.03),Vector3.RIGHT,thick*1.3,thick*1.3,"paletimber",tint.darkened(.1))
	else:
		m.pole(at-Vector3.UP*.12,at+Vector3.UP*(high-.07),thick*.5,thick*.46,"paletimber",tint,7,false)
		m.pole(at+Vector3.UP*(high-.07),at+Vector3.UP*high,thick*.46,thick*.16,"paletimber",tint.lightened(.2),7)

## Withies woven round stakes. The sheet carries the weave, loose rods finish the top.
func hurdle(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var n:=maxi(2,roundi(length/.52))
	var tone:=Color("f4e6cc")*r.randf_range(.84,1.)
	var side:=1.;var last:=[]
	for i in n+1:
		var t:=float(i)/n
		var stake:=a.lerp(b,t)
		var edge:=i==0 or i==n
		if not edge or true:post(stake,high+(.20 if edge else r.randf_range(.06,.19)),.105 if edge else .058)
		var row:=[stake+out*.03*side,high+r.randf_range(-.03,.03)*(0. if edge else 1.),length*t]
		if i>0:
			for face:float in [1.,-1.]:
				var from:Array=last if face>0. else row;var to:Array=row if face>0. else last
				var o:=out*face*.028
				var u:=Vector2(float(from[2])*face,0.)
				m.quad(from[0]+o-Vector3.UP*.04,to[0]+o-Vector3.UP*.04,to[0]+o+Vector3.UP*float(to[1]),from[0]+o+Vector3.UP*float(from[1]),"wattle",tone,u)
			for k in 3:
				var s:=1. if k%2==0 else -1.
				var y:=.008+k*.030
				m.pole(last[0]+out*s*.035+Vector3.UP*(float(last[1])+y),row[0]-out*s*.035+Vector3.UP*(float(row[1])+y),.017,.017,"paletimber",tone.darkened(.10*k),5,false)
		last=row;side=-side

## Round poles laid aslant between pairs of stakes and tied with withies.
func poles(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var n:=maxi(1,roundi(length/1.7))
	for i in n+1:
		var p:=a.lerp(b,float(i)/n)
		for s:float in [-1.,1.]:post(p+out*s*.085,high+r.randf_range(.10,.28),.075)
		for y:float in [.42,.82]:m.pole(p-out*.13+Vector3.UP*high*y,p+out*.13+Vector3.UP*high*(y+.02),.017,.017,"wattle",Color("a98f68"),5,false)
	var slope:=.62      # rise for each metre along the fence
	var x:=-high/slope
	var i:=0
	while x<length-.1:
		var x0:=x;var y0:=.03
		var x1:=x+(high*r.randf_range(.94,1.08))/slope;var y1:=(x1-x)*slope
		if x0<0.:y0-=x0*slope;x0=0.
		if x1>length:y1-=(x1-length)*slope;x1=length
		if x1-x0>.16:
			var o:=out*(.022 if i%2==0 else -.022)
			var tint:=wood*r.randf_range(.80,1.08)
			var over:=0. if x1>=length-.01 else r.randf_range(.05,.22)
			m.pole(a+axis*x0+Vector3.UP*y0+o,a+axis*(x1+over)+Vector3.UP*(y1+over*slope)+o,.040,.026,"paletimber",tint,6)
		x+=r.randf_range(.16,.23);i+=1

func pales(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var bays:=maxi(1,roundi(length/2.1))
	for i in bays+1:post(a.lerp(b,float(i)/bays),high+.12,.12,true)
	for y:float in [.24,.80]:m.beam(a+Vector3.UP*high*y-out*.045,b+Vector3.UP*high*y-out*.045,out,.05,.085,"paletimber",wood.darkened(.08))
	var n:=maxi(2,roundi(length/.142))
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)-out*.005
		var top:=high*r.randf_range(.95,1.03)
		var lean:=axis*r.randf_range(-.012,.012)
		var tint:=wood*r.randf_range(.82,1.08)
		m.beam(p+Vector3.UP*.05,p+lean+Vector3.UP*(top-.06),axis,.105,.022,"boards",tint,false)
		var c:=p+lean+Vector3.UP*(top-.06)
		for s:float in [1.,-1.]:
			var w:=axis*.0525*s;var o:=out*.011*s
			m.face(PackedVector3Array([c+w+o,c-w+o,c+Vector3.UP*.065+o]),PackedVector2Array([Vector2(0,0),Vector2(0,.105),Vector2(.065,.05)]),"boards",tint.lightened(.08))

func gate(model:Node3D,edge:Dictionary,spec:Dictionary,a:Vector3,b:Vector3)->void:
	var profile:=Fences.gate_profile(edge)
	var axis:=a.direction_to(b);var out:=Vector3(-axis.z,0,axis.x)
	var high:=maxf(1.12,minf(float(spec.height)*metre,1.5))
	var roofed:=bool(spec.paid) or int(spec.roll)%3==0
	var top:=2.25 if roofed else high+.24
	for i in 2:
		var at:Vector3=(b if i else a)+axis*(.05 if i else -.05)
		post(at,top,.17,true)
		var pivot:Vector3=model.local(profile.hinges[i])*metre
		var tip:Vector3=model.local(profile.tips[i])*metre
		if pivot.distance_to(tip)>.12:leaf(pivot,tip,minf(high,1.35))
	if not roofed:return
	m.group="upper"
	var up:=Vector3.UP*top
	m.beam(a+up-axis*.30,b+up+axis*.30,out,.17,.16,"paletimber",wood)
	for i in 2:
		var at:Vector3=(b if i else a)+axis*(.05 if i else -.05)
		m.beam(at+up+Vector3.UP*.10-out*.46,at+up+Vector3.UP*.10+out*.46,axis,.10,.09,"paletimber",wood.darkened(.06))
		for s:float in [-1.,1.]:m.beam(at+Vector3.UP*(top-.42)+out*s*.06,at+up+out*s*.38+Vector3.UP*.06,axis,.065,.065,"paletimber",wood.darkened(.12))
	var cover:="oldreed" if age<=1 or spec.timber and age==3 else "romantile" if age==2 else "shingle" if spec.timber else "claytile"
	var p:=a-axis*.42;var q:=b+axis*.42
	var ridge:=Vector3.UP*(top+.58);var eave:=Vector3.UP*(top+.14)
	var thick:=Vector3.UP*(.14 if cover=="oldreed" else .05)
	for side:float in [1.,-1.]:
		var e0:=p if side>0. else q;var e1:=q if side>0. else p
		var o:=out*side*.62
		m.quad(e0+o+eave+thick,e1+o+eave+thick,e1+ridge+thick,e0+ridge+thick,cover)
		m.quad(e0+o+eave,e1+o+eave,e1+o+eave+thick,e0+o+eave+thick,cover,Color(.8,.78,.74))
		m.quad(e1+o+eave,e0+o+eave,e0+ridge,e1+ridge,"boards",wood.darkened(.25))
	for end in 2:
		var c:=q if end else p
		var s:=out*(.62 if end else -.62)
		m.face(PackedVector3Array([c+s+eave,c-s+eave,c-s+eave+thick,c+ridge+thick,c+s+eave+thick]),PackedVector2Array([Vector2(0,0),Vector2(1.24,0),Vector2(1.24,-.14),Vector2(.62,-.58),Vector2(0,-.14)]),"boards",wood.darkened(.1))
	m.pole(p+ridge+thick,q+ridge+thick,.07,.07,cover,Color(.95,.93,.9),7)
	m.group="walls"

## Boards on two ledges with a brace; the plan decides whether it stands open.
func leaf(pivot:Vector3,tip:Vector3,high:float)->void:
	var along:=pivot.direction_to(tip);var out:=Vector3(-along.z,0,along.x)
	var wide:=pivot.distance_to(tip)
	var n:=maxi(3,roundi(wide/.15))
	for i in n:
		var p:=pivot+along*wide*(i+.5)/n
		m.beam(p+Vector3.UP*.07,p+Vector3.UP*(high+.05*sin(PI*(i+.5)/n)),along,wide/n-.008,.026,"boards",wood*r.randf_range(.84,1.05))
	for y:float in [.22,.80]:m.beam(pivot+Vector3.UP*high*y+out*.03,tip+Vector3.UP*high*y+out*.03,Vector3.UP,.10,.034,"paletimber",wood.darkened(.10))
	m.beam(pivot+Vector3.UP*high*.25+out*.031,tip+Vector3.UP*high*.77+out*.031,Vector3.UP,.075,.03,"paletimber",wood.darkened(.14))
	for y:float in [.22,.80]:m.beam(pivot+Vector3.UP*high*y-out*.018,pivot+along*wide*.55+Vector3.UP*high*y-out*.018,Vector3.UP,.035,.008,"iron",Color("4a4642") if age>=2 else Color("8a6a3c"))

## Vines and roses that climb over a wall from its foot.
func creeper(a:Vector3,b:Vector3,axis:Vector3,out:Vector3,high:float)->void:
	var length:=a.distance_to(b)
	var root:=r.randf_range(1.,length-1.)
	var bloom:Color=[Color("d8607a"),Color("f0e2d0"),Color("d9a13c"),Color("a05a9a")][r.randi()%4]
	var reach:=r.randf_range(.7,1.5)
	var kept:=m.group
	m.group="detail"
	for i in int(230*reach):
		var h:=high*pow(r.randf(),.8)*1.12
		var x:=root+(r.randf()+r.randf()-1.)*(.25+reach*h/high)
		if x<.05 or x>length-.05:continue
		var over:=h>high
		var p:=a+axis*x+out*((.31-.07*h/high+r.randf()*.05) if not over else r.randf_range(-.05,.30))+Vector3.UP*(minf(h,high)+(r.randf()*.14+.05 if over else 0.))
		var turn:=r.randf()*TAU
		var size:=r.randf_range(.045,.095)
		var face_:=(out*(1. if not over else .35)+Vector3.UP*r.randf_range(.1,.9)+axis*r.randf_range(-.5,.5)).normalized()
		var u:=face_.cross(Vector3.UP).normalized().rotated(face_,turn);var v:=face_.cross(u)
		var tone:Color=LEAF[r.randi()%4]*r.randf_range(.85,1.15)
		if r.randf()<.045:
			var pts:=PackedVector3Array();var uv:=PackedVector2Array()
			for k in 6:
				pts.append(p+out*.03+(u*cos(TAU*k/6.)+v*sin(TAU*k/6.))*.045);uv.append(Vector2(cos(TAU*k/6.),sin(TAU*k/6.)))
			m.face(pts,uv,"leaf",bloom*r.randf_range(.9,1.1))
			continue
		m.face(PackedVector3Array([p-v*size,p+u*size*.55,p+v*size,p-u*size*.55]),PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]),"leaf",tone)
	m.group=kept
