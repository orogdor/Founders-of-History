extends RefCounted
## Raises a historical house from the plan drawn by the player: the rooms,
## doors, windows, upper floor, yard and furniture stay as they are, while the
## walls, storeys, roof and trade marks follow a house type of the period.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Roofs=preload("res://scripts/heritage_roofs.gd")
const Walls=preload("res://scripts/heritage_walls.gd")
const Marks=preload("res://scripts/heritage_marks.gd")
const Types=preload("res://scripts/heritage_types.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Fits=preload("res://data/building_fits.json")

var m:=Mesh_.new()
var walls:=Walls.new(m)
var marks:=Marks.new()
var spec:Dictionary
var design:Dictionary
var metre:=1.          # metres per unit of the plan model
var origin:Vector2
var age:=0
var height:=2.6        # ground storey
var rooms:Array=[]     # {poly, plate, ground, area, shape, joins}
var ranges:Array=[]
var upper:=false
var footprint:=false

static func scale_of(plan:Dictionary)->float:
	return float(Fits.data.get(str(plan.get("id","")),{}).get("scale",[1.])[0])

func flat(p:Vector2)->Vector2:
	return (p-origin)/Plan.PX_PER_M*metre

## model: HousePlanModel. storey: wall height in plan units.
func build(model:Node3D,plan:Dictionary,geometry:Dictionary,period:int,variant:int,storey:float,origin_:Vector2)->Dictionary:
	design=plan
	origin=origin_
	age=period
	metre=scale_of(plan)
	upper=plan.get("upperLevel",false)
	m.grounded=not upper
	spec=Types.resolve(plan,period,variant)
	height=storey*metre
	if spec.has("eaves") and not upper:height=float(spec.eaves)
	walls.age=age
	walls.seed_=variant*7
	walls.infill=pick(spec.get("infill",["ffffff"]),variant)
	walls.timber=pick(spec.get("timber",["ffffff"]),variant)
	walls.stone=pick(spec.get("stone",["ffffff"]),variant)
	walls.paint=pick(spec.get("paint",["8f3a2a"]),variant)
	walls.shutter_paint=pick(spec.get("shutters",["ffffff"]),variant)
	walls.wares=str(spec.get("wares",""))
	collect_rooms(plan,geometry,variant)
	if rooms.is_empty():
		m.install(model,1./metre)
		return {}
	var open:bool=plan.get("build","wall")=="open"
	var ground:=ground_walls(plan,geometry,open)
	if upper and float(spec.get("jetty",0.))>0.:project_front(ground.outer)
	for w:Walls.Wall in ground.outer:walls.build(w)
	for w:Walls.Wall in ground.inner:walls.build(w)
	if open:open_posts()
	if not upper:model.set_meta("wall_feet",feet(ground.outer))
	var level:=raise_storeys(ground)
	covers(ground,level)
	model.set_meta("stature",stature())
	ceilings(level)
	entrances(ground)
	trade(ground,level)
	m.install(model,1./metre)
	if not footprint:smoke(model,variant)
	return {"height":height/metre,"spec":spec}

## Where the outer walls stand on the ground, in units of the plan model: for the footing that
## follows a slope (house_foundation.gd) and the earth against it (house_ground_blend.gd).
func feet(outer:Array)->Array:
	var result:=[]
	if spec.get("marks",[]).any(func(e):return str(e.mark if e is Dictionary else e) in ["piles","plinth"]):return result
	for w:Walls.Wall in outer:
		var k:=walls.profile(w)
		var half:float=k.thick*.5
		var face:=half+(Walls.PROUD if k.has("socle") else .07 if k.get("plinth",false) else 0.)
		var gaps:=[]
		for o:Dictionary in w.openings:
			if o.type=="door":gaps.append(Vector2(o.from,o.to)/metre)
		result.append({"a":w.a/metre,"b":w.b/metre,"out":w.out,"face":face/metre,"mitre":Vector2(w.ends[0],w.ends[2])/half,
			"base":str(k.base) if k.has("socle") else "ashlar" if k.get("plinth",false) else str(k.outer) if Walls.Stones.has(str(k.outer)) else "fieldstone" if age<3 else "rubble",
			"stone":walls.stone,"shift":w.a.x*.7+w.a.y*.9,"gaps":gaps,"plain":w.plain,"metre":metre,"skin":str(k.get("skirt",k.outer)),"tone":walls.timber.lightened(.12) if k.has("skirt") else walls.infill if k.outer in ["limewash","daub","mudplaster"] else Color.WHITE,"on_ground":not k.has("socle") and not Walls.Stones.has(str(k.outer))})
	return result

func smoke(model:Node3D,variant:int)->void:
	if marks.flues.is_empty() or posmod(variant,3)==2:return
	var at:Vector3=marks.flues[0]
	var before:=model.get_child_count()
	preload("res://scripts/period_vapor.gd").add(model,at/metre,Vector2(1.1,3.3)/metre,"hearth",variant)
	for i in range(before,model.get_child_count()):
		model.get_child(i).set_meta("early_stage",3)
		model.get_child(i).set_meta("wall_sculpt",0)

static func pick(list:Array,variant:int)->Color:
	return Color(str(list[posmod(variant*5+variant/3,list.size())]))

# ------------------------------------------------------------------- rooms
func collect_rooms(plan:Dictionary,geometry:Dictionary,variant:int)->void:
	var covered:=[]
	var above:Variant=plan.get("upper")
	if above is Dictionary:
		for r in above.get("rooms",[]):covered.append(Plan.room_polygon(r))
	for i in geometry.floors.size():
		var poly:=PackedVector2Array()
		for p in geometry.floors[i]:poly.append(flat(p))
		if poly.size()<3:continue
		var source:Dictionary=plan.rooms[i] if i<plan.get("rooms",[]).size() else {}
		var plate_:=height*float(source.get("heightFactor",1.))
		var sum:=0.
		for k in poly.size():sum+=poly[k].cross(poly[(k+1)%poly.size()])
		var hidden:=false
		for q in covered:
			if not Geometry2D.intersect_polygons(geometry.floors[i],q).is_empty():
				var share:=0.
				for part in Geometry2D.intersect_polygons(geometry.floors[i],q):share+=absf(area_of(part))
				if share>absf(area_of(geometry.floors[i]))*.5:hidden=true
		rooms.append({"poly":poly,"ground":plate_,"plate":plate_,"area":absf(sum)*.5,"shape":str(source.get("type","rect")),
			"radius":float(source.get("r",0.))/Plan.PX_PER_M*metre,"storeys":[],"hidden":hidden,"index":i})
	if spec.get("merge",false):merge_rooms()
	rooms.sort_custom(func(a,b):return a.area>b.area)
	if rooms.is_empty():return
	carry_through()
	set_back()
	var extra:Array=spec.get("storeys",[])
	if upper or above is Dictionary:extra=[]
	# A single small room never carried a second floor.
	if rooms[0].area<13. and Types.kind_of(design)=="house":extra=[]
	extra=steady(extra)
	for i in rooms.size():
		if rooms[i].shape=="round" or (i>0 and not spec.get("tall_wings",false)):continue
		if i>0 and (rooms[i].ground<height*.97 or rooms[i].get("terrace",false)):continue
		rooms[i].storeys=extra
		for h in extra:rooms[i].plate+=float(h)

## A body is not taller than its narrow side can carry: a house as wide as a cart stays low
## instead of standing in the grass like a tower. A long range may stand a little higher.
const TALLEST:=[1.,1.2,1.1,1.05]
func steady(storeys:Array)->Array:
	if storeys.is_empty():return storeys
	var sides:=sides_of(rooms[0].poly);var narrow:=minf(sides.x,sides.y)
	var share:float=1.35 if spec.roof=="flat" else 1. if Types.kind_of(design)=="house" else TALLEST[clampi(age,0,3)]
	var most:=maxf(3.4,(narrow+absf(sides.x-sides.y)*.15)*share)
	var kept:=storeys.duplicate()
	while not kept.is_empty() and kept.reduce(func(sum,h):return sum+float(h),height)>most:kept.pop_back()
	return kept

## Many town houses are a shallow range along the street with a broader room behind it. The
## broader room carries the roof through to the street and the rest of the range leans beside
## it as an annex: one house, not a thin slab with another one at its back.
const SHALLOW:=2.8
func carry_through()->void:
	for i in rooms.size():
		var a:Rect2=box_of(rooms[i])
		if not a.has_area() or rooms[i].hidden or minf(a.size.x,a.size.y)>=SHALLOW:continue
		var lies:=a.size.x>=a.size.y      # its long sides run along x
		var deep:=minf(a.size.x,a.size.y);var from:=a.position.x if lies else a.position.y;var to:=a.end.x if lies else a.end.y
		var taken:=[]
		for j in rooms.size():
			var b:Rect2=box_of(rooms[j])
			if j==i or not b.has_area() or rooms[j].hidden or absf(rooms[j].plate-rooms[i].plate)>.05:continue
			var b0:=b.position.x if lies else b.position.y;var b1:=b.end.x if lies else b.end.y
			var behind:=absf((b.end.y-a.position.y) if lies else (b.end.x-a.position.x))<.06
			var before:=absf((b.position.y-a.end.y) if lies else (b.position.x-a.end.x))<.06
			if not behind and not before or b0<from-.06 or b1>to+.06 or b1-b0<deep*1.1:continue
			if taken.any(func(t):return b0<t[1]-.05 and b1>t[0]+.05):continue
			taken.append([b0,b1,j])
		if taken.is_empty():continue
		taken.sort_custom(func(p,q):return p[0]<q[0])
		var rest:=[];var x:=from
		for t:Array in taken+[[to,to,-1]]:
			if t[0]-x>.06:rest.append([x,t[0]])
			x=t[1]
		# A strip too small for a roof of its own stays with the range.
		if rest.any(func(r):return r[1]-r[0]<.7):continue
		for t:Array in taken:
			var whole:Rect2=box_of(rooms[t[2]]).merge(Rect2(t[0],a.position.y,t[1]-t[0],a.size.y) if lies else Rect2(a.position.x,t[0],a.size.x,t[1]-t[0]))
			rooms[t[2]].poly=corners_of(whole);rooms[t[2]].area=whole.get_area()
		var old:Dictionary=rooms[i];rooms.remove_at(i)
		for r:Array in rest:
			var part:=Rect2(r[0],a.position.y,r[1]-r[0],a.size.y) if lies else Rect2(a.position.x,r[0],a.size.x,r[1]-r[0])
			var piece:=old.duplicate();piece.poly=corners_of(part);piece.area=part.get_area();rooms.append(piece)
		rooms.sort_custom(func(p,q):return p.area>q.area)
		return

## The box of a straight four-cornered room; nothing for any other shape.
static func box_of(room:Dictionary)->Rect2:
	var poly:PackedVector2Array=room.poly
	if room.shape!="rect" or poly.size()!=4:return Rect2()
	var box:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	return box if absf(box.get_area()-absf(area_of(poly)))<box.get_area()*.01 else Rect2()

static func corners_of(box:Rect2)->PackedVector2Array:
	return PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)])

