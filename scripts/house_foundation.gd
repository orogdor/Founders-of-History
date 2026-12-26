extends RefCounted
## Site-specific masonry and stairs. Vertices and walking surfaces share
## detail-map coordinates. Never modify a mesh from the house design cache.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Finish=preload("res://scripts/bronze_home_materials.gd")
const DomesticYard=preload("res://scripts/house_domestic_yard.gd")
const MAP_SIZE:=Vector2(225.,195.)
const CELL:=MAP_SIZE/preload("res://scripts/detail_terrain.gd").MESH_DIVISIONS
const Survey=preload("res://scripts/house_plan_survey.gd")
const Coverings=preload("res://scripts/heritage_materials.gd")
const Shell=preload("res://scripts/heritage_mesh.gd")
const Stones=preload("res://scripts/heritage_stones.gd")
## Masonry of retaining walls, and of the footing under houses that bring no stone of their own.
const STONEWORK:=["fieldstone","fieldstone","rubble","rubble","rubble","brick","limewash"]
const TONES:=[Color(1.,1.,1.),Color(1.,.98,.94),Color(.98,.95,.90),Color(.97,.95,.92),Color(.94,.92,.90),Color(.92,.86,.84),Color(.72,.72,.70)]
## Modelled stones on one site; the rest of a long terrace wall shows them on its map alone.
const MOST_STONES:=520
const MIN_TERRACE_ANGLE:=10.
const MIN_HILLSIDE_SHARE:=.60
const STEP:=.19
const RUN:=.31
const BIN:=3.

# Index nearby titles once per detail rebuild, independently of construction
# order. Opposing entrances share the gap and leave a passage in the middle.
const SITE_BIN:=12.
const MAX_RUN:=3.
const HALF_WIDTH:=.57

static func index_yard(index:Dictionary,center:Vector2,polygon:PackedVector2Array)->void:
	if polygon.size()<3:return
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:bounds=bounds.expand(p)
	bounds=bounds.grow(MAX_RUN*2.+1.)
	for z in range(floori(bounds.position.y/SITE_BIN),floori(bounds.end.y/SITE_BIN)+1):
		for x in range(floori(bounds.position.x/SITE_BIN),floori(bounds.end.x/SITE_BIN)+1):
			var key:=Vector2i(x,z)
			if not index.has(key):index[key]=[]
			index[key].append([center,polygon])

static func stair_room(index:Dictionary,center:Vector2,gate:Vector2,out:Vector2,half:=HALF_WIDTH)->float:
	var key:=Vector2i((gate/SITE_BIN).floor())
	if not index.has(key):return MAX_RUN
	var side:=out.orthogonal()*half
	var end:=gate+out*(MAX_RUN*2.+1.)
	var strip:=PackedVector2Array([gate-side,gate+side,end+side,end-side])
	var space:=MAX_RUN
	for row:Array in index[key]:
		if center.is_equal_approx(row[0]):continue
		for overlap in Geometry2D.intersect_polygons(strip,row[1]):
			for point in overlap:
				var gap:float=(point-gate).dot(out)
				space=minf(space,maxf(gap*.5-.5,gap*.25))
	return space

static func vertex(p:Vector2,y:float)->Vector3:
	return Vector3(p.x,y,p.y)

## `along` measures the pattern of the stones from there; without it the finish maps itself.
static func quad(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,normal:Vector3,along:=Vector3.ZERO,level:=0.)->void:
	surface.set_normal(normal)
	# Masonry shows its outer side only.
	for p in [a,b,c,a,c,d] if (b-a).cross(c-a).dot(normal)<=0. else [b,a,d,b,d,c]:
		if along!=Vector3.ZERO:surface.set_uv(Vector2(p.dot(along),(level-p.y) if absf(normal.y)<.5 else p.dot(along.cross(Vector3.UP)))*.5)
		surface.add_vertex(p)

