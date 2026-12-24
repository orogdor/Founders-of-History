extends RefCounted
## What miners build at the foot of a worked hill, in true size and in the timber, stone
## and iron of the period. Local z=0 is the rock face, +Z leads away from it; every piece
## stands on the ground below it. A mine shows the equipment it has (mine_gear.gd).
const Kit=preload("res://scripts/harbor_kit.gd")
const EARTH:={"stone":Color("cbbf9f"),"ore":Color("a08468"),"copper":Color("a5957c"),"tin":Color("a9a7a1"),"gems":Color("a29aa3"),"clay":Color("bb8a68"),"oil":Color("6d6353")}
const ORE:={"stone":Color("e6dcc6"),"ore":Color("a2583a"),"copper":Color("83a08a"),"tin":Color("d8dcdd"),"gems":Color("a88fd0"),"clay":Color("c98e66"),"oil":Color("3a342c")}
const DARK:=Color("0b0a09")
const Rock=preload("res://scripts/rock_kit.gd")
var root:Node3D
var foot:=Vector2.ZERO
var yaw:=0.
var ground:Callable
var kind:="ore"
var age:=1
var gear:={}
var size:=1                # small, middling or large mine: 0, 1, 2
var tight:=1.              # a small mine has a narrow yard
var kit:Kit
var level:=0.              # ground height under the piece being built
var spot:=Vector2.ZERO

static func build(parent:Node3D,place:Dictionary,at:Vector2,reach:float,ground_:Callable)->void:
	var works=load("res://scripts/mine_works.gd").new()
	works.root=Node3D.new();works.root.name="MineWorks"
	parent.add_child(works.root)
	works.foot=at;works.yaw=place.yaw;works.ground=ground_;works.kind=place.good
	works.age=clampi(int(place.get("era",place.age)),0,6);works.gear=place.get("gear",{})
	works.size=int(place.size);works.tight=[.66,.84,1.][works.size]
	match works.kind:
		"stone":works.quarry(reach)
		"clay":works.pit(reach)
		"oil":works.wells()
		_:works.mine(reach)

## Broken pieces strewn or loaded within a rectangle.
static func loose(kit:Kit,at:Vector3,spread:Vector2,count:int,sizes:Vector2,pile:=0.)->void:
	for i in count:
		var turn:=Basis(Vector3(kit.r.randf()-.5,kit.r.randf()-.5,kit.r.randf()-.5).normalized(),kit.r.randf()*TAU)
		kit.boulders.append([1+kit.r.randi()%3,Transform3D(turn.scaled(Vector3.ONE*kit.r.randf_range(sizes.x,sizes.y)),at+Vector3(kit.r.randf_range(-spread.x,spread.x),kit.r.randf()*pile,kit.r.randf_range(-spread.y,spread.y))),0])

## The loose rock of a mine is its own, not that of the shore.
static func own_rock(node:Node3D,from:Kit,good:String)->void:
	if from.boulders.is_empty():return
	var pile:=Rock.new()
	for i in from.boulders.size():
		var pose:Transform3D=from.boulders[i][1]
		pose.basis=pose.basis*Basis(Vector3(.3,1,.2).normalized(),i*1.9).scaled(Vector3.ONE*1.15)
		pile.add("stones",i*5+from.boulders[i][0],pose,node.position.y)
	from.boulders.clear()
	pile.install(node,good,"Loose",40.)

## Waste rock or ore tipped in a heap of real stones, in one of three sizes.
func tip(label:String,x:float,z:float,step:int,fresh:=.85)->void:
	var at:=world(x,z);var here:float=ground.call(at)
	if here<.03:return
	var node:=Node3D.new();node.name=label;node.position=Vector3(at.x,here,at.y);root.add_child(node)
	var pile:=Rock.new();pile.add_heap("tip",step,int(absf(x*3.+z)),Transform3D(Basis(Vector3.UP,yaw+x),node.position),ground,fresh)
	for piece:Array in pile.pieces:piece[2].origin-=node.position
	pile.install(node,kind,label,34.)

func world(x:float,z:float)->Vector2:
	return foot+Vector2(x,z).rotated(-yaw)

## Starts a piece at a place of the yard. `ground` is asked once for its foot.
func piece(label:String,x:float,z:float,turn:float,make:Callable)->void:
	spot=world(x,z)
	level=ground.call(spot)
	if level<.03:return
	var node:=Node3D.new();node.name=label
	node.position=Vector3(spot.x,level,spot.y);node.rotation.y=yaw+turn
	kit=Kit.new(age,int(absf(spot.x*7.+spot.y*13.)))
	kit.rocks_seen=130.
	make.call(node)
	own_rock(node,kit,kind)
	kit.install(node,label)
	root.add_child(node)

## Height of the ground at a point of the current piece, seen from its foot.
func below(x:float,z:float,turn:float)->float:
	var p:=spot+Vector2(x,z).rotated(-(yaw+turn))
	return float(ground.call(p))-level

func timber(spread:=.14)->Color:return kit.tint(kit.wood,spread)

