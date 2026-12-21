extends RefCounted
## Spaces in the medieval range may open directly onto the street or onto
## an inner court. Use the existing editor's wall/opening and upper schema.
const Geo=preload("res://scripts/house_plan_geometry.gd")

static func split_lengthwise(builder,r:Rect2,fraction:float)->void:
	var x:=r.position.x+fraction*r.size.x
	builder.p.inner.append({"a":builder.point(Vector2(x,r.position.y)),"b":builder.point(Vector2(x,r.end.y))})
	builder.p.openings.append({"group":"inner","type":"door","style":"plank","point":builder.point(Vector2(x,r.position.y+.58*r.size.y))})

static func beds_along_wall(builder,room:Rect2,count:int)->void:
	# Tortoir: the longitudinal throughway takes the front six metres.
	var interval:=room.size.x/count
	var end:=room.position.y+room.size.y*.4
	for i in count:
		var x:=room.position.x+interval*i
		builder.put("bed",Vector2(x+interval*.43,room.position.y+room.size.y*.19))
		builder.put("bench",Vector2(x+interval*.76,room.position.y+room.size.y*.30))
		if i==0:continue
		builder.p.inner.append({"a":builder.point(Vector2(x,room.position.y)),"b":builder.point(Vector2(x,end))})
	for side:float in [.08,.92]:
		builder.put("shelf",room.position+room.size*Vector2(side,.68))
		builder.put("jar",room.position+room.size*Vector2(side,.77))
		builder.put("barrel",room.position+Vector2(room.size.x*side,room.size.y+1.))

static func shaft_house(builder)->void:
	var room:Rect2=builder.parts[0]
	builder.put("shaft",room.position+room.size*Vector2(.44,.4))
	builder.put("tools",room.position+room.size*Vector2(.83,.19))
	builder.put("basket",room.position+room.size*Vector2(.81,.8))
	var side:Rect2=builder.parts[-1]
	if builder.parts.size()==2:
		if absf(room.end.x-side.position.x)<.01:
			builder.p.inner.append({"a":builder.point(side.position),"b":builder.point(Vector2(side.position.x,side.end.y))})
		builder.put("workbench",side.position+side.size*Vector2(.32,.33))
		builder.put("shelf",side.position+side.size*Vector2(.75,.11))
		builder.put("barrel",side.position+side.size*Vector2(.78,.78))
	builder.put("ore",room.position+Vector2(.64,builder.box.end.y-room.position.y+1.35))
	builder.put("basket",Vector2(side.end.x-.59,builder.box.end.y+2.32))

static func upper(builder)->void:
	var p:Dictionary=builder.p
	var s:Dictionary=builder.survey
	if not s.has("loft") or (builder.kind=="house" and p.proportionsV1.variant!=0):return
	var room:Rect2=builder.parts[0]
	# Narrow facades use the uninterrupted rear wall. On civic halls
	# the lower end stops short of the street entrance and its door swing.
	var rear:bool=s.loft in ["sleep","weave","merchant","keep"]
	var setback:=.64 if s.loft in ["merchant","keep"] else .95
	var threshold_x:=room.end.x-1.08 if rear else room.position.x+1.23
	var top:=Vector2(threshold_x,room.position.y if rear else room.end.y)
	var available:float=threshold_x-room.position.x-.72 if rear else builder.front.x-threshold_x-1.71
	var run:=minf(available,s.wall*1.35+.76)
	var bottom:=top+Vector2(-run,-setback) if rear else top+Vector2(run,setback)
	var materials:={"council":"medievalMasonry","sleep":"medievalLime","weave":"medievalLime","keep":"medievalMasonry"}
	var floor:={"rooms":p.rooms.duplicate(true),"inner":[],"items":[],"fences":[],"wallRuns":[],"wallFinishes":[],
		"openings":[],"wallStyle":materials.get(s.loft,p.wallStyle),"wallScale":p.wallScale*(.9 if s.loft=="keep" else .93),
		"roofForm":p.roofForm,"roofMat":p.roofMat,"roofHeight":p.get("roofHeight",70.),
		"build":"wall","base":"none","porch":"none","stairs":{"alongWall":true,"start":builder.point(bottom),"end":builder.point(top)}}
	if s.loft in ["council","keep"]:
		floor.roofMat="slate"
		floor.roofForm="hip"
	var entry:=Geo.point(floor.stairs.end)
	for edge:Dictionary in Geo.plan_geometry(p).walls:
		if edge.group!="outer":continue
		var distance:float=edge.a.distance_to(edge.b)/builder.px.x
		if distance<1.6:continue
		var count:=maxi(1,floori(distance/(2.3 if s.loft=="council" else 2.64)))
		for i in count:
			var at:Vector2=edge.a.lerp(edge.b,(i+.5)/count)
			if at.distance_to(entry)<1.36*builder.px.x:continue
			floor.openings.append({"group":"outer","type":"window","point":Geo.dict_point(at),
				"style":"slit" if s.loft=="keep" else "lattice"})
			if s.loft=="council":
				var light:Dictionary=floor.openings.back()
				light.spanPx=1.28*builder.px.x
				light.sill=.83*builder.units_y
				light.head=2.49*builder.units_y
	floor.openings.append({"group":"outer","type":"door","style":"plank","point":floor.stairs.end.duplicate()})
	clear_windows(p,floor.stairs)
	var contents:Array=[]
	match s.loft:
		"council":
			for x:float in [.35,.51,.67,.83]:
				contents.append_array([["table",x,.46],["bench",x,.31],["bench",x,.61]])
			contents.append_array([["bookshelf",.13,.14],["chest",.2,.26]])
		"keep":
			contents=[["table",.53,.48],["bench",.53,.57],["chest",.75,.26],["spears",.81,.75],["rack",.16,.17]]
		"weave":
			contents=[["loom",.29,.29],["loom",.27,.68],["basket",.73,.5],["bench",.62,.8]]
		_:
			contents=[["norseSleepingBench",.21,.33],["chest",.21,.67],["norseSleepingBench",.76,.66],["bench",.48,.8]]
	for item:Array in contents:
		floor.items.append({"type":item[0],"point":builder.point(room.position+room.size*Vector2(item[1],item[2]))})
	p.upper=floor