## The outer faces of walls given as lines, in the form of heritage_shell.gd feet().
static func faces(walls:Array,areas:Array,face:float,base:String,tone:Color)->Array:
	var result:=[]
	for edge:Dictionary in walls:
		if edge.a.distance_squared_to(edge.b)<.0004:continue
		var out:=surface_at(areas,edge)
		result.append({"a":edge.a,"b":edge.b,"out":out,"face":face,"mitre":Vector2.ZERO,"base":base,"stone":tone,"shift":edge.a.x*.7+edge.a.y*.9,"gaps":[],"plain":false,"metre":1.,"on_ground":false})
	mitre(result)
	return result

## Tangent of half the turn at both ends of every wall: how much longer it is one metre out.
static func mitre(feet:Array)->void:
	for f:Dictionary in feet:
		var axis:Vector2=f.a.direction_to(f.b)
		for end in 2:
			var p:Vector2=f.a if end==0 else f.b
			for q:Dictionary in feet:
				if is_same(q,f) or minf(q.a.distance_squared_to(p),q.b.distance_squared_to(p))>.0025 or absf(q.out.dot(f.out))>.9999:continue
				f.mitre[end]=((f.out as Vector2)+(q.out as Vector2)).dot(-axis if end==0 else axis)/maxf(.2,1.+f.out.dot(q.out))

## Half the thickness of an outer wall of the later periods, with its plinth.
static func half_wall(design:Dictionary)->float:
	return .5*preload("res://scripts/envelope_profiles.gd").get_section(str(design.get("wallStyle","plaster"))).foot+.03

static func contains(floors:Array,p:Vector2)->bool:
	for polygon:PackedVector2Array in floors:
		if Geometry2D.is_point_in_polygon(p,polygon):return true
	return false

static func surface_at(floors:Array,edge:Dictionary)->Vector2:
	var along:Vector2=edge.a.direction_to(edge.b)
	var side:=along.orthogonal()
	if contains(floors,(edge.a+edge.b)*.5+side*.025):side=-side
	return side

# The same rectangle defines the visible tread and its walking surface.
static func tread(shell:Shell,walk:Array,start:Vector2,out:Vector2,depth:float,width:float,top:float,sample:Callable,tint:Color,base_:String)->void:
	var right:=out.orthogonal()
	var half:=right*width*.5
	var end:=start+out*depth
	var outline:=PackedVector2Array([start-half,start+half,end+half,end-half])
	var base:=top-STEP-.08
	for p in outline:base=minf(base,float(sample.call(p.x,p.y))-.06)
	# One worn slab a step, or a flat boulder where nobody dresses stone yet, bedded on the
	# footing or in the ground.
	var across:=vertex(right,0.)
	var thick:=top-base
	var rough:=base_=="fieldstone"
	if thick>.42:
		# A higher step rests on masonry of the same stones as the footing.
		thick=.2 if rough else .17
		var ring:=[]
		for k in 4:ring.append(outline[k].lerp((start+end)*.5,.035))
		for k in 4:
			var p:Vector2=ring[k];var q:Vector2=ring[(k+1)%4]
			var away:=(q-p).orthogonal();var out_:=vertex((away if away.dot((p+q)*.5-(start+end)*.5)>0. else -away).normalized(),0.)
			var points:=PackedVector3Array([vertex(p,base),vertex(q,base),vertex(q,top-thick+.02),vertex(p,top-thick+.02)])
			var long:=p.distance_to(q);var u:=p.x*.7+p.y*.9
			var uv:=PackedVector2Array([Vector2(u,-base),Vector2(u+long,-base),Vector2(u+long,-top+thick-.02),Vector2(u,-top+thick-.02)])
			if (points[1]-points[0]).cross(points[2]-points[0]).dot(out_)<0.:points.reverse();uv.reverse()
			shell.face(points,uv,base_,tint)
	var pose:=Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),vertex((start+end)*.5,top-thick*.5))
	var key:=roundi(start.x*7.+start.y*13.+top*31.)
	if rough:Stones.flag(shell,pose,Vector3(width*1.04,thick,depth*1.05),tint,key)
	else:Stones.slab(shell,pose,Vector3(width,thick,depth),tint,key)
	walk.append([outline,top])