# ------------------------------------------------------------------ layouts
func mine(reach:float)->void:
	if size==0:
		# A small deposit is worked from a shaft in its own hollow.
		piece("Shaft",0.,3.0,.1,func(n):windlass(n,age>=2 or gear.has("hoist")))
		tip("Waste",-3.6,4.6,0)
		tip("Ore",3.5,6.6,0,1.)
		piece("Baskets",2.5,4.4,.4,func(_n):
			for i in 2:kit.basket(Vector3(i*.55,0,.2*i),false))
		if gear.has("props"):piece("Props",-3.4,8.0,.3,func(_n):props())
		if gear.has("track"):piece("Track",.9,4.6,0.,func(_n):track(0.,reach-4.6))
		else:piece("Barrow",1.4,7.4,.6,func(_n):barrow())
		if gear.has("drain"):piece("Drain",-1.6,3.4,0.,func(_n):drain(6.))
		return
	piece("Adit",0.,0.,0.,func(_n):adit())
	tip("Waste",-6.2*tight,6.2*tight+.8,size)
	if size==2:tip("Waste2",-8.4,12.6,1)
	tip("Ore",3.4*tight,9.6*tight+.8,0,1.)
	piece("Baskets",3.4*tight+1.7,9.6*tight+.8,0.,func(_n):
		for i in 3:kit.basket(Vector3(i*.55,0,.3-.3*i),false))
	if age>=1:piece("Sorting",5.6*tight+.4,15.6*tight+.6,PI*.5,func(_n):sorting())
	if gear.has("hoist"):piece("Shaft",6.2*tight,5.2*tight,.25,func(n):shaft(n))
	if gear.has("props"):piece("Props",-3.4*tight,2.9,.15,func(_n):props())
	if gear.has("track"):piece("Track",0.,0.,0.,func(_n):track(1.4,reach))
	else:piece("Barrow",.9,5.4,.4,func(_n):barrow())
	if gear.has("drain"):piece("Drain",-1.75,.6,0.,func(_n):drain(10. if size==2 else 8.))

func quarry(reach:float)->void:
	piece("Blocks",-5.2*tight,6.4*tight+1.,.08,func(_n):blocks())
	tip("Waste",6.0*tight,8.2*tight+1.,mini(1,size))
	if age>=1 and size>0:piece("Mason",-6.8*tight,13.4*tight,-PI*.42,func(_n):mason())
	piece("Block",1.9*tight+.6,3.6*tight,.3,func(_n):wedged())
	if gear.has("hoist"):piece("QuarryCrane",5.0*tight,4.0*tight,-.35,func(_n):derrick())
	if gear.has("props"):piece("Scaffold",-4.4*tight,1.2,0.,func(_n):scaffold())
	if gear.has("track"):piece("Track",.6,3.2,0.,func(_n):track(1.,reach-3.2))
	else:piece("Sledge",.5,8.2*tight,.12,func(_n):sledge())
	if gear.has("drain"):piece("Drain",-1.7*tight,3.0,0.,func(_n):drain(8.))

func pit(reach:float)->void:
	tight=[.7,.85,1.][size]
	if age>=1:piece("Bricks",4.8*tight,4.4*tight,.05,func(_n):bricks())
	if size>0:piece("Kiln",-5.6*tight,5.8*tight,.2,func(_n):kiln())
	piece("ClayHeap",1.6,.8,0.,func(_n):load("res://scripts/pit_fixtures.gd").mound(kit,Vector3.ZERO,Vector2(1.5,1.2)*tight,.8*tight,Color("b39d89"),3))
	piece("Moulding",-1.4*tight,10.4*tight,0.,func(_n):sorting())
	if gear.has("hoist"):piece("Hoist",-1.4,-1.8,.4,func(n):windlass(n,false))
	if gear.has("props"):piece("Props",-4.4*tight,.2,.1,func(_n):props())
	if gear.has("track"):piece("Track",.6,1.2,0.,func(_n):track(1.,reach))
	else:piece("Barrow",2.6*tight,6.6*tight,.7,func(_n):barrow())
	if gear.has("drain"):piece("Drain",-2.2,1.,0.,func(_n):drain(7.))

func wells()->void:
	piece("Derrick",3.4*tight,2.2,0.,func(_n):oil_derrick())
	piece("Barrels",-3.4*tight,4.4,.2,func(_n):
		for i in 9:kit.barrel(Vector3((i%3)*.78-.8,0,floorf(i/3.)*.8),1.05))
	piece("Shed",-6.0*tight,8.2,-PI*.5,func(_n):kit.shed(Vector3.ZERO,3.8,3.,2.4,1.,false))