static func clear_windows(p:Dictionary,stairs:Dictionary)->void:
	var leg:Array=Geo.stair_segments(stairs)[0]
	var u:=Geo.units_per_m(p)
	p.openings=p.openings.filter(func(o):
		if o.type!="window":return true
		var at:=Geo.point(o.point)
		return at.distance_to(Geo.closest(at,leg[0],leg[1]))>1.56*u)

const WallPanel=preload("res://scripts/wall_craft_panel.gd")
const Batch=WallPanel.Batch
const Stones=preload("res://scripts/wall_craft_masonry.gd")

# Shared stone shader and physical UVs. Horizontal faces follow the run,
# so a long coping never stretches a single wall texture across the lot.
class Mason:
	var batch:=Batch.new()
	var fit:float
	var style:String
	var tone:Color
	func _init(p:Dictionary,variant:int):
		fit=Geo.PX_PER_M/Geo.units_per_m(p)
		style=p.wallStyle if p.wallStyle in Stones.BONDS else "stone"
		tone=Color(Stones.BONDS[style][3])
		batch.select_finish(style)
		batch.seed_tone=fposmod(variant*.325+str(p.id).hash()*.367,1.)
	func slab(a:Vector3,b:Vector3,w:float,lo:float,hi:float,color:Color,carved:=false)->void:
		var axis:=a.direction_to(b)
		var side:=axis.cross(Vector3.UP)
		var points:=[a-side*w*.5,b-side*w*.5,b+side*w*.5,a+side*w*.5]
		var lid:=PackedVector3Array()
		var uv:=PackedVector2Array()
		for i in 4:
			var u:Vector3=points[i]
			var v:Vector3=points[(i+1)%4]
			lid.append(u+Vector3.UP*hi)
			uv.append(Vector2(u.dot(axis),u.dot(side))*fit)
			var normal:Vector3=[-side,axis,side,-axis][i]
			if carved and i%2==0:
				var span:={"finish":style,"craft_normal":normal,"top":hi,"a":Vector2.ZERO,"b":Vector2.ONE,"craft_edge":[Vector2.ZERO,Vector2.ONE]}
				var panel:=WallPanel.new(batch,span,u,v,0.,fit,lo,hi)
				Stones.draw(panel,style,panel.low,panel.high)
				continue
			var along:=u.direction_to(v)
			var face:=PackedVector3Array()
			var coords:=PackedVector2Array()
			for q:Vector3 in [u+Vector3.UP*lo,v+Vector3.UP*lo,v+Vector3.UP*hi,u+Vector3.UP*hi]:
				face.append(q)
				coords.append(Vector2(q.dot(along),-q.y)*fit)
			batch.face(face,coords,normal,color,Batch.STONE)
		batch.face(lid,uv,Vector3.UP,color,Batch.STONE)
	func install(model:Node3D,label:String)->void:
		if batch.points.is_empty():return
		batch.install(model,false,label)