## How the main body stands, in metres: its two sides, the top of its walls and its ridge.
func stature()->Dictionary:
	var top:=float(rooms[0].plate)
	for r:Roofs.Span in ranges:
		if r.get_meta("top").room==rooms[0]:top=maxf(top,r.ridge())
	return {"sides":sides_of(rooms[0].poly),"plate":float(rooms[0].plate),"ridge":top}

## Both sides of a range in metres; an uneven one is measured by the box around it.
static func sides_of(poly:PackedVector2Array)->Vector2:
	if poly.size()==4:return Vector2(poly[0].distance_to(poly[1])+poly[3].distance_to(poly[2]),poly[1].distance_to(poly[2])+poly[0].distance_to(poly[3]))*.5
	var box:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	return box.size

static func area_of(poly:PackedVector2Array)->float:
	var sum:=0.
	for k in poly.size():sum+=poly[k].cross(poly[(k+1)%poly.size()])
	return sum*.5

## The upper storey may stand behind a terrace over the front rooms.
func set_back()->void:
	var share:float=spec.get("setback",0.)
	var r:Dictionary=rooms[0]
	if share<=0. or upper or design.get("upper") is Dictionary or spec.get("storeys",[]).is_empty() or r.shape!="rect" or r.poly.size()!=4:return
	var box:=Rect2(r.poly[0],Vector2.ZERO)
	for p in r.poly:box=box.expand(p)
	if box.size.y<5.2:return
	var cut:=box.position.y+box.size.y*(1.-share)
	var back:=r
	var fore:=r.duplicate()
	back.poly=PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),Vector2(box.end.x,cut),Vector2(box.position.x,cut)])
	fore.poly=PackedVector2Array([Vector2(box.position.x,cut),Vector2(box.end.x,cut),box.end,Vector2(box.position.x,box.end.y)])
	back.area=box.get_area()*(1.-share)
	fore.area=box.get_area()*share
	fore.terrace=true
	rooms.insert(1,fore)

func merge_rooms()->void:
	if rooms.size()<2 or rooms.any(func(r):return r.shape!="rect"):return
	var box:=Rect2(rooms[0].poly[0],Vector2.ZERO)
	var sum:=0.
	for r in rooms:
		sum+=r.area
		for p in r.poly:box=box.expand(p)
	if absf(box.get_area()-sum)>box.get_area()*.04:return
	var first:Dictionary=rooms[0]
	first.poly=PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)])
	first.area=sum
	rooms=[first]

func owner_of(p:Vector2)->Dictionary:
	for r in rooms:
		if Geometry2D.is_point_in_polygon(p,r.poly):return r
	return rooms[0]

# ------------------------------------------------------------------- walls
func ground_walls(plan:Dictionary,geometry:Dictionary,open:bool)->Dictionary:
	var outer:=[]
	var inner:=[]
	for edge in geometry.walls:
		var a:=flat(edge.a)
		var b:=flat(edge.b)
		if a.distance_to(b)<.03:continue
		if edge.group=="inner":
			var w:=Walls.Wall.new()
			w.a=a
			w.b=b
			w.out=(b-a).normalized().orthogonal()
			w.kind=Types.partition(age,str(spec.wall))
			w.top=minf(owner_of((a+b)*.5).ground,height)-.02
			w.plain=true
			w.openings=openings_on(edge,plan,w)
			w.ends=[-.05,-.05,-.05,-.05]
			inner.append(w)
			continue
		if open:continue
		var normal:Vector2=Facade.exterior(edge,geometry.floors)
		var w:=Walls.Wall.new()
		w.a=a
		w.b=b
		w.out=normal
		var home:=owner_of((a+b)*.5-normal*.12)
		w.top=home.ground
		w.kind=wall_kind(edge,plan)
		w.set_meta("room",home)
		w.set_meta("curved",edge.get("curved",false))
		w.braces=int(spec.get("braces",0))
		w.plain=Profiles.shared(plan,normal)
		w.ground=not upper
		if spec.roof!="flat" and not w.get_meta("curved"):w.closer=.2 if home.hidden else Walls.KINDS[w.kind].thick*.5*tan(deg_to_rad(pitch_of(home)))+.03
		w.openings=openings_on(edge,plan,w)
		outer.append(w)
	for w:Walls.Wall in outer:close_corners(w,outer)
	if not upper:street_lights(outer)
	return {"outer":outer,"inner":inner}

## A dwelling or shop looks at its street: a blank front gets a light beside
## the door when the plan has left the wall empty.
func street_lights(outer:Array)->void:
	if age==0 or spec.get("windowless",false) or spec.get("window","")=="slit" or design.get("wallRuns",[]).size()>0:return
	for w:Walls.Wall in outer:
		if w.plain or w.out.y<.7 or w.get_meta("curved") or w.openings.any(func(o):return o.type=="window"):continue
		var edges:=[.45]
		for o:Dictionary in w.openings:edges.append_array([o.from-.35,o.to+.35])
		edges.append(w.length()-.45)
		for i in range(0,edges.size()-1,2):
			var span:float=edges[i+1]-edges[i]
			if span<1.15:continue
			var width:=.62 if age<3 else .9
			if spec.get("shop",false):width=minf(1.7,span)
			var mid:float=(edges[i]+edges[i+1])*.5
			var style:=str(spec.get("window","shutter"))
			var o:={"from":mid-width*.5,"to":mid+width*.5,"sill":w.low+(.88 if spec.get("shop",false) else 1.05),"head":minf(w.low+(2.1 if spec.get("shop",false) else 1.95),w.top-.25),"type":"window","style":"hatch" if spec.get("shop",false) else style,"shutters":span>width*2.+.2}
			if style=="gothic" and o.style!="hatch":
				o.arch=minf(width*.75,(o.head-o.sill)*.45)
				o.pointed=true
			if o.head-o.sill>.5:w.openings.append(o)

