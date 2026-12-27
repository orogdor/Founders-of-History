extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Metric briefs for new construction. Existing buildings without a saved plan
## still resolve to their original fitted model in DetailView.
const Interiors = preload("res://scripts/historical_interiors.gd")
const WorkshopPlans=preload("res://scripts/late_workshop_plans.gd")
const History = preload("res://scripts/historical_building_plans.gd")
const Medieval=preload("res://scripts/medieval_ranges.gd")
const Table = preload("res://data/building_proportions.json")
const Fits = preload("res://data/building_fits.json")
const Period = preload("res://scripts/house_period_styles.gd")
const Geo = preload("res://scripts/house_plan_geometry.gd")
const Rules = preload("res://data/build_rules.json")
const CENTRE := Vector2(480,312)
const DWELLINGS := ["house","farm","hunter","fisher","inn"]
const HOMES := [0.5, 0.75, 1.0, 1.5, 2.25]
static var _plans: Dictionary = {}

## A castle stays the castle it was; later ages did not raise keeps of their own.
static func built_in(kind: String, age: int) -> int:return 3 if kind=="keep" else age

static func target(kind: String, age: int) -> float:
	age=built_in(kind,age)
	var survey:=History.survey_for(kind,age)
	if not survey.is_empty():return History.floors(survey)
	var spec: Dictionary = Table.data.types.get(kind,{})
	return float(spec.get("percent",0)) * .01 * float(Table.data.home_m2[clampi(age,0,6)])

static func area(plan: Dictionary) -> float:
	var fit: Array = Fits.data.get(plan.get("id",""),{}).get("scale",[1,1,1])
	var total:=Geo.covered_area(Geo.plan_geometry(plan).floors)
	return total*float(fit[0])*float(fit[2])/(Geo.PX_PER_M*Geo.PX_PER_M)

# Metric homes use the same fitted wall kit as the editor. A size band is a
# first choice; a constrained parcel can still accept a smaller plan.
static func home_band(at: Vector2) -> int:
	var roll := posmod(hash(Vector2i(at.round())),20)
	return 0 if roll<4 else 1 if roll<9 else 2 if roll<15 else 3 if roll<19 else 4

static func fresh(kind: String, age: int, variant:=0) -> Dictionary:
	Aside.breathe()
	if not Table.data.types.has(kind) or OS.get_cmdline_user_args().has("--classic-homes"):return {}
	age=clampi(maxi(age,int(Rules.data.age.get(kind,0))),0,6)
	if kind=="house" and age==0:return {}
	age=built_in(kind,age)
	var key:=[kind,age,variant]
	if not _plans.has(key):
		var id:=Period.designer_id("barracks" if kind=="civic_watch_house" else kind,age)
		if kind=="dye_garden" and id.begins_with("field"):id="dye_garden@2"
		var original:=Period.get_plan(id)
		_plans[key]=Builder.new().generate(original,kind,age,variant) if not original.is_empty() else {}
	return _plans[key].duplicate(true)

static func remeasure(plan: Dictionary) -> void:
	var extent:=Vector2.ZERO
	for pos:Vector2 in ground_samples(plan):extent=extent.max(pos.abs())
	plan.extentX=extent.x
	plan.extentZ=extent.y
	plan.proportionsV1.area=area(plan)

static func yard_bounds(plan:Dictionary)->Rect2:
	var half:=Vector2(plan.extentX,plan.extentZ)
	var bounds:=Rect2(-half,half*2.)
	if not plan.get("yard") is Array:return bounds
	for vertex:Dictionary in plan.yard:
		bounds=bounds.expand(local_point(plan,Geo.point(vertex)))
	return bounds

static func for_title(kind: String, age: int, lot: Dictionary) -> Dictionary:
	Aside.breathe()
	var base:=fresh(kind,age)
	if base.is_empty() or base.get("rooms",[]).is_empty() or kind=="house":return base
	var width:=maxf(1.,float(lot.get("width",INF)))
	var depth:=maxf(1.,float(lot.get("depth",INF)))
	var best:=base
	var overflow:=INF
	for variant in [0,1,2]:
		var plan:=base if variant==0 else fresh(kind,age,variant)
		var bounds:=yard_bounds(plan)
		# Household plots have a fixed centre. The street planner can also
		# move the entrance back from the kerb and join neighbouring titles.
		var size:=bounds.position.abs().max(bounds.end.abs())*2.
		if lot.has("streetAddress"):size=bounds.size
		var excess:=maxf(size.x/width,size.y/depth)
		if excess<=1.:return plan
		if excess<overflow:
			best=plan
			overflow=excess
	return best