static func garden(model:Node3D,p:Dictionary,lines:Array)->void:
	var stone:=Mason.new(p,model.texture_variant)
	var unit:=1./stone.fit
	var joints:={}
	for edge:Dictionary in lines:
		if edge.kind!="stoneLine":continue
		var a:Vector3=model.local(Geo.point(edge.a))
		var b:Vector3=model.local(Geo.point(edge.b))
		if a.distance_to(b)<.04:continue
		var axis:=a.direction_to(b)
		for node:Vector3 in [a,b]:
			var key:=Vector3i((node*100.).round())
			if joints.has(key):continue
			joints[key]=true
			var radius:=axis*.231*unit
			stone.slab(node-radius,node+radius,.462*unit,-.05*unit,.786*unit,stone.tone)
			stone.slab(node-radius*1.1,node+radius*1.1,.51*unit,.786*unit,.875*unit,stone.tone.lightened(.12))
		stone.slab(a,b,.30*unit,-.05*unit,.68*unit,stone.tone,true)
		var blocks:=maxi(1,roundi(a.distance_to(b)/(.64*unit)))
		for i in blocks:
			var u:=a.lerp(b,float(i)/blocks)+axis*.004*unit
			var v:=a.lerp(b,float(i+1)/blocks)-axis*.004*unit
			stone.slab(u,v,.44*unit,.68*unit,.78*unit,stone.tone.lightened(.09+.025*(i%3)))
	stone.install(model,"CourtMasonry")

static func landing(model:Node3D,plan:Dictionary,start:Vector3,top:Vector3,rise:float)->void:
	var stone:=Mason.new(plan,model.texture_variant)
	var unit:=1./stone.fit
	var mid:=Vector3(top.x,0.,start.z)
	var outward:=Vector3(0.,0.,signf(start.z-top.z))
	var axis:=start.direction_to(mid)
	var half:=minf(.72*unit,start.distance_to(mid)*.24)
	var width:=absf(start.z-top.z)*2.
	var run:=start.distance_to(mid)-half
	if run<.1 or width<.1:return
	var steps:=maxi(5,ceili(rise/(.193*unit)))
	if plan.wallStyle in ["wood","stave","bamboo","norseTimber"]:
		timber_link(model,plan.wallStyle,start,axis,outward,width,run,half,rise,steps,unit)
		return
	var tread:=run/steps
	var cap:=stone.tone.lightened(.14)
	var lip:=.062*unit
	# Stagger horizontal courses below the flight, independent of the
	# tread spacing. Cut the last course back at the landing.
	var back:=mid+axis*half
	var bond:float=Stones.BONDS[stone.style][1]*unit
	var base:=0.
	while base<rise-lip-.001:
		var high:=minf(rise-lip,base+bond)
		var first:=clampi(ceili((high+lip)/rise*steps-.0001)-1,0,steps-1)
		var a:=start+axis*(first*tread)
		stone.slab(a,back,width,base,high,stone.tone,true)
		base=high
	for i in range(steps+1):
		var height:float=rise*minf(1.,float(i+1)/steps)
		var a:=start+axis*(i*tread)
		var b:=a+axis*(tread if i<steps else 2.*half)
		# Make up only the residual rise above the last whole course.
		var bed:=floorf((height-lip)/bond)*bond
		if i<steps-1 and height-lip-bed>.001:
			stone.slab(a,b,width,bed,height-lip,stone.tone)
		stone.slab(a-axis*.012*unit,b-axis*.012*unit,width+.048*unit,height-lip,height,cap)
		var offset:=outward*(width*.5-.083*unit)
		var rail:=height+minf(.36,.11+.051*i)*unit
		stone.slab(a+offset,b+offset,.166*unit,height,rail,stone.tone)
		stone.slab(a+offset,b+offset,.205*unit,rail,rail+lip,cap)
		if i==steps:
			var end:=b-axis*.083*unit
			stone.slab(end-offset,end+offset,.166*unit,height,rail,stone.tone)
			stone.slab(end-offset,end+offset,.205*unit,rail,rail+lip,cap)
	stone.install(model,"SecondFloorStair_"+stone.style)