# Stay flush with the retaining wall. The lowest step must meet the terrain
# at the foot of the flight, which may be higher or lower than at the gate.
static func side_flight(start:Vector2,side:Vector2,width:float,room:float,level:float,sample:Callable,areas:Array)->Dictionary:
	var flight:Dictionary={}
	var across:=side.orthogonal()*(width*.5-.015)
	for j in range(1,floori(room*10.)+1):
		var length:=j*.1
		var foot:=start+side*length
		if contains(areas,foot) or contains(areas,foot+across) or contains(areas,foot-across):break
		var drop:=level-float(sample.call(foot.x,foot.y))
		if drop<.09:break
		var count:=maxi(1,ceili(drop/STEP)-1)
		flight={"start":start,"out":side,"run":length/count,"count":count,"rise":drop/(count+1)}
		if length>=RUN*count:break
	return flight

static func plan_stairs(hit:Dictionary,out:Vector2,site:Dictionary)->Dictionary:
	var gate:Vector2=hit.point
	if site.level-float(site.sample.call(gate.x,gate.y))<.12:return {}
	var width:=minf(HALF_WIDTH*2.,stair_room(site.sites,site.center,gate,out))
	if site.street:width=minf(width,1.)
	if width<.25:return {}
	var landing:=gate+out*width*.5
	var best:Dictionary={}
	for side:Vector2 in [-out.orthogonal(),out.orthogonal()]:
		var start:=landing+side*HALF_WIDTH
		var room:=stair_room(site.sites,site.center,start,side,width*.5)
		# A round hut consists of many short chords. Use the actual floor
		# test there, instead of treating every chord as a building corner.
		if hit.edge.a.distance_to(hit.edge.b)>HALF_WIDTH*2.:
			var edge_length:=maxf(side.dot(hit.edge.a-gate),side.dot(hit.edge.b-gate))
			room=minf(room,edge_length-HALF_WIDTH)
		for other:Vector2 in site.entries:
			var along:=side.dot(other-gate)
			if along>HALF_WIDTH*2. and absf(out.dot(other-gate))<2.:room=minf(room,(along-HALF_WIDTH*2.-.1)*.5)
		var flight:=side_flight(start,side,width,room,site.level,site.sample,site.areas)
		if flight.is_empty():continue
		if best.is_empty() or flight.run>best.run:
			best=flight
			best.width=width
		if best.run>=.22:break
	return best

# The visible terrain is a grid of triangles. Between crossings of its
# horizontal, vertical and diagonal edges the ground is exactly linear.
static func edge_stations(a:Vector2,b:Vector2)->PackedFloat32Array:
	var start:=(a+MAP_SIZE*.5)/CELL
	var end:=(b+MAP_SIZE*.5)/CELL
	var stations:=PackedFloat32Array([0.,1.])
	var u:=Vector3(start.x,start.y,start.x+start.y)
	var v:=Vector3(end.x,end.y,end.x+end.y)
	for axis in 3:
		for i in range(floori(minf(u[axis],v[axis]))+1,ceili(maxf(u[axis],v[axis]))):
			stations.append((i-u[axis])/(v[axis]-u[axis]))
	stations.sort()
	return stations