# ------------------------------------------------------------------ mines
## The mouth of the gallery: a dark throat behind timber sets, later with dressed wings.
func adit()->void:
	var m:=kit.m
	var deep:=2.7 if gear.has("props") else 1.7
	m.quad(Vector3(-1.02,-.3,.16),Vector3(1.02,-.3,.16),Vector3(1.02,2.2,.16),Vector3(-1.02,2.2,.16),"paint",DARK)
	var sets:=[.35,deep-.12] if not gear.has("props") else [.35,1.45,deep-.12]
	for z:float in sets:
		for s:float in [-1.,1.]:
			m.beam(Vector3(s*1.17,-.4,z),Vector3(s*1.02,2.22,z),Vector3.RIGHT,.24,.24,"timber",timber())
			m.beam(Vector3(s*1.08,1.62,z),Vector3(s*.55,2.18,z),Vector3.BACK,.13,.12,"timber",timber().darkened(.1))
		m.beam(Vector3(-1.5,2.34,z),Vector3(1.5,2.34,z),Vector3.UP,.26,.25,"timber",timber())
	for i in 10:m.beam(Vector3(-1.46+i*.325,2.52,-1.7),Vector3(-1.46+i*.325,2.52,deep+.1),Vector3.RIGHT,.30,.09,"paletimber",timber(.2))
	for s:float in [-1.,1.]:
		for i in 6:m.beam(Vector3(s*1.32,.12+i*.39,-1.6),Vector3(s*(1.30-.015*i),.12+i*.39,deep-.05),Vector3.UP,.36,.06,"paletimber",timber(.2))
		# The dark side of the lining.
		m.quad(Vector3(s*1.0,-.2,.2) if s>0. else Vector3(s*1.0,-.2,deep*.55),Vector3(s*1.0,-.2,deep*.55) if s>0. else Vector3(s*1.0,-.2,.2),Vector3(s*1.0,2.2,deep*.55) if s>0. else Vector3(s*1.0,2.2,.2),Vector3(s*1.0,2.2,.2) if s>0. else Vector3(s*1.0,2.2,deep*.55),"boards",Color("4a4038"))
	for i in 11:
		kit.boulders.append([1+i%2,Transform3D(Basis(Vector3.UP,kit.r.randf()*TAU).scaled(Vector3.ONE*kit.r.randf_range(.24,.42)),Vector3(kit.r.randf_range(-1.5,1.5),2.62,kit.r.randf_range(-.5,deep*.55))),0])
	for s:float in [-1.,1.]:
		for i in 5:
			kit.boulders.append([1+i%2,Transform3D(Basis(Vector3.UP,kit.r.randf()*TAU).scaled(Vector3.ONE*kit.r.randf_range(.30,.55)),Vector3(s*(1.75+i*.42),.10,.35+.18*sin(i*2.))),0])
		if age>=3:
			# Wing walls of dressed stone hold the slope back.
			for row in 6:
				var from:=1.45;var to:=3.9-row*.32;var x:=from+(.25 if row%2 else 0.)
				while x<to:
					var wide:=minf(kit.r.randf_range(.55,.85),to-x)
					if wide>.2:m.beam(Vector3(s*x,.20+row*.40,.62),Vector3(s*(x+wide-.02),.20+row*.40,.62),Vector3.UP,.385,.46,"ashlar",kit.tint(kit.stone,.12))
					x+=wide
	m.group="detail"
	kit.ladder(Vector3(1.75,1.1,1.1),Vector3(.96,0,.28),Vector3(-.28,.3,.96).normalized(),1.2,-1.1)
	for s:float in [-1.,1.]:
		m.pole(Vector3(s*1.12,1.95,deep+.02),Vector3(s*1.12,1.95,deep+.22),.02,.02,"iron",Kit.IRON,5)
		m.turned(Vector3(s*1.12,1.62,deep+.22),[[.0,.0],[.07,.02],[.08,.20],[.03,.26],[.0,.33]],"paint",Color("ffc266"),8)
	tools(Vector3(-1.75,0,1.6))
	m.group="walls"

func tools(at:Vector3)->void:
	var m:=kit.m
	for i in 3:
		var a:=at+Vector3(-.16*i,0,.06*i);var b:=a+Vector3(-.10,1.05,-.22)
		m.pole(a,b,.018,.016,"timber",timber(),6)
		m.pole(b+Vector3(-.22,-.05,.06),b+Vector3(.02,.03,0),.006,.024,"iron",Kit.IRON,5)
		m.pole(b+Vector3(.02,.03,0),b+Vector3(.24,-.04,-.06),.024,.006,"iron",Kit.IRON,5)
	kit.basket(at+Vector3(.25,0,.55),false)

func sorting()->void:
	var m:=kit.m
	kit.shed(Vector3.ZERO,3.6,2.5,2.2,.95,true)
	kit.boards(Vector3(-1.3,.86,-.35),Vector3(1.3,.86,-.35),Vector3.BACK,.8,.3)
	for x:float in [-1.15,1.15]:m.beam(Vector3(x,-.2,-.35),Vector3(x,.80,-.35),Vector3.RIGHT,.10,.6,"timber",timber())
	m.group="detail"
	loose(kit,Vector3(0,.90,-.38),Vector2(1.10,.24),16,Vector2(.06,.13),.05)
	for i in 4:kit.basket(Vector3(-1.2+i*.72,0,.72),false)
	kit.basket(Vector3(1.35,0,-1.35),false)
	m.group="walls"

## Pit props cut to length, with a saw-horse.
func props()->void:
	var m:=kit.m
	for row in 3:
		for i in 6-row:
			var z:=-.72+row*.13+i*.27
			m.pole(Vector3(-1.15,.13+row*.235,z),Vector3(1.05+kit.r.randf_range(-.1,.1),.13+row*.235,z),.125,.115,"timber",timber(.2),8)
	for x:float in [-.8,.7]:m.beam(Vector3(x,.0,-.95),Vector3(x,.0,.95),Vector3.UP,.10,.12,"timber",timber())
	for x:float in [1.9,2.7]:
		for s:float in [-1.,1.]:m.pole(Vector3(x,-.05,-.35*s),Vector3(x,.95,.30*s),.04,.036,"timber",timber(),6)
	m.pole(Vector3(1.55,.70,0),Vector3(3.2,.70,0),.11,.10,"timber",timber(),8)