static func local_point(plan: Dictionary, pos: Vector2) -> Vector2:
	var fit:Dictionary=Fits.data.get(plan.id,{"offset":[0.,0.,0.],"scale":[1.,1.,1.]})
	var origin:=Geo.point(plan.get("modelOrigin",plan.get("lotOrigin",{"x":480,"y":312})))
	return (pos-origin)*Vector2(fit.scale[0],fit.scale[2])/Geo.PX_PER_M+Vector2(fit.offset[0],fit.offset[2])

static func land_bounds(plan: Dictionary) -> Rect2:
	var box:=Rect2()
	for vertex:Dictionary in plan.plot:
		box=box.expand(local_point(plan,Geo.point(vertex)))
	return box

static func ground_samples(plan: Dictionary) -> PackedVector2Array:
	Aside.breathe()
	var samples:=PackedVector2Array()
	for room:Dictionary in plan.get("rooms",[]):
		var outline:=Geo.room_polygon(room)
		var total:=Vector2.ZERO
		for i in outline.size():
			var a:=local_point(plan,outline[i])
			var b:=local_point(plan,outline[(i+1)%outline.size()])
			total+=a
			var count:=maxi(1,ceili(a.distance_to(b)/4.))
			for j in count:samples.append(a.lerp(b,float(j)/count))
		if outline.size()>0:samples.append(total/outline.size())
	if plan.get("plot") is Array:
		for vertex:Dictionary in plan.plot:samples.append(local_point(plan,Geo.point(vertex)))
	return samples

# The first exterior door is the civic/service entrance. A saved plot gate
# and a shoreline landing have priority in LocalNavigation.door().
static func entry(building:Dictionary,shell_scale:=Vector2.ONE)->Dictionary:
	Aside.breathe()
	var plan:Dictionary=building.houseDesignV354
	for cut:Dictionary in plan.get("openings",[]):
		if cut.group=="outer" and cut.type=="door":return approach(building,cut,shell_scale)
	# Gardens, ranges and extraction sites have a front edge instead of a door.
	# Use the actual rotated plot, including off-centre editor geometry.
	if plan.get("rooms",[]).is_empty() and plan.get("plot") is Array and plan.plot.size()>=3:
		var bounds:=land_bounds(plan)
		var angle:=-float(building.get("buildingRotationV228",building.get("shoreAngle",0.)))
		var point:=Vector2(building.x,building.z)+Vector2(bounds.get_center().x,bounds.end.y+1.35).rotated(angle)
		return {"x":point.x,"z":point.y}
	return {}

static func loading_entries(building:Dictionary)->Array[Dictionary]:
	var entries:Array[Dictionary]=[]
	if building.type!="warehouse" or building.has("accessEntry"):return entries
	var plan:Dictionary=building.get("houseDesignV354",{})
	if not plan.has("proportionsV1"):return entries
	for cut:Dictionary in plan.openings:
		if cut.group=="outer" and cut.type=="door" and cut.get("style","")=="loadingDoor":
			entries.append(approach(building,cut))
	return entries

static func approach(building:Dictionary,cut:Dictionary,shell_scale:=Vector2.ONE)->Dictionary:
	Aside.breathe()
	var plan:Dictionary=building.houseDesignV354
	var point:=Geo.point(cut.point)
	var local:=local_point(plan,point)
	var outward:=Vector2.DOWN
	for room:Dictionary in plan.rooms:
		var polygon:=Geo.room_polygon(room)
		for i in polygon.size():
			var a:=polygon[i]
			var b:=polygon[(i+1)%polygon.size()]
			if Geo.closest(point,a,b).distance_to(point)>2.:continue
			outward=a.direction_to(b).orthogonal()
			if Geometry2D.is_point_in_polygon(point+outward*3.,polygon):outward=-outward
			break
	var angle:=-float(building.get("buildingRotationV228",building.get("shoreAngle",0.)))
	if shell_scale!=Vector2.ONE and shell_scale.x>0. and shell_scale.y>0.:
		local*=shell_scale
		outward=(outward/shell_scale).normalized()
	var at:=Vector2(building.x,building.z)+(local+outward*1.35).rotated(angle)
	return {"x":at.x,"z":at.y}