func wall_kind(edge:Dictionary,plan:Dictionary)->String:
	if spec.get("wall_picked",false) or plan.get("wallFinishes",[]).is_empty():return spec.wall
	for choice in plan.wallFinishes:
		if choice.get("group","")!="outer":continue
		var p:Vector2=(Plan.point(choice.a)+Plan.point(choice.b))*.5
		if Plan.closest(p,edge.a,edge.b).distance_to(p)<3.:return Types.construction(str(choice.finish),age,str(spec.wall))
	return spec.wall

## Mitre against whichever outer wall shares the corner.
func close_corners(w:Walls.Wall,all:Array)->void:
	var half:float=Walls.KINDS[w.kind].thick*.5
	var dir:=(w.b-w.a).normalized()
	for end in 2:
		var p:=w.a if end==0 else w.b
		var away:=-dir if end==0 else dir
		var other:Walls.Wall=null
		for q:Walls.Wall in all:
			if q!=w and (q.a.distance_to(p)<.02 or q.b.distance_to(p)<.02) and absf(q.out.dot(w.out))<.9999:other=q
		if other==null:continue
		var sum:=(w.out+other.out)/maxf(.2,1.+w.out.dot(other.out))
		var reach:=half*sum.dot(away)
		w.ends[end*2]=reach
		w.ends[end*2+1]=-reach
		# Smooth runs of an apse or ring have no corner posts or quoins.
		w.corner[end]=reach>half*.45
		if absf(w.out.x)>absf(w.out.y):w.shift=1.

func openings_on(edge:Dictionary,plan:Dictionary,w:Walls.Wall)->Array:
	var found:Dictionary={}
	var total:=w.length()
	var span:float=edge.a.distance_to(edge.b)
	for part in Plan.split_wall(edge,plan):
		if not part.has("opening"):continue
		var key:int=plan.openings.find(part.opening)
		var from:float=edge.a.distance_to(part.a)/span*total
		var to:float=edge.a.distance_to(part.b)/span*total
		if found.has(key):
			found[key].from=minf(found[key].from,from)
			found[key].to=maxf(found[key].to,to)
		else:found[key]={"from":from,"to":to,"source":part.opening,"type":part.opening.type}
	var result:=[]
	for key in found:
		var o:Dictionary=found[key]
		dress(o,w,edge.group=="outer")
		if o.type=="skip":continue
		result.append(o)
	return result

const OPEN_FRONTS:=["openWorkshop","workBay","tabernaFront"]

func dress(o:Dictionary,w:Walls.Wall,outer:bool)->void:
	var source:Dictionary=o.source
	var style:=str(source.get("style",""))
	var masonry:bool=Walls.KINDS[w.kind].frame in ["none"] and Walls.KINDS[w.kind].outer!="turf"
	var width:float=o.to-o.from
	if o.type=="door":
		o.sill=w.low
		var head:float=float(source.get("head",0.))*metre
		if head<=0.:head=[1.78,1.95,2.05,2.08][mini(age,3)]
		if style in OPEN_FRONTS or style=="loadingDoor":head=w.top-.32 if style!="loadingDoor" else minf(w.top-.3,2.75)
		if width>1.7:head=maxf(head,minf(w.top-.3,2.45))
		o.style="open" if style in OPEN_FRONTS else "gap" if style=="colonnade" else "double" if style in ["double","loadingDoor"] or width>1.5 else "hide" if style=="hide" or (age==0 and style!="wattle") else "wattle" if style=="wattle" else "plank"
		if not outer:o.style="gap" if age<2 else "plank" if width<1.3 else "gap"
		if not outer and o.style=="plank":o.style="gap"
		var room:float=w.top-.16-head
		var curve:=0.
		if masonry and age>=2 and outer and (style in ["arched","double","loadingDoor"] or (age==3 and spec.get("arches",false)) or (style=="openWorkshop" and spec.get("arches",false))):
			curve=minf(width*.5,maxf(0.,room+width*.32))
			if style in ["openWorkshop","workBay"]:curve=minf(width*.42,1.1)
		if curve>.12:
			o.arch=curve
			o.pointed=age==3 and spec.get("pointed",false)
			o.head=minf(w.top-.16,head+curve*.55)
		else:o.head=head
		if outer and o.head>w.top-.10 and not o.has("arch"):o.tall=true
		return
	# Windows
	if spec.get("windowless",false) and outer:
		o.type="skip"
		return
	var sill:float=float(source.get("sill",0.))*metre
	var head:float=float(source.get("head",0.))*metre
	if head<=0.:
		sill=[.95,1.05,1.0,.95][mini(age,3)]
		head=sill+[.4,.72,.85,1.05][mini(age,3)]
	head=minf(head,w.top-.24)
	sill=minf(sill,head-.3)
	o.style={"slit":"slit","hole":"hole" if age==0 else "shutter","shutter":"shutter","archwin":"gothic" if age==3 else "shutter"}.get(style,str(spec.get("window","shutter")))
	if age==0:o.style="hole"
	if spec.get("window","")=="gothic" and style!="slit":o.style="gothic"
	if spec.get("shop",false) and outer and w.out.y>.7 and style!="slit" and not upper:
		# A trader opens the wall towards the street.
		var grow:=maxf(0.,1.75-width)*.5
		var lo:=.32
		var hi:=w.length()-.32
		for other in design.get("openings",[]):
			if other==source or other.get("group","")!="outer":continue
			var s:float=(flat(Plan.point(other.point))-w.a).dot((w.b-w.a).normalized())
			if (flat(Plan.point(other.point))-w.a).length()>w.length()+1. or absf((flat(Plan.point(other.point))-w.a).dot(w.out))>.1:continue
			var mid:float=(o.from+o.to)*.5
			if s<mid:lo=maxf(lo,s+.85)
			else:hi=minf(hi,s-.85)
		if hi-lo>1.1:
			o.from=clampf(o.from-grow,lo,hi-1.1)
			o.to=clampf(o.to+grow,o.from+1.1,hi)
			o.style="hatch"
			sill=.88
			head=minf(2.12,w.top-.25)
	o.sill=sill
	o.head=head
	if o.style=="gothic":
		o.arch=minf((o.to-o.from)*.75,(head-sill)*.45)
		o.pointed=true
	elif style=="archwin" or (spec.get("round_windows",false) and masonry and o.style!="hatch" and o.style!="slit"):o.arch=minf((o.to-o.from)*.5,.5)
	o.shutters=o.style in ["shutter","lattice"] and not (o.has("arch"))

# ------------------------------------------------------------ upper storeys
func raise_storeys(ground:Dictionary)->Dictionary:
	var top:=[]
	for w:Walls.Wall in ground.outer:
		if w.get_meta("curved"):continue
		top.append(w)
	var jetty:float=spec.get("jetty",0.)
	var tops:=[]
	for r in rooms:
		if r.storeys.is_empty() or r.hidden:
			if r.shape!="round":tops.append({"room":r,"poly":r.poly,"walls":room_walls(r,ground.outer,r.ground-.001,r.ground,r.poly,true)})
			# A taller neighbour shows its wall above the lower roof.
			fill_above(r,ground.outer)
			continue
		var poly:PackedVector2Array=r.poly
		var y:float=r.ground
		var last:=[]
		for level in r.storeys.size():
			var h:float=r.storeys[level]
			if jetty>0.:poly=overhang(poly,jetty,ground.outer)
			last=room_walls(r,ground.outer,y,y+h,poly,false)
			for w:Walls.Wall in last:
				rhythm(w,level,r.storeys.size())
				walls.build(w)
				if jetty>0. and not w.plain:joists(w,y)
				elif Walls.KINDS[w.kind].frame=="none" and age>=2:
					m.group="upper"
					walls.trim(w,y-.07,y+.09,Walls.KINDS[w.kind].thick*.5,.05,"ashlar",walls.stone)
			floor_boards(poly,y)
			y+=h
		tops.append({"room":r,"poly":poly,"walls":last})
	return {"tops":tops}