# Only a sustained hillside needs a raised courtyard. Count the clipped
# area of steep faces, weighted by their uphill directions. A bank touching
# one corner, a hollow and the overall length of a plot cannot force a deck.
static func yard_needs_terrace(polygon:PackedVector2Array,sample:Callable)->bool:
	if polygon.size()<3:return false
	var area:=Survey.polygon_area(polygon)
	if area<.001:return false
	var uphill:=Vector2.ZERO
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:bounds=bounds.expand(p)
	var first:=Vector2i(((bounds.position+MAP_SIZE*.5)/CELL).floor())
	var last:=Vector2i(((bounds.end+MAP_SIZE*.5)/CELL).ceil())
	var heights:Dictionary={}
	var ground:=func(point:Vector2i)->float:
		if not heights.has(point):
			var p:=Vector2(point)*CELL-MAP_SIZE*.5
			heights[point]=float(sample.call(p.x,p.y))
		return heights[point]
	var threshold:=pow(tan(deg_to_rad(MIN_TERRACE_ANGLE)),2.)
	for z in range(first.y,last.y):
		for x in range(first.x,last.x):
			var key:=Vector2i(x,z)
			var a:=Vector2(key)*CELL-MAP_SIZE*.5
			var b:=a+Vector2(CELL.x,0.)
			var c:=a+Vector2(0.,CELL.y)
			var d:=a+CELL
			var ha:float=ground.call(key);var hb:float=ground.call(key+Vector2i.RIGHT)
			var hc:float=ground.call(key+Vector2i.DOWN);var hd:float=ground.call(key+Vector2i.ONE)
			var first_gradient:=Vector2((hb-ha)/CELL.x,(hc-ha)/CELL.y)
			var second_gradient:=Vector2((hd-hc)/CELL.x,(hd-hb)/CELL.y)
			if first_gradient.length_squared()+.0000001>=threshold:
				for patch in Geometry2D.intersect_polygons(polygon,PackedVector2Array([a,b,c])):
					uphill+=first_gradient.normalized()*Survey.polygon_area(patch)
			if second_gradient.length_squared()+.0000001>=threshold:
				for patch in Geometry2D.intersect_polygons(polygon,PackedVector2Array([d,c,b])):
					uphill+=second_gradient.normalized()*Survey.polygon_area(patch)
	return uphill.length()>=area*MIN_HILLSIDE_SHARE

static func survey(edges:Array,areas:Array,sample:Callable)->Vector2:
	var limits:=Vector2(INF,-INF)
	for edge:Dictionary in edges:
		edge.stations=edge_stations(edge.a,edge.b)
		edge.levels=PackedFloat32Array()
		for t:float in edge.stations:
			var p:Vector2=edge.a.lerp(edge.b,t)
			var h:=float(sample.call(p.x,p.y))
			edge.levels.append(h)
			limits=Vector2(minf(limits.x,h),maxf(limits.y,h))
	# A crest or hollow can be entirely inside a large courtyard.
	for area:PackedVector2Array in areas:
		var bounds:=Rect2(area[0],Vector2.ZERO)
		for p in area:bounds=bounds.expand(p)
		var first:=((bounds.position+MAP_SIZE*.5)/CELL).ceil()
		var last:=((bounds.end+MAP_SIZE*.5)/CELL).floor()
		for z in range(int(first.y),int(last.y)+1):
			for x in range(int(first.x),int(last.x)+1):
				var p:=Vector2(x,z)*CELL-MAP_SIZE*.5
				if not Geometry2D.is_point_in_polygon(p,area):continue
				var h:=float(sample.call(p.x,p.y))
				limits=Vector2(minf(limits.x,h),maxf(limits.y,h))
	return limits

static func yard_entries(design:Dictionary,locate:Callable,edges:Array)->PackedVector2Array:
	var entries:=PackedVector2Array()
	if design.get("lotGate") is Dictionary:
		entries.append(locate.call(Plan.point(design.lotGate)))
	for fence:Dictionary in design.get("fences",[]):
		if fence.kind!="gateLine":continue
		var point:Vector2=locate.call((Plan.point(fence.a)+Plan.point(fence.b))*.5)
		if not Plan.nearest_wall(point,edges,.45).is_empty():entries.append(point)
	if entries.is_empty():
		for path:Dictionary in DomesticYard.paths(design):
			if path.reaches_edge:entries.append(locate.call(path.end))
	return entries

# Placement and rendering must agree about the support outline. On a
# gentle grade the doorstep belongs to the house, not the garden gate.
static func footing(design:Dictionary,locate:Callable,yard:PackedVector2Array,terraced:bool)->Dictionary:
	var geometry:=Plan.plan_geometry(design)
	var areas:Array[PackedVector2Array]=[]
	var walls:Array=[]
	if terraced:
		areas.append(yard)
		walls=Plan.edges(yard)
	for polygon:PackedVector2Array in geometry.floors:
		var floor_poly:=PackedVector2Array()
		for p in polygon:floor_poly.append(locate.call(p))
		if floor_poly.size()<3:continue
		if terraced:
			# Edited plans may have a wing projecting beyond the yard.
			for wing in Geometry2D.clip_polygons(floor_poly,yard):
				areas.append(wing)
				walls.append_array(Plan.edges(wing))
		else:areas.append(floor_poly)
	if not terraced:
		for wall:Dictionary in geometry.walls:
			if wall.group=="outer":walls.append({"a":locate.call(wall.a),"b":locate.call(wall.b)})
	return {"walls":walls,"areas":areas}

