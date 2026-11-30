extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Geo=preload("res://scripts/world_geography.gd")
const Layout=preload("res://scripts/landform_layout.gd")
const Rivers=preload("res://scripts/world_rivers.gd")

static func tile(row:Dictionary) -> Vector2i:
	return Vector2i(int(row.c),int(row.r))

static func pos(p:Vector2i) -> Dictionary:
	return {"c":p.x,"r":p.y}

static func valid(p:Vector2i) -> bool:
	return p.x>=0 and p.x<Grid.COLS and p.y>=0 and p.y<Grid.ROWS

static func approaches(host:Node,p:Vector2i) -> Array[Vector2i]:
	var out:Array[Vector2i]=[]
	for direction:Vector2i in Grid.DIRECTIONS:
		var q:=p+direction
		if valid(q) and Geo.traversable(host.grid[q.y*Grid.COLS+q.x]):out.append(q)
	return out

static func crossing(host:Node,p:Vector2i) -> Dictionary:
	var around:=approaches(host,p)
	var best:=0.
	var result:Dictionary={}
	for a:Vector2i in around:
		for b:Vector2i in around:
			var distance:=Vector2(a-b).length()
			if distance>best:
				best=distance
				if host.grid[a.y*Grid.COLS+a.x].h>host.grid[b.y*Grid.COLS+b.x].h:
					result={"entry":pos(b),"exit":pos(a)}
				else:result={"entry":pos(a),"exit":pos(b)}
	return result

static func site(kind:String,p:Vector2i,at:Vector2) -> Dictionary:
	return {"kind":kind,"c":p.x,"r":p.y,"x":at.x,"z":at.y}

# Some small worlds have flowing rivers but no decorative cascade. Select a
# sloping bank on the sampled channel for the valley spring in that case.
static func spring_cave(host:Node,start:Vector2i,blocked:Dictionary) -> Dictionary:
	var best:=-INF
	var cave:Dictionary={}
	for source:Dictionary in host.world_river_graph.sources:
		if source.get("bridge",false) or source.get("ford",false):continue
		var channel:=Rivers.sample(host.grid,host.world_height_samples,source,host.world_river_graph)
		if channel.size()<8:continue
		var flow:=Vector2(channel[7].x-channel[5].x,channel[7].z-channel[5].z).normalized()
		var stream:=Vector2(channel[6].x,channel[6].z)
		var width:=float(channel[6].width)
		for side:float in [-1,1]:
			var front:=flow.orthogonal()*side
			var bank:=stream-front*width
			var mouth:=bank+front*2.0+front.orthogonal()*2.9
			var owner:Variant=Grid.cell_at(mouth.x,mouth.y)
			if owner==null or blocked.has(owner) or not host.grid[owner.y*Grid.COLS+owner.x].land:continue
			var bluff:=bank-front*14.0
			var rise:=Rivers.Terrain.height_at(host.world_height_samples,bluff.x,bluff.y)-Rivers.Terrain.height_at(host.world_height_samples,stream.x,stream.y)
			var score:=rise-.08*Vector2(start-owner).length()
			if score<=best:continue
			var route:=crossing(host,owner)
			if route.is_empty():continue
			cave=site("cave",owner,mouth);cave.merge(route)
			cave.yaw=atan2(front.x,front.y)
			cave.level={"x":stream.x,"z":stream.y,"width":width}
			cave.spring={"x":bank.x,"z":bank.y}
			best=score
	return cave