# Upgrade only an unmodified, surveyed straight flight. Keep a custom
# threshold, room extension or manually moved stair where it was drawn.
static func fitted_stairs(p:Dictionary)->Dictionary:
	if not p.has("historicalPlanV1") or p.get("proportionsV1",{}).get("age")!=3 or not p.get("upper") is Dictionary:return p
	var old:Dictionary=p.upper.get("stairs",{})
	if old.is_empty() or old.get("alongWall",false) or not old.has("start") or not old.has("end"):return p
	var start:=Geo.point(old.start)
	var top:=Geo.point(old.end)
	if absf(start.x-top.x)>.1 or absf(start.y-top.y)<2.*Geo.units_per_m(p):return p
	var fresh:Dictionary=load("res://scripts/building_proportions.gd").fresh(p.proportionsV1.kind,3,int(p.proportionsV1.variant))
	if not fresh.get("upper") is Dictionary or not fresh.upper.get("stairs",{}).get("alongWall",false):return p
	if fresh.rooms.size()!=p.rooms.size() or fresh.upper.rooms.size()!=p.upper.rooms.size():return p
	for level in [false,true]:
		var before:Array=p.upper.rooms if level else p.rooms
		var after:Array=fresh.upper.rooms if level else fresh.rooms
		for i in before.size():
			var a:=Geo.room_polygon(before[i])
			var b:=Geo.room_polygon(after[i])
			if a.size()!=b.size():return p
			for j in a.size():
				if a[j].distance_to(b[j])>.1:return p
	var first:=Geo.room_polygon(p.rooms[0])
	var bounds:=Rect2(first[0],Vector2.ZERO)
	for v in first:bounds=bounds.expand(v)
	var rear:bool=p.proportionsV1.kind in ["house","weaver"]
	var legacy:=bounds.position+bounds.size*Vector2(.72 if rear else .19,0. if rear else 1.)
	if top.distance_to(legacy)>.1:return p
	var next:Dictionary=fresh.upper.stairs
	var threshold:=Geo.point(next.end)
	var migrated:=p.duplicate(true)
	var changed:=false
	for op:Dictionary in migrated.upper.openings:
		if op.type=="door" and Geo.point(op.point).distance_to(top)<.1:
			op.point=next.end.duplicate()
			changed=true
	if not changed:return p
	migrated.upper.stairs=next
	migrated.upper.openings=migrated.upper.openings.filter(func(o):return o.type!="window" or Geo.point(o.point).distance_to(threshold)>1.36*Geo.units_per_m(p))
	clear_windows(migrated,next)
	return migrated

# Wood dwellings use the same grain, weathering and hewn oak as the
# exterior. This is the upper floor link, not the site's retaining stair.
static func timber_link(model:Node3D,style:String,start:Vector3,axis:Vector3,out:Vector3,width:float,run:float,half:float,rise:float,steps:int,unit:float)->void:
	var batch:=Batch.new()
	batch.seed_tone=fposmod(model.texture_variant*.325,1.)
	var span:={"finish":style,"craft_normal":out,"top":rise,"a":Vector2.ZERO,"b":Vector2.ONE,"craft_edge":[Vector2.ZERO,Vector2.ONE]}
	var end:=start+axis*(run+half*2.)
	var f:=WallPanel.new(batch,span,start,end,0.,1./unit,0.,rise)
	var oak:=Color("a06941")
	var core:=Color("69402b")
	var depth:=width*.5/unit
	var length:=run/unit
	var high:=rise/unit
	var tread:=length/steps
	var edge:=depth-.085
	# Both sides of the flight carry the steps. Rail on the free side only.
	for side:float in [-edge,edge]:
		f.beam(Vector2(0.,-.07),Vector2(length,high-.07),.215,side-.072,side+.072,core)
		f.beam(Vector2(length-.07,high-.16),Vector2(f.width,high-.16),.22,side-.072,side+.072,core)
		for x:float in [length+.06,f.width-.09]:
			f.beam(Vector2(x,-.035),Vector2(x,high+.79 if side>0. else high),.158,side-.078,side+.078,core)
		f.beam(Vector2(length,high-1.11),Vector2(length-.95,high-.95*high/length-.06),.126,side-.06,side+.06,core)
	for i in steps:
		var y:=(i+1)*high/steps-.048
		f.beam(Vector2(i*tread-.018,y),Vector2((i+1)*tread-.009,y),.094,-depth,depth,f.colour(oak,.92+.16*f.noise(i)))
		if i%4==0:
			var x:=(i+.45)*tread
			f.beam(Vector2(x,y-.22),Vector2(x,x*high/length+.81),.093,edge-.05,edge+.05,core)
	f.beam(Vector2(0.,.79),Vector2(length,high+.79),.103,edge-.063,edge+.063,oak)
	f.beam(Vector2(length,high+.79),Vector2(f.width,high+.79),.103,edge-.063,edge+.063,oak)
	var n:=ceili((f.width-length)/.21)
	var plank:=(f.width-length)/n
	for i in n:
		var x:=length+i*plank
		f.beam(Vector2(x,high-.05),Vector2(x+plank-.004,high-.05),.10,-depth,depth,oak)
	batch.install(model,false,"SecondFloorStair_wood")