func overhang(poly:PackedVector2Array,reach:float,outer:Array)->PackedVector2Array:
	# Sides that meet a neighbour stay in line.
	var n:=poly.size()
	var lines:=[]
	var turn:=1. if area_of(poly)>0. else -1.
	for i in n:
		var d:=(poly[(i+1)%n]-poly[i]).normalized()
		var out:=Vector2(d.y,-d.x)*turn
		var move:=reach if str(spec.get("jetty_sides","front"))=="all" or out.y>.7 else 0.
		for w:Walls.Wall in outer:
			if w.plain and w.out.dot(out)>.95:move=0.
		lines.append([poly[i]+out*move,d])
	var result:=PackedVector2Array()
	for i in n:
		var p:Variant=Geometry2D.line_intersects_line(lines[posmod(i-1,n)][0],lines[posmod(i-1,n)][1],lines[i][0],lines[i][1])
		result.append(p if p!=null else lines[i][0])
	return result

## One wall per side of the range between two heights.
func room_walls(r:Dictionary,outer:Array,y0:float,y1:float,poly:PackedVector2Array,ghost:bool)->Array:
	var result:=[]
	var n:=poly.size()
	var turn:=1. if area_of(poly)>0. else -1.
	var kind:String=spec.get("upper",spec.wall) if y0>r.ground-.01 and not r.storeys.is_empty() else spec.wall
	for i in n:
		var w:=Walls.Wall.new()
		w.a=poly[i]
		w.b=poly[(i+1)%n]
		if w.length()<.05:continue
		var d:=(w.b-w.a).normalized()
		w.out=Vector2(d.y,-d.x)*turn
		w.low=y0
		w.top=y1
		w.kind=kind
		w.ground=false
		w.braces=int(spec.get("braces",0))
		var base:PackedVector2Array=r.poly
		var mid:=(base[i]+base[(i+1)%n])*.5 if base.size()==n else (w.a+w.b)*.5
		w.plain=outer.any(func(o):return o.plain and o.out.dot(w.out)>.95)
		w.set_meta("side",i)
		w.set_meta("against",against(r,mid,w.out))
		result.append(w)
	for w:Walls.Wall in result:close_corners(w,result)
	return result

func against(r:Dictionary,p:Vector2,out:Vector2)->Dictionary:
	for other in rooms:
		if other!=r and Geometry2D.is_point_in_polygon(p+out*.15,other.poly):return other
	return {}

func fill_above(r:Dictionary,outer:Array)->void:
	for other in rooms:
		if other==r or other.shape=="round" or other.ground>=r.ground-.06:continue
		var n:int=r.poly.size()
		for i in n:
			var a:Vector2=r.poly[i]
			var b:Vector2=r.poly[(i+1)%n]
			var d:=(b-a).normalized()
			var out:=Vector2(d.y,-d.x)*(1. if area_of(r.poly)>0. else -1.)
			var lo:=INF
			var hi:=-INF
			for k in 33:
				var p:=a.lerp(b,k/32.)
				if Geometry2D.is_point_in_polygon(p+out*.12,other.poly):
					lo=minf(lo,a.distance_to(p))
					hi=maxf(hi,a.distance_to(p))
			if hi-lo<.3:continue
			var w:=Walls.Wall.new()
			w.a=a+d*lo
			w.b=a+d*hi
			w.out=out
			w.low=other.ground
			w.top=r.ground
			w.kind=spec.wall
			w.ground=false
			w.plain=true
			walls.build(w)

## A drawn upper floor also projects over the street on its joists.
func project_front(outer:Array)->void:
	var reach:float=spec.jetty
	var street:=outer.filter(func(w):return w.out.y>.7 and not w.plain and not w.get_meta("curved"))
	var moved:=[]
	for w:Walls.Wall in street:moved.append_array([w.a,w.b])
	var shift:=Vector2(0,reach)
	for w:Walls.Wall in outer:
		var first:=moved.any(func(p):return p.distance_to(w.a)<.02)
		var last:=moved.any(func(p):return p.distance_to(w.b)<.02)
		if w.out.y<.7 and first and w.b.y<w.a.y or w.out.y>.7 and first:
			w.a+=shift
			if w.out.y<.7:
				for o:Dictionary in w.openings:
					o.from+=reach
					o.to+=reach
		if last:w.b+=shift
	for r in rooms:
		for i in r.poly.size():
			if moved.any(func(p):return p.distance_to(r.poly[i])<.02):r.poly[i]+=shift
	for w:Walls.Wall in street:joists(w,0.)

func joists(w:Walls.Wall,y:float)->void:
	# Ends of the floor joists carry the projecting storey.
	if w.out.y<.7 and str(spec.get("jetty_sides","front"))!="all":return
	m.group="frame"
	var reach:float=spec.jetty
	var half:float=Walls.KINDS[w.kind].thick*.5
	var n:=maxi(2,roundi(w.length()/.52))
	for i in n+1:
		var s:=lerpf(.05,w.length()-.05,float(i)/n)
		m.beam(w.at(s,y-.10,half-reach-.25),w.at(s,y-.10,half+.03),Vector3.UP,.17,.15,"timber",walls.tone(i))
	m.beam(w.at(-w.ends[0]-.03,y+.05,half),w.at(w.length()+w.ends[2]+.03,y+.05,half),Vector3.UP,.20,.10,"timber",walls.tone(3))
	var out:=Vector3(w.out.x,0,w.out.y)
	var count:=maxi(1,roundi(w.length()/2.7))
	for i in count+1:
		var s:=clampf(w.length()*i/count,.09,w.length()-.09)
		m.place("bracket",Mesh_.seat(w.at(s,y-.19,half-reach+.01),out,Vector3.UP,Vector3(1.15,1.,maxf(.5,(reach-.02)/.62))),walls.tone(i+2))
	if posmod(walls.seed_/7,2)==0:
		var pieces:=roundi(w.length()/.5)
		for i in pieces:m.place("carving",Mesh_.seat(w.at(w.length()*(i+.5)/pieces,y+.045,half+.052),out,Vector3.UP,Vector3(w.length()/pieces/.5,1.1,1.)),walls.tone(3).lightened(.05))
	# Soffit between the joists.
	m.quad(w.at(0,y-.015,half),w.at(w.length(),y-.015,half),w.at(w.length(),y-.015,half-reach-.2),w.at(0,y-.015,half-reach-.2),"boards",walls.timber.darkened(.4))
	m.quad(w.at(w.length(),y-.015,half),w.at(0,y-.015,half),w.at(0,y-.015,half-reach-.2),w.at(w.length(),y-.015,half-reach-.2),"boards",walls.timber.darkened(.4))

## Regular lights of an upper storey; the ground floor keeps the drawn ones.
func rhythm(w:Walls.Wall,level:int,count:int)->void:
	if w.plain:return
	var rule:Dictionary=spec.get("lights",{})
	if level==count-1 and spec.has("top_lights"):rule=spec.top_lights
	if rule.is_empty():return
	var facing:=w.out.y>.7
	if rule.get("front_only",false) and not facing:return
	var near:Dictionary=w.get_meta("against")
	var bay:float=rule.get("bay",2.4)*(1. if facing else float(rule.get("side_bay",1.35)))
	var width:float=rule.get("w",.9)
	var clear:=w.length()-.7
	var n:=clampi(roundi(clear/bay),0,14)
	if clear<width:return
	n=maxi(1,n) if clear>width+.2 else 0
	var sill:float=w.low+float(rule.get("sill",.85))
	var head:=minf(sill+float(rule.get("h",1.05)),w.top-.28)
	for i in n:
		var mid:=.35+clear*(i+.5)/n
		var o:={"from":mid-width*.5,"to":mid+width*.5,"sill":sill,"head":head,"type":"window","style":str(rule.get("style","lattice")),"shutters":rule.get("shutters",false)}
		if not near.is_empty():
			# A wing roof covers this part of the facade.
			var p:=w.at(mid,0.,.3)
			if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),near.poly) and near.plate+(.2 if spec.roof=="flat" else minf(edge_min(near.poly)*.5,3.)*.8)>sill:continue
		if rule.get("arch",0.)>0.:
			o.arch=minf(width*float(rule.arch),(head-sill)*.6)
			o.pointed=rule.get("pointed",false)
		w.openings.append(o)