static func plan(host:Node) -> Array:
	var sites:Array=[]
	var blocked:Dictionary={}
	for row in host.game.get("landmarks",[]):blocked[tile(row)]=true
	for row in host.starts:blocked[tile(row)]=true
	var start:=tile(host.starts[0])
	var valley:=start
	var layout:=Layout.new()
	var best:=INF
	var cave:Dictionary={}
	for source:Dictionary in host.world_river_graph.sources:
		var p:=tile(source)
		var distance:=Vector2(p-start).length_squared()
		if distance>=best:continue
		for fall:Dictionary in layout.local_features(host,p.x,p.y,true):
			if fall.kind!="cascade":continue
			var front:=Vector2(sin(fall.yaw),cos(fall.yaw))
			var mouth:Vector2=fall.at+front*fall.size.z*.29+front.orthogonal()*fall.size.x*.37
			var owner:Variant=Grid.cell_at(mouth.x,mouth.y)
			if owner==null or blocked.has(owner) or not host.grid[owner.y*Grid.COLS+owner.x].land:continue
			var route:=crossing(host,owner)
			if route.is_empty():continue
			cave=site("cave",owner,mouth)
			cave.merge(route)
			cave.yaw=fall.yaw
			cave.level={"x":fall.stream.x,"z":fall.stream.y,"width":fall.water_width}
			valley=owner;best=distance
	if cave.is_empty():cave=spring_cave(host,start,blocked)
	if not cave.is_empty():
		valley=tile(cave)
		sites.append(cave)
		blocked[valley]=true
		blocked[tile(cave.exit)]=true
	var market:Dictionary={}
	var first_tower:Dictionary={}
	for kind:String in ["tower","tower","amber","market","mooring","bones","marsh"]:
		var anchor:=start if kind=="amber" else valley
		if kind=="mooring" and market.is_empty():continue
		if kind=="mooring":anchor=tile(market)
		if kind=="tower" and not first_tower.is_empty():anchor=tile(first_tower)
		var score:=INF
		var choice:Dictionary={}
		for i in host.grid.size():
			var cell:Dictionary=host.grid[i]
			if not cell.land:continue
			var p:=tile(cell)
			if blocked.has(p):continue
			var d:=Vector2(p-anchor).length()
			var rank:=d+Geo.noise(p.x+21,p.y-13,int(host.game.seed))*3.
			match kind:
				"tower":
					if not first_tower.is_empty() and (d<3. or d>12.):continue
					if cell.h<7 or cell.get("river",false):continue
					rank-=minf(24,cell.h)*.24
					if not first_tower.is_empty() and not cave.is_empty():
						if Vector2(p-valley).dot(Vector2(tile(first_tower)-valley))>0:rank+=9.
				"amber":
					if not Geo.traversable(cell):continue
					if d<2:continue
					rank-=float(host.moisture[i])*4.
					if cell.has("biome") and cell.biome!="forest":rank+=4.
				"market","mooring":
					if not cell.get("river",false) or not cell.get("riverTo") is Dictionary:continue
					if kind=="mooring" and d<3:continue
				"bones":
					if not Geo.traversable(cell):continue
					rank+=absf(float(cell.h)-17.)*.35
				"marsh":
					if cell.h>20. or cell.mountain:continue
					rank+=float(cell.h)*.55-float(host.moisture[i])*12.
			if rank>=score or approaches(host,p).is_empty():continue
			var center:=Grid.center(p.x,p.y)
			var candidate:=site(kind,p,center)
			if kind=="marsh":
				var route:=crossing(host,p)
				if route.is_empty():continue
				candidate.merge(route)
			if kind in ["market","mooring"]:
				var channel:=Rivers.sample(host.grid,host.world_height_samples,cell,host.world_river_graph)
				if channel.size()<3:continue
				var a:=Vector2(channel[0].x,channel[0].z)
				var flow:=Vector2(channel[2].x-a.x,channel[2].z-a.y).normalized()
				var placed:=false
				for sign_:float in [1.,-1.]:
					var bank:Vector2=a+flow.orthogonal()*sign_*(channel[0].width+4.0)
					if Grid.cell_at(bank.x,bank.y)!=p:continue
					candidate.x=bank.x;candidate.z=bank.y
					candidate.yaw=atan2(flow.x,flow.y)
					candidate["boat"]={"x":a.x,"z":a.y,"width":channel[0].width}
					placed=true;break
				if not placed:continue
			choice=candidate;score=rank
		if choice.is_empty():continue
		blocked[tile(choice)]=true
		if kind=="mooring":market["alternate"]=choice;continue
		if kind=="market":market=choice
		if kind=="tower" and first_tower.is_empty():first_tower=choice
		sites.append(choice)
	for i in sites.size():sites[i]["id"]=str(sites[i].kind)+"-"+str(i)
	return sites
