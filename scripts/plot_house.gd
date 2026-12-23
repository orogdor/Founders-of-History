extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Geometry = preload("res://scripts/house_plan_geometry.gd")
const Land = preload("res://scripts/house_free_lot.gd")
const Fits = preload("res://data/building_fits.json")
const COVERAGE := {"centre":Vector2(.75,.90),"residential":Vector2(.60,.80),"suburb":Vector2(.30,.50)}

# Reserve a threshold and drip line at the street and rear. In dense rows the
# lateral edges stay on the surveyor's boundary, including angled party walls.
static func shell_for(title:PackedVector2Array,zone:String,attached:bool)->PackedVector2Array:
	Aside.breathe()
	var setback:=.14 if zone=="centre" else .18 if zone=="residential" else .32
	if not attached:
		var inset:=Geometry2D.offset_polygon(title,-setback,Geometry2D.JOIN_MITER)
		return inset[0] if inset.size()==1 else PackedVector2Array()
	var shell:=title
	for i in title.size():
		var a:=title[i]
		var b:=title[(i+1)%title.size()]
		var along:=a.direction_to(b)
		if absf(along.x)<.7:continue
		var side:=along.orthogonal()*setback
		var edge:=PackedVector2Array([a-along*setback+side,b+along*setback+side,b+along*setback-side,a-along*setback-side])
		var parts:=Geometry2D.clip_polygons(shell,edge)
		if parts.size()!=1:return PackedVector2Array()
		shell=parts[0]
	return shell

# Cut a yard out of the rear of the inset title. The same polygon drives
# the room walls, floor, roof, save data and pedestrian obstacles.
static func draw(base: Dictionary, world: PackedVector2Array, at: Vector2, yaw: float, zone: String) -> Dictionary:
	Aside.breathe()
	var title:=PackedVector2Array()
	for p in world:title.append((p-at).rotated(yaw))
	var attached:=zone!="suburb" and int(base.get("periodStyle",0))>=2
	var shell:=shell_for(title,zone,attached)
	if shell.size()<3:return {}
	var box:=Land.bounds(shell)
	var area:=Land.area(title)
	if box.size.x<3. or box.size.y<4.:return {}
	var limits:Vector2=COVERAGE[zone]
	var seed_value:=posmod(hash(at.round()),997)
	var goal:=area*lerpf(limits.x,limits.y,float(seed_value%100)/100.)
	var style:=seed_value%3 if box.size.x>7. else 0
	var left:=box.position.x-1.
	var right:=box.end.x+1.
	if style>0:right=box.end.x-box.size.x*.25
	if style==2:left=box.position.x+box.size.x*.25
	var low:=box.position.y
	var high:=box.end.y-.95
	var outline:=PackedVector2Array()
	for step in 13:
		var cut:=(low+high)*.5
		var yard:=Rect2(Vector2(left,box.position.y-1.),Vector2(right-left,cut-box.position.y+1.))
		var parts:=Geometry2D.clip_polygons(shell,Land.rect_points(yard))
		if parts.size()!=1 or Land.area(parts[0])<goal:high=cut
		else:low=cut
		if parts.size()==1:outline=parts[0]
	if outline.size()<3 or Land.area(outline)/area<limits.x-.005 or Land.area(outline)/area>limits.y+.005:return {}
	var fit:Dictionary=Fits.data[base.id]
	var scale:=Vector2(fit.scale[0],fit.scale[2])/Geometry.PX_PER_M
	var offset:=Vector2(fit.offset[0],fit.offset[2])
	var origin:=Vector2(480,312)
	var encode:=func(p:Vector2):return Geometry.dict_point(origin+(p-offset)/scale)
	var points:=[]
	var front:=Vector2.ZERO
	var rear:=Vector2.ZERO
	var front_score:=-INF
	var rear_score:=INF
	for i in outline.size():
		var a:=outline[i]
		var b:=outline[(i+1)%outline.size()]
		points.append(encode.call(a))
		var mid:=a.lerp(b,.5)
		if a.distance_to(b)<1.2:continue
		if mid.y-absf(mid.x)*.5>front_score:
			front_score=mid.y-absf(mid.x)*.5
			front=mid
		if mid.y+absf(mid.x)*.25<rear_score:
			rear_score=mid.y+absf(mid.x)*.25
			rear=mid
	if not is_finite(front_score) or front.distance_to(rear)<2.:return {}
	var plan:=base.duplicate(true)
	for key in ["upper","courtRoof","romanCourtyardVariant","plot","pier"]:plan.erase(key)
	plan.modelOrigin=Geometry.dict_point(origin)
	plan.rooms=[{"type":"free","points":points}]
	var era:=clampi(int(base.get("periodStyle",0)),0,6)
	var entrance:String=["hide","timberLintel","arched","plank","double","plank","plank"][era]
	var window:String=["hole","hole","lattice","shutter","sash","sash","glazed"][era]
	plan.openings=[{"type":"door","group":"outer","style":entrance,"point":encode.call(front)},{"type":"door","group":"outer","style":"plank","point":encode.call(rear)}]
	for i in outline.size():
		var a:=outline[i]
		var b:=outline[(i+1)%outline.size()]
		if a.distance_to(b)<3.:continue
		var mid:=a.lerp(b,.30)
		if mid.distance_to(front)<1.4 or mid.distance_to(rear)<1.4:continue
		# Side walls may abut their neighbours. Light the rooms from the
		# public frontage or the private court.
		if absf(a.direction_to(b).x)<.78:continue
		plan.openings.append({"type":"window","group":"outer","style":window,"point":encode.call(mid)})
	# A covered entrance through the ground floor connects the street door
	# to the rear court even when neighbours occupy both side boundaries.
	var finder:=PolygonPathFinder.new()
	var edges:=PackedInt32Array()
	for i in outline.size():edges.append_array([i,(i+1)%outline.size()])
	finder.setup(outline,edges)
	plan.coveredPassage=[]
	for vertex in finder.find_path(front,rear):
		plan.coveredPassage.append(encode.call(vertex))
	plan.inner=[]
	plan.wallRuns=[]
	plan.wallFinishes=[]
	plan.fences=[]
	plan.yard=[]
	var passage:=PackedVector2Array()
	for p:Dictionary in plan.coveredPassage:passage.append((Geometry.point(p)-origin)*scale+offset)
	plan.items=plan.get("items",[]).filter(func(item):
		var place:Vector2=(Geometry.point(item.point)-origin)*scale+offset
		if not Geometry2D.is_point_in_polygon(place,outline):return false
		for i in range(1,passage.size()):
			if place.distance_to(Geometry2D.get_closest_point_to_segment(place,passage[i-1],passage[i]))<.75:return false
		return true)
	if str(base.id).begins_with("house@"):
		var furnished:=preload("res://scripts/building_refit.gd").furniture_fits(plan,base)
		if not furnished.is_empty():plan.items=furnished.items
		var kind:="vegBed" if zone!="centre" else "basket"
		var dims:Array=preload("res://data/house_editor_catalog.json").data.itemSizes[kind]
		var size:=Vector2(dims[0],dims[1])*scale
		for fraction in [.23,.76,.5]:
			var p:=Vector2(box.position.x+box.size.x*fraction,box.position.y+size.y*.6+.22)
			var patch:=Land.rect_points(Rect2(p-size*.5,size))
			if absf(p.x-rear.x)<size.x*.5+.85:continue
			if not Geometry2D.clip_polygons(patch,shell).is_empty() or not Geometry2D.intersect_polygons(patch,outline).is_empty():continue
			plan.items.append({"type":kind,"point":encode.call(p)})
			break
	plan.plotCoverage=Land.area(outline)/area
	plan.plotRoof=true
	plan.partyFrontage=attached
	plan.streetLineV1=true
	plan.floorArea=Land.area(outline)
	return plan

