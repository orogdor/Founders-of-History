extends RefCounted
## Detail pass for purpose-built ranges. Keep all members in one surface per
## material. Measurements are in the kit's local space, as in HousePlanModel.
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Join=preload("res://scripts/house_facade_details.gd")
const Structure=preload("res://scripts/bronze_home_structure.gd")

# Tie beams span the short side. Their ends rest on the wall plates and
# leave the middle aisle free for carts even in a very wide building.
static func beam_count(plan:Dictionary,room:Dictionary)->int:
	if not plan.has("proportionsV1") or plan.get("upperLevel",false):return 0
	if plan.proportionsV1.kind=="house" and not plan.has("historicalPlanV1"):return 0
	var bounds:=Rect2()
	match room.get("type",""):
		"rect":bounds=Rect2(Geo.point(room.a),Geo.point(room.b)-Geo.point(room.a)).abs()
		"free":
			var line:=Geo.room_polygon(room)
			if line.size()<3:return 0
			bounds=Rect2(line[0],Vector2.ZERO)
			for vertex:Vector2 in line:bounds=bounds.expand(vertex)
		_:return 0
	var size:=bounds.size/Geo.units_per_m(plan)
	if minf(size.x,size.y)<=5.:return 0
	return maxi(1,ceili(maxf(size.x,size.y)/3.2)-1)

# Intersect the actual outline at each truss. Pair sorted crossings so a
# re-entrant corner or alley is never bridged. Count a vertex only once.
static func clipped_beams(outline:PackedVector2Array,count:int)->Array[PackedVector2Array]:
	var lines:Array[PackedVector2Array]=[]
	if outline.size()<3:return lines
	var bounds:=Rect2(outline[0],Vector2.ZERO)
	for v in outline:bounds=bounds.expand(v)
	var axis:=Vector2.RIGHT if bounds.size.x>bounds.size.y else Vector2.DOWN
	var side:=Vector2(axis.y,axis.x)
	for i in range(1,count+1):
		var at:=axis.dot(bounds.position+bounds.size*float(i)/(count+1))
		var hits:Array[float]=[]
		for j in outline.size():
			var a:=outline[j]
			var b:=outline[(j+1)%outline.size()]
			if (a.dot(axis)<at)==(b.dot(axis)<at):continue
			hits.append(side.dot(a.lerp(b,(at-a.dot(axis))/(b-a).dot(axis))))
		hits.sort()
		for j in range(1,hits.size(),2):
			if hits[j]-hits[j-1]>.01:
				lines.append(PackedVector2Array([axis*at+side*hits[j-1],axis*at+side*hits[j]]))
	return lines

static func tie_beams(model:Node3D,plan:Dictionary,height:float,batches:Dictionary,frame:String)->void:
	var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
	for room:Dictionary in plan.rooms:
		var count:=beam_count(plan,room)
		if count==0:continue
		if room.type=="free":
			var y:=Structure.room_height(room,height)-.12*unit
			for ends in clipped_beams(Geo.room_polygon(room),count):
				Join.trim(batches,frame,model.local(ends[0]),model.local(ends[1]),y,.22*unit,.18*unit,Vector3.ZERO)
			continue
		var start:Vector3=model.local(Geo.point(room.a))
		var delta:Vector3=model.local(Geo.point(room.b))-start
		var along:=Vector3(delta.x,0,0) if absf(delta.x)>absf(delta.z) else Vector3(0,0,delta.z)
		var across:=delta-along
		var top:=Structure.room_height(room,height)
		for i in range(1,count+1):
			var a:=start+along*float(i)/(count+1)
			var b:=a+across
			Join.trim(batches,frame,a,b,top-.12*unit,.22*unit,.18*unit,Vector3.ZERO)
			if plan.proportionsV1.age>=5 and across.length()>8.*unit:
				Join.trim(batches,frame,a,b,top-.4*unit,.09*unit,.25*unit,Vector3.ZERO)
				Join.trim(batches,frame,a,b,top-.29*unit,.22*unit,.065*unit,Vector3.ZERO)

