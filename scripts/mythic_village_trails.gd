extends RefCounted
## Detail-only terrain survey. Coordinates are relative to the *tile*, not
## the village. Never stores nodes, navigation cells, or waypoints in a save.
const Aside=preload("res://scripts/aside.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Camp=preload("res://scripts/folk_camp.gd")
const Plan=preload("res://scripts/mythic_village_plan.gd")
const SIZE:=Vector2(225.,195.)
const STEP:=3.0
const DIRS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP,Vector2i(1,1),Vector2i(-1,1),Vector2i(-1,-1),Vector2i(1,-1)]
var tile:Vector2i
var tiles:Dictionary={}
var base:=Vector2.ZERO
var layout:Dictionary={}
var obstacles:Dictionary={}
var plots:Array=[]
var paths:Dictionary={}
var bank_kind:=""
var bank_wet:Vector2
var apron:=PackedVector2Array()
var valid:=false
var signature:=""
var edge_cache:Dictionary={}
var walk_cache:Dictionary={}
var trees:Array[Vector2]=[]
var cliff_blocks:Callable
var atlas_center:=Vector2.ZERO

## The camp itself when it was put up beside the picture, and what it was built for.
var lair:Node3D
var look:=""

func add_tile(offset:Vector2i,h:Array,v:PackedVector4Array,segments:Array) -> void:
	tiles[offset]={"h":h,"v":v,"s":segments}

func point_tile(p:Vector2) -> Vector2i:
	return Vector2i(floori(p.x/SIZE.x+.5),floori(p.y/SIZE.y+.5))

func altitude(p:Vector2) -> float:
	var k:=point_tile(p);var data:Dictionary=tiles.get(k,{})
	if data.is_empty():return -10.
	var q:=p-Vector2(k)*SIZE
	return Terrain.visual_rendered_height(data.h,data.v,q.x,q.y)

# DetailOcean uses the signed W channel for its drawn surface; the nav grid
# uses Z. A standable bank and visible water are separate conditions.
func lake_depth(p:Vector2) -> float:
	var k:=point_tile(p);var data:Dictionary=tiles.get(k,{})
	if data.is_empty():return -10.
	var q:=p-Vector2(k)*SIZE
	return -Terrain.visual_sample(data.v,q.x,q.y).w if data.v.size()==289 else -Terrain.detail_height(data.h,q.x,q.y)

