extends RefCounted

# Small-scale terrain profiles, not copies of particular rivers. One signed
# channel controls the ground and the sea boundary; profiles taper to zero.
const ROCKY:=0
const SAND_SPIT:=1
const OPEN_SHOAL:=2
const SEA_LEVEL:=.7

static func form(slope:float,discharge:float,rocky:bool)->int:
	if rocky or slope>.272:return ROCKY
	if slope<.196 and discharge>205.:return OPEN_SHOAL
	return SAND_SPIT

static func describe(path:Array,river:Dictionary,target:Dictionary,ground:Callable,bedrock:Callable,seed_value:int)->Dictionary:
	if path.size()<2:return {}
	var source_width:=clampf(float(river.get("riverWidth",5.)),2.5,13.)
	var flow:=float(river.get("riverFlow",0.))
	var end:=Vector2(path[-1].x,path[-1].z)
	var start:=Vector2(path[0].x,path[0].z)
	if start.distance_squared_to(end)<.00001:return {}
	var station:=end
	var section:=path.size()-1
	var matched:=false
	# Find the real waterline along the river, including rounded coastline.
	# Pick the last crossing so isolated inland puddles cannot anchor a plume.
	for i in range(path.size()-1,0,-1):
		var a:=Vector2(path[i-1].x,path[i-1].z)
		var b:=Vector2(path[i].x,path[i].z)
		var ha:float=ground.call(a);var hb:float=ground.call(b)
		if ha<=SEA_LEVEL or hb>SEA_LEVEL:continue
		for refine in 6:
			var mid:=(a+b)*.5
			if float(ground.call(mid))>SEA_LEVEL:a=mid
			else:b=mid
		station=(a+b)*.5
		matched=true
		section=i
		break
	var before:=Vector2(path[maxi(0,section-2)].x,path[maxi(0,section-2)].z)
	var after:=Vector2(path[mini(path.size()-1,section+2)].x,path[mini(path.size()-1,section+2)].z)
	var axis:=(after-before).normalized()
	if axis.is_zero_approx():axis=(end-start).normalized()
	var sea_hint:=Vector2(float(target.get("x",end.x)),float(target.get("z",end.y)))
	var outward:=(sea_hint-station).normalized()
	if not outward.is_zero_approx() and axis.dot(outward)<.3:
		axis=axis.lerp(outward,.62).normalized()
	if not matched:
		# A warped shoreline can be just past (or before) the atlas tip.
		# Search locally, never move the outlet a whole tile away.
		var probe_dir:=axis
		if not outward.is_zero_approx() and axis.dot(outward)>.15:
			probe_dir=axis.lerp(outward,.46).normalized()
		var last:=end+probe_dir*27.
		var last_h:float=ground.call(last)
		var sampled_wet:=last_h<SEA_LEVEL
		for i in range(1,28):
			var a:=end+probe_dir*(27.-i*2.)
			var ha:float=ground.call(a)
			if ha>SEA_LEVEL and last_h<=SEA_LEVEL:
				var b:=last
				for refine in 6:
					var mid:=(a+b)*.5
					if float(ground.call(mid))>SEA_LEVEL:a=mid
					else:b=mid
				station=(a+b)*.5
				matched=true
				break
			if ha<=SEA_LEVEL:sampled_wet=true
			last=a;last_h=ha
		if not sampled_wet:return {}
		if not matched:
			# The entire last stretch is already submerged (drowned valley).
			# Start the plume at the first plausible freshwater edge.
			station=before if float(ground.call(before))<=SEA_LEVEL else end
	# Onshore headlands sometimes face the outlet. Bias only the offshore
	# spread towards an actually open direction, without turning inland.
	var sea_probe:=station+axis*24.
	if float(ground.call(sea_probe))>.82:
		for a in [axis.rotated(.25),axis.rotated(-.25),axis.rotated(.50),axis.rotated(-.50),axis.rotated(.78),axis.rotated(-.78)]:
			var p:Vector2=station+Vector2(a)*24.
			if float(ground.call(p))<-0.45:
				axis=axis.lerp(a,.79).normalized()
				break
	var cross:=axis.orthogonal()
	var slope:=0.
	for side:float in [-1.,1.]:
		var shoulder:=station+cross*side*(source_width+10.)
		var dx:=float(bedrock.call(shoulder+Vector2(9.,0.)))-float(bedrock.call(shoulder-Vector2(9.,0.)))
		var dz:=float(bedrock.call(shoulder+Vector2(0.,9.)))-float(bedrock.call(shoulder-Vector2(0.,9.)))
		slope+=Vector2(dx,dz).length()/36.
	var geomorph:=form(slope,flow,bool(river.get("mountain",false)))
	var delta:bool=river.get("ecotype")=="delta" and geomorph!=ROCKY
	if delta:geomorph=OPEN_SHOAL
	var code:=float(posmod(hash([seed_value,int(river.get("c",0)),int(river.get("r",0))]),1021))/1021.
	var left:float=ground.call(station+cross*(source_width+11.))
	var right:float=ground.call(station-cross*(source_width+11.))
	# Beach ridge grows from a real existing bank. Down-coast bend is stable
	# by map seed rather than by a camera angle or the frame's wind direction.
	var side:=1. if left>right+.2 or (absf(left-right)<=.2 and code<.5) else -1.
	var width:=clampf(source_width*(1.02 if geomorph==ROCKY else 1.18),3.7,14.)
	var span:=clampf(24.+width*3.1+(12. if geomorph==OPEN_SHOAL else 0.),31.,74.)
	var spread:=.57 if geomorph==ROCKY else .90 if geomorph==SAND_SPIT else 1.32
	var bend:=side*width*(.32 if geomorph==ROCKY else -.65 if geomorph==SAND_SPIT else .87)
	var silt:=clampf(.20+flow/635.+(.20 if geomorph==OPEN_SHOAL else -.09 if geomorph==ROCKY else .06),.14,.84)
	return {"origin":station,"axis":axis,"width":width,"length":span,
		"delta":delta,"shape":geomorph,"side":side,"bend":bend,"spread":spread,
		"silt":silt,"speed":clampf(.27+flow/720.,.32,1.02),"phase":code*TAU,"slope":slope,
		"approach":minf(24.,start.distance_to(station)*.64+4.)}

