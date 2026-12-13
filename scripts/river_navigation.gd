extends RefCounted

const Reach=preload("res://scripts/river_reach.gd")
const BUCKET:=8.0
var buckets: Dictionary={}

func setup(segments: Array,_has_bridge: bool) -> void:
	buckets.clear()
	for segment in segments:
		var a_local: Vector2=segment[0];var b_local: Vector2=segment[1]
		var a:=Vector2(a_local.x/4.5,a_local.y/3.9);var b:=Vector2(b_local.x/4.5,b_local.y/3.9)
		var wa:=float(segment[2])/4.2;var wb:=float(segment[3])/4.2
		# Placement also looks for a river up to six world units from its bank.
		var radius:=maxf(wa,wb)+9.0
		var item: Array=[a,b,wa,wb,segment[4] if segment.size()>4 else {},segment[9] if segment.size()>9 else {}]
		for z in range(floori((minf(a.y,b.y)-radius)/BUCKET),floori((maxf(a.y,b.y)+radius)/BUCKET)+1):
			for x in range(floori((minf(a.x,b.x)-radius)/BUCKET),floori((maxf(a.x,b.x)+radius)/BUCKET)+1):
				var key:=Vector2i(x,z)
				if not buckets.has(key):buckets[key]=[]
				buckets[key].append(item)

func nearest(x: float,z: float) -> Dictionary:
	var p:=Vector2(x/4.5,z/3.9);var key:=Vector2i(floori(p.x/BUCKET),floori(p.y/BUCKET))
	var best:=INF;var result: Dictionary={"distance":INF,"width":0.0}
	for segment in buckets.get(key,[]):
		var a: Vector2=segment[0];var b: Vector2=segment[1];var line:=b-a
		var t:=clampf((p-a).dot(line)/maxf(line.length_squared(),0.00001),0,1)
		var distance:=p.distance_to(a+line*t);var width:=lerpf(float(segment[2]),float(segment[3]),t)
		if distance-width<best:best=distance-width;result={"distance":distance,"width":width,"point":(a+line*t)*Vector2(4.5,3.9)}
	return result

func passable(x: float,z: float) -> bool:
	var p:=Vector2(x/4.5,z/3.9);var key:=Vector2i(floori(p.x/BUCKET),floori(p.y/BUCKET))
	var closest:=INF;var closest_width:=0.0;var ford_strength:=0.0
	for segment in buckets.get(key,[]):
		var a: Vector2=segment[0];var b: Vector2=segment[1];var line:=b-a
		var t:=clampf((p-a).dot(line)/maxf(line.length_squared(),0.00001),0,1)
		var distance:=p.distance_to(a+line*t);var width:=lerpf(float(segment[2]),float(segment[3]),t)
		if distance-width<closest-closest_width:closest=distance;closest_width=width
		if distance>width+2.:continue
		if not segment[4].is_empty():ford_strength=maxf(ford_strength,passage(p,segment[4],width))
		if not segment[5].is_empty():ford_strength=maxf(ford_strength,passage(p,segment[5],width))
	return closest>=closest_width*0.97 or ford_strength>=0.75

static func passage(p:Vector2,station:Dictionary,width:float)->float:
	if not station.get("deck",false):return Reach.crossing_strength(p,station.center,station.tangent,width)
	# Use the common walkable centre of Stone/Bronze/Iron decks, and stop at
	# their actual ends. A switchback can approach the same line far upstream.
	var scale_xz:=Vector2(4.5,3.9)
	var delta:Vector2=(p-station.center)*scale_xz
	var span:Vector2=station.tangent.orthogonal()*scale_xz
	var extent:=float(station.get("extent",.85*(width*1.65+4.)))*span.length()
	var axis:=span.normalized()
	return 1. if absf(delta.cross(axis))<=2.15 and absf(delta.dot(axis))<=extent else 0.
