extends RefCounted
## One shape for every river mouth, shared by the campaign map and the detail map.
## Sea and river are joined by a smooth minimum of two shore profiles: along the
## river its own bank, along the coast the beach. In the corner between them both
## give way together, so each bank curves outward and becomes the seashore.

const Grid=preload("res://scripts/campaign_grid.gd")
const SEA_LEVEL:=.7
const BANK_RISE:=.20 # height units per atlas unit, the usual slope of a low beach
const NEAR:=38.0 # atlas units upstream with the full shape
const FAR:=74.0
const BUCKET:=16.0

## x is the new height of the ground, y how much of this shape applies.
static func ground(base: float,distance: float,width: float,from_mouth: float) -> Vector2:
	# Close to the sea the river opens even through a dune or a low cliff.
	var lift:=8.0*(1.0-smoothstep(14.0+width*.8,40.0+width*1.4,from_mouth))
	var low:=1.0-smoothstep(2.8+lift,6.2+lift,base)
	var part:=low*(1.0-smoothstep(NEAR,FAR,from_mouth))*(1.0-smoothstep(26.0,42.0,distance-width))
	if part<=0.0:return Vector2(base,0.0)
	return Vector2(blend(base,bank(distance,width),width),part)

## The river's own cross-section: a rounded bed and a low, even bank.
static func bank(distance: float,width: float) -> float:
	if distance>=width:return SEA_LEVEL+(distance-width)*BANK_RISE
	var inside:=(width-distance)/maxf(width*.85,.01)
	return SEA_LEVEL-2.15*smoothstep(0.0,1.0,inside)-(width-distance)*.04

static func blend(shore: float,river: float,width: float) -> float:
	var reach:=clampf(1.7+width*.21,2.3,4.8)
	var overlap:=maxf(reach-absf(shore-river),0.0)/reach
	return minf(shore,river)-overlap*overlap*reach*.25

## 1 where the water is the river's, fading to 0 in the open sea.
static func fresh(origin: Vector2,axis: Vector2,width: float,point: Vector2) -> float:
	var rel:=point-origin
	var along:=rel.dot(axis);var across:=absf(rel.dot(axis.orthogonal()))
	if along>70.0 or along< -FAR:return 0.0
	var sea:=1.0-smoothstep(-6.0,30.0+width*1.7,along)
	var room:=width*1.25+6.0+maxf(0.0,along)*.55+maxf(0.0,-along)*.30
	return sea*(1.0-smoothstep(room*.62,room*1.45,across))

var parts: Dictionary={}
var outlets: Array=[]
var outlet_cells: Dictionary={}

## All mouths of the campaign map, indexed for the terrain workers. Read-only afterwards.
static func survey(cells: Array,heights: PackedFloat32Array,graph: Dictionary) -> RefCounted:
	var Rivers=load("res://scripts/world_rivers.gd")
	var found:RefCounted=load("res://scripts/river_mouth.gd").new()
	for source: Dictionary in graph.get("sources",[]):
		var target: Dictionary=Rivers.cell_at(cells,source.riverTo)
		if target.is_empty() or target.get("land",false):continue
		var id:int=Rivers.index_of(source)
		for outlet: Dictionary in Rivers.marine_outlets(cells,heights,int(source.c),int(source.r),graph,0):
			if int(outlet.id)==id:found.add(cells,heights,graph,source,outlet,Rivers);break
	for id: int in graph.get("springs",{}):
		var spring:Dictionary=graph.springs[id]
		for outlet: Dictionary in Rivers.marine_outlets(cells,heights,int(spring.riverTo.c),int(spring.riverTo.r),graph,0):
			if int(outlet.id)==-1-id:found.add(cells,heights,graph,spring,outlet,Rivers,[cells[id]]);break
	return found