func shaft(node:Node3D)->void:
	if age<=2:windlass(node,age==2)
	elif age<=4:headframe(5.4,false)
	else:headframe(8.4,true)

## A square collar over a dark shaft and a barrel turned by two men.
func windlass(_node:Node3D,roof:bool)->void:
	var m:=kit.m
	m.quad(Vector3(-.72,.13,.72),Vector3(.72,.13,.72),Vector3(.72,.13,-.72),Vector3(-.72,.13,-.72),"paint",DARK)
	for k in 2:
		for s:float in [-1.,1.]:
			m.beam(Vector3(-1.05,.08+k*.18,s*.84),Vector3(1.05,.08+k*.18,s*.84),Vector3.UP,.17,.22,"timber",timber())
			m.beam(Vector3(s*.84,.17+k*.18,-1.05),Vector3(s*.84,.17+k*.18,1.05),Vector3.UP,.17,.22,"timber",timber())
	for s:float in [-1.,1.]:
		m.beam(Vector3(s*1.02,.3,-.42),Vector3(s*1.02,1.32,0),Vector3.RIGHT,.13,.12,"timber",timber())
		m.beam(Vector3(s*1.02,.3,.42),Vector3(s*1.02,1.32,0),Vector3.RIGHT,.13,.12,"timber",timber())
		m.pole(Vector3(s*1.05,1.24,0),Vector3(s*1.42,1.24,0),.03,.03,"iron",Kit.IRON,6)
		m.pole(Vector3(s*1.42,1.24,0),Vector3(s*1.42,1.52,.1),.026,.026,"iron",Kit.IRON,6)
		m.pole(Vector3(s*1.40,1.52,.1),Vector3(s*1.72,1.52,.1),.03,.028,"timber",timber(),6)
	m.pole(Vector3(-1.08,1.24,0),Vector3(1.08,1.24,0),.13,.13,"timber",timber(),10)
	for i in 5:m.pole(Vector3(-.16+i*.07,1.24,0),Vector3(-.10+i*.07,1.24,0),.155,.155,"oldreed",Color("dcc99a"),10)
	m.pole(Vector3(0,1.12,.12),Vector3(0,.52,.12),.014,.014,"oldreed",Color("dcc99a"),5,false)
	m.turned(Vector3(0,.16,.12),[[.15,.0],[.20,.30],[.17,.30],[.0,.06]],"timber",timber(),10)
	if roof:
		for s:float in [-1.,1.]:
			for f:float in [-1.,1.]:m.beam(Vector3(s*1.35,-.2,f*1.05),Vector3(s*1.35,2.35,f*1.05),Vector3.RIGHT,.13,.13,"timber",timber())
			m.beam(Vector3(s*1.35,2.35,-1.2),Vector3(s*1.35,2.35,1.2),Vector3.UP,.13,.12,"timber",timber())
		kit.gable(Vector3(0,2.40,0),1.65,1.35,.8,["oldreed","oldreed","romantile","shingle","claytile","slate","slate"][age])

