extends RefCounted

const Layout=preload("res://scripts/historic_city_layout.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Market=preload("res://scripts/land_market.gd")

# Longitudinal distance and lateral displacement, in units of endpoint span.
# Traced from the Rebout–Terrasse route in the Bulliot survey reproduced in
# https://www.gutenberg.org/ebooks/11744 and the bent frontage in Matthew
# Notarian's Pompeii map, https://github.com/mnotarian/Pompeii_Fountain_Map/blob/main/images/Map_detail.JPG
# These are street shapes. Plot sizes below are scaled for the game's houses.
const RIDGE:=[Vector2(0,0),Vector2(.190,.150),Vector2(.385,.234),Vector2(.563,.192),Vector2(.679,.138),Vector2(.731,.122),Vector2(.814,.064),Vector2(1,0)]
const BLOCK:=[Vector2(0,0),Vector2(.155,.033),Vector2(.311,.093),Vector2(.553,.064),Vector2(.808,.027),Vector2(1,0)]
const LOT:=Vector2(10.9,10.3)
const TILE:=Rect2(-100.,-84.,200.,168.)

static func bend(trace:Array,t:float)->float:
	for i in range(1,trace.size()):
		var end:Vector2=trace[i]
		if t<=end.x:
			var start:Vector2=trace[i-1]
			return lerpf(start.y,end.y,inverse_lerp(start.x,end.x,clampf(t,start.x,end.x)))
	return 0.

static func bearing(center:Vector2,gates:Array,seed_value:int)->float:
	var direction:=Vector2.from_angle(deg_to_rad(13.+posmod(seed_value,151)))
	var longest:=-INF
	for i in gates.size():
		var a:=Vector2(gates[i].x,gates[i].z)
		if gates.size()==1 and a.distance_to(center)>1.:return center.direction_to(a).angle()
		for j in range(i):
			var b:=Vector2(gates[j].x,gates[j].z)
			if a.distance_squared_to(b)<4.:continue
			var near:=Geometry2D.get_closest_point_to_segment(center,a,b)
			var score:=a.distance_to(b)-2.*near.distance_to(center)
			if score>longest:
				longest=score
				direction=b.direction_to(a)
	return direction.angle()

# Move an interior bend a few metres to keep both adjoining stretches on
# gentler, walkable ground. The ends and shared junctions stay connected.
static func follow_ground(a:Vector2,p:Vector2,b:Vector2,ground:Callable)->Vector2:
	if not ground.is_valid() or a.distance_squared_to(b)<1.:return p
	var side:=a.direction_to(b).orthogonal()
	var best:=p
	var best_cost:=INF
	for shift:float in [0.,4.,-4.,8.,-8.]:
		var test:=p+side*shift
		var place:Dictionary=ground.call(test)
		if not place.passable:continue
		var cost:=absf(shift)*.025
		for end:Vector2 in [a,b]:
			var near:=test.move_toward(end,8.)
			var neighbour:Dictionary=ground.call(near)
			cost+=absf(float(neighbour.height)-float(place.height))
			if not neighbour.passable:cost+=16.
		if cost<best_cost:
			best=test
			best_cost=cost
	return best

static func add_lane(lanes:Array,points:PackedVector2Array,key:String,priority:float)->void:
	var distances:=PackedFloat32Array([0.])
	for i in range(1,points.size()):
		distances.append(distances[-1]+points[i-1].distance_to(points[i]))
	if distances[-1]>=9.:
		lanes.append({"points":points,"distances":distances,"key":key,"priority":priority})

static func sample(lane:Dictionary,s:float)->Vector2:
	var points:PackedVector2Array=lane.points
	var distances:PackedFloat32Array=lane.distances
	s=clampf(s,0.,distances[-1])
	var i:=clampi(distances.bsearch(s),1,points.size()-1)
	return points[i-1].lerp(points[i],inverse_lerp(distances[i-1],distances[i],s))

# On a ridge, plots collect on both sides of the through-road and along its
# branches. A terrace can connect two neighbouring branches independently.
static func ridge_lanes(center:Vector2,axis:Vector2,bounds:Rect2,phase:int,ground:Callable)->Array:
	var side:=axis.orthogonal()
	var span:=bounds.size.x
	var middle:=bend(RIDGE,-bounds.position.x/span)
	var spine:=PackedVector2Array()
	for node:Vector2 in RIDGE:
		spine.append(center+axis*(bounds.position.x+span*node.x)+side*(node.y-middle)*span*.68)
	var traced:=spine.duplicate()
	for i in range(1,spine.size()-1):spine[i]=follow_ground(traced[i-1],traced[i],traced[i+1],ground)
	var lanes:Array=[]
	add_lane(lanes,spine,"spine",0.)
	if lanes.is_empty():return lanes
	var main:Dictionary=lanes[0]
	var length:=float(main.distances[-1])
	for bank:float in [-1.,1.]:
		var station:=10.+fposmod(phase*3.+bank*7.,17.)
		var previous:=Vector2.ZERO
		var branch:=0
		while station<length:
			var start:=sample(main,station)
			var extent:=bounds.end.y if bank>0. else bounds.position.y
			var depth:=absf(extent-(start-center).dot(side))
			var lean:=sin(branch*1.35+phase+bank)*.32
			var end:=start+(side*bank+axis*lean)*depth
			var join:=start.lerp(end,.53)+axis*(2.+sin(branch+bank)*3.)
			join=follow_ground(start,join,end,ground)
			add_lane(lanes,PackedVector2Array([start,join,end]),"spur%d_%d"%[int(bank),branch],3.)
			if branch%2==1 and previous.distance_to(join)>16.:
				add_lane(lanes,PackedVector2Array([previous,join]),"terrace%d_%d"%[int(bank),branch],8.)
			previous=join
			station+=27.+fposmod(branch*3.+phase,4.)
			branch+=1
	return lanes

static func link_gates(lanes:Array,layout:Dictionary,polygon:PackedVector2Array)->void:
	for gate:Dictionary in layout.gates:
		var opening:=Vector2(gate.x,gate.z)
		var approach:=Vector2.DOWN.rotated(-Layout.Profile.angle(gate))
		if approach.dot(layout.center-opening)<0.:approach=-approach
		var inner:=opening+approach*15.
		if not Geometry2D.is_point_in_polygon(inner,polygon):continue
		var nearest:=inner
		var distance:=INF
		for lane:Dictionary in lanes:
			var points:PackedVector2Array=lane.points
			for i in range(1,points.size()):
				var contact:=Geometry2D.get_closest_point_to_segment(inner,points[i-1],points[i])
				var d:=contact.distance_squared_to(inner)
				if d<distance and Geometry2D.is_point_in_polygon(contact,polygon):
					distance=d
					nearest=contact
		var path:=PackedVector2Array([opening,inner])
		if distance>4. and distance<1600.:path.append(nearest)
		add_lane(lanes,path,"gate%d_%d"%[roundi(opening.x),roundi(opening.y)],0.)

static func lanes_for(layout:Dictionary,polygon:PackedVector2Array,block:bool)->Array:
	var center:Vector2=layout.center
	if not Geometry2D.is_point_in_polygon(center,polygon):center=Parcels.box_of(polygon).get_center()
	var yaw:=float(layout.get("streetBearing",bearing(center,layout.gates,0)))
	var axis:=Vector2.from_angle(yaw)
	var side:=axis.orthogonal()
	var bounds:=Rect2()
	for p in polygon:
		var relative:=p-center
		bounds=bounds.expand(Vector2(relative.dot(axis),relative.dot(side)))
	# Only the junctions bend. Houses on the same stretch share a building line.
	var lanes:Array=[]
	var rows:Array=[]
	var phase:=posmod(int(layout.get("streetSeed",0)),7)
	if not block:
		lanes=ridge_lanes(center,axis,bounds,phase,layout.get("streetGround",Callable()))
		link_gates(lanes,layout,polygon)
		return lanes
	var span:=maxf(24.,bounds.size.x)
	var mid:=bend(BLOCK,-bounds.position.x/span)
	for row in range(floori(bounds.position.y/26.)-1,ceili(bounds.end.y/26.)+2):
		var points:=PackedVector2Array()
		for node:Vector2 in BLOCK:
			var station:=bounds.position.x+span*node.x
			var offset:=float(row)*26.+(node.y-mid)*span*.75
			if row!=0:
				offset+=sin(float(row*3+phase)+node.x*3.)*1.9
			points.append(center+axis*station+side*offset)
		add_lane(rows,points,"row%d"%row,0. if row==0 else 3.)
	lanes.append_array(rows)
	# Short joining alleys make blocks. Junctions on the opposite side of a
	# street can be offset, as on the archaeological plans.
	for i in range(1,rows.size()):
		var left:Dictionary=rows[i-1]
		var right:Dictionary=rows[i]
		var length:float=left.distances[-1]
		var step:=49.
		var station:=fposmod((i+phase)*21.,step)+8.
		while station<length-6.:
			var a:=sample(left,station)
			var b:=sample(right,station/length*float(right.distances[-1])+3.*sin(i+station))
			add_lane(lanes,PackedVector2Array([a,b]),"alley%d_%d"%[i,roundi(station)],9.)
			station+=step
	link_gates(lanes,layout,polygon)
	return lanes

static func street_plot(at:Vector2,inward:Vector2)->Dictionary:
	return {"type":"house","x":at.x,"z":at.y,"angle":atan2(inward.x,inward.y),"width":LOT.x,"depth":LOT.y,"streetHome":true,"plannedByCity":true,"interest":0.,"clipped":false,"yardDepth":1.8}

# Rear courts can abut an existing curtain. Their doors face a lane
# inside the town, leaving a public approach at towers and gatehouses.
static func curtain_plots(buildings:Array,polygon:PackedVector2Array)->Array:
	var lots:Array=[]
	var fort=preload("res://scripts/fortress_frontage.gd")
	if polygon.size()<3:return lots
	for wall:Dictionary in buildings:
		if wall.type not in Layout.Profile.WALLS or not fort.standing(wall) or not Layout.Profile.uses_model(wall):continue
		var point:=Vector2(wall.x,wall.z)
		var inward:=Vector2.DOWN.rotated(-Layout.Profile.angle(wall))
		var inset:=Layout.Profile.depth(wall)+LOT.y*.5+.40
		if not Geometry2D.is_point_in_polygon(point+inward*inset,polygon):inward=-inward
		var at:=point+inward*inset
		var lot:=street_plot(at,inward)
		var boundary:=Market.polygon(lot)
		if not Layout.contains_parcel(polygon,boundary) or fort.blocks_passage(boundary,buildings):continue
		var door:=at+inward*(LOT.y*.5+2.)
		var tangent:=inward.orthogonal()
		lot.streetAddress={"x":door.x,"z":door.y,"station":door.dot(tangent),"lane":"wallside/%d/%d"%[roundi(inward.angle()/.16),roundi(door.dot(inward)/5.)]}
		lots.append(lot)
	return lots

static func frontages(layout:Dictionary,reserve:Variant,polygon:PackedVector2Array,offset:Vector2)->Array:
	var bounds:=Parcels.box_of(polygon).intersection(Rect2(TILE.position+offset,TILE.size))
	if not bounds.has_area():return []
	var block:=int(layout.get("streetEra",layout.age))>=2
	var lanes:=lanes_for(layout,polygon,block)
	var ranked:Array=[]
	var walled:bool=layout.get("packedOutlines",[]).has(polygon)
	# Behind a curtain, short occupied stretches can share a path along the
	# wall. Survey this reserve after the primary streets have filled.
	var surveys:=lanes.duplicate()
	if walled:
		for inset:PackedVector2Array in Geometry2D.offset_polygon(polygon,-8.,Geometry2D.JOIN_MITER):
			if inset.size()<3:continue
			inset.append(inset[0])
			add_lane(surveys,inset,"curtain%d"%surveys.size(),100.)
	for lane:Dictionary in surveys:
		for bank:float in [-1.,1.]:
			# An alternate survey finds infill beside an existing building, while
			# the first run keeps consecutive neighbours on the same frontage.
			for infill in (4 if walled else 2):
				var station:float=5.8+posmod(hash([lane.key,bank]),30)*.1+[0.,5.7,2.85,8.55][infill]
				var index:=0
				while station<float(lane.distances[-1])-3.:
					var here:=station
					station+=LOT.x+.06
					index+=1
					var door:=sample(lane,here)
					var tangent:=sample(lane,here+2.)-sample(lane,here-2.)
					var inward:=tangent.normalized().orthogonal()*bank
					var setback:=7.35+posmod(hash([lane.key,bank]),8)*.10
					if infill>=2:setback+=1.15
					var at:=door-inward*setback
					if not bounds.has_point(at):continue
					if reserve is Dictionary and absf(at.x-reserve.x)<18. and absf(at.y-reserve.z)<17.:continue
					var lot:=street_plot(at,inward)
					if not Layout.contains_parcel(polygon,Market.polygon(lot)) or not Layout.placement_error(layout,lot).is_empty():continue
					if blocks_lane(at,float(lot.angle),lane,lanes):continue
					lot.x-=offset.x
					lot.z-=offset.y
					lot.streetAddress={"lane":lane.key,"station":here,"x":door.x-offset.x,"z":door.y-offset.y}
					ranked.append({"lot":lot,"score":at.distance_to(layout.center)*.32+lane.priority+[0.,15.,74.,81.][infill]})
	ranked.sort_custom(func(a,b):return a.score<b.score)
	return ranked.map(func(entry):return entry.lot)

static func blocks_lane(at:Vector2,yaw:float,own:Dictionary,lanes:Array)->bool:
	for lane:Dictionary in lanes:
		if is_same(lane,own):continue
		var points:PackedVector2Array=lane.points
		for i in range(1,points.size()):
			var start:=points[i-1]
			var end:=points[i]
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,start,end))>81.:continue
			var middle:Vector2=(start.lerp(end,.5)-at).rotated(yaw)
			var direction:Vector2=(end-start).rotated(yaw)
			if Layout.overlap(Vector2.ZERO,LOT*.5,middle,Vector2(direction.length()*.5,1.2),-direction.angle()):return true
	return false