static func local_frame(info:Dictionary,point:Vector2)->Vector2:
	var axis:Vector2=info.axis
	var rel:=point-Vector2(info.origin)
	var u:=rel.dot(axis)
	var v:=rel.dot(axis.orthogonal())-float(info.bend)*smoothstep(0.,float(info.length),u)
	return Vector2(u,v)

static func soil(info:Dictionary,point:Vector2,base:float)->Vector3:
	var uv:=local_frame(info,point)
	var u:=uv.x
	var v:=uv.y
	var w:float=info.width
	var kind:int=info.shape
	var inland:float=info.approach
	var reach:=clampf(float(info.length)*.62,21.,45.)
	if u < -inland or u > reach or absf(v)>w*3.+9.:return Vector3(base,0.,0.)
	var life:=smoothstep(-inland*.84,-inland*.14,u)*(1.-smoothstep(reach*.36,reach,u))
	var surge:=smoothstep(-6.,reach*.72,u)
	var width:=w*(1.+surge*(.22 if kind==ROCKY else .52 if kind==SAND_SPIT else .79))
	width+=1.02*sin(u*.15+float(info.phase))*smoothstep(-inland,3.,u)
	var shore_guard:=1.-smoothstep(3.1,5.25,base)
	var edge:=absf(v)/maxf(2.4,width)
	var throat:=(1.-smoothstep(.76,1.30,edge))*life*shore_guard
	# The thalweg is continuous through the coast. Natural outside banks
	# stay where they were; no broad excavation parallel to the shore.
	var bed:=SEA_LEVEL-lerpf(1.10,2.24,1.-smoothstep(.13,1.0,edge))
	var ground:=lerpf(base,minf(base,bed),throat)
	if kind!=ROCKY:
		var s:float=info.side
		var cross:=v*s
		var core:=width*(1.62-.20*smoothstep(-1.,reach*.51,u))+1.2*sin(u*.11+float(info.phase))
		var rank:=1.-smoothstep(.23,1.,absf(cross-core)/(w*.48+2.6))
		var tongue:=smoothstep(-inland*.55,0.,u)*(1.-smoothstep(reach*.29,reach*.80,u))
		var side_only:=smoothstep(1.03,1.41,edge)
		var shore_gain:=(1.-smoothstep(2.10,3.60,base))*smoothstep(-2.2,-.55,base)
		if kind==SAND_SPIT:
			var bank:=rank*tongue*side_only*shore_gain
			# One attached sand spit, never a dam across the channel.
			ground=lerpf(ground,maxf(ground,SEA_LEVEL+.79),bank*.96)
		else:
			var lobe:=rank*tongue*side_only*shore_gain
			# The open fan shoal remains underwater, with a deeper channel
			# beside it. One lobe is stronger, rather than a symmetric delta.
			var remote:=(1.-smoothstep(.33,1.,absf(cross+core*1.12)/(w*.54+3.)))
			lobe=maxf(lobe,remote*.55*tongue*side_only*shore_gain)
			ground=lerpf(ground,maxf(ground,SEA_LEVEL-.38),lobe*.88)
	# Flank the navigable channel with a silt island and a smaller branch.
	# Feather out before the outlet query bounds to avoid a tile seam.
	if info.get("delta",false):
		var fan:=smoothstep(-inland*.69,3.,u)*(1.-smoothstep(reach*.19,reach*.72,u))
		var split:=float(info.side)*v/maxf(w,.001)
		var bar:=1.-smoothstep(.15,.55,absf(split-1.42-.14*sin(u*.17)))
		var branch:=1.-smoothstep(.14,.66,absf(split-2.15-.18*sin(u*.17)))
		ground=lerpf(ground,maxf(ground,SEA_LEVEL+.46),fan*bar*smoothstep(-1.6,.18,base)*shore_guard)
		ground=lerpf(ground,minf(ground,SEA_LEVEL-.86),fan*branch*shore_guard)
	var change:=absf(ground-base)
	return Vector3(ground,maxf(throat*.74,smoothstep(.02,.85,change)),throat)

# Tell the normal scenery system which bank to seed, not what geometry to
# draw. Its trail, parcel, tree and rock-clearance rules are still in force.
static func bank_habitat(info:Dictionary,point:Vector2,height:float)->String:
	var uv:=local_frame(info,point)
	var w:float=info.width
	if uv.x<maxf(-23.,-float(info.approach)-7.) or uv.x>24.:return ""
	var edge:=absf(uv.y)/w
	if edge<1.17 or edge>2.42:return ""
	var nature:=.52+.22*sin(uv.x*.57+float(info.phase)+uv.y*.27)+.14*sin(uv.y*.58-uv.x*.18)
	if nature<.45:return ""
	match int(info.shape):
		ROCKY:
			if height>.18 and height<2.2:
				return "shore_boulder" if nature>.67 else "shingle"
		SAND_SPIT:
			if uv.y*float(info.side)>0.:
				if height>.31 and height<1.38 and uv.x<13.:return "marram"
				if height>.12 and height<1.2 and nature>.64:return "driftwood"
			elif uv.x<5. and height>-.14 and height<.63:
				return "rush"
		OPEN_SHOAL:
			if uv.x<7. and height>-.23 and height<.72:return "rush"
	return ""