## Four raking legs with the winding wheel; in later ages of iron, beside an engine house.
func headframe(high:float,iron:bool)->void:
	var m:=kit.m
	var mat:="iron" if iron else "timber"
	var w:=high*.24
	var tone:=func()->Color:return Color("59504a") if iron else timber()
	m.quad(Vector3(-.8,.16,.8),Vector3(.8,.16,.8),Vector3(.8,.16,-.8),Vector3(-.8,.16,-.8),"paint",DARK)
	for s:float in [-1.,1.]:
		m.beam(Vector3(-1.1,.14,s*.95),Vector3(1.1,.14,s*.95),Vector3.UP,.24,.24,"timber",timber())
		m.beam(Vector3(s*.95,.14,-1.1),Vector3(s*.95,.14,1.1),Vector3.UP,.24,.24,"timber",timber())
	for s:float in [-1.,1.]:
		for f:float in [-1.,1.]:m.beam(Vector3(s*w,-.4,f*w),Vector3(s*w*.42,high,f*w*.42),Vector3.RIGHT,.20,.20,mat,tone.call())
	for level_:float in [.30,.58,.84]:
		var d:=w*lerpf(1.,.42,level_);var y:=high*level_
		for s:float in [-1.,1.]:
			m.beam(Vector3(-d,y,s*d),Vector3(d,y,s*d),Vector3.UP,.15,.12,mat,tone.call())
			m.beam(Vector3(s*d,y,-d),Vector3(s*d,y,d),Vector3.UP,.15,.12,mat,tone.call())
			if level_<.8:
				var e:=w*lerpf(1.,.42,level_+.27)
				m.beam(Vector3(-d,y,s*d),Vector3(e,y+high*.27,s*e),Vector3.UP,.10,.08,mat,tone.call())
				m.beam(Vector3(d,y,s*d),Vector3(-e,y+high*.27,s*e),Vector3.UP,.10,.08,mat,tone.call())
	kit.boards(Vector3(-w*.6,high*.84+.1,0),Vector3(w*.6,high*.84+.1,0),Vector3.BACK,w*1.1,.25)
	var hub:=Vector3(0,high+.42,0);var r:=.62 if not iron else 1.0
	for s:float in [-1.,1.]:m.beam(Vector3(s*.34,high-.1,0),Vector3(s*.34,high+.52,0),Vector3.BACK,.20,.10,mat,tone.call())
	m.pole(hub-Vector3(.44,0,0),hub+Vector3(.44,0,0),.05,.05,"iron",Kit.IRON,8)
	for i in 16:
		var u:=TAU*i/16.;var v:=TAU*(i+1)/16.
		var a:=hub+Vector3(0,cos(u),sin(u))*r;var b:=hub+Vector3(0,cos(v),sin(v))*r
		m.beam(a,b,Vector3.RIGHT,.10,.09,"timber" if not iron else "iron",tone.call(),false)
		if i%4==0:m.beam(hub,a,Vector3.RIGHT,.06,.06,"timber" if not iron else "iron",tone.call())
	m.pole(hub+Vector3(0,0,r),Vector3(0,1.2,r*.85),.018,.018,"oldreed" if not iron else "iron",Color("dcc99a") if not iron else Kit.IRON,5,false)
	m.box(Vector3(0,.95,r*.85),Vector3(.62,.72,.55),"timber",timber())
	if not iron:
		kit.gable(Vector3(0,high+1.05,0),1.05,.95,.55,["oldreed","oldreed","romantile","shingle","claytile","slate","slate"][age])
		for s:float in [-1.,1.]:
			for f:float in [-1.,1.]:m.beam(Vector3(s*.72,high*.84,f*.6),Vector3(s*.72,high+1.02,f*.6),Vector3.RIGHT,.10,.10,"timber",timber())
		return
	# The engine house turns the drum; a narrow yard has no room for one.
	if tight<.8:return
	kit.shed(Vector3(5.8,0,0),4.2,3.2,3.0,1.3,false)
	m.turned(Vector3(7.4,0,-2.3),[[.62,-.4],[.62,.4],[.50,.5],[.40,6.6],[.50,6.7],[.50,6.95],[.36,6.95],[.36,6.6]],"brick",Color(.96,.9,.86),14)
	m.pole(Vector3(3.8,1.9,0),hub+Vector3(.05,r,0),.02,.02,"iron",Kit.IRON,5,false)

## Sleepers and rails over the uneven yard, with loaded wagons.
func track(from:float,reach:float)->void:
	var m:=kit.m
	var rail:="iron" if age>=4 else "timber"
	var to:=clampf(reach,9.,38.)
	var steps:=ceili((to-from)/.78)
	var last:=0.
	for i in steps+1:
		var z:=from+i*(to-from)/steps
		var y:=below(0.,z,0.)
		m.beam(Vector3(-.62,y+.03,z),Vector3(.62,y+.03,z),Vector3.BACK,.17,.10,"timber",timber(.22))
		if i>0:
			var back:=from+(i-1)*(to-from)/steps
			for s:float in [-.36,.36]:m.beam(Vector3(s,last+.12,back),Vector3(s,y+.12,z),Vector3.RIGHT,.06 if age>=4 else .10,.10,rail,Color("6a5f57") if age>=4 else timber())
		last=y
	for z:float in [from+3.4,from+(to-from)*.62]:wagon(Vector3(0,below(0.,z,0.)+.17,z))
	# A stop of crossed timbers at the far end.
	for s:float in [-1.,1.]:m.beam(Vector3(s*.6,last,to+.2),Vector3(-s*.6,last+.85,to+.2),Vector3.UP,.14,.14,"timber",timber())

func wagon(at:Vector3)->void:
	var m:=kit.m
	for s:float in [-1.,1.]:
		for z:float in [-.36,.36]:m.pole(at+Vector3(s*.30,.14,z),at+Vector3(s*.41,.14,z),.15,.15,"timber" if age<4 else "iron",timber().darkened(.2) if age<4 else Kit.IRON,10)
	for z:float in [-.36,.36]:m.pole(at+Vector3(-.44,.14,z),at+Vector3(.44,.14,z),.028,.028,"iron",Kit.IRON,6)
	if kind=="stone":
		kit.boards(at+Vector3(0,.34,-.8),at+Vector3(0,.34,.8),Vector3.RIGHT,.95,.24)
		m.box(at+Vector3(0,.66,0),Vector3(.80,.62,1.25),"limewash",kit.tint(ORE.stone,.06))
		m.pole(at+Vector3(-.42,.99,0),at+Vector3(.42,.99,0),.016,.016,"oldreed",Color("dcc99a"),5)
		return
	for i in 3:
		for s:float in [-1.,1.]:
			m.beam(at+Vector3(s*(.34+.03*i),.38+i*.19,-.62),at+Vector3(s*(.34+.03*i),.38+i*.19,.62),Vector3.UP,.18,.045,"paletimber",timber(.2))
			m.beam(at+Vector3(-.36-.03*i,.38+i*.19,s*.62),at+Vector3(.36+.03*i,.38+i*.19,s*.62),Vector3.UP,.18,.045,"paletimber",timber(.2))
	kit.boards(at+Vector3(0,.32,-.62),at+Vector3(0,.32,.62),Vector3.RIGHT,.72,.24)
	for s:float in [-1.,1.]:
		for z:float in [-.45,.45]:m.beam(at+Vector3(s*.42,.30,z),at+Vector3(s*.45,.86,z),Vector3.BACK,.06,.02,"iron",Kit.IRON)
	m.quad(at+Vector3(-.36,.74,.58),at+Vector3(.36,.74,.58),at+Vector3(.36,.74,-.58),at+Vector3(-.36,.74,-.58),"claydeck",ORE[kind].darkened(.25))
	loose(kit,at+Vector3(0,.76,0),Vector2(.30,.50),20,Vector2(.09,.17),.08)