static func build(model: Node3D, plan: Dictionary, geometry: Dictionary, height: float) -> void:
	var role:String=plan.proportionsV1.kind
	var form:String=plan.proportionsV1.form
	var age:=int(plan.proportionsV1.age)
	if (role=="house" and not plan.has("historicalPlanV1")) or plan.get("rooms",[]).is_empty() or plan.get("upperLevel",false):return
	var batches:Dictionary={}
	var frame: String=["wood","aegeanRed","wood","norseTimber","navalPlank","castIron","metalTrim"][age]
	var foot: String=["stone","aegeanStone","romanTravertine","medievalMasonry","portBrick","millBrick","boardConcrete"][age]
	tie_beams(model,plan,height,batches,frame)
	if form=="assembly" and plan.get("build")=="open":arcade(model,plan,batches,foot,height)
	if plan.proportionsV1.has("columns"):colonnade(model,plan,batches,height,plan.proportionsV1.columns)
	for edge: Dictionary in geometry.walls:
		if edge.group!="outer" or edge.get("curved",false):continue
		var left:Vector3=model.local(edge.a)
		var right:Vector3=model.local(edge.b)
		var normal:=Join.exterior(edge,geometry.floors)
		var out:=Vector3(normal.x,0.,normal.y)
		var axis:=left.direction_to(right)
		var top:=Structure.wall_height(edge,plan.rooms,height)
		for span in Geo.split_wall(edge,plan):
			var a:Vector3=model.local(span.a)
			var b:Vector3=model.local(span.b)
			var middle:=(a+b)*.5
			var width:=a.distance_to(b)
			var style:String=span.get("opening",{}).get("style","")
			if style=="colonnade":
				# Slender lime-coated tufa piers, low capitals, timber architrave.
				# The actual piers separate adjacent openings in the floor plan.
				var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
				var head:=top-.22*unit
				Join.trim(batches,frame,a-axis*.213*unit,b+axis*.213*unit,head,.22*unit,.51*unit,Vector3.ZERO)
				var ends:Array[Vector3]=[a-axis*.2*unit]
				if b.distance_to(right)<.29*unit:ends.append(b+axis*.2*unit)
				for pier in ends:
					Join.upright(batches,"romanTravertine",pier,axis,.417*unit,.0,head,.44*unit)
					Join.upright(batches,"romanTravertine",pier,axis,.49*unit,head-.22*unit,head-.12*unit,.52*unit)
					Join.upright(batches,"romanTravertine",pier,axis,.59*unit,head-.12*unit,head,.62*unit)
			elif style=="loadingDoor":
				# Posts and braces stay outside the measured cart clearance.
				var header:=top-.22
				Join.trim(batches,frame,a-axis*.23,b+axis*.23,header,.22,.26,out*.15)
				for hand in [-1.,1.]:
					var jamb:Vector3=middle+axis*hand*(width*.5+.12)+out*.17
					Join.upright(batches,frame,jamb,axis,.19,.0,header,.26)
					Join.upright(batches,foot,jamb,axis,.25,.0,.38,.32)
					if age<5:
						var brace:Vector3=jamb+out*.09
						diagonal(batches,frame,brace+Vector3.UP*(header-.64),brace+Vector3.UP*(header-.09)-axis*hand*.55,.11)
				if age>=4:
					Join.trim(batches,frame,a-axis*.3,b+axis*.3,header+.1,.095,.85,out*.48)
				continue
			if span.has("opening") or width<1.6:continue
			if form in ["store","slips","long","byre","works","twin","hangar","shed","kiln","shaft","furnace","forge","vault"]:
				var posts:=maxi(1,floori(width/3.))
				for i in posts:
					var at:=a.lerp(b,(i+.5)/posts)+out*.13
					Join.upright(batches,frame,at,axis,.135,.05,top-.12,.14)
					Join.upright(batches,foot,at,axis,.26,.02,.36,.25)
			elif form in ["apse","bastion","cloister"] and top>2.6:
				Join.upright(batches,foot,middle+out*.16,axis,.39,.0,top-.25,.37)
				Join.upright(batches,foot,middle+out*.235,axis,.51,.0,.87,.5)
		if top>2. and form in ["store","byre","long","forge","works","twin","shaft","hangar"]:
			Join.trim(batches,frame,left,right,top-.09,.13,.16,out*.135)
	# Support long roof spans inside the building. In a double shed these
	# posts sit on the shared seam, leaving the two wagon aisles open.
	if form in ["store","twin","slips","works"] and plan.rooms.size()>=2:
		for i in range(1,plan.rooms.size()):
			var r:Dictionary=plan.rooms[i]
			if r.type!="rect":continue
			var previous:Dictionary=plan.rooms[i-1]
			if previous.type!="rect" or absf(r.a.x-previous.b.x)>.01:continue
			var near:Vector3=model.local(Geo.point(r.a))
			var far:Vector3=model.local(Vector2(r.a.x,r.b.y))
			var count:=maxi(2,ceili(near.distance_to(far)/3.3))
			Join.trim(batches,frame,near,far,height-.18,.26,.23,Vector3.ZERO)
			for index in range(1,count):
				var at:=near.lerp(far,float(index)/count)
				Join.upright(batches,frame,at,Vector3.RIGHT,.2,0.,height-.15,.21)
				Join.upright(batches,foot,at,Vector3.RIGHT,.34,.01,.39,.34)
	if plan.proportionsV1.has("aisles") and plan.rooms[0].type=="rect":
		aisle_posts(model,plan,batches,frame,foot,height)
	if plan.proportionsV1.get("turrets",false) and plan.rooms[0].type=="rect":
		corner_turrets(model,plan,batches,foot,height)
	if role=="chapel" and age>=3 and plan.rooms[0].type=="rect":
		belfry(model,plan,batches,foot,frame,height)
	if role in ["smith","master_workshop","armor_workshop","smelter","bakery"] and age>=3:
		for item in plan.items:
			if item.type not in ["forge","oven","furnace"]:continue
			var at:Vector3=model.local(Geo.point(item.point))
			var head:=height+2.35
			Join.upright(batches,foot,at,Vector3.RIGHT,.63,1.1,head,.67)
			Join.upright(batches,foot,at,Vector3.RIGHT,.84,head-.38,head-.21,.85)
			Join.upright(batches,foot,at,Vector3.RIGHT,.75,head-.08,head+.05,.78)
			Join.upright(batches,"sootBrick",at,Vector3.RIGHT,.44,head+.05,head+.07,.47)
			break
	for finish: String in batches:
		var surface:SurfaceTool=batches[finish]
		surface.set_material(model.material_for(finish))
		var member:=MeshInstance3D.new()
		member.mesh=surface.commit()
		member.name="BayFrame_"+finish
		model.add_child(member)

