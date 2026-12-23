extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const SIZE:=Vector2(225.,195.)

static func tile(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/SIZE.x+.5),floori(p.y/SIZE.y+.5))

static func point(p:Dictionary)->Vector2:return Vector2(p.x,p.z)
static func local_point(p:Vector2)->Dictionary:return {"x":p.x,"z":p.y}

static func endpoint(goal:Vector2,navs:Dictionary)->Variant:
	var cell:=tile(goal);var nav=navs.get(cell)
	if nav==null:return null
	var offset:=Vector2(cell)*SIZE
	var near:Variant=nav.nearest(local_point(goal-offset))
	return point(near)+offset if near!=null else null

# Find a physically continuous lane on the shared tile edge. Test the centre
# first, then progressively finer offsets so narrow strips of land also count.
static func crossing(nav:LocalNavigation,neighbor:LocalNavigation,origin:Dictionary,direction:Vector2i,destination:Dictionary={})->Dictionary:
	Aside.breathe()
	var start:Variant=nav.nearest(origin,12)
	var goal:Variant=neighbor.nearest(destination,9) if not destination.is_empty() else null
	if start==null or (not destination.is_empty() and goal==null):return {}
	# A lane depends on the connected land on each side, not on the
	# resident's individual door. Invalidate it when either grid changes.
	nav.label_access_components()
	neighbor.label_access_components()
	var start_group:=nav.access_components[nav.index(start.x,start.z)]
	var goal_group:=neighbor.access_components[neighbor.index(goal.x,goal.z)] if goal!=null else -1
	var key:=[nav.revision,neighbor.get_instance_id(),neighbor.revision,direction,start_group,goal_group]
	if nav.district_passages.has(key):return nav.district_passages[key]
	if nav.district_passages.size()>=128:nav.district_passages.erase(nav.district_passages.keys()[0])
	var axis:=Vector2(direction);var tangent:=Vector2(-axis.y,axis.x)
	var limit:=96 if direction.x!=0 else 111
	var edge:=axis*(SIZE*.5-Vector2.ONE*1.5)
	# Inland saves store a narrower navigation rectangle than coastal saves.
	# Apply each grid's own limit before looking for a matching shoreline lane.
	var leave:=edge.clamp(Vector2(nav.min_x,nav.min_z),Vector2(nav.min_x+nav.width-1,nav.min_z+nav.height-1))
	var enter:=(-edge).clamp(Vector2(neighbor.min_x,neighbor.min_z),Vector2(neighbor.min_x+neighbor.width-1,neighbor.min_z+neighbor.height-1))
	var visited:Dictionary={}
	for stride in [16,4,1]:
		for offset in range(0,limit+1,stride):
			for signum in [1,-1]:
				var lane:int=offset*signum
				if visited.has(lane):continue
				visited[lane]=true
				var exit:Variant=nav.nearest(local_point(leave+tangent*lane),1)
				if exit==null or not nav.reachable(start,exit):continue
				var entry:Variant=neighbor.nearest(local_point(enter+tangent*lane),1)
				if entry!=null and (goal==null or neighbor.reachable(entry,goal)):
					var lane_points:={"exit":exit,"entry":entry}
					nav.district_passages[key]=lane_points
					return lane_points
	nav.district_passages[key]={}
	return {}

static func append_path(steps:Array,local:Array,offset:Vector2)->void:
	var prev:=Vector2.INF;var direction:=Vector2.INF
	for node:Dictionary in local:
		var at:=point(node)+offset
		if at==prev:continue
		var heading:=(at-prev).normalized() if prev.is_finite() else Vector2.INF
		if heading==direction and prev.is_finite():steps.pop_back()
		steps.append([at.x,at.y]);direction=heading;prev=at

# Search only the city's actual districts. A crossing needs reachable dry
# ground on both sides of the same seam. No city is duplicated by this graph.
static func route(start:Vector2,goal:Vector2,navs:Dictionary,disconnected:Dictionary={})->Array:
	Aside.breathe()
	var first:=tile(start);var last:=tile(goal)
	if not navs.has(first) or not navs.has(last):return []
	var queue:=[{"cell":first,"entry":start,"parent":-1}]
	var initial:LocalNavigation=navs[first]
	var door:Variant=initial.nearest(local_point(start-Vector2(first)*SIZE))
	if door==null:return []
	initial.label_access_components()
	var seen_start:=Vector3i(first.x,first.y,initial.access_components[initial.index(door.x,door.z)])
	var last_nav:LocalNavigation=navs[last]
	var goal_door:Variant=last_nav.nearest(local_point(goal-Vector2(last)*SIZE))
	if goal_door==null:return []
	last_nav.label_access_components()
	var seen_goal:=Vector3i(last.x,last.y,last_nav.access_components[last_nav.index(goal_door.x,goal_door.z)])
	var endpoints:=[seen_start,seen_goal]
	if disconnected.has(endpoints):return []
	var visited:Dictionary={seen_start:true}
	var index:=0
	var found:=-1
	# Survey connected land and district seams first. Only the chosen itinerary
	# needs a street-by-street path. Side branches cost no fine-grid searches.
	while index<queue.size():
		var item:Dictionary=queue[index]
		var cell:Vector2i=item.cell
		var offset:=Vector2(cell)*SIZE
		var nav:LocalNavigation=navs[cell]
		var origin:=local_point(Vector2(item.entry)-offset)
		if cell==last:
			var end:Variant=nav.nearest(local_point(goal-offset))
			var begin:Variant=nav.nearest(origin)
			if begin!=null and end!=null and nav.reachable(begin,end):
				found=index
				break
		for direction:Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var next:=cell+direction
			if not navs.has(next):continue
			var target:Dictionary=local_point(goal-Vector2(next)*SIZE) if next==last else {}
			var seam:=crossing(nav,navs[next],origin,direction,target)
			if seam.is_empty():continue
			var other:LocalNavigation=navs[next]
			var component:=other.access_components[other.index(seam.entry.x,seam.entry.z)]
			var key:=Vector3i(next.x,next.y,component)
			if visited.has(key):continue
			visited[key]=true
			queue.append({"cell":next,"entry":point(seam.entry)+Vector2(next)*SIZE,"exit":seam.exit,"parent":index})
		index+=1
	if found<0:
		if disconnected.size()>=256:disconnected.erase(disconnected.keys()[0])
		disconnected[endpoints]=true
		return []
	var chain:Array[int]=[]
	while found>=0:
		chain.append(found)
		found=int(queue[found].parent)
	chain.reverse()
	var steps:Array=[]
	for i in chain.size():
		var item:Dictionary=queue[chain[i]]
		var offset:=Vector2(item.cell)*SIZE
		var nav:LocalNavigation=navs[item.cell]
		var end:Dictionary=queue[chain[i+1]].exit if i+1<chain.size() else local_point(goal-offset)
		var segment:Variant=nav.walk_route(local_point(Vector2(item.entry)-offset),end)
		if segment==null:return []
		append_path(steps,segment,offset)
		if i+1<chain.size():
			var entry:Vector2=queue[chain[i+1]].entry
			steps.append([entry.x,entry.y])
	return steps