func barrow()->void:
	var m:=kit.m
	m.pole(Vector3(-.035,.22,.75),Vector3(.035,.22,.75),.22,.22,"timber",timber(),12)
	for s:float in [-1.,1.]:
		m.pole(Vector3(s*.08,.24,.80),Vector3(s*.30,.52,-.95),.03,.026,"timber",timber(),6)
		m.pole(Vector3(s*.24,.42,-.35),Vector3(s*.27,.0,-.42),.026,.024,"timber",timber(),6)
		m.beam(Vector3(s*.24,.60,-.42),Vector3(s*.16,.52,.48),Vector3.UP,.26,.035,"paletimber",timber())
	m.beam(Vector3(-.20,.56,.48),Vector3(.20,.56,.48),Vector3.UP,.30,.035,"paletimber",timber())
	kit.boards(Vector3(0,.42,-.42),Vector3(0,.40,.50),Vector3.RIGHT,.44,.2)
	loose(kit,Vector3(0,.54,.02),Vector2(.14,.32),12,Vector2(.06,.12),.08)

## A wooden launder carries the water of the mine into a ditch.
func drain(long:float)->void:
	var m:=kit.m
	var steps:=ceili(long/1.6)
	for i in steps:
		var z0:=i*long/steps;var z1:=(i+1)*long/steps
		var y0:=maxf(.08,.42-z0*.04)+below(0.,z0,0.);var y1:=maxf(.08,.42-z1*.04)+below(0.,z1,0.)
		for s:float in [-1.,1.]:m.beam(Vector3(s*.21,y0+.10,z0),Vector3(s*.21,y1+.10,z1),Vector3.UP,.24,.045,"paletimber",timber(.2))
		m.beam(Vector3(0,y0,z0),Vector3(0,y1,z1),Vector3.RIGHT,.42,.045,"paletimber",timber(.2))
		m.quad(Vector3(-.19,y0+.13,z0),Vector3(-.19,y1+.13,z1),Vector3(.19,y1+.13,z1),Vector3(.19,y0+.13,z0),"paint",Color("35423d"))
		for s:float in [-1.,1.]:m.beam(Vector3(s*.26,y0-.55,z0+.1),Vector3(s*.24,y0+.2,z0+.1),Vector3.RIGHT,.08,.08,"timber",timber())
	var end:=below(0.,long,0.)
	# A small settling pond, banked with field stones.
	m.turned(Vector3(0,end+.05,long+1.15),[[1.25,.0],[.0,.001]],"paint",Color("33453f"),18)
	for i in 17:
		var u:=TAU*i/17.+kit.r.randf_range(-.1,.1)
		kit.boulders.append([1+i%2,Transform3D(Basis(Vector3.UP,kit.r.randf()*TAU).scaled(Vector3.ONE*kit.r.randf_range(.17,.27)),Vector3(cos(u)*1.28,end+.05,long+1.15+sin(u)*1.28)),0])

# ------------------------------------------------------------------ quarry
func blocks()->void:
	var m:=kit.m;var r:=kit.r
	for i in 9:
		var on:=i>=6
		var x:=(i%3)*1.45-1.4+(.6 if on else 0.);var z:=(0. if i<3 else 1.15) if not on else .55
		if on and i==8:continue
		m.box(Vector3(x,.36+(.66 if on else 0.),z),Vector3(1.22+r.randf_range(-.1,.1),.62,.78),"limewash",kit.tint(ORE.stone.darkened(.12),.12),r.randf_range(-.06,.06))
	for x:float in [-1.7,1.7]:m.pole(Vector3(x,.03,-.6),Vector3(x,.03,1.8),.06,.06,"timber",timber(),7)
	m.turned(Vector3(-1.1,0,2.7),[[.46,.0],[.46,.78],[.0,.78]],"limewash",kit.tint(ORE.stone,.05),18)
	m.pole(Vector3(.3,.42,2.85),Vector3(1.4,.42,2.65),.42,.42,"limewash",kit.tint(ORE.stone,.05),18)

## A block being split from the bed: wedges stand in a row of holes.
func wedged()->void:
	var m:=kit.m
	m.box(Vector3(0,.42,0),Vector3(1.9,.9,1.05),"limewash",kit.tint(ORE.stone.darkened(.14),.06),.05)
	for i in 6:m.pole(Vector3(-.75+i*.30,.86,.05),Vector3(-.75+i*.30,1.02,.05),.012,.026,"iron",Kit.IRON,5)
	m.group="detail"
	tools(Vector3(1.4,0,.7))
	loose(kit,Vector3(0,.02,1.05),Vector2(1.6,.45),16,Vector2(.04,.11))
	m.group="walls"

