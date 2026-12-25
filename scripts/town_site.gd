extends RefCounted
## Site fittings, made from the same painted Blender library as the fortifications.
## Coordinates given by the editable plot, not by the default footprint.
const Town=preload("res://scripts/town_parts.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Kit=preload("res://scripts/early_house_kit.gd")

var sets:Array=[[],[],[],[]]
var booked:Array=[]
var reserved:Array[Rect2]=[]
var walks:Array=[]
var owner_node:Node3D
var design:Dictionary
var tint:int

func insert(phase:int,name:String,at:Vector3,rotation:=.0,sz:=Vector3.ONE)->void:
	var t:=Transform3D(Basis(Vector3.UP,rotation).scaled_local(sz),at)
	sets[phase].append([name+"0",t])

func apply(label:String)->void:
	Town.init()
	for phase in 4:
		if sets[phase].is_empty():continue
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in sets[phase]:
			var source:Mesh=Town.shapes[p[0]]
			st.append_from(source,0,p[1])
		var node:=MeshInstance3D.new()
		node.name=label+str(phase)
		node.mesh=st.commit()
		node.material_override=Town.material(tint)
		node.set_meta("early_stage",phase)
		node.set_meta("early_parts",true)
		if phase>=2 and label!="TownBoundary":
			node.visibility_range_end=44.
			node.visibility_range_end_margin=3.
		owner_node.add_child(node,true)

func crosses_work_area(q:Vector2,radius:float)->bool:
	for rect:Rect2 in reserved:
		if q.distance_to(q.clamp(rect.position,rect.end))<radius*Plan.PX_PER_M:return true
	for route:Dictionary in walks:
		if q.distance_to(Plan.closest(q,route.start,route.end))<(radius+.52)*Plan.PX_PER_M:return true
	return false

func spare(q:Vector2,radius:float)->bool:
	if crosses_work_area(q,radius):return false
	if not Kit.allowed(design,q,radius*Plan.PX_PER_M):return false
	for p:Vector2 in booked:
		if p.distance_to(q)<(radius+.36)*Plan.PX_PER_M:return false
	for door in design.get("openings",[]):
		var entry:=Plan.point(door.point)
		if door.type!="door":continue
		if entry.distance_to(q)<(radius+1.02)*Plan.PX_PER_M:return false
		if design.has("historicalPlanV1") and door.group=="outer" and q.y>=entry.y:
			var opening:=maxf(.95*Plan.PX_PER_M,float(door.get("spanPx",0))*.5)
			if absf(entry.x-q.x)<opening+radius*Plan.PX_PER_M:return false
	for obj:Dictionary in design.get("items",[]):
		var at:=Plan.point(obj.point)
		var sizes:Array=Kit.Catalog.data.itemSizes.get(str(obj.type),[54,54])
		var half:=Vector2(float(sizes[0]),float(sizes[1]))*.5
		if q.distance_to(q.clamp(at-half,at+half))<radius*Plan.PX_PER_M:return false
	return true

func corners(plot:PackedVector2Array)->Array:
	var pts:Array=[]
	var middle:=Vector2.ZERO
	for q in plot:middle+=q
	middle/=plot.size()
	var n:=mini(8,plot.size())
	for i in n:
		var q:=plot[floori(i*plot.size()/float(n))]
		var p:=q.move_toward(middle,22.)
		if Kit.allowed(design,p,6.):pts.append(p)
	return pts

func mark_site(poly:PackedVector2Array,kind:String)->void:
	var points:=corners(poly)
	if points.size()<2:return
	var is_field:=kind in ["field","flax_farm","vegetable_garden"]
	var is_bridge:=kind=="bridge"
	if is_bridge:
		for side in [-1,1]:
			for x in [-1.6,1.6]:
				var foot:=Vector3(x,.0,1.13*side)
				insert(0,"Footstone",foot,.0,Vector3(1.19,2.,1.42))
				insert(1,"ParcelStake",foot,.0,Vector3(1.52,1.34,1.52))
				insert(3,"ParcelStake",foot+Vector3(.0,.21,.0),.0,Vector3(.92,1.32,.92))
			insert(2,"StakeRope",Vector3(0,.27,side*1.13),.0,Vector3(3.2,1.1,1.))
			insert(3,"StakeRope",Vector3(0,.49,side*1.13),.0,Vector3(3.2,1.1,1.))
		return
	for i in points.size():
		if crosses_work_area(points[i],.105):continue
		var a:Vector3=owner_node.local(points[i])
		var b:Vector3=owner_node.local(points[(i+1)%points.size()])
		var theta:float=-atan2(b.z-a.z,b.x-a.x)
		insert(0,"Footstone",a,theta)
		insert(1,"ParcelStake",a,theta,Vector3.ONE*(.78 if is_field else 1.))
		# Only short edging bays. Keep open the plot entrance and the centre
		# line of the crossing. No new obstacles are added to the walk mask.
		if a.distance_to(b)<.67 or not design.get("fences",[]).is_empty():continue
		var length:=minf(1.12,a.distance_to(b)*.53)
		var mid:=a.move_toward(b,.5*length)
		var end:=a.move_toward(b,length)
		var q:Vector2=owner_node.origin+Vector2(mid.x,mid.z)*Plan.PX_PER_M
		if not spare(q,.17):continue
		if crosses_work_area(owner_node.origin+Vector2(end.x,end.z)*Plan.PX_PER_M,.14):continue
		insert(1,"ParcelStake",end,theta,Vector3.ONE*(.78 if is_field else 1.))
		insert(2,"ParcelWicker" if is_field or kind in ["well","pasture"] else "StakeRope",mid,theta,Vector3(length,.78 if is_field else 1.,1.))
		booked.append(q)

func details(model:Node3D,plan:Dictionary,variant:int,occupied:Array[Rect2]=[],routes:Array=[])->void:
	reserved=occupied
	walks=routes
	design=plan
	owner_node=model
	tint=variant
	var kind:=str(plan.id).get_slice("@",0)
	if kind in ["dock","story_circle","theater"]:return
	var open:bool=plan.get("rooms",[]).is_empty()
	var outline=plan.get("plot") if open else plan.get("yard")
	if not outline is Array or outline.size()<3:return
	var poly:=PackedVector2Array()
	for q in outline:poly.append(Plan.point(q))
	if open and kind not in ["palisade","stonewall","reinforced_wall","woodgate","gatehouse","stonetower","watchtower"]:mark_site(poly,kind)
	var motifs:=[]
	match kind:
		"field","flax_farm","vegetable_garden","farm","mill","bakery","pasture":motifs=["ReedSheaf","Waterside","ReedSheaf"]
		"claypit","quarry","coppermine","tinmine","mason","road_depot":motifs=["QuarrySled","CutBlocks","ToolStack"]
		"well","tannery","pottery_kiln","fisher","weaver","tailor":motifs=["Waterside","Woodlot"]
		"lumber","forester","saw","cartwright","bronze_foundry":motifs=["Woodlot","ToolStack","Woodlot"]
		"hall","study","market","trading_post","bronze_town","hunter","barracks","archery","warehouse","cellar","harbor","library","scriptorium":motifs=["Woodlot","ReedSheaf"]
	var floors:Array=Plan.plan_geometry(plan).floors
	for edge in Plan.edges(poly):
		if motifs.is_empty():break
		if edge.a.distance_to(edge.b)<.73*Plan.PX_PER_M:continue
		var t:Vector2=edge.a.direction_to(edge.b)
		var n:=Vector2(-t.y,t.x)
		if not Plan.inside((edge.a+edge.b)*.5+n,poly):n=-n
		for f in [.22,.74,.46]:
			if motifs.is_empty():break
			var q:Vector2=edge.a.lerp(edge.b,f)+n*(.68*Plan.PX_PER_M)
			var radius:=.61 if motifs[0] in ["QuarrySled","Woodlot"] else .43
			if not spare(q,radius):continue
			var free:=true
			for floor in floors:
				if Plan.inside(q,floor):free=false;break
				for e in Plan.edges(floor):
					if Plan.closest(q,e.a,e.b).distance_to(q)<(radius+.28)*Plan.PX_PER_M:
						free=false;break
			if not free:continue
			booked.append(q)
			insert(3,motifs.pop_front(),model.local(q,.031),-atan2(t.y,t.x)+.16,Vector3.ONE*.85)
			break
	apply("WorkYard")

func court(wrapper:Node3D,age:int,variation:int)->void:
	owner_node=wrapper
	tint=variation
	wrapper.set_meta("early_court",true)
	wrapper.get_child(0).set_meta("early_stage",2)
	for side in [-1,1]:
		for i in 6:
			var a:=.55+i*.52
			var p:=Vector3(side*3.*sin(a),.02,2.52*cos(a))
			if i==0:insert(3,"ReedSheaf",p,.21*side,Vector3.ONE*.83)
			else:insert(0,"Footstone",p,a)
		var rear:float=-2.3 if age==1 else -1.87
		var point:=Vector3(side*2.52,0,rear)
		insert(1,"ParcelStake",point,.0,Vector3(1.37,2.,1.37))
		insert(1,"ParcelStake",point+Vector3.BACK*1.14,.0,Vector3(1.37,2.,1.37))
		insert(2,"ParcelWicker",point+Vector3.BACK*.57,PI*.5,Vector3(1.14,1.9,1.))
	apply("CourtEdging")

# Build each custom run from one-metre Blender courses. Share a draw call
# between all runs of a stage, including the two sides of each landing.
func run(phase:int,key:String,a:Vector3,b:Vector3,h:=1.,d:=1.,repeat_at:=1.)->void:
	var length:=a.distance_to(b)
	if length<.025:return
	var n:=maxi(1,roundi(length/repeat_at))
	for i in n:
		insert(phase,key,a.lerp(b,(i+.5)/n),-atan2(b.z-a.z,b.x-a.x),Vector3(length/n,h,d))

func boundary(model:Node3D,plan:Dictionary,spans:Array,stair:Dictionary,variant:int)->void:
	var fence_tools=preload("res://scripts/house_fence.gd")
	var garden=preload("res://scripts/domestic_boundaries.gd")
	tint=variant
	owner_node=model
	design=plan
	# House fences are drawn by yard_enclosure.gd; the rest of the loop keeps the forts.
	var home:Array=spans.filter(func(f):return garden.domestic(f,design)) if model.residential else []
	if not home.is_empty():
		var spec:Dictionary=garden.style(plan,model.design_period,variant)
		var hurdle:Dictionary=garden.hurdle(spec,model.design_period)
		if preload("res://scripts/yard_enclosure.gd").build(model,plan,home,home.map(func(f):return hurdle if f.kind=="rail" and not f.get("domesticWall",false) else spec),model.design_period,variant):
			spans=spans.filter(func(f):return not home.has(f))
	# Half the width of the masonry at the ground, for the earth against it.
	var feet:Array=model.get_meta("fence_feet",[])
	var stand:=func(a:Vector3,b:Vector3,half:float)->void:feet.append([Vector2(a.x,a.z),Vector2(b.x,b.z),half])
	for f in spans:
		var a:Vector3=model.local(Plan.point(f.a))
		var b:Vector3=model.local(Plan.point(f.b))
		var axis:=a.direction_to(b)
		var n:=Vector3(-axis.z,0,axis.x)
		if a.distance_to(b)<.04:continue
		if plan.get("rooms",[]).is_empty() and not plan.get("id","").get_slice("@",0) in ["watchtower","stonetower"]:
			if f.kind in ["palisadeLine","rampart","gateLine"]:
				insert(1,"ParcelStake",a,.0,Vector3(1.55,2.1,1.55))
				insert(1,"ParcelStake",b,.0,Vector3(1.55,2.1,1.55))
		if f.kind=="gateLine":
			var profile:Dictionary=fence_tools.gate_profile(f)
			var masonry:bool=profile.stone
			var h:float=profile.height
			var d:=1.04 if masonry else .22 if profile.field else .34
			for i in 2:
				var p:Vector3=(a if i==0 else b)+axis*(1 if i==0 else -1)*float(profile.jamb)*.47
				insert(1,"GatePier" if masonry else "GatePost",p,-atan2(axis.z,axis.x),Vector3(profile.jamb*1.22,h+(.12 if masonry else .2 if profile.field else .38),d))
				var start:Vector3=model.local(profile.hinges[i])
				var end:Vector3=model.local(profile.tips[i])
				run(3,"GateRails" if profile.field else "Barred",start,end,h*.82 if profile.field else h-.12,1.,999.)
			if not profile.field:
				var lift:=Vector3.UP*(h+.215)
				run(2,"GateLintel" if masonry else "GateWood",a+lift,b+lift,.17,.28,999.)
		elif garden.domestic(f,design):
			var spec:Dictionary=garden.style(plan,model.design_period,variant)
			if spec.timber:run(2,"FarmRail",a,b,spec.height/.79,1.05)
			else:
				var height:float=spec.height/.68
				run(1,"DryStone",a,b,height,.6)
				stand.call(a,b,.13)
				run(2,"DryCap",a,b,height,.69)
		elif f.kind=="highStone":
			run(1,"YardCurtain",a,b)
			stand.call(a,b,.68)
			var line:=n*.674+Vector3.UP*2.087
			run(3,"BlueBeam",a+line,b+line,.91,1.)
			for s in [-1,1]:
				var offset:Vector3=n*s*.755+Vector3.UP*2.22
				if not stair.is_empty() and stair.wall==f and int(stair.side)==s:
					var centre:Vector3=model.local(stair.opening)
					var dx:=axis*float(stair.landingWidth)/Plan.PX_PER_M*.47
					if (centre-dx-a).dot(axis)>.02:run(2,"Parapet",a+offset,centre-dx+offset)
					if (b-centre-dx).dot(axis)>.02:run(2,"Parapet",centre+dx+offset,b+offset)
				else:run(2,"Parapet",a+offset,b+offset)
		elif f.kind=="stoneLine":
			run(1,"DryStone",a,b)
			run(3,"DryCap",a,b)
			stand.call(a,b,.215)
		elif f.kind in ["rampart","palisadeLine"]:
			var under:=Vector3.ZERO
			if f.kind=="rampart":
				run(0,"EarthBase",a,b)
				under=Vector3.UP*.895
			elif f.get("stoneBase",false):
				run(0,"DryStone",a,b,.43,.91)
				stand.call(a,b,.195)
				under=Vector3.UP*.231
			run(2,"OakFence",a+under,b+under,.91 if f.get("stoneBase",false) else 1.)
			run(3,"StakeRope",a+under+n*.12+Vector3.UP*.89,b+under+n*.12+Vector3.UP*.89)
		else:run(2,"FarmRail",a,b)
	if model.residential:
		sets[2].append_array(sets[1])
		sets[2].append_array(sets[3])
		sets[1]=[]
		sets[3]=[]
	if not feet.is_empty():model.set_meta("fence_feet",feet)
	apply("TownBoundary")

func parapet(model:Node3D,plan:Dictionary,variant:int,outline:PackedVector2Array,sample:Callable)->void:
	tint=variant
	owner_node=model
	design=plan
	var family:=str(plan.id).get_slice("@",0)
	var rich:=family in ["hall","library","study","market","scriptorium","trading_post","bronze_town","bronze_foundry","barracks","warehouse"]
	for edge in Plan.edges(outline):
		var length:float=edge.a.distance_to(edge.b)/Plan.PX_PER_M
		if length<.5:continue
		var axis:Vector2=edge.a.direction_to(edge.b)
		var n:=Vector2(-axis.y,axis.x)
		if Plan.inside((edge.a+edge.b)*.5+n,outline):n=-n
		if Kit.Profiles.shared(plan,n):continue
		var count:=maxi(1,roundi(length))
		for i in count:
			var q:Vector2=edge.a.lerp(edge.b,(float(i)+.5)/count)
			var top:float=sample.call(q)
			var origin:Vector3=model.local(q-n*8.,top+.185)
			var point:Vector3=model.local(q+n*1.5,top+.11)
			var turn:float=atan2(n.x,n.y)
			if rich:
				# Keep these stones embedded in the thickness of the deck.
				insert(2,"DripCap",origin-Vector3.UP*.023,turn,Vector3(length/count,.59,.9))
				insert(3,"BlueBeam",point,turn,Vector3(length/count,1.,1.))
			elif absf(n.y)>.74:
				insert(3,"BlueBeam",point,turn,Vector3(length/count,.54,.79))
	apply("EarlyRoofTrim")