static func edge_min(poly:PackedVector2Array)->float:
	var best:=INF
	for i in poly.size():best=minf(best,poly[i].distance_to(poly[(i+1)%poly.size()]))
	return best

func floor_boards(poly:PackedVector2Array,y:float)->void:
	m.group="ceiling"
	marks.m=m
	marks.walls=walls
	marks.slab(poly,y-.05,y+.0,"boards",walls.timber.darkened(.12))
	var a:=0 if poly[0].distance_to(poly[1])<poly[1].distance_to(poly[2]) else 1
	if poly.size()!=4:return
	var p0:=poly[a]
	var p1:=poly[a+1]
	var q0:=poly[(a+3)%4]
	var q1:=poly[a+2]
	var n:=maxi(2,roundi(p0.distance_to(q0)/.8))
	for i in range(1,n):
		var p:=p0.lerp(q0,float(i)/n)
		var q:=p1.lerp(q1,float(i)/n)
		m.beam(Vector3(p.x,y-.13,p.y),Vector3(q.x,y-.13,q.y),Vector3.UP,.18,.13,"timber",walls.timber,false)

# ------------------------------------------------------------------- roofs
func cover_of(name:String)->Roofs:
	var tint:Color=marks.walls_tint(name) if marks.spec else Color.WHITE
	return Roofs.new(m,name,tint,walls.timber,walls.seed_)

func covers(ground:Dictionary,level:Dictionary)->void:
	marks.m=m
	marks.walls=walls
	marks.spec=spec
	marks.age=age
	marks.raised=upper
	marks.seed_=walls.seed_
	marks.make_roof=roof_piece
	for r in rooms:
		if r.shape=="round" and not r.hidden:round_cover(r,ground)
	var entries:=[]
	for t:Dictionary in level.tops:
		if t.room.hidden or t.room.shape=="round":continue
		entries.append(t)
	if entries.is_empty():return
	var form:String=spec.roof
	if form=="flat":
		for t:Dictionary in entries:terrace(t)
		return
	for i in entries.size():
		var t:Dictionary=entries[i]
		var poly:PackedVector2Array=t.poly
		if poly.size()!=4 or (form=="hip" and not is_square(poly)):
			polygon_cover(t)
			continue
		var r:=range_for(t,entries.slice(0,i))
		if r==null:continue
		ranges.append(r)
	for i in ranges.size():
		var r:Roofs.Span=ranges[i]
		var t:Dictionary=r.get_meta("top")
		notch(r,ground.outer,t)
		var roofs:=cover_of(str(spec.cover))
		roofs.build(r)
		if t.room.storeys.is_empty() and not upper and not design.get("upper") is Dictionary:roofs.trusses(r)
		gables(r,t,ground.outer)

func is_square(poly:PackedVector2Array)->bool:
	for i in 4:
		if absf((poly[(i+1)%4]-poly[i]).normalized().dot((poly[(i+2)%4]-poly[(i+1)%4]).normalized()))>.12:return false
	return true

func roof_piece(cover_name:String,what:Variant)->void:
	var roofs:=cover_of(cover_name)
	if what is Array:roofs.pent(what[0],what[1],what[2],what[3],what[4],what[5],what[6])
	else:roofs.build(what)

## Over an upper storey the roof is not steeper than its covering needs, and flatter still over
## a slim house: height on height is what makes one look like a tower.
func pitch_of(room:Dictionary)->float:
	var pitch:float=spec.get("pitch",Roofs.COVERS[spec.cover].pitch)
	if room!=rooms[0]:pitch=spec.get("wing_pitch",pitch)
	if room.plate<=3.6 and not upper:return pitch
	return minf(pitch,clampf(38.+(edge_min(room.poly)-4.5)*5.,38.,48.))

## Chooses the direction of the ridge and what happens at its two ends.
func range_for(t:Dictionary,before:Array)->Roofs.Span:
	var poly:PackedVector2Array=t.poly
	var w01:=poly[0].distance_to(poly[1])+poly[3].distance_to(poly[2])
	var w12:=poly[1].distance_to(poly[2])+poly[0].distance_to(poly[3])
	# axis 0: ridge crosses the edges 01 and 23. axis 1: edges 12 and 30.
	var axis:=0 if w12>=w01 else 1
	var rule:=str(spec.get("ridge","long"))
	var normal:=((poly[0]+poly[1])*.5-(poly[2]+poly[3])*.5).normalized()
	var street:=0 if absf(normal.y)>absf(normal.x) else 1
	var touch:={}
	for other:Dictionary in before:
		for k in 4:
			var a:=poly[k]
			var b:=poly[(k+1)%4]
			var hit:=0
			var d:=(b-a).normalized()
			for s in 9:
				var p:=a.lerp(b,(s+.5)/9.)
				for sgn:float in [-1.,1.]:
					if Geometry2D.is_point_in_polygon(p+Vector2(d.y,-d.x)*sgn*(.14+float(spec.get("jetty",0.))),other.poly) and not Geometry2D.is_point_in_polygon(p+Vector2(d.y,-d.x)*sgn*.14,poly):hit+=1
			if hit>=3:touch[k]=other
	if rule=="front":axis=street
	elif rule=="side":axis=1-street
	# A gable much wider than the house is deep would stand there like a painted board.
	if (w01 if axis==0 else w12)>(w12 if axis==0 else w01)*1.3:axis=1-axis
	if not touch.is_empty():
		var k:int=touch.keys()[0]
		var deep:=(w12 if k%2==0 else w01)*.5
		var wide:=(w01 if k%2==0 else w12)*.5
		if deep>=wide*.5:axis=k%2
		elif absf(touch[k].room.plate-t.room.plate)<.1:axis=1-k%2
		else:
			lean_to(t,k,touch[k])
			return null
		# Equal ranges side by side keep parallel ridges with a valley.
		var other_range:Roofs.Span=null
		for r in ranges:
			if r.get_meta("top")==touch[k]:other_range=r
		if other_range and absf(touch[k].room.plate-t.room.plate)<.1:
			var along:=(other_range.at(1.,0.)-other_range.at(0.,0.)).normalized()
			var side:=(poly[(k+1)%4]-poly[k]).normalized()
			if absf(along.dot(side))>.7 and absf(poly[(k+1)%4].distance_to(poly[k])-other_range.length)<1.6:axis=1-k%2
	var q:=poly if axis==0 else PackedVector2Array([poly[1],poly[2],poly[3],poly[0]])
	var first:=0 if axis==0 else 1
	# The front end is the one nearer to the street.
	if (q[0]+q[1]).y+(q[0]+q[1]).x*.01<(q[2]+q[3]).y+(q[2]+q[3]).x*.01:
		q=PackedVector2Array([q[2],q[3],q[0],q[1]])
		first+=2
	var cover:Dictionary=Roofs.COVERS[spec.cover]
	var r:=Roofs.Span.new(q,t.room.plate,pitch_of(t.room))
	r.set_meta("top",t)
	r.set_meta("first",first%4)
	r.over=[float(spec.get("over",cover.over)),float(spec.get("over",cover.over))]
	r.verge=[float(spec.get("verge",cover.verge)),float(spec.get("verge",cover.verge))]
	r.sag=float(spec.get("sag",0.))*clampf(r.length/9.,.3,1.)
	var ends:Array=spec.get("ends",["gable","gable"])
	if t.room!=rooms[0]:ends=spec.get("wing_ends",["gable","gable"] if ends[0]=="gable" else ends)
	r.ends=[ends[0],ends[1]]
	for k:int in touch:
		var slot:=posmod(k-first,4)
		var other:Dictionary=touch[k]
		var host:Roofs.Span=null
		for x in ranges:
			if x.get_meta("top")==other:host=x
		if slot in [0,2]:
			var end:=0 if slot==0 else 1
			var across:=host!=null and absf((host.at(1.,0.)-host.at(0.,0.)).normalized().dot((r.at(1.,0.)-r.at(0.,0.)).normalized()))<.5
			r.ends[end]={"join":[host.plate,host.slope,host.width*.5]} if across else {"join":[1000.,1.,0.]}
			r.verge[end]=0.
		else:r.over[0 if side_of(r,poly[k],poly[(k+1)%4])<0. else 1]=0.
	for w:Walls.Wall in t.walls:
		if not w.plain:continue
		var slot:=posmod(int(w.get_meta("side"))-first,4)
		if slot in [0,2]:r.verge[0 if slot==0 else 1]=0.
		else:r.over[0 if side_of(r,w.a,w.b)<0. else 1]=0.
	return r