static func access_points(design:Dictionary,locate:Callable,walls:Array,terraced:bool)->PackedVector2Array:
	var entries:=yard_entries(design,locate,walls) if terraced else PackedVector2Array()
	if entries.is_empty():
		for opening:Dictionary in design.get("openings",[]):
			if opening.type=="door" and opening.get("group","outer")=="outer":entries.append(locate.call(Plan.point(opening.point)))
	return entries

# Test a steep site before committing resources. Use the same terrace edge
# and side-flight calculation that builds the visible steps and walk mesh.
static func reachable_terrace(building:Dictionary,sample:Callable,dry:Callable,nearby:Dictionary={})->bool:
	var design:Dictionary=building.houseDesignV354
	if not design.get("yard") is Array or design.get("rooms",[]).is_empty():return false
	if building.type in ["fisher","harbor","watermill","dock","quay","breakwater","harborcrane","lighthouse"]:return false
	var center:=Vector2(building.x,building.z)
	var angle:=-float(building.get("buildingRotationV228",0.))
	var locate:=func(vertex:Vector2)->Vector2:
		return center+preload("res://scripts/building_proportions.gd").local_point(design,vertex).rotated(angle)
	var polygon:=PackedVector2Array()
	for p in design.yard:
		var at:Vector2=locate.call(Plan.point(p))
		if not dry.call(at.x,at.y):return false
		polygon.append(at)
	if polygon.size()<3:return false
	var terraced:=yard_needs_terrace(polygon,sample)
	var base:=footing(design,locate,polygon,terraced)
	var walls:Array=base.walls
	var areas:Array=base.areas
	if walls.is_empty() or areas.is_empty():return false
	var limits:=survey(walls,areas,sample)
	if limits.y-limits.x>5.:return false
	var entries:=access_points(design,locate,walls,terraced)
	if entries.is_empty():return false
	var site:={"areas":areas,"entries":entries,"level":maxf(limits.y+.035,float(sample.call(center.x,center.y))),"sample":sample,
		"sites":nearby,"center":center,"street":design.get("streetLineV1",false)}
	for door in entries:
		if not dry.call(door.x,door.y):return false
		if site.level-float(sample.call(door.x,door.y))<.12:continue
		var hit:=Plan.nearest_wall(door,walls,.45 if terraced else .28)
		if hit.is_empty():return false
		var flight:=plan_stairs(hit,surface_at(areas,hit.edge),site)
		if flight.is_empty() or flight.run<.18:return false
		var foot:Vector2=flight.start+flight.out*(flight.run*flight.count)
		if not dry.call(foot.x,foot.y):return false
	return true

## Clay daubed down over the stones that level the ground under a house without a socle.
static func clad(shell:Shell,f:Dictionary,stand:Transform3D,from:float,to:float,scale:float)->void:
	var rows:=[[-.17,.003],[-.04,.010],[.06,.010],[.17,-.030]]
	var mat:=Coverings.seam(str(f.base),str(f.skin),"foot")
	shell.group="walls"
	shell.line=Vector2(0.,Shell.packed(f.tone))
	var n:=maxi(1,ceili((to-from)/.8))
	for i in n:
		var s0:=lerpf(from,to,float(i)/n);var s1:=lerpf(from,to,float(i+1)/n)
		for r in rows.size()-1:
			var points:=PackedVector3Array();var uv:=PackedVector2Array()
			for q:Array in [[s0,rows[r]],[s1,rows[r]],[s1,rows[r+1]],[s0,rows[r+1]]]:
				points.append(stand*Vector3(q[0],q[1][0],q[1][1]))
				uv.append(Vector2(f.shift+float(q[0])*scale,-float(q[1][0])*scale))
			var out:=stand.basis.z
			if (points[1]-points[0]).cross(points[2]-points[0]).dot(out)<0.:points.reverse();uv.reverse()
			shell.face(points,uv,mat,f.stone,PackedVector3Array([out,out,out,out]))

