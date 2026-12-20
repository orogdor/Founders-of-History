extends RefCounted
## Spaces in the medieval range may open directly onto the street or onto
## an inner court. Use the existing editor's wall/opening and upper schema.
const Join=preload("res://scripts/house_facade_details.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")

static func split_lengthwise(builder,r:Rect2,fraction:float)->void:
	var x:=r.position.x+fraction*r.size.x
	builder.p.inner.append({"a":builder.point(Vector2(x,r.position.y)),"b":builder.point(Vector2(x,r.end.y))})
	builder.p.openings.append({"group":"inner","type":"door","style":"plank","point":builder.point(Vector2(x,r.position.y+.58*r.size.y))})

static func beds_along_wall(builder,room:Rect2,count:int)->void:
	# Tortoir: the longitudinal throughway takes the front six metres.
	var interval:=room.size.x/count
	var end:=room.position.y+room.size.y*.4
	for i in count:
		var x:=room.position.x+interval*i
		builder.put("bed",Vector2(x+interval*.43,room.position.y+room.size.y*.19))
		builder.put("bench",Vector2(x+interval*.76,room.position.y+room.size.y*.30))
		if i==0:continue
		builder.p.inner.append({"a":builder.point(Vector2(x,room.position.y)),"b":builder.point(Vector2(x,end))})
	for side:float in [.08,.92]:
		builder.put("shelf",room.position+room.size*Vector2(side,.68))
		builder.put("jar",room.position+room.size*Vector2(side,.77))
		builder.put("barrel",room.position+Vector2(room.size.x*side,room.size.y+1.))

static func shaft_house(builder)->void:
	var room:Rect2=builder.parts[0]
	builder.put("shaft",room.position+room.size*Vector2(.44,.4))
	builder.put("tools",room.position+room.size*Vector2(.83,.19))
	builder.put("basket",room.position+room.size*Vector2(.81,.8))
	var side:Rect2=builder.parts[-1]
	if builder.parts.size()==2:
		if absf(room.end.x-side.position.x)<.01:
			builder.p.inner.append({"a":builder.point(side.position),"b":builder.point(Vector2(side.position.x,side.end.y))})
		builder.put("workbench",side.position+side.size*Vector2(.32,.33))
		builder.put("shelf",side.position+side.size*Vector2(.75,.11))
		builder.put("barrel",side.position+side.size*Vector2(.78,.78))
	builder.put("ore",room.position+Vector2(.64,builder.box.end.y-room.position.y+1.35))
	builder.put("basket",Vector2(side.end.x-.59,builder.box.end.y+2.32))