func mason()->void:
	var m:=kit.m
	kit.shed(Vector3.ZERO,3.8,2.6,2.3,.95,true)
	m.box(Vector3(-.6,.34,-.1),Vector3(1.1,.62,.62),"limewash",kit.tint(ORE.stone.darkened(.10),.05),.1)
	m.turned(Vector3(1.0,0,-.2),[[.36,.0],[.36,.10],[.27,.16],[.25,.86],[.34,.94],[.34,1.06],[.0,1.06]],"limewash",kit.tint(ORE.stone,.04),16)
	m.group="detail"
	tools(Vector3(1.75,0,.4))
	loose(kit,Vector3(0,.02,-.65),Vector2(1.4,.85),13,Vector2(.04,.10))
	m.group="walls"

## Shear legs with a long jib, stayed by ropes; a block hangs in its slings.
func derrick()->void:
	var m:=kit.m
	var mat:="iron" if age>=5 else "timber"
	var tone:=func()->Color:return Color("5b5048") if age>=5 else timber()
	var top:=Vector3(0,5.6,0)
	for s:float in [-1.,1.]:m.pole(Vector3(s*1.35,-.4,.6),top+Vector3(s*.10,0,0),.13,.10,mat,tone.call(),9)
	m.pole(Vector3(0,-.4,-1.9),top,.12,.10,mat,tone.call(),9)
	m.beam(Vector3(-.95,1.5,.44),Vector3(.95,1.5,.44),Vector3.UP,.16,.13,mat,tone.call())
	m.pole(Vector3(-.98,1.05,.52),Vector3(.98,1.05,.52),.15,.15,"timber",timber(),10)
	for s:float in [-1.,1.]:
		for i in 4:m.pole(Vector3(s*1.06,1.05,.52),Vector3(s*1.06,1.05+cos(TAU*i/4.+.3)*.55,.52+sin(TAU*i/4.+.3)*.55),.026,.022,"timber",timber(),6)
	var tip:=Vector3(-.6,6.2,3.6)
	m.pole(Vector3(0,1.9,.4),tip,.13,.085,mat,tone.call(),9)
	m.pole(top,tip,.018,.018,"oldreed",Color("dcc99a"),5,false)
	m.pole(Vector3(0,1.15,.60),top,.016,.016,"oldreed",Color("dcc99a"),5,false)
	var hook:=tip-Vector3.UP*3.4
	m.pole(tip,hook,.018,.018,"oldreed",Color("dcc99a"),5,false)
	m.turned(hook,[[.0,.0],[.07,.03],[.08,.14],[.04,.24],[.0,.26]],"iron",Kit.IRON,8)
	for s:float in [-1.,1.]:m.pole(hook,hook+Vector3(s*.5,-.72,0),.014,.014,"oldreed",Color("dcc99a"),5,false)
	m.box(hook-Vector3.UP*1.06,Vector3(1.15,.66,.72),"limewash",kit.tint(ORE.stone.darkened(.12),.05),.2)
	for s:float in [-1.,1.]:m.pole(top,Vector3(s*4.,.0,-3.6),.014,.014,"oldreed",Color("cbb88a"),5,false)

func scaffold()->void:
	var m:=kit.m
	# Every pole finds its own ground; the planks lie level above the lowest foot.
	var feet:={};var low:=INF
	for i in 3:
		for z:float in [0.,1.25]:
			feet[Vector2(-2.2+i*2.2,z)]=below(-2.2+i*2.2,z,0.)
			low=minf(low,feet[Vector2(-2.2+i*2.2,z)])
	for foot_:Vector2 in feet:m.pole(Vector3(foot_.x,minf(feet[foot_],low+3.4)-.3,foot_.y),Vector3(foot_.x,low+5.3,foot_.y),.065,.05,"timber",timber(),7)
	for k in 2:
		var y:=low+2.05+k*1.95
		for z:float in [0.,1.25]:m.pole(Vector3(-2.5,y-.12,z),Vector3(2.5,y-.12,z),.05,.05,"timber",timber(),6)
		for i in 3:m.pole(Vector3(-2.2+i*2.2,y-.06,-.3),Vector3(-2.2+i*2.2,y-.06,1.5),.045,.045,"timber",timber(),6)
		for i in 4:m.beam(Vector3(-2.45,y,.12+i*.30),Vector3(2.45,y,.12+i*.30),Vector3.BACK,.28,.045,"paletimber",timber(.2))
		m.pole(Vector3(-2.5,y+.95,1.25),Vector3(2.5,y+.95,1.25),.035,.035,"timber",timber(),6)
	kit.ladder(Vector3(1.2,low+1.1,1.62),Vector3.RIGHT,Vector3(0,.25,.97).normalized(),1.1,-1.2)
	kit.ladder(Vector3(-1.2,low+3.1,1.45),Vector3.RIGHT,Vector3(0,.25,.97).normalized(),1.1,-1.1)