## The footing of a house goes on below its floor to the ground beneath, in the same stones and
## flush with the wall above: no house hangs over a recessed plinth on its lower side.
static func sink(shell:Shell,feet:Array,pose:Transform3D,sample:Callable)->void:
	var size:=pose.basis.x.length()
	var rise:=pose.basis.y.length()
	var left:=MOST_STONES*3
	for f:Dictionary in feet:
		var a:=pose*Vector3(f.a.x,0.,f.a.y);var b:=pose*Vector3(f.b.x,0.,f.b.y)
		var out:=(pose.basis*Vector3(f.out.x,0.,f.out.y)).normalized()
		var axis:=(b-a).normalized()
		var face:float=f.face*size
		var from:float=-f.mitre.x*face
		var to:float=a.distance_to(b)+f.mitre.y*face
		if to-from<.02:continue
		var p:=a+axis*from+out*face;var q:=a+axis*to+out*face
		var stops:=edge_stations(Vector2(p.x,p.z),Vector2(q.x,q.z))
		var scale:float=f.metre/size
		var levels:=PackedFloat32Array();var deep:=0.
		for t:float in stops:
			var at:=p.lerp(q,t)
			levels.append(float(sample.call(at.x,at.z))-.16-a.y)
			deep=maxf(deep,-levels[-1])
		for i in stops.size()-1:
			var c:=p.lerp(q,stops[i]);var d:=p.lerp(q,stops[i+1])
			if c.distance_squared_to(d)<.000001 or minf(levels[i],levels[i+1])>-.002:continue
			var low0:=minf(levels[i],0.);var low1:=minf(levels[i+1],0.)
			var points:=PackedVector3Array([c+Vector3.UP*low0,d+Vector3.UP*low1,d,c])
			var uv:=PackedVector2Array()
			for k in 4:uv.append(Vector2(f.shift+(from+(to-from)*float(stops[i] if k in [0,3] else stops[i+1]))*scale,-[low0,low1,0.,0.][k]*f.metre/rise))
			if (points[1]-points[0]).cross(points[2]-points[0]).dot(out)<0.:points.reverse();uv.reverse()
			shell.group="footing"
			shell.face(points,uv,str(f.base),(f.stone as Color)*Color(.70,.70,.70))
		if deep>.17 and not f.plain and Stones.has(str(f.base)) and left>0:
			shell.group="stones"
			var stand:=Transform3D(Basis(axis,Vector3.UP,out),a+out*face)
			var lowest:=func(s:float)->float:return -.02 if f.on_ground else -.1001
			var tint:Color=(f.stone as Color)*Color(.72,.72,.72);tint.a=.5
			var pile:=shell.batch(Coverings.SOLID+str(f.base))
			var spans:=[[from,to]]
			if f.on_ground:
				# Nothing rises above a threshold.
				for g:Vector2 in f.gaps:
					var gap:=[g.x*size,g.y*size]
					var next:=[]
					for span:Array in spans:
						if gap[1]<=span[0] or gap[0]>=span[1]:next.append(span);continue
						if gap[0]-span[0]>.05:next.append([span[0],gap[0]])
						if span[1]-gap[1]>.05:next.append([gap[1],span[1]])
					spans=next
					left-=Stones.lay(pile,str(f.base),stand,f.shift,[gap],-deep,lowest,0.,tint)/16
				for span:Array in spans:clad(shell,f,stand,span[0],span[1],scale)
			shell.group="stones"
			left-=Stones.lay(pile,str(f.base),stand,f.shift,spans,-deep,lowest,.05 if f.on_ground else 0.,tint)/16

