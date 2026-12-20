extends RefCounted
## Each end of a visible curtain has a cut plane x = station + slope * z
## and an elevation. The GPU and the people on the walk use the same cuts.
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")

static func solve(buildings:Array,models:Dictionary,age:int)->Dictionary:
	var runs:Dictionary={}
	var tips:Dictionary={}
	var pairs:Array=[]
	for i:int in models:
		var b:Dictionary=buildings[i]
		if b.type not in Profile.WALLS:continue
		runs[i]=[]
		var height:float=models[i].position.y+Profile.floor_height(b,age)
		var axis:=Vector2.RIGHT.rotated(-Profile.angle(b))
		for span:Vector2 in Walls.visible_spans(b,buildings):
			var run:={"height":height,"range":span,"start":Vector3(span.x,0,height),"end":Vector3(span.y,0,height)}
			runs[i].append(run)
			if span.y-span.x<.6 or not models[i].has_meta("period_wall"):continue
			for sign_x:float in [-1.,1.]:
				var key:="start" if sign_x<0 else "end"
				var x:float=run[key].x
				# A cut at a tower, gate or embedded cliff stays exactly where it is.
				if absf(x-sign_x*Profile.span(b)*.5)>.025:continue
				var at:=Profile.world_point(Vector2(x,0),b)
				var tip:={"index":i,"run":run,"key":key,"at":at,"axis":axis,"dir":axis*sign_x,"wall":b,"used":false}
				var cell:=Vector2i((at/2.).floor())
				for dx in range(-1,2):
					for dz in range(-1,2):
						for other:Dictionary in tips.get(cell+Vector2i(dx,dz),[]):
							if other.index==i or other.wall.get("team")!=b.get("team"):continue
							var distance:=at.distance_to(other.at)
							if distance>1.0 or tip.dir.dot(other.dir)>.61:continue
							pairs.append({"a":tip,"b":other,"distance":distance})
				if not tips.has(cell):tips[cell]=[]
				tips[cell].append(tip)
	pairs.sort_custom(func(a,b):return a.distance<b.distance)
	for pair:Dictionary in pairs:
		if not pair.a.used and not pair.b.used:join(pair.a,pair.b)
	for i:int in runs:apply(models[i],runs[i])
	return runs

static func join(a:Dictionary,b:Dictionary)->void:
	var normal:Vector2=(a.dir-b.dir).normalized()
	var delta:Vector2=b.at-a.at
	var det:float=a.axis.cross(b.axis)
	var joint:Vector2=(a.at+b.at)*.5
	if absf(det)>.001:
		joint=a.at+a.axis*delta.cross(b.axis)/det
	elif absf(delta.cross(a.axis))>.045:return
	var first:Vector3=a.run[a.key]
	var last:Vector3=b.run[b.key]
	var rise:=absf(first.z-last.z)
	# Intentionally different wall tiers use the existing connecting stair.
	if rise>.49 and (a.wall.type!=b.wall.type or rise>2. or a.wall.get("woodFortTierV1757",1)!=b.wall.get("woodFortTierV1757",1)):return
	var cuts:Array[Vector3]=[]
	for tip:Dictionary in [a,b]:
		if joint.distance_to(tip.at)>1.:return
		var part:Dictionary=tip.run
		var x:=Profile.local_point(joint,tip.wall).x
		var slope:float=normal.dot(tip.axis.orthogonal())/normal.dot(tip.axis)
		var opposite:Vector3=part.end if tip.key=="start" else part.start
		# Do not invert the inside edge of a very short remnant.
		if absf(x-opposite.x)<.22+absf(slope-opposite.y)*(Profile.depth(tip.wall)+.16):return
		cuts.append(Vector3(x,slope,(first.z+last.z)*.5))
	a.run[a.key]=cuts[0]
	b.run[b.key]=cuts[1]
	a.used=true
	b.used=true

static func station(cut:Vector3,z:float)->float:
	return cut.x+cut.y*z

static func height(run:Dictionary,point:Vector2)->float:
	var x0:=station(run.start,point.y)
	var x1:=station(run.end,point.y)
	return lerpf(run.start.z,run.end.z,clampf((point.x-x0)/maxf(.001,x1-x0),0.,1.))

static func apply(model:Node3D,runs:Array)->void:
	if not model.has_meta("period_wall"):return
	for piece in model.get_children():
		if not piece.has_meta("period_wall"):continue
		for run:Dictionary in runs:
			var segment:Vector2=run.range
			if piece.position.x<segment.x or piece.position.x>segment.y:continue
			var shift_a:Vector3=run.start-Vector3(segment.x,0.,run.height)
			var shift_b:Vector3=run.end-Vector3(segment.y,0.,run.height)
			var scale_x:float=piece.scale.x
			var u:float=(piece.position.x-segment.x)/(segment.y-segment.x)
			var half:float=3.5*scale_x/(segment.y-segment.x)
			var scale:=Vector3(1./scale_x,1./scale_x,1.)
			var left:=shift_a.lerp(shift_b,u-half)*scale
			var right:=shift_a.lerp(shift_b,u+half)*scale
			for mesh in [piece,piece.get_node_or_null("TownOverview")]:
				if mesh==null:continue
				fit(mesh,left,right)
			break

# A per-instance uniform reserves 16 global slots even on a *straight*
# wall, gate or tower using this shader. GLES can run out in a single town.
# Share the mesh, texture and shader. Only cut pieces need local parameters.
static func fit(mesh:MeshInstance3D,left:Vector3,right:Vector3)->void:
	var current:=mesh.get_active_material(0) as ShaderMaterial
	if current==null:return
	var local:=current.has_meta("joint_source")
	if left.is_zero_approx() and right.is_zero_approx():
		if local:mesh.material_override=current.get_meta("joint_source")
		mesh.extra_cull_margin=0.
		return
	if not local:
		var copy:=current.duplicate() as ShaderMaterial
		copy.set_meta("joint_source",current)
		current=copy
		mesh.material_override=current
	current.set_shader_parameter("start_joint",left)
	current.set_shader_parameter("end_joint",right)
	mesh.extra_cull_margin=maxf(absf(left.x)+absf(left.y)*2.5,absf(right.x)+absf(right.y)*2.5)+maxf(absf(left.z),absf(right.z))
