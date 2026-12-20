extends RefCounted
## Hollow fortification meshes and their walkable surfaces.
const Art=preload("res://scripts/fortification_models.gd")
const THICK=.32
# Keep ground planks clear of a coastal foundation or flat terrain.
const FLOOR_LIP=.024
static var cache:Dictionary={}

static func vector(point:Vector2,y:float)->Vector3:
	return Vector3(point.x,y,point.y)

static func piece(root:Node3D,title:String,mesh:Mesh)->void:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.name=title
	root.add_child(node)

static func build(root:Node3D,p:Dictionary)->void:
	# Faces, deck cutouts and both stair flights share the same dimensions.
	# Buildings with identical connections share GPU meshes.
	var key:=[p.reinforced,p.rotation,p.era,p.finish,p.wood,p.r,p.mid,p.top]
	for door:Dictionary in p.doors:key.append([door.center,door.height])
	if not cache.has(key):
		var mats:=Art.palette(p.era,p.finish)
		var lower:=Art.MeshBuilder.new()
		var upper:=Art.MeshBuilder.new()
		var core:=Art.MeshBuilder.new()
		var crown:=Art.MeshBuilder.new()
		var flight:=Art.MeshBuilder.new()
		var distant:=Art.MeshBuilder.new()
		for part in [core,crown,flight,lower,upper,distant]:
			part.tower_paint(p.era,p.wood,p.finish,part!=distant,p.reinforced)
		for w:Dictionary in p.walls:
			facade(distant,p,w,false)
			battlement(distant,p,w,false)
			facade(core,p,w)
			battlement(crown,p,w)
		deck(core,p,0.)
		for part in [lower,upper,flight]:
			part.pose=Transform3D(Basis(Vector3.UP,-p.rotation),Vector3.ZERO)
		deck(lower,p,p.mid)
		deck(upper,p,p.top)
		stair(flight,p,0.,p.mid)
		stair(flight,p,p.mid,p.top)
		roof(crown,p)
		roof(distant,p,false)
		distant.pose=Transform3D(Basis(Vector3.UP,-p.rotation),Vector3.ZERO)
		deck(distant,p,p.mid,false)
		deck(distant,p,p.top,false)
		if cache.size()>=64:cache.clear()
		cache[key]={"TowerShell":core.finish(mats),"WallFloor":lower.finish(mats),
			"Stairwell":flight.finish(mats),"WatchFloor":upper.finish(mats),"Crown":crown.finish(mats),
			"TowerOverview":distant.finish(Art.palette(p.era,p.finish,false))}
	var structure:=Node3D.new()
	structure.name="TowerStoreys"
	root.add_child(structure)
	# Match all culling centres so the upper deck and its supporting walls
	# change together. Keep the actual openings on both sides at a distance.
	var bounds:=AABB()
	for mesh:Mesh in cache[key].values():bounds=bounds.merge(mesh.get_aabb())
	var switch_at:=36. if OS.has_feature("mobile") else 50.
	for title in cache[key]:
		piece(structure,title,cache[key][title])
		var part:MeshInstance3D=structure.get_node(title)
		part.custom_aabb=bounds
		if title=="TowerOverview":part.visibility_range_begin=switch_at
		else:part.visibility_range_end=switch_at

static func face_pose(w:Dictionary)->Transform3D:
	return Transform3D(Basis(Vector3.UP,-w.t.angle()),vector(w.origin,0.))