static func fit(model:Node3D,design:Dictionary,sample:Callable,sites:Dictionary={})->void:
	# The build preview moves the same instance between flat and sloping sites.
	var old:=model.get_node_or_null("HouseFoundation")
	if old!=null:old.free()
	model.remove_meta("foundation_walk")
	model.remove_meta("terraced_yard")
	if design.is_empty() or model.get_child_count()==0:return
	var kind:=str(design.get("id","")).get_slice("@",0)
	if kind in ["quay","breakwater","harborcrane","lighthouse","field","bridge","dock","harbor","fisher","shipyard","watermill","theater","story_circle","standing_stones","great_fountain","triumphal_arch"] or kind in preload("res://scripts/fortification_profile.gd").TYPES:return
	var raw:Node3D=model.get_child(0)
	var pose:=model.transform*raw.transform
	var origin:=Collision.origin(design)
	var locate:=func(p:Vector2)->Vector2:
		var v:Vector3=pose*vertex((p-origin)/Plan.PX_PER_M,0.)
		return Vector2(v.x,v.z)
	var yard:=PackedVector2Array()
	if design.get("yard") is Array:
		for p:Dictionary in design.yard:yard.append(locate.call(Plan.point(p)))
	var triangles:=Geometry2D.triangulate_polygon(yard) if yard.size()>=3 else PackedInt32Array()
	var terraced:=not triangles.is_empty() and yard_needs_terrace(yard,sample)
	var base:=footing(design,locate,yard,terraced)
	var areas:Array=base.areas
	var walls:Array=base.walls
	if walls.is_empty() or areas.is_empty():return
	var heights:=survey(walls,areas,sample)
	if heights.y-heights.x<.02 and absf(pose.origin.y-heights.x)<.025:return
	var age:=preload("res://scripts/house_period_styles.gd").age_of(str(design.get("id","")))
	var feet:Array=raw.get_meta("wall_feet",[]) if not terraced else []
	var level:=maxf(heights.y+.035,pose.origin.y)
	model.position.y+=level-pose.origin.y
	var walk:Array=[]
	for area in areas:walk.append([area,level+.008*pose.basis.y.length()])
	var variant:=int(model.get_meta("material_variant",0))
	var shell:=Shell.new()
	shell.foot=level
	var mesh:=ArrayMesh.new()
	if terraced:
		var skirt:=SurfaceTool.new()
		skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
		skirt.set_material(Coverings.surface(STONEWORK[age]))
		skirt.set_color(Color(TONES[age]*.78,.62))
		for edge:Dictionary in walls:
			var outward:=surface_at(areas,edge)
			var normal:=vertex(outward,0.)
			var along:=vertex(edge.a.direction_to(edge.b),0.)
			# A narrow stone coping follows the actual retaining wall, with
			# no extra draw call or obstacle across the stair landing.
			if edge.a.distance_squared_to(edge.b)>.09:
				var inset:=outward*.12
				var cap:=level+.009
				quad(skirt,vertex(edge.a,cap),vertex(edge.b,cap),vertex(edge.b-inset,cap),vertex(edge.a-inset,cap),Vector3.UP,along,level)
			for i in edge.stations.size()-1:
				var a:Vector2=edge.a.lerp(edge.b,edge.stations[i])
				var b:Vector2=edge.a.lerp(edge.b,edge.stations[i+1])
				if a.distance_squared_to(b)<.000001:continue
				quad(skirt,vertex(a,level),vertex(b,level),vertex(b,edge.levels[i+1]-.14),vertex(a,edge.levels[i]-.14),normal,along,level)
		skirt.generate_tangents()
		skirt.commit(mesh)
		var left:=MOST_STONES*3
		shell.group="stones"
		for edge:Dictionary in walls if Stones.has(STONEWORK[age]) else []:
			var deep:=0.
			for h:float in edge.levels:deep=maxf(deep,level-h)
			if deep<.12 or left<=0:continue
			var out:=vertex(surface_at(areas,edge),0.);var axis:=vertex(edge.a.direction_to(edge.b),0.)
			left-=Stones.lay(shell.batch(Coverings.SOLID+STONEWORK[age]),STONEWORK[age],Transform3D(Basis(axis,Vector3.UP,out),vertex(edge.a,level)),vertex(edge.a,0.).dot(axis),
				[[0.,edge.a.distance_to(edge.b)]],-deep-.12,func(_s:float)->float:return -.05,-.012,Color(TONES[age]*.78,.62))/16
	elif feet.is_empty():sink(shell,faces(walls,areas,half_wall(design),STONEWORK[age],TONES[age]),Transform3D(Basis.IDENTITY,Vector3.UP*level),sample)
	else:sink(shell,feet,model.transform*raw.transform,sample)
	if terraced:
		# The original yard has translucent, feathered edges. Give the
		# entire polygon an opaque cap under its paving, paths and soil.
		var deck:=SurfaceTool.new()
		deck.begin(Mesh.PRIMITIVE_TRIANGLES)
		var paving:="rubble" if design.get("wallStyle","") in ["stone","ashlar","masonry","aegeanStone","romanTravertine","medievalMasonry","limestone"] else "earth"
		var pattern:=variant+floori(pose.origin.x*3.+pose.origin.z*7.)
		deck.set_material(Finish.get_finish(paving,pattern))
		deck.set_normal(Vector3.UP)
		for i in triangles:deck.add_vertex(vertex(yard[i],level))
		deck.commit(mesh)
		model.set_meta("terraced_yard",true)
	var entries:=access_points(design,locate,walls,terraced)
	shell.group="footing"
	shell.foot=level-.48
	var own:Array=raw.get_meta("wall_feet",[])
	var stones:String=own[0].base if not own.is_empty() and not terraced else STONEWORK[age]
	var tint:Color=(own[0].stone as Color if not own.is_empty() else TONES[age])*(Color(.67,.66,.62) if stones=="fieldstone" else Color(.84,.83,.80))
	var site:={"areas":areas,"entries":entries,"level":level,"sample":sample,"sites":sites,
		"center":Vector2(model.position.x,model.position.z),"street":design.get("streetLineV1",false)}
	var built:Array[Vector2]=[]
	for door in entries:
		var hit:=Plan.nearest_wall(door,walls,.45 if terraced else .28)
		if hit.is_empty() or built.any(func(p:Vector2):return p.distance_to(hit.point)<1.14):continue
		var out:=surface_at(areas,hit.edge)
		if hit.edge.a.distance_to(hit.edge.b)<.7:
			# At the junction of two segments of a round hut, bisect the turn.
			var normals:=Vector2.ZERO
			for edge:Dictionary in walls:
				if minf(door.distance_to(edge.a),door.distance_to(edge.b))<.04:normals+=surface_at(areas,edge)
			if normals.length_squared()>.1:out=normals.normalized()
		var flight:=plan_stairs(hit,out,site)
		if flight.is_empty():continue
		# A single level stone landing opens directly onto the gate. All
		# descending treads run parallel to the wall, even in narrow alleys.
		tread(shell,walk,hit.point-out*.035,out,flight.width+.035,HALF_WIDTH*2.,level,sample,tint,stones)
		for i in flight.count:
			tread(shell,walk,flight.start+flight.out*(i*flight.run-.02),flight.out,flight.run+.02,flight.width,level-flight.rise*(i+1),sample,tint,stones)
		built.append(hit.point)
	var support:=MeshInstance3D.new()
	support.name="HouseFoundation"
	support.mesh=mesh
	model.add_child(support)
	support.transform=model.transform.affine_inverse()
	shell.install(support,1.)
	model.set_meta("foundation_walk",walk)

static func register(model:Node3D,index:Dictionary)->void:
	for row:Array in model.get_meta("foundation_walk",[]):
		var polygon:PackedVector2Array=row[0]
		var box:=Rect2(polygon[0],Vector2.ZERO)
		for p in polygon:box=box.expand(p)
		for z in range(floori(box.position.y/BIN),floori(box.end.y/BIN)+1):
			for x in range(floori(box.position.x/BIN),floori(box.end.x/BIN)+1):
				var key:=Vector2i(x,z)
				if not index.has(key):index[key]=[]
				index[key].append(row)