static func diagonal(batches: Dictionary, finish: String, a: Vector3, b: Vector3, size: float) -> void:
	var direction:=a.direction_to(b)
	var side:=direction.cross(Vector3.UP).normalized()
	var basis:=Basis(direction,side.cross(direction),side).scaled_local(Vector3(a.distance_to(b),size,size))
	var surface:SurfaceTool=batches[finish]
	surface.append_from(Join.unit_box,0,Transform3D(basis,(a+b)*.5))

# Square bell chamber over the entrance bay of the nave. The tower occupies
# the already measured footprint and never obstructs the ground-floor aisle.
static func belfry(model:Node3D,plan:Dictionary,batches:Dictionary,stone:String,timber:String,height:float)->void:
	var r:Dictionary=plan.rooms[0]
	var a:Vector3=model.local(Geo.point(r.a))
	var b:Vector3=model.local(Geo.point(r.b))
	var side:=minf(2.85,minf(b.x-a.x,b.z-a.z)*.55)
	if side<1.2:return
	var center:=Vector3((a.x+b.x)*.5,0.,b.z-side*.6)
	var sill:=height+3.1
	var head:=sill+1.6
	Join.upright(batches,stone,center,Vector3.RIGHT,side,height-.22,sill,side)
	for level in [sill,head]:
		Join.upright(batches,stone,center,Vector3.RIGHT,side+.25,level-.14,level+.13,side+.25)
	var bell:=preload("res://scripts/house_period_props.gd").cylinder(model,center+Vector3.UP*(sill+.79),.78,.42,.24,"bellBronze")
	bell.name="BelfryBell"
	Join.upright(batches,timber,center,Vector3.RIGHT,.095,sill+1.13,head,.095)
	var rim:=PackedVector3Array()
	for i in 4:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,-PI*.5*i)
		var out:=Vector3.FORWARD.rotated(Vector3.UP,-PI*.5*i)
		var support:=center+(out-axis)*(side*.5-.19)
		Join.upright(batches,stone,support,axis,.39,sill,head,.39)
		Join.upright(batches,timber,center+out*(side*.5-.12),axis,side,head-.21,head,.19)
		rim.append(center+(out-axis)*(side*.5+.22)+Vector3.UP*(head+.16))
	var cover:=SurfaceTool.new()
	cover.begin(Mesh.PRIMITIVE_TRIANGLES)
	cover.set_material(model.roof_surface_material())
	var peak:=center+Vector3.UP*(head+side*1.68)
	var density:=Vector2(.62,.62)
	if model.historical_cover:
		density=preload("res://scripts/historical_roof_materials.gd").density(plan)*Vector2(1,-1)
	for i in 4:model.roof_panel(cover,rim[i],rim[(i+1)%4],peak,peak,density)
	cover.generate_normals()
	var roof:=MeshInstance3D.new()
	roof.name="RoofDeck"
	if model.historical_cover:roof.set_meta("house_roof",true)
	roof.mesh=cover.commit()
	model.add_child(roof,true)
	Join.upright(batches,timber,center,Vector3.RIGHT,.085,peak.y-.22,peak.y+.72,.085)
	Join.upright(batches,timber,center,Vector3.RIGHT,.55,peak.y+.39,peak.y+.47,.085)

