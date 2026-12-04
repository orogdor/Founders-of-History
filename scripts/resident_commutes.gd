extends RefCounted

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
	var start:Variant=nav.nearest(origin,12)
	var goal:Variant=neighbor.nearest(destination,9) if not destination.is_empty() else null
	if start==null or (not destination.is_empty() and goal==null):return {}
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
				if entry!=null and (goal==null or neighbor.reachable(entry,goal)):return {"exit":exit,"entry":entry}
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
static func route(start:Vector2,goal:Vector2,navs:Dictionary)->Array:
	var first:=tile(start);var last:=tile(goal)
	if not navs.has(first) or not navs.has(last):return []
	var queue:=[{"cell":first,"entry":start,"steps":[]}]
	var visited:Dictionary={first:true}
	var i:=0
	while i<queue.size():
		var item:Dictionary=queue[i];i+=1
		var cell:Vector2i=item.cell;var offset:=Vector2(cell)*SIZE;var nav=navs[cell]
		var origin:=local_point(Vector2(item.entry)-offset)
		if cell==last:
			var final:Variant=nav.route(origin,local_point(goal-offset))
			if final!=null:
				var result:Array=item.steps.duplicate()
				append_path(result,final,offset)
				return result
		for direction:Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var next:=cell+direction
			if visited.has(next) or not navs.has(next):continue
			var target:Dictionary=local_point(goal-Vector2(next)*SIZE) if next==last else {}
			var pass_at:=crossing(nav,navs[next],origin,direction,target)
			if pass_at.is_empty():continue
			var path:Variant=nav.route(origin,pass_at.exit)
			if path==null:continue
			var steps:Array=item.steps.duplicate();append_path(steps,path,offset)
			var destination:=point(pass_at.entry)+Vector2(next)*SIZE
			steps.append([destination.x,destination.y])
			visited[next]=true;queue.append({"cell":next,"entry":destination,"steps":steps})
	return []
