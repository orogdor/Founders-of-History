extends RefCounted
## Survey coordinates in fitted metres. +Z points towards the street.
## A single number denotes an inscribed ring diameter, otherwise x,z,width,depth.
## A range is a roofed space. The open part of the title is never counted twice.
const Catalog=preload("res://data/historical_building_plans.json")
const Geo=preload("res://scripts/house_plan_geometry.gd")

static func survey_for(kind:String,age:int)->Dictionary:
	if age<0 or age>=Catalog.data.eras.size():return {}
	return Catalog.data.eras[age].get(kind,{})

static func floors(survey:Dictionary)->float:
	var sum:=0.
	if survey.has("outline"):
		var pts:Array=survey.outline
		for i in pts.size():
			var a:Array=pts[i]
			var b:Array=pts[(i+1)%pts.size()]
			sum+=float(a[0])*float(b[1])-float(a[1])*float(b[0])
		return absf(sum)*.5
	for bay:Array in survey.bays:
		if bay.size()==1:
			# The editor, navigation and costing all use the same inscribed 32-gon.
			sum+=4.*sin(TAU/32.)*float(bay[0])*float(bay[0])
		else:sum+=float(bay[2])*float(bay[3])
	return sum

static func ranges(survey:Dictionary)->Array[Rect2]:
	var result:Array[Rect2]=[]
	for bay:Array in survey.bays:
		if bay.size()==1:result.append(Rect2(0,0,bay[0],bay[0]))
		else:result.append(Rect2(bay[0],bay[1],bay[2],bay[3]))
	return result

static func yard_edges(site:Rect2,margins:Array,age:int)->PackedVector2Array:
	var g:=site.grow_individual(margins[0],margins[1],margins[2],margins[3])
	var a:=g.position
	var c:=g.end
	var b:=Vector2(c.x,a.y)
	var d:=Vector2(a.x,c.y)
	# Chamfer the corners of a trodden yard without cutting the house or
	# consuming a street frontage. Frontage and threshold remain collinear.
	var t:float=minf(g.size.x,g.size.y)*[.18,.12,.06,.085][age]
	t=minf(t,minf(float(margins[0])+float(margins[1]),float(margins[1])+float(margins[2]))*.8)
	return PackedVector2Array([a+Vector2(t,0),b-Vector2(t*.66,0),b+Vector2(0,t),
		c-Vector2(0,t*.84),c-Vector2(t,0),d+Vector2(t*.72,0),d-Vector2(0,t),a+Vector2(0,t*.82)])

static func wall(plan:Dictionary,point:Callable,x:float,z:float,width:float,door_x:float)->void:
	# Leave a lintelled internal connection. This also keeps the floor and
	# the ridge continuous across the partition.
	plan.inner.append({"a":point.call(Vector2(x,z)),"b":point.call(Vector2(x+width,z))})
	plan.openings.append({"type":"door","group":"inner","style":"plank","point":point.call(Vector2(door_x,z))})