func side_of(r:Roofs.Span,a:Vector2,b:Vector2)->float:
	var x:=(r.at(0.,1.)-r.at(0.,0.))
	return ((a+b)*.5-r.at(r.length*.5,0.)).dot(x)

func lean_to(t:Dictionary,k:int,other:Dictionary)->void:
	var poly:PackedVector2Array=t.poly
	var high0:=poly[k]
	var high1:=poly[(k+1)%4]
	var low0:=poly[(k+3)%4]
	var low1:=poly[(k+2)%4]
	var run:=high0.distance_to(low0)
	var top:float=minf(t.room.plate+run*.55,maxf(other.room.plate-.06,t.room.plate+.3))
	cover_of(str(spec.cover)).pent(high0,high1,low0,low1,top,t.room.plate,.12)
	# Cheeks of the lean-to.
	for pair:Array in [[low0,high0],[low1,high1]]:
		var w:=Walls.Wall.new()
		w.a=pair[0]
		w.b=pair[1]
		var d:=(w.b-w.a).normalized()
		w.out=Vector2(d.y,-d.x)
		if Geometry2D.is_point_in_polygon((w.a+w.b)*.5+w.out*.1,poly):w.out=-w.out
		w.top=t.room.plate
		w.kind=spec.wall
		w.plain=true
		walls.gable(w,top-t.room.plate,99.,spec.wall,[],1.)

func polygon_cover(t:Dictionary)->void:
	var roofs:=cover_of(str(spec.cover))
	var pitch:=pitch_of(t.room)
	var poly:PackedVector2Array=t.poly
	var convex:=true
	var turn:=signf(area_of(poly))
	for i in poly.size():
		if (poly[(i+1)%poly.size()]-poly[i]).cross(poly[(i+2)%poly.size()]-poly[(i+1)%poly.size()])*turn<-.002:convex=false
	var peak:float=t.room.plate
	if convex:
		var gable:=[]
		var shared:=[]
		if spec.get("apse",false):
			var best:=0
			for i in poly.size():
				if (poly[i]+poly[(i+1)%poly.size()]).y>(poly[best]+poly[(best+1)%poly.size()]).y:best=i
			gable=[best]
		for w:Walls.Wall in t.walls:
			if w.plain or not Dictionary(w.get_meta("against")).is_empty():shared.append(w.get_meta("side"))
		peak=roofs.polygon(poly,t.room.plate,pitch,gable,shared)
		for i:int in gable:
			var w:Walls.Wall=t.walls.filter(func(x):return x.get_meta("side")==i)[0]
			walls.gable(w,w.length()*.5*tan(deg_to_rad(pitch)),99.,w.kind,[])
	else:peak=roofs.irregular(poly,t.room.plate,pitch)
	marks.peak=maxf(marks.peak,peak)

func gables(r:Roofs.Span,t:Dictionary,outer:Array)->void:
	var first:int=r.get_meta("first")
	for end in 2:
		var kind:=str(r.ends[end]) if not r.ends[end] is Dictionary else "join"
		if kind in ["hip"]:continue
		var side:=(first+(0 if end==0 else 2))%4
		var w:Walls.Wall=null
		for x:Walls.Wall in t.walls:
			if x.get_meta("side")==side:w=x
		if w==null:continue
		if kind=="join" and float(r.ends[end].join[0])<900.:continue
		var rise:=w.length()*.5*r.slope
		var crop:=rise*.50 if kind=="half" else 99.
		var holes:=[]
		for g:Walls.Wall in outer:
			if g.out.dot(w.out)<.95 or absf((g.a-w.a).dot(w.out))>.6:continue
			for o:Dictionary in g.openings:
				if o.type=="door" and o.head>w.top+.01:
					var shift:=(g.a-w.a).dot((w.b-w.a).normalized())
					var flip:=(g.b-g.a).normalized().dot((w.b-w.a).normalized())
					var p0:float=shift+o.from*flip
					var p1:float=shift+o.to*flip
					holes.append({"from":minf(p0,p1),"to":maxf(p0,p1),"sill":w.top,"head":o.head,"type":"door","style":"gap"})
		if end==0 and not w.plain and spec.has("loft") and rise>1.5 and holes.is_empty():
			var loft:Dictionary=spec.loft
			var wide:float=minf(loft.get("w",.9),w.length()*.3)
			var sill:float=w.top+float(loft.get("sill",.45))
			var head:=minf(sill+float(loft.get("h",1.)),w.top+rise*.62)
			if head-sill>.35:
				var o:={"from":w.length()*.5-wide*.5,"to":w.length()*.5+wide*.5,"sill":sill,"head":head,"type":loft.get("type","window"),"style":loft.get("style","lattice"),"loft":true,"shutters":loft.get("shutters",false)}
				if loft.get("arch",0.)>0.:
					o.arch=minf(wide*float(loft.arch),(head-sill)*.6)
					o.pointed=spec.get("pointed",false)
				holes.append(o)
		walls.gable(w,rise,crop,str(spec.get("gable",w.kind)),holes)
	marks.peak=maxf(marks.peak,r.ridge())

func terrace(t:Dictionary)->void:
	var y:float=t.room.plate
	marks.terrace(t.poly,y,.18,float(spec.get("over",.10)))
	marks.deck=maxf(marks.deck,y+.18)
	if t.room.get("terrace",false):marks.terrace_low=[t.poly,y+.18]
	m.group="roof"
	# Parapet or a low rounded kerb round the terrace.
	var high:float=spec.get("parapet",.22)
	for w:Walls.Wall in t.walls:
		var other:Dictionary=w.get_meta("against")
		if not other.is_empty() and other.plate>=y-.05:continue
		var half:float=Walls.KINDS[w.kind].thick*.5
		var a:=w.at(-w.ends[0]-.06,y+.18+high*.5,half-.05)
		var b:=w.at(w.length()+w.ends[2]+.06,y+.18+high*.5,half-.05)
		var facing:String=Walls.KINDS[w.kind].outer if age>0 else "claydeck"
		if facing in Walls.SOFT:m.kerb(a,b,Vector3(w.out.x,0,w.out.y),high,.28,facing,walls.infill,int(w.a.x*7.+w.a.y*3.))
		else:m.beam(a,b,Vector3.UP,high,.26,facing,walls.infill)
		drains(w,y+.10)
	# Round joists seen from the room below.
	if t.poly.size()==4 and not upper:
		m.group="ceiling"
		var poly:PackedVector2Array=t.poly
		var a:=0 if poly[0].distance_to(poly[1])<poly[1].distance_to(poly[2]) else 1
		var n:=maxi(2,roundi(poly[a].distance_to(poly[(a+3)%4])/.62))
		for i in range(1,n):
			var p:=poly[a].lerp(poly[(a+3)%4],float(i)/n)
			var q:=poly[a+1].lerp(poly[a+2],float(i)/n)
			m.pole(Vector3(p.x,y-.07,p.y),Vector3(q.x,y-.07,q.y),.075,.07,"timber",walls.timber,6,false)

