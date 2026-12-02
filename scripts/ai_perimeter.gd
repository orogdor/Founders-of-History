extends RefCounted
## Repair an inherited perimeter around later obstacles, retaining standing walls.
const Wall=preload("res://scripts/wall_draw.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Heap=preload("res://scripts/min_priority_queue.gd")
const District=preload("res://scripts/district_context.gd")
const Terrain=preload("res://scripts/terrain_defense_plan.gd")
const NATURAL_BARRIERS=["mountain","cliff","water","river"]

static func at(p:Vector2,buildings:Array,ready:=false)->bool:
	for b:Dictionary in buildings:
		if b.get("virtual",false) or float(b.get("hp",0))<=0 or (ready and not b.get("ready",false)):continue
		if b.type in Profile.WALLS and Wall.wall_point_inside(p,b,.15):return true
		if b.type in Profile.GATES:
			var q:=Profile.local_point(p,b)
			if absf(q.x)<=Profile.span(b)*.5+.25 and absf(q.y)<=1.4:return true
		if b.type in Profile.TOWERS:
			var q:=Profile.local_point(p,b)
			if maxf(absf(q.x),absf(q.y))<=Profile.tower_radius(b):return true
	return false

static func covered(slot:Dictionary,buildings:Array,ready:=false)->bool:
	if slot.type in Profile.GATES+Profile.TOWERS:
		for b:Dictionary in buildings:
			if float(b.get("hp",0))<=0 or b.get("virtual",false) or (ready and not b.get("ready",false)):continue
			if (b.type in Profile.GATES if slot.type in Profile.GATES else b.type in Profile.TOWERS) and Vector2(b.x,b.z).distance_to(Vector2(slot.x,slot.z))<1.6:return true
		return false
	var ends:=Wall.end_points(slot)
	for i in 9:
		if not at(ends[0].lerp(ends[1],float(i)/8.),buildings,ready):return false
	return true

static func obstacle(p:Vector2,buildings:Array,pad:=3.0)->bool:
	for b:Dictionary in buildings:
		if b.get("virtual",false) or float(b.get("hp",0))<=0 or b.type in Profile.TYPES or b.type=="bridge":continue
		var size:Variant=Nav.clearance(b)
		var half:=Vector2(float(b.get("width",48))*.5,float(b.get("depth",32))*.5) if b.type=="field" else Vector2(size.rx,size.rz) if size!=null else Vector2(5,5)
		var d:=p-Vector2(b.x,b.z)
		if absf(d.x)<half.x+pad and absf(d.y)<half.y+pad:return true
	return false

static func line_clear(a:Vector2,b:Vector2,buildings:Array,passable:Callable,height:Callable)->bool:
	var n:=maxi(1,ceili(a.distance_to(b)/.7));var previous:=float(height.call(a.x,a.y)) if height.is_valid() else 0.
	for i in range(n+1):
		var p:=a.lerp(b,float(i)/n)
		if not passable.call(p.x,p.y) or obstacle(p,buildings):return false
		for item:Dictionary in buildings:
			if item.type in Profile.GATES and float(item.get("hp",0))>0:
				var q:=Profile.local_point(p,item)
				if absf(q.x)<2.1 and absf(q.y)<2.1:return false
		if height.is_valid():
			var h:=float(height.call(p.x,p.y))
			if absf(h-previous)>0.6:return false
			previous=h
	return true

static func route(a:Vector2,b:Vector2,buildings:Array,passable:Callable,height:Callable)->Array:
	if not passable.call(a.x,a.y) or not passable.call(b.x,b.y):return []
	if line_clear(a,b,buildings,passable,height):return [a,b]
	var bounds:=Rect2(a,Vector2.ZERO).expand(b).grow(38.);var step:=2.;var w:=ceili(bounds.size.x/step)+1;var h:=ceili(bounds.size.y/step)+1
	if w*h>16000:return []
	var positions:Dictionary={};var legal:Dictionary={}
	var position=func(k:int):return bounds.position+Vector2(k%w,floori(float(k)/w))*step
	var closest=func(p:Vector2):var q:=Vector2i(((p-bounds.position)/step).round());return q.y*w+q.x
	var start:int=closest.call(a);var goal:int=closest.call(b);positions[start]=a;positions[goal]=b
	var heap:=Heap.new();heap.push(0.,start);var costs:Dictionary={start:0.};var previous:Dictionary={};var visited:Dictionary={}
	while heap.size()>0 and visited.size()<16000:
		var k:=heap.pop()
		if visited.has(k):continue
		visited[k]=true
		if k==goal:
			var points:Array=[b]
			while k!=start:k=int(previous[k]);points.push_front(positions.get(k,position.call(k)))
			var reduced:Array=[points[0]];var cursor:=0
			while cursor<points.size()-1:
				var end:=points.size()-1
				while end>cursor+1 and not line_clear(points[cursor],points[end],buildings,passable,height):end-=1
				reduced.append(points[end]);cursor=end
			return reduced
		var p:Vector2=positions.get(k,position.call(k))
		for direction:Vector2i in Nav.DIRS:
			var x:=k%w+direction.x;var z:=floori(float(k)/w)+direction.y
			if x<0 or z<0 or x>=w or z>=h:continue
			var next:=z*w+x
			if visited.has(next):continue
			var q:Vector2=positions.get(next,position.call(next))
			if not legal.has(next):legal[next]=passable.call(q.x,q.y) and not obstacle(q,buildings)
			if not legal[next] or not line_clear(p,q,buildings,passable,height):continue
			var score:float=costs[k]+p.distance_to(q)*(.4 if at(q,buildings) else 1.)
			if score<float(costs.get(next,INF)):costs[next]=score;previous[next]=k;heap.push(score+q.distance_to(b)*.4,next)
	return []

static func submerged(slot:Dictionary,buildings:Array,feature:Callable)->bool:
	if not feature.is_valid() or covered(slot,buildings):return false
	var ends:=Wall.end_points(slot);var count:=maxi(1,ceili(ends[0].distance_to(ends[1])/.25))
	for i in range(count+1):
		var center:Vector2=ends[0].lerp(ends[1],float(i)/count)
		# Keep partially built records as well as standing structures. A dry
		# shoulder/ford is not a coastline and cannot replace a gate or curtain.
		if at(center,buildings):return false
		for across:float in [-1.,0.,1.]:
			var p:=center+Vector2(sin(Profile.angle(slot)),cos(Profile.angle(slot)))*across
			if str(feature.call(p.x,p.y)) not in ["water","river"]:return false
	return true

static func recover_coast(plan:Dictionary,buildings:Array,feature:Callable)->bool:
	var remove:=[]
	for slot:Dictionary in plan.get("slots",[]):
		if submerged(slot,buildings,feature):remove.append(slot)
	if remove.is_empty():return false
	var proposal:=plan.duplicate(true)
	proposal.slots=plan.slots.filter(func(slot):return slot not in remove).duplicate(true)
	# Retiring a submerged gate is allowed only if the remaining real/paid
	# geometry can enclose dry land. This preview never marks a wall completed.
	if remove.any(func(slot):return slot.type in Profile.GATES):
		var preview:=buildings.duplicate(true)
		for slot:Dictionary in proposal.slots:
			if covered(slot,buildings):continue
			var future:=slot.duplicate(true);future.hp=350.;future.ready=true;preview.append(future)
		if breach(proposal,preview,feature):
			remove=remove.filter(func(slot):return slot.type not in Profile.GATES)
			proposal.slots=plan.slots.filter(func(slot):return slot not in remove).duplicate(true)
	if remove.is_empty():return false
	if not proposal.has("naturalBarriersV176"):proposal.naturalBarriersV176=[]
	for slot:Dictionary in remove:
		var ends:=Wall.end_points(slot)
		proposal.naturalBarriersV176.append({"kind":"water","points":[Wall.as_point(ends[0]),Wall.as_point(ends[1])],"coastalRecovery":true})
		if slot.type in Profile.GATES:
			proposal.gates=proposal.get("gates",[]).filter(func(g):return Vector2(g.x,g.z).distance_to(Vector2(slot.x,slot.z))>1.6)
	proposal.gateOpenings=proposal.slots.filter(func(slot):return slot.type in Profile.GATES).size()
	proposal.coastalRetired=int(proposal.get("coastalRetired",0))+remove.size()
	plan.clear();plan.merge(proposal,true);plan.erase("surveyCursor")
	return true

static func shore_terminal(slot:Dictionary,passable:Callable,feature:Callable,height:Callable)->Dictionary:
	if slot.type not in Profile.WALLS or slot.get("coastalShoreRepair",false):return {}
	var ends:=Wall.end_points(slot);var a:Vector2=ends[0];var b:Vector2=ends[1]
	var length:=a.distance_to(b);var count:=maxi(1,ceili(length/.1));var first:=-1;var last:=-1;var wet:=false;var land_ended:=false
	for i in range(count+1):
		var p:=a.lerp(b,float(i)/count)
		if passable.call(p.x,p.y):
			if land_ended:return {} # Never cut through a wet hollow or dry ford.
			if first<0:first=i
			last=i
		else:
			if str(feature.call(p.x,p.y)) not in ["water","river"]:return {}
			wet=true
			if first>=0:land_ended=true
	if not wet or first<0 or (first>0 and last<count):return {}
	if float(last-first)/count*length<2.4:return {}
	# A short masonry toe reaches into the bank, using the same <=0.8 m end
	# tolerance as player-drawn walls. The center and full dry body stay legal.
	var start:=maxf(0.,float(first)/count*length-.35)
	var finish:=minf(length,float(last)/count*length+.35)
	if finish-start<2.4:return {}
	var result:=slot.duplicate(true);var center:=a.lerp(b,(start+finish)*.5/length)
	result.x=center.x;result.z=center.y;result.palisadeSpanV167=finish-start;result.coastalShoreRepair=true
	result.from=Wall.as_point(a.lerp(b,(start+Wall.JOINT_OVERLAP*.5)/length))
	result.to=Wall.as_point(a.lerp(b,(finish-Wall.JOINT_OVERLAP*.5)/length))
	if not Wall.terrain_error(result,passable,height).is_empty():return {}
	return result

static func repair_shore(plan:Dictionary,buildings:Array,passable:Callable,feature:Callable,height:Callable)->bool:
	var changed:=false
	for i in plan.get("slots",[]).size():
		var slot:Dictionary=plan.slots[i]
		if covered(slot,buildings):continue
		var replacement:=shore_terminal(slot,passable,feature,height)
		if replacement.is_empty():continue
		plan.slots[i]=replacement;changed=true
	return changed

static func reroute(plan:Dictionary,buildings:Array,passable:Callable,height:Callable,crosses:Callable)->bool:
	var curtains:Array=[]
	for slot:Dictionary in plan.get("slots",[]):
		if slot.type in Profile.WALLS and slot.has("from") and slot.has("to"):curtains.append(slot)
	var changed:=false;var index:=0
	while index<curtains.size():
		if covered(curtains[index],buildings):index+=1;continue
		var first:=index;var last:=index
		while last+1<curtains.size() and not covered(curtains[last+1],buildings) and Terrain.point(curtains[last].to).distance_to(Terrain.point(curtains[last+1].from))<1.:last+=1
		index=last+1
		var blocked:=false
		for i in range(first,last+1):
			# Saved coastal plans may have used the coarse campaign height while
			# navigation/rendering already placed these proposals below water.
			# Reuse the bounded inland pathfinder for these unbuilt runs too.
			if not line_clear(Terrain.point(curtains[i].from),Terrain.point(curtains[i].to),buildings,passable,height) or Profile.span(curtains[i])>8.:blocked=true
			for b:Dictionary in buildings:
				if b.type not in Profile.TYPES and float(b.get("hp",0))>0 and crosses.call(curtains[i],b,1.2):blocked=true;break
		if not blocked:continue
		var a:=Terrain.point(curtains[first].from);var b:=Terrain.point(curtains[last].to)
		# A later building can also cover an old joint. Attach farther along
		# the standing curtain; keep the superseded masonry as a harmless spur.
		while first>0 and obstacle(a,buildings) and Terrain.point(curtains[first-1].to).distance_to(a)<1.:
			first-=1;a=Terrain.point(curtains[first].from)
		while last+1<curtains.size() and obstacle(b,buildings) and Terrain.point(curtains[last+1].from).distance_to(b)<1.:
			last+=1;b=Terrain.point(curtains[last].to)
		var path:=route(a,b,buildings,passable,height)
		if path.size()<2:continue
		var replacements:=[];var valid:=true
		for j in range(1,path.size()):
			var start:Vector2=path[j-1];var end:Vector2=path[j];var length:=start.distance_to(end)
			var segment:Dictionary
			if length<3.:
				var center:=start.lerp(end,.5);segment={"segments":[{"x":center.x,"z":center.y,"from":Wall.as_point(start),"to":Wall.as_point(end),"wallAngleV175":-(end-start).angle(),"palisadeSpanV167":maxf(2.4,length+.52),"drawnWallV175":true}]}
			else:segment=Wall.plan([Wall.as_point(start),Wall.as_point(end)],"straight",128,passable)
			if segment.has("error"):valid=false;break
			for slot:Dictionary in segment.segments:
				slot.type=curtains[first].type;slot.plannedDefense=true;slot.perimeterReroute=true
				if not Wall.terrain_error(slot,passable,height).is_empty():valid=false;break
				for other:Dictionary in buildings:
					if other.type not in Profile.TYPES and float(other.get("hp",0))>0 and crosses.call(slot,other,1.2):valid=false;break
				if not valid:break
				replacements.append(slot)
		if not valid or replacements.is_empty():continue
		for i in range(first,last+1):plan.slots.erase(curtains[i])
		# Unbuilt optional towers whose former site is obstructed are removed;
		# the closed curtain is the priority and towers can be inserted later.
		for i in range(plan.slots.size()-1,-1,-1):
			var slot:Dictionary=plan.slots[i]
			if slot.type in Profile.TOWERS and not covered(slot,buildings) and obstacle(Vector2(slot.x,slot.z),buildings,5.):plan.slots.remove_at(i)
		plan.slots.append_array(replacements)
		if plan.get("outlineV176",[]).size()>=3:plan.outlineV176=splice_outline(plan.outlineV176,path)
		if not plan.has("repairRoutes"):plan.repairRoutes=[]
		plan.repairRoutes.append(path.map(func(p):return Wall.as_point(p)))
		changed=true;index=last+1
	return changed

static func splice_outline(boundary:Array,path:Array)->Array:
	var indices:=[]
	for target:Vector2 in [path.front(),path.back()]:
		var best:=-1;var distance:=INF
		for i in boundary.size():
			var p:=Geometry2D.get_closest_point_to_segment(target,Terrain.point(boundary[i]),Terrain.point(boundary[(i+1)%boundary.size()]))
			if p.distance_to(target)<distance:distance=p.distance_to(target);best=i
		indices.append(best)
	var result:Array=path.map(func(p):return Wall.as_point(p));var cursor:int=(int(indices[1])+1)%boundary.size()
	for i in boundary.size():
		result.append(boundary[cursor])
		if cursor==indices[0]:break
		cursor=(cursor+1)%boundary.size()
	return result

static func status(plan:Dictionary,buildings:Array,feature:Callable=Callable())->Dictionary:
	var missing:=0;var pending:=0;var total:=0;var natural_samples:=0;var natural_gaps:=0
	for slot:Dictionary in plan.get("slots",[]):
		if slot.type in Profile.TOWERS:continue
		total+=1
		if not covered(slot,buildings):missing+=1
		elif not covered(slot,buildings,true):pending+=1
	for barrier:Dictionary in plan.get("naturalBarriersV176",[]):
		var points:Array=barrier.get("points",[])
		for i in range(1,points.size()):
			var a:=Terrain.point(points[i-1]);var b:=Terrain.point(points[i]);var count:=maxi(1,ceili(a.distance_to(b)/.5))
			for j in count:
				natural_samples+=1;var p:=a.lerp(b,float(j)/count)
				if feature.is_valid() and str(feature.call(p.x,p.y)) not in NATURAL_BARRIERS:natural_gaps+=1
	var geometry_gaps:=1 if breach(plan,buildings,feature) else 0
	return {"closed":total>0 and missing==0 and pending==0 and natural_gaps==0 and geometry_gaps==0,"missing":missing,"pending":pending,"sections":total,"natural_samples":natural_samples,"natural_gaps":natural_gaps,"geometry_gaps":geometry_gaps}

# Test the built geometry itself: an attacker with the gates shut must not
# have an open ground route from the town core to the outside of its ring.
static func breach(plan:Dictionary,buildings:Array,feature:Callable)->bool:
	var outline:Array=plan.get("outlineV176",[])
	if outline.size()<3:return true
	var bounds:=Rect2(Terrain.point(outline[0]),Vector2.ZERO);var center:=Vector2.ZERO
	for p:Dictionary in outline:bounds=bounds.expand(Terrain.point(p));center+=Terrain.point(p)
	center/=outline.size()
	for b:Dictionary in buildings:
		if b.type=="hall" and not b.get("virtual",false):center=Vector2(b.x,b.z);break
	bounds=bounds.grow(12.);var low:=Vector2i(bounds.position.floor());var w:=ceili(bounds.end.x)-low.x+1;var h:=ceili(bounds.end.y)-low.y+1
	if w*h>250000:return true
	var blocked:=PackedByteArray();blocked.resize(w*h)
	for b:Dictionary in buildings:
		if b.type not in Profile.TYPES or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		var size:Variant=Nav.clearance(b)
		var radius:=maxf(float(size.rx),float(size.rz))+3.
		for z in range(maxi(0,floori(b.z-radius)-low.y),mini(h,ceili(b.z+radius)-low.y+1)):
			for x in range(maxi(0,floori(b.x-radius)-low.x),mini(w,ceili(b.x+radius)-low.x+1)):
				if at(Vector2(x+low.x,z+low.y),[b],true):blocked[z*w+x]=1
	var s:=Vector2i(center.round())-low
	if s.x<0 or s.y<0 or s.x>=w or s.y>=h:return true
	var queue:=PackedInt32Array([s.y*w+s.x]);var seen:=PackedByteArray();seen.resize(w*h);seen[queue[0]]=1;var cursor:=0
	while cursor<queue.size():
		var k:=queue[cursor];cursor+=1;var x:=k%w;var z:=floori(float(k)/w)
		if x==0 or z==0 or x==w-1 or z==h-1:return true
		for direction:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next:=k+direction.x+direction.y*w
			if seen[next]!=0 or blocked[next]!=0:continue
			seen[next]=1
			if feature.is_valid() and str(feature.call(float(next%w+low.x),float(floori(float(next)/w)+low.y))) in NATURAL_BARRIERS:continue
			queue.append(next)
	return false