static func facade(b,p:Dictionary,w:Dictionary,detail:=true)->void:
	b.pose=face_pose(w)
	var width:float=w.width
	var top:float=p.top
	var skin:=Art.STONE
	if w.n.y>.35 and not p.wood:
		if p.era==4:skin=Art.EARTH
		if p.era==5:skin=Art.GRANITE
	var holes:Array=[]
	for d:Dictionary in w.openings:
		holes.append(Rect2(d.x-d.half,d.height,d.half*2.,minf(1.95,p.mid-.15) if d.height==0. else 1.95))
	if w.openings.is_empty() and width>2.65:
		holes.append(Rect2(-.12,p.mid+.81,.24,.81))
		holes.append(Rect2(-.125,.82,.25,.68))
	var extent:=width*.5
	var rects:Array=[Rect2(-extent-.03,-.74,width+.06,top+.74)]
	for h:Rect2 in holes:
		var next:Array=[]
		for rect:Rect2 in rects:
			if not rect.intersects(h):
				next.append(rect)
				continue
			var overlap:=rect.intersection(h)
			for part:Rect2 in [Rect2(rect.position,Vector2(overlap.position.x-rect.position.x,rect.size.y)),
				Rect2(overlap.end.x,rect.position.y,rect.end.x-overlap.end.x,rect.size.y),
				Rect2(overlap.position.x,rect.position.y,overlap.size.x,overlap.position.y-rect.position.y),
				Rect2(overlap.position.x,overlap.end.y,overlap.size.x,rect.end.y-overlap.end.y)]:
				if part.size.x>.008 and part.size.y>.008:next.append(part)
		rects=next
	for rect:Rect2 in rects:
		var at:=rect.get_center()
		var fill:=(Art.DARK if p.wood else Art.MORTAR) if detail else (Art.WOOD if p.wood else skin)
		b.box(fill,Vector3(at.x,at.y,-THICK*.5),Vector3(rect.size.x,rect.size.y,THICK))
		if p.wood and detail:
			var n:=maxi(1,roundi(rect.size.x/.28))
			var step:=rect.size.x/n
			for i in n:
				var x:=rect.position.x+step*(i+.5)
				b.color=Color.WHITE*(.76+Art.grain(x*17.)*.35)
				b.bar(Art.WOOD,Vector3(x,rect.position.y,-.072),Vector3(x,rect.end.y,-.072),step*.565,8)
				b.box(Art.WOOD,Vector3(x,at.y,-THICK),Vector3(step*.966,rect.size.y,.038))
			b.color=Color.WHITE
	if not p.wood and detail:
		Art.dressed_face(b,Vector3(0,-.74,.026),width,top+.74,p.era,holes.map(func(h):return Rect2(h.position+Vector2(0,.74),h.size)),skin)
		b.pose=face_pose(w)*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-THICK-.02))
		Art.dressed_face(b,Vector3.ZERO,width,top,p.era,holes.map(func(h):return Rect2(-h.end.x,h.position.y,h.size.x,h.size.y)),Art.GRANITE if p.era==5 else Art.STONE,true)
		b.pose=face_pose(w)
	if not p.wood:
		Art.tower_trim(b,p.era,width,top,p.mid,holes,p.reinforced,detail)
	elif detail:Art.timber_trim(b,width,top,p.mid,holes,p.era)
	for h:Rect2 in holes:
		var door:=h.size.y>1.5
		var kind:=Art.WOOD if p.wood else Art.CAP
		for side in [-1.,1.]:
			var x:float=h.get_center().x+side*(h.size.x*.5+.086)
			b.box(kind,Vector3(x,h.get_center().y,-.158),Vector3(.171,h.size.y,.57))
			if not p.wood and detail:
				for j in (5 if door else 2):
					var dy:=h.size.y/(5 if door else 2)
					b.front_block(Art.CAP,Vector3(x,h.position.y+dy*(j+.5),.131),Vector3(.23,dy-.017,.113))
		b.box(kind,Vector3(h.get_center().x,h.end.y+.089,-.16),Vector3(h.size.x+.57,.178,.61))
		b.box(kind,Vector3(h.get_center().x,h.position.y-.039,-.16),Vector3(h.size.x+.24,.122,.74))
		if not door:continue
		# Recess the open door against the wall, away from the passage.
		var side:=1. if h.get_center().x<=0 else -1.
		if extent-absf(h.get_center().x)<.96:continue
		var hinge:float=h.get_center().x+side*(h.size.x*.5+.14)
		var leaf:float=minf(h.size.x,extent-side*hinge-.08)
		if leaf<.48:continue
		if not detail:
			b.box(Art.WOOD,Vector3(hinge+side*leaf*.5,h.get_center().y,.21),Vector3(leaf,h.size.y-.08,.092))
			continue
		for j in 6:
			b.color=Color.WHITE*(.77+Art.grain(j+1)*.32)
			b.box(Art.WOOD,Vector3(hinge+side*leaf*(j+.5)/6.,h.get_center().y,.21),Vector3(leaf/6.-.009,h.size.y-.08,.092))
		b.color=Color.WHITE
		for level in [.28,1.53]:
			b.box(Art.IRON,Vector3(hinge+side*leaf*.475,h.position.y+level,.27),Vector3(leaf*.97,.082,.048))
			for j in 4:b.box(Art.CAP,Vector3(hinge+side*leaf*(.12+j*.21),h.position.y+level,.299),Vector3(.034,.033,.02))
		# A vertical forged pull and pintles on the open leaf.
		for y:float in [.28,1.53]:
			b.bar(Art.IRON,Vector3(hinge,h.position.y+y-.127,.245),Vector3(hinge,h.position.y+y+.127,.245),.043)
		var saved:Transform3D=b.pose
		b.pose=saved*Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(hinge+side*leaf*.82,h.position.y+.91,.337))
		b.ring(Art.IRON,Vector2(.084,.084),0.,.014,10)
		b.pose=saved
	for y:float in [-.12,top-.11]:
		b.box(Art.WOOD if p.wood else Art.CAP,Vector3(0,y,-.132),Vector3(width+.1,.17,.56))
	if p.wood:
		b.box(Art.WOOD,Vector3(-extent,top*.5,-.05),Vector3(.21,top,.26))
	b.pose=Transform3D.IDENTITY