func sledge()->void:
	var m:=kit.m
	for i in 7:m.pole(Vector3(-.95,.07,-1.8+i*.62),Vector3(.95,.07,-1.8+i*.62),.07,.065,"timber",timber(.2),8)
	for s:float in [-1.,1.]:m.beam(Vector3(s*.42,.22,-1.35),Vector3(s*.42,.22,1.35),Vector3.RIGHT,.16,.16,"timber",timber())
	for i in 4:m.beam(Vector3(-.62,.35,-1.05+i*.7),Vector3(.62,.35,-1.05+i*.7),Vector3.BACK,.18,.09,"timber",timber())
	m.box(Vector3(0,.76,0),Vector3(.92,.72,1.5),"limewash",kit.tint(ORE.stone.darkened(.12),.05))
	for s:float in [-1.,1.]:m.pole(Vector3(s*.42,.24,1.35),Vector3(s*.2,.10,3.2),.02,.02,"oldreed",Color("dcc99a"),5)

# ------------------------------------------------------------------ clay and oil
func bricks()->void:
	var m:=kit.m;var r:=kit.r
	for row in 2:
		var z:=row*2.3
		for k in 3:
			for i in 9:
				if k==2 and i%4==3:continue
				m.box(Vector3(-1.9+i*.42+(.1 if k%2 else 0.),.16+k*.18,z),Vector3(.34,.14,.62),"mudbrick",kit.tint(Color("d9966c"),.18),r.randf_range(-.05,.05))
		for x:float in [-2.3,.0,2.3]:
			for f:float in [-.55,.55]:m.pole(Vector3(x,-.3,z+f),Vector3(x,1.15,z+f),.045,.04,"timber",timber(),6)
		roof_long(Vector3(0,1.16,z),2.6,.9,.42)

## A low roof with its ridge along x.
func roof_long(at:Vector3,x:float,z:float,rise:float)->void:
	var m:=kit.m
	for s:float in [-1.,1.]:
		var a:=at+Vector3(-x*s,0,z*s);var b:=at+Vector3(x*s,0,z*s);var c:=at+Vector3(x*s,rise,0);var d:=at+Vector3(-x*s,rise,0)
		m.quad(a,b,c,d,"oldreed",Color(.95,.93,.9));m.quad(b-Vector3.UP*.06,a-Vector3.UP*.06,d-Vector3.UP*.06,c-Vector3.UP*.06,"boards",kit.wood.darkened(.35))
		m.quad(a-Vector3.UP*.06,b-Vector3.UP*.06,b,a,"oldreed",Color(.8,.78,.74))
	m.pole(at+Vector3(-x-.04,rise,0),at+Vector3(x+.04,rise,0),.07,.07,"oldreed",Color(.92,.9,.86),7)

func kiln()->void:
	var m:=kit.m
	m.turned(Vector3.ZERO,[[1.75,-.3],[1.72,.9],[1.55,1.5],[1.12,2.1],[.55,2.45],[.42,2.5],[.42,2.85],[.26,2.85],[.26,2.4]],"brick" if age>=2 else "mudbrick",Color(.95,.86,.80),20)
	m.box(Vector3(0,.42,1.72),Vector3(1.15,1.15,.5),"brick" if age>=2 else "mudbrick",Color(.92,.84,.78))
	m.quad(Vector3(-.32,.02,1.985),Vector3(.32,.02,1.985),Vector3(.32,.72,1.985),Vector3(-.32,.72,1.985),"paint",Color("2a120a"))
	m.quad(Vector3(-.22,.05,1.99),Vector3(.22,.05,1.99),Vector3(.12,.34,1.99),Vector3(-.12,.34,1.99),"paint",Color("ff9a3c"))
	kit.stack(Vector3(2.6,0,.6),Vector3.BACK,1.9)

func oil_derrick()->void:
	var m:=kit.m
	var high:=11.5
	for s:float in [-1.,1.]:
		for f:float in [-1.,1.]:m.beam(Vector3(s*1.9,-.4,f*1.9),Vector3(s*.45,high,f*.45),Vector3.RIGHT,.20,.20,"timber",timber())
	for k in 6:
		var t:=k/6.;var u:=(k+1)/6.
		var d:=lerpf(1.9,.45,t);var e:=lerpf(1.9,.45,u)
		for s:float in [-1.,1.]:
			m.beam(Vector3(-e,high*u,s*e),Vector3(e,high*u,s*e),Vector3.UP,.13,.09,"timber",timber())
			m.beam(Vector3(s*e,high*u,-e),Vector3(s*e,high*u,e),Vector3.UP,.13,.09,"timber",timber())
			m.beam(Vector3(-d,high*t,s*d),Vector3(e,high*u,s*e),Vector3.UP,.09,.07,"timber",timber())
			m.beam(Vector3(s*d,high*t,d),Vector3(s*e,high*u,-e),Vector3.UP,.09,.07,"timber",timber())
	m.pole(Vector3(0,.0,0),Vector3(0,high-.6,0),.05,.05,"iron",Kit.IRON,6)
	m.turned(Vector3.ZERO,[[.34,.0],[.34,.9],[.16,1.0],[.16,1.4],[.0,1.4]],"iron",Kit.IRON,12)
	m.beam(Vector3(0,2.6,.4),Vector3(-3.6,2.2,.4),Vector3.UP,.28,.22,"timber",timber())
	m.beam(Vector3(-1.9,-.3,.4),Vector3(-1.9,2.4,.4),Vector3.RIGHT,.26,.26,"timber",timber())
	kit.shed(Vector3(-4.8,0,.4),2.8,2.4,2.2,.8,false)
