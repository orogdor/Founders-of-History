extends RefCounted
## Only incomplete buildings need a construction frame. Keep the four transitions
## visual: job timing, resource consumption and walk polygons remain authoritative.
const Town=preload("res://scripts/town_parts.gd")
const Kit=preload("res://scripts/early_house_kit.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Roofs=preload("res://scripts/envelope_roofs.gd")
const Home=preload("res://scripts/bronze_home_structure.gd")

static func supported(wrapper:Node3D)->bool:
	return wrapper.has_meta("jetty_variant") or wrapper.has_meta("early_court") or wrapper.has_meta("town_structure") or (wrapper.get_child_count()>0 and wrapper.get_child(0).has_meta("early_home"))

static func prepare(wrapper:Node3D,plan:Dictionary)->Dictionary:
	if not supported(wrapper):return {}
	if wrapper.has_meta("town_structure"):return {"stage":-1,"fort":wrapper}
	if wrapper.has_meta("jetty_variant"):return {"stage":-1,"dock":wrapper}
	var court:=wrapper.has_meta("early_court")
	var model=wrapper if court else wrapper.get_child(0)
	if model.has_meta("raising_job"):return model.get_meta("raising_job")
	var height:float=model.get_meta("early_home",0.)

	var frame:=Kit.new()
	var stage_nodes:Array=[[],[],[],[]]
	for child in model.get_children():
		if not child is Node3D or not child.visible:continue
		if child.has_meta("early_lookup"):stage_nodes[0].append(child)
		else:stage_nodes[int(child.get_meta("early_stage",2))].append(child)
	# A second floor is raised together with the shell. Its movable fittings
	# still arrive with the other furnishings, never with the roof.
	if model.has_node("SecondStorey"):
		var level:=model.get_node("SecondStorey")
		for item in level.find_children("*","MeshInstance3D",true,false):
			if item.visible and item.has_meta("blender_furniture"):stage_nodes[3].append(item)
	# Heritage shells raise their own posts and timbers at the second stage.
	if court or model.has_meta("heritage_house") or plan.get("rooms",[]).is_empty():
		# A lighthouse rises inside its scaffold.
		var poles:Node=model.get_node_or_null("Scaffold")
		if poles!=null:
			for group:Array in stage_nodes:group.erase(poles)
		return {"groups":stage_nodes,"stage":-1,"site":true,"frame":poles}
	for room in plan.get("rooms",[]):
		var outline:=Plan.room_polygon(room)
		if outline.size()<3:continue
		var h:=Home.room_height(room,height)
		var loop:=PackedVector3Array()
		for q:Vector2 in outline:
			# Raise posts beside a low door instead of spanning its clear opening.
			var level:=h
			for opening in plan.get("openings",[]):
				if opening.type!="door" or opening.group!="outer":continue
				var distance:=q.distance_to(Plan.point(opening.point))/Plan.PX_PER_M
				level=maxf(level,lerpf(h,1.76,1.-smoothstep(.72,1.22,distance)))
			loop.append(model.local(q,level))
		var support:=Roofs.abutment(room,plan,[],model.origin,height) if int(plan.get("periodStyle",0))>0 else {}
		var roof:=AABB(loop[0],Vector3.ZERO)
		for p in loop:roof=roof.expand(p)
		var center:=roof.get_center()
		center.y=h
		var round_hut:bool=room.type=="round"
		var shed:bool=plan.get("roofForm") in ["earthenShed","flat","terrace"]
		var slope:=float(plan.get("roofHeight",75))*.01
		var size:=minf(roof.size.x,roof.size.z)
		var ridge:=maxf(h,1.75+(maxf(2.68,1.27+size*.72)-1.75)*slope)
		if round_hut:ridge=maxf(h,1.75+(maxf(2.7,2.15+size*.46)-1.75)*slope)
		for i in loop.size():
			var a:=loop[i]
			var b:=loop[(i+1)%loop.size()]
			if a.distance_to(b)<.04:continue
			var across_door:bool=plan.get("openings",[]).any(func(o):
				if o.type!="door" or o.group!="outer":return false
				var q:=Plan.point(o.point)
				return Plan.closest(q,outline[i],outline[(i+1)%loop.size()]).distance_to(q)<6)
			if not across_door or minf(a.y,b.y)>1.64:frame.between(a,b,.89)
			var open_front:=across_door and Plan.has_workshop_front(plan,{"a":outline[i],"b":outline[(i+1)%loop.size()]})
			var n:=1 if open_front else maxi(1,ceili(a.distance_to(b)/1.44))
			for j in n:
				if round_hut and i%3!=0:continue
				var post:=a.lerp(b,float(j)/n)
				var planar:Vector2=model.origin+Vector2(post.x,post.z)*Plan.PX_PER_M
				if not plan.get("openings",[]).any(func(o):return o.type=="door" and Plan.point(o.point).distance_to(planar)<.63*Plan.PX_PER_M):
					frame.between(Vector3(post.x,0,post.z),post,1.08)
				if round_hut and not shed:frame.between(post,Vector3(center.x,ridge,center.z),.74)
				elif support.is_empty() and not shed and h<1.6 and post.y>h+.1:
					frame.between(post,Vector3(center.x,ridge,center.z),.72)
		if room.type=="rect" and size>.1:
			if not support.is_empty():
				# Use the finished slope while raising a lower wing.
				var footprint:=PackedVector2Array()
				for q in loop:footprint.append(Vector2(q.x,q.z))
				var plane:=Roofs.wing_plane(footprint,support,plan,h)
				var first:=0 if absf(support.up.y)>absf(support.up.x) else 1
				var count:=maxi(2,ceili(footprint[first].distance_to(footprint[first+1])/.78))
				for i in count+1:
					var t:=float(i)/count
					var a:=footprint[first].lerp(footprint[first+1],t)
					var b:=footprint[(first+3)%4].lerp(footprint[first+2],t)
					frame.between(Vector3(a.x,Roofs.height(plane,a),a.y),Vector3(b.x,Roofs.height(plane,b),b.y),.82)
				continue
			var along:=Vector3.RIGHT if roof.size.x>=roof.size.z else Vector3.BACK
			var cross_axis:=along.cross(Vector3.UP)
			var extent:=maxf(roof.size.x,roof.size.z)*.5
			var bays:=maxi(2,ceili(2*extent/.78))
			if not shed:frame.between(center-along*extent+Vector3.UP*(ridge-h),center+along*extent+Vector3.UP*(ridge-h),1.2)
			for i in bays+1:
				var p:=center+along*lerpf(-extent,extent,float(i)/bays)
				var side:=cross_axis*size*.5
				if shed:frame.between(p-side,p+side,.82)
				else:
					frame.between(p-side,p+Vector3.UP*(ridge-h),.78)
					frame.between(p+side,p+Vector3.UP*(ridge-h),.78)
	frame.install(model,"TemporaryFrame",1,model.texture_variant,0.)
	var job:={"groups":stage_nodes,"frame":model.get_node_or_null("TemporaryFrame"),"stage":-1}
	model.set_meta("raising_job",job)
	return job

static func step(ratio:float)->int:
	return 0 if ratio<.2 else 1 if ratio<.55 else 2 if ratio<.85 else 3

static func update(state:Dictionary,ratio:float)->void:
	var stage:=step(ratio)
	if stage==state.stage:return
	state.stage=stage
	if state.has("dock"):
		var deck:MeshInstance3D=state.dock
		deck.mesh=Town.mesh("Jetty",deck.get_meta("jetty_variant"),true,stage)
		for fittings in deck.get_children():fittings.visible=stage==3
		return
	if state.has("fort"):
		Town.change(state.fort,stage)
		return
	for i in 4:
		for node:Node3D in state.groups[i]:
			node.visible=i<=stage
			if node.has_meta("early_lookup"):
				var data:Array=node.get_meta("early_lookup")
				node.mesh=Town.mesh(data[0],data[1],true,stage)
	if is_instance_valid(state.frame):state.frame.visible=stage==1 or (stage==2 and state.get("site",false))