func add(cells: Array,heights: PackedFloat32Array,graph: Dictionary,source: Dictionary,outlet: Dictionary,Rivers: Variant,joined: Array=[]) -> void:
	outlets.append(outlet)
	var reaches: Array=[source]+joined;var last: Array=[source]
	for step in (2 if joined.is_empty() else 0):
		var next: Array=[]
		for cell in last:next.append_array(graph.incoming.get(Rivers.index_of(cell),[]))
		reaches.append_array(next);last=next
	for cell: Dictionary in reaches:
		var points: Array=Rivers.sample(cells,heights,cell,graph,12)
		for i in range(1,points.size()):
			var a: Dictionary=points[i-1];var b: Dictionary=points[i]
			var start:=Vector2(a.x,a.z);var end:=Vector2(b.x,b.z)
			if minf(start.distance_to(outlet.origin),end.distance_to(outlet.origin))>FAR:continue
			var part:=[start,end-start,1.0/maxf(.0000001,start.distance_squared_to(end)),float(a.width),float(b.width),outlet.origin]
			var pad:=maxf(a.width,b.width)+42.0
			for r in range(floori((minf(start.y,end.y)-pad)/BUCKET),floori((maxf(start.y,end.y)+pad)/BUCKET)+1):
				for c in range(floori((minf(start.x,end.x)-pad)/BUCKET),floori((maxf(start.x,end.x)+pad)/BUCKET)+1):
					var key:=Vector2i(c,r)
					if not parts.has(key):parts[key]=[]
					parts[key].append(part)
	var span:=70.0+float(outlet.width)*2.0
	var lo:Vector2=outlet.origin-Vector2.ONE*span;var hi:Vector2=outlet.origin+Vector2.ONE*span
	for r in range(floori(lo.y/BUCKET),floori(hi.y/BUCKET)+1):
		for c in range(floori(lo.x/BUCKET),floori(hi.x/BUCKET)+1):
			var key:=Vector2i(c,r)
			if not outlet_cells.has(key):outlet_cells[key]=[]
			outlet_cells[key].append(outlet)

func shape(x: float,z: float,base: float) -> float:
	if base>=14.2:return base
	var near:Array=parts.get(Vector2i(floori(x/BUCKET),floori(z/BUCKET)),[])
	if near.is_empty():return base
	var point:=Vector2(x,z);var best:=INF;var width:=0.0;var origin:=point
	for part in near:
		var t:=clampf((point-part[0]).dot(part[1])*part[2],0.0,1.0)
		var w:=lerpf(part[3],part[4],t);var gap:=point.distance_to(part[0]+part[1]*t)-w
		if gap<best:best=gap;width=w;origin=part[5]
	var made:=ground(base,maxf(0.0,best+width),width,point.distance_to(origin))
	return lerpf(base,made.x,made.y)

func freshness(x: float,z: float) -> float:
	return water(x,z).x

## x: share of river water in the sea at this point, yz: the direction it runs.
func water(x: float,z: float) -> Vector3:
	var most:=0.0;var point:=Vector2(x,z);var run:=Vector2.ZERO
	var key:=Vector2i(floori(x/BUCKET),floori(z/BUCKET))
	for outlet in outlet_cells.get(key,[]):
		var share:=fresh(outlet.origin,outlet.axis,outlet.width,point)
		most=maxf(most,share);run+=outlet.axis*share
	# A river may bend just before the sea: its own bed stays fresh all the way.
	for part in parts.get(key,[]):
		var t:=clampf((point-part[0]).dot(part[1])*part[2],0.0,1.0)
		var gap:=point.distance_to(part[0]+part[1]*t)-lerpf(part[3],part[4],t)
		var course:=(1.0-smoothstep(1.0,9.0,gap))*smoothstep(2.0,18.0,point.distance_to(part[5]))
		if course<=0.0:continue
		most=maxf(most,course)
		var along:Vector2=part[1].normalized()
		run+=along*(course*(-1.0 if along.dot(run)<0.0 else 1.0))
	return Vector3(most,run.x,run.y) if most>0.0 else Vector3.ZERO

func touches(x: float,z: float) -> bool:
	return parts.has(Vector2i(floori(x/BUCKET),floori(z/BUCKET)))

## The carved water at a point of the river's course: 1 where the sea surface shows.
func open_water(x: float,z: float,base: float) -> float:
	return 1.0-smoothstep(-.9,.45,shape(x,z,base))

## Distance along the current: negative towards the river, also where it bends.
static func upstream(rel: Vector2,axis: Vector2,width: float) -> float:
	var along:=rel.dot(axis);var aside:=maxf(0.0,absf(rel.dot(axis.orthogonal()))-width*.8)
	return along-aside if along>0.0 else -Vector2(along,aside).length()

## How much of the river strip is still drawn at this point of its course: the
## overlay ends inside the mouth, where the sea surface takes over.
func strip(x: float,z: float,from:=-30.0,to:=-2.0) -> float:
	var left:=1.0;var point:=Vector2(x,z)
	for outlet in outlet_cells.get(Vector2i(floori(x/BUCKET),floori(z/BUCKET)),[]):
		var rel:Vector2=point-outlet.origin
		left=minf(left,1.0-smoothstep(from,to,upstream(rel,outlet.axis,outlet.width)))
	return left
