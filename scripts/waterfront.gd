extends RefCounted
## Quays, breakwaters, harbour cranes and lighthouses: where they may stand and what
## they do for the berths beside them. A quay and a breakwater are drawn along the
## water like a wall and consist of sections. `edge` holds the length of a section and
## the slant of both its ends, so that neighbours meet without a gap.
## Local +Z points inland (at a breakwater: to the sheltered side), local +X runs along.
const Aside=preload("res://scripts/aside.gd")
const Coast=preload("res://scripts/coastal_placement.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const TYPES:=["quay","breakwater","harborcrane","lighthouse"]
const LINES:=["quay","breakwater"]
const SECTION:=8.
const MOST:=10            # sections in one stroke
const SLACK:=2.6          # a straight quay strays this far from the water's edge
const FRONT:=3.4
const BACK:=3.4
const RAMP:=4.4
const OUTWARD:=34.        # a breakwater may leave its tile over open water
const CREST:=.80          # path of a breakwater above its base
const BASE:=.22
const CRANE_REACH:=15.
const SHELTER_REACH:=75.
const LIGHT_SIGHT:=6
const SHIP_LENGTH:=[5.4,11.8,15.2,17.4,20.8,25.,31.]

# ------------------------------------------------------------------ geometry
static func inland(yaw:float)->Vector2:return Vector2(sin(yaw),cos(yaw))
static func along(yaw:float)->Vector2:return Vector2(cos(yaw),-sin(yaw))
static func centre(b:Dictionary)->Vector2:return Vector2(b.x,b.z)

static func to_local(b:Dictionary,p:Vector2)->Vector2:
	return (p-centre(b)).rotated(float(b.get("shoreAngle",0.)))

static func alive(b:Dictionary)->bool:
	return not b.get("virtual",false) and float(b.get("hp",0))>0.

static func active(b:Dictionary)->bool:
	return alive(b) and b.get("ready",false) and not b.get("disabled",false)

## A point of the section: `t` 0…1 along it, `d` metres from its line.
static func at(b:Dictionary,t:float,d:float)->Vector2:
	var e:Dictionary=b.edge
	var yaw:=float(b.shoreAngle)
	var side:=(t-.5)*float(e.l)+lerpf(float(e.a),float(e.b),t)*d
	return centre(b)+along(yaw)*side+inland(yaw)*d

static func outline(b:Dictionary,front:=FRONT,back:=BACK)->PackedVector2Array:
	return PackedVector2Array([at(b,0.,-front),at(b,1.,-front),at(b,1.,back),at(b,0.,back)])

static func half_depth(b:Dictionary)->Vector2:
	return Vector2(FRONT,BACK) if b.type=="quay" else Vector2(2.2,2.2)

## Height of the walkway above the section's base, or null beside it.
static func deck(b:Dictionary,p:Vector2)->Variant:
	var q:=to_local(b,p)
	var half:=float(b.edge.l)*.5
	var t:=clampf(q.x/float(b.edge.l)+.5,0.,1.)
	var slant:=lerpf(float(b.edge.a),float(b.edge.b),t)*q.y
	if absf(q.x-slant)>half+.12:return null
	if b.type=="breakwater":return CREST if absf(q.y)<1.05 else null
	if q.y<-FRONT-.05 or q.y>BACK+RAMP:return null
	if q.y<=BACK:return .48
	var down:=(q.y-BACK)/RAMP
	return .48-.74*(down*.75+down*down*.25)

# ------------------------------------------------------------------ reading the shore
static func slope(surface:Callable,p:Vector2)->Vector2:
	return Vector2(float(surface.call(p.x+2.,p.y))-float(surface.call(p.x-2.,p.y)),float(surface.call(p.x,p.y+2.))-float(surface.call(p.x,p.y-2.)))/4.

static func inside(p:Vector2,margin:=2.)->bool:
	return absf(p.x)<112.5-margin and absf(p.y)<97.5-margin

## The nearest point of the water's edge, or INF.
static func to_shore(p:Vector2,surface:Callable,reach:=18.)->Vector2:
	var q:=p
	for i in 14:
		var h:=float(surface.call(q.x,q.y))
		if absf(h)<.0004:break
		var g:=slope(surface,q)
		if g.length_squared()<.00000001:return Vector2.INF
		q-=(g*(h/g.length_squared())).limit_length(4.)
		if q.distance_to(p)>reach+4.:return Vector2.INF
	if q.distance_to(p)>reach or absf(float(surface.call(q.x,q.y)))>.01:return Vector2.INF
	return q

## Follows the water's edge from one of its points to another, the shorter way.
static func trace(from:Vector2,to:Vector2,surface:Callable)->PackedVector2Array:
	Aside.breathe()
	var best:=PackedVector2Array()
	for sign_:float in [1.,-1.]:
		var line:=PackedVector2Array([from])
		var q:=from
		var walked:=0.
		while walked<118.:
			var g:=slope(surface,q)
			if g.length_squared()<.00000001:break
			var next:=to_shore(q+g.normalized().orthogonal()*sign_*2.,surface,6.)
			if not next.is_finite() or not inside(next,1.) or next.distance_to(q)<.3:break
			walked+=next.distance_to(q)
			q=next
			if q.distance_to(to)<2.3:
				line.append(to)
				if best.is_empty() or line.size()<best.size():best=line
				break
			line.append(q)
	return best

static func simplify(line:PackedVector2Array,slack:float)->PackedVector2Array:
	if line.size()<3:return line
	var a:=line[0];var b:=line[line.size()-1]
	var far:=0.;var pick:=-1
	for i in range(1,line.size()-1):
		var away:=line[i].distance_to(Geometry2D.get_closest_point_to_segment(line[i],a,b))
		if away>far:far=away;pick=i
	if far<=slack:return PackedVector2Array([a,b])
	var left:=simplify(line.slice(0,pick+1),slack)
	left.append_array(simplify(line.slice(pick),slack).slice(1))
	return left

## No run shorter than a section: drop the corner that costs least.
static func without_stubs(line:PackedVector2Array,least:float)->PackedVector2Array:
	var made:=line.duplicate()
	while made.size()>2:
		var worst:=INF;var pick:=-1
		for i in made.size()-1:
			var long:=made[i].distance_to(made[i+1])
			if long<minf(least,worst):worst=long;pick=i
		if pick<0:break
		if pick==0:made.remove_at(1)
		elif pick==made.size()-2:made.remove_at(made.size()-2)
		else:
			made[pick]=(made[pick]+made[pick+1])*.5
			made.remove_at(pick+1)
	return made

## The direction in which both faces of a corner lie `d` metres off for every `d`.
static func mitre(n1:Vector2,n2:Vector2)->Vector2:
	return (n1+n2)/(1.+n1.dot(n2))

# ------------------------------------------------------------------ joining
## Ends of standing sections of the same kind which have no neighbour yet.
static func free_ends(type:String,buildings:Array)->Array:
	var ends:=[]
	for b:Dictionary in buildings:
		if b.get("type","")!=type or not alive(b) or not b.has("edge"):continue
		for t:float in [0.,1.]:
			var p:=at(b,t,0.)
			var taken:=false
			for other:Dictionary in buildings:
				if is_same(other,b) or other.get("type","")!=type or not alive(other) or not other.has("edge"):continue
				if minf(at(other,0.,0.).distance_to(p),at(other,1.,0.).distance_to(p))<.6:taken=true;break
			if not taken:ends.append({"b":b,"t":t,"p":p})
	return ends

static func nearest_end(p:Vector2,ends:Array,reach:float)->Dictionary:
	var best:={};var far:=reach
	for end:Dictionary in ends:
		var away:=p.distance_to(end.p)
		if away<far:far=away;best=end
	return best

## Cuts a line into sections. `normal` tells for a run which side is inland.
static func cut(type:String,line:PackedVector2Array,normals:Array,joins:Array)->Array:
	var sections:=[]
	var last:=line.size()-1
	for i in last:
		var a:=line[i];var b:=line[i+1]
		var n:Vector2=normals[i]
		var yaw:=atan2(n.x,n.y)
		var ex:=along(yaw)
		var count:=maxi(1,roundi(a.distance_to(b)/SECTION))
		var start:=n;var stop:=n
		if i>0:start=mitre(normals[i-1],n)
		elif not joins[0].is_empty():start=mitre(inland(float(joins[0].b.shoreAngle)),n)
		if i<last-1:stop=mitre(n,normals[i+1])
		elif not joins[1].is_empty():stop=mitre(n,inland(float(joins[1].b.shoreAngle)))
		for k in count:
			var p:=a.lerp(b,float(k)/count);var q:=a.lerp(b,float(k+1)/count)
			var mid:=(p+q)*.5
			var from:=start if k==0 else n
			var to:=stop if k==count-1 else n
			var ordered:=(b-a).dot(ex)>0.
			sections.append({"type":type,"x":mid.x,"z":mid.y,"shoreAngle":yaw,"baseY":BASE,
				"edge":{"l":p.distance_to(q),"a":(from if ordered else to).dot(ex),"b":(to if ordered else from).dot(ex)}})
	return sections

## Standing neighbours share the corner: their end faces turn to the common mitre.
static func join_neighbours(joins:Array,normals:Array)->void:
	for side in 2:
		var end:Dictionary=joins[side]
		if end.is_empty():continue
		var b:Dictionary=end.b
		var common:=mitre(inland(float(b.shoreAngle)),normals[0] if side==0 else normals[normals.size()-1])
		b.edge["a" if end.t==0. else "b"]=common.dot(along(float(b.shoreAngle)))

static func box(b:Dictionary)->PackedVector2Array:
	var rx:=2.;var rz:=2.;var yaw:=0.
	if b.type=="field":
		rx=float(b.get("width",16))*.5;rz=float(b.get("depth",16))*.5
		yaw=float(b.get("buildingRotationV228",0.))
	else:
		var size:Variant=LocalNavigation.clearance(b)
		if size==null:return PackedVector2Array()
		rx=size.rx;rz=size.rz
	var shape:=PackedVector2Array()
	for corner:Vector2 in [Vector2(-rx,-rz),Vector2(rx,-rz),Vector2(rx,rz),Vector2(-rx,rz)]:
		shape.append(centre(b)+corner.rotated(-yaw))
	return shape

static func area(shape:PackedVector2Array)->float:
	var sum:=0.
	for i in shape.size():sum+=shape[i].cross(shape[(i+1)%shape.size()])
	return absf(sum)*.5

static func common_area(a:PackedVector2Array,b:PackedVector2Array)->float:
	var sum:=0.
	for part:PackedVector2Array in Geometry2D.intersect_polygons(a,b):sum+=area(part)
	return sum

## Jetties run out from a quay, cranes and lights stand on one: these pairs may touch.
static func shares(a:Dictionary,b:Dictionary)->bool:
	var kinds:=[a.get("type",""),b.get("type","")]
	for pair:Array in [["dock","quay"],["harborcrane","quay"],["lighthouse","breakwater"],["harborcrane","dock"],["quay","breakwater"]]:
		if kinds[0]==pair[0] and kinds[1]==pair[1] or kinds[0]==pair[1] and kinds[1]==pair[0]:return true
	return false

static func collision(section:Dictionary,buildings:Array)->Dictionary:
	var depth:=half_depth(section)
	var shape:=outline(section,depth.x+.2,depth.y+(1.2 if section.type=="quay" else .2))
	for b:Dictionary in buildings:
		if not alive(b) or b.get("type","") in ["bridge","road"]:continue
		if absf(float(b.x)-float(section.x))>40. or absf(float(b.z)-float(section.z))>40.:continue
		if b.has("edge"):
			var other:=half_depth(b)
			if common_area(shape,outline(b,other.x,other.y))>(9. if section.type!=b.type else 3.):return b
			continue
		if shares(section,b):continue
		var other:=box(b)
		if other.size()>2 and common_area(shape,other)>.3:return b
	return {}

# ------------------------------------------------------------------ planning
static func points_of(stroke:Array)->PackedVector2Array:
	var line:=PackedVector2Array()
	for p in stroke:
		var q:=p as Vector2 if p is Vector2 else Vector2(p.x,p.z)
		if line.is_empty() or line[line.size()-1].distance_to(q)>.8:line.append(q)
	return line

## `rock` tells where a cliff stands. A breakwater may reach into the next water tile.
static func plan(type:String,stroke:Array,surface:Callable,ocean:Callable,buildings:Array,rock:=Callable())->Dictionary:
	Aside.breathe()
	var line:=points_of(stroke)
	if line.is_empty():return {"error":"Drag along the shore."}
	for p in line:
		if not inside(p,0. if type=="quay" else -OUTWARD):return {"error":"Draw the quay on the open map tile." if type=="quay" else "Draw the breakwater on the open map tile."}
	var made:=plan_quay(line,surface,ocean,buildings) if type=="quay" else plan_breakwater(line,surface,ocean,buildings)
	if made.has("error") or not rock.is_valid():return made
	for i in made.segments.size():
		var s:Dictionary=made.segments[i]
		for p:Vector2 in [at(s,0.,BACK),at(s,.5,BACK),at(s,1.,BACK),centre(s),Vector2(s.landEntry.x,s.landEntry.z)]:
			if (type=="quay" or i==0) and rock.call(p.x,p.y):return {"error":"The shore is too steep here."}
	return made

static func plan_quay(stroke:PackedVector2Array,surface:Callable,ocean:Callable,buildings:Array)->Dictionary:
	var ends:=free_ends("quay",buildings)
	var joins:=[nearest_end(stroke[0],ends,9.),{}]
	var from:=to_shore(stroke[0],surface,20.)
	var to:=to_shore(stroke[stroke.size()-1],surface,20.)
	if not from.is_finite() or not to.is_finite():return {"error":"Draw the quay along the water's edge of a seashore."}
	var single:=stroke.size()==1 or stroke[0].distance_to(stroke[stroke.size()-1])<5.
	var line:=PackedVector2Array()
	if single:
		var g:=slope(surface,from).normalized()
		var side:=Vector2(g.y,-g.x)
		if not joins[0].is_empty():
			var b:Dictionary=joins[0].b
			var on:=along(float(b.shoreAngle))*(1. if joins[0].t>0. else -1.)
			line=PackedVector2Array([joins[0].p,joins[0].p+on*SECTION])
			var next:=to_shore(line[1],surface,12.)
			if next.is_finite():
				var back:=(next-line[1]).dot(inland(float(b.shoreAngle)))
				line[1]+=inland(float(b.shoreAngle))*clampf(back,-2.4,2.4)
		else:line=PackedVector2Array([from-side*SECTION*.5,from+side*SECTION*.5])
	else:
		joins[1]=nearest_end(stroke[stroke.size()-1],ends,9.)
		if not joins[1].is_empty() and not joins[0].is_empty() and is_same(joins[0].b,joins[1].b):joins[1]={}
		line=trace(from,to,surface)
		if line.is_empty():return {"error":"The shore between these points is broken. Draw the quay in shorter parts."}
		line=without_stubs(simplify(line,SLACK),7.)
	var problem:="The front of the quay must reach the sea."
	for push:float in [.5,1.4,2.3,3.2]:
		var shifted:=line.duplicate()
		var normals:=[]
		for i in line.size()-1:normals.append(uphill(line[i],line[i+1],surface))
		for i in line.size():
			var n:Vector2=normals[0] if i==0 else normals[normals.size()-1] if i==line.size()-1 else mitre(normals[i-1],normals[i])
			shifted[i]-=n*push
		if not joins[0].is_empty():shifted[0]=joins[0].p
		if not joins[1].is_empty():shifted[shifted.size()-1]=joins[1].p
		for i in shifted.size()-1:normals[i]=uphill(shifted[i],shifted[i+1],surface)
		for i in normals.size()-1:
			if normals[i].dot(normals[i+1])<.5:return {"error":"The shore turns too sharply for a quay here."}
		for side in 2:
			if joins[side].is_empty():continue
			var n:Vector2=normals[0] if side==0 else normals[normals.size()-1]
			if inland(float(joins[side].b.shoreAngle)).dot(n)<.5:return {"error":"The new quay meets the old one at too sharp an angle."}
		var sections:=cut("quay",shifted,normals,joins)
		var check:=quay_error(sections,surface,ocean,buildings)
		if check.is_empty():return {"segments":sections,"joins":joins,"normals":normals}
		problem=check
		if check!="The front of the quay must reach the sea.":break
	return {"error":problem}

## The side of a run on which the ground rises.
static func uphill(a:Vector2,b:Vector2,surface:Callable)->Vector2:
	var n:=(b-a).normalized().orthogonal()
	var sum:=0.
	for t:float in [.1,.3,.5,.7,.9]:
		for d:float in [4.,8.]:
			var p:=a.lerp(b,t)+n*d;var q:=a.lerp(b,t)-n*d
			sum+=float(surface.call(p.x,p.y))-float(surface.call(q.x,q.y))
	return n if sum>=0. else -n

static func quay_error(sections:Array,surface:Callable,ocean:Callable,buildings:Array)->String:
	if sections.size()>MOST:return "At most %d sections in one go."%MOST
	for s:Dictionary in sections:
		for t:float in [0.,.5,1.]:
			var front:=at(s,t,-FRONT);var out:=at(s,t,-FRONT-4.)
			if not inside(front,1.) or not inside(at(s,t,BACK+1.),1.):return "The whole quay must fit on this detail map."
			if float(surface.call(front.x,front.y))>=0. or float(surface.call(out.x,out.y))>=0. or not bool(ocean.call(out.x,out.y)):return "The front of the quay must reach the sea."
			var back:=at(s,t,BACK)
			if float(surface.call(back.x,back.y))<-.3:return "The back of the quay must rest on the shore."
		var entry:=Coast.dry_entry(centre(s),inland(float(s.shoreAngle)),BACK+RAMP+.6,surface)
		if not entry.is_finite():return "There is no dry ground behind the quay."
		s.landEntry={"x":entry.x,"z":entry.y}
		var other:=collision(s,buildings)
		if not other.is_empty():return "The quay would overlap another structure."
	return ""

static func plan_breakwater(stroke:PackedVector2Array,surface:Callable,ocean:Callable,buildings:Array)->Dictionary:
	var ends:=free_ends("breakwater",buildings)
	var line:=stroke.duplicate()
	# The root is the end which lies on the shore or on a standing breakwater.
	var first:=root_distance(line[0],ends,surface);var final:=root_distance(line[line.size()-1],ends,surface)
	if final<first:line.reverse()
	if minf(first,final)>16.:return {"error":"A breakwater starts at the shore or at the end of another one."}
	var join:=nearest_end(line[0],ends,12.)
	var root:Vector2
	if not join.is_empty():root=join.p
	else:
		root=to_shore(line[0],surface,18.)
		if not root.is_finite():return {"error":"A breakwater starts at the shore or at the end of another one."}
		root+=slope(surface,root).normalized()*2.6
	if line.size()==1 or line[0].distance_to(line[line.size()-1])<5.:
		var out:=-slope(surface,root).normalized()
		if not join.is_empty():out=along(float(join.b.shoreAngle))*(1. if join.t>0. else -1.)
		line=PackedVector2Array([root,root+out*SECTION])
	else:
		while line.size()>1 and line[0].distance_to(root)<5.:line.remove_at(0)
		line.insert(0,root)
		line=even(rounded(simplify(line,1.1)),SECTION)
	if line.size()-1>MOST:line=line.slice(0,MOST+1)
	var sections:=[];var normals:=[]
	var haven:=harbour_centre(buildings,root,surface)
	var turn:=0.
	for i in line.size()-1:
		var n:=(line[i+1]-line[i]).normalized().orthogonal()
		turn+=n.dot(haven-(line[i]+line[i+1])*.5)
	for i in line.size()-1:
		var n:=(line[i+1]-line[i]).normalized().orthogonal()
		normals.append(n if turn>=0. else -n)
		if i>0 and normals[i-1].dot(normals[i])<.6:return {"error":"The breakwater turns too sharply here."}
	var joins:=[join,{}]
	if not join.is_empty():
		# Keep one side sheltered along the whole arm.
		var old:=inland(float(join.b.shoreAngle))
		if old.dot(normals[0])<-.2:
			for i in normals.size():normals[i]=-normals[i]
		if old.dot(normals[0])<.6:return {"error":"The breakwater turns too sharply here."}
	sections=cut("breakwater",line,normals,joins)
	# Which end of a section faces the shore.
	for i in sections.size():sections[i].edge.r=0 if at(sections[i],0.,0.).distance_to(line[i])<.8 else 1
	var entry:=Vector2.INF
	if not join.is_empty() and join.b.has("landEntry"):entry=Vector2(join.b.landEntry.x,join.b.landEntry.z)
	else:entry=Coast.dry_entry(root,slope(surface,root).normalized(),1.2,surface)
	if not entry.is_finite():return {"error":"There is no dry ground at the root of the breakwater."}
	for i in sections.size():
		var s:Dictionary=sections[i]
		var root_t:=float(s.edge.r)
		s.landEntry={"x":entry.x,"z":entry.y}
		for t:float in [0.,.5,1.]:
			var p:=at(s,t,0.)
			if not inside(p,3.-OUTWARD) or (not inside(p,0.) and not bool(ocean.call(p.x,p.y))):return {"error":"The whole breakwater must fit on this detail map."}
			var level:=float(surface.call(p.x,p.y))
			# Only the root of the first section lies on the beach.
			var most:=0. if i>0 or not join.is_empty() else .55 if t==root_t else .12 if t==.5 else 0.
			if level>most:return {"error":"Draw the breakwater out into the sea."}
			if in_fairway(p,buildings):return {"error":"Keep the ships' approach to the berths open."}
		var other:=collision(s,buildings)
		if not other.is_empty():return {"error":"The breakwater would overlap another structure."}
	return {"segments":sections,"joins":joins,"normals":normals}

static func root_distance(p:Vector2,ends:Array,surface:Callable)->float:
	var end:=nearest_end(p,ends,16.)
	if not end.is_empty():return p.distance_to(end.p)
	if float(surface.call(p.x,p.y))>=0.:return 0. if to_shore(p,surface,18.).is_finite() else 99.
	var shore:=to_shore(p,surface,16.)
	return p.distance_to(shore) if shore.is_finite() else 99.

static func harbour_centre(buildings:Array,root:Vector2,surface:Callable)->Vector2:
	var sum:=Vector2.ZERO;var n:=0
	for b:Dictionary in buildings:
		if b.get("type","") in ["dock","quay"] and alive(b) and centre(b).distance_to(root)<110.:sum+=centre(b);n+=1
	return sum/n if n else root+slope(surface,root).normalized()*20.

static func rounded(line:PackedVector2Array)->PackedVector2Array:
	var made:=line
	for pass_ in 2:
		if made.size()<3:return made
		var next:=PackedVector2Array([made[0]])
		for i in made.size()-1:
			if i>0:next.append(made[i].lerp(made[i+1],.25))
			if i<made.size()-2:next.append(made[i].lerp(made[i+1],.75))
		next.append(made[made.size()-1])
		made=next
	return made

static func even(line:PackedVector2Array,step:float)->PackedVector2Array:
	var total:=0.
	for i in line.size()-1:total+=line[i].distance_to(line[i+1])
	var count:=maxi(1,roundi(total/step))
	var made:=PackedVector2Array()
	for k in count+1:
		var left:=total*k/count
		var p:=line[line.size()-1]
		for i in line.size()-1:
			var long:=line[i].distance_to(line[i+1])
			if left<=long:p=line[i].lerp(line[i+1],left/maxf(long,.001));break
			left-=long
		made.append(p)
	return made

static func in_fairway(p:Vector2,buildings:Array)->bool:
	for b:Dictionary in buildings:
		if not alive(b) or not b.has("shoreAngle") or not (b.get("type","")=="dock" or b.get("berth",false)):continue
		if b.get("riverBankV276",false):continue
		var q:=to_local(b,p)
		if -q.y<3. or -q.y>38.:continue
		var drift:=float(b.get("approach",{}).get("drift",0.))
		if absf(q.x-drift*smoothstep(8.,Channel.MOUTH,-q.y))<6.2:return true
	return false

## A crane stands on the edge of a finished quay, a light on dry ground by the sea or
## at the head of a breakwater.
static func site(type:String,p:Vector2,surface:Callable,ocean:Callable,buildings:Array)->Dictionary:
	Aside.breathe()
	if type=="harborcrane":
		var best:={};var far:=13.
		for b:Dictionary in buildings:
			if b.get("type","")!="quay" or not alive(b) or not b.has("edge"):continue
			var q:=to_local(b,p)
			var half:=maxf(0.,float(b.edge.l)*.5-1.7)
			var spot:=Vector2(clampf(q.x,-half,half),-1.7)
			var away:=q.distance_to(spot)
			if away<far:far=away;best={"b":b,"spot":spot}
		if best.is_empty():return {"error":"A harbour crane stands on a quay. Build a quay first."}
		if not best.b.get("ready",false):return {"error":"Finish this part of the quay first."}
		var yaw:=float(best.b.shoreAngle)
		var place:Vector2=centre(best.b)+along(yaw)*best.spot.x+inland(yaw)*best.spot.y
		for b:Dictionary in buildings:
			if not alive(b):continue
			if b.get("type","")=="harborcrane" and centre(b).distance_to(place)<8.:return {"error":"Another crane stands too close."}
			if b.get("type","")=="dock":
				var q:=to_local(b,place)
				if absf(q.x)<3.4 and q.y>-7. and q.y<8.:return {"error":"Keep the way to the jetty clear."}
		return {"p":{"x":place.x,"z":place.y},"shoreAngle":yaw,"baseY":BASE,"landEntry":best.b.landEntry.duplicate()}
	for end:Dictionary in free_ends("breakwater",buildings):
		var b:Dictionary=end.b
		if p.distance_to(end.p)>10. or not b.get("ready",false) or float(surface.call(end.p.x,end.p.y))>=0.:continue
		var on:Vector2=along(float(b.shoreAngle))*(1. if end.t>0. else -1.)
		var place:Vector2=end.p-on*2.2
		return {"p":{"x":place.x,"z":place.y},"shoreAngle":atan2(-on.x,-on.y),"baseY":BASE+CREST-.48,"landEntry":b.landEntry.duplicate(),"onMole":true}
	var low:=INF;var high:=-INF
	for x in [-2.8,0.,2.8]:
		for z in [-2.8,0.,2.8]:
			var h:=float(surface.call(p.x+x,p.y+z))
			if not inside(p+Vector2(x,z),1.):return {"error":"The whole building must fit on this detail map."}
			low=minf(low,h);high=maxf(high,h)
	if low<=.05:return {"error":"A lighthouse needs dry ground or the head of a breakwater."}
	if high-low>1.4:return {"error":"The ground is too steep for the building."}
	var way:=Vector2.ZERO;var near:=INF
	for i in 32:
		var ray:=Vector2.RIGHT.rotated(TAU*i/32.)
		var d:=6.
		while d<=Coast.NEAR_WATER and d<near:
			var q:=p+ray*d
			if inside(q,.5) and float(surface.call(q.x,q.y))<0. and bool(ocean.call(q.x,q.y)):near=d;way=ray;break
			d+=2.
	if not is_finite(near):return {"error":"Choose a spot within 50 m of the sea."}
	var back:=-way
	var door:=p+back*4.6
	if float(surface.call(door.x,door.y))<=Coast.DRY:return {"error":"The building's landward entrance has no dry access."}
	return {"p":{"x":p.x,"z":p.y},"shoreAngle":atan2(back.x,back.y),"landEntry":{"x":door.x,"z":door.y},"inlandCoast":true}

# ------------------------------------------------------------------ what they do
## Finished quays in the order in which they stand along the shore.
static func chains(buildings:Array)->Array:
	var quays:=[]
	for b:Dictionary in buildings:
		if b.get("type","")=="quay" and active(b) and b.has("edge"):quays.append(b)
	var next:={};var has_before:={}
	for i in quays.size():
		for j in quays.size():
			if i!=j and not next.has(i) and at(quays[i],1.,0.).distance_to(at(quays[j],0.,0.))<.6:
				next[i]=j;has_before[j]=true
	var made:=[];var seen:={}
	for pass_ in 2:
		for i in quays.size():
			if seen.has(i) or (pass_==0 and has_before.has(i)):continue
			var chain:=[]
			var k:=i
			while not seen.has(k):
				seen[k]=true
				chain.append(quays[k])
				if not next.has(k):break
				k=next[k]
			made.append(chain)
	return made

static func berth_span(age:int)->float:
	return maxf(16.,float(SHIP_LENGTH[clampi(age,0,6)])*1.2)

## Marks the sections beside which ships lie, one for every ship's length of straight quay.
static func mark_berths(buildings:Array,age:int)->int:
	var span:=berth_span(age)
	var ship:=float(SHIP_LENGTH[clampi(age,0,6)])
	var docks:=buildings.filter(func(b):return b.get("type","")=="dock" and alive(b))
	var count:=0
	for chain:Array in chains(buildings):
		var from:=[];var walked:=0.
		for b:Dictionary in chain:
			from.append(walked+float(b.edge.l)*.5)
			walked+=float(b.edge.l)
		var last:=-INF
		for i in chain.size():
			var b:Dictionary=chain[i]
			var good:bool=walked>=span-1. and from[i]>=span*.5-4.5 and walked-from[i]>=span*.5-4.5 and from[i]-last>=span-.6
			if good:
				for k in chain.size():
					if absf(from[k]-from[i])<ship*.5+2. and inland(float(chain[k].shoreAngle)).dot(inland(float(b.shoreAngle)))<.965:good=false;break
			if good:
				for d:Dictionary in docks:
					var q:=to_local(b,centre(d)-inland(float(d.get("shoreAngle",0.)))*6.)
					if q.y<-FRONT and absf(q.x)<ship*.5+2.6 and q.y>-FRONT-14.:good=false;break
			if good:
				last=from[i];count+=1
				b.berth=true
			elif b.get("berth",false):
				b.erase("berth")
				b.erase("approach")
	for b:Dictionary in buildings:
		if b.get("type","")=="quay" and b.get("berth",false) and not active(b):b.erase("berth")
	return count

static func has_any(buildings:Array)->bool:
	for b:Dictionary in buildings:
		if b.get("type","") in TYPES:return true
	return false

## Share of the open sea in front of a berth that breakwaters close off, 0…1.
static func shelter_of(berth:Dictionary,arms:Array)->float:
	if arms.is_empty():return 0.
	var origin:=centre(berth)-inland(float(berth.get("shoreAngle",0.)))*8.
	var yaw:=float(berth.get("shoreAngle",0.))
	var closed:=0
	for i in 13:
		var ray:=-inland(yaw+deg_to_rad(lerpf(-78.,78.,i/12.)))
		var far:=origin+ray*SHELTER_REACH
		for s:Dictionary in arms:
			if Geometry2D.segment_intersects_segment(origin,far,at(s,0.,0.),at(s,1.,0.))!=null:closed+=1;break
	return closed/13.

## Called with the port survey, every ten seconds of game time.
static func refresh(ctx:Dictionary,age:int)->void:
	Aside.breathe()
	var all:Array=ctx.economy.buildings
	if not ctx.get("waterfront",false) and not has_any(all):return
	ctx.waterfront=true
	mark_berths(all,age)
	var cranes:=[];var arms:=[];var lit:=false
	var porters:=0.;var offices:=0
	for b:Dictionary in all:
		if not active(b):continue
		match b.get("type",""):
			"harborcrane":cranes.append(b)
			"breakwater":
				if b.has("edge"):arms.append(b)
			"lighthouse":lit=true
			"dock":
				if b.get("harborOffice",false):porters+=clampf(float(b.get("assigned",0)),0.,3.);offices+=1
	for b:Dictionary in all:
		if not alive(b) or not (b.get("type","")=="dock" or b.get("berth",false)):continue
		mark(b,"craneNear",cranes.any(func(c):return centre(c).distance_to(centre(b))<CRANE_REACH))
		mark(b,"lit",lit)
		var shelter:=shelter_of(b,arms)
		if shelter>0.:b.shelter=shelter
		else:b.erase("shelter")
		if b.type=="dock":mark(b,"onQuay",all.any(func(q):return q.get("type","")=="quay" and active(q) and absf(to_local(q,centre(b)).x)<float(q.edge.l)*.5+.5 and absf(to_local(q,centre(b)).y)<4.))
		else:
			# The harbour master's porters work the whole waterfront.
			b.porters=minf(3.,porters/maxi(1,offices)) if offices else 0.

static func mark(b:Dictionary,key:String,value:bool)->void:
	if value:b[key]=true
	else:b.erase(key)

static func berths(ctx:Dictionary)->Array:
	return ctx.economy.buildings.filter(func(b):return b.get("berth",false) and active(b))

## Where the sea is dug out for ships, as strokes on the tile.
static func pools(buildings:Array)->Array:
	var strokes:=[]
	for b:Dictionary in buildings:
		if not alive(b):continue
		if b.get("type","")=="quay" and b.has("edge") and b.get("ready",false):
			strokes.append([at(b,0.,-FRONT-2.6),at(b,1.,-FRONT-2.6)])
		elif b.get("type","")=="dock" and b.has("shoreAngle") and not b.get("riverBankV276",false):
			var out:=-inland(float(b.shoreAngle))
			strokes.append([centre(b)+out*6.,centre(b)+out*16.])
	return strokes

# Basin strokes extend beyond piers. Export them in the receiving tile's
# local metres, including the shader's 17 m falloff and 4.5 m ripple per axis.
static func pools_for_tile(cities:Array,tile:Vector2i)->Array:
	const Districts=preload("res://scripts/district_context.gd")
	const SPAN=Vector2(225.,195.)
	var bounds:=Rect2(-SPAN*.5,SPAN).grow(22.)
	var strokes:=[]
	for dz in range(-1,2):
		for dx in range(-1,2):
			var delta:=Vector2i(dx,dz)
			var ctx:Variant=Districts.at_city(cities,tile+delta)
			if ctx==null:continue
			var shift:=Vector2(delta)*SPAN
			for stroke:Array in pools(ctx.economy.buildings):
				var a:Vector2=stroke[0]+shift
				var b:Vector2=stroke[1]+shift
				if bounds.intersects(Rect2(a,b-a).abs(),true):
					strokes.append([a,b])
	return strokes

## Everything a pilot has to steer around.
static func obstacles(ctx:Dictionary)->Array:
	return ctx.economy.buildings.filter(func(b):return b.get("type","") in LINES and alive(b) and b.has("edge"))
