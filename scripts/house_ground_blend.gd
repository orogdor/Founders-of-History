extends RefCounted
## Lets a house grow out of its ground: bare earth under the eaves, a trodden patch at the
## door, and what nobody mows along a wall (rank grass, nettles, ferns, mallows, stones).
## Appearance only. Collected during the building pass, planted in cells of the tile.
const Meadow=preload("res://scripts/near_meadow.gd")
const Shades=preload("res://scripts/detail_contact_shades.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Fence=preload("res://scripts/house_fence.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Fittings=preload("res://scripts/heritage_fittings.gd")
const Foundation=preload("res://scripts/house_foundation.gd")
const CELL:=28.
const REACH:=105.
## How far the plants of the wall foot stand out from it.
const STRIP:=.52
const MALLOWS:=[Color("d8798f"),Color("efe6da"),Color("a8324a"),Color("e2b04a")]
static var meshes:={}
static var earth:ShaderMaterial
var view:Node3D
var age:=0
var habit:Array
var cells:={}
var soil_at:=PackedVector3Array()
var soil_uv:=PackedVector2Array()
var soil_tint:=PackedColorArray()
var r:=RandomNumberGenerator.new()
var soil_up:=PackedVector3Array()
var soil_fold:=PackedVector2Array()
var soil_index:=PackedInt32Array()
## The finished earth of every building. A new house adds its own; the others are not touched.
var earths:Array[ArrayMesh]=[]
## Extra height of the ground under a plant, set while a bank is being planted.
var rise:=Callable()
## Height of the ground where it is not the land itself: the deck of a terraced plot.
var deck:=PackedVector2Array()
var deck_level:=0.

func _init(view_:Node3D,age_:int)->void:
	view=view_
	age=age_
	habit=Meadow.habit(view.ground_cover.biome if is_instance_valid(view.ground_cover) else "grassland")

## Outer wall lines on the tile: [a, b, outward, foot height].
func lines(model:Node3D,design:Dictionary)->Array:
	var pose:Transform3D=model.transform*(model.get_child(0) as Node3D).transform
	var result:=[]
	for edge:Array in Shades.building_edges(design):
		var a:=pose*Vector3(edge[0].x,0.,edge[0].y)
		var b:=pose*Vector3(edge[1].x,0.,edge[1].y)
		var out:=pose.basis*Vector3(edge[2].x,0.,edge[2].y)
		result.append([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(out.x,out.z).normalized(),(a.y+b.y)*.5])
	return result

## The same walls with the place of their outer face, how they turn at both ends and where
## doors interrupt them: {a, b, out, face, mitre, gaps, level, plain}.
func feet(model:Node3D,design:Dictionary)->Array:
	var raw:=model.get_child(0) as Node3D
	var known:Array=raw.get_meta("wall_feet",[])
	var result:=[]
	if not known.is_empty():
		var pose:Transform3D=model.transform*raw.transform
		var size:=pose.basis.x.length()
		for f:Dictionary in known:
			var a:=pose*Vector3(f.a.x,0.,f.a.y);var b:=pose*Vector3(f.b.x,0.,f.b.y);var out:=pose.basis*Vector3(f.out.x,0.,f.out.y)
			var gaps:=[]
			for g:Vector2 in f.gaps:gaps.append(g*size)
			result.append({"a":Vector2(a.x,a.z),"b":Vector2(b.x,b.z),"out":Vector2(out.x,out.z).normalized(),"face":float(f.face)*size,"mitre":f.mitre,"gaps":gaps,"level":a.y,"plain":f.plain})
		return result
	for w:Array in lines(model,design):result.append({"a":w[0],"b":w[1],"out":w[2],"face":Foundation.half_wall(design),"mitre":Vector2.ZERO,"gaps":[],"level":w[3],"plain":false})
	Foundation.mitre(result)
	return result

## The retaining walls of a terraced plot, open where its stairs go down.
func terrace_feet(model:Node3D)->Array:
	var result:=Foundation.faces(Plan.edges(deck),[deck],0.,"",Color.WHITE)
	for row:Array in model.get_meta("foundation_walk"):
		var middle:=Vector2.ZERO
		for p:Vector2 in row[0]:middle+=p/row[0].size()
		if row[0].size()!=4 or Geometry2D.is_point_in_polygon(middle,deck):continue
		for f:Dictionary in result:
			if Geometry2D.get_closest_point_to_segment(middle,f.a,f.b).distance_to(middle)>1.2:continue
			var axis:Vector2=f.a.direction_to(f.b)
			var from:=INF;var to:=-INF
			for p:Vector2 in row[0]:
				from=minf(from,(p-f.a).dot(axis));to=maxf(to,(p-f.a).dot(axis))
			f.gaps.append(Vector2(from,to))
	return result

func ground(p:Vector2)->float:
	if deck.size()>2 and Geometry2D.is_point_in_polygon(p,deck):return deck_level
	return float(view.display_height(p.x,p.y))

## Every new building raises the whole town again; what stood before keeps its plants.
func add(model:Node3D,building:Dictionary,design:Dictionary)->void:
	if not building.get("ready",true) or building.type in ["field","bridge","dock","harbor","quay","breakwater","harborcrane"]:return
	var known:Dictionary=view.get_meta("wall_foot",{})
	view.set_meta("wall_foot",known)
	var key:=hash([building.x,building.z,building.type,age,model.transform,building.get("wallAngle",0),design.hash()])
	if not known.has(key):
		var part:=apart(survey.bind(model,building,design))
		if known.size()>400:known.clear()
		known[key]=part
	merge(known[key])

## What one piece of work plants and spreads, kept for the next time.
func apart(work:Callable)->Array:
	var kept:=[cells,soil_at,soil_uv,soil_tint,soil_up,soil_fold,soil_index]
	start()
	work.call()
	var part:=[cells,earth_mesh()]
	cells=kept[0];soil_at=kept[1];soil_uv=kept[2];soil_tint=kept[3];soil_up=kept[4];soil_fold=kept[5];soil_index=kept[6]
	return part

func start()->void:
	cells={};soil_at=PackedVector3Array();soil_uv=PackedVector2Array();soil_tint=PackedColorArray();soil_up=PackedVector3Array();soil_fold=PackedVector2Array();soil_index=PackedInt32Array()

func earth_mesh()->ArrayMesh:
	if soil_index.is_empty():return null
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=soil_at;arrays[Mesh.ARRAY_NORMAL]=soil_up;arrays[Mesh.ARRAY_INDEX]=soil_index
	arrays[Mesh.ARRAY_TEX_UV]=soil_uv;arrays[Mesh.ARRAY_COLOR]=soil_tint;arrays[Mesh.ARRAY_TEX_UV2]=soil_fold
	var bare:=ArrayMesh.new();bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return bare

func merge(part:Array)->void:
	for cell:Vector2i in part[0]:
		if not cells.has(cell):cells[cell]={}
		for kind:String in part[0][cell]:
			if not cells[cell].has(kind):cells[cell][kind]=PackedFloat32Array()
			cells[cell][kind].append_array(part[0][cell][kind])
	if part[1]!=null:earths.append(part[1])

func survey(model:Node3D,building:Dictionary,design:Dictionary)->void:
	r.seed=hash([roundi(float(building.x)*4.),roundi(float(building.z)*4.),str(building.type)])
	if building.type in Profile.TYPES and Profile.uses_model(building):
		fort(building)
		return
	if design.is_empty() or model.get_child_count()==0 or not model.get_child(0) is Node3D:return
	if design.get("pier") is Dictionary:return
	var doors:=[]
	var origin:=Collision.origin(design)
	var pose:Transform3D=model.transform*(model.get_child(0) as Node3D).transform
	for opening in design.get("openings",[]):
		if opening.type!="door" or opening.group!="outer":continue
		var p:Vector2=(Plan.point(opening.point)-origin)/Plan.PX_PER_M
		var at:=pose*Vector3(p.x,0.,p.y)
		doors.append(Vector2(at.x,at.z))
	deck=PackedVector2Array()
	if model.get_meta("terraced_yard",false) and not model.get_meta("foundation_walk",[]).is_empty():
		var top:Array=model.get_meta("foundation_walk")[0]
		deck=top[0];deck_level=float(top[1])
	var hall:bool=design.get("build","wall")=="open"
	var walls:=lines(model,design)
	var court:=PackedVector2Array()
	if design.get("yard") is Array and model.get_child(0).has_node("CourtyardPaving"):
		for v in design.yard:
			var q:Vector2=(Plan.point(v)-origin)/Plan.PX_PER_M
			var at:=pose*Vector3(q.x,0.,q.y)
			court.append(Vector2(at.x,at.z))
	for f:Dictionary in feet(model,design):
		var mid:Vector2=(f.a+f.b)*.5+f.out*(f.face+.2)
		var gap:=float(f.level)-ground(mid)
		if gap>1.7 or gap<-1.2:continue
		var front:=doors.any(func(d):return Geometry2D.get_closest_point_to_segment(d,f.a,f.b).distance_to(d)<.7)
		var worn:=.92 if front else r.randf_range(.45,.78)
		var wide:=1.25 if front else r.randf_range(.75,1.05)
		for d:Vector2 in doors:
			var s:float=(d-f.a).dot((f.b-f.a).normalized())
			if (f.a+(f.b-f.a).normalized()*s).distance_to(d)<.5 and not f.gaps.any(func(g):return s>g.x-.3 and s<g.y+.3):f.gaps.append(Vector2(s-.55,s+.55))
		if f.plain:continue
		# On paving only some dirt gathers in the corner of the wall.
		var paved:=court.size()>2 and Geometry2D.is_point_in_polygon(mid+f.out*.15,court)
		if paved:f.heap=.42;wide*=.36;worn*=.8
		if hall:band(f.a,f.b,f.out,wide,worn)
		else:
			bank(f,wide,worn)
			rise=slope.bind(f)
		plant(f.a+f.out*f.face,f.b+f.out*f.face,f.out,(.55 if front else 1.)*(.34 if paved else 1.),doors,building.type in ["house","hall","inn","farm"] and not paved)
		rise=Callable()
	for f:Dictionary in terrace_feet(model) if deck.size()>2 else []:
		if deck_level-ground((f.a+f.b)*.5+f.out*.2)<.12:continue
		bank(f,r.randf_range(.75,1.05),r.randf_range(.45,.78))
		rise=slope.bind(f)
		plant(f.a,f.b,f.out,.9,[],false)
		rise=Callable()
	for d:Vector2 in doors:
		var best:Array=[];var near:=1.5
		for w:Array in walls:
			var gap:=Geometry2D.get_closest_point_to_segment(d,w[0],w[1]).distance_to(d)
			if gap<near:near=gap;best=w
		if not best.is_empty():threshold(d,best[2])
	var walled:Array=(model.get_child(0) as Node3D).get_meta("fence_feet",[])
	garden_walls(walled,pose,doors)
	if design.get("yard") is Array and walled.is_empty():
		for wall:Dictionary in Fence.layout(design):
			if wall.kind=="gateLine":continue
			var ends:=[]
			for p:Vector2 in [Plan.point(wall.a),Plan.point(wall.b)]:
				var q:Vector2=(p-origin)/Plan.PX_PER_M
				var at:=pose*Vector3(q.x,0.,q.y)
				ends.append(Vector2(at.x,at.z))
			if ends[0].distance_to(ends[1])<.5:continue
			var out:Vector2=(ends[1]-ends[0]).normalized().orthogonal()
			var thick:=.34 if "tone" in str(wall.kind).to_lower() else .12
			for side:float in [-1.,1.]:plant(ends[0]+out*side*thick,ends[1]+out*side*thick,out*side,.62,doors,false)

## Garden walls stand in the same earth as the houses, a little less deep.
func garden_walls(walled:Array,pose:Transform3D,doors:Array)->void:
	for f:Array in walled:
		var ends:=[pose*Vector3(f[0].x,0.,f[0].y),pose*Vector3(f[1].x,0.,f[1].y)]
		var from:=Vector2(ends[0].x,ends[0].z);var to:=Vector2(ends[1].x,ends[1].z)
		var side:=(to-from).normalized().orthogonal()
		for out:Vector2 in [side,-side]:
			var foot:={"a":from,"b":to,"out":out,"face":float(f[2])*pose.basis.x.length(),"mitre":Vector2.ZERO,"gaps":[],"level":ends[0].y,"plain":false,"heap":.6}
			bank(foot,.46,.55)
			rise=slope.bind(foot)
			plant(from+out*foot.face,to+out*foot.face,out,.62,doors,false)
			rise=Callable()

## Earth lies against every old wall: washed down, dug up and grown over, higher here and lower
## there. Section from the wall outwards: distance, share of the height, bareness.
const SECTION:=[[.074,.62,1.],[.17,.31,.98],[.33,.10,.84],[.56,.0,.52]]
const CLIMB:=[[.15,0.],[.055,.60],[0.,1.]]

## Height of the earth against a wall face at this point of the tile.
static func heap(p:Vector2)->float:
	return .030+.095*(.5+.5*sin(p.x*1.9+p.y*1.3))*(.5+.5*sin(p.x*4.7-p.y*3.9+1.))+.024*(.5+.5*sin(p.x*9.1+p.y*8.3))

## Doorways are kept clear.
static func shut(s:float,gaps:Array)->float:
	var result:=1.
	for g:Vector2 in gaps:result*=smoothstep(.04,.42,maxf(g.x-s,s-g.y))
	return result

## What a plant at the foot of the wall stands on.
func slope(p:Vector2,f:Dictionary)->float:
	var axis:Vector2=(f.b-f.a).normalized()
	var away:float=(p-f.a).dot(f.out)-f.face
	var share:=1.
	var last:=[0.,1.]
	for row:Array in SECTION:
		if away<row[0]:share=lerpf(last[1],row[1],clampf((away-last[0])/(row[0]-last[0]),0.,1.));break
		last=row;share=0.
	var clear:=shut((p-f.a).dot(axis),f.gaps)
	# Nobody lets nettles grow in a gateway.
	if clear<.12:return NAN
	var raised:float=heap(p-f.out*away)*share*clear*float(f.get("heap",1.))
	if not on_deck(f):return raised
	# Nothing grows in the air beside a terrace.
	return raised+deck_level-float(view.display_height(p.x,p.y)) if Geometry2D.is_point_in_polygon(p,deck) else NAN

func on_deck(f:Dictionary)->bool:
	return deck.size()>2 and f.face>0.

## How far the deck of a terrace reaches in front of a wall.
func room(p:Vector2,out:Vector2)->float:
	var result:=INF
	for i in deck.size():
		var hit:Variant=Geometry2D.segment_intersects_segment(p,p+out*3.,deck[i],deck[(i+1)%deck.size()])
		if hit!=null:result=minf(result,p.distance_to(hit))
	return result

func bank(f:Dictionary,wide:float,worn:float)->void:
	var length:float=f.a.distance_to(f.b)
	if length<.05:return
	var axis:Vector2=(f.b-f.a)/length
	var from:float=-f.mitre.x*f.face
	var to:float=length+f.mitre.y*f.face
	var n:=maxi(1,ceili((to-from)/.27))
	var size:float=f.get("heap",1.)
	var rows:=CLIMB.size()+SECTION.size()+1
	var raised:=on_deck(f)
	var at:=PackedVector3Array();at.resize((n+1)*rows)
	var fold:=PackedVector2Array();fold.resize(at.size())
	var tint:=PackedColorArray();tint.resize(at.size())
	for i in n+1:
		var t:=float(i)/n
		var s:=lerpf(from,to,t)
		var face:Vector2=f.a+axis*s+f.out*f.face
		var free:=shut(s,f.gaps)
		var high:=heap(face)*free*size
		var base:=deck_level if raised else ground(face+f.out*.03)
		var reach:=wide*(1.+.22*sin(face.x*1.9+face.y*1.7))
		if raised:reach=minf(reach,maxf(.02,room(face-f.out*.02,f.out)-.04))
		var far:Vector2=face+f.out*reach
		var end:=deck_level if raised else ground(far)
		for k in rows:
			var x:=.018;var y:float=high;var bare:=1.
			if k<CLIMB.size():
				y+=float(CLIMB[k][0])*free*size
				bare=CLIMB[k][1] if free>.02 else 1.
			elif k<rows-1:
				var row:Array=SECTION[k-CLIMB.size()]
				x=float(row[0])*minf(1.,reach/.66);y=high*float(row[1]);bare=lerpf(worn,1.,clampf(1.4-x*4.,0.,1.))*float(row[2])
			else:x=reach;y=0.;bare=0.
			# Each row closes at the corner at its own distance from the wall.
			var along:=s-lerpf(f.mitre.x,-f.mitre.y,t)*x
			var p:Vector2=f.a+axis*along+f.out*(f.face+x)
			var here:=i*rows+k
			at[here]=Vector3(p.x,lerpf(base,end,clampf(x/reach,0.,1.))+.026+y,p.y)
			fold[here]=-f.out*(y if k<CLIMB.size()+1 else high*.7*(1.-clampf(x*6.,0.,1.)))
			tint[here]=Color(.42,.42,.56+.36*(1.-smoothstep(.0,.36,x)),bare)
	var up:=PackedVector3Array();up.resize(at.size())
	for i in n+1:
		for k in rows:
			var here:=i*rows+k
			var down:=at[mini(k+1,rows-1)+i*rows]-at[maxi(k-1,0)+i*rows]
			var side:=at[mini(i+1,n)*rows+k]-at[maxi(i-1,0)*rows+k]
			var normal:=side.cross(down).normalized()
			up[here]=normal if normal.y>=0. else -normal
	var first:=soil_at.size()
	for here in at.size():soil_uv.append((Vector2(at[here].x,at[here].z)+fold[here])*.47)
	soil_at.append_array(at);soil_tint.append_array(tint);soil_up.append_array(up);soil_fold.append_array(fold)
	for i in n:
		for k in rows-1:
			var here:=first+i*rows+k
			soil_index.append_array(PackedInt32Array([here,here+rows,here+rows+1,here,here+rows+1,here+1]))

## Curtain walls, towers and gates: the foot of the masonry as measured on the models.
func fort(b:Dictionary)->void:
	var at:=Vector2(b.x,b.z)
	var turn:=-Profile.angle(b)
	var axis:=Vector2.from_angle(turn)
	var back:=axis.orthogonal()                  # the town side, +z of the model
	var era:=Profile.era(b,age)
	if b.type=="stonetower" or b.type=="watchtower" and not Profile.small_tower(b):
		var r_:=2.25 if b.get("bronzeWall",false) and b.type=="stonetower" else 4.22 if b.type=="stonetower" else 3.2
		var ring:=PackedVector2Array()
		for p:Vector2 in [Vector2(-r_,-r_),Vector2(r_,-r_),Vector2(r_,r_),Vector2(-r_,r_)]:ring.append(at+axis*p.x+back*p.y)
		for f:Dictionary in Foundation.faces(Plan.edges(ring),[ring],0.,"",Color.WHITE):
			var long:float=f.a.distance_to(f.b)
			if f.out.dot(back)>.7:f.gaps=[Vector2(long*.5-1.,long*.5+1.)]
			strip(f,1.1 if b.type=="stonetower" else .8,r.randf_range(.95,1.2),.8)
		return
	var half:=Profile.span(b)*.5
	for side:float in [-1.,1.]:
		var out:=back*side
		var f:={"a":at-axis*half,"b":at+axis*half,"out":out,"face":1.04,"mitre":Vector2.ZERO,"gaps":[],"level":0.,"plain":false}
		if b.type=="palisade":
			# On the outside lies the turf bank of rampart_dressing.gd.
			f.face=.30 if side<0. else .28
			if side<0. and era<5:plant(f.a+out*.42,f.b+out*.42,out,.8,[],false);continue
			strip(f,.55,.55,.8)
			continue
		if b.type in Profile.GATES:
			f.face=[1.55,1.55,1.95,2.35,1.22,1.22,1.22][era] if side<0. else 1.5
			if b.type=="woodgate":f.face=.8 if side<0. else .9
			f.gaps=[Vector2(half-2.1,half+2.1)]
		strip(f,1.1,r.randf_range(.8,1.15),.8)

func strip(f:Dictionary,heap_:float,wide:float,lush:float)->void:
	f.heap=heap_
	bank(f,wide,r.randf_range(.5,.8))
	rise=slope.bind(f)
	plant(f.a+f.out*f.face,f.b+f.out*f.face,f.out,lush,[],false)
	rise=Callable()

func soil_vertex(at:Vector3,alpha:float,shade:float)->void:
	soil_index.append(soil_at.size());soil_up.append(Vector3.UP);soil_fold.append(Vector2.ZERO)
	soil_uv.append(Vector2(at.x,at.z)*.47)
	soil_tint.append(Color(shade,shade,shade,alpha))
	soil_at.append(at)

## `trodden` earth is dry and pale, like the ways it leads to; soil at a wall stays dark.
func corner(p:Vector2,alpha:float,shade:float,trodden:=0.)->void:
	soil_index.append(soil_at.size());soil_up.append(Vector3.UP);soil_fold.append(Vector2.ZERO)
	soil_uv.append(p*.47)
	soil_tint.append(Color(shade,shade+trodden*.5,shade,alpha))
	soil_at.append(Vector3(p.x,ground(p)+.026,p.y))

## Earth bared by the drip of the eaves, closed round the corners of the house.
func band(a:Vector2,b:Vector2,out:Vector2,wide:float,worn:float)->void:
	var length:=a.distance_to(b)
	if length<.2:return
	var axis:=(b-a)/length
	var steps:=maxi(1,ceili(length/.7))
	var rows:=[-.10,.30,.68,1.]
	var tint:=[worn,worn*.95,worn*.52,0.]
	for i in steps:
		for k in 3:
			var q:=[]
			for c:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var s:=length*(i+c.x)/steps
				var reach:=wide*(1.+.22*sin(a.x+a.y*1.7+s*1.9))
				q.append([a+axis*s+out*float(rows[k+c.y])*reach,tint[k+c.y]])
			for j:int in [0,1,2,0,2,3]:corner(q[j][0],q[j][1],.42)
	for end in 2:
		var at:=a if end==0 else b
		var side:=-axis if end==0 else axis
		for i in 4:
			var u:=out*cos(PI*.5*i/4.)+side*sin(PI*.5*i/4.)
			var v:=out*cos(PI*.5*(i+1)/4.)+side*sin(PI*.5*(i+1)/4.)
			for t:Array in [[at,worn,at+u*wide*.5,worn*.7,at+v*wide*.5,worn*.7],[at+u*wide*.5,worn*.7,at+u*wide,0.,at+v*wide*.5,worn*.7],[at+v*wide*.5,worn*.7,at+u*wide,0.,at+v*wide,0.]]:
				for j in 3:corner(t[j*2],t[j*2+1],.42)

## Where feet leave the doorstep the earth is bare and runs out into the grass.
func threshold(d:Vector2,out:Vector2,wide:=1.15,reach:=0.)->void:
	var side:=out.orthogonal()
	var far:=reach if reach>0. else r.randf_range(2.3,3.1)
	var n:=9 if reach>0. else 6
	var narrow:=.35 if reach<=0. else wide*.55
	for i in n:
		for j in 4:
			var q:=[]
			for c:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var t:=float(i+c.x)/n
				var x:=float(j+c.y)/2.-1.
				q.append([d+out*(t*far-.1)+side*x*(wide-narrow*t+.12*sin(t*7.+d.x)),.95*(1.-pow(absf(x),2.2))*(1.-smoothstep(.45,1.,t))])
			for k:int in [0,1,2,0,2,3]:corner(q[k][0],q[k][1],.5,.35 if reach<=0. else 1.)

func put(kind:String,at:Vector2,turn:float,size:float,high:float,tone:Color,sink:=.015)->void:
	var lift:=float(rise.call(at)) if rise.is_valid() else 0.
	if is_nan(lift):return
	var key:=Vector2i((at/CELL).floor())
	if not cells.has(key):cells[key]={}
	var lists:Dictionary=cells[key]
	if not lists.has(kind):lists[kind]=PackedFloat32Array()
	var origin:=Vector2(key)*CELL
	var cs:=cos(turn)*size;var sn:=sin(turn)*size
	var y:=float(view.display_height(at.x,at.y))-sink+lift
	lists[kind].append_array(PackedFloat32Array([cs,0.,sn,at.x-origin.x,0.,high,0.,y,-sn,0.,cs,at.y-origin.y,tone.r,tone.g,tone.b,1.]))

func plant(a:Vector2,b:Vector2,out:Vector2,lush:float,doors:Array,garden:bool)->void:
	var length:=a.distance_to(b)
	if length<.3:return
	var axis:=(b-a)/length
	var green:=float(habit[0])*lush
	var tone:Color=habit[2]
	var cover:Node=view.ground_cover
	var phase:=r.randf()*TAU
	for i in int(length*(13. if green>0. else 2.)):
		var s:=r.randf()*length
		var away:=pow(r.randf(),1.5)
		var p:=a+axis*s+out*(.09+away*STRIP)
		var roll:=r.randf();var big:=r.randf();var turn:=r.randf()*TAU
		if doors.any(func(d):return absf((p-d).dot(axis))<.85 and p.distance_to(d)<1.9):continue
		if absf(p.x)>112. or absf(p.y)>97.:continue
		if is_instance_valid(cover) and (cover.on_road(p,.05) or cover.on_local_trail(p,.05)):continue
		# Clumps, with bare stretches between them; corners are never mown.
		var ends:=1.-smoothstep(.2,1.1,minf(s,length-s))
		var clump:=.5+.5*sin(s*1.35+phase)*cos(s*.61-phase*1.7)
		var rank:=clampf(clump*.85+ends*.45,0.,1.)
		if roll<.055:
			var size:=lerpf(.35,1.15,big*big)
			put("stone",p,turn,size,size*.8,Color(.86,.84,.78)*r.randf_range(.75,1.1),.05*size)
			continue
		if green<=0. or r.randf()>green*(.22+.95*rank):continue
		var warm:=r.randf_range(.78,1.08)
		var hue:=Color(tone.r*warm,tone.g*warm,tone.b*warm)
		if roll<.13 and rank>.5 and away<.75:put("nettle",p,turn,lerpf(.8,1.25,big),lerpf(.7,1.35,big)*(.7+.5*rank),hue)
		elif roll<.185 and rank>.42:put("fern",p,turn,lerpf(.7,1.3,big),lerpf(.7,1.2,big),hue)
		elif garden and age>0 and roll<.205 and rank>.35 and away<.6 and out.y>-.4:put("mallow%d"%posmod(int(a.x+a.y*3.+s*.4),MALLOWS.size()),p,turn,lerpf(.85,1.1,big),lerpf(.8,1.25,big),hue)
		elif roll<.25:put("bloom",p,turn,.62,.85,Meadow.BLOOMS[int(r.randf()*4.99)])
		elif roll<.42:put("tall_lite",p,turn,.75+.4*big,.55+.55*rank,hue)
		elif roll<.55:put("herb",p,turn,1.1+.7*big,1.2+.8*big,hue)
		else:put("sward",p,turn,.72+.4*big,.62+.55*rank,hue)

func install(parent:Node3D)->void:
	var own:=earth_mesh()
	if own!=null:earths.append(own)
	for bare:ArrayMesh in earths:
		var node:=MeshInstance3D.new()
		node.name="HouseEarth"
		node.mesh=bare
		node.material_override=soil()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node,true)
	for key:Vector2i in cells:
		for kind:String in cells[key]:
			var data:PackedFloat32Array=cells[key][kind]
			var many:=MultiMesh.new()
			many.transform_format=MultiMesh.TRANSFORM_3D
			many.use_colors=true
			many.mesh=mesh(kind)
			many.instance_count=data.size()/16
			many.buffer=data
			var node:=MultiMeshInstance3D.new()
			node.name="WallFoot_%s_%d_%d"%[kind,key.x,key.y]
			node.multimesh=many
			if kind!="stone":node.material_override=Meadow.paint(REACH)
			node.position=Vector3(key.x*CELL,0.,key.y*CELL)
			node.visibility_range_end=REACH+CELL
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