static func upper(builder)->void:
	var p:Dictionary=builder.p
	var s:Dictionary=builder.survey
	if not s.has("loft") or (builder.kind=="house" and p.proportionsV1.variant!=0):return
	var room:Rect2=builder.parts[0]
	# The original stair is sometimes a spiral. Use an external straight
	# stair within the title, keeping the ground floor approach clear.
	var rear:bool=s.loft in ["sleep","weave"]
	var top:=Vector2(room.position.x+room.size.x*(.72 if rear else .19),room.position.y if rear else room.end.y)
	# On fenced plots a person must be able to pass between the
	# foot of the stairs and the boundary, coming from the front gate.
	var turning:float=1.42 if s.loft in ["merchant","keep"] or builder.kind=="guildhall" else .37
	var run:float=minf(s.yard[1 if rear else 3]-turning,s.wall*1.23)
	var bottom:=top+Vector2(0,-run if rear else run)
	var materials:={"council":"medievalMasonry","sleep":"medievalLime","weave":"medievalLime","keep":"medievalMasonry"}
	var floor:={"rooms":p.rooms.duplicate(true),"inner":[],"items":[],"fences":[],"wallRuns":[],"wallFinishes":[],
		"openings":[],"wallStyle":materials.get(s.loft,p.wallStyle),"wallScale":p.wallScale*(.9 if s.loft=="keep" else .93),
		"roofForm":p.roofForm,"roofMat":p.roofMat,"roofHeight":p.get("roofHeight",70.),
		"build":"wall","base":"none","porch":"none","stairs":{"start":builder.point(bottom),"end":builder.point(top)}}
	if s.loft in ["council","keep"]:
		floor.roofMat="slate"
		floor.roofForm="hip"
	var entry:=Geo.point(floor.stairs.end)
	for edge:Dictionary in Geo.plan_geometry(p).walls:
		if edge.group!="outer":continue
		var distance:float=edge.a.distance_to(edge.b)/builder.px.x
		if distance<1.6:continue
		var count:=maxi(1,floori(distance/(2.3 if s.loft=="council" else 2.64)))
		for i in count:
			var at:Vector2=edge.a.lerp(edge.b,(i+.5)/count)
			if at.distance_to(entry)<1.36*builder.px.x:continue
			floor.openings.append({"group":"outer","type":"window","point":Geo.dict_point(at),
				"style":"slit" if s.loft=="keep" else "lattice"})
			if s.loft=="council":
				var light:Dictionary=floor.openings.back()
				light.spanPx=1.28*builder.px.x
				light.sill=.83*builder.units_y
				light.head=2.49*builder.units_y
	floor.openings.append({"group":"outer","type":"door","style":"plank","point":floor.stairs.end.duplicate()})
	p.openings=p.openings.filter(func(o):return o.type!="window" or Geo.point(o.point).distance_to(entry)>1.42*builder.px.x)
	var contents:Array=[]
	match s.loft:
		"council":
			for x:float in [.35,.51,.67,.83]:
				contents.append_array([["table",x,.46],["bench",x,.31],["bench",x,.61]])
			contents.append_array([["bookshelf",.13,.14],["chest",.2,.26]])
		"keep":
			contents=[["table",.53,.48],["bench",.53,.57],["chest",.75,.26],["spears",.81,.75],["rack",.16,.17]]
		"weave":
			contents=[["loom",.29,.29],["loom",.27,.68],["basket",.73,.5],["bench",.62,.8]]
		_:
			contents=[["norseSleepingBench",.21,.33],["chest",.21,.67],["norseSleepingBench",.76,.66],["bench",.48,.8]]
	for item:Array in contents:
		floor.items.append({"type":item[0],"point":builder.point(room.position+room.size*Vector2(item[1],item[2]))})
	p.upper=floor

# Cut stone flight, broad threshold and two parapets. One surface per
# finish and a retained upper-floor tag for the editor's floor switch.
static func landing(model:Node3D,plan:Dictionary,start:Vector3,_top:Vector3,axis:Vector3,length:float,rise:float)->void:
	var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
	var landing_depth:=minf(.86*unit,length*.21)
	var run:=length-landing_depth
	var steps:=maxi(5,ceili(rise/(.193*unit)))
	var tread:=run/steps
	var width:float=(1.34 if plan.proportionsV1.kind in ["keep","hall","guildhall"] else 1.12)*unit
	var across:=Vector3(axis.z,0,-axis.x)
	var sections:Dictionary={}
	for i in range(steps+1):
		var height:float=rise*minf(1.,float(i+1)/steps)
		var d:=tread if i<steps else landing_depth
		var point:=start+axis*(i*tread+d*.5)
		Join.upright(sections,"medievalMasonry",point,across,width,0.,height-.045*unit,d+.003)
		Join.upright(sections,"cutstone",point,across,width+.034*unit,height-.045*unit,height,d+.015)
		for hand:float in [-1.,1.]:
			var edge:=point+across*hand*(width*.5+.075*unit)
			var rail:=height+minf(.56,.19+.1*i)*unit
			Join.upright(sections,"medievalMasonry",edge,across,.168*unit,0.,rail,d+.003)
			Join.upright(sections,"cutstone",edge,across,.21*unit,rail,rail+.06*unit,d+.012)
	for finish in sections:
		var mesh:Mesh=sections[finish].commit()
		var node:MeshInstance3D=model.fixture_mesh(model,mesh,Vector3.ZERO,finish)
		node.name="SecondFloorStair_"+finish