static func battlement(b,p:Dictionary,w:Dictionary,detail:=true)->void:
	var h:float=p.top
	var width:float=w.width
	b.pose=face_pose(w)
	if p.wood:
		var n:=maxi(4,roundi(width/(.26 if detail else .41)))
		for j in n:
			var x:float=width*((j+.5)/n-.5)
			Art.Timber.post(b,Vector3(x,h-.16,-.098),.82+Art.grain(x)*.122,width/n*.53,detail,true)
		b.box(Art.TIMBER_BEAM,Vector3(0,h+.29,-.16),Vector3(width,.145,.32))
		if detail:
			for j in n:
				var station:float=width*((j+.5)/n-.5)
				if p.era>=4:
					b.box(Art.IRON,Vector3(station,h+.29,.023),Vector3(.099,.139,.032))
					b.bar(Art.STEEL,Vector3(station,h+.29,.038),Vector3(station,h+.29,.086),.024)
				elif j%2==0:
					for side in [-.052,.052]:
						b.bar(Art.ROPE,Vector3(station+side,h+.18,.066),Vector3(station-side,h+.39,.066),.024,5)
		for x:float in [-width*.5+.12,width*.5-.12]:
			b.box(Art.WOOD,Vector3(x,h+1.11,-.16),Vector3(.185,2.25,.182))
			for y:float in [.82,1.86]:
				b.box(Art.ROPE,Vector3(x,h+y,-.16),Vector3(.21,.105,.208))
	elif p.era>=4:
		Art.parapet(b,width,h,-.14,p.era,detail)
		if p.era>=5 and detail:
			for side:float in [-1.,1.]:
				var x:=side*(width*.5-.21)
				b.bar(Art.IRON,Vector3(x,h+.3,-.279),Vector3(x,h+1.26,-.279),.029)
			for y in [.81,1.21]:
				b.bar(Art.STEEL,Vector3(-width*.5+.21,h+y,-.279),Vector3(width*.5-.21,h+y,-.279),.016,4)
	elif p.era==3:
		Art.parapet(b,width,h,-.14,p.era,detail)
	else:
		b.box(Art.STONE,Vector3(0,h+.302,-.16),Vector3(width+.065,.622,.389))
		b.box(Art.CAP,Vector3(0,h+.651,-.16),Vector3(width+.11,.108,.475))
	b.pose=Transform3D.IDENTITY

static func roof(b,p:Dictionary,detail:=true)->void:
	var r:float=p.r
	var y:float=p.top
	if p.wood:
		if p.era<2:Art.Timber.watch_canopy(b,Vector2.ONE*(r+.18),y+2.28,r<2.,detail)
		else:Art.hipped_roof(b,Vector2.ONE*(r+.23),y+2.26,1.49,Art.ROOF,detail)
	elif p.era<=2:
		Art.gallery(b,Vector2.ONE*(r+.16),y,1.44,Art.TILES if p.era==2 else Art.ROOF,detail)
	elif p.era>=5:
		for x:float in [-r*.72,r*.72]:
			b.box(Art.STONE,Vector3(x,y+1.12,-r*.52),Vector3(.28,2.24,r*.54))
		b.box(Art.CAP,Vector3(0,y+2.29,-r*.52),Vector3(r*1.6,.24,r*.63))

static func deck(b,p:Dictionary,h:float,detail:=true)->void:
	var surface:=h if h>0. else FLOOR_LIP
	var edge:float=p.r-.15
	var hatch:=Rect2(-p.half-.02,p.rear-p.width*.5-.045,2.*p.half+.04,p.width+.09)
	var xs:Array[float]=[-edge,hatch.position.x,hatch.end.x,edge]
	var count:=ceili(edge*2./.265) if detail else 8
	for i in range(1,count):xs.append(lerpf(-edge,edge,float(i)/count))
	xs.sort()
	for j in range(1,xs.size()):
		var x:float=(xs[j-1]+xs[j])*.5
		var width:float=xs[j]-xs[j-1]
		if width<.001:continue
		var depth:float=minf(edge,2.*p.r-p.cut-.22-maxf(absf(xs[j]),absf(xs[j-1])))
		var intervals:=[Vector2(-depth,depth)]
		if h>0. and absf(x)<hatch.end.x:intervals=[Vector2(-depth,hatch.position.y),Vector2(hatch.end.y,depth)]
		for interval:Vector2 in intervals:
			if interval.y-interval.x<.01:continue
			b.color=Color.WHITE*(.75+Art.grain(x)*.29)
			b.box(Art.BOARD if p.wood or p.era<4 else Art.WALK,Vector3(x,surface-.065,(interval.x+interval.y)*.5),Vector3(width*.98,.13,interval.y-interval.x))
	b.color=Color.WHITE
	if h==0.:return
	for z:float in [hatch.position.y-.064,hatch.end.y+.064]:
		b.box(Art.WOOD,Vector3(0,h-.134,z),Vector3(p.half*2.+.34,.173,.121))

