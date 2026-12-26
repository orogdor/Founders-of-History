extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Layout=preload("res://scripts/landform_layout.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const CELL:=float(Grid.TILE)/Terrain.SUBDIVISIONS
var belts:=preload("res://scripts/escarpment_belts.gd").new()
var buckets:Dictionary={}
var rims:Dictionary={}
var terraces:Dictionary={}
var river_sources:Dictionary={}
var revision:=0

func bucket(p:Vector2) -> Vector2i:
	return Vector2i(((p-Vector2(Grid.ORIGIN_X,Grid.ORIGIN_Z))/CELL).floor())

# Only a sufficiently high exposed rock face is impassable. Valley/river
# corridors remain open; the gentle shoulder behind a cliff is walkable.
func blocks(p:Vector2)->bool:
	var key:=bucket(p)
	return rims.has(key) and blocks_in_bucket(p,key)

func blocks_in_bucket(p:Vector2,key:Vector2i)->bool:
	for spans:Array in [buckets.get(key,[]),terraces.get(key,[])]:
		for span:Dictionary in spans:
			var delta:=p-Vector2(span.a);var t:float=delta.cross(span.front)*span.inv_det
			if t<.015 or t>.985:continue
			var d:float=Vector2(span.axis).cross(delta)*span.inv_det
			var width:float=span.width
			var h:=lerpf(span.h0,span.h1,t)
			if (span.headwater or span.bank!=null) and d>width*.62 and d<width*1.14 and h>=2.:
				if span.bank==null or (p-Vector2(span.bank)).dot(span.front)<0.0:return true
			if absf(d)<=width*.55 and h>=1.2 and belts.clearance(p)>3.:return true
	return false

func paint_navigation(mask:PackedByteArray,x:int,z:int,w:int,h:int,center:Vector2)->void:
	var low:=bucket(center+Vector2(x/4.5,z/3.9));var high:=bucket(center+Vector2((x+w)/4.5,(z+h)/3.9));var nearby:=false
	for j in range(low.y,high.y+1):
		for i in range(low.x,high.x+1):
			if rims.has(Vector2i(i,j)):nearby=true;break
	if not nearby:return
	# X bucket boundaries are independent of Z. On mixed land/cliff tiles
	# scan only cell runs covered by a cliff rim, not the entire nav grid.
	var runs:Array[Vector3i]=[]
	var start:=0
	var column:=bucket(center+Vector2(x/4.5,0)).x
	for i in range(1,w):
		var next:=bucket(center+Vector2((x+i)/4.5,0)).x
		if next==column:continue
		runs.append(Vector3i(start,i,column))
		start=i;column=next
	runs.append(Vector3i(start,w,column))
	for j in h:
		Aside.breathe()
		var altitude:float=(z+j)/3.9
		var row:=bucket(center+Vector2(0,altitude)).y
		for run:Vector3i in runs:
			var key:=Vector2i(run.z,row)
			if not rims.has(key):continue
			for i in range(run.x,run.y):
				var k:=j*w+i
				if mask[k]!=0 and blocks_in_bucket(center+Vector2((x+i)/4.5,altitude),key):mask[k]=0

func rebuild(host:Node) -> void:
	revision+=1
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
				index_cascade(item)

	# Small maps with no naturally steep source get a saved valley spring.
	# Its terrain is owned by the same continuous shoulder as any other fall.
	for site:Dictionary in host.game.get("fantasySites",[]):
		if site.get("kind")!="waterfall" or not site.has("spring") or not site.has("level"):continue
		river_sources[Vector2i(site.c,site.r)]=true
		index_cascade({"at":Vector2(site.spring.x,site.spring.z),"yaw":float(site.get("yaw",0.)),
			"size":Layout.VALLEY_SPRING_SIZE,"variant":0,"spring":true,"side_feed":true})

# A waterfall is a cut in an upper bench, not a wall perched on the
# valley floor. Spans are placed just behind its rock face. The wider
# inland fan provides the ground beneath the spring and both shoulders.
func index_cascade(item:Dictionary) -> void:
	var front:=Vector2(sin(item.yaw),cos(item.yaw))
	var tangent:=front.orthogonal()
	var previous:=Vector2.ZERO
	var previous_h:=0.
	# At an actual headwater the first sampled river reach used to run
	# underneath its own spring. Only there can the upper bench close over
	# the bed. A side fall must never fill an established through-stream.
	var side_feed:bool=item.get("side_feed",false)
	var headwater:bool=item.get("spring",false) and not side_feed
	# A persisted valley spring feeds a side bank, sometimes of a very
	# wide lake arm. Ground its lip only on the landward half-plane; do
	# not suppress the main river's protected opening like at a true head.
	var bank:Variant=Vector2(item.at) if side_feed else null
	for i in 19:
		var x:=lerpf(-3.55,3.8,float(i)/18.)
		var taper:=smoothstep(-3.55,-1.47,x)*smoothstep(-3.8,-1.80,-x)
		var lip:=1.00+.075*sin(x*2.7+.3*item.variant)+.024*sin(x*5.7+item.variant)
		var notch:=exp(-pow((x-.026)/.24,2.))
		var h:float=item.size.y*lip*taper*((.903-.027*notch) if headwater or side_feed else (.91-.17*notch))
		# At the stream lip, leave a narrow notch behind the visible water.
		# Broaden off-channel shoulders where rock meets the two benches.
		var setback:=.58+.095*absf(x)+.25*notch
		var point:Vector2=item.at+tangent*x*item.size.x-front*setback*item.size.z
		if i>0:
			var width:float=item.size.z*.61
			var dept:float=maxf(33.,item.size.z*(9.4 if item.get("spring",false) else 6.8))
			index_span(previous,point,front,width,previous_h,h,false,dept,headwater,bank)
		previous=point
		previous_h=h

func index_span(a:Vector2,b:Vector2,front:Vector2,width:float,h0:float,h1:float,terrain_step:=false, inland_depth:=0., headwater:=false, bank:Variant=null) -> void:
	var direction:=b-a
	var determinant:=direction.cross(front)
	if absf(determinant)<.01:return
	var depth:=maxf(maxf(23.,width*5.8),inland_depth) if not terrain_step else width*4.5
	var bounds:=Rect2(a,Vector2.ZERO).expand(b).expand(a-front*depth).expand(b-front*depth).grow(width+2.)
	if terrain_step:
		bounds=bounds.expand(a+front*depth).expand(b+front*depth)
	var span:={"a":a,"axis":direction,"front":front,"inv_det":1./determinant,
		"width":width,"depth":depth,"h0":h0,"h1":h1,"bench":inland_depth>0.,"headwater":headwater,"bank":bank}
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
	var upper_channel:=0.
	for span:Dictionary in buckets[key]:
		var delta:Vector2=p-span.a
		var t:float=delta.cross(span.front)*span.inv_det
		if t<-.001 or t>1.001:continue
		var d:float=Vector2(span.axis).cross(delta)*span.inv_det
		var w:float=span.width
		var apron:float
		if span.headwater or span.bank!=null:
			apron=smoothstep(-span.depth,-span.depth*.23,d)*(1.-smoothstep(w*.57,w*1.095,d))
			if span.bank!=null:
				var shore:float=(p-Vector2(span.bank)).dot(span.front)
				apron*=1.-smoothstep(-2.2,-.18,shore)
		elif span.bench:
			apron=smoothstep(-span.depth,-span.depth*.24,d)*(1.-smoothstep(-w*.24,w*.64,d))
		else:
			apron=smoothstep(-span.depth,-w*1.35,d)*(1.-smoothstep(w*.17,w*.70,d))
		var span_height:=lerpf(span.h0,span.h1,clampf(t,0.,1.))
		var lift_here:float=(span_height+(.55*smoothstep(0.,2.,span_height) if span.bench else .55))*apron
		if span.headwater or span.bank!=null:upper_channel=maxf(upper_channel,lift_here)
		else:height=maxf(height,lift_here)
	if height>0.:height*=smoothstep(0.,3.0,belts.clearance(p))
	return maxf(height,upper_channel)

# Preserve the two elevations already present on either side of the escarpment.
# Sample farther inland above the lip and farther downhill below the toe. The
# interval between the two seats is compressed into the face of the ground mesh.
# xy is the sampling displacement in atlas units, z selects exposed rock paint.
func terrace_sample(p:Vector2) -> Vector3:
	var key:=bucket(p)
	if not terraces.has(key) and not rims.has(key):return Vector3.ZERO
	var step:=Vector3.ZERO
	var nearest:=INF
	for span:Dictionary in terraces.get(key,[]):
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
	# Paint the cut around the cascade from the same world coordinates in
	# both meshes. Keep the landward shelf meadow/forest, not all bare rock.
	if rims.has(key):
		for span:Dictionary in buckets.get(key,[]):
			if not span.bench:continue
			var delta:=p-Vector2(span.a)
			var t:float=delta.cross(span.front)*span.inv_det
			if t<0. or t>1.:continue
			var d:float=Vector2(span.axis).cross(delta)*span.inv_det
			var width:float=span.width
			var h:=lerpf(span.h0,span.h1,t)
			var face:=smoothstep(.85,3.8,h)*smoothstep(-2.2*width,-.5*width,d)*(1.-smoothstep(.22*width,1.35*width,d))
			step.z=maxf(step.z,face*.84)
	return step