static func furnish_early(builder)->void:
	var r:Rect2=builder.box
	var w:=r.size.x
	var d:=r.size.y
	var h:=w*.5
	var fixtures:Array=[]
	match builder.kind:
		"hunter":
			fixtures=[["bed",.24,.47],["fire",.49,.42],["spears",.73,.54],["basket",.63,.24]]
		"tailor":
			fixtures=[["bench",.24,.48],["fire",.5,.37],["hide",.69,.55],["basket",.35,.72]]
		"pottery_kiln":
			fixtures=[["shelf",.52,.23],["workbench",.27,.53],["jar",.73,.48],["basket",.66,.72]]
		"fisher":
			fixtures=[["bed",.23,.25],["fire",.72,.23],["bench",.75,.71],["basket",.19,.67]]
		"farm":
			fixtures=[["bed",.18,.22],["bed",.78,.26],["shelf",.33,.08],["basket",.86,.13],
				["fire",.19,.67],["table",.71,.71],["grain",.83,.9],["bench",.68,.82]]
		"hall":
			for z:float in [.19,.4,.61,.8]:
				for x:float in [.21,.79]:
					fixtures.append(["bench",x,z])
					fixtures.append(["periodSeat",x,z+.071])
			fixtures.append_array([["fire",.5,.41],["periodHearthKit",.48,.33],["table",.5,.16],["shelf",.83,.09],["jar",.13,.09]])
		"barracks":
			for z:float in [.15,.34,.53,.72]:
				for x:float in [.17,.83]:fixtures.append(["bed",x,z])
			fixtures.append_array([["spears",.85,.89],["bench",.18,.89],["fire",.5,.31]])
		"mason":
			fixtures=[["workbench",.22,.48],["tools",.38,.46],["stone",.78,.5],["periodStone",.76,.28]]
		"lumber":
			fixtures=[["shelf",.5,.17],["tools",.18,.46],["bench",.26,.69],["basket",.8,.24]]
		"pasture":
			fixtures=[["trough",.22,.48],["trough",.8,.48],["grain",.12,.25]]
		"study":
			for x:float in [.17,.5,.83]:fixtures.append(["bench",x,.24])
			fixtures.append_array([["periodSeat",.17,.57],["periodSeat",.83,.57],["table",.5,.51],["tools",.42,.49]])
		"civic_watch_house":
			fixtures=[["bench",.28,.34],["spears",.75,.28],["periodGuard",.8,.66]]
	for item:Array in fixtures:builder.put(item[0],r.position+Vector2(w*item[1],d*item[2]))
	# Outdoor stations are in metres from the wall. Keep the centre line
	# clear both to the street and down to a landing.
	var outside:Array=[]
	match builder.kind:
		"hunter":outside=[["rack",-.78,d-.7],["hide",-.8,d+.15],["periodDrying",.38,d+1.6],["periodHunt",w-.12,d+.92]]
		"tailor":outside=[["sideShelter",-1.38,d*.5],["rack",-1.47,d*.39],["hide",-1.37,d*.65],["basket",.36,d+1.32],["periodDrying",w-.14,d+1.37]]
		"pottery_kiln":outside=[["sideShelter",-1.35,d*.5],["periodPottery",-1.3,d*.4],["shelf",-1.47,d*.72],["jar",-.65,d+1.55],["jar",.08,d+1.69],["kiln",w+.65,d+2.42],["periodPottery",w+.9,d+.57]]
		"fisher":outside=[["sideShelter",-1.33,d*.5],["net",-1.22,d*.46],["periodFish",-1.45,d*.71],["rack",w+.72,d-.33],["periodDrying",w+.48,d+1.1],["basket",-.07,d+1.07]]
		"farm":outside=[["periodHarvest",.5,d+1.28],["periodGarden",w+1.22,d-.52],["trough",w-.33,d+1.86],["grain",1.58,d+1.25],["tools",w+.97,d+1.89]]
		"hall":outside=[["bench",1.18,d+1.18],["bench",w-1.18,d+1.18],["periodSeat",.57,d+2.52],["periodSeat",w-.57,d+2.52],["basket",w+.61,d+.77]]
		"study":outside=[["periodSeat",h-2.46,d+.83],["periodSeat",h-1.56,d+1.95],["periodSeat",h+1.56,d+1.95],["periodSeat",h+2.46,d+.83]]
		"lumber":outside=[["sideShelter",-1.49,d*.5],["workbench",-1.35,d*.48],["periodTimber",-1.46,d-.7],["logs",.18,d+1.2],["logs",.18,d+2.21],["periodCraft",w-.34,d+1.35],["logs",w+.86,d-.8]]
		"mason":outside=[["bronzeBlocks",w+.93,d*.5],["stone",.34,d+1.42],["stone",.68,d+2.47],["periodStone",w-.5,d+1.46],["tools",w+.2,d+1.4]]
		"barracks":outside=[["spears",.76,d+.93],["periodGuard",w-.67,d+1.44],["periodDrying",-.47,d+2.55]]
		"civic_watch_house":outside=[["periodGuard",.24,d+.94],["basket",w-.23,d+.72]]
		"pasture":outside=[["trough",.89,d+3.03],["trough",w-.4,d+1.69],["basket",w+.77,d+.61]]
	for item:Array in outside:builder.put(item[0],r.position+Vector2(item[1],item[2]))

static func paddock(builder)->void:
	var r:Rect2=builder.box
	var a:=r.position+Vector2(-.43,.15)
	var b:=Vector2(r.end.x+.43,a.y)
	var c:=Vector2(b.x+.27,r.end.y+builder.yard_depth-.45)
	var d:=Vector2(a.x-.18,c.y-.32)
	var gate:=Vector2(r.get_center().x,c.y)
	# Along the end of the shed, returning to the corner posts at the rear.
	var line:=[gate-Vector2(1.37,0),d,a,b,c,gate+Vector2(1.37,0)]
	for i in range(1,line.size()):
		builder.p.fences.append({"kind":"rail","a":builder.point(line[i-1]),"b":builder.point(line[i])})