# Shops need enough contiguous working space for their period fittings.
# Outdoor industry, ovens and service yards keep their specialist plans.
static func shop(plan:Dictionary,lot:Dictionary)->Dictionary:
	Aside.breathe()
	if not Fits.data.has(plan.get("id","")) or plan.get("rooms",[]).is_empty() or plan.get("upper") is Dictionary:return {}
	var source:=preload("res://scripts/building_refit.gd")
	var rooms:=source.rooms_of(plan)
	for item:Dictionary in plan.get("items",[]):
		if not source.room_at(Geometry.point(item.point),rooms,0.) and item.type not in ["tree","bush","basket","jar","barrel","bench"]:return {}
	var title:=preload("res://scripts/land_market.gd").polygon(lot)
	var at:=Vector2(lot.x,lot.z)
	var fitted:=draw(plan,title,at,lot.angle,lot.urbanZone)
	if fitted.is_empty():return {}
	fitted.siteShape=0
	var furnished:=source.furniture_fits(fitted,plan)
	if furnished.is_empty():return {}
	var placed:=Land.fit(furnished,at,lot.angle,null,[],4.,PackedVector4Array(),0.,title)
	return placed.get("design",{})

# A stair landing must fit inside the private yard and outside the rooms.
static func upper_floor(plan:Dictionary)->Dictionary:
	Aside.breathe()
	var yard:=PackedVector2Array()
	if not plan.get("yard") is Array:return {}
	for vertex:Dictionary in plan.yard:yard.append(Geometry.point(vertex))
	if yard.size()<3 or plan.get("rooms",[]).size()!=1:return {}
	var shell:=Geometry.room_polygon(plan.rooms[0])
	var front:=Land.align_front(plan)
	for i in shell.size():
		var a:=shell[i]
		var b:=shell[(i+1)%shell.size()]
		if a.distance_to(b)<85.:continue
		var axis:=a.direction_to(b)
		var end:=(a+b)*.5
		if end.distance_to(front)<45.:continue
		var side:=axis.orthogonal()
		if Geometry2D.is_point_in_polygon(end+side,shell):side=-side
		var start:=end+side*100.
		var stair:=PackedVector2Array([end-axis*18.,start-axis*18.,start+axis*18.,end+axis*18.])
		if not Geometry2D.clip_polygons(stair,yard).is_empty() or not Geometry2D.intersect_polygons(stair,shell).is_empty():continue
		return {"rooms":plan.rooms.duplicate(true),"openings":[{"type":"door","group":"outer","style":"plank","point":Geometry.dict_point(end)}],"stairs":{"start":Geometry.dict_point(start),"end":Geometry.dict_point(end)},"items":[],"inner":[],"wallStyle":"plank","wallScale":90.,"build":"wall","plotRoof":true}
	return {}