## Hollowed half logs that throw the rain clear of an earth roof.
func drains(w:Walls.Wall,y:float)->void:
	if w.length()<2.4 or absf(w.out.x)<.4 and w.out.y>0.:return
	var stage:=m.group
	m.group="detail"
	var half:float=Walls.KINDS[w.kind].thick*.5
	var out:=Vector3(w.out.x,0,w.out.y)
	var n:=maxi(1,roundi(w.length()/3.6))
	for i in n:
		var from:=w.at(w.length()*(i+.5)/n,y,half-.12)
		var tip:=from+out*.68+Vector3.DOWN*.07
		var side:=out.cross(Vector3.UP)
		for sgn:float in [-1.,1.]:m.beam(from+side*sgn*.055,tip+side*sgn*.055,Vector3.UP,.10,.028,"timber",walls.timber)
		m.beam(from+Vector3.DOWN*.045,tip+Vector3.DOWN*.045,side,.12,.028,"timber",walls.timber.darkened(.2))
	m.group=stage

func ceilings(_level:Dictionary)->void:
	pass

# -------------------------------------------------------- round houses, porches
func round_cover(r:Dictionary,ground:Dictionary)->void:
	var c:=Vector2.ZERO
	for p in r.poly:c+=p
	c/=r.poly.size()
	var radius:float=r.poly[0].distance_to(c)
	var roofs:=cover_of(str(spec.cover))
	var pitch:float=spec.get("pitch",roofs.cover.pitch)
	var gap:={}
	var door:Dictionary={}
	for w:Walls.Wall in ground.outer:
		if not w.get_meta("curved") or w.get_meta("room")!=r:continue
		for o:Dictionary in w.openings:
			if o.type=="door":door=o
	if not door.is_empty():
		var at:=flat(Plan.point(door.source.point))-c
		var angle:=atan2(-at.y,at.x)
		var half:=.80
		var head:=1.82
		gap={"angle":angle,"half":half,"y":head+.12}
		if r.plate<head+.1:entrance(c+at.normalized()*radius,at.normalized(),r.plate,tan(deg_to_rad(pitch)),radius,half,head)
		else:gap={}
	var peak:=roofs.cone(c,radius,r.plate,pitch,gap)
	marks.peak=maxf(marks.peak,peak)
	m.group="roof"
	var top:=Vector3(c.x,peak,c.y)
	if spec.cover in ["hide","bark"]:
		# Stones hold the skirt down, as the tent rings of the period show.
		var stones:=int(TAU*(radius+.14)/.36)
		for i in stones:
			var a:=TAU*i/stones+.05*sin(i*3.7)
			if gap.has("angle") and absf(angle_difference(a,gap.angle))*radius<gap.half+.25:continue
			var far:=radius+.15+.05*sin(i*2.9)
			m.place("foot",Transform3D(Basis(Vector3.UP,i*1.7)*Basis.from_scale(Vector3(1.05,.95,1.05)*(1.+.18*sin(i*5.3))),Vector3(c.x+cos(a)*far,.03,c.y-sin(a)*far)),walls.stone*(.95+.12*sin(i*7.7)))
		m.group="marks"
		for i in 9:
			var a:=TAU*i/9.
			var d:=Vector3(cos(a)*.42,1.,sin(a)*.42).normalized()
			m.pole(top-d*.6,top+d*(1.0+.25*sin(i*2.3)),.045,.025,"timber",walls.timber,5)
	else:
		m.turned(top-Vector3.UP*.62,[[.78,0.],[.60,.34],[.30,.66],[.17,.86],[.21,.95],[0.,1.0]],roofs.cover.mat,roofs.tint.darkened(.16),12)
		m.group="detail"
		for y:float in [.30,.62]:m.turned(top+Vector3.UP*(y-.62),[[.86-y*.78,0.],[.86-y*.78,.05]],"timber",walls.timber,12)

## Gabled porch that lifts a deep eave over a doorway.
func entrance(p:Vector2,out:Vector2,plate:float,slope:float,reach:float,half:float,head:float)->void:
	var side:=Vector2(-out.y,out.x)
	var deep:float=spec.get("porch",.85)
	var front:=p+out*deep
	var q:=PackedVector2Array([front-side*half,front+side*half,p+side*half,p-side*half])
	var r:=Roofs.Span.new(q,head,44.)
	r.over=[.26,.26]
	r.verge=[.30,0.]
	r.ends=["gable",{"join":[plate,slope,reach]}]
	cover_of(str(spec.get("porch_cover",spec.cover))).build(r)
	var inward:=maxf(0.,(head-plate)/slope)
	for sgn:float in [-1.,1.]:
		m.group="walls"
		var a:=p+side*half*sgn
		var b:=front+side*half*sgn
		var c:=a-out*inward
		var v:=func(at:Vector2,y:float)->Vector3:return Vector3(at.x,y,at.y)
		for face_:float in [-1.,1.]:
			var shift:=side*.05*face_
			var pts:=PackedVector3Array([v.call(a+shift,0.),v.call(b+shift,0.),v.call(b+shift,head),v.call(c+shift,head),v.call(a+shift,plate-.05)])
			var uv:=PackedVector2Array([Vector2(0,0),Vector2(deep,0),Vector2(deep,-head),Vector2(-inward,-head),Vector2(0,-plate)])
			if (pts[1]-pts[0]).cross(pts[2]-pts[0]).dot(Vector3(side.x,0,side.y)*face_)<0.:
				pts.reverse()
				uv.reverse()
			m.face(pts,uv,"wattle",walls.timber.lightened(.1))
		m.group="frame"
		m.pole(v.call(b,-.05),v.call(b,head+.02),.085,.075,"timber",walls.timber,7)
		m.pole(v.call(a,-.05),v.call(a,head),.08,.07,"timber",walls.timber,7)
		m.pole(v.call(b,head),v.call(c,head),.06,.055,"timber",walls.timber,6)
	m.group="frame"
	var l:=front-side*(half+.18)
	var u:=front+side*(half+.18)
	m.pole(Vector3(l.x,head,l.y),Vector3(u.x,head,u.y),.085,.08,"timber",walls.timber,7)
	# Gable of the porch and its curtain.
	m.group="walls"
	var top:=Vector3(front.x,r.ridge()-.03,front.y)
	var tri:=PackedVector3Array([Vector3(front.x-side.x*half,head,front.y-side.y*half),Vector3(front.x+side.x*half,head,front.y+side.y*half),top])
	var tuv:=PackedVector2Array([Vector2(-half,0),Vector2(half,0),Vector2(0,-half)])
	for k in 2:
		m.face(tri,tuv,"wattle",walls.timber.lightened(.05))
		tri.reverse()
		tuv.reverse()
	if spec.get("curtain",true):
		m.group="marks"
		var e:=front-out*.10
		for i in 2:
			var s0:=-half+.10+i*.27
			var a:=e+side*s0
			var b:=e+side*(s0+.30)-out*.07
			m.quad(Vector3(a.x,.12,a.y),Vector3(b.x,.09,b.y),Vector3(b.x,head-.04,b.y),Vector3(a.x,head-.04,a.y),"hide",Color(.98,.90,.78))

func notch(r:Roofs.Span,outer:Array,t:Dictionary)->void:
	for w:Walls.Wall in outer:
		if w.get_meta("room")!=t.room or w.get_meta("curved"):continue
		for o:Dictionary in w.openings:
			if o.type!="door" or o.head<=w.top-.10:continue
			var p3:=w.at((o.from+o.to)*.5,0.)
			var p:=Vector2(p3.x,p3.z)
			var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
			if absf(axis.dot(w.out))>.6:continue
			var half:float=(o.to-o.from)*.5+.12
			var along:=(p-r.at(0.,0.)).dot(axis)
			var side:=0 if side_of(r,p,p)<0. else 1
			r.notches.append({"side":side,"from":along-half,"to":along+half,"y":o.head+.12})
			entrance(p,w.out,w.top,r.slope,r.width*.5,half,maxf(o.head,1.8))
			o.style="gap"