func river_wet(p:Vector2,margin:=0.) -> bool:
	var k:=point_tile(p)
	if not tiles.has(k):return false
	var q:=p-Vector2(k)*SIZE
	for segment:Array in tiles[k].s:
		var a:Vector2=segment[0];var line:Vector2=segment[1]-a
		var t:=clampf((q-a).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
		var width:=lerpf(float(segment[2]),float(segment[3]),t)+margin
		if q.distance_squared_to(a+line*t)<width*width:return true
	return false

func obstacles_at(p:Vector2,r:float) -> bool:
	var key:=Vector2i((p/8.).floor())
	for z in range(key.y-1,key.y+2):
		for x in range(key.x-1,key.x+2):
			for item:Vector3 in obstacles.get(Vector2i(x,z),[]):
				if p.distance_squared_to(Vector2(item.x,item.z))<pow(item.y+r,2.):return true
	return false

func record_resources(resources:Array,offset:=Vector2.ZERO) -> void:
	for res:Dictionary in resources:
		if res.get("removed",false):continue
		var kind:=str(res.get("kind",""))
		if kind not in ["tree","stone","rock","ore","iron","copper","tin","gold","berry"]:continue
		var p:=offset+Vector2(float(res.x),float(res.z))
		var radius:=.82 if kind=="tree" else .70 if kind=="berry" else 1.5
		var k:=Vector2i((p/8.).floor())
		if not obstacles.has(k):obstacles[k]=[]
		obstacles[k].append(Vector3(p.x,radius,p.y))
		if kind=="tree":trees.append(p)

## Boulders and outcrops of the land itself, as wide as they are drawn. A camp looks for a place clear of them.
func record_rocks(items:Array,offset:=Vector2.ZERO) -> void:
	for item:Dictionary in items:
		if str(item.kind) not in ["rock","talus","outcrop"]:continue
		var at:Vector2=(Vector2(item.at)-atlas_center)*Vector2(4.5,3.9)+offset;var radius:=rock_radius(item.size)
		# Wide things are entered in every square they reach into.
		var low:=Vector2i(((at-Vector2.ONE*radius)/8.).floor());var high:=Vector2i(((at+Vector2.ONE*radius)/8.).floor())
		for z in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var k:=Vector2i(x,z)
				if not obstacles.has(k):obstacles[k]=[]
				obstacles[k].append(Vector3(at.x,radius,at.y))

static func rock_radius(size:Vector3) -> float:return maxf(size.x*4.5,size.z*3.9)*.72

## Something the villagers have put up: nobody walks through it.
func block(p:Vector2,radius:float) -> void:
	var k:=Vector2i((p/8.).floor())
	if not obstacles.has(k):obstacles[k]=[]
	var item:=Vector3(p.x,radius,p.y)
	if item in obstacles[k]:return
	obstacles[k].append(item);walk_cache.clear();edge_cache.clear()

func ground(p:Vector2,margin:=.45) -> bool:
	Aside.breathe()
	var k:=point_tile(p)
	if not tiles.has(k):return false
	if cliff_blocks.is_valid() and cliff_blocks.call(atlas_center+p/Vector2(4.5,3.9)):return false
	var q:=p-Vector2(k)*SIZE;var data:Dictionary=tiles[k]
	var depth:=lake_depth(p)
	if depth>.005 or river_wet(p,margin):return false
	if Terrain.dry_ground(data.h,data.v,q.x,q.y):return true
	# On gently shelving beaches the usual +5 cm navigation margin can end
	# several metres before even the dry foreshore. Permit ONLY the terminal
	# approach from the last normal nav point to the dry lip of this lake.
	# Nothing connects to the far bank; all other cliff/river tests still apply.
	return apron.size()==2 and depth<=-.005 and altitude(p)>=.002 and Geometry2D.get_closest_point_to_segment(p,apron[0],apron[1]).distance_squared_to(p)<=.49

func walkable(p:Vector2) -> bool:
	if not ground(p) or obstacles_at(p,.42):return false
	for rect:Dictionary in plots:
		var delta:Vector2=p-Vector2(rect.at)
		if absf(delta.dot(rect.right))<rect.half.x and absf(delta.dot(rect.front))<rect.half.y:return false
	return true

func path_clear(a:Vector2,b:Vector2) -> bool:
	var n:=maxi(1,ceili(a.distance_to(b)/1.2));var prev:=altitude(a)
	for i in range(1,n+1):
		var q:=a.lerp(b,float(i)/n)
		# Posts and kettles are thinner than a stride.
		if not walkable(q) or obstacles_at(a.lerp(b,(i-.5)/n),.42):return false
		var h:=altitude(q)
		if absf(h-prev)>.66*maxf(.15,a.distance_to(b)/n):return false
		prev=h
	return true

## A step that would end in something goes round it instead.
func step_round(here:Vector2,next:Vector2,to:Vector2) -> Vector2:
	if walkable(next) or not walkable(here):return next
	var way:=here.direction_to(to);var reach:=here.distance_to(next)
	for turn:float in [.55,-.55,1.05,-1.05,1.55,-1.55]:
		var q:=here+way.rotated(turn)*reach
		if walkable(q):return q
	return here

func footprint(p:Vector2,r:float) -> bool:
	if point_tile(p)!=Vector2i.ZERO or obstacles_at(p,r+.2):return false
	var center:=altitude(p)
	for i in 9:
		var q:=p+(Vector2.ZERO if i==8 else Vector2.from_angle(i*TAU/8.)*r)
		if point_tile(q)!=Vector2i.ZERO or not ground(q,.8) or absf(altitude(q)-center)>.42*r:return false
	return true

func plot_radius(plot:Dictionary,orc:bool) -> float:
	if plot.role=="hall":return 4.95 if orc else 4.05
	if plot.role=="home":return (3.55 if orc else 3.05)*float(plot.scale)
	return 2.0*float(plot.scale)*(1.14 if orc else 1.)

func origin_ok(p:Vector2,orc:bool) -> bool:
	if not footprint(p+Vector2(layout.fire),float(layout.seat)+.65):return false
	for plot:Dictionary in layout.plots:
		if not footprint(p+Vector2(plot.at),plot_radius(plot,orc)):return false
		if not ground(p+Vector2(plot.entry),.8) or obstacles_at(p+Vector2(plot.entry),.55):return false
	return true

func choose_origin(site:Dictionary) -> bool:
	base=Vector2(site.x,site.z)
	var first:=base;var orc:bool=site.kind=="orc"
	# Prefer a compact clearing on the existing tile; never fell a resource
	# tree to make the view work. For orcs reward an intact nearby woodland edge.
	for ring in range(0,30):
		var best:=INF;var found:=false
		for i in maxi(1,ring*6):
			var a:float=i*TAU/maxi(1,ring*6)+ring*.43
			var q:Vector2=first+Vector2.from_angle(a)*ring*6.
			if absf(q.x)>99. or absf(q.y)>86. or not origin_ok(q,orc):continue
			var score:=q.distance_to(first)
			if orc and not trees.is_empty():
				var closest:=INF
				for t:Vector2 in trees:closest=minf(closest,q.distance_to(t))
				score+=absf(closest-18.)*.65
			if score<best:found=true;best=score;base=q
		if found:return true
	# A legacy village may occupy a thin wooded strip that cannot fit the
	# undisturbed blueprint. Retain all roles by nudging individual parcels, not
	# by bulldozing the terrain or silently dropping a building.
	var tried:=0
	for ring in range(0,20):
		for i in maxi(1,ring*5):
			var q:=first+Vector2.from_angle(i*TAU/maxi(1,ring*5)+ring*.43)*ring*7.
			if absf(q.x)>99. or absf(q.y)>86. or not footprint(q+Vector2(layout.fire),float(layout.seat)+.65):continue
			tried+=1
			if fit_irregular(q,orc):base=q;return true
			if tried>=16:return false
	return false

func fit_irregular(q:Vector2,orc:bool) -> bool:
	var changed:Array=[]
	var pads:Array[Vector3]=[]
	var fire:=q+Vector2(layout.fire)
	for i in layout.plots.size():
		var item:Dictionary=layout.plots[i].duplicate()
		var original:Vector2=q+Vector2(item.at)
		var r:=plot_radius(item,orc);var found:=false
		for ring in 6:
			for n in maxi(1,ring*6):
				var at:=original+Vector2.from_angle(n*TAU/maxi(1,ring*6)+ring*.73)*ring*1.6
				if at.distance_to(fire)<float(layout.seat)+r+1.:continue
				var close:=false
				for other:Vector3 in pads:
					if at.distance_to(Vector2(other.x,other.z))<r+other.y+.7:close=true;break
				if close or not footprint(at,r):continue
				var facing:=at.direction_to(fire)
				var reach:float=Vector2(item.entry).distance_to(Vector2(item.at))
				var entry:=at+facing*reach
				if not ground(entry,.8) or obstacles_at(entry,.55):continue
				item.at=at-q;item.yaw=atan2(facing.x,facing.y);item.entry=entry-q
				pads.append(Vector3(at.x,r,at.y));changed.append(item);found=true;break
			if found:break
		if not found:return false
	layout.plots=changed;layout.hall=changed[0].entry;layout.rack=changed[1].entry
	layout.wood=changed[2].entry;layout.craft=changed[3].entry
	layout.beds=[changed[4].entry,changed[5].entry,changed[6].entry]
	return true

# Sparse deterministic A* for a detour around a house, tree, or river bend.
# Edges are sampled, not just endpoints: a grid diagonal cannot jump a stream.
func route(a:Vector2,b:Vector2,limit:=1200) -> PackedVector2Array:
	if not walkable(a) or not walkable(b):return PackedVector2Array()
	if path_clear(a,b):return PackedVector2Array([a,b])
	var first:=Vector2i((a/STEP).round());var g:={};var parent:={};var start:={}
	var heap:Array=[]
	for z in range(-1,2):
		for x in range(-1,2):
			var k:=first+Vector2i(x,z);var p:=Vector2(k)*STEP
			if not path_clear(a,p):continue
			g[k]=p.distance_to(a);start[k]=true
			heap_push(heap,[float(g[k])+p.distance_to(b),k])
	var closed:={}
	while not heap.is_empty() and closed.size()<limit:
		var k:Vector2i=heap_pop(heap)[1]
		if closed.has(k):continue
		closed[k]=true;var from:=Vector2(k)*STEP
		if from.distance_to(b)<6. and path_clear(from,b):
			var rev:=PackedVector2Array([b,from])
			while not start.has(k):
				k=parent[k];rev.append(Vector2(k)*STEP)
			rev.append(a);rev.reverse()
			var smooth:=PackedVector2Array([a]);var j:=0
			while j<rev.size()-1:
				var next:=j+1
				while next+1<rev.size() and path_clear(rev[j],rev[next+1]):next+=1
				smooth.append(rev[next]);j=next
			return smooth
		for d:Vector2i in DIRS:
			var n:=k+d
			if closed.has(n):continue
			var to:=Vector2(n)*STEP
			if not walk_cache.has(n):walk_cache[n]=walkable(to)
			if not walk_cache[n]:continue
			var dist:float=float(g[k])+from.distance_to(to)
			if dist>=float(g.get(n,INF)):continue
			var key:=Vector4i(k.x,k.y,n.x,n.y)
			if not edge_cache.has(key):edge_cache[key]=path_clear(from,to)
			if not edge_cache[key]:continue
			g[n]=dist;parent[n]=k;heap_push(heap,[dist+to.distance_to(b),n])
	return PackedVector2Array()

func heap_push(heap:Array,v:Array) -> void:
	heap.append(v);var i:=heap.size()-1
	while i>0:
		var j:=floori((i-1)/2.)
		if float(heap[j][0])<=float(v[0]):break
		heap[i]=heap[j];i=j
	heap[i]=v
func heap_pop(heap:Array) -> Array:
	var result:Array=heap[0];var last:Array=heap.pop_back()
	if heap.is_empty():return result
	var i:=0
	while 2*i+1<heap.size():
		var j:=2*i+1
		if j+1<heap.size() and float(heap[j+1][0])<float(heap[j][0]):j+=1
		if float(last[0])<=float(heap[j][0]):break
		heap[i]=heap[j];i=j
	heap[i]=last
	return result

# A low patch on the bank tile could also be open sea. Follow the contiguous
# water surface into the classified lake before labelling it fresh.
func connected_lake_surface(wet:Vector2,dir:Vector2,source_tile:Vector2i) -> bool:
	if not tiles.has(point_tile(wet)) or lake_depth(wet)<=0.:return false
	for i in 95:
		var q:=wet+dir*(float(i)*2.)
		if not tiles.has(point_tile(q)) or lake_depth(q)<=0.:break
		if point_tile(q)==source_tile:return true
	# A spit or small island may hide the lake tile down that one ray. Flood a
	# small, water-only neighbourhood instead, without hopping a dry causeway.
	var open:Array[Vector2i]=[Vector2i.ZERO];var seen:={Vector2i.ZERO:true};var head:=0
	var dirs:Array[Vector2i]=[Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
	dirs.sort_custom(func(a,b):return Vector2(a).dot(dir)>Vector2(b).dot(dir))
	while head<open.size() and head<1400:
		var k:=open[head];head+=1;var a:=wet+Vector2(k)*3.
		for d:Vector2i in dirs:
			var n:=k+d
			if seen.has(n):continue
			var to:=wet+Vector2(n)*3.
			if not tiles.has(point_tile(to)):continue
			if lake_depth(to)<=0. or lake_depth(a.lerp(to,.36))<=0. or lake_depth(a.lerp(to,.7))<=0.:continue
			seen[n]=true
			if point_tile(to)==source_tile:return true
			open.append(n)
	return false

func bank_candidates(site:Dictionary) -> Array:
	var src:Dictionary=site.get("waterSource",{})
	var candidates:Array=[]
	if src.is_empty():return candidates
	var key:=str(src.get("kind",""))
	var source_tile:=Vector2i(int(src.c),int(src.r))-tile
	var hub:=base+Vector2(layout.fire)
	if key in ["river","spring"]:
		for offset:Vector2i in tiles:
			var off:=Vector2(offset)*SIZE
			for seg:Array in tiles[offset].s:
				var a:Vector2=seg[0]+off;var b:Vector2=seg[1]+off
				if a.distance_squared_to(b)<.04:continue
				var line:=b-a;var normal:=line.normalized().orthogonal()
				var t:=clampf((hub-a).dot(line)/line.length_squared(),0.,1.)
				for f:float in [t,.18,.82]:
					if seg.size()>6 and lerpf(float(seg[5]),float(seg[6]),f)<.40:continue
					var center:=a.lerp(b,f);var w:=lerpf(float(seg[2]),float(seg[3]),f)
					for side in [-1,1]:
						var wet:Vector2=center+normal*side*maxf(0.,w-.65)
						var dry:Vector2=center+normal*side*(w+1.50)
						if not walkable(dry) or not river_wet(wet) or absf(altitude(wet)-altitude(dry))>2.6:continue
						candidates.append([dry.distance_to(hub),dry,wet,"river"])
	elif key=="lake":
		# Only an atlas-classified freshwater lake can contribute this bank.
		# Match its physical waterline, not a bucket placed in the right direction.
		var dir:=Vector2(source_tile)*SIZE-hub
		var reach:=dir.length()+70.
		for ang in [0.,-.18,.18,-.34,.34,-.53,.53,-.75,.75]:
			var v:=dir.normalized().rotated(ang);var skip_pocket:=false
			for d in range(1,ceili(reach)):
				var q:=hub+v*d
				if not tiles.has(point_tile(q)):break
				if skip_pocket:
					if lake_depth(q)<=0.:skip_pocket=false
					continue
				if lake_depth(q)>=.012:
					var before:=candidates.size()
					if (point_tile(q)==source_tile or point_tile(q)==Vector2i(int(src.bankC),int(src.bankR))-tile) and connected_lake_surface(q,v,source_tile):
						var wet:=q
						# Locate the visible edge separately from the deeper evidence sample.
						for j in range(1,17):
							var tip:=q-v*j*.20
							if lake_depth(tip)<.003:break
							wet=tip
						for j in range(1,12):
							var dry:=wet-v*j*.21
							if lake_depth(dry)>-.006 or altitude(dry)<.002 or obstacles_at(dry,.55) or river_wet(dry,.45):continue
							for back in 13:
								var firm:=dry-v*float(back)*.8
								if walkable(firm):
									candidates.append([dry.distance_to(hub),dry,wet,"lake",firm]);break
							break
					if candidates.size()>before:break
					skip_pocket=true
	candidates.sort_custom(func(a,b):return float(a[0])<float(b[0]))
	return candidates

func survey(site:Dictionary) -> void:
	layout=Plan.layout(site)
	if not choose_origin(site):return
	valid=true
	for plot:Dictionary in layout.plots:
		var at:=base+Vector2(plot.at)
		# Navigation margin is smaller than the clearance for placing the actual
		# roof. Residents may stand just outside a door under an overhanging eave.
		var ext:=Vector2(1.70,1.29)
		if plot.role in ["home","hall"]:
			ext=Camp.FOOT["%s_%s"%[site.kind,plot.role]]
		else:ext*=1.14 if site.kind=="orc" else 1.0
		ext=ext*float(plot.scale)+Vector2(.16,.16)
		var front:=Vector2(sin(plot.yaw),cos(plot.yaw))
		plots.append({"at":at,"right":Vector2(front.y,-front.x),"front":front,"half":ext})
	var fire:=base+Vector2(layout.fire)
	for i in layout.plots.size():
		var plot:Dictionary=layout.plots[i];var dest:=base+Vector2(plot.entry)
		var start:=fire+fire.direction_to(dest)*(float(layout.seat)*.77)
		var way:=route(start,dest,480)
		if way.size()>1:paths["%s%d"%[plot.role,i]]=way
	var materials:Vector2=base+Vector2(layout.wood)
	var bench:Vector2=base+Vector2(layout.craft)
	var lane:=route(materials,bench,220)
	if lane.size()>1:paths["service"]=lane
	layout.bank_valid=false
	var attempted:Array[Vector2]=[]
	for candidate:Array in bank_candidates(site):
		var target:Vector2=candidate[1]
		if attempted.any(func(p):return Vector2(p).distance_squared_to(target)<16.):continue
		attempted.append(target)
		var start:=fire+fire.direction_to(target)*(float(layout.seat)*.77)
		var way:=PackedVector2Array()
		apron=PackedVector2Array()
		if candidate.size()>4:
			var firm:Vector2=candidate[4];apron=PackedVector2Array([firm,target])
			# Commit to the normal-land route first. Only the final dry spur uses
			# the lower beach threshold; A* can never use it to bypass a river.
			way=route(start,firm)
			if not way.is_empty() and path_clear(firm,target):
				if firm.distance_squared_to(target)>.002:way.append(target)
			else:way=PackedVector2Array()
		else:way=route(start,target)
		if way.size()>1:
			layout.water=target-base
			var toward:Vector2=target.direction_to(way[-2])
			var cache:=target+toward*2.7
			for lateral:float in [1.32,-1.32,.90,-.90,0.]:
				var try_at:=cache+toward.orthogonal()*lateral
				if ground(try_at,.8) and not obstacles_at(try_at,.9):
					cache=try_at;break
			layout.cache=cache-base
			paths["bank"]=way;layout.bank_valid=true
			bank_kind=candidate[3];bank_wet=candidate[2];break
		if attempted.size()>=10:break
	if not layout.bank_valid:apron=PackedVector2Array()


# The orc ritual grove used to be a clump of identical cones. Place a few
# locally appropriate saplings on verified soil clear of doors and footways;
# these are tended village trees, not a new supply of harvestable timber.
func grove_positions() -> Array[Vector2]:
	var result:Array[Vector2]=[]
	var center:Vector2=base+Vector2(layout.grove)
	for delta:Vector2 in [Vector2(-1.5,-1.7),Vector2(.6,1.8),Vector2(1.7,-.7),Vector2(-6.0,2.1),Vector2(-3.8,5.3),Vector2(2.4,6.35)]:
		var at:=center+delta
		if point_tile(at)!=Vector2i.ZERO or not footprint(at,1.1) or not walkable(at):continue
		var clear:=true
		for plot:Dictionary in layout.plots:
			if at.distance_to(base+Vector2(plot.at))<plot_radius(plot,true)+1.4:clear=false;break
		if not clear:continue
		for route_:PackedVector2Array in paths.values():
			for i in range(1,route_.size()):
				if Geometry2D.get_closest_point_to_segment(at,route_[i-1],route_[i]).distance_to(at)<2.1:
					clear=false;break
			if not clear:break
		if clear:result.append(at-base)
	return result
