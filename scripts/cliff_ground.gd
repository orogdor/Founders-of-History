extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Layout=preload("res://scripts/landform_layout.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const CELL:=float(Grid.TILE)/Terrain.SUBDIVISIONS
var belts:=preload("res://scripts/escarpment_belts.gd").new()
var buckets:Dictionary={}
var rims:Dictionary={}
var terraces:Dictionary={}
var river_sources:Dictionary={}

func bucket(p:Vector2) -> Vector2i:
	return Vector2i(((p-Vector2(Grid.ORIGIN_X,Grid.ORIGIN_Z))/CELL).floor())

# Only a sufficiently high exposed rock face is impassable. Valley/river
# corridors remain open; the gentle shoulder behind a cliff is walkable.
func blocks(p:Vector2)->bool:
	var key:=bucket(p)
	if not rims.has(key):return false
	for spans:Array in [buckets.get(key,[]),terraces.get(key,[])]:
		for span:Dictionary in spans:
			var delta:=p-Vector2(span.a);var t:float=delta.cross(span.front)*span.inv_det
			if t<.015 or t>.985:continue
			var d:float=Vector2(span.axis).cross(delta)*span.inv_det
			if absf(d)<=float(span.width)*.55 and lerpf(span.h0,span.h1,t)>=1.2 and belts.clearance(p)>3.:return true
	return false

func paint_navigation(mask:PackedByteArray,x:int,z:int,w:int,h:int,center:Vector2)->void:
	var low:=bucket(center+Vector2(x/4.5,z/3.9));var high:=bucket(center+Vector2((x+w)/4.5,(z+h)/3.9));var nearby:=false
	for j in range(low.y,high.y+1):
		for i in range(low.x,high.x+1):
			if rims.has(Vector2i(i,j)):nearby=true;break
	if not nearby:return
	for j in h:
		for i in w:
			var k:=j*w+i
			if mask[k]!=0 and blocks(center+Vector2((x+i)/4.5,(z+j)/3.9)):mask[k]=0

func rebuild(host:Node) -> void:
	buckets.clear()
	rims.clear()
	terraces.clear()
	river_sources.clear()
	belts.rebuild(host)
	for index:int in belts.sensitive_sources:
		var source:Dictionary=host.grid[index]
		river_sources[Vector2i(source.c,source.r)]=true
	var layout:=Layout.new()
	for cell:Dictionary in host.grid:
		if not cell.land:continue
		for item:Dictionary in layout.generate(host,cell.c,cell.r,true):
			if item.kind=="cascade" or item.get("setting","")=="gorge":
				river_sources[Vector2i(cell.c,cell.r)]=true
			if item.kind=="outcrop":
				index_span(item.a,item.b,item.across,item.size.x,item.crest_a,item.crest_b,item.setting in ["terrace","gorge"])
			elif item.kind=="cascade":
				var front:=Vector2(sin(item.yaw),cos(item.yaw))
				var tangent:=front.orthogonal()
				var previous:=Vector2.ZERO
				var previous_h:=0.
				for i in 13:
					var x:=lerpf(-2.9,3.35,float(i)/12.)
					var taper:=smoothstep(-2.9,-1.48,x)*smoothstep(-3.35,-1.82,-x)
					var lip:=1.03+.083*sin(x*2.7+.3*item.variant)+.029*sin(x*5.7+item.variant)
					var h:float=item.size.y*lip*taper
					# Leave a setback beneath the spring. Even the coarser
					# atlas triangles should stay behind the falling water.
					var setback:=.82+.14*absf(x)+.25*exp(-pow(x/.31,2.))
					var p:Vector2=item.at+tangent*x*item.size.x-front*setback*item.size.z
					if i>0:index_span(previous,p,front,item.size.z*.8,previous_h,h)
					previous=p
					previous_h=h

func index_span(a:Vector2,b:Vector2,front:Vector2,width:float,h0:float,h1:float,terrain_step:=false) -> void:
	var direction:=b-a
	var determinant:=direction.cross(front)
	if absf(determinant)<.01:return
	var depth:=maxf(23.,width*5.8) if not terrain_step else width*4.5
	var bounds:=Rect2(a,Vector2.ZERO).expand(b).expand(a-front*depth).expand(b-front*depth).grow(width+2.)
	if terrain_step:
		bounds=bounds.expand(a+front*depth).expand(b+front*depth)
	var span:={"a":a,"axis":direction,"front":front,"inv_det":1./determinant,
		"width":width,"depth":depth,"h0":h0,"h1":h1}
	var rim:=Rect2(a,Vector2.ZERO).expand(b).grow(width+2.)
	var first:=bucket(bounds.position)
	var last:=bucket(bounds.end)
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key:=Vector2i(x,z)
			if not buckets.has(key):buckets[key]=[]
			if terrain_step:
				if not terraces.has(key):terraces[key]=[]
				terraces[key].append(span)
			else:buckets[key].append(span)
			if rim.intersects(Rect2(Vector2(Grid.ORIGIN_X,Grid.ORIGIN_Z)+Vector2(key)*CELL,Vector2.ONE*CELL)):
				rims[key]=true

# The bedrock face points to positive d. Its landward shoulder is part of
# the terrain mesh and fades gently into the hinterland. Overlaps take max.
func lift(p:Vector2) -> float:
	var key:=bucket(p)
	if not buckets.has(key):return 0.
	var height:=0.
	for span:Dictionary in buckets[key]:
		var delta:Vector2=p-span.a
		var t:float=delta.cross(span.front)*span.inv_det
		if t<-.001 or t>1.001:continue
		var d:float=Vector2(span.axis).cross(delta)*span.inv_det
		var w:float=span.width
		var apron:=smoothstep(-span.depth,-w*1.35,d)*(1.-smoothstep(w*.17,w*.70,d))
		height=maxf(height,(lerpf(span.h0,span.h1,clampf(t,0.,1.))+.55)*apron)
	if height>0.:height*=smoothstep(0.,3.0,belts.clearance(p))
	return height

# Preserve the two elevations already present on either side of the escarpment.
# Sample farther inland above the lip and farther downhill below the toe. The
# interval between the two seats is compressed into the face of the ground mesh.
# xy is the sampling displacement in atlas units, z selects exposed rock paint.
func terrace_sample(p:Vector2) -> Vector3:
	var key:=bucket(p)
	if not terraces.has(key):return Vector3.ZERO
	var step:=Vector3.ZERO
	var nearest:=INF
	for span:Dictionary in terraces[key]:
		var delta:Vector2=p-span.a
		var t:float=delta.cross(span.front)*span.inv_det
		if t<-.00001 or t>1.00001:continue
		var d:float=Vector2(span.axis).cross(delta)*span.inv_det
		var distance:=absf(d)
		if distance>=span.depth or distance>=nearest:continue
		var strength:=smoothstep(.0,4.,lerpf(span.h0,span.h1,clampf(t,0.,1.)))
		if strength<=0.:continue
		var transition:=smoothstep(-2.,2.,d)
		var offset:float=(lerpf(-span.depth,span.depth,transition)-d)*strength
		var clearance:=maxf(0.,belts.clearance(p)-1.)
		offset=clampf(offset,-clearance,clearance)
		var shift:Vector2=span.front*offset
		var face:=strength*(1.-smoothstep(2.,6.,distance))*smoothstep(0.,3.,clearance)
		step=Vector3(shift.x,shift.y,face)
		nearest=distance
	return step
