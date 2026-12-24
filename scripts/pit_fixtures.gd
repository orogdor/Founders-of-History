extends RefCounted
## Places of work inside the yard of a mine, a quarry or a clay pit: the bed of stone, the
## clay bank, the rock face with its ore and the shaft, in the timber and stone of the age.
## They take the room that the plan of the building reserves for them.
const Kit=preload("res://scripts/harbor_kit.gd")
const Works=preload("res://scripts/mine_works.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Catalogue=preload("res://data/house_editor_catalog.json")
const PLACES:={"quarry":"stone","claypit":"clay","coppermine":"copper","tinmine":"tin","mine":"ore","gem_mine":"gems"}
## Room each of them needs, in metres.
const ROOM:={"quarrySite":Vector2(4.4,3.0),"claySite":Vector2(3.5,2.7),"bronzeOutcrop":Vector2(3.1,2.5),"shaft":Vector2(3.6,2.3),"bronzeSledge":Vector2(1.7,1.2),"bronzeBlocks":Vector2(1.9,1.5),"ore":Vector2(1.35,1.1)}

static func create(type:String,design:Dictionary,age:int,variant:int)->Node3D:
	var place:=str(design.get("id","")).get_slice("@",0)
	if age<1 or not ROOM.has(type) or not PLACES.has(place):return null
	var works:=Works.new()
	works.kind=PLACES[place];works.age=clampi(age,1,6)
	works.kit=Kit.new(works.age,variant*7+type.length()+place.length()*3)
	works.kit.rocks_seen=130.
	var node:=Node3D.new();node.name="Item_"+type
	match type:
		"quarrySite":bed(works)
		"claySite":bank(works)
		"bronzeOutcrop":face(works)
		"shaft":
			works.windlass(node,age>=2)
			works.tools(Vector3(-1.5,0,.55))
		"bronzeSledge":sledge(works)
		"bronzeBlocks":blocks(works)
		"ore":ore(works,Vector3.ZERO,.55)
	Works.own_rock(node,works.kit,works.kind)
	works.kit.install(node,"Pit")
	var seat:Array=Catalogue.data.itemSizes[type]
	var room:Vector2=ROOM[type]
	node.scale=Vector3.ONE*minf(Plan.units_per_m(design)/Plan.PX_PER_M,minf(float(seat[0])/Plan.PX_PER_M/room.x,float(seat[1])/Plan.PX_PER_M/room.y))
	return node

## Height of a heap at an offset, both in radii of the heap.
static func tipped(u:Vector2,seed_:int)->float:
	var turn:=u.angle()
	var d:=u.length()*(1.+.09*sin(turn*3.+seed_)+.05*sin(turn*7.+seed_*2.1))
	return 1.08*(1.-sqrt(d*d+.03))+.045*sin(u.x*8.+seed_)*sin(u.y*7.+seed_*1.7)*maxf(0.,1.-d)

## A smooth heap of clay, earth or ore.
static func mound(kit:Kit,at:Vector3,wide:Vector2,high:float,tone:Color,seed_:int)->void:
	var n:=11;var reach:=1.08
	var spot:=func(i:int,j:int)->Array:
		var u:=Vector2(-reach+2.*reach*i/n,-reach+2.*reach*j/n)
		var slope:=Vector2(tipped(u+Vector2(.06,0),seed_)-tipped(u-Vector2(.06,0),seed_),tipped(u+Vector2(0,.06),seed_)-tipped(u-Vector2(0,.06),seed_))*high/.12
		return [at+Vector3(u.x*wide.x,tipped(u,seed_)*high,u.y*wide.y),Vector3(-slope.x/wide.x,1.,-slope.y/wide.y).normalized(),Vector2(u.x*wide.x,u.y*wide.y)]
	for j in n:
		for i in n:
			var c:=[spot.call(i,j+1),spot.call(i+1,j+1),spot.call(i+1,j),spot.call(i,j)]
			if maxf(maxf(c[0][0].y,c[1][0].y),maxf(c[2][0].y,c[3][0].y))<at.y-.02:continue
			kit.m.face(PackedVector3Array([c[0][0],c[1][0],c[2][0],c[3][0]]),PackedVector2Array([c[0][2],c[1][2],c[2][2],c[3][2]]),"claydeck",tone,PackedVector3Array([c[0][1],c[1][1],c[2][1],c[3][1]]))

static func chips(works,count:int,at:Vector3,spread:Vector2)->void:
	Works.loose(works.kit,at+Vector3.UP*.02,spread,count/2,Vector2(.04,.10))

static func rocks(kit:Kit,list:Array)->void:
	for i in list.size():
		var at:Vector3=list[i][0];var size:float=list[i][1]
		kit.boulders.append([1+i%2,Transform3D(Basis(Vector3.UP,kit.r.randf()*TAU).scaled(Vector3(size,size*1.12,size*.92)),at),0])

static func ore(works,at:Vector3,wide:float)->void:
	for row:Array in preload("res://scripts/rock_kit.gd").heap("tip",0,int(wide*20.)):
		var pose:Transform3D=row[1]
		works.kit.boulders.append([row[0],Transform3D(pose.basis.scaled(Vector3.ONE*wide),pose.origin*wide+at),0])

## Living rock, two courses cut from it, and the next block raised with levers.
static func bed(works)->void:
	var kit:Kit=works.kit;var m:=kit.m;var r:=kit.r
	var tone:Color=Works.ORE.stone.darkened(.13)
	rocks(kit,[[Vector3(-1.75,.06,-.72),.62],[Vector3(-1.0,.22,-1.02),.70],[Vector3(-.1,.30,-1.10),.74],[Vector3(.85,.20,-1.0),.70],[Vector3(1.70,.02,-.70),.60],[Vector3(-1.95,-.05,.15),.40],[Vector3(1.95,-.06,.10),.38]])
	for i in 3:m.box(Vector3(-1.16+i*1.18,.27,-.22),Vector3(1.14,.56,.84),"limewash",kit.tint(tone,.12),r.randf_range(-.03,.03))
	for i in 2:m.box(Vector3(-.60+i*1.17,.82,-.58),Vector3(1.12,.54,.74),"limewash",kit.tint(tone,.12),r.randf_range(-.03,.03))
	for i in 6:m.pole(Vector3(-1.52+i*.22,.53,.0),Vector3(-1.52+i*.22,.68,.0),.011,.024,"iron" if works.age>=2 else "timber",Kit.IRON if works.age>=2 else kit.tint(kit.wood),5)
	m.box(Vector3(.45,.34,.86),Vector3(1.12,.50,.70),"limewash",kit.tint(tone,.06),.10)
	for x:float in [.12,.78]:m.pole(Vector3(x,.05,.45),Vector3(x,.05,1.30),.05,.05,"timber",kit.tint(kit.wood),7)
	for x:float in [.05,.85]:m.pole(Vector3(x,.03,1.02),Vector3(x+.10,.95,1.62),.036,.028,"timber",kit.tint(kit.wood),7)
	works.tools(Vector3(-1.3,0,.85))
	chips(works,26,Vector3(0,0,.85),Vector2(1.9,.55))

## The dug bank, a heap of fresh clay, planks over the mud and lumps set out to dry.
static func bank(works)->void:
	var kit:Kit=works.kit;var m:=kit.m;var r:=kit.r
	var tone:=Color("b39d89") # the clay ground texture is warm by itself
	mound(kit,Vector3(-.55,-.05,-.50),Vector2(1.15,.80),.98,tone,2)
	mound(kit,Vector3(.75,-.05,-.62),Vector2(.95,.66),.72,tone.darkened(.10),5)
	mound(kit,Vector3(1.10,-.03,.40),Vector2(.55,.46),.42,tone.lightened(.06),3)
	kit.boards(Vector3(-1.55,.05,.42),Vector3(.45,.05,.62),Vector3.BACK,.52,.26)
	for row in 2:
		for i in 5:m.box(Vector3(-1.38+i*.34,.17+row*.17,.48+.02*sin(i*2.)),Vector3(.29,.15,.22),"mudbrick",kit.tint(tone.lightened(.12),.16),r.randf_range(-.08,.08))
	m.group="detail"
	kit.basket(Vector3(.62,0,.95),false)
	for i in 2:
		var foot:=Vector3(-.35+i*.22,.52-.08*i,-.12+i*.04)
		m.pole(foot,foot+Vector3(.10,1.05,.34),.02,.018,"timber",kit.tint(kit.wood),6)
		m.beam(foot+Vector3(-.02,-.16,-.05),foot+Vector3(.01,.06,.02),Vector3.RIGHT,.17,.025,"timber",kit.tint(kit.wood).darkened(.15))
	m.group="walls"

## Rock with its vein laid open, a prop against the overhang and sorted pieces below.
static func face(works)->void:
	var kit:Kit=works.kit;var m:=kit.m
	rocks(kit,[[Vector3(-1.0,.10,-.45),.72],[Vector3(-.10,.34,-.66),.82],[Vector3(.88,.12,-.42),.70],[Vector3(-1.25,-.04,.30),.40],[Vector3(1.28,-.05,.26),.38]])
	for s:float in [-1.,1.]:m.pole(Vector3(s*.62,-.05,.62),Vector3(s*.50,1.12,.06),.06,.055,"timber",kit.tint(kit.wood),8)
	m.beam(Vector3(-.78,1.15,.05),Vector3(.78,1.15,.05),Vector3.UP,.13,.15,"timber",kit.tint(kit.wood))
	works.tools(Vector3(1.1,0,.55))
	ore(works,Vector3(-.15,0,.80),.48)

static func sledge(works)->void:
	var kit:Kit=works.kit;var m:=kit.m
	for s:float in [-1.,1.]:
		m.beam(Vector3(-.72,.09,s*.32),Vector3(.60,.09,s*.32),Vector3.UP,.13,.10,"timber",kit.tint(kit.wood))
		m.beam(Vector3(.58,.09,s*.32),Vector3(.80,.24,s*.32),Vector3.UP,.12,.10,"timber",kit.tint(kit.wood))
	for i in 5:m.beam(Vector3(-.60+i*.27,.19,-.42),Vector3(-.60+i*.27,.19,.42),Vector3.RIGHT,.17,.05,"paletimber",kit.tint(kit.wood))
	if works.kind=="stone":
		m.box(Vector3(-.08,.45,0),Vector3(.92,.46,.60),"limewash",kit.tint(Works.ORE.stone.darkened(.12),.06),.05)
		for x:float in [-.32,.18]:m.beam(Vector3(x,.70,-.33),Vector3(x,.70,.33),Vector3.RIGHT,.05,.03,"oldreed",Color("dcc99a"))
	else:
		for i in 2:kit.basket(Vector3(-.32+i*.52,.21,0),false)
	m.pole(Vector3(.78,.22,-.30),Vector3(.78,.22,.30),.022,.022,"oldreed",Color("dcc99a"),5)

static func blocks(works)->void:
	var kit:Kit=works.kit;var m:=kit.m;var tone:Color=Works.ORE.stone.darkened(.12)
	for x:float in [-.52,.48]:m.pole(Vector3(x,.05,-.62),Vector3(x,.05,.62),.05,.05,"timber",kit.tint(kit.wood),7)
	m.box(Vector3(-.40,.33,-.28),Vector3(.86,.46,.52),"limewash",kit.tint(tone,.1),.02)
	m.box(Vector3(.50,.33,-.26),Vector3(.84,.46,.54),"limewash",kit.tint(tone,.1),-.03)
	m.box(Vector3(-.02,.33,.33),Vector3(1.05,.46,.50),"limewash",kit.tint(tone,.1),.01)
	m.box(Vector3(.02,.79,-.12),Vector3(.95,.44,.56),"limewash",kit.tint(tone,.1),.06)
	chips(works,10,Vector3(0,0,.62),Vector2(.8,.16))