func open_posts()->void:
	m.group="frame"
	var rough:=age<2
	for r in rooms:
		if r.shape=="round":
			for i in range(0,r.poly.size(),4):m.pole(Vector3(r.poly[i].x,-Marks.DIG,r.poly[i].y),Vector3(r.poly[i].x,r.plate,r.poly[i].y),.09,.08,"timber",walls.timber,7)
			continue
		var n:int=r.poly.size()
		for i in n:
			var a:Vector2=r.poly[i]
			var b:Vector2=r.poly[(i+1)%n]
			var bays:=maxi(1,roundi(a.distance_to(b)/3.1))
			var turn:=atan2(-(b-a).y,(b-a).x)
			for k in bays:
				var p:=a.lerp(b,float(k)/bays)
				if spec.get("columns",""):
					marks.m=m
					marks.walls=walls
					marks.column(Vector3(p.x,0,p.y),r.plate-.17,str(spec.columns),.20)
					m.box(Vector3(p.x,-Marks.DIG*.5,p.y),Vector3(.62,Marks.DIG,.62),"ashlar",walls.stone,turn)
				elif rough:
					m.pole(Vector3(p.x,-Marks.DIG,p.y),Vector3(p.x,r.plate,p.y),.11,.09,"timber",walls.tone(k),11)
					m.place("lash",Mesh_.seat(Vector3(p.x,r.plate-.13,p.y),Vector3((b-a).y,0,-(b-a).x),Vector3.UP,Vector3(1.1,1.2,1.1),k*.3),Color(1.05,.98,.84))
				else:
					m.box(Vector3(p.x,(.24-Marks.DIG)*.5,p.y),Vector3(.42,.24+Marks.DIG,.42),"ashlar",walls.stone,turn)
					m.box(Vector3(p.x,(.24+r.plate)*.5,p.y),Vector3(.21,r.plate-.24,.21),"timber",walls.tone(k),turn)
				var away:=Vector3((b-a).y,0,-(b-a).x).normalized()
				# Packing stones at the foot, pegs through the brace joints.
				if rough or spec.get("columns",""):
					for f in 3:m.place("foot",Transform3D(Basis(Vector3.UP,f*2.1+k)*Basis.from_scale(Vector3(.75,.6,.75)),Vector3(p.x+cos(f*2.1+k)*.21,.02,p.y+sin(f*2.1+k)*.21)),walls.stone*(.86+.1*f))
				else:
					for y:float in [r.plate-.62,r.plate-.10]:m.place("peg",Mesh_.seat(Vector3(p.x,y,p.y)+away*.108,away),Color(.95,.9,.8))
				# Knee braces under the plate.
				var d:=(b-a).normalized()
				var next:=a.lerp(b,float(k+1)/bays)
				if not rough and spec.get("columns","")=="":
					m.beam(Vector3(p.x,r.plate-.75,p.y),Vector3(p.x+d.x*.7,r.plate-.08,p.y+d.y*.7),Vector3(d.y,0,-d.x),.11,.12,"timber",walls.timber)
					m.beam(Vector3(next.x,r.plate-.75,next.y),Vector3(next.x-d.x*.7,r.plate-.08,next.y-d.y*.7),Vector3(d.y,0,-d.x),.11,.12,"timber",walls.timber)
			var p0:=Vector3(a.x,r.plate-.06,a.y)
			var p1:=Vector3(b.x,r.plate-.06,b.y)
			if rough:m.pole(p0,p1,.095,.085,"timber",walls.timber,7)
			else:m.beam(p0,p1,Vector3.UP,.22,.20,"timber",walls.timber)
			# The rear is closed against weather when the type asks for it.
			var out:=Vector2((b-a).y,-(b-a).x).normalized()*(1. if area_of(r.poly)>0. else -1.)
			var hidden:bool=not against(r,(a+b)*.5,out).is_empty()
			if not hidden and ((out.y<-.7 and spec.get("back",true)) or (absf(out.x)>.7 and spec.get("cheeks",false))):
				var w:=Walls.Wall.new()
				w.a=a
				w.b=b
				w.out=out
				w.top=r.plate-.15 if not spec.get("half_back",false) else 1.25
				w.kind="wattle" if age<2 else "boards"
				w.ends=[-.05,-.05,-.05,-.05]
				w.plain=true
				walls.build(w)
				m.group="frame"

func entrances(_ground:Dictionary)->void:
	pass

# -------------------------------------------------------------------- trade
const ON_TOP:=["chimney","louvre","belfry","hoist","cross","dormers","finials","watch","keep","horns","cabin","loggia","smokejar","smokehole"]

## Roman town houses of two full storeys carry a tiled eave between them. A wall that touches
## a neighbour stays bare, and so does the one with the outside stairs.
func skirted(outer:Array)->Array:
	var above:Dictionary=design.upper
	if age!=2 or spec.roof=="flat" or above.get("rooms",[]).size()!=design.rooms.size() or edge_min(rooms[0].poly)>4.8:return []
	var stairs:Variant=above.get("stairs");var ring:=[]
	for w:Walls.Wall in outer:
		if w.plain or w.get_meta("curved") or w.length()<1.:continue
		if stairs is Dictionary and stairs.get("end") is Dictionary and absf((flat(Plan.point(stairs.end))-w.a).dot(w.out))<.4:
			var s:=(flat(Plan.point(stairs.end))-w.a).dot((w.b-w.a).normalized())
			if s>-.3 and s<w.length()+.3:continue
		ring.append(w)
	return ring

func trade(ground:Dictionary,level:Dictionary)->void:
	marks.ranges=ranges
	marks.plate=rooms[0].plate
	marks.peak=maxf(marks.peak,maxf(marks.deck,rooms[0].plate))
	for t:Dictionary in level.tops:
		if t.room==rooms[0]:marks.outline=t.poly
	if marks.outline.is_empty():marks.outline=rooms[0].poly
	var best:=-INF
	for w:Walls.Wall in ground.outer:
		if w.get_meta("curved") or w.length()<1.2:continue
		if w.out.y>.7:
			var score:=w.a.y+w.b.y+(3. if w.openings.any(func(o):return o.type=="door") else 0.)+w.length()*.2
			if score>best:
				best=score
				marks.front=w
		elif w.out.y<-.7:
			if marks.rear==null or w.length()>marks.rear.length():marks.rear=w
		else:marks.sides.append(w)
	if marks.front==null and design.get("build","")=="open":
		# Open halls hang their signs on the front plate.
		var r:Dictionary=rooms[0]
		var n:int=r.poly.size()
		for i in n:
			var w:=Walls.Wall.new()
			w.a=r.poly[i]
			w.b=r.poly[(i+1)%n]
			w.out=Vector2((w.b-w.a).y,-(w.b-w.a).x).normalized()*(1. if area_of(r.poly)>0. else -1.)
			w.top=r.plate
			w.kind="boards"
			if w.out.y>.7 and (marks.front==null or w.a.y>marks.front.a.y):marks.front=w
	for w:Walls.Wall in ground.outer:
		if w.get_meta("room")==rooms[0] and w.out.y>.7 and (marks.face==null or w.length()>marks.face.length()):marks.face=w
	var list:Array=spec.get("marks",[])
	# With a drawn upper floor the parts on the roof belong to that storey.
	if upper or design.get("upper") is Dictionary:
		list=list.filter(func(e):
			var name:=str(e.mark if e is Dictionary else e)
			var above:bool=name in ON_TOP and not (e is Dictionary and e.get("at","")=="outside")
			return above==upper)
		if not upper:
			marks.peak=rooms[0].plate*2.+edge_min(rooms[0].poly)*.5*tan(deg_to_rad(float(spec.get("pitch",45.))))
			var ring:=skirted(ground.outer)
			if not ring.is_empty():list=list+[{"mark":"skirt","walls":ring}]
	# A room on the roof is one storey more; a slim house does without.
	if rooms[0].plate*(2. if upper else 1.)>edge_min(rooms[0].poly)*1.05:list=list.filter(func(e):return str(e.mark if e is Dictionary else e)!="cabin")
	marks.run(list)
	if age<3:marks.roof_life()
	# One old house in four carries ivy on a side the sun leaves alone.
	if not upper and posmod(walls.seed_/7+int(rooms[0].area),4 if age>=2 else 3)==1:
		var green:=marks.sides.filter(func(w):return not w.plain and w.length()>2.5 and Dictionary(Walls.KINDS[w.kind]).frame!="logs")
		if not green.is_empty():
			var w:Walls.Wall=green[0]
			walls.ivy(w,w.length()*(.22 if posmod(walls.seed_,2)==0 else .78),minf(w.top,4.2) if age>=2 else minf(w.top,2.),420 if age>=2 else 170)
