extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Pure geometry shared by placement, routing, residents and the local scene.
## Save data contains plain numbers in tile metres. Local forward is +Z.

const KEY:="publicWorksV1"
const KINDS:=["square","seat","lamp","game","play","music","garden","timber","stone","road"]
const LINES:=["timber","stone","road"]
const MELODY:=["drum","lyre","lyre","psaltery","dulcimer","piano","piano"]
const NAMES:={
	"square":["Campfire circle","Sun court","Forum","Market square","Fountain square","Clock square","Civic plaza"],
	"seat":["Sitting log","Plank seat","Stone bench","Oak settle","Carved bench","Cast iron bench","Park bench"],
	"lamp":["Pine torch","Bronze brazier","Oil lamp","Watch lantern","Glass lantern","Gaslight","Streetlight"],
	"game":["Counting stones","Twenty squares","Mill game","Nine men's morris","Chess table","Chess table","Chess table"],
	"play":["Hoop toss","Hoop toss","Quoit court","Skittles","Skittles","Bowling green","Ball court"],
	"music":["Drum circle","Bull lyre","Kithara","Psaltery","Hammered dulcimer","Street piano","Keyboard stage"],
	"garden":["Wildflowers","Herb bed","Courtyard flowers","Herb garden","Flower border","Public flower bed","Street planter"],
	"timber":["Wattle fence","Wattle fence","Cross rail fence","Picket fence","Scalloped fence","Painted fence","Slatted fence"],
	"stone":["Dry stone fence","Dry stone fence","Dressed stone fence","Stone fence","Capped stone fence","Brick fence","Stone fence"],
	"road":["Packed path","Packed path","Paved road","Cobbled street","Paved street","Paved street","Paved street"]
}
const HALF:={"square":Vector2(6.6,6.6),"seat":Vector2(1.19,.96),"lamp":Vector2(.44,.44),
	"game":Vector2(.96,1.52),"play":Vector2(1.62,2.25),"music":Vector2(1.5,1.53),"garden":Vector2(1.29,.94)}
const PRICES:={"square":{"wood":12,"stone":8},"seat":{"wood":2},"lamp":{"wood":1,"stone":1},
	"game":{"wood":3,"stone":1},"play":{"wood":3},"music":{"wood":4},"garden":{"wood":1},
	"timber":{"wood":1},"stone":{"stone":2},"road":{"stone":1}}
const LIGHT_HEIGHT:=[2.19,2.31,2.49,2.57,2.82,3.12,3.46]
const STAND:=Vector2(0.,3.59)
const BOARD:=Vector2(3.77,3.57)
const POSTS:=[Vector2(-5.1,.55),Vector2(5.1,-.55)]
const RING:=3.6
const BENCH_COUNT:=5

static func market_hours(now:float)->bool:
	var minute:=fposmod(now+480.,1440.)
	return (minute>=420. and minute<720.) or (minute>=1020. and minute<1080.)

static func title(kind:String,age:int)->String:
	return TranslationServer.translate(NAMES[kind][clampi(age,0,6)])

static func entries(ctx:Dictionary)->Array:
	return ctx.get("world",{}).get(KEY,[])

static func ready(p:Dictionary,now:float)->bool:
	return float(p.get("readyAt",0.))<=now

static func center(p:Dictionary)->Vector2:
	return Vector2(p.x,p.z)

static func angle(p:Dictionary)->float:
	return float(p.get("yaw",0.))

static func at(p:Dictionary,offset:Vector2)->Vector2:
	return center(p)+offset.rotated(-angle(p))

static func local(p:Dictionary,point:Vector2)->Vector2:
	return (point-center(p)).rotated(angle(p))

static func seat_offset(i:int)->Vector2:
	return Vector2.DOWN.rotated((i+1)*TAU/6.)*RING

static func half(p:Dictionary)->Vector2:
	if p.kind in LINES:return Vector2(float(p.length)*.5,1.02 if p.kind=="road" else .28)
	return HALF.get(p.kind,Vector2.ZERO)

static func polygon(p:Dictionary,pad:=0.)->PackedVector2Array:
	var result:=PackedVector2Array()
	if p.kind=="square":
		for i in 20:result.append(at(p,Vector2.RIGHT.rotated(i*TAU/20.)*(HALF.square.x+pad)))
	else:
		var s:=half(p)+Vector2.ONE*pad
		for d in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]:result.append(at(p,s*d))
	return result

