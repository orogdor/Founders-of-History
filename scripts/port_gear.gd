extends RefCounted
## What a harbour master adds to a jetty, in the timber, stone and tiles of its age.
## Kit coordinates: +Z inland, y=0 at the base of the jetty, its deck at Kit.TOP.
## The lane down the middle of the deck stays free for the porters.
const Kit=preload("res://scripts/harbor_kit.gd")
const Rules=preload("res://scripts/waterfront.gd")
const Models=preload("res://scripts/waterfront_models.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const Humans=preload("res://scripts/human_factory.gd")
const TOP:=.48
const YARD:=-6.1          # middle of the cargo yard beside the jetty
var kit:Kit
var age:=1
var livery:=Color("315677")

func _init(period:int,seed_:int,team:=0)->void:
	age=clampi(period,0,6)
	kit=Kit.new(age,seed_)
	livery=Humans.team_color(maxi(0,team)).darkened(.10)

func cloth()->Color:
	return livery.lerp(Color("3b5d70"),.25)

## The harbour master's booth: open to the water, with a counter under an awning.
func booth(post:Node3D)->void:
	var m:=kit.m
	for x:float in [-1.45,.0,1.45]:
		for z:float in [-1.1,1.1]:kit.pile(Vector3(x,0,z),.10,.10,1.6)
	kit.boards(Vector3(0,.16,-1.35),Vector3(0,.16,1.25),Vector3.RIGHT,3.3,.21)
	kit.shed(Vector3(0,.16,0),3.0,2.3,2.25,.98,true)
	kit.awning(Vector3(-1.45,2.36,-1.24),Vector3(1.45,2.36,-1.24),Vector3.FORWARD,cloth())
	# Counter with the tally book, and shelves behind it.
	for x:float in [-1.3,1.3]:m.beam(Vector3(x,.16,-.82),Vector3(x,1.06,-.82),Vector3.RIGHT,.10,.44,"timber",kit.tint(kit.wood))
	for i in 3:m.beam(Vector3(-1.42,1.09,-1.0+i*.17),Vector3(1.42,1.09,-1.0+i*.17),Vector3.BACK,.16,.05,"paletimber",kit.tint(kit.wood))
	for i in 5:m.beam(Vector3(-1.2+i*.6,.2,-.62),Vector3(-1.2+i*.6,1.05,-.62),Vector3.RIGHT,.56,.03,"paletimber",kit.tint(kit.wood))
	m.group="detail"
	m.box(Vector3(.45,1.15,-.84),Vector3(.44,.05,.30),"hide",Color("e8d9b4"),.12)
	m.box(Vector3(.45,1.185,-.84),Vector3(.40,.02,.27),"cloth",Color("f1e8d0"),.12)
	for y:float in [.95,1.55]:
		m.beam(Vector3(-1.38,y,.92),Vector3(1.38,y,.92),Vector3.UP,.035,.30,"paletimber",kit.tint(kit.wood))
		for i in 5:
			var x:=-1.1+i*.55
			if (i+int(y*2.))%3==0:kit.sack(Vector3(x,y,.92),i)
			else:kit.crate(Vector3(x,y+.01,.92),.24,.1*i)
	kit.coil(Vector3(-1.05,.17,-1.12))
	m.group="walls"
	kit.flag(post,Vector3(1.62,.1,1.05),4.7,livery)
	kit.install(post,"Office")

# ------------------------------------------------------------------ on the jetty
## Stone or logs along the sides and the head of the jetty instead of open piles.
func casing()->void:
	var half:=1.74
	var sides:=[
		[func(t:float,d:float,y:float)->Vector3:return Vector3(half-3.4-d,y,lerpf(-6.1,6.,t)),Vector3.BACK,Vector3.LEFT,12.1],
		[func(t:float,d:float,y:float)->Vector3:return Vector3(d+3.4-half,y,lerpf(6.,-6.1,t)),Vector3.FORWARD,Vector3.RIGHT,12.1],
		[func(t:float,d:float,y:float)->Vector3:return Vector3(lerpf(-half,half,t),y,d-2.7),Vector3.RIGHT,Vector3.BACK,half*2.]]
	for side:Array in sides:kit.front(side[0],side[1],side[2],side[3])

## An open roof over trestles, tools and timber for repairs.
func repair_shed()->void:
	var m:=kit.m
	var x:=-2.86
	for sx:float in [-1.,1.]:
		for z:float in [-.4,1.3,3.]:
			kit.pile(Vector3(x+sx,0,z),TOP-.08,.11,2.2)
			m.beam(Vector3(x+sx*.98,TOP,z),Vector3(x+sx*.98,TOP+2.35,z),Vector3.RIGHT,.15,.15,"timber",kit.tint(kit.wood))
			m.beam(Vector3(x+sx*.98,TOP+1.75,z),Vector3(x+sx*.55,TOP+2.3,z),Vector3.BACK,.09,.09,"timber",kit.tint(kit.wood).darkened(.1))
		m.beam(Vector3(x+sx*.98,TOP+2.36,-.62),Vector3(x+sx*.98,TOP+2.36,3.22),Vector3.UP,.16,.15,"timber",kit.tint(kit.wood))
	kit.boards(Vector3(x,TOP,-.62),Vector3(x,TOP,3.2),Vector3.RIGHT,2.2)
	kit.gable(Vector3(x,TOP+2.42,1.3),1.34,2.05,.82,cover())
	m.group="detail"
	# A keel with its first ribs on two trestles.
	for z:float in [.35,2.2]:
		m.beam(Vector3(x-.7,TOP+.5,z),Vector3(x+.7,TOP+.5,z),Vector3.UP,.12,.12,"timber",kit.tint(kit.wood))
		for sx:float in [-1.,1.]:m.beam(Vector3(x+sx*.55,TOP+.46,z),Vector3(x+sx*.72,TOP,z+.25*sx),Vector3.BACK,.08,.08,"timber",kit.tint(kit.wood))
	m.beam(Vector3(x,TOP+.62,-.35),Vector3(x,TOP+.62,2.95),Vector3.RIGHT,.10,.13,"timber",kit.tint(kit.wood))
	for i in 6:
		var z:=-.05+i*.5
		var wide:=.52-.06*absf(i-2.5)
		for sx:float in [-1.,1.]:
			m.pole(Vector3(x,TOP+.66,z),Vector3(x+sx*wide*.8,TOP+.80,z),.034,.03,"timber",kit.tint(kit.wood),6)
			m.pole(Vector3(x+sx*wide*.8,TOP+.80,z),Vector3(x+sx*wide,TOP+1.16,z),.03,.024,"timber",kit.tint(kit.wood),6)
	for sx:float in [-1.,1.]:
		m.beam(Vector3(x+sx*.36,TOP+.80,-.2),Vector3(x+sx*.36,TOP+.80,2.7),Vector3.UP,.15,.03,"paletimber",kit.tint(kit.wood))
	kit.barrel(Vector3(x+.62,TOP,2.85),.8)
	m.turned(Vector3(x-.72,TOP,-.3),[[.24,.0],[.28,.12],[.26,.30],[.20,.30],[.0,.22]],"iron",Color("2f2c2a"),12)
	m.group="walls"

func cover()->String:
	return ["oldreed","oldreed","romantile","shingle","claytile","slate","slate"][age]

# ------------------------------------------------------------------ cargo yard
func yard(stage:int,kind:String)->void:
	var m:=kit.m
	var masonry:=age>=2 and age!=3
	for u:float in [-2.5,.0,2.5]:
		for z:float in [-.5,1.7,3.6,5.6]:kit.pile(Vector3(YARD+u,0,z),TOP-.14,.15,3.)
	if stage<2:return
	if masonry:
		for i in 6:
			for j in 6:
				var a:=Vector3(YARD-2.85+i*.95,TOP+kit.r.randf_range(-.006,.006),-.8+j*1.12)
				m.quad(a,a+Vector3(0,0,1.12),a+Vector3(.95,0,1.12),a+Vector3(.95,0,0),"ashlar",kit.tint(kit.stone,.08),Vector2(i*.7,j*.4))
		for side:Array in [[Vector3(YARD-2.85,0,-.8),Vector3(YARD+2.85,0,-.8)],[Vector3(YARD+2.85,0,-.8),Vector3(YARD+2.85,0,5.92)],[Vector3(YARD+2.85,0,5.92),Vector3(YARD-2.85,0,5.92)],[Vector3(YARD-2.85,0,5.92),Vector3(YARD-2.85,0,-.8)]]:
			m.beam(side[0]+Vector3.UP*(TOP-.13),side[1]+Vector3.UP*(TOP-.13),Vector3.UP,.27,.26,"ashlar",kit.tint(kit.stone,.08))
	else:kit.boards(Vector3(YARD,TOP,-.8),Vector3(YARD,TOP,5.92),Vector3.RIGHT,5.7)
	kit.boards(Vector3(YARD+2.7,TOP-.02,4.5),Vector3(-1.55,TOP-.02,4.5),Vector3.BACK,1.7)
	if stage<3:
		for sx:float in [-2.1,2.1]:
			for z:float in [1.3,3.4,5.5]:m.beam(Vector3(YARD+sx,TOP,z),Vector3(YARD+sx,TOP+2.6,z),Vector3.RIGHT,.17,.17,"timber",kit.tint(kit.wood))
			m.beam(Vector3(YARD+sx,TOP+2.6,1.1),Vector3(YARD+sx,TOP+2.6,5.7),Vector3.UP,.17,.17,"timber",kit.tint(kit.wood))
		return
	if age==6:containers()
	else:
		kit.shed(Vector3(YARD,TOP,3.42),4.3,4.25,2.55,1.35,true)
		doors(Vector3(YARD,TOP,5.60))
		m.beam(Vector3(YARD,TOP+3.05,4.4),Vector3(YARD,TOP+3.05,6.5),Vector3.UP,.16,.13,"timber",kit.tint(kit.wood))
		m.pole(Vector3(YARD,TOP+2.98,6.38),Vector3(YARD,TOP+1.9,6.38),.014,.014,"oldreed",Color("dcc99a"),5,false)
		m.turned(Vector3(YARD,TOP+1.72,6.38),[[.0,.0],[.05,.02],[.06,.10],[.02,.18],[.0,.18]],"iron",Kit.IRON,8)
		kit.awning(Vector3(YARD-1.7,TOP+2.42,1.2),Vector3(YARD+1.7,TOP+2.42,1.2),Vector3.FORWARD,cloth() if kind=="" else Color("6f8f86") if kind=="fish" else Color("8c2930"))
	if stage<4:return
	m.group="detail"
	kit.goods(Vector3(YARD-1.6,TOP,.35),Vector3.RIGHT,Vector3.FORWARD,2 if kind=="fish" else 0)
	kit.goods(Vector3(YARD+1.5,TOP,.40),Vector3.RIGHT,Vector3.FORWARD,3 if kind!="fish" else 2)
	if age<6:
		for i in 4:kit.crate(Vector3(YARD-1.4+i*.86,TOP,4.7),.62,.15*i)
		for i in 3:kit.barrel(Vector3(YARD-1.5+i*.62,TOP,2.6),.95)
	m.group="walls"

func containers()->void:
	var m:=kit.m
	var paint:=[Color("2f6b7a"),Color("a4502e"),Color("3d5a45"),Color("b08a2f"),Color("7a3b3b")]
	for i in 3:
		for j in (2 if i!=1 else 1):
			var c:=Vector3(YARD-1.75+i*1.72,TOP+.68+j*1.32,3.)
			var tone:Color=paint[(i*2+j*3)%5]
			m.box(c,Vector3(1.56,1.28,4.6),"iron",tone.lightened(.2))
			for k in 12:
				for s:float in [-1.,1.]:m.beam(c+Vector3(s*.79,-.56,-2.1+k*.38),c+Vector3(s*.79,.56,-2.1+k*.38),Vector3.BACK,.13,.05,"iron",tone.lightened(.2))
			for k in 3:m.pole(c+Vector3(-.5+k*.5,-.56,-2.34),c+Vector3(-.5+k*.5,.56,-2.34),.025,.025,"iron",Color("8b8a86"),6)

func doors(at:Vector3)->void:
	var m:=kit.m
	for s:float in [-1.,1.]:
		for i in 4:
			var x:=s*(.14+i*.245)
			m.beam(at+Vector3(x,.04,.03),at+Vector3(x,2.05,.03),Vector3.RIGHT,.235,.05,"paletimber",kit.tint(kit.wood,.18))
		for y:float in [.38,1.68]:m.beam(at+Vector3(s*.05,y,.075),at+Vector3(s*.98,y,.075),Vector3.UP,.12,.04,"timber",kit.tint(kit.wood))
		m.beam(at+Vector3(s*.94,.42,.07),at+Vector3(s*.10,1.64,.07),Vector3.UP,.10,.035,"timber",kit.tint(kit.wood))
		m.beam(at+Vector3(s*1.10,0,.02),at+Vector3(s*1.10,2.24,.02),Vector3.RIGHT,.16,.16,"timber",kit.tint(kit.wood).darkened(.1))
		m.pole(at+Vector3(s*.10,.95,.10),at+Vector3(s*.10,1.2,.10),.018,.018,"iron",Kit.IRON,6)
	m.beam(at+Vector3(-1.25,2.24,.02),at+Vector3(1.25,2.24,.02),Vector3.UP,.18,.18,"timber",kit.tint(kit.wood).darkened(.1))

## Racks with the catch, drying in the wind.
func fish_racks()->void:
	var m:=kit.m
	for z:float in [-1.05,-1.75]:
		for x:float in [YARD-2.5,YARD,YARD+2.5]:
			kit.pile(Vector3(x,0,z),TOP+1.75,.07,2.2)
		m.pole(Vector3(YARD-2.7,TOP+1.68,z),Vector3(YARD+2.7,TOP+1.68,z),.04,.04,"timber",kit.tint(kit.wood),7)
		m.group="detail"
		for i in 22:
			if kit.r.randf()<.12:continue
			var at:=Vector3(YARD-2.4+i*.228,TOP+1.63,z)
			m.turned(at-Vector3.UP*.42,[[.0,.0],[.035,.05],[.06,.16],[.035,.30],[.055,.36],[.0,.38]],"paint",kit.tint(Color("b9c4bf"),.25),6)
		m.group="walls"

func banners(parent:Node3D)->void:
	for s:float in [-1.,1.]:kit.flag(parent,Vector3(YARD+s*2.5,TOP,.95),5.2,Color("8c2930").lerp(livery,.35))

# ------------------------------------------------------------------ in the water
## The arm that belongs to a jetty, along the surveyed line of harbor_channel.gd.
func arm(side:int,stage:int)->void:
	var last:=mini(21,stage*6-1)
	var points:=[]
	var i:=-5
	while i<last:
		points.append(Vector2(side*Channel.arm(i),-i))
		i+=4
	points.append(Vector2(side*Channel.arm(last),-last))
	var normals:=[]
	for k in points.size()-1:
		var way:Vector2=(points[k+1]-points[k]).normalized()
		normals.append(Vector2(-way.y,way.x))
	for k in normals.size():
		var from:Vector2=normals[k] if k==0 else Rules.mitre(normals[k-1],normals[k])
		var to:Vector2=normals[k] if k==normals.size()-1 else Rules.mitre(normals[k],normals[k+1])
		kit.mole(points[k],points[k+1],from,to,k==0,k==normals.size()-1 and stage>=4)

## Pairs of marks beside the surveyed course, clear of a turning ship.
func fairway(b:Dictionary,stage:int)->void:
	var m:=kit.m
	var drift:float=b.approach.drift
	var port_side:=1 if int(b.get("moleSide",1))<0 else -1
	for d:float in ([27.,32.] if stage>=3 else [27.]):
		var p:=Channel.lane_point(Vector2.ZERO,0.,drift,d)
		for s:int in [-1,1]:
			var at:=Vector3(p.x+7.*s,0,p.y)
			var tone:=Color("2f6f57") if s==port_side else Color("a4382a")
			var high:=2.0 if d==27. else 2.8
			if age>=5:
				m.turned(at+Vector3.UP*-.75,[[.0,.0],[.55,.12],[.62,.42],[.55,.72],[.18,.84],[.0,.84]],"paint",tone,16)
				for k in 3:
					var u:=TAU*k/3.
					m.pole(at+Vector3(cos(u)*.34,.02,sin(u)*.34),at+Vector3(cos(u)*.08,high-.5,sin(u)*.08),.022,.02,"iron",Kit.IRON,6)
				m.turned(at+Vector3.UP*(high-.55),[[.0,.0],[.13,.04],[.15,.26],[.0,.38]],"paint",Color("ffe6a0"),10)
			else:
				kit.pile(at,high,.10,3.4)
				for k in 3:m.turned(at+Vector3.UP*(high-.75+k*.2),[[.125,.0],[.125,.19]],"paint",tone if k%2==0 else Color("e9dcc0"),10)
			if stage<2:continue
			if s==port_side:m.turned(at+Vector3.UP*high,[[.0,.0],[.30,.02],[.0,.52]],"paint",tone,12)
			else:m.turned(at+Vector3.UP*high,[[.0,.0],[.22,.01],[.22,.40],[.0,.41]],"paint",tone,12)
	if stage<3:return
	# A staff beside the deck shows the height of the water.
	m.beam(Vector3(1.9,-2.2,-1.07),Vector3(1.9,TOP+1.5,-1.07),Vector3.RIGHT,.20,.10,"timber",kit.tint(kit.wood))
	for i in 10:m.box(Vector3(1.9,-.45+i*.22,-1.14),Vector3(.20,.21,.03),"paint",Color("e9dcc0") if i%2 else Color("a4382a"))

func raft(at:Vector3)->void:
	var m:=kit.m
	kit.logs(at+Vector3(0,.02,-1.5),at+Vector3(0,.02,1.5),Vector3.RIGHT,2.1)
	for s:float in [-1.,1.]:m.pole(at+Vector3(s*.8,.05,.0),at+Vector3(0,2.3,0),.06,.05,"timber",kit.tint(kit.wood),7)
	m.pole(at+Vector3(0,.05,1.1),at+Vector3(0,2.3,0),.06,.05,"timber",kit.tint(kit.wood),7)
	m.pole(at+Vector3(0,2.28,0),at+Vector3(0,.55,0),.016,.016,"oldreed",Color("dcc99a"),5,false)
	m.turned(at+Vector3(0,.18,0),[[.0,.0],[.20,.03],[.27,.36],[.22,.36],[.0,.12]],"iron",Kit.IRON,12)

func district(parent:Node3D,b:Dictionary)->void:
	var job:Dictionary=b.get("portJob",{})
	var task:String=job.get("task","")
	var stage:=4
	if not job.is_empty():stage=1+mini(2,int(3.*float(job.done)/preload("res://scripts/harbor_growth.gd").DURATION[task]))
	var m:=kit.m
	if b.get("cargoYard",false) or task=="yard":yard(stage if task=="yard" else 4,str(b.get("specialty","")))
	if b.has("approach") and (b.get("marked",false) or task=="channel"):fairway(b,stage if task=="channel" else 4)
	if b.has("moleSide") or task=="mole":arm(int(b.get("moleSide",job.get("side",1))),stage if task=="mole" else 4)
	if b.get("specialty","")=="fish":fish_racks()
	elif b.get("specialty","")=="navy":banners(parent)
	if float(b.get("silt",0.))>.55:
		for i in 5:m.turned(Vector3(4.3+i*.8,-.46,-3.3+sin(i*2.)*1.2),[[1.15,.0],[.8,.16+.05*cos(i)],[.0,.26+.05*cos(i)]],"claydeck",Color("d8c49a"),12)
	if maxf(b.get("scour",0.),b.get("wear",0.))>.4:
		for i in 4:m.pole(Vector3(1.75,-2.,i*1.3-3.),Vector3(1.95+.25*sin(i*2.),TOP-.2+.15*cos(i*3.),i*1.3-3.+.3*cos(i)),.10,.07,"timber",Color("6b6152"),7)
	if task in ["dredge","repair","basin"]:raft(Vector3(4.1,-.22,-2.2))

# ------------------------------------------------------------------ on the beach
## The scales beside the road to town. Furniture of the harbour office, not a second toll.
func scales(stall:Node3D)->void:
	var m:=kit.m
	for x:float in [-1.48,1.48]:
		for z:float in [-.85,.85]:m.pole(Vector3(x,-.9,z),Vector3(x,2.55,z),.085,.07,"timber",kit.tint(kit.wood),8)
		m.beam(Vector3(x,2.5,-1.),Vector3(x,2.5,1.),Vector3.UP,.13,.11,"timber",kit.tint(kit.wood))
	m.beam(Vector3(-1.7,2.95,0),Vector3(1.7,2.95,0),Vector3.UP,.12,.12,"timber",kit.tint(kit.wood))
	for x:float in [-1.48,1.48]:m.beam(Vector3(x,2.5,0),Vector3(x,2.95,0),Vector3.RIGHT,.10,.10,"timber",kit.tint(kit.wood))
	for i in 8:
		var a:=-1.7+i*.425;var c:=a+.425
		var tone:=cloth() if i%2==0 else Color("e9dcc0")
		for s:float in [-1.,1.]:
			var e:=Vector3(a if s<0. else c,2.52,s*1.22);var f:=Vector3(c if s<0. else a,2.52,s*1.22)
			var g:=Vector3(c if s<0. else a,3.02,0);var h:=Vector3(a if s<0. else c,3.02,0)
			m.quad(e,f,g,h,"cloth",tone);m.quad(f,e,h,g,"cloth",tone.darkened(.15))
			m.quad(e-Vector3.UP*.18,f-Vector3.UP*.18,f,e,"cloth",tone.darkened(.06))
	kit.boards(Vector3(-1.35,.95,-.35),Vector3(1.35,.95,-.35),Vector3.BACK,.0+.52,.3)
	for x:float in [-1.15,1.15]:m.beam(Vector3(x,-.3,-.35),Vector3(x,.88,-.35),Vector3.RIGHT,.09,.42,"timber",kit.tint(kit.wood))
	m.group="detail"
	m.pole(Vector3(-.27,.95,-.35),Vector3(-.27,1.95,-.35),.035,.03,"iron",Kit.IRON,8)
	m.pole(Vector3(-.95,1.93,-.35),Vector3(.41,1.87,-.35),.022,.022,"iron",Color("a8793f"),6)
	for s:float in [-1.,1.]:
		var x:=-.27+s*.66;var y:=1.42+.03*s
		for u:float in [0.,2.1,4.2]:m.pole(Vector3(x,1.9,-.35),Vector3(x+cos(u)*.18,y,-.35+sin(u)*.18),.006,.006,"oldreed",Color("cbb88a"),4,false)
		m.turned(Vector3(x,y-.05,-.35),[[.0,.0],[.12,.01],[.21,.06],[.20,.06],[.0,.03]],"iron",Color("c08a48"),14)
	for i in 4:m.turned(Vector3(.5+i*.17,.98,-.42),[[.05,.0],[.055,.03],[.04,.09+.02*i],[.0,.11+.02*i]],"iron",Kit.IRON,10)
	kit.goods(Vector3(.2,.0,.75),Vector3.RIGHT,Vector3.BACK,1)
	m.group="walls"
	kit.install(stall,"Scales")

## A made way along the beach between two jetties. Returns false where the ground breaks it.
func frontage(view:Node3D,parent:Node3D,a:Vector2,b:Vector2)->bool:
	var span:=b-a
	var steps:=ceili(span.length()/.9)
	if steps<2:return false
	var levels:=PackedFloat32Array()
	for i in steps+1:
		var p:=a.lerp(b,float(i)/steps)
		var y:=float(view.display_height(p.x,p.y))
		if y<=0. or (i>0 and absf(y-levels[i-1])>.3):return false
		levels.append(y+.05)
	var path:=Node3D.new()
	path.name="Promenade"
	parent.add_child(path)
	path.position=Vector3(a.x,0.,a.y)
	path.rotation.y=atan2(span.x,span.y)
	var gap:=span.length()/steps
	var m:=kit.m
	for i in steps:
		var y0:=levels[i];var y1:=levels[i+1];var z0:=i*gap;var z1:=(i+1)*gap
		if age in [0,1,3]:kit.boards(Vector3(0,y0+.04,z0),Vector3(0,y1+.04,z1),Vector3.RIGHT,2.4,.24)
		else:
			for x:float in [-1.2,.0]:m.quad(Vector3(x,y0,z0),Vector3(x,y1,z1),Vector3(x+1.2,y1,z1),Vector3(x+1.2,y0,z0),"fieldstone" if age<5 else "ashlar",kit.tint(kit.stone,.05),Vector2(z0,x))
			for s:float in [-1.,1.]:m.beam(Vector3(s*1.28,y0,z0+.02),Vector3(s*1.28,y1,z1-.02),Vector3.UP,.24,.17,"ashlar",kit.tint(kit.stone,.1))
		if i%6==3 and i>5 and i<steps-5:kit.bitt(Vector3(1.05,y0,z0),false)
	kit.install(path,"Way")
	return true