static func stair(b,p:Dictionary,start:float,end:float)->void:
	var n:=ceili((end-start)/.203)
	var run:float=2.*p.half
	var rise:float=end-start
	var rear:float=p.rear
	var half:float=p.half
	for i in n:
		var x:float=-half+(i+.5)*run/n
		var y:float=start+(i+1)*rise/n
		b.box(Art.WOOD,Vector3(x,y-.054,rear),Vector3(run/n+.023,.108,p.width))
		b.box(Art.WOOD,Vector3(x-run/n*.5,y-.018,rear),Vector3(.048,.041,p.width+.035))
	for sign_z in [-1.,1.]:
		var z:float=rear+sign_z*(p.width*.5-.045)
		b.bar(Art.WOOD,Vector3(-half,start-.119,z),Vector3(half,end-.119,z),.074,6)
		b.bar(Art.WOOD,Vector3(-half,start+.87,z),Vector3(half,end+.87,z),.048,8)
		for j in 6:
			var at:=Vector3(lerpf(-half,half,j*.2),start+rise*j*.2,z)
			b.box(Art.WOOD,at+Vector3.UP*.377,Vector3(.072,1.011,.072))
			b.box(Art.IRON,at+Vector3.UP*.782,Vector3(.081,.043,.081))

static func bridge(root:Node3D,p:Dictionary)->void:
	var b:=Art.MeshBuilder.new()
	b.tower_paint(p.era,p.wood,p.finish,true,p.reinforced)
	for door:Dictionary in p.doors:
		var outer:Vector2=door.link.contact
		var sill:Vector2=door.center
		var inside:Vector2=door.inside
		var h:float=door.height
		if outer.distance_to(sill)>.045:
			# Short, flat threshold where an angled wall ends at a splayed jamb.
			b.box(Art.WOOD if p.wood else Art.WALK,vector((outer+sill)*.5,h-.068),
				Vector3(outer.distance_to(sill)+.16,.13,1.30),-(sill-outer).angle())
		if absf(p.mid-h)<.025:continue
		var n:=ceili(absf(p.mid-h)/.19)
		var length:=sill.distance_to(inside)
		for j in n:
			var spot:=sill.lerp(inside,(j+.5)/n)
			b.box(Art.WOOD,vector(spot,lerpf(h,p.mid,float(j)/n)-.062),
				Vector3(length/n+.015,.124,1.18),-(inside-sill).angle())
	if not b.surfaces.is_empty():
		piece(root.get_node("TowerStoreys"),"Thresholds",b.finish(Art.palette(p.era,p.finish)))

static func floor_at(p:Dictionary,local:Vector2,y:float)->Variant:
	for d:Dictionary in p.doors:
		var foot:=Geometry2D.get_closest_point_to_segment(local,d.link.contact,d.center)
		if foot.distance_to(local)<.7 and absf(y-d.height)<.4:return d.height
		var t:=Geometry2D.get_closest_point_to_segment(local,d.center,d.inside)
		if t.distance_to(local)>.57:continue
		var h:=lerpf(d.height,p.mid,t.distance_to(d.center)/d.center.distance_to(d.inside))
		if absf(h-y)<.41:return h
	var v:=local.abs()
	if maxf(v.x,v.y)>p.r or v.x+v.y>2.*p.r-p.cut:return null
	if y>p.mid-.25 and in_hatch(p,local):return null
	for level:float in [p.top,p.mid,FLOOR_LIP]:
		if absf(level-y)<.41:return level
	return null

static func blocks(p:Dictionary,local:Vector2,y:float)->bool:
	var v:=local.abs()
	if maxf(v.x,v.y)>p.r+.22:return false
	for w:Dictionary in p.walls:
		var delta:Vector2=local-w.origin
		if absf(delta.dot(w.n)+THICK*.5)>THICK*.5+.17:continue
		var x:=delta.dot(w.t)
		if absf(x)>w.width*.5+.1:continue
		var clear:=false
		for d:Dictionary in w.openings:
			if absf(y-d.height)<.35 and absf(x-d.x)<d.half-.105:clear=true
		if not clear:return true
	# Walking onto an open stairwell requires using the stairs.
	return y>p.mid-.25 and in_hatch(p,local)

static func in_hatch(p:Dictionary,local:Vector2)->bool:
	local=local.rotated(-p.rotation)
	return absf(local.x)<p.half+.02 and absf(local.y-p.rear)<p.width*.5+.045