# Minoan halls have transverse partitions on piers. The open part of the
# entrance projects into the measured forecourt, behind the street line.
static func colonnade(model:Node3D,plan:Dictionary,batches:Dictionary,height:float,pattern:String)->void:
	var r:Dictionary=plan.rooms[0]
	if r.type!="rect":return
	var a:Vector3=model.local(Geo.point(r.a))
	var b:Vector3=model.local(Geo.point(r.b))
	var age:int=plan.proportionsV1.age
	var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
	var plinth:="aegeanStone" if age==1 else "romanTravertine" if age==2 else "medievalMasonry"
	var shaft:="aegeanRed" if age==1 else "marble" if age==2 else "norseTimber"
	var beam:="wood" if age==1 else "romanRed" if age==2 else "norseTimber"
	var width:=b.x-a.x
	var outside:bool=pattern in ["forehall","porch"]
	var rows:Array=[b.z+2.04*unit] if outside else [lerpf(a.z,b.z,.34)] if pattern=="cross" else [lerpf(a.z,b.z,.15),lerpf(a.z,b.z,.5),lerpf(a.z,b.z,.85)]
	var high:=minf(3.21*unit,height-.21*unit) if outside else height
	var ratio:float=width/unit
	var positions:Array=[.075,.325,.675,.925] if ratio>6.2 and outside else [.18,.82]
	for z:float in rows:
		var margin:=.31*unit if outside else .0
		var start:=Vector3(a.x+margin,0,z)
		var end:=Vector3(b.x-margin,0,z)
		Join.trim(batches,beam,start,end,high-.17*unit,.34*unit,.38*unit,Vector3.ZERO)
		for f:float in positions:
			var base:=Vector3(a.x+width*f,0,z)
			Join.upright(batches,plinth,base,Vector3.RIGHT,.63*unit,.005,.23*unit,.63*unit)
			Join.upright(batches,shaft,base,Vector3.RIGHT,.34*unit,.22*unit,high-.5*unit,.34*unit)
			Join.upright(batches,plinth,base,Vector3.RIGHT,.47*unit,high-.56*unit,high-.42*unit,.47*unit)
			Join.upright(batches,shaft,base,Vector3.RIGHT,.65*unit,high-.42*unit,high-.31*unit,.62*unit)
			if not outside:continue
			Join.trim(batches,beam,base-Vector3.BACK*2.15*unit,base+Vector3.BACK*.35*unit,high,.18*unit,.26*unit,Vector3.ZERO)
		if not outside:continue
		var front:=Vector3.BACK
		var cap:="aegeanPlaster" if age==1 else "romanTravertine"
		Join.trim(batches,cap,start,end,high+.13*unit,.21*unit,2.52*unit,-front*.89*unit)
		Join.trim(batches,shaft,start,end,high+.07*unit,.16*unit,.08*unit,front*.37*unit)
		Join.trim(batches,plinth,start,end,high+.24*unit,.12*unit,.16*unit,front*.34*unit)
		if model.historical_cover:
			preload("res://scripts/historical_roof_details.gd").portico(model,plan,start,end,high,height,unit)
		for i in 12:
			var peg:=start.lerp(end,(i+.5)/12.)+front*.43*unit
			Join.upright(batches,beam,peg,Vector3.RIGHT,.125*unit,high,high+.14*unit,.185*unit)


# Five structural bays of a larger grange. Tie beams cross both rows of
# posts. The wagon enters between the middle pair on a long side.
static func aisle_posts(model:Node3D,plan:Dictionary,batches:Dictionary,timber:String,stone:String,height:float)->void:
	var r:Dictionary=plan.rooms.front()
	var a:Vector3=model.local(Geo.point(r.a))
	var b:Vector3=model.local(Geo.point(r.b))
	var count:int=plan.proportionsV1.aisles
	for side:float in [.267,.733]:
		var start:=Vector3(a.x,0,lerpf(a.z,b.z,side))
		var end:=Vector3(b.x,0,start.z)
		Join.trim(batches,timber,start,end,height-.35,.34,.29,Vector3.ZERO)
		for index in range(1,count):
			var at:=start.lerp(end,float(index)/count)
			Join.upright(batches,stone,at,Vector3.RIGHT,.47,0,.42,.48)
			Join.upright(batches,timber,at,Vector3.RIGHT,.31,.42,height-.36,.3)
			for sign_:float in [-1.,1.]:
				diagonal(batches,timber,at+Vector3.UP*(height-1.11),at+Vector3.UP*(height-.48)+Vector3.RIGHT*sign_*.63,.15)