# When mapped frontages fill up, households can face a path already used
# by townspeople. Fit a local street direction to eight metres of traffic
# on either side. Reject junctions whose traffic has no single clear axis.
static func worn_frontages(layout:Dictionary,nav:LocalNavigation,now:float)->Array:
	var worn:=preload("res://scripts/town_streets.gd").worn_index(nav,now,13.)
	var found:Array=[]
	var sampled:Dictionary={}
	for bucket:Vector2i in worn:
		for door:Vector2 in worn[bucket]:
			var cell:=Vector2i((door/4.).floor())
			if sampled.has(cell) or not Geometry2D.is_point_in_polygon(door,layout.inner):continue
			sampled[cell]=true
			var axis:=worn_direction(door,bucket,worn)
			if axis==Vector2.ZERO:continue
			var normal:=axis.orthogonal()
			var lane:="worn/%d_%d"%[roundi(axis.angle()/deg_to_rad(15.)),roundi(door.dot(normal)/6.)]
			for side:float in [-1.,1.]:
				var direction:=normal*side
				for setback:float in [7.6,10.]:
					var at:=door-direction*setback
					if not TILE.has_point(at) or not nav.is_site_open(at.x,at.y):continue
					var lot:=street_plot(at,direction)
					if not Layout.contains_parcel(layout.inner,Market.polygon(lot)) or not Layout.placement_error(layout,lot).is_empty():continue
					lot.streetAddress={"lane":lane,"station":door.dot(axis),"x":door.x,"z":door.y}
					found.append(lot)
	return found

static func worn_direction(door:Vector2,bucket:Vector2i,worn:Dictionary)->Vector2:
	var xx:=0.
	var xz:=0.
	var zz:=0.
	for dx in range(-1,2):
		for dz in range(-1,2):
			for p:Vector2 in worn.get(bucket+Vector2i(dx,dz),[]):
				var d:=p-door
				if d.length_squared()>64.:continue
				xx+=d.x*d.x
				xz+=d.x*d.y
				zz+=d.y*d.y
	var spread:=xx+zz
	if spread<90. or Vector2(xx-zz,2.*xz).length()<spread*.65:return Vector2.ZERO
	return Vector2.from_angle(atan2(2.*xz,xx-zz)*.5)