static func soil()->ShaderMaterial:
	if earth==null:
		earth=Yard.soil_material(false).duplicate() as ShaderMaterial
		earth.set_shader_parameter("soil",Color("a08560"))
		earth.set_shader_parameter("earth_tone",.62)
		earth.render_priority=2
	return earth

static func mesh(kind:String)->ArrayMesh:
	if kind=="stone":return Fittings.mesh("foot")
	if meshes.has(kind):return meshes[kind]
	if kind=="nettle":meshes[kind]=stalks(5,.55,.10,6,Color("55762f"),Color.BLACK)
	elif kind=="fern":meshes[kind]=fern()
	elif kind.begins_with("mallow"):meshes[kind]=stalks(3,1.35,.12,7,Color("5f7d3a"),MALLOWS[int(kind.right(1))])
	else:return Meadow.mesh(kind)
	return meshes[kind]

class Leafage:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray()
	func tri(p:Vector3,q:Vector3,s:Vector3,tone:Color,up:Vector3)->void:
		for x:Vector3 in [p,q,s]:
			var t:=tone.srgb_to_linear();t.a=clampf(x.y/1.1,0.,1.)
			v.append(x);n.append(up);c.append(t)
	func done()->ArrayMesh:
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c
		var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return result

## Upright stalks with leaves in pairs; blossoms along the upper half when given a colour.
static func stalks(count:int,high:float,leaf:float,pairs:int,green:Color,blossom:Color)->ArrayMesh:
	var k:=Leafage.new()
	var rnd:=RandomNumberGenerator.new();rnd.seed=hash([count,high,blossom])
	for i in count:
		var root:=Vector3(rnd.randf_range(-.13,.13),0,rnd.randf_range(-.13,.13))
		var tall:=high*rnd.randf_range(.72,1.05)
		var top:=root+Vector3(rnd.randf_range(-.10,.10),tall,rnd.randf_range(-.10,.10))
		k.tri(root-Vector3(.007,0,0),root+Vector3(.007,0,0),top,green.darkened(.15),Vector3.UP)
		for j in pairs:
			var t:=(j+.7)/pairs
			var at:=root.lerp(top,t*.97)
			var turn:=j*PI*.5+i*1.1+rnd.randf_range(-.2,.2)
			var size:=leaf*(1.25-.75*t)*rnd.randf_range(.85,1.15)
			for side in 2:
				var ray:=Vector3(cos(turn+PI*side),0,sin(turn+PI*side))
				var wing:=Vector3(-ray.z,0,ray.x)*size*.36
				var mid:=at+ray*size*.5+Vector3.UP*size*.16
				var tip:=at+ray*size*1.15+Vector3.DOWN*size*.22
				var tone:=green.lightened(rnd.randf_range(0.,.16))
				k.tri(at,mid+wing,tip,tone,(Vector3.UP+ray*.4).normalized())
				k.tri(at,tip,mid-wing,tone.darkened(.07),(Vector3.UP+ray*.4).normalized())
			if blossom!=Color.BLACK and t>.42:
				var out:=Vector3(cos(turn+.8),.25,sin(turn+.8)).normalized()
				var c:=at+out*.035;var wide:=.050*(1.4-t*.7)
				var x:=out.cross(Vector3.UP).normalized()*wide;var y:=x.normalized().cross(out)*wide
				for p in 5:
					var a:=TAU*p/5.;var b:=TAU*(p+1)/5.
					k.tri(c,c+x*cos(a)+y*sin(a)+out*.018,c+x*cos(b)+y*sin(b)+out*.018,blossom.darkened(.12*(p%2)),out)
	return k.done()

static func fern()->ArrayMesh:
	var k:=Leafage.new()
	var rnd:=RandomNumberGenerator.new();rnd.seed=77
	for i in 9:
		var a:=TAU*i*.382+rnd.randf()*.4
		var ray:=Vector3(cos(a),0,sin(a));var side:=Vector3(-ray.z,0,ray.x)
		var long:=rnd.randf_range(.34,.52);var rise:=rnd.randf_range(.26,.44)
		var last:=Vector3.ZERO
		for j in range(1,7):
			var t:=j/6.
			var p:=ray*long*t+Vector3.UP*rise*sin(t*2.1)
			var w:=side*.085*sin(PI*minf(1.,t*.86+.12))
			var tone:=Color("4f7430").lerp(Color("7f9a45"),t*.7+rnd.randf()*.2)
			var up:=(Vector3.UP-ray*(t-.4)*.7).normalized()
			k.tri(last,p,p+w-ray*.03,tone,up)
			k.tri(last,p-w-ray*.03,p,tone.darkened(.08),up)
			last=p
	return k.done()