static func inside(p:Dictionary,point:Vector2,pad:=0.)->bool:
	if p.kind=="square":return point.distance_squared_to(center(p))<=pow(HALF.square.x+pad,2)
	var d:=local(p,point).abs()
	var s:=half(p)
	return d.x<=s.x+pad and d.y<=s.y+pad

static func create(kind:String,start:Vector2,yaw:=0.,end:=Vector2.ZERO)->Dictionary:
	var mid:=start
	var length:=0.
	if kind in LINES:
		mid=(start+end)*.5
		yaw=-(end-start).angle()
		length=start.distance_to(end)
	return {"kind":kind,"x":mid.x,"z":mid.y,"yaw":yaw,"length":length}

# The cursor may pick up an old end even after closing the tool or saving.
# Snapping to a square ends at its outer course, clear of the seats and posts.
static func joint(ctx:Dictionary,kind:String,point:Vector2)->Vector2:
	Aside.breathe()
	if kind not in LINES:return point
	var best:=1.15*1.15
	var target:=point
	for p:Dictionary in entries(ctx):
		if kind=="road" and p.kind=="square":
			var radius:=point.distance_to(center(p))
			if absf(radius-6.46)<1.86:
				var pos:=center(p)+center(p).direction_to(point)*6.46
				var d:=pos.distance_squared_to(point)
				if target==point or d<best:
					best=d
					target=pos
			continue
		if p.kind not in LINES or (kind=="road")!=(p.kind=="road"):continue
		if point.distance_squared_to(center(p))>pow(p.length*.5+1.16,2):continue
		var end:=Vector2(p.length*.5,0.)
		for tip in [at(p,end),at(p,-end)]:
			var dist:=point.distance_squared_to(tip)
			if dist<best:
				best=dist
				target=tip
	return target

static func cost(p:Dictionary,age:int)->Dictionary:
	if p.kind=="square" and age>0:return {"wood":12,"stone":24}
	if p.kind=="seat" and age==2:return {"stone":3}
	var price:Dictionary=PRICES[p.kind].duplicate()
	if p.kind in LINES:
		var units:=maxi(1,ceili(float(p.length)/(4. if p.kind=="road" else 2.)-.00001))
		for k in price:price[k]*=units
	return price

# Reserve the usable space around furniture for construction, but block
# pedestrians only at real obstacles. A chair is reached from its own cell.
static func solid(p:Dictionary,q:Vector2)->bool:
	match p.kind:
		"timber","stone":return absf(q.y)<=.71 and absf(q.x)<=float(p.length)*.5+.45
		"square":
			return q.length_squared()<=2.4 or (absf(q.x-BOARD.x)<1.1 and absf(q.y-BOARD.y)<.51) or (absf(q.x-STAND.x)<1.05 and absf(q.y-STAND.y)<.51)
		"game":return absf(q.x)<.61 and absf(q.y)<.53
		"music":return absf(q.x)<.79 and absf(q.y)<.47
		"garden":return absf(q.x)<=1.11 and absf(q.y)<.58
	return false

# LocalNavigation calls this on rebuild and on an isolated construction test.
# Only visit the strips touched by the item, including diagonal fence posts.
static func paint(nav,p:Dictionary)->void:
	Aside.breathe()
	var size:=half(p)
	var dir:=Vector2.RIGHT.rotated(-angle(p))
	var bounds:Vector2=dir.abs()*size.x+dir.orthogonal().abs()*size.y+Vector2.ONE
	var offset:=center(p)
	for z in range(ceili(offset.y-bounds.y),floori(offset.y+bounds.y)+1):
		for x in range(ceili(offset.x-bounds.x),floori(offset.x+bounds.x)+1):
			var cell:int=nav.index(x,z)
			if cell<0:continue
			var delta:=Vector2(x,z)-offset
			var q:=Vector2(delta.dot(dir),dir.cross(delta))
			if absf(q.x)>size.x+.46 or absf(q.y)>size.y+.46:continue
			if p.kind=="square" and q.length_squared()>pow(size.x+.34,2):continue
			nav.site_mask[cell]=0
			if p.kind=="road":
				if absf(q.y)<=size.y+.07:nav.paved[cell]=true
			elif solid(p,q):nav.mask[cell]=0