# The upper room and stairs remain part of the editable house. Corbelled
# corner turrets start above head height, inside the setback from the fence.
static func corner_turrets(model:Node3D,plan:Dictionary,batches:Dictionary,stone:String,height:float)->void:
	var cap:=height*1.9+.84
	var masonry=preload("res://scripts/house_period_props.gd")
	for corner in Geo.room_polygon(plan.rooms[0]):
		var origin:Vector3=model.local(corner)
		var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
		var radius:=1.03*unit
		var profile:=[[height*.65,height*.95,.16,1.],[height*.95,cap,1.,1.],[cap-.08,cap+.31,1.09,1.09],[cap+.31,cap+1.97*radius,1.17,.03]]
		for level in profile:
			var surface:String="slate" if level[2]>1.1 else stone
			var mesh:=masonry.cylinder(model,origin+Vector3.UP*((level[0]+level[1])*.5),level[1]-level[0],radius*level[2],radius*level[3],surface)
			mesh.name="KeepTurret"
			mesh.set_meta("period_static","turret")
			if surface=="slate":
				mesh.set_meta("house_roof",true)
				if model.historical_cover:
					mesh.material_override=model.roof_surface_material()
					var density:=preload("res://scripts/historical_roof_materials.gd").density(plan)
					# Cylinder UVs span the whole circumference. Convert the
					# mantle to metric UVs before it joins the other caps.
					var arrays:Array=mesh.mesh.get_mesh_arrays()
					var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
					for idx in uv.size():
						uv[idx]*=density*Vector2(TAU*radius*1.17,2.*mesh.mesh.height)
					arrays[Mesh.ARRAY_TEX_UV]=uv
					var skin:=ArrayMesh.new()
					skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
					mesh.mesh=skin
		var outward:=Vector3(origin.x,0,origin.z).normalized()
		var tangent:=outward.cross(Vector3.UP)
		Join.upright(batches,"sootBrick",origin+outward*radius,tangent,.15,cap-1.73,cap-.74,.08)


# Saint-Antonin. Three bays towards the market, two on the short sides.
# Anchor the last pier of a run at the next corner. This also handles the
# non-orthogonal gables and avoids two overlapping columns at the corners.
static func arcade(model:Node3D,plan:Dictionary,batches:Dictionary,stone:String,height:float)->void:
	var outline:=Geo.room_polygon(plan.rooms[0])
	var unit:=Geo.units_per_m(plan)/Geo.PX_PER_M
	var spring:=height-1.42*unit
	for j in outline.size():
		var a:Vector3=model.local(outline[j])
		var b:Vector3=model.local(outline[(j+1)%outline.size()])
		var axis:=a.direction_to(b)
		var bays:=maxi(1,roundi(a.distance_to(b)/(4.7*unit)))
		if a.distance_to(b)>5.*unit and bays==1:bays=2
		var span:=a.distance_to(b)/bays
		Join.trim(batches,stone,a,b,height-.08*unit,.32*unit,.68*unit,Vector3.ZERO)
		Join.trim(batches,"cutstone",a,b,height+.09*unit,.13*unit,.81*unit,Vector3.ZERO)
		for i in bays:
			var start:=a+axis*span*i
			Join.upright(batches,stone,start,axis,.65*unit,0.,spring,.67*unit)
			Join.upright(batches,"cutstone",start,axis,.83*unit,0.,.39*unit,.82*unit)
			Join.upright(batches,"cutstone",start,axis,.82*unit,spring-.14*unit,spring+.07*unit,.81*unit)
			var radius:=span*.5-.19*unit
			var prev:=start+axis*(span*.5-radius)+Vector3.UP*spring
			var mid:=start+axis*(span*.5)
			for k in range(1,13):
				var t:=PI*k/12.
				var next:=mid-axis*(radius*cos(t))+Vector3.UP*(spring+sin(t)*1.12*unit)
				diagonal(batches,stone,prev,next,.46*unit)
				var level:=((prev+next)*.5).y
				var crown:=(prev+next)*.5-Vector3.UP*level
				var width:=absf((next-prev).dot(axis))
				Join.upright(batches,stone,crown,axis,width+.012*unit,level,height,.39*unit)
				prev=next
			Join.upright(batches,"cutstone",mid,axis,.35*unit,height-.61*unit,height-.21*unit,.52*unit)