class Builder:
	var kind: String
	var age: int
	var form: String
	var p: Dictionary
	var px: Vector2
	var centre: Vector2
	var parts: Array[Rect2]=[]
	var box: Rect2
	var wing_height:=.84
	var yard_depth:=1.6
	var front: Vector2
	var units_y:float
	var survey:Dictionary={}
	var ring:=false

	func point(pos: Vector2) -> Dictionary:
		return Geo.dict_point(CENTRE+(pos-centre)*px)

	func layout(w: float, d: float, band: int) -> void:
		if kind=="house":
			match band:
				0: w=4.;d=4.
				1: w=3.;d=8.
				2:
					# Keep the requested floor area. Change the frontage and
					# the depths of real rooms, never stretch a fitted model.
					match age:
						4:w=5.;d=8.  # narrow gabled town house
						5:w=4.2;d=8.3  # brick terrace
						6:w=7.;d=4.;form="ell"  # living room and offset sleeping wing
						_:w=4.;d=8.
				3: w=8.;d=4.;form="ell"
				4: w=12.;d=4.;form="court"
		if kind=="hall" and age==0:form="long";w=14.;d=7.3
		parts.append(Rect2(0,0,w,d))
		match form:
			"portico":
				var breadth:=w*2./3.
				parts.append(Rect2((w-breadth)*.5,d,breadth,d*.5))
				wing_height=.76
			"apse":
				parts.append(Rect2(.18*w,-.28*d,.64*w,.28*d))
			"forge","craft","ell","guard","furnace","mill":
				parts.append(Rect2(0,d,.5*w,d*(1. if kind=="house" else 2./3.)))
				wing_height=.83
				if form in ["forge","craft","furnace"]:yard_depth=3.
			"court","cloister","bastion":
				var wing:=w/3. if kind=="house" else w*.235
				var reach:=3. if kind=="house" else w*.57
				parts.append(Rect2(0,d,wing,reach))
				parts.append(Rect2(w-wing,d,wing,reach))
				if form=="cloister":parts.append(Rect2(0,d+reach,w,d*.82))
				if form=="bastion":wing_height=.67
			"twin","works","slips","store":
				var count:=3 if form=="works" else 2
				if form=="store":
					w*=.5
					parts[0]=Rect2(0,0,w,d)
				for i in range(1,count):parts.append(Rect2(w*i,0,w,d))
				wing_height=1.
				yard_depth=4. if form!="slips" else 1.
			"pavilion","stalls":
				parts.append(Rect2(0,d+maxf(3.,d*.6),w,d))
				wing_height=1.
			"byre","shaft","kiln","nursery":yard_depth=4.5
			"hangar","bay":yard_depth=3.6

	func generate(source: Dictionary, role: String, era: int, variant: int) -> Dictionary:
		kind=role
		age=era
		var spec: Dictionary=Table.data.types[kind]
		form=spec.form
		p=source.duplicate(true)
		var fit: Dictionary=Fits.data.get(p.id,{"scale":[1.,1.,1.],"offset":[0.,0.,0.]})
		px=Vector2(Geo.PX_PER_M/float(fit.scale[0]),Geo.PX_PER_M/float(fit.scale[2]))
		units_y=1./float(fit.scale[1])
		if not spec.has("percent"):return landscape()
		var band:=clampi(variant+2,0,4)
		survey=History.survey_for(kind,age)
		var desired:=float(Table.data.home_m2[age])*.01*float(spec.percent)
		if not survey.is_empty():
			form=survey.get("form",form)
			parts=History.ranges(survey)
			ring=survey.bays[0].size()==1
			yard_depth=survey.yard[3]
			wing_height=survey.get("wing",1.)
			desired=History.floors(survey)
		else:
			layout(spec.width,spec.depth,band)
		if kind=="house":
			if band!=2 and not survey.is_empty():
				parts.clear()
				layout(spec.width,spec.depth,band)
			desired*=HOMES[band]
		var sum:=0.
		for r in parts:sum+=r.get_area()
		var factor:=1. if ring or survey.has("outline") else sqrt(desired/sum)
		# A second frontage changes width and depth reciprocally. The
		# physical area, scale of the fitting and size of each prop stay fixed.
		var stretch:float=1. if kind=="house" else [1.,.88,1.14][posmod(variant,3)]
		if not survey.is_empty():stretch=1. if ring or kind=="house" else [1.,.94,1.065][posmod(variant,3)]
		var unit:=Vector2(factor*stretch,factor/stretch)
		for i in parts.size():
			parts[i]=Rect2(parts[i].position*unit,parts[i].size*unit)
			box=parts[i] if i==0 else box.merge(parts[i])
		centre=box.get_center()
		p.extentX=box.size.x*.5
		p.extentZ=box.size.y*.5
		p.modelOrigin=Geo.dict_point(CENTRE+Vector2(fit.offset[0],fit.offset[2])*px)
		p.proportionsV1={"kind":kind,"age":age,"form":form,"variant":variant,"area":desired}
		for field in ["rooms","openings","inner","fences","wallRuns","wallFinishes","items"]:p[field]=[]
		for field in ["upper","field","plot","plotRoof","pier","stair","lotOrigin","lotGate"]:p.erase(field)
		p.build="wall"
		p.openSite=false
		var wall_m:=float(spec.height)
		if age==0:wall_m=2.85 if kind=="hall" else minf(wall_m,2.38)
		elif age==1:wall_m*=.93
		if not survey.is_empty():
			wall_m=survey.wall
			p.historicalPlanV1=survey.ref
			for feature in ["columns","aisles","turrets"]:
				if survey.has(feature):p.proportionsV1[feature]=survey[feature]
		var kit_age:=Period.age_of(p.id)
		p.wallScale=100.*wall_m/float(fit.scale[1])/[.88,1.55,1.75][mini(kit_age,2)]
		if kind=="house":
			p.siteShape=1 if band==4 else 2 if band==3 else 0
			p.siteMaterial=0
		if form in ["shaft","kiln","nursery","byre","slips","stalls","store","long","forge","shed","tower"] or p.get("roofForm","") in ["battlement","none"]:
			p.roofForm="gable"
		if form=="stalls":p.build="open"
		if form=="tower":p.roofForm="hip"
		if kind=="observatory":p.roofForm="flat"
		# The original Bronze roof uses a steep thatch profile. Wide storage
		# bays use a shallower pitch on the same structural span.
		if age==1 and form in ["store","slips","byre","stalls","shed"]:p.roofHeight=46.
		if age==0 and kind=="hall":p.roofHeight=65.
		if p.get("roofMat","") in ["","none"]:p.roofMat="reed" if age<2 else "shingle"
		if survey.get("open",false):p.build="open"
		if survey.get("peristyle",false):p.porch="none"
		if survey.has("pitch"):p.roofHeight=survey.pitch
		if survey.has("roof"):p.roofForm=survey.roof
		for i in parts.size():
			var r:=parts[i]
			var room:={"type":"rect","a":point(r.position),"b":point(r.end)}
			if ring:room={"type":"round","a":point(r.get_center()),"r":r.size.x*.5*px.x}
			if survey.has("outline"):
				room={"type":"free","points":[]}
				for node:Array in survey.outline:room.points.append(point(Vector2(node[0],node[1])*unit))
			if i>0 and kit_age>0 and wing_height<1.:
				room.heightFactor=maxf(wing_height,2.22/wall_m)
			p.rooms.append(room)
		var garden:=box.grow_individual(1.,.85,2. if kind=="watermill" else 1.,yard_depth)
		if survey.is_empty():p.yard=outline(garden)
		else:
			p.yard=[]
			for vertex:Vector2 in History.yard_edges(box,survey.yard,age):p.yard.append(point(vertex))
			if survey.has("partition") and (kind!="house" or band==2):
				var r:=parts[0]
				History.wall(p,point,r.position.x,r.position.y+survey.partition*unit.y,r.size.x,r.get_center().x)
			if survey.has("roomsAcross") and band==2:Medieval.split_lengthwise(self,parts[0],survey.roomsAcross)
			if kind=="pasture":History.paddock(self)
		if kind in ["harbor","fisher"]:
			var land:=Vector2(box.get_center().x,box.end.y+.35)
			p.pier={"a":point(land),"b":point(land+Vector2(0.,2.8 if kind=="harbor" else 1.6))}
		entrances()
		if age==0 and not survey.is_empty():History.furnish_early(self)
		elif not survey.is_empty():
			if not Interiors.arrange(self):furnish(source.items)
			if age==3:Medieval.upper(self)
			Interiors.garden_edges(self)
			Interiors.court_equipment(self)
			preload("res://scripts/historical_roof_profiles.gd").choose(p,"source")
		else:furnish(source.items)
		if age>=3:WorkshopPlans.fit(p,kind)
		return p

	func outline(r: Rect2) -> Array:
		return [point(r.position),point(Vector2(r.end.x,r.position.y)),point(r.end),point(Vector2(r.position.x,r.end.y))]

	func opening(at: Vector2, style: String, door:=true, span:=0.) -> void:
		var cut:={"type":"door" if door else "window","group":"outer","style":style,"point":point(at)}
		if span>0.:cut.spanPx=span*px.x
		# Different source kits have different fitted scales. Keep the
		# lintel and window frame at human height after the kit is fitted.
		if age==0 and not survey.is_empty():pass # Early lintels rise locally above the eave.
		elif door and style not in ["openWorkshop","loadingDoor","workBay"]:
			cut.head=(1.87 if age==0 else 1.94 if age==1 else 2.12 if style=="arched" else 2.28 if span>2. else 2.04)*units_y
		elif not door and age>=2:
			var band:=Vector2(.94,1.9)
			if style=="slit":band=Vector2(1.14,1.83)
			elif age>=5:band=Vector2(.81,2.14)
			cut.sill=band.x*units_y
			cut.head=band.y*units_y
			cut.spanPx=(.44 if style=="slit" else 1.32 if age>=5 else .96 if age>=3 else .79)*px.x
		p.openings.append(cut)

	# Pompeii, palaestra, three columned walks. A single opening at the
	# far end lines up with the street gate. The others face the court.
	func gallery(start:Vector2,stop:Vector2,count:int,gate:=-1)->void:
		var step:=(stop-start)/float(count)
		var unit:=px.x if step.x!=0. else px.y
		var thick:=.4
		for i in count:
			var at:=start+step*(float(i)+.5)
			opening(at,"colonnade")
			var cut:Dictionary=p.openings.back()
			cut.spanPx=(step.length()-thick)*unit
			cut.gallery=i!=gate
			if i==gate:front=at

	func entrances() -> void:
		var r:=parts[0]
		front=Vector2(r.get_center().x,r.end.y)
		var frontage:=r.size.x
		if survey.has("outline"):
			var line:=Geo.room_polygon(p.rooms[0])
			for i in line.size():
				var a:=(line[i]-CENTRE)/px+centre
				var b:=(line[(i+1)%line.size()]-CENTRE)/px+centre
				if absf(a.y-r.end.y)<.01 and absf(b.y-r.end.y)<.01:
					front=(a+b)*.5
					frontage=a.distance_to(b)
					break
		if survey.has("roomsAcross") and not p.inner.is_empty():front.x=r.position.x+r.size.x*.72
		var style:="plank" if age<2 else "arched" if age==2 else "double"
		if kind=="house":
			if age==4:style="arched"
			elif age==5:style="plank"
		match form:
			"apse" when survey.get("sideEntry",false):
				# Anglo-Saxon chapel. The porch leads into the nave from
				# the side. The rectangular east chamber has its own arch.
				var porch:=parts[2]
				front=Vector2(porch.get_center().x,porch.end.y)
				opening(front,"plank",true,1.14)
				var chancel:=parts[1]
				History.wall(p,point,chancel.position.x,chancel.end.y,chancel.size.x,chancel.get_center().x)
				var arch:Dictionary=p.openings.back()
				arch.spanPx=survey.chancel*px.x
				arch.style="arched"
				arch.head=2.21*units_y
			"court" when survey.get("peristyle",false):
				var start:=Vector2(parts[1].end.x,r.end.y)
				var end:=parts[2].position
				gallery(start,end,4,1)
				gallery(start,parts[1].end,9)
				gallery(end,Vector2(end.x,parts[2].end.y),9)
				p.openings.push_front(p.openings.pop_at(1))
			"portico","cloister":
				front.y=box.end.y
				opening(front,"double",true,2.4)
				if form=="cloister" and not survey.is_empty():
					# Keep the passage through the gate range open on both
					# sides. Each of the other three ranges faces the garth.
					var first:Rect2=parts[1]
					var last:Rect2=parts[2]
					opening(Vector2(front.x,parts[3].position.y),"double",true,2.4)
					opening(Vector2(front.x,r.end.y),"arched",true,1.58)
					opening(Vector2(first.end.x,first.get_center().y),"arched",true,1.45)
					opening(Vector2(last.position.x,last.get_center().y),"arched",true,1.45)
			"tower":
				# Keep the door and path clear of the sweep of the sails.
				if kind=="windmill" and ring:front=Vector2(r.end.x,r.get_center().y)
				opening(front,style,true,1.18)
			"forge","furnace","craft":
				front.x=(r.end.x+parts[1].end.x)*.5
				opening(front,"openWorkshop",true,(r.end.x-parts[1].end.x)*.8 if not survey.is_empty() else 0.)
			"ell","mill","guard":
				front.x=(r.end.x+parts[1].end.x)*.5
				opening(front,style,true,1.15)
			"store","twin","works","slips","pavilion","stalls":
				for bay in parts:
					var centre_door:=Vector2(bay.get_center().x,bay.end.y)
					opening(centre_door,"openWorkshop" if form in ["slips","stalls"] else "loadingDoor",true, minf(3.2,bay.size.x*.48))
			"bay","shed","shaft","kiln","hangar":
				var width:=frontage*.63
				if not survey.is_empty() and form=="hangar":width=minf(width,3.98)
				opening(front,"openWorkshop" if form!="hangar" else "loadingDoor",true,width)
			"byre":
				opening(front,"workBay",true,2.4)
			_:
				opening(front,"tabernaFront" if kind=="taberna" else style,true,2.1 if kind=="taberna" else 1.18)
		if p.get("build","wall")=="open" or (age==0 and not survey.is_empty()):return
		# Window spacing follows wall length. A single perimeter removes
		# internal seams between attached ranges before cutting any openings.
		for edge in Geo.plan_geometry(p).walls:
			var a:Vector2=(edge.a-CENTRE)/px+centre
			var b:Vector2=(edge.b-CENTRE)/px+centre
			var length:=a.distance_to(b)
			if edge.group!="outer" or length<2.1:continue
			if survey.get("peristyle",false):
				var mid:=a.lerp(b,.5)
				if mid.x>=parts[1].end.x-.01 and mid.x<=parts[2].position.x+.01 and mid.y>=r.end.y-.01:continue
			var forward:=absf(a.y-b.y)<.01 and a.y>=r.end.y-.01
			if forward and form in ["forge","furnace","craft","bay","shed","shaft","kiln","hangar","slips","stalls","store","twin","works","pavilion"]:continue
			var count:=maxi(1,floori(length/2.95))
			if survey.has("windows") and length>r.size.y*.9:count=survey.windows
			for j in count:
				var pos:=a.lerp(b,(j+.5)/count)
				if absf(pos.y-front.y)<.05 and absf(pos.x-front.x)<2.:continue
				if absf(b.y-a.y)>.01 and (form in ["store","twin","works"]) and length<2.8:continue
				var glass:="hole" if age==0 else "shutter" if age==1 else "lattice" if age in [2,3] else "factoryWindow" if age>=5 else "sash"
				if kind=="house" and age>=4:glass="lattice" if age==4 else "pictureWindow" if age==6 and forward else "glazed" if age==6 else "sash"
				if form in ["bastion","vault","store","guard"]:glass="slit"
				if not survey.is_empty() or age>=4:
					var at:=Geo.point(point(pos))
					if p.openings.any(func(c):return c.type=="door" and Geo.point(c.point).distance_to(at)<maxf(1.37*px.x,float(c.get("spanPx",0))*.5+.65*px.x)):continue
					if p.inner.any(func(wall):return Geo.point(wall.a).distance_to(at)<.69*px.x or Geo.point(wall.b).distance_to(at)<.69*px.x):continue
				opening(pos,glass,false)

	func put(item: String, pos: Vector2, template: Dictionary={}) -> void:
		var fixture:=template.duplicate(true)
		fixture.type=item
		fixture.point=point(pos)
		p.items.append(fixture)

	func furnish(source: Array) -> void:
		var primary:=parts[0]
		var w:=primary.size.x
		var d:=primary.size.y
		var old:=source.duplicate()
		if not survey.is_empty():Interiors.yard_stations(self,old)
		match kind:
			"airfield":
				# Keep the apron, centre aisle and the loading door clear. The
				# aircraft is parked in the right bay, facing the door.
				put("airfieldPlane",Vector2(w*.67,d*.5),{"parkNoseFront":true})
				put("workbench",Vector2(w*.16,d*.12))
				put("wheelParts",Vector2(w*.29,d*.12))
				put("barrel",Vector2(w*.09,d*.34))
				put("crate",Vector2(w*.22,d*.35))
				for ratio:float in [.58,.76]:put("loadingPallet",Vector2(w*.17,d*ratio))
				return
			"railstation":
				# Waiting room in the main range, parcels by the platform and
				# clock over the forecourt entrance. Keep the centre path clear.
				for ratio:float in [.2,.36,.64,.8]:
					put("bench",Vector2(w*ratio,d*.42))
				put("civicClock",Vector2(w*.5,d*.77))
				put("signpost",Vector2(w*.37,box.end.y-.82))
				put("crate",Vector2(w*.73,box.end.y-.94))
				put("crate",Vector2(w*.8,box.end.y-.94))
				return
			"house":
				old=[]
				for name in ["table","bench","jar","chest","basket"]:old.append({"type":name})
				if parts.size()>1:old.append({"type":"shelf"})
			"hall":
				old=[]
				for sign_x: float in [.22,.78]:
					put("banner",Vector2(box.size.x*sign_x,box.end.y+.35))
				for side: float in [.25,.75]:
					put("table",Vector2(w*side,d*.45))
					for y: float in [.30,.60]:put("bench",Vector2(w*side,d*y))
				put("fire" if age<2 else "periodSeat",Vector2(w*.5,d*.19))
				put("chest",Vector2(w*.13,d*.17))
			"warehouse":
				old=[]
				for bay in parts:
					for side:float in [.16,.84]:
						for row in 4:
							var at:=bay.position+bay.size*Vector2(side,.15+.21*row)
							put("barrel" if row==1 else "grain" if row==2 else "crate",at)
					put("crate",bay.position+Vector2(bay.size.x*.16,bay.size.y+.8))
			"smith","armor_workshop","master_workshop":
				old=[]
				put("forge",Vector2(w*.77,d*.21))
				put("anvil",Vector2(w*.64,d*.68))
				put("workbench",Vector2(w*.24,d*.36))
				put("shelf",Vector2(w*.22,d+.8))
				put("tools",Vector2(w*.24,d*.61))
				put("ingots",Vector2(w*.11,d*.21))
				put("barrel",Vector2(w*.92,d+.5))
				put("coalPile",Vector2(w*.17,box.end.y-1.))
			"market":
				old=[]
				for r in parts:
					var stands:=maxi(2,int(r.size.x/3.5))
					for i in stands:
						put("stall",r.position+r.size*Vector2((i+.5)/stands,.4))
			"civic_watch_house":
				old=[{"type":"spears"},{"type":"bench"},{"type":"table"},{"type":"chest"}]
			"pasture":
				old=[{"type":"trough"},{"type":"trough"},{"type":"basket"},{"type":"grain"}]
				# A gated paddock in front of the byre.
				var a:=Vector2(-.5,box.end.y)
				var b:=Vector2(box.end.x+.5,a.y)
				var c:=b+Vector2(0,4)
				var e:=a+Vector2(0,4)
				for pair in [[a,e],[b,c],[e,e.lerp(c,.41)],[e.lerp(c,.59),c]]:
					p.fences.append({"kind":"rail","a":point(pair[0]),"b":point(pair[1])})
		# A narrow sleeping hut may have only two usable indoor positions.
		# Reserve those for a bed and the period heat source before placing stock.
		if kind in DWELLINGS:
			var bed:={"type":"norseSleepingBench" if age==3 else "bed"}
			var stove:={"type":"fire" if age<=2 else "norseHearth" if age==3 else "hearthStove"}
			var bedding:=old.find_custom(func(item):return item.type in ["bed","norseSleepingBench"])
			if bedding>=0:bed=old.pop_at(bedding)
			for existing:Dictionary in old:
				if existing.type==stove.type:stove=existing
			old=old.filter(func(item):return item.type not in ["fire","norseHearth","hearthStove","bronzeHearth"])
			if age<6:old.push_front(stove)
			if kind=="house" and parts.size()>1:
				# Keep the area near the front door open. Bedrooms occupy
				# the quieter wings and the hearth remains in the common room.
				for wing in range(1,parts.size()):
					var room:=parts[wing]
					put(bed.type,room.position+room.size*Vector2(.5,.72),bed)
					put("chest" if wing==1 else "shelf",room.position+room.size*Vector2(.23 if wing==1 else .77,.28))
			else:
				old.push_front(bed)
		# Equipment uses actual bays rather than the bounding box of an L/U.
		# Leave each aisle clear and keep exterior stock outside the door.
		var slots: Array[Vector2]=[]
		for bay in parts:
			if kind=="house" and bay!=primary:continue
			var floor_shape:=Geo.room_polygon(p.rooms[0]) if survey.has("outline") else PackedVector2Array()
			var columns:=maxi(2 if kind in DWELLINGS else 1,floori(bay.size.x/1.5))
			var rows:=maxi(1,floori(bay.size.y/1.45))
			for j in rows:
				for i in columns:
					var q:=bay.position+bay.size*Vector2((i+.5)/columns,(j+.5)/rows)
					if not floor_shape.is_empty():
						var pin:=Geo.point(point(q))
						if not Geo.inside(pin,floor_shape) or not Geo.nearest_wall(pin,Geo.edges(floor_shape),.47*px.x).is_empty():continue
					if absf(q.x-front.x)<.85 and q.y>box.get_center().y:continue
					if absf(q.x-bay.get_center().x)<.72 and j>0:continue
					slots.append(q)
		var exterior:=0
		for fixture:Dictionary in old:
			var item:=str(fixture.type)
			if item==WorkshopPlans.MACHINE.get(kind,""):continue
			if slots.is_empty() and kind=="house":break
			if item=="medievalBelfry" and kind=="chapel":continue
			if not survey.is_empty() and kind in ["weaver","silk_weaver"] and item=="flaxRow":continue
			if item in Geo.SHELTERS or item in ["post","canopy","romanColumn","romanBasin","awning","periodCanopy"]:continue
			# A wheel belongs on the mill race. A rotor or dome placed in
			# the first free indoor furniture slot would disappear in the roof.
			if item=="waterwheel":
				put(item,Vector2(box.end.x+1.,d*.5),fixture)
				continue
			if item=="millSails":
				put(item,Vector2(w*.5,d+1.05),fixture)
				continue
			if item=="observatoryDome":
				put(item,primary.get_center(),fixture)
				continue
			if item=="factoryChimney":
				put(item,primary.position+primary.size*Vector2(.16,.18),fixture)
				continue
			if item in ["shaft","bronzeOutcrop","coalPile","kiln","cart","storageTank","periodCart","airfieldPlane","bronzeBoat","bronzeBoatFrame","fruitTree","flaxRow","logs"] or slots.is_empty():
				var side:=1. if exterior%2==0 else -1.
				var q:=Vector2(box.get_center().x+side*(box.size.x*.5-.55-float(exterior/2)*1.25),box.end.y+yard_depth*.6)
				if absf(q.x-front.x)>.92 and box.grow(.15).has_point(Vector2(q.x,box.end.y)):
					put(item,q,fixture)
				exterior+=1
			else:
				var pos:Vector2=slots.pop_front()
				put(item,pos,fixture)

	func landscape() -> Dictionary:
		# Spans, defences and seating complexes have live geometric solvers.
		# Do not replace their river anchors or their passage calculations.
		if form in ["circle","stage","pier","span","rampart","portal","turret"] or kind=="field":return {}
		var size:Vector2={
			"range":Vector2(9,16 if kind=="archery" else 19),
			"beds":Vector2(10,8),"orchard":Vector2(14,12),"furrows":Vector2(12,9),
			"well":Vector2(4,4),"quarry":Vector2(13,9),"pit":Vector2(10,8),
			"derrick":Vector2(15,12)
		}[form]
		centre=Vector2.ZERO
		box=Rect2(-size*.5,size)
		p.extentX=size.x*.5
		p.extentZ=size.y*.5
		p.proportionsV1={"kind":kind,"age":age,"form":form}
		p.erase("field")
		p.plot=outline(box)
		p.modelOrigin=Geo.dict_point(CENTRE)
		p.fences=[]
		if form in ["quarry","pit","well"]:
			p.plot=[]
			var count:=12 if form=="well" else 8
			for i in count:
				var direction:=Vector2.from_angle(TAU*i/count)
				p.plot.append(point(direction*size*.5*(.86 if i%3==0 and form!="well" else 1.)))
		if form=="range":
			p.items=[]
			for x in [-3.,0.,3.]:put("target",Vector2(x,box.position.y+1.4))
			put("bench",Vector2(-2.8,box.end.y-1.))
			put("spears",Vector2(3.,box.end.y-1.))
			for i in [3,0,1]:p.fences.append({"kind":"rail","a":p.plot[i],"b":p.plot[i+1 if i<3 else 0]})
		if form=="well":
			p.items=[]
			put("well",Vector2.ZERO)
			put("jar",Vector2(-1.25,.25))
			put("bench",Vector2(0,-1.28))
		if form=="derrick":
			p.items=[]
			put("oilDerrick",Vector2(-2.2,-1.))
			for z in [-2.4,1.9]:put("storageTank",Vector2(3.2,z))
			for i in 4:put("barrel",Vector2(-5.+i*.75,3.8))
		if form in ["beds","orchard","furrows"]:
			var rows:=3 if form=="orchard" else 4
			var columns:=3 if form=="orchard" else 2
			var crop:Dictionary=p.items[0]
			var supplies:Array=p.items.filter(func(i):return i.type in ["basket","tools","hay"])
			p.items=[]
			for i in columns:
				for j in rows:put(crop.type,box.position+(size-Vector2(0.,1.))*Vector2((i+.5)/columns,(j+.5)/rows),crop)
			for i in mini(3,supplies.size()):put(supplies[i].type,box.position+Vector2(1.2+i*1.1,size.y-.72),supplies[i])
		return p
